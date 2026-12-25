--!nonstrict
-- perf-lag, 8 Dec 2026 (codex review of the boot-spawn pacing): AIService.SpawnMob waits, polling, for the ground under
-- an overworld spawn (awaitGround). If the server tears AIService down during that wait (WorldService.Destroy, then
-- AI.Destroy from Bootstrap's shutdown), the spawn must build nothing afterwards: no rig and no spawnAgents row left
-- behind. A spawn that waits without a teardown still builds as before, and a new lifetime (Destroy, then Start)
-- spawns normally. The real AIService is loaded whole with the engine stubbed (test_warden_stays_down's harness).
-- Run from the project root: python3 tools/lune_compat.py tools/test_spawn_teardown.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Combat = require("../src/simulation/CombatRules")
local Settings = require("../src/shared/CombatSettings")
local Tempo = require("../src/simulation/Tempo")
local World = require("../src/shared/WorldDefinitions")
local Overworld = require("../src/shared/Overworld")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end

local mods = {
	WorldDefinitions = World, Overworld = Overworld, CombatSettings = Settings, Tempo = Tempo,
	WeaponSchema = require("../src/simulation/WeaponSchema"), MoveSchema = require("../src/simulation/MoveSchema"),
	CombatRules = Combat, PartyScaling = require("../src/shared/PartyScaling"), DamageShare = require("../src/shared/DamageShare"),
	BossEncounterRules = require("../src/shared/BossEncounterRules"), BossHandoff = require("../src/shared/BossHandoff"), SkarnArrival = require("../src/shared/SkarnArrival"), AnselmScenes = require("../src/shared/AnselmScenes"),
	BossBodies = require("../src/shared/BossBodies"), BossTargeting = require("../src/shared/BossTargeting"), BossAnimationRules = require("../src/shared/BossAnimationRules"),
	MonasteryZones = require("../src/shared/MonasteryZones"), CampaignZones = require("../src/shared/CampaignZones"),
	MobSpacing = require("../src/shared/MobSpacing"), FoeTactics = require("../src/shared/FoeTactics"), SpellDodge = require("../src/shared/SpellDodge"), GuardRoster = require("../src/shared/GuardRoster"),
	ThreatCode = require("../src/shared/ThreatCode"), ProgressionRules = require("../src/shared/ProgressionRules"),
}
local aiSource = (fs.readFile("src/server/Services/AIService.luau"):gsub("\r\n", "\n"))

-- An ordinary overworld foe (no stays-down rule), so SpawnMob's only wait is the ground.
local SPAWN
for _, entry in World.Spawns do
	local mob = World.Mobs[entry.Mob]
	if Overworld.Regions[entry.Region] and mob and (mob :: any).StaysDown == nil then
		SPAWN = entry.Id
		break
	end
end
check("the overworld is active and has an ordinary foe's spawn", Overworld.Active == true and SPAWN ~= nil)
if not SPAWN then
	print(string.format("spawn teardown: %d passed, %d failed", passed, failed))
	error("test_spawn_teardown failed")
end
local FLAG = "SiteReady_Spawn_" .. SPAWN

-- One server: the real AIService, a fake map whose site flag the test raises, and a task.wait the test scripts.
local function server()
	local now, nextId = 1000, -1000000
	local entities, spawned = {}, 0
	local noop = function() end
	local function hook() return noop end
	local mapAttributes = {}
	local map = { Parent = true, GetAttribute = function(_, k) return mapAttributes[k] end }
	local onWait: (() -> ())? = nil
	local onBuild: (() -> ())? = nil -- once, while a rig loads
	local Characters = {
		Now = function() return now end, GetEntity = function(id) return entities[id] end, Entities = function() return entities end,
		ScaleEnemy = noop, StopMoving = noop, MoveTo = noop, SetPace = noop, Cue = noop, Tint = noop, Cinematic = noop,
		ForceWeapon = noop, ApplyArea = noop, Subscribe = hook, OnEntityAdded = hook, OnEntityRemoved = hook, OnStep = hook,
		OnCharacterSpawned = hook,
	}
	function Characters.SpawnEnemy(spec)
		local building = onBuild
		onBuild = nil
		if building then building() end
		local id = nextId
		nextId -= 1
		spawned += 1
		local attributes = {}
		entities[id] = { Id = id, Kind = "Enemy", Respawning = false, Fighter = Combat.new(id, spec.Weapon, now), Definition = spec.Definition,
			Root = { CFrame = spec.CFrame, Position = spec.CFrame.Position, AssemblyLinearVelocity = Vector3.new(0, 0, 0) },
			Model = { Parent = true, SetAttribute = function(_, k, v) attributes[k] = v end, GetAttribute = function(_, k) return attributes[k] end,
				GetScale = function() return 1 end } }
		return id
	end
	function Characters.DespawnEnemy(id)
		if entities[id] then entities[id].Model.Parent = nil; entities[id] = nil end
	end
	local Workspace = {
		FindFirstChild = function(_, name) return if name == Overworld.Root then map else nil end,
		Raycast = function() return nil end,
	}
	local function path(name: string): any
		return setmetatable({ Name = name }, { __index = function(_, k)
			if k == "WaitForChild" then return function(_, child) return path(child) end end
			return path(k)
		end })
	end
	local servers = {
		CharacterService = Characters, PartyService = { PartyIdOf = function() return nil end }, EnvironmentService = { Sight = function() return 1 end },
		BossAttackService = { lastImpact = function() return nil end },
		BossTactics = { reset = noop, step = function() return false end, hold = noop },
		BossDuo = { members = function() return {} end, alive = function() return nil end },
		BossAppearance = {}, BossMotion = {}, EncounterHandoff = { SetHolder = noop },
	}
	local source = aiSource
	local cut = assert(string.find(source, "\nreturn AIService%s*$"))
	source = string.sub(source, 1, cut) .. "AIService.__spawnAgents = spawnAgents\nreturn AIService\n"
	local env = setmetatable({
		game = { GetService = function(_, name) return if name == "Workspace" then Workspace elseif name == "Players" then { GetPlayers = function() return {} end } else path(name) end },
		script = path("script"), require = function(p) return mods[p.Name] or servers[p.Name] or error("no module " .. p.Name) end,
		task = { defer = noop, spawn = function(fn, ...) fn(...) end, delay = noop,
			wait = function() local fn = onWait; if fn then fn() end end },
		Vector3 = Vector3, CFrame = CFrame, Random = roblox.Random, RaycastParams = roblox.RaycastParams, Enum = roblox.Enum,
		warn = noop,
	}, { __index = _G })
	local AI = luau.load(source, { environment = env, debugName = "AIService" })()
	AI.Start()
	return {
		AI = AI,
		raise = function() mapAttributes[FLAG] = true end,
		onWait = function(fn) onWait = fn end,
		onBuild = function(fn) onBuild = fn end,
		spawned = function() return spawned end,
		live = function() local n = 0; for _ in entities do n += 1 end; return n end,
	}
end

-- 1. A spawn that waits for its ground, then gets it, builds as before.
do
	local s = server()
	local waits = 0
	s.onWait(function() waits += 1; if waits == 2 then s.raise() end end)
	local id = s.AI.SpawnMob(SPAWN)
	check("a waiting spawn builds once its ground is written", id ~= nil and s.spawned() == 1 and waits == 2)
	check("its spawn row is recorded", s.AI.__spawnAgents[SPAWN] == id)
end

-- 2. A teardown during the wait: the spawn builds nothing and leaves no row.
do
	local s = server()
	s.onWait(function() s.AI.Destroy(); s.raise() end)
	local id = s.AI.SpawnMob(SPAWN)
	check("a spawn torn down while waiting for ground returns nil", id == nil)
	check("no rig is built after the teardown", s.spawned() == 0 and s.live() == 0, s.spawned())
	check("no spawn row is left after the teardown", s.AI.__spawnAgents[SPAWN] == nil)
end

-- 3. A new lifetime (Destroy, then Start) spawns normally; ground already written means no wait at all.
do
	local s = server()
	s.AI.Destroy()
	s.AI.Start()
	s.raise()
	local id = s.AI.SpawnMob(SPAWN)
	check("after Destroy and Start, a spawn builds as before", id ~= nil and s.spawned() == 1)
end

-- 4. Asked for again while its body loads (a death near a camp that is being pitched): one body, and both callers get it.
do
	local s = server()
	s.raise()
	local second, other = nil, coroutine.create(function() return s.AI.SpawnMob(SPAWN) end)
	local function go()
		local ok, id = coroutine.resume(other)
		assert(ok, id)
		second = id
	end
	s.onWait(function() coroutine.yield() end)
	s.onBuild(go)
	local first = s.AI.SpawnMob(SPAWN)
	if coroutine.status(other) ~= "dead" then go() end
	check("one body rises, not two", first ~= nil and s.spawned() == 1 and s.live() == 1, s.spawned())
	check("and whoever asked second gets the same foe", second == first and s.AI.__spawnAgents[SPAWN] == first)
end

-- 5. A body that fails to load does not bar the next try.
do
	local s = server()
	s.raise()
	s.onBuild(function() error("no rig") end)
	check("the failure is told, as before", not pcall(s.AI.SpawnMob, SPAWN))
	s.onWait(function() error("it still waits for the one that failed") end)
	local ok, id = pcall(s.AI.SpawnMob, SPAWN)
	check("the next one rises", ok and id ~= nil and s.live() == 1, id)
end

-- 6. The guard is checked after the wait, and Destroy is what moves it.
do
	local born = string.find(aiSource, "local born = lifetime", 1, true)
	local after = string.find(aiSource, "if not awaitGround(spawnId) or born ~= lifetime then", 1, true)
	local bump = string.find(aiSource, "function AIService.Destroy()\n\tlifetime += 1", 1, true)
	check("SpawnMob reads its lifetime before the ground wait and checks it after", born ~= nil and after ~= nil and born < after)
	check("Destroy bumps the lifetime first", bump ~= nil)
end

print(string.format("spawn teardown: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_spawn_teardown failed") end

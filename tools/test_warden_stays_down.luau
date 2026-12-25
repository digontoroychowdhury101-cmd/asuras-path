--!nonstrict
-- Expansion card M5-04, "The Warden stays down for those who beat him" (creator decision D11). The offline half of its
-- acceptance, on the real AIService (loaded whole, the engine stubbed as in test_guard_knots) and the real WorldService
-- code:
--   1. the server does not raise or respawn the Warden while every player near his post holds his defeat flag
--      ("HollowBellWarden" in the live session's Minibosses); a rest still brings back the region's ordinary foes;
--   2. with a player without the flag near, he rises for that player as today; he never picks a flag holder as a new
--      foe, but a flag holder may join a fight already under way; the kill pays as M2-03's party rules already do;
--   3. nothing else changes: only the Warden's row opts in, other foes (the grave-robber captain) rise and fight as
--      before, AIService without WorldService's check behaves as before, the save schema stays at 4;
--   4. every mix of players near: none, all cleared, mixed, none cleared, and a cleared player joining a fight under way;
--      and the reset rule: once no player without the flag is near and he is not fighting one, he is taken down.
-- The Play probe is tools/probes/m5_04_warden.luau.
-- Run from the project root: python3 tools/lune_compat.py tools/test_warden_stays_down.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Combat = require("../src/simulation/CombatRules")
local Settings = require("../src/shared/CombatSettings")
local Tempo = require("../src/simulation/Tempo")
local Roster = require("../src/shared/GuardRoster")
local World = require("../src/shared/WorldDefinitions")
local Overworld = require("../src/shared/Overworld")
local DamageShare = require("../src/shared/DamageShare")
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
local function read(path: string): string
	return (fs.readFile(path):gsub("\r\n", "\n"))
end
local function has(source: string, text: string): boolean
	return string.find(source, text, 1, true) ~= nil
end

local SPAWN, FLAG = "DM_Warden_Graves", "HollowBellWarden"
local CLEARED, FRIEND, THIRD = 1, 2, 3 -- CLEARED holds the flag; FRIEND and THIRD do not (unless a case says so)

-------------------------------------------------------------------------------------------------
-- 1. The data: the Warden opts in by his row, and only he does
-------------------------------------------------------------------------------------------------
local warden = World.Mobs.HollowBellWarden
local rule = (warden :: any).StaysDown
check("the Warden's row opts in by data (StaysDown with Near and Settle)", type(rule) == "table" and type(rule.Near) == "number"
	and type(rule.Settle) == "number")
rule = rule or { Near = 0, Settle = 0 }
check("his defeat flag is his existing reward flag", warden.Reward ~= nil and warden.Reward.Flag == FLAG)
check("he rises well before he can see anyone (Near past his sight)", rule.Near >= warden.AI.SightRange + 60, rule.Near)
check("Near covers his leash, so a chase stays inside it", rule.Near >= warden.AI.LeashRange, rule.Near)
check("he stays up a little past where he rose (Settle beyond Near)", rule.Settle > rule.Near, rule.Settle)
for id, mob in World.Mobs do
	if id ~= FLAG then
		check(id .. " does not opt in", (mob :: any).StaysDown == nil)
	end
end
local entry = World.spawnById(SPAWN)
check("his spawn keeps its id and stands in the Forest", entry ~= nil and entry.Mob == FLAG and entry.Region == "Forest")
local guard = Overworld.Minibosses.HollowBellWarden
check("his spawn is his Overworld post", entry ~= nil and math.abs(entry.Placement.X - guard.Placement.X) < 1e-6
	and math.abs(entry.Placement.Z - guard.Placement.Z) < 1e-6)

-------------------------------------------------------------------------------------------------
-- 2. The real AIService, loaded whole with the engine stubbed (test_guard_knots's harness)
-------------------------------------------------------------------------------------------------
local TICK = Tempo.TickSeconds
local mods = {
	WorldDefinitions = World, Overworld = Overworld, CombatSettings = Settings, Tempo = Tempo,
	WeaponSchema = require("../src/simulation/WeaponSchema"), MoveSchema = require("../src/simulation/MoveSchema"),
	CombatRules = Combat, PartyScaling = require("../src/shared/PartyScaling"), DamageShare = DamageShare,
	BossEncounterRules = require("../src/shared/BossEncounterRules"), BossHandoff = require("../src/shared/BossHandoff"), SkarnArrival = require("../src/shared/SkarnArrival"), AnselmScenes = require("../src/shared/AnselmScenes"),
	BossBodies = require("../src/shared/BossBodies"), BossTargeting = require("../src/shared/BossTargeting"), BossAnimationRules = require("../src/shared/BossAnimationRules"),
	MonasteryZones = require("../src/shared/MonasteryZones"), CampaignZones = require("../src/shared/CampaignZones"),
	MobSpacing = require("../src/shared/MobSpacing"), FoeTactics = require("../src/shared/FoeTactics"), SpellDodge = require("../src/shared/SpellDodge"), GuardRoster = Roster, ThreatCode = require("../src/shared/ThreatCode"), ProgressionRules = require("../src/shared/ProgressionRules"), -- P-02
}
local aiSource = read("src/server/Services/AIService.luau")

-- A fresh server: its own AIService, entities and clock. `cleared` is the set of players holding the flag; with
-- `wired` false WorldService's check is never handed over (AIService alone, as other suites load it).
local function server(cleared: { [number]: boolean }, wired: boolean?)
	local now, nextId, frameEvents, deferred = 1000, -1000000, {}, {}
	local entities = {}
	local hooks = { event = {}, added = {}, removed = {}, step = {} }
	local spawned = 0
	local failRises = 0 -- the next N SpawnEnemy calls throw (a rig that fails to load)
	local function body(id: number, kind: string, cf: any, weapon: string)
		local attributes = {}
		return { Id = id, Kind = kind, Respawning = false, Fighter = Combat.new(id, weapon, now),
			Root = { CFrame = cf, Position = cf.Position, AssemblyLinearVelocity = Vector3.new(0, 0, 0) },
			Model = { Parent = true, Attributes = attributes, SetAttribute = function(_, k, v) attributes[k] = v end,
				GetAttribute = function(_, k) return attributes[k] end, GetScale = function() return 1 end } }
	end
	local function place(e, cf) e.Root.CFrame = cf; e.Root.Position = cf.Position end
	local function fire(list, ...) for _, fn in list do fn(...) end end
	local function hook(list, fn) table.insert(list, fn); return function() end end
	local noop = function() end
	local Characters = {
		Now = function() return now end, GetEntity = function(id) return entities[id] end, Entities = function() return entities end,
		ScaleEnemy = noop, StopMoving = noop, MoveTo = noop, SetPace = noop, Cue = noop, Tint = noop, Cinematic = noop,
		ForceWeapon = noop, ApplyArea = noop,
		Subscribe = function(fn) return hook(hooks.event, fn) end, OnEntityAdded = function(fn) return hook(hooks.added, fn) end,
		OnEntityRemoved = function(fn) return hook(hooks.removed, fn) end, OnStep = function(fn) return hook(hooks.step, fn) end,
		OnCharacterSpawned = function() return noop end,
	}
	function Characters.SpawnEnemy(spec)
		if failRises > 0 then
			failRises -= 1
			error("rig load failed")
		end
		local id = nextId
		nextId -= 1
		spawned += 1
		local e = body(id, "Enemy", spec.CFrame, spec.Weapon)
		e.Definition = spec.Definition
		if spec.Stats then Combat.applyStats(e.Fighter, spec.Stats, true) end
		entities[id] = e
		fire(hooks.added, id, "Enemy")
		return id
	end
	function Characters.DespawnEnemy(id)
		local e = entities[id]
		if e and e.Kind == "Enemy" then entities[id] = nil; e.Model.Parent = nil; fire(hooks.removed, id, e.Kind) end
	end
	function Characters.Teleport(id, cf) if entities[id] then place(entities[id], cf) end end
	function Characters.RestoreFighter(id)
		local e = entities[id]
		if not e or e.Fighter.State == "KO" then return end
		Combat.restore(e.Fighter, now, true)
		e.Fighter.State, e.Fighter.StateStart, e.Fighter.StateEnd = "Idle", now, math.huge
	end
	function Characters.SetGuard(id, held) if entities[id] then Combat.setGuard(entities[id].Fighter, held, now) end; return true end
	function Characters.SetSprint(id, on) if entities[id] then Combat.setSprint(entities[id].Fighter, on, now) end; return true end
	function Characters.ApplyStats(id, stats, refill) if entities[id] then Combat.applyStats(entities[id].Fighter, stats, refill) end end
	function Characters.Face(id, at)
		local e = entities[id]
		local p = e and e.Root.Position
		if p and (Vector3.new(at.X, p.Y, at.Z) - p).Magnitude > 1e-3 then place(e, CFrame.lookAt(p, Vector3.new(at.X, p.Y, at.Z))) end
	end
	function Characters.PushIntent(id, action)
		local e = entities[id]
		if e and (action == "Light" or action == "Heavy" or action == "WeaponArt") then Combat.tryAttack(e.Fighter, action, now) end
		return e ~= nil
	end
	local Workspace = { FindFirstChild = function() return nil end, Raycast = function() return nil end }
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
	source = string.sub(source, 1, cut) .. "AIService.__agents = agents\nreturn AIService\n"
	local env = setmetatable({
		game = { GetService = function(_, name) return if name == "Workspace" then Workspace elseif name == "Players" then { GetPlayers = function() return {} end } else path(name) end },
		script = path("script"), require = function(p) return mods[p.Name] or servers[p.Name] or error("no module " .. p.Name) end,
		task = { defer = function(fn, ...) table.insert(deferred, { fn, ... }) end, spawn = function(fn, ...) fn(...) end, delay = noop, wait = noop },
		Vector3 = Vector3, CFrame = CFrame, Random = roblox.Random, RaycastParams = roblox.RaycastParams, Enum = roblox.Enum,
		warn = noop,
	}, { __index = _G })
	local AI = luau.load(source, { environment = env, debugName = "AIService" })()
	AI.Start()
	local asked = 0
	if wired ~= false then
		check("AIService takes WorldService's flag check", type(AI.SetStaysDownCheck) == "function")
		if type(AI.SetStaysDownCheck) == "function" then
			AI.SetStaysDownCheck(function(userId: number, flag: string): boolean
				asked += 1
				return flag == FLAG and cleared[userId] == true
			end)
		end
	end

	local S = { AI = AI, entities = entities, cleared = cleared }
	function S.tick()
		local jobs = deferred
		deferred = {}
		for _, job in jobs do job[1](table.unpack(job, 2)) end
		now += TICK
		fire(hooks.step, now, TICK)
		for _, e in entities do Combat.step(e.Fighter, now, TICK, frameEvents) end
		local batch = frameEvents
		frameEvents = {}
		for _, event in batch do fire(hooks.event, event, nil) end
		for id, e in entities do
			if e.Kind == "Enemy" and e.Fighter.State == "KO" then
				e.DespawnAt = e.DespawnAt or now + Settings.Respawn.EnemyCorpseTime
				if now >= e.DespawnAt then Characters.DespawnEnemy(id) end
			end
		end
	end
	function S.wait(seconds: number) local stop = now + seconds; while now < stop do S.tick() end end
	function S.player(id: number, at: any)
		local e = body(id, "Player", CFrame.new(at), "Jian")
		e.Fighter.KOProtected = true -- the Warden's blows never end a case early
		entities[id] = e
		return e
	end
	function S.move(id: number, at: any) place(entities[id], CFrame.new(at)) end
	function S.leave(id: number) entities[id] = nil end
	-- The live Warden at his spawn (an entity standing, not a corpse), or nil.
	function S.warden(): number?
		for id, e in entities do
			local info = e.Kind == "Enemy" and AI.GetAgent(id)
			if info and info.SpawnId == SPAWN and e.Fighter.State ~= "KO" then return id end
		end
		return nil
	end
	function S.agent(id: number?) return if id then AI.__agents[id] else nil end
	function S.hit(source: number, target: number) fire(hooks.event, { Kind = "Hit", Source = source, Target = target, Value = 10 }, nil) end
	function S.spawned() return spawned end
	function S.failRises(n: number) failRises = n end
	function S.asked() return asked end
	function S.now() return now end
	return S
end

local P = (entry :: any).Placement
local home = Vector3.new(P.X, P.Y, P.Z)
local frame = CFrame.new(home) * CFrame.Angles(0, math.rad(P.Yaw), 0)
local look, right = frame.LookVector, frame.RightVector
local function front(d: number): any return home + look * d end -- in his sight cone
local function aside(d: number): any return home + right * d end -- off to his side (far points only)
local function forestCount(S): (number, number)
	local live, total = 0, 0
	for _, spawnEntry in World.spawnsIn("Forest") do
		if spawnEntry.Id ~= SPAWN then
			total += 1
			for id, e in S.entities do
				local info = e.Kind == "Enemy" and S.AI.GetAgent(id)
				if info and info.SpawnId == spawnEntry.Id and e.Fighter.State ~= "KO" then live += 1; break end
			end
		end
	end
	return live, total
end

-- 2a. No one near: he is not raised (nobody without the flag is there to meet him) and nothing else is touched.
do
	local S = server({})
	check("nobody near: the first spawn holds him back", S.AI.SpawnMob(SPAWN) == nil and S.warden() == nil)
	S.wait(2.5)
	check("nobody near: he stays down", S.warden() == nil)
end

-- 2b. All cleared: a player who beat him rests in his region and stands at his graves; he never rises.
do
	local S = server({ [CLEARED] = true })
	S.player(CLEARED, front(12))
	check("all cleared: the spawn holds him back", S.AI.SpawnMob(SPAWN) == nil and S.warden() == nil)
	S.AI.RespawnRegion("Forest", true) -- the rest's call (WorldService.restAt)
	S.wait(2.5)
	check("all cleared: a rest does not raise him", S.warden() == nil)
	local live, total = forestCount(S)
	check("all cleared: the rest still brings back the Forest's ordinary foes", total > 0 and live == total, live .. "/" .. total)
	S.AI.RespawnRegion("Forest", true, CLEARED) -- the death path's call
	S.wait(2.5)
	check("all cleared: a death's region reset does not raise him either", S.warden() == nil)
	check("the gate asked WorldService about the player near", S.asked() > 0)
	-- Two cleared players.
	S.cleared[FRIEND] = true
	S.player(FRIEND, front(20))
	S.AI.RespawnRegion("Forest", true)
	S.wait(2.5)
	check("two cleared players: he stays down", S.warden() == nil)
end

-- 2c. None cleared: he rises and fights as today.
do
	local S = server({})
	S.player(FRIEND, aside(100)) -- near his graves, beyond his sight
	local id = S.AI.SpawnMob(SPAWN)
	check("none cleared: he rises for the player near", id ~= nil and S.warden() == id)
	check("he rises once (a second spawn returns him)", S.AI.SpawnMob(SPAWN) == id)
	S.AI.RespawnRegion("Forest", true)
	check("none cleared: a rest keeps him standing (reset, not removed)", S.warden() == id)
	S.move(FRIEND, front(10))
	S.wait(3)
	local agent = S.agent(S.warden())
	check("none cleared: he takes the player without the flag as his foe", agent ~= nil and agent.Target == FRIEND
		and (agent.Mode == "Engage" or agent.Mode == "Combat" or agent.Mode == "StanceBroken"), agent and agent.Mode)
end

-- 2d. Mixed: one cleared, one not. He rises for the friend, never picks the cleared player first.
do
	local S = server({ [CLEARED] = true })
	S.player(CLEARED, front(10)) -- in plain sight, within reach of his sight cone
	S.player(FRIEND, aside(110)) -- near the graves, out of his sight
	local id = S.AI.SpawnMob(SPAWN)
	check("mixed: he rises for the friend without the flag", id ~= nil and S.warden() == id)
	S.wait(3)
	local agent = S.agent(id)
	check("mixed: he does not start a fight with the cleared player in front of him", agent ~= nil and agent.Target ~= CLEARED
		and agent.Mode ~= "Engage" and agent.Mode ~= "Combat" and agent.Mode ~= "Alert", agent and (agent.Mode .. " " .. agent.Target))
	S.move(CLEARED, front(4)) -- even right beside him
	S.wait(2)
	check("mixed: not even right beside him", agent.Target ~= CLEARED and agent.Mode ~= "Engage" and agent.Mode ~= "Combat",
		agent.Mode .. " " .. agent.Target)
	S.move(FRIEND, front(14))
	S.wait(3)
	check("mixed: the friend's approach starts the fight with the friend", agent.Target == FRIEND
		and (agent.Mode == "Engage" or agent.Mode == "Combat" or agent.Mode == "StanceBroken"), agent.Mode .. " " .. agent.Target)

	-- 2e. The cleared player joins the fight under way: when the friend falls (the Lift may hold them down where they
	-- fell), the Warden fights on with the cleared helper beside him, and stays up while the fallen friend is near.
	S.move(CLEARED, front(5))
	S.entities[FRIEND].Fighter.State = "KO"
	S.wait(2)
	check("joined fight: with the friend down he fights the cleared helper in the fight", agent.Target == CLEARED
		and (agent.Mode == "Engage" or agent.Mode == "Combat" or agent.Mode == "StanceBroken"), agent.Mode .. " " .. agent.Target)
	S.wait(2)
	check("joined fight: the friend fallen near keeps him up", S.warden() == id)
	-- The friend is back on their feet: the fight goes on (the helper's turn may last; the friend is still near).
	S.entities[FRIEND].Fighter.State = "Idle"
	S.wait(1.5)
	check("joined fight: he stays up while the friend is near", S.warden() == id)
	-- The reset rule: the friend respawns far off (or leaves). No one without the flag is near and he is not fighting
	-- one, so he is taken down even mid-fight with the helper, as a Souls host's death sends the helpers home.
	S.move(FRIEND, aside(rule.Settle + 60))
	S.wait(2.5)
	check("reset: with no friend near he is taken down, even mid-fight with the helper", S.warden() == nil)
	check("reset: his agent is gone too", S.agent(id) == nil)
	S.wait(2.5)
	check("reset: and he does not rise for the cleared helper alone", S.warden() == nil)
	-- The friend comes back: he rises again (held back, not killed).
	S.move(FRIEND, aside(rule.Near - 20))
	S.wait(2.5)
	check("held: the friend's return raises him again, whole", S.warden() ~= nil and S.warden() ~= id)
	local again = S.agent(S.warden())
	check("held: he rises at his post, idle", again ~= nil and (again.Mode == "Idle" or again.Mode == "Patrol") and again.Target == 0,
		again and again.Mode)
	-- Hysteresis: between Near and Settle he stays; past Settle he goes.
	S.move(FRIEND, aside((rule.Near + rule.Settle) / 2))
	S.wait(2.5)
	check("between Near and Settle he stays up", S.warden() ~= nil)
	S.move(FRIEND, aside(rule.Settle + 20))
	S.wait(2.5)
	check("past Settle he is taken down", S.warden() == nil)
	S.move(FRIEND, aside((rule.Near + rule.Settle) / 2))
	S.wait(2.5)
	check("and coming back only to between them does not raise him", S.warden() == nil)
	-- A friend who leaves the server counts as gone.
	S.move(FRIEND, aside(rule.Near - 30))
	S.wait(2.5)
	check("the friend near again raises him", S.warden() ~= nil)
	S.leave(FRIEND)
	S.wait(2.5)
	check("the friend leaving the server puts him down", S.warden() == nil)
end

-- 2f. A cleared helper's own blow on a risen Warden is answered (they joined; the first move was theirs, not his).
do
	local S = server({ [CLEARED] = true })
	S.player(FRIEND, aside(90))
	S.player(CLEARED, front(5))
	local id = S.AI.SpawnMob(SPAWN)
	S.wait(1)
	local agent = S.agent(id)
	check("a risen Warden ignores the cleared player at first", agent ~= nil and agent.Target ~= CLEARED)
	S.hit(CLEARED, id :: number)
	S.wait(0.5)
	check("a cleared player's blow brings him on them (they joined)", agent.Target == CLEARED
		and (agent.Mode == "Engage" or agent.Mode == "Combat" or agent.Mode == "StanceBroken"), agent.Mode .. " " .. agent.Target)
	-- Mid-fight with the helper, a rest by anyone does not reset or remove him while the friend is near (skipEngaged).
	S.AI.RespawnRegion("Forest", true)
	check("a rest leaves the fight under way alone", S.warden() == id)
end

-- 2g. A killed Warden stays dead until a rest, as before: the gate only lifts a Warden it held back.
do
	local S = server({})
	S.player(FRIEND, aside(90))
	local id = S.AI.SpawnMob(SPAWN) :: number
	check("killed: he rose", id ~= nil)
	S.entities[id].Fighter.State = "KO"
	S.wait(Settings.Respawn.EnemyCorpseTime + 1)
	check("killed: the corpse is gone", S.entities[id] == nil)
	S.wait(3)
	check("killed: with the friend still near he does not rise again on his own", S.warden() == nil)
	S.AI.RespawnRegion("Forest", true)
	check("killed: a rest with the friend near raises him, as before", S.warden() ~= nil)
	-- The killers now hold the flag (the reward set it): the next rest leaves him down.
	local W = S.warden() :: number
	S.entities[W].Fighter.State = "KO"
	S.wait(Settings.Respawn.EnemyCorpseTime + 1)
	S.cleared[FRIEND] = true
	S.AI.RespawnRegion("Forest", true)
	S.wait(2.5)
	check("after the kill gave the friend the flag, a rest leaves him down", S.warden() == nil)
end

-- 2h. A rest while he stands idle and only cleared players are near (the friend just took the flag): he goes down.
do
	local S = server({})
	S.player(FRIEND, aside(100))
	local id = S.AI.SpawnMob(SPAWN)
	check("rest reset: he rose", id ~= nil)
	S.cleared[FRIEND] = true
	S.AI.RespawnRegion("Forest", true) -- before the once-a-second sweep
	check("rest reset: the region's reset takes him down instead", S.warden() == nil)
end

-- 2i. A failed rise (the rig errors) leaves him held, not stuck: the sweep raises him on the next second.
do
	local S = server({})
	S.player(FRIEND, aside(100))
	S.failRises(1)
	local ok, id = pcall(S.AI.SpawnMob, SPAWN)
	check("failed rise: the spawn call does not throw and raises nothing", ok and id == nil and S.warden() == nil, id)
	S.wait(2.5)
	check("failed rise: the sweep raises him once the rig loads", S.warden() ~= nil)
	check("failed rise: only one Warden stands", (function()
		local n = 0
		for _, e in S.entities do
			local info = e.Kind == "Enemy" and S.AI.GetAgent(e.Id)
			if info and info.SpawnId == SPAWN then n += 1 end
		end
		return n == 1
	end)())
end

-- 3. Nothing else changes.
do
	-- AIService alone (no WorldService check handed over): he rises with only cleared players, as before.
	local S = server({ [CLEARED] = true }, false)
	S.player(CLEARED, front(10))
	local id = S.AI.SpawnMob(SPAWN)
	check("unwired: without WorldService's check he rises as before", id ~= nil)
	S.wait(3)
	local agent = S.agent(id)
	check("unwired: and fights whoever he sees, as before", agent ~= nil and agent.Target == CLEARED, agent and agent.Mode)
end
do
	-- Another guard (the grave-robber captain, M1-03) rises and picks a cleared player as before.
	local S = server({ [CLEARED] = true })
	local captainSpawn = Overworld.Minibosses.GraveRobberCaptain.Spawn
	local c = World.spawnById(captainSpawn).Placement
	local cframe = CFrame.new(c.X, c.Y, c.Z) * CFrame.Angles(0, math.rad(c.Yaw), 0)
	S.player(CLEARED, cframe.Position + cframe.LookVector * 8)
	local id = S.AI.SpawnMob(captainSpawn)
	check("the captain rises with only flag holders near", id ~= nil)
	S.wait(3)
	local agent = S.agent(id)
	check("the captain still picks a player as before", agent ~= nil and agent.Target == CLEARED, agent and agent.Mode)
	check("the captain keeps two knots", id ~= nil and S.entities[id].Model:GetAttribute("KnotsLeft") ~= nil)
end

-------------------------------------------------------------------------------------------------
-- 4. The real WorldService: the flag check, its wiring, and the kill's pay (M2-03 unchanged)
-------------------------------------------------------------------------------------------------
local world = read("src/server/Services/WorldService.luau")
local function body(source: string, head: string): string
	local first = assert(string.find(source, head, 1, true), head)
	local after = assert(string.find(source, "\nend\n", first, true))
	return string.sub(source, first, after + 4)
end
do
	local ok, text = pcall(body, world, "local function holdsGuardFlag(")
	check("WorldService has the flag check", ok)
	if ok then
		local sessions = {}
		local holds = luau.load(text .. "\nreturn holdsGuardFlag", { environment = setmetatable({ sessions = sessions }, { __index = _G }) })()
		sessions[1] = { Minibosses = { HollowBellWarden = true } }
		sessions[2] = { Minibosses = {} }
		sessions[3] = { Minibosses = { HollowBellWarden = false, GraveRobberCaptain = true } }
		check("a session holding the flag holds it", holds(1, FLAG) == true)
		check("a session without it does not", holds(2, FLAG) == false)
		check("a false flag or another guard's flag does not", holds(3, FLAG) == false and holds(1, "GraveRobberCaptain") == false)
		check("a player with no session does not (so he rises, as before)", holds(9, FLAG) == false)
		check("it reads the live session only and saves nothing", not has(text, "enqueue") and not has(text, "souls(")
			and not has(text, "Record") and not has(text, "DataStore"))
	end
	local start = body(world, "function WorldService.Start(")
	local wiredAt = string.find(start, "AI.SetStaysDownCheck(holdsGuardFlag)", 1, true)
	local spawnAt = string.find(start, "AI.SpawnMob(entry.Id)", 1, true)
	check("Start hands AIService the check before the regions are populated", wiredAt ~= nil and spawnAt ~= nil and wiredAt < spawnAt)
	check("Destroy takes it back", has(body(world, "function WorldService.Destroy("), "AI.SetStaysDownCheck(nil)"))
	check("a rest still respawns the altar's region", has(world, "AI.RespawnRegion(altar.Region, true)\n"))
	check("a death still resets the region, freeing the fallen", has(world, "AI.RespawnRegion(altar.Region, true, s.UserId)"))
end

-- The kill pays as M2-03's party rules already do: the friend claims the reward; the cleared helper who joined earns
-- the kill's Essence share but no second reward.
do
	local first = assert(string.find(world, "local MINIBOSS_SHARE", 1, true))
	local after = assert(string.find(world, "\nlocal function onBossDefeated(", first, true))
	local FOE = -77
	local function session(userId: number, cleared: boolean)
		local attributes = {}
		return { UserId = userId, Player = { Parent = true, SetAttribute = function(_, key, value) attributes[key] = value end },
			Unbanked = 0, PendingOre = 0, PendingMastery = {}, Leaving = false, Attributes = attributes,
			Minibosses = if cleared then { [FLAG] = true } else {}, MaxElixirs = 3, Elixirs = 3 }
	end
	local sessions = { [FRIEND] = session(FRIEND, false), [CLEARED] = session(CLEARED, true) }
	local bodies: { [number]: any } = { [FOE] = { Root = { Position = Vector3.zero } } }
	for id in sessions do
		bodies[id] = { Root = { Position = Vector3.new(4, 0, 0) }, Fighter = { State = "Idle", Weapon = "Jian" }, Model = { Parent = true } }
	end
	local ledger = DamageShare.new()
	ledger:record("Hit", FRIEND, 60, true)
	ledger:record("Hit", CLEARED, 40, true)
	local agent = { Kind = "Mob", Essence = warden.Essence, Definition = FLAG, Ledger = ledger, Region = "Forest" } -- the Bell Terrace: P-02 scale 1
	local claims, cues = {}, {}
	local handlers = luau.load(string.sub(world, first, after) .. "\nreturn { onPartyKill, onEvent }", { environment = {
		PartyScaling = mods.PartyScaling,
		Progression = mods.ProgressionRules,
		PartyService = { PartyIdOf = function() return nil end }, EnvironmentService = { Sight = function() return 1 end },
		Characters = { GetEntity = function(id) return bodies[id] end, GetFighter = function(id) return bodies[id].Fighter end,
			IsInDuel = function() return false end, Cue = function(kind, id) table.insert(cues, kind .. ":" .. tostring(id)) end },
		AI = { GetAgent = function() return agent end, Earned = function(_, userId, killerId) return ledger:earned(userId, killerId) end },
		World = World, sessions = sessions, MAX_SAFE_INTEGER = 9007199254740991,
		flush = function() end, publish = function() end, souls = function() return nil end,
		enqueue = function(_s, _label, run)
			run({ RecordMinibossDefeat = function(_, userId) table.insert(claims, userId); return true, nil, true end })
		end,
		math = math, string = string, table = table, pairs = pairs, next = next,
	} })()
	for _, handler in handlers do
		handler({ Kind = "KO", Target = FOE, Source = CLEARED }) -- the helper lands the last blow
	end
	check("the friend without the flag claims the Warden's reward once", #claims == 1 and claims[1] == FRIEND, table.concat(claims, ","))
	check("the cleared helper claims no second reward", not table.find(claims, CLEARED) and not table.find(cues, "MinibossReward:" .. CLEARED))
	check("the cleared helper still earns the kill's Essence (60), as any kill pays", sessions[CLEARED].Unbanked == warden.Essence
		and sessions[FRIEND].Unbanked == warden.Essence, sessions[CLEARED].Unbanked .. " " .. sessions[FRIEND].Unbanked)
	check("the helper keeps the flag, the friend now holds it", sessions[CLEARED].Minibosses[FLAG] == true and sessions[FRIEND].Minibosses[FLAG] == true)
	check("the reward still skips a flag already held", has(body(world, "local function grantMinibossReward("),
		"if s.Minibosses[reward.Flag] then continue end"))
end

-------------------------------------------------------------------------------------------------
-- 5. Guards: the hook is narrow, the party-scale code and the save are untouched
-------------------------------------------------------------------------------------------------
do
	local first = string.find(aiSource, "-- Stays down (expansion M5-04", 1, true)
	local last = first and string.find(aiSource, "\n-- Perception", first, true)
	check("AIService keeps the rule in one block before perception", first ~= nil and last ~= nil)
	local block = if first and last then string.sub(aiSource, first, last) else ""
	for _, token in { "updatePartyScale", "PartyScaling", "canRescale", "Pending", "Shockwave", "TransitionEnd", "lastImpact",
		"AsuraSizedFor", "Knots", "Ledger", "Essence" } do
		check("the stays-down block leaves " .. token .. " alone", not has(block, token))
	end
	check("the rule reads the row's StaysDown and its Reward flag", has(block, ".StaysDown") and has(block, "Reward"))
	check("perception spares a flag holder only outside a fight", has(aiSource, "and not spared(agent, e)"))
	check("the region respawn itself is unchanged (the gate sits in SpawnMob and ResetMob)",
		has(aiSource, "\t\t\t\tif not (skipEngaged and engaged) then\n\t\t\t\t\tAIService.ResetMob(entry.Id)\n")
		and has(aiSource, "\t\t\t\tspawnAgents[entry.Id] = nil\n\t\t\t\tAIService.SpawnMob(entry.Id)\n"))
	check("the sweep runs from the server step, once a second at most", has(aiSource, "settleStaysDown(") and has(block, "SETTLE_INTERVAL = 1"))
	check("a raise from the sweep runs off the step (rig loads yield)", has(block, "task.spawn(AIService.SpawnMob, entry.Id)"))
	check("no deprecated wait/spawn/delay in the block", not string.find(block, "[^%.:%w]wait%(") and not string.find(block, "[^%.:%w]spawn%(")
		and not string.find(block, "[^%.:%w]delay%("))
	local scale = string.find(aiSource, "local function updatePartyScale(", 1, true)
	local scaleEnd = scale and string.find(aiSource, "\nlocal function update(agent:", scale, true)
	local scaleBody = if scale and scaleEnd then string.sub(aiSource, scale, scaleEnd) else ""
	check("updatePartyScale does not know about the rule", #scaleBody > 0 and not has(scaleBody, "StaysDown") and not has(scaleBody, "spared")
		and not has(scaleBody, "holdsFlag"))
end
check("the save schema stays at version 4", has(read("src/shared/ProfileSchema.luau"), "local CURRENT_SCHEMA_VERSION = 4\n"))
check("no client file reads the rule (server only)", (function()
	local function walk(dir: string, out: { string })
		for _, name in fs.readDir(dir) do
			local p = dir .. "/" .. name
			if fs.isDir(p) then walk(p, out) elseif string.sub(name, -5) == ".luau" then table.insert(out, p) end
		end
		return out
	end
	for _, p in walk("src/client", {}) do
		local text = fs.readFile(p)
		if has(text, "StaysDown") or has(text, "SetStaysDownCheck") then return false end
	end
	return true
end)())
local probe = read("tools/probes/m5_04_warden.luau")
check("the probe reports through Log, Stage and Done", has(probe, "script:SetAttribute(\"Done\"") and has(probe, "script:SetAttribute(\"Log\"")
	and has(probe, "script:SetAttribute(\"Stage\""))
check("the probe waits for the Forest's ground before standing the player at the graves",
	has(probe, "\"RegionReadySeconds_\"") and has(probe, "\"AllReadySeconds\""))
check("the probe puts the live flag back and never touches the saved profile", has(probe, "s.Minibosses[FLAG] = had")
	and not has(probe, "RecordMinibossDefeat") and not has(probe, "ProfileStore"))

print(string.format("warden stays down: %d passed, %d failed", passed, failed))
if failed > 0 then
	process.exit(1)
end

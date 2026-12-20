--!nonstrict
-- Cairn's thrown stone (HeaveStone, "Pass the Bowl"): the real BossAttackService throws it and sends ShockwaveLock when he
-- lets go; the real BossEffects flies a boulder from his hand to the landing and bursts it at the server's impact time, at
-- three distances. Server collaborators, the client clock and the floor are stubs; this is not a Studio view of the stone.
-- Run from the project root: lune run tools/test_boss_hurl.luau
local Scene = require("./rig_scene")
local Rules = require("../src/shared/BossEncounterRules")
local Catalog = require("../src/shared/BossAttackCatalog")
local V3, CF = Scene.V3, Scene.CF

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function flat(v): number return V3.new(v.X, 0, v.Z).Magnitude end

-- Server: the real attack service on a simulation clock, in an open hall (nothing takes the stone).
local now = 100
local cues, entities = {}, {}
local Characters = {
	Now = function() return now end,
	GetEntity = function(id) return entities[id] end,
	Entities = function() return entities end,
	Cue = function(kind, id, data) table.insert(cues, { Kind = kind, Source = id, Data = data, Time = now }) end,
}
for _, name in { "StopMoving", "SetGuard", "Face", "ApplyBossAttack", "Teleport" } do Characters[name] = function() end end
local function actor(id: number, kind: string, position, encounter: string?)
	local attributes = { AsuraEncounter = encounter }
	local model = {}
	function model:SetAttribute(key, value) attributes[key] = value end
	function model:GetAttribute(key) return attributes[key] end
	function model:GetDescendants() return {} end -- no hand part: the stone leaves from the server's release point
	entities[id] = { Id = id, Kind = kind, Fighter = { State = "Idle" }, Model = model, Humanoid = { HipHeight = 6 },
		Root = { Position = position, CFrame = CF.new(position), AssemblyLinearVelocity = V3.new(0, 0, 0) } }
	return entities[id]
end
local game = { GetService = function()
	return { AsurasPath = { Shared = { BossTypes = {}, BossEncounterRules = Rules, WorldDefinitions = { Bosses = {}, FogGates = {} } },
		Simulation = { CombatRules = {} } } }
end }
local Motion = { cancel = function() end, clamp = function(_, v) return v end, begin = function() end, approach = function() end,
	step = function() end, partner = function() return nil end }
local Hazards = Scene.load("src/server/Services/BossHazards.luau", { game = game, script = { Parent = { CharacterService = Characters } } })
local Attacks = Scene.load("src/server/Services/BossAttackService.luau", { game = game, script = { Parent = { CharacterService = Characters,
	BossMotion = Motion, BossHazards = Hazards, EncounterHandoff = { defer = function(_, impact) return impact end } } },
	workspace = { Raycast = function() return nil end }, RaycastParams = { new = function() return {} end },
	Enum = { RaycastFilterType = { Exclude = "Exclude" } } })

-- Client: the real BossEffects on a set clock, its frames stepped by hand. `template` is what the server leaves in
-- ReplicatedStorage as HurlStone; this first copy has none, so it throws the FileMesh stand-in.
local clock = 0
local camera = Scene.Instance.new("Folder")
local function client(template)
	return Scene.load("src/client/Controllers/BossEffects.luau", {
		game = { GetService = function(_, name)
			if name == "TweenService" then return { Create = function() return { Play = function() end } end } end
			if name == "Debris" then return { AddItem = function() end } end
			local shared = { AsurasPath = { Shared = { EffectsPreference = { flash = function(v) return v end }, BossAttackCatalog = Catalog } } }
			if template then function shared:FindFirstChild(n) return if n == "HurlStone" then template else nil end end
			return shared
		end },
		script = { Parent = { WorldStateController = {} } },
		workspace = { CurrentCamera = camera, GetServerTimeNow = function() return clock end },
		task = { delay = function() end, cancel = function() end },
		TweenInfo = { new = function() return {} end },
	})
end
local Effects = client(nil)
local function scale(piece): number
	local mesh = piece:FindFirstChildOfClass("SpecialMesh")
	return if mesh then mesh.Scale.X else piece.Size.X / piece.MeshSize.X
end
local function named(name: string): { any }
	local list = {}
	for _, child in camera:GetChildren() do if child.Name == name then table.insert(list, child) end end
	return list
end

local stone
for _, list in Catalog do
	for _, attack in list do if attack.Id == "HeaveStone" then stone = attack end end
end
check("HeaveStone is a Hurl that flies 1 s", stone and stone.Kind == "Hurl" and stone.Flight == 1)

local TITAN, PLAYER = -10, 1
actor(TITAN, "Boss", V3.new(0, 3, 0), "SlumberingTitan")
local state = { LocalId = PLAYER, Get = function(_, id) return entities[id] end }
for _, distance in { 40, 90, 200 } do
	actor(PLAYER, "Player", V3.new(distance, 3, 0))
	now += 20
	local from = #cues + 1
	Attacks.start(TITAN, stone, PLAYER, { [PLAYER] = true }, now)
	-- run the server to the strike, collecting the lock and the strike
	local lock, strike
	for _ = 1, 600 do
		now += 0.01
		Attacks.step(TITAN, now)
		for i = from, #cues do
			if cues[i].Kind == "ShockwaveLock" then lock = lock or cues[i] end
			if cues[i].Kind == "BossStrike" then strike = strike or cues[i] end
		end
		if strike then break end
	end
	local label = string.format(" (player %d studs off)", distance)
	check("the server lets go and strikes" .. label, lock ~= nil and strike ~= nil)
	if not (lock and strike) then continue end
	local d = lock.Data
	local landing = V3.new(d.x, 0, d.z)
	check("it lands at the server's aim, within Travel" .. label, flat(landing) <= stone.Travel + 1e-6
		and math.abs(flat(landing) - math.min(distance, stone.Travel)) < 0.5 and math.abs(strike.Data.x - d.x) < 1e-6)
	check("the lock comes Flight seconds before the impact" .. label, math.abs(d.impact - lock.Time - stone.Flight) < 0.02)
	check("the server strikes at the impact" .. label, strike.Time >= d.impact - 1e-9 and strike.Time < d.impact + 0.02)

	-- The client gets the lock with no latency and flies the stone.
	Effects.clear()
	clock = lock.Time
	Effects.cue({ Kind = "ShockwaveLock", Source = TITAN, Data = d }, state)
	local stones = named("HurlStone")
	local part = stones[1]
	-- the lock is stepped up to 0.01 s after the release, so the stone may already be 1% along
	check("one stone leaves his hand at the lock" .. label, #stones == 1 and flat(part.Position) < 0.02 * flat(landing) + 0.05 and part.Position.Y > 5)
	local apex = 0
	for step = 1, 99 do
		clock = lock.Time + (d.impact - lock.Time) * step / 100
		Effects.step(clock)
		apex = math.max(apex, part.Position.Y)
	end
	check("it arcs over the floor on the way" .. label, apex > 6 and #named("HurlDust") == 0 and part.Parent == camera)
	clock = d.impact - 1e-4
	Effects.step(clock)
	check("it reaches the landing just as the impact comes" .. label, flat(part.Position - landing) < 0.05 and part.Parent == camera)
	clock = d.impact
	Effects.step(clock)
	-- the stone's part goes back to the pool and may come straight out again as a chunk, so read the sizes
	local small = 0
	for _, piece in named("HurlStone") do if scale(piece) < 0.5 then small += 1 end end
	check("it bursts at the impact: the stone goes, dust and six chunks come" .. label, #named("HurlDust") == 1
		and #named("HurlStone") == 6 and small == 6)
	clock = d.impact + 1.2
	Effects.step(clock)
	local inside = true
	for _, chunk in named("HurlStone") do
		if flat(chunk.Position - landing) > (tonumber(d.radius) or 10) then inside = false end
	end
	check("the chunks fall inside the hit radius" .. label, inside)
	clock = d.impact + 3
	Effects.step(clock)
	check("the chunks clear after their life" .. label, #named("HurlStone") == 0)
	for _, dust in named("HurlDust") do dust:Destroy() end
	entities[PLAYER] = nil
end

-- A cue that arrives late starts the stone part of the way along, so it still lands at the server's impact.
do
	local from, to = V3.new(0, 6, 0), V3.new(60, 3, 0)
	local at, t = Effects.hurlAt(from, to, 10, 11, 10.3)
	check("a lock 0.3 s late starts the stone 30% along", math.abs(t - 0.3) < 1e-6 and math.abs(at.X - 18) < 1e-6 and at.Y > 6)
	local landed = Effects.hurlAt(from, to, 10, 11, 11.5)
	check("past the impact it stays on the landing", (landed - to).Magnitude < 1e-6)
end

-- A fight that ends mid-flight takes the stone back.
clock = 0
Effects.cue({ Kind = "ShockwaveLock", Source = TITAN, Data = { kind = "Hurl", move = "HeaveStone", impact = 1, x = 50, y = 0, z = 0,
	ox = 0, oz = 0, radius = 10 } }, state)
check("with no server boulder yet, a FileMesh stone is in flight", #named("HurlStone") == 1
	and named("HurlStone")[1]:FindFirstChildOfClass("SpecialMesh") ~= nil)
Effects.cue({ Kind = "BossHazardCancel", Source = TITAN, Data = {} }, state)
check("the boss's cancel takes it back", #named("HurlStone") == 0)

-- With the server's kit boulder in ReplicatedStorage, the stone and its chunks are clones of it, maps and all, at the same sizes.
do
	local template = Scene.Instance.new("MeshPart")
	template.Name, template.MeshSize, template.Size = "HurlStone", V3.new(19.4, 9.9, 12.1), V3.new(19.4, 9.9, 12.1)
	Scene.Instance.new("SurfaceAppearance").Parent = template
	local Kit = client(template)
	clock = 0
	Kit.cue({ Kind = "ShockwaveLock", Source = TITAN, Data = { kind = "Hurl", move = "HeaveStone", impact = 1, x = 50, y = 0, z = 0,
		ox = 0, oz = 0, radius = 10 } }, state)
	local thrown = named("HurlStone")[1]
	check("the stone is the server's boulder with its maps", thrown and thrown:IsA("MeshPart") and thrown ~= template
		and thrown:FindFirstChildOfClass("SurfaceAppearance") ~= nil and thrown:FindFirstChildOfClass("SpecialMesh") == nil)
	check("at the stand-in's size (scale 0.6)", thrown and math.abs(scale(thrown) - 0.6) < 1e-6 and math.abs(thrown.Size.Y - 5.94) < 1e-3)
	clock = 1
	Kit.step(clock)
	local kit = 0
	for _, piece in named("HurlStone") do if piece:IsA("MeshPart") and scale(piece) < 0.5 then kit += 1 end end
	check("its six chunks are the same boulder, smaller", kit == 6)
	Kit.cue({ Kind = "BossHazardCancel", Source = TITAN, Data = {} }, state)
	for _, piece in named("HurlStone") do piece:Destroy() end
	for _, dust in named("HurlDust") do dust:Destroy() end
end

-- the boulder lands on Cairn's own uploaded burst, not the stock stand-ins (swarm 20 Dec)
local effects = require("@lune/fs").readFile("src/client/Controllers/BossEffects.luau")
check("the landing plays Cairn_BoulderBurst and no stock stand-in", effects:find('Audio.at("Cairn_BoulderBurst"', 1, true) ~= nil
	and effects:find('"GithubHeavyImpact", 0.9', 1, true) == nil)

print(string.format("boss hurl: %d passed, %d failed", passed, failed))
if failed > 0 then error("boss hurl failed") end

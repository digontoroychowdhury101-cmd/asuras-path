--!nonstrict
-- Grandmaster Shen's lake trial (win-106, creator 27 Nov 2026): Shen leaves the Ash Colosseum and fights on the Bellwood lake.
-- He is absent until a player takes the relic in the colossal temple's upper hall; then a crack, a howling wind gathering at the
-- lake's base, and the stilled lake (walkable) holds him until someone steps into the arena.
-- Run: python3 tools/lune_compat.py tools/test_shen_lake.luau
local O = require("../src/shared/Overworld")
local L = require("../src/shared/LandmarkLayout")
local World = require("../src/shared/WorldDefinitions")
local Rules = require("../src/shared/ShenLakeRules")

local passed, failed = 0, 0
local function check(name: string, ok: any)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function inside(b, p) return O.contains(b, p.X, p.Y, p.Z) end
local function count(t) local n = 0 for _ in t do n += 1 end return n end

local bw = L.Landmarks.Bellwood
local lake = O.shenLake()
local shen = World.Bosses.GrandmasterShen
local floor, water = L.basinLevels(bw)
check("the lake trial is data in Overworld", lake ~= nil and lake.Boss == "GrandmasterShen" and lake.Region == "Forest")

-- Shen moved: one live gate, the lake's; the summit colosseum stays as scenery with no fight.
check("Shen fights in the Bellwood", shen.Inactive == nil and shen.Region == "Forest" and shen.FogGate == "Gate_BellwoodLake")
check("one live gate, summoned, no summit gate", count(World.FogGates) == 1 and World.FogGates.Gate_BellwoodLake ~= nil
	and World.FogGates.Gate_BellwoodLake.Summons == true and World.FogGates.Gate_AshColosseum == nil)
check("summit barrier data kept as scenery", O.Barrier.Gate.Id == "Gate_AshColosseum" and O.Barrier.Arena ~= nil)
check("boss arena and spawn are the lake's", shen.Arena == lake.Arena and shen.Spawn == lake.BossSpawn)

-- The arena: open water in front of the colossal temple stair, inside the shore, in the Forest region.
local A = lake.Arena
local corners = {}
for _, s in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
	table.insert(corners, { X = A.Center.X + s[1] * A.Size.X / 2, Z = A.Center.Z + s[2] * A.Size.Z / 2 })
end
local shoreOk = true
for _, c in corners do shoreOk = shoreOk and L.basinEllipse(bw, c.X, c.Z, -20) < 1 end
check("arena inside the shore with 20 studs to spare", shoreOk)
check("arena is in the Forest region", O.regionAt(A.Center.X, water + 3, A.Center.Z) == "Forest")
check("arena is a large field (160+ a side)", A.Size.X >= 160 and A.Size.Z >= 160)
check("arena spans the water: bed under it, room to leap over it",
	A.Center.Y - A.Size.Y / 2 < floor - bw.Basin.Deep and A.Center.Y + A.Size.Y / 2 > water + 40)

-- Stilled water: Shen and the fighters stand on it.
local S = lake.BossSpawn
check("Shen spawns inside the arena", inside(A, S))
check("Shen stands on the stilled surface", math.abs((S.Y - 3) - lake.StillTop) < 1e-6 and lake.StillTop > water and lake.StillTop - water < 1)
local lx, lz = -math.sin(math.rad(S.Yaw)), -math.cos(math.rad(S.Yaw))
local tx, tz = lake.StairToe.X - S.X, lake.StairToe.Z - S.Z
check("Shen faces the temple stair", (lx * tx + lz * tz) / math.sqrt(tx * tx + tz * tz) > 0.95)
check("the vortex is the arena's centre on the water", math.abs(lake.Vortex.X - A.Center.X) < 1e-6 and math.abs(lake.Vortex.Z - A.Center.Z) < 1e-6
	and math.abs(lake.Vortex.Y - water) < 1e-6)

-- The way in: down the stair, along the causeway. Outside is on the causeway short of the arena, Inside on it within.
local G = lake.Gate
local field = G.Field or G.Trigger -- the wide ring (AsuraWideLake, tools/test_wide_lake.luau) has a smaller trigger inside it
check("gate trigger covers the water surface", field.Size.X == A.Size.X and field.Size.Z == A.Size.Z
	and G.Boss == "GrandmasterShen" and G.Id == "Gate_BellwoodLake")
check("submerged swimmers do not start the fight", not inside(G.Trigger, { X = S.X, Y = water - 5, Z = S.Z }))
check("Inside is in the arena", inside(A, G.Inside))
check("Outside is out of the arena", not inside(A, G.Outside))
local function flat(a, b) return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2) end
check("Outside is at the stair toe (causeway)", flat(G.Outside, lake.StairToe) <= 20)
check("Inside is on the causeway, 30-60 studs on from the toe", flat(G.Inside, lake.StairToe) >= 30 and flat(G.Inside, lake.StairToe) <= (if A.Radius then 70 else 60))

-- Clear of the gate towers and the colossal temple's base.
local gate = L.gateSpot(bw)
local nearestGate = math.huge
for _, c in corners do nearestGate = math.min(nearestGate, flat(c, gate)) end
local gx = math.clamp(gate.X, A.Center.X - A.Size.X / 2, A.Center.X + A.Size.X / 2)
local gz = math.clamp(gate.Z, A.Center.Z - A.Size.Z / 2, A.Center.Z + A.Size.Z / 2)
check("arena clear of the gate towers' footprint", (if A.Radius then flat(A.Center, gate) - A.Radius else flat({ X = gx, Z = gz }, gate)) >= bw.Basin.Gate.Radius)
check("stair toe is outside the arena", not inside(A, { X = lake.StairToe.X, Y = water + 3, Z = lake.StairToe.Z }))

-- The relic: on the colossal temple's upper hall floor, far above the lake.
local temple = L.templeSpot(bw, bw.Basin.ColossalTemple)
check("relic stands on the upper hall floor", math.abs(lake.Relic.Y - (temple.Y + bw.Basin.ShenLake.Relic.Rise)) < 1e-6 and lake.Relic.Y - water > 100)
check("relic is inside the hall, behind the stair head", flat(lake.Relic, temple) <= 130 and flat(lake.Relic, lake.StairToe) > 300)

-- The objective leading to the relic is checked in tools/test_objectives_overworld.luau (it needs that harness's Objectives inline).

-- State machine: Dormant -> Summoning (relic) -> Stilled (after SummonSeconds) -> Fight (arena entered) -> Stilled (wipe) / Dormant (felled).
check("crack then wind, both inside the summoning", Rules.CrackAt > 0 and Rules.WindAt > Rules.CrackAt and Rules.SummonSeconds > Rules.WindAt)
check("relic summons only from Dormant", Rules.step("Dormant", "Relic", 0) == "Summoning" and Rules.step("Stilled", "Relic", 0) == "Stilled"
	and Rules.step("Fight", "Relic", 0) == "Fight")
check("summoning stills the lake on time", Rules.step("Summoning", "Tick", Rules.SummonSeconds - 0.1) == "Summoning"
	and Rules.step("Summoning", "Tick", Rules.SummonSeconds) == "Stilled")
check("only the stilled lake starts the fight", Rules.step("Stilled", "Enter", 0) == "Fight" and Rules.step("Dormant", "Enter", 0) == "Dormant"
	and Rules.step("Summoning", "Enter", 1) == "Summoning")
check("a wipe leaves Shen waiting in the storm", Rules.step("Fight", "Wipe", 0) == "Stilled")
check("Shen felled: the lake sleeps", Rules.step("Fight", "Felled", 0) == "Dormant")
check("no summoner left: the lake sleeps", Rules.step("Stilled", "Abandoned", 0) == "Dormant" and Rules.step("Summoning", "Abandoned", 1) == "Dormant"
	and Rules.step("Fight", "Abandoned", 0) == "Fight")
check("walkable only while stilled or fighting", Rules.walkable("Stilled") and Rules.walkable("Fight") and not Rules.walkable("Summoning")
	and not Rules.walkable("Dormant"))

-- The stilled lake's invisible floor must not sound like stone (12 Dec: Slate played the stone step take on the water).
local Sfx = require("../src/shared/SfxCues")
local fs = require("@lune/fs") -- never through pcall: the runner here does not see it, and what follows was skipped without a word until 26 Dec 2026
do
	local arenas = fs.readFile("src/server/Services/BossArenas.luau")
	local still = string.match(arenas, 'Stillwater".-Arenas%.still%(boss%.Id, false%)') or ""
	local material = string.match(still, "still%.Material = Enum%.Material%.(%a+)")
	check("stilled lake floor has a non-stone, non-snow material", material ~= nil and Sfx.stepKey(material) == nil)
	check("stilled lake floor is tagged as a water step surface", string.find(still, 'SetAttribute("AsuraStepSurface", "Water")', 1, true) ~= nil)
end

-- The dark, flat water belongs to whoever is at the lake, and never stays behind (ShenLakeController.Surface).
do
	local Scene = require("./rig_scene")
	local function rgb(r, g, b) return { R = r / 255, G = g / 255, B = b / 255 } end
	local map = { WaterWaveSize = 0.06, WaterWaveSpeed = 4, WaterReflectance = 0.5, WaterTransparency = 0.46, WaterColor = rgb(31, 69, 68) }
	local terrain, tick = table.clone(map), nil
	local camera = { CFrame = { Position = Scene.V3.new(lake.Vortex.X, lake.Vortex.Y, lake.Vortex.Z) } }
	local phase, listener, newInstance, waking = nil, nil, nil, false -- waking: his awakening is played as a scene
	local mark, marked = nil, nil
	local me = { GetAttribute = function() return mark end, SetAttribute = function(_, _, v) mark = v; marked() end,
		GetAttributeChangedSignal = function() return { Connect = function(_, fn) marked = fn; return { Disconnect = function() end } end } end }
	local world = { Terrain = terrain, CurrentCamera = camera, GetAttribute = function() return phase end, GetServerTimeNow = function() return 100 end,
		GetAttributeChangedSignal = function() return { Connect = function(_, fn) listener = fn; return { Disconnect = function() end } end } end }
	local anything = setmetatable({}, { __index = function() return {} end })
	local shared = { ShenLakeRules = Rules, Overworld = O, PresentationAssets = { Textures = {}, Audio = {} }, EffectsPreference = {}, LandmarkLayout = { WideLake = false },
		AnselmScenes = setmetatable({ on = function() return waking end }, { __index = require("../src/shared/AnselmScenes") }), BossVoiceCues = require("../src/shared/BossVoiceCues"), BossAnimationRules = { Contacts = { GrandmasterShen = { HesitantMoon = { 1 } } } } }
	shared.WaitForChild = function(_, name) return shared[name] end
	local folder = { WaitForChild = function() return shared end }
	local Lake = Scene.load("src/client/Controllers/ShenLakeController.luau", {
		Instance = { new = function(class) return newInstance(class) end },
		game = { GetService = function(_, name)
			if name == "Workspace" then return world end
			if name == "Players" then return { LocalPlayer = me } end
			if name == "ReplicatedStorage" then return { WaitForChild = function() return folder end } end
			return anything
		end }, Color3 = { fromRGB = rgb }, script = { Parent = anything },
		NumberSequence = { new = function() end }, NumberSequenceKeypoint = { new = function() end }, ColorSequence = { new = function() end },
		task = { spawn = function(fn) tick = coroutine.create(fn); coroutine.resume(tick); return tick end, wait = coroutine.yield, cancel = function() end,
			delay = function() return {} end } })
	local storms, cleared = 0, 0
	Lake.Gather, Lake.Collapse, Lake.ClearStorm = function() storms += 1 end, function() end, function() cleared += 1 end
	local function second() assert(coroutine.resume(tick)) end
	local function be(state) phase = state .. ":90"; listener() end
	local function is(want)
		for k, v in want do
			local now = terrain[k]
			if type(v) == "number" then if math.abs(now - v) > 1e-6 then return false end elseif now.R ~= v.R then return false end
		end
		return true
	end
	local glass = { WaterWaveSize = 0, WaterWaveSpeed = 0, WaterReflectance = 1, WaterTransparency = 0.12, WaterColor = rgb(9, 17, 19) }
	local home = camera.CFrame.Position
	local controller = Lake.new({ State = { Entities = {} } })
	check("the sleeping lake leaves the map's water alone", is(map))
	be("Stilled")
	check("the stilled lake is dark, flat glass", is(glass))
	check("who does not see him come up has the storm", storms == 1)
	be("Dormant"); be("Summoning")
	check("and the open lake while he is called", is(map))
	storms, cleared = 0, 0
	me:SetAttribute("AsuraAnselmWoke", true)
	check("who sees him come up has a smooth lake at once, the storm gone", is(glass) and cleared == 1 and storms == 0)
	be("Stilled"); be("Fight"); be("Stilled")
	check("and none until the lake sleeps, a lost fight included", storms == 0)
	me:SetAttribute("AsuraAnselmWoke", nil)
	check("the scene broke off: the storm after all", storms == 1)
	me:SetAttribute("AsuraAnselmWoke", true); shared.BossVoiceCues.said("GrandmasterShen", "Intro"); be("Dormant")
	check("a word he said to nobody's fight is forgotten with it: the next fight says it", shared.BossVoiceCues.beat("BossIntro", { boss = "GrandmasterShen" }) == "Intro")
	check("the sleeping lake forgets it", mark == nil and is(map))
	storms = 0; be("Stilled")
	check("and the next time the storm is there", storms == 1)
	camera.CFrame = { Position = home + Scene.V3.new(4000, 0, 0) }
	second()
	check("a player who leaves gets the map's water back", is(map))
	camera.CFrame = { Position = home }
	second()
	check("and the glass again on coming back", is(glass))
	-- a spell void opens over the glass, the fight ends inside it, the void closes and writes back what it found
	local found = { WaterTransparency = terrain.WaterTransparency, WaterReflectance = terrain.WaterReflectance, WaterWaveSize = terrain.WaterWaveSize }
	terrain.WaterTransparency, terrain.WaterReflectance, terrain.WaterWaveSize = 1, 0, 0
	be("Dormant")
	check("the void's own water is left alone", terrain.WaterTransparency == 1 and terrain.WaterReflectance == 0)
	for k, v in found do terrain[k] = v end
	second()
	check("glass written back after the fight does not stay", is(map))
	-- the ruins of the wide ring: heard once, by whoever is there in the moment the server lets them go
	local heard, calls = 0, Lake.Sinking
	Lake.Sinking = function() heard += 1 end
	local function told(state, at) phase = state .. ":" .. at; listener() end
	told("Stilled", 99.5)
	check("the ruins are heard as the lake grows still", heard == 1)
	told("Fight", 99.6); told("Stilled", 99.7)
	check("not again after a lost fight: they are down already", heard == 1)
	told("Dormant", 99.8); told("Stilled", 60)
	check("and not by whoever comes when it is over", heard == 1)
	told("Dormant", 99.8); waking = true; told("Summoning", 99.9)
	check("with his awakening they sink, and are heard, nine seconds earlier", heard == 2)
	told("Stilled", 100)
	check("and once only", heard == 2)
	told("Dormant", 99.8); told("Summoning", 99.9); me:SetAttribute("AsuraAnselmWoke", true)
	check("who sees the scene hears them once too, though its mark comes a moment later", heard == 3)
	waking = false
	Lake.Sinking = calls
	local played, made, faded, later = {}, 0, {}, {}
	local quiet = { Near = function() return true end, Fade = function(_, s, volume) table.insert(faded, { s, volume }) end, Later = function(_, at, fn) later[at] = fn end,
		ClearCrack = function() made -= 1 end }
	Lake.Sinking(quiet)
	check("without the wide ring there is nothing to hear", quiet.CrackSounds == nil)
	shared.LandmarkLayout.WideLake = true
	shared.PresentationAssets.Audio.Cairn_RipHeave, shared.PresentationAssets.Audio.Cairn_RockGrow, shared.PresentationAssets.Audio.BasinWaterfall = "tear", "grind", "water"
	newInstance = function(class) made += if class == "Folder" then 1 else 0; return { Play = function(s) table.insert(played, s) end } end
	Lake.Sinking(quiet)
	check("stone at once, the water rising after it, all of it gone after the ruins", #played == 3 and played[1].SoundId == "tear" and played[1].Volume > 1
		and played[2].TimePosition == 0.12 and played[3].Volume == 0 and faded[1][1] == played[3] and faded[1][2] == 4)
	later[2.8](); later[4.5]()
	check("every sound fades and is cleared", #faded == 4 and faded[2][2] == 0 and faded[3][2] == 0 and faded[4][2] == 0 and made == 0)
	check("the three sounds are ones the game has", (function()
		local source = fs.readFile("src/shared/PresentationAssets.luau")
		for _, name in { "Cairn_RipHeave", "Cairn_RockGrow", "BasinWaterfall" } do if not string.find(source, name .. ' = "rbxassetid://%d+"') then return false end end
		return true
	end)())
	be("Fight")
	controller:Destroy()
	check("leaving the game world puts the map's water back", is(map))
end

print(string.format("shen lake: %d passed, %d failed", passed, failed))
if failed > 0 then error("shen lake checks failed") end

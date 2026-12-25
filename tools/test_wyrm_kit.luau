--!nonstrict
-- The Azure Wyrm's fight kit on the server: the real BossAttackService runs each Wyrm move against stubbed collaborators
-- (CharacterService, BossMotion, a simulation clock). It checks marks, strikes, the vanish, the breath sweep, the wing gust,
-- the orbit dive and cancels. It does not show the client effects or the flight in Studio.
-- Run from the project root: lune run tools/test_wyrm_kit.luau
local Roblox = require("@lune/roblox") :: any -- a direct @lune import also puts this suite in lune_compat --all (verify_all)
local Scene = require("./rig_scene")
local Rules = require("../src/shared/BossEncounterRules")
local Catalog = require("../src/shared/BossAttackCatalog")
local V3, CF = Scene.V3, Scene.CF

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function near(a: number, b: number, tolerance: number?): boolean return math.abs(a - b) <= (tolerance or 1e-6) end

local now = 100
local cues, entities, hits, areas, teleports, orbits, carries = {}, {}, {}, {}, {}, {}, {}
local areaResult: { [number]: string } = {}
local Characters = {
	Now = function() return now end,
	GetEntity = function(id) return entities[id] end,
	Cue = function(kind, id, data) table.insert(cues, { Kind = kind, Source = id, Data = data, Time = now }) end,
	ApplyBossAttack = function(source, target, damage, posture, kind, above)
		table.insert(hits, { Target = target, Damage = damage, Kind = kind, Above = above, Time = now }); return "Hit"
	end,
	ApplyArea = function(source, target, damage, posture, unblockable)
		table.insert(areas, { Target = target, Damage = damage, Unblockable = unblockable }); return areaResult[target] or "Hit"
	end,
	Teleport = function(id, cframe) table.insert(teleports, { Id = id, At = cframe.Position, Look = cframe.LookVector, Time = now }) end,
}
for _, name in { "StopMoving", "SetGuard", "Face" } do Characters[name] = function() end end
local heard: (any) -> () = function() end
Characters.Subscribe = function(listener) heard = listener; return function() end end
local function actor(id: number, kind: string, position, encounter: string?)
	local attributes = { AsuraEncounter = encounter }
	local model = { Parent = true }
	function model:SetAttribute(key, value) attributes[key] = value end
	function model:GetAttribute(key) return attributes[key] end
	function model:PivotTo(cframe) entities[id].Root.Position = cframe.Position end
	entities[id] = { Id = id, Kind = kind, Fighter = { State = "Idle", InvulnerableUntil = -math.huge }, Model = model,
		Humanoid = { HipHeight = 6 }, Root = { Position = position, CFrame = CF.new(position), Size = V3.new(4, 4, 4), AssemblyMass = 10, AssemblyLinearVelocity = V3.zero } }
	return entities[id]
end

-- The court: floor at 0 (spawn Y 3), a 440-stud square around the origin.
-- As in the real World, its places are plain tables: arithmetic on them fails here as it would in the game.
local World = { Bosses = { AzureWyrm = { Spawn = { X = 0, Y = 3, Z = 0 }, Arena = { Center = { X = 0, Y = 3, Z = 0 }, Size = { X = 440, Y = 100, Z = 440 } } } }, FogGates = {} }
local made, debris = {}, {}
local FakeInstance = { new = function(class)
	local i = { ClassName = class, Destroyed = false }
	function i:Destroy() self.Destroyed = true end
	table.insert(made, i)
	return i
end }
local game = { GetService = function(_, name)
	if name == "Debris" then return { AddItem = function(_, item, life) table.insert(debris, { Item = item, Life = life }) end } end
	return { AsurasPath = { Shared = { BossTypes = {}, BossEncounterRules = Rules, WorldDefinitions = World, BossAttackCatalog = Catalog } } }
end }
local leans, walks, turns, turned, faces = {}, {}, 0, nil :: number?, {}
local Motion = {
	cancel = function() end, clamp = function(_, v) return v end, begin = function(_, _, to, _, _, _, face) table.insert(walks, to); table.insert(faces, face or false) end, step = function() end,
	approach = function(_, _, aim) return aim end,
	turn = function(_, seconds) turns += 1; turned = seconds end,
	lean = function(id, most) table.insert(leans, most) end,
	carry = function(_, velocity) table.insert(carries, velocity) end, -- the Orbit dive leaves at the lap's speed (w29q)
	orbit = function(id, center, radius, laps, speed, t) table.insert(orbits, { Center = center, Radius = radius, Laps = laps }); return t + 6 end,
}
local Attacks = Scene.load("src/server/Services/BossAttackService.luau", { game = game, Instance = FakeInstance, script = { Parent = {
	CharacterService = Characters, BossMotion = Motion, BossHazards = {}, EncounterHandoff = { defer = function(_, impact) return impact end } } } })

local moves = {}
for _, a in Catalog.Wyrm do moves[a.Id] = a end
local WYRM, P1, P2, P3 = -40, 1, 2, 3
local function since(kind: string, from: number, stage: string?)
	local out = {}
	for i = from, #cues do
		if cues[i].Kind == kind and (stage == nil or cues[i].Data.stage == stage) then table.insert(out, cues[i]) end
	end
	return out
end
local function hitsOn(target: number, from: number): number
	local n = 0
	for i = from, #hits do if hits[i].Target == target then n += 1 end end
	return n
end
-- Runs the attack's steps every 0.02 s from now to `to`.
local function run(to: number) while now < to - 1e-9 do now += 0.02; Attacks.step(WYRM, now) end end
local function reset()
	Attacks.cancel(WYRM)
	now += 20
	table.clear(entities)
	actor(WYRM, "Boss", V3.new(0, 14, 0), "AzureWyrm")
	actor(P1, "Player", V3.new(60, 3, 0))
	actor(P2, "Player", V3.new(-60, 3, 0))
end

-- 1. The kit: six moves, all thunder (the client draws thunder azure and white, never red); the lightning is wider than its marks.
check("the Wyrm has six moves", #Catalog.Wyrm == 6)
for _, id in { "Orbit", "AzureTail", "WingSweep", "DescendingThunder", "StormVanish", "HeavenlyBreathRun" } do
	check(id .. " is in the kit and is thunder", moves[id] ~= nil and moves[id].Element == "Thunder")
end
check("the storm vanish deals no damage itself", moves.StormVanish.Damage == 0)

-- 2. Descending thunder: seven marks, the first under the target, none overlapping; one strike every interval; one hit per mark.
reset()
local thunder = moves.DescendingThunder
local from, hitFrom = #cues + 1, #hits + 1
Attacks.start(WYRM, thunder, P1, { [P1] = true }, now)
local impact = Rules.impact(now, thunder.Windup)
local tell, marks = since("Telegraph", from), since("BossHazard", from, "mark")
check("one telegraph and six more marks", #tell == 1 and #marks == 6 and tell[1].Data.stage == "mark")
check("the first mark is under the target", tell[1] and near(tell[1].Data.x, 60) and near(tell[1].Data.z, 0) and near(tell[1].Data.y, 0))
local points = { V3.new(tell[1].Data.x, 0, tell[1].Data.z) }
for _, c in marks do table.insert(points, V3.new(c.Data.x, 0, c.Data.z)) end
local apart = true
for i = 1, #points do for j = i + 1, #points do if (points[i] - points[j]).Magnitude < thunder.Radius * 2 then apart = false end end end
check("no two marks overlap", apart)
local timed = true
for i, c in marks do if not near(c.Data.impact, impact + i * thunder.Interval) then timed = false end end
check("each later mark lands one interval after the last", timed)
check("the model shows the telegraph", entities[WYRM].Model:GetAttribute("AsuraTelegraph") ~= nil)
check("the last impact covers the whole volley", near(Attacks.lastImpact(WYRM), impact + 6 * thunder.Interval))
run(impact + 6 * thunder.Interval + 0.05)
local strikes = since("BossHazard", from, "strike")
check("seven strikes", #strikes == 7)
check("the target under the first mark is hit once, by the thunder", hitsOn(P1, hitFrom) == 1 and hits[hitFrom].Kind == "Leap" and hits[hitFrom].Damage == thunder.Damage)
run(now + 1.3)
check("the volley ends", Attacks.lastImpact(WYRM) == nil)

-- 3. A cancel mid-volley: one hazard cancel named for the Wyrm; later steps send nothing.
reset()
from = #cues + 1
Attacks.start(WYRM, thunder, P1, { [P1] = true }, now)
impact = Rules.impact(now, thunder.Windup)
run(impact + 0.3)
entities[WYRM].Fighter.State = "StanceBroken"
run(now + 0.5)
local cancels = since("BossHazardCancel", from)
check("a stagger mid-volley sends one cancel for the Wyrm", #cancels == 1 and cancels[1].Data.boss == "AzureWyrm" and cancels[1].Data.move == "DescendingThunder")

-- 4. Storm vanish: he rises, is untouchable only while gone, and arrives on the flank of the target's side of the court.
reset()
from = #cues + 1
local vanish = moves.StormVanish
local wyrm = entities[WYRM]
Attacks.start(WYRM, vanish, P1, { [P1] = true }, now)
local departs = now + vanish.Duration
check("he can be hit while he rises", wyrm.Fighter.InvulnerableUntil == -math.huge)
run(departs + 0.05)
check("gone into the storm, he cannot be hit", wyrm.Fighter.InvulnerableUntil > now)
local stages = {}
for _, c in since("BossTeleport", from) do table.insert(stages, c.Data.stage) end
check("the depart and warn cues are sent", stages[1] == "depart" and stages[2] == "warn")
local arrival = since("BossTeleport", from, "warn")[1]
run(arrival.Data.impact + 0.05)
local landed = teleports[#teleports]
check("he reappears at his warned point on the floor", landed and landed.Id == WYRM and near(landed.At.X, arrival.Data.x) and near(landed.At.Z, arrival.Data.z))
check("the arrival is inside the court", landed and math.abs(landed.At.X) <= 220 and math.abs(landed.At.Z) <= 220)
run(now + 1)
check("protection ends with the move", wyrm.Fighter.InvulnerableUntil == -math.huge)
reset()
wyrm = entities[WYRM]
Attacks.start(WYRM, vanish, P1, { [P1] = true }, now)
run(now + vanish.Duration + 0.1)
Attacks.cancel(WYRM)
check("a cancel while he is gone gives back his prior protection", wyrm.Fighter.InvulnerableUntil == -math.huge)

-- 5. Heavenly breath: the beam sweeps once across the arc; each fighter in its path is hit once; behind him, never.
reset()
entities[P2].Root.Position = V3.new(-100, 3, 0)
actor(P3, "Player", V3.new(100 * math.cos(math.rad(30)), 3, 100 * math.sin(math.rad(30))))
entities[P1].Root.Position = V3.new(100, 3, 0)
local breath = moves.HeavenlyBreathRun
hitFrom = #hits + 1
Attacks.start(WYRM, breath, P1, { [P1] = true, [P2] = true, [P3] = true }, now)
impact = Rules.impact(now, breath.Windup)
check("the breath's last impact is its full sweep", near(Attacks.lastImpact(WYRM), impact + breath.Duration))
run(impact + breath.Duration + 0.1)
check("the target ahead is hit once", hitsOn(P1, hitFrom) == 1)
check("a fighter 30 degrees off the line is hit once", hitsOn(P3, hitFrom) == 1)
check("a fighter behind him is never hit", hitsOn(P2, hitFrom) == 0)
check("the beam is a breath", hits[hitFrom] and hits[hitFrom].Kind == "Breath")

-- 6. Wing sweep: a gust pushes a hit fighter outward from the court's centre; a fighter who defends it is not pushed.
reset()
entities[P1].Root.Position = V3.new(30, 3, 0)
entities[P2].Root.Position = V3.new(30, 3, 10)
areaResult = { [P1] = "Hit", [P2] = "Deflected" }
table.clear(made)
local wing = moves.WingSweep
Attacks.start(WYRM, wing, P1, { [P1] = true, [P2] = true }, now)
run(Rules.impact(now, wing.Windup) + 0.05)
local gusts = {}
for _, i in made do if i.ClassName == "Attachment" then table.insert(gusts, i) end end
check("both fighters in the wing's arc face it as perilous", #areas >= 2 and areas[#areas].Unblockable == true)
check("one gust, on the fighter who was hit", #gusts == 1 and gusts[1].Parent == entities[P1].Root)
local push = nil
for _, i in made do if i.ClassName == "LinearVelocity" then push = i end end
check("the gust pushes outward", push and push.PlaneVelocity.X > 0 and near(push.PlaneVelocity.Y, 0, 1e-3))
Attacks.cancel(WYRM)
check("a cancel removes the gust", gusts[1] and gusts[1].Destroyed)

-- 6b. The gust stops at the fight box's edge (220 from the centre, 42 short of the open rim): a hit 10 studs inside the
-- edge is carried 10 studs, not the full 40, and a hit at the edge is not pushed at all.
for _, case in { { x = 210, carry = 10 }, { x = 220, carry = 0 } } do
	reset()
	entities[WYRM].Root.Position = V3.new(case.x - 25, 3, 0)
	entities[P1].Root.Position = V3.new(case.x, 3, 0)
	entities[P2].Root.Position = V3.new(case.x, 3, 400)
	areaResult = { [P1] = "Hit", [P2] = "Deflected" }
	table.clear(made)
	table.clear(areas)
	Attacks.start(WYRM, wing, P1, { [P1] = true }, now)
	run(Rules.impact(now, wing.Windup) + 0.05)
	local edgePush = nil
	for _, i in made do if i.ClassName == "LinearVelocity" then edgePush = i end end
	local carried = if edgePush then edgePush.PlaneVelocity.X * 0.4 else 0
	check(string.format("a wing gust %d studs from the centre carries the fighter %d studs, to the box edge at most", case.x, case.carry),
		near(carried, case.carry, 0.05) and (case.carry > 0) == (edgePush ~= nil), { carried = carried })
	check("the edge hit still lands its damage", areas[#areas] ~= nil and areas[#areas].Target == P1)
	Attacks.cancel(WYRM)
end

-- 7. Orbit: a lap at no more than the court's half width, then a dive at the target with its own telegraph.
reset()
entities[P1].Root.Position = V3.new(80, 3, 40)
from = #cues + 1
local orbit = moves.Orbit
Attacks.start(WYRM, orbit, P1, { [P1] = true }, now)
local lap = orbits[#orbits]
check("one lap around the court centre, high above the floor", lap and lap.Laps == 1 and lap.Radius <= 220 and near(lap.Center.X, 0) and near(lap.Center.Y, orbit.OrbitHeight))
run(now + 6.05)
local dive = since("Telegraph", from, "dive")[1]
check("after the lap he warns of a dive at the target", dive and near(dive.Data.x, 80) and near(dive.Data.z, 40))
check("the dive leaves level at the lap's 60 studs/s", #carries == 1 and near(carries[1].Magnitude, 60, 1e-3) and near(carries[1].Y, 0))
hitFrom = #hits + 1
run(dive.Data.impact + 0.05)
check("the dive hits the target it marked", hitsOn(P1, hitFrom) == 1)
-- TIMING_CONTRACT 5.6 row 17: after the dive he stays open for the catalog's Recovery (2.5 s) from the strike, hittable
check("the Orbit row carries a 2.5 s recovery", orbit.Recovery == 2.5)
check("he stays in the dive's recovery 2.5 s from the strike", near(Attacks.lastImpact(WYRM), dive.Data.impact + 2.5, 0.03))
check("he can be hit during the recovery", entities[WYRM].Fighter.InvulnerableUntil == -math.huge)
run(Attacks.lastImpact(WYRM) + 0.05)
check("the recovery ends the move", Attacks.lastImpact(WYRM) == nil)
check("the tail and the wing sweep keep the 1.35 s default", moves.AzureTail.Recovery == nil and moves.WingSweep.Recovery == nil)

-- 8. Other bosses never take the Wyrm's path: a Titan move with the same id shape runs the common code.
reset()
actor(-50, "Boss", V3.new(0, 3, 0), "SlumberingTitan")
local ok = pcall(Attacks.start, -50, Catalog.Titan[1], P1, { [P1] = true }, now)
check("a non-Wyrm boss starts without the Wyrm path", ok)

-- 9. The client: BossEffects hands every staged Wyrm cue to WyrmEffects, and WyrmEffects draws white-hot and iron grey (never red, never blue).
local wyrmCues = {}
for _, c in cues do if c.Source == WYRM and c.Data.stage ~= nil then table.insert(wyrmCues, c) end end
local routed = {}
local fakeWyrm = { IsA = function() return true end, cue = function(cue) table.insert(routed, cue) end }
local wyrmModel = Scene.Instance.new("Model")
wyrmModel:SetAttribute("AsuraEncounter", "AzureWyrm")
local wyrmActor = { Model = wyrmModel, Root = nil }
local Router = Scene.load("src/client/Controllers/BossEffects.luau", {
	game = { GetService = function(_, name)
		if name == "TweenService" then return { Create = function() return { Play = function() end } end } end
		if name == "Debris" then return { AddItem = function() end } end
		return { AsurasPath = { Shared = { EffectsPreference = { flash = function(v) return v end }, BossAttackCatalog = Catalog } } }
	end },
	script = { Parent = { WorldStateController = {}, FindFirstChild = function(_, name) return if name == "WyrmEffects" then fakeWyrm else nil end } },
	workspace = { CurrentCamera = Scene.Instance.new("Folder") },
	task = { delay = function() return {} end, cancel = function() end },
	TweenInfo = { new = function() return {} end },
})
local clientState = { LocalId = 99, Get = function(_, id) return if id == WYRM then wyrmActor else nil end }
for _, c in wyrmCues do Router.cue({ Kind = c.Kind, Source = c.Source, Data = c.Data, Time = c.Time }, clientState) end
check("BossEffects routes every staged Wyrm cue to WyrmEffects", #wyrmCues > 20 and #routed == #wyrmCues)

local camera = Scene.Instance.new("Camera")
camera.CFrame = CF.new(0, 40, 0)
local clock = 0
local Wyrm = Scene.load("src/client/Controllers/WyrmEffects.luau", {
	game = { GetService = function(_, name)
		if name == "RunService" then return { RenderStepped = { Connect = function() return { Disconnect = function() end } end } } end
		if name == "Debris" then return { AddItem = function() end } end
		return { AsurasPath = { Shared = { EffectsPreference = { flash = function(v) return v end } } } }
	end },
	workspace = { CurrentCamera = camera, GetServerTimeNow = function() return clock end },
	Random = { new = function(seed)
		local state = seed % 2147483647 + 1
		return { NextNumber = function(_, lo, hi)
			state = (state * 16807) % 2147483647
			return (lo or 0) + ((hi or 1) - (lo or 0)) * state / 2147483647
		end }
	end },
	ColorSequence = Roblox.ColorSequence, NumberSequence = Roblox.NumberSequence, NumberSequenceKeypoint = Roblox.NumberSequenceKeypoint,
	NumberRange = Roblox.NumberRange, ColorSequenceKeypoint = Roblox.ColorSequenceKeypoint,
})
-- a no-op Emit lets each stage run past its first burst (the arrival bursts its cloud first, so nothing after it ran)
Roblox.implementMethod("ParticleEmitter", "Emit", function() end)
local tracked = 0
local stagesDrawn = {}
for _, c in wyrmCues do
	clock = c.Time
	local before = #camera:GetDescendants()
	local d = c.Data
	-- Lune's ParticleEmitter has no Emit: that call (the storm cloud's burst) is the one error allowed here.
	local ok, err = pcall(Wyrm.cue, { Kind = c.Kind, Source = c.Source, Data = d, Time = c.Time }, V3.new(d.x or 0, d.y or 0, d.z or 0),
		wyrmActor, nil, function() tracked += 1 end, {})
	if not ok and not string.find(tostring(err), "'Emit'", 1, true) then check("WyrmEffects runs " .. tostring(d.stage) .. ": " .. tostring(err), false) end
	if #camera:GetDescendants() > before then stagesDrawn[d.stage] = true end
end
check("marks, strikes, the breath sweep and the vanish all draw", stagesDrawn.mark and stagesDrawn.strike and stagesDrawn.sweep
	and stagesDrawn.depart and stagesDrawn.arrive)
-- film J (16 Dec): the arrival lands as a pillar with side bolts to the stone, and leaves a scar and ash behind
local arrival = camera:FindFirstChild("WyrmArrival", true)
local arrivalCores = 0
for _, s in (if arrival then arrival:GetDescendants() else {}) do
	if s.Name == "BoltCore" then arrivalCores += 1 end
end
check("the arrival strikes with side bolts and leaves a scar and ash (" .. arrivalCores .. " core legs)", arrival ~= nil
	and arrivalCores >= 3 + 3 * 3 and arrival:FindFirstChild("ArrivalScar", true) ~= nil and arrival:FindFirstChild("ArrivalAsh", true) ~= nil)
-- film K (agy 5/10): it falls from the sky through the cloud inside a column of light, and a shockwave and dust wall roll out
local waves = 0
for _, s in (if arrival then arrival:GetDescendants() else {}) do if s.Name == "ArrivalWave" then waves += 1 end end
check("the arrival falls from the sky in a column and throws a ring and a dust wall", arrival ~= nil and arrivalCores >= 3 + 3 * 3 + 4
	and arrival:FindFirstChild("ArrivalColumn", true) ~= nil and waves == 4 and arrival:FindFirstChild("ArrivalWall", true) ~= nil)
-- The thunder's layers (orchestrator, 11 Dec): dark body and sleeve, a white-hot core (no flat rays: they read as hard
-- white wedges in Studio), the bolt's 16 legs, and the sky light the mark's lamp hands on to. Over the volley one storm eye
-- (creator 11 Dec, the moon bar; pass 2): two banded walls and no core (no orb), eight rim arcs, grit, the payoff wave,
-- rain and its lamp.
local names = {}
for _, item in camera:GetDescendants() do names[item.Name] = (names[item.Name] or 0) + 1 end
-- Beam.TextureSpeed is 1 by default: a picture laid once over its strip slides off its end and comes in again behind (24 Dec, Hester's cracks).
local slides = {}
for _, item in camera:GetDescendants() do
	if item:IsA("Beam") and item.TextureMode.Name == "Stretch" and item.TextureSpeed ~= 0 then slides[item.Name] = true end
end
slides.EyeArc = nil -- the storm eye's arcs crawl round it on purpose
check("no other picture laid once over its strip slides along it: " .. tostring(next(slides)), next(slides) == nil)
local strikesDrawn = names.ThunderBody or 0
local eyes = names.ThunderEye or 0
check(string.format("each thunder volley opens one storm eye with its two walls, no core, rim arcs, grit, wave, rain and lamp (%d eyes)", eyes),
	eyes >= 1 and names.EyeSpin == eyes and names.EyeBand == eyes and names.EyeCore == nil and names.EyeArc == 8 * eyes
		and names.EyeGrit == eyes and names.EyeWave == eyes and names.EyeRain == eyes and names.EyeLamp == eyes and names.ThunderGather == nil)
check(string.format("each thunder strike draws its ring tell, body, sleeve, core, ash, sky light and a 16-leg bolt; no rays or halo (%d strikes)", strikesDrawn),
	strikesDrawn >= 1 and names.ThunderSleeve == strikesDrawn and names.ThunderCore == strikesDrawn and names.ThunderRay == nil
		and (names.ThunderTell or 0) >= strikesDrawn and names.ThunderAsh == strikesDrawn and names.BoltHalo == nil
		and names.SkyLight == strikesDrawn and (names.SkyLamp or 0) >= strikesDrawn and (names.BoltCore or 0) >= 16)
-- The eye fits his clip (Wyrm chat, 11 Dec): clear of his raised wings, opening with the rear, and the heavy bolt is the
-- first, on the player's spot, called by the roar (the circle round it carries the rhythm).
do
	local source = require("@lune/fs").readFile("src/client/Controllers/WyrmEffects.luau")
	-- pass 3: on the horizon behind him, where a player's camera looks (overhead it sat 65 degrees above the eye line)
	local dist, height, lead, hold = string.match(source,
		"local EYE_DIST, EYE_HEIGHT, EYE_RADIUS, EYE_LEAD, EYE_HOLD, EYE_AFTER = (%d+), (%d+), %d+, ([%d.]+), ([%d.]+)")
	local up = if dist and height then math.deg(math.atan(tonumber(height) / tonumber(dist))) else 90
	-- the first listening Play (24 Dec) heard none of the eye's four sounds: they played 157 studs off, and a sound ends at 120
	local carry, mute, sky = tonumber(string.match(source, "s%.RollOffMinDistance, s%.RollOffMaxDistance = (%d+), REACH")), 0, 0
	for call in string.gmatch(source, "(%a+)%(\"Skarn_%a+\", centre") do if call == "skySound" then sky += 1 else mute += 1 end end
	check("the storm eye's four sounds carry at full strength to the court", sky == 4 and mute == 0
		and carry ~= nil and carry >= math.sqrt(tonumber(dist) ^ 2 + tonumber(height) ^ 2) + 60, { sky = sky, mute = mute, carry = carry })
	-- the second one (08:31): his breath began 150 to 200 studs off and was not heard either
	local breathCarry = tonumber(string.match(source, "stream%.RollOffMinDistance, stream%.RollOffMaxDistance = %d+, (%d+)"))
	local breathReach = 0
	for _, m in (require("../src/shared/BossAttackCatalog") :: any).Wyrm do if m.Id == "HeavenlyBreathRun" then breathReach = m.Radius end end
	check("his breath is heard as far as it bites, with room to spare", breathCarry ~= nil and breathReach > 0 and breathCarry >= breathReach * 1.5, breathCarry)
	check("the storm eye stands in a player's view behind him and builds with the rear", up <= 25 and tonumber(height) >= 40
		and tonumber(lead) == 0.25 and tonumber(hold) == 0.2, string.format("%.1f deg, %s/%s/%s", up, tostring(height), tostring(lead), tostring(hold)))
	check("the heavy bolt is the volley's first", string.find(source, "local heavy = e ~= nil and cue.Time <= e.First + 0.05", 1, true) ~= nil)
	-- StormVanish (Wyrm chat, 11 Dec): he fades round his wing wrap and back in over a ramp from the arrival, never in one step
	-- (shortcut: a source check, since this harness's RenderStepped never fires; the Play take is the proof)
	local out, reveal = string.match(source, "local VANISH_OUT, VANISH_REVEAL = ([%d.]+), ([%d.]+)")
	check("he fades with the wing wrap and back in over at least MinRamp", tonumber(out) and tonumber(out) >= 1.2 and tonumber(out) <= 1.5
		and tonumber(reveal) and tonumber(reveal) >= 0.35
		and string.find(source, "local k = smooth((now() - start) / VANISH_REVEAL)", 1, true) ~= nil
		and string.find(source, "for p, before in opacity0 do if p.Parent then p.LocalTransparencyModifier = before end end", 1, true) == nil,
		string.format("%s/%s", tostring(out), tostring(reveal)))
end
-- Studio draws a camera-facing beam with the glow disc as a lit rectangle round the disc (11 Dec): the thunder's glows are
-- particles, and every strip stretches its image once rather than wrapping it every stud (the scorch read as a tiled square).
local facingGlow, wrapped = 0, 0
for _, item in camera:GetDescendants() do
	if item.ClassName == "Beam" then
		if item.FaceCamera ~= false and item.Texture and string.find(item.Texture, "glow_disc", 1, true)
			and (item.Name == "ThunderCore" or item.Name == "EyeCore") then facingGlow += 1 end
		if item.Name == "Burn" or item.Name == "Scar" then
			if not string.find(tostring(item.TextureMode), "Stretch", 1, true) then wrapped += 1 end
		end
	end
end
check(string.format("the thunder's core and gather glows are particles, not camera-facing glow beams; the scorch stretches once (%d, %d)",
	facingGlow, wrapped), facingGlow == 0 and wrapped == 0 and (names.Burn or 0) >= 1)
-- Skarn's lightning is white-hot with iron-grey arcs, never blue (BOSS_SHEETS 6, orchestrator ruling 10 Dec): no colour
-- may lean red, and none may lean blue by more than the cool cast of iron.
local red, blue, colours = 0, 0, 0
local function judge(c)
	if c == nil then return end -- an emitter colour never set reads nil in Lune
	colours += 1
	if c.R > c.B + 1e-3 then red += 1 end
	if c.B - c.R > 0.08 then blue += 1 end
end
for _, item in camera:GetDescendants() do
	if item:IsA("BasePart") then judge(item.Color) end
	if item:IsA("ParticleEmitter") or item:IsA("Beam") or item:IsA("Trail") then
		if item.Color then for _, k in item.Color.Keypoints do judge(k.Value) end end
	end
	if item:IsA("PointLight") or item:IsA("SpotLight") then judge(item.Color) end
end
check(string.format("every Wyrm effect colour is white-hot, iron or storm grey, never red (%d colours)", colours), colours > 20 and red == 0)
check(string.format("no Wyrm effect colour is blue (%d of %d)", blue, colours), blue == 0)

-- Photosensitivity (EffectsPreference, test_photosensitivity D): no arc re-cuts on a frame clock, nothing flickers on a
-- fast sine, and every PointLight brightness is eased (smooth) rather than a step or an exponential spike.
do
	local source = require("@lune/fs").readFile("src/client/Controllers/WyrmEffects.luau")
	local fastCut = string.find(source, "math%.floor%([^)]*%*%s*%d+%)%s*%%%s*%d+%]") ~= nil -- e.g. TEX.Bolt[1 + floor(t * 24) % 3]
	local flicker = string.find(source, "math%.sin%(%s*[%w_]+%s*%*%s*%d") ~= nil -- e.g. sin(age * 43)
	local spike = string.find(source, "Brightness = [^%c]*math%.exp") ~= nil
	check("no Wyrm arc re-cuts on a frame clock, flickers or spikes a light (photosensitivity)", not fastCut and not flicker and not spike)
	local most = tonumber(string.match(source, "local SWAY_MOST = ([%d%.]+)"))
	check("what sways, sways slowly, and brightness never does", most ~= nil and most <= 1.5 and string.find(source, "Brightness = [^%c]*sway%(") == nil
		and string.find(source, "flash%([^%c]*sway%(") == nil)
end

-- 10. TIMING_CONTRACT 5.6 presentation (rows 16, 18, 19), all keyed to each cue's impact on the server clock.
local function drawn(name: string): Instance?
	local found
	for _, c in camera:GetChildren() do if c.Name == name then found = c end end
	return found
end
local function shown(root: Instance?): boolean
	if not root then return false end
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 then return true end
		if p:IsA("Beam") and p.Transparency then
			for _, k in p.Transparency.Keypoints do if (if type(k) == "number" then k else k.Value) < 1 then return true end end -- the shim keeps NumberSequence.new(n) as {n}
		end
		if p:IsA("ParticleEmitter") and (p.Rate or 0) > 0 then return true end
		if p:IsA("PointLight") and (p.Brightness or 0) > 0 then return true end
	end
	return false
end
local function play(c, at: number, actorOverride)
	clock = at
	local d = c.Data
	local ok, err = pcall(Wyrm.cue, { Kind = c.Kind, Source = c.Source, Data = d, Time = at }, V3.new(d.x or 0, d.y or 0, d.z or 0),
		actorOverride or wyrmActor, nil, function() end, {})
	if not ok and not string.find(tostring(err), "'Emit'", 1, true) then check("WyrmEffects runs: " .. tostring(err), false) end
end
local lateMark
for _, c in wyrmCues do
	if c.Data.move == "DescendingThunder" and c.Data.stage == "mark" and c.Data.impact - c.Time > 1.3 then lateMark = c end
end
if lateMark then
	play(lateMark, lateMark.Time)
	local ring = drawn("WyrmWarning")
	check("row 18: a thunder ring cued early waits hidden until 1.2 s before its own bolt", ring ~= nil and not shown(ring))
	play(lateMark, lateMark.Data.impact - 1.0)
	check("row 18: a thunder cue arriving inside the 1.2 s shows its ring at once", shown(drawn("WyrmWarning")))
else
	check("row 18: the volley has a ring cued more than 1.3 s ahead", false)
end
local breathTell
for _, c in wyrmCues do
	if c.Kind == "Telegraph" and c.Data.move == "HeavenlyBreathRun" then breathTell = c end
end
local mouthPart = Scene.Instance.new("Part")
mouthPart.Position = V3.new(0, 30, 0)
local breather = { Model = wyrmModel, Root = mouthPart }
if breathTell then
	play(breathTell, breathTell.Time, breather)
	local glow = drawn("WyrmBreathGlow")
	check("row 19: the breath's mouth glow is made with the tell but dark during the rear-back", glow ~= nil and not shown(glow))
	play(breathTell, breathTell.Data.impact - 0.4, breather)
	check("row 19: inside the last 0.8 s the mouth glows", shown(drawn("WyrmBreathGlow")))
else
	check("row 19: the breath sends a telegraph", false)
end
-- 24 Dec: the server bites the whole ray at once, so its light must lie on all of it within 0.16 s, from under him to the far end.
local breathRun
for _, c in wyrmCues do if c.Data.move == "HeavenlyBreathRun" and c.Data.stage == "sweep" then breathRun = c end end
if breathRun then
	play(breathRun, breathRun.Data.start + 0.16, breather)
	local root, reach = drawn("WyrmBreath"), breathRun.Data.radius
	local from, to, lit = math.huge, 0, 1
	local at = V3.new(breathRun.Data.x or 0, breathRun.Data.y or 0, breathRun.Data.z or 0)
	for _, p in root and root:GetDescendants() or {} do
		if p.Name == "BreathFlood" and p:IsA("BasePart") then
			local middle = V3.new(p.Position.X - at.X, 0, p.Position.Z - at.Z).Magnitude
			from, to = math.min(from, middle - p.Size.Z / 2), math.max(to, middle + p.Size.Z / 2)
		elseif p:IsA("Beam") and p.Name == "BreathLane" then
			for _, k in p.Transparency.Keypoints do if k.Time > 0.03 and k.Time < 0.05 then lit = k.Value end end
		end
	end
	check("the breath's flood lies from under him to as far as it bites within 0.16 s", from <= 1 and to >= reach * 0.98, string.format("%.1f to %.1f of %d", from, to, reach))
	check("and its light on the stone starts at his feet", lit <= 0.7, lit)
else
	check("the breath sends its sweep", false)
end
-- 24 Dec: his first landing's burn and scar were bare boards, because the engine drops a picture nothing on screen uses. Each is held in use on him.
do
	local body = Scene.Instance.new("Part")
	Wyrm.ready(body); Wyrm.ready(body)
	local kept, clear = {}, true
	for _, b in body:GetChildren() do
		if b:IsA("Beam") then
			table.insert(kept, b.Texture)
			for _, k in b.Transparency.Keypoints do if (if type(k) == "number" then k else k.Value) < 0.97 then clear = false end end
			if b.Width0 > 0.05 then clear = false end
		end
	end
	local source = require("@lune/fs").readFile("src/client/Controllers/WyrmEffects.luau")
	local missing = {}
	for id in string.gmatch(source, "rbxassetid://%d+") do if not table.find(kept, id) then table.insert(missing, id) end end
	check("every uploaded picture of his effects is kept in use on his body, once", #missing == 0 and #kept == 11, #kept .. " kept, missing " .. table.concat(missing, " "))
	check("and nobody can see them", clear)
	for key in string.gmatch(source, 'ound%("(Skarn_%w+)"') do check("its sound " .. key .. " is fetched ahead", string.find(string.match(source, "local SOUNDS = (%b{})") or "", '"' .. key .. '"', 1, true) ~= nil) end
end
local warn
for _, c in wyrmCues do if c.Data.stage == "warn" then warn = c end end
if warn then
	play(warn, warn.Time)
	local storm = drawn("WyrmStormTell")
	check("row 16: the vanish warning gathers a storm over the re-entry point, high in the sky", storm ~= nil
		and near((storm :: any).Position.X, warn.Data.x + 0, 0.01) and (storm :: any).Position.Y >= (warn.Data.y or 0) + 40)
else
	check("row 16: the vanish sends a warn cue", false)
end

-- The kit textures under rbxasset://textures/asuras/ exist only on the PC that installed them: a player would see flat
-- bars. Shipped code must use the uploaded rbxassetid:// ids (creator yes, 18 Dec).
do
	local fs = require("@lune/fs")
	local left = {}
	local function walk(dir: string)
		for _, name in fs.readDir(dir) do
			local path = dir .. "/" .. name
			if fs.isDir(path) then walk(path)
			elseif string.sub(name, -5) == ".luau" and string.find(fs.readFile(path), "rbxasset://textures/asuras/", 1, true) then table.insert(left, path) end
		end
	end
	walk("src")
	check("no shipped source points at the local kit (" .. table.concat(left, ", ") .. ")", #left == 0)
end

-- The storm (creator, 24 Dec 2026, behind Workspace.AsuraSkarnStorm): the same six moves with the changes BossAttackCatalog.WyrmStorm lists.
do
	local storm = {}
	for _, a in (Catalog :: any).WyrmStorm do
		storm[a.Id] = table.clone(a)
		check(a.Id .. ": in the game nobody knows when he snaps in his rest, nor how long it lasts", a.Rest == nil or a.Bite.Wait > 0 and a.Bite.Brief > 0 and a.Bite.Brief < 0.5)
		if a.Bite then local steady = table.clone(a.Bite); steady.Wait, steady.Brief = 0, 0; storm[a.Id].Bite = steady end -- no chance in these checks
		-- The rules are checked with a sky and a rest that stay put while his numbers are tuned; the chain has a check of its own with the real ones.
		local calm = table.clone(a.Sky); calm.Every, calm.Low, calm.Flight, calm.Chain = 4, 2.6, 1.8, 1; storm[a.Id].Sky = calm
		if a.Rest then storm[a.Id].Rest = 2 end
		if a.Soar then storm[a.Id].Soar = { Chance = 0, Move = a.Soar.Move } end
	end

	check("the storm has the same six moves in the same order", (function()
		for i, a in Catalog.Wyrm do if (Catalog :: any).WyrmStorm[i].Id ~= a.Id then return false end end
		return #(Catalog :: any).WyrmStorm == 6
	end)())
	check("today's six moves are untouched", moves.Orbit.Laps == 1 and moves.DescendingThunder.Damage == 16 and (moves.WingSweep :: any).Gale == nil and (moves.AzureTail :: any).Rest == nil)
	local function start(id: string): (number, number, number)
		local c, h = #cues + 1, #hits + 1
		Attacks.start(WYRM, storm[id], P1, { [P1] = true, [P2] = true }, now)
		return c, h, now
	end
	local wyrm
	local function fresh() reset(); wyrm = entities[WYRM]; actor(P3, "Player", V3.new(0, 3, 20)) end
	local function live(): { any } -- what pushes a fighter now
		local out = {}
		for _, i in made do if i.ClassName == "LinearVelocity" and i.Parent and not i.Parent.Destroyed then table.insert(out, i) end end
		return out
	end

	-- The switch absent: today's six moves, played to their end, carry nothing of the storm (Pipeline's rule: off means tested off).
	for _, attack in Catalog.Wyrm do
		fresh()
		areaResult[P1] = "Whiff"
		entities[P1].Root.Position = V3.new(30, 3, 0)
		local c, clean = #cues + 1, true
		Attacks.start(WYRM, attack, P1, { [P1] = true, [P2] = true }, now)
		local ends = now + 40
		while Attacks.step(WYRM, now) and now < ends do
			now += 0.02
			local model = wyrm.Model
			if model:GetAttribute("AsuraResting") ~= nil or model:GetAttribute("AsuraStormFirm") ~= nil or wyrm.Fighter.Firm ~= nil then clean = false end
		end
		for i = c, #cues do
			local d = cues[i].Data
			if cues[i].Kind == "BossHush" or cues[i].Kind == "BossBoltBack" or d.stray or d.bite or d.gale or d.safe or d.tugs or d.last or d.counter == "Step Out" or d.counter == "Run Under" then clean = false end
		end
		check("switched off, " .. attack.Id .. " is today's: no hush, no sky, no rest, no gale, no calm spot, no sign", clean and now < ends)
		check("switched off, " .. attack.Id .. " carries nobody who dodged", #live() == 0)
		areaResult[P1] = nil
		Attacks.cancel(WYRM)
	end
	do -- his only target falls while he flies his lap: today he comes down where they lie, not where they stood as it began
		fresh()
		entities[P1].Root.Position = V3.new(30, 3, 0)
		local c = #cues + 1
		Attacks.start(WYRM, moves.Orbit, P1, { [P1] = true }, now)
		local began = now
		while now < began + 2 and Attacks.step(WYRM, now) do now += 0.02 end
		entities[P1].Fighter.State, entities[P1].Root.Position = "KO", V3.new(-20, 3, 60)
		while now < began + 40 and Attacks.step(WYRM, now) do now += 0.02 end
		local dive
		for i = c, #cues do if cues[i].Data.stage == "dive" then dive = cues[i].Data end end
		check("switched off, he still dives where the one who fell lies", dive ~= nil and (V3.new(dive.x, 0, dive.z) - V3.new(-20, 0, 60)).Magnitude < 25)
		Attacks.cancel(WYRM)
	end
	check("switched off, nothing of the storm is in his list or his form", (function()
		for _, attack in Catalog.Wyrm do for _, key in { "Sky", "Bite", "Firm", "Rest", "Hush", "Gale", "Near", "Safe", "Tugs", "Counter" } do if (attack :: any)[key] ~= nil then return false end end end
		return true
	end)())

	-- the hush: stillness first, then the marks under where the target is by then
	fresh()
	local c, h, began = start("DescendingThunder")
	local hush = since("BossHush", c)
	check("the hush is told, with its end and the seven places", #hush == 1 and near(hush[1].Data.start, began) and near(hush[1].Data.finish, began + 1) and #hush[1].Data.points == 7
		and near(hush[1].Data.points[1].x, 60))
	run(began + 0.9)
	check("no mark and no banner in the hush", #since("Telegraph", c) == 0 and #since("BossHazard", c) == 0)
	check("he can't be knocked out of it by one blow, and his own sign says so", near(wyrm.Fighter.Firm or 0, 0.9) and wyrm.Model:GetAttribute("AsuraStormFirm") == true and wyrm.Model:GetAttribute("AsuraFirm") == nil)
	run(began + 1.04)
	local tell = since("Telegraph", c)
	local marked = since("BossHazard", c, "mark")
	check("then seven marks, where and when the hush said", #tell == 1 and #marked == 6 and near(tell[1].Data.x, 60) and near(tell[1].Data.impact, hush[1].Data.points[1].impact)
		and near(marked[6].Data.x, hush[1].Data.points[7].x) and near(marked[6].Data.impact, hush[1].Data.points[7].impact))
	check("with today's warning time", tell[1].Data.impact - now >= storm.DescendingThunder.Windup - 0.05)
	check("the banner orders to step out", tell[1].Data.counter == "Step Out" and Rules.CounterCall["Step Out"] == "STEP OUT" and Rules.CounterKeys["Step Out"] ~= nil)
	entities[P1].Root.Position = V3.new(60, 70, 0) -- high over the mark
	run(tell[1].Data.impact + 0.03)
	check("a bolt hits at any height", hitsOn(P1, h) == 1 and hits[h].Damage == storm.DescendingThunder.Damage)
	check("the order on the banner holds until the seventh", near(tell[1].Data.last, tell[1].Data.impact + 6 * 0.24 + 0.35))
	run(tell[1].Data.impact + 3 * 0.24 + 0.03)
	check("one blow doesn't stop the bolts still to come", near(wyrm.Fighter.Firm or 0, 0.9))
	run(tell[1].Data.last + 0.06)
	check("after the seventh it does, and the sign is gone with it", wyrm.Fighter.Firm == nil and wyrm.Model:GetAttribute("AsuraStormFirm") == nil)
	fresh()
	entities[P1].Root.Position = V3.new(245, 3, 0)
	c = start("DescendingThunder")
	check("the rim is no shelter: the first bolt finds him 25 studs beyond the fight box", near(since("BossHush", c)[1].Data.points[1].x, 245))
	Attacks.cancel(WYRM)
	-- broken in the hush: the clients hear that it is over, and no bolt comes
	fresh()
	c, h = start("DescendingThunder")
	run(now + 0.4)
	wyrm.Fighter.State = "StanceBroken"
	run(now + 4)
	check("broken in the hush, nothing follows", #since("Telegraph", c) == 0 and #since("BossHazardCancel", c) == 1 and #hits < h and wyrm.Fighter.Firm == nil and wyrm.Model:GetAttribute("AsuraStormFirm") == nil)

	-- the rest: open, not attacking, then free
	fresh()
	c, h, began = start("AzureTail")
	local blow = Rules.impact(began, storm.AzureTail.Windup)
	run(blow + 1.35 + 0.06)
	check("after the tail he rests: no attack on him, but not free", wyrm.Model:GetAttribute("AsuraBossAttack") == nil and Attacks.step(WYRM, now) == true and wyrm.Fighter.Firm == nil)
	check("he rests on his paws: the clients are told, for he is anchored as in flight", wyrm.Model:GetAttribute("AsuraResting") == true
		and require("../src/shared/BossFlight").standing(false, "Rest", true) == true)
	wyrm.Fighter.State = "Hitstun" -- a heavy into the opening
	run(blow + 1.35 + 0.6)
	wyrm.Fighter.State = "Idle"
	run(blow + 1.35 + 1.9)
	check("for two seconds, and a heavy into it doesn't end it", Attacks.step(WYRM, now) == true)
	run(blow + 1.35 + 2.1)
	check("then he is free, and nothing was called off", Attacks.step(WYRM, now) == false and #since("BossHazardCancel", c) == 0 and wyrm.Model:GetAttribute("AsuraResting") == nil)
	-- his target falls: he turns to whoever still stands
	fresh()
	c, h, began = start("StormVanish")
	entities[P1].Fighter.State = "KO"
	run(began + storm.StormVanish.Duration + 0.1)
	local other = since("BossTeleport", c, "warn")[1].Data
	check("his target has fallen: he comes back beside the one who stands", near((V3.new(other.x, 0, other.z) - V3.new(-60, 0, 0)).Magnitude, 45, 0.5))
	Attacks.cancel(WYRM)

	-- the gale: everyone in front of him is carried, hurt or not; nobody behind him, nobody over it
	fresh()
	entities[P1].Root.Position, entities[P2].Root.Position = V3.new(30, 3, 0), V3.new(-30, 3, 0)
	areaResult[P1] = "Whiff"
	c, h, began = start("WingSweep")
	run(Rules.impact(began, storm.WingSweep.Windup) + 0.03)
	local blown = live()
	check("a dodge saves from the harm of the gale, not from its wind", #blown == 1 and blown[1].Parent.Parent == entities[P1].Root and blown[1].PlaneVelocity.X > 0)
	check("the client hears that it is the gale", since("BossHazard", c, "strike")[1].Data.gale == true)
	Attacks.cancel(WYRM)
	fresh()
	areaResult[P1] = "Whiff"
	entities[P1].Root.Position = V3.new(30, 12, 0)
	c, h, began = start("WingSweep")
	run(Rules.impact(began, storm.WingSweep.Windup) + 0.03)
	check("two jumps over it: no wind at all", #live() == 0)
	areaResult[P1] = nil
	Attacks.cancel(WYRM)

	-- the breath: two tugs in, then out over everyone's head who stands under him
	fresh()
	entities[P1].Root.Position, entities[P2].Root.Position = V3.new(15, 3, 0), V3.new(60, 3, 0)
	c, h, began = start("HeavenlyBreathRun")
	local breath = since("Telegraph", c)[1].Data
	check("the breath is told with its calm spot and its tugs", breath.safe == 22 and #breath.tugs == 2 and breath.counter == "Run Under" and near(breath.impact - breath.tugs[2], 0.7))
	run(breath.tugs[1] - 0.05)
	check("no wind before the first tug", #live() == 0)
	run(breath.tugs[1] + 0.03)
	local drawn = live()
	check("the first tug draws both towards him", #drawn == 2 and drawn[1].PlaneVelocity.X < 0 and drawn[2].PlaneVelocity.X < 0)
	local studs = math.abs(drawn[1].PlaneVelocity.X) * 0.3
	check("by about six studs, and it hurts nobody", studs > 5.5 and studs < 6.5 and #hits < h)
	entities[P2].Root.AssemblyLinearVelocity = V3.new(-33.6, 0, 0) -- he sprints in, as the banner says
	run(breath.tugs[2] + 0.03)
	local fastest = 0
	for _, wind in live() do fastest = math.min(fastest, wind.PlaneVelocity.X) end
	check("the wind never slows one who already runs in", fastest <= -33.6 - 19)
	check("the second tug too, and there is no third", #live() == 4)
	run(breath.impact - 0.03)
	check("still only two tugs each", #live() == 4)
	run(breath.impact + storm.HeavenlyBreathRun.Duration + 0.1)
	check("under him nobody is hurt; out in the lane they are", hitsOn(P1, h) == 0 and hitsOn(P2, h) == 1)
	Attacks.cancel(WYRM)
	check("the end takes every wind with it", #live() == 0)

	-- the vanish: back beside the target, not 180 studs away
	fresh()
	c, h, began = start("StormVanish")
	entities[P1].Root.Position = V3.new(100, 3, 0) -- he ran while the wyrm rose
	run(began + storm.StormVanish.Duration + 0.1)
	local back = since("BossTeleport", c, "warn")[1].Data
	local gap = (V3.new(back.x, 0, back.z) - V3.new(100, 0, 0)).Magnitude
	check(string.format("he comes back %d studs from his target", math.floor(gap + 0.5)), near(gap, 45, 0.5))
	fresh()
	start("Orbit")
	check("a quarter lap", orbits[#orbits].Laps == 0.25)
	Attacks.cancel(WYRM)
	check("bolts reach any height, and no other move's reach grew", storm.DescendingThunder.Height >= 1000 and storm.WingSweep.Height == moves.WingSweep.Height and storm.AzureTail.Height == moves.AzureTail.Height)
	-- the sky fights along: single bolts where a player stands, marked 1.1 s ahead, and never beside another answer
	local sky = storm.Orbit.Sky
	local function strays(from: number, stage: string): { any }
		local out = {}
		for _, kind in { "Telegraph", "BossHazard" } do for _, k in since(kind, from, stage) do if k.Data.stray then table.insert(out, k) end end end
		table.sort(out, function(one, two) return one.Time < two.Time end)
		return out
	end
	local function free(from: number, blows: { number }): boolean -- no bolt of the sky within 0.9 s of a blow of his
		for _, k in strays(from, "mark") do for _, blow in blows do if math.abs(k.Data.impact - blow) < 0.9 - 1e-6 then return false end end end
		return true
	end
	fresh()
	wyrm.Fighter.ActiveHP, wyrm.Fighter.MaxHP = 2000, 2000
	c, h, began = start("Orbit") -- the stub's flight lasts six seconds
	run(began + 5.9)
	local fell = strays(c, "mark")
	check(string.format("in his flight the sky strikes on: %d bolts in six seconds", #fell), #fell == 4 or #fell == 6)
	check("the first comes with an order and two seconds, every later one 1.1 s ahead", fell[1].Kind == "Telegraph" and fell[1].Data.counter == "Catch" and near(fell[1].Data.impact - fell[1].Time, 2)
		and fell[2].Kind == "BossHazard" and near(fell[2].Data.impact - fell[2].Time, 2) and near(fell[3].Data.impact - fell[3].Time, 1.1) and Rules.CounterCall.Catch ~= nil and Rules.CounterKeys.Catch ~= nil)
	check("one for each of them, where they stand", fell[1].Data.x == 60 and fell[2].Data.x == -60 and near(fell[1].Data.impact, fell[2].Data.impact))
	check("it hurts who stays, for 22, at any height, and who left it not", hitsOn(P1, h) + hitsOn(P2, h) == #strays(c, "strike") and hits[h].Damage == 22)
	check("it can be guarded and deflected, unlike the seven, and from above: whichever way the player looks", hits[h].Kind == "Barrage" and hits[h].Above == true and fell[1].Data.class == "Heavy")
	run(began + 7.6)
	check("none lands beside the dive", free(c, { since("Telegraph", c, "dive")[1].Data.impact }))
	Attacks.cancel(WYRM)
	fresh()
	c, h, began = start("AzureTail")
	blow = Rules.impact(began, storm.AzureTail.Windup)
	run(blow + 1.35 + 1.95)
	check("in his rest too, never beside the tail, and the last one falls before he is free", #strays(c, "mark") == 2 and free(c, { blow }) and strays(c, "mark")[1].Data.impact <= blow + 3.35 + 1e-6)
	Attacks.cancel(WYRM)
	fresh()
	c, h, began = start("WingSweep")
	blow = Rules.impact(began, storm.WingSweep.Windup)
	run(blow + 3.3)
	local first = strays(c, "mark")[1]
	check("after the gale none is even marked until the feet have stood for half a second", first ~= nil and first.Time >= blow + 0.4 + 0.5 - 1e-6)
	Attacks.cancel(WYRM)
	for _, id in { "DescendingThunder", "HeavenlyBreathRun" } do
		fresh()
		Attacks.start(WYRM, storm.AzureTail, P1, { [P1] = true }, now) -- his sky is awake and due
		run(now + 1)
		Attacks.cancel(WYRM)
		c, h, began = start(id)
		run(began + 2.9)
		check("the sky is silent in " .. id, #strays(c, "mark") == 0)
		Attacks.cancel(WYRM)
	end
	-- the sky walks after a player: three bolts, six tenths apart, each where he stands by then
	do
		fresh()
		local real
		for _, a in (Catalog :: any).WyrmStorm do if a.Id == "Orbit" then real = a end end
		local spec = real.Sky
		c, h = #cues + 1, #hits + 1
		began = now
		Attacks.start(WYRM, real, P1, { [P1] = true, [P2] = true }, now)
		local xs = {}
		while now < began + 5.9 do
			now += 0.02
			Attacks.step(WYRM, now)
			entities[P1].Root.Position = V3.new(60 + 10 * (now - began), 3, 0)
		end
		local his = 0
		for _, k in strays(c, "mark") do if k.Data.x > 0 then table.insert(xs, k) else his += 1 end end
		check("a chain of three goes with him", spec.Chain == 3 and #xs >= 4 and xs[2].Data.x > xs[1].Data.x and xs[3].Data.x > xs[2].Data.x)
		check("and the other one has as many of his own", his == #xs)
		check("six tenths apart", near(xs[2].Time - xs[1].Time, spec.Gap, 0.03) and near(xs[3].Time - xs[2].Time, spec.Gap, 0.03) and xs[4].Time - xs[3].Time > spec.Gap + 0.2)
		Attacks.cancel(WYRM)
	end
	-- a stall of the server: the fight runs behind the players' clock and makes it good, and the bolts still keep their distance on that clock
	do
		local real, plain, behind = nil, Characters.Now, 0
		for _, a in (Catalog :: any).WyrmStorm do if a.Id == "Orbit" then real = a end end
		Characters.Now = function(seen: boolean?) return now + (if seen then behind else 0) end
		local least, beside = math.huge, math.huge -- (the first bolt of a fight is warned longer than the second)
		for from = 0.2, 6, 0.1 do
			fresh()
			c, behind, began = #cues + 1, 0, now
			Attacks.start(WYRM, real, P1, { [P1] = true }, now)
			local stalled = false
			while now < began + 8 do
				now += 0.02
				if not stalled and now >= began + from then stalled, behind = true, 0.6 end
				Attacks.step(WYRM, now)
				behind = math.max(0, behind - 0.02 * 5 / 6) -- six ticks a frame: five of them are the stall's
			end
			local marks, dives = strays(c, "mark"), since("Telegraph", c, "dive")
			for i = 3, #marks do least = math.min(least, marks[i].Data.impact - marks[i - 1].Data.impact) end
			for _, k in marks do for _, d in dives do beside = math.min(beside, math.abs(k.Data.impact - d.Data.impact)) end end
			Attacks.cancel(WYRM)
		end
		Characters.Now = plain
		check("a stall brings no two bolts together, and none beside the dive", least >= real.Sky.Gap - 0.03 and beside >= 0.9 - 0.03)
	end
	-- he moves like a dragon: up again out of a blow, a body that points along its way, steps in his rest
	do
		local real = {}
		for _, a in (Catalog :: any).WyrmStorm do real[a.Id] = a end
		check("today's Skarn has nothing of it", (function() for _, a in Catalog.Wyrm do for _, key in { "Lean", "Swell", "Soar", "Prowl" } do if (a :: any)[key] ~= nil then return false end end end return true end)())
		check("after about half of his tail and wing blows he sweeps up", real.AzureTail.Soar.Chance > 0.3 and real.AzureTail.Soar.Chance < 0.7 and real.WingSweep.Soar ~= nil and real.DescendingThunder.Soar == nil)
		fresh()
		entities[P1].Root.Position = V3.new(150, 3, 60)
		local up = table.clone(storm.AzureTail)
		up.Soar = { Chance = 1, Move = real.AzureTail.Soar.Move }
		table.clear(leans)
		c, h = #cues + 1, #hits + 1
		began = now
		Attacks.start(WYRM, up, P1, { [P1] = true }, now)
		local laps = #orbits
		check("a blow on the ground does not lean", #leans == 0)
		run(began + storm.AzureTail.Windup + 1.35 + 0.1)
		check("no rest: he is in the air, round over his target and not round the court", wyrm.Model:GetAttribute("AsuraResting") == nil and #orbits == laps + 1 and near(orbits[#orbits].Center.X, 150) and near(orbits[#orbits].Center.Z, 60)
			and orbits[#orbits].Radius <= 45 and orbits[#orbits].Center.Y >= 50)
		check("and his body points along the way", #leans >= 1 and near(leans[#leans], math.rad(35), 0.001))
		check("nothing was called off", #since("BossHazardCancel", c) == 0)
		check("the AI hears of it once", Attacks.soared(WYRM) == true and Attacks.soared(WYRM) == false)
		Attacks.cancel(WYRM)
		fresh()
		entities[P1].Root.Position = V3.new(150, 3, 60)
		c, began, laps = #cues + 1, now, #orbits
		Attacks.start(WYRM, up, P1, { [P1] = true }, now)
		run(began + storm.AzureTail.Windup + 1.2)
		wyrm.Fighter.State = "Hitstun" -- a heavy as his blow ends
		run(began + storm.AzureTail.Windup + 1.35 + 0.1)
		check("whoever makes him reel at the end of a blow gets the rest, whole", #orbits == laps and wyrm.Model:GetAttribute("AsuraResting") == true and Attacks.soared(WYRM) == false)
		wyrm.Fighter.State = "Idle"
		Attacks.cancel(WYRM)
		-- two friends on one spot: each beat of the sky strikes each of them once
		fresh()
		entities[P2].Root.Position = entities[P1].Root.Position + V3.new(2, 0, 0)
		c, h, began = start("Orbit")
		while #strays(c, "strike") == 0 do run(now + 0.02) end
		check("friends who stand together are struck once a beat, not once for every bolt", #strays(c, "strike") == 2 and hitsOn(P1, h) == 1 and hitsOn(P2, h) == 1, string.format("%d %d %d", #strays(c, "strike"), hitsOn(P1, h), hitsOn(P2, h)))
		Attacks.cancel(WYRM)
		fresh()
		entities[P1].Root.Position = V3.new(150, 3, 60)
		c, began, laps = #cues + 1, now, #orbits
		Attacks.start(WYRM, up, P1, { [P1] = true }, now)
		run(began + storm.AzureTail.Windup + 1.35 + 0.1)
		while #since("Telegraph", c, "dive") == 0 and now < began + 14 do run(now + 0.02) end
		local dive = since("Telegraph", c, "dive")[1]
		check("he comes down with the dive everybody knows, warned as long as ever", dive ~= nil and dive.Data.move == "Orbit" and dive.Data.impact - dive.Time >= storm.Orbit.Windup - 0.05)
		Attacks.cancel(WYRM)
		fresh()
		entities[P1].Root.Position, entities[P2].Root.Position = V3.new(60, 3, 0), V3.new(200, 3, 200)
		storm.AzureTail.Rest = 1.2 -- the game's own, for the turn below
		start("AzureTail")
		while not wyrm.Model:GetAttribute("AsuraResting") do run(now + 0.02) end
		check("in his rest he comes a few steps closer", near((walks[#walks] - V3.new(0, 14, 0)).Magnitude, storm.AzureTail.Prowl, 0.01) and walks[#walks].X > 6.5, walks[#walks].X)
		-- he turns on the ground as fast as his paws can step: P1 stands square to his side, and a rest of 1.2 s brings him 60 degrees round
		local function round(): number return math.deg(math.acos(math.clamp(faces[#faces]:Dot(wyrm.Root.CFrame.LookVector), -1, 1))) end
		check("a rest brings him sixty degrees round and no further", near(round(), 60, 0.5) and near(turned or 0, 1.2, 0.01), string.format("%.1f in %.2f", round(), turned or 0))
		Attacks.cancel(WYRM)
		fresh()
		entities[P1].Root.Position, entities[P2].Root.Position = wyrm.Root.Position + V3.new(30, 0, -52), V3.new(200, 3, 200)
		start("AzureTail")
		check("the storm's tail strikes all round and needs no aim: he stays as he lies", near(round(), 0, 0.01))
		while not wyrm.Model:GetAttribute("AsuraResting") do run(now + 0.02) end
		check("to one nearer his nose he comes round whole, at the same pace", near(round(), 30, 0.5) and near(turned or 0, 0.6, 0.01), string.format("%.1f in %.2f", round(), turned or 0))
		storm.AzureTail.Rest = 2
		Attacks.cancel(WYRM)
		fresh()
		Attacks.start(WYRM, Catalog.Wyrm[2], P1, { [P1] = true }, now)
		check("today's Skarn turns as ever, to his target and in today's time", Catalog.Wyrm[2].Id == "AzureTail" and turned == nil and round() > 1)
		Attacks.cancel(WYRM)
		fresh()
		entities[P1].Root.Position = V3.new(18, 3, 0)
		start("AzureTail")
		while not wyrm.Model:GetAttribute("AsuraResting") do run(now + 0.02) end
		check("but not onto one who stands before him", near((walks[#walks] - V3.new(0, 14, 0)).Magnitude, 0, 0.01))
		Attacks.cancel(WYRM)
	end
	-- two of his things meet: before the wind comes, a bolt is marked where it would carry him
	fresh()
	c, h, began = start("Orbit")
	while #strays(c, "strike") == 0 do run(now + 0.02) end -- the sky's first bolt, with its order, is behind them
	entities[P1].Root.Position, entities[P2].Root.Position = V3.new(30, 3, 0), V3.new(-60, 3, 0)
	wyrm.Root.Position = V3.new(0, 14, 0)
	areaResult[P1] = "Whiff"
	c, h, began = start("WingSweep")
	run(began + 0.06)
	local waits = strays(c, "mark")
	local blow1 = Rules.impact(began, storm.WingSweep.Windup)
	check("one bolt waits where the gale would carry him, marked a good second ahead", #waits == 1 and near(waits[1].Data.x, 70, 1) and near(waits[1].Data.z, 0, 1) and waits[1].Data.impact - now > 1.5)
	check("it falls nine tenths after the blow, half a second after his feet are down", near(waits[1].Data.impact, blow1 + 0.9))
	entities[P1].Root.Position = V3.new(70, 3, 0)
	run(waits[1].Data.impact + 0.03)
	check("whoever let himself be carried there and stands still is struck", hitsOn(P1, h) == 1 and hits[#hits].Damage == 22)
	check("nobody else is", hitsOn(P2, h) == 0)
	Attacks.cancel(WYRM)
	fresh()
	c = start("WingSweep")
	run(now + 0.3)
	check("not before the sky's first bolt has been explained", #strays(c, "mark") == 0)
	Attacks.cancel(WYRM)
	-- the bite: once a rest, at whoever stands before his jaws
	local bite = (storm.AzureTail :: any).Bite
	local function resting(place: any, up: number?): (number, number, number) -- his tail has struck, and P1 stands at `place` as he comes to rest
		fresh()
		entities[P1].Root.Position, entities[P2].Root.Position = V3.new(200, 3, 200), V3.new(200, 3, 200)
		local from, first, start0 = start("AzureTail")
		while not wyrm.Model:GetAttribute("AsuraResting") do run(now + 0.02) end
		wyrm.Root.Position = V3.new(0, 1 + wyrm.Humanoid.HipHeight + wyrm.Root.Size.Y / 2 + (up or 0), 0)
		entities[P1].Root.Position = wyrm.Root.Position + place(wyrm.Root.CFrame.LookVector)
		return from, first, start0
	end
	local function ahead(studs: number, aside: number?) return function(look: any) return look * studs + V3.new(-look.Z, 0, look.X) * (aside or 0) end end
	c, h = resting(ahead(20))
	local function warned(from: number): any -- the bite's own warning; the sky's first bolt has one too
		for _, k in since("Telegraph", from) do if k.Data.bite then return k.Data end end
		return nil
	end
	local function snap(): any -- he may wait for a bolt first
		local stop = now + 1.6
		while not warned(c) and now < stop do run(now + 0.02) end
		return warned(c)
	end
	local told = snap()
	check("he snaps at one before him: a second of warning, to be deflected", told.move == "Strike" and told.bite == true and told.counter == "Deflect" and told.impact - now > 0.9 and told.impact - now < 1.1)
	run(now + 0.04)
	check("and one blow doesn't stop it", near(wyrm.Fighter.Firm or 0, 0.9))
	entities[P1].Root.Position = wyrm.Root.Position + ahead(20, 8)(wyrm.Root.CFrame.LookVector)
	local mine = hitsOn(P1, h)
	run(told.lock + 0.03)
	local lock = since("BossHazard", c, "lock")[1]
	check("the head goes with its prey until just before", lock ~= nil and (V3.new(lock.Data.x, 0, lock.Data.z) - V3.new(entities[P1].Root.Position.X, 0, entities[P1].Root.Position.Z)).Magnitude < 4)
	run(told.impact + 0.03)
	check("the jaws shut on one who stayed, and it can be deflected", hitsOn(P1, h) == mine + 1 and hits[#hits].Damage == bite.Damage and hits[#hits].Kind == "Barrage" and not hits[#hits].Above)
	run(told.impact + bite.Open - 0.06)
	check("then he stands open", Attacks.step(WYRM, now) == true)
	run(told.impact + bite.Open + 0.1)
	check("no bolt of the sky lands within nine tenths of a bite", (function() for _, k in since("BossHazard", c) do if k.Data.stray and math.abs(k.Data.impact - told.impact) < 0.88 then return false end end return true end)())
	check("for 1.2 s, and has bitten once", Attacks.step(WYRM, now) == false and #since("BossHazard", c, "lock") == 1)
	c, h = resting(ahead(20))
	told = snap()
	run(told.impact + 0.03)
	heard({ Kind = "DeflectSpark", Source = P1, Target = WYRM })
	run(told.impact + bite.Open + bite.Turned - 0.06)
	check("a deflected bite leaves him open a second longer, and throws no bolt back", Attacks.step(WYRM, now) == true and #since("BossBoltBack", c) == 0)
	local turned = since("BossHazard", c, "turned")
	check("the clients hear once that it was turned aside, and by whom", #turned == 1 and turned[1].Data.bite == true and turned[1].Data.target == P1)
	run(told.impact + bite.Open + bite.Turned + 0.1)
	check("and no more than that", Attacks.step(WYRM, now) == false)
	local brief = table.clone(bite)
	brief.Brief = 1
	;(storm.AzureTail :: any).Bite = brief
	for _, turned in { false, true } do
		c, h = resting(ahead(20))
		told = snap()
		run(told.impact + 0.03)
		if turned then heard({ Kind = "DeflectSpark", Source = P1, Target = WYRM }) end
		run(told.impact + 0.6)
		check(if turned then "but whoever deflects it has his opening whole, and the second more" else "some rests end half a second after the bite", Attacks.step(WYRM, now) == turned)
		if turned then
			run(told.impact + bite.Open + bite.Turned - 0.06)
			check("to the end", Attacks.step(WYRM, now) == true)
		end
		Attacks.cancel(WYRM)
	end
	;(storm.AzureTail :: any).Bite = bite
	c, h = resting(ahead(20))
	told = snap()
	run(told.lock + 0.03)
	mine = hitsOn(P1, h)
	entities[P1].Root.Position = wyrm.Root.Position + ahead(20, 14)(wyrm.Root.CFrame.LookVector)
	run(told.impact + 0.05)
	check("a dash after that is out of it", hitsOn(P1, h) == mine)
	for name, place in { ["behind him"] = ahead(-15), ["at his flank"] = ahead(2, 18), ["too far off"] = ahead(40) } do
		c = resting(place)
		run(now + 0.3)
		check("he doesn't snap at one " .. name, warned(c) == nil)
		Attacks.cancel(WYRM)
	end
	c = resting(ahead(20), 12)
	run(now + 0.3)
	check("nor in the air", warned(c) == nil)
	Attacks.cancel(WYRM)
	local was = turns
	c, h = resting(ahead(20, 14))
	told = snap()
	check("he turns to his prey, never in one jerk", turns >= was + 2)
	mine = hitsOn(P1, h)
	wyrm.Fighter.State = "Hitstun"
	run(now + 0.04)
	wyrm.Fighter.State = "Idle"
	check("the palm stops it: its mark goes, he stays open", #since("BossHazardCancel", c) == 1 and wyrm.Model:GetAttribute("AsuraResting") == true and wyrm.Fighter.Firm == nil)
	run(now + 1.2)
	check("and it never comes", hitsOn(P1, h) == mine)
	c, h = resting(ahead(20))
	told = snap()
	wyrm.Fighter.State = "StanceBroken"
	run(now + 0.04)
	check("a broken stance takes the mark back too", #since("BossHazardCancel", c) >= 1)
	Attacks.cancel(WYRM)
	-- caught: a deflect as it lands sends it home, once; a deflect of anything else doesn't
	fresh()
	c, h, began = start("Orbit")
	run(began + 1.8)
	heard({ Kind = "DeflectSpark", Source = P1, Target = WYRM })
	run(began + 1.84)
	local before = #areas
	check("a deflect before any bolt has struck is no catch", #since("BossBoltBack", c) == 0)
	while #strays(c, "strike") == 0 do run(now + 0.02) end
	local catcher = hits[h].Target
	heard({ Kind = "DeflectSpark", Source = catcher, Target = WYRM })
	run(now + 0.04)
	local back = since("BossBoltBack", c)
	check("the caught bolt gathers in his guard and is told with the moment it lands", #back == 1 and back[1].Data.source == catcher and near(back[1].Data.impact - back[1].Time, 0.45) and #areas == before)
	run(back[1].Data.impact + 0.03)
	check("then it strikes Skarn: 40 of his life, and his stance feels it", #areas == before + 1 and areas[#areas].Target == WYRM and areas[#areas].Damage == 40)
	heard({ Kind = "DeflectSpark", Source = catcher, Target = WYRM })
	run(now + 0.04)
	check("only once", #since("BossBoltBack", c) == 1)
	Attacks.cancel(WYRM)
	-- a first try: a guard raised within half a second counts, until he has caught one
	local function guarded(since_: number): number -- a bolt lands on a guard raised so many seconds before; how many catches there are then
		local n = #strays(c, "strike")
		local seen = #hits
		while #strays(c, "strike") == n do run(now + 0.02) end
		local who = hits[seen + 1] and hits[seen + 1].Target or P1
		entities[who].Fighter.LastDeflectPress = now - since_
		heard({ Kind = "Block", Source = WYRM, Target = who })
		run(now + 0.04)
		return #since("BossBoltBack", c)
	end
	fresh()
	entities[P2] = nil
	c, h, began = start("Orbit")
	check("a guard held for long is a guard", guarded(1.2) == 0)
	check("a first press half a second early still catches it", guarded(0.4) == 1)
	Attacks.cancel(WYRM)
	fresh()
	entities[P2] = nil
	c, h, began = start("Orbit")
	guarded(0.4)
	check("the next one asks for a true deflect", guarded(0.4) == 1)
	Attacks.cancel(WYRM)
	-- broken: what is marked never strikes, and the clients are told
	fresh()
	c, h, began = start("Orbit")
	run(began + 2.4)
	check("their bolts are on the way", #strays(c, "mark") == 2)
	wyrm.Fighter.State = "StanceBroken"
	run(began + 5)
	check("his stance breaks: it never falls, and the mark is taken back", #strays(c, "strike") == 0 and #hits < h and #since("BossHazardCancel", c) >= 1)
	Attacks.cancel(WYRM)
	check("today's fight has no sky", (moves.Orbit :: any).Sky == nil and sky.Damage == 22)
	-- the fight AIService opens
	local roster = require("@lune/fs").readFile("src/server/Services/AIService.luau")
	check("the switch turned while he slept: he is raised anew", string.find(roster, '(body.Model:GetAttribute("AsuraStorm") == true) ~= (workspace:GetAttribute("AsuraSkarnStorm") == true)', 1, true) ~= nil)
	local screen = require("@lune/fs").readFile("src/client/Controllers/InterfaceController.luau")
	check("the sky's own bolt never moves his body or marks it", string.find(screen, 'if sourceEntity and not data.stray and (cue.Kind == "Telegraph"', 1, true) ~= nil and string.find(screen, "if entity.Boss and not data.stray then self:Telegraph(", 1, true) ~= nil)
	check("AIService gives him the storm's form only while the switch is on, and marks his model", string.find(roster, 'local storm = if workspace:GetAttribute("AsuraSkarnStorm") == true then (boss :: any).Storm else nil', 1, true) ~= nil
		and string.find(roster, 'boss.Phases = { storm }', 1, true) ~= nil and string.find(roster, 'entity.Model:SetAttribute("AsuraStorm", if storm then true else nil)', 1, true) ~= nil)
	local real = (require("../src/shared/WorldDefinitions") :: any).Bosses.AzureWyrm
	-- A whole boss copied in the roster kept the old campaign's court: he flew off to it (simulated 24 Dec 2026).
	check("the storm's form carries no place of its own", real.Storm.Spawn == nil and real.Storm.Arena == nil and real.Storm.Stats.MaxHP == 2000 and real.Phases[1].Stats.MaxHP == 1600
		and real.Storm.Attacks == (Catalog :: any).WyrmStorm and real.Storm.AI == real.Phases[1].AI and real.Storm.GapCloser == nil)
	-- Which move comes next (AIService.updateWyrm): whoever stands behind his shoulders meets the tail or sees him take off, never a whip round on the spot.
	do
		local ai = string.gsub(require("@lune/fs").readFile("src/server/Services/AIService.luau"), "\r\n", "\n")
		local a, b = string.find(ai, "local ASIDE, BEHIND = ", 1, true), string.find(ai, "local function updateBoss(", 1, true)
		local foe, picked, agent, warned = nil, nil, nil, nil
		local him = { Root = { Position = V3.new(0, 14, 0), CFrame = CF.new(0, 14, 0) }, Fighter = { State = "Idle" }, Model = { SetAttribute = function() end } } -- looks along -Z
		local pick = require("@lune/luau").load(string.sub(ai, a :: number, (b :: number) - 1) .. "\nreturn updateWyrm", { debugName = "updateWyrm", environment = {
			math = math, table = table, string = string, BossRules = Rules, isTargetable = function() return true end, spreadTarget = function() end, setMode = function() end,
			answersSpell = function() return warned end, -- the way he answers a spell he sees (AsuraSpellDodge); nil: he saw none
			flat = function(v) return V3.new(v.X, 0, v.Z) end, Characters = { GetEntity = function() return foe end },
			BossAttacks = { step = function() return false end, soared = function() return false end, start = function(_, attack) picked = attack.Id end },
		} })()
		local function drawn(at: any, last: string?): { [string]: number }
			local all = {}
			foe = { Id = P1, Root = { Position = at } }
			for _ = 1, 300 do
				agent = { Id = WYRM, Target = P1, Allowed = { [P1] = true }, Profile = { SightRange = 650 }, Mode = "Combat", WyrmLast = last }
				pick(agent, { Phases = { { Attacks = (Catalog :: any).WyrmStorm } } }, him, 1)
				all[picked :: any] = (all[picked :: any] or 0) + 1
			end
			return all
		end
		local side = drawn(V3.new(20, 3, 0))
		check("one at his flank gets no wing blow: he could not come round for it in time", side.WingSweep == nil and side.Orbit ~= nil and side.AzureTail ~= nil and side.AzureTail < 150)
		local front, back, again, far = drawn(V3.new(0, 3, -20)), drawn(V3.new(0, 3, 20)), drawn(V3.new(0, 3, 20), "AzureTail"), drawn(V3.new(0, 3, 40))
		check("to one before him he draws from everything he has", front.AzureTail and front.WingSweep and front.Orbit and front.DescendingThunder and front.AzureTail < 150)
		check("whoever stands behind him within its reach meets his tail", back.AzureTail == 300)
		check("not twice running: then he takes off or calls the thunder", again.AzureTail == nil and again.WingSweep == nil and again.Orbit ~= nil and again.DescendingThunder ~= nil)
		check("nor when it can't reach that far", far.AzureTail == nil and far.WingSweep == nil and far.Orbit ~= nil)
		warned = "Fly"
		for _, at in { V3.new(0, 3, -20), V3.new(0, 3, 20) } do
			local up = drawn(at)
			check("roused by a spell he flies, whoever stands where", up.AzureTail == nil and up.WingSweep == nil and up.DescendingThunder == nil and up.Orbit ~= nil and up.StormVanish ~= nil)
		end
	end
	-- What the storm needs from the fight's rules; without them he would quietly be weaker and his bolts unfair.
	local read = require("@lune/fs").readFile
	check("the game's limit leaves him his whole life", (tonumber(string.match(read("src/simulation/CombatRules.luau"), "f%.MaxHP = math%.clamp%(stats%.MaxHP or f%.MaxHP, 1, (%d+)%)")) or 0) >= real.Storm.Stats.MaxHP)
	check("a bolt from the sky can be met whichever way one looks", string.find(read("src/server/CharacterService.luau"), "c.Above == true or facingDot", 1, true) ~= nil)
end

print(string.format("wyrm kit: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_wyrm_kit failed") end

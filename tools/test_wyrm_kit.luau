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
	ApplyBossAttack = function(source, target, damage, posture, kind)
		table.insert(hits, { Target = target, Damage = damage, Kind = kind, Time = now }); return "Hit"
	end,
	ApplyArea = function(source, target, damage, posture, unblockable)
		table.insert(areas, { Target = target, Damage = damage, Unblockable = unblockable }); return areaResult[target] or "Hit"
	end,
	Teleport = function(id, cframe) table.insert(teleports, { Id = id, At = cframe.Position, Time = now }) end,
}
for _, name in { "StopMoving", "SetGuard", "Face" } do Characters[name] = function() end end
local function actor(id: number, kind: string, position, encounter: string?)
	local attributes = { AsuraEncounter = encounter }
	local model = { Parent = true }
	function model:SetAttribute(key, value) attributes[key] = value end
	function model:GetAttribute(key) return attributes[key] end
	function model:PivotTo(cframe) entities[id].Root.Position = cframe.Position end
	entities[id] = { Id = id, Kind = kind, Fighter = { State = "Idle", InvulnerableUntil = -math.huge }, Model = model,
		Humanoid = { HipHeight = 6 }, Root = { Position = position, CFrame = CF.new(position), Size = V3.new(4, 4, 4), AssemblyMass = 10 } }
	return entities[id]
end

-- The court: floor at 0 (spawn Y 3), a 440-stud square around the origin.
local World = { Bosses = { AzureWyrm = { Spawn = V3.new(0, 3, 0), Arena = { Center = V3.new(0, 3, 0), Size = V3.new(440, 100, 440) } } }, FogGates = {} }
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
local Motion = {
	cancel = function() end, clamp = function(_, v) return v end, begin = function() end, step = function() end,
	approach = function(_, _, aim) return aim end,
	turn = function() end,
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

print(string.format("wyrm kit: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_wyrm_kit failed") end

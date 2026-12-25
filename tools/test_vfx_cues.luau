--!nonstrict
-- The server cues the VFX kit draws from: BossStrike at a boss strike's contact, the shape fields on the warnings
-- AIService sends for a weapon swing and a shockwave, every pulse of a boss warning, a ritual's centre, the Wyrm's lap
-- and gust, the lock cue for thrown and lane waves, BossDeathblow, and Wu's departure point. The real BossAttackService
-- and the real AIService functions (cut from their source) run on stub entities. What is checked is each payload's
-- shape: field types, finite numbers and the hits list. Section 7 runs the real BossEffects on the offline scene to
-- check which warnings draw a ring; section 8 checks the trail colour keys. Not a Studio run.
-- Run from the project root: python3 tools/lune_compat.py tools/test_vfx_cues.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Scene = require("./rig_scene")
local Rules = require("../src/shared/BossEncounterRules")
local Catalog = require("../src/shared/BossAttackCatalog")
local World = require("../src/shared/WorldDefinitions")
local Weapons = require("../src/simulation/WeaponSchema")
local V3, CF = Scene.V3, Scene.CF

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else "")) end
end
local function finite(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) ~= math.huge
end
local function near(a: any, b: number): boolean
	return finite(a) and math.abs(a - b) < 1e-6
end
-- The same heading, whichever side of the half turn it was written from.
local function sameAngle(a: any, b: number): boolean
	return finite(a) and math.abs((a - b + math.pi) % (2 * math.pi) - math.pi) < 1e-6
end
-- A plain list of numbers with no gaps and no other keys, as a remote carries it.
local function numberList(value: any): boolean
	if type(value) ~= "table" then return false end
	local count = 0
	for key, item in value do
		if type(key) ~= "number" or type(item) ~= "number" then return false end
		count += 1
	end
	return count == #value
end

-------------------------------------------------------------------------------------------------
-- 1. BossStrike: every catalogued strike move, on the real BossAttackService
-------------------------------------------------------------------------------------------------
local now = 100
local cues, applied, entities = {}, {}, {}
local Characters = {
	Now = function() return now end,
	GetEntity = function(id) return entities[id] end,
	Entities = function() return entities end,
	Cue = function(kind, id, data) table.insert(cues, { Kind = kind, Source = id, Data = data, Time = now }) end,
	ApplyBossAttack = function(_, target) table.insert(applied, target); return "Queued" end,
}
for _, name in { "StopMoving", "SetGuard", "Face", "Teleport" } do Characters[name] = function() end end
local WorldStub = { Bosses = {} :: { [string]: any }, FogGates = {} } -- a later section adds a court and the Wyrm's arena
local game = { GetService = function()
	return { AsurasPath = { Shared = { BossTypes = {}, BossEncounterRules = Rules, WorldDefinitions = WorldStub,
		BossAttackCatalog = Catalog }, Simulation = { CombatRules = {} } } }
end }
local Motion = { cancel = function() end, clamp = function(_, v) return v end, begin = function() end, approach = function(_, _, aim) return aim end, plant = function() end,
	orbit = function(_, _, radius, laps, speed, t) return t + 2 * math.pi * radius * laps / speed end,
	step = function() end, turn = function() end, partner = function() return nil end, standing = function(e) return e.Root.Position end }
local Hazards = Scene.load("src/server/Services/BossHazards.luau", { game = game, script = { Parent = { CharacterService = Characters } } })
local Attacks = Scene.load("src/server/Services/BossAttackService.luau", { game = game, script = { Parent = { CharacterService = Characters,
	BossMotion = Motion, BossHazards = Hazards, EncounterHandoff = { defer = function(_, impact) return impact end } } } })

local BOSS, FRONT, BEHIND, FAR = -10, 1, 2, 3
local BOSS_AT = V3.new(40, 3, -25)
local function body(id: number, kind: string, at: any)
	local attributes, model = {}, {}
	function model:SetAttribute(key, value) attributes[key] = value end
	function model:GetAttribute(key) return attributes[key] end
	entities[id] = { Id = id, Kind = kind, Fighter = { State = "Idle" }, Model = model,
		Root = { Position = at, CFrame = CF.new(at), AssemblyLinearVelocity = V3.new(0, 0, 0) } }
end
body(BOSS, "Enemy", BOSS_AT) -- faces -Z, as CFrame.new does
body(FRONT, "Player", BOSS_AT + V3.new(0, 0, -4))
body(BEHIND, "Player", BOSS_AT + V3.new(0, 0, 8)) -- past a lane's 5-stud half width from its start
body(FAR, "Player", BOSS_AT + V3.new(300, 0, 0))
local allowed = { [FRONT] = true, [BEHIND] = true, [FAR] = true }

local STRIKES = { PerilousSweep = "circle", PerilousGrab = "circle", Tail = "circle", PerilousCut = "cut", PerilousThrust = "lane", ShieldCharge = "lane" }
-- One move from its start to after its last pulse, on 0.05 s steps. Returns its Telegraph, its BossStrike cues and
-- the targets ApplyBossAttack saw at each strike.
local function run(attack)
	table.clear(cues)
	now += 60
	local start = now
	Attacks.start(BOSS, attack, FRONT, allowed, now)
	local impact = Rules.impact(start, attack.Windup)
	local strikes, struck = {}, {}
	local last = impact + Rules.pulseOffset(attack, Rules.pulseCount(attack) - 1) + 0.5
	while now < last do
		now += 0.05
		table.clear(applied)
		local before = #cues
		Attacks.step(BOSS, now)
		for i = before + 1, #cues do
			if cues[i].Kind == "BossStrike" then
				table.insert(strikes, cues[i])
				local list = table.clone(applied)
				table.sort(list)
				table.insert(struck, list)
			end
		end
	end
	Attacks.cancel(BOSS)
	local telegraph
	for _, cue in cues do
		if cue.Kind == "Telegraph" and not telegraph then telegraph = cue end
	end
	return telegraph, strikes, struck, impact
end

local moves, seen = 0, {}
for listName, list in Catalog do
	if type(list) ~= "table" or listName == "Wyrm" or listName == "BaizeHunt" then continue end -- the Wyrm's moves run their own staged path, the hunt's in test_pounce
	for _, attack in list do
		local family = type(attack) == "table" and STRIKES[attack.Kind]
		if not family then continue end
		moves += 1
		seen[attack.Kind] = true
		local label = attack.Id .. " (" .. attack.Kind .. ")"
		local telegraph, strikes, struck, impact = run(attack)
		check(label .. ": one BossStrike a pulse", #strikes == Rules.pulseCount(attack), #strikes)
		check(label .. ": its warning carries the same move and kind, to pair them", telegraph ~= nil
			and telegraph.Data.move == attack.Id and telegraph.Data.kind == attack.Kind and telegraph.Source == BOSS)
		for index, cue in strikes do
			local d = cue.Data
			local tag = label .. " strike " .. index
			check(tag .. ": from the boss, naming the move, its kind and its element",
				cue.Source == BOSS and d.move == attack.Id and d.kind == attack.Kind and d.element == attack.Element
					and (d.element == nil or type(d.element) == "string"))
			check(tag .. ": at the server's contact time, no earlier than the pulse was due", near(d.at, cue.Time)
				and d.at >= impact + Rules.pulseOffset(attack, index - 1) - 1e-6, d.at)
			check(tag .. ": pulse counts from 1", d.pulse == index, d.pulse)
			local numbers = true
			for _, key in { "x", "y", "z", "ox", "oz", "yaw", "radius" } do
				if not finite(d[key]) then numbers = false; print("  " .. tag .. ": " .. key .. " = " .. tostring(d[key])) end
			end
			check(tag .. ": the point, origin, yaw and radius are finite numbers", numbers)
			check(tag .. ": radius is the move's", d.radius == attack.Radius, d.radius)
			check(tag .. ": origin is where the boss stood, the point is on the ground under it",
				near(d.ox, BOSS_AT.X) and near(d.oz, BOSS_AT.Z) and near(d.y, 0), d.y)
			check(tag .. ": yaw is the way the boss faces", sameAngle(d.yaw, math.atan2(0, -1)), d.yaw)
			if family == "circle" then
				check(tag .. ": a circle strikes around the boss", near(d.x, BOSS_AT.X) and near(d.z, BOSS_AT.Z))
				check(tag .. ": a circle has no lane width", d.width == nil)
			elseif family == "cut" then
				check(tag .. ": a cut lands half its radius ahead", near(d.x, BOSS_AT.X) and near(d.z, BOSS_AT.Z - attack.Radius * 0.5), d.z)
				check(tag .. ": a cut carries the arc its hit test uses", d.arc == (attack.Arc or 150) and finite(d.arc), d.arc)
				check(tag .. ": a cut has no lane width", d.width == nil)
			else
				check(tag .. ": a lane ends at the aim", near(d.x, BOSS_AT.X) and near(d.z, BOSS_AT.Z - 4), d.z)
				check(tag .. ": a lane reaches 5 studs either side", d.width == 5, d.width)
			end
			if attack.Kind == "PerilousSweep" or attack.Kind == "Tail" then
				check(tag .. ": a sweep carries the height its hit test uses", d.height == (attack.Height or 5) and finite(d.height), d.height)
			else
				check(tag .. ": height is the move's own, or absent", d.height == attack.Height and (d.height == nil or finite(d.height)), d.height)
			end
			check(tag .. ": arc is a finite number or absent", d.arc == nil or finite(d.arc), d.arc)
			check(tag .. ": hits is a plain list of numbers", numberList(d.hits))
			local same = numberList(d.hits) and #d.hits == #struck[index]
			if same then
				for i, id in d.hits do same = same and id == struck[index][i] end
			end
			check(tag .. ": hits are the fighters the strike reached, in order", same, if numberList(d.hits) then table.concat(d.hits, ",") else "?")
			local far = false
			if numberList(d.hits) then
				for _, id in d.hits do far = far or id == FAR end
			end
			check(tag .. ": a fighter 300 studs away is never in hits", not far)
			if attack.Kind == "Tail" then
				check(tag .. ": a tail reaches the fighter behind and not the one in front", #d.hits == 1 and d.hits[1] == BEHIND)
			elseif (attack.Kind == "PerilousCut" and (attack.Arc or 150) <= 180) or family == "lane" then
				check(tag .. ": the fighter in front is reached and the one behind is not", #d.hits == 1 and d.hits[1] == FRONT,
					if numberList(d.hits) then table.concat(d.hits, ",") else "?")
			end
		end
	end
end
check("the catalogue has strike moves to run", moves >= 6, moves)
-- A kind no catalogued move outside the Wyrm's uses (the tail) runs on a probe move, so every strike kind is covered.
for kind, family in STRIKES do
	if seen[kind] then continue end
	local probe = { Id = "Probe" .. kind, Kind = kind, Windup = 1, Radius = 12, Damage = 10, Posture = 10, Element = "Frost" }
	local _, strikes = run(probe)
	local d = strikes[1] and strikes[1].Data or {}
	check(kind .. " probe: one BossStrike with its move, kind and element", #strikes == 1 and d.move == probe.Id and d.kind == kind and d.element == "Frost")
	check(kind .. " probe: finite point, origin, yaw and radius", finite(d.x) and finite(d.y) and finite(d.z) and finite(d.ox) and finite(d.oz)
		and finite(d.yaw) and d.radius == 12)
	check(kind .. " probe: hits is a plain list of numbers", numberList(d.hits))
	if kind == "Tail" then
		check("Tail probe: reaches the fighter behind and not the one in front", numberList(d.hits) and #d.hits == 1 and d.hits[1] == BEHIND,
			if numberList(d.hits) then table.concat(d.hits, ",") else "?")
		check("Tail probe: carries the height its hit test uses and strikes around the boss", d.height == 5 and near(d.x, BOSS_AT.X) and near(d.z, BOSS_AT.Z))
	end
	check(kind .. " probe: family " .. family .. " is known", family == "circle" or family == "cut" or family == "lane")
end

-- A strike that reaches nobody still sends its cue, with an empty list.
do
	local saved = entities[FRONT].Root
	entities[FRONT].Root = { Position = BOSS_AT + V3.new(0, 0, -400), CFrame = CF.new(BOSS_AT + V3.new(0, 0, -400)), AssemblyLinearVelocity = V3.new(0, 0, 0) }
	local savedBehind = entities[BEHIND].Root
	entities[BEHIND].Root = entities[FRONT].Root
	local sweep = { Id = "ProbeSweep", Kind = "PerilousSweep", Windup = 1, Radius = 12, Damage = 10, Posture = 10 }
	local _, strikes = run(sweep)
	check("a strike that reaches nobody still sends BossStrike", #strikes == 1, #strikes)
	check("its hits is an empty table, not nil", #strikes == 1 and type(strikes[1].Data.hits) == "table" and next(strikes[1].Data.hits) == nil)
	check("a move with no element sends none", #strikes == 1 and strikes[1].Data.element == nil)
	entities[FRONT].Root, entities[BEHIND].Root = saved, savedBehind
end
-- A hazard move (a wave, a leap, a breath) is drawn from its BossHazard cue: no BossStrike.
do
	local wave = { Id = "ProbeWave", Kind = "Shockwave", Windup = 1, Radius = 20, Damage = 10, Posture = 10, Speed = 40 }
	local _, strikes = run(wave)
	check("a hazard move sends no BossStrike", #strikes == 0, #strikes)
end

-------------------------------------------------------------------------------------------------
-- 2. AIService warnings: a weapon swing's shape and a shockwave's
-------------------------------------------------------------------------------------------------
local ai = fs.readFile("src/server/Services/AIService.luau")
local function section(first: string, after: string): string
	local start = assert(string.find(ai, first, 1, true), first)
	return string.sub(ai, start, assert(string.find(ai, after, start + #first, true), after) - 1)
end
local sent = {}
local bodies: { [number]: any } = {}
local function foe(id: number, sparse: boolean?)
	local attributes, model = {}, {}
	function model:SetAttribute(key, value) attributes[key] = value end
	function model:GetAttribute(key) return attributes[key] end
	local at = V3.new(12, 140, -7)
	bodies[id] = if sparse then { Id = id, Model = model, Fighter = { Weapon = "Jian" }, Root = { Position = at } }
		else { Id = id, Model = model, Fighter = { Weapon = "Jian" }, Humanoid = { HipHeight = 2.5 },
			Root = { Position = at, CFrame = CF.new(at) * CF.Angles(0, math.rad(90), 0), Size = V3.new(2, 2, 1) } }
	return bodies[id]
end
local env = {
	Characters = { Now = function() return now end, GetEntity = function(id) return bodies[id] end, Cue = function(kind, id, data) table.insert(sent, { Kind = kind, Source = id, Data = data }) end },
	Weapons = { isBossOnly = function() return false end },
	AnimationRules = { Melee = {} },
	Telegraph = { shockwave = function(wave, t) return t, t + wave.Windup end },
	math = math, string = string, table = table,
}
local fns = luau.load(section("local function publishTelegraph(", "local function queueAttack(")
	.. section("local function scheduleShockwave(", "local function releaseShockwave(")
	.. "\nreturn { publish = publishTelegraph, schedule = scheduleShockwave }", { debugName = "AIService telegraphs", environment = env })()

foe(-1)
local swings = 0
for id in Weapons.Weapons do
	local weapon = Weapons.get(id)
	local list = {}
	for _, key in { "Heavy", "WeaponArt", "RunningAttack" } do
		local move = weapon[key]
		if type(move) == "table" and move.Id then table.insert(list, move) end
	end
	for _, move in list do
		swings += 1
		table.clear(sent)
		fns.publish({ Id = -1, Kind = "Mob" }, move, if move.Unblockable then "Perilous" else "Heavy", 123.5)
		local cue = sent[1]
		local d = cue and cue.Data or {}
		local label = move.Id
		check(label .. ": one Telegraph from the foe, class, move and impact as before", #sent == 1 and cue.Kind == "Telegraph" and cue.Source == -1
			and d.move == move.Id and d.impact == 123.5 and (d.class == "Heavy" or d.class == "Perilous"))
		check(label .. ": kind names a thrust for a piercing move and a cut otherwise",
			d.kind == (if move.DamageType == "Pierce" then "WeaponThrust" else "WeaponCut"), d.kind)
		check(label .. ": radius is its reach plus the lunge share, finite and above 0",
			near(d.radius, move.Reach + move.Lunge * 0.35) and d.radius > 0, d.radius)
		check(label .. ": arc is the move's", d.arc == move.Arc and finite(d.arc), d.arc)
		check(label .. ": x and z are where the foe stands, y the ground under it",
			near(d.x, 12) and near(d.z, -7) and near(d.y, 140 - 2.5 - 1), d.y)
		check(label .. ": yaw is the way the foe faces", sameAngle(d.yaw, math.atan2(-1, 0)), d.yaw)
	end
end
check("every weapon's heavy, art and running attack was run", swings >= 13, swings)

-- A light swing warns on the plate only: no Telegraph cue.
table.clear(sent)
fns.publish({ Id = -1, Kind = "Mob" }, Weapons.get("Jian").Light[1], "Light", 50)
check("a light swing sends no Telegraph cue", #sent == 0, #sent)
-- A body with a root position and nothing else (an offline stub, a rig mid-build) still warns, without a yaw.
foe(-2, true)
table.clear(sent)
fns.publish({ Id = -2, Kind = "Mob" }, Weapons.get("Jian").Heavy, "Heavy", 60)
check("a bare body still warns: position from its root, 3 studs to the ground, no yaw",
	#sent == 1 and near(sent[1].Data.x, 12) and near(sent[1].Data.y, 137) and near(sent[1].Data.z, -7) and sent[1].Data.yaw == nil)
-- A foe that has left still warns its plate's listeners, with the shape and no place.
table.clear(sent)
fns.publish({ Id = -99, Kind = "Mob" }, Weapons.get("Jian").Heavy, "Heavy", 70)
check("a foe with no body sends the shape and no position",
	#sent == 1 and sent[1].Data.kind == "WeaponThrust" and finite(sent[1].Data.radius) and sent[1].Data.x == nil and sent[1].Data.y == nil)

-- Shockwaves: the three shapes in the game's own data.
local function waveOf(mob: string, pick: (any) -> boolean)
	local row = World.Mobs[mob]
	for _, signature in row.Signatures or { row.Signature } do
		if pick(signature.Shockwave) then return signature.Shockwave end
	end
	return nil
end
local shapes = {
	{ Name = "the Warden's toll (a ring)", Wave = waveOf("HollowBellWarden", function(w) return not w.Thrown and not w.HalfWidth end), Kind = "Shockwave" },
	{ Name = "the grave-robber captain's salt (thrown)", Wave = waveOf("GraveRobberCaptain", function(w) return w.Thrown == true end), Kind = "ThrownWave" },
	{ Name = "the toll captain's thrust (a lane)", Wave = waveOf("TollCaptain", function(w) return w.HalfWidth ~= nil end), Kind = "LaneWave" },
}
for _, shape in shapes do
	local wave = shape.Wave
	check(shape.Name .. ": found in WorldDefinitions", wave ~= nil)
	if not wave then continue end
	table.clear(sent)
	local agent = { Id = -1, Kind = "Mob" }
	now = 200
	fns.schedule(agent, wave, now, true)
	local d = sent[1] and sent[1].Data or {}
	check(shape.Name .. ": one perilous Telegraph named Shockwave", #sent == 1 and sent[1].Kind == "Telegraph" and sent[1].Source == -1
		and d.class == "Perilous" and d.move == "Shockwave")
	check(shape.Name .. ": kind is " .. shape.Kind, d.kind == shape.Kind, d.kind)
	check(shape.Name .. ": radius is the wave's and impact its windup's end", d.radius == wave.Radius and near(d.impact, 200 + wave.Windup), d.impact)
	check(shape.Name .. ": the pending wave lands at the cue's impact", agent.Shockwave ~= nil and agent.Shockwave.At == d.impact and agent.Shockwave.Wave == wave)
	check(shape.Name .. ": x and z are where the foe stands, y the ground under it", near(d.x, 12) and near(d.z, -7) and near(d.y, 136.5), d.y)
	check(shape.Name .. ": width is the lane's reach either side, or absent",
		if wave.HalfWidth then near(d.width, wave.HalfWidth) else d.width == nil, d.width)
end
-- A phase wave held back by an encounter handoff warns for the later moment.
table.clear(sent)
now = 300
fns.schedule({ Id = -1, Kind = "Boss" }, { Windup = 1, Radius = 30, Damage = 1, Posture = 1, Unblockable = true }, now, false, 304)
check("a wave held to a later moment warns for that moment", #sent == 1 and near(sent[1].Data.impact, 304), sent[1] and sent[1].Data.impact)

-------------------------------------------------------------------------------------------------
-- 3. Boss warnings: every pulse carries its shape, a ritual is marked at its centre, the Wyrm's lap and gust
-------------------------------------------------------------------------------------------------
local function telegraphs(): { any }
	local list = {}
	for _, cue in cues do
		if cue.Kind == "Telegraph" then table.insert(list, cue) end
	end
	return list
end
do
	local multi = 0
	for listName, list in Catalog do
		if type(list) ~= "table" or listName == "Wyrm" or listName == "BaizeHunt" then continue end
		for _, attack in list do
			if type(attack) ~= "table" or not STRIKES[attack.Kind] then continue end
			run(attack)
			local warned = telegraphs()
			local label = attack.Id .. " warnings"
			check(label .. ": one a pulse", #warned == Rules.pulseCount(attack), #warned)
			local first = warned[1] and warned[1].Data
			check(label .. ": the first names pulse 1 and the move's motion", first ~= nil and first.pulse == 1 and first.motion == attack.Motion,
				first and first.motion)
			if #warned > 1 then multi += 1 end
			for index = 2, #warned do
				local d = warned[index].Data
				local tag = label .. " pulse " .. index
				check(tag .. ": numbered", d.pulse == index, d.pulse)
				-- a later thrust leaves his own feet, not the lane he flew (test_hit_areas)
				local lunge = attack.Motion == "Lunge" and (attack.Kind == "PerilousThrust" or attack.Kind == "ShieldCharge")
				check(tag .. ": the same shape as the first (radius, origin, aim, ground, element)", first ~= nil and near(d.radius, first.radius)
					and (lunge or near(d.ox, first.ox) and near(d.oz, first.oz)) and near(d.x, first.x) and near(d.y, first.y) and near(d.z, first.z)
					and d.element == attack.Element)
				check(tag .. ": for its own later moment", finite(d.impact) and d.impact > warned[index - 1].Data.impact)
			end
		end
	end
	check("moves with more than one pulse were run", multi >= 3, multi)
end
-- A ritual burns around the arena's centre, so its warning is marked there and not on the target.
do
	WorldStub.Bosses.ProbeCourt = { Arena = { Center = V3.new(500, 0, 600), Size = V3.new(300, 1, 300) } }
	entities[BOSS].Model:SetAttribute("AsuraEncounter", "ProbeCourt")
	local rituals = 0
	for listName, list in Catalog do
		if type(list) ~= "table" or listName == "Wyrm" then continue end
		for _, attack in list do
			if type(attack) ~= "table" or attack.Kind ~= "Ritual" then continue end
			rituals += 1
			run(attack)
			local warned, hazard = telegraphs()[1], nil
			for _, cue in cues do
				if cue.Kind == "BossHazard" then hazard = cue end
			end
			check(attack.Id .. ": warned at the arena's centre", warned ~= nil and near(warned.Data.x, 500) and near(warned.Data.z, 600),
				warned and warned.Data.x)
			check(attack.Id .. ": where its hazard then burns", hazard ~= nil and warned ~= nil and near(hazard.Data.x, warned.Data.x)
				and near(hazard.Data.z, warned.Data.z))
		end
	end
	check("the catalogue's rituals were run", rituals >= 2, rituals)
	local sweep = { Id = "ProbeSweep", Kind = "PerilousSweep", Windup = 1, Radius = 12, Damage = 10, Posture = 10 }
	run(sweep)
	local warned = telegraphs()[1]
	check("any other move is still warned at its aim", warned ~= nil and near(warned.Data.x, entities[FRONT].Root.Position.X)
		and near(warned.Data.z, entities[FRONT].Root.Position.Z))
	entities[BOSS].Model:SetAttribute("AsuraEncounter", nil)
	WorldStub.Bosses.ProbeCourt = nil
end
-- The Wyrm: its lap sends BossOrbit at the start, and the wing sweep's warning carries its gust.
do
	WorldStub.Bosses.AzureWyrm = { Arena = { Center = V3.new(0, 0, 0), Size = V3.new(400, 1, 400) }, Spawn = V3.new(0, 23, 0) }
	local wyrm = entities[BOSS]
	wyrm.Model:SetAttribute("AsuraEncounter", "AzureWyrm")
	wyrm.Humanoid = { HipHeight = 6 }
	wyrm.Root.Size = V3.new(8, 6, 16)
	wyrm.Root.CFrame = CF.new(wyrm.Root.Position)
	local function find(id: string)
		for _, attack in Catalog.Wyrm do
			if attack.Id == id then return attack end
		end
		return nil
	end
	local orbit, sweep = find("Orbit"), find("WingSweep")
	check("the catalogue has the Wyrm's Orbit and WingSweep", orbit ~= nil and sweep ~= nil)
	if orbit and sweep then
		table.clear(cues)
		now += 60
		Attacks.start(BOSS, orbit, FRONT, allowed, now)
		local lap
		for _, cue in cues do
			if cue.Kind == "BossOrbit" then lap = cue end
		end
		local d = lap and lap.Data
		check("Orbit: one BossOrbit at the start, from the Wyrm", lap ~= nil and lap.Source == BOSS and d.move == "Orbit" and near(d.start, now))
		check("Orbit: it ends after it starts", d ~= nil and finite(d.finish) and d.finish > d.start, d and d.finish)
		check("Orbit: the circle's centre, radius and height are finite", d ~= nil and finite(d.x) and finite(d.y) and finite(d.z)
			and finite(d.radius) and d.radius > 0 and finite(d.height) and finite(d.laps) and finite(d.speed))
		check("Orbit: the circle is the arena's, capped at half its narrow side", d ~= nil and near(d.x, 0) and near(d.z, 0) and d.radius <= 200)
		check("Orbit: it names no stage, so the staged-cue route leaves it alone", d ~= nil and d.stage == nil)
		Attacks.cancel(BOSS)
		table.clear(cues)
		now += 60
		Attacks.start(BOSS, sweep, FRONT, allowed, now)
		local warned = telegraphs()[1]
		check("WingSweep: its warning carries the gust's reach", warned ~= nil and warned.Data.gust == sweep.Gust and finite(warned.Data.gust),
			warned and warned.Data.gust)
		Attacks.cancel(BOSS)
		table.clear(cues)
		now += 60
		Attacks.start(BOSS, find("AzureTail"), FRONT, allowed, now)
		warned = telegraphs()[1]
		check("a Wyrm move with no gust sends none", warned ~= nil and warned.Data.gust == nil)
		Attacks.cancel(BOSS)
	end
	wyrm.Model:SetAttribute("AsuraEncounter", nil)
	wyrm.Humanoid = nil
	WorldStub.Bosses.AzureWyrm = nil
end

-------------------------------------------------------------------------------------------------
-- 4. The lock cue: a thrown wave's landing point and a lane's heading, once they stop following
-------------------------------------------------------------------------------------------------
do
	local hits, lockCues = {}, {}
	local attributes = {}
	local things: { [number]: any } = {}
	local function thing(id: number, kind: string, at: any)
		things[id] = { Id = id, Kind = kind, Root = { Position = at, Size = V3.new(2, 2, 1) }, Humanoid = { HipHeight = 2 }, Fighter = { State = "Idle" },
			Model = { Parent = true, SetAttribute = function(_, k, v) attributes[k] = v end } }
		return things[id]
	end
	local thrower = thing(-1, "Mob", V3.new(0, 143, 0)) -- stands on ground at Y 140
	local player = thing(1, "Player", V3.new(0, 143, 20))
	local clock = 0
	local lockEnv = {
		Characters = {
			Now = function() return clock end,
			Cue = function(kind, id, data) table.insert(lockCues, { Kind = kind, Source = id, Data = data }) end,
			GetEntity = function(id) return things[id] end, StopMoving = function() end, SetGuard = function() end, Face = function() end,
			Entities = function() return { things[1] } end,
			ApplyArea = function(_, target) table.insert(hits, target) end,
		},
		Schema = { isStunned = function(state) return state == "Hitstun" end },
		Telegraph = { shockwave = function(wave, t) return t, t + wave.Windup end },
		World = World, math = math, table = table, string = string, pairs = pairs, next = next,
	}
	local signature = luau.load(section("local function scheduleShockwave(", "-- Agent loop") .. "\nreturn updateSignature",
		{ debugName = "AIService signatures", environment = lockEnv })()
	local function update(agent, mob, e, t: number) clock = t; return signature(agent, mob, e, t) end
	local function agentFor()
		return { Id = -1, Kind = "Mob", Mode = "Combat", Target = 1, NextSpecial = 0,
			Rng = { NextNumber = function(_, a) return a end, NextInteger = function(_, a) return a end } }
	end
	local function locks(): { any }
		local list = {}
		for _, cue in lockCues do
			if cue.Kind == "ShockwaveLock" then table.insert(list, cue) end
		end
		return list
	end
	local shapes = {
		{ Name = "thrown", Wave = { Windup = 1.2, Radius = 9, Damage = 10, Posture = 10, Thrown = true } },
		{ Name = "lane", Wave = { Windup = 1.2, Radius = 30, Damage = 10, Posture = 10, HalfWidth = 3 } },
	}
	for _, shape in shapes do
		local mob = { Signature = { Id = "Probe", Range = 60, IntervalMin = 5, IntervalMax = 6, Shockwave = shape.Wave } }
		for _, cancelled in { false, true } do
			table.clear(lockCues); table.clear(hits)
			thrower.Fighter.State = "Idle"
			player.Root.Position = V3.new(0, 143, 20)
			local agent = agentFor()
			local t0 = 1000
			update(agent, mob, thrower, t0)
			local at = agent.Shockwave and agent.Shockwave.At
			local tag = shape.Name .. (if cancelled then " (cancelled)" else "")
			check(tag .. ": the signature starts", finite(at))
			if not finite(at) then continue end
			-- The target walks sideways through the windup; the wave follows until 0.35 s before impact.
			local t = t0
			while t < at - 0.5 do
				t += 0.1
				player.Root.Position = V3.new((t - t0) * 10, 143, 20)
				update(agent, mob, thrower, t)
			end
			check(tag .. ": no lock cue while the wave still follows", #locks() == 0, #locks())
			if cancelled then
				thrower.Fighter.State = "Hitstun"
				update(agent, mob, thrower, t + 0.05)
				update(agent, mob, thrower, at + 0.1)
				check(tag .. ": a cancelled wave sends no lock cue and strikes nobody", #locks() == 0 and #hits == 0)
				continue
			end
			local followed = player.Root.Position
			t = at - 0.3
			player.Root.Position = V3.new(200, 143, 200) -- a last-moment move the wave no longer follows
			update(agent, mob, thrower, t)
			update(agent, mob, thrower, t + 0.1)
			local sentLocks = locks()
			check(tag .. ": one lock cue, once", #sentLocks == 1, #sentLocks)
			local d = sentLocks[1] and sentLocks[1].Data
			if not d then continue end
			check(tag .. ": from the thrower, for the same impact as the wave", sentLocks[1].Source == -1 and near(d.impact, at))
			check(tag .. ": names its shape and target", d.kind == (if shape.Wave.Thrown then "ThrownWave" else "LaneWave") and d.target == 1)
			check(tag .. ": finite point, origin and radius", finite(d.x) and finite(d.y) and finite(d.z) and finite(d.ox) and finite(d.oz)
				and near(d.radius, shape.Wave.Radius))
			check(tag .. ": the ground under the thrower", near(d.y, 140), d.y)
			check(tag .. ": the origin is the thrower", near(d.ox, 0) and near(d.oz, 0))
			if shape.Wave.Thrown then
				check(tag .. ": the point is where the wave last followed its target", near(d.x, followed.X) and near(d.z, followed.Z), d.x)
				check(tag .. ": no heading or width on a thrown wave", d.fx == nil and d.fz == nil and d.width == nil)
			else
				local dx, dz = followed.X, followed.Z
				local len = math.sqrt(dx * dx + dz * dz)
				check(tag .. ": the heading is toward where the target last was, unit length", near(d.fx, dx / len) and near(d.fz, dz / len), d.fx)
				check(tag .. ": the point is the thrower and the width the lane's reach either side", near(d.x, 0) and near(d.z, 0) and near(d.width, 3))
			end
			-- The cue changes nothing about the hit: the wave lands where it locked, so the target that ran is missed.
			table.clear(hits)
			update(agent, mob, thrower, at + 0.01)
			check(tag .. ": the wave still lands where it locked (the late mover is missed)", #hits == 0 and agent.Shockwave == nil, #hits)
		end
		-- And it still strikes a target that stays put.
		table.clear(lockCues); table.clear(hits)
		thrower.Fighter.State = "Idle"
		player.Root.Position = V3.new(0, 143, 8)
		local agent = agentFor()
		update(agent, mob, thrower, 2000)
		local at = agent.Shockwave.At
		local t = 2000
		while t < at + 0.05 do
			t += 0.1
			update(agent, mob, thrower, t)
		end
		check(shape.Name .. ": a target that stays is struck once, with one lock cue before it", #hits == 1 and #locks() == 1, #hits)
		local release
		for _, cue in lockCues do
			if cue.Kind == "Shockwave" then release = cue.Data end
		end
		local lock = locks()[1].Data
		check(shape.Name .. ": the release cue keeps its radius and point", release ~= nil and near(release.radius, shape.Wave.Radius)
			and finite(release.x) and finite(release.y) and finite(release.z))
		if shape.Wave.HalfWidth then
			check("lane: the release carries the heading and reach the lock cue named", release ~= nil and near(release.fx, lock.fx)
				and near(release.fz, lock.fz) and near(release.width, 3))
		else
			check("thrown: the release has no heading and lands on the locked point", release ~= nil and release.fx == nil and release.fz == nil
				and release.width == nil and near(release.x, lock.x) and near(release.z, lock.z))
		end
	end
	-- A ring wave follows nobody: no lock cue.
	table.clear(lockCues)
	local agent = agentFor()
	local ring = { Signature = { Id = "ProbeRing", Range = 60, IntervalMin = 5, IntervalMax = 6, Shockwave = { Windup = 1, Radius = 20, Damage = 1, Posture = 1 } } }
	update(agent, ring, thrower, 3000)
	for step = 1, 12 do update(agent, ring, thrower, 3000 + step * 0.1) end
	check("a ring wave sends no lock cue", #locks() == 0, #locks())
end

-------------------------------------------------------------------------------------------------
-- 5. A deathblow the boss survives: BossDeathblow, and whether it breaks him into his next phase
-------------------------------------------------------------------------------------------------
do
	local branch = section('if event.Kind == "Deathblow" and victim.Boss then', 'elseif (event.Kind == "Hit" or event.Kind == "CounterHit") and victim.Mode ~= "Combat"')
	local out = {}
	local fighters: { [number]: any } = {}
	local partners: { number } = {}
	local claimed = false
	local onDeathblow = luau.load("return function(event, victim)\n" .. branch .. "\nend\nend", { debugName = "AIService deathblow", environment = {
		Characters = { GetEntity = function(id) return fighters[id] end, Cue = function(kind, id, data) table.insert(out, { Kind = kind, Source = id, Data = data }) end },
		BossDuo = { members = function() return partners end, claimFinish = function() if claimed then return false end claimed = true; return true end },
		World = World, math = math,
	} })()
	local boss = { Id = "ProbeBoss", Phases = { {}, { OnDeathblow = true }, { HPFraction = 0.3 } } }
	local function strike(phase: number, hp: number, pendingKO: boolean, partnerState: string?)
		table.clear(out)
		claimed = false
		fighters[-10] = { Fighter = { ActiveHP = hp, MaxHP = 100, PendingKO = pendingKO, State = "DeathblowVictim" } }
		partners = if partnerState then { -10, -11 } else { -10 }
		fighters[-11] = if partnerState then { Fighter = { State = partnerState } } else nil
		local victim = { Id = -10, Boss = boss, Phase = phase, Deathblows = 0 }
		onDeathblow({ Kind = "Deathblow", Source = 1, Target = -10 }, victim)
		return out, victim
	end
	local sentNow, victim = strike(1, 60, false)
	local d = sentNow[1] and sentNow[1].Data
	check("a deathblow he survives sends one BossDeathblow from the boss", #sentNow == 1 and sentNow[1].Kind == "BossDeathblow" and sentNow[1].Source == -10)
	check("it names the boss, his phase and who struck", d ~= nil and d.boss == "ProbeBoss" and d.phase == 1 and d.by == 1)
	check("phaseBreak is true when the deathblow opens his next phase", d ~= nil and d.phaseBreak == true)
	check("the deathblow count still rises by one", victim.Deathblows == 1)
	sentNow = strike(2, 60, false)
	check("phaseBreak is false when the next phase waits on his health", #sentNow == 1 and sentNow[1].Data.phaseBreak == false and sentNow[1].Data.phase == 2)
	sentNow = strike(2, 20, false)
	check("phaseBreak is true when his health has already crossed the next phase's mark", #sentNow == 1 and sentNow[1].Data.phaseBreak == true)
	sentNow = strike(3, 0, true)
	check("the final deathblow sends BossFinish alone", #sentNow == 1 and sentNow[1].Kind == "BossFinish" and sentNow[1].Data.boss == "ProbeBoss")
	sentNow = strike(3, 0, true, "Idle")
	check("with a partner still standing it is not the finish: BossDeathblow, no phase break", #sentNow == 1 and sentNow[1].Kind == "BossDeathblow"
		and sentNow[1].Data.phaseBreak == false)
	sentNow = strike(3, 0, true, "KO")
	check("with the partner down it is the finish", #sentNow == 1 and sentNow[1].Kind == "BossFinish")
end

-------------------------------------------------------------------------------------------------
-- 6. Sovereign Wu's shadow-step names where she left from
-------------------------------------------------------------------------------------------------
do
	local tactics = fs.readFile("src/server/Services/BossTactics.luau")
	local cueAt = string.find(tactics, 'Characters.Cue("BossTeleport", id, {', 1, true)
	local moveAt = string.find(tactics, "Characters.Teleport(id, if (face - destination).Magnitude > 0.1 then CFrame.lookAt(destination, face)", 1, true)
	local readAt = string.find(tactics, "local left = e.Root.Position", 1, true)
	check("BossTeleport is sent before the teleport, from a position read before both", readAt ~= nil and cueAt ~= nil and moveAt ~= nil
		and readAt < cueAt and cueAt < moveAt)
	local payload = cueAt and string.match(string.sub(tactics, cueAt), "%b{}")
	check("it carries the destination and the departure point", payload ~= nil and string.find(payload, "x = destination.X", 1, true) ~= nil
		and string.find(payload, "ox = left.X", 1, true) ~= nil and string.find(payload, "oy = left.Y", 1, true) ~= nil
		and string.find(payload, "oz = left.Z", 1, true) ~= nil and string.find(payload, 'stage = "arrive"', 1, true) ~= nil, payload)
	-- The blink in two beats (10 Dec 2026): a gather cue where she stands, the vanish half a second later.
	local gatherAt = string.find(tactics, 'Characters.Cue("BossTeleport", id, { stage = "gather", at = now + BLINK_GATHER, tx = destination.X', 1, true)
	local gather = gatherAt and string.match(string.sub(tactics, gatherAt), "%b{}")
	check("the gather cue names the landing as tx, ty, tz and carries no x, so an unkeyed client blooms at her feet", gather ~= nil
		and string.find(gather, "tz = destination.Z", 1, true) ~= nil and string.find(gather, " x = ", 1, true) == nil, gather)
	check("she gathers for 0.5 s, held still, and nothing moves her on the gather tick", string.find(tactics, "local BLINK_GATHER = 0.5", 1, true) ~= nil
		and string.find(tactics, "schedule.Blink = { At = now + BLINK_GATHER, To = destination }\n\t\tCharacters.StopMoving(id)", 1, true) ~= nil
		and select(2, string.gsub(tactics, "Characters.Teleport%(", "")) == 1)
	check("a knockout or a broken stance in the gather keeps her here; the step waits out the rest", string.find(tactics,
		'if e.Fighter.State == "KO" or e.Fighter.State == "StanceBroken" then schedule.Blink = nil; return false end\n\t\tif now < blink.At then return true end', 1, true) ~= nil)
end

-------------------------------------------------------------------------------------------------
-- 7. What the client draws from the new warnings: a ring only where the hit is a circle
-------------------------------------------------------------------------------------------------
do
	local EffectsScene = require("./boss_effects_scene")
	local function pieces(data): number
		local h = EffectsScene.new()
		return (select(3, h.ring(h.cue("Telegraph", data, 0))))
	end
	local base = { class = "Heavy", move = "Probe", impact = 1, radius = 12, x = 5, y = 0, z = 5 }
	local function with(extra)
		local data = table.clone(base)
		for key, value in extra do data[key] = value end
		return data
	end
	check("a weapon cut across an arc draws no ring", pieces(with({ kind = "WeaponCut", arc = 120 })) == 0)
	check("a weapon cut with no arc listed draws no ring", pieces(with({ kind = "WeaponCut" })) == 0)
	check("a weapon thrust draws no ring", pieces(with({ kind = "WeaponThrust", arc = 30 })) == 0)
	check("a lane wave draws no ring", pieces(with({ kind = "LaneWave", width = 3 })) == 0)
	check("a thrown wave draws no ring at the thrower", pieces(with({ kind = "ThrownWave" })) == 0)
	check("shots that follow their target draw no ring round him", pieces(with({ kind = "Barrage", radius = 90 })) == 0)
	for kind, drawn in { Barrage = false, Shockwave = true } do -- only a wave runs out over the floor when it lands
		local h = EffectsScene.new()
		h.cue("BossHazard", { move = "Probe", kind = kind, start = 0, radius = 90, speed = 34, x = 5, y = 0, z = 5 }, 0)
		check(kind .. (if drawn then " sends its front out" else " sends out no front that hurts nobody"), (#h.Camera:GetChildren() > 0) == drawn, #h.Camera:GetChildren())
	end
	check("a cut that sweeps the full circle draws the ring", pieces(with({ kind = "WeaponCut", arc = 360 })) > 0)
	check("a ring shockwave draws the ring", pieces(with({ kind = "Shockwave" })) > 0)
	check("a boss's own sweep still draws its ring", pieces(with({ kind = "PerilousSweep" })) > 0)
	-- Every catalogued weapon swing: the ring appears exactly when the server's arc is a full circle.
	local circles, arcs = 0, 0
	for id in Weapons.Weapons do
		local weapon = Weapons.get(id)
		for _, key in { "Heavy", "WeaponArt", "RunningAttack" } do
			local move = weapon[key]
			if type(move) ~= "table" or not move.Id then continue end
			table.clear(sent)
			fns.publish({ Id = -1, Kind = "Mob" }, move, if move.Unblockable then "Perilous" else "Heavy", 1)
			local data = sent[1] and sent[1].Data
			if not data then continue end
			local circle = data.kind == "WeaponCut" and (move.Arc or 0) >= 360
			if circle then circles += 1 else arcs += 1 end
			check(id .. " " .. move.Id .. ": ring only for a full circle", (pieces(data) > 0) == circle, move.Arc)
		end
	end
	check("both kinds of swing were seen", circles >= 1 and arcs >= 10, circles .. " circles, " .. arcs .. " arcs")
	-- The Titan's elements have their own colours, so his warnings no longer fall back to red.
	local effects = fs.readFile("src/client/Controllers/BossEffects.luau")
	check("BossEffects names a colour for Earth and for Magma", string.find(effects, "Earth = Color3.fromRGB(", 1, true) ~= nil
		and string.find(effects, "Magma = Color3.fromRGB(", 1, true) ~= nil)
	-- A held hazard area is a dim, eased ground glow: at most LuminanceCap of screen luminance over a black floor for every
	-- element colour (and the red fallback), eased in and out over at least MoodMinRamp, through Comfort.flash (11 Dec:
	-- Cairn's MagmaWake disc stepped the whole frame from 64 to 127 luma in one frame).
	local Comfort = require("../src/shared/EffectsPreference")
	local glow, ramp, dim = string.match(effects, "local AREA_GLOW, AREA_RAMP, AREA_DIM = ([%d%.]+), ([%d%.]+), ([%d%.]+)")
	glow, ramp, dim = tonumber(glow), tonumber(ramp), tonumber(dim)
	local function lin(v: number): number
		v /= 255
		return if v <= 0.04045 then v / 12.92 else ((v + 0.055) / 1.055) ^ 2.4
	end
	local worst = 0
	for r, g, b in string.gmatch(effects .. " (220, 35, 52)", "%((%d+), (%d+), (%d+)%)") do
		local k = 1 - (dim or 0)
		worst = math.max(worst, (glow or 1) * (0.2126 * lin(tonumber(r) :: number * k) + 0.7152 * lin(tonumber(g) :: number * k)
			+ 0.0722 * lin(tonumber(b) :: number * k)))
	end
	check("a held hazard area glows dimly: at most LuminanceCap, eased over MoodMinRamp, through Comfort.flash",
		glow ~= nil and ramp ~= nil and worst <= Comfort.LuminanceCap and (ramp :: number) >= Comfort.MoodMinRamp
			and string.find(effects, "Transparency = 1 - Comfort.flash(AREA_GLOW)", 1, true) ~= nil
			and string.find(effects, "Enum.EasingStyle.Sine, Enum.EasingDirection.InOut", 1, true) ~= nil,
		string.format("worst %.3f", worst))
end

-- The warning ring's redo (orchestrator, 11 Dec): a telegraph no longer grows a ring out from the target (it read as the
-- wave leaving early). It holds the true radius from the first frame, eases in through Comfort.flash over at least MinRamp,
-- and a wave a jump clears shows a line at the top of its hit band; the travelling fronts stand that tall.
do
	local tremor
	for _, attack in Catalog.Titan do if attack.Id == "WorldTremor" then tremor = attack end end
	local Comfort = require("../src/shared/EffectsPreference")
	local roblox = require("@lune/roblox")
	local EffectsScene = require("./boss_effects_scene")
	local Enum = roblox.Enum
	local h = EffectsScene.new()
	local origin, aim = roblox.Vector3.new(0, 3, 0), roblox.Vector3.new(40, 3, 10)
	local started = h.cue("Telegraph", EffectsScene.telegraph(tremor, origin, aim, 3, 0), 0)
	local moving, eased, floorY, topY = 0, true, math.huge, -math.huge
	for _, t in started do
		if t.Goal.Position then moving += 1 end
		if t.Goal.Transparency and (t.Info.Time < Comfort.MinRamp or t.Info.Style ~= Enum.EasingStyle.Sine) then eased = false end
		floorY, topY = math.min(floorY, t.Part.Position.Y), math.max(topY, t.Part.Position.Y)
	end
	local centre, radius, pieces, held = h.ring(started)
	check("a shockwave's warning holds its true radius round its boss from the first frame, eased in, held to the impact", moving == 0 and eased
		and pieces == 32 and math.abs(radius - tremor.Radius) < 1e-6 and centre and math.abs(centre.X - origin.X) < 1e-6
		and math.abs(held - math.max(Rules.MinimumWarning, tremor.Windup)) < 1e-6, string.format("%d moving, radius %.1f", moving, radius))
	check(string.format("its height line stands at the hit band's top (%.1f, catalog %s)", topY - floorY, tostring(tremor.Height)),
		#started == 64 and math.abs(topY - floorY - tremor.Height) < 1e-6)
	local fronts = h.cue("BossHazard", EffectsScene.hazard(tremor, origin, aim, 2), 2)
	local low, top, slab = math.huge, 0, 0
	for _, t in fronts do if t.Goal.Position then low = math.min(low, t.Goal.Position.Y) end end
	for _, t in fronts do
		if t.Goal.Size and t.Goal.Size.Y > 0.4 + 1e-6 then slab += 1 end
		if t.Goal.Position and math.abs(t.Goal.Position.Y - low - tremor.Height) < 1e-6 then top += 1 end
	end
	-- a line at the hit band's top, not a standing wall: full-height bars read as neon slabs and broke the 0.05 cap in Studio
	check("each travelling front draws a thin line at the hit band's top, never a wall", top == 32 * (tremor.Repeats or 1) and slab == 0,
		string.format("%d top, %d slab", top, slab))
	-- the warning sits where the server hits: a boss Shockwave's hazard is centred on the Origin its Telegraph sends as ox/oz
	local attacks, hazards = fs.readFile("src/server/Services/BossAttackService.luau"), fs.readFile("src/server/Services/BossHazards.luau")
	check("a boss shockwave hits round the origin its warning is centred on (server: ox = origin, Hazards.new from current.Origin)",
		attacks:find("ox = (active[id].From or origin).X, oz = (active[id].From or origin).Z", 1, true) ~= nil -- From: a lunging thrust's or charge's, never a wave's
		and attacks:find('if lunge and (attack.Kind == "PerilousThrust" or attack.Kind == "ShieldCharge") then active[id].From = from(land, aim) end', 1, true) ~= nil
		and attacks:find('local origin = if kind == "Leap" then Vector3.new(current.Aim.X, rootY, current.Aim.Z) else current.Origin', 1, true) ~= nil
		and attacks:find("Hazards.new(a, origin, current.Aim", 1, true) ~= nil and hazards:find("local delta = p - h.Origin", 1, true) ~= nil)
end

-------------------------------------------------------------------------------------------------
-- 8. Weapon trail colours are keyed by weapon id
-------------------------------------------------------------------------------------------------
do
	local trails = fs.readFile("src/client/Controllers/WeaponTrails.luau")
	local tableText = string.match(trails, "local COLORS = (%b{})")
	check("WeaponTrails has its colour table", tableText ~= nil)
	-- The stain's picture is a white mask made for tinting; untinted, blood lay on the floor as white dots (Studio film 165, 24 Dec).
	check("blood on the floor is tinted", string.find(fs.readFile("src/client/Controllers/CombatSurfaces.luau"), "decal.Color3 = Color3.fromRGB(", 1, true) ~= nil)
	-- Every strip a swing or a clash draws carries a picture: without one it is a hard bar (films 133 and 165, and version 829, 24 Dec).
	do
		local V3, made = require("@lune/roblox").Vector3, {}
		local function new(class) local o = { ClassName = class }; table.insert(made, o); return o end
		local tweened = {}
		local Geometry = require("@lune/luau").load(fs.readFile("src/client/Controllers/SanguineGeometry.luau"), { debugName = "SanguineGeometry", environment = {
			Instance = { new = new }, Vector3 = V3, CFrame = require("@lune/roblox").CFrame, Color3 = Color3, Enum = require("@lune/roblox").Enum,
			ColorSequence = { new = function(v) return v end }, NumberSequence = { new = function(v) return v end },
			Random = { new = function() return { NextNumber = function(_, low, high) return (low + high) / 2 end } end } } })()
		local ctx = { Part = function(_, _, name, size) local p = new("Part"); p.Name, p.Size, p.Transparency = name, size, 0.35; return p end, Tween = function(_, item, _, goal) table.insert(tweened, { item, goal }) end }
		Geometry.line(ctx, {}, V3.new(0, 0, 0), V3.new(0, 0, 3), 0.1, "red", 0.2, 0.05)
		local strip, body = made[4], made[1]
		check("a line of light is a strip with a picture, not a bar", #made == 4 and strip.ClassName == "Beam" and type(strip.Texture) == "string" and strip.Texture ~= "" and body.Transparency == 1 and body.Size.Z <= 0.1)
		check("it is as wide as asked at each end, and closes", strip.Width0 == 2 * strip.Width1 and tweened[1][1] == strip and tweened[1][2].Width0 == 0 and tweened[1][2].Width1 == 0)
		Geometry.line({ Part = function() return nil end, Tween = function() error("tweened nothing") end }, {}, V3.new(0, 0, 0), V3.new(0, 0, 3), 0.1, "red", 0.2)
		check("over the budget it draws nothing", #made == 4)
		check("the ribbon gives every piece its picture, the sword's heavy cut too", string.find(trails, "item.Attachment0, item.Attachment1, item.FaceCamera, item.Segments = a, b, true, 1\n	item.Texture", 1, true) ~= nil)
	end
	local keys = {}
	for key in string.gmatch(tableText or "", "([%w_]+)%s*=%s*Color3") do table.insert(keys, key) end
	check("the table lists its keyed weapons", #keys >= 4, #keys)
	for _, key in keys do
		check("trail colour key " .. key .. " is a weapon id", Weapons.Weapons[key] ~= nil)
	end
	check("the twin daggers and the catalyst have their own colours", table.find(keys, "TwinDaggers") ~= nil and table.find(keys, "Catalyst") ~= nil)
	check("a weapon with no key falls back to the default colour", string.find(trails, "or DEFAULT_COLOR", 1, true) ~= nil)
	for _, family in { "Unarmed", "Jian", "Dao", "Guandao", "Odachi", "TwinDaggers", "ChainScythe", "WarFan", "Catalyst",
		"PrayerOfTheDefiled", "CalamityBoneCleaver", "HeavenPiercingGuandao", "IronBullMaul" } do
		check("weapon family " .. family .. " has its own trail colour", table.find(keys, family) ~= nil)
	end
	local widths = string.match(trails, "local WIDTHS: [^=]+= (%b{})")
	local w = {}
	for key, value in string.gmatch(widths or "", "([%w_]+)=([%d%.]+)") do
		check("trail width key " .. key .. " is a weapon id", Weapons.Weapons[key] ~= nil)
		w[key] = tonumber(value)
	end
	check("fists and daggers draw thinner than the default, polearms and great blades broader",
		w.Unarmed < 0.3 and w.TwinDaggers < 0.3 and w.Guandao > 0.3 and w.IronBullMaul > 0.3 and w.CalamityBoneCleaver > 0.3)
	check("the Jian keeps the default width its presentation suite pins", w.Jian == nil)
	check("both trail paths read the family width", select(2, string.gsub(trails, "else WIDTHS%[", "")) == 2)
end

-------------------------------------------------------------------------------------------------
-- 9. A wound reads by its damage type, a guarded blow by what it did to the guard (styl-vfx coverage B3-B4)
-------------------------------------------------------------------------------------------------
do
	local V3 = require("@lune/roblox").Vector3
	local calls: { string } = {}
	local emitted = 0
	local made: { any } = {}
	local reducedNow = false
	local vfx = { Folder = {},
		thrust = function() table.insert(calls, "thrust") end,
		burst = function(_, _, _, color, count, _, blood) table.insert(calls, "burst" .. count .. (if blood then "b" else "")); return {} end,
		blood = function() table.insert(calls, "blood") end }
	local stub = { AsurasPath = { Shared = {
		PresentationAssets = { Textures = { Smoke = "rbxassetid://1" } },
		EffectsPreference = { reduced = function() return reducedNow end },
		CombatCueNames = (function() local N: any = { Effects = {} }; function N.register(n, f) N.Effects[n] = f end; return N end)() },
		Simulation = { WeaponSchema = Weapons } } }
	local kicks: { number } = {}
	local newLooks, ash = nil, false
	local Contact = Scene.load("src/client/Controllers/ContactFx.luau", {
		game = { GetService = function() return stub end },
		workspace = { GetAttribute = function(_, name) return if name == "AsuraNewHitLooks" then newLooks else nil end },
		script = { Parent = { CombatVfx = { new = function() return vfx end }, CombatSurfaces = { stain = function() table.insert(calls, "stain") end, bloodless = function() return ash end },
			GroundFx = { kick = function(_, at, strength) table.insert(calls, "kick"); table.insert(kicks, at.Y); table.insert(kicks, strength) end } } },
		Instance = { new = function() local e: any = { Emit = function(_, n) emitted += n end, Destroy = function() end }; table.insert(made, e); return e end },
	})
	local function run(kind: string?)
		table.clear(calls); emitted = 0; table.clear(made)
		Contact.wound(vfx, V3.new(0, 3, 0), V3.new(0, 0, -1), kind, {})
		return table.concat(calls, ",")
	end
	check("a cut keeps the blood spray and stain, with a soft (never stretched) blood mist", run("Slash") == "blood,burst6b" and emitted == 12 and made[1].Orientation == nil)
	check("an untyped hit draws a cut", run(nil) == "blood,burst6b")
	newLooks = true
	check("with the new hit looks on, no blood is drawn under them", run("Slash") == "" and run("Pierce") == "" and run("Blunt") == "" and emitted == 0)
	newLooks, ash = nil, true
	run("Slash")
	local first = made[1].Color.Keypoints[1]
	local dust = first.Value or first[2] or first
	check("without blood a cut throws the same volume, in ember and ash and not in red", emitted == 12 and dust.R < 2.6 * math.max(dust.G, dust.B), dust)
	ash = false
	check("a thrust jets a narrow spray with fewer drops and a thin mist, and stains", run("Pierce") == "thrust,burst9b,stain" and emitted == 10 and made[1].SpreadAngle.X < 20)
	check("the thrust streaks along its jet and travels further than its puffs grow", made[1].Orientation ~= nil
		and made[1].Speed.Min / made[1].Drag > made[1].Size.Keypoints[#made[1].Size.Keypoints].Value)
	run("Slash")
	check("the cut's mist fans flat, an arc and not a ball", made[1].SpreadAngle.X >= 4 * made[1].SpreadAngle.Y)
	check("a blunt blow knocks lit dust with a few drops, no stain", run("Blunt") == "burst5b" and emitted == 18 and made[1].SpreadAngle.X > 80
		and made[1].LightEmission == 0 and made[1].LightInfluence == 1)
	reducedNow = true
	run("Blunt")
	check("reduced effects thins the blunt puff", emitted == 9)
	for id, w in Weapons.Weapons do
		for _, move in (w :: any).Moves or {} do
			check(id .. " " .. tostring(move.Id) .. " has a damage type the wound reads",
				move.DamageType == "Blunt" or move.DamageType == "Slash" or move.DamageType == "Pierce")
		end
	end
	local function guard(kind: string, defender: any?)
		table.clear(calls); emitted = 0; table.clear(made)
		Contact.guard(vfx, V3.new(0, 3, 0), V3.new(0, 0, -1), kind, defender)
		return table.concat(calls, ",")
	end
	reducedNow = false
	local root = { Position = V3.new(0, 3, 0), FindFirstAncestorWhichIsA = function() return "model" end }
	check("a block sparks off the guard with a wisp of steel", guard("Block", root) == "burst12" and emitted == 6)
	check("a guard break tears sparks and a steel puff through", guard("GuardBreak", root) == "burst30" and emitted == 16)
	check("a stance break also knocks the defender's footing", guard("StanceBreak", root) == "burst22,kick" and emitted == 18
		and kicks[1] == 0 and kicks[2] > 2)
	check("three guarded reads differ", guard("Block") ~= guard("GuardBreak") and guard("GuardBreak") ~= guard("StanceBreak"))
	check("ContactFx is mapped in the project", fs.readFile("default.project.json"):find('"ContactFx"', 1, true) ~= nil)
	-- registered against CUE_NAMES.md: every player weapon's four move kinds and three guard reads, and stop clears them
	local Effects = stub.AsurasPath.Shared.CombatCueNames.Effects
	local stop = Contact.start()
	local count = 0
	for _ in Effects do count += 1 end
	check("every player weapon registers Hit per move kind and its three guard reads", count == #Weapons.WeaponKeys * 7
		and Effects.Hit_Jian_Light ~= nil and Effects.Block_Dao ~= nil and Effects.StanceBreak_Unarmed ~= nil)
	table.clear(calls)
	Effects.Hit_Jian_Light({ Point = V3.new(0, 3, 0), Direction = V3.new(0, 0, -1) })
	local jianLight = Weapons.moveForKind(Weapons.Weapons.Jian, "Light")
	check("a named hit draws the wound of that move's damage type",
		(table.concat(calls, ",") == "blood,burst6b") == (jianLight.DamageType == "Slash"))
	stop()
	check("stop unregisters every named contact", next(Effects) == nil)
	check("the client bootstrap starts ContactFx", fs.readFile("src/client/Bootstrap.client.luau"):find("ContactFx.start()", 1, true) ~= nil)
end

-- The BossPhase bloom (orchestrator, 20 Dec): it waits for the cue's reveal, starts on the sphere round the boss's bounds and
-- grows away from her, and a reset before the reveal cancels it.
do
	local EffectsScene = require("./boss_effects_scene")
	local roblox = require("@lune/roblox")
	local h = EffectsScene.new()
	local size = roblox.Vector3.new(4, 12, 3)
	local model = { Parent = h.Camera, GetBoundingBox = function() return roblox.CFrame.new(0, 6, 0), size end }
	local state = { LocalId = 7, Get = function() return { Model = model } end }
	local phase = { Kind = "BossPhase", Source = -5, Time = 0, Data = { boss = "SovereignWu", reveal = 0.55 } }
	h.Effects.cue(phase, state)
	check("BossPhase bloom waits for the reveal", #h.Camera:GetChildren() == 0 and #h.Delayed == 1 and math.abs(h.Delayed[1].At - 0.55) < 1e-6)
	h.cue("None", {})
	local ball = h.Camera:GetChildren()[1]
	check("BossPhase bloom starts on the sphere round the body's bounds", ball ~= nil and ball.Size.X >= size.Magnitude - 1e-6, ball and ball.Size.X)
	local grows = false
	for _, t in h.Tweens do if t.Part == ball and t.Goal.Size and t.Goal.Size.X > ball.Size.X then grows = true end end
	check("BossPhase bloom grows away from the body", grows)
	h.clearCamera()
	h.Effects.cue(phase, state)
	h.Effects.cue({ Kind = "BossReset", Source = -5, Time = 0, Data = {} }, state)
	check("a reset before the reveal cancels the bloom", #h.Delayed == 0)
end

print(string.format("vfx cues: %d passed, %d failed (payload shapes; the ring rule on the offline BossEffects scene; no Studio)", passed, failed))
if failed > 0 then error("vfx cue checks failed") end

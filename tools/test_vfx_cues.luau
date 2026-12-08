--!nonstrict
-- The server cues the VFX kit draws from: BossStrike at a boss strike's contact, and the shape fields on the warnings
-- AIService sends for a weapon swing and a shockwave. The real BossAttackService and the two real AIService functions
-- (cut from their source) run on stub entities. What is checked is each payload's shape: field types, finite numbers and
-- the hits list. Nothing is drawn here and no client is involved: not a Studio run.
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
	GetEntity = function(id) return entities[id] end,
	Entities = function() return entities end,
	Cue = function(kind, id, data) table.insert(cues, { Kind = kind, Source = id, Data = data, Time = now }) end,
	ApplyBossAttack = function(_, target) table.insert(applied, target); return "Queued" end,
}
for _, name in { "StopMoving", "SetGuard", "Face", "Teleport" } do Characters[name] = function() end end
local game = { GetService = function()
	return { AsurasPath = { Shared = { BossTypes = {}, BossEncounterRules = Rules, WorldDefinitions = { Bosses = {}, FogGates = {} },
		BossAttackCatalog = Catalog }, Simulation = { CombatRules = {} } } }
end }
local Motion = { cancel = function() end, clamp = function(_, v) return v end, begin = function() end, approach = function() end,
	step = function() end, partner = function() return nil end }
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
	if type(list) ~= "table" or listName == "Wyrm" then continue end -- the Wyrm's moves run their own staged path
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
	Characters = { GetEntity = function(id) return bodies[id] end, Cue = function(kind, id, data) table.insert(sent, { Kind = kind, Source = id, Data = data }) end },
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
	fns.schedule(agent, wave, 200, true)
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
fns.schedule({ Id = -1, Kind = "Boss" }, { Windup = 1, Radius = 30, Damage = 1, Posture = 1, Unblockable = true }, 300, false, 304)
check("a wave held to a later moment warns for that moment", #sent == 1 and near(sent[1].Data.impact, 304), sent[1] and sent[1].Data.impact)

print(string.format("vfx cues: %d passed, %d failed (payload shapes only; nothing drawn, no client)", passed, failed))
if failed > 0 then error("vfx cue checks failed") end

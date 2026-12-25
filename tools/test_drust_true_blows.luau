--!nonstrict
-- Every blow is warned where it lands. First, Drust's claw and bite land where the paw and the mouth are (switch AsuraTrueBlows, 24 Dec 2026). The real BossAttackService on
-- stand-ins: with the switch off both blows are today's circle round him; with it on the warning, the hit and the drawn blow
-- share one ring at the front of the body he wears, so nobody behind him or beside him is hurt. No Studio, no clip.
local Scene = require("./rig_scene")
local Bodies = require("../src/shared/BossBodies")
local World = require("../src/shared/WorldDefinitions")
local Rules = require("../src/shared/BossEncounterRules")
local Catalog = require("../src/shared/BossAttackCatalog")
local V3, CF = Scene.V3, Scene.CF

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then " " .. tostring(detail) else "")) end
end

local now, on, cues, hurt, entities = 100, false, {}, {}, {}
local Characters = { Now = function() return now end, GetEntity = function(id) return entities[id] end, Entities = function() return entities end,
	Cue = function(kind, _, data) table.insert(cues, { Kind = kind, Data = data }) end,
	ApplyBossAttack = function(_, target) hurt[target] = (hurt[target] or 0) + 1 end }
Characters.Face = function(id, at) entities[id].FaceAim, entities[id].FaceAimAt = at, now end
for _, name in { "SetGuard", "Teleport", "StopMoving", "BrakeTo" } do Characters[name] = function() end end
local Motion = { cancel = function() end, clamp = function(_, v) return v end, begin = function() end, step = function() end, partner = function() return nil end,
	approach = function(_, _, v) return v end, plungeImpact = function(_, _, _, impact) return impact end, brakeEnd = function() return nil end }
local game = { GetService = function()
	return { AsurasPath = { Shared = { BossTypes = {}, BossBodies = Bodies, BossEncounterRules = Rules, WorldDefinitions = World }, Simulation = { CombatRules = {} } } }
end }
local Hazards = Scene.load("src/server/Services/BossHazards.luau", { game = game, script = { Parent = { CharacterService = Characters } } })
local Attacks = Scene.load("src/server/Services/BossAttackService.luau", { game = game, script = { Parent = { CharacterService = Characters, BossMotion = Motion,
	BossHazards = Hazards, EncounterHandoff = { defer = function(_, impact) return impact end } } },
	workspace = { GetAttribute = function(_, key) return if key == "AsuraTrueBlows" then on else nil end } })

local DRUST, SCALE = -20, World.Bosses.VenerableBaize.Scale
local spawn = World.Bosses.VenerableBaize.Spawn
local FEET = V3.new(spawn.X, spawn.Y, spawn.Z)
-- His turning as CharacterService does it: 70 degrees a second toward the last point Face named, for 0.25 s after each order.
local TURN, KEEP = math.rad(World.Bosses.VenerableBaize.NeutralTurnRate), 0.25
local function turn(e, dt)
	if not e.FaceAim or now - e.FaceAimAt > KEEP then return end
	local p = e.Root.Position
	local want = math.atan2(p.X - e.FaceAim.X, p.Z - e.FaceAim.Z)
	local off = (want - e.Yaw + math.pi) % (2 * math.pi) - math.pi
	e.Yaw += math.clamp(off, -TURN * dt, TURN * dt)
	e.Root.CFrame = CF.new(p) * CF.Angles(0, e.Yaw, 0)
end
local function actor(id, position, body)
	local attributes = { AsuraEncounter = if id == DRUST then "VenerableBaize" else nil, AsuraBody = body }
	local model = { SetAttribute = function(_, key, value) attributes[key] = value end, GetAttribute = function(_, key) return attributes[key] end,
		GetScale = function() return SCALE end, GetDescendants = function() return {} end }
	entities[id] = { Id = id, Yaw = 0, Fighter = { State = "Idle", ActiveHP = 1000, MaxHP = 1000 }, Model = model, Humanoid = { HipHeight = 3 },
		Root = { Position = position, CFrame = CF.new(position), AssemblyLinearVelocity = V3.zero, Size = V3.new(2, 2, 1) } } -- he looks along -Z
end
-- One cast on a player straight ahead; the others stand at the places asked for (studs ahead, studs to his right).
local function cast(move, body, places)
	table.clear(cues); table.clear(hurt); table.clear(entities)
	actor(DRUST, FEET, body)
	local allowed = {}
	for i, at in places do actor(i, FEET + V3.new(at[2], at[3] or 0, -at[1]), nil); allowed[i] = true end
	now += 20
	Attacks.start(DRUST, move, 1, allowed, now)
	for _ = 1, 200 do now += 0.02; turn(entities[DRUST], 0.02); Attacks.step(DRUST, now) end
	local warned, struck
	for _, c in cues do if c.Kind == "Telegraph" then warned = warned or c.Data elseif c.Kind == "BossStrike" then struck = c.Data end end
	return warned, struck
end

for _, name in { "FeralClaws", "RidgeMaw" } do
	local move
	for _, m in Catalog.Baize do if m.Id == name then move = m end end
	for _, body in { "BaizeP1Sculpt", "BaizeSculpt" } do
		local front = Bodies.front(Bodies.Shapes[body], SCALE)
		local stand = Bodies.bodyFight(Bodies.Shapes[body], "Unarmed", SCALE, 5) -- where he stops to fight
		local side = move.Front + 0.6
		local places = { { stand, 0 }, { -8, 0 }, { front, side }, { front, -side }, { front + move.Front + 0.6, 0 } }
		on = false
		local warned, struck = cast(move, body, places)
		check(name .. " off: today's circle hurts a player behind him", hurt[1] == 1 and hurt[2] == 1)
		check(name .. " off: warned and drawn at today's size", warned.radius == move.Radius and struck.radius == move.Radius and struck.ahead == nil)
		on = true
		warned, struck = cast(move, body, places)
		check(name .. " " .. body .. ": it hits the player he stops in front of, once", hurt[1] == 1, hurt[1])
		check(name .. " " .. body .. ": nobody behind him is hurt", hurt[2] == nil)
		check(name .. " " .. body .. ": a step out to either side is clear", hurt[3] == nil and hurt[4] == nil)
		check(name .. " " .. body .. ": so is a step back out of reach", hurt[5] == nil)
		local mark = V3.new(warned.x, 0, warned.z)
		check(name .. " " .. body .. ": warned where it lands, at the size it lands", warned.radius == move.Front
			and (mark - V3.new(FEET.X, 0, FEET.Z - front)).Magnitude < 1e-6, mark)
		check(name .. " " .. body .. ": and drawn there", struck.radius == move.Front and struck.ahead == front
			and (V3.new(struck.x, 0, struck.z) - mark).Magnitude < 1e-6)
		cast(move, body, { { stand, 0, 9 } })
		check(name .. " " .. body .. ": a jump over it is clear", hurt[1] == nil)
		-- A foe 40 degrees off his front: he turns to the ring he warned, so the blow lands in it and nowhere else.
		local far = front + 1
		local a = math.rad(40)
		warned, struck = cast(move, body, { { far * math.cos(a), far * math.sin(a) }, { far * math.cos(a), -far * math.sin(a) } })
		check(name .. " " .. body .. ": to his side, the blow lands in the ring he warned", hurt[1] == 1 and hurt[2] == nil
			and (V3.new(warned.x - struck.x, 0, warned.z - struck.z)).Magnitude < 1.5, (V3.new(warned.x - struck.x, 0, warned.z - struck.z)).Magnitude)
		-- Both at the edge of the court, where the aim a leap would use is pulled back behind him.
		Motion.clamp = function() return FEET + V3.new(0, 0, 3) end
		warned = cast(move, body, { { stand, 0 } })
		Motion.clamp = function(_, v) return v end
		check(name .. " " .. body .. ": at the court's edge it is still warned in front of him", hurt[1] == 1 and FEET.Z - warned.z > 0, warned.z - FEET.Z)
	end
end
for _, m in Catalog.Baize do if m.Id == "MeteorPounce" then check("his pounce is not touched", m.Front == nil) end end

-- Every boss's sweep, cut and grab: the warning marks the ground that is hit, wherever the foe it is aimed at stands: before him, behind
-- him or pressed against him. A move that leaps lands 3.3 studs from the foe, as Anselm's body does (BossMotion), and he turns at his own
-- 220 degrees a second, so a cut from a stand has to go on turning through its warning.
do
	local landing: any = nil
	TURN = math.rad(220)
	Motion.approach = function(_, _, aim) local way = aim - FEET; return FEET + way.Unit * (way.Magnitude - 3.3) end
	Motion.begin = function(_, _, to, _, impact, _, face) landing = { To = to, At = impact, Look = face or to - FEET } end
	Motion.standing = function(e) return if landing then landing.To else e.Root.Position end
	Motion.step = function(id, at)
		if landing and at >= landing.At then
			local e = entities[id]
			e.Yaw = math.atan2(-landing.Look.X, -landing.Look.Z)
			e.Root.Position = landing.To
			e.Root.CFrame = CF.new(landing.To) * CF.Angles(0, e.Yaw, 0)
		end
	end
	local kinds, seen = { PerilousSweep = true, PerilousCut = true, PerilousGrab = true }, 0
	on = false
	for list, moves in Catalog :: any do
		if type(moves) ~= "table" or list == "Wyrm" then continue end
		for _, move in moves do
			if type(move) ~= "table" or not kinds[move.Kind] or move.Front then continue end
			seen += 1
			-- He starts a move only at a foe inside its MaxRange (BossTactics), so the foe before him stands there: Abbot's Sweep reaches 10 studs.
			for where, target in { ["before him"] = if (move.MaxRange or 99) < 12.6 then { 8, 4 } else { 11, 6 }, ["behind him"] = if (move.MaxRange or 99) < 12.6 then { -8, -4 } else { -9, -5 }, ["pressed against him"] = { 1.6, 0.8 } } do
				landing = nil
				local places = { target }
				local way = V3.new(target[2], 0, -target[1])
				local stand = if move.Motion then way.Unit * (way.Magnitude - 3.3) else V3.zero
				for k = 0, 15 do
					for _, share in { 0.35, 0.93, 1.07 } do
						local at = stand + V3.new(math.sin(k * math.pi / 8 + 0.1), 0, math.cos(k * math.pi / 8 + 0.1)) * move.Radius * share
						table.insert(places, { -at.Z, at.X })
					end
				end
				local warned = cast(move, nil, places)
				local wrong = 0
				for i, at in places do
					local flat = FEET + V3.new(at[2], 0, -at[1]) - V3.new(warned.cx, FEET.Y, warned.cz)
					local inside = flat.Magnitude <= warned.radius and (flat.Magnitude < 2 or not warned.arc
						or flat.Unit:Dot(V3.new(math.sin(warned.yaw), 0, math.cos(warned.yaw))) >= math.cos(math.rad(warned.arc) / 2))
					if inside ~= (hurt[i] ~= nil) then wrong += 1 end
				end
				check(move.Id .. ", the foe " .. where .. ": the ground marked is the ground hit", wrong == 0, wrong)
				check(move.Id .. ", the foe " .. where .. ": standing still in it hurts", hurt[1] ~= nil)
			end
		end
	end
	check("all of them were tried", seen >= 8, seen)
	-- What he throws leaves him along its warned line, so he looks down that line when it goes, wherever he looked when he began.
	local volleys = 0
	for list, moves in Catalog :: any do
		if type(moves) ~= "table" or list == "Wyrm" then continue end
		for _, move in moves do
			if type(move) ~= "table" or move.Kind ~= "Barrage" or move.Motion then continue end
			volleys += 1
			for where, target in { ["before him"] = { 20, 4 }, ["beside him"] = { 3, 20 }, ["behind him"] = { -20, -4 } } do
				cast(move, nil, { target })
				local want = math.atan2(-target[2], target[1])
				local off = math.abs((entities[DRUST].Yaw - want + math.pi) % (2 * math.pi) - math.pi)
				check(move.Id .. ", the foe " .. where .. ": he faces whom he throws at", off < math.rad(5), math.deg(off))
			end
		end
	end
	check("both volleys were tried", volleys == 2, volleys)
	TURN = math.rad(World.Bosses.VenerableBaize.NeutralTurnRate)
	Motion.begin, Motion.step = function() end, function() end
end

-- While the fight makes good a stall it runs behind the clock on the players' screens (CharacterService.Now). A blow begun then is warned for its
-- full time on theirs.
do
	local plain, behind, tried = Characters.Now, 0.4, 0
	on = false
	for list, moves in Catalog :: any do
		if type(moves) ~= "table" or list == "Wyrm" then continue end
		for _, move in moves do
			if type(move) ~= "table" or not move.Kind or not move.Windup or move.Motion then continue end
			table.clear(cues); table.clear(entities)
			actor(DRUST, FEET, nil); actor(1, FEET + V3.new(0, 0, -6), nil)
			now += 20
			Characters.Now = function(seen) return now + (if seen then behind else 0) end
			Attacks.start(DRUST, move, 1, { [1] = true }, now)
			Characters.Now = plain
			Attacks.cancel(DRUST)
			for _, c in cues do
				if c.Kind ~= "Telegraph" then continue end
				tried += 1
				check(tostring(move.Id) .. ": its warning lasts its full time on the players' clock", c.Data.impact >= now + behind + move.Windup - 1e-6,
					c.Data.impact - now - behind - move.Windup)
				break
			end
		end
	end
	check("blows were tried on the late clock", tried >= 8, tried)
end

-- When he may start one: the real BossTactics on the same stand-ins, his first form, the foe where each case puts it.
local started = {}
local Tactics = Scene.load("src/server/Services/BossTactics.luau", { game = game, workspace = { GetAttribute = function(_, key) return if key == "AsuraTrueBlows" then on else nil end },
	script = { Parent = { CharacterService = Characters, BossMotion = Motion, BossAttackService = {
		start = function(_, move) table.insert(started, { Id = move.Id, At = now, Facing = entities[DRUST].Yaw }) end,
		step = function() local last = started[#started]; return last ~= nil and now - last.At < (if last.Id == "MeteorPounce" then 4.7 else 1.6) end,
		cancel = function() end, lastImpact = function() return nil end, feint = function() end } } } })
local function fight(ahead: number, side: number, seconds: number, follow: boolean?)
	table.clear(started); table.clear(entities); table.clear(cues)
	actor(DRUST, FEET, "BaizeP1Sculpt"); actor(1, FEET + V3.new(side, 0, -ahead), nil)
	entities[DRUST].Humanoid.HipHeight = 3
	Tactics.reset(DRUST)
	now += 100
	local from = now
	while now < from + seconds do
		now += 0.05
		turn(entities[DRUST], 0.05)
		if follow then -- she keeps behind him as he turns
			local look = entities[DRUST].Root.CFrame.LookVector
			entities[1].Root.Position = FEET - look * 8
		end
		Tactics.step(DRUST, World.Bosses.VenerableBaize, 1, 1, { [1] = true }, now)
	end
	return from
end
local function counted(id) local n = 0; for _, s in started do if s.Id == id then n += 1 end end; return n end
on = true
fight(25, 0, 40)
local least = math.huge
for i = 2, #started do least = math.min(least, started[i].At - started[i - 1].At) end
check("a foe who stays 25 studs off gets no claw or bite", counted("FeralClaws") == 0 and counted("RidgeMaw") == 0 and #started > 0)
check("and at least two seconds of walking between his pounces", least >= 4.7 + 2, least)
fight(8, 0, 40)
check("a foe in front of him gets all three", counted("FeralClaws") > 0 and counted("RidgeMaw") > 0 and counted("MeteorPounce") > 0)
fight(0, 8, 40)
local wide = 0
for _, s in started do if s.Id ~= "MeteorPounce" then wide = math.max(wide, math.abs(s.Facing + math.pi / 2)) end end
check("a foe at his side: he turns to them before he claws or bites", counted("FeralClaws") > 0 and wide <= math.rad(46), math.deg(wide))
fight(8, 0, 60, true)
check("a foe who stays behind him gets no claw he could not turn to, and does not stop his attacks", counted("FeralClaws") == 0 and counted("MeteorPounce") > 1, #started)
on = false
fight(25, 0, 40)
check("off: his order is today's, whatever the distance", counted("FeralClaws") > 0 and counted("RidgeMaw") > 0)

print(string.format("drust true blows: %d passed, %d failed", passed, failed))
if failed > 0 then error("drust true blows regression failed") end

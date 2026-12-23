--!nonstrict
-- Drust's lead-in brake (orchestrator, 20 Dec 2026): moving at a move's cue, a StopRamp body brakes through the windup's first
-- StopRamp seconds (his stop step) and the move is cast from where the brake ends. Pins the ruling's four conditions:
-- 1. the end point is taken once at the cast and the warning, the strike and the hazard all stand on it;
-- 2. impact, windup, radius and damage are today's for every move, and a body without a StopRamp is untouched;
-- 3. the brake never ends on or past his target, nor outside his arena; a clamp only shortens it;
-- 4. MeteorPounce: the brake is done before the leap rises, and the leap leaves from its end.
-- The real BossMotion and BossAttackService on stand-ins (CharacterService stubbed); no Studio, no clip.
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
local function find(id) for _, m in Catalog.Baize do if m.Id == id then return m end end return nil end
local baize = World.Bosses.VenerableBaize
local RAMP = baize.StopRamp
check("Drust carries a StopRamp of 0.35 s", RAMP == 0.35, RAMP)

-- Part A: the real BossMotion. brakeEnd clamps the raw end CharacterService gives; brakeFirst leads a flight with the brake.
do
	local entity, raw
	local built = false
	local Workspace = { Raycast = function() return if built then {} else nil end }
	local services = { Players = { GetPlayers = function() return {} end }, Workspace = Workspace,
		ReplicatedStorage = { AsurasPath = { Shared = { WorldDefinitions = World, BossBodies = Bodies },
			Simulation = { WeaponSchema = require("../src/simulation/WeaponSchema") } } } }
	local Motion = Scene.load("src/server/Services/BossMotion.luau", {
		game = { GetService = function(_, name) return services[name] end },
		script = { Parent = { CharacterService = { GetEntity = function() return entity end, StopMoving = function() end,
			BrakeEnd = function() return raw end } } },
		Workspace = Workspace,
	})
	local c, s = baize.Arena.Center, baize.Arena.Size
	local Y = baize.Spawn.Y
	local function stand(x, z)
		local root = { Position = V3.new(x, Y, z), Anchored = false, Size = V3.new(2, 2, 1), AssemblyLinearVelocity = V3.zero }
		function root:SetNetworkOwner() end
		local model = { GetAttribute = function(_, key) return if key == "AsuraEncounter" then "VenerableBaize" else nil end,
			GetScale = function() return baize.Scale end }
		function model:PivotTo(cf) root.Position = cf.Position end
		entity = { Id = 9, Root = root, Model = model, Fighter = { State = "Idle", Weapon = "Unarmed" }, Humanoid = { HipHeight = 3 } }
		return entity
	end
	local flat = function(v) return V3.new(v.X, 0, v.Z).Magnitude end

	stand(c.X, c.Z)
	raw = nil
	check("brakeEnd: no raw end (standing, or no StopRamp) is no brake", Motion.brakeEnd(9, V3.new(c.X + 60, Y, c.Z)) == nil)
	raw = V3.new(c.X + 1.9, Y, c.Z)
	local far = Motion.brakeEnd(9, V3.new(c.X + 60, Y, c.Z))
	check("brakeEnd: a far target leaves the brake whole (1.9 studs at his run)", far and math.abs(far.X - (c.X + 1.9)) < 1e-6 and math.abs(far.Z - c.Z) < 1e-6, far)
	-- a target just ahead: he stops his body's length short of it, never on or past it
	local near = V3.new(c.X + 6, Y, c.Z)
	local short = Motion.brakeEnd(9, near)
	check("brakeEnd: a near target shortens the brake, never lengthens it", short and short.X >= c.X - 1e-9 and short.X <= c.X + 1.9 + 1e-9, short)
	check("brakeEnd: he never ends past his target along his travel", short and short.X < near.X, short)
	local onTop = Motion.brakeEnd(9, V3.new(c.X + 0.5, Y, c.Z))
	check("brakeEnd: a target under his nose: no brake travel at all (the rest of his speed is dropped)", onTop and flat(onTop - V3.new(c.X, Y, c.Z)) < 1e-6, onTop)
	local behind = Motion.brakeEnd(9, V3.new(c.X - 20, Y, c.Z))
	check("brakeEnd: a target behind him does not shorten it", behind and math.abs(behind.X - (c.X + 1.9)) < 1e-6)
	-- the arena edge: running out at its east wall, the end stays inside the bounds his movement respects (Motion.clamp)
	local edge = c.X + s.X / 2 - 12
	stand(edge - 0.5, c.Z)
	raw = V3.new(edge + 1.4, Y, c.Z)
	local walled = Motion.brakeEnd(9, V3.new(edge + 40, Y, c.Z))
	check("brakeEnd: at the arena's edge the end is held inside it", walled and walled.X <= edge + 1e-9, walled)

	-- MeteorPounce, with and without a built column: the brake runs on the ground from his feet to its end, the leap rises
	-- only after it, from its end, and lands on the same mark at the same impact as an unbraked pounce.
	local pounce = find("MeteorPounce")
	for _, column in { false, true } do
		built = column
		local label = if column then " (column)" else " (no column: straight leap)"
		local aim = V3.new(c.X + 40, Y, c.Z + 10)
		stand(c.X, c.Z)
		local impact = Motion.plungeImpact(9, aim, 0, pounce.Windup)
		Motion.begin(9, "Pillar", aim, 0, impact)
		for t = 0, impact, 0.01 do Motion.step(9, t) end
		Motion.step(9, impact)
		local today = entity.Root.Position
		stand(c.X, c.Z)
		local to = V3.new(c.X + 1.9, Y, c.Z)
		check("the pounce's impact does not move for the brake" .. label, Motion.plungeImpact(9, aim, 0, pounce.Windup) == impact)
		Motion.begin(9, "Pillar", aim, 0, impact)
		Motion.brakeFirst(9, to, RAMP)
		local back, rose, last = 0, nil, c.X
		for t = 0, RAMP - 0.01, 0.01 do
			Motion.step(9, t)
			local p = entity.Root.Position
			back = math.max(back, last - p.X); last = p.X
			if math.abs(p.Y - Y) > 1e-6 then rose = rose or t end
		end
		check("the brake stays on the ground until it is done" .. label, rose == nil, rose)
		check("the brake never goes backwards" .. label, back < 1e-9, back)
		Motion.step(9, RAMP)
		check("the brake ends on its end point" .. label, flat(entity.Root.Position - to) < 1e-6, entity.Root.Position)
		Motion.step(9, RAMP + 0.02)
		check("the leap leaves from the brake's end, not from where he stood at the cast" .. label,
			flat(entity.Root.Position - to) < 1 and flat(entity.Root.Position - V3.new(c.X, Y, c.Z)) > 1.2, entity.Root.Position)
		for t = RAMP + 0.02, impact, 0.01 do Motion.step(9, t) end
		Motion.step(9, impact)
		check("it lands where an unbraked pounce lands, at the same impact" .. label, flat(entity.Root.Position - today) < 1e-3,
			flat(entity.Root.Position - today))
	end
	built = false
end

-- Part B: the real BossAttackService. A Drust with a StopRamp, moving, against one with none (or standing): every listed move.
do
	local now = 100
	local cues, entities, calls = {}, {}, {}
	local brakeAt
	local Characters = {
		Now = function() return now end,
		GetEntity = function(id) return entities[id] end,
		Entities = function() return entities end,
		Cue = function(kind, id, data) table.insert(cues, { Kind = kind, Source = id, Data = data, Time = now }) end,
		BrakeTo = function(_, point) table.insert(calls, { "BrakeTo", now, point }) end,
		StopMoving = function() table.insert(calls, { "StopMoving", now }) end,
	}
	for _, name in { "SetGuard", "Face", "ApplyBossAttack", "Teleport" } do Characters[name] = function() end end
	local ends = 0
	local Motion = { cancel = function() end, clamp = function(_, v) return v end, begin = function() end, approach = function(_, _, v) return v end,
		step = function() end, partner = function() return nil end, plungeImpact = function(_, _, _, impact) return impact end,
		brakeEnd = function() ends += 1; return brakeAt end,
		brakeFirst = function(_, to, untilTime) table.insert(calls, { "brakeFirst", now, to, untilTime }) end }
	local game = { GetService = function()
		return { AsurasPath = { Shared = { BossTypes = {}, BossEncounterRules = Rules, WorldDefinitions = { Bosses = {}, FogGates = {} } },
			Simulation = { CombatRules = {} } } }
	end }
	local Hazards = Scene.load("src/server/Services/BossHazards.luau", { game = game, script = { Parent = { CharacterService = Characters } } })
	local Attacks = Scene.load("src/server/Services/BossAttackService.luau", { game = game, script = { Parent = { CharacterService = Characters,
		BossMotion = Motion, BossHazards = Hazards, EncounterHandoff = { defer = function(_, impact) return impact end } } },
		workspace = { Raycast = function() return nil end }, RaycastParams = { new = function() return {} end },
		Enum = { RaycastFilterType = { Exclude = "Exclude" } } })
	local function actor(id: number, kind: string, position, stopRamp: number?)
		local attributes = {}
		local model = {}
		function model:SetAttribute(key, value) attributes[key] = value end
		function model:GetAttribute(key) return attributes[key] end
		function model:GetDescendants() return {} end
		entities[id] = { Id = id, Kind = kind, Fighter = { State = "Idle" }, Model = model, Humanoid = { HipHeight = 6 }, StopRamp = stopRamp,
			Root = { Position = position, CFrame = CF.new(position), AssemblyLinearVelocity = V3.zero } }
	end
	local DRUST, PLAYER = -20, 1
	local FROM, END = V3.new(0, 3, 0), V3.new(1.9, 3, 0)
	local function cast(move, stopRamp: number?, moving: boolean)
		actor(DRUST, "Boss", FROM, stopRamp)
		actor(PLAYER, "Player", V3.new(30, 3, 4))
		brakeAt = if moving then END else nil
		ends, calls = 0, {}
		now += 20
		local from = #cues + 1
		local t0 = now
		Attacks.start(DRUST, move, PLAYER, { [PLAYER] = true }, now)
		for _ = 1, 400 do
			now += 0.01
			Attacks.step(DRUST, now)
		end
		local telegraph
		local origins = {}
		for i = from, #cues do
			local d = cues[i].Data
			if cues[i].Kind == "Telegraph" then telegraph = telegraph or d end
			if type(d) == "table" and d.ox then table.insert(origins, V3.new(d.ox, 0, d.oz)) end
		end
		return { Telegraph = telegraph, Origins = origins, Calls = calls, Ends = ends, T0 = t0 }
	end
	local function firstStop(r)
		for _, c in r.Calls do if c[1] == "StopMoving" then return c[2] - r.T0 end end
		return nil
	end
	for _, id in { "FeralClaws", "RidgeMaw", "MeteorPounce" } do
		local move = find(id)
		local today = cast(move, nil, true)
		local standing = cast(move, RAMP, false)
		local braked = cast(move, RAMP, true)
		local a, b = today.Telegraph, braked.Telegraph
		check(id .. ": no StopRamp never asks for a brake (today's path)", today.Ends == 0 and firstStop(today) ~= nil and firstStop(today) <= 1e-9)
		check(id .. ": standing with a StopRamp casts from his feet as today", standing.Telegraph and standing.Telegraph.ox == FROM.X and standing.Telegraph.oz == FROM.Z)
		check(id .. ": the end point is asked for once, at the cast", braked.Ends == 1, braked.Ends)
		check(id .. ": the warning is drawn from the brake's end", b and math.abs(b.ox - END.X) < 1e-9 and math.abs(b.oz - END.Z) < 1e-9, b and b.ox)
		local same = #braked.Origins > 0
		for _, o in braked.Origins do if (o - V3.new(END.X, 0, END.Z)).Magnitude > 1e-9 then same = false end end
		check(id .. ": every cue that names an origin names the brake's end (warned and struck in one place)", same, #braked.Origins)
		check(id .. ": impact, radius, kind and class are today's", a and b and a.impact - today.T0 == b.impact - braked.T0
			and a.radius == b.radius and a.kind == b.kind and a.class == b.class and a.move == b.move, b and (b.impact - braked.T0))
		check(id .. ": the catalog's windup and damage are untouched", move.Windup == ({ FeralClaws = 0.9, RidgeMaw = 1.15, MeteorPounce = 2.1 })[id]
			and move.Damage == ({ FeralClaws = 23, RidgeMaw = 38, MeteorPounce = 32 })[id])
		local brakeCall = braked.Calls[1]
		check(id .. ": the cast brakes to the end instead of stopping dead", brakeCall and brakeCall[1] == "BrakeTo" and brakeCall[3] == END)
		local stop = firstStop(braked)
		check(id .. ": nothing stops him until the brake's StopRamp has run", stop and stop >= RAMP - 1e-9 and stop < RAMP + 0.02, stop)
		local lead
		for _, c in braked.Calls do if c[1] == "brakeFirst" then lead = c end end
		if move.Motion then
			check(id .. ": the leap is told to leave from the brake's end when the brake is done", lead and lead[3] == END and math.abs(lead[4] - braked.T0 - RAMP) < 1e-9)
		else
			check(id .. ": no motion, no flight to lead", lead == nil)
		end
	end
end

print(string.format("boss windup brake: %d passed, %d failed (BossMotion and BossAttackService on stand-ins; no Studio)", passed, failed))
if failed > 0 then error("boss windup brake regression failed") end

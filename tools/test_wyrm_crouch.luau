--!nonstrict
-- Skarn's take-off crouch (orchestrator, 11 Dec 2026). His ground-to-air moves (Orbit, StormVanish, HeavenlyBreathRun) hold him
-- on the ground for the catalog's Crouch seconds, so the Takeoff clip gathers, drives the downstroke and only then lifts. The
-- telegraph and hit times must not move: only the motion inside the window is compressed. No other boss carries a crouch.
-- Runs the real BossAttackService (stubbed collaborators, as test_wyrm_kit) and the real BossMotion (as test_boss_depart).
-- Run from the project root: lune run tools/test_wyrm_crouch.luau
local Roblox = require("@lune/roblox") :: any -- a direct @lune import puts this suite in lune_compat --all (verify_all)
local Scene = require("./rig_scene")
local Rules = require("../src/shared/BossEncounterRules")
local Catalog = require("../src/shared/BossAttackCatalog")
local V3, CF = Scene.V3, Scene.CF

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then " " .. tostring(detail) else "")) end
end
local function near(a: number?, b: number?, tolerance: number?): boolean
	return a ~= nil and b ~= nil and math.abs(a - b) <= (tolerance or 1e-6)
end

-- 1. The data: 0.35 s on Skarn's three ground-to-air moves, and on nothing else in any boss's catalog.
local moves = {}
for _, a in Catalog.Wyrm do moves[a.Id] = a end
check("Orbit, StormVanish and HeavenlyBreathRun crouch 0.35 s", moves.Orbit.Crouch == 0.35 and moves.StormVanish.Crouch == 0.35
	and moves.HeavenlyBreathRun.Crouch == 0.35)
local others = 0
for boss, list in Catalog do
	if type(list) == "table" then
		for _, a in list do if type(a) == "table" and a.Crouch ~= nil and boss ~= "Wyrm" and boss ~= "WyrmStorm" then others += 1 end end
	end
end
check("no other boss's move carries a crouch", others == 0, others)
check("his ground moves keep none", moves.AzureTail.Crouch == nil and moves.WingSweep.Crouch == nil and moves.DescendingThunder.Crouch == nil)

-- 2. The attack service: with and without the crouch, the same telegraphs and impacts; only the motion's depart moves.
local now = 100
local cues, entities, begins, orbits = {}, {}, {}, {}
local Characters = {
	Now = function() return now end,
	GetEntity = function(id) return entities[id] end,
	Cue = function(kind, id, data) table.insert(cues, { Kind = kind, Data = data, Time = now }) end,
	ApplyBossAttack = function() return "Hit" end, ApplyArea = function() return "Hit" end, Teleport = function() end,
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
end
local World = { Bosses = { AzureWyrm = { Spawn = V3.new(0, 3, 0), Arena = { Center = V3.new(0, 3, 0), Size = V3.new(440, 100, 440) } } }, FogGates = {} }
local game = { GetService = function(_, name)
	if name == "Debris" then return { AddItem = function() end } end
	return { AsurasPath = { Shared = { BossTypes = {}, BossEncounterRules = Rules, WorldDefinitions = World, BossAttackCatalog = Catalog } } }
end }
local FakeInstance = { new = function(class) return { ClassName = class, Destroy = function() end } end }
local turns = {}
local Motion = {
	cancel = function() end, clamp = function(_, v) return v end, step = function() end, carry = function() end, turn = function(id) table.insert(turns, id) end,
	approach = function(_, _, aim) return aim end,
	begin = function(id, kind, to, t, impact, height, face, depart) table.insert(begins, { Start = t, Impact = impact, Depart = depart, Height = height }) end,
	orbit = function(id, center, radius, laps, speed, t, hold) table.insert(orbits, { Hold = hold }); return t + 6 end,
}
local Attacks = Scene.load("src/server/Services/BossAttackService.luau", { game = game, Instance = FakeInstance, script = { Parent = {
	CharacterService = Characters, BossMotion = Motion, BossHazards = {}, EncounterHandoff = { defer = function(_, impact) return impact end } } } })

local WYRM, P1 = -40, 1
-- Starts the move at a fresh `now`, runs it 1.5 s, and returns its first motion, its first orbit, its timeline (cue kind,
-- stage, sent and impact times relative to the start), its last impact relative to the start, and the start.
local function play(a)
	Attacks.cancel(WYRM)
	now += 20
	table.clear(entities); table.clear(cues); table.clear(begins); table.clear(orbits)
	actor(WYRM, "Boss", V3.new(0, 14, 0), "AzureWyrm")
	actor(P1, "Player", V3.new(60, 3, 0))
	local start = now
	Attacks.start(WYRM, a, P1, { [P1] = true }, now)
	local last = Attacks.lastImpact(WYRM)
	while now < start + 1.5 do now += 0.02; Attacks.step(WYRM, now) end
	local line = {}
	for _, c in cues do
		local at = c.Data and (c.Data.impact or c.Data.finish or c.Data.start)
		table.insert(line, string.format("%s/%s/%.3f/%.3f", c.Kind, tostring(c.Data and c.Data.stage), c.Time - start, (at or start) - start))
	end
	return begins[1], orbits[1], table.concat(line, " "), last and last - start, start
end
for _, id in { "Orbit", "StormVanish", "HeavenlyBreathRun" } do
	-- the service looks the move up in the catalog by id, so the baseline switches the row's crouch off in place
	local crouch = moves[id].Crouch
	moves[id].Crouch = nil
	local b0, o0, line0, last0, start0 = play(moves[id])
	moves[id].Crouch = crouch
	local b1, o1, line1, last1, start1 = play(moves[id])
	check(id .. ": the telegraph and every cue keep their times", line0 == line1 and #line1 > 0, line1)
	check(id .. ": the hit keeps its time", near(last0, last1), tostring(last0) .. " " .. tostring(last1))
	if id == "Orbit" then
		check("Orbit: the lap launches after a 0.35 s hold", o1 and o1.Hold == 0.35 and o0 and o0.Hold == nil, tostring(o1 and o1.Hold) .. " " .. tostring(o0 and o0.Hold))
	else
		check(id .. ": the rise departs 0.35 s in and still ends on its time", b1 and near(b1.Depart, start1 + 0.35) and b0
			and near(b0.Depart, start0) and near(b1.Impact - start1, b0.Impact - start0))
	end
end

-- 3. The real BossMotion: a held orbit stays on the ground for the hold, reaches its entry when the unheld one does, and keeps
-- its impact; a held rise stays put until its depart and still arrives on time.
local entity
local function stand(position)
	local root = { Position = position, CFrame = Roblox.CFrame.new(position), Anchored = false, Size = V3.new(2, 2, 1), AssemblyLinearVelocity = V3.zero }
	function root:SetNetworkOwner() end
	local model = { GetAttribute = function() return nil end }
	function model:PivotTo(cf) root.Position = cf.Position; root.CFrame = cf end
	entity = { Id = 7, Root = root, Model = model, Fighter = { State = "Idle" }, Humanoid = { HipHeight = 3 } }
	return entity
end
local function stub() return setmetatable({}, { __index = function() return {} end }) end
local Workspace = { Name = "Workspace" }
local services = { Players = { GetPlayers = function() return {} end }, Workspace = Workspace,
	ReplicatedStorage = { AsurasPath = { Shared = { WorldDefinitions = { Bosses = {} }, BossBodies = stub() }, Simulation = { WeaponSchema = stub() } } } }
local Real = Scene.load("src/server/Services/BossMotion.luau", {
	game = { GetService = function(_, name) return services[name] end },
	script = { Parent = { CharacterService = { GetEntity = function() return entity end, StopMoving = function() end } } },
	Workspace = Workspace,
})
local GROUND, CENTER, ENTRY = V3.new(150, 14, 0), V3.new(0, 53, 0), V3.new(200, 53, 0)
stand(GROUND)
local free = Real.orbit(7, CENTER, 200, 1, 60, 10)
Real.cancel(7)
stand(GROUND)
local held = Real.orbit(7, CENTER, 200, 1, 60, 10, 0.35)
check("a held orbit keeps its impact", near(free, held), tostring(free) .. " " .. tostring(held))
local moved = 0
for t = 10, 10.34, 0.02 do Real.step(7, t); moved = math.max(moved, (entity.Root.Position - GROUND).Magnitude) end
check("a held orbit stays on the ground through the crouch", moved < 1e-4, moved)
Real.step(7, 10 + math.max(0.8, (ENTRY - GROUND).Magnitude / 60))
check("a held orbit reaches the lap's entry when the unheld one does", (entity.Root.Position - ENTRY).Magnitude < 1e-3, entity.Root.Position)
Real.cancel(7)
stand(GROUND)
Real.begin(7, "Aerial", V3.new(150, 55, 0), 10, 11.2, 0, nil, 10.35)
moved = 0
for t = 10, 10.34, 0.02 do Real.step(7, t); moved = math.max(moved, (entity.Root.Position - GROUND).Magnitude) end
Real.step(7, 11.2)
check("a held rise stays put through the crouch and arrives on time", moved < 1e-4 and (entity.Root.Position - V3.new(150, 55, 0)).Magnitude < 1e-3)

-- 4. He comes round over the windup (23 Dec 2026): a target dead behind him never turns him more than 6 degrees in a tick, he
-- faces it well before the strike, and his feet stay on the floor; the sweep's hop had hung his planted paws in the air.
Real.cancel(7)
stand(GROUND)
Real.begin(7, "Aerial", GROUND, 10, 11.15, 0, V3.new(0.01, 0, 1))
Real.turn(7)
local worst, last = 0, entity.Root.CFrame.LookVector
for t = 10, 11.14, 1 / 60 do
	Real.step(7, t)
	local look = entity.Root.CFrame.LookVector
	worst, last = math.max(worst, math.deg(math.acos(math.clamp(look:Dot(last), -1, 1)))), look
	if t >= 10.95 then check("he faces his target by 0.95 s", look.Z > 0.999, look) break end
end
check("no tick turns him more than 6 degrees", worst < 6 and worst > 3, worst)
check("and he stays on the floor", near(entity.Root.Position.Y, GROUND.Y))
-- The storm's flights (24 Dec 2026): the lap swells over its height, his body points along the way, never jerks, and lies level as he lands.
do
	local function nose(): number return math.deg(math.asin(math.clamp(entity.Root.CFrame.LookVector.Y, -1, 1))) end
	stand(GROUND)
	local impact = Real.orbit(7, CENTER, 200, 0.25, 60, 200, 0.35, 35)
	Real.lean(7, math.rad(35))
	local top, up, down, jerk, was, t = 0, 0, 0, 0, 0, 200
	local function fly(to: number)
		while t < to - 1e-6 do
			t += 1 / 60
			Real.step(7, t)
			top = math.max(top, entity.Root.Position.Y)
			up, down, jerk, was = math.max(up, nose()), math.min(down, nose()), math.max(jerk, math.abs(nose() - was)), nose()
		end
	end
	fly(impact - 0.5)
	check("the lap climbs 35 studs over its height by its middle", near(top, 53 + 35, 0.5), top)
	check("nose up in the climb, down in the sinking half, never past 35 degrees", up > 20 and up <= 35.01 and down < -4 and down >= -35.01, string.format("%.1f %.1f", up, down))
	fly(impact - 1 / 60)
	local before = nose()
	Real.begin(7, "Aerial", V3.new(0, 14, 60), t, t + 1.3, 0)
	Real.carry(7, V3.new(0, 0, 60))
	Real.lean(7, math.rad(35))
	local start = t
	fly(t + 1 / 60)
	check("the dive goes on from the lap's attitude", math.abs(nose() - before) < 2.6, nose() - before)
	fly(start + 0.8)
	check("he dives nose down", down < -15, down)
	fly(start + 1.31)
	check("and lies level when he lands", math.abs(nose()) < 1, nose())
	check("his nose never jerks: 140 degrees a second at most", jerk <= 140 / 60 + 0.05, jerk)
	stand(GROUND)
	Real.orbit(7, CENTER, 200, 0.25, 60, 300, 0.35, 35)
	Real.lean(7, math.rad(35))
	t, was = 300, 0
	fly(301.5)
	check("broken off in the climb he lies level at once", math.abs(nose()) > 5 and (function() Real.cancel(7); return math.abs(nose()) < 0.01 end)())
	stand(GROUND)
	Real.orbit(7, CENTER, 200, 0.25, 60, 400, 0.35)
	t, was, top, up, down = 400, 0, 0, 0, 0
	fly(405)
	check("without the storm every flight stays level and at one height, as ever", up < 0.01 and down > -0.01 and top <= 53.001, string.format("%.2f %.2f %.1f", up, down, top))
	Real.cancel(7)
end
for _, id in { "AzureTail", "WingSweep" } do
	table.clear(turns)
	play(moves[id])
	check(id .. ": the service asks for one turn", #turns == 1 and turns[1] == WYRM, #turns)
	check(id .. ": turns in place through the windup, no hop", #begins == 1 and begins[1].Height == 0 and near(begins[1].Impact, begins[1].Start + moves[id].Windup), #begins)
end

print(string.format("wyrm crouch: %d passed, %d failed", passed, failed))
if failed > 0 then error("wyrm crouch failed") end

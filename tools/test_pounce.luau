--!nonstrict
-- The pounce of a hunting beast (Drust, 24 Dec 2026): his mark goes with his prey until 0.8 s before he lands, then lies still; it is a circle; a deflect
-- leaves him open for longer; and nobody behind a column is hurt. The real BossAttackService, BossMotion and BossHazards on stand-in fighters. No
-- Studio, no clip, and no boss is given the move here: whether it can be read and feels like a tiger only play can tell.
local Scene = require("./rig_scene")
local Bodies = require("../src/shared/BossBodies")
local World = require("../src/shared/WorldDefinitions")
local Rules = require("../src/shared/BossEncounterRules")
local Catalog = require("../src/shared/BossAttackCatalog")
local Weapons = require("../src/simulation/WeaponSchema")
local V3, CF = Scene.V3, Scene.CF

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then " " .. tostring(detail) else "")) end
end

local now, cues, hurt, entities, listeners, answer = 100, {}, {}, {}, {}, "Hit"
local Characters = { Now = function() return now end, GetEntity = function(id) return entities[id] end, Entities = function() return entities end,
	Subscribe = function(f) table.insert(listeners, f) end,
	Cue = function(kind, id, data) table.insert(cues, { Kind = kind, Source = id, Data = data, At = now }) end, ApplyArea = function() return "Hit" end }
Characters.ApplyBossAttack = function(boss, target, damage)
	table.insert(hurt, { Id = target, At = now, Damage = damage })
	if answer == "Deflect" then for _, f in listeners do f({ Kind = "DeflectSpark", Source = target, Target = boss }) end end
	return answer
end
for _, name in { "SetGuard", "Teleport", "StopMoving", "BrakeTo", "Face" } do Characters[name] = function() end end
Characters.BrakeEnd = function() return nil end
-- A column: a round block on the floor plan that both a body's sweep and a straight line meet.
local column: any = nil
local function meet(from, way, wide)
	if not column then return nil end
	local length = V3.new(way.X, 0, way.Z).Magnitude
	if length < 1e-6 then return nil end
	local u = V3.new(way.X, 0, way.Z) / length
	local to = V3.new(column.X - from.X, 0, column.Z - from.Z)
	local along = to:Dot(u)
	local off = (to - u * along).Magnitude
	local r = column.R + wide
	if off >= r or along < 0 then return nil end
	local d = along - math.sqrt(r * r - off * off)
	return if d >= 0 and d <= length then d else nil
end
local Workspace = { Name = "Workspace", GetAttribute = function() return nil end }
function Workspace:Raycast(from, way)
	if math.abs(way.Y) > 20 then return nil end -- the search for the ground under his landing
	local d = meet(from, way, 0)
	return if d then { Distance = d, Position = from } else nil
end
function Workspace:Blockcast(start, size, way) local d = meet(start.Position, way, size.X / 2); return if d then { Distance = d } else nil end
local services = { Players = { GetPlayers = function() return {} end }, Workspace = Workspace, ReplicatedStorage = { AsurasPath = {
	Shared = { BossTypes = {}, BossBodies = Bodies, BossEncounterRules = Rules, WorldDefinitions = World, BossAttackCatalog = Catalog, EclipseRules = {} },
	Simulation = { CombatRules = {}, WeaponSchema = Weapons } } } }
local game = { GetService = function(_, name) return services[name] end }
local env = { game = game, script = { Parent = { CharacterService = Characters } }, workspace = Workspace, Workspace = Workspace }
local Motion = Scene.load("src/server/Services/BossMotion.luau", env)
local Hazards = Scene.load("src/server/Services/BossHazards.luau", env)
local Attacks = Scene.load("src/server/Services/BossAttackService.luau", { game = game, workspace = Workspace, script = { Parent = { CharacterService = Characters,
	BossMotion = Motion, BossHazards = Hazards, EncounterHandoff = { defer = function(_, impact) return impact end } } } })

local function actor(id, encounter, position)
	local attributes = { AsuraEncounter = encounter }
	local e
	local model = { Parent = true, SetAttribute = function(_, k, v) attributes[k] = v end, GetAttribute = function(_, k) return attributes[k] end,
		GetScale = function() return 1 end, GetDescendants = function() return {} end, IsA = function(_, c) return c == "Model" end }
	function model:PivotTo(cf) e.Root.Position, e.Root.CFrame = cf.Position, cf end
	local root = { Position = position, CFrame = CF.new(position), AssemblyLinearVelocity = V3.zero, Size = V3.new(2, 2, 1), Anchored = false }
	function root:SetNetworkOwner() end
	e = { Id = id, Kind = if encounter then "Enemy" else "Player", Fighter = { State = "Idle", ActiveHP = 1000, MaxHP = 1000, Weapon = "Unarmed", ReachBonus = 0 },
		Model = model, Humanoid = { HipHeight = 3 }, Root = root }
	entities[id] = e
	return e
end
local POUNCE -- as his hunt lists it: 1.45 s of warning, half a second in the air
for _, move in (Catalog :: any).BaizeHunt do if move.Id == "Pounce" then POUNCE = move end end
local BOSS, SPEED = -7, 33.6
local boss = World.Bosses.VenerableBaize
local spot = V3.new(boss.Arena.Center.X, boss.Spawn.Y, boss.Arena.Center.Z)
-- One pounce at player 1, `gap` studs ahead (-Z). `way(t)` gives players' velocities by id. Returns what happened, by the clock from its start.
local function pounce(gap, ways, others, change)
	table.clear(cues); table.clear(hurt); table.clear(entities)
	local e = actor(BOSS, "VenerableBaize", spot)
	local allowed = { [1] = true }
	actor(1, nil, spot + V3.new(0, 0, -gap))
	for i, at in others or {} do actor(i + 1, nil, spot + V3.new(at[1], 0, -at[2])); allowed[i + 1] = true end
	now += 50
	local from = now
	local move = table.clone(POUNCE)
	for k, v in change or {} do move[k] = v end
	if change and change.Faced then e.Root.CFrame *= CF.Angles(0, math.rad(change.Faced), 0) end
	Attacks.start(BOSS, move, 1, allowed, now)
	local r = { Off = 0, Most = 0, High = 0, Stir = 0 }
	for _ = 1, 400 do
		now += 1 / 60
		local t = now - from
		for id, way in ways or {} do entities[id].Root.Position += way(t) / 60 end
		local before, facing = e.Root.Position, e.Root.CFrame.LookVector
		if r.Blow and answer == "Flinch" then e.Fighter.State = "Hitstun" end
		local alive = Attacks.step(BOSS, now)
		if t < 1.4 then r.Off = math.max(r.Off, (e.Root.Position - spot).Magnitude) end
		r.Most = math.max(r.Most, math.deg(math.acos(math.clamp(facing:Dot(e.Root.CFrame.LookVector), -1, 1))) * 60)
		if t > 0.37 and t < 1.13 then r.Stir += math.deg(math.acos(math.clamp(facing:Dot(e.Root.CFrame.LookVector), -1, 1))) end
		r.High = math.max(r.High, e.Root.Position.Y - spot.Y)
		if t > 1.5 and t < 1.9 then r.Speed = math.max(r.Speed or 0, (e.Root.Position - before).Magnitude * 60) end
		for _, c in cues do if c.Kind == "BossStrike" and not r.Blow then r.Blow, r.Land, r.Strike = t, e.Root.Position, c.Data end end
		if not alive then r.Free = t; break end
	end
	for _, c in cues do
		if c.Kind == "Telegraph" then r.Mark = r.Mark or c.Data end
		if c.Kind == "ShockwaveLock" then r.Lock, r.LockAt = c.Data, c.At - from end
	end
	r.Prey, r.Body, r.From = entities[1].Root.Position, e, from
	return r
end
local function hits(id) local n = 0; for _, h in hurt do if h.Id == id then n += 1 end end return n end
local function flat(a, b) return V3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude end
local function run(x, z, from, till) return function(t) return if t >= (from or 0) and t <= (till or 99) then V3.new(x, 0, z).Unit * SPEED else V3.zero end end

-- 1. Who stands still is struck, on time, and he stands dead still until he springs.
do
	local r = pounce(26)
	check("he strikes once, 1.95 s after the warning begins", hits(1) == 1 and math.abs(r.Blow - 1.95) < 0.03, r.Blow)
	check("it deals what the card says", hurt[1] and hurt[1].Damage == 32)
	check("not a hair of him moves until he springs", r.Off < 0.05, r.Off)
	local askew = pounce(26, nil, nil, { Faced = 25 })
	check("he comes round while he slows down, and in his stillness nothing turns", askew.Stir < 1 and askew.Most > 60, askew.Stir)
	r = pounce(26)
	check("he springs 7 studs high", math.abs(r.High - 7) < 0.6, r.High)
	check("he lands beside his prey, not in it", flat(r.Land, r.Prey) > 3 and flat(r.Land, r.Prey) < 16, flat(r.Land, r.Prey))
	check("the warning names the mark, whom it follows, and until when", r.Mark and r.Mark.target == 1 and math.abs(r.Mark.lock - r.From - 1.15) < 0.02 and r.Mark.radius == 6 and r.Mark.counter == "Catch")
	check("a miss leaves him open 0.7 s", r.Free and math.abs(r.Free - r.Blow - 0.7) < 0.04, r.Free and r.Free - r.Blow)
	check("no lane is drawn under a round blow", r.Strike and r.Strike.width == nil and r.Strike.radius == 6)
	check("the mark is where he strikes", r.Lock and flat(V3.new(r.Lock.x, 0, r.Lock.z), V3.new(r.Strike.x, 0, r.Strike.z)) < 0.1)
end
-- 2. Running early does not shake him off; running when the mark stops does.
do
	local r = pounce(26, { [1] = run(1, 0, 0, 1.15) })
	check("whoever runs only until the mark stops is struck where they stand", hits(1) == 1, flat(r.Land, r.Prey))
	check("the mark stopped 0.8 s before the blow, under them", r.Lock and math.abs(r.LockAt - 1.15) < 0.03 and flat(V3.new(r.Lock.x, 0, r.Lock.z), r.Prey) < 1.5, r.LockAt)
	r = pounce(26, { [1] = run(1, 0, 1.15 + 0.25) })
	check("a quarter of a second after it stops there is still time to run out", hits(1) == 0, flat(r.Lock and V3.new(r.Lock.x, 0, r.Lock.z) or r.Prey, r.Prey))
	pounce(26, { [1] = run(1, 0, 1.15 + 0.4) })
	check("0.4 s after it, on a slow connection, too", hits(1) == 0)
	pounce(26, { [1] = run(1, 0, 1.15 + 0.7) })
	check("0.7 s after it there is not", hits(1) == 1)
	pounce(26, { [1] = run(0, 1, 1.15 + 0.25) })
	check("running toward him, under the leap, is an answer too", hits(1) == 0)
	r = pounce(26, { [1] = run(1, 0) })
	check("whoever never stops running is not struck, and the mark led them that far", hits(1) == 0 and math.abs(r.Lock.x - (spot.X + SPEED * 1.15)) < 9, r.Lock.x - spot.X)
	check("he comes round to them evenly", r.Most < 420, r.Most)
end
-- 3. The furthest and the nearest.
do
	local r = pounce(90)
	check("he leaps no further than 62 studs", hits(1) == 0 and flat(V3.new(r.Lock.x, 0, r.Lock.z), spot) < 62.1 and flat(r.Land, spot) < 62.1, flat(r.Land, spot))
	check("even that leap keeps a beast's pace", r.Speed < 130, r.Speed)
	r = pounce(34, { [1] = run(1, -0.3, 0, 1.15) })
	check("from 34 studs he still reaches whoever runs round him until his mark stops", hits(1) == 1, flat(r.Land, r.Prey))
	pounce(9)
	check("nine studs off he still strikes his mark", hits(1) == 1)
	-- the arena's edge is no shelter: the mark goes to the wall, his body stays inside
	local was, size = spot, World.Bosses.VenerableBaize.Arena
	spot = V3.new(size.Center.X, spot.Y, size.Center.Z - size.Size.Z / 2 + 30)
	r = pounce(28)
	check("whoever stands with their back to the wall is struck", hits(1) == 1 and flat(V3.new(r.Lock.x, 0, r.Lock.z), r.Prey) < 1, flat(V3.new(r.Lock.x, 0, r.Lock.z), r.Prey))
	check("and he lands twelve studs inside it", r.Land.Z >= size.Center.Z - size.Size.Z / 2 + 11.9, r.Land.Z - size.Center.Z)
	spot = was
end
-- 4. It is a circle: beside the mark, on every side, up to its edge.
do
	pounce(26, nil, { { 5, 26 }, { 0, 31 }, { 7.5, 26 }, { 0, 13 }, { 0, 1 } })
	check("five studs beside and behind the mark they are struck too", hits(2) == 1 and hits(3) == 1)
	check("past its edge, under his leap and where he sprang from they are not", hits(4) == 0 and hits(5) == 0 and hits(6) == 0)
end
-- 5. A deflect earns 1.5 s, once, and a blow into it does not end it.
do
	answer = "Deflect"
	local r = pounce(26, nil, { { 3, 26 } })
	check("deflected, he stands open 1.5 s, though two deflected him", r.Free and math.abs(r.Free - r.Blow - 1.5) < 0.04, r.Free and r.Free - r.Blow)
	answer = "Hit"
	r = pounce(26)
	check("the next one, not deflected, is 0.7 s again", r.Free and math.abs(r.Free - r.Blow - 0.7) < 0.04)
	-- the spark may come later than the blow: a late press
	table.clear(cues); table.clear(hurt); table.clear(entities)
	local e = actor(BOSS, "VenerableBaize", spot)
	actor(1, nil, spot + V3.new(0, 0, -26)); now += 50
	local from, open = now, nil
	Attacks.start(BOSS, POUNCE, 1, { [1] = true }, now)
	local told, early = false, false
	for _ = 1, 300 do
		now += 1 / 60
		if not early and now - from > 0.4 then early = true; for _, f in listeners do f({ Kind = "DeflectSpark", Source = 1, Target = BOSS }) end end -- an older blow, deflected during the warning
		if not told and now - from > 2.15 then told = true; for _, f in listeners do f({ Kind = "DeflectSpark", Source = 1, Target = BOSS }) end; e.Fighter.State = "Hitstun" end
		if now - from > 2.4 then e.Fighter.State = "Idle" end
		if not Attacks.step(BOSS, now) then open = now - from - 1.95; break end
	end
	check("a deflect told a fifth of a second late counts, and a blow into the opening does not close it", open and math.abs(open - 1.5) < 0.04, open)
	early, told = false, true
	actor(BOSS, "VenerableBaize", spot); now += 50; from = now
	Attacks.start(BOSS, POUNCE, 1, { [1] = true }, now)
	for _ = 1, 300 do
		now += 1 / 60
		if not early and now - from > 0.4 then early = true; for _, f in listeners do f({ Kind = "DeflectSpark", Source = 1, Target = BOSS }) end end
		if not Attacks.step(BOSS, now) then open = now - from - 1.95; break end
	end
	check("an older blow deflected during the warning earns nothing here", math.abs(open - 0.7) < 0.04, open)
end
-- 6. A column between them takes the leap: he stops at it, and whoever stands behind it is not struck.
do
	column = { X = spot.X, Z = spot.Z - 18, R = 3 }
	local r = pounce(26)
	check("he stops at the column", flat(r.Land, spot) < 15 and math.abs(r.Blow - 1.95) < 0.03, flat(r.Land, spot))
	check("whoever stands behind it is safe", hits(1) == 0)
	pounce(22)
	check("pressed against its far side too", hits(1) == 0)
	pounce(26, nil, { { 0, 13 } })
	check("whoever stands before it is struck: the mark lies where he lands", hits(2) == 1 and hits(1) == 0)
	column = nil
end
-- 7. No boss's move of today has any of it.
do
	local n = 0
	for _, b in World.Bosses do for _, p in b.Phases do for _, m in p.Attacks or {} do if (m :: any).Follow or (m :: any).Round or (m :: any).Turned or (m :: any).True then n += 1 end end end end
	check("no boss of today has a move like it: only the hunt, switched off", n == 0, n)
end
print(string.format("pounce: %d passed, %d failed", passed, failed))
if failed > 0 then error("pounce suite failed") end

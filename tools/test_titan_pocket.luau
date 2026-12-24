--!nocheck
-- Cairn in cover (Combat Systems, 10 Dec 2026): at scale 5.8 his hull does not fit the Underhall's east pillar strip or the
-- west pocket. The real BossTactics.step on stub entities: a foe there gets only specials that reach it, the next one at
-- most 3 s after his last attack ends, never the grab; in the open his order stands. Plus the numbers behind it: where he
-- holds keeps his hull off the pillar row, and which specials reach the strip from there. No Studio, nothing drawn.
local process = require("@lune/process")
local fs = require("@lune/fs")
local Scene = require("./rig_scene")
local Bodies = require("../src/shared/BossBodies")
local World = require("../src/shared/WorldDefinitions")
local V3 = Scene.V3

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name, detail) end
end

local boss = World.Bosses.SlumberingTitan
local C, S = boss.Arena.Center, boss.Arena.Size
-- BossMotion.clamp: where his attacks aim and, now, where he may walk (the arena box less 12 studs).
local function clamp(_, v) return V3.new(math.clamp(v.X, C.X - S.X / 2 + 12, C.X + S.X / 2 - 12), v.Y, math.clamp(v.Z, C.Z - S.Z / 2 + 12, C.Z + S.Z / 2 - 12)) end
local function hall(x: number, y: number, z: number) return V3.new(C.X + x, C.Y + y, C.Z + z) end -- the hall's origin is the arena centre

local now, busyUntil, starts, entities = 100, 0, {}, {}
local Characters = { Now = function() return now end, GetEntity = function(id) return entities[id] end, Cue = function() end, StopMoving = function() end }
local function entity(id: number, at: Vector3, scale: number)
	entities[id] = { Id = id, Fighter = { State = "Idle" }, Humanoid = { HipHeight = 3 }, Root = { Position = at },
		Model = { GetAttribute = function() return nil end, SetAttribute = function() end, GetScale = function() return scale end } }
	return entities[id]
end
local game = { GetService = function()
	return { AsurasPath = { Shared = { BossTypes = {}, BossEncounterRules = {}, WorldDefinitions = World },
		Simulation = { CombatRules = { cinematic = function() end } } } }
end }
local LENGTH = 5 -- each attack holds him this long (Attacks.step answers true until it ends)
local Tactics = Scene.load("src/server/Services/BossTactics.luau", { game = game, script = { Parent = { CharacterService = Characters,
	BossAttackService = { step = function() return now < busyUntil end, cancel = function() end, lastImpact = function() return nil end,
		start = function(_, attack) table.insert(starts, { Id = attack.Id, Time = now }); busyUntil = now + LENGTH end },
	BossMotion = { clamp = clamp, partner = function() return nil end } } } })

local TITAN, PLAYER = -7, 1
local function run(seconds: number)
	local stop = now + seconds
	while now < stop do Tactics.step(TITAN, boss, 1, PLAYER, { [PLAYER] = true }, now); now += 0.1 end
end
local function fight(titanAt: Vector3, playerAt: Vector3)
	Tactics.reset(TITAN); table.clear(starts); busyUntil = 0; now += 50
	entity(TITAN, titanAt, boss.Scale); entity(PLAYER, playerAt, 1)
end

check("Cairn is a colossus at scale 5.8", boss.Colossal == true and boss.Scale == 5.8, boss.Scale)

-- 1. Behind the east row: only what reaches, never the grab; after each attack ends the next comes within 3 s.
fight(hall(78, 15, 0), hall(120, 0, 2))
run(60)
local ids, late = {}, 0
for i, s in starts do
	ids[s.Id] = (ids[s.Id] or 0) + 1
	if i > 1 and s.Time - (starts[i - 1].Time + LENGTH) > 3 + 0.25 then late += 1 end -- 3 s, give or take the 0.1 s step
end
check("a foe behind the east row is answered: at least 6 specials in 60 s", #starts >= 6, #starts)
check("never the grab, which cannot reach x 120 from where he holds (44.6 studs from his root, radius 43)", ids.CryptHand == nil, ids)
check("both specials that reach are used", (ids.WorldTremor or 0) > 0 and (ids.MagmaWake or 0) > 0, ids)
check("each answer comes within 3 s of his last attack ending", late == 0, late)

-- 2. Deep in the strip's far corner the ritual (hall-centred, radius 135) no longer reaches: only the tremor.
fight(hall(78, 15, 70), hall(130, 0, 70))
run(30)
local onlyTremor = #starts > 0
for _, s in starts do if s.Id ~= "WorldTremor" then onlyTremor = false end end
check("in the far corner only WorldTremor answers", onlyTremor, starts)

-- 3. In the open his order stands: the grab comes round too.
fight(hall(20, 15, 0), hall(40, 0, 0))
run(40)
local grabbed = false
for _, s in starts do if s.Id == "CryptHand" then grabbed = true end end
check("in the open the grab is in his order", grabbed, starts)

-- 4. Where he holds keeps his hull off the east row: a standing pillar's plinth is 11 studs across at x = 106 (OverworldService).
local holdX = S.X / 2 - 12
local clear = Bodies.clearance(Bodies.Hulls.TitanSculpt, boss.Scale)
local margin = (106 - 5.5) - (holdX + clear)
check("holding at the walk limit, his hull stays off the east row's plinths", margin > 0, margin)

-- 5. Which specials reach the strip (x 106-134) and the west pocket (behind the snapped pillar at -104, 84) from where he holds.
local reach = { WorldTremor = 0, MagmaWake = 0, CryptHand = 0 }
local total = 0
local function sweep(fromX: number, fromZ: number, xs: { number }, zs: { number })
	local from = hall(fromX, 15, fromZ)
	for _, x in xs do
		for _, z in zs do
			total += 1
			for _, attack in boss.Phases[1].Attacks do
				if reach[attack.Id] and Tactics.reaches(attack, from, hall(x, 0, z), C) then reach[attack.Id] += 1 end
			end
		end
	end
end
local strip, pocketX, rows, pocketZ = {}, {}, {}, {}
for x = 106, 134, 4 do table.insert(strip, x) end
for z = -74, 78, 8 do table.insert(rows, z) end
for x = -110, -134, -4 do table.insert(pocketX, x) end
for z = 70, 100, 6 do table.insert(pocketZ, z) end
for _, z in rows do sweep(holdX, z, strip, { z }) end
sweep(-holdX, holdX, pocketX, pocketZ)
check("WorldTremor reaches every point of the strip and the pocket", reach.WorldTremor == total, reach)
check("the grab reaches the near part of the strip only", reach.CryptHand > 0 and reach.CryptHand < total, reach)

-- 6. With his rock magic (BossAttackCatalog.TitanRock, not in his fight yet): cover is answered by the thrown stone alone, and
-- in the open each rock move keeps to its range (sweep within 30, maul within 34, stone beyond 34).
local Catalog = require("../src/shared/BossAttackCatalog")
local rocky = table.clone(boss)
rocky.Phases = { table.clone(boss.Phases[1]) }
local list = table.clone(boss.Phases[1].Attacks)
for _, attack in Catalog.TitanRock do table.insert(list, attack) end
rocky.Phases[1].Attacks = list
local function used(titanAt: Vector3, playerAt: Vector3, seconds: number)
	fight(titanAt, playerAt)
	local stop = now + seconds
	while now < stop do Tactics.step(TITAN, rocky, 1, PLAYER, { [PLAYER] = true }, now); now += 0.1 end
	local seen = {}
	for _, s in starts do seen[s.Id] = (seen[s.Id] or 0) + 1 end
	return seen
end
local covered = used(hall(78, 15, 0), hall(120, 0, 2), 60)
check("behind the east row he answers with the stone and nothing else", covered.HeaveStone ~= nil and covered.HeaveStone == #starts, covered)
local close = used(hall(20, 15, 0), hall(40, 0, 0), 60)
check("20 studs off: the sweep and the maul come round, never the stone", close.SlabSweep and close.CairnMaul and close.HeaveStone == nil, close)
local mid = used(hall(20, 15, 0), hall(52, 0, 0), 60)
check("32 studs off: the maul but not the sweep", mid.CairnMaul and mid.SlabSweep == nil and mid.HeaveStone == nil, mid)
local far = used(hall(10, 15, 0), hall(70, 0, 0), 60)
check("60 studs off: the stone, never the sweep or the maul", far.HeaveStone and far.SlabSweep == nil and far.CairnMaul == nil, far)
check("his own specials still come round with the rock moves", far.WorldTremor and close.WorldTremor and close.CryptHand, close)

-- 7. The AI walks inside that limit and measures a colossus on the ground; his blows sweep at a standing player's height.
local ai = fs.readFile("src/server/Services/AIService.luau")
local cs = fs.readFile("src/server/CharacterService.luau")
check("AIService: a colossus walks no further than BossMotion.clamp", string.find(ai, "local inside = BossMotion.clamp(agent.Id, Vector3.new(x, to.Y, z))", 1, true) ~= nil)
local _, uses = string.gsub(ai, "local distance = apart%(agent, self, target%)", "")
check("AIService: both the mode switch and the swing decision measure him on the ground", uses == 2, uses)
check("CharacterService: his sweep drops to a standing player's root", string.find(cs, "rootBefore, rootCFrame = rootBefore - Vector3.yAxis * low, rootCFrame - Vector3.yAxis * low", 1, true) ~= nil
	and string.find(cs, "local low = if attacker.StrikeLow then Strike.drop(attacker) else 0", 1, true) ~= nil)

print(string.format("titan pocket: %d passed, %d failed; hull %.1f studs off the east row; of %d points the tremor reaches %d, the wake %d, the grab %d",
	passed, failed, margin, total, reach.WorldTremor, reach.MagmaWake, reach.CryptHand))
if failed > 0 then process.exit(1) end

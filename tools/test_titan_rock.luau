--!nonstrict
-- Cairn's rock magic on the server (Combat Systems, 10 Dec 2026): the three BossAttackCatalog.TitanRock rows through the real
-- BossAttackService and BossHazards on stub entities. The sweep's arc and blade height, the maul's capped circle and its counter,
-- and the stone: aimed at its own target until the release, fixed after, and taken by a pillar for the burst only. No Studio;
-- no clips, rock or effects exist yet.
-- Run from the project root: lune run tools/test_titan_rock.luau
local process = require("@lune/process")
local Scene = require("./rig_scene")
local Rules = require("../src/shared/BossEncounterRules")
local Catalog = require("../src/shared/BossAttackCatalog")
local V3, CF = Scene.V3, Scene.CF

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name, detail) end
end
local function near(a: number, b: number): boolean return math.abs(a - b) < 1e-6 end

local now = 100
local cues, entities, hits = {}, {}, {}
local Characters = {
	Now = function() return now end,
	GetEntity = function(id) return entities[id] end,
	Entities = function() return entities end,
	Cue = function(kind, id, data) table.insert(cues, { Kind = kind, Source = id, Data = data }) end,
	ApplyBossAttack = function(_, target, damage) hits[target] = damage end,
}
for _, name in { "StopMoving", "SetGuard", "Face" } do Characters[name] = function() end end
local attributes = {}
local function actor(id: number, kind: string, position)
	local model = { SetAttribute = function(_, key, value) attributes[key] = value end, GetAttribute = function(_, key) return attributes[key] end }
	entities[id] = { Id = id, Kind = kind, Fighter = { State = "Idle" }, Model = model, Humanoid = { HipHeight = 6 },
		Root = { Position = position, CFrame = CF.new(position) } } -- CF.new faces -Z: "in front of him" is -Z below
	return entities[id]
end
local game = { GetService = function()
	return { AsurasPath = { Shared = { BossTypes = {}, BossEncounterRules = Rules, WorldDefinitions = { Bosses = {}, FogGates = {} } },
		Simulation = { CombatRules = {} } } }
end }
local Motion = { cancel = function() end, clamp = function(_, v) return v end, begin = function() end, approach = function() end,
	step = function() end, partner = function() return nil end }
local wall = nil -- what the next pillar raycast strikes
local Hazards = Scene.load("src/server/Services/BossHazards.luau", { game = game, script = { Parent = { CharacterService = Characters } } })
local Attacks = Scene.load("src/server/Services/BossAttackService.luau", { game = game, script = { Parent = { CharacterService = Characters,
	BossMotion = Motion, BossHazards = Hazards, EncounterHandoff = { defer = function(_, impact) return impact end } } },
	workspace = { Raycast = function() return wall end }, RaycastParams = { new = function() return {} end },
	Enum = { RaycastFilterType = { Exclude = "Exclude" } } })

local BOSS = -1
local function find(kind: string)
	for i = #cues, 1, -1 do if cues[i].Kind == kind then return cues[i].Data end end
	return nil
end
-- A fresh scene: the boss at the origin facing -Z, the players given as { id = position }; returns the attack's impact.
local function scene(players, attack, target: number): number
	table.clear(entities); table.clear(hits); table.clear(cues); table.clear(attributes)
	now += 20
	actor(BOSS, "Boss", V3.new(0, 3, 0))
	local allowed = {}
	for id, at in players do actor(id, "Player", at); allowed[id] = true end
	Attacks.start(BOSS, attack, target, allowed, now)
	return Rules.impact(now, attack.Windup)
end
local function runTo(t: number) while now < t do now = math.min(t, now + 0.1); Attacks.step(BOSS, now) end end

local rows = {}
for _, attack in Catalog.TitanRock do rows[attack.Id] = attack end
local S, M, H = rows.SlabSweep, rows.CairnMaul, rows.HeaveStone
check("three rows, none yet in his fight", S and M and H and #Catalog.TitanRock == 3 and #Catalog.Titan == 3)
check("he stays Unarmed and WorldTremor stays first", Catalog.Titan[1].Id == "WorldTremor")
-- His listed answers clear him (Combat, 11 Dec Studio answer check on v580: rings 11 high and 4 s of magma 9 high hit through
-- them). Jump 7.2 (CharacterService DEFAULT_JUMP), gravity 196.2 (Config), double jump and glide from CombatSettings.Movement.
do
	local Move = require("../src/shared/CombatSettings").Movement
	local g, jump = 196.2, 7.2
	local v0 = math.sqrt(2 * g * jump)
	local top = jump + Move.DoubleJumpUp ^ 2 / (2 * g) -- the double jump from the jump's peak
	local function above(h: number): number -- seconds a jump, double jump and glide spend higher than h
		local up = if h < jump then (v0 - math.sqrt(v0 * v0 - 2 * g * h)) / g
			else v0 / g + (Move.DoubleJumpUp - math.sqrt(Move.DoubleJumpUp ^ 2 - 2 * g * (h - jump))) / g
		local peak = v0 / g + Move.DoubleJumpUp / g
		return peak + math.min(Move.GlideDuration, (top - h) / Move.GlideFallSpeed) - up
	end
	local rows = {}
	for _, attack in Catalog.Titan do rows[attack.Id] = attack end
	local tremor, magma = rows.WorldTremor, rows.MagmaWake
	check("a plain jump clears WorldTremor's rings, 2 studs to spare", tremor.Height <= jump - 2, tremor.Height)
	check("a jump, double jump and glide outlast MagmaWake's burn by half a second", above(magma.Height) >= magma.Duration + 0.5,
		{ above = above(magma.Height), duration = magma.Duration })
	check("the old burn (9 high, 4 s) fails the same test", above(9) < 4)
end
-- No single move takes a fresh player (100 health) to zero: boss damage x 1.6 (StrengthScale), x 1.2 when he is enraged.
for _, attack in Catalog.TitanRock do
	check(attack.Id .. " leaves a fresh player standing, enraged", attack.Damage * 1.6 * 1.2 < 100 and (attack.Burst or 0) * 1.6 * 1.2 < 100, attack.Damage)
end

-- 1. Clear the Board: a 150 degree, 32 stud sweep at 2.3 with its blade 4 studs off the floor.
check("SlabSweep row", S.Kind == "PerilousSweep" and S.Radius == 32 and S.Arc == 150 and S.Height == 4 and near(S.Windup, 2.3)
	and S.MaxRange == 30 and S.Element == "Earth")
-- The game's jump (CharacterService DEFAULT_JUMP 7.2, Config gravity 196.2) clears the blade with margin, for long enough.
local g, jump = 196.2, 7.2
local v = math.sqrt(2 * g * jump)
local root = math.sqrt(v * v - 2 * g * S.Height)
check("a standard jump clears the blade by 3 studs or more", jump - S.Height >= 3, jump - S.Height)
check("and stays above it for 0.3 s or more", 2 * root / g >= 0.3, 2 * root / g)
local impact = scene({ [1] = V3.new(0, 3, -20), [2] = V3.new(0, 3, 20), [3] = V3.new(0, 3, -34), [4] = V3.new(5, 7.5, -20),
	[5] = V3.new(-5, 6.9, -20), [6] = V3.new(20, 3, 0) }, S, 1)
runTo(impact + 0.2)
check("the sweep hits a standing player in front", hits[1] == S.Damage, hits)
check("not one behind him, outside its arc", hits[2] == nil and hits[6] == nil, hits)
check("not one beyond its 32 studs", hits[3] == nil, hits)
check("not one whose feet are above the blade", hits[4] == nil, hits)
check("but one whose feet are just below its top", hits[5] == S.Damage, hits)

-- 2. The Lid Comes Down: a radius 14 circle at most 22 studs ahead, impact 2.6, answered by evading.
check("CairnMaul row", M.Kind == "Leap" and M.Motion == nil and M.Radius == 14 and M.Travel == 22 and near(M.Windup, 2.6)
	and M.Counter == "Evade" and M.MaxRange == 34)
impact = scene({ [1] = V3.new(0, 3, -30), [2] = V3.new(0, 3, -40) }, M, 1)
local tell = find("Telegraph")
check("its warning names Evade, not Air Glide", tell and tell.counter == "Evade", tell and tell.counter)
check("its circle stops 22 studs ahead of a foe 30 away", tell and near(tell.x, 0) and near(tell.z, -22), tell)
runTo(impact + 1)
check("it hits the foe 8 studs inside it and not one 18 out", hits[1] == M.Damage and hits[2] == nil, hits)
scene({ [1] = V3.new(0, 3, -15) }, M, 1)
tell = find("Telegraph")
check("a nearer foe is marked where he stands", tell and near(tell.z, -15), tell)

-- 3. Pass the Bowl: release at 3.0, landing 1 s later where its own target stood at the release.
check("HeaveStone row", H.Kind == "Hurl" and near(H.Windup, 3) and H.Flight == 1 and H.Travel == 120 and H.Radius == 10
	and H.Burst == 15 and H.MinRange == 34)
check("Hurl is a known attack kind", Rules.AttackKinds.Hurl == true)
local release = scene({ [1] = V3.new(0, 3, -60), [2] = V3.new(40, 3, -60) }, H, 2)
tell = find("Telegraph")
check("the warning and his clip are timed to the release", tell and near(tell.impact, release)
	and string.find(attributes.AsuraTelegraph, string.format("%.3f", release), 1, true) ~= nil, tell and tell.impact)
check("the warning names the landing a second later", tell and near(tell.land, release + 1), tell and tell.land)
runTo(release - 0.5)
entities[2].Root.Position = V3.new(60, 3, -50) -- the target walks before the release: the stone follows
runTo(release)
local lock = find("ShockwaveLock")
check("at the release it is aimed where its target stands, not at the lowest id", lock and near(lock.x, 60) and near(lock.z, -50), lock)
check("an open throw is no pillar burst", lock and lock.pillar == nil and lock.radius == H.Radius, lock)
entities[2].Root.Position = V3.new(60, 3, -30) -- after the release it no longer follows
entities[1].Root.Position = V3.new(64, 3, -50)
runTo(release + 1.1)
local strike = find("BossStrike")
check("it lands where it was aimed at the release", strike and near(strike.x, 60) and near(strike.z, -50), strike)
check("the target who moved after the release is clear; whoever stands there is hit", hits[2] == nil and hits[1] == H.Damage, hits)

-- 4. A pillar in its path takes it: a radius 8 burst at the pillar's centre, burst damage only.
wall = { Position = V3.new(0, 6, -40), Instance = { Position = V3.new(0, 10, -44), IsA = function(_, class) return class == "BasePart" end } }
release = scene({ [1] = V3.new(0, 3, -80), [2] = V3.new(5, 3, -50) }, H, 1)
runTo(release + 1.1)
lock = find("ShockwaveLock")
check("the pillar is marked at the release, at its centre, radius 8", lock and lock.pillar == true and lock.radius == 8
	and near(lock.x, 0) and near(lock.z, -44), lock)
check("one hugging the pillar takes the burst damage only", hits[2] == H.Burst, hits)
check("the target beyond the pillar is not hit", hits[1] == nil, hits)
wall = nil

-- HeaveStone is guardable and deflectable (orchestrator yes, 11 Dec): a held guard blocks the stone, a timed deflect
-- facing it sends it back, and its warning reads Heavy, not Perilous.
do
	local Combat = require("../src/simulation/CombatRules")
	local stone = Catalog.TitanRock[3]
	check("HeaveStone is the Hurl row and guardable", stone.Id == "HeaveStone" and stone.Kind == "Hurl" and stone.Unblockable == false)
	check("the stone warns as Heavy", Rules.warning("Hurl") == "Heavy")
	local boss, held = Combat.new(1, "Jian", 0), Combat.new(2, "Jian", 0)
	held.State = "Blocking"
	local blocked = Combat.applyBossAttack(boss, held, 5, stone.Damage, stone.Posture, "Hurl", true, {})
	check("a held guard blocks the stone", blocked == "Blocked" and held.ActiveHP > held.MaxHP - stone.Damage, blocked)
	local boss2, timed = Combat.new(1, "Jian", 0), Combat.new(2, "Jian", 0)
	timed.State, timed.DeflectPressedAt, timed.DeflectWindow = "Deflecting", 5, 0.2
	local deflected = Combat.applyBossAttack(boss2, timed, 5, stone.Damage, stone.Posture, "Hurl", true, {})
	check("a timed deflect facing the stone turns it", deflected == "Deflected", deflected)
	local open = Combat.new(2, "Jian", 0)
	check("an open fighter is still hit", Combat.applyBossAttack(Combat.new(1, "Jian", 0), open, 5, stone.Damage, stone.Posture, "Hurl", true, {}) == "Hit")
end
print(string.format("titan rock: %d passed, %d failed (server rows on stubs; no clips, rock or effects yet)", passed, failed))
if failed > 0 then process.exit(1) end

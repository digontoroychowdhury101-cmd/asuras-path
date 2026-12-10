--!nocheck
-- Sovereign Wu's blink in two beats (Combat Systems, 10 Dec 2026): the real BossTactics.step on stub entities. A gather cue
-- where she stands, held for 0.5 s; then the arrival cue and the teleport, facing the one she fled. No Studio, nothing drawn.
local process = require("@lune/process")
local Scene = require("./rig_scene")
local V3, CF = Scene.V3, Scene.CF

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name, detail) end
end

local now = 100
local cues, teleports, stops, cinematics, entities = {}, {}, 0, {}, {}
local Characters = {
	Now = function() return now end,
	GetEntity = function(id) return entities[id] end,
	Cue = function(kind, id, data) table.insert(cues, { Kind = kind, Data = data, Time = now }) end,
	Teleport = function(id, cframe) table.insert(teleports, { At = cframe, Time = now }); entities[id].Root.Position = cframe.Position end,
	StopMoving = function() stops += 1 end,
}
local function entity(id: number, x: number, z: number)
	entities[id] = { Id = id, Fighter = { State = "Idle" }, Model = { GetAttribute = function() return nil end, SetAttribute = function() end },
		Humanoid = { HipHeight = 3 }, Root = { Position = V3.new(x, 3, z) } }
	return entities[id]
end
local game = { GetService = function()
	return { AsurasPath = { Shared = { BossTypes = {}, BossEncounterRules = {}, WorldDefinitions = {} },
		Simulation = { CombatRules = { cinematic = function(_, at, duration) table.insert(cinematics, { Time = at, Duration = duration }) end } } } }
end }
local Tactics = Scene.load("src/server/Services/BossTactics.luau", { game = game, script = { Parent = { CharacterService = Characters,
	BossAttackService = { step = function() return false end, cancel = function() end },
	BossMotion = { clamp = function(_, v) return v end, partner = function() return nil end } } } })

local WU, PLAYER = -1, 1
local boss = { Id = "SovereignWu", Archetype = "Sorcerer", Phases = { { Attacks = {} } } }
local function step() return Tactics.step(WU, boss, 1, PLAYER, { [PLAYER] = true }, now) end
local function fresh()
	Tactics.reset(WU)
	table.clear(cues); table.clear(teleports); table.clear(cinematics); stops = 0
	now += 20
	local wu, player = entity(WU, 0, 0), entity(PLAYER, 0, 10) -- cornered: 10 studs, inside 16
	return wu, player
end

-- 1. The gather: a cue where she stands, no teleport, held still.
local wu, player = fresh()
local t0 = now
check("cornered, she starts the gather and the step holds her", step() == true and stops == 1 and #teleports == 0)
local gather = cues[1] and cues[1].Data
check("one gather cue: stage, the vanish time and the landing as tx, ty, tz, with no x", #cues == 1 and cues[1].Kind == "BossTeleport"
	and gather.stage == "gather" and math.abs(gather.at - (t0 + 0.5)) < 1e-6 and gather.x == nil and gather.tx == 0 and gather.tz == -35, gather)
now = t0 + 0.3
check("0.3 s in she is still gathering: held, nothing sent, not moved", step() == true and #cues == 1 and #teleports == 0)

-- 2. The vanish: the arrival cue with today's fields, then the teleport, facing the player.
player.Root.Position = V3.new(6, 3, 10) -- the player moved during the gather
now = t0 + 0.5
check("at 0.5 s she goes", step() == true and #teleports == 1 and #cues == 2)
local arrive = cues[2] and cues[2].Data
check("the arrival cue carries the destination, where she left from and its stage", arrive ~= nil and arrive.stage == "arrive" and arrive.x == 0
	and arrive.z == -35 and arrive.ox == 0 and arrive.oz == 0, arrive)
local at = teleports[1].At
local toPlayer = (V3.new(6, 3, 10) - at.Position).Unit
check("she lands 35 studs away, facing where the player now stands", at.Position.Z == -35 and (at.LookVector - toPlayer).Magnitude < 1e-3, at.LookVector)
check("she recovers for 0.4 s after landing", #cinematics == 1 and cinematics[1].Duration == 0.4 and cinematics[1].Time == t0 + 0.5)
now = t0 + 1
step()
check("the blink is spent: no second teleport, and none again inside the 7 s cooldown", #teleports == 1 and #cues == 2)

-- 3. A hit in the gather does not stop her; a knockout or a broken stance does.
wu = fresh(); t0 = now
step(); wu.Fighter.State = "HitStun"; now = t0 + 0.5
check("staggered in the gather, she still goes", step() == true and #teleports == 1)
for _, state in { "KO", "StanceBroken" } do
	wu = fresh(); t0 = now
	step(); wu.Fighter.State = state; now = t0 + 0.5; step()
	wu.Fighter.State = "Idle"; now = t0 + 1; step()
	check(state .. " in the gather keeps her here, and the blink does not fire late", #teleports == 0 and #cues == 1)
end

print(string.format("wu blink: %d passed, %d failed (the tactics step on stubs; no clip, nothing drawn, no Studio)", passed, failed))
if failed > 0 then process.exit(1) end

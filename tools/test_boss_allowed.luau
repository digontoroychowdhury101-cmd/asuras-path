--!nonstrict
-- A boss attack in flight strikes only the fight's current participants. The real AIService.SetBossTargets (cut from its
-- source), BossTactics, BossAttackService and BossHazards run on stub entities at 10 Hz; WorldService's drop of a downed
-- player is emulated by syncing SetBossTargets with the rest. Hits are logged, not resolved: not a Studio or two-client run.
-- Run from the project root: lune run tools/test_boss_allowed.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Scene = require("./rig_scene")
local Rules = require("../src/shared/BossEncounterRules")
local Catalog = require("../src/shared/BossAttackCatalog")
local Settings = require("../src/shared/CombatSettings")
local V3, CF = Scene.V3, Scene.CF

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end

-- Server: a simulation clock, the cue and hit logs, and the entities an attack reads.
local now = 100
local cues, hits, entities = {}, {}, {}
local Characters = {
	Now = function() return now end,
	GetEntity = function(id) return entities[id] end,
	Entities = function() return entities end,
	Cue = function(kind, id, data) table.insert(cues, { Kind = kind, Source = id, Data = data, Time = now }) end,
	ApplyBossAttack = function(id, target, damage, posture, kind)
		table.insert(hits, { Source = id, Target = target, Damage = damage, Posture = posture, Kind = kind, Time = now })
		return "Queued"
	end,
}
for _, name in { "StopMoving", "SetGuard", "Face", "Teleport" } do Characters[name] = function() end end
-- A player body whose root counts position reads: every hit test an attack makes on that body reads it.
local function body(x: number, z: number)
	local at = V3.new(x, 3, z)
	return setmetatable({ Reads = 0 }, { __index = function(root, key)
		if key == "Position" then root.Reads += 1; return at end
		if key == "CFrame" then return CF.new(at) end
		return nil
	end })
end
local function player(id: number, x: number, z: number)
	entities[id] = { Id = id, Kind = "Player", Fighter = { State = "Idle" }, Root = body(x, z) }
	return entities[id]
end
local function boss(id: number, x: number, z: number)
	local attributes, model = {}, {}
	function model:SetAttribute(key, value) attributes[key] = value end
	function model:GetAttribute(key) return attributes[key] end
	local at = V3.new(x, 3, z)
	entities[id] = { Id = id, Kind = "Enemy", Fighter = { State = "Idle" }, Model = model, Humanoid = { HipHeight = 6 },
		Root = { Position = at, CFrame = CF.new(at), AssemblyLinearVelocity = V3.new(0, 0, 0) } }
end
local game = { GetService = function()
	return { AsurasPath = { Shared = { BossTypes = {}, BossEncounterRules = Rules, WorldDefinitions = { Bosses = {}, FogGates = {} } },
		Simulation = { CombatRules = {} } } }
end }
local Motion = { cancel = function() end, clamp = function(_, v) return v end, begin = function() end, approach = function() end,
	step = function() end, partner = function() return nil end }
local Hazards = Scene.load("src/server/Services/BossHazards.luau", { game = game, script = { Parent = { CharacterService = Characters } } })
local Attacks = Scene.load("src/server/Services/BossAttackService.luau", { game = game, script = { Parent = { CharacterService = Characters,
	BossMotion = Motion, BossHazards = Hazards, EncounterHandoff = { defer = function(_, impact) return impact end } } } })
local Tactics = Scene.load("src/server/Services/BossTactics.luau", { game = game, workspace = { GetAttribute = function() return nil end }, script = { Parent = { CharacterService = Characters,
	BossAttackService = Attacks, BossMotion = Motion } } })

-- The real AIService.SetBossTargets, run against this file's agents and boss roster.
local agents, roster, AI = {}, {}, {}
do
	local source = fs.readFile("src/server/Services/AIService.luau")
	local first = string.find(source, "function AIService.SetBossTargets(", 1, true)
	local _, last = string.find(source, "\nend\r?\n", first or 1)
	assert(first and last, "AIService.SetBossTargets not found")
	luau.load(string.sub(source, first, last), { debugName = "AIService.SetBossTargets", environment = { AIService = AI,
		agents = agents, table = table, BossDuo = { members = function(bossId) return roster[bossId] or {} end } } })()
end

local BOSS, TITAN, PARTNER, LEFT, STAYS = "SlumberingTitan", -10, -11, 1, 2
local RESPAWN = math.round(Settings.Respawn.PlayerDelay * 10) -- in 0.1 s ticks

-- One fight from the moment `attack` starts, on 0.1 s ticks k counted from impact. Each tick runs events[k], then
-- WorldService's sync (a downed participant is dropped for good), then each boss's AI step with its own participant table.
local function fight(bosses: { number }, attack, events: { [number]: () -> () }, last: number, absent: number?): (number, number)
	local plan = { Archetype = "Probe", Phases = { { Attacks = { attack }, AttackInterval = 60 } } }
	local gone = if absent then { [absent] = true } else {}
	roster[BOSS] = bosses
	for _, id in bosses do agents[id] = { Id = id, Target = STAYS }; Tactics.reset(id) end
	table.clear(hits)
	now += 30
	local start, from = now, #cues + 1
	local impact = Rules.impact(start, attack.Windup)
	local function tick(t: number, event: (() -> ())?)
		now = t
		if event then event() end
		local present = {}
		for _, id in { LEFT, STAYS } do
			if entities[id].Fighter.State == "KO" then gone[id] = true end
			if not gone[id] then table.insert(present, id) end
		end
		AI.SetBossTargets(BOSS, present)
		for _, id in bosses do Tactics.step(id, plan, 1, agents[id].Target, agents[id].Allowed, t) end
	end
	for _, id in bosses do Tactics.hold(id, start) end
	tick(start)
	for k = math.floor((start - impact) * 10) + 1, last do tick(impact + k / 10, events[k]) end
	return impact, from
end
-- Hits on `id`, each as tenths of a second after impact and what it carried.
local function hitsOn(id: number, impact: number)
	local list = {}
	for _, h in hits do
		if h.Target == id then
			table.insert(list, { At = math.round((h.Time - impact) * 10), Source = h.Source, Damage = h.Damage, Posture = h.Posture, Kind = h.Kind })
		end
	end
	return list
end
-- Spear updates sent for spears dealt to `id` since cue `from`.
local function spearsFor(id: number, from: number, impact: number)
	local list = {}
	for i = from, #cues do
		local c = cues[i]
		if c.Kind == "BossProjectile" and c.Data.target == id then
			table.insert(list, { At = math.round((c.Time - impact) * 10), Index = c.Data.index, X = c.Data.x, Y = c.Data.y, Z = c.Data.z, State = c.Data.state })
		end
	end
	return list
end
local function same(a, b): boolean
	if #a ~= #b then return false end
	for i, row in a do
		for key, value in row do if b[i][key] ~= value then return false end end
	end
	return true
end
local function times(list): string
	local out = {}
	for _, row in list do table.insert(out, tostring(row.At)) end
	return table.concat(out, ",")
end
-- The downed participant's id and fighter bound to a new body, as a respawn does.
local function respawn(e, x: number, z: number)
	local fresh = body(x, z)
	e.Root, e.Fighter.State = fresh, "Idle"
	return fresh
end

-- 1. Each boss keeps one participant table and SetBossTargets rewrites it in place; a target who left is still dropped.
table.clear(entities); boss(TITAN, 0, 0)
roster[BOSS], agents[TITAN] = { TITAN }, { Id = TITAN, Target = LEFT }
AI.SetBossTargets(BOSS, { LEFT, STAYS })
local held = agents[TITAN].Allowed
AI.SetBossTargets(BOSS, { STAYS })
check("the boss's participant table is rewritten in place", agents[TITAN].Allowed == held and held[LEFT] == nil and held[STAYS] == true)
check("a target who left the fight is dropped, as before", agents[TITAN].Target == 0)

-- 2. The Titan's World Tremor: a participant downed at its start is back up in reach of both rings while it still runs.
local tremor = Catalog.Titan[1]
check("World Tremor outlasts a respawn", tremor.Id == "WorldTremor" and tremor.Kind == "Shockwave" and tremor.Repeats == 2
	and tremor.Radius / tremor.Speed + tremor.Interval > (5 + RESPAWN) / 10)
table.clear(entities); boss(TITAN, 0, 0)
local left = player(LEFT, 0, -160)
player(STAYS, 100, 0)
local impact = fight({ TITAN }, tremor, {}, 95)
local stayed, inReach = hitsOn(STAYS, impact), hitsOn(LEFT, impact)
check("control: the participant who stays takes each ring once (" .. times(stayed) .. ")", times(stayed) == "33,49")
check("control: a participant at the respawn point takes both rings (" .. times(inReach) .. ")", times(inReach) == "53,69")
table.clear(entities); boss(TITAN, 0, 0)
left = player(LEFT, 60, 0)
player(STAYS, 100, 0)
local reborn, running = nil, false
impact = fight({ TITAN }, tremor, {
	[5] = function() left.Fighter.State = "KO" end,
	[5 + RESPAWN] = function() reborn = respawn(left, 0, -160); running = Attacks.lastImpact(TITAN) ~= nil end,
}, 95)
check("the old tremor is still running when the downed participant gets up", running)
check("the old tremor never tests the removed participant's new body", reborn ~= nil and reborn.Reads == 0)
check("the old tremor never hits the removed participant (" .. times(hitsOn(LEFT, impact)) .. ")", #hitsOn(LEFT, impact) == 0)
check("the participant who stayed is hit exactly as when nobody left", same(hitsOn(STAYS, impact), stayed))

-- 3. Wu's Soul Spears: spears dealt to a participant who then goes down never home on their new body.
local spears = Catalog.Wu[1]
check("Soul Spears is a five-spear barrage that outlasts a respawn", spears.Id == "SoulSpears" and spears.Kind == "Barrage"
	and spears.Count == 5 and spears.Radius / spears.Speed + 1 > (3 + RESPAWN + 10) / 10)
table.clear(entities); boss(TITAN, 0, 0)
player(LEFT, 0, 40); player(STAYS, 30, 0)
local from
impact, from = fight({ TITAN }, spears, {}, 70)
local stayedSpears, stayedHits = spearsFor(STAYS, from, impact), hitsOn(STAYS, impact)
check("control: the spears are dealt three to one participant and two to the other", #hitsOn(LEFT, impact) == 3 and #stayedHits == 2)
table.clear(entities); boss(TITAN, 0, 0)
left = player(LEFT, 0, 40)
player(STAYS, 30, 0)
reborn = nil
impact, from = fight({ TITAN }, spears, {
	[3] = function() left.Fighter.State = "KO" end,
	[3 + RESPAWN] = function() reborn = respawn(left, 0, 25) end,
}, 70)
local leftSpears = spearsFor(LEFT, from, impact)
check("spears were dealt to the participant before they went down", #leftSpears > 0 and leftSpears[1].At == 0)
check("no spear update is sent for the removed participant after they went down", leftSpears[#leftSpears].At < 3)
check("no spear tests or hits the removed participant's new body", reborn ~= nil and reborn.Reads == 0 and #hitsOn(LEFT, impact) == 0)
check("the participant who stayed sees and takes their spears exactly as when nobody left",
	same(spearsFor(STAYS, from, impact), stayedSpears) and same(hitsOn(STAYS, impact), stayedHits))

-- 4. A participant downed during the windup is dealt no spear: the five go to those still in the fight, as for a solo fighter.
table.clear(entities); boss(TITAN, 0, 0)
player(LEFT, 0, 40); player(STAYS, 30, 0)
impact, from = fight({ TITAN }, spears, {}, 70, LEFT)
local soloSpears, soloHits = spearsFor(STAYS, from, impact), hitsOn(STAYS, impact)
table.clear(entities); boss(TITAN, 0, 0)
left = player(LEFT, 0, 40)
player(STAYS, 30, 0)
reborn = nil
impact, from = fight({ TITAN }, spears, {
	[-5] = function() left.Fighter.State = "KO" end,
	[-5 + RESPAWN] = function() reborn = respawn(left, 0, 25) end,
}, 70)
check("a participant downed in the windup is dealt no spear and never tested or hit",
	#spearsFor(LEFT, from, impact) == 0 and reborn ~= nil and reborn.Reads == 0 and #hitsOn(LEFT, impact) == 0)
check("the one who stayed faces all five spears exactly as a solo fighter does", #soloHits == 5
	and same(spearsFor(STAYS, from, impact), soloSpears) and same(hitsOn(STAYS, impact), soloHits))

-- 5. Perilous pulses follow the same rule. No catalog perilous move outlasts a respawn, so a probe sweeps twice, 4.5 s apart.
local probe = { Id = "Probe", Kind = "PerilousSweep", Windup = 1, Radius = 20, Damage = 10, Posture = 16, Pulses = { 0, 4.5 } }
table.clear(entities); boss(TITAN, 0, 0)
player(LEFT, 10, 0); player(STAYS, 0, 10)
impact = fight({ TITAN }, probe, {}, 50)
stayed = hitsOn(STAYS, impact)
check("control: both participants take both sweeps", times(hitsOn(LEFT, impact)) == "0,45" and times(stayed) == "0,45")
table.clear(entities); boss(TITAN, 0, 0)
left = player(LEFT, 10, 0)
player(STAYS, 0, 10)
reborn = nil
impact = fight({ TITAN }, probe, {
	[2] = function() left.Fighter.State = "KO" end,
	[2 + RESPAWN] = function() reborn = respawn(left, -10, 0) end,
}, 50)
check("a removed participant is struck only while still in the fight (" .. times(hitsOn(LEFT, impact)) .. ")",
	times(hitsOn(LEFT, impact)) == "0" and reborn ~= nil and reborn.Reads == 0)
check("the participant who stayed is struck exactly as when nobody left", same(hitsOn(STAYS, impact), stayed))

-- 6. Two bosses in one fight: the removal reaches both partners' attacks in flight.
table.clear(entities); boss(TITAN, 0, 0); boss(PARTNER, 300, 0)
player(LEFT, 150, -80); player(STAYS, 150, 80)
impact = fight({ TITAN, PARTNER }, tremor, {}, 95)
stayed = hitsOn(STAYS, impact)
check("control: each partner's tremor reaches both participants", #hitsOn(LEFT, impact) == 4 and #stayed == 4)
table.clear(entities); boss(TITAN, 0, 0); boss(PARTNER, 300, 0)
left = player(LEFT, 60, 0)
player(STAYS, 150, 80)
reborn = nil
impact = fight({ TITAN, PARTNER }, tremor, {
	[5] = function() left.Fighter.State = "KO" end,
	[5 + RESPAWN] = function() reborn = respawn(left, 150, -80) end,
}, 95)
check("neither partner's tremor tests or hits the removed participant's new body",
	reborn ~= nil and reborn.Reads == 0 and #hitsOn(LEFT, impact) == 0)
check("the participant who stayed is hit by both partners exactly as when nobody left", same(hitsOn(STAYS, impact), stayed))

-- 7. The AI hands BossTactics the boss's own participant table every step; BossTactics hands it on to the attack (run above).
local ai = fs.readFile("src/server/Services/AIService.luau")
check("AIService passes the boss's own participant table to BossTactics",
	string.find(ai, "BossTactics.step(agent.Id, boss, agent.Phase, agent.Target, agent.Allowed, now)", 1, true) ~= nil)

-- 8. Phase-gated moves (orchestrator, 20 Dec): BossTactics picks only from the current phase's list, so a P2-only move goes in
-- BossRoster's unboundMoves (phase 2's list) and a move in both phases sits in both lists. No per-move Phase field is needed.
local function picks(plan, phase: number): { [string]: number }
	table.clear(entities); boss(TITAN, 0, 0); player(STAYS, 10, 0)
	agents[TITAN] = { Id = TITAN, Target = STAYS }; Tactics.reset(TITAN)
	local seen, from = {}, #cues + 1
	now += 30
	local start = now
	for k = 0, 600 do now = start + k / 10; Tactics.step(TITAN, plan, phase, STAYS, { [STAYS] = true }, now) end
	for i = from, #cues do
		local c = cues[i]
		if c.Kind == "Telegraph" and c.Data and c.Data.move then seen[c.Data.move] = (seen[c.Data.move] or 0) + 1 end
	end
	return seen
end
local shared, late = table.clone(Catalog.Baize[2]), table.clone(Catalog.Baize[2])
shared.Id, late.Id = "SharedRake", "UnboundOnly"
local twoPhase = { Archetype = "Probe", Phases = { { Attacks = { shared }, AttackInterval = 2 }, { Attacks = { shared, late }, AttackInterval = 2 } } }
local p1, p2 = picks(twoPhase, 1), picks(twoPhase, 2)
check("a phase 2-only move is never picked in phase 1", (p1.SharedRake or 0) > 0 and p1.UnboundOnly == nil)
check("in phase 2 both the shared and the phase 2-only move are picked", (p2.SharedRake or 0) > 0 and (p2.UnboundOnly or 0) > 0)
local single = picks({ Archetype = "Probe", Phases = { { Attacks = { shared }, AttackInterval = 2 } } }, 1)
check("a single-phase boss picks its one list as before", (single.SharedRake or 0) > 0 and single.UnboundOnly == nil)
-- A move's own Cooldown (Drust P2 Shard Volley: at most once per 12 s); moves without one are picked as before.
local volley = table.clone(Catalog.Baize[2]); volley.Id, volley.Cooldown = "CooledVolley", 12
local from = #cues + 1
local cooled = picks({ Archetype = "Probe", Phases = { { Attacks = { shared, volley }, AttackInterval = 2 } } }, 1)
local starts = {}
for i = from, #cues do local c = cues[i]; if c.Kind == "Telegraph" and c.Data and c.Data.move == "CooledVolley" then table.insert(starts, c.Time) end end
local spaced = #starts >= 2
for i = 2, #starts do if starts[i] - starts[i - 1] < 12 - 1e-6 then spaced = false end end
check("a move with Cooldown 12 starts at most once per 12 s, and still recurs", spaced and (cooled.SharedRake or 0) > #starts)
check("BossRoster: phase 2 takes unboundMoves when given, else phase 1's list",
	string.find(fs.readFile("src/shared/BossRoster.luau"), 'phase(2, "Vow Unmade", "Unbound", weapon, hp, unboundMoves or moves, motion)', 1, true) ~= nil)

print(string.format("boss allowed: %d passed, %d failed", passed, failed))
if failed > 0 then error("boss allowed regression failed") end

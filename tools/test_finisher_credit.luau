--!nonstrict
-- The finisher keeps the kill (expansion card M1-10), on the real CombatRules. A killing finish leaves its victim at
-- 0 health for the whole DeathblowVictim window; a burn tick inside that window must not end it first and hand the KO
-- (and so the Essence, mastery and ore) to the burn's owner. A burn that kills outside any finish keeps its credit.
-- Run from the project root: python3 tools/lune_compat.py tools/test_finisher_credit.luau (also in --all)
local _fs = require("@lune/fs") -- a Lune suite, so lune_compat --all runs it
local Combat = require("../src/simulation/CombatRules")
local Settings = require("../src/shared/CombatSettings")
local Tempo = require("../src/simulation/Tempo")

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end

local TICK = Tempo.TickSeconds
local FINISHER, FOE, BURNER = 1, 2, 3
local WINDOW = Settings.Stun.DeathblowVictim

local function kos(events: { any }): { any }
	local list = {}
	for _, event in events do
		if event.Kind == "KO" and event.Target == FOE then table.insert(list, event) end
	end
	return list
end

local function setup(now: number, health: number, burnRate: number): (any, any)
	local finisher = Combat.new(FINISHER, "Jian", now)
	local foe = Combat.new(FOE, "Guandao", now)
	foe.ActiveHP = health
	if burnRate > 0 then
		foe.BurnRate, foe.BurnUntil, foe.BurnSource = burnRate, now + 4, BURNER
	end
	return finisher, foe
end

-- Steps the foe as the server does, recording when each KO lands.
local function run(foe: any, from: number, seconds: number, events: { any }): { [any]: number }
	local at = {}
	local now = from
	for _ = 1, math.ceil(seconds / TICK) do
		now += TICK
		local before = #events
		Combat.step(foe, now, TICK, events)
		for i = before + 1, #events do at[events[i]] = now end
	end
	return at
end

local function finish(finisher: any, foe: any, now: number, events: { any })
	Combat.addPosture(foe, Combat.maxPosture(foe) + 1, now, events, FINISHER)
	check("the foe's stance is broken at " .. now, foe.State == "StanceBroken", foe.State)
	Combat.executeDeathblow(finisher, foe, now, events)
end

-- 1. A killing finish on a burning foe: the finisher gets the KO, at the window's end, once.
do
	local now = 100
	local finisher, foe = setup(now, 20, 40)
	local events = {}
	finish(finisher, foe, now, events)
	check("the finish takes the foe to 0", foe.ActiveHP <= 0, foe.ActiveHP)
	local at = run(foe, now, WINDOW + 0.3, events)
	local list = kos(events)
	check("exactly one KO", #list == 1, #list)
	check("the finisher is credited, not the burn", list[1] and list[1].Source == FINISHER, list[1] and list[1].Source)
	check("the KO lands when the finish ends", list[1] and at[list[1]] >= now + WINDOW - TICK * 0.5, list[1] and at[list[1]])
	check("the foe ends KO'd", foe.State == "KO", foe.State)
end

-- 2. A burn that kills outside any finish still credits the burn's owner, as today.
do
	local now = 200
	local _, foe = setup(now, 5, 40)
	local events = {}
	run(foe, now, 1, events)
	local list = kos(events)
	check("a burn kill outside a finish is one KO", #list == 1, #list)
	check("credited to the burn's owner", list[1] and list[1].Source == BURNER, list[1] and list[1].Source)
end

-- 3. A finish that does not kill is unchanged: the foe stands at the window's end.
do
	local now = 300
	local finisher, foe = setup(now, 1000, 0)
	local events = {}
	finish(finisher, foe, now, events)
	run(foe, now, WINDOW + 0.3, events)
	check("no KO from a finish that leaves health", #kos(events) == 0)
	check("the foe stands again", foe.State ~= "KO" and foe.State ~= "DeathblowVictim", foe.State)
end

-- 4. A burn that kills during a finish that would not have: the finish still owns the outcome, and its finisher.
do
	local now = 400
	local finisher, foe = setup(now, 1000, 0)
	local events = {}
	finish(finisher, foe, now, events)
	foe.ActiveHP = 3 -- what the finish left, low enough for the burn to end it inside the window
	foe.BurnRate, foe.BurnUntil, foe.BurnSource = 40, now + 4, BURNER
	run(foe, now, WINDOW + 0.3, events)
	local list = kos(events)
	check("one KO when the burn ends a finished foe", #list == 1, #list)
	check("credited to the finisher whose finish it was", list[1] and list[1].Source == FINISHER, list[1] and list[1].Source)
end

-- 4. Kill outright (creator, 15 Dec 2026): a finish on an ordinary foe kills it whatever its health; a boss keeps the
-- MaxHP fraction (today's 40% left at full health). The server passes `lethal` for an entity spawned Ordinary.
do
	local now = 400
	local finisher, foe = setup(now, 0, 0)
	foe.ActiveHP = foe.MaxHP
	local events = {}
	Combat.addPosture(foe, Combat.maxPosture(foe) + 1, now, events, FINISHER)
	Combat.executeDeathblow(finisher, foe, now, events, true)
	check("ordinary foe at full health: the finish takes it to 0", foe.ActiveHP <= 0, foe.ActiveHP)
	run(foe, now, WINDOW + 0.3, events)
	local list = kos(events)
	check("ordinary foe at full health: it ends KO'd, credited to the finisher", foe.State == "KO" and #list == 1 and list[1].Source == FINISHER, foe.State)
end
do
	local now = 500
	local finisher, boss = setup(now, 0, 0)
	boss.ActiveHP = boss.MaxHP
	local events = {}
	Combat.addPosture(boss, Combat.maxPosture(boss) + 1, now, events, FINISHER)
	Combat.executeDeathblow(finisher, boss, now, events, false)
	check("boss at full health: the finish leaves 40% as before", math.abs(boss.ActiveHP - boss.MaxHP * (1 - Settings.Deathblow.DamageFraction)) < 1e-6, boss.ActiveHP)
	run(boss, now, WINDOW + 0.3, events)
	check("boss at full health: it rises from the finish, no KO", boss.State ~= "KO" and #kos(events) == 0, boss.State)
end
do -- wiring: who counts as ordinary
	local fs = require("@lune/fs")
	local cs = fs.readFile("src/server/CharacterService.luau")
	local ai = fs.readFile("src/server/Services/AIService.luau")
	check("the server's finish passes lethal only for an Ordinary victim",
		string.find(cs, "Combat.executeDeathblow(f, victim.Fighter, now, frameEvents, victim.Ordinary == true)", 1, true) ~= nil)
	check("SpawnEnemy marks Ordinary only when its spec asks", string.find(cs, "e.Ordinary = spec.Ordinary == true", 1, true) ~= nil)
	local _, marks = string.gsub(ai, "Ordinary = ", "")
	local _, unrewarded = string.gsub(ai, "Ordinary = %(mob :: any%)%.Reward == nil", "")
	check("only SpawnMob and the Studio trial ask, each for a mob with no one-time Reward (bosses and the Twins' partner never do)",
		marks == 2 and unrewarded == 2, marks)
	local World = require("../src/shared/WorldDefinitions")
	local excluded = {}
	for id, mob in World.Mobs do if (mob :: any).Reward ~= nil then table.insert(excluded, id) end end
	table.sort(excluded)
	check("minibosses kept on the old rule: the Bell Warden and the three guard captains",
		table.concat(excluded, ",") == "DeserterQuartermaster,GraveRobberCaptain,HollowBellWarden,TollCaptain", table.concat(excluded, ","))
end

print(string.format("finisher credit: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("finisher credit checks failed")
end

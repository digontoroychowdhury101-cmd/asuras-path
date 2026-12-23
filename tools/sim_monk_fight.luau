--!nonstrict
-- Report, not a test: one tactic at a time against the Oath-Bound Monk, old and new, offline (tools/foe_sim.luau).
--     LUNE_COMPAT_VERBOSE=1 python3 tools/lune_compat.py tools/sim_monk_fight.luau
local fs = require("@lune/fs")
local Sim = require("./foe_sim")
local Players = require("./foe_players")
local SOURCE = fs.readFile("src/server/Services/AIService.luau")
local FIGHTS = 40

local function run(name, new, count)
	local wins, seconds, lost, foeLeft, clean, unwarned, rear = 0, 0, 0, 0, 0, 0, 0
	local moves = {}
	for seed = 1, FIGHTS do
		local r = Sim.fight({ Source = SOURCE, New = new, Count = count, Seed = seed, Seconds = 90, Policy = Players.make(name, Sim, seed) })
		if r.Won then wins += 1; seconds += r.Time end
		lost += 100 - r.Health
		foeLeft += r.FoeHealth
		unwarned += r.Unwarned
		rear += r.Rear
		clean += (r.FoeOutcomes.Hit or 0) + (r.FoeOutcomes.CounterHit or 0) + (r.FoeOutcomes.GuardBroken or 0) + (r.FoeOutcomes.KO or 0)
		for id, n in r.Moves do moves[id] = (moves[id] or 0) + n end
	end
	local list = {}
	for id, n in moves do table.insert(list, string.format("%s %.1f", string.gsub(id, "Unarmed_", ""), n / FIGHTS)) end
	table.sort(list)
	print(string.format("%-17s win %3.0f%%  time %5.1f  hp lost %5.1f  foe left %5.1f  hits taken %4.1f  unwarned %.1f rear %.1f | %s", name, wins * 100 / FIGHTS,
		if wins > 0 then seconds / wins else 0, lost / FIGHTS, foeLeft / FIGHTS, clean / FIGHTS, unwarned / FIGHTS, rear / FIGHTS, table.concat(list, ", ")))
end
for _, new in (if Sim.Tactics then { false, true } else { false }) do
	for count = 1, 2 do
		print(string.format("== %s Monk x%d, %d fights each", if new then "NEW" else "OLD", count, FIGHTS))
		for _, name in Players.Lazy do run(name, new, count) end
		for _, name in Players.Readers do run(name, new, count) end
	end
end
print("sim done")

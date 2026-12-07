--!strict
-- C11 (8 Dec 2026, provisional until the creator rules): the ending asks for every live sovereign, one whose
-- encounter this build enables. EndingRules reads WorldDefinitions in the place; the boss table marks the rest
-- Inactive (Overworld's reserved sites). A sovereign joins the count the build its encounter goes live, and story
-- flags never stand in for a defeat. Loaded offline with no place to read, all six count.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local World = require("../src/shared/WorldDefinitions")

local passed, failed = 0, 0
local function check(name: string, ok: any)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local source = fs.readFile("src/shared/EndingRules.luau")
local V3 = { new = function(x, y, z) return { X = x, Y = y, Z = z } end }
-- In the place: script.Parent holds WorldDefinitions. `bosses` stands in for its boss table.
local function inPlace(bosses: { [string]: any }): any
	return luau.load(source, { debugName = "EndingRules", environment = {
		Vector3 = V3, script = { Parent = { WorldDefinitions = { Bosses = bosses } } }, require = function(m) return m end } })()
end
local function all(ids: { string }): { [string]: boolean }
	local set = {}
	for _, id in ids do set[id] = true end
	return set
end
local function without(ids: { string }, gone: string): { [string]: boolean }
	local set = all(ids)
	set[gone] = nil
	return set
end

-- This build: the live list is exactly the sovereigns WorldDefinitions leaves active.
local Ending = inPlace(World.Bosses)
local expected = {}
for _, id in Ending.Sovereigns do
	local boss = World.Bosses[id]
	if boss and not boss.Inactive then table.insert(expected, id) end
end
check("the live list is the active sovereigns, in roster order", table.concat(Ending.Live, ",") == table.concat(expected, ","))
check("Shen is live (the lake boss)", table.find(Ending.Live, "GrandmasterShen") ~= nil)
check("the Twin Sentinels are live (their court)", table.find(Ending.Live, "TwinSentinels") ~= nil)
for _, id in Ending.Sovereigns do
	local boss = World.Bosses[id]
	if boss and boss.Inactive then
		check(id .. " is inactive and does not hold the ending", table.find(Ending.Live, id) == nil)
	end
end
print(string.format("live sovereigns this build: %d of %d (%s)", #Ending.Live, #Ending.Sovereigns, table.concat(Ending.Live, ", ")))

-- Every live sovereign at rest opens the ending; any one missing keeps the Emissary bound.
check("all live sovereigns at rest: Release", Ending.stage(all(Ending.Live), {}) == "Release")
for _, id in Ending.Live do
	check("without " .. id .. ": Bound", Ending.stage(without(Ending.Live, id), {}) == "Bound")
end
check("no flags: Bound", Ending.stage(nil, nil) == "Bound")
check("rested counts only live sovereigns", Ending.rested(all(Ending.Sovereigns)) == #Ending.Live)
local ok = Ending.decide({}, Ending.stage(all(Ending.Live), {}), "Cross", false)
check("the crossing can be chosen once the live sovereigns rest", ok == true)

-- A sovereign enabled later joins the count: with the Titan's encounter live, the same flags are Bound again.
local later = table.clone(World.Bosses)
later.SlumberingTitan = table.clone(World.Bosses.SlumberingTitan)
later.SlumberingTitan.Inactive = nil
local Later = inPlace(later)
check("an enabled Titan joins the live list", table.find(Later.Live, "SlumberingTitan") ~= nil)
local beforeTitan = without(Later.Live, "SlumberingTitan")
check("with the Titan live, the earlier set is Bound", Later.stage(beforeTitan, {}) == "Bound")
check("with the Titan at rest too, Release", Later.stage(all(Later.Live), {}) == "Release")
-- Story flags never stand in for a defeat: a crossing made before the Titan woke waits for the Titan, then returns.
check("an earlier crossing waits for a newly live sovereign", Later.stage(beforeTitan, { Crossed = true, Released = true }) == "Bound")
check("an earlier crossing returns once it rests", Later.stage(all(Later.Live), { Crossed = true, Released = true }) == "Crossed")
check("an earlier choice to remain returns once it rests", Later.stage(all(Later.Live), { Remained = true, Released = true }) == "Remained")

-- Offline (no place, as the other suites load it): all six count, as before C11.
local Offline = luau.load(source, { debugName = "EndingRules", environment = { Vector3 = V3 } })()
check("offline: all six count", #Offline.Live == 6)
check("offline: five of six is Bound", Offline.stage(without(Offline.Sovereigns, "AzureWyrm"), {}) == "Bound")
check("offline: six of six is Release", Offline.stage(all(Offline.Sovereigns), {}) == "Release")

-- A place with no live sovereign is a broken manifest, not an open ending.
local empty = {}
for _, id in Ending.Sovereigns do empty[id] = { Inactive = true } end
check("no live sovereign fails loudly", not pcall(inPlace, empty))

print(string.format("ending live: %d passed, %d failed", passed, failed))
if failed > 0 then error("ending live regression failed") end

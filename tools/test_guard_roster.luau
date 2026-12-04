--!nonstrict
-- The guard roster (expansion card M1-01, DESIGN.md 2.3): every planned mini-boss has a stable id, a known
-- region and archetype, one lesson unused by any other guard in its region, a reward flag the save accepts,
-- and one lore line. A row is Built exactly when WorldDefinitions has a foe of that id.
-- Run from the project root: work/bin/luau/luau tools/test_guard_roster.luau
local Roster = require("../src/shared/GuardRoster")
local World = require("../src/shared/WorldDefinitions")
local Overworld = require("../src/shared/Overworld")
local Store = require("../src/server/ProfileStore")
local Profiles = require("../src/shared/ProfileSchema")

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end

local FLAG_CAP = 512 -- ProfileStore MAX_WORLD_ENTRIES: the most flags world.minibosses may hold
local function identifier(value: any): boolean
	return type(value) == "string" and #value > 0 and #value <= 64 and string.match(value, "^[%w_]+$") ~= nil
end

local guards = Roster.Guards
check("the roster is a list", type(guards) == "table" and #guards > 0)

-- DESIGN.md 2.3 names 16 guards. Vesperhold stands inside Frostmere Heads (Snowfields), so that region holds six.
local perRegion: { [string]: number } = {}
for _, guard in guards do
	perRegion[guard.Region] = (perRegion[guard.Region] or 0) + 1
end
check("16 guards, as DESIGN.md 2.3 lists", #guards == 16, #guards)
for region, count in { Forest = 3, GoldenRavine = 2, AridBasin = 3, Snowfields = 6, MountainAscent = 2 } do
	check("guards in " .. region, perRegion[region] == count, perRegion[region])
end

local ids, flags = {}, {}
local lessonsByRegion: { [string]: { [string]: string } } = {}
for _, guard in guards do
	local name = tostring(guard.Id)
	check(name .. ": id is a valid identifier", identifier(guard.Id))
	check(name .. ": id is unique", ids[guard.Id] == nil)
	ids[guard.Id] = true
	check(name .. ": reward flag is a valid identifier", identifier(guard.Flag))
	check(name .. ": reward flag is unique", flags[guard.Flag] == nil)
	flags[guard.Flag] = true
	check(name .. ": region is an overworld region", Overworld.Regions[guard.Region] ~= nil and World.Regions[guard.Region] ~= nil, guard.Region)
	check(name .. ": archetype is known", Roster.Archetypes[guard.Archetype] ~= nil, guard.Archetype)
	check(name .. ": lesson is known", Roster.Lessons[guard.Lesson] ~= nil, guard.Lesson)
	check(name .. ": status is Built or Planned", guard.Status == "Built" or guard.Status == "Planned", guard.Status)
	check(name .. ": one lore line", type(guard.Lore) == "string" and #guard.Lore >= 20 and #guard.Lore <= 160
		and not string.find(guard.Lore, "\n", 1, true), guard.Lore)
	check(name .. ": a working description", type(guard.Description) == "string" and #guard.Description > 0)
	local taken = lessonsByRegion[guard.Region] or {}
	lessonsByRegion[guard.Region] = taken
	check(name .. ": lesson unused by another guard in " .. tostring(guard.Region), taken[guard.Lesson] == nil, taken[guard.Lesson])
	taken[guard.Lesson] = guard.Id
	-- Built means a foe of this id exists, with this reward flag; Planned means none exists yet.
	local mob = World.Mobs[guard.Id]
	if guard.Status == "Built" then
		check(name .. ": built guard has its foe row", mob ~= nil)
		check(name .. ": built guard's reward uses its flag", mob ~= nil and mob.Reward ~= nil and mob.Reward.Flag == guard.Flag)
	else
		check(name .. ": planned guard has no foe row yet", mob == nil)
	end
end

-- The guards the board's first cards build keep the ids, flags, regions and lessons those cards name.
local function find(id: string): any
	for _, guard in guards do
		if guard.Id == id then return guard end
	end
	return nil
end
local warden = find("HollowBellWarden")
check("the Hollow-Bell Warden is built", warden ~= nil and warden.Status == "Built" and warden.Region == "Forest")
for _, expected in {
	{ Id = "GraveRobberCaptain", Region = "AridBasin", Lesson = "Sweep", Status = "Built" }, -- M1-03 (built)
	{ Id = "TollCaptain", Region = "AridBasin", Lesson = "Thrust", Status = "Built" }, -- M1-04 (built)
	{ Id = "DeserterQuartermaster", Region = "MountainAscent", Lesson = "FastString", Status = "Built" }, -- M1-05 (built)
} do
	local guard = find(expected.Id)
	check(expected.Id .. " is on the roster as its card names it", guard ~= nil and guard.Flag == expected.Id
		and guard.Region == expected.Region and guard.Lesson == expected.Lesson and guard.Status == expected.Status, guard and guard.Status)
end

-- With the reward flags already in the game, every roster flag still fits world.minibosses.
local union: { [string]: boolean } = {}
for flag in flags do union[flag] = true end
for _, mob in World.Mobs do
	if mob.Reward then
		check(mob.Id .. ": existing reward flag is a guard's flag or apart from them", union[mob.Reward.Flag] == nil
			or (find(mob.Id) ~= nil and find(mob.Id).Flag == mob.Reward.Flag), mob.Reward.Flag)
		union[mob.Reward.Flag] = true
	end
end
local count = 0
for _ in union do count += 1 end
check("roster and existing flags stay under the cap", count <= FLAG_CAP, count)

-- The real save validator accepts a record holding every one of those flags.
local data: { [string]: any } = {}
local db = { UpdateAsync = function(_self: any, key: string, fn: (any) -> any): any
	local updated = fn(Store.Copy(data[key])); if updated then data[key] = Store.Copy(updated) end; return Store.Copy(updated)
end }
local store = Store.new(db, Profiles, { owner = "roster", now = function() return 1000 end, wait = function() end, attempts = 1, leaseSeconds = 180 })
assert(store:Load(41))
local souls = Store.Copy(store:Souls(41))
souls.world.minibosses = table.clone(union)
check("a save holding every guard flag validates", Store.ValidateSouls(souls))

print(string.format("guard roster: %d passed, %d failed", passed, failed))
if failed > 0 then error("guard roster regression failed") end

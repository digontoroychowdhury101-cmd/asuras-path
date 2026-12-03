-- Vow beads (expansion card M1-09; DESIGN.md section 8, decision D1). A Lune suite, so lune_compat --all runs it.
-- Every first defeat of a guard sets a world.minibosses flag; each flag is a bead. Every four beads give a step of
-- +6 maximum health and +3 posture, six steps at most. No save change: the count is read from the flags.
local Progression = require("../src/shared/ProgressionRules")
local Store = require("../src/server/ProfileStore")

local passed, failed = 0, 0
local function check(name: string, ok: any, detail: any?)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
	end
end

local fs = require("@lune/fs")
local function read(path: string): string
	return fs.readFile(path)
end

-- 1. The numbers live in one table, set by the creator on 3 Dec.
local beads = Progression.VowBeads
check("the bead numbers are one table", type(beads) == "table")
check("four beads to a step", beads and beads.PerStep == 4)
check("six steps at most", beads and beads.MaxSteps == 6)
check("+6 health a step", beads and beads.HealthPerStep == 6)
check("+3 posture a step", beads and beads.PosturePerStep == 3)

-- 2. Steps: beads divided by four, rounded down, up to the cap.
for _, case in { { 0, 0 }, { 3, 0 }, { 4, 1 }, { 8, 2 }, { 24, 6 }, { 40, 6 } } do
	local count, steps = case[1], case[2]
	check(count .. " beads give " .. steps .. " steps", Progression.vowSteps and Progression.vowSteps(count) == steps,
		Progression.vowSteps and Progression.vowSteps(count))
	local health, posture = 0, 0
	if Progression.vowBonus then
		health, posture = Progression.vowBonus(count)
	end
	check(count .. " beads give +" .. steps * 6 .. " health and +" .. steps * 3 .. " posture",
		health == steps * 6 and posture == steps * 3, tostring(health) .. "/" .. tostring(posture))
end

-- 3. The bonus is added where derived stats are computed, from the flags alone.
local function soulsWith(count: number)
	local souls = Store.DefaultSouls()
	local flags = souls.world.minibosses :: { [string]: boolean }
	for i = 1, count do
		flags["Guard" .. i] = true
	end
	return souls
end
local base = Store.DeriveStats(Store.DefaultSouls())
local function gain(count: number): (number, number)
	local stats = Store.DeriveStats(soulsWith(count))
	return stats.MaxHP - base.MaxHP, stats.PostureCapacity - base.PostureCapacity
end
do
	local h, p = gain(0)
	check("no beads: today's health and posture", h == 0 and p == 0)
	h, p = gain(3)
	check("three beads: nothing yet", h == 0 and p == 0, h .. "/" .. p)
	h, p = gain(4)
	check("four beads: one step", h == 6 and p == 3, h .. "/" .. p)
	h, p = gain(40)
	check("forty beads: the cap, +36 and +18", h == 36 and p == 18, h .. "/" .. p)
	local stats = Store.DeriveStats(soulsWith(8))
	for key, value in base :: any do
		if key ~= "MaxHP" and key ~= "PostureCapacity" then
			check("beads leave " .. key .. " alone", (stats :: any)[key] == value)
		end
	end
	local older = Store.DefaultSouls()
	older.world.minibosses = nil -- older records claimed none and may lack the field
	check("a record without the field derives today's stats", Store.DeriveStats(older).MaxHP == base.MaxHP)
end

-- 4. Ranked duels carry no bead bonus, the same way they carry no forge reinforcement.
local colosseum = read("src/server/Services/ColosseumService.luau")
local rankedAt = string.find(colosseum, "local function rankedStats", 1, true)
local ranked = if rankedAt then string.sub(colosseum, rankedAt, (string.find(colosseum, "\nend", rankedAt, true) or rankedAt)) else ""
check("ranked views drop the world, and with it the beads", string.find(ranked, "view.world = nil", 1, true) ~= nil)
do
	local view = table.clone(soulsWith(24)) :: any
	view.world = nil
	check("a ranked view of a 24-bead record has today's health", Store.DeriveStats(view).MaxHP == base.MaxHP)
end

-- 5. The server owns the count; no client script names the beads.
for _, path in { "src/client/Bootstrap.client.luau", "src/client/Controllers/TitleScreen.luau" } do
	local ok, text = pcall(read, path)
	check(path .. " sends nothing about beads", ok and not string.find(text, "VowBead", 1, true))
end

print(string.format("vow beads: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("vow bead checks failed")
end

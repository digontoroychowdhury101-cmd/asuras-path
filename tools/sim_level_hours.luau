--!strict
-- Run with: work/bin/luau/luau.exe tools/sim_level_hours.luau
-- Measures hours to reach character levels using the real ProgressionRules curve.
local Rules = require("../src/shared/ProgressionRules")

local ATTRIBUTE_BASE = 10 -- RPGProfile.luau:21, ProfileStore.luau:142
local ATTRIBUTE_MAX = 99 -- RPGProfile.luau:21,54; DialogueActions.luau:45,49

local maxedAttributes: { [string]: number } = {}
for _, name in Rules.Attributes do
	maxedAttributes[name] = ATTRIBUTE_MAX
end
local MAX_LEVEL = Rules.level(maxedAttributes)

type Profile = {
	name: string,
	rate: number,
	source: string,
}

-- Gross kill-faucet profiles from economy.md section 2 (no death loss or unimplemented repair).
local PROFILES: { Profile } = {
	{
		name = "Monks",
		rate = 40 * 45,
		source = "outputs/research/asuras-path-development/economy.md:35,114-115 (40 kills/hr x 45)",
	},
	{
		name = "Mixed",
		rate = 40 * 60.75,
		source = "outputs/research/asuras-path-development/economy.md:114-115,122 (40 kills/hr x 60.75)",
	},
	{
		name = "Swordsmen",
		rate = 40 * 80,
		source = "outputs/research/asuras-path-development/economy.md:35,114-115 (40 kills/hr x 80)",
	},
}

local TARGET_LEVELS = { 5, 10, 15, 20, 30, 40, 60, 80, MAX_LEVEL }
local TARGET_HOURS = { 1, 5, 10, 25, 50 }

local cumEssenceA: { number } = table.create(MAX_LEVEL, 0)
cumEssenceA[1] = 0
for level = 1, MAX_LEVEL - 1 do
	cumEssenceA[level + 1] = cumEssenceA[level] + Rules.levelCost(level)
end

local forgeCosts: { number } = table.create(Rules.MaxTier, 0)
local totalForgeCost = 0
for tier = 0, Rules.MaxTier - 1 do
	local cost = Rules.upgradeCost(tier)
	forgeCosts[tier + 1] = cost
	totalForgeCost += cost
end

-- Cross-check against economy.md:77 and :79 so any formula drift fails loudly.
assert(cumEssenceA[10] == 13849, "Expected cumulative level 1->10 cost 13849, got " .. cumEssenceA[10])
assert(totalForgeCost == 35666, "Expected cumulative forge +0->+10 cost 35666, got " .. totalForgeCost)

type Step = {
	kind: string,
	cost: number,
	levelAfter: number,
	tierAfter: number,
}

local cumEssenceB: { number } = table.create(MAX_LEVEL, 0)
local tierAtLevelB: { number } = table.create(MAX_LEVEL, 0)
local stepsB: { Step } = {}

do
	local level = 1
	local tier = 0
	local spent = 0
	cumEssenceB[1] = 0
	tierAtLevelB[1] = 0

	while level < MAX_LEVEL or tier < Rules.MaxTier do
		local canForge = tier < Rules.MaxTier
		local canLevel = level < MAX_LEVEL
		local nextForge = if canForge then forgeCosts[tier + 1] else math.huge
		local nextLevel = if canLevel then Rules.levelCost(level) else math.huge

		-- Under continuous earning from 0, the player hits whichever threshold is cheaper first;
		-- ties go to the forge tier so each weapon upgrade is bought as soon as affordable.
		if canForge and nextForge <= nextLevel then
			spent += nextForge
			tier += 1
			table.insert(stepsB, { kind = "forge", cost = nextForge, levelAfter = level, tierAfter = tier })
		else
			spent += nextLevel
			level += 1
			cumEssenceB[level] = spent
			tierAtLevelB[level] = tier
			table.insert(stepsB, { kind = "level", cost = nextLevel, levelAfter = level, tierAfter = tier })
		end
	end
end

local function levelAtHoursA(rate: number, hours: number): number
	local budget = rate * hours
	local level = 1
	while level < MAX_LEVEL and cumEssenceA[level + 1] <= budget do
		level += 1
	end
	return level
end

local function stateAtHoursB(rate: number, hours: number): (number, number)
	local remaining = rate * hours
	local level = 1
	local tier = 0
	for _, step in stepsB do
		if remaining < step.cost then
			break
		end
		remaining -= step.cost
		level = step.levelAfter
		tier = step.tierAfter
	end
	return level, tier
end

local function firstLevelTakingAtLeast(rate: number, minHours: number): (number?, number?)
	local threshold = rate * minHours
	for level = 1, MAX_LEVEL - 1 do
		local cost = Rules.levelCost(level)
		if cost >= threshold then
			return level + 1, cost / rate
		end
	end
	return nil, nil
end

local function fmtHours(hours: number): string
	if hours >= 1000 then
		return string.format("%.0fh", hours)
	elseif hours >= 100 then
		return string.format("%.1fh", hours)
	else
		return string.format("%.2fh", hours)
	end
end

print("Asura's Path level-hours simulation (ProgressionRules.levelCost / upgradeCost)")
print(string.format(
	"Attributes: %d (base %d, cap %d) -> max level %d",
	#Rules.Attributes,
	ATTRIBUTE_BASE,
	ATTRIBUTE_MAX,
	MAX_LEVEL
))
print(string.format(
	"Forge ladder (+0 to +%d): %d Essence (direct upgradeCost only; materials assumed from drops/bosses)",
	Rules.MaxTier,
	totalForgeCost
))
print("Starting Essence: 0 (excludes 500-Essence fresh profile grant and one-off lore/boss payouts).")
print("Scope note: Death loss (bloodstain loss) is out of scope.")
print("")
print("Income profiles (constant Essence/hour):")
for _, p in PROFILES do
	print(string.format("  %-10s %6.0f/hr  [%s]", p.name, p.rate, p.source))
end

print("")
print("Case (a): all Essence goes to levels.")
print("Case (b): forge ladder (+0 to +10) bought as soon as affordable (ties to forge), rest to levels.")
print("")
print("Table 1: Cumulative hours to reach level")
print(string.format(
	"%-5s | %11s | %11s | %-4s | %9s | %9s | %9s | %9s | %9s | %9s",
	"Level",
	"Essence (a)",
	"Essence (b)",
	"Tier",
	"Monk (a)",
	"Monk (b)",
	"Mix (a)",
	"Mix (b)",
	"Swd (a)",
	"Swd (b)"
))
print(string.rep("-", 109))
for _, lvl in TARGET_LEVELS do
	local essA = cumEssenceA[lvl]
	local essB = cumEssenceB[lvl]
	local tier = tierAtLevelB[lvl]
	print(string.format(
		"%-5d | %11d | %11d | +%-3d | %9s | %9s | %9s | %9s | %9s | %9s",
		lvl,
		essA,
		essB,
		tier,
		fmtHours(essA / PROFILES[1].rate),
		fmtHours(essB / PROFILES[1].rate),
		fmtHours(essA / PROFILES[2].rate),
		fmtHours(essB / PROFILES[2].rate),
		fmtHours(essA / PROFILES[3].rate),
		fmtHours(essB / PROFILES[3].rate)
	))
end

print("")
print("Table 2: Level reached at elapsed hours (Case b shows weapon tier reached)")
print(string.format(
	"%-5s | %9s | %11s | %9s | %11s | %9s | %11s",
	"Hours",
	"Monk (a)",
	"Monk (b)",
	"Mix (a)",
	"Mix (b)",
	"Swd (a)",
	"Swd (b)"
))
print(string.rep("-", 80))
for _, hrs in TARGET_HOURS do
	local mA = levelAtHoursA(PROFILES[1].rate, hrs)
	local mB, mT = stateAtHoursB(PROFILES[1].rate, hrs)
	local xA = levelAtHoursA(PROFILES[2].rate, hrs)
	local xB, xT = stateAtHoursB(PROFILES[2].rate, hrs)
	local sA = levelAtHoursA(PROFILES[3].rate, hrs)
	local sB, sT = stateAtHoursB(PROFILES[3].rate, hrs)
	print(string.format(
		"%-5d | %9d | %11s | %9d | %11s | %9d | %11s",
		hrs,
		mA,
		string.format("%d (+%d)", mB, mT),
		xA,
		string.format("%d (+%d)", xB, xT),
		sA,
		string.format("%d (+%d)", sB, sT)
	))
end

print("")
print("Table 3: Single-level pace thresholds (case a, first level whose step takes >= target hours)")
print(string.format(
	"%-10s | %12s | %14s | %14s | %14s",
	"Profile",
	">= 1 hr/lvl",
	">= 2 hrs/lvl",
	">= 5 hrs/lvl",
	"Lvl 445->446"
))
print(string.rep("-", 76))
local lastStepCost = Rules.levelCost(MAX_LEVEL - 1)
for _, p in PROFILES do
	local l1, h1 = firstLevelTakingAtLeast(p.rate, 1)
	local l2, h2 = firstLevelTakingAtLeast(p.rate, 2)
	local l5, h5 = firstLevelTakingAtLeast(p.rate, 5)
	print(string.format(
		"%-10s | L%-3d (%5.2fh) | L%-3d (%6.2fh) | L%-3d (%6.2fh) | %7.2fh (%d)",
		p.name,
		l1 or 0,
		h1 or 0,
		l2 or 0,
		h2 or 0,
		l5 or 0,
		h5 or 0,
		lastStepCost / p.rate,
		lastStepCost
	))
end

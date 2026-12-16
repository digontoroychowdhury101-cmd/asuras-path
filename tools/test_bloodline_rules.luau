--!nonstrict
-- Bloodline rolls (src/shared/BloodlineRules.luau, route B, switch OFF): odds totals, pity, duplicate and stale
-- requests, tokens, the power band, duels ignoring bloodlines, and old saves loading with an additive field.
-- Pure rules only; nothing here runs the server service or shows a roll screen.
local fs = require("@lune/fs")
local Rules = require("../src/shared/BloodlineRules")
local Schema = require("../src/shared/ProfileSchema")

local passed, failed = 0, 0
local function check(name: string, ok: any, detail: any?)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL  " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end
local function total(rows): number
	local cents = 0
	for _, row in rows do
		cents += math.floor(row.Chance * 100 + 0.5)
	end
	return cents
end
local function chanceOf(rows, rarity): number?
	for _, row in rows do
		if row.Rarity == rarity then
			return row.Chance
		end
	end
	return nil
end
local NO_LUCK = { 0, 0, 0 } -- the worst draw: the most common rarity every time, and always marked

-------------------------------------------------------------------------------------------------
-- A. Tables and the switch
-------------------------------------------------------------------------------------------------

check("A-01 the switch ships OFF", Rules.Config.Enabled == false)
check("A-02 everyone starts with a bloodline for now (one config value)", Rules.Config.StartChance == 1)
check("A-03 the reroll rule defaults to kept, switch at a shrine", Rules.Config.RerollRule == "Kept")
local counts = { Common = 0, Uncommon = 0, Rare = 0, Legendary = 0 }
local allDraft = true
for _, entry in Rules.Bloodlines do
	counts[entry.Rarity] += 1
	allDraft = allDraft and entry.Draft == true and string.find(entry.Name, "(draft)", 1, true) ~= nil
end
check("A-04 four commons, three uncommons, two rares, two legendaries", counts.Common == 4 and counts.Uncommon == 3 and counts.Rare == 2 and counts.Legendary == 2)
check("A-05 every bloodline name is marked draft, not canon", allDraft)
local lookDraft, lookPower = true, true
for _, entry in Rules.Looks do
	lookDraft = lookDraft and entry.Draft == true
	lookPower = lookPower and (entry :: any).Tilt == nil and (entry :: any).Gift == nil
end
check("A-06 looks are drafts too, and carry no tilt or gift (no power)", lookDraft and lookPower)
check("A-07 the table's chances are 70/24/5/1", Rules.Chance.Common == 70 and Rules.Chance.Uncommon == 24 and Rules.Chance.Rare == 5 and Rules.Chance.Legendary == 1)

-------------------------------------------------------------------------------------------------
-- B. Shown odds always total exactly 100%
-------------------------------------------------------------------------------------------------

do
	local s = Rules.default()
	for _, kind in { "Blood", "Look" } do
		check("B-01 " .. kind .. " odds total 100.00% before any roll", total(Rules.odds(s, kind)) == 10000, total(Rules.odds(s, kind)))
	end
	local rows = Rules.odds(s, "Blood")
	check("B-02 the shown table is 70/24/5/1", chanceOf(rows, "Common") == 70 and chanceOf(rows, "Uncommon") == 24 and chanceOf(rows, "Rare") == 5 and chanceOf(rows, "Legendary") == 1)
	check("B-03 each id's own chance is shown (Common 17.5% each)", rows[1].Each == 17.5, rows[1].Each)
	s.Blood.RarePity = Rules.Config.RarePity - 1
	rows = Rules.odds(s, "Blood")
	check("B-04 at the Rare pity count the screen shows only Rare or better, still 100%", chanceOf(rows, "Common") == nil and total(rows) == 10000
		and chanceOf(rows, "Rare") == 83.33 and chanceOf(rows, "Legendary") == 16.67, (chanceOf(rows, "Rare") or 0) .. "/" .. (chanceOf(rows, "Legendary") or 0))
	s.Blood.LegendaryPity = Rules.Config.LegendaryPity - 1
	rows = Rules.odds(s, "Blood")
	check("B-05 at the Legendary pity count it shows Legendary 100%", #rows == 1 and chanceOf(rows, "Legendary") == 100)
	local saved = Rules.Config.StartChance
	Rules.Config.StartChance = 0.3
	local first = Rules.odds(Rules.default(), "Blood")
	check("B-06 a lower starting chance adds an Unmarked row and still totals 100%", total(first) == 10000 and chanceOf(first, "Unmarked") == 70,
		chanceOf(first, "Unmarked"))
	check("B-07 the look roll never shows Unmarked", chanceOf(Rules.odds(Rules.default(), "Look"), "Unmarked") == nil)
	Rules.Config.StartChance = saved
end

-------------------------------------------------------------------------------------------------
-- C. Rolls: the free first roll, tokens, pity
-------------------------------------------------------------------------------------------------

do
	local s = Rules.default()
	local outcome, result = Rules.roll(s, "Blood", 1, NO_LUCK)
	check("C-01 the first bloodline roll is free and lands a bloodline", outcome == "Rolled" and Rules.Bloodlines[result] ~= nil and s.Rolled, outcome)
	check("C-02 it is worn and owned", s.Blood.Active == result and s.Blood.Owned[result] == true)
	outcome = Rules.roll(s, "Blood", 2, NO_LUCK)
	check("C-03 a second roll needs a token", outcome == "NoToken" and s.Blood.Serial == 1, outcome)
	check("C-04 the look roll needs its own token from the start", (Rules.roll(Rules.default(), "Look", 1, NO_LUCK)) == "NoToken")
	check("C-05 a sovereign's first kill pays one of each", Rules.grant(s, "Boss_SovereignWu") and s.Blood.Tokens == 1 and s.Look.Tokens == 1)
	check("C-06 and pays only once", not Rules.grant(s, "Boss_SovereignWu") and s.Blood.Tokens == 1)
	check("C-07 the Twins pay two (two souls)", Rules.grant(s, "Boss_TwinSentinels") and s.Blood.Tokens == 3 and s.Look.Tokens == 3)
	check("C-08 an unknown source pays nothing", not Rules.grant(s, "Boss_Nobody"))
	outcome = Rules.roll(s, "Blood", 2, NO_LUCK)
	check("C-09 a token buys a roll and is spent", outcome == "Rolled" and s.Blood.Tokens == 2)
	outcome = Rules.roll(s, "Look", 1, NO_LUCK)
	check("C-10 the look roll spends a look token, not a bloodline token", outcome == "Rolled" and s.Look.Tokens == 2 and s.Blood.Tokens == 2
		and Rules.Looks[s.Look.Active] ~= nil)
end

do
	-- Pity: with the worst luck every time, the 15th roll since a Rare-or-better is one, and the 80th a Legendary.
	local s = Rules.default()
	s.Rolled = true
	s.Blood.Tokens = Rules.Config.MaxTokens
	local firstRare, firstLegendary, rares = nil, nil, 0
	for n = 1, 90 do
		if s.Blood.Tokens == 0 then
			s.Blood.Tokens = Rules.Config.MaxTokens
		end
		local _, result = Rules.roll(s, "Blood", n, NO_LUCK)
		local rarity = Rules.Bloodlines[result].Rarity
		if (rarity == "Rare" or rarity == "Legendary") then
			rares += 1
			firstRare = firstRare or n
		end
		if rarity == "Legendary" then
			firstLegendary = firstLegendary or n
		end
	end
	check("C-11 the Rare pity count lands Rare-or-better on roll 15 with no luck", firstRare == 15, firstRare)
	check("C-12 and again every 15 rolls", rares >= 5, rares)
	check("C-13 the Legendary pity count lands one on roll 80", firstLegendary == 80, firstLegendary)
	check("C-14 a Legendary resets both counts", s.Blood.LegendaryPity < 15 and s.Blood.RarePity < 15)
end

do
	-- A fair draw follows the table.
	local s = Rules.default()
	s.Rolled = true
	local seen = { Common = 0, Uncommon = 0, Rare = 0, Legendary = 0 }
	local seed = 16122026 -- a seeded LCG (the test harness has no Random)
	local rng = { NextNumber = function(_)
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end }
	local N = 20000
	for n = 1, N do
		s.Blood.Tokens = 1
		s.Blood.RarePity, s.Blood.LegendaryPity = 0, 0 -- the table alone, pity out of the way
		local _, result = Rules.roll(s, "Blood", n, { rng:NextNumber(), rng:NextNumber(), rng:NextNumber() })
		seen[Rules.Bloodlines[result].Rarity] += 1
	end
	check("C-15 20,000 fair rolls land near 70/24/5/1", math.abs(seen.Common / N - 0.70) < 0.015 and math.abs(seen.Uncommon / N - 0.24) < 0.015
		and math.abs(seen.Rare / N - 0.05) < 0.008 and math.abs(seen.Legendary / N - 0.01) < 0.004,
		("%d/%d/%d/%d"):format(seen.Common, seen.Uncommon, seen.Rare, seen.Legendary))
end

do
	local saved = Rules.Config.StartChance
	Rules.Config.StartChance = 0.3
	local s = Rules.default()
	local outcome, result = Rules.roll(s, "Blood", 1, { 0, 0, 0.5 })
	check("C-16 with a 30% starting chance a high draw starts Unmarked", outcome == "Rolled" and result == Rules.Unmarked and s.Blood.Active == nil and s.Rolled)
	check("C-17 an Unmarked start saves cleanly", (Rules.validate(s)))
	Rules.Config.StartChance = saved
end

-------------------------------------------------------------------------------------------------
-- D. Duplicate and stale requests
-------------------------------------------------------------------------------------------------

do
	local s = Rules.default()
	Rules.grant(s, "Boss_AzureWyrm")
	local _, first = Rules.roll(s, "Blood", 1, { 0.99, 0.99, 0 })
	local outcome, again = Rules.roll(s, "Blood", 1, { 0, 0, 0 })
	check("D-01 the same request twice replays the saved result", outcome == "Duplicate" and again == first, outcome)
	check("D-02 and spends nothing more", s.Blood.Serial == 1 and s.Blood.Tokens == 1)
	check("D-03 a request from the past is refused", (Rules.roll(s, "Blood", 0, NO_LUCK)) == "Stale")
	check("D-04 a request that skips ahead is refused", (Rules.roll(s, "Blood", 5, NO_LUCK)) == "Stale" and s.Blood.Tokens == 1)
	check("D-05 the next serial rolls", (Rules.roll(s, "Blood", 2, NO_LUCK)) == "Rolled" and s.Blood.Tokens == 0)
end

-------------------------------------------------------------------------------------------------
-- E. Reroll rule
-------------------------------------------------------------------------------------------------

do
	local s = Rules.default()
	Rules.grant(s, "Boss_AzureWyrm")
	local _, a = Rules.roll(s, "Blood", 1, { 0, 0, 0 })
	local _, b = Rules.roll(s, "Blood", 2, { 0, 0.5, 0 })
	check("E-01 kept: both bloodlines stay owned, the newest is worn", s.Blood.Owned[a] and s.Blood.Owned[b] and s.Blood.Active == b and a ~= b, a .. "," .. b)
	check("E-02 kept: an owned one can be worn again", Rules.switch(s, "Blood", a) and s.Blood.Active == a)
	check("E-03 an unowned one cannot", not Rules.switch(s, "Blood", "Stormcrowned"))
	Rules.Config.RerollRule = "Replace"
	local r = Rules.default()
	Rules.grant(r, "Boss_AzureWyrm")
	local _, c = Rules.roll(r, "Blood", 1, { 0, 0, 0 })
	local _, d = Rules.roll(r, "Blood", 2, { 0, 0.5, 0 })
	check("E-04 replace: the reroll replaces the old bloodline", not r.Blood.Owned[c] and r.Blood.Owned[d] and r.Blood.Active == d)
	check("E-05 replace: no switching back", not Rules.switch(r, "Blood", c))
	Rules.Config.RerollRule = "Kept"
end

-------------------------------------------------------------------------------------------------
-- F. The power band and duels
-------------------------------------------------------------------------------------------------

do
	local low, high = math.huge, -math.huge
	for id in Rules.Bloodlines do
		local p = Rules.power(id)
		low, high = math.min(low, p), math.max(high, p)
		check("F-01 " .. id .. " sits inside the power band", p >= Rules.Config.PowerBand.Min - 1e-9 and p <= Rules.Config.PowerBand.Max + 1e-9, p)
	end
	check("F-02 the strongest and weakest are within two points of each other", high - low <= 0.02 + 1e-9, high - low)
	local stats = { MaxHP = 100, MaxStamina = 100, PostureCapacity = 100, SpellScale = 1, StrengthScale = 1 }
	local s = Rules.default()
	Rules.roll(s, "Blood", 1, NO_LUCK)
	check("F-03 while the switch is off, a bloodline changes no stat", Rules.apply(stats, s, false) == stats)
	Rules.Config.Enabled = true
	local tilted = Rules.apply(stats, s, false)
	local changed = false
	for key, value in stats do
		changed = changed or tilted[key] ~= value
	end
	check("F-04 switched on, outside a duel, the tilt applies", changed and tilted ~= stats)
	check("F-05 in a duel (ranked or casual) the stats are untouched", Rules.apply(stats, s, true) == stats)
	check("F-06 the input is never mutated", stats.MaxHP == 100 and stats.MaxStamina == 100 and stats.PostureCapacity == 100)
	check("F-07 an unrolled save changes nothing", Rules.apply(stats, Rules.default(), false) == stats)
	Rules.Config.Enabled = false
	local source = fs.readFile("src/server/CharacterService.luau")
	check("F-08 the server passes the duel to the tilt", string.find(source, "Bloodline.apply(stats, if profile then profile.bloodline else nil, e.Duel ~= nil)", 1, true) ~= nil)
	check("F-09 a duel's start and end re-read the stats", string.find(source, "refreshBloodline(e, true) -- no bloodline in a duel", 1, true) ~= nil
		and string.find(source, "refreshBloodline(e, false)", 1, true) ~= nil)
	local service = fs.readFile("src/server/BloodlineService.luau")
	check("F-10 the service decides inside the save transaction", string.find(service, "Persistence.Transaction(id, function(p: any)\n\t\toutcome, result = Rules.roll(", 1, true) ~= nil)
	check("F-11 nothing sells a roll: no product, pass or prompt in the service", string.find(service, "MarketplaceService", 1, true) == nil
		and string.find(service, "Prompt", 1, true) == nil and string.find(service, "ProcessReceipt", 1, true) == nil)
end

-------------------------------------------------------------------------------------------------
-- G. Saves: additive field, schema v4 stays loadable
-------------------------------------------------------------------------------------------------

do
	local old = Schema.Default(1)
	old.bloodline = nil -- a v4 save written before bloodlines existed
	local migrated = Schema.Migrate(old, 1)
	check("G-01 an old v4 save loads and validates", migrated.schemaVersion == 4 and (Schema.Validate(migrated)))
	check("G-02 it gets an unrolled bloodline record", migrated.bloodline ~= nil and migrated.bloodline.Rolled == false and migrated.bloodline.Blood.Active == nil)
	local s = migrated.bloodline
	Rules.grant(s, "Boss_SovereignWu")
	Rules.roll(s, "Blood", 1, NO_LUCK)
	local again = Schema.Migrate(migrated, 1)
	check("G-03 a rolled record survives a save and load unchanged", again.bloodline.Blood.Active == s.Blood.Active and again.bloodline.Blood.Tokens == 1
		and again.bloodline.Grants.Boss_SovereignWu == true and again.bloodline.Blood.Serial == 1)
	migrated.bloodline.Blood.Owned.NotABloodline = true
	check("G-04 a corrupt record fails validation", not (Schema.Validate(migrated)))
	local repaired = Schema.Migrate(migrated, 1)
	check("G-05 and a load drops what it cannot read, keeping the rest", repaired.bloodline.Blood.Owned.NotABloodline == nil
		and repaired.bloodline.Blood.Active == s.Blood.Active and (Schema.Validate(repaired)))
	check("G-06 a new save starts unrolled", Schema.Default(2).bloodline.Rolled == false)
end

print(("bloodline rules: %d passed, %d failed"):format(passed, failed))
if failed > 0 then
	error("test_bloodline_rules failed")
end

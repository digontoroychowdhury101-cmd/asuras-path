--!nonstrict
-- Bloodline rolls (src/shared/BloodlineRules.luau, looks only since 19 Dec, switch OFF): the look table, odds totals,
-- pity, no duplicate outcomes, duplicate and stale requests, tokens, no power anywhere, the PolicyService gate, the
-- tone-down setting, and old saves loading. Pure rules and source checks; nothing runs the server or a roll screen.
local fs = require("@lune/fs")
local Rules = require("../src/shared/BloodlineRules")
local Schema = require("../src/shared/ProfileSchema")
local Effects = require("../src/shared/EffectsPreference")
local Protocol = require("../src/infrastructure/IntentProtocol")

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
local function own(s, rarity)
	for id, entry in Rules.Bloodlines do
		if entry.Rarity == rarity then
			s.Blood.Owned[id] = true
		end
	end
end

-------------------------------------------------------------------------------------------------
-- A. The look table and the switch
-------------------------------------------------------------------------------------------------

check("A-01 the switch ships OFF", Rules.Config.Enabled == false)
check("A-02 everyone starts with a bloodline for now (one config value)", Rules.Config.StartChance == 1)
local counts = { Common = 0, Uncommon = 0, Rare = 0, Legendary = 0 }
local allDraft, looksOnly, attachOk, triggerOk, finisherRare = true, true, true, true, true
local R15 = { Head = true, UpperTorso = true, LowerTorso = true, LeftUpperArm = true, RightUpperArm = true, LeftLowerArm = true,
	RightLowerArm = true, LeftHand = true, RightHand = true }
local TRIGGERS = { Deflect = true, Dash = true, Heavy = true, Cast = true, QiFull = true, Finisher = true }
for id, entry in Rules.Bloodlines do
	counts[entry.Rarity] += 1
	allDraft = allDraft and entry.Draft == true and string.find(entry.Name, "(draft)", 1, true) ~= nil
	looksOnly = looksOnly and entry.Tilt == nil and entry.Gift == nil and entry.Land == nil
	attachOk = attachOk and #entry.Attach > 0
	for _, part in entry.Attach do
		attachOk = attachOk and R15[part] == true
	end
	triggerOk = triggerOk and TRIGGERS[entry.Trigger] == true
	finisherRare = finisherRare and ((entry.Trigger == "Finisher") == (entry.Rarity == "Rare" or entry.Rarity == "Legendary"))
end
check("A-03 four commons, three uncommons, two rares, two legendaries", counts.Common == 4 and counts.Uncommon == 3 and counts.Rare == 2 and counts.Legendary == 2)
check("A-04 every bloodline name is marked draft, not canon", allDraft)
check("A-05 looks only: no bloodline carries a tilt, gift or land", looksOnly)
check("A-06 every look sits on named R15 parts", attachOk)
check("A-07 every look wakes on a known move", triggerOk)
check("A-08 the finisher wakes only Rare and Legendary looks", finisherRare)
check("A-09 the table's chances are 70/24/5/1", Rules.Chance.Common == 70 and Rules.Chance.Uncommon == 24 and Rules.Chance.Rare == 5 and Rules.Chance.Legendary == 1)
check("A-10 no separate look roll, no power functions", Rules.Looks == nil and Rules.power == nil and Rules.apply == nil and Rules.Config.PowerBand == nil)

-------------------------------------------------------------------------------------------------
-- B. Shown odds always total exactly 100%
-------------------------------------------------------------------------------------------------

do
	local s = Rules.default()
	check("B-01 odds total 100.00% before any roll", total(Rules.odds(s)) == 10000, total(Rules.odds(s)))
	local rows = Rules.odds(s)
	check("B-02 the shown table is 70/24/5/1", chanceOf(rows, "Common") == 70 and chanceOf(rows, "Uncommon") == 24 and chanceOf(rows, "Rare") == 5 and chanceOf(rows, "Legendary") == 1)
	check("B-03 each id's own chance is shown (Common 17.5% each)", rows[1].Each == 17.5, rows[1].Each)
	s.Blood.RarePity = Rules.Config.RarePity - 1
	rows = Rules.odds(s)
	check("B-04 at the Rare pity count the screen shows only Rare or better, still 100%", chanceOf(rows, "Common") == nil and total(rows) == 10000
		and chanceOf(rows, "Rare") == 83.33 and chanceOf(rows, "Legendary") == 16.67, (chanceOf(rows, "Rare") or 0) .. "/" .. (chanceOf(rows, "Legendary") or 0))
	s.Blood.LegendaryPity = Rules.Config.LegendaryPity - 1
	rows = Rules.odds(s)
	check("B-05 at the Legendary pity count it shows Legendary 100%", #rows == 1 and chanceOf(rows, "Legendary") == 100)
	local saved = Rules.Config.StartChance
	Rules.Config.StartChance = 0.3
	local first = Rules.odds(Rules.default())
	check("B-06 a lower starting chance adds an Unmarked row and still totals 100%", total(first) == 10000 and chanceOf(first, "Unmarked") == 70,
		chanceOf(first, "Unmarked"))
	Rules.Config.StartChance = saved
end

-------------------------------------------------------------------------------------------------
-- C. Rolls: the free first roll, tokens, pity
-------------------------------------------------------------------------------------------------

do
	local s = Rules.default()
	local outcome, result = Rules.roll(s, 1, NO_LUCK)
	check("C-01 the first roll is free and lands a bloodline", outcome == "Rolled" and Rules.Bloodlines[result] ~= nil and s.Rolled, outcome)
	check("C-02 it is worn and owned", s.Blood.Active == result and s.Blood.Owned[result] == true)
	outcome = Rules.roll(s, 2, NO_LUCK)
	check("C-03 a second roll needs a token", outcome == "NoToken" and s.Blood.Serial == 1, outcome)
	check("C-04 a sovereign's first kill pays one token", Rules.grant(s, "Boss_SovereignWu") and s.Blood.Tokens == 1)
	check("C-05 and pays only once", not Rules.grant(s, "Boss_SovereignWu") and s.Blood.Tokens == 1)
	check("C-06 the Twins pay two (two souls)", Rules.grant(s, "Boss_TwinSentinels") and s.Blood.Tokens == 3)
	check("C-07 a named underling pays one", Rules.grant(s, "Miniboss_TollCaptain") and s.Blood.Tokens == 4)
	check("C-08 an unknown source pays nothing", not Rules.grant(s, "Boss_Nobody"))
	outcome = Rules.roll(s, 2, NO_LUCK)
	check("C-09 a token buys a roll and is spent", outcome == "Rolled" and s.Blood.Tokens == 3)
end

do
	-- Pity: with the worst luck every time (and owned looks cleared so the table stays whole), the 15th roll since a
	-- Rare-or-better is one, and the 80th a Legendary.
	local s = Rules.default()
	s.Rolled = true
	local firstRare, firstLegendary, rares = nil, nil, 0
	for n = 1, 90 do
		s.Blood.Tokens, s.Blood.Owned = 1, {}
		local _, result = Rules.roll(s, n, NO_LUCK)
		local rarity = Rules.Bloodlines[result].Rarity
		if (rarity == "Rare" or rarity == "Legendary") then
			rares += 1
			firstRare = firstRare or n
		end
		if rarity == "Legendary" then
			firstLegendary = firstLegendary or n
		end
	end
	check("C-10 the Rare pity count lands Rare-or-better on roll 15 with no luck", firstRare == 15, firstRare)
	check("C-11 and again every 15 rolls", rares >= 5, rares)
	check("C-12 the Legendary pity count lands one on roll 80", firstLegendary == 80, firstLegendary)
	check("C-13 a Legendary resets both counts", s.Blood.LegendaryPity < 15 and s.Blood.RarePity < 15)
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
		s.Blood.Tokens, s.Blood.Owned = 1, {}
		s.Blood.RarePity, s.Blood.LegendaryPity = 0, 0 -- the table alone, pity out of the way
		local _, result = Rules.roll(s, n, { rng:NextNumber(), rng:NextNumber(), rng:NextNumber() })
		seen[Rules.Bloodlines[result].Rarity] += 1
	end
	check("C-14 20,000 fair rolls land near 70/24/5/1", math.abs(seen.Common / N - 0.70) < 0.015 and math.abs(seen.Uncommon / N - 0.24) < 0.015
		and math.abs(seen.Rare / N - 0.05) < 0.008 and math.abs(seen.Legendary / N - 0.01) < 0.004,
		("%d/%d/%d/%d"):format(seen.Common, seen.Uncommon, seen.Rare, seen.Legendary))
end

do
	local saved = Rules.Config.StartChance
	Rules.Config.StartChance = 0.3
	local s = Rules.default()
	local outcome, result = Rules.roll(s, 1, { 0, 0, 0.5 })
	check("C-15 with a 30% starting chance a high draw starts Unmarked", outcome == "Rolled" and result == Rules.Unmarked and s.Blood.Active == nil and s.Rolled)
	check("C-16 an Unmarked start saves cleanly", (Rules.validate(s)))
	Rules.Config.StartChance = saved
end

-------------------------------------------------------------------------------------------------
-- D. Every roll gives something new (Roblox: every purchase must give a non-zero benefit)
-------------------------------------------------------------------------------------------------

do
	local s = Rules.default()
	s.Blood.Tokens = 20
	local seen, n = {}, 0
	for serial = 1, 11 do
		local outcome, result = Rules.roll(s, serial, NO_LUCK)
		if outcome == "Rolled" and result and not seen[result] then
			seen[result], n = true, n + 1
		end
	end
	check("D-01 eleven rolls land all eleven bloodlines, no repeat", n == 11, n)
	local tokens = s.Blood.Tokens
	check("D-02 with everything owned a roll is refused and spends nothing", (Rules.roll(s, 12, NO_LUCK)) == "AllOwned" and s.Blood.Tokens == tokens and s.Blood.Serial == 11)
	check("D-03 and the screen shows nothing to roll for", #Rules.odds(s) == 0)
	local p = Rules.default()
	p.Rolled = true
	own(p, "Common")
	local rows = Rules.odds(p)
	check("D-04 owning every Common removes the row and rescales to 100%", chanceOf(rows, "Common") == nil and total(rows) == 10000
		and chanceOf(rows, "Uncommon") == 80, chanceOf(rows, "Uncommon"))
	own(p, "Legendary")
	p.Blood.LegendaryPity = Rules.Config.LegendaryPity - 1
	rows = Rules.odds(p)
	check("D-05 Legendary pity with every Legendary owned falls to the Rare row", #rows == 1 and chanceOf(rows, "Rare") == 100)
	p.Blood.Tokens = 1
	local _, got = Rules.roll(p, 1, NO_LUCK)
	check("D-06 and the roll lands an unowned Rare", got ~= nil and Rules.Bloodlines[got].Rarity == "Rare")
	local u = Rules.default()
	u.Blood.Owned.Bellsworn = true
	local urows = Rules.odds(u)
	check("D-07 the shown per-id chance follows what is left (one Legendary left: 1% each)", chanceOf(urows, "Legendary") == 1 and urows[4].Each == 1, urows[4].Each)
end

-------------------------------------------------------------------------------------------------
-- E. Duplicate and stale requests, switching
-------------------------------------------------------------------------------------------------

do
	local s = Rules.default()
	Rules.grant(s, "Boss_AzureWyrm")
	local _, first = Rules.roll(s, 1, { 0.99, 0.99, 0 })
	local outcome, again = Rules.roll(s, 1, { 0, 0, 0 })
	check("E-01 the same request twice replays the saved result", outcome == "Duplicate" and again == first, outcome)
	check("E-02 and spends nothing more", s.Blood.Serial == 1 and s.Blood.Tokens == 1)
	check("E-03 a request from the past is refused", (Rules.roll(s, 0, NO_LUCK)) == "Stale")
	check("E-04 a request that skips ahead is refused", (Rules.roll(s, 5, NO_LUCK)) == "Stale" and s.Blood.Tokens == 1)
	local _, second = Rules.roll(s, 2, NO_LUCK)
	check("E-05 the next serial rolls", s.Blood.Tokens == 0 and second ~= nil)
	check("E-06 both stay owned, the newest is worn", s.Blood.Owned[first] and s.Blood.Owned[second] and s.Blood.Active == second and first ~= second)
	check("E-07 an owned one can be worn again", Rules.switch(s, first) and s.Blood.Active == first)
	check("E-08 an unowned one cannot", not Rules.switch(s, if first == "Stormcrowned" or second == "Stormcrowned" then "Ironvein" else "Stormcrowned"))
end

-------------------------------------------------------------------------------------------------
-- F. No power, the gate, nothing sold
-------------------------------------------------------------------------------------------------

do
	local character = fs.readFile("src/server/CharacterService.luau")
	check("F-01 the fight server never reads a bloodline", string.find(character, "BloodlineRules", 1, true) == nil and string.find(character, "withBloodline", 1, true) == nil)
	local service = fs.readFile("src/server/BloodlineService.luau")
	check("F-02 the service decides inside the save transaction", string.find(service, "Persistence.Transaction(id, function(p: any)\n\t\toutcome, result = Rules.roll(", 1, true) ~= nil
		or string.find(service, "Persistence.Transaction(id, function(p: any)\r\n\t\toutcome, result = Rules.roll(", 1, true) ~= nil)
	check("F-03 a bought reroll is gated on PolicyService and fails closed", string.find(service, "pcall(PolicyService.GetPolicyInfoForPlayerAsync", 1, true) ~= nil
		and string.find(service, "policy.ArePaidRandomItemsRestricted == false", 1, true) ~= nil)
	check("F-04 nothing sells a roll yet: no product, pass or prompt in the service", string.find(service, "MarketplaceService", 1, true) == nil
		and string.find(service, "Prompt", 1, true) == nil and string.find(service, "ProcessReceipt", 1, true) == nil)
end

-------------------------------------------------------------------------------------------------
-- G. Saves: additive field, schema v4 stays loadable, the old look track dropped
-------------------------------------------------------------------------------------------------

do
	local old = Schema.Default(1)
	old.bloodline = nil -- a v4 save written before bloodlines existed
	local migrated = Schema.Migrate(old, 1)
	check("G-01 an old v4 save loads and validates", migrated.schemaVersion == 4 and (Schema.Validate(migrated)))
	check("G-02 it gets an unrolled bloodline record", migrated.bloodline ~= nil and migrated.bloodline.Rolled == false and migrated.bloodline.Blood.Active == nil)
	local s = migrated.bloodline
	Rules.grant(s, "Boss_SovereignWu")
	Rules.roll(s, 1, NO_LUCK)
	local again = Schema.Migrate(migrated, 1)
	check("G-03 a rolled record survives a save and load unchanged", again.bloodline.Blood.Active == s.Blood.Active and again.bloodline.Blood.Tokens == 1
		and again.bloodline.Grants.Boss_SovereignWu == true and again.bloodline.Blood.Serial == 1)
	migrated.bloodline.Blood.Owned.NotABloodline = true
	check("G-04 a corrupt record fails validation", not (Schema.Validate(migrated)))
	local repaired = Schema.Migrate(migrated, 1)
	check("G-05 and a load drops what it cannot read, keeping the rest", repaired.bloodline.Blood.Owned.NotABloodline == nil
		and repaired.bloodline.Blood.Active == s.Blood.Active and (Schema.Validate(repaired)))
	check("G-06 a new save starts unrolled", Schema.Default(2).bloodline.Rolled == false)
	local before = Rules.migrate({ Rolled = true, Grants = {}, Blood = { Owned = { Ironvein = true }, Active = "Ironvein", Tokens = 2, RarePity = 3,
		LegendaryPity = 3, Serial = 2, Last = "Ironvein" }, Look = { Owned = { EmberThread = true }, Active = "EmberThread", Tokens = 1 } })
	check("G-07 a 16-18 Dec record loads: the look track is dropped, the bloodline kept", before.Look == nil and before.Blood.Active == "Ironvein"
		and before.Blood.Tokens == 2 and (Rules.validate(before)))
end

-------------------------------------------------------------------------------------------------
-- H. The tone-down setting
-------------------------------------------------------------------------------------------------

do
	check("H-01 it defaults off", Effects.Default.ReducedOtherLooks == false and Effects.sanitize({}).ReducedOtherLooks == false)
	check("H-02 it survives sanitize", Effects.sanitize({ ReducedOtherLooks = true }).ReducedOtherLooks == true)
	local comfort = { ReducedEffects = false, ReducedMotion = false, ReducedFlashes = false, TextScale = 1 }
	check("H-03 saves from before it validate", Schema.ValidComfort(comfort))
	comfort.ReducedOtherLooks = true
	check("H-04 saves with it validate", Schema.ValidComfort(comfort) and Schema.ValidComfort(Schema.Default(3).settings.comfort))
	comfort.ReducedOtherLooks = 1
	check("H-05 a non-boolean is refused", not Schema.ValidComfort(comfort))
	local packet = { action = "SaveSettings", settings = { fov = 80, sensitivity = 1, leftHanded = false, comfort = { ReducedEffects = false, ReducedMotion = false, ReducedFlashes = false, TextScale = 1, ReducedOtherLooks = true } } }
	check("H-06 the settings intent accepts it", Protocol.Shop(packet))
	packet.settings.comfort.ReducedOtherLooks = "yes"
	check("H-07 and refuses a non-boolean", not Protocol.Shop(packet))
	local rows = fs.readFile("src/client/Controllers/ComfortSettings.luau")
	check("H-08 the row shows only while bloodlines are on", string.find(rows, "if (spec :: any).Bloodline and not Bloodline.Config.Enabled then continue end", 1, true) ~= nil)
end

print(("bloodline rules: %d passed, %d failed"):format(passed, failed))
if failed > 0 then
	error("test_bloodline_rules failed")
end

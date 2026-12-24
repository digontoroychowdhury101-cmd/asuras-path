--!nonstrict
-- StingerCues: every registered Stinger_* key has exactly one trigger or is listed as waiting on a signal; boss ids are
-- roster bosses, move ids are catalog moves, spells are real spells; StingerPlayer is started and listens to each signal.
-- Run from the project root: lune run tools/test_stinger_cues.luau
local fs = require("@lune/fs") -- a direct @lune import also puts this suite in lune_compat --all (verify_all)
local Cues = require("../src/shared/StingerCues")

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end

local triggers: { [string]: number } = {}
local function add(key: string) triggers[key] = (triggers[key] or 0) + 1 end
local roster = fs.readFile("src/shared/BossRoster.luau")
local catalog = fs.readFile("src/shared/BossAttackCatalog.luau")
local function isBoss(id: string) return roster:find('boss("' .. id .. '"', 1, true) ~= nil or roster:find("Bosses." .. id, 1, true) ~= nil end
for _, map in { Cues.Intro, Cues.Phase, Cues.Enrage } do
	for boss, key in map do check(boss .. " is a roster boss", isBoss(boss)); add(key) end
end
for boss, sig in Cues.Signature do
	check(boss .. " is a roster boss", isBoss(boss))
	add(sig.Key)
	for move, offset in sig.Moves do
		check(move .. " is a " .. boss .. " catalog move", catalog:find('move("' .. move .. '"', 1, true) ~= nil)
		check(move .. " offset is a time", type(offset) == "number" and offset >= 0)
	end
end
local spells = fs.readFile("src/simulation/SpellSchema.luau")
for spell, key in Cues.Ultimate do check(spell .. " is a spell", spells:find('spell("' .. spell .. '"', 1, true) ~= nil); add(key) end
for _, key in Cues.Own do add(key) end
for key, signal in Cues.Waiting do add(key); check(key .. " names the signal it waits on", type(signal) == "string" and #signal > 0) end

local registered = 0
for key in fs.readFile("src/shared/PresentationAssets.luau"):gmatch("[%s,](Stinger_[%w_]+)%s*=%s*\"rbxassetid://%d+\"") do
	registered += 1
	check(key .. " has exactly one trigger or waits on a signal", triggers[key] == 1)
	triggers[key] = nil
end
check("22 stingers registered", registered == 22)
for key in triggers do check(key .. " is a registered key", false) end
for key, lead in Cues.Lead do check(key .. " lead is a time", lead >= 0 and lead < 6) end

-- Timing: a Telegraph peaks on its landing (or impact) plus the move's offset; other moves and bosses play nothing.
local key, at = Cues.boss("Telegraph", "SovereignWu", { move = "StarlessSingularity", impact = 100 })
check("Singularity peaks on its collapse", key == "Stinger_Sig_Wu" and at == 104)
key, at = Cues.boss("Telegraph", "VenerableBaize", { move = "MeteorPounce", impact = 100, land = 101.2 })
check("a leap peaks on its landing", key == "Stinger_Sig_Baize" and at == 101.2)
check("a plain move has no stinger", Cues.boss("Telegraph", "GrandmasterShen", { move = "NotASignature", impact = 1 }) == nil)
check("a boss's move under another boss plays nothing", Cues.boss("Telegraph", "AzureWyrm", { move = "BloodWave", impact = 1 }) == nil)
key, at = Cues.boss("BossIntro", "TwinSentinels", {})
check("intro plays at once", key == "Stinger_Intro_Twins" and at == nil)
check("the Twins' phase is their enrage", Cues.boss("BossPhase", "TwinSentinels", {}) == nil and Cues.boss("BossEnrage", "TwinSentinels", {}) == "Stinger_Enrage_Twins")
check("a won fight plays the victory", Cues.boss("BossDefeated", "AzureWyrm", {}) == "Stinger_BossVictory")
check("a reset plays nothing", Cues.boss("BossReset", "AzureWyrm", { wipe = true }) == nil)

local player = fs.readFile("src/client/Controllers/StingerPlayer.luau")
for _, signal in { "SpellStartup", "SignatureFinisher", "MinibossReward", "Deathblow", "Telegraph", "Cues.boss" } do
	check("StingerPlayer listens to " .. signal, player:find(signal, 1, true) ~= nil)
end
local assets = fs.readFile("src/shared/PresentationAssets.luau")
for boss, keys in Cues.Preload do
	check(boss .. " preload is a roster boss", isBoss(boss))
	for _, key in keys do check(key .. " preload key is an uploaded sound", assets:find(key .. ' = "rbxassetid://', 1, true) ~= nil) end
end
-- A move of several blows: heard once each, whether or not the first warning names them all
do
	local function heard(cues: { any }): { number }
		local told, out = {}, {}
		for _, data in cues do for _, blow in Cues.blows(told, 5, data) do table.insert(out, if blow.First then blow.At else -blow.At) end end
		return out
	end
	local function same(a: { number }, b: { number }): boolean return table.concat(a, " ") == table.concat(b, " ") end
	local first = { impact = 10, pulse = 1, cuts = { 10, 10.5, 11 } }
	check("the first warning speaks for every cut; later ones add nothing", same(heard({ first, { impact = 10.5, pulse = 2 }, { impact = 11.05, pulse = 3 } }), { 10, -10.5, -11 }))
	check("without the list every warning speaks for itself", same(heard({ { impact = 10, pulse = 1 }, { impact = 10.5, pulse = 2 } }), { 10, -10.5 }))
	check("a player who came in the middle hears the rest", same(heard({ { impact = 10.5, pulse = 2 }, { impact = 11, pulse = 3 } }), { -10.5, -11 }))
	check("the next move is heard afresh", same(heard({ first, { impact = 14, pulse = 1 }, { impact = 14.5, pulse = 2 } }), { 10, -10.5, -11, 14, -14.5 }))
	check("a new move silences the last one's leftover stings", player:find("if casts[cue.Source] ~= cast then return end", 1, true) ~= nil)
	check("no time, no sound", #heard({ { pulse = 1 }, { impact = "x", pulse = 1 } }) == 0)
end
-- Hester's Soul Spears: one warning a spear, half a second before it arrives, never while it still hangs at her hand
do
	local A = Cues.Arrival.SoulSpears
	local catalog = fs.readFile("src/shared/BossAttackCatalog.luau")
	check("the spears' speed is the catalog's", catalog:find('move("SoulSpears", "Barrage", 140, 19, 1.25, { Count = 5, Speed = ' .. A.Speed .. ",", 1, true) ~= nil)
	local function fly(distance: number, spears: number): { number }
		local flight, told = {}, {}
		for tick = 0, 80 do
			local t = tick / 10
			for i = 1, spears do
				local gone = math.max(0, t - (i - 1) * 0.65) * A.Speed
				if gone < distance - A.Reach then
					local cue = Cues.arrives(flight, { move = "SoulSpears", attack = 7, index = i, state = "fly", x = gone, y = 0, z = 0 }, distance, 0, 0)
					if cue then table.insert(told, (distance - A.Reach - gone) / A.Speed) end
				end
			end
		end
		return told
	end
	local far, near = fly(60, 5), fly(12, 5)
	check("five spears, five warnings", #far == 5 and #near == 5)
	for i, lead in far do check("spear " .. i .. " is heard 0.4 to 0.5 s before it arrives", lead >= 0.39 and lead <= 0.51) end
	for i, lead in near do check("close to her, spear " .. i .. " is heard as it leaves her hand", lead > 0.1 and lead <= (12 - A.Reach) / A.Speed) end
	check("another move's bolt is silent", Cues.arrives({}, { move = "PrayerBeads", attack = 1, index = 1, state = "fly", x = 0, y = 0, z = 0 }, 1, 0, 0) == nil)
	check("the player hears only the spears meant for them", player:find("if data.target ~= own then return end", 1, true) ~= nil)
end
local P = Cues.Perilous
check("the perilous sting is an uploaded sound", assets:find(P.Key .. ' = "rbxassetid://', 1, true) ~= nil)
check("the perilous sting is fetched before the first fight", player:find("Audio.preload({ Cues.Perilous.Key })", 1, true) ~= nil)
check("a red cut is heard as long as its blow has not landed", player:find("if delay <= -p.Lead then continue end", 1, true) ~= nil)
check("the perilous sting leads the hit by about 0.5 s", P.Lead >= 0.4 and P.Lead <= 0.6)
check("the perilous duck is 6-8 dB for about 0.6 s", P.DuckDb >= 6 and P.DuckDb <= 8 and math.abs(P.Hold + P.Release - 0.6) <= 0.15)
check("StingerPlayer sounds every perilous pulse, not just the first", player:find('data.class == "Perilous"', 1, true) ~= nil and player:find("data.pulse == 1", 1, true) == nil)
check("later pulses get a lighter sting with no duck", Cues.PerilousLater ~= nil and Cues.PerilousLater.Key == P.Key and Cues.PerilousLater.Volume < P.Volume
	and player:find("Cues.PerilousLater", 1, true) ~= nil)
check("the sting is skipped when the attack was cancelled (AsuraTelegraph and AsuraBossAttack read at fire time)",
	player:find('GetAttribute("AsuraTelegraph")', 1, true) ~= nil and player:find('GetAttribute("AsuraBossAttack")', 1, true) ~= nil)
check("StingerPlayer ducks the score for it", player:find("BossMusic.duck(ui.BossScore, p.DuckDb, p.Hold, p.Release)", 1, true) ~= nil)
check("BossMusic.duck takes a release", fs.readFile("src/client/Controllers/BossMusic.luau"):find("TweenInfo.new(release or 0.03)", 1, true) ~= nil)
check("StingerPlayer fetches each boss's preload", player:find("Audio.preload(Cues.Preload[boss])", 1, true) ~= nil)
check("SpatialAudio has preload", fs.readFile("src/client/Controllers/SpatialAudio.luau"):find("function Audio.preload", 1, true) ~= nil)
check("Bootstrap starts the player", fs.readFile("src/client/Bootstrap.client.luau"):find("StingerPlayer.start(state, ui)", 1, true) ~= nil)

print(string.format("test_stinger_cues: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_stinger_cues failed") end

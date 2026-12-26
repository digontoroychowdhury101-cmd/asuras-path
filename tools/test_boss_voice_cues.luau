--!nonstrict
-- BossVoiceCues: every boss id is a real roster boss, keys follow the dialogue naming SpatialAudio uses, and pick resolves
-- qualifiers, random variants and the Twins' unison intro. It does not play anything: the ids arrive with the uploads.
-- Run from the project root: lune run tools/test_boss_voice_cues.luau
local fs = require("@lune/fs") -- a direct @lune import also puts this suite in lune_compat --all (verify_all)
local VoiceCues = require("../src/shared/BossVoiceCues")

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function same(a: { string }, b: { string }): boolean
	if #a ~= #b then return false end
	for i = 1, #a do if a[i] ~= b[i] then return false end end
	return true
end

local roster = fs.readFile("src/shared/BossRoster.luau")
local prefixes = { "Anselm_", "Voice_", "Cairn_", "Bulwark_", "Hester_", "Drust_", "Skarn_" }
for boss, rows in VoiceCues.Cues do
	check(boss .. " is a roster boss", roster:find('boss("' .. boss .. '"', 1, true) ~= nil or roster:find("Bosses." .. boss, 1, true) ~= nil)
	for beat, cue in rows do
		check(boss .. "." .. beat .. " has keys", #cue > 0)
		for _, key in ipairs(cue) do
			local ok = false
			for _, prefix in prefixes do if key:sub(1, #prefix) == prefix then ok = true end end
			check(key .. " is a voice or boss-vocal key", ok)
			check(key .. " is one word", not key:find("[%s:]"))
		end
	end
end

-- spoken lines are Voice_ keys, so SpatialAudio gives them the dialogue slot
for _, key in VoiceCues.pick("SlumberingTitan", "Intro") do check("Cairn's intro is dialogue", key:sub(1, 6) == "Voice_") end

-- qualifiers win, the plain beat is the fallback, unknown bosses and beats give nothing
check("Hester's phase-2 hit hisses", same(VoiceCues.pick("SovereignWu", "Hit", 2), { "Hester_HitHiss" }))
check("Hester's phase-1 hit falls back to the breath", same(VoiceCues.pick("SovereignWu", "Hit", 1), { "Hester_HitBreath" }))
check("Voss falling first speaks", same(VoiceCues.pick("TwinSentinels", "Fall", "Voss"), { "Voice_Voss_Fall" }))
check("the Bulwark falling first breathes out", same(VoiceCues.pick("TwinSentinels", "Fall", "Bulwark"), { "Bulwark_FurnaceOut" }))
-- The oath is spoken inside its scene. Where the words start and end in each recording (dec19v/index.html, and its level every 0.1 s).
do
	local Handoff, Oath = require("../src/shared/BossHandoff"), fs.readFile("src/client/Controllers/TwinOath.luau")
	local hit = { Voss = tonumber(Oath:match("GeneralZhao = (1%.%d+), IronBull")), Bulwark = tonumber(Oath:match("IronBull = (1%.%d+) }%)")) }
	for twin, words in { Voss = { 0, 1.4 }, Bulwark = { 1.1, 3.1 } } do
		local from = VoiceCues.OathAt[twin]
		local light = Handoff.Look + (hit[twin] or 0)
		check(twin .. "'s oath: he waits for his brother's last word (Voss's ends at 2 s)", from + words[1] >= if twin == "Bulwark" then 2 else 1.9)
		check(twin .. "'s oath: the light goes into him on his last words", hit[twin] and light > from + (words[1] + words[2]) / 2 and light < from + words[2])
		check(twin .. "'s oath: they are over while the words still stand", from + words[2] <= Handoff.Shots.Oath - 0.4 + 1e-6)
	end
	check("the fallen Voss has spoken (2.0 s) before the Bulwark answers", Handoff.Turn + VoiceCues.OathAt.Bulwark + 1.1 >= 2.0)
end
check("the twins' survivor dies silent", #VoiceCues.pick("TwinSentinels", "Defeat", "Voss") == 0)
check("a twin beat with no qualifier gives nothing", #VoiceCues.pick("TwinSentinels", "Fall") == 0)
check("Anselm opens on the sixth bead", same(VoiceCues.pick("GrandmasterShen", "Intro"), { "Voice_Anselm_Intro" }))
check("Anselm taunts in phase 1, the Host does not yet", #VoiceCues.pick("GrandmasterShen", "Taunt", 1) == 1 and #VoiceCues.pick("GrandmasterShen", "Taunt", 2) == 0)
check("Anselm breathes when hit, the Host does not yet", same(VoiceCues.pick("GrandmasterShen", "Hit", 1), { "Anselm_HitBreath" }) and #VoiceCues.pick("GrandmasterShen", "Hit", 2) == 0)
check("an unknown boss gives nothing", #VoiceCues.pick("Nobody", "Intro") == 0)
check("Skarn's marker-driven roar is not doubled here", #VoiceCues.pick("AzureWyrm", "Intro") == 0)

-- the unison intro plays both, in order, and the result is a plain list
local intro = VoiceCues.pick("TwinSentinels", "Intro")
check("the twins' intro is both voices", same(intro, { "Voice_Voss_Intro", "Voice_Bulwark_Intro" }) and intro.Together == nil)

-- the roll reaches every taunt, including its edges
local taunts = VoiceCues.Cues.SovereignWu.Taunt
check("roll 0 is the first taunt", VoiceCues.pick("SovereignWu", "Taunt", nil, 0)[1] == taunts[1])
check("roll just under 1 is the last taunt", VoiceCues.pick("SovereignWu", "Taunt", nil, 0.9999)[1] == taunts[#taunts])
check("roll 1 is clamped to the last taunt", VoiceCues.pick("SovereignWu", "Taunt", nil, 1)[1] == taunts[#taunts])
local seen = {}
for i = 0, 99 do seen[VoiceCues.pick("VenerableBaize", "Taunt", nil, i / 100)[1]] = true end
check("every Drust taunt can play", seen.Drust_Huff and seen.Drust_Rumble and seen.Drust_Click)

-- the Bulwark answers Voss's "Bulwark. Close."
local answer = VoiceCues.Answers.Voice_Voss_Taunt3
check("Taunt3 is answered by the shield", answer and answer.Key == "Bulwark_ShieldBite" and answer.Delay > 0)

-- cue kinds to beats: a reset speaks only on a wipe (Combat's flag), and unrelated cues say nothing
check("BossIntro is the intro", VoiceCues.beat("BossIntro", {}) == "Intro")
check("BossPhase and BossEnrage are the phase", VoiceCues.beat("BossPhase", {}) == "Phase" and VoiceCues.beat("BossEnrage", {}) == "Phase")
check("BossKneel, BossTaunt and BossDefeated map", VoiceCues.beat("BossKneel", {}) == "Kneel" and VoiceCues.beat("BossTaunt", {}) == "Taunt"
	and VoiceCues.beat("BossDefeated", {}) == "Defeat")
check("a wipe is the boss's victory", VoiceCues.beat("BossReset", { wipe = true }) == "Victory")
check("a reset without a wipe says nothing", VoiceCues.beat("BossReset", { wipe = false }) == nil and VoiceCues.beat("BossReset", {}) == nil)
VoiceCues.said("GrandmasterShen", "Intro")
check("a line a scene has said is left out once, for that boss and that beat alone", VoiceCues.beat("BossIntro", { boss = "AzureWyrm" }) == "Intro" and VoiceCues.beat("BossPhase", { boss = "GrandmasterShen" }) == "Phase"
	and VoiceCues.beat("BossIntro", { boss = "GrandmasterShen" }) == nil and VoiceCues.beat("BossIntro", { boss = "GrandmasterShen" }) == "Intro")
check("a swing says nothing", VoiceCues.beat("BossSwing", {}) == nil)

-- hits: one sound per HitGap per body, pinned to the player's hurt gap; twins by look, others by phase
local function body(attrs) return { GetAttribute = function(_, name) return attrs[name] end } end
check("the hit gap is the hurt cue's 0.35 s", VoiceCues.HitGap == 0.35)
local gameFeel = fs.readFile("src/client/Controllers/GameFeelController.luau")
check("GameFeelController's hurt gap is still 0.35 s", gameFeel:find("local HURT_GAP = 0.35", 1, true) ~= nil)
local drust = body({ AsuraEncounter = "VenerableBaize" })
check("a first hit on Drust hisses", same(VoiceCues.hit(drust, 901, 10), { "Drust_Hiss" }))
check("a second hit inside the gap is silent", #VoiceCues.hit(drust, 901, 10 + VoiceCues.HitGap - 0.01) == 0)
check("a hit after the gap plays", #VoiceCues.hit(drust, 901, 10 + VoiceCues.HitGap + 0.001) == 1)
check("each body keeps its own gap", #VoiceCues.hit(drust, 902, 10.1) == 1)
check("the Bull's body snorts", same(VoiceCues.hit(body({ AsuraEncounter = "TwinSentinels", AsuraLookKey = "Bull" }), 903, 1), { "Bulwark_HelmSnort" }))
check("Zhao's body is Voss", (VoiceCues.hit(body({ AsuraEncounter = "TwinSentinels", AsuraLookKey = "GeneralZhao" }), 904, 1)[1]:sub(1, 14) == "Voice_Voss_Hit"))
local grunts, twice, before = {}, false, ""
for i = 1, 200 do
	local key = VoiceCues.pick("TwinSentinels", "Hit", "Voss")[1]
	twice, before, grunts[key] = twice or key == before, key, true
end
check("Voss has three grunts and never the same one twice running", not twice and grunts.Voice_Voss_Hit and grunts.Voice_Voss_Hit2 and grunts.Voice_Voss_Hit3)
check("Hester in phase 2 hisses", same(VoiceCues.hit(body({ AsuraEncounter = "SovereignWu", AsuraBossPhase = 2 }), 905, 1), { "Hester_HitHiss" }))
check("a body with no boss says nothing", #VoiceCues.hit(body({}), 906, 1) == 0)
check("a boss with no hit row says nothing and keeps no clock", #VoiceCues.hit(body({ AsuraEncounter = "Nobody" }), 907, 1) == 0)
-- Anselm's "No." plays on a posture break in phase 1 only, past the hit gap, and restarts it (sfx 19 Dec)
check("Anselm says \"No.\" when his posture breaks", same(VoiceCues.hit(body({ AsuraEncounter = "GrandmasterShen", AsuraBossPhase = 1 }), 908, 5, "Break"), { "Voice_Anselm_Hit" }))
check("the break is heard inside the hit gap", same(VoiceCues.hit(body({ AsuraEncounter = "GrandmasterShen", AsuraBossPhase = 1 }), 908, 5.1, "Break"), { "Voice_Anselm_Hit" }))
check("Drust hisses with crystal in phase 2", same(VoiceCues.hit(body({ AsuraEncounter = "VenerableBaize", AsuraBossPhase = 2 }), 909, 50), { "Drust_HitHissP2" }))
check("Drust keeps his phase-1 hiss", same(VoiceCues.hit(body({ AsuraEncounter = "VenerableBaize", AsuraBossPhase = 1 }), 910, 50), { "Drust_Hiss" }))
check("the Host (phase 2) is silent on a break", #VoiceCues.hit(body({ AsuraEncounter = "GrandmasterShen", AsuraBossPhase = 2 }), 909, 5, "Break") == 0)
check("a plain hit on Anselm is one sharp breath", same(VoiceCues.hit(body({ AsuraEncounter = "GrandmasterShen", AsuraBossPhase = 1 }), 912, 5), { "Anselm_HitBreath" }))
check("a boss with no break row says nothing on a break", #VoiceCues.hit(drust, 911, 5, "Break") == 0)

print(string.format("test_boss_voice_cues: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_boss_voice_cues failed") end

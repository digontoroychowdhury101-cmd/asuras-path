--!nonstrict
-- SkillAudio's own Cast and Impact for the twelve spells with no show of their own (gap finding 5, orchestrator 20 Dec):
-- each is a real spell in SkillAudio's list, the keys are <SpellId>Cast / <SpellId>Impact (the gap2 audition names), and a
-- key with no uploaded id stays silent (no pitched stand-in) until its batch is uploaded.
-- Run from the project root: lune run tools/test_spell_cues.luau
local fs = require("@lune/fs") -- a direct @lune import also puts this suite in lune_compat --all (verify_all)

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end

local audio = fs.readFile("src/client/Controllers/SkillAudio.luau")
local schema = fs.readFile("src/simulation/SpellSchema.luau")
local SPELLS = { "ThunderclapPalm", "HeavenlyLightningSpear", "DragonsMaw", "EmberCataclysm", "BlackflameSurge", "GraveTendrils",
	"JadeAegis", "GaleStep", "AbbotDirge", "FissureSlam", "Thunderfall", "WindSlash" }

check("SkillAudio has Sfx.spell", audio:find("function Sfx.spell(", 1, true) ~= nil)
check("Sfx.spell plays only an uploaded key (silent until its id lands)", audio:find('Audio.id(key) == ""', 1, true) ~= nil)
check("Sfx.spell plays <SpellId>Cast at startup", audio:find('return play(spell .. "Cast", parent)', 1, true) ~= nil)
check("a spell with no lead plays <SpellId>Impact at release, as before", audio:find('return play(spell .. "Impact", parent)', 1, true) ~= nil)
check("DragonsMaw's Impact has a lead of its measured peak", audio:find("DragonsMaw = 0.26", 1, true) ~= nil)
check("a led Impact fires its lead before release", audio:find("task.delay(math.max(0, releaseIn - lead)", 1, true) ~= nil)
check("a led Impact is not played again at release", audio:find("if led[parent] == spell then", 1, true) ~= nil)
for _, spell in SPELLS do
	check(spell .. " is a spell", schema:find('spell("' .. spell .. '"', 1, true) ~= nil)
	check(spell .. " is in SkillAudio's own-sound list", audio:find(spell .. " = true", 1, true) ~= nil)
end

print(string.format("spell cues: %d passed, %d failed", passed, failed))
if failed > 0 then error("spell cue checks failed") end

--!strict
-- Boss music uploaded 9 Dec 2026 (assets/BOSS_MUSIC_UPLOADED.json): each loop is named for a real boss id and the Sound
-- name BossEncounterRules.scoreTracks asks for, and SoundService (default.project.json) carries exactly the Approved loops,
-- looped, at the ledger's id and level. Intro rows are recorded only; nothing plays them yet. tools/test_boss_music.luau
-- covers which track BossMusic picks; this covers the uploads it picks from.
local fs = require("@lune/fs")
local Rules = require("../src/shared/BossEncounterRules")

local passed, failed = 0, 0
local function check(label: string, ok: any)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL " .. label)
	end
end

-- Boss ids the game defines: World.Bosses entries and the campaign roster's boss(...) calls (read as text: both need the game tree).
local defs = fs.readFile("src/shared/WorldDefinitions.luau") .. fs.readFile("src/shared/BossRoster.luau")
local function isBoss(id: string): boolean
	return string.find(defs, 'Id = "' .. id .. '"', 1, true) ~= nil or string.find(defs, 'boss("' .. id .. '"', 1, true) ~= nil
end

local project = fs.readFile("default.project.json")
local function projectSound(name: string): string?
	return string.match(project, '"' .. name .. '": {%s*"%$className": "Sound",%s*"%$properties": (%b{})')
end

-- Rows are read by pattern (the Lune shim has no JSON decoder); each row lists cueKey and assetId first.
local ledger = fs.readFile("assets/BOSS_MUSIC_UPLOADED.json")
local loops, intros, wired = 0, 0, {} :: { [string]: boolean }
local audio = string.match(ledger, '"audio": (%b{})') or "{}"
for row in string.gmatch(string.sub(audio, 2, -2), "(%b{})") do
	local key, id = string.match(row, '^{%s*"cueKey": "([%w_]+)",%s*"assetId": "([^"]*)"')
	if not key or not id then continue end
	local state = string.match(row, '"moderationState": "(%a*)"')
	local loop = string.match(row, '"loop": (%a+)') == "true"
	check(key .. " has an asset id", string.match(id, "^rbxassetid://%d+$") ~= nil)
	local boss, rest = string.match(key, "^BossMusic_(%a+)(.*)$")
	check(key .. " names a boss id or the minibosses' score", boss ~= nil and (boss == Rules.MinibossScore or isBoss(boss)))
	if loop then
		loops += 1
		local base, second = Rules.scoreTracks(boss or "", 2)
		check(key .. " is a Sound name scoreTracks asks for", (rest == "" and key == base) or (rest == "_P2" and key == second))
		local volume = tonumber(string.match(row, '"soundVolume": ([%d.]+)'))
		check(key .. " has a level", volume ~= nil and volume > 0.1 and volume < 1)
		local props = projectSound(key)
		if state == "Approved" then
			wired[key] = true
			check(key .. " is in SoundService at its ledger id", props ~= nil and string.find(props, '"SoundId": "' .. id .. '"', 1, true) ~= nil)
			check(key .. " loops", props ~= nil and string.find(props, '"Looped": true', 1, true) ~= nil)
			check(key .. " plays at its ledger level", props ~= nil and tonumber(string.match(props, '"Volume": ([%d.]+)')) == volume)
		else
			check(key .. " stays out of SoundService until Approved", props == nil)
		end
	else
		intros += 1
		check(key .. " is an intro row", rest == "_intro" or rest == "_P2_intro")
		check(key .. " is not wired", projectSound(key) == nil)
	end
end
check("the ledger lists the 11 loops", loops == 11)
check("intro rows, if any, pair with the loops", intros == 0 or intros == 11)
for name in string.gmatch(project, '"(BossMusic_[%w_]+)": {') do
	check(name .. " in SoundService has an Approved ledger row", wired[name])
end

print(string.format("boss music ids: %d passed, %d failed", passed, failed))
if failed > 0 then error("boss music ids regression failed") end

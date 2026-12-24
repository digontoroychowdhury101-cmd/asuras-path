--!strict
-- The voiced prologue (7 Dec 2026). Lin reads each of the four cards from one clip (OpeningVoice); the cards keep their
-- own clock from the measured line table, so a missing, slow or dead clip changes nothing on screen, and a skip ends
-- the clip at once. PrologueController runs here on a virtual clock with every clip, with none, with a slow and a dead
-- clip, and with skips. Times are those in outputs/research/opening-voice/OPENING_VO.md, section 3.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local clock = require("@lune/task")
local passed, failed = 0, 0
local function check(ok: any, message: string)
	if ok then passed += 1 else failed += 1; print("FAIL " .. message) end
end
local function near(value: number?, target: number, slack: number?): boolean
	return value ~= nil and math.abs(value - target) <= (slack or 0.06)
end
local function load(path: string, environment: { [string]: any }): any
	return luau.load(fs.readFile(path), { debugName = path, environment = environment })()
end

-- Virtual time: the prologue runs on this suite's main thread, so every wait it makes moves `elapsed`.
local elapsed = 0
local virtual = table.clone(clock)
virtual.wait = function(seconds: number?): number
	elapsed += seconds or 0
	return clock.wait(seconds or 0)
end

-- Sounds load after `Load` seconds (nil: never) and end `Length` seconds later; `heard` lists every clip that started.
local plans: { [string]: { Load: number?, Length: number } } = {}
local heard: { { Key: string, From: number, To: number } } = {}
local sounds: { any } = {}
local instances: { any } = {}
local function signal(): any
	local callbacks: { () -> () } = {}
	return {
		Once = function(_, fn: () -> ()) table.insert(callbacks, fn) end,
		Fire = function()
			local pending = table.clone(callbacks); table.clear(callbacks)
			for _, fn in pending do fn() end
		end,
	}
end
local function new(class: string): any
	local item: any = { Name = class, ClassName = class, TimeLength = 0, IsLoaded = false, SoundId = "",
		Destroying = signal(), Ended = signal(), Loaded = signal() }
	function item:IsA(name: string) return class == name end
	function item:FindFirstChild(name: string): any
		for _, child in instances do if child.Parent == self and child.Name == name then return child end end
		return nil
	end
	function item:Destroy()
		if self.Parent ~= nil then self.StoppedAt = elapsed end
		self.Parent = nil; self.IsPlaying = false; self.Destroying:Fire()
	end
	function item:Play()
		self.IsPlaying, self.PlayedAt = true, elapsed
		local plan = plans[self.SoundId]
		if not plan or not plan.Load then return end
		local cue, load, length = elapsed, plan.Load, plan.Length
		clock.delay(load, function()
			if self.Parent == nil then return end -- stopped before it arrived
			self.IsLoaded, self.TimeLength = true, length
			self.Loaded:Fire()
			table.insert(heard, { Key = self.Name, From = cue + load, To = cue + load + length })
			clock.delay(length, function()
				if self.Parent ~= nil then self.IsPlaying = false; self.Ended:Fire() end
			end)
		end)
	end
	if class == "Sound" then table.insert(sounds, item) end
	table.insert(instances, item)
	return item
end

local tweens: { { Target: any, Goal: { [string]: any }, At: number, Text: string? } } = {}
local tweenService = {
	Create = function(_, object: any, info: any, goal: { [string]: any }): any
		local tween: any = { Completed = { Wait = function() virtual.wait(info.Time) end } }
		function tween.Play()
			table.insert(tweens, { Target = object, Goal = goal, At = elapsed, Text = object.Text })
			for key, value in goal do object[key] = value end
		end
		return tween
	end,
}
local tweenInfo = { new = function(seconds: number) return { Time = seconds } end }
local soundService = new("SoundService")
local flags: { [string]: any } = {} -- SoundService attributes, with when each was last set
function soundService:SetAttribute(name: string, value: any) flags[name] = { value, elapsed } end
local assets = { Audio = {} :: { [string]: string }, Limits = { Voices = 8 } }
local shared = { Shared = { PresentationAssets = assets } }
local fetch: number? = 0.6 -- how long ContentProvider takes over the clips; nil: it never returns
local preloaded: { string } = {}
local services: { [string]: any } = {
	SoundService = soundService, TweenService = tweenService,
	ReplicatedStorage = { WaitForChild = function() return shared end },
	ContentProvider = {
		PreloadAsync = function(_, list: { any })
			for _, probe in list do table.insert(preloaded, probe.SoundId) end
			clock.wait(fetch or 1e6)
		end,
	},
}
local game = { GetService = function(_, name: string) return assert(services[name], name) end }
local function identity(module: any): any return module end
local enum = { RollOffMode = { InverseTapered = "InverseTapered" }, EasingStyle = { Sine = "Sine" },
	UserInputType = { Keyboard = { Name = "Keyboard" }, Touch = { Name = "Touch" }, MouseButton1 = { Name = "MouseButton1" } } }
local Audio = load("src/client/Controllers/SpatialAudio.luau", { game = game, Enum = enum, Instance = { new = new }, require = identity,
	task = clock, TweenInfo = tweenInfo, Random = { new = function() return { NextNumber = function() return 0.95 end } end } })
local Voice = load("src/client/Controllers/OpeningVoice.luau", { game = game, Instance = { new = new }, require = identity, task = clock, TweenInfo = tweenInfo,
	script = { Parent = { WaitForChild = function(_, name: string) return assert(({ SpatialAudio = Audio } :: any)[name], name) end } } })

-- 1. The text on each card is what Lin says: the prompts sent to ElevenLabs (OPENING_VO.md section 5).
local SPOKEN = {
	"Anselm devoured the souls of his disciples. [pause] The Splintering.",
	"The celestial pillars shattered. The Abyss awoke. [pause] Six Fallen Sovereigns bind the living to the dead.",
	"You are the Emissary, a phantom without an afterlife. [pause] The ferryman will not carry a soul still bound by six chains.",
	"Lay the six sovereigns to rest. [pause] Harvest /tʃiː/. Kindle the altars. Choose your path beyond death.",
}
local LENGTHS = { 8.05, 10.20, 12.01, 10.02 } -- Lin's second voice, 24 Dec 2026 (evidence/cutscenes/lin_casting/CASTING.md)
local function plain(text: string): string
	local lowered = string.gsub(string.lower(text), "/tʃiː/", "qi")
	return (string.gsub(lowered, "%.$", ""))
end
check(#Voice.Cards == 4, "the prologue has four cards")
for index, card in Voice.Cards do
	local first, second = string.match(SPOKEN[index], "^(.-) %[pause%] (.+)$")
	check(card.Key == "Voice_Opening_" .. index, "card " .. index .. " plays Voice_Opening_" .. index)
	check(card.Line == first, "card " .. index .. " first line is the line Lin reads; change the text and the clip together")
	check(plain(card.Sub) == plain(second or ""), "card " .. index .. " second line is the line Lin reads after the pause")
	check(card.Length == LENGTHS[index] and card.SubAt > 0 and card.SubAt < card.Length, "card " .. index .. " timing sits inside its clip")
end
check(Voice.Cards[1].Sub == "THE SPLINTERING", "card 1 names the Splintering (creator's rename, 2 Dec)")

-- 2. The timing table: card start, second line in, card out. Each card fades out over 0.77 s (FADE * 0.7).
local TABLE = { { 0.00, 6.74, 9.10 }, { 9.87, 16.24, 21.12 }, { 21.89, 28.64, 34.95 }, { 35.72, 39.82, 46.79 } }
local OUT, VEIL = 0.77, 47.56
do
	local start = 0
	for index, card in Voice.Cards do
		local row = TABLE[index]
		check(near(start, row[1], 0.006) and near(start + Voice.subAt(card), row[2], 0.006) and near(start + Voice.ends(card), row[3], 0.006),
			"card " .. index .. " matches the timing table")
		start += Voice.ends(card) + OUT
	end
	check(near(start, VEIL, 0.006), "the veil lifts 47.56 s after the first card")
end

-- 3. The prologue on the virtual clock.
local made: { any } = {}
local function element(class: string, props: { [string]: any }?): any
	local item: any = { ClassName = class, Text = "" }
	for key, value in props or {} do item[key] = value end
	function item:Destroy() self.Destroyed = true end
	table.insert(made, item)
	return item
end
local HudKit = {
	Palette = { Ivory = "Ivory", Gold = "Gold", Muted = "Muted" }, TitleFont = "Title", BodyFont = "Body",
	make = function(class: string, _, props: { [string]: any }?) return element(class, props) end,
	label = function(_, text: string, points: number, _, _, props: { [string]: any }?)
		local item = element("TextLabel", props); item.Text, item.Points = text, points
		return item
	end,
}
local attributes: { [string]: any } = {}
local root = { CFrame = { LookVector = "spawn facing" }, IsA = function(_, class: string) return class == "BasePart" end }
local player = {
	Character = { FindFirstChild = function(_, name: string) return if name == "HumanoidRootPart" then root else nil end },
	WaitForChild = function() return {} end, HasAppearanceLoaded = function() return true end,
	GetAttribute = function(_, name: string) return attributes[name] end,
}
local onInput: ((any) -> ())? = nil
services.Players = { LocalPlayer = player }
services.UserInputService = { GamepadEnabled = false, InputBegan = { Connect = function(_, fn: (any) -> ())
	onInput = fn
	return { Disconnect = function() onInput = nil end }
end } }
local function datatype() return { new = function(...) return { ... } end, fromScale = function(...) return { ... } end, fromOffset = function(...) return { ... } end } end
local Prologue = load("src/client/Controllers/PrologueController.luau", { game = game, Enum = enum, task = virtual, require = identity,
	os = { clock = function() return elapsed end }, TweenInfo = tweenInfo, UDim2 = datatype(), Vector2 = datatype(), Color3 = datatype(),
	NumberSequence = datatype(), NumberSequenceKeypoint = datatype(),
	script = { Parent = { WaitForChild = function(_, name: string) return assert(({ HudKit = HudKit, OpeningVoice = Voice } :: any)[name], name) end } } })

local IDS = { "rbxassetid://9001", "rbxassetid://9002", "rbxassetid://9003", "rbxassetid://9004" }
type Run = { Begin: number, Ended: number, Veil: any, Line: any, Sub: any, Menus: { any }, Banner: { any }?, Ui: any, Faced: any }
-- Plays the prologue once. `ids` fills the Voice_Opening slots, `loads` sets each clip's load time (false: never
-- loads), `skipAt` presses a key that many seconds into the run.
local function run(ids: { string }?, loads: { number | false }?, skipAt: number?, force: boolean?): Run
	table.clear(made); table.clear(tweens); table.clear(heard); table.clear(sounds); table.clear(preloaded)
	for index = 1, 4 do
		local id = if ids then ids[index] else ""
		assets.Audio["Voice_Opening_" .. index] = id
		local wait = if loads then loads[index] else 0.05
		plans[id] = { Load = if wait == false then nil else wait :: number, Length = LENGTHS[index] }
	end
	local begin = elapsed
	if skipAt then clock.delay(skipAt, function() if onInput then onInput({ UserInputType = enum.UserInputType.Keyboard }) end end) end
	local result: any = { Begin = begin, Menus = {} }
	local ui = { PrologueActive = false, ShowBanner = function(_, ...) result.Banner = { ... } end }
	result.Ui = ui
	Prologue.Play(ui, { SetMenu = function(_, on: boolean, reason: string) table.insert(result.Menus, { on, reason, elapsed }) end },
		{ Face = function(_, look: any) result.Faced = look end }, if force == false then nil else true)
	result.Ended = elapsed
	for _, item in made do -- the veil is the first frame; the card's lines are the 38- and 18-point labels
		if item.ClassName == "Frame" and not result.Veil then result.Veil = item end
		if item.Points == 38 then result.Line = item elseif item.Points == 18 then result.Sub = item end
	end
	return result
end
-- When `object` was last tweened to `transparency` before `before`, and the text it showed then.
local function shown(object: any, transparency: number, from: number, before: number?): (number?, string?)
	for _, tween in tweens do
		if tween.Target == object and tween.Goal.TextTransparency == transparency and tween.At >= from and tween.At < (before or math.huge) then
			return tween.At, tween.Text
		end
	end
	return nil, nil
end
local function played(key: string): any
	for _, sound in sounds do if sound.Name == "Asura_" .. key then return sound end end
	return nil
end
local function clips(): number -- prologue clips started this run (preload probes are not clips)
	local count = 0
	for _, sound in sounds do if string.sub(sound.Name, 1, 19) == "Asura_Voice_Opening" then count += 1 end end
	return count
end

-- 3a. Every clip present and quick to load: each card, line and clip on the table's beat.
fetch = 0.6
local full = run(IDS)
check(#preloaded == 4 and preloaded[1] == IDS[1], "the four clips are fetched behind the veil before the first card")
local first = shown(full.Line, 0, full.Begin)
check(near(first, full.Begin + 0.6), "the first card waits for the fetch, not the full preload allowance")
local t0 = first or 0
for index, card in Voice.Cards do
	local row = TABLE[index]
	local lineAt, lineText = shown(full.Line, 0, t0 + row[1] - 0.01)
	local subAt, subText = shown(full.Sub, 0, t0 + row[1] - 0.01)
	local outAt = shown(full.Line, 1, t0 + row[1])
	local clip = played(card.Key)
	check(near(lineAt, t0 + row[1]) and lineText == card.Line, "card " .. index .. " first line fades in on time")
	check(near(subAt, t0 + row[2]) and subText == card.Sub, "card " .. index .. " second line fades in as Lin reaches it")
	check(near(outAt, t0 + row[3]), "card " .. index .. " fades out after Lin's last word")
	check(clip ~= nil and near(clip.PlayedAt, t0 + row[1] + Voice.Lead), "card " .. index .. " clip starts 0.35 s into its card")
	check(clip ~= nil and clip.SoundGroup == soundService:FindFirstChild("Dialogue") and clip.PlaybackSpeed == 1 and clip.Volume == 0.6,
		"card " .. index .. " clip plays flat on the Dialogue bus at the dialogue level")
	check(clip ~= nil and clip.Parent == nil and (clip.StoppedAt or math.huge) <= t0 + row[3] + 0.06, "card " .. index .. " clip is released before its card fades")
end
check(#heard == 4, "all four clips are heard")
local veilAt = nil
for _, tween in tweens do if tween.Target == full.Veil and tween.Goal.BackgroundTransparency == 1 then veilAt = tween.At; break end end
check(near(veilAt, t0 + VEIL), "the veil lifts 47.56 s after the first card")
check(near(full.Ended, t0 + VEIL + 1.4) and full.Faced == "spawn facing", "play returns once the veil is gone, camera behind the avatar")
check(full.Menus[2] and full.Menus[2][1] == false and full.Menus[2][2] == "Prologue" and full.Ui.PrologueActive == false, "control returns when the prologue ends")
check(full.Banner and full.Banner[1] == "WALK THE ASURA'S PATH" and full.Ui.HandoffUntil ~= nil, "the handoff banner follows")
check(Audio.stats().Voices == 0, "no voice is left in the pool")
local music = soundService:FindFirstChild("Music")
check(music and music.Volume == 0.8, "music returns to its bus level after the last line")

-- 3b. No clips (blank slots): nothing is fetched or played, and the cards keep the same beat.
local silent = run(nil)
local s0 = shown(silent.Line, 0, silent.Begin) or 0
check(#preloaded == 0 and #sounds == 0 and clips() == 0, "blank slots fetch and play nothing")
check(near(s0, silent.Begin, 0.001), "with nothing to fetch the first card starts at once")
for index, card in Voice.Cards do
	local row = TABLE[index]
	local lineAt, lineText = shown(silent.Line, 0, s0 + row[1] - 0.01)
	local subAt = shown(silent.Sub, 0, s0 + row[1] - 0.01)
	check(near(lineAt, s0 + row[1]) and lineText == card.Line and near(subAt, s0 + row[2]), "silent card " .. index .. " keeps the table's beat")
end
check(near(silent.Ended, s0 + VEIL + 1.4) and silent.Banner ~= nil, "the silent prologue ends on the same beat")

-- 3c. A fetch that never returns holds the first card 1.5 s at most; a dead clip is dropped Voice.Late after its cue;
-- a slow clip still plays and ends inside its card.
fetch = nil
local rough = run(IDS, { 0.05, false, 0.3, 0.05 })
local r0 = shown(rough.Line, 0, rough.Begin) or 0
check(near(r0, rough.Begin + Voice.PreloadWait), "a stalled fetch holds the first card for the preload allowance only")
local dead, slow = played("Voice_Opening_2"), played("Voice_Opening_3")
check(dead and dead.Parent == nil and near(dead.StoppedAt, dead.PlayedAt + Voice.Late), "a clip that never loads is dropped at the late check")
check(Voice.Late <= Voice.Tail, "a clip that starts as late as allowed still ends inside its card's hold")
local slowHeard = nil
for _, entry in heard do if entry.Key == "Asura_Voice_Opening_3" then slowHeard = entry end end
check(slowHeard and near(slowHeard.From, slow.PlayedAt + 0.3, 0.001) and slowHeard.To < r0 + TABLE[3][3], "a slow clip plays and ends before its card fades")
check(#heard == 3, "the other three clips are heard")
local c3 = shown(rough.Line, 0, r0 + TABLE[3][1] - 0.01)
check(near(c3, r0 + TABLE[3][1]), "the card after a dead clip starts on time")
fetch = 0.6

-- 3d. A key 2 s into the second card: Lin stops at once, no later clip plays, the veil lifts at once.
local skipAt = 0.6 + TABLE[2][1] + 2
local skipped = run(IDS, nil, skipAt)
local k0 = skipped.Begin + skipAt
local cut = played("Voice_Opening_2")
check(cut and near(cut.StoppedAt, k0), "a skip stops Lin mid-line")
check(played("Voice_Opening_3") == nil and played("Voice_Opening_4") == nil, "no clip plays after a skip")
check(near(skipped.Ended, k0 + 1.4), "the veil lifts as soon as the player skips")
check(skipped.Banner ~= nil and skipped.Menus[2][1] == false, "a skipped prologue still hands control back with its banner")
check(Audio.stats().Voices == 0, "a skip leaves no voice behind")

-- 3e. A key during the fetch: no card, no clip.
fetch = nil
local early = run(IDS, nil, 0.5)
check(shown(early.Line, 0, early.Begin) == nil and clips() == 0, "a skip during the fetch shows no card and plays no clip")
check(near(early.Ended, early.Begin + 0.5 + 1.4), "the veil lifts at once")
fetch = 0.6

-- 3f. A returning player (an altar kindled beyond the bonfire) gets the load veil only: no fetch, no clip.
attributes.AsuraAltars = "Altar_SanctuaryBonfire,Altar_GatewayGlade"
local veteran = run(IDS, nil, nil, false)
check(#preloaded == 0 and #sounds == 0 and clips() == 0 and shown(veteran.Line, 0, veteran.Begin) == nil and veteran.Banner == nil,
	"a returning player is not sent the clips and sees no card")
attributes.AsuraAltars = nil

-- 3g. The chant: rises on the Music bus with the first card, never cuts Lin, fades on the end or a skip, silent without an id.
assets.Audio.Chant_Opening = "rbxassetid://9100"
plans["rbxassetid://9100"] = { Load = 0.05, Length = 75 }
local function chantCheck(what: string, begun: number, over: number)
	local chant = played("Chant_Opening")
	check(chant ~= nil and near(chant.PlayedAt, begun) and chant.SoundGroup == soundService:FindFirstChild("Music"), what .. ": the chant starts with the first card on the Music bus")
	local rise, fall = nil, nil
	for _, tween in tweens do
		if tween.Target == chant then if tween.Goal.Volume == 0 then fall = tween.At else rise = tween end end
	end
	check(rise and rise.Goal.Volume == Voice.ChantVolume and near(fall, over), what .. ": the chant rises, then fades as the story ends")
	check(flags.AsuraChant and flags.AsuraChant[1] == nil and near(flags.AsuraChant[2], over), what .. ": the region theme is let back in")
	clock.wait(Voice.ChantFall + 0.1)
	check(chant and chant.Parent == nil and Audio.stats().Voices == 0, what .. ": the chant is released")
end
local sung = run(IDS)
local g0 = shown(sung.Line, 0, sung.Begin) or 0
check(#heard == 5 and played("Voice_Opening_4") ~= nil, "Lin still speaks all four cards over the chant")
chantCheck("whole story", g0, g0 + VEIL)
local cutShort = run(IDS, nil, skipAt)
chantCheck("skipped", cutShort.Begin + 0.6, cutShort.Begin + skipAt)
fetch = nil
run(IDS, nil, 0.5)
check(played("Chant_Opening") == nil, "a skip during the fetch starts no chant")
fetch = 0.6
assets.Audio.Chant_Opening = nil

-- 4. Wiring: one copy of the text, the module registered, the slots present.
local prologue = fs.readFile("src/client/Controllers/PrologueController.luau")
local voiceSource = fs.readFile("src/client/Controllers/OpeningVoice.luau")
check(string.find(prologue, 'WaitForChild("OpeningVoice")', 1, true) and not string.find(prologue, "devoured", 1, true),
	"the prologue reads its cards from OpeningVoice, with no copy of the text")
check(not string.find(prologue .. voiceSource, "JADE CATACLYSM", 1, true), "the old name is gone from the opening")
local _, lines = string.gsub(voiceSource, "\n", "")
check(string.sub(voiceSource, 1, 9) == "--!strict" and lines < 150, "OpeningVoice is strict and under 150 lines")
local project = fs.readFile("default.project.json")
check(string.find(project, '"OpeningVoice": {%s*"%$path": "src/client/Controllers/OpeningVoice.luau"') ~= nil, "OpeningVoice is registered beside the controllers")
local shippedAudio = require("../src/shared/PresentationAssets").Audio :: { [string]: string }
for index = 1, 4 do
	local id = shippedAudio["Voice_Opening_" .. index]
	check(id == "" or (type(id) == "string" and string.match(id, "^rbxassetid://%d+$") ~= nil), "Voice_Opening_" .. index .. " slot exists, blank or an asset id")
end
-- The upload ledger and the slots agree: an Approved row is wired with its own id, any other row stays blank.
-- Rows are read by pattern (the Lune shim has no JSON decoder); each row lists cueKey and assetId first.
local ledger = fs.readFile("assets/SFX_LIN_OPENING_UPLOADED.json")
local rows = 0
check(type(shippedAudio.Chant_Opening) == "string", "the chant has its slot")
for key, id, state in string.gmatch(ledger, '"cueKey": "(Voice_Opening_%d)",%s*"assetId": "([^"]*)".-"moderationState": "(%a*)"') do
	rows += 1
	if state == "Approved" then
		check(shippedAudio[key] == id, key .. " carries its Approved ledger id")
	else
		check(shippedAudio[key] == "", key .. " stays blank until moderation approves it")
	end
end
check(rows == 4, "the opening ledger lists all four clips")

print(string.format("opening voice: %d passed, %d failed", passed, failed))
if failed > 0 then error("opening voice regression failed") end

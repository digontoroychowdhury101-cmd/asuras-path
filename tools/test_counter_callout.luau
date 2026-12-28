--!strict
-- Lune regression: "COUNTER" names a landed counter-hit and nothing else. In Combat Systems' 19b video (8 Dec) a paid
-- evade showed "CLEAN EVADE · COUNTER" with no hit after it, small and pale under the area banner, and players read
-- it as a hit. Now the evade reads CLEAN EVADE alone; COUNTER comes only from the server's CounterHit, larger, on an
-- ink plate and below the banner. Drives the real CombatCallouts with stub instances.
-- Run: python3 tools/lune_compat.py tools/test_counter_callout.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Contact = require("../src/shared/ContactCues")

local passed, failed = 0, 0
local function check(ok: boolean, message: string)
	if ok then passed += 1 else failed += 1; print("FAIL " .. message) end
end

local function udim2(xs: number, xo: number, ys: number, yo: number): any
	return { X = { Scale = xs, Offset = xo }, Y = { Scale = ys, Offset = yo } }
end
local clock = 0
local tween = { Play = function() end }
local services: { [string]: any } = {
	TweenService = { Create = function() return tween end },
	ReplicatedStorage = { AsurasPath = { Shared = { ContactCues = "ContactCues" } } },
}
local met: any = nil -- the foe whose blade the player's has met
local modules: { [string]: any } = {
	ParryClash = { meets = function(model: any) return model ~= nil and model == met end },
	HudKit = {
		make = function(_class: string, _parent: any, props: any) props = props or {}; props.Destroy = function() end; return props end,
		label = function(_parent: any, text: string, _size: number, _font: any, color: any, props: any) props = props or {}; props.Text, props.TextColor3 = text, color; return props end,
	},
	CombatHudStyle = { Gold = "Gold", Ivory = "Ivory", Muted = "Muted", Danger = "Danger", Ink = "Ink", Edge = "Edge" },
	SakuraKit = {}, MoveIcons = {}, ContactCues = Contact,
	DuoBars = { below = function() return nil end },
}
local anyEnum = setmetatable({}, { __index = function(t: any) return t end })
local parent = setmetatable({ WaitForChild = function(_, name: string) return name end }, { __index = function(_, name: string) return name end })
local env: { [string]: any } = {
	script = { Parent = parent },
	require = function(name: any) return modules[name] end,
	game = { GetService = function(_, name: string) return services[name] end },
	os = { clock = function() return clock end },
	task = { delay = function() end, wait = function() end },
	Enum = anyEnum,
	TweenInfo = { new = function() return {} end },
	Vector2 = roblox.Vector2, Vector3 = roblox.Vector3,
	UDim2 = { new = udim2, fromScale = function(x: number, y: number) return udim2(x, 0, y, 0) end, fromOffset = function(x: number, y: number) return udim2(0, x, 0, y) end },
}
setmetatable(env, { __index = getfenv() })
local path = "src/client/Controllers/CombatCallouts.luau"
local source = fs.readFile(path)
local Callouts = luau.load(source, { debugName = path, environment = env })() :: any

local fighters: { [number]: any } = {
	[1] = { Root = { Position = roblox.Vector3.new(0, 0, 0) } },
	[9] = { Root = { Position = roblox.Vector3.new(3, 0, 0) } },
}
local HEIGHT = 720
local function newView(): any
	return {
		Gui = { AbsoluteSize = { Y = HEIGHT }, AbsolutePosition = { Y = 0 } },
		State = { LocalId = 1, Get = function(_, id: number) return fighters[id] end },
		Text = { AnchorPoint = { X = 0.5 }, Position = udim2(0.5, 0, 0.34, 0), Text = "", TextTransparency = 1, TextStrokeTransparency = 1, BackgroundTransparency = 1, BorderSizePixel = 0 },
		Pop = { Scale = 1 }, TextLimit = { MaxTextSize = 40 },
		Until = 0, Live = 0, Priority = 0, WarnUntil = 0, OwnState = "Dashing",
		Guard = { Visible = false }, GuardStroke = {}, GuardFill = {}, Stroke = { Transparency = 1 },
	}
end
local function later(view: any) clock = view.Until + 1 end
local function centre(view: any): number return view.Text.Position.Y.Scale * HEIGHT + view.Text.Position.Y.Offset end

-- 1. The evade's own cue never names the counter.
check(Contact.describe("Evade", 1, 9, 12, 1, true).Text == "CLEAN EVADE", "a paid evade reads CLEAN EVADE")
check(Contact.describe("Evade", 1, 9, 0, 1, true).Text == "EVADED", "an unpaid evade still reads EVADED")
for _, kind in { "Whiff", "Evade", "Feint" } do
	for _, value in { 0, 0.1, 3, 12 } do
		for _, who in { { 1, 9 }, { 9, 1 }, { 9, 9 }, { 1, 1 } } do
			local cue = Contact.describe(kind, who[1], who[2], value, 1, true)
			check(cue == nil or string.find(cue.Text, "COUNTER", 1, true) == nil, `ContactCues never says COUNTER ({kind}, {value})`)
		end
	end
end

-- 2. A paid evade, then a whiff or a blocked follow-up: CLEAN EVADE, and nothing that says COUNTER.
local view = newView()
Callouts.event(view, { Kind = "Evade", Source = 1, Target = 9, Value = 12 })
check(view.Text.Text == "CLEAN EVADE", "the paid evade's callout is CLEAN EVADE alone")
later(view)
Callouts.event(view, { Kind = "Whiff", Source = 1, Target = 9, Value = 0.1 })
check(view.Text.Text ~= "COUNTER", "a whiff after the evade shows no COUNTER")
later(view)
local before = view.Text.Text
Callouts.event(view, { Kind = "Block", Source = 1, Target = 9, Value = 0 })
check(view.Text.Text == before, "a blocked follow-up adds no callout of its own")
later(view)
Callouts.event(view, { Kind = "Hit", Source = 1, Target = 9, Value = 10 })
check(view.Text.Text ~= "COUNTER", "an ordinary hit is not a counter")
Callouts.event(view, { Kind = "CounterHit", Source = 9, Target = 1, Value = 10 })
check(view.Text.Text ~= "COUNTER", "a foe's counter-hit on the player is not called COUNTER")

-- 3. A landed counter-hit: COUNTER, larger than before (34), on a plate, below the area banner.
later(view)
Callouts.event(view, { Kind = "CounterHit", Source = 1, Target = 9, Value = 20 })
local k = Contact.Counter
check(view.Text.Text == "COUNTER" and view.Text.TextColor3 == "Gold", "a landed counter-hit shouts COUNTER in gold")
check(view.TextLimit.MaxTextSize == k.Size and k.Size >= 44, "COUNTER is larger than the old 34")
check(view.Text.BackgroundTransparency == k.Plate and k.Plate <= 0.3, "COUNTER sits on an ink plate for contrast")
local bannerBottom = HEIGHT * k.BannerBottom + k.BannerSubHeight
check(centre(view) - k.Height * k.PopScale / 2 >= bannerBottom + k.Gap, "COUNTER clears the banner subtitle even at full pop")
check(centre(view) >= HEIGHT * k.Y - 1e-6, "COUNTER sits at or below its own line, not the shared 0.34")
for _, h in { 360, 540, 1080, 1440 } do
	local y = Contact.counterY(h, h * 0.34)
	check(y - k.Height * k.PopScale / 2 >= h * k.BannerBottom + k.BannerSubHeight + k.Gap and y < h * 0.5, `counter line clears the banner and stays above centre at {h} px`)
end

-- 4. The plate fades with the text, and the next ordinary callout has none.
later(view)
for _ = 1, 10 do Callouts.step(view, 0.1, { State = "Dashing", Open = true }, false) end
check(view.Text.TextTransparency == 1 and view.Text.BackgroundTransparency == 1, "the counter plate fades out with its text")
Callouts.event(view, { Kind = "Evade", Source = 1, Target = 9, Value = 12 })
check(view.Text.BackgroundTransparency == 1 and math.abs(centre(view) - HEIGHT * 0.34) < 1e-6, "the next callout is back on the shared line without a plate")

-- 5. A perilous warning keeps the line over a counter.
later(view)
Callouts.warn(view, "Deflect", 1.5, nil)
Callouts.event(view, { Kind = "CounterHit", Source = 1, Target = 9, Value = 20 })
check(string.find(view.Text.Text, "PERILOUS", 1, true) ~= nil, "a held perilous warning is not overwritten by COUNTER")
check(view.Text.Position.Y.Scale == Callouts.WarnLine and Callouts.WarnLine > 2 / 3, "the perilous warning sits in the lower third, off the foe it warns of")

-- 5b. The warned blow never comes: its line makes room at once, but only its own (the storm's breath is announced for five seconds).
for _, case in { { 9, true }, { 8, false } } do
	later(view)
	Callouts.warn(view, "Run Under", 5, nil, case[1])
	Callouts.event(view, { Kind = "StanceBreak", Source = 1, Target = 9, Value = 0 })
	check((string.find(view.Text.Text, "POSTURE BROKEN", 1, true) ~= nil) == case[2], if case[2] then "his stance breaks: POSTURE BROKEN replaces his own warning" else "a break does not wipe the warning of his brother")
	later(view)
	Callouts.warn(view, "Run Under", 5, nil, case[1])
	Callouts.release(view, 9)
	Callouts.event(view, { Kind = "DeflectSpark", Source = 1, Target = 9, Value = 0 })
	check((view.Text.Text == "PARRY!") == case[2], if case[2] then "called off, his warning no longer keeps PARRY! away" else "another foe's warning stays")
end
later(view)

-- 6. A live CRITICAL line (PARRY!, POSTURE BROKEN) is not replaced by COUNTER; once it has gone, COUNTER shows.
later(view)
Callouts.event(view, { Kind = "DeflectSpark", Source = 1, Target = 9, Value = 0 })
Callouts.event(view, { Kind = "CounterHit", Source = 1, Target = 9, Value = 20 })
check(view.Text.Text == "PARRY!", "a live PARRY! keeps the line over COUNTER")
do -- the blades met in the picture: no word over them, and the foe's bar is still told
	local quiet = newView()
	fighters[9].Model = {}
	met = fighters[9].Model
	check(Callouts.event(quiet, { Kind = "DeflectSpark", Source = 1, Target = 9, Value = 0 }) == 9 and quiet.Text.Text == "", "no PARRY! over blades that have met")
	met = nil
	Callouts.event(quiet, { Kind = "DeflectSpark", Source = 1, Target = 9, Value = 0 })
	check(quiet.Text.Text == "PARRY!", "the word stays where they have not")
end
later(view)
Callouts.event(view, { Kind = "StanceBreak", Source = 1, Target = 9, Value = 0 })
Callouts.event(view, { Kind = "CounterHit", Source = 1, Target = 9, Value = 20 })
check(string.find(view.Text.Text, "POSTURE BROKEN", 1, true) ~= nil, "a live POSTURE BROKEN keeps the line over COUNTER")
later(view)
Callouts.event(view, { Kind = "CounterHit", Source = 1, Target = 9, Value = 20 })
Callouts.event(view, { Kind = "CounterHit", Source = 1, Target = 9, Value = 20 })
check(view.Text.Text == "COUNTER", "a second counter-hit refreshes COUNTER")
Callouts.event(view, { Kind = "StanceBreak", Source = 1, Target = 9, Value = 0 })
check(string.find(view.Text.Text, "POSTURE BROKEN", 1, true) ~= nil, "a posture break after the counter still takes the line")

-- 7. A screen not laid out yet (height 0) leaves the label on the shared line rather than at a pixel guess.
local flat = newView()
flat.Gui.AbsoluteSize.Y = 0
Callouts.event(flat, { Kind = "CounterHit", Source = 1, Target = 9, Value = 20 })
check(flat.Text.Text == "COUNTER" and flat.Text.Position.Y.Scale == 0.34 and flat.Text.Position.Y.Offset == 0, "height 0: COUNTER stays on the shared 0.34 line")

-- 8. Wording lives in one place.
local _, inCallouts = string.gsub(source, '"COUNTER"', "")
local _, inCues = string.gsub(fs.readFile("src/shared/ContactCues.luau"), 'Text = "COUNTER"', "")
check(inCallouts == 0 and inCues == 1, "the COUNTER word is written once, in ContactCues.Counter")
check(string.find(source, 'if mine and event.Kind == "CounterHit" then counter(view)', 1, true) ~= nil, "COUNTER is called only from the player's own CounterHit")

-- 9. The red word (Workspace AsuraRedWord, off): on, only a grab or a sweep shouts PERILOUS, 8 of the 32 attacks. Every other answer is spelled out
-- its first three times, once for a whole string, in ivory and without the word.
do
	local Rules = require("../src/shared/BossEncounterRules")
	local all, red = 0, {}
	for _, list in require("../src/shared/BossAttackCatalog") do
		for _, move in list do
			all += 1
			if Rules.perilous(move.Kind) then if not table.find(red, move.Id) then table.insert(red, move.Id) end; check(move.Unblockable == true and select(2, Rules.classify(move.Kind)) ~= "Deflect", move.Id .. " is saved by a guard or a deflect") end
		end
	end
	table.sort(red)
	check(table.concat(red, " ") == "AbbotSweep AzureTail CrimsonEmbrace CryptHand FeralClaws RidgeMaw SlabSweep WingSweep", `{all} attacks, red: {table.concat(red, " ")}`)

	view = newView()
	Callouts.warn(view, "GLIDE OVER IT", 1, "[Space]", nil, true)
	check(view.Text.Text == "GLIDE OVER IT  ·  [Space]" and view.Text.TextColor3 == "Ivory", "a lesson is the order and its keys, not red")
	Callouts.warn(view, "SLIDE AWAY", 1, nil)
	check(view.Text.Text == "▲ PERILOUS — SLIDE AWAY ▲" and view.Text.TextColor3 == "Danger", "a red one takes its line")

	local function hud(on: boolean) -- the real CombatHud, its panels stubbed: returns what a cue makes the banner say
		local said, heard = {}, nil :: any
		local quiet = setmetatable({}, { __index = function() return function() return {} end end })
		local parts: { [string]: any } = {
			HudKit = quiet, ActionBar = quiet, EnemyBars = quiet, EdgeMarks = quiet,
			CombatCallouts = { new = function() return {} end, warn = function(_, call, _, hint, _, lesson) table.insert(said, { Call = call, Hint = hint, Red = not lesson }) end },
			TargetPlate = { new = function() return { Root = { Destroying = { Once = function() end } } } end },
			HudVisibility = { of = function() return { Combat = true } end },
			BossEncounterRules = Rules, TutorialRules = require("../src/shared/TutorialRules"),
		}
		local here: { [string]: any } = {
			script = env.script, require = function(name: any) return parts[name] end,
			game = { GetService = function(_, name: string)
				return if name == "Workspace" then { GetAttribute = function(_, key: string) return key == "AsuraRedWord" and on or nil end, GetServerTimeNow = function() return 0 end }
					else { WaitForChild = function() return { Shared = parent } end }
			end },
		}
		setmetatable(here, { __index = getfenv() })
		local Hud = luau.load(fs.readFile("src/client/Controllers/CombatHud.luau"), { debugName = "CombatHud", environment = here })() :: any
		local foe = { Model = { GetAttribute = function() return "Boss" end } }
		Hud.new({ OnEvent = function() return function() end end, OnCue = function(_, listener) heard = listener; return function() end end, Own = function() return nil end, Get = function() return foe end },
			{}, { Hint = function(_, c: string) return c end }, { Gui = {}, BossId = "Boss" })
		return said, function(kind: string, pulse: number?, move: string?)
			heard({ Kind = "Telegraph", Source = -1, Data = { kind = kind, counter = select(2, Rules.classify(kind)), impact = 1, pulse = pulse, move = move } })
		end
	end
	local said, cue = hud(true)
	for _ = 1, 5 do for pulse = 1, 4 do cue("PerilousCut", pulse) end end
	check(#said == 3 and said[1].Call == "DEFLECT IT" and said[1].Hint ~= nil and not said[1].Red, `five strings of four cuts are told {#said} times`)
	for _ = 1, 5 do cue("PerilousGrab", 1) end
	check(#said == 8 and said[8].Red and said[8].Call == "SLIDE AWAY" and said[8].Hint == nil, "a grab shouts every time, its keys only at first")
	cue("Shockwave", 1)
	check(#said == 9 and not said[9].Red and said[9].Call == "GLIDE OVER IT", "each answer has its own three")
	for _ = 1, 5 do for pulse = 1, 3 do cue("PerilousThrust", pulse, "LightningSpear") end end
	check(#said == 14 and not said[14].Red and said[14].Call == "DEFLECT IT" and said[14].Hint == nil, `the worst killers keep their order, once a string and without the word: {#said - 9} of 5`)
	for id in Rules.Kept do
		local found = false
		for _, list in require("../src/shared/BossAttackCatalog") do for _, move in list do if move.Id == id then found = true; check(not Rules.perilous(move.Kind), id .. " does not shout") end end end
		check(found, id .. " is a real attack")
	end
	said, cue = hud(false)
	for pulse = 1, 4 do cue("PerilousCut", pulse) end
	check(#said == 4 and said[4].Red, "off, everything shouts as before")
end

-- 10. The warning's line stays off the health and stamina plate, on the smallest window too (row C045).
do
	local Layout = require("../src/client/Controllers/HudLayout")
	for _, screen in { { 1096, 604 }, { 1280, 720 }, { 1920, 1080 } } do
		local w, h = screen[1], screen[2]
		local banner = { X = w / 2 - 260, Y = h * Callouts.WarnLine - 24, W = 520, H = 48 } -- its pop, a tenth of a second, reaches 8 px further
		for _, name in { "Vitals", "ActionBar" } do check(not Layout.overlaps(banner, Layout.rect(name, w, h)), string.format("%dx%d: the warning lies on %s", w, h, name)) end
	end
end

print(string.format("counter callout: %d passed, %d failed", passed, failed))
if failed > 0 then error("counter callout regression failed") end

--!nonstrict
-- M1-06 hand-off: a dialogue choice whose attribute check the player fails stays on the list, greyed, with the number
-- it needs. DialogueRules.requirement reads the check; the real DialogueView draws it with engine fakes.
-- Run from the project root: python3 tools/lune_compat.py tools/test_dialogue_requires.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local clock = require("@lune/task")
local Catalog = require("../src/shared/NarrativeCatalog")
local Dialogue = require("../src/shared/DialogueRules")
local Progress = require("../src/shared/ProgressionRules")
-- QuestRules needs engine types; its ledger number is read from source.
local ledgerWords = tonumber(string.match(fs.readFile("src/shared/QuestRules.luau"), "Words = (%d+)"))

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function load(path: string, environment: { [string]: any }): any
	return luau.load(fs.readFile(path), { debugName = path, environment = environment })()
end
local function identity(module: any): any return module end

-- 1. The rule, on its own.
local persuade
for _, c in Catalog.NPCs.FrightenedDigger.Nodes.LedgerCamp.Choices do
	if c.Action == "LedgerPersuade" then persuade = c end
end
check("the digger's persuade choice carries an ArcaneQi check", persuade ~= nil and persuade.Requires.Kind == "Attribute"
	and persuade.Requires.Name == "ArcaneQi")
check("the catalog's number is the one the server checks", persuade.Requires.Min == ledgerWords)

local met, short = Dialogue.requirement(persuade, { attributes = { ArcaneQi = 8 } })
check("ArcaneQi 8 fails the check with its number", met == false and short == "ArcaneQi 8 of 12")
met, short = Dialogue.requirement(persuade, { attributes = { ArcaneQi = 12 } })
check("ArcaneQi 12 meets it, with no line", met == true and short == nil)
met, short = Dialogue.requirement(persuade, { attributes = { ArcaneQi = 40 } })
check("more than enough meets it", met == true and short == nil)
met, short = Dialogue.requirement(persuade, nil)
check("no view reads as 0, never as met", met == false and short == "ArcaneQi 0 of 12")
met, short = Dialogue.requirement(persuade, { attributes = { ArcaneQi = 9.7 } })
check("a fractional value is floored, as the server floors it", met == false and short == "ArcaneQi 9 of 12")
met, short = Dialogue.requirement({ Label = "Farewell", Close = true }, { attributes = {} })
check("a choice with no check is met", met == true and short == nil)
met, short = Dialogue.requirement({ Label = "x", Requires = { Kind = "Flag", Set = "LedgerFromDigger" } }, { attributes = {} })
check("a flag check is left to the server (drawn as today)", met == true and short == nil)

-- 2. The real DialogueView: the short choice is greyed with its number; the others are unchanged and live.
local items: { any } = {}
local UiKit = { Theme = { Muted = "Muted", Gold = "Gold", Ivory = "Ivory", Ink = "Ink", Ember = "Ember", Edge = "Edge", Surface = "Surface", BodyFont = "Body", TitleFont = "Title" } }
function UiKit.button(_parent, text, variant, run) local b = { Kind = "Button", Text = text, Variant = variant, Run = run, Enabled = true }; table.insert(items, b); return b end
function UiKit.setEnabled(b, on) b.Enabled = on end
local Kit = { label = function(_parent, text, _size, _font, color) local n = { Kind = "Note", Text = text, Color = color }; table.insert(items, n); return n end }
local Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function(_, key) return key end }) end })
local function dim(...) return { ... } end
local View = load("src/client/Controllers/DialogueView.luau", {
	game = { GetService = function(_, name) assert(name == "ReplicatedStorage", name); return { AsurasPath = { Shared = {
		NarrativeCatalog = Catalog, DialogueRules = Dialogue, ProgressionRules = Progress, LevelPreview = {}, ForgeQuote = {}, EffectsPreference = {},
	} } } end },
	script = { Parent = { HudKit = Kit, UiKit = UiKit, ArmorView = {}, CodexView = {} } },
	require = identity, task = clock, Enum = Enum, Vector2 = { new = dim }, UDim2 = { new = dim },
})
local function render(qi: number): ({ any }, { any })
	table.clear(items)
	local v = { Title = {}, Status = {}, Subtitle = { FindFirstChildOfClass = function() return nil end }, List = { GetChildren = function() return {} end },
		Buttons = {}, Links = {}, Enabled = {}, Locked = false, Serial = 0, Order = 0 }
	local sent = {}
	View.render(v, { npc = "FrightenedDigger", node = "LedgerCamp", view = { qi = 0, sovereigns = 0, attributes = { ArcaneQi = qi } } },
		function(packet) table.insert(sent, packet) end)
	return items, sent
end
local choices = Catalog.NPCs.FrightenedDigger.Nodes.LedgerCamp.Choices
local index = table.find(choices, persuade)
local drawn, sent = render(8)
local button = drawn[index]
check("short of the check, the choice is drawn greyed with its number",
	button.Kind == "Button" and button.Text == persuade.Label .. "\nArcaneQi 8 of 12" and button.Enabled == false)
local others = true
for i, c in choices do
	if i ~= index and (drawn[i].Text ~= c.Label or drawn[i].Enabled ~= true) then others = false end
end
check("every other choice keeps its label and stays live", others and #drawn == #choices)
check("nothing is sent by drawing", #sent == 0)
drawn, sent = render(12)
button = drawn[index]
check("with ArcaneQi 12 the choice reads as before and is live", button.Text == persuade.Label and button.Enabled == true)
button.Run()
check("pressing it sends the same Choose packet as before", #sent == 1 and sent[1].action == "Choose" and sent[1].index == index)

print(string.format("dialogue requires: %d passed, %d failed", passed, failed))
if failed > 0 then error("dialogue requires failed") end

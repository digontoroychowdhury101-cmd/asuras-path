local fs = require("@lune/fs")
local luau = require("@lune/luau")
local ClearedGround = require("../src/shared/ClearedGround")
local Progression = require("../src/shared/ProgressionRules")
local Preview = require("../src/shared/LevelPreview")
local Store = require("../src/server/ProfileStore")

local passed, failed = 0, 0
local function check(name: string, ok: boolean)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end

local base = Store.DefaultSouls().attributes
local health = Preview.benefits(base, "Vigor", 0)[1]
local posture = Preview.benefits(base, "Endurance", 0)[2]
for _, case in { { 0, 0, 0 }, { 3, 0, 0 }, { 4, 6, 3 }, { 8, 12, 6 }, { 24, 36, 18 }, { 40, 36, 18 } } do
	local count, bonusHP, bonusPosture = case[1], case[2], case[3]
	local souls = Store.DefaultSouls()
	local flags = souls.world.minibosses :: { [string]: boolean }
	for i = 1, count do
		flags["Guard" .. i] = true
	end
	local server = Store.DeriveStats(souls)
	local hp = Preview.benefits(base, "Vigor", 0, count)[1]
	local poise = Preview.benefits(base, "Endurance", 0, count)[2]
	check(count .. " beads add " .. bonusHP .. " HP before and after leveling",
		hp.Before == health.Before + bonusHP and hp.After == health.After + bonusHP)
	check(count .. " beads add " .. bonusPosture .. " posture before and after leveling",
		poise.Before == posture.Before + bonusPosture and poise.After == posture.After + bonusPosture)
	check(count .. " beads match server health and posture", hp.Before == server.MaxHP and poise.Before == server.PostureCapacity)
end

local previousLines = {
	Vigor = "Max HP 100 → 106  ·  Rally recovery 100.0% → 101.5%",
	Endurance = "Stamina 100 → 102.5  ·  Posture 100 → 101.5",
}
for attribute, expected in previousLines do
	check(attribute .. " keeps its old preview with zero or omitted beads",
		Preview.line(base, attribute, 0, 0) == expected and Preview.line(base, attribute, 0) == expected)
end

local function folder(children)
	function children:WaitForChild(name)
		return assert(self[name], name)
	end
	return children
end

local shared = folder({ ClearedGround = ClearedGround, ProgressionRules = Progression, LevelPreview = Preview })
local replicatedStorage = folder({ AsurasPath = folder({ Shared = shared }) })
local ascension = luau.load(fs.readFile("src/client/Controllers/AltarAscension.luau"), { environment = {
	game = { GetService = function(_, name) assert(name == "ReplicatedStorage", name) return replicatedStorage end },
	script = { Parent = folder({ HudKit = {}, UiKit = { Theme = {}, setEnabled = function() end } }) },
	require = function(module) return module end,
} })()

local view = { Header = {}, Quote = {}, Beads = {}, Rows = {
	Vigor = { Value = {}, Result = {}, Plus = {} },
	Endurance = { Value = {}, Result = {}, Plus = {} },
} }
local player = { GetAttribute = function(_, name) return nil end }
ascension.refresh(view, player)
check("a missing cleared-guard attribute shows zero beads", view.Beads.Text == "Vow beads 0 · next at 4")
check("the altar uses the old preview without any flags",
	view.Rows.Vigor.Result.Text == previousLines.Vigor and view.Rows.Endurance.Result.Text == previousLines.Endurance)

local flags = { "HollowBellWarden" }
function player:GetAttribute(name)
	if name == ClearedGround.Attribute then return table.concat(flags, ",") end
	return nil
end
for i = 2, 5 do
	flags[i] = "Guard" .. i
end
ascension.refresh(view, player)
check("five flags including the Warden show the next step", view.Beads.Text == "Vow beads 5 · next at 8")
check("the altar feeds that same count into both preview rows",
	view.Rows.Vigor.Result.Text == "Max HP 106 → 112  ·  Rally recovery 100.0% → 101.5%"
		and view.Rows.Endurance.Result.Text == "Stamina 100 → 102.5  ·  Posture 103 → 104.5")

for i = 6, 24 do
	flags[i] = "Guard" .. i
end
ascension.refresh(view, player)
check("the cap shows all steps", view.Beads.Text == "Vow beads 24 · all steps")

print(string.format("vow bead display: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("vow bead display checks failed")
end

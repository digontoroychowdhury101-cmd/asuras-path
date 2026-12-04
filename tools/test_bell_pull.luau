--!strict
-- The bell-rope pull (STYL trial): its key times against BellSwing's strikes.
local BellPull = require("../src/shared/BellPull")

local passed, failed = 0, 0
local function check(name: string, condition: boolean)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end

local great = BellPull.firstStrike("GreatBell")
local mourning = BellPull.firstStrike("MourningBell")
check("great bell strikes after one pull", great ~= nil)
check("mourning bell strikes after one pull", mourning ~= nil)
check("great bell first strike near 0.83 s", great ~= nil and math.abs(great - 0.83) < 0.02)
check("mourning bell first strike near 0.42 s", mourning ~= nil and math.abs(mourning - 0.42) < 0.02)
check("pull lands before the great bell strikes", BellPull.pullLeadsStrike("GreatBell"))
check("pull lands before the mourning bell strikes", BellPull.pullLeadsStrike("MourningBell"))
check("recoil key matches the great bell strike", great ~= nil and math.abs(BellPull.keys.recoil - great) < 0.03)
check("settle key matches the mourning bell strike", mourning ~= nil and math.abs(BellPull.keys.settle - mourning) < 0.03)
check("unknown bell has no strike", BellPull.firstStrike("NoSuchBell") == nil)
check("unknown bell never leads", not BellPull.pullLeadsStrike("NoSuchBell"))

local order = { "reach", "rise", "pull", "settle", "recoil", "release", "neutral" }
for i = 2, #order do
	check(order[i] .. " follows " .. order[i - 1], (BellPull.keys :: any)[order[i]] > (BellPull.keys :: any)[order[i - 1]])
end
check("clip ends at neutral", BellPull.length == BellPull.keys.neutral)
check("clip is short enough not to block movement", BellPull.length <= 1.6)

check("bell prompt recognised", BellPull.isBellPrompt("OssuaryBellPrompt"))
check("other prompts ignored", not BellPull.isBellPrompt("DialoguePrompt"))
local id = BellPull.animationId
check("animation id is nil or an owned asset id", id == nil or string.match(id, "^rbxassetid://%d+$") ~= nil)

print(string.format("test_bell_pull: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("test_bell_pull failed")
end

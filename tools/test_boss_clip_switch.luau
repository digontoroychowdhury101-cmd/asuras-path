-- The clips made for one body of a boss: they reach him only while he wears it, and then go before the clip of the same name that all share.
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local source = string.gsub(fs.readFile("src/server/Services/BossAppearance.luau"), "\r\n", "\n")
local first = assert(string.find(source, "function Appearance.bindAnimations", 1, true), "bindAnimations is gone")
local last = select(2, assert(string.find(source, "\nend\n", first, true)))
local wears: string? = nil -- the body BossSkin.resolve gives him
local make = luau.load("local Appearance, AnimationRules, Skin, Enum = ...\n" .. string.sub(source, first, last) .. "\nreturn Appearance.bindAnimations")
local bind = make({}, {
	validId = function(id) return type(id) == "string" and string.match(id, "^rbxassetid://%d+$") ~= nil end,
	resolve = function() return { Source = "None" } end,
}, { resolve = function() return if wears then { Name = wears } else nil, {} end }, { HumanoidRigType = { R6 = "R6" } })

local function thing(class: string, name: string, id: string?, children: { any }?)
	return { Name = name, AnimationId = id, IsA = function(_, asked) return asked == class end, GetChildren = function() return table.clone(children or {}) end,
		FindFirstChild = function(_, asked) for _, child in children or {} do if child.Name == asked then return child end end; return nil end }
end
local function bound(look: string, folder: any)
	local has: { [string]: any } = { AsuraLookKey = look }
	bind({ GetAttribute = function(_, name) return has[name] end, SetAttribute = function(_, name, value) has[name] = value end,
		FindFirstChildOfClass = function() return nil end }, { FindFirstChild = function() return folder end })
	return has
end

local passed, failed = 0, 0
local function check(what: string, ok: boolean)
	if ok then passed += 1 else failed += 1; print("FAIL " .. what) end
end

-- the shelf stands before today's clip on purpose: the order in the folder must not decide
local shelf = thing("Folder", "Abbot_P1_V1", nil, {
	thing("Animation", "Abbot_P1_Idle", "rbxassetid://2"), thing("Animation", "Abbot_P1_Cut", "rbxassetid://3"),
	thing("Animation", "Abbot_P1_Bad", "rbxassetid://"), thing("Animation", "Other_P1_Idle", "rbxassetid://4") })
local folder = thing("Folder", "AsuraBossAnimations", nil, { shelf, thing("Animation", "Abbot_P1_Idle", "rbxassetid://1"), thing("Animation", "Abbot_P1_Walk", "rbxassetid://5") })

for _, off in { "no body", "today's body" } do
	wears = if off == "no body" then nil else "Abbot_P1"
	local has = bound("Abbot", folder)
	check(off .. ": today's stance stays", has.AsuraBossAnimation_Abbot_P1_Idle == "rbxassetid://1")
	check(off .. ": a new clip does not reach him", has.AsuraBossAnimation_Abbot_P1_Cut == nil)
	check(off .. ": his other clips stay", has.AsuraBossAnimation_Abbot_P1_Walk == "rbxassetid://5")
end
wears = "Abbot_P1_V1"
local has = bound("Abbot", folder)
check("new body: the new stance goes before today's", has.AsuraBossAnimation_Abbot_P1_Idle == "rbxassetid://2")
check("new body: the new clip reaches him", has.AsuraBossAnimation_Abbot_P1_Cut == "rbxassetid://3")
check("new body: a clip nobody made anew stays", has.AsuraBossAnimation_Abbot_P1_Walk == "rbxassetid://5")
check("new body: a clip without a number is left out", has.AsuraBossAnimation_Abbot_P1_Bad == nil)
check("new body: another boss's clip never reaches him", has.AsuraBossAnimation_Other_P1_Idle == nil)
check("without a folder of its own, all works as before", bound("Abbot", thing("Folder", "x", nil, { thing("Animation", "Abbot_P1_Idle", "rbxassetid://1") })).AsuraBossAnimation_Abbot_P1_Idle == "rbxassetid://1")

print(string.format("boss clip switch: %d passed, %d failed", passed, failed))
if failed > 0 then error("boss clip switch failed") end

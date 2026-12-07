--!nonstrict
-- Pure checks of src/shared/LookRules.luau, the LookIntent packet and look rules shared by LookService and
-- the customisation screen. No Roblox and no Lune APIs.
-- Run from the project root: python3 tools/lune_compat.py tools/test_look_rules.luau
local Rules = require("../src/shared/LookRules")

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end

local function look(skin, hair, wrap, accessory)
	return { Skin = skin, Hair = hair, Wrap = wrap, Accessory = accessory }
end
local BASE = look("Skin_Tan", "Hair_Crop", "Wrap_White", "Accessory_None")

-- Constants the client and server both read.
check("remote is LookIntent", Rules.Remote == "LookIntent")
check("four slots in order", #Rules.Slots == 4 and Rules.Slots[1] == "Skin" and Rules.Slots[2] == "Hair"
	and Rules.Slots[3] == "Wrap" and Rules.Slots[4] == "Accessory")
check("limits", Rules.Limits.PreviewPerSecond == 4 and Rules.Limits.PreviewBurst == 6 and Rules.Limits.ApplyGap == 1)
check("module is frozen", table.isfrozen(Rules) and table.isfrozen(Rules.Slots) and table.isfrozen(Rules.Limits))

-- packet: actions without a look.
for _, name in { "Open", "Cancel" } do
	local action, l = Rules.packet({ action = name })
	check(name .. " packet accepted with no look", action == name and l == nil)
	check(name .. " packet with a look key refused", Rules.packet({ action = name, look = BASE }) == nil)
	check(name .. " packet with an extra key refused", Rules.packet({ action = name, extra = 1 }) == nil)
end

-- packet: actions with a look.
for _, name in { "Preview", "Apply" } do
	local action, l = Rules.packet({ action = name, look = BASE })
	check(name .. " packet accepted", action == name and l ~= nil and Rules.same(l, BASE))
	check(name .. " packet returns a fresh table", l ~= BASE)
	check(name .. " without a look refused", Rules.packet({ action = name }) == nil)
	check(name .. " with an extra top-level key refused", Rules.packet({ action = name, look = BASE, x = true }) == nil)
	local extraSlot = table.clone(BASE); extraSlot.Trunks = "Trunks_Black"
	check(name .. " with a fifth slot refused", Rules.packet({ action = name, look = extraSlot }) == nil)
	local missing = table.clone(BASE); missing.Hair = nil
	check(name .. " with a missing slot refused", Rules.packet({ action = name, look = missing }) == nil)
	check(name .. " with a non-table look refused", Rules.packet({ action = name, look = "Skin_Tan" }) == nil)
	local numeric = table.clone(BASE); numeric.Skin = 5
	check(name .. " with a number id refused", Rules.packet({ action = name, look = numeric }) == nil)
	local tabled = table.clone(BASE); tabled.Wrap = { "Wrap_White" }
	check(name .. " with a table id refused", Rules.packet({ action = name, look = tabled }) == nil)
	local empty = table.clone(BASE); empty.Accessory = ""
	check(name .. " with an empty id refused", Rules.packet({ action = name, look = empty }) == nil)
	local long = table.clone(BASE); long.Skin = string.rep("a", 65)
	check(name .. " with a 65-character id refused", Rules.packet({ action = name, look = long }) == nil)
	local edge = table.clone(BASE); edge.Skin = string.rep("a", 64)
	check(name .. " with a 64-character id accepted", Rules.packet({ action = name, look = edge }) == name)
	local symbol = table.clone(BASE); symbol.Hair = "Hair Crop"
	check(name .. " with a space in an id refused", Rules.packet({ action = name, look = symbol }) == nil)
	local array = { "Skin_Tan", "Hair_Crop", "Wrap_White", "Accessory_None" }
	check(name .. " with an array look refused", Rules.packet({ action = name, look = array }) == nil)
end

-- packet: bad shapes.
check("non-table packet refused", Rules.packet("Open") == nil and Rules.packet(nil) == nil and Rules.packet(4) == nil)
check("unknown action refused", Rules.packet({ action = "Buy" }) == nil)
check("non-string action refused", Rules.packet({ action = 1 }) == nil)
check("missing action refused", Rules.packet({ look = BASE }) == nil)
check("lower-case action refused", Rules.packet({ action = "open" }) == nil)

-- allowed.
local catalog = {
	Skin_Tan = { id = "Skin_Tan", slot = "Skin" },
	Skin_Deep = { id = "Skin_Deep", slot = "Skin" },
	Hair_Crop = { id = "Hair_Crop", slot = "Hair" },
	Hair_Sweep = { id = "Hair_Sweep", slot = "Hair" },
	Wrap_White = { id = "Wrap_White", slot = "Wrap" },
	Wrap_Gold = { id = "Wrap_Gold", slot = "Wrap" },
	Accessory_None = { id = "Accessory_None", slot = "Accessory" },
	Trunks_Black = { id = "Trunks_Black", slot = "Trunks" },
}
local owned = { Skin_Tan = true, Skin_Deep = true, Hair_Crop = true, Hair_Sweep = true, Wrap_White = true,
	Accessory_None = true, Trunks_Black = true }
local ok, err = Rules.allowed(BASE, catalog, owned)
check("owned look allowed", ok == true and err == nil)
ok, err = Rules.allowed(look("Skin_Pale", "Hair_Crop", "Wrap_White", "Accessory_None"), catalog, owned)
check("unknown id refused with its slot", ok == false and err == "Unknown look: Skin")
ok, err = Rules.allowed(look("Skin_Tan", "Trunks_Black", "Wrap_White", "Accessory_None"), catalog, owned)
check("an id of another slot refused", ok == false and err == "Unknown look: Hair")
ok, err = Rules.allowed(look("Skin_Tan", "Hair_Crop", "Wrap_Gold", "Accessory_None"), catalog, owned)
check("unowned id refused", ok == false and err == "Not yet earned: Wrap")
local falsy = table.clone(owned); falsy.Wrap_White = false
ok, err = Rules.allowed(BASE, catalog, falsy)
check("owned = false counts as unowned", ok == false and err == "Not yet earned: Wrap")
check("no owned table refuses", (Rules.allowed(BASE, catalog, nil)) == false)

-- saved.
local defaults = BASE
local saved = Rules.saved({ Skin = "Skin_Deep", Hair = "Hair_Sweep", Wrap = "Wrap_Gold", Accessory = "Accessory_None", Trunks = "T" }, defaults)
check("saved copies the four slots", Rules.same(saved, look("Skin_Deep", "Hair_Sweep", "Wrap_Gold", "Accessory_None")))
check("saved drops other slots", saved.Trunks == nil)
saved = Rules.saved({ Skin = "Skin_Deep" }, defaults)
check("saved fills missing slots from defaults", Rules.same(saved, look("Skin_Deep", "Hair_Crop", "Wrap_White", "Accessory_None")))
saved = Rules.saved({ Skin = 7, Hair = "", Wrap = string.rep("w", 65), Accessory = "Accessory_None" }, defaults)
check("saved replaces bad ids with defaults", Rules.same(saved, defaults))
check("saved of nil is the defaults", Rules.same(Rules.saved(nil, defaults), defaults))
check("saved returns a fresh table", Rules.saved(defaults, defaults) ~= defaults)

-- merge.
local equipped = { Trunks = "Trunks_Black", Gloves = "Gloves_Red", Taunt = "Taunt_Bow", Skin = "Skin_Tan", Hair = "Hair_Crop",
	Wrap = "Wrap_White", Accessory = "Accessory_None" }
local merged = Rules.merge(equipped, look("Skin_Deep", "Hair_Sweep", "Wrap_Gold", "Accessory_None"))
check("merge lays the look over", merged.Skin == "Skin_Deep" and merged.Hair == "Hair_Sweep" and merged.Wrap == "Wrap_Gold")
check("merge keeps trunks, gloves and taunt", merged.Trunks == "Trunks_Black" and merged.Gloves == "Gloves_Red" and merged.Taunt == "Taunt_Bow")
check("merge does not touch the equipped table", equipped.Skin == "Skin_Tan" and merged ~= equipped)
local fromNil = Rules.merge(nil, BASE)
check("merge of nil equipped is just the look", fromNil.Skin == "Skin_Tan" and fromNil.Trunks == nil)

-- same.
check("same on equal looks", Rules.same(BASE, table.clone(BASE)))
check("same spots one slot", not Rules.same(BASE, look("Skin_Tan", "Hair_Crop", "Wrap_White", "Accessory_Other")))
check("same with nil", Rules.same(nil, nil) and not Rules.same(BASE, nil) and not Rules.same(nil, BASE))
check("same ignores other keys", Rules.same(BASE, equipped))

-- options.
local skins = Rules.options("Skin", catalog, owned)
check("options lists owned ids of the slot, sorted", #skins == 2 and skins[1] == "Skin_Deep" and skins[2] == "Skin_Tan")
local wraps = Rules.options("Wrap", catalog, owned)
check("options leaves out unowned", #wraps == 1 and wraps[1] == "Wrap_White")
check("options of nil owned is empty", #Rules.options("Skin", catalog, nil) == 0)
check("options of an unknown slot is empty", #Rules.options("Cape", catalog, owned) == 0)

-- order.
local ordered = Rules.order({ "Skin_Tan", "Skin_Pale", "Skin_Deep" }, "Skin", catalog, owned)
check("order follows the curated list and skips unknown ids", #ordered == 2 and ordered[1] == "Skin_Tan" and ordered[2] == "Skin_Deep")
ordered = Rules.order({ "Hair_Sweep" }, "Hair", catalog, owned)
check("order appends owned ids the list missed", #ordered == 2 and ordered[1] == "Hair_Sweep" and ordered[2] == "Hair_Crop")
ordered = Rules.order({ "Wrap_Gold", "Wrap_White" }, "Wrap", catalog, owned)
check("order leaves out unowned curated ids", #ordered == 1 and ordered[1] == "Wrap_White")
ordered = Rules.order({ "Hair_Crop", "Skin_Tan" }, "Hair", catalog, owned)
check("order leaves out ids of another slot", #ordered == 2 and ordered[1] == "Hair_Crop" and ordered[2] == "Hair_Sweep")
check("order of nil owned is empty", #Rules.order({ "Skin_Tan" }, "Skin", catalog, nil) == 0)
ordered = Rules.order({}, "Skin", catalog, owned)
check("order with no curated list is options", #ordered == 2 and ordered[1] == "Skin_Deep" and ordered[2] == "Skin_Tan")

-- route: rows 1..4, Apply 5, Cancel 6.
local function route(focus, step)
	local f, a = Rules.route(focus, step, 4)
	return f, a
end
local function is(focus, step, wantFocus, wantAction)
	local f, a = route(focus, step)
	check(string.format("route %d %s -> %d %s", focus, step, wantFocus, tostring(wantAction)), f == wantFocus and a == wantAction)
end
is(1, "Up", 1, nil)
is(3, "Up", 2, nil)
is(5, "Up", 4, nil)
is(6, "Up", 4, nil)
is(1, "Down", 2, nil)
is(4, "Down", 5, nil)
is(5, "Down", 5, nil)
is(6, "Down", 6, nil)
is(2, "Left", 2, "Prev")
is(2, "Right", 2, "Next")
is(5, "Left", 6, nil)
is(6, "Left", 6, nil)
is(6, "Right", 5, nil)
is(5, "Right", 5, nil)
is(3, "Confirm", 5, nil)
is(5, "Confirm", 5, "Apply")
is(6, "Confirm", 6, "Cancel")
is(1, "Back", 1, "Cancel")
is(5, "Back", 5, "Cancel")
is(6, "Back", 6, "Cancel")
is(2, "Jump", 2, nil)

-- take: a token bucket refilling `rate` per second up to `burst`.
local bucket = { tokens = 2, time = 0 }
check("take spends a token", Rules.take(bucket, 0, 4, 6) and bucket.tokens == 1)
check("take spends the last token", Rules.take(bucket, 0, 4, 6) and bucket.tokens == 0)
check("take refuses when empty", not Rules.take(bucket, 0, 4, 6) and bucket.tokens == 0)
check("take refuses a quarter-token too early", not Rules.take(bucket, 0.2, 4, 6))
check("take refills at the rate", Rules.take(bucket, 0.25, 4, 6) and math.abs(bucket.tokens) < 1e-9)
check("take refills to the burst and no further", Rules.take(bucket, 100, 4, 6) and bucket.tokens == 5)
local back = { tokens = 0, time = 10 }
check("a clock going back never refills or drains", not Rules.take(back, 5, 4, 6) and back.tokens == 0 and back.time == 5)
local burst = { tokens = 6, time = 0 }
local taken = 0
for _ = 1, 10 do
	if Rules.take(burst, 0, 4, 6) then taken += 1 end
end
check("a burst of ten at one instant takes six", taken == 6)

print(string.format("look rules: %d passed, %d failed", passed, failed))
if failed > 0 then error("look rules checks failed") end

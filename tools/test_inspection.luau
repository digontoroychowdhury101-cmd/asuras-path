--!nonstrict
-- Item inspection plans, offline: the preset order per kind, part sorting, drag and zoom limits, and the reference timings
-- (outputs/research/inspection/VIDEO_ANALYSIS.md). The Roblox controller and stage need Studio; they are not run here.
-- Run from the project root: work/bin/luau/luau tools/test_inspection.luau
local Shots = require("../src/client/Controllers/InspectionShots")

local passed, failed = 0, 0
local function check(name, ok)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function near(a, b, eps) return math.abs(a - b) <= (eps or 1e-9) end
local function same(a, b)
	if #a ~= #b then return false end
	for i = 1, #a do if a[i] ~= b[i] then return false end end
	return true
end

-- 1. Preset order per kind. Weapons show the reference strip order after the overview.
check("weapon presets run overview then Blade, Collar, Guard, Grip, Pommel",
	same(Shots.order("Weapon"), { "Whole", "Blade", "Collar", "Guard", "Grip", "Pommel" }))
check("armour presets run overview then Torso, Arms, Legs", same(Shots.order("Armor"), { "Whole", "Torso", "Arms", "Legs" }))
check("an item has the overview only", same(Shots.order("Item"), { "Whole" }))
check("an unknown kind is treated as an item", same(Shots.order("Mystery"), { "Whole" }))
check("the overview always comes first", Shots.order("Weapon")[1] == "Whole" and Shots.order("Armor")[1] == "Whole")

-- 2. Every preset is a real lens with the reference lens and reference timings.
for _, kind in { "Weapon", "Armor", "Item" } do
	for _, name in Shots.order(kind) do
		local lens = Shots.lens(kind, name)
		check(kind .. "/" .. name .. " names itself", lens.Name == name)
		check(kind .. "/" .. name .. " uses the 44 degree reference lens", lens.Fov == 44)
		check(kind .. "/" .. name .. " has finite angles", lens.Yaw == lens.Yaw and lens.Pitch == lens.Pitch and math.abs(lens.Yaw) <= 90 and math.abs(lens.Pitch) <= 90)
		if name == "Whole" then
			check(kind .. " overview pulls back on a quartic ease-out", lens.Settle == "Out")
			check(kind .. " overview takes about 0.7 s", near(lens.Duration, 0.7))
		else
			check(kind .. "/" .. name .. " uses a sine in-out move", lens.Settle == "InOut")
			check(kind .. "/" .. name .. " moves in about 0.8 s", near(lens.Duration, 0.8))
		end
	end
end
check("an unknown preset name falls back to the overview", Shots.lens("Weapon", "Nope").Name == "Whole")

-- 3. Part sorting. Specific pieces win over broad ones.
local weapon = {
	{ "Blade", "Blade" }, { "HonedEdge", "Blade" }, { "SickleBlade", "Blade" },
	{ "Collar", "Collar" }, { "Habaki", "Collar" }, { "Ferrule", "Collar" },
	{ "Guard", "Guard" }, { "CrossGuard", "Guard" }, { "DragonMouth", "Guard" },
	{ "Grip", "Grip" }, { "GripWrap", "Grip" }, { "Binding", "Grip" },
	{ "Pommel", "Pommel" }, { "Counterweight", "Pommel" },
	{ "Tassel", nil }, { "BackSpine", nil }, { "Catalyst", nil },
}
for _, case in weapon do
	check("weapon part " .. case[1] .. " sorts to " .. tostring(case[2]), Shots.slotOf("Weapon", case[1]) == case[2])
end
local armour = {
	{ "Torso", "Torso" }, { "LeftArm", "Arms" }, { "RightHand", "Arms" },
	{ "LeftLeg", "Legs" }, { "RightFoot", "Legs" }, { "Head", nil },
}
for _, case in armour do
	check("armour bone " .. case[1] .. " sorts to " .. tostring(case[2]), Shots.slotOf("Armor", case[1]) == case[2])
end
check("an item has no part slots", Shots.slotOf("Item", "Blade") == nil)

-- 4. Drag orbit: yaw turns with the pointer, pitch is clamped to +-1 radian.
local yaw, pitch = Shots.drag(0, 0, 100, 0)
check("dragging right turns the model left by 0.9 rad per 100 px", near(yaw, -0.9, 1e-9) and pitch == 0)
local _, low = Shots.drag(0, 0, 0, 1e6)
local _, high = Shots.drag(0, 0, 0, -1e6)
check("dragging down a long way clamps the pitch at -1 rad", low == -1)
check("dragging up a long way clamps the pitch at +1 rad", high == 1)

-- 5. Zoom: clamped range, buttons and wheel step the same way, and zoom out pulls the camera back.
check("zoom clamps at the near limit", near(Shots.zoom(1, 0.001), Shots.ZoomMin, 1e-9))
check("zoom clamps at the far limit", near(Shots.zoom(1, 100), Shots.ZoomMax, 1e-9))
check("zoom keeps an in-range value", near(Shots.zoom(1, 1), 1, 1e-9))
check("the zoom-out button steps out by 1.28", near(Shots.zoom(1, Shots.ZoomButton), 1.28, 1e-9))
check("depth is zero at rest", near(Shots.depth(1), 0, 1e-12))
check("zooming out pulls the camera back", Shots.depth(2) > 0)
check("zooming in brings the camera forward", Shots.depth(0.5) < 0)
check("the arrows turn 18 degrees", near(Shots.ArrowStep, math.pi / 10, 1e-12))

-- 6. The shot plan is read-only.
check("the plan module is frozen", not pcall(function() Shots.ArrowStep = 1 end))

print(string.format("inspection: %d passed, %d failed", passed, failed))
if failed > 0 then error("inspection regression failed") end

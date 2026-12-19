--!strict
-- Lune regression: the forged hotbar slot (docs/reference/creator-videos-2026-12-10/03_hotbar.md, item 1).
-- Builds a real Hotbar.slot with HudForge, MoveIcons, IconShapes, HudKit and SakuraKit on Lune's Roblox instances,
-- then measures the spec: square 52 px, three-row border, studs, notches, corner-weighted vignette, halo and the pip.
-- Run: python3 tools/lune_compat.py tools/test_hotbar.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local passed, failed = 0, 0
local function check(ok: boolean, message: string)
	if ok then passed += 1 else failed += 1; print("FAIL " .. message) end
end

local function u(v: any): string -- Lune's UDim2 has no ==; compare by components
	return string.format("%g,%g,%g,%g", v.X.Scale, v.X.Offset, v.Y.Scale, v.Y.Offset)
end
local function same(a: any, b: any): boolean return u(a) == u(b) end

local loaded: { [string]: any } = {}
local env: { [string]: any } = {}
local function load(name: string): any
	if loaded[name] == nil then
		local path = if name == "InputMap" then "src/shared/InputMap.luau" else "src/client/Controllers/" .. name .. ".luau"
		loaded[name] = luau.load(fs.readFile(path), { debugName = path, environment = env })()
	end
	return loaded[name]
end
-- Stubs: tweens land at once, motion is full, two test spells, and a flask count the test sets.
local SPELLS = { Bolt = { Discipline = "CelestialThunder", Cooldown = 10, QiCost = 20 } }
loaded.EffectsPreference = { motion = function(m: number) return m end }
loaded.SpellSchema = { get = function(id: string) return SPELLS[id] end }
local flasks = 2
local folder = {}
function folder.WaitForChild(_, name: string) return folder[name] or name end
folder.Shared, folder.Simulation, folder.AsurasPath = { EffectsPreference = "EffectsPreference" }, folder, folder
local services = {
	TweenService = { Create = function(_, target: any, _info: any, props: any)
		return { Play = function() for k, v in props do target[k] = v end end, Completed = { Once = function() end } }
	end },
	ReplicatedStorage = folder,
	Players = { LocalPlayer = { GetAttribute = function() return flasks end } },
	Workspace = { GetPropertyChangedSignal = function() return { Connect = function() return { Disconnect = function() end } end } end },
}
env.script = { Parent = { WaitForChild = function(_, name: string) return name end } }
env.require = load
env.game = { GetService = function(_, name: string) return services[name] or {} end }
env.TweenInfo = { new = function() return {} end }
for _, name in { "Instance", "Color3", "Vector2", "UDim2", "UDim", "Enum", "NumberSequence", "NumberSequenceKeypoint", "ColorSequence", "ColorSequenceKeypoint" } do
	env[name] = (roblox :: any)[name]
end
setmetatable(env, { __index = getfenv() })

local Art = load("HotbarArt")
local shippedIcons = table.clone(Art.Icons)
for kind in Art.Icons do Art.Icons[kind] = "" end -- sections 1-9b pin the drawn glyphs; 9c puts the painted ids back
local Hotbar, Forge = load("Hotbar"), load("HudForge")
local C = Forge.Color
local gui = roblox.Instance.new("ScreenGui")
local slot = Hotbar.slot(gui, "Guard", "F")
local root, body = slot.Root, slot.Root:FindFirstChild("Body")

-- 1. Square, 52 px, its body in lacquer.
check(same(root.Size, roblox.UDim2.fromOffset(52, 52)) and root.BackgroundTransparency == 1, "slot is a 52 px square holder")
check(body ~= nil and same(body.Size, roblox.UDim2.fromScale(1, 1)) and body.BackgroundColor3 == C.Lacquer, "body fills the slot in lacquer")

-- 2. Three rows from the outside: lacquer (body), bronze (Inner's outer stroke at 1 px), lacquer (Inner), then the fill.
local inner = body:FindFirstChild("Inner")
local fill = inner and inner:FindFirstChild("Fill")
check(same(inner.Position, roblox.UDim2.fromOffset(2, 2)) and same(inner.Size, roblox.UDim2.new(1, -4, 1, -4)) and inner.BackgroundColor3 == C.Lacquer, "Inner is inset 2 px in lacquer")
check(slot.Rim.Parent == inner and slot.Rim.Color == C.Bronze and slot.Rim.Thickness == 1 and slot.Rim.Transparency == 0, "a solid 1 px bronze stroke rims Inner")
check(slot.Rim.ApplyStrokeMode == roblox.Enum.ApplyStrokeMode.Border, "the rim strokes the border, not text")
check(same(fill.Position, roblox.UDim2.fromOffset(1, 1)) and fill.BackgroundColor3 == C.Trough, "the trough fill sits 1 px inside Inner")

-- 3. Four 3 px bronze studs inset 3 px (one dark pixel inside the line, as in the video), two 2 px lacquer notches on each side at 30% and 70%.
local studs, notches = 0, {}
for _, child in body:GetChildren() do
	if child.Name == "Stud" and same(child.Size, roblox.UDim2.fromOffset(3, 3)) and child.BackgroundColor3 == C.Bronze then
		local x = child.Position.X.Scale * 52 + child.Position.X.Offset - child.AnchorPoint.X * 3
		local y = child.Position.Y.Scale * 52 + child.Position.Y.Offset - child.AnchorPoint.Y * 3
		if (x == 3 or x == 46) and (y == 3 or y == 46) then studs += 1 end
	elseif child.Name == "Notch" and child.BackgroundColor3 == C.Lacquer then
		local x, y = child.Position.X.Scale * 52 + child.Position.X.Offset, child.Position.Y.Scale * 52 + child.Position.Y.Offset
		table.insert(notches, { x, y })
	end
end
check(studs == 4, "four corner studs inset 3 px, a dark pixel inside the bronze line (got " .. studs .. ")")
local onLine = 0
for _, n in notches do -- each 2x2 notch must cover the bronze row (1 or 50) on its side
	if (n[2] == 0 or n[2] == 50 or n[1] == 0 or n[1] == 50) then onLine += 1 end
end
check(#notches == 8 and onLine == 8, "eight notches cut through the bronze line (got " .. #notches .. ")")

-- 4. Vignette: crossed black fades. Sample 6% in from the edge: midpoints 10-30% darker, corners 35-60% (spec pilot targets).
local function alphaAt(band: any, at: number): number
	local keys = band:FindFirstChildOfClass("UIGradient").Transparency.Keypoints
	for i = 2, #keys do
		if at <= keys[i].Time then
			local a, b = keys[i - 1], keys[i]
			return 1 - (a.Value + (b.Value - a.Value) * (at - a.Time) / (b.Time - a.Time))
		end
	end
	return 0
end
local vx, vy = fill:FindFirstChild("VignetteX"), fill:FindFirstChild("VignetteY")
check(vx and vy and vx.BackgroundColor3 == roblox.Color3.new(0, 0, 0) and vx:FindFirstChildOfClass("UIGradient").Rotation == 0
	and vy:FindFirstChildOfClass("UIGradient").Rotation == 90, "two crossed black vignette fades")
local mid, centre = alphaAt(vx, 0.06), alphaAt(vx, 0.5)
local corner = 1 - (1 - alphaAt(vx, 0.06)) * (1 - alphaAt(vy, 0.06))
check(mid >= 0.1 and mid <= 0.3, string.format("edge midpoints %.0f%% darker", mid * 100))
check(corner >= 0.35 and corner <= 0.6, string.format("corners %.0f%% darker", corner * 100))
check(centre == 0, "the centre stays clear")

-- 5. Halo: soft lacquer bands 5 px past each edge, behind the body, fading out to nothing (no hard line).
local hx, hy = root:FindFirstChild("HaloX"), root:FindFirstChild("HaloY")
check(hx and hy and same(hx.Size, roblox.UDim2.fromOffset(62, 52)) and same(hy.Size, roblox.UDim2.fromOffset(52, 62)), "halo reaches 5 px past each edge")
check(hx.ZIndex < body.ZIndex and hx.BackgroundColor3 == C.Lacquer, "halo sits behind the body")
check(alphaAt(hx, 0) == 0 and alphaAt(hx, 5 / 62) > 0.5, "halo fades from the slot edge to nothing")

-- 6. Pip: oval about 19% wide and 15% tall (±2%), centred 1 px below the bottom edge, ready in Bone with a lighter bead.
local pip = slot.Pip
local w, h = pip.Size.X.Offset, pip.Size.Y.Offset
check(math.abs(w / 52 - 0.19) <= 0.02 and math.abs(h / 52 - 0.15) <= 0.02, string.format("pip %dx%d px", w, h))
check(pip.Parent == body and pip.AnchorPoint == roblox.Vector2.new(0.5, 0.5) and same(pip.Position, roblox.UDim2.new(0.5, 0, 1, 1)), "pip is centred under the bottom edge")
local below = (h / 2 + 1) / h
check(below >= 0.55 and below <= 0.7, string.format("%.0f%% of the pip hangs below the border", below * 100))
check(pip.BackgroundColor3 == C.Bone:Lerp(C.Lacquer, 0.35) and slot.Bead.BackgroundColor3 == C.Bone:Lerp(roblox.Color3.new(1, 1, 1), 0.5), "pip lights Bone when ready")
Hotbar.pip(slot, C.Jade)
check(pip.BackgroundColor3 == C.Jade:Lerp(C.Lacquer, 0.35), "pip recolours")

-- 7. Key badge and icon.
local key = slot.Key
check(key.Text == "F" and key.Font == roblox.Enum.Font.GothamBold and key.TextColor3 == C.Ivory and same(key.Position, roblox.UDim2.fromOffset(3, 3)), "key badge top-left in Gotham Bold ivory")
check(key:FindFirstChildOfClass("UITextSizeConstraint").MinTextSize == 10, "key text never drops under 10 px")
check(slot.Icon.Parent == fill and same(slot.Icon.Size, roblox.UDim2.fromOffset(34, 34)), "34 px icon in the fill")
local frames, ivoryish = 0, 0
for _, part in slot.Icon:GetDescendants() do
	if part:IsA("Frame") then
		frames += 1
		local c = part.BackgroundColor3
		if c.R > 0.55 and c.G > 0.5 and c.B > 0.45 then ivoryish += 1 end
	end
end
check(frames > 0 and ivoryish == frames, string.format("Guard draws a shield tinted toward ivory (%d of %d)", ivoryish, frames))
local blank = Hotbar.slot(gui, "Blank", "")
check(#blank.Icon:GetDescendants() == 1, "a blank slot draws no picture") -- only the UIAspectRatioConstraint
check(blank.Key.Visible == false and key.Visible == true, "an empty key hides its badge")

-- 8. States (spec "States"): pressed, cooling with a draining shade and number, short of Qi, disabled.
Hotbar.show(slot, "Ready", true, 0, 0)
check(slot.Scale.Scale > 1.07 and slot.Rim.Color == C.Gilt and pip.BackgroundColor3 == C.Gilt:Lerp(C.Lacquer, 0.35), "pressed: lifted, gilt rim and pip")
Hotbar.show(slot, "Ready", false, 0, 0)
check(slot.Scale.Scale == 1 and slot.Rim.Color == C.Bronze and pip.BackgroundColor3 == C.Bone:Lerp(C.Lacquer, 0.35), "released: back to bronze and bone")
Hotbar.show(slot, "Cooling", false, 7.5, 10)
check(slot.Shade.Visible and math.abs(slot.Shade.Size.Y.Scale - 0.75) < 1e-6 and slot.Shade.AnchorPoint.Y == 1, "cooling: shade covers 75% and its top falls as time runs out")
check(slot.Timer.Visible and slot.Timer.Text == "8" and pip.BackgroundColor3 == C.Patina:Lerp(C.Lacquer, 0.35), "cooling: whole seconds rounded up, patina pip")
Hotbar.show(slot, "Cooling", false, 1.23, 10)
check(slot.Timer.Text == "1.3" and Hotbar.cooldownText(0.01) == "0.1" and Hotbar.cooldownText(3) == "3", "under 3 s the number shows tenths and never reads 0")
Hotbar.show(slot, "Spell", false, 0, 0)
check(not slot.Shade.Visible and not slot.Timer.Visible and slot.Rim.Color == C.Bronze and pip.BackgroundColor3 == C.Jade:Lerp(C.Lacquer, 0.35), "ready again: shade gone, jade spell pip")
Hotbar.show(slot, "NoQi", false, 0, 0)
check(slot.Icon.GroupTransparency == 0.5 and pip.BackgroundColor3 == C.Patina:Lerp(C.Lacquer, 0.35), "short of Qi: icon at half, patina pip")
Hotbar.show(slot, "Off", true, 0, 0)
check(slot.Icon.GroupTransparency == 0.55 and slot.Rim.Color == C.Patina and not pip.Visible and slot.Scale.Scale == 1, "disabled: dimmed, patina rim, no pip, no lift")
Hotbar.icon(blank, "CelestialThunder")
check(blank.Kind == "CelestialThunder" and blank.Icon.Parent == blank.Fill and #blank.Icon:GetDescendants() > 1, "a spell slot redraws its picture")

-- 9. The row: eight slots, keys from InputMap, Shift/Q shortened, Lock gone, live states from the snapshot.
-- Lune instances have no signals: keep the real HudKit, minus the viewport binding.
loaded.HudKit = setmetatable({ bindScale = function() return function() end end }, { __index = load("HudKit") })
loaded.ActionBar = nil
check(Art.ready() and Art.Ids.Rail:match("^rbxassetid://%d+$") and Art.Ids.Selected:match("^rbxassetid://%d+$")
	and Art.Ids.Locked:match("^rbxassetid://%d+$"), "shipped: all three Bell Rail ids set")
local shipped = table.clone(Art.Ids)
Art.Ids.Rail, Art.Ids.Selected, Art.Ids.Locked = "", "", "" -- sections 1-9 pin the forged fallback
local Bar = load("ActionBar")
local view = Bar.new(roblox.Instance.new("ScreenGui"))
local names, right = {}, 0
for _, cell in view.Cells do
	table.insert(names, cell.Ui.Root.Name)
	right = math.max(right, cell.Ui.Root.Position.X.Offset + 52)
end
check(table.concat(names, ",") == "Light,Heavy,Guard,Dash,WeaponArt,SpellOne,SpellTwo,Heal", "eight slots in the creator's order: " .. table.concat(names, ","))
check(same(view.Root.Size, roblox.UDim2.fromOffset(472, 61)) and right == 472 and view.Cells[2].Ui.Root.Position.X.Offset == 60, "472 x 61 row, 52 px slots 8 px apart")
local InputMap = load("InputMap")
local input = { Device = "Keyboard", Label = function(self: any, c: string) return InputMap.label(c, self.Device) end }
Bar.update(view, { State = "Idle" }, input, false)
local keys = {}
for _, cell in view.Cells do table.insert(keys, cell.Ui.Key.Text) end
check(table.concat(keys, " ") == "M1 V F Shift G 1 E R", "keyboard keys: " .. table.concat(keys, " "))
check(view.Count.Text == "2" and view.Cells[6].Ui.Look == "Off", "gourd shows its flask count; an empty spell slot is off")
input.Device = "Gamepad"
Bar.update(view, { State = "Blocking" }, input, false)
keys = {}
for _, cell in view.Cells do table.insert(keys, cell.Ui.Key.Text) end
check(table.concat(keys, " ") == "R1 R2 L1 B Y D-Up D-Down Start", "gamepad keys: " .. table.concat(keys, " "))
check(view.Cells[3].Ui.Pressed and not view.Cells[1].Ui.Pressed, "holding guard lifts the Guard slot only")
Bar.spells({ "Bolt" }, { Bolt = 105 }, 100, 50)
Bar.update(view, { State = "Idle" }, input, false)
local spell = view.Cells[6].Ui
check(spell.Kind == "CelestialThunder" and spell.Look == "Cooling" and spell.Timer.Text == "5" and math.abs(spell.Shade.Size.Y.Scale - 0.5) < 1e-6, "spell I: its discipline icon, cooling 5 s of 10")
Bar.spells({ "Bolt" }, {}, 100, 10)
Bar.update(view, { State = "Idle" }, input, false)
check(spell.Look == "NoQi", "spell I short of Qi")
Bar.spells({ "Bolt" }, {}, 100, 50)
Bar.cast(1)
Bar.update(view, { State = "Idle" }, input, false)
check(spell.Look == "Spell" and spell.Pressed, "casting spell I lifts it")
Bar.press(view, "Roll")
Bar.update(view, { State = "StaminaBroken" }, input, false)
check(view.Cells[4].Ui.Scale.Scale == 1 and view.Cells[4].Ui.Look == "Off" and view.Cells[1].Ui.Look == "Off", "winded: every slot off, none lifted")
check(spell.Look == "Off" and view.Cells[8].Ui.Look == "Off", "winded: a ready spell and the gourd fade with the bar")
Bar.spells({ "Bolt" }, {}, 100, 10)
Bar.update(view, { State = "StaminaBroken" }, input, false)
check(spell.Look == "Spent" and math.abs(spell.Icon.GroupTransparency - 0.67) < 1e-6 and not spell.Pip.Visible, "winded and short of Qi: spent, dimmer than the rest")
flasks = 0
Bar.update(view, { State = "Idle" }, input, false)
check(view.Count.Text == "" and view.Cells[8].Ui.Look == "Off" and view.Cells[8].Ui.Icon.GroupTransparency == 0.6, "no flasks: gourd off at 0.6, no count")

-- 9b. Bell Rail art (HotbarArt): with no ids the forged bar above stands; with all three, the rail image goes under the row,
-- the forged chrome hides, the glyph sits in the octagon well, the key on its tab, and the two sprites carry the states.
check(not Art.ready() and view.Root:FindFirstChild("Rail") == nil and view.Cells[1].Ui.Sel == nil, "no art ids: no rail, the forged bar as it was")
Art.Ids.Rail, Art.Ids.Selected, Art.Ids.Locked = "rbxassetid://1", "rbxassetid://2", "rbxassetid://3"
loaded.ActionBar = nil
local Dressed = load("ActionBar")
local dv = Dressed.new(roblox.Instance.new("ScreenGui"))
local rail = dv.Root:FindFirstChild("Rail")
check(rail ~= nil and rail.Image == "rbxassetid://1" and rail.ZIndex == 0 and math.abs(rail.Size.X.Offset - 554 * 60 / 58) < 1e-3
	and math.abs(rail.Position.X.Offset - (26 - 74 * 60 / 58)) < 1e-3, "the rail image sits under the row, render pitch 58 on the 60 px step (v2d: 12 units of shadow room a side)")
local dcell = dv.Cells[3].Ui
local dbody = dcell.Root:FindFirstChild("Body")
check(dbody.BackgroundTransparency == 1 and not dcell.Rim.Enabled and not dcell.Root:FindFirstChild("HaloX").Visible and not dcell.Pip.Visible,
	"dressed: lacquer body, rim, halo and pip give way to the rail")
check(dcell.Key.Parent == dcell.Root and math.abs(dcell.Key.Position.Y.Offset - Art.Tab.Y) < 1e-3 and dcell.Key.BackgroundTransparency == 1,
	"dressed: the key sits on its bronze tab")
check(math.abs(dcell.Fill.Size.X.Offset - Art.Well) < 1e-3 and dcell.Icon.Parent == dcell.Fill, "dressed: the glyph sits in the octagon well")
Dressed.update(dv, { State = "Blocking" }, input, false)
check(dcell.Sel.Visible and not dcell.Lock.Visible and not dv.Cells[1].Ui.Sel.Visible, "held guard: the gilt lip on Guard only")
Dressed.update(dv, { State = "StaminaBroken" }, input, false)
check(dcell.Lock.Visible and not dcell.Sel.Visible and not dcell.Pip.Visible and dcell.Icon.GroupTransparency == 0.7, "winded: every slot barred by the hasp, its glyph stepped back")
Art.Ids.Rail, Art.Ids.Selected, Art.Ids.Locked = shipped.Rail, shipped.Selected, shipped.Locked

-- 9c. Painted icons (assets/HOTBAR_ICONS_UPLOADED.json): exactly the six skill kinds plus every SpellSchema id, each an
-- uploaded image; a slot with an id shows it in a CanvasGroup (so the fades still work), a spell slot shows its own
-- spell, and anything without an id keeps the drawn glyph.
local want = { "Light", "Heavy", "Guard", "Dash", "WeaponArt", "Heal" }
for id in string.gmatch(fs.readFile("src/simulation/SpellSchema.luau"), 'spell%("(%w+)"') do table.insert(want, id) end
table.sort(want)
local have = {}
for kind, id in shippedIcons do
	table.insert(have, kind)
	check(id:match("^rbxassetid://%d+$") ~= nil, "painted id for " .. kind)
end
table.sort(have)
check(#have == 21 and table.concat(have, ",") == table.concat(want, ","), "21 painted icons, one per skill kind and spell id: " .. table.concat(have, ","))
for kind, id in shippedIcons do Art.Icons[kind] = id end
local painted = Hotbar.slot(gui, "Guard", "F")
local img = painted.Icon:FindFirstChild("Painted")
check(painted.Icon:IsA("CanvasGroup") and img ~= nil and img.Image == shippedIcons.Guard and #painted.Icon:GetChildren() == 1
	and same(painted.Icon.Size, roblox.UDim2.fromOffset(34, 34)), "painted: the Guard slot shows its uploaded image, 34 px, in a CanvasGroup")
Hotbar.show(painted, "Off", false, 0, 0)
check(painted.Icon.GroupTransparency == 0.55, "painted: the disabled fade still dims the image")
Hotbar.icon(painted, "Unknown")
check(painted.Icon:FindFirstChild("Painted") == nil and #painted.Icon:GetDescendants() >= 1, "painted: a kind with no id falls back to the drawn glyph")
SPELLS.ThunderclapPalm = { Discipline = "CelestialThunder", Cooldown = 10, QiCost = 20 }
loaded.ActionBar = nil
local pv = load("ActionBar").new(roblox.Instance.new("ScreenGui"))
load("ActionBar").spells({ "ThunderclapPalm", "Bolt" }, {}, 100, 50)
load("ActionBar").update(pv, { State = "Idle" }, input, false)
local s1, s2 = pv.Cells[6].Ui, pv.Cells[7].Ui
check(s1.Kind == "ThunderclapPalm" and s1.Icon:FindFirstChild("Painted").Image == shippedIcons.ThunderclapPalm, "spell I shows Thunderclap Palm's own icon, not the school bolt")
check(s2.Kind == "CelestialThunder" and s2.Icon:FindFirstChild("Painted") == nil, "a spell with no painted id keeps its school symbol")

-- 10. Hygiene.
local text = fs.readFile("src/client/Controllers/Hotbar.luau")
local _, lines = string.gsub(text, "\n", "")
check(string.sub(text, 1, 9) == "--!strict" and lines < 185, "Hotbar strict and under 185 lines")

print(string.format("test_hotbar: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_hotbar failed") end

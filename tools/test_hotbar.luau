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
		local path = "src/client/Controllers/" .. name .. ".luau"
		loaded[name] = luau.load(fs.readFile(path), { debugName = path, environment = env })()
	end
	return loaded[name]
end
env.script = { Parent = { WaitForChild = function(_, name: string) return name end } }
env.require = load
env.game = { GetService = function() return {} end }
for _, name in { "Instance", "Color3", "Vector2", "UDim2", "UDim", "Enum", "NumberSequence", "NumberSequenceKeypoint", "ColorSequence", "ColorSequenceKeypoint" } do
	env[name] = (roblox :: any)[name]
end
setmetatable(env, { __index = getfenv() })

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

-- 3. Four 3 px bronze studs inset 2 px, two 2 px lacquer notches on each side at 30% and 70%.
local studs, notches = 0, {}
for _, child in body:GetChildren() do
	if child.Name == "Stud" and same(child.Size, roblox.UDim2.fromOffset(3, 3)) and child.BackgroundColor3 == C.Bronze then
		local x = child.Position.X.Scale * 52 + child.Position.X.Offset - child.AnchorPoint.X * 3
		local y = child.Position.Y.Scale * 52 + child.Position.Y.Offset - child.AnchorPoint.Y * 3
		if (x == 2 or x == 47) and (y == 2 or y == 47) then studs += 1 end
	elseif child.Name == "Notch" and child.BackgroundColor3 == C.Lacquer then
		local x, y = child.Position.X.Scale * 52 + child.Position.X.Offset, child.Position.Y.Scale * 52 + child.Position.Y.Offset
		table.insert(notches, { x, y })
	end
end
check(studs == 4, "four corner studs inset 2 px (got " .. studs .. ")")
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

-- 8. Hygiene.
local text = fs.readFile("src/client/Controllers/Hotbar.luau")
local _, lines = string.gsub(text, "\n", "")
check(string.sub(text, 1, 9) == "--!strict" and lines < 150, "Hotbar strict and under 150 lines")

print(string.format("test_hotbar: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_hotbar failed") end

--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/HudForge
-- The forged look shared by the vitals plate, the boss bar, the Arsenal and the creation screen:
-- lacquer troughs with a one-pixel bronze rim and chisel-cut ends, faded hairlines, the broken
-- six-spoke wheel (the game's one ornament) and the gourd that counts flasks. Built from Frames,
-- so it stays sharp at any UIScale. Design rules: outputs/research/ui-rebuild/DESIGN.md.
local Forge = {}

local rgb = Color3.fromRGB
Forge.Color = table.freeze({
	Lacquer = rgb(14, 13, 12),
	Trough = rgb(24, 21, 19),
	Bronze = rgb(140, 116, 81),
	Gilt = rgb(214, 182, 128), -- focus and selection only
	Ivory = rgb(237, 228, 211),
	Muted = rgb(168, 156, 134),
	Cinnabar = rgb(176, 52, 42),
	CinnabarDeep = rgb(92, 24, 20),
	Ember = rgb(208, 138, 85),
	Jade = rgb(95, 160, 136),
	Bone = rgb(217, 199, 154),
	Patina = rgb(62, 49, 34), -- spent or unavailable: a cooling hotbar pip, a disabled slot's rim
})
Forge.TitleFont = Enum.Font.Garamond
Forge.BodyFont = Enum.Font.Gotham

local C = Forge.Color

function Forge.make(className: string, parent: Instance?, properties: { [string]: any }): any
	local instance = Instance.new(className :: any)
	for key, value in properties do
		(instance :: any)[key] = value
	end
	if parent then instance.Parent = parent end
	return instance
end
local make = Forge.make

-- Spaces capitals out for names set in Garamond; Roblox text has no tracking property. U+2009
-- (thin space) between letters, a wider gap between words.
function Forge.tracked(text: string): string
	local words = {}
	for word in string.gmatch(string.upper(text), "%S+") do
		local letters = {}
		for _, code in utf8.codes(word) do table.insert(letters, utf8.char(code)) end
		table.insert(words, table.concat(letters, "\u{2009}"))
	end
	return table.concat(words, "\u{2009}\u{2009}\u{2009}")
end

function Forge.text(parent: Instance, text: string, size: number, font: Enum.Font, color: Color3, properties: { [string]: any }?): TextLabel
	local label = make("TextLabel", parent, {
		Text = text, TextSize = size, Font = font, TextColor3 = color, BackgroundTransparency = 1, BorderSizePixel = 0,
		TextStrokeTransparency = 0.72, TextStrokeColor3 = C.Lacquer,
	}) :: TextLabel
	for key, value in properties or {} do (label :: any)[key] = value end
	return label
end

function Forge.rim(parent: GuiObject, color: Color3?, transparency: number?): UIStroke
	return make("UIStroke", parent, {
		Color = color or C.Bronze, Thickness = 1, Transparency = transparency or 0.3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border, LineJoinMode = Enum.LineJoinMode.Miter,
	})
end

-- A line that fades out at both ends (or only toward `fade` = "left" / "right").
function Forge.hairline(parent: Instance, name: string, position: UDim2, size: UDim2, color: Color3?, fade: string?): Frame
	local line = make("Frame", parent, { Name = name, Position = position, Size = size, BackgroundColor3 = color or C.Bronze, BorderSizePixel = 0 }) :: Frame
	local keys = if fade == "left" then { NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) }
		elseif fade == "right" then { NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }
		else { NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }
	make("UIGradient", line, { Transparency = NumberSequence.new(keys) })
	return line
end

-- A chisel-cut end: a narrow rotated square, half buried in the casing, rim on the outer faces.
function Forge.chisel(parent: Instance, center: UDim2, height: number, zindex: number?): Frame
	local cap = make("Frame", parent, {
		Name = "Chisel", AnchorPoint = Vector2.new(0.5, 0.5), Position = center, Size = UDim2.fromOffset(height * 0.72, height * 0.72),
		Rotation = 45, BackgroundColor3 = C.Lacquer, BorderSizePixel = 0, ZIndex = zindex or 4,
	}) :: Frame
	Forge.rim(cap, C.Bronze, 0.15)
	make("Frame", cap, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.3, 0.3),
		BackgroundColor3 = C.Gilt, BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = (zindex or 4) + 1 })
	return cap
end

export type Gauge = { Root: Frame, Fill: Frame }

-- A lacquer trough holding one fill. `x, y, w, h` is the fill area; the casing sits 3 px outside it.
-- The fill keeps a flat colour (callers recolour it) under a gradient that darkens its lower half and
-- a one-pixel sheen on top, so the bar reads as liquid in a groove rather than a flat strip.
function Forge.trough(parent: Instance, name: string, x: number, y: number, w: number, h: number, color: Color3, ends: boolean?): Gauge
	local casing = make("Frame", parent, {
		Name = name .. "Casing", Position = UDim2.fromOffset(x - 3, y - 3), Size = UDim2.fromOffset(w + 6, h + 6),
		BackgroundColor3 = C.Lacquer, BackgroundTransparency = 0.15, BorderSizePixel = 0,
	}) :: Frame
	Forge.rim(casing, C.Bronze, 0.35)
	local root = make("Frame", parent, {
		Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = C.Trough, BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 2,
	}) :: Frame
	local fill = make("Frame", root, { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 3 }) :: Frame
	make("UIGradient", fill, { Rotation = 90, Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, rgb(255, 236, 214)),
		ColorSequenceKeypoint.new(0.22, rgb(255, 255, 255)),
		ColorSequenceKeypoint.new(1, rgb(128, 112, 104)),
	}) })
	if h >= 8 then
		make("Frame", fill, { Name = "Sheen", Position = UDim2.fromOffset(0, 1), Size = UDim2.new(1, 0, 0, 1),
			BackgroundColor3 = rgb(255, 255, 255), BackgroundTransparency = 0.78, BorderSizePixel = 0, ZIndex = 4 })
	end
	if ends then
		Forge.chisel(parent, UDim2.fromOffset(x - 4, y + h / 2), h + 8)
		Forge.chisel(parent, UDim2.fromOffset(x + w + 4, y + h / 2), h + 8)
	end
	return { Root = root, Fill = fill }
end

-- The wheel seal: a rendered gilt medallion on cinnabar lacquer (tools/blender/ui/wheel_emblem.py),
-- its ring broken at the lower right and one spoke lost. `color` only warms or cools the gilt a little.
Forge.SealImage = "rbxassetid://82391432463460"
function Forge.wheel(parent: Instance, name: string, center: UDim2, size: number, color: Color3?, zindex: number?): ImageLabel
	local tint = Color3.new(1, 1, 1):Lerp(color or C.Bronze, 0.08)
	return make("ImageLabel", parent, { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = center,
		Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, ZIndex = zindex or 5,
		Image = Forge.SealImage, ImageColor3 = tint, ScaleType = Enum.ScaleType.Fit }) :: ImageLabel
end

-- A forged command plate (the Codex button): lacquer with a bronze rim and a faded lip, the wheel seal riding the
-- left end, the name in tracked Garamond, the key in a lacquer tab and a chisel-cut right end. Gilt rim on hover and
-- gamepad focus only. Set the key with `plate.KeyTab.Key.Text`; hide the tab where the device has no key.
function Forge.plate(parent: Instance, name: string, text: string, w: number, h: number): TextButton
	local plate = make("TextButton", parent, { Name = name, Size = UDim2.fromOffset(w, h), Text = "", AutoButtonColor = false, Selectable = true,
		BackgroundColor3 = C.Lacquer, BackgroundTransparency = 0.15, BorderSizePixel = 0 }) :: TextButton
	local rim = Forge.rim(plate, C.Bronze, 0.3)
	plate.SelectionImageObject = make("Frame", nil, { BackgroundTransparency = 1 }) :: Frame -- the gilt rim is the focus cue; the default blue box hid it
	Forge.hairline(plate, "Lip", UDim2.fromOffset(h * 0.5, 2), UDim2.new(1, -h, 0, 1), C.Bronze)
	Forge.wheel(plate, "Seal", UDim2.fromOffset(2, h / 2), h + 2, nil, 3)
	local label = Forge.text(plate, Forge.tracked(text), 16, Forge.TitleFont, C.Ivory, { Name = "Label", Position = UDim2.fromOffset(h * 0.5 + 8, 0),
		Size = UDim2.new(1, -(h * 0.5 + 42), 1, 0), TextXAlignment = Enum.TextXAlignment.Left, TextScaled = true, ZIndex = 3 })
	make("UITextSizeConstraint", label, { MinTextSize = 12, MaxTextSize = 16 }) -- shrinks before it reaches the key tab
	local tab = make("Frame", plate, { Name = "KeyTab", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(18, 16),
		AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.Trough, BorderSizePixel = 0, ZIndex = 3 }) :: Frame
	Forge.rim(tab, C.Bronze, 0.45)
	local key = Forge.text(tab, "", 11, Enum.Font.GothamBold, C.Ivory, { Name = "Key", Size = UDim2.fromOffset(18, 16), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 4 })
	make("UIPadding", key, { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) })
	Forge.chisel(plate, UDim2.new(1, 0, 0.5, 0), h * 0.5, 4)
	local hover, focus = false, false
	local function lit() rim.Color, rim.Transparency = if hover or focus then C.Gilt else C.Bronze, if hover or focus then 0 else 0.3 end
	plate.MouseEnter:Connect(function() hover = true; lit() end)
	plate.MouseLeave:Connect(function() hover = false; lit() end)
	plate.SelectionGained:Connect(function() focus = true; lit() end)
	plate.SelectionLost:Connect(function() focus = false; lit() end)
	return plate
end

-- The flask gourd: two stacked bulbs and a stopper, `height` px tall.
function Forge.gourd(parent: Instance, name: string, position: UDim2, height: number, color: Color3?): Frame
	local tint = color or C.Cinnabar
	local root = make("Frame", parent, { Name = name, Position = position, Size = UDim2.fromOffset(height * 0.62, height), BackgroundTransparency = 1 }) :: Frame
	local function bulb(scale: number, y: number): Frame
		local b = make("Frame", root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, y),
			Size = UDim2.fromOffset(height * scale, height * scale), BackgroundColor3 = tint, BorderSizePixel = 0, ZIndex = 4 }) :: Frame
		make("UICorner", b, { CornerRadius = UDim.new(0.5, 0) })
		make("UIStroke", b, { Color = C.Bronze, Thickness = 1, Transparency = 0.2 })
		make("UIGradient", b, { Rotation = 120, Color = ColorSequence.new(rgb(255, 225, 200), rgb(120, 100, 96)) })
		return b
	end
	bulb(0.62, 0.68)
	bulb(0.4, 0.3)
	make("Frame", root, { Name = "Stopper", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(math.max(2, height * 0.16), math.max(2, height * 0.14)), BackgroundColor3 = C.Bronze, BorderSizePixel = 0, ZIndex = 5 })
	return root
end

-- A soft dark wash behind a text block, so ivory type holds over bright sky or snow without a panel.
function Forge.wash(parent: Instance, name: string, position: UDim2, size: UDim2, strength: number?): Frame
	local wash = make("Frame", parent, { Name = name, Position = position, Size = size, BackgroundColor3 = C.Lacquer, BorderSizePixel = 0, ZIndex = 0 }) :: Frame
	local s = strength or 0.45
	make("UIGradient", wash, { Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 1 - s), NumberSequenceKeypoint.new(0.8, 1 - s), NumberSequenceKeypoint.new(1, 1),
	}) })
	return wash
end

return Forge

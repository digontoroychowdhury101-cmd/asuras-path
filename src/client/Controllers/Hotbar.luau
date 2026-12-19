--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/Hotbar
-- The forged hotbar slot (creator reference video 03, 10 Dec): a square lacquer socket with a three-row border
-- (lacquer, bronze, lacquer), corner studs, two chisel notches a side, a recessed fill darker at the corners,
-- a soft halo for bright skies and an oval bead hanging under the bottom edge as the ready light.
-- Spec and rubric: docs/reference/creator-videos-2026-12-10/03_hotbar.md. Built from Frames, sharp at any UIScale.
local TweenService = game:GetService("TweenService")
local Forge = require(script.Parent:WaitForChild("HudForge") :: ModuleScript)
local Icons = require(script.Parent:WaitForChild("MoveIcons") :: ModuleScript)
local Art = require(script.Parent:WaitForChild("HotbarArt") :: ModuleScript)
local Effects = require(game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath").Shared.EffectsPreference)

local Hotbar = {}
local C, make = Forge.Color, Forge.make
local SIZE, HALO, ICON = 52, 5, 34
local BLACK, WHITE = Color3.new(0, 0, 0), Color3.new(1, 1, 1)
-- Look → pip colour. Ready Bone, a ready spell Jade (Qi is jade), cooling or short of Qi Patina; "Off" hides the pip.
local PIP: { [string]: Color3 } = { Ready = C.Bone, Spell = C.Jade, Cooling = C.Patina, NoQi = C.Patina }
local PRESS_IN = TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local PRESS_OUT = TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local FADE = TweenInfo.new(0.12)

export type Slot = { Root: Frame, Rim: UIStroke, Icon: CanvasGroup, Key: TextLabel, Pip: Frame, Bead: Frame, Scale: UIScale,
	Fill: Frame, Shade: Frame, Timer: TextLabel, Kind: string, Look: string, Pressed: boolean, Sel: ImageLabel?, Lock: ImageLabel? }

-- A centred band whose transparency runs outer → middle over `edge` (0..1) at both ends; Rotation 90 runs it top to bottom.
local function band(parent: Instance, name: string, size: UDim2, rotation: number, color: Color3, outer: number, middle: number, edge: number, z: number)
	local f = make("Frame", parent, { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = size, BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = z })
	make("UIGradient", f, { Rotation = rotation, Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, outer), NumberSequenceKeypoint.new(edge, middle),
		NumberSequenceKeypoint.new(1 - edge, middle), NumberSequenceKeypoint.new(1, outer),
	}) })
end

-- Ready Bone, ready spell Jade, cooling Patina, pressed Gilt: a rim with a brighter centre, lit from just above.
function Hotbar.pip(slot: Slot, color: Color3)
	slot.Pip.BackgroundColor3 = color:Lerp(C.Lacquer, 0.35)
	slot.Bead.BackgroundColor3 = color:Lerp(WHITE, 0.5)
end

-- The painted icon when HotbarArt has its id (a CanvasGroup round one image, so the fades stay), else the drawn glyph.
local function glyph(fill: Frame, kind: string): CanvasGroup
	local id = Art.icon(kind)
	local icon = if id then make("CanvasGroup", fill, { Name = "Icon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1 }) :: CanvasGroup else Icons.draw(fill, kind, ICON, C.Ivory)
	if id then make("ImageLabel", icon, { Name = "Painted", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = id, ScaleType = Enum.ScaleType.Fit }) end
	icon.Size, icon.ZIndex = UDim2.fromOffset(ICON, ICON), 4
	return icon
end

function Hotbar.slot(parent: Instance, kind: string, key: string): Slot
	local root = make("Frame", parent, { Name = kind, Size = UDim2.fromOffset(SIZE, SIZE), BackgroundTransparency = 1 }) :: Frame
	local scale = make("UIScale", root, {}) :: UIScale
	local halo = SIZE + HALO * 2 -- our addition: the video's canvas was grey, our HUD sits over bright sky
	band(root, "HaloX", UDim2.fromOffset(halo, SIZE), 0, C.Lacquer, 1, 0.45, HALO / halo, 1)
	band(root, "HaloY", UDim2.fromOffset(SIZE, halo), 90, C.Lacquer, 1, 0.45, HALO / halo, 1)
	local body = make("Frame", root, { Name = "Body", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Lacquer, BorderSizePixel = 0, ZIndex = 2 })
	local inner = make("Frame", body, { Name = "Inner", Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 1, -4),
		BackgroundColor3 = C.Lacquer, BorderSizePixel = 0, ZIndex = 2 }) :: Frame
	local rim = Forge.rim(inner, C.Bronze, 0) -- drawn 1 px outside Inner: the middle of the three rows
	local fill = make("Frame", inner, { Name = "Fill", Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2),
		BackgroundColor3 = C.Trough, BorderSizePixel = 0, ZIndex = 2 })
	-- Crossed fades: edge midpoints get one, corners both, so the socket reads recessed and darkest at the corners.
	band(fill, "VignetteX", UDim2.fromScale(1, 1), 0, BLACK, 0.55, 1, 0.16, 3)
	band(fill, "VignetteY", UDim2.fromScale(1, 1), 90, BLACK, 0.55, 1, 0.16, 3)
	for _, at in { 0.3, 0.7 } do -- two chisel notches cut through the bronze on each side
		for _, p in { UDim2.new(at, -1, 0, 0), UDim2.new(at, -1, 1, -2), UDim2.new(0, 0, at, -1), UDim2.new(1, -2, at, -1) } do
			make("Frame", body, { Name = "Notch", Position = p, Size = UDim2.fromOffset(2, 2), BackgroundColor3 = C.Lacquer, BorderSizePixel = 0, ZIndex = 4 })
		end
	end
	for _, c in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do -- studs one dark pixel inside the bronze line
		make("Frame", body, { Name = "Stud", AnchorPoint = c, Position = UDim2.new(c.X, 3 - 6 * c.X, c.Y, 3 - 6 * c.Y),
			Size = UDim2.fromOffset(3, 3), BackgroundColor3 = C.Bronze, BorderSizePixel = 0, ZIndex = 4 })
	end
	local icon = glyph(fill, kind)
	local badge = Forge.text(body, key, 11, Enum.Font.GothamBold, C.Ivory, { Name = "Key", Position = UDim2.fromOffset(3, 3),
		AutomaticSize = Enum.AutomaticSize.XY, BackgroundColor3 = C.Lacquer, BackgroundTransparency = 0.15, ZIndex = 6, Visible = key ~= "" })
	make("UIPadding", badge, { PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 3), PaddingTop = UDim.new(0, 1), PaddingBottom = UDim.new(0, 1) })
	make("UITextSizeConstraint", badge, { MinTextSize = 10, MaxTextSize = 12 })
	Forge.rim(badge, C.Bronze, 0.5)
	local pip = make("Frame", body, { Name = "Pip", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, 1),
		Size = UDim2.fromOffset(10, 8), BorderSizePixel = 0, ZIndex = 5 }) :: Frame
	make("UICorner", pip, { CornerRadius = UDim.new(1, 0) })
	make("UIStroke", pip, { Color = C.Lacquer, Thickness = 1 })
	local bead = make("Frame", pip, { Name = "Bead", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -1),
		Size = UDim2.fromOffset(5, 3), BorderSizePixel = 0, ZIndex = 6 }) :: Frame
	make("UICorner", bead, { CornerRadius = UDim.new(1, 0) })
	-- Cooldown: a lacquer shade over the fill whose top edge falls as the time runs out, and the seconds left.
	local shade = make("Frame", fill, { Name = "Shade", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = C.Lacquer, BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 5, Visible = false })
	local timer = Forge.text(fill, "", 16, Enum.Font.GothamBold, C.Ivory, { Name = "Timer", Size = UDim2.fromScale(1, 1),
		TextStrokeTransparency = 0.2, ZIndex = 7, Visible = false })
	local slot = { Root = root, Rim = rim, Icon = icon, Key = badge, Pip = pip, Bead = bead, Scale = scale,
		Fill = fill, Shade = shade, Timer = timer, Kind = kind, Look = "Ready", Pressed = false }
	Hotbar.pip(slot, C.Bone)
	return slot
end

-- Bell Rail art (HotbarArt): the rail image under the bar draws socket, lip and key tab, so the forged chrome goes,
-- the glyph, shade and timer shrink into the octagon well, the key moves onto its tab, and two sprites take the states.
function Hotbar.dress(slot: Slot, art: any)
	local body = slot.Root:FindFirstChild("Body") :: Frame
	local inner = body:FindFirstChild("Inner") :: Frame
	for _, name in { "HaloX", "HaloY" } do (slot.Root:FindFirstChild(name) :: Frame).Visible = false end
	for _, child in body:GetChildren() do
		if child.Name == "Notch" or child.Name == "Stud" then (child :: Frame).Visible = false end
	end
	body.BackgroundTransparency, inner.BackgroundTransparency, slot.Rim.Enabled = 1, 1, false
	slot.Fill.BackgroundTransparency = 1
	for _, name in { "VignetteX", "VignetteY" } do (slot.Fill:FindFirstChild(name) :: Frame).Visible = false end
	local well, centre = art.Well, SIZE / 2 - 2 -- the slot centre in Inner's frame
	slot.Fill.Position, slot.Fill.Size = UDim2.fromOffset(centre - well / 2, centre - well / 2), UDim2.fromOffset(well, well)
	make("UICorner", slot.Shade, { CornerRadius = UDim.new(0, 5) }) -- the well's chamfers
	slot.Pip.Visible = false
	local key = slot.Key
	key.Parent, key.AnchorPoint, key.Position = slot.Root, Vector2.new(0.5, 0.5), UDim2.fromOffset(SIZE / 2, art.Tab.Y)
	key.AutomaticSize, key.Size, key.BackgroundTransparency, key.TextColor3 = Enum.AutomaticSize.None, UDim2.fromOffset(art.Tab.W, art.Tab.H), 1, C.Ivory
	key.TextSize, key.ZIndex = 11, 4 -- v2d: Ivory at 11 px, as Bone at 10 sank into the lacquer tab at 1x (agy)
	for _, child in key:GetChildren() do
		if child:IsA("UIStroke") or child:IsA("UIPadding") then child:Destroy() end
	end
	local function sprite(name: string, id: string): ImageLabel
		return make("ImageLabel", slot.Root, { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(SIZE / 2, SIZE / 2),
			Size = UDim2.fromOffset(art.Overlay, art.Overlay), BackgroundTransparency = 1, Image = id, ZIndex = 3, Visible = false }) :: ImageLabel
	end
	slot.Sel, slot.Lock = sprite("Selected", art.Ids.Selected), sprite("Locked", art.Ids.Locked)
end

-- Whole seconds from 3 s up, tenths below, both rounded up so the number never reads 0 while cooling.
function Hotbar.cooldownText(remaining: number): string
	return if remaining >= 3 then tostring(math.ceil(remaining)) else string.format("%.1f", math.ceil(remaining * 10) / 10)
end

-- Redraws the picture (an Arsenal swap changes a spell slot's discipline; "Blank" empties it).
function Hotbar.icon(slot: Slot, kind: string)
	if kind == slot.Kind then return end
	local transparency = slot.Icon.GroupTransparency
	slot.Icon:Destroy()
	slot.Icon, slot.Kind = glyph(slot.Fill, kind), kind
	slot.Icon.GroupTransparency = transparency
end

-- The pip swells once and the rim glints gilt as a slot comes back.
local function flare(slot: Slot)
	local up = TweenService:Create(slot.Pip, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(13, 10) })
	up.Completed:Once(function()
		TweenService:Create(slot.Pip, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = UDim2.fromOffset(10, 8) }):Play()
	end)
	up:Play()
	slot.Rim.Color = C.Gilt
	TweenService:Create(slot.Rim, TweenInfo.new(0.25), { Color = C.Bronze }):Play()
end

-- Look: "Ready", "Spell" (ready spell), "Cooling", "NoQi", "Off" (winded, no flasks, empty spell slot) or "Spent" (winded and short of Qi: Off, dimmer).
-- `pressed` (pressed or held) lifts the slot and turns rim and pip gilt. Call every frame; work happens on change.
function Hotbar.show(slot: Slot, look: string, pressed: boolean, remaining: number, total: number)
	local cooling = look == "Cooling"
	if cooling then
		slot.Shade.Size = UDim2.fromScale(1, math.clamp(remaining / math.max(total, 0.01), 0, 1))
		local text = Hotbar.cooldownText(remaining)
		if slot.Timer.Text ~= text then slot.Timer.Text = text end
	end
	if look == slot.Look and pressed == slot.Pressed then return end
	local was, off = slot.Look, look == "Off" or look == "Spent"
	slot.Look, slot.Pressed = look, pressed
	slot.Shade.Visible, slot.Timer.Visible, slot.Pip.Visible = cooling, cooling, not off and slot.Sel == nil
	local lift = pressed and not off
	if slot.Sel and slot.Lock then slot.Sel.Visible, slot.Lock.Visible = lift, off end
	Hotbar.pip(slot, if lift then C.Gilt else PIP[look] or C.Bone)
	slot.Rim.Color = if lift then C.Gilt elseif off then C.Patina else C.Bronze
	local dim = if off then (if slot.Lock then 0.7 elseif slot.Kind == "Heal" then 0.6 else 0.55) + (if look == "Spent" then 0.12 else 0) elseif look == "NoQi" then 0.5 else 0
	TweenService:Create(slot.Icon, FADE, { GroupTransparency = dim }):Play()
	TweenService:Create(slot.Scale, if lift then PRESS_IN else PRESS_OUT, { Scale = if lift then 1 + Effects.motion(0.08) else 1 }):Play()
	if (was == "Cooling" or was == "NoQi") and (look == "Ready" or look == "Spell") then flare(slot) end
end

return table.freeze(Hotbar)

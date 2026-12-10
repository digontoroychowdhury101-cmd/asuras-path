--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/Hotbar
-- The forged hotbar slot (creator reference video 03, 10 Dec): a square lacquer socket with a three-row border
-- (lacquer, bronze, lacquer), corner studs, two chisel notches a side, a recessed fill darker at the corners,
-- a soft halo for bright skies and an oval bead hanging under the bottom edge as the ready light.
-- Spec and rubric: docs/reference/creator-videos-2026-12-10/03_hotbar.md. Built from Frames, sharp at any UIScale.
local Forge = require(script.Parent:WaitForChild("HudForge") :: ModuleScript)
local Icons = require(script.Parent:WaitForChild("MoveIcons") :: ModuleScript)

local Hotbar = {}
local C, make = Forge.Color, Forge.make
local SIZE, HALO, ICON = 52, 5, 34
local BLACK, WHITE = Color3.new(0, 0, 0), Color3.new(1, 1, 1)

export type Slot = { Root: Frame, Rim: UIStroke, Icon: CanvasGroup, Key: TextLabel, Pip: Frame, Bead: Frame, Scale: UIScale }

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
	for _, c in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do -- studs inset 2 px from each corner
		make("Frame", body, { Name = "Stud", AnchorPoint = c, Position = UDim2.new(c.X, 2 - 4 * c.X, c.Y, 2 - 4 * c.Y),
			Size = UDim2.fromOffset(3, 3), BackgroundColor3 = C.Bronze, BorderSizePixel = 0, ZIndex = 4 })
	end
	local icon = Icons.draw(fill, kind, ICON, C.Ivory)
	icon.Size, icon.ZIndex = UDim2.fromOffset(ICON, ICON), 4
	local badge = Forge.text(body, key, 11, Enum.Font.GothamBold, C.Ivory, { Name = "Key", Position = UDim2.fromOffset(3, 3),
		AutomaticSize = Enum.AutomaticSize.XY, BackgroundColor3 = C.Lacquer, BackgroundTransparency = 0.15, ZIndex = 6 })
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
	local slot = { Root = root, Rim = rim, Icon = icon, Key = badge, Pip = pip, Bead = bead, Scale = scale }
	Hotbar.pip(slot, C.Bone)
	return slot
end

return table.freeze(Hotbar)

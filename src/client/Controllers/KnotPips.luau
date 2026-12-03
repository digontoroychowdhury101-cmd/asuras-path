--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/KnotPips
-- A guard's knots as a row of small diamonds by its name: filled for each knot it still holds,
-- dark-cored for each one already cut. The server publishes what is left on the foe's model under
-- GuardRoster.KnotAttribute, only on foes with two or more knots; the HUD only reads it. The count
-- shown is the most the plate has seen, since the attribute carries only what is left.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pips = {}
local MAX_SHOWN = 4
local CUT_CORE = Color3.fromRGB(16, 11, 9)

local attributeName: string? = nil
local function attribute(): string
	if not attributeName then
		local shared = ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("Shared")
		local roster = require(shared:WaitForChild("GuardRoster") :: ModuleScript) :: any
		attributeName = roster.KnotAttribute
	end
	return attributeName :: string
end

export type Row = { Root: Frame, Marks: { Frame }, Total: number, Left: number, Fill: Color3 }

-- `size` is a diamond's width in px. The row grows from `anchor` toward the side it faces.
function Pips.build(parent: Instance, position: UDim2, anchor: Vector2, size: number, fill: Color3, edge: Color3): Row
	local root = Instance.new("Frame")
	root.Name = "Knots"
	root.AnchorPoint, root.Position = anchor, position
	root.Size = UDim2.fromOffset(MAX_SHOWN * (size + 5), size + 4)
	root.BackgroundTransparency = 1
	root.Visible = false
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = if anchor.X >= 1 then Enum.HorizontalAlignment.Right else Enum.HorizontalAlignment.Left
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 5)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = root
	local marks: { Frame } = {}
	for i = 1, MAX_SHOWN do
		local holder = Instance.new("Frame")
		holder.Name = "Knot" .. i
		holder.LayoutOrder = i
		holder.Size = UDim2.fromOffset(size, size)
		holder.BackgroundTransparency = 1
		holder.Visible = false
		local mark = Instance.new("Frame")
		mark.Name = "Mark"
		mark.AnchorPoint, mark.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		mark.Size = UDim2.fromScale(0.72, 0.72)
		mark.Rotation = 45
		mark.BackgroundColor3 = fill
		mark.BorderSizePixel = 0
		local stroke = Instance.new("UIStroke")
		stroke.Color, stroke.Thickness = edge, 1
		stroke.Parent = mark
		mark.Parent = holder
		holder.Parent = root
		marks[i] = mark
	end
	root.Parent = parent
	return { Root = root, Marks = marks, Total = 0, Left = -1, Fill = fill }
end

-- What to draw for a published value and the most seen so far: (total, left), or (0, 0) for none.
function Pips.count(value: any, seen: number): (number, number)
	if type(value) ~= "number" or value ~= value then return 0, 0 end
	local left = math.clamp(math.floor(value), 0, MAX_SHOWN)
	return math.max(seen, left), left
end

-- Redraws only when the knots change. A new foe starts a fresh count.
function Pips.draw(row: Row, model: Instance?, fresh: boolean?)
	if fresh then row.Total, row.Left = 0, -1 end
	local total, left = Pips.count(model and model:GetAttribute(attribute()), row.Total)
	if total == row.Total and left == row.Left then return end
	row.Total, row.Left = total, left
	row.Root.Visible = total >= 2
	for i, mark in row.Marks do
		local holder = mark.Parent :: Frame
		holder.Visible = i <= total
		-- Filled for knots still held. A cut knot keeps a dark, half-clear core inside its edge, so
		-- it still reads against a bright sky or a lit wall.
		local held = i <= left
		mark.BackgroundColor3 = if held then row.Fill else CUT_CORE
		mark.BackgroundTransparency = if held then 0 else 0.35
	end
end

return table.freeze(Pips)

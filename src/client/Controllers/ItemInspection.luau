--!strict
-- Item inspection: one model on a stand, framed by the camera plan in InspectionShots. A part preset glides in on a
-- sine ease (0.8 s), the pull-back to the overview settles on a quartic ease-out (0.7 s), and a part swap is instant.
-- Drag or the arrows orbit, the wheel or +/- zoom, and Reset returns to the overview. Nothing pulses or flashes.
-- Reference: outputs/research/inspection/VIDEO_ANALYSIS.md.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Input = game:GetService("UserInputService")
local Assets = ReplicatedStorage:WaitForChild("AsurasPath")
local Vendor = script.Parent.Parent:WaitForChild("Vendor")
local Trove = require(Vendor.Trove)
local Effects = require(Assets.Shared.EffectsPreference)
local Hud = require(script.Parent.HudKit)
local Kit = require(script.Parent.UiKit)
local Scene = require(script.Parent.InspectionStage)
local Plan = require(script.Parent.InspectionShots)

local Inspection = {}
Inspection.__index = Inspection
local T = Kit.Theme
local BRASS = Color3.fromRGB(220, 179, 117)
local CRIMSON = Color3.fromRGB(93, 26, 51) -- active part slot, from the reference
local CRIMSON_EDGE = Color3.fromRGB(176, 58, 98) -- accent edge on the active slot (estimated)
local INK = Color3.fromRGB(13, 14, 16)
local SLATE = Color3.fromRGB(41, 49, 53) -- cool haze behind the model, from the reference
local KEY = Color3.fromRGB(255, 246, 238) -- neutral key, about 5800 K
local AMBIENT = Color3.fromRGB(64, 68, 80)

type Shot = Plan.Shot
type Framed = Shot & { Corners: { Vector3 } }
export type Stage = typeof(setmetatable({} :: {
	Root: Frame, Viewport: ViewportFrame, Camera: Camera, FitCamera: Camera, World: WorldModel,
	Hint: TextLabel, Message: TextLabel, Strip: Frame, Tabs: Frame, Controls: Frame, Slots: { [number]: TextButton },
	Shots: { Framed }, Selected: number, Key: string?, Serial: number, Yaw: number, Pitch: number, Zoom: number,
	Tween: Tween?, Prop: Model?, Kind: string?, Fitted: Framed?, FitAspect: number,
	Drag: InputObject?, Cursor: Vector3?, Alive: boolean, Life: any, Item: any, Change: any,
}, Inspection))

local function button(parent: Instance, text: string, activate: () -> ()): TextButton
	local b = Hud.make("TextButton", parent, {
		Name = text, Text = text, Font = Enum.Font.GothamMedium, TextColor3 = T.Muted,
		TextSize = 14, BorderSizePixel = 0, BackgroundColor3 = BRASS, BackgroundTransparency = 1,
		AutoButtonColor = false, Selectable = true,
	}) :: TextButton
	local edge = Hud.make("UIStroke", b, { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = BRASS, Enabled = false }) :: UIStroke
	b.SelectionGained:Connect(function() edge.Enabled = true end)
	b.SelectionLost:Connect(function() edge.Enabled = false end)
	b.MouseEnter:Connect(function() b.BackgroundTransparency = .92 end)
	b.MouseLeave:Connect(function() b.BackgroundTransparency = 1 end)
	b.Activated:Connect(activate)
	return b
end

-- A part slot in the strip: inactive slots are dark and dim; the active one is filled crimson with an accent edge.
local function slotButton(parent: Instance, text: string, activate: () -> ()): TextButton
	local b = Hud.make("TextButton", parent, {
		Name = text, Text = text, Font = Enum.Font.GothamMedium, TextColor3 = T.Muted, TextSize = 13,
		BorderSizePixel = 0, BackgroundColor3 = INK, BackgroundTransparency = .45, AutoButtonColor = false, Selectable = true,
	}) :: TextButton
	local edge = Hud.make("UIStroke", b, { Name = "Edge", ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = CRIMSON_EDGE, Enabled = false }) :: UIStroke
	b.SelectionGained:Connect(function() edge.Enabled = true end)
	b.SelectionLost:Connect(function() edge.Enabled = b:GetAttribute("Active") == true end)
	b.Activated:Connect(activate)
	return b
end

local function paint(slot: TextButton, active: boolean)
	slot:SetAttribute("Active", active)
	slot.BackgroundColor3 = if active then CRIMSON else INK
	slot.BackgroundTransparency = if active then 0 else .45
	slot.TextColor3 = if active then T.Ivory else T.Muted
	local edge = slot:FindFirstChild("Edge")
	if edge and edge:IsA("UIStroke") then edge.Enabled = active end
end

local BOX = table.freeze({
	Vector3.new(-1, -1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, 1, 1),
	Vector3.new(1, -1, -1), Vector3.new(1, -1, 1), Vector3.new(1, 1, -1), Vector3.new(1, 1, 1),
})

-- Nearest camera at this orientation that keeps every corner in view: the ViewportModel fit (EgoMoose, MIT).
local function fit(corners: { Vector3 }, orientation: CFrame, tanX: number, tanY: number): CFrame
	local inverse = (orientation - orientation.Position):Inverse()
	local furthest = math.huge
	for _, corner in corners do furthest = math.min(furthest, (inverse * corner).Z) end
	local hMax, hMin, vMax, vMin = -math.huge, math.huge, -math.huge, math.huge
	for _, corner in corners do
		local p = inverse * corner
		local h, v = tanX * (furthest - p.Z), tanY * (furthest - p.Z)
		hMax, hMin = math.max(hMax, p.X + h, p.X - h), math.min(hMin, p.X + h, p.X - h)
		vMax, vMin = math.max(vMax, p.Y + v, p.Y - v), math.min(vMin, p.Y + v, p.Y - v)
	end
	local distance = math.max((hMax - hMin) / 2 / tanX, (vMax - vMin) / 2 / tanY)
	return orientation * CFrame.new((hMax + hMin) / 2, (vMax + vMin) / 2, furthest + distance)
end

-- A shot keeps the box corners of its parts as they rest; framing never builds instances.
local function addShot(self: Stage, lens: Shot, parts: { BasePart })
	if #parts == 0 then return end
	local corners = table.create(#parts * #BOX)
	for _, p in parts do
		local cf, half = p.CFrame, p.Size / 2
		for _, sign in BOX do table.insert(corners, cf * (half * sign)) end
	end
	local framed = table.clone(lens) :: any
	framed.Corners = corners
	table.insert(self.Shots, framed)
end

-- The key a part is sorted by: its name for weapons, its bone for armour.
local function keyOf(kind: string, part: BasePart): string
	if kind == "Armor" then return tostring(part:GetAttribute("AsuraBone")) end
	return part.Name
end

function Inspection.StopShot(self: Stage)
	local tween = self.Tween
	self.Tween = nil
	if tween then tween:Cancel(); tween:Destroy() end
end

function Inspection.FrameShot(self: Stage, smooth: boolean)
	local shot = self.Shots[self.Selected]
	local size = self.Viewport.AbsoluteSize
	if not shot or size.X <= 1 or size.Y <= 1 then
		self.Fitted = nil
		return
	end

	-- Fit a narrower frustum for breathing room, at this shot's own angle plus the stage's orbit.
	self.FitCamera.FieldOfView = shot.Fov * .86
	local aspect = size.X / size.Y
	local tanY = math.tan(math.rad(self.FitCamera.FieldOfView / 2))
	local orientation = CFrame.fromOrientation(math.rad(shot.Pitch) + self.Pitch, math.rad(shot.Yaw) + self.Yaw, 0)
	local goal = fit(shot.Corners, orientation, tanY * aspect, tanY)
	goal += goal.ZVector * Plan.depth(self.Zoom)
	self:StopShot()
	if not smooth or Effects.reducedMotion() then
		self.Camera.CFrame, self.Camera.FieldOfView = goal, shot.Fov
		self.Fitted, self.FitAspect = shot, aspect
		return
	end
	self.Fitted = nil
	local settle = shot.Settle == "Out"
	local tween = TweenService:Create(self.Camera,
		TweenInfo.new(shot.Duration, if settle then Enum.EasingStyle.Quart else Enum.EasingStyle.Sine,
			if settle then Enum.EasingDirection.Out else Enum.EasingDirection.InOut),
		{ CFrame = goal, FieldOfView = shot.Fov })
	self.Tween = tween
	tween.Completed:Once(function()
		if self.Tween == tween then self.Tween = nil; tween:Destroy() end
	end)
	tween:Play()
end

function Inspection.Select(self: Stage, index: number, instant: boolean?)
	local shot = self.Shots[index]
	if not shot then return end
	self.Selected, self.Yaw, self.Pitch, self.Zoom = index, 0, 0, 1
	self.Root:SetAttribute("InspectionShot", shot.Name)
	-- The overview is index 1. A host can fade the item's title while a part is in focus.
	self.Root:SetAttribute("InspectionFocus", index > 1)
	for i, slot in self.Slots do paint(slot, i == index) end
	self:FrameShot(not instant)
end

function Inspection.Reset(self: Stage)
	self:Select(1)
end

local function clearItem(self: Stage)
	self:StopShot()
	self.Item:Clean()
	self.World:ClearAllChildren()
	table.clear(self.Slots)
	table.clear(self.Shots)
	self.Prop, self.Kind, self.Fitted = nil, nil, nil
	self.Controls.Visible, self.Hint.Visible, self.Strip.Visible = false, false, false
	self.Message.Visible = true
end

-- Message is shown in place of the model, e.g. for an item with nothing to inspect.
function Inspection.Clear(self: Stage, message: string?)
	self.Serial += 1
	self.Key, self.Drag, self.Cursor = nil, nil, nil
	self.Change:Clean()
	clearItem(self)
	self.Message.Text = message or "Select an item to inspect"
end

local function install(self: Stage, source: Model, kind: string)
	local model, parts = Scene.build(self.World, source, kind)
	if #parts == 0 then model:Destroy(); self.Message.Text = "Model unavailable"; return end
	self.Prop, self.Kind = model, kind
	for _, name in Plan.order(kind) do
		local lens = Plan.lens(kind, name)
		if name == "Whole" then
			addShot(self, lens, Scene.parts(self.World))
		else
			local group: { BasePart } = {}
			for _, p in parts do
				if Plan.slotOf(kind, keyOf(kind, p)) == name then table.insert(group, p) end
			end
			addShot(self, lens, group)
		end
	end
	-- One slot per part preset that has parts, in reference order. The overview has no slot; Reset returns to it.
	for index, shot in self.Shots do
		if index == 1 then continue end
		local slot = self.Item:Add(slotButton(self.Tabs, shot.Name, function() self:Select(index) end)) :: TextButton
		slot.Size, slot.LayoutOrder = UDim2.new(1 / (#self.Shots - 1), 0, 1, 0), index
		self.Slots[index] = slot
	end
	self.Message.Visible, self.Controls.Visible, self.Hint.Visible = false, true, true
	self.Strip.Visible = #self.Shots > 1
	-- A new item appears already framed on the overview: no move and no swap.
	self:Select(1, true)
end

function Inspection.Show(self: Stage, kind: string, id: string)
	local key = kind .. "/" .. id
	if self.Key == key or not self.Alive then return end
	self.Serial += 1
	local serial = self.Serial
	self.Key = key
	self.Change:Clean()
	local function load()
		if not self.Alive or self.Serial ~= serial then return end
		clearItem(self)
		self.Message.Text = "Loading model…"
		if id == "Unarmed" or id == "None" then
			self.Message.Text = if id == "None" then "No armour equipped" else "Fighting barehanded"
			return
		end
		local function find(): Model?
			local library = Assets:FindFirstChild("ItemInspectionModels")
			local group = library and library:FindFirstChild(kind)
			local model = group and group:FindFirstChild(id)
			return if model and model:IsA("Model") then model else nil
		end
		local source = find()
		if source then install(self, source, kind); return end
		local timeout = task.delay(6, function()
			if self.Serial == serial and self.Alive then self.Message.Text = "Model unavailable" end
		end)
		self.Change:Add(function() if coroutine.status(timeout) == "suspended" then task.cancel(timeout) end end)
		local watcher: RBXScriptConnection?
		watcher = Assets.DescendantAdded:Connect(function(descendant)
			if descendant.Name ~= id then return end
			local ready = find()
			if self.Serial == serial and self.Alive and ready then
				if watcher then watcher:Disconnect() end
				if coroutine.status(timeout) == "suspended" then task.cancel(timeout) end
				install(self, ready, kind)
			end
		end)
		self.Change:Add(watcher)
	end
	-- A swap is instant: the old item leaves and the new one appears framed on its overview in the same frame.
	load()
end

function Inspection.new(parent: Instance, properties: { [string]: any }?): Stage
	local root = Hud.make("Frame", parent, {
		Name = "ItemInspection", Size = UDim2.new(1, 0, 0, 320), BackgroundColor3 = INK,
		BorderSizePixel = 0, ClipsDescendants = true,
	}) :: Frame
	for key, value in properties or {} do (root :: any)[key] = value end
	local field = Hud.make("Frame", root, {
		Name = "StageLight", Size = UDim2.fromScale(1, 1), BackgroundColor3 = SLATE, BorderSizePixel = 0,
	})
	Hud.make("UIGradient", field, { Rotation = 78, Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(.37, .43), NumberSequenceKeypoint.new(1, 1),
	}) })
	local viewport = Hud.make("ViewportFrame", root, {
		Name = "Model", Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 1, -96),
		BackgroundTransparency = 1, LightColor = KEY, Ambient = AMBIENT,
		LightDirection = Vector3.new(-.7, -1, -.56), Active = true,
	}) :: ViewportFrame
	local camera = Hud.make("Camera", viewport, { FieldOfView = 44 }) :: Camera
	viewport.CurrentCamera = camera
	local world = Hud.make("WorldModel", viewport, {}) :: WorldModel
	local hint = Hud.label(root, "DRAG TO ORBIT", 10, Enum.Font.GothamMedium, T.Muted, {
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -52), Size = UDim2.new(1, -24, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Visible = false,
	})
	local message = Hud.label(root, "Select an item to inspect", 15, T.BodyFont, T.Muted, { Size = UDim2.fromScale(1, 1) })
	local strip = Hud.make("Frame", root, {
		Name = "Shots", AnchorPoint = Vector2.new(.5, 1), Position = UDim2.new(.5, 0, 1, -7),
		Size = UDim2.new(1, -20, 0, 46), BackgroundTransparency = 1, Visible = false,
	}) :: Frame
	Hud.make("Frame", strip, { Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = T.Edge, BackgroundTransparency = .48, BorderSizePixel = 0 })
	local tabs = Hud.make("Frame", strip, { Name = "Focus", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }) :: Frame
	Hud.make("UIListLayout", tabs, { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder })
	local controls = Hud.make("Frame", root, {
		Name = "ViewControls", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -9, 0, 2),
		Size = UDim2.fromOffset(236, 44), BackgroundTransparency = 1, Visible = false, ZIndex = 2,
	}) :: Frame
	Hud.make("UIListLayout", controls, { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder })
	local life = Trove.new()
	local self: Stage = setmetatable({
		Root = root, Viewport = viewport, Camera = camera, World = world, FitCamera = life:Add(Instance.new("Camera")),
		Hint = hint, Message = message, Strip = strip, Tabs = tabs, Controls = controls, Slots = {}, Shots = {},
		Selected = 1, Serial = 0, Yaw = 0, Pitch = 0, Zoom = 1, FitAspect = 0, Alive = true, Life = life,
		Item = Trove.new(), Change = Trove.new(),
	}, Inspection)
	local function changeZoom(factor: number)
		self.Zoom = Plan.zoom(self.Zoom, factor)
		self:FrameShot(false)
	end
	for order, option in {
		{ "<", function() self.Yaw -= Plan.ArrowStep; self:FrameShot(true) end, 44 },
		{ ">", function() self.Yaw += Plan.ArrowStep; self:FrameShot(true) end, 44 },
		{ "-", function() changeZoom(Plan.ZoomButton) end, 44 },
		{ "+", function() changeZoom(1 / Plan.ZoomButton) end, 44 },
		{ "Reset", function() self:Reset() end, 60 },
	} do
		local control = button(controls, option[1] :: string, option[2] :: () -> ())
		control.Size, control.LayoutOrder, control.ZIndex = UDim2.fromOffset(option[3] :: number, 44), order, 3
	end
	life:Connect(viewport.InputBegan, function(input)
		if not self.Controls.Visible or self.Drag then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			self.Drag, self.Cursor = input, input.Position
		end
	end)
	life:Connect(viewport.InputChanged, function(input)
		if self.Controls.Visible and input.UserInputType == Enum.UserInputType.MouseWheel then
			changeZoom(Plan.WheelBase ^ -input.Position.Z)
		end
	end)
	-- Global pointer input stays connected for the stage's whole life. With deferred signals a press and its
	-- release can fire in one batch, so a listener connected at the press could miss the release.
	life:Connect(Input.InputChanged, function(input)
		local drag, cursor = self.Drag, self.Cursor
		if not drag or not cursor then return end
		if input ~= drag and not (drag.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement) then return end
		local point = input.Position
		local delta = point - cursor
		self.Cursor = point
		self.Yaw, self.Pitch = Plan.drag(self.Yaw, self.Pitch, delta.X, delta.Y)
		self:FrameShot(false)
	end)
	life:Connect(Input.InputEnded, function(input)
		if input == self.Drag then self.Drag, self.Cursor = nil, nil end
	end)
	life:Connect(viewport:GetPropertyChangedSignal("AbsoluteSize"), function()
		-- Window open and close scale the viewport without reshaping it; a camera resting on its fit stays fitted.
		local size = viewport.AbsoluteSize
		local fitted = self.Fitted
		if fitted and fitted == self.Shots[self.Selected] and math.abs(size.X / size.Y - self.FitAspect) < 1e-5 then return end
		self:FrameShot(false)
	end)
	root.Destroying:Once(function()
		self.Alive, self.Serial = false, self.Serial + 1
		self:StopShot()
		self.Change:Destroy()
		self.Item:Destroy()
		life:Destroy()
	end)
	return self
end

function Inspection.Destroy(self: Stage)
	if self.Alive then self.Root:Destroy() end
end

return Inspection

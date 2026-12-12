--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/DeviceLayout
-- Batch 25 (#33 #35 #37 #39): places the HUD for the active device. On touch it applies the
-- HudLayout.Touch profile measured inside the device safe area (vitals in the freed bottom centre,
-- spell slots top-right above the combat buttons, objective beside the minimap, target plate and
-- boss bar in the top band, warnings between the thumbstick and the buttons) and restores the
-- authored desktop placement when a keyboard or controller takes over. It also keeps the HUD,
-- touch controls and dialogue inside notches (DeviceSafeInsets); on touch the minimap's Respite
-- blossom grows to a 44-point target and the small controls blossom gives way (Controls and the
-- Codex are Respite entries); a controller reaches Respite from the Arsenal window (Select).
-- Presentation only.
local GuiService = game:GetService("GuiService")
local HudKit = require(script.Parent:WaitForChild("HudKit") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)
local Layout = require(script.Parent:WaitForChild("HudLayout") :: ModuleScript)
local UiWindow = require(script.Parent:WaitForChild("UiWindow") :: ModuleScript)

local Device = {}
Device.__index = Device

-- Frame name in the HUD -> touch rect key, whether its size follows the rect, and its UIScale base.
local MANAGED: { [string]: { Rect: string, Sized: boolean, Base: number? } } = {
	Vitals = { Rect = "Vitals", Sized = false, Base = Layout.Regions.Vitals.Base },
	Loadout = { Rect = "Vitals", Sized = false, Base = Layout.Regions.Vitals.Base },
	ObjectiveTracker = { Rect = "Objective", Sized = false },
	BossBar = { Rect = "Boss", Sized = true },
	TargetPlate = { Rect = "Target", Sized = true },
	CombatCallout = { Rect = "Callout", Sized = true },
}

type Saved = { AnchorPoint: Vector2, Position: UDim2, Size: UDim2, Min: Vector2? }

function Device.new(ui: any, input: any, extras: { ScreenGui }, arsenal: any?, pause: any?): any
	local self = setmetatable({ Ui = ui, Input = input, Saved = {} :: { [string]: Saved }, Touch = false, Links = {} }, Device) :: any
	for _, gui in { ui.Gui, table.unpack(extras) } do
		pcall(function() (gui :: any).ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets end)
	end
	local function refresh() self:Apply() end
	table.insert(self.Links, (ui.Gui :: ScreenGui):GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh))
	local previous = input.OnDeviceChanged
	input.OnDeviceChanged = function(device: string) if previous then previous(device) end; refresh() end
	self.RestoreDevice = function() input.OnDeviceChanged = previous end
	if arsenal and pause then self:MenuRoute(arsenal, pause) end
	local bossBar = ui.Gui:FindFirstChild("BossBar")
	if bossBar then table.insert(self.Links, bossBar:GetAttributeChangedSignal("AsuraBossDepth"):Connect(refresh)) end
	local minimap = ui.Gui:FindFirstChild("Minimap")
	if minimap and minimap:IsA("GuiObject") then
		table.insert(self.Links, minimap:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() self:Blossoms(ui.Gui, self.Touch) end))
	end
	refresh()
	return self
end

local function constraint(frame: GuiObject): UISizeConstraint?
	return frame:FindFirstChildOfClass("UISizeConstraint")
end

-- The HUD stays inside the core-UI safe area so nothing hides under the top bar, but its blackouts must still reach every screen edge.
local function fullBleed(frame: Instance?)
	if not frame or not frame:IsA("GuiObject") then return end
	local topLeft, bottomRight = GuiService:GetGuiInset()
	frame.Position = UDim2.fromOffset(-topLeft.X, -topLeft.Y)
	frame.Size = UDim2.new(1, topLeft.X + bottomRight.X, 1, topLeft.Y + bottomRight.Y)
end

function Device.Apply(self: any)
	local gui = self.Ui.Gui :: ScreenGui
	fullBleed(gui:FindFirstChild("Death"))
	fullBleed(gui:FindFirstChild("PortalVeil"))
	for _, child in gui:GetChildren() do fullBleed(child:FindFirstChild("Backdrop")) end
	self:Place(self.Input.Device == "Touch")
end

function Device.Place(self: any, touch: boolean)
	local gui = self.Ui.Gui :: ScreenGui
	local size = gui.AbsoluteSize
	self.Touch = touch
	self.Ui.TouchHud = touch -- HudVisibility: pointer-only buttons give way on touch
	self:Blossoms(gui, touch)
	if size.X < 2 or size.Y < 2 then return end
	local rects = Layout.touch(size.X, size.Y)
	for name, spec in MANAGED do
		local frame = gui:FindFirstChild(name)
		if not frame or not frame:IsA("GuiObject") then continue end
		local limit = constraint(frame)
		local saved = self.Saved[name]
		if not saved then
			saved = { AnchorPoint = frame.AnchorPoint, Position = frame.Position, Size = frame.Size, Min = if limit then limit.MinSize else nil }
			self.Saved[name] = saved
		end
		local scale = frame:FindFirstChildOfClass("UIScale")
		if name == "BossBar" then -- desktop draws no backing plate (it lay over the melee); a stroke carries the text
			local plate = frame:FindFirstChild("Header")
			if plate and plate:IsA("GuiObject") then plate.Visible = touch end
			for _, label in frame:GetChildren() do
				if label:IsA("TextLabel") and not touch then label.TextStrokeTransparency = math.min(label.TextStrokeTransparency, 0.35) end
			end
		end
		if touch then
			local r = rects[spec.Rect]
			frame.AnchorPoint, frame.Position = Vector2.zero, UDim2.fromOffset(math.floor(r.X), math.floor(r.Y))
			if spec.Sized then
				frame.Size = UDim2.fromOffset(math.floor(r.W), frame.Size.Y.Offset)
				if limit then limit.MinSize = Vector2.new(math.min(limit.MinSize.X, math.floor(r.W)), limit.MinSize.Y) end
			end
			if spec.Base then
				local targetScale = r.W / Layout.Regions.Vitals.Size[1]
				frame:SetAttribute("AsuraScaleBase", targetScale / HudKit.factor())
				if scale then scale.Scale = targetScale end
			end
		else
			frame.AnchorPoint, frame.Position, frame.Size = saved.AnchorPoint, saved.Position, saved.Size
			if limit and saved.Min then limit.MinSize = saved.Min end
			if name == "BossBar" then -- HudLayout.Regions.Boss: above the vitals, as wide as the action bar
				local depth = frame:GetAttribute("AsuraBossDepth") or Layout.Regions.Boss.Size[2] -- how far down the frame draws
				frame.AnchorPoint = Vector2.new(0.5, 1)
				frame.Position = UDim2.new(0.5, 0, 1, -Layout.bossBottom(size.Y) + saved.Size.Y.Offset - depth)
				frame.Size = UDim2.fromOffset(math.floor(Layout.rect("Boss", size.X, size.Y).W), saved.Size.Y.Offset)
			end
			if spec.Base then
				frame.Position = UDim2.new(0.5, 0, 1, -Layout.vitalsBottom(size.Y))
				frame:SetAttribute("AsuraScaleBase", nil)
				if scale then scale.Scale = math.max(spec.Base * HudKit.factor(), Layout.Regions.Vitals.MinScale or 0) end
			end
		end
	end
end

-- Minimap blossoms: Respite (≡) is the touch menu button, so it gets a 44-point target there.
local TOUCH_TARGET: number = 44
local BLOSSOM_SIZE: number = 30 -- SakuraMinimap's Sakura.roundButton size
Device.TouchTarget, Device.BlossomSize = TOUCH_TARGET, BLOSSOM_SIZE
function Device.Blossoms(self: any, gui: ScreenGui, touch: boolean)
	local map = gui:FindFirstChild("Minimap")
	if not map or not map:IsA("GuiObject") then return end
	local mapScale = map:FindFirstChildOfClass("UIScale")
	local mapFactor: number = if mapScale then mapScale.Scale else 1
	local shown: number = BLOSSOM_SIZE * mapFactor -- on-screen points
	for _, b in map:GetDescendants() do
		if b:IsA("TextButton") and (b.Text == "≡" or b.Text == "?") then
			local grow = (b:FindFirstChild("TouchGrow") :: UIScale?) or (HudKit.make("UIScale", b, { Name = "TouchGrow" }) :: UIScale)
			local wanted: number = TOUCH_TARGET / shown
			grow.Scale = if touch and b.Text == "≡" then math.max(1, wanted) else 1
			b.Visible = not (touch and b.Text == "?")
		end
	end
end

-- Respite and Codex buttons in the Arsenal window: the controller's way to settings and lore.
function Device.MenuRoute(self: any, arsenal: any, pause: any)
	local body = arsenal.Window.Body :: Frame
	local hint = arsenal.Hint :: TextLabel
	hint.Size = UDim2.new(1, -236, 0, 36)
	local row = HudKit.make("Frame", body, { Name = "MenuRoute", AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1),
		Size = UDim2.fromOffset(228, 36), BackgroundTransparency = 1 }) :: Frame
	HudKit.make("UIListLayout", row, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8),
		HorizontalAlignment = Enum.HorizontalAlignment.Right, SortOrder = Enum.SortOrder.LayoutOrder })
	local function leave() UiWindow.close(arsenal.Window) end
	local respite = UiKit.button(row, "Respite", "Secondary", function() leave(); task.defer(function() pause:Open() end) end)
	local codex = UiKit.button(row, "Codex", "Secondary", function() leave(); if self.Ui.OpenCodex then self.Ui.OpenCodex() end end)
	for order, button in { respite, codex } do
		button.LayoutOrder, button.Size = order, UDim2.fromOffset(110, 36)
	end
	self.Route = row
end

function Device.Destroy(self: any)
	for _, link in self.Links do link:Disconnect() end
	table.clear(self.Links)
	self.RestoreDevice()
	self:Place(false)
	self.Ui.TouchHud = false
	if self.Route then self.Route:Destroy() end
end

return Device

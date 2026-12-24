--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/SakuraMinimap
-- The lobby radar shows the walked route, nearby fighters and altars. Outside the lobby its
-- controls fold into the navigation row and the full map takes over.
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
local World = require(Shared:WaitForChild("Shared"):WaitForChild("WorldDefinitions") :: ModuleScript) :: any
local HudKit = require(script.Parent:WaitForChild("HudKit") :: ModuleScript)
local Sakura = require(script.Parent:WaitForChild("SakuraKit") :: ModuleScript)
local RouteLayer = require(script.Parent:WaitForChild("MinimapRoute") :: ModuleScript)
local FrameArt = require(script.Parent:WaitForChild("FrameArt") :: ModuleScript)

local Map = {}
local C = Sakura.Colors

-- Customization ------------------------------------------------------------------------------
local DIAMETER = 150
local RANGE = 140 -- studs from centre to rim
local DOT_POOL = 24
local ALTAR_POOL = 8

-- Altars never move (World is frozen at load), so their points are built once.
local altarPositions: { Vector3 } = {}
for _, altar in World.Altars do
	local p = altar.Placement
	table.insert(altarPositions, Vector3.new(p.X, p.Y, p.Z))
end

local CLUSTER = Vector2.new(35, 35) -- first blossom of the radar-less row, in root pixels
local CLUSTER_STEP = 38
local TOUCH_TARGET = 44

-- Slot is the blossom's place in the radar-less row; MapOnly blossoms exist only without the radar.
export type Button = { Glyph: string, Angle: number, Press: () -> (), Slot: number, MapOnly: boolean? }
type Blossom = { Holder: GuiObject, Button: TextButton, Rim: UDim2, Row: UDim2, MapOnly: boolean, Slot: number, Seat: ImageLabel? }
export type View = { Root: Frame, Disc: Frame, Letters: { [number]: TextLabel }, Dots: { Frame }, Altars: { Frame }, Region: TextLabel, State: any,
	Route: RouteLayer.View, Blossoms: { Blossom }, Radar: boolean, Touch: boolean,
	Ring: ImageLabel?, Framed: boolean, -- the bronze frame (FrameArt), off on touch and until its art is approved
	LastLook: Vector3?, LastOrigin: Vector3?, UsedDots: number, UsedAltars: number }

local function dot(parent: Instance, size: number, color: Color3, diamond: boolean): Frame
	local d = HudKit.make("Frame", parent, {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), BackgroundColor3 = color,
		BorderSizePixel = 0, Rotation = if diamond then 45 else 0, Visible = false, ZIndex = 3,
	}) :: Frame
	if not diamond then HudKit.make("UICorner", d, { CornerRadius = UDim.new(1, 0) }) end
	HudKit.make("UIStroke", d, { Color = C.Ink, Thickness = 1 })
	return d
end

-- Radar (lobby) or radar-less row (open world). Touch grows the Map blossom to a 44 pt target the way DeviceLayout does for the others.
-- With the bronze frame on, all three buttons sit in its seats, or each in a seat of its own along the row.
local function arrange(view: View, radar: boolean, touch: boolean)
	view.Radar, view.Touch = radar, touch
	view.Disc.Visible = radar
	local framed = view.Ring ~= nil and FrameArt.on() and not touch
	if view.Framed ~= framed then view.LastLook = nil end -- the compass letters move in or out
	view.Framed = framed
	if view.Ring then view.Ring.Visible = framed and radar end
	local scale = view.Root:FindFirstChildOfClass("UIScale")
	for _, b in view.Blossoms do
		if framed then
			local seat = FrameArt.Seats[4 - b.Slot]
			b.Holder.Position = if radar then UDim2.fromOffset(seat[1], seat[2]) else UDim2.fromOffset(CLUSTER.X + (b.Slot - 1) * FrameArt.RowStep, CLUSTER.Y)
		else
			b.Holder.Position = if radar then b.Rim else b.Row
		end
		local drawn = b.Holder:FindFirstChild("Disc")
		if b.Seat and drawn and drawn:IsA("GuiObject") then b.Seat.Visible, drawn.Visible = framed, not framed end
		if b.MapOnly then
			b.Holder.Visible = framed or not radar
			local grow = (b.Button:FindFirstChild("TouchGrow") :: UIScale?) or (HudKit.make("UIScale", b.Button, { Name = "TouchGrow" }) :: UIScale)
			grow.Scale = if touch then math.max(1, TOUCH_TARGET / (30 * (if scale then scale.Scale else 1))) else 1
		end
	end
end

function Map.new(gui: ScreenGui, state: any, buttons: { Button }): View
	local root = HudKit.make("Frame", gui, {
		Name = "Minimap", Position = UDim2.fromOffset(20, 66), Size = UDim2.fromOffset(DIAMETER + 40, DIAMETER + 40), BackgroundTransparency = 1,
	}) :: Frame
	root.Destroying:Once(HudKit.bindScale(root, 0.82))
	local centre = UDim2.fromOffset((DIAMETER + 40) / 2, (DIAMETER + 40) / 2)
	local disc = Sakura.medallion(root, DIAMETER, centre)
	disc.BackgroundTransparency = 0.23
	for _, rotation in { 0, 90 } do -- faint crosshair
		HudKit.make("Frame", disc, {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -24, 0, 1), Rotation = rotation,
			BackgroundColor3 = C.Gold, BackgroundTransparency = 0.85, BorderSizePixel = 0,
		})
	end
	local letters: { [number]: TextLabel } = {}
	for i, text in { "N", "E", "S", "W" } do
		letters[(i - 1) * 90] = HudKit.label(disc, text, if text == "N" then 15 else 12, HudKit.BodyFont, if text == "N" then C.Gold else C.Ivory, {
			AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(16, 16), ZIndex = 4, TextStrokeTransparency = 0.3,
		})
	end
	HudKit.label(disc, "▲", 15, Enum.Font.GothamBold, C.Ivory, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(20, 20), ZIndex = 5, TextStrokeTransparency = 0.2,
	})
	local route = RouteLayer.new(disc, DIAMETER)
	local dots, altars = {}, {}
	for i = 1, DOT_POOL do dots[i] = dot(disc, 7, C.Crimson, false) end
	for i = 1, ALTAR_POOL do altars[i] = dot(disc, 8, C.Gold, true) end
	local region = HudKit.label(disc, "", 12, HudKit.TitleFont, C.Ivory, {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.66, 0), Size = UDim2.fromOffset(110, 14), ZIndex = 4, TextStrokeTransparency = 0.3,
	})
	local blossoms: { Blossom } = {}
	for _, b in buttons do
		local a = math.rad(b.Angle - 90)
		local r = DIAMETER * 0.5 + 4
		local rim = centre + UDim2.fromOffset(math.cos(a) * r, math.sin(a) * r)
		local button = Sakura.roundButton(root, 30, rim, b.Glyph)
		button.TextSize, button.Font = 15, Enum.Font.GothamBold
		button.Activated:Connect(b.Press)
		local holder = button.Parent :: GuiObject
		local seat: ImageLabel? = nil
		if FrameArt.ready() then
			local inset = (30 - FrameArt.Button) / 2
			local image = FrameArt.image(holder, "Seat", FrameArt.Ids.Button, UDim2.fromOffset(inset, inset), FrameArt.Button, FrameArt.Button, 1)
			image.Visible, holder.ZIndex = false, 3 -- the buttons stand on the ring
			FrameArt.focus(button, image)
			seat = image
		end
		holder.Visible = b.MapOnly ~= true
		table.insert(blossoms, { Holder = holder, Button = button, Rim = rim, Row = UDim2.fromOffset(CLUSTER.X + (b.Slot - 1) * CLUSTER_STEP, CLUSTER.Y), MapOnly = b.MapOnly == true, Slot = b.Slot, Seat = seat })
	end
	local view: View = { Root = root, Disc = disc, Letters = letters, Dots = dots, Altars = altars, Region = region, State = state, Route = route,
		Blossoms = blossoms, Radar = true, Touch = false, Ring = nil, Framed = false, UsedDots = 0, UsedAltars = 0 }
	if FrameArt.ready() then
		local r = FrameArt.Ring
		view.Ring = FrameArt.image(root, "Ring", FrameArt.Ids.Ring, UDim2.fromOffset(r.X, r.Y), r.W, r.H, 2)
		arrange(view, true, false)
	end
	return view
end

-- Places `offset` (world, studs) on the disc relative to the camera's flat heading.
local function place(gui: Frame, offset: Vector3, look: Vector3, right: Vector3)
	local x, y = offset:Dot(right) / RANGE, -offset:Dot(look) / RANGE
	local distance = math.sqrt(x * x + y * y)
	local edge = distance > 0.86
	if edge then x, y = x / distance * 0.86, y / distance * 0.86 end
	local position = UDim2.fromScale(0.5 + x * 0.5, 0.5 + y * 0.5)
	if gui.Position ~= position then gui.Position = position end
	-- A marker is solid (0) or rim-dimmed (0.55); a stored 0.55 does not read back exactly, so compare the state.
	if (gui.BackgroundTransparency > 0) ~= edge then gui.BackgroundTransparency = if edge then 0.55 else 0 end
	if not gui.Visible then gui.Visible = true end
end

-- `route` is ObjectiveController's staged route (ui.Route), nil when guidance is hidden. `radar`
-- is false beyond the lobby: only the blossom row is arranged then.
function Map.step(view: View, route: RouteLayer.Route?, radar: boolean, touch: boolean)
	if radar ~= view.Radar or touch ~= view.Touch or view.Framed ~= (view.Ring ~= nil and FrameArt.on() and not touch) then arrange(view, radar, touch) end
	if not radar then return end
	local camera = Workspace.CurrentCamera
	local own = view.State:Own()
	local root = own and own.Root
	if not camera or not root then return end
	local origin: Vector3 = root.Position
	local flat = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	local look = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	local right = look:Cross(Vector3.yAxis)
	local headingChanged = look ~= view.LastLook
	if headingChanged then
		view.LastLook = look
		local heading = math.atan2(look.X, -look.Z)
		local reach = DIAMETER * 0.5 - 13 - (if view.Framed then FrameArt.Letters else 0)
		for bearing, letter in view.Letters do
			local a = math.rad(bearing) - heading
			letter.Position = UDim2.new(0.5, math.sin(a) * reach, 0.5, -math.cos(a) * reach)
		end
	end
	RouteLayer.step(view.Route, route, origin, look, right, RANGE)
	local used = 0
	for _, entity in view.State.Entities do
		if used == #view.Dots then break end
		if entity ~= own and entity.Root and view.State:IsAlive(entity) then
			local offset = entity.Root.Position - origin
			if offset.Magnitude < RANGE * 2 then
				used += 1
				local d = view.Dots[used]
				local color = if view.State:IsHostile(entity) then C.Crimson else C.Blossom
				if d.BackgroundColor3 ~= color then d.BackgroundColor3 = color end
				place(d, offset, look, right)
			end
		end
	end
	for i = used + 1, view.UsedDots do view.Dots[i].Visible = false end
	view.UsedDots = used
	if headingChanged or origin ~= view.LastOrigin then
		view.LastOrigin = origin
		used = 0
		for _, position in altarPositions do
			if used == #view.Altars then break end
			local offset = position - origin
			if offset.Magnitude < RANGE * 1.5 then
				used += 1
				place(view.Altars[used], offset, look, right)
			end
		end
		for i = used + 1, view.UsedAltars do view.Altars[i].Visible = false end
		view.UsedAltars = used
	end
	local id = Players.LocalPlayer:GetAttribute("AsuraRegion")
	local info = if type(id) == "string" then World.Regions[id] else nil
	local name = if info then info.Name else ""
	if view.Region.Text ~= name then view.Region.Text = name end
end

return table.freeze(Map)

--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/CharacterCreation
-- The Emissary's appearance: skin, hair, wraps and headband, the free looks the profile already
-- saves. Each change is equipped through the shop's EquipCosmetic action, and the server rebuilds
-- the live character's attire (FighterAppearance.Look), so the figure on screen is the real one.
-- Newcomers see it once after the title screen; anyone can reopen it from the Respite menu.
-- Keyboard: Up/Down choose a row, Left/Right change it, Enter confirms. Gamepad: D-pad and A.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local ContextActionService = game:GetService("ContextActionService")

local InputMap = require(ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("Shared"):WaitForChild("InputMap") :: ModuleScript) :: any
local Forge = require(script.Parent:WaitForChild("HudForge") :: ModuleScript)
local QaOpening = require(script.Parent:WaitForChild("QaOpening") :: ModuleScript)
local Catalog = require(ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("ShopCatalog") :: ModuleScript) :: any -- mapped beside Shared, not in it
local Effects = require(ReplicatedStorage.AsurasPath.Shared:WaitForChild("EffectsPreference") :: ModuleScript) :: any

local C = Forge.Color
local Creation = {}
local MENU_ACTION = "AsuraCreationMenu"

-- Rows in screen order. Names are written for this game; the catalog's names date from the arena.
Creation.Rows = table.freeze({
	{ Slot = "Skin", Label = "Skin", Options = { "Skin_Light", "Skin_Tan", "Skin_Deep" } },
	{ Slot = "Hair", Label = "Hair", Options = { "Hair_None", "Hair_Crop", "Hair_Sweep" } },
	{ Slot = "Wrap", Label = "Wraps", Options = { "Wrap_White", "Wrap_Crimson", "Wrap_Cyan", "Wrap_Gold" } },
	{ Slot = "Accessory", Label = "Headband", Options = { "Accessory_None", "Accessory_RedBand", "Accessory_CyanBand", "Accessory_GoldBand" } },
})
Creation.Names = table.freeze({
	Skin_Light = "Light", Skin_Tan = "Tan", Skin_Deep = "Deep",
	Hair_None = "Shaved", Hair_Crop = "Cropped, with a queue", Hair_Sweep = "Long tail",
	Wrap_White = "Undyed linen", Wrap_Crimson = "Cinnabar", Wrap_Cyan = "Glacier", Wrap_Gold = "Gilt",
	Accessory_None = "None", Accessory_RedBand = "Cinnabar band", Accessory_CyanBand = "Glacier band", Accessory_GoldBand = "Gilt band",
})
Creation.Defaults = table.freeze({ Skin = "Skin_Tan", Hair = "Hair_Crop", Wrap = "Wrap_White", Accessory = "Accessory_None" })
Creation.Debounce = 0.3 -- seconds a row must rest before its choice is sent

-- The options a row offers: the ones the profile owns, in row order. Free looks are owned by every
-- profile from creation (ProfileSchema.Default), so a row is never empty.
function Creation.owned(row: { Options: { string } }, owned: { [string]: boolean }?): { string }
	local list = {}
	for _, id in row.Options do
		if Catalog.Cosmetics[id] and (owned == nil or owned[id] == true) then table.insert(list, id) end
	end
	return list
end

-- Steps an option list from `current` by `delta`, wrapping at both ends.
function Creation.step(list: { string }, current: string, delta: number): string
	if #list == 0 then return current end
	local index = table.find(list, current) or 1
	return list[((index - 1 + delta) % #list) + 1]
end

-- The camera shot stands in front of the character and aims a little to one side of it, so the figure sits
-- centre-right, clear of the option column on the left.
function Creation.shot(root: CFrame): CFrame
	local eye = root * CFrame.new(1.6, 0.9, -8.2)
	local focus = root * CFrame.new(0.9, 0.35, 0)
	return CFrame.lookAt(eye.Position, focus.Position)
end

type RowView = { Row: any, List: { string }, Value: TextLabel, Rule: Frame, Label: TextLabel, Current: string }

local open = false

-- Shows the screen and yields until the player confirms. `remote` is the ShopIntent RemoteEvent.
function Creation.Open(ui: any, input: any, camera: any, remote: RemoteEvent)
	if open then return end
	open = true
	local player = Players.LocalPlayer
	local character = player.Character or player.CharacterAdded:Wait()
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	input:SetMenu(true, "Creation")
	ui.CreationOpen = true
	if root then camera.DialogueFrame = Creation.shot(root.CFrame) end

	local profile: any = nil
	local received = Instance.new("BindableEvent")
	local listen = remote.OnClientEvent:Connect(function(payload: any)
		if type(payload) == "table" and type(payload.profile) == "table" then
			profile = payload.profile
			received:Fire()
		end
	end)
	remote:FireServer({ action = "GetProfile" })
	task.delay(4, function() received:Fire() end)
	if profile == nil then received.Event:Wait() end
	local owned = profile and profile.ownedCosmetics
	local equipped = (profile and profile.equippedCosmetics) or Creation.Defaults

	local gui = Forge.make("ScreenGui", player:WaitForChild("PlayerGui"), {
		Name = "AsuraCreation", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 58, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}) :: ScreenGui
	local shade = Forge.make("Frame", gui, { Name = "Shade", Size = UDim2.fromScale(0.62, 1), BackgroundColor3 = C.Lacquer, BorderSizePixel = 0 }) :: Frame
	Forge.make("UIGradient", shade, { Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(0.55, 0.45), NumberSequenceKeypoint.new(1, 1),
	}) })
	local column = Forge.make("Frame", gui, { Name = "Column", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.07, 0, 0.5, 0),
		Size = UDim2.fromOffset(380, 470), BackgroundTransparency = 1 }) :: Frame
	local scale = Forge.make("UIScale", column, {}) :: UIScale
	Forge.make("UISizeConstraint", column, { MinSize = Vector2.new(300, 0) })

	Forge.wheel(column, "Seal", UDim2.fromOffset(17, 21), 34, C.Bronze)
	Forge.text(column, "The Emissary", 15, Forge.BodyFont, C.Muted, { Position = UDim2.fromOffset(42, 13), Size = UDim2.fromOffset(300, 18), TextXAlignment = Enum.TextXAlignment.Left })
	Forge.text(column, Forge.tracked("Appearance"), 34, Forge.TitleFont, C.Ivory, {
		Position = UDim2.fromOffset(0, 40), Size = UDim2.fromOffset(380, 42), TextXAlignment = Enum.TextXAlignment.Left,
	})
	Forge.hairline(column, "Rule", UDim2.fromOffset(0, 90), UDim2.fromOffset(300, 1), C.Bronze, "right")

	local rows: { RowView } = {}
	local change: (number, number) -> ()
	for i, row in Creation.Rows do
		local y = 116 + (i - 1) * 70
		local list = Creation.owned(row, owned)
		local current = equipped[row.Slot] or Creation.Defaults[row.Slot]
		if not table.find(list, current) then current = list[1] or current end
		local labelText = Forge.text(column, row.Label, 13, Forge.BodyFont, C.Muted, {
			Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(300, 16), TextXAlignment = Enum.TextXAlignment.Left,
		})
		local left = Forge.text(column, "‹", 26, Forge.TitleFont, C.Muted, { Position = UDim2.fromOffset(0, y + 18), Size = UDim2.fromOffset(22, 30) })
		local value = Forge.text(column, Creation.Names[current] or current, 23, Forge.TitleFont, C.Ivory, {
			Position = UDim2.fromOffset(28, y + 18), Size = UDim2.fromOffset(250, 30), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		})
		local right = Forge.text(column, "›", 26, Forge.TitleFont, C.Muted, { Position = UDim2.fromOffset(284, y + 18), Size = UDim2.fromOffset(22, 30) })
		local rule = Forge.hairline(column, "Focus", UDim2.fromOffset(0, y + 54), UDim2.fromOffset(306, 1), C.Gilt, "right")
		rule.Visible = false
		local count = #list
		if count <= 1 then left.TextTransparency, right.TextTransparency = 0.7, 0.7 end
		rows[i] = { Row = row, List = list, Value = value, Rule = rule, Label = labelText, Current = current }
		for _, pair in { { left, -1 }, { right, 1 } } do
			local hit = Forge.make("TextButton", column, { Text = "", BackgroundTransparency = 1, Position = pair[1].Position - UDim2.fromOffset(6, 4),
				Size = UDim2.fromOffset(34, 38), AutoButtonColor = false }) :: TextButton
			hit.Activated:Connect(function() change(i, pair[2]) end)
		end
	end

	-- The button and its hint sit on a lacquer fade from the corner, so the lit world behind them
	-- cannot wash them out. It is clear from the diagonal midline back, so it draws no edge.
	local corner = Forge.make("Frame", gui, { Name = "CornerShade", AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1),
		Size = UDim2.fromScale(0.5, 0.4), BackgroundColor3 = C.Lacquer, BorderSizePixel = 0 }) :: Frame
	Forge.make("UIGradient", corner, { Rotation = 45, Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(0.78, 0.55), NumberSequenceKeypoint.new(1, 0.2),
	}) })
	local confirm = Forge.make("TextButton", gui, { Name = "Confirm", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -64, 1, -56),
		Size = UDim2.fromOffset(250, 54), BackgroundColor3 = C.Lacquer, BackgroundTransparency = 0.15, AutoButtonColor = false,
		Text = "Enter the Path", Font = Forge.TitleFont, TextSize = 24, TextColor3 = C.Ivory }) :: TextButton
	local confirmRim = Forge.rim(confirm, C.Bronze, 0.2)
	local confirmScale = Forge.make("UIScale", confirm, {}) :: UIScale
	Forge.chisel(confirm, UDim2.new(0, 0, 0.5, 0), 14)
	Forge.chisel(confirm, UDim2.new(1, 0, 0.5, 0), 14)
	local hint = Forge.text(gui, "Change it later from the Respite menu.", 13, Forge.BodyFont, C.Muted, {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -64, 1, -28), Size = UDim2.fromOffset(320, 16), TextXAlignment = Enum.TextXAlignment.Right,
		TextStrokeTransparency = 0.3,
	})
	local hintScale = Forge.make("UIScale", hint, {}) :: UIScale

	local function fit()
		local h = gui.AbsoluteSize.Y
		local f = math.clamp(h / 900, 0.62, 1.4)
		scale.Scale, confirmScale.Scale, hintScale.Scale = f, f, f
	end
	fit()
	local resize = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	local focus = 1
	local pending: { [string]: number } = {}
	local function paint()
		for i, view in rows do
			local on = i == focus
			view.Rule.Visible = on
			view.Value.TextColor3 = if on then C.Gilt else C.Ivory
			view.Label.TextColor3 = if on then C.Ivory else C.Muted
		end
	end
	local function send(slot: string, id: string)
		local stamp = os.clock()
		pending[slot] = stamp
		task.delay(Creation.Debounce, function()
			if pending[slot] == stamp and open then
				pending[slot] = nil
				remote:FireServer({ action = "EquipCosmetic", itemId = id })
			end
		end)
	end
	function change(i: number, delta: number)
		local view = rows[i]
		if not view then return end
		focus = i
		local nextId = Creation.step(view.List, view.Current, delta)
		if nextId ~= view.Current then
			view.Current = nextId
			view.Value.Text = Creation.Names[nextId] or nextId
			send(view.Row.Slot, nextId)
		end
		paint()
	end
	paint()

	local done = Instance.new("BindableEvent")
	local function finish()
		for slot, _ in pending do
			for _, view in rows do
				if view.Row.Slot == slot then remote:FireServer({ action = "EquipCosmetic", itemId = view.Current }) end
			end
		end
		table.clear(pending)
		done:Fire()
	end
	confirm.MouseEnter:Connect(function() confirmRim.Color, confirm.TextColor3 = C.Gilt, C.Gilt end)
	confirm.MouseLeave:Connect(function() confirmRim.Color, confirm.TextColor3 = C.Bronze, C.Ivory end)
	confirm.Activated:Connect(finish)
	-- Bound above the default camera and movement, which would otherwise take the arrows and WASD
	-- (Right orbited the camera and Down never left the first rows).
	ContextActionService:BindActionAtPriority(MENU_ACTION, function(_: string, state: Enum.UserInputState, io: InputObject): Enum.ContextActionResult
		if state ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Sink end
		local step = InputMap.menuStep(io.KeyCode)
		if step == "Up" then
			focus = math.max(1, focus - 1); paint()
		elseif step == "Down" then
			focus = math.min(#rows, focus + 1); paint()
		elseif step == "Left" then
			change(focus, -1)
		elseif step == "Right" then
			change(focus, 1)
		elseif step == "Confirm" or step == "Back" then
			finish()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 10, table.unpack(InputMap.menuKeys()))
	-- The shot follows the character if the server moves it (spawn settle, respawn).
	local follow = task.spawn(function()
		while open do
			local body = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if body then camera.DialogueFrame = Creation.shot(body.CFrame) end
			task.wait(0.25)
		end
	end)

	column.Position = UDim2.new(0.07, -Effects.motion(14), 0.5, 0)
	TweenService:Create(column, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(0.07, 0, 0.5, 0) }):Play()

	local stopQa = QaOpening.watch(finish) -- the same handler as the button and Confirm
	done.Event:Wait()
	stopQa()
	open = false
	task.cancel(follow)
	ContextActionService:UnbindAction(MENU_ACTION); resize:Disconnect(); listen:Disconnect()
	received:Destroy(); done:Destroy()
	camera.DialogueFrame = nil
	ui.CreationOpen = false
	input:SetMenu(false, "Creation")
	gui:Destroy()
end

return Creation

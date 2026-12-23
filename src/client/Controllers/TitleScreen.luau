--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/TitleScreen
-- The front of the game: a real-time twilight field (TitleScene) under a slowly drifting camera
-- (TitleMotion), the name in spaced Garamond capitals and two menu lines. It opens from black after
-- the loading plate, and closes to black on "Begin Journey", so the prologue's veil follows unseen.
-- The game's own lighting and camera are paused while it shows (Bootstrap reads ui.TitleActive).
-- Keyboard: Up/Down and Enter. Gamepad: D-pad and A. Mouse: hover and click.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local ContextActionService = game:GetService("ContextActionService")
local Workspace = game:GetService("Workspace")

local InputMap = require(ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("Shared"):WaitForChild("InputMap") :: ModuleScript) :: any
local Forge = require(script.Parent:WaitForChild("HudForge") :: ModuleScript)
local QaOpening = require(script.Parent:WaitForChild("QaOpening") :: ModuleScript)
local titleFolder = game:GetService("ReplicatedFirst"):WaitForChild("AsurasTitle")
local TitleScene = require(titleFolder:WaitForChild("TitleScene") :: ModuleScript)
local TitleMotion = require(titleFolder:WaitForChild("TitleMotion") :: ModuleScript)

local C = Forge.Color
local Title = {}
local MENU_ACTION = "AsuraTitleMenu"
Title.Name = "ASURA'S PATH"
Title.Items = table.freeze({ "Begin Journey", "Settings" })
Title.FadeIn, Title.FadeOut = 1.8, 0.9

-- Shows the title and yields until the player chooses Begin Journey. `openSettings` opens the
-- Respite settings page and returns the window's root, whose Visible goes false when it closes.
-- Returns the title's black cover, still opaque: the caller lifts it with Title.release once the
-- next screen (creation or the prologue veil) is up, so the lobby never shows between them.
function Title.Run(ui: any, input: any, openSettings: (() -> GuiObject?)?): ScreenGui
	local player = Players.LocalPlayer
	ui.TitleActive = true
	input:SetMenu(true, "Title")
	local camera = Workspace.CurrentCamera
	-- Adopt the field the loading screen has been showing; build one only if it never ran.
	local live = TitleScene.Live
	TitleScene.Live = nil
	local scene, stop
	if live then
		scene, stop = live.Scene, live.Stop
	else
		scene = TitleScene.build()
		stop = TitleMotion.start(scene, camera)
	end

	local gui = Forge.make("ScreenGui", player:WaitForChild("PlayerGui"), {
		Name = "AsuraTitle", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 70, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}) :: ScreenGui
	local cover = Forge.make("Frame", gui, { Name = "Cover", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0, ZIndex = 20, BackgroundTransparency = if live then 1 else 0 }) :: Frame
	-- A low wash under the left third keeps the name and menu legible over bright sky. The sun sets
	-- about a quarter of the way across, right behind the menu (Play check, 4 Dec), so the wash
	-- stays deep through the middle of the block and dims the sun's glow a little.
	local wash = Forge.make("Frame", gui, { Name = "Wash", Size = UDim2.fromScale(0.55, 1), BackgroundColor3 = C.Lacquer, BorderSizePixel = 0, BackgroundTransparency = 1 }) :: Frame
	Forge.make("UIGradient", wash, { Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.5, 0.52), NumberSequenceKeypoint.new(0.8, 0.86), NumberSequenceKeypoint.new(1, 1),
	}) })

	local block = Forge.make("Frame", gui, { Name = "Block", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.08, 0, 0.46, 0),
		Size = UDim2.fromOffset(620, 330), BackgroundTransparency = 1 }) :: Frame
	local scale = Forge.make("UIScale", block, {}) :: UIScale
	-- The engraved wordmark carries its own wheel and rule (creator, 4 Dec: "more elaborate and intricate").
	local _, nameFill, nameOrnament = TitleScene.wordmark(block, UDim2.fromOffset(620, 116))

	type Item = { Button: TextButton, Line: Frame, Label: string }
	local items: { Item } = {}
	local focus = 1
	local choice = Instance.new("BindableEvent")
	local function pick(label: string) choice:Fire(label) end -- the one way in: button, Confirm key and QaOpening
	local function paint()
		for i, item in items do
			local on = i == focus
			item.Button.TextColor3 = if on then C.Ivory else C.Bone -- Muted vanished into the sunset; the gilt line marks focus
			TweenService:Create(item.Line, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Size = UDim2.fromOffset(if on then 180 else 0, 1) }):Play()
		end
	end
	for i, label in Title.Items do
		local y = 140 + (i - 1) * 52
		local button = Forge.make("TextButton", block, { Name = label, Position = UDim2.fromOffset(26, y), Size = UDim2.fromOffset(300, 36),
			BackgroundTransparency = 1, AutoButtonColor = false, Text = label, Font = Forge.TitleFont, TextSize = 26, TextColor3 = C.Bone,
			TextXAlignment = Enum.TextXAlignment.Left, TextTransparency = 1, TextStrokeTransparency = 0.5, TextStrokeColor3 = C.Lacquer, Selectable = true }) :: TextButton
		local line = Forge.hairline(block, "Focus", UDim2.fromOffset(26, y + 38), UDim2.fromOffset(0, 1), C.Gilt, "right")
		items[i] = { Button = button, Line = line, Label = label }
		button.MouseEnter:Connect(function() focus = i; paint() end)
		button.Activated:Connect(function() pick(label) end)
	end
	paint()

	local function fit()
		local size = gui.AbsoluteSize
		scale.Scale = math.clamp(math.min(size.Y / 900, size.X / 1100), 0.55, 1.5)
	end
	fit()
	local resize = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	-- Bound above the default camera and movement, which would otherwise take the arrows and WASD.
	ContextActionService:BindActionAtPriority(MENU_ACTION, function(_: string, state: Enum.UserInputState, io: InputObject): Enum.ContextActionResult
		if not (gui.Enabled and block.Visible) then return Enum.ContextActionResult.Pass end -- hidden under the loading screen: no key moves its focus
		if state ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Sink end
		local step = InputMap.menuStep(io.KeyCode)
		if step == "Up" then
			focus = math.max(1, focus - 1); paint()
		elseif step == "Down" then
			focus = math.min(#items, focus + 1); paint()
		elseif step == "Confirm" then
			pick(items[focus].Label)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 10, table.unpack(InputMap.menuKeys()))

	-- The loading screen's text sits over the same field: wait for it to dissolve before the menu.
	local loading = player.PlayerGui:FindFirstChild("AsurasPathLoading")
	if loading then
		-- Its wash and this one change places as it goes. One after the other, the field stood bare between them and flashed
		-- (film of 24 Dec: 26, 176, then 154 of 255).
		local under = loading:FindFirstChild("Wash") :: Frame?
		block.Visible = false
		while loading.Parent do
			if under then wash.BackgroundTransparency = 1 - under.BackgroundTransparency end
			task.wait()
		end
		if under then wash.BackgroundTransparency = 0 end
		task.wait(0.4)
		block.Visible = true
	end
	-- Open: the field fades up from black, then the name, then the menu.
	local slow = TweenInfo.new(Title.FadeIn, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	TweenService:Create(cover, slow, { BackgroundTransparency = 1 }):Play()
	TweenService:Create(wash, slow, { BackgroundTransparency = 0 }):Play() -- shown whole, it dropped the frame's brightness in one step
	task.delay(0.6, function()
		for _, layer in { nameFill, nameOrnament } do
			TweenService:Create(layer, TweenInfo.new(1.4, Enum.EasingStyle.Sine), { ImageTransparency = 0 }):Play()
		end
		task.wait(0.7)
		for _, item in items do
			TweenService:Create(item.Button, TweenInfo.new(0.8, Enum.EasingStyle.Sine), { TextTransparency = 0 }):Play()
		end
	end)

	local stopQa = QaOpening.watch(function() pick("Begin Journey") end)
	while true do
		local picked = choice.Event:Wait()
		if picked == "Begin Journey" then break end
		if picked == "Settings" and openSettings then
			gui.Enabled = false
			local window = openSettings()
			while window and window.Visible do task.wait(0.1) end
			gui.Enabled = true
			paint()
		end
	end

	stopQa()
	ContextActionService:UnbindAction(MENU_ACTION); resize:Disconnect()
	local close = TweenService:Create(cover, TweenInfo.new(Title.FadeOut, Enum.EasingStyle.Sine, Enum.EasingDirection.In), { BackgroundTransparency = 0 })
	close:Play()
	close.Completed:Wait()
	stop()
	TitleScene.destroy(scene)
	choice:Destroy()
	ui.TitleActive = false
	input:SetMenu(false, "Title")
	for _, child in gui:GetChildren() do
		if child ~= cover then child:Destroy() end
	end
	return gui
end

-- Fades the cover Title.Run returned and removes it.
function Title.release(gui: ScreenGui, seconds: number?)
	local cover = gui:FindFirstChild("Cover") :: Frame?
	if not cover then gui:Destroy(); return end
	local fade = TweenService:Create(cover, TweenInfo.new(seconds or 0.8, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 })
	fade.Completed:Once(function() gui:Destroy() end)
	fade:Play()
end

return Title

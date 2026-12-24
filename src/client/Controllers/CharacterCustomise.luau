--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/CharacterCustomise
-- The Respite menu's appearance screen. Unlike the first-run creation screen, nothing here is
-- saved until Apply: each change is a LookIntent preview that LookService puts on the live
-- character (others in the server see it too), Cancel puts the saved look back, and leaving the
-- game mid-preview keeps the saved look. Only the four look slots change; stats never do.
-- Mouse: click the arrows and buttons, drag the figure to turn it. Touch: the same with taps.
-- Keyboard: arrows or WASD, Enter, Backspace (Roblox keeps Esc for its own menu). Gamepad: D-pad, A, B, right stick to turn. Turning stays off
-- the combat keys (InputMap owns those); dying closes the screen as a Cancel.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

-- Timed waits: on a place synced without these modules the require fails, and the Respite route
-- falls back to the creation screen instead of hanging.
local function child(parent: Instance?, name: string): Instance
	local found = parent and parent:WaitForChild(name, 8)
	assert(found, "CharacterCustomise is missing " .. name)
	return found
end
local Root = child(ReplicatedStorage, "AsurasPath")
local Shared = child(Root, "Shared")
local InputMap = require(child(Shared, "InputMap") :: ModuleScript) :: any
local Rules = require(child(Shared, "LookRules") :: ModuleScript) :: any
local Effects = require(child(Shared, "EffectsPreference") :: ModuleScript) :: any
local Catalog = require(child(Root, "ShopCatalog") :: ModuleScript) :: any -- mapped beside Shared
local Forge = require(script.Parent:WaitForChild("HudForge") :: ModuleScript)
local Creation = require(script.Parent:WaitForChild("CharacterCreation") :: ModuleScript) :: any

local C = Forge.Color
local Customise = {}
local MENU_ACTION, TURN_ACTION = "AsuraCustomiseMenu", "AsuraCustomiseTurn"
Customise.PreviewDelay = 0.15 -- seconds the choices must rest before a preview is sent
Customise.TurnRate = 2.2 -- radians per second at full right-stick tilt
Customise.ApplyWait = 25 -- seconds; longer than the profile store's own wait for a busy record

-- The creation shot, swung round the character by `yaw` so the figure stays centre-right.
function Customise.shot(root: CFrame, yaw: number): CFrame
	local turned = root * CFrame.Angles(0, yaw, 0)
	return CFrame.lookAt((turned * CFrame.new(1.6, 0.9, -8.2)).Position, (turned * CFrame.new(0.9, 0.35, 0)).Position)
end

local open = false

-- Shows the screen and yields until the player applies or cancels. `remote` is Net.LookIntent.
function Customise.Open(ui: any, input: any, camera: any, remote: RemoteEvent)
	if open then return end
	open = true
	local player = Players.LocalPlayer
	input:SetMenu(true, "Customise")
	ui.CreationOpen = true -- the HUD, pause menu and prompts already stand aside for this flag

	local saved: any, owned: any = nil, nil
	local result = Instance.new("BindableEvent")
	local listen = remote.OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" then return end
		if payload.action == "LookState" and type(payload.look) == "table" then
			saved, owned = payload.look, payload.owned
			result:Fire("State")
		elseif payload.action == "LookResult" then
			result:Fire(payload)
		end
	end)
	remote:FireServer({ action = "Open" })
	local timeout = task.delay(4, function() result:Fire("State") end)
	while saved == nil do
		local got = result.Event:Wait()
		if got == "State" or (type(got) == "table" and got.kind == "Open") then break end
	end
	task.cancel(timeout)
	if type(saved) ~= "table" then
		warn("[Customise] no LookState from the server; the screen stays closed")
		listen:Disconnect(); result:Destroy()
		ui.CreationOpen = false
		input:SetMenu(false, "Customise")
		open = false
		return
	end
	local savedLook = Rules.saved(saved, Creation.Defaults)

	local gui = Forge.make("ScreenGui", player:WaitForChild("PlayerGui"), {
		Name = "AsuraCustomise", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 58, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}) :: ScreenGui
	local touch = UserInputService.TouchEnabled -- touch laptops and keyboard tablets get the big targets too
	local hitH = if touch then 66 else 44 -- 66 x the smallest touch scale (0.68) still clears 44 pt
	-- Drag anywhere right of the column to turn the figure; it sits under every control.
	local pad = Forge.make("TextButton", gui, { Name = "TurnPad", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.4, 0), Size = UDim2.fromScale(0.6, 1) }) :: TextButton
	local shade = Forge.make("Frame", gui, { Name = "Shade", Size = UDim2.fromScale(0.62, 1), BackgroundColor3 = C.Lacquer, BorderSizePixel = 0 }) :: Frame
	Forge.make("UIGradient", shade, { Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(0.55, 0.45), NumberSequenceKeypoint.new(1, 1),
	}) })
	local column = Forge.make("Frame", gui, { Name = "Column", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.07, 0, 0.5, 0),
		Size = UDim2.fromOffset(380, 440), BackgroundTransparency = 1 }) :: Frame
	local scale = Forge.make("UIScale", column, {}) :: UIScale
	Forge.wheel(column, "Seal", UDim2.fromOffset(17, 21), 34, C.Bronze)
	Forge.text(column, "Respite", 15, Forge.BodyFont, C.Muted, { Position = UDim2.fromOffset(42, 13), Size = UDim2.fromOffset(300, 18), TextXAlignment = Enum.TextXAlignment.Left })
	Forge.text(column, Forge.tracked("Appearance"), 34, Forge.TitleFont, C.Ivory, { Position = UDim2.fromOffset(0, 40), Size = UDim2.fromOffset(380, 42), TextXAlignment = Enum.TextXAlignment.Left })
	Forge.hairline(column, "Rule", UDim2.fromOffset(0, 90), UDim2.fromOffset(300, 1), C.Bronze, "right")

	type RowView = { Slot: string, List: { string }, Value: TextLabel, Count: TextLabel, Rule: Frame, Label: TextLabel, Current: string }
	local rows: { RowView } = {}
	local focus = 1
	local look = table.clone(savedLook)
	local change: (number, number) -> ()
	for i, row in Creation.Rows do
		local y = 112 + (i - 1) * 70
		local list = Rules.order(row.Options, row.Slot, Catalog.Cosmetics, owned)
		local current = look[row.Slot]
		if not table.find(list, current) then table.insert(list, 1, current) end -- the saved look always shows
		local label = Forge.text(column, row.Label, 13, Forge.BodyFont, C.Muted, { Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(240, 16), TextXAlignment = Enum.TextXAlignment.Left })
		local count = Forge.text(column, "", 12, Forge.BodyFont, C.Muted, { Position = UDim2.fromOffset(240, y), Size = UDim2.fromOffset(66, 16), TextXAlignment = Enum.TextXAlignment.Right })
		local left = Forge.text(column, "‹", 26, Forge.TitleFont, C.Muted, { Position = UDim2.fromOffset(0, y + 18), Size = UDim2.fromOffset(22, 30) })
		local value = Forge.text(column, "", 23, Forge.TitleFont, C.Ivory, { Position = UDim2.fromOffset(28, y + 18), Size = UDim2.fromOffset(250, 30),
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
		local right = Forge.text(column, "›", 26, Forge.TitleFont, C.Muted, { Position = UDim2.fromOffset(284, y + 18), Size = UDim2.fromOffset(22, 30) })
		local rule = Forge.hairline(column, "Focus", UDim2.fromOffset(0, y + 54), UDim2.fromOffset(306, 1), C.Gilt, "right")
		if #list <= 1 then left.TextTransparency, right.TextTransparency = 0.7, 0.7 end
		rows[i] = { Slot = row.Slot, List = list, Value = value, Count = count, Rule = rule, Label = label, Current = current }
		for _, arrow in { left, right } do
			local delta = if arrow == left then -1 else 1
			local hit = Forge.make("TextButton", column, { Name = "Step", Text = "", BackgroundTransparency = 1, AutoButtonColor = false,
				AnchorPoint = Vector2.new(0.5, 0.5), Position = arrow.Position + UDim2.fromOffset(11, 15), Size = UDim2.fromOffset(hitH, hitH) }) :: TextButton
			hit.Activated:Connect(function() change(i, delta) end)
		end
	end
	local status = Forge.text(column, "", 13, Forge.BodyFont, C.Muted, { Position = UDim2.fromOffset(0, 112 + #rows * 70), Size = UDim2.fromOffset(320, 34),
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true })
	local APPLY, CANCEL = #rows + 1, #rows + 2

	-- Cancel and Apply sit on a lacquer fade from the corner, Apply nearest the corner.
	local corner = Forge.make("Frame", gui, { Name = "CornerShade", AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1),
		Size = UDim2.fromScale(0.55, 0.4), BackgroundColor3 = C.Lacquer, BorderSizePixel = 0 }) :: Frame
	Forge.make("UIGradient", corner, { Rotation = 45, Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(0.78, 0.55), NumberSequenceKeypoint.new(1, 0.2),
	}) })
	local dock = Forge.make("Frame", gui, { Name = "Dock", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -56, 1, -40),
		Size = UDim2.fromOffset(420, 92), BackgroundTransparency = 1 }) :: Frame
	local dockScale = Forge.make("UIScale", dock, {}) :: UIScale
	local buttonH = math.max(54, hitH)
	local function button(name: string, x: number, w: number): (TextButton, UIStroke)
		local b = Forge.make("TextButton", dock, { Name = name, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(w, buttonH),
			BackgroundColor3 = C.Lacquer, BackgroundTransparency = 0.15, AutoButtonColor = false, Text = name, Font = Forge.TitleFont, TextSize = 24, TextColor3 = C.Ivory }) :: TextButton
		local rim = Forge.rim(b, C.Bronze, 0.2)
		Forge.chisel(b, UDim2.new(0, 0, 0.5, 0), 14)
		Forge.chisel(b, UDim2.new(1, 0, 0.5, 0), 14)
		return b, rim
	end
	local applyButton, applyRim = button("Apply", 420, 210)
	local cancelButton, cancelRim = button("Cancel", 194, 170)
	local hint = Forge.text(dock, "", 13, Forge.BodyFont, C.Muted, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, 0), Size = UDim2.fromOffset(420, 16),
		TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.3 })

	local function fit()
		local f = math.clamp(gui.AbsoluteSize.Y / 900, if touch then 0.68 else 0.62, 1.4)
		scale.Scale, dockScale.Scale = f, f
	end
	fit()
	local resize = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	local function hints()
		local last = UserInputService:GetLastInputType()
		hint.Text = if string.find(last.Name, "Gamepad") then "A  select    B  cancel    right stick  turn"
			elseif last == Enum.UserInputType.Touch then "Drag the figure to turn it"
			else "Enter  select    Backspace  cancel    drag the figure to turn it"
	end
	hints()
	local inputType = UserInputService.LastInputTypeChanged:Connect(hints)

	local busy = false
	local function paintButton(b: TextButton, rim: UIStroke, on: boolean)
		rim.Color, b.TextColor3 = if on then C.Gilt else C.Bronze, if on then C.Gilt else C.Ivory
	end
	local function paint()
		local dirty = not Rules.same(look, savedLook)
		for i, view in rows do
			local on = i == focus
			local item = Catalog.Cosmetics[view.Current]
			view.Rule.Visible = on
			view.Value.Text = Creation.Names[view.Current] or (if type(item) == "table" then item.name else nil) or view.Current
			view.Value.TextColor3 = if on then C.Gilt else C.Ivory
			view.Label.TextColor3 = if on then C.Ivory else C.Muted
			view.Count.Text = string.format("%d of %d", table.find(view.List, view.Current) or 1, #view.List)
		end
		paintButton(applyButton, applyRim, focus == APPLY)
		paintButton(cancelButton, cancelRim, focus == CANCEL)
		applyButton.TextTransparency = if dirty or focus == APPLY then 0 else 0.35
		if not busy and status.TextColor3 ~= C.Cinnabar then
			status.Text = if dirty then "Not saved until you apply." else ""
			status.TextColor3 = C.Ember
		end
	end

	local stamp = 0
	local function preview()
		stamp += 1
		local mine = stamp
		task.delay(Customise.PreviewDelay, function()
			-- gui.Parent: this opening only, so a late timer never previews into a newer screen.
			if mine == stamp and gui.Parent ~= nil and not busy then remote:FireServer({ action = "Preview", look = table.clone(look) }) end
		end)
	end
	local function reset(to: any)
		look = Rules.saved(to, Creation.Defaults)
		for _, view in rows do view.Current = look[view.Slot] end
	end
	function change(i: number, delta: number)
		local view = rows[i]
		if not view or busy then return end
		focus = i
		local nextId = Creation.step(view.List, view.Current, delta)
		if nextId ~= view.Current then
			view.Current, look[view.Slot] = nextId, nextId
			status.TextColor3 = C.Ember
			preview()
		end
		paint()
	end

	local done = Instance.new("BindableEvent")
	local closing = false
	local function press(action: string)
		if busy or closing then return end
		if action == "Cancel" or Rules.same(look, savedLook) then
			closing = true
			-- Drop a waiting preview. Cancel is sent even when nothing changed: the server keeps a
			-- preview on the rig through respawns until Cancel or Apply puts the saved look back.
			stamp += 1
			remote:FireServer({ action = "Cancel" })
			done:Fire()
			return
		end
		busy, stamp = true, stamp + 1
		status.Text, status.TextColor3 = "Applying…", C.Muted
		remote:FireServer({ action = "Apply", look = table.clone(look) })
		local wait = task.delay(Customise.ApplyWait, function() result:Fire({ action = "LookResult", kind = "Apply", ok = false, err = "No answer from the server. Try again." }) end)
		local reply: any = nil
		repeat reply = result.Event:Wait() until type(reply) == "table" and reply.kind == "Apply"
		task.cancel(wait)
		busy = false
		if reply.ok then
			closing = true
			done:Fire()
		else
			-- Keep the player's choices; only the saved look the screen compares against moves.
			if type(reply.look) == "table" then savedLook = Rules.saved(reply.look, Creation.Defaults) end
			if not Rules.same(look, savedLook) then preview() end -- the server re-dressed the saved look
			status.Text, status.TextColor3 = tostring(reply.err or "Could not apply."), C.Cinnabar
			paint()
		end
	end
	-- A rejected preview leaves the figure in the saved look, so the rows follow it.
	local rejected = result.Event:Connect(function(reply: any)
		if type(reply) == "table" and reply.kind == "Preview" and reply.ok == false and not busy then
			reset(reply.look)
			status.Text, status.TextColor3 = tostring(reply.err or "That look is not available."), C.Cinnabar
			paint()
		end
	end)
	applyButton.Activated:Connect(function() focus = APPLY; paint(); task.spawn(press, "Apply") end)
	cancelButton.Activated:Connect(function() focus = CANCEL; paint(); task.spawn(press, "Cancel") end)
	applyButton.MouseEnter:Connect(function() focus = APPLY; paint() end)
	cancelButton.MouseEnter:Connect(function() focus = CANCEL; paint() end)
	paint()

	ContextActionService:BindActionAtPriority(MENU_ACTION, function(_: string, state: Enum.UserInputState, io: InputObject): Enum.ContextActionResult
		if state ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Sink end
		local step = if io.KeyCode == Enum.KeyCode.Backspace then "Back" else InputMap.menuStep(io.KeyCode)
		if step == nil then return Enum.ContextActionResult.Sink end
		local nextFocus, action = Rules.route(focus, step, #rows)
		focus = nextFocus
		if action == "Prev" or action == "Next" then
			change(focus, if action == "Prev" then -1 else 1)
		elseif action then
			paint(); task.spawn(press, action)
		else
			paint()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 10, Enum.KeyCode.Backspace, table.unpack(InputMap.menuKeys()))

	-- Turning: the right stick, or a drag on the pad.
	local yaw, stick = 0, 0
	ContextActionService:BindActionAtPriority(TURN_ACTION, function(_: string, state: Enum.UserInputState, io: InputObject): Enum.ContextActionResult
		stick = if state ~= Enum.UserInputState.End and math.abs(io.Position.X) > 0.2 then io.Position.X else 0
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 10, Enum.KeyCode.Thumbstick2)
	local dragging: InputObject? = nil
	local lastX = 0
	pad.InputBegan:Connect(function(io: InputObject)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			dragging, lastX = io, io.Position.X
		end
	end)
	local moved = UserInputService.InputChanged:Connect(function(io: InputObject)
		if dragging and (io.UserInputType == Enum.UserInputType.MouseMovement or io == dragging) then
			yaw -= (io.Position.X - lastX) * 0.012
			lastX = io.Position.X
		end
	end)
	local ended = UserInputService.InputEnded:Connect(function(io: InputObject)
		if dragging and (io == dragging or io.UserInputType == Enum.UserInputType.MouseButton1) then dragging = nil end
	end)
	local frame = RunService.RenderStepped:Connect(function(dt: number)
		yaw += stick * Customise.TurnRate * dt
		local body = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if body then camera.DialogueFrame = Customise.shot(body.CFrame, yaw) end
		if ui.DeathShown then task.spawn(press, "Cancel") end -- a fallen player's Humanoid never says Died
	end)
	-- Dying closes the screen as a Cancel, so the death screen and its controls are never covered.
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local died = if humanoid then humanoid.Died:Connect(function() task.spawn(press, "Cancel") end) else nil
	local respawn = player.CharacterAdded:Connect(function() task.spawn(press, "Cancel") end)

	column.Position = UDim2.new(0.07, -Effects.motion(14), 0.5, 0)
	TweenService:Create(column, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(0.07, 0, 0.5, 0) }):Play()

	done.Event:Wait()
	open = false
	ContextActionService:UnbindAction(MENU_ACTION); ContextActionService:UnbindAction(TURN_ACTION)
	for _, c in { listen, rejected, resize, inputType, moved, ended, frame, respawn } do c:Disconnect() end
	if died then died:Disconnect() end
	result:Destroy(); done:Destroy()
	camera.DialogueFrame = nil
	ui.CreationOpen = false
	input:SetMenu(false, "Customise")
	gui:Destroy()
end

return Customise

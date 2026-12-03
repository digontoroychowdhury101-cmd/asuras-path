--!strict
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").AsurasPath
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Effects = require(Shared.Shared.EffectsPreference)
local InputMap = require(Shared.Shared.InputMap)
local Rules = require(Shared.Shared.BellCallRules)

local ACTION = "AsuraBellWheel"
local SPELL_ACTION = "AsuraBellWheelSpellInput"
local SHOW_TIME = 4
local FADE_TIME = Effects.MinRamp
local PEAK_OPACITY = 0.85
local FADE = TweenInfo.new(FADE_TIME, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local LABEL_WIDTH, LABEL_HEIGHT = 100, 22

type Marker = {
	gui: BillboardGui,
	anchor: Part?,
	sound: Sound?,
	tween: Tween,
	timer: thread?,
	luminance: number,
}

local BellCalls = {}

local function menuOpen(playerGui: Instance): boolean
	local GuiService = game:GetService("GuiService")
	if GuiService.MenuIsOpen then
		return true
	end
	for _, name in { "AsuraTitle", "AsuraPrologue" } do
		local screen = playerGui:FindFirstChild(name)
		if screen and screen:IsA("ScreenGui") and screen.Enabled then
			return true
		end
	end
	local hud = playerGui:FindFirstChild("AsuraHUD")
	local respite = if hud and hud:IsA("ScreenGui") and hud.Enabled then hud:FindFirstChild("RespiteMenu") else nil
	return respite ~= nil and respite:IsA("GuiObject") and respite.Visible
end

local function mouseHit(character: Model?): Vector3?
	local camera = workspace.CurrentCamera
	if not camera then
		return nil
	end
	local mouse = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if character then { character } else {}
	local hit = workspace:Raycast(ray.Origin, ray.Direction * Rules.MaxRange, params)
	return if hit then hit.Position else nil
end

local function makeAnchor(position: Vector3): Part
	local anchor = Instance.new("Part")
	anchor.Name = "BellCallAnchor"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Position = position
	anchor.Anchored = true
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.CastShadow = false
	anchor.Parent = workspace
	return anchor
end

function BellCalls.Start(owner: LocalScript)
	local request = Shared.Net:WaitForChild("PartyRemote", 10)
	local event = Shared.Net:WaitForChild("BellCallRemote", 10)
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui", 10)
	if not request or not request:IsA("RemoteEvent") or not event or not event:IsA("RemoteEvent")
		or not playerGui or owner.Parent == nil then
		return
	end
	local audioModule = script.Parent:FindFirstChild("SpatialAudio")
	local audio = if audioModule and audioModule:IsA("ModuleScript") then require(audioModule) else nil
	if owner.Parent == nil then
		return
	end

	local wheel = Instance.new("ScreenGui")
	wheel.Name = "BellWheel"
	wheel.ResetOnSpawn = false
	wheel.Enabled = false
	wheel.DisplayOrder = 15
	wheel.Parent = playerGui

	local backdrop = Instance.new("TextButton")
	backdrop.Name = "InputShield"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundTransparency = 1
	backdrop.Text = ""
	backdrop.Active = true
	backdrop.Selectable = false
	backdrop.Modal = true
	backdrop.Parent = wheel

	local panel = Instance.new("Frame")
	panel.Name = "Options"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(272, 110)
	panel.BackgroundTransparency = 1
	panel.Parent = backdrop

	local alive = true
	local connections: { RBXScriptConnection } = {}
	local markers: { [Marker]: boolean } = {}
	local inputs: { EnumItem } = { InputMap.BellCallKey, Enum.KeyCode.Escape }
	local spellInputs: { EnumItem } = {}
	local choices: { [Enum.KeyCode]: Rules.Call } = {}
	local optionKeys = InputMap.bellOptionKeys()
	for index, call in Rules.Calls do
		local key = optionKeys[index]
		choices[key] = call
		table.insert(inputs, key)
	end
	for _, binding in InputMap.Bindings do
		if binding.Owner == "Combat" or binding.Owner == "Spell" then
			local destination = if binding.Owner == "Spell" then spellInputs else inputs
			for _, keys in { binding.Keys, binding.Pad } do
				for _, name in keys do
					local key = (Enum.KeyCode :: any)[name]
					if binding.Owner == "Spell" or not choices[key] then
						table.insert(destination, key)
					end
				end
			end
			for _, name in binding.Mouse do
				table.insert(destination, (Enum.UserInputType :: any)[name])
			end
		end
	end

	local function close()
		if wheel.Enabled then
			ContextActionService:UnbindAction(ACTION)
			ContextActionService:UnbindAction(SPELL_ACTION)
			wheel.Enabled = false
		end
	end

	local function choose(call: Rules.Call?)
		if not alive or not wheel.Enabled then
			return
		end
		close()
		if not call then
			return
		end
		local position = if call == "LookHere" then mouseHit(player.Character) else nil
		if call ~= "LookHere" or position then
			request:FireServer({ action = "call", call = call, position = position })
		end
	end

	local function wheelInput(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
		if state == Enum.UserInputState.Begin then
			local call = choices[input.KeyCode]
			if call or input.KeyCode == InputMap.BellCallKey or input.KeyCode == Enum.KeyCode.Escape then
				task.defer(choose, call)
			end
		end
		return Enum.ContextActionResult.Sink
	end

	local function open()
		wheel.Enabled = true
		local high = Enum.ContextActionPriority.High.Value
		ContextActionService:BindActionAtPriority(ACTION, wheelInput, false, high, table.unpack(inputs))
		-- SpellController binds its casts at High + 1.
		ContextActionService:BindActionAtPriority(SPELL_ACTION, wheelInput, false, high + 2, table.unpack(spellInputs))
	end

	local positions = { Vector2.new(0.5, 0.23), Vector2.new(0.24, 0.76), Vector2.new(0.76, 0.76) }
	for index, call in Rules.Calls do
		local position = positions[index]
		local button = Instance.new("TextButton")
		button.Name = call
		button.Text = Rules.Display[call]
		button.AnchorPoint = Vector2.new(0.5, 0.5)
		button.Position = UDim2.fromScale(position.X, position.Y)
		button.Size = UDim2.fromOffset(120, 44)
		button.BackgroundColor3 = Color3.fromRGB(35, 30, 26)
		button.BorderSizePixel = 0
		button.AutoButtonColor = false
		button.Font = Enum.Font.Garamond
		button.TextSize = 22
		button.TextColor3 = Color3.fromRGB(220, 207, 179)
		button.Parent = panel
		table.insert(connections, button.Activated:Connect(function()
			choose(call)
		end))
	end

	local function removeMarker(marker: Marker)
		markers[marker] = nil
		if marker.timer then
			task.cancel(marker.timer)
		end
		marker.tween:Cancel()
		marker.tween:Destroy()
		if audio then
			audio.stop(marker.sound)
		end
		marker.gui:Destroy()
		if marker.anchor then
			marker.anchor:Destroy()
		end
	end

	local function show(message: any)
		if not alive or type(message) ~= "table" or type(message.call) ~= "string" or type(message.from) ~= "number" then
			return
		end
		local text = Rules.Display[message.call]
		if not text then
			return
		end
		local anchor: Part? = nil
		local adornee: BasePart? = nil
		if message.call == "LookHere" and typeof(message.position) == "Vector3" then
			anchor = makeAnchor(message.position)
			adornee = anchor
		elseif message.call ~= "LookHere" then
			local caller = Players:GetPlayerByUserId(message.from)
			local character = if caller then caller.Character else nil
			local part = if character then character:FindFirstChild("HumanoidRootPart") else nil
			if part and part:IsA("BasePart") then
				adornee = part
			end
		end
		local sound: Sound? = nil
		if audio and audio.id("Bell") ~= "" then
			sound = audio.play("Bell", adornee or SoundService, 0.2, false, 1, SHOW_TIME)
		end
		if not adornee then
			return
		end

		local camera = workspace.CurrentCamera
		local viewport = if camera then camera.ViewportSize else Vector2.one
		local fullLuminance = Effects.Steepest * LABEL_WIDTH * LABEL_HEIGHT / math.max(1, viewport.X * viewport.Y)
		local available = Effects.flash(Effects.LuminanceCap)
		for marker in markers do
			available -= marker.luminance
		end
		local opacity = math.clamp(available / fullLuminance, 0, PEAK_OPACITY)
		local gui = Instance.new("BillboardGui")
		gui.Name = "BellCall"
		gui.Adornee = adornee
		gui.Size = UDim2.fromOffset(LABEL_WIDTH, LABEL_HEIGHT)
		gui.StudsOffsetWorldSpace = Vector3.new(0, if anchor then 0 else 4, 0)
		gui.AlwaysOnTop = true
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = text
		label.Font = Enum.Font.Garamond
		label.TextSize = 20
		label.TextColor3 = Color3.fromRGB(220, 207, 179)
		label.TextTransparency = 1
		label.Parent = gui
		gui.Parent = playerGui

		local tween = TweenService:Create(label, FADE, { TextTransparency = 1 - opacity })
		local marker: Marker = { gui = gui, anchor = anchor, sound = sound, tween = tween, timer = nil,
			luminance = fullLuminance * opacity }
		markers[marker] = true
		tween:Play()
		marker.timer = task.delay(SHOW_TIME - FADE_TIME, function()
			marker.tween:Destroy()
			marker.tween = TweenService:Create(label, FADE, { TextTransparency = 1 })
			marker.tween:Play()
			marker.timer = task.delay(FADE_TIME, function()
				marker.timer = nil
				removeMarker(marker)
			end)
		end)
	end

	table.insert(connections, UserInputService.InputBegan:Connect(function(input, processed)
		if alive and not processed and not wheel.Enabled and input.KeyCode == InputMap.BellCallKey
			and not UserInputService:GetFocusedTextBox() and not menuOpen(playerGui) then
			open()
		end
	end))
	table.insert(connections, event.OnClientEvent:Connect(show))
	table.insert(connections, owner.Destroying:Connect(function()
		alive = false
		close()
		for _, connection in connections do
			connection:Disconnect()
		end
		for marker in markers do
			removeMarker(marker)
		end
		wheel:Destroy()
	end))
end

return BellCalls

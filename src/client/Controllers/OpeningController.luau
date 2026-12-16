--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/OpeningController
-- Shows the new opening (OpeningRules) that OpeningService runs: it follows the player attribute OpeningRules.Beat through
-- Cutscene, Duel, Fall, Thread and Wake with letterbox bars, one short line per beat, a black fall, the silver-white
-- thread rising from the body, and a white fade into the wake. Authored shots (OpeningRules.shot) frame the cutscene, fall
-- and thread through the camera's DialogueFrame; the duel keeps the play camera with only the fight's HUD (ui.OpeningDuel).
-- A Skip button (or Backspace / gamepad B) ends it on the server. Presentation only; the server decides every beat.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath"):WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("OpeningRules") :: ModuleScript)
local HudKit = require(script.Parent:WaitForChild("HudKit") :: ModuleScript)

local P = HudKit.Palette
local player = Players.LocalPlayer
local Controller = {}

function Controller.on(): boolean
	return Rules.enabled(Workspace:GetAttribute(Rules.Attribute))
end

local function remote(): RemoteEvent?
	local net = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath"):FindFirstChild("Net")
	return if net then net:WaitForChild("OpeningIntent", 10) :: RemoteEvent? else nil
end

-- Asks the server to run it: "Begin" only runs for a newcomer who has not seen it, "Replay" for anyone.
function Controller.request(action: "Begin" | "Replay")
	local r = remote()
	if r then r:FireServer({ action = action }) end
end

function Controller.Start(ui: any, camera: any?)
	local gui = HudKit.make("ScreenGui", player:WaitForChild("PlayerGui"), { Name = "AsuraOpening", IgnoreGuiInset = true, DisplayOrder = 61, ResetOnSpawn = false, Enabled = false }) :: ScreenGui
	local veil = HudKit.make("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0 }) :: Frame
	local bars: { Frame } = {}
	for edge = 0, 1 do
		table.insert(bars, HudKit.make("Frame", gui, { AnchorPoint = Vector2.new(0, edge), Position = UDim2.fromScale(0, edge), Size = UDim2.new(1, 0, 0.11, 0), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0 }) :: Frame)
	end
	local line = HudKit.label(gui, "", 32, HudKit.TitleFont, P.Ivory, {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.86), Size = UDim2.new(0.8, 0, 0, 60),
		TextScaled = true, TextWrapped = true, TextTransparency = 1, TextStrokeTransparency = 1,
	})
	HudKit.make("UITextSizeConstraint", line, { MinTextSize = 16, MaxTextSize = 32 })
	local skip = HudKit.make("TextButton", gui, {
		-- Top right: bottom right sits on the hotbar's Arsenal slot during the duel. BodyFont has no ⌫ glyph.
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 20), Size = UDim2.fromOffset(160, 34),
		BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, BorderSizePixel = 0, AutoButtonColor = true,
		Text = Rules.Lines.Skip .. "  Backspace", TextColor3 = P.Muted, Font = HudKit.BodyFont, TextSize = 16,
	}) :: TextButton
	local function sendSkip()
		local r = remote()
		if r and gui.Enabled then r:FireServer({ action = "Skip" }) end
	end
	skip.Activated:Connect(sendSkip)
	UserInputService.InputBegan:Connect(function(event: InputObject, processed: boolean)
		if not processed and (event.KeyCode == Enum.KeyCode.Backspace or event.KeyCode == Enum.KeyCode.ButtonB) then sendSkip() end
	end)

	local thread: Beam? = nil
	local function say(text: string, hold: number?)
		line.Text = text
		TweenService:Create(line, TweenInfo.new(0.6, Enum.EasingStyle.Sine), { TextTransparency = 0, TextStrokeTransparency = 0.6 }):Play()
		if hold then
			task.delay(hold, function()
				if line.Text == text then TweenService:Create(line, TweenInfo.new(0.8, Enum.EasingStyle.Sine), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play() end
			end)
		end
	end
	local function letterbox(shown: boolean, seconds: number)
		for _, bar in bars do TweenService:Create(bar, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { BackgroundTransparency = if shown then 0 else 1 }):Play() end
	end
	local function fadeTo(color: Color3, transparency: number, seconds: number)
		TweenService:Create(veil, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { BackgroundColor3 = color, BackgroundTransparency = transparency }):Play()
	end
	local function body(): BasePart?
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		return if root and root:IsA("BasePart") then root else nil
	end
	local function face()
		local root = body()
		if camera and root then camera:Face(root.CFrame.LookVector) end
	end
	local filming: RBXScriptConnection? = nil
	local function cut() -- back to the play camera
		if filming then filming:Disconnect(); filming = nil end
		if camera then camera.DialogueFrame = nil end
	end
	local function film(name: string, seconds: number)
		cut()
		local root = body()
		if not camera or not root then return end
		local look = root.CFrame.LookVector
		local p, d, start = root.Position, Vector3.new(look.X, 0, look.Z).Unit, os.clock()
		local function frame(): CFrame
			local eye, focus = Rules.shot(name, p, d, math.clamp((os.clock() - start) / seconds, 0, 1))
			return CFrame.lookAt(eye, focus)
		end
		Workspace.CurrentCamera.CFrame = frame() -- a cut, not a pan from the play camera
		camera.DialogueFrame = frame()
		filming = RunService.RenderStepped:Connect(function() camera.DialogueFrame = frame() end)
	end
	local lamp: Part? = nil
	local function unthread()
		if thread and thread.Parent then thread.Parent:Destroy() end
		if lamp then lamp:Destroy(); lamp = nil end
		thread = nil
	end
	-- The fall's motivated light: a warm lantern glow from beside the two fighters, so both read through the dark.
	local function lantern()
		local root = body()
		if not root or lamp then return end
		local look = root.CFrame.LookVector
		local part = Instance.new("Part")
		part.Name = "OpeningLantern"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Transparency, part.Size = true, false, false, false, 1, Vector3.one
		part.Position = root.Position + Vector3.new(look.Z, 0, -look.X) * 7 + look * 3 + Vector3.new(0, 4, 0)
		local light = Instance.new("PointLight")
		light.Color, light.Brightness, light.Range, light.Shadows = Color3.new(1, 0.73, 0.47), 2.5, 22, true -- warm lantern
		light.Parent = part
		part.Parent = Workspace
		lamp = part
	end
	-- The duel uses the game's own lock-on on the Warden (Rules.Foe), released when he falls.
	local locked: number? = nil -- remembered: a skip clears the attribute before the wake arrives
	local function lockFoe(on: boolean)
		if not camera then return end
		local foe = player:GetAttribute(Rules.Foe)
		if on and type(foe) == "number" then
			locked = foe
			camera:SetLock(foe)
		elseif not on and locked then
			if camera.Locked == locked then camera:SetLock(nil) end
			locked = nil
		end
	end
	-- The string of fate (FateThread's colour, width and light) from the body to high above: it hangs slack and swaying
	-- with a soft glow, then draws taut as it takes the weight.
	local function rise()
		local root = body()
		if not root then return end
		local Fate = require(Shared:WaitForChild("FateThread") :: ModuleScript) :: any
		local top = Instance.new("Part")
		top.Name = "OpeningThreadTop"
		top.Anchored, top.CanCollide, top.CanQuery, top.CanTouch, top.Transparency, top.Size = true, false, false, false, 1, Vector3.one
		top.CFrame = root.CFrame + Vector3.new(0, 90, 0)
		top.Parent = Workspace
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent, a1.Parent = root, top
		local core, glow, haze = Instance.new("Beam"), Instance.new("Beam"), Instance.new("Beam")
		for _, beam in { core, glow, haze } do
			beam.Attachment0, beam.Attachment1, beam.Color, beam.FaceCamera, beam.Segments = a0, a1, ColorSequence.new(Fate.Color), true, 24
			beam.Parent = top
		end
		core.Width0, core.Width1 = Fate.Width * 1.6, Fate.Width
		core.LightEmission, core.LightInfluence, core.Brightness = Fate.Light.Emission, Fate.Light.Influence, Fate.Light.Brightness * 1.5
		-- The glow: two wider, fainter layers make a soft falloff (a flat Beam has no texture to fade its edge).
		glow.Width0, glow.Width1, glow.LightEmission, glow.LightInfluence = 0.3, 0.16, 1, 0
		haze.Width0, haze.Width1, haze.LightEmission, haze.LightInfluence = 0.75, 0.35, 1, 0
		local start = os.clock()
		local sway = RunService.Heartbeat:Connect(function()
			local t = os.clock() - start
			local slack = 0.3 + 6 * (1 - math.clamp(t / 1.6, 0, 1)) ^ 2 -- taut by 1.6 s, a breath of sway left
			local bow = slack * math.sin(t * 1.7)
			local shown = math.clamp(t / 0.7, 0, 1)
			for _, beam in { core, glow, haze } do beam.CurveSize0, beam.CurveSize1 = bow, -bow end
			core.Transparency = NumberSequence.new(1 - 0.95 * shown, 1 - 0.5 * shown)
			glow.Transparency = NumberSequence.new(1 - 0.16 * shown, 1 - 0.08 * shown)
			haze.Transparency = NumberSequence.new(1 - 0.06 * shown, 1 - 0.03 * shown)
		end)
		top.Destroying:Connect(function() sway:Disconnect(); a0:Destroy() end)
		thread = core
	end

	local cinematic = false -- ui.PrologueActive is ours to clear only while we set it
	local function show(beat: any)
		if beat ~= nil then gui.Enabled = true end
		local wanted = beat ~= nil and beat ~= "Duel" -- the HUD hides as in the prologue, but shows for the fight
		if wanted ~= cinematic and (wanted or ui.PrologueActive == true) then ui.PrologueActive = wanted end
		cinematic = wanted
		ui.OpeningDuel = beat == "Duel" -- the fight's HUD only: no compass, guidance or world objective until the wake
		skip.Visible = beat ~= nil and beat ~= "Wake" -- nothing left to skip once the wake begins, nor in the fade out
		if beat == "Cutscene" then
			film("Warden", Rules.Cutscene * 0.5)
			letterbox(true, 0.8)
			say(Rules.Lines.Cutscene[1], Rules.Cutscene * 0.45)
			task.delay(Rules.Cutscene * 0.5, function()
				if player:GetAttribute(Rules.Beat) == "Cutscene" then film("Pair", Rules.Cutscene * 0.5); say(Rules.Lines.Cutscene[2], Rules.Cutscene * 0.4) end
			end)
		elseif beat == "Duel" then
			cut()
			face()
			lockFoe(true)
			letterbox(false, 0.8)
			say(Rules.Lines.Duel, 3)
		elseif beat == "Fall" then
			lockFoe(false)
			film("Fall", Rules.Fall)
			lantern()
			letterbox(true, 0.6)
			fadeTo(Color3.new(0, 0, 0), 0.45, Rules.Fall * 0.6) -- dusk, not black: the lantern keeps both bodies legible
			say(Rules.Lines.Fall)
		elseif beat == "Thread" then
			film("Thread", Rules.Thread)
			rise()
			fadeTo(Color3.new(0, 0, 0), 0.55, 0.8)
			say(Rules.Lines.Thread)
			task.delay(Rules.Thread - 1.2, function()
				if player:GetAttribute(Rules.Beat) == "Thread" then fadeTo(Color3.new(1, 1, 1), 0, 1.1) end
			end)
		elseif beat == "Wake" then
			lockFoe(false)
			cut()
			unthread()
			veil.BackgroundTransparency = 0 -- a skip arrives here from any beat: start covered, then clear
			face()
			fadeTo(veil.BackgroundColor3, 1, 2.5)
			letterbox(false, 2.5)
			say(Rules.Lines.Wake, Rules.Wake - 1)
		else
			lockFoe(false)
			cut()
			unthread()
			letterbox(false, 0.5)
			fadeTo(Color3.new(0, 0, 0), 1, 0.5)
			task.delay(0.6, function() if player:GetAttribute(Rules.Beat) == nil then gui.Enabled = false end end)
		end
	end
	player:GetAttributeChangedSignal(Rules.Beat):Connect(function() show(player:GetAttribute(Rules.Beat)) end)
	if player:GetAttribute(Rules.Beat) ~= nil then show(player:GetAttribute(Rules.Beat)) end
end

return Controller

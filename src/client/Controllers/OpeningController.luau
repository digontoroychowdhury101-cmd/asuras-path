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
local Audio = require(script.Parent:WaitForChild("SpatialAudio") :: ModuleScript) :: any
local SoundService = game:GetService("SoundService")
local Catalog = require(Shared:WaitForChild("AnimationCatalog") :: ModuleScript) :: any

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
		-- above the health bar in the duel; a firm stroke keeps it readable over gravel and the white fade
		line.Position = UDim2.fromScale(0.5, if player:GetAttribute(Rules.Beat) == "Duel" then 0.7 else 0.86)
		TweenService:Create(line, TweenInfo.new(0.6, Enum.EasingStyle.Sine), { TextTransparency = 0, TextStrokeTransparency = 0.15 }):Play()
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
	local lamps: { Part } = {}
	local function dark()
		for _, lamp in lamps do lamp:Destroy() end
		table.clear(lamps)
	end
	-- A motivated warm lantern glow, so a figure reads through shade or the fall's dark.
	local function lantern(at: Vector3, brightness: number, range: number)
		local part = Instance.new("Part")
		part.Name = "OpeningLantern"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Transparency, part.Size = true, false, false, false, 1, Vector3.one
		part.Position = at
		local light = Instance.new("PointLight")
		light.Color, light.Brightness, light.Range, light.Shadows = Color3.new(1, 0.73, 0.47), brightness, range, true -- warm lantern
		light.Parent = part
		part.Parent = Workspace
		table.insert(lamps, part)
	end
	local function foe(): any
		local id = player:GetAttribute(Rules.Foe)
		return if camera and camera.State and type(id) == "number" then camera.State:Get(id) else nil
	end
	local function sword(shown: boolean)
		local arms = player.Character and player.Character:FindFirstChild("ArsenalWeapon")
		if not arms then return end
		for _, part in arms:GetDescendants() do
			if part:IsA("BasePart") then part.LocalTransparencyModifier = if shown then 0 else 1 end
		end
	end
	-- The fall: each body plays a live Death clip (Rules.FallClips) and holds its last frame, limp through the lift.
	local held: { AnimationTrack } = {}
	local holding: RBXScriptConnection? = nil
	local function slump(model: Model?, who: string)
		local own = model and model:GetAttribute("AsuraClipSet") -- a body with joints of its own falls by its own clip
		local set = (type(own) == "string" and Catalog.Characters[own]) or Catalog.Characters[Rules.FallClips[who]]
		local id = set and set.Death and set.Death.Custom
		if who == "Player" and Rules.PlayerClips.Fall ~= "" then id = Rules.PlayerClips.Fall end
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
		if type(id) ~= "string" or not animator then return end
		local clip = Instance.new("Animation")
		clip.AnimationId = id
		local track = animator:LoadAnimation(clip)
		track.Priority, track.Looped = Enum.AnimationPriority.Action4, false
		track:Play(0.2)
		table.insert(held, track)
		holding = holding or RunService.Heartbeat:Connect(function()
			for _, t in held do
				-- pinned just short of the end, so the track never finishes and fades (speed stays FighterAnimations' to own)
				if t.Length > 0 and t.TimePosition >= t.Length - 0.12 then t.TimePosition = t.Length - 0.04 end
			end
		end)
	end
	local function unthread()
		if thread and thread.Parent then thread.Parent:Destroy() end
		thread = nil
		dark()
		if holding then holding:Disconnect(); holding = nil end
		local animator = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		animator = animator and animator:FindFirstChildOfClass("Animator")
		if Rules.PlayerClips.GetUp ~= "" and animator and #held > 0 then
			-- the get-up starts on the fall's held last frame, so it takes over with no blend; the sword comes back at its end
			local clip = Instance.new("Animation")
			clip.AnimationId = Rules.PlayerClips.GetUp
			local up = animator:LoadAnimation(clip)
			up.Priority, up.Looped = Enum.AnimationPriority.Action4, false
			up:Play(0)
			up.Stopped:Once(function() sword(true) end)
		else
			sword(true)
		end
		for _, t in held do t:Stop(0) end
		table.clear(held)
	end
	-- The duel uses the game's own lock-on on the Warden (Rules.Foe), released when he falls.
	-- The lock-on's own shoulder is widened while locked, so the Warden shows past the player; the side the player picked stays.
	local locked: number? = nil -- remembered: a skip clears the attribute before the wake arrives
	local function lockFoe(on: boolean)
		if not camera then return end
		local id = player:GetAttribute(Rules.Foe)
		if on and type(id) == "number" then
			locked = id
			camera:SetLock(id)
			camera.Shoulder = Rules.DuelShoulder * math.sign(camera.Shoulder)
		elseif not on and locked then
			if camera.Locked == locked then camera:SetLock(nil) end
			camera.Shoulder = math.sign(camera.Shoulder)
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
		local chest = player.Character and (player.Character:FindFirstChild("UpperTorso") or player.Character:FindFirstChild("Torso"))
		a0.Parent, a1.Parent = if chest and chest:IsA("BasePart") then chest else root, top
		local core, glow = Instance.new("Beam"), Instance.new("Beam")
		for _, beam in { core, glow } do
			beam.Attachment0, beam.Attachment1, beam.Color, beam.FaceCamera, beam.Segments = a0, a1, ColorSequence.new(Fate.Color), true, 24
			beam.Parent = top
		end
		-- the road thread's own width and light, with one faint wider layer for a soft glow
		core.Width0, core.Width1 = Fate.Width, Fate.Width
		core.LightEmission, core.LightInfluence, core.Brightness = Fate.Light.Emission, Fate.Light.Influence, Fate.Light.Brightness
		glow.Width0, glow.Width1, glow.LightEmission, glow.LightInfluence = Fate.Width * 2.5, Fate.Width * 2, 1, 0
		local start = os.clock()
		local sway = RunService.Heartbeat:Connect(function()
			local t = os.clock() - start
			local slack = 0.3 + 6 * (1 - math.clamp(t / 1.6, 0, 1)) ^ 2 -- taut by 1.6 s, a breath of sway left
			local bow = slack * math.sin(t * 1.7)
			local shown = math.clamp(t / 0.7, 0, 1)
			for _, beam in { core, glow } do beam.CurveSize0, beam.CurveSize1 = bow, -bow end
			core.Transparency = NumberSequence.new(1 - 0.8 * shown, 1 - 0.5 * shown)
			glow.Transparency = NumberSequence.new(1 - 0.12 * shown, 1 - 0.06 * shown)
		end)
		top.Destroying:Connect(function() sway:Disconnect(); a0:Destroy() end)
		thread = core
	end

	local cinematic = false -- ui.PrologueActive is ours to clear only while we set it
	local cue: Sound? = nil
	local function show(beat: any)
		if beat ~= nil then gui.Enabled = true end
		local wanted = beat ~= nil and beat ~= "Duel" -- the HUD hides as in the prologue, but shows for the fight
		if wanted ~= cinematic and (wanted or ui.PrologueActive == true) then ui.PrologueActive = wanted end
		cinematic = wanted
		ui.OpeningDuel = beat == "Duel" -- the fight's HUD only: no compass, guidance or world objective until the wake
		skip.Visible = beat ~= nil and beat ~= "Wake" -- nothing left to skip once the wake begins, nor in the fade out
		Audio.stop(cue) -- a skip lands on Wake from any beat: the earlier beat's cue must not ring under it
		cue = if beat ~= nil and beat ~= "Duel" then Audio.play("Opening_" .. beat, SoundService, 0.7, false, 1, "ClipLength") else nil
		if beat == "Cutscene" then
			local warden, root = foe(), body()
			if warden and warden.Root and root then -- his key light, from the player's side, so the robes read out of the shade
				lantern(warden.Root.Position + (root.Position - warden.Root.Position).Unit * 4 + Vector3.new(0, 3.5, 0), 2.2, 16)
			end
			film("Warden", Rules.Cutscene * 0.5)
			letterbox(true, 0.8)
			say(Rules.Lines.Cutscene[1], Rules.Cutscene * 0.45)
			task.delay(Rules.Cutscene * 0.5, function()
				if player:GetAttribute(Rules.Beat) == "Cutscene" then film("Pair", Rules.Cutscene * 0.5); say(Rules.Lines.Cutscene[2], Rules.Cutscene * 0.4) end
			end)
		elseif beat == "Duel" then
			dark()
			cut()
			face()
			lockFoe(true)
			letterbox(false, 0.8)
			say(Rules.Lines.Duel, 3)
		elseif beat == "Fall" then
			lockFoe(false)
			film("Fall", Rules.Fall)
			local root, warden = body(), foe()
			if root then
				local look = root.CFrame.LookVector
				lantern(root.Position + Vector3.new(look.Z, 0, -look.X) * 7 + look * 3 + Vector3.new(0, 4, 0), 2.5, 22)
			end
			slump(player.Character, "Player")
			slump(warden and warden.Model, "Warden")
			letterbox(true, 0.6)
			fadeTo(Color3.new(0, 0, 0), 0.45, Rules.Fall * 0.6) -- dusk, not black: the lantern keeps both bodies legible
			say(Rules.Lines.Fall)
		elseif beat == "Thread" then
			film("Thread", Rules.Thread)
			sword(false) -- out of the hand: the body hangs limp from the thread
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

--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/OpeningController
-- Shows the new opening (OpeningRules) that OpeningService runs: it follows the player attribute AsuraOpening through
-- Cutscene, Duel, Fall, Thread and Wake with letterbox bars, one short line per beat, a black fall, the silver-white
-- thread rising from the body, and a white fade into the wake. A Skip button (or Backspace / gamepad B) ends it on the server.
-- Presentation only; the server holds the fighters and decides every beat.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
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
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -20), Size = UDim2.fromOffset(110, 34),
		BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, BorderSizePixel = 0, AutoButtonColor = true,
		Text = Rules.Lines.Skip .. "  ⌫", TextColor3 = P.Muted, Font = HudKit.BodyFont, TextSize = 16,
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
	local function face()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if camera and root and root:IsA("BasePart") then camera:Face(root.CFrame.LookVector) end
	end
	local function unthread()
		if thread and thread.Parent then thread.Parent:Destroy() end
		thread = nil
	end
	-- The thread: a Beam from the body to a point high above, in FateThread's one colour.
	-- shortcut: FateThread (canon-world) may not be in the place yet, so its silver-white is the fallback; drop it once landed.
	local function threadColor(): Color3
		local fate = Shared:FindFirstChild("FateThread")
		return if fate then (require(fate :: ModuleScript) :: any).Color else Color3.fromRGB(226, 231, 240)
	end
	local function rise()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then return end
		local top = Instance.new("Part")
		top.Name = "OpeningThreadTop"
		top.Anchored, top.CanCollide, top.CanQuery, top.CanTouch, top.Transparency, top.Size = true, false, false, false, 1, Vector3.one
		top.CFrame = root.CFrame + Vector3.new(0, 90, 0)
		top.Parent = Workspace
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent, a1.Parent = root, top
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a0, a1
		beam.Color = ColorSequence.new(threadColor())
		beam.Width0, beam.Width1, beam.FaceCamera, beam.Segments = 0.14, 0.05, true, 1
		beam.LightEmission, beam.LightInfluence, beam.Brightness = 1, 0, 2
		beam.Transparency = NumberSequence.new(0.05, 0.6)
		beam.Parent = top
		top.Destroying:Connect(function() a0:Destroy() end)
		thread = beam
	end

	local cinematic = false -- ui.PrologueActive is ours to clear only while we set it
	local function show(beat: any)
		if beat ~= nil then gui.Enabled = true end
		local wanted = beat ~= nil and beat ~= "Duel" -- the HUD hides as in the prologue, but shows for the fight
		if wanted ~= cinematic and (wanted or ui.PrologueActive == true) then ui.PrologueActive = wanted end
		cinematic = wanted
		if beat == "Cutscene" then
			face()
			letterbox(true, 0.8)
			say(Rules.Lines.Cutscene[1], Rules.Cutscene * 0.45)
			task.delay(Rules.Cutscene * 0.5, function()
				if player:GetAttribute("AsuraOpening") == "Cutscene" then say(Rules.Lines.Cutscene[2], Rules.Cutscene * 0.4) end
			end)
		elseif beat == "Duel" then
			letterbox(false, 0.8)
			say(Rules.Lines.Duel, 3)
		elseif beat == "Fall" then
			letterbox(true, 0.6)
			fadeTo(Color3.new(0, 0, 0), 0.15, Rules.Fall * 0.6)
			say(Rules.Lines.Fall)
		elseif beat == "Thread" then
			rise()
			fadeTo(Color3.new(0, 0, 0), 0.55, 0.8)
			say(Rules.Lines.Thread)
			task.delay(Rules.Thread - 1.2, function()
				if player:GetAttribute("AsuraOpening") == "Thread" then fadeTo(Color3.new(1, 1, 1), 0, 1.1) end
			end)
		elseif beat == "Wake" then
			unthread()
			veil.BackgroundTransparency = 0 -- a skip arrives here from any beat: start covered, then clear
			face()
			fadeTo(veil.BackgroundColor3, 1, 2.5)
			letterbox(false, 2.5)
			say(Rules.Lines.Wake, Rules.Wake - 1)
		else
			unthread()
			letterbox(false, 0.5)
			fadeTo(Color3.new(0, 0, 0), 1, 0.5)
			task.delay(0.6, function() if player:GetAttribute("AsuraOpening") == nil then gui.Enabled = false end end)
		end
	end
	player:GetAttributeChangedSignal("AsuraOpening"):Connect(function() show(player:GetAttribute("AsuraOpening")) end)
	if player:GetAttribute("AsuraOpening") ~= nil then show(player:GetAttribute("AsuraOpening")) end
end

return Controller

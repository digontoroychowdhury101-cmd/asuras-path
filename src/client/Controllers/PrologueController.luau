--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/PrologueController
-- Opening presentation (batch 10, #43). An opaque veil covers the screen from the first frame until
-- the avatar has loaded its appearance and settled at the spawn (the server holds respawns for
-- 1.5 s), so no grey silhouette or half-built HUD shows through. New players (nothing kindled
-- beyond the Primal Bonfire) then see four letterboxed cards that Lin reads aloud (OpeningVoice holds
-- the text, the clips and their timing); any key, button or tap skips. The camera is set behind the
-- standing avatar before the veil lifts, and the handoff names the first step (rest at the bonfire,
-- then train at the Gateway Glade). Replayable from the Respite menu.
-- Presentation only; input is parked in menu mode while the veil is up.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local HudKit = require(script.Parent:WaitForChild("HudKit") :: ModuleScript)
local Voice = require(script.Parent:WaitForChild("OpeningVoice") :: ModuleScript)

local P = HudKit.Palette
local FADE = 1.1
local LOAD_TIMEOUT = 8 -- seconds before the veil lifts even if the appearance never reports loaded
local SETTLE = 1.6 -- spawn hold plus a beat, so the avatar is standing still when revealed

local Controller = {}
Controller.Handoff = { "WALK THE ASURA'S PATH", "Kneel at the bonfire to rest · then train at the Gateway Glade" }
Controller.HandoffSeconds = 4

function Controller.isNewcomer(altars: any): boolean
	return type(altars) ~= "string" or altars == "" or altars == "Altar_SanctuaryBonfire"
end

-- Blocks until the character exists, its appearance has loaded and it has settled (or timeout).
local function ready(player: Player)
	local deadline = os.clock() + LOAD_TIMEOUT
	while os.clock() < deadline do
		local character = player.Character
		if character and player:HasAppearanceLoaded() and character:FindFirstChild("HumanoidRootPart") then break end
		task.wait(0.1)
	end
	while os.clock() < deadline and player:GetAttribute("AsuraAltars") == nil do task.wait(0.1) end
	task.wait(SETTLE)
end

-- Plays the opening. `force` replays it for anyone (Respite menu); otherwise only newcomers see the
-- lines and everyone else just gets the clean load veil. `ui` gets a PrologueActive flag.
function Controller.Play(ui: any, input: any, camera: any?, force: boolean?)
	local player = Players.LocalPlayer
	if ui.PrologueActive then return end
	ui.PrologueActive = true
	input:SetMenu(true, "Prologue")
	local gui = HudKit.make("ScreenGui", player:WaitForChild("PlayerGui"), { Name = "AsuraPrologue", IgnoreGuiInset = true, DisplayOrder = 60, ResetOnSpawn = false }) :: ScreenGui
	local veil = HudKit.make("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0, BorderSizePixel = 0 }) :: Frame
	local bars: { Frame } = {}
	for edge = 0, 1 do
		table.insert(bars, HudKit.make("Frame", veil, { AnchorPoint = Vector2.new(0, edge), Position = UDim2.fromScale(0, edge), Size = UDim2.new(1, 0, 0.12, 0), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0 }))
	end
	local copy = HudKit.make("Frame", veil, {
		Name = "Story", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48),
		Size = UDim2.new(0.84, 0, 0, 132), BackgroundTransparency = 1,
	}) :: Frame
	HudKit.make("UISizeConstraint", copy, { MaxSize = Vector2.new(780, 132) })
	local line = HudKit.label(copy, "", 38, HudKit.TitleFont, P.Ivory, {
		Size = UDim2.new(1, 0, 0, 76), TextScaled = true, TextWrapped = true, TextTransparency = 1, TextStrokeTransparency = 1,
	})
	HudKit.make("UITextSizeConstraint", line, { MinTextSize = 18, MaxTextSize = 38 })
	local rule = HudKit.make("Frame", copy, {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 82), Size = UDim2.new(0.46, 0, 0, 1),
		BackgroundColor3 = P.Gold, BackgroundTransparency = 1, BorderSizePixel = 0,
	}) :: Frame
	HudKit.make("UIGradient", rule, {
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }),
	})
	local sub = HudKit.label(copy, "", 18, HudKit.BodyFont, P.Muted, {
		Position = UDim2.fromOffset(0, 92), Size = UDim2.new(1, 0, 0, 40),
		TextScaled = true, TextWrapped = true, TextTransparency = 1, TextStrokeTransparency = 1,
	})
	HudKit.make("UITextSizeConstraint", sub, { MinTextSize = 14, MaxTextSize = 18 })
	local hint = HudKit.label(veil, "", 14, HudKit.BodyFont, P.Muted, {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.9), Size = UDim2.new(0.88, 0, 0, 28), TextWrapped = true,
	})

	if not force then ready(player) end
	local story = force == true or Controller.isNewcomer(player:GetAttribute("AsuraAltars"))
	local skipped = false
	local skip = UserInputService.InputBegan:Connect(function(event: InputObject)
		local t = event.UserInputType
		if t == Enum.UserInputType.Keyboard or t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1 or string.sub(t.Name, 1, 7) == "Gamepad" then
			skipped = true
		end
	end)
	-- `only` fades just the card's first line and its rule, or just its second line.
	local function fade(target: number, duration: number, only: ("Line" | "Sub")?)
		local info = TweenInfo.new(duration, Enum.EasingStyle.Sine)
		if only ~= "Sub" then
			TweenService:Create(line, info, { TextTransparency = target, TextStrokeTransparency = if target < 1 then 0.6 else 1 }):Play()
			TweenService:Create(rule, info, { BackgroundTransparency = if target < 1 then 0.38 else 1 }):Play()
		end
		if only ~= "Line" then TweenService:Create(sub, info, { TextTransparency = target, TextStrokeTransparency = if target < 1 then 0.7 else 1 }):Play() end
	end
	local function hold(seconds: number, done: (() -> boolean)?)
		local finish = os.clock() + seconds
		while os.clock() < finish and not skipped and not (done and done()) do task.wait(0.05) end
	end
	if story then
		hint.Text = if UserInputService.GamepadEnabled then "Press any button to skip" else "Press any key or tap to skip"
		hold(Voice.PreloadWait, Voice.preload()) -- Lin's clips load behind the veil; the cards never wait longer than this
		-- Every beat is timed from the first card's start, so a slow frame never pushes the next card late.
		local start = os.clock()
		local endChant = if skipped then nil else Voice.chant()
		for _, card in Voice.Cards do
			if skipped then break end
			line.Text, sub.Text = card.Line, card.Sub
			fade(0, FADE, "Line")
			hold(start + Voice.Lead - os.clock())
			local clip = if skipped then nil else Voice.speak(card)
			hold(start + Voice.subAt(card) - os.clock())
			if not skipped then fade(0, FADE * 0.5, "Sub") end -- the second line appears as Lin reaches it
			hold(start + Voice.ends(card) - os.clock())
			Voice.hush(clip)
			fade(1, FADE * 0.7)
			start += Voice.ends(card) + FADE * 0.7
			hold(start - os.clock())
		end
		if endChant then endChant() end
	end
	skip:Disconnect()
	hint.Text = ""
	-- A deliberate first view: behind the avatar, facing where the spawn faces.
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if camera and root and root:IsA("BasePart") then camera:Face(root.CFrame.LookVector) end
	local lift = if story then 1.4 else 0.6
	local out = TweenService:Create(veil, TweenInfo.new(lift, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 })
	fade(1, 0.4)
	for _, bar in bars do
		TweenService:Create(bar, TweenInfo.new(lift, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 }):Play()
	end
	out:Play()
	out.Completed:Wait()
	gui:Destroy()
	input:SetMenu(false, "Prologue")
	ui.PrologueActive = false
	if story and not ui.OpeningNext then
		ui.HandoffUntil = os.clock() + Controller.HandoffSeconds -- the controls card waits for it (F08)
		ui:ShowBanner(Controller.Handoff[1], Controller.Handoff[2], Controller.HandoffSeconds)
	end
end

return Controller

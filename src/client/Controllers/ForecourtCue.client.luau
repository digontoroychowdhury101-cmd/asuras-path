--!strict
-- LocalScript: StarterPlayer/StarterPlayerScripts/ForecourtCue
-- The Chapter Gravedigger's call to kneel at the Ossuary Forecourt altar (Shared/ForecourtCue, PBZ section 7 item 1).
-- For the local player only: once a session, the first time they stand on the forecourt having never knelt at its altar,
-- a caption names the speaker and the line, holds, and fades. Nothing else changes; the rest rule stays the server's.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("Shared")
local Cue = require(Shared:WaitForChild("ForecourtCue") :: ModuleScript)

local player = Players.LocalPlayer

local function caption()
	local gui = Instance.new("ScreenGui")
	gui.Name = "ForecourtCue"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, -260)
	frame.Size = UDim2.fromOffset(640, 64)
	frame.BackgroundColor3 = Color3.fromRGB(18, 16, 14)
	frame.BackgroundTransparency = 0.35
	frame.BorderSizePixel = 0
	frame.Parent = gui
	local speaker = Instance.new("TextLabel")
	speaker.BackgroundTransparency = 1
	speaker.Position = UDim2.fromOffset(16, 6)
	speaker.Size = UDim2.new(1, -32, 0, 18)
	speaker.Font = Enum.Font.Antique
	speaker.TextSize = 15
	speaker.TextXAlignment = Enum.TextXAlignment.Left
	speaker.TextColor3 = Color3.fromRGB(224, 202, 153) -- the NPC name plates' colour (NarrativeWorld)
	speaker.Text = Cue.Speaker
	speaker.Parent = frame
	local line = Instance.new("TextLabel")
	line.BackgroundTransparency = 1
	line.Position = UDim2.fromOffset(16, 26)
	line.Size = UDim2.new(1, -32, 0, 32)
	line.Font = Enum.Font.Antique
	line.TextSize = 17
	line.TextWrapped = true
	line.TextXAlignment = Enum.TextXAlignment.Left
	line.TextColor3 = Color3.fromRGB(236, 230, 216)
	line.Text = Cue.Line
	line.Parent = frame
	gui.Parent = player:WaitForChild("PlayerGui")
	task.delay(Cue.Show, function()
		local fade = TweenInfo.new(1)
		TweenService:Create(frame, fade, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(speaker, fade, { TextTransparency = 1 }):Play()
		TweenService:Create(line, fade, { TextTransparency = 1 }):Play()
		task.delay(1, function() gui:Destroy() end)
	end)
end

local shown = false
while not shown do
	if Cue.knelt(player:GetAttribute(Cue.Attribute)) then
		break -- knelt there already (this session or before): the line is never needed
	end
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if Cue.due(player:GetAttribute(Cue.Attribute), if root then root.Position else nil, shown) then
		shown = true
		caption()
		print(Cue.LogTag .. " shown")
	end
	task.wait(Cue.CheckEvery)
end

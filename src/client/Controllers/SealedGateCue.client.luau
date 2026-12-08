--!strict
-- LocalScript: StarterPlayer/StarterPlayerScripts/SealedGateCue
-- One caption at a court door still barred for the local player, naming the way round (Shared/SealedGateCue; the route
-- study's section 8). Once a session per door: a caption holds, then fades. Nothing else changes; the door stays the server's.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("Shared")
local Cue = require(Shared:WaitForChild("SealedGateCue") :: ModuleScript)

local player = Players.LocalPlayer

-- The forecourt cue's caption, without a speaker row (ForecourtCue.client).
local function caption(text: string)
	local gui = Instance.new("ScreenGui")
	gui.Name = "SealedGateCue"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, -260)
	frame.Size = UDim2.fromOffset(640, 48)
	frame.BackgroundColor3 = Color3.fromRGB(18, 16, 14)
	frame.BackgroundTransparency = 0.35
	frame.BorderSizePixel = 0
	frame.Parent = gui
	local line = Instance.new("TextLabel")
	line.BackgroundTransparency = 1
	line.Position = UDim2.fromOffset(16, 8)
	line.Size = UDim2.new(1, -32, 1, -16)
	line.Font = Enum.Font.Antique
	line.TextSize = 17
	line.TextWrapped = true
	line.TextXAlignment = Enum.TextXAlignment.Left
	line.TextColor3 = Color3.fromRGB(236, 230, 216)
	line.Text = text
	line.Parent = frame
	gui.Parent = player:WaitForChild("PlayerGui")
	task.delay(Cue.Show, function()
		local fade = TweenInfo.new(1)
		TweenService:Create(frame, fade, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(line, fade, { TextTransparency = 1 }):Play()
		task.delay(1, function() gui:Destroy() end)
	end)
end

local shown: { [string]: boolean } = {}
local remaining = #Cue.Doors
while remaining > 0 do
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local door = Cue.due(player:GetAttribute(Cue.Attribute), if root then root.Position else nil, shown)
	if door then
		shown[door.Court] = true
		remaining -= 1
		caption(door.Line)
		print(Cue.LogTag .. " shown " .. door.Court)
	end
	task.wait(Cue.CheckEvery)
end

--!strict
-- LocalScript: StarterPlayer/StarterPlayerScripts/TempleLamps
-- The lit lamp line, for the local player only: once WorldService lists the Abbot (GrandmasterShen) in this player's
-- AsuraBosses, each of the colossal temple's stair lanterns carries a warm PointLight. Before that, or if he leaves the list
-- (a reset profile in a Studio test), each lantern's texture is tinted down so its paper panes read unlit. Rules in
-- Shared/AbbotFlashback. The temple streams in and out, so its lanterns are set again as they arrive.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("Shared")
local Kit = require(Shared:WaitForChild("AbbotFlashback") :: ModuleScript)
local Court = require(Shared:WaitForChild("CourtAftermath") :: ModuleScript)

local player = Players.LocalPlayer
local tone = Kit.Tones.Flame
local dark = Color3.fromRGB(Kit.LampDark[1], Kit.LampDark[2], Kit.LampDark[3])
local lit = false
local temple: Instance? = nil
local added: RBXScriptConnection? = nil

local function apply(item: Instance)
	if item:IsA("SurfaceAppearance") and item.Parent then item = item.Parent :: Instance end -- streamed after its part
	if not item:IsA("BasePart") or not Kit.isLamp(item.Name) then return end
	local skin = item:FindFirstChildOfClass("SurfaceAppearance")
	if skin then
		local authored = skin:GetAttribute(Kit.TintAttribute)
		if not lit and authored == nil then
			skin:SetAttribute(Kit.TintAttribute, skin.Color)
			skin.Color = dark
		elseif lit and typeof(authored) == "Color3" then
			skin.Color = authored
			skin:SetAttribute(Kit.TintAttribute, nil)
		end
	end
	local light = item:FindFirstChild(Kit.LampLight)
	if lit and not light then
		local l = Instance.new("PointLight")
		l.Name = Kit.LampLight
		l.Color = Color3.fromRGB(tone[1], tone[2], tone[3])
		l.Brightness = Kit.LampBrightness
		l.Range = Kit.LampRange
		l.Shadows = false
		l.Parent = item
	elseif not lit and light then
		light:Destroy()
	end
end

local function sweep()
	if not temple then return end
	for _, d in temple:GetDescendants() do apply(d) end
end

local function refresh()
	lit = Court.parseFelled(player:GetAttribute(Court.Attribute))[Kit.Boss] == true
	sweep()
end

player:GetAttributeChangedSignal(Court.Attribute):Connect(refresh)
lit = Court.parseFelled(player:GetAttribute(Court.Attribute))[Kit.Boss] == true

-- The temple model is built by the server and may arrive late or be replaced; look for it every two seconds.
while true do
	if not (temple and temple.Parent) then
		local node: Instance? = Workspace
		for _, name in Kit.LampPath do node = node and node:FindFirstChild(name) end
		if node ~= temple then
			if added then added:Disconnect(); added = nil end
			temple = node
			if node then
				added = node.DescendantAdded:Connect(apply)
				sweep()
			end
		end
	end
	task.wait(2)
end

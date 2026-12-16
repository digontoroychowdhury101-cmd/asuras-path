--!strict
-- LocalScript: StarterPlayer/StarterPlayerScripts/FateThreadController
-- Draws the string of fate (FateThread) for the local player: a faint silver-white thread of pooled Beams from the
-- feet along the road toward the next unbeaten sovereign, Fate.Ahead studs long. It thins to a quarter inside a boss
-- arena or once the lake trial is stilled, and fades out near the goal. Client-made, so streaming never removes it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("Shared")
local Overworld = require(Shared:WaitForChild("Overworld") :: ModuleScript) :: any
if not Overworld.Active then return end
local Fate = require(Shared:WaitForChild("FateThread") :: ModuleScript)
local Objectives = require(Shared:WaitForChild("Objectives") :: ModuleScript) :: any
local LakeRules = require(Shared:WaitForChild("ShenLakeRules") :: ModuleScript) :: any
local Opening = require(Shared:WaitForChild("OpeningRules") :: ModuleScript) :: any

local player = Players.LocalPlayer
local POINTS = math.floor(Fate.Ahead / Fate.Step) + 2
local WIDTH = Fate.Width

local folder = Instance.new("Folder")
folder.Name = "AsuraFateThread"
local anchor = Instance.new("Part")
anchor.Name = "ThreadAnchor"
anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.CastShadow = true, false, false, false, false
anchor.Transparency, anchor.Size, anchor.CFrame = 1, Vector3.one, CFrame.new()
anchor.Parent = folder
local points: { Attachment } = {}
local beams: { Beam } = {}
for i = 1, POINTS do
	local a = Instance.new("Attachment")
	a.Name = "P" .. i
	a.Parent = anchor
	points[i] = a
	if i > 1 then
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = points[i - 1], a
		b.Color = ColorSequence.new(Fate.Color)
		b.Width0, b.Width1, b.Segments, b.FaceCamera = WIDTH, WIDTH, 1, true
		b.LightEmission, b.LightInfluence, b.Brightness = Fate.Light.Emission, Fate.Light.Influence, Fate.Light.Brightness
		b.Enabled = false
		b.Parent = anchor
		beams[i - 1] = b
	end
end
folder.Parent = Workspace

local arenas = {}
for _, court in Overworld.Courts do table.insert(arenas, court.Arena) end
table.insert(arenas, Overworld.shenLake().Arena)
local function inArena(p: Vector3): boolean
	for _, box in arenas do
		local c, s = box.Center, box.Size
		if math.abs(p.X - c.X) <= s.X / 2 and math.abs(p.Z - c.Z) <= s.Z / 2 and math.abs(p.Y - c.Y) <= s.Y / 2 then return true end
	end
	return false
end

local function hide()
	for _, b in beams do b.Enabled = false end
end

local lastFrom: Vector3?, lastGoal: Vector3? = nil, nil
while true do
	task.wait(0.25)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local lake = Workspace:GetAttribute(LakeRules.StateAttribute)
	local _, goal = Fate.goal(Objectives.parseAltars(player:GetAttribute("AsuraBosses")), lake ~= nil and lake ~= "Dormant")
	-- hidden while the Abbot's flashback holds the camera, and through the opening (its own thread is the moment)
	if not root or not goal or Workspace:FindFirstChild("AsuraAbbotFlashback") or player:GetAttribute(Opening.Beat) ~= nil then
		hide(); lastFrom, lastGoal = nil, nil
		continue
	end
	local from = root.Position - Vector3.new(0, 2.5, 0)
	if lastFrom and lastGoal == goal and (from - lastFrom).Magnitude < 4 then continue end
	lastFrom, lastGoal = from, goal
	local line, left = Fate.sample(Fate.route(from, goal))
	local strength = Fate.strength(left, inArena(root.Position) or lake == "Stilled" or lake == "Fight")
	local drawn = if strength <= 0 then 0 else math.min(#line, POINTS)
	for i = 1, drawn do points[i].WorldPosition = line[i] end
	for i, b in beams do
		local on = i < drawn
		b.Enabled = on
		if on then
			-- Faint at the feet, fainter toward the far end; the last few segments fade out.
			local f = i / (drawn - 1)
			local tail = math.clamp((drawn - 1 - i) / 4, 0, 1)
			b.Transparency = NumberSequence.new(1 - strength * 0.45 * (1 - 0.6 * f) * tail)
			b.Width0, b.Width1 = WIDTH * (0.6 + 0.4 * strength), WIDTH * (0.6 + 0.4 * strength)
		end
	end
end

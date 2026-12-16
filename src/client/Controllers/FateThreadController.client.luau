--!strict
-- LocalScript: StarterPlayer/StarterPlayerScripts/FateThreadController
-- Draws the string of fate (FateThread) for the local player: a faint silver-white thread of pooled Beams from the
-- feet along the road toward the next unbeaten sovereign, Fate.Ahead studs long. It thins to a quarter inside a boss
-- arena or once the lake trial is stilled, and fades out near the goal. Client-made, so streaming never removes it.
-- It reads as thread, not a rod (orchestrator, 16 Dec, from Combat's frames): each span sags a little, a faint wider layer
-- softens its edges, the span at the player's feet fades to nothing, and it fades away while the HUD shows a lock-on
-- target, coming back a few seconds after the lock ends.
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
local WIDTH = Fate.Width * 1.8 -- the opening's width read as nothing at 20 studs on the road (16 Dec take)
local SAG = 0.3 -- studs each span hangs at its middle
local CALM = 3 -- seconds after a lock-on ends before the thread returns

local folder = Instance.new("Folder")
folder.Name = "AsuraFateThread"
local anchor = Instance.new("Part")
anchor.Name = "ThreadAnchor"
anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.CastShadow = true, false, false, false, false
anchor.Transparency, anchor.Size, anchor.CFrame = 1, Vector3.one, CFrame.new()
anchor.Parent = folder
local points: { Attachment } = {}
local beams: { Beam } = {}
local glows: { Beam } = {}
for i = 1, POINTS do
	local a = Instance.new("Attachment")
	a.Name = "P" .. i
	a.Orientation = Vector3.new(0, 0, -90) -- axis points down, so the curve sizes below hang each span
	a.Parent = anchor
	points[i] = a
	if i > 1 then
		local b, g = Instance.new("Beam"), Instance.new("Beam")
		for _, beam in { b, g } do
			beam.Attachment0, beam.Attachment1 = points[i - 1], a
			beam.Color = ColorSequence.new(Fate.Color)
			beam.Segments, beam.FaceCamera, beam.CurveSize0, beam.CurveSize1 = 6, true, SAG * 4 / 3, -SAG * 4 / 3
			beam.Enabled = false
			beam.Parent = anchor
		end
		b.Width0, b.Width1 = WIDTH, WIDTH
		b.LightEmission, b.LightInfluence, b.Brightness = Fate.Light.Emission, Fate.Light.Influence, Fate.Light.Brightness
		g.Width0, g.Width1, g.LightEmission, g.LightInfluence = WIDTH * 4, WIDTH * 4, 1, 0 -- the opening thread's soft layer
		beams[i - 1], glows[i - 1] = b, g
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
	for i, b in beams do b.Enabled = false; glows[i].Enabled = false end
end

-- The HUD's lock-on mark is up: the player is fighting.
local function locked(): boolean
	local gui = player:FindFirstChildOfClass("PlayerGui")
	local hud = gui and gui:FindFirstChild("AsuraHUD")
	local mark = hud and hud:FindFirstChild("LockOn")
	return mark ~= nil and mark:IsA("BillboardGui") and mark.Enabled
end

local lastFrom: Vector3?, lastGoal: Vector3? = nil, nil
local line: { Vector3 }, left, calm, shown = {}, 0, 0, 1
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
	-- Away while locked on and for CALM seconds after, fading over about a second each way.
	calm = if locked() then CALM else math.max(0, calm - 0.25)
	shown = math.clamp(shown + (if calm > 0 then -0.3 else 0.3), 0, 1)
	local from = root.Position - Vector3.new(0, 2.5, 0)
	if not (lastFrom and lastGoal == goal and (from - lastFrom).Magnitude < 4) then
		lastFrom, lastGoal = from, goal
		line, left = Fate.sample(Fate.route(from, goal))
	end
	local strength = Fate.strength(left, inArena(root.Position) or lake == "Stilled" or lake == "Fight") * shown
	local drawn = if strength <= 0 then 0 else math.min(#line, POINTS)
	for i = 1, drawn do points[i].WorldPosition = line[i] end
	for i, b in beams do
		local on = i < drawn
		b.Enabled, glows[i].Enabled = on, on
		if on then
			-- Faint at the feet, fainter toward the far end; the last few segments fade out, and the span at the player
			-- fades from nothing so the thread never touches the body.
			local f = i / (drawn - 1)
			local tail = math.clamp((drawn - 1 - i) / 4, 0, 1)
			local alpha = strength * 0.7 * (1 - 0.5 * f) * tail
			local near = if i == 1 then 0 else alpha
			b.Transparency = NumberSequence.new(1 - near, 1 - alpha)
			glows[i].Transparency = NumberSequence.new(1 - near * 0.3, 1 - alpha * 0.3)
			b.Width0, b.Width1 = WIDTH * (0.6 + 0.4 * strength), WIDTH * (0.6 + 0.4 * strength)
		end
	end
end

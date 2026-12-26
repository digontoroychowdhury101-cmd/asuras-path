--!strict
-- LocalScript: StarterPlayer/StarterPlayerScripts/FateThreadController
-- Draws the string of fate (FateThread) for the local player: a faint silver-white thread of pooled Beams from the
-- feet along the road toward the next unbeaten sovereign, Fate.Ahead studs long. It thins to a quarter inside a boss
-- arena or once the lake trial is stilled, and fades out near the goal. Client-made, so streaming never removes it.
-- It reads as thread, not a rod (orchestrator, 16 Dec, from Combat's frames): each span sags a little, a faint wider layer
-- softens its edges, the span at the player's feet fades to nothing, and it fades away while the HUD shows a lock-on
-- target, coming back a few seconds after the lock ends.
-- It hangs in the air, not on the road (orchestrator, 18 Dec: the widened line read as white road tape): hip high, each
-- span's sag breathing, the points drifting slowly like a thread in a draught, tied still at the player, thin with a
-- soft glow, fading in from the player and out at the far end.
-- It still read as white tape with a grey border close up (film 309, 24 Dec), so the core and its soft layer are two fine
-- strands of uneven thickness that part and cross as they hang, light runs along them instead of lying on all of it, and near
-- the player they are thinnest and faintest. Off until it is filmed and rated: Workspace.AsuraTwistedThread = true shows it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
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
local WIDTH = Fate.Width * 1.5 -- thin core; the soft layer carries it at walking distance
local SAG = 0.4 -- studs each span hangs at its middle, breathing 0.15 either way (0.7 kinked at every point, agy 18 Dec)
local DRIFT = 0.7 -- studs the points wander in the air, none at the player
local CALM = 3 -- seconds after a lock-on ends before the thread returns

local twisted = Workspace:GetAttribute("AsuraTwistedThread") == true
local lit: { number } = {} -- the twisted look: how bright each point may be
-- A strand's brightness at point i: mostly dim, with a gleam that wanders along it and never repeats at an even beat.
local function gleam(i: number, t: number, strand: number): number
	return 0.28 + 0.72 * math.max(0, math.noise(i * 0.31 - t * 0.55, t * 0.12, strand * 7.3) * 2) ^ 1.5
end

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
			beam.Segments, beam.FaceCamera, beam.CurveSize0, beam.CurveSize1 = 10, true, SAG * 4 / 3, -SAG * 4 / 3
			beam.Enabled = false
			beam.Parent = anchor
		end
		b.Width0, b.Width1 = WIDTH, WIDTH
		b.LightEmission, b.LightInfluence, b.Brightness = Fate.Light.Emission, Fate.Light.Influence, Fate.Light.Brightness
		g.Width0, g.Width1, g.LightEmission, g.LightInfluence = WIDTH * 5, WIDTH * 5, 1, 0 -- the opening thread's soft layer
		if twisted then
			for n, beam in { b, g } do
				beam.Texture, beam.TextureMode, beam.TextureLength, beam.TextureSpeed = "rbxassetid://139546609674187", Enum.TextureMode.Stretch, 1, 0 -- it stands still; soft-edged
				beam.LightEmission, beam.LightInfluence = 0.7, 0
				local function thick(k: number): number -- a hair at the player, its full thickness forty studs on
					return WIDTH * (1.1 + 1.6 * math.abs(math.noise(k * 0.37, n * 5.1))) * (if n == 1 then 1.3 else 0.8) * (0.25 + 0.75 * math.clamp((k - 1) / 4, 0, 1))
				end
				beam.Width0, beam.Width1 = thick(i - 1), thick(i)
			end
		end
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

local function hudOf(): Instance?
	local gui = player:FindFirstChildOfClass("PlayerGui")
	return gui and gui:FindFirstChild("AsuraHUD")
end

-- A scene has the picture (EncounterHandoffController puts the HUD away): the thread goes with the letters and the compass.
local function staged(): boolean
	local hud = hudOf()
	return hud ~= nil and hud:IsA("ScreenGui") and not hud.Enabled
end

-- The HUD's lock-on mark is up: the player is fighting.
local function locked(): boolean
	local hud = hudOf()
	local mark = hud and hud:FindFirstChild("LockOn")
	return mark ~= nil and mark:IsA("BillboardGui") and mark.Enabled
end

-- 0..1 brightness at point k of n spans: none at the player, rising over a span and a half (the strands: over three and a
-- half, slowly at first), fainter with distance, gone over the last four spans.
local function glowAt(k: number, n: number, strength: number): number
	local near = if twisted then math.clamp(k / 3.5, 0, 1) ^ 1.5 else math.clamp(k / 1.5, 0, 1)
	return strength * 0.7 * (1 - 0.5 * k / n) * near * math.clamp((n - k) / 4, 0, 1)
end

local lastFrom: Vector3?, lastGoal: Vector3? = nil, nil
local line: { Vector3 }, left, calm, shown, drawn = {}, 0, 0, 1, 0

-- Every frame: the points drift and the spans breathe, so it reads as a thread in the air, not a line on the ground.
-- Neighbours drift nearly together (a slow wave along the thread), so the line bends smoothly instead of kinking.
RunService.Heartbeat:Connect(function()
	if staged() then hide(); drawn, shown = 0, 0; return end
	local t = os.clock()
	for i = 1, math.min(drawn, #line) do
		local free = math.clamp((i - 1) / 2, 0, 1) * DRIFT
		points[i].WorldPosition = line[i]
			+ Vector3.new(math.sin(t * 0.6 + i * 0.3), 0.4 * math.sin(t * 0.45 + i * 0.4), math.cos(t * 0.5 + i * 0.25)) * free
	end
	for i = 1, drawn - 1 do
		local sag = SAG + 0.15 * math.sin(t * 0.7 + i * 0.3)
		beams[i].CurveSize0, beams[i].CurveSize1 = sag * 4 / 3, -sag * 4 / 3
		if twisted and beams[i].Enabled then -- the second strand leaves the first and comes back to it, some spans above, some below
			local part = 1.7 * math.noise(i * 0.83, t * 0.11)
			glows[i].CurveSize0, glows[i].CurveSize1 = (sag + part) * 4 / 3, (part - sag) * 4 / 3
			for n, beam in { beams[i], glows[i] } do
				beam.Transparency = NumberSequence.new(1 - math.min(1, (lit[i] or 0) * gleam(i, t, n)), 1 - math.min(1, (lit[i + 1] or 0) * gleam(i + 1, t, n)))
			end
			continue
		end
		glows[i].CurveSize0, glows[i].CurveSize1 = sag * 4 / 3, -sag * 4 / 3
	end
end)
while true do
	task.wait(0.25)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local lake = if player:GetAttribute("AsuraLakeKey") then Workspace:GetAttribute(LakeRules.StateAttribute) else nil
	local _, goal = Fate.goal(Objectives.parseAltars(player:GetAttribute("AsuraBosses")), lake ~= nil and lake ~= "Dormant")
	if staged() then continue end
	-- hidden while the Abbot's flashback holds the camera, and through the opening (its own thread is the moment)
	if not root or not goal or Overworld.awayAt(root.Position.X, root.Position.Y, root.Position.Z) or Workspace:FindFirstChild("AsuraAbbotFlashback") or player:GetAttribute(Opening.Beat) ~= nil then
		hide(); lastFrom, lastGoal = nil, nil
		continue
	end
	-- Away while locked on and for CALM seconds after, fading over about a second each way.
	calm = if locked() then CALM else math.max(0, calm - 0.25)
	shown = math.clamp(shown + (if calm > 0 then -0.3 else 0.3), 0, 1)
	-- routed from the off-hand side and ahead, so it never lines up with the sword in the right hand or on the back (agy, rf4)
	local from = (root.CFrame * CFrame.new(-1.8, -2.5, -1.4)).Position
	if not (lastFrom and lastGoal == goal and (from - lastFrom).Magnitude < 4) then
		lastFrom, lastGoal = from, goal
		line, left = Fate.sample(Fate.route(from, goal))
	end
	-- routed from the feet so the road keeps its height, drawn from the chest so it follows the player
	if #line > 1 then line[1] = Fate.start(root.CFrame) end
	local strength = Fate.strength(left, inArena(root.Position) or lake == "Stilled" or lake == "Fight") * shown
	drawn = if strength <= 0 then 0 else math.min(#line, POINTS)
	for i, b in beams do
		local on = i < drawn
		b.Enabled, glows[i].Enabled = on, on
		if twisted then
			lit[i], lit[i + 1] = glowAt(i - 1, drawn - 1, strength), glowAt(i, drawn - 1, strength)
		elseif on then
			local near, alpha = glowAt(i - 1, drawn - 1, strength), glowAt(i, drawn - 1, strength)
			b.Transparency = NumberSequence.new(1 - near, 1 - alpha)
			glows[i].Transparency = NumberSequence.new(1 - near * 0.22, 1 - alpha * 0.22) -- fainter: 0.35 drew a double edge
			b.Width0, b.Width1 = WIDTH * (0.6 + 0.4 * strength), WIDTH * (0.6 + 0.4 * strength)
		end
	end
end

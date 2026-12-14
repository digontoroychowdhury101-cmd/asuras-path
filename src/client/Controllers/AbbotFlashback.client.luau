--!strict
-- LocalScript: plays the Abbot's flashback (Shared/AbbotFlashback) once, on this client only, when WorldService sets the
-- read-only attribute. Ghost parts at the stair toe, anchored and non-colliding. It plays in the world without taking control;
-- walking Leave studs away ends it (movement keys would skip a key-to-skip scene the moment it began).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("Shared")
local Kit = require(Shared:WaitForChild("AbbotFlashback") :: ModuleScript)
local player = Players.LocalPlayer

local active: { Folder: Folder, Parts: { Part }, Frame: CFrame, Started: number }? = nil
local played = false

local function stop()
	local play = active
	active = nil
	if play then play.Folder:Destroy() end
end

local function start()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if played or active or not (character and root and root:IsA("BasePart")) then return end
	local o, f = Kit.stage()
	local folder = Instance.new("Folder")
	folder.Name = "AsuraAbbotFlashback"
	-- Stand the ghosts on whatever is at the toe (stair or causeway), never below the water line.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = true
	local hit = Workspace:Raycast(Vector3.new(o.X, o.Y + 25, o.Z), Vector3.new(0, -50, 0), params)
	local origin = Vector3.new(o.X, math.max(if hit then hit.Position.Y else o.Y, o.Y), o.Z)
	local frame = CFrame.lookAt(origin, origin + Vector3.new(f.X, 0, f.Z))
	local parts: { Part } = {}
	for _, r in Kit.Rows do
		local part = Instance.new("Part")
		part.Name = r.Name
		part.Shape = (Enum.PartType :: any)[r.Shape]
		part.Size = Vector3.new(r.Size[1], r.Size[2], r.Size[3])
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		local tone = Kit.Tones[r.Tone]
		part.Color = Color3.fromRGB(tone[1], tone[2], tone[3])
		part.Material = if r.Tone == "Flame" then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Transparency = 1
		part.CFrame = frame
		part.Parent = folder
		table.insert(parts, part)
	end
	played = true
	folder.Parent = Workspace
	active = { Folder = folder, Parts = parts, Frame = frame, Started = os.clock() }
end

local function step()
	local play = active
	if not play then return end
	local t = os.clock() - play.Started
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if t >= Kit.Length or not (root and root:IsA("BasePart")) or (root.Position - play.Frame.Position).Magnitude >= Kit.Leave then
		stop()
		return
	end
	for i, r in Kit.Rows do
		local x, y, z, hidden = Kit.pose(r, t)
		local part = play.Parts[i]
		part.CFrame = play.Frame * CFrame.new(x, y, z)
		local shown = if r.Tone == "Flame" then Kit.Flame else Kit.Ghost
		part.Transparency = shown + (1 - shown) * hidden
	end
end

local function listen()
	if player:GetAttribute(Kit.Attribute) == Kit.Id then start() end
end

local connections = {
	player:GetAttributeChangedSignal(Kit.Attribute):Connect(listen),
	RunService.Heartbeat:Connect(step),
	player.CharacterRemoving:Connect(stop),
}
script.Destroying:Connect(function()
	for _, connection in connections do connection:Disconnect() end
	stop()
end)
listen()

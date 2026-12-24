--!strict
-- LocalScript: StarterPlayer/StarterPlayerScripts/ClearedGround
-- Expansion M5-01, "Cleared ground at the Warden's graves". The server mirrors the guards this player has beaten into
-- the player attribute Kit.Attribute (WorldService, from the session's world.minibosses). When that names a scene's
-- flag, the local player is within Kit.Raise studs and the scene's region has its ground written, the scene is built
-- here from plain parts: anchored, never solid, never hit by rays or touches. It is taken down past Kit.Drop studs, or
-- as soon as the flag leaves the attribute. One steady light and a thin smoke on the censer's ember; nothing moves.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("Shared")
local Kit = require(Shared:WaitForChild("ClearedGround") :: ModuleScript)

-- The scenes of this client. step(at, cleared, ready, now) builds and drops each scene by the local player's position,
-- the cleared flags and whether its region's ground is written (ready(region)). say(line) logs a shown scene.
local function newClient(folder: Instance, say: (string) -> ())
	local models: { [string]: Model } = {}
	local client = {}

	local function rgb(values: { number }): Color3
		return Color3.fromRGB(values[1], values[2], values[3])
	end
	local function rowFrame(row: Kit.Row): CFrame
		local cf = CFrame.new(row.At[1], row.At[2], row.At[3])
		if row.Turn then
			cf *= CFrame.Angles(math.rad(row.Turn[1]), math.rad(row.Turn[2]), math.rad(row.Turn[3]))
		end
		return cf
	end

	local function build(scene: Kit.Scene): Model
		local m = Instance.new("Model")
		m.Name = scene.Id
		for _, group in scene.Groups do
			local x, z, yaw = Kit.groupAt(scene, group)
			local frame = CFrame.new(x, group.Floor, z) * CFrame.Angles(0, math.rad(yaw), 0)
			for _, row in group.Rows do
				local part = Instance.new("Part")
				part.Name = row.Name
				if row.Shape then
					part.Shape = (Enum.PartType :: any)[row.Shape]
				end
				part.Size = Vector3.new(row.Size[1], row.Size[2], row.Size[3])
				part.CFrame = frame * rowFrame(row)
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
				part.Color = rgb(Kit.Colors[row.Color])
				part.Material = (Enum.Material :: any)[row.Material]
				part.TopSurface = Enum.SurfaceType.Smooth
				part.BottomSurface = Enum.SurfaceType.Smooth
				if row.Light then
					local light = Instance.new("PointLight")
					light.Color = rgb(Kit.Light.Color)
					light.Range = Kit.Light.Range
					light.Brightness = Kit.Light.Brightness
					light.Shadows = Kit.Light.Shadows
					light.Parent = part
				end
				if row.Smoke then
					local smoke = Instance.new("Smoke")
					smoke.Size = Kit.Smoke.Size
					smoke.RiseVelocity = Kit.Smoke.RiseVelocity
					smoke.Opacity = Kit.Smoke.Opacity
					smoke.Color = rgb(Kit.Smoke.Color)
					smoke.Parent = part
				end
				part.Parent = m
			end
		end
		m.Parent = folder
		say(Kit.LogTag .. " shown " .. scene.Flag)
		return m
	end

	local function drop(scene: Kit.Scene)
		local m = models[scene.Id]
		models[scene.Id] = nil
		if m then
			m:Destroy()
		end
	end

	-- Once a frame: at is the local character's position (nil while it has none).
	function client.step(at: Vector3?, cleared: { [string]: boolean }, ready: (string, string) -> boolean, _now: number)
		for _, scene in Kit.Scenes do
			local s = scene.Site
			local near = if at then math.sqrt((at.X - s.X) ^ 2 + (at.Z - s.Z) ^ 2) else math.huge
			local shown = Kit.shown(scene, cleared)
			if models[scene.Id] and (not shown or near > Kit.Drop) then
				drop(scene)
			elseif not models[scene.Id] and shown and near <= Kit.Raise and ready(scene.Region, scene.Id) then
				models[scene.Id] = build(scene)
			end
		end
	end

	function client.model(id: string): Model?
		return models[id]
	end

	return client
end

-- Wiring.
local player = Players.LocalPlayer
local folder = Instance.new("Folder")
folder.Name = "ClearedGround"
folder.Parent = Workspace
local client = newClient(folder, print)

local function ready(region: string, id: string): boolean
	local map = Workspace:FindFirstChild(Kit.MapRoot)
	return map ~= nil and (map:GetAttribute("GroundReadySeconds_Place_" .. id) ~= nil or map:GetAttribute("RegionReadySeconds_" .. region) ~= nil or map:GetAttribute("AllReadySeconds") ~= nil)
end
local cleared = Kit.parseCleared(player:GetAttribute(Kit.Attribute))
player:GetAttributeChangedSignal(Kit.Attribute):Connect(function()
	cleared = Kit.parseCleared(player:GetAttribute(Kit.Attribute))
end)
local nextCheck = 0
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now < nextCheck then
		return
	end
	nextCheck = now + 0.5 -- twice a second is plenty for a scene raised 160 studs out
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	client.step(if root and root:IsA("BasePart") then root.Position else nil, cleared, ready, now)
end)

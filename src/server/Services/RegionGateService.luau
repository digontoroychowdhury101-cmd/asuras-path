--!strict
-- ModuleScript: ServerScriptService/AsurasPath/Services/RegionGateService
-- Region thresholds (R5): builds the paired sealing pillars at every main-road border crossing (RegionGates.pillars) under
-- Map_Overworld/RegionSeals. Each pillar carries two sigils, "Sigil_Ahead" facing the region being entered and "Sigil_Behind" facing
-- back, each tagged RegionSigil with its SealRegion attribute. The server builds every sigil closed and gold; each client turns it
-- ember and broken for its own player when that player's AsuraLevel is under the region's band (RegionSigils.client). Nothing here
-- blocks a road or pays anything.
-- The stone is Part-built until the pillar mesh is uploaded (BiomeDressing kit piece Region_Seal_Pillar).
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath"):WaitForChild("Shared")
local Overworld = require(Shared:WaitForChild("Overworld") :: ModuleScript) :: any
local RegionGates = require(Shared:WaitForChild("RegionGates") :: ModuleScript) :: any

local Service = {}
local TAG = "RegionSigil"
local STONE = Color3.fromRGB(118, 112, 104)
local STONE_DARK = Color3.fromRGB(74, 70, 66)
local GOLD = Color3.fromRGB(226, 172, 74)
local SIGIL_Y = 17 -- sigil centre above the ground at the pillar's foot
local folder: Folder? = nil

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = shape == nil
	p.CastShadow = shape == nil
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.Parent = parent
	return p
end

-- One sigil on a pillar face. Local -Z of `face` points out of the stone. "Seal" is the closed disc; "Left" and "Right" are the two
-- halves of the broken seal, hidden until a client shows them.
local function sigil(pillar: Model, name: string, face: CFrame, region: string)
	local m = Instance.new("Model")
	m.Name = name
	local disc = CFrame.Angles(0, math.rad(90), 0) -- a cylinder's axis is local X; turn it to face along Z
	part(m, "Socket", Vector3.new(0.5, 6, 6), face * CFrame.new(0, 0, -0.15) * disc, STONE_DARK, Enum.Material.Slate, Enum.PartType.Cylinder)
	part(m, "Seal", Vector3.new(0.3, 4.6, 4.6), face * CFrame.new(0, 0, -0.45) * disc, GOLD, Enum.Material.Neon, Enum.PartType.Cylinder)
	for _, side in { -1, 1 } do
		local half = part(m, if side < 0 then "Left" else "Right", Vector3.new(2, 4.4, 0.3),
			face * CFrame.new(side * 1.35, side * -0.25, -0.45) * CFrame.Angles(0, 0, math.rad(side * -9)), GOLD, Enum.Material.Neon, Enum.PartType.Block)
		half.CanCollide, half.CastShadow = false, false
		half.Transparency = 1
	end
	m:SetAttribute("SealRegion", region)
	m.Parent = pillar
	CollectionService:AddTag(m, TAG)
end

local function build(p: any, parent: Instance)
	local m = Instance.new("Model")
	m.Name = p.Id
	local base = CFrame.new(p.X, p.Y, p.Z) * CFrame.Angles(0, math.rad(p.Yaw), 0)
	m:SetAttribute("SealAhead", p.Ahead)
	m:SetAttribute("SealBehind", p.Behind)
	part(m, "Plinth", Vector3.new(10, 4, 10), base * CFrame.new(0, -1, 0), STONE_DARK, Enum.Material.Slate)
	part(m, "Shaft", Vector3.new(6.5, 24, 6.5), base * CFrame.new(0, 13, 0), STONE, Enum.Material.Slate)
	part(m, "BandLow", Vector3.new(7.4, 1, 7.4), base * CFrame.new(0, 6, 0), STONE_DARK, Enum.Material.Slate)
	part(m, "BandHigh", Vector3.new(7.4, 1, 7.4), base * CFrame.new(0, 22, 0), STONE_DARK, Enum.Material.Slate)
	part(m, "Capital", Vector3.new(9, 2.4, 9), base * CFrame.new(0, 26.2, 0), STONE_DARK, Enum.Material.Slate)
	part(m, "Cap", Vector3.new(5, 3, 5), base * CFrame.new(0, 28.9, 0) * CFrame.Angles(0, math.rad(45), 0), STONE, Enum.Material.Slate)
	-- Local -Z faces the region being entered.
	sigil(m, "Sigil_Ahead", base * CFrame.new(0, SIGIL_Y, -3.25), p.Ahead)
	sigil(m, "Sigil_Behind", base * CFrame.new(0, SIGIL_Y, 3.25) * CFrame.Angles(0, math.pi, 0), p.Behind)
	m.PrimaryPart = m:FindFirstChild("Plinth") :: BasePart
	m.Parent = parent
end

function Service.Start()
	if folder then return end
	local f = Instance.new("Folder")
	f.Name = "RegionSeals"
	folder = f
	-- Off the boot path: the overworld root may still be building.
	task.spawn(function()
		local root = Workspace:WaitForChild(Overworld.Root, 60)
		if not root or folder ~= f then
			if not root then warn("[RegionGateService] no " .. Overworld.Root .. " folder; sealing pillars not built") end
			return
		end
		for _, p in RegionGates.pillars() do
			build(p, f)
		end
		f.Parent = root
	end)
end

function Service.Destroy()
	if folder then
		folder:Destroy()
		folder = nil
	end
end

return Service

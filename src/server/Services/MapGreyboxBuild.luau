--!strict
-- Builds the map greybox fixes (src/shared/MapGreybox.luau) as plain grey Parts in each fix's region folder: the creator's
-- "grey box first" pass on the audit's fix list, before any art. OverworldService calls build() once the landmarks stand.
-- Each fix is one Persistent model (a few parts), so it reads from the ends of the leg it serves.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath")
local Overworld = require(Shared.Shared.Overworld) :: any
local MapGreybox = require(Shared.Shared.MapGreybox) :: any

local TONES: { [string]: Color3 } = {
	Stone = Color3.fromRGB(150, 150, 146),
	Dark = Color3.fromRGB(70, 68, 66),
	Pale = Color3.fromRGB(205, 205, 200),
	Grove = Color3.fromRGB(96, 116, 92),
}

local MapGreyboxBuild = {}

function MapGreyboxBuild.build(folders: { [string]: Instance }): number
	if not MapGreybox.Enabled then
		return 0
	end
	local built = 0
	for _, f in MapGreybox.Fixes do
		local parent = folders[f.Region]
		if not parent then
			warn("[MapGreybox] no region folder for " .. f.Id)
			continue
		end
		local model = Instance.new("Model")
		model.Name = "Greybox_" .. f.Id
		model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		model:SetAttribute("AsuraRegion", f.Region)
		model:SetAttribute("GreyboxItem", f.Item)
		model:SetAttribute("GreyboxLeg", f.Leg)
		for i, p in MapGreybox.place(f, Overworld.heightAt) do
			local part = Instance.new("Part")
			part.Name = "Block" .. i
			part.Anchored = true
			part.Size = Vector3.new(p.SX, p.SY, p.SZ)
			part.CFrame = CFrame.new(p.X, p.Y, p.Z) * CFrame.Angles(0, math.rad(p.Yaw), 0) * CFrame.Angles(math.rad(p.Tilt), 0, 0)
			part.Color = TONES[f.Tone] or TONES.Stone
			part.Material = Enum.Material.SmoothPlastic
			part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
			part.Parent = model
		end
		CollectionService:AddTag(model, MapGreybox.Tag)
		model.Parent = parent
		built += 1
	end
	return built
end

return MapGreyboxBuild

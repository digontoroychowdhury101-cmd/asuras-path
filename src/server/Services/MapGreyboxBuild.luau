--!strict
-- Builds the map greybox fixes (src/shared/MapGreybox.luau) as plain grey Parts in each fix's region folder: the creator's
-- "grey box first" pass on the audit's fix list, before any art. OverworldService calls build() once the landmarks stand.
-- Each fix is one Persistent model (a few parts), so it reads from the ends of the leg it serves.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath")
local Overworld = require(Shared.Shared.Overworld) :: any
local MapGreybox = require(Shared.Shared.MapGreybox) :: any
local AqueductKit = require(Shared.Shared.AqueductKit) :: any
-- The aqueduct art kit's uploaded meshes (tools/assets/kit_registry.py aqueduct); absent before the upload.
local okReg, AqueductRegistry = pcall(function() return require(Shared.Shared:FindFirstChild("AqueductKitRegistry") :: any) end)

local TONES: { [string]: Color3 } = {
	Stone = Color3.fromRGB(150, 150, 146),
	Dark = Color3.fromRGB(70, 68, 66),
	Pale = Color3.fromRGB(205, 205, 200),
	Grove = Color3.fromRGB(96, 116, 92),
}

local MapGreyboxBuild = {}

-- One aqueduct fix in art (KIT_SPEC 1.6): every planned piece must resolve from the registry, else the fix stays grey. The pieces
-- show only; the grey blocks stay as the collision, invisible. Pieces scale by their plan box over their modelled box (AqueductKit.Box).

local function aqueductArt(f: any, model: Model, template: (string, any) -> Instance?): boolean
	local made = Instance.new("Model")
	made.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- as the grey fix: the line reads from the ends of its leg (Studio 14 Dec: Atomic art had not streamed in at 180 studs)
	for _, e in AqueductKit.plan(f, Overworld.heightAt) do
		local reg = AqueductRegistry[e.Piece]
		local box = AqueductKit.Box[e.Piece]
		if type(reg) ~= "table" or not box or not e.SX then
			made:Destroy()
			return false
		end
		local k = Vector3.new(e.SX / box[1], e.SY / box[2], e.SZ / box[3])
		local base = e.Y - e.SY / 2
		local frame = CFrame.new(e.X, base, e.Z) * CFrame.Angles(0, math.rad(e.Yaw), 0)
		local seats = AqueductKit.subSeats(f, AqueductRegistry, base, Overworld.heightAt)
		local function put(key: string, entry: any, name: string, drop: number): boolean
			local tpl = template(key, entry)
			if not tpl or type(entry.center) ~= "table" then
				return false
			end
			local p = tpl:Clone() :: any
			p.Name = name
			p.Size *= k
			local x, y, z, turn = AqueductKit.subPlace(entry) -- hero subs: their design centre, turned back from the upload's 180
			local dy = seats[key] or 0
			p.CFrame = CFrame.new(0, dy - drop, 0) * frame * CFrame.new(Vector3.new(x, y, z) * k) * (if turn then CFrame.Angles(0, math.pi, 0) else CFrame.identity)
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
			p.Parent = made
			return true
		end
		for key, entry in reg do
			if not put(key, entry, key, 0) then
				made:Destroy()
				return false
			end
		end
		local fillKey = AqueductKit.Fill[e.Piece]
		for i, drop in AqueductKit.fill(f, e.Piece, AqueductRegistry, base, Overworld.heightAt) do -- visual only: the grey blocks stay the collision
			put(fillKey, reg[fillKey], fillKey .. "_Fill" .. i, drop)
		end
	end
	for _, b in model:GetChildren() do
		if b:IsA("BasePart") then
			b.Transparency, b.CastShadow = 1, false
		end
	end
	made.Name = "AqueductArt_" .. f.Id
	made.Parent = model.Parent
	return true
end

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
		local tops, shifts = {}, {}
		if okReg and type(AqueductRegistry) == "table" then
			tops, shifts = AqueductKit.colliderTops(f, AqueductRegistry, Overworld.heightAt)
		end
		for i, p in MapGreybox.place(f, Overworld.heightAt) do
			local top = tops[i] -- hero ground boxes: walked where their art is drawn, bottom kept on the ground
			if top then
				local bottom = math.min(p.Y - p.SY / 2, top - 1)
				p.SY, p.Y = top - bottom, (top + bottom) / 2
			end
			p.Y += shifts[i] or 0 -- raised boxes ride down with their art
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
	if okReg and type(AqueductRegistry) == "table" and next(AqueductRegistry) ~= nil then
		task.spawn(function() -- LoadAsset yields; the grey fixes stand meanwhile and stay if a piece fails
			local template = (require(script.Parent:WaitForChild("SliceDressingService") :: ModuleScript) :: any).Template
			local art, grey = 0, 0
			for _, f in MapGreybox.Fixes do
				local model = (string.sub(f.Item, 1, 1) == "E" or AqueductKit.Heroes[f.Id]) and folders[f.Region] and folders[f.Region]:FindFirstChild("Greybox_" .. f.Id)
				if model then
					if aqueductArt(f, model, template) then art += 1 else grey += 1 end
				end
			end
			print(string.format("[MapGreybox] aqueduct art: %d fixes built, %d left grey", art, grey))
		end)
	end
	return built
end

return MapGreyboxBuild

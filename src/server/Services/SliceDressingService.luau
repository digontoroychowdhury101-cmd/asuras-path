--!strict
-- ModuleScript: ServerScriptService/AsurasPath/Services/SliceDressingService
-- Open-world issue 12 slice (Gateway Glade -> Bell Terrace). Raises Map_Overworld/SliceDressing from SliceDressing.build():
--   SliceDressing/Cells/Cell_<i>_<j>   one Model per 128-stud terrain tile, built once the tiles it needs are written.
--   SliceDressing/Landmarks/<Id>        the pavilion and the broken tower, one Persistent Model each.
-- Streaming: a cell is ModelStreamingMode.Atomic. A cell holds at most a few hundred parts, so loading it whole costs little,
-- and Default (per-part) streaming would show a crown without its trunk or half a gate. The two landmarks are Persistent: the
-- pavilion has to read at 1000 studs (StreamingTargetRadius is 1024) and each is only a handful of parts.
-- Readiness: OverworldService.WaitReady("Glade") first (the glade tiles), then per cell the tile keys in OverworldTerrain.Manifest
-- (a cell key is the terrain tile key because Cell = tile = 128). Cells are built nearest the glade first, one per frame.
-- Geometry: PLACEHOLDER parts sized from the kit manifest. makePiece is the one place that maps piece name -> Instance; it clones
-- ServerStorage/SliceKit/<Piece> (a Model of the imported MeshParts, pivot at the foot centre) when one exists and otherwise builds
-- the placeholder. Resolution order: SliceKit template, else the slice kit REGISTRY by name (Slice.Registry, from assets/SLICE_KIT_UPLOADED.json:
-- one MeshPart per sub-mesh cloned from the piece's uploaded model (InsertService:LoadAsset, cached), foot-centre pivot), else a registered fit from
-- Slice.Assets (ServerStorage clone), else the placeholder. Ids are never written here.
-- Ground: a raycast down onto Terrain (written voxels sit about 2 studs above Overworld.heightAt), falling back to heightAt + 2.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath")
local Overworld = require(Shared.Shared.Overworld) :: any
local Slice = require(Shared.Shared.SliceDressing) :: any
local Landmarks = require(Shared.Shared.LandmarkLayout) :: any
local Terrain = require(script.Parent:WaitForChild("OverworldTerrain") :: ModuleScript) :: any
local OverworldWorld = require(script.Parent:WaitForChild("OverworldService") :: ModuleScript) :: any

local SliceDressingService = {}
local rgb, vector, frameAt = Color3.fromRGB, Vector3.new, CFrame.new
local rotate, create, cylinder = CFrame.Angles, Instance.new, Enum.PartType.Cylinder

local VOXEL_LIFT = 2 -- written terrain voxels surface this far above heightAt (Overworld.luau Rings note)
local POLL = 1 -- seconds between passes over the cells still waiting for terrain
local GLADE_WAIT = 120 -- seconds to wait for Ready("Glade") before building anyway
local FOLIAGE_TAG = "AsuraFoliageShadow" -- LandscapeBudget turns these parts' shadows off beyond AsuraShadowDistance
local KIT_FOLDER = "SliceKit"

local running = false
local root: Folder? = nil
local stats = { GiantSkipped = 0, Cells = 0, Built = 0, MeshParts = 0, PlaceholderParts = 0, Real = 0, Seconds = 0, Failed = 0 }

-- Replaceable for tests (and for a Studio capture that wants flat ground): (x, z, heightAt) -> surface Y.
SliceDressingService.Ground = nil :: ((number, number, number) -> number)?
-- Replaceable for tests: the slice kit registry (default Slice.Registry) and the model loader (assetId) -> Model? (default InsertService:LoadAsset).
SliceDressingService.Registry = nil :: any
SliceDressingService.LoadModel = nil :: ((string) -> Instance?)?
-- Replaceable for tests: cooks a template MeshPart's collision in place, (part, fidelity) -> () (default: AssetService builds the mesh at
-- that fidelity and ApplyMesh moves it onto the part, since a running script cannot assign CollisionFidelity).
SliceDressingService.CookCollision = nil :: ((MeshPart, Enum.CollisionFidelity) -> ())?

local function ground(x: number, z: number, surface: number): number
	if SliceDressingService.Ground then
		return SliceDressingService.Ground(x, z, surface)
	end
	-- A sunken basin's rim slope is written after this cell may be built: use its final surface, not a pre-carve raycast (it floated).
	local carved = Landmarks.carvedSurface(x, z, Overworld.heightAt)
	if carved then
		return carved
	end
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { terrain }
		local hit = Workspace:Raycast(Vector3.new(x, surface + 60, z), Vector3.new(0, -120, 0), params)
		if hit then
			return hit.Position.Y
		end
	end
	return surface + VOXEL_LIFT
end

-------------------------------------------------------------------------------------------------
-- Piece -> Instance (the one swap point)
-------------------------------------------------------------------------------------------------

local function newPart(parent: Instance, name: string, size: Vector3, cf: CFrame, sub: any, def: any): Part
	local p = create("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = sub.Collide
	p.CanTouch = false
	p.CanQuery = sub.Collide
	p.CastShadow = def.Size[2] > 5 -- ferns and grass are too small to shade anything
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = (Enum.Material :: any)[sub.Material]
	p.Color = rgb(sub.Color[1], sub.Color[2], sub.Color[3])
	p.Size = size
	p.CFrame = cf
	p:SetAttribute("SliceSub", sub.Name)
	if sub.Lod then
		p:SetAttribute("LodDetail", true) -- the client may drop these beyond ~150 studs (manifest "lod")
	end
	if sub.Name:find("Leaves", 1, true) or sub.Name == "Fronds" or sub.Name == "Blades" then
		CollectionService:AddTag(p, FOLIAGE_TAG)
		p:SetAttribute("AsuraShadowDistance", 120)
	end
	p.Parent = parent
	return p
end

-- Placeholder geometry: one box per entry of each sub-mesh's B list (fractions of the footprint and height), or step blocks.
local function placeholder(pl: any, frame: CFrame, def: any): Instance
	local X, Y, Z = def.Size[1] * pl.Scale, def.Size[2] * pl.Scale, def.Size[3] * pl.Scale
	local made: { Part } = {}
	local holder = Instance.new("Model")
	for _, sub in def.Subs do
		local name = pl.Piece .. "__" .. sub.Name
		if sub.Shape == "Steps" then
			for i = 0, sub.Steps - 1 do
				local h = sub.Rise * (i + 1) * pl.Scale
				local z = Z / 2 - sub.Tread * pl.Scale * (i + 0.5) -- the low step is at +Z, the stair climbs toward -Z
				table.insert(made, newPart(holder, name, Vector3.new(sub.Width * pl.Scale, h, sub.Tread * pl.Scale), frame * CFrame.new(0, h / 2, z), sub, def))
			end
		else
			for _, b in sub.B do
				local h = (b[4] - b[3]) * Y
				local cf = frame * CFrame.new(b[1] * X, (b[3] + b[4]) / 2 * Y, b[2] * Z)
				if sub.Shape == "Cylinder" then
					table.insert(made, newPart(holder, name, vector(h, b[5] * X, b[6] * Z), cf * CFrame.Angles(0, 0, math.rad(90)), sub, def))
					made[#made].Shape = cylinder
				elseif sub.Shape == "CylinderX" then -- a log: the cylinder's own axis is X, no rotation
					table.insert(made, newPart(holder, name, Vector3.new(b[5] * X, h, b[6] * Z), cf, sub, def))
					made[#made].Shape = Enum.PartType.Cylinder
				else
					table.insert(made, newPart(holder, name, Vector3.new(b[5] * X, h, b[6] * Z), cf, sub, def))
				end
			end
		end
	end
	if #made == 1 then -- a single block needs no Model: fewer instances for grass, ferns, walls
		local only = made[1]
		only.Parent = nil
		holder:Destroy()
		return only
	end
	return holder
end

local function kitTemplate(piece: string): Model?
	local ok, storage = pcall(function() return game:GetService("ServerStorage") end)
	local kit = if ok and storage then storage:FindFirstChild(KIT_FOLDER) else nil
	local template = if kit then kit:FindFirstChild(piece) else nil
	if template and template:IsA("Model") then
		return template
	end
	return nil
end

-- Real meshes ------------------------------------------------------------------------------------

local meshCache: { [string]: Instance | boolean } = {} -- sub key -> MeshPart template (false = could not be made)

local function tagSub(p: BasePart, subName: string, lod: boolean, def: any, structure: boolean)
	p.Anchored = true
	p.CanCollide = structure and not lod
	p.CanTouch = false
	p.CanQuery = p.CanCollide
	p.CastShadow = def.Size[2] > 5 -- small scatter casts none
	p:SetAttribute("SliceSub", subName)
	if lod then
		p:SetAttribute("LodDetail", true) -- the client drops these beyond ~150 studs
	end
	if subName:find("Leaves", 1, true) or subName == "Fronds" or subName == "Blades" then
		CollectionService:AddTag(p, FOLIAGE_TAG)
		p:SetAttribute("AsuraShadowDistance", 120)
	end
end

-- Models come from InsertService:LoadAsset (server only). SurfaceAppearance maps and MeshId are not writable from game scripts, so the
-- template is a clone of the uploaded model's own MeshPart, which already carries its SurfaceAppearance. One load per asset, never per placement.
local modelCache: { [string]: Instance | boolean } = {} -- "rbxassetid://N" -> loaded Model (never parented anywhere; false = load failed, warned once)

local function loadModel(assetId: string): Instance?
	local hit = modelCache[assetId]
	if hit ~= nil then
		return if hit == false then nil else hit :: Instance
	end
	local model: Instance? = nil
	if SliceDressingService.LoadModel then
		model = SliceDressingService.LoadModel(assetId)
	else
		local ok, res = pcall(function()
			return (game:GetService("InsertService") :: any):LoadAsset(tonumber(string.match(assetId, "%d+")) :: number)
		end)
		if ok then
			model = res
		else
			warn(string.format("[SliceDressing] model %s not loaded: %s", assetId, tostring(res)))
		end
	end
	modelCache[assetId] = model or false
	return model
end

local function meshNumber(id: any): string?
	return if type(id) == "string" then string.match(id, "%d+") else nil
end

-- The default collision cook (Slice.PreciseCollision). ApplyMesh takes the cooked part's geometry and collision, so the template's Size
-- and TextureContent are put back after it; its SurfaceAppearance child stays.
local function cookCollision(part: MeshPart, fidelity: Enum.CollisionFidelity)
	if SliceDressingService.CookCollision then
		SliceDressingService.CookCollision(part, fidelity)
		return
	end
	local cooked = (game:GetService("AssetService") :: any):CreateMeshPartAsync(Content.fromUri(part.MeshId), {
		CollisionFidelity = fidelity,
		RenderFidelity = part.RenderFidelity,
		FluidFidelity = part.FluidFidelity,
	})
	local size, texture = part.Size, part.TextureContent
	part:ApplyMesh(cooked)
	part.Size, part.TextureContent = size, texture
	cooked:Destroy()
end

-- Lamp heads of merged lanterns (one MeshPart, no __Glow sub): the glass centre in studs from the mesh centre, one light per head.
-- The Ossuary tower's Glow_Lanterns sub holds six court-face niche lanterns and the stair's; only the pair flanking the porch is lit,
-- marked LanternEarly so it reads warm from dusk as the tower's focal point (LANDMARK-BUILD-SPEC composition rule; Studio 6d found the
-- tower cold at dusk). Each head is the niche lantern's centre (glTF x +-26, y 8.7) 1 stud out from the court face (z 72.4), taken
-- from the sub's bounding-box centre (0, 132.99, 34.0) with x and z negated as the import does.
local LAMP_HEADS: { [string]: { Vector3 } } = {
	Frost_Lantern_One__Stone = { Vector3.new(0, 2.93, -0.1) },
	Frost_OssuaryBellTower__Glow_Lanterns = { Vector3.new(26, -124.29, -39.4), Vector3.new(-26, -124.29, -39.4) },
}
local EARLY_LAMPS: { [string]: boolean } = { Frost_OssuaryBellTower__Glow_Lanterns = true }
-- Studio 6e: the lit pair warmed the porch but did not read from the arch at 770 studs; a light's pool is too small that far off.
-- Each focal head also carries a glow sprite that ignores scene light. Its size is studs plus a pixel floor, so it is a soft halo
-- round the lantern up close and still a warm point of GLOW_PX at the arch. Off and tagged; OverworldAmbience shows it with the light.
local GLOW_TAG, GLOW_SPRITE = "AsuraLanternGlow", "rbxassetid://84933589518173" -- OverworldAmbience.Glow
local GLOW_STUDS, GLOW_PX = 10, 12 -- Studio 10 Dec: 7 and 8 read only faintly from the arch at 731 studs

-- One template MeshPart per registry sub-mesh, cached: the loaded model's MeshPart whose MeshId matches, else the one named like the sub-mesh.
local function meshTemplate(key: string, entry: any): Instance?
	local hit = meshCache[key]
	if hit ~= nil then
		return if hit == false then nil else hit :: Instance
	end
	local tpl: Instance? = nil
	local model = if type(entry.Asset) == "string" then loadModel(entry.Asset) else nil
	if model then
		local want, byName = meshNumber(entry.MeshId), nil
		for _, d in model:GetDescendants() do
			if d:IsA("MeshPart") then
				if want and meshNumber((d :: any).MeshId) == want then
					tpl = d
					break
				elseif (d.Name == key or d.Name == string.match(key, "__(.+)$")) and not byName then
					byName = d
				end
			end
		end
		if not key:match("^Ancient_Giant_") then tpl = tpl or byName end
	end
	-- Re-toned maps (win-74): a registry ColorMap the uploaded model does not carry ships as a build-time finish (ServerStorage.AsuraForestFinish,
	-- child named by the image id) that replaces the model's own, since a running server cannot write SurfaceAppearance maps.
	local lib = SliceDressingService.Finish or game:GetService("ServerStorage"):FindFirstChild("AsuraForestFinish")
	local colour = meshNumber(entry.ColorMap)
	local finish = if tpl and lib and colour then lib:FindFirstChild(colour) else nil
	if tpl and finish then
		tpl = tpl:Clone()
		for _, c in tpl:GetChildren() do
			if c:IsA("SurfaceAppearance") then c:Destroy() end
		end
		finish:Clone().Parent = tpl
	end
	-- win-80: a lantern's glow sub carries the lantern light (warm pool on the path after dusk). Off and tagged here; the client
	-- (OverworldAmbience) switches the tagged lights by the hour. Shadowless, so a row of lanterns stays cheap. A clone, never the loaded model.
	if tpl and string.match(key, "__Glow$") then
		if tpl.Parent ~= nil then tpl = tpl:Clone() end
		local light = Instance.new("PointLight")
		light.Name, light.Color, light.Range, light.Brightness = "LanternLight", Color3.fromRGB(255, 172, 92), 20, 1.6
		light.Shadows, light.Enabled = false, false
		light.Parent = tpl
		CollectionService:AddTag(light, "AsuraLanternLight")
	end
	-- ROUTE_STUDY 7.1: a lantern merged into one MeshPart (Snowfields' MeshParts budget) has no __Glow sub, so the same light hangs
	-- on an attachment at its glass, given in studs from the mesh centre (frost_lantern_one.py's report.json, glass_centre).
	local lamps = if tpl then LAMP_HEADS[key] else nil
	if tpl and lamps then
		if tpl.Parent ~= nil then tpl = tpl:Clone() end
		for i, lamp in lamps do
			local head = Instance.new("Attachment")
			head.Name, head.Position = if i == 1 then "LampHead" else "LampHead" .. i, lamp
			head.Parent = tpl
			local light = Instance.new("PointLight")
			light.Name, light.Color, light.Range, light.Brightness = "LanternLight", Color3.fromRGB(255, 172, 92), 20, 1.6
			light.Shadows, light.Enabled = false, false
			if EARLY_LAMPS[key] then light:SetAttribute("LanternEarly", true) end
			light.Parent = head
			CollectionService:AddTag(light, "AsuraLanternLight")
			if EARLY_LAMPS[key] then
				local glow = Instance.new("BillboardGui")
				glow.Name, glow.Size, glow.LightInfluence, glow.Brightness = "LanternGlow", UDim2.new(GLOW_STUDS, GLOW_PX, GLOW_STUDS, GLOW_PX), 0, 2
				glow.AlwaysOnTop, glow.Enabled = false, false
				glow:SetAttribute("LanternEarly", true)
				local image = Instance.new("ImageLabel")
				image.Name, image.Size, image.BackgroundTransparency, image.Image = "Glow", UDim2.fromScale(1, 1), 1, GLOW_SPRITE
				image.ImageColor3, image.ImageTransparency = Color3.fromRGB(255, 172, 92), 1
				image.Parent = glow
				glow.Parent = head
				CollectionService:AddTag(glow, GLOW_TAG)
			end
		end
	end
	-- win-86 bioluminescence: mushroom caps breathe teal glowing spores after dusk. A faked glow (no light, research budget);
	-- off and tagged here, OverworldAmbience lights the ones near the camera at night.
	if tpl and string.match(key, "^Mushroom_.+__Caps$") then
		if tpl.Parent ~= nil then tpl = tpl:Clone() end
		local e = Instance.new("ParticleEmitter")
		e.Name, e.Texture, e.Enabled = "GlowSpores", "rbxassetid://84933589518173", false -- OverworldAmbience.Glow sprite
		e.Color = ColorSequence.new(Color3.fromRGB(90, 255, 200), Color3.fromRGB(120, 190, 255))
		-- A soft halo that swells over the caps and drifts up as spores (~20 live per cluster; only clusters near the camera run).
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 2.4), NumberSequenceKeypoint.new(0.7, 1.2), NumberSequenceKeypoint.new(1, 0) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 1) })
		e.LightEmission, e.LightInfluence, e.Brightness = 1, 0, 5
		e.Rate, e.Lifetime, e.Speed = 6, NumberRange.new(2.5, 4), NumberRange.new(0.1, 0.3)
		e.SpreadAngle, e.Acceleration, e.Drag = Vector2.new(35, 35), Vector3.new(0, 0.3, 0), 0.4
		e.Parent = tpl
		CollectionService:AddTag(e, "AsuraGlowCap")
	end
	-- win-132: the Colossal Sword's edge inlay (Sword_EdgeGlow, a sub with no maps) turns steady Neon after dusk. The import drops the
	-- GLB's silver factors (it arrives as grey Plastic), so its day look is set here: dull silver Metal, the generator's base colour.
	-- Tagged with that look; OverworldAmbience switches each tagged part once at dusk and once at dawn, never pulsed. A map-less
	-- SurfaceAppearance would hide the Neon, so the clone drops one. A clone, never the loaded model.
	if tpl and string.match(key, "__Sword_EdgeGlow$") then
		if tpl.Parent ~= nil then tpl = tpl:Clone() end
		local part = tpl :: any
		if part:IsA("BasePart") then
			local look = part:FindFirstChildOfClass("SurfaceAppearance")
			if look then look:Destroy() end
			part.Material, part.Color = Enum.Material.Metal, Color3.fromRGB(148, 153, 156)
			part:SetAttribute("DayMaterial", part.Material.Name)
			part:SetAttribute("DayColor", part.Color)
			CollectionService:AddTag(part, "AsuraNightNeon")
		end
	end
	-- win-132 Play check: a sub players walk down into (Slice.PreciseCollision) would keep its upload's Default collision, which lids the
	-- Qasr cistern's pool at rim height. It is cooked once with PreciseConvexDecomposition, on a clone (never the loaded model). If the
	-- cook fails, the upload's collision stays and one warning says so; the result is cached either way, so it is never retried per row.
	local precise = Enum.CollisionFidelity.PreciseConvexDecomposition
	if tpl and Slice.PreciseCollision and Slice.PreciseCollision[key] and tpl:IsA("MeshPart") and (tpl :: MeshPart).CollisionFidelity ~= precise then
		local copy = (if tpl.Parent ~= nil then tpl:Clone() else tpl) :: MeshPart
		local ok, err = pcall(cookCollision, copy, precise)
		if ok then
			tpl = copy
		else
			warn(string.format("[SliceDressing] %s keeps its imported collision: %s", key, tostring(err)))
			if copy ~= tpl then copy:Destroy() end
		end
	end
	meshCache[key] = tpl or false
	return tpl
end

-- Registry-built piece: every sub-mesh must resolve (a half tree is worse than the placeholder). A sub-mesh's centre is registry "center"
-- (foot-centre space, from the importer) or, for a single-sub piece only, Size/2 up.
local function registryPiece(pl: any, frame: CFrame, def: any): Instance?
	local reg: any = SliceDressingService.Registry or Slice.Registry
	local entries = if reg then reg[pl.Piece] else nil
	if type(entries) ~= "table" then
		return nil
	end
	local list = {}
	for _, sb in def.Subs do
		local key = pl.Piece .. "__" .. sb.Name
		local entry = entries[key]
		if type(entry) ~= "table" or type(entry.MeshId) ~= "string" or entry.MeshId == "" then
			return nil
		end
		local c = entry.center
		if c == nil and #def.Subs > 1 then
			return nil
		end
		table.insert(list, { Key = key, Sub = sb, Entry = entry, Center = if c then Vector3.new(c[1], c[2], c[3]) else Vector3.new(0, def.Size[2] / 2, 0) })
	end
	local made: { Instance } = {}
	for _, r in list do
		local tpl = meshTemplate(r.Key, r.Entry)
		if not tpl then
			for _, m in made do m:Destroy() end
			return nil
		end
		local p = tpl:Clone() :: any
		p.Name = r.Key
		p.Size = p.Size * pl.Scale
		p.CFrame = frame * CFrame.new(r.Center * pl.Scale)
		tagSub(p, r.Sub.Name, r.Sub.Lod, def, def.Structure == true)
		table.insert(made, p)
	end
	if #made == 1 then
		return made[1]
	end
	local holder = Instance.new("Model")
	for _, m in made do m.Parent = holder end
	return holder
end

-- Registered-asset fit (Slice.Assets): clone the ServerStorage model, keep the named MeshPart if any, scale to sit inside the piece box.
local function assetPiece(pl: any, frame: CFrame, def: any): Instance?
	local a = Slice.Assets[pl.Piece]
	if not a then
		return nil
	end
	local ok, node = pcall(function() return game:GetService("ServerStorage") end)
	if not ok or not node then
		return nil
	end
	for _, name in string.split(a.Path, "/") do
		node = node:FindFirstChild(name)
		if not node then
			return nil
		end
	end
	local m = Instance.new("Model")
	for _, d in node:GetDescendants() do
		if d:IsA("MeshPart") and (a.Part == nil or d.Name == a.Part) then
			local c = d:Clone()
			c.Parent = m
		end
	end
	if node:IsA("MeshPart") and (a.Part == nil or node.Name == a.Part) then
		node:Clone().Parent = m
	end
	if #m:GetChildren() == 0 then
		m:Destroy()
		return nil
	end
	local _, size = m:GetBoundingBox()
	local S = def.Size
	m:ScaleTo(m:GetScale() * math.min(S[1] / math.max(size.X, 0.01), S[2] / math.max(size.Y, 0.01), S[3] / math.max(size.Z, 0.01)) * pl.Scale)
	local box, fitted = m:GetBoundingBox()
	m:PivotTo(frame * CFrame.new(0, fitted.Y / 2, 0) * box:ToObjectSpace(m:GetPivot())) -- bounding-box foot centre onto the frame
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			tagSub(d, "Asset", false, def, def.Structure == true)
		end
	end
	return m
end

-- baseY is the ground at the placement's foot; the piece sinks by its Sink so slopes show no gap.
local function finishPart(p: any, pl: any)
	local sub = p:GetAttribute("SliceSub") or p.Name:match("__(.+)$") or p.Name
	if pl.CastShadow ~= nil then p.CastShadow = pl.CastShadow end
	if pl.Class == "Giant" then
		if Slice.StartShadows[sub] == false then p.CastShadow = false end
	elseif pl.Class == "Tree" and pl.CastShadow ~= nil and p:IsA("MeshPart") then -- the start set's small trees only
		local tint = if sub:find("Bark") then rgb(150, 142, 132)
			elseif sub:find("Leaves") or sub:find("Needles") or sub:find("Crown") then rgb(112, 126, 104) else nil
		local surface = p:FindFirstChildOfClass("SurfaceAppearance")
		if surface and tint then pcall(function() surface.Color = tint end) end
	elseif (pl.Class == "Shrub" or pl.Class == "Sapling") and p:IsA("MeshPart") and sub:find("Leaves") then
		-- the pale leaf map glowed against the forest shade (16 Dec take): down to the ferns' range
		local surface = p:FindFirstChildOfClass("SurfaceAppearance")
		if surface then pcall(function() surface.Color = rgb(104, 118, 96) end) end
	end
end

local function makePiece(pl: any, baseY: number): Instance?
	local def = Slice.Pieces[pl.Piece]
	local frame = frameAt(pl.X, baseY - pl.Sink * pl.Scale, pl.Z) * rotate(0, math.rad(pl.Yaw), 0) * rotate(math.rad(pl.Tilt or 0), 0, 0) -- start-grove trees lean up to 5 degrees about their foot
	local template = kitTemplate(pl.Piece)
	local inst: Instance
	if template then
		local m = template:Clone()
		if pl.Scale ~= 1 then
			m:ScaleTo(pl.Scale)
		end
		m:PivotTo(frame)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				if def.Structure ~= true then
					d.CanCollide = false
				end
			end
		end
		inst = m
		m:SetAttribute("SliceReal", true)
	else
		local real = registryPiece(pl, frame, def)
		if not real and def.Giant then return nil end
		real = real or assetPiece(pl, frame, def)
		inst = real or placeholder(pl, frame, def)
		if real then inst:SetAttribute("SliceReal", true) end
	end
	-- every placement: shadows where the plan sets them, leaf tints by class (the shrub tint missed shrubs with no shadow flag, 16 Dec)
	if inst:IsA("BasePart") then finishPart(inst, pl) end
	for _, part in inst:GetDescendants() do
		if part:IsA("BasePart") then finishPart(part, pl) end
	end
	if def.Giant then
		local trunk = create("Part")
		trunk.Name = "TrunkCollider"
		trunk.Shape = cylinder
		trunk.Size = vector(40, 26, 26) * pl.Scale
		trunk.CFrame = frame * frameAt(0, 20 * pl.Scale, 0) * rotate(0, 0, math.pi / 2)
		trunk.Anchored, trunk.CanCollide, trunk.CanQuery = true, true, true
		trunk.CanTouch, trunk.CastShadow, trunk.Transparency = false, false, 1
		trunk.Parent = inst
	end
	inst.Name = pl.Id
	inst:SetAttribute("SlicePiece", pl.Piece)
	inst:SetAttribute("SliceClass", pl.Class)
	return inst
end

-------------------------------------------------------------------------------------------------
-- Cells
-------------------------------------------------------------------------------------------------

local function countParts(inst: Instance): number
	local n = if inst:IsA("BasePart") then 1 else 0
	for _, d in inst:GetDescendants() do
		n += if d:IsA("BasePart") then 1 else 0
	end
	return n
end

-- Builds one cell: plants and ordinary structures into Cell_<i>_<j> (Atomic), landmarks into their own Persistent Models.
-- Returns the placeholder part count. cells / landmarks are the two folders.
local function buildCell(key: string, cell: any, cells: Instance, landmarks: Instance): number
	local model = Instance.new("Model")
	model.Name = "Cell_" .. (string.gsub(key, ",", "_"))
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("Cell", key)
	local parts, placed = 0, 0
	for _, pl in cell.Placements do
		local y = ground(pl.GX, pl.GZ, pl.Y)
		local inst = makePiece(pl, y)
		if not inst then
			stats.GiantSkipped += 1
			continue
		end
		placed += 1
		parts += if inst:GetAttribute("SliceReal") then 0 else countParts(inst) -- placeholders only; real MeshParts are counted below
		if inst:GetAttribute("SliceReal") then stats.Real += countParts(inst) - (if pl.Class == "Giant" then 1 else 0) end
		if pl.Landmark then
			local holder = if inst:IsA("Model") then inst else Instance.new("Model")
			if holder ~= inst then
				inst.Parent = holder
				holder.Name = pl.Id
			end
			holder.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
			holder.Parent = landmarks
		else
			inst.Parent = model
		end
	end
	model:SetAttribute("Placements", placed)
	model:SetAttribute("Parts", parts)
	model.Parent = cells
	return parts
end

local function ready(cell: any): boolean
	for key in cell.Needs do
		if not Terrain.Manifest[key] then
			return false
		end
	end
	return true
end

local function run()
	local t0 = os.clock()
	local map = Workspace:WaitForChild(Overworld.Root, 60)
	if not map or not running then
		return
	end
	local kit = {}
	for _, entry in Slice.Scatter.Giant.Pieces do
		local name = entry[1]
		kit[name] = kitTemplate(name) or (SliceDressingService.Registry or Slice.Registry)[name]
	end
	local result = Slice.build(false, if next(kit) then kit else nil)
	stats.GiantSkipped = result.GiantSkipped
	local folder = Instance.new("Folder")
	folder.Name = "SliceDressing"
	folder:SetAttribute("AsuraRegion", "Forest")
	local cells, landmarks = Instance.new("Folder"), Instance.new("Folder")
	cells.Name, landmarks.Name = "Cells", "Landmarks"
	cells.Parent, landmarks.Parent = folder, folder
	folder.Parent = map
	root = folder
	stats.MeshParts, stats.PlaceholderParts, stats.Real = 0, 0, 0

	local glade = Overworld.Altars[Overworld.Gateway].Placement
	local pending: { string } = {}
	for key in result.Cells do
		table.insert(pending, key)
	end
	local function distance(key: string): number
		local p = result.Cells[key].Placements[1]
		return (p.X - glade.X) ^ 2 + (p.Z - glade.Z) ^ 2
	end
	table.sort(pending, function(a: string, b: string): boolean
		local da, db = distance(a), distance(b)
		if da == db then return a < b end
		return da < db
	end)
	stats.Cells = #pending
	folder:SetAttribute("Cells", #pending)

	if not OverworldWorld.WaitReady(GLADE_WAIT, "Glade") then
		warn("[SliceDressing] Ready(\"Glade\") not reached; building cells as their tiles appear.")
	end
	while running and #pending > 0 do
		local waiting: { string } = {}
		local built = 0
		for _, key in pending do
			local cell = result.Cells[key]
			if ready(cell) then
				local ok, parts = pcall(buildCell, key, cell, cells, landmarks)
				if ok then
					stats.Built += 1
					stats.PlaceholderParts += parts :: any
					for _, pl in cell.Placements do
						stats.MeshParts += Slice.Pieces[pl.Piece].MeshParts
					end
				else
					stats.Failed += 1
					warn(string.format("[SliceDressing] cell %s skipped: %s", key, tostring(parts)))
				end
				built += 1
				folder:SetAttribute("CellsBuilt", stats.Built)
				task.wait() -- one cell per frame
				if not running then
					return
				end
			else
				table.insert(waiting, key)
			end
		end
		pending = waiting
		if #pending > 0 then
			if built == 0 and OverworldWorld.Ready("All") then
				warn(string.format("[SliceDressing] %d cells never saw their terrain tiles written; left unbuilt.", #pending))
				break
			end
			task.wait(POLL)
		end
	end
	stats.Seconds = os.clock() - t0
	folder:SetAttribute("Parts", stats.PlaceholderParts)
	folder:SetAttribute("MeshParts", stats.MeshParts)
	print(string.format("[SliceDressing] %d/%d cells, %d placeholder parts (%d kit MeshParts when swapped), %.1f s.", stats.Built, stats.Cells, stats.PlaceholderParts, stats.MeshParts, stats.Seconds))
end

-------------------------------------------------------------------------------------------------
-- Lifecycle
-------------------------------------------------------------------------------------------------

-- Start after OverworldService.Start() (Map_Overworld and the terrain generator exist). Inactive overworld: does nothing.
function SliceDressingService.Start()
	if not Overworld.Active then
		return
	end
	assert(not running, "SliceDressingService already started")
	running = true
	task.spawn(run)
end

function SliceDressingService.Stats(): any
	return { GiantSkipped = stats.GiantSkipped, Cells = stats.Cells, Built = stats.Built, Failed = stats.Failed, MeshParts = stats.MeshParts, PlaceholderParts = stats.PlaceholderParts, Real = stats.Real,
		Seconds = stats.Seconds, Budget = Slice.Budget }
end

function SliceDressingService.Destroy()
	running = false
	if root then
		root:Destroy()
		root = nil
	end
	stats = { GiantSkipped = 0, Cells = 0, Built = 0, MeshParts = 0, PlaceholderParts = 0, Real = 0, Seconds = 0, Failed = 0 }
	meshCache = {}
	modelCache = {}
end

-- Exposed for tools/test_slice_dressing.luau.
SliceDressingService.Build = { Piece = makePiece, Cell = buildCell }
-- Shared with BiomeDressingService (win-75): the one runtime-safe template path (cached LoadAsset clone + finish library).
SliceDressingService.Template = meshTemplate

return SliceDressingService

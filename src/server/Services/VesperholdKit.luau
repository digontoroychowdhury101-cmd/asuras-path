--!strict
-- Vesperhold's registry references uploaded models. Their imported MeshParts own
-- mesh and PBR maps; collision is set per sub role here (see CORE below). Structural decks retain their simple
-- collision. An unavailable or incomplete visual piece falls back as a unit.
local Kit = {}
Kit.Registry = nil :: any
Kit.LandmarkRegistry = nil :: any -- open-world landmark pieces (LandmarkKitRegistry) load through the same placement rules
Kit.LoadModel = nil :: ((string) -> Instance?)?
Kit.MaxLights = 80

local DECOR = { Twigs = true, Banner = true, Rope = true, Wax = true, Candle = true, Flame = true, Staff = true,
	Sword = true, Tracery = true, Crockets = true, Frost = true, Glass = true, Water = true, Bone = true, Chain = true }
-- Collision fidelity by sub role (creator's import rules): cores Hull (PreciseConvexDecomposition only when opts.Walkable), everything
-- else that collides is a thin solid: Box. Decorative roles never collide.
local CORE = { Stone = true, Plinth = true, Bark = true }
local SOLID_GROUPS = { Statue = true, Pedestal = true, Tree = true, Grave = true }
local PRIMARY = { "Stone", "Robe", "Body", "Bark", "Plinth", "Iron", "Water", "Banner", "Figure", "FigureSmooth" }
local CRIMSON, AMBER, FLAME = Color3.fromRGB(150, 26, 38), Color3.fromRGB(224, 142, 62), Color3.fromRGB(255, 138, 52)

type Sub = { Key: string, Source: MeshPart, Frame: CFrame, HasCenter: boolean, Role: string, Colour: string? }
-- Fidelity: per-role collision that replaces the group rules (a role it does not list never collides).
type Options = { Group: string?, Walkable: boolean?, Seed: number?, Offset: CFrame?, Fidelity: { [string]: Enum.CollisionFidelity }?, Omit: { string }?, Tint: { [string]: Color3 }? }
local models: { [string]: Instance | boolean } = {}
local templates: { [string]: {Sub} | boolean } = {}
local collisionTemplates: { [MeshPart]: { [Enum.CollisionFidelity]: MeshPart | boolean } } = {}
local lamps: { [PointLight]: boolean } = {}
-- Requests already under way (asset -> threads waiting on it; source -> fidelity -> threads): a second caller waits for the
-- first instead of repeating the load or the cook.
local loading: { [string]: { thread } } = {}
local cooking: { [MeshPart]: { [Enum.CollisionFidelity]: { thread } } } = {}

-- Request slots (win-133, Bellwood load time): at most LoadSlots InsertService:LoadAsset and CookSlots
-- AssetService:CreateMeshPartAsync calls run at once. Every caller shares them, served in request order, so the build that asks
-- first is served first.
Kit.LoadSlots, Kit.CookSlots = 8, 4
type Gate = { Busy: number, Queue: { thread } }
local loadGate: Gate = { Busy = 0, Queue = {} }
local cookGate: Gate = { Busy = 0, Queue = {} }
local function acquire(gate: Gate, slots: number)
	if gate.Busy < slots then
		gate.Busy += 1
		return
	end
	table.insert(gate.Queue, coroutine.running())
	coroutine.yield() -- release() hands its slot straight to this thread
end
local function release(gate: Gate)
	local nextThread = table.remove(gate.Queue, 1)
	if nextThread then
		task.spawn(nextThread)
	else
		gate.Busy -= 1
	end
end

local function registry(): any
	if Kit.Registry == nil then
		local shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath"):WaitForChild("Shared")
		Kit.Registry = require(shared:WaitForChild("VesperholdKitRegistry") :: ModuleScript)
	end
	return Kit.Registry
end

-- Landmark pieces, plus the region kits a landmark dresses with (mac-102: the Bellwood lake scatter reuses uploaded rocks, reeds,
-- logs and a hull). First module wins; a missing module is skipped.
Kit.LandmarkModules = { "LandmarkKitRegistry", "BellwoodKitRegistry", "SliceKitRegistry", "SaltreachKitRegistry", "BellwoodExtKitRegistry" }
function Kit.landmarks(): any
	if Kit.LandmarkRegistry == nil then
		local merged = {}
		local found, shared = pcall(function()
			return game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath"):WaitForChild("Shared")
		end)
		for _, name in if found then Kit.LandmarkModules else {} do
			local ok, reg = pcall(function() return require(shared:FindFirstChild(name) :: ModuleScript) end)
			if ok and type(reg) == "table" then
				for piece, subs in reg do
					if merged[piece] == nil then merged[piece] = subs end
				end
			end
		end
		Kit.LandmarkRegistry = merged
	end
	return Kit.LandmarkRegistry
end

local function loadModel(asset: string): Instance?
	local hit = models[asset]
	if hit ~= nil then return if hit == false then nil else hit :: Instance end
	local waiting = loading[asset]
	if waiting then
		table.insert(waiting, coroutine.running())
		coroutine.yield() -- the loading caller resumes this thread once the asset is in models
		local done = models[asset]
		return if done then done :: Instance else nil
	end
	local waiters: { thread } = {}
	loading[asset] = waiters
	acquire(loadGate, Kit.LoadSlots)
	local ok, result = pcall(function()
		local loader = Kit.LoadModel
		if loader then return loader(asset) end
		local id = string.match(asset, "^rbxassetid://(%d+)$")
		if not id then return nil end
		return game:GetService("InsertService"):LoadAsset(tonumber(id) :: number)
	end)
	release(loadGate)
	local model = if ok and result and result:IsA("Model") then result else nil
	if not model then warn("[VesperholdKit] Could not load " .. asset .. ". Keeping the authored stand-in.") end
	models[asset] = model or false
	if loading[asset] == waiters then loading[asset] = nil end
	for _, thread in waiters do task.spawn(thread) end
	return model
end

-- Multiple nodes can share an uploaded mesh id. Prefer the named node, then a
-- unique id match. Identical mesh ids alone cannot identify two different poses.
local function findMesh(nodes: {Instance}, key: string, meshId: string): MeshPart?
	local stem = string.match(key,"__(.+)$")
	local only: MeshPart? = nil
	local count = 0
	for _,node in nodes do
		if node:IsA("MeshPart") and node.MeshId == meshId then
			if node.Name == key or node.Name == stem then return node end
			only, count = node, count+1
		end
	end
	return if count==1 then only else nil
end

local function extent(frame: CFrame, half: Vector3): Vector3
	return frame.RightVector:Abs()*half.X + frame.UpVector:Abs()*half.Y + frame.ZVector:Abs()*half.Z
end

local function readTemplate(piece: string): {Sub}?
	local entries = registry()[piece] or Kit.landmarks()[piece]
	if type(entries) ~= "table" then return nil end
	local _,first = next(entries)
	if type(first) ~= "table" or type(first.Asset) ~= "string" then return nil end
	-- A piece over the 20 MB upload limit ships as several model assets; then every sub needs a foot-space center.
	local multi = false
	for _,e in entries do
		if type(e) ~= "table" or type(e.Asset) ~= "string" then return nil end
		if e.Asset ~= first.Asset then multi = true end
	end
	local roots: {[string]: {pivot: CFrame, nodes: {Instance}}} = {}
	local function rootOf(asset: string)
		if roots[asset] then return roots[asset] end
		local wrapper = loadModel(asset)
		if not wrapper then return nil end
		local named = wrapper:FindFirstChild(piece,true)
		local root = if named and named:IsA("Model") then named else wrapper :: Model
		roots[asset] = {pivot = root:GetPivot(), nodes = root:GetDescendants()}
		return roots[asset]
	end
	local list: {Sub} = {}
	local used: {[MeshPart]: boolean} = {}
	local lo = Vector3.new(math.huge,math.huge,math.huge)
	local hi = -lo
	for key,e in entries do
		if type(key) ~= "string" or type(e.MeshId) ~= "string" or (multi and e.center == nil) then return nil end
		local r = rootOf(e.Asset)
		if not r then return nil end
		local pivot = r.pivot
		local src = findMesh(r.nodes,key,e.MeshId)
		if not src or not src.Archivable or used[src] then return nil end
		used[src] = true
		local rel = pivot:ToObjectSpace(src.CFrame)
		local half = extent(rel,src.Size*0.5)
		lo = lo:Min(rel.Position-half)
		hi = hi:Max(rel.Position+half)
		local center = e.center
		if center ~= nil then
			if type(center) ~= "table" or #center ~= 3 then return nil end
			for _,v in center do if type(v) ~= "number" or not math.isfinite(v) then return nil end end
			rel = CFrame.new(center[1],center[2],center[3])*rel.Rotation
		end
		local role = string.gsub(string.match(key,"__(.+)$") or key,"_%d+$","")
		if role == "GlassR" then role = "Glass" end -- crimson glass has the same collision and light role
		table.insert(list,{Key=key,Source=src,Frame=rel,HasCenter=center~=nil,Role=role,Colour=if type(e.ColorMap)=="string" then e.ColorMap else nil})
	end
	-- A model returned by LoadAsset can have a Studio bounding-centre pivot.
	-- Missing explicit foot-space centres come from the whole assembled piece,
	-- preserving relative offsets, even if its wrapper has unrelated children.
	local foot = Vector3.new((lo.X+hi.X)*0.5, lo.Y, (lo.Z+hi.Z)*0.5)
	for _,sub in list do
		if not sub.HasCenter then sub.Frame = sub.Frame-foot end
	end
	table.sort(list,function(a,b) return a.Key < b.Key end)
	return list
end

local function template(piece: string): {Sub}?
	local hit = templates[piece]
	if hit ~= nil then return if hit == false then nil else hit :: {Sub} end
	local result = readTemplate(piece)
	templates[piece] = result or false
	return result
end

function Kit.resolve(piece: string, seed: number?): string?
	if template(piece) then return piece end
	local a, b = template(piece .. "_A") ~= nil, template(piece .. "_B") ~= nil
	if a and b then return piece .. (if (seed or 0)%2 == 0 then "_A" else "_B") end
	return if a then piece .. "_A" elseif b then piece .. "_B" else nil
end

function Kit.has(piece: string): boolean
	return Kit.resolve(piece,0) ~= nil
end

function Kit.Lights(): number
	local count = 0
	for light in lamps do
		if light.Parent then count += 1 else lamps[light] = nil end
	end
	return count
end

local function lightPart(part: MeshPart, role: string, piece: string)
	if role ~= "Glass" and role ~= "Flame" then return end
	local color = if role == "Flame" then FLAME elseif piece:find("Rose",1,true) or piece:find("Portal",1,true) then CRIMSON else AMBER
	part.Material, part.Color = Enum.Material.Neon, color
	if role == "Glass" then
		-- The stained-glass design lives in the ColorMap. A build-time finish (ServerStorage.AsuraVesperholdGlass, written by
		-- tools/assets/build_vesperhold_glass.py) masks emission with that map so the mosaic glows; a running server cannot
		-- set EmissiveMaskContent itself. Without one, drop the imported surface so flat Neon glows instead.
		local library = game:GetService("ServerStorage"):FindFirstChild("AsuraVesperholdGlass")
		local template = library and library:FindFirstChild(part.Name)
		local finish = part:FindFirstChildOfClass("SurfaceAppearance")
		if finish then finish:Destroy() end
		if template and template:IsA("SurfaceAppearance") then
			local glow = template:Clone()
			glow.Name = "SurfaceAppearance"
			glow.Parent = part
		end
	end
	if Kit.Lights() >= Kit.MaxLights then return end
	local light = Instance.new("PointLight")
	light.Color, light.Shadows = color, false
	light.Range, light.Brightness = if role=="Flame" then 9 else 14, if role=="Flame" then 1.4 else 0.8
	light.Parent = part
	lamps[light] = true
end

-- Express anisotropic scale in each mesh's axes. Rotated 90-degree imported
-- pieces swap dimensions. A general rotation under nonuniform scale can shear,
-- which a rigid CFrame and MeshPart.Size cannot represent.
local function scaledFrame(rel: CFrame, scale: Vector3): (CFrame?,Vector3?)
	local x, y, z = rel.RightVector*scale, rel.UpVector*scale, rel.ZVector*scale
	local sx,sy,sz = x.Magnitude,y.Magnitude,z.Magnitude
	x,y,z = x/sx,y/sy,z/sz
	if math.max(math.abs(x:Dot(y)),math.abs(x:Dot(z)),math.abs(y:Dot(z))) > 0.001 then return nil,nil end
	return CFrame.fromMatrix(rel.Position*scale,x,y,z),Vector3.new(sx,sy,sz)
end

local function collisionTemplate(source: MeshPart, fidelity: Enum.CollisionFidelity): MeshPart
	if source.CollisionFidelity == fidelity then return source end
	local variants = collisionTemplates[source]
	if not variants then
		variants = {}
		collisionTemplates[source] = variants
	end
	local hit = variants[fidelity]
	if hit ~= nil then return if hit == false then source else hit :: MeshPart end
	local pending = cooking[source]
	local waiting = pending and pending[fidelity]
	if waiting then
		table.insert(waiting, coroutine.running())
		coroutine.yield() -- the cooking caller resumes this thread once the variant is stored
		local done = variants[fidelity]
		return if done == nil or done == false then source else done :: MeshPart
	end
	local waiters: { thread } = {}
	local inFlight = pending or {}
	cooking[source] = inFlight
	inFlight[fidelity] = waiters

	-- Runtime scripts cannot assign CollisionFidelity. Cook a detached template once,
	-- keeping the imported surface finish and all non-mesh properties on the clone.
	local cooked: MeshPart? = nil
	local variant: MeshPart? = nil
	acquire(cookGate, Kit.CookSlots)
	local ok, err = pcall(function()
		local mesh = game:GetService("AssetService"):CreateMeshPartAsync(Content.fromUri(source.MeshId), {
			CollisionFidelity = fidelity,
			RenderFidelity = source.RenderFidelity,
			FluidFidelity = source.FluidFidelity,
		})
		cooked = mesh
		local copy = source:Clone() :: MeshPart
		variant = copy
		copy:ApplyMesh(mesh)
		copy.TextureContent = source.TextureContent
	end)
	release(cookGate)
	if cooked then cooked:Destroy() end
	if not ok then
		if variant then variant:Destroy() end
		variant = nil
		warn(string.format("[VesperholdKit] Could not cook %s for %s. Using imported collision: %s",
			fidelity.Name, source.Name, tostring(err)))
	end
	variants[fidelity] = variant or false
	if inFlight[fidelity] == waiters then inFlight[fidelity] = nil end
	for _, thread in waiters do task.spawn(thread) end
	return variant or source
end

function Kit.place(piece: string, frame: CFrame, scale: Vector3, opts: Options?): Model?
	if not (math.isfinite(scale.X) and math.isfinite(scale.Y) and math.isfinite(scale.Z))
		or math.min(scale.X,scale.Y,scale.Z) <= 0 then return nil end
	local o = opts or {}
	local name = Kit.resolve(piece,o.Seed)
	if not name then return nil end
	local subs = template(name) :: {Sub}
	local base = frame * (o.Offset or CFrame.identity)
	local solid = SOLID_GROUPS[o.Group or ""] == true
	local model = Instance.new("Model")
	model.Name = piece
	local primary: BasePart? = nil
	local best = math.huge
	for _,sub in subs do
		if o.Omit and table.find(o.Omit,sub.Key) then continue end
		local pose, dimensions = scaledFrame(sub.Frame,scale)
		if not pose or not dimensions then model:Destroy(); return nil end
		local fid = if o.Fidelity then o.Fidelity[sub.Role] else nil
		local collides = if o.Fidelity then fid ~= nil else solid and not DECOR[sub.Role]
		local source = sub.Source
		if collides then
			local fidelity = if fid then fid elseif not CORE[sub.Role] then Enum.CollisionFidelity.Box
				elseif o.Walkable then Enum.CollisionFidelity.PreciseConvexDecomposition else Enum.CollisionFidelity.Hull
			source = collisionTemplate(source, fidelity)
		end
		local part = source:Clone() :: MeshPart?
		if not part then model:Destroy(); return nil end
		-- Only the imported surface finish travels onto these static kit parts.
		for _,child in part:GetChildren() do
			if not child:IsA("SurfaceAppearance") and not child:IsA("Decal") then child:Destroy() end
		end
		-- The 3D importer baked metalness into the colossal temple's stone, which mirrors the black cave sky as black.
		-- A build-time finish (ServerStorage.AsuraStoneFinish, child named by ColorMap id, tools/assets/build_stone_finish.py)
		-- carries the same maps without it; a running server cannot clear MetalnessMap itself, nor read the maps, so the key is the
		-- registry's ColorMap.
		local surface = part:FindFirstChildOfClass("SurfaceAppearance")
		local stones = surface and sub.Colour and game:GetService("ServerStorage"):FindFirstChild("AsuraStoneFinish")
		local stone = stones and stones:FindFirstChild(string.match(sub.Colour :: string, "%d+$") or "")
		if surface and stone then
			surface:Destroy()
			stone:Clone().Parent = part
		end
		-- Tint multiplies the ColorMap, keyed by the role's first word (Crown, Roots, Bark); SurfaceAppearance.Color is runtime-writable.
		local tint = o.Tint and o.Tint[string.match(sub.Role, "^%u%l+") or ""]
		local look = tint and part:FindFirstChildOfClass("SurfaceAppearance")
		if look then
			look.Color = tint :: Color3
			-- A client under texture-memory pressure drops some SurfaceAppearances and draws the part's own Color (pale grey);
			-- half the tint is about the tinted bark's mean, so a dropped part still reads as bark (15 Dec, white twig clumps).
			part.Color = (tint :: Color3):Lerp(Color3.new(), 0.5)
		end
		part.Name = sub.Key
		part.Size,part.CFrame = sub.Source.Size*dimensions,base*pose
		part.Anchored,part.CanTouch = true,false
		part.CanCollide, part.CanQuery = collides, collides
		-- win-91: small ornament subs cast no shadow; thousands of them filled the shadow map at the gate.
		if sub.Role == "Crockets" or sub.Role == "Frost" or sub.Role == "Dress" then part.CastShadow = false end
		lightPart(part,sub.Role,name)
		part.Parent = model
		local rank = table.find(PRIMARY,sub.Role) or #PRIMARY+1
		if rank < best then best,primary = rank,part end
	end
	model.PrimaryPart = primary
	-- A primary part normally shifts Model:GetPivot() to the mesh centre. Preserve
	-- the same requested foot frame for later PivotTo/ScaleTo and inspection.
	if primary then primary.PivotOffset = primary.CFrame:ToObjectSpace(base) end
	model:SetAttribute("VespKitPiece",name)
	return model
end

-- Warm-up before placement. In the win-132 Play check, Landmark_Bellwood stood about 386 s after Play started: its 55 placements
-- loaded 116 model assets and cooked 57 collision variants one after another. jobs lists the pieces a build will place, each with
-- the Fidelity it will pass to place(). Every model asset they need loads, then every collision variant that Fidelity asks for
-- cooks, each in its own thread under the shared slots. warm returns when all have finished, so the placements only clone. A piece
-- in no registry is skipped, and place() falls back as before. Returns { Assets, Cooks, Seconds }.
export type WarmJob = { Piece: string, Fidelity: { [string]: Enum.CollisionFidelity }? }
function Kit.warm(jobs: { WarmJob }): { Assets: number, Cooks: number, Seconds: number }
	local started = os.clock()
	local wanted: { [string]: { { [string]: Enum.CollisionFidelity } } } = {}
	local assets: { string } = {}
	local seenAsset: { [string]: boolean } = {}
	for _, job in jobs do
		for _, name in { job.Piece, job.Piece .. "_A", job.Piece .. "_B" } do -- resolve() may pick either seeded variant
			local entries = registry()[name] or Kit.landmarks()[name]
			if type(entries) ~= "table" then continue end
			local fids = wanted[name] or {}
			wanted[name] = fids
			if job.Fidelity then table.insert(fids, job.Fidelity) end
			for _, e in entries do
				if type(e) == "table" and type(e.Asset) == "string" and not seenAsset[e.Asset] then
					seenAsset[e.Asset] = true
					table.insert(assets, e.Asset)
				end
			end
		end
	end
	local function each(list: { any }, run: (any) -> ()) -- runs every item in its own thread; returns when the last one finishes
		local left, caller, parked = #list, coroutine.running(), false
		for _, item in list do
			task.spawn(function()
				local ok, err = pcall(run, item)
				if not ok then warn("[VesperholdKit] warm-up step failed: " .. tostring(err)) end
				left -= 1
				if left == 0 and parked then task.spawn(caller) end
			end)
		end
		if left > 0 then
			parked = true
			coroutine.yield() -- the last item to finish resumes the caller
		end
	end
	each(assets, loadModel)
	local cooks: { { any } } = {}
	local seenCook: { [MeshPart]: { [Enum.CollisionFidelity]: boolean } } = {}
	for name, fids in wanted do
		local subs = if #fids > 0 then template(name) else nil
		for _, sub in subs or {} do
			for _, fid in fids do
				local f = fid[sub.Role]
				if f and sub.Source.CollisionFidelity ~= f then
					local seen = seenCook[sub.Source] or {}
					seenCook[sub.Source] = seen
					if not seen[f] then
						seen[f] = true
						table.insert(cooks, { sub.Source, f })
					end
				end
			end
		end
	end
	each(cooks, function(c) collisionTemplate(c[1], c[2]) end)
	return { Assets = #assets, Cooks = #cooks, Seconds = os.clock() - started }
end

function Kit.Reset()
	for _, variants in collisionTemplates do
		for _, variant in variants do
			if typeof(variant) == "Instance" then (variant :: Instance):Destroy() end
		end
	end
	for _,model in models do
		if typeof(model)=="Instance" then (model :: Instance):Destroy() end
	end
	table.clear(models)
	table.clear(templates)
	table.clear(collisionTemplates)
	table.clear(lamps)
	table.clear(loading) -- a request still in flight resumes its own waiters
	table.clear(cooking)
	Kit.Registry, Kit.LandmarkRegistry, Kit.LoadModel = nil,nil,nil
end

return Kit

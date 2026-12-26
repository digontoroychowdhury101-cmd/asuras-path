--!nonstrict
-- Vesperhold kit loader (mac-54): VesperholdKit placement rules on LoadModel fakes, the stand-in fallback, GothicCitadel / GothicMarch
-- swapping stand-ins for kit meshes only when the registry has the piece. (Layout.Piece vs manifest sizes: tools/test_vesperhold_layout_sizes.py.)
-- Run: python3 tools/lune_compat.py tools/test_vesperhold_loader.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local Vector3, CFrame, Color3, Enum, Instance = roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.Enum, roblox.Instance
local O = require("../src/shared/Overworld")
local L = require("../src/shared/VesperholdLayout")

-- The ground of the walk to the temple, measured before Anselm had a wide ring: it stays this whatever the ring does.
local APPROACH = { N = 51, Sum = -965583.278520 }
local passed, failed = 0, 0
local function check(name: string, ok: any)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function near(a: number, b: number, e: number?) return math.abs(a - b) <= (e or 1e-4) end

local collisionCooks, failCook = 0, false
roblox.implementProperty("MeshPart", "CollisionFidelity", function(part)
	return rawget(part, "_fidelity") or Enum.CollisionFidelity.Default
end, function()
	error("CollisionFidelity cannot be assigned by a running server")
end)
roblox.implementMethod("MeshPart", "ApplyMesh", function(part, source)
	rawset(part, "_fidelity", source.CollisionFidelity)
	part.MeshId, part.TextureContent = source.MeshId, source.TextureContent
end)
local services = { ReplicatedStorage = { WaitForChild = function() return { Shared = { Overworld = O, VesperholdLayout = L } } end },
	CollectionService = { AddTag = function(_, inst, tag) inst:AddTag(tag) end } }
services.AssetService = {
	CreateMeshPartAsync = function(_, mesh, options)
		collisionCooks += 1
		if failCook then error("fixture collision cook failed") end
		local part = Instance.new("MeshPart")
		part.MeshId, part.TextureContent = mesh, ""
		rawset(part, "_fidelity", options.CollisionFidelity)
		return part
	end,
}
-- Build-time glass finishes (assets/models/AsuraVesperholdGlass.rbxmx): the rose has one, the fixture lancet does not.
services.ServerStorage = Instance.new("Folder")
local glassLib = Instance.new("Folder")
glassLib.Name, glassLib.Parent = "AsuraVesperholdGlass", services.ServerStorage
local roseFinish = Instance.new("SurfaceAppearance")
roseFinish.Name, roseFinish.ColorMap, roseFinish.Parent = "Rose_Window_Great__GlassR", "rbxassetid://777", glassLib
-- Build-time stone finishes (assets/models/AsuraStoneFinish.rbxmx), named by ColorMap id: the same maps without the importer's metalness.
do
	local stoneLib = Instance.new("Folder")
	stoneLib.Name, stoneLib.Parent = "AsuraStoneFinish", services.ServerStorage
	local stoneFinish = Instance.new("SurfaceAppearance")
	stoneFinish.Name, stoneFinish.ColorMap, stoneFinish.NormalMap, stoneFinish.Parent = "602", "rbxassetid://602", "rbxassetid://603", stoneLib
end
local base = { game = { GetService = function(_, n) return services[n] end }, Instance = Instance, Enum = Enum, Vector3 = Vector3, CFrame = CFrame,
	Color3 = Color3, UDim2 = roblox.UDim2, Random = roblox.Random, typeof = typeof, warn = function() end,
	NumberRange = roblox.NumberRange, NumberSequence = roblox.NumberSequence, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
	ColorSequence = roblox.ColorSequence, Vector2 = roblox.Vector2,
	Content = { fromUri = function(uri) return uri end } }
local function load(path: string, env: any, name: string)
	return luau.load(fs.readFile(path), { debugName = name, environment = setmetatable(env, { __index = _G }) })()
end
local Kit = load("src/server/Services/VesperholdKit.luau", (function()
	local env = table.clone(base)
	env.task = require("@lune/task") -- the warm-up and shared requests park and resume threads (section 6b)
	return env
end)(), "VesperholdKit")

-- Fakes -----------------------------------------------------------------------------------------------------------
local nextId = 5000
local function newId() nextId += 1; return "rbxassetid://" .. nextId end
-- subs: { { "Role", size, position }, ... }; returns the loaded wrapper (as InsertService:LoadAsset does) and the registry entries.
local function fakeAsset(piece: string, subs: { any }, assetId: string)
	local wrapper = Instance.new("Model")
	wrapper.Name = "Wrapper"
	local model = Instance.new("Model")
	model.Name = piece
	model.Parent = wrapper
	local entries = {}
	for _, sub in subs do
		local key = piece .. "__" .. sub[1]
		local m = Instance.new("MeshPart")
		m.Name, m.MeshId, m.Size, m.CFrame, m.Archivable = key, newId(), sub[2], CFrame.new(sub[3]), true
		m.TextureContent = "rbxassetid://600"
		local finish = Instance.new("SurfaceAppearance")
		finish.ColorMap = "rbxassetid://601"
		finish.Parent = m
		m.Anchored = false
		m.Parent = model
		entries[key] = { MeshId = m.MeshId, Asset = assetId }
	end
	return wrapper, entries
end
local V3 = Vector3.new
local statueSubs = { { "Robe", V3(4, 12, 4), V3(0, 6, 0) }, { "Hood", V3(3, 4, 3), V3(0, 11, 0) }, { "Arms", V3(5, 2, 2), V3(0, 7, 0) },
	{ "Plinth", V3(5, 2, 5), V3(0, 1, 0) }, { "Staff", V3(0.4, 14, 0.4), V3(2.3, 7, 0) }, { "Robe_2", V3(4, 6, 4), V3(0, 9, 0) } }
local assets, registry, loads = {}, {}, {}
local function register(piece: string, subs: { any })
	local id = newId()
	local wrapper, entries = fakeAsset(piece, subs, id)
	assets[id] = wrapper
	registry[piece] = entries
end
register("Hooded_Statue_A", statueSubs)
register("Lancet_Tall", { { "Stone", V3(8, 40, 4), V3(0, 20, 0) }, { "Glass", V3(4, 30, 1), V3(0, 22, 0) }, { "Tracery", V3(8, 6, 1), V3(0, 35, 0) } })
register("Rose_Window_Great", { { "Stone", V3(40, 40, 6), V3(0, 20, 0) }, { "GlassR", V3(30, 30, 1), V3(0, 20, 0) } })
register("Brazier_Post", { { "Iron", V3(1, 8, 1), V3(0, 4, 0) }, { "Flame", V3(2, 2, 2), V3(0, 9, 0) } })
register("Dead_Pine_Snapped_A", { { "Bark", V3(3, 60, 3), V3(0, 30, 0) } })
register("Dead_Pine_Snapped_B", { { "Bark", V3(3, 50, 3), V3(0, 25, 0) } })
register("Arcade_Bay_40", { { "Stone", V3(40, 40, 14), V3(0, 20, 0) }, { "Frost", V3(40, 1, 14), V3(0, 40.5, 0) } })
register("Temple_Tier_A", { { "Stone", V3(20, 10, 20), V3(0, 5, 0) } })
do -- the importer gave this sub a metalness map; its registry ColorMap has a stone finish. The imported surface keeps 601:
	-- game scripts cannot read SurfaceAppearance maps (Plugin capability; win-84 Play broke startup), so the swap keys on the registry.
	registry.Temple_Tier_A["Temple_Tier_A__Stone"].ColorMap = "rbxassetid://602"
	local sa = assets[registry.Temple_Tier_A["Temple_Tier_A__Stone"].Asset]:FindFirstChild("Temple_Tier_A__Stone", true):FindFirstChildOfClass("SurfaceAppearance")
	sa.MetalnessMap = "rbxassetid://604"
end
-- An incomplete piece: the registry lists a sub the uploaded model does not contain.
register("Banner_Torn_A", { { "Banner", V3(8, 30, 1), V3(0, 15, 0) } })
registry.Banner_Torn_A["Banner_Torn_A__Rope"] = { MeshId = newId(), Asset = registry.Banner_Torn_A["Banner_Torn_A__Banner"].Asset }
-- A piece whose asset does not load.
registry.Gibbet_Cage = { Gibbet_Cage__Iron = { MeshId = newId(), Asset = "rbxassetid://404" } }
-- A piece split across two model assets (over the 20 MB upload limit); each wrapper is recentred, so centers place the subs.
register("Spire_Needle_Tip", { { "Stone", V3(4, 20, 4), V3(0, 0, 0) } })
do
	local w2, e2 = fakeAsset("Spire_Needle_Tip", { { "Lead", V3(2, 6, 2), V3(7, 7, 7) } }, newId())
	local key = "Spire_Needle_Tip__Lead"
	assets[e2[key].Asset] = w2
	registry.Spire_Needle_Tip[key] = e2[key]
	registry.Spire_Needle_Tip[key].center = { 1, 23, 0 }
	registry.Spire_Needle_Tip["Spire_Needle_Tip__Stone"].center = { 0, 10, 0 }
end
register("Spire_Broken_Top", { { "Stone", V3(4, 20, 4), V3(0, 10, 0) } })
do
	local w2, e2 = fakeAsset("Spire_Broken_Top", { { "Lead", V3(2, 6, 2), V3(0, 3, 0) } }, newId())
	assets[e2["Spire_Broken_Top__Lead"].Asset] = w2
	registry.Spire_Broken_Top["Spire_Broken_Top__Lead"] = e2["Spire_Broken_Top__Lead"] -- no centers: refused
end

local function setup(reg: any)
	Kit.Reset()
	loads = {}
	collisionCooks = 0
	Kit.Registry = reg
	Kit.LoadModel = function(id: string)
		table.insert(loads, id)
		return if assets[id] then assets[id]:Clone() else nil -- Reset destroys loaded models, like a fresh LoadAsset each time
	end
end

-- 1. Empty / missing registry: nothing resolves, nothing is built ---------------------------------------------------
setup({})
check("empty registry: has() is false and place() returns nil", not Kit.has("Hooded_Statue_A") and Kit.place("Hooded_Statue_A", CFrame.new(), V3(1, 1, 1)) == nil and #loads == 0)

-- 2. Statue: Model by piece name, PrimaryPart core sub, anchored, collision by role --------------------------------------
setup(registry)
local frame = CFrame.new(100, 50, -20) * CFrame.Angles(0, math.rad(90), 0)
local statue = Kit.place("Hooded_Statue_A", frame, V3(1, 1, 1), { Group = "Statue" })
check("place() returns a Model named by the piece", statue ~= nil and statue.ClassName == "Model" and statue.Name == "Hooded_Statue_A")
local parts = {}
for _, d in statue:GetChildren() do parts[d.Name] = d end
check("every registry sub-mesh is cloned", (function() local n = 0 for _ in parts do n += 1 end return n == #statueSubs end)())
check("PrimaryPart is the core sub (Robe)", statue.PrimaryPart == parts["Hooded_Statue_A__Robe"])
local allAnchored = true
for _, p in parts do if not p.Anchored then allAnchored = false end end
check("every part is Anchored and untouchable", allAnchored and not parts["Hooded_Statue_A__Robe"].CanTouch)
check("decorative Staff: no collision, no query", not parts["Hooded_Statue_A__Staff"].CanCollide and not parts["Hooded_Statue_A__Staff"].CanQuery)
check("thin solids (Robe, Hood, Arms) collide with Box fidelity", (function()
	for _, k in { "Robe", "Robe_2", "Hood", "Arms" } do
		local p = parts["Hooded_Statue_A__" .. k]
		if not (p.CanCollide and p.CollisionFidelity == Enum.CollisionFidelity.Box) then return false end
	end
	return true
end)())
check("Plinth core collides with Hull fidelity", parts["Hooded_Statue_A__Plinth"].CanCollide and parts["Hooded_Statue_A__Plinth"].CollisionFidelity == Enum.CollisionFidelity.Hull)
local expect = frame:PointToWorldSpace(V3(0, 6, 0))
check("parts sit at the slot frame (foot centre pivot)", (parts["Hooded_Statue_A__Robe"].Position - expect).Magnitude < 1e-3)
check("mesh ids are the uploaded ones (never rewritten)", parts["Hooded_Statue_A__Robe"].MeshId == registry.Hooded_Statue_A["Hooded_Statue_A__Robe"].MeshId)
check("the runtime cook keeps the imported texture and PBR surface",
	parts["Hooded_Statue_A__Robe"].TextureContent == "rbxassetid://600"
		and parts["Hooded_Statue_A__Robe"]:FindFirstChildOfClass("SurfaceAppearance").ColorMap == "rbxassetid://601")
for _ = 1, 3 do Kit.place("Hooded_Statue_A", frame, V3(1, 1, 1), { Group = "Statue" }) end
check("the asset is loaded once and cloned per placement", #loads == 1)
check("the five colliding subs cook once each across repeated placements", collisionCooks == 5)
check("the loaded model is never parented into the world", statue.PrimaryPart.Parent == statue and statue.Parent == nil)
local walk = Kit.place("Hooded_Statue_A", frame, V3(1, 1, 1), { Group = "Statue", Walkable = true })
check("Walkable cores use PreciseConvexDecomposition", walk:FindFirstChild("Hooded_Statue_A__Plinth").CollisionFidelity == Enum.CollisionFidelity.PreciseConvexDecomposition)
local scaled = Kit.place("Hooded_Statue_A", CFrame.new(), V3(2, 3, 0.5), { Group = "Statue" })
local sp = scaled:FindFirstChild("Hooded_Statue_A__Robe")
check("per-axis scale reaches size and offset", near(sp.Size.X, 8) and near(sp.Size.Y, 36) and near(sp.Size.Z, 2) and near(sp.Position.Y, 18))
check("a bad scale is refused", Kit.place("Hooded_Statue_A", CFrame.new(), V3(0, 1, 1)) == nil and Kit.place("Hooded_Statue_A", CFrame.new(), V3(1, 0 / 0, 1)) == nil)

-- 3. Groups the player cannot touch stay non-colliding; the massing Parts own the walk route ------------------------------
local arcade = Kit.place("Arcade_Bay_40", CFrame.new(), V3(1, 1, 1), { Group = "Arcade" })
local anyHit = false
for _, p in arcade:GetChildren() do if p.CanCollide or p.CanQuery then anyHit = true end end
check("arcade (wall cladding) never collides", not anyHit and arcade.PrimaryPart.Name == "Arcade_Bay_40__Stone")
-- win-91 frame cost: small ornament subs cast no shadow (thousands of them fill the shadow map); stone and tracery keep theirs.
do
	local small, ok = 0, true
	for _, p in arcade:GetChildren() do
		local role = string.match(p.Name, "__(%a+)")
		if role == "Crockets" or role == "Frost" or role == "Dress" then small += 1; ok = ok and not p.CastShadow
		elseif role == "Stone" then ok = ok and p.CastShadow end
	end
	check("ornament subs cast no shadow; stone does", small >= 1 and ok)
end
local tree = Kit.place("Dead_Pine_Snapped", CFrame.new(), V3(1, 1, 1), { Group = "Tree", Seed = 1 })
check("tree trunk (Bark) collides with Hull", tree ~= nil and tree.PrimaryPart.CanCollide and tree.PrimaryPart.CollisionFidelity == Enum.CollisionFidelity.Hull)
local beforeCook = collisionCooks
failCook = true
local parkedTree = Kit.place("Dead_Pine_Snapped", CFrame.new(), V3(1, 1, 1), { Group = "Tree", Seed = 0 })
Kit.place("Dead_Pine_Snapped", CFrame.new(), V3(1, 1, 1), { Group = "Tree", Seed = 0 })
failCook = false
check("one failed cook keeps imported collision and is cached",
	parkedTree ~= nil and parkedTree.PrimaryPart.CanCollide
		and parkedTree.PrimaryPart.CollisionFidelity == Enum.CollisionFidelity.Default and collisionCooks == beforeCook + 1)

-- 4. Variants -----------------------------------------------------------------------------------------------------------
check("_A/_B variants resolve from the layout name by seed", Kit.has("Dead_Pine_Snapped") and Kit.resolve("Dead_Pine_Snapped", 0) == "Dead_Pine_Snapped_A" and Kit.resolve("Dead_Pine_Snapped", 1) == "Dead_Pine_Snapped_B")
check("the placed Model keeps the layout name and records the variant", tree.Name == "Dead_Pine_Snapped" and tree:GetAttribute("VespKitPiece") == "Dead_Pine_Snapped_B")

-- 5. Glass and flames: Neon, warm colour, one small light, capped --------------------------------------------------------
local lancet = Kit.place("Lancet_Tall", CFrame.new(), V3(1, 1, 1), { Group = "Lancet" })
local glass = lancet:FindFirstChild("Lancet_Tall__Glass")
local light = glass:FindFirstChildOfClass("PointLight") or glass:FindFirstChild("PointLight")
check("glass is Neon amber with a small shadowless PointLight", glass.Material == Enum.Material.Neon and glass.Color.R > glass.Color.B and light ~= nil and light.Range <= 16 and light.Shadows == false)
local rose = Kit.place("Rose_Window_Great", CFrame.new(), V3(1, 1, 1), { Group = "Rose" })
local rg = rose:FindFirstChild("Rose_Window_Great__GlassR")
check("imported GlassR is Neon crimson and non-colliding",
	rg.Material == Enum.Material.Neon and rg.Color.R > 0.4 and rg.Color.G < 0.2 and not rg.CanCollide)
local rgFinish = rg:FindFirstChildOfClass("SurfaceAppearance")
check("glass with a build-time finish keeps its mosaic: the emissive template replaces the imported surface",
	rgFinish ~= nil and rgFinish.ColorMap == "rbxassetid://777" and roseFinish.Parent == glassLib)
local finishes = 0
for _, c in rg:GetChildren() do if c:IsA("SurfaceAppearance") then finishes += 1 end end
check("exactly one surface finish on the rose glass", finishes == 1)
do
	local tier = Kit.place("Temple_Tier_A", CFrame.new(), V3(1, 1, 1), {}):FindFirstChild("Temple_Tier_A__Stone")
	local tierSA = tier:FindFirstChildOfClass("SurfaceAppearance")
	local tierCount = 0
	for _, ch in tier:GetChildren() do if ch:IsA("SurfaceAppearance") then tierCount += 1 end end
	check("stone with a build-time finish loses the importer's metalness: one non-metal surface with the same colour, library intact",
		tierCount == 1 and tierSA.ColorMap == "rbxassetid://602" and tierSA.NormalMap == "rbxassetid://603" and (tierSA.MetalnessMap or "") == ""
		and services.ServerStorage.AsuraStoneFinish:FindFirstChild("602") ~= nil)
end
check("glass without a finish drops its SurfaceAppearance so Neon glows; tracery and stone keep theirs", glass:FindFirstChildOfClass("SurfaceAppearance") == nil
	and lancet:FindFirstChild("Lancet_Tall__Tracery"):FindFirstChildOfClass("SurfaceAppearance") ~= nil
	and lancet:FindFirstChild("Lancet_Tall__Stone"):FindFirstChildOfClass("SurfaceAppearance") ~= nil)
check("glass never collides and non-glass subs get no light", not glass.CanCollide and lancet:FindFirstChild("Lancet_Tall__Stone"):FindFirstChild("PointLight") == nil)
do
	local trimmed = Kit.place("Lancet_Tall", CFrame.new(), V3(1, 1, 1), { Omit = { "Lancet_Tall__Glass" } })
	check("Omit leaves the named sub out and places the rest", trimmed ~= nil and trimmed:FindFirstChild("Lancet_Tall__Glass") == nil
		and trimmed:FindFirstChild("Lancet_Tall__Stone") ~= nil and trimmed:FindFirstChild("Lancet_Tall__Tracery") ~= nil)
end
local brazier = Kit.place("Brazier_Post", CFrame.new(), V3(1, 1, 1), { Group = "Brazier" })
local flame = brazier:FindFirstChild("Brazier_Post__Flame")
local fl = flame:FindFirstChild("PointLight")
check("flame is Neon orange with a warm PointLight, no collision", flame.Material == Enum.Material.Neon and flame.Color.R > flame.Color.B and fl ~= nil and fl.Brightness > 1 and not flame.CanCollide)
Kit.MaxLights = Kit.Lights()
local capped = Kit.place("Brazier_Post", CFrame.new(), V3(1, 1, 1), { Group = "Brazier" })
local cf2 = capped:FindFirstChild("Brazier_Post__Flame")
check("at the light cap the flame stays Neon but gets no new light", cf2.Material == Enum.Material.Neon and cf2:FindFirstChild("PointLight") == nil)
Kit.MaxLights = 80

-- 6. Fallback paths: any failure returns nil so the stand-in stays -------------------------------------------------------
check("a sub the model lacks makes the whole piece unavailable", Kit.place("Banner_Torn_A", CFrame.new(), V3(1, 1, 1)) == nil and not Kit.has("Banner_Torn_A"))
check("an asset that fails to load leaves no piece", Kit.place("Gibbet_Cage", CFrame.new(), V3(1, 1, 1)) == nil)
check("unknown pieces are simply absent", not Kit.has("Nope") and Kit.place("Nope", CFrame.new(), V3(1, 1, 1)) == nil)
local nloads = #loads
local split = Kit.place("Spire_Needle_Tip", CFrame.new(100, 0, 0), V3(1, 1, 1))
check("a piece split over two assets loads both and places subs by center", split ~= nil and #loads == nloads + 2
	and (split:FindFirstChild("Spire_Needle_Tip__Lead").Position - V3(101, 23, 0)).Magnitude < 1e-3
	and (split:FindFirstChild("Spire_Needle_Tip__Stone").Position - V3(100, 10, 0)).Magnitude < 1e-3)
check("a split piece without centers is refused", Kit.place("Spire_Broken_Top", CFrame.new(), V3(1, 1, 1)) == nil)

-- 6b. Warm-up (win-133, Bellwood load time): each load and cook once, at most LoadSlots / CookSlots at a time, before placement --
do
	local T = require("@lune/task")
	local PRECISE, HULL = Enum.CollisionFidelity.PreciseConvexDecomposition, Enum.CollisionFidelity.Hull
	local inFlight, peak, cooking, cookPeak = 0, 0, 0, 0
	local cook = services.AssetService.CreateMeshPartAsync
	services.AssetService.CreateMeshPartAsync = function(self, mesh, options)
		cooking += 1
		cookPeak = math.max(cookPeak, cooking)
		T.wait(0.3) -- a cook takes a while
		cooking -= 1
		return cook(self, mesh, options)
	end
	local function slowSetup()
		setup(registry)
		inFlight, peak, cooking, cookPeak = 0, 0, 0, 0
		Kit.LoadModel = function(id: string)
			table.insert(loads, id)
			inFlight += 1
			peak = math.max(peak, inFlight)
			T.wait(0.5) -- a LoadAsset round trip
			inFlight -= 1
			return if assets[id] then assets[id]:Clone() else nil
		end
	end
	slowSetup()
	Kit.LoadSlots, Kit.CookSlots = 2, 1
	local stats, done = nil, false
	T.spawn(function()
		stats = Kit.warm({
			{ Piece = "Hooded_Statue" }, -- only the _A variant is registered
			{ Piece = "Lancet_Tall", Fidelity = { Stone = PRECISE } },
			{ Piece = "Rose_Window_Great", Fidelity = { Stone = PRECISE } },
			{ Piece = "Lancet_Tall", Fidelity = { Stone = PRECISE } }, -- listed twice: still one load and one cook
			{ Piece = "Spire_Needle_Tip", Fidelity = { Stone = HULL, Lead = HULL } }, -- split over two assets
			{ Piece = "Gibbet_Cage", Fidelity = { Iron = HULL } }, -- its asset does not load
			{ Piece = "Nope" }, -- in no registry
		})
		done = true
	end)
	T.wait(60)
	check("warm-up returns once every load and cook has finished, a failed load included", done and stats ~= nil)
	check("warm-up loads each model asset once, at most LoadSlots at a time", stats ~= nil and stats.Assets == 6 and #loads == 6 and peak == 2)
	check("warm-up cooks each mesh and fidelity once, at most CookSlots at a time",
		stats ~= nil and stats.Cooks == 4 and collisionCooks == 4 and cookPeak == 1)
	local beforeLoads, beforeCooks = #loads, collisionCooks
	local lancet = Kit.place("Lancet_Tall", CFrame.new(), V3(1, 1, 1), { Fidelity = { Stone = PRECISE } })
	local spire = Kit.place("Spire_Needle_Tip", CFrame.new(), V3(1, 1, 1), { Fidelity = { Stone = HULL, Lead = HULL } })
	check("after warm-up, placement only clones: no load, no cook, the cooked collision kept",
		lancet ~= nil and spire ~= nil and #loads == beforeLoads and collisionCooks == beforeCooks
		and lancet:FindFirstChild("Lancet_Tall__Stone").CollisionFidelity == PRECISE
		and spire:FindFirstChild("Spire_Needle_Tip__Lead").CollisionFidelity == HULL)
	-- Two placements racing for one asset: the second waits on the first one's load and cook instead of repeating them.
	slowSetup()
	local a, b = nil, nil
	T.spawn(function() a = Kit.place("Lancet_Tall", CFrame.new(), V3(1, 1, 1), { Fidelity = { Stone = PRECISE } }) end)
	T.spawn(function() b = Kit.place("Lancet_Tall", CFrame.new(10, 0, 0), V3(1, 1, 1), { Fidelity = { Stone = PRECISE } }) end)
	T.wait(10)
	check("two placements racing for one asset share its load and its cook",
		a ~= nil and b ~= nil and #loads == 1 and collisionCooks == 1 and b:FindFirstChild("Lancet_Tall__Stone").CollisionFidelity == PRECISE)
	Kit.LoadSlots, Kit.CookSlots = 8, 4
	services.AssetService.CreateMeshPartAsync = cook
	setup(registry)
end

-- 7. GothicCitadel / GothicMarch with the real loader ---------------------------------------------------------------------
local g = O.Vesperhold
local origin = CFrame.new(g.X, g.Y, g.Z) * CFrame.Angles(0, math.rad(g.Yaw), 0)
local function sanctuaryKit()
	local K = {}
	function K.part(parent, name, size, cf, color, material, options)
		local o = options or {}
		local p = Instance.new(o.Class or "Part")
		p.Name, p.Anchored, p.Size, p.CFrame, p.Color, p.Material = name, true, size, cf, color, material
		p.CanCollide = if o.Collide == nil then true else o.Collide
		p.CanQuery = if o.Query == nil then p.CanCollide else o.Query
		p.Parent = parent
		return p
	end
	function K.disc(parent, name, radius, height, center, color, material, options)
		return K.part(parent, name, Vector3.new(height, radius * 2, radius * 2), center, color, material, options)
	end
	K.light = function() return {} end
	return K
end
local noop = function() end
local function buildCastle(kitRegistry: any)
	setup(kitRegistry)
	local K = sanctuaryKit()
	local stubs = { SanctuaryKit = { part = K.part, disc = K.disc, light = K.light, place = noop, slab = K.part }, SanctuaryProps = { brazier = noop, bench = noop },
		MonasteryKit = K, RegionDecor = { banner = noop, nature = noop, han = noop }, PbrAssets = { place = noop }, VesperholdKit = Kit }
	local env = table.clone(base)
	env.script = { Parent = setmetatable({ WaitForChild = function(_, n) return stubs[n] end }, { __index = stubs }) }
	env.require = function(m) return m end
	env.task = { wait = noop, spawn = noop, delay = noop }
	env.ReplicatedStorage = nil
	local Citadel = load("src/server/Services/GothicCitadel.luau", env, "GothicCitadel")
	local March = load("src/server/Services/GothicMarch.luau", env, "GothicMarch")
	local root = Instance.new("Folder")
	March.build(root, origin)
	Citadel.build(root, origin)
	return root
end
local slots = L.slots(function(x: number, z: number): number return O.heightAt(g.X - z, g.Z + x) - g.Y end)
local function count(group: string?, piece: string?)
	local n = 0
	for _, s in slots do if (not group or s.Group == group) and (not piece or s.Piece == piece) then n += 1 end end
	return n
end
local function tally(root: any)
	local t = { Stand = {}, Mesh = {}, Bays = 0, Snags = 0 }
	for _, d in root:GetDescendants() do
		local slot = d:GetAttribute("VespKitSlot")
		if slot then t.Stand[slot] = (t.Stand[slot] or 0) + 1 end
		if d:GetAttribute("VespKitPiece") then t.Mesh[d.Name] = (t.Mesh[d.Name] or 0) + 1 end
		if d.Name == "Wind-thrown beech" then t.Snags += 1 end
	end
	return t
end
local plain = tally(buildCastle({}))
check("no registry: every non-viaduct slot keeps its stand-in", plain.Stand.Hooded_Statue_A == count(nil, "Hooded_Statue_A") and next(plain.Mesh) == nil)
check("no registry: the viaduct bay stand-ins and the snag trees are still built", plain.Stand.Viaduct_Bay == count("Viaduct") + count("ViaductHigh") and plain.Snags > 0)
local kitRoot = buildCastle(registry)
local kit = tally(kitRoot)
check("registry piece: the statue meshes replace the stand-ins at every slot", kit.Mesh.Hooded_Statue_A == count(nil, "Hooded_Statue_A") and kit.Stand.Hooded_Statue_A == nil)
check("pieces missing from the registry keep their stand-ins", kit.Stand.Hooded_Statue_B == count(nil, "Hooded_Statue_B") and kit.Stand.Pedestal_Statue_Staff == count(nil, "Pedestal_Statue_Staff"))
local carriesA, carriesB = 0, 0
for _, sl in slots do
	if sl.Piece == "Statue_Plinth" then
		if sl.Carries == "Hooded_Statue_A" then carriesA += 1 else carriesB += 1 end
	end
end
check("statue meshes drop the separate plinth they carry; other plinths stay as Part stand-ins", carriesA > 0 and carriesB > 0 and kit.Stand.Statue_Plinth == carriesB and plain.Stand.Statue_Plinth == carriesA + carriesB)
local lowest = math.huge
for _, d in kitRoot:GetDescendants() do
	if d:IsA("Model") and d.Name == "Hooded_Statue_A" and d:GetAttribute("VespKitPiece") then
		local plinth = d:FindFirstChild("Hooded_Statue_A__Plinth")
		lowest = math.min(lowest, plinth.Position.Y - plinth.Size.Y / 2)
	end
end
local decks = {}
for _, sl in slots do if sl.Piece == "Hooded_Statue_A" then table.insert(decks, origin.Y + sl.Base) end end
table.sort(decks)
check("the kit statue stands on the deck (its own plinth foot at the deck top), not on a second plinth", math.abs(lowest - decks[1]) < 0.01 and decks[1] ~= nil)
check("Statue_Veiled_Scan graveyard slots exist and keep stand-ins without a registry piece", count(nil, "Statue_Veiled_Scan") == 4 and kit.Stand.Statue_Veiled_Scan == 4)
check("variant pieces (Dead_Pine_Snapped_A/B) replace the layout tree slots", kit.Mesh.Dead_Pine_Snapped == count(nil, "Dead_Pine_Snapped") and kit.Stand.Dead_Pine_Snapped == nil)
local tower = 0
for _, d in kitRoot:GetDescendants() do
	if d.Name == "Hooded_Statue_A" and d:IsA("Model") and d:GetAttribute("VespKitPiece") then
		tower += 1
		check("kit statue is anchored with a PrimaryPart", d.PrimaryPart ~= nil and d.PrimaryPart.Anchored)
		if tower > 3 then break end
	end
end
-- Far silhouette: spire, rose, lancet and portal models stay loaded (Persistent); only their silhouette subs (stone, roof,
-- iron, glass) are AsuraKeepFar, so the decorative subs (tracery, crockets, frost...) still take the client's 900-stud cut.
local far, near, keptRoles, cutRoles = {}, 0, {}, {}
for _, d in kitRoot:GetDescendants() do
	if d:IsA("Model") and d:GetAttribute("VespKitPiece") then
		local group = d:GetAttribute("VespGroup")
		if group == "Spire" or group == "Rose" or group == "Lancet" or group == "Portal" then
			far[group] = (far[group] or 0) + 1
			check("far silhouette " .. d.Name .. " is Persistent", d.ModelStreamingMode == Enum.ModelStreamingMode.Persistent)
			for _, p in d:GetChildren() do
				local role = string.match(p.Name, "__(.+)$")
				if p:GetAttribute("AsuraKeepFar") then keptRoles[role] = true else cutRoles[role] = true end
			end
		else
			if d.ModelStreamingMode == Enum.ModelStreamingMode.Persistent then near += 1 end
			for _, p in d:GetChildren() do if p:GetAttribute("AsuraKeepFar") then near += 1 end end
		end
	end
end
check("spires, the rose and lancets were checked", far.Spire and far.Rose and far.Lancet)
check("silhouette subs are AsuraKeepFar", keptRoles.Stone and keptRoles.Glass and keptRoles.GlassR)
check("decorative subs keep the 900-stud cut", cutRoles.Tracery and not keptRoles.Tracery and not keptRoles.Lead)
check("other kit pieces (statues, trees, arcades) keep default streaming and the 900-stud cut", near == 0)
local castleModel = kitRoot:FindFirstChild("Vesperhold")
check("the castle massing and pinnacle rock are Persistent; the castle itself streams by default",
	castleModel:FindFirstChild("Massing").ModelStreamingMode == Enum.ModelStreamingMode.Persistent
	and castleModel:FindFirstChild("Rock").ModelStreamingMode == Enum.ModelStreamingMode.Persistent
	and castleModel.ModelStreamingMode ~= Enum.ModelStreamingMode.Persistent)
local registryWithBay = table.clone(registry)
register("Viaduct_Bay", { { "Stone", V3(35, 120, 29), V3(0, 60, 0) } })
registryWithBay.Viaduct_Bay = registry.Viaduct_Bay
local withBay = tally(buildCastle(registryWithBay))
check("Viaduct_Bay in the registry: March builds no arch stand-ins and the castle places every bay", withBay.Stand.Viaduct_Bay == nil and withBay.Mesh.Viaduct_Bay == count("Viaduct") + count("ViaductHigh"))
register("Thorn_Twisted_A", { { "Bark", V3(10, 30, 10), V3(0, 15, 0) } })
local withThorn = tally(buildCastle(registry))
check("Thorn_Twisted in the registry: the Part snag shells are replaced", plain.Snags > 0 and withThorn.Snags == 0)
check("collision: only the statue group collides (arcade/bastion/viaduct meshes never do)", (function()
	for _, d in kitRoot:GetDescendants() do
		if d:IsA("MeshPart") and d.CanCollide and not (d.Parent and (d.Parent.Name == "Hooded_Statue_A" or d.Parent.Name == "Dead_Pine_Snapped" or d.Parent.Name == "Thorn_Twisted")) then return false end
	end
	return true
end)())

-- 9. Open-world landmarks: LandmarkKitRegistry pieces through the same loader, per-role collision, LandmarkWorld frames + carve --
do
	local function near(a: number, b: number) return math.abs(a - b) <= 1e-4 end -- section 8 reuses the name for a count
	local landmarkReg = {}
	local id = newId()
	local w, e = fakeAsset("Bellwood_GiantFace", { { "Shell", V3(90, 60, 6), V3(0, 30, 0) }, { "Shell_2", V3(90, 60, 6), V3(0, 30, 6) },
		{ "Floor", V3(18, 1, 60), V3(0, 0.5, 0) } }, id)
	assets[id] = w
	landmarkReg.Bellwood_GiantFace = e
	setup(registry)
	do -- mac-102: landmark pieces also resolve from the Bellwood, Slice and Saltreach kits (first module wins; a missing module is skipped)
		local regs = { LandmarkKitRegistry = { A = "landmark" }, BellwoodKitRegistry = { A = "bellwood", Reed = "reed" }, SaltreachKitRegistry = { Hull = "hull" } }
		local shared = { FindFirstChild = function(_, n) return if regs[n] then n else nil end }
		local env = table.clone(base)
		env.game = { GetService = function(_, n)
			if n == "ReplicatedStorage" then return { WaitForChild = function() return { WaitForChild = function() return shared end } end } end
			return services[n]
		end }
		env.require = function(n) return regs[n] end
		local K2 = load("src/server/Services/VesperholdKit.luau", env, "VesperholdKit")
		local merged = K2.landmarks()
		check("landmark registry merges the Bellwood, Slice and Saltreach kits, first module wins",
			merged.A == "landmark" and merged.Reed == "reed" and merged.Hull == "hull"
			and table.find(K2.LandmarkModules, "SliceKitRegistry") ~= nil and K2.LandmarkModules[1] == "LandmarkKitRegistry")
	end
	Kit.LandmarkRegistry = landmarkReg
	local PRECISE = Enum.CollisionFidelity.PreciseConvexDecomposition
	local face = Kit.place("Bellwood_GiantFace", CFrame.new(), V3(1, 1, 1), { Fidelity = { Shell = PRECISE } })
	check("landmark pieces resolve from LandmarkKitRegistry", face ~= nil and Kit.has("Bellwood_GiantFace"))
	local shell2, floor = face:FindFirstChild("Bellwood_GiantFace__Shell_2"), face:FindFirstChild("Bellwood_GiantFace__Floor")
	check("Fidelity: a listed role (numbered subs too) collides at that fidelity", shell2.CanCollide and shell2.CollisionFidelity == PRECISE)
	check("Fidelity: an unlisted role never collides", not floor.CanCollide and not floor.CanQuery)

	local W = load("src/server/Services/LandmarkWorld.luau", table.clone(base), "LandmarkWorld")
	local LL = require("../src/shared/LandmarkLayout")
	local bw = LL.Landmarks.Bellwood
	-- The configured colossal pack replaces the hall only when every piece loads. The hall checks below cover that fallback; the
	-- configured pack is checked on its own after the build checks.
	local colossal = bw.Basin.ColossalTemple
	bw.Basin.ColossalTemple = nil
	local fx, fz = LL.front(bw)
	local mouth = W.kitToWorld(bw, { 0, 1, 0 }) - W.kitToWorld(bw, { 0, 0, 0 })
	check("kitToWorld: kit +Y (the mouth) points along LandmarkLayout.front", near(mouth.X, fx) and near(mouth.Z, fz) and near(mouth.Y, 0))
	-- mac-86f: the crown's 108-stud Rubble strip crosses over the bore; its hull put an invisible wall in the tunnel.
	check("crown rubble never collides (its hull spans the bore)", W.Fidelity.Rubble == nil and W.Fidelity.Shell == PRECISE)
	check("kitToWorld: kit +Z is world up", near((W.kitToWorld(bw, { 0, 0, 1 }) - W.kitToWorld(bw, { 0, 0, 0 })).Y, 1))
	local boxes = W.carves(bw)
	local o = bw.Origin
	local lowest, first = math.huge, boxes[1]
	for _, b in boxes do lowest = math.min(lowest, b.CFrame.Position.Y - b.Size.Y / 2) end
	check("carve boxes reach the End floor (35 below the origin) and no deeper than 1 stud under it",
		lowest <= o.Y + bw.Tunnel.End.Z + 0.5 and lowest >= o.Y + bw.Tunnel.End.Z - 1)
	check("carve boxes are at least the walk width and height", first.Size.X >= bw.Tunnel.Width and first.Size.Y >= bw.Tunnel.Height)
	check("carve boxes are level (no tilt)", near(first.CFrame.UpVector.Y, 1))
	-- mac-87: overworld terrain is an 8-stud crust, so the descending bore ran through void (sky showed through the mesh seams).
	-- Rock packs wrap the underground run before the carve, wider and deeper than it, and never reach the written surface.
	W.Height, W.Layout = O.heightAt, LL
	local packs = W.packs(bw)
	local wraps, under = #packs > 0, true
	for _, b in packs do
		local c, h = b.CFrame, b.Size / 2
		for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do
			local top = c:PointToWorldSpace(Vector3.new(sx * h.X, h.Y, sz * h.Z))
			if top.Y > O.heightAt(top.X, top.Z) - 0.5 then under = false end
		end end
		if b.Size.X < bw.Tunnel.Width + 20 or c.Position.Y - h.Y > b.Floor - 9.5 then wraps = false end
	end
	check("rock packs wrap the underground bore (12+ studs of wall, 10 under the floor)", wraps)
	check("rock packs stay under the written surface", under)
	-- mac-88: the hidden basin. Bowl air inside the ellipse up over every rim top, a mud bed at the floor, rock rim cliffs RimRise over
	-- the ground, and the lake (water to Floor + Water) inside the shore.
	local floorY, waterY = LL.basinLevels(bw)
	local fills = W.basin(bw)
	for _, f in W.lake(bw) do table.insert(fills, f) end
	local byMat, inBowl, rimOk, waterOk, bedOk, maxRim = {}, true, true, true, false, -math.huge
	local rimSpan, rimMats, capTop, caps, capOk, flanks, flankOk = {}, {}, {}, 0, true, 0, true
	local dishWater, dishAir, dishOk = 0, 0, true
	for k = 0, 63 do maxRim = math.max(maxRim, LL.rimTop(bw, k / 64 * 2 * math.pi, O.heightAt)) end
	for _, f in fills do
		local m = f.Material.Name
		byMat[m] = (byMat[m] or 0) + 1
		local c, h = f.CFrame, f.Size / 2
		if m == "Air" or m == "Water" then
			for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do
				local q = c:PointToWorldSpace(Vector3.new(sx * h.X, 0, sz * h.Z))
				if LL.basinEllipse(bw, q.X, q.Z, 1) > 1 then if m == "Air" then inBowl = false else waterOk = false end end
			end end
			if m == "Air" and not f.Dish and (c.Position.Y - h.Y > floorY + 0.01 or c.Position.Y + h.Y < maxRim) then inBowl = false end
			if f.Dish then dishAir += 1; if m ~= "Air" or math.abs(c.Position.Y - h.Y - (floorY - bw.Basin.Deep)) > 0.01 then dishOk = false end end
			local bottom = c.Position.Y - h.Y
			local deep = math.abs(bottom - (floorY - bw.Basin.Deep)) < 0.01
			if deep and m == "Water" then dishWater += 1 end
			if m == "Water" and (math.abs(c.Position.Y + h.Y - waterY) > 0.01 or (math.abs(bottom - floorY) > 0.01 and not deep)) then waterOk = false end
			if (m == "Air" and f.Dish) or deep then
				for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do
					local q = c:PointToWorldSpace(Vector3.new(sx * h.X, 0, sz * h.Z))
					if LL.basinEllipse(bw, q.X, q.Z, -bw.Basin.Shelf + 1) > 1 then dishOk = false end
				end end
			end
		elseif m == "Mud" and not f.Rim then
			if math.abs(c.Position.Y + h.Y - floorY) < 0.01 then bedOk = true end
		elseif f.Rim then
			rimMats[m] = true
			local seg = rimSpan[f.Segment] or { lo = math.huge, hi = -math.huge }
			seg.lo, seg.hi = math.min(seg.lo, c.Position.Y - h.Y), math.max(seg.hi, c.Position.Y + h.Y)
			rimSpan[f.Segment] = seg
		elseif f.Cap then
			caps += 1
			local p = c.Position
			if m ~= "LeafyGrass" or p.Y + h.Y < O.heightAt(p.X, p.Z) + bw.Basin.RimRise - 8 then capOk = false end
			capTop[f.Segment] = p.Y - h.Y
		elseif f.Wedge then
			flanks += 1
			-- WedgePart convention: high edge at +Z (toward the rim), low edge at -Z (out over the forest floor)
			local hiEdge, loEdge = c:PointToWorldSpace(Vector3.new(0, h.Y, h.Z)), c:PointToWorldSpace(Vector3.new(0, -h.Y, -h.Z))
			if LL.basinEllipse(bw, hiEdge.X, hiEdge.Z, bw.Basin.Thick + 1) > 1.001 or LL.basinEllipse(bw, loEdge.X, loEdge.Z, bw.Basin.Thick) < 1
				or loEdge.Y > O.heightAt(loEdge.X, loEdge.Z) - 1 or hiEdge.Y < O.heightAt(hiEdge.X, hiEdge.Z) + bw.Basin.RimRise - 14 then flankOk = false end
		end
	end
	for k, seg in rimSpan do
		if seg.lo > floorY - 15 or not capTop[k] or math.abs(seg.hi - capTop[k]) > 0.01 then rimOk = false end
	end
	local nMats = 0
	for _ in rimMats do nMats += 1 end
	check("basin bowl: air strips inside the shore, from the floor up over every rim top", (byMat.Air or 0) >= 20 and inBowl)
	-- mac-101: abutting air strips turned 4 degrees off the voxel grid each covered only part of a seam voxel, and an Air FillBlock keeps
	-- what it does not cover, so 83 slivers of the old ground floated in the Hollow (one showed in the tunnel-exit reveal). Neighbouring
	-- strips must overlap by a voxel's span across the seam, so every seam voxel sits wholly inside one strip.
	do
		local fx, fz = LL.front(bw)
		local span = 4 * (math.abs(fx) + math.abs(fz))
		local groups = {}
		for _, f in fills do
			if f.Material.Name == "Air" and not f.Wedge then
				local key = (if f.Dish then "dish" else "bowl") .. string.format("%.2f", f.CFrame.Position.Y)
				groups[key] = groups[key] or {}
				table.insert(groups[key], f)
			end
		end
		local worst, pairs_ = math.huge, 0
		for _, g in groups do
			table.sort(g, function(a, b) return a.CFrame.Position.X * fx + a.CFrame.Position.Z * fz < b.CFrame.Position.X * fx + b.CFrame.Position.Z * fz end)
			for i = 2, #g do
				local a, b = g[i - 1], g[i]
				local du = math.abs((b.CFrame.Position - a.CFrame.Position):Dot(Vector3.new(fx, 0, fz)))
				worst = math.min(worst, (a.Size.Z + b.Size.Z) / 2 - du)
				pairs_ += 1
			end
		end
		check(string.format("basin air strips overlap a voxel's span at every seam (worst %.2f of %.2f studs, %d seams)", worst, span, pairs_), pairs_ > 20 and worst >= span)
	end
	check("basin bed: a mud layer topped at the floor", bedOk)
	-- mac-89: the first rim was one dark rock wall standing on open meadow (captures/mac/bellwood_face/ingame_basin_aerial_before.jpg).
	check("basin rim: strata cliffs from under the floor up to a grass cap, in 2+ stone kinds", rimOk and nMats >= 2 and #(function() local n = {} for k in rimSpan do table.insert(n, k) end return n end)() >= 64)
	check("basin rim: a leafy grass cap on every segment, RimRise over the ground", caps >= 64 and capOk)
	-- Bellwood terrain defects (22 Nov): regular black stripes round the rim, a dark vertical streak on the left cliff, floating vegetation.
	do
		local rimFills = {}
		for _, f in W.basin(bw) do
			if f.Rim then rimFills[f.Segment] = rimFills[f.Segment] or {}; table.insert(rimFills[f.Segment], f) end
		end
		local nSeg = 0
		for _ in rimFills do nSeg += 1 end
		local DARK = { Basalt = true, Slate = true }
		local function matAt(k: number, y: number): string
			for _, f in rimFills[k] do
				if y >= f.CFrame.Position.Y - f.Size.Y / 2 and y < f.CFrame.Position.Y + f.Size.Y / 2 then return f.Material.Name end
			end
			return "?"
		end
		local lo, hi = floorY - 16, floorY + 20
		local darkRun, darkTotal, rows, rowDark, seqs, thick = 0, 0, 0, {}, {}, {}
		for k = 0, nSeg - 1 do
			local run, sig = 0, {}
			table.sort(rimFills[k], function(a, b) return a.CFrame.Position.Y < b.CFrame.Position.Y end)
			for _, f in rimFills[k] do thick[math.floor(f.Size.Y * 2)] = true end
			for y = lo, hi - 1 do
				local m = matAt(k, y + 0.5)
				table.insert(sig, m)
				if DARK[m] then run += 1; darkTotal += 1; rowDark[y] = (rowDark[y] or 0) + 1; darkRun = math.max(darkRun, run) else run = 0 end
			end
			seqs[table.concat(sig, ",")] = true
		end
		local distinctSeqs, distinctThick, worstRow = 0, 0, 0
		for _ in seqs do distinctSeqs += 1 end
		for _ in thick do distinctThick += 1 end
		for _, n in rowDark do worstRow = math.max(worstRow, n / nSeg) end
		check("rim strata: no continuous dark band wider than 4 studs (" .. darkRun .. ")", darkRun <= 4)
		check("rim strata: dark stone (Slate, Basalt) is under 30% of the rim face", darkTotal / (nSeg * (hi - lo)) < 0.30)
		check("rim strata: no height row is more than 40% dark round the ring (" .. string.format("%.2f", worstRow) .. ")", worstRow <= 0.40)
		check("rim strata: the bands vary round the ring (" .. distinctSeqs .. " layer sequences, " .. distinctThick .. " thicknesses)", distinctSeqs >= 12 and distinctThick >= 5)
		local mats = {}
		for k = 0, nSeg - 1 do for _, f in rimFills[k] do mats[f.Material.Name] = true end end
		check("rim strata: Slate/Rock/Basalt mixed with Ground/Mud/Grass ledges", mats.Rock and mats.Ground and mats.Mud and mats.Grass and mats.Slate)
		-- mac-92 Play capture: Limestone's large pale texture read as camouflage blotches across the rim
		check("rim strata: no pale blotchy stone (Limestone, Sand, Sandstone, Salt, Snow)",
			not (mats.Limestone or mats.Sand or mats.Sandstone or mats.Salt or mats.Snow))
		-- a vertical streak is a segment whose layers differ from both neighbours, which agree with each other
		local streaks, maxJump = 0, 0
		for k = 0, nSeg - 1 do
			local a, b = (k - 1) % nSeg, (k + 1) % nSeg
			local dA, dB, dAB = 0, 0, 0
			for y = lo, hi - 1 do
				local m, ma, mb = matAt(k, y + 0.5), matAt(a, y + 0.5), matAt(b, y + 0.5)
				if m ~= ma then dA += 1 end
				if m ~= mb then dB += 1 end
				if ma ~= mb then dAB += 1 end
			end
			if dA > 8 and dB > 8 and dAB < dA / 2 then streaks += 1 end
			local fa, fb = rimFills[k], rimFills[b]
			for i = 1, math.min(#fa, #fb) - 2 do -- the top bands absorb the rim top's own wobble
				maxJump = math.max(maxJump, math.abs((fa[i].CFrame.Position.Y + fa[i].Size.Y / 2) - (fb[i].CFrame.Position.Y + fb[i].Size.Y / 2)))
			end
		end
		check("rim strata: no isolated segment forms a vertical streak (" .. streaks .. ")", streaks == 0)
		check("rim strata: band tops move smoothly from segment to segment (max jump " .. string.format("%.2f", maxJump) .. ")", maxJump <= 1.5)
		-- vegetation anchors: LandmarkLayout.carvedSurface follows the written rim slope (so a build before or after the carve lands on it)
		local flatOk, slopes = true, 0
		for _, f in W.basin(bw) do
			if f.Wedge then
				local h = f.Size / 2
				local hiE, loE = f.CFrame:PointToWorldSpace(Vector3.new(0, h.Y, h.Z)), f.CFrame:PointToWorldSpace(Vector3.new(0, -h.Y, -h.Z))
				for _, t in { 0.1, 0.3, 0.5 } do
					local px, pz = hiE.X + (loE.X - hiE.X) * t, hiE.Z + (loE.Z - hiE.Z) * t
					local py = hiE.Y + (loE.Y - hiE.Y) * t
					local want = math.max(py, O.heightAt(px, pz) + 2)
					local got = LL.carvedSurface(px, pz, O.heightAt)
					slopes += 1
					if not got or math.abs(got - want) > 4 then flatOk = false end
				end
			end
		end
		check("vegetation ground: carvedSurface follows the rim slope wedges within 4 studs (" .. slopes .. " samples)", flatOk and slopes >= 192)
		local cc = LL.basinCentre(bw)
		check("vegetation ground: carvedSurface is the lake bed in the bowl and nil far from the basin",
			LL.carvedSurface(cc.X, cc.Z, O.heightAt) == floorY and LL.carvedSurface(cc.X + 5000, cc.Z, O.heightAt) == nil)
	end
	check("basin rim: a grass slope from the rim top down under the forest floor outside", flanks >= 64 and flankOk)
	check("basin lake: water from the floor to Floor + Water, inside the shore", (byMat.Water or 0) >= 20 and waterOk)
	-- mac-89: a 2.5-stud lake showed the bed's voxel ridges as dark dashes. The middle deepens by Deep, Shelf studs in from the shore.
	-- water does not replace solid voxels (mac-89 Play check), so the dish is cut to air first, then filled
	local order, firstAir, firstDeep = W.lake(bw), nil, nil
	for i, f in order do
		if f.Dish and not firstAir then firstAir = i end
		if f.Material.Name == "Water" and math.abs(f.CFrame.Position.Y - f.Size.Y / 2 - (floorY - bw.Basin.Deep)) < 0.01 and not firstDeep then firstDeep = i end
	end
	check("basin lake: a deeper middle Shelf studs in from the shore, cut to air before the water, on the voxel grid",
		dishWater >= 10 and dishAir == dishWater and dishOk and firstAir ~= nil and firstDeep ~= nil and firstAir < firstDeep and (floorY - bw.Basin.Deep) % 4 == 0)
	local route = W.carves(bw)
	local far = route[#route].CFrame.Position
	check("the carve runs on through the passage into the basin", LL.basinEllipse(bw, far.X, far.Z) < 1)

	-- build(): pieces at the foot frames, carve only after the region is ready, nothing carved when no piece loads.
	local fills, readyAsked = 0, nil
	local env = table.clone(base)
	local fillOrder, wedges = {}, 0
	local wsAttributes = {}
	-- Terrain.Bounds[area] (win-133): the XZ box round every fill made after waitReady(area), since build() writes a landmark's
	-- terrain straight after asking. Inside: each fill, padded by the 4-stud voxel it may touch, lies in box; tight: and the box ends
	-- no more than 32 studs past them.
	local ws = { Terrain = { Bounds = {}, Area = "", Solids = {},
		Grow = function(t, cf, size, m)
			local b = t.Bounds[t.Area] or { math.huge, math.huge, -math.huge, -math.huge }
			t.Bounds[t.Area] = b
			local x, _, z, r00, r01, r02, _, _, _, r20, r21, r22 = cf:GetComponents()
			local ex = (math.abs(r00) * size.X + math.abs(r01) * size.Y + math.abs(r02) * size.Z) / 2
			local ez = (math.abs(r20) * size.X + math.abs(r21) * size.Y + math.abs(r22) * size.Z) / 2
			b[1], b[2], b[3], b[4] = math.min(b[1], x - ex), math.min(b[2], z - ez), math.max(b[3], x + ex), math.max(b[4], z + ez)
			if m.Name ~= "Water" and m.Name ~= "Air" then -- every solid write's XZ box and top, for the Shen arena check (section 9)
				local r10, r11, r12 = select(7, cf:GetComponents())
				local ey = (math.abs(r10) * size.X + math.abs(r11) * size.Y + math.abs(r12) * size.Z) / 2
				table.insert(t.Solids, { x - ex, z - ez, x + ex, z + ez, cf.Y + ey, cf.Y - ey, { CFrame = cf, Size = size } })
			end
		end,
		Inside = function(t, area, box, tight)
			local b = t.Bounds[area]
			return b ~= nil and box ~= nil and b[1] - 4 >= box.X0 and b[2] - 4 >= box.Z0 and b[3] + 4 <= box.X1 and b[4] + 4 <= box.Z1
				and (not tight or (box.X0 >= b[1] - 32 and box.Z0 >= b[2] - 32 and box.X1 <= b[3] + 32 and box.Z1 <= b[4] + 32))
		end,
		FillBlock = function(t, cf, size, m) fills += 1; table.insert(fillOrder, m.Name); t:Grow(cf, size, m) end,
		FillWedge = function(t, cf, size, m) fills += 1; wedges += 1; table.insert(fillOrder, m.Name); t:Grow(cf, size, m) end,
		FillBall = function(t, c, r, m) fills += 1; table.insert(fillOrder, m.Name); t:Grow(CFrame.new(c), Vector3.new(2 * r, 2 * r, 2 * r), m) end,
		FillCylinder = function(t, cf, h, r, m) fills += 1; table.insert(fillOrder, m.Name); t:Grow(cf, Vector3.new(2 * r, h, 2 * r), m) end },
		SetAttribute = function(_, k, v) wsAttributes[k] = v end }
	env.game = { GetService = function(_, n) if n == "Workspace" then return ws end return services[n] end }
	local waits = 0
	env.task = { spawn = function(f) f() end, wait = function() waits += 1; return 0 end }
	local W2 = load("src/server/Services/LandmarkWorld.luau", env, "LandmarkWorld")
	local placedAt = {}
	local scaleAt = {}
	W2.Kit = (function() -- Placements: no new local here, this function is at Luau's 200-local limit; later sections wrap W2.Kit
		local list = {}
		return { Placements = list, place = function(piece, frame, scale, opts)
			placedAt[piece] = frame; scaleAt[piece] = scale
			table.insert(list, { Piece = piece, Frame = frame, Scale = scale, Opts = opts })
			local m = Instance.new("Model"); m.Name = piece; m:PivotTo(frame); return m
		end }
	end)()
	W2.Layout = LL
	W2.Height = O.heightAt
	W2.Textures = { Smoke = "rbxassetid://1", Leaf = "rbxassetid://2", GithubWind = "rbxassetid://4" }
	W2.Audio = { BasinWaterfall = "rbxassetid://3" }
	local forest = Instance.new("Folder")
	-- only Bellwood's ground is ready: the other landmarks (Amberfall's bridge) write no terrain into these counts
	W2.build({ Forest = forest }, function(area)
		ws.Terrain.Area = area
		if area ~= "Landmark_Bellwood" then return false end
		readyAsked = area
		return true
	end)
	check("Bellwood's hall build writes all its terrain inside its TerrainBox", ws.Terrain:Inside("Landmark_Bellwood", bw.TerrainBox, false))
	local lm = forest:FindFirstChild("Landmark_Bellwood")
	local footW = W2.frame(bw) * CFrame.new(bw.Pieces.Face.Foot.X, bw.Pieces.Face.Foot.Y, bw.Pieces.Face.Foot.Z)
	check("build places every piece in the region folder", lm ~= nil and lm:FindFirstChild("Bellwood_GiantFace") and lm:FindFirstChild("Bellwood_GiantCrown"))
	check("Bellwood streams Persistent (no 2,466-part block arriving mid-walk)", lm ~= nil and lm.ModelStreamingMode == Enum.ModelStreamingMode.Persistent)
	check("pieces sit at origin * yaw * Foot", placedAt.Bellwood_GiantFace and (placedAt.Bellwood_GiantFace.Position - footW.Position).Magnitude < 1e-3)
	-- mac-90: the Sunken Temple hall stands in the lake, its front (model +Z) toward the passage exit, in the right half of the exit view.
	local T = bw.Basin.Temple
	local hall = placedAt.Bellwood_TempleHall
	local spot = LL.templeSpot(bw)
	local exitW = W2.kitToWorld(bw, bw.Tunnel.Passage[#bw.Tunnel.Passage])
	local hallOk = hall ~= nil and lm:FindFirstChild("Bellwood_TempleHall") ~= nil
	if hall then
		local origin = hall * CFrame.new(-T.Foot.X, -T.Foot.Y, -T.Foot.Z)
		local toExit = Vector3.new(exitW.X - origin.X, 0, exitW.Z - origin.Z).Unit
		local view = Vector3.new(spot.X - exitW.X, 0, spot.Z - exitW.Z).Unit
		local c = LL.basinCentre(bw)
		local look = Vector3.new(c.X - exitW.X, 0, c.Z - exitW.Z).Unit
		local right = look:Cross(Vector3.yAxis)
		local ang = math.deg(math.acos(math.clamp(view:Dot(look), -1, 1)))
		hallOk = hallOk and (origin.Position - Vector3.new(spot.X, spot.Y, spot.Z)).Magnitude < 1e-3
			and origin.LookVector:Dot(-toExit) > 0.999 -- model +Z = -LookVector faces the exit
			and math.abs(origin.UpVector.Y - 1) < 1e-6 and view:Dot(right) > 0 and ang >= 6 and ang <= 30
	end
	check("temple hall stands at its spot facing the passage exit, right of centre in the exit view", hallOk)
	check("temple collision: stone platform precise, lacquer frame default, roofs never collide",
		W2.Fidelity.Stone == Enum.CollisionFidelity.PreciseConvexDecomposition and W2.Fidelity.Lacquer == Enum.CollisionFidelity.Default
		and W2.Fidelity.Tiles == nil and W2.Fidelity.Soffit == nil)
	-- mac-91: the gate towers stand on the left of the exit view, front (model +Z) to the basin centre, stair climbing to the shore.
	local G = bw.Basin.Gate
	local gate = placedAt.Bellwood_GateTowers
	local gspot = LL.gateSpot(bw)
	local gateFoot = Vector3.new(gspot.X, gspot.Y + 3, gspot.Z)
	check("built basin supplies its carved floor to the fall guard",
		W2.lowerFloorAt({ Forest = forest }, gateFoot) == floorY - bw.Basin.Deep)
	local bore = W2.kitToWorld(bw, bw.Tunnel.Path[5])
	check("the underground bore supplies its local floor to the fall guard",
		math.abs((W2.lowerFloorAt({ Forest = forest }, bore) or math.huge) - (bore.Y - 8.5)) < 0.01)
	check("landmark fall guard excludes an unbuilt basin and points outside the cavity",
		W2.lowerFloorAt({}, gateFoot) == nil and W2.lowerFloorAt({ Forest = forest }, gateFoot + Vector3.new(500, 0, 0)) == nil)
	local gateOk = gate ~= nil and lm:FindFirstChild("Bellwood_GateTowers") ~= nil
	local gframe = W2.gateFrame(bw)
	if gate then
		local origin = gate * CFrame.new(-G.Foot.X, -G.Foot.Y, -G.Foot.Z)
		local c = LL.basinCentre(bw)
		local toCentre = Vector3.new(c.X - origin.X, 0, c.Z - origin.Z).Unit
		local view = Vector3.new(gspot.X - exitW.X, 0, gspot.Z - exitW.Z).Unit
		local look = Vector3.new(c.X - exitW.X, 0, c.Z - exitW.Z).Unit
		local right = look:Cross(Vector3.yAxis)
		local ang = math.deg(math.acos(math.clamp(view:Dot(look), -1, 1)))
		gateOk = gateOk and (origin.Position - Vector3.new(gspot.X, gspot.Y, gspot.Z)).Magnitude < 1e-3
			and origin.LookVector:Dot(-toCentre) > 0.999 -- model +Z = -LookVector faces the basin centre
			and math.abs(origin.UpVector.Y - 1) < 1e-6 and view:Dot(right) < 0 and ang >= 6 and ang <= 35
	end
	check("gate towers stand at their spot facing the basin centre, left of centre in the exit view", gateOk)
	check("gate towers are placed at the layout's Scale (mac-99)", scaleAt.Bellwood_GateTowers == Vector3.one * (G.Scale or 1) and (G.Scale or 1) > 1)
	do (function()
		-- mac-102: the reveal's foreground (bellwood_3 concept) — rocks, a wreck, a log and reeds in the lake between the exit and the temple.
		local S = bw.Basin.Shallows or {}
		local folder = lm:FindFirstChild("Shallows")
		local floorY0, water = LL.basinLevels(bw)
		local exitW2 = W2.kitToWorld(bw, bw.Tunnel.Passage[#bw.Tunnel.Passage])
		local c = LL.basinCentre(bw)
		local look = Vector3.new(c.X - exitW2.X, 0, c.Z - exitW2.Z).Unit
		local blockers = {}
		-- with its causeway bays (win-132): the branch fill widens under them, so this is the widest the approach gets
		for _, f in W2.colossalApproach(bw, W2.templeFrame(bw, colossal), colossal.Approach) do table.insert(blockers, f) end
		for _, f in W2.gateFills(bw) do table.insert(blockers, f) end
		for _, f in W2.routeFills(bw) do table.insert(blockers, f) end
		local function clearance(p: Vector3): number -- XZ distance from p to the nearest causeway / stair / route box
			local best = math.huge
			for _, f in blockers do
				local q = f.CFrame:PointToObjectSpace(p)
				local dx, dz = math.max(math.abs(q.X) - f.Size.X / 2, 0), math.max(math.abs(q.Z) - f.Size.Z / 2, 0)
				best = math.min(best, math.sqrt(dx * dx + dz * dz))
			end
			return best
		end
		local regs = {}
		for _, n in { "LandmarkKitRegistry", "BellwoodKitRegistry", "SliceKitRegistry", "SaltreachKitRegistry" } do
			table.insert(regs, require("../src/shared/" .. n))
		end
		local placedOk, lakeOk, clearOk, viewOk, seatOk, collideOk, artOk = true, true, true, true, true, true, true
		local gp = Vector3.new(gspot.X, 0, gspot.Z)
		local right2 = look:Cross(Vector3.yAxis)
		local floatNear, floatLeft, floatRight = 0, 0, 0
		for _, s in S do
			local frame = W2.shallowsFrame(bw, s)
			local hit = nil
			for _, p in W2.Kit.Placements do if p.Piece == s.Model and (p.Frame.Position - frame.Position).Magnitude < 1e-3 then hit = p end end
			placedOk = placedOk and hit ~= nil and hit.Scale == Vector3.one * s.Scale and (frame.Position - W2.shallowsFrame(bw, s).Position).Magnitude < 1e-6
			local p = frame.Position
			lakeOk = lakeOk and LL.basinEllipse(bw, p.X, p.Z, -s.R) < 1
			clearOk = clearOk and clearance(p) >= s.R + 2 and (Vector3.new(p.X, 0, p.Z) - gp).Magnitude >= G.Radius + s.R
			local to = Vector3.new(p.X - exitW2.X, 0, p.Z - exitW2.Z)
			-- 50: the reveal camera (FOV 70, 16:9) spans about 51 degrees either side of its look
			viewOk = viewOk and math.deg(math.acos(math.clamp(to.Unit:Dot(look), -1, 1))) <= 50 and to.Magnitude <= 320
			local bed = if LL.basinEllipse(bw, p.X, p.Z, -bw.Basin.Shelf) < 1 then floorY0 - bw.Basin.Deep else floorY0
			if s.Float ~= nil then
				-- lotus / lily pads float: foot just over the water surface on the dish or the shelf alike, and never a Lift as well
				seatOk = seatOk and s.Lift == nil and math.abs(p.Y - (water + s.Float)) < 1e-6 and s.Float >= -0.5 and s.Float <= 2.5
				if to.Magnitude <= 120 then floatNear += 1 end
				if to:Dot(right2) > 0 then floatRight += 1 else floatLeft += 1 end
			else
				seatOk = seatOk and math.abs(p.Y - (bed + s.Lift)) < 1e-6 and s.Lift >= -2 and p.Y < water
			end
			local fid = hit and hit.Opts and hit.Opts.Fidelity
			collideOk = collideOk and fid ~= nil and fid.Stone ~= nil and fid.Bark ~= nil and fid.Hull ~= nil and fid.Blades == nil and fid.Heads == nil
				and fid.Pad == nil and fid.Petals == nil and fid.Leaf == nil and fid.Stem == nil and fid.Bud == nil
			local known = false
			for _, r in regs do known = known or r[s.Model] ~= nil end
			artOk = artOk and known
		end
		check("lake scatter: at least six uploaded kit pieces, each placed at shallowsFrame and its Scale in the Shallows model",
			#S >= 6 and folder ~= nil and #folder:GetChildren() == #S and placedOk and artOk)
		check("lake scatter: inside the shore, clear of the causeways, the gate stair and the gate", lakeOk and clearOk)
		-- Shen's arena: no scatter piece stands in the fight box (its footprint circle against the box, world axes)
		local A2, arenaClear = O.shenLake().Arena, true
		for _, s in S do
			local p = W2.shallowsFrame(bw, s).Position
			local dx = math.max(math.abs(p.X - A2.Center.X) - A2.Size.X / 2, 0)
			local dz = math.max(math.abs(p.Z - A2.Center.Z) - A2.Size.Z / 2, 0)
			-- The wide ring (AsuraWideLake) closes round some of them: they sink (tools/test_wide_lake.luau, LandmarkWorld.sinks).
			arenaClear = arenaClear and (A2.Radius ~= nil or math.sqrt(dx * dx + dz * dz) >= s.R)
		end
		check("lake scatter: every piece's footprint clear of Shen's arena box", arenaClear)
		check("lake scatter: within 50 degrees of the exit's view of the basin centre and 320 studs of the exit", viewOk)
		check("lake scatter: on the lake or dish bed + Lift, foot under the water", seatOk)
		check("lake scatter: rocks, logs and the hull collide, reeds, lotus and lily pads never do", collideOk)
		-- bellwood_3: lotus and lily pads fill the exit eye's lake foreground on both sides of the walk to the temple
		check("lake scatter: six or more floating lotus / lily pieces within 120 studs of the exit, some each side of its view",
			floatNear >= 6 and floatLeft >= 2 and floatRight >= 2)
		-- bellwood_3: red maple leaves drift on the foreground water among the pads, on both sides of the walk (win-105)
		local mapleNear, mapleLeft, mapleRight = 0, 0, 0
		for _, s in S do
			if string.sub(s.Model, 1, 13) == "Bellwood_Mapl" and s.Float ~= nil then
				local p = W2.shallowsFrame(bw, s).Position
				local to = Vector3.new(p.X - exitW2.X, 0, p.Z - exitW2.Z)
				if to.Magnitude <= 120 then mapleNear += 1 end
				if to:Dot(right2) > 0 then mapleRight += 1 else mapleLeft += 1 end
			end
		end
		check("lake scatter: three or more floating red maple leaf drifts within 120 studs of the exit, some each side of its view",
			mapleNear >= 3 and mapleLeft >= 1 and mapleRight >= 1)
		-- mac-102: Reed_Clump_B's first upload (120166223011291) renders candy-striped heads; only the re-baked upload may stand in the lake
		local reedB = false
		for _, s in S do reedB = reedB or s.Model == "Reed_Clump_B" end
		local bwReg = require("../src/shared/BellwoodKitRegistry")
		local heads = bwReg.Reed_Clump_B and bwReg.Reed_Clump_B.Reed_Clump_B__Heads
		check("lake scatter: Reed_Clump_B stands in the lake only as its re-baked upload",
			not reedB or (heads ~= nil and heads.Asset ~= "rbxassetid://120166223011291"))
	end)() end
	do -- own function scope: this section is near Luau's 200-local limit
	(function()
		-- Basin accent lights: warm, shadowless, on invisible anchored parts at the hall's eave/doorway and the gate's niches/lintel.
		local lights = lm:FindFirstChild("BasinLights")
		local nLights, allInside, allWarm, partsOk, perModel = 0, true, true, true, { Temple = 0, Gate = 0 }
		local tFrame, gFrame = W2.templeFrame(bw), W2.gateFrame(bw)
		for _, part in if lights then lights:GetChildren() else {} do
			local light = part:FindFirstChildWhichIsA("PointLight")
			nLights += 1
			partsOk = partsOk and part.Anchored == true and part.CanCollide == false and part.CanQuery == false and part.CanTouch == false
				and part.Transparency == 1 and part.CastShadow == false and light ~= nil
			local p = part.Position
			allInside = allInside and LL.basinEllipse(bw, p.X, p.Z) < 1
			if light then
				allWarm = allWarm and light.Shadows == false and light.Range >= 18 and light.Range <= 40 and light.Brightness > 0 and light.Brightness <= 3
					and light.Color.R > light.Color.G and light.Color.G > light.Color.B
			end
			local kind = part:GetAttribute("For")
			if perModel[kind] ~= nil then perModel[kind] += 1 end
			local frame = if kind == "Temple" then tFrame else gFrame
			local r = if kind == "Temple" then T.Radius else G.Radius
			allInside = allInside and (frame.Position - p).Magnitude <= r * 1.2
		end
		check("basin lights: 4..12 in total (budget 12), some at the hall and some at the gate", nLights >= 4 and nLights <= 12 and perModel.Temple >= 2 and perModel.Gate >= 2)
		check("basin lights: all inside the basin ellipse and within their landmark's footprint", nLights > 0 and allInside)
		check("basin lights: warm amber, shadowless, range 18-40, modest brightness", nLights > 0 and allWarm)
		check("basin lights: parts invisible, anchored, CanCollide/CanQuery/CanTouch false", nLights > 0 and partsOk)
		check("basin lights: none are night-only lanterns (always-on daytime accent)", lights ~= nil and #lights:GetDescendants() == nLights * 2)
	end)()
	end
	check("gate collision: stone stair precise, shared root mesh cannot bridge the stair",
		W2.Fidelity.Stone == Enum.CollisionFidelity.PreciseConvexDecomposition and W2.Fidelity.Root == nil
		and W2.Fidelity.Tiles == nil and W2.Fidelity.Soffit == nil and W2.Fidelity.Ribbon == nil and W2.Fidelity.Roots == nil)
	-- The landing (Landing over the pivot) meets a terrain ledge that runs back to the rim; a footing fills the deep dish under the
	-- steps and towers up to the lake bed so nothing hangs over the dish.
	do
	(function()
		local frame = CFrame.new(60, 150, -38) * CFrame.Angles(0, math.rad(18), 0)
		local model = W2.colossalTempleCollision(frame)
		-- mac-96 Play log: per-tread boxes hitched the walk at every riser (speed 22 -> 9); the stair collides as one smooth ramp in
		-- eight segments, each top on the tread midline (rise .88, run 2.35), end to end, ending a half tread under the hall floor.
		local ramps, smooth, lastTop, lastEnd = 0, true, nil, nil
		for s = 0, 7 do
			local ramp = model:FindFirstChild("StairRamp" .. s)
			if not ramp then smooth = false; continue end
			ramps += 1
			local lo = frame:PointToObjectSpace((ramp.CFrame * CFrame.new(0, 1, ramp.Size.Z / 2 - 0.1)).Position)
			local hi = frame:PointToObjectSpace((ramp.CFrame * CFrame.new(0, 1, -ramp.Size.Z / 2 + 0.1)).Position)
			for _, p in { lo, hi } do
				smooth = smooth and math.abs(p.Y - (0.60 + (257 - p.Z) / 2.35 * 0.88)) < 0.02 and math.abs(p.X) < 1e-3
			end
			smooth = smooth and (lastEnd == nil or (lo - lastEnd).Magnitude < 0.05) and ramp.Size.X > 40
				and ramp.CanCollide and ramp.CanQuery and not ramp.CanTouch and ramp.Anchored and ramp.Transparency == 1
			lastEnd, lastTop = hi, hi.Y
		end
		local deck = model:FindFirstChild("HallFloor")
		check("colossal Temple stair collides as eight continuous ramp segments on the tread midline, no per-tread boxes",
			ramps == 8 and smooth and model:FindFirstChild("Tread000") == nil)
		check("colossal Temple stair meets the hall floor within one tread rise", deck ~= nil and lastTop ~= nil
			and math.abs(frame:ToObjectSpace(deck.CFrame).Y + deck.Size.Y / 2 - lastTop) <= .88)
		local original = W2.Kit
		local allReady = false
		bw.Basin.ColossalTemple = { Model = "ColossalTest", Across = 30, Along = -115, Lift = 2,
			Pieces = {
				{ Model = "ColossalTestBody", X = 0, Y = 0, Z = 0, Foot = { X = 0, Y = 0, Z = 0 } },
				{ Model = "ColossalTestGuardian", X = 40, Y = 16, Z = 201, Foot = { X = 0, Y = 0, Z = 0 } },
			},
		}
		W2.Kit = { place = function(piece, pose, scale, options)
			if piece == "ColossalTestGuardian" and not allReady then return nil end
			return original.place(piece, pose, scale, options)
		end }
		local testFolder = Instance.new("Folder")
		W2.build({ Forest = testFolder }, function() return false end)
		local failedLandmark = testFolder:FindFirstChild("Landmark_Bellwood")
		check("an incomplete colossal pack keeps the original hall and discards partial art", failedLandmark ~= nil
			and failedLandmark:FindFirstChild("ColossalTest") == nil and failedLandmark:FindFirstChild("Bellwood_TempleHall") ~= nil)
		allReady = true
		testFolder = Instance.new("Folder")
		W2.build({ Forest = testFolder }, function() return false end)
		local readyLandmark = testFolder:FindFirstChild("Landmark_Bellwood")
		local pack = readyLandmark and readyLandmark:FindFirstChild("ColossalTest")
		check("a complete colossal pack is assembled with separate collision and replaces the old hall", pack ~= nil
			and pack:FindFirstChild("ColossalTempleCollision") ~= nil
			and readyLandmark:FindFirstChild("Bellwood_TempleHall") == nil)
		W2.Kit = original
		bw.Basin.ColossalTemple = nil
	end)()
	end
	local gfills = W2.gateFills(bw)
	local rfills = W2.routeFills(bw)
	local landingTop = gspot.Y + G.Landing
	local ledgeOk, footOk = false, false
	local function contains(f, p)
		local lp = f.CFrame:PointToObjectSpace(p)
		return math.abs(lp.X) <= f.Size.X / 2 + 1e-3 and math.abs(lp.Y) <= f.Size.Y / 2 + 1e-3 and math.abs(lp.Z) <= f.Size.Z / 2 + 1e-3
	end
	for _, f in gfills do
		local top = f.CFrame.Position.Y + f.Size.Y / 2
		local back = gframe:PointToWorldSpace(Vector3.new(0, 0, G.Back - 1))
		local behind = f.CFrame:PointToWorldSpace(Vector3.new(0, 0, f.Size.Z / 2)) -- the far end (lookAt keeps +Z backward)
		local farEnd = gframe:PointToWorldSpace(Vector3.new(0, 0, G.Back - 18))
		if math.abs(top - landingTop) <= 1.5 and contains(f, Vector3.new(back.X, top - 0.5, back.Z))
			and contains(f, Vector3.new(farEnd.X, top - 0.5, farEnd.Z)) then ledgeOk = true end
		local step = gframe:PointToWorldSpace(Vector3.new(0, 0, G.Steps))
		local tw = gframe:PointToWorldSpace(Vector3.new(13 * (G.Scale or 1), 0, 0)) -- a tower foot, at the kit's Scale
		if math.abs(top - floorY) < 1e-3 and f.Material.Name ~= "Air" and f.Material.Name ~= "Water"
			and contains(f, Vector3.new(step.X, floorY - bw.Basin.Deep, step.Z)) and contains(f, Vector3.new(tw.X, floorY - bw.Basin.Deep, tw.Z)) then footOk = true end
	end
	check("gate landing meets a terrain ledge (top within 1.5) that runs back from the stair", ledgeOk)
	-- Enlarged basin (22 Nov): the gate stands in the lake, so the route's causeway carries that ledge on to the shore, up a switchback and
	-- onto the rim cap. Every route sample (causeway, treads, landings) must stand on a footing whose surface is within 1.5 studs, and the
	-- lowest fill reaches under the lake dish so nothing hangs.
	do
		local route = LL.route(bw, O.heightAt)
		local function surface(f: any, p: Vector3): number?
			local lp = f.CFrame:PointToObjectSpace(p)
			if math.abs(lp.X) > f.Size.X / 2 + 1e-3 or math.abs(lp.Z) > f.Size.Z / 2 + 1e-3 then return nil end
			if f.Wedge then return f.CFrame.Position.Y - f.Size.Y / 2 + f.Size.Y * (lp.Z + f.Size.Z / 2) / f.Size.Z end -- high edge at +Z
			return f.CFrame.Position.Y + f.Size.Y / 2
		end
		local covered, total, worst, deep = 0, 0, 0, math.huge
		for _, f in rfills do deep = math.min(deep, f.CFrame.Position.Y - f.Size.Y / 2) end
		for _, p in route.Points do
			if p.Kind == "causeway" or p.Kind == "leg" or p.Kind == "landing" then
				total += 1
				local best: number? = nil
				for _, f in rfills do
					local y = surface(f, Vector3.new(p.X, f.CFrame.Position.Y, p.Z))
					if y and (best == nil or math.abs(y - p.Y) < math.abs(best - p.Y)) then best = y end
				end
				if best and math.abs(best - p.Y) <= 1.5 then covered += 1 else worst = math.max(worst, best and math.abs(best - p.Y) or 99) end
			end
		end
		check(string.format("route fills carry every causeway, tread and landing sample within 1.5 studs (%d/%d, worst miss %.1f)", covered, total, worst), covered == total and total > 60)
		check("route footings reach under the lake dish", deep <= floorY - bw.Basin.Deep - 3)
		local lanterns = W2.routeLanterns(bw)
		check("a lantern on each switchback landing (not the top one)", #lanterns == #route.Landings - 1 and #lanterns >= 2)
		local rWedges = 0
		for _, f in rfills do if f.Wedge then rWedges += 1 end end
		check("one wedge per leg, treads dirt-topped", rWedges == #route.Legs)
	end
	check("gate footing fills the deep dish under the steps and towers up to the lake bed", footOk)
	local lastRock, lastAir = 0, 0
	for i = 1, #fillOrder - #gfills - #rfills do local m = fillOrder[i]; if m == "Rock" then lastRock = i elseif m == "Air" then lastAir = i end end
	check("pack, basin, then the bore and passage cut through the rim, the lake, then the gate and route fills, after the ground under Bellwood is ready",
		readyAsked == "Landmark_Bellwood" and fills == #packs + #W2.basin(bw) + #boxes + #W2.lake(bw) + #gfills + #rfills and #gfills > 0 and #rfills > 0
		and fillOrder[1] == "Rock" and fillOrder[#fillOrder - #gfills - #rfills] == "Water"
		and lastAir > lastRock and lm:GetAttribute("BoreCarved") == true and lm:GetAttribute("BasinSculpted") == true)
	local nWedge = 0
	for _, f in W2.basin(bw) do if f.Wedge then nWedge += 1 end end
	for _, f in rfills do if f.Wedge then nWedge += 1 end end
	check("build fills the rim slopes and route treads as wedges", wedges == nWedge and nWedge > 0)
	-- the enlarged basin is ~11k fills; build hands the frame back every YieldEvery fills or YieldVolume studs^3 (never one long stall)
	local totalFills, bigWait = fills, 0
	check(string.format("build yields between terrain writes (%d fills, %d waits)", totalFills, waits), waits >= totalFills / W2.YieldEvery - 1 and waits > 100)
	do
	(function()
		-- v20 (LandmarkLayout Basin.ColossalTemple): body and both guardians assemble with their own collision, replace the old hall,
		-- light their own eaves inside the basin, and add the ridge and approach terrain after the lake.
		check("the configured colossal pack names the temple body and both guardians", colossal ~= nil and #colossal.Pieces == 3
			and colossal.Pieces[1].Model == "Bellwood_ColossalTemple" and colossal.Pieces[2].Model == "Bellwood_ColossalGuardianEast"
			and colossal.Pieces[3].Model == "Bellwood_ColossalGuardianWest")
		bw.Basin.ColossalTemple = colossal
		local before = fills
		local folder = Instance.new("Folder")
		ws.Terrain.Bounds = {}
		W2.build({ Forest = folder }, function(area) ws.Terrain.Area = area; return area == "Landmark_Bellwood" end)
		-- the colossal build writes the most terrain (approach, ridge, Hollow), so Bellwood's box is sized to it
		check("Bellwood's colossal build writes all its terrain inside its TerrainBox, which ends within 32 studs of it",
			ws.Terrain:Inside("Landmark_Bellwood", bw.TerrainBox, true))
		local built = folder:FindFirstChild("Landmark_Bellwood")
		local pack = built and built:FindFirstChild("Bellwood_ColossalTemple")
		local grips = if colossal.RootGrip then 1 else 0 -- win-113: the root grip joins the pack once it places
		check("the configured colossal pack replaces the old hall with its own collision", pack ~= nil and #pack:GetChildren() == 4 + grips
			and pack:FindFirstChild("ColossalTempleCollision") ~= nil and built:FindFirstChild("Bellwood_TempleHall") == nil)
		check("the root grip places inside the colossal pack", grips == 0 or (pack ~= nil and pack:FindFirstChild("Bellwood_RootGrip") ~= nil))
		local lights = built and built:FindFirstChild("BasinLights")
		local templeLights, inside = 0, true
		for _, part in if lights then lights:GetChildren() else {} do
			if part:GetAttribute("For") == "Temple" then
				templeLights += 1
				inside = inside and LL.basinEllipse(bw, part.Position.X, part.Position.Z) < 1
			end
		end
		check("colossal eave and doorway accents: one per configured accent, all inside the basin", templeLights == #colossal.Accents and inside)
		-- win-85: the soffit's closed box stood in front of the hall's rear colonnade as an unlit black wall (lights on either side
		-- left it black). The pack leaves it out, and two accents light the colonnade it hid.
		local registry = require("../src/shared/LandmarkKitRegistry")
		local omitted = colossal.Omit and colossal.Omit[1]
		check("the colossal pack omits the hall's soffit box, a sub the registry really has",
			omitted == "Bellwood_ColossalTemple__Soffit04_01_Part01" and registry.Bellwood_ColossalTemple[omitted] ~= nil)
		local rear = 0
		for _, a in colossal.Accents do if a[3] <= -120 and a[2] > 113 and a[2] < 150 then rear += 1 end end
		check("two accents light the hall's rear colonnade", rear == 2)
		local vault, doorway = W2.cavernShell(bw), W2.cavernExit(bw)
		local causeways = built and built:FindFirstChild("Causeways")
		local approach = if causeways then colossal.Approach else nil -- the build beds the fill only under standing bays
		local extra = #W2.colossalRidgeFills(bw) + #W2.colossalApproach(bw, W2.templeFrame(bw, colossal), approach) + #vault + #doorway
		check("colossal ridge and approach terrain are written on top of the hall build's fills", extra > 0 and fills - before == totalFills + extra
			and built:GetAttribute("ColossalTemplePlayableTop") ~= nil and built:GetAttribute("ColossalTempleChimes") ~= nil)
		local _, water = LL.basinLevels(bw)
		local frame0 = W2.templeFrame(bw, colossal)
		-- Shen's arena (creator 12 Dec: both fighters "on top of the water"): a fill whose XZ box reaches into the arena box is drowned
		-- (top water - ArenaDrown), any other keeps the dry walk. Every solid terrain write of the build stays under StillTop - 0.4 there.
		local shen = O.shenLake()
		local walked = LL.shenLake(bw, true).Arena -- the old ring shapes the walk's ground, also under the wide one
		local function inArena(x0, z0, x1, z1, fill, arena)
			arena = arena or shen.Arena
			local c, h, r = arena.Center, { X = arena.Size.X / 2, Z = arena.Size.Z / 2 }, arena.Radius
			if r then -- round: how near the turned block itself comes to the middle
				local p = fill.CFrame:PointToObjectSpace(Vector3.new(c.X, fill.CFrame.Position.Y, c.Z))
				return math.max(math.abs(p.X) - fill.Size.X / 2, 0) ^ 2 + math.max(math.abs(p.Z) - fill.Size.Z / 2, 0) ^ 2 < (r - 1e-3) ^ 2
			end
			return x1 > c.X - h.X + 1e-3 and x0 < c.X + h.X - 1e-3 and z1 > c.Z - h.Z + 1e-3 and z0 < c.Z + h.Z - 1e-3
		end
		local function boxOf(fill)
			local x, _, z, r00, r01, r02, _, _, _, r20, r21, r22 = fill.CFrame:GetComponents()
			local ex = (math.abs(r00) * fill.Size.X + math.abs(r01) * fill.Size.Y + math.abs(r02) * fill.Size.Z) / 2
			local ez = (math.abs(r20) * fill.Size.X + math.abs(r21) * fill.Size.Y + math.abs(r22) * fill.Size.Z) / 2
			return x - ex, z - ez, x + ex, z + ez, fill
		end
		local dry, drowned = true, 0
		for _, fill in W2.colossalApproach(bw, frame0) do
			local top = fill.CFrame.Position.Y + fill.Size.Y / 2
			local x0, z0, x1, z1 = boxOf(fill)
			if inArena(x0, z0, x1, z1, fill, walked) then
				drowned += 1; dry = dry and math.abs(top - (water - W2.ArenaDrown)) < 1e-6
			else
				dry = dry and top >= water + 1 - 1e-6
			end
		end
		print(string.format("  colossal approach: %d fill segments drowned in Shen's arena", drowned))
		check("without its causeway bays the colossal causeway tops out at least a stud above the lake, so the walk to the stair is dry, "
			.. "except in Shen's arena, where it is drowned", dry and drowned > 0)
		-- In the wide ring the dry walk is built as ever and sinks for the fight (World.dryEarth): every part of a dry fill that lies in the
		-- ring has to lie in one of its blocks, which stand on the terrain's grid.
		local earths, onGrid = {}, true
		for _, m in built:GetChildren() do
			if m.Name == "DryEarth" then
				local e = m:FindFirstChild("Earth")
				table.insert(earths, e)
				onGrid = onGrid and (e.Position.Y - 4) % 4 == 0 and e.Size.Y == 8 and not e.CanCollide and e.Transparency == 1 and m:GetAttribute("AsuraSinkBy") == 1
			end
		end
		local function lets(fill)
			if not shen.Arena.Radius or fill.CFrame.Position.Y + fill.Size.Y / 2 > 156 then return false end
			for i = 0, 20 do
				for j = -1, 1 do
					local p, covered = fill.CFrame * Vector3.new(fill.Size.X / 2 * j, 0, fill.Size.Z * (i / 20 - 0.5)), false
					if (p.X - shen.Arena.Center.X) ^ 2 + (p.Z - shen.Arena.Center.Z) ^ 2 >= shen.Arena.Radius ^ 2 then continue end
					for _, e in earths do
						local q = e.CFrame:PointToObjectSpace(Vector3.new(p.X, e.Position.Y, p.Z))
						covered = covered or (math.abs(q.X) <= e.Size.X / 2 + 0.01 and math.abs(q.Z) <= e.Size.Z / 2 + 0.5)
					end
					if not covered then return false end
				end
			end
			return true
		end
		local over, worst = 0, -math.huge
		local roof = shen.Arena.Center.Y + shen.Arena.Size.Y / 2 -- the box is 3D: the Hollow's vault passes far over it
		for _, b in ws.Terrain.Solids do
			if inArena(b[1], b[2], b[3], b[4], b[7]) and b[6] < roof and b[5] > shen.StillTop - 0.4 and not lets(b[7]) then over += 1; worst = math.max(worst, b[5]) end
		end
		check(string.format("no solid terrain write reaches above StillTop - 0.4 inside Shen's arena box (%d over, highest %.1f)",
			over, if over > 0 then worst else 0), over == 0)
		-- win-132: with the six bays standing, the fill beds under each bay at its model's Fill and only there. The run is cut at each
		-- bay's ends, so no dry segment reaches under a bay (it would bury the bay's apron) and no bedded one reaches past it (a wet gap).
		local A = colossal.Approach
		local paths = W2.approachPaths(bw, frame0)
		local fitOk, bedded = A ~= nil, 0
		for _, fill in if A then W2.colossalApproach(bw, frame0, A) else {} do
			local top = fill.CFrame.Position.Y + fill.Size.Y / 2
			local wet = top < water + 1 - 1e-6
			local p, half, under = fill.CFrame.Position, (fill.Size.Z - .8) / 2, false
			for _, bay in A.Bays do
				local e = paths[bay.Path]
				local dir = ((e[2] - e[1]) * Vector3.new(1, 0, 1)).Unit
				local off = (p - e[1]) * Vector3.new(1, 0, 1)
				local M = A.Models[bay.Model]
				local run, from, to = off:Dot(dir), bay.Run - M.Size.Z / 2, bay.Run + M.Size.Z / 2
				if math.abs(off:Cross(dir).Y) < 1e-3 then -- a segment on this bay's path
					local overlap = math.min(run + half, to) - math.max(run - half, from)
					if wet then
						under = under or (run - half >= from - 1e-3 and run + half <= to + 1e-3 and math.abs(top - (water + M.Fill)) < 1e-6)
					else
						fitOk = fitOk and overlap < 1e-3
					end
				end
			end
			local x0, z0, x1, z1 = boxOf(fill)
			if wet and not inArena(x0, z0, x1, z1, fill, walked) then bedded += 1; fitOk = fitOk and under end
		end
		print(string.format("  colossal approach: %d fill segments bedded under the causeway bays", bedded))
		check("with its causeway bays the approach fill beds under each bay at its model's Fill, and the dry fill stops at each bay's ends",
			fitOk and bedded > 0)
		check("the six causeway bays stand on the colossal approach (all or none)", causeways ~= nil and #causeways:GetChildren() == 6)
		local sum = 0
		for _, f in W2.colossalApproach(bw, frame0, A) do sum += f.CFrame.Position:Dot(Vector3.new(1, 3, 7)) + f.Size:Dot(Vector3.new(11, 13, 17)) end
		print(string.format("  approach ground %d fills, sum %.6f, %d earths", #W2.colossalApproach(bw, frame0, A), sum, #earths))
		check("the walk is built the same with the wide ring and without it", #W2.colossalApproach(bw, frame0, A) == APPROACH.N and math.abs(sum - APPROACH.Sum) < 1e-3)
		check("only the wide ring lets dry earth down, in blocks on the terrain's grid", (#earths > 0) == (shen.Arena.Radius ~= nil) and onGrid)
		local placed = built:FindFirstChild(colossal.Model)
		check("the colossal pack is kept whole at distance (LandscapeBudget AsuraKeepFar)", placed ~= nil and placed:GetAttribute("AsuraKeepFar") == true)
		-- The Hollow (creator 2026-11-23: the eye leads underground, no sky): a vault over the colossal basin, a doorway where the route
		-- leaves, light placed by raycast (none in this mock, which has no Raycast) and the cave-grade flag for clients.
		local V = bw.Basin.Cavern
		local frame = W2.templeFrame(bw, colossal)
		local apex, closes, nearCrown, lowest = -math.huge, false, math.huge, math.huge
		for _, f in vault do
			local p, half = f.CFrame.Position, f.Size / 2
			local top, bottom = p.Y + half.Y, p.Y - half.Y
			if f.Material ~= Enum.Material.Rock then apex = math.max(apex, top) end -- the skin's crags stand above Apex outside
			lowest = math.min(lowest, bottom)
			-- the slab's nearest horizontal reach to the temple frame (its radial centre line, less half its width)
			local look = f.CFrame.LookVector
			local d = Vector3.new(frame.X - p.X, 0, frame.Z - p.Z)
			local u = math.clamp(d:Dot(look), -half.Z, half.Z)
			local reach = (d - look * u).Magnitude - half.X
			if reach < 300 then nearCrown = math.min(nearCrown, bottom) end
			closes = closes or ((p - look * half.Z) - Vector3.new(LL.basinCentre(bw).X, p.Y, LL.basinCentre(bw).Z)).Magnitude < 1 and top >= V.Apex
		end
		-- 19 Dec: the weathered Rock skin and crags only add rock outside; the basalt/slate inner vault is pinned to its pre-skin slabs
		local innerN, innerSum = 0, 0
		for _, f in vault do
			if f.Material ~= Enum.Material.Rock then
				local q = f.CFrame.Position
				innerN += 1
				innerSum += q.X * 0.37 + q.Y * 1.13 + q.Z * 0.71 + f.Size.X * 0.29 + f.Size.Y * 0.53 + f.Size.Z * 0.97
			end
		end
		check("the vault's inner slabs are unchanged by the Rock skin (7099, digest)", innerN == 7099 and math.abs(innerSum + 16286177.765) < 0.01)
		-- the crags (after the 2 x 7099 column slabs) stand over the ceiling: every bottom corner above it, sprung at the highest spring
		local springs, topSpring = {}, -math.huge -- each column's spring = its lowest slab's bottom + 2; the highest is the strictest ceiling
		for i = 1, 2 * innerN do
			local f = vault[i]
			local l = f.CFrame.LookVector
			local key = math.round(l.X * 1000) .. "," .. math.round(l.Z * 1000)
			springs[key] = math.min(springs[key] or math.huge, f.CFrame.Position.Y - f.Size.Y / 2 + 2)
		end
		for _, y in springs do topSpring = math.max(topSpring, y) end
		local cragsOk, crags = true, 0
		for i = 2 * innerN + 1, #vault do
			local f = vault[i]
			crags += 1
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local q = (f.CFrame * CFrame.new(sx * f.Size.X / 2, -f.Size.Y / 2, sz * f.Size.Z / 2)).Position
					local ceil = W2.cavernCeiling(bw, q.X, q.Z, topSpring)
					cragsOk = cragsOk and f.Material == Enum.Material.Rock and (ceil == nil or q.Y >= ceil)
				end
			end
		end
		check("the crown's crags stand on the vault, never in its air (" .. crags .. " slices)", crags > 50 and cragsOk)
		check("the vault closes at Apex over the basin centre", closes and apex <= V.Apex + 2.01)
		check("the vault stays over 965 within 300 studs of the temple (the crown tops out at ~943)", nearCrown >= 965)
		local carveTop = -math.huge
		for _, c in W2.carves(bw) do carveTop = math.max(carveTop, c.CFrame.Position.Y + c.Size.Y / 2) end
		check("the vault springs above the eye's passage, so the walk in stays open", lowest > carveTop)
		local route, inWall = LL.route(bw, O.heightAt).Points, 0
		for _, p in route do
			if LL.basinEllipse(bw, p.X, p.Z, V.Inset - 8) >= 1 and LL.basinEllipse(bw, p.X, p.Z, V.Inset + V.Shell + 8) < 1 then inWall += 1 end
		end
		local doorOk = #doorway > 0 and #doorway == inWall
		for _, f in doorway do doorOk = doorOk and f.Material == Enum.Material.Air and f.Size.Y >= 24 end
		check("a doorway is cut at every route point inside the vault wall", doorOk)
		-- win-83: warm fill up the stair and onto the side tiers, within light range of the treads, inside the temple's footprint
		local spots, spotsOk = W2.stairFill(frame), true
		for _, s in spots do
			local lp = frame:PointToObjectSpace(s)
			local tread = math.clamp((257 - lp.Z) / 2.35, 0, 127)
			spotsOk = spotsOk and math.abs(lp.X) <= 110 and lp.Y > 0.6 + tread * 0.88 and lp.Y < 0.6 + tread * 0.88 + 20 and lp.Z < 280
		end
		check("stair fill: 14 spots flank the stair and side tiers, just above the treads", #spots == 14 and spotsOk)
		local hollow = built:FindFirstChild("HollowLights")
		check("the Hollow is flagged for clients and its lights skip cleanly without raycasts", built:GetAttribute("Cavern") == true
			and wsAttributes.AsuraCavern == true and hollow ~= nil and #hollow:GetChildren() == 0)
		bw.Basin.ColossalTemple = nil
	end)()
	end
	-- mac-89: rain fell inside the bore (captures/mac/bellwood_face/ingame_tunnel_rain_leak.jpg). Invisible roofs tagged AsuraShelter
	-- (WeatherController casts 60 up) over the whole route; terrain cannot be tagged.
	local shelter = lm:FindFirstChild("TunnelShelter")
	local roofs, roofOk = shelter and shelter:GetChildren() or {}, shelter ~= nil
	for _, r in roofs do
		if not (r:IsA("BasePart") and r:HasTag("AsuraShelter") and r.Anchored and not r.CanCollide and not r.CanTouch and r.CanQuery
			and r.Transparency == 1 and not r.CastShadow) then roofOk = false end
	end
	local path = {}
	for _, p in bw.Tunnel.Path do table.insert(path, W2.kitToWorld(bw, p)) end
	for i = 2, #bw.Tunnel.Passage do table.insert(path, W2.kitToWorld(bw, bw.Tunnel.Passage[i])) end
	local overBowl = false
	for _, r in roofs do
		for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do
			local q = r.CFrame:PointToWorldSpace(Vector3.new(sx * r.Size.X / 2, 0, sz * r.Size.Z / 2))
			if LL.basinEllipse(bw, q.X, q.Z, -2) < 1 then overBowl = true end
		end end
	end
	local covered2 = 0
	local samples2 = 0
	for i = 2, #path - 1 do
		for _, t in { 0, 0.25, 0.5, 0.75 } do
			local q = path[i]:Lerp(path[i + 1], t) - Vector3.new(0, 5, 0)
			if LL.basinEllipse(bw, q.X, q.Z) >= 1 then -- under rock: must be covered
				samples2 += 1
				for _, r in roofs do
					local lp = r.CFrame:PointToObjectSpace(q)
					if math.abs(lp.X) <= r.Size.X / 2 and math.abs(lp.Z) <= r.Size.Z / 2 and r.Position.Y > q.Y and r.Position.Y < q.Y + 60 then covered2 += 1; break end
				end
			end
		end
	end
	check(string.format("tunnel shelter roofs cover the walk under rock (%d/%d) and never hang over the open bowl", covered2, samples2),
		roofOk and covered2 == samples2 and samples2 > 10 and not overBowl)
	-- mac-87: the bore was pitch dark at noon. Each niche: an always-on shadowless ember plus a night lantern light (tagged, off until dusk).
	local niches, nicheOk = 0, true
	for _, c in lm:GetChildren() do
		if c.Name == "TunnelLantern" then
			niches += 1
			local flame = c:FindFirstChild("Flame")
			local ember, night = flame and flame:FindFirstChild("Ember"), flame and flame:FindFirstChild("LanternLight")
			if not (flame and flame.Material == Enum.Material.Neon and not flame.CanCollide and flame.Anchored
				and ember and ember.Enabled and not ember.Shadows and night and not night.Enabled and not night.Shadows
				and night:HasTag("AsuraLanternLight") and not ember:HasTag("AsuraLanternLight")) then nicheOk = false end
			local want = W2.kitToWorld(bw, bw.Tunnel.Lanterns[niches])
			if flame and (flame.Position - want).Magnitude > 1e-3 then nicheOk = false end
		end
	end
	check("tunnel lantern niches: one per layout point, ember always on, night light tagged", niches == #bw.Tunnel.Lanterns and nicheOk)
	-- Spec: dripping water and moss motes in the bore. One invisible emitter box under the roof at each inner Path point.
	local fx = lm:FindFirstChild("TunnelFx")
	local boxes, fxOk = fx and fx:GetChildren() or {}, fx ~= nil
	for i, b in boxes do
		local want = W2.kitToWorld(bw, bw.Tunnel.Path[i + 1])
		local drips, motes = b:FindFirstChild("Drips"), b:FindFirstChild("Motes")
		if not (b:IsA("BasePart") and b.Anchored and not b.CanCollide and not b.CanQuery and not b.CanTouch and b.Transparency == 1
			and math.abs(b.Position.X - want.X) < 1e-3 and math.abs(b.Position.Z - want.Z) < 1e-3
			and b.Position.Y > want.Y and b.Position.Y < want.Y + bw.Tunnel.Radius
			and drips and drips.Acceleration.Y < -20 and drips.Rate > 0 and motes and motes.Rate > 0 and motes.LightEmission > 0
			and string.match(drips.Texture, "^rbxassetid://%d+$") and string.match(motes.Texture, "^rbxassetid://%d+$")) then fxOk = false end
	end
	check("tunnel drips and moss motes: one roof box per inner path point", fxOk and #boxes == #bw.Tunnel.Path - 2)
	-- the gate GLB is not uploaded yet: build warns, places the rest, and leaves the lake without the gate's ledge
	fills = 0
	W2.Kit = { place = function(piece) if piece == "Bellwood_GateTowers" then return nil end; local m = Instance.new("Model"); m.Name = piece; return m end }
	local forest3 = Instance.new("Folder")
	local okNoGate = pcall(W2.build, { Forest = forest3 }, function(area) return area == "Landmark_Bellwood" end)
	local lm3 = forest3:FindFirstChild("Landmark_Bellwood")
	check("gate kit missing: build still runs, places the rest, and fills no gate ledge",
		okNoGate and lm3 ~= nil and lm3:FindFirstChild("Bellwood_TempleHall") ~= nil and lm3:FindFirstChild("Bellwood_GateTowers") == nil
		and fills == #packs + #W2.basin(bw) + #W2.carves(bw) + #W2.lake(bw))
	fills = 0
	W2.Kit = { place = function() return nil end }
	local forest2 = Instance.new("Folder")
	W2.build({ Forest = forest2 }, function() return true end)
	check("no piece loaded: no hole is carved", fills == 0)
	;(function() -- win-114: Amberfall's broken bridge seats its towers and piers in the ravine and hangs its gorge weather
		local spec = LL.Landmarks.AmberfallBridge
		fills = 0
		W2.Kit = { place = function(piece) local m = Instance.new("Model"); m.Name = piece; return m end }
		local ravine = Instance.new("Folder")
		ws.Terrain.Bounds = {}
		W2.build({ GoldenRavine = ravine }, function(area)
			ws.Terrain.Area = area
			return area == "Landmark_AmberfallBridge" or area == "Landmark_AmberfallMonastery"
		end)
		check("the bridge's and the monastery's seats each lie inside their own TerrainBox, which ends within 32 studs of them",
			ws.Terrain:Inside("Landmark_AmberfallBridge", spec.TerrainBox, true)
			and ws.Terrain:Inside("Landmark_AmberfallMonastery", LL.Landmarks.AmberfallMonastery.TerrainBox, true))
		local br = ravine:FindFirstChild("Landmark_AmberfallBridge")
		check("other landmarks stay Atomic (Amberfall Bridge)", br ~= nil and br.ModelStreamingMode == Enum.ModelStreamingMode.Atomic)
		local gorge = br and br:FindFirstChild("GorgeFx")
		local monk = LL.Landmarks.AmberfallMonastery -- the monastery shares the ravine, so its seats count in the same pass
		check("broken bridge: places, writes every terrain seat, and hangs the gorge mist and leaves", br ~= nil
			and br:FindFirstChild("Amberfall_BrokenBridge") ~= nil and br:GetAttribute("SeatsWritten") == true
			and fills == #spec.Seats + #monk.Seats and gorge ~= nil and #gorge:GetChildren() == #spec.Gorge.Mist + 1)
		fills = 0
		W2.Kit = { place = function() return nil end }
		local bare = Instance.new("Folder")
		W2.build({ GoldenRavine = bare }, function() return true end)
		local none = bare:FindFirstChild("Landmark_AmberfallBridge")
		check("broken bridge missing: no seat is written and no weather hangs", fills == 0 and none ~= nil and none:FindFirstChild("GorgeFx") == nil)
	end)()
	;(function() -- win-115: the Cliff Monastery writes its hoodoo spire (balls and a cylinder cap), clears the waterfall's sheet,
		-- hangs a light in each paper lantern and the falls' roar at the first spray bank
		local spec = LL.Landmarks.AmberfallMonastery
		fills = 0
		local fillsBefore = #fillOrder
		W2.Kit = { place = function(piece)
			local m = Instance.new("Model"); m.Name = piece
			for _, n in { piece .. "__Water_1", piece .. "__Water", piece .. "__Gothic_2" } do
				local part = Instance.new("MeshPart"); part.Name = n; part.Parent = m
			end
			return m
		end }
		local ravine = Instance.new("Folder")
		W2.build({ GoldenRavine = ravine }, function(area)
			return area == "Landmark_AmberfallBridge" or area == "Landmark_AmberfallMonastery"
		end)
		local mo = ravine:FindFirstChild("Landmark_AmberfallMonastery")
		local kit = mo and mo:FindFirstChild("Amberfall_CliffMonastery")
		local w1, w0, st = kit and kit:FindFirstChild("Amberfall_CliffMonastery__Water_1"), kit and kit:FindFirstChild("Amberfall_CliffMonastery__Water"),
			kit and kit:FindFirstChild("Amberfall_CliffMonastery__Gothic_2")
		check("monastery: places and writes every seat, ball and cylinder included", mo ~= nil and kit ~= nil
			and mo:GetAttribute("SeatsWritten") == true and fills == #LL.Landmarks.AmberfallBridge.Seats + #spec.Seats
			and #fillOrder - fillsBefore == fills)
		check("monastery: the waterfall sheet is see-through, double-sided and casts no shadow, the stone untouched", w1 ~= nil and w0 ~= nil and st ~= nil
			and w1.Transparency == spec.Translucent.Water and w0.Transparency == spec.Translucent.Water and not w1.CastShadow
			and w1.DoubleSided == true and w0.DoubleSided == true and st.Transparency == 0 and st.DoubleSided ~= true)
		local lights, tagged = 0, 0
		for _, c in mo:GetChildren() do
			if c.Name == "PaperLantern" then
				lights += 1
				local n = c:FindFirstChild("LanternLight")
				if n and not n.Enabled and n:HasTag("AsuraLanternLight") and not c.CanCollide and c.Transparency == 1 then tagged += 1 end
			end
		end
		check("monastery: a light in every paper lantern, its night light tagged and off", lights == #spec.Lanterns and tagged == lights)
		local gorge = mo:FindFirstChild("GorgeFx")
		local roar = gorge and gorge:FindFirstChild("Mist1") and gorge.Mist1:FindFirstChild("WaterfallRoar")
		check("monastery: the falls roar from the first spray bank, heard to its Roar range", roar ~= nil and roar.Looped
			and roar.RollOffMaxDistance == spec.Gorge.Mist[1].Roar and roar.SoundId == "rbxassetid://3")
		check("monastery: the roar plays at 1.5, tagged for each client's Ambience bus", roar ~= nil
			and math.abs(roar.Volume - 1.5) < 1e-4 and roar:HasTag("AsuraAmbienceBed"))
	end)()
	;(function() -- win-116: the Buried Salt Palace writes its dunes, hangs salt spindrift and a pale haze (no leaves) and lights its gateway
		local spec = LL.Landmarks.SaltPalace
		fills = 0
		W2.Kit = { place = function(piece) local m = Instance.new("Model"); m.Name = piece; return m end }
		local basin = Instance.new("Folder")
		ws.Terrain.Bounds = {}
		W2.build({ AridBasin = basin }, function(area) ws.Terrain.Area = area; return area == "Landmark_SaltPalace" end)
		check("the salt palace's dune seats lie inside its TerrainBox, which ends within 32 studs of them",
			ws.Terrain:Inside("Landmark_SaltPalace", spec.TerrainBox, true))
		local sp = basin:FindFirstChild("Landmark_SaltPalace")
		check("salt palace: places and writes every dune seat", sp ~= nil and sp:FindFirstChild("Saltreach_SaltPalace") ~= nil
			and sp:GetAttribute("SeatsWritten") == true and fills == #spec.Seats)
		local gorge = sp and sp:FindFirstChild("GorgeFx")
		local drift = gorge and gorge:FindFirstChild("Spindrift") and gorge.Spindrift:FindFirstChild("SaltSpindrift")
		local mist = gorge and gorge:FindFirstChild("Mist1") and gorge.Mist1:FindFirstChild("GorgeMist")
		check("salt palace: salt spindrift blows across the dunes under a pale haze, and no amber leaves fall",
			drift ~= nil and drift.Texture == "rbxassetid://4" and gorge:FindFirstChild("Leaves") == nil
			-- win-116 Studio Play: ParticleEmitter has EmissionDirection; "EmitDirection" threw and killed the palace build
			and drift.EmissionDirection == Enum.NormalId.Right and drift.EmitDirection == nil
			and #gorge:GetChildren() == #spec.Gorge.Mist + 1 and mist ~= nil)
		local lights = 0
		for _, c in sp:GetChildren() do
			if c.Name == "TunnelLantern" then
				local n = c:FindFirstChild("Flame") and c.Flame:FindFirstChild("LanternLight")
				if n and not n.Enabled and n:HasTag("AsuraLanternLight") then lights += 1 end
			end
		end
		check("salt palace: a lantern at each gateway jamb and in the doorway, night lights tagged and off", lights == #spec.Lanterns)
		-- win-116 Studio Play: the Stone mesh's precise decomposition left wing and pavilion walls open, and every window let a
		-- player into the hollow blocks, so invisible boxes seal the massing.
		local blockers = sp:FindFirstChild("Blockers")
		local sealed = blockers ~= nil and #blockers:GetChildren() == #spec.Blockers and #spec.Blockers > 0
		if sealed then
			local frame = W2.frame(spec)
			for i, b in spec.Blockers do
				local part = blockers:FindFirstChild("Blocker" .. i)
				local want = frame:PointToWorldSpace(Vector3.new(-b.Kit[1], b.Kit[3], b.Kit[2]))
				sealed = sealed and part ~= nil and part.Anchored and part.CanCollide and not part.CanTouch
					and part.Transparency == 1 and (part.Position - want).Magnitude < 0.01
					and (part.Size - Vector3.new(b.Size[1], b.Size[3], b.Size[2])).Magnitude < 0.01
			end
		end
		check("salt palace: invisible blockers seal every block, in the kit frame", sealed)
		fills = 0
		W2.Kit = { place = function() return nil end }
		local bare = Instance.new("Folder")
		W2.build({ AridBasin = bare }, function() return true end)
		check("salt palace missing: no dune is written", fills == 0)
		local ghost = bare:FindFirstChild("Landmark_SaltPalace")
		check("salt palace missing: no invisible wall stands without the palace", ghost ~= nil and ghost:FindFirstChild("Blockers") == nil)
	end)()
end

-- 9b. Load order (win-133, Bellwood load time): each landmark warms what it will place before placing it, nearest the gateway first --
do
	-- A fresh copy: section 9 edits the cached require("../src/shared/LandmarkLayout") (it ends with Bellwood's colossal pack removed).
	local LL = load("src/shared/LandmarkLayout.luau", table.clone(base), "LandmarkLayout")
	local env = table.clone(base)
	local ws = { Terrain = { FillBlock = function() end, FillWedge = function() end, FillBall = function() end, FillCylinder = function() end },
		SetAttribute = function() end }
	env.game = { GetService = function(_, n) if n == "Workspace" then return ws end return services[n] end }
	env.task = { spawn = function(f) f() end, wait = function() return 0 end }
	env.print = function() end
	local W3 = load("src/server/Services/LandmarkWorld.luau", env, "LandmarkWorld")
	local events = {}
	W3.Kit = {
		warm = function(jobs) table.insert(events, { Warm = jobs }); return { Assets = #jobs, Cooks = 0, Seconds = 0 } end,
		place = function(piece) table.insert(events, { Place = piece }); local m = Instance.new("Model"); m.Name = piece; return m end,
	}
	W3.Layout, W3.Height = LL, O.heightAt
	W3.Textures = { Smoke = "rbxassetid://1", Leaf = "rbxassetid://2", GithubWind = "rbxassetid://4" }
	W3.Audio = { BasinWaterfall = "rbxassetid://3" }
	local folders = {}
	for _, id in O.RegionIds do folders[id] = Instance.new("Folder") end
	local gate = O.Altars[O.Gateway].Placement
	W3.build(folders, function() return false end, Vector3.new(gate.X, 0, gate.Z))
	-- One run per landmark: its warm-up, then its placements (the fake task.spawn runs each landmark to the end).
	local runs, count = {}, 0
	for _, e in events do
		if e.Warm then table.insert(runs, { Warm = e.Warm, Placed = {} })
		elseif runs[#runs] then table.insert(runs[#runs].Placed, e.Place) end
	end
	for _ in LL.Landmarks do count += 1 end
	check("every landmark warms once, before its first placement", #runs == count and events[1] ~= nil and events[1].Warm ~= nil)
	local nearest, best = nil, math.huge
	for id, lm in LL.Landmarks do
		local d = (lm.Origin.X - gate.X) ^ 2 + (lm.Origin.Z - gate.Z) ^ 2
		if d < best then nearest, best = id, d end
	end
	local bw = LL.Landmarks.Bellwood
	local first = runs[1]
	local jobsFor = {} -- piece -> the Fidelity tables it was warmed with (false: none)
	for _, job in if first then first.Warm else {} do
		jobsFor[job.Piece] = jobsFor[job.Piece] or {}
		table.insert(jobsFor[job.Piece], job.Fidelity or false)
	end
	check("the landmark nearest the gateway, Bellwood, starts first", nearest == "Bellwood" and jobsFor[bw.Pieces.Face.Model] ~= nil)
	local missing = {}
	for _, piece in if first then first.Placed else {} do
		if not jobsFor[piece] then table.insert(missing, piece) end
	end
	check("Bellwood's warm list covers every piece its build places" .. (if #missing > 0 then ": missing " .. table.concat(missing, ", ") else ""),
		first ~= nil and #first.Placed > 40 and #missing == 0)
	local C = bw.Basin.ColossalTemple
	local function warmedWith(piece: string, fidelity: any): boolean
		return jobsFor[piece] ~= nil and table.find(jobsFor[piece], fidelity) ~= nil
	end
	check("the warm-up cooks what the build collides: causeways, footings, shallows and gate; the colossal pack never collides",
		warmedWith(C.Approach.Bays[1].Model, W3.CausewayFidelity) and warmedWith(C.Footings.Pieces[1].Model, W3.FootingFidelity)
		and warmedWith(bw.Basin.Shallows[1].Model, W3.ShallowsFidelity) and warmedWith(bw.Basin.Gate.Model, W3.Fidelity)
		and warmedWith(C.Pieces[1].Model, false))
	check("the fallback temple hall is not warmed while the colossal pack is configured", jobsFor[bw.Basin.Temple.Model] == nil)
end

print(string.format("vesperhold loader: %d passed, %d failed", passed, failed))
if failed > 0 then error("vesperhold loader checks failed") end

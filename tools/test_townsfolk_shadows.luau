--!nonstrict
-- PM-B5: TownsfolkService shadow dedup and R15 RenderFidelity with engine fakes (plain Luau).
-- Run from the project root: work/bin/luau/luau.exe tools/test_townsfolk_shadows.luau
local origRequire = require
local Data = origRequire("../src/shared/TownsfolkData")

local passed, failed = 0, 0
local function check(name: string, ok: any)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name) end
end

-- Minimal Vector3, CFrame, Color3, Enum, Content and Instance fakes for plain Luau.
local vecMt = {}
local function vec(x: number, y: number, z: number): any
	return setmetatable({ X = x, Y = y, Z = z }, vecMt)
end
vecMt.__index = function(v, k)
	if k == "Magnitude" then return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z) end
	return nil
end
vecMt.__add = function(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
vecMt.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
vecMt.__mul = function(a, b)
	if type(a) == "number" then a, b = b, a end
	return vec(a.X * b, a.Y * b, a.Z * b)
end
vecMt.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end

local cfMt = {}
local function cf(pos: any): any
	return setmetatable({ Position = pos or vec(0, 0, 0) }, cfMt)
end
cfMt.__index = {
	VectorToWorldSpace = function(_, v) return v end,
}
cfMt.__mul = function(a, b) return cf(a.Position + b.Position) end
cfMt.__add = function(a, v) return cf(a.Position + v) end

local fakeEnum = setmetatable({}, {
	__index = function(t, enumName)
		local group = setmetatable({}, {
			__index = function(_, itemName)
				return enumName .. "." .. itemName
			end,
		})
		rawset(t, enumName, group)
		return group
	end,
})

local SUPER = {
	Part = { "BasePart" },
	WedgePart = { "BasePart" },
	MeshPart = { "BasePart", "MeshPart" },
	Model = {},
	Folder = {},
	Humanoid = {},
	HumanoidDescription = {},
	BodyColors = {},
	WeldConstraint = {},
	Decal = {},
	Script = {},
	Terrain = {},
	Workspace = {},
}

local methods = {}
function methods:IsA(class: string): boolean
	if self.ClassName == class then return true end
	for _, s in SUPER[self.ClassName] or {} do
		if s == class then return true end
	end
	return false
end
function methods:GetChildren() return table.clone(self._kids) end
function methods:GetDescendants()
	local out = {}
	local function walk(node)
		for _, child in node._kids do
			table.insert(out, child)
			walk(child)
		end
	end
	walk(self)
	return out
end
function methods:FindFirstChild(name: string)
	for _, child in self._kids do
		if child.Name == name then return child end
	end
	return nil
end
function methods:FindFirstChildOfClass(class: string)
	for _, child in self._kids do
		if child:IsA(class) then return child end
	end
	return nil
end
function methods:SetAttribute(k: string, v: any) self._attrs[k] = v end
function methods:GetAttribute(k: string) return self._attrs[k] end
function methods:PivotTo(c: any) self._pivot = c end
function methods:GetPivot() return self._pivot or cf(vec(0, 0, 0)) end
function methods:SetStateEnabled() end
function methods:MoveTo() end
function methods:SetNetworkOwner() end
function methods:Destroy()
	if self._dead then return end
	self._dead = true
	for _, child in table.clone(self._kids) do child:Destroy() end
	self.Parent = nil
end

local newInst: (string, string?) -> any
function methods:Clone()
	local copy = newInst(self.ClassName, self.Name)
	for k, v in self do
		if k ~= "_kids" and k ~= "_attrs" and k ~= "_parent" and k ~= "_dead" then
			rawset(copy, k, v)
		end
	end
	for k, v in self._attrs do copy._attrs[k] = v end
	for _, child in self._kids do
		local c = child:Clone()
		c.Parent = copy
	end
	return copy
end

-- Real Roblox MeshPart:ApplyMesh copies mesh/fidelity data and resets Size and TextureContent.
function methods:ApplyMesh(other: any)
	assert(self.ClassName == "MeshPart" and other and other.ClassName == "MeshPart", "ApplyMesh requires MeshParts")
	rawset(self, "MeshId", other.MeshId)
	rawset(self, "RenderFidelity", other.RenderFidelity)
	rawset(self, "CollisionFidelity", other.CollisionFidelity)
	rawset(self, "FluidFidelity", other.FluidFidelity)
	rawset(self, "Size", other.Size)
	rawset(self, "TextureContent", other.TextureContent)
end

local instMt = {
	__index = function(self, key)
		if key == "Parent" then return rawget(self, "_parent") end
		local m = methods[key]
		if m ~= nil then return m end
		for _, child in rawget(self, "_kids") do
			if child.Name == key then return child end
		end
		return nil
	end,
	__newindex = function(self, key, value)
		if key == "Parent" then
			local old = rawget(self, "_parent")
			if old then
				local idx = table.find(old._kids, self)
				if idx then table.remove(old._kids, idx) end
			end
			rawset(self, "_parent", value)
			if value then table.insert(value._kids, self) end
			return
		end
		if rawget(self, "ClassName") == "MeshPart" and key == "RenderFidelity" then
			error("The current thread cannot write 'RenderFidelity' (lacking capability Plugin)")
		end
		rawset(self, key, value)
	end,
}

newInst = function(class: string, name: string?): any
	local obj = {
		ClassName = class,
		Name = name or class,
		_kids = {},
		_attrs = {},
		_parent = nil,
		_dead = false,
	}
	if class == "Part" or class == "WedgePart" or class == "MeshPart" then
		obj.Size = vec(1, 1, 1)
		obj.CFrame = cf(vec(0, 0, 0))
		obj.Position = vec(0, 0, 0)
		obj.CastShadow = true
		obj.CanCollide = true
		obj.CanTouch = true
		obj.CanQuery = true
		obj.Anchored = false
		obj.Transparency = 0
		if class == "MeshPart" then
			obj.MeshId = ""
			obj.TextureContent = { Uri = "" }
			obj.RenderFidelity = fakeEnum.RenderFidelity.Automatic
			obj.CollisionFidelity = fakeEnum.CollisionFidelity.Default
			obj.FluidFidelity = fakeEnum.FluidFidelity.Default
		end
	elseif class == "Humanoid" then
		obj.HipHeight = 2
		obj.Health = 100
		obj.MaxHealth = 100
		obj.WalkSpeed = 16
	end
	return setmetatable(obj, instMt)
end

-- Realistic 16-part R15 blank-description template (15 MeshParts + invisible HumanoidRootPart).
local R15_LIMBS = {
	{ name = "Head", size = vec(1.2, 1.2, 1.2) },
	{ name = "UpperTorso", size = vec(2.0, 1.6, 1.0) },
	{ name = "LowerTorso", size = vec(2.0, 0.4, 1.0) },
	{ name = "LeftUpperArm", size = vec(1.0, 1.1, 1.0) },
	{ name = "RightUpperArm", size = vec(1.0, 1.1, 1.0) },
	{ name = "LeftLowerArm", size = vec(1.0, 1.0, 1.0) },
	{ name = "RightLowerArm", size = vec(1.0, 1.0, 1.0) },
	{ name = "LeftHand", size = vec(0.9, 0.4, 0.9) },
	{ name = "RightHand", size = vec(0.9, 0.4, 0.9) },
	{ name = "LeftUpperLeg", size = vec(1.0, 1.2, 1.0) },
	{ name = "RightUpperLeg", size = vec(1.0, 1.2, 1.0) },
	{ name = "LeftLowerLeg", size = vec(1.0, 1.2, 1.0) },
	{ name = "RightLowerLeg", size = vec(1.0, 1.2, 1.0) },
	{ name = "LeftFoot", size = vec(1.0, 0.4, 1.1) },
	{ name = "RightFoot", size = vec(1.0, 0.4, 1.1) },
}

local ORIGINAL_SIZES: { [string]: any } = {}
local ORIGINAL_TEXTURES: { [string]: string } = {}
for i, spec in R15_LIMBS do
	ORIGINAL_SIZES[spec.name] = spec.size
	ORIGINAL_TEXTURES[spec.name] = "rbxassetid://200" .. i
end

local function buildR15Template(): any
	local model = newInst("Model", "R15Template")
	local root = newInst("Part", "HumanoidRootPart")
	root.Size = vec(2, 2, 1)
	root.Transparency = 1
	root.Parent = model
	local hum = newInst("Humanoid", "Humanoid")
	hum.Parent = model
	local animate = newInst("Script", "Animate")
	animate.Parent = model
	for i, spec in R15_LIMBS do
		local limb = newInst("MeshPart", spec.name)
		limb.Size = spec.size
		rawset(limb, "MeshId", "rbxassetid://100" .. i)
		rawset(limb, "TextureContent", { Uri = ORIGINAL_TEXTURES[spec.name] })
		limb.Parent = model
		if spec.name == "Head" then
			local face = newInst("Decal", "face")
			face.Parent = limb
		end
	end
	return model
end

-- Engine services + coroutine-driven task scheduler so Service.Start() runs end-to-end.
local state = {
	warns = {},
	cooks = 0,
	cookedParts = {},
	failCook = false,
	groups = { WorldGeometry = true },
	tagged = {},
	thread = nil :: thread?,
	now = 100,
}

local fakeWorkspace = newInst("Workspace", "Workspace")
fakeWorkspace.Terrain = newInst("Terrain", "Terrain")
function fakeWorkspace:Raycast(origin)
	return { Position = vec(origin.X, 10, origin.Z) }
end

local services = {
	CollectionService = {
		AddTag = function(_, inst, tag) table.insert(state.tagged, { inst = inst, tag = tag }) end,
	},
	PhysicsService = {
		IsCollisionGroupRegistered = function(_, name) return state.groups[name] == true end,
		RegisterCollisionGroup = function(_, name) state.groups[name] = true end,
		GetRegisteredCollisionGroups = function()
			local out = {}
			for name in state.groups do table.insert(out, { name = name }) end
			return out
		end,
		CollisionGroupSetCollidable = function() end,
	},
	Players = {
		CreateHumanoidModelFromDescriptionAsync = function() return buildR15Template() end,
		GetPlayers = function() return {} end,
	},
	AssetService = {
		CreateMeshPartAsync = function(_, content, opts)
			state.cooks += 1
			if state.failCook then error("simulated AssetService outage") end
			local built = newInst("MeshPart", "Cooked")
			rawset(built, "MeshId", content.Uri)
			rawset(built, "RenderFidelity", opts.RenderFidelity)
			rawset(built, "CollisionFidelity", opts.CollisionFidelity)
			rawset(built, "FluidFidelity", opts.FluidFidelity)
			-- Simulate ApplyMesh resetting Size and TextureContent unless the caller restores them.
			rawset(built, "Size", vec(1, 1, 1))
			rawset(built, "TextureContent", { Uri = "" })
			table.insert(state.cookedParts, built)
			return built
		end,
	},
	ReplicatedStorage = {
		AsurasPath = {
			Shared = {
				BiomeDressing = {
					pathOf = function() return { Points = { { 0, 0, 10 }, { 1000, 0, 10 } } } end,
				},
				Overworld = {
					Active = true,
					heightAt = function() return 10 end,
				},
				TownsfolkData = Data,
			},
		},
	},
}

local fakeEnv = {
	game = { GetService = function(_, name) return assert(services[name], "missing fake service " .. name) end },
	workspace = fakeWorkspace,
	Instance = { new = newInst },
	Vector3 = { new = vec, zero = vec(0, 0, 0) },
	CFrame = {
		new = function(x, y, z) return cf(vec(x or 0, y or 0, z or 0)) end,
		Angles = function() return cf(vec(0, 0, 0)) end,
		lookAlong = function(pos) return cf(pos) end,
		identity = cf(vec(0, 0, 0)),
	},
	Color3 = { fromRGB = function(r, g, b) return { R = r, G = g, B = b } end },
	Enum = fakeEnum,
	RaycastParams = { new = function() return {} end },
	Content = { fromUri = function(uri) return { Uri = uri } end },
	warn = function(msg) table.insert(state.warns, tostring(msg)) end,
	clock = function() return state.now end,
	task = {
		spawn = function(fn)
			local co = coroutine.create(fn)
			state.thread = co
			local ok, err = coroutine.resume(co)
			if not ok then error(err) end
			return co
		end,
		wait = function(dt)
			local step = dt or 0.25
			state.now += step
			coroutine.yield()
			return step
		end,
	},
}

local Service = origRequire("../src/server/Services/TownsfolkService")
if Service._bindEnv then
	Service._bindEnv(fakeEnv)
end

local function runSession(failCook: boolean)
	table.clear(state.warns)
	table.clear(state.cookedParts)
	table.clear(state.tagged)
	state.cooks = 0
	state.failCook = failCook
	state.thread = nil
	state.now = 100

	Service.Start()
	local folder = fakeWorkspace:FindFirstChild("Townsfolk_QasrMelh")
	local expected = #Data.buildRoster()
	for _ = 1, 20 do
		if folder and #folder:GetChildren() >= expected then break end
		if state.thread and coroutine.status(state.thread) == "suspended" then
			local ok, err = coroutine.resume(state.thread)
			if not ok then error(err) end
		end
	end
	return folder, expected
end

-- 1. Full Qasr Melh roster spawns cleanly and removes double shadow casting while keeping silhouette shadows.
local COVERED_LIMBS = {
	HumanoidRootPart = true,
	UpperTorso = true,
	LowerTorso = true,
	LeftUpperArm = true,
	RightUpperArm = true,
	LeftUpperLeg = true,
	RightUpperLeg = true,
}
local EXPOSED_LIMBS = {
	Head = true,
	LeftLowerArm = true,
	RightLowerArm = true,
	LeftHand = true,
	RightHand = true,
	LeftLowerLeg = true,
	RightLowerLeg = true,
	LeftFoot = true,
	RightFoot = true,
}
local NO_SHADOW_ACCENTS = {
	EyeL = true, EyeR = true,
	Sash = true, Agal = true, WrapTail = true, Litham = true, Beard = true,
	Pouch = true, Satchel = true, Apron = true, FlareL = true, FlareR = true, JarLip = true,
}
local SILHOUETTE_GARMENTS = {
	Robe = true, SleeveL = true, SleeveR = true, SkirtL = true, SkirtR = true,
	Turban = true, HeadCap = true, HeadDrape = true, ScarfDrape = true, Shawl = true,
	Cloak = true, Staff = true, HeadJar = true, HeadBasket = true,
}

do
	local folder, expected = runSession(false)
	local residents = if folder then folder:GetChildren() else {}
	check("all 24 residents spawn without warnings", #residents == expected and expected == Data.CAP and #state.warns == 0)

	local coveredOff, exposedOn = true, true
	local accentsOff, silhouettesOn = true, true
	local colliderOk, fidelityOk, sizeTextureOk, attireOk = true, true, true, true
	local maxCasters = 0
	local accentsSeen: { [string]: boolean } = {}
	local silhouettesSeen: { [string]: boolean } = {}

	for _, model in residents do
		local casters = 0
		if not model:FindFirstChildOfClass("BodyColors") then attireOk = false end
		for _, part in model:GetChildren() do
			if not part:IsA("BasePart") then continue end
			if part.CastShadow then casters += 1 end
			local name = part.Name
			if COVERED_LIMBS[name] then
				if part.CastShadow ~= false then coveredOff = false end
			elseif EXPOSED_LIMBS[name] then
				if part.CastShadow ~= true then exposedOn = false end
			elseif name == "WalkCollider" then
				if part.CastShadow ~= false or part.Transparency ~= 1 or part.CanCollide ~= true then
					colliderOk = false
				end
			elseif NO_SHADOW_ACCENTS[name] then
				accentsSeen[name] = true
				if part.CastShadow ~= false then accentsOff = false end
			elseif SILHOUETTE_GARMENTS[name] then
				silhouettesSeen[name] = true
				if part.CastShadow ~= true then silhouettesOn = false end
			else
				attireOk = false
			end
			if part:IsA("MeshPart") then
				if part.RenderFidelity ~= fakeEnum.RenderFidelity.Performance then fidelityOk = false end
				if ORIGINAL_SIZES[name] and part.Size ~= ORIGINAL_SIZES[name] then sizeTextureOk = false end
				if ORIGINAL_TEXTURES[name] and (not part.TextureContent or part.TextureContent.Uri ~= ORIGINAL_TEXTURES[name]) then
					sizeTextureOk = false
				end
			end
			if NO_SHADOW_ACCENTS[name] or SILHOUETTE_GARMENTS[name] then
				if not part:FindFirstChildOfClass("WeldConstraint") or part.Color == nil or part.Material == nil then
					attireOk = false
				end
			end
		end
		maxCasters = math.max(maxCasters, casters)
	end

	check("covered R15 limbs and root cast no shadow", coveredOff)
	check("exposed R15 limbs still cast shadows", exposedOn)
	check("small and layered garment accents cast no shadow", accentsOff)
	check("silhouette garments still cast shadows", silhouettesOn)
	check("walk collider stays invisible, collidable, and shadowless", colliderOk)
	check("shadow caster count per resident stays bounded (<= 18, got " .. maxCasters .. ")", maxCasters > 0 and maxCasters <= 18)

	local missingAccent = false
	for name in NO_SHADOW_ACCENTS do
		if not accentsSeen[name] then missingAccent = true end
	end
	check("roster exercises every no-shadow accent piece", not missingAccent)

	local missingSilhouette = false
	for name in SILHOUETTE_GARMENTS do
		if not silhouettesSeen[name] then missingSilhouette = true end
	end
	check("roster exercises every silhouette garment piece", not missingSilhouette)

	check("all R15 MeshParts use RenderFidelity.Performance", fidelityOk)
	check("AssetService cooks the 15 template limbs once, not per resident", state.cooks == #R15_LIMBS)
	local allCookedDestroyed = #state.cookedParts == #R15_LIMBS
	for _, cooked in state.cookedParts do
		if not cooked._dead then allCookedDestroyed = false end
	end
	check("temporary cooked MeshParts are destroyed", allCookedDestroyed)
	check("ApplyMesh preserves original R15 limb Size and TextureContent", sizeTextureOk)
	check("body colors, welds, colors and materials stay intact", attireOk)

	Service.Stop()
	check("Stop cleans up the townsfolk folder", fakeWorkspace:FindFirstChild("Townsfolk_QasrMelh") == nil)
end

-- 2. Transient AssetService cook failure never crashes spawning; shadow dedup still applies.
do
	local folder, expected = runSession(true)
	local residents = if folder then folder:GetChildren() else {}
	local shadowFixStillHolds = #residents == expected
	for _, model in residents do
		local torso = model:FindFirstChild("UpperTorso")
		local sash = model:FindFirstChild("Sash")
		local robe = model:FindFirstChild("Robe")
		if not torso or torso.CastShadow ~= false or not sash or sash.CastShadow ~= false or not robe or robe.CastShadow ~= true then
			shadowFixStillHolds = false
		end
	end
	check("cook failure falls back cleanly without breaking spawns or shadow dedup", shadowFixStillHolds and #state.warns == 0)
	Service.Stop()
end

print(string.format("townsfolk shadows: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_townsfolk_shadows failed") end

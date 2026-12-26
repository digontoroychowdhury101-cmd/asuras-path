--!nonstrict
-- Lune regression: the camera's per-frame work. Drives the real CameraController and CameraClearance on
-- the Roblox shim at a virtual 60 Hz through one scene: foes stepping into the lens and out, a limb and
-- then a whole foe streaming out mid-fade, a body dropped from the fight on the boom, roofs tagged and
-- untagged overhead, the boom swung into a wall, a conversation, a lock and teardown. Each frame records
-- what is drawn (camera CFrame, focus and field of view, every part's transparency) and the work behind
-- it (fade writes, probe filter sets, tag fetches, descendant scans). The spherecast is a box-sweep
-- stand-in, and signals fire at once (Studio defers them); rendering and real streaming are not covered.
-- Run: python3 tools/lune_compat.py tools/test_camera_frame.luau (the recorder hooks the shim's Instance
-- metatable, which Lune's own roblox library does not expose)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Config = require("../src/shared/Config")
local Strike = require("../src/simulation/StrikeGeometry")
local Bodies = require("../src/shared/BossBodies")

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end

local V3, V2, CF = roblox.Vector3, roblox.Vector2, roblox.CFrame
local DT = 1 / 60
local TAG = "AsuraCameraFade"
local function read(path: string): string return fs.readFile(path) end
-- The modules under test, and the revision whose frames they must draw exactly (themselves, unless a
-- copy of another revision is read here instead).
local NOW = { Controller = read("src/client/Controllers/CameraController.luau"), Clearance = read("src/client/Controllers/CameraClearance.luau") }
local BEFORE = NOW

-- Recording -----------------------------------------------------------------------------------
local ACTIVE -- the world being played
local Inst = getmetatable(roblox.Instance.new("Folder"))
local shimRead, shimWrite = Inst.__index, Inst.__newindex

-- The shim keeps properties as raw fields, so only a property's first write would reach __newindex.
-- A world's instances keep them in PROPS instead, which sends every write through the recorder.
local PROPS = setmetatable({}, { __mode = "k" })
local KEEP = { _parent = true, Children = true, Attributes = true, Tags = true, Signals = true, ClassName = true, Destroyed = true }
local function adopt(o)
	local props = {}
	for k, v in o do
		if not KEEP[k] then props[k] = v end
	end
	for k in props do rawset(o, k, nil) end
	PROPS[o] = props
	return props
end
local function prop(o, k: string)
	local props = PROPS[o]
	if props then return props[k] end
	return rawget(o, k)
end

-- Signals whose connections really disconnect (the shim's never do), so teardown can be counted.
local Link = { __index = { Disconnect = function(self) self.Connected = false end } }
local function signal()
	local s = { Links = {} }
	function s:Connect(fn)
		local link = setmetatable({ Connected = true, Fn = fn }, Link)
		table.insert(self.Links, link)
		return link
	end
	function s:Fire(...)
		for _, link in table.clone(self.Links) do
			if link.Connected then link.Fn(...) end
		end
	end
	function s:Live(): number
		local n = 0
		for _, link in self.Links do if link.Connected then n += 1 end end
		return n
	end
	return s
end
local EVENTS = { DescendantAdded = true, DescendantRemoving = true }

local function walk(node, visit)
	for _, child in rawget(node, "Children") do
		visit(child)
		walk(child, visit)
	end
end

Inst.__index = function(o, k)
	local props = PROPS[o]
	if props then
		local v = props[k]
		if v ~= nil then return v end
		if k == "Position" then return props.CFrame and props.CFrame.P end
	end
	if EVENTS[k] then
		local signals = rawget(o, "Signals")
		signals[k] = signals[k] or signal()
		return signals[k]
	end
	return shimRead(o, k)
end

Inst.__newindex = function(o, k, v)
	local w = ACTIVE
	if k == "Parent" then
		if w then w.reparent(o, v) else shimWrite(o, k, v) end
		return
	end
	if w then w.wrote(o, k, v) end
	local props = PROPS[o]
	if props == nil or KEEP[k] then
		shimWrite(o, k, v)
	elseif k == "Position" and typeof(v) == "Vector3" then
		props.CFrame = CF.new(v) * (if props.CFrame then props.CFrame.Rotation else CF.identity)
	else
		props[k] = v
	end
end

-- Descendant scans made by the camera are counted; the harness walks the tree without this method.
roblox.implementMethod("Instance", "GetDescendants", function(self)
	local w = ACTIVE
	if w and w.InCamera then
		w.tally("Scans")
		table.insert(w.ScanLog, { Frame = w.Frame, Of = self })
	end
	local out = {}
	walk(self, function(d) table.insert(out, d) end)
	return out
end)
roblox.implementMethod("Workspace", "Spherecast", function(_, origin, radius, direction, params)
	return ACTIVE.spherecast(origin, radius, direction, params)
end)

-- Where an instance sits: names with their index among same-named siblings.
local function label(o): string
	local parts = {}
	local node = o
	while node do
		local parent = rawget(node, "_parent")
		local name = tostring(prop(node, "Name"))
		if parent then
			local index = 0
			for _, c in rawget(parent, "Children") do
				if prop(c, "Name") == name then index += 1 end
				if c == node then break end
			end
			table.insert(parts, 1, name .. "#" .. index)
		else
			table.insert(parts, 1, name)
		end
		node = parent
	end
	return table.concat(parts, "/")
end
local function n17(x: number): string return string.format("%.17g", x) end
local function cf17(c): string
	local out = { n17(c.P.X), n17(c.P.Y), n17(c.P.Z) }
	for i = 1, 9 do out[i + 3] = n17(c.R[i]) end
	return table.concat(out, ",")
end
local function within(o, root): boolean
	local node = o
	while node do
		if node == root then return true end
		node = rawget(node, "_parent")
	end
	return false
end

-- A world: a DataModel, services, a virtual clock and fresh copies of both modules built from `sources`.
local OFFSETS = { HumanoidRootPart = V3.zero, UpperTorso = V3.zero, Head = V3.new(0, 1.7, 0), LeftHand = V3.new(-1.4, -0.6, 0),
	RightHand = V3.new(1.4, -0.6, 0), Sword = V3.new(1.4, -0.6, -1.5), Handle = V3.new(0, 2.5, 0) }
local SIZES = { HumanoidRootPart = V3.new(2, 2, 1), UpperTorso = V3.new(2, 1.6, 1), Head = V3.new(1.2, 1.2, 1.2), LeftHand = V3.new(0.4, 0.4, 0.4),
	RightHand = V3.new(0.4, 0.4, 0.4), Sword = V3.new(0.3, 0.3, 3), Handle = V3.new(3, 0.4, 3) }

local function newWorld(sources)
	local w = { Frame = 0, Now = 0, Work = { [0] = {} }, Looks = {}, Extra = {}, Events = {}, Seq = 0, InCamera = false, Registered = false,
		LastFade = {}, Detached = {}, ScanLog = {}, TagSignals = { [true] = {}, [false] = {} } }
	ACTIVE = w
	math.randomseed(7)
	function w.tally(kind: string)
		local t = w.Work[w.Frame]
		t[kind] = (t[kind] or 0) + 1
	end
	function w.camera(fn)
		w.InCamera = true
		fn()
		w.InCamera = false
	end
	function w.New(class: string, values)
		local o = roblox.Instance.new(class)
		local props = adopt(o)
		if o:IsA("BasePart") then props.LocalTransparencyModifier = 0 end
		for k, v in values or {} do props[k] = v end
		return o
	end
	function w.tagSignal(tag: string, added: boolean)
		local list = w.TagSignals[added]
		list[tag] = list[tag] or signal()
		return list[tag]
	end
	function w.inWorld(o): boolean return within(o, w.Workspace) end

	-- Reparenting fires DescendantRemoving on the ancestors that lose the subtree and DescendantAdded on
	-- those that gain it, and the tag signals as tagged instances enter or leave the DataModel.
	local function ancestry(node)
		local set = {}
		while node do
			set[node] = true
			node = rawget(node, "_parent")
		end
		return set
	end
	local function fire(node, event: string, subtree)
		local s = rawget(node, "Signals")[event]
		if s then
			for _, d in subtree do s:Fire(d) end
		end
	end
	function w.reparent(o, parent)
		local old = rawget(o, "_parent")
		if old == parent then return end
		local subtree = { o }
		walk(o, function(d) table.insert(subtree, d) end)
		local before, after = ancestry(old), ancestry(parent)
		local node = old
		while node do
			if not after[node] then fire(node, "DescendantRemoving", subtree) end
			node = rawget(node, "_parent")
		end
		shimWrite(o, "Parent", parent)
		node = parent
		while node do
			if not before[node] then fire(node, "DescendantAdded", subtree) end
			node = rawget(node, "_parent")
		end
		local was, is = before[w.Game] == true, after[w.Game] == true
		if was ~= is then
			for _, d in subtree do
				for tag in rawget(d, "Tags") do w.tagSignal(tag, is):Fire(d) end
			end
		end
	end
	function w.wrote(o, k: string, v)
		if not w.InCamera then return end
		if k == "LocalTransparencyModifier" or k == "Transparency" then
			w.tally("Fade")
			w.LastFade[o] = w.Frame
			if not w.inWorld(o) then table.insert(w.Detached, { Frame = w.Frame, Part = o, Value = v }) end
		end
	end

	local game = w.New("DataModel", { Name = "Game" })
	w.Game = game
	local workspace = w.New("Workspace", { Name = "Workspace" })
	workspace.Parent = game
	w.Workspace = workspace
	local camera = w.New("Camera", { Name = "Camera", CFrame = CF.new(V3.new(0, 10, 20)), Focus = CF.new(), FieldOfView = 70,
		CameraType = roblox.Enum.CameraType.Custom })
	camera.Parent = workspace
	PROPS[workspace].CurrentCamera = camera
	w.Camera = camera

	local Collection = {}
	function Collection:GetTagged(tag: string)
		if w.InCamera then w.tally("Tagged") end
		local out = {}
		walk(w.Game, function(d) if rawget(d, "Tags")[tag] then table.insert(out, d) end end)
		return out
	end
	function Collection:GetInstanceAddedSignal(tag: string) return w.tagSignal(tag, true) end
	function Collection:GetInstanceRemovedSignal(tag: string) return w.tagSignal(tag, false) end
	function w.tag(o, tag: string, on: boolean)
		if on then o:AddTag(tag) else o:RemoveTag(tag) end
		if within(o, w.Game) then w.tagSignal(tag, on):Fire(o) end
	end

	-- The engine keeps its own copy of an assigned filter list, so the caller's table is copied here too.
	local function params()
		local data = { FilterDescendantsInstances = {}, CollisionGroup = "Default", IgnoreWater = false }
		return setmetatable({}, { __index = data, __newindex = function(_, k, v)
			if k == "FilterDescendantsInstances" then
				if w.InCamera then w.tally("Filter") end
				v = table.clone(v)
			elseif k == "CollisionGroup" and w.InCamera then
				w.tally("Group")
			end
			data[k] = v
		end })
	end

	-- A stand-in for the engine's spherecast: the nearest part whose box, grown by the radius, the ray
	-- enters within reach (a part the sphere starts inside is not reported). Like the engine, the
	-- exclusion list holds in every group; within it, CameraProbe meets only WorldGeometry and any other
	-- group meets every queryable part.
	local function reach(origin, unit, length: number, part, radius: number): number?
		local frame, half = prop(part, "CFrame"), prop(part, "Size") * 0.5
		local a, b, c = frame.RightVector * half.X, frame.UpVector * half.Y, frame.LookVector * half.Z
		local grow = V3.new(math.abs(a.X) + math.abs(b.X) + math.abs(c.X) + radius, math.abs(a.Y) + math.abs(b.Y) + math.abs(c.Y) + radius,
			math.abs(a.Z) + math.abs(b.Z) + math.abs(c.Z) + radius)
		local lo, hi = frame.P - grow, frame.P + grow
		local enter, exit = -math.huge, math.huge
		for _, axis in { "X", "Y", "Z" } do
			local o, d = origin[axis], unit[axis]
			if math.abs(d) < 1e-12 then
				if o < lo[axis] or o > hi[axis] then return nil end
			else
				local t0, t1 = (lo[axis] - o) / d, (hi[axis] - o) / d
				if t0 > t1 then t0, t1 = t1, t0 end
				enter, exit = math.max(enter, t0), math.min(exit, t1)
				if enter > exit then return nil end
			end
		end
		if enter < 0 or enter > length then return nil end
		return enter
	end
	local function meets(part, cast): boolean
		if prop(part, "CanQuery") == false then return false end
		if cast.FilterType == roblox.Enum.RaycastFilterType.Include then -- only the listed instances and their descendants
			for _, keep in cast.FilterDescendantsInstances do
				if within(part, keep) then return true end
			end
			return false
		end
		for _, skip in cast.FilterDescendantsInstances do
			if within(part, skip) then return false end
		end
		if cast.CollisionGroup == "CameraProbe" and w.Registered then
			return prop(part, "CollisionGroup") == "WorldGeometry"
		end
		return true
	end
	function w.spherecast(origin, radius: number, direction, cast)
		local length = direction.Magnitude
		if length < 1e-9 then return nil end
		local unit = direction / length
		local best, at
		walk(workspace, function(part)
			if part:IsA("BasePart") and meets(part, cast) then
				local t = reach(origin, unit, length, part, radius)
				if t and (at == nil or t < at) then best, at = part, t end
			end
		end)
		if best then return { Instance = best, Distance = at, Position = origin + unit * at, Normal = -unit } end
		return nil
	end

	-- WorldStateController's view of the fighters: a body is alive while its model is parented and its
	-- root is known; foes are hostile, the local player is not.
	local state = { Entities = {}, LocalId = 1 }
	function state:Get(id: number)
		local e = self.Entities[id]
		return if e and e.Model.Parent then e else nil
	end
	function state:Own() return self:Get(self.LocalId) end
	function state:IsAlive(e): boolean return e.Model.Parent ~= nil and e.Root ~= nil and not e.Down end
	function state:IsHostile(e): boolean return e.Id ~= self.LocalId and e.Kind == "Enemy" end
	w.State = state

	local function folder(children)
		children.WaitForChild = function(self, name: string) return assert(rawget(self, name), name) end
		return children
	end
	local services = {
		Workspace = workspace, CollectionService = Collection, Players = { LocalPlayer = { Character = nil, GetAttribute = function() return w.Fight end } },
		PhysicsService = { IsCollisionGroupRegistered = function(_, group: string) return group == "CameraProbe" and w.Registered end },
		ReplicatedStorage = folder({ AsurasPath = folder({ Config = Config, Shared = folder({ BossBodies = Bodies, EffectsPreference = { motion = function(x) return if w.Calm then x * 0.25 else x end } }),
			Simulation = folder({ StrikeGeometry = Strike }) }) }),
	}
	local Game = { GetService = function(_, name: string) return services[name] or error("no service " .. name) end }
	local function load(name: string, source: string, env)
		env.game, env.workspace = Game, workspace
		return luau.load(source, { debugName = name, environment = env })()
	end
	w.Clearance = load("CameraClearance", sources.Clearance, { Vector3 = V3, CFrame = CF, Enum = roblox.Enum, RaycastParams = { new = params } })
	local cinematics = { restore = function() end, begin = function() return nil end, step = function() return false end }
	w.Cinematics = cinematics
	local siblings = folder({ WorldStateController = {}, BossCinematics = cinematics, PortraitCamera = { Fov = 52 }, CameraClearance = w.Clearance })
	w.Controller = load("CameraController", sources.Controller, { script = { Parent = siblings }, require = function(m) return m end,
		Vector3 = V3, Vector2 = V2, CFrame = CF, Enum = roblox.Enum, RaycastParams = { new = params }, os = { clock = function() return w.Now end } })

	local map = w.New("Folder", { Name = "Map" })
	map.Parent = workspace
	w.Map = map
	local fighters = w.New("Folder", { Name = "Fighters" })
	fighters.Parent = workspace
	w.Fighters = fighters

	function w.part(name: string, at, parent)
		local p = w.New("Part", { Name = name, Size = SIZES[name], CFrame = CF.new(at + OFFSETS[name]),
			Transparency = if name == "HumanoidRootPart" then 1 else 0 })
		p.Parent = parent
		return p
	end
	function w.rig(name: string, id: number, kind: string, at)
		local model = w.New("Model", { Name = name, GetScale = function() return w.Scale or 1 end })
		local entity = { Id = id, Kind = kind, Model = model, Boss = false, Snapshot = nil, At = at }
		for _, piece in { "HumanoidRootPart", "UpperTorso", "Head", "LeftHand", "RightHand" } do
			local p = w.part(piece, at, model)
			if piece == "HumanoidRootPart" then entity.Root = p end
		end
		entity.Humanoid = w.New("Humanoid", { Name = "Humanoid", AutoRotate = true })
		entity.Humanoid.Parent = model
		model.Parent = fighters
		state.Entities[id] = entity
		return entity
	end
	-- The shim has no welds: each part is set to its offset from the rig's spot, keeping its rotation.
	function w.place(entity, at)
		entity.At = at
		for _, d in rawget(entity.Model, "Children") do
			local offset = OFFSETS[prop(d, "Name")]
			if offset and d:IsA("BasePart") then d.CFrame = CF.new(at + offset) * prop(d, "CFrame").Rotation end
		end
	end
	function w.roof(name: string, pieces)
		local f = w.New("Folder", { Name = name })
		for _, spec in pieces do
			local p = w.New("Part", { Name = spec[1], Size = spec[2], CFrame = CF.new(spec[3]), CanQuery = false, Anchored = true })
			p.Parent = f
		end
		f.Parent = map
		return f
	end

	function w.at(t: number, fn)
		w.Seq += 1
		table.insert(w.Events, { At = t, Seq = w.Seq, Fn = fn })
	end
	-- Each frame: due events, then movement and input, then the camera's render step, then what is drawn.
	function w.run(untilTime: number, perFrame)
		while w.Frame < math.floor(untilTime * 60 + 0.5) do
			w.Frame += 1
			w.Now = w.Frame / 60
			w.Work[w.Frame] = {}
			w.Extra = {}
			table.sort(w.Events, function(a, b) return if a.At == b.At then a.Seq < b.Seq else a.At < b.At end)
			while w.Events[1] and w.Events[1].At <= w.Now + 1e-9 do
				table.remove(w.Events, 1).Fn()
			end
			perFrame(w.Now)
			local view = w.View
			if view then w.camera(function() view:Update(DT) end) end
			w.Looks[w.Frame] = w.look()
		end
	end
	function w.look(): string
		local out = { "camera " .. cf17(prop(camera, "CFrame")) .. " focus " .. cf17(prop(camera, "Focus")) .. " fov "
			.. n17(prop(camera, "FieldOfView")) .. " " .. tostring(prop(camera, "CameraType")) }
		walk(workspace, function(d)
			if d:IsA("BasePart") then
				table.insert(out, label(d) .. " " .. n17(prop(d, "LocalTransparencyModifier")) .. " " .. n17(prop(d, "Transparency")))
			end
		end)
		local hero = state.Entities[1]
		table.insert(out, "hero " .. cf17(prop(hero.Root, "CFrame")) .. " " .. tostring(prop(hero.Humanoid, "AutoRotate")))
		for _, note in w.Extra do table.insert(out, note) end
		return table.concat(out, "\n")
	end
	return w
end

local function sum(w, kind: string, from: number, to: number): number
	local n = 0
	for frame = math.floor(from * 60 + 0.5), math.floor(to * 60 + 0.5) - 1 do n += (w.Work[frame] or {})[kind] or 0 end
	return n
end
local function busy(w, kind: string, from: number, to: number): number
	local n = 0
	for frame = math.floor(from * 60 + 0.5), math.floor(to * 60 + 0.5) - 1 do
		if ((w.Work[frame] or {})[kind] or 0) > 0 then n += 1 end
	end
	return n
end
local function scansOf(w, model, from: number, to: number): number
	local n = 0
	for _, scan in w.ScanLog do
		if scan.Of == model and scan.Frame >= math.floor(from * 60 + 0.5) and scan.Frame < math.floor(to * 60 + 0.5) then n += 1 end
	end
	return n
end
local function live(models): number
	local n = 0
	for _, model in models do
		for event in EVENTS do
			local s = rawget(model, "Signals")[event]
			if s then n += s:Live() end
		end
	end
	return n
end

-- The scene -----------------------------------------------------------------------------------
-- The view rests behind the hero (pivot 0, 4.4, 0; lens near 1.8, 6.6, 10.3). A wall stands off the right
-- shoulder, a canopy hangs over the hero and a beam crosses the boom once it is tagged.
local SWING = math.rad(100) / 60 / Config.Camera.MouseSensitivity -- mouse pixels a frame that turn the view 100 degrees in a second
local STEADY_FROM, STEADY_TO = 4.5, 6
local function crosserX(t: number): number
	if t < 1 then return 0.8 end
	if t < 2.5 then return 0.8 + 11.2 * (t - 1) / 1.5 end
	if t < 2.6 then return 12 end
	if t < 4 then return 12 - 11.2 * (t - 2.6) / 1.4 end
	if t < 8.2 then return 0.8 end
	if t < 8.6 then return 0.8 + 11.2 * (t - 8.2) / 0.4 end
	if t < 9 then return 12 - 11.2 * (t - 8.6) / 0.4 end
	return 0.8
end

local function scene(w, expect)
	local Clearance = w.Clearance
	local wall = w.New("Part", { Name = "Wall", Size = V3.new(2, 12, 9), CFrame = CF.new(3.2, 6, -1.5), CollisionGroup = "WorldGeometry", Anchored = true })
	wall.Parent = w.Map
	local canopy = w.roof("Canopy", { { "Slab", V3.new(8, 0.5, 8), V3.new(0, 7.75, 0) }, { "Eave", V3.new(8, 0.5, 0.5), V3.new(0, 7.25, 3.75) } })
	w.tag(canopy, TAG, true)
	local beam = w.roof("Beam", { { "Lintel", V3.new(4, 1, 2), V3.new(1, 6.5, 5) } })
	-- A long roof first seen with only its far half streamed in; the near half arrives over the boom in play.
	local gallery = w.roof("Gallery", { { "FarSlab", V3.new(4, 1, 2), V3.new(1, 6.5, -12) } })
	w.tag(gallery, TAG, true)
	local hero = w.rig("Hero", 1, "Player", V3.new(0, 3, 0))
	local hatAccessory = w.New("Accessory", { Name = "StrawHat" }) -- a wide brim over the head, as the straw hat in film 10
	hatAccessory.Parent = hero.Model
	local hat = w.part("Handle", hero.At, hatAccessory)
	local bandit = w.rig("Bandit", 2, "Enemy", V3.new(6, 3, -8))
	local view = w.Controller.new(w.State)
	view.OnLockChanged = function(id) table.insert(w.Extra, "lock " .. tostring(id)) end
	w.View = view
	local lurker, crosser, passer, lostHand, newHand, sword, behind
	local function fade(part): number return prop(part, "LocalTransparencyModifier") end

	w.at(0.2, function() lurker = w.rig("Lurker", 4, "Enemy", V3.new(-0.5, 3, 8)) end)
	w.at(0.3, function() passer = w.rig("Passer", 5, "Enemy", V3.new(1.7, 4.8, 9.6)) end) -- on the boom near the lens
	w.at(0.5, function() crosser = w.rig("Crosser", 3, "Enemy", V3.new(0.8, 3, 6)) end) -- its head sits on the boom
	w.at(0.7, function() w.State.Entities[5] = nil end) -- dropped from the fight while its body stays
	w.at(0.9, function() passer.Model.Parent = nil end)
	w.at(1, function() w.Registered = true end)
	-- 1.2 s: the crosser still covers the lens-to-player line (it clears it near x 3.5, 1.37 s; Combat 19 Dec)
	w.at(1.2, function()
		lostHand = crosser.Model.LeftHand
		lostHand.Parent = nil
	end)
	w.at(2, function() newHand = w.part("LeftHand", crosser.At, crosser.Model) end)
	w.at(2.6, function()
		local slab = w.New("Part", { Name = "NearSlab", Size = V3.new(4, 0.5, 4), CFrame = CF.new(V3.new(1, 6.8, 4)), CanQuery = false, Anchored = true })
		slab.Parent = gallery
	end)
	w.at(2.62, function() lostHand.Parent = crosser.Model end) -- the limb that left mid-fade streams back in
	w.at(3, function() w.tag(beam, TAG, true) end)
	w.at(3.3, function() w.tag(beam, TAG, false) end) -- untagged while faded
	w.at(3.4, function() w.tag(beam, TAG, true) end)
	w.at(3.5, function() lurker.Model.Parent = nil end) -- streams out whole while faded
	w.at(3.6, function() w.State.Entities[4] = nil end)
	w.at(4.3, function() -- the same model streams back in, off to the side
		w.place(lurker, V3.new(-9, 3, 2))
		lurker.Model.Parent = w.Fighters
		w.State.Entities[4] = lurker
	end)
	-- A walk-in roof as RoofFades tags the overworld's: one solid, queryable roof part in WorldGeometry,
	-- tagged on itself (no folder), its eave over the boom.
	local eave
	w.at(4.35, function()
		eave = w.New("Part", { Name = "Eave", Size = V3.new(4, 0.6, 3), CFrame = CF.new(V3.new(1, 6.2, 7.5)), CollisionGroup = "WorldGeometry",
			Anchored = true })
		eave.Parent = w.Map
		w.tag(eave, TAG, true)
	end)
	w.at(4.45, function()
		expect("a walk-in roof tagged on its own part leaves the boom at full length", view.Occluded > 10 and view.BoomRatio == 1,
			string.format("boom %.2f, ratio %.2f", view.Occluded, view.BoomRatio))
		expect("and fades while it hides the player", fade(eave) == Clearance.RoofFade, fade(eave))
	end)
	-- A timber frame tagged the same way: a rafter a stud beside the lens-to-head line sits inside the padded box
	-- (as a whole building's frame would) but not on the line, so it stays solid.
	local rafter
	w.at(4.4, function() -- placed and read before the steady window that opens at 4.5
		local lens, head = prop(w.Camera, "CFrame").P, prop(w.Camera, "Focus").P
		local mid, line = (lens + head) * 0.5, (lens - head).Unit
		local side = line:Cross(V3.new(0, 1, 0)).Unit
		rafter = w.New("Part", { Name = "Rafter", Size = V3.new(0.4, 0.4, 0.4), CFrame = CF.new(mid + side * 1.0), CollisionGroup = "WorldGeometry",
			Anchored = true })
		rafter.Parent = w.Map
		w.tag(rafter, TAG, true)
	end)
	w.at(4.48, function()
		expect("a tagged timber beside the line, though inside its padded box, stays solid", fade(rafter) == 0, fade(rafter))
		expect("while the eave on the line stays faded", fade(eave) == Clearance.RoofFade, fade(eave))
	end)
	w.at(6.5, function() sword = w.part("Sword", hero.At, hero.Model) end)
	w.at(7.2, function() w.camera(function() view:Impulse(V3.new(1, 0, 0), 1.5, 2) end) end)
	w.at(7.6, function() sword.Parent = nil end)
	w.at(8, function() w.tag(beam, TAG, false) end)
	w.at(8.1, function() canopy.Parent = nil end)
	w.at(8.15, function() canopy.Parent = w.Map end)
	w.at(9.2, function() view.DialogueFrame = CF.lookAt(V3.new(3, 5, -4), V3.new(0, 4.5, 0)) end)
	w.at(9.5, function() view.DialogueFrame = nil end)
	w.at(9.8, function()
		local root = crosser.Root
		crosser.Root = nil -- WorldStateController drops a root that streams out
		root.Parent = nil
	end)
	w.at(10, function() crosser.Root = w.part("HumanoidRootPart", crosser.At, crosser.Model) end)
	w.at(10.3, function() w.camera(function() view:SetLock(3) end) end)
	w.at(10.35, function() w.camera(function() view:SetLock(nil) end) end)
	w.at(10.8, function()
		w.camera(function() view:Destroy() end)
		w.View = nil
	end)

	-- film 10 (20 Dec): Shen stood beyond the player on the lens line and the player's own hat hid him through his warning.
	w.at(1.5, function() behind = w.rig("Behind", 6, "Enemy", V3.new(0, 3, -10)) end)
	w.at(1.53, function()
		expect("the player's hat eases toward see-through when it hides a foe behind them", fade(hat) > 0 and fade(hat) < Clearance.Fade, fade(hat))
	end)
	w.at(1.8, function()
		expect("and holds at Fade, never invisible, the body left solid", fade(hat) == Clearance.Fade and fade(hero.Model.Head) == 0, fade(hat))
	end)
	w.at(3, function() w.place(behind, V3.new(14, 3, -10)) end)
	w.at(3.3, function() expect("the hat is solid again once the line clears", fade(hat) == 0, fade(hat)) end)
	w.at(0.25, function() -- film 10 (20 Dec): a one-frame switch read as a pop, so the fade eases in over Clearance.Ease
		expect("a foe stepping into the lens eases in, not at once", fade(lurker.Model.UpperTorso) > 0 and fade(lurker.Model.UpperTorso) < Clearance.Fade, fade(lurker.Model.UpperTorso))
	end)
	w.at(0.45, function()
		expect("a foe that steps between the lens and the player fades", fade(lurker.Model.UpperTorso) == Clearance.Fade and fade(lurker.Model.Head) == Clearance.Fade)
		expect("a foe off to the side stays solid", fade(bandit.Model.UpperTorso) == 0)
	end)
	w.at(0.6, function()
		expect("before CameraProbe exists the probe ignores the fighters (a foe's head on the boom)", view.Occluded > 10, view.Occluded)
	end)
	w.at(0.8, function()
		expect("a body dropped from the fight blocks that probe again", view.Occluded < 10, view.Occluded)
	end)
	w.at(0.95, function()
		expect("both foes in the lens fade", fade(crosser.Model.Head) == Clearance.Fade and fade(lurker.Model.Head) == Clearance.Fade)
	end)
	w.at(2.55, function()
		expect("a foe that walks out of the lens is drawn solid again", fade(crosser.Model.UpperTorso) == 0 and fade(newHand) == 0)
	end)
	w.at(2.64, function() expect("a limb that streamed out mid-fade comes back solid", fade(lostHand) == 0, fade(lostHand)) end)
	w.at(2.7, function()
		expect("a roof whose near half streams in after it was first seen fades over the player",
			fade(gallery.NearSlab) == Clearance.RoofFade and fade(gallery.FarSlab) == Clearance.RoofFade, fade(gallery.NearSlab))
	end)
	w.at(3.2, function() expect("a roof tagged in play fades while it hides the player", fade(beam.Lintel) == Clearance.RoofFade) end)
	w.at(3.35, function() expect("a roof untagged while faded is drawn solid", fade(beam.Lintel) == 0, fade(beam.Lintel)) end)
	w.at(3.45, function() expect("and fades again when it is tagged back", fade(beam.Lintel) == Clearance.RoofFade) end)
	w.at(4.2, function()
		expect("the foe fades again as it walks back, with the limbs that streamed in", fade(crosser.Model.UpperTorso) == Clearance.Fade
			and fade(newHand) == Clearance.Fade and fade(lostHand) == Clearance.Fade)
	end)
	w.at(4.4, function()
		expect("a foe that left while faded comes back solid", fade(lurker.Model.UpperTorso) == 0 and fade(lurker.Model.Head) == 0)
	end)
	w.at(7.4, function()
		expect("the boom swung into the wall is squeezed and the lens cranes up", view.BoomRatio < Clearance.CraneFrom and view.Crane.Value > 0,
			view.BoomRatio)
		expect("the player's body thins with the lens pressed close, its root left alone", fade(hero.Model.UpperTorso) > 0 and fade(hero.Root) == 0,
			fade(hero.Model.UpperTorso))
	end)
	w.at(9.4, function() expect("a conversation draws every foe solid", fade(crosser.Model.UpperTorso) == 0) end)
	w.at(9.9, function() expect("a foe whose root streamed out is drawn solid", fade(crosser.Model.UpperTorso) == 0) end)
	w.at(10.2, function() expect("it fades again once its root streams back in", fade(crosser.Model.UpperTorso) == Clearance.Fade) end)
	w.at(10.34, function() expect("the locked target is drawn solid", fade(crosser.Model.UpperTorso) == 0) end)

	w.run(11, function(t: number)
		if crosser then w.place(crosser, V3.new(crosserX(t), 3, 6)) end
		if t > 6 and t <= 7 then view:Look(V2.new(-SWING, 0)) end
		if t > 7.5 and t <= 8 then view:Look(V2.new(2 * SWING, 0)) end
	end)

	-- Outside Workspace only resets to solid are written, ready for a return: the foe that left whole while
	-- faded, and the limb that left mid-fade (streaming brings the same instance back).
	local stray, lostReset = 0, false
	for _, write in w.Detached do
		if write.Part == lostHand and write.Value == 0 then lostReset = true end
		if write.Value ~= 0 or not (within(write.Part, lurker.Model) or write.Part == lostHand) then stray += 1 end
	end
	expect("a limb that streamed out mid-fade is reset to solid while it is away", lostReset)
	expect("outside Workspace only the foe and the limb that left while faded are written, and only to reset them",
		#w.Detached > 0 and stray == 0, stray .. " of " .. #w.Detached)
	expect("teardown leaves no foe's descendant signals connected", live({ bandit.Model, crosser.Model, lurker.Model, passer.Model }) == 0)
	return { Hero = hero, Crosser = crosser }
end

-- Running and comparing -------------------------------------------------------------------------
local function play(sources, expect)
	local w = newWorld(sources)
	w.Cast = scene(w, expect)
	ACTIVE = nil
	return w
end

local function compare(a, b): (boolean, string)
	for frame = 1, math.max(#a.Looks, #b.Looks) do
		local x, y = a.Looks[frame], b.Looks[frame]
		if x ~= y then
			local xs, ys = string.split(x or "", "\n"), string.split(y or "", "\n")
			for i = 1, math.max(#xs, #ys) do
				if xs[i] ~= ys[i] then return false, string.format("frame %d: %s | %s", frame, tostring(xs[i]), tostring(ys[i])) end
			end
		end
	end
	return true, string.format("%d frames", #a.Looks)
end

local now = play(NOW, function(name: string, ok: any, detail: any)
	check(name .. (if ok or detail == nil then "" else " (" .. tostring(detail) .. ")"), ok)
end)
local before = play(BEFORE, function() end)
local same, info = compare(now, before)
check("every frame is drawn as the reference revision draws it (" .. info .. ")", same)

-- A steady view: the foe holds in the lens, the beam over the boom stays faded and nothing moves.
local frames = math.floor((STEADY_TO - STEADY_FROM) * 60 + 0.5)
local steady = {}
for _, kind in { "Fade", "Filter", "Group", "Tagged", "Scans" } do steady[kind] = sum(now, kind, STEADY_FROM, STEADY_TO) end
check("a steady view writes no transparency (" .. steady.Fade .. " writes)", steady.Fade == 0)
check("a steady view sets no probe filter or group (" .. steady.Filter + steady.Group .. " sets)", steady.Filter == 0 and steady.Group == 0)
check("a steady view fetches no tag list and scans no body (" .. steady.Tagged + steady.Scans .. ")", steady.Tagged == 0 and steady.Scans == 0)
check("a foe that fades again unchanged is not rescanned", scansOf(now, now.Cast.Crosser.Model, 8.2, 9.15) == 0)
print(string.format("steady %.1f-%.1f s (%d frames): fade writes %d on %d frames (reference %d on %d), filter sets %d (reference %d), tag fetches %d (reference %d), scans %d (reference %d); writes outside Workspace %d (reference %d)",
	STEADY_FROM, STEADY_TO, frames, steady.Fade, busy(now, "Fade", STEADY_FROM, STEADY_TO), sum(before, "Fade", STEADY_FROM, STEADY_TO),
	busy(before, "Fade", STEADY_FROM, STEADY_TO), steady.Filter + steady.Group, sum(before, "Filter", STEADY_FROM, STEADY_TO) + sum(before, "Group", STEADY_FROM, STEADY_TO),
	steady.Tagged, sum(before, "Tagged", STEADY_FROM, STEADY_TO), steady.Scans, sum(before, "Scans", STEADY_FROM, STEADY_TO), #now.Detached, #before.Detached))

-- The guard that turns (CombatSettings.Flow): not locked on, a raised guard comes round to a foe; nothing turns it without Flow.
local function guard(flow, seconds, move, setup)
	local w = newWorld(NOW)
	local hero = w.rig("Hero", 1, "Player", V3.new(0, 3, 0))
	w.rig("Bandit", 2, "Enemy", V3.new(8 * math.sin(math.rad(120)), 3, -8 * math.cos(math.rad(120))))
	hero.Humanoid.MoveDirection = move or V3.new(0, 0, 0)
	hero.Model:SetAttribute("AsuraFlow", flow)
	hero.Snapshot = { State = "Blocking", StateElapsed = 0, StateDuration = 0 }
	w.View = w.Controller.new(w.State)
	if setup then setup(w) end
	w.run(seconds, function() end)
	local look = prop(hero.Root, "CFrame").LookVector
	ACTIVE = nil
	return math.deg(math.atan2(look.X, -look.Z)), prop(hero.Humanoid, "AutoRotate")
end
local turned, free = guard(true, 0.2)
check(string.format("a guard is 48 degrees round after 0.2 s (%.1f)", turned), math.abs(turned - 48) < 4.1 and free == false)
check("and faces him in the end", math.abs(guard(true, 1) - 120) < 0.1)
check("backing away from him changes nothing", math.abs(guard(true, 1, V3.new(-1, 0, 0)) - 120) < 0.1)
check("a nearer foe on the floor below is left alone", math.abs(guard(true, 1, nil, function(w) w.rig("Below", 3, "Enemy", V3.new(-2, -9, 0)) end) - 120) < 0.1)
check("let go of a lock with the guard up, and it stays on him", math.abs(guard(true, 2.5, nil, function(w)
	w.rig("Other", 3, "Enemy", V3.new(-7, 3, 0))
	w.at(0.05, function() w.camera(function() w.View:SetLock(2) end) end)
	w.at(1.5, function() w.camera(function() w.View:SetLock(nil) end) end)
end) - 120) < 0.6)
check("without Flow it stays where it was", math.abs(guard(nil, 1)) < 0.1)
-- The Bulwark (1.7 scale) at the player's side with the lock on nobody: the lens stands back, the wall tilt is judged from
-- where it always was, his chest fades where it hides the player and his hammer stays solid.
do
	local w = newWorld(NOW)
	local C = w.Clearance
	local function piece(size, at) return { Size = size, CFrame = CF.new(at), Transparency = 0, LocalTransparencyModifier = 0, IsA = function(_, c) return c == "BasePart" end, GetAttribute = function(p, n) return p[n] end } end
	local lens, player = V3.new(0, 7, 16), V3.new(0, 3, 0)
	local root, chest, hammer = piece(V3.new(3, 3, 2), V3.new(0, 5, 7)), piece(V3.new(3, 3, 2), V3.new(0, 5, 7)), piece(V3.new(3, 3, 4), V3.new(1, 13, 7))
	root.Position, root.Transparency = V3.new(0, 5, 7), 1
	local link = { Connect = function() return { Disconnect = function() end } end }
	local parts = { root, chest, hammer }
	local model = { GetDescendants = function() return parts end, DescendantAdded = link, DescendantRemoving = link, FindFirstChild = function() return nil end }
	for _, part in parts do part.IsDescendantOf = function() return true end end
	local function look(locked, at, frames)
		root.Position = at or root.Position
		for _ = 1, frames or 20 do C.step({ { Model = model, Root = root, Locked = locked, Boss = true } }, lens, player, DT) end
		return chest.LocalTransparencyModifier, hammer.LocalTransparencyModifier
	end
	local body, maul = look(false, nil, 1)
	check("a boss's chest eases into its fade", body > 0 and body < C.Fade)
	body, maul = look(false)
	check("the chest on the line fades and the raised hammer stays solid", math.abs(body - C.Fade) < 1e-9 and maul == 0)
	hammer.CFrame = CF.new(0, 5, 9)
	body, maul = look(false)
	check("the hammer fades when it comes between, by where it is now", math.abs(maul - C.Fade) < 1e-9)
	body, maul = look(true, nil, 1)
	check("locked, he is solid at once", body == 0 and maul == 0)
	look(false)
	body, maul = look(false, V3.new(0, 5, -4))
	check("once he is past the player he is solid again", body == 0 and maul == 0)

	-- Most bosses are one skinned body cut in chunks, whose boxes never move with the pose.
	w = newWorld(NOW)
	C = w.Clearance
	chest.AsuraSkinned, hammer.CFrame, chest.LocalTransparencyModifier, hammer.LocalTransparencyModifier = "true", CF.new(1, 13, 7), 0, 0
	body, maul = look(false, V3.new(0, 5, 7), 60)
	check("a boss of one skinned body fades whole, never in patches", math.abs(body - C.Fade) < 1e-6 and math.abs(maul - C.Fade) < 1e-6)

	w = newWorld(NOW)
	w.Scale = 1.7
	local hero = w.rig("Hero", 1, "Player", V3.new(0, 3, 0))
	local bull = w.rig("Bull", 2, "Enemy", V3.new(0, 3, -6))
	bull.Boss = true
	local view = w.Controller.new(w.State)
	w.View = view
	local function stand(z)
		w.place(bull, V3.new(0, 3, z))
		w.run(w.Now + 3, function() end)
		return view.Distance.Value + view.Room.Value
	end
	check("six studs off, the lens stands 16 back", math.abs(stand(-6) - 16) < 0.05)
	check("and the wall tilt is judged from 10.5", math.abs(view.Distance.Value - 10.5) < 0.05)
	w.place(bull, V3.new(0, 20, -6))
	w.run(w.Now + 3, function() end)
	check("flying over the player he moves nothing", math.abs(view.Distance.Value + view.Room.Value - 10.5) < 0.05)
	check("fourteen off, 10.5 as ever", math.abs(stand(-14) - 10.5) < 0.05)
	bull.Boss = false
	check("an ordinary foe moves nothing", math.abs(stand(-6) - 10.5) < 0.05)
	-- Locked on: how far to the player's right the foe stands in the picture, in degrees between the two of them.
	local function beside(z)
		stand(z)
		local lens = view.Camera.CFrame
		local a, b = lens:PointToObjectSpace(hero.Root.Position), lens:PointToObjectSpace(bull.Root.Position)
		return math.deg(math.atan2(b.X, -b.Z) - math.atan2(a.X, -a.Z))
	end
	view:SetLock(2)
	local far, close = beside(-14), beside(-4.5)
	check("a locked foe at sword's reach stands beside the player in the picture, not behind him", close > 10 and close < 16, close)
	check("one far off is seen as before", far > 4 and far < 8, far)
	view:ToggleShoulder()
	check("the shoulder key puts him on the other side", math.abs(beside(-4.5) + close) < 0.2, beside(-4.5))
	view:ToggleShoulder()
	-- Where the middle of the pair stands in the picture, degrees right of its centre; and where forward goes, off the foe.
	local function middle(z)
		beside(z)
		local lens = view.Camera.CFrame
		local a, b = lens:PointToObjectSpace(hero.Root.Position), lens:PointToObjectSpace(bull.Root.Position)
		return math.deg(math.atan2(b.X, -b.Z) + math.atan2(a.X, -a.Z)) / 2
	end
	local mid = middle(-4.5)
	check("up close the pair stands near the middle of the picture", mid < 0 and mid > -9, mid)
	do -- and he, whom you watch, nearer to it than you are
		local lens = view.Camera.CFrame
		local a, b = lens:PointToObjectSpace(hero.Root.Position), lens:PointToObjectSpace(bull.Root.Position)
		check("the foe nearest the middle", math.abs(b.X / b.Z) < math.abs(a.X / a.Z) and math.deg(math.atan2(math.abs(b.X), -b.Z)) < 5, b.X / -b.Z)
	end
	local function swing(seconds) -- how far the view turns while the gap opens for so long and closes again
		stand(-6)
		local from, most = view.Yaw.Value + view.SideYaw.Value + view.Centre.Value, 0
		for _, z in { -14, -6 } do
			w.place(bull, V3.new(0, 3, z))
			w.run(w.Now + seconds, function() most = math.max(most, math.abs(view.Yaw.Value + view.SideYaw.Value + view.Centre.Value - from)) end)
		end
		return math.deg(most)
	end
	local sway = swing(0.6)
	check("a dodge out and a step back in barely turns the view", sway < 9, sway)
	-- Circling him at a run, 22 studs a second at 6 studs: whichever way round, he stands clear of the player in the picture.
	-- `every`: a foe's body arrives in steps, not each frame.
	local function circled(way, every)
		w.place(bull, V3.new(0, 3, -6))
		w.run(w.Now + 1.5, function() end)
		local least, a = 99, math.pi
		for i = 1, 90 do
			a += way * 22 / 6 * DT
			if i % (every or 1) == 0 then w.place(bull, V3.new(math.sin(a) * 6, 3, math.cos(a) * 6)) end
			w.run(w.Now + DT, function() end)
			local lens = view.Camera.CFrame
			local me, him = lens:PointToObjectSpace(hero.Root.Position), lens:PointToObjectSpace(bull.Root.Position)
			if i > 40 then least = math.min(least, math.deg(math.atan2(him.X, -him.Z) - math.atan2(me.X, -me.Z))) end
		end
		return least
	end
	for _, every in { 3, 5 } do -- 20 and 12 a second
		local one, other = circled(1, every), circled(-1, every)
		check(string.format("nor when his body arrives %d times a second (%.1f, %.1f)", 60 / every, one, other), one > 8 and other > 8)
	end
	local one, other = circled(1), circled(-1)
	check("circling one way, the foe stands clear of him " .. string.format("%.1f", one), one > 8)
	check("circling the other way too " .. string.format("%.1f", other), other > 8)
	-- The lead is for circling alone: a jump to a foe a quarter turn round, or a stop, must not carry the view past him.
	local function past(prepare, seconds, way)
		local x, z = prepare()
		w.place(bull, V3.new(x, 3, z))
		local to, over, first = math.atan2(-x, -z), 0, nil
		w.run(w.Now + seconds, function()
			local off = math.atan2(math.sin(view.Yaw.Value - to), math.cos(view.Yaw.Value - to))
			first = first or -(way or -off)
			if off * first < 0 then over = math.max(over, math.deg(math.abs(off))) end
		end)
		return over
	end
	local jumped = past(function()
		w.place(bull, V3.new(0, 3, -6))
		w.run(w.Now + 1.5, function() end)
		return 6, 0
	end, 1)
	check("a jump to a foe a quarter turn round ends on him " .. string.format("%.1f", jumped), jumped < 2)
	local stopped = past(function()
		circled(1)
		local a = math.pi + 90 * 22 / 6 * DT
		return math.sin(a) * 6, math.cos(a) * 6
	end, 1, 1)
	check("a foe who stops circling is hardly passed " .. string.format("%.1f", stopped), stopped < 11)
	do -- he runs past, from 5 studs before you to 5 behind (Pipeline's film of 24 Dec)
		stand(-5)
		w.run(w.Now + 1, function() end)
		local was, fastest, settled = view.Camera.CFrame.LookVector, 0, nil
		local began = w.Now
		for i = 1, 90 do
			w.place(bull, V3.new(0.4, 3, -5 + math.min(i / 9, 1) * 10))
			w.run(w.Now + DT, function() end)
			local look = view.Camera.CFrame.LookVector
			fastest = math.max(fastest, math.deg(math.acos(math.clamp(look:Dot(was), -1, 1))))
			was = look
			local him = view.Camera.CFrame:PointToObjectSpace(bull.Root.Position)
			if not settled and him.Z < 0 and math.deg(math.atan2(math.abs(him.X), -him.Z)) < 20 then settled = w.Now - began end
		end
		check("a foe running past does not flip the picture", fastest < 9, fastest)
		check("and he is in it again soon after", settled and settled < 0.75, settled)
		stand(-6)
	end
	-- Skarn over the arena: near and far, low and high. The lens stays off the ground (0; the player's root is at 3) and the
	-- player stays in the picture above the bars, whose top is 24 degrees under its middle.
	for _, at in { V3.new(0, 18, -40), V3.new(0, 33, -30), V3.new(0, 33, -12), V3.new(0, 45, -60), V3.new(0, 55, -18), V3.new(0, 55, -26), V3.new(0, 55, -40) } do
		w.place(bull, at)
		w.run(w.Now + 3, function() end)
		local lens = view.Camera.CFrame
		local me, him = lens:PointToObjectSpace(hero.Root.Position), lens:PointToObjectSpace(bull.Root.Position)
		local below, above = math.deg(math.atan2(-me.Y, -me.Z)), math.deg(math.atan2(him.Y, -him.Z))
		local said = string.format("(%d up, %d off): lens %.1f over the floor, he stands %.0f under the middle, the foe %.0f over it", at.Y - 3, -at.Z, lens.Position.Y, below, above)
		check("a foe overhead leaves the lens off the ground " .. said, lens.Position.Y > 1.2)
		check("and both of them in the picture " .. said, below < 24 and above < 35)
	end
	do
		stand(-6)
		w.place(bull, V3.new(0, 40, -6))
		w.run(w.Now + 8, function() end)
		check("a boss flying over is not up close", view.Duel.Value < 0.01, view.Duel.Value)
		-- A leap of 28 studs up and down again beside you (BossMotion's own arc and height).
		for _, long in { 0.6, 1.5 } do
			stand(-6)
			local function facing() return view.Yaw.Value + view.SideYaw.Value + view.Centre.Value end
			local from, most = facing(), 0
			for i = 1, math.floor(long * 60) + 60 do
				w.place(bull, V3.new(0, 3 + 28 * math.sin(math.pi * math.min(i / 60 / long, 1)), -6))
				w.run(w.Now + DT, function() end)
				most = math.max(most, math.abs(facing() - from))
			end
			check(string.format("a leap of %.1f s beside you does not swing the view", long), math.deg(most) < 5, math.deg(most))
		end
		stand(-6)
		view:SetLock(2)
	end
	check("far off it is framed as before", math.abs(middle(-14)) > 2, middle(-14))
	local function forward(x, z)
		w.place(bull, V3.new(x, 3, z))
		w.run(w.Now + 3, function() end)
		local before = view.Camera.CFrame
		view:Steer()
		local look, to = view.Camera.CFrame.LookVector, bull.Root.Position - hero.Root.Position
		local tilt = view.Camera.CFrame.LookVector.Y - before.LookVector.Y
		view:Unsteer()
		local same = (view.Camera.CFrame.LookVector - before.LookVector).Magnitude + (view.Camera.CFrame.Position - before.Position).Magnitude
		return math.abs(math.deg((math.atan2(look.X, look.Z) - math.atan2(to.X, to.Z) + math.pi) % (2 * math.pi) - math.pi)), math.abs(tilt), same
	end
	for _, at in { { 0, -4.5 }, { 5, 2 }, { -3, 6 } } do
		local off, tilt, same = forward(at[1], at[2])
		check(string.format("locked on, forward goes at the foe (%g, %g)", at[1], at[2]), off < 0.01, off)
		check("the view keeps its tilt meanwhile and is put back as it was", tilt < 1e-6 and same < 1e-9, tilt .. " " .. same)
	end
	-- The lock ends in the middle of a run at him: forward stays where it was while the lens goes home.
	stand(-4.5)
	view:SetLock(nil)
	local veer = 0
	for _ = 1, 90 do
		w.run(w.Now + DT, function() end)
		local look = view:Heading().LookVector
		veer = math.max(veer, math.abs(math.deg((math.atan2(-look.X, -look.Z) - view.Yaw.Value + math.pi) % (2 * math.pi) - math.pi)))
	end
	check("when the lock ends the feet keep their line", veer < 1.2, veer)
	w.run(w.Now + 3, function() end)
	local free = view.Camera.CFrame
	view:Steer()
	check("then, with no lock, the controls read the view itself", view.Camera.CFrame == free and view.Steered == nil)
	view:Unsteer()
	stand(-6)
	check("and letting go brings the lens home", math.abs(view.Duel.Value) < 0.01 and math.abs(view.Centre.Value) < 0.01 and math.abs(view.SideYaw.Value) < 0.01)
	-- A boss shot 40 studs off: how far the lens jumps in one frame once it is over, and where it ends up.
	local function homeward()
		local ends = w.Now + 0.3
		w.Cinematics.step = function(_, _, camera)
			if w.Now >= ends then return false end
			camera.CFrame, camera.FieldOfView = CF.new(40, 10, 0), 56
			return true
		end
		view.BossShotState = {}
		w.run(ends - 2 * DT, function() end) -- the last frames of the shot itself are measured too
		local jump, was = 0, view.Camera.CFrame.Position
		for _ = 1, 40 do
			w.run(w.Now + DT, function() end)
			jump = math.max(jump, (view.Camera.CFrame.Position - was).Magnitude)
			was = view.Camera.CFrame.Position
		end
		return jump, (was - V3.new(0, 3, 0)).Magnitude
	end
	local jump, away = homeward()
	check("after a boss shot the lens glides home, never cuts", jump > 0.5 and jump < 5, jump)
	check("and is home with the player when his protection ends", away < 14 and view.Return == nil, away)
	w.Calm = true
	check("with reduced motion it cuts", homeward() > 20)
	w.Calm = false
	local function wide(speed, sprint, state)
		hero.Snapshot = { Sprinting = sprint, State = state or "Idle" }
		hero.Root.AssemblyLinearVelocity = V3.new(0, 0, -speed)
		w.run(w.Now + 2, function() end)
		return view.MovementFov.Value
	end
	check("a sprint widens the view 5 degrees", math.abs(wide(30, true) - 5) < 0.05)
	hero.Snapshot, hero.Age, hero.UpdatedAt = { State = "DeathblowAttacker", StateElapsed = 0 }, 0, w.Now -- one sample: the camera ages it
	w.run(w.Now + 0.46, function() end)
	local turned = math.deg(view.SideYaw.Value)
	check("his own finishing blow is seen from the side as the blade goes in", turned > 28 and turned < 36, turned)
	w.run(w.Now + 0.64, function() end) -- 1.1 s: CombatSettings' attacker lock
	check("and the view is nearly home when he can move again", math.deg(view.SideYaw.Value) < 4, math.deg(view.SideYaw.Value))
	check("a run does not, nor a sprint held standing still, nor a cut", math.abs(wide(22, false)) < 0.05 and math.abs(wide(0, true)) < 0.05 and math.abs(wide(30, true, "Startup")) < 0.05)
end

-- Skarn, near and far (24 Dec): the lens stays out of his body, and the boss of the player's own fight stays locked however far he flies.
do
	local shape = Bodies.Shapes.WyrmSculpt
	local function gap(lens, root, scale) -- studs between the lens and his nearest capsule
		local least = math.huge
		for _, c in shape.Capsules do
			local a = root:PointToWorldSpace(V3.new(c.A[1], c.A[2], c.A[3]) * scale)
			local along = root:PointToWorldSpace(V3.new(c.B[1], c.B[2], c.B[3]) * scale) - a
			local t = math.clamp((lens - a):Dot(along) / along:Dot(along), 0, 1)
			least = math.min(least, (lens - a - along * t).Magnitude - c.Radius * scale)
		end
		return least
	end
	local function skarn(at)
		local w = newWorld(NOW)
		w.Scale = 5.8
		local hero = w.rig("Hero", 1, "Player", V3.new(0, 3, 0))
		local foe = w.rig("Skarn", 2, "Enemy", at)
		foe.Boss = true
		foe.Model:SetAttribute("AsuraBody", "WyrmSculpt")
		foe.Model:SetAttribute("AsuraEncounter", "AzureWyrm")
		local view = w.Controller.new(w.State)
		w.View, w.Fight = view, "AzureWyrm"
		return w, view, hero, foe
	end
	-- He turns half round beside a player who has not locked on. Four places to stand, both ways round, his body arriving 25 times a second.
	local function sweeps(rise): (number, number, number)
		local inside, longest, fastest = 0, 0, 0
		for _, from in { 0.3, 1.9, 3.4, 5.1 } do
			for _, way in { -1, 1 } do
				local at = V3.new(math.sin(from) * 17, 17.4, math.cos(from) * 17)
				local w, view, _, foe = skarn(at)
				w.Clearance.OverMax = rise
				if rise == 0 then w.Clearance.OverBacks = { 0 } end
				local was, spell, a = nil, 0, from + math.pi * (if way > 0 then 0.3 else -0.3)
				for i = 1, 110 do
					if i > 40 and i % 5 < 2 then a += way * 3.5 * DT * 2.5 end
					foe.Root.CFrame = CF.new(at) * CF.Angles(0, a, 0)
					w.run(w.Now + DT, function() end)
					local lens = view.Camera.CFrame.Position
					if i > 40 then
						if was then fastest = math.max(fastest, (lens - was).Magnitude / DT) end
						spell = if gap(lens, foe.Root.CFrame, 5.8) < 0 then spell + 1 else 0
						inside += math.min(spell, 1)
						longest = math.max(longest, spell)
					end
					was = lens
				end
			end
		end
		return inside, longest, fastest
	end
	local old, oldLongest = sweeps(0)
	local now, longest, fastest = sweeps(math.rad(50))
	local said = string.format("%d frames inside him against %d, at most %d running against %d, %.0f studs/s", now, old, longest, oldLongest, fastest)
	check("the scene does put today's lens inside him " .. said, old > 40)
	check("a turning Skarn hardly touches the lens " .. said, now < old * 0.1 and longest <= 4)
	check("and it moves without a jerk " .. said, fastest < 50)

	-- With a wall behind the player there is no stepping back, and the lens must not count on it.
	for _, spot in { { 9, 180 }, { 9, 0 }, { 7, 180 }, { 14, 180 } } do
		local w, view, _, foe = skarn(V3.new(0, 17.4, -6))
		local wall = w.New("Part", { Name = "Wall", Size = V3.new(80, 80, 2), CFrame = CF.new(0, 20, spot[1] + 1), CollisionGroup = "WorldGeometry", Anchored = true })
		wall.Parent = w.Map
		foe.Root.CFrame = CF.new(0, 17.4, -6) * CF.Angles(0, math.rad(spot[2]), 0)
		w.run(w.Now + 3, function() end)
		local lens = view.Camera.CFrame.Position
		local free = gap(lens, foe.Root.CFrame, 5.8)
		check(string.format("a wall %d studs behind the player, Skarn turned %d: the lens is %.1f studs clear of him", spot[1], spot[2], free), free > 0 and lens.Z < spot[1])
	end
	-- A wall of a man's height: the lens is craned over it, and what counts is where the lens really is.
	for _, off in { 5, 4 } do
		local w, view, _, foe = skarn(V3.new(18 * math.sin(math.rad(45)), 17.4, 18 * math.cos(math.rad(45))))
		local wall = w.New("Part", { Name = "Wall", Size = V3.new(80, 5, 1), CFrame = CF.new(0, 2.5, off + 0.5), CollisionGroup = "WorldGeometry", Anchored = true })
		wall.Parent = w.Map
		foe.Root.CFrame = CF.new(foe.Root.Position) * CF.Angles(0, math.rad(270), 0)
		w.run(w.Now + 3, function() end)
		local free = gap(view.Camera.CFrame.Position, foe.Root.CFrame, 5.8)
		check(string.format("over a low wall %d studs behind the player the lens is %.1f studs clear of him", off, free), free > 0)
	end
	-- Drust right behind the player hides him without touching the lens: then, and only then, he goes see-through.
	for _, spot in { { 7, true }, { 13, false } } do
		local w = newWorld(NOW)
		w.Scale = 1.5
		w.rig("Hero", 1, "Player", V3.new(0, 3, 0))
		local foe = w.rig("Drust", 2, "Enemy", V3.new(0, 4.5, spot[1]))
		foe.Boss = true
		foe.Model:SetAttribute("AsuraBody", "BaizeP1Sculpt")
		local hide = foe.Model:FindFirstChild("UpperTorso")
		hide:SetAttribute("AsuraSkinned", "true")
		hide.AsuraSkinned, hide.Size, hide.CFrame, hide.LocalTransparencyModifier = "true", V3.new(5, 7, 12), CF.new(0, 4.5, spot[1]), 0
		w.View = w.Controller.new(w.State)
		w.run(w.Now + 2, function() end)
		check(string.format("Drust %d studs behind the player: see-through %s", spot[1], tostring(spot[2])), (hide.LocalTransparencyModifier > 0.3) == spot[2])
	end
	-- He is solid under a lens that has risen over him, the lens stays out of him when he falls, and a new body starts level.
	do
		local w, view, _, foe = skarn(V3.new(0, 17.4, 17))
		local hide = foe.Model:FindFirstChild("UpperTorso")
		hide:SetAttribute("AsuraSkinned", "true")
		hide.AsuraSkinned, hide.Size, hide.CFrame, hide.LocalTransparencyModifier = "true", V3.new(24, 24, 40), CF.new(0, 17.4, 17), 0
		w.run(w.Now + 2, function() end)
		check("over his back the lens has risen", view.Over.Value > math.rad(10))
		check("and he is not see-through under it", hide.LocalTransparencyModifier == 0)
		foe.Down = true
		w.run(w.Now + 1.5, function() end)
		check("fallen, he still has the lens outside him", gap(view.Camera.CFrame.Position, foe.Root.CFrame, 5.8) > 0)
		foe.Down = false
		w.run(w.Now + 1, function() end)
		w.rig("Hero", 1, "Player", V3.new(900, 3, 0))
		w.run(w.Now + DT * 1.5, function() end)
		check("a new body far away starts with a level view", view.Camera.CFrame.LookVector.Y > -math.sin(math.rad(14)))
		foe.Down = true
		foe.Model.Parent = nil
		w.run(w.Now + DT * 2, function() end)
		check("his body gone, he is off the list", #view.Bodies == 0)
	end

	-- His neck where the clip has it, not where it rests; and without joints he is his rest pose.
	local w = newWorld(NOW)
	local C = w.Clearance
	local root = { CFrame = CF.new(0, 17.4, 0), Position = V3.new(0, 17.4, 0) }
	local part = { CFrame = root.CFrame, IsA = function(_, c) return c == "BasePart" end }
	local bones = {}
	for _, c in shape.Capsules do
		for _, e in { c.A, c.B } do
			local rest = CF.new(V3.new(e[1], e[2], e[3]) * 5.8)
			table.insert(bones, { CFrame = rest, Parent = part, TransformedWorldCFrame = root.CFrame * rest, IsA = function(_, c2) return c2 == "Bone" end })
		end
	end
	local skin = { GetDescendants = function() return bones end }
	local model = { GetScale = function() return 5.8 end, FindFirstChild = function(_, name) return if name == "AsuraBossSkin" then skin else nil end }
	local body = { { Model = model, Root = root, Locked = false, Boss = true, Shape = shape } }
	local neck = root.CFrame:PointToWorldSpace(V3.new(-0.01, -1.6, -1.5) * 5.8)
	local function rise() return (C.over(body, V3.new(0, 3, -19), function(up) return neck + V3.new(0, 14 * math.sin(up), 0) end, 0, 0, DT)) end
	check("a lens in his neck rises", rise() > math.rad(10))
	for _, bone in bones do bone.TransformedWorldCFrame += V3.new(0, 60, 0) end
	rise()
	check("his neck raised high, it stays where it is", rise() == 0)
	skin = nil
	check("with no joints to read, his rest pose counts", rise() > math.rad(10))
	body[1].Shape = nil
	check("a boss of a man's size moves nothing", rise() == 0)
end
do
	local w = newWorld(NOW)
	w.Scale = 5.8
	local hero = w.rig("Hero", 1, "Player", V3.new(0, 3, 0))
	local foe = w.rig("Skarn", 2, "Enemy", V3.new(0, 17.4, -40))
	foe.Boss = true
	foe.Model:SetAttribute("AsuraEncounter", "AzureWyrm")
	local view = w.Controller.new(w.State)
	w.View, w.Fight = view, "AzureWyrm"
	w.run(w.Now + 1, function() end)
	view:SetLock(2)
	-- his lap, his storm, his hop over the player, and the far end of a lap from the court's edge
	for _, at in { V3.new(0, 50, -180), V3.new(0, 85, -180), V3.new(0, 73, -45), V3.new(0, 60, -300) } do
		w.place(foe, at)
		w.run(w.Now + 3, function() end)
		local lens = view.Camera.CFrame
		local feet, him = lens:PointToObjectSpace(hero.Root.Position - V3.new(0, 3, 0)), lens:PointToObjectSpace(foe.Root.Position)
		local below, above = math.deg(math.atan2(-feet.Y, -feet.Z)), math.deg(math.atan2(him.Y, -him.Z))
		local said = string.format("(%d up, %d off): the player's feet %.0f under the middle, Skarn %.0f over it", at.Y - 3, -at.Z, below, above)
		check("he stays locked in his own fight " .. said, view.Locked == 2)
		check("and is in the picture " .. said, him.Z < 0 and above < 35)
		check("with the ground the player stands on " .. said, if -at.Z > 100 then below < 24 and above < 22 else below < 34)
	end
	-- He crosses straight over the player on his lap: the way "forward" points must not turn over in a frame.
	for _, up in { 30, 50 } do
		local was, most = nil, 0
		w.place(foe, V3.new(0.5, up + 3, -60.2))
		w.run(w.Now + 3, function() end)
		for i = 0, 160 do
			w.place(foe, V3.new(0.5, up + 3, -60.2 + i))
			w.run(w.Now + DT, function() end)
			local look = view:Heading().LookVector
			local yaw = math.atan2(-look.X, -look.Z)
			if was then most = math.max(most, math.abs((yaw - was + math.pi) % (2 * math.pi) - math.pi)) end
			was = yaw
		end
		check(string.format("nor forward turn over as he flies over %d studs up (%.0f degrees in a frame at most)", up, math.deg(most)), most < math.rad(15))
	end
	w.place(foe, V3.new(0, 60, -300))
	w.run(w.Now + 1, function() end)
	view:SetLock(nil)
	local camera = view.Camera
	camera.ViewportSize, camera.WorldToViewportPoint = V2.new(1920, 1080), function(_, at)
		local p = camera.CFrame:PointToObjectSpace(at)
		return V3.new(960 - p.X / p.Z * 771, 540 + p.Y / p.Z * 771, -p.Z), p.Z < 0
	end
	view:ToggleLock()
	check("out there he can be locked again", view.Locked == 2)
	w.Fight = nil
	w.run(w.Now + 0.1, function() end)
	check("the fight over, the lock lets go of him", view.Locked == nil)
	w.Fight = "AzureWyrm"
	foe.Boss = false
	view:SetLock(2)
	w.run(w.Now + 0.1, function() end)
	check("and of an ordinary foe, as ever", view.Locked == nil)
end

-- A man-shaped boss in one skin (Anselm, Hester, the Twins) counts by his trunk: in the check film of version 858 Anselm
-- stood beside the player, not locked, and was a ghost because the box round his glaive crossed the view.
for _, who in { { "Anselm", 1.3, 9 }, { "Hester", 1.2, 6 }, { "Voss, the Bulwark locked", 1.2, 9 }, { "the Bulwark, Voss locked", 1.7, 6 } } do
	for _, spot in { { "beside the player, his weapon across the view", V3.new(-4.5 * who[2], 3 * who[2], 5), false }, { "between the lens and the player", V3.new(0.6, 4, 7), true } } do
		local w = newWorld(NOW)
		w.Scale = who[2]
		w.rig("Hero", 1, "Player", V3.new(0, 3, 0))
		local foe = w.rig("Foe", 2, "Enemy", spot[2])
		foe.Boss = true
		for _, name in { "UpperTorso", "Head", "LeftHand", "RightHand" } do foe.Model:FindFirstChild(name).Transparency = 1 end -- the skin is drawn instead
		local function piece(name, size, at)
			local p = w.New("Part", { Name = name, Size = size, CFrame = CF.new(at), LocalTransparencyModifier = 0 })
			p:SetAttribute("AsuraSkinned", "true")
			p.AsuraSkinned = "true"
			p.Parent = foe.Model
			return p
		end
		local robe = piece("Robe", V3.new(3, 6, 3) * who[2], spot[2])
		local weapon = piece("Weapon", V3.new(who[3], 0.5, 0.5) * who[2], spot[2] + V3.new(who[3] * who[2] / 2, 0.5, 0))
		w.View = w.Controller.new(w.State)
		if string.find(who[1], "locked") then
			w.rig("Other", 3, "Enemy", V3.new(0, 3, -10)).Boss = true
			w.View:SetLock(3)
		end
		w.run(w.Now + 2, function() end)
		local reach = weapon.CFrame.Position.X + who[3] * who[2] / 2
		check(string.format("%s, %s: see-through %s (%.2f; the weapon ends at x %.1f)", who[1], spot[1], tostring(spot[3]), robe.LocalTransparencyModifier, reach),
			robe.LocalTransparencyModifier == (if spot[3] then w.Clearance.Fade else 0) and weapon.LocalTransparencyModifier == robe.LocalTransparencyModifier)
	end
end

-- How much of the player does he really hide, from many places? Anselm's own shape as five rounded pieces (measured on his model:
-- head, trunk, hair, robe, legs); fifteen points on the player; the rule's answer beside the share he hides. No film needed for it.
do
	local FLESH = { { V3.new(-0.1, 1.9, -0.2), V3.new(-0.1, 2.3, -0.2), 0.45 }, { V3.new(-0.1, 0.2, -0.1), V3.new(-0.1, 1.2, -0.1), 0.8 }, { V3.new(-0.1, 1, 0.8), V3.new(-0.1, 1.6, 0.5), 0.6 },
		{ V3.new(0, -0.6, 0.1), V3.new(0, -2.2, 0.5), 1.1 }, { V3.new(-0.7, -2.8, 0), V3.new(0.9, -2.8, 0), 0.4 } }
	local PIECES = { Head = { V3.new(1.2, 1.2, 1.2), V3.new(-0.1, 2.15, -0.25) }, UpperTorso = { V3.new(2, 1.6, 1), V3.new(-0.1, 1.05, -0.1) }, LowerTorso = { V3.new(2, 0.4, 1), V3.new(-0.1, -0.05, -0.1) } }
	local BIG = 1.3
	local function near(p, q, a, b): number -- least distance between two straight pieces
		local u, v, r = q - p, b - a, p - a
		local uu, uv, vv, ur, vr = u:Dot(u), u:Dot(v), v:Dot(v), u:Dot(r), v:Dot(r)
		local room = uu * vv - uv * uv
		local s = if room > 1e-6 then math.clamp((uv * vr - vv * ur) / room, 0, 1) else 0
		local k = math.clamp((uv * s + vr) / vv, 0, 1)
		s = math.clamp((uv * k - ur) / uu, 0, 1)
		return ((p + u * s) - (a + v * k)).Magnitude
	end
	local w = newWorld(NOW)
	local C = w.Clearance
	local function body(named: boolean)
		local model = w.New("Model", { Name = "Anselm" })
		local root = w.New("Part", { Name = "HumanoidRootPart", Size = V3.new(2, 2, 1) * BIG, CFrame = CF.new(0, 0, 0), Transparency = 1, LocalTransparencyModifier = 0 })
		root.Parent = model
		local parts = {}
		local function add(name: string, size, at, seen: boolean)
			local p = w.New("Part", { Name = name, Size = size * BIG, CFrame = CF.new(at * BIG), Transparency = if seen then 0 else 1, LocalTransparencyModifier = 0 })
			if seen then p:SetAttribute("AsuraSkinned", "true"); p.AsuraSkinned = "true" end
			p.Parent = model
			table.insert(parts, { p, CF.new(at * BIG) })
			return p
		end
		for name, piece in PIECES do add(if named then name else name .. "Unnamed", piece[1], piece[2], false) end
		local robe = add("Robe", V3.new(3.4, 6, 3), V3.new(0, 0, 0.4), true)
		add("Weapon", V3.new(2.6, 4.2, 5.2), V3.new(0.75, -0.2, -1.15), true)
		model.Parent = w.Fighters
		return { Model = model, Root = root, Locked = false, Boss = true }, parts, robe
	end
	local mine, mineParts, mineRobe = body(true)
	local old, oldParts, oldRobe = body(false) -- without named trunk pieces the rule falls back to the box round everything, as before the mend
	local count = { Places = 0, Idle = 0, OldIdle = 0, Far = 0, OldFar = 0, Most = 0, Missed = 0 }
	for _, lean in { 0, 25 } do for _, back in { 8, 10.5, 16 } do for _, pitch in { 0, 12, 35 } do
		local view = CF.Angles(-math.rad(pitch), 0, 0)
		local player = V3.new(0, 3, 0)
		local lens = player + view:VectorToWorldSpace(V3.new(1.8, 1.4, back))
		for _, far in { 2.5, 4, 6, 9, 13 } do for bearing = 0, 345, 15 do for yaw = 0, 300, 60 do
			local at = CF.new(V3.new(math.sin(math.rad(bearing)) * far, 3.05 * BIG, math.cos(math.rad(bearing)) * far)) * CF.Angles(0, math.rad(yaw), 0) * CF.Angles(-math.rad(lean), 0, 0)
			local hidden, gap = 0, math.huge -- gap: from his body to the line to the player's shoulders, in studs
			for _, y in { -2.6, -1.4, -0.2, 1, 2 } do for _, x in { -0.9, 0, 0.9 } do
				local point = player + V3.new(x, y, 0)
				local covered = false
				for _, f in FLESH do
					local off = near(lens, point, at * (f[1] * BIG), at * (f[2] * BIG)) - f[3] * BIG
					gap = math.min(gap, off)
					if off < 0 then covered = true end
				end
				if covered then hidden += 1 end
			end end
			local share = hidden / 15
			for _, one in { { mine, mineParts }, { old, oldParts } } do
				one[1].Root.CFrame = at
				for _, p in one[2] do p[1].CFrame = at * p[2] end
			end
			C.clear()
			C.step({ mine, old }, lens, player)
			local n, o = mineRobe.LocalTransparencyModifier > 0, oldRobe.LocalTransparencyModifier > 0
			count.Places += 1
			if share >= 0.5 and (at.Position - lens).Magnitude < (player - lens).Magnitude - C.Margin then -- beside the player he stays solid, as ever
				count.Most += 1
				if not n then count.Missed += 1 end
			elseif share == 0 then
				if n then count.Idle += 1; if gap > 2 then count.Far += 1 end end
				if o then count.OldIdle += 1; if gap > 2 then count.OldFar += 1 end end
			end
		end end end
	end end end
	check(string.format("Anselm from %d places: he hides half the player or more in %d, and is solid in %d of them", count.Places, count.Most, count.Missed), count.Most > 500 and count.Missed == 0)
	check(string.format("Anselm is see-through though he hides nothing in %d places (by the box round everything %d), and in %d of them he is over 2 studs off the player's edge (%d)",
		count.Idle, count.OldIdle, count.Far, count.OldFar), count.Idle < 0.4 * count.OldIdle and count.Far == 0 and count.OldFar > 100)
end

print(string.format("camera frame: %d passed, %d failed", passed, failed))
if failed > 0 then error("camera frame regression failed") end

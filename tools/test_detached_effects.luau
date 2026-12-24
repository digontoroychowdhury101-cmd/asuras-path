--!nonstrict
-- Lune regression: effects stop at limbs and roots that stream out. Under StreamingEnabled a fighter's
-- root, head or hands can leave this client while its Model stays in Workspace, and a held reference
-- then points at a detached part. Drives the real EnemyDissolve, BlazingSunShow, SunForms, VoidStage and
-- BossCinematics (with SkillKit and PlaybackScale) on the Roblox shim at a virtual 60 Hz; the effect
-- modules they call but do not own are recording stubs. Every property write, stub call, tween, emit,
-- spike move and destroy is recorded per frame, so two sources can be compared frame by frame.
-- Studio rendering, the engine's streaming and real easing curves are not covered here.
-- Run: python3 tools/lune_compat.py tools/test_detached_effects.luau (the recorder hooks the shim's
-- Instance metatable, which Lune's own roblox library does not expose)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Settings = require("../src/shared/CombatSettings")
local BossRules = require("../src/shared/BossAnimationRules")

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end

local V3, CF, C3 = roblox.Vector3, roblox.CFrame, roblox.Color3
local DT = 1 / 60
local W = 3 -- Blazing Sun windup (s); its startup beats are fractions of it
local EYES, FISTS, FINISH = 3.55, 5.45, 8.6 -- BlazingSunShow's release timeline
local DONE = W + FINISH + 1.6 + 0.1 -- the cast's trove has been cleaned
local CORPSE = Settings.Respawn.EnemyCorpseTime
local function read(name: string): string return fs.readFile("src/client/Controllers/" .. name .. ".luau") end
local CURRENT = { EnemyDissolve = read("EnemyDissolve"), BlazingSunShow = read("BlazingSunShow"), SunForms = read("SunForms"),
	VoidStage = read("VoidStage"), BossCinematics = read("BossCinematics") }
local KIT, SCALE = read("SkillKit"), read("PlaybackScale")
local ASSETS = { Textures = setmetatable({ Ash = "" }, { __index = function(_, k) return "rbxasset://" .. k end }) }
local COMFORT = { flash = function(strength: number) return strength end }

-- Recording -----------------------------------------------------------------------------------
local ACTIVE -- the world whose frames are being recorded
local Inst = getmetatable(roblox.Instance.new("Folder"))
local shimRead, shimWrite = Inst.__index, Inst.__newindex
local shimDestroy = roblox.Instance.new("Folder").Destroy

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

Inst.__index = function(o, k)
	local props = PROPS[o]
	if props then
		local v = props[k]
		if v ~= nil then return v end
		if k == "Position" then return props.CFrame and props.CFrame.P end
		if k == "WorldPosition" or k == "WorldCFrame" then
			local own = props.CFrame or CF.identity
			local parent = rawget(o, "_parent")
			local at = parent and prop(parent, "CFrame")
			local world = if at then at * own else own
			return if k == "WorldPosition" then world.P else world
		end
	end
	return shimRead(o, k)
end

local function num(x: number): string
	local s = string.format("%.4f", x)
	return if s == "-0.0000" then "0.0000" else s
end

-- Where an instance sits: names with their index among same-named siblings, from the world root
-- ("WS" Workspace, "L" Lighting, "P" Player) or "~" for a tree outside them.
local function label(o): string
	local roots = ACTIVE and ACTIVE.Roots or {}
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
			table.insert(parts, 1, roots[node] or ("~" .. name))
		end
		node = parent
	end
	return table.concat(parts, "/")
end

local function fmt(v, depth: number?): string
	local kind = typeof(v)
	if kind == "number" then return num(v)
	elseif kind == "string" then return string.format("%q", v)
	elseif kind == "nil" or kind == "boolean" or kind == "EnumItem" then return tostring(v)
	elseif kind == "Vector3" then return "V(" .. num(v.X) .. "," .. num(v.Y) .. "," .. num(v.Z) .. ")"
	elseif kind == "Vector2" then return "V2(" .. num(v.X) .. "," .. num(v.Y) .. ")"
	elseif kind == "Color3" then return "C(" .. num(v.R) .. "," .. num(v.G) .. "," .. num(v.B) .. ")"
	elseif kind == "CFrame" then
		local out = { num(v.P.X), num(v.P.Y), num(v.P.Z) }
		for i = 1, 9 do out[i + 3] = num(v.R[i]) end
		return "CF(" .. table.concat(out, ",") .. ")"
	elseif kind == "Instance" then return label(v)
	elseif kind == "table" then
		local tag = ACTIVE and ACTIVE.Tags[v]
		if tag then return tag end
		if rawget(v, "Items") ~= nil and rawget(v, "Dead") ~= nil then return "trove" end
		depth = (depth or 0) + 1
		if depth > 3 then return "{..}" end
		local keys = {}
		for k in v do table.insert(keys, k) end
		table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
		local out = {}
		for _, k in keys do table.insert(out, tostring(k) .. "=" .. fmt(v[k], depth)) end
		return "{" .. table.concat(out, ",") .. "}"
	end
	return kind
end

-- Every write is recorded; one aimed at (or parenting under) a streamed-out part is drawing at a stale place.
Inst.__newindex = function(o, k, v)
	local w = ACTIVE
	if w and w.Quiet == 0 then
		local line = label(o) .. "." .. tostring(k) .. "=" .. fmt(v)
		w.note(line)
		w.Writes[o] = (w.Writes[o] or 0) + 1
		if k == "Name" then w.Named[v] = (w.Named[v] or 0) + 1 end
		if k == "Parent" then
			if typeof(v) == "Instance" and w.gone(v) then w.stale("parented under a streamed-out part: " .. line) end
		elseif w.gone(o) then
			w.stale("written while streamed out: " .. line)
		end
	end
	local props = PROPS[o]
	if props == nil or k == "Parent" or KEEP[k] then
		shimWrite(o, k, v)
	elseif k == "Position" and typeof(v) == "Vector3" then -- a part's or attachment's place; a GUI keeps its UDim2
		props.CFrame = CF.new(v) * (if props.CFrame then props.CFrame.Rotation else CF.identity)
	else
		props[k] = v
		local signals = rawget(o, "Signals")
		if signals and signals[k] then signals[k]:Fire(v) end
	end
end

-- Each instance is recorded once as it goes; tearing down what sits on a streamed-out part is cleanup.
roblox.implementMethod("Instance", "Destroy", function(self)
	local w = ACTIVE
	if w and not rawget(self, "Destroyed") and rawget(self, "ClassName") ~= "Tween" then w.note("destroy " .. label(self)) end
	if w then w.Quiet += 1 end
	shimDestroy(self)
	if w then w.Quiet -= 1 end
end)

roblox.implementMethod("ParticleEmitter", "Emit", function(self, count: number)
	local w = ACTIVE
	local line = "emit " .. label(self) .. " " .. tostring(count)
	w.note(line)
	table.insert(w.Emits, { Name = self.Name, At = w.Now })
	if w.gone(self) then w.stale(line) end
end)

roblox.implementMethod("Workspace", "BulkMoveTo", function(_, parts, frames)
	local w = ACTIVE
	local sum, facing = V3.zero, V3.zero
	for i, p in parts do
		PROPS[p].CFrame = frames[i]
		sum += frames[i].P
		facing += frames[i].LookVector
	end
	w.note("bulk " .. #parts .. " " .. fmt(sum) .. " " .. fmt(facing) .. " " .. label(parts[1]))
	table.insert(w.Bulk, w.Now)
end)

local function lerp(a, b, t: number)
	local kind = typeof(b)
	if (kind == "Vector3" or kind == "Color3") and typeof(a) == kind then return a:Lerp(b, t) end
	if kind == "number" and type(a) == "number" then return a + (b - a) * t end
	if kind == "table" and type(a) == "table" and type(a.X) == "table" and type(b.X) == "table" then
		return roblox.UDim2.new(a.X.Scale + (b.X.Scale - a.X.Scale) * t, a.X.Offset + (b.X.Offset - a.X.Offset) * t,
			a.Y.Scale + (b.Y.Scale - a.Y.Scale) * t, a.Y.Offset + (b.Y.Offset - a.Y.Offset) * t)
	end
	return nil
end

local ConnectionMeta = { __type = "RBXScriptConnection", __index = { Disconnect = function(self) self.Connected = false end } }
local function signal()
	local s = { Links = {} }
	function s:Connect(fn)
		local link = setmetatable({ Connected = true, Fn = fn }, ConnectionMeta)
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

-- A world: services, a virtual clock and scheduler, and fresh copies of the modules built from `sources`.
local function newWorld(sources)
	local w = { Frame = 0, Now = 0, Frames = { [0] = {} }, Quiet = 0, Gone = {}, Stale = {}, Tags = {}, Named = {}, Writes = {},
		Calls = {}, Emits = {}, Bulk = {}, Queue = {}, Seq = 0, Cancelled = {}, Tweens = {}, Entities = {}, Roots = {} }
	ACTIVE = w
	math.randomseed(7)
	function w.note(line: string) table.insert(w.Frames[w.Frame], line) end
	function w.stale(line: string) table.insert(w.Stale, string.format("%.3f %s", w.Now, line)) end
	function w.gone(o): boolean
		local node = o
		while node do
			if w.Gone[node] then return true end
			node = rawget(node, "_parent")
		end
		return false
	end
	local ON = { ParticleEmitter = true, Beam = true, Trail = true, BillboardGui = true, SurfaceGui = true, ScreenGui = true }
	function w.New(class: string, values: { [string]: any }?)
		local o = roblox.Instance.new(class)
		local props = adopt(o)
		if ON[class] then props.Enabled = true end
		if class == "Decal" then props.Transparency = 0 end
		for k, v in values or {} do props[k] = v end
		w.note("new " .. class)
		return o
	end

	local function push(co, at: number, args)
		w.Seq += 1
		table.insert(w.Queue, { Co = co, At = at, Seq = w.Seq, Args = args or { n = 0 } })
	end
	local function resume(co, ...)
		local ok, problem = coroutine.resume(co, ...)
		if not ok then error(debug.traceback(co, tostring(problem)), 0) end
	end
	local Task = {}
	function Task.delay(t, f, ...) local co = coroutine.create(f); push(co, w.Now + (t or 0), table.pack(...)); return co end
	function Task.defer(f, ...) local co = if type(f) == "thread" then f else coroutine.create(f); push(co, w.Now, table.pack(...)); return co end
	function Task.spawn(f, ...) local co = if type(f) == "thread" then f else coroutine.create(f); resume(co, ...); return co end
	function Task.wait(t) push(coroutine.running(), w.Now + (t or 0)); coroutine.yield(); return t or 0 end
	function Task.cancel(co)
		w.Cancelled[co] = true
		for i = #w.Queue, 1, -1 do if w.Queue[i].Co == co then table.remove(w.Queue, i) end end
	end
	function w.at(t: number, fn) push(coroutine.create(fn), t) end
	-- Due threads in time order; anything they schedule for now waits for the next frame.
	local function runDue()
		local cutoff = w.Seq
		while true do
			local best, index
			for i, item in w.Queue do
				if item.At <= w.Now + 1e-9 and item.Seq <= cutoff and (best == nil or item.At < best.At or (item.At == best.At and item.Seq < best.Seq)) then
					best, index = item, i
				end
			end
			if not best then return end
			table.remove(w.Queue, index)
			if not w.Cancelled[best.Co] and coroutine.status(best.Co) == "suspended" then
				resume(best.Co, table.unpack(best.Args, 1, best.Args.n))
			end
		end
	end
	local function stepTweens()
		local live = {}
		for _, s in w.Tweens do
			if not s.Done and not rawget(s.Target, "Destroyed") then
				local alpha = if s.Time <= 0 then 1 else math.min(1, (w.Now - s.Start) / s.Time)
				for _, k in s.Keys do
					local value = if alpha >= 1 then s.Goal[k] else lerp(s.From[k], s.Goal[k], alpha)
					if value ~= nil then s.Target[k] = value end
				end
				if alpha >= 1 then s.Done = true else table.insert(live, s) end
			end
		end
		w.Tweens = live
	end
	w.Heartbeat = signal()
	function w.step(untilTime: number)
		while w.Frame < math.floor(untilTime * 60 + 0.5) do
			w.Frame += 1
			w.Now = w.Frame / 60
			w.Frames[w.Frame] = {}
			runDue()
			stepTweens()
			w.Heartbeat:Fire(DT)
			if w.PerFrame then w.PerFrame(DT) end
		end
	end

	local workspace = w.New("Workspace")
	workspace.Name = "Workspace"
	w.Roots[workspace] = "WS"
	w.Workspace = workspace
	local terrain = w.New("Terrain", { Name = "Terrain", WaterTransparency = 0.3, WaterReflectance = 1, WaterWaveSize = 0.15 })
	terrain.Parent = workspace
	w.Terrain = terrain
	local camera = w.New("Camera", { Name = "Camera", CFrame = CF.lookAt(V3.new(0, 12, 40), V3.new(0, 3, 0)), FieldOfView = 70, Focus = CF.new() })
	camera.Parent = workspace
	PROPS[workspace].CurrentCamera = camera
	w.Camera = camera
	local lighting = w.New("Lighting")
	lighting.Name = "Lighting"
	w.Roots[lighting] = "L"
	w.Lighting = lighting
	w.New("Atmosphere", { Density = 0.3, Haze = 1, Glare = 0.2 }).Parent = lighting
	local player = w.New("Player")
	player.Name = "Player"
	w.Roots[player] = "P"
	local gui = w.New("PlayerGui")
	gui.Name = "PlayerGui"
	gui.Parent = player
	w.PlayerGui = gui
	for _, spec in { { "Hud", true }, { "Menu", false }, { "Minimap", true } } do
		local g = w.New("ScreenGui")
		g.Name, g.Enabled, g.Parent = spec[1], spec[2], gui
	end

	local TweenService = {}
	function TweenService.Create(_, target, info, goal)
		local tween = roblox.Instance.new("Tween")
		w.note("tween " .. label(target) .. " " .. fmt(info) .. " " .. fmt(goal))
		if w.gone(target) then w.stale("tweened while streamed out: " .. label(target)) end
		local keys = {}
		for k in goal do table.insert(keys, k) end
		table.sort(keys)
		local s = { Target = target, Goal = goal, Keys = keys, Time = info.Time, Done = false }
		rawset(tween, "Play", function()
			if s.Done or s.Start then return end
			s.Start, s.From = w.Now, {}
			for _, k in keys do s.From[k] = target[k] end
			table.insert(w.Tweens, s)
		end)
		rawset(tween, "Cancel", function() s.Done = true end)
		return tween
	end
	local Debris = {}
	function Debris.AddItem(_, item, life: number)
		w.note("debris " .. label(item) .. " " .. num(life))
		w.at(w.Now + life, function() item:Destroy() end)
	end
	w.Services = { Workspace = workspace, TweenService = TweenService, Debris = Debris, RunService = { Heartbeat = w.Heartbeat },
		Players = { LocalPlayer = player }, Lighting = lighting, ReplicatedStorage = { AsurasPath = { Shared = {
			PresentationAssets = ASSETS, BossAnimationRules = BossRules, CombatSettings = Settings, EffectsPreference = COMFORT } } } }

	local controllers = {}
	w.Env = {
		game = { GetService = function(_, name) return w.Services[name] or error("no service " .. name) end },
		workspace = workspace, script = { Parent = controllers }, require = function(m) return m end, task = Task,
		os = { clock = function() return w.Now end }, typeof = typeof,
		Instance = { new = function(class, parent) local o = w.New(class); if parent then o.Parent = parent end; return o end },
		TweenInfo = { new = function(time, style, direction) return { Time = time or 1, EasingStyle = style, EasingDirection = direction } end },
		Vector3 = V3, CFrame = CF, Color3 = C3, Vector2 = roblox.Vector2, UDim2 = roblox.UDim2, UDim = roblox.UDim, Enum = roblox.Enum,
		NumberSequence = roblox.NumberSequence, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint, NumberRange = roblox.NumberRange,
		ColorSequence = roblox.ColorSequence, ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
	}
	local function load(name: string, source: string)
		local m = luau.load(source, { debugName = name, environment = w.Env })()
		controllers[name] = m
		return m
	end
	local Kit = load("SkillKit", KIT)

	function w.call(name: string, ...)
		local args = table.pack(...)
		local out = {}
		for i = 1, args.n do
			out[i] = fmt(args[i])
			if typeof(args[i]) == "Instance" and w.gone(args[i]) then w.stale("drawn on a streamed-out part: " .. name .. " " .. out[i]) end
		end
		w.note("call " .. name .. "(" .. table.concat(out, ",") .. ")")
		w.Calls[name] = (w.Calls[name] or 0) + 1
	end
	local function stub(name: string, returns)
		return setmetatable({}, { __index = function(self, key)
			local fn = function(...)
				w.call(name .. "." .. key, ...)
				local make = returns and returns[key]
				if make then return make(...) end
				return nil
			end
			rawset(self, key, fn)
			return fn
		end })
	end
	local function board(trove, adornee)
		local g = w.New("BillboardGui")
		g.Adornee, g.Parent = adornee, adornee
		return Kit.add(trove, g)
	end
	local function frame(parent)
		local f = w.New("Frame")
		f.Parent = parent
		return f
	end
	controllers.BillboardFx = stub("BillboardFx", { board = board, sparkle = board, starburst = board, arc = board, ring = board, circle = frame, frame = frame,
		anchor = function(parent, at)
			local p = w.New("Part")
			p.Name, p.Transparency, p.Position, p.Parent = "Anchor", 1, at, parent
			return p
		end })
	controllers.ImpactFrame = stub("ImpactFrame", { grade = function(trove)
		local cc = w.New("ColorCorrectionEffect")
		cc.Parent = lighting
		return Kit.add(trove, cc)
	end })
	for _, name in { "SkillFx", "SkillCinema", "FlameForms", "MangaFx", "FireCanvas", "SunShots", "InkFrames", "FireStorm", "SkillAudio" } do
		controllers[name] = stub(name)
	end
	controllers.WorldStateController = { DeathblowLands = 0.46 }
	w.M = { Kit = Kit }
	w.M.Scale = load("PlaybackScale", SCALE)
	w.M.Stage = load("VoidStage", sources.VoidStage)
	w.M.Sun = load("SunForms", sources.SunForms)
	w.M.Show = load("BlazingSunShow", sources.BlazingSunShow)
	w.M.Dissolve = load("EnemyDissolve", sources.EnemyDissolve)
	w.M.Cinematics = load("BossCinematics", sources.BossCinematics)
	return w
end

-- Scene helpers -------------------------------------------------------------------------------
local function part(w, name: string, size, cframe, transparency: number?)
	local p = w.New("Part")
	p.Name, p.Size, p.CFrame, p.Transparency = name, size, cframe, transparency or 0
	return p
end

local function rig(w, name: string, id: number, kind: string, at)
	local model = w.New("Model")
	model.Name = name
	local face = CF.lookAt(at, at + V3.new(0, 0, -10))
	local root = part(w, "HumanoidRootPart", V3.new(2, 2, 1), face, 1)
	root.Parent = model
	local torso = part(w, "UpperTorso", V3.new(2, 1.6, 1), face, 0)
	torso.Parent = model
	local head = part(w, "Head", V3.new(1.2, 1.2, 1.2), face * CF.new(0, 1.7, 0), 0)
	head.Parent = model
	for _, side in { -1, 1 } do
		local hand = part(w, if side < 0 then "LeftHand" else "RightHand", V3.new(0.4, 0.4, 0.4), face * CF.new(side * 1.4, -0.6, 0), 0)
		hand.Parent = model
	end
	local decal = w.New("Decal")
	decal.Name, decal.Parent = "face", head
	local plate = w.New("BillboardGui")
	plate.Name, plate.Parent = "Plate", head
	local aura = w.New("ParticleEmitter")
	aura.Name, aura.Parent = "Aura", torso
	local glow = w.New("PointLight")
	glow.Parent = torso
	local humanoid = w.New("Humanoid")
	humanoid.HipHeight, humanoid.Parent = 2, model
	model.Parent = w.Workspace
	local entity = { Id = id, Kind = kind, Model = model, Root = root, Humanoid = humanoid, Snapshot = { State = "Idle" } }
	w.Entities[id] = entity
	return entity
end

-- The client loses `inst` (a part or a whole model) while everything around it stays. `cleared` drops
-- the entity's reference as WorldStateController's ChildRemoved does; without it the entity keeps
-- pointing at the detached part, as before that handler existed. Both must hold.
local function streamOut(w, entity, inst, cleared: boolean?)
	inst.Parent = nil
	w.Gone[inst] = true
	if cleared and entity then
		if entity.Root == inst then entity.Root = nil end
		if entity.Humanoid == inst then entity.Humanoid = nil end
	end
end

-- Streaming a root back in creates a new instance at the server's pose; ChildAdded rebinds the entity.
local function streamIn(w, entity, cframe)
	local root = part(w, "HumanoidRootPart", V3.new(2, 2, 1), cframe, 1)
	root.Parent = entity.Model
	entity.Root = root
	return root
end

local function kill(w, foe, authored: boolean?)
	local root = foe.Model:FindFirstChild("HumanoidRootPart")
	if root then root.Anchored = true end -- the server pins its own copy of the corpse
	if authored then foe.Model:SetAttribute("AsuraAuthoredDeath", true) end
	foe.Model:SetAttribute("AsuraDissolve", w.Now)
end

local function despawn(w, entity)
	w.Entities[entity.Id] = nil -- WorldStateController untracks a model as it leaves
	entity.Model:Destroy()
end

local function count(w, name: string): number
	local n = 0
	for _, d in w.Workspace:GetDescendants() do if d.Name == name then n += 1 end end
	return n
end
local function named(w, name: string): number return w.Named[name] or 0 end
local function calls(w, name: string): number return w.Calls[name] or 0 end
local function ashes(w): number
	local n = 0
	for _, e in w.Emits do if e.Name == "DissolveAsh" then n += 1 end end
	return n
end
local function movesFrom(w, t: number): number
	local n = 0
	for _, at in w.Bulk do if at >= t - 1e-9 then n += 1 end end
	return n
end

local function everything(w)
	local set = {}
	for _, d in w.Workspace:GetDescendants() do set[d] = true end
	for _, d in w.Lighting:GetDescendants() do set[d] = true end
	return set
end
local function leftovers(w, before): number
	local n = 0
	for d in everything(w) do if not before[d] then n += 1 end end
	return n
end

-- What the void touches: transparency and enabled flags, HUD screens, haze and water.
local function look(w)
	local out = {}
	local function add(inst)
		local t, e = prop(inst, "Transparency"), prop(inst, "Enabled")
		if t ~= nil or e ~= nil then out[inst] = tostring(t) .. "/" .. tostring(e) end
	end
	for _, d in w.Workspace:GetDescendants() do add(d) end
	for _, g in w.PlayerGui:GetChildren() do add(g) end
	for _, a in w.Lighting:GetChildren() do
		if prop(a, "Density") then out[a] = num(a.Density) .. "/" .. num(a.Haze) .. "/" .. num(a.Glare) end
	end
	out[w.Terrain] = num(w.Terrain.WaterTransparency) .. "/" .. num(w.Terrain.WaterReflectance) .. "/" .. num(w.Terrain.WaterWaveSize)
	return out
end
local function restored(before, after, skip): (boolean, string?)
	for inst, value in before do
		if not (skip and skip(inst)) and after[inst] ~= value then
			return false, label(inst) .. " " .. value .. " -> " .. tostring(after[inst])
		end
	end
	return true, nil
end

local function dress(w)
	local shrine = w.New("Model")
	shrine.Name = "Shrine"
	local pillar = part(w, "Pillar", V3.new(2, 8, 2), CF.new(12, 4, 0), 0)
	pillar.Parent = shrine
	part(w, "Glass", V3.new(4, 4, 0.2), CF.new(12, 4, 4), 0.5).Parent = shrine
	part(w, "Ghost", V3.new(1, 1, 1), CF.new(12, 9, 0), 1).Parent = shrine
	for _, spec in { { "Decal", "Mural" }, { "PointLight", "Lamp" }, { "ParticleEmitter", "Smoke" }, { "ParticleEmitter", "Idle" },
		{ "BillboardGui", "Sign" }, { "SurfaceGui", "Plaque" } } do
		local d = w.New(spec[1])
		d.Name = spec[2]
		if spec[2] == "Idle" then d.Enabled = false end
		d.Parent = pillar
	end
	shrine.Parent = w.Workspace
	return shrine
end

-- A Blazing Sun cast as SkillShowcase builds it: startup now, release after the windup, four pulses.
local function blazingSun(w, own: boolean)
	local hero = rig(w, "Caster", 7, "Player", V3.new(0, 3, -20))
	local director = {}
	w.Tags[director] = "cinema"
	local cast = { Trove = w.M.Kit.trove(), Entity = hero, Own = own, Cinema = director, Windup = W, Pulses = 0, Bag = {} }
	w.Tags[cast] = "cast"
	local point = hero.Root.Position
	local before = everything(w)
	w.M.Show.startup(cast)
	w.at(W, function() w.M.Show.release(cast, point) end)
	for n = 0, 3 do
		w.at(W + n, function()
			cast.Pulses += 1
			w.M.Show.pulse(cast, point)
		end)
	end
	return hero, cast, before
end

local function cleanAfter(w, expect, before)
	expect("everything leaves with the cast", leftovers(w, before) == 0 and w.Heartbeat:Live() == 0 and #w.Queue == 0,
		string.format("%d left, %d links, %d threads", leftovers(w, before), w.Heartbeat:Live(), #w.Queue))
	expect("nothing is drawn on a streamed-out part", #w.Stale == 0, w.Stale[1])
end

local function arena(w)
	local hero = rig(w, "Hero", 1, "Player", V3.new(0, 3, 30))
	local boss = rig(w, "Warden", -9, "Enemy", V3.new(0, 3, 0))
	local state = {}
	function state.Get(_, id: number)
		local e = w.Entities[id]
		return if e and e.Model.Parent then e else nil
	end
	function state.Own(self) return self:Get(1) end
	local view = { Slow = {}, HeroSlow = {} }
	w.PerFrame = function()
		if view.Shot and not w.M.Cinematics.step(view.Shot, state, w.Camera) then view.Shot, view.Ended = nil, w.Now end
		local a, b = w.M.Scale.of(boss.Model, w.Now)
		local c, d = w.M.Scale.of(hero.Model, w.Now)
		w.note("scale " .. num(a) .. " " .. num(b) .. " " .. num(c) .. " " .. num(d))
		view.Slow[w.Frame], view.HeroSlow[w.Frame] = a, c
	end
	w.at(0.2, function() view.Shot = w.M.Cinematics.begin(w.Camera, state, -9, 1.3, true) end)
	return hero, boss, view
end

local function voidWorld(w)
	local shrine = dress(w)
	local hero = rig(w, "Caster", 7, "Player", V3.new(0, 3, -20))
	local sentry = rig(w, "Sentry", -2, "Enemy", V3.new(15, 3, -10))
	local dissolve = w.M.Dissolve.new({ Entities = w.Entities })
	w.PerFrame = function(dt) dissolve:Update(dt) end
	return shrine, hero, sentry, w.M.Kit.trove()
end

local function openVoid(w, trove, hero)
	return w.M.Stage.void(trove, hero.Root.Position, 40, 2.8, 60, C3.fromRGB(4, 2, 2), { hero.Model })
end

-- Scenarios -----------------------------------------------------------------------------------
-- Normal ones (nothing streams out) are the ones whose frames must match the pre-change source.
local SCENARIOS = {}
local function scenario(name: string, normal: boolean, body)
	table.insert(SCENARIOS, { Name = name, Normal = normal, Run = body })
end

local function dissolving(w)
	local foe = rig(w, "Brigand", -5, "Enemy", V3.new(0, 3, 0))
	local dissolve = w.M.Dissolve.new({ Entities = w.Entities })
	w.PerFrame = function(dt) dissolve:Update(dt) end
	return foe, dissolve
end

scenario("dissolve: a foe falls, burns away and leaves", true, function(w, expect)
	local foe, dissolve = dissolving(w)
	local root, base, head = foe.Root, foe.Root.CFrame, foe.Model.Head
	w.at(0.25, function() kill(w, foe) end)
	w.at(0.25 + CORPSE, function() despawn(w, foe) end)
	w.step(0.25 + w.M.Dissolve.Collapse + 0.05)
	expect("ash bursts as it falls and as it burns away", ashes(w) == 2)
	expect("the body folds forward over its feet", root.CFrame:FuzzyEq(w.M.Dissolve.pose(base, 1, 2 + root.Size.Y * 0.5), 1e-4))
	expect("one Essence wisp rises", count(w, "EssenceWisp") == 1)
	w.step(0.25 + w.M.Dissolve.Collapse + w.M.Dissolve.Fade + 0.05)
	expect("the body burns away", foe.Model.UpperTorso.Transparency == 1 and head.Transparency == 1 and head.face.Transparency == 1 and head.Plate.Enabled == false)
	expect("the wisp is gone", count(w, "EssenceWisp") == 0)
	w.step(0.25 + CORPSE + 2.5)
	expect("nothing plays once the server removes the body", next(dissolve.Playing) == nil)
	expect("a fallen foe's record goes after the corpse window", dissolve.Seen == nil or next(dissolve.Seen) == nil)
	expect("nothing is drawn on a streamed-out part", #w.Stale == 0, w.Stale[1])
end)

scenario("dissolve: an authored death keeps its clip and only burns away", true, function(w, expect)
	local foe = dissolving(w)
	local root, base = foe.Root, foe.Root.CFrame
	w.at(0.25, function() kill(w, foe, true) end)
	w.at(0.25 + CORPSE, function() despawn(w, foe) end)
	w.step(0.25 + BossRules.DeathFadeAt - 0.05)
	expect("no ash before the clip's fade point", ashes(w) == 0)
	expect("the clip owns the body", root.CFrame == base)
	w.step(0.25 + BossRules.DeathFadeAt + 0.05)
	expect("ash and Essence at the fade point", ashes(w) == 1 and count(w, "EssenceWisp") == 1)
	w.step(0.25 + CORPSE + 2.5)
	expect("nothing is drawn on a streamed-out part", #w.Stale == 0, w.Stale[1])
end)

scenario("dissolve: a Twin lies until his brother falls", false, function(w, expect)
	local foe = dissolving(w)
	w.at(0.25, function() kill(w, foe, true); foe.Model:SetAttribute("AsuraLies", true) end)
	foe.Model:SetAttribute("AsuraEncounter", "TwinSentinels"); w.Services.Players.LocalPlayer:SetAttribute("AsuraEncounter", "TwinSentinels")
	w.step(30)
	expect("no ash and no Essence while he lies", ashes(w) == 0 and count(w, "EssenceWisp") == 0)
	expect("his body is whole", foe.Model.UpperTorso.Transparency ~= 1)
	w.at(30.1, function() foe.Model:SetAttribute("AsuraLies", nil) end)
	w.at(30.1 + CORPSE, function() despawn(w, foe) end)
	w.step(30.1 + w.M.Dissolve.Fade + 0.1)
	expect("then he burns away once", ashes(w) == 1 and foe.Model.UpperTorso.Transparency == 1)
	w.step(30.1 + CORPSE + 0.5)
	expect("nothing is drawn on a streamed-out part", #w.Stale == 0, w.Stale[1])
end)

for _, cleared in { false, true } do
	local how = if cleared then " (reference cleared)" else " (reference held)"
	scenario("dissolve: the root streams out mid-fall and back in" .. how, false, function(w, expect)
		local foe, dissolve = dissolving(w)
		local old, server = foe.Root, foe.Root.CFrame
		local back, writes
		w.at(0.25, function() kill(w, foe) end)
		w.at(0.6, function() streamOut(w, foe, old, cleared) end)
		w.at(1.5, function()
			back = streamIn(w, foe, server)
			writes = w.Writes[back]
		end)
		w.at(0.25 + CORPSE, function() despawn(w, foe) end)
		w.step(1.45)
		expect("no ash is added on the streamed-out root", ashes(w) == 1, ashes(w))
		w.step(0.25 + CORPSE - 0.05)
		expect("the root that streams back in is not felled again", w.Writes[back] == writes)
		expect("the fall never replays", ashes(w) == 1 and named(w, "EssenceWisp") == 0, ashes(w))
		w.step(0.25 + CORPSE + 2.5)
		expect("a fallen foe's record goes after the corpse window", dissolve.Seen == nil or next(dissolve.Seen) == nil)
		expect("nothing is drawn on a streamed-out part", #w.Stale == 0, w.Stale[1])
	end)
	scenario("dissolve: a foe dies while its root is streamed out" .. how, false, function(w, expect)
		local foe = dissolving(w)
		local old, server = foe.Root, foe.Root.CFrame
		local back
		w.at(0.25, function() streamOut(w, foe, old, cleared) end)
		w.at(0.5, function() kill(w, foe) end)
		w.at(1.2, function() back = streamIn(w, foe, server) end)
		w.at(0.5 + CORPSE, function() despawn(w, foe) end)
		w.step(1.15)
		expect("nothing starts from a root outside its model", ashes(w) == 0, ashes(w))
		w.step(1.2 + w.M.Dissolve.Collapse + 0.05)
		expect("it falls once its root is back", ashes(w) == 2 and named(w, "EssenceWisp") == 1 and not back.CFrame:FuzzyEq(server, 1e-3), ashes(w))
		w.step(0.5 + CORPSE + 2.5)
		expect("exactly one fall", ashes(w) == 2 and named(w, "EssenceWisp") == 1, ashes(w))
		expect("nothing is drawn on a streamed-out part", #w.Stale == 0, w.Stale[1])
	end)
end

scenario("blazing sun: a remote caster's full timeline", true, function(w, expect)
	local _, _, before = blazingSun(w, false)
	w.step(W - 0.05)
	expect("startup sparkles, then ember, thorn seal and burst on the chest",
		named(w, "Twinkle") == 6 and named(w, "SunChest") == 1 and calls(w, "BillboardFx.board") == 1 and calls(w, "BillboardFx.starburst") == 2)
	w.step(W + EYES + 0.5)
	expect("two blazing eyes turn to the camera every frame", count(w, "BlazingEyeFlare") == 2 and movesFrom(w, W + EYES) >= 58)
	w.step(W + FISTS + 2)
	expect("both fists burn and keep sparkling", named(w, "SunFist") == 2 and calls(w, "FlameForms.gauntlet") == 2 and named(w, "FistSparkle") >= 8)
	w.step(DONE)
	cleanAfter(w, expect, before)
end)

scenario("blazing sun: the caster's own timeline inside the void", true, function(w, expect)
	local shrine = dress(w)
	rig(w, "Sentry", -2, "Enemy", V3.new(15, 3, -10))
	local open = look(w)
	local hero, _, before = blazingSun(w, true)
	w.step(W * 0.39 + 0.45) -- after MoodMinRamp (0.40 s) void wall fade-in hides the world behind them
	expect("the void hides the world and the HUD", shrine.Pillar.Transparency == 1 and w.PlayerGui.Hud.Enabled == false and count(w, "VoidWall") == 6)
	expect("the caster stays drawn", hero.Model.UpperTorso.Transparency == 0 and named(w, "SkillKeyLight") == 1)
	w.step(W + FINISH + 0.05)
	expect("the world and HUD come back as they were", restored(open, look(w)))
	w.step(DONE)
	cleanAfter(w, expect, before)
end)

for _, cleared in { false, true } do
	scenario("blazing sun: the caster's root streams out during startup" .. (if cleared then " (reference cleared)" else " (reference held)"), false, function(w, expect)
		local hero, _, before = blazingSun(w, false)
		w.at(0.3, function() streamOut(w, hero, hero.Root, cleared) end)
		w.step(W + EYES + 0.2)
		expect("no sparkle, ember, seal or burst on the streamed-out root",
			named(w, "Twinkle") < 6 and calls(w, "BillboardFx.board") == 0 and calls(w, "BillboardFx.starburst") == 0)
		expect("limbs still in the world keep their beats", count(w, "BlazingEyeFlare") == 2)
		w.step(DONE)
		cleanAfter(w, expect, before)
	end)
end

scenario("blazing sun: the head streams out before the eyes", false, function(w, expect)
	local hero, _, before = blazingSun(w, false)
	w.at(W + 2, function() streamOut(w, hero, hero.Model.Head) end)
	w.step(W + EYES + 0.5)
	expect("no blazing eyes on a streamed-out head", named(w, "BlazingEye") == 0 and named(w, "BlazingEyeFlare") == 0 and #w.Bulk == 0)
	w.step(W + FISTS + 0.5)
	expect("the fists still burn", named(w, "SunFist") == 2)
	w.step(DONE)
	cleanAfter(w, expect, before)
end)

scenario("blazing sun: the head streams out while the eyes blaze", false, function(w, expect)
	local hero, _, before = blazingSun(w, false)
	local out = W + EYES + 0.5
	w.at(out, function() streamOut(w, hero, hero.Model.Head) end)
	w.step(out)
	expect("the starbursts come down with the head", count(w, "BlazingEyeFlare") == 0)
	w.step(DONE)
	expect("no spike moves after the head left", movesFrom(w, out) == 0, movesFrom(w, out))
	cleanAfter(w, expect, before)
end)

scenario("blazing sun: a hand streams out while the fists burn", false, function(w, expect)
	local hero, _, before = blazingSun(w, false)
	local out = W + FISTS + 1
	w.at(out, function() streamOut(w, hero, hero.Model.LeftHand) end)
	w.step(out)
	local sparkles = named(w, "FistSparkle")
	w.step(W + FINISH)
	expect("the other fist keeps sparkling", named(w, "FistSparkle") > sparkles)
	w.step(DONE)
	cleanAfter(w, expect, before)
end)

scenario("blazing sun: the caster's model leaves the world mid-cast", false, function(w, expect)
	local hero, _, before = blazingSun(w, false)
	local out = W + FISTS - 0.5
	w.at(out, function() streamOut(w, hero, hero.Model) end)
	w.step(DONE)
	expect("no gauntlet on hands outside the world", named(w, "SunFist") == 0 and calls(w, "FlameForms.gauntlet") == 0)
	expect("the starbursts stop with it", movesFrom(w, out) == 0, movesFrom(w, out))
	cleanAfter(w, expect, before)
end)

scenario("blazing sun: the caster's own root is out when the void would open", false, function(w, expect)
	dress(w)
	local hero, _, before = blazingSun(w, true)
	w.at(0.3, function() streamOut(w, hero, hero.Root) end)
	w.step(DONE)
	expect("no void or key light around a root outside the world", named(w, "SkillVoid") == 0 and named(w, "SkillKeyLight") == 0)
	expect("the HUD still comes back", w.PlayerGui.Hud.Enabled == true and w.PlayerGui.Minimap.Enabled == true)
	cleanAfter(w, expect, before)
end)

scenario("void: the world is hidden and given back", true, function(w, expect)
	local shrine, hero, sentry, trove = voidWorld(w)
	local open = look(w)
	local void
	w.at(0.1, function() void = openVoid(w, trove, hero) end)
	w.at(3, function() w.M.Stage.remove(void) end)
	w.at(3.5, function() w.M.Kit.clean(trove) end)
	w.step(1)
	local pillar = shrine.Pillar
	expect("everything but the caster is hidden", pillar.Transparency == 1 and shrine.Glass.Transparency == 1 and pillar.Mural.Transparency == 1
		and pillar.Lamp.Enabled == false and pillar.Smoke.Enabled == false and pillar.Sign.Enabled == false and pillar.Plaque.Enabled == false
		and sentry.Model.Head.Plate.Enabled == false and w.PlayerGui.Hud.Enabled == false and hero.Model.UpperTorso.Transparency == 0)
	w.step(4)
	expect("the world and HUD come back as they were", restored(open, look(w)))
	expect("the walls leave with the void", count(w, "VoidWall") == 0)
	expect("nothing is drawn on a streamed-out part", #w.Stale == 0, w.Stale[1])
end)

scenario("void: parts stream out and foes fall while it is up", false, function(w, expect)
	local _, hero, sentry, trove = voidWorld(w)
	local banner = part(w, "Banner", V3.new(3, 5, 0.2), CF.new(-12, 4, 0), 0)
	for _, class in { "Decal", "PointLight" } do w.New(class).Parent = banner end
	banner.Parent = w.Workspace
	local cart = w.New("Model")
	cart.Name = "Cart"
	part(w, "Wheel", V3.new(1, 2, 2), CF.new(-8, 1, 6), 0).Parent = cart
	part(w, "Bed", V3.new(4, 1, 3), CF.new(-8, 2, 6), 0).Parent = cart
	cart.Parent = w.Workspace
	local brigand = rig(w, "Brigand", -5, "Enemy", V3.new(6, 3, -14))
	local armor = w.New("Model")
	armor.Name = "Armor"
	part(w, "Pauldron", V3.new(1, 0.5, 1), CF.new(6, 4.5, -14), 0).Parent = armor
	armor.Parent = brigand.Model
	local archer = rig(w, "Archer", -6, "Enemy", V3.new(-6, 3, -14))
	local open = look(w)
	local void
	w.at(0.1, function() void = openVoid(w, trove, hero) end)
	w.at(0.3, function() kill(w, brigand) end) -- fully burned away before the void lifts
	w.at(0.5, function() streamOut(w, nil, banner) end)
	w.at(0.6, function() streamOut(w, nil, cart) end)
	w.at(2.5, function() kill(w, archer) end) -- still falling when the void lifts
	w.at(3, function() w.M.Stage.remove(void) end)
	w.at(3.5, function() w.M.Kit.clean(trove) end)
	local function hidden(model): boolean
		for _, d in model:GetDescendants() do
			if (d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" or d:IsA("Decal")) and d.Transparency ~= 1 then return false end
			if d:IsA("BillboardGui") and d.Enabled then return false end
		end
		return true
	end
	w.step(3 + DT)
	expect("nothing is written to parts that streamed out", #w.Stale == 0, w.Stale[1])
	expect("a foe that burned away stays burned away", hidden(brigand.Model))
	expect("a foe still falling stays hidden until it burns away", hidden(archer.Model))
	expect("a living foe is drawn again", sentry.Model.UpperTorso.Transparency == 0 and sentry.Model.Head.Plate.Enabled == true)
	expect("the rest of the world comes back as it was", restored(open, look(w), function(inst)
		return w.gone(inst) or inst:IsDescendantOf(brigand.Model) or inst:IsDescendantOf(archer.Model)
	end))
	w.step(5)
	expect("the falling foe then burns away as usual", hidden(archer.Model) and named(w, "EssenceWisp") == 2)
end)

scenario("boss shot: a finishing shot frames the boss and slows both bodies", true, function(w, expect)
	local _, _, view = arena(w)
	w.step(1)
	expect("the camera holds the boss at the finishing field of view", w.Camera.FieldOfView == 46 and view.Slow[w.Frame] == 0.25 and view.HeroSlow[w.Frame] == 0.25)
	w.step(2)
	expect("the shot and its slow motion end on time", view.Ended ~= nil and math.abs(view.Ended - 1.5) <= 2 * DT and view.Slow[w.Frame] == 1 and view.HeroSlow[w.Frame] == 1)
	expect("nothing is drawn on a streamed-out part", #w.Stale == 0, w.Stale[1])
end)

for _, case in {
	{ "the boss root streams out (reference held)", function(w, boss) streamOut(w, boss, boss.Root) end },
	{ "the boss root streams out (reference cleared)", function(w, boss) streamOut(w, boss, boss.Root, true) end },
	{ "the boss root leaves its model", function(w, boss) boss.Root.Parent = w.Workspace end },
	{ "the boss model leaves the world", function(w, boss) streamOut(w, boss, boss.Model) end },
} do
	scenario("boss shot: " .. case[1] .. " mid-shot", false, function(w, expect)
		local _, boss, view = arena(w)
		local framed
		w.at(0.6, function()
			case[2](w, boss)
			framed = w.Writes[w.Camera]
		end)
		w.step(0.6)
		expect("the shot ends the frame its target leaves", view.Ended ~= nil and math.abs(view.Ended - 0.6) < 1e-6, view.Ended)
		expect("the finishing slow motion ends with it", view.Slow[w.Frame] == 1 and view.HeroSlow[w.Frame] == 1)
		w.step(2)
		expect("the camera stops framing where the target was", w.Writes[w.Camera] == framed)
		expect("nothing is drawn on a streamed-out part", #w.Stale == 0, w.Stale[1])
	end)
end

-- Running and comparing -------------------------------------------------------------------------
local function play(sources, sc, expect)
	local w = newWorld(sources)
	sc.Run(w, expect)
	ACTIVE = nil
	return w
end

-- Frames match when each frame holds the same records; order within a frame is free (a frame is drawn whole).
local function compare(a, b): (boolean, string)
	local records = 0
	for i = 0, math.max(a.Frame, b.Frame) do
		local x, y = table.clone(a.Frames[i] or {}), table.clone(b.Frames[i] or {})
		table.sort(x)
		table.sort(y)
		for j = 1, math.max(#x, #y) do
			if x[j] ~= y[j] then return false, string.format("frame %d: %s | %s", i, tostring(x[j]), tostring(y[j])) end
		end
		records += #x
	end
	return true, string.format("%d frames, %d records", a.Frame + 1, records)
end

for _, sc in SCENARIOS do
	local w = play(CURRENT, sc, function(name: string, ok: any, detail: any)
		check(sc.Name .. ": " .. name .. (if ok or detail == nil then "" else " (" .. tostring(detail) .. ")"), ok)
	end)
	if sc.Normal then
		local same, info = compare(w, play(CURRENT, sc, function() end))
		check(sc.Name .. ": a second run records the same frames (" .. info .. ")", same)
	end
end

print(string.format("detached effects: %d passed, %d failed", passed, failed))
if failed > 0 then error("detached effects regression failed") end

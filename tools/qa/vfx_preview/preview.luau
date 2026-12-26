--!nonstrict
-- Offline effect preview, part 1 of 3 (preview.py runs it; preview.html draws it). Runs the real client effect modules on
-- the Roblox shim at a virtual 60 Hz and prints what is on screen at each drawn frame. It is a sketch, not Studio: no
-- terrain, no engine lighting, approximate particles and bloom. Use it to judge shape, timing, layering and flash.
-- __SOURCES (controller and shared sources) and __JOB (a function: world -> run) are written in by preview.py.
local S = require("./roblox_shim")
local V3, CF, C3 = S.Vector3, S.CFrame, S.Color3
local DT = 1 / 60
local rawtype = typeof
local function typeofShim(v)
	if type(v) == "table" then
		local mt = getmetatable(v)
		if type(mt) == "table" and rawget(mt, "__type") then return mt.__type end
	end
	return rawtype(v)
end
typeof = typeofShim
local now = 0
math.randomseed(11)

-- signals, scheduler, tweens
local function signal()
	local s = { Links = {} }
	function s:Connect(fn)
		local link = setmetatable({ Connected = true, Fn = fn }, { __type = "RBXScriptConnection" }) -- by this name SkillKit.dispose knows what to disconnect
		function link.Disconnect() link.Connected = false end
		table.insert(s.Links, link)
		return link
	end
	function s:Once(fn) local l; l = s:Connect(function(...) l.Disconnect(); fn(...) end); return l end
	function s:Fire(...)
		local live = {}
		for _, l in s.Links do if l.Connected then table.insert(live, l) end end
		s.Links = live
		for _, l in table.clone(live) do if l.Connected then l.Fn(...) end end
	end
	return s
end
local queue, seqN = {}, 0
local function push(co, at, ...) seqN += 1; table.insert(queue, { Co = co, At = at, Seq = seqN, Args = table.pack(...) }) end
local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then error(debug.traceback(co, tostring(err)), 0) end
end
local Task = {}
function Task.delay(t, f, ...) local co = coroutine.create(f); push(co, now + (t or 0), ...); return co end
function Task.defer(f, ...) return Task.delay(0, f, ...) end
function Task.spawn(f, ...) local co = if type(f) == "thread" then f else coroutine.create(f); resume(co, ...); return co end
function Task.wait(t) push(coroutine.running(), now + (t or 0)); coroutine.yield(); return t or 0 end
function Task.cancel(co) for i = #queue, 1, -1 do if queue[i].Co == co then table.remove(queue, i) end end end
local function runDue()
	table.sort(queue, function(a, b) return if a.At == b.At then a.Seq < b.Seq else a.At < b.At end)
	local cut = seqN
	local i = 1
	while i <= #queue do
		local item = queue[i]
		if item.At <= now + 1e-9 and item.Seq <= cut then
			table.remove(queue, i)
			if coroutine.status(item.Co) == "suspended" then resume(item.Co, table.unpack(item.Args, 1, item.Args.n)) end
			i = 1
		else i += 1 end
	end
end
local POW = { Quad = 2, Cubic = 3, Quart = 4, Quint = 5 }
local function ease(style, direction, t)
	local function f(x)
		if style == "Linear" then return x end
		if style == "Sine" then return 1 - math.cos(x * math.pi / 2) end
		if style == "Exponential" then return if x <= 0 then 0 else 2 ^ (10 * (x - 1)) end
		if style == "Circular" then return 1 - math.sqrt(math.max(0, 1 - x * x)) end
		if style == "Back" then return x * x * (2.70158 * x - 1.70158) end
		return x ^ (POW[style] or 2)
	end
	if direction == "In" then return f(t) end
	if direction == "InOut" then return if t < 0.5 then f(t * 2) / 2 else 1 - f((1 - t) * 2) / 2 end
	return 1 - f(1 - t)
end
local function mix(a, b, t)
	if type(b) == "number" then return a + (b - a) * t end
	if type(b) == "table" and b.X and type(b.X) == "table" then
		return S.UDim2.new(a.X.Scale + (b.X.Scale - a.X.Scale) * t, 0, a.Y.Scale + (b.Y.Scale - a.Y.Scale) * t, 0)
	end
	return a:Lerp(b, t)
end
local tweens = {}
local TweenService = {}
function TweenService.Create(_, target, info, goal)
	local tw = { Completed = signal() }
	function tw.Play()
		local from = {}
		for k in goal do
			from[k] = target[k]
			if from[k] == nil then from[k] = if k == "LocalTransparencyModifier" then 0 else goal[k] end
		end
		table.insert(tweens, { T = tw, Target = target, From = from, Goal = goal, Start = now + (info.Delay or 0), Info = info })
	end
	function tw.Cancel() tw.Dead = true end
	tw.IsA = function(_, c) return c == "Tween" end
	tw.Destroy = tw.Cancel
	return tw
end
local function stepTweens()
	local live = {}
	for _, s in tweens do
		if s.T.Dead or rawget(s.Target, "Destroyed") then continue end
		if now < s.Start then table.insert(live, s); continue end
		local a = if s.Info.Time <= 0 then 1 else math.min(1, (now - s.Start) / s.Info.Time)
		local k = ease(s.Info.Style, s.Info.Direction, a)
		for p, goal in s.Goal do s.Target[p] = mix(s.From[p], goal, k) end
		if a < 1 then table.insert(live, s) else s.T.Completed:Fire() end
	end
	tweens = live
end

-- instances
local ids, nextId = setmetatable({}, { __mode = "k" }), 0
local function idOf(o) if not ids[o] then nextId += 1; ids[o] = nextId end; return ids[o] end
local emits = {}
S.implementMethod("ParticleEmitter", "Emit", function(self, n) table.insert(emits, { self, n or 16 }) end)
S.implementMethod("ParticleEmitter", "Clear", function() end)
S.implementMethod("Trail", "Clear", function() end)
S.implementMethod("Sound", "Play", function() end)
S.implementMethod("Sound", "Stop", function() end)
S.implementProperty("Attachment", "WorldCFrame", function(o)
	local p, c = o.Parent, rawget(o, "CFrame") or CF.identity
	return if p and rawget(p, "CFrame") then p.CFrame * c else c
end, function(o, v)
	local p = o.Parent
	rawset(o, "CFrame", if p and rawget(p, "CFrame") then p.CFrame:Inverse() * v else v)
end)
local workspace = S.new("Workspace"); workspace.Name = "Workspace"
workspace:SetAttribute("AsuraDrawnPictures", true) -- pictures not uploaded yet are drawn here from their files (SpellFx.arrived)
local terrain = S.new("Terrain"); terrain.Name = "Terrain"; terrain.Parent = workspace
local camera = S.new("Camera"); camera.Name = "Camera"; camera.CFrame = CF.lookAt(V3.new(__CAM[1], __CAM[2], __CAM[3]), V3.new(__CAM[4], __CAM[5], __CAM[6])); camera.Parent = workspace
camera.FieldOfView, camera.ViewportSize = 70, S.Vector2.new(1280, 720)
workspace.CurrentCamera = camera
S.implementMethod("Workspace", "GetServerTimeNow", function() return now end)
S.implementMethod("Workspace", "BulkMoveTo", function(_, parts, frames) for i, p in parts do p.CFrame = frames[i] end end)
local ground = { Material = "Slate" } -- a job may stand on something else: w.Ground.Material = "Grass"
S.implementMethod("Terrain", "GetMaterialColor", function(_, m) return if m.Name == "Grass" then C3.fromRGB(106, 127, 63) else C3.fromRGB(108, 104, 98) end)
S.implementMethod("Workspace", "Raycast", function(_, from, dir)
	if dir.Y >= 0 or from.Y < 0 or from.Y + dir.Y > 0 then return nil end
	local t = -from.Y / dir.Y
	return { Position = from + dir * t, Normal = V3.yAxis, Material = S.Enum.Material[ground.Material], Distance = dir.Magnitude * t, Instance = terrain }
end)
local Debris = {}
function Debris.AddItem(_, item, life) Task.delay(life, function() if not rawget(item, "Destroyed") then item:Destroy() end end) end
local Run = { Heartbeat = signal(), RenderStepped = signal(), PreRender = signal(), PreSimulation = signal() }
Run.PreRender = Run.RenderStepped
function Run.BindToRenderStep() end -- the preview's camera stays put
function Run.UnbindFromRenderStep() end
function Run.IsStudio() return false end
local me = S.new("Player") -- no body: what a controller keeps on the real player is not drawn here
rawset(me, "CharacterAdded", signal())
local SoundLog = {}
local Services = { Workspace = workspace, TweenService = TweenService, Debris = Debris, RunService = Run,
	Lighting = S.new("Lighting"), SoundService = S.new("SoundService"), CollectionService = { GetTagged = function(_, tag) local out = {}; for _, d in workspace:GetDescendants() do if d.Tags and d.Tags[tag] then table.insert(out, d) end end; return out end }, UserInputService = {},
	Players = { LocalPlayer = me }, ContentProvider = { PreloadAsync = function() end } }
local env = { workspace = workspace, task = Task, typeof = typeofShim, Instance = S.Instance, Vector3 = V3, CFrame = CF, Color3 = C3,
	Vector2 = S.Vector2, UDim2 = S.UDim2, UDim = S.UDim, Enum = S.Enum, NumberSequenceKeypoint = S.NumberSequenceKeypoint, NumberRange = S.NumberRange,
	ColorSequenceKeypoint = S.ColorSequenceKeypoint, RaycastParams = S.RaycastParams, Random = S.Random, os = { clock = function() return now end },
	Region3 = S.Region3, table = setmetatable({ freeze = function(t) return t end }, { __index = table }),
	TweenInfo = { new = function(t, st, d, _r, _rev, delay) return { Time = t or 1, Style = st and st.Name or "Quad", Direction = d and d.Name or "Out", Delay = delay } end } }
local function sequence(...)
	local a = { ... }
	if #a == 1 and type(a[1]) == "table" and a[1][1] then return { Keypoints = a[1] } end
	if #a == 1 then a[2] = a[1] end
	return { Keypoints = { { Time = 0, Value = a[1] }, { Time = 1, Value = a[2] } } }
end
env.NumberSequence, env.ColorSequence = { new = sequence }, { new = sequence }
local root = {}
function root.WaitForChild(self, k) return self[k] end
function root.FindFirstChild(self, k) return rawget(self, k) end
local function lazy(sources, fixed)
	local loaded, node = {}, nil
	node = setmetatable({}, { __index = function(_, k)
		if k == "WaitForChild" then return function(_, name) return node[name] end end
		if k == "FindFirstChild" then return function(_, name) -- some scripts ask what they found: IsA("ModuleScript")
			local m = node[name]
			return m and setmetatable({ Module = m, IsA = function(_, c) return c == "ModuleScript" end }, { __index = m })
		end end
		if k == "Parent" then return root end
		if fixed and fixed[k] ~= nil then return fixed[k] end
		if loaded[k] ~= nil then return loaded[k] end
		local text = sources[k]
		if not text then return nil end
		local fn, err = loadstring(text, "=" .. k)
		if not fn then error(err, 0) end
		local own = setmetatable({ script = { Parent = node, Name = k } }, { __index = env })
		setfenv(fn, own)
		loaded[k] = fn()
		if type(loaded[k]) == "table" and not getmetatable(loaded[k]) then loaded[k].IsA = function(_, class) return class == "ModuleScript" end end -- stands for its own ModuleScript
		return loaded[k]
	end })
	return node
end
setmetatable(env, { __index = getfenv(1) })
env.require = function(m) return type(m) == "table" and rawget(m, "Module") or m end
env.game = { GetService = function(_, n) return Services[n] or error("no service " .. n) end }
local shared = lazy(__SOURCES.Shared)
local sim = lazy(__SOURCES.Simulation)
root.Shared, root.Simulation = shared, sim
Services.ReplicatedStorage = { AsurasPath = root,
	WaitForChild = function(self, k) return self[k] or coroutine.yield() end, FindFirstChild = function() return nil end } -- a missing child waits for ever
local function silent(key) table.insert(SoundLog, { now, key }); local s = S.new("Sound"); s.Volume = 1; rawset(s, "Stop", function() end); return s end
local controllers = lazy(__SOURCES.Controllers, { WorldStateController = {},
	SpatialAudio = { id = function(k) return shared.PresentationAssets.Audio[k] or "" end, play = function(k) return silent(k) end, at = function(k) return silent(k) end, preload = function() end, IsA = function() return true end } })

-- figures: plain mannequins, lit, never part of an effect
local function figure(name, at, look, color, scale)
	scale = scale or 1
	local m = S.new("Model"); m.Name = name; m.Parent = workspace
	local base = CF.lookAt(at, at + look)
	for _, b in { { "HumanoidRootPart", V3.new(2, 2, 1), CF.new(0, 0, 0), 1 }, { "UpperTorso", V3.new(1.9, 1.7, 1), CF.new(0, 0.3, 0) }, { "LowerTorso", V3.new(1.6, 0.6, 0.9), CF.new(0, -0.8, 0) },
		{ "Head", V3.new(1.1, 1.2, 1.1), CF.new(0, 1.8, 0) }, { "LeftHand", V3.new(0.6, 0.6, 0.6), CF.new(-1.3, -0.9, -0.2) }, { "RightHand", V3.new(0.6, 0.6, 0.6), CF.new(1, 0.5, -2.0) },
		{ "LeftUpperArm", V3.new(0.7, 1.7, 0.7), CF.new(-1.3, 0.1, 0) }, { "RightUpperArm", V3.new(0.7, 0.7, 1.8), CF.new(1.2, 0.6, -0.8) },
		{ "LeftFoot", V3.new(0.8, 1.9, 0.9), CF.new(-0.5, -2.05, 0) }, { "RightFoot", V3.new(0.8, 1.9, 0.9), CF.new(0.5, -2.05, 0) } } do
		local p = S.new("Part"); p.Name, p.Size, p.CFrame, p.Color = b[1], b[2] * scale, base * CF.new(b[3].P * scale), color
		p.Material, p.Transparency, p.Anchored, p.Parent = S.Enum.Material.SmoothPlastic, b[4] or 0, true, m
	end
	m.PrimaryPart = m:FindFirstChild("HumanoidRootPart")
	return { Model = m, Root = m.PrimaryPart, Humanoid = nil, Fighter = {}, Snapshot = {} }
end

-- drawing out
local function n(x) return string.format("%.3f", if x ~= x then 0 else x) end
local function vec(v) return n(v.X) .. "," .. n(v.Y) .. "," .. n(v.Z) end
local function col(c) return n(c.R) .. "," .. n(c.G) .. "," .. n(c.B) end
local function nseq(s, d)
	if type(s) ~= "table" then return "[[0," .. n(s or d) .. "],[1," .. n(s or d) .. "]]" end
	local out = {}
	for _, k in s.Keypoints do table.insert(out, "[" .. n(k.Time) .. "," .. n(k.Value) .. "]") end
	return "[" .. table.concat(out, ",") .. "]"
end
local function cseq(s)
	if not s then return "[[0,1,1,1],[1,1,1,1]]" end
	local out = {}
	for _, k in s.Keypoints do table.insert(out, "[" .. n(k.Time) .. "," .. col(k.Value) .. "]") end
	return "[" .. table.concat(out, ",") .. "]"
end
local function rot(c) local t = {}; for i = 1, 9 do t[i] = n(c.R[i]) end; return table.concat(t, ",") end
local function range(r, a) return if r then n(r.Min) .. "," .. n(r.Max) else a end
local function name(e, d) return if e and type(e) == "table" and rawget(e, "Name") then e.Name else d end
local function visible(o) return o:IsDescendantOf(workspace) end
local function draw()
	local parts, beams, trails, ems, lights, gui, shapes = {}, {}, {}, {}, {}, {}, {}
	for _, o in workspace:GetDescendants() do
		local c = o.ClassName
		if o:IsA("BasePart") then
			local tr = 1 - (1 - o.Transparency) * (1 - (rawget(o, "LocalTransparencyModifier") or 0))
			if tr < 0.995 then
				local mesh = o:FindFirstChildOfClass("SpecialMesh")
				local round = mesh and name(rawget(mesh, "MeshType"), "") == "Sphere"
				table.insert(parts, string.format('{"p":[%s],"r":[%s],"s":[%s],"c":[%s],"t":%s,"m":%q,"h":%q}', vec(o.CFrame.P), rot(o.CFrame), vec(if round then o.Size * (rawget(mesh, "Scale") or 1) else o.Size), col(o.Color), n(tr),
					name(o.Material, "Plastic"), if c == "WedgePart" then "Wedge" elseif round then "Ball" elseif mesh then "Rock" else name(rawget(o, "Shape"), "Block")))
			end
		elseif c == "Beam" and rawget(o, "Attachment0") and rawget(o, "Attachment1") and rawget(o, "Enabled") ~= false then
			local a, b = o.Attachment0.WorldCFrame, o.Attachment1.WorldCFrame
			table.insert(beams, string.format('{"a":[%s],"b":[%s],"ax":[%s],"bx":[%s],"ay":[%s],"by":[%s],"w":[%s,%s],"cs":[%s,%s],"sg":%d,"fc":%s,"tex":%q,"tm":%q,"tl":%s,"ts":%s,"c":%s,"t":%s,"le":%s,"br":%s,"z":%s}',
				vec(a.P), vec(b.P), vec(a.RightVector), vec(b.RightVector), vec(a.UpVector), vec(b.UpVector), n(rawget(o, "Width0") or 1), n(rawget(o, "Width1") or 1),
				n(rawget(o, "CurveSize0") or 0), n(rawget(o, "CurveSize1") or 0), rawget(o, "Segments") or 10, tostring(rawget(o, "FaceCamera") == true), rawget(o, "Texture") or "", name(rawget(o, "TextureMode"), "Stretch"),
				n(rawget(o, "TextureLength") or 1), n(rawget(o, "TextureSpeed") or 1), cseq(rawget(o, "Color")), nseq(rawget(o, "Transparency"), 0.5), n(rawget(o, "LightEmission") or 0), n(rawget(o, "Brightness") or 1), n(rawget(o, "ZOffset") or 0)))
		elseif c == "Decal" and o.Parent:IsA("BasePart") and name(rawget(o, "Face"), "Front") == "Top" then -- a picture lying on a part: one strip, edge to edge
			local cf, size = o.Parent.CFrame, o.Parent.Size
			local up, along, across = cf.UpVector * size.Y / 2, cf.LookVector, cf.RightVector
			table.insert(beams, string.format('{"a":[%s],"b":[%s],"ax":[%s],"bx":[%s],"ay":[%s],"by":[%s],"w":[%s,%s],"cs":[0,0],"sg":1,"fc":false,"tex":%q,"tm":"Stretch","tl":1,"ts":0,"c":%s,"t":%s,"le":0,"br":1,"z":0}',
				vec(cf.P + up - along * size.Z / 2), vec(cf.P + up + along * size.Z / 2), vec(along), vec(along), vec(across), vec(across), n(size.X), n(size.X), rawget(o, "Texture") or "",
				cseq(env.ColorSequence.new(rawget(o, "Color3") or C3.new(1, 1, 1))), nseq(env.NumberSequence.new(rawget(o, "Transparency") or 0), 0)))
		elseif c == "Trail" and rawget(o, "Attachment0") and rawget(o, "Attachment1") then
			table.insert(trails, string.format('{"id":%d,"a":[%s],"b":[%s],"on":%s,"life":%s,"tex":%q,"c":%s,"t":%s,"ws":%s,"le":%s,"br":%s,"fc":%s,"tl":%s}', idOf(o), vec(o.Attachment0.WorldPosition), vec(o.Attachment1.WorldPosition),
				tostring(rawget(o, "Enabled") ~= false), n(rawget(o, "Lifetime") or 2), rawget(o, "Texture") or "", cseq(rawget(o, "Color")), nseq(rawget(o, "Transparency"), 0), nseq(rawget(o, "WidthScale"), 1), n(rawget(o, "LightEmission") or 0), n(rawget(o, "Brightness") or 1), tostring(rawget(o, "FaceCamera") == true),
				n(if name(rawget(o, "TextureMode"), "Stretch") == "Static" then rawget(o, "TextureLength") or 1 else 0))) -- 0: stretched from end to end
		elseif c == "ParticleEmitter" then
			local host = o.Parent
			local at = if host.ClassName == "Attachment" then host.WorldCFrame else rawget(host, "CFrame") or CF.identity
			local size = if host:IsA("BasePart") then host.Size else V3.zero
			local count = 0
			for _, e in emits do if e[1] == o then count += e[2] end end
			local sp = rawget(o, "SpreadAngle") or S.Vector2.zero
			table.insert(ems, string.format('{"id":%d,"p":[%s],"r":[%s],"s":[%s],"n":%d,"rate":%s,"life":[%s],"sp":[%s],"sa":[%s,%s],"ac":[%s],"dr":%s,"rot":[%s],"rs":[%s],"size":%s,"t":%s,"c":%s,"tex":%q,"le":%s,"li":%s,"br":%s,"or":%q,"dir":%q,"sh":%q,"st":%q,"io":%q,"lock":%s,"z":%s,"sq":%s,"fb":%q,"fr":[%s],"fm":%q,"pa":%s}',
				idOf(o), vec(at.P), rot(at), vec(size), count, n(if rawget(o, "Enabled") == false then 0 else rawget(o, "Rate") or 20), range(rawget(o, "Lifetime"), "5,10"), range(rawget(o, "Speed"), "5,5"), n(sp.X), n(sp.Y),
				vec(rawget(o, "Acceleration") or V3.zero), n(rawget(o, "Drag") or 0), range(rawget(o, "Rotation"), "0,0"), range(rawget(o, "RotSpeed"), "0,0"), nseq(rawget(o, "Size"), 1), nseq(rawget(o, "Transparency"), 0), cseq(rawget(o, "Color")),
				rawget(o, "Texture") or "", n(rawget(o, "LightEmission") or 0), n(rawget(o, "LightInfluence") or 0), n(rawget(o, "Brightness") or 1), name(rawget(o, "Orientation"), "FacingCamera"), name(rawget(o, "EmissionDirection"), "Top"), name(rawget(o, "Shape"), "Box"), name(rawget(o, "ShapeStyle"), "Volume"),
				name(rawget(o, "ShapeInOut"), "Outward"), tostring(rawget(o, "LockedToPart") == true), n(rawget(o, "ZOffset") or 0), nseq(rawget(o, "Squash"), 0), name(rawget(o, "FlipbookLayout"), "None"), range(rawget(o, "FlipbookFramerate"), "1,1"), name(rawget(o, "FlipbookMode"), "Loop"), n(rawget(o, "ShapePartial") or 1)))
		elseif (c == "PointLight" or c == "SpotLight") and rawget(o, "Enabled") ~= false then
			local host = o.Parent
			local at = if host.ClassName == "Attachment" then host.WorldPosition else host.CFrame.P
			if o.Brightness > 0.001 then table.insert(lights, string.format('{"p":[%s],"c":[%s],"b":%s,"g":%s}', vec(at), col(o.Color), n(o.Brightness), n(o.Range))) end
		elseif c == "Highlight" and rawget(o, "Adornee") then -- a body as one flat shape, over everything
			for _, p in o.Adornee:GetDescendants() do
				if p:IsA("BasePart") and p.Transparency < 1 then
					table.insert(shapes, string.format('{"p":[%s],"r":[%s],"s":[%s],"c":[%s],"t":%s,"m":"Neon","h":"Block"}', vec(p.CFrame.P), rot(p.CFrame), vec(p.Size), col(o.FillColor), n(rawget(o, "FillTransparency") or 0.5)))
				end
			end
		elseif c == "BillboardGui" then
			local host = rawget(o, "Adornee") or o.Parent
			local at = if host.ClassName == "Attachment" then host.WorldPosition else host.CFrame.P
			for _, im in o:GetDescendants() do
				if im.ClassName == "ImageLabel" then
					table.insert(gui, string.format('{"p":[%s],"s":%s,"tex":%q,"c":[%s],"t":%s,"r":%s}', vec(at), n(o.Size.X.Scale * (if rawget(im, "Size") then im.Size.X.Scale else 1)), im.Image or "", col(rawget(im, "ImageColor3") or C3.new(1, 1, 1)), n(rawget(im, "ImageTransparency") or 0), n(rawget(im, "Rotation") or 0)))
				end
			end
		end
	end
	table.clear(emits)
	local lens = workspace.CurrentCamera.CFrame -- a scene may move it
	print(string.format('FRAME {"t":%s,"eye":[%s],"look":[%s],"fov":%s,"dim":%s,"water":%s,"parts":[%s],"beams":[%s],"trails":[%s],"ems":[%s],"lights":[%s],"gui":[%s],"shapes":[%s]}', n(now), vec(lens.Position), vec(lens.Position + lens.LookVector), n(workspace.CurrentCamera.FieldOfView), n(workspace:GetAttribute("PreviewDim") or 0), n(workspace:GetAttribute("PreviewWater") or 0), table.concat(parts, ","), table.concat(beams, ","), table.concat(trails, ","), table.concat(ems, ","), table.concat(lights, ","), table.concat(gui, ","), table.concat(shapes, ",")))
end

local Seq = { Color = function(x) return env.ColorSequence.new(x) end, Number = function(points)
	local keys = {}
	for i, k in points do keys[i] = { Time = k[1], Value = k[2] } end
	return env.NumberSequence.new(keys)
end }
local world = { Ground = ground, Seq = Seq, Run = Run, V3 = V3, CF = CF, C3 = C3, Shim = S, Task = Task, Controllers = controllers, Shared = shared, Simulation = sim, Figure = figure, Workspace = workspace, Camera = camera,
	Now = function() return now end, Entities = {} }
function world.at(t, fn) Task.delay(t - now, fn) end
local state = { LocalId = 1, Entities = world.Entities }
function state:Get(id) return world.Entities[id] end
function state:Own() return world.Entities[1] end
world.State = state
local length = __JOB(world)
local frame = 0
draw()
while now < length do
	frame += 1
	now = frame * DT
	runDue()
	stepTweens()
	Run.PreSimulation:Fire(DT); Run.Heartbeat:Fire(DT); Run.RenderStepped:Fire(DT)
	if frame % 2 == 0 then draw() end
end
local left = 0
for _, o in workspace:GetDescendants() do if o:IsA("BasePart") and not o:FindFirstAncestorOfClass("Model") then left += 1 end end
print("LEFT " .. left)
for _, s in SoundLog do print(string.format("SOUND %.3f %s", s[1], s[2])) end

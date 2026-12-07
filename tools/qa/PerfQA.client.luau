--!nonstrict
-- Unmapped Studio-only harness (lag pass, 7 Dec 2026): the client half of tools/qa/PerfQA.server.luau. Runs as a
-- LocalScript in ReplicatedFirst so it samples from the client's first frames. It records every rendered frame (wall
-- time between frames, render CPU and GPU time, focus and the streaming pause), a row a second of memory, instances,
-- network and draw calls, the entry milestones (loading field, title menu, Begin Journey, the veil, control), and during
-- the fight the instances made per second by class (repeated VFX and audio work). On the server's cue it glides the
-- character along the travel line with the camera looking ahead, holding still while the game pauses for streaming.
-- Read _G.PerfQAClient.state(), .summary() and .rows() through execute_luau (Client), or the server's copy of the summary.
-- With PerfQA_Profile on the server, it also runs ScriptProfiler captures on the server's labels (summary().profiles).
-- Evidence type: seeded Studio diagnostic. A background Studio window renders at about 15 fps: renderGpu 0 marks it.
local Run = game:GetService("RunService")
if not Run:IsStudio() then return end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Stats = game:GetService("Stats")
local UIS = game:GetService("UserInputService")
local Http = game:GetService("HttpService")

local T0 = os.clock()
local player = Players.LocalPlayer
local P = { phases = { "loading" }, phase = 1, marks = {}, secs = {}, spikes = {}, focus = {},
	n = 0, dt = {}, cpu = {}, gpu = {}, ph = {}, flags = {}, made = nil, madeRows = {} }
local function now() return os.clock() - T0 end
-- LandscapeBudget publishes its own worst frame (LandscapePeakMs) and its row count (LandscapeTracked) every 0.4 s and
-- resets the peak, so an MCP read misses it. Keep every publish over 8 ms with its time: a camera jump (teleport, respawn)
-- settles every row in one frame (perf-lag lead, 8 Dec).
P.landscape = {}
player:GetAttributeChangedSignal("LandscapePeakMs"):Connect(function()
	local peak = player:GetAttribute("LandscapePeakMs")
	if type(peak) == "number" and peak > 8 and #P.landscape < 200 then
		table.insert(P.landscape, { t = math.round(now() * 100) / 100, peakMs = peak, tracked = player:GetAttribute("LandscapeTracked"),
			hidden = player:GetAttribute("LandscapeHiddenMeshes") })
	end
end)
local event -- the RemoteEvent, once ReplicatedStorage has it
local function mark(label, extra)
	table.insert(P.marks, { t = math.round(now() * 100) / 100, server = workspace:GetServerTimeNow(), label = label, extra = extra })
end
local function setPhase(name)
	if P.phases[P.phase] == name then return end
	table.insert(P.phases, name)
	P.phase = #P.phases
	mark("phase " .. name)
end

local hasRender = pcall(function() return Stats.RenderCPUFrameTime + Stats.RenderGPUFrameTime end)
local focused = nil -- unknown until Studio reports a focus change
UIS.WindowFocused:Connect(function() focused = true; table.insert(P.focus, { t = math.round(now()), focused = true }) end)
UIS.WindowFocusReleased:Connect(function() focused = false; table.insert(P.focus, { t = math.round(now()), focused = false }) end)

-- Every rendered frame. flags: 1 focused, 2 paused for streaming, 4 focus unknown.
local last = os.clock()
Run.RenderStepped:Connect(function()
	local t = os.clock()
	local ms = (t - last) * 1000
	last = t
	local n = P.n + 1
	P.n = n
	P.dt[n] = ms
	if hasRender then
		P.cpu[n], P.gpu[n] = Stats.RenderCPUFrameTime * 1000, Stats.RenderGPUFrameTime * 1000
	else
		P.cpu[n], P.gpu[n] = 0, 0
	end
	P.ph[n] = P.phase
	local paused = player.GameplayPaused
	P.flags[n] = (if focused then 1 else 0) + (if paused then 2 else 0) + (if focused == nil then 4 else 0)
	if ms > 50 and #P.spikes < 400 then
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		table.insert(P.spikes, { t = math.round((t - T0) * 100) / 100, ms = math.round(ms * 10) / 10, phase = P.phases[P.phase],
			cpu = math.round(P.cpu[n] * 10) / 10, gpu = math.round(P.gpu[n] * 10) / 10, paused = paused,
			instances = Stats.InstanceCount, at = root and { math.round(root.Position.X), math.round(root.Position.Y), math.round(root.Position.Z) } })
	end
end)

local function stat(key)
	local ok, value = pcall(function() return (Stats :: any)[key] end)
	return if ok and type(value) == "number" then value else nil
end
local TAGS = { "LuaHeap", "Instances", "Gui", "Sounds", "Animation", "PhysicsParts", "TerrainVoxels", "GraphicsTexture",
	"GraphicsMeshParts", "GraphicsParts", "GraphicsParticles", "GraphicsTerrain", "GraphicsSolidModels", "Navigation", "Script", "Internal" }
task.spawn(function()
	while true do
		task.wait(1)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local okPing, ping = pcall(function() return player:GetNetworkPing() end)
		local row = { t = math.round(now()), phase = P.phases[P.phase], instances = stat("InstanceCount"),
			memMb = math.round(Stats:GetTotalMemoryUsageMb()), recvKbps = stat("DataReceiveKbps"), sendKbps = stat("DataSendKbps"),
			drawcalls = stat("SceneDrawcallCount"), ktris = math.round((stat("SceneTriangleCount") or 0) / 1000),
			shadowDrawcalls = stat("ShadowsDrawcallCount"), shadowKtris = math.round((stat("ShadowsTriangleCount") or 0) / 1000),
			paused = player.GameplayPaused, ping = if okPing and type(ping) == "number" then math.round(ping * 1000) else nil,
			at = root and { math.round(root.Position.X), math.round(root.Position.Y), math.round(root.Position.Z) } }
		local mem = {}
		for _, name in TAGS do
			local ok, mb = pcall(function() return Stats:GetMemoryUsageMbForTag((Enum.DeveloperMemoryTag :: any)[name]) end)
			if ok and mb >= 0.5 then mem[name] = math.round(mb * 10) / 10 end
		end
		row.mem = mem
		if P.made then
			row.made = P.made
			P.made = {}
		end
		table.insert(P.secs, row)
	end
end)

-- Instances made per second by class, during the fight phases only (streaming would drown it elsewhere).
local WATCH = { ParticleEmitter = true, Beam = true, Trail = true, Sound = true, PointLight = true, SpotLight = true,
	SurfaceLight = true, Attachment = true, Part = true, MeshPart = true, BillboardGui = true, Highlight = true, Decal = true }
local madeConn = {}
local function watchMade(on)
	if on and #madeConn == 0 then
		P.made = {}
		local function count(d)
			local made = P.made
			if made and WATCH[d.ClassName] then made[d.ClassName] = (made[d.ClassName] or 0) + 1 end
		end
		table.insert(madeConn, workspace.DescendantAdded:Connect(count))
		table.insert(madeConn, game:GetService("SoundService").DescendantAdded:Connect(count))
	elseif not on and #madeConn > 0 then
		for _, c in madeConn do c:Disconnect() end
		table.clear(madeConn)
		P.made = nil
	end
end

-- Entry milestones, polled ten times a second until the player has control.
task.spawn(function()
	local gui = player:WaitForChild("PlayerGui")
	local seen = {}
	local function once(label, extra)
		if seen[label] then return end
		seen[label] = true
		mark(label, extra)
	end
	local deadline = os.clock() + 1800
	while os.clock() < deadline do
		if game:IsLoaded() then once("gameLoaded") end
		local loading = gui:FindFirstChild("AsurasPathLoading")
		if loading then once("loadingShown") elseif seen.loadingShown then once("loadingGone") end
		if player:GetAttribute("AsuraClientReady") == true then once("clientReady") end
		local title = gui:FindFirstChild("AsuraTitle")
		local block = title and title:FindFirstChild("Block")
		local begin = block and block:FindFirstChild("Begin Journey")
		if not seen.menuReady and title and title.Enabled and begin and begin.TextTransparency < 0.05 then
			once("menuReady")
			setPhase("title")
		end
		if seen.menuReady and not seen.beginPressed then
			local cover = title and title:FindFirstChild("Cover")
			if not title or not block or (cover and cover.BackgroundTransparency < 0.98) then
				once("beginPressed")
				setPhase("transition")
			end
		end
		if seen.beginPressed and not (title and title:FindFirstChild("Block")) then once("titleClosed") end
		if gui:FindFirstChild("AsuraCreation") then once("creationShown") end
		local veil = gui:FindFirstChild("AsuraPrologue")
		if veil then once("veilShown") end
		if seen.beginPressed and seen.veilShown and not veil then
			once("control")
			setPhase("settle")
			if event then event:FireServer("Mark", "control") end
			break
		end
		task.wait(0.1)
	end
end)

-- The glide: along the polyline at a fixed speed, a set height over whatever is below, holding while paused.
local gliding = false
local function glide(spec)
	if gliding then return end
	gliding = true
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		gliding = false
		if event then event:FireServer("RouteDone", { error = "no character" }) end
		return
	end
	local pts = {}
	for i, p in spec.points do pts[i] = Vector3.new(p[1], 0, p[2]) end
	local first = (pts[2] - pts[1]).Unit
	local side = Vector3.new(-first.Z, 0, first.X)
	for i in pts do pts[i] += side * (spec.lane or 0) end
	local lengths, total = {}, 0
	for i = 2, #pts do
		lengths[i] = (pts[i] - pts[i - 1]).Magnitude
		total += lengths[i]
	end
	local collide = {}
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then collide[d] = d.CanCollide; d.CanCollide = false end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local s, y, paused, pausedFrames, pauses, wasPaused = 0, root.Position.Y, 0, 0, 0, false
	local started = os.clock()
	local where, facing = root.Position, first
	local function sample(dist)
		local acc = 0
		for i = 2, #pts do
			if dist <= acc + lengths[i] or i == #pts then
				local a = math.clamp((dist - acc) / lengths[i], 0, 1)
				return pts[i - 1]:Lerp(pts[i], a), (pts[i] - pts[i - 1]).Unit
			end
			acc += lengths[i]
		end
		return pts[#pts], first
	end
	local cam = workspace.CurrentCamera
	Run:BindToRenderStep("PerfQAGlideCamera", Enum.RenderPriority.Last.Value + 50, function()
		cam.CFrame = CFrame.lookAt(where - facing * 16 + Vector3.new(0, 6, 0), where + facing * 40 + Vector3.new(0, 2, 0))
	end)
	local conn
	conn = Run.Heartbeat:Connect(function(dt)
		dt = math.min(dt, 0.25)
		if player.GameplayPaused then
			paused += dt
			pausedFrames += 1
			if not wasPaused then pauses += 1 end
			wasPaused = true
		else
			wasPaused = false
			s = math.min(s + spec.speed * dt, total)
		end
		local flat, dir = sample(s)
		local hit = workspace:Raycast(Vector3.new(flat.X, y + 250, flat.Z), Vector3.new(0, -2000, 0), params)
		local target = if hit then hit.Position.Y + spec.height else y
		y += math.clamp(target - y, -spec.speed * 1.5 * dt, spec.speed * 1.5 * dt)
		where, facing = Vector3.new(flat.X, y, flat.Z), dir
		root.CFrame = CFrame.lookAt(where, where + dir)
		root.AssemblyLinearVelocity = if s < total then dir * spec.speed else Vector3.zero
	end)
	while s < total and os.clock() - started < total / spec.speed + 80 do task.wait(0.1) end
	conn:Disconnect()
	Run:UnbindFromRenderStep("PerfQAGlideCamera")
	for d, was in collide do if d.Parent then d.CanCollide = was end end
	root.AssemblyLinearVelocity = Vector3.zero
	gliding = false
	local result = { seconds = math.round((os.clock() - started) * 10) / 10, length = math.round(total), reached = s >= total,
		pausedSeconds = math.round(paused * 10) / 10, pausedFrames = pausedFrames, pauses = pauses }
	mark("route done", result)
	if event then event:FireServer("RouteDone", result) end
end

-- Percentiles of one phase's frames.
local function summarize(idx)
	local dts, cpus, gpus = {}, {}, {}
	local total, o33, o50, o100, pausedF, focusedF, gpuZero = 0, 0, 0, 0, 0, 0, 0
	for _, i in idx do
		local v = P.dt[i]
		table.insert(dts, v)
		table.insert(cpus, P.cpu[i])
		table.insert(gpus, P.gpu[i])
		total += v
		if v > 33.4 then o33 += 1 end
		if v > 50 then o50 += 1 end
		if v > 100 then o100 += 1 end
		if bit32.band(P.flags[i], 2) ~= 0 then pausedF += 1 end
		if bit32.band(P.flags[i], 1) ~= 0 then focusedF += 1 end
		if P.gpu[i] <= 0 then gpuZero += 1 end
	end
	local n = #dts
	if n == 0 then return { n = 0 } end
	table.sort(dts); table.sort(cpus); table.sort(gpus)
	local function q(list, p) return math.round(list[math.clamp(math.ceil(n * p), 1, n)] * 100) / 100 end
	return { n = n, seconds = math.round(total / 10) / 100, fps = math.round(n / (total / 1000) * 10) / 10,
		mean = math.round(total / n * 100) / 100, p50 = q(dts, 0.5), p95 = q(dts, 0.95), p99 = q(dts, 0.99), max = q(dts, 1),
		over33 = o33, over50 = o50, over100 = o100, cpuP50 = q(cpus, 0.5), cpuP95 = q(cpus, 0.95), cpuMax = q(cpus, 1),
		gpuP50 = q(gpus, 0.5), gpuP95 = q(gpus, 0.95), gpuZeroShare = math.round(gpuZero / n * 100) / 100,
		pausedFrames = pausedF, focusedShare = math.round(focusedF / n * 100) / 100 }
end
-- ScriptProfiler captures on the server's Profile events (PerfQA_Profile): the client's Lua time per category and its
-- heaviest functions by inclusive time, on the same labels as the server's. Lua only, as on the server.
local SPS = game:GetService("ScriptProfilerService")
P.profiles = {}
local profiling = nil
local function digest(json)
	local okD, data = pcall(function() return Http:JSONDecode(json) end)
	if not okD or type(data) ~= "table" then return nil end
	local nodes, out = data.Nodes or {}, { categories = {}, top = {} }
	if type(data.SessionStartTime) == "number" and type(data.SessionEndTime) == "number" then
		out.seconds = math.round((data.SessionEndTime - data.SessionStartTime) / 100) / 10
	end
	for _, c in data.Categories or {} do
		local node = nodes[c.NodeId]
		table.insert(out.categories, { name = c.Name, ms = if node then math.round((node.TotalDuration or 0) / 100) / 10 else 0 })
	end
	local list = {}
	for i, f in data.Functions or {} do
		table.insert(list, { ms = math.round((f.TotalDuration or 0) / 100) / 10, name = f.Name, source = f.Source, line = f.Line,
			gc = if i == data.GCFuncId then true else nil })
	end
	table.sort(list, function(a, b) return a.ms > b.ms end)
	for i = 1, math.min(#list, 40) do out.top[i] = list[i] end
	return out
end
local function profile(arg)
	if type(arg) ~= "table" then return end
	if arg.op == "start" then
		if profiling then return end
		local ok, err = pcall(function() SPS:ClientStart(player, 1000) end)
		P.profiles[arg.label] = { from = math.round(now() * 100) / 100, ok = ok, err = if ok then nil else tostring(err) }
		if ok then profiling = arg.label end
	elseif arg.op == "stop" and profiling == arg.label then
		local entry = P.profiles[arg.label]
		entry.to = math.round(now() * 100) / 100
		local got
		local conn = SPS.OnNewData:Connect(function(_who, json)
			if type(json) == "string" then got = json end
		end)
		pcall(function() SPS:ClientStop(player) end)
		pcall(function() SPS:ClientRequestData(player) end)
		local deadline = os.clock() + 10
		while not got and os.clock() < deadline do task.wait(0.2) end
		conn:Disconnect()
		profiling = nil
		if got then
			entry.bytes, entry.digest = #got, digest(got)
		else
			entry.err = (entry.err or "") .. " no data"
		end
	end
end

local function summary()
	local byPhase = {}
	for i = 1, P.n do
		local name = P.phases[P.ph[i]]
		byPhase[name] = byPhase[name] or {}
		table.insert(byPhase[name], i)
	end
	local frames = {}
	for name, idx in byPhase do frames[name] = summarize(idx) end
	local okQ, quality = pcall(function() return settings().Rendering.QualityLevel.Name end)
	local okS, saved = pcall(function() return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Name end)
	local spikes = {}
	for i = 1, math.min(#P.spikes, 150) do spikes[i] = P.spikes[i] end
	return { kind = "Seeded Studio diagnostic: lag baseline, client half", user = player.UserId, frames = frames,
		marks = P.marks, spikes = spikes, spikeCount = #P.spikes, focus = P.focus, profiles = P.profiles, landscape = P.landscape,
		landscapeNow = { tracked = player:GetAttribute("LandscapeTracked"), hidden = player:GetAttribute("LandscapeHiddenMeshes") },
		quality = if okQ then quality else "?", savedQuality = if okS then saved else "?",
		viewport = { math.round(workspace.CurrentCamera.ViewportSize.X), math.round(workspace.CurrentCamera.ViewportSize.Y) } }
end

_G.PerfQAClient = {
	state = function()
		return Http:JSONEncode({ phase = P.phases[P.phase], t = math.round(now()), frames = P.n, marks = P.marks, spikes = #P.spikes })
	end,
	summary = function() return Http:JSONEncode(summary()) end,
	rows = function(from, to)
		local rows = {}
		for _, row in P.secs do
			if row.t >= (from or 0) and row.t <= (to or math.huge) then table.insert(rows, row) end
		end
		return Http:JSONEncode(rows)
	end,
	-- frame times (ms, one decimal) of a phase, for offline percentiles
	frames = function(phase)
		local out = {}
		for i = 1, P.n do
			if P.phases[P.ph[i]] == phase then table.insert(out, math.round(P.dt[i] * 10) / 10) end
		end
		return table.concat(out, ",")
	end,
}

-- The MCP's Lua VM sees another _G: ReplicatedFirst.PerfQA.PerfQACall:Invoke("state" | "summary" | "rows" | "frames", ...).
local call = Instance.new("BindableFunction")
call.Name = "PerfQACall"
call.OnInvoke = function(op, a, b) return _G.PerfQAClient[op](a, b) end
call.Parent = script

task.spawn(function()
	event = RS:WaitForChild("PerfQA", 600)
	if not event then return end
	event.OnClientEvent:Connect(function(op, arg)
		if op == "Phase" then
			setPhase(arg)
			watchMade(arg == "bossSetup" or arg == "boss")
		elseif op == "Route" then
			task.spawn(glide, arg)
		elseif op == "Profile" then
			task.spawn(profile, arg)
		elseif op == "Report" then
			local report = summary()
			if arg then
				-- compact rows a second, for runs whose clients close before they can be read directly
				local rows = {}
				for _, row in P.secs do
					table.insert(rows, { row.t, row.phase, row.instances, row.memMb, row.mem.LuaHeap, row.mem.GraphicsTexture,
						row.recvKbps, row.drawcalls, row.ktris, row.paused })
				end
				report.rows = rows
				report.rowFields = { "t", "phase", "instances", "memMb", "luaMb", "textureMb", "recvKbps", "drawcalls", "ktris", "paused" }
			end
			event:FireServer("Report", report)
		end
	end)
end)

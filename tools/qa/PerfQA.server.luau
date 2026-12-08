--!nonstrict
-- Unmapped Studio-only harness (lag pass, 7 Dec 2026): the server half of the comparable lag baselines.
-- One Play session runs every route in order, so each session yields all three baselines:
--   entry   cold Play start to the player in control (the client half times the title, veil and handoff),
--           then 30 s settled where the player stands, then the rest of the overworld generation;
--   travel  a fixed glide from the Headwater Gorge north up to the Vesperhold gate and east through it (cold pass),
--           then the same line back (warm pass);
--   boss    the Azure Wyrm's court on the Storm Crown, opened by Interact as a player does, 60 s of the live fight
--           with seeded light attacks from every player and their health held full.
-- Evidence type: seeded Studio diagnostic. Studio Play frame times carry Studio's own load and this PC's GPU;
-- device numbers need a real client. The fight, streaming, generation, VFX and audio are the live game.
-- Launch (in memory only, never saved): inject this Script into ServerScriptService, PerfQA.client.luau as a LocalScript in
-- ReplicatedFirst and a RemoteEvent "PerfQA" in ReplicatedStorage. Set the ReplicatedStorage attributes PerfQA_Players
-- (1 or 2) and optionally PerfQA_Routes ("entry,travel,boss" by default). Then Play, or
-- StudioTestService:ExecuteMultiplayerTestAsync(2, {}). Read _G.PerfQA.state() and _G.PerfQA.result() on the server.
-- Optional: PerfQA_Delay (seconds to wait after generation); PerfQA_Profile = true (ScriptProfiler captures on server and
-- client: "control" late in the delay, "arrival" for 8 s from the court teleport, "fight" for the 60 s fight); PerfQA_Gate
-- = true (before the court teleport the server sets PerfQA_Waiting = "arrival" and holds until PerfQA_Go = "arrival", so
-- captures can also be started from the MCP if a game script may not start the profiler); PerfQA_GlideGate = true (the same
-- hold before the cold glide, PerfQA_Waiting = "travelCold" until PerfQA_Go = "travelCold", so a MicroProfiler trap or a
-- ScriptProfiler capture armed from the MCP covers the whole glide); PerfQA_Wait = "site" with routes
-- that include boss but not travel, and tools/qa/SiteWait.luau injected as ServerScriptService.QA_SiteWait (wait for the
-- Wyrm court's region, not every tile; the players then return to the gateway altar before the court teleport).
-- Remove all of these, and the attributes, before PreSaveAssetCheck.
local Run = game:GetService("RunService")
if not Run:IsStudio() then return end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Stats = game:GetService("Stats")
local Http = game:GetService("HttpService")
local event = RS:WaitForChild("PerfQA", 15)
if not event then return end

local T0 = os.clock()
local WANT = RS:GetAttribute("PerfQA_Players") or 1
local ROUTES = {}
for name in string.gmatch(RS:GetAttribute("PerfQA_Routes") or "entry,travel,boss", "[^,%s]+") do ROUTES[name] = true end

-- The glide: north from the Headwater Gorge (S1) up the ridge to the Vesperhold gate, then east through it along the
-- processional axis (Overworld.Vesperhold faces west across the bridge). Heights come from the ground under each frame.
local TRAVEL = {
	points = { { -2800, -5100 }, { -2800, -5900 }, { -2850, -6400 }, { -2560, -6400 } },
	speed = 32, -- studs per second, a sprint
	height = 8, -- studs above whatever is under the glide
	settle = 10,
}
local FIGHT_SECONDS = 60
local PROFILE = RS:GetAttribute("PerfQA_Profile") == true
local GATE = RS:GetAttribute("PerfQA_Gate") == true
local GLIDE_GATE = RS:GetAttribute("PerfQA_GlideGate") == true
local ARRIVAL_PROFILE = 8 -- seconds; run 3's arrival stalls fell 0.2 to 5.2 s after the teleport

local S = {
	phases = { "boot" }, phase = 1, marks = {}, secs = {}, spikes = {}, clients = {}, errors = {},
	n = 0, hb = {}, hbPhase = {},
}
local function now() return os.clock() - T0 end
local function mark(label, extra)
	table.insert(S.marks, { t = math.round(now() * 100) / 100, server = workspace:GetServerTimeNow(), label = label, extra = extra })
	print(string.format("[PerfQA] %.1f s %s %s", now(), label, if extra ~= nil then Http:JSONEncode(extra) else ""))
end
-- The server's warnings and errors ride in the result (state() carries the counts), so a two-player run, whose server
-- console closes with EndTest, still reports them; the first LOG_KEEP are kept as text.
local LOG_KEEP = 40
S.log = { warnings = 0, errors = 0, kept = {} }
game:GetService("LogService").MessageOut:Connect(function(message, kind)
	if kind == Enum.MessageType.MessageWarning then
		S.log.warnings += 1
	elseif kind == Enum.MessageType.MessageError then
		S.log.errors += 1
	else
		return
	end
	if #S.log.kept < LOG_KEEP then
		table.insert(S.log.kept, { t = math.round(now() * 10) / 10, kind = kind.Name, text = string.sub(message, 1, 240) })
	end
end)
-- Bootstrap prints "[Asura] Boot ...s to ready; slowest: ..." before the harness may start, so it is read from the history.
local function bootLine()
	for _, entry in game:GetService("LogService"):GetLogHistory() do
		if string.find(entry.message, "[Asura] Boot", 1, true) then return entry.message end
	end
	return nil
end
local function setPhase(name)
	table.insert(S.phases, name)
	S.phase = #S.phases
	mark("phase " .. name)
	event:FireAllClients("Phase", name)
end

local C, AI, OW, World -- the game's services, required by services() below; declared here so the Heartbeat sees C
-- Server frame: the Heartbeat delta. A stall is a long gap between Heartbeats, felt by every player as rubber-banding.
Run.Heartbeat:Connect(function(dt)
	local n = S.n + 1
	S.n = n
	local ms = dt * 1000
	S.hb[n], S.hbPhase[n] = ms, S.phase
	if ms > 50 and #S.spikes < 400 then
		local cue = S.lastCue
		local okE, perf = pcall(function() return C and C.GetPerformance() end) -- entity count: did mobs arrive in this step?
		table.insert(S.spikes, { t = math.round(now() * 100) / 100, ms = math.round(ms * 10) / 10, phase = S.phases[S.phase],
			instances = Stats.InstanceCount, entities = if okE and perf then perf.entities else nil,
			cue = cue and string.format("%s:%s@%.2f", cue.kind, tostring(cue.what), cue.t) })
	end
end)

local function stat(key)
	local ok, value = pcall(function() return (Stats :: any)[key] end)
	return if ok and type(value) == "number" then value else nil
end
local function tagMb(name)
	local ok, mb = pcall(function() return Stats:GetMemoryUsageMbForTag((Enum.DeveloperMemoryTag :: any)[name]) end)
	return if ok then math.round(mb * 10) / 10 else nil
end

local Services = game:GetService("ServerScriptService"):WaitForChild("AsurasPath", 30)
local function services()
	if C then return true end
	local ok = pcall(function()
		C = require(Services:FindFirstChild("CharacterService", true))
		AI = require(Services:FindFirstChild("AIService", true))
		OW = require(Services:FindFirstChild("OverworldService", true))
		World = require(Services:FindFirstChild("WorldService", true))
	end)
	return ok and C ~= nil
end

-- One row a second: server load, network, memory, generation progress and the combat step's own timing.
task.spawn(function()
	while true do
		task.wait(1)
		local row = { t = math.round(now()), phase = S.phases[S.phase], players = #Players:GetPlayers(),
			hbMs = stat("HeartbeatTimeMs"), physMs = stat("PhysicsStepTimeMs"), sendKbps = stat("DataSendKbps"),
			recvKbps = stat("DataReceiveKbps"), instances = stat("InstanceCount"), primitives = stat("PrimitivesCount"),
			moving = stat("MovingPrimitivesCount"), contacts = stat("ContactsCount"),
			memMb = math.round(Stats:GetTotalMemoryUsageMb()), luaMb = tagMb("LuaHeap"), instMb = tagMb("Instances"),
			physMb = tagMb("PhysicsParts"), terrainMb = tagMb("TerrainVoxels") }
		if services() then
			local okG, g = pcall(OW.Stats)
			if okG and g then row.genDone, row.genTotal = g.Done, g.Total end
			local okP, p = pcall(C.GetPerformance)
			if okP and p then row.stepP95, row.stepMax, row.dropped, row.entities = p.p95StepMs, p.maxStepMs, p.droppedSteps, p.entities end
		end
		local pings = {}
		for _, p in Players:GetPlayers() do
			local okPing, ping = pcall(function() return p:GetNetworkPing() end)
			if okPing then table.insert(pings, math.round(ping * 1000)) end
		end
		row.pingMs = pings
		table.insert(S.secs, row)
	end
end)

local function untilTrue(fn, seconds)
	local deadline = os.clock() + seconds
	repeat
		local ok, value = pcall(fn)
		if ok and value then return true end
		task.wait(0.25)
	until os.clock() > deadline
	return false
end

-- ScriptProfiler JSON (version 2: 1-based Categories, Nodes and Functions, durations in microseconds) to Lua time per
-- category and the heaviest functions by inclusive time. Lua only: engine work (streaming, physics, render) is not in it.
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

-- One capture at a time; the client half runs its own capture on the same label (Profile events).
local SPS = game:GetService("ScriptProfilerService")
local profiles, profiling = {}, nil
local function profileStart(label)
	if not PROFILE or profiling then return end
	local ok, err = pcall(function() SPS:ServerStart(1000) end)
	profiles[label] = { from = math.round(now() * 100) / 100, ok = ok, err = if ok then nil else tostring(err) }
	if ok then profiling = label end
	event:FireAllClients("Profile", { op = "start", label = label })
	mark("profile start " .. label, { ok = ok })
end
local function profileStop(label)
	if not PROFILE then return end
	event:FireAllClients("Profile", { op = "stop", label = label })
	if profiling ~= label then return end
	local entry = profiles[label]
	entry.to = math.round(now() * 100) / 100
	local got
	local conn = SPS.OnNewData:Connect(function(who, json)
		if who == nil and type(json) == "string" then got = json end
	end)
	pcall(function() SPS:ServerStop() end)
	pcall(function() SPS:ServerRequestData() end)
	untilTrue(function() return got ~= nil end, 10)
	conn:Disconnect()
	profiling = nil
	if got then
		entry.bytes, entry.digest = #got, digest(got)
	else
		entry.err = (entry.err or "") .. " no data"
	end
	mark("profile stop " .. label, { bytes = entry.bytes })
end
-- PerfQA_Gate: hold here until the MCP says go, so a capture it starts covers the moment exactly.
local function gate(label, enabled)
	if not enabled then return end
	RS:SetAttribute("PerfQA_Waiting", label)
	mark("gate " .. label)
	untilTrue(function() return RS:GetAttribute("PerfQA_Go") == label end, 300)
	RS:SetAttribute("PerfQA_Waiting", nil)
end

-- Probe: times the game's own entry points through their module tables (the game calls them as Module.Fn, so a
-- wrapper here sees every call) and logs combat cues during the fight, so each server stall has a named neighbour.
-- In memory for this Play session only; stopProbe() puts the originals back.
local probe = { cues = {}, calls = {}, wrapped = {} }
local function wrap(tbl, name, label, onCall)
	local orig = tbl and tbl[name]
	if type(orig) ~= "function" or probe.wrapped[label] then return end
	probe.wrapped[label] = { tbl = tbl, name = name, orig = orig }
	tbl[name] = function(...)
		local t0 = os.clock()
		local r = table.pack(orig(...))
		local ms = (os.clock() - t0) * 1000
		if onCall then onCall(ms, ...) end
		if ms > 5 and #probe.calls < 300 then
			table.insert(probe.calls, { t = math.round(now() * 100) / 100, what = label, ms = math.round(ms * 10) / 10, phase = S.phases[S.phase] })
		end
		return table.unpack(r, 1, r.n)
	end
end
-- PerfQA_CarveProbe (queue 5c): marks when each phase of a landmark's terrain carve begins (LandmarkWorld builds a phase's
-- fill list, then writes it), when the cavern flag is raised and when the cavern lights arrive, so the client's 223 ms frame
-- at the carve's end (queue 12) can be laid against them. Marks only; the fills themselves are untouched.
if RS:GetAttribute("PerfQA_CarveProbe") == true then
	task.spawn(function()
		local module = Services and Services:FindFirstChild("LandmarkWorld", true)
		local ok, LW = pcall(require, module)
		if not ok or type(LW) ~= "table" then
			mark("carve probe unavailable", { err = tostring(LW) })
			return
		end
		for _, name in { "seats", "packs", "basin", "colossalRidgeFills", "carves", "lake", "colossalApproach", "gateFills",
			"routeFills", "cavernShell", "cavernExit", "cavernLights" } do
			local orig = LW[name]
			if type(orig) == "function" then
				LW[name] = function(...)
					local t0 = os.clock()
					local r = table.pack(orig(...))
					local first = r[1]
					local n = if type(first) == "table" then #first else nil
					local lights = if name == "cavernLights" and typeof(first) == "Instance" then #first:GetDescendants() else nil
					mark("carve " .. name, { n = n, lights = lights, ms = math.round((os.clock() - t0) * 10000) / 10 })
					return table.unpack(r, 1, r.n)
				end
			end
		end
		workspace:GetAttributeChangedSignal("AsuraCavern"):Connect(function()
			mark("carve AsuraCavern", { value = workspace:GetAttribute("AsuraCavern") })
		end)
		mark("carve probe on")
	end)
	-- 5e-1 follow-up: the overworld's readiness and interior-carve flags, laid against the server steps at t 11-12 (the
	-- first mob spawns wake on SiteReady) and t 38-41 (region completion runs carveInteriors' FillBlocks).
	task.spawn(function()
		local map = workspace:WaitForChild("Map_Overworld", 30)
		if not map then return end
		map.AttributeChanged:Connect(function(name)
			if name:sub(1, 7) == "Carved_" or name:sub(1, 19) == "RegionReadySeconds_" or name:sub(1, 10) == "SiteReady_"
				or name == "AltarsReadySeconds" or name == "GladeReadySeconds" or name == "AllReadySeconds" then
				mark("map " .. name)
			end
		end)
	end)
end

local function startProbe()
	wrap(C, "Cue", "Cue", function(ms, kind, _source, payload)
		local phase = S.phases[S.phase]
		if phase ~= "bossSetup" and phase ~= "boss" then return end
		local what = if type(payload) == "table" then (payload.move or payload.name or payload.boss or payload.class) else nil
		local entry = { t = math.round(now() * 100) / 100, kind = kind, what = what, ms = math.round(ms * 10) / 10 }
		S.lastCue = entry
		if #probe.cues < 600 then table.insert(probe.cues, entry) end
	end)
	wrap(C, "SpawnEnemy", "SpawnEnemy")
	wrap(C, "DespawnEnemy", "DespawnEnemy")
	wrap(C, "Teleport", "Teleport")
	wrap(AI, "SpawnBoss", "SpawnBoss")
	wrap(AI, "DespawnBoss", "DespawnBoss")
end
local function stopProbe()
	for _, w in probe.wrapped do w.tbl[w.name] = w.orig end
	table.clear(probe.wrapped)
end

local controlled, done = {}, {}
event.OnServerEvent:Connect(function(player, op, data)
	if op == "Mark" then
		if data == "control" and not controlled[player.UserId] then
			controlled[player.UserId] = now()
			mark("client control", { user = player.UserId })
		end
	elseif op == "RouteDone" then
		done[player.UserId] = data or true
	elseif op == "Report" then
		S.clients[tostring(player.UserId)] = data
	end
end)

local function playersList()
	local list = Players:GetPlayers()
	table.sort(list, function(a, b) return a.UserId < b.UserId end)
	return list
end

local function travel(points, label)
	local list = playersList()
	local first = points[1]
	local second = points[2]
	local dir = Vector3.new(second[1] - first[1], 0, second[2] - first[2]).Unit
	local side = Vector3.new(-dir.Z, 0, dir.X)
	setPhase(label .. "Setup")
	for i, p in list do
		local e = C.GetEntity(p.UserId)
		if e then
			e.Fighter.KOProtected = true
			local at = Vector3.new(first[1], 0, first[2]) + side * ((i - 1) * 12)
			local hit = workspace:Raycast(at + Vector3.new(0, 2000, 0), Vector3.new(0, -4000, 0))
			local y = if hit then hit.Position.Y + TRAVEL.height else 700
			C.Teleport(p.UserId, CFrame.lookAt(Vector3.new(at.X, y, at.Z), Vector3.new(at.X, y, at.Z) + dir))
		end
	end
	task.wait(TRAVEL.settle)
	if label == "travelCold" then gate(label, GLIDE_GATE) end -- held in the setup phase, outside the glide's frames
	table.clear(done)
	setPhase(label)
	local length = 0
	for i = 2, #points do
		length += (Vector3.new(points[i][1], 0, points[i][2]) - Vector3.new(points[i - 1][1], 0, points[i - 1][2])).Magnitude
	end
	for i, p in list do
		event:FireClient(p, "Route", { points = points, speed = TRAVEL.speed, height = TRAVEL.height, lane = (i - 1) * 12 })
	end
	local finished = untilTrue(function()
		for _, p in list do if not done[p.UserId] then return false end end
		return true
	end, length / TRAVEL.speed + 90)
	mark(label .. " done", { finished = finished, length = math.round(length), clients = done })
end

local function fight()
	local Overworld = require(RS.AsurasPath.Shared.Overworld)
	local court = Overworld.Courts.AzureWyrm
	local door = court.Gate -- not `gate`: that name is the harness's hold-point function (item 12 crash)
	local list = playersList()
	local function wyrm()
		for _, e in C.Entities() do
			if e.Kind == "Enemy" and e.Model and e.Model:GetAttribute("AsuraEncounter") == "AzureWyrm" and e.Fighter.State ~= "KO" then return e end
		end
		return nil
	end
	setPhase("bossSetup")
	gate("arrival", GATE)
	profileStart("arrival")
	task.delay(ARRIVAL_PROFILE, profileStop, "arrival")
	local saved = {}
	for i, p in list do
		local s = World.GetSession(p.UserId)
		if s then
			saved[p.UserId] = s.Bosses.GrandmasterShen
			s.Bosses.GrandmasterShen = true -- the court opens only after Shen; restored below, this live session only
		end
		local e = C.GetEntity(p.UserId)
		if e then e.Fighter.KOProtected = true end
		C.Teleport(p.UserId, CFrame.new(door.Outside.X + (if i == 1 then -4 else 4), court.Floor + 3, door.Placement.Z + 12))
	end
	local awaiting = untilTrue(function() return wyrm() ~= nil end, 45)
	mark("wyrm present", { present = awaiting })
	task.wait(8) -- the court and the storm stream in around the landing before the gate opens
	local opened = {}
	for _, p in list do
		local okI, a, b = pcall(function() return C.GetHooks().Interact(p.UserId) end)
		opened[p.Name] = tostring(okI) .. " " .. tostring(a) .. " " .. tostring(b)
	end
	local sealed = untilTrue(function()
		for _, p in list do if not World.IsInBossFight(p.UserId) then return false end end
		return true
	end, 15)
	mark("court gate", { sealed = sealed, opened = opened })
	setPhase("boss")
	if PROFILE then
		task.spawn(function()
			untilTrue(function() return profiling == nil end, 12) -- the arrival capture may still be collecting
			profileStart("fight")
		end)
	end
	local t0 = os.clock()
	local beat = 0
	while os.clock() - t0 < FIGHT_SECONDS do
		beat += 1
		local w = wyrm()
		for _, p in list do
			local e = C.GetEntity(p.UserId)
			if e then
				e.Fighter.ActiveHP = e.Fighter.MaxHP
				-- a three-swing string then a short rest, every player, toward Skarn
				if w and beat % 4 ~= 0 then
					local d = (w.Root.Position - e.Root.Position) * Vector3.new(1, 0, 1)
					if d.Magnitude > 0.1 then d = d.Unit end
					pcall(C.PushIntent, p.UserId, "Light", nil, d.X, d.Z)
				end
			end
		end
		task.wait(0.35)
	end
	mark("fight window over", { seconds = math.round(os.clock() - t0), inFight = World.IsInBossFight(list[1].UserId) })
	profileStop("fight")
	setPhase("bossDone")
	pcall(function() AI.DespawnBoss("AzureWyrm") end)
	for _, p in list do
		local s = World.GetSession(p.UserId)
		if s then s.Bosses.GrandmasterShen = saved[p.UserId] end
	end
end

local status = "running"
task.spawn(function()
	local ok, err = xpcall(function()
		assert(untilTrue(function() return #Players:GetPlayers() >= WANT end, 600), "players never joined")
		mark("players joined", { count = #Players:GetPlayers() })
		assert(untilTrue(function() return workspace:GetAttribute("AsuraReady") == true end, 600), "AsuraReady never set")
		mark("AsuraReady")
		S.boot = bootLine()
		mark("boot line", { text = S.boot })
		assert(untilTrue(services, 60), "services")
		startProbe()
		if ROUTES.entry then
			setPhase("join")
			-- every client reports control once its veil lifts; the title waits for a press, so allow a long while
			untilTrue(function()
				for _, p in Players:GetPlayers() do if not controlled[p.UserId] then return false end end
				return true
			end, 900)
			setPhase("settle")
			task.wait(30)
		end
		setPhase("generation")
		local siteWait = game:GetService("ServerScriptService"):FindFirstChild("QA_SiteWait")
		if RS:GetAttribute("PerfQA_Wait") == "site" and siteWait and ROUTES.boss and not ROUTES.travel then
			-- Only the Wyrm court's region (tools/qa/SiteWait.luau): the all-tiles wait outlasted two-player runs on this PC.
			-- Then back to the gateway altar, so the court teleport is the same long arrival as in the single-client runs.
			local Overworld = require(RS.AsurasPath.Shared.Overworld)
			local court = Overworld.Courts.AzureWyrm
			local r = require(siteWait :: ModuleScript).hold({ players = playersList(), area = Overworld.ReservedArenas.AzureWyrm.Region,
				site = CFrame.new(court.Gate.Outside.X, court.Floor + 3, court.Gate.Placement.Z + 12), timeout = 1200 })
			mark("site ground ready", r)
			local s = Overworld.Altars[Overworld.Gateway].Spawn
			for i, p in playersList() do
				C.Teleport(p.UserId, CFrame.new(s.X + (if i == 1 then -3 else 3), s.Y, s.Z) * CFrame.Angles(0, math.rad(s.Yaw), 0))
			end
			task.wait(5)
		else
			local gen = untilTrue(function() local g = OW.Stats(); return g.Total ~= nil and g.Done >= g.Total end, 1200)
			local okG, g = pcall(OW.Stats)
			mark("generation finished", { done = gen, stats = if okG then g else nil })
		end
		-- PerfQA_Delay: extra seconds before the routes, so a run without the entry route still starts them after the
		-- background builds (blockout, landmarks) have finished, as a run with the entry route does
		local delay = RS:GetAttribute("PerfQA_Delay")
		if type(delay) == "number" and delay > 0 then
			setPhase("delay")
			if PROFILE and delay >= 30 then
				-- the control capture: 10 s of the settled world, the steady Lua cost to subtract from the others
				task.wait(delay - 15)
				profileStart("control")
				task.wait(10)
				profileStop("control")
				task.wait(5)
			else
				task.wait(delay)
			end
		end
		-- a long generation can outlast a body: wait until every player stands again
		untilTrue(function()
			for _, p in Players:GetPlayers() do if C.GetEntity(p.UserId) == nil then return false end end
			return true
		end, 60)
		if ROUTES.travel then
			travel(TRAVEL.points, "travelCold")
			local back = table.clone(TRAVEL.points)
			for i = 1, math.floor(#back / 2) do back[i], back[#back + 1 - i] = back[#back + 1 - i], back[i] end
			travel(back, "travelWarm")
		end
		if ROUTES.boss then fight() end
		setPhase("end")
		event:FireAllClients("Report", WANT >= 2) -- two clients: they send their rows too, since EndTest closes them
		untilTrue(function()
			for _, p in Players:GetPlayers() do if S.clients[tostring(p.UserId)] == nil then return false end end
			return true
		end, 20)
	end, debug.traceback)
	stopProbe()
	status = if ok then "done" else "error"
	if not ok then
		table.insert(S.errors, tostring(err))
		warn("[PerfQA] harness stopped: " .. tostring(err))
	end
	mark("harness " .. status)
	if WANT >= 2 then
		-- StudioTestService:ExecuteMultiplayerTestAsync in the edit session returns this JSON
		task.wait(1)
		pcall(function() game:GetService("StudioTestService"):EndTest(_G.PerfQA.result()) end)
	end
end)

-- Percentiles over one phase's server frames.
local function summarize(values)
	table.sort(values)
	local n = #values
	if n == 0 then return { n = 0 } end
	local total, over50, over100 = 0, 0, 0
	for _, v in values do
		total += v
		if v > 50 then over50 += 1 end
		if v > 100 then over100 += 1 end
	end
	local function q(p) return math.round(values[math.clamp(math.ceil(n * p), 1, n)] * 100) / 100 end
	return { n = n, mean = math.round(total / n * 100) / 100, p50 = q(0.5), p95 = q(0.95), p99 = q(0.99), max = q(1),
		over50 = over50, over100 = over100 }
end

_G.PerfQA = {
	state = function()
		return Http:JSONEncode({ status = status, phase = S.phases[S.phase], t = math.round(now()), marks = #S.marks,
			controlled = controlled, clients = (function() local k = {} for id in S.clients do table.insert(k, id) end return k end)(),
			errors = S.errors, boot = S.boot, log = { warnings = S.log.warnings, errors = S.log.errors } })
	end,
	result = function()
		local byPhase = {}
		for i = 1, S.n do
			local name = S.phases[S.hbPhase[i]]
			byPhase[name] = byPhase[name] or {}
			table.insert(byPhase[name], S.hb[i])
		end
		local heartbeat = {}
		for name, values in byPhase do heartbeat[name] = summarize(values) end
		return Http:JSONEncode({ kind = "Seeded Studio diagnostic: lag baseline, server half", players = WANT, status = status,
			heartbeat = heartbeat, marks = S.marks, spikes = S.spikes, errors = S.errors, clients = S.clients, boot = S.boot, log = S.log,
			probe = { cues = probe.cues, calls = probe.calls }, profiles = profiles })
	end,
	seconds = function(from, to)
		local rows = {}
		for _, row in S.secs do
			if row.t >= (from or 0) and row.t <= (to or math.huge) then table.insert(rows, row) end
		end
		return Http:JSONEncode(rows)
	end,
}
-- Studio's command bar and the MCP run in their own Lua VM and see another _G, so the harness also answers through a
-- BindableFunction: ServerScriptService.PerfQA.PerfQACall:Invoke("state" | "result" | "seconds", from, to).
local call = Instance.new("BindableFunction")
call.Name = "PerfQACall"
call.OnInvoke = function(op, a, b) return _G.PerfQA[op](a, b) end
call.Parent = script
mark("server harness up", { players = WANT })

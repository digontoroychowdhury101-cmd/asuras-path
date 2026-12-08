--!nonstrict
-- Lune: source checks for the Studio lag harness and its capture tools (perf-lag, 8 Dec 2026). The harness only runs in
-- Studio, so this checks that each file compiles and that the parts the queue 5d and two-player run sheets rely on are
-- wired as described: the glide gate holds in the setup phase, before the glide's frames; the server's boot line and
-- its warnings and errors travel in state() and result(), so a two-player run whose console closes with EndTest still
-- reports them; the MicroProfiler trap stops itself; and the two-player launcher keeps EndTest's JSON.
-- Run: lune run tools/test_perfqa_harness.luau (verify_all runs it through tools/lune_compat.py --all).
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
-- luau.load compiles without running (Lune, and lune_compat's loadstring); a syntax error raises or returns nil
local function compiles(path)
	local ok, fn = pcall(luau.load, fs.readFile(path), { debugName = path })
	return ok and type(fn) == "function"
end
local function at(text, needle) return text:find(needle, 1, true) end

local harness = fs.readFile("tools/qa/PerfQA.server.luau")
check("PerfQA.server compiles", compiles("tools/qa/PerfQA.server.luau"))
check("the glide gate is its own attribute", at(harness, 'local GLIDE_GATE = RS:GetAttribute("PerfQA_GlideGate") == true') ~= nil)
check("gate holds only when its switch is on", at(harness, "local function gate(label, enabled)\n\tif not enabled then return end") ~= nil)
check("the arrival gate still follows PerfQA_Gate", at(harness, 'gate("arrival", GATE)') ~= nil)
check("no gate call is left without its switch", select(2, harness:gsub("gate%(\"[%a]+\"%)", "")) == 0)

local travel = harness:match("local function travel%(points, label%)(.-)\nend\n")
check("travel found", travel ~= nil)
if travel then
	local settle = at(travel, "task.wait(TRAVEL.settle)")
	local hold = at(travel, 'if label == "travelCold" then gate(label, GLIDE_GATE) end')
	local glide = at(travel, "setPhase(label)\n")
	check("the glide gate holds after the settle", settle ~= nil and hold ~= nil and settle < hold)
	check("the glide gate holds before the glide's phase starts", hold ~= nil and glide ~= nil and hold < glide)
	check("only the cold glide is held", select(2, travel:gsub("gate%(", "")) == 1)
end

local ready = at(harness, 'mark("AsuraReady")')
local boot = at(harness, "S.boot = bootLine()")
check("the boot line is read once AsuraReady is marked", ready ~= nil and boot ~= nil and ready < boot)
check("the boot line comes from the log history", at(harness, 'GetLogHistory()') ~= nil
	and at(harness, 'string.find(entry.message, "[Asura] Boot", 1, true)') ~= nil)
check("state() carries the boot line and the log counts",
	at(harness, "boot = S.boot, log = { warnings = S.log.warnings, errors = S.log.errors } })") ~= nil)
check("result() carries the boot line and the kept log", at(harness, "clients = S.clients, boot = S.boot, log = S.log,") ~= nil)
check("only warnings and errors are counted", at(harness, "if kind == Enum.MessageType.MessageWarning then") ~= nil
	and at(harness, "elseif kind == Enum.MessageType.MessageError then") ~= nil)
check("the kept log is capped", at(harness, "if #S.log.kept < LOG_KEEP then") ~= nil)
check("S exists before the log handler uses it", (at(harness, "local S = {") or math.huge) < (at(harness, "S.log = {") or 0))
check("EndTest still ends a two-player run with the result", at(harness, 'EndTest(_G.PerfQA.result())') ~= nil)

local trap = fs.readFile("tools/qa/MicroTrap.luau")
check("MicroTrap compiles", compiles("tools/qa/MicroTrap.luau"))
check("the trap keeps the most frames the MicroProfiler allows", at(trap, "SetFrameLimit(256)") ~= nil)
check("the trap stops after its window", at(trap, 'stop("window")') ~= nil)
check("the trap stops once it has KEEP catches", at(trap, 'if #trap.caught >= KEEP then stop("kept " .. KEEP) end') ~= nil)
check("a re-armed trap drops the old connection", at(trap, "if old and old.conn then old.conn:Disconnect() end") ~= nil)
check("a failed copy is recorded, not raised", at(trap, "pcall(function() return LibMP.Control:CaptureToBufferSync() end)") ~= nil)
-- queue 5d: the first step after arming carries the profiler's start-up (482 ms) and must neither catch nor count
check("the trap skips its own arming steps", at(trap, "if t < ARM_SETTLE or dt < SPIKE") ~= nil
	and at(trap, "if t >= ARM_SETTLE and dt > trap.worst then") ~= nil)

local report = fs.readFile("tools/qa/MicroTrapReport.luau")
check("MicroTrapReport compiles", compiles("tools/qa/MicroTrapReport.luau"))
check("the report disposes each session", select(2, report:gsub("session:Dispose%(%)", "")) >= 2)
check("the report disposes its iterator", at(report, "iter:Dispose()") ~= nil)
check("the report reads CPU ticks only", at(report, "SkipGpuThreads = true") ~= nil and at(report, "TickToMsCpu") ~= nil)
check("the report names the frame by both ids", at(report, "FrameAbsoluteId") ~= nil)
-- an Edit dry run picked a frame with no start in the copy, read as 1,065,980 ms
check("the report skips frames with no start or an impossible length", at(report, "d.TickStartCpu > 0 and frameMs >= 0 and frameMs < 60000") ~= nil)

-- Altar travel as a player presses it (orchestrator, 8 Dec): no save path, and nothing unless the store is Studio's mock.
local altarQA = fs.readFile("tools/qa/AltarTravelQA.luau")
check("AltarTravelQA compiles", compiles("tools/qa/AltarTravelQA.luau"))
check("AltarTravelQA refuses outside Studio", at(altarQA, 'if not Run:IsStudio() then return "refused: not Studio" end') ~= nil)
check("AltarTravelQA does nothing unless the profile store is the in-memory one",
	at(altarQA, "if Persistence.IsMock ~= true then") ~= nil
		and (at(altarQA, "if Persistence.IsMock ~= true then") or math.huge) < (at(altarQA, "local call = Instance.new") or 0))
check("AltarTravelQA calls no save path", at(altarQA, "ActivateAltar(") == nil and at(altarQA, "UpdateAsync") == nil
	and at(altarQA, "DataStoreService") == nil and at(altarQA, 'WaitForChild("ProfileStore")') == nil
	and at(altarQA, 'WaitForChild("DataService")') == nil)

local launcher = fs.readFile("tools/qa/perfqa_multiplayer.py")
check("the launcher keeps ok and the result", at(launcher, "entry.ok = ok") ~= nil and at(launcher, "entry.result = result") ~= nil)
check("the launcher marks the end", at(launcher, "entry.finished = os.time()") ~= nil)
check("the launcher refuses a second launch while one runs", at(launcher, "busy: a launch is still running") ~= nil)
check("fetch reads under the MCP's cut", at(launcher, "CHUNK = 7000") ~= nil)

-- 5e-1 follow-ups: the build probe and spike entity counts in the harness, and the boot spawn pacing they check.
check("the C forward declaration comes before the Heartbeat reads it",
	(at(harness, "local C, AI, OW, World") or math.huge) < (at(harness, "Run.Heartbeat:Connect") or 0))
check("spike rows carry the entity count", at(harness, "entities = if okE and perf then perf.entities else nil") ~= nil)
check("the build probe marks the overworld's readiness and carve flags", at(harness, 'mark("map " .. name)') ~= nil
	and at(harness, 'name:sub(1, 7) == "Carved_"') ~= nil and at(harness, 'name:sub(1, 10) == "SiteReady_"') ~= nil)
local worldService = fs.readFile("src/server/Services/WorldService.luau")
local populate = at(worldService, "populate regions off the startup path")
-- The call and the yield must be adjacent lines (whitespace only between them), inside the populate block.
local spawnCall = populate and string.find(worldService, "AI%.SpawnMob%(entry%.Id%)%s*\n%s*task%.wait%(%)", populate)
local blockEnd = populate and string.find(worldService, "end)", populate, true)
check("the boot populate loop yields right after every mob spawn", spawnCall ~= nil and blockEnd ~= nil and spawnCall < blockEnd)

-- 5e-2 tools: the joint upgrade's cost per rig, and the carve replay (orchestrator, 8 Dec 15:55).
local joint = fs.readFile("tools/qa/JointCostProbe.luau")
check("JointCostProbe compiles", compiles("tools/qa/JointCostProbe.luau"))
check("JointCostProbe refuses outside Studio", at(joint, 'if not Run:IsStudio() then return "refused: not Studio" end') ~= nil)
check("JointCostProbe strips scripts, tags and attributes from every clone", at(joint, 'if d:IsA("LuaSourceContainer") then') ~= nil
	and at(joint, "CollectionService:RemoveTag(d, tag)") ~= nil and at(joint, "clone:SetAttribute(name, nil)") ~= nil)
check("JointCostProbe strips before the clone enters the workspace",
	(at(joint, "strip(clone)") or math.huge) < (at(joint, "clone.Parent = folder") or 0))
check("JointCostProbe destroys its rigs and pad", at(joint, "rigs:Destroy()") ~= nil and at(joint, "folder:Destroy()") ~= nil)
check("JointCostProbe saves nothing", at(joint, "DataStoreService") == nil and at(joint, "SavePlace") == nil)
local carve = fs.readFile("tools/qa/CarveReplay.luau")
check("CarveReplay compiles", compiles("tools/qa/CarveReplay.luau"))
check("CarveReplay refuses outside Studio", at(carve, 'if not Run:IsStudio() then return "refused: not Studio" end') ~= nil)
-- The replay writes what carveInteriors writes: the same box frame and material, then one frame's wait.
local overworld = fs.readFile("src/server/Services/OverworldService.luau")
local boxFrame = "CFrame.new(b.Center[1], b.Center[2], b.Center[3]) * CFrame.Angles(0, math.rad(b.Yaw), 0)"
check("carveInteriors still builds the box frame the replay copies", at(overworld, boxFrame) ~= nil and at(carve, boxFrame) ~= nil)
check("carveInteriors still writes one box a frame", string.find(overworld,
	"Workspace%.Terrain:FillBlock%(cf, size, %(Enum%.Material :: any%)%[b%.Material%]%)\n.-task%.wait%(%)") ~= nil)
check("the replay writes one box a frame", string.find(carve,
	"workspace%.Terrain:FillBlock%(cf, size, %(Enum%.Material :: any%)%[b%.Material%]%)\n.-task%.wait%(%)") ~= nil)
check("the replay waits for the whole overworld first", at(carve, 'map:GetAttribute("AllReadySeconds")') ~= nil)

-- The root pace probe (19:11 boss brief): both sides stamped in server time, nothing saved, Studio only.
local pace = fs.readFile("tools/qa/RootPaceProbe.luau")
check("RootPaceProbe compiles", compiles("tools/qa/RootPaceProbe.luau"))
check("RootPaceProbe refuses outside Studio", at(pace, 'if not Run:IsStudio() then return "refused: not Studio" end') ~= nil)
check("RootPaceProbe stamps both sides in server time",
	select(2, string.gsub(pace, "workspace:GetServerTimeNow%(%) %* 1000", "")) >= 2)
check("RootPaceProbe's client role returns before the server's BindableFunction",
	(at(pace, "if Run:IsClient() then") or math.huge) < (at(pace, 'call.Name = "Call"') or 0))
check("RootPaceProbe saves nothing", at(pace, "DataStoreService") == nil and at(pace, "SavePlace") == nil)

print(string.format("test_perfqa_harness: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_perfqa_harness failed") end

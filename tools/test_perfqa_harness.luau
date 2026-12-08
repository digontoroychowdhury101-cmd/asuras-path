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

local report = fs.readFile("tools/qa/MicroTrapReport.luau")
check("MicroTrapReport compiles", compiles("tools/qa/MicroTrapReport.luau"))
check("the report disposes each session", select(2, report:gsub("session:Dispose%(%)", "")) >= 2)
check("the report disposes its iterator", at(report, "iter:Dispose()") ~= nil)
check("the report reads CPU ticks only", at(report, "SkipGpuThreads = true") ~= nil and at(report, "TickToMsCpu") ~= nil)
check("the report names the frame by both ids", at(report, "FrameAbsoluteId") ~= nil)

local launcher = fs.readFile("tools/qa/perfqa_multiplayer.py")
check("the launcher keeps ok and the result", at(launcher, "entry.ok = ok") ~= nil and at(launcher, "entry.result = result") ~= nil)
check("the launcher marks the end", at(launcher, "entry.finished = os.time()") ~= nil)
check("the launcher refuses a second launch while one runs", at(launcher, "busy: a launch is still running") ~= nil)
check("fetch reads under the MCP's cut", at(launcher, "CHUNK = 7000") ~= nil)

print(string.format("test_perfqa_harness: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_perfqa_harness failed") end

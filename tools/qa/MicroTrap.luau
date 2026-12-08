--!nonstrict
-- Studio QA (lag pass, 8 Dec 2026): a MicroProfiler spike trap, armed from the MCP. Unmapped; never injected or saved.
-- Run it with execute_luau (datamodel Server) in a single-client Play, for instance while PerfQA holds at
-- PerfQA_Waiting = "travelCold" (PerfQA_GlideGate). It turns the MicroProfiler on with the most frames it keeps (256,
-- about 4 s at 60 Hz) and watches the server's Heartbeat. When one step takes SPIKE seconds or more, it waits AFTER
-- seconds and copies the MicroProfiler's frames into a buffer, so the stall frame and its neighbours are kept with every
-- thread: engine work (terrain, physics, streaming, garbage collection) as well as Lua, which ScriptProfiler cannot
-- show. It keeps at most KEEP catches and stops after WINDOW seconds. Read the catches with MicroTrapReport.luau.
-- Why: queue 5c's 479 ms server stall mid cold glide came with Studio using about 4.7 cores and few page-ins, which
-- points away from game Lua (outputs/perf/2026-12/BASELINE.md, section 7).
-- Evidence type: Studio single-client diagnostic. Studio's own frames and this PC's load are in every number.
local LibMP = require("@rbx/LibMP") -- the MCP and command-bar shortcut; a game script cannot require it this way
local Run = game:GetService("RunService")

local SPIKE = _G.MicroTrapSpike or 0.25 -- seconds: one Heartbeat step this long is a catch (set lower for a dry run)
local AFTER = 0.5 -- seconds to keep running after the spike, so the frames after it are in the copy too
local QUIET = 3 -- seconds after a copy in which no new catch starts (the copy itself can cost a long step)
local KEEP = 3
local WINDOW = 150 -- seconds; the cold glide is about 50 s after its 10 s settle
local ARM_SETTLE = 1 -- seconds after arming in which no catch starts

local old = _G.MicroTrap
if old and old.conn then old.conn:Disconnect() end

if not LibMP.Control:IsBackendReady() then return "LibMP backend not ready" end
LibMP.Control:SetFrameLimit(256)
LibMP.Control:EnableProfiler(true)
LibMP.Control:EnableCapture(true)

local trap = { armed = os.clock(), armedServer = workspace:GetServerTimeNow(), caught = {}, worst = 0, steps = 0,
	busy = false, quietUntil = 0, stopped = nil }
_G.MicroTrap = trap

local function stop(reason)
	if trap.conn then trap.conn:Disconnect() end
	trap.conn = nil
	trap.stopped = trap.stopped or reason
end

trap.conn = Run.Heartbeat:Connect(function(dt)
	local t = os.clock() - trap.armed
	trap.steps += 1
	if t >= ARM_SETTLE and dt > trap.worst then trap.worst = dt end
	if t > WINDOW then
		stop("window")
		return
	end
	-- the first second's steps include turning the profiler on (queue 5d caught its own 482 ms arming step), so skip them
	if t < ARM_SETTLE or dt < SPIKE or trap.busy or os.clock() < trap.quietUntil or #trap.caught >= KEEP then return end
	trap.busy = true
	local at, server = t, workspace:GetServerTimeNow()
	task.delay(AFTER, function()
		local ok, buf = pcall(function() return LibMP.Control:CaptureToBufferSync() end)
		table.insert(trap.caught, { dt = dt, at = at, server = server, buf = if ok then buf else nil,
			err = if ok then nil else tostring(buf) })
		trap.quietUntil = os.clock() + QUIET
		trap.busy = false
		if #trap.caught >= KEEP then stop("kept " .. KEEP) end
	end)
end)

return string.format("armed at server %.1f: spike %.2f s, keep %d, window %d s", trap.armedServer, SPIKE, KEEP, WINDOW)

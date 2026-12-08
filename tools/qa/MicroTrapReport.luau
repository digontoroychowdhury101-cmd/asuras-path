--!nonstrict
-- Studio QA (lag pass, 8 Dec 2026): reads the catches of MicroTrap.luau. Run with execute_luau (datamodel Server) in
-- the same Play session, while the trap runs or after it stops. Returns plain text, kept under the MCP's ~8 KB cut:
-- per catch, the Heartbeat step that set it off, the longest CPU frame in the copy (with its regular and absolute ids,
-- so the frame can be found in the MicroProfiler UI), the frames either side, and the scopes that ran longest inside
-- that frame on any thread, to depth MAX_DEPTH, summed per thread and timer. Inclusive times: a parent's time holds
-- its children's, and work on several threads adds up past the frame's wall time.
-- Evidence type: Studio single-client diagnostic.
local LibMP = require("@rbx/LibMP")

local TOP = 18
local MAX_DEPTH = 3

local trap = _G.MicroTrap
if trap == nil then return "no trap: run MicroTrap.luau first" end
local lines = { string.format("trap: %s, %d steps, worst step %.0f ms, %d caught", trap.stopped or "running",
	trap.steps, trap.worst * 1000, #trap.caught) }

local function ms(ticks, tickToMs) return ticks * tickToMs end

for i, c in trap.caught do
	table.insert(lines, string.format("catch %d: step %.0f ms at trap t %.1f (server %.1f)", i, c.dt * 1000, c.at, c.server))
	if c.buf == nil then
		table.insert(lines, "  no copy: " .. tostring(c.err))
		continue
	end
	local session = LibMP.Session.OpenFromBuffer(c.buf)
	if session == nil or not session:IsValid() then
		table.insert(lines, "  copy did not open")
		continue
	end
	local tickToMs = session:FetchGlobalDesc().TickToMsCpu
	local lo, hi = session:GetFrameIdMin(), session:GetFrameIdMax()
	local worstId, worstMs = 0, -1
	for f = lo, hi do
		local d = session:FetchFrameDesc(f)
		local frameMs = ms(d.TickEndCpu - d.TickStartCpu, tickToMs)
		-- a frame with no start or end in the copy reads as minutes long (an Edit dry run gave 1,065,980 ms): skip it
		if d.TickStartCpu > 0 and frameMs >= 0 and frameMs < 60000 and frameMs > worstMs then worstId, worstMs = f, frameMs end
	end
	if worstId == 0 then
		table.insert(lines, "  no frames")
		session:Dispose()
		continue
	end
	local worst = session:FetchFrameDesc(worstId)
	local around = {}
	for f = math.max(lo, worstId - 3), math.min(hi, worstId + 3) do
		local d = session:FetchFrameDesc(f)
		table.insert(around, string.format("%.0f", ms(d.TickEndCpu - d.TickStartCpu, tickToMs)))
	end
	table.insert(lines, string.format("  frames %d..%d; longest %d (absolute %d) %.1f ms; frames around: %s", lo, hi,
		worstId, worst.FrameAbsoluteId, worstMs, table.concat(around, " ")))

	-- Scopes that exit inside the longest frame. One that began in an earlier frame counts in full, so a stall that
	-- straddles a frame boundary still shows whole.
	local sums = {}
	local iter = session:CreateLogIterator()
	iter:Configure({ SkipEvents = true, SkipGpuThreads = true, StartFrameId = worstId, EndFrameId = worstId })
	local state = iter:GetState()
	iter:RewindTo(worstId, worstId)
	while iter:Step() do
		if state:IsExit() and not state:ThreadStackIsUnderflowed() and not state:ThreadStackWasOverflowed() then
			local depth = state:ThreadStackDepth()
			if depth < MAX_DEPTH then
				local el = iter:GetCurrentThreadStackElement(depth)
				if el then
					local key = state:ThreadId() .. ":" .. depth .. ":" .. state:TimerId()
					local row = sums[key]
					if row == nil then
						row = { thread = state:ThreadId(), depth = depth, timer = state:TimerId(), ticks = 0, n = 0 }
						sums[key] = row
					end
					row.ticks += state:Timestamp() - el:EnterTimestamp()
					row.n += 1
				end
			end
		end
	end
	iter:Dispose()
	local rows = {}
	for _, row in sums do table.insert(rows, row) end
	table.sort(rows, function(a, b) return a.ticks > b.ticks end)
	for k = 1, math.min(TOP, #rows) do
		local row = rows[k]
		local thread = session:FetchThreadDesc(row.thread)
		local timer = session:FetchTimerDesc(row.timer)
		if not (thread and thread.IsGpu) then
			table.insert(lines, string.format("  %7.1f ms  x%-3d d%d  %-22s %s", ms(row.ticks, tickToMs), row.n, row.depth,
				string.sub(if thread then thread.ThreadName else "?", 1, 22), if timer then timer.TimerName else "?"))
		end
	end
	local heap = session:FindCounterId("**/Luau/heap")
	if heap and heap ~= 0 then
		local samples = session:FetchCounterSamples(heap)
		for _, s in samples do
			if s.FrameId == worstId then
				table.insert(lines, string.format("  Luau heap counter at that frame: %.0f", s.Value))
			end
		end
	end
	session:Dispose()
end
return table.concat(lines, "\n")

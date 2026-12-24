-- MicroProfiler capture across the approach, Client context. _G.MP_Mode = "start" | "dump".
-- start: snapshot every 2 s, keep only snapshots holding a new frame over _G.MP_Over ms (100). dump: per long frame, the scopes that ate it.
local L = require("@rbx/LibMP")
if _G.MP_Mode == "start" then
	-- snc2: default buffers held only 20-34 frames (~0.5 s), so 2 s polls saw a quarter of the time; raise the target and poll every 1 s
	pcall(function() L.Control:SetMemTargetMB(128) end)
	L.Control:SetFrameLimit(256); L.Control:EnableProfiler(true); L.Control:EnableCapture(true)
	local M = { long = {}, seen = {}, caps = {}, run = true }
	_G.MP = M
	task.spawn(function()
		while M.run do
			task.wait(1)
			local t0, now = os.clock(), DateTime.now().UnixTimestampMillis
			local mx, lo, hi = 0, 0, -1
			local s = L.Session.OpenFromBuffer(L.Control:CaptureToBufferSync())
			if s then
				local k = s:FetchGlobalDesc().TickToMsCpu
				lo, hi = s:GetFrameIdMin(), s:GetFrameIdMax()
				local lastEnd = s:FetchFrameDesc(hi).TickEndCpu
				local hit = false
				for f = lo, hi do
					local d = s:FetchFrameDesc(f)
					-- start to next start, so a stall between a frame's end and the next frame's start still counts
					local nxt = if f < hi then s:FetchFrameDesc(f + 1).TickStartCpu else d.TickEndCpu
					local ms = (math.max(nxt, d.TickEndCpu) - d.TickStartCpu) * k
					mx = math.max(mx, ms)
					if ms > (_G.MP_Over or 100) and not M.seen[d.FrameAbsoluteId] then
						M.seen[d.FrameAbsoluteId] = true
						hit = true
						table.insert(M.long, { s = s, f = f, lo = lo, abs = d.FrameAbsoluteId, ms = ms, utc = now - (lastEnd - d.TickStartCpu) * k })
					end
				end
				if not hit then s:Dispose() end
			end
			table.insert(M.caps, string.format("%d:%.0fms/max%.0f/n%d", now % 100000, (os.clock() - t0) * 1000, mx, hi - lo + 1))
		end
	end)
	return "MP_ON " .. tostring(L.Control:IsBackendReady())
end
local M = _G.MP
M.run = false
local out = { "MP captures (utc%100000:cost) " .. table.concat(M.caps, " ") }
for _, e in M.long do
	local s = e.s
	local k = s:FetchGlobalDesc().TickToMsCpu
	local iter = s:CreateLogIterator()
	iter:Configure({ SkipGpuThreads = true, SkipEvents = true, EmitThreadFrameEnd = true })
	local st = iter:GetState()
	local acc = {}
	local function add(th, tm, depth, a, b)
		local key = th .. "|" .. tm .. "|" .. depth
		acc[key] = (acc[key] or 0) + (b - a) * k
	end
	iter:RewindTo(math.max(e.lo, e.f - 1), e.f)
	while iter:Step() do
		if st:FrameId() == e.f then
			if st:IsThreadFrameEnd() then
				local ts, n = st:Timestamp(), st:ThreadStackDepth()
				for dpt = n - 1, 0, -1 do
					local el = iter:GetCurrentThreadStackElement(dpt)
					if el then add(st:ThreadId(), el:EnterTimerId(), dpt, el:EnterTimestampFrameLocal(), ts) end
				end
			elseif st:IsExit() and not st:ThreadStackWasOverflowed() then
				local dpt = st:ThreadStackDepth()
				local a
				if not st:ThreadStackIsUnderflowed() then
					a = iter:GetCurrentThreadStackElement(dpt):EnterTimestampFrameLocal()
				else
					a = s:FetchFrameDesc(e.f).TickStartCpu
				end
				add(st:ThreadId(), st:TimerId(), dpt, a, st:Timestamp())
			end
		end
	end
	local rows = {}
	for key, ms in acc do
		if ms >= 5 then
			local th, tm, dpt = string.match(key, "^(%d+)|(%d+)|(%d+)$")
			table.insert(rows, { ms = ms, txt = string.format("%s>%s@%s %.0f", s:FetchThreadDesc(tonumber(th)).ThreadName, s:FetchTimerDesc(tonumber(tm)).TimerName, dpt, ms) })
		end
	end
	table.sort(rows, function(a, b) return a.ms > b.ms end)
	local top = {}
	for i = 1, math.min(18, #rows) do top[i] = rows[i].txt end
	table.insert(out, string.format("MPF frame %d abs %d utc%%100000 %d %.0fms: %s", e.f, e.abs, e.utc % 100000, e.ms, table.concat(top, "; ")))
end
for _, e in M.long do pcall(function() e.s:Dispose() end) end
return table.concat(out, "\n")

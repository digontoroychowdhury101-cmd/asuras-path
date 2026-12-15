--!nonstrict
-- src/client/Controllers/GaitVelocity.luau, the boss gait's speed estimate, against root positions that replicate in steps.
-- First it shows the fault: the per-frame estimate BossAnimations.syncGait used until 11 Dec 2026 (copied below as
-- `legacy`) collapses toward zero when positions arrive every 0.11 s at Drust's 9.75 studs/s, or every 0.06 or 0.11 s at
-- his chase speed of 18: each arrival frame reads over the 60 studs/s teleport limit and is dropped, and the still frames
-- between drag the estimate down, so his gait clip faded out and his paws glided. Then the windowed estimate: within 10%
-- of the true speed for stepped, jittered and smooth feeds, a real teleport ignored, a stop seen within about 0.2 s,
-- flight (160 studs/s gate), climb speed and yaw rate measured on the same footing.
-- Run from the project root: python3 tools/lune_compat.py tools/test_gait_velocity.luau (also in --all)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox") :: any
local Vector3 = roblox.Vector3

local Gait = luau.load(fs.readFile("src/client/Controllers/GaitVelocity.luau"),
	{ debugName = "GaitVelocity", environment = setmetatable({ Vector3 = Vector3 }, { __index = getfenv() }) })()

local passed, failed = 0, 0
local function check(name: string, ok: boolean)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name) end
end

-- BossAnimations.syncGait lines 188-205 before the fix, verbatim in effect.
local function legacy(gait, clock, at, yaw, limit)
	local dt = clock - (gait.At or clock)
	if gait.Last and dt > 0 then
		local raw = (at - gait.Last) / dt
		local v = Vector3.new(raw.X, 0, raw.Z)
		if v.Magnitude < limit then
			local k = math.clamp(dt * 12, 0, 1)
			gait.Velocity = gait.Velocity:Lerp(v, k)
			gait.Vy = (gait.Vy or 0) + (raw.Y - (gait.Vy or 0)) * k
		end
	end
	gait.Last, gait.At = at, clock
	if gait.Yaw and dt > 0 then
		local turned = (yaw - gait.Yaw + math.pi) % (2 * math.pi) - math.pi
		gait.YawRate = (gait.YawRate or 0) + (turned / dt - (gait.YawRate or 0)) * math.clamp(dt * 12, 0, 1)
	end
	gait.Yaw = yaw
end

-- A deterministic jitter in [-1, 1].
local seed = 12345
local function jitter(): number
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed / 1073741824 - 1
end

-- Runs a feed for `seconds`: the root's true path is path(t) -> (position, yaw); the client sees it only at arrivals
-- every `step` seconds (0: every frame), each interval jittered by `stepJit` of itself, on frames of 1/fps seconds
-- jittered by `frameJit`. estimator(state, clock, at, yaw, limit). Returns the per-frame samples {t, speed, vy, yawRate}.
local function run(o, estimator)
	local fps, step, seconds, limit = o.fps or 60, o.step or 0, o.seconds or 4, o.limit or 60
	local state = { Velocity = Vector3.zero, Rate = 1 }
	local out = {}
	local t, nextArrival = 0, 0
	local seenAt, seenYaw = o.path(0)
	while t <= seconds do
		if step == 0 then
			seenAt, seenYaw = o.path(t)
		elseif t >= nextArrival then
			seenAt, seenYaw = o.path(nextArrival)
			nextArrival += step * (1 + (o.stepJit or 0) * jitter())
		end
		estimator(state, t, seenAt, seenYaw, limit)
		table.insert(out, { t = t, speed = state.Velocity.Magnitude, vy = state.Vy or 0, yawRate = state.YawRate or 0 })
		t += (1 / fps) * (1 + (o.frameJit or 0) * jitter())
	end
	return out
end

local function line(speed, vy)
	return function(t) return Vector3.new(speed * t, (vy or 0) * t, 0), 0 end
end

-- min, max and mean of field over samples with from <= t <= to
local function span(samples, field, from, to)
	local lo, hi, sum, n = math.huge, -math.huge, 0, 0
	for _, s in samples do
		if s.t >= from and s.t <= to then
			lo, hi, sum, n = math.min(lo, s[field]), math.max(hi, s[field]), sum + s[field], n + 1
		end
	end
	return lo, hi, sum / math.max(n, 1)
end

local function within(samples, field, want, from, to, tol)
	local lo, hi = span(samples, field, from, to)
	return lo >= want * (1 - tol) and hi <= want * (1 + tol), lo, hi
end

-- 1. The fault on the old code.
for _, c in { { 9.75, 0.11 }, { 18, 0.06 }, { 18, 0.11 } } do
	local speed, step = c[1], c[2]
	local s = run({ path = line(speed), step = step }, legacy)
	local _, _, mean = span(s, "speed", 1, 4)
	print(string.format("legacy  %5.2f studs/s, positions every %.2f s: mean estimate %.2f (%.0f%%)", speed, step, mean, 100 * mean / speed))
	check(string.format("the old estimate collapses at %.2f studs/s stepped every %.2f s", speed, step), mean < 0.5 * speed)
end

-- 2. The windowed estimate holds within 10% once settled.
local cases = {
	{ "Drust run, positions every 0.11 s", { speed = 9.75, step = 0.11 } },
	{ "chase 18, every 0.06 s", { speed = 18, step = 0.06 } },
	{ "chase 18, every 0.11 s", { speed = 18, step = 0.11 } },
	{ "chase 18, every 0.11 s +-25%, frames +-15%", { speed = 18, step = 0.11, stepJit = 0.25, frameJit = 0.15 } },
	-- at 30 fps an arrival is seen up to a third of a window late: 15% there
	{ "chase 18 at 30 fps, every 0.1 s", { speed = 18, step = 0.1, fps = 30, tol = 0.15 } },
	-- Skarn's Orbit glide under load (Wyrm w29p, 11 Dec, measured only at 60 fps): flyers' teleport limit is 160
	{ "flying 60 at 30 fps, every 0.1 s", { speed = 60, step = 0.1, fps = 30, tol = 0.15, limit = 160 } },
	{ "walk 2.25, every 0.11 s", { speed = 2.25, step = 0.11 } },
	{ "smooth 9.75 at 60 fps", { speed = 9.75, step = 0 } },
	{ "smooth 18 at 144 fps", { speed = 18, step = 0, fps = 144 } },
}
for _, c in cases do
	local o = c[2]
	o.path = line(o.speed)
	local s = run(o, Gait.step)
	local ok, lo, hi = within(s, "speed", o.speed, 1, 4, o.tol or 0.10)
	print(string.format("new     %-45s estimate %.2f..%.2f of %.2f", c[1], lo, hi, o.speed))
	check(string.format("windowed estimate within %d%%: %s", 100 * (o.tol or 0.10), c[1]), ok)
end

-- 3. Smooth feeds settle where the old code did (looks that never saw stepped positions keep their gait).
for _, sp in { 2.25, 9.75, 18 } do
	local _, _, a = span(run({ path = line(sp), step = 0 }, legacy), "speed", 1, 4)
	local _, _, b = span(run({ path = line(sp), step = 0 }, Gait.step), "speed", 1, 4)
	check(string.format("smooth %.2f: windowed mean %.3f matches the old %.3f", sp, b, a), math.abs(a - b) <= 0.02 * sp)
end

-- 4. A real teleport is ignored: walking at 9.75 smoothly, 200 studs jump at t = 2.
do
	local s = run({ step = 0, path = function(t) return Vector3.new(9.75 * t + (if t >= 2 then 200 else 0), 0, 0), 0 end }, Gait.step)
	local ok, lo, hi = within(s, "speed", 9.75, 1, 4, 0.10)
	check(string.format("a 200-stud teleport is not a gait (estimate %.2f..%.2f)", lo, hi), ok)
end

-- 5. A stop is seen within about 0.2 s: chase 18 stepped every 0.11 s, stops dead at t = 2.
do
	local s = run({ step = 0.11, path = function(t) return Vector3.new(18 * math.min(t, 2), 0, 0), 0 end }, Gait.step)
	local seen
	for _, x in s do
		if x.t >= 2 and x.speed < 0.5 then seen = x.t; break end
	end
	print(string.format("stop at 2.00 s (positions every 0.11 s) seen at %s", tostring(seen and string.format("%.3f s", seen))))
	-- the last update that carries motion can land up to one step after the true stop; STILL runs from there
	check("a stepped stop is seen within STILL + one step", seen ~= nil and seen - 2 <= Gait.STILL + 0.11 + 1 / 60 + 1e-6)
	local _, hi = span(s, "speed", 2.3, 4)
	check("and stays stopped", hi < 0.5)
end

do
	local s = run({ step = 0, path = function(t) return Vector3.new(18 * math.min(t, 2), 0, 0), 0 end }, Gait.step)
	local seen
	for _, x in s do
		if x.t >= 2 and x.speed < 0.5 then seen = x.t; break end
	end
	print(string.format("stop at 2.00 s (smooth) seen at %s", tostring(seen and string.format("%.3f s", seen))))
	check("a smooth stop is seen within 0.22 s", seen ~= nil and seen - 2 <= 0.22)
end

-- 6. Flight: Skarn's 160 studs/s gate. A 45 studs/s glide stepped every 0.11 s reads true (it is over the walkers' 60
-- per frame); his climb at 12 studs/s reads as Vy.
do
	local s = run({ path = line(45, 12), step = 0.11, limit = 160 }, Gait.step)
	local ok, lo, hi = within(s, "speed", 45, 1, 4, 0.10)
	check(string.format("flight 45 under the 160 gate (%.2f..%.2f)", lo, hi), ok)
	local okv, vlo, vhi = within(s, "vy", 12, 1, 4, 0.10)
	check(string.format("climb Vy 12 measured alike (%.2f..%.2f)", vlo, vhi), okv)
	local _, _, old = span(run({ path = line(45, 12), step = 0.11, limit = 160 }, legacy), "speed", 1, 4)
	print(string.format("legacy  flight 45 stepped every 0.11 s: mean %.2f", old))
end

-- 7. Yaw rate on the same footing: turning in place at 50 deg/s, yaw stepped every 0.11 s.
do
	local rate = math.rad(50)
	local s = run({ step = 0.11, path = function(t) return Vector3.new(0, 0, 0), rate * t end }, Gait.step)
	local ok, lo, hi = within(s, "yawRate", rate, 1, 4, 0.10)
	check(string.format("yaw rate within 10%% (%.1f..%.1f deg/s of 50)", math.deg(lo), math.deg(hi)), ok)
	local _, shi = span(s, "speed", 1, 4)
	check("turning in place reads no ground speed", shi < 0.05)
	local _, ohi = span(run({ step = 0.11, path = function(t) return Vector3.new(0, 0, 0), rate * t end }, legacy), "yawRate", 1, 4)
	print(string.format("legacy  yaw stepped every 0.11 s: peak %.0f deg/s against a true 50", math.deg(ohi)))
	check("a stepped yaw no longer spikes past 1.2x the true rate", hi <= rate * 1.2)
end

-- 7b. Skarn's flicker (Wyrm w29m log, 11 Dec 2026: GlideBankRight -> FlyBankRight -> GlideBankRight in 0.08 s at 7.17 s):
-- gliding at 115 studs/s with positions every frame except a hiccup at 7.0 s where they come every second frame for 0.2 s
-- (each repeated frame takes a fifth off the old estimate, so it needs six of them to fall from 115 under 36).
-- On the old code each late arrival reads 230 studs/s, over his 160 gate, and is dropped while the still frames pull the
-- estimate down, under GlideFastHold 36: the glide's "fast" fails for a frame and he flaps. The windowed one holds.
do
	local function hiccup(state, estimator)
		local out, t, fps = {}, 0, 60
		local frame = 0
		while t <= 9 do
			local seen = t
			if t >= 7.0 and t < 7.2 and frame % 2 == 1 then seen = t - 1 / fps end -- this frame repeats the last position
			estimator(state, t, Vector3.new(115 * seen, 0, 0), 0, 160)
			if t >= 6 then table.insert(out, state.Velocity.Magnitude) end
			frame += 1
			t = frame / fps
		end
		local lo = math.huge
		for _, v in out do lo = math.min(lo, v) end
		return lo
	end
	local oldLo = hiccup({ Velocity = Vector3.new(115, 0, 0) }, legacy)
	local newLo = hiccup({ Velocity = Vector3.zero }, Gait.step)
	print(string.format("Skarn 115 studs/s, 0.2 s of every-other-frame positions: legacy low %.1f, windowed low %.1f (GlideFastHold 36)", oldLo, newLo))
	check("the old estimate drops under GlideFastHold in the hiccup (the w29m flicker)", oldLo < 36)
	check("the windowed estimate stays within 10% of 115 through it", newLo >= 115 * 0.9)
end

-- 8. Start-up: from a stand, the estimate reaches 90% of 18 within 0.4 s (smooth) and 0.5 s (stepped every 0.11 s).
for _, c in { { 0, 0.4 }, { 0.11, 0.5 } } do
	local s = run({ path = line(18), step = c[1], seconds = 1.5 }, Gait.step)
	local at
	for _, x in s do
		if x.speed >= 0.9 * 18 then at = x.t; break end
	end
	check(string.format("start-up to 90%% within %.1f s with positions every %.2f s (reached at %s)", c[2], c[1], tostring(at)),
		at ~= nil and at <= c[2])
end

-- 9. Start-up with the replicated velocity as a hint (a Humanoid walk): stood 1 s, then 18 studs/s along +X from t = 1,
-- positions every 0.11 s. The hint seeds the estimate on the first frame that moves; a zero hint (anchored, CFramed) and a
-- hint while already moving change nothing.
do
	local function startAt(hintOf)
		local state, t, arrival, seen = { Velocity = Vector3.zero }, 0, 0, Vector3.zero
		local reached
		while t <= 2.5 do
			if t >= arrival then seen = Vector3.new(18 * math.max(arrival - 1, 0), 0, 0); arrival += 0.11 end
			Gait.step(state, t, seen, 0, 60, hintOf(t))
			if not reached and t > 1 and state.Velocity.Magnitude >= 0.9 * 18 then reached = t end
			t += 1 / 60
		end
		return reached, state.Velocity.Magnitude
	end
	local hinted, endSpeed = startAt(function(t) return if t >= 1 then Vector3.new(18, -3, 0) else Vector3.zero end)
	local zero = startAt(function() return Vector3.zero end)
	local plain = startAt(function() return nil end)
	print(string.format("start-up to 90%% of 18: hinted %s, zero hint %s, no hint %s", tostring(hinted), tostring(zero), tostring(plain)))
	check("a hint from a stand reaches 90% on the first arrival after the start (within 0.12 s)", hinted ~= nil and hinted <= 1.12)
	check("the hinted estimate settles within 10% of 18", math.abs(endSpeed - 18) <= 1.8)
	check("a zero hint behaves as no hint", zero == plain)
	local moving = { Velocity = Vector3.new(9, 0, 0), Last = Vector3.zero, At = 0, Yaw = 0, Prev = Vector3.zero, PrevYaw = 0, MovedAt = 0 }
	Gait.step(moving, 0.05, Vector3.new(0.5, 0, 0), 0, 60, Vector3.new(30, 0, 0))
	check("a hint while already moving does not replace the estimate", moving.Velocity.X == 9)
end

print(string.format("gait velocity: %d passed, %d failed", passed, failed))
if failed > 0 then process.exit(1) end

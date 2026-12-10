--!nonstrict
-- tools/qa/FootPlants.luau, the per-plant slide and sink measure used by the Titan's Studio foot-slip probe. It runs a model
-- gait (two feet taking turns: a planted foot stays put while the body walks over it, a swinging foot lifts and moves at
-- twice the body's speed) at several frame rates, then breaks it in the ways a real gait goes wrong: a planted foot that
-- slides with the body, one that sinks, attacks, a body that stands still.
-- Run from the project root: python3 tools/lune_compat.py tools/test_foot_plants.luau (also in --all)
local process = require("@lune/process")
local FootPlants = require("./qa/FootPlants")

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function near(a: number?, b: number, eps: number): boolean
	return a ~= nil and math.abs(a - b) <= eps
end

-- A model walk: body along +X at `speed`; each foot plants for `stance` seconds, then swings for `stance` seconds.
-- `slip` is the share of the body's motion a planted foot follows; `sinkRate` how fast (studs/s) a planted foot drops.
local function walk(o)
	local fps, seconds, speed, stance = o.fps or 30, o.seconds or 12, o.speed or 9, o.stance or 1.25
	local slip, sinkRate, rest = o.slip or 0, o.sinkRate or 0, 0.6
	local frames = {}
	local feet = {
		L = { x = 0, y = rest, phase = 0 },
		R = { x = speed * stance, y = rest, phase = stance }, -- starts a half cycle later
	}
	local n = math.floor(seconds * fps)
	local prevT, prevBx = 0, 0
	for i = 0, n do
		local t = i / fps
		local bx = if o.still then 0 else speed * t
		local dt = t - prevT
		local frame = { t = t, bx = bx, bz = 0, attack = o.attack and o.attack(t) or nil, air = o.air and o.air(t) or nil,
			v = if o.v then o.v(t) else nil }
		for name, foot in feet do
			local cyc = (t + foot.phase) % (2 * stance)
			local stanceNow = cyc < stance
			if stanceNow then
				if cyc < dt + 1e-9 then foot.y = rest end -- touchdown
				foot.x += slip * (bx - prevBx)
				foot.y -= sinkRate * dt
				frame[name] = { x = foot.x, y = foot.y, z = if name == "L" then -2 else 2, c = foot.y }
			else
				foot.x += 2 * (bx - prevBx)
				local lift = 2.5 * math.sin(math.pi * (cyc - stance) / stance)
				frame[name] = { x = foot.x, y = rest + lift, z = if name == "L" then -2 else 2, c = rest + lift }
			end
		end
		table.insert(frames, frame)
		prevT, prevBx = t, bx
	end
	return frames
end

-- 1. Quantiles by nearest rank.
check("median of 1..5", FootPlants.quantile({ 5, 1, 3, 2, 4 }, 0.5) == 3)
check("p90 of 1..10", FootPlants.quantile({ 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 }, 0.9) == 9)
check("empty quantile is nil", FootPlants.quantile({}, 0.5) == nil)

-- 2. A clean gait reads no slide and no sink, at 60, 30 and 10 fps.
for _, fps in { 60, 30, 10 } do
	local s, list = FootPlants.summarize(walk({ fps = fps }))
	-- 12 s at 2.5 s a cycle is 4.8 cycles: each foot plants once a cycle, the first and last plants may be cut short
	check(fps .. " fps: one plant per foot per stride cycle", s.plants >= 8 and s.plants <= 10)
	check(fps .. " fps: frame rate read back", near(s.fps, fps, 1))
	check(fps .. " fps: no slide", near(s.slideMax, 0, 1e-6) and near(s.ratioMedian, 0, 1e-6))
	check(fps .. " fps: no sink", near(s.sinkMax, 0, 1e-6))
	check(fps .. " fps: toe stands at its rest clearance", near(s.clearMin, 0.6, 1e-6))
	check(fps .. " fps: both feet plant", (function()
		local l, r = 0, 0
		for _, p in list do if p.toe == "L" then l += 1 else r += 1 end end
		return l > 0 and r > 0 and math.abs(l - r) <= 1
	end)())
	check(fps .. " fps: each plant covers most of a stance", list[2] and list[2].body >= 9 * 1.25 * 0.5)
end

-- 3. At 3 fps a stance is about 4 frames, too few once the handover ends are dropped: nothing to measure, not a pass.
local s3 = FootPlants.summarize(walk({ fps = 3 }))
check("3 fps: no plants measured", s3.plants == 0 and s3.slideMedian == nil)

-- 4. A planted foot that follows the body reads that share as its slide ratio, and the slide in studs.
local half = FootPlants.summarize(walk({ slip = 0.5 }))
check("half slip: ratio 0.5", near(half.ratioMedian, 0.5, 0.01))
check("half slip: slide about half the body's travel per plant", near(half.slideMedian, 0.5 * 9 * (1.25 - 2 / 30), 0.4))
local skate = FootPlants.summarize(walk({ slip = 1 }))
check("full skate: ratio 1", near(skate.ratioMedian, 1, 0.01))

-- 5. A planted foot that sinks 0.8 studs a second reads its drop, and a clearance below the ground.
local sunk = FootPlants.summarize(walk({ sinkRate = 0.8 }))
check("sinking foot: drop read", sunk.sinkMax ~= nil and sunk.sinkMax > 0.6 and sunk.sinkMax < 1.0)
check("sinking foot: clearance goes below its rest", sunk.clearMin ~= nil and sunk.clearMin < 0)

-- 6. Attack frames are counted but kept (BossBones walks the legs through an attack, and the flag outlasts the strike);
-- airborne frames are left out, and the plants either side still count.
local clean0 = FootPlants.summarize(walk({}))
local att = FootPlants.summarize(walk({ attack = function(t) return t > 2 and t < 10 end }))
check("attack frames counted", att.attackFrames >= 239 and att.attackFrames <= 241)
check("attack frames still measured", att.plants == clean0.plants and near(att.slideMax, 0, 1e-6))
local air = FootPlants.summarize(walk({ air = function(t) return t > 4 and t < 6 end }))
check("airborne frames counted", air.airFrames >= 59 and air.airFrames <= 61)
local function keptFrames(frames) local _, l = FootPlants.summarize(frames); local n = 0; for _, p in l do n += p.frames end; return n end
check("airborne frames left out, plants either side read", air.plants >= 6 and near(air.slideMax, 0, 1e-6)
	and keptFrames(walk({ air = function(t) return t > 4 and t < 6 end })) <= keptFrames(walk({})) - 40)

-- 6b. Each foot is reported on its own: a left foot that slides and a right foot that holds.
local function leftSlides()
	local frames = walk({})
	local last = nil
	for _, f in frames do
		if last and f.L.c and f.L.c <= 0.6 + 1e-9 and last.L.c and last.L.c <= 0.6 + 1e-9 then
			f.L.x = last.L.x + 0.5 * (f.bx - last.bx) -- the planted left toe follows half the body's motion
		end
		last = f
	end
	return frames
end
local lr = FootPlants.summarize(leftSlides())
check("per foot: both feet reported", lr.feet.L.plants > 0 and lr.feet.R.plants > 0)
check("per foot: the left slides", lr.feet.L.slideMedian ~= nil and lr.feet.L.slideMedian > 3)
check("per foot: the right holds", near(lr.feet.R.slideMax, 0, 1e-6) and near(lr.feet.R.sinkMax, 0, 1e-6))
check("per foot: drift and clearance reported", lr.feet.L.driftMax ~= nil and near(lr.feet.R.clearMin, 0.6, 1e-6))

-- 6c. A glide is measured: a planted foot carried along with the body (a frozen stride) is one; a clean walk is not, even when
-- the replicated speed reads 0 throughout (a remote root's velocity reads 0 on a client, perf-lag 8 Dec 2026).
local carried = FootPlants.summarize(walk({ slip = 1 }))
check("a carried planted foot glides on most walking frames", carried.glideFrames >= 0.8 * carried.walkingFrames)
check("a clean walk has no glide although v reads 0", FootPlants.summarize(walk({ v = function() return 0 end })).glideFrames == 0)
check("a half-carried foot (slip 0.3) is not a glide", FootPlants.summarize(walk({ slip = 0.3 })).glideFrames == 0)

-- 7. A body that stands still is not walking: no plants.
check("standing still: no plants", FootPlants.summarize(walk({ still = true })).plants == 0)

-- 8. A frame with no ground under a toe breaks the run instead of joining two plants.
local gap = walk({})
for i = 100, 102 do gap[i].L.c = nil; gap[i].R.c = nil end
local clean = FootPlants.summarize(walk({}))
local holed = FootPlants.summarize(gap)
check("no ground for a few frames: still no slide", near(holed.slideMax, 0, 1e-6))
check("no ground for a few frames: no extra plants", holed.plants <= clean.plants + 1)

-- 9. A toe high above the ground (a leap) is not a plant.
local leap = walk({})
for i = 50, 80 do leap[i].L.c = (leap[i].L.c :: number) + 10; leap[i].R.c = (leap[i].R.c :: number) + 10 end
local function planted(list) local n = 0; for _, p in list do n += p.frames end; return n end
local _, leapList = FootPlants.summarize(leap)
local _, cleanList = FootPlants.summarize(walk({}))
check("airborne frames are not planted", planted(leapList) <= planted(cleanList) - 20)

-- 9. A quadruped pair at a gallop (Drust's run: 0.56 s cycle, each paw down 34% of it, the right a tenth of a cycle behind the
-- left, 9.75 studs/s): both paws are up together in the flight, so the biped rule's lower toe is a swinging paw there. With
-- contact (resting clearance 0.6 plus a 0.225 band) each paw's plants are its stances only.
local function gallop()
	local fps, period, duty, speed, rest = 60, 0.56, 0.34, 9.75, 0.6
	local frames = {}
	for i = 0, 6 * fps do
		local t = i / fps
		local frame = { t = t, bx = speed * t, bz = 0 }
		for name, lag in { L = 0, R = 0.1 } do
			local k = math.floor(t / period - lag) -- the stride this paw is in
			local u = (t / period - lag) - k -- 0..1 through it; stance first
			local planted = speed * period * k -- where the paw stands this stride
			local x, y
			if u < duty then
				x, y = planted, rest
			else
				local s2 = (u - duty) / (1 - duty)
				x, y = planted + speed * period * s2, rest + 1.5 * math.sin(math.pi * s2)
			end
			frame[name] = { x = x, y = y, z = if name == "L" then -1 else 1, c = y }
		end
		table.insert(frames, frame)
	end
	return frames
end
local gBiped = FootPlants.summarize(gallop())
local gPaws, gList = FootPlants.summarize(gallop(), { L = 0.825, R = 0.825 })
check(string.format("gallop: the biped rule reads swing as plant (slide p90 %.2f, sink p90 %.2f)", gBiped.slideP90 or 0, gBiped.sinkP90 or 0),
	(gBiped.slideP90 or 0) > 1 or (gBiped.sinkP90 or 0) > 0.5)
check(string.format("gallop per paw: no slide (p90 %s) and no sink (p90 %s)", tostring(gPaws.slideP90), tostring(gPaws.sinkP90)),
	gPaws.slideP90 ~= nil and gPaws.slideP90 <= 0.01 and (gPaws.sinkP90 or 0) <= 0.01)
local nL, nR = 0, 0
for _, p in gList do if p.toe == "L" then nL += 1 else nR += 1 end end
check(string.format("gallop per paw: a plant per stride for each paw (L %d, R %d of about 10)", nL, nR), nL >= 9 and nR >= 9)
check("gallop per paw: no glide frames (" .. gPaws.glideFrames .. " of " .. gPaws.walkingFrames .. ")", gPaws.glideFrames == 0)

print(string.format("test_foot_plants: %d passed, %d failed", passed, failed))
if failed > 0 then process.exit(1) end

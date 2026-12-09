--!strict
-- ModuleScript: ReplicatedStorage/StylVfxProto/Shared/KitTimeline
-- Pure timing curves for the shared VFX kit (outputs/research/styl-vfx/VFX_KIT_PLAN.md), learned from the creator's
-- nine reference clips: a one-to-two-frame overexposed impact, sharp shapes that pop in and then shrink or sink,
-- staggered partial shock arcs, and a residue that lingers. Each function takes seconds since the beat it belongs to
-- and returns plain numbers, so the Luau CLI can test them and every client draws the same thing.
-- Requires nothing.
local Kit = {}

Kit.Fps = 60
-- Impact frame: full lift for two frames, then gone by FlashFade. The lift is capped (photosensitivity) and the
-- reduced-effects path turns it off.
Kit.FlashFrames = 2
Kit.FlashFade = 0.1
Kit.FlashLift = 0.35
-- The anticipation dip: the picture darkens slightly just before the hit.
Kit.DipSeconds = 0.15
Kit.DipDepth = 0.08
-- Starburst flare at contact.
Kit.FlareGrow = 0.03
Kit.FlareLife = 0.35
-- The dark-cored crescent that follows the hammer's arc.
Kit.CrescentLife = 0.2
-- Burst shards: pop in, hold, then shrink and sink.
Kit.ShardGrow = 0.06
Kit.ShardLife = 1.3
-- Shock arcs: the lead arc sits on the server's front; the others trail it by these lags (seconds).
Kit.ArcLags = { 0, 0.08, 0.16 }
-- Trauma-squared camera shake.
Kit.ShakeSeconds = 0.45
-- The ink-brush telegraph ring closes exactly at commit.
Kit.BrushPower = 1.25
-- Crawling arcs at the target before the hit.
Kit.CrawlSeconds = 0.6

local function clamp01(x: number): number
	return if x < 0 then 0 elseif x > 1 then 1 else x
end
Kit.clamp01 = clamp01

-- Brightness change for the screen at `after` seconds from impact (negative before it): the dip, then the flash.
function Kit.flash(after: number): number
	if after < 0 then
		if after >= -Kit.DipSeconds then
			return -Kit.DipDepth * (1 - (-after) / Kit.DipSeconds * 0.3)
		end
		return 0
	end
	local hold = Kit.FlashFrames / Kit.Fps
	if after < hold then
		return Kit.FlashLift
	end
	if after < Kit.FlashFade then
		return Kit.FlashLift * (1 - (after - hold) / (Kit.FlashFade - hold))
	end
	return 0
end

-- The black-and-white impact frame (boss signature moves, finishers and ultimates only): 1 for its frames, else 0.
Kit.ImpactFrames = 1
function Kit.impactFrame(after: number): number
	return if after >= 0 and after < Kit.ImpactFrames / Kit.Fps then 1 else 0
end

-- Flare scale (0 to 1) and opacity (0 to 1).
function Kit.flare(after: number): (number, number)
	if after < 0 or after >= Kit.FlareLife then
		return 0, 0
	end
	-- Peak on the first frame (VFX standard 1.1): full size at once, no fade-in, held for FlareGrow.
	if after < Kit.FlareGrow then
		return 1, 1
	end
	local t = (after - Kit.FlareGrow) / (Kit.FlareLife - Kit.FlareGrow)
	-- Collapses fast: most of the size is gone in the first third.
	return (1 - t) ^ 2.2, 1 - t
end

-- Crescent opacity (0 to 1) and how far its wipe has travelled (0 to 1).
function Kit.crescent(after: number): (number, number)
	if after < 0 or after >= Kit.CrescentLife then
		return 0, 1
	end
	local t = after / Kit.CrescentLife
	return 1 - t * t, clamp01(t * 2.5)
end

-- A burst shard `delay` seconds after impact: scale (0 to 1), sink (0 to 1) and opacity (0 to 1).
function Kit.shard(after: number, delay: number, life: number?): (number, number, number)
	local span = life or Kit.ShardLife
	local t = after - delay
	if t < 0 or t >= span then
		return 0, if t >= span then 1 else 0, 0
	end
	if t < Kit.ShardGrow then
		-- Peak on the first frame with a little overshoot, like the references' spikes.
		return 1.12, 0, 1
	end
	local hold = span * 0.35
	if t < hold then
		local settle = (t - Kit.ShardGrow) / math.max(1e-6, hold - Kit.ShardGrow)
		return 1.12 - 0.12 * settle, 0, 1
	end
	local fall = (t - hold) / (span - hold)
	return 1 - fall * 0.7, fall, 1 - fall * fall
end

-- Radius of shock arc `index` when the server's front is at `front` studs, moving at `speed` studs per second.
-- The lead arc is the front itself; the trailing arcs never go below zero, and nil means "not drawn".
function Kit.arcRadius(index: number, front: number?, speed: number): number?
	if front == nil then
		return nil
	end
	local r = front - Kit.ArcLags[index] * speed
	return if r > 0.5 then r else nil
end

-- Arc width as it grows: the references' rings thin as they expand.
function Kit.arcWidth(base: number, radius: number, maxRadius: number): number
	return base * (1 - 0.55 * clamp01(radius / maxRadius))
end

-- How much of the ink-brush telegraph circle is drawn (0 to 1) at windup fill `fill`: closed exactly at commit.
function Kit.brush(fill: number): number
	return clamp01(fill) ^ Kit.BrushPower
end

-- Camera shake amplitude factor (0 to 1).
function Kit.trauma(after: number): number
	if after < 0 or after >= Kit.ShakeSeconds then
		return 0
	end
	local t = 1 - after / Kit.ShakeSeconds
	return t * t
end

-- Crawling arcs at the target before the hit: 0 when off, rising to 1 at impact.
function Kit.crawl(after: number): number
	if after >= 0 or after < -Kit.CrawlSeconds then
		return 0
	end
	return 1 - (-after) / Kit.CrawlSeconds
end

-- Height factor (0 to 1) of a spike riding the shock front, `phase` gives each spike its own flicker.
function Kit.ridge(time: number, phase: number): number
	return 0.55 + 0.45 * math.abs(math.sin(time * 7 + phase * 6.283))
end

-- v10 (orchestrator v9 check, 9 Dec): the travelling band as brush strokes instead of an even hoop. `count` strokes go
-- round the circle with 10-20 degree gaps; each is cut into `subs` pieces, and every piece boundary gets its own ink
-- thickness (1.5-4 studs mid-stroke), a 0.6-0.8 stud ember line and a fading wash behind, all tapered toward both
-- ends of the stroke. `rand` returns 0 to 1, so tests can fix it.
export type BrushStroke = { Start: number, Span: number, Thick: { number }, Fade: { number }, Line: { number } }
Kit.StrokeGap = { 10, 20 } -- degrees between strokes
Kit.StrokeThick = { 1.5, 4 } -- dense ink wash, studs, before the taper
Kit.StrokeLine = { 0.6, 0.8 } -- leading ember line, studs, before the taper
Kit.StrokeTip = 0.25 -- share of the width left at a stroke's tapered ends
Kit.WashDepth = 5.2 -- dense wash plus its fade, studs, never less than the dense part plus 2

-- Width factor along a stroke, u from 0 (one end) to 1 (the other): StrokeTip at the ends, 1 in the middle.
function Kit.strokeTaper(u: number): number
	return Kit.StrokeTip + (1 - Kit.StrokeTip) * math.sin(math.pi * clamp01(u)) ^ 0.6
end

function Kit.brushStrokes(count: number, subs: number, rand: () -> number): { BrushStroke }
	local gaps, weights = {}, {}
	local gapSum, weightSum = 0, 0
	for i = 1, count do
		gaps[i] = math.rad(Kit.StrokeGap[1] + (Kit.StrokeGap[2] - Kit.StrokeGap[1]) * rand())
		weights[i] = 0.8 + 0.4 * rand()
		gapSum += gaps[i]
		weightSum += weights[i]
	end
	local strokes = {}
	local at = 2 * math.pi * rand()
	for i = 1, count do
		local span = (2 * math.pi - gapSum) * weights[i] / weightSum
		local line = Kit.StrokeLine[1] + (Kit.StrokeLine[2] - Kit.StrokeLine[1]) * rand()
		local thick, fade, lineWidth = {}, {}, {}
		for j = 0, subs do
			local taper = Kit.strokeTaper(j / subs)
			local t = Kit.StrokeThick[1] + (Kit.StrokeThick[2] - Kit.StrokeThick[1]) * rand()
			thick[j + 1] = t * taper
			fade[j + 1] = math.max(2, Kit.WashDepth - t) * taper
			lineWidth[j + 1] = line * taper
		end
		table.insert(strokes, { Start = at, Span = span, Thick = thick, Fade = fade, Line = lineWidth })
		at += span + gaps[i]
	end
	return strokes
end

-- A ridge flick's cycle: rises over Kit.FlickRise (eased), holds, sinks; `cool` runs 0 to 1 from the top of the rise to
-- the end of the sink, for the tip's ember -> ash. `c` is seconds into the flick's cycle.
Kit.FlickRise = 0.15
Kit.FlickHold = 0.35
Kit.FlickSink = 0.6
function Kit.flick(c: number): (number, number)
	local cool = clamp01((c - Kit.FlickRise) / (Kit.FlickSink - Kit.FlickRise))
	if c < 0 then
		return 0, 0
	elseif c < Kit.FlickRise then
		return 1 - (1 - c / Kit.FlickRise) ^ 2, 0
	elseif c < Kit.FlickHold then
		return 1, cool
	elseif c < Kit.FlickSink then
		return 1 - (c - Kit.FlickHold) / (Kit.FlickSink - Kit.FlickHold), cool
	end
	return 0, 1
end

-- v10 polish (agy and the orchestrator, 9 Dec): the quiet beat's dim, front-loaded. 1 until Kit.DipSeconds before the
-- impact (2.25 s in the take, on the Slam_Drop cue), eased down to Kit.HushFloor over the beat's first Kit.HushDrop
-- seconds and held there to the impact, where the windup is cut.
Kit.HushFloor = 0.15
Kit.HushDrop = 0.06
function Kit.hush(after: number): number
	if after <= -Kit.DipSeconds then
		return 1
	elseif after >= 0 then
		return Kit.HushFloor
	end
	local d = clamp01((after + Kit.DipSeconds) / Kit.HushDrop)
	return 1 - (1 - Kit.HushFloor) * (1 - (1 - d) ^ 2)
end

return Kit

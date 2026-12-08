--!strict
-- Pure helper for the Studio foot-slip probes (tools/qa/TitanGaitMultiClient.client.luau in "slip" mode): splits a run of
-- sampled frames into plants, one per stance of each foot, and measures how far each planted foot slides and sinks, in
-- studs. Evidence type: none of its own; it only reads what a client sampled. Tested by tools/test_foot_plants.luau.
--
-- A frame gives the body's root and each toe's world position, with the toe's clearance over the ground under it. The
-- planted toe is the lower of the two. A plant is a run of frames in which the same toe stays planted while the body walks
-- (it moves at least WALK studs a second and is not airborne) and the toe is within REACH studs of the ground. Attacks are
-- counted but kept: BossBones keeps the leg gait running through them, and an attack's flag (AsuraBossAttack) stays set while
-- its rings or ground hazard last, so leaving those frames out left nothing to measure (Studio item 22, 8 Dec 2026). The
-- first and last frame of each run are dropped, since at a handover both toes are down and either may read lower. What is
-- left must span at least MIN_FRAMES frames.
-- Per plant: slide (the toe's ground-plane distance from its first kept frame to its last), drift (its largest ground-plane
-- distance from the first kept frame), body (the root's ground-plane travel over the same frames), ratio (slide / body),
-- sink (how far the toe drops below where it was first kept) and clearMin (its lowest clearance; below 0 is inside the
-- ground).
-- A glide frame is measured, not read from velocity: the same toe is planted in it and the frame before while the body walks,
-- and that toe moved at least CARRY of the body's travel (a frozen stride carried along). v, the root's replicated ground
-- speed, is kept on the frame for reference only: a remote root's AssemblyLinearVelocity reads 0 on a client at the median
-- (perf-lag, 8 Dec 2026), so it can't judge a glide.

local FootPlants = {}

FootPlants.WALK = 1 -- studs a second the body must move for a frame to count
FootPlants.REACH = 3 -- studs: a toe further than this above the ground is not planted (a leap, a swing)
FootPlants.MIN_FRAMES = 3 -- frames a plant must keep after its ends are dropped
FootPlants.CARRY = 0.5 -- share of the body's travel a planted toe may follow in one frame before the frame counts as a glide

export type Toe = { x: number, y: number, z: number, c: number? } -- c: clearance over the ground; nil when no ground was hit
export type Frame = { t: number, bx: number, bz: number, L: Toe, R: Toe, attack: boolean?, air: boolean?, v: number? }
export type Plant = {
	toe: string, frames: number, slide: number, drift: number, body: number, ratio: number?, sink: number, clearMin: number,
}
export type Foot = { plants: number, slideMedian: number?, slideMax: number?, driftMax: number?, sinkMax: number?, clearMin: number? }
export type Summary = {
	frames: number, fps: number, walkingFrames: number, attackFrames: number, airFrames: number, glideFrames: number, plants: number,
	feet: { L: Foot, R: Foot },
	slideMedian: number?, slideP90: number?, slideMax: number?, ratioMedian: number?, ratioP90: number?,
	driftP90: number?, sinkP90: number?, sinkMax: number?, clearMin: number?, clearMedian: number?,
}

local function flat(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

local function round(v: number?, places: number): number?
	if v == nil then return nil end
	local m = 10 ^ places
	return math.round(v * m) / m
end

-- q-th quantile (0..1) by nearest rank; nil for an empty list. Sorts a copy.
function FootPlants.quantile(list: { number }, q: number): number?
	if #list == 0 then return nil end
	local copy = table.clone(list)
	table.sort(copy)
	return copy[math.clamp(math.ceil(q * #copy), 1, #copy)]
end

-- The planted toe of a frame ("L" or "R"), or nil when it is not walking on a planted foot.
local function planted(frame: Frame, prev: Frame?): string?
	if frame.air or not prev then return nil end
	local dt = frame.t - prev.t
	if dt <= 0 or flat(frame.bx, frame.bz, prev.bx, prev.bz) / dt < FootPlants.WALK then return nil end
	local cl, cr = frame.L.c, frame.R.c
	if cl == nil or cr == nil then return nil end
	local name = if cl <= cr then "L" else "R"
	if math.min(cl, cr) > FootPlants.REACH then return nil end
	return name
end

function FootPlants.measure(run: { Frame }, toe: string): Plant
	local first, last = run[1], run[#run]
	local f0: Toe = if toe == "L" then first.L else first.R
	local fz: Toe = if toe == "L" then last.L else last.R
	local drift, low, clearMin, body = 0, f0.y, math.huge, 0
	for i, frame in run do
		local p: Toe = if toe == "L" then frame.L else frame.R
		drift = math.max(drift, flat(p.x, p.z, f0.x, f0.z))
		low = math.min(low, p.y)
		if p.c then clearMin = math.min(clearMin, p.c) end
		if i > 1 then body += flat(frame.bx, frame.bz, run[i - 1].bx, run[i - 1].bz) end
	end
	local slide = flat(fz.x, fz.z, f0.x, f0.z)
	return {
		toe = toe, frames = #run, slide = slide, drift = drift, body = body,
		ratio = if body > 0.5 then slide / body else nil, sink = f0.y - low, clearMin = clearMin,
	}
end

-- Every plant in the frames, in order.
function FootPlants.plants(frames: { Frame }): { Plant }
	local out: { Plant } = {}
	local run: { Frame } = {}
	local current: string? = nil
	local function close()
		-- drop the handover frame at each end
		if current and #run - 2 >= FootPlants.MIN_FRAMES then
			table.insert(out, FootPlants.measure(table.move(run, 2, #run - 1, 1, {}), current))
		end
		run, current = {}, nil
	end
	for i, frame in frames do
		local name = planted(frame, frames[i - 1])
		if name ~= current then close() end
		if name then
			current = name
			table.insert(run, frame)
		end
	end
	close()
	return out
end

function FootPlants.summarize(frames: { Frame }): (Summary, { Plant })
	local list = FootPlants.plants(frames)
	local slides, ratios, drifts, sinks, clears = {}, {}, {}, {}, {}
	for _, p in list do
		table.insert(slides, p.slide)
		table.insert(drifts, p.drift)
		table.insert(sinks, p.sink)
		if p.clearMin < math.huge then table.insert(clears, p.clearMin) end
		if p.ratio then table.insert(ratios, p.ratio) end
	end
	local walking, attacks, air, glides = 0, 0, 0, 0
	for i, frame in frames do
		if frame.attack then attacks += 1 end
		if frame.air then air += 1 end
		if planted(frame, frames[i - 1]) then walking += 1 end
		-- a glide: the same toe planted in both frames while the body walks, and the toe carried CARRY of the body's travel
		local prev = frames[i - 1]
		local name = planted(frame, prev)
		if name and prev and planted(prev, frames[i - 2]) == name then
			local a: Toe, b: Toe = if name == "L" then frame.L else frame.R, if name == "L" then prev.L else prev.R
			local body = flat(frame.bx, frame.bz, prev.bx, prev.bz)
			if body > 0 and flat(a.x, a.z, b.x, b.z) >= FootPlants.CARRY * body then glides += 1 end
		end
	end
	local function foot(name: string): Foot
		local s, d, k, c = {}, 0, nil, nil
		local n = 0
		for _, p in list do
			if p.toe == name then
				n += 1
				table.insert(s, p.slide)
				d = math.max(d, p.drift)
				k = if k then math.max(k, p.sink) else p.sink
				if p.clearMin < math.huge then c = if c then math.min(c, p.clearMin) else p.clearMin end
			end
		end
		return { plants = n, slideMedian = round(FootPlants.quantile(s, 0.5), 3), slideMax = round(FootPlants.quantile(s, 1), 3),
			driftMax = if n > 0 then round(d, 3) else nil, sinkMax = round(k, 3), clearMin = round(c, 3) }
	end
	local span = if #frames > 1 then frames[#frames].t - frames[1].t else 0
	local sinkMax, clearMin = nil, nil
	for _, s in sinks do sinkMax = if sinkMax then math.max(sinkMax, s) else s end
	for _, c in clears do clearMin = if clearMin then math.min(clearMin, c) else c end
	return {
		frames = #frames, fps = if span > 0 then math.round((#frames - 1) / span) else 0,
		walkingFrames = walking, attackFrames = attacks, airFrames = air, glideFrames = glides, plants = #list,
		feet = { L = foot("L"), R = foot("R") },
		slideMedian = round(FootPlants.quantile(slides, 0.5), 3), slideP90 = round(FootPlants.quantile(slides, 0.9), 3),
		slideMax = round(FootPlants.quantile(slides, 1), 3),
		ratioMedian = round(FootPlants.quantile(ratios, 0.5), 3), ratioP90 = round(FootPlants.quantile(ratios, 0.9), 3),
		driftP90 = round(FootPlants.quantile(drifts, 0.9), 3),
		sinkP90 = round(FootPlants.quantile(sinks, 0.9), 3), sinkMax = round(sinkMax, 3),
		clearMin = round(clearMin, 3), clearMedian = round(FootPlants.quantile(clears, 0.5), 3),
	}, list
end

return FootPlants

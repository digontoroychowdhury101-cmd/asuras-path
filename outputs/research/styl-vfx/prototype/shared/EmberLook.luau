--!strict
-- ModuleScript: ReplicatedStorage/StylVfxProto/Shared/EmberLook
-- The numbers behind the ember-and-stone slam look (client/EmberDraw), one frame at a time. The creator rejected
-- the flat disc, donut and ground tint (8 Dec 15:40), so danger now reads from light, value and motion:
--   Windup: qi gathers at the hammer head (inward embers, a growing light) while a hairline crack sigil grows in the
--     ground. Its reach is the hit's reach: the origin for a wave, the hit radius for a slam, reached on impact.
--   Impact: a short light flash, a debris burst on ballistic arcs, a lit dust plume, crater cracks and camera shake.
--   Wave: an ember crack line exactly at the front (SlamTelegraph's Front), a wall of kicked-up dust riding it, and
--     pebbles that hop as it passes. Nothing ahead of the front.
--   Aftermath: the cracks cool from ember to dark and the debris settles, then everything is cleaned up.
-- Timing and the hit rule stay in SlamTelegraph; this module only reads its sample. It requires nothing, so Roblox
-- and the Luau CLI load it the same way, and everything random comes from a seeded generator.
local Look = {}

Look.Fps = 60
-- How long the aftermath runs after the telegraph is done, in seconds: dust settles and the cracks finish cooling.
Look.Linger = 2.2
-- Cracks start cooling this long after impact and take CoolSeconds to go dark.
Look.CoolDelay = 0.5
Look.CoolSeconds = 2.4
-- After cooling, the cracks, debris and pebbles fade out over SettleSeconds, so nothing pops away at cleanup.
Look.SettleSeconds = 0.8
-- The crater cracks reach this far at impact (studs), opening over CraterOpen seconds.
Look.CraterReach = 14
Look.CraterOpen = 0.12
Look.FlashSeconds = 0.14
Look.ShakeSeconds = 0.45
Look.ShakeStuds = 0.7
-- The ember line at the front: narrow and bright, so it reads by value as well as hue.
Look.FrontWidth = 0.5
Look.GlowWidth = 2.4
Look.Gravity = 90

export type Segment = { X0: number, Z0: number, X1: number, Z1: number, From: number, Length: number, Width: number }
export type Chunk = { Angle: number, Out: number, Up: number, Size: number, Spin: number }
export type Pebble = { Angle: number, Radius: number, Size: number }

-- A small seeded generator (Park-Miller), so the crack pattern and debris are the same on every client.
local function rng(seed: number): () -> number
	local state = math.max(1, math.floor(seed) % 2147483647)
	return function(): number
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end
Look.rng = rng

-- A branching crack pattern from the centre out to `reach` studs. Each segment knows how far along its branch it
-- starts (`From`), so the pattern can grow outward with a single reach value.
function Look.cracks(seed: number, reach: number, branches: number?): { Segment }
	local rand = rng(seed)
	local out: { Segment } = {}
	local count = branches or 7
	local function walk(x: number, z: number, heading: number, from: number, width: number, depth: number)
		local travelled = from
		while travelled < reach and #out < 400 do
			local step = 1.1 + rand() * 1.3
			heading += (rand() - 0.5) * 0.9
			local nx, nz = x + math.cos(heading) * step, z + math.sin(heading) * step
			-- Keep the branch heading outward: a crack that turns back toward the centre is dropped.
			if nx * nx + nz * nz <= x * x + z * z then
				heading += (rand() - 0.5) * 0.6
				nx, nz = x + math.cos(heading) * step, z + math.sin(heading) * step
			end
			table.insert(out, { X0 = x, Z0 = z, X1 = nx, Z1 = nz, From = travelled, Length = step, Width = width })
			travelled += step
			x, z = nx, nz
			width = math.max(0.08, width * 0.93)
			if depth < 2 and rand() < 0.22 then
				walk(x, z, heading + (if rand() < 0.5 then -1 else 1) * (0.5 + rand() * 0.5), travelled, width * 0.7, depth + 1)
			end
		end
	end
	for b = 0, count - 1 do
		local heading = b * 2 * math.pi / count + (rand() - 0.5) * 0.6
		walk(0, 0, heading, 0, 0.28, 0)
	end
	return out
end

-- How much of a segment shows when the crack has grown to `reach` along its branches (0 to 1).
function Look.shown(seg: Segment, reach: number): number
	return math.clamp((reach - seg.From) / seg.Length, 0, 1)
end

function Look.chunks(seed: number, count: number): { Chunk }
	local rand = rng(seed)
	local out: { Chunk } = {}
	for i = 1, count do
		table.insert(out, {
			Angle = (i - 1) * 2 * math.pi / count + (rand() - 0.5) * 0.7,
			Out = 9 + rand() * 14,
			Up = 18 + rand() * 16,
			Size = 0.7 + rand() * 1.1,
			Spin = (rand() - 0.5) * 14,
		})
	end
	return out
end

-- Where a debris chunk is `after` seconds after impact: a ballistic arc that lands and rests. Returns the outward
-- distance, the height, whether it has landed, and its opacity (it fades out over the aftermath).
function Look.chunkAt(c: Chunk, after: number): (number, number, boolean, number)
	if after < 0 then
		return 0, 0, false, 0
	end
	local flight = 2 * c.Up / Look.Gravity
	local t = math.min(after, flight)
	local out = c.Out * t + (if after > flight then c.Out * 0.08 * math.min(after - flight, 0.3) else 0)
	local up = math.max(0, c.Up * t - 0.5 * Look.Gravity * t * t)
	return out, up, after >= flight, Look.settle(after)
end

function Look.pebbles(seed: number, radius: number, count: number): { Pebble }
	local rand = rng(seed)
	local out: { Pebble } = {}
	for _ = 1, count do
		table.insert(out, { Angle = rand() * 2 * math.pi, Radius = 7 + rand() * math.max(0, radius - 9), Size = 0.35 + rand() * 0.5 })
	end
	return out
end

-- 1 until the cracks have cooled, then down to 0 over SettleSeconds.
function Look.settle(after: number): number
	return 1 - math.clamp((after - (Look.CoolDelay + Look.CoolSeconds)) / Look.SettleSeconds, 0, 1)
end

-- A pebble's hop height when the front has been past it for `since` seconds (0 before and after the hop).
function Look.hop(since: number): number
	if since < 0 or since > 0.34 then
		return 0
	end
	return 1.4 * math.sin(math.pi * since / 0.34)
end

export type Frame = {
	Time: number, -- seconds since the cue started
	After: number, -- seconds since impact (negative before it)
	Alive: number, -- 1, or the cancel fade
	Reach: number, -- how far the crack sigil has grown (studs)
	Heat: number, -- 1 is ember hot, 0 is cold dark stone
	Settle: number, -- 1, then 0 as the aftermath fades out
	Gather: number, -- qi gathering at the hammer head, 0 to 1
	Light: number, -- PointLight brightness
	LightRange: number,
	Flash: number, -- 0 to 1, the impact flash
	Shake: number, -- camera shake amplitude in studs
	FrontRadius: number?, -- the ember line's radius, nil when not running
	FrontBrightness: number,
	DustAtFront: boolean,
}

-- One frame of the look for spec `spec` and sample `s` (SlamTelegraph.sample).
function Look.frame(spec: any, s: any): Frame
	local impact = spec.WindupFrames / Look.Fps
	local t = s.Frame / Look.Fps
	local after = t - impact
	-- A cancel fades the windup and the wave; the aftermath (Recovery and Done) is not cancelled.
	local alive = if s.Phase == "Windup" or s.Phase == "Active" then 1 - s.Fade else 1
	local origin = if spec.Speed then math.min(2 * 3, spec.Radius) else spec.Radius
	local reach: number
	if after < 0 then
		-- The sigil grows slowly, then quickly in the last third: anticipation, and its reach on impact is the hit's.
		reach = origin * (s.Fill ^ 1.6)
	else
		reach = math.max(origin, origin + (Look.CraterReach - origin) * math.clamp(after / Look.CraterOpen, 0, 1))
		if not spec.Speed then
			reach = math.max(spec.Radius, reach)
		end
	end
	local heat = if after < 0 then 0.45 + 0.55 * s.Fill else 1 - math.clamp((after - Look.CoolDelay) / Look.CoolSeconds, 0, 1)
	local gather = if after < 0 then s.Fill else 0
	local flash = if after >= 0 then math.max(0, 1 - after / Look.FlashSeconds) else 0
	local light = if after < 0 then 0.4 + 3.6 * s.Fill * s.Fill else 9 * flash + 1.2 * heat
	local range = if after < 0 then 6 + 10 * s.Fill else 16 + 24 * flash
	local shake = if after >= 0 and after < Look.ShakeSeconds then Look.ShakeStuds * (1 - after / Look.ShakeSeconds) ^ 2 else 0
	local running = spec.Speed ~= nil and s.Phase == "Active" and s.Front < spec.Radius and alive > 0
	return {
		Time = t,
		After = after,
		Alive = alive,
		Reach = reach,
		Heat = heat,
		Settle = if after < 0 then 1 else Look.settle(after),
		Gather = gather * alive,
		Light = light * alive,
		LightRange = range,
		Flash = flash,
		Shake = shake * alive,
		FrontRadius = if running then math.max(0.5, s.Front) else nil,
		FrontBrightness = if running then 4 * alive else 0,
		DustAtFront = running and s.Front > 1,
	}
end

-- Seconds after the telegraph is done that the look still needs (the aftermath).
function Look.linger(spec: any): number
	local impact = spec.WindupFrames / Look.Fps
	local done = (spec.WindupFrames + spec.ActiveFrames + spec.RecoveryFrames) / Look.Fps
	local cooled = impact + Look.CoolDelay + Look.CoolSeconds + Look.SettleSeconds + 0.1
	return math.max(Look.Linger, cooled - done)
end

-- Ember to dark: the crack colour for a heat from 0 to 1, as 0-255 RGB.
function Look.emberColor(heat: number): (number, number, number)
	local h = math.clamp(heat, 0, 1)
	-- dark stone (34, 26, 22) -> deep ember (190, 52, 18) -> hot ember (255, 150, 60)
	if h < 0.5 then
		local k = h / 0.5
		return 34 + (190 - 34) * k, 26 + (52 - 26) * k, 22 + (18 - 22) * k
	end
	local k = (h - 0.5) / 0.5
	return 190 + (255 - 190) * k, 52 + (150 - 52) * k, 18 + (60 - 18) * k
end

return table.freeze(Look)

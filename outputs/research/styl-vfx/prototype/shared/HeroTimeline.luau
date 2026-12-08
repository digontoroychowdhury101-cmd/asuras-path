--!strict
-- ModuleScript: ReplicatedStorage/StylVfxProto/Shared/HeroTimeline
-- Pure timing for the three hero recreations that sit beside the ColossalHammer slam (orchestrator brief, 8 Dec 16:58):
--   InkX     a player hit: a dark-cored crescent, then a black X with a jade rim on the target (ref01, 2.6-2.8 s).
--   Dash     a jade wind dash: a tunnel of spinning wind rings laid down as the body passes (ref08, 23.8-24.5 s).
--   Ascend   a crimson ultimate: a seal charges under a dimmed picture, then a pillar of blade strands with ink strands
--            through it, swirling crescents at its base and a radial burst (ref02, 10.4-12.2 s; ref06, 9.0-10.6 s).
-- Each function takes seconds since the effect started and returns plain numbers, so the Luau CLI can test them.
-- The client module client/HeroFx builds and moves the instances. Requires nothing.
local Hero = {}

local function clamp01(x: number): number
	return if x < 0 then 0 elseif x > 1 then 1 else x
end
Hero.clamp01 = clamp01

local FRAME = 1 / 60

-- InkX --------------------------------------------------------------------------------------------------------------
Hero.X = {
	SlashLife = 0.12, -- the crescent wipes across and fades
	CrossAt = 0.06, -- the X lands on the fourth frame, while the crescent is still on screen
	CrossHold = 2 * FRAME, -- full width for two frames (peak on the first frame)
	CrossLife = 0.2, -- then it thins to nothing
	GlowLife = 0.32, -- the jade rim outlives the ink core
	Slide = 0.9, -- studs each half of a line slides apart along itself as it thins
	Tilt = math.rad(50), -- each stroke leans this far from vertical, one either side (brief 9 Dec: 45 to 55)
	BodyHeight = 5.2, -- the target's height in studs (R15 and the look-dev mannequin)
	Length = 13, -- each stroke, end to end: about 2.5 body heights
	Lift = 1.2, -- the crossing sits this far above the hit point, at the upper chest
	Toward = 1.6, -- and this far toward the camera, so the X lies over the body, not behind it
	Clearance = 0.6, -- the lower arms' tips stay at least this far above the ground
	Width = 1.7, -- the bright rim's width at full size
	InkFrac = 0.55, -- the dark ink core's share of that width
	SmearLife = 0.15, -- the afterimage behind the second stroke
	Duration = 0.6,
}

-- The two arms of a stroke either side of the crossing: (upper, lower) lengths in studs. `height` is the crossing's
-- height above the ground; `drop` is how far a lower arm falls per stud of its length (cos Tilt on a level camera,
-- less when the camera looks down). The lower arm shortens just enough to clear the ground; the upper arm takes the
-- rest, so the stroke keeps its full Length.
function Hero.xArms(height: number, drop: number): (number, number)
	local x = Hero.X
	local half = x.Length / 2
	local lower = half
	if drop > 1e-3 then
		lower = math.clamp((height - x.Clearance) / drop, 0, half)
	end
	return x.Length - lower, lower
end

-- Crescent opacity (0 to 1) and wipe (0 to 1) at `t`.
function Hero.slash(t: number): (number, number)
	local x = Hero.X
	if t < 0 or t >= x.SlashLife then
		return 0, if t >= x.SlashLife then 1 else 0
	end
	local k = t / x.SlashLife
	return 1 - k * k * k, clamp01(k * 3)
end

-- The X's ink core: width scale (0 to 1) and slide (studs) at `t`.
function Hero.cross(t: number): (number, number)
	local x = Hero.X
	local after = t - x.CrossAt
	if after < 0 or after >= x.CrossLife then
		return 0, 0
	end
	if after < x.CrossHold then
		return 1, 0
	end
	local k = (after - x.CrossHold) / (x.CrossLife - x.CrossHold)
	return (1 - k) ^ 1.6, x.Slide * k
end

-- The X's jade rim: width scale and opacity at `t`.
function Hero.crossGlow(t: number): (number, number)
	local x = Hero.X
	local after = t - x.CrossAt
	if after < 0 or after >= x.GlowLife then
		return 0, 0
	end
	if after < x.CrossHold then
		return 1, 1
	end
	local k = (after - x.CrossHold) / (x.GlowLife - x.CrossHold)
	return 1 - 0.6 * k, 1 - k * k
end

-- The afterimage behind the second stroke: how far it has trailed (0 to 1) and its opacity, from the landing frame.
function Hero.crossSmear(t: number): (number, number)
	local x = Hero.X
	local after = t - x.CrossAt
	if after < 0 or after >= x.SmearLife then
		return 0, 0
	end
	local k = after / x.SmearLife
	return k, (1 - k) ^ 1.5
end

-- Dash --------------------------------------------------------------------------------------------------------------
Hero.Dash = {
	Travel = 0.22, -- seconds from start to end of the dash
	Rings = 9,
	RingBunch = 2.4, -- ring spacing tightens toward the arrival, the head (higher bunches more at the fighter)
	RingEnd = 0.97, -- the last ring sits just short of the arrival, in front of the body rather than inside it
	RingRadius = 2.1, -- a ring's radius at the head
	TailSpread = 1.55, -- and its radius scale at the tail: tight at the head, opening toward the tail
	RingLife = 0.36,
	RingGrow = 1.6, -- a ring's radius scale at the end of its life (starts at 1)
	TrailHold = 0.08, -- the trail holds this long after arrival before its tail catches up
	TrailLife = 0.3,
	BurstLife = 0.22,
	StartScale = 1.7, -- the departure burst is this much bigger than the arrival's
	Duration = 0.75,
}

-- How far along the dash the body is (0 to 1): fast out of the start, easing into the end.
function Hero.dashBody(t: number): number
	local k = clamp01(t / Hero.Dash.Travel)
	return 1 - (1 - k) ^ 3
end

-- Inverse of dashBody: the time the body passes fraction `f` of the path.
function Hero.dashPass(f: number): number
	local k = 1 - (1 - clamp01(f)) ^ (1 / 3)
	return k * Hero.Dash.Travel
end

-- Where ring `i` of `n` sits along the path (0 to 1): densest near the arrival, spreading toward the start.
function Hero.dashRingAt(i: number, n: number): number
	local d = Hero.Dash
	return d.RingEnd * (1 - (1 - (i - 0.5) / n) ^ d.RingBunch)
end

-- Ring `i` of `n`'s radius (studs, before it grows): RingRadius at the head, opening to TailSpread times that at the tail.
function Hero.dashRingSize(i: number, n: number): number
	local d = Hero.Dash
	local fromHead = 1 - Hero.dashRingAt(i, n) / d.RingEnd
	return d.RingRadius * (1 + (d.TailSpread - 1) * fromHead)
end

-- Ring `i` of `n`: radius scale, opacity (0 means not drawn) and spin (radians) at `t`. A ring appears the frame the
-- body passes it, at full opacity, then grows and fades.
function Hero.dashRing(i: number, n: number, t: number): (number, number, number)
	local d = Hero.Dash
	local born = Hero.dashPass(Hero.dashRingAt(i, n))
	local age = t - born
	if age < 0 or age >= d.RingLife then
		return 1, 0, 0
	end
	local k = age / d.RingLife
	local grow = 1 + (d.RingGrow - 1) * (1 - (1 - k) ^ 2)
	return grow, 1 - k * k, age * 9 + i * 1.1
end

-- The wind trail along the path: head and tail as fractions of the path, and opacity.
function Hero.dashTrail(t: number): (number, number, number)
	local d = Hero.Dash
	if t < 0 then
		return 0, 0, 0
	end
	local head = Hero.dashBody(t)
	local settle = t - d.Travel - d.TrailHold
	if settle <= 0 then
		return head, 0, 1
	end
	local k = clamp01(settle / d.TrailLife)
	return head, 1 - (1 - k) ^ 2, 1 - k
end

-- Start and end bursts: scale and opacity, peak on their first frame.
function Hero.dashBurst(age: number): (number, number)
	local life = Hero.Dash.BurstLife
	if age < 0 or age >= life then
		return 0, 0
	end
	local k = age / life
	return 1 + 0.5 * k, (1 - k) ^ 1.5
end

-- Ascend ------------------------------------------------------------------------------------------------------------
Hero.Ult = {
	Charge = 1.2, -- the seal draws and the picture dims; the pillar erupts at this time
	Collapse = 3.0, -- the pillar starts to thin
	CollapseLife = 0.6,
	Duration = 4.0,
	Dim = 0.14, -- how far the picture darkens while charging (value, not a tint)
	Desaturate = 0.35,
	RingFrom = 9, -- the spiral ribbons' radius: held 18 studs across for most of the charge (brief 9 Dec: 15 to 20)...
	RingTo = 3, -- ...then pulled in to this at the burst
	Close = 0.72, -- the fraction of the charge after which the vortex pulls in
	Ribbons = 6,
	RiseTo = 3, -- the ribbons climb to chest height over the charge
	Vortex = 9, -- the camera-facing spiral's radius while it holds (18 studs across)
	VortexY = 6.5, -- its centre's height: it stands round the caster, its lower third sunk in the ground, and fills the frame
	FlashLift = 0.12, -- the burst's picture lift: this cap, for FlashFrames only (no fade tail); it only cancels the dim
	FlashFrames = 2,
	Overshoot = 1.12, -- the pillar's width on its first tenth of a second
	ShockLife = 0.55,
	ShockTo = 26,
}

-- Charge fill (0 to 1), eased so the end of the charge rushes.
function Hero.ultCharge(t: number): number
	local k = clamp01(t / Hero.Ult.Charge)
	return k * k
end

-- Picture dim and desaturation (0 to 1 of the caps) over the whole ultimate.
function Hero.ultDim(t: number): number
	local u = Hero.Ult
	if t < 0 or t >= u.Duration then
		return 0
	end
	if t < u.Charge then
		return clamp01(t / u.Charge) ^ 0.7
	end
	if t < u.Collapse then
		return 1
	end
	return 1 - clamp01((t - u.Collapse) / (u.Duration - u.Collapse))
end

-- The pillar: width scale and opacity at `t` (0 before the burst). Full on the burst frame.
function Hero.pillar(t: number): (number, number)
	local u = Hero.Ult
	local after = t - u.Charge
	if after < 0 or t >= u.Collapse + u.CollapseLife then
		return 0, 0
	end
	if t < u.Collapse then
		-- Burst overshoot for a tenth of a second, then a steady roar.
		return if after < 0.1 then u.Overshoot else 1, 1
	end
	local k = (t - u.Collapse) / u.CollapseLife
	return (1 - k) ^ 2, 1 - k
end

-- A blade strand's flicker (0.4 to 1) so the pillar churns; `phase` gives each strand its own.
function Hero.strand(t: number, phase: number): number
	return 0.4 + 0.6 * math.abs(math.sin(t * 11 + phase * 6.283))
end

-- How far the vortex has pulled in (0 while it holds, 1 at the burst), eased so the end rushes.
local function ultClose(t: number): number
	local u = Hero.Ult
	local k = clamp01((t / u.Charge - u.Close) / (1 - u.Close))
	return k * k
end

-- The spiral ribbons' radius during the charge (nil when not drawn): RingFrom, a slow breath in, then the pull to RingTo.
function Hero.ultRing(t: number): number?
	local u = Hero.Ult
	if t < 0 or t >= u.Charge then
		return nil
	end
	local hold = u.RingFrom * (1 - 0.06 * clamp01(t / (u.Charge * u.Close)))
	return hold + (u.RingTo - hold) * ultClose(t)
end

-- The camera-facing vortex: radius (studs), opacity and spin (radians) at `t`; opacity 0 when not drawn. It swells in
-- over a quarter second, holds Vortex across, spins faster through the charge and folds into the core at the burst.
function Hero.ultVortex(t: number): (number, number, number)
	local u = Hero.Ult
	if t < 0 or t >= u.Charge then
		return 0, 0, 0
	end
	local k = t / u.Charge
	local grow = 1 - (1 - clamp01(t / 0.25)) ^ 2
	local close = ultClose(t)
	local radius = u.Vortex * (0.75 + 0.25 * grow) * (1 - 0.8 * close)
	return radius, grow * (1 - 0.5 * close), t * 2.5 + k * k * 9
end

-- The burst's picture lift: FlashLift for FlashFrames frames from the burst, else 0.
function Hero.ultFlash(t: number): number
	local u = Hero.Ult
	local after = t - u.Charge
	return if after >= 0 and after < u.FlashFrames * FRAME then u.FlashLift else 0
end

-- The shock ring after the burst: radius and opacity.
function Hero.ultShock(t: number): (number, number)
	local u = Hero.Ult
	local after = t - u.Charge
	if after < 0 or after >= u.ShockLife then
		return 0, 0
	end
	local k = after / u.ShockLife
	return 4 + (u.ShockTo - 4) * (1 - (1 - k) ^ 3), 1 - k
end

return Hero

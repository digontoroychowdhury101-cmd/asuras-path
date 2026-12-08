--!strict
-- ModuleScript: ReplicatedStorage/StylVfxProto/Shared/WaveLook
-- What a wave telegraph (a spec with a Speed, such as ColossalHammer) draws on one frame. It changes only how the
-- wave looks; the timing and the hit rule stay in SlamTelegraph.
-- The agy review of 8 Dec (captures/agy-review-video2.md) found the old look hid the wave: one red disc filled the
-- whole radius, still covered about 70% of the view while the front ran, and the cream front matched the sand. The
-- new look draws only what can still hurt:
--   Origin: a disc at the boss's feet that fills to OriginRadius on the impact frame, which is when the front leaves
--     it (the slam's rule: the fill reaching its ring is the hit). It clears as the front's inner edge leaves the
--     centre (Front = Band, about 7 frames), so it never shades ground behind the front.
--   Ahead: a faint band of the fill colour from the front's outer edge to the radius: the ground the front has yet
--     to cross. Behind the front nothing is drawn, because that ground is safe.
--   Front: the struck band itself, from max(0, Front - Band) to min(Radius, Front + Band) exactly as
--     SlamTelegraph.waveStruck reads it, near opaque, in the ground's fill colour (dark crimson on sand and snow,
--     light red elsewhere), so it never takes the colour of the ground it crosses.
-- A second agy review (8 Dec 14:30, work/styl-vfx/agy-review-wave-code.md) found the first version drew the front
-- past both clamps (at radius 1 near the centre, and up to Radius + Band at the end) and let the origin disc shade
-- ground behind the front until frame 126; this version follows the hit rule's clamps and clears the disc sooner.
-- Like the other shared modules it requires nothing, so Roblox and the Luau CLI load it the same way.
local Look = {}

-- SlamTelegraph.WaveBand: the front strikes this many studs either side of where it has reached.
Look.Band = 3
-- The origin disc's radius: as wide as the drawn front, so on the impact frame the front starts from its edge.
Look.OriginRadius = 2 * Look.Band
-- The ahead band's opacity for each fill style. The 20b phone stills (8 Dec 15:28) showed the first value (0.6 of
-- the fill's onset opacity, 0.13 bright and 0.21 dark) turning grass olive-brown over half the view; agy's 20b
-- review asked for 0.10 on dark ground and 0.18 on sand and snow, where the dark fill sits on light ground.
Look.AheadOpacity = table.freeze({ Bright = 0.10, Dark = 0.18 })
Look.FrontOpacity = 0.9
-- A thin flat ring at the origin's edge: the target the windup disc fills to. On sand and snow the growing disc
-- alone did not read at phone size (20b). It clears with the disc.
Look.OriginRingWidth = 0.6
Look.OriginRingOpacity = 0.95
-- The warning rings at the wave's full radius are drawn this much thinner than a slam's: on a wave they only bound
-- the area, and at full width they competed with the front (20b).
Look.RimScale = 0.6

export type Frame = {
	Origin: { Radius: number, Opacity: number },
	OriginRing: { Radius: number, Width: number, Opacity: number },
	Ahead: { Inner: number, Outer: number, Opacity: number },
	Front: { Radius: number, Width: number, Opacity: number },
}

-- The wave's look for spec `spec`, sample `s` (SlamTelegraph.sample) and ground fill `fill` (GroundTone). Returns
-- nil for a spec without a Speed: a slam keeps its full-radius fill, drawn by RobloxDraw as before.
function Look.frame(spec: any, s: any, fill: any): Frame?
	if spec.Speed == nil then
		return nil
	end
	local radius: number = spec.Radius
	local band = Look.Band
	local live = 1 - s.Fade
	local windup = s.Phase == "Windup"
	-- A wave narrower than the origin disc keeps the disc inside its radius.
	local origin = math.min(Look.OriginRadius, radius)
	-- The disc clears as the front's inner edge leaves the centre: ground behind the front is never shaded.
	local clear = if windup then 1 else math.clamp(1 - s.Front / band, 0, 1)
	local inner = if windup then origin else math.max(origin, s.Front + band)
	-- The struck band, clamped as SlamTelegraph.waveStruck clamps it.
	local frontIn = math.max(0, s.Front - band)
	local frontOut = math.min(radius, s.Front + band)
	local running = s.Phase == "Active" and s.Front < radius and live > 0 and frontOut > frontIn
	return {
		Origin = {
			Radius = origin * s.Fill,
			Opacity = if s.Fill > 0 then (fill.Base + fill.Gain * s.Fill) * live * clear else 0,
		},
		-- Drawn just inside the disc's edge, so it never reaches past the origin or the wave's radius.
		OriginRing = {
			Radius = origin - math.min(Look.OriginRingWidth, origin) / 2,
			Width = math.min(Look.OriginRingWidth, origin),
			Opacity = if s.Fill > 0 then Look.OriginRingOpacity * live * clear else 0,
		},
		Ahead = {
			Inner = math.min(inner, radius),
			Outer = radius,
			Opacity = if inner < radius then (if fill.Style == "Dark" then Look.AheadOpacity.Dark else Look.AheadOpacity.Bright) * s.Edge else 0,
		},
		Front = {
			Radius = if running then (frontIn + frontOut) / 2 else math.max(1, s.Front),
			Width = if running then frontOut - frontIn else 2 * band,
			Opacity = if running then Look.FrontOpacity * live else 0,
		},
	}
end

return table.freeze(Look)

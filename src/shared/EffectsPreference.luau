--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/EffectsPreference
-- The one shared switch for comfort and decoration. Decoration thins out during active fights so
-- telegraphs, damage numbers and counter prompts stay dominant; "reduced effects" thins it further
-- everywhere (screen petals, drifting ash, particle density). Batch 25 adds reduced motion (camera
-- shake/kick and scripted camera moves), reduced flashes (screen blooms and impact flashes) and a
-- text scale. Warnings and hit feedback are never removed by these, only calmed. The values are
-- persisted in profile.settings.comfort (ProfileSchema) and applied by the bootstrap; `sanitize`
-- is the single validator for both sides.
local Effects = {}

export type Prefs = { ReducedEffects: boolean, ReducedMotion: boolean, ReducedFlashes: boolean, TextScale: number, ReducedOtherLooks: boolean }

-- Share of the authored decorative density that stays visible.
Effects.Decor = table.freeze({ Explore = 1, Combat = 0.25, ReducedExplore = 0.3, ReducedCombat = 0 })
-- Decorative petals lose contrast in fights as well as count.
Effects.CombatContrast = 0.45
Effects.TextScales = table.freeze({ 1, 1.15, 1.3 })
Effects.FlashFloor = 0.35 -- reduced flashes keep this share of a bloom's strength (still visible)
Effects.MotionFloor = 0.25 -- reduced motion keeps this share of shake / kick (impacts still felt)
-- Nothing may flash or strobe. Effects split into two tiers:
-- 1. Flashes, pulses and transient overlays share LuminanceCap (0.05, half of WCAG's 0.10) with
--    eased ramps of at least MinRamp (0.35 s) and geometry recuts no quicker than MinRecut (0.35 s).
-- 2. Slow, non-reversing scene mood grades and dissolves share MoodLuminanceCap (0.55) with eased
--    ramps of at least MoodMinRamp (0.40 s), MoodMinHold (1.0 s) before reversing luminance
--    direction, and neutral/daylight linearised red ratio at most MoodRedCeiling (0.75).
Effects.LuminanceCap = 0.05
Effects.MinRamp = 0.35
Effects.Steepest = 2.4 / 1.055 -- steepest rise of relative luminance per unit of display value (sRGB at white)
Effects.MoodLuminanceCap = 0.55
Effects.MoodMinRamp = 0.40
Effects.MoodMinHold = 1.0
Effects.MoodRedCeiling = 0.75
Effects.MinRecut = 0.35
-- ReducedOtherLooks (19 Dec): other players' bloodline looks drawn dimmer; the row shows only while bloodlines are on.
Effects.Default = table.freeze({ ReducedEffects = false, ReducedMotion = false, ReducedFlashes = false, TextScale = 1, ReducedOtherLooks = false })

local prefs: Prefs = table.clone(Effects.Default) :: Prefs
local listeners: { (boolean) -> () } = {}

-- Accepts anything (a saved table, a client packet) and returns valid preferences.
function Effects.sanitize(raw: any): Prefs
	local source = if type(raw) == "table" then raw else {}
	local scale = 1
	for _, allowed in Effects.TextScales do
		if source.TextScale == allowed then scale = allowed end
	end
	return {
		ReducedEffects = source.ReducedEffects == true,
		ReducedMotion = source.ReducedMotion == true,
		ReducedFlashes = source.ReducedFlashes == true,
		TextScale = scale,
		ReducedOtherLooks = source.ReducedOtherLooks == true,
	}
end

function Effects.get(): Prefs
	return table.clone(prefs)
end

-- Applies a (partial) preference table; listeners hear about any change.
function Effects.set(partial: any)
	local merged = table.clone(prefs) :: any
	if type(partial) == "table" then
		for key, value in partial do merged[key] = value end
	end
	local nextPrefs = Effects.sanitize(merged)
	local changed = false
	for key, value in nextPrefs :: any do
		if (prefs :: any)[key] ~= value then changed = true end
	end
	if not changed then return end
	prefs = nextPrefs
	for _, listener in table.clone(listeners) do
		task.spawn(listener, prefs.ReducedEffects)
	end
end

function Effects.reduced(): boolean
	return prefs.ReducedEffects
end

function Effects.setReduced(value: boolean)
	Effects.set({ ReducedEffects = value })
end

function Effects.reducedMotion(): boolean
	return prefs.ReducedMotion
end

function Effects.reducedFlashes(): boolean
	return prefs.ReducedFlashes
end

function Effects.textScale(): number
	return prefs.TextScale
end

-- Listener receives the reduced-effects flag; read the other getters inside it as needed.
function Effects.onChanged(listener: (boolean) -> ()): () -> ()
	table.insert(listeners, listener)
	return function()
		local index = table.find(listeners, listener)
		if index then
			table.remove(listeners, index)
		end
	end
end

-- Decorative density multiplier (0..1) for the current situation.
function Effects.decor(engaged: boolean): number
	local d = Effects.Decor
	if prefs.ReducedEffects then
		return if engaged then d.ReducedCombat else d.ReducedExplore
	end
	return if engaged then d.Combat else d.Explore
end

-- Screen bloom / flash strength after the comfort setting.
function Effects.flash(strength: number): number
	return if prefs.ReducedFlashes then strength * Effects.FlashFloor else strength
end

-- Most a colour grade (ColorCorrectionEffect channels) can move any pixel's relative luminance.
-- Brightness and tint shift display values directly, contrast at most half as far (it pivots on
-- mid-grey), and saturation moves luminance at most 0.7 per unit (saturated greens).
function Effects.gradeAmplitude(grade: { [string]: any }): number
	local tint = grade.TintColor
	local darkening = if tint then 0.2126 * math.abs(1 - tint.R) + 0.7152 * math.abs(1 - tint.G) + 0.0722 * math.abs(1 - tint.B) else 0
	local shift = math.abs(grade.Brightness or 0) + math.abs(grade.Contrast or 0) / 2 + darkening
	return Effects.Steepest * shift + 0.7 * math.abs(grade.Saturation or 0)
end

-- Display-space ColorCorrectionEffect model (WCAG 2.1 sRGB linearisation) for slow mood grades.
local MOOD_PROBES = table.freeze({ 0, 0.1, 0.25, 0.4, 0.5, 0.6, 0.75, 0.85, 0.9, 0.95, 0.97, 0.98, 0.99, 0.995, 1 })

local function linear(v: number): number
	local c = math.clamp(v, 0, 1)
	return if c <= 0.04045 then c / 12.92 else ((c + 0.055) / 1.055) ^ 2.4
end

local PROBE_LIN: { number } = {}
for i, v in MOOD_PROBES do
	PROBE_LIN[i] = linear(v)
end

local function luminanceOf(r: number, g: number, b: number): number
	return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
end

local function redRatioOf(r: number, g: number, b: number): number
	local rl, gl, bl = linear(r), linear(g), linear(b)
	local total = rl + gl + bl
	return if total > 0 then rl / total else 0
end

local function unpackGrade(grade: { [string]: any }): (number, number, number, number, number, number)
	local tint = grade.TintColor
	return grade.Brightness or 0,
		1 + (grade.Contrast or 0),
		1 + (grade.Saturation or 0),
		if tint then tint.R else 1,
		if tint then tint.G else 1,
		if tint then tint.B else 1
end

local function applyGrade(r: number, g: number, b: number, br: number, ct: number, sat: number, tr: number, tg: number, tb: number): (number, number, number)
	local r1 = ((r + br) - 0.5) * ct + 0.5
	local g1 = ((g + br) - 0.5) * ct + 0.5
	local b1 = ((b + br) - 0.5) * ct + 0.5
	local luma = 0.299 * r1 + 0.587 * g1 + 0.114 * b1
	return math.clamp((luma + (r1 - luma) * sat) * tr, 0, 1),
		math.clamp((luma + (g1 - luma) * sat) * tg, 0, 1),
		math.clamp((luma + (b1 - luma) * sat) * tb, 0, 1)
end

local MID_GREY = 128 / 255
local DAY_R, DAY_G, DAY_B = 230 / 255, 230 / 255, 225 / 255
local MID_GREY_LUM = luminanceOf(MID_GREY, MID_GREY, MID_GREY)

local N_PROBES = #MOOD_PROBES
local LEVELS_A: { number } = table.create(N_PROBES, 0)
local LEVELS_B: { number } = table.create(N_PROBES, 0)

-- Each probe level after a grade's brightness and contrast; all three channels share these.
local function levels(out: { number }, br: number, ct: number): { number }
	for i, v in MOOD_PROBES do
		out[i] = ((v + br) - 0.5) * ct + 0.5
	end
	return out
end

-- Worst |delta L| over the probe cube between grade A (levels `la`) and grade B (levels `lb`), or
-- between A and the ungraded probe when `lb` is nil. This is applyGrade, linear and luminanceOf
-- unrolled, with the same operations in the same order, so results match exactly. A settle tests
-- many candidate grades and each test visits all 3,375 probes. Five calls per probe cost a Blazing
-- Sun cast about 0.2 s of one frame.
local function worstOver(la: { number }, sa: number, ra: number, ga: number, ba: number,
	lb: { number }?, sb: number, rb: number, gb: number, bb: number): number
	local worst = 0
	for ir = 1, N_PROBES do
		local ar = la[ir]
		local bR = if lb then lb[ir] else 0
		local refR = 0.2126 * PROBE_LIN[ir]
		for ig = 1, N_PROBES do
			local ag = la[ig]
			local aRG = 0.299 * ar + 0.587 * ag
			local bG = if lb then lb[ig] else 0
			local bRG = 0.299 * bR + 0.587 * bG
			local refRG = refR + 0.7152 * PROBE_LIN[ig]
			for ib = 1, N_PROBES do
				local ab = la[ib]
				local luma = aRG + 0.114 * ab
				local x = (luma + (ar - luma) * sa) * ra
				local y = (luma + (ag - luma) * sa) * ga
				local z = (luma + (ab - luma) * sa) * ba
				x = if x <= 0 then 0 elseif x >= 1 then 1 else x
				y = if y <= 0 then 0 elseif y >= 1 then 1 else y
				z = if z <= 0 then 0 elseif z >= 1 then 1 else z
				local lum = 0.2126 * (if x <= 0.04045 then x / 12.92 else ((x + 0.055) / 1.055) ^ 2.4)
					+ 0.7152 * (if y <= 0.04045 then y / 12.92 else ((y + 0.055) / 1.055) ^ 2.4)
					+ 0.0722 * (if z <= 0.04045 then z / 12.92 else ((z + 0.055) / 1.055) ^ 2.4)
				local ref: number
				if lb then
					local bB = lb[ib]
					local bLuma = bRG + 0.114 * bB
					local u = (bLuma + (bR - bLuma) * sb) * rb
					local v = (bLuma + (bG - bLuma) * sb) * gb
					local w = (bLuma + (bB - bLuma) * sb) * bb
					u = if u <= 0 then 0 elseif u >= 1 then 1 else u
					v = if v <= 0 then 0 elseif v >= 1 then 1 else v
					w = if w <= 0 then 0 elseif w >= 1 then 1 else w
					ref = 0.2126 * (if u <= 0.04045 then u / 12.92 else ((u + 0.055) / 1.055) ^ 2.4)
						+ 0.7152 * (if v <= 0.04045 then v / 12.92 else ((v + 0.055) / 1.055) ^ 2.4)
						+ 0.0722 * (if w <= 0.04045 then w / 12.92 else ((w + 0.055) / 1.055) ^ 2.4)
				else
					ref = refRG + 0.0722 * PROBE_LIN[ib]
				end
				local d = math.abs(lum - ref)
				if d > worst then worst = d end
			end
		end
	end
	return worst
end

-- Evaluates worst-pixel modelled |delta L|, peak linearised red ratio across neutral mid-grey and
-- bright daylight probes, and signed mid-grey luminance delta. When `fromGrade` is supplied, delta
-- is measured from `fromGrade` to `grade` rather than from neutral.
function Effects.moodDelta(grade: { [string]: any }, fromGrade: { [string]: any }?): (number, number, number)
	local br, ct, sat, tr, tg, tb = unpackGrade(grade)
	local mr, mg, mb = applyGrade(MID_GREY, MID_GREY, MID_GREY, br, ct, sat, tr, tg, tb)
	local dr, dg, db = applyGrade(DAY_R, DAY_G, DAY_B, br, ct, sat, tr, tg, tb)
	local redRatio = math.max(redRatioOf(mr, mg, mb), redRatioOf(dr, dg, db))
	if fromGrade then
		local fbr, fct, fsat, ftr, ftg, ftb = unpackGrade(fromGrade)
		local fmr, fmg, fmb = applyGrade(MID_GREY, MID_GREY, MID_GREY, fbr, fct, fsat, ftr, ftg, ftb)
		local worst = worstOver(levels(LEVELS_A, br, ct), sat, tr, tg, tb, levels(LEVELS_B, fbr, fct), fsat, ftr, ftg, ftb)
		return worst, redRatio, luminanceOf(mr, mg, mb) - luminanceOf(fmr, fmg, fmb)
	end
	if br == 0 and ct == 1 and sat == 1 and tr == 1 and tg == 1 and tb == 1 then
		return 0, redRatio, 0
	end
	return worstOver(levels(LEVELS_A, br, ct), sat, tr, tg, tb, nil, 1, 1, 1, 1), redRatio, luminanceOf(mr, mg, mb) - MID_GREY_LUM
end

-- Camera shake / kick magnitude after the comfort setting.
function Effects.motion(magnitude: number): number
	return if prefs.ReducedMotion then magnitude * Effects.MotionFloor else magnitude
end

return table.freeze(Effects)

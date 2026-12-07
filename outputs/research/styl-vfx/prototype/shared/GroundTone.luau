--!strict
-- ModuleScript: ReplicatedStorage/StylVfxProto/Shared/GroundTone
-- Picks the telegraph fill for the ground under a slam. The half-clear Neon red fill read at 2.8 to 3.4:1 on grass,
-- clay and basalt in the phone captures, but fell to 1.3:1 on sand and 1.6:1 on snow, where it turns pink (RECIPE.md,
-- "Readability"). Ground brighter than LightGround therefore gets a dark crimson fill, lit like the ground and laid on
-- thicker, so its brightness differs from the ground for every kind of colour vision. Colours are 0-255 sRGB.
-- The bright fill was then lightened from (220, 35, 52) to (255, 72, 60): grass, most of the overworld floor, read
-- only 2.83:1 against the old red, and no opacity could fix it, since even pure red tops out near 3.4:1 there.
local Tone = {}

-- Relative luminance of the ground's base colour above which the dark fill is used. Calibrated on the sandbox grounds:
-- basalt 0.02, clay 0.09 and grass 0.11 kept the bright fill readable; sand 0.44 and snow 0.89 did not.
Tone.LightGround = 0.2

export type Fill = {
	Style: "Bright" | "Dark",
	R: number,
	G: number,
	B: number,
	Material: string,
	-- Opacity at the start of the windup and what the full fill adds: opacity = Base + Gain * fill.
	Base: number,
	Gain: number,
}

Tone.Bright = table.freeze({ Style = "Bright", R = 255, G = 72, B = 60, Material = "Neon", Base = 0.22, Gain = 0.25 }) :: Fill
Tone.Dark = table.freeze({ Style = "Dark", R = 122, G = 14, B = 26, Material = "SmoothPlastic", Base = 0.35, Gain = 0.5 }) :: Fill

local function linear(channel: number): number
	local c = math.clamp(channel, 0, 255) / 255
	return if c <= 0.04045 then c / 12.92 else ((c + 0.055) / 1.055) ^ 2.4
end

-- WCAG relative luminance, 0 for black and 1 for white.
function Tone.luminance(r: number, g: number, b: number): number
	return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
end

-- WCAG contrast ratio between two luminances, from 1 to 21.
function Tone.contrast(a: number, b: number): number
	local high, low = math.max(a, b), math.min(a, b)
	return (high + 0.05) / (low + 0.05)
end

-- The fill for ground of this base colour. No ground (nil) keeps the bright fill.
function Tone.fill(r: number?, g: number?, b: number?): Fill
	if r == nil or g == nil or b == nil then
		return Tone.Bright
	end
	return if Tone.luminance(r, g, b) >= Tone.LightGround then Tone.Dark else Tone.Bright
end

-- Luminance contrast of a full fill against the ground, mixing the two by the fill's opacity in linear light. It
-- ignores lighting and Neon's glow, so it ranks fills; the phone captures are the measurement.
function Tone.predicted(fill: Fill, r: number, g: number, b: number): number
	local alpha = math.clamp(fill.Base + fill.Gain, 0, 1)
	local ground = Tone.luminance(r, g, b)
	local mixed = alpha * Tone.luminance(fill.R, fill.G, fill.B) + (1 - alpha) * ground
	return Tone.contrast(mixed, ground)
end

-- Contrast of a full bright (Neon) fill over dark ground, given the luminance the ground renders at. Over dark ground
-- the half-clear Neon fill renders as roughly its own colour (phone captures, 8 Dec: (220, 35, 52) rendered as about
-- (225, 31, 23)), so the ratio is the fill's luminance against the ground's. Calibrated against those captures: grass
-- 2.79 modelled against 2.83 measured, basalt 3.41 against 3.42, clay 3.28 against 3.35.
function Tone.predictedNeon(fill: Fill, renderedGround: number): number
	return Tone.contrast(Tone.luminance(fill.R, fill.G, fill.B), renderedGround)
end

return Tone

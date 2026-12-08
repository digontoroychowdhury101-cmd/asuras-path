--!strict
export type Answer = "Deflect" | "Dodge" | "Clear"
export type Shape = "ClosedRing" | "BrokenRing" | "BarredRing"
export type Mark = { read Shape: Shape, read RGB: { number }, read SoundKey: string, read FadeIn: number, read FadeOut: number }

export type Ramp = { Weight: number, Target: number, From: number, Elapsed: number, Seconds: number }

local MIN_RAMP = 0.35
local MARK_SIZE = 56
local ThreatCode = {
	ATTRIBUTE_NAME = "ThreatAnswer",
	MARK_ANSWER_ATTRIBUTE = "ThreatMarkAnswer",
	MARK_SHAPE_ATTRIBUTE = "ThreatMarkShape",
	MARK_SIZE = MARK_SIZE,
	MARK_PIXELS = MARK_SIZE * MARK_SIZE,
}

local function mark(shape: Shape, rgb: { number }, soundKey: string): Mark
	return table.freeze({ Shape = shape, RGB = table.freeze(rgb), SoundKey = soundKey, FadeIn = MIN_RAMP, FadeOut = MIN_RAMP })
end

ThreatCode.Marks = table.freeze({
	Deflect = mark("ClosedRing", { 226, 176, 83 }, "TelegraphDeflect"), -- ElevenLabs, 8 Dec 2026 (SFX_AUDITIONS.md)
	Dodge = mark("BrokenRing", { 244, 241, 230 }, "ShenJadeChime"),
	Clear = mark("BarredRing", { 156, 153, 148 }, "BasinGong"),
} :: { [Answer]: Mark })

function ThreatCode.answer(value: unknown): Answer?
	if value == "Deflect" or value == "Dodge" or value == "Clear" then
		return value
	end
	return nil
end

-- Photosensitivity depends on the screen area that changes. Sum the fixed pixel bounds of all marks, including overlaps.
function ThreatCode.markAreaFraction(count: number, viewportX: number, viewportY: number): number
	if count == 0 then return 0 end
	if viewportX <= 0 or viewportY <= 0 then return math.huge end
	return count * ThreatCode.MARK_PIXELS / (viewportX * viewportY)
end

function ThreatCode.opacityCap(areaFraction: number, flashCap: number, steepest: number): number
	if areaFraction == 0 then return 1 end
	return math.min(1, flashCap / (steepest * areaFraction))
end

-- A cosine ramp over T seconds rises at most pi/2 * delta / T per second. Stretching T with the
-- size of the change keeps every ramp at or below the linear rate of 1 / MIN_RAMP, and no ramp,
-- however small the change, is shorter than MIN_RAMP.
function ThreatCode.rampSeconds(delta: number): number
	return math.max(MIN_RAMP, MIN_RAMP * math.pi / 2 * math.abs(delta))
end

function ThreatCode.newRamp(value: number): Ramp
	return { Weight = value, Target = value, From = value, Elapsed = 0, Seconds = MIN_RAMP }
end

-- Eases toward goal over a fixed length. A new goal restarts the ramp from `current`, the value
-- on screen, so a clamped or interrupted fade continues from where it shows. Returns the value
-- and whether the ramp has finished.
function ThreatCode.easeTo(ramp: Ramp, goal: number, current: number, dt: number): (number, boolean)
	if ramp.Target ~= goal then
		ramp.Target, ramp.From, ramp.Elapsed = goal, current, 0
		ramp.Seconds = ThreatCode.rampSeconds(goal - current)
	end
	ramp.Elapsed = math.min(ramp.Seconds, ramp.Elapsed + math.max(0, dt))
	local eased = 0.5 - 0.5 * math.cos(math.pi * ramp.Elapsed / ramp.Seconds)
	ramp.Weight = if ramp.Elapsed >= ramp.Seconds then ramp.Target else ramp.From + (ramp.Target - ramp.From) * eased
	return ramp.Weight, ramp.Elapsed >= ramp.Seconds
end

return table.freeze(ThreatCode)

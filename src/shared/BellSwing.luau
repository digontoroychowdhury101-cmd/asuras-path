--!strict
local BellSwing = {}

BellSwing.swingTargetName = "Swing"

function BellSwing.isSwingTarget(className: string, name: string): boolean
	return className == "Model" and name == BellSwing.swingTargetName
end

-- Pass direct children and an identity reader so the lookup also works with CLI fixtures.
function BellSwing.resolveSwingTarget<T>(model: T, children: { T }, identity: (T) -> (string, string)): T
	for _, child in children do
		if BellSwing.isSwingTarget(identity(child)) then
			return child
		end
	end
	return model
end

export type Defaults = {
	read maxAngle: number,
	read period: number,
	read damping: number,
	read strikeAngle: number,
	read soundRollOff: number,
}

local defaults: { [string]: Defaults } = {
	GreatBell = table.freeze({ maxAngle = 32, period = 3.4, damping = 14, strikeAngle = 18, soundRollOff = 900 }),
	MourningBell = table.freeze({ maxAngle = 24, period = 1.7, damping = 7, strikeAngle = 12, soundRollOff = 300 }),
}
BellSwing.DEFAULTS = table.freeze(defaults)

local REST_ANGLE = 0.3

function BellSwing.defaultsFor(bellId: string): Defaults?
	return defaults[bellId]
end

function BellSwing.amplitudeAt(t: number, amplitude: number, damping: number): number
	return math.abs(amplitude) * math.exp(-math.max(t, 0) / damping)
end

function BellSwing.angle(t: number, amplitude: number, period: number, damping: number): number
	local elapsed = math.max(t, 0)
	return amplitude * math.exp(-elapsed / damping) * math.sin(2 * math.pi * elapsed / period)
end

function BellSwing.strikes(amplitude: number, period: number, damping: number, strikeAngle: number, horizon: number): { number }
	local times: { number } = {}
	if math.abs(amplitude) < strikeAngle or amplitude == 0 then
		return times
	end

	local frequency = 2 * math.pi / period
	-- The exponential decay shifts each peak ahead of the undamped quarter-period mark.
	local phase = math.atan(frequency * damping)
	local peakRatio = math.sin(phase)
	local elapsed = phase / frequency
	while elapsed <= horizon and BellSwing.amplitudeAt(elapsed, amplitude, damping) * peakRatio >= strikeAngle do
		table.insert(times, elapsed)
		elapsed += period / 2
	end
	return times
end

function BellSwing.addRing(currentAmplitudeNow: number, maxAngle: number): number
	-- One pull adds 60% of the bell's travel, enough for the first strike from rest.
	local limit = math.max(maxAngle, 0)
	return math.min(limit, math.max(0, currentAmplitudeNow) + 0.6 * limit)
end

function BellSwing.restTime(amplitude: number, damping: number, _strikeAngle: number): number
	local envelope = math.abs(amplitude)
	if envelope <= REST_ANGLE then
		return 0
	end
	return damping * (math.log(envelope) - math.log(REST_ANGLE))
end

return BellSwing

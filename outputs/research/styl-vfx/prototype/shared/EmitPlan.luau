--!strict
-- ModuleScript: ReplicatedStorage/StylVfxProto/Shared/EmitPlan
-- Turns the Emit attributes STYL's VFX Creator writes on an emitter (EmitCount, EmitDelay, EmitDuration, EmitRepeat,
-- EmitRepeatDelay) into timed events, so authored layers play without STYL's runtime in the game.
-- Times are seconds after the layer's phase starts.
local EmitPlan = {}

export type Event = { At: number, Count: number, Duration: number }

EmitPlan.MaxRepeat = 20
EmitPlan.MaxCount = 200

local function number(value: any, fallback: number): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return fallback
	end
	return value
end

-- `rate` is the emitter's Rate: with no EmitCount, STYL bursts Rate * 0.2 particles, from 1 to 50.
-- `density` thins the burst for comfort settings but never below one particle, since it carries the hit read.
function EmitPlan.events(attrs: { [string]: any }, rate: number?, density: number?): { Event }
	local count: number
	if attrs.EmitCount == nil then
		count = math.clamp(math.floor(number(rate, 0) * 0.2 + 0.5), 1, 50)
	else
		count = math.clamp(math.floor(number(attrs.EmitCount, 0)), 0, EmitPlan.MaxCount)
	end
	if count > 0 then
		count = math.max(1, math.floor(count * math.clamp(number(density, 1), 0, 1) + 0.5))
	end
	local delay = math.max(0, number(attrs.EmitDelay, 0))
	local duration = math.max(0, number(attrs.EmitDuration, 0))
	local repeats = math.clamp(math.floor(number(attrs.EmitRepeat, 0)), 0, EmitPlan.MaxRepeat)
	local gap = math.max(0, number(attrs.EmitRepeatDelay, 0))
	local out: { Event } = {}
	for i = 0, repeats do
		table.insert(out, { At = delay + i * gap, Count = count, Duration = duration })
	end
	return out
end

-- Seconds after the phase starts until the last particle of these events can still be on screen.
function EmitPlan.length(events: { Event }, lifetimeMax: number): number
	local last = 0
	for _, event in events do
		last = math.max(last, event.At + event.Duration + math.max(0, number(lifetimeMax, 0)))
	end
	return last
end

-- Particles the events put on screen; an EmitDuration window adds Rate particles a second.
function EmitPlan.particles(events: { Event }, rate: number?): number
	local total = 0
	for _, event in events do
		total += event.Count + math.floor(math.max(0, number(rate, 0)) * event.Duration + 0.5)
	end
	return total
end

return table.freeze(EmitPlan)

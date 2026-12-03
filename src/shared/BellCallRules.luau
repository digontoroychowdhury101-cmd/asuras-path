--!strict
export type Call = "Danger" | "Rest" | "LookHere"
export type Bucket = { tokens: number, time: number }

local CAPACITY = 3
local REFILL = 0.5
local RANGE = 60
local calls: { Call } = { "Danger", "Rest", "LookHere" }
local display: { [string]: string } = { Danger = "Danger", Rest = "Rest", LookHere = "Look here" }
local Rules = {
	Calls = table.freeze(calls),
	Display = table.freeze(display),
	MaxRange = RANGE,
}

local function finite(value: number): boolean
	return value == value and math.abs(value) < math.huge
end

function Rules.validate(call: unknown, position: unknown, callerPosition: Vector3?): (boolean, string)
	if type(call) ~= "string" or not display[call] then
		return false, "call"
	end
	if call ~= "LookHere" then
		return position == nil, if position == nil then "" else "position"
	end
	if typeof(position) ~= "Vector3" or not finite(position.X) or not finite(position.Y) or not finite(position.Z) then
		return false, "position"
	end
	if not callerPosition or not ((position - callerPosition).Magnitude <= RANGE) then
		return false, "range"
	end
	return true, ""
end

function Rules.newBucket(now: number): Bucket
	return { tokens = CAPACITY, time = now }
end

function Rules.take(bucket: Bucket, now: number): boolean
	bucket.tokens = math.min(CAPACITY, bucket.tokens + math.max(0, now - bucket.time) * REFILL)
	bucket.time = math.max(bucket.time, now)
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

return table.freeze(Rules)

--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/WetSlip
-- Wet ground under a sprint (weather, 24 Dec 2026; numbers agreed with Player feel): letting go carries the body up to 2.5 studs on, a turn lets
-- it drift up to 1.5 studs outward. Pure: MovementController asks it once a frame and decides when it may run at all (never in a dodge, guard,
-- swing or jump, never near a foe, never over an edge). The wetness is the player attribute AsuraWetness (WeatherController), nil when dry.
-- Only what the old motion had and the new one does not is carried on, and fades: a start is never held back. The body never goes faster than
-- his own sprint, or tapping and zigzagging in the rain would be the quickest way to run.
local Slip = {}

Slip.Stop, Slip.Turn = 2.5, 1.5 -- studs, at full wetness from a full sprint
Slip.Sprint = 24 * 1.4 -- CombatSettings.Movement.SprintSpeed (test_wet_slip holds them equal)
-- Share of the sprint at which slipping begins; once begun it lasts until the body has settled. Just above the fastest walk (24.2), so a
-- colossal weapon's sprint (26.9) slips too; with heavy armour on top it is too slow to, which is meant.
Slip.From = 0.73
Slip.Settled = 0.5 -- studs per second of leftover that no longer shows

export type State = { Carry: Vector3, Wanted: Vector3, Top: number } -- Top: the speed he had when the slip began

function Slip.new(): State
	return { Carry = Vector3.zero, Wanted = Vector3.zero, Top = 0 }
end

-- `wanted`: where the player steers now (MoveDirection * WalkSpeed, flat). Returns the horizontal velocity to give the body and whether it is
-- slipping. To end a slip at once (dodge, guard, attack, jump), start again with Slip.new().
function Slip.step(state: State, wanted: Vector3, wetness: number, dt: number): (Vector3, boolean)
	local was, carry = state.Wanted, state.Carry
	state.Wanted = wanted
	local speed = wanted.Magnitude
	if wetness <= 0 then
		state.Carry = Vector3.zero
		return wanted, false
	end
	if carry == Vector3.zero then state.Top = was.Magnitude end
	local top = math.max(state.Top, speed)
	if carry ~= Vector3.zero or was.Magnitude >= Slip.Sprint * Slip.From then
		local left = was
		if speed > 1e-3 then
			local ahead = wanted / speed
			local along = was:Dot(ahead)
			left = was - ahead * (if along > 0 then math.min(along, speed) else 0)
		end
		carry += left
		if carry.Magnitude > top then carry = carry.Unit * top end
	end
	local reach = (if speed < 1 then Slip.Stop else Slip.Turn) * math.min(wetness, 1)
	-- The frame gets the leftover's mean over its own length, so the studs are the same at any frame rate.
	local fade = math.max(dt, 1e-6) * Slip.Sprint / reach
	local body = wanted + carry * ((1 - math.exp(-fade)) / fade)
	if body.Magnitude > top then body = body.Unit * top end
	local slipping = carry ~= Vector3.zero
	carry *= math.exp(-fade)
	state.Carry = if carry.Magnitude < Slip.Settled then Vector3.zero else carry
	return body, slipping
end

return table.freeze(Slip)

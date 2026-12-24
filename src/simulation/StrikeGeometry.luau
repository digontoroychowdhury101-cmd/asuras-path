--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Simulation/StrikeGeometry
-- One omnidirectional strike rule for players, enemies, bosses and grounded duels (post-F26 step 2).
-- Pure numbers, so the server's weapon sweep, the client's drawn arc and every facing budget share
-- one source. Yaw follows Roblox: CFrame.Angles(0, yaw, 0).LookVector == (-sin yaw, 0, -cos yaw).
local hasScript = pcall(function()
	return script.Parent
end)
local Settings: any
if hasScript then
	Settings = require(script.Parent.Parent.Shared.CombatSettings)
else
	Settings = require("../shared/CombatSettings")
end

local Tracking = Settings.Tracking
local RATE = math.rad(Tracking.StartupTurnRate)
local TAU = math.pi * 2

export type Shape = { Arc: number, Reach: number, Lunge: number }
-- Bonus, Scale, Move and Baked say what the server sweeps: the move's baked blade at that scale and reach bonus, or the generic path.
export type Strike = { Arc: number, Reach: number, Lunge: number, Yaw: number, Start: number, Active: number, Weapon: string, Bonus: number, Scale: number, Move: string?, Baked: boolean }
export type Air = { Airborne: boolean, Attacks: number, Dodges: number, Landing: boolean }

local Geometry = {}
-- Moves wider than this sweep round the shoulder; narrower ones thrust along the facing.
Geometry.SlashArc = 40

-- States in which an actor turns freely. Guarding is not one: raising a guard out of a whiffed swing
-- must not spin the body to face a flanker (Studio, post-F26 step 2), so guards turn at the shared rate.
local FREE: { [string]: boolean } = { Idle = true, RestingAtShrine = true }
local GUARD: { [string]: boolean } = { Blocking = true, Deflecting = true, Blockstun = true }

-------------------------------------------------------------------------------------------------
-- Blade path
-------------------------------------------------------------------------------------------------

-- Local-space blade segment (hilt xyz, tip xyz) at `progress` 0..1 through the active frames. Slashes
-- sweep the authored arc left to right round the shoulder; thrusts extend along the facing. Lunge
-- and the fighter's reach bonus fold into the tip.
function Geometry.segment(shape: Shape, progress: number, bonus: number): (number, number, number, number, number, number)
	local reach = shape.Reach + bonus + shape.Lunge * 0.35 * progress
	if shape.Arc > Geometry.SlashArc then
		local angle = math.rad(shape.Arc) * (progress - 0.5)
		local x, z = math.sin(angle), -math.cos(angle)
		return x * 0.8, 0.6, z * 0.8, x * reach, 0.6, z * reach
	end
	local extension = reach * (0.55 + 0.45 * progress)
	return 0, 0.6, -0.8, 0, 0.6, -extension
end

-- How far a tall foe's blows are lowered (StrikeLow): his root rides above a player's and the generic path sweeps at the root, over
-- their heads, so it is swept where a standing player's root is (Cairn, 10 Dec 2026): R15 HipHeight 2 plus half the 2-stud root.
Geometry.StandingRoot = 3
function Geometry.drop(e: any): number
	return if e.StrikeLow and e.Humanoid then math.max(0, e.Humanoid.HipHeight + e.Root.Size.Y * 0.5 - Geometry.StandingRoot) else 0
end

-- Tip positions (local x, z) at `count` + 1 even steps through the active window: the path drawn.
function Geometry.sweep(shape: Shape, bonus: number, count: number): { { number } }
	local points = table.create(count + 1)
	for i = 0, count do
		local _, _, _, x, _, z = Geometry.segment(shape, i / count, bonus)
		points[i + 1] = { x, z }
	end
	return points
end

-------------------------------------------------------------------------------------------------
-- Facing
-------------------------------------------------------------------------------------------------

function Geometry.yaw(x: number, z: number): number?
	if x * x + z * z < 1e-10 then
		return nil
	end
	return math.atan2(-x, -z)
end

function Geometry.look(yaw: number): (number, number)
	return -math.sin(yaw), -math.cos(yaw)
end

-- Signed shortest turn from `from` to `to`, in (-pi, pi].
function Geometry.delta(from: number, to: number): number
	local d = (to - from) % TAU
	return if d > math.pi then d - TAU else d
end

-- Turn `from` toward `to` by at most `step` radians.
function Geometry.turn(from: number, to: number, step: number): number
	local d = Geometry.delta(from, to)
	if math.abs(d) <= step then
		return from + d
	end
	return from + (if d > 0 then step else -step)
end

-- Aim of a strike pressed while locked on, when the move input points at some other foe in reach.
-- `others` are foe offsets from the attacker as { x, z }, without the locked target; `lockX, lockZ` is the
-- locked target's offset. Returns the unit direction to the foe nearest the input's bearing, or nil to keep
-- the lock's aim. The lock keeps it whenever the input points at the lock at least as closely, so walking in
-- on the locked foe never turns the strike aside. Equal bearings go to the nearer foe, whatever the list order.
function Geometry.flankAim(moveX: number, moveZ: number, others: { { number } }, lockX: number?, lockZ: number?): (number?, number?)
	local move = Geometry.yaw(moveX, moveZ)
	if not move then
		return nil, nil
	end
	local cone, reach = math.rad(Tracking.FlankCone), Tracking.FlankReach
	local best, bestDistance, bestX, bestZ = math.huge, math.huge, nil, nil
	for _, offset in others do
		local x, z = offset[1], offset[2]
		local distance = math.sqrt(x * x + z * z)
		local bearing = Geometry.yaw(x, z)
		if bearing and distance <= reach then
			local off = math.abs(Geometry.delta(move, bearing))
			local ux, uz = x / distance, z / distance
			-- Ties: the nearer foe, then a fixed order on the direction itself.
			local wins = off < best - 1e-6
			if not wins and bestX and bestZ and math.abs(off - best) <= 1e-6 then
				if math.abs(distance - bestDistance) > 1e-6 then
					wins = distance < bestDistance
				elseif math.abs(ux - bestX) > 1e-6 then
					wins = ux < bestX
				else
					wins = uz < bestZ
				end
			end
			if off <= cone and wins then
				best, bestDistance, bestX, bestZ = off, distance, ux, uz
			end
		end
	end
	local lock = if lockX and lockZ then Geometry.yaw(lockX, lockZ) else nil
	if lock and math.abs(Geometry.delta(move, lock)) <= best + 1e-6 then
		return nil, nil
	end
	return bestX, bestZ
end

-- Which foe an unlocked guard faces (CombatSettings.Flow), and his bearing: the one it already faces (`kept`), else the
-- nearest within FlankReach, unless the move input points more closely at another within FlankCone. Backing away points at
-- nobody, so the guard stays where it was. `foes` are { id, x, z }, offsets from the body.
function Geometry.guardFoe(moveX: number, moveZ: number, foes: { { number } }, kept: number?): (number?, number?)
	local near, held, nearest = {}, nil :: { number }?, Tracking.FlankReach
	for _, foe in foes do
		local gap = math.sqrt(foe[2] * foe[2] + foe[3] * foe[3])
		if gap <= Tracking.FlankReach and Geometry.yaw(foe[2], foe[3]) then
			table.insert(near, foe)
			if foe[1] == kept then
				held, nearest = foe, -1
			elseif gap <= nearest then
				held, nearest = foe, gap
			end
		end
	end
	if not held then
		return nil, nil
	end
	local best = Geometry.yaw(held[2], held[3]) :: number
	local move = Geometry.yaw(moveX, moveZ)
	if move then
		local off = math.abs(Geometry.delta(move, best))
		for _, foe in near do
			local bearing = Geometry.yaw(foe[2], foe[3]) :: number
			local turn = math.abs(Geometry.delta(move, bearing))
			if turn <= math.rad(Tracking.FlankCone) and turn < off - 1e-6 then
				held, best, off = foe, bearing, turn
			end
		end
	end
	return held[1], best
end

-- Seconds a strike sent off the lock keeps the body before the server shows its windup, and how far
-- from the lock's bearing an aim must be to count as off it.
Geometry.AimHold = 0.25
Geometry.AimSlack = math.rad(5)

-- Whether a strike aimed at `aim` is aimed away from the locked foe at bearing `lock`.
function Geometry.offLock(aim: number, lock: number): boolean
	return math.abs(Geometry.delta(aim, lock)) > Geometry.AimSlack
end

-- The yaw a locked-on body keeps for a strike sent off the lock, or nil once the body goes back to the
-- lock. The strike keeps it through its windup, swing and recovery, and for AimHold seconds after it is
-- sent while the fighter still reads as neutral. A stun, a guard or a dodge gives the body back.
function Geometry.heldAim(aim: number?, state: string?, sinceSent: number): number?
	if not aim then
		return nil
	end
	if state == "Startup" or state == "Active" or state == "Recovery" then
		return aim
	end
	if sinceSent < Geometry.AimHold and (state == nil or FREE[state]) then
		return aim
	end
	return nil
end

-- Radians a player's combo follow-up may turn from the last committed yaw: the weapon's own allowance
-- (Tracking.LinkTurn*), or the shared rate over the time already spent recovering if that is more.
function Geometry.linkBudget(weight: number, elapsed: number): number
	local allowance = math.max(Tracking.LinkTurnMin, Tracking.LinkTurnLight - Tracking.LinkTurnPerWeight * weight)
	return math.max(math.rad(allowance), RATE * math.max(0, elapsed))
end

-- Total turn a windup of `startup` seconds may add to its press aim before it commits. Lights
-- (startup under the commit lead) go exactly where they were aimed.
function Geometry.windupBudget(startup: number): number
	return RATE * math.max(0, startup - Tracking.CommitLeadSeconds)
end

-- Radians an actor in `state` may turn over `dt`. Free in neutral; the shared rate early in a windup,
-- while recovering and while guarding; none in the commit lead, the active frames, dodges or stuns.
-- Sidestepping a committed swing makes it whiff; only getting behind it wins the recovery.
function Geometry.turnStep(state: string, elapsed: number, startup: number, dt: number): number
	if FREE[state] then
		return math.huge
	elseif state == "Startup" then
		return if elapsed < startup - Tracking.CommitLeadSeconds then RATE * dt else 0
	elseif state == "Recovery" or GUARD[state] then
		return RATE * dt
	end
	return 0
end

-- The yaw a swing commits to at its first active frame: where the attacker faces, held within the
-- windup budget of where it was aimed. Server hit validation and the drawn arc both use it.
function Geometry.commit(aim: number, actual: number, startup: number): number
	local budget = Geometry.windupBudget(startup)
	return aim + math.clamp(Geometry.delta(aim, actual), -budget, budget)
end

-- Settle: a swing with no windup turn of its own (startup within the commit lead: the lights) keeps the line of
-- its press, so a body carried on by a dash would sweep that line from somewhere else and miss the foe it was
-- pressed at. Such a swing notes that foe at the press and turns once, at its first active frame, for its own travel.
-- Only out of a dash: pressed while dashing or within SettleAfterDash of the dash's end, `sinceDash` seconds after the
-- dash was pressed. Anywhere else the foe is as likely to be moving with the attacker as standing, and the pressed
-- line is the better guess (two fighters strafing together keep their line).
function Geometry.settles(startup: number, sinceDash: number, dashDuration: number): boolean
	return startup <= Tracking.CommitLeadSeconds + 1e-6 and sinceDash >= 0 and sinceDash <= dashDuration + Tracking.SettleAfterDash
end

-- How far off the pressed line a body stands, in radians, when the press is pointed at it: within the settle cone
-- and no further than `reach` plus the carry a windup can add. nil otherwise. `dx, dz` run from attacker to body.
function Geometry.pointedAt(aim: number, dx: number, dz: number, reach: number): number?
	local bearing = Geometry.yaw(dx, dz)
	local range = reach + Tracking.SettleCarry
	if bearing == nil or dx * dx + dz * dz > range * range then
		return nil
	end
	local off = math.abs(Geometry.delta(aim, bearing))
	return if off <= math.rad(Tracking.SettleCone) then off else nil
end

-- The committed yaw turned by the angle the attacker's own travel moved the noted spot through, at most
-- SettleMaxTurn. `fromX, fromZ` is the spot as seen from the attacker at the press, `toX, toZ` as seen now. The spot
-- does not move, so nothing follows a foe, and a press that was off its foe stays as far off.
function Geometry.settle(yaw: number, fromX: number, fromZ: number, toX: number, toZ: number): number
	local was, is = Geometry.yaw(fromX, fromZ), Geometry.yaw(toX, toZ)
	if was == nil or is == nil then
		return yaw
	end
	local limit = math.rad(Tracking.SettleMaxTurn)
	return yaw + math.clamp(Geometry.delta(was, is), -limit, limit)
end

-------------------------------------------------------------------------------------------------
-- Air
-------------------------------------------------------------------------------------------------

function Geometry.newAir(): Air
	return { Airborne = false, Attacks = 0, Dodges = 0, Landing = false }
end

-- Grounded rules for every current mode. A future "AerialDuel" ruleset (free flight) lifts them.
function Geometry.airAllows(air: Air, action: string, ruleset: string?): (boolean, string)
	if not air.Airborne or ruleset == "AerialDuel" then
		return true, ""
	end
	if action == "Light" then
		return air.Attacks < Tracking.AerialAttacks, "AirAttackSpent"
	elseif action == "Roll" or action == "Dash" then
		return air.Dodges < Tracking.AirDodges, "AirDodgeSpent"
	elseif action == "Heavy" or action == "WeaponArt" or action == "RunningAttack" then
		return false, "Airborne"
	end
	return true, ""
end

-- Records an action granted in the air; an aerial strike owes a landing.
function Geometry.airSpend(air: Air, action: string)
	if not air.Airborne then
		return
	end
	if action == "Light" then
		air.Attacks += 1
		air.Landing = true
	elseif action == "Roll" or action == "Dash" then
		air.Dodges += 1
	end
end

-- Updates the airborne flag; touching down refreshes the air allowances (a pending landing stays
-- until the caller applies it).
function Geometry.airUpdate(air: Air, airborne: boolean)
	air.Airborne = airborne
	if not airborne then
		air.Attacks, air.Dodges = 0, 0
	end
end

-------------------------------------------------------------------------------------------------
-- Replicated strike record (model attribute AsuraStrike)
-------------------------------------------------------------------------------------------------

function Geometry.encode(s: Strike): string
	return string.format("%d|%.2f|%.2f|%.4f|%.3f|%.3f|%s|%.2f|%.3f|%s|%d", s.Arc, s.Reach, s.Lunge, s.Yaw, s.Start, s.Active, s.Weapon,
		s.Bonus or 0, s.Scale or 1, s.Move or "", if s.Baked then 1 else 0)
end

function Geometry.decode(text: any): Strike?
	if type(text) ~= "string" then
		return nil
	end
	local arc, reach, lunge, yaw, start, active, weapon, bonus, scale, move, baked =
		string.match(text, "^(%-?%d+)|([%d%.%-]+)|([%d%.%-]+)|([%d%.%-]+)|([%d%.%-]+)|([%d%.%-]+)|([^|]*)|([%d%.%-]+)|([%d%.%-]+)|([^|]*)|([01])$")
	if not arc then
		return nil
	end
	return {
		Arc = tonumber(arc) :: number,
		Reach = tonumber(reach) :: number,
		Lunge = tonumber(lunge) :: number,
		Yaw = tonumber(yaw) :: number,
		Start = tonumber(start) :: number,
		Active = tonumber(active) :: number,
		Weapon = weapon :: string,
		Bonus = tonumber(bonus) :: number,
		Scale = tonumber(scale) :: number,
		Move = if move ~= "" then move else nil,
		Baked = baked == "1",
	}
end

return table.freeze(Geometry)

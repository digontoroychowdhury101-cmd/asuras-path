--!strict
local Catalog = require(script.Parent.BossAttackCatalog)

local Orbits = {}

local TAU = 2 * math.pi
local ORBIT_SPEED = 0.52
local RETURN_TIME = 0.6
local LAUNCH_TIME = 0.16
local EXTRA_SPEED = 0.5
local CLOTH_LIMIT = math.rad(18)
local CROWN_LIMIT = math.rad(6)

type Move = typeof(Catalog.Wu[1])
local moves: { [string]: Move } = {}
local namesByKind: { [string]: string } = {}
for _, move in Catalog.Wu do
	moves[move.Id] = move
	namesByKind[move.Kind] = move.Id
end

export type Chain = { Bones: { string }, Outward: Vector3, Sleeve: boolean }
export type Rig = { Props: { string }, Strings: { string }, Halo: { string }, Chains: { Chain }, BoneNames: { string } }

local function numbered(prefix: string, count: number, padded: boolean): { string }
	local names = {}
	for i = 1, count do names[i] = prefix .. string.format(if padded then "%02d" else "%d", i) end
	return table.freeze(names)
end

local chains = table.freeze({
	table.freeze({ Bones = numbered("RobeFront", 3, false), Outward = -Vector3.zAxis, Sleeve = false }),
	table.freeze({ Bones = numbered("RobeBack", 3, false), Outward = Vector3.zAxis, Sleeve = false }),
	table.freeze({ Bones = numbered("RobeLeft", 3, false), Outward = -Vector3.xAxis, Sleeve = false }),
	table.freeze({ Bones = numbered("RobeRight", 3, false), Outward = Vector3.xAxis, Sleeve = false }),
	table.freeze({ Bones = numbered("L_Sleeve", 2, false), Outward = -Vector3.xAxis, Sleeve = true }),
	table.freeze({ Bones = numbered("R_Sleeve", 2, false), Outward = Vector3.xAxis, Sleeve = true }),
})

local function rig(phaseTwo: boolean): Rig
	local props = numbered(if phaseTwo then "BloodOrb_" else "Charm_", 5, true)
	local strings = numbered("CrownString_", if phaseTwo then 0 else 5, true)
	local halo = numbered("Halo_", if phaseTwo then 8 else 0, true)
	local boneNames = { "Root", "StaffOrb" }
	if phaseTwo then table.insert(boneNames, "HaloRoot") end
	for _, group in { props, strings, halo } do
		for _, name in group do table.insert(boneNames, name) end
	end
	for _, chain in chains do
		for _, name in chain.Bones do table.insert(boneNames, name) end
	end
	return table.freeze({ Props = props, Strings = strings, Halo = halo, Chains = chains, BoneNames = table.freeze(boneNames) })
end

Orbits.Rigs = table.freeze({
	AsuraBoss_SovereignWu_P1 = rig(false),
	AsuraBoss_SovereignWu_P2 = rig(true),
} :: { [string]: Rig })

export type State = { Name: string, Attack: string?, Blend: number, AngleOffset: number, LaunchDistance: number, Cast: number }
local IDLE: State = table.freeze({ Name = "IdleOrbit", Blend = 0, AngleOffset = 0, LaunchDistance = 0, Cast = 0 })

function Orbits.smoothstep(alpha: number): number
	local t = math.clamp(alpha, 0, 1)
	return t * t * (3 - 2 * t)
end

function Orbits.attackName(value: string): string?
	return if moves[value] then value else namesByKind[value]
end

function Orbits.windup(attack: string): number
	return moves[attack].Windup
end

function Orbits.activeEnd(attack: string): number
	local move = moves[attack]
	return move.Windup + (move.Duration or 0)
end

function Orbits.state(attack: string?, elapsed: number): State
	local move = if attack then moves[attack] else nil
	if not move or elapsed < 0 then return IDLE end
	local windup = move.Windup
	local activeEnd = windup + (move.Duration or 0)
	local returnStart = if attack == "SoulSpears" then windup + LAUNCH_TIME else activeEnd
	if elapsed >= returnStart + RETURN_TIME then return IDLE end

	local returning = elapsed >= returnStart
	local remaining = 1 - Orbits.smoothstep((elapsed - returnStart) / RETURN_TIME)
	local blend, offset, distance = 0, 0, 0
	local name = move.Id
	if attack == "SoulSpears" then
		local gatherEnd = windup * 0.8
		name = if elapsed < gatherEnd then "Gather" elseif elapsed < windup then "Aim" else "Launch"
		blend = Orbits.smoothstep(elapsed / gatherEnd) * remaining
		distance = (move.Speed or 26) * LAUNCH_TIME * Orbits.smoothstep((elapsed - windup) / LAUNCH_TIME)
	else
		blend = Orbits.smoothstep(elapsed / windup) * remaining
		if attack == "StarlessSingularity" then
			local accelerating = math.min(elapsed, windup)
			offset = EXTRA_SPEED * (accelerating * accelerating / (2 * windup) + math.max(0, elapsed - windup)) * remaining
		else
			-- The ritual anchors hold their actor-space angle from the start of the windup.
			offset = -ORBIT_SPEED * elapsed * blend
		end
	end
	return {
		Name = if returning then "Return" else name, Attack = attack,
		Blend = blend, AngleOffset = offset, LaunchDistance = distance, Cast = blend,
	}
end

function Orbits.transition(elapsed: number, reveal: number, duration: number): State?
	if elapsed < 0 or elapsed >= duration then return nil end
	local blend = if elapsed < reveal then Orbits.smoothstep(elapsed / reveal)
		else 1 - Orbits.smoothstep((elapsed - reveal) / (duration - reveal))
	return { Name = "Transition", Blend = blend, AngleOffset = 0, LaunchDistance = 0, Cast = 0 }
end

export type Anchors = { Chest: number, Low: number, StaffOrb: Vector3, Scale: number }

function Orbits.pose(index: number, serverNow: number, epoch: number, rest: Vector3, anchors: Anchors, state: State): Vector3
	local angle = (ORBIT_SPEED * (serverNow - epoch) % TAU) + TAU * (index - 1) / 5 + state.AngleOffset
	local radius = Vector3.new(rest.X, 0, rest.Z).Magnitude
	local depth = 0.82
	local height = rest.Y + math.sin((serverNow - epoch) * 2 + index * 2.39996) * 0.08 * anchors.Scale
	if state.Attack == "StarlessSingularity" then
		radius *= 1 - 0.55 * state.Blend
	elseif state.Attack == "BloodflameRitual" then
		radius *= 1 + 0.8 * state.Blend
		depth += (1 - depth) * state.Blend
		height += (anchors.Low - height) * state.Blend
	end
	local orbit = Vector3.new(math.cos(angle) * radius, height, math.sin(angle) * radius * depth)
	if state.Attack == "SoulSpears" then
		local fan = (index - 3) * math.rad(14)
		local reach = math.max(radius * 0.66, 1.4 * anchors.Scale) + state.LaunchDistance
		local aim = Vector3.new(math.sin(fan) * reach, anchors.Chest, -math.cos(fan) * reach)
		return orbit:Lerp(aim, state.Blend)
	elseif state.Name == "Transition" then
		return orbit:Lerp(anchors.StaffOrb, state.Blend)
	end
	return orbit
end

function Orbits.haloTilt(time: number): Vector3
	return Vector3.new(math.sin(time * 0.64) * math.rad(2.6), 0, math.cos(time * 0.64) * math.rad(2.1))
end

function Orbits.haloOffset(index: number, time: number, radial: Vector3): Vector3
	-- Moving a rigid arc outward keeps its vertices inside their original angular sector.
	return radial * (0.009 * (1 + math.sin(time * 1.35 - index * 0.47)))
end

function Orbits.hover(time: number, scale: number): number
	return math.sin(time * TAU / 3.2) * 0.12 * scale
end

function Orbits.staffLift(time: number, scale: number, cast: number): number
	return (0.025 * math.sin(time * 2.2) + 0.06 * cast) * scale
end

export type Spring = { Angles: Vector3, Velocity: Vector3 }
Orbits.RestSpring = table.freeze({ Angles = Vector3.zero, Velocity = Vector3.zero })

local function limit(vector: Vector3, bound: number): Vector3
	local magnitude = vector.Magnitude
	return if magnitude > bound then vector * (bound / magnitude) else vector
end

local function spring(state: Spring, target: Vector3, dt: number, frequency: number, bound: number): Spring
	dt = math.clamp(dt, 0, 1 / 20)
	target = limit(target, bound)
	local displacement = state.Angles - target
	local slope = state.Velocity + displacement * frequency
	local decay = math.exp(-frequency * dt)
	local angles = target + (displacement + slope * dt) * decay
	if angles.Magnitude > bound then return { Angles = limit(angles, bound), Velocity = Vector3.zero } end
	return { Angles = angles, Velocity = (state.Velocity - slope * (frequency * dt)) * decay }
end

function Orbits.stepCloth(state: Spring, velocity: Vector3, acceleration: Vector3, dt: number): Spring
	local lag = velocity * 0.013 + acceleration * 0.0022
	return spring(state, Vector3.new(lag.Z, lag.Y, -lag.X), dt, 11, CLOTH_LIMIT)
end

function Orbits.clothAngles(state: Spring, time: number, chain: Chain, index: number, cast: number): Vector3
	local lag, outward = state.Angles, chain.Outward
	local flare = math.abs(lag.Y) * 0.55
	local drift = math.sin(time * 1.7 - index * 0.73 + outward.X + 2 * outward.Z) * math.rad(0.7)
	local tug = if chain.Sleeve then cast * math.rad(if outward.X < 0 then 6 else 4) else 0
	local bend = Vector3.new(lag.X - outward.Z * flare + drift + tug, 0, lag.Z + outward.X * flare)
	local weight = 0.32 + 0.68 * (index - 1) / (#chain.Bones - 1)
	return limit(bend, CLOTH_LIMIT) * weight
end

function Orbits.stepCrown(state: Spring, angularVelocity: Vector3, dt: number): Spring
	local target = Vector3.new(-angularVelocity.X * 0.06 - angularVelocity.Y * 0.04, 0, -angularVelocity.Z * 0.06)
	return spring(state, target, dt, 14, CROWN_LIMIT)
end

function Orbits.crownAngles(state: Spring, time: number, index: number): Vector3
	local swing = math.sin(time * 2.6 - index * 0.54)
	return limit(state.Angles + Vector3.new(swing, 0, swing * 0.35) * math.rad(1.5), CROWN_LIMIT)
end

return Orbits

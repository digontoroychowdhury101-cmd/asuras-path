--!strict
local HEALTH = { 1, 1.6, 2.1 }
local POSTURE = { 1, 1.25, 1.45 }
local RADIUS = 40

-- Combat.pack stores HP and posture as u16 at scales of 40 and 100.
local PACKET_MAX_HP = 65535 / 40
local PACKET_MAX_POSTURE = 65535 / 100

export type Position = { read X: number, read Y: number, read Z: number }
export type Base = { MaxHP: number, PostureCapacity: number }
export type Fighter = {
	MaxHP: number,
	PostureCapacity: number,
	ActiveHP: number,
	RecoverableHP: number,
	PermanentDeficit: number,
	Posture: number,
	read State: string,
}
export type Member = {
	userId: number,
	position: Position?,
	partyId: string?,
	alive: boolean,
	inDuel: boolean,
	leaving: boolean,
}

local Scaling = { RADIUS = RADIUS }

function Scaling.size(count: number): number
	return if count ~= count then 1 else math.clamp(math.floor(count), 1, #HEALTH)
end

function Scaling.healthMultiplier(count: number): number
	return HEALTH[Scaling.size(count)]
end

function Scaling.postureMultiplier(count: number): number
	return POSTURE[Scaling.size(count)]
end

function Scaling.canRescale(state: string): boolean
	return state ~= "Startup" and state ~= "Active" and state ~= "KO"
end

local function fit(base: number, multiplier: number, limit: number): number
	return math.max(base, math.min(base * multiplier, limit))
end

function Scaling.apply(fighter: Fighter, base: Base, count: number): boolean
	local size = Scaling.size(count)
	local health = fit(base.MaxHP, HEALTH[size], PACKET_MAX_HP)
	-- Posture rises by the table's share of the health rise actually given, so a boss whose health is
	-- held under the packet limit never gains more posture than health.
	local share = if size > 1 then (POSTURE[size] - 1) / (HEALTH[size] - 1) else 0
	local rise = (health / math.max(base.MaxHP, 1e-9) - 1) * share
	local posture = fit(base.PostureCapacity, 1 + rise, PACKET_MAX_POSTURE)
	if fighter.State == "KO" or (fighter.MaxHP == health and fighter.PostureCapacity == posture) then
		return false
	end

	local healthRatio = health / fighter.MaxHP
	local postureRatio = posture / fighter.PostureCapacity
	fighter.ActiveHP *= healthRatio
	fighter.RecoverableHP *= healthRatio
	fighter.PermanentDeficit *= healthRatio
	fighter.Posture *= postureRatio
	fighter.MaxHP = health
	fighter.PostureCapacity = posture
	return true
end

function Scaling.resolve(foe: Position?, killerId: number?, members: { Member }): (number, { number })
	local killerParty: string? = nil
	if killerId then
		for _, member in members do
			if member.userId == killerId then
				killerParty = member.partyId
				break
			end
		end
	end

	local counts: { [string]: number } = {}
	local counted: { [number]: boolean } = {}
	local awarded: { [number]: boolean } = {}
	local recipients: { number } = {}
	local largest = 1
	if killerId then
		awarded[killerId] = true
		table.insert(recipients, killerId)
	end
	if not foe then
		return largest, recipients
	end

	for _, member in members do
		local position = member.position
		if member.leaving or not member.alive or not position then
			continue
		end
		local dx, dy, dz = position.X - foe.X, position.Y - foe.Y, position.Z - foe.Z
		if dx * dx + dy * dy + dz * dz > RADIUS * RADIUS then
			continue
		end
		local id, party = member.userId, member.partyId
		-- Size counts living party members in range, including duelists. Duels exclude shared rewards.
		if party and not counted[id] then
			counted[id] = true
			counts[party] = (counts[party] or 0) + 1
			largest = math.max(largest, counts[party])
		end
		if killerParty and party == killerParty and not member.inDuel and not awarded[id] then
			awarded[id] = true
			table.insert(recipients, id)
		end
	end
	return Scaling.size(largest), recipients
end

return Scaling

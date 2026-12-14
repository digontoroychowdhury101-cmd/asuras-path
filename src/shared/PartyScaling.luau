--!strict
local HEALTH = { 1, 1.6, 2.1 }
local POSTURE = { 1, 1.25, 1.45 }
local RADIUS = 40

-- Bosses (creator, 14 Dec 2026; was a fifth on 3 Dec): health rises by half the base for every fighter beyond the
-- first, so two fighters face 1.5x and three face 2.0x. Posture rises by BOSS_POSTURE_SHARE of that rise, close to the share
-- the party table gives. Fighters are counted up to MAX_BOSS_FIGHTERS, enough for any sealed arena.
local BOSS_STEP = 0.5
local BOSS_POSTURE_SHARE = 0.4
local MAX_BOSS_FIGHTERS = 8

-- Combat.pack stores HP and posture as u16 at scales of 16 and 100.
local PACKET_MAX_HP = 65535 / 16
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

local Scaling = { RADIUS = RADIUS, BOSS_STEP = BOSS_STEP, BOSS_POSTURE_SHARE = BOSS_POSTURE_SHARE,
	MAX_BOSS_FIGHTERS = MAX_BOSS_FIGHTERS }

function Scaling.size(count: number): number
	return if count ~= count then 1 else math.clamp(math.floor(count), 1, #HEALTH)
end

function Scaling.bossSize(count: number): number
	return if count ~= count then 1 else math.clamp(math.floor(count), 1, MAX_BOSS_FIGHTERS)
end

function Scaling.bossHealthMultiplier(count: number): number
	return 1 + BOSS_STEP * (Scaling.bossSize(count) - 1)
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

-- Sets the caps to base x multiplier (within the packet limits) and keeps every pool's fraction of its cap.
-- Posture rises by `share` of the health rise actually given, so a foe whose health is held under the packet
-- limit never gains more posture than health. Returns false for a KO fighter or when nothing changes.
local function rescale(fighter: Fighter, base: Base, multiplier: number, share: number): boolean
	local health = fit(base.MaxHP, multiplier, PACKET_MAX_HP)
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

-- A mob, sized by the largest party near it.
function Scaling.apply(fighter: Fighter, base: Base, count: number): boolean
	local size = Scaling.size(count)
	local share = if size > 1 then (POSTURE[size] - 1) / (HEALTH[size] - 1) else 0
	return rescale(fighter, base, HEALTH[size], share)
end

-- A boss, sized by the living fighters sealed in with it.
function Scaling.applyBoss(fighter: Fighter, base: Base, count: number): boolean
	return rescale(fighter, base, Scaling.bossHealthMultiplier(count), BOSS_POSTURE_SHARE)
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

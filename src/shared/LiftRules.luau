--!strict
-- Expansion M2-04, the Lift (DESIGN EX-43). A player knocked out with a party friend near stays down where they fell for
-- DOWN_SECONDS instead of waking at their altar. A friend who holds interact beside the body for HOLD_SECONDS lifts them
-- at half health, once per fight. The fallen player can give up and return to the altar; the timer ending, or no
-- friend being left to help, returns them too.
-- Pure rules: LiftService feeds in snapshots and CharacterService's clock and acts on the answers.
export type Member = {
	userId: number,
	partyId: string?,
	position: Vector3?, -- nil when not standing in the world
	alive: boolean, -- standing: not knocked out and not respawning
	inDuel: boolean,
	inBossFight: boolean,
	leaving: boolean,
}

export type Down = {
	userId: number,
	partyId: string,
	position: Vector3, -- where the player fell
	endsAt: number,
	lifter: number?, -- the friend holding interact, if any
	holdStart: number?,
	holdEnd: number?, -- set when the friend lets go
}

export type State = {
	downs: { [number]: Down },
	lifted: { [number]: boolean }, -- lifted this fight
	calmSince: { [number]: number }, -- when a lifted player last left combat
}

local Rules = {
	DOWN_SECONDS = 20,
	NEAR = 60, -- a friend this close at the fall keeps you down (the bell-call range)
	PROMPT_DISTANCE = 8, -- the Lift prompt shows this close to the body
	REACH = 10, -- the server's range check, the prompt distance plus movement slack
	HOLD_SECONDS = 1.5,
	HOLD_SLACK = 0.2, -- network allowance between the client's hold and the server's clock
	HEALTH = 0.5, -- of maximum health
	CALM_SECONDS = 20, -- this long out of combat ends the fight, and with it the spent Lift
	PromptTag = "AsuraLiftPrompt",
}

function Rules.new(): State
	return { downs = {}, lifted = {}, calmSince = {} }
end

local function within(position: Vector3?, target: Vector3, range: number): boolean
	return position ~= nil and (position - target).Magnitude <= range
end

-- A party member who could lift `fallenId`: standing, free to act, and not the fallen player.
function Rules.isHelper(fallenId: number, partyId: string, member: Member): boolean
	return member.userId ~= fallenId and member.partyId == partyId and member.alive and member.position ~= nil
		and not member.inDuel and not member.inBossFight and not member.leaving
end

-- Called at the knockout. Returns the new down state, or nil when the player falls as before.
function Rules.fall(state: State, victim: Member, at: Vector3, grounded: boolean, members: { Member }, now: number): Down?
	local partyId = victim.partyId
	if not partyId or not grounded or victim.inDuel or victim.inBossFight or victim.leaving
		or state.lifted[victim.userId] or state.downs[victim.userId] then
		return nil
	end
	for _, member in members do
		if Rules.isHelper(victim.userId, partyId, member) and within(member.position, at, Rules.NEAR) then
			local down: Down = { userId = victim.userId, partyId = partyId, position = at, endsAt = now + Rules.DOWN_SECONDS }
			state.downs[victim.userId] = down
			return down
		end
	end
	return nil
end

function Rules.canLift(down: Down, lifter: Member): boolean
	return Rules.isHelper(down.userId, down.partyId, lifter) and within(lifter.position, down.position, Rules.REACH)
end

-- A friend starts holding interact. One friend holds a body at a time, and a friend holds one body at a time. A friend
-- who has let go (a full hold still waiting for its trigger) yields to the next friend who starts holding.
function Rules.beginHold(state: State, fallenId: number, lifter: Member, now: number): boolean
	local down = state.downs[fallenId]
	if not down or now >= down.endsAt or not Rules.canLift(down, lifter)
		or (down.lifter ~= nil and down.lifter ~= lifter.userId and down.holdEnd == nil) then
		return false
	end
	for _, other in state.downs do
		if other ~= down and other.lifter == lifter.userId then
			other.lifter, other.holdStart, other.holdEnd = nil, nil, nil
		end
	end
	down.lifter, down.holdStart, down.holdEnd = lifter.userId, now, nil
	return true
end

local function dropHold(down: Down)
	down.lifter, down.holdStart, down.holdEnd = nil, nil, nil
end

-- The friend lets go. A hold let go early is dropped, freeing the body for another friend. A full hold is kept, so a
-- release that arrives before the trigger still counts the time actually held.
function Rules.endHold(state: State, fallenId: number, lifterId: number, now: number)
	local down = state.downs[fallenId]
	if not down or down.lifter ~= lifterId or down.holdEnd ~= nil then
		return
	end
	if now - (down.holdStart :: number) + 1e-6 < Rules.HOLD_SECONDS - Rules.HOLD_SLACK then
		dropHold(down)
	else
		down.holdEnd = now
	end
end

-- Re-checks every running hold against fresh snapshots. Returns the fallen players whose hold was dropped.
function Rules.recheck(state: State, members: { Member }): { number }
	local byId: { [number]: Member } = {}
	for _, member in members do
		byId[member.userId] = member
	end
	local dropped: { number } = {}
	for fallenId, down in state.downs do
		local lifterId = down.lifter
		if lifterId ~= nil then
			local lifter = byId[lifterId]
			if not lifter or not Rules.canLift(down, lifter) then
				dropHold(down)
				table.insert(dropped, fallenId)
			end
		end
	end
	table.sort(dropped)
	return dropped
end

-- The client says the hold completed. Lifts only when the server's own clock agrees and the friend is still in reach.
function Rules.finish(state: State, fallenId: number, lifter: Member, now: number): boolean
	local down = state.downs[fallenId]
	if not down or now >= down.endsAt or down.lifter ~= lifter.userId or down.holdStart == nil
		or not Rules.canLift(down, lifter) then
		return false
	end
	local held = (down.holdEnd or now) - (down.holdStart :: number)
	if held + 1e-6 < Rules.HOLD_SECONDS - Rules.HOLD_SLACK then
		return false
	end
	state.downs[fallenId] = nil
	state.lifted[fallenId] = true
	state.calmSince[fallenId] = nil
	return true
end

function Rules.giveUp(state: State, fallenId: number): boolean
	if not state.downs[fallenId] then
		return false
	end
	state.downs[fallenId] = nil
	return true
end

-- Ends every down state whose timer has run out. Returns those players, sorted.
function Rules.expire(state: State, now: number): { number }
	local ended: { number } = {}
	for fallenId, down in state.downs do
		if now >= down.endsAt then
			table.insert(ended, fallenId)
		end
	end
	table.sort(ended)
	for _, fallenId in ended do
		state.downs[fallenId] = nil
	end
	return ended
end

-- Ends every down state with no friend left in the server who could come to help, at any distance.
function Rules.forsaken(state: State, members: { Member }): { number }
	local ended: { number } = {}
	for fallenId, down in state.downs do
		local hope = false
		for _, member in members do
			if Rules.isHelper(fallenId, down.partyId, member) then
				hope = true
				break
			end
		end
		if not hope then
			table.insert(ended, fallenId)
		end
	end
	table.sort(ended)
	for _, fallenId in ended do
		state.downs[fallenId] = nil
	end
	return ended
end

-- Once per fight: a lifted player's flag clears after CALM_SECONDS out of combat.
function Rules.combat(state: State, userId: number, inCombat: boolean, now: number)
	if not state.lifted[userId] then
		state.calmSince[userId] = nil
		return
	end
	if inCombat then
		state.calmSince[userId] = nil
		return
	end
	local since = state.calmSince[userId]
	if since == nil then
		state.calmSince[userId] = now
	elseif now - since >= Rules.CALM_SECONDS then
		state.lifted[userId] = nil
		state.calmSince[userId] = nil
	end
end

-- The player woke at their altar: that fight is over.
function Rules.returned(state: State, userId: number)
	state.downs[userId] = nil
	state.lifted[userId] = nil
	state.calmSince[userId] = nil
end

-- The player left the server.
function Rules.forget(state: State, userId: number)
	Rules.returned(state, userId)
	for _, down in state.downs do
		if down.lifter == userId then
			dropHold(down)
		end
	end
end

return table.freeze(Rules)

--!strict
export type Party = {
	id: string,
	leaderId: number,
	createdAt: number,
	members: { number },
}
export type Store = { [string]: Party }
export type Result = { ok: boolean, reason: string?, party: Party? }

local Rules = {
	MAX_PARTY_SIZE = 3,
}

function Rules.create(partyId: string, leaderId: number, now: number): Result
	return {
		ok = true,
		party = { id = partyId, leaderId = leaderId, createdAt = now, members = { leaderId } },
	}
end

function Rules.findMemberParty(store: Store, userId: number): Party?
	for _, party in store do
		if table.find(party.members, userId) then
			return party
		end
	end
	return nil
end

function Rules.join(
	store: Store,
	partyId: string,
	userId: number,
	canJoin: (partyId: string, userId: number) -> boolean
): Result
	local party = store[partyId]
	if not party then
		return { ok = false, reason = "no_party" }
	end
	if #party.members >= Rules.MAX_PARTY_SIZE then
		return { ok = false, reason = "full" }
	end
	if Rules.findMemberParty(store, userId) then
		return { ok = false, reason = "in_party" }
	end
	if not canJoin(partyId, userId) then
		return { ok = false, reason = "not_friend" }
	end
	table.insert(party.members, userId)
	return { ok = true, party = party }
end

function Rules.leave(store: Store, partyId: string, userId: number): Result
	local party = store[partyId]
	if not party then
		return { ok = false, reason = "no_party" }
	end
	local index = table.find(party.members, userId)
	if not index then
		return { ok = false, reason = "not_member" }
	end
	table.remove(party.members, index)
	local disbandAfterLeave = #party.members <= 1
	if disbandAfterLeave then
		store[partyId] = nil
		return { ok = true }
	end
	if party.leaderId == userId then
		party.leaderId = party.members[1]
	end
	return { ok = true, party = party }
end

function Rules.remove(store: Store, partyId: string, leaderId: number, targetId: number): Result
	local party = store[partyId]
	if not party then
		return { ok = false, reason = "no_party" }
	end
	if party.leaderId ~= leaderId then
		return { ok = false, reason = "not_leader" }
	end
	if leaderId == targetId then
		return { ok = false, reason = "self" }
	end
	return Rules.leave(store, partyId, targetId)
end

function Rules.removeOnDisconnect(store: Store, userId: number): Result
	local party = Rules.findMemberParty(store, userId)
	if party then
		Rules.leave(store, party.id, userId)
	end
	return { ok = true }
end

return Rules

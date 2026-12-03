--!strict
export type Member = {
	userId: number,
	position: Vector3?,
	partyId: string?,
	alive: boolean,
	inDuel: boolean,
	leaving: boolean,
	hunted: boolean,
}

local Rules = {
	RANGE = 60, -- Matches the bell-call range.
}

function Rules.canWitness(readerId: number, readerPosition: Vector3, partyId: string, member: Member): boolean
	local position = member.position
	return member.userId ~= readerId and member.partyId == partyId and member.alive
		and not member.inDuel and not member.leaving and not member.hunted
		and position ~= nil and (position - readerPosition).Magnitude <= Rules.RANGE
end

function Rules.witnesses(readerId: number, readerPosition: Vector3, members: { Member }): { number }
	local partyId: string? = nil
	for _, member in members do
		if member.userId == readerId then
			partyId = member.partyId
			break
		end
	end
	local result: { number } = {}
	if not partyId then return result end

	local seen: { [number]: boolean } = {}
	for _, member in members do
		if not seen[member.userId] and Rules.canWitness(readerId, readerPosition, partyId, member) then
			seen[member.userId] = true
			table.insert(result, member.userId)
		end
	end
	table.sort(result)
	return result
end

return table.freeze(Rules)

--!strict
-- Bosses spread their attention over a party (creator, 14 Dec 2026: "bosses must attack several players, not lock
-- onto one"). At a free moment (no move running, fighter Idle) a boss that has held its target for HOLD seconds turns
-- to the fighter it attended longest ago, one it never attended first, ties to the nearest. With one fighter the
-- target never changes, so solo fights are untouched; a move keeps the target it was aimed at (AIService).
local Targeting = {}

Targeting.HOLD = 3 -- seconds on one fighter before it may turn, so a combo split over free frames keeps its target

export type Candidate = { Id: number, Distance: number }

function Targeting.pick(current: number, attended: { [number]: number }, candidates: { Candidate }): number
	if #candidates < 2 then return current end
	local best, bestAt, bestDistance = current, math.huge, math.huge
	for _, c in candidates do
		local at = attended[c.Id] or -math.huge
		if at < bestAt or (at == bestAt and c.Distance < bestDistance) then
			best, bestAt, bestDistance = c.Id, at, c.Distance
		end
	end
	return best
end

return table.freeze(Targeting)

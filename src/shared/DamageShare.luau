--!strict
-- Who earns a foe's rewards (creator, 3 Dec 2026): "Players must do efficient damage to bosses, for now,
-- it'll be 10% total damage and only then can they get exp, currency, etc."
-- A ledger counts the health each player takes off one foe. A player earns when their share is at least a
-- tenth of all the health players took off it. Standing near the fight or landing only the last blow earns nothing.

local DamageShare = {}

DamageShare.THRESHOLD = 0.10

-- Combat events whose Value is health removed. A KO repeats the blow just before it, so it is not counted.
DamageShare.COUNTED = table.freeze({ Hit = true, CounterHit = true, Armored = true, Deathblow = true, Block = true })

export type Ledger = {
	By: { [number]: number },
	Total: number,
	record: (self: Ledger, kind: string, source: number, value: number, isPlayer: boolean) -> (),
	earned: (self: Ledger, userId: number, killerId: number?) -> boolean,
	clear: (self: Ledger) -> (),
}

local Ledger = {}
Ledger.__index = Ledger

-- Counts one combat event against the foe. Damage from other foes or the world is not a player's share.
function Ledger.record(self: Ledger, kind: string, source: number, value: number, isPlayer: boolean)
	if not isPlayer or not DamageShare.COUNTED[kind] or value ~= value or value <= 0 or value == math.huge then
		return
	end
	self.By[source] = (self.By[source] or 0) + value
	self.Total += value
end

-- With nothing counted (a foe felled before any blow was recorded) only the killer earns.
function Ledger.earned(self: Ledger, userId: number, killerId: number?): boolean
	if self.Total <= 0 then
		return killerId ~= nil and userId == killerId
	end
	local dealt = self.By[userId] or 0
	return dealt > 0 and dealt >= DamageShare.THRESHOLD * self.Total - 1e-9
end

-- A foe that walks home and heals starts a new fight.
function Ledger.clear(self: Ledger)
	table.clear(self.By)
	self.Total = 0
end

function DamageShare.new(): Ledger
	return setmetatable({ By = {}, Total = 0 }, Ledger) :: any
end

return DamageShare

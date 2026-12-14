--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/Shrines
-- Wakeable shrines (creator, 14 Dec interview: fast travel unlocks after that sovereign is beaten). Seven existing
-- altars are shrines; one wakes when its sovereign is in the player's defeatedBosses. Altar travel inside the world runs
-- only between woken shrines; the lobby's Primal Bonfire stays home, open from and to any kindled altar as before.
-- Kindling and resting at every altar are unchanged. No "area cleared" flag exists yet, so a fallen sovereign is enough.
local Shrines = {}

Shrines.Home = "Altar_SanctuaryBonfire"
-- altar -> the sovereign whose fall wakes it. Cairn's and Drust's sleep until those fights go live. The Basin has no
-- sovereign of its own: its cistern starts the road to Hester's observatory, so it wakes with hers.
Shrines.Of = table.freeze({
	Altar_BellTerrace = "GrandmasterShen",
	Altar_BambooShrine = "TwinSentinels",
	Altar_DesecratedCloister = "SlumberingTitan",
	Altar_OssuaryForecourt = "VenerableBaize",
	Altar_RavineOverlook = "SovereignWu",
	Altar_BasinCistern = "SovereignWu",
	Altar_MountainRefuge = "AzureWyrm",
})

function Shrines.woken(altarId: string, defeated: { [string]: boolean }): boolean
	if altarId == Shrines.Home then return true end
	local boss = Shrines.Of[altarId]
	return boss ~= nil and defeated[boss] == true
end

-- Why travel from `origin` to `destination` is refused, or nil. Home is reachable from any altar; otherwise both ends
-- must be woken shrines.
function Shrines.refusal(origin: string, destination: string, defeated: { [string]: boolean }): string?
	if destination == Shrines.Home then return nil end
	if not Shrines.woken(destination, defeated) or not Shrines.woken(origin, defeated) then return "ShrineAsleep" end
	return nil
end

return Shrines

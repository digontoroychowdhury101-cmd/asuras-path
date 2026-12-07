--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/WaystoneSigns
-- The lines carved on the fingerpost waystones (ROUTE_STUDY 7.1; wording from canon-world, 8 Dec). Each arm of a sign
-- points along its Leg, an Overworld edge key read from its first node, and carries one line on both faces. The sign
-- stands at its BiomeDressing placement (Stele names it); the arm's yaw comes from the leg's path, never a typed angle.
-- tools/test_direction_words.luau scans this module: every compass word here must lie within 45 degrees of its leg.
local WaystoneSigns = {}

export type Arm = { Arm: string, Leg: string, Text: string }
export type Sign = { Stele: string, Arms: { Arm } }

WaystoneSigns.Signs = {
	-- The Gate Terrace fork: the road north up the Headwater Gorge to the Snow Refuge, and the Way east to the ossuary.
	GateTerrace = {
		Stele = "GateWaystone_Stele",
		Arms = {
			{ Arm = "ArmHigh", Leg = "S1_GateTerrace>S1_HeadwaterGorge", Text = "North · the Headwater Gorge and the Snow Refuge" },
			{ Arm = "ArmLow", Leg = "S1_GateTerrace>Altar_OssuaryForecourt", Text = "East · the Chapter's ossuary, under the bell tower" },
		},
	},
} :: { [string]: Sign }

return WaystoneSigns

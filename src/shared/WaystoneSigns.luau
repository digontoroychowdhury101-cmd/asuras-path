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

-- Where the line sits on an arm, in studs on the arm's face (tools/blender/overworld/waystone_sign.py: FIELD = x 1.0 to 7.75 from
-- the post's centre, 0.66 either side of the board's centre line; the arm's bounds run x 0.29 to 8.8 and 2.0 below the centre line
-- to 0.91 above it). Offset is the field's centre from the face's centre: +X toward the post (the board runs along local -X), +Y
-- up. Size stays inside the 6.75 x 1.32 recess. Text is 0.55 studs (Studio 6c, 8 Dec: TextService puts each line on two lines,
-- 1.12 of the field's 1.2 studs tall; 0.4 read too small at 20 studs), and never reaches the recess edge.
WaystoneSigns.Field = {
	Offset = { 0.17, 0.545 }, -- x, y
	Size = { 6.0, 1.2 },
	TextStuds = 0.55,
	PixelsPerStud = 50,
	MaxDistance = 90, -- read at 20 studs; drawn to the far side of the terrace and no further
	Ink = { 204, 196, 179 }, -- RGB: pale lime wash in the cut letters, as the review renders
}

return WaystoneSigns

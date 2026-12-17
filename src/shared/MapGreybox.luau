--!strict
-- Map greybox fixes (creator, 9 Dec 2026: "Yes, all eight", then "Yes, keep both"). The ranked fix list of
-- outputs/claude-open-world-2026-11-14/MAP_GREYBOX_AUDIT_2026-12-09.md, section 5, built as grey blocks only: no art, so the
-- creator can judge silhouette, size and spacing before anything is modelled. Each fix stands beside the leg it serves and
-- is read from the leg's ends. Nothing here is a discovery, landmark or saved id, so removing a fix later leaves no player
-- data behind. OverworldService builds them through MapGreyboxBuild once the landmarks stand.
--
-- Boxes are { dx, dy, dz, sx, sy, sz, tilt? } in the fix's frame (CFrame.Angles(0, rad(Yaw), 0)): dy is the box centre
-- above the base, tilt degrees about the box's own X (shed scales, a slipped roof). The base is the lowest ground under the
-- fix's footprints less Sink, so nothing floats. A ground box (its bottom at the base) also keeps its height above the
-- highest ground under its own footprint, reaching down to the base, so a low step or wall on the uphill side still shows
-- (the 9 Dec Play check found 28 such boxes buried). Raised boxes (roofs, lintels, the beacon) move with the first box.

export type Box = { number }
export type Fix = {
	Id: string,
	Item: string, -- the report's fix (A1 ... C1)
	Region: string,
	Leg: string, -- the route edge it serves, A>B
	X: number,
	Z: number,
	Yaw: number,
	Sink: number,
	Tone: string, -- Stone, Dark (scorched or iron), Pale (snow, bone) or Grove (a forest canopy mass)
	Boxes: { Box },
	Straddles: boolean?, -- the road passes through it (a gate), so the road keep-out test skips it
	OnLandmark: boolean?, -- stands on a landmark (the summit beacon), not on open ground
	Line: boolean?, -- an aqueduct run or tower too long or steep for the compact-stop rules: tested block by block (tools/test_map_greybox.luau)
	Stepped: boolean?, -- a gate whose walls step across a slope: its ground relief is tested block by block, as a Line's
	Note: string,
}

local MapGreybox = {}

MapGreybox.Enabled = true
MapGreybox.Tag = "AsuraMapGreybox"

local function fix(f: Fix): Fix
	return f
end

MapGreybox.Fixes = {
	-- A1: the Refuge > White Pass main leg ran 70 s with nothing to find. A pilgrim shelter and a bell cairn halfway, north
	-- of the road where the shelf looks back down to the frozen lake. The cairn (34) shows from both ends of the leg.
	fix({
		Id = "A1_PilgrimShelter", Item = "A1", Region = "Snowfields", Leg = "Altar_SnowRefuge>S5_WhitePass",
		X = -4478, Z = -6392, Yaw = 180, Sink = 1.5, Tone = "Stone",
		Boxes = {
			{ 0, 6, -7, 26, 12, 3 }, -- back wall
			{ -12, 5, 0, 3, 10, 14 }, { 12, 4, 0, 3, 8, 14 }, -- side walls, the east one broken low
			{ -2, 12.5, -1, 24, 2, 12, 12 }, -- the roof slab, slipped
			{ 22, 17, -4, 8, 34, 8 }, -- the bell cairn
			{ 22, 30, -4, 5, 5, 5 }, -- its bell
			{ 0, 0.5, 9, 30, 1, 6 }, -- the apron by the road
		},
		Note = "pilgrim shelter and bell cairn halfway up the White Pass road",
	}),
	-- A2: Glade > River Ravine, the first alternate a new player sees, 60 s with nothing on it. A mill at the leg's middle.
	fix({
		Id = "A2_RavineMill", Item = "A2", Region = "Forest", Leg = "Altar_MonasteryGate>F3_RiverRavine",
		X = -2690, Z = -2050, Yaw = 270, Sink = 1.5, Tone = "Stone",
		Boxes = {
			{ 0, 8, 0, 22, 16, 18 }, -- the mill house
			{ 0, 19, 0, 24, 6, 20 }, -- its roof block
			{ 13, 9, 0, 3, 18, 18 }, -- the wheel
			{ -6, 12, -12, 5, 24, 5 }, -- the chimney
			{ 18, 1, 14, 10, 2, 10 }, { 26, 1, 22, 8, 2, 8 }, -- the ford's stepping stones
		},
		Note = "water mill and ford on the River Ravine road",
	}),
	-- A3: Cistern > Dune Ruin, 58 s with nothing on it. A caravan wreck round a well at the midpoint, with one pillar of the
	-- ruin's colonnade carried here as the marker.
	fix({
		Id = "A3_CaravanWell", Item = "A3", Region = "AridBasin", Leg = "Altar_BasinCistern>B6_DuneRuin",
		X = -8700, Z = -1640, Yaw = 0, Sink = 1.5, Tone = "Stone",
		Boxes = {
			{ 0, 2, 0, 12, 4, 12 }, -- the well head
			{ 0, 8, 0, 2, 8, 12 }, -- its frame
			{ 16, 3, 6, 6, 5, 14, 18 }, -- the overturned wagon
			{ 10, 2, 16, 8, 4, 6 }, { 22, 1.5, -4, 5, 3, 5 }, -- spilled cargo
			{ -16, 13, -6, 6, 26, 6 }, -- the pillar
		},
		Note = "caravan wreck and well halfway to the Dune Ruin",
	}),
	-- A4 and B1: the Saltreach to Ashen Stair foothills (79 empty cells). A broken toll gate on the Kiln Works > Pass Foot
	-- road, the road passing between its towers, 70 tall so the Kiln Works and the Pass Foot both see it.
	fix({
		Id = "A4_TollFort", Item = "A4", Region = "AridBasin", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8474, Z = -4011, Yaw = 0, Sink = 2, Tone = "Stone", Straddles = true, Stepped = true,
		Boxes = {
			{ -24, 30.8, 0, 16, 61.6, 16 }, { 24, 11.6, 0, 16, 23.2, 16 }, -- the gate towers to their broken crowns, the east one a stump (box tops = art, GLB raycast 16 Dec)
			{ 0, 45.75, 0, 34, 11.5, 10 }, -- the lintel over the road (clear height 40), its top at the drawn gate walk (Play 16 Dec: 3.5 over the old 48)
			-- curtain walls stepping down the slope west to a ruined tower base, and up it east to a break (art: toll_fort.py)
			{ -44, 9.53, 0, 24, 19.06, 8 }, { -68, 6.515, 0, 24, 13.03, 8 }, { -96, -12.5, 0, 8, 10, 8 }, { -108, -16.4, 0, 12, 10, 10 },
			{ 44, 11, 0, 24, 22, 8 }, { 68, 11, 0, 24, 22, 8 }, { 88, 6, 0, 16, 12, 8 },
			{ 30, 2, 18, 30, 4, 22 }, { 27, 9, 12, 16, 18, 12 }, -- the heap off the fallen tower, over the road shoulder
			{ -46, 9.6, -17.5, 6, 1, 30, -35 }, -- the stair up the north face to the west wall-walk, along its tread line
			-- the west end below the frame: the wall-walk's upper steps, and the ruined tower base's walls round its sunken floor (box 7)
			{ -88, -7.4, 0, 8, 10, 8 }, { -82, -2.6, 0, 4, 10, 8 },
			{ -108, -2.7, -7, 16, 10, 4 }, { -108, -2.7, 7, 16, 10, 4 }, { -101, -2.6, 0, 2, 10, 10 }, { -115, -7.4, 0, 2, 10, 10 },
		},
		Note = "broken toll gate across the Kiln Works to Pass Foot road",
	}),
	fix({
		Id = "B1_NorthRimShrine", Item = "A4", Region = "MountainAscent", Leg = "G4_NorthRim>M1_PassFoot",
		X = -7550, Z = -4228, Yaw = 180, Sink = 1.5, Tone = "Stone",
		Boxes = {
			{ 0, 3, 0, 24, 6, 24 }, -- the plinth
			{ 0, 20, 0, 12, 28, 12 }, -- the shrine tower
			{ 0, 38, 0, 16, 8, 16 }, -- its cap
			{ 7, 6, 21, 4, 12, 4 }, { -7, 6, 21, 4, 12, 4 }, -- pilgrim posts at the foot of its stair
			-- the terrace on the rim's brink (art: rim_shrine.py): battered walls falling away south and east, a stair up from the road
			{ 0, 1, -4, 44, 2, 36 }, { 0, 2.2, 18, 10, 1, 9, 14 },
		},
		Note = "a shrine tower on a terraced spur of the North Rim, halfway along its road: the road's destination",
	}),
	-- A5: Watchpost > White Pass, 47 s. A herdsman's byre south of the road at its middle.
	fix({
		Id = "A5_HerdsmanByre", Item = "A5", Region = "Snowfields", Leg = "S3_Watchpost>S5_WhitePass",
		X = -4460, Z = -6910, Yaw = 0, Sink = 1.5, Tone = "Stone",
		Boxes = {
			{ 0, 5, 0, 20, 10, 14 }, -- the byre
			{ 0, 11, 0, 22, 3, 16, 8 }, -- its sagging roof
			{ -18, 2, 6, 14, 4, 2 }, { -24, 2, -2, 2, 4, 16 }, -- the pen's walls
			{ 14, 9, 8, 3, 18, 3 }, -- a lantern post on the road side
		},
		Note = "herdsman's byre on the Watchpost to White Pass road",
	}),
	-- A5, the alternate's other half: Headwater Gorge > Watchpost sat at the 45 s line with its gap in the first half. A
	-- stone waymark and a woodcutter's lean-to at the gap's middle.
	fix({
		Id = "A5_GorgeWaymark", Item = "A5", Region = "Snowfields", Leg = "S1_HeadwaterGorge>S3_Watchpost",
		X = -2934, Z = -5818, Yaw = 30, Sink = 1.5, Tone = "Stone",
		Boxes = {
			{ 0, 13, 0, 7, 26, 7 }, -- the waymark
			{ 0, 27.5, 0, 10, 3, 4 }, -- its cross-stone
			{ 14, 4, -6, 14, 8, 10, 10 }, -- the lean-to
			{ 14, 1.5, 6, 10, 3, 4 }, -- the woodpile
		},
		Note = "waymark and lean-to on the Headwater Gorge to Watchpost road",
	}),
	-- A6: the Lake Margin > Headwater Gorge shortcut (45 s). Shore cairns pull the walk to the water's edge so the frozen lake is
	-- the sight. Moving the shortcut onto the shore is a route change (Overworld.Nodes), kept for after the creator sees these.
	fix({
		Id = "A6_ShoreCairnWest", Item = "A6", Region = "Snowfields", Leg = "S4_LakeMargin>S1_HeadwaterGorge",
		X = -3920, Z = -5590, Yaw = 0, Sink = 1, Tone = "Pale",
		Boxes = { { 0, 7, 0, 6, 14, 6 }, { 0, 15, 0, 3, 4, 3 }, { 5, 1.5, 3, 5, 3, 4 } },
		Note = "shore cairn, west third of the lake shortcut",
	}),
	fix({
		Id = "A6_ShoreCairnMid", Item = "A6", Region = "Snowfields", Leg = "S4_LakeMargin>S1_HeadwaterGorge",
		X = -3600, Z = -5450, Yaw = 30, Sink = 1, Tone = "Pale",
		Boxes = { { 0, 9, 0, 7, 18, 7 }, { 0, 19.5, 0, 4, 3, 4 }, { -6, 1.5, 4, 6, 3, 5 } },
		Note = "shore cairn, middle of the lake shortcut",
	}),
	fix({
		Id = "A6_ShoreCairnEast", Item = "A6", Region = "Snowfields", Leg = "S4_LakeMargin>S1_HeadwaterGorge",
		X = -3280, Z = -5310, Yaw = 60, Sink = 1, Tone = "Pale",
		Boxes = { { 0, 7, 0, 6, 14, 6 }, { 0, 15, 0, 3, 4, 3 } },
		Note = "shore cairn, east third of the lake shortcut",
	}),
	-- B3: the Storm glen (1,100 studs) shows nothing of the Wyrm before the face climb. Three signs along it: a shed scale,
	-- a scorched outcrop, then a wrecked camp near the glen's head.
	fix({
		Id = "B3_ShedScale", Item = "B3", Region = "MountainAscent", Leg = "M6_StormTrail>M6_StormGlen",
		X = -6604, Z = -6870, Yaw = 20, Sink = 2, Tone = "Pale",
		Boxes = { { 0, 4, 0, 16, 2, 12, 28 }, { 7, 1.5, 5, 9, 1.5, 7, 12 } },
		Note = "a shed Wyrm scale on the glen floor",
	}),
	fix({
		Id = "B3_ScorchedRock", Item = "B3", Region = "MountainAscent", Leg = "M6_StormTrail>M6_StormGlen",
		X = -6594, Z = -6970, Yaw = 0, Sink = 2, Tone = "Dark",
		Boxes = { { 0, 6, 0, 18, 12, 14 }, { 9, 3, 9, 10, 6, 8 }, { -8, 10, -2, 6, 8, 6 } },
		Note = "a scorched outcrop",
	}),
	fix({
		Id = "B3_WreckedCamp", Item = "B3", Region = "MountainAscent", Leg = "M6_StormTrail>M6_StormGlen",
		X = -6490, Z = -7175, Yaw = 300, Sink = 1.5, Tone = "Dark",
		Boxes = {
			{ 0, 3, 0, 12, 6, 10, 20 }, -- a collapsed tent
			{ 10, 1.5, -6, 4, 3, 4 }, { 13, 1.5, 4, 3, 3, 6 }, -- crates
			{ -10, 6, 6, 2, 12, 2 }, -- a standing pole
			{ -2, 0.5, 12, 8, 1, 8 }, -- the fire pit's char
		},
		Note = "a wrecked climbers' camp at the glen's head",
	}),
	-- C1: the Summit Temple (160) reads smaller than three mid-game landmarks. A beacon spire on its crown takes the skyline,
	-- the temple's top to about 280 above its base.
	fix({
		Id = "C1_SummitBeacon", Item = "C1", Region = "MountainAscent", Leg = "M4_ThousandSteps>Altar_ColosseumAntechamber",
		X = -7200, Z = -8100, Yaw = 0, Sink = 3, Tone = "Stone", OnLandmark = true,
		Boxes = {
			{ 0, 114, 0, 22, 56, 22 }, -- the beacon's base, from the flat roof (86 over the ground) round the temple's finial
			{ 0, 190, 0, 14, 96, 14 }, -- the spire
			{ 0, 246, 0, 22, 16, 22 }, -- the fire cage
			{ 0, 266, 0, 6, 24, 6 }, -- the finial
		},
		Note = "beacon spire on the Summit Temple's crown",
	}),
	-- B2: the Bellwood centre (area 2, 44 cells). The recheck found no forest dressing outside the Bellwood slice in the
	-- data (SliceDressing covers Glade > Bell Terrace only), so the area is bare in game too, not a counting gap. Grove masses
	-- (three canopy volumes each, 44 to 50 tall) stand where the planted forest would go, beside the roads that cross it.
	fix({
		Id = "B2_GroveRavineRoad", Item = "B2", Region = "Forest", Leg = "Altar_MonasteryGate>F3_RiverRavine",
		X = -2550, Z = -2210, Yaw = 0, Sink = 2, Tone = "Grove",
		Boxes = { { 0, 25, 0, 34, 50, 34 }, { 30, 22, 14, 26, 44, 26 }, { -22, 23, 20, 24, 46, 24 } },
		Note = "grove mass, the River Ravine road's south bend",
	}),
	fix({
		Id = "B2_GroveBridgeWood", Item = "B2", Region = "Forest", Leg = "Altar_BellTerrace>Altar_BambooShrine",
		X = -2790, Z = -2620, Yaw = 47, Sink = 2, Tone = "Grove",
		Boxes = { { 0, 25, 0, 34, 50, 34 }, { 30, 22, 14, 26, 44, 26 }, { -22, 23, 20, 24, 46, 24 } },
		Note = "grove mass, the wood by the rope bridge",
	}),
	fix({
		Id = "B2_GroveShrineEast", Item = "B2", Region = "Forest", Leg = "F3_RiverRavine>Altar_BambooShrine",
		X = -2480, Z = -3010, Yaw = 94, Sink = 2, Tone = "Grove",
		Boxes = { { 0, 25, 0, 34, 50, 34 }, { 30, 22, 14, 26, 44, 26 }, { -22, 23, 20, 24, 46, 24 } },
		Note = "grove mass, east of the Bamboo Shrine road",
	}),
	fix({
		Id = "B2_GroveCloisterRoad", Item = "B2", Region = "Forest", Leg = "Altar_BambooShrine>Altar_DesecratedCloister",
		X = -3020, Z = -3810, Yaw = 141, Sink = 2, Tone = "Grove",
		Boxes = { { 0, 25, 0, 34, 50, 34 }, { 30, 22, 14, 26, 44, 26 }, { -22, 23, 20, 24, 46, 24 } },
		Note = "grove mass, the Cloister road's first mile",
	}),
	fix({
		Id = "B2_GroveGorgeRoad", Item = "B2", Region = "Forest", Leg = "Altar_BambooShrine>S1_HeadwaterGorge",
		X = -2630, Z = -3960, Yaw = 188, Sink = 2, Tone = "Grove",
		Boxes = { { 0, 25, 0, 34, 50, 34 }, { 30, 22, 14, 26, 44, 26 }, { -22, 23, 20, 24, 46, 24 } },
		Note = "grove mass, the Gorge road leaving the shrine",
	}),
	fix({
		Id = "B2_GroveSnowline", Item = "B2", Region = "Snowfields", Leg = "Altar_BambooShrine>S1_HeadwaterGorge",
		X = -2700, Z = -4260, Yaw = 235, Sink = 2, Tone = "Grove",
		Boxes = { { 0, 25, 0, 34, 50, 34 }, { 30, 22, 14, 26, 44, 26 }, { -22, 23, 20, 24, 46, 24 } },
		Note = "grove mass, the snowline on the Gorge road",
	}),
	-- B5: Caravan Descent > Observatory Shelf (1,096, nothing on it). A caravan rest halfway, with a signal post the
	-- observatory's gate can see.
	fix({
		Id = "B5_CaravanRest", Item = "B5", Region = "GoldenRavine", Leg = "B1_CaravanDescent>G11_ObservatoryShelf",
		X = -7500, Z = -2470, Yaw = 270, Sink = 1.5, Tone = "Stone",
		Boxes = {
			{ 0, 4, 0, 28, 8, 20 }, -- the rest's walled yard
			{ -6, 10, -4, 14, 8, 10 }, -- its lodge
			{ 16, 15, 8, 4, 30, 4 }, -- the signal post
			{ 16, 31, 8, 8, 3, 3 }, -- its arm
			{ 4, 1.5, 14, 10, 3, 6 }, -- a cart
		},
		Note = "caravan rest halfway along the observatory road",
	}),
	-- D1 to D3 (orchestrator, 9 Dec, after the before/after): the three legs the fixes left just under the 45 s flag get one stop
	-- each, at the middle of their empty run, to bring them to about 20 s. D1: Far Side > Caravan Descent ran 40 s empty.
	fix({
		Id = "D1_FallenGuardian", Item = "D1", Region = "GoldenRavine", Leg = "G4_FarSide>B1_CaravanDescent",
		X = -7060, Z = -3010, Yaw = 135, Sink = 1.5, Tone = "Stone",
		Boxes = {
			{ 0, 3, 0, 16, 6, 16 }, -- the plinth
			{ 20, 4, 4, 24, 8, 10 }, -- the toppled body, lying beside it
			{ 36, 4, 10, 8, 8, 8 }, -- the head, rolled clear
			{ -6, 15, -8, 3, 30, 3 }, -- its spear, still standing in the plinth
		},
		Note = "a toppled guardian statue beside the road, its spear left standing",
	}),
	-- D2: Cistern > Canyon ran 41 s empty.
	fix({
		Id = "D2_WatchStump", Item = "D2", Region = "AridBasin", Leg = "Altar_BasinCistern>B5_Canyon",
		X = -8740, Z = -3400, Yaw = 0, Sink = 1.5, Tone = "Stone",
		Boxes = { { 0, 12, 0, 14, 24, 14 }, { 14, 4, 0, 8, 8, 12 }, { -12, 1.5, 8, 8, 3, 6 } },
		Note = "a ruined watch-tower stump with a herder's lean-to against it",
	}),
	-- D3: Headwater Gorge > Snow Refuge ran 44 s empty.
	fix({
		Id = "D3_FisherHut", Item = "D3", Region = "Snowfields", Leg = "S1_HeadwaterGorge>Altar_SnowRefuge",
		X = -3240, Z = -5710, Yaw = 0, Sink = 1.5, Tone = "Pale",
		Boxes = {
			{ 0, 5, 0, 14, 10, 12 }, -- the hut
			{ 14, 6, 0, 2, 12, 14 }, -- the drying rack
			{ -14, 2, 4, 6, 3, 16 }, -- an upturned boat
			{ 8, 13, 10, 2, 26, 2 }, -- the marker pole
		},
		Note = "a lake fisher's hut, rack and upturned boat",
	}),
	-- E: the foothills aqueduct (creator, 10 Dec 2026: "Aqueduct line").
	fix({
		Id = "E1_RefugeSpring", Item = "E1", Region = "MountainAscent", Leg = "M1_WhitePassFoot>Altar_MountainRefuge",
		X = -7330, Z = -6630, Yaw = -152.98, Sink = 2, Tone = "Stone",
		Boxes = {
			{ 0, 3.6, 0, 25.5, 7.2, 17.5 }, -- intake tank: its basin floor (rim walls below, so the open tank is walked as drawn)
			{ -23, 13, 0, 16, 26, 20 }, -- spring house
			{ 19, 3.5, 0, 8, 7, 8 }, -- outlet
			{ 14, 5, 0, 2.5, 10, 22.5 }, { -13.9, 5, 0, 2.25, 10, 22.5 }, { 0, 5, 10, 25.5, 10, 2.5 }, { 0, 5, -10, 25.5, 10, 2.5 }, -- tank rim
		},
		Note = "the east source: intake tank and spring house on the Refuge shelf, where the water stair starts",
	}),
	fix({
		Id = "E0_Stair_01", Item = "E0", Region = "MountainAscent", Leg = "M1_WhitePassFoot>Altar_MountainRefuge",
		X = -7430, Z = -6579, Yaw = -130.19, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 22, 0, 22, 44, 22 }, -- drop tower
			{ 24, 4, 0, 26, 8, 26 }, -- basin at its downhill foot
		},
		Note = "water stair, station 1 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E0_Stair_03", Item = "E0", Region = "MountainAscent", Leg = "M1_WhitePassFoot>Altar_MountainRefuge",
		X = -7566, Z = -6379, Yaw = -141.63, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 22, 0, 22, 44, 22 }, -- drop tower
			{ 24, 4, 0, 26, 8, 26 }, -- basin at its downhill foot
		},
		Note = "water stair, station 3 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E0_Stair_04", Item = "E0", Region = "MountainAscent", Leg = "M2_RockSteps>Altar_MountainRefuge",
		X = -7686, Z = -6284, Yaw = -135.97, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 28, 0, 22, 56, 22 }, -- drop tower
			{ 24, 4, 0, 26, 8, 26 }, -- basin at its downhill foot
		},
		Note = "water stair, station 4 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E0_Stair_06", Item = "E0", Region = "MountainAscent", Leg = "M2_RockSteps>Altar_MountainRefuge",
		X = -7788, Z = -6112, Yaw = -91.88, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 28, 0, 22, 56, 22 }, -- drop tower
			{ 24, 4, 0, 26, 8, 26 }, -- basin at its downhill foot
		},
		Note = "water stair, station 6 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E0_Stair_07", Item = "E0", Region = "MountainAscent", Leg = "M2_RockSteps>Altar_MountainRefuge",
		X = -7792, Z = -5990, Yaw = -113.93, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 22, 0, 22, 44, 22 }, -- drop tower
			{ 24, 4, 0, 26, 8, 26 }, -- basin at its downhill foot
		},
		Note = "water stair, station 7 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E0_Stair_08", Item = "E0", Region = "MountainAscent", Leg = "M2_RockSteps>Altar_MountainRefuge",
		X = -7855, Z = -5848, Yaw = -91.32, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 28, 0, 22, 56, 22 }, -- drop tower
			{ 24, 4, 0, 26, 8, 26 }, -- basin at its downhill foot
		},
		Note = "water stair, station 8 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E0_Stair_09", Item = "E0", Region = "MountainAscent", Leg = "M2_RockSteps>Altar_MountainRefuge",
		X = -7858, Z = -5718, Yaw = -104.42, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 22, 0, 22, 44, 22 }, -- drop tower
			{ 24, 4, 0, 26, 8, 26 }, -- basin at its downhill foot
		},
		Note = "water stair, station 9 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E0_Stair_11", Item = "E0", Region = "MountainAscent", Leg = "M1_PassFoot>M2_RockSteps",
		X = -7909, Z = -5526, Yaw = -109.04, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 22, 0, 22, 44, 22 }, -- drop tower
			{ 24, 4, 0, 26, 8, 26 }, -- basin at its downhill foot
		},
		Note = "water stair, station 11 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E0_Stair_12", Item = "E0", Region = "MountainAscent", Leg = "M1_PassFoot>M2_RockSteps",
		X = -7958, Z = -5384, Yaw = -106.31, Sink = 2, Tone = "Stone",
		Boxes = {
			{ 0, 28, 0, 22, 56, 22 }, -- drop tower
			{ 24, 4, 0, 26, 8, 26 }, -- basin at its downhill foot
		},
		Note = "water stair, station 12 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E0_Stair_14", Item = "E0", Region = "MountainAscent", Leg = "M1_PassFoot>M2_RockSteps",
		X = -8040, Z = -5185, Yaw = -107.74, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 28, 0, 22, 56, 22 }, -- drop tower
			{ 24, 4, 0, 26, 8, 26 }, -- basin at its downhill foot
		},
		Note = "water stair, station 14 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E2_GallerySpring", Item = "E2", Region = "MountainAscent", Leg = "M2_RockSteps>M2_Gallery",
		X = -8340, Z = -5915, Yaw = -76.68, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 11, 0, 30, 22, 40 }, -- spring house
			{ 27, 29, 0, 22, 58, 22 }, -- intake tower
			{ 0, 25, 0, 34, 6, 44 }, -- roof slab
		},
		Note = "the west source: a spring house and intake tower under the cliff galleries",
	}),
	fix({
		Id = "E0_WestCascade_1", Item = "E0", Region = "MountainAscent", Leg = "M2_RockSteps>M2_Gallery",
		X = -8300, Z = -5746, Yaw = -85.51, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 28, 0, 16, 56, 16 }, -- drop tower
			{ 17, 4, 0, 18, 8, 18 }, -- basin at its downhill foot
		},
		Note = "west cascade, drop tower 1 of 4 down the Stair's flank from the Gallery spring",
	}),
	fix({
		Id = "E0_WestCascade_2", Item = "E0", Region = "MountainAscent", Leg = "M1_PassFoot>M2_RockSteps",
		X = -8285, Z = -5555, Yaw = -67, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 28, 0, 16, 56, 16 }, -- drop tower
			{ 17, 4, 0, 18, 8, 18 }, -- basin at its downhill foot
		},
		Note = "west cascade, drop tower 2 of 4 down the Stair's flank from the Gallery spring",
	}),
	fix({
		Id = "E0_WestCascade_3", Item = "E0", Region = "MountainAscent", Leg = "M1_PassFoot>M2_RockSteps",
		X = -8212, Z = -5383, Yaw = -64.76, Sink = 2, Tone = "Stone",
		Boxes = {
			{ 0, 28, 0, 16, 56, 16 }, -- drop tower
			{ 17, 4, 0, 18, 8, 18 }, -- basin at its downhill foot
		},
		Note = "west cascade, drop tower 3 of 4 down the Stair's flank from the Gallery spring; the lost chute crossed the Rock Steps road below it",
	}),
	fix({
		Id = "E0_WestCascade_4", Item = "E0", Region = "MountainAscent", Leg = "M1_PassFoot>M2_RockSteps",
		X = -8121, Z = -5190, Yaw = -72.5, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 28, 0, 16, 56, 16 }, -- drop tower
			{ 17, 4, 0, 18, 8, 18 }, -- basin at its downhill foot
		},
		Note = "west cascade, drop tower 4 of 4 down the Stair's flank from the Gallery spring",
	}),
	fix({
		Id = "E3_DivideHouse", Item = "E3", Region = "MountainAscent", Leg = "M1_PassFoot>M2_RockSteps",
		X = -8080, Z = -5060, Yaw = -55.84, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 9.55, 0, 24, 19.1, 24 }, -- sluice house
			{ 0, 30.1, 0, 8, 22, 8 }, -- sluice standard
		},
		Note = "the divide: a sluice house where the two sources meet; the Rim branch leaves east on arches and the main line drops south to the bank arcade",
	}),
	fix({
		Id = "E0_BankNorth", Item = "E0", Region = "MountainAscent", Leg = "M1_PassFoot>M2_RockSteps",
		X = -8110, Z = -4928, Yaw = -90, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 107.2, 26.7, 0, 22, 53.4, 26 }, -- pier
			{ 0, 9, 0, 30, 18, 22 }, -- wall
			{ 42.6, 14.4, 0, 22, 28.8, 26 }, -- pier
			{ 42.6, 59.43, 0, 38, 12, 28 }, { 107.2, 59.43, 0, 38, 12, 28 }, -- impost
			{ 54.4, 71.43, 0, 212.8, 12, 28 }, -- deck
		},
		Note = "bank arcade, north run: the channel leaves the hillside below the divide and walks out on walls, then piers, to the road arch",
	}),
	fix({
		Id = "E4_RimRoadArch", Item = "E4", Region = "MountainAscent", Leg = "G4_NorthRim>M1_PassFoot",
		X = -8110, Z = -4722.2, Yaw = -90, Sink = 2, Tone = "Stone", Straddles = true, Line = true,
		Boxes = {
			{ 34, 36, 0, 22, 72, 26 }, { -34, 31.25, 0, 22, 62.5, 26 }, -- pier
			{ -34, 78.01, 0, 38, 12, 28 }, { 34, 78.01, 0, 38, 12, 28 }, -- impost
			{ 0, 90.01, 0, 90, 12, 28 }, -- deck
		},
		Note = "the North Rim road passes under this arch of the bank arcade",
	}),
	fix({
		Id = "E0_BankSouth", Item = "E0", Region = "MountainAscent", Leg = "G4_NorthRim>M1_PassFoot",
		X = -8110, Z = -4628.5, Yaw = -90, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 178.9, 36.85, 0, 22, 73.7, 26 }, { 0, 34.85, 0, 22, 69.7, 26 }, { 59.6, 34.2, 0, 22, 68.4, 26 }, { 119.3, 34.9, 0, 22, 69.8, 26 }, -- pier
			{ 0, 79.67, 0, 38, 12, 28 }, { 59.6, 79.67, 0, 38, 12, 28 }, { 119.3, 79.67, 0, 38, 12, 28 }, { 178.9, 79.67, 0, 38, 12, 28 }, -- impost
			{ 86.5, 91.67, 0, 270.2, 12, 28 }, -- deck
		},
		Note = "bank arcade, south run, from the road arch to the bank tower",
	}),
	fix({
		Id = "E5_BankTower", Item = "E5", Region = "MountainAscent", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8110, Z = -4390, Yaw = -90, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 55.9, 0, 34, 111.8, 34 }, -- tower
			{ 26, 15, -10, 18, 30, 14 }, -- buttress
			{ 0, 114.8, 0, 40, 6, 40 }, -- cap
		},
		Note = "the bank tower above the Pass Foot: the main line turns for the Kiln valley and drops a level, and the Kiln leat leaves west",
	}),
	fix({
		Id = "E0_ScarpNorth", Item = "E0", Region = "MountainAscent", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8133.3, Z = -4334.2, Yaw = -112.68, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 60.5, 23.1, 0, 22, 46.2, 26 }, { 0, 18.35, 0, 22, 36.7, 26 }, { 121, 22.3, 0, 22, 44.6, 26 }, -- pier
			{ 0, 52.25, 0, 38, 12, 28 }, { 60.5, 52.25, 0, 38, 12, 28 }, { 121, 52.25, 0, 38, 12, 28 }, -- impost
			{ 47.9, 64.25, 0, 206.8, 12, 28 }, -- deck (12 longer at the tower end, so both corners sit inside the off-square tower)
		},
		Note = "scarp arcade, north half, from the bank tower",
	}),
	fix({
		Id = "E0_ScarpSouth", Item = "E0", Region = "AridBasin", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8203.3, Z = -4166.7, Yaw = -112.68, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 60.5, 27.4, 0, 22, 54.8, 26 }, { 0, 27.2, 0, 22, 54.4, 26 }, -- pier
			{ 0, 60.85, 0, 38, 12, 28 }, { 60.5, 60.85, 0, 38, 12, 28 }, -- impost
			{ 45.4, 72.85, 0, 151.3, 12, 28 }, -- deck (15 longer at the Fall, so both corners sit inside the off-square tower)
		},
		Note = "scarp arcade, south half, to the Fall",
	}),
	fix({
		Id = "E6_TheFall", Item = "E6", Region = "AridBasin", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8250, Z = -4055, Yaw = -88.8, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 47.8, 0, 30, 95.6, 30 }, -- drop tower on the lip
			{ 30, 31, 0, 26, 62, 24 }, { 56, 24, 0, 26, 48, 24 }, { 82, 18, 0, 26, 36, 24 }, -- cascade steps
		},
		Note = "the Fall: the drop tower on the scarp lip and three cascade steps down into the Kiln valley",
	}),
	fix({
		Id = "E0_ValleyNorth", Item = "E0", Region = "AridBasin", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8247.4, Z = -3931, Yaw = -88.8, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 176.4, 36.65, 0, 22, 73.3, 26 }, { 0, 11.05, 0, 22, 22.1, 26 }, { 58.8, 26.3, 0, 22, 52.6, 26 }, { 117.6, 35.45, 0, 22, 70.9, 26 }, -- pier
			{ 235.2, 35.5, 0, 22, 71, 26 },
			{ 0, 79.27, 0, 38, 12, 28 }, { 58.8, 79.27, 0, 38, 12, 28 }, { 117.6, 79.27, 0, 38, 12, 28 }, { 176.4, 79.27, 0, 38, 12, 28 }, -- impost
			{ 235.2, 79.27, 0, 38, 12, 28 },
			{ 108.6, 91.27, 0, 275.2, 12, 28 }, -- deck
		},
		Note = "valley arcade, north run, from the foot of the Fall to the broken span",
	}),
	fix({
		Id = "E7_BrokenSpan", Item = "E7", Region = "AridBasin", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8240, Z = -3578.3, Yaw = -88.8, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 18, 0, 22, 36, 26 }, { -58.8, 29, 0, 22, 58, 26 }, -- pier stumps
			{ 20, 4.5, 36, 30, 9, 20 }, { -16, 3.5, 44, 22, 7, 16 }, { 6, 3, 64, 14, 6, 12 }, -- fallen deck, west of the line toward the Kiln road
			{ -30, 4, -28, 16, 8, 14 }, -- fallen impost, east of the line
		},
		Note = "the broken span: three arches down, the two piers between them stumps, the deck lying in pieces on the valley floor toward the road",
	}),
	fix({
		Id = "E0_ValleySouth", Item = "E0", Region = "AridBasin", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8238.8, Z = -3519.5, Yaw = -88.8, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 43.5, 0, 22, 87, 26 }, { 58.8, 37.8, 0, 22, 75.6, 26 }, { 117.6, 29.6, 0, 22, 59.2, 26 }, -- pier
			{ 0, 93.01, 0, 38, 12, 28 }, { 58.8, 93.01, 0, 38, 12, 28 }, { 117.6, 93.01, 0, 38, 12, 28 }, -- impost
			{ 76.8, 105.01, 0, 175.6, 12, 28 }, -- deck
		},
		Note = "valley arcade, south run, from the broken span to the knoll tower",
	}),
	fix({
		Id = "E8_KnollTower", Item = "E8", Region = "AridBasin", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8235, Z = -3340, Yaw = -88.8, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 35.9, 0, 30, 71.8, 30 }, -- tower
			{ 0, 7, 25, 20, 14, 16 }, -- keeper's lean-to on the west face, under its roof
			{ 0, 74.8, 0, 36, 6, 36 }, -- cap
			{ 0, 16.47, 26.5, 20, 1, 16, 18.65 }, -- the lean-to roof, falling off the tower (art: 19.2 at z 20, 0.3375 a stud)
		},
		Note = "the knoll tower east of the Kiln Works: the line turns for the Cistern and drops a level; a keeper's lean-to against its west face",
	}),
	fix({
		Id = "E0_RavineArcade", Item = "E0", Region = "AridBasin", Leg = "Altar_BasinCistern>B3_KilnWorks",
		X = -8196.7, Z = -3207.4, Yaw = -73.88, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 222, 52.75, 0, 22, 105.5, 26 }, -- pier
			{ 0, 3.85, 0, 30, 7.7, 22 }, -- wall
			{ 42, 9.4, 0, 22, 18.8, 26 }, { 102, 22.25, 0, 22, 44.5, 26 }, { 162, 39, 0, 22, 78, 26 }, { 282, 34, 0, 22, 68, 26 }, -- pier
			{ 342, 21.35, 0, 22, 42.7, 26 }, { 402, 18.7, 0, 22, 37.4, 26 }, { 462, 18.95, 0, 22, 37.9, 26 },
			{ 42, 111.5, 0, 38, 12, 28 }, { 102, 111.5, 0, 38, 12, 28 }, { 162, 111.5, 0, 38, 12, 28 }, { 222, 111.5, 0, 38, 12, 28 }, -- impost
			{ 282, 111.5, 0, 38, 12, 28 }, { 342, 111.5, 0, 38, 12, 28 }, { 402, 111.5, 0, 38, 12, 28 }, { 462, 111.5, 0, 38, 12, 28 },
			{ 224.2, 123.5, 0, 532.5, 12, 28 }, -- deck
			{ 222, 70.5, 0, 142, 10, 26 }, -- lower tier
		},
		Note = "ravine arcade: from the knoll, where the channel leaves the ground, across the ravine to the castellum; the tall piers tied by a lower tier",
	}),
	fix({
		Id = "E9_Castellum", Item = "E9", Region = "AridBasin", Leg = "Altar_BasinCistern>B5_Canyon",
		X = -8055, Z = -2717, Yaw = -73.88, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 35.7, 0, 40, 71.4, 40 }, -- end tank
			{ 34, 15, 0, 26, 30, 30 }, -- outfall block
			{ 80, 20, 14, 22, 40, 26 }, { 152, 11, 26, 22, 22, 26 }, -- pier stumps of the last fall
			{ 0, 74.4, 0, 46, 6, 46 }, -- tank rim
		},
		Note = "the castellum on the Cistern's north rim: the end tank, and two pier stumps of the last fall toward the bowl",
	}),
	fix({
		Id = "E0_LeatHead", Item = "E0", Region = "MountainAscent", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8175.7, Z = -4390, Yaw = -180, Sink = 2, Tone = "Stone",
		Boxes = {
			{ 0, 17.5, 0, 16, 35, 20 }, -- pier
			{ 4.5, 39.98, 0, 106.4, 10, 18 }, -- deck
		},
		Note = "Kiln leat, head: the branch leaves the bank tower west toward the Kiln road",
	}),
	fix({
		Id = "E10_PassFootArch", Item = "E10", Region = "MountainAscent", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8275.4, Z = -4390, Yaw = -180, Sink = 2, Tone = "Stone", Straddles = true,
		Boxes = {
			{ 34, 18.1, 0, 16, 36.2, 20 }, { -34, 18.05, 0, 16, 36.1, 20 }, -- pier
			{ 0, 41.21, 0, 84, 10, 18 }, -- deck
			{ 0, 51.21, 9, 44, 10, 4 }, { 0, 51.21, -9, 44, 10, 4 }, -- attic, split into two parapets with a 14-wide channel between
		},
		Note = "the Pass Foot arch: the Kiln leat crosses the Kiln Works road on one span, its attic split into parapets either side of the channel",
	}),
	fix({
		Id = "E0_LeatWest", Item = "E0", Region = "MountainAscent", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8367.4, Z = -4390, Yaw = -180, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 232, 40.6, 0, 24, 81.2, 24 }, -- tower
			{ 0, 20.05, 0, 16, 40.1, 20 }, { 58, 21.8, 0, 16, 43.6, 20 }, -- pier
			{ 116, 12.5, 0, 16, 25, 20 }, -- stump
			{ 174, 26.5, 0, 16, 53, 20 }, -- pier
			{ 29.0, 20.18, 0, 16, 40.36, 20 }, -- pier (bay halved, shows 38)
			{ 8, 70.16, 0, 116, 10, 18 }, { 193, 70.16, 0, 54, 10, 18 }, -- deck
		},
		Note = "Kiln leat, west run along the shelf to its first drop tower; one pier a stump, its two spans down",
	}),
	fix({
		Id = "E0_LeatSouthA", Item = "E0", Region = "MountainAscent", Leg = "B5_Canyon>M1_PassFoot",
		X = -8640, Z = -4332, Yaw = -90, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 72, 16.9, 0, 16, 33.8, 20 }, -- pier
			{ 0, 8.45, 0, 60, 16.9, 16 }, -- wall
			{ 47.0, 15.29, 0, 16, 30.58, 20 }, -- pier (bay halved, shows 29)
			{ 61, 38.8, 0, 138, 10, 18 }, -- deck
		},
		Note = "Kiln leat, south run above the scarp (the corner span from the drop tower is down)",
	}),
	fix({
		Id = "E0_LeatSouthB", Item = "E0", Region = "AridBasin", Leg = "B5_Canyon>M1_PassFoot",
		X = -8640, Z = -4188, Yaw = -90, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 216, 16, 0, 24, 32, 24 }, -- stump of the fallen drop tower
			{ 0, 22.8, 0, 16, 45.6, 20 }, -- pier
			{ 72, 13, 0, 16, 26, 20 }, { 144, 11, 0, 16, 22, 20 }, -- stump
			{ -3, 80.4, 0, 22, 10, 18 }, -- deck
		},
		Note = "Kiln leat, ruined stretch beside the toll gate: one pier, two stumps and the stump of the fallen second drop tower, kept lower than the gate",
	}),
	fix({
		Id = "E0_LeatMid", Item = "E0", Region = "AridBasin", Leg = "Altar_BasinCistern>B5_Canyon",
		X = -8620, Z = -3839.2, Yaw = -81.44, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 201.4, 42.15, 0, 24, 84.3, 24 }, -- tower
			{ 0, 11.15, 0, 60, 22.3, 16 }, -- wall
			{ 67.1, 18.05, 0, 16, 36.1, 20 }, { 134.3, 26.1, 0, 16, 52.2, 20 }, -- pier
			{ 100.7, 21.83, 0, 16, 43.66, 20 }, -- pier (bay halved, shows 42)
			{ 165.9, 30.06, 0, 16, 60.11, 20 }, -- pier (bay halved, shows 58)
			{ 77.9, 73.33, 0, 223, 10, 18 }, -- deck
		},
		Note = "Kiln leat, lower run: a low channel wall rising to piers as the ground falls, to the third drop tower",
	}),
	fix({
		Id = "E0_LeatFoot", Item = "E0", Region = "AridBasin", Leg = "Altar_BasinCistern>B5_Canyon",
		X = -8582, Z = -3573.3, Yaw = -83.16, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 67.1, 20.15, 0, 16, 40.3, 20 }, -- pier
			{ 0, 12, 0, 60, 24, 16 }, -- wall
			{ 35.1, 45.33, 0, 180.4, 10, 18 }, -- deck
		},
		Note = "Kiln leat, foot: the last two bays to the Kiln tank",
	}),
	fix({
		Id = "E11_KilnTank", Item = "E11", Region = "AridBasin", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8566, Z = -3440, Yaw = -83.16, Sink = 2, Tone = "Stone",
		Boxes = {
			{ 66, 3, -10, 16, 6, 8 }, -- trough toward the kiln stacks
			{ 0, 33.8, 0, 18, 67.6, 18 }, -- delivery tower
			{ 30, 4.6, 0, 31.5, 9.2, 23.5 }, -- settling tank: its basin floor (rim walls below)
			{ 52, 12, -7, 3, 24, 3 }, { 52, 12, 7, 3, 24, 3 }, -- sluice gate posts
			{ 52, 27.72, 0, 3, 3, 20 }, -- gate lintel
			{ 13, 6, 0, 2.5, 12, 28.5 }, { 47, 6, 0, 2.5, 12, 28.5 }, { 30, 6, 13, 31.5, 12, 2.5 }, { 30, 6, -13, 31.5, 12, 2.5 }, -- tank rim
		},
		Note = "the Kiln tank: delivery tower where the leat ends, a settling tank with its sluice gate frame, and a trough toward the kiln stacks",
	}),
	fix({
		Id = "E0_RimHead", Item = "E0", Region = "MountainAscent", Leg = "M1_PassFoot>M2_RockSteps",
		X = -8053, Z = -5020.3, Yaw = -55.84, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 120, 29.25, 0, 20, 58.5, 20 }, -- tower
			{ 0, 6.35, 0, 60, 12.7, 16 }, -- wall
			{ 70.0, 13.49, 0, 16, 26.98, 20 }, -- pier (bay halved, shows 25)
			{ 37, 47.48, 0, 146, 10, 18 }, -- deck
		},
		Note = "Rim branch, head: the first spans from the divide to the branch's first drop tower",
	}),
	fix({
		Id = "E0_RimA", Item = "E0", Region = "MountainAscent", Leg = "G4_NorthRim>M1_PassFoot",
		X = -7937.9, Z = -4850.6, Yaw = -55.84, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 85.4, 19.15, 0, 16, 38.3, 20 }, -- pier
			{ 0, 9.45, 0, 60, 18.9, 16 }, -- wall
			{ 53.7, 16.68, 0, 16, 33.35, 20 }, -- pier (bay halved, shows 31)
			{ 9.2, 43.29, 0, 168.4, 10, 18 }, -- deck
		},
		Note = "Rim branch, down to the shelf above the North Rim road",
	}),
	fix({
		Id = "E0_RimB", Item = "E0", Region = "MountainAscent", Leg = "G4_NorthRim>M1_PassFoot",
		X = -7848.6, Z = -4734.3, Yaw = -47.82, Sink = 2, Tone = "Stone",
		Boxes = {
			{ 0, 24.05, 0, 16, 48.1, 20 }, { 61.7, 22.75, 0, 16, 45.5, 20 }, { 123.4, 21.75, 0, 16, 43.5, 20 }, -- pier
			{ 246.8, 10.5, 0, 16, 21, 20 }, -- stump
			{ 308.5, 22.45, 0, 16, 44.9, 20 }, { 370.2, 23, 0, 16, 46, 20 }, -- pier
			{ 30.9, 24.23, 0, 16, 48.45, 20 }, -- pier (bay halved, shows 46)
			{ 92.6, 22.06, 0, 16, 44.11, 20 }, -- pier (bay halved, shows 42)
			{ 339.4, 23.67, 0, 16, 47.35, 20 }, -- pier (bay halved, shows 45)
			{ 38.8, 53.07, 0, 185.1, 10, 18 }, { 339.3, 53.07, 0, 77.7, 10, 18 }, -- deck
		},
		Note = "Rim branch, along the shelf north of the road: standing spans at each end, one station gone and one a stump between",
	}),
	fix({
		Id = "E0_RimC", Item = "E0", Region = "MountainAscent", Leg = "G4_NorthRim>M1_PassFoot",
		X = -7463, Z = -4460, Yaw = 0, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 411, 33.65, 0, 24, 67.3, 24 }, -- tower
			{ 0, 9, 0, 16, 18, 20 }, -- stump
			{ 137, 17.1, 0, 16, 34.2, 20 }, { 205.5, 17.75, 0, 16, 35.5, 20 }, -- pier
			{ 342.5, 9.5, 0, 16, 19, 20 }, -- stump
			{ 171.2, 17.50, 0, 16, 34.99, 20 }, -- pier (bay halved, shows 33)
			{ 171.2, 56.31, 0, 84.5, 10, 18 }, -- deck
		},
		Note = "Rim branch, the long ruined run east: two stumps, one standing span and the second drop tower; four stations gone",
	}),
	fix({
		Id = "E0_RimD", Item = "E0", Region = "MountainAscent", Leg = "G4_NorthRim>M1_PassFoot",
		X = -6983.5, Z = -4460, Yaw = 0, Sink = 2, Tone = "Stone",
		Boxes = {
			{ 68.5, 6.5, 0, 16, 13, 20 }, -- stump
			{ 0, 12, 0, 60, 24, 16 }, -- wall
			{ -24.2, 34.94, 0, 64.5, 10, 18 }, -- deck
		},
		Note = "Rim branch, one span past the drop tower, then a stump",
	}),
	fix({
		Id = "E0_RimE", Item = "E0", Region = "MountainAscent", Leg = "G4_NorthRim>M1_PassFoot",
		X = -6852.5, Z = -4420, Yaw = -32.62, Sink = 2, Tone = "Stone",
		Boxes = {
			{ 0, 17.8, 0, 16, 35.6, 20 }, -- pier
			{ 31.85, 40.58, 0, 79.7, 10, 18 }, -- deck (8.5 longer at the tower, so both corners sit inside the off-square tower)
		},
		Note = "Rim branch, the last standing span into the Rim tower",
	}),
	fix({
		Id = "E12_RimTower", Item = "E12", Region = "MountainAscent", Leg = "G4_NorthRim>M1_PassFoot",
		X = -6790, Z = -4380, Yaw = -66.5, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 28.3, 0, 22, 56.6, 22 }, -- tower
			{ 75, 8.1, 0, 12, 16.2, 14 }, { 150, 12.85, 0, 12, 25.7, 14 }, -- low stumps stepping down to the standing ruined span at the rim
			{ 0, 59.6, 0, 30, 6, 30 }, -- cap
		},
		Note = "the Rim tower: the branch's last drop, from the big arcade down to the small one whose last span still stands at the North Rim",
	}),
}

-- Footprint corners of a box in world X, Z (CFrame.Angles(0, rad(Yaw), 0): x' = lx cos + lz sin, z' = -lx sin + lz cos).
function MapGreybox.corners(f: Fix, b: Box): { { number } }
	local c, s = math.cos(math.rad(f.Yaw)), math.sin(math.rad(f.Yaw))
	local out = {}
	for _, k in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 }, { 0, 0 } } do
		local lx, lz = b[1] + k[1] * b[4] / 2, b[3] + k[2] * b[6] / 2
		table.insert(out, { f.X + lx * c + lz * s, f.Z - lx * s + lz * c })
	end
	return out
end

-- The fix's base: the lowest ground under any of its footprints, less Sink.
function MapGreybox.base(f: Fix, heightAt: (number, number) -> number): number
	local lo = math.huge
	for _, b in f.Boxes do
		for _, p in MapGreybox.corners(f, b) do
			lo = math.min(lo, heightAt(p[1], p[2]))
		end
	end
	return lo - f.Sink
end

export type Placed = { X: number, Y: number, Z: number, Yaw: number, Tilt: number, SX: number, SY: number, SZ: number }

-- Terrain's drawn surface stands about 2 above heightAt (4-stud voxels; 1.5 to 2.7 at 14 points in Play, 9 Dec).
MapGreybox.Surface = 2

-- How far a box's lowest point stands over the base: its centre less its vertical half-extent, tilt included.
function MapGreybox.lift(b: Box): number
	local t = math.rad(b[7] or 0)
	return b[2] - (b[6] / 2 * math.abs(math.sin(t)) + b[5] / 2 * math.cos(t))
end

local function isGround(b: Box): boolean
	return MapGreybox.lift(b) <= 0.5 and (b[7] or 0) == 0
end

-- Every box of a fix in world terms: centre, yaw and tilt in degrees, size.
function MapGreybox.place(f: Fix, heightAt: (number, number) -> number): { Placed }
	local base = MapGreybox.base(f, heightAt)
	local c, s = math.cos(math.rad(f.Yaw)), math.sin(math.rad(f.Yaw))
	local function seat(b: Box): (number, number)
		-- a ground box's world bottom and top: from the base up to its height over its own highest ground
		local hi = -math.huge
		for _, p in MapGreybox.corners(f, b) do
			hi = math.max(hi, heightAt(p[1], p[2]))
		end
		local top = math.max(base + b[2] + b[5] / 2, hi + MapGreybox.Surface + math.max(b[2] + b[5] / 2 - f.Sink, 1))
		return base, top
	end
	local shift = 0
	local first = f.Boxes[1]
	if not f.OnLandmark and isGround(first) then
		local _, top = seat(first)
		shift = top - (base + first[2] + first[5] / 2)
	end
	local out = {}
	for _, b in f.Boxes do
		local y, sy = base + b[2] + shift, b[5]
		if not f.OnLandmark and isGround(b) then
			local lo, top = seat(b)
			y, sy = (lo + top) / 2, top - lo
		elseif not f.OnLandmark and (b[7] or 0) ~= 0 and MapGreybox.lift(b) <= 0.5 then
			-- a tilted slab on the ground (a shed scale): rests on the mean ground under its own footprint
			local sum, n = 0, 0
			for _, p in MapGreybox.corners(f, b) do
				sum += heightAt(p[1], p[2])
				n += 1
			end
			y = sum / n - f.Sink + b[2]
		end
		table.insert(out, {
			X = f.X + b[1] * c + b[3] * s, Y = y, Z = f.Z - b[1] * s + b[3] * c,
			Yaw = f.Yaw, Tilt = b[7] or 0, SX = b[4], SY = sy, SZ = b[6],
		})
	end
	return out
end

-- A7 (near-line main legs) is a check in the vantage renders, so it has no blocks here.
MapGreybox.Checks = { "A7" }

table.freeze(MapGreybox.Fixes)
return table.freeze(MapGreybox)

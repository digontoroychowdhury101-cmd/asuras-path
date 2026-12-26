--!strict
-- Open-world landmark layout (LANDMARK-BUILD-SPEC, "Shared rules"). Pure numbers, no Roblox types; tools/test_landmark_layout.luau
-- checks every entry against the real Overworld (region box, 250-stud clearance, roads, rivers, terrain, orientation).
-- Frame per landmark: Origin = kit foot-centre on the terrain (studs, world), Yaw in degrees about +Y. The Blender kits face +Y
-- (tunnel mouth) = glTF -Z, and a Roblox import is glTF turned 180 deg about Y (tools/assets/glb_split.py), so the mouth is model
-- +Z and the front in world XZ is (sin Yaw, cos Yaw) for CFrame.Angles(0, rad(Yaw), 0). Every kit piece of a landmark shares
-- the origin; Foot places each GLB's own foot frame back on it so the pieces line up exactly as baked.
local Layout = {}
-- The much larger, round ring for Anselm (creator, 26 Dec 2026). Read once, as this module loads, on server and client: the Workspace
-- attribute is saved in the place or set before Play, never flipped during one. Outside Roblox there is no workspace: then it is off.
do
	local ok, on = pcall(function() return (workspace :: any):GetAttribute("AsuraWideLake") end)
	Layout.WideLake = ok and on == true
end

export type Vec = { X: number, Y: number, Z: number }

-- A sandstone hoodoo as terrain seats (kit axes): rounded lumps every 12 studs from z0 up to z1, wandering off the centre (cx, cy)
-- and thinning from radius r0 to r1 (Sandstone, the ravine wall's own rock; Rock renders slate blue here), then a flat cylinder cap whose top is z1 under whatever stands
-- on it. The Blender context render reads these same seats through tools/amberfall_wall_profile.luau.
local function hoodoo(seats: { any }, cx: number, cy: number, z0: number, z1: number, r0: number, r1: number, capR: number)
	local z, k = z0, 0
	while z <= z1 - r1 - 6 do -- the last lump stays under the cap's flat top
		local t = (z - z0) / (z1 - z0)
		local r = r0 + (r1 - r0) * t + 3 * math.sin(z * 0.05)
		local ox, oy = 6 * math.sin(z * 0.021 + 1), 6 * math.cos(z * 0.017)
		local d = math.floor(2 * r + 0.5)
		table.insert(seats, { Kit = { math.floor(cx + ox + 0.5), math.floor(cy + oy + 0.5), z }, Size = { d, d, d },
			Material = "Sandstone", Shape = "Ball" })
		if k % 3 == 1 then -- a shoulder lump off the side, so the outline is never a smooth column
			local a = k * 2.4
			local s = math.floor(r * 1.1 + 0.5)
			table.insert(seats, { Kit = { math.floor(cx + ox + r * 0.75 * math.cos(a) + 0.5),
				math.floor(cy + oy + r * 0.75 * math.sin(a) + 0.5), z - 4 }, Size = { s, s, s }, Material = "Sandstone", Shape = "Ball" })
		end
		z += 12
		k += 1
	end
	table.insert(seats, { Kit = { cx, cy, z1 - 9 }, Size = { 2 * capR, 2 * capR, 18 }, Material = "Sandstone", Shape = "Cylinder" })
	return seats
end

Layout.Landmarks = {
	-- Bellwood: the Fallen Giant's Face (tools/blender/landmarks/bellwood_giant_face.py + bellwood_giant_crown.py). Chosen by a
	-- site search (mac-85): flat forest floor 149 studs off the Bell Terrace > Hermit Hut road, mouth toward the road, the
	-- hidden basin directly behind the face, with clearances checked against roads and rivers.
	Bellwood = {
		Region = "Forest",
		Origin = { X = -3430, Y = 184, Z = -2350 },
		-- TerrainBox (win-133): world XZ box round every terrain write the build makes (seats; bore, basin, lake, approach, Hollow),
		-- 8 studs past the fills. The seats and the carve wait only for the generator's tiles under it, and the generator writes those
		-- right after the altars (OverworldService). Waiting on the whole region held Bellwood's lake back for minutes.
		-- tools/test_vesperhold_loader.luau checks every fill a build makes against it.
		TerrainBox = { X0 = -4920, Z0 = -3160, X1 = -3360, Z1 = -1432 },
		Yaw = 94,
		FootprintRadius = 82, -- face bbox 126 x 104 half-diagonal
		MinClearance = 250,
		-- The eye leads underground (creator 2026-11-22): level into the lower eye socket, then a bending descent of 35 studs over
		-- 150 (kit, Blender axes: +Y = mouth, Z up). The mesh bore ends at End; terrain carves the rest of the passage to the basin.
		-- Path = the bore centre line (TUNNEL in bellwood_giant_face.py, radius Radius); the walk floor runs 8 below it.
		Tunnel = { Width = 16.4, Height = 16.4, Length = 150, Descent = 35, Run = 140, End = { X = -24, Y = -80, Z = -35 }, Radius = 8.2,
			Path = { { -4, 60, 8 }, { -4, 34, 8 }, { 2, 14, 3 }, { 8, -8, -5 }, { 4, -32, -13 }, { -8, -56, -21 }, { -24, -80, -27 } },
			-- Two warm lantern niches (spec): kit points 5 studs off the centre line toward the wall, 1.5 under it.
			Lanterns = { { 4, 24, 4 }, { 2.5, -46, -18.5 } },
			-- Terrain passage on from the mesh End, level at the basin floor, out through the rim into the basin (kit axes, centre line).
			-- Enlarged basin (22 Nov, BELLWOOD_EXPANSION_PLAN): the front shore is 190 behind the origin, so the level passage runs on to
			-- kit y -215 (24 studs inside the bowl, ellipse 0.92) and the exit opens at the shore.
			Passage = { { -24, -80, -27 }, { -28, -104, -27 }, { -30, -132, -27 }, { -34, -165, -27 }, { -38, -195, -27 }, { -41, -215, -27 } } },
		-- Hidden basin (spec): an ellipse Width across x Depth along the front, centre Back studs behind the origin. Bed = lake bed top
		-- relative to Origin.Y, on the 4-stud voxel grid (a bed top inside a voxel ate the water, mac-88) and 1 under the passage floor;
		-- Water = lake depth over it. A rock rim Thick studs wide rings it, RimRise over the
		-- local surface (plus a little wobble), so no road sees in (tools/test_landmark_layout.luau casts from 8 road points).
		-- TempleTop = how high over the floor the temple may stand and stay hidden.
		-- Deep = how much deeper the lake gets Shelf studs in from the shore (mac-89: a 2.5-stud lake showed the bed's voxel ridges
		-- through the water as dark dashes); keeps the deep bed on the 4-stud voxel grid.
		-- Enlarged 22 Nov 2026 to 1400 x 1120, centre 750 behind the origin (BELLWOOD_EXPANSION_PLAN.md, survey.luau): Thick 40, RimRise 60,
		-- Shelf 60, Segments 320 rim chords (~27 studs each). Along/Across in Temple, Gate and Route are this file's basin axes (Along toward the
		-- face, Across to the left in the exit view); the plan writes both with the opposite sign.
		Basin = { Back = 750, Width = 1400, Depth = 1120, Bed = -36, Water = 2.5, Thick = 40, RimRise = 60, Segments = 320, TempleTop = 70, Deep = 8, Shelf = 60,
			-- Keep the steep apron above the eye passage open from the back of the giant face to the basin's front shore.
			Apron = { Back = 76, HalfWidth = 144 },
			-- The Sunken Temple hall (tools/blender/landmarks/bellwood_temple_hall.py, mac-90): its origin (platform centre, foot) stands
			-- Across/Along studs off the basin centre (basin axes: Along = toward the face) and Lift over the lake bed, so the stair
			-- wades in and the deck (Deck over the foot) is just over the water. Radius = footprint half-diagonal, Height = roof top.
			-- It turns to face the passage exit (LandmarkWorld.templeFrame). Foot = GLB foot frame from its manifest (model axes).
			Temple = { Model = "Bellwood_TempleHall", Across = -110, Along = 20, Lift = -1, Radius = 55, Deck = 3.6, Height = 59.4,
				Foot = { X = 0, Y = 0, Z = 4.115 } },
			ColossalTemple = { Model = "Bellwood_ColossalTemple", Across = 30, Along = -115, Lift = 2,
				Pieces = {
					{ Model = "Bellwood_ColossalTemple", X = 0.0000, Y = 0.0000, Z = 0.0000, Yaw = 0.000, Foot = { X = -17.0630, Y = -1.4770, Z = -50.9424 } },
					{ Model = "Bellwood_ColossalGuardianEast", X = -54.5352, Y = 29.9900, Z = 202.9500, Yaw = 0.380, Foot = { X = -0.0405, Y = 0.0250, Z = 0.2623 } },
					{ Model = "Bellwood_ColossalGuardianWest", X = 54.0195, Y = 33.5100, Z = 193.5500, Yaw = -0.380, Foot = { X = -0.1429, Y = 0.0250, Z = 0.3048 } },
				},
				-- The soffit sub's closed box stood in front of the hall's rear colonnade as an unlit black wall (win-85). It is left out,
				-- and the last two accents light the colonnade it hid.
				Omit = { "Bellwood_ColossalTemple__Soffit04_01_Part01" },
				Accents = { { 0, 133, -52, 36, 1.55 }, { -22, 140, -46, 34, 1.35 },
					{ 22, 140, -46, 34, 1.35 }, { -47, 124, -47, 30, 1.05 }, { 47, 124, -47, 30, 1.05 },
					{ -30, 130, -128, 50, 2.6 }, { 30, 130, -128, 50, 2.6 } },
				Chimes = { X = 0, Y = 132, Z = -58 },
				-- Root grip (win-113, tools/blender/landmarks/bellwood_root_grip.py): below z 160 the v20 roots lay on the terraces as
				-- thin, even hoses. Braided, flattened roots, draped on the recipe's own stone, start on the cut rings and replace
				-- every pack bark section under the cut. The model shares the pack's recipe origin. Foot = its bbox (centre X/Z,
				-- min Y) in model axes. LandmarkWorld omits Replaces only once the grip has placed.
				RootGrip = { Model = "Bellwood_RootGrip", Foot = { X = 2.7100, Y = -1.4100, Z = 54.3350 }, Replaces = {
					"Bellwood_ColossalTemple__BarkTwigsR03_01_Part01", "Bellwood_ColossalTemple__RootsR02_01_Part01",
					"Bellwood_ColossalTemple__RootsR02_01_Part02", "Bellwood_ColossalTemple__RootsR02_02_Part01",
					"Bellwood_ColossalTemple__RootsR02_02_Part02", "Bellwood_ColossalTemple__RootsR02_03_Part01",
					"Bellwood_ColossalTemple__RootsR02_03_Part02", "Bellwood_ColossalTemple__RootsR03_01a_Part01",
					"Bellwood_ColossalTemple__RootsR03_01b_Part01", "Bellwood_ColossalTemple__RootsR03_02_Part01",
					"Bellwood_ColossalTemple__RootsR03_02_Part02", "Bellwood_ColossalTemple__RootsR03_03_Part01",
					"Bellwood_ColossalTemple__RootsR04_01_Part01", "Bellwood_ColossalTemple__RootsR04_01_Part02",
					"Bellwood_ColossalTemple__RootsR04_02_Part01", "Bellwood_ColossalTemple__RootsR04_02_Part02",
					"Bellwood_ColossalTemple__RootsR04_03_Part01", "Bellwood_ColossalTemple__RootsR05_01a_Part01",
					"Bellwood_ColossalTemple__RootsR05_01b_Part01", "Bellwood_ColossalTemple__RootsR05_02_Part01",
					"Bellwood_ColossalTemple__RootsR05_02_Part02", "Bellwood_ColossalTemple__RootsR05_03_Part01",
					"Bellwood_ColossalTemple__RootsR05_03_Part02", "Bellwood_ColossalTemple__RootsR06_01_Part01",
					"Bellwood_ColossalTemple__RootsR07_01_Part01",
				} },
				-- v22 tree bake (bark islands ~125/255) is 4 to 6 times brighter than v21's; this place's light lifts it to bone white
				-- with grain read as streaks. Multiplies the ColorMap of every Crown/Roots/BarkTwigs part; tuned in Play 15 Dec.
				BarkTint = { 0.45, 0.40, 0.34 },
				-- Footings (win-112, tools/blender/landmarks/bellwood_footings.py): the back and flanks stood as sheer coursed walls cut off
				-- flat on the bed. Bedrock shelves, stepped buttresses and scree stand against them. X/Z in the temple frame
				-- (LandmarkWorld.templeFrame: +Z to the passage exit, +X right), measured in a Studio probe of the placed pack: back wall
				-- z ~ -312, main flanks x ~ -294 / +290 from the back to z ~ -40, the right lower terrace x ~ +234 (the gate towers
				-- dress the left one). Yaw (degrees)
				-- turns the piece's front (model +Z) out of the wall. Lift is the pivot under the temple foot. R = scaled half footprint
				-- (test_bellwood_fit keeps it clear of the gate towers and the stair).
				Footings = { Scale = 2.5, Lift = -3, Pieces = {
					{ Model = "Bellwood_FootingButtress", X = -205, Z = -312, Yaw = 180, R = 35 },
					{ Model = "Bellwood_FootingBedrock", X = -98, Z = -314, Yaw = 183, R = 80 },
					{ Model = "Bellwood_FootingButtress", X = 12, Z = -312, Yaw = 180, R = 35 },
					{ Model = "Bellwood_FootingBedrock", X = 128, Z = -316, Yaw = 177, R = 80 },
					{ Model = "Bellwood_FootingButtress", X = 236, Z = -312, Yaw = 180, R = 35 },
					{ Model = "Bellwood_FootingScree", X = -120, Z = -352, Yaw = 195, R = 40 },
					{ Model = "Bellwood_FootingScree", X = 160, Z = -354, Yaw = 170, R = 40 },
					{ Model = "Bellwood_FootingScree", X = -290, Z = -322, Yaw = -135, R = 40 },
					{ Model = "Bellwood_FootingScree", X = 282, Z = -322, Yaw = 135, R = 40 },
					{ Model = "Bellwood_FootingBedrock", X = -294, Z = -235, Yaw = -90, R = 80 },
					{ Model = "Bellwood_FootingButtress", X = -292, Z = -130, Yaw = -90, R = 35 },
					{ Model = "Bellwood_FootingScree", X = -296, Z = -75, Yaw = -95, R = 40 },
					{ Model = "Bellwood_FootingBedrock", X = 290, Z = -230, Yaw = 92, R = 80 },
					{ Model = "Bellwood_FootingButtress", X = 290, Z = -130, Yaw = 90, R = 35 },
					{ Model = "Bellwood_FootingScree", X = 292, Z = -60, Yaw = 85, R = 40 },
					{ Model = "Bellwood_FootingBedrock", X = 234, Z = 90, Yaw = 90, R = 80 },
					{ Model = "Bellwood_FootingScree", X = 236, Z = 195, Yaw = 100, R = 40 },
				} },
				-- Causeway bays on the colossal approach (win-132; bellwood-extension-plan.md "Lake causeways", rows checked in
				-- work/win-132/reviews/bellwood_ext_rows.md): drowned causeway pieces from the Bellwood extension kit
				-- (BellwoodExtKitRegistry), placed by LandmarkWorld.causewayFrame on the paths LandmarkWorld.approachPaths gives. Path = Main
				-- (passage exit to stair toe) or Branch (from 24 percent of the way back up Main to the gate stair); Run = studs from the
				-- path's start to the bay's middle; Pivot = the authored pivot (Blender Z 0) over the water surface, 0.2 under it (Broken
				-- 0.25) so the waterline band shows. Models, from assets/source/overworld/upload/bellwood_ext/upload_manifest.json: Foot = the
				-- foot (bbox centre X/Z, bbox minimum Y, where Kit.place puts its frame) from the pivot in Roblox model axes (the import turns
				-- glTF 180 deg about Y, so the manifest's centre_x and centre_z change sign); Size = the footprint across (X) and along (Z).
				-- Fill = the top of the fill under the bay, over the water: the Ford beds its stones 1.2 in it, the others stand 0.12 to 0.25
				-- in it; FillWidth = that fill's least width. LandmarkWorld.colossalApproach lowers the fill there only when every bay
				-- stands, and cuts it at each bay's ends, so the walk from the passage and between the decks stays dry.
				Approach = {
					FillWidth = 16,
					Models = {
						Bell_Causeway_Straight = { Foot = { X = 0, Y = -2.42, Z = 0.005 }, Size = { X = 15.66, Z = 40.05 }, Fill = -2.5 },
						Bell_Causeway_Broken = { Foot = { X = 0.205, Y = -2.5, Z = 0.005 }, Size = { X = 16.27, Z = 39.96 }, Fill = -2.5 },
						Bell_Causeway_Ford = { Foot = { X = 0.031, Y = -2.013, Z = 0 }, Size = { X = 14.82, Z = 40.07 }, Fill = -1 },
					},
					Bays = {
						-- Main: whole near the passage, then sunk, then only stepping stones before the trial's open water
						{ Path = "Main", Run = 24, Model = "Bell_Causeway_Straight", Pivot = -0.20 },
						{ Path = "Main", Run = 64, Model = "Bell_Causeway_Straight", Pivot = -0.20 },
						{ Path = "Main", Run = 104, Model = "Bell_Causeway_Broken", Pivot = -0.25 },
						{ Path = "Main", Run = 144, Model = "Bell_Causeway_Ford", Pivot = -0.20 },
						-- Branch: broken just past the trial's arena, whole where it meets the gate stair
						{ Path = "Branch", Run = 192, Model = "Bell_Causeway_Broken", Pivot = -0.25 },
						{ Path = "Branch", Run = 232, Model = "Bell_Causeway_Straight", Pivot = -0.20 },
					},
				},
			},
			-- The Hollow (creator 2026-11-23: the eye leads underground, so no sky over the colossal temple): a basalt vault springs from
			-- the rim and closes at Apex over the crown. Its cross-section is a superellipse of power Power, Inset studs past the shore at
			-- the spring and Shell thick, with a Rock skin outside so from the forest it reads as a mountain. Power 4 and Apex 1160
			-- clear every crown mesh's bounds by 29 studs (mac-95 Studio check). Light lives inside it: amber veins on the vault meet in a stone iris above the tree, crystal-tipped stalactites hang over the crown,
			-- glowstones line the shallows and motes drift up. Built only with the colossal pack (the old hall keeps its open sky).
			-- Preload: clients within this many studs of the basin centre start fetching the temple's maps (win-85: fetched on sight,
			-- ~600 2048 maps rendered white for ~30 s); 1500 reaches 750 past the giant's face on the forest approach.
			Cavern = { Apex = 1160, Power = 4, Inset = 6, Shell = 20, Step = 20, Columns = 160, Iris = 70, Veins = 12,
				Stalactites = 36, TipFloor = 975, Glowstones = 64, Preload = 1500 },
			-- The temple's twin gate towers and moss stair (tools/blender/landmarks/bellwood_gate_towers.py, mac-91; concept bellwood_3,
			-- left third): origin = tower-line centre on the bed, Across/Along/Lift as the temple, front (model +Z) to the basin centre
			-- (LandmarkWorld.gateFrame). Model Z: lowest step front edge at Steps, landing (Width wide, top Landing over the origin) back
			-- to Back; the stair climbs away from the lake to a terrain ledge (LandmarkWorld.gateFills). Height = finial top.
			-- Foot from assets/source/landmarks/bellwood_gate/manifest.json (bbox x -27.06..27.33, y -40.8..13.49, z min -0.58).
			-- Scale (mac-99 reveal): at 1x the towers stood 51 studs at the foot of the 795-stud colossal temple; at 3x they hold the
			-- bellwood_3 left third. The numbers below are the 1x kit's times Scale; the stair's 0.5 riser becomes 1.5, still walkable.
			-- Across 250 / Along 120 (was 150 / 140): the 126-stud footprint at the old spot left no seat for the temple base (test_bellwood_fit).
			Gate = { Model = "Bellwood_GateTowers", Across = 250, Along = 120, Lift = 0, Scale = 3, Radius = 42 * 3, Steps = 10 * 3, Back = -40.8 * 3,
				Width = 15 * 3, Landing = 14 * 3, Height = 50.2 * 3, Foot = { X = -0.135 * 3, Y = -0.58 * 3, Z = -13.655 * 3 } },
			-- Grandmaster Shen's lake trial (win-106; Overworld.ShenLake, tools/test_shen_lake.luau): the arena is the open water before
			-- the colossal stair, Across/Along its centre (basin axes), Width across x Depth along, Height tall with its floor Sink under
			-- the water. Still = how far over the water the stilled surface (an invisible floor) holds the fighters. The causeway from the
			-- stair toe (Toe studs out from the temple foot, as LandmarkWorld.colossalApproach) runs through it; Outside/Inside are Out/In
			-- studs along that causeway. Relic: the altar on the upper hall floor, Run along the temple's front axis and Rise over its foot
			-- (LandmarkWorld.colossalTempleCollision HallFloor: top 113, run -40..-128).
			ShenLake = { Across = 40, Along = 255, Width = 180, Depth = 170, Height = 100, Sink = 50, Still = 0.4, Toe = 258, Out = 12, In = 45,
				Relic = { Run = -80, Rise = 113 },
				-- With AsuraWideLake: a round ring. Across/Along its centre, where he waits. The stair foot stays 20 studs outside it, and
				-- 46 are free before the tunnel mouth. It closes behind whoever is Deep studs inside its edge, or has come Wander studs
				-- through it (along the edge, past him); he strikes from Near studs, or after Seconds.
				Wide = { Across = -20, Along = 325, Radius = 165, In = 65, Deep = 60, Meet = { Near = 28, Seconds = 25, Wander = 90 } } },
			-- Walkable route gate landing -> rim -> forest (plan section 3; Layout.route builds it, LandmarkWorld.routeFills writes it): a
			-- Width-wide causeway from the landing to the left shore at Theta (degrees on the ring, Layout.basinRing's angle), a switchback of
			-- legs rising Rise each at slope Slope (rise/run, 22 deg) with Pad-long landings, parked Margin off the cliff, topping out on the rim
			-- segment's own cap, across it and down the outer slope, then Forest studs on into the forest. Max = hard gradient limit (deg).
			Route = { Theta = 60, Width = 14, Rise = 22, Slope = 0.4, Pad = 16, Margin = 10, Forest = 90, Step = 4, Max = 35 },
			-- The reveal's foreground (concepts/bellwood_3, mac-102): rocks, a half-sunk wreck, a floating log and reeds between the exit
			-- and the temple, from uploaded kit pieces (Bellwood, Slice and Saltreach kits). Across/Along as Temple; Lift over the lake bed,
			-- or over the deep dish where it lies (Layout.shallowsSpot). Yaw/Pitch/Roll in degrees off the basin front. R = scaled half
			-- footprint, kept clear of the causeways and the gate (test_vesperhold_loader). Tops stand 4+ studs over the water: lower ones
			-- vanished under the streamed water surface at the eye (mac-102 Play). Floating pieces (lotus, lily pads) give Float instead of
			-- Lift: the foot sits Float studs over the water surface, on the dish or the shelf alike (Layout.shallowsSpot).
			Shallows = {
				{ Model = "Outcrop_Mossy", Along = 470, Across = 10, Scale = 2.8, Lift = 0, Yaw = 25, R = 28 },
				{ Model = "Boulder_Granite_D", Along = 490, Across = -78, Scale = 2.4, Lift = 0, Yaw = 70, R = 14 },
				{ Model = "Boulder_Granite_C", Along = 420, Across = -105, Scale = 3.2, Lift = 3, Yaw = -20, R = 40 },
				{ Model = "Boat_Hull_B", Along = 440, Across = 45, Scale = 1.6, Lift = 5.5, Yaw = 35, Pitch = -6, Roll = 8, R = 17 },
				{ Model = "Fallen_Log_B", Along = 455, Across = -75, Scale = 1.4, Lift = 7, Yaw = 110, R = 13 },
				{ Model = "Reed_Clump_A", Along = 505, Across = -12, Scale = 1.8, Lift = -0.5, Yaw = 0, R = 6 },
				{ Model = "Reed_Clump_A", Along = 508, Across = -60, Scale = 1.5, Lift = -0.5, Yaw = 140, R = 5 },
				-- mac-103: the ruined colonnade (tools/blender/landmarks/bellwood_colonnade.py), midground left as in bellwood_3
				{ Model = "Bellwood_ColonnadeStanding", Along = 420, Across = 95, Scale = 2.5, Lift = 0, Yaw = 55, R = 52 },
				{ Model = "Bellwood_ColonnadeToppled", Along = 350, Across = -100, Scale = 2.5, Lift = 0, Yaw = -35, R = 52 },
				-- Lotus and lily pads (tools/blender/landmarks/bellwood_lotus.py) in the exit eye's lake foreground, as in bellwood_3: a drift right
				-- of the walk to the temple round the log and reeds, a few left of it by the outcrop, the walk itself left open.
				{ Model = "Bellwood_LotusBloom", Along = 484, Across = -58, Scale = 1, Float = 0.15, Yaw = 0, R = 3.6 },
				{ Model = "Bellwood_LilyPadsDrift", Along = 495, Across = -55, Scale = 1, Float = 0.15, Yaw = 20, R = 7.3 },
				{ Model = "Bellwood_LotusClusterB", Along = 462, Across = -55, Scale = 1, Float = 0.15, Yaw = 200, R = 7.7 },
				{ Model = "Bellwood_LilyPadsDrift", Along = 440, Across = -55, Scale = 1, Float = 0.15, Yaw = 95, R = 7.3 },
				{ Model = "Bellwood_LotusClusterA", Along = 514, Across = -20, Scale = 1, Float = 0.15, Yaw = 40, R = 6.4 },
				{ Model = "Bellwood_LotusClusterB", Along = 500, Across = -2, Scale = 1, Float = 0.15, Yaw = 130, R = 7.7 },
				{ Model = "Bellwood_LotusClusterA", Along = 488, Across = -16, Scale = 1, Float = 0.15, Yaw = 160, R = 6.4 },
				{ Model = "Bellwood_LotusBloom", Along = 438, Across = 22, Scale = 1, Float = 0.15, Yaw = 300, R = 3.6 },
				{ Model = "Bellwood_LilyPadsDrift", Along = 432, Across = 2, Scale = 1, Float = 0.15, Yaw = 250, R = 7.3 },
				-- Fallen red maple leaves (bellwood_maple.py) in the open water beside the pads, both sides of the tunnel-exit view and clear of the walk.
				{ Model = "Bellwood_MapleDrift", Along = 470, Across = -95, Scale = 1, Float = 0.15, Yaw = 30, R = 8.2 },
				{ Model = "Bellwood_MapleDrift", Along = 421, Across = -50, Scale = 1, Float = 0.15, Yaw = 140, R = 8.2 },
				{ Model = "Bellwood_MapleRaft", Along = 439, Across = -14, Scale = 1, Float = 0.15, Yaw = 70, R = 4.8 },
				{ Model = "Bellwood_MapleRaft", Along = 463, Across = 46, Scale = 1, Float = 0.15, Yaw = 200, R = 4.8 },
				-- Reed_Clump_B, re-baked with whole cattail heads (bellwood_veg.py). It stands on the dish, so Lift 1 keeps its top ~8 over the water.
				{ Model = "Reed_Clump_B", Along = 474, Across = -66, Scale = 1.8, Lift = 1, Yaw = 60, R = 7.5 },
			} },
		-- Grove (SliceDressing): forest scatter in R round the origin. Nothing tall within Clear (the face), and a lane LaneHalf wide from
		-- the mouth out LaneTo studs along the front (the road sightline) stays open. Ferns and grass hug the base from Clear - 12.
		Grove = { R = 150, Clear = 70, LaneHalf = 16, LaneTo = 170 },
		-- Foot = where each GLB's foot (bbox centre X/Z, bbox minimum Y: tools/assets/glb_split.py) sits relative to the shared
		-- kit origin, in Roblox model axes (Blender x, y, z -> -x, z, y), from assets/source/landmarks/bellwood_face/manifest.json.
		Pieces = {
			Face = { Model = "Bellwood_GiantFace", Foot = { X = -3.34, Y = -39.23, Z = -18.56 } },
			Crown = { Model = "Bellwood_GiantCrown", Foot = { X = -0.495, Y = -0.65, Z = -6.705 } },
		},
	},
	-- Amberfall: the Broken Ravine Bridge (tools/blender/landmarks/amberfall_broken_bridge.py, win-114; concept amberfall_2). A gothic
	-- viaduct across the chasm 550 studs south of the AmberfallCrossing, its front (kit +Y) looking up the chasm at the crossing. Origin =
	-- the chasm centre line at deck level (deck top = Origin.Y, the rims are 287-297 here); kit +X runs east. Span = the kit's plan
	-- numbers (|x| from the centre line): towers on the rims, piers on the lower ledges, the deck torn off at Broken (west, east).
	AmberfallBridge = {
		Region = "GoldenRavine",
		Origin = { X = -6050, Y = 292, Z = -2600 },
		TerrainBox = { X0 = -6384, Z0 = -2656, X1 = -5720, Z1 = -2544 }, -- see Bellwood
		Yaw = 180,
		FootprintRadius = 290,
		MinClearance = 250,
		Span = { Tower = 258, TowerWidth = 48, Pier = 150, PierWidth = 50, PierFoot = -300, Spring = -235, BaySpring = -118,
			Broken = { 46, 68 }, DeckWidth = 26 },
		Pieces = {
			Bridge = { Model = "Amberfall_BrokenBridge", Foot = { X = 0, Y = -300.0, Z = 0.695 } }, -- manifest bbox: pier feet at -300
		},
		-- Terrain seats (LandmarkWorld.seats, kit axes: { x, y, z } centre and size, Z up), written in order for each side s = -1, +1: clear
		-- the rim to the deck line round the tower and its approach, bed the tower and a walkable approach pad, then rock under the
		-- abutment on the upper ledge and under the pier on the lower ledge so neither shows a gap under its foundation.
		Seats = {
			{ Kit = { -275, 0, 22 }, Size = { 84, 84, 44 }, Material = "Air" },
			{ Kit = { -262, 0, -18 }, Size = { 60, 60, 34 }, Material = "Sandstone" },
			{ Kit = { -300, 0, -6.5 }, Size = { 40, 36, 12 }, Material = "Ground" },
			{ Kit = { -217, 0, -145 }, Size = { 48, 48, 32 }, Material = "Rock" },
			{ Kit = { -150, 0, -296 }, Size = { 92, 96, 30 }, Material = "Rock" },
			{ Kit = { 275, 0, 22 }, Size = { 84, 84, 44 }, Material = "Air" },
			{ Kit = { 262, 0, -18 }, Size = { 60, 60, 34 }, Material = "Sandstone" },
			{ Kit = { 300, 0, -6.5 }, Size = { 40, 36, 12 }, Material = "Ground" },
			{ Kit = { 217, 0, -145 }, Size = { 48, 48, 32 }, Material = "Rock" },
			{ Kit = { 150, 0, -296 }, Size = { 92, 96, 30 }, Material = "Rock" },
		},
		-- Gorge weather (LandmarkWorld.gorgeFx, kit axes as Seats; spec: "mist in the gorge below", "falling amber leaves"): slow mist
		-- banks on the chasm floor and between the piers, and amber leaves shed from a sheet over the deck and the gap.
		Gorge = {
			Mist = {
				{ Kit = { 0, 0, -420 }, Size = { 190, 380, 40 } },
				{ Kit = { 0, 0, -330 }, Size = { 200, 260, 50 } },
			},
			Leaves = { Kit = { 0, 0, 34 }, Size = { 460, 90, 12 } },
		},
	},
	-- Amberfall's Cliff Monastery (win-115, tools/blender/landmarks/amberfall_cliff_monastery.py; concept
	-- amberfall_1_cliff_monastery_kit.webp): pagoda halls bolted to the chasm's west wall 420 studs up the gorge from the
	-- AmberfallCrossing, which looks north along the wall at them. Kit axes: +Y out of the wall into the chasm, +X along the wall
	-- toward the crossing (south), Z up. Origin: the foot of the upper cliff on the upper ledge (heightAt 196), so the rim stands
	-- about 130 above it and the lower ledge about 156 below.
	AmberfallMonastery = {
		Region = "GoldenRavine",
		Origin = { X = -6160, Y = 196, Z = -3720 },
		TerrainBox = { X0 = -6200, Z0 = -3912, X1 = -5952, Z1 = -3488 }, -- see Bellwood
		Yaw = 104,
		FootprintRadius = 110,
		MinClearance = 250,
		Pieces = {
			Monastery = { Model = "Amberfall_CliffMonastery", Foot = { X = -15.6, Y = -304.23, Z = 63.55 } }, -- manifest bbox: the falls' foot
		},
		-- Terrain seats (kit axes as AmberfallBridge; Shape "Ball" takes Size { diameter, diameter, diameter }, "Cylinder" stands on Z
		-- with Size { diameter, diameter, height }): a level ground pad at the rim gate where the stair starts (117.7), then the
		-- sandstone hoodoo the rope bridge reaches, from the chasm floor to a flat top at 46 under the bell pavilion's plinth. First the
		-- cliff toe is cut out of the tower's floor (x -69..-35, y -7..23) and a ground apron levelled round its foot. A rotated
		-- FillBlock's surface lands about 2 studs over its top face (measured in Studio, win-115), so each level face is set 2 low:
		-- the apron at -2 shows at 0, the rim pad at 115.7 shows at the stair top (117.7). The stair's first treads swing in under
		-- the rim's edge, so two stepped cuts open a notch for them down to the open face at x 164.
		Seats = hoodoo({
			{ Kit = { -52, 9, 7 }, Size = { 40, 32, 18 }, Material = "Air" },
			{ Kit = { -52, 11, -5 }, Size = { 44, 40, 6 }, Material = "Sandstone" },
			{ Kit = { 188, -46, 123.7 }, Size = { 40, 36, 16 }, Material = "Air" },
			{ Kit = { 188, -46, 111.7 }, Size = { 40, 36, 8 }, Material = "Sand" },
			{ Kit = { 172, -32, 120.5 }, Size = { 8, 36, 21 }, Material = "Air" },
			{ Kit = { 166, -31, 118 }, Size = { 6, 34, 22 }, Material = "Air" },
			-- the Overworld's terrain is a shell over the hollow under the rim, and the cuts go through it: a rock floor under each
			{ Kit = { 172, -35, 103 }, Size = { 8, 30, 12 }, Material = "Sandstone" },
			{ Kit = { 166, -35, 100 }, Size = { 6, 30, 12 }, Material = "Sandstone" },
		}, -90, 160, -330, 46, 42, 18, 17),
		-- Gorge weather: spray where the falls land on the lower ledge and the chasm floor (Roar hangs the waterfall's sound on the
		-- first bank, heard to 300 studs), mist low in the chasm round the spire, and amber leaves over the hall and the tower.
		Gorge = {
			Mist = {
				{ Kit = { -140, 70, -150 }, Size = { 40, 40, 24 }, Roar = 300 },
				{ Kit = { -140, 150, -315 }, Size = { 60, 70, 24 } },
				{ Kit = { -40, 200, -300 }, Size = { 220, 160, 40 } },
			},
			Leaves = { Kit = { 0, 30, 90 }, Size = { 200, 60, 12 } },
		},
		Translucent = { Water = 0.3 },
		-- The kit's red paper lanterns (fit.json "lanterns", body centres): three under the hall's bell eave, the rim gate's arch, the
		-- rope bridge's two gates and four round the bell pavilion. The game hangs a light in each (LandmarkWorld.paperLight).
		LanternStyle = "Paper",
		Lanterns = {
			{ 9.5, 16.8, 73.15 }, { 33.0, 16.8, 73.15 }, { 56.5, 16.8, 73.15 },
			{ 178.0, -39.05, 128.91 },
			{ -63.89, 26.01, 65.17 }, { -87.55, 147.44, 61.17 },
			{ -90.0, 165.0, 59.86 }, { -95.0, 160.0, 59.86 }, { -90.0, 155.0, 59.86 }, { -85.0, 160.0, 59.86 },
		},
	},
	-- Saltreach's Buried Salt Palace (win-116, tools/blender/landmarks/saltreach_salt_palace.py; concept saltreach_1_region_sheet.webp
	-- bottom left, saltreach_2_kit_sheet.webp): a gilded dome, minarets and an arched gateway sunk in salt-crusted dunes on the
	-- rise north of the salt pan, facing down across the pan to the Gate Statue at the end of the pan road (700 studs). Kit axes:
	-- +Y toward the pan (the gate's front), +X east, Z up. Origin: the plateau at the palace's centre (heightAt 158).
	SaltPalace = {
		Region = "AridBasin",
		Origin = { X = -9560, Y = 158, Z = -2310 },
		TerrainBox = { X0 = -9808, Z0 = -2416, X1 = -9328, Z1 = -2128 }, -- see Bellwood
		Yaw = 175,
		FootprintRadius = 150,
		MinClearance = 250,
		Pieces = {
			Palace = { Model = "Saltreach_SaltPalace", Foot = { X = -0.13, Y = -26.0, Z = -23.725 } }, -- manifest bbox: the buried floor
		},
		-- Invisible boxes (LandmarkWorld.blockers, kit centre and size): the Stone mesh's precise decomposition leaves long wall
		-- runs open and every window gives onto a hollow block, so the massing (saltreach_salt_palace.py HALL, WINGS, PAV, MIN_XY,
		-- the pishtaq piers) collides as boxes. The gateway recess stays open up to its sand-choked door.
		Blockers = {
			{ Kit = { 0, -26, 16 }, Size = { 92, 80, 84 } }, -- the domed hall
			{ Kit = { -82, -15, 10 }, Size = { 72, 62, 72 } }, -- west wing
			{ Kit = { 82, -15, 10 }, Size = { 72, 62, 72 } }, -- east wing
			{ Kit = { -130, 6, 19 }, Size = { 26, 26, 90 } }, -- west pavilion
			{ Kit = { 130, 6, 19 }, Size = { 26, 26, 90 } }, -- east pavilion
			{ Kit = { -102, -62, 9 }, Size = { 15, 15, 70 } }, -- west minaret base
			{ Kit = { 102, -62, 9 }, Size = { 15, 15, 70 } }, -- east minaret base
			{ Kit = { -24.5, 25, 29 }, Size = { 13, 22, 110 } }, -- pishtaq west pier
			{ Kit = { 24.5, 25, 29 }, Size = { 13, 22, 110 } }, -- pishtaq east pier
		},
		-- The dunes that bury it (LandmarkWorld.seats, kit axes, Shape "Ball" Size { d, d, d }): salt drifts heaped against the wing
		-- fronts to the first storey's window heads and deeper round the corner pavilions and the back, and a sand ramp up into the
		-- gateway that chokes its doorway. Each ball's top shows 2 studs over its face (win-115), which the heights allow for.
		Seats = {
			{ Kit = { -112, 32, -31 }, Size = { 78, 78, 78 }, Material = "Salt", Shape = "Ball" },
			{ Kit = { -76, 30, -33 }, Size = { 72, 72, 72 }, Material = "Salt", Shape = "Ball" },
			{ Kit = { -50, 34, -36 }, Size = { 64, 64, 64 }, Material = "Salt", Shape = "Ball" },
			{ Kit = { 54, 33, -35 }, Size = { 66, 66, 66 }, Material = "Salt", Shape = "Ball" },
			{ Kit = { 84, 30, -32 }, Size = { 76, 76, 76 }, Material = "Salt", Shape = "Ball" },
			{ Kit = { 114, 34, -33 }, Size = { 72, 72, 72 }, Material = "Salt", Shape = "Ball" },
			{ Kit = { -146, 26, -38 }, Size = { 96, 96, 96 }, Material = "Salt", Shape = "Ball" },
			{ Kit = { 148, 22, -40 }, Size = { 100, 100, 100 }, Material = "Salt", Shape = "Ball" },
			{ Kit = { -170, -40, -42 }, Size = { 110, 110, 110 }, Material = "Sand", Shape = "Ball" },
			{ Kit = { 168, -46, -44 }, Size = { 110, 110, 110 }, Material = "Sand", Shape = "Ball" },
			{ Kit = { -70, -86, -40 }, Size = { 100, 100, 100 }, Material = "Salt", Shape = "Ball" },
			{ Kit = { 60, -92, -42 }, Size = { 104, 104, 104 }, Material = "Salt", Shape = "Ball" },
			{ Kit = { 0, -110, -50 }, Size = { 110, 110, 110 }, Material = "Sand", Shape = "Ball" },
			{ Kit = { 0, 12, -34 }, Size = { 80, 80, 80 }, Material = "Sand", Shape = "Ball" },
		},
		-- Weather (LandmarkWorld.gorgeFx; spec "bleached salt glare, heat shimmer"): a pale haze low over the dunes in front and behind,
		-- and salt streaks blown west across the gate's front by the prevailing east wind. No leaves here.
		Gorge = {
			Tint = { { 250, 247, 240 }, { 228, 218, 198 } },
			Mist = {
				{ Kit = { 0, 120, 6 }, Size = { 320, 120, 16 } },
				{ Kit = { 0, -130, 12 }, Size = { 300, 100, 20 } },
			},
			Spindrift = { Kit = { 60, 70, 7 }, Size = { 260, 150, 8 } },
		},
		-- Lit focal point: a lantern at each jamb of the gateway's arch and one hanging in its sand-choked doorway (LandmarkWorld.lantern).
		Lanterns = { { -21.5, 38.5, 12 }, { 21.5, 38.5, 12 }, { 0, 19, 15 } },
	},
}

-- World XZ unit vector the landmark faces (the tunnel mouth for Bellwood).
function Layout.front(lm: any): (number, number)
	local a = math.rad(lm.Yaw)
	return math.sin(a), math.cos(a)
end

-- Every colour, normal, roughness and metalness map of the Hollow's temple pack and gate towers, once each (registry =
-- LandmarkKitRegistry). Clients preload these on the approach; game scripts cannot read a SurfaceAppearance's maps.
function Layout.hollowMaps(registry: any): { string }
	local maps, seen = {}, {}
	for piece, subs in registry do
		if string.sub(piece, 1, 17) ~= "Bellwood_Colossal" and piece ~= "Bellwood_GateTowers" then continue end
		for _, e in subs do
			for _, key in { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" } do
				local id = e[key]
				if type(id) == "string" and id ~= "" and not seen[id] then seen[id] = true; table.insert(maps, id) end
			end
		end
	end
	return maps
end

function Layout.basinCentre(lm: any): Vec
	local fx, fz = Layout.front(lm)
	local o = lm.Origin
	return { X = o.X - fx * lm.Basin.Back, Y = o.Y, Z = o.Z - fz * lm.Basin.Back }
end

function Layout.basinCorners(lm: any): { Vec }
	local fx, fz = Layout.front(lm)
	local rx, rz = -fz, fx
	local c = Layout.basinCentre(lm)
	local w, d = lm.Basin.Width / 2, lm.Basin.Depth / 2
	local out = {}
	for _, s in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		table.insert(out, { X = c.X + rx * w * s[1] + fx * d * s[2], Y = c.Y, Z = c.Z + rz * w * s[1] + fz * d * s[2] })
	end
	return out
end

-- Basin frame: centre XZ, the front axis (along) and the side axis (across).
local function basinAxes(lm: any): (Vec, number, number, number, number)
	local fx, fz = Layout.front(lm)
	return Layout.basinCentre(lm), fx, fz, -fz, fx
end

-- Ellipse value of a world XZ point: < 1 inside the basin (pad studs grows both semi-axes).
function Layout.basinEllipse(lm: any, x: number, z: number, pad: number?): number
	local c, fx, fz, rx, rz = basinAxes(lm)
	local dx, dz = x - c.X, z - c.Z
	local across, along = dx * rx + dz * rz, dx * fx + dz * fz
	local a, b = lm.Basin.Width / 2 + (pad or 0), lm.Basin.Depth / 2 + (pad or 0)
	return (across / a) ^ 2 + (along / b) ^ 2
end

-- Basin grade weight at a world XZ (0..1, max over every landmark with a basin): 1 inside the shore, easing to 0 a little past it
-- (30 studs wide on the short semi-axis, 18 of them outside), so the grade is gone before the forest beyond the rim.
function Layout.basinWeight(x: number, z: number): number
	local w = 0
	for _, lm in Layout.Landmarks do
		if not lm.Basin then continue end
		-- the blend is a fixed 30 studs wide whatever the basin's size: 1 from 12 studs inside the shore (on the short axis) to 0 at 18 past it
		local short = math.min(lm.Basin.Width, lm.Basin.Depth) / 2
		local t = math.clamp((1 + 18 / short - math.sqrt(Layout.basinEllipse(lm, x, z))) / (30 / short), 0, 1)
		w = math.max(w, t * t * (3 - 2 * t))
	end
	return w
end

-- World XZ of the ellipse at angle theta, pushed out studs past the shore (along the semi-axes).
function Layout.basinRing(lm: any, theta: number, out: number): (number, number)
	local c, fx, fz, rx, rz = basinAxes(lm)
	local across, along = math.cos(theta) * (lm.Basin.Width / 2 + out), math.sin(theta) * (lm.Basin.Depth / 2 + out)
	return c.X + rx * across + fx * along, c.Z + rz * across + fz * along
end

-- Rim cliff top at angle theta: RimRise over the surface at the rim's middle, with a deterministic wobble (+-7).
function Layout.rimTop(lm: any, theta: number, heightAt: (number, number) -> number): number
	local x, z = Layout.basinRing(lm, theta, lm.Basin.Thick / 2)
	return heightAt(x, z) + lm.Basin.RimRise + 4 * math.sin(3 * theta) + 3 * math.sin(7 * theta + 1)
end

-- The final ground height at x, z once a sunken basin is carved (lake bed in the bowl, cap top on the rim, the outer grass slope past
-- it), or nil away from every basin. Dressing placed before the carve lands on this, not on the pre-carve ground (it floated).
-- The slope mirrors LandmarkWorld.basin: top at the rim's outer edge, run 1.8 x drop, never under the forest floor + 2.
function Layout.carvedSurface(x: number, z: number, heightAt: (number, number) -> number): number?
	for _, lm in Layout.Landmarks do
		if not lm.Basin then continue end
		if Layout.basinEllipse(lm, x, z) < 1 then return (Layout.basinLevels(lm)) end
		if Layout.basinEllipse(lm, x, z, lm.Basin.Thick + 300) >= 1 then continue end -- past the slope's longest run
		local c, fx, fz, rx, rz = basinAxes(lm)
		local dx, dz = x - c.X, z - c.Z
		local across, along = dx * rx + dz * rz, dx * fx + dz * fz
		local a, b = lm.Basin.Width / 2, lm.Basin.Depth / 2
		-- The ring angle of this point: the ellipse grown by `out` that passes through it (Layout.basinRing pushes along the semi-axes, so the
		-- angle atan2 gives on the bare ellipse drifts by whole chords out on the slope).
		local lo, hi = 0, lm.Basin.Thick + 300
		for _ = 1, 16 do
			local mid = (lo + hi) / 2
			if (across / (a + mid)) ^ 2 + (along / (b + mid)) ^ 2 < 1 then hi = mid else lo = mid end
		end
		local theta = math.atan2(along / (b + hi), across / (a + hi))
		-- World.basin builds each rim chord with its start-angle rim top and its mid-angle slope, so quantise to the chord (a 320-chord ring
		-- changes ground by several studs across one chord)
		local n = lm.Basin.Segments
		local seg = math.floor((theta % (2 * math.pi)) / (2 * math.pi) * n)
		local top = Layout.rimTop(lm, seg / n * 2 * math.pi, heightAt)
		theta = (seg + 0.5) / n * 2 * math.pi
		if Layout.basinEllipse(lm, x, z, lm.Basin.Thick) < 1 then return top end
		local ex, ez = Layout.basinRing(lm, theta, lm.Basin.Thick)
		local drop = math.max(4, top - heightAt(ex, ez))
		local run = math.max(8, drop * 1.8)
		local fx2, fz2 = Layout.basinRing(lm, theta, lm.Basin.Thick + run)
		local slopeX, slopeZ = fx2 - ex, fz2 - ez
		local s = math.max(0, ((x - ex) * slopeX + (z - ez) * slopeZ) / math.sqrt(slopeX ^ 2 + slopeZ ^ 2))
		if s > run + 0.5 then continue end
		local base = math.min(heightAt(ex, ez), heightAt(fx2, fz2)) - 6
		return math.max(heightAt(x, z) + 2, top - (top - base) * s / (run + 1))
	end
	return nil
end

-- The walkable route gate landing -> rim -> forest (Basin.Route, BELLWOOD_EXPANSION_PLAN section 3). Pure numbers:
--   Frame = the shore frame at the middle of rim segment Route.Theta falls in: P (shore point), T (chord direction), N (outward), all XZ;
--           local (t, n) = P + T t - N n, n = studs in from the shore.
--   Causeway = { A, B } deck centre line from the gate landing to the first leg (constant Y = gate landing top).
--   Legs = { Lane (n of the centre), T0, T1 (start, end along T), Z0, Z1 (surface Y at each end) }; Landings = { T0, T1, N0, N1, Z } (one per
--   leg: after the last, the top landing, Rim = true, reaches back into the cap).
--   Points = the whole centre line every Step studs { X, Y, Z, Kind }: causeway, leg, landing, crest (flat across the rim cap), slope (the outer
--   grass slope, as World.basin writes it) and forest (natural ground, Route.Forest studs past the slope's foot). Crest = the segment's cap top.
function Layout.route(lm: any, heightAt: (number, number) -> number): any
	local B = lm.Basin
	local R = B.Route
	local th, n, W = B.Thick, B.Segments, R.Width
	local function unit(x: number, z: number): (number, number)
		local l = math.sqrt(x * x + z * z)
		return x / l, z / l
	end
	local k = math.floor(math.rad(R.Theta) / (2 * math.pi) * n) % n
	local t0, t1, tm = k / n * 2 * math.pi, (k + 1) / n * 2 * math.pi, (k + 0.5) / n * 2 * math.pi
	local x0, z0 = Layout.basinRing(lm, t0, th / 2)
	local x1, z1 = Layout.basinRing(lm, t1, th / 2)
	local cx, cz = Layout.basinRing(lm, tm, th / 2)
	local ox, oz = Layout.basinRing(lm, tm, th / 2 + 1)
	local Tx, Tz = unit(x1 - x0, z1 - z0)
	local Nx, Nz = Tz, -Tx
	if Nx * (ox - cx) + Nz * (oz - cz) < 0 then Nx, Nz = -Nx, -Nz end
	local Px, Pz = cx - Nx * th / 2, cz - Nz * th / 2
	local function at(t: number, nn: number): (number, number)
		return Px + Tx * t - Nx * nn, Pz + Tz * t - Nz * nn
	end
	local crest = Layout.rimTop(lm, t0, heightAt) -- World.basin: tops[k] = rimTop at the segment's start angle
	local gate = Layout.gateSpot(lm)
	local deck = gate.Y + B.Gate.Landing
	local L = math.max(1, math.ceil((crest - deck) / R.Rise))
	local per = (crest - deck) / L
	local run = per / R.Slope
	local legs, landings = {}, {}
	local points: { any } = {}
	local function push(x: number, y: number, z: number, kind: string)
		table.insert(points, { X = x, Y = y, Z = z, Kind = kind })
	end
	-- straight stretch from the last point to (x, y, z), a point every Step studs
	local function to(x: number, y: number, z: number, kind: string)
		local a = points[#points]
		local len = math.sqrt((x - a.X) ^ 2 + (z - a.Z) ^ 2)
		local m = math.max(1, math.ceil(len / R.Step))
		for i = 1, m do push(a.X + (x - a.X) * i / m, a.Y + (y - a.Y) * i / m, a.Z + (z - a.Z) * i / m, kind) end
	end
	-- causeway start: the gate stair's landing, 12 studs into its ledge (gate frame: front = toward the basin centre)
	local c = Layout.basinCentre(lm)
	local ux, uz = unit(c.X - gate.X, c.Z - gate.Z)
	local ax, az = gate.X + ux * (B.Gate.Back - 12), gate.Z + uz * (B.Gate.Back - 12)
	local lane = function(i: number): number return R.Margin + W / 2 + (L - i) * W end
	local dir = function(i: number): number return if (L - i) % 2 == 0 then 1 else -1 end
	-- every leg spans [lo, hi] along T; the top leg ends Pad / 2 short of the segment's middle so its landing is centred on it (the
	-- crossing then runs through the middle of the rim segment, whose cap is the crest)
	local tEnd = -dir(L) * R.Pad / 2
	local lo = if dir(L) == 1 then tEnd - run else tEnd
	local hi = lo + run
	local startT = if dir(1) == 1 then lo else hi
	local sx, sz = at(startT, lane(1))
	push(ax, deck, az, "causeway")
	to(sx, deck, sz, "causeway")
	local causeway = { A = { X = ax, Z = az }, B = { X = sx, Z = sz }, Y = deck }
	for i = 1, L do
		local d = dir(i)
		local tA, tB = if d == 1 then lo else hi, if d == 1 then hi else lo
		local zA, zB = deck + (i - 1) * per, deck + i * per
		table.insert(legs, { Lane = lane(i), T0 = tA, T1 = tB, Z0 = zA, Z1 = zB })
		local ex, ez = at(tB, lane(i))
		to(ex, zB, ez, "leg")
		local mid = tB + d * R.Pad / 2
		local landing = { T0 = math.min(tB, tB + d * R.Pad), T1 = math.max(tB, tB + d * R.Pad),
			N0 = lane(i + 1) - W / 2, N1 = lane(i) + W / 2, Z = zB, Rim = false }
		if i == L then
			landing.N0, landing.Rim = -2, true -- the top landing reaches back into the rim cap
			landing.N1 = lane(i) + W / 2
		end
		table.insert(landings, landing)
		local px1, pz1 = at(mid, lane(i))
		to(px1, zB, pz1, "landing")
		if i < L then
			local px2, pz2 = at(mid, lane(i + 1))
			to(px2, zB, pz2, "landing")
			local sx2, sz2 = at(tB, lane(i + 1))
			to(sx2, zB, sz2, "landing")
		end
	end
	-- across the rim cap (flat at the crest), then the outer slope exactly as World.basin builds it
	local gx, gz = at(0, -th)
	to(gx, crest, gz, "crest")
	local rx, rz = Layout.basinRing(lm, tm, th)
	local drop = math.max(4, crest - heightAt(rx, rz))
	local slopeRun = math.max(8, drop * 1.8)
	local fx2, fz2 = Layout.basinRing(lm, tm, th + slopeRun)
	local base = math.min(heightAt(rx, rz), heightAt(fx2, fz2)) - 6
	local vx, vz = unit(ox - cx, oz - cz)
	local reach = slopeRun + R.Forest
	local steps = math.ceil(reach / R.Step)
	for i = 1, steps do
		local s = i * reach / steps
		local x, z = gx + Nx * s, gz + Nz * s
		local sd = math.max(0, (x - rx) * vx + (z - rz) * vz)
		local y = math.max(heightAt(x, z), crest - (crest - base) * math.min(sd, slopeRun + 1) / (slopeRun + 1))
		push(x, y, z, if s <= slopeRun then "slope" else "forest")
	end
	return { Frame = { X = Px, Z = Pz, Tx = Tx, Tz = Tz, Nx = Nx, Nz = Nz }, Crest = crest, Deck = deck, Rise = per, Run = run, Segment = k,
		Causeway = causeway, Legs = legs, Landings = landings, Points = points, SlopeRun = slopeRun }
end

-- World XZ of a route frame point: P + T t - N n.
function Layout.routeAt(route: any, t: number, nn: number): (number, number)
	local f = route.Frame
	return f.X + f.Tx * t - f.Nx * nn, f.Z + f.Tz * t - f.Nz * nn
end

-- The outer slope and forest stretch as one lane segment { X0, Z0, X1, Z1 }.
function Layout.routeLane(route: any): { number }
	local pts = route.Points
	local first = pts[#pts]
	for _, p in pts do if p.Kind == "slope" then first = p break end end
	return { first.X, first.Z, pts[#pts].X, pts[#pts].Z }
end

-- World position of a basin piece's origin (Across / Along off the basin centre, Lift over the lake bed).
local function basinSpot(lm: any, P: any): Vec
	local c, fx, fz, rx, rz = basinAxes(lm)
	return { X = c.X + rx * P.Across + fx * P.Along, Y = lm.Origin.Y + lm.Basin.Bed + P.Lift, Z = c.Z + rz * P.Across + fz * P.Along }
end

-- World position of the temple hall's origin (platform centre, on its foot).
function Layout.templeSpot(lm: any, temple: any?): Vec
	return basinSpot(lm, temple or lm.Basin.Temple)
end

-- The crest sits behind the giant face and beyond the lake exit. The bore cuts through it after the fill.
function Layout.colossalRidgeHeight(lm: any, x: number, z: number): number?
	local centre, fx, fz, ax, az = basinAxes(lm)
	local dx, dz = x - centre.X, z - centre.Z
	local across, along = dx * ax + dz * az, dx * fx + dz * fz
	local edge = math.abs((across + 100) / 530)
	local depth = math.abs((along - (651 + 25 * math.sin(across / 111))) / 63)
	if edge >= 1 or depth >= 1 then return nil end
	local floor = Layout.basinLevels(lm)
	return floor + (420 - floor) * (1 - edge ^ 3) * (1 - depth ^ .86)
end

-- World position of a lake scatter piece's foot: Lift over the lake bed, or over the deep dish Shelf studs in from the shore. A
-- floating piece (Float set) sits Float studs over the water surface wherever it lies.
function Layout.shallowsSpot(lm: any, s: any): Vec
	if s.Float ~= nil then
		local at = basinSpot(lm, { Across = s.Across, Along = s.Along, Lift = 0 })
		local _, water = Layout.basinLevels(lm)
		at.Y = water + s.Float
		return at
	end
	local at = basinSpot(lm, s)
	if Layout.basinEllipse(lm, at.X, at.Z, -lm.Basin.Shelf) < 1 then at.Y -= lm.Basin.Deep end
	return at
end

-- World position of the gate towers' origin (tower-line centre, on the lake bed).
function Layout.gateSpot(lm: any): Vec
	return basinSpot(lm, lm.Basin.Gate)
end

-- World Y of the lake bed and the water surface.
function Layout.basinLevels(lm: any): (number, number)
	local f = lm.Origin.Y + lm.Basin.Bed
	return f, f + lm.Basin.Water
end

-- Kit point (Blender: Z up, +Y = tunnel mouth) -> world, in plain numbers: the twin of LandmarkWorld.kitToWorld.
function Layout.kitToWorld(lm: any, p: { number }): Vec
	local a = math.rad(lm.Yaw)
	local c, s = math.cos(a), math.sin(a)
	local x, y, z = -p[1], p[3], p[2]
	return { X = lm.Origin.X + x * c + z * s, Y = lm.Origin.Y + y, Z = lm.Origin.Z - x * s + z * c }
end

-- Shen's lake trial in world numbers (Basin.ShenLake). Arena is world-axis aligned (the basin front is 4 degrees off +X), so its X
-- side is Depth and its Z side Width. Toward = the colossal temple's front (to the passage exit), as LandmarkWorld.templeFrame.
-- `old` = the ring as it was, also with AsuraWideLake (the ground of the approach is shaped by it).
function Layout.shenLake(lm: any, old: boolean?): any
	local S = lm.Basin.ShenLake
	local W = if Layout.WideLake and not old then S.Wide else nil
	local _, water = Layout.basinLevels(lm)
	local c = basinSpot(lm, { Across = (W or S).Across, Along = (W or S).Along, Lift = 0 })
	local temple = Layout.templeSpot(lm, lm.Basin.ColossalTemple)
	local exit = Layout.kitToWorld(lm, lm.Tunnel.Passage[#lm.Tunnel.Passage])
	local tx, tz = exit.X - temple.X, exit.Z - temple.Z
	local n = math.sqrt(tx * tx + tz * tz)
	tx, tz = tx / n, tz / n
	local yaw = math.deg(math.atan2(-tx, -tz)) -- facing out along the causeway, into the arena
	local function onCauseway(run: number, lift: number): any
		return { X = temple.X + tx * run, Y = water + lift, Z = temple.Z + tz * run, Yaw = yaw }
	end
	local still = water + S.Still
	return {
		Arena = { Center = { X = c.X, Y = water - S.Sink + S.Height / 2, Z = c.Z }, Size = { X = if W then W.Radius * 2 else S.Depth, Y = S.Height, Z = if W then W.Radius * 2 else S.Width },
			Radius = if W then W.Radius else nil },
		StillTop = still,
		Deep = if W then W.Deep else nil,
		Meet = if W then W.Meet else nil,
		Vortex = { X = c.X, Y = water, Z = c.Z },
		-- Facing the stair toe: look = (-sin Yaw, -cos Yaw).
		BossSpawn = { X = c.X, Y = still + 3, Z = c.Z,
			Yaw = math.deg(math.atan2(-(temple.X + tx * S.Toe - c.X), -(temple.Z + tz * S.Toe - c.Z))) },
		StairToe = onCauseway(S.Toe, 1),
		Outside = onCauseway(S.Toe + S.Out, 4),
		Inside = onCauseway(S.Toe + (W or S).In, 4),
		Relic = { X = temple.X + tx * S.Relic.Run, Y = temple.Y + S.Relic.Rise, Z = temple.Z + tz * S.Relic.Run },
		Toward = { X = tx, Z = tz },
	}
end

return Layout

--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/SliceDressing
-- Representative slice (open-world issue 12): Gateway Glade -> Bell Terrace in the Bellwood. Engine-free DATA plus the
-- deterministic builder that turns it into placements; SliceDressingService raises them under Map_Overworld/SliceDressing.
--   Hero      hand-placed kit pieces (terrace stair and walls, pavilion, broken tower, gates, lantern posts).
--   Scatter   seeded jittered-grid rules for trees, shrubs, ferns, grass and rocks inside the slice corridor.
--   Keep      every exclusion (road, altars, arrival points, rings, encounter homes + leash, shelters, bridge ends, the
--             route's line of sight to the pavilion, the hero footprints) as radii per plant class.
-- A placement's Y is Overworld.heightAt at its foot (GX, GZ): the surface definition. The written voxel surface sits about
-- 2 studs higher (Overworld.luau Rings note), so the service raycasts and only falls back to heightAt + 2.
-- Piece sizes come from assets/source/overworld/slice/manifest.json (size_studs_xyz is Blender XYZ, Z up; stored here as
-- { X, Y up, Z } = { bx, bz, by }). Pivot = foot centre. Nothing here is an asset id.
local hasScript = pcall(function() return script.Parent end)
local Overworld: any = if hasScript then require(script.Parent.Overworld) else require("./Overworld")
local Landmarks: any = if hasScript then require(script.Parent.LandmarkLayout) else require("./LandmarkLayout")

local SliceDressing = {}

SliceDressing.Seed = 20261115
SliceDressing.StartRadius = 700
SliceDressing.Cell = 128 -- studs: the terrain tile size, so a cell key "i,j" is the OverworldTerrain tile key

-- Budget the builder must stay inside (test_slice_dressing asserts it). MeshParts = final kit sub-meshes (one MeshPart each);
-- PlaceholderParts = what the placeholder builder makes (stairs are step blocks); Tris = authored triangles if all were loaded
-- (TrisLod = the same with every Lod sub-mesh dropped, i.e. Leaves_Detail beyond ~150 studs, manifest "lod"). Raise a number only with a Studio profile behind it.
-- Tris / TrisLod raised 2026-11-21 when the far belt switched to near meshes (7.42M / 3.82M); the Studio A/B cost was ~2% frame time.
-- Raised again 2026-11-21 (win-73) for the denser shrub layer (7.89M / 4.30M): Studio toggle of all 143 shrubs cost 0.4 ms (43.8 vs 43.4).
-- Raised 2026-11-22 (mac-87) for the Bellwood face grove (LandmarkLayout Grove, +~1.3M tris, +~210 MeshParts); measured in Studio Play, see PROJECT_STATE mac-87.
-- Raised 2026-11-22 (+0.2M / +0.1M) for the basin exclusion becoming a true ellipse (forest returns in the corners the old circle cleared; 9.49M / 5.13M).
-- NOT Studio-profiled: +1% tris; re-profile with the enlarged 1400 x 1120 basin.
-- TrisLod +0.1M 2026-12-15 (forest-look stage 2b): the sunken lane's woodland (77 trees in its band, was 11; 5.20M+). Profiled in the
-- stage-2b take: render CPU / GPU at the two lane eyes, uncapped, before and after (PROJECT_STATE 15 Dec).
SliceDressing.Budget = { MeshParts = 3200, PlaceholderParts = 3900, Tris = 9600000, TrisLod = 5300000, Placements = 1900 }

-------------------------------------------------------------------------------------------------
-- Pieces. Sub = one kit sub-mesh (Piece__Name). B = placeholder boxes { cx, cz, y0, y1, w, d } as fractions of the piece
-- footprint (cx, cz, w, d) and height (y0, y1). Steps = n step blocks climbing local -Z (rise per step, tread per step).
-- Collide: the placeholder collides only where the real mesh will (structures); plants never collide.
-------------------------------------------------------------------------------------------------

local function sub(name: string, material: string, color: { number }, tris: number, boxes: { { number } }, collide: boolean?, lod: boolean?, shape: string?): any
	return { Name = name, Material = material, Color = color, Tris = tris, B = boxes, Collide = collide == true, Lod = lod == true, Shape = shape or "Block" }
end

local STONE, TIMBER, BRONZE, GLOW = { 112, 108, 100 }, { 150, 62, 42 }, { 150, 112, 58 }, { 255, 190, 110 }
local ROOFC, BARK, LEAF, LEAF2, FERN, GRASS, ROCKC = { 70, 78, 76 }, { 84, 62, 46 }, { 58, 96, 52 }, { 74, 112, 58 }, { 70, 120, 62 }, { 110, 140, 70 }, { 104, 100, 94 }

SliceDressing.Pieces = {
	Bell_Terrace_Pavilion = { Size = { 66.7, 89.2, 67.3 }, Structure = true, Sink = 1.5, Subs = {
		sub("Stone", "Slate", STONE, 1364, { { 0, 0, 0, 0.07, 1, 1 } }, true),
		sub("Timber", "Wood", TIMBER, 3504, { { -0.3, -0.3, 0.07, 0.42, 0.09, 0.09 }, { 0.3, -0.3, 0.07, 0.42, 0.09, 0.09 },
			{ -0.3, 0.3, 0.07, 0.42, 0.09, 0.09 }, { 0.3, 0.3, 0.07, 0.42, 0.09, 0.09 }, { 0, 0, 0.42, 0.6, 0.45, 0.45 } }, true),
		sub("Roof", "Slate", ROOFC, 4096, { { 0, 0, 0.42, 0.5, 0.96, 0.96 }, { 0, 0, 0.6, 0.68, 0.6, 0.6 } }),
		sub("Bronze", "Metal", BRONZE, 2700, { { 0, 0, 0.2, 0.38, 0.12, 0.12 }, { 0, 0, 0.68, 1, 0.03, 0.03 } }),
	} },
	Bell_Tower_Broken = { Size = { 29, 29.6, 29 }, Structure = true, Sink = 3, Subs = {
		sub("Stone", "Slate", STONE, 1584, { { 0, 0, 0, 0.5, 1, 1 }, { 0, 0, 0.5, 0.78, 0.62, 0.62 }, { -0.12, 0, 0.78, 1, 0.3, 0.5 } }, true),
		sub("Timber", "Wood", TIMBER, 176, { { 0, 0, 0.56, 0.62, 0.95, 0.12 } }),
		sub("Bronze", "Metal", BRONZE, 604, { { 0, 0, 0.28, 0.54, 0.3, 0.3 } }),
	} },
	Bell_Timber_Gate = { Size = { 19, 17.6, 3.2 }, Structure = true, Sink = 0.5, Subs = {
		sub("Timber", "Wood", TIMBER, 392, { { -0.4, 0, 0, 0.82, 0.13, 0.9 }, { 0.4, 0, 0, 0.82, 0.13, 0.9 }, { 0, 0, 0.82, 1, 1, 0.9 } }, true),
		sub("Stone", "Slate", STONE, 88, { { -0.4, 0, 0, 0.05, 0.22, 1 }, { 0.4, 0, 0, 0.05, 0.22, 1 } }),
		sub("Bronze", "Metal", BRONZE, 144, { { -0.4, 0, 0.82, 0.88, 0.2, 1 }, { 0.4, 0, 0.82, 0.88, 0.2, 1 } }),
	} },
	Bell_Lantern_Post = { Size = { 4.1, 10.6, 4.1 }, Structure = true, Sink = 0.5, Subs = {
		sub("Stone", "Slate", STONE, 232, { { 0, 0, 0, 0.5, 1, 1 } }, true),
		sub("Bronze", "Metal", BRONZE, 248, { { 0, 0, 0.5, 0.72, 0.4, 0.4 } }),
		sub("Glow", "Neon", GLOW, 44, { { 0, 0, 0.72, 1, 0.3, 0.3 } }),
	} },
	Bell_Stair_Segment = { Size = { 12.4, 11, 20.2 }, Structure = true, Sink = 1.0, Subs = {
		{ Name = "Stone", Material = "Slate", Color = STONE, Tris = 2200, B = {}, Collide = true, Lod = false, Shape = "Steps", Steps = 10, Rise = 1.05, Tread = 2, Width = 12 },
	} },
	Bell_Terrace_Wall = { Size = { 16, 9, 3.6 }, Structure = true, Sink = 0.5, Subs = {
		sub("Stone", "Slate", STONE, 1540, { { 0, 0, 0, 1, 1, 1 } }, true),
	} },
	Canopy_Tree_A = { Size = { 39.7, 44.2, 41.1 }, Trunk = 2.6, Sink = 0.8, Subs = {
		sub("Bark", "Wood", BARK, 1646, { { 0, 0, 0, 0.62, 0.1, 0.1 } }, false, false, "Cylinder"),
		sub("Leaves_Mass", "Grass", LEAF, 3456, { { 0, 0, 0.4, 0.82, 0.8, 0.8 }, { 0, 0, 0.82, 1, 0.5, 0.5 } }),
		sub("Leaves_Detail", "Grass", LEAF2, 9640, { { 0, 0, 0.6, 0.82, 1, 1 } }, false, true),
	} },
	Canopy_Tree_B = { Size = { 31.8, 58.6, 30.8 }, Trunk = 2.2, Sink = 0.8, Subs = {
		sub("Bark", "Wood", BARK, 1868, { { 0, 0, 0, 0.7, 0.08, 0.08 } }, false, false, "Cylinder"),
		sub("Leaves_Mass", "Grass", LEAF, 4896, { { 0, 0, 0.3, 0.88, 0.8, 0.8 }, { 0, 0, 0.88, 1, 0.5, 0.5 } }),
		sub("Leaves_Detail", "Grass", LEAF2, 12896, { { 0, 0, 0.5, 0.88, 1, 1 } }, false, true),
	} },
	-- Round 3 shrubs have no Leaves_Mass sub-mesh (manifest lod: cull the whole piece beyond ~120 studs).
	Understory_Shrub = { Size = { 9.3, 7.4, 7.7 }, Sink = 0.3, Subs = {
		sub("Stems", "Wood", BARK, 2304, { { 0, 0, 0, 0.35, 0.3, 0.3 } }),
		sub("Leaves", "Grass", LEAF, 3456, { { 0, 0, 0.2, 1, 1, 1 } }),
	} },
	Understory_Shrub_Small = { Size = { 4.1, 3.5, 4.6 }, Sink = 0.2, Subs = {
		sub("Stems", "Wood", BARK, 1332, { { 0, 0, 0, 0.35, 0.3, 0.3 } }),
		sub("Leaves", "Grass", LEAF2, 1904, { { 0, 0, 0.2, 1, 1, 1 } }),
	} },
	Fern_Clump = { Size = { 8.5, 3.2, 8.2 }, Sink = 0.2, Subs = { sub("Fronds", "Grass", FERN, 2016, { { 0, 0, 0, 1, 1, 1 } }) } },
	Grass_Clump = { Size = { 4.1, 3.4, 3.5 }, Sink = 0.1, DoubleSided = true, Subs = { sub("Blades", "Grass", GRASS, 220, { { 0, 0, 0, 1, 1, 1 } }) } },
	-- Rocks and the path stones (round 3). Boulder bases are flat and buried (z >= -1); C has a walkable top.
	Boulder_Granite_A = { Size = { 17.2, 7.8, 10.5 }, Sink = 1.0, Subs = { sub("Stone", "Rock", ROCKC, 8000, { { 0, 0, 0, 1, 1, 1 } }, false) } },
	Boulder_Granite_B = { Size = { 12.3, 10.6, 7.6 }, Sink = 1.0, Subs = { sub("Stone", "Rock", ROCKC, 7680, { { 0, 0, 0, 1, 1, 1 } }, false) } },
	Boulder_Granite_C = { Size = { 24.4, 4.1, 11.1 }, Sink = 0.6, Subs = { sub("Stone", "Rock", ROCKC, 6720, { { 0, 0, 0, 1, 1, 1 } }, false) } },
	Stepping_Stones = { Size = { 15.8, 2.2, 21.9 }, Structure = true, Sink = 0.2, Subs = { sub("Stone", "Slate", STONE, 6720, { { 0, 0, 0, 0.3, 1, 1 }, { -0.25, 0.25, 0, 1, 0.3, 0.3 }, { 0.25, -0.25, 0, 0.8, 0.25, 0.25 } }, true) } },
}

-------------------------------------------------------------------------------------------------
-- Placeholder specs for every other piece of the five upload manifests (slice, hero, bellwood_veg, bellwood_built_a, bellwood_built_b).
-- Data only: KIT rows are { piece, silhouette, X, Y up, Z, "Sub:tris ..." } copied from assets/source/overworld/upload/*/upload_manifest.json
-- (size_studs_xyz_roblox, sub_meshes), so the sub names match the registry keys (<Piece>__<Sub>) and a real-mesh swap stays a data change
-- (Assets / Registry resolution is untouched). RECIPES give each silhouette's boxes per sub name as fractions of the footprint and height
-- { cx, cz, y0, y1, w, d }; the union of a piece's boxes spans its manifest bounding box (test_slice_dressing checks +-5%).
-------------------------------------------------------------------------------------------------

local KIT: { any } = {
	{ "Ravine_Aqueduct_Arch", "aqueduct", 125, 82, 24, "Arches:348 Deck:180 Piers:216" },
	{ "Snow_Watch_Beacon", "beacon", 19.6, 101, 19.6, "Fire:38 Ice:328 Stone:104 Timber:128" },
	{ "Basin_Gate_Statue", "statue", 70, 139.0, 44, "Base:96 Body:124 Head:52" },
	{ "Summit_Temple_Pagoda", "hall", 61.8, 160.9, 65.6, "Bronze:624 Roof:160 Stone:132 Timber:300" },
	{ "Summit_Temple_Wing", "hall", 40, 60.2, 54.8, "Bronze:224 Roof:64 Stone:96 Timber:120" },
	{ "Canopy_Tree_C", "tree", 38.6, 49.6, 42.3, "Bark:1982 Leaves_Detail:12064 Leaves_Mass:4320" },
	{ "Canopy_Tree_D", "tree", 45.2, 37.3, 45.5, "Bark:1984 Leaves_Detail:12064 Leaves_Mass:4320" },
	{ "Conifer_Tall", "conifer", 26.9, 68.5, 29.5, "Bark:3828 Needles_Detail:7120 Needles_Mass:14112" },
	{ "Old_Gnarled_Tree", "gnarled", 35.1, 31.2, 28.7, "Bark:1482 Leaves_Detail:5136 Leaves_Mass:3456" },
	{ "Sapling_Tree", "sapling", 20.9, 16.9, 22.8, "Bark:724 Leaves_Detail:5064 Leaves_Mass:2016" },
	{ "Fallen_Log_A", "log", 30.3, 10.3, 16.3, "Bark:1220 Ends:14 Moss:640" },
	{ "Fallen_Log_B", "log", 17.9, 6.8, 6.2, "Bark:520 Ends:28 Moss:400" },
	{ "Tree_Stump_A", "stump", 18.2, 7.0, 17.9, "Bark:756 Ends:18 Moss:400" },
	{ "Tree_Stump_B", "stump", 14.8, 9.2, 13.8, "Bark:676 Ends:18 Moss:480" },
	{ "Dead_Standing_Trunk", "snag", 15.3, 39.5, 13.3, "Bark:794 Ends:14" },
	{ "Exposed_Roots_A", "roots", 21.4, 5.9, 21.2, "Bark:676 Moss:480" },
	{ "Exposed_Roots_B", "roots", 18.7, 5.1, 17.2, "Bark:914 Moss:400" },
	{ "Shrub_Hazel", "shrub", 12.1, 7.7, 9.4, "Leaves:2896 Stems:1980" },
	{ "Shrub_Thicket", "shrub", 14.6, 11.2, 13.6, "Leaves:4000 Stems:2844" },
	{ "Shrub_Berry", "shrub", 7.5, 4.6, 6.4, "Berries:2880 Leaves:2992 Stems:2124" },
	{ "Fern_Bracken", "plant", 11.7, 3.1, 13.0, "Fronds:1296" },
	{ "Fern_Sword", "plant", 10.6, 3.6, 10.9, "Fronds:3808" },
	{ "Flowers_Daisy", "plant", 6.5, 4.3, 7.3, "Blooms:2304 Stems:672" },
	{ "Flowers_Foxglove", "plant", 6.9, 5.5, 6.2, "Blooms:2064 Stems:276" },
	{ "Mushroom_Cluster", "plant", 8.1, 3.7, 7.3, "Caps:3360" },
	{ "Vine_Hanging", "drape", 14.7, 19.1, 9.6, "Bark:1386 Leaves:1888" },
	{ "Moss_Drape", "drape", 13.1, 19.1, 12.0, "Bark:230 Moss:330" },
	{ "Reed_Clump_A", "plant", 5.5, 7.0, 5.9, "Blades:414" },
	{ "Reed_Clump_B", "plant", 8.3, 9.7, 8.1, "Blades:270 Heads:608" },
	{ "Grass_Tall", "plant", 6.4, 4.9, 6.2, "Blades:490" },
	{ "Grass_Lush", "plant", 6.4, 2.3, 5.7, "Blades:450" },
	{ "Grass_Seed", "plant", 5.6, 5.4, 5.8, "Blades:336 Seeds:768" },
	{ "Bell_Stair_Straight_A", "stairs", 10.4, 8.7, 14.0, "Stone:7392" },
	{ "Bell_Stair_Straight_B", "stairs", 14.4, 8.3, 13.3, "Stone:5896" },
	{ "Bell_Stair_Turn", "stairs", 16.4, 9.2, 16.6, "Stone:8976" },
	{ "Bell_Retain_Wall_Short", "wall", 12.0, 7.5, 5.0, "Stone:5456" },
	{ "Bell_Retain_Wall_Long", "wall", 24.0, 8.0, 5.0, "Stone:3696 Stone2:6336" },
	{ "Bell_Retain_Wall_Corner", "corner", 10.7, 7.5, 10.7, "Stone:7392" },
	{ "Bell_Paving_Flag", "flat", 8.0, 1.4, 8.0, "Stone:2156" },
	{ "Bell_Paving_Sett", "flat", 8.1, 1.4, 8.0, "Stone:9388" },
	{ "Bell_Edging_Kerb", "flat", 1.3, 1.7, 7.9, "Stone:528" },
	{ "Bell_Edging_Cobble", "flat", 1.7, 1.6, 8.1, "Stone:1920" },
	{ "Boulder_Granite_D", "rock", 11.6, 8.2, 9.5, "Stone:8320" },
	{ "Boulder_Granite_Split", "rock", 13.2, 7.2, 8.9, "Stone:11520" },
	{ "Scree_Patch_A", "flat", 15.2, 1.0, 12.1, "Stone:7600" },
	{ "Scree_Patch_B", "flat", 17.6, 1.4, 12.6, "Stone:11600" },
	{ "Outcrop_Mossy", "rock", 19.5, 6.1, 10.2, "Stone:9600" },
	{ "Cliff_Face_A", "cliff", 16, 14.0, 4.8, "Stone:7146" },
	{ "Cliff_Face_B", "cliff", 16, 14.0, 4.9, "Stone:7146" },
	{ "Cliff_Face_C", "cliff", 16, 13.5, 6.8, "Stone:7146" },
	{ "Bell_Timber_Gate_Side", "gateside", 10, 10.5, 3.6, "Bronze:536 Stone:352 Timber:496" },
	{ "Bell_Fence_Rail", "rail", 8.8, 4.5, 1.0, "Timber:468" },
	{ "Bell_Fence_Picket", "picket", 8.6, 4.4, 1.1, "Timber:948" },
	{ "Bell_Fence_Post", "post", 2.6, 6.6, 2.3, "Bronze:484 Stone:352 Timber:84" },
	{ "Bell_Shrine_Roadside", "hall", 9.2, 9.9, 11.7, "Bronze:464 Roof:1088 Stone:1760 Timber:464" },
	{ "Bell_Grave_A", "grave", 5.3, 6.2, 4.0, "Bronze:424 Mound:320 Stone:660 Timber:88" },
	{ "Bell_Grave_B", "grave", 5.3, 4.2, 3.9, "Bronze:480 Mound:320 Stone:1456" },
	{ "Bell_Grave_C", "grave", 5.2, 6.1, 4.2, "Bronze:444 Mound:320 Stone:704" },
	{ "Bell_Prayer_Flags_Short", "flags", 12.2, 13.0, 2.2, "Cloth:288 Stone:352 Timber:302" },
	{ "Bell_Prayer_Flags_Long", "flags", 24.2, 13.0, 2.3, "Cloth:672 Stone:352 Timber:302" },
	{ "Bell_Signpost_A", "sign", 6.5, 9.4, 2.5, "Bronze:144 Stone:176 Timber:92" },
	{ "Bell_Signpost_B", "sign", 4.8, 5.5, 3.0, "Bronze:442 Stone:704 Timber:104" },
	{ "Bell_Well", "hall", 9.9, 12.5, 8.6, "Bronze:118 Roof:1088 Stone:11616 Timber:284" },
	{ "Bell_Tower_Ruined", "ruin", 53.8, 76.7, 52.9, "Bronze:944 Roof:88 Rubble:3432 Stone_A:11176 Stone_B:8536 Stone_Base:4488 Stone_Belfry:3344 Timber:484" },
	{ "Hermit_Hut", "hall", 20.0, 20.3, 19.6, "Bronze:272 Roof:2024 Stone:3652 Timber:6260" },
	{ "Rope_Bridge_Deck_A", "deck", 6.1, 4.4, 8.4, "Rope:696 Timber:484" },
	{ "Rope_Bridge_Deck_B", "deck", 6.1, 4.3, 8.4, "Rope:644 Timber:440" },
	{ "Rope_Bridge_Anchor", "anchor", 10.9, 14.7, 15.7, "Bronze:64 Rope:672 Stone:176 Timber:660" },
	{ "Falls_Alcove", "alcove", 46.0, 21.6, 22.1, "Rock_Back:15360 Rock_Lip:5440 Rock_Rim:3200 Rock_Sides:6400 Shrine_Stone:484 Shrine_Timber:44" },
	{ "Cart_A", "cart", 19.1, 7.1, 8.0, "Bronze:160 Cloth:386 Timber:2396" },
	{ "Cart_B", "cart", 23.8, 8.7, 12.1, "Bronze:456 Cloth:240 Timber:3434" },
	{ "Crate_A", "crate", 4.4, 4.4, 4.2, "Bronze:24 Timber:1080" },
	{ "Crate_B", "crate", 6, 5.8, 5.5, "Timber:792" },
	{ "Crate_C", "crate", 4.5, 5.7, 3.6, "Bronze:48 Timber:1168" },
	{ "Pot_A", "pot", 4.7, 4.5, 4.7, "Clay:720" },
	{ "Pot_B", "pot", 4.3, 6.2, 3.7, "Clay:880" },
	{ "Pot_C", "pot", 5.7, 4.9, 5.7, "Clay:976 Rope:136" },
	{ "Lantern_Hanging", "lantern", 4.3, 11.5, 5.0, "Bronze:524 Glow:28 Rope:70" },
	{ "Lantern_Stone", "lantern", 5.5, 10.0, 5.5, "Glow:44 Stone:432" },
	-- win-132: the route kit's Forest waystone (assets/source/overworld/upload/routes; RoutesKitRegistry), on the long Forest road runs
	{ "Route_Waystone_Forest", "waystone", 7.38, 10.16, 6.4, "Bell_Hook:328 Ledge:260 Plinth_Low:4346 Plinth_Up:2640 Stele:16212" },
	-- win-132: the Bellwood extension (bellwood-extension-plan.md; BellwoodExtKitRegistry): gatehouses on the terrace and temple roads, a
	-- pilgrim shelter and a burial plot on the face path and on the terrace road. Its lake causeways are LandmarkWorld's (LandmarkLayout).
	{ "Bell_Gatehouse_Intact", "gatehouse", 46.94, 50.18, 18.29, "Bronze:1920 Roof:7318 Stone:2324 Timber:9546" },
	{ "Bell_Gatehouse_Ruined", "gatehouse", 46.94, 50.18, 18.99, "Bronze:1728 Roof:5750 Stone:2504 Timber:8194" },
	{ "Bell_Pilgrimage_Shelter", "shelter", 22.36, 21.63, 16.19, "Bronze:808 Roof:3086 Stone:1922 Timber:4690" },
	{ "Bell_Burial_Markers", "graves", 15.12, 8.21, 10.31, "Earth:360 Stone:2080" },
	{ "Bell_Burial_Offering", "offering", 7.45, 6.05, 5.04, "Bronze:496 Stone:818" },
	{ "Bell_Burial_Wall", "plotwall", 21.25, 6.7, 4.68, "Stone:1928" },
}

local CYL, CYX = "Cylinder", "CylinderX" -- CylinderX lies along X (logs); Cylinder stands up (trunks)
local function rc(sink: number, solid: boolean, trunk: number?, subs: any): any
	return { Sink = sink, Solid = solid, Trunk = trunk, Subs = subs }
end
local function crown(under: number, fringe: number): (any, any) -- Leaves_Mass/_Mass boxes keep CrownFrac (0.8) of the footprint; the _Detail fringe is full width
	return { { 0, 0, under, 0.82, 0.8, 0.8 }, { 0, 0, 0.82, 1, 0.5, 0.5 } }, { { 0, 0, fringe, 0.82, 1, 1 } }
end
local function treeRecipe(sink: number, trunk: number, bark: number, under: number, fringe: number, needles: boolean?): any
	local mass, detail = crown(under, fringe)
	local m, d = if needles then "Needles_Mass" else "Leaves_Mass", if needles then "Needles_Detail" else "Leaves_Detail"
	return rc(sink, false, trunk, { Bark = { Shape = CYL, B = { { 0, 0, 0, 0.6, bark, bark } } }, [m] = { B = mass }, [d] = { B = detail } })
end
local FULL = { { 0, 0, 0, 1, 1, 1 } }
local HALL = { Stone = { B = { { 0, 0, 0, 0.1, 1, 1 } } },
	Timber = { B = { { -0.38, -0.38, 0.1, 0.55, 0.12, 0.12 }, { 0.38, -0.38, 0.1, 0.55, 0.12, 0.12 }, { -0.38, 0.38, 0.1, 0.55, 0.12, 0.12 }, { 0.38, 0.38, 0.1, 0.55, 0.12, 0.12 } } },
	Roof = { B = { { 0, 0, 0.55, 0.78, 1, 1 }, { 0, 0, 0.78, 1, 0.55, 0.55 } } }, Bronze = { B = { { 0, 0, 0.15, 0.4, 0.2, 0.2 } } } }
local RECIPES: { [string]: any } = {
	tree = treeRecipe(0.8, 0.07, 0.07, 0.35, 0.55), gnarled = treeRecipe(1, 0.14, 0.16, 0.3, 0.45), sapling = treeRecipe(0.5, 0.06, 0.07, 0.25, 0.4),
	conifer = rc(1, false, 0.1, { Bark = { Shape = CYL, B = { { 0, 0, 0, 0.8, 0.1, 0.1 } } },
		Needles_Mass = { B = { { 0, 0, 0.18, 0.45, 0.8, 0.8 }, { 0, 0, 0.45, 0.72, 0.6, 0.6 }, { 0, 0, 0.72, 1, 0.35, 0.35 } } }, Needles_Detail = { B = { { 0, 0, 0.2, 0.45, 1, 1 } } } }),
	log = rc(0.5, false, nil, { Bark = { Shape = CYX, B = FULL }, Ends = { B = { { 0.49, 0, 0.05, 0.95, 0.02, 0.9 } } }, Moss = { B = { { 0, 0, 0.6, 1, 0.5, 0.5 } } } }),
	stump = rc(0.5, false, nil, { Bark = { Shape = CYL, B = FULL }, Ends = { Shape = CYL, B = { { 0, 0, 0.95, 1, 0.9, 0.9 } } }, Moss = { B = { { 0.3, 0.3, 0, 0.5, 0.35, 0.35 } } } }),
	snag = rc(1, false, nil, { Bark = { Shape = CYL, B = { { 0, 0, 0, 0.6, 1, 1 }, { 0, 0, 0.6, 0.85, 0.6, 0.6 } } }, Ends = { Shape = CYL, B = { { -0.1, 0.1, 0.85, 1, 0.3, 0.3 } } } }),
	roots = rc(0.4, false, nil, { Bark = { B = { { 0, 0, 0, 0.5, 1, 0.3 }, { 0, 0, 0, 0.5, 0.3, 1 }, { 0, 0, 0.3, 1, 0.35, 0.35 } } }, Moss = { B = { { 0, 0, 0.5, 0.7, 0.5, 0.5 } } } }),
	shrub = rc(0.3, false, nil, { Stems = { Shape = CYL, B = { { 0, 0, 0, 0.4, 0.3, 0.3 } } }, Leaves = { B = { { 0, 0, 0.2, 0.75, 1, 1 }, { 0, 0, 0.75, 1, 0.6, 0.6 } } },
		Berries = { B = { { 0.2, 0.2, 0.45, 0.7, 0.5, 0.5 } } } }),
	plant = rc(0.15, false, nil, { Fronds = { B = FULL }, Blades = { B = FULL }, Caps = { B = FULL }, Stems = { B = { { 0, 0, 0, 0.7, 0.35, 0.35 } } },
		Blooms = { B = { { 0, 0, 0.5, 1, 1, 1 } } }, Heads = { B = { { 0, 0, 0.7, 1, 0.8, 0.8 } } }, Seeds = { B = { { 0, 0, 0.65, 1, 0.9, 0.9 } } } }),
	drape = rc(0, false, nil, { Bark = { B = { { -0.4, 0, 0, 1, 0.12, 0.4 } } }, Leaves = { B = { { 0, 0, 0, 0.9, 1, 1 } } }, Moss = { B = { { 0, 0, 0, 0.9, 1, 1 } } } }),
	stairs = rc(0.3, true, nil, {}),
	wall = rc(0.5, true, nil, { Stone = { B = { { 0, 0, 0, 0.7, 1, 1 }, { 0, -0.1, 0.7, 1, 0.95, 0.7 } } }, Stone2 = { B = { { 0, 0, 0.9, 1, 0.9, 0.9 } } } }),
	corner = rc(0.5, true, nil, { Stone = { B = { { -0.25, 0, 0, 1, 0.5, 1 }, { 0.25, -0.25, 0, 1, 0.5, 0.5 } } } }),
	flat = rc(0.15, false, nil, { Stone = { B = FULL } }),
	rock = rc(1, false, nil, { Stone = { B = { { 0, 0, 0, 0.7, 1, 1 }, { 0.05, 0, 0.7, 1, 0.6, 0.7 } } } }),
	cliff = rc(1, false, nil, { Stone = { B = { { 0, 0, 0, 0.6, 1, 1 }, { 0, -0.1, 0.6, 1, 0.9, 0.7 } } } }),
	gateside = rc(0.5, true, nil, { Timber = { B = { { -0.4, 0, 0, 0.85, 0.2, 0.9 }, { 0.4, 0, 0, 0.85, 0.2, 0.9 }, { 0, 0, 0.8, 1, 1, 0.9 } } },
		Stone = { B = { { -0.4, 0, 0, 0.12, 0.2, 1 }, { 0.4, 0, 0, 0.12, 0.2, 1 } } }, Bronze = { B = { { 0, 0, 0.72, 0.8, 1, 0.3 } } } }),
	rail = rc(0.2, true, nil, { Timber = { B = { { 0, 0, 0, 0.3, 1, 1 }, { 0, 0, 0.6, 1, 1, 1 } } } }),
	picket = rc(0.2, true, nil, { Timber = { B = { { -0.4, 0, 0, 1, 0.2, 1 }, { 0, 0, 0, 0.9, 0.2, 1 }, { 0.4, 0, 0, 1, 0.2, 1 } } } }),
	post = rc(0.3, true, nil, { Stone = { B = { { 0, 0, 0, 0.3, 1, 1 } } }, Timber = { B = { { 0, 0, 0.3, 0.85, 0.6, 0.6 } } }, Bronze = { B = { { 0, 0, 0.85, 1, 0.7, 0.7 } } } }),
	hall = rc(1, true, nil, HALL),
	grave = rc(0.2, true, nil, { Mound = { B = { { 0, 0, 0, 0.25, 1, 1 } } }, Stone = { B = { { 0, 0.1, 0.2, 1, 0.5, 0.25 } } },
		Timber = { B = { { 0.3, 0.3, 0.2, 0.8, 0.1, 0.1 } } }, Bronze = { B = { { -0.3, 0, 0.2, 0.45, 0.2, 0.2 } } } }),
	flags = rc(0.3, true, nil, { Cloth = { B = { { 0, 0, 0.55, 0.95, 0.96, 0.1 } } }, Stone = { B = { { -0.45, 0, 0, 0.2, 0.1, 1 }, { 0.45, 0, 0, 0.2, 0.1, 1 } } },
		Timber = { B = { { -0.48, 0, 0, 1, 0.04, 0.2 }, { 0.48, 0, 0, 1, 0.04, 0.2 } } } }),
	sign = rc(0.3, true, nil, { Stone = { B = { { 0, 0, 0, 0.2, 0.6, 1 } } }, Timber = { B = { { 0, 0, 0.2, 1, 0.15, 0.2 }, { 0, 0, 0.65, 0.9, 1, 0.15 } } },
		Bronze = { B = { { 0.3, 0, 0.9, 1, 0.2, 0.2 } } } }),
	cart = rc(0.2, true, nil, { Timber = { B = { { 0, 0, 0.25, 0.55, 1, 0.8 } } }, Bronze = { B = { { 0.3, 0, 0, 0.45, 0.2, 1 }, { -0.3, 0, 0, 0.45, 0.2, 1 } } },
		Cloth = { B = { { 0, 0, 0.55, 1, 0.7, 0.6 } } } }),
	crate = rc(0.1, true, nil, { Timber = { B = FULL }, Bronze = { B = { { 0, 0, 0.4, 0.6, 0.98, 0.98 } } } }),
	pot = rc(0.1, true, nil, { Clay = { B = { { 0, 0, 0, 0.7, 1, 1 }, { 0, 0, 0.7, 1, 0.6, 0.6 } } }, Rope = { B = { { 0, 0, 0.5, 0.6, 0.98, 0.98 } } } }),
	lantern = rc(0.2, true, nil, { Bronze = { B = { { 0, 0, 0, 0.5, 1, 1 } } }, Stone = { B = { { 0, 0, 0, 0.55, 1, 1 }, { 0, 0, 0.55, 0.8, 0.5, 0.5 } } },
		Glow = { B = { { 0, 0, 0.5, 1, 0.6, 0.6 } } }, Rope = { B = { { 0, 0, 0.8, 1, 0.1, 0.1 } } } }),
	deck = rc(0.2, true, nil, { Timber = { B = { { 0, 0, 0, 0.6, 1, 1 } } }, Rope = { B = { { -0.48, 0, 0.3, 1, 0.04, 1 }, { 0.48, 0, 0.3, 1, 0.04, 1 } } } }),
	anchor = rc(0.5, true, nil, { Stone = { B = { { 0, 0, 0, 0.4, 1, 1 } } }, Timber = { B = { { 0, 0, 0.4, 1, 0.2, 0.3 } } }, Bronze = { B = { { 0, 0, 0.5, 0.7, 0.3, 0.3 } } },
		Rope = { B = { { 0, -0.3, 0.7, 0.8, 0.1, 0.3 } } } }),
	alcove = rc(1, false, nil, { Rock_Back = { B = { { 0, 0.4, 0, 1, 1, 0.2 } } }, Rock_Sides = { B = { { -0.45, 0, 0, 0.9, 0.1, 1 }, { 0.45, 0, 0, 0.9, 0.1, 1 } } },
		Rock_Rim = { B = { { 0, 0.1, 0.9, 1, 1, 0.8 } } }, Rock_Lip = { B = { { 0, -0.4, 0, 0.15, 1, 0.2 } } }, Shrine_Stone = { B = { { 0, 0.1, 0, 0.3, 0.2, 0.3 } } },
		Shrine_Timber = { B = { { 0, 0.1, 0.3, 0.6, 0.1, 0.1 } } } }),
	-- the ruined bell tower: wide plinth, tapered column, broken belfry that rises on one side only
	ruin = rc(2.5, true, nil, { Stone_Base = { B = { { 0, 0, 0, 0.22, 1, 1 } } }, Stone_A = { B = { { 0, 0, 0.22, 0.6, 0.7, 0.7 } } }, Stone_B = { B = { { 0, 0, 0.6, 0.8, 0.55, 0.55 } } },
		Stone_Belfry = { B = { { -0.1, -0.05, 0.8, 1, 0.3, 0.3 } } }, Roof = { B = { { 0.12, 0.1, 0.78, 0.88, 0.2, 0.25 } } }, Timber = { B = { { 0, 0, 0.55, 0.8, 0.08, 0.08 } } },
		Bronze = { B = { { 0, 0, 0.62, 0.75, 0.15, 0.15 } } }, Rubble = { B = { { 0.3, 0.3, 0.22, 0.3, 0.3, 0.3 }, { -0.3, -0.25, 0.22, 0.28, 0.3, 0.3 } } } }),
	aqueduct = rc(1, true, nil, { Piers = { B = { { -0.4, 0, 0, 0.8, 0.1, 1 }, { 0, 0, 0, 0.8, 0.1, 1 }, { 0.4, 0, 0, 0.8, 0.1, 1 } } },
		Arches = { B = { { -0.2, 0, 0.5, 0.8, 0.3, 0.7 }, { 0.2, 0, 0.5, 0.8, 0.3, 0.7 } } }, Deck = { B = { { 0, 0, 0.8, 1, 1, 1 } } } }),
	beacon = rc(1, true, nil, { Stone = { B = { { 0, 0, 0, 0.5, 1, 1 }, { 0, 0, 0.5, 0.8, 0.5, 0.5 } } }, Ice = { B = { { 0, 0, 0.55, 0.8, 0.55, 0.55 } } },
		Timber = { B = { { 0, 0, 0.8, 0.9, 0.7, 0.7 } } }, Fire = { B = { { 0, 0, 0.9, 1, 0.4, 0.4 } } } }),
	statue = rc(1, true, nil, { Base = { B = { { 0, 0, 0, 0.2, 1, 1 } } }, Body = { B = { { 0, 0, 0.2, 0.75, 0.6, 0.6 } } }, Head = { B = { { 0, 0, 0.75, 1, 0.3, 0.3 } } } }),
	-- the route waystone: a two-step plinth, the arch-top stele, the offering ledge on its front (+Z) and the bell on its hook
	waystone = rc(0.3, true, nil, { Plinth_Low = { B = { { 0, 0, 0, 0.1, 1, 1 } } }, Plinth_Up = { B = { { 0, 0, 0.1, 0.2, 0.8, 0.75 } } },
		Stele = { B = { { 0, 0, 0.2, 1, 0.65, 0.3 } } }, Ledge = { B = { { 0, 0.22, 0.35, 0.4, 0.35, 0.15 } } }, Bell_Hook = { B = { { 0.3, 0.2, 0.55, 0.7, 0.1, 0.1 } } } }),
	-- the Bellwood gatehouse over a road: stone plinths and crimson columns either side of the 21-stud passage (24 clear above grade), the
	-- upper hall across the top under double eaves. The stand-in leaves the passage open, as the mesh does.
	gatehouse = rc(1.61, true, nil, { Stone = { B = { { -0.36, 0, 0, 0.14, 0.27, 1 }, { 0.36, 0, 0, 0.14, 0.27, 1 } } },
		Timber = { B = { { -0.36, 0, 0.14, 0.52, 0.2, 0.8 }, { 0.36, 0, 0.14, 0.52, 0.2, 0.8 }, { 0, 0, 0.52, 0.74, 0.9, 0.75 } } },
		Roof = { B = { { 0, 0, 0.74, 1, 1, 1 } } }, Bronze = { B = { { 0, 0, 0.94, 1, 0.5, 0.15 } } } }),
	shelter = rc(1.22, true, nil, HALL), -- the pilgrim shelter: plinth, four posts, hipped roof
	-- a burial plot: earth mounds (walk-through in the stand-in) and three upright markers
	graves = rc(1.05, true, nil, { Earth = { B = { { 0, 0, 0, 0.2, 1, 1 } } },
		Stone = { B = { { -0.3, 0.2, 0.1, 1, 0.12, 0.1 }, { 0.05, 0.25, 0.1, 0.85, 0.12, 0.1 }, { 0.35, 0.15, 0.1, 0.7, 0.12, 0.1 } } } }),
	offering = rc(0.76, true, nil, { Stone = { B = { { 0, 0, 0, 0.75, 1, 1 } } }, Bronze = { B = { { 0, 0, 0.75, 1, 0.3, 0.4 } } } }), -- altar and vessel
	plotwall = rc(1.02, true, nil, { Stone = { B = FULL } }),
}
-- Sub material and colour by the sub name's first word; Solid recipes collide only on these.
local LOOKS: { [string]: { any } } = {
	Bark = { "Wood", BARK }, Stems = { "Wood", BARK }, Leaves = { "Grass", LEAF }, Needles = { "Grass", { 46, 84, 58 } }, Fronds = { "Grass", FERN }, Blades = { "Grass", GRASS },
	Caps = { "Fabric", { 176, 120, 84 } }, Blooms = { "Grass", { 206, 128, 176 } }, Seeds = { "Grass", { 160, 140, 84 } }, Heads = { "Grass", { 160, 140, 84 } },
	Berries = { "Grass", { 170, 44, 64 } }, Moss = { "Grass", { 72, 104, 52 } }, Ends = { "Wood", { 170, 140, 100 } }, Stone = { "Slate", STONE }, Rock = { "Rock", ROCKC },
	Shrine = { "Slate", STONE }, Timber = { "Wood", TIMBER }, Roof = { "Slate", ROOFC }, Bronze = { "Metal", BRONZE }, Glow = { "Neon", GLOW }, Cloth = { "Fabric", { 190, 60, 50 } },
	Rope = { "Fabric", { 150, 125, 85 } }, Clay = { "Concrete", { 150, 98, 70 } }, Rubble = { "Slate", { 90, 86, 80 } }, Mound = { "Ground", { 90, 70, 52 } },
	Earth = { "Ground", { 90, 70, 52 } },
	Arches = { "Slate", STONE }, Piers = { "Slate", STONE }, Deck = { "Slate", STONE }, Base = { "Slate", STONE }, Body = { "Slate", STONE }, Head = { "Slate", STONE },
	Fire = { "Neon", { 255, 140, 60 } }, Ice = { "Ice", { 190, 225, 240 } },
	Plinth = { "Slate", STONE }, Stele = { "Slate", STONE }, Ledge = { "Slate", STONE }, Bell = { "Metal", BRONZE },
}
local SOLID: { [string]: boolean } = { Stone = true, Rock = true, Shrine = true, Timber = true, Rubble = true, Arches = true, Piers = true, Deck = true, Base = true, Body = true, Head = true, Clay = true, Mound = true,
	Plinth = true, Stele = true, Ledge = true }

for _, row in KIT do
	local name, arch, X, Y, Z, subs = row[1], row[2], row[3], row[4], row[5], row[6]
	local rec = RECIPES[arch]
	assert(rec, "SliceDressing kit: no recipe " .. tostring(arch))
	local list = {}
	for subName, tris in string.gmatch(subs, "(%S+):(%d+)") do
		local key = string.match(subName, "^[^_%d]+") :: string
		local look = LOOKS[subName] or LOOKS[key]
		assert(look, "SliceDressing kit: no look for " .. subName)
		local solid = rec.Solid and SOLID[key] == true
		if arch == "stairs" then -- n step blocks climbing local -Z; the union is exactly Size
			local n = math.max(4, math.floor(Y + 0.5))
			table.insert(list, { Name = subName, Material = look[1], Color = look[2], Tris = tonumber(tris), B = {}, Collide = true, Lod = false, Shape = "Steps", Steps = n, Rise = Y / n, Tread = Z / n, Width = X })
		else
			local def = rec.Subs[subName]
			assert(def, "SliceDressing kit: " .. name .. " has no box recipe for " .. subName)
			table.insert(list, sub(subName, look[1], look[2], tonumber(tris) :: number, def.B, solid, string.find(subName, "_Detail$") ~= nil, def.Shape))
		end
	end
	SliceDressing.Pieces[name] = { Size = { X, Y, Z }, Structure = if rec.Solid then true else nil, Sink = rec.Sink, Trunk = if rec.Trunk then rec.Trunk * math.max(X, Z) else nil, Subs = list, Kit = true }
end

-- Near/far (lanes D6, D7): beyond FarSwitch studs from every capture eye and road centreline a tree stands as <Piece>_Far, the low-tri variant lane M8 built
-- (pack assets/source/overworld/upload/bellwood_far/upload_manifest.json: same bbox and pivot, 4-12% of the near tris, one Bark and one Leaves/Needles sub-mesh).
-- FAR below is that manifest: { piece, size studs, "<Sub>:tris" }. The registry keys are <Piece>_Far__<Sub>; a missing key leaves the placeholder, exactly like a near piece.
-- Placeholder: the Bark box of the near piece, and one leaf box over the whole near crown (the Mass and Detail boxes united: the far lumps fill the full bbox).
-- The manifest's per-piece switch_distance_studs (150-220, read off the 60/150/300 renders) is NOT used: one FarSwitch keeps the budget in step with the placement rules.
SliceDressing.FarSwitch = 140
-- Creator, 2026-11-21: the _Far stacked-disc crowns read wrong, so the belt beyond FarSwitch plants the near mesh too (same spot,
-- same bbox). Windows Studio A/B, all 185 belt trees: 58.0 vs 59.2 ms mean; Roblox mesh LOD thins them with distance.
SliceDressing.FarVariants = false
local FAR: { any } = {
	{ "Canopy_Tree_A", 39.7, 44.23, 41.11, "Bark:299 Leaves:1200" },
	{ "Canopy_Tree_B", 31.83, 58.6, 30.79, "Bark:299 Leaves:1200" },
	{ "Canopy_Tree_C", 38.65, 49.59, 42.33, "Bark:296 Leaves:1200" },
	{ "Canopy_Tree_D", 45.16, 37.31, 45.52, "Bark:295 Leaves:1200" },
	{ "Conifer_Tall", 26.94, 68.45, 29.53, "Bark:216 Needles:768" },
	{ "Old_Gnarled_Tree", 35.06, 31.17, 28.73, "Bark:238 Leaves:960" },
}
SliceDressing.FarPieces = {}
SliceDressing.FarManifestSize = {} :: { [string]: { number } } -- the manifest's exact bbox per near piece (the specs keep the near piece's one-decimal Size)
for _, f in FAR do
	local name = f[1] :: string
	local nearSpec = SliceDressing.Pieces[name]
	local bark, mass, detail
	for _, sb in nearSpec.Subs do
		if sb.Name == "Bark" then bark = sb elseif string.find(sb.Name, "_Mass$") then mass = sb elseif string.find(sb.Name, "_Detail$") then detail = sb end
	end
	local y0, y1, w = math.min(mass.B[1][3], detail.B[1][3]), 0, 0
	for _, sb in { mass, detail } do
		for _, b in sb.B do y1, w = math.max(y1, b[4]), math.max(w, b[5], b[6]) end
	end
	local subs = {}
	for subName, tris in string.gmatch(f[5] :: string, "(%S+):(%d+)") do
		local src = if subName == "Bark" then bark else mass
		local c = table.clone(src)
		c.Name, c.Tris = subName, tonumber(tris) :: number
		if subName ~= "Bark" then c.B = { { 0, 0, y0, y1, w, w } } end
		table.insert(subs, c)
	end
	table.insert(SliceDressing.FarPieces, name)
	SliceDressing.FarManifestSize[name] = { f[2], f[3], f[4] }
	-- Under/Crown: the near crown (Leaves_Mass) is what hides, shades and crowds the neighbours; the _Mass sub-mesh is gone here, so they are carried over.
	SliceDressing.Pieces[name .. "_Far"] = { Size = nearSpec.Size, Structure = nearSpec.Structure, Sink = nearSpec.Sink, Trunk = nearSpec.Trunk, Subs = subs, Kit = true, Far = true, FarOf = name,
		Under = mass.B[1][3], Crown = mass.B[1][5] * 0.5 * math.max(nearSpec.Size[1], nearSpec.Size[3]) }
end

-- The union of a piece's placeholder boxes (and step blocks) as { x, y, z } extents in studs; equals Size within the recipe's fractions.
function SliceDressing.specBounds(name: string): { number }
	local p = SliceDressing.Pieces[name]
	local X, Y, Z = p.Size[1], p.Size[2], p.Size[3]
	local x0, x1, y0, y1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge
	for _, sb in p.Subs do
		if sb.Shape == "Steps" then
			x0, x1 = math.min(x0, -sb.Width / 2), math.max(x1, sb.Width / 2)
			y0, y1 = math.min(y0, 0), math.max(y1, sb.Rise * sb.Steps)
			z0, z1 = math.min(z0, Z / 2 - sb.Tread * sb.Steps), math.max(z1, Z / 2)
		else
			for _, b in sb.B do
				x0, x1 = math.min(x0, (b[1] - b[5] / 2) * X), math.max(x1, (b[1] + b[5] / 2) * X)
				y0, y1 = math.min(y0, b[3] * Y), math.max(y1, b[4] * Y)
				z0, z1 = math.min(z0, (b[2] - b[6] / 2) * Z), math.max(z1, (b[2] + b[6] / 2) * Z)
			end
		end
	end
	return { x1 - x0, y1 - y0, z1 - z0 }
end

-- Radius (footprint half-diagonal; crown radius for trees) and placeholder part count, derived once.
for _, p in SliceDressing.Pieces do
	local s = p.Size
	p.Radius = if p.Trunk then 0.5 * math.max(s[1], s[3]) else 0.5 * math.sqrt(s[1] ^ 2 + s[3] ^ 2)
	p.Trunk = p.Trunk or p.Radius
	local n, tris, near = 0, 0, 0
	for _, sb in p.Subs do
		if string.find(sb.Name, "_Mass$") then -- canopy underside (fraction of height) and crown radius of a tree
			p.Under, p.Crown = sb.B[1][3], sb.B[1][5] * 0.5 * math.max(s[1], s[3])
		end
		n += if sb.Shape == "Steps" then sb.Steps else #sb.B
		tris += sb.Tris
		near += if sb.Lod then 0 else sb.Tris
	end
	p.PlaceholderParts, p.Tris, p.TrisLod, p.MeshParts = n, tris, near, #p.Subs
	-- Occluders { radius, y0, y1 } at scale 1, y from the foot: a tree is a trunk below the canopy underside and the canopy's bounding circle above it; anything else its bounding circle.
	local half = 0.5 * math.sqrt(s[1] ^ 2 + s[3] ^ 2)
	if p.Under then
		p.Occ = { { 0.5 * p.Trunk, -p.Sink, p.Under * s[2] - p.Sink }, { half, p.Under * s[2] - p.Sink, s[2] - p.Sink } }
	else
		p.Occ = { { half, -p.Sink, s[2] - p.Sink } }
	end
end

-------------------------------------------------------------------------------------------------
-- Hero placements (hand-placed). X, Z, Yaw authored (Yaw degrees; a piece's front is local +Z for the pavilion, local -Z is
-- the stair's climb; the lead confirms against the import and fixes it in one place, ImportYaw below). Arc = studs along the
-- main road from the glade, Off = sideways (+ = right when walking glade -> terrace). Foot = local (lx, lz) where the ground is
-- sampled for Y (the stair stands on its low end). Landmark = Persistent (far silhouette); the rest stream with their cell.
-------------------------------------------------------------------------------------------------

SliceDressing.ImportYaw = {} :: { [string]: number } -- piece -> yaw added at build (0 until the Studio import says otherwise)
-- The route waystone and the Bellwood extension are authored with their front on Blender -Y (GLB +Z), which the import lands on local
-- -Z (the LoadAsset readback puts the waystone's ledge and the shelter's steps there; BiomeDressing.ImportYaw has the evidence). Their
-- rows aim the front by local +Z (Overworld.routeFace, bellwood-extension-plan.md), so they turn half round.
for _, piece in { "Route_Waystone_Forest", "Bell_Gatehouse_Intact", "Bell_Gatehouse_Ruined", "Bell_Pilgrimage_Shelter", "Bell_Burial_Offering",
	"Bell_Burial_Markers", "Bell_Burial_Wall" } do
	SliceDressing.ImportYaw[piece] = 180
end

SliceDressing.Route = { From = "Altar_MonasteryGate", To = "Altar_BellTerrace" }
-- Scatter lives within Half of the route plus a Fade band, and inside a disc round each altar (the two clearings).
SliceDressing.Corridor = { Half = 100, Fade = 40, Discs = { { Altar = "Altar_MonasteryGate", R = 170 }, { Altar = "Altar_BellTerrace", R = 140 } } }
-- Trees keep clear of the lines from the route (the last Reach studs) to the pavilion; HalfWidth studs either side.
SliceDressing.Lane = { To = "Pavilion", Reach = 360, HalfWidth = 12 }

local function arcHero(id: string, piece: string, arc: number, off: number, face: string?): any
	return { Id = id, Piece = piece, Arc = arc, Off = off, Face = face or "Road" }
end

SliceDressing.Hero = {
	{ Id = "Pavilion", Piece = "Bell_Terrace_Pavilion", X = -3020, Z = -1900, Yaw = 180, Scale = 1, Landmark = true },
	-- Raise: the scale grows from Scale (steps of 0.1, to Max) until the line from From (arrival, eye at Eye) to the tower top clears the terrain
	-- by Margin: heightAt-derived at build, so a reshaped Bellwood relief never hides the tower (fault C). Placeholder height; the mesh keeps its shape.
	{ Id = "TowerMid", Piece = "Bell_Tower_Ruined", X = -2667, Z = -1588, Yaw = 20, Scale = 1, Landmark = true,
		Raise = { From = { X = -2203, Z = -1415 }, Max = 1.7, Margin = 2.5 } },
	-- Terrace stair: the plateau (140) falls to the court (132) across z -1975..-1945 at x -3000. Pivot mid-run, ground sampled at the low (south) end.
	{ Id = "TerraceStair", Piece = "Bell_Stair_Segment", X = -3000, Z = -1960, Yaw = 0, Scale = 1, Foot = { 0, 10 } },
	{ Id = "TerraceWall_W1", Piece = "Bell_Terrace_Wall", X = -3014.5, Z = -1953, Yaw = 0, Scale = 1 },
	{ Id = "TerraceWall_W2", Piece = "Bell_Terrace_Wall", X = -3030.5, Z = -1953, Yaw = 0, Scale = 1 },
	{ Id = "TerraceWall_W3", Piece = "Bell_Terrace_Wall", X = -3046.5, Z = -1953, Yaw = 0, Scale = 1 },
	{ Id = "TerraceWall_E1", Piece = "Bell_Terrace_Wall", X = -2985.5, Z = -1953, Yaw = 0, Scale = 1 },
	{ Id = "TerraceWall_E2", Piece = "Bell_Terrace_Wall", X = -2969.5, Z = -1953, Yaw = 0, Scale = 1 },
	{ Id = "TerraceWall_E3", Piece = "Bell_Terrace_Wall", X = -2953.5, Z = -1953, Yaw = 0, Scale = 1 },
	-- Court path: stair foot to the pavilion's own stair (the pavilion plinth edge is z -1933).
	{ Id = "CourtStones", Piece = "Stepping_Stones", X = -3010, Z = -1942, Yaw = 0, Scale = 1 },
	arcHero("GateGlade", "Bell_Timber_Gate", 95, 0),
	arcHero("GateTerrace", "Bell_Timber_Gate", 1000, 0),
	-- Lantern posts: pairs through the glade and the terrace approach, single posts in the wild middle.
	arcHero("Lantern_040R", "Bell_Lantern_Post", 40, 11),
	arcHero("Lantern_125L", "Bell_Lantern_Post", 125, -11), arcHero("Lantern_125R", "Bell_Lantern_Post", 125, 11),
	arcHero("Lantern_210L", "Bell_Lantern_Post", 210, -11), arcHero("Lantern_210R", "Bell_Lantern_Post", 210, 11),
	arcHero("Lantern_295L", "Bell_Lantern_Post", 295, -11), arcHero("Lantern_295R", "Bell_Lantern_Post", 295, 11),
	arcHero("Lantern_400R", "Bell_Lantern_Post", 400, 11), arcHero("Lantern_520L", "Bell_Lantern_Post", 520, -11),
	arcHero("Lantern_640R", "Bell_Lantern_Post", 640, 11), arcHero("Lantern_760L", "Bell_Lantern_Post", 760, -11),
	arcHero("Lantern_880R", "Bell_Lantern_Post", 880, 11),
	arcHero("Lantern_960L", "Bell_Lantern_Post", 960, -11), arcHero("Lantern_960R", "Bell_Lantern_Post", 960, 11),
	arcHero("Lantern_1040L", "Bell_Lantern_Post", 1040, -11), arcHero("Lantern_1040R", "Bell_Lantern_Post", 1040, 11),
	-- Route waystones (win-132; route-markers-kit.md): the world-routes audit's Forest rows on the long runs past the Bamboo Shrine.
	-- Route = the road it marks: build() turns the carved front to it and adds the ground's fall across the footprint to Sink
	-- (Overworld.routeFace). Sink = the piece's 0.06 below grade + 0.3 of bedding.
	{ Id = "RouteWaystone_01", Piece = "Route_Waystone_Forest", X = -3149, Z = -3686, Yaw = 0, Scale = 1, Sink = 0.36, Route = "Altar_BambooShrine>Altar_DesecratedCloister" },
	{ Id = "RouteWaystone_02", Piece = "Route_Waystone_Forest", X = -3836, Z = -3853, Yaw = 0, Scale = 1, Sink = 0.36, Route = "Altar_BambooShrine>Altar_DesecratedCloister" },
	{ Id = "RouteWaystone_03", Piece = "Route_Waystone_Forest", X = -2866, Z = -2458, Yaw = 0, Scale = 1, Sink = 0.36, Route = "Altar_BellTerrace>Altar_BambooShrine" },
	{ Id = "RouteWaystone_04", Piece = "Route_Waystone_Forest", X = -2692, Z = -3138, Yaw = 0, Scale = 1, Sink = 0.36, Route = "Altar_BellTerrace>Altar_BambooShrine" },
	{ Id = "RouteWaystone_14", Piece = "Route_Waystone_Forest", X = -2658, Z = -4051, Yaw = 0, Scale = 1, Sink = 0.36, Route = "Altar_BambooShrine>S1_HeadwaterGorge" },
	-- The Bellwood extension (win-132; bellwood-extension-plan.md "Placement"): each gatehouse stands on its road's centre line, the
	-- Cloister gate 12 studs back along its road from the plan's spot to clear RouteWaystone_02. Sink = the modelled footing.
	{ Id = "Bell_TerraceSouthGate", Piece = "Bell_Gatehouse_Intact", X = -2904.8, Z = -2150.4, Yaw = -43.1, Scale = 1, Sink = 1.61 },
	{ Id = "Bell_TempleBackGate", Piece = "Bell_Gatehouse_Ruined", X = -3469.0, Z = -1906.8, Yaw = 69.2, Scale = 1, Sink = 1.61 },
	{ Id = "Bell_CloisterGate", Piece = "Bell_Gatehouse_Ruined", X = -3830.72, Z = -3822.45, Yaw = 54.01, Scale = 1, Sink = 1.61 },
	{ Id = "Bell_FaceShelter", Piece = "Bell_Pilgrimage_Shelter", X = -3234.7, Z = -2423.8, Yaw = -69.3, Scale = 1, Sink = 1.22 },
	{ Id = "Bell_FaceBurial_Offering", Piece = "Bell_Burial_Offering", X = -3233.8, Z = -2534.0, Yaw = -96.5, Scale = 1, Sink = 0.76 },
	{ Id = "Bell_FaceBurial_Markers", Piece = "Bell_Burial_Markers", X = -3223.9, Z = -2532.9, Yaw = -96.5, Scale = 1, Sink = 1.05 },
	{ Id = "Bell_FaceBurial_Wall", Piece = "Bell_Burial_Wall", X = -3214.4, Z = -2536.8, Yaw = -96.5, Scale = 1, Sink = 1.02 },
	{ Id = "Bell_RoadGraves_Offering", Piece = "Bell_Burial_Offering", X = -2897.8, Z = -2571.1, Yaw = 107.5, Scale = 1, Sink = 0.76 },
	{ Id = "Bell_RoadGraves", Piece = "Bell_Burial_Markers", X = -2906.4, Z = -2568.4, Yaw = 107.5, Scale = 1, Sink = 1.05 },
	{ Id = "Bell_RoadShelter", Piece = "Bell_Pilgrimage_Shelter", X = -2919.6, Z = -2601.7, Yaw = 106.2, Scale = 1, Sink = 1.22 },
}

-------------------------------------------------------------------------------------------------
-- Composed set pieces: the built kit (bellwood_built_a / _b) arranged round an anchor. Items = { piece, lx, lz, dyaw, scale?, path? }; the frame is
-- local +Z = forward, local +X = right: forward is the nearest road's direction at the anchor (an altar, encounter, miniboss or cache), the line
-- to the route for a Hero anchor (its offsets grow with the hero's scale), or At.Yaw degrees. dyaw turns the piece; path = may stand on a road.
-- The builder drops an item that would stand in water or a chasm, on a road, inside an altar pad, or in a kept sight (SetStats counts them).
-------------------------------------------------------------------------------------------------
SliceDressing.Sets = {
	{ Id = "GladeAltar", At = { Altar = "Altar_MonasteryGate", Scale = 1.4 }, -- Scale pushes the kit past the forest-floor ring (24..34)
		Items = { -- the arrival: wayside shrine, yard fence, cart and stores, well, signs
		{ "Bell_Shrine_Roadside", -31, -6, 90 }, { "Bell_Paving_Flag", -31, 8, 0 }, { "Bell_Paving_Flag", -31, 16, 0 }, { "Bell_Signpost_A", 21, 26, 180 }, { "Bell_Signpost_B", -17, 34, 180 },
		{ "Lantern_Stone", -27, -16, 0 }, { "Lantern_Stone", 27, -16, 0 }, { "Lantern_Stone", -27, 16, 0 }, { "Lantern_Stone", 27, 14, 0 },
		{ "Cart_A", 35, -8, 20 }, { "Crate_A", 39, -15, 10 }, { "Crate_B", 31, -17, 70 }, { "Crate_C", 41, -3, 0 }, { "Pot_A", 37, 4, 0 }, { "Pot_B", 29, -23, 0 }, { "Pot_C", 33, 8, 0 },
		{ "Bell_Well", -32, -30, 0 }, { "Bell_Fence_Post", -18, -36, 0 }, { "Bell_Fence_Post", -9, -36, 0 }, { "Bell_Fence_Post", 0, -36, 0 }, { "Bell_Fence_Post", 9, -36, 0 }, { "Bell_Fence_Post", 18, -36, 0 },
		{ "Bell_Fence_Rail", -13.5, -36, 0 }, { "Bell_Fence_Rail", -4.5, -36, 0 }, { "Bell_Fence_Rail", 4.5, -36, 0 }, { "Bell_Fence_Rail", 13.5, -36, 0 },
		{ "Bell_Prayer_Flags_Long", 0, -44, 0 }, { "Bell_Prayer_Flags_Short", -38, 22, 90 }, { "Bell_Edging_Kerb", -11, 30, 0, nil, true }, { "Bell_Edging_Kerb", 11, 30, 0, nil, true },
		{ "Bell_Edging_Kerb", -11, 38, 0, nil, true }, { "Bell_Edging_Kerb", 11, 38, 0, nil, true } } },
	{ Id = "TowerYard", At = { Hero = "TowerMid" }, Items = { -- Bell_Tower_Ruined: graves and fence behind, cliff backdrop, cobbled approach, lanterns, flags
		{ "Bell_Paving_Flag", 0, 46, 0, nil, true }, { "Bell_Paving_Flag", 0, 54, 0, nil, true }, { "Bell_Edging_Cobble", -6, 46, 0, nil, true }, { "Bell_Edging_Cobble", 6, 46, 0, nil, true },
		{ "Bell_Edging_Cobble", -6, 54, 0, nil, true }, { "Bell_Edging_Cobble", 6, 54, 0, nil, true }, { "Lantern_Stone", -14, 48, 0 }, { "Lantern_Stone", 14, 48, 0 }, { "Bell_Signpost_A", 22, 50, 180 },
		{ "Bell_Grave_A", -46, -14, 0 }, { "Bell_Grave_B", -52, -22, 20 }, { "Bell_Grave_C", -44, -30, -15 }, { "Bell_Fence_Rail", -58, -14, 90 }, { "Bell_Fence_Rail", -58, -26, 90 },
		{ "Bell_Fence_Post", -58, -20, 0 }, { "Bell_Fence_Post", -58, -8, 0 }, { "Bell_Prayer_Flags_Long", 34, -34, 0 }, { "Bell_Retain_Wall_Long", 24, -48, 180 }, { "Bell_Retain_Wall_Long", -2, -48, 180 },
		{ "Bell_Retain_Wall_Corner", -18, -48, 180 }, { "Cliff_Face_A", -16, -62, 180 }, { "Cliff_Face_B", 2, -62, 180 }, { "Cliff_Face_C", 20, -62, 180 }, { "Scree_Patch_A", -34, 34, 0 }, { "Scree_Patch_B", 38, 30, 30 },
		{ "Moss_Drape", -34, 8, 0 }, { "Vine_Hanging", 36, 10, 0 }, { "Crate_C", 50, 14, 0 }, { "Pot_C", 52, 20, 0 }, { "Outcrop_Mossy", -50, 40, 20 } } },
	{ Id = "TerraceCourt", At = { Altar = "Altar_BellTerrace", Yaw = 0 }, Items = { -- the plateau round the terrace altar (roads leave to the east and north: the kit sits west and south)
		{ "Bell_Paving_Sett", -12, 29, 0 }, { "Bell_Paving_Sett", -4, 29, 0 }, { "Bell_Paving_Sett", 4, 29, 0 }, { "Bell_Paving_Sett", 12, 29, 0 },
		{ "Bell_Stair_Straight_A", 38, 14, -90 }, { "Bell_Stair_Turn", 62, 14, -90 }, { "Bell_Retain_Wall_Long", 70, -24, 90 }, { "Bell_Retain_Wall_Long", 70, -48, 90 }, { "Bell_Retain_Wall_Long", 70, 0, 90 },
		{ "Bell_Retain_Wall_Corner", 70, -62, 90 }, { "Bell_Retain_Wall_Short", 56, -62, 0 }, { "Cliff_Face_A", 86, -24, 90 }, { "Cliff_Face_B", 86, 0, 90 }, { "Cliff_Face_C", 86, 24, 90 },
		{ "Lantern_Stone", 30, -12, 0 }, { "Lantern_Stone", -30, -12, 0 }, { "Lantern_Stone", 30, 12, 0 }, { "Lantern_Stone", -30, 12, 0 },
		{ "Bell_Timber_Gate_Side", -13, 37, 0 }, { "Bell_Timber_Gate_Side", 13, 37, 0 }, { "Lantern_Hanging", -17, 26, 0 }, { "Lantern_Hanging", 17, 26, 0 }, { "Bell_Prayer_Flags_Long", 50, -40, 90 },
		{ "Bell_Signpost_B", 20, 30, 180 }, { "Bell_Well", -40, -10, 0 }, { "Bell_Fence_Rail", 48, -9, 90 }, { "Bell_Fence_Rail", 48, 0, 90 }, { "Bell_Fence_Rail", 48, 9, 90 },
		{ "Bell_Fence_Post", 48, -13.5, 0 }, { "Bell_Fence_Post", 48, -4.5, 0 }, { "Bell_Fence_Post", 48, 4.5, 0 }, { "Bell_Fence_Post", 48, 13.5, 0 } } },
	{ Id = "WardenGraves", At = { Miniboss = "HollowBellWarden" }, Items = { -- the Hollow Bell Warden's graveyard
		{ "Bell_Grave_A", -12, 0, 0 }, { "Bell_Grave_B", -16, 10, 20 }, { "Bell_Grave_C", -10, -12, -10 }, { "Bell_Grave_A", 12, 2, 10 }, { "Bell_Grave_B", 16, -10, 0 }, { "Bell_Grave_C", 8, 14, 30 },
		{ "Bell_Fence_Post", -24, -16, 0 }, { "Bell_Fence_Post", 24, -16, 0 }, { "Bell_Fence_Post", -24, 20, 0 }, { "Bell_Fence_Post", 24, 20, 0 }, { "Lantern_Stone", -20, 18, 0 }, { "Lantern_Stone", 20, 18, 0 },
		{ "Pot_A", -6, 8, 0 }, { "Pot_B", 4, -6, 0 }, { "Bell_Shrine_Roadside", 0, -28, 180 }, { "Bell_Prayer_Flags_Short", -26, 0, 90 }, { "Bell_Prayer_Flags_Short", 26, 0, 90 } } },
	{ Id = "WaysideShrine", At = { Encounter = 1 }, Items = { -- the first foe on the road: shrine, a wrecked cart and its stores
		{ "Bell_Shrine_Roadside", 24, 4, -90 }, { "Cart_B", -22, 8, 30 }, { "Crate_A", -28, -4, 0 }, { "Crate_B", -16, -6, 50 }, { "Crate_C", -30, 16, 0 }, { "Pot_A", 26, -12, 0 }, { "Pot_B", 30, 12, 0 },
		{ "Lantern_Stone", 14, -14, 0 }, { "Lantern_Stone", -14, 16, 0 }, { "Bell_Signpost_B", 14, -26, 180 }, { "Bell_Fence_Post", 18, 18, 0 }, { "Bell_Fence_Post", 27, 18, 0 }, { "Bell_Fence_Rail", 22.5, 18, 0 } } },
	{ Id = "HermitCamp", At = { Encounter = 2 }, Items = { -- the swordsman's camp: hermit hut, cart, well, flags
		{ "Hermit_Hut", 38, 8, -90 }, { "Cart_A", -26, 6, 70 }, { "Crate_A", -30, -6, 0 }, { "Crate_B", -22, -12, 40 }, { "Pot_C", 24, -18, 0 }, { "Bell_Well", 28, -34, 0 }, { "Bell_Fence_Rail", -20, 26, 0 },
		{ "Bell_Fence_Rail", -11, 26, 0 }, { "Bell_Fence_Post", -24.5, 26, 0 }, { "Bell_Fence_Post", -15.5, 26, 0 }, { "Bell_Fence_Post", -6.5, 32, 0 }, { "Bell_Prayer_Flags_Short", -30, 26, 90 },
		{ "Lantern_Hanging", 16, 14, 0 }, { "Lantern_Stone", -14, -22, 0 } } },
	{ Id = "BrokenCrossing", At = { Encounter = 14 }, Items = { -- a broken rope bridge across the old side road
		{ "Rope_Bridge_Anchor", -16, 14, 90 }, { "Rope_Bridge_Deck_A", -6, 14, 90, nil, true }, { "Rope_Bridge_Deck_B", 2, 14, 90, nil, true }, { "Rope_Bridge_Anchor", 20, 14, -90 }, { "Bell_Signpost_A", 12, -16, 180 },
		{ "Lantern_Stone", -14, -10, 0 }, { "Lantern_Stone", 14, -10, 0 }, { "Crate_A", -24, -20, 0 }, { "Crate_C", -20, -26, 30 }, { "Pot_A", 24, -22, 0 }, { "Bell_Retain_Wall_Short", -30, 0, 90 },
		{ "Bell_Retain_Wall_Short", 30, 0, 90 }, { "Bell_Fence_Post", 30, -14, 0 } } },
	{ Id = "FallsCache", At = { Cache = "WaterfallAlcove", Yaw = 0, Off = { -110, -50 } }, Items = { -- the waterfall alcove cache (outside the road corridor)
		{ "Falls_Alcove", 0, 0, 0 }, { "Lantern_Stone", -14, -22, 0 }, { "Lantern_Stone", 14, -22, 0 }, { "Pot_A", -8, -28, 0 }, { "Pot_B", 8, -28, 0 }, { "Crate_B", -22, -18, 20 }, { "Crate_A", 22, -18, 0 },
		{ "Bell_Prayer_Flags_Short", 0, -34, 0 }, { "Bell_Signpost_B", 24, -30, 180 } } },
} :: { any }

-------------------------------------------------------------------------------------------------
-- Scatter rules. Spacing = jittered grid pitch, Base = chance per grid cell before the factors, Material = factor by terrain
-- material name, MaxSlope = rise/run (fades to 0 over the last 0.15), Clearing = how much the meadow bowls cut it (negative =
-- more), Pieces = weighted variants, Scale = { min, max }. Tall classes also keep clear of the pavilion lane.
-- Bank = the class also dresses a sunken lane's banks (Overworld.Lanes), Base and the factors times 1 + Bank at the bank foot and round the lane's tree trunks.
-------------------------------------------------------------------------------------------------

-- Order matters: trees go first so the understory can read the canopy (Under = chance factor beneath a crown, Gap = in a gap, Glade = in a
-- authored glade). Jitter = how far a candidate strays from its grid cell centre (1 = anywhere in the cell: no visible grid). Cluster = the
-- noise mask that groups trees into groves and leaves gaps (Lo..Hi smoothstep of the two-octave noise, Floor = chance left in a gap).
SliceDressing.Classes = { "Giant", "Tree", "Rock", "Cliff", "Outcrop", "Scree", "Deadwood", "Sapling", "Shrub", "Fern", "Flower", "Mushroom", "Reed", "Grass" }
-- Keep / exclusion table a class borrows (Keep has Tree, Shrub, Fern, Grass, Rock only): saplings keep clear like trees (their crown must not reach the road).
SliceDressing.KeepAs = { Giant = "Tree", Sapling = "Tree", Deadwood = "Rock", Cliff = "Rock", Outcrop = "Rock", Scree = "Shrub", Flower = "Grass", Mushroom = "Fern", Reed = "Fern" } :: { [string]: string }
SliceDressing.Scatter = {
	Giant = { Pieces = { { "Ancient_Giant_A", 0.5 }, { "Ancient_Giant_B", 0.5 } }, Scale = { 0.85, 1.15 }, Tall = true, MaxSlope = 0.55 },
	Tree = { Salt = 1, Spacing = 12, Base = 0.52, Jitter = 1, MaxSlope = 0.55, Clearing = 0.55, Tall = true, Scale = { 0.75, 1.4 }, Cluster = { Lo = 0.28, Hi = 0.46, Floor = 0.15 }, Roadside = 5, RoadMin = { 26, 1.38 }, Taper = { From = 40, To = 140, Ramp = 60, Min = 0.04 }, RoadPieces = { { "Canopy_Tree_A", 0.3 }, { "Canopy_Tree_C", 0.3 }, { "Canopy_Tree_D", 0.4 } },
			StandPieces = { { "Canopy_Tree_A", 0.6 }, { "Canopy_Tree_B", 0.2 }, { "Canopy_Tree_C", 0.2 } },
			FarBelt = 170, FarDensity = 0.22, -- beyond Half + Fade of the route, out to FarBelt studs more, at FarDensity of the chance: _Far variants only (they are > FarSwitch from every road)
		Pieces = { { "Canopy_Tree_A", 0.26 }, { "Canopy_Tree_B", 0.14 }, { "Canopy_Tree_C", 0.18 }, { "Canopy_Tree_D", 0.14 }, { "Conifer_Tall", 0.055 }, { "Old_Gnarled_Tree", 0.14 } }, Material = { LeafyGrass = 1, Moss = 1, Grass = 0.9, Ground = 0.5, Mud = 0.3, Rock = 0.1 } },
	Rock = { Salt = 5, Spacing = 40, Base = 0.55, Bank = 2, Jitter = 1, MaxSlope = 1.6, MinSlope = 0.1, Clearing = 0.9, Tall = true, Scale = { 0.7, 1.2 },
		Pieces = { { "Boulder_Granite_A", 0.3 }, { "Boulder_Granite_B", 0.25 }, { "Boulder_Granite_C", 0.15 }, { "Boulder_Granite_D", 0.15 }, { "Boulder_Granite_Split", 0.15 } }, Material = { Rock = 1, Ground = 0.5, Mud = 0.2, LeafyGrass = 0.3, Moss = 0.3, Grass = 0.25 } },
	Cliff = { Salt = 6, Spacing = 60, Base = 0.5, Jitter = 1, MaxSlope = 2.4, MinSlope = 0.5, Clearing = 0.9, Tall = true, Scale = { 0.8, 1.3 }, FaceDownhill = true,
		Pieces = { { "Cliff_Face_A", 1 }, { "Cliff_Face_B", 1 }, { "Cliff_Face_C", 1 } }, Material = { Rock = 1, Ground = 0.4, LeafyGrass = 0.2, Moss = 0.2, Grass = 0.2, Mud = 0.1 } },
	Outcrop = { Salt = 8, Spacing = 70, Base = 0.5, Bank = 1, Jitter = 1, MaxSlope = 1.6, MinSlope = 0.12, Clearing = 0.9, Scale = { 0.8, 1.3 },
		Pieces = { { "Outcrop_Mossy", 1 } }, Material = { Rock = 1, Ground = 0.5, LeafyGrass = 0.15, Moss = 0.15, Grass = 0.1 } },
	Scree = { Salt = 9, Spacing = 50, Base = 0.5, Jitter = 1, MaxSlope = 1.0, MinSlope = 0.15, Clearing = 0.9, Scale = { 0.8, 1.3 },
		Pieces = { { "Scree_Patch_A", 1 }, { "Scree_Patch_B", 1 } }, Material = { Rock = 1, Ground = 0.6, Mud = 0.1 } },
	Deadwood = { Salt = 11, Spacing = 30, Base = 0.3, Bank = 10, Jitter = 1, MaxSlope = 0.6, Clearing = 0.5, Tall = true, Under = 1.8, Gap = 0.5, Glade = 0.6, Scale = { 0.8, 1.2 },
		BankPieces = { { "Fallen_Log_B", 0.35 }, { "Tree_Stump_A", 0.15 }, { "Exposed_Roots_A", 0.25 }, { "Exposed_Roots_B", 0.25 } },
		Pieces = { { "Fallen_Log_A", 0.22 }, { "Fallen_Log_B", 0.2 }, { "Tree_Stump_A", 0.15 }, { "Tree_Stump_B", 0.15 }, { "Dead_Standing_Trunk", 0.06 }, { "Exposed_Roots_A", 0.11 }, { "Exposed_Roots_B", 0.11 } },
		Material = { LeafyGrass = 1, Moss = 1, Grass = 0.6, Ground = 0.6, Mud = 0.5 } },
	Sapling = { Salt = 12, Spacing = 24, Base = 0.07, Bank = 2, Jitter = 1, MaxSlope = 0.6, Clearing = 0.6, Under = 0.5, Gap = 1.5, Glade = 2, Scale = { 0.8, 1.3 },
		Pieces = { { "Sapling_Tree", 1 } }, Material = { LeafyGrass = 1, Moss = 1, Grass = 0.8, Ground = 0.4, Mud = 0.3 } },
	Shrub = { Salt = 2, Spacing = 16, Base = 0.26, Jitter = 1, MaxSlope = 0.7, Clearing = 0.5, Under = 1.3, Gap = 0.9, Glade = 1.8, Scale = { 0.8, 1.4 },
		Pieces = { { "Understory_Shrub", 0.25 }, { "Understory_Shrub_Small", 0.25 }, { "Shrub_Hazel", 0.3 }, { "Shrub_Thicket", 0.15 }, { "Shrub_Berry", 0.05 } }, Material = { LeafyGrass = 1, Moss = 1, Grass = 0.7, Ground = 0.45, Mud = 0.4, Rock = 0.12 } },
	Fern = { Salt = 3, Spacing = 15, Base = 0.17, Bank = 12, Jitter = 1, MaxSlope = 0.8, Clearing = 0.3, Under = 1.0, Gap = 0.7, Glade = 1.6, Scale = { 0.8, 1.5 },
		BankPieces = { { "Fern_Clump", 0.4 }, { "Fern_Bracken", 0.6 } },
		Pieces = { { "Fern_Clump", 0.4 }, { "Fern_Bracken", 0.3 }, { "Fern_Sword", 0.3 } }, Material = { Mud = 1, LeafyGrass = 0.85, Moss = 0.85, Grass = 0.45, Ground = 0.25 } },
	Flower = { Salt = 13, Spacing = 14, Base = 0.05, Jitter = 1, MaxSlope = 0.5, Clearing = -0.3, Under = 0.1, Gap = 1.0, Glade = 2.4, Scale = { 0.9, 1.5 },
		Pieces = { { "Flowers_Daisy", 0.5 }, { "Flowers_Foxglove", 0.5 } }, Material = { Grass = 1, LeafyGrass = 0.8, Moss = 0.8, Ground = 0.2 } },
	Mushroom = { Salt = 14, Spacing = 28, Base = 0.14, Bank = 2, Jitter = 1, MaxSlope = 0.7, Clearing = 0.5, Under = 1.8, Gap = 0.35, Glade = 0.5, Scale = { 0.9, 1.4 },
		Pieces = { { "Mushroom_Cluster", 1 } }, Material = { Mud = 1, LeafyGrass = 0.8, Moss = 0.8, Ground = 0.5, Grass = 0.3 } },
	Reed = { Salt = 15, Spacing = 16, Base = 0.3, Jitter = 1, MaxSlope = 0.5, Clearing = 0, Under = 1, Gap = 1, Glade = 1, Scale = { 0.9, 1.4 },
		Pieces = { { "Reed_Clump_A", 0.5 }, { "Reed_Clump_B", 0.5 } }, Material = { Mud = 1 } },
	Grass = { Salt = 4, Spacing = 11, Base = 0.33, Bank = -0.75, Jitter = 1, MaxSlope = 0.6, Clearing = -0.6, Under = 0.15, Gap = 1.25, Glade = 1.5, Scale = { 0.9, 1.7 }, NearScale = { Dist = 32, Scale = { 0.5, 0.9 } },
		Pieces = { { "Grass_Clump", 0.4 }, { "Grass_Tall", 0.2 }, { "Grass_Lush", 0.25 }, { "Grass_Seed", 0.15 } }, Material = { Grass = 1, LeafyGrass = 0.65, Moss = 0.65, Ground = 0.2, Mud = 0.2 } },
}
SliceDressing.CrownSpacing = 0.25 -- two crowns keep this fraction of their summed radii apart (they may overlap: that is a canopy)
SliceDressing.CrownFrac = 0.8 -- the drawn leaf mass is this fraction of a tree's footprint (Leaves_Mass); coverage is measured with it
SliceDressing.RoadClearance = 14 -- a crown that overhangs a road has its underside at least this high (fault A); VoxelLift is the written surface above heightAt
SliceDressing.VoxelLift = 2

local giantRule = SliceDressing.Scatter.Giant
for _, entry in giantRule.Pieces do
	-- Upload contract. The importer supplies the actual sub-mesh centres.
	(SliceDressing.Pieces :: any)[entry[1]] = {
		Giant = true, Size = { 120, 250, 120 }, Radius = 60, Crown = 60, Under = 0.5, RootReach = 55, Trunk = 44, Sink = 0,
		Occ = { { 22, 0, 250 }, { 60, 125, 250 } }, Subs = { { Name = "Trunk" }, { Name = "Limbs" }, { Name = "Crown" }, { Name = "Roots" }, { Name = "MossHang" } },
		MeshParts = 5, PlaceholderParts = 0, Tris = 0, TrisLod = 0,
	}
end

local startShadows: any = {
	Shrub = false, Fern = false, Flower = false, Mushroom = false, Reed = false, Grass = false,
	Sapling = false, Deadwood = false, Scree = false, Rock = 8, Tree = true, Giant = true,
	Roots = false, MossHang = false,
}
SliceDressing.StartShadows = startShadows

-- Authored glades: open clearings in the canopy (no tree centre inside R), understory boosted. Arc = studs along the route, Off = sideways
-- (+ right walking glade -> terrace). Position is route-relative, so it follows the road, never a baked Y.
SliceDressing.Glades = {
	{ Id = "MossGap", Arc = 170, Off = 62, R = 32 }, { Id = "FernHollow", Arc = 345, Off = -58, R = 36 },
	{ Id = "StoneRise", Arc = 700, Off = 62, R = 34 }, { Id = "LightShaft", Arc = 520, Off = 66, R = 30 },
}

-- Sun gaps (round 3, st8c): a strip of open sky over the view from eye (X, Z) along (DX, DZ), From..To studs ahead. No planted tree's crown
-- reaches within Half of the strip: a tree beside it is planted smaller (never below its rule's least scale), else not at all. Sun reaches the road ahead and lights the mist (eye C is bright because its road is sunlit; A and B were 95-100% dark).
SliceDressing.SunGaps = {
	{ Id = "GapA", X = -3136, Z = -2234, DX = -110, DZ = -51, From = 30, To = 100, Half = 8 },
	{ Id = "GapB", X = -3271, Z = -2316, DX = 1, DZ = -137, From = 30, To = 80, Half = 8 },
} :: { any }
-- The forest-look eyes A, B, C (work/forest_v): no tree's flared base (about 0.2 of its footprint width; Trunk is only the bole) within 12 studs.
SliceDressing.LookEyes = { { -3136, -2234 }, { -3271, -2316 }, { -2651, -1650 } }

-- Lines of sight kept free of anything that would block them: a placement is refused when its top stands above the ray (minus Margin)
-- where it crosses a crown's reach of the line. From = world XZ, FromSpawn = an altar spawn, or FromNear = the route point nearest a hero; To = hero id (its top).
SliceDressing.Sights = {
	{ Id = "TowerFromGlade", From = { X = -2203, Z = -1415 }, To = "TowerMid", Margin = 2 },
	{ Id = "PavilionFromTower", FromNear = "TowerMid", To = "Pavilion", Margin = 2 },
	{ Id = "TowerFromSpawn", FromSpawn = "Altar_MonasteryGate", To = "TowerMid", Margin = 2 },
}

-- Sight cones (fault C, lane D6): a widening cone (Pad studs plus Deg degrees of half-angle) from each listed capture eye to a hero's top, kept clear of
-- anything that would hide the part of the hero above LowFrac of its height: a piece (trunk, canopy bounding circle, or bounding circle) that reaches the cone and
-- overlaps the band of rays from LowFrac to the top is refused. Beyond the hero (up to Beyond studs, same cone) nothing may rise within SkyMargin degrees of the hero's
-- top as seen from the eye, so the hero stands above the far tree line.
SliceDressing.Cones = {
	{ Id = "TowerCone", Captures = { "01_glade_arrival", "07_tower_from_glade" }, To = "TowerMid", Deg = 4, Pad = 6, LowFrac = 0.03, SkyMargin = 1.5, Beyond = 700 },
} :: { any }

-- Canopy stands (mac-29): a ring Inner..Outer studs round a capture eye where the tree chance is multiplied by 1 + Boost (the Taper does not thin it, and StandPieces
-- favours the cheap Canopy_Tree_A, MinScale = the smallest crown scale: the same tris cover more sky), so crowns rise above the eye in the 40-60 degree band. Every keep, sight and the tower cone still apply: stands only fill what they leave free.
SliceDressing.Stands = {
	{ Id = "GladeStand", Eyes = { "01_glade_arrival", "07_tower_from_glade" }, Inner = 18, Outer = 85, Boost = 3, MinScale = 1.38 },
	{ Id = "LaneStand", Eyes = { "04_broken_tower", "05_pavilion_lane", "06_terrace_stair" }, Inner = 18, Outer = 85, Boost = 3, MinScale = 1.38 },
} :: { any }
-- A sunken lane (Overworld.Lanes) runs through woodland: a stand along its painted stretch out to Reach studs off the road, banks and behind.
SliceDressing.LaneWood = { Reach = 80, Boost = 3, MinScale = 0 } -- MinScale 0: the rule's own size spread (the road band already plants big crowns over the path)

-- Forest floor round the glade altar (fault D): ferns, grass and a few small rocks in the ring Inner..Outer (the pad is 22 radius and stays
-- clear; arrival and altar keeps are skipped here, every other exclusion stays). Spacing = the jittered cell, Chance = per cell.
SliceDressing.Floor = { Altar = "Altar_MonasteryGate", Inner = 24, Outer = 34, Spacing = 3.4, Chance = 1, Rocks = 4, RockChance = 0.25, RockPiece = "Boulder_Granite_B", RockScale = { 0.22, 0.4 },
	Flower = 0.12, Fern = 0.4, Grass = 0.7 }

-------------------------------------------------------------------------------------------------
-- Registered-asset swap table: piece name -> { Registry = "<assets/ file>", Id = <mesh asset number>, Path = "<ServerStorage path>", Part = <MeshPart
-- name to keep, else the whole model> }, or nil = placeholder. Every Id is copied from its Registry file (test_slice_dressing greps it);
-- SliceDressingService clones the model at Path and fits it to the piece (fit = largest scale that stays inside Size). Fits per
-- workers/19a-registry-fit.md. Left nil on purpose: Bell_Timber_Gate (the only registered gate art, AsuraBambooGateArt, is a lobby plaque
-- and not a 19 stud gate), shrubs and ferns (the bamboo tuft is grass), Boulder A/C, trees, pavilion, tower, stair, wall, stepping stones.
-------------------------------------------------------------------------------------------------
SliceDressing.Assets = {
	Bell_Lantern_Post = { Registry = "assets/PHASE5_UPLOADED.json", Id = 105652153407631, Path = "AsuraAssets/AsuraBrassLantern" },
	Boulder_Granite_B = { Registry = "assets/PHASE5_UPLOADED.json", Id = 106842288070597, Path = "AsuraAssets/AsuraStone" },
	Grass_Clump = { Registry = "assets/LIVING_BAMBOO_UPLOADED.json", Id = 81752398968484, Path = "AsuraLivingBamboo", Part = "Ground_GrassTuft" },
} :: { [string]: { Registry: string, Id: number, Path: string, Part: string? } }

-- Slice kit registry by name: { [piece] = { [piece .. "__" .. sub] = { MeshId, ColorMap, NormalMap, RoughnessMap, MetalnessMap, center = { x, y, z }? } } },
-- the "pieces" table of assets/SLICE_KIT_UPLOADED.json. It reaches runtime as the generated module src/shared/SliceKitRegistry.luau
-- (a sibling of this file; see WIRING FOR LEAD in workers/12g). Absent module = empty registry = every piece stays a placeholder.
SliceDressing.Registry = {} :: any
-- Documented fallback: each generated module is pcall-required and merged by piece name (disjoint names; the first module wins a clash). Absent modules = those pieces stay placeholders.
-- Slice kit, the Bellwood near pieces (trees C/D, conifer, shrubs, stairs, walls...), the <Piece>_Far low-tri trees and the hero set all dress pieces already in Pieces/KIT under the same names.
SliceDressing.RegistryModules = { "SliceKitRegistry", "BellwoodKitRegistry", "BellwoodFarKitRegistry", "HeroKitRegistry", "VesperholdKitRegistry", "RoutesKitRegistry", "BellwoodExtKitRegistry" }
for _, moduleName in SliceDressing.RegistryModules do
	local ok, reg = pcall(function() return require((script :: any).Parent[moduleName]) end)
	if ok and type(reg) == "table" then
		for piece, subs in reg do
			if SliceDressing.Registry[piece] == nil then
				SliceDressing.Registry[piece] = subs
			end
		end
	end
end

-- Precise collision (win-132 Play check, qasr-melh-courts-plan.md): registry keys (Piece__Sub, from any registry module, the biome
-- ones included) for sub-meshes players walk down into. A template keeps its upload's Default collision, whose hulls lid part of the
-- Qasr cistern's pool at rim height; SliceDressingService.Template cooks these keys with PreciseConvexDecomposition, once per server.
-- The Gate Terrace arch (win-134): each masonry mesh spans both piers, so Default hulls would bar the passage.
SliceDressing.PreciseCollision = { Qasr_Cistern_Court__Body = true, Frost_Gate_Arch__Base = true, Frost_Gate_Arch__Walls = true,
	Frost_Gate_Arch__Crown = true } :: { [string]: boolean }

-------------------------------------------------------------------------------------------------
-- Keep: minimum distance of a placement's centre from each constraint, by class { Tree, Shrub, Fern, Grass, Rock }.
-------------------------------------------------------------------------------------------------

local function keep(t: number, s: number, f: number, g: number, r: number): any
	return { Tree = t, Shrub = s, Fern = f, Grass = g, Rock = r }
end

SliceDressing.Keep = {
	Road = keep(12, 11, 9.5, 8.5, 13), -- from any road centreline (Road.Half is 8); a tree trunk 4 studs off the road lets its crown overhang it
	Altar = keep(32, 30, 26, 25, 32), -- the pad is 22 radius
	Arrival = keep(14, 14, 12, 12, 14), -- altar Spawn and Exit points
	Ring = keep(48, 44, 40, 38, 48), -- PvP ring pad is 34 radius
	ReturnGate = keep(30, 24, 20, 18, 30),
	Shelter = keep(14, 7, 4, 3, 8), -- added to the shelter's half diagonal
	SpanEnd = keep(36, 30, 24, 20, 36), -- bridge / ramp / lift / portal ends
	Hero = keep(8, 5, 3, 2, 4), -- added to the hero's radius * scale
	Eye = keep(14, 6, 6, 8, 14), -- every review-capture eye (mac-29): no trunk / tall piece within 14 (capture 03 sat 3.8 studs off a trunk), no plant card filling the lens
	-- Encounter homes: fractions of the foe's LeashRange (WorldDefinitions). Tall pieces keep half the leash clear (sight and
	-- camera), low plants only the fighting ground; nothing collides, so the chase space itself stays open.
	Leash = { Tree = 0.5, Rock = 0.5, Shrub = 0.22, Fern = 0.16, Grass = 0.12 },
}
SliceDressing.MobLeash = { CorruptWanderingMonk = 90, CursedSwordsman = 110, HollowBellWarden = 70, GraveRobberCaptain = 60, GraveRobberDigger = 60, TollCaptain = 60, SaltRoadBandit = 60, DeserterQuartermaster = 45, StairDeserter = 45, SparringPhantom = 24 } :: { [string]: number }

-- Review captures (Studio, player height). From = world XZ or an Arc (+ Off); To = a hero id or world XZ; Eye above ground.
SliceDressing.Eye = 5
-- The first Len studs of each capture's view direction stay open (mac-29): any piece whose occluder reaches within Pad studs of that run must have its underside
-- at least Clear studs above the eye, so a crown may overhang from above eye + Clear but nothing stands in the first frames of the view.
SliceDressing.EyeView = { Len = 10, Pad = 2, Clear = 10 }
SliceDressing.Captures = ({
	{ Id = "01_glade_arrival", Note = "Altar spawn looking down the road to the glade gate: ground materials, canopy wall, lanterns", From = { X = -2203, Z = -1415 }, ToHero = "GateGlade", ToDy = 8 },
	{ Id = "02_road_lanterns", Note = "Mid-glade road looking along it: lantern posts, canopy gap at player height", FromArc = 215, ToArc = 330, ToDy = 7 },
	{ Id = "03_understory", Note = "Road edge looking into the forest: shrubs, ferns, grass, trunks", FromArc = 675, FromOff = 15, ToArc = 675, ToOff = 55, ToDy = 2 },
	{ Id = "04_broken_tower", Note = "Approach to the mid-route broken tower", FromArc = 420, ToHero = "TowerMid", ToDy = 12 },
	{ Id = "05_pavilion_lane", Note = "Late approach: the pavilion above the tree line through the cleared lane", FromArc = 770, ToHero = "Pavilion", ToDy = 55 },
	{ Id = "06_terrace_stair", Note = "Altar plateau looking down the terrace stair and walls at the pavilion court", From = { X = -3000, Z = -1983 }, ToHero = "Pavilion", ToDy = 30 },
	{ Id = "07_tower_from_glade", Note = "Glade arrival at player height: the broken bell tower above the trees along its cleared sightline (fault C)", From = { X = -2203, Z = -1415 }, ToHero = "TowerMid", ToFrac = 0.9 },
} :: any) :: { any }

-------------------------------------------------------------------------------------------------
-- Deterministic hash (xorshift32 over integer cell coordinates; bit32 is exact, no random state)
-------------------------------------------------------------------------------------------------

local TWO32 = 4294967296

-- 32-bit multiply exact in doubles (a is split so no product passes 2^48).
local function mul32(a: number, b: number): number
	return ((bit32.rshift(a, 16) * b % 65536) * 65536 + (a % 65536) * b) % TWO32
end

local function hash(a: number, b: number, salt: number): number
	local x = bit32.bxor((a * 73856093) % TWO32, (b * 19349663) % TWO32, (salt * 83492791) % TWO32)
	x = mul32(bit32.bxor(x, bit32.rshift(x, 16)), 0x85ebca6b) -- murmur3 fmix32: nonlinear, so salts give independent draws
	x = mul32(bit32.bxor(x, bit32.rshift(x, 13)), 0xc2b2ae35)
	return bit32.bxor(x, bit32.rshift(x, 16))
end

local function rand(a: number, b: number, salt: number): number
	return hash(a, b, salt) / TWO32
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local START_FADE = 180
function SliceDressing.startDensity(distance: number, inner: number): number
	return inner + (1 - inner) * smooth(0.5 + (distance - SliceDressing.StartRadius) / START_FADE)
end

-------------------------------------------------------------------------------------------------
-- Route
-------------------------------------------------------------------------------------------------

local route: any = nil

-- { Points = { { x, z, y } }, Arc = { number }, Length } of the main road between Route.From and Route.To.
function SliceDressing.route(): any
	if route then
		return route
	end
	local pts: any = nil
	for _, r in Overworld.terrainData().Roads do
		if r.A == SliceDressing.Route.From and r.B == SliceDressing.Route.To then
			pts = r.Points
		end
	end
	assert(pts, "SliceDressing: no road " .. SliceDressing.Route.From .. " > " .. SliceDressing.Route.To)
	local arc = { 0 }
	for k = 2, #pts do
		arc[k] = arc[k - 1] + math.sqrt((pts[k][1] - pts[k - 1][1]) ^ 2 + (pts[k][2] - pts[k - 1][2]) ^ 2)
	end
	route = { Points = pts, Arc = arc, Length = arc[#pts] }
	return route
end

-- World x, z and unit tangent (tx, tz) at arc length s along the route.
function SliceDressing.pointAt(s: number): (number, number, number, number)
	local R: any = SliceDressing.route()
	local pts, arc = R.Points, R.Arc
	s = math.clamp(s, 0, R.Length)
	local k = 2
	while k < #pts and arc[k] < s do
		k += 1
	end
	local p, q = pts[k - 1], pts[k]
	local t = (s - arc[k - 1]) / math.max(arc[k] - arc[k - 1], 1e-6)
	local dx, dz = q[1] - p[1], q[2] - p[2]
	local l = math.sqrt(dx * dx + dz * dz)
	return p[1] + dx * t, p[2] + dz * t, dx / l, dz / l
end

local function segDist(x0: number, z0: number, x1: number, z1: number, x: number, z: number): number
	local dx, dz = x1 - x0, z1 - z0
	local t = math.clamp(((x - x0) * dx + (z - z0) * dz) / math.max(dx * dx + dz * dz, 1e-9), 0, 1)
	return math.sqrt((x - x0 - dx * t) ^ 2 + (z - z0 - dz * t) ^ 2)
end
SliceDressing.segDist = segDist

-------------------------------------------------------------------------------------------------
-- Builder
-------------------------------------------------------------------------------------------------

-- World X, Z of a review capture's eye (From, or FromArc + FromOff along the route).
local function captureEye(c: any): (number, number)
	if c.FromArc then
		local px, pz, tx, tz = SliceDressing.pointAt(c.FromArc)
		local off = c.FromOff or 0
		return px - tz * off, pz + tx * off
	end
	return c.From.X, c.From.Z
end

function SliceDressing.cellOf(x: number, z: number): string
	local F = Overworld.Frame
	return math.floor((x - F.MinX) / SliceDressing.Cell) .. "," .. math.floor((z - F.MinZ) / SliceDressing.Cell)
end

local function worldDist(x0: number, z0: number, x1: number, z1: number): number
	return math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
end

-- Scatter discs { X, Z, R }: the corridor's altar clearings plus every landmark Grove (LandmarkLayout), so a landmark off the
-- route still stands in forest (mac-87).
local function discs(): { { X: number, Z: number, R: number } }
	local out = {}
	for _, d in (SliceDressing.Corridor :: any).Discs do
		local a = Overworld.Altars[d.Altar].Placement
		table.insert(out, { X = a.X, Z = a.Z, R = d.R })
	end
	for _, lm in Landmarks.Landmarks do
		if lm.Grove then table.insert(out, { X = lm.Origin.X, Z = lm.Origin.Z, R = lm.Grove.R }) end
	end
	return out
end

-- Inside a landmark's sunken basin plus its rim cliffs and a 6-stud margin: Layout's yaw-rotated ellipse, grown by Thick + 6.
function SliceDressing.inBasinExclusion(lm: any, x: number, z: number): boolean
	return Landmarks.basinEllipse(lm, x, z, lm.Basin.Thick + 6) < 1
end

local function inBoreApron(lm: any, x: number, z: number): boolean
	local basin = lm.Basin
	local apron = basin.Apron
	if apron == nil then return false end
	local dx, dz = x - lm.Origin.X, z - lm.Origin.Z
	local fx, fz = Landmarks.front(lm)
	local back = -dx * fx - dz * fz
	return back >= apron.Back and back <= basin.Back - basin.Depth / 2
		and math.abs(dx * fz - dz * fx) < apron.HalfWidth
end

-- The circular exclusions (everything but roads, lanes; a basin is an ellipse entry): { X, Z, Keep = class table or per-class radii }.
local function circles(heroes: { any }): { any }
	local K: any = SliceDressing.Keep
	local list: { any } = {}
	local function add(x: number, z: number, k: any, altar: boolean?)
		table.insert(list, { X = x, Z = z, Keep = k, Altar = altar == true })
	end
	for _, a in Overworld.Altars do
		add(a.Placement.X, a.Placement.Z, K.Altar, true) -- Altar = the forest floor ring may stand inside this one (Floor)
		add(a.Spawn.X, a.Spawn.Z, K.Arrival)
		add(a.Exit.X, a.Exit.Z, K.Arrival)
	end
	for _, r in Overworld.Rings do
		add(r.X, r.Z, K.Ring)
	end
	for _, cap: any in SliceDressing.Captures do
		local fx, fz = captureEye(cap)
		add(fx, fz, K.Eye)
	end
	local rg = Overworld.Blockout.ReturnGate
	add(rg.X, rg.Z, K.ReturnGate)
	for _, s in Overworld.Blockout.Shelters do
		local half = 0.5 * math.sqrt(s.W ^ 2 + s.D ^ 2)
		local k = {}
		for cls, pad in K.Shelter do
			k[cls] = half + pad
		end
		add(s.X, s.Z, k)
	end
	for _, b in Overworld.Blockout.Bridges do
		add(b.A.X, b.A.Z, K.SpanEnd); add(b.B.X, b.B.Z, K.SpanEnd)
	end
	for _, b in Overworld.Blockout.Ramps do
		add(b.A.X, b.A.Z, K.SpanEnd); add(b.B.X, b.B.Z, K.SpanEnd)
	end
	for _, b in Overworld.Blockout.Lifts do
		add(b.A.X, b.A.Z, K.SpanEnd); add(b.B.X, b.B.Z, K.SpanEnd)
	end
	for _, p in Overworld.Blockout.Portals do
		add(p.X, p.Z, K.SpanEnd)
	end
	local function home(x: number, z: number, mob: string)
		local leash = SliceDressing.MobLeash[mob]
		assert(leash, "SliceDressing.MobLeash lacks " .. mob)
		local k = {}
		for cls, f in K.Leash do
			k[cls] = f * leash
		end
		add(x, z, k)
	end
	for _, s in Overworld.EncounterSpots do
		home(s.Placement.X, s.Placement.Z, s.Mob)
	end
	for _, m in Overworld.Minibosses do
		home(m.Placement.X, m.Placement.Z, m.Id)
		for _, crew in m.Crew or {} do -- a guard's crew (the grave-robber diggers) fights on the same cleared ground
			home(crew.Placement.X, crew.Placement.Z, crew.Mob)
		end
	end
	home(Overworld.Training.Placement.X, Overworld.Training.Placement.Z, "SparringPhantom")
	-- Landmark groves: nothing tall on the landmark (ferns and grass hug its base), and the road-to-mouth lane open (circles LaneHalf + 4
	-- across, 8 apart, cover a band LaneHalf wide).
	for _, lm in Landmarks.Landmarks do
		local g = lm.Grove
		if g then
			local o, fx, fz = lm.Origin, Landmarks.front(lm)
			add(o.X, o.Z, keep(g.Clear, g.Clear - 8, g.Clear - 12, g.Clear - 12, g.Clear))
			local r = g.LaneHalf + 4
			for along = 55, g.LaneTo, 8 do
				add(o.X + fx * along, o.Z + fz * along, keep(r, 10, 6, 4, r))
			end
		end
		-- A sunken basin (mac-88): nothing over its bowl or rim cliffs (a heightAt placement would float there). A true ellipse
		-- (hostile() tests Basin with SliceDressing.inBasinExclusion), so an enlarged basin does not clear forest past its short rim.
		if lm.Basin then
			local c = Landmarks.basinCentre(lm)
			table.insert(list, { X = c.X, Z = c.Z, Keep = keep(0, 0, 0, 0, 0), Altar = false, Basin = lm })
		end
	end
	for _, h in heroes do
		local radius = SliceDressing.Pieces[h.Piece].Radius * h.Scale
		local k = {}
		for cls, pad in K.Hero do
			k[cls] = radius + pad
		end
		add(h.X, h.Z, k)
	end
	return list
end

local function hostile(x: number, z: number, class: string, list: { any }, roadSegs: { any }, lanes: { any }, tall: boolean): boolean
	local K: any = SliceDressing.Keep
	local cls = (SliceDressing.KeepAs :: any)[class] or class
	for _, c in list do
		if c.Basin then
			if SliceDressing.inBasinExclusion(c.Basin, x, z) or inBoreApron(c.Basin, x, z) then return true end
		elseif worldDist(x, z, c.X, c.Z) < c.Keep[cls] then
			return true
		end
	end
	local road = K.Road[cls]
	for _, s in roadSegs do
		if segDist(s[1], s[2], s[3], s[4], x, z) < road then
			return true
		end
	end
	if tall then
		for _, s in lanes do
			if segDist(s[1], s[2], s[3], s[4], x, z) < (s[5] or SliceDressing.Lane.HalfWidth) then
				return true
			end
		end
	end
	return false
end

local function clearingFactor(x: number, z: number): number
	local c = 0
	for _, cl in Overworld.TerrainDef.Clearings do
		local d = worldDist(x, z, cl.X, cl.Z)
		c = math.max(c, 1 - smooth((d - 0.4 * cl.R) / (0.6 * cl.R)))
	end
	return c
end

-- Two-octave value noise in 0..1: the grove / gap mask that keeps the canopy from reading as a grid.
local function valueNoise(x: number, z: number, size: number, salt: number): number
	local fx, fz = x / size, z / size
	local ix, iz = math.floor(fx), math.floor(fz)
	local tx, tz = smooth(fx - ix), smooth(fz - iz)
	local a, b = rand(ix, iz, salt), rand(ix + 1, iz, salt)
	local c, d = rand(ix, iz + 1, salt), rand(ix + 1, iz + 1, salt)
	return (a + (b - a) * tx) + ((c + (d - c) * tx) - (a + (b - a) * tx)) * tz
end

function SliceDressing.cluster(x: number, z: number): number
	return 0.6 * valueNoise(x, z, 150, 901) + 0.4 * valueNoise(x, z, 55, 902)
end

-- Height of a placed piece above its foot (the top of the mesh; the Sink is buried).
local function heightOf(piece: any, scale: number): number
	return (piece.Size[2] - piece.Sink) * scale
end

-- A placement at (x, z) with its foot at groundY, top = groundY + height, blocks a sight when it stands within `reach` of the line and its
-- top rises above the ray (less Margin) where the line first meets its reach. Pure: only heights and radii.
local function blocks(s: any, x: number, z: number, groundY: number, height: number, reach: number): boolean
	local dx, dz = s.X1 - s.X0, s.Z1 - s.Z0
	local raw = ((x - s.X0) * dx + (z - s.Z0) * dz) / (s.Len * s.Len)
	if raw >= 1 then
		return false -- beyond the target
	end
	local t = math.clamp(raw, 0, 1)
	if worldDist(x, z, s.X0 + dx * t, s.Z0 + dz * t) >= reach then
		return false
	end
	local tNear = math.max(0, t - reach / s.Len)
	return groundY + height > s.Y0 + (s.Y1 - s.Y0) * tNear - s.Margin
end

-- Line of sight along sight `s` ({ X0, Z0, Y0, X1, Z1, Y1, Len, Margin }): { Clear, TerrainAt, Blockers }. Terrain blocks where heightAt + VoxelLift
-- stands above the ray; Blockers lists the placement ids (not the target) whose tops cross it. Exported for the test.
function SliceDressing.lineOfSight(s: any, placements: { any }): any
	local terrainAt: number? = nil
	local step = 3
	for d = 0, s.Len - 20, step do
		local t = d / s.Len
		local x, z = s.X0 + (s.X1 - s.X0) * t, s.Z0 + (s.Z1 - s.Z0) * t
		if Overworld.heightAt(x, z) + SliceDressing.VoxelLift > s.Y0 + (s.Y1 - s.Y0) * t then
			terrainAt = d
			break
		end
	end
	local blockers: { string } = {}
	for _, pl in placements do
		if pl.Id ~= s.To and pl.Id ~= s.Id then
			local piece = SliceDressing.Pieces[pl.Piece]
			if blocks(s, pl.X, pl.Z, pl.Y, heightOf(piece, pl.Scale), piece.Radius * pl.Scale) then
				table.insert(blockers, pl.Id)
			end
		end
	end
	return { Clear = terrainAt == nil and #blockers == 0, TerrainAt = terrainAt, Blockers = blockers }
end

local built: any = nil

-- Pacing (perf-lag, 8 Dec 2026). SliceDressingService calls build() inside the server's startup: Map_Overworld already exists, so
-- its task.spawn runs straight into the build. The build never yielded, so it was one long server frame (1.4 s of the boot on a
-- quiet PC). Under load, Studio's script timeout killed it and the startup with it (outputs/perf/2026-12/runs/2p-studio-2026-12-08-item5.md).
-- Now build() pauses for a frame each time Budget seconds of work have passed. The pauses sit between grid points and placements,
-- so they change nothing the build computes. Pause is nil where there is no task library (plain Luau and the Lune suites), and
-- the build then runs straight through. Tests swap Clock and Pause.
local taskLib: any = task
SliceDressing.Pacing = {
	Budget = 0.005,
	Clock = os.clock,
	Pause = if type(taskLib) == "table" and type(taskLib.wait) == "function" then function() taskLib.wait() end else nil,
}

-- Placements for the whole slice: { Placements = { ... }, Counts = { [piece] = n }, ByClass, Cells = { [key] = { Placements, Needs } },
-- MeshParts, PlaceholderParts, Tris }. Pure and memoised (build(true) rebuilds); the same seed and terrain always give the same list.
function SliceDressing.build(fresh: boolean?, giantKit: any?): any
	if fresh and not giantKit then
		built = nil -- the test rebuilds from scratch to prove determinism
	end
	if built and not giantKit then
		return built
	end
	local pacing: any = SliceDressing.Pacing
	local pause, clock, budget = pacing.Pause, pacing.Clock, pacing.Budget
	local sliceStart = clock()
	local function step()
		if pause and clock() - sliceStart >= budget then
			pause()
			sliceStart = clock()
		end
	end
	local P: any = SliceDressing.Pieces
	local R: any = SliceDressing.route()
	local placements: { any } = {}
	local heroes: { any } = {}

	-- Hero: resolve Arc into world X, Z, Yaw; ground at Foot.
	for _, spec in SliceDressing.Hero do
		step()
		local piece = P[spec.Piece]
		assert(piece, "SliceDressing.Hero: unknown piece " .. tostring(spec.Piece))
		local x, z, yaw = spec.X, spec.Z, spec.Yaw
		if spec.Arc then
			local px, pz, tx, tz = SliceDressing.pointAt(spec.Arc)
			x, z = px - tz * spec.Off, pz + tx * spec.Off
			yaw = math.deg(math.atan2(tx, tz))
		end
		local scale = spec.Scale or 1
		local sink = spec.Sink or piece.Sink
		if spec.Route then
			local fall
			yaw, fall = Overworld.routeFace(spec.Route, x, z, piece.Size[1], piece.Size[3])
			sink += fall
		end
		local rad = math.rad(yaw)
		local fx, fz = if spec.Foot then spec.Foot[1] else 0, if spec.Foot then spec.Foot[2] else 0
		local gx, gz = x + fx * math.cos(rad) + fz * math.sin(rad), z - fx * math.sin(rad) + fz * math.cos(rad)
		local gy = Overworld.heightAt(gx, gz)
		if spec.Raise then -- smallest scale whose top is seen over the terrain from the arrival point
			local rz: any = spec.Raise
			local ex, ez = rz.From.X, rz.From.Z
			local ey = Overworld.heightAt(ex, ez) + SliceDressing.Eye
			local len = worldDist(ex, ez, x, z)
			while scale < rz.Max do
				local top = gy + heightOf(piece, scale)
				local clear = true
				for d = 0, len - 20, 3 do
					local t = d / len
					if ey + (top - ey) * t < Overworld.heightAt(ex + (x - ex) * t, ez + (z - ez) * t) + SliceDressing.VoxelLift + rz.Margin then
						clear = false
						break
					end
				end
				if clear then break end
				scale += 0.1
			end
		end
		local h = { Id = spec.Id, Piece = spec.Piece, Class = "Hero", Kind = "Hero", X = x, Z = z, GX = gx, GZ = gz, Y = gy,
			Yaw = yaw + (SliceDressing.ImportYaw[spec.Piece] or 0), Scale = scale, Sink = sink, Landmark = spec.Landmark == true, Cell = SliceDressing.cellOf(x, z) }
		table.insert(heroes, h)
		table.insert(placements, h)
	end
	local pavilion: any = nil
	for _, h in heroes do
		if h.Id == SliceDressing.Lane.To then pavilion = h end
	end

	-- Road segments (every road, so side roads and the alternate are kept clear too) and pavilion lanes.
	local C: any = SliceDressing.Corridor
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	local function grow(x: number, z: number, r: number)
		x0, x1, z0, z1 = math.min(x0, x - r), math.max(x1, x + r), math.min(z0, z - r), math.max(z1, z + r)
	end
	for _, p in R.Points do grow(p[1], p[2], C.Half + C.Fade) end
	for _, d in discs() do
		grow(d.X, d.Z, d.R + C.Fade)
	end
	local treeRule: any = (SliceDressing.Scatter :: any).Tree
	local beltExtra = if treeRule.FarBelt then treeRule.FarBelt + C.Fade else 0 -- the tree grid and the road list reach this far past the corridor box
	local roadSegs: { any } = {}
	local otherSegs, lanePoints = {}, {}
	local offBellwood, bellwood = {}, {}
	for _, ln in Overworld.terrainData().lanes do
		if ln.L.Road == "Altar_MonasteryGate>Altar_BellTerrace" or ln.L.Road == "Altar_BellTerrace>F2_HermitHut" then
			for _, point in ln.P do bellwood[point] = true end
		end
		for k = ln.k0, ln.k1 do
			if ln.cum[k + 1] >= ln.L.S0 and ln.cum[k] <= ln.L.S1 then lanePoints[ln.P[k]] = true end
		end
	end
	for _, road in Overworld.terrainData().Roads do
		for k = 2, #road.Points do
			local p, q = road.Points[k - 1], road.Points[k]
			if math.max(p[1], q[1]) > x0 - 20 - beltExtra and math.min(p[1], q[1]) < x1 + 20 + beltExtra and math.max(p[2], q[2]) > z0 - 20 - beltExtra and math.min(p[2], q[2]) < z1 + 20 + beltExtra then
				local seg = { p[1], p[2], q[1], q[2] }
				table.insert(roadSegs, seg)
				if not lanePoints[p] then table.insert(otherSegs, seg) end
				if not bellwood[p] then table.insert(offBellwood, seg) end
			end
		end
	end
	local lanes: { any } = {}
	if pavilion then
		for k = 1, #R.Points do
			local p = R.Points[k]
			if worldDist(p[1], p[2], pavilion.X, pavilion.Z) <= SliceDressing.Lane.Reach then
				table.insert(lanes, { p[1], p[2], pavilion.X, pavilion.Z })
			end
		end
	end
	for _, landmark in Landmarks.Landmarks do
		local route = landmark.Basin and landmark.Basin.Route
		if route then
			local lane = Landmarks.routeLane(Landmarks.route(landmark, Overworld.heightAt))
			lane[5] = route.Width / 2 + 5
			table.insert(lanes, lane)
		end
	end

	-- Sights (lines kept free) and authored glades, both resolved against the built heroes.
	local heroById: { [string]: any } = {}
	for _, h in heroes do heroById[h.Id] = h end
	local sights: { any } = {}
	for _, sp: any in SliceDressing.Sights do
		local target = heroById[sp.To]
		assert(target, "SliceDressing.Sights: unknown hero " .. tostring(sp.To))
		local fx, fz = 0, 0
		if sp.From then
			fx, fz = sp.From.X, sp.From.Z
		elseif sp.FromSpawn then
			fx, fz = Overworld.Altars[sp.FromSpawn].Spawn.X, Overworld.Altars[sp.FromSpawn].Spawn.Z
		else
			local near = heroById[sp.FromNear]
			assert(near, "SliceDressing.Sights: unknown hero " .. tostring(sp.FromNear))
			local best = math.huge
			for s = 0, R.Length, 10 do
				local px, pz = SliceDressing.pointAt(s)
				if worldDist(px, pz, near.X, near.Z) < best then
					best, fx, fz = worldDist(px, pz, near.X, near.Z), px, pz
				end
			end
		end
		table.insert(sights, { Id = sp.Id, To = sp.To, X0 = fx, Z0 = fz, Y0 = Overworld.heightAt(fx, fz) + SliceDressing.Eye, X1 = target.X, Z1 = target.Z,
			Y1 = target.Y + heightOf(P[target.Piece], target.Scale), Len = worldDist(fx, fz, target.X, target.Z), Margin = sp.Margin })
	end
	local sunGaps: { any } = {}
	for _, g: any in SliceDressing.SunGaps do
		local len = math.sqrt(g.DX * g.DX + g.DZ * g.DZ)
		local ux, uz = g.DX / len, g.DZ / len
		table.insert(sunGaps, { g.X + ux * g.From, g.Z + uz * g.From, g.X + ux * g.To, g.Z + uz * g.To, g.Half })
	end
	local glades: { any } = {}
	for _, g: any in SliceDressing.Glades do
		local px, pz, tx, tz = SliceDressing.pointAt(g.Arc)
		table.insert(glades, { Id = g.Id, X = px - tz * g.Off, Z = pz + tx * g.Off, R = g.R })
	end
	-- Sight cones, one per distinct eye (captures 01 and 07 share one): the ray band from LowFrac of the target's height to its top, and the skyline beyond it.
	local cones: { any } = {}
	for _, cs: any in SliceDressing.Cones do
		local target = heroById[cs.To]
		assert(target, "SliceDressing.Cones: unknown hero " .. tostring(cs.To))
		local h = heightOf(P[target.Piece], target.Scale)
		local seen: { [string]: boolean } = {}
		for _, cap: any in SliceDressing.Captures do
			if table.find(cs.Captures, cap.Id) then
				local fx, fz = captureEye(cap)
				if not seen[fx .. "," .. fz] then
					seen[fx .. "," .. fz] = true
					local len = worldDist(fx, fz, target.X, target.Z)
					local y0 = Overworld.heightAt(fx, fz) + SliceDressing.Eye
					table.insert(cones, { Id = cs.Id, X0 = fx, Z0 = fz, Y0 = y0, Len = len, Ux = (target.X - fx) / len, Uz = (target.Z - fz) / len, Tan = math.tan(math.rad(cs.Deg)), Pad = cs.Pad,
						YLow = target.Y + cs.LowFrac * h, YTop = target.Y + h, Sky = math.atan2(target.Y + h - y0, len), SkyMargin = math.rad(cs.SkyMargin), Beyond = cs.Beyond })
				end
			end
		end
	end
	local function coneBlocks(x: number, z: number, groundY: number, piece: any, scale: number): boolean
		for _, cn in cones do
			local px, pz = x - cn.X0, z - cn.Z0
			local along = px * cn.Ux + pz * cn.Uz
			local hyp = math.sqrt(px * px + pz * pz)
			if along < cn.Len + cn.Beyond then
				local lat = if along > 0 then math.sqrt(math.max(hyp * hyp - along * along, 0)) else hyp
				local cr = cn.Pad + cn.Tan * math.max(along, 0)
				for _, o in piece.Occ do
					if lat - o[1] * scale < cr then
						local y0, y1 = groundY + o[2] * scale, groundY + o[3] * scale
						if along <= cn.Len then
							local f = math.max(along, 0) / cn.Len
							if y1 >= cn.Y0 + (cn.YLow - cn.Y0) * f and y0 <= cn.Y0 + (cn.YTop - cn.Y0) * f then
								return true
							end
						elseif math.atan2(y1 - cn.Y0, hyp) > cn.Sky - cn.SkyMargin then
							return true
						end
					end
				end
			end
		end
		return false
	end
	-- Capture eyes (mac-29): where each one stands and looks, the open first run of its view (EyeView) and the canopy stands round it (Stands).
	local captureById: { [string]: any } = {}
	for _, cap: any in SliceDressing.Captures do captureById[cap.Id] = cap end
	local eyeViews: { any } = {}
	for _, cap: any in SliceDressing.Captures do
		local fx, fz = captureEye(cap)
		local tx, tz = fx, fz + 1
		if cap.ToHero then
			tx, tz = heroById[cap.ToHero].X, heroById[cap.ToHero].Z
		elseif cap.ToArc then
			local px, pz, ux, uz = SliceDressing.pointAt(cap.ToArc)
			tx, tz = px - uz * (cap.ToOff or 0), pz + ux * (cap.ToOff or 0)
		end
		local l = math.max(worldDist(fx, fz, tx, tz), 1e-6)
		table.insert(eyeViews, { X = fx, Z = fz, Y0 = Overworld.heightAt(fx, fz) + SliceDressing.Eye, Dx = (tx - fx) / l, Dz = (tz - fz) / l })
	end
	local function eyeBlocks(x: number, z: number, groundY: number, piece: any, scale: number): boolean
		local ev: any = SliceDressing.EyeView
		for _, v in eyeViews do
			local d = segDist(v.X, v.Z, v.X + v.Dx * ev.Len, v.Z + v.Dz * ev.Len, x, z)
			for _, o in piece.Occ do
				if d - o[1] * scale < ev.Pad and groundY + o[2] * scale < v.Y0 + ev.Clear then
					return true
				end
			end
		end
		return false
	end
	local stands: { any } = {}
	for _, st: any in SliceDressing.Stands do
		for _, id in st.Eyes do
			assert(captureById[id], "SliceDressing.Stands: unknown capture " .. tostring(id))
			local fx, fz = captureEye(captureById[id])
			table.insert(stands, { X = fx, Z = fz, Inner = st.Inner, Outer = st.Outer, Boost = st.Boost, MinScale = st.MinScale })
		end
	end
	local function standAt(x: number, z: number): (number, number, number) -- (tree chance boost, ring weight 0..1, minimum tree scale) at the strongest stand ring
		local boost, weight, minScale = 0, 0, 0
		for _, s in stands do
			local d = worldDist(x, z, s.X, s.Z)
			local w = smooth((d - s.Inner) / 10) * (1 - smooth((d - s.Outer) / 20))
			if w * s.Boost > boost then
				boost, weight, minScale = w * s.Boost, w, s.MinScale
			end
		end
		local lw, LW = Overworld.laneWood(x, z, SliceDressing.LaneWood.Reach, true), SliceDressing.LaneWood
		if lw * LW.Boost > boost then
			boost, weight, minScale = lw * LW.Boost, lw, LW.MinScale
		end
		return boost, weight, minScale
	end
	local function blocksSight(x: number, z: number, groundY: number, piece: any, scale: number): boolean
		for _, s in sights do
			if blocks(s, x, z, groundY, heightOf(piece, scale), piece.Radius * scale) then
				return true
			end
		end
		return coneBlocks(x, z, groundY, piece, scale) or eyeBlocks(x, z, groundY, piece, scale)
	end
	local eyeSpots: { { number } } = {} -- every capture eye: the far switch measures from these and from the roads
	for _, cap: any in SliceDressing.Captures do
		local fx, fz = captureEye(cap)
		table.insert(eyeSpots, { fx, fz })
	end
	local function farFrom(x: number, z: number): number
		local d = math.huge
		for _, e in eyeSpots do
			d = math.min(d, worldDist(x, z, e[1], e[2]))
		end
		for _, s in roadSegs do
			d = math.min(d, segDist(s[1], s[2], s[3], s[4], x, z))
		end
		return d
	end
	local function gladeWeight(x: number, z: number): number
		local w = 0
		for _, g in glades do
			w = math.max(w, 1 - smooth((worldDist(x, z, g.X, g.Z) - 0.85 * g.R) / (0.3 * g.R)))
		end
		return w
	end
	local function nearRoad(x: number, z: number): (number, any)
		local d, segment = math.huge, nil
		for _, s in roadSegs do
			local distance = segDist(s[1], s[2], s[3], s[4], x, z)
			if distance < d then d, segment = distance, s end
		end
		return d, segment
	end

	-- Scale draw r (0..1) for a plant at (x, z): the rule's Scale, except trees within RoadMin[1] of a road start at RoadMin[2] (big crowns that reach over it),
	-- and plants with NearScale (grass cards) shrink within Dist of a road centreline (plants stand 20+ studs off it: the written road blends out that far) or an altar arrival / exit so they stay below the 5 stud eye.
	local arrivals: { any } = {}
	for _, a in Overworld.Altars do
		table.insert(arrivals, a.Spawn)
		table.insert(arrivals, a.Exit)
	end
	for _, e in eyeSpots do -- every capture eye counts as an arrival for the grass cap (mac-29)
		table.insert(arrivals, { X = e[1], Z = e[2] })
	end
	local function plantScale(rule: any, x: number, z: number, r: number, floorScale: number?): number
		local lo, hi = math.max(rule.Scale[1], floorScale or 0), rule.Scale[2]
		if rule.RoadMin and nearRoad(x, z) < rule.RoadMin[1] then
			lo = rule.RoadMin[2]
		end
		local cap = rule.NearScale
		if cap then
			local near = nearRoad(x, z) < cap.Dist
			for _, a in arrivals do
				near = near or worldDist(x, z, a.X, a.Z) < cap.Dist
			end
			if near then
				lo, hi = cap.Scale[1], cap.Scale[2]
			end
		end
		return lo + (hi - lo) * r
	end

	-- Composed set pieces (SliceDressing.Sets): resolved once the roads, sights and heroes exist; items that would stand in water, on a road, inside an altar pad
	-- or in a kept sight are dropped (and counted). They are hero placements, so every scatter class keeps clear of them.
	local setStats: { [string]: any } = {}
	local function nearAnyRoad(x: number, z: number): number -- every road, also the ones outside the scatter corridor (the cache site)
		local d = math.huge
		for _, road in Overworld.terrainData().Roads do
			for k = 2, #road.Points do
				local p, q = road.Points[k - 1], road.Points[k]
				d = math.min(d, segDist(p[1], p[2], q[1], q[2], x, z))
			end
		end
		return d
	end
	for _, set: any in SliceDressing.Sets do
		step()
		local at: any = set.At
		local ax, az, scaleUp = 0, 0, 1
		if at.Altar then
			local a = Overworld.Altars[at.Altar].Placement
			ax, az = a.X, a.Z
		elseif at.Encounter then
			local a = Overworld.EncounterSpots[at.Encounter].Placement
			ax, az = a.X, a.Z
		elseif at.Miniboss then
			local a = Overworld.Minibosses[at.Miniboss].Placement
			ax, az = a.X, a.Z
		elseif at.Cache then
			local a = Overworld.Caches[at.Cache].Position
			ax, az = a.X + (if at.Off then at.Off[1] else 0), a.Z + (if at.Off then at.Off[2] else 0) -- Off = a dry spot beside the cache pool
		else
			local hh = heroById[at.Hero]
			assert(hh, "SliceDressing.Sets: unknown hero " .. tostring(at.Hero))
			ax, az, scaleUp = hh.X, hh.Z, hh.Scale
		end
		scaleUp *= at.Scale or 1
		local yaw = at.Yaw
		if yaw == nil then
			local best, dx, dz = math.huge, 0, 1
			if at.Hero then -- front toward the nearest route point
				for s = 0, R.Length, 10 do
					local px, pz = SliceDressing.pointAt(s)
					if worldDist(px, pz, ax, az) < best then best, dx, dz = worldDist(px, pz, ax, az), px - ax, pz - az end
				end
			else -- along the nearest road
				for _, sg in roadSegs do
					local d = segDist(sg[1], sg[2], sg[3], sg[4], ax, az)
					if d < best then best, dx, dz = d, sg[3] - sg[1], sg[4] - sg[2] end
				end
			end
			yaw = math.deg(math.atan2(dx, dz))
		end
		local st = math.rad(yaw)
		local stat = { Placed = 0, Skipped = 0, Why = {} :: { string } }
		setStats[set.Id] = stat
		for n, item: any in set.Items do
			local piece = P[item[1]]
			assert(piece, "SliceDressing.Sets: unknown piece " .. tostring(item[1]))
			local lx, lz = item[2] * scaleUp, item[3] * scaleUp
			local scale = item[5] or 1
			local x = ax - lx * math.cos(st) + lz * math.sin(st)
			local z = az + lx * math.sin(st) + lz * math.cos(st)
			local h, _roadW, channelW, chasmW = Overworld.sampleAt(x, z)
			local why: string? = nil
			if channelW >= 0.05 or chasmW >= 0.01 or h <= 3 then
				why = "water"
			elseif not item[6] and nearAnyRoad(x, z) < 8.2 + 0.5 * math.min(piece.Size[1], piece.Size[3]) * scale then
				why = "road"
			elseif blocksSight(x, z, h, piece, scale) then
				why = "sight"
			else
				for _, a in Overworld.Altars do
					if worldDist(x, z, a.Placement.X, a.Placement.Z) < 22 + 0.35 * math.max(piece.Size[1], piece.Size[3]) * scale then why = "pad" end
				end
			end
			if why then
				stat.Skipped += 1
				table.insert(stat.Why, item[1] .. ":" .. why)
			else
				stat.Placed += 1
				local pl = { Id = string.format("Set_%s_%02d", set.Id, n), Piece = item[1], Class = "Hero", Kind = "Hero", Set = set.Id, X = x, Z = z, GX = x, GZ = z, Y = Overworld.heightAt(x, z),
					Yaw = yaw + item[4] + (SliceDressing.ImportYaw[item[1]] or 0), Scale = scale, Sink = piece.Sink, Landmark = false, Cell = SliceDressing.cellOf(x, z) }
				table.insert(heroes, pl)
				table.insert(placements, pl)
			end
		end
	end
	local list = circles(heroes)
	local listNoAltar: { any } = {} -- the forest floor ring stands inside the altar keep (Floor), nothing else relaxes
	for _, c in list do
		if not c.Altar then table.insert(listNoAltar, c) end
	end

	local function corridorWeight(x: number, z: number): number
		local d = math.huge
		for k = 2, #R.Points do
			local p, q = R.Points[k - 1], R.Points[k]
			d = math.min(d, segDist(p[1], p[2], q[1], q[2], x, z))
		end
		local w = 1 - smooth((d - C.Half) / C.Fade)
		for _, disc in discs() do
			w = math.max(w, 1 - smooth((worldDist(x, z, disc.X, disc.Z) - disc.R) / C.Fade))
		end
		return w
	end

	-- Far belt (trees only): route distance in the band past the corridor fade, ramped in over 10 studs and out over Fade.
	local function beltWeight(x: number, z: number, rule: any): number
		local d = math.huge
		for k = 2, #R.Points do
			local p, q = R.Points[k - 1], R.Points[k]
			d = math.min(d, segDist(p[1], p[2], q[1], q[2], x, z))
		end
		local inner = C.Half + C.Fade
		return rule.FarDensity * smooth((d - inner) / 10) * (1 - smooth((d - inner - rule.FarBelt) / C.Fade))
	end

	-- Occupancy hash (all but grass) for spacing between accepted placements, and the tree crowns the understory reads.
	local occ: { [number]: { any } } = {}
	local GRID = 32
	local function occKey(ix: number, iz: number): number
		return ix * 4096 + iz
	end
	local gate = Overworld.Altars[Overworld.Gateway].Placement
	local function inStart(x: number, z: number): boolean
		return worldDist(x, z, gate.X, gate.Z) <= SliceDressing.StartRadius and Overworld.regionAt(x, gate.Y, z) == "Forest"
	end
	local SMALL = { Fern = true, Grass = true, Shrub = true, Flower = true, Mushroom = true, Reed = true, Sapling = true }
	local function treeSpacing(radius: number, trunk: number, otherRadius: number, otherTrunk: number, hero: boolean?): number
		return if hero then 0.5 * (trunk + otherTrunk) + 1 else SliceDressing.CrownSpacing * (radius + otherRadius)
	end
	local function crowded(x: number, z: number, cls: string, radius: number, trunk: number, trunkOnly: boolean?): boolean
		local reach = math.ceil(40 / GRID)
		local cx, cz = math.floor(x / GRID), math.floor(z / GRID)
		for ix = cx - reach, cx + reach do
			for iz = cz - reach, cz + reach do
				for _, o in occ[occKey(ix, iz)] or {} do
					if trunkOnly and SMALL[o.Class] then continue end -- a hero clears the ground plants under its trunk itself
					local d = worldDist(x, z, o.X, o.Z)
					local need = if cls == "Tree" and o.Class == "Tree" then treeSpacing(radius, trunk, o.R, o.T, trunkOnly)
						else 0.5 * (trunk + o.T) + 1
					if cls == "Tree" and o.Class == "Giant" then need = 30 end
					if d < need then
						return true
					end
				end
			end
		end
		return false
	end
	local function underCrown(x: number, z: number): boolean
		local cx, cz = math.floor(x / GRID), math.floor(z / GRID)
		for ix = cx - 1, cx + 1 do
			for iz = cz - 1, cz + 1 do
				for _, o in occ[occKey(ix, iz)] or {} do
					if o.Class == "Tree" and worldDist(x, z, o.X, o.Z) < o.C then
						return true
					end
				end
			end
		end
		return false
	end

	local function treeFoot(x: number, z: number): number -- 1 against a tree's or giant's trunk (its root flare), easing out over 8 studs
		local cx, cz, w = math.floor(x / GRID), math.floor(z / GRID), 0
		for ix = cx - 1, cx + 1 do
			for iz = cz - 1, cz + 1 do
				for _, o in occ[occKey(ix, iz)] or {} do
					if o.Class == "Tree" or o.Class == "Giant" then
						w = math.max(w, 1 - smooth((worldDist(x, z, o.X, o.Z) - 0.5 * o.T - 2) / 8))
					end
				end
			end
		end
		return w
	end

	local function pickPiece(rule: any, r: number): string
		local total = 0
		for _, entry in rule.Pieces do total += entry[2] end
		local pick, cum = rule.Pieces[1][1], 0
		for _, entry in rule.Pieces do
			cum += entry[2]
			pick = entry[1]
			if r * total <= cum then break end
		end
		return pick
	end
	local counts: { [string]: number } = {}
	local byClass: { [string]: number } = {}
	local refilling = false
	local function replaceScatter(class: string, x: number, z: number): boolean
		return inStart(x, z) and (class ~= "Grass" or worldDist(x, z, gate.X, gate.Z) > 130)
	end
	local function accept(class: string, id: string, pick: string, x: number, z: number, h: number, scale: number, yawR: number, radius: number, trunk: number, floor: boolean)
		local piece = P[pick]
		if class ~= "Grass" then
			local key = occKey(math.floor(x / GRID), math.floor(z / GRID))
			occ[key] = occ[key] or {}
			table.insert(occ[key], { X = x, Z = z, R = radius, T = trunk, C = (piece.Crown or radius) * scale, Class = class })
		end
		if not refilling and replaceScatter(class, x, z) then return end
		table.insert(placements, { Id = id, Piece = pick, Class = class, Kind = "Scatter", Floor = floor, X = x, Z = z, GX = x, GZ = z, Y = h,
			Tilt = if refilling and class == "Tree" then 10 * (rand(math.floor(x), math.floor(z), 926) - 0.5) else nil,
			Yaw = yawR * 360 + (SliceDressing.ImportYaw[pick] or 0), Scale = scale, Sink = piece.Sink, Landmark = false, Cell = SliceDressing.cellOf(x, z) })
	end
	-- Missing uploads leave the understory in place but reserve no trunk space.
	local giants: { any } = {}
	local boost: { [string]: number } = { Fern = 3, Mushroom = 4, Shrub = 1.6, Deadwood = 1.5 }
	local function scatter(class: string)
		local rule: any = (SliceDressing.Scatter :: any)[class]
		local S = rule.Spacing
		local jitter = rule.Jitter or 0.8
		local n = 0
		local belt = rule.FarBelt ~= nil
		local ext = if belt then beltExtra else 0
		-- Trees with RoadMin plant the road band (trunk within RoadMin[1] of a centreline) first, so the big crowns that reach over the road are never crowded out by the grove behind them.
		local gx0, gx1, gz0, gz1 = x0 - ext, x1 + ext, z0 - ext, z1 + ext
		if rule.Bank or rule.StandPieces then -- the understory's and trees' grids also cover the sunken lanes
			for _, ln in Overworld.terrainData().lanes do
				gx0, gx1, gz0, gz1 = math.min(gx0, ln.x0), math.max(gx1, ln.x1), math.min(gz0, ln.z0), math.max(gz1, ln.z1)
			end
		end
		for pass = 1, if rule.RoadMin then 2 else 1 do
			for gi = math.floor(gx0 / S), math.ceil(gx1 / S) do
				for gj = math.floor(gz0 / S), math.ceil(gz1 / S) do
					step()
					local x = (gi + 0.5 + (rand(gi, gj, rule.Salt * 10 + 1) - 0.5) * jitter) * S
					local z = (gj + 0.5 + (rand(gi, gj, rule.Salt * 10 + 2) - 0.5) * jitter) * S
					if refilling and not replaceScatter(class, x, z) then continue end
					if rule.RoadMin and (nearRoad(x, z) < rule.RoadMin[1]) ~= (pass == 1) then continue end
					local wc = corridorWeight(x, z)
					if rule.Bank and wc <= 0.001 then -- the understory (not trees) also dresses a sunken lane's banks (Overworld.Lanes)
						wc = Overworld.laneDress(x, z)
					elseif rule.StandPieces and wc <= 0.001 then -- the trees fill the lane's woodland past the corridor
						wc = Overworld.laneWood(x, z, SliceDressing.LaneWood.Reach, true)
					end
					local beltOnly = false -- the far belt plants only _Far variants; a belt spot near a side road or a capture eye stays empty (a near tree there would cost 8x the tris)
					if belt and wc <= 0.001 then
						wc, beltOnly = beltWeight(x, z, rule), true
					end
					if wc <= 0 then continue end
					local base, berry = rule.Base, false
					local laneFoot = 0
					if rule.Bank then -- both chance gates thin grass and favour understory at bank feet and root flares
						local band, foot = Overworld.laneDress(x, z)
						-- the whole lane floor at 0.4 of it, the bank foot and the trunks in full (moss-green clumps soften the root flares)
						laneFoot = if band > 0 then math.max(foot, band * math.max(treeFoot(x, z), 0.4)) else foot
						base *= 1 + rule.Bank * laneFoot
					end
					local grove, groveTree = 0, false
					local density = 1
					local distance = worldDist(x, z, gate.X, gate.Z)
					if refilling or ((class == "Tree" or class == "Grass")
						and distance > SliceDressing.StartRadius and distance < SliceDressing.StartRadius + START_FADE / 2
						and Overworld.regionAt(x, gate.Y, z) == "Forest") then
						if class == "Tree" or class == "Deadwood" or class == "Sapling" then
							grove = smooth((valueNoise(x, z, 110, 925) - 0.36) / 0.32)
						end
						if class == "Tree" then
							local _, _, standMin = standAt(x, z)
							-- Keep the road canopy and capture stands continuous.
							groveTree = standMin == 0 and nearRoad(x, z) >= rule.Taper.From
							density = SliceDressing.startDensity(distance, if groveTree then 0.06 + 0.5 * grove else 0.35)
						elseif class == "Grass" then
							density = SliceDressing.startDensity(distance, 0.3)
						elseif boost[class] then
							for _, g in giants do
								local d = worldDist(x, z, g.X, g.Z)
								if d >= 15 and d <= 80 then
									base *= boost[class]
									berry = class == "Shrub"
									break
								end
							end
						end
					end
					if refilling then base *= density end
					local roll = rand(gi, gj, rule.Salt * 10 + 3)
					if roll < base * wc * 1.6 and not hostile(x, z, class, list, roadSegs, lanes, rule.Tall == true) then
						local h, roadW, channelW, chasmW = Overworld.sampleAt(x, z)
						if roadW < 0.5 and channelW < 0.05 and chasmW < 0.01 and h > 3 then
							local sx, sz = (Overworld.heightAt(x + 4, z) - h) / 4, (Overworld.heightAt(x, z + 4) - h) / 4
							local slope = math.sqrt(sx * sx + sz * sz)
							local mat = Overworld.materialAt(x, z, h, slope, roadW, channelW, chasmW)
							local factor = rule.Material[mat] or 0
							factor *= 1 - smooth((slope - (rule.MaxSlope - 0.15)) / 0.15)
							if rule.MinSlope then
								factor *= smooth((slope - rule.MinSlope + 0.1) / 0.2)
							end
							factor *= 1 - rule.Clearing * clearingFactor(x, z)
							local glade = gladeWeight(x, z)
							if rule.Cluster then -- groves and gaps
								local c = rule.Cluster
								factor *= c.Floor + (1 - c.Floor) * smooth((SliceDressing.cluster(x, z) - c.Lo) / (c.Hi - c.Lo))
							end
							if rule.Roadside then -- crowns reach over the road: denser just past the written road edge (the road blends out by ~21 studs)
								factor *= 1 + rule.Roadside * (1 - smooth((nearRoad(x, z) - 20) / 16))
							end
							local standBoost, standW, standMin = 0, 0, 0
							if rule.StandPieces then
								standBoost, standW, standMin = standAt(x, z)
								factor *= 1 + standBoost
							end
							if rule.Taper then -- near trees (full mesh, 8x the far tris) thin out between From and To studs of every road and capture eye (not inside a stand); past To the cheap _Far trees stand at full density
								local t = rule.Taper
								factor *= 1 - (1 - t.Min) * smooth((farFrom(x, z) - t.From) / t.Ramp) * (1 - smooth((farFrom(x, z) - t.To) / 20)) * (1 - standW)
							end
							factor *= 1 + (rule.Bank or 0) * laneFoot
							if rule.Gap then -- understory favours canopy gaps and glades
								local covered = underCrown(x, z)
								if refilling and (class == "Sapling" or class == "Deadwood") then
									factor *= (if covered then 0.55 else 1.4) + 4 * grove * (1 - grove)
								end
								factor *= if covered then rule.Under else rule.Gap
								factor *= 1 + (rule.Glade - 1) * glade
							end
							local chance = base * wc * math.clamp(factor, 0, 1.6)
							if roll < chance then
								local pool = if laneFoot > 0 and rule.BankPieces then { Pieces = rule.BankPieces }
									elseif rule.RoadPieces and nearRoad(x, z) < rule.RoadMin[1] then { Pieces = rule.RoadPieces }
									elseif standW > 0.5 then { Pieces = rule.StandPieces } else rule
								local pick = pickPiece(pool, rand(gi, gj, rule.Salt * 10 + 4))
								if berry and rand(gi, gj, 804) < 0.5 then pick = "Shrub_Berry" end
								local isFar = belt and farFrom(x, z) > SliceDressing.FarSwitch
								if isFar and SliceDressing.FarVariants then
									pick ..= "_Far" -- low-tri variant, same bbox
								end
								local piece = P[pick]
								local scale = plantScale(rule, x, z, rand(gi, gj, rule.Salt * 10 + 5), if standW > 0.5 then standMin elseif refilling and class == "Tree" then 0.9 else 0)
								local fits = isFar or not beltOnly
								if class == "Tree" then
									if refilling and groveTree then
										scale += 0.3 * (grove - 0.5)
									end
									local lift = piece.Under * piece.Size[2] - piece.Sink -- underside above the foot at scale 1
									if nearRoad(x, z) < piece.Radius * scale and lift * scale < SliceDressing.RoadClearance then
										scale = SliceDressing.RoadClearance / lift + 0.01 -- an overhanging crown clears the road, or is not planted
										fits = scale <= rule.Scale[2]
									end
									if glade > 0 then
										for _, g in glades do
											if worldDist(x, z, g.X, g.Z) < g.R then fits = false end
										end
									end
									for _, g in sunGaps do
										local room = (segDist(g[1], g[2], g[3], g[4], x, z) - g[5]) / (piece.Crown or piece.Radius)
										if room < scale then
											scale = room
											fits = fits and room >= rule.Scale[1] and not (nearRoad(x, z) < piece.Radius * scale and lift * scale < SliceDressing.RoadClearance)
										end
									end
								end
								if not SMALL[class] or class == "Sapling" then
									local foot = if class == "Tree" then 0.21 * math.max(piece.Size[1], piece.Size[3]) else piece.Radius
									for _, e in SliceDressing.LookEyes do
										if worldDist(x, z, e[1], e[2]) < 12 + foot * scale then fits = false end
									end
								end
								local radius, trunk = piece.Radius * scale, piece.Trunk * scale
								if fits and not blocksSight(x, z, h, piece, scale) and (class == "Grass" or not crowded(x, z, class, radius, trunk)) then
									n += 1
									-- Reserve the original outside ordinal even when the fade removes this plant.
									if not refilling and roll >= chance * density then continue end
									accept(class, string.format(if refilling then "Start_%s_%04d" else "%s_%04d", class, n), pick, x, z, h, scale, if rule.FaceDownhill then math.deg(math.atan2(-sx, -sz)) / 360 else rand(gi, gj, rule.Salt * 10 + 6), radius, trunk, false)
								end
							end
						end
					end
				end
			end
		end
	end

	-- Ordinals and occupancy cross the boundary. Keep the original outside placements, then refill only the start zone.
	for _, class in SliceDressing.Classes do
		byClass[class] = 0
		if class ~= "Giant" then scatter(class) end
	end
	refilling = true
	for _, bucket in occ do
		for i = #bucket, 1, -1 do
			if inStart(bucket[i].X, bucket[i].Z) then table.remove(bucket, i) end
		end
	end

	local skipped = 0
	local function giant(x: number, z: number, seed: number)
		step()
		local d = worldDist(x, z, gate.X, gate.Z)
		if d < 130 or not inStart(x, z) or nearRoad(x, z) < 45 or hostile(x, z, "Giant", list, roadSegs, lanes, true) then return end
		for _, g in glades do if worldDist(x, z, g.X, g.Z) < g.R then return end end
		for _, g in giants do if worldDist(x, z, g.X, g.Z) < 90 then return end end
		local h, road, channel, chasm = Overworld.sampleAt(x, z)
		if road >= 0.5 or channel >= 0.05 or chasm >= 0.01 or h <= 3 then return end
		local _, mat, slope = Overworld.surfaceAt(x, z)
		if not treeRule.Material[mat] then return end
		local pick = pickPiece(giantRule, rand(seed, 0, 801))
		local piece = P[pick]
		local scale = plantScale(giantRule, x, z, rand(seed, 0, 802))
		if slope >= giantRule.MaxSlope or blocksSight(x, z, h, piece, scale) then return end
		table.insert(giants, { X = x, Z = z })
		if (giantKit or SliceDressing.Registry)[pick] then
			accept("Giant", "Giant_" .. seed, pick, x, z, h, scale, rand(seed, 0, 803), piece.Radius * scale, piece.Trunk * scale, false)
		else
			skipped += 1
		end
	end
	-- Keep Giant_360's seed when moving it up the bend towards Bell Terrace.
	for _, station in { { 190, 72 }, { 260, -50 }, { 660, 65, 360 } } do
		local arc, off = station[1], station[2]
		local x, z, tx, tz = SliceDressing.pointAt(arc)
		giant(x - tz * off, z + tx * off, station[3] or arc)
	end
	for band, radius in { 180, 275, 430, 610 } do
		local count = if band == 1 then 8 elseif band == 2 then 16 else 10
		for i = 1, count do
			local seed = 1000 + band * 100 + i
			local a = (i + rand(seed, 0, 806) * 0.55) * 2 * math.pi / count
			local r = radius + 38 * (rand(seed, 0, 807) - 0.5)
			local x, z = gate.X + r * math.cos(a), gate.Z + r * math.sin(a)
			if nearRoad(x, z) > 80 then giant(x, z, seed) end
		end
	end
	for _, class in SliceDressing.Classes do
		if class ~= "Giant" then scatter(class) end
	end

	-- Forest floor round the glade altar (fault D): ferns, grass and a few small rocks in the ring Inner..Outer; the pad inside stays clear.
	local F: any = SliceDressing.Floor
	local ap = Overworld.Altars[F.Altar].Placement
	local fs, floorN, floorRocks = F.Spacing, { Fern = 0, Grass = 0, Rock = 0, Flower = 0 }, 0
	for gi = math.floor((ap.X - F.Outer) / fs), math.ceil((ap.X + F.Outer) / fs) do
		for gj = math.floor((ap.Z - F.Outer) / fs), math.ceil((ap.Z + F.Outer) / fs) do
			step()
			local x, z = (gi + rand(gi, gj, 71)) * fs, (gj + rand(gi, gj, 72)) * fs
			local d = worldDist(x, z, ap.X, ap.Z)
			if d >= F.Inner and d <= F.Outer and rand(gi, gj, 73) < F.Chance then
				local class = if rand(gi, gj, 74) < F.RockChance and floorRocks < F.Rocks then "Rock" elseif rand(gi, gj, 78) < F.Flower then "Flower" elseif rand(gi, gj, 75) < F.Fern then "Fern" else "Grass"
				local rule: any = (SliceDressing.Scatter :: any)[class]
				local pick = if class == "Rock" then F.RockPiece else pickPiece(rule, rand(gi, gj, 79))
				local range = if class == "Rock" then F.RockScale else rule.Scale
				local scale = if class == "Rock" then range[1] + (range[2] - range[1]) * rand(gi, gj, 76) else plantScale(rule, x, z, rand(gi, gj, 76))
				local piece = P[pick]
				if not hostile(x, z, class, listNoAltar, roadSegs, lanes, false) then
					local h, roadW, channelW, chasmW = Overworld.sampleAt(x, z)
					local sx, sz = (Overworld.heightAt(x + 4, z) - h) / 4, (Overworld.heightAt(x, z + 4) - h) / 4
					if roadW < 0.5 and channelW < 0.05 and chasmW < 0.01 and h > 3 and math.sqrt(sx * sx + sz * sz) < rule.MaxSlope
						and not blocksSight(x, z, h, piece, scale) and (class == "Grass" or not crowded(x, z, class, piece.Radius * scale, piece.Trunk * scale)) then
						floorN[class] += 1
						floorRocks += if class == "Rock" then 1 else 0
						accept(class, string.format("Floor_%s_%03d", class, floorN[class]), pick, x, z, h, scale, rand(gi, gj, 77), piece.Radius * scale, piece.Trunk * scale, true)
					end
				end
			end
		end
	end

	-- Hand-picked breaks in the paint (class, piece, x, z, scale, yaw). Keep the whole footprint five studs off centre.
	for i, item: any in {
		-- Hermit Hut
		{ "Fern", "Fern_Bracken", -3130.7, -2241.9, 0.42, 35 },
		{ "Grass", "Grass_Lush", -3141.3, -2244.8, 0.57, 112 },
		{ "Deadwood", "Exposed_Roots_A", -3179.5, -2239.3, 0.24, 70 },
		{ "Grass", "Grass_Lush", -3191.6, -2244.2, 0.76, 19 },
		{ "Fern", "Fern_Bracken", -3216.6, -2275.3, 0.36, 178 },
		{ "Grass", "Grass_Lush", -3242.5, -2272.3, 0.56, 65 },
		{ "Deadwood", "Exposed_Roots_B", -3258.6, -2313.3, 0.28, 142 },
		{ "Grass", "Grass_Lush", -3262.5, -2319.8, 0.71, 12 },
		{ "Fern", "Fern_Bracken", -3271.4, -2353.3, 0.41, 290 },
		{ "Grass", "Grass_Lush", -3289.3, -2388.2, 0.68, 231 },
		-- Bell Terrace
		{ "Grass", "Grass_Lush", -2775.6, -1882.7, 0.59, 88 },
		{ "Fern", "Fern_Bracken", -2788, -1903.3, 0.37, 106 },
		{ "Fern", "Fern_Bracken", -2793, -1912, 0.31, 12 },
		{ "Grass", "Grass_Lush", -2786.7, -1931.7, 0.77, 250 },
		-- River Ravine
		{ "Grass", "Grass_Lush", -2426.9, -1877.4, 0.62, 43 },
		{ "Fern", "Fern_Bracken", -2447.1, -1883.7, 0.36, 228 },
		{ "Deadwood", "Exposed_Roots_A", -2478, -1913.3, 0.24, 116 },
		{ "Grass", "Grass_Lush", -2487.7, -1915.8, 0.55, 324 },
		{ "Scree", "Scree_Patch_A", -2533, -1916.6, 0.38, 17 },
		{ "Grass", "Grass_Lush", -2565.4, -1953.9, 0.81, 95 },
	} do
		local class, pick, x, z, scale, yaw = table.unpack(item)
		local piece, rule = P[pick], (SliceDressing.Scatter :: any)[class]
		local radius = piece.Radius * scale
		local h, paint, channel, chasm = Overworld.sampleAt(x, z)
		if Overworld.laneDress(x, z) > 0 and paint >= 0.5 and paint < 1 and nearAnyRoad(x, z) >= 5 + radius
			and h > 3 and channel < 0.05 and chasm < 0.01 and not hostile(x, z, class, list, otherSegs, lanes, rule.Tall == true)
			and not blocksSight(x, z, h, piece, scale) and not crowded(x, z, class, radius, piece.Trunk * scale) then
			accept(class, string.format("LaneEdge_%02d", i), pick, x, z, h, scale, yaw / 360, radius, piece.Trunk * scale, false)
		end
	end

	-- Pay for the banks with distant shrubs and grass. Five ferns give way to trunk feet.
	local retired: { [string]: boolean } = { Fern_0050 = true, Fern_0035 = true, Fern_0037 = true, Fern_0038 = true, Start_Fern_0016 = true }
	for _, n in { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 23, 25, 28, 29, 30, 31, 32, 33, 34, 35, 36, 41, 45, 50, 52, 53, 54, 55, 56, 57, 58, 61, 70, 71 } do
		retired[string.format("Shrub_%04d", n)] = true
	end
	for _, n in { 1, 2, 6, 7, 10, 11 } do
		retired[string.format("Sapling_%04d", n)] = true
	end
	for n = 1, 7 do
		retired[string.format("Grass_%04d", n)] = true
	end
	for i = #placements, 1, -1 do
		local p = placements[i]
		if retired[p.Id] and (p.Class == "Fern" or nearRoad(p.X, p.Z) > 65) then
			local bucket = occ[occKey(math.floor(p.X / GRID), math.floor(p.Z / GRID))]
			for k, o in bucket or {} do
				if o.X == p.X and o.Z == p.Z then table.remove(bucket, k) break end
			end
			table.remove(placements, i)
		end
	end
	local function bankGround(id: string, class: string, pick: string, x: number, z: number, scale: number): number?
		local piece, rule = P[pick], (SliceDressing.Scatter :: any)[class]
		local radius, trunk = piece.Radius * scale, piece.Trunk * scale
		local d = nearRoad(x, z)
		if d < math.max(12, 8 + (if class == "Tree" then trunk / 2 else radius)) or gladeWeight(x, z) > 0
			or hostile(x, z, class, list, roadSegs, lanes, rule.Tall == true) then return nil end
		local h, paint, channel, chasm = Overworld.sampleAt(x, z)
		local slope = math.sqrt((Overworld.heightAt(x + 4, z) - h)^2 + (Overworld.heightAt(x, z + 4) - h)^2) / 4
		local hero = id:find("Hero_", 1, true) ~= nil -- a hero (and its root fan) stands on the bank itself, the fan over the downhill side
		if paint >= 0.5 or h <= 3 or channel >= 0.05 or chasm >= 0.01 or slope >= (if hero then 0.72 else rule.MaxSlope)
			or not (rule.Material[Overworld.materialAt(x, z, h, slope, paint, channel, chasm)] or hero)
			or blocksSight(x, z, h, piece, scale) then return nil end
		return h
	end
	local function bank(id: string, class: string, pick: string, x: number, z: number, scale: number, yaw: number)
		step()
		local h = bankGround(id, class, pick, x, z, scale)
		if not h then return false end
		local piece = P[pick]
		local radius, trunk = piece.Radius * scale, piece.Trunk * scale
		if crowded(x, z, class, radius, trunk, id:match("^Hero_") ~= nil) then return false end
		accept(class, id, pick, x, z, h, scale, yaw / 360, radius, trunk, false)
		placements[#placements].Tilt = if class == "Tree" and inStart(x, z) then 0 else nil
		return true
	end
	-- value-hierarchy: keep the crown above the near view. The root fans use their kit sink.
	local function hero(id: string, pick: string, x: number, z: number, scale: number, yaw: number, root: string, size: number, angle: number)
		if not bank(id, "Tree", pick, x, z, scale, yaw) then return false end
		local clear = P[pick].Trunk * scale / 2 + 2
		for i = #placements - 1, 1, -1 do
			local q = placements[i]
			if SMALL[q.Class] and worldDist(x, z, q.X, q.Z) < clear then
				local bucket = occ[occKey(math.floor(q.X / GRID), math.floor(q.Z / GRID))]
				for k, o in bucket or {} do
					if o.X == q.X and o.Z == q.Z then table.remove(bucket, k) break end
				end
				table.remove(placements, i)
			end
		end
		for _, k in { 1, 1.6, 2.2 } do -- the fan goes where the bank lets it, smaller or further out if it must
			for _, s in { size, 1.05, 0.75 } do
				local r = k * (P[pick].Trunk * scale + P[root].Trunk * s) / 2 + 1.1
				for _, turn in { 0, 180, 90, -90, 45, -45, 135, -135 } do
					local a = angle + turn
					if bank("Roots_" .. id, "Deadwood", root, x + r * math.cos(math.rad(a)), z + r * math.sin(math.rad(a)), s, a) then return true end
				end
			end
		end
		return true
	end
	-- The near hero of each eye: a straight Canopy_Tree_A at about 3x, 30-40 studs ahead on the outer bank (st8c, orchestrator 20 Dec).
	-- FLARE = its bark radius at the ground at scale 1 (7.4, measured from the GLB; Trunk 2.6 is the bole): the flared base stays
	-- off the road (8 half width) and 12+ studs from the lens. st8b at 5.16x put the camera inside the flare. Old_Gnarled_Tree is out:
	-- its bark mesh carries limbs 86 studs across at 3.6x (st8). First spot the builder's checks pass, else the fallback.
	local DEPTHS, LATS, SCALES, FLARE = { 30, 33, 36, 40 }, { 31, -31, 34, -34, 37, -37, 40, -40, 44, -44 }, { 3, 3.25, 2.75 }, 7.4
	local TAN_H = math.tan(math.rad(35)) * 1920 / 812
	local function heroNear(id: string, pick: string, ex: number, ez: number, lx: number, lz: number, root: string, size: number, fallback: { any })
		local len = math.sqrt(lx * lx + lz * lz)
		local fx, fz = lx / len, lz / len
		local function spot(depth: number, lat: number, scale: number): (number, number, boolean)
			local x, z = ex + fx * depth - fz * lat, ez + fz * depth + fx * lat
			return x, z, nearRoad(x, z) >= 8 + FLARE * scale and math.abs(lat) + P[pick].Trunk * scale / 2 <= depth * TAN_H
				and worldDist(x, z, ex, ez) >= 12 + FLARE * scale
		end
		for _, scale in SCALES do
			for _, depth in DEPTHS do
				for _, lat in LATS do
					local x, z, ok = spot(depth, lat, scale)
					if ok and hero(id, pick, x, z, scale, (depth * 37 + lat * 11) % 360, root, size, (if lat > 0 then 200 else 20)) then return end
				end
			end
		end
		-- Second pass: the hero takes the place of the trees whose trunks stand where its trunk goes (never rocks or structures).
		-- They leave the occupancy grid for the try and come back if the hero still fails a check.
		for _, scale in SCALES do for _, depth in DEPTHS do
			local trunk = P[pick].Trunk * scale
			for _, lat in LATS do
				local x, z, fine = spot(depth, lat, scale)
				if not fine then continue end
				local moved, ok = {}, true
				local cx, cz = math.floor(x / GRID), math.floor(z / GRID)
				for ix = cx - 2, cx + 2 do
					for iz = cz - 2, cz + 2 do
						local bucket = occ[occKey(ix, iz)] or {}
						for k = #bucket, 1, -1 do
							local o = bucket[k]
							if not SMALL[o.Class] and worldDist(x, z, o.X, o.Z) < 0.5 * (trunk + o.T) + 1 then
								if o.Class ~= "Tree" then ok = false end
								table.insert(moved, { bucket, o })
								table.remove(bucket, k)
							end
						end
					end
				end
				if ok and #moved <= 2 and hero(id, pick, x, z, scale, (depth * 37 + lat * 11) % 360, root, size, (if lat > 0 then 200 else 20)) then
					for _, m in moved do
						for i = #placements, 1, -1 do
							if placements[i].X == m[2].X and placements[i].Z == m[2].Z and placements[i].Class == "Tree" then table.remove(placements, i) break end
						end
					end
					return
				end
				for _, m in moved do table.insert(m[1], m[2]) end
			end
		end end
		hero(id, fallback[1], fallback[2], fallback[3], fallback[4], fallback[5], root, size, fallback[6])
	end
	heroNear("Hero_A01", "Canopy_Tree_A", -3136, -2234, -110, -51, "Exposed_Roots_B", 1.5, { "Canopy_Tree_B", -3186.96, -2209.68, 3.6, 43, 53 })
	-- A02 stands 32+ studs from eye B: at its old spot its flare (19 at 2.9x) filled B's lens in st8b. First bank spot that takes it.
	for _, at in { { -3239, -2326 }, { -3236, -2318 }, { -3244, -2335 }, { -3232, -2330 } } do
		if hero("Hero_A02", "Canopy_Tree_B", at[1], at[2], 2.9, 214, "Exposed_Roots_B", 0.75, 54) then break end
	end
	heroNear("Hero_B01", "Canopy_Tree_A", -3271, -2316, 1, -137, "Exposed_Roots_B", 1.5, { "Old_Gnarled_Tree", -3236.32, -2340.25, 2.4, 147, 287 })
	hero("Hero_B02", "Canopy_Tree_B", -3255, -2406, 3, 310, "Exposed_Roots_B", 1.05, 90)
	hero("Hero_C01", "Old_Gnarled_Tree", -2636.39, -1679.15, 1.86, 250, "Exposed_Roots_B", 1.5, 55) -- C is near the bar already: its st7 hero stays
	hero("Hero_C02", "Canopy_Tree_B", -2684, -1756, 3, 66, "Exposed_Roots_A", 0.75, 43.5)

	-- Bell Terrace verge, s 520..800. The left row stands behind the pavilion sight line.
	for i, site in {
		{ -2645.62, -1697.03, 113 }, { -2661.75, -1699.80, 344 }, { -2671.18, -1712.81, 257 }, { -2671.39, -1739.51, 243 },
		{ -2817.62, -1696.36, 128 }, { -2801.51, -1711.97, 125 }, { -2823.34, -1714.39, 73 }, { -2830.75, -1728.69, 134 },
		{ -2706.91, -1797.07, 77 }, { -2709.98, -1814.11, 114 }, { -2707.17, -1769.64, 29 }, { -2707.87, -1782.33, 262 },
	} do
		bank("Verge_C" .. i, "Tree", if i <= 10 then "Canopy_Tree_A" else "Canopy_Tree_B", site[1], site[2], 1.55, site[3])
	end

	-- ground-cover: jitter the fern bands along each bend, leaving gaps around existing plants.
	local function row(ln: any, first: number, last: number, spacing: number)
		local i = 2
		for s = first, last, spacing do
			while ln.cum[i] < s do i += 1 end
			local a, b = ln.P[i - 1], ln.P[i]
			local len = ln.cum[i] - ln.cum[i - 1]
			local dx, dz = (b[1] - a[1]) / len, (b[2] - a[2]) / len
			for side = -1, 1, 2 do
				for j = 1, 6 do
					local along = s - ln.cum[i - 1] + 7 * (rand(s, side, 930 + j) - 0.5)
					local off = side * (13 + (j - 1) * 6 + 5 * (rand(s, side, 940 + j) - 0.5))
					local x, z = a[1] + dx * along - dz * off, a[2] + dz * along + dx * off
					local id = string.format("Bank_%d_%d_%d_%d", first, s, side, j)
					local roll = rand(s, side, 960 + j)
					local pick = if roll < 0.58 then "Fern_Bracken" elseif roll < 0.97 then "Fern_Clump" else "Fern_Sword"
					bank(id, "Fern", pick, x, z, 0.58 + 0.36 * rand(s, side, 970 + j), 360 * rand(s, side, 950 + j))
				end
			end
		end
	end
	for _, ln in Overworld.terrainData().lanes do
		if ln.L.Road == "Altar_MonasteryGate>Altar_BellTerrace" then
			row(ln, 590, 714, 3)
		elseif ln.L.Road == "Altar_BellTerrace>F2_HermitHut" then
			row(ln, 348, 470, 9)
			row(ln, 510, 633, 3)
		end
	end
	-- Short fronds fit the dry pockets beside the broad paint at the foot of the hill.
	for i, site in {
		{ -2710.32, -1648.36 }, { -2658.30, -1690.31 }, { -2657.56, -1695.62 }, { -2719.24, -1671.43 },
		{ -2668.67, -1705.02 }, { -2676.68, -1718.98 }, { -2679.54, -1724.26 }, { -2689.33, -1744.67 },
		{ -2730.75, -1732.56 }, { -2688.82, -1749.36 }, { -2703.51, -1759.39 }, { -2732.04, -1758.13 },
		{ -2703.15, -1782.33 }, { -2712.41, -1786.36 },
	} do
		bank("Bank_C" .. i, "Fern", "Fern_Clump", site[1], site[2], 0.55, (i * 137) % 360)
	end
	bank("Bank_C15", "Rock", "Boulder_Granite_C", -2720.83, -1690.76, 0.27, 24)
	bank("Bank_C16", "Rock", "Boulder_Granite_C", -2720.07, -1696.87, 0.27, 145)
	bank("Bank_C17", "Rock", "Boulder_Granite_C", -2720.38, -1709.50, 0.27, 72)
	bank("Bank_C18", "Fern", "Fern_Clump", -2709.037, -1656.729, 0.35, 154)
	bank("Bank_C19", "Fern", "Fern_Clump", -2751.508, -1767.971, 0.35, 12)

	-- The planting hash still contains retired scatter. Compare against the surviving
	-- trees directly so the next candidate sees every move and scale change.
	-- Keep the original lift order. A failed tree used to leave the spacing
	-- search immediately, even for subsequent eyes.
	local failedLift = {}
	local function fits(tree: any, x: number, z: number, h: number, scale: number): boolean
		local p = P[tree.Piece]
		local flare = 2.85 * p.Trunk * scale
		if scale > 3.5 or nearRoad(x, z) < 8 + flare then return false end
		for _, e in SliceDressing.LookEyes do
			if worldDist(x, z, e[1], e[2]) < 12 + flare then return false end
		end
		local strip = sunGaps[1]
		local sx, sz = strip[3] - strip[1], strip[4] - strip[2]
		local t = math.clamp(((x-strip[1])*sx + (z-strip[2])*sz) / (sx*sx + sz*sz), 0, 1)
		local cx, cz = strip[1] + t*sx, strip[2] + t*sz
		if worldDist(x, z, cx, cz) <= strip[5] + p.Crown * scale
			and h + p.Occ[2][2] * scale < Overworld.heightAt(cx, cz) + 38 then return false end
		for _, other in placements do
			if other == tree or failedLift[other] then continue end
			if other.Class == "Giant" and worldDist(x, z, other.X, other.Z) < 30 then return false end
			if other.Class ~= "Tree" then continue end
			local q = P[other.Piece]
			local hero = other.Id:match("^Hero_") ~= nil or tree.Id:match("^Hero_") ~= nil
			local need = treeSpacing(p.Radius * scale, p.Trunk * scale, q.Radius * other.Scale, q.Trunk * other.Scale, hero)
			if worldDist(x, z, other.X, other.Z) < need then return false end
		end
		return true
	end

	local canopyLift = {}
	local tanV = math.tan(math.rad(35))
	local tanH = tanV * 1920 / 812
	for i, gap in SliceDressing.SunGaps do
		local e = SliceDressing.LookEyes[i]
		local len = math.sqrt(gap.DX^2 + gap.DZ^2)
		local dx, dz = gap.DX/len, gap.DZ/len
		local eyeY = Overworld.heightAt(e[1], e[2]) + 5
		local stats = { InView = 0, Scaled = 0, Moved = 0, Distance = 0, Dropped = 0, Kept = 0, DroppedTrees = {}, FailedHeroes = {} }
		local candidates = {}
		canopyLift[i] = stats
		for j = #placements, 1, -1 do
			local tree = placements[j]
			if tree.Class ~= "Tree" or failedLift[tree] then continue end
			local p = P[tree.Piece]
			local function required(tx: number, tz: number, h: number): number?
				local x, z = tx - e[1], tz - e[2]
				local depth, side = x*dx + z*dz, math.abs(z*dx - x*dz)
				local radius = p.Crown * tree.Scale
				local far = math.min(90, depth + radius)
				if far < 0 or depth - radius > 90 or side - radius > far * tanH then return nil end
				local lift, rise = eyeY + 2 - h, p.Under * p.Size[2]
				return math.max(tree.Scale, (lift + tanV*depth) / (rise + tanV*p.Crown), (lift + tanV*8) / rise)
			end
			local scale = required(tree.X, tree.Z, tree.Y)
			if not scale then continue end
			step()
			stats.InView += 1
			if scale <= tree.Scale then continue end
			if fits(tree, tree.X, tree.Z, tree.Y, scale) then
				tree.BeforeLift = tree.Scale
				tree.Scale = scale
				stats.Scaled += 1
				continue
			end
			if tree.Id:match("^Hero_") then
				table.insert(stats.FailedHeroes, tree.Id)
				continue
			end
			local _, road = nearRoad(tree.X, tree.Z)
			local nx, nz = road[2] - road[4], road[3] - road[1]
			local norm = math.sqrt(nx*nx + nz*nz)
			if (tree.X-road[1])*nx + (tree.Z-road[2])*nz < 0 then norm = -norm end
			nx, nz = nx/norm, nz/norm
			local moved = false
			for distance = 2, 20, 2 do
				step()
				local tx, tz = tree.X + distance*nx, tree.Z + distance*nz
				local h = Overworld.heightAt(tx, tz)
				local size = required(tx, tz, h) or tree.Scale
				if fits(tree, tx, tz, h, size) and bankGround(tree.Id, "Tree", tree.Piece, tx, tz, size) then
					tree.BeforeLift, tree.FromX, tree.FromY, tree.FromZ = tree.Scale, tree.X, tree.Y, tree.Z
					tree.X, tree.Z, tree.GX, tree.GZ, tree.Y = tx, tz, tx, tz, h
					tree.Cell, tree.Scale = SliceDressing.cellOf(tx, tz), size
					stats.Moved += 1
					stats.Distance += distance
					moved = true
					break
				end
			end
			if not moved then
				local depth = (tree.X-e[1])*dx + (tree.Z-e[2])*dz
				local top = eyeY + tanV * math.max(8, depth - p.Crown * tree.Scale)
				local under = tree.Y + p.Under * p.Size[2] * tree.Scale
				table.insert(candidates, { Tree = tree, Intrusion = top - under })
				failedLift[tree] = true
			end
		end
		table.sort(candidates, function(a, b)
			if a.Intrusion == b.Intrusion then return a.Tree.Id < b.Tree.Id end
			return a.Intrusion > b.Intrusion
		end)
		stats.Dropped = math.min(#candidates, math.floor(0.15 * stats.InView))
		stats.Kept = #candidates - stats.Dropped
		for rank = 1, stats.Dropped do
			local tree = candidates[rank].Tree
			table.insert(stats.DroppedTrees, tree)
			table.remove(placements, table.find(placements, tree))
		end
	end
	-- st10 (20 Dec): the lift is complete. Its retained low crowns count for spacing again.
	table.clear(failedLift)
	-- Depth and left offset in studs. C's trunks flank the protected tower and pavilion views.
	local function slopeGrove(key: string, e: { number }, dx: number, dz: number, sites: { any })
		local len = math.sqrt(dx*dx + dz*dz)
		dx, dz = dx/len, dz/len
		for i, site in sites do
			local depth, left, pick, scale, yaw = table.unpack(site)
			local id = "Slope_" .. key .. i
			local p = P[pick]
			local x, z = e[1]+dx*depth+dz*left, e[2]+dz*depth-dx*left
			local h = bankGround(id, "Tree", pick, x, z, scale)
			if not h or not fits({ Id = id, Piece = pick }, x, z, h, scale) then continue end
			-- The occupancy grid still has pre-lift trunks. Check the final placements instead.
			local clear = true
			for _, o in placements do
				if o.Kind == "Scatter" and o.Class ~= "Tree" and o.Class ~= "Grass"
					and worldDist(x, z, o.X, o.Z) < 0.5 * (p.Trunk*scale + P[o.Piece].Trunk*o.Scale) + 1 then
					clear = false
					break
				end
			end
			if not clear then continue end
			accept("Tree", id, pick, x, z, h, scale, yaw/360, p.Radius*scale, p.Trunk*scale, false)
			-- Group the bracken at the crown edge, with hazel-sized shrubs in the wider gaps.
			local shrubs = key == "C" or i == 2
			for _, shrub in { false, true } do
				if shrub and not shrubs or not shrub and (i == 2 or i == 5) then continue end
				for j = 1, 32 do
					local a = math.rad(yaw + 137*j)
					local r = math.max(2.85*p.Trunk*scale + 3, p.Crown*scale + 0.5) + j%9
					local tx, tz = x+r*math.cos(a), z+r*math.sin(a)
					if shrub and underCrown(tx, tz) then continue end
					local class = if shrub then "Shrub" else "Fern"
					local plant = if shrub then "Understory_Shrub_Small" else "Fern_Bracken"
					if bank("Under_" .. key .. i .. class, class, plant, tx, tz, 0.78 + 0.07*(i%4), (yaw+79*j)%360) then break end
				end
			end
		end
	end
	slopeGrove("B", SliceDressing.LookEyes[2], 1, -137, {
		{ 19.5, 24, "Canopy_Tree_A", 0.75, 127 }, { 64, 92, "Canopy_Tree_A", 1.55, 24 },
		{ 100, 68, "Canopy_Tree_B", 0.75, 304 }, { 112, 24, "Canopy_Tree_A", 1.25, 212 },
	})
	slopeGrove("C", SliceDressing.LookEyes[3], -92, -175, {
		{ 55, 77, "Old_Gnarled_Tree", 1.25, 278 }, { 76, 62, "Canopy_Tree_B", 0.75, 46 },
		{ 126, 68, "Old_Gnarled_Tree", 1, 93 }, { 112, 41, "Canopy_Tree_B", 1.05, 167 },
		{ 139, 107, "Canopy_Tree_B", 1.55, 241 },
	})
	-- Arc stations follow each bend. Keep the entire rotated footprint off the tread.
	local function dressVerge(ln: any, stations: { number })
		local k = 2
		for i, arc in stations do
			step()
			while ln.cum[k] and ln.cum[k] < arc do k += 1 end
			if not ln.cum[k] then break end
			local a, b = ln.P[k-1], ln.P[k]
			local run = ln.cum[k] - ln.cum[k-1]
			local dx, dz = (b[1]-a[1])/run, (b[2]-a[2])/run
			local class, pick, scale = "Fern", "Fern_Bracken", 0.32 + 0.12*rand(arc, i, 981)
			if arc == 337 or arc == 501 or arc == 578 or arc == 874 then
				class, pick, scale = "Deadwood", if i == 3 then "Exposed_Roots_A" else "Exposed_Roots_B", 0.23
			elseif arc == 344 or arc == 458 or arc == 591 then
				class, pick, scale = "Rock", "Boulder_Granite_C", 0.22
			end
			local piece, rule = P[pick], (SliceDressing.Scatter :: any)[class]
			local radius = piece.Radius * scale
			for j = 1, 12 do
				local along = arc - ln.cum[k-1] + math.floor(j/2)*1.7
				local off = (if (i+j)%2 == 0 then 1 else -1) * (2.7 + radius + 4*rand(arc, j, 982))
				local x, z = a[1]+dx*along-dz*off, a[2]+dz*along+dx*off
				if nearRoad(x,z) < 2.5 + radius or hostile(x,z,class,list,offBellwood,lanes,rule.Tall == true)
					or crowded(x,z,class,radius,piece.Trunk*scale) then continue end
				local close = false
				for _, e in SliceDressing.LookEyes do
					if class ~= "Fern" and worldDist(x,z,e[1],e[2]) < 12 + radius then close = true end
				end
				if close then continue end
				local h, paint, channel, chasm = Overworld.sampleAt(x,z)
				local slope = math.sqrt((Overworld.heightAt(x+4,z)-h)^2 + (Overworld.heightAt(x,z+4)-h)^2)/4
				if h <= 3 or channel >= 0.05 or chasm >= 0.01 or slope >= rule.MaxSlope
					or Overworld.materialAt(x,z,h,slope,paint,channel,chasm) ~= "Moss"
					or blocksSight(x,z,h,piece,scale) then continue end
				accept(class, "Moss_" .. arc, pick, x, z, h, scale, rand(arc,i,983), radius, piece.Trunk*scale, false)
				break
			end
		end
	end
	for _, ln in Overworld.terrainData().lanes do
		if ln.L.Road == "Altar_MonasteryGate>Altar_BellTerrace" then
			dressVerge(ln, { 578, 583, 591, 618, 686, 743, 874 })
		elseif ln.L.Road == "Altar_BellTerrace>F2_HermitHut" then
			dressVerge(ln, { 323, 337, 344, 408, 458, 474, 501, 509 })
		end
	end
	-- Totals and per-cell lists. A cell needs its own tile and every tile a hero footprint reaches (ground for the raycast).
	local cells: { [string]: any } = {}
	local meshParts, placeholderParts, tris, trisLod = 0, 0, 0, 0
	local function cellFor(key: string): any
		local c = cells[key]
		if not c then
			c = { Placements = {}, Needs = { [key] = true } }
			cells[key] = c
		end
		return c
	end
	for _, pl in placements do
		step()
		local piece = P[pl.Piece]
		if pl.Kind == "Scatter" then byClass[pl.Class] += 1 end
		if inStart(pl.X, pl.Z) then
			local shadow = startShadows[pl.Class]
			pl.CastShadow = if type(shadow) == "number" then piece.Size[2] * pl.Scale >= shadow else shadow
		end
		counts[pl.Piece] = (counts[pl.Piece] or 0) + 1
		meshParts += piece.MeshParts
		placeholderParts += piece.PlaceholderParts
		tris += piece.Tris
		trisLod += piece.TrisLod
		local c = cellFor(pl.Cell)
		table.insert(c.Placements, pl)
		if pl.Kind == "Hero" then
			local r = piece.Radius * pl.Scale
			for _, dx in { -r, 0, r } do
				for _, dz in { -r, 0, r } do
					c.Needs[SliceDressing.cellOf(pl.X + dx, pl.Z + dz)] = true
				end
			end
		end
	end
	local result = { GiantSkipped = skipped, Placements = placements, Counts = counts, ByClass = byClass, Cells = cells, MeshParts = meshParts, PlaceholderParts = placeholderParts, Tris = tris, TrisLod = trisLod,
		Bounds = { X0 = x0, X1 = x1, Z0 = z0, Z1 = z1 }, SetStats = setStats, Lanes = lanes, RoadSegments = roadSegs, Sights = sights, Glades = glades, CanopyLift = canopyLift }
	if not giantKit then built = result end
	return result
end

-- Review cameras with the eye resolved on the ground: { Id, Note, From = { X, Y, Z }, To = { X, Y, Z } }.
function SliceDressing.captures(): { any }
	local result = SliceDressing.build()
	local out: { any } = {}
	local function at(x: number, z: number, dy: number): any
		return { X = x, Y = Overworld.heightAt(x, z) + dy, Z = z }
	end
	local function onRoute(arc: number, off: number): (number, number)
		local px, pz, tx, tz = SliceDressing.pointAt(arc)
		return px - tz * off, pz + tx * off
	end
	for _, c: any in SliceDressing.Captures do
		local fx, fz = if c.From then c.From.X else 0, if c.From then c.From.Z else 0
		if c.FromArc then
			fx, fz = onRoute(c.FromArc, c.FromOff or 0)
		end
		local tx, tz, ty = 0, 0, c.ToDy or 0
		if c.ToHero then
			for _, pl in result.Placements do
				if pl.Id == c.ToHero then
					tx, tz = pl.X, pl.Z
					if c.ToFrac then -- aim at a fraction of the piece's height above the ground (scale is resolved at build)
						ty = c.ToFrac * SliceDressing.Pieces[pl.Piece].Size[2] * pl.Scale
					end
				end
			end
		elseif c.ToArc then
			tx, tz = onRoute(c.ToArc, c.ToOff or 0)
		end
		table.insert(out, { Id = c.Id, Note = c.Note, From = at(fx, fz, SliceDressing.Eye), To = at(tx, tz, ty) })
	end
	return out
end

return SliceDressing

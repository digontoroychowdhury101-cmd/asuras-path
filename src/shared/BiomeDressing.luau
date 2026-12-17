--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/BiomeDressing
-- Placement DATA for the four non-forest biomes (open-world issues 13-16): Amberfall Ravine (GoldenRavine), The Saltreach
-- (AridBasin), Frostmere Heads (Snowfields), The Ashen Stair (MountainAscent). Same data shape as SliceDressing so one builder
-- can consume both: Pieces (kit slots; planned names and intended sizes, NO mesh files exist), Hero placements, scatter rules,
-- Keep exclusions (reused from SliceDressing), plus what the slice did not need: roofed Interiors (caves, hall, gallery:
-- entrance, extents, AsuraShelter roof spans) and lift end-structures. Nothing here is built, mapped or an asset id.
-- Mass dressing with meshes is gated on the slice review; this module only fixes WHERE and WHAT SIZE.
-- A placement's Y is Overworld.heightAt at its foot (GX, GZ), as in the slice. Interior placements stand on their own floor Y.
--
-- Copied from SliceDressing because it does not export them (export wanted if one builder serves both): hash/rand, circles
-- (it looks pieces up in SliceDressing.Pieces), crowded.
local hasScript = pcall(function() return script.Parent end)
local Overworld: any = if hasScript then require(script.Parent.Overworld) else require("./Overworld")
local Slice: any = if hasScript then require(script.Parent.SliceDressing) else require("./SliceDressing")
local EasterEggs: any = if hasScript then require(script.Parent.EasterEggs) else require("./EasterEggs")
local Layout: any = if hasScript then require(script.Parent.LandmarkLayout) else require("./LandmarkLayout")
local WaystoneSigns: any = if hasScript then require(script.Parent.WaystoneSigns) else require("./WaystoneSigns")
local Greybox: any = if hasScript then require(script.Parent.MapGreybox) else require("./MapGreybox")

local BiomeDressing = {}

BiomeDressing.Seed = 20261116
BiomeDressing.Cell = Slice.Cell
BiomeDressing.Keep = Slice.Keep
BiomeDressing.MobLeash = Slice.MobLeash
BiomeDressing.Classes = { "Rock", "Tree", "Shrub", "Fern", "Grass" } -- own list: SliceDressing.Classes carries the forest's 13
BiomeDressing.Order = { "GoldenRavine", "AridBasin", "Snowfields", "MountainAscent" }
-- Yaw added at build, per piece. Every overworld generator authors a piece's front on Blender -Y, which the GLB carries as +Z, and the
-- Roblox import lands that on the model's local -Z: the LoadAsset readback puts the Forest waystone's ledge and hook, the Bazaar house's
-- door brass and lamps and the Bellwood shelter's steps on local -Z, and the Canyon Tomb's rows aim its door by -Z. Rows that aim a
-- front by local +Z (Overworld.routeFace, the precinct and Qasr court plans, the Colossal Sword's frame) turn half round here. The
-- model turns about its bounding-box foot centre, so a row that shifts by an authored foot offset (precinct(), the sword's place())
-- lands its pivot where planned. The Amberfall and Bazaar street rows (YawAdd) aim +Z too, so their houses, stalls, arcades, tents,
-- goods and the Bazaar well turn as well (win-133, after the 2 Dec Play look). The Amberfall wells and bells keep their yaw: their
-- buckets and ropes already face the road.
BiomeDressing.ImportYaw = {} :: { [string]: number }
for _, piece in {
	"Route_Waystone_Snow", "Route_Waystone_Basin", "Route_Waystone_Mountain", "Route_Pillar_Standing", "Route_Pillar_Broken",
	"Colossus_Fragment_Shoulder", "Colossus_Fragment_Fingers", "Vesper_Nave_West_Front", "Vesper_Nave_Arcade", "Vesper_Ossuary_Wall",
	"Vesper_Grave_Slab", "Vesper_Charnel_House", "Qasr_Caravan_Gate", "Qasr_Arcade_Gallery", "Qasr_Wind_Tower", "Qasr_Awning_Set",
	"Qasr_Court_Dome_House", "Qasr_Cistern_Court", "Qasr_Watch_Tower", "Qasr_Court_Flat_House", "Saltreach_Colossal_Sword",
	"Saltreach_Sword_Skirt", "Saltreach_Sword_Stele_1", "Saltreach_Sword_Stele_2", "Saltreach_Sword_Stele_3", "Saltreach_Sword_Stele_4",
	"Saltreach_Sword_Stele_5", "Saltreach_Sword_Stele_6",
	"Amber_House_A", "Amber_House_B", "Amber_TeaHouse", "Amber_Market_Stall", "Amber_Market_Stall_Wide", "Bazaar_House_A", "Bazaar_House_B",
	"Bazaar_Tower_House", "Bazaar_Stall_Spice", "Bazaar_Stall_Rugs", "Bazaar_Stall_Pottery", "Bazaar_Arcade", "Bazaar_Goods_Pile", "Bazaar_Tent",
	"Bazaar_Well", "Amber_Cliff_Dwelling_A", "Amber_Cliff_Dwelling_B",
} do
	BiomeDressing.ImportYaw[piece] = 180
end
-- Scatter pieces whose baked base is a flat pad (the one-piece snow tufts, win-134). Upright on a slope, one edge of the pad
-- stands proud of the snow (Studio 6d, 9 Dec), so they lean with the ground, at most ConformMaxTilt degrees; the blades lean
-- with them, which grass on a bank does too.
BiomeDressing.Conform = { Frost_Grass_Tuft_A_One = true, Frost_Grass_Tuft_B_One = true } :: { [string]: boolean }
BiomeDressing.ConformMaxTilt = 24
-- Orientation for a conforming piece from the ground's gradient (sx = dh/dx, sz = dh/dz) and its yaw in degrees: up is the
-- ground normal tipped back to ConformMaxTilt, right is the yawed +X laid into that plane. Returned as the Basis row the
-- dressing builder reads (right, then up), as for the chasm's chain tiles.
function BiomeDressing.conformBasis(sx: number, sz: number, yawDeg: number): { number }
	local ux, uy, uz = -sx, 1, -sz
	local m = math.sqrt(ux * ux + uy * uy + uz * uz)
	ux, uy, uz = ux / m, uy / m, uz / m
	local cap = math.rad(BiomeDressing.ConformMaxTilt)
	if uy < math.cos(cap) then
		local hl = math.sqrt(ux * ux + uz * uz)
		ux, uy, uz = ux / hl * math.sin(cap), math.cos(cap), uz / hl * math.sin(cap)
	end
	local yaw = math.rad(yawDeg)
	local rx, ry, rz = math.cos(yaw), 0, -math.sin(yaw) -- CFrame.Angles(0, yaw, 0) carries +X here
	local d = rx * ux + ry * uy + rz * uz
	rx, ry, rz = rx - d * ux, ry - d * uy, rz - d * uz
	local rl = math.sqrt(rx * rx + ry * ry + rz * rz)
	return { rx / rl, ry / rl, rz / rl, ux, uy, uz }
end
-- Per biome (the slice's numbers; TrisLod raised from 3.2M in win-124 for the Canyon Tomb and stone hand, per the creator's "no total
-- triangle cap"); test_biome_dressing asserts every biome stays inside.
BiomeDressing.Budget = { MeshParts = 3000, PlaceholderParts = 3400, Tris = 5000000, TrisLod = 3400000, Placements = 1900 }

-------------------------------------------------------------------------------------------------
-- Kit slots. Size = { X, Y up, Z } studs, pivot = foot centre. s() = one sub-mesh (MeshPart) with a full-footprint placeholder box.
-------------------------------------------------------------------------------------------------

local function s(name: string, material: string, color: { number }, tris: number, collide: boolean?, lod: boolean?, shape: string?): any
	return { Name = name, Material = material, Color = color, Tris = tris, B = { { 0, 0, 0, 1, 1, 1 } }, Collide = collide == true, Lod = lod == true, Shape = shape or "Block" }
end
local function steps(color: { number }, tris: number, n: number, rise: number, tread: number, width: number): any
	return { Name = "Stone", Material = "Slate", Color = color, Tris = tris, B = {}, Collide = true, Lod = false, Shape = "Steps", Steps = n, Rise = rise, Tread = tread, Width = width }
end
local function kit(size: { number }, sink: number, structure: boolean, subs: { any }, trunk: number?): any
	return { Size = size, Sink = sink, Structure = if structure then true else nil, Trunk = trunk, Subs = subs }
end

local AMB, AMBD, BRZ, TIM, STN, GLW = { 196, 148, 92 }, { 150, 104, 64 }, { 150, 112, 58 }, { 150, 62, 42 }, { 112, 108, 100 }, { 255, 190, 110 }
local SND, SLT, SNW, ICE, BAS = { 200, 176, 128 }, { 232, 230, 222 }, { 226, 232, 240 }, { 170, 205, 225 }, { 70, 68, 72 }
local BARK, REDB, DRY, BRG, PGR = { 84, 62, 46 }, { 128, 72, 56 }, { 150, 130, 70 }, { 170, 120, 60 }, { 226, 214, 160 }
local PINE, PINE2, FRO, GRS, ROK = { 40, 78, 60 }, { 56, 98, 74 }, { 150, 170, 160 }, { 110, 140, 70 }, { 104, 100, 94 }

local P: { [string]: any } = {
	-- Shared interiors (caves, cistern hall, cliff gallery)
	Cave_Mouth_Arch = kit({ 22, 16, 10 }, 0.5, true, { s("Stone", "Slate", STN, 3200, true), s("Trim", "Wood", TIM, 400) }),
	Cave_Brazier = kit({ 3, 6, 3 }, 0.1, true, { s("Bronze", "Metal", BRZ, 300, true), s("Glow", "Neon", GLW, 40) }),

	-- Amberfall Ravine: every placeholder now has a mesh (Amber_* rows below, resolved through BiomeDressing.Slots; win-118)

	-- The Saltreach
	Basin_Statue_Head = kit({ 26, 28, 30 }, 1.5, true, { s("Stone", "Sandstone", SND, 10000, true) }),
	Basin_Cistern_Pavilion = kit({ 22, 16, 16 }, 0.5, true, { s("Stone", "Sandstone", SND, 3500, true), s("Roof", "Slate", STN, 2000) }),
	Basin_Cistern_Stair = kit({ 12, 5, 22 }, 0.3, true, { steps(SND, 1500, 12, 0.4, 1.8, 12) }),
	Basin_Cistern_Stair_Mid = kit({ 12, 8, 22 }, 0.3, true, { steps(SND, 1500, 12, 0.6, 1.8, 12) }),
	Basin_Kiln_Shed = kit({ 30, 14, 20 }, 0.6, true, { s("Stone", "Sandstone", SND, 4200, true), s("Timber", "Wood", TIM, 3000, true), s("Roof", "Slate", STN, 2600) }),
	Basin_Kiln_Stack = kit({ 14, 42, 14 }, 1, true, { s("Brick", "Brick", AMBD, 5200, true) }),
	Basin_Clay_Heap = kit({ 10, 4, 10 }, 0.4, false, { s("Clay", "Mud", AMBD, 1500) }),
	Basin_Caravan_Post = kit({ 2, 10, 2 }, 0.5, true, { s("Timber", "Wood", { 112, 100, 88 }, 300, true) }), -- no art yet: weathered grey timber stand-in, never a red slab
	Basin_Canyon_Gate = kit({ 26, 22, 6 }, 0.8, true, { s("Stone", "Sandstone", SND, 5000, true) }),
	Basin_Ruin_Wall = kit({ 16, 8, 3 }, 0.5, true, { s("Stone", "Sandstone", SND, 1500, true) }),
	Basin_Obelisk = kit({ 5, 26, 5 }, 0.8, true, { s("Stone", "Sandstone", SND, 1800, true) }),
	Basin_Caravan_Wreck = kit({ 16, 7, 8 }, 0.5, false, { s("Timber", "Wood", TIM, 3600), s("Cloth", "Fabric", SND, 1200) }),
	Salt_Cairn = kit({ 4, 5, 4 }, 0.3, false, { s("Salt", "Salt", SLT, 600) }),
	Salt_Crystal_Cluster = kit({ 9, 8, 9 }, 0.5, false, { s("Salt", "Salt", SLT, 3000) }),

	-- Frostmere Heads
	Snow_Ruin_Wall = kit({ 14, 8, 3 }, 0.5, true, { s("Stone", "Slate", STN, 1400, true) }),
	Snow_Ruin_Pillar = kit({ 4, 14, 4 }, 0.6, true, { s("Stone", "Slate", STN, 600, true) }),
	Snow_Refuge_Hut = kit({ 24, 12, 18 }, 0.5, true, { s("Stone", "Slate", STN, 4000, true), s("Timber", "Wood", TIM, 3600, true), s("Roof", "Wood", TIM, 2400) }),
	Snow_Windbreak = kit({ 16, 7, 2.4 }, 0.4, true, { s("Stone", "Slate", STN, 800, true) }),
	Snow_Trail_Stake = kit({ 1.2, 14, 1.2 }, 0.6, true, { s("Pole", "Wood", TIM, 120, true), s("Banner", "Fabric", { 190, 40, 40 }, 80) }),
	Snow_Ice_Marker = kit({ 3, 9, 3 }, 0.4, true, { s("Ice", "Glacier", ICE, 400, true) }),
	Snow_Pass_Gate = kit({ 22, 18, 5 }, 0.6, true, { s("Stone", "Slate", STN, 2600, true) }),
	Snow_Pass_Cairn = kit({ 4, 5, 4 }, 0.3, false, { s("Stone", "Slate", STN, 600) }),

	-- The Ashen Stair
	Mtn_Thousand_Steps_Gate = kit({ 36, 34, 8 }, 1, true, { s("Stone", "Slate", STN, 7000, true), s("Timber", "Wood", TIM, 3000, true) }),
	Mtn_Pass_Gate = kit({ 24, 18, 5 }, 0.6, true, { s("Stone", "Slate", STN, 3600, true) }),
	Mtn_Stair_Run = kit({ 14, 12, 22 }, 0.4, true, { steps(STN, 2200, 14, 0.85, 1.6, 14) }),
	-- steeper flights for the summit ramp, where the ground climbs 13 to 19 studs per 22 (Run climbs 11.9): same footprint, higher treads
	Mtn_Stair_Low = kit({ 14, 7, 22 }, 0.4, true, { steps(STN, 2200, 14, 0.45, 1.6, 14) }),
	Mtn_Stair_Mid = kit({ 14, 14, 22 }, 0.4, true, { steps(STN, 2200, 14, 0.95, 1.6, 14) }),
	Mtn_Stair_Steep = kit({ 14, 19, 22 }, 0.4, true, { steps(STN, 2200, 14, 1.35, 1.6, 14) }),
	Mtn_Retaining_Wall = kit({ 18, 10, 3.6 }, 0.6, true, { s("Stone", "Slate", STN, 1600, true) }),
	Mtn_Refuge_Hall = kit({ 28, 14, 22 }, 0.6, true, { s("Stone", "Slate", STN, 5000, true), s("Timber", "Wood", TIM, 3800, true), s("Roof", "Slate", BAS, 2600) }),
	Mtn_Windbreak = kit({ 18, 8, 2.6 }, 0.4, true, { s("Stone", "Slate", STN, 900, true) }),
	Mtn_Lift_Station = kit({ 18, 24, 18 }, 0.8, true, { s("Stone", "Slate", STN, 3400, true), s("Timber", "Wood", TIM, 3000, true), s("Winch", "Metal", BRZ, 700) }),
	Mtn_Lift_Pylon = kit({ 6, 46, 6 }, 0.8, true, { s("Timber", "Wood", TIM, 2000, true) }),
	Mtn_Wind_Cairn = kit({ 4, 6, 4 }, 0.3, false, { s("Stone", "Slate", STN, 700) }),
	Mtn_Viewpoint_Cairn = kit({ 8, 9, 8 }, 0.5, false, { s("Stone", "Slate", STN, 1800) }),
}

-------------------------------------------------------------------------------------------------
-- Upload kits (lanes D5, K): every piece of assets/source/overworld/upload/{amberfall,saltreach,frostmere,ashen}/upload_manifest.json has a placeholder spec.
-- Data only: rows are { piece, family (v veg, r rock, b built, h hero), silhouette archetype (SIL below), X, Y up, Z, "Sub:tris ..." } copied from
-- the manifests (size_studs_xyz_roblox, sub_meshes), so sub names match the registry keys (<Piece>__<Sub>) and a real-mesh swap stays a data
-- change: Registry (generated module) -> Assets -> silhouette placeholder. test_biome_dressing checks every row against its own copy, +-5%.
-------------------------------------------------------------------------------------------------

local AMBERFALL_KIT: { any } = {
	{ "Amber_Maple_Red", "v", "Tree", 37.2, 42.0, 40.5, "Bark:1602 Leaves_Detail:9640 Leaves_Mass:3456" },
	{ "Amber_Stump", "v", "Column", 15.2, 7.3, 15.2, "Bark:756 Ends:18" },
	{ "Amber_Grass_Pale", "v", "Tuft", 6.8, 5.1, 7.1, "Blades:770" },
	{ "Amber_Maple_Gold", "v", "Tree", 45.2, 36.5, 40.5, "Bark:1984 Leaves_Detail:12064 Leaves_Mass:4320" },
	{ "Amber_RedTrunk_A", "v", "Tree", 34.0, 44.7, 31.9, "Bark:1036 Leaves_Detail:6280 Leaves_Mass:2304" },
	{ "Amber_RedTrunk_B", "v", "Tree", 25.4, 57.7, 25.5, "Bark:940 Leaves_Detail:5472 Leaves_Mass:2016" },
	{ "Amber_Cliff_Pine", "v", "Conifer", 30.4, 31.6, 25.8, "Bark:768 Leaves_Detail:2832 Leaves_Mass:1728" },
	{ "Amber_Maple_Sapling", "v", "Tree", 20.6, 19.2, 19.3, "Bark:856 Leaves_Detail:5472 Leaves_Mass:2016" },
	{ "Amber_Dead_Snag", "v", "Snag", 15.5, 37.9, 12.4, "Bark:698 Ends:14" },
	{ "Amber_Fallen_Log", "v", "Slab", 26.8, 6.1, 10.4, "Bark:840 Ends:28" },
	{ "Amber_Root_Tangle", "v", "Slab", 20.1, 5.8, 20.9, "Bark:864" },
	{ "Amber_Shrub_Dry", "v", "Plant", 12.2, 6.8, 13.8, "Leaves:3872 Stems:2592" },
	{ "Amber_Shrub_Sumac", "v", "Plant", 11.2, 7.0, 9.1, "Leaves:2976 Stems:2016" },
	{ "Amber_Fern_Bronze", "v", "Plant", 10.8, 2.7, 10.9, "Fronds:2112" },
	{ "Amber_Leaf_Litter_A", "v", "Slab", 20.6, 0.6, 21.1, "Leaves:5760 Twigs:200" },
	{ "Amber_Leaf_Litter_B", "v", "Slab", 16.5, 2.5, 16.6, "Leaves:7200" },
	{ "Amber_Grass_Dry", "v", "Tuft", 5.3, 2.5, 5.9, "Blades:600" },
	{ "Amber_Grass_Seed", "v", "Tuft", 5.6, 5.5, 5.1, "Blades:392 Seeds:768" },
	{ "Amber_Boulder_A", "r", "Rock", 20.7, 8.8, 12.9, "Stone:8000" },
	{ "Amber_Cliff_Wall_A", "r", "Rock", 42.3, 33.8, 27.1, "Stone:9040" },
	{ "Amber_Ledge_Overhang", "r", "Rock", 27.6, 19.5, 21.4, "Stone:4228" },
	{ "Amber_Cliff_Corner", "r", "Rock", 45.2, 29.9, 38.8, "Stone:14912" },
	{ "Amber_Spire", "r", "Tower", 12.9, 41.3, 13.2, "Stone:7124" },
	{ "Amber_Boulder_B", "r", "Rock", 13.6, 12.5, 8.9, "Stone:7680" },
	{ "Amber_Boulder_C", "r", "Rock", 32.1, 4.4, 12.0, "Stone:6720" },
	{ "Amber_Scree_A", "r", "Slab", 21.5, 2.6, 20.0, "Stone:1620" },
	{ "Amber_Scree_B", "r", "Slab", 17.5, 2.6, 18.5, "Stone:2200" },
	{ "Amber_Cliff_Wall_B", "r", "Rock", 29.8, 48.1, 21.2, "Stone:11632" },
	{ "Amber_Ledge_Long", "r", "Slab", 33.6, 5.2, 14.7, "Stone:2948" },
	{ "Amber_Aqueduct_Span_A", "b", "Arcade", 24.0, 32.8, 8.9, "Arches:772 Deck:836 Piers:1320" },
	{ "Amber_Aqueduct_Span_Tall", "b", "Arcade", 24.0, 50.8, 10.0, "Arches:1472 Deck:1144 Piers:2420" },
	{ "Amber_Footbridge_Rope", "b", "Slab", 64.2, 11.5, 9.4, "Rope:1088 Stone:352 Timber:1056" },
	{ "Amber_Aqueduct_Span_Ruined", "b", "Arcade", 24.0, 29.8, 13.9, "Arches:1540 Deck:176 Piers:1012" },
	{ "Amber_Aqueduct_Abutment", "b", "Hall", 23.0, 32.8, 22.6, "Arches:196 Deck:836 Piers:2156" },
	{ "Amber_Stair_Run", "b", "Ramp", 12.4, 13.6, 24.1, "Steps:528 Walls:2112" },
	{ "Amber_Stair_Worn", "b", "Ramp", 12.4, 13, 24.1, "Steps:396 Walls:792" },
	{ "Amber_Retaining_Wall_A", "b", "Wall", 22.2, 11.1, 6.9, "Coping:308 Wall:1892" },
	{ "Amber_Retaining_Wall_B", "b", "Wall", 24.1, 10.1, 13.7, "Coping:264 Wall:2288" },
	{ "Amber_Shrine", "b", "Hall", 21.0, 22.3, 21.7, "Bronze:436 Glow:44 Roof:1312 Stone:660 Timber:352" },
	{ "Amber_Lantern_Stone", "b", "Column", 4.1, 10.6, 4.1, "Bronze:248 Glow:44 Stone:232" },
	{ "Amber_Lantern_Hanging", "b", "Column", 6.5, 12.2, 2.2, "Bronze:136 Glow:44 Rope:12 Timber:116" },
	{ "Amber_Rope_Rail", "b", "Wall", 13.4, 5.2, 1.4, "Rope:172 Timber:112" },
	{ "Amber_Cart", "b", "Slab", 21.4, 6.8, 8.7, "Timber:1920" },
	{ "Amber_Crate_Stack", "b", "Slab", 12.9, 6.7, 9.2, "Rope:408 Timber:1840" },
	{ "Amber_Aqueduct_Hero", "h", "Arcade", 120, 82.1, 25.9, "Arches:8732 Deck:4752 Piers:16720" },
	-- win-118: the ravine's placeholders made real, and the village (tools/blender/overworld/amberfall_ravine.py)
	{ "Amber_Mausoleum", "b", "Hall", 38.07, 30.6, 44.75, "Bronze:1144 Coping:1860 Glow:88 Roof:2680 Stone:1320 Timber:3432" },
	{ "Amber_Overlook_Pavilion", "b", "Hall", 34.77, 24.3, 34.73, "Bronze:840 Floor:176 Glow:560 Roof:2624 Stone:9020 Timber:3528" },
	{ "Amber_Parapet", "b", "Wall", 14.5, 4.9, 2.4, "Coping:328 Stone:924" },
	{ "Amber_Span_Pylon", "b", "Column", 7.0, 16.5, 8.25, "Bronze:162 Coping:952 Glow:44 Stone:160" },
	{ "Amber_Rope_Post", "b", "Column", 2.47, 9.5, 1.89, "Cloth:28 Rope:258 Timber:56" },
	{ "Amber_Lift_Station", "b", "Hall", 22.67, 25.21, 23.93, "Roof:1312 Rope:72 Stone:220 Timber:1564" },
	{ "Amber_Lift_Pylon", "b", "Tower", 6, 42.6, 24.07, "Bronze:140 Rope:72 Stone:44 Timber:648" },
	{ "Amber_Cliff_Stair", "b", "Ramp", 6, 22.1, 11.03, "Steps:968 Rope:92 Timber:200 Walls:968" },
	{ "Amber_Cliff_Stair_Low", "b", "Ramp", 6, 17.9, 11.03, "Steps:968 Rope:92 Timber:200 Walls:968" },
	{ "Amber_Cliff_Stair_Mid", "b", "Ramp", 6, 24.2, 11.03, "Steps:968 Rope:92 Timber:200 Walls:968" },
	{ "Amber_Cliff_Stair_Steep", "b", "Ramp", 6, 27.35, 11.03, "Steps:968 Rope:92 Timber:200 Walls:968" },
	{ "Amber_Cliff_Stair_Gentle", "b", "Ramp", 6, 11.6, 11.03, "Steps:968 Rope:92 Timber:200 Walls:968" }, -- win-134: the dwelling stair's 39-degree bed
	{ "Amber_Grotto_Landing", "b", "Slab", 20.4, 2.55, 14.17, "Bronze:168 Coping:88 Glow:60 Stone:880" },
	{ "Amber_Bell_Post", "b", "Column", 5.91, 12.02, 3.48, "Bronze:144 Cloth:32 Roof:736 Stone:88 Timber:148" },
	{ "Amber_Cairn", "r", "Rock", 2.93, 3.65, 2.9, "Stone:400" },
	{ "Amber_Cave_Rib", "b", "Arch", 18, 17.05, 3.0, "Stone:508" },
	{ "Amber_Cave_Roof", "b", "Slab", 24.7, 2.9, 23.75, "Stone:320" },
	{ "Amber_Cave_Stair", "b", "Ramp", 10, 8.57, 20.02, "Steps:440 Walls:440" },
	{ "Amber_House_A", "b", "Hall", 19.14, 18.7, 16.87, "Cloth:24 Glow:280 Plaster:176 Roof:1088 Stone:448 Timber:1840" },
	-- win-134: dwellings cut into the ravine's west wall on the terrace below the dwelling stair; their foot is 2.6 under the threshold
	{ "Amber_Cliff_Dwelling_A", "b", "Hall", 18.5, 14.56, 13.65, "Cloth:24 Glow:324 Plaster:588 Roof:924 Stone:572 Timber:2784 Walls:1716" },
	{ "Amber_Cliff_Dwelling_B", "b", "Hall", 18.85, 14.77, 13.65, "Bronze:100 Cloth:132 Glow:340 Plaster:588 Roof:1504 Rope:84 Stone:536 Timber:2804 Walls:1716" },
	{ "Amber_House_B", "b", "Hall", 16.94, 12.53, 14.66, "Cloth:24 Glow:280 Roof:1088 Stone:448 Timber:668" },
	{ "Amber_TeaHouse", "b", "Hall", 28.41, 21.8, 23.84, "Bronze:1080 Cloth:24 Glow:980 Goods:960 Plaster:220 Roof:2400 Stone:792 Timber:2548" },
	{ "Amber_Market_Stall", "b", "Hall", 11.69, 6.72, 7.83, "Cloth:132 Goods:1700 Rope:32 Timber:320" },
	{ "Amber_Market_Stall_Wide", "b", "Hall", 14.7, 6.72, 8.83, "Cloth:168 Goods:2080 Rope:32 Timber:320" },
	{ "Amber_Bell_Cluster", "b", "Arch", 11.24, 12.32, 3.73, "Bronze:720 Cloth:40 Roof:736 Stone:132 Timber:164" },
	{ "Amber_Banner_Pole", "b", "Column", 3.7, 19.2, 2.6, "Bronze:216 Cloth:144 Stone:44 Timber:40" },
	{ "Amber_Lantern_String", "b", "Wall", 20.9, 9.5, 1.1, "Cloth:192 Glow:980 Rope:222 Timber:80" },
	{ "Amber_Well", "b", "Column", 8.58, 9.75, 5.8, "Roof:736 Rope:26 Stone:676 Timber:240" },
	{ "Amber_Village_Gate", "b", "Arch", 22.23, 17.6, 5.06, "Bronze:260 Cloth:24 Roof:2368 Stone:528 Timber:320" },
}
local SALTREACH_KIT: { any } = {
	{ "Salt_Pan_Frame", "b", "Slab", 27.2, 9.0, 17.0, "Bund:528 Crust:264 Timber:582" },
	{ "Boardwalk_Straight", "b", "Slab", 16, 7.0, 5.4, "Rope:288 Timber:1072" },
	{ "Fisher_Hut_A", "b", "Hall", 17.2, 14.8, 14.6, "Roof:836 Stone:3608 Timber:2880" },
	{ "Salt_Pan_Channel", "b", "Slab", 32, 8.7, 12, "Crust:44 Stone:7040 Timber:760" },
	{ "Boardwalk_Steps", "b", "Ramp", 11.3, 11.0, 5.5, "Rope:88 Timber:784" },
	{ "Pier_Section", "b", "Slab", 22, 12.6, 8.6, "Timber:1964" },
	{ "Pier_End", "b", "Column", 12.1, 19, 8.8, "Iron:156 Lantern:44 Rope:172 Timber:1128" },
	{ "Net_Rack", "b", "Wall", 23.0, 11.8, 7.6, "Net:1008 Timber:136" },
	{ "Boat_Hull_A", "b", "Slab", 24.7, 7.3, 7.9, "Canvas:160 Hull:1440 Ribs:942" },
	{ "Boat_Hull_B", "b", "Slab", 21.0, 6.0, 6.4, "Hull:884 Ribs:1048" },
	{ "Fisher_Hut_B", "b", "Hall", 16.4, 17.8, 13.4, "Roof:396 Stone:1056 Timber:2936" },
	{ "Stone_Lantern_Salt", "b", "Column", 6.1, 13.9, 7.0, "Glow:28 Iron:28 Stone:460" },
	{ "Gate_Pier", "b", "Column", 10.7, 25.1, 8.8, "Iron:144 Stone:4400 Timber:44" },
	{ "Gate_Arch", "b", "Arch", 36.8, 28.7, 8.8, "Iron:456 Stone:8800 Timber:128" },
	{ "Saltreach_Gate_Statue", "h", "Tower", 70.2, 142.8, 46.6, "Anchor:532 Arms:1336 Base:9328 Body:6832 Cords:156 Head:4020" },
	{ "Sea_Stack_Base", "r", "Rock", 30.7, 18.5, 25.0, "Stone:8000" },
	{ "Tide_Boulder_A", "r", "Rock", 20.5, 9.2, 13.8, "Stone:8000" },
	{ "Salt_Crust_Slab_A", "r", "Slab", 33.4, 2.4, 22.1, "Crust:528" },
	{ "Sea_Stack_Mid", "r", "Tower", 17.5, 16, 18.7, "Stone:5120" },
	{ "Sea_Stack_Cap", "r", "Rock", 15.3, 16.3, 15.4, "Stone:5440" },
	{ "Tide_Boulder_B", "r", "Rock", 14.0, 11.4, 8.8, "Stone:7680" },
	{ "Tide_Boulder_C", "r", "Rock", 28.3, 4.4, 12.9, "Stone:6720" },
	{ "Salt_Crust_Slab_B", "r", "Slab", 29.0, 2.5, 26.1, "Crust:440" },
	{ "Shore_Cliff_A", "r", "Rock", 44.8, 24.6, 11.3, "Stone:5120" },
	{ "Shore_Cliff_B", "r", "Rock", 47.9, 27.5, 11.7, "Stone:6400" },
	{ "Shore_Cliff_Corner", "r", "Rock", 32.6, 27.3, 38.6, "Stone:6400" },
	{ "Salt_Pine_A", "v", "Conifer", 36.9, 53.8, 31.5, "Bark:1188 Needles_Detail:14016 Needles_Mass:7680" },
	{ "Dune_Scrub_A", "v", "Plant", 7.9, 3.1, 8.1, "Leaves:1080 Stems:414" },
	{ "Driftwood_Log", "v", "Slab", 23.4, 6.6, 7.2, "Wood:586" },
	{ "Salt_Pine_B", "v", "Conifer", 26.6, 35.8, 23.8, "Bark:1004 Needles_Detail:11232 Needles_Mass:6144" },
	{ "Salt_Pine_Dead", "v", "Snag", 21.7, 42.2, 15.8, "Bark:1572" },
	{ "Salt_Grass_Tuft", "v", "Tuft", 6.6, 3.3, 4.8, "Blades:770" },
	{ "Salt_Grass_Tall", "v", "Tuft", 9.5, 6.1, 6.2, "Blades:630" },
	{ "Dune_Scrub_B", "v", "Plant", 4.3, 1.7, 5.0, "Leaves:840 Stems:322" },
	{ "Driftwood_Pile", "v", "Slab", 17.9, 8.2, 15.7, "Wood:1722" },
	{ "Kelp_Wrack", "v", "Slab", 25.9, 1.1, 25.4, "Blades:336 Holdfast:320" },
	{ "Shore_Reeds", "v", "Plant", 9.9, 14.2, 8.1, "Blades:630 Heads:560" },
	-- The bazaar town (win-120, tools/blender/overworld/saltreach_bazaar.py): lime-washed houses, zellige portals, stalls, palms, lantern lines.
	{ "Bazaar_House_A", "b", "Hall", 23.35, 20.93, 18.19, "Brass:728 Clay:960 Cloth:1044 Glow:80 Plaster:3272 Stone:5940 Timber:3588" },
	{ "Bazaar_House_B", "b", "Hall", 23.23, 22.35, 14.6, "Brass:888 Glow:80 Plaster:3960 Stone:4532 Tile:956 Timber:624" },
	{ "Bazaar_Tower_House", "b", "Tower", 11.56, 27.12, 13.8, "Clay:1508 Cloth:744 Plaster:4116 Stone:3564 Tile:412 Timber:1756" },
	{ "Bazaar_Stall_Spice", "b", "Hall", 11.2, 7.8, 8.74, "Brass:876 Clay:1920 Cloth:652 Goods:2480 Rope:56 Sacks:824 Timber:576" },
	{ "Bazaar_Stall_Rugs", "b", "Hall", 15.43, 7.4, 10.72, "Cloth:816 Rope:16 Rugs:2700 Timber:448" },
	{ "Bazaar_Stall_Pottery", "b", "Hall", 11.2, 8.0, 9.92, "Brass:432 Clay:6016 Cloth:652 Glow:240 Timber:504" },
	{ "Bazaar_Arcade", "b", "Hall", 24.53, 17.84, 16.87, "Brass:432 Clay:5664 Glow:240 Goods:720 Plaster:3548 Sacks:1854 Stone:1320 Timber:724" },
	{ "Bazaar_Gate", "b", "Arch", 46.05, 28.56, 15.44, "Brass:1456 Cloth:608 Glow:160 Plaster:6532 Stone:1672 Tile:488 Timber:1240" },
	{ "Bazaar_Town_Wall", "b", "Wall", 24.01, 15.85, 5.3, "Plaster:1312 Stone:4764 Timber:88" },
	{ "Bazaar_Well", "b", "Column", 14.8, 8.0, 14.8, "Brass:202 Clay:744 Rope:40 Stone:1336 Tile:112 Timber:180 Water:60" },
	{ "Bazaar_Palm_A", "v", "Tree", 22.95, 39.42, 22.71, "Dates:1560 Fronds:12160 Trunk:2264" },
	{ "Bazaar_Palm_B", "v", "Tree", 21.79, 26.95, 21.31, "Dates:1560 Fronds:10336 Trunk:1736" },
	-- "v": strung across the street at head height, so nothing on it collides (a "b" piece makes every sub solid)
	{ "Bazaar_Lantern_Line", "v", "Wall", 23.4, 12.6, 1.05, "Brass:720 Cloth:480 Glow:400 Rope:198 Timber:184" },
	{ "Bazaar_Tent", "b", "Hall", 19.45, 7.9, 13.31, "Brass:364 Clay:656 Cloth:2116 Rope:48 Rugs:744 Timber:260" },
	{ "Bazaar_Goods_Pile", "b", "Slab", 9.08, 2.78, 6.45, "Clay:1056 Goods:240 Rugs:128 Sacks:1380 Timber:672" },
	-- The Colossal Sword's corner shrines (win-122, tools/blender/overworld/saltreach_sword.py). The v1 blade and two-tier platform rows
	-- went in win-132: Sword v2 (below) replaced them; their uploads stay in the registry, unplaced.
	{ "Salt_Pillar_Shrine_A", "b", "Hall", 10.72, 18.26, 13.4, "Crust:480 Stone:1928" },
	{ "Salt_Pillar_Shrine_B", "b", "Hall", 12.64, 13.66, 15.51, "Crust:480 Stone:1764" },
	-- The Canyon Tomb (win-124, tools/blender/overworld/saltreach_tomb.py): the carved facade in its rock bedding, the cliff masses that
	-- flank it and the salt-drifted steps; and the giant stone hand by the palace (saltreach_stone_hand.py).
	{ "Salt_Canyon_Tomb_Facade", "h", "Tower", 64, 95.74, 56.94, "AtticAndUrn:3390 Columns:6744 Doorway:352 Frame:1768 Guardian_East:962 Guardian_West:962 InnerFrame:132 LowerBedding:14290 MiddleBedding:14000 Pediment:2356 UpperBedding:12890 Vestibule:220" },
	{ "Salt_Canyon_Cliff_A", "h", "Rock", 76, 104.27, 62.84, "LowerBedding:17007 MiddleBedding:16660 Talus:3640 UpperBedding:15341" },
	{ "Salt_Canyon_Cliff_B", "h", "Rock", 76, 108.66, 64.11, "LowerBedding:17007 MiddleBedding:16660 Talus:3640 UpperBedding:15341" },
	{ "Salt_Canyon_Tomb_Steps", "b", "Slab", 55.61, 6.2, 31.38, "Drifts:4872 Landing:220 Spalls:2600 Treads:1980" },
	{ "Saltreach_Stone_Hand", "h", "Rock", 85.76, 80.54, 48.24, "Finger_Stumps:4856 Hand_Fingers:10008 Hand_Palm:13102 Hand_Salt:4804 Hand_Thumb:5600 Hand_Wrist:2000 Spalls_Pinky_Tip:1600 Spalls_Ring_Finger:3168 Spalls_Shards:1182" },
	-- Qasr Melh courts (win-132, tools/blender/overworld/qasr_melh_courts.py): caravan iwan, gallery and badgir; market dome, awnings and
	-- gallery; the sunken cistern court; residential flat house and watch tower. One limewash, tile and timber atlas; one Body mesh each.
	{ "Qasr_Court_Dome_House", "b", "Hall", 20, 20.17, 21.47, "Body:5962" },
	{ "Qasr_Court_Flat_House", "b", "Hall", 18, 14.02, 16, "Body:2576" },
	{ "Qasr_Wind_Tower", "b", "Tower", 8, 34, 8, "Body:1076" },
	{ "Qasr_Arcade_Gallery", "b", "Hall", 32, 16.72, 10, "Body:6036" },
	{ "Qasr_Cistern_Court", "b", "Slab", 30, 14.33, 30, "Body:5596" },
	{ "Qasr_Caravan_Gate", "b", "Arch", 26, 28.69, 10, "Body:3378" },
	{ "Qasr_Awning_Set", "b", "Hall", 13.8, 8.3, 7.83, "Body:5472" },
	{ "Qasr_Watch_Tower", "b", "Tower", 11, 41.04, 11, "Body:5536" },
	-- Colossal Sword v2 (win-132, saltreach_sword.py revision 3): the sword with its edge inlay, and the sand skirt over the old platform.
	{ "Saltreach_Colossal_Sword", "h", "Tower", 28.23, 68.57, 16.22, "Blade:13200 Crust:2240 Hilt:1880 Sword_EdgeGlow:864 Wraps:5258" },
	{ "Saltreach_Sword_Skirt", "b", "Slab", 99.67, 6.17, 104.87, "Apron_Stones:5280 Sand_Apron:2016" },
	-- its approach stelae, split from Saltreach_Sword_Approach (work/win-132/split_approach.py): uprights 1, 3, 5; fallen 2, 4, 6
	{ "Saltreach_Sword_Stele_1", "b", "Column", 1.58, 6.27, 2.73, "Stelae:1088 Stelae_Crust:400" },
	{ "Saltreach_Sword_Stele_2", "b", "Slab", 2.05, 4.75, 1.96, "Stelae:576 Stelae_Crust:400" },
	{ "Saltreach_Sword_Stele_3", "b", "Column", 1.15, 4.36, 1.93, "Stelae:576 Stelae_Crust:400" },
	{ "Saltreach_Sword_Stele_4", "b", "Slab", 2.66, 5.14, 1.68, "Stelae:384 Stelae_Crust:400" },
	{ "Saltreach_Sword_Stele_5", "b", "Column", 1.78, 5.3, 2.29, "Stelae:1088 Stelae_Crust:400" },
	{ "Saltreach_Sword_Stele_6", "b", "Slab", 1.89, 4.73, 1.67, "Stelae:576 Stelae_Crust:400" },
}

local FROSTMERE_KIT: { any } = {
	{ "Frost_Fir_A", "v", "Conifer", 16.6, 47.5, 16.3, "Bark:254 Boughs:4524 Snow:4524" },
	{ "Frost_Fir_B", "v", "Conifer", 12.4, 61.5, 12.3, "Bark:254 Boughs:5436 Snow:5436" },
	{ "Frost_Fir_Broad", "v", "Conifer", 20.5, 35.5, 21.8, "Bark:254 Boughs:3216 Snow:3216" },
	{ "Frost_Fir_Sapling", "v", "Conifer", 8.2, 15.9, 8.7, "Bark:254 Boughs:1620 Snow:1620" },
	{ "Frost_Birch_A", "v", "Tree", 19.3, 31.2, 24.1, "Bark:908 Twigs:3360" },
	{ "Frost_Birch_B", "v", "Tree", 25.3, 23.1, 20.1, "Bark:796 Twigs:2800" },
	{ "Frost_Shrub_Frozen", "v", "Plant", 9, 5.5, 11, "Ice:980 Snow:2792 Stems:2072" },
	{ "Frost_Shrub_Small", "v", "Plant", 3.3, 2.7, 3.3, "Ice:260 Snow:712 Stems:504" },
	{ "Frost_Grass_Tuft_A_One", "v", "Tuft", 4.6, 2.9, 4.5, "Blades:446" },
	{ "Frost_Grass_Tuft_B_One", "v", "Tuft", 7.1, 4.9, 6.2, "Blades:726" },
	{ "Frost_Dead_Snag", "v", "Snag", 14.8, 36.7, 11.6, "Bark:698 Ends:14 Snow:344" },
	{ "Frost_Fallen_Log", "v", "Slab", 25.8, 6.4, 13.4, "Bark:520 Ends:28 Snow:2112" },
	{ "Frost_Boulder_A", "r", "Rock", 16.4, 7.3, 10, "Stone:7680" },
	{ "Frost_Boulder_B", "r", "Rock", 11.3, 10.3, 7.3, "Stone:7680" },
	{ "Frost_Boulder_C", "r", "Rock", 23.8, 3.9, 9.9, "Stone:6720" },
	{ "Frost_Ice_Shards_A", "r", "Rock", 14.7, 12.9, 16.4, "Base:1600 Ice:484" },
	{ "Frost_Ice_Shards_B", "r", "Rock", 9.2, 8.8, 7.8, "Base:1600 Ice:308" },
	{ "Frost_Cliff_Wall_A", "r", "Rock", 41.8, 34, 23.8, "Stone:8176" },
	{ "Frost_Cliff_Wall_B", "r", "Rock", 29.5, 47.5, 23, "Stone:11200" },
	{ "Frost_Cliff_Corner", "r", "Rock", 45.8, 29.8, 36.5, "Stone:17504" },
	{ "Frost_Scree_A", "r", "Slab", 20.1, 2.8, 19.8, "Stone:1620" },
	{ "Frost_Scree_B", "r", "Slab", 16.8, 2.4, 18.2, "Stone:2200" },
	{ "Frost_Fishing_Hut", "b", "Hall", 19.6, 14.4, 20.3, "Ice:44 Iron:56 Roof:24 Rope:14 Snow:536 Timber:2688" },
	{ "Frost_Cairn", "b", "Column", 11.4, 17.2, 9.9, "Stone:4800" },
	{ "Frost_Dock_Section", "b", "Slab", 29.2, 5.6, 19.8, "Ice:420 Snow:1056 Timber:984" },
	{ "Frost_Prayer_Flags", "b", "Wall", 34.4, 16, 8.6, "Flags:480 Footing:2560 Poles:184 Rope:140" },
	{ "Frost_Brazier", "b", "Column", 8.2, 10.5, 7.7, "Fire:456 Iron:406 Snow:112 Stone:44" },
	{ "Frost_Stair_Run", "b", "Ramp", 12.4, 13.9, 24.1, "Snow:1144 Steps:528 Walls:2112" },
	{ "Frost_Retaining_Wall", "b", "Wall", 25.9, 10.6, 11.2, "Coping:308 Snow:692 Wall:2068" },
	{ "Frost_Sled", "b", "Slab", 15.9, 4.6, 4.5, "Iron:232 Rope:104 Snow:192 Timber:980" },
	{ "Frost_Lantern", "b", "Column", 7, 12.3, 6.9, "Glow:44 Iron:248 Snow:216 Stone:232" },
	{ "Frost_Beacon_Hero", "h", "Tower", 18, 100, 18.1, "Fire:516 Stone:6432 Timber:3260" },
}
local ASHEN_KIT: { any } = {
	{ "Ash_Pine_A", "v", "Conifer", 17.3, 54.6, 19.8, "Bark:884 Boughs:2304 Boughs_Detail:3288" },
	{ "Ash_Lichen_B", "v", "Slab", 6.3, 0.7, 7.7, "Crust:400" },
	{ "Ash_Pine_B", "v", "Conifer", 15.8, 68.6, 16.3, "Bark:1036 Boughs:2880 Boughs_Detail:4104" },
	{ "Ash_Pine_C", "v", "Conifer", 19.4, 31, 17.8, "Bark:680 Boughs:1728 Boughs_Detail:2456" },
	{ "Ash_Snag_A", "v", "Snag", 13.9, 40.2, 12.3, "Bark:790 Ends:14" },
	{ "Ash_Snag_B", "v", "Snag", 12.2, 32.8, 12.8, "Bark:760 Ends:14" },
	{ "Ash_Snag_Fallen", "v", "Slab", 23.6, 5.5, 9.4, "Bark:680 Ends:28" },
	{ "Ash_Shrub", "v", "Plant", 12.7, 6.7, 11.5, "Leaves:3952 Stems:2664" },
	{ "Ash_Shrub_Small", "v", "Plant", 5.8, 3.7, 7.1, "Leaves:2640 Stems:1764" },
	{ "Ash_Tussock_A", "v", "Tuft", 7.3, 3, 7.5, "Blades:910" },
	{ "Ash_Tussock_B", "v", "Tuft", 5.1, 2.5, 4.9, "Blades:350" },
	{ "Ash_Lichen_A", "v", "Slab", 8.2, 0.8, 8.6, "Crust:720" },
	{ "Ash_Boulder_A", "r", "Rock", 19.4, 9.9, 12.1, "Stone:8000" },
	{ "Ash_Boulder_B", "r", "Rock", 13.5, 11.3, 8.4, "Stone:7680" },
	{ "Ash_Boulder_C", "r", "Rock", 30.5, 4.6, 11.7, "Stone:6720" },
	{ "Ash_Scree_A", "r", "Slab", 18.2, 2.8, 21.3, "Stone:1620" },
	{ "Ash_Scree_B", "r", "Slab", 17.8, 2.5, 19, "Stone:2200" },
	{ "Ash_Cliff_Switchback_A", "r", "Rock", 40.7, 33.9, 23.7, "Stone:6820" },
	{ "Ash_Cliff_Switchback_B", "r", "Rock", 30.6, 46.1, 20, "Stone:6856" },
	{ "Ash_Cliff_Corner", "r", "Rock", 45, 32.2, 37.6, "Stone:8000" },
	{ "Ash_Ledge", "r", "Slab", 33.5, 5.1, 15.8, "Stone:2948" },
	{ "Ash_Crag", "r", "Tower", 16.3, 41.3, 10.8, "Stone:16004" },
	{ "Ash_Stair_Run_Straight", "b", "Ramp", 14.4, 14.7, 22.6, "Steps:616 Walls:2464" },
	{ "Ash_Stair_Run_Long", "b", "Ramp", 10.8, 26.6, 45, "Steps:1232 Walls:4928" },
	{ "Ash_Stair_Run_Turn", "b", "Ramp", 25.1, 16.4, 25.1, "Steps:748 Walls:2992" },
	{ "Ash_Retaining_Wall_A", "b", "Wall", 18.2, 12.1, 7, "Coping:264 Wall:1540" },
	{ "Ash_Retaining_Wall_B", "b", "Wall", 22.1, 11.1, 12.3, "Coping:220 Wall:2068" },
	{ "Ash_Shrine_Pilgrim", "b", "Hall", 13, 15.8, 15.3, "Bronze:1028 Glow:44 Roof:1088 Stone:264 Timber:600" },
	{ "Ash_Prayer_Flags", "b", "Wall", 29.8, 17.4, 3.7, "Flags:336 Poles:144 Rope:136 Stone:176" },
	{ "Ash_Lantern_Stone", "b", "Column", 4.1, 10.6, 4.1, "Bronze:248 Glow:44 Stone:232" },
	{ "Ash_Rest_Pavilion", "b", "Hall", 30.3, 24.1, 30.4, "Bronze:656 Roof:1568 Stone:528 Timber:1588" },
	{ "Ash_Gate_Broken", "b", "Arch", 25, 18.2, 12.1, "Stone:1144 Timber:36" },
	{ "Ash_Summit_Pagoda", "h", "Tower", 60, 160.6, 60, "Bronze:4544 Roof:9440 Stone:4048 Timber:10824" },
	{ "Ash_Summit_Wing", "h", "Hall", 40, 60, 50, "Roof:3168 Stone:792 Timber:5892" },
	-- The Ashen Stair climb kit, revision 2 (win-133; ashen-stair-climb-plan.md): uploaded in split parts and registered. No row places
	-- them yet: the plan's probe table and chain-run fixes come first. The main mass leads each list, so a placeholder's body is the stone.
	{ "Ash_Guard_Post", "b", "Column", 15.21, 28, 15, "Masonry:2112 Soot_Hearth:628 Iron_Brazier:1292 Pennant_Cloth:256" },
	{ "Ash_Pilgrim_Shelter", "b", "Hall", 26.83, 19.6, 19.29, "Rock_Overhang:4000 Masonry_Cairns:3328 Timber_Hearth:596 Iron_Hardware:342 Prayer_Cloth:1376" },
	{ "Ash_Broken_Landing", "b", "Hall", 31.13, 15.65, 23.88, "Stair_Masonry:2024 Sheared_Rubble:1600 Iron_Cramps:384" },
	{ "Ash_Chain_Anchor", "b", "Column", 10.11, 15.81, 9.72, "Bedrock_Base:960 Rock_Collar:288 Iron_Ring:2488" },
	{ "Ash_Chained_Rock_A", "r", "Rock", 65.66, 53.55, 56.36, "Rock_Mass:7680 Iron_Bands:2736 Anchor_Stubs:3936 Soot_Clefts:616" },
	{ "Ash_Chained_Rock_B", "r", "Rock", 52.97, 46.09, 45.98, "Rock_Mass:6400 Iron_Bands:1744 Anchor_Stubs:2792 Soot_Clefts:396" },
	{ "Ash_Chain_Segment", "b", "Column", 19.95, 3.43, 3.43, "Iron_Links:2496" },
}
-- The route marker kit (win-132; route-markers-kit.md, RoutesKitRegistry): waystones, way-pillars and a Colossus fragment that mark the
-- long road runs across the four biomes. Route_Waystone_Forest dresses the Forest (SliceDressing). Colossus_Fragment_Fingers stays in
-- the registry only: the Arid Basin's LOD triangle budget has no room for it.
local ROUTES_KIT: { any } = {
	{ "Route_Waystone_Snow", "b", "Column", 7.3, 10.32, 7.15, "Cairn_Base:6602 Rope_Cloth:2892 Stele:4004" },
	{ "Route_Waystone_Mountain", "b", "Column", 6.62, 10.06, 4.91, "Cairn:6048 Capstone:6836" },
	{ "Route_Pillar_Standing", "b", "Column", 5.89, 21.07, 5.87, "Base:2260 Capital:2164 Shaft:9984" },
	{ "Route_Pillar_Broken", "b", "Slab", 15.44, 9.09, 10.74, "Base:2260 Drum_A:4224 Drum_B:4032 Drum_C:4032 Stump:7392" },
	{ "Colossus_Fragment_Shoulder", "b", "Rock", 28.92, 16.96, 25.58, "Skin:12546" },
}
local ROUTES_BASIN_KIT: { any } = { -- its own looks: a sandstone stele where the Snowfields one is slate
	{ "Route_Waystone_Basin", "b", "Column", 9.14, 9.58, 6.48, "Rubble:1086 Salt_Crust:1216 Stele:17688" },
}
-- The Vesperhold precincts (win-132; vesperhold-precincts-plan.md, PrecinctsKitRegistry): a roofless nave and an ossuary court on the
-- P3 pinnacle, all in one frost-and-lichen stone atlas. Two uploaded pieces stay in the registry only: Vesper_Viaduct_Span and
-- Vesper_Gargoyle replace the V2 bays that GothicCitadel builds from VesperholdLayout (a castle change, not a dressing row).
local PRECINCTS_KIT: { any } = {
	{ "Vesper_Nave_West_Front", "b", "Arch", 69.9, 89.04, 15.8, "Stone:17720" },
	{ "Vesper_Nave_Arcade", "b", "Arcade", 30.00, 59.70, 24.40, "Stone:7576" },
	{ "Vesper_Ossuary_Wall", "b", "Wall", 40.01, 15.09, 5.99, "Stone:16060" },
	{ "Vesper_Grave_Slab", "b", "Slab", 16.68, 7.53, 8.4, "Stone:8214" },
	{ "Vesper_Charnel_House", "b", "Hall", 24, 21.8, 19.95, "Stone:13376" },
}
-- The Frostmere Ice Dragon (LANDMARK-BUILD-SPEC section 4): blockouts until its GLBs upload, then FrostmereKitRegistry takes over. Kept apart from
-- FROSTMERE_KIT so that manifest's row count (test_biome_dressing) is unchanged. Sizes and tris from parts/dragon.json; the bones collide in the
-- placeholder (hero family), the ice heaves do not.
local DRAGON_KIT: { any } = {
	{ "Frost_Dragon_Skull", "h", "Rock", 64.51, 67.81, 193.98, "Cranium:15156 HornsTeeth:13052 IceHeaveIcicles:3700 Jaw:11500" },
	{ "Frost_Dragon_RibArch_Tall", "h", "Arch", 61.52, 55.41, 44.05, "Bone:8304 Ice:5986 Snow:124" },
	{ "Frost_Dragon_RibArch_Broken", "h", "Arch", 58.67, 41.8, 29.53, "Bone:4208 Ice:2424 Snow:108" },
	{ "Frost_Dragon_SpineTail", "h", "Wall", 20.75, 27.73, 133.91, "Ice:2726 Snow:440 TailTip:2732 Vertebrae:9408" },
	{ "Frost_Dragon_IceHeave_A", "r", "Slab", 24.82, 7.64, 15.55, "IceSlabs:900 SnowDrift:960" },
	{ "Frost_Dragon_IceHeave_B", "r", "Slab", 16.8, 5.91, 12.76, "IceSlabs:704 SnowDrift:1600" },
}

local FROST_OBS_KIT: { any } = {
	{ "Frost_Obs_Pier", "h", "ObservatoryPier", 36.8, 74.83, 35.49, "Bronze:1132 Ice:3460 Snow:808 Stone:3098" },
	{ "Frost_Obs_PierSnapped", "h", "ObservatoryPierSnapped", 43.62, 48.3, 42.65, "Bronze:1032 Ice:2280 Snow:3292 Stone:3348" },
	{ "Frost_Obs_Rib", "h", "ObservatoryRib", 150.21, 81.25, 25.2, "Bronze:5216 Ice:940 Snow:1512" },
	{ "Frost_Obs_RibBroken", "h", "ObservatoryRib", 44.96, 53.66, 6.59, "Bronze:4284 Ice:240 Snow:632" },
	{ "Frost_Obs_Armillary", "h", "Tower", 45.44, 26.64, 29.76, "Bronze:2648 Ice:1020 Snow:2304 Stone:3694" },
	{ "Frost_Obs_Balustrade", "h", "Wall", 16.2, 9.82, 2.6, "Ice:140 Snow:192 Stone:1350" },
}
local LOOKS_FROST_OBS: { [string]: { any } } = {
	Stone = { "Slate", STN }, Bronze = { "Metal", BRZ, true }, Ice = { "Glacier", ICE }, Snow = { "Snow", SNW },
}
-- Centred silhouettes offset from the rib spring or the start of the rail.
local OBS_SILHOUETTE_X: { [string]: number } = { Frost_Obs_Rib = 69.79, Frost_Obs_RibBroken = 16.17, Frost_Obs_Balustrade = 7.9 }

local OSS_TOWER = "Frost_OssuaryBellTower"
local OSS_TOWER_FRONT = 78
local OSS_KIT: { any } = {
	{ OSS_TOWER, "h", "Tower", 175.17, 343, 212.37,
		"Stone_PlinthFront:3976 Stone_PlinthFlanks:12012 Stone_Belfry:1216 Stone_Stage0:1624 Stone_Stage1:1624 Stone_Stage2:2856 Stone_Stair:5744 "
		.. "Bone_Frieze:144 Bone_Porch:2400 Bone_Ribs:2592 Bronze:764 Glow_Lanterns:1540 Ice_Back:6594 Ice_Cascades:15540 Ice_Flanks:5344 Ice_Fringe:10568 "
		.. "Iron:8232 Oak_Frame:88 Rope:60 Skull_PorchLo0:16713 Skull_PorchLo1:4333 Skull_PorchSkull:3176 Skull_WindowsLo0:16713 Skull_WindowsLo1:16713 Skull_WindowsLo2:16713 Skull_WindowsLo3:16713 Skull_WindowsLo4:5571 "
		.. "Snow:4952 Trim_Lower:9828 Trim_Middle:8904 Trim_Plinth:9104 Trim_Upper:12568 Void:936 Stone_Crown:412" },
	{ "Frost_OssuaryGreatBell", "h", "Slab", 30.8, 28.12, 23, "Bronze:2016 Fittings:388" },
	{ "Frost_OssuaryMourningBell", "h", "Slab", 6, 7.8, 6, "Bronze:1152 Fittings:240" },
}
-- The Gate Terrace arch and its fingerpost (ROUTE_STUDY.md 7.1; gate_terrace_arch.py, waystone_sign.py): Frostmere upload manifest
-- rows, kept apart from FROSTMERE_KIT so the test's 32-row copy stands. Both share the GateArch atlas, so the upload joins sub-meshes
-- (tools/assets/glb_merge.py; Snowfields sits at its MeshParts budget): the arch's plinths, buttresses and imposts are Base, its walls,
-- ring and coping Walls, its pinnacles and snow caps Crown, its bell and emblem Bronze; the post's stone and straps are Body. The
-- arch's plinth runs 2 below grade (bbox y -2 to 51.02); the sign's arms are their own pieces, each the size of its board and knee brace.
local GATE_KIT: { any } = {
	{ "Frost_Gate_Arch", "h", "Arch", 66.05, 53.02, 15.27,
		"Base:13938 Bronze:8608 Crown:16891 Walls:17729" },
	{ "Waystone_Sign_Post", "b", "Column", 2.02, 11.65, 2.02, "Body:8168" },
	{ "Waystone_Sign_ArmHigh", "b", "Slab", 8.51, 2.91, 0.42, "Stone:776" },
	{ "Waystone_Sign_ArmLow", "b", "Slab", 8.51, 2.91, 0.42, "Stone:752" },
	-- The lookout ledge lantern: Frost_Lantern's four subs baked onto one mesh and one 2048 set (frost_lantern_one.py), so it costs
	-- one MeshPart where Snowfields has one left. Its glass glows through an emissive mask (AsuraForestFinish 88666178213908).
	{ "Frost_Lantern_One", "b", "Column", 6.98, 12.26, 6.93, "Stone:740" },
}

local ROPE, SALTW, IRON, CANVAS, TWIG = { 150, 125, 85 }, { 128, 108, 84 }, { 74, 74, 80 }, { 210, 200, 176 }, { 120, 92, 60 }
-- Material and colour by the sub name's first word, per kit (the stone palette differs: amber sandstone against pale shore stone).
local LOOKS_AMBER: { [string]: { any } } = {
	Bark = { "Wood", BARK }, Ends = { "Wood", { 170, 140, 100 } }, Stems = { "Wood", BARK }, Twigs = { "Wood", TWIG }, Leaves = { "Grass", DRY }, Blades = { "Grass", PGR }, Seeds = { "Grass", DRY }, Fronds = { "Grass", BRG },
	Stone = { "Sandstone", AMB }, Timber = { "Wood", TIM }, Bronze = { "Metal", BRZ }, Glow = { "Neon", GLW }, Rope = { "Fabric", ROPE }, Roof = { "Slate", STN }, Coping = { "Sandstone", AMBD },
	Arches = { "Sandstone", AMBD }, Piers = { "Sandstone", AMB }, Deck = { "Slate", STN }, Steps = { "Sandstone", AMB }, Walls = { "Sandstone", AMBD }, Wall = { "Sandstone", AMB },
	Floor = { "Slate", STN }, Plaster = { "Concrete", { 218, 200, 160 } }, Cloth = { "Fabric", { 150, 40, 32 } }, Goods = { "Wood", { 170, 120, 60 } },
}
local TOMB, CLIFF = { 196, 146, 110 }, { 176, 128, 94 }
local LOOKS_SALT: { [string]: { any } } = {
	Bark = { "Wood", SALTW }, Wood = { "Wood", SALTW }, Needles = { "Grass", PINE2 }, Leaves = { "Grass", DRY }, Stems = { "Wood", SALTW }, Blades = { "Grass", PGR }, Heads = { "Grass", DRY },
	Holdfast = { "Wood", TWIG }, Stone = { "Limestone", SND }, Timber = { "Wood", SALTW }, Iron = { "Metal", IRON }, Glow = { "Neon", GLW }, Lantern = { "Neon", GLW }, Rope = { "Fabric", ROPE },
	Roof = { "Slate", STN }, Bund = { "Sandstone", SND }, Crust = { "Salt", SLT }, Canvas = { "Fabric", CANVAS }, Hull = { "Wood", SALTW }, Ribs = { "Wood", TWIG }, Net = { "Fabric", ROPE },
	Anchor = { "Metal", IRON }, Arms = { "Sandstone", SND }, Base = { "Slate", STN }, Body = { "Sandstone", SND }, Cords = { "Fabric", ROPE }, Head = { "Sandstone", SND },
	Plaster = { "Concrete", { 226, 218, 200 } }, Tile = { "Marble", { 64, 150, 160 } }, Clay = { "Concrete", { 178, 108, 68 } }, Cloth = { "Fabric", { 172, 64, 44 } },
	Brass = { "Metal", { 176, 140, 70 } }, Goods = { "Wood", { 170, 110, 50 } }, Sacks = { "Fabric", { 182, 162, 122 } }, Rugs = { "Fabric", { 140, 44, 40 } },
	Trunk = { "Wood", { 122, 98, 72 } }, Fronds = { "Grass", { 110, 128, 62 } }, Dates = { "Wood", { 140, 72, 32 } }, Water = { "Glass", { 60, 110, 120 } },
	Blade = { "Metal", IRON }, Hilt = { "Metal", IRON }, Wraps = { "Fabric", ROPE }, Drift = { "Salt", SLT }, Lower = { "Limestone", SND }, Upper = { "Limestone", SND },
	Steps = { "Limestone", SND },
	-- Canyon Tomb: rose sandstone carving, darker bedded cliff rock, a black doorway; the hand in the same sandstone
	AtticAndUrn = { "Sandstone", TOMB }, Columns = { "Sandstone", TOMB }, Frame = { "Sandstone", TOMB }, InnerFrame = { "Sandstone", TOMB },
	Guardian = { "Sandstone", TOMB }, Pediment = { "Sandstone", TOMB }, Vestibule = { "Sandstone", { 92, 66, 50 } }, Doorway = { "Slate", { 26, 20, 18 } },
	LowerBedding = { "Sandstone", CLIFF }, MiddleBedding = { "Sandstone", CLIFF }, UpperBedding = { "Sandstone", CLIFF }, Talus = { "Sandstone", CLIFF },
	Treads = { "Sandstone", TOMB }, Landing = { "Sandstone", TOMB }, Spalls = { "Sandstone", CLIFF }, Drifts = { "Salt", SLT },
	Hand = { "Sandstone", SND }, Finger = { "Sandstone", SND },
	-- Colossal Sword v2 (win-132): the blade's edge inlay, the sand skirt and its half-sunk platform stones, the approach stelae
	Sword = { "Metal", IRON }, Apron = { "Limestone", SND }, Sand = { "Sand", SND }, Stelae = { "Sandstone", SND },
}
local LOOKS_FROST: { [string]: { any } } = {
	Bark = { "Wood", BARK }, Boughs = { "Grass", PINE }, Snow = { "Snow", SNW }, Twigs = { "Wood", TWIG }, Stems = { "Wood", TWIG }, Ice = { "Glacier", ICE }, Blades = { "Grass", PGR }, Ends = { "Wood", { 170, 140, 100 } },
	Stone = { "Slate", STN }, Base = { "Slate", STN }, Footing = { "Slate", STN }, Steps = { "Slate", STN }, Wall = { "Slate", STN }, Walls = { "Slate", BAS }, Coping = { "Slate", BAS }, Roof = { "Slate", BAS },
	Iron = { "Metal", IRON }, Rope = { "Fabric", ROPE }, Timber = { "Wood", TIM }, Poles = { "Wood", TIM }, Flags = { "Fabric", { 190, 40, 40 } }, Fire = { "Neon", GLW }, Glow = { "Neon", GLW },
}
local LOOKS_ASH: { [string]: { any } } = {
	Bark = { "Wood", BARK }, Boughs = { "Grass", PINE }, Leaves = { "Grass", PINE2 }, Stems = { "Wood", BARK }, Blades = { "Grass", GRS }, Crust = { "Grass", { 150, 160, 96 } }, Ends = { "Wood", { 170, 140, 100 } },
	Stone = { "Slate", STN }, Steps = { "Slate", STN }, Wall = { "Slate", STN }, Walls = { "Slate", BAS }, Coping = { "Slate", BAS }, Roof = { "Slate", BAS }, Bronze = { "Metal", BRZ }, Glow = { "Neon", GLW },
	Timber = { "Wood", TIM }, Poles = { "Wood", TIM }, Flags = { "Fabric", { 190, 40, 40 } }, Rope = { "Fabric", ROPE },
	-- the climb kit (win-133): each root takes the look of its nearest existing one (stone, the dark coping slate, iron, the flags)
	Masonry = { "Slate", STN }, Rock = { "Slate", STN }, Stair = { "Slate", STN }, Sheared = { "Slate", STN }, Bedrock = { "Slate", STN },
	Soot = { "Slate", BAS }, Iron = { "Metal", IRON }, Anchor = { "Metal", IRON }, Pennant = { "Fabric", { 190, 40, 40 } }, Prayer = { "Fabric", { 190, 40, 40 } },
}
local LOOKS_ROUTES: { [string]: { any } } = {
	Cairn = { "Slate", BAS }, Capstone = { "Slate", BAS }, Stele = { "Slate", STN }, Rope = { "Fabric", { 160, 70, 50 } }, Base = { "Limestone", ROK },
	Capital = { "Limestone", ROK }, Shaft = { "Limestone", ROK }, Drum = { "Limestone", ROK }, Stump = { "Limestone", ROK }, Skin = { "Slate", { 96, 92, 86 } },
}
local LOOKS_ROUTES_BASIN: { [string]: { any } } = { Stele = { "Sandstone", SND }, Rubble = { "Sandstone", SND }, Salt = { "Salt", SLT } }
local LOOKS_PRECINCTS: { [string]: { any } } = { Stone = { "Slate", { 104, 106, 112 } } } -- the castle's cold grey slate
local BONE, TEETH = { 214, 206, 188 }, { 232, 226, 206 }
local LOOKS_DRAGON: { [string]: { any } } = {
	Cranium = { "Limestone", BONE }, Jaw = { "Limestone", BONE }, HornsTeeth = { "Limestone", TEETH }, IceHeaveIcicles = { "Glacier", ICE }, Bone = { "Limestone", BONE },
	Ice = { "Glacier", ICE }, Snow = { "Snow", SNW }, Vertebrae = { "Limestone", BONE }, TailTip = { "Limestone", BONE }, IceSlabs = { "Glacier", ICE }, SnowDrift = { "Snow", SNW },
}
local LOOKS_OSS: { [string]: { any } } = {
	Bone = { "Limestone", BONE }, Bronze = { "Metal", BRZ }, Fittings = { "Metal", BRZ }, Glow = { "Neon", GLW },
	Ice = { "Glacier", ICE }, Iron = { "Metal", IRON }, Oak = { "Wood", TIM }, Rope = { "Fabric", ROPE },
	Skull = { "Limestone", TEETH }, Snow = { "Snow", SNW }, Stone = { "Slate", STN }, Trim = { "Slate", BAS }, Void = { "Slate", { 26, 28, 32 } },
}
-- The arch's masonry collides (the third field); its bell and emblem do not. Precise collision keeps the passage open
-- (SliceDressing.PreciseCollision).
local LOOKS_GATE: { [string]: { any } } = {
	Base = { "Slate", STN, true }, Walls = { "Slate", STN, true }, Crown = { "Slate", BAS, true }, Bronze = { "Metal", BRZ },
	Body = { "Slate", STN, true }, Stone = { "Slate", STN, true },
}
local LEAF_TINT: { [string]: { number } } = { Amber_Maple_Red = { 170, 56, 40 }, Amber_Maple_Gold = { 212, 164, 56 }, Amber_Maple_Sapling = { 190, 110, 50 }, Amber_RedTrunk_A = { 186, 98, 52 },
	Amber_RedTrunk_B = { 160, 84, 46 }, Amber_Cliff_Pine = PINE2, Amber_Shrub_Sumac = { 176, 48, 40 }, Amber_Leaf_Litter_A = { 170, 96, 48 }, Amber_Leaf_Litter_B = { 190, 128, 56 } }
-- Subs a character or a projectile meets (placeholder collision); plants, rock and glow never collide in the placeholder (as the scatter pieces above).
local HARD: { [string]: boolean } = { Floor = true, Stone = true, Timber = true, Piers = true, Arches = true, Deck = true, Steps = true, Walls = true, Wall = true, Coping = true, Hull = true, Bund = true,
	Base = true, Body = true, Crust = true, Footing = true, LowerBedding = true, MiddleBedding = true, UpperBedding = true, Columns = true, Frame = true,
	Guardian = true, Doorway = true, Treads = true, Landing = true, Hand = true,
	Stele = true, Cairn = true, Capstone = true, Shaft = true, Capital = true, Drum = true, Stump = true, Skin = true, -- the route markers (win-132)
	Masonry = true, Rock = true, Stair = true, Sheared = true, Bedrock = true, -- the Ashen climb kit (win-133)
	Bone = true, Cranium = true, Jaw = true, Vertebrae = true, TailTip = true } -- the Ice Dragon's bones
local UPRIGHT: { [string]: boolean } = { Tree = true, Conifer = true, Snag = true }

for _, group in { { AMBERFALL_KIT, LOOKS_AMBER }, { SALTREACH_KIT, LOOKS_SALT }, { FROSTMERE_KIT, LOOKS_FROST }, { ASHEN_KIT, LOOKS_ASH },
	{ ROUTES_KIT, LOOKS_ROUTES }, { ROUTES_BASIN_KIT, LOOKS_ROUTES_BASIN }, { PRECINCTS_KIT, LOOKS_PRECINCTS }, { DRAGON_KIT, LOOKS_DRAGON },
	{ FROST_OBS_KIT, LOOKS_FROST_OBS }, { OSS_KIT, LOOKS_OSS }, { GATE_KIT, LOOKS_GATE } } do
	for _, row in group[1] do
		local name, fam, arch, X, Y, Z = row[1], row[2], row[3], row[4], row[5], row[6]
		assert(P[name] == nil and Slice.Pieces[name] == nil, "BiomeDressing kit: duplicate piece " .. name)
		local subs = {}
		for subName, tris in string.gmatch(row[7], "(%S+):(%d+)") do
			local root = string.match(subName, "^[^_]+") :: string
			local look = group[2][root]
			assert(look, "BiomeDressing kit: no look for " .. subName)
			local color = if root == "Leaves" and LEAF_TINT[name] then LEAF_TINT[name] else look[2]
			local hard = (fam == "b" or fam == "h") and (HARD[root] == true or look[3] == true)
			table.insert(subs, s(subName, look[1], color, tonumber(tris) :: number, hard, string.find(subName, "_Detail$") ~= nil, if (root == "Bark" or root == "Trunk") and UPRIGHT[arch] then "Cylinder" else nil))
		end
		local sink = if fam == "h" then 3 elseif fam == "r" then math.clamp(0.1 * Y, 0.3, 2.5) elseif fam == "b" then (if Y < 12 then 0.3 else 0.8) elseif UPRIGHT[arch] then 0.8 else 0.2
		P[name] = kit({ X, Y, Z }, sink, fam == "b" or fam == "h", subs, if arch == "Tree" or arch == "Conifer" then 0.07 * math.max(X, Z) elseif arch == "Snag" then 0.15 * math.max(X, Z) else nil)
		P[name].Key, P[name].Fam, P[name].ArchHint = name, fam, arch
		if arch == "Tuft" then P[name].DoubleSided = true end
	end
end

-- The refined flights keep their placeholder's tread data on the Steps sub: the hero builder picks a flight's family member by Steps * Rise
-- and faces it up the slope, and BiomeDressingService draws the treads when the mesh is missing. { steps, rise, tread, width } (amberfall_ravine.py).
for name, t in { Amber_Cliff_Stair = { 22, 0.9, 0.5, 4.6 }, Amber_Cliff_Stair_Low = { 22, 0.7, 0.5, 4.6 }, Amber_Cliff_Stair_Mid = { 22, 1, 0.5, 4.6 },
	Amber_Cliff_Stair_Steep = { 22, 1.15, 0.5, 4.6 }, Amber_Cliff_Stair_Gentle = { 22, 0.4, 0.5, 4.6 }, Amber_Cave_Stair = { 10, 0.8, 2, 8.2 } } do
	local sb = P[name].Subs[1]
	assert(sb.Name == "Steps", "BiomeDressing: " .. name .. " needs Steps first")
	sb.Shape, sb.Steps, sb.Rise, sb.Tread, sb.Width, sb.B = "Steps", t[1], t[2], t[3], t[4], {}
end

-- Hero slots: the biome's landmark slot name (hero placements, tests) resolves to the uploaded hero's spec, so its registry keys are the hero's.
BiomeDressing.Slots = { Ravine_Aqueduct_Arch = "Amber_Aqueduct_Hero", Basin_Gate_Statue = "Saltreach_Gate_Statue", Basin_Statue_Hand = "Saltreach_Stone_Hand", Snow_Watch_Beacon = "Frost_Beacon_Hero",
	Summit_Temple_Pagoda = "Ash_Summit_Pagoda", Summit_Temple_Wing = "Ash_Summit_Wing",
	-- win-118: the Amberfall placeholders and the shared cave pieces
	Ravine_Mausoleum = "Amber_Mausoleum", Ravine_Overlook_Pavilion = "Amber_Overlook_Pavilion", Ravine_Overlook_Parapet = "Amber_Parapet",
	Ravine_Span_Pylon = "Amber_Span_Pylon", Ravine_Rope_Post = "Amber_Rope_Post", Ravine_Lift_Station = "Amber_Lift_Station", Ravine_Lift_Pylon = "Amber_Lift_Pylon",
	Ravine_Cliff_Stair = "Amber_Cliff_Stair", Ravine_Cliff_Stair_Low = "Amber_Cliff_Stair_Low", Ravine_Cliff_Stair_Mid = "Amber_Cliff_Stair_Mid",
	Ravine_Cliff_Stair_Steep = "Amber_Cliff_Stair_Steep", Ravine_Cliff_Stair_Gentle = "Amber_Cliff_Stair_Gentle", Ravine_Grotto_Landing = "Amber_Grotto_Landing", Ravine_Bell_Post = "Amber_Bell_Post", Ravine_Cairn = "Amber_Cairn",
	Cave_Rib_Arch = "Amber_Cave_Rib", Cave_Roof_Slab = "Amber_Cave_Roof", Cave_Stair_Run = "Amber_Cave_Stair" } :: { [string]: string }
for slot, hero in BiomeDressing.Slots do
	assert(P[hero] and P[slot] == nil, "BiomeDressing.Slots: " .. slot .. " / " .. hero)
	P[slot] = P[hero]
end
BiomeDressing.Pieces = P

-- Radius (footprint half-diagonal; crown radius for trees) and part / triangle counts, derived once (as SliceDressing).
-- A name the uploaded slice manifests also hold (the hero kit: aqueduct, beacon, gate statue, pagoda) takes the slice definition: the
-- manifest's real sizes and sub-mesh names are the truth, and the same registry keys resolve it for both modules.
BiomeDressing.Shared = {} :: { [string]: boolean }
for name in P do
	local sp = Slice.Pieces[name]
	if sp and not BiomeDressing.Slots[name] then
		P[name] = { Size = sp.Size, Sink = sp.Sink, Structure = sp.Structure, Trunk = sp.Trunk, Subs = sp.Subs }
		BiomeDressing.Shared[name] = true
	end
end
for name, p in P do
	local sz = p.Size
	if p.Radius then continue end -- a hero slot shares its hero's table
	p.Radius = if p.Trunk then 0.5 * math.max(sz[1], sz[3]) else 0.5 * math.sqrt(sz[1] ^ 2 + sz[3] ^ 2)
	p.Trunk = p.Trunk or p.Radius
	local n, tris, near = 0, 0, 0
	for _, sb in p.Subs do
		n += if sb.Shape == "Steps" then sb.Steps else #sb.B
		tris += sb.Tris
		near += if sb.Lod then 0 else sb.Tris
	end
	p.PlaceholderParts, p.Tris, p.TrisLod, p.MeshParts = n, tris, near, #p.Subs
end
-- The tower's keep-out is centred on the shaft, its authored pivot.
P[OSS_TOWER].Radius = math.sqrt(88.34 ^ 2 + 134.37 ^ 2)
P[OSS_TOWER].Trunk = P[OSS_TOWER].Radius

-------------------------------------------------------------------------------------------------
-- Paths. An edge key "A>B" is its road (Overworld.terrainData().Roads) or, where the edge has none (cave and scramble
-- nodes, shortcuts), the straight line between its nodes.
-------------------------------------------------------------------------------------------------

local paths: { [string]: any } = {}

local function pathOf(key: string): any
	local cached = paths[key]
	if cached then
		return cached
	end
	local pts: any = nil
	for _, r in Overworld.terrainData().Roads do
		if r.A .. ">" .. r.B == key then
			pts = r.Points
		end
	end
	if not pts then
		local a, b = key:match("^(.-)>(.+)$")
		local na, nb = Overworld.Nodes[a], Overworld.Nodes[b]
		assert(na and nb, "BiomeDressing: no edge " .. key)
		pts = { { na.Position.X, na.Position.Z, na.Position.Y }, { nb.Position.X, nb.Position.Z, nb.Position.Y } }
	end
	local arc = { 0 }
	for k = 2, #pts do
		arc[k] = arc[k - 1] + math.sqrt((pts[k][1] - pts[k - 1][1]) ^ 2 + (pts[k][2] - pts[k - 1][2]) ^ 2)
	end
	local path = { Points = pts, Arc = arc, Length = arc[#pts] }
	paths[key] = path
	return path
end
BiomeDressing.pathOf = pathOf

-- World x, z and unit tangent at arc length d along a path.
local function pointAt(path: any, d: number): (number, number, number, number)
	local pts, arc = path.Points, path.Arc
	d = math.clamp(d, 0, path.Length)
	local k = 2
	while k < #pts and arc[k] < d do
		k += 1
	end
	local p, q = pts[k - 1], pts[k]
	local t = (d - arc[k - 1]) / math.max(arc[k] - arc[k - 1], 1e-6)
	local dx, dz = q[1] - p[1], q[2] - p[2]
	local l = math.max(math.sqrt(dx * dx + dz * dz), 1e-6)
	return p[1] + dx * t, p[2] + dz * t, dx / l, dz / l
end

-------------------------------------------------------------------------------------------------
-- Hero specs. at() = absolute; edge() = on a path at Frac (0..1) or Arc studs, Off sideways (+ = right going A to B);
-- series() = every Step studs (Off alternates through a list), Clip drops what falls outside the region box.
-- Flags: Landmark (far silhouette, Persistent), Road (stands on the carriageway on purpose), Shelf / Cliff (stands on the
-- chasm shelf / a cliff face: slope and chasm checks waived), Masonry (stands on the Vesperhold castle's masonry at its own Y, not on
-- terrain), Foot = { lx, lz } ground sample, LiftEnd, Shelter.
-------------------------------------------------------------------------------------------------

local function with(t: any, extra: any?): any
	local out = {}
	for k, v in t do out[k] = v end
	for k, v in extra or {} do out[k] = v end
	return out
end
local function at(id: string, piece: string, x: number, z: number, yaw: number, extra: any?): any
	return with({ Id = id, Piece = piece, X = x, Z = z, Yaw = yaw, Scale = 1 }, extra)
end
local function edge(id: string, piece: string, key: string, frac: number, off: number, extra: any?): any
	return with({ Id = id, Piece = piece, Edge = key, Frac = frac, Off = off, Scale = 1 }, extra)
end
local function series(id: string, piece: string, key: string, step: number, off: any, extra: any?): any
	return with({ Id = id, Piece = piece, Edge = key, Step = step, Off = off, Series = true, Clip = true, Ground = true, AvoidRoad = 10, Scale = 1 }, extra)
end

local function portal(id: string): any
	for _, p in Overworld.Blockout.Portals do
		if p.Id == id then return p end
	end
	error("BiomeDressing: no portal " .. id)
end

-- Stair flights that share a footprint and differ in climb. A flight takes the member whose top tread ends within -1..+2 studs of the ground at its high end, or is dropped
-- (flat or sheer ground has nowhere to put it): columns stand from a flat underside, so a mismatched climb floats or buries the top.
local STAIR_FAMILY: { [string]: { string } } = {}
for _, family in { { "Ravine_Cliff_Stair_Gentle", "Ravine_Cliff_Stair_Low", "Ravine_Cliff_Stair", "Ravine_Cliff_Stair_Mid", "Ravine_Cliff_Stair_Steep" }, { "Basin_Cistern_Stair", "Basin_Cistern_Stair_Mid" },
	{ "Mtn_Stair_Low", "Mtn_Stair_Run", "Mtn_Stair_Mid", "Mtn_Stair_Steep" } } do
	for _, name in family do STAIR_FAMILY[name] = family end
end
BiomeDressing.StairFamily = STAIR_FAMILY

-- Stairs down a ramp (the blockout's stand-in slab): one flight per `rise` studs of drop, along A to B.
-- `taller` (optional) lists steeper variants of `piece` (rise ascending, 22 studs long): a flight takes the first whose climb reaches the ground's rise over its length.
local function rampStairs(ramp: any, piece: string, rise: number, taller: { { any } }?): { any }
	local out = {}
	local n = math.max(1, math.ceil(math.abs(ramp.A.Y - ramp.B.Y) / rise))
	local dx, dz = ramp.B.X - ramp.A.X, ramp.B.Z - ramp.A.Z
	local yaw = math.deg(math.atan2(dx, dz))
	for k = 1, n do
		local t = (k - 0.5) / n
		local x, z, pick = ramp.A.X + dx * t, ramp.A.Z + dz * t, piece
		if ramp.Cut and t >= ramp.Cut[1] and t <= ramp.Cut[2] then continue end -- open where another stair crosses (Overworld ramp Cut)
		if taller then
			local sx, sz = math.sin(math.rad(yaw)) * 11, math.cos(math.rad(yaw)) * 11
			local climb = math.abs(Overworld.heightAt(x + sx, z + sz) - Overworld.heightAt(x - sx, z - sz))
			for _, v in taller do
				if climb > v[2] then pick = v[1] end -- v = { piece, the ground climb above which it replaces the one before }
			end
		end
		table.insert(out, at(ramp.Id .. "_Stair_" .. k, pick, x, z, yaw, { Cliff = true }))
	end
	return out
end

local function bridgeEnds(bridge: any, piece: string, gap: number, extra: any?): { any }
	local out = {}
	local dx, dz = bridge.B.X - bridge.A.X, bridge.B.Z - bridge.A.Z
	local l = math.sqrt(dx * dx + dz * dz)
	local tx, tz = dx / l, dz / l
	local yaw = math.deg(math.atan2(tx, tz))
	for ei, end_ in { bridge.A, bridge.B } do
		for si, side in { 1, -1 } do
			local off = side * (bridge.Width / 2 + gap)
			table.insert(out, at(string.format("%s_End%d_%s", bridge.Id, ei, if si == 1 then "R" else "L"), piece, end_.X - tz * off, end_.Z + tx * off, yaw, extra))
		end
	end
	return out
end

local function liftEnds(lift: any, piece: string, pylon: string, pylons: number, side: number?): { any }
	local out = {}
	local dx, dz = lift.B.X - lift.A.X, lift.B.Z - lift.A.Z
	local l = math.sqrt(dx * dx + dz * dz)
	local yawAB = math.deg(math.atan2(dx, dz))
	table.insert(out, at(lift.Id .. "_StationA", piece, lift.A.X, lift.A.Z, yawAB, { LiftEnd = lift.Id }))
	table.insert(out, at(lift.Id .. "_StationB", piece, lift.B.X, lift.B.Z, yawAB + 180, { LiftEnd = lift.Id, Shelf = lift.ShelfB })) -- ShelfB: a seat in the chasm
	for k = 1, pylons do -- pylons up the line (both ends, inward), on the ground only
		local d = 40 + 38 * (k - 1)
		local s, spec = side or 20, { Ground = true, AvoidRoad = 12 }
		table.insert(out, at(lift.Id .. "_PylonA" .. k, pylon, lift.A.X + dx / l * d - dz / l * s, lift.A.Z + dz / l * d + dx / l * s, yawAB, spec))
		table.insert(out, at(lift.Id .. "_PylonB" .. k, pylon, lift.B.X - dx / l * d - dz / l * s, lift.B.Z - dz / l * d + dx / l * s, yawAB, spec))
	end
	return out
end

local function shelters(region: string, map: { [string]: string }): { any }
	local out = {}
	for _, sh in Overworld.Blockout.Shelters do
		if sh.Region == region and map[sh.Id] then
			table.insert(out, at("Shelter_" .. sh.Id, map[sh.Id], sh.X, sh.Z, sh.Yaw, { Shelter = sh.Id }))
		end
	end
	return out
end

local function ring(prefix: string, piece: string, cx: number, cz: number, r: number, n: number, extra: any?): { any }
	local out = {}
	for k = 1, n do
		local a = (k - 1) / n * math.pi * 2
		table.insert(out, at(string.format("%s_%02d", prefix, k), piece, cx + math.cos(a) * r, cz + math.sin(a) * r, math.deg(a) + 90, with({ Ground = true, AvoidRoad = 12 }, extra)))
	end
	return out
end

local function extend(list: { any }, more: { any })
	for _, m in more do table.insert(list, m) end
end

local function nodeXZ(id: string): (number, number)
	local p = Overworld.Nodes[id].Position
	return p.X, p.Z
end

-- Route markers (win-132; route-markers-kit.md): the world-routes audit's rows, each on its own ground beside the road it marks. Where
-- the audit's spot was too steep for the larger real piece, the site moved along the same road (route-markers-kit.md lists the moves).
-- Overworld.routeFace turns local +Z to the nearest point of the road and ImportYaw adds the import's half turn, so the carved front
-- faces the road. The frame is the piece's bounding-box foot,
-- so Sink = its depth below grade (the manifest's min_y) + bedding + the ground's fall across its footprint, keeping the downhill
-- side in the ground. AvoidRoad keeps every corner off the 16-stud carriageway at any yaw.
-- { min_y, bedding, footprint x, footprint z }
local ROUTE_FOOT: { [string]: { number } } = {
	Route_Waystone_Snow = { -0.55, 0.5, 7.3, 7.15 }, Route_Waystone_Basin = { -0.25, 0.3, 9.14, 6.48 }, Route_Waystone_Mountain = { -0.245, 0.2, 6.62, 4.91 },
	Route_Pillar_Standing = { -0.351, 0.3, 5.89, 5.87 }, Route_Pillar_Broken = { -1.344, 0.3, 15.44, 10.74 }, Colossus_Fragment_Shoulder = { -4.99, 0, 28.92, 25.58 },
}
local function routeMarker(id: string, piece: string, key: string, x: number, z: number): any
	local f = ROUTE_FOOT[piece]
	local yaw, fall = Overworld.routeFace(key, x, z, f[3], f[4])
	return at(id, piece, x, z, yaw, { Ground = true, AvoidRoad = 8 + 0.5 * math.sqrt(f[3] * f[3] + f[4] * f[4]), Sink = -f[1] + f[2] + fall })
end

-- Fingerposts (WaystoneSigns; waystone_sign.py): a post and an arm a leg, all on the post's grade. Each arm is its own piece so it
-- turns to its own road. Its board runs along local -X from its root in the post (Blender +X under the import's half turn, as
-- ImportYaw above), so a compass bearing b (north = -Z) takes yaw -(90 + b), b read from the post to the leg's point SIGN_AIM studs
-- out (far enough that the arm shows the road's heading, not the way to the junction a few studs off). A row's frame is the arm's bounding-box foot, SIGN_ARM[arm] = { x, y } from the post's foot; Foot samples the ground back at
-- the post (the Colossal Sword stelae's pattern) and Sink lifts the arm to its height. The post's plinth runs 0.81 below grade.
local SIGN_AIM, SIGN_POST_SINK, SIGN_POST_GRADE = 200, 1.01, 0.81
BiomeDressing.SignAim = SIGN_AIM
local SIGN_ARM: { [string]: { number } } = { ArmHigh = { -4.545, 6.25 }, ArmLow = { -4.555, 4.2 } }
local function signPost(name: string, x: number, z: number): { any }
	local rows = { at(name .. "Sign_Post", "Waystone_Sign_Post", x, z, 0, { Sink = SIGN_POST_SINK }) }
	for _, arm in WaystoneSigns.Signs[name].Arms do
		local tx, tz = pointAt(pathOf(arm.Leg), SIGN_AIM)
		local bearing = (math.deg(math.atan2(tx - x, z - tz)) + 360) % 360
		local yaw = -(90 + bearing)
		local r, f = math.rad(yaw), SIGN_ARM[arm.Arm]
		table.insert(rows, at(name .. "Sign_" .. arm.Arm, "Waystone_Sign_" .. arm.Arm, x + f[1] * math.cos(r), z - f[1] * math.sin(r), yaw,
			{ Sink = SIGN_POST_SINK - SIGN_POST_GRADE - f[2], Foot = { -f[1], 0 }, Sign = arm.Text, Bearing = bearing }))
	end
	return rows
end

-- Vesperhold precinct seats (win-132, vesperhold-precincts-plan.md). The pieces stand on the P2 and P3 pinnacle tops of the castle
-- (VesperholdLayout.Pinnacles; castle Y 150 and 280 above Overworld.Vesperhold). BiomeDressingService casts no terrain ray for a
-- Masonry row: it stands the piece MASONRY_LIFT studs above its Y (the service's VOXEL_LIFT). Sink takes those studs back, plus the
-- mesh's depth below its pivot, because the registry centres put the bounding-box foot on the frame.
-- PRECINCT_FOOT = { min_y, bounding-box centre x, z } in the piece's own frame: each row shifts by the centre offset, so the authored
-- pivot lands on the plan's spot.
local MASONRY_LIFT = 2
local PRECINCT_FOOT: { [string]: { number } } = {
	Vesper_Nave_West_Front = { 0, 0, 0.1 }, Vesper_Ossuary_Wall = { 0, 0, 0.01 },
	Vesper_Grave_Slab = { -1.41, 0.47, -0.01 }, Vesper_Charnel_House = { 0, 0, 0.03 }, Vesper_Nave_Arcade = { 0, 0, 0 },
}
local function precinct(id: string, piece: string, x: number, z: number, yaw: number, castleY: number, extra: any?): any
	local f = PRECINCT_FOOT[piece]
	local cs, sn = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
	return at(id, piece, x + f[2] * cs + f[3] * sn, z - f[2] * sn + f[3] * cs, yaw,
		with({ Y = Overworld.Vesperhold.Y + castleY, Sink = MASONRY_LIFT - f[1], Masonry = true }, extra))
end

-------------------------------------------------------------------------------------------------
-- Interiors. Mode "Carved": a passage cut into rock (floor Profile = { { t, floorY | "G" ground at that end } }, Width, Height,
-- Roof thickness; the builder carves terrain Air and raises the roof slabs, so the roof must lie under the ground).
-- Mode "Built": a roofed structure on the ground (the gallery). Open stretches (roof not buried: the entrance cutting) get no
-- roof; every buried stretch gets Cave_Roof_Slab spans tagged AsuraShelter.
-------------------------------------------------------------------------------------------------

BiomeDressing.Interiors = {
	GoldenRavine = {
		-- G1: the Gully Cave links the Bellwood to Amberfall; this passage (owned here) spans both mouths. The Forest-side mouth
		-- arch belongs to the Bellwood's dressing (ForestMouth), floor 250 is the G1 node's level under the surface mouth.
		{ Id = "AmberCave", Kind = "Tunnel", Mode = "Carved", Poi = "AmberCave", Portal = "AmberCaveMouth", ThroughPortal = "GullyCaveMouth", Through = "Forest",
			Profile = { { 0, "G" }, { 0.3, 250 }, { 0.6, 250 }, { 1, "G" } }, Width = 16, Height = 14, Roof = 3, Lights = true,
			-- Carve (win-134): OverworldService cuts it once GoldenRavine and Forest are written; buried under 50-70 of ground, it was a
			-- sealed void with no floor, and its ribs, braziers and roof slabs stood on the surface above.
			Carve = true },
		-- Under-crossing grotto (hidden POI): a chamber in the east chasm wall, 100 above the chasm floor, reached by the GrottoLift from the east rim.
		{ Id = "UnderCrossingGrotto", Kind = "Grotto", Mode = "Carved", Poi = "UnderCrossingGrotto", A = { X = -5871, Z = -3000 }, B = { X = -5801, Z = -3000 },
			Profile = { { 0, -60 }, { 1, -60 } }, Width = 26, Height = 14, Roof = 3, Fixed = true, Lights = true,
			-- Carve (win-134): OverworldService cuts it (BiomeDressing.carveBoxes); its mouth opens at A onto the GrottoLift seat.
			Carve = true, TubeFrom = 6 },
	},
	AridBasin = {
		-- B2: the cistern hall under the rise south of the altar; the altar pad is the open cutting in front of it.
		{ Id = "CisternCavern", Kind = "Hall", Mode = "Carved", Poi = "CisternCavern", Portal = "CisternCaveMouth", B = { X = -8068, Z = -2110 },
			Profile = { { 0, "G" }, { 0.27, 26 }, { 1, 26 } }, Width = 40, Height = 16, Roof = 3, Lights = true },
	},
	Snowfields = {},
	MountainAscent = {
		-- M2 cliff gallery: a roofed walkway along the cliff face (the CliffGallery shelter), columns and a roof span on the ground.
		{ Id = "CliffGallery", Kind = "Gallery", Mode = "Built", Poi = "CliffGalleries", Shelter = "CliffGallery", Width = 14, Height = 11, Roof = 4, Lights = false },
	},
}

-- A carved or built interior's passage: its ends (A from Portal, A or the Shelter; B from ThroughPortal, B or the Shelter), the
-- floor along it (Profile; "G" is the ground at that end), the ground beside it and whether terrain roofs it at distance d.
-- Shared by buildInterior (pieces) and carveBoxes (terrain), so the cut floor is the floor the pieces stand on.
local function passage(spec: any): any
	local ax, az, bx, bz = 0, 0, 0, 0
	if spec.Portal then
		local mouthA = portal(spec.Portal)
		ax, az = mouthA.X, mouthA.Z
	elseif spec.A then
		ax, az = spec.A.X, spec.A.Z
	elseif spec.Shelter then
		local shelter: any = nil
		for _, sh in Overworld.Blockout.Shelters do
			if sh.Id == spec.Shelter then shelter = sh end
		end
		local rad = math.rad(shelter.Yaw)
		ax, az = shelter.X - math.cos(rad) * shelter.W / 2, shelter.Z + math.sin(rad) * shelter.W / 2
		bx, bz = shelter.X + math.cos(rad) * shelter.W / 2, shelter.Z - math.sin(rad) * shelter.W / 2
	end
	if spec.ThroughPortal then
		local p = portal(spec.ThroughPortal)
		bx, bz = p.X, p.Z
	elseif spec.B then
		bx, bz = spec.B.X, spec.B.Z
	end
	local len = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
	local tx, tz = (bx - ax) / len, (bz - az) / len
	local yaw = math.deg(math.atan2(tx, tz))
	local g0, g1 = Overworld.heightAt(ax, az), Overworld.heightAt(bx, bz)
	local built = spec.Mode == "Built"

	local function floorAt(t: number): number
		if not spec.Profile then
			return Overworld.heightAt(ax + (bx - ax) * t, az + (bz - az) * t)
		end
		local prof = spec.Profile
		local function val(e: any): number
			if e[2] == "G" then return if e[1] == 0 then g0 else g1 end
			return e[2]
		end
		for k = 2, #prof do
			if t <= prof[k][1] then
				local a, b = prof[k - 1], prof[k]
				return val(a) + (val(b) - val(a)) * (t - a[1]) / math.max(b[1] - a[1], 1e-6)
			end
		end
		return val(prof[#prof])
	end
	-- Lowest (or highest) ground over the centre and both sides w out (default the walls) at distance d along the passage.
	local function groundAt(d: number, w: number?, highest: boolean?): number
		local t = d / len
		local x, z = ax + (bx - ax) * t, az + (bz - az) * t
		local ww = w or spec.Width / 2
		local pick = if highest then math.max else math.min
		return pick(Overworld.heightAt(x, z), Overworld.heightAt(x - tz * ww, z + tx * ww), Overworld.heightAt(x + tz * ww, z - tx * ww))
	end
	local function roofedAt(d: number): boolean
		if built then return true end
		local t = d / len
		return groundAt(d) - (floorAt(t) + spec.Height + spec.Roof) >= 2
	end

	return { AX = ax, AZ = az, BX = bx, BZ = bz, Len = len, TX = tx, TZ = tz, Yaw = yaw, floorAt = floorAt, groundAt = groundAt, roofedAt = roofedAt }
end

-- Terrain for a Carved interior marked Carve (win-134), as boxes in order: the rock tube round the passage, then the passage in
-- Air. The terrain writer only builds a shell under each column's surface, so a buried passage has no floor and its mouth is
-- solid ground; the tube gives it a floor, walls and roof, and the Air cut opens it. The tube starts TubeFrom studs in from A (the
-- ground outside is already there), closes 4 studs past B and stops 1 under the lowest ground beside it, so it never raises the
-- surface. A level floor (every Profile point one height) is one tube and one cut. A sloped floor is cut in Step-stud slices
-- (default 4, one voxel) at the floor buildInterior gives its pieces, so it climbs in steps a character walks; where buildInterior
-- leaves a 24-stud slab unroofed, the cut runs up through the surface as an open cutting. Each box: Center { x, y, z },
-- Size { across, up, along }, Yaw (deg; local +Z runs A to B), Material.
function BiomeDressing.carveBoxes(spec: any): { any }
	local way = passage(spec)
	local ax, az, ux, uz, len, yaw = way.AX, way.AZ, way.TX, way.TZ, way.Len, way.Yaw
	local from = spec.TubeFrom or 0
	local function box(d0: number, d1: number, w: number, y0: number, y1: number, material: string): any
		local mid = (d0 + d1) / 2
		return { Center = { ax + ux * mid, (y0 + y1) / 2, az + uz * mid }, Size = { w, y1 - y0, d1 - d0 }, Yaw = yaw, Material = material }
	end
	local level = true
	for _, e in spec.Profile do
		if e[2] ~= spec.Profile[1][2] then level = false end
	end
	if level then
		local floor = spec.Profile[1][2]
		return {
			box(from, len + 4, spec.Width + 8, floor - 4, floor + spec.Height + spec.Roof + 3, "Sandstone"),
			box(0, len, spec.Width, floor, floor + spec.Height, "Air"),
		}
	end
	local step, slab, lap = spec.CarveStep or 4, 24, 0.5 -- lap: neighbouring rotated slices overlap, so no voxel seam between them
	local tubes, cuts = {}, {}
	local d = 0
	while d < len do
		local dEnd = math.min(d + slab, len)
		local open = not (way.roofedAt(d) and way.roofedAt((d + dEnd) / 2) and way.roofedAt(dEnd))
		local s = d
		while s < dEnd do
			local sEnd = math.min(s + step, dEnd)
			local fl = way.floorAt((s + sEnd) / 2 / len)
			local t0, t1 = math.max(s, from), if sEnd >= len then len + 4 else sEnd
			local cap = math.min(way.groundAt(s, spec.Width / 2 + 4), way.groundAt(sEnd, spec.Width / 2 + 4)) - 1
			local top = math.min(fl + spec.Height + spec.Roof + 3, cap)
			if t1 > t0 and top > fl + 1 then
				table.insert(tubes, box(t0 - lap, t1 + lap, spec.Width + 8, fl - 4, top, "Sandstone"))
			end
			local high = if open then math.max(way.groundAt(s, nil, true), way.groundAt(sEnd, nil, true)) + 4 else -math.huge
			table.insert(cuts, box(s - lap, sEnd + lap, spec.Width, fl, math.max(fl + spec.Height, high), "Air"))
			s = sEnd
		end
		d = dEnd
	end
	table.move(cuts, 1, #cuts, #tubes + 1, tubes)
	return tubes
end

-------------------------------------------------------------------------------------------------
-- Biome definitions
-------------------------------------------------------------------------------------------------

local function ravineHeroes(): { any }
	local H: { any } = {
		at("Mausoleum", "Ravine_Mausoleum", -6450, -3250, 180),
		at("OverlookPavilion", "Ravine_Overlook_Pavilion", -5610, -3235, 270),
		at("GrottoLanding", "Ravine_Grotto_Landing", -5879, -3000, 90, { Interior = true, Y = -60 }),
	}
	-- Rim parapets either side of the crossing's deck head (deck z -3150, 18 wide)
	for k = 0, 14 do
		local z = -3258 + k * 14.4
		if math.abs(z + 3150) > 17 then
			table.insert(H, at(string.format("Parapet_%02d", k + 1), "Ravine_Overlook_Parapet", -5688, z, 90, { AvoidRoad = 16 }))
		end
	end
	for _, b in Overworld.Blockout.Bridges do
		if b.Region == "GoldenRavine" then
			extend(H, bridgeEnds(b, if b.Kind == "stone" then "Ravine_Span_Pylon" else "Ravine_Rope_Post", if b.Kind == "stone" then 4.5 else 1.4, if b.Kind == "stone" then nil else { Shelf = true }))
		end
	end
	for _, r in Overworld.Blockout.Ramps do
		if r.Region == "GoldenRavine" then extend(H, rampStairs(r, "Ravine_Cliff_Stair", 20)) end
	end
	for _, l in Overworld.Blockout.Lifts do
		if l.Region == "GoldenRavine" then extend(H, liftEnds(l, "Ravine_Lift_Station", "Ravine_Lift_Pylon", l.Pylons or 2, -24)) end -- pylons on the far side of the line from the straight deck road
	end
	local mouth = portal("AmberCaveMouth")
	table.insert(H, at("AmberCaveMouthArch", "Cave_Mouth_Arch", mouth.X, mouth.Z, 0, { CaveMouth = "AmberCave" }))
	-- Bell posts (the TempleBells ambience) along the approach to the overlook and the road to the crossing; cairns on the far rim
	extend(H, { series("BellPost_Approach", "Ravine_Bell_Post", "G1_AmberCave>Altar_RavineOverlook", 95, { 11, -11 }, { Start = 70, End = 60 }) })
	extend(H, { series("BellPost_Road", "Ravine_Bell_Post", "Altar_RavineOverlook>G3_Crossing", 55, { 12, -12 }, { Start = 40, Until = 0.3 }) })
	extend(H, { series("Cairn_Rim", "Ravine_Cairn", "G4_FarSide>G4_NorthRim", 110, { 11, -11 }, { Start = 40 }) })
	-- win-134: cairns and bell posts walk the rim road to the Cliff Monastery's gate
	extend(H, { series("Cairn_Monastery", "Ravine_Cairn", "G5_MonasteryRoad>G5_MonasteryRim", 110, { 11, -11 }, { Start = 40 }) })
	extend(H, { series("BellPost_Monastery", "Ravine_Bell_Post", "G5_MonasteryRoad>G5_MonasteryRim", 95, { -11, 11 }, { Start = 70, Until = 0.9 }) })
	extend(H, { series("Cairn_Shelf", "Ravine_Cairn", "Altar_RavineOverlook>G4_FarSide", 120, { 11, -11 }, { Start = 60 }) })
	-- The ravine's people (win-118; creator, 29 Nov 2026: "amberfall does not look very full and detailed"). A village lines the flat road west of the far
	-- side (past the mausoleum, toward the caravan descent; the crossing side is all bridge and chasm) and a market hamlet the approach from the Amber
	-- Cave. Houses and stalls face the road (YawAdd aims local +Z at it, ImportYaw turns their authored front there), stand only on level ground
	-- (Flat = footprint radius) and keep off it (16 wide);
	-- lantern strings and banners run along the verges; gates span the road at the village ends.
	local VL, MK = "G4_FarSide>B1_CaravanDescent", "G1_MouthSurface>Altar_RavineOverlook" -- win-129: a real road, so the market gate stands on it
	local V = { Until = 0.45 }
	local function v(extra: any): any return with(V, extra) end
	extend(H, {
		edge("Village_GateEast", "Amber_Village_Gate", VL, 0.03, 0, { Road = true, Ground = true, Flat = 9 }),
		edge("Village_GateWest", "Amber_Village_Gate", VL, 0.46, 0, { Road = true, Ground = true, Flat = 9 }),
		series("Village_HouseA_N", "Amber_House_A", VL, 50, { 30 }, v({ Start = 150, YawAdd = 90, Flat = 9, AvoidRoad = 18 })),
		series("Village_HouseB_N", "Amber_House_B", VL, 50, { 28 }, v({ Start = 175, YawAdd = 90, Flat = 8, AvoidRoad = 17 })),
		series("Village_HouseB_S", "Amber_House_B", VL, 50, { -28 }, v({ Start = 160, YawAdd = -90, Flat = 8, AvoidRoad = 17 })),
		series("Village_HouseA_S", "Amber_House_A", VL, 50, { -30 }, v({ Start = 185, YawAdd = -90, Flat = 9, AvoidRoad = 18 })),
		series("Village_Stall_N", "Amber_Market_Stall", VL, 60, { 16 }, v({ Start = 172, YawAdd = 90, Flat = 5, AvoidRoad = 11 })),
		series("Village_Stall_S", "Amber_Market_Stall_Wide", VL, 60, { -16 }, v({ Start = 183, YawAdd = -90, Flat = 6, AvoidRoad = 11 })),
		series("Village_Lanterns", "Amber_Lantern_String", VL, 45, { 12, -12 }, v({ Start = 140, AvoidRoad = 9 })),
		series("Village_Banners", "Amber_Banner_Pole", VL, 90, { 11, -11 }, v({ Start = 125, AvoidRoad = 9 })),
		-- a second row of houses behind the street front, so the village reads as a town rather than a roadside line
		series("Village_BackRow_N", "Amber_House_B", VL, 62, { 50 }, v({ Start = 160, YawAdd = 90, Flat = 8, AvoidRoad = 40 })),
		series("Village_BackRow_S", "Amber_House_A", VL, 62, { -52 }, v({ Start = 190, YawAdd = -90, Flat = 9, AvoidRoad = 41 })),
		edge("Village_TeaHouse", "Amber_TeaHouse", VL, 0.3, 36, { YawAdd = 90, Flat = 12, AvoidRoad = 22 }),
		edge("Village_Well", "Amber_Well", VL, 0.27, -22, { YawAdd = -90, Flat = 5, AvoidRoad = 14 }),
		edge("Village_Bells", "Amber_Bell_Cluster", VL, 0.17, 22, { YawAdd = 90, Flat = 5, AvoidRoad = 13 }),
		series("Market_House_N", "Amber_House_A", MK, 55, { 30 }, { Start = 95, YawAdd = 90, Flat = 9, AvoidRoad = 18 }),
		series("Market_House_S", "Amber_House_B", MK, 55, { -28 }, { Start = 140, YawAdd = -90, Flat = 8, AvoidRoad = 17 }),
		series("Market_Stall_N", "Amber_Market_Stall_Wide", MK, 60, { 17 }, { Start = 115, YawAdd = 90, Flat = 6, AvoidRoad = 11 }),
		series("Market_Stall_S", "Amber_Market_Stall", MK, 60, { -16 }, { Start = 118, YawAdd = -90, Flat = 5, AvoidRoad = 11 }),
		series("Market_Lanterns", "Amber_Lantern_String", MK, 50, { 12, -12 }, { Start = 40, AvoidRoad = 9 }),
		edge("Market_Gate", "Amber_Village_Gate", MK, 0.12, 0, { Road = true, Ground = true, Flat = 9 }),
		edge("Market_TeaHouse", "Amber_TeaHouse", MK, 0.78, -36, { YawAdd = -90, Flat = 12, AvoidRoad = 22 }),
		edge("Market_Well", "Amber_Well", MK, 0.55, 22, { YawAdd = 90, Flat = 5, AvoidRoad = 14 }),
	})
	-- Cliff dwellings (win-134): two homes cut into the west wall on the terrace below the dwelling stair, 40 and 95 studs north of its
	-- foot (Shelf: the terrace is a ledge in the chasm wall). Yaw 90 turns the front east; the back rock sits in the wall's toe. Sink sets the threshold just under
	-- the terrace (the frame is the foot, 2.6 under the threshold): tuned in Play so the doorstep clears the ground and the steps meet it.
	extend(H, {
		at("CliffDwelling_A", "Amber_Cliff_Dwelling_A", -6131.5, -3290, 90, { Sink = 3.1, Shelf = true }),
		at("CliffDwelling_B", "Amber_Cliff_Dwelling_B", -6140, -3235, 90, { Sink = 2.7, Shelf = true }),
	})
	-- Route markers (win-132): a sandstone caravan waystone on the descent to the basin, a fallen way-pillar past the crossing's far end
	extend(H, {
		routeMarker("RouteWaystone_10", "Route_Waystone_Basin", "G4_FarSide>B1_CaravanDescent", -7218.7, -3015.6),
		routeMarker("RoutePillar_12", "Route_Pillar_Broken", "G3_Crossing>G4_FarSide", -6185, -3172),
	})
	return H
end

local function basinHeroes(): { any }
	local H: { any } = {
		at("GateStatue", "Basin_Gate_Statue", -9585, -2905, 180, { Landmark = true }), -- beside the road end's sightline to the Salt Palace (win-117)
		at("StatueHand", "Basin_Statue_Hand", -8480, -2800, 52, { Sink = 27.06, Landmark = true }), -- v2 (win-126): alone on the Cistern-Canyon road, 880 from the Sword and 500 from the kilns; hidden until the road crests 300 out; the forearm reaches 26.06 below the sand line
		at("StatueHead", "Basin_Statue_Head", -9570, -2790, 300),
		at("CisternMouthArch", "Cave_Mouth_Arch", portal("CisternCaveMouth").X, portal("CisternCaveMouth").Z, 0, { CaveMouth = "CisternCavern" }),
		at("KilnStack_1", "Basin_Kiln_Stack", -8470, -3345, 0),
		at("KilnStack_2", "Basin_Kiln_Stack", -8535, -3350, 0),
		at("ClayHeap_1", "Basin_Clay_Heap", -8470, -3270, 20),
		at("ClayHeap_2", "Basin_Clay_Heap", -8540, -3265, 100),
		at("CanyonGate_N", "Basin_Canyon_Gate", -8950, -3920, 90, { Road = true }),
		at("DuneObelisk", "Basin_Obelisk", -9470, -1370, 0),
		at("CaravanWreck", "Basin_Caravan_Wreck", -9535, -1425, 35),
	}
	extend(H, shelters("AridBasin", { CisternPavilion = "Basin_Cistern_Pavilion", KilnShed = "Basin_Kiln_Shed" }))
	extend(H, ring("DuneRuin", "Basin_Ruin_Wall", -9500, -1400, 46, 7, { Clip = true }))
	-- Cistern stair: the shortcut from the altar up to the caravan road (CisternStair POI), flights climbing the rise
	for k = 1, 4 do
		local t = (k - 0.5) / 4
		local ax, az = nodeXZ("Altar_BasinCistern")
		local bx, bz = nodeXZ("B1_CaravanDescent")
		local dx, dz = bx - ax, bz - az
		local l = math.sqrt(dx * dx + dz * dz)
		local d0 = 60 -- clear of the altar pad
		table.insert(H, at("CisternStair_" .. k, "Basin_Cistern_Stair", ax + dx / l * (d0 + t * 70), az + dz / l * (d0 + t * 70), math.deg(math.atan2(dx, dz)), { Cliff = true }))
	end
	extend(H, { series("CaravanPost_Descent", "Basin_Caravan_Post", "G4_FarSide>B1_CaravanDescent", 120, { 11, -11 }, { Start = 60 }) })
	extend(H, { series("CaravanPost_Cistern", "Basin_Caravan_Post", "B1_CaravanDescent>Altar_BasinCistern", 110, { 11, -11 }, { Start = 55 }) })
	extend(H, { series("CaravanPost_Kiln", "Basin_Caravan_Post", "Altar_BasinCistern>B3_KilnWorks", 120, { 11, -11 }, { Start = 80 }) })
	extend(H, { series("CaravanPost_Pass", "Basin_Caravan_Post", "B3_KilnWorks>M1_PassFoot", 130, { 11, -11 }, { Start = 80 }) })
	extend(H, { series("CanyonPost", "Basin_Caravan_Post", "Altar_BasinCistern>B5_Canyon", 160, { 11, -11 }, { Start = 80 }) })
	extend(H, { series("PanPost", "Basin_Caravan_Post", "B3_KilnWorks>B4_SaltPan", 130, { 11, -11 }, { Start = 700, End = 120 }) })
	extend(H, { series("SaltCairn_Road", "Salt_Cairn", "B3_KilnWorks>B4_SaltPan", 90, { 15, -15 }, { Start = 700, End = 40 }) })
	-- Qasr Melh, the bazaar town on the kiln road (win-120; creator, 29 Nov 2026: "we need to create intricate detailed cities and civilisations,
	-- markets, bazaars"). The street stands on a level terrace (Overworld Pad.Town, d 270..690 along the road): a gate at each end with wall
	-- flanks, lime-washed houses with stalls at their doors, a well plaza with an arcade and palms halfway, a back row of houses and towers,
	-- lantern lines strung across the street, and a caravan camp under palms outside the east gate. Distances are studs along the road (d);
	-- fronts face the road (YawAdd and ImportYaw, as the village), stand on level ground (Flat) and keep off it.
	local TW = "B3_KilnWorks>B4_SaltPan"
	local L = pathOf(TW).Length
	local function u(d: number): number return d / L end
	local function east(extra: any): any return with({ Until = u(470) }, extra) end
	local function west(extra: any): any return with({ Until = u(662) }, extra) end
	local function back(extra: any): any return with({ Until = u(668) }, extra) end
	local GATES = { 335, 690 }
	extend(H, {
		edge("Bazaar_GateEast", "Bazaar_Gate", TW, u(GATES[1]), 0, { Road = true, Ground = true, Flat = 14 }),
		edge("Bazaar_GateWest", "Bazaar_Gate", TW, u(GATES[2]), 0, { Road = true, Ground = true, Flat = 14 }),
		-- street fronts: house A, house B and a tower in turn, staggered between the sides
		series("Bazaar_FrontA_N", "Bazaar_House_A", TW, 84, { 30 }, east({ Start = 358, YawAdd = 90, Flat = 10, AvoidRoad = 19 })),
		series("Bazaar_FrontB_N", "Bazaar_House_B", TW, 84, { 29 }, east({ Start = 386, YawAdd = 90, Flat = 10, AvoidRoad = 19 })),
		series("Bazaar_FrontT_N", "Bazaar_Tower_House", TW, 84, { 28 }, east({ Start = 414, YawAdd = 90, Flat = 7, AvoidRoad = 19 })),
		series("Bazaar_FrontB_S", "Bazaar_House_B", TW, 84, { -29 }, east({ Start = 358, YawAdd = -90, Flat = 10, AvoidRoad = 19 })),
		series("Bazaar_FrontT_S", "Bazaar_Tower_House", TW, 84, { -28 }, east({ Start = 386, YawAdd = -90, Flat = 7, AvoidRoad = 19 })),
		series("Bazaar_FrontA_S", "Bazaar_House_A", TW, 84, { -30 }, east({ Start = 414, YawAdd = -90, Flat = 10, AvoidRoad = 19 })),
		series("Bazaar_WestA_N", "Bazaar_House_A", TW, 84, { 30 }, west({ Start = 572, YawAdd = 90, Flat = 10, AvoidRoad = 19 })),
		series("Bazaar_WestT_N", "Bazaar_Tower_House", TW, 84, { 28 }, west({ Start = 600, YawAdd = 90, Flat = 7, AvoidRoad = 19 })),
		series("Bazaar_WestB_N", "Bazaar_House_B", TW, 84, { 29 }, west({ Start = 628, YawAdd = 90, Flat = 10, AvoidRoad = 19 })),
		series("Bazaar_WestB_S", "Bazaar_House_B", TW, 84, { -29 }, west({ Start = 572, YawAdd = -90, Flat = 10, AvoidRoad = 19 })),
		series("Bazaar_WestA_S", "Bazaar_House_A", TW, 84, { -30 }, west({ Start = 600, YawAdd = -90, Flat = 10, AvoidRoad = 19 })),
		series("Bazaar_WestT_S", "Bazaar_Tower_House", TW, 84, { -28 }, west({ Start = 628, YawAdd = -90, Flat = 7, AvoidRoad = 19 })),
		-- stalls at the house doors, three trades in turn
		series("Bazaar_Spice_N", "Bazaar_Stall_Spice", TW, 126, { 16 }, east({ Start = 372, YawAdd = 90, Flat = 5, AvoidRoad = 10 })),
		series("Bazaar_Rugs_N", "Bazaar_Stall_Rugs", TW, 126, { 16 }, east({ Start = 414, YawAdd = 90, Flat = 6, AvoidRoad = 10 })),
		series("Bazaar_Pots_N", "Bazaar_Stall_Pottery", TW, 126, { 16 }, east({ Start = 456, YawAdd = 90, Flat = 5, AvoidRoad = 10 })),
		series("Bazaar_Pots_S", "Bazaar_Stall_Pottery", TW, 126, { -16 }, east({ Start = 393, YawAdd = -90, Flat = 5, AvoidRoad = 10 })),
		series("Bazaar_Spice_S", "Bazaar_Stall_Spice", TW, 126, { -16 }, east({ Start = 435, YawAdd = -90, Flat = 5, AvoidRoad = 10 })),
		series("Bazaar_Spice_WN", "Bazaar_Stall_Spice", TW, 84, { 16 }, west({ Start = 586, YawAdd = 90, Flat = 5, AvoidRoad = 10 })),
		series("Bazaar_Pots_WN", "Bazaar_Stall_Pottery", TW, 84, { 16 }, west({ Start = 628, YawAdd = 90, Flat = 5, AvoidRoad = 10 })),
		series("Bazaar_Rugs_WS", "Bazaar_Stall_Rugs", TW, 84, { -16 }, west({ Start = 586, YawAdd = -90, Flat = 6, AvoidRoad = 10 })),
		series("Bazaar_Spice_WS", "Bazaar_Stall_Spice", TW, 84, { -16 }, west({ Start = 628, YawAdd = -90, Flat = 5, AvoidRoad = 10 })),
		-- lantern lines strung across the street between the stalls (a "v" piece: nothing on it collides)
		series("Bazaar_Lanterns", "Bazaar_Lantern_Line", TW, 42, 0, { Start = 351, Until = u(672), Road = true, AvoidRoad = 0 }),
		-- back row: towers and domed houses behind the street, so the town reads deep from the road and the palace terrace
		series("Bazaar_BackT_N", "Bazaar_Tower_House", TW, 64, { 52 }, back({ Start = 352, YawAdd = 90, Flat = 7, AvoidRoad = 40 })),
		series("Bazaar_BackB_N", "Bazaar_House_B", TW, 64, { 54 }, back({ Start = 384, YawAdd = 90, Flat = 10, AvoidRoad = 40 })),
		series("Bazaar_BackB_S", "Bazaar_House_B", TW, 64, { -54 }, back({ Start = 352, YawAdd = -90, Flat = 10, AvoidRoad = 40 })),
		series("Bazaar_BackT_S", "Bazaar_Tower_House", TW, 64, { -52 }, back({ Start = 384, YawAdd = -90, Flat = 7, AvoidRoad = 40 })),
		-- the well plaza: a covered arcade along the south side, the well, its palms and a third arcade on the north
		edge("Bazaar_ArcadeA", "Bazaar_Arcade", TW, u(496), -30, { YawAdd = -90, Flat = 12, AvoidRoad = 20 }),
		edge("Bazaar_ArcadeB", "Bazaar_Arcade", TW, u(521), -30, { YawAdd = -90, Flat = 12, AvoidRoad = 20 }),
		edge("Bazaar_ArcadeC", "Bazaar_Arcade", TW, u(549), 31, { YawAdd = 90, Flat = 12, AvoidRoad = 20 }),
		edge("Bazaar_Well", "Bazaar_Well", TW, u(514), 24, { YawAdd = 90, Flat = 7, AvoidRoad = 15 }),
		edge("Bazaar_PlazaPalm_1", "Bazaar_Palm_A", TW, u(490), 34, { AvoidRoad = 22 }),
		edge("Bazaar_PlazaPalm_2", "Bazaar_Palm_B", TW, u(531), 40, { AvoidRoad = 22 }),
		edge("Bazaar_PlazaGoods", "Bazaar_Goods_Pile", TW, u(509), -16, { YawAdd = -90, Flat = 4, AvoidRoad = 9 }),
		-- the caravan camp under palms outside the east gate
		edge("Bazaar_Camp_Tent1", "Bazaar_Tent", TW, u(292), 36, { YawAdd = 90, Flat = 9, AvoidRoad = 20 }),
		edge("Bazaar_Camp_Tent2", "Bazaar_Tent", TW, u(300), -36, { YawAdd = -90, Flat = 9, AvoidRoad = 20 }),
		edge("Bazaar_Camp_Tent3", "Bazaar_Tent", TW, u(314), 38, { YawAdd = 70, Flat = 9, AvoidRoad = 20 }),
		edge("Bazaar_Camp_Goods1", "Bazaar_Goods_Pile", TW, u(304), 18, { YawAdd = 90, Flat = 4, AvoidRoad = 9 }),
		edge("Bazaar_Camp_Goods2", "Bazaar_Goods_Pile", TW, u(318), -19, { YawAdd = -100, Flat = 4, AvoidRoad = 9 }),
		edge("Bazaar_Camp_Palm1", "Bazaar_Palm_A", TW, u(284), 60, { AvoidRoad = 30 }),
		edge("Bazaar_Camp_Palm2", "Bazaar_Palm_B", TW, u(310), 64, { AvoidRoad = 30 }),
		edge("Bazaar_Camp_Palm3", "Bazaar_Palm_A", TW, u(290), -62, { AvoidRoad = 30 }),
		edge("Bazaar_Camp_Palm4", "Bazaar_Palm_B", TW, u(318), -60, { AvoidRoad = 30 }),
	})
	-- wall flanks either side of each gate, running out from its piers
	for gi, d in GATES do
		for side = -1, 1, 2 do
			for k, off in { 35.5, 59.5, 83.5 } do
				table.insert(H, edge(string.format("Bazaar_GateWall_%d%s%d", gi, if side > 0 then "N" else "S", k), "Bazaar_Town_Wall", TW, u(d), side * off, { Ground = true, AvoidRoad = 12 }))
			end
		end
	end
	-- Qasr Melh's courts (win-132, qasr-melh-courts-plan.md): a caravan iwan with its gallery and wind tower by the east gate; a market
	-- dome, awnings and gallery mid-street; a watch tower, flat house, domed house and sunken cistern court in the residential quarter.
	-- The cistern's pool sits in Overworld's pit (TerrainDef.Pad.Cistern). Its paving rim (the frame origin, 3.85 above its bounds' foot)
	-- meets the ground sampled 4.5 studs beyond the pit's blend (Foot), so a 4-stud slope probe there stays on the rim; no Flat check, as
	-- the pit's floor is lower than the rim.
	do
		local C = Overworld.TerrainDef.Pad.Cistern
		extend(H, {
			at("QasrCaravanIwan", "Qasr_Caravan_Gate", -8738.62675, -3378.05270, 121.78778, { Flat = 14, AvoidRoad = 25 }),
			at("QasrCaravanGallery", "Qasr_Arcade_Gallery", -8767.22044, -3373.87343, 42.71064, { Flat = 17, AvoidRoad = 36 }),
			at("QasrCaravanBadgir", "Qasr_Wind_Tower", -8769.59390, -3349.90748, 42.71064, { Flat = 6, AvoidRoad = 22 }),
			at("QasrMarketCanvas", "Qasr_Awning_Set", -8847.71822, -3140.00047, -118.09564, { Flat = 9, AvoidRoad = 13 }),
			at("QasrMarketDome", "Qasr_Court_Dome_House", -8864.88395, -3083.28981, -126.69353, { Flat = 15, AvoidRoad = 26 }),
			at("QasrMarketGallery", "Qasr_Arcade_Gallery", -8896.87170, -3112.88005, 58.54331, { Flat = 17, AvoidRoad = 14 }),
			at("QasrCistern", "Qasr_Cistern_Court", C.X, C.Z, C.Yaw, { AvoidRoad = 22, Sink = 3.85, Foot = { C.HX + C.Blend + 4.5, 0 } }),
			at("QasrResidentialWatch", "Qasr_Watch_Tower", -9019.41830, -3047.52966, -12.38711, { Flat = 8, AvoidRoad = 13 }),
			at("QasrResidentialTerrace", "Qasr_Court_Flat_House", -9017.74777, -3073.78246, -12.38711, { Flat = 13, AvoidRoad = 36 }),
			at("QasrResidentialDome", "Qasr_Court_Dome_House", -9038.11292, -3057.23048, 70.09202, { Flat = 15, AvoidRoad = 18 }),
		})
	end
	-- The Colossal Sword v2 (win-132; LANDMARK-BUILD-SPEC section 3, colossal-sword-v2.md): a greatsword driven at a slant into a buried
	-- shrine platform, now a sand skirt whose broken stones are the old platform, with the corner shrines standing on the sand. It stays on
	-- Overworld Pad.Sword beside the salt-pan-to-canyon road (the pad blend keeps the skirt's rim level with the ground); the front faces the
	-- road and the blade leans away from it. Pieces place by their bounding-box foot centre (registry readback), so each X/Z below carries
	-- that piece's foot offset from its modelled origin { centre_x, min_y, centre_z }, and Sink = -(ly + min_y) (the frame stands at
	-- ground - Sink): the sword's and the skirt's origin is the skirt's rim on the blade's line (ly 0); a shrine's is its plinth base, set
	-- 0.3 into the sand where the skirt has no stone under it (front corners as before; the back pair moved off the buried blocks).
	do
		local S = Overworld.TerrainDef.Pad.Sword
		local road = pathOf(S.A .. ">" .. S.B)
		local px, pz, tx, tz = pointAt(road, S.D)
		local ox, oz = px - tz * S.Off, pz + tx * S.Off
		local yaw = math.deg(math.atan2(tz, -tx)) -- the frame's local +Z toward the road (ImportYaw turns each piece's front to it)
		local r = math.rad(yaw)
		local function place(id: string, piece: string, lx: number, ly: number, lz: number, foot: { number }): any
			local fx, fz = lx + foot[1], lz + foot[3]
			local wx, wz = ox + fx * math.cos(r) + fz * math.sin(r), oz - fx * math.sin(r) + fz * math.cos(r)
			return at(id, piece, wx, wz, yaw, { Sink = -(ly + foot[2]), Landmark = id == "ColossalSword" })
		end
		extend(H, {
			place("ColossalSword", "Saltreach_Colossal_Sword", 0, 0, 0, { 2.909, -8.097, -5.651 }),
			place("ColossalSword_Skirt", "Saltreach_Sword_Skirt", 0, 0, 0, { 1.89, -1.077, -1.755 }),
			place("ColossalSword_Shrine_FL", "Salt_Pillar_Shrine_A", -25.2, -0.04, 25.2, { -0.03, -0.66, 0.12 }),
			place("ColossalSword_Shrine_FR", "Salt_Pillar_Shrine_B", 25.2, 0.09, 25.2, { 0.24, -0.66, -0.935 }),
			place("ColossalSword_Shrine_BL", "Salt_Pillar_Shrine_A", -17, 0.23, -31, { -0.03, -0.66, 0.12 }),
			place("ColossalSword_Shrine_BR", "Salt_Pillar_Shrine_A", 27, 0.11, -25, { -0.03, -0.66, 0.12 }),
		})
		-- The approach: six half-buried stelae 44 studs apart, alternating sides. Modelled as one 222-stud piece on flat ground, but the
		-- road climbs about 0.19 here, so it was split into its stelae (work/win-132/split_approach.py), each with its origin at its
		-- marker's base. Marker k (modelled at local x, z, counted from the sword's pivot) stands on the road's shoulder (Off +-12; the road
		-- is 16 wide) at d = D - (z - 40). The 40 is a layout choice, not a frame change: it keeps the modelled spacing and slides the
		-- line toward the sword, so the nearest stele stands 22 studs short of the road point abeam the sword, where the walker turns
		-- off. Each faces back down the road as modelled (local +Z away from the sword), sunk by the ground's fall across its footprint so
		-- its downhill side never lifts. { x, z, footprint x, footprint z, foot { centre_x, min_y, centre_z } } from stelae.json.
		for k, st in { { -9, 62, 1.58, 2.73, { 0.134, -2.945, -0.002 } }, { 8, 106, 2.05, 1.96, { -0.159, -3.509, -0.118 } },
			{ -8, 150, 1.15, 1.93, { -0.012, -2.412, -0.059 } }, { 9, 194, 2.66, 1.68, { -0.354, -2.877, -0.262 } },
			{ -9, 238, 1.78, 2.29, { -0.162, -2.824, 0.016 } }, { 8, 282, 1.89, 1.67, { -0.14, -3.699, -0.083 } } } do
			local qx, qz, qtx, qtz = pointAt(road, S.D - (st[2] - 40))
			local off = math.sign(st[1]) * 12
			local bx, bz = qx - qtz * off, qz + qtx * off -- the marker's base (as edge(): +Off is right going A to B)
			local sy = math.deg(math.atan2(-qtx, -qtz))
			local cs, sn = math.cos(math.rad(sy)), math.sin(math.rad(sy))
			local foot = st[5]
			local fall = 0
			for _, c in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
				local lx, lz = c[1] * st[3] / 2, c[2] * st[4] / 2
				fall = math.max(fall, Overworld.heightAt(bx, bz) - Overworld.heightAt(bx + lx * cs + lz * sn, bz - lx * sn + lz * cs))
			end
			table.insert(H, at("ColossalSword_Stele_" .. k, "Saltreach_Sword_Stele_" .. k, bx + foot[1] * cs + foot[3] * sn, bz - foot[1] * sn + foot[3] * cs, sy,
				{ Sink = -foot[2] + fall, Foot = { -foot[1], -foot[3] } }))
		end
	end
	-- The Canyon Tomb (win-124; LANDMARK-BUILD-SPEC section 3): the facade carved into bedded rock, cliff masses either side and the
	-- steps before its door, on Overworld Pad.Tomb, a forecourt cut into the rising canyon side left of the road. The front (local -Z)
	-- faces the road. The pieces were exported centred on their bounds, so each X/Z below is its bounds centre in the assembled
	-- layout (saltreach_tomb.py: cliffs 70 either side, steps 35 out, every rock back on one plane), relative to the facade's.
	do
		local T = Overworld.TerrainDef.Pad.Tomb
		local px, pz, tx, tz = pointAt(pathOf(T.A .. ">" .. T.B), T.D)
		local ox, oz = px - tz * T.Off, pz + tx * T.Off
		local yaw = math.deg(math.atan2(tz, -tx)) -- local -Z (the door) toward the road
		local r = math.rad(yaw)
		local function place(id: string, piece: string, lx: number, lz: number, sink: number): any
			local wx, wz = ox + lx * math.cos(r) + lz * math.sin(r), oz - lx * math.sin(r) + lz * math.cos(r)
			return at(id, piece, wx, wz, yaw, { Sink = sink, Landmark = id == "CanyonTomb" })
		end
		extend(H, {
			place("CanyonTomb", "Salt_Canyon_Tomb_Facade", 0, 0, 0.5),
			place("CanyonTomb_CliffA", "Salt_Canyon_Cliff_A", 70, -2.95, 3),
			place("CanyonTomb_CliffB", "Salt_Canyon_Cliff_B", -70, -3.6, 3),
			place("CanyonTomb_Steps", "Salt_Canyon_Tomb_Steps", 0, -27.5, 0.2),
		})
	end
	-- Route markers (win-132): a caravan waystone above the cistern, the Colossus's broken shoulder half-buried beside the kiln road,
	-- and a way-pillar on the climb to the pass
	extend(H, {
		routeMarker("RouteWaystone_11", "Route_Waystone_Basin", "B1_CaravanDescent>Altar_BasinCistern", -7858, -2864),
		routeMarker("RouteFragment_05", "Colossus_Fragment_Shoulder", "Altar_BasinCistern>B3_KilnWorks", -8505.1, -3251.4),
		routeMarker("RoutePillar_06", "Route_Pillar_Standing", "B3_KilnWorks>M1_PassFoot", -8492, -4013),
	})
	return H
end

local function snowHeroes(): { any }
	local H: { any } = {
		at("WatchBeacon", "Snow_Watch_Beacon", -3460, -7300, 0, { Landmark = true }),
		at("PassGate", "Snow_Pass_Gate", -5500, -6800, 90, { Road = true, Clip = true }),
	}
	extend(H, shelters("Snowfields", { SnowRefuge = "Snow_Refuge_Hut" }))
	-- Watchpost ruins round the FrostWatchpost cache
	local c = Overworld.Caches.FrostWatchpost.Position
	extend(H, ring("WatchRuin", "Snow_Ruin_Wall", c.X, c.Z, 38, 7))
	extend(H, ring("WatchPillar", "Snow_Ruin_Pillar", c.X, c.Z, 26, 4))
	extend(H, ring("RefugeWindbreak", "Snow_Windbreak", -3400, -6400, 52, 5))
	extend(H, ring("PassCairn", "Snow_Pass_Cairn", -5500, -6800, 34, 5, { Clip = true }))
	-- The trail: stakes every 50 studs on the main route, every 70 on the alternate ridge and optional legs, visible in a squall.
	local mains = { "S1_HeadwaterGorge>Altar_SnowRefuge", "Altar_SnowRefuge>S5_WhitePass", "S5_WhitePass>M1_WhitePassFoot", "Altar_BambooShrine>S1_HeadwaterGorge" }
	for i, key in mains do
		extend(H, { series("Trail_M" .. i, "Snow_Trail_Stake", key, 50, { 11, -11 }, { Start = 25 }) })
	end
	local others = { "S1_HeadwaterGorge>S3_Watchpost", "S3_Watchpost>S5_WhitePass", "Altar_SnowRefuge>S3_Watchpost", "Altar_SnowRefuge>S4_LakeMargin" }
	for i, key in others do
		extend(H, { series("Trail_A" .. i, "Snow_Trail_Stake", key, 70, { 10, -10 }, { Start = 35 }) })
	end
	-- Lake ice path (shortcut S4 > S1, cosmetic ice, normal traction): glacier markers over the frozen margins
	extend(H, { series("IceMarker", "Snow_Ice_Marker", "S4_LakeMargin>S1_HeadwaterGorge", 130, { 6, -6 }, { Start = 70 }) })
	-- Exposed ridge windbreaks (the alternate's only cover)
	for k, fr in { 0.33, 0.66 } do
		table.insert(H, edge("RidgeWindbreak_A" .. k, "Snow_Windbreak", "S1_HeadwaterGorge>S3_Watchpost", fr, 12))
		table.insert(H, edge("RidgeWindbreak_B" .. k, "Snow_Windbreak", "S3_Watchpost>S5_WhitePass", fr, 12))
	end
	-- Route markers (win-132): slate waystones and way-pillars along the climb to the refuge and the long road to the White Pass
	extend(H, {
		routeMarker("RouteWaystone_15", "Route_Waystone_Snow", "Altar_BambooShrine>S1_HeadwaterGorge", -2625, -4825),
		routeMarker("RoutePillar_16", "Route_Pillar_Standing", "S1_HeadwaterGorge>Altar_SnowRefuge", -2910.2, -5502.6),
		routeMarker("RouteWaystone_17", "Route_Waystone_Snow", "S1_HeadwaterGorge>Altar_SnowRefuge", -3165, -6124),
		routeMarker("RoutePillar_18", "Route_Pillar_Broken", "Altar_SnowRefuge>S5_WhitePass", -3984, -6610),
		routeMarker("RouteWaystone_19", "Route_Waystone_Snow", "Altar_SnowRefuge>S5_WhitePass", -4649, -6554),
		routeMarker("RoutePillar_20", "Route_Pillar_Standing", "Altar_SnowRefuge>S5_WhitePass", -5308.1, -6863.6),
	})
	-- The Gate Terrace waystone (ROUTE_STUDY.md 7.1, the fork): a slate stele and a lit lantern on the processional way's axis
	-- (z -4720), west of the S1 road, both turned east down the way. From the court the lantern stands dead ahead at the top of the
	-- climb; the way's own centre (east of x -2556) stays clear. The lantern's glow sub carries the dusk light (SliceDressingService.Template).
	extend(H, {
		at("GateWaystone_Stele", "Route_Waystone_Snow", -2636, -4709, 90, { Ground = true, Sink = 1.05 }),
		at("GateWaystone_Lantern", "Frost_Lantern", -2636, -4720, 90, { Ground = true, Sink = 0.4, Landmark = true }), -- built at any distance: the target the whole way up (about 460 from the forecourt, past Medium reach)
	})
	-- The Gate Terrace arch (ROUTE_STUDY.md 7.1): an unbroken gothic gate across the head of the processional way, its passage on the
	-- axis (yaw 90 turns local Z onto world X), 96 studs below the lantern so the climb frames it under the bell. Its stepped plinth
	-- runs 2 below grade and Sink 2.4 beds it on the way's fall across the footprint. Built at any distance, as the lantern.
	-- The fingerpost stands east of the stele, off the way and clear of the stele and lantern, its arms down their own legs.
	extend(H, { at("GateArch", "Frost_Gate_Arch", -2542, -4720, 90, { Sink = 2.4, Landmark = true }) })
	extend(H, signPost("GateTerrace", -2626, -4706))
	-- The ossuary lookout lantern (ROUTE_STUDY.md 7.1, the detour): on the LookoutLedge pad just east of the slate (FindSites, x -2010),
	-- so the reader stands between it and the view west to the gate lantern. One merged MeshPart; its lamp head lights at dusk.
	extend(H, { at("Lookout_Lantern", "Frost_Lantern_One", -2004, -4440, 90, { Ground = true, Sink = 0.4, Landmark = true }) })
	-- Vesperhold precincts (win-132): the nave stands on P3, north of the ossuary court's keep cladding, in the strip the V3 walk
	-- leaves clear. The west front is a landmark turned toward Snow Refuge; its two arcades run north and south of it. The ossuary
	-- court streams with its cell. Seats and margins: vesperhold-precincts-plan.md, "Seat review". P2 was abandoned because its
	-- strip north of the chapter is 34 studs and the nave needs about 41, so every seat clear of the cladding ran an arcade
	-- through the front.
	extend(H, {
		precinct("P3NaveFront", "Vesper_Nave_West_Front", -2559.9, -5759, -90, 280, { Landmark = true }),
		precinct("P3NaveArcadeN", "Vesper_Nave_Arcade", -2542, -5784, 0, 280),
		precinct("P3NaveArcadeS", "Vesper_Nave_Arcade", -2542, -5734, 180, 280),
		precinct("P3BoneWallA", "Vesper_Ossuary_Wall", -2508, -5798, -90, 280),
		precinct("P3BoneWallB", "Vesper_Ossuary_Wall", -2508, -5756, -90, 280),
		precinct("P3GravesA", "Vesper_Grave_Slab", -2518.1, -5786.5, -82, 280),
		precinct("P3GravesB", "Vesper_Grave_Slab", -2517.9, -5758.5, -105, 280),
		precinct("P3GravesC", "Vesper_Grave_Slab", -2510, -5726.5, -87, 280),
		precinct("P3Charnel", "Vesper_Charnel_House", -2516, -5704, -90, 280),
	})
	-- The Frostmere Ice Dragon on the frozen lake (LANDMARK-BUILD-SPEC section 4). Frost pieces have no ImportYaw, so a kit piece's front is its
	-- local +Z (the Blender -Y front) and yaw = atan2(dx, dz) turns that front to the world direction (dx, dz). The skull turns on its neck:
	-- 40 degrees off the spine's line (yaw 52) toward the Altar_SnowRefuge > S4_LakeMargin approach (bearing 133); each spine piece's head end
	-- points back at the piece before it, toward the skull. Each piece stands on its own ice height (no lake pad yet). Clearances from the
	-- IceMarker series and roads are checked in tools/test_frostmere_dragon.luau.
	extend(H, {
		at("Dragon_Skull", "Frost_Dragon_Skull", -4213, -5658, 92),
		at("Dragon_RibArch_Tall_1", "Frost_Dragon_RibArch_Tall", -4300, -5725, 52),
		at("Dragon_RibArch_Tall_2", "Frost_Dragon_RibArch_Tall", -4345, -5752, 59),
		at("Dragon_RibArch_Broken", "Frost_Dragon_RibArch_Broken", -4385, -5789, 47),
		at("Dragon_SpineTail_A", "Frost_Dragon_SpineTail", -4447, -5842, 50),
		at("Dragon_SpineTail_B", "Frost_Dragon_SpineTail", -4538, -5919, 50),
		-- heaved ice: skull throat, rib feet and the spine plunge point (A = the larger slab cluster, B = the smaller)
		at("Dragon_IceHeave_01", "Frost_Dragon_IceHeave_A", -4195, -5712, 210),
		at("Dragon_IceHeave_02", "Frost_Dragon_IceHeave_A", -4321, -5698, 290),
		at("Dragon_IceHeave_03", "Frost_Dragon_IceHeave_B", -4280, -5751, 35),
		at("Dragon_IceHeave_04", "Frost_Dragon_IceHeave_B", -4362, -5724, 150),
		at("Dragon_IceHeave_05", "Frost_Dragon_IceHeave_A", -4406, -5767, 95),
		at("Dragon_IceHeave_06", "Frost_Dragon_IceHeave_B", -4492, -5880, 320),
	})
	local court, towerFoot, observatory: any
	for _, pad in Overworld.terrainData().Pads do
		if pad.Id == "Frostmere_Court" then
			court = pad
		elseif pad.Id == "Frostmere_TowerFoot" then
			towerFoot = pad
		elseif pad.Id == "FrostObservatory" then
			observatory = pad
		end
	end
	if court and towerFoot then
		-- The import negates the model's x and z, so the porch is on local -Z; yaw 90 turns it west to the court. The 78-stud
		-- porch reach puts the porch lip on the court's east edge and the shaft over the TowerFoot pad.
		local x, y, z = court.X + court.HX + OSS_TOWER_FRONT, towerFoot.Y, towerFoot.Z
		local yaw = 90
		local rad = math.rad(yaw)
		local porchOffset = 68
		extend(H, {
			at("Ossuary_BellTower", OSS_TOWER, x, z, yaw, { Y = y, Foot = { 0, towerFoot.X - x }, Sink = 0, Fixed = true, Landmark = true }),
			at("Ossuary_GreatBell", "Frost_OssuaryGreatBell", x, z, yaw, { Y = y + 267, Sink = 0, Hang = true, Landmark = true }),
			at("Ossuary_MourningBell", "Frost_OssuaryMourningBell", x - porchOffset * math.sin(rad), z - porchOffset * math.cos(rad), yaw,
				{ Y = y + 9, Sink = 0, Hang = true, Landmark = true }),
		})
	end
	if not observatory then
		return H -- no FrostObservatory pad in Overworld: the ring waits for it
	end
	local x, z = observatory.X, observatory.Z
	local springOffset, springHeight = 5.2, 59.2 -- Bronze springer tip in starless_observatory.py.
	local pierCount, snappedCount = 0, 0
	local ribs = { [0] = 1, [2] = 2, [8] = 3 }
	for i = 0, 9 do
		local angle = 36 * i
		local dx, dz = math.cos(math.rad(angle)), math.sin(math.rad(angle))
		local px, pz = x + 140 * dx, z + 140 * dz
		-- The import negates the model's x, so the rib and springer run along local -X: yaw -angle points them at the centre.
		local yaw = (180 - angle) % 360 - 180
		if i >= 4 and i <= 7 then
			snappedCount += 1
			table.insert(H, at(string.format("Obs_PierSnapped_%02d", snappedCount), "Frost_Obs_PierSnapped", px, pz, yaw, { Sink = 0 }))
			if snappedCount <= 3 then
				table.insert(H, at(string.format("Obs_RibBroken_%02d", snappedCount), "Frost_Obs_RibBroken", x + 119 * dx, z + 119 * dz, yaw, { Sink = 0 }))
			end
		else
			pierCount += 1
			table.insert(H, at(string.format("Obs_Pier_%02d", pierCount), "Frost_Obs_Pier", px, pz, yaw, { Sink = 0 }))
			local rib = ribs[i]
			if rib then
				table.insert(H, at(string.format("Obs_Rib_%02d", rib), "Frost_Obs_Rib", px - springOffset * dx, pz - springOffset * dz,
					yaw, { Sink = -springHeight }))
			end
		end
	end
	table.insert(H, at("Obs_Armillary", "Frost_Obs_Armillary", x + 38, z + 14, 25, { Sink = 0 }))
	local railRadius, railLength = 155, 16
	local railStep = 2 * math.asin(railLength / (2 * railRadius))
	for arc, start in { 70, 250 } do
		for i = 0, 3 do
			local angle = math.rad(start) + i * railStep
			local id = string.format("Obs_Balustrade_%02d", (arc - 1) * 4 + i + 1)
			local yaw = (270 - math.deg(angle + railStep / 2)) % 360 - 180 -- 90 - mid-angle: the rail runs along local -X
			table.insert(H, at(id, "Frost_Obs_Balustrade", x + railRadius * math.cos(angle), z + railRadius * math.sin(angle), yaw, { Sink = 0 }))
		end
	end
	return H
end

-------------------------------------------------------------------------------------------------
-- The chained rocks (win-134). Two rocks hang over the slope east of the Thousand Steps road. Four chains hold them: Rock A's
-- upper stub runs to an anchor on the ridge, its keel to an anchor on the lower slope, a cross-tie runs to Rock B, and Rock B's
-- upper stub runs to an anchor in the east. The rocks, the anchors and every chain tile are Hang rows: they stand at their own Y,
-- with no ground ray, and a chain tile carries its full Basis.
-- Stub data come from the kit manifest (work/vesperhold-claude/ashen-climb/manifest.json, Blender axes): the last stub link's
-- centre, its width axis and the run direction. The import lands Blender (x, y, z) on local (-x, z, y) about the bounding-box foot
-- centre (registry readback of the stubs' centre). Each chain is made of Ash_Chain_Segment tiles: four links, pitch 4.5 at scale 1,
-- tiled every four pitches, and scaled so whole tiles fill the run. The roll is set at the anchor end, where a player can walk up:
-- the last link hooks the anchor ring's tube on the pull side.
-------------------------------------------------------------------------------------------------

local HANG_BOX: { [string]: { number } } = { -- Blender bounding box { minX, maxX, minY, maxY, minZ }
	Ash_Chained_Rock_A = { -28.409, 37.25, -24.595, 31.764, -26.466 },
	Ash_Chained_Rock_B = { -30.025, 22.945, -20.678, 25.305, -24.307 },
	Ash_Chain_Anchor = { -5.261, 4.846, -4.835, 4.885, -4.0 },
}
local HANG_STUB: { [string]: any } = { -- piece, last link centre, its width axis, run direction (Blender)
	A_NW = { "Ash_Chained_Rock_A", { -14.69, 28.979, 16.832 }, { 0.226, -0.312, 0.923 }, { -0.421, 0.823, 0.381 } },
	A_E = { "Ash_Chained_Rock_A", { 34.285, -1.871, 0.74 }, { 0.011, 0.895, -0.445 }, { 0.923, -0.181, -0.341 } },
	A_S = { "Ash_Chained_Rock_A", { 10.673, -14.66, -22.533 }, { 0.987, 0.157, -0.039 }, { 0.06, -0.581, -0.812 } },
	B_W = { "Ash_Chained_Rock_B", { -27.076, 2.441, 0.271 }, { -0.128, -0.986, 0.107 }, { -0.902, 0.16, 0.401 } },
	B_NE = { "Ash_Chained_Rock_B", { 8.726, 22.301, 4.221 }, { -0.085, 0.269, 0.959 }, { 0.362, 0.905, -0.221 } },
}
local RING_CENTRE, RING_R, RING_TUBE = { 0, -0.6, 9.2 }, 2.15, 0.582 -- the anchor ring (Blender); its axis is Blender X
local LINK_PITCH, LINK_INNER, SEG_LIFT = 4.5, 2.25, 1.71 -- SEG_LIFT: the segment's registry centre above its foot
local CROSS_GAP = 40.5 -- Rock A's E stub link to Rock B's W stub link: nine pitches, so the cross-tie is two tiles at scale 1

local function vadd(a: { number }, b: { number }, k: number?): { number } local f = k or 1; return { a[1] + b[1] * f, a[2] + b[2] * f, a[3] + b[3] * f } end
local function vsub(a: { number }, b: { number }): { number } return { a[1] - b[1], a[2] - b[2], a[3] - b[3] } end
local function vdot(a: { number }, b: { number }): number return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end
local function vcross(a: { number }, b: { number }): { number } return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] } end
local function vlen(a: { number }): number return math.sqrt(vdot(a, a)) end
local function vunit(a: { number }): { number } local l = vlen(a); return { a[1] / l, a[2] / l, a[3] / l } end
-- Blender point or direction to the piece's local frame, then into the world for a pose { X, Y, Z, Yaw } (CFrame.Angles(0, yaw, 0))
local function hangLocal(piece: string, q: { number }): { number }
	local b = HANG_BOX[piece]
	return { -(q[1] - (b[1] + b[2]) / 2), q[3] - b[5], q[2] - (b[3] + b[4]) / 2 }
end
local function turnY(yaw: number, v: { number }): { number }
	local c, s = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
	return { v[1] * c + v[3] * s, v[2], -v[1] * s + v[3] * c }
end
local function stubWorld(pose: any, key: string): ({ number }, { number }, { number })
	local st = HANG_STUB[key]
	local o = { pose.X, pose.Y, pose.Z }
	return vadd(o, turnY(pose.Yaw, hangLocal(st[1], st[2]))), turnY(pose.Yaw, { -st[3][1], st[3][3], st[3][2] }), turnY(pose.Yaw, { -st[4][1], st[4][3], st[4][2] })
end

-- Tiles from link centre s0 (a stub's last link, not part of the run) to e: the run's last link (extra 0), or the far stub's last
-- link (extra 1). wEven is the width axis of the run's even links. Returns the rows and the run's facts for the tests.
local function chainTiles(id: string, s0: { number }, e: { number }, wEven: { number }, extra: number): ({ any }, any)
	local D = vlen(vsub(e, s0))
	local d = vunit(vsub(e, s0))
	local k = math.max(1, math.floor((D / LINK_PITCH - extra) / 4 + 0.5))
	local p = D / (4 * k + extra)
	local s = p / LINK_PITCH
	local X = { -d[1], -d[2], -d[3] }
	local Z = vunit(vsub(wEven, vadd({ 0, 0, 0 }, d, vdot(wEven, d))))
	local Y = vcross(Z, X)
	local rows = {}
	for m = 0, k - 1 do
		local c = vadd(s0, d, p * (4 * m + 2.5))
		local o = vadd(c, Y, -SEG_LIFT * s)
		table.insert(rows, at(string.format("%s_%02d", id, m + 1), "Ash_Chain_Segment", o[1], o[3], math.deg(math.atan2(d[1], d[3])),
			{ Y = o[2], Sink = 0, Scale = s, Hang = true, Cliff = true, Basis = { X[1], X[2], X[3], Y[1], Y[2], Y[3] } }))
	end
	return rows, { Id = id, From = s0, To = e, Dir = d, Pitch = p, Scale = s, Tiles = k, Extra = extra, WidthEven = Z }
end

BiomeDressing.Chasm = { Runs = {} :: { any }, Rocks = {} :: { [string]: any }, Anchors = {} :: { [string]: any } }

local function chasmHeroes(): { any }
	local out: { any } = {}
	table.clear(BiomeDressing.Chasm.Runs)
	local A = { X = -7110, Y = 1408, Z = -7680, Yaw = 155 }
	local aE, aEw, aEd = stubWorld(A, "A_E")
	local bLast = vadd(aE, aEd, CROSS_GAP)
	local B = { X = 0, Y = 0, Z = 0, Yaw = 152 }
	local bOff = turnY(B.Yaw, hangLocal("Ash_Chained_Rock_B", HANG_STUB.B_W[2]))
	B.X, B.Y, B.Z = bLast[1] - bOff[1], bLast[2] - bOff[2], bLast[3] - bOff[3]
	for _, r in { { "Chasm_Rock_A", "Ash_Chained_Rock_A", A }, { "Chasm_Rock_B", "Ash_Chained_Rock_B", B } } do
		table.insert(out, at(r[1], r[2], r[3].X, r[3].Z, r[3].Yaw, { Y = r[3].Y, Sink = 0, Hang = true, Cliff = true }))
		BiomeDressing.Chasm.Rocks[r[1]] = r[3]
	end
	-- Stub to anchor: the anchor stands on the lowest ground within 5 studs, its ring axis (local X) along the run.
	local function toAnchor(id: string, pose: any, key: string, ax: number, az: number)
		local s0, w0, sd = stubWorld(pose, key)
		local lo = math.huge
		for k = 0, 8 do
			local r = if k == 8 then 0 else 5
			lo = math.min(lo, Overworld.heightAt(ax + math.cos(k * math.pi / 4) * r, az + math.sin(k * math.pi / 4) * r))
		end
		local yaw = math.deg(math.atan2(-(az - s0[3]), ax - s0[1]))
		table.insert(out, at(id .. "_Anchor", "Ash_Chain_Anchor", ax, az, yaw, { Y = lo, Sink = 0, Hang = true, Cliff = true }))
		local rc = vadd({ ax, lo, az }, turnY(yaw, hangLocal("Ash_Chain_Anchor", RING_CENTRE)))
		local axis = turnY(yaw, { 1, 0, 0 })
		local d = vunit(vsub(rc, s0))
		local pull = { -d[1], -d[2], -d[3] }
		local u = vunit(vsub(pull, vadd({ 0, 0, 0 }, axis, vdot(pull, axis))))
		local hook = vadd(rc, u, RING_R)
		local e = vadd(hook, d, -(LINK_INNER - RING_TUBE))
		local wOdd = vunit(vcross(d, vcross(axis, u)))
		local rows, run = chainTiles(id, s0, e, vcross(wOdd, d), 0)
		run.Stub, run.StubDir, run.StubWidth, run.Ring, run.RingAxis, run.Hook = key, sd, w0, rc, axis, hook
		BiomeDressing.Chasm.Anchors[id] = { X = ax, Y = lo, Z = az, Yaw = yaw }
		table.insert(BiomeDressing.Chasm.Runs, run)
		for _, row in rows do table.insert(out, row) end
	end
	toAnchor("Chasm_Chain_A_Ridge", A, "A_NW", -7122, -7868)
	toAnchor("Chasm_Chain_A_Keel", A, "A_S", -7140, -7579)
	toAnchor("Chasm_Chain_B_East", B, "B_NE", -6871, -7761)
	-- Cross-tie: link widths turn about the run from Rock A's stub; Rock B's stub link sits in the air, 40+ studs up.
	local bW, _, bWd = stubWorld(B, "B_W")
	local d = vunit(vsub(bW, aE))
	local rows, run = chainTiles("Chasm_Chain_A_B", aE, bW, vcross(d, aEw), 1)
	run.Stub, run.StubDir, run.StubWidth, run.FarStubDir = "A_E", aEd, aEw, bWd
	table.insert(BiomeDressing.Chasm.Runs, run)
	for _, row in rows do table.insert(out, row) end
	return out
end

local function mountainHeroes(): { any }
	local H: { any } = {
		at("SummitPagoda", "Summit_Temple_Pagoda", -7320, -8030, 0, { Landmark = true }),
		at("SummitWing", "Summit_Temple_Wing", -7100, -8000, 0),
		at("ThousandStepsGate", "Mtn_Thousand_Steps_Gate", -7400, -7300, 0, { Landmark = true, Road = true }),
		at("PassGate", "Mtn_Pass_Gate", -8300, -4700, 90, { Road = true }),
		at("ViewpointCairn", "Mtn_Viewpoint_Cairn", -6800, -6600, 0),
	}
	extend(H, shelters("MountainAscent", { MountainRefuge = "Mtn_Refuge_Hall" }))
	extend(H, ring("RefugeWindbreak", "Mtn_Windbreak", -7750, -6500, 52, 5))
	-- The Storm Trail's five flights up to the Wyrm's crown (Storm* and CrownStair) are cut stairs of the crown kit, outside this region's part budget.
	for _, r in Overworld.Blockout.Ramps do
		local stormTrail = string.sub(r.Id, 1, 5) == "Storm" or r.Id == "CrownStair"
		if r.Region == "MountainAscent" and not stormTrail then extend(H, rampStairs(r, "Mtn_Stair_Run", 10, { { "Mtn_Stair_Mid", 12.9 }, { "Mtn_Stair_Steep", 16 } })) end
	end
	for _, l in Overworld.Blockout.Lifts do
		if l.Region == "MountainAscent" then extend(H, liftEnds(l, "Mtn_Lift_Station", "Mtn_Lift_Pylon", 5)) end
	end
	-- Thousand Steps and the summit approach: a stair flight and a retaining wall every 60 studs through the switchbacks
	for i, key in { "Altar_MountainRefuge>M4_ThousandSteps", "M4_ThousandSteps>Altar_ColosseumAntechamber" } do
		extend(H, { series("Switchback_Stair" .. i, "Mtn_Stair_Run", key, 60, 0, { Start = 40, End = 50, Road = true }) })
		extend(H, { series("Switchback_Wall" .. i, "Mtn_Retaining_Wall", key, 60, { 13, -13 }, { Start = 70, End = 50 }) })
		extend(H, { series("WindCairn" .. i, "Mtn_Wind_Cairn", key, 90, { 11, -11 }, { Start = 55 }) })
	end
	-- Route markers (win-132): basalt cairn waystones and way-pillars up the pass, to the refuge, and on the long road from the White
	-- Pass. Rows 13 and 22 stand the upright pillar where the audit planned a fallen one: no ground near either spot is level enough
	-- for the 15-stud spill of drums.
	extend(H, {
		routeMarker("RouteWaystone_07", "Route_Waystone_Mountain", "B3_KilnWorks>M1_PassFoot", -8280, -4679),
		routeMarker("RoutePillar_08", "Route_Pillar_Standing", "M1_PassFoot>M2_RockSteps", -8076.3, -5325.5),
		routeMarker("RouteWaystone_09", "Route_Waystone_Mountain", "M2_RockSteps>Altar_MountainRefuge", -7921.1, -6173.6),
		routeMarker("RoutePillar_13", "Route_Pillar_Standing", "Altar_MountainRefuge>M4_ThousandSteps", -7603.7, -6818.1),
		routeMarker("RouteWaystone_21", "Route_Waystone_Mountain", "M1_WhitePassFoot>Altar_MountainRefuge", -6123.1, -6842.2),
		routeMarker("RoutePillar_22", "Route_Pillar_Standing", "M1_WhitePassFoot>Altar_MountainRefuge", -6609.6, -6462.5),
		routeMarker("RouteWaystone_23", "Route_Waystone_Mountain", "M1_WhitePassFoot>Altar_MountainRefuge", -7378.1, -6722.6),
	})
	-- The Ashen climb (win-134, ashen-stair-climb-plan.md): guard posts at the pass foot, the refuge approach and the White Pass spur;
	-- pilgrim shelters on the lower steps and the gallery turn; broken landings; the chained rocks. Sink keeps each skirt in the
	-- ground on its downhill side (the plan's probe). The ThousandStepsMid and ChasmOverlook shelters have no site within 70 studs
	-- that buries less than 12 studs uphill, so they are not placed. The gallery turn and chasm-lip pieces moved to the nearest
	-- passing ground (burial 9.1 and 4.2).
	extend(H, {
		at("Climb_GuardPost_PassFoot", "Ash_Guard_Post", -8244, -4838, 54, { Ground = true, AvoidRoad = 18 }),
		at("Climb_GuardPost_RefugeApproach", "Ash_Guard_Post", -7920, -5905, -82, { Ground = true, AvoidRoad = 18, Sink = 3.1 }),
		at("Climb_GuardPost_WhitePassSpur", "Ash_Guard_Post", -6348, -6768, 39, { Ground = true, AvoidRoad = 18, Sink = 1.7 }),
		at("Climb_Shelter_LowerSteps", "Ash_Pilgrim_Shelter", -8266, -5148, 78, { Ground = true, AvoidRoad = 20, Sink = 6.9 }),
		at("Climb_Shelter_GalleryTurn", "Ash_Pilgrim_Shelter", -7988, -6566, -18, { Ground = true, AvoidRoad = 20, Sink = 7.2 }),
		at("Climb_BrokenLanding_RockSteps", "Ash_Broken_Landing", -8092, -5668, 142, { Ground = true, AvoidRoad = 20 }),
		at("Climb_BrokenLanding_ViewpointEdge", "Ash_Broken_Landing", -7010, -6576, 96, { Ground = true, AvoidRoad = 20 }),
		at("Climb_BrokenLanding_ChasmLip", "Ash_Broken_Landing", -7082, -7910, 90, { Cliff = true, Sink = 2.8 }),
	})
	extend(H, chasmHeroes())
	return H
end

BiomeDressing.Defs = {
	GoldenRavine = {
		Corridor = { Half = 110, Fade = 60, Discs = { { Node = "Altar_RavineOverlook", R = 150 }, { Node = "G4_FarSide", R = 130 } } },
		-- Tall plants keep clear of the sight lines from the crossing's far half to the Cliff Monastery (the far side's goal; the
		-- aqueduct hero was dropped on 8 Dec as a borrowed beat).
		Lane = { Landmark = "AmberfallMonastery", Edge = "G3_Crossing>G4_FarSide", Reach = 650, HalfWidth = 14 },
		Scatter = {
			Rock = { Salt = 5, Spacing = 40, Base = 0.6, MaxSlope = 1.6, MinSlope = 0.1, Tall = true, Scale = { 0.8, 1.3 },
				Pieces = { { "Amber_Boulder_A", 0.12 }, { "Amber_Boulder_B", 0.12 }, { "Amber_Boulder_C", 0.08 }, { "Amber_Scree_A", 0.1 }, { "Amber_Scree_B", 0.1 }, { "Amber_Ledge_Long", 0.1 },
						{ "Amber_Ledge_Overhang", 0.1 }, { "Amber_Cliff_Wall_A", 0.08 }, { "Amber_Cliff_Wall_B", 0.08 }, { "Amber_Cliff_Corner", 0.06 }, { "Amber_Spire", 0.06 } },
				Material = { Sandstone = 1, Sand = 0.5, Grass = 0.3, Ground = 0.4, Limestone = 0.4 } },
			Tree = { Salt = 1, Spacing = 46, Base = 0.55, MaxSlope = 0.5, Tall = true, Scale = { 0.85, 1.2 },
				Pieces = { { "Amber_RedTrunk_A", 0.22 }, { "Amber_RedTrunk_B", 0.16 }, { "Amber_Maple_Red", 0.18 }, { "Amber_Maple_Gold", 0.12 }, { "Amber_Cliff_Pine", 0.12 },
						{ "Amber_Maple_Sapling", 0.12 }, { "Amber_Dead_Snag", 0.08 } }, Material = { Grass = 1, Sand = 0.35, Ground = 0.3, Sandstone = 0.08 } },
			Shrub = { Salt = 2, Spacing = 22, Base = 0.4, MaxSlope = 0.7, Scale = { 0.8, 1.4 },
				Pieces = { { "Amber_Shrub_Dry", 0.3 }, { "Amber_Shrub_Sumac", 0.25 }, { "Amber_Stump", 0.15 }, { "Amber_Fallen_Log", 0.15 }, { "Amber_Root_Tangle", 0.15 } }, Material = { Grass = 1, Sand = 0.6, Sandstone = 0.15, Ground = 0.4 } },
			Fern = { Salt = 3, Spacing = 18, Base = 0.3, MaxSlope = 0.8, Scale = { 0.8, 1.5 },
				Pieces = { { "Amber_Fern_Bronze", 0.5 }, { "Amber_Leaf_Litter_A", 0.25 }, { "Amber_Leaf_Litter_B", 0.25 } }, Material = { Grass = 0.8, Sand = 0.5, Ground = 0.2 } },
			Grass = { Salt = 4, Spacing = 11, Base = 0.45, MaxSlope = 0.6, Scale = { 0.9, 1.7 },
				Pieces = { { "Amber_Grass_Pale", 0.5 }, { "Amber_Grass_Dry", 0.3 }, { "Amber_Grass_Seed", 0.2 } }, Material = { Grass = 1, Sand = 0.45, Ground = 0.2, Sandstone = 0.05 } },
		},
		Hero = ravineHeroes,
	},
	AridBasin = {
		Corridor = { Half = 80, Fade = 50, Density = 0.45, Discs = { { Node = "Altar_BasinCistern", R = 150 }, { Node = "B3_KilnWorks", R = 120 }, { Node = "B6_DuneRuin", R = 110 }, { Node = "B4_SaltPan", R = 140 } } },
		Lane = { Hero = "GateStatue", Edge = "B3_KilnWorks>B4_SaltPan", Reach = 700, HalfWidth = 16 },
		Scatter = {
			Rock = { Salt = 5, Spacing = 36, Base = 0.7, MaxSlope = 1.6, MinSlope = 0.1, Tall = true, Scale = { 0.8, 1.3 },
				Pieces = { { "Tide_Boulder_A", 0.2 }, { "Tide_Boulder_B", 0.2 }, { "Tide_Boulder_C", 0.12 }, { "Salt_Crust_Slab_A", 0.04 }, { "Salt_Crust_Slab_B", 0.04 }, { "Sea_Stack_Base", 0.06 },
					{ "Sea_Stack_Mid", 0.06 }, { "Sea_Stack_Cap", 0.06 }, { "Shore_Cliff_A", 0.06 }, { "Shore_Cliff_B", 0.06 }, { "Shore_Cliff_Corner", 0.1 } },
				ByMaterial = { Salt = { { "Salt_Crust_Slab_A", 0.3 }, { "Salt_Crust_Slab_B", 0.3 }, { "Salt_Crystal_Cluster", 0.25 }, { "Salt_Cairn", 0.15 } } },
				Material = { Sandstone = 1, Limestone = 0.6, Sand = 0.35, Salt = 1.6, Ground = 0.4 } },
			-- Base 0.6 (win-87): the rolling-hills pass left 18 sparse pines on the new slopes; 0.6 keeps the Saltreach above 20.
			Tree = { Salt = 1, Spacing = 70, Base = 0.6, MaxSlope = 0.45, Tall = true, Scale = { 0.85, 1.2 },
				Pieces = { { "Salt_Pine_A", 0.35 }, { "Salt_Pine_B", 0.35 }, { "Salt_Pine_Dead", 0.3 } }, Material = { Sand = 0.5, Limestone = 0.4, Sandstone = 0.1, Ground = 0.3 } },
			Shrub = { Salt = 2, Spacing = 22, Base = 0.45, MaxSlope = 0.7, Scale = { 0.8, 1.4 },
				Pieces = { { "Dune_Scrub_A", 0.3 }, { "Dune_Scrub_B", 0.3 }, { "Driftwood_Log", 0.2 }, { "Driftwood_Pile", 0.2 } }, Material = { Sand = 1, Limestone = 0.7, Sandstone = 0.2, Ground = 0.4 } },
			Fern = { Salt = 3, Spacing = 26, Base = 0.3, MaxSlope = 0.7, Scale = { 0.8, 1.4 },
				Pieces = { { "Shore_Reeds", 0.5 }, { "Kelp_Wrack", 0.5 } }, Material = { Sand = 0.7, Limestone = 0.6, Sandstone = 0.2 } },
			-- Base 0.27 (win-119): the material floor turned the leaked Bellwood mud back into sand, so 0.35 overran the 1900 placements.
			Grass = { Salt = 4, Spacing = 12, Base = 0.27, MaxSlope = 0.6, Scale = { 0.9, 1.6 },
				Pieces = { { "Salt_Grass_Tuft", 0.55 }, { "Salt_Grass_Tall", 0.45 } }, Material = { Sand = 1, Limestone = 0.5, Ground = 0.2 } },
		},
		Hero = basinHeroes,
	},
	Snowfields = {
		Corridor = { Half = 70, Fade = 45, Density = 0.3, Discs = { { Node = "Altar_SnowRefuge", R = 150 }, { Node = "S3_Watchpost", R = 130 } } },
		Lane = { Hero = "WatchBeacon", Edge = "S1_HeadwaterGorge>S3_Watchpost", Reach = 700, HalfWidth = 14 },
		Scatter = {
			Rock = { Salt = 5, Spacing = 34, Base = 0.7, MaxSlope = 1.6, MinSlope = 0.1, Tall = true, Scale = { 0.8, 1.3 },
				Pieces = { { "Frost_Boulder_A", 0.12 }, { "Frost_Boulder_B", 0.12 }, { "Frost_Boulder_C", 0.08 }, { "Frost_Ice_Shards_A", 0.1 }, { "Frost_Ice_Shards_B", 0.1 }, { "Frost_Scree_A", 0.12 },
					{ "Frost_Scree_B", 0.1 }, { "Frost_Cliff_Wall_A", 0.1 }, { "Frost_Cliff_Wall_B", 0.08 }, { "Frost_Cliff_Corner", 0.08 } },
				Material = { Rock = 1, Snow = 0.35, Slate = 0.5, Ground = 0.2 } },
			Tree = { Salt = 1, Spacing = 38, Base = 0.8, MaxSlope = 0.6, Tall = true, Scale = { 0.85, 1.2 }, Alt = { 300, 720, 120 },
				Pieces = { { "Frost_Fir_A", 0.24 }, { "Frost_Fir_B", 0.2 }, { "Frost_Fir_Broad", 0.16 }, { "Frost_Fir_Sapling", 0.12 }, { "Frost_Birch_A", 0.1 }, { "Frost_Birch_B", 0.08 }, { "Frost_Dead_Snag", 0.1 } }, Material = { Snow = 0.5, Ground = 1, Slate = 0.3, Rock = 0.05 } },
			Shrub = { Salt = 2, Spacing = 20, Base = 0.4, MaxSlope = 0.7, Scale = { 0.8, 1.4 }, Alt = { 300, 780, 120 },
				Pieces = { { "Frost_Shrub_Frozen", 0.4 }, { "Frost_Shrub_Small", 0.4 }, { "Frost_Fallen_Log", 0.2 } }, Material = { Snow = 0.45, Ground = 1, Slate = 0.2 } },
			Fern = { Salt = 3, Spacing = 19, Base = 0.4, MaxSlope = 0.8, Scale = { 0.8, 1.4 }, Alt = { 300, 800, 150 },
				Pieces = { { "Frost_Grass_Tuft_B_One", 1 } }, Material = { Snow = 0.6, Ground = 0.9, Slate = 0.2 } },
			-- Leave mesh budget for the Ossuary's 38 sub-meshes.
			Grass = { Salt = 4, Spacing = 15, Base = 0.39, MaxSlope = 0.6, Scale = { 0.9, 1.6 }, Alt = { 300, 760, 120 },
				Pieces = { { "Frost_Grass_Tuft_A_One", 1 } }, Material = { Snow = 0.7, Ground = 1, Slate = 0.15 } },
		},
		Hero = snowHeroes,
	},
	MountainAscent = {
		Corridor = { Half = 80, Fade = 50, Density = 0.55, Discs = { { Node = "Altar_MountainRefuge", R = 140 }, { Node = "Altar_ColosseumAntechamber", R = 110 } } },
		-- The summit temple stays visible: tall plants keep off the lines from the switchbacks to the pagoda.
		Lane = { Hero = "SummitPagoda", Edge = "Altar_MountainRefuge>M4_ThousandSteps", Reach = 900, HalfWidth = 16 },
		Scatter = {
			Rock = { Salt = 5, Spacing = 36, Base = 0.5, MaxSlope = 1.8, MinSlope = 0.1, Tall = true, Scale = { 0.8, 1.3 },
				Pieces = { { "Ash_Boulder_A", 0.12 }, { "Ash_Boulder_B", 0.12 }, { "Ash_Boulder_C", 0.08 }, { "Ash_Scree_A", 0.1 }, { "Ash_Scree_B", 0.1 }, { "Ash_Ledge", 0.1 }, { "Ash_Crag", 0.1 },
					{ "Ash_Cliff_Switchback_A", 0.1 }, { "Ash_Cliff_Switchback_B", 0.08 }, { "Ash_Cliff_Corner", 0.1 } },
				Material = { Rock = 1, Basalt = 0.8, Slate = 0.6, Ground = 0.4, Snow = 0.2, LeafyGrass = 0.15, Grass = 0.15 } },
			Tree = { Salt = 1, Spacing = 34, Base = 0.9, MaxSlope = 0.6, Tall = true, Scale = { 0.85, 1.2 }, Alt = { 100, 560, 140 },
				Pieces = { { "Ash_Pine_A", 0.3 }, { "Ash_Pine_B", 0.25 }, { "Ash_Pine_C", 0.2 }, { "Ash_Snag_A", 0.13 }, { "Ash_Snag_B", 0.12 } }, Material = { LeafyGrass = 1, Grass = 0.8, Ground = 0.5, Slate = 0.15, Rock = 0.05 } },
			Shrub = { Salt = 2, Spacing = 18, Base = 0.45, MaxSlope = 0.8, Scale = { 0.8, 1.4 }, Alt = { 100, 800, 160 },
				Pieces = { { "Ash_Shrub", 0.35 }, { "Ash_Shrub_Small", 0.4 }, { "Ash_Snag_Fallen", 0.25 } }, Material = { LeafyGrass = 1, Grass = 0.7, Ground = 0.5, Slate = 0.25 } },
			Fern = { Salt = 3, Spacing = 16, Base = 0.35, MaxSlope = 0.8, Scale = { 0.8, 1.4 }, Alt = { 100, 520, 120 },
				Pieces = { { "Ash_Tussock_A", 0.5 }, { "Ash_Lichen_A", 0.25 }, { "Ash_Lichen_B", 0.25 } }, Material = { LeafyGrass = 1, Grass = 0.6, Ground = 0.4 } },
			Grass = { Salt = 4, Spacing = 11, Base = 0.4, MaxSlope = 0.7, Scale = { 0.9, 1.6 }, Alt = { 100, 700, 150 },
				Pieces = { { "Ash_Tussock_B", 1 } }, Material = { Grass = 1, LeafyGrass = 0.7, Ground = 0.4, Slate = 0.1 } },
		},
		Hero = mountainHeroes,
	},
}

-- Lifts: both ends must be built structures (hero stations tagged LiftEnd) and the map shows the link (a shortcut edge).
BiomeDressing.Lifts = {
	GoldenRavine = { { Id = "ChainLift", Edge = "G4_FarSide>Altar_RavineOverlook", Poi = "ChainLift" },
		{ Id = "GrottoLift", Edge = "G3_GrottoRim>G3_Grotto", Poi = "GrottoLift" },
		{ Id = "FallsLift", Edge = "G5_FallsHead>G10_FallsFoot", Poi = "FallsLift" } },
	AridBasin = {},
	Snowfields = {},
	MountainAscent = { { Id = "TempleLift", Edge = "Altar_ColosseumAntechamber>Altar_MountainRefuge", Poi = "TempleLift" } },
}

-------------------------------------------------------------------------------------------------
-- Deterministic hash (copy of SliceDressing's: murmur fmix32 over integer cell coordinates)
-------------------------------------------------------------------------------------------------

local TWO32 = 4294967296

local function mul32(a: number, b: number): number
	return ((bit32.rshift(a, 16) * b % 65536) * 65536 + (a % 65536) * b) % TWO32
end

local function hash(a: number, b: number, salt: number): number
	local x = bit32.bxor((a * 73856093) % TWO32, (b * 19349663) % TWO32, (salt * 83492791) % TWO32)
	x = mul32(bit32.bxor(x, bit32.rshift(x, 16)), 0x85ebca6b)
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

local function worldDist(x0: number, z0: number, x1: number, z1: number): number
	return math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
end
local segDist = Slice.segDist

local function inBox(bounds: any, x: number, z: number): boolean
	return math.abs(x - bounds.Center.X) <= bounds.Size.X * 0.5 and math.abs(z - bounds.Center.Z) <= bounds.Size.Z * 0.5
end
BiomeDressing.inBox = inBox

-- Altitude factor: 1 between Alt[1] and Alt[2], fading to 0 over Alt[3] studs beyond either.
function BiomeDressing.altFactor(alt: any, h: number): number
	if not alt then
		return 1
	end
	return smooth((h - (alt[1] - alt[3])) / alt[3]) * (1 - smooth((h - alt[2]) / alt[3]))
end

-------------------------------------------------------------------------------------------------
-- Exclusions (identical to the slice's, over this biome's pieces)
-------------------------------------------------------------------------------------------------

local function circles(heroes: { any }, extra: { any }): { any }
	local K: any = Slice.Keep
	local list: { any } = {}
	local function add(x: number, z: number, k: any)
		table.insert(list, { X = x, Z = z, Keep = k })
	end
	for _, a in Overworld.Altars do
		add(a.Placement.X, a.Placement.Z, K.Altar)
		add(a.Spawn.X, a.Spawn.Z, K.Arrival)
		add(a.Exit.X, a.Exit.Z, K.Arrival)
	end
	for _, r in Overworld.Rings do
		add(r.X, r.Z, K.Ring)
	end
	local rg = Overworld.Blockout.ReturnGate
	add(rg.X, rg.Z, K.ReturnGate)
	for _, sh in Overworld.Blockout.Shelters do
		local half = 0.5 * math.sqrt(sh.W ^ 2 + sh.D ^ 2)
		local k = {}
		for cls, pad in K.Shelter do
			k[cls] = half + pad
		end
		add(sh.X, sh.Z, k)
	end
	-- map greybox blocks keep a shelter's clearance; a long block (an aqueduct deck or arcade) as a row of squares along its length
	for _, f in Greybox.Fixes do
		for _, q in Greybox.place(f, Overworld.heightAt) do
			local long, short = math.max(q.SX, q.SZ), math.min(q.SX, q.SZ)
			local n = math.ceil(long / short - 0.01)
			local y = math.rad(q.Yaw)
			local ux, uz = if q.SX >= q.SZ then math.cos(y) else math.sin(y), if q.SX >= q.SZ then -math.sin(y) else math.cos(y)
			local k = {}
			for cls, pad in K.Shelter do
				k[cls] = 0.5 * math.sqrt((long / n) ^ 2 + short ^ 2) + pad
			end
			for j = 1, n do
				local t = (j - 0.5) * long / n - long / 2
				add(q.X + ux * t, q.Z + uz * t, k)
			end
		end
	end
	for _, group in { Overworld.Blockout.Bridges, Overworld.Blockout.Ramps, Overworld.Blockout.Lifts } do
		for _, b in group do
			add(b.A.X, b.A.Z, K.SpanEnd); add(b.B.X, b.B.Z, K.SpanEnd)
		end
	end
	for _, p in Overworld.Blockout.Portals do
		add(p.X, p.Z, K.SpanEnd)
	end
	-- Easter egg and notice sites: nothing grows on a hook rack or a notice board, whatever the budget trim keeps.
	for _, site in EasterEggs.sites() do
		local half = 0.5 * math.sqrt(site.Site.Foot[1] ^ 2 + site.Site.Foot[2] ^ 2)
		add(site.Site.X, site.Site.Z, { Tree = half + 24, Shrub = half + 12, Fern = half + 10, Grass = half + 9, Rock = half + 20 })
	end
	local function home(x: number, z: number, mob: string)
		local leash = Slice.MobLeash[mob]
		assert(leash, "SliceDressing.MobLeash lacks " .. mob)
		local k = {}
		for cls, f in K.Leash do
			k[cls] = f * leash
		end
		add(x, z, k)
	end
	for _, sp in Overworld.EncounterSpots do
		home(sp.Placement.X, sp.Placement.Z, sp.Mob)
	end
	for _, m in Overworld.Minibosses do
		home(m.Placement.X, m.Placement.Z, m.Id)
		for _, crew in m.Crew or {} do -- a guard's crew (the grave-robber diggers) fights on the same cleared ground
			home(crew.Placement.X, crew.Placement.Z, crew.Mob)
		end
	end
	home(Overworld.Training.Placement.X, Overworld.Training.Placement.Z, "SparringPhantom")
	for _, h in heroes do
		local radius = P[h.Piece].Radius * h.Scale
		local k = {}
		for cls, pad in K.Hero do
			k[cls] = radius + pad
		end
		add(h.X, h.Z, k)
	end
	for _, e in extra do
		add(e.X, e.Z, e.Keep)
	end
	return list
end

local function hostile(x: number, z: number, cls: string, list: { any }, roadSegs: { any }, lanes: { any }, tall: boolean, laneHalf: number): boolean
	local K: any = Slice.Keep
	for _, c in list do
		if worldDist(x, z, c.X, c.Z) < c.Keep[cls] then
			return true
		end
	end
	local road = K.Road[cls]
	for _, sg in roadSegs do
		if segDist(sg[1], sg[2], sg[3], sg[4], x, z) < road then
			return true
		end
	end
	if tall then
		for _, l in lanes do
			if segDist(l[1], l[2], l[3], l[4], x, z) < laneHalf then
				return true
			end
		end
	end
	return false
end

-- Footprint clearance for the uploaded kit's big rock and built masses (cliffs, spans, boat hulls): hostile() measures the centre, which is
-- enough for a boulder but lets a 45 stud cliff sit across a road or an altar pad. Applies from radius 14; trees keep their crown overhang.
local function massHostile(piece: any, radius: number, x: number, z: number, list: { any }, roadSegs: { any }): boolean
	if piece.Fam == nil or piece.Fam == "v" or radius <= 14 then
		return false
	end
	for _, c in list do
		if worldDist(x, z, c.X, c.Z) < c.Keep.Rock + 0.5 * radius then
			return true
		end
	end
	for _, sg in roadSegs do
		if segDist(sg[1], sg[2], sg[3], sg[4], x, z) < 0.6 * radius then
			return true
		end
	end
	return false
end

-------------------------------------------------------------------------------------------------
-- Interiors
-------------------------------------------------------------------------------------------------

-- Sample a carved or built interior every 8 studs; returns the record and appends placements.
local function buildInterior(spec: any, region: string, placements: { any }, extraCircles: { any }): any
	local way = passage(spec)
	local ax, az, bx, bz, len, tx, tz, yaw = way.AX, way.AZ, way.BX, way.BZ, way.Len, way.TX, way.TZ, way.Yaw
	local floorAt, roofedAt = way.floorAt, way.roofedAt
	local rec: any = { Id = spec.Id, Kind = spec.Kind, Mode = spec.Mode, Poi = spec.Poi, Region = region, Through = spec.Through, Length = len, Width = spec.Width, Height = spec.Height,
		RoofThickness = spec.Roof, Tag = "AsuraShelter", Yaw = yaw, A = { X = ax, Z = az }, B = { X = bx, Z = bz }, Fixed = spec.Fixed == true,
		MouthA = if spec.Portal then { X = ax, Z = az } else nil, ForestMouth = if spec.ThroughPortal then { X = bx, Z = bz } else nil, Roofs = {}, Open = {} }
	local slab, slabs = 24, 0
	local floorMin, topMax = math.huge, -math.huge
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	local d = 0
	local spanStart: number? = nil
	local function closeSpan(dEnd: number)
		if spanStart then
			local t0, t1 = spanStart / len, dEnd / len
			table.insert(rec.Roofs, { X0 = ax + (bx - ax) * t0, Z0 = az + (bz - az) * t0, X1 = ax + (bx - ax) * t1, Z1 = az + (bz - az) * t1, Y = floorAt((spanStart + dEnd) / 2 / len) + spec.Height,
				Length = dEnd - spanStart, Width = spec.Width + 2, Thickness = spec.Roof, Tag = "AsuraShelter" })
			spanStart = nil
		end
	end
	local openStart: number? = nil
	local roofLength, nRib, nBrazier = 0, 0, 0
	local function place(suffix: string, piece: string, x: number, z: number, y: number, yawDeg: number, scale: number, extra: any?)
		table.insert(placements, with({ Id = string.format("%s_%s", spec.Id, suffix), Piece = piece, Class = "Interior", Kind = "Interior", Cave = spec.Id, Fixed = spec.Fixed == true or spec.Carve == true, X = x, Z = z, GX = x, GZ = z, Y = y,
			Yaw = yawDeg + (BiomeDressing.ImportYaw[piece] or 0), Scale = scale, Sink = P[piece].Sink, Landmark = false, Cell = Slice.cellOf(x, z) }, extra))
	end
	while d < len do
		local dEnd = math.min(d + slab, len)
		local mid = (d + dEnd) / 2
		local t = mid / len
		local x, z = ax + (bx - ax) * t, az + (bz - az) * t
		local fl = floorAt(t)
		local okRoof = roofedAt(d) and roofedAt(mid) and roofedAt(dEnd)
		for _, dd in { d, dEnd } do
			local tt = dd / len
			local px, pz = ax + (bx - ax) * tt, az + (bz - az) * tt
			local w = spec.Width / 2 + 2
			for _, sx in { -w, w } do
				x0, x1 = math.min(x0, px - tz * sx), math.max(x1, px - tz * sx)
				z0, z1 = math.min(z0, pz + tx * sx), math.max(z1, pz + tx * sx)
			end
		end
		floorMin = math.min(floorMin, floorAt(d / len), floorAt(dEnd / len))
		topMax = math.max(topMax, floorAt(d / len) + spec.Height + spec.Roof, floorAt(dEnd / len) + spec.Height + spec.Roof)
		if okRoof then
			if openStart then
				table.insert(rec.Open, { From = openStart, To = d })
				openStart = nil
			end
			spanStart = spanStart or d
			roofLength += dEnd - d
			local across = math.ceil(spec.Width / 24)
			for c = 1, across do
				local off = (c - (across + 1) / 2) * 24
				slabs += 1
				place("Roof" .. slabs, "Cave_Roof_Slab", x - tz * off, z + tx * off, fl + spec.Height, yaw, 1, { Roof = true, Tag = "AsuraShelter" })
			end
			nRib += 1
			place("Rib" .. nRib, "Cave_Rib_Arch", x, z, fl, yaw, spec.Width / 16)
			if spec.Lights and nRib % 2 == 0 then
				nBrazier += 1
				-- a carved passage's floor corners are rounded by the voxel grid (13 to 15 clear at body height in the 16-wide Amber Cave),
				-- so its braziers stand 4 in from the wall, not 2, where the rock buried them (Play, 3 Dec)
				-- and stands on the rock itself: Probe has the service cast a short ray from 6 above the cut floor, inside the void,
				-- because the rounded floor rises 1 to 3 above the cut there and a 0.8-high fire pit at fl sank into it
				local inset = spec.Width / 2 - (if spec.Carve then 4 else 2)
				place("Brazier" .. nBrazier, "Cave_Brazier", x - tz * inset * (if nBrazier % 2 == 0 then 1 else -1), z + tx * inset * (if nBrazier % 2 == 0 then 1 else -1), fl, yaw, 1,
					if spec.Carve then { Probe = 6 } else nil)
			end
		else
			closeSpan(d)
			openStart = openStart or d
			-- the open cutting: keep scatter off it
			local r = spec.Width / 2 + 8
			for off = d, dEnd, 8 do
				local tt = off / len
				table.insert(extraCircles, { X = ax + (bx - ax) * tt, Z = az + (bz - az) * tt, Keep = { Tree = r + 6, Shrub = r, Fern = r, Grass = r, Rock = r + 4 } })
			end
		end
		-- stairs where the floor climbs more than 8 per cent over the slab
		local slope = (floorAt(math.min(dEnd / len, 1)) - floorAt(d / len)) / math.max(dEnd - d, 1)
		if math.abs(slope) > 0.08 then
			-- A carved cave's flight stands on its cut ramp: its Y is the flight's foot, so it takes the floor at its lower end (half its
			-- run either side of the slab's middle). At the mid-slab floor its top stood 4 studs proud of the ramp at the Amber Cave's
			-- mouth, a riser no one could climb (Play, 3 Dec).
			local half = P.Cave_Stair_Run.Size[3] / 2
			local stairY = if spec.Carve then math.min(floorAt(math.max(mid - half, 0) / len), floorAt(math.min(mid + half, len) / len)) else fl
			-- a flight climbs toward local -Z (its low end at +Z), so where the floor rises along the way it faces back along it
			place("Stair" .. (d // slab + 1), "Cave_Stair_Run", x, z, stairY, yaw + (if slope > 0 then 180 else 0), 1, { Climb = slope })
		end
		d += slab
	end
	closeSpan(len)
	if openStart then
		table.insert(rec.Open, { From = openStart, To = len })
	end
	-- merge roof slabs separated by one open slab edge? no: spans are the maximal roofed runs of whole slabs
	rec.RoofLength, rec.Slabs, rec.Ribs = roofLength, slabs, nRib
	rec.Extents = { X0 = x0, X1 = x1, Z0 = z0, Z1 = z1, Y0 = floorMin, Y1 = topMax }
	return rec
end

-------------------------------------------------------------------------------------------------
-- Builder
-------------------------------------------------------------------------------------------------

local builtCache: { [string]: any } = {}

local function expand(specs: { any }): { any }
	local out: { any } = {}
	for _, sp in specs do
		if sp.Series then
			local path = pathOf(sp.Edge)
			local last = path.Length * (sp.Until or 1) - (sp.End or 0)
			local k: number, d: number = 0, sp.Start or sp.Step * 0.5
			while d <= last do
				k += 1
				local off = if type(sp.Off) == "table" then sp.Off[(k - 1) % #sp.Off + 1] else (sp.Off or 0)
				table.insert(out, with(sp, { Series = false, Id = string.format("%s_%03d", sp.Id, k), Arc = d, Off = off }))
				d += sp.Step
			end
		else
			table.insert(out, sp)
		end
	end
	return out
end

-- Walkable edges of a region, as segments: the biome's corridor spine (lift lines are flown, not walked).
local FLOWN: { [string]: boolean } = { ["G4_FarSide>Altar_RavineOverlook"] = true, ["Altar_ColosseumAntechamber>Altar_MountainRefuge"] = true }
-- Roads that get no corridor scatter. The Observatory road crosses open plateau that the ravine's other roads already dress;
-- its 1,100 studs of scatter would put the Golden Ravine over its LOD tris budget.
local BARE: { [string]: boolean } = { ["B1_CaravanDescent>G11_ObservatoryShelf"] = true }
local function walks(region: string): { any }
	local out: { any } = {}
	for _, e in Overworld.Edges do
		local key = e.A .. ">" .. e.B
		local under = Overworld.TerrainDef.Underground
		-- an overlaid edge runs on ground another walk already dresses (the S1 road), or on the ossuary way, whose axis stays clear
		if e.Region == region and not FLOWN[key] and not BARE[key] and not Overworld.TerrainDef.Overlaid[key] and not (under[e.A] and under[e.B]) then
			table.insert(out, pathOf(key))
		end
	end
	return out
end
BiomeDressing.walks = walks

-- Distance to a spine (a list of paths) through a 64 stud grid. Each segment is filed under every cell its box, grown by reach,
-- touches, so a point within reach of a segment always finds it in its own cell. The query returns the exact distance (the same
-- segDist calls and argument order as a full scan, so the same floats) whenever the true distance is reach or less, and some
-- value above reach otherwise. Callers that only act within reach therefore behave exactly as with the full scan.
local SPINE_CELL = 64
function BiomeDressing.spineIndex(spine: { any }, reach: number): (number, number) -> number
	local cells: { [number]: { number } } = {}
	local segs: { number } = {}
	for _, path in spine do
		local pts = path.Points
		for k = 2, #pts do
			local ax, az, bx, bz = pts[k - 1][1], pts[k - 1][2], pts[k][1], pts[k][2]
			table.insert(segs, ax)
			table.insert(segs, az)
			table.insert(segs, bx)
			table.insert(segs, bz)
			local s = #segs - 3
			for cx = math.floor((math.min(ax, bx) - reach) / SPINE_CELL), math.floor((math.max(ax, bx) + reach) / SPINE_CELL) do
				for cz = math.floor((math.min(az, bz) - reach) / SPINE_CELL), math.floor((math.max(az, bz) + reach) / SPINE_CELL) do
					local key = cx * 65536 + cz
					local list = cells[key]
					if not list then
						list = {}
						cells[key] = list
					end
					table.insert(list, s)
				end
			end
		end
	end
	return function(x: number, z: number): number
		local list = cells[math.floor(x / SPINE_CELL) * 65536 + math.floor(z / SPINE_CELL)]
		local dmin = math.huge
		if list then
			for _, s in list do
				dmin = math.min(dmin, segDist(segs[s], segs[s + 1], segs[s + 2], segs[s + 3], x, z))
			end
		end
		return dmin
	end
end

-- Placements for one biome: { Placements, Heroes, Interiors, Counts, ByClass, Cells, MeshParts, PlaceholderParts, Tris, TrisLod, Bounds,
-- Lanes, RoadSegments, Dropped }. Pure and memoised (build(id, true) rebuilds); same seed and terrain, same list.
-- tick (optional) is called inside every long loop so a server can yield between slices (BiomeDressingService passes a pacer).
function BiomeDressing.build(id: string, fresh: boolean?, tick: (() -> ())?): any
	local pace: () -> () = tick or function() end
	if fresh then
		builtCache[id] = nil
	end
	if builtCache[id] then
		return builtCache[id]
	end
	local def: any = (BiomeDressing.Defs :: any)[id]
	assert(def, "BiomeDressing: unknown biome " .. tostring(id))
	local bounds = Overworld.Regions[id].Bounds
	local biomeIndex = table.find(BiomeDressing.Order, id) :: number
	local placements: { any } = {}
	local heroes: { any } = {}
	local dropped = 0

	-- Ground filter for series and rings: a post is dropped (counted) where the ground is wet, cliff, a road, an altar or a foe's home.
	local allRoads: { any } = {}
	for _, road in Overworld.terrainData().Roads do
		for k = 2, #road.Points do
			table.insert(allRoads, { road.Points[k - 1][1], road.Points[k - 1][2], road.Points[k][1], road.Points[k][2] })
		end
	end
	local function groundOk(x: number, z: number, avoidRoad: number): boolean
		local h, _, channelW, chasmW = Overworld.sampleAt(x, z)
		local sx, sz = (Overworld.heightAt(x + 4, z) - h) / 4, (Overworld.heightAt(x, z + 4) - h) / 4
		if channelW >= 0.5 or chasmW >= 0.01 or math.sqrt(sx * sx + sz * sz) >= 0.9 then
			return false
		end
		for _, a in Overworld.Altars do
			if worldDist(x, z, a.Placement.X, a.Placement.Z) < 16 then return false end
		end
		for _, e in Overworld.EncounterSpots do
			if worldDist(x, z, e.Placement.X, e.Placement.Z) < 14 then return false end
		end
		for _, sg in allRoads do
			if segDist(sg[1], sg[2], sg[3], sg[4], x, z) < avoidRoad then return false end
		end
		return true
	end
	-- A building stands only on level ground: eight points round its footprint (radius r) stay within 1.2 studs of the centre's height, so its
	-- plinth never hangs off a slope (spec.Flat = r; win-118 village).
	local function flatOk(x: number, z: number, r: number): boolean
		local h0 = Overworld.heightAt(x, z)
		for k = 0, 7 do
			local a = k * math.pi / 4
			if math.abs(Overworld.heightAt(x + math.cos(a) * r, z + math.sin(a) * r) - h0) > 1.2 then return false end
		end
		return true
	end

	for _, spec in expand(def.Hero()) do
		pace()
		local name, piece = spec.Piece, P[spec.Piece]
		assert(piece, "BiomeDressing: unknown piece " .. tostring(spec.Piece) .. " (" .. spec.Id .. ")")
		local x, z, yaw = spec.X, spec.Z, spec.Yaw
		if spec.Edge then
			local path = pathOf(spec.Edge)
			local px, pz, tx, tz = pointAt(path, spec.Arc or spec.Frac * path.Length)
			x, z = px - tz * (spec.Off or 0), pz + tx * (spec.Off or 0)
			yaw = math.deg(math.atan2(tx, tz)) + (spec.YawAdd or 0)
		end
		-- The red-brown trail stake (a 14-stud timber pole) stood in the foreground of Vesperhold view 01; the ridge has its own Part posts.
		if (spec.Clip and not inBox(bounds, x, z)) or (name == "Snow_Trail_Stake" and Overworld.vesperholdWeight(x, z) > 0) or ((spec.Ground or spec.AvoidRoad) and not groundOk(x, z, if spec.Road then 0 else (spec.AvoidRoad or 0)))
			or (spec.Flat and not flatOk(x, z, spec.Flat)) then
			dropped += 1
		else
			local scale = spec.Scale or 1
			local fx, fz = if spec.Foot then spec.Foot[1] else 0, if spec.Foot then spec.Foot[2] else 0
			if piece.Subs[1].Shape == "Steps" and not spec.Y then
				-- a stair climbs toward local -Z and its flat underside sits at the low (+Z) end's ground: face the rising slope, stand on the low end
				local half = 0.5 * piece.Size[3] * scale
				local r0 = math.rad(yaw)
				local sy, cy = math.sin(r0), math.cos(r0)
				if Overworld.heightAt(x + sy * half, z + cy * half) > Overworld.heightAt(x - sy * half, z - cy * half) then yaw += 180 end
				fx, fz = 0, half
				-- the family member whose top tread meets the ground at the high end (-1..+2 studs), else no flight here
				local lowG = Overworld.heightAt(x + math.sin(math.rad(yaw)) * half, z + math.cos(math.rad(yaw)) * half)
				local highG = Overworld.heightAt(x - math.sin(math.rad(yaw)) * half, z - math.cos(math.rad(yaw)) * half)
				local best, bestGap = nil, math.huge
				for _, member in STAIR_FAMILY[name] or { name } do
					local mp = P[member]
					local gap = lowG - mp.Sink * scale + mp.Subs[1].Steps * mp.Subs[1].Rise * scale - highG
					if gap >= -1 and gap <= 2 and math.abs(gap) < bestGap then best, bestGap = member, math.abs(gap) end
				end
				if best then name, piece = best, P[best] else dropped += 1; continue end
			end
			local rad = math.rad(yaw)
			local gx, gz = x + fx * math.cos(rad) + fz * math.sin(rad), z - fx * math.sin(rad) + fz * math.cos(rad)
			local h = { Id = spec.Id, Piece = name, Class = "Hero", Kind = if spec.Interior then "Interior" else "Hero", X = x, Z = z, GX = gx, GZ = gz,
				Y = spec.Y or Overworld.heightAt(gx, gz), Yaw = yaw + (BiomeDressing.ImportYaw[name] or 0), Scale = scale, Sink = spec.Sink or piece.Sink, Landmark = spec.Landmark == true,
				Cell = Slice.cellOf(x, z), Road = spec.Road == true, Shelf = spec.Shelf == true, Cliff = spec.Cliff == true, Masonry = spec.Masonry == true, Hang = spec.Hang == true,
				Fixed = spec.Fixed, Basis = spec.Basis, LiftEnd = spec.LiftEnd, Shelter = spec.Shelter, CaveMouth = spec.CaveMouth, Sign = spec.Sign }
			table.insert(heroes, h)
			table.insert(placements, h)
		end
	end

	-- Interiors (appended after the heroes so a hero list never shifts)
	local extraCircles: { any } = {}
	local interiors: { any } = {}
	for _, spec in (BiomeDressing.Interiors :: any)[id] do
		pace()
		table.insert(interiors, buildInterior(spec, id, placements, extraCircles))
	end

	-- Corridor spine: this region's walkable edges; scatter lives within Half + Fade of it and inside a disc round each key node.
	local C: any = def.Corridor
	local spine = walks(id)
	local x0: number, x1: number, z0: number, z1: number = math.huge, -math.huge, math.huge, -math.huge
	local function grow(x: number, z: number, r: number)
		x0, x1, z0, z1 = math.min(x0, x - r), math.max(x1, x + r), math.min(z0, z - r), math.max(z1, z + r)
	end
	for _, path in spine do
		for _, p in path.Points do grow(p[1], p[2], C.Half + C.Fade) end
	end
	local discs: { any } = {}
	for _, dsc in C.Discs do
		local nx, nz = nodeXZ(dsc.Node)
		table.insert(discs, { X = nx, Z = nz, R = dsc.R })
		grow(nx, nz, dsc.R + C.Fade)
	end
	x0, x1 = math.max(x0, bounds.Center.X - bounds.Size.X / 2), math.min(x1, bounds.Center.X + bounds.Size.X / 2)
	z0, z1 = math.max(z0, bounds.Center.Z - bounds.Size.Z / 2), math.min(z1, bounds.Center.Z + bounds.Size.Z / 2)

	-- Every road (and the straight legs where an edge has none) near the box is kept clear.
	local roadSegs: { any } = {}
	for _, road in Overworld.terrainData().Roads do
		for k = 2, #road.Points do
			local p, q = road.Points[k - 1], road.Points[k]
			if math.max(p[1], q[1]) > x0 - 20 and math.min(p[1], q[1]) < x1 + 20 and math.max(p[2], q[2]) > z0 - 20 and math.min(p[2], q[2]) < z1 + 20 then
				table.insert(roadSegs, { p[1], p[2], q[1], q[2] })
			end
		end
	end
	for _, path in spine do
		if #path.Points == 2 then
			table.insert(roadSegs, { path.Points[1][1], path.Points[1][2], path.Points[2][1], path.Points[2][2] })
		end
	end
	local lanes: { any } = {}
	local laneHero: any = nil
	for _, h in heroes do
		if h.Id == def.Lane.Hero then laneHero = h end
	end
	if def.Lane.Landmark then
		local o = Layout.Landmarks[def.Lane.Landmark].Origin
		laneHero = { X = o.X, Z = o.Z }
	end
	if laneHero then
		local lp = pathOf(def.Lane.Edge)
		for _, p in lp.Points do
			if worldDist(p[1], p[2], laneHero.X, laneHero.Z) <= def.Lane.Reach then
				table.insert(lanes, { p[1], p[2], laneHero.X, laneHero.Z })
			end
		end
	end
	local list = circles(heroes, extraCircles)

	-- Distance to the spine is measured from each 64 stud block's centre first: blocks farther than the reach (+ block half
	-- diagonal) skip the exact test. Both tests go through a grid index of the spine, exact up to that reach, so each query
	-- tests only the segments near it (the full scan cost Snowfields and MountainAscent seconds of planning).
	local spineReach, blockD = C.Half + C.Fade, {}
	local spineDist = BiomeDressing.spineIndex(spine, spineReach + 46)
	local function corridorWeight(x: number, z: number): number
		local bx, bz = math.floor(x / 64), math.floor(z / 64)
		local key = bx * 65536 + bz
		local cd = blockD[key]
		if not cd then
			cd = spineDist((bx + 0.5) * 64, (bz + 0.5) * 64)
			blockD[key] = cd
		end
		local w = 0
		if cd - 46 <= spineReach then
			w = 1 - smooth((spineDist(x, z) - C.Half) / C.Fade)
		end
		for _, dsc in discs do
			w = math.max(w, 1 - smooth((worldDist(x, z, dsc.X, dsc.Z) - dsc.R) / C.Fade))
		end
		return w
	end

	local occ: { [number]: { any } } = {}
	local GRID = 32
	local function occKey(ix: number, iz: number): number
		return ix * 4096 + iz
	end
	local function crowded(x: number, z: number, cls: string, radius: number, trunk: number): boolean
		local reach = math.ceil(40 / GRID)
		local cx, cz = math.floor(x / GRID), math.floor(z / GRID)
		for ix = cx - reach, cx + reach do
			for iz = cz - reach, cz + reach do
				for _, o in occ[occKey(ix, iz)] or {} do
					local dd = worldDist(x, z, o.X, o.Z)
					local need = if cls == "Tree" and o.Class == "Tree" then 0.65 * (radius + o.R) else 0.5 * (trunk + o.T) + 1
					if dd < need then
						return true
					end
				end
			end
		end
		return false
	end

	local byClass: { [string]: number } = {}
	local dens: number = C.Density or 1
	for _, class in BiomeDressing.Classes do
		local rule: any = def.Scatter[class]
		local S = rule.Spacing
		local salt = rule.Salt * 10 + biomeIndex * 1000
		local n = 0
		for gi = math.floor(x0 / S), math.ceil(x1 / S) do
			for gj = math.floor(z0 / S), math.ceil(z1 / S) do
				pace()
				local x = (gi + 0.5 + (rand(gi, gj, salt + 1) - 0.5) * 0.8) * S
				local z = (gj + 0.5 + (rand(gi, gj, salt + 2) - 0.5) * 0.8) * S
				if inBox(bounds, x, z) then
					local wc = corridorWeight(x, z)
					if wc > 0 and rand(gi, gj, salt + 3) < rule.Base * dens * wc and not hostile(x, z, class, list, roadSegs, lanes, rule.Tall == true, def.Lane.HalfWidth) then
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
							factor *= BiomeDressing.altFactor(rule.Alt, h)
							-- region blend: density follows this region's environment weight across the border band
							factor *= Overworld.blendAt(x, z)[id] or 0
							if rand(gi, gj, salt + 3) < rule.Base * dens * wc * math.clamp(factor, 0, 1.6) then
								local list2 = if rule.ByMaterial and rule.ByMaterial[mat] then rule.ByMaterial[mat] else rule.Pieces
								local total = 0
								for _, entry in list2 do total += entry[2] end
								local pick, cum, r4 = list2[1][1], 0, rand(gi, gj, salt + 4) * total
								for _, entry in list2 do
									cum += entry[2]
									pick = entry[1]
									if r4 <= cum then break end
								end
								local piece = P[pick]
								assert(piece, "BiomeDressing: scatter piece missing " .. pick)
								local scale = rule.Scale[1] + (rule.Scale[2] - rule.Scale[1]) * rand(gi, gj, salt + 5)
								local radius, trunk = piece.Radius * scale, piece.Trunk * scale
								if not massHostile(piece, radius, x, z, list, roadSegs) and (class == "Grass" or not crowded(x, z, class, radius, trunk)) then
									n += 1
									local yaw = rand(gi, gj, salt + 6) * 360 + (BiomeDressing.ImportYaw[pick] or 0)
									table.insert(placements, { Id = string.format("%s_%04d", class, n), Piece = pick, Class = class, Kind = "Scatter", X = x, Z = z, GX = x, GZ = z, Y = h,
										Yaw = yaw, Scale = scale, Sink = piece.Sink, Landmark = false, Cell = Slice.cellOf(x, z),
										Basis = if BiomeDressing.Conform[pick] then BiomeDressing.conformBasis(sx, sz, yaw) else nil })
									if class ~= "Grass" then
										local key = occKey(math.floor(x / GRID), math.floor(z / GRID))
										occ[key] = occ[key] or {}
										table.insert(occ[key], { X = x, Z = z, R = radius, T = trunk, Class = class })
									end
								end
							end
						end
					end
				end
			end
		end
		byClass[class] = n
	end

	-- Totals and per-cell lists (a cell needs its own tile and every tile a hero footprint reaches)
	local counts: { [string]: number } = {}
	local cells: { [string]: any } = {}
	local meshParts: number, placeholderParts: number, tris: number, trisLod: number = 0, 0, 0, 0
	local function cellFor(key: string): any
		local c = cells[key]
		if not c then
			c = { Placements = {}, Needs = { [key] = true } }
			cells[key] = c
		end
		return c
	end
	for _, pl in placements do
		local piece = P[pl.Piece]
		counts[pl.Piece] = (counts[pl.Piece] or 0) + 1
		meshParts += piece.MeshParts
		placeholderParts += piece.PlaceholderParts
		tris += piece.Tris
		trisLod += piece.TrisLod
		local c = cellFor(pl.Cell)
		table.insert(c.Placements, pl)
		if pl.Kind ~= "Scatter" then
			local r = piece.Radius * pl.Scale
			for _, dx in { -r, 0, r } do
				for _, dz in { -r, 0, r } do
					c.Needs[Slice.cellOf(pl.X + dx, pl.Z + dz)] = true
				end
			end
		end
	end
	local result = { Biome = id, Placements = placements, Heroes = heroes, Interiors = interiors, Counts = counts, ByClass = byClass, Cells = cells, MeshParts = meshParts,
		PlaceholderParts = placeholderParts, Tris = tris, TrisLod = trisLod, Bounds = { X0 = x0, X1 = x1, Z0 = z0, Z1 = z1 }, Lanes = lanes, RoadSegments = roadSegs, Dropped = dropped,
		Circles = list }
	builtCache[id] = result
	return result
end

-- Kit slots used by a biome (hero, scatter and interior placements), by piece name: { [name] = count }.
function BiomeDressing.slotsOf(id: string): { [string]: number }
	return BiomeDressing.build(id).Counts
end

-------------------------------------------------------------------------------------------------
-- Planner (open-world D4). Additive to build(): scale tiers, placeholder silhouettes (bbox + rough primitives, held as data so a mesh
-- swap changes data only), the per-region part budget, distance thinning, noise-mask clustering and a composed set piece per site.
-- plan() is what BiomeDressingService raises. Pure and deterministic: same seed and terrain, same list.
-------------------------------------------------------------------------------------------------

-- Placeholder parts one region may hold at once (silhouette primitives; set pieces included). plan() trims scatter to it (grass first)
-- and BiomeDressingService refuses any part past it. Raise only with a Studio profile behind it.
BiomeDressing.PartBudget = 1500

-- Scale tiers by the piece's longest side: three scales in every view (landmark and tree masses, mid structures and rocks, ground cover).
BiomeDressing.TierMin = { Large = 24, Medium = 9 }
-- Studs beyond which a tier is not built, and the distance from which its scatter thins linearly to nothing at Reach.
BiomeDressing.Reach = { Large = 900, Medium = 420, Small = 170 }
BiomeDressing.ThinFrom = { Large = 450, Medium = 170, Small = 60 }
-- Value-noise clustering per scatter class: { cell size studs, threshold, salt }. A spot survives with smooth((mask - threshold) / 0.2).
BiomeDressing.Cluster = { Rock = { 130, 0.42, 301 }, Tree = { 170, 0.40, 302 }, Shrub = { 90, 0.44, 303 }, Fern = { 70, 0.46, 304 }, Grass = { 55, 0.42, 305 } }
-- Which Keep column a set-piece tier borrows.
local TIER_KEEP: { [string]: string } = { Large = "Tree", Medium = "Rock", Small = "Fern" }

-- Silhouette templates { Shape, cx, cz, y0, y1, w, d, role }: centre (fractions of the footprint), height span and size (fractions of the box).
-- Shapes: Block, Cylinder (upright), Wedge. role picks the sub-mesh whose material, colour and collision the primitive borrows.
local SIL: { [string]: { { any } } } = {
	Tree = { { "Cylinder", 0, 0, 0, 0.62, 0.1, 0.1, "trunk" }, { "Cylinder", 0, 0, 0.36, 1, 0.8, 0.8, "leaf" } },
	Conifer = { { "Cylinder", 0, 0, 0, 0.5, 0.09, 0.09, "trunk" }, { "Cylinder", 0, 0, 0.12, 0.45, 0.85, 0.85, "leaf" }, { "Cylinder", 0, 0, 0.4, 0.72, 0.6, 0.6, "leaf" },
		{ "Cylinder", 0, 0, 0.68, 1, 0.32, 0.32, "leaf" } },
	Rock = { { "Block", 0, 0, 0, 0.65, 1, 1, "body" }, { "Block", 0.05, 0, 0.65, 1, 0.6, 0.7, "body" } },
	Tower = { { "Block", 0, 0, 0, 0.5, 1, 1, "body" }, { "Block", 0, 0, 0.5, 0.85, 0.7, 0.7, "body" }, { "Block", 0, 0, 0.85, 1, 0.5, 0.5, "top" } },
	Column = { { "Block", 0, 0, 0, 1, 1, 1, "body" } },
	Wall = { { "Block", 0, 0, 0, 1, 1, 1, "body" } },
	Slab = { { "Block", 0, 0, 0, 1, 1, 1, "body" } },
	Plant = { { "Cylinder", 0, 0, 0, 1, 1, 1, "leaf" } },
	Snag = { { "Cylinder", 0, 0, 0, 1, 0.8, 0.8, "trunk" } },
	Ramp = { { "Wedge", 0, 0, 0, 1, 1, 1, "body" } },
	Tuft = { { "Block", 0, 0, 0, 1, 1, 0.45, "leaf" } },
	Hall = { { "Block", 0, 0, 0, 0.62, 1, 1, "body" }, { "Wedge", 0, 0, 0.62, 1, 1, 1, "top" } },
	Arch = { { "Block", -0.4, 0, 0, 0.8, 0.2, 1, "body" }, { "Block", 0.4, 0, 0, 0.8, 0.2, 1, "body" }, { "Block", 0, 0, 0.8, 1, 1, 1, "body" } },
	ObservatoryPier = { { "Wedge", 0, 0, 0, 0.03, 1, 1, "Snow" }, { "Block", 0, 0, 0, 1, 15 / 36.8, 15 / 35.49, "Stone" } },
	ObservatoryPierSnapped = { { "Wedge", 0, 0, 0, 0.03, 1, 1, "Snow" }, { "Block", 0, 0, 0, 1, 15 / 43.62, 15 / 42.65, "Stone" } },
	ObservatoryRib = { { "Block", -0.41, 0, 0, 0.40, 0.18, 0.45, "body" }, { "Block", -0.245, 0, 0.29, 0.65, 0.25, 0.45, "body" },
		{ "Block", -0.005, 0, 0.55, 0.84, 0.35, 0.45, "body" }, { "Block", 0.305, 0, 0.74, 1, 0.39, 0.9, "body" } },
	Arcade = { { "Block", -0.4, 0, 0, 0.8, 0.1, 1, "body" }, { "Block", 0, 0, 0, 0.8, 0.1, 1, "body" }, { "Block", 0.4, 0, 0, 0.8, 0.1, 1, "body" },
		{ "Block", 0, 0, 0.8, 1, 1, 1, "body" } },
}
BiomeDressing.Silhouettes = SIL

-- Archetype by name; first match wins. Steps are detected from the sub-mesh shape. Default: Hall for a structure, Rock otherwise.
local ARCH_EXACT: { [string]: string } = { Basin_Statue_Hand = "Rock", Basin_Statue_Head = "Rock", Basin_Gate_Statue = "Tower", Ravine_Aqueduct_Arch = "Arcade",
	Cave_Rib_Arch = "Arch", Cave_Mouth_Arch = "Arch", Cave_Roof_Slab = "Slab", Cave_Brazier = "Column", Basin_Caravan_Wreck = "Slab", Ravine_Grotto_Landing = "Slab" }
local ARCH_WORDS: { { string } } = { { "Pine", "Conifer" }, { "Tree", "Tree" }, { "Acacia", "Tree" }, { "Gate", "Arch" }, { "Beacon", "Tower" }, { "Stack", "Tower" },
	{ "Spire", "Tower" }, { "Obelisk", "Column" }, { "Pylon", "Column" }, { "Pillar", "Column" }, { "Post", "Column" }, { "Stake", "Column" }, { "Marker", "Column" },
	{ "Wall", "Wall" }, { "Parapet", "Wall" }, { "Windbreak", "Wall" }, { "Scree", "Slab" }, { "Boulder", "Rock" }, { "Crag", "Rock" }, { "Drift", "Rock" },
	{ "Cairn", "Rock" }, { "Heap", "Rock" }, { "Cluster", "Rock" }, { "Shrub", "Plant" }, { "Scrub", "Plant" }, { "Fern", "Plant" }, { "Tussock", "Plant" },
	{ "Agave", "Plant" }, { "Clump", "Tuft" }, { "Tuft", "Tuft" } }

local function pickSub(subs: { any }, role: string): number
	local function find(pred: (any) -> boolean): number?
		for i, sb in subs do
			if pred(sb) then return i end
		end
		return nil
	end
	if role == "body" then
		return find(function(sb: any): boolean return sb.Collide end) or 1
	elseif role == "top" then
		return find(function(sb: any): boolean return sb.Name:find("Roof") ~= nil or sb.Name:find("Head") ~= nil or sb.Name:find("Fire") ~= nil or sb.Name:find("Crown") ~= nil end) or #subs
	elseif role == "trunk" then
		return find(function(sb: any): boolean return sb.Name == "Bark" or sb.Name == "Trunk" end) or 1
	elseif role ~= "leaf" then
		return find(function(sb: any): boolean return sb.Name == role end) or 1
	end
	-- leaf: the main foliage sub, never the LOD detail one
	-- (palms: Fronds, never the Dates or the Trunk)
	return find(function(sb: any): boolean return not sb.Lod and sb.Name ~= "Bark" and sb.Name ~= "Stems" and sb.Name ~= "Trunk" and sb.Name ~= "Dates" end) or #subs
end

for name, p in P do
	local arch = ARCH_EXACT[name] or p.ArchHint
	if not arch then
		for _, sb in p.Subs do
			if sb.Shape == "Steps" then arch = "Steps" end
		end
	end
	if not arch then
		for _, w in ARCH_WORDS do
			if name:find(w[1], 1, true) then
				arch = w[2]
				break
			end
		end
	end
	p.Arch = arch or (if p.Structure then "Hall" else "Rock")
	local parts: { any } = {}
	if p.Arch == "Steps" then
		p.Parts = p.Subs[1].Steps
	else
		for _, t in SIL[p.Arch] do
			table.insert(parts, { Shape = t[1], Cx = t[2], Cz = t[3], Y0 = t[4], Y1 = t[5], W = t[6], D = t[7], Sub = pickSub(p.Subs, t[8]) })
		end
		p.Parts = #parts
	end
	p.Sil = parts
	local longest = math.max(p.Size[1], p.Size[2], p.Size[3])
	p.Tier = if longest >= BiomeDressing.TierMin.Large then "Large" elseif longest >= BiomeDressing.TierMin.Medium then "Medium" else "Small"
end

-- Registered-asset fits (piece -> a mesh already uploaded in one of assets/*_UPLOADED.json). The service clones ServerStorage/<Path>, keeps
-- the named MeshPart and scales it into the piece box (SliceDressingService's assetPiece). Ids are copied from the registries, never invented.
local PH5 = "assets/PHASE5_UPLOADED.json"
local STONE_FIT = { Registry = PH5, Id = 106842288070597, Path = "AsuraAssets/AsuraStone", Part = "Plane.001" }
local PILLAR_FIT = { Registry = PH5, Id = 83165492087847, Path = "AsuraAssets/AsuraRuinPillar", Part = "geom-PillarSegmentOne200" }
BiomeDressing.Assets = {
	Amber_Boulder_A = STONE_FIT, Amber_Boulder_B = STONE_FIT, Amber_Boulder_C = STONE_FIT,
	Tide_Boulder_A = STONE_FIT, Tide_Boulder_B = STONE_FIT, Tide_Boulder_C = STONE_FIT,
	Snow_Ruin_Pillar = PILLAR_FIT, Basin_Obelisk = PILLAR_FIT,
	Cave_Brazier = { Registry = PH5, Id = 108335955316266, Path = "AsuraAssets/AsuraFirePit", Part = "texturedMesh.002" },
	Cave_Mouth_Arch = { Registry = PH5, Id = 103358279439886, Path = "AsuraAssets/AsuraRuinArch", Part = "geom-RuinArchOne200" },
} :: { [string]: any }
for name in BiomeDressing.Assets do
	assert(P[name], "BiomeDressing.Assets: unknown piece " .. name)
end
-- Generated from assets/BIOME_KIT_UPLOADED.json once a biome kit is uploaded (same shape as SliceDressing.Registry: [piece][piece__Sub] = { MeshId, ... }).
BiomeDressing.Registry = {} :: any
-- The uploaded kits reach runtime as generated modules next to this file (the "pieces" table of assets/<KIT>_KIT_UPLOADED.json, same shape as
-- SliceKitRegistry; tools/assets/kit_registry.py). Absent module = pieces stay assets or silhouettes. A hero slot looks up its hero's key; the hero
-- pack (HeroKitRegistry) is read first so a kit row of the same name wins, and the service falls back to it for a slot whose refined hero is absent.
if hasScript then
	for _, moduleName in { "HeroKitRegistry", "AmberfallKitRegistry", "SaltreachKitRegistry", "FrostmereKitRegistry", "AshenKitRegistry", "RoutesKitRegistry", "PrecinctsKitRegistry" } do
		local ok, reg = pcall(function() return require((script :: any).Parent[moduleName]) end)
		if ok and type(reg) == "table" then
			for piece, subs in reg do
				BiomeDressing.Registry[piece] = subs
			end
		end
	end
end

-- Set-piece kits per biome: the pieces a site's composed set draws from, by tier (every name must exist and carry that tier).
BiomeDressing.SetKits = {
	-- Amberfall and Saltreach: the uploaded kits' built pieces (a site's picks walk the list in order, site by site, so a small biome still shows most of them).
	GoldenRavine = { Large = { "Amber_Aqueduct_Span_Ruined", "Amber_Aqueduct_Abutment", "Amber_Footbridge_Rope", "Amber_Stair_Run", "Amber_Cliff_Corner", "Amber_Cliff_Wall_B" },
		Medium = { "Amber_Retaining_Wall_A", "Amber_Shrine", "Amber_Lantern_Stone", "Amber_Lantern_Hanging", "Amber_Rope_Rail", "Amber_Cart", "Amber_Crate_Stack" },
		Small = { "Ravine_Cairn", "Amber_Grass_Pale", "Amber_Grass_Dry", "Amber_Grass_Seed" } },
	AridBasin = { Large = { "Gate_Arch", "Salt_Pan_Channel", "Boat_Hull_A", "Gate_Pier", "Salt_Pan_Frame" },
		Medium = { "Boardwalk_Straight", "Fisher_Hut_A", "Pier_Section", "Net_Rack", "Fisher_Hut_B", "Boat_Hull_B", "Pier_End", "Boardwalk_Steps", "Stone_Lantern_Salt" },
		Small = { "Salt_Cairn", "Dune_Scrub_A", "Dune_Scrub_B", "Salt_Grass_Tuft" } },
	-- Frostmere and Ashen: the same walk over the kits' built pieces (lane K).
	Snowfields = { Large = { "Frost_Dock_Section", "Frost_Prayer_Flags", "Frost_Stair_Run", "Frost_Retaining_Wall", "Frost_Cliff_Wall_B" },
		Medium = { "Frost_Fishing_Hut", "Frost_Cairn", "Frost_Brazier", "Frost_Lantern", "Frost_Sled", "Frost_Ice_Shards_A" },
		Small = { "Frost_Shrub_Small", "Frost_Grass_Tuft_A_One", "Frost_Grass_Tuft_B_One" } },
	MountainAscent = { Large = { "Ash_Rest_Pavilion", "Ash_Gate_Broken", "Ash_Stair_Run_Turn", "Ash_Prayer_Flags", "Ash_Stair_Run_Long" },
		Medium = { "Ash_Shrine_Pilgrim", "Ash_Retaining_Wall_A", "Ash_Retaining_Wall_B", "Ash_Lantern_Stone", "Ash_Stair_Run_Straight", "Ash_Snag_Fallen" },
		Small = { "Ash_Lichen_A", "Ash_Tussock_A", "Ash_Tussock_B", "Ash_Shrub_Small", "Ash_Lichen_B" } },
}

local function strHash(s: string): number
	local h = 2166136261
	for i = 1, #s do
		h = mul32(bit32.bxor(h, string.byte(s, i)), 16777619)
	end
	return h
end
BiomeDressing.strHash = strHash

-- Smooth value noise 0..1 on a lattice of `scale` studs.
local function vnoise(x: number, z: number, scale: number, salt: number): number
	local gx, gz = x / scale, z / scale
	local ix, iz = math.floor(gx), math.floor(gz)
	local fx, fz = smooth(gx - ix), smooth(gz - iz)
	local a, b = rand(ix, iz, salt), rand(ix + 1, iz, salt)
	local c, d = rand(ix, iz + 1, salt), rand(ix + 1, iz + 1, salt)
	local top = a + (b - a) * fx
	return top + ((c + (d - c) * fx) - top) * fz
end

-- Cluster mask 0..1 for a scatter class (two octaves): high where the class gathers, low where it thins out.
function BiomeDressing.mask(class: string, x: number, z: number): number
	local c = (BiomeDressing.Cluster :: any)[class]
	return 0.65 * vnoise(x, z, c[1], c[3]) + 0.35 * vnoise(x, z, c[1] * 0.4, c[3] + 17)
end

-- Distance thinning: is this placement built when the nearest viewer is d studs away? Scatter keeps a falling share (its own stable Rank
-- decides which survive, so the same ones stay as you walk); structures, set pieces and interiors have Rank 0 and keep until Reach.
function BiomeDressing.visibleAt(pl: any, d: number): boolean
	if pl.Landmark then
		return true
	end
	local reach, from = BiomeDressing.Reach[pl.Tier], BiomeDressing.ThinFrom[pl.Tier]
	if d >= reach then
		return false
	end
	local share = if d <= from then 1 else 1 - (d - from) / (reach - from)
	return pl.Rank < share
end

-- Every site that gets a composed set piece: each surface route-graph node of the region (altars, subareas, junctions), each landmark and
-- each visible surface point of interest that is not already a structure of its own (caves, lifts, bridges, gates, encounters, hidden caches).
local SITE_KINDS: { [string]: boolean } = { Ruin = true, Lake = true, Pass = true, Canyon = true, Gallery = true, Temple = true, Stair = true, Hut = true }
-- Route nodes inside a court's own composed space get no ruin set: the ossuary court's gate terrace and forecourt altar take the
-- waystone, the arch and the altar of the route study (outputs/research/wayfinding-pbz/ROUTE_STUDY.md 7.1).
BiomeDressing.CourtOwned = table.freeze({ S1_GateTerrace = true, Altar_OssuaryForecourt = true })

function BiomeDressing.sites(id: string): { any }
	local out: { any } = {}
	local under = Overworld.TerrainDef.Underground
	local function overSpan(x: number, z: number): boolean -- a node over the chasm is mid-span: the span's own pylons and posts are its composed set
		local _, _, _, chasmW = Overworld.sampleAt(x, z)
		return chasmW >= 0.05
	end
	-- The Storm Trail's landings are narrow cliff shelves and its crown gate opens onto the Wyrm's court floor: no set piece fits there.
	local shelf: { [string]: boolean } = { M6_CrownGate = true }
	for nid in BiomeDressing.CourtOwned do shelf[nid] = true end
	for _, l in Overworld.TerrainDef.WyrmApex.Landings do shelf[l.Node] = true end
	for nid, nd in Overworld.Nodes do -- altars, subareas and junctions of the route graph (the barrier node is the lead's gate, left alone)
		if nd.Region == id and nd.Kind ~= "barrier" and not under[nid] and not shelf[nid] and not overSpan(nd.Position.X, nd.Position.Z) then
			table.insert(out, { Id = nid, Kind = if nd.Kind == "altar" then "Altar" else "Node", X = nd.Position.X, Z = nd.Position.Z })
		end
	end
	for lid, lm in Overworld.Landmarks do
		if lm.Region == id and not lm.Kit then -- a Kit entry's footprint belongs to its LandmarkLayout kit
			table.insert(out, { Id = "Landmark_" .. lid, Kind = "Landmark", X = lm.Position.X, Z = lm.Position.Z })
		end
	end
	for _, p in Overworld.POIs do
		if p.Region == id and p.Level == "Surface" and not p.Hidden and SITE_KINDS[p.Kind] then
			table.insert(out, { Id = "Poi_" .. p.Id, Kind = p.Kind, X = p.Position.X, Z = p.Position.Z })
		end
	end
	table.sort(out, function(a: any, b: any): boolean return a.Id < b.Id end)
	return out
end

local planCache: { [string]: any } = {}

-- Region plan: { Biome, Placements, Sites, Cells, Parts, Budget, Trimmed, ByTier, ByKind, ... }. Every placement carries Tier, Parts and Rank.
-- Scatter outside the biome's noise clusters is dropped, nothing but a hero stands on an arena pad, set pieces are composed per site, and
-- scatter is trimmed (grass, ferns, shrubs, rocks, trees in that order, highest Rank first) until Parts <= PartBudget.
function BiomeDressing.plan(id: string, fresh: boolean?, tick: (() -> ())?): any
	if fresh then
		planCache[id] = nil
	end
	if planCache[id] then
		return planCache[id]
	end
	local pace: () -> () = tick or function() end
	local R = BiomeDressing.build(id, false, tick)
	local def: any = (BiomeDressing.Defs :: any)[id]
	local bounds = Overworld.Regions[id].Bounds
	local biomeIndex = table.find(BiomeDressing.Order, id) :: number
	local kit: any = (BiomeDressing.SetKits :: any)[id]

	-- Arena pads: the reserved boss arenas and the summit barrier arena (plus rings, already in R.Circles).
	local arenas: { any } = {}
	local function arena(a: any)
		table.insert(arenas, { X0 = a.Center.X - a.Size.X / 2, X1 = a.Center.X + a.Size.X / 2, Z0 = a.Center.Z - a.Size.Z / 2, Z1 = a.Center.Z + a.Size.Z / 2 })
	end
	for _, ra in Overworld.ReservedArenas do arena(ra.Arena) end
	arena(Overworld.Barrier.Arena)
	-- Courts (expansion M4-01): the outer walls, forecourt and way stay clear too, out to 16 past each terrace pad.
	for _, court in Overworld.Courts or {} do
		for _, p in court.Pads do
			table.insert(arenas, { X0 = p.X - p.HX - 16, X1 = p.X + p.HX + 16, Z0 = p.Z - p.HZ - 16, Z1 = p.Z + p.HZ + 16 })
		end
	end
	local function inArena(x: number, z: number): boolean
		for _, a in arenas do
			if x >= a.X0 and x <= a.X1 and z >= a.Z0 and z <= a.Z1 then return true end
		end
		return false
	end

	local out: { any } = {}
	local masked, arenaDropped = 0, 0
	for _, pl in R.Placements do
		pace()
		local piece = P[pl.Piece]
		local rank = if pl.Kind == "Scatter" then rand(strHash(pl.Id), biomeIndex, 991) else 0
		local keep = true
		if pl.Kind == "Scatter" then
			if inArena(pl.X, pl.Z) then
				keep, arenaDropped = false, arenaDropped + 1
			else
				local c = (BiomeDressing.Cluster :: any)[pl.Class]
				local k = smooth((BiomeDressing.mask(pl.Class, pl.X, pl.Z) - c[2]) / 0.2)
				if rand(strHash(pl.Id), biomeIndex, 41) >= math.max(k, 0.05) then
					keep, masked = false, masked + 1
				end
			end
		end
		if keep then
			local planned = with(pl, { Tier = piece.Tier, Parts = piece.Parts, Rank = rank })
			local offset = OBS_SILHOUETTE_X[pl.Piece]
			if offset then
				-- The slot is the model's origin; the builder seats the bounding-box foot centre, which the import put on local -X.
				local yaw = math.rad(pl.Yaw)
				planned.X = pl.X - offset * math.cos(yaw)
				planned.Z = pl.Z + offset * math.sin(yaw)
				planned.Cell = Slice.cellOf(planned.X, planned.Z)
			elseif pl.Piece == OSS_TOWER then
				-- The builder places meshes and silhouettes at the bounding-box foot centre.
				local yaw = math.rad(pl.Yaw)
				local cx, cz = -(-88.34 + 86.83) / 2, -(-134.37 + OSS_TOWER_FRONT) / 2 -- glTF bbox centre, negated by the import
				planned.X = pl.X + cx * math.cos(yaw) + cz * math.sin(yaw)
				planned.Z = pl.Z - cx * math.sin(yaw) + cz * math.cos(yaw)
				planned.Sink = pl.Sink + 3
				planned.Cell = Slice.cellOf(planned.X, planned.Z)
			end
			table.insert(out, planned)
		end
	end

	-- Set pieces
	local setPlaced: { any } = {}
	local nearCircles: { any }, nearRoads: { any } = {}, {} -- the exclusions within search reach of the site being composed
	local function okSpot(x: number, z: number, piece: any, scale: number): boolean
		if not inBox(bounds, x, z) or inArena(x, z) then
			return false
		end
		if hostile(x, z, TIER_KEEP[piece.Tier], nearCircles, nearRoads, R.Lanes, piece.Tier == "Large", def.Lane.HalfWidth) or massHostile(piece, piece.Radius * scale, x, z, nearCircles, nearRoads) then
			return false
		end
		local h, roadW, channelW, chasmW = Overworld.sampleAt(x, z)
		if roadW >= 0.5 or channelW >= 0.05 or chasmW >= 0.01 or h <= 3 then
			return false
		end
		local sx, sz = (Overworld.heightAt(x + 4, z) - h) / 4, (Overworld.heightAt(x, z + 4) - h) / 4
		if math.sqrt(sx * sx + sz * sz) >= (if piece.Tier == "Small" then 0.75 else 0.55) then
			return false
		end
		local rr = piece.Radius * scale
		for _, o in setPlaced do
			if worldDist(x, z, o.X, o.Z) < 0.5 * (rr + o.R) + 2 then
				return false
			end
		end
		return true
	end
	local function findSpot(site: any, piece: any, scale: number, base: number, r0: number): (number?, number?)
		local rad = r0
		while rad <= 130 do
			pace()
			for step = 0, 9 do
				for _, sgn in { 1, -1 } do
					if step > 0 or sgn == 1 then
						local a = math.rad(base + sgn * step * 20)
						local x, z = site.X + math.cos(a) * rad, site.Z + math.sin(a) * rad
						if okSpot(x, z, piece, scale) then
							return x, z
						end
					end
				end
			end
			rad += 8
		end
		return nil, nil
	end

	local sites = BiomeDressing.sites(id)
	local siteRecs: { any } = {}
	local sets: { any } = {}
	local seq: { [string]: number } = { Large = 0, Medium = 0, Small = 0 } -- picks walk the kit list in order (deterministic, covers the kit)
	for _, site in sites do
		local sh = strHash(site.Id)
		local theta0 = rand(sh, 1, 77) * 360
		local isAltar = site.Kind == "Altar"
		nearCircles, nearRoads = {}, {}
		for _, c in R.Circles do
			local reach = 0
			for _, v in c.Keep do reach = math.max(reach, v) end
			if worldDist(site.X, site.Z, c.X, c.Z) <= 130 + 45 + reach then table.insert(nearCircles, c) end
		end
		for _, sg in R.RoadSegments do
			if segDist(sg[1], sg[2], sg[3], sg[4], site.X, site.Z) <= 130 + 45 + 14 then table.insert(nearRoads, sg) end
		end
		local rec: any = { Id = site.Id, Kind = site.Kind, X = site.X, Z = site.Z, Pieces = {}, Tiers = { Large = 0, Medium = 0, Small = 0 } }
		local n = 0
		for _, group in { { "Large", 1, 0 }, { "Medium", if isAltar then 3 else 2, 110 }, { "Small", if isAltar then 5 else 4, 40 } } do
			local tier, count, offset = group[1] :: string, group[2] :: number, group[3] :: number
			local list: { string } = kit[tier]
			for k = 1, count do
				n += 1
				local pick = list[1 + seq[tier] % #list]
					seq[tier] += 1
				local piece = P[pick]
				local scale = 0.9 + 0.3 * rand(sh, n, 92)
				local r0 = (if isAltar then 30 else 14) + piece.Radius * scale * 0.6
				local x, z = findSpot(site, piece, scale, theta0 + offset + (k - 1) * (360 / count), r0)
				if x and z then
					local yaw = math.deg(math.atan2(site.X - x, site.Z - z)) + (rand(sh, n, 93) - 0.5) * 50
					local pl = { Id = string.format("Set_%s_%d", site.Id, n), Piece = pick, Class = "Set", Kind = "Set", Site = site.Id, SiteKind = site.Kind, SiteReady = if isAltar then site.Id else nil,
						X = x, Z = z, GX = x, GZ = z, Y = Overworld.heightAt(x, z), Yaw = yaw + (BiomeDressing.ImportYaw[pick] or 0), Scale = scale, Sink = piece.Sink, Landmark = false,
						Cell = Slice.cellOf(x, z), Tier = piece.Tier, Parts = piece.Parts, Rank = 0 }
					table.insert(setPlaced, { X = x, Z = z, R = piece.Radius * scale })
					table.insert(out, pl)
					table.insert(sets, pl)
					table.insert(rec.Pieces, pl.Id)
					rec.Tiers[tier] += 1
				end
			end
		end
		table.insert(siteRecs, rec)
	end

	-- Scatter that overlaps a set piece makes way for it.
	local overlapped = 0
	local kept: { any } = {}
	for _, pl in out do
		local clash = false
		if pl.Kind == "Scatter" then
			local rp = P[pl.Piece].Radius * pl.Scale
			for _, o in setPlaced do
				if math.abs(pl.X - o.X) < 60 and math.abs(pl.Z - o.Z) < 60 and worldDist(pl.X, pl.Z, o.X, o.Z) < 0.5 * (rp + o.R) + 1 then
					clash = true
					break
				end
			end
		end
		if clash then overlapped += 1 else table.insert(kept, pl) end
	end
	out = kept

	-- Budget: structures, interiors and set pieces stay; scatter is trimmed to fit.
	local parts, fixed = 0, 0
	for _, pl in out do
		parts += pl.Parts
		if pl.Kind ~= "Scatter" then fixed += pl.Parts end
	end
	assert(fixed <= BiomeDressing.PartBudget, string.format("BiomeDressing %s: fixed placements (%d parts) exceed PartBudget %d", id, fixed, BiomeDressing.PartBudget))
	local trimmed = 0
	if parts > BiomeDressing.PartBudget then
		local DROP: { [string]: number } = { Grass = 1, Fern = 2, Shrub = 3, Rock = 4, Tree = 5 }
		local cand: { any } = {}
		for _, pl in out do
			if pl.Kind == "Scatter" then table.insert(cand, pl) end
		end
		table.sort(cand, function(a: any, b: any): boolean
			if DROP[a.Class] ~= DROP[b.Class] then return DROP[a.Class] < DROP[b.Class] end
			if a.Rank ~= b.Rank then return a.Rank > b.Rank end
			return a.Id < b.Id
		end)
		local gone: { [any]: boolean } = {}
		for _, pl in cand do
			if parts <= BiomeDressing.PartBudget then break end
			gone[pl] = true
			parts -= pl.Parts
			trimmed += 1
		end
		local fit: { any } = {}
		for _, pl in out do
			if not gone[pl] then table.insert(fit, pl) end
		end
		out = fit
	end

	-- Totals and per-cell lists (as build(): a cell needs its own tile and every tile a structure footprint reaches)
	local cells: { [string]: any } = {}
	local byTier: { [string]: number } = { Large = 0, Medium = 0, Small = 0 }
	local byKind: { [string]: number } = {}
	for _, pl in out do
		byTier[pl.Tier] += 1
		byKind[pl.Kind] = (byKind[pl.Kind] or 0) + 1
		local c = cells[pl.Cell]
		if not c then
			c = { Placements = {}, Needs = { [pl.Cell] = true } }
			cells[pl.Cell] = c
		end
		table.insert(c.Placements, pl)
		if pl.Kind ~= "Scatter" then
			local r = P[pl.Piece].Radius * pl.Scale
			for _, dx in { -r, 0, r } do
				for _, dz in { -r, 0, r } do
					c.Needs[Slice.cellOf(pl.X + dx, pl.Z + dz)] = true
				end
			end
		end
	end
	local plan = { Biome = id, Placements = out, Sets = sets, Sites = siteRecs, Cells = cells, Parts = parts, Budget = BiomeDressing.PartBudget, Trimmed = trimmed, Masked = masked,
		ArenaDropped = arenaDropped, Overlapped = overlapped, ByTier = byTier, ByKind = byKind, Bounds = R.Bounds, Lanes = R.Lanes, Build = R }
	planCache[id] = plan
	return plan
end

return BiomeDressing

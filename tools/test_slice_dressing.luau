--!nonstrict
-- Slice dressing (open-world issue 12): Gateway Glade -> Bell Terrace placement data, builder and placeholder service.
-- Run from the project root:
--   work/bin/luau/luau.exe tools/test_slice_dressing.luau            (data and builder checks; plain Luau)
--   python3 tools/lune_compat.py tools/test_slice_dressing.luau       (adds the SliceDressingService checks on the Instance shim)
-- Checks: kit data matches manifest.json numbers, placements sit on the surface (+-0.5), none lies in an exclusion (re-derived
-- here from Overworld, not from the builder), same list on a fresh rebuild, counts per piece, part / triangle budget, cells,
-- review captures, and the service (cell models Atomic, landmarks Persistent, readiness gating, nearest-first, collision only
-- on structures, anchored, nothing built over unwritten tiles).
local O = require("../src/shared/Overworld")
local World = require("../src/shared/WorldDefinitions")
local S = require("../src/shared/SliceDressing")

local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function dist(x0, z0, x1, z1) return math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2) end
local function near(a, b, eps) return math.abs(a - b) <= (eps or 1e-6) end

-- 1. Kit data against assets/source/overworld/slice/manifest.json (Blender XYZ, Z up -> { X, Y up, Z }; tris_total).
local MANIFEST = {
	Bell_Stair_Segment = { 12.4, 20.2, 11.0, 2200 }, Bell_Lantern_Post = { 4.1, 4.1, 10.6, 524 }, Bell_Timber_Gate = { 19.0, 3.2, 17.6, 624 },
	Bell_Terrace_Wall = { 16.0, 3.6, 9.0, 1540 }, Bell_Tower_Broken = { 29.0, 29.0, 29.6, 2364 }, Bell_Terrace_Pavilion = { 66.7, 67.3, 89.2, 11664 },
	Canopy_Tree_A = { 39.7, 41.1, 44.2, 14742 }, Canopy_Tree_B = { 31.8, 30.8, 58.6, 19660 }, Understory_Shrub = { 9.3, 7.7, 7.4, 5760 },
	Understory_Shrub_Small = { 4.1, 4.6, 3.5, 3236 }, Fern_Clump = { 8.5, 8.2, 3.2, 2016 }, Grass_Clump = { 4.1, 3.5, 3.4, 220 },
	Boulder_Granite_A = { 17.2, 10.5, 7.8, 8000 }, Boulder_Granite_B = { 12.3, 7.6, 10.6, 7680 }, Boulder_Granite_C = { 24.4, 11.1, 4.1, 6720 },
	Stepping_Stones = { 15.8, 21.9, 2.2, 6720 },
}
local pieceCount = 0
for _, p in S.Pieces do pieceCount += if p.Far or p.Giant then 0 else 1 end -- the _Far specs (lane D6/D7, bellwood_far manifest) are not near-kit pieces
-- 1b. Placeholder specs (lane 22b): every piece of the five upload manifests (slice, hero, bellwood_veg, bellwood_built_a/b) has a spec whose
-- sub names and tris match and whose boxes span the manifest bounding box +-5%. { piece, X, Y up, Z, tris_total, "Sub:tris ..." } = size_studs_xyz_roblox.
local ALL = {
	{ "Bell_Stair_Segment", 12.4, 11, 20.1, 2200, "Stone:2200" },
	{ "Bell_Lantern_Post", 4.1, 10.6, 4.1, 524, "Bronze:248 Glow:44 Stone:232" },
	{ "Bell_Timber_Gate", 19.0, 17.6, 3.2, 624, "Bronze:144 Stone:88 Timber:392" },
	{ "Bell_Terrace_Wall", 16.0, 9, 3.6, 1540, "Stone:1540" },
	{ "Bell_Tower_Broken", 29.0, 29.6, 29.0, 2364, "Bronze:604 Stone:1584 Timber:176" },
	{ "Bell_Terrace_Pavilion", 66.7, 89.2, 67.3, 11664, "Bronze:2700 Roof:4096 Stone:1364 Timber:3504" },
	{ "Canopy_Tree_A", 39.7, 44.2, 41.1, 14742, "Bark:1646 Leaves_Detail:9640 Leaves_Mass:3456" },
	{ "Canopy_Tree_B", 31.8, 58.6, 30.8, 19660, "Bark:1868 Leaves_Detail:12896 Leaves_Mass:4896" },
	{ "Understory_Shrub", 9.3, 7.4, 7.7, 5760, "Leaves:3456 Stems:2304" },
	{ "Understory_Shrub_Small", 4.1, 3.5, 4.7, 3236, "Leaves:1904 Stems:1332" },
	{ "Fern_Clump", 8.4, 3.2, 8.2, 2016, "Fronds:2016" },
	{ "Grass_Clump", 4.1, 3.4, 3.5, 220, "Blades:220" },
	{ "Boulder_Granite_A", 17.2, 7.8, 10.5, 8000, "Stone:8000" },
	{ "Boulder_Granite_B", 12.3, 10.6, 7.6, 7680, "Stone:7680" },
	{ "Boulder_Granite_C", 24.4, 4.1, 11.1, 6720, "Stone:6720" },
	{ "Stepping_Stones", 15.8, 2.2, 21.9, 6720, "Stone:6720" },
	{ "Ravine_Aqueduct_Arch", 125, 82, 24, 744, "Arches:348 Deck:180 Piers:216" },
	{ "Snow_Watch_Beacon", 19.6, 101, 19.6, 598, "Fire:38 Ice:328 Stone:104 Timber:128" },
	{ "Basin_Gate_Statue", 70, 139.0, 44, 272, "Base:96 Body:124 Head:52" },
	{ "Summit_Temple_Pagoda", 61.8, 160.9, 65.6, 1216, "Bronze:624 Roof:160 Stone:132 Timber:300" },
	{ "Summit_Temple_Wing", 40, 60.2, 54.8, 504, "Bronze:224 Roof:64 Stone:96 Timber:120" },
	{ "Canopy_Tree_C", 38.6, 49.6, 42.3, 18366, "Bark:1982 Leaves_Detail:12064 Leaves_Mass:4320" },
	{ "Canopy_Tree_D", 45.2, 37.3, 45.5, 18368, "Bark:1984 Leaves_Detail:12064 Leaves_Mass:4320" },
	{ "Conifer_Tall", 26.9, 68.5, 29.5, 25060, "Bark:3828 Needles_Detail:7120 Needles_Mass:14112" },
	{ "Old_Gnarled_Tree", 35.1, 31.2, 28.7, 10074, "Bark:1482 Leaves_Detail:5136 Leaves_Mass:3456" },
	{ "Sapling_Tree", 20.9, 16.9, 22.8, 7804, "Bark:724 Leaves_Detail:5064 Leaves_Mass:2016" },
	{ "Fallen_Log_A", 30.3, 10.3, 16.3, 1874, "Bark:1220 Ends:14 Moss:640" },
	{ "Fallen_Log_B", 17.9, 6.8, 6.2, 948, "Bark:520 Ends:28 Moss:400" },
	{ "Tree_Stump_A", 18.2, 7.0, 17.9, 1174, "Bark:756 Ends:18 Moss:400" },
	{ "Tree_Stump_B", 14.8, 9.2, 13.8, 1174, "Bark:676 Ends:18 Moss:480" },
	{ "Dead_Standing_Trunk", 15.3, 39.5, 13.3, 808, "Bark:794 Ends:14" },
	{ "Exposed_Roots_A", 21.4, 5.9, 21.2, 1156, "Bark:676 Moss:480" },
	{ "Exposed_Roots_B", 18.7, 5.1, 17.2, 1314, "Bark:914 Moss:400" },
	{ "Shrub_Hazel", 12.1, 7.7, 9.4, 4876, "Leaves:2896 Stems:1980" },
	{ "Shrub_Thicket", 14.6, 11.2, 13.6, 6844, "Leaves:4000 Stems:2844" },
	{ "Shrub_Berry", 7.5, 4.6, 6.4, 7996, "Berries:2880 Leaves:2992 Stems:2124" },
	{ "Fern_Bracken", 11.7, 3.1, 13.0, 1296, "Fronds:1296" },
	{ "Fern_Sword", 10.6, 3.6, 10.9, 3808, "Fronds:3808" },
	{ "Flowers_Daisy", 6.5, 4.3, 7.3, 2976, "Blooms:2304 Stems:672" },
	{ "Flowers_Foxglove", 6.9, 5.5, 6.2, 2340, "Blooms:2064 Stems:276" },
	{ "Mushroom_Cluster", 8.1, 3.7, 7.3, 3360, "Caps:3360" },
	{ "Vine_Hanging", 14.7, 19.1, 9.6, 3274, "Bark:1386 Leaves:1888" },
	{ "Moss_Drape", 13.1, 19.1, 12.0, 560, "Bark:230 Moss:330" },
	{ "Reed_Clump_A", 5.5, 7.0, 5.9, 414, "Blades:414" },
	{ "Reed_Clump_B", 8.3, 9.7, 8.1, 878, "Blades:270 Heads:608" },
	{ "Grass_Tall", 6.4, 4.9, 6.2, 490, "Blades:490" },
	{ "Grass_Lush", 6.4, 2.3, 5.7, 450, "Blades:450" },
	{ "Grass_Seed", 5.6, 5.4, 5.8, 1104, "Blades:336 Seeds:768" },
	{ "Bell_Stair_Straight_A", 10.4, 8.7, 14.0, 7392, "Stone:7392" },
	{ "Bell_Stair_Straight_B", 14.4, 8.3, 13.3, 5896, "Stone:5896" },
	{ "Bell_Stair_Turn", 16.4, 9.2, 16.6, 8976, "Stone:8976" },
	{ "Bell_Retain_Wall_Short", 12.0, 7.5, 5.0, 5456, "Stone:5456" },
	{ "Bell_Retain_Wall_Long", 24.0, 8.0, 5.0, 10032, "Stone:3696 Stone2:6336" },
	{ "Bell_Retain_Wall_Corner", 10.7, 7.5, 10.7, 7392, "Stone:7392" },
	{ "Bell_Paving_Flag", 8.0, 1.4, 8.0, 2156, "Stone:2156" },
	{ "Bell_Paving_Sett", 8.1, 1.4, 8.0, 9388, "Stone:9388" },
	{ "Bell_Edging_Kerb", 1.3, 1.7, 7.9, 528, "Stone:528" },
	{ "Bell_Edging_Cobble", 1.7, 1.6, 8.1, 1920, "Stone:1920" },
	{ "Boulder_Granite_D", 11.6, 8.2, 9.5, 8320, "Stone:8320" },
	{ "Boulder_Granite_Split", 13.2, 7.2, 8.9, 11520, "Stone:11520" },
	{ "Scree_Patch_A", 15.2, 1.0, 12.1, 7600, "Stone:7600" },
	{ "Scree_Patch_B", 17.6, 1.4, 12.6, 11600, "Stone:11600" },
	{ "Outcrop_Mossy", 19.5, 6.1, 10.2, 9600, "Stone:9600" },
	{ "Cliff_Face_A", 16, 14.0, 4.8, 7146, "Stone:7146" },
	{ "Cliff_Face_B", 16, 14.0, 4.9, 7146, "Stone:7146" },
	{ "Cliff_Face_C", 16, 13.5, 6.8, 7146, "Stone:7146" },
	{ "Bell_Timber_Gate_Side", 10, 10.5, 3.6, 1384, "Bronze:536 Stone:352 Timber:496" },
	{ "Bell_Fence_Rail", 8.8, 4.5, 1.0, 468, "Timber:468" },
	{ "Bell_Fence_Picket", 8.6, 4.4, 1.1, 948, "Timber:948" },
	{ "Bell_Fence_Post", 2.6, 6.6, 2.3, 920, "Bronze:484 Stone:352 Timber:84" },
	{ "Bell_Shrine_Roadside", 9.2, 9.9, 11.7, 3776, "Bronze:464 Roof:1088 Stone:1760 Timber:464" },
	{ "Bell_Grave_A", 5.3, 6.2, 4.0, 1492, "Bronze:424 Mound:320 Stone:660 Timber:88" },
	{ "Bell_Grave_B", 5.3, 4.2, 3.9, 2256, "Bronze:480 Mound:320 Stone:1456" },
	{ "Bell_Grave_C", 5.2, 6.1, 4.2, 1468, "Bronze:444 Mound:320 Stone:704" },
	{ "Bell_Prayer_Flags_Short", 12.2, 13.0, 2.2, 942, "Cloth:288 Stone:352 Timber:302" },
	{ "Bell_Prayer_Flags_Long", 24.2, 13.0, 2.3, 1326, "Cloth:672 Stone:352 Timber:302" },
	{ "Bell_Signpost_A", 6.5, 9.4, 2.5, 412, "Bronze:144 Stone:176 Timber:92" },
	{ "Bell_Signpost_B", 4.8, 5.5, 3.0, 1250, "Bronze:442 Stone:704 Timber:104" },
	{ "Bell_Well", 9.9, 12.5, 8.6, 13106, "Bronze:118 Roof:1088 Stone:11616 Timber:284" },
	{ "Bell_Tower_Ruined", 53.8, 76.7, 52.9, 32492, "Bronze:944 Roof:88 Rubble:3432 Stone_A:11176 Stone_B:8536 Stone_Base:4488 Stone_Belfry:3344 Timber:484" },
	{ "Hermit_Hut", 20.0, 20.3, 19.6, 12208, "Bronze:272 Roof:2024 Stone:3652 Timber:6260" },
	{ "Rope_Bridge_Deck_A", 6.1, 4.4, 8.4, 1180, "Rope:696 Timber:484" },
	{ "Rope_Bridge_Deck_B", 6.1, 4.3, 8.4, 1084, "Rope:644 Timber:440" },
	{ "Rope_Bridge_Anchor", 10.9, 14.7, 15.7, 1572, "Bronze:64 Rope:672 Stone:176 Timber:660" },
	{ "Falls_Alcove", 46.0, 21.6, 22.1, 30928, "Rock_Back:15360 Rock_Lip:5440 Rock_Rim:3200 Rock_Sides:6400 Shrine_Stone:484 Shrine_Timber:44" },
	{ "Cart_A", 19.1, 7.1, 8.0, 2942, "Bronze:160 Cloth:386 Timber:2396" },
	{ "Cart_B", 23.8, 8.7, 12.1, 4130, "Bronze:456 Cloth:240 Timber:3434" },
	{ "Crate_A", 4.4, 4.4, 4.2, 1104, "Bronze:24 Timber:1080" },
	{ "Crate_B", 6, 5.8, 5.5, 792, "Timber:792" },
	{ "Crate_C", 4.5, 5.7, 3.6, 1216, "Bronze:48 Timber:1168" },
	{ "Pot_A", 4.7, 4.5, 4.7, 720, "Clay:720" },
	{ "Pot_B", 4.3, 6.2, 3.7, 880, "Clay:880" },
	{ "Pot_C", 5.7, 4.9, 5.7, 1112, "Clay:976 Rope:136" },
	{ "Lantern_Hanging", 4.3, 11.5, 5.0, 622, "Bronze:524 Glow:28 Rope:70" },
	{ "Lantern_Stone", 5.5, 10.0, 5.5, 476, "Glow:44 Stone:432" },
	-- win-132: the route kit's Forest waystone (upload/routes manifest); the kit's other pieces dress the biomes
	{ "Route_Waystone_Forest", 7.38, 10.16, 6.4, 23786, "Bell_Hook:328 Ledge:260 Plinth_Low:4346 Plinth_Up:2640 Stele:16212" },
	-- win-132: the Bellwood extension's land pieces (upload/bellwood_ext manifest); its causeways stand in LandmarkWorld
	{ "Bell_Gatehouse_Intact", 46.94, 50.18, 18.29, 21108, "Bronze:1920 Roof:7318 Stone:2324 Timber:9546" },
	{ "Bell_Gatehouse_Ruined", 46.94, 50.18, 18.99, 18176, "Bronze:1728 Roof:5750 Stone:2504 Timber:8194" },
	{ "Bell_Pilgrimage_Shelter", 22.36, 21.63, 16.19, 10506, "Bronze:808 Roof:3086 Stone:1922 Timber:4690" },
	{ "Bell_Burial_Markers", 15.12, 8.21, 10.31, 2440, "Earth:360 Stone:2080" },
	{ "Bell_Burial_Offering", 7.45, 6.05, 5.04, 1314, "Bronze:496 Stone:818" },
	{ "Bell_Burial_Wall", 21.25, 6.7, 4.68, 1928, "Stone:1928" },
}
check("every manifest piece (" .. #ALL .. ") has a spec and nothing else does", pieceCount == #ALL and #ALL == 102)
local bboxWorst = 0
for _, m in ALL do
	local p = S.Pieces[m[1]]
	check(m[1] .. " has a placeholder spec", p ~= nil)
	if p then
		local b = S.specBounds(m[1])
		for i = 1, 3 do
			local err = math.abs(b[i] / m[i + 1] - 1)
			bboxWorst = math.max(bboxWorst, err)
			if err > 0.05 then print(string.format("  bbox %s axis %d: spec %.2f vs manifest %.2f", m[1], i, b[i], m[i + 1])) end
			check(m[1] .. " spec bbox axis " .. i .. " within 5% of the manifest", err <= 0.05)
		end
		local want, n, sum = {}, 0, 0
		for sname, tris in string.gmatch(m[6], "(%S+):(%d+)") do want[sname] = tonumber(tris); sum += tonumber(tris) end
		local same = true
		for _, sb in p.Subs do
			n += 1
			if want[sb.Name] ~= sb.Tris then same = false end
			check(m[1] .. "__" .. sb.Name .. " under the 18k tri cap", sb.Tris < 18000)
		end
		check(m[1] .. " sub names and tris match the manifest (" .. sum .. ")", same and n == #p.Subs and sum == m[5])
	end
end
print(string.format("  spec bbox worst error %.1f%% over %d pieces", bboxWorst * 100, #ALL))
for name, m in MANIFEST do
	local p = S.Pieces[name]
	check("piece " .. name .. " present", p ~= nil)
	if p then
		check(name .. " size is manifest XYZ as X, Y up, Z", near(p.Size[1], m[1]) and near(p.Size[2], m[3]) and near(p.Size[3], m[2]))
		check(name .. " sub-mesh tris sum to the manifest total", p.Tris == m[4])
		for _, sb in p.Subs do check(name .. "__" .. sb.Name .. " under the 18k tri cap", sb.Tris < 18000) end
	end
end
check("cell size is the 128 stud terrain tile", S.Cell == 128)

-- Hold road, slope and grove noise fixed. The slice covers only part of each ring.
for _, inner in { 0.35, 0.06, 0.56, 0.3 } do
	local previous = inner
	for radius = 500, 850, 50 do
		local sum = 0
		for d = radius + 0.5, radius + 49.5 do
			sum += S.startDensity(d, inner)
		end
		local density = sum / 50
		check(string.format("start density %.2f at %d..%d", inner, radius, radius + 50),
			density >= previous - 1e-9 and density - previous <= 0.396 * (1 - inner))
		previous = density
	end
	check("start density spans the full range", S.startDensity(610, inner) == inner and near(previous, 1))
end

-- 2. Build, determinism.
-- The build's time is judged against a fixed reference workload timed just before and after it, so a loaded machine
-- slows both alike (perf-lag, 8 Dec: a flat 10 s limit read 12.3 s while a Studio Play ran). Idle, the build takes about
-- 14 to 19 references on luau and Lune; 60 leaves headroom and still fails a build that slows several times over.
local function reference()
	local t = os.clock()
	local acc, parts = 0, {}
	for i = 1, 12000000 do acc += (i * 7) % 13 end
	for i = 1, 400000 do parts[i] = tostring(i) end
	local _ = table.concat(parts, ",")
	return os.clock() - t, acc
end
local refBefore = reference()
local t0 = os.clock()
local R = S.build(true)
local seconds = os.clock() - t0
local ref = (refBefore + reference()) / 2
local function signature(r)
	local out = {}
	for _, p in r.Placements do
		table.insert(out, string.format("%s|%s|%.3f|%.3f|%.3f|%.2f|%.3f", p.Id, p.Piece, p.X, p.Z, p.Y, p.Yaw, p.Scale))
	end
	return table.concat(out, ";")
end
local sig = signature(R)
local function spacingCV(trees)
	local sum, squares = 0, 0
	for _, p in trees do
		local nearest = math.huge
		for _, q in trees do
			if p ~= q then nearest = math.min(nearest, dist(p.X, p.Z, q.X, q.Z)) end
		end
		sum += nearest
		squares += nearest ^ 2
	end
	return math.sqrt(#trees * squares / sum ^ 2 - 1)
end
local function census(plan)
	local g = O.Altars[O.Gateway].Placement
	local inner, outer, shadows, hash, outside = {}, {}, 0, 0, 0
	local trees = {}
	for _, p in plan.Placements do
		local d = dist(p.X, p.Z, g.X, g.Z)
		if d <= S.StartRadius and O.regionAt(p.X, p.Y, p.Z) == "Forest" then
			outer[p.Class] = (outer[p.Class] or 0) + 1
			if p.Class == "Tree" then table.insert(trees, p) end
			if d <= 300 then inner[p.Class] = (inner[p.Class] or 0) + 1 end
			if d <= 256 and (if p.CastShadow ~= nil then p.CastShadow else S.Pieces[p.Piece].Size[2] > 5) then shadows += 1 end
		else
			outside += 1
			local row = string.format("%s|%s|%s|%s|%.17g|%.17g|%.17g|%.17g|%.17g|%.17g", p.Id,p.Piece,p.Class,p.Cell,p.X,p.Y,p.Z,p.Yaw,p.Scale,p.Sink)
			for i = 1, #row do hash = (hash * 131 + row:byte(i)) % 2147483647 end
		end
	end
	local cv = spacingCV(trees)
	check("start trees form groves and clearings", cv > 0.70)
	print("start tree spacing CV", cv)
	print("outside", outside, hash, "shadows", shadows)
	for _, k in {"Tree","Giant","Sapling","Shrub","Fern","Mushroom","Grass","Deadwood"} do print(k,inner[k] or 0,outer[k] or 0) end
	return inner, outer, hash, shadows
end
local current, _, outsideHash, currentShadows = census(R)
do
	local ferns, moss, grass = 0, 0, 0
	for _, p in R.Placements do
		if O.laneDress(p.X, p.Z) <= 0 then continue end
		if p.Class == "Fern" then
			ferns += 1
		elseif p.Class == "Deadwood" then
			for _, sub in S.Pieces[p.Piece].Subs do
				if sub.Name == "Moss" then moss += 1 break end
			end
		elseif p.Class == "Grass" then
			grass += 1
		end
	end
	check(string.format("lane banks: %d ferns and %d mossy pieces outnumber %d grass tufts", ferns, moss, grass), ferns + moss > grass)
end
-- 2026-12-12, HEAD 799a7802 had 124 trees within 300 studs and 644 placements outside the zone.
check("start trees at least halved", current.Tree <= 124 / 2)
-- 15 Dec: the sunken lane on the Hermit Hut road (Overworld.Lanes) adds its bank understory and moves belt trees off its banks: 644 -> 690.
-- 15 Dec (stage 2b): the lane runs through woodland (SliceDressing.LaneWood, existing trees only), saplings, mushrooms and mossy
-- outcrops join its bank dressing, which also gathers round its trunks and over its whole floor: 690 -> 771.
-- 16 Dec 2026 (stage 3): Bell Terrace banks and woodland take outside placements from 771 to 786.
-- River Ravine also shifts scatter IDs. Outside hash 550203236 -> 597881798 (+47678562).
-- 16 Dec 2026 (road edges): 14 of 20 border pieces fall outside the start zone, 786 -> 800. Hash 597881798 -> 1423610960 (+825729162).
-- 16 Dec 2026 (bank ferns and roots): outside the start zone, 62 removed and 38 added in lane bands (800 -> 776).
-- Scatter ordinals changed too. Hash 1423610960 -> 1736347375 (+312736415).
-- 17 Dec 2026: the 610..790 fade removed Tree_0239 and Grass_0130 outside the circle. None moved (776 -> 774).
-- 20 Dec 2026: 0 outside placements moved. Retired 62 for the bank budget and trunk feet, added 80 on the bends (774 -> 792).
-- 20 Dec 2026 (hero pass, after st8): 793 outside (was 792): the near heroes at A and B are straight Canopy_Tree_A trunks 14-20 studs
-- ahead on the outer bank (the gnarled tree's limbs crossed the lens), trees under their trunks gave way and the root fans try other
-- turns and sizes; no retained outside placement moved.
-- 20 Dec 2026 (st8c, orchestrator ruling after st8b): 789 outside. Heroes at A and B are Canopy_Tree_A at about 3x, 30-40 studs ahead with
-- the flare off the road and the lens; A02 moved 33 studs from eye B (its flare filled B's lens); sun-gap strips over A's and B's roads
-- plant the bank trees beside them smaller or not at all; no tall piece within 12 studs of the look eyes.
-- st9 (20 Dec): 15 percent drop cap restores 11 outside placements (771 -> 782).
-- st10 (20 Dec): slope trees, understory and Moss verge add 15 outside placements (782 -> 797, hash 1480723616 -> 1394021505).
check("outside placements match the start fade", outsideHash == 1394021505)
do
	-- 18 Dec: the art-less Basin and Snowfields dressing pieces stand on uploaded kit art (BiomeDressing.Slots), so their sizes and cells move.
	local expected = { GoldenRavine = 961427719, AridBasin = 28456190, Snowfields = 600578196, MountainAscent = 900747979 }
	local B = require("../src/shared/BiomeDressing")
	for id, baseline in expected do
		local plan = B.plan(id)
		local cell = plan.Cells[plan.Placements[1].Cell]
		local hash = 0
		for _, p in cell.Placements do
			local row = string.format("%s|%s|%s|%.17g|%.17g|%.17g|%.17g|%.17g",p.Id,p.Piece,p.Cell,p.X,p.Y,p.Z,p.Yaw,p.Scale)
			for i=1,#row do hash = (131 * hash + row:byte(i)) % 2147483647 end
		end
		check(id .. " cell matches HEAD", hash == baseline)
	end
end
check("a fresh rebuild gives the same placements", signature(S.build(true)) == sig)
check("the memoised build is the same object", S.build() == S.build())
print(string.format("  build %.2f s, reference %.3f s, ratio %.1f", seconds, ref, seconds / ref))
check("build takes under 60 reference workloads", seconds < 60 * ref)

-- Pacing (perf-lag, 8 Dec): build() pauses a frame every Pacing.Budget seconds. A fake clock that moves 0.4 ms per read forces
-- many pauses; the placements, the counts and the cells must all be what the unpaced build gives.
do
	local P = S.Pacing
	check("pacing: 5 ms budget, os.clock, and no pause outside Roblox (no task library here)", P.Budget == 0.005 and P.Clock == os.clock and P.Pause == nil)
	local saved = { Clock = P.Clock, Pause = P.Pause, Budget = P.Budget }
	local now, pauses = 0, 0
	P.Clock = function() now += 0.0004 return now end
	P.Pause = function() pauses += 1 end
	local ok, paced = pcall(S.build, true)
	P.Clock, P.Pause, P.Budget = saved.Clock, saved.Pause, saved.Budget
	local plain = S.build(true)
	check(string.format("pacing: a paced build (fake clock, %d pauses) gives the same placements as the unpaced one", pauses),
		ok and pauses >= 50 and signature(paced) == sig and signature(plain) == sig)
	local same = ok
	if ok then
		for key, cell in plain.Cells do
			local other = paced.Cells[key]
			if not other or #other.Placements ~= #cell.Placements then same = false end
		end
		for piece, n in plain.Counts do
			if paced.Counts[piece] ~= n then same = false end
		end
	end
	check("pacing: the paced build has the same cells and piece counts", same)
	check("pacing: the memo holds the unpaced rebuild afterwards", S.build() == plain)
end

-- 3. Surface: every placement stands on heightAt at its foot (+-0.5).
local worst = 0
for _, p in R.Placements do
	worst = math.max(worst, math.abs(p.Y - O.heightAt(p.GX, p.GZ)))
end
check("every placement is on the surface (worst " .. string.format("%.3f", worst) .. ")", worst <= 0.5)
local stair
for _, p in R.Placements do if p.Id == "TerraceStair" then stair = p end end
check("the stair's ground is sampled at its low (+Z) end", stair ~= nil and near(stair.GX, stair.X) and near(stair.GZ, stair.Z + 10, 1e-6))
check("the stair stands on ground that rises about its rise to the plateau", stair ~= nil and (O.heightAt(stair.X, stair.Z - 10) - stair.Y) > 4 and (O.heightAt(stair.X, stair.Z - 10) - stair.Y) < 9)

-- 4. Exclusions, re-derived from Overworld (not the builder's own lists).
local K = S.Keep
local function classKeep(map, cls) return map[S.KeepAs[cls] or cls] end
local circles = {}
local function circle(x, z, keep, altar) table.insert(circles, { X = x, Z = z, Keep = keep, Altar = altar == true }) end
for _, a in O.Altars do circle(a.Placement.X, a.Placement.Z, K.Altar, true); circle(a.Spawn.X, a.Spawn.Z, K.Arrival); circle(a.Exit.X, a.Exit.Z, K.Arrival) end
for _, r in O.Rings do circle(r.X, r.Z, K.Ring) end
circle(O.Blockout.ReturnGate.X, O.Blockout.ReturnGate.Z, K.ReturnGate)
for _, sh in O.Blockout.Shelters do
	local half, k = 0.5 * math.sqrt(sh.W ^ 2 + sh.D ^ 2), {}
	for cls, pad in K.Shelter do k[cls] = half + pad end
	circle(sh.X, sh.Z, k)
end
for _, group in { O.Blockout.Bridges, O.Blockout.Ramps, O.Blockout.Lifts } do
	for _, b in group do circle(b.A.X, b.A.Z, K.SpanEnd); circle(b.B.X, b.B.Z, K.SpanEnd) end
end
for _, pt in O.Blockout.Portals do circle(pt.X, pt.Z, K.SpanEnd) end
local function home(x, z, mob)
	local leash = World.Mobs[mob].AI.LeashRange
	check("MobLeash " .. mob .. " matches WorldDefinitions", S.MobLeash[mob] == leash)
	local k = {}
	for cls, f in K.Leash do k[cls] = f * leash end
	circle(x, z, k)
end
for _, e in O.EncounterSpots do home(e.Placement.X, e.Placement.Z, e.Mob) end
for _, m in O.Minibosses do
	home(m.Placement.X, m.Placement.Z, m.Id)
	for _, crew in m.Crew or {} do home(crew.Placement.X, crew.Placement.Z, crew.Mob) end -- M1-03: the captain's diggers
end
home(O.Training.Placement.X, O.Training.Placement.Z, "SparringPhantom")
local heroes = {}
for _, p in R.Placements do if p.Kind == "Hero" then table.insert(heroes, p) end end

local roads, laneAtSegment = {}, {}
local bellwood = {}
for _, ln in O.terrainData().lanes do
	if ln.L.Road == "Altar_MonasteryGate>Altar_BellTerrace" or ln.L.Road == "Altar_BellTerrace>F2_HermitHut" then
		for _, point in ln.P do bellwood[point] = true end
	end
	for k = ln.k0, ln.k1 do
		if ln.cum[k + 1] >= ln.L.S0 and ln.cum[k] <= ln.L.S1 then laneAtSegment[ln.P[k]] = ln.L.Road end
	end
end
for _, road in O.terrainData().Roads do
	for k = 2, #road.Points do table.insert(roads, { road.Points[k - 1], road.Points[k] }) end
end
local route = S.route()
local pavilion
for _, h in heroes do if h.Id == "Pavilion" then pavilion = h end end
check("the pavilion is a hero placement", pavilion ~= nil and pavilion.Landmark == true)
local lanes = {}
for _, pt in route.Points do
	if dist(pt[1], pt[2], pavilion.X, pavilion.Z) <= S.Lane.Reach then table.insert(lanes, { pt[1], pt[2], pavilion.X, pavilion.Z }) end
end
check("the route has a lane to the pavilion (" .. #lanes .. " sight lines)", #lanes >= 8)

local giantRegistry = {}
for i, name in { "Ancient_Giant_A", "Ancient_Giant_B" } do
	local rows = {}
	for j, sb in S.Pieces[name].Subs do
		rows[name .. "__" .. sb.Name] = { MeshId = "rbxassetid://" .. (i * 100 + j), Asset = "rbxassetid://" .. i, center = { 0, 10, 0 } }
	end
	giantRegistry[name] = rows
end
local realKit = table.clone(require("../src/shared/SliceKitRegistry"))
for name, rows in require("../src/shared/BellwoodKitRegistry") do realKit[name] = rows end
local realPlan = S.build(false, realKit)
check("real kit skips missing giants without changing the plan", realPlan.GiantSkipped > 0 and signature(realPlan) == sig)
local withGiants = S.build(false, giantRegistry)
local giantList = {}
do
	local inner, outer, hash, shadows = census(withGiants)
	check("fewer shadow casters than HEAD", currentShadows < 251 and shadows < 251)
	check("giant counts", inner.Giant >= 9 and inner.Giant <= 15 and outer.Giant >= 18 and outer.Giant <= 30)
	check("giants leave the boundary intact", hash == outsideHash and inner.Tree <= 62)
	check("absent uploads skipped", R.ByClass.Giant == 0 and R.GiantSkipped == outer.Giant)
	local ring, alternating, lastSide = 0, 0, 0
	local gate = O.Altars[O.Gateway].Placement
	local reviewEyes = { { X = -3135, Z = -2234 }, { X = -3270, Z = -2316 } }
	for _, key in { "Tris", "TrisLod", "MeshParts", "Placements" } do
		local count = if key == "Placements" then #withGiants.Placements else withGiants[key]
		check("giant plan within " .. key .. " budget", count <= S.Budget[key])
	end
	local off = { Shrub=true, Fern=true, Flower=true, Mushroom=true, Reed=true, Grass=true, Sapling=true, Deadwood=true, Scree=true }
	for _, plan in {R, withGiants} do
		for _, p in plan.Placements do
			local d = dist(p.X,p.Z,gate.X,gate.Z)
			if d > S.StartRadius or O.regionAt(p.X,p.Y,p.Z) ~= "Forest" then
				-- st10 (20 Dec): the four new B trunks lean outside the start circle. Existing placements keep nil tilt.
				if p.Id:match("^Slope_B[1-4]$") then
					check(p.Id .. " slope lean", p.Class == "Tree" and p.CastShadow == nil and math.abs(p.Tilt) <= 5)
				else
					check("outside shadow and tilt unchanged", p.CastShadow == nil and p.Tilt == nil)
				end
				continue
			end
			check("only start trees lean", if p.Class == "Tree" then math.abs(p.Tilt) <= 6 else p.Tilt == nil)
			if off[p.Class] then check(p.Id .. " shadow off", p.CastShadow == false) end
			if p.Class == "Rock" then check("rock height threshold", p.CastShadow == (S.Pieces[p.Piece].Size[2] * p.Scale >= 8)) end
			if p.Class == "Tree" then
				local cap = if p.Id:match("^Hero_[ABC]0[12]$") then 3.6 else 1.55
				check("tree scale and shadow", p.Scale >= 0.75 and p.Scale <= cap and p.CastShadow)
			end
			if p.Class ~= "Giant" then continue end
			check("glade clear and giant scale", d >= 130 and p.Scale >= 0.85 and p.Scale <= 1.15 and p.CastShadow)
			if d >= 140 and d <= 230 then ring += 1 end
			for _, q in giantList do check("giant spacing", dist(p.X,p.Z,q.X,q.Z) >= 90) end
			table.insert(giantList,p)
			for _, q in plan.Placements do
				if q.Class == "Tree" then check("trunk spacing", dist(p.X,p.Z,q.X,q.Z) >= 30) end
			end
			for _, g in plan.Glades do check("authored clearing", dist(p.X,p.Z,g.X,g.Z) >= g.R) end
			for _, lane in plan.Lanes do check("tall keep", S.segDist(lane[1],lane[2],lane[3],lane[4],p.X,p.Z) >= (lane[5] or S.Lane.HalfWidth)) end
			local nearest, side = math.huge, 0
			for i = 2, #route.Points do
				local a,b = route.Points[i-1],route.Points[i]
				local gap = S.segDist(a[1],a[2],b[1],b[2],p.X,p.Z)
				if gap < nearest then nearest, side = gap, (b[1]-a[1])*(p.Z-a[2]) - (b[2]-a[2])*(p.X-a[1]) end
			end
			-- Both eyes are beyond Bell Terrace, looking back towards the gate.
			if nearest >= 25 and nearest <= 70 then
				for _, eye in reviewEyes do
					local dx, dz = gate.X - eye.X, gate.Z - eye.Z
					local x, z = p.X - eye.X, p.Z - eye.Z
					local forward = dx * x + dz * z
					if forward > 0 and math.abs(dx * z - dz * x) < forward * math.tan(math.rad(15)) and x*x + z*z <= 850^2 then
						eye.Framed = true
					end
				end
			end
			if nearest <= 80 then
				check("road alternates", lastSide * side <= 0)
				lastSide, alternating = side, alternating + 1
			end
		end
	end
	for _, eye in reviewEyes do check("road giant ahead of review eye " .. eye.X, eye.Framed) end
	check("ring and alternating banks", ring >= 4 and ring <= 7 and alternating >= 3)
	for _, sight in withGiants.Sights do check("giant sightline", #S.lineOfSight(sight, giantList).Blockers == 0) end
end
local keepChecks = table.clone(R.Placements)
for _, p in giantList do table.insert(keepChecks, p) end
local violations, scatter = {}, 0
local borders = {}
for _, p in keepChecks do
	if p.Kind == "Scatter" then
		scatter += 1
		local cls = p.Class
		for _, c in circles do
			if not (p.Floor and c.Altar) and dist(p.X, p.Z, c.X, c.Z) < classKeep(c.Keep, cls) - 1e-6 then table.insert(violations, p.Id .. " inside a circle at " .. c.X .. "," .. c.Z) end
		end
		local edge = p.Id:match("^LaneEdge_") and O.laneDress(p.X, p.Z) > 0
		local moss = p.Id:match("^Moss_")
		local nearest, road = math.huge, nil
		for _, s in roads do
			local d = S.segDist(s[1][1], s[1][2], s[2][1], s[2][2], p.X, p.Z)
			if moss and bellwood[s[1]] then
				nearest = math.min(nearest, d)
				continue
			end
			if edge and laneAtSegment[s[1]] then
				if d < nearest then nearest, road = d, laneAtSegment[s[1]] end
				continue
			end
			if d < (if cls == "Giant" then 45 else classKeep(K.Road, cls)) - 1e-6 then table.insert(violations, p.Id .. " on a road") break end
		end
		for _, h in heroes do
			if dist(p.X, p.Z, h.X, h.Z) < S.Pieces[h.Piece].Radius * h.Scale + classKeep(K.Hero, cls) - 1e-6 then table.insert(violations, p.Id .. " inside hero " .. h.Id) end
		end
		if S.Scatter[cls].Tall then
			for _, l in lanes do
				if S.segDist(l[1], l[2], l[3], l[4], p.X, p.Z) < S.Lane.HalfWidth - 1e-6 then table.insert(violations, p.Id .. " blocks the pavilion lane") break end
			end
		end
		-- terrain: slope, water, chasm, material
		local h, roadW, channelW, chasmW = O.sampleAt(p.X, p.Z)
		local sx, sz = (O.heightAt(p.X + 4, p.Z) - h) / 4, (O.heightAt(p.X, p.Z + 4) - h) / 4
		local slope = math.sqrt(sx * sx + sz * sz)
		local mat = O.materialAt(p.X, p.Z, h, slope, roadW, channelW, chasmW)
		local hero = p.Id:find("Hero_", 1, true) ~= nil -- 20 Dec: hero trunks and their root fans stand on the bank (SliceDressing hero())
		if slope >= (if hero then 0.72 else S.Scatter[cls].MaxSlope) then table.insert(violations, p.Id .. " too steep") end
		if edge then
			local piece = S.Pieces[p.Piece]
			-- st10 (20 Dec): Bellwood's painted edge changed from LeafyGrass to Moss.
			local verge = if road == "Altar_MonasteryGate>F3_RiverRavine" then "Ground" else "Moss"
			if nearest < 5 + piece.Radius * p.Scale or roadW < 0.5 or roadW >= 1 or mat ~= verge or piece.Structure then
				table.insert(violations, p.Id .. " misses the paint edge or obstructs the walk strip")
			end
			borders[road] = (borders[road] or 0) + 1
		end
		if moss then
			local piece = S.Pieces[p.Piece]
			check(p.Id .. " low on the moss verge", mat == "Moss" and nearest >= 2.5 + piece.Radius*p.Scale
				and nearest < 12 and not piece.Structure and piece.Size[2]*p.Scale < 1.5 and near(h, p.Y))
		end
		if channelW >= 0.05 or chasmW >= 0.01 or h <= 3 or (roadW >= 0.5 and not edge and not moss) then table.insert(violations, p.Id .. " in water, channel, chasm or road") end
		if not p.Floor and not hero and (S.Scatter[if cls == "Giant" then "Tree" else cls].Material[mat] or 0) <= 0 then table.insert(violations, p.Id .. " on " .. mat) end
	end
end
for _, lane in O.Lanes do
	check(lane.Road .. " has dressing on the paint edge", (borders[lane.Road] or 0) > 0)
end
if #violations > 0 then print("  first violations: " .. table.concat(violations, "; ", 1, math.min(#violations, 6))) end
check("no scatter placement lies in an exclusion (" .. scatter .. " checked, " .. #violations .. " violations)", #violations == 0)
check("scatter was actually checked against exclusions", scatter > 500 and #circles >= 40 and #roads >= 100)

-- trees keep their crowns from piling on one another
local trees, tight = {}, 0
-- st9 (20 Dec): 15 percent drop cap keeps three crowns beside moved trees.
local retainedSpacing = {
	Tree_0004 = { Tree_0138 = 9.946139629286609 },
	Tree_0130 = { Tree_0139 = 10.407070791296121, Tree_0140 = 14.416950361547126 },
}
for _, p in R.Placements do if p.Class == "Tree" then table.insert(trees, p) end end
for i = 1, #trees do
	for j = i + 1, #trees do
		local a, b = trees[i], trees[j]
		local ra, rb = S.Pieces[a.Piece].Radius * a.Scale, S.Pieces[b.Piece].Radius * b.Scale
		-- a hero crown stands over the canopy (20 Dec): heroes keep trunk clearance only
		local heroPair = a.Id:match("^Hero_") or b.Id:match("^Hero_")
		local trunkGap = 0.5 * (S.Pieces[a.Piece].Trunk * a.Scale + S.Pieces[b.Piece].Trunk * b.Scale) + 1
		local need = if heroPair then trunkGap else S.CrownSpacing * (ra + rb)
		local retained = retainedSpacing[a.Id] and retainedSpacing[a.Id][b.Id]
		if retained then need = math.max(trunkGap, retained) end
		if dist(a.X, a.Z, b.X, b.Z) < need - 1e-6 then tight += 1 end
	end
end
check("trees keep the crown spacing (" .. S.CrownSpacing .. " of the summed radii)", tight == 0)

-- everything stays in the corridor (scatter within Half + Fade of the route or a clearing disc)
local stray = 0
for _, p in R.Placements do
	if p.Kind == "Scatter" then
		local d = math.huge
		for k = 2, #route.Points do d = math.min(d, S.segDist(route.Points[k - 1][1], route.Points[k - 1][2], route.Points[k][1], route.Points[k][2], p.X, p.Z)) end
		for _, disc in S.Corridor.Discs do
			local a = O.Altars[disc.Altar].Placement
			d = math.min(d, dist(p.X, p.Z, a.X, a.Z) - disc.R + S.Corridor.Half)
		end
		for _, lm in require("../src/shared/LandmarkLayout").Landmarks do -- landmark groves are clearing discs too (mac-87)
			if lm.Grove then d = math.min(d, dist(p.X, p.Z, lm.Origin.X, lm.Origin.Z) - lm.Grove.R + S.Corridor.Half) end
		end
		local reach = S.Corridor.Half + S.Corridor.Fade + (if S.Pieces[p.Piece].Far or (not S.FarVariants and p.Class == "Tree") then S.Scatter.Tree.FarBelt + S.Corridor.Fade else 0) -- the far belt carries trees only (near meshes since FarVariants is off)
		if d > reach and O.laneDress(p.X, p.Z) <= 0 then stray += 1 end -- a sunken lane's banks are dressed too (Overworld.Lanes)
	end
end
check("scatter stays inside the slice corridor", stray == 0)

-- A. Canopy distribution (fault A): clustered, never a grid; coverage of the ground that may carry a tree; authored glades; understory in the gaps;
-- Crowns over a road leave 14 studs of clear height.
local glades = {}
for _, g in S.Glades do
	local px, pz, tx, tz = S.pointAt(g.Arc)
	table.insert(glades, { Id = g.Id, X = px - tz * g.Off, Z = pz + tx * g.Off, R = g.R })
end
local function roadDistance(x, z)
	local d = math.huge
	for _, s in roads do d = math.min(d, S.segDist(s[1][1], s[1][2], s[2][1], s[2][2], x, z)) end
	return d
end
do
	local heroesAt = {
		Hero_A01 = { -3178.7801998628584, -2213.051145623355 }, Hero_A02 = { -3244, -2335 },
		Hero_B01 = { -3239.7818535279093, -2345.772929497231 }, Hero_B02 = { -3255, -2406 },
		Hero_C01 = { -2636.39, -1679.15 }, Hero_C02 = { -2684, -1756 },
	}
	local moved = {}
	for _, t in trees do
		if t.Id:match("^Hero_") then
			local at = heroesAt[t.Id]
			check(t.Id .. " stays planted", at and near(t.X, at[1]) and near(t.Z, at[2]) and not t.FromX)
			heroesAt[t.Id] = nil
		end
		if not t.FromX then continue end
		table.insert(moved, t)
		local d = dist(t.X, t.Z, t.FromX, t.FromZ)
		check(t.Id .. " moved outward in two-stud steps", near(d/2, math.round(d/2)) and d >= 2-1e-6 and d <= 20+1e-6
			and roadDistance(t.X, t.Z) > roadDistance(t.FromX, t.FromZ))
		local h, paint, channel, chasm = O.sampleAt(t.X, t.Z)
		local slope = dist(h, h, O.heightAt(t.X+4, t.Z), O.heightAt(t.X, t.Z+4)) / 4
		local rule = S.Scatter.Tree
		check(t.Id .. " on plantable bank", h > 3 and paint < 0.5 and channel < 0.05 and chasm < 0.01
			and slope < rule.MaxSlope and rule.Material[O.materialAt(t.X, t.Z, h, slope, paint, channel, chasm)])
		check(t.Id .. " grounded in new cell", near(t.Y, h) and t.Sink == S.Pieces[t.Piece].Sink
			and t.GX == t.X and t.GZ == t.Z and t.Cell == S.cellOf(t.X, t.Z))
		for _, g in R.Glades do check(t.Id .. " outside " .. g.Id, dist(t.X, t.Z, g.X, g.Z) >= 1.15*g.R) end
	end
	check("all six heroes retained", next(heroesAt) == nil)
	check("all moves checked", #moved > 0 and #moved == R.CanopyLift[1].Moved + R.CanopyLift[2].Moved)
	for _, sight in R.Sights do
		check("moved trees leave " .. sight.Id .. " clear", #S.lineOfSight(sight, moved).Blockers == 0)
	end
end

-- Camera depth is measured along the look direction. Sample the curved road by arc length.
do
	local tanV = math.tan(math.rad(35))
	local tanH = tanV * 1920 / 812
	local beforeTrees, lifted = {}, {}
	for _, tree in trees do
		if tree.Id:match("^Slope_") then continue end
		table.insert(lifted, tree)
		local old = table.clone(tree)
		old.Scale = tree.BeforeLift or tree.Scale
		if tree.FromX then old.X, old.Y, old.Z = tree.FromX, tree.FromY, tree.FromZ end
		table.insert(beforeTrees, old)
	end
	for _, stats in R.CanopyLift do
		for _, tree in stats.DroppedTrees do
			check(tree.Id .. " eligible for drop", not tree.Id:match("^Hero_") and not tree.BeforeLift)
			table.insert(beforeTrees, tree)
		end
	end
	local function sky(x, y, z, dx, dz, forest, ceiling, range, columns)
		local hits = 0
		for col = 1, columns or 32 do
			local u = ((col - 0.5) / 16 - 1) * tanH
			local norm = math.sqrt(1 + u*u)
			local rx, rz = (dx - dz*u)/norm, (dz + dx*u)/norm
			local blocked = {}
			for _, p in forest do
				local pc = S.Pieces[p.Piece]
				local along = (p.X-x)*rx + (p.Z-z)*rz
				local cross = (p.X-x)*rz - (p.Z-z)*rx
				for i, o in pc.Occ do
					if ceiling and i == 1 then continue end
					local radius = (if i == 1 then pc.Trunk/2 else pc.Crown) * p.Scale
					if math.abs(cross) >= radius then continue end
					local reach = math.sqrt(radius^2 - cross^2)
					for row = 1, 8 do
						local v = (row-0.5)/8
						local slope = (if ceiling then (1+2*v)/3 else v) * tanV/norm
						local entry = math.max(0, along-reach, (p.Y + o[2]*p.Scale - y)/slope)
						local exit = math.min((range or 250)/math.sqrt(1+slope^2), along+reach, (p.Y + o[3]*p.Scale - y)/slope)
						if entry <= exit then blocked[row] = true end
					end
				end
			end
			for _ in blocked do hits += 1 end
		end
		return hits / (8 * (columns or 32))
	end
	local function view(key, road, start, x, z, dx, dz, beforeLeft, beforeRight, minWidth)
		local len, y = dist(0, 0, dx, dz), O.heightAt(x, z) + 5
		dx, dz = dx/len, dz/len
		local before = sky(x, y, z, dx, dz, beforeTrees, true)
		local after = sky(x, y, z, dx, dz, lifted, true)
		local verge = 0
		for _, p in R.Placements do
			if p.Id:match("^Moss_") and dist(x, z, p.X, p.Z) <= 40 then verge += 1 end
		end
		print(key, "verge count within 40 studs", verge)
		check(key .. " moss verge dressed", verge > 0)
		if key ~= "A" then
			local prior = 1 - sky(x, y, z, dx, dz, lifted, false, 250, 16)
			local open = 1 - sky(x, y, z, dx, dz, trees, false, 250, 16)
			local added = 0
			for _, tree in trees do
				if tree.Id:match("^Slope_" .. key) then
					added += 1
					local depth = (tree.X-x)*dx + (tree.Z-z)*dz
					local left = (tree.X-x)*dz - (tree.Z-z)*dx
					local flare = 2.85*S.Pieces[tree.Piece].Trunk*tree.Scale
					check(tree.Id .. " on left bank", left > 0 and left < depth*tanH and roadDistance(tree.X, tree.Z) >= 8 + flare)
					check(tree.Id .. " grounded", near(tree.Y, O.heightAt(tree.X, tree.Z)) and tree.Cell == S.cellOf(tree.X, tree.Z))
					for _, eye in S.LookEyes do
						check(tree.Id .. " clear of lens", dist(tree.X, tree.Z, eye[1], eye[2]) >= 12 + flare)
					end
				end
			end
			print(key, "left open sky", prior, "->", open, "trees added", added)
			check(key .. " left slope closes", added > 0 and open < prior and open <= 1/3)
		end
		-- st9 (20 Dec): to 250 studs nearly every upward ray meets a far crown (A 0.96 either way); the lift works inside 90 studs,
		-- the band the mist does not hide, so that is the number checked.
		local nearBefore = sky(x, y, z, dx, dz, beforeTrees, true, 90)
		local nearAfter = sky(x, y, z, dx, dz, lifted, true, 90)
		print(string.format("%s ceiling top third crowns to 250 studs %.8g -> %.8g, to 90 studs %.8g -> %.8g", key, before, after, nearBefore, nearAfter))
		-- Printed, not pinned: at A the lift keeps the near crowns above the frame top (checked per crown below) but larger crowns cover
		-- as much of the top third (0.91 -> 0.91); B opens 0.51 -> 0.45. The take decides whether that reads.
		if key == "C" then check("C ceiling unchanged by the lift", before == after) end
		if key == "A" or key == "B" then
			local stats = R.CanopyLift[if key == "A" then 1 else 2]
			print(key, "in view", stats.InView, "scaled", stats.Scaled, "moved", stats.Moved,
				"mean studs", stats.Distance / math.max(1, stats.Moved), "dropped", stats.Dropped, "kept", stats.Kept)
			check(key .. " drop cap", stats.Dropped == #stats.DroppedTrees
				and stats.Dropped == math.min(stats.Dropped + stats.Kept, math.floor(0.15 * stats.InView)))
			check(key .. " heroes clear the frame " .. table.concat(stats.FailedHeroes, ", "), #stats.FailedHeroes == 0)
			local kept, cutoff = 0, math.huge
			for _, tree in stats.DroppedTrees do
				local p = S.Pieces[tree.Piece]
				local d = (tree.X-x)*dx + (tree.Z-z)*dz
				local intrusion = y + tanV*math.max(8, d-p.Crown*tree.Scale) - (tree.Y + p.Under*p.Size[2]*tree.Scale)
				check(key .. " drop order " .. tree.Id, intrusion <= cutoff and intrusion > -2)
				cutoff = intrusion
			end
			for _, tree in trees do
				local p = S.Pieces[tree.Piece]
				local r = p.Crown * tree.Scale
				local d = (tree.X-x)*dx + (tree.Z-z)*dz
				local side = math.abs((tree.Z-z)*dx - (tree.X-x)*dz)
				if d+r >= 0 and d-r <= 90 and side <= r + math.min(90, d+r)*tanH then
					local under = tree.Y + p.Under * p.Size[2] * tree.Scale
					local intrusion = y + tanV*math.max(8, d-r) - under
					if intrusion > -2 + 1e-6 then
						kept += 1
						check(key .. " kept " .. tree.Id, not tree.BeforeLift and not tree.Id:match("^Hero_") and intrusion <= cutoff)
					end
				end
			end
			check(key .. " retained low crowns " .. kept, kept == stats.Kept)
		end
		local ln
		for _, lane in O.terrainData().lanes do if lane.L.Road == road then ln = lane end end
		local cover = {0, 0}
		local low, i = math.huge, 2
		for s = start, start+150, 1 do
			while ln.cum[i] < s do i += 1 end
			local a, b = ln.P[i-1], ln.P[i]
			local run = ln.cum[i]-ln.cum[i-1]
			local tx, tz = (b[1]-a[1])/run, (b[2]-a[2])/run
			local cx, cz = a[1]+tx*(s-ln.cum[i-1]), a[2]+tz*(s-ln.cum[i-1])
			if key == "A" then
				local ground = O.heightAt(cx, cz)
				for _, p in trees do
					local pc = S.Pieces[p.Piece]
					if dist(cx, cz, p.X, p.Z) <= pc.Crown*p.Scale then
						low = math.min(low, p.Y + pc.Occ[2][2]*p.Scale - ground)
					end
				end
			end
			if s < start+30 or (s-start)%6 ~= 0 then continue end
			for side, sign in {-1, 1} do
				for off = 10, 40, 6 do
					for _, p in R.Placements do
						if p.Class == "Tree" or p.Class == "Fern" or p.Class == "Rock" or p.Class == "Deadwood" then
							if dist(cx-tz*off*sign, cz+tx*off*sign, p.X, p.Z) <= 6 then cover[side] += 1 break end
						end
					end
				end
			end
		end
		print(key, "bank hits /126, left and right", beforeLeft, beforeRight, "->", cover[1], cover[2])
		-- st9 (20 Dec 2026) retains two moved trees at B. The left bank still has 71 hits.
		check(key .. " both banks covered", cover[1] >= (if key == "B" then 71 else 76) and cover[2] >= 76)
		if key == "A" then
			-- st9 (20 Dec 2026) moves low crowns off the sun gap, restoring the st8c ceiling.
			print("A lowest crown", 25.349716382947435, "->", low)
			check("A keeps its ceiling", near(low, 38.091613640206305))
		elseif key == "C" then
			local blocked = sky(x, y, z, dx, dz, trees, false)
			print("C upper frame", 100/256, "->", blocked)
			check("C canopy closes the hillside", blocked >= 0.6)
		end
		-- Offline eye check (st8c): nothing tall within 12 studs of the lens. A tree's footprint is its measured bark flare at the ground
		-- (GLB, scale 1; Trunk is only the bole), anything else its bounding circle.
		local FLARE = { Canopy_Tree_A = 7.4, Canopy_Tree_B = 6.7, Canopy_Tree_C = 8, Canopy_Tree_D = 9.1, Old_Gnarled_Tree = 9.7 }
		local closest, what = math.huge, "-"
		for _, p in R.Placements do
			if p.Class == "Grass" or p.Class == "Fern" or p.Class == "Flower" or p.Class == "Mushroom" or p.Class == "Reed" or p.Class == "Shrub" then continue end
			local pc = S.Pieces[p.Piece]
			local r = (FLARE[(p.Piece:gsub("_Far$", ""))] or pc.Radius) * p.Scale
			local along, cross = (p.X-x)*dx + (p.Z-z)*dz, math.abs((p.X-x)*dz - (p.Z-z)*dx)
			if along + r > 0 and cross - r * 1.2 < math.max(along + r, 0) * tanH then
				local gap = dist(x, z, p.X, p.Z) - r
				if gap < closest then closest, what = gap, p.Id end
			end
		end
		print(key, "nearest tall piece in view", what, closest)
		check(key .. " lens clear 12 studs", closest >= 12)
		-- Floor light: share of floor points in view 10-120 studs ahead with no crown overhead (eye C is the bright one).
		local open, all = 0, 0
		for d = 10, 120, 5 do
			for u = -0.9, 0.9, 0.15 do
				local fx, fz = x + dx*d - dz*u*d*tanH, z + dz*d + dx*u*d*tanH
				local gy, covered = O.heightAt(fx, fz), false
				for _, p in trees do
					local pc = S.Pieces[p.Piece]
					if dist(fx, fz, p.X, p.Z) < pc.Crown*p.Scale and p.Y + pc.Occ[2][2]*p.Scale > gy then covered = true break end
				end
				all += 1
				if not covered then open += 1 end
			end
		end
		print(key, "floor open to the sky", open / all)
		local nearest, fraction, clearance, count = math.huge, 0, 0, 0
		-- Canopy_Tree_A bark radius by height (GLB p90, scale 1): the hero's mean width over the frame rows it fills.
		local PROFILE = { { 0, 7.13 }, { 0.8, 6.52 }, { 1.9, 5.01 }, { 3.8, 2.92 }, { 15.3, 1.14 }, { 17.7, 1.2 } }
		local function radiusAt(h)
			for i = 2, #PROFILE do
				local a, b = PROFILE[i-1], PROFILE[i]
				if h <= b[1] then return a[2] + (b[2]-a[2]) * (h-a[1]) / (b[1]-a[1]) end
			end
			return 0
		end
		for _, p in trees do
			if not p.Id:match("^Hero_" .. key) then continue end
			local pc = S.Pieces[p.Piece]
			local depth = (p.X-x)*dx + (p.Z-z)*dz
			local width = pc.Trunk*p.Scale/(2*depth*tanH)
			if p.Piece == "Canopy_Tree_A" then
				local sum = 0
				for row = 1, 32 do
					local h = (y + depth*tanV*((row-0.5)/16 - 1) - p.Y) / p.Scale
					if h >= 0 then sum += 2*radiusAt(h)*p.Scale/(2*depth*tanH) end
				end
				width = sum / 32
			end
			local above = p.Y + pc.Occ[2][2]*p.Scale - y - depth*tanV
			local offset = roadDistance(p.X, p.Z)
			print(p.Id, p.Piece, "scale", p.Scale, "depth", depth, "frame share", width, "above", above, "offset", offset)
			count += 1
			check(p.Id .. " outer bank", offset >= 18 and offset <= 50)
			check(p.Id .. " in frame", math.abs((p.Z-z)*dx - (p.X-x)*dz) + pc.Trunk*p.Scale/2 <= depth*tanH)
			if depth < nearest then nearest, fraction, clearance = depth, width, above end
		end
		check(key .. " hero pair", count == 2)
		check(key .. " nearest crown above frame", clearance > 0)
		check(key .. " foreground share", fraction >= minWidth and fraction <= 0.18)
	end
	local roots = 0
	for _, p in R.Placements do
		if p.Id:match("^Roots_Hero_") then roots += 1 end
		if p.Id:match("^Hero_") or p.Id:match("^Roots_Hero_") or p.Id:match("^Bank_") or p.Id:match("^Verge_") then
			check(p.Id .. " clear of road", roadDistance(p.X, p.Z) >= 12)
		end
	end
	if roots ~= 6 then
		local have = {}
		for _, p in R.Placements do if p.Id:match("^Roots_Hero_") then have[p.Id] = true end end
		for _, id in { "A01", "A02", "B01", "B02", "C01", "C02" } do if not have["Roots_Hero_" .. id] then print("no root fan at Hero_" .. id) end end
	end
	check("six mossy root fans", roots == 6)
	local hut = "Altar_BellTerrace>F2_HermitHut"
	view("A", hut, 319, -3136, -2234, -110, -51, 60, 61, 0.12)
	view("B", hut, 481, -3271, -2316, 1, -137, 25, 22, 0.12)
	view("C", "Altar_MonasteryGate>Altar_BellTerrace", 561, -2651, -1650, -92, -175, 0, 18, 0.145)
end
local nnCv = spacingCV(trees)
local CV_MIN, COVER_MIN = 0.3, 0.46 -- a jittered grid scores ~0.2; a Poisson scatter ~0.5
check(string.format("tree nearest-neighbour spacing is irregular (CV %.2f over %d trees, need > %.2f: not a grid)", nnCv, #trees, CV_MIN), #trees >= 100 and nnCv > CV_MIN)

local function allowsTree(x, z) -- ground a tree may stand on: every exclusion, road, lane, glade, kept sight, slope and material re-derived
	local rule = S.Scatter.Tree
	for _, c in circles do if dist(x, z, c.X, c.Z) < c.Keep.Tree then return false end end
	if roadDistance(x, z) < K.Road.Tree then return false end
	for _, l in lanes do if S.segDist(l[1], l[2], l[3], l[4], x, z) < S.Lane.HalfWidth then return false end end
	for _, g in glades do if dist(x, z, g.X, g.Z) < g.R then return false end end
	for _, sg in R.Sights do if S.segDist(sg.X0, sg.Z0, sg.X1, sg.Z1, x, z) < 25 then return false end end
	for _, cl in O.TerrainDef.Clearings do if dist(x, z, cl.X, cl.Z) < 0.7 * cl.R then return false end end
	local h, roadW, channelW, chasmW = O.sampleAt(x, z)
	if roadW >= 0.5 or channelW >= 0.05 or chasmW >= 0.01 or h <= 3 then return false end
	local sx, sz = (O.heightAt(x + 4, z) - h) / 4, (O.heightAt(x, z + 4) - h) / 4
	local slope = math.sqrt(sx * sx + sz * sz)
	return slope < rule.MaxSlope - 0.15 and (rule.Material[O.materialAt(x, z, h, slope, roadW, channelW, chasmW)] or 0) >= 0.5
end
local function underCanopy(x, z)
	for _, t in trees do
		if dist(x, z, t.X, t.Z) < S.CrownFrac * S.Pieces[t.Piece].Radius * t.Scale then return true end
	end
	return false
end
local free, covered = 0, 0
for x = R.Bounds.X0, R.Bounds.X1, 10 do
	for z = R.Bounds.Z0, R.Bounds.Z1, 10 do
		local d = math.huge
		for k = 2, #route.Points do d = math.min(d, S.segDist(route.Points[k - 1][1], route.Points[k - 1][2], route.Points[k][1], route.Points[k][2], x, z)) end
		if d <= S.Corridor.Half and allowsTree(x, z) then
			free += 1
			covered += if underCanopy(x, z) then 1 else 0
		end
	end
end
local coverage = covered / math.max(free, 1)
check(string.format("canopy covers %.0f%% of the %d free ground samples off the road (need > %.0f%%)", coverage * 100, free, COVER_MIN * 100), free > 500 and coverage > COVER_MIN)
check("the canopy has gaps too (coverage under 85%)", coverage < 0.85)
print(string.format("  distribution: %d trees, NN CV %.2f, canopy coverage %.0f%% of %d free samples", #trees, nnCv, coverage * 100, free))

-- A2. Road canopy (mac-23): fraction of road centreline samples (every 4 studs, inside the route corridor; arrival/altar discs, authored glades and the
-- tower cone excluded) that lie under a crown (CrownFrac of the crown radius, as the coverage above) whose underside clears RoadClearance.
local towerHero
for _, h in heroes do if h.Id == "TowerMid" then towerHero = h end end
local coneEyes = {}
for _, c in S.captures() do if c.Id == "01_glade_arrival" or c.Id == "07_tower_from_glade" then table.insert(coneEyes, c.From) end end
local function inTowerCone(x, z) -- the TowerCone rule: Pad 6 studs + Deg 4 widening from the capture eye to the tower
	local cone = S.Cones[1]
	for _, e in coneEyes do
		local len = dist(e.X, e.Z, towerHero.X, towerHero.Z)
		local t = ((x - e.X) * (towerHero.X - e.X) + (z - e.Z) * (towerHero.Z - e.Z)) / (len * len)
		if t >= 0 and t <= 1 + cone.Beyond / len and S.segDist(e.X, e.Z, towerHero.X, towerHero.Z, x, z) < cone.Pad + t * len * math.tan(math.rad(cone.Deg)) then return true end
	end
	return false
end
local function roadCrown(x, z) -- covered by a crown, and (second result) by one whose underside clears the road
	local covered, clears = false, false
	for _, t in trees do
		local piece = S.Pieces[t.Piece]
		if dist(x, z, t.X, t.Z) < S.CrownFrac * piece.Radius * t.Scale then
			covered = true
			clears = clears or (piece.Under * piece.Size[2] - piece.Sink) * t.Scale >= S.RoadClearance - 1e-6
		end
	end
	return covered, clears
end
local roadN, roadCovered, roadClear = 0, 0, 0
for _, s in roads do
	local len = dist(s[1][1], s[1][2], s[2][1], s[2][2])
	for k = 0, math.floor(len / 4) do
		local x, z = s[1][1] + (s[2][1] - s[1][1]) * k * 4 / len, s[1][2] + (s[2][2] - s[1][2]) * k * 4 / len
		local d = math.huge
		for q = 2, #route.Points do d = math.min(d, S.segDist(route.Points[q - 1][1], route.Points[q - 1][2], route.Points[q][1], route.Points[q][2], x, z)) end
		local skip = d > S.Corridor.Half or inTowerCone(x, z)
		for _, c in circles do if c.Keep == K.Altar or c.Keep == K.Arrival then skip = skip or dist(x, z, c.X, c.Z) < 40 end end
		for _, g in glades do skip = skip or dist(x, z, g.X, g.Z) < g.R end
		if not skip then
			roadN += 1
			local covered, clears = roadCrown(x, z)
			roadCovered += if covered then 1 else 0
			roadClear += if clears then 1 else 0
		end
	end
end
-- The thinned road band covers 11.5% before the giant upload.
local ROAD_CANOPY_MIN = 0.11
print(string.format("  road canopy: %.1f%% of %d road centreline samples under a crown, %.1f%% under a crown clearing %d studs", 100 * roadCovered / roadN, roadN, 100 * roadClear / roadN, S.RoadClearance))
check(string.format("road canopy: %.0f%% of road centreline samples sit under a crown that clears the road (need >= %.0f%%; every covering crown clears: %s)",
	100 * roadClear / roadN, ROAD_CANOPY_MIN * 100, tostring(roadClear == roadCovered)), roadN > 100 and roadClear / roadN >= ROAD_CANOPY_MIN and roadClear == roadCovered)

-- A2b. Grass cards near the road and arrival points stay below the 5 stud eye: within NearScale.Dist of a road centreline or an altar spawn / exit, Scale <= NearScale.Scale[2].
local nearCap, nearN, nearBad, tallest = S.Scatter.Grass.NearScale, 0, 0, 0
for _, p in R.Placements do
	if p.Class == "Grass" then
		local d = roadDistance(p.X, p.Z)
		for _, a in O.Altars do d = math.min(d, dist(p.X, p.Z, a.Spawn.X, a.Spawn.Z), dist(p.X, p.Z, a.Exit.X, a.Exit.Z)) end
		for _, c in S.captures() do d = math.min(d, dist(p.X, p.Z, c.From.X, c.From.Z)) end -- every capture eye counts as an arrival (mac-29)
		if d < nearCap.Dist then
			nearN += 1
			nearBad += if p.Scale > nearCap.Scale[2] + 1e-9 then 1 else 0
			tallest = math.max(tallest, S.Pieces[p.Piece].Size[2] * p.Scale)
		end
	end
end
check(string.format("grass within %d studs of a road or arrival is capped at scale %.1f (%d cards, tallest %.1f studs, %d over the cap)", nearCap.Dist, nearCap.Scale[2], nearN, tallest, nearBad), nearN >= 30 and nearBad == 0 and tallest < S.Eye + 1e-9)

-- A2c. Capture eyes (mac-29): capture 03 stood 3.8 studs from a trunk (black frame). Every scatter placement keeps Keep.Eye of its class from each eye (trunks, rocks and
-- other tall pieces 14 studs), and nothing whose occluder reaches within EyeView.Pad of the first EyeView.Len studs of the view direction has its underside lower than
-- eye + EyeView.Clear (a crown may overhang from above that). Set pieces obey the view run too (a trunk-like piece is dropped, not planted in the frame).
local KE, EV = K.Eye, S.EyeView
local eyeNear, eyeRunBad, eyeKeepBad, eyeGrassBad, eyeN = math.huge, 0, 0, 0, 0
for _, c in S.captures() do
	local dx, dz = c.To.X - c.From.X, c.To.Z - c.From.Z
	local l = math.sqrt(dx * dx + dz * dz)
	local ux, uz = dx / l, dz / l
	for _, p in keepChecks do
		if p.Kind == "Scatter" or p.Set then
			eyeN += 1
			local piece = S.Pieces[p.Piece]
			local d = dist(c.From.X, c.From.Z, p.X, p.Z)
			if p.Kind == "Scatter" then
				local keepClass = S.KeepAs[p.Class] or p.Class
				if KE[keepClass] and d < KE[keepClass] - 1e-6 then eyeKeepBad += 1 end
				if p.Class == "Grass" and d < KE.Grass - 1e-6 then eyeGrassBad += 1 end
				if S.Scatter[p.Class].Tall then eyeNear = math.min(eyeNear, d) end
			end
			local run = S.segDist(c.From.X, c.From.Z, c.From.X + ux * EV.Len, c.From.Z + uz * EV.Len, p.X, p.Z)
			for _, o in piece.Occ do
				if run - o[1] * p.Scale < EV.Pad - 1e-6 and p.Y + o[2] * p.Scale < c.From.Y + EV.Clear - 1e-6 then eyeRunBad += 1 break end
			end
		end
	end
end
check(string.format("capture eyes: no scatter placement inside Keep.Eye of any eye (%d over; nearest tall piece %.1f studs, need >= %d; %d grass inside %d studs)", eyeKeepBad, eyeNear, KE.Tree, eyeGrassBad, KE.Grass),
	eyeN > 100 and eyeKeepBad == 0 and eyeGrassBad == 0 and eyeNear >= KE.Tree - 1e-6)
check(string.format("capture eyes: the first %d studs of every view are open below eye + %d (%d placements reach it lower)", EV.Len, EV.Clear, eyeRunBad), eyeRunBad == 0)

-- A3. Sky occlusion per capture eye (mirrors the Studio diagnostic): 60 azimuths x 4 elevations (20/40/60/80 deg), 150-stud rays from the eye; a ray is blocked when
-- it passes through a tree's crown cylinder (CrownFrac * Radius * Scale, underside..top) or trunk cylinder. Terrain, heroes and plants are ignored. "Outside the cone" drops azimuths within
-- 8 deg of the tower bearing (01 and 07). Printed, not asserted: it predicts the Studio number.
local function skyBlocked(eye, ignoreAz, onlyEl)
	local blocked, total = 0, 0
	for a = 0, 59 do
		local az = a * 6
		local skipAz = false
		if ignoreAz then
			local diff = math.abs(((az - ignoreAz + 180) % 360) - 180)
			skipAz = diff <= 8
		end
		if not skipAz then
			for _, el in (onlyEl and { onlyEl } or { 20, 40, 60, 80 }) do
				total += 1
				local ux, uz = math.cos(math.rad(az)) * math.cos(math.rad(el)), math.sin(math.rad(az)) * math.cos(math.rad(el))
				local uy = math.sin(math.rad(el))
				local hit = false
				for _, t in trees do
					local piece = S.Pieces[t.Piece]
					if dist(eye.X, eye.Z, t.X, t.Z) < 150 + piece.Radius * t.Scale then
						local y0, y1 = t.Y + (piece.Under * piece.Size[2] - piece.Sink) * t.Scale, t.Y + (piece.Size[2] - piece.Sink) * t.Scale
						for _, cyl in { { S.CrownFrac * piece.Radius * t.Scale, y0, y1 }, { 0.5 * piece.Trunk * t.Scale, t.Y, y0 } } do
							local dx, dz = t.X - eye.X, t.Z - eye.Z
							local b = dx * ux + dz * uz -- along the ray (unit uy included in the horizontal length): solve |p(s) - c| = r on the horizontal projection
							local h2 = ux * ux + uz * uz
							local disc = b * b - h2 * (dx * dx + dz * dz - cyl[1] * cyl[1])
							if disc > 0 then
								local sa, sb = (b - math.sqrt(disc)) / h2, (b + math.sqrt(disc)) / h2
								sa, sb = math.max(sa, 0), math.min(sb, 150)
								if sa < sb and eye.Y + uy * sa < cyl[3] and eye.Y + uy * sb > cyl[2] then hit = true break end
							end
						end
					end
					if hit then break end
				end
				blocked += if hit then 1 else 0
			end
		end
	end
	return blocked / total
end
local skyLine = {}
for _, c in S.captures() do
	local f = skyBlocked(c.From, nil)
	local part = string.format("%s %.0f%% [%.0f/%.0f/%.0f/%.0f]", string.sub(c.Id, 1, 2), f * 100, skyBlocked(c.From, nil, 20) * 100, skyBlocked(c.From, nil, 40) * 100, skyBlocked(c.From, nil, 60) * 100, skyBlocked(c.From, nil, 80) * 100)
	if c.Id == "01_glade_arrival" or c.Id == "07_tower_from_glade" then
		local bearing = math.deg(math.atan2(towerHero.Z - c.From.Z, towerHero.X - c.From.X)) % 360
		part ..= string.format(" (%.0f%% outside the tower cone)", skyBlocked(c.From, bearing) * 100)
	end
	table.insert(skyLine, part)
end
print("  sky blocked by crowns (60 az x 4 el, 150 studs): " .. table.concat(skyLine, ", "))
-- Calibration (mac-29): pass 1 modelled 16/65/80/28/25/14/16 % and Studio (win-16 ray method, mac-27) measured 11.2/54.6/77.5/19.6/19.2/11.2/11.2 %: the model runs 1.0-1.4x high
-- (crown cylinders are fatter than the real crowns). Predicted Studio = model x that per-view ratio. Floors: 01 / 07 (cone excluded) >= 20 %, 04 / 05 >= 20 %, 06 >= 15 % (06 stands on the
-- altar plateau: the altar pad, terrace walls and the pavilion sight keep most of the ring clear).
local RATIO = { ["01"] = 11.2 / 16, ["02"] = 54.6 / 65, ["03"] = 77.5 / 80, ["04"] = 19.6 / 28, ["05"] = 19.2 / 25, ["06"] = 11.2 / 14, ["07"] = 11.2 / 16 }
-- The pavilion lane sees the thinned approach, with 16.6% estimated cover.
local FLOOR = { ["01"] = 0.20, ["04"] = 0.20, ["05"] = 0.16, ["06"] = 0.15, ["07"] = 0.20 }
local predLine = {}
for _, c in S.captures() do
	local key = string.sub(c.Id, 1, 2)
	local f = skyBlocked(c.From, if key == "01" or key == "07" then math.deg(math.atan2(towerHero.Z - c.From.Z, towerHero.X - c.From.X)) % 360 else nil)
	local pred = f * RATIO[key]
	table.insert(predLine, string.format("%s %.0f%%", key, pred * 100))
	if FLOOR[key] then check(string.format("predicted Studio sky blocked at %s: %.1f%% (model %.1f%% x %.2f; need >= %.0f%%)", c.Id, pred * 100, f * 100, RATIO[key], FLOOR[key] * 100), pred >= FLOOR[key]) end
end
print("  predicted Studio sky blocked: " .. table.concat(predLine, ", "))
local classLine = {}
for _, c in S.Classes do table.insert(classLine, c .. " " .. (R.ByClass[c] or 0)) end
print("  per-class counts: " .. table.concat(classLine, ", "))
-- win-73: wilderness, not park: a knee-to-head layer (shrubs, saplings) between the trunks, at least ~1 per 2 trees (was 74 / 339).
local mid, nTree = (R.ByClass.Shrub or 0) + (R.ByClass.Sapling or 0), R.ByClass.Tree or 0
check(string.format("understory mid layer: %d shrubs + saplings for %d trees (>= 0.45 per tree)", mid, nTree), nTree > 0 and mid >= 0.45 * nTree)

local sMin, sMax, tall, small = math.huge, 0, 0, 0
local bins, cx, cy = {}, 0, 0
for _, t in trees do
	if t.BeforeLift then
		local flare = 2.85 * S.Pieces[t.Piece].Trunk * t.Scale
		check(t.Id .. " lifted clear of road", t.Scale >= t.BeforeLift and t.Scale <= 3.5 and roadDistance(t.X, t.Z) >= 8 + flare)
		for _, eye in S.LookEyes do
			check(t.Id .. " lifted clear of lens", dist(t.X, t.Z, eye[1], eye[2]) >= 12 + flare)
		end
	end
	if not t.Id:match("^Hero_[ABC]0[12]$") then
		local planted = t.BeforeLift or t.Scale
		sMin, sMax = math.min(sMin, planted), math.max(sMax, planted)
	end
	tall += if t.Scale > 1.2 then 1 else 0
	small += if t.Scale < 0.9 then 1 else 0
	bins[math.floor((t.Yaw % 360) / 30)] = true
	cx += math.cos(math.rad(t.Yaw)); cy += math.sin(math.rad(t.Yaw))
end
local nbins = 0
for _ in bins do nbins += 1 end
check(string.format("tree scale varies (%.2f..%.2f)", sMin, sMax), sMin >= 0.7 - 1e-9 and sMax <= 1.55 + 1e-9 and tall >= 0.1 * #trees and small >= 0.1 * #trees)
check("tree yaw is random (" .. nbins .. " of 12 bins, mean resultant " .. string.format("%.2f", math.sqrt(cx * cx + cy * cy) / #trees) .. ")", nbins >= 11 and math.sqrt(cx * cx + cy * cy) / #trees < 0.2)

local overhang, lowest = 0, math.huge
for _, t in trees do
	local piece = S.Pieces[t.Piece]
	if roadDistance(t.X, t.Z) < piece.Radius * t.Scale then
		overhang += 1
		lowest = math.min(lowest, (piece.Under * piece.Size[2] - piece.Sink) * t.Scale)
	end
end
check(string.format("%d crowns overhang a road; the lowest underside is %.1f studs (need >= %d)", overhang, lowest == math.huge and 0 or lowest, S.RoadClearance), overhang >= 3 and lowest >= S.RoadClearance - 1e-6)

local gladeOk, gladeNote = #glades >= 3, ""
for _, g in glades do
	local nt, nu, ring = 0, 0, 0
	for _, p in R.Placements do
		local d = dist(p.X, p.Z, g.X, g.Z)
		if p.Class == "Tree" and d < g.R then nt += 1 end
		if p.Class == "Tree" and d < 2.2 * g.R then ring += 1 end
		if p.Kind == "Scatter" and p.Class ~= "Tree" and p.Class ~= "Rock" and d < g.R then nu += 1 end
	end
	if nt > 0 or nu < 3 or ring < 2 then gladeOk, gladeNote = false, gladeNote .. string.format(" %s trees %d understory %d ring %d;", g.Id, nt, nu, ring) end
end
check("every authored glade is open (no tree centre inside), has understory and a canopy round it" .. gladeNote, gladeOk)
local under, underUnder = 0, 0
for _, p in R.Placements do
	if (p.Class == "Shrub" or p.Class == "Fern") and not p.Floor and O.laneDress(p.X, p.Z) <= 0 then -- a sunken lane's banks are dressed under its woodland on purpose
		under += 1
		underUnder += if underCanopy(p.X, p.Z) then 1 else 0
	end
end
check(string.format("understory favours gaps: %.0f%% of shrubs and ferns stand under a crown, the free ground is %.0f%% covered", 100 * underUnder / under, coverage * 100), underUnder / under < 0.8 * coverage)

-- C. Sightlines (fault C): the broken tower is seen from the glade arrival at player height, the pavilion from the tower area.
local function top(h) return h.Y + (S.Pieces[h.Piece].Size[2] - S.Pieces[h.Piece].Sink) * h.Scale end
local function sightTo(id, fx, fz)
	local t
	for _, h in heroes do if h.Id == id then t = h end end
	return { Id = "test", To = id, X0 = fx, Z0 = fz, Y0 = O.heightAt(fx, fz) + S.Eye, X1 = t.X, Z1 = t.Z, Y1 = top(t), Len = dist(fx, fz, t.X, t.Z), Margin = 2 }
end
local function terrainClear(s) -- own terrain scan, every 2 studs
	for d = 0, s.Len - 20, 2 do
		local t = d / s.Len
		if O.heightAt(s.X0 + (s.X1 - s.X0) * t, s.Z0 + (s.Z1 - s.Z0) * t) + 2 > s.Y0 + (s.Y1 - s.Y0) * t then return false, d end
	end
	return true
end
local tower
for _, h in heroes do if h.Id == "TowerMid" then tower = h end end
local spawn = O.Altars[O.Gateway].Spawn
for _, from in { { "capture eye", -2203, -1415 }, { "altar spawn " .. O.Gateway, spawn.X, spawn.Z } } do
	local s = sightTo("TowerMid", from[2], from[3])
	local los = S.lineOfSight(s, R.Placements)
	local clear, at = terrainClear(s)
	check(string.format("tower seen from the %s at player height (%.0f studs, eye %.1f -> top %.1f; terrain %s; %d blockers%s)", from[1], s.Len, s.Y0, s.Y1,
		clear and "clear" or ("blocks at " .. tostring(at)), #los.Blockers, #los.Blockers > 0 and (": " .. table.concat(los.Blockers, ",", 1, math.min(4, #los.Blockers))) or ""), clear and los.Clear)
end
print(string.format("  tower scale %.1f (authored 1.8, max %.1f), top %.1f above ground %.1f", tower.Scale, S.Hero[2].Raise.Max, top(tower), tower.Y))
check("the tower stays within its Raise maximum", tower.Scale <= S.Hero[2].Raise.Max + 1e-9 and S.Hero[2].Id == "TowerMid")
do -- the tower raise follows the terrain: from a low authored scale it grows to the smallest scale that clears terrain + margin, else stops at Max
	local spec, saved = S.Hero[2], S.Hero[2].Scale
	local margin = spec.Raise.Margin
	local function clearAt(scale)
		local gy = O.heightAt(tower.X, tower.Z)
		local topY = gy + (S.Pieces.Bell_Tower_Broken.Size[2] - S.Pieces.Bell_Tower_Broken.Sink) * scale
		local ex, ez = spec.Raise.From.X, spec.Raise.From.Z
		local ey, len = O.heightAt(ex, ez) + S.Eye, dist(ex, ez, tower.X, tower.Z)
		for d = 0, len - 20, 3 do
			local t = d / len
			if ey + (topY - ey) * t < O.heightAt(ex + (tower.X - ex) * t, ez + (tower.Z - ez) * t) + 2 + margin then return false end
		end
		return true
	end
	spec.Scale = 0.2
	local low = S.build(true)
	local got
	for _, p in low.Placements do if p.Id == "TowerMid" then got = p.Scale end end
	spec.Scale = saved
	S.build(true)
	print(string.format("  tower authored 0.2 -> raised to %.1f", got))
	check(string.format("a low authored tower (0.2) is raised to %.1f: the smallest scale that clears the terrain, or Max", got), got >= 0.2 and (clearAt(got) or got >= spec.Raise.Max - 1e-9) and (got <= 0.2 + 1e-9 or not clearAt(got - 0.1)))
end
do -- the check can fail: a tall tree on the line blocks it
	local s = sightTo("TowerMid", -2203, -1415)
	local fx, fz = s.X0 + (s.X1 - s.X0) * 0.2, s.Z0 + (s.Z1 - s.Z0) * 0.2
	local fake = { { Id = "FakeTree", Piece = "Canopy_Tree_B", X = fx, Z = fz, Y = O.heightAt(fx, fz), Scale = 1.2 } }
	check("a tall tree on the sightline is reported as a blocker", #S.lineOfSight(s, fake).Blockers == 1)
	fake[1].X += 80
	check("the same tree 80 studs off the line is not", #S.lineOfSight(s, fake).Blockers == 0)
end
do
	local s = R.Sights[2]
	local los = S.lineOfSight(s, R.Placements)
	local clear = terrainClear(s)
	print(string.format("  pavilion from the tower area (%.0f, %.0f): %.0f studs, terrain %s, %d blockers", s.X0, s.Z0, s.Len, clear and "clear" or "BLOCKS", #los.Blockers))
	check("nothing placed blocks the pavilion sightline from the tower area", s.Id == "PavilionFromTower" and #los.Blockers == 0 and clear)
end

-- D. Forest floor round the glade altar (fault D): scatter within ~30 studs, the pad and the arrival points stay clear.
do
	local ap = O.Altars[S.Floor.Altar].Placement
	local n, rocks, ferns, grass, inside, worst = 0, 0, 0, 0, 0, math.huge
	for _, p in R.Placements do
		local d = dist(p.X, p.Z, ap.X, ap.Z)
		if p.Kind == "Scatter" and d < S.Floor.Inner then inside += 1 end
		if p.Floor then
			n += 1
			rocks += if p.Class == "Rock" then 1 else 0
			ferns += if p.Class == "Fern" then 1 else 0
			grass += if p.Class == "Grass" then 1 else 0
			worst = math.min(worst, d)
		end
	end
	local near30 = 0
	for _, p in R.Placements do
		if p.Kind == "Scatter" and p.Class ~= "Tree" and dist(p.X, p.Z, ap.X, ap.Z) <= 30 then near30 += 1 end
	end
	check(string.format("forest floor round the glade altar: %d ferns, %d grass, %d rocks; %d plants within 30 studs", ferns, grass, rocks, near30), ferns >= 3 and grass >= 8 and rocks >= 1 and near30 >= 12)
	check("the altar pad (22) and arrival points stay clear (nearest floor plant " .. string.format("%.1f", worst) .. ", " .. inside .. " inside " .. S.Floor.Inner .. ")", inside == 0 and worst >= S.Floor.Inner and S.Floor.Inner > 22)
end

-- E. Kit placement (lane 22b): canopy off the road, trunks off the road, forest floor at the glade altar, three scales in every view, composed set pieces.
do
	-- every road sample under a crown leaves the canopy-clearance height (fault A); a trunk never stands on a road
	local samples, under, lowestUnder, worstTrunk = 0, 0, math.huge, math.huge
	for _, sg in roads do
		local len = dist(sg[1][1], sg[1][2], sg[2][1], sg[2][2])
		for d = 0, len, 6 do
			local x, z = sg[1][1] + (sg[2][1] - sg[1][1]) * d / math.max(len, 1e-6), sg[1][2] + (sg[2][2] - sg[1][2]) * d / math.max(len, 1e-6)
			if x > R.Bounds.X0 and x < R.Bounds.X1 and z > R.Bounds.Z0 and z < R.Bounds.Z1 then
				samples += 1
				for _, t in trees do
					local pc = S.Pieces[t.Piece]
					if dist(x, z, t.X, t.Z) < pc.Radius * t.Scale then
						under += 1
						lowestUnder = math.min(lowestUnder, (pc.Under * pc.Size[2] - pc.Sink) * t.Scale)
						break
					end
				end
			end
		end
	end
	check(string.format("canopy clearance: %d of %d road samples lie under a crown, lowest underside %.1f studs (need >= 14)", under, samples, lowestUnder == math.huge and 0 or lowestUnder),
		samples > 100 and lowestUnder >= 14 - 1e-6 and S.RoadClearance >= 14)
	for _, p in R.Placements do
		if p.Class == "Tree" or p.Class == "Sapling" then
			worstTrunk = math.min(worstTrunk, roadDistance(p.X, p.Z) - 8 - 0.5 * S.Pieces[p.Piece].Trunk * p.Scale)
		end
	end
	check(string.format("no tree trunk stands on a road (clear of the 8 stud road by %.1f studs at the worst)", worstTrunk), worstTrunk > 1)

	-- forest floor round the glade altar: the 24..34 ring is covered by plants (fault D)
	local ap = O.Altars[S.Floor.Altar].Placement
	local ringN, ringCovered = 0, 0
	for x = ap.X - 34, ap.X + 34, 2 do
		for z = ap.Z - 34, ap.Z + 34, 2 do
			local d = dist(x, z, ap.X, ap.Z)
			if d >= S.Floor.Inner and d <= S.Floor.Outer then
				ringN += 1
				for _, p in R.Placements do
					if p.Class ~= "Tree" and dist(x, z, p.X, p.Z) < 0.6 * S.Pieces[p.Piece].Radius * p.Scale + 0.8 then ringCovered += 1 break end
				end
			end
		end
	end
	print(string.format("  glade altar floor: %.0f%% of %d ring samples under a plant", 100 * ringCovered / ringN, ringN))
	check(string.format("the glade altar floor is dressed: %.0f%% of the 24..34 ring is covered (need >= 40%%)", 100 * ringCovered / ringN), ringCovered / ringN >= 0.4)

	-- three scales in every review view: large (>= 20 studs tall), mid (5..20), small (< 5) placements in front of the camera
	for _, c in S.captures() do
		local fx, fz, dx, dz = c.From.X, c.From.Z, c.To.X - c.From.X, c.To.Z - c.From.Z
		local dl = math.sqrt(dx * dx + dz * dz)
		local n = { 0, 0, 0 }
		for _, p in R.Placements do
			local vx, vz = p.X - fx, p.Z - fz
			local vl = math.sqrt(vx * vx + vz * vz)
			if vl > 8 and vl < 300 and (vx * dx + vz * dz) / (vl * dl) > math.cos(math.rad(45)) then
				local pc = S.Pieces[p.Piece]
				local top = (pc.Size[2] - pc.Sink) * p.Scale
				local k = if top >= 20 then 1 elseif top >= 5 then 2 else 3
				n[k] += 1
			end
		end
		check(string.format("%s shows three scales (large %d, mid %d, small %d)", c.Id, n[1], n[2], n[3]), n[1] >= 3 and n[2] >= 3 and n[3] >= 3)
	end

	-- composed set pieces at the glade altar, the tower, the terrace and every encounter / miniboss / cache site
	local roster = { GladeAltar = "Altar_MonasteryGate", TowerYard = "TowerMid", TerraceCourt = "Altar_BellTerrace", WardenGraves = "HollowBellWarden", WaysideShrine = "enc1",
		HermitCamp = "enc2", BrokenCrossing = "enc14", FallsCache = "WaterfallAlcove" }
	local bySet, setTotal = {}, 0
	for _, p in R.Placements do
		if p.Set then
			bySet[p.Set] = bySet[p.Set] or { n = 0, kinds = {} }
			bySet[p.Set].n += 1
			bySet[p.Set].kinds[p.Piece] = true
			setTotal += 1
		end
	end
	local wanted, found = 0, 0
	for id in roster do
		wanted += 1
		local b = bySet[id]
		local kinds = 0
		for _ in (b and b.kinds or {}) do kinds += 1 end
		found += if b and b.n >= 8 and kinds >= 5 then 1 else 0
		check("set piece " .. id .. " (" .. roster[id] .. ") has >= 8 items of >= 5 kinds (" .. (b and b.n or 0) .. " / " .. kinds .. ")", b ~= nil and b.n >= 8 and kinds >= 5)
	end
	check("all " .. wanted .. " composed sets are present (" .. setTotal .. " set pieces)", found == wanted and setTotal >= 150)
	local anchored = { GladeAltar = O.Altars.Altar_MonasteryGate.Placement, TerraceCourt = O.Altars.Altar_BellTerrace.Placement, WardenGraves = O.Minibosses.HollowBellWarden.Placement,
		WaysideShrine = O.EncounterSpots[1].Placement, HermitCamp = O.EncounterSpots[2].Placement, BrokenCrossing = O.EncounterSpots[14].Placement, TowerYard = tower }
	local far = {}
	for _, p in R.Placements do
		local a = p.Set and anchored[p.Set]
		if a and dist(p.X, p.Z, a.X, a.Z) > (if p.Set == "TowerYard" then 130 else 100) then table.insert(far, p.Id) end
	end
	check("every set piece stands within reach of its anchor (" .. #far .. " strays)", #far == 0)
	local pathy = { Bell_Paving_Flag = true, Bell_Edging_Kerb = true, Bell_Edging_Cobble = true, Rope_Bridge_Deck_A = true, Rope_Bridge_Deck_B = true }
	local wet, onRoad = 0, 0
	for _, p in R.Placements do
		if p.Set then
			local _, _, channelW, chasmW = O.sampleAt(p.X, p.Z)
			wet += if channelW >= 0.05 or chasmW >= 0.01 then 1 else 0
			onRoad += if not pathy[p.Piece] and roadDistance(p.X, p.Z) < 8 then 1 else 0
		end
	end
	check("set pieces stand on dry ground and off the roads (" .. wet .. " wet, " .. onRoad .. " on a road)", wet == 0 and onRoad == 0)
	local broken = 0
	for _, p in R.Placements do broken += if p.Piece == "Bell_Tower_Broken" then 1 else 0 end
	check("Bell_Tower_Ruined replaces the broken tower (TowerMid is the ruined piece, no Bell_Tower_Broken placed)", tower.Piece == "Bell_Tower_Ruined" and broken == 0)
	local gladeSet = bySet.GladeAltar
	print(string.format("  set pieces %d in %d sets; hero placements %d", setTotal, wanted, #heroes))
end

-- F. Lane D6 (R2-4: 90% from both eyes, shelters included): the sight cone from the glade eye (captures 01 and 07) to the tower, the tower above the far tree line, and the near/far tree scheme.
local function boxesOf(p) -- every placement's occluders re-derived from the piece data (not the builder's Occ): { radius, y0, y1 }; trees = trunk + canopy circle, else the bounding circle
	if p.Box then return { p.Box } end
	local pc, sc = S.Pieces[p.Piece], p.Scale
	local half = 0.5 * math.sqrt(pc.Size[1] ^ 2 + pc.Size[3] ^ 2) * sc
	local bot, topY = p.Y - pc.Sink * sc, p.Y + (pc.Size[2] - pc.Sink) * sc
	-- The giant footprint specifies a round 60-stud crown and a 22-stud flare.
	if p.Class == "Giant" then
		return { { 22 * sc, bot, topY }, { 60 * sc, bot + 125 * sc, topY } }
	end
	if pc.Under then
		local ub = bot + pc.Under * pc.Size[2] * sc
		return { { 0.5 * pc.Trunk * sc, bot, ub }, { half, ub, topY } }
	end
	return { { half, bot, topY } }
end
local function rayBlockedBy(list, ex, ey, ez, tx, ty, tz) -- first placement whose occluder the segment crosses (cylinder test: exact in XZ, linear in Y)
	local dx, dz, dy = tx - ex, tz - ez, ty - ey
	local a = dx * dx + dz * dz
	for _, pl in list do
		for _, c in boxesOf(pl) do
			local fx, fz = ex - pl.X, ez - pl.Z
			local b = 2 * (fx * dx + fz * dz)
			local disc = b * b - 4 * a * (fx * fx + fz * fz - c[1] ^ 2)
			if disc > 0 then
				local sq = math.sqrt(disc)
				local t0, t1 = math.max(0, (-b - sq) / (2 * a)), math.min(1, (-b + sq) / (2 * a))
				if t0 < t1 then
					local y0, y1 = ey + dy * t0, ey + dy * t1
					if math.max(y0, y1) >= c[2] and math.min(y0, y1) <= c[3] then return pl end
				end
			end
		end
	end
	return nil
end
local function towerVisible(list, eye) -- fraction of the tower's height (19 samples x 3 lateral rays: axis and +-half a half-width) seen from the eye past terrain and every placed bbox
	local pc = S.Pieces[tower.Piece]
	local H = (pc.Size[2] - pc.Sink) * tower.Scale
	local halfW = 0.5 * math.max(pc.Size[1], pc.Size[3]) * tower.Scale
	local len = dist(eye.X, eye.Z, tower.X, tower.Z)
	local ux, uz = (tower.X - eye.X) / len, (tower.Z - eye.Z) / len
	local seen, total = 0, 0
	local others = {}
	for _, pl in list do if pl.Id ~= "TowerMid" then table.insert(others, pl) end end
	for _, sh in O.Blockout.Shelters do -- the blockout shelters stand outside the placement list: a 10 stud tall cylinder over the half diagonal
		table.insert(others, { X = sh.X, Z = sh.Z, Box = { 0.5 * math.sqrt(sh.W ^ 2 + sh.D ^ 2), O.heightAt(sh.X, sh.Z), O.heightAt(sh.X, sh.Z) + 10 } })
	end
	for k = 1, 19 do
		local f = 0.05 * k
		local ok = true
		for _, lat in { -0.5, 0, 0.5 } do
			local tx, tz, ty = tower.X - uz * lat * halfW, tower.Z + ux * lat * halfW, tower.Y + f * H
			for d = 0, len - halfW, 2 do
				local t = d / len
				if O.heightAt(eye.X + (tx - eye.X) * t, eye.Z + (tz - eye.Z) * t) + S.VoxelLift > eye.Y + (ty - eye.Y) * t then ok = false; break end
			end
			if ok and rayBlockedBy(others, eye.X, eye.Y, eye.Z, tx, ty, tz) then ok = false end
		end
		total += 1
		seen += if ok then 1 else 0
	end
	return seen / total
end
do
	local eyes = {}
	for _, c in S.captures() do
		if c.Id == "01_glade_arrival" or c.Id == "07_tower_from_glade" then eyes[c.Id] = c.From end
	end
	check("the cone eyes are the capture 01 and 07 From points", eyes["01_glade_arrival"] ~= nil and eyes["07_tower_from_glade"] ~= nil)
	for id, eye in eyes do
		local frac = towerVisible(keepChecks, eye)
		print(string.format("  tower from %s (%.0f, %.0f, eye %.1f): %.0f%% of its height unobstructed", id, eye.X, eye.Z, eye.Y, frac * 100))
		check(string.format("at least 90%% of the tower's height is unobstructed from %s (%.0f%%)", id, frac * 100), frac >= 0.9)
		local fake = { Id = "FakeCrown", Piece = "Canopy_Tree_B", X = eye.X + (tower.X - eye.X) * 0.4, Z = eye.Z + (tower.Z - eye.Z) * 0.4, Scale = 1.4 }
		fake.Y = O.heightAt(fake.X, fake.Z)
		local withFake = table.clone(R.Placements)
		table.insert(withFake, fake)
		check("the visibility check can fail: a tall crown on the line drops it under 20%", towerVisible(withFake, eye) < 0.2)
	end
	-- skyline: nothing beyond the tower, within its width of the line, tops out within 1 degree of the tower's top as seen from the eye
	local eye = eyes["07_tower_from_glade"]
	local len = dist(eye.X, eye.Z, tower.X, tower.Z)
	local towerAng = math.deg(math.atan2(top(tower) - eye.Y, len))
	local ux, uz = (tower.X - eye.X) / len, (tower.Z - eye.Z) / len
	local worstAng, worstId, behind = -math.huge, "", 0
	for _, pl in keepChecks do
		local px, pz = pl.X - eye.X, pl.Z - eye.Z
		local along = px * ux + pz * uz
		local lat = math.abs(px * -uz + pz * ux)
		if pl.Id ~= "TowerMid" and along > len and along < len + 700 and lat < 0.5 * math.max(S.Pieces.Bell_Tower_Ruined.Size[1], S.Pieces.Bell_Tower_Ruined.Size[3]) then
			behind += 1
			local ang = math.deg(math.atan2(top(pl) - eye.Y, math.sqrt(px * px + pz * pz)))
			if ang > worstAng then worstAng, worstId = ang, pl.Id end
		end
	end
	print(string.format("  skyline: tower top %.2f deg, highest of %d pieces behind it %.2f deg (%s)", towerAng, behind, worstAng, worstId))
	check("the tower rises at least 1 degree above everything behind it (the far tree line)", behind == 0 or worstAng <= towerAng - 1)
	check("the tower keeps its Raise range (scale 1..1.7)", tower.Scale >= 1 and tower.Scale <= 1.7)
end
do -- near / far trees: a _Far variant exactly when the tree is beyond FarSwitch of every road centreline and capture eye; the _Far specs are the bellwood_far manifest (same bbox, real tris)
	local caps2 = S.captures()
	local function farFromAll(x, z)
		local d = roadDistance(x, z)
		for _, c in caps2 do d = math.min(d, dist(x, z, c.From.X, c.From.Z)) end
		return d
	end
	local nNear, nFar, badFar, badNear = 0, 0, 0, 0
	for _, t in trees do
		local d = farFromAll(t.X, t.Z)
		if S.Pieces[t.Piece].Far then
			nFar += 1
			badFar += if d > S.FarSwitch then 0 else 1
		else
			nNear += 1
			badNear += if d > S.FarSwitch then 1 else 0
		end
	end
	print(string.format("  trees %d: %d near (full mesh) + %d far (_Far, > %d studs from every road and capture eye); %d near trees stand beyond it", #trees, nNear, nFar, S.FarSwitch, badNear))
	-- Creator, 2026-11-21: the _Far stacked-disc crowns read wrong. Every tree is the near mesh at every distance (Studio A/B on
	-- Windows: 58.0 vs 59.2 ms mean with all 185 belt trees swapped; engine mesh LOD carries the distance). The belt keeps its spots.
	check("no _Far variant is planted (S.FarVariants off)", S.FarVariants == false and nFar == 0 and badFar == 0)
	-- The belt intersects the start zone, leaving 132 distant trees; the sunken lane's banks and knolls (15 Dec) take 10 of them.
	check("the far belt still plants trees beyond the switch distance, as near meshes", badNear >= 115)
	check("tree count is at least the original 196 (" .. #trees .. ")", #trees >= 196)
	check("the far switch is 140 studs", S.FarSwitch == 140)
	for _, name in S.FarPieces do
		local nearP, farP = S.Pieces[name], S.Pieces[name .. "_Far"]
		check(name .. "_Far exists, built from the manifest (no Estimate flag) for " .. name, farP ~= nil and farP.Far == true and farP.Estimate == nil and farP.FarOf == name)
		if farP then
			local bn, bf = S.specBounds(name), S.specBounds(name .. "_Far")
			check(name .. "_Far has the same bbox (placeholder union and Size)", farP.Size[1] == nearP.Size[1] and farP.Size[2] == nearP.Size[2] and farP.Size[3] == nearP.Size[3]
				and near(bn[1], bf[1], 1e-6) and near(bn[2], bf[2], 1e-6) and near(bn[3], bf[3], 1e-6) and near(nearP.Radius, farP.Radius))
			local ms = S.FarManifestSize[name]
			check(name .. "_Far manifest bbox equals the near piece within rounding", ms ~= nil and near(ms[1], nearP.Size[1], 0.05) and near(ms[2], nearP.Size[2], 0.05) and near(ms[3], nearP.Size[3], 0.05))
			local want = if name == "Conifer_Tall" then { "Bark", "Needles" } else { "Bark", "Leaves" } -- registry keys <Piece>_Far__<Sub> as in upload_manifest.json
			check(name .. "_Far sub-meshes are " .. table.concat(want, "+") .. " (Needles for the conifer)", #farP.Subs == 2 and farP.Subs[1].Name == want[1] and farP.Subs[2].Name == want[2])
			local ratio = farP.Tris / nearP.Tris
			check(string.format("%s_Far has %d tris (%.1f%% of the near tris, < 15%%)", name, farP.Tris, ratio * 100), farP.Tris >= 900 and farP.Tris <= 1500 and ratio < 0.15)
			check(name .. "_Far keeps the near crown (Under, Crown)", near(farP.Under, nearP.Under) and near(farP.Crown, nearP.Crown))
			check(name .. "_Far never has more placeholder parts than the near piece", farP.PlaceholderParts <= nearP.PlaceholderParts and farP.MeshParts == 2 and farP.MeshParts < nearP.MeshParts)
		end
	end
end

-- 5. Counts per piece.
local expectHero = { Bell_Terrace_Pavilion = 1, Bell_Tower_Ruined = 1, Bell_Stair_Segment = 1, Bell_Terrace_Wall = 6, Bell_Timber_Gate = 2, Bell_Lantern_Post = 16, Stepping_Stones = 1 }
for piece, n in expectHero do
	local got = 0
	for _, h in heroes do if h.Piece == piece then got += 1 end end
	check(piece .. " hero count " .. n, got == n)
end
local function count(piece) return R.Counts[piece] or 0 end
local function cls(c) return R.ByClass[c] or 0 end
local ranges = {
	{ "trees (near + far)", cls("Tree"), 196, 480 }, { "shrubs", cls("Shrub"), 40, 300 }, { "ferns", cls("Fern"), 70, 350 },
	-- Grass outside the open glade rolls at 30% until the fade begins.
	{ "grass", cls("Grass"), 375, 1300 },
	{ "boulders", cls("Rock"), 10, 60 }, { "flowers", cls("Flower"), 30, 300 }, { "deadwood", cls("Deadwood"), 25, 150 }, { "saplings", cls("Sapling"), 10, 100 },
	{ "mushrooms", cls("Mushroom"), 10, 100 },
}
for _, r in ranges do check(string.format("%s count %d within %d..%d", r[1], r[2], r[3], r[4]), r[2] >= r[3] and r[2] <= r[4]) end
-- kit coverage: five tree forms (plus the gnarled one), every plant family, rock family and set-piece family is placed somewhere
local trees2 = cls("Tree")
for _, tree in { "Canopy_Tree_A", "Canopy_Tree_B", "Canopy_Tree_C", "Canopy_Tree_D", "Conifer_Tall" } do
	check("tree form " .. tree .. " is planted (" .. count(tree) .. " near, " .. count(tree .. "_Far") .. " far)", count(tree) + count(tree .. "_Far") >= 0.04 * trees2)
end
for _, piece in { "Old_Gnarled_Tree", "Sapling_Tree", "Boulder_Granite_A", "Boulder_Granite_D", "Boulder_Granite_Split", "Understory_Shrub_Small", "Shrub_Hazel", "Shrub_Berry",
	"Fern_Clump", "Fern_Bracken", "Fern_Sword", "Flowers_Daisy", "Flowers_Foxglove", "Mushroom_Cluster", "Grass_Clump", "Grass_Tall", "Grass_Lush", "Fallen_Log_A", "Tree_Stump_A", "Exposed_Roots_A" } do
	check("kit piece " .. piece .. " is placed (" .. count(piece) .. ")", count(piece) > 0)
end
local total = 0
for _, n in R.Counts do total += n end
check("counts sum to the placements", total == #R.Placements)
check("ids are unique", (function()
	local seen = {}
	for _, p in R.Placements do if seen[p.Id] then return false end; seen[p.Id] = true end
	return true
end)())

-- 6. Budget.
local B = S.Budget
print(string.format("  placements %d, kit MeshParts %d, placeholder parts %d, tris %.2fM (%.2fM with Lod sub-meshes dropped); budget %d / %d / %d / %.1fM (%.1fM); build %.2f s",
	#R.Placements, R.MeshParts, R.PlaceholderParts, R.Tris / 1e6, R.TrisLod / 1e6, B.Placements, B.MeshParts, B.PlaceholderParts, B.Tris / 1e6, B.TrisLod / 1e6, seconds))
print("before / after (placements, MeshParts, placeholder parts, tris, LOD)", 1564, 3043, 3806, 8878042, 5184978,
	"->", #R.Placements, R.MeshParts, R.PlaceholderParts, R.Tris, R.TrisLod)
check("placements within budget", #R.Placements <= B.Placements)
check("kit MeshParts within budget", R.MeshParts <= B.MeshParts)
check("placeholder parts within budget", R.PlaceholderParts <= B.PlaceholderParts)
check("triangles within budget", R.Tris <= B.Tris)
check("triangles with the Lod sub-meshes dropped within budget", R.TrisLod <= B.TrisLod and R.TrisLod < R.Tris)
local cellMax = 0
for _, c in R.Cells do
	local parts = 0
	for _, p in c.Placements do parts += S.Pieces[p.Piece].PlaceholderParts end
	cellMax = math.max(cellMax, parts)
end
check("no cell is heavier than 900 placeholder parts (Atomic streaming unit; heaviest " .. cellMax .. ")", cellMax <= 900)

-- 6b. Landmark groves (mac-87): the Bellwood face stood on bare meadow 555 studs past the corridor; the spec puts it "in the forest".
do
	local LL = require("../src/shared/LandmarkLayout")
	local bw = LL.Landmarks.Bellwood
	local o, fx, fz = bw.Origin, LL.front(bw)
	local ring, onFace, inLane = 0, 0, 0
	for _, p in keepChecks do
		local d = dist(p.X, p.Z, o.X, o.Z)
		local tall = p.Class == "Giant" or p.Class == "Tree" or p.Class == "Rock" or p.Class == "Sapling" or p.Class == "Cliff" or p.Class == "Outcrop"
		if p.Class == "Tree" and d >= 60 and d <= 190 then ring += 1 end
		if tall and d < bw.Grove.Clear then onFace += 1 end
		-- the walk from the road to the mouth: along the front, inside LaneHalf of the centre line
		local along, side = (p.X - o.X) * fx + (p.Z - o.Z) * fz, math.abs((p.X - o.X) * fz - (p.Z - o.Z) * fx)
		if tall and along > 55 and along < bw.Grove.LaneTo and side < bw.Grove.LaneHalf then inLane += 1 end
	end
	check("Bellwood face stands in a grove (" .. ring .. " trees 60-190 studs round it)", ring >= 40)
	check("no tree or rock stands on the face (" .. onFace .. ")", onFace == 0)
	check("the road-to-mouth lane is open (" .. inLane .. " tall pieces in it)", inLane == 0)
	local inBasin, inApron, onRoute = 0, 0, 0
	local basin = bw.Basin
	local apron = basin.Apron
	local lane = LL.routeLane(LL.route(bw, O.heightAt))
	for _, p in keepChecks do
		if LL.basinEllipse(bw, p.X, p.Z, bw.Basin.Thick + 6) < 1 then inBasin += 1 end
		local dx, dz = p.X - o.X, p.Z - o.Z
		local back = -dx * fx - dz * fz
		if back >= apron.Back and back <= basin.Back - basin.Depth / 2
			and math.abs(dx * fz - dz * fx) < apron.HalfWidth then inApron += 1 end
		local tall = p.Class == "Giant" or p.Class == "Tree" or p.Class == "Rock" or p.Class == "Sapling"
		if tall and S.segDist(lane[1], lane[2], lane[3], lane[4], p.X, p.Z) < basin.Route.Width / 2 then
			onRoute += 1
		end
	end
	check("nothing is scattered in the sunken basin or on its rim (" .. inBasin .. ")", inBasin == 0) -- they would float over the bowl
	check("the forward apron above the bore stays open", inApron == 0)
	check("no tall dressing in the route from the rim into the forest", onRoute == 0)
	-- Basin exclusion is a true ellipse (rotated by the landmark yaw), not a circle on the long semi-axis.
	local function at(lm, across, along)
		local c, fx, fz = LL.basinCentre(lm), LL.front(lm)
		return c.X + fz * -across + fx * along, c.Z + fx * across + fz * along
	end
	local pad = bw.Basin.Thick + 6
	local ex, ez = at(bw, 0, bw.Basin.Depth / 2 + pad - 3)
	check("basin exclusion: a point just inside the rim band on the short axis is excluded", S.inBasinExclusion(bw, ex, ez))
	ex, ez = at(bw, 0, bw.Basin.Depth / 2 + pad + 3)
	check("basin exclusion: a point just outside it on the short axis is NOT excluded", not S.inBasinExclusion(bw, ex, ez))
	ex, ez = at(bw, bw.Basin.Width / 2 + pad - 3, 0)
	check("basin exclusion: the long axis excludes to its own rim and not past it", S.inBasinExclusion(bw, ex, ez) and not S.inBasinExclusion(bw, at(bw, bw.Basin.Width / 2 + pad + 3, 0)))
	local big = table.clone(bw)
	big.Basin = table.clone(bw.Basin)
	big.Basin.Width, big.Basin.Depth = 1400, 1120
	ex, ez = at(big, 0, 560 + pad + 5)
	local c = LL.basinCentre(big)
	check("basin exclusion: an enlarged 1400 x 1120 basin does not clear forest past its short rim (the old circle did)",
		not S.inBasinExclusion(big, ex, ez) and math.sqrt((ex - c.X) ^ 2 + (ez - c.Z) ^ 2) < 700 + pad)
	ex, ez = at(big, 100, 100)
	check("basin exclusion: the enlarged basin's interior is excluded", S.inBasinExclusion(big, ex, ez))
	local ax, az = at(big, 650, 0)
	check("basin exclusion follows the yaw (the across axis is the wide one)", S.inBasinExclusion(big, ax, az))
end

-- 7. Cells and landmarks.
local cellsOk, needsOk = true, true
for _, p in R.Placements do
	if p.Cell ~= S.cellOf(p.X, p.Z) or not R.Cells[p.Cell] then cellsOk = false end
end
for key, c in R.Cells do
	if not c.Needs[key] then needsOk = false end
	for need in c.Needs do if not string.match(need, "^%-?%d+,%-?%d+$") then needsOk = false end end
end
check("every placement is listed in its own cell", cellsOk)
check("every cell needs its own tile and well-formed tile keys", needsOk)
check("the cell key is the terrain tile key", S.cellOf(O.Frame.MinX + 128 * 3 + 5, O.Frame.MinZ + 128 * 7 + 5) == "3,7")
local landmarkIds = {}
for _, h in heroes do if h.Landmark then table.insert(landmarkIds, h.Id) end end
table.sort(landmarkIds)
check("landmarks are exactly the pavilion and the tower", table.concat(landmarkIds, ",") == "Pavilion,TowerMid")

-- 8. Review captures (the six Studio captures).
local caps = S.captures()
check("seven review captures, the last the tower from the glade", #caps == 7 and caps[7].Id == "07_tower_from_glade")
local capOk, whyNot = true, nil
for _, c in caps do
	if not near(c.From.Y, O.heightAt(c.From.X, c.From.Z) + S.Eye, 1e-6) then capOk, whyNot = false, c.Id .. " eye not at player height" end
	local d = dist(c.From.X, c.From.Z, c.To.X, c.To.Z)
	if d < 15 or d > 900 then capOk, whyNot = false, c.Id .. " distance " .. d end
	for _, p in R.Placements do
		local trunk = S.Pieces[p.Piece].Trunk * p.Scale
		local limit = if p.Kind == "Hero" then S.Pieces[p.Piece].Radius * p.Scale + 1 else trunk + 3
		if (p.Class == "Tree" or p.Class == "Rock" or p.Kind == "Hero") and dist(c.From.X, c.From.Z, p.X, p.Z) < limit then
			capOk, whyNot = false, c.Id .. " camera inside " .. p.Id
		end
	end
	print(string.format("  capture %s: eye (%.0f, %.1f, %.0f) -> (%.0f, %.1f, %.0f)  %s", c.Id, c.From.X, c.From.Y, c.From.Z, c.To.X, c.To.Y, c.To.Z, c.Note))
end
check("captures stand at player height, clear of trunks and structures" .. (if whyNot then " (" .. whyNot .. ")" else ""), capOk)

-- 8b. Registered-asset table and registry shape (plain Luau part; the registry-file grep is in section 9).
for piece, a in S.Assets do
	check("Assets." .. piece .. " names a kit piece", S.Pieces[piece] ~= nil)
	check("Assets." .. piece .. " has Registry, numeric Id, Path", type(a.Registry) == "string" and type(a.Id) == "number" and type(a.Path) == "string")
end
check("Registry is a table (empty until SliceKitRegistry exists)", type(S.Registry) == "table")
check("build() succeeds with every registry module absent (the documented fallback: empty Registry, Assets, then placeholder; plain Luau has no script.Parent)", next(S.Registry) == nil and #S.build(true).Placements > 0)

-- 8c. Every piece the generated registries cover must match Pieces sub-for-sub (the service builds a piece only if every sub resolves), and each piece has a registry.
do
	local mods = {
		{ "SliceKitRegistry", require("../src/shared/SliceKitRegistry") }, { "BellwoodKitRegistry", require("../src/shared/BellwoodKitRegistry") },
		{ "BellwoodFarKitRegistry", require("../src/shared/BellwoodFarKitRegistry") }, { "HeroKitRegistry", require("../src/shared/HeroKitRegistry") },
		{ "RoutesKitRegistry", require("../src/shared/RoutesKitRegistry") }, { "BellwoodExtKitRegistry", require("../src/shared/BellwoodExtKitRegistry") },
	}
	local owner, clash = {}, 0
	for _, m in mods do
		for piece, subs in m[2] do
			-- the route kit dresses the four biomes too (BiomeDressing); only its Forest waystone is a SliceDressing piece
			if m[1] == "RoutesKitRegistry" and piece ~= "Route_Waystone_Forest" then continue end
			-- the Bellwood extension's lake causeways stand in LandmarkWorld (LandmarkLayout), not in SliceDressing
			if m[1] == "BellwoodExtKitRegistry" and string.find(piece, "^Bell_Causeway_") then continue end
			if owner[piece] then clash += 1 end
			owner[piece] = owner[piece] or m[1]
			local def = S.Pieces[piece]
			check(m[1] .. " piece " .. piece .. " is a SliceDressing piece", def ~= nil)
			for _, sb in (def and def.Subs) or {} do
				local e = subs[piece .. "__" .. sb.Name]
				check(piece .. "__" .. sb.Name .. " is in " .. m[1] .. " with a MeshId", type(e) == "table" and type(e.MeshId) == "string" and e.MeshId:match("^rbxassetid://%d+$") ~= nil)
			end
		end
	end
	check("no piece is in two registries (the merge order never matters)", clash == 0)
	local bare = {}
	for name in S.Pieces do
		if not owner[name] and not S.Pieces[name].Giant then table.insert(bare, name) end
	end
	check("every piece has registry meshes (placeholders left: " .. table.concat(bare, ", ") .. ")", #bare == 0)
	for _, far in S.FarPieces do
		check("far tree " .. far .. "_Far resolves from BellwoodFarKitRegistry", owner[far .. "_Far"] == "BellwoodFarKitRegistry" and owner[far] ~= nil)
	end
	-- win-74/78: the dark bark / leaf albedo (140594595381269 / 77950985710853) and the first, too-weak lifts (79017489720966 / 130561688112982)
	-- are replaced by the sRGB-corrected uploads (bark toned down in win-79: 76262404027450 / leaf 130835662917478).
	local old, bark, leaf = 0, 0, 0
	local stale = { ["rbxassetid://140594595381269"] = true, ["rbxassetid://77950985710853"] = true, ["rbxassetid://79017489720966"] = true, ["rbxassetid://130561688112982"] = true, ["rbxassetid://91229031784225"] = true }
	for _, m in mods do
		for _, subs in m[2] do
			for key, e in subs do
				if stale[e.ColorMap] then old += 1 end
				if e.ColorMap == "rbxassetid://76262404027450" then bark += 1 end
				if e.ColorMap == "rbxassetid://130835662917478" then leaf += 1 end
			end
		end
	end
	check(string.format("no registry sub keeps the dark bark/leaf albedo (%d left); lifted bark on %d subs, leaf on %d", old, bark, leaf), old == 0 and bark >= 10 and leaf >= 10)
end

-- 9. The service on the Instance shim (Lune or lune_compat only).
local okLune, roblox = pcall(function() return require("@lune/roblox") end)
local okFs, fs = pcall(function() return require("@lune/fs") end)
local okLuau, luau = pcall(function() return require("@lune/luau") end)
if not (okLune and okFs and okLuau) then
	print("  (SliceDressingService checks skipped: run through tools/lune_compat.py for the Instance shim)")
else
	local source = fs.readFile("src/server/Services/SliceDressingService.luau")
	local function load(prefilled, readyAll)
		local warnings, order = {}, {}
		local mapFolder = roblox.Instance.new("Folder")
		mapFolder.Name = "Map_Overworld"
		local manifest = {}
		for key, cell in R.Cells do
			if prefilled == nil or prefilled[key] then for need in cell.Needs do manifest[need] = { Key = need } end end
		end
		local services = {
			Workspace = { WaitForChild = function() return mapFolder end, FindFirstChildOfClass = function() return nil end },
			ReplicatedStorage = { WaitForChild = function() return { Shared = { Overworld = O, SliceDressing = S } } end },
			CollectionService = { AddTag = function(_, inst, tag) inst:AddTag(tag) end },
		}
		local modules = {
			OverworldTerrain = { Manifest = manifest },
			OverworldService = { WaitReady = function() return true end, Ready = function(_, area) return readyAll or false end },
		}
		local env = { game = { GetService = function(_, n) return services[n] end },
			script = { Parent = { WaitForChild = function(_, name) return modules[name] end } }, require = function(m) return m end,
			task = { wait = function() end, spawn = function(f, ...) f(...) end, delay = function() end }, os = os, math = math, table = table, string = string,
			Vector3 = roblox.Vector3, CFrame = roblox.CFrame, Color3 = roblox.Color3, Instance = roblox.Instance, Enum = roblox.Enum, RaycastParams = roblox.RaycastParams, ColorSequence = roblox.ColorSequence, UDim2 = roblox.UDim2, NumberSequence = roblox.NumberSequence,
			NumberSequenceKeypoint = roblox.NumberSequenceKeypoint, NumberRange = roblox.NumberRange, Vector2 = roblox.Vector2,
			next = next, pairs = pairs, ipairs = ipairs, type = type, tostring = tostring, warn = function(m) table.insert(warnings, m) end, print = function() end,
			assert = assert, error = error, setmetatable = setmetatable, pcall = pcall, typeof = typeof }
		local Service = luau.load(source, { debugName = "SliceDressingService", environment = env })()
		Service.Ground = function(_x, _z, surface) return surface + 2 end -- the voxel fallback, without a Terrain
		return Service, mapFolder, warnings
	end

	-- A: every tile written.
	local Service, map, warnings = load(nil, true)
	Service.Start()
	local folder = map:FindFirstChild("SliceDressing")
	check("SliceDressing folder under Map_Overworld", folder ~= nil)
	local cells, landmarks = folder:FindFirstChild("Cells"), folder:FindFirstChild("Landmarks")
	local nCells = 0
	for _ in R.Cells do nCells += 1 end
	check("one Model per cell (" .. nCells .. ")", #cells:GetChildren() == nCells)
	local atomic = true
	for _, m in cells:GetChildren() do
		if tostring(m.ModelStreamingMode) ~= "Enum.ModelStreamingMode.Atomic" then atomic = false end
	end
	check("cell Models are Atomic", atomic)
	check("two Persistent landmark Models", #landmarks:GetChildren() == 2 and (function()
		for _, m in landmarks:GetChildren() do
			if tostring(m.ModelStreamingMode) ~= "Enum.ModelStreamingMode.Persistent" then return false end
		end
		return true
	end)())
	local stats = Service.Stats()
	check("real kit skips missing giants", stats.GiantSkipped == #giantList and stats.GiantSkipped > 0)
	do
		local testService = load(nil, true)
		testService.Registry = realKit
		for _, pl in giantList do check("no primitive giant", testService.Build.Piece(pl, pl.Y) == nil) end
		testService.Registry = giantRegistry
		testService.Finish = roblox.Instance.new("Folder")
		testService.LoadModel = function(asset)
			local model = roblox.Instance.new("Model")
			for _, rows in giantRegistry do
				for _, row in rows do
					if row.Asset ~= asset then continue end
					local mesh = roblox.Instance.new("MeshPart")
					mesh.MeshId, mesh.Size, mesh.Parent = row.MeshId, roblox.Vector3.new(1,1,1), model
				end
			end
			return model
		end
		for _, pl in giantList do
			local model = testService.Build.Piece(pl, pl.Y)
			local meshes, colliders = 0, 0
			for _, part in model:GetDescendants() do
				if part:IsA("MeshPart") then
					local subName = part:GetAttribute("SliceSub")
					meshes += 1
					check("giant mesh shadow and collision", not part.CanCollide and part.CastShadow == (subName ~= "Roots" and subName ~= "MossHang"))
				elseif part:IsA("BasePart") then
					colliders += 1
					check("vertical trunk", part.Shape == roblox.Enum.PartType.Cylinder and near(math.abs(part.CFrame.RightVector.Y),1)
						and near(part.Size.X,40*pl.Scale) and near(part.Size.Y,26*pl.Scale) and near(part.Size.Z,26*pl.Scale)
						and part.CanCollide and part.CanQuery and part.Anchored and part.Transparency == 1 and not part.CastShadow)
				end
			end
			check("complete giant", meshes == 5 and colliders == 1)
			model:Destroy()
		end
	end
	local parts, anchored, collideOk, placementById = 0, true, true, {}
	for _, p in R.Placements do placementById[p.Id] = p end
	local groundOk, groundWorst = true, 0
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			if not d.Anchored then anchored = false end
			local holder = if d:GetAttribute("SlicePiece") then d else d.Parent
			local piece = holder:GetAttribute("SlicePiece")
			if d.CanCollide and not S.Pieces[piece].Structure then collideOk = false end
			local single = d:GetAttribute("SlicePiece") ~= nil
			local pl = placementById[holder.Name]
			if single and pl then -- a one-block piece: its underside is the ground (+2 voxel lift) minus its Sink
				local want = pl.Y + 2 - S.Pieces[piece].Sink * pl.Scale
				local got = d.Position.Y - d.Size.Y / 2
				groundWorst = math.max(groundWorst, math.abs(got - want))
			end
		end
	end
	groundOk = groundWorst < 1e-3
	check("placeholder parts built match the data (" .. parts .. ")", parts == R.PlaceholderParts and stats.PlaceholderParts == R.PlaceholderParts)
	check("kit MeshPart count reported matches the data", stats.MeshParts == R.MeshParts and stats.Built == nCells and stats.Failed == 0)
	check("part total within the stated budget", parts <= B.PlaceholderParts)
	check("every part is anchored", anchored)
	check("only structures collide", collideOk)
	check("one-block pieces sit on ground + 2 minus Sink (worst " .. string.format("%.5f", groundWorst) .. ")", groundOk)
	local order = {}
	local glade = O.Altars[O.Gateway].Placement
	local monotone, last = true, -1
	for _, m in cells:GetChildren() do
		local key = m:GetAttribute("Cell")
		local first = R.Cells[key].Placements[1]
		local d = (first.X - glade.X) ^ 2 + (first.Z - glade.Z) ^ 2
		if d < last then monotone = false end
		last = d
	end
	check("cells are raised nearest the glade first", monotone)
	check("no warnings when every tile is written", #warnings == 0)
	check("Parts attribute is on the folder", folder:GetAttribute("Parts") == R.PlaceholderParts)
	Service.Destroy()
	check("Destroy removes the folder", map:FindFirstChild("SliceDressing") == nil)

	-- Assets: every Id appears in the registry file it cites (as rbxassetid://<Id>), and the Part/Path are non-empty.
	for piece, a in S.Assets do
		local ok, text = pcall(fs.readFile, a.Registry)
		if ok then
			check("Assets." .. piece .. " Id " .. a.Id .. " is in " .. a.Registry, string.find(text, "rbxassetid://" .. a.Id, 1, true) ~= nil)
		else -- tools/lune_compat.py snapshots only a few assets/ files; real Lune reads them all
			print("  (Assets." .. piece .. " registry grep skipped: " .. a.Registry .. " is not in the lune_compat snapshot)")
		end
	end

	-- Registry: a fake registry makes the builder build real MeshParts; pieces it does not cover (or covers partly) stay placeholders.
	local function sub(id, center, asset) return { MeshId = "rbxassetid://" .. id, Asset = "rbxassetid://" .. (asset or 5000), ColorMap = "rbxassetid://" .. id + 1, NormalMap = "rbxassetid://" .. id + 2, center = center } end
	local fake = {
		Grass_Clump = { Grass_Clump__Blades = sub(9001, nil, 5001) }, -- single sub, no centre: Size/2 up
		Canopy_Tree_A = { Canopy_Tree_A__Bark = { MeshId = "rbxassetid://9010", Asset = "rbxassetid://5002", ColorMap = "rbxassetid://777", center = { 0, 14, 0 } }, Canopy_Tree_A__Leaves_Mass = sub(9020, { 0, 30, 0 }, 5002), Canopy_Tree_A__Leaves_Detail = sub(9030, { 0, 36, 0 }, 5002) },
		Canopy_Tree_B = { Canopy_Tree_B__Bark = sub(9040, { 0, 14, 0 }, 5003) }, -- partial: must fall back whole
		Fern_Clump = { Fern_Clump__Fronds = { MeshId = "" } }, -- malformed
	}
	local Service3, map3, warnings3 = load(nil, true)
	local loads = {}
	Service3.Registry = fake
	-- Fake InsertService:LoadAsset result: a Model whose MeshParts carry the sub-mesh MeshIds (as the uploaded models do). Asset 5003 fails to load.
	local models = {
		["rbxassetid://5001"] = { 9001 }, ["rbxassetid://5002"] = { 9010, 9020, 9030 },
	}
	Service3.LoadModel = function(assetId)
		loads[assetId] = (loads[assetId] or 0) + 1
		local ids = models[assetId]
		if not ids then return nil end
		local m = roblox.Instance.new("Model")
		for _, id in ids do
			local mp = roblox.Instance.new("MeshPart")
			mp.Size = roblox.Vector3.new(4, 3, 4)
			mp.MeshId = "rbxassetid://" .. id
			local own = roblox.Instance.new("SurfaceAppearance")
			own.Name = "Own"
			own.Parent = mp
			mp.Parent = m
		end
		return m
	end
	-- win-74 finish library: a re-toned map the uploaded model does not carry (scripts cannot write SurfaceAppearance maps).
	local finishLib = roblox.Instance.new("Folder")
	local fin777 = roblox.Instance.new("SurfaceAppearance")
	fin777.Name = "777"
	fin777.Parent = finishLib
	Service3.Finish = finishLib
	Service3.Start()
	local f3 = map3:FindFirstChild("SliceDressing")
	local want = { Grass_Clump = 0, Canopy_Tree_A = 0 }
	for _, p in R.Placements do if want[p.Piece] then want[p.Piece] += 1 end end
	local nGrass, nBark, nLeafD, nTreeBPlaceholder, nFernPlaceholder, badCollide, badShadow, badLod = 0, 0, 0, 0, 0, 0, 0, 0
	local realParts = 0
	for _, d in f3:GetDescendants() do
		if d:IsA("MeshPart") then
			realParts += 1
			if d.CanCollide then badCollide += 1 end
			local sub = d:GetAttribute("SliceSub")
			if sub == "Blades" then nGrass += 1; if d.CastShadow then badShadow += 1 end end
			if sub == "Bark" then nBark += 1 end
			if sub == "Bark" or sub == "Leaves_Detail" then
				local pl = placementById[d.Parent.Name]
				if pl and pl.CastShadow then
					local surface = d:FindFirstChildOfClass("SurfaceAppearance")
					local color = if sub == "Bark" then roblox.Color3.fromRGB(150,142,132) else roblox.Color3.fromRGB(112,126,104)
					check("tree tint", surface and surface.Color.R == color.R and surface.Color.G == color.G and surface.Color.B == color.B)
				end
			end
			if sub == "Leaves_Detail" then nLeafD += 1; if d:GetAttribute("LodDetail") ~= true then badLod += 1 end end
		elseif d:IsA("BasePart") and d:GetAttribute("SliceSub") == "Fronds" then
			nFernPlaceholder += 1
		end
	end
	local treeB = 0
	for _, p in R.Placements do if p.Piece == "Canopy_Tree_B" then treeB += 1 end end
	for _, d in f3:GetDescendants() do
		if d:IsA("BasePart") and d.Name:find("^Canopy_Tree_B__") then nTreeBPlaceholder += 1 end
	end
	check("registry pieces are built as MeshParts: one Grass_Clump__Blades per grass placement (" .. nGrass .. ")", nGrass == want.Grass_Clump and nGrass > 0)
	check("a three-sub tree is three MeshParts each (" .. nBark .. ")", nBark == want.Canopy_Tree_A and nLeafD == want.Canopy_Tree_A and nBark > 0)
	check("MeshParts never collide (neither is a structure)", badCollide == 0)
	check("grass casts no shadow and Leaves_Detail carries LodDetail", badShadow == 0 and badLod == 0)
	check("a partly covered piece (Canopy_Tree_B) stays a placeholder", treeB > 0 and nTreeBPlaceholder > 0)
	check("a malformed registry entry (Fern_Clump) stays a placeholder", nFernPlaceholder > 0)
	check("real part count is reported (" .. Service3.Stats().Real .. ")", Service3.Stats().Real == realParts and realParts == nGrass + nBark * 3)
	-- win-80: a lantern's __Glow sub carries one warm, shadowless PointLight (off until the client lights it after dusk), tagged
	-- AsuraLanternLight; other subs carry no light, and the loaded model's own MeshPart is never modified.
	models["rbxassetid://5004"] = { 9050, 9051 }
	local glow = Service3.Template("Bell_Lantern_Post__Glow", { MeshId = "rbxassetid://9050", Asset = "rbxassetid://5004" })
	local stone = Service3.Template("Bell_Lantern_Post__Stone", { MeshId = "rbxassetid://9051", Asset = "rbxassetid://5004" })
	local light = glow and glow:FindFirstChildOfClass("PointLight")
	check("lantern glow template carries one tagged, shadowless warm PointLight, off by default", light ~= nil and #glow:GetChildren() >= 1 and not light.Shadows
		and light.Enabled == false and light.Range >= 14 and light.Range <= 26 and light.Color.R > light.Color.B and light:HasTag("AsuraLanternLight"))
	check("non-glow subs carry no light", stone ~= nil and stone:FindFirstChildOfClass("PointLight") == nil)
	check("the glow template is a clone (the cached loaded model is untouched)", glow ~= nil and glow.Parent == nil)
	check("the glow template is cached (one light, not one per call)", Service3.Template("Bell_Lantern_Post__Glow", {}) == glow)
	-- ROUTE_STUDY 7.1: the merged Frost_Lantern_One has no __Glow sub; its light hangs on a LampHead attachment up at the glass.
	models["rbxassetid://5009"] = { 9063 }
	local merged = Service3.Template("Frost_Lantern_One__Stone", { MeshId = "rbxassetid://9063", Asset = "rbxassetid://5009" })
	local head = merged and merged:FindFirstChild("LampHead")
	local mlight = head and head:FindFirstChildOfClass("PointLight")
	check("a merged lantern's light hangs on a LampHead attachment above the mesh centre, tagged and off", head ~= nil and head:IsA("Attachment")
		and head.Position.Y > 1 and mlight ~= nil and mlight.Enabled == false and not mlight.Shadows and mlight:HasTag("AsuraLanternLight")
		and merged:FindFirstChildOfClass("PointLight") == nil and merged.Parent == nil)
	check("an ordinary merged lantern's light is not a focal one", mlight ~= nil and mlight:GetAttribute("LanternEarly") == nil and merged:FindFirstChild("LampHead2") == nil)
	-- Studio 6d: the Ossuary tower read cold at dusk. Its Glow_Lanterns sub lights only the two niche lanterns flanking the porch, low on
	-- the court face, both marked LanternEarly; no light on the stair lanterns inside.
	models["rbxassetid://5010"] = { 9064 }
	local tower = Service3.Template("Frost_OssuaryBellTower__Glow_Lanterns", { MeshId = "rbxassetid://9064", Asset = "rbxassetid://5010" })
	local towerLights, symmetric = {}, true
	for _, d in (if tower then tower:GetDescendants() else {}) do
		if d:IsA("PointLight") then table.insert(towerLights, d) end
	end
	local h1, h2 = tower and tower:FindFirstChild("LampHead"), tower and tower:FindFirstChild("LampHead2")
	if h1 and h2 then
		symmetric = math.abs(h1.Position.X + h2.Position.X) < 1e-3 and math.abs(h1.Position.Y - h2.Position.Y) < 1e-3 and math.abs(h1.Position.Z - h2.Position.Z) < 1e-3
	end
	check("the Ossuary tower lights two porch-niche lanterns: low, mirrored, tagged, shadowless, early", #towerLights == 2 and h1 ~= nil and h2 ~= nil and symmetric
		and h1.Position.Y < -120 and math.abs(math.abs(h1.Position.X) - 26) < 0.5 and math.abs(h1.Position.Z) > 37
		and towerLights[1]:HasTag("AsuraLanternLight") and towerLights[2]:HasTag("AsuraLanternLight") and not towerLights[1].Shadows and not towerLights[2].Shadows
		and towerLights[1].Enabled == false and towerLights[1]:GetAttribute("LanternEarly") == true and towerLights[2]:GetAttribute("LanternEarly") == true)
	-- Studio 6e: the pair did not read from the arch at 770 studs. Each porch head also carries a glow billboard that ignores scene
	-- light, sized in studs plus a pixel floor, off and tagged for OverworldAmbience; an ordinary merged lantern has none.
	local glows = {}
	for _, h in { h1, h2 } do
		local g = h and h:FindFirstChild("LanternGlow")
		if g then table.insert(glows, g) end
	end
	local g1 = glows[1]
	local sprite = g1 and g1:FindFirstChild("Glow")
	check("each porch lantern carries a tagged glow billboard, off, unlit by the scene, studs plus a pixel floor", #glows == 2
		and g1:IsA("BillboardGui") and g1.Enabled == false and g1.LightInfluence == 0 and g1.AlwaysOnTop == false
		and g1.Size.X.Scale >= 4 and g1.Size.X.Scale <= 10 and g1.Size.X.Offset >= 6 and g1.Size.Y.Offset == g1.Size.X.Offset
		and g1:HasTag("AsuraLanternGlow") and glows[2]:HasTag("AsuraLanternGlow") and g1:GetAttribute("LanternEarly") == true
		and sprite ~= nil and sprite:IsA("ImageLabel") and sprite.ImageTransparency == 1 and sprite.BackgroundTransparency == 1
		and sprite.ImageColor3.R > sprite.ImageColor3.B)
	check("an ordinary merged lantern has no glow billboard", head ~= nil and head:FindFirstChild("LanternGlow") == nil)
	-- win-86 bioluminescence: a mushroom's __Caps sub carries one glow-spore emitter (no light), off and tagged AsuraGlowCap.
	models["rbxassetid://5005"] = { 9052 }
	local caps = Service3.Template("Mushroom_Cluster__Caps", { MeshId = "rbxassetid://9052", Asset = "rbxassetid://5005" })
	local spores = caps and caps:FindFirstChildOfClass("ParticleEmitter")
	check("mushroom caps carry one tagged glow-spore emitter, off by default, and no light", spores ~= nil and spores.Enabled == false
		and spores.LightEmission == 1 and spores:HasTag("AsuraGlowCap") and caps:FindFirstChildOfClass("PointLight") == nil and caps.Parent == nil)
	-- win-132 Play check: the Qasr Melh cistern court cooks its collision to PreciseConvexDecomposition (the upload's Default collision put a lid over the pool).
	-- Data: the set is a table of registry keys that all resolve to a registry entry with a MeshId and an Asset.
	local SaltreachKit = require("../src/shared/SaltreachKitRegistry")
	local preciseMods = { SaltreachKit, require("../src/shared/SliceKitRegistry"), require("../src/shared/BellwoodKitRegistry"),
		require("../src/shared/BellwoodFarKitRegistry"), require("../src/shared/HeroKitRegistry"), require("../src/shared/RoutesKitRegistry"), require("../src/shared/BellwoodExtKitRegistry"),
		require("../src/shared/FrostmereKitRegistry") }
	local function findEntry(key)
		local piece = string.match(key, "^(.-)__([%w_]+)$")
		if piece == nil then return nil end
		for _, mod in preciseMods do
			if mod[piece] and mod[piece][key] then return mod[piece][key] end
		end
		return nil
	end
	check("PreciseCollision is a table", type(S.PreciseCollision) == "table")
	check("the Qasr cistern court is in PreciseCollision", S.PreciseCollision.Qasr_Cistern_Court__Body == true)
	local keysOk, keysResolve = true, true
	for key in S.PreciseCollision do
		if string.find(key, "^[%w_]+__[%w_]+$") == nil then keysOk = false end
		local entry = findEntry(key)
		if entry == nil or type(entry.MeshId) ~= "string" or entry.MeshId == "" or type(entry.Asset) ~= "string" or entry.Asset == "" then keysResolve = false end
	end
	check("every PreciseCollision key is Piece__Sub", keysOk)
	check("every PreciseCollision key resolves to a registry entry with a MeshId and an Asset", keysResolve)

	-- Cook success: the hook runs once, on a detached clone, and the clone becomes the cached template.
	local cooks = {}
	Service3.CookCollision = function(part, fidelity) table.insert(cooks, { part = part, fidelity = fidelity }) end
	models["rbxassetid://5006"] = { 9060 }
	local cookedTpl = Service3.Template("Qasr_Cistern_Court__Body", { MeshId = "rbxassetid://9060", Asset = "rbxassetid://5006" })
	check("the precise cook runs exactly once for the cistern key", #cooks == 1)
	check("the cook asks for PreciseConvexDecomposition", #cooks == 1 and cooks[1].fidelity == roblox.Enum.CollisionFidelity.PreciseConvexDecomposition)
	check("the cook works on a detached clone, not the loaded model's own part", #cooks == 1 and cooks[1].part.Parent == nil)
	check("the cooked clone is the returned template", cookedTpl ~= nil and cookedTpl.ClassName == "MeshPart" and #cooks == 1 and cookedTpl == cooks[1].part)
	check("a second Template call returns the cached cooked template without a second cook", Service3.Template("Qasr_Cistern_Court__Body", {}) == cookedTpl and #cooks == 1)

	-- No cook for a key outside the set.
	models["rbxassetid://5007"] = { 9061 }
	local plainTpl = Service3.Template("Plain_Piece__Stone", { MeshId = "rbxassetid://9061", Asset = "rbxassetid://5007" })
	check("a key outside PreciseCollision never calls the cook", plainTpl ~= nil and #cooks == 1)

	-- Cook failure: a temporary key whose cook errors keeps the uncooked template, warns once, and caches the result.
	local warnBefore = #warnings3
	S.PreciseCollision.Test_Cook_Fail__Body = true
	models["rbxassetid://5008"] = { 9062 }
	local failCalls = 0
	Service3.CookCollision = function() failCalls += 1; error("cdn 503") end
	local failTpl = Service3.Template("Test_Cook_Fail__Body", { MeshId = "rbxassetid://9062", Asset = "rbxassetid://5008" })
	check("a failed cook returns the uncooked MeshPart template instead of throwing", failTpl ~= nil and failTpl.ClassName == "MeshPart")
	local failWarns = 0
	for i = warnBefore + 1, #warnings3 do if string.find(warnings3[i], "Test_Cook_Fail__Body", 1, true) then failWarns += 1 end end
	check("a failed cook warns exactly once, naming the key", failWarns == 1)
	check("a second call returns the cached failed template with no new cook or warning", Service3.Template("Test_Cook_Fail__Body", {}) == failTpl and failCalls == 1 and #warnings3 == warnBefore + 1)
	S.PreciseCollision.Test_Cook_Fail__Body = nil
	Service3.CookCollision = nil

	-- Source: the service has the cook path and reads PreciseCollision.
	local cookCode = (string.gsub(source, "%-%-[^" .. string.char(10) .. "]*", ""))
	check("the service cooks precise collision with CreateMeshPartAsync, ApplyMesh and PreciseConvexDecomposition, gated by PreciseCollision",
		string.find(cookCode, "CreateMeshPartAsync", 1, true) ~= nil and string.find(cookCode, "ApplyMesh", 1, true) ~= nil
		and string.find(cookCode, "PreciseConvexDecomposition", 1, true) ~= nil and string.find(cookCode, "PreciseCollision", 1, true) ~= nil)

	local barkFinished, barkOwn, leafOwn, leafFinished = 0, 0, 0, 0
	for _, d in f3:GetDescendants() do
		if d:IsA("MeshPart") then
			local sas = {}
			for _, c in d:GetChildren() do if c.ClassName == "SurfaceAppearance" then table.insert(sas, c.Name) end end
			local sub = d:GetAttribute("SliceSub")
			if sub == "Bark" then
				if #sas == 1 and sas[1] == "777" then barkFinished += 1 elseif table.find(sas, "Own") then barkOwn += 1 end
			elseif sub == "Leaves_Mass" then
				if #sas == 1 and sas[1] == "Own" then leafOwn += 1 elseif table.find(sas, "777") then leafFinished += 1 end
			end
		end
	end
	check(string.format("a registry ColorMap with a finish replaces the model's own SurfaceAppearance (%d bark finished, %d left own)", barkFinished, barkOwn), barkFinished == want.Canopy_Tree_A and barkOwn == 0)
	check("subs without a finish keep the uploaded model's SurfaceAppearance", leafOwn == want.Canopy_Tree_A and leafFinished == 0)
	check("the finish template itself is never moved out of the library", fin777.Parent == finishLib)
	check("each model is loaded once (cached), not per placement", loads["rbxassetid://5001"] == 1 and loads["rbxassetid://5002"] == 1)
	check("a piece whose model never loads (asset 5003 absent) is not loaded, and stays a placeholder", loads["rbxassetid://5003"] == nil and nTreeBPlaceholder > 0)
	-- Source guard: no runtime SurfaceAppearance map / MeshId writes, templates only via cached LoadAsset.
	local code = (string.gsub(source, "%-%-[^" .. string.char(10) .. "]*", ""))
	check("no runtime SurfaceAppearance map or MeshId writes remain", string.find(code, "Map%w*%s*=[^=]") == nil and string.find(code, "Instance.new(\"SurfaceAppearance\")", 1, true) == nil
		and string.find(code, "%.MeshId%s*=[^=]") == nil and string.find(code, "%[map%]") == nil)
	-- CreateMeshPartAsync builds collision only: one call, inside the precise cook (the old map-write path that used it stays gone).
	local cookCalls = select(2, string.gsub(code, "CreateMeshPartAsync", ""))
	check("CreateMeshPartAsync appears once, in the precise collision cook (" .. cookCalls .. ")", cookCalls == 1
		and string.find(code, "local function cookCollision", 1, true) ~= nil)
	check("templates come from InsertService:LoadAsset behind modelCache", string.find(code, ":LoadAsset(", 1, true) ~= nil and string.find(code, "modelCache[assetId]", 1, true) ~= nil)
	-- win-75: the region service (BiomeDressingService) shares this template path; its own CreateMeshPartAsync + map writes failed at runtime.
	local tplFn = (Service3 :: any).Template
	local shared = if type(tplFn) == "function" then tplFn("Canopy_Tree_A__Bark", fake.Canopy_Tree_A.Canopy_Tree_A__Bark) else nil
	check("Template is exported and returns the finished, cached bark template", shared ~= nil and shared:FindFirstChild("777") ~= nil and shared:FindFirstChild("Own") == nil
		and tplFn("Canopy_Tree_A__Bark", fake.Canopy_Tree_A.Canopy_Tree_A__Bark) == shared)
	local biomeCode = (string.gsub(fs.readFile("src/server/Services/BiomeDressingService.luau"), "%-%-[^" .. string.char(10) .. "]*", ""))
	check("BiomeDressingService writes no SurfaceAppearance maps and builds templates through SliceDressingService.Template",
		string.find(biomeCode, "Instance.new(\"SurfaceAppearance\")", 1, true) == nil and string.find(biomeCode, "CreateMeshPartAsync", 1, true) == nil
		and string.find(biomeCode, "%[map%]") == nil and string.find(biomeCode, ".Template", 1, true) ~= nil)
	Service3.Destroy()

	-- B: only the cells nearest the glade have their tiles; the rest are never built (and the service says so).
	local keys = {}
	for key, cell in R.Cells do table.insert(keys, key) end
	table.sort(keys)
	local some = { [keys[1]] = true, [keys[2]] = true }
	local Service2, map2, warnings2 = load(some, true)
	Service2.Start()
	local built2 = map2:FindFirstChild("SliceDressing"):FindFirstChild("Cells"):GetChildren()
	local wantBuilt = 0
	local written = {} -- load() writes every tile the prefilled cells need, neighbours included
	for key in some do for need in R.Cells[key].Needs do written[need] = true end end
	for key, cell in R.Cells do
		local ok = true
		for need in cell.Needs do if not written[need] then ok = false end end
		if ok then wantBuilt += 1 end
	end
	check("only cells whose tiles are written are built (" .. #built2 .. " of " .. nCells .. ")", #built2 == wantBuilt and #built2 < nCells)
	check("the unbuilt cells are reported", #warnings2 >= 1 and string.find(warnings2[#warnings2], "never saw their terrain tiles", 1, true) ~= nil)
	Service2.Destroy()
end

print(string.format("slice dressing: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("slice dressing checks failed")
end

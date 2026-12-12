# Sanctuary glade terrain blockiness

**Geometry:** The glade and both exit-road centrelines have no repeated height steps. Two authored pads are level and feather into the surrounding ground. `src/shared/Overworld.luau:1278,2145–2173`  
**Likely visible cause:** Grass, gravel and mud switch abruptly between adjacent 4-stud columns, including across level ground. Feather the terrain paint thresholds. `src/shared/Overworld.luau:2347–2354,2405–2406`, `src/server/Services/OverworldTerrainCompute.luau:50–61`

## Numerical evidence

Heights were **evaluated numerically** from the working-tree modules with the project’s Windows Luau CLI and its built-in `math.noise`. The probe loaded the engine-free modules directly from a source snapshot in the scratch script. The coordinates identify the repo’s Gateway Glade altar and the main road to Bell Terrace, plus the alternate road to F3 River Ravine. `src/shared/Overworld.luau:93,828–830,903–909`

The closed 256 × 256 stud square ran from X = −2328 to −2072 and Z = −1528 to −1272. Its 257 × 257 integer grid gave 66,049 heights from 25.404399 to 61.496507. Deltas use +X or +Z, or the outgoing direction along a road. The rounded sets include every hundredth in the stated interval.

| Samples | Distinct signed 1-stud deltas | Largest absolute 4-stud change |
| --- | --- | --- |
| Glade square, cardinal neighbours | 121,735 raw values across 131,584 pairs. Rounded set −0.54 through +0.45. Raw bounds −0.535340 and +0.449573. | **2.095252**, (−2275, −1276) to (−2275, −1272), Y 53.137683 → 51.042431 |
| Bell Terrace road centreline, first 400 studs | 379 raw values across 400 pairs. Rounded set −0.01 through +0.12. Raw bounds −0.005163 and +0.121686. | **0.470347** along the road near station 370, (−2470.43, −1600.23) to (−2474.42, −1600.46) |
| F3 River Ravine road centreline, first 400 studs | 379 raw values across 400 pairs. Rounded set −0.06 through +0.11. Raw bounds −0.056602 and +0.105525. | **0.420350** along the road near its far end, (−2113.24, −1747.02) to (−2115.95, −1749.95) |

- The only integer-height clusters within 10⁻⁹ stud are **Y = 59** (3,489 samples in the Gatehouse Circle pad) and **Y = 60** (1,517 samples in the altar pad). The counts on 2-, 4- and 8-stud multiples were 1,517, 1,517 and 0 respectively. The only 4-stud multiple hit was the altar’s authored Y = 60. `src/shared/Overworld.luau:93,186,1278,1495–1502`
- At actual 4-stud voxel centres, the largest change was **2.024088** from (−2274, −1278) to (−2274, −1274), Y 53.828303 → 51.804215. Both samples sit in the southern feather of the Gatehouse Circle pad, 49.40 and 52.84 studs from its centre. Before the pad blend those same heights were 45.816026 and 45.548647. The steepest 1-stud change in the full square was also on this shoulder, (−2277, −1273) to (−2277, −1272). `src/shared/Overworld.luau:2154–2173`
- Road centreline elevations at 0, 100, 200, 300 and 400 studs were **60.00, 60.38, 63.36, 70.06, 79.30** toward Bell Terrace and **60.00, 57.92, 57.67, 59.81, 66.91** toward F3. Sampling 4-stud steps across the roads out to a 64-stud offset found a maximum of **2.046729** at Bell Terrace station 379 around (−2480.79, −1576.78), on the graded bank, and **4.361835** at F3 station 400 around (−2110.58, −1778.39), where the shoulder drops into the Headwater channel. The drop there comes from the carved bank as road protection fades. `src/shared/Overworld.luau:1302–1309,2144–2147,2190–2200`

The scratch probe emits the full-precision grid delta set on request.

```powershell
& .\work\bin\luau\luau.exe 'C:\Users\disha\AppData\Local\Temp\codex_terrain\probe.luau' -a --raw-deltas
```

## Height trace for column centred at (−2202, −1402)

| Stage | Calculation and result |
| --- | --- |
| Tile sample | `Compute.tile` calls `sampleRow` at each 4-stud column centre, including a one-column halo. It caches one height and three shaping weights per centre. The writer calls `sampleAt` directly. `surfaceAt` wraps the same sample, uses `heightAt → sampleAt` at +4 X/Z for slope, then calls `materialAt`. `src/server/Services/OverworldTerrainCompute.luau:30–46,135–146`, `src/shared/Overworld.luau:2236–2237,2433–2437` |
| Base | `sampleAt → baseAt → data` uses inverse-square weighting of route pins and lake anchors. Within 1 stud of a pin, `baseAt` takes the pin Y before the summit `smax`, `apexRim` cone, indexed divide crest and nearby `liftAt` terms. Only the pin blend and the distant summit’s small `smax` tail affect this column. Result **60.122051**. The 1-stud pin cutoff changes base height by about 0.000594 stud across X = −2199 at Z = −1400, inside the altar’s flat core. `src/shared/Overworld.luau:1197–1202,1482–1493,1536–1550,1983–2008,2023–2060` |
| Ground detail | The indexed road-grade correction makes **60.045437**. `softWeights` blends the regional 14-stud Forest relief amplitude with neighbouring biomes. `clearingAt` attenuates it by 80% in the core, and `apexCalm` is 1 here. Four Perlin octaves at 260, 90, 33 and 13 studs with weights 1, 0.35, 0.10 and 0.03 make **60.206321**. `edgeDelta → edgeAt` contributes zero. `relief` adds the meadow dip, leaving **53.286090**. The R = 170 meadow mask is full inside 102 studs and blends to zero by 255. Forest relief uses 820-stud ridges, 160-stud noise on the authored slice ridge, 230-stud noise on the Bell Terrace swale and rolling noise at 760/260 studs outside the core and view lane. These use `smooth` masks. The actual 70-stud terracing formula is gated by `h > 380` in the mountain relief. `src/shared/Overworld.luau:1269–1277,1331–1356,1360–1362,1743–1753,1768–1795,1815–1847,1880–1959,2014–2018,2081–2105` |
| Road | `data → roadPoints` builds a meander with waypoints roughly 30 studs apart, samples `baseAt`, pins the endpoints, smooths the grade and caps it at 0.46 rise/run. `sampleAt → near/segDist` projects onto the polyline, linearly interpolates the segment grades and combines the grades with exponential distance weights on a 10-stud scale. It blends toward that target from an 8-stud half-width over a 26–140 stud bank. At this column `roadW = 1`, bringing Y to **59.924800**. `src/shared/Overworld.luau:1302,1382–1410,1415–1474,1620–1635,2127–2149` |
| Pad and return | The altar’s radius-22 pad takes Y to **60.000000**, with a 36-stud smoothstep beyond its core. The ring uses radius 34 and the same blend. Frostmere and Vesperhold shaping, ramp beds, cistern, river and chasm shelves or late pads contribute zero at the example column. The Headwater carve reaches the far alternate-road shoulder. `src/shared/Overworld.luau:1278,1495–1502,1964–1978,2065–2076,2105–2125,2151–2232` |

`math.floor` at `Overworld.luau:1385–1402` selects 256-stud candidate buckets. The queries still use world coordinates, with supported radial masks fading to zero. The road grade’s exponential tails can lose distant candidates at those bucket edges. The measured grade shows no recurring step there. The gate pad’s `floor` controls its pad count far away (`Overworld.luau:1507`), and the mountain `floor` builds its terrace profile (`Overworld.luau:1922–1924`). Neither snaps these heights. The per-column sampler has no finer horizontal reconstruction of its own.

## Writer and paint

- The frame-aligned 128-stud tiles use the same global 4-stud lattice. Run boxes are one voxel wide in X, use integer voxel Y extents, and abut in X/Z. The `//` on tile extents counts columns, the `floor/ceil` in packing select candidate Y cells, and the manifest’s 64-stud rounding is for clearing. `SHELL = 8` places the bottom below the lowest height in the 3 × 3 neighbourhood, including the halo at tile edges. The top uses the supplied fractional occupancy. Packing drops fills below 0.02 and rounds the retained fraction to a byte, about 0.016 stud per increment at the top. `src/server/Services/OverworldTerrain.luau:20–23,56–74,397–464,467–488`, `src/server/Services/OverworldTerrainCompute.luau:15–18,67–120`, `src/server/Services/OverworldTerrainWorker.server.luau:31–34`
- The largest of 256 4-stud centre-to-centre changes crossing tile borders in the square was **0.860105**. Across 12 frame-aligned tiles, all 1,536 edge-column comparisons (corners counted twice) gave identical packed Y starts, materials and occupancies when computed in the full tile and as a 1 × 1 tile. Roblox smooth Terrain uses the 4-stud grid and requires resolution 4 for this writer. [Roblox Terrain.WriteVoxels](https://create.roblox.com/docs/reference/engine/classes/Terrain#WriteVoxels)
- In the square, **511 of 8,064** voxel-centre neighbour pairs changed their written material. Of those, 354 were Grass/Mud, 125 Grass/Ground, 17 Grass/Rock, 14 Ground/Mud and one Ground/Rock. The writer maps LeafyGrass to Grass, so the raw Grass/LeafyGrass boundary disappears here. The material picker still has a hard `roadW > 0.5`, a hard glade-radius override (about 40 studs), and a low-noise mud threshold (`n1 < −0.22` from 47-stud noise). Steep banks can also trigger the Rock/Ground slope thresholds. The nearby glade-edge pair (−2234, −1426) to (−2230, −1426) goes from Ground to Grass with `roadW = 1` on both sides and only **0.006239** stud of rise. The pair (−2326, −1334) to (−2326, −1330) switches between Grass and Mud at **exactly Y = 59** on both sides. The game applies different PBR variants to Grass, Ground and Mud. `src/shared/Overworld.luau:1344–1345,2269–2285,2297–2304,2347–2354,2399–2407`, `src/server/Services/OverworldTerrainCompute.luau:50–61,83–98`, `src/server/Services/OverworldService.luau:885–899`

## Proposed fix

Use the existing per-column dither for the three local paint boundaries, at full strength within 440 studs of the altar and fading out by 560 studs. The proposed paint pass should break up the 4-stud outlines with a few extra dither evaluations per affected column and zero added voxels. The in-memory diff check preserved all 66,049 sampled heights, all canonical `surfaceAt` results at tested tile centres, and every occupancy byte across 30 tiles (100,417 solid/water voxels, 3,206 material bytes changed).

```diff
diff --git a/src/shared/Overworld.luau b/src/shared/Overworld.luau
--- a/src/shared/Overworld.luau
+++ b/src/shared/Overworld.luau
@@ -2330,29 +2330,35 @@
 end
 
 @native
-local function regionMaterial(id: string, x: number, z: number, h: number, slope: number, roadW: number, channelW: number, chasmW: number, n1: number, n2: number): string
+local function regionMaterial(id: string, x: number, z: number, h: number, slope: number, roadW: number, channelW: number, chasmW: number, n1: number, n2: number, feather: number): string
 	local def = Overworld.TerrainDef
 	if chasmW > 0.02 then
 		return if slope > 0.9 then "Sandstone" else "Limestone"
 	end
+	local roadEdge = 0.5
+	if id == "Forest" and feather > 0 then
+		roadEdge += 0.6 * feather * (dither(x, z, 2.4) - 0.5)
+	end
 	local paved, hold = 0, 0
 	if id == "AridBasin" then
 		paved, hold = townPaint(x, z)
 	end
 	if hold > dither(x, z, 7.1) then
 		-- along Qasr Melh's street the paving frays into the basin paint by distance, in place of the hard roadW edge
 		if paved > dither(x, z, 3.3) then
 			return "Limestone"
 		end
-	elseif roadW > 0.5 then
+	elseif roadW > roadEdge then
 		return ROAD_MATERIAL[id]
 	end
 	if id == "Forest" then
 		if slope > 1.0 then return "Rock" end
 		if channelW > 0.4 or h < 6 then return "Mud" end
 		if slope > 0.6 then return if n1 > 0 then "Rock" else "Ground" end
-		return if n1 > 0.12 then "LeafyGrass" elseif n1 < -0.22 then "Mud" else "Grass"
+		local mudEdge = -0.22
+		if feather > 0 then mudEdge += 0.12 * feather * (dither(x, z, 6.1) - 0.5) end
+		return if n1 > 0.12 then "LeafyGrass" elseif n1 < mudEdge then "Mud" else "Grass"
 	elseif id == "GoldenRavine" then
 		if slope > 0.8 then return "Sandstone" end
 		if channelW > 0.4 then return "Sand" end
 		local dry = math.clamp((-5250 - x) / 2000, 0, 1) -- the lee of the divide dries westward
@@ -2396,16 +2402,20 @@
 end
 
 @native
-function Overworld.materialAt(x: number, z: number, h: number, slope: number, roadW: number?, channelW: number?, chasmW: number?): string
+function Overworld.materialAt(x: number, z: number, h: number, slope: number, roadW: number?, channelW: number?, chasmW: number?, forTerrain: boolean?): string
 	local n1 = math.noise(x / 47 + 5.5, z / 47 + 9.1)
 	local n2 = math.noise(x / 190 - 2.3, z / 190 + 13.7)
 	local u = math.clamp(0.5 + 1.2 * math.noise(x / 90 + 21.7, z / 90 - 6.3) + 0.6 * math.noise(x / 14 + 3.9, z / 14 + 8.2), 0, 1)
 	local def = Overworld.TerrainDef
 	local g = Overworld.Altars[Overworld.Gateway].Placement
-	if math.sqrt((x - g.X) ^ 2 + (z - g.Z) ^ 2) < def.GladeFloor.Radius * (1 + def.GladeFloor.Wobble * n1) then
+	local distance = math.sqrt((x - g.X) ^ 2 + (z - g.Z) ^ 2)
+	local feather = if forTerrain then 1 - smooth((distance - 440) / 120) else 0
+	local floorRadius = def.GladeFloor.Radius * (1 + def.GladeFloor.Wobble * n1)
+	if feather > 0 then floorRadius += 12 * feather * dither(x, z, 4.6) end
+	if distance < floorRadius then
 		return if n1 > -0.12 then "LeafyGrass" else "Grass" -- forest floor round the glade altar, never a bare Ground or Rock slab
 	end
 	local pick, cum = "Forest", 0
 	local weights = softWeights(weightsMaterial, x, z, h)
 	local floor, top, topId = 0, 0, "Forest"
 	for _, id in Overworld.RegionIds do
@@ -2425,7 +2435,7 @@
 			if u <= cum then break end
 		end
 	end
-	return regionMaterial(pick, x, z, h, slope, roadW or 0, channelW or 0, chasmW or 0, n1, n2)
+	return regionMaterial(pick, x, z, h, slope, roadW or 0, channelW or 0, chasmW or 0, n1, n2, feather)
 end
 
 -- Height, material name and slope hint (rise / run over 4 studs) at x, z.
diff --git a/src/server/Services/OverworldTerrainCompute.luau b/src/server/Services/OverworldTerrainCompute.luau
--- a/src/server/Services/OverworldTerrainCompute.luau
+++ b/src/server/Services/OverworldTerrainCompute.luau
@@ -55,7 +55,7 @@
 		local h = H[at]
 		local dx, dz = H[at + STRIDE] - h, H[at + 1] - h
 		local slope = math.sqrt(dx * dx + dz * dz) / RES
-		local name = O.materialAt(x, z0 + (j + 0.5) * RES, h, slope, RW[at], CW[at], KW[at])
+		local name = O.materialAt(x, z0 + (j + 0.5) * RES, h, slope, RW[at], CW[at], KW[at], true)
 		local id = IDS[O.Paint[name] or name]
 		if not id then error("unknown terrain material " .. tostring(name)) end
 		MID[i * nz + j + 1] = id
```

## Verification limits

Static source trace, numerical Luau probe and read-only patch applicability check passed. Studio rendering, the currently saved Development place, multiplayer and device/build-time profiling were outside this investigation. The material changes are demonstrated in the packed data. Their appearance under Roblox meshing, PBR textures and lighting remains unverified. The repository’s default Obsidian sync writes additional files inside the checkout, so the one-file rule excluded it.

# Sovereign Wu: site survey and proposal (4 Dec 2026)

Read-only survey. Method: `Overworld.heightAt` and `terrainData()` run offline with `luau` (scratch under `work/boss_import/wu/site/`). The proposal was checked on a patched scratch copy of `Overworld.luau` (`mk.py` makes `OverworldWu.luau`); no source file was edited.

## Findings

**1. Terrain, 600 x 600 box on (-7100, -1700), 20-stud grid.**
- Min 208.5 at (-7400, -1900). Max 266.3 at (-6800, -1480). Centre 236.4 (the reserved Y 241 is heightAt + 4.5).
- Plane fit over the box: rises +X 0.066 and +Z 0.020, so it climbs east-south-east at 4.0 degrees. Court footprint (r 115): 3.2 degrees, relief 229.9..244.2.
- Max 4-stud step in the 180 footprint: 0.8. It is a gentle plateau, not a ravine.

| z \ x | -7400 | -7300 | -7200 | -7100 | -7000 | -6900 | -6800 |
|---|---|---|---|---|---|---|---|
| -2000 | 210 | 219 | 231 | 242 | 251 | 255 | 263 |
| -1900 | 209 | 219 | 230 | 239 | 248 | 256 | 262 |
| -1800 | 213 | 220 | 230 | 235 | 242 | 250 | 259 |
| -1700 | 219 | 227 | 234 | 236 | 240 | 249 | 260 |
| -1600 | 229 | 227 | 240 | 244 | 244 | 255 | 262 |
| -1500 | 238 | 239 | 244 | 241 | 253 | 259 | 266 |
| -1400 | 240 | 239 | 243 | 251 | 254 | 252 | 261 |

- **There is no ravine floor or wall inside the box.** The nearest real features:
  - West shelf: a bench at about 210 (x -7600..-7400, z -2000..-1850), 20 to 30 under the court and NW of it.
  - West scarp: it falls off the shelf. Row z -1900 reads 208 (x -7600), 196 (-7650), 171 (-7700), 149 (-7750). That is a 60-stud drop on the GoldenRavine / AridBasin border (box edge -7600, blend band -7750..-7450).
  - Dry AmberfallStream (TerrainDef.Rivers[2]: 8 deep, Width 30, Bank 45): the polyline (-6700,-1300) > (-7500,-1700) passes 179 SSW of the reserved centre.
  - The real Amberfall chasm: centreline x -5900..-6050 at z -2000..-1600, so about 1190 east. Its rim (HalfWidth 225) is about 940 away.
  - World edge: the ground drops from 251 at z -1000 to 177 at -900 and the sea at -800. That is about 900 south, a long horizon rather than a gorge.
- Higher ground is east (257..266 at x -6800), so the court sits on a west-facing slope. The gorge side is W / NW.

**2. Everything within 400 studs of (-7100, -1700): nothing.** Searched Overworld (Nodes, Altars, Caches, Lore, Landmarks, POIs, Encounters, Rings, Minibosses, Blockout bridges, ramps, lifts, shelters, portals), `terrainData().Roads` and `.Pads`, and EasterEggs, BowlMemories, HiddenWalls, OddCorners, LandmarkLayout, RegionLayout, SaltRoadCamp, GraveRobberCamp and others (no hit within 900). The nearest things:

| Item | Distance from (-7100, -1700) |
|---|---|
| AmberfallStream (dry channel centreline) | 179 |
| Altar_BasinCistern (-8100, 40, -2300) | 1166 |
| Road B1_CaravanDescent>Altar_BasinCistern, nearest mid point (-7909, -2562) | 1182 |
| Chasm centreline | about 1190 |
| Encounter Go04 (-7187, -3018) | 1321 |
| Node B1_CaravanDescent (-7700, 150, -3000) | 1432 |
| Road G4_FarSide>B1_CaravanDescent, nearest point (-7041, -2976) | 1278 |
| G4_FarSide node, FarSide Aqueduct landmark | 1632, 1662 |
| Other reserved arenas (Titan, Wyrm) | 3.6k, 6.6k |

- Region box GoldenRavine: x -7600..-5200, z -4200..-800. The reserved centre is 500 from the west edge. Its blend bands are 300 wide on the AridBasin border and 400 on the Forest border.
- BiomeDressing (`Defs.GoldenRavine.Corridor`): scatter lives within Half 110 + Fade 60 of a walkable edge or a node disc. No edge is within 1100, so there is no scatter and no hero near the site. `plan()` already treats every `ReservedArenas` box as an arena pad, so a bigger Size is picked up with no change.
- The Amberfall falls, Cliff Monastery and Broken Bridge are all north-east, 1.5k to 2.4k away (monastery gate and rim at z -3200..-3500). None are near.

**3. Arrival.** Wu is off the road graph. The nearest road point is the Basin Cistern end at 1166 (WNW, bearing about 25 degrees north of west), then the cistern road at 1182. Players come from the west or north-west, from the lower basin and the shelf, and climb east. The natural entrance is the **-X (west)** face, as with Baize's -X approach.

## Proposal

**Centre (-7100, -1830)**: moved 130 south of the reserved (-7100, -1700), toward -Z. Reasons:
- The stream is 123 from the flat pad, clear of its 60-stud carve zone.
- The west and north-west fall away more, 18..21 below the court.
- The Y rule still holds: heightAt at the new centre is 236 with the pad, so Center.Y = 241 = 236 + 5. The reserved-site gap rule (`c.Y - 3 + FloorLift - (heightAt + 2)`) gives 1.0, inside 0.05..2.
- Pad Y 236 is the median of the 256-wide footprint (min 226, max 249). Voxel surface (floor) 238; slab top 239.

```lua
-- Overworld.ReservedArenas.SovereignWu
SovereignWu = { Region = "GoldenRavine",
	Arena = { Center = v(-7100, 241, -1830), Size = v(240, 100, 240), Entrance = "-X", FillSpacing = 70 } },

-- TerrainDef (beside Frostmere). The Observatory floor: pad Y 236, voxel surface 238, slab top 239.
SovereignWu = { X = -7100, Z = -1830,
	Pads = {
		{ Id = "Court", X = -7100, Z = -1830, HX = 128, HZ = 128, Y = 236, Blend = 120 },       -- 8 over the 240 box on every side
		{ Id = "Forecourt", X = -7262, Z = -1850, HX = 42, HZ = 40, Y = 236, Blend = 60 },      -- x -7304..-7220, under the -X approach slab (x -7260..-7220)
		{ Id = "ShelfLanding", X = -7500, Z = -1925, HX = 30, HZ = 30, Y = 210, Blend = 40 },   -- the NW shelf, foot of the broken stair
	},
	Ways = { { A = v(-7500, 210, -1925), B = v(-7292, 236, -1852), Width = 24, Bed = 44 } } }
```

Two code hooks are needed (both written and run in the scratch copy):
- The pad loop next to the Frostmere one must pass `R = p.R or 0`. Frostmere's loop hard-codes `R = 0`; use R with no HX for a circular pad.
- The bed loop must read `def.SovereignWu.Ways` (a list). Frostmere has one `Way` only.

**Checks (patched scratch copy, same pipeline as `heightAt`):**
- Centre heightAt 236.0 (was 237.7).
- Max 4-stud step over x -7650..-6700, z -2250..-1400: 2.38 after and before (limit 6). That step lies at (-7642, -1722), outside the pads.
- Earthwork against today's ground: fill at most 16.6, cut at most 15.2.
- Changed extent: x -7568..-6856, z -2072..-1592.
- Way: 220 long, 210 to 236 (6.7 degrees mean). Worst 5-stud grade along the centreline 7.2 degrees, under 8. Both ends land on their pad Y exactly. Cross-section at mid: 215 to 223 on the bed, banking off over 44.
- Court edge profiles every 40 studs from the centre out to 280: W 236 x6, 227, 215; NW 236 x5, 235, 230, 220; N 237, 240, 242, 238; NE 253 at the far end (E 257). The court overlooks the lower W and NW ground. The east is the rim.
- `test_overworld_terrain.luau` run on the patched copy: 176 passed, 5 failed. The unpatched baseline gives 173 passed, 5 failed with the same five (CrownStair ramp and the step-rarity checks, from the dirty working tree), so nothing new fails.

**Clearances (need 30+):**

| Check | Number |
|---|---|
| Changed ground vs GoldenRavine west edge (-7600) | -7568, margin 32 |
| Changed ground vs the other box edges (z -2072 vs -4200 north, -1592 vs -800 south, x -6856 vs -5200 east) | far (over 700) |
| Stream to flat Court pad | 123 (its 60-stud carve zone is clear by 63) |
| Stream to Forecourt / landing / Way centreline | 186 / 172 / 211 |
| Road, altar, cache, landmark, encounter, bridge, lift or POI | none within 700 of the pad (nearest: Altar_BasinCistern at 1105 from the new centre, Way foot to it 708) |
| Chasm rim (HalfWidth 225) from the new centre | about 940 |

## Open risks

1. **No gorge here.** The concept's cantilevered stair needs lower ground. The real drop is the NW shelf (210) and the scarp on the box edge (-7650 and west, 150), outside GoldenRavine's box. The court lifts the stair off the shelf by only 26 studs. A deeper gorge or scarp in the court's W/NW needs an authored carve (a new TerrainDef feature; `Rivers` supports only two stock channels). Otherwise the dramatic drop comes from meshes (a fake cliff wall, the cantilevered stair) over this gentle ground.
2. **No road reaches Wu.** To make it reachable add a node at the shelf (about (-7500, 210, -1925)) and an optional edge from B1_CaravanDescent (-7700, 150, -3000). That line is 1093 long, rises 60 (3.1 degrees mean), and the worst 20-stud step is 20.1 degrees, under Road.MaxGrade 0.46 (24.7 degrees). The cistern route (40 to 210 over 708) is steeper (32 degrees at worst) and would need switchbacks or a lift. A new edge also adds a BiomeDressing corridor (scatter within 170 of it), which `plan()` keeps off the arena pads but not off the Way.
3. **West margin is thin.** The landing's blend ends at -7568, 32 inside the box, with AridBasin weight 0.15 at the landing edge (-7530) and 0.34 at -7568, so a little of the basin's relief and material mixes in there. Do not move the landing west.
4. **Stream skirt.** The Court blend (to 248 out) overlaps the stream, so the 8-deep dry groove is cut into the skirt where they meet. It is fine as a gully near the stair; it never reaches the flat pad (123 away).
5. **BiomeDressing could not be loaded offline.** `require("BiomeDressing")` fails in the dirty tree (`BiomeDressing kit: no look for LowerJawTeeth`, line 479). The scatter conclusion above is from reading the source (Corridor and Discs), not from a plan run.
6. **Arena box and slab.** Size 240 gives a 128-half pad, an 8-stud margin like Frostmere's 6..16. FillSpacing 70 matches the Twins and Baize (the default nine lanterns light only about 206 studs square). BossArenas builds a square slab and four walls round the box; the circular court and column ring are meshes on top.

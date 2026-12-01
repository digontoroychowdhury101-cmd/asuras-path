# Bellwood Extension Kit Plan (Backlog Item 11)

Scope: nine pieces from `tools/blender/overworld/bellwood_extension.py`, exported to `work/vesperhold-claude/bellwood-extension/` and rendered to `outputs/claude-open-world-2026-11-14/kit/bellwood/ext_*.png`. Nothing is uploaded and nothing in `src/` is changed. The placement rows below are proposals for the coordinator.

Sampling note: every coordinate, grade, flatness figure and clearance below comes from the live `src/shared/Overworld.luau` and `src/shared/LandmarkLayout.luau`, read with `work/bin/luau/luau.exe` by three probes in `work/vesperhold-claude/bellwood-extension/`: `placement_probe.luau` (roads, gorge crossings, the face, anchors, the candidate checks in `candidates.luau`), `water_probe.luau` (open water, the lake approach, Shen's arena) and `scan_spots.luau` (footprint flatness along the Forest roads). Their output is in the matching `.log` files.

---

## Kit conventions

- 1 Blender unit = 1 stud. Blender X runs across, Y along the run, Z up. The front is Blender -Y, which the glTF export turns into Roblox +Z, the same convention as the other overworld kits (`amberfall_ravine.py`, `ashen_built.py`). BiomeDressing's rule "the +Z front faces the road" therefore holds with `ImportYaw` 0.
- Pivot: X and Y centred on the footprint (on the road centre line for causeways and gatehouses), Z 0 at grade. Causeways put Z 0 at 0.2 under the waterline (Broken: 0.25).
- Footings and `Sink`: every piece has a footing modelled below Z 0. The dressing loaders put the bounding-box foot centre, not the pivot, on the frame at ground minus `Sink` (`BiomeDressingService` and `SliceDressingService`; registry sub-mesh centres are measured from the same foot by `tools/assets/registry_readback.py`). Each piece's `Sink` is therefore its footing depth, which lands Z 0 on the sampled ground: Straight 2.42, Broken 2.50, Ford 2.01, both gatehouses 1.61, shelter 1.22, markers 1.05, wall 1.02, offering 0.76. The rows below set these. The loaders also centre the bounding box rather than the pivot on the row's X and Z; the largest offset this causes is 0.64 (the wall), small enough to leave.
- One 2048 atlas of 16 zones (512-pixel cells) serves every piece. The GLBs embed Albedo, Normal and the packed ORM; loose Roughness and Metallic maps sit beside them for SurfaceAppearance.
- Sub-meshes split by family: `__Stone`, `__Timber`, `__Roof`, `__Bronze`, `__Earth`. Every sub-mesh is under 18,000 tris and nothing is decimated.
- A full run (nine exports and twelve renders) takes about 3 minutes on this PC: `"C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --python-exit-code 1 -P tools/blender/overworld/bellwood_extension.py [-- exports-only | renders-only | overview | piece keys]`.

## Pieces

Sizes are Roblox axes, W (X) x H (Y) x D (Z), in studs, read back from the exported GLB nodes (`manifest.json`).

| Piece | Purpose | Tris per sub-mesh | W x H x D | Pivot |
|---|---|---|---|---|
| `Bell_Causeway_Straight` | Intact bay of a drowned causeway: three lanes of flags with the centre lane rubbed pale, battered ashlar flanks with a dark wet band and a green waterline, broken parapet runs, four corner bollards with carved wheels and bronze mooring collars | 7,360: Stone 7,248, Bronze 112 | 15.66 x 6.21 x 40.05 | Road centre line, mid-length. Z 0 = 0.2 under the waterline. Deck top 1.43 to 1.62 above Z 0 (outer lanes to the cambered centre lane) |
| `Bell_Causeway_Broken` | Subsided bay: whole abutments at both ends, a 19-stud breach where tilted slabs sit at and under the waterline, tumbled parapet stones and rubble along the margins | 5,232: Stone 5,232 | 16.27 x 5.89 x 39.96 | Centre of the breach. Z 0 = 0.25 under the waterline |
| `Bell_Causeway_Ford` | Stepping-stone ford between two low abutments: 14 walking stones in two tracks (tops 0.64 to 0.88 over the water, rubbed pale), 4 mossy brace stones, two leaning guide bollards with bronze collars | 4,472: Stone 4,416, Bronze 56 | 14.82 x 6.17 x 40.07 | Ford centre line, mid-length. Z 0 = 0.2 under the waterline |
| `Bell_Gatehouse_Intact` | Two-storey gate over a road: stone plinths, crimson columns, studded leaves standing open, an upper hall with lattice and plank bays and a wheel plaque, double curved eaves with bronze ridge ornaments | 21,108: Stone 2,324, Timber 9,546, Roof 7,318, Bronze 1,920 | 46.94 x 50.18 x 18.29 | Road centre line under the gate. Z 0 = grade. Passage 20+ clear wide and 24 clear high; the leaves stand 19 high |
| `Bell_Gatehouse_Ruined` | The same gate after a collapse: the right third of the upper roof gone, snapped purlins ending in splinters, a torn rafter hanging from the front purlin, a long roof beam leaning from the broken eave to the ground beside the right plinth, tile and stone debris | 18,176: Stone 2,504, Timber 8,194, Roof 5,750, Bronze 1,728 | 46.94 x 50.18 x 18.99 | As the intact gate. All debris stays at x >= 12.4, outside the 20-stud passage |
| `Bell_Burial_Markers` | Grave cluster on low moss mounds: chipped-crown and turtle-base steles with shallow wheel carving, a lotus headstone, a cairn, a moss-capped stone lantern and a buried slab. No crosses, no lettering | 2,440: Stone 2,080, Earth 360 | 15.12 x 8.21 x 10.31 | Cluster centre. Z 0 = ground |
| `Bell_Burial_Offering` | Offering altar: splayed-leg stone table about 3.5 high with a lotus panel and a wheel inlaid in the top, bronze censer and cup | 1,314: Stone 818, Bronze 496 | 7.45 x 6.05 x 5.04 | Altar centre. Z 0 = ground |
| `Bell_Burial_Wall` | Plot wall: coursed dry stone about 4.5 high with tumbled coping at one end and a 5.7-stud pier carved with the wheel | 1,928: Stone 1,928 | 21.25 x 6.70 x 4.68 | Wall centre line (the pier axis is 8.5 studs off x 0). Z 0 = ground |
| `Bell_Pilgrimage_Shelter` | Open roadside shelter: stone plinth of three 0.61 risers, crimson columns, benches and rails, a curved hip-and-gable roof with ridge ornaments, a censer on a lotus pedestal | 10,506: Stone 1,922, Timber 4,690, Roof 3,086, Bronze 808 | 22.36 x 21.63 x 16.19 | Plinth centre. Z 0 = ground. The steps reach 8.2 out on the front (+Z); the eaves clear about 10.5 |

Human scale against a 5-stud character: shelter risers 0.61 with 1.2 treads; ford apron flags 0.26 apart, and its walking stones within 0.24 of each other in height; the gate passage 24 clear high, nearly five characters; parapets about 2 over the deck; the altar at chest height; the plot wall at shoulder height.

## Renders and verdicts

All twelve from the latest run (`run4.log`, 1 December 2026). Each piece render stands a 5-stud figure beside the piece.

| Render | Verdict |
|---|---|
| `ext_causeway_straight.png` | Reads as a kept causeway: pale centre lane, mossier outer flags, wet band and green waterline down the flanks, wheel medallions on the bollards; the parapet gaps keep it from looking new. |
| `ext_causeway_broken.png` | The breach reads from the side, with slabs tipping into the water and moss and rubble on the margins. The parapet blocks are a little soft-edged; acceptable. |
| `ext_causeway_ford.png` | Chunky stones with pale tops, moss collars and a waterline band in two walkable tracks; the leaning bollards mark the line. |
| `ext_gatehouse_intact.png` | The strongest silhouette in the kit: double eaves, the upper hall with lattice and plank bays and the wheel plaque; the figure shows a passage nearly five characters high. |
| `ext_gatehouse_ruined.png` | The collapse reads from three-quarter view: the right third of the upper roof is gone and the hall frame shows through, two purlins stick out at different pitches with splintered ends, the torn rafter hangs below them, and the long beam leans from the eave to the ground past the right plinth. The passage stays clear. |
| `ext_burial_markers.png` | Varied profiles and heights, moss on the mounds and the lantern cap; nothing reads as a modern headstone. |
| `ext_burial_offering.png` | Reads at character scale; the bronze censer and cup give a warm accent against the granite. |
| `ext_burial_wall.png` | The coursing and the tumbled end read; the pier gives the plot an entrance. |
| `ext_pilgrimage_shelter.png` | Curved roof and lifted corners read well. The ridge ornaments curl like horns, close to a chiwen and acceptable. The crimson lacquer is even in tone at this distance; its wear and grime are in the map but faint. |
| `ext_group_overview.png` | The kit together at one scale: nothing floats, nothing overlaps, the stone and lacquer tones match across pieces. |
| `ext_read_300.png` | 300 studs out with Roblox's 70-degree view: the gatehouses and the shelter hold their silhouettes; the causeways, wall and markers become low stone shapes, which suits ground-level pieces. |
| `ext_read_300_band.png` | The pieces' band of the same view at full resolution: the ruined gate is told from the intact one by its leaning beam and short upper roof; the causeway bays read as low stone strips with bollard stubs at the waterline, the markers as a cluster of upright stones with the lantern. |

## Improvement passes

1. Coplanar faces and ford stones. The offline harness found same-facing coplanar overlaps (core fill against the flank courses, gate curbs, upper hall sills and boards, end beams and rails, shelter side beams); each was moved clear (the rubble core, for one, now beds 0.06 above each flank course, past the blocks' 0.03 jitter). The ford's stepping stones were thin faceted discs whose tops broke into per-facet moss and UV patches; a new `stepping_stone` primitive builds each stone as one wobble outline through every ring, with continuous UVs, a worn top, a moss collar, a waterline band and a narrow foot. Render framing for the markers, offering, wall and overview was corrected so no figure hides a piece and nothing is cut off.
2. Ruined gatehouse breach. The three exposed purlins were parallel bars of falling length and read as a rack. Each now sags toward the collapse at its own pitch and yaw and ends in one or two splinters; a torn rafter hangs from the front purlin, and the snapped eave rafters under the collapse droop by 0.12 to 0.5.

The offline harness (`offline_harness.py` in the export folder; it loads the generator's builders with a small `mathutils` stand-in, no Blender) ran on all nine pieces after pass 2 and reports, for every piece: 0 inverted closed primitives, 0 wrong-facing roof pans or reliefs, 0 unsupported groups, 0 coplanar same-facing overlaps, 0 faces dropped by welding (`offline_harness.log`). Its tri counts match the exported GLBs. Its first runs, before pass 1, found 4 unsupported groups each in the Straight causeway and the ruined gate, and coplanar overlaps in six pieces; pass 1 cleared them.

---

## Placement proposal

### Where the rows can live

- Forest has no block in `BiomeDressing` (`Order` is GoldenRavine, AridBasin, Snowfields, MountainAscent). The rows are written in `at(...)` form for a Forest block there. The Forest's existing hero list is `SliceDressing.Hero`, which accepts `{ Id, Piece, X, Z, Yaw, Scale }` anywhere (heroes are not filtered by the slice corridor), so the X, Z and Yaw below also carry over as `{ Id, Piece, X, Z, Yaw, 1 }` once `SliceDressing.Pieces` has entries for the nine pieces with `Sink` set to the footing depth. SliceDressing has no flatness or road check of its own; the probe ran those checks here.
- The lake causeways need an absolute Y: the lake is carved by `LandmarkWorld`, and `Overworld.heightAt` reads 190 to 234 over the water. They belong with the basin builder, which already lays the rock approach they dress.
- `placement_probe.luau` ran BiomeDressing's own filters on every overworld row: `groundOk` (slope under 0.9, no channel or chasm, 16 from altars, 14 from encounter spots, `AvoidRoad` clearance) and `flatOk` (eight points at the given radius within 1.2 of the centre). "Grid" below is the worst ground deviation over a 5 x 3 grid covering the whole footprint.

### The pilgrim road

`Altar_BellTerrace>F2_HermitHut` (optional, 950 long, grade 140 to 160, every point 281 or more studs from an encounter) leaves the Bell Terrace and, at arc 550, passes 149 studs in front of the giant face's mouth. This plan treats it as the pilgrim road: a shelter that looks across the road at the face, then a burial ground beyond it. The main road to the Bamboo Shrine gets the intact gatehouse where it leaves the terrace, and a rest shelter with a roadside grave plot on its descent toward the BambooRidge rope bridge.

### Overworld rows

```lua
-- Gatehouses at valley entries. Yaw turns the front (+Z) toward the arriving traveller.
at("Bell_TerraceSouthGate", "Bell_Gatehouse_Intact", -2904.8, -2150.4, -43.1, { Road = true, Ground = true, Flat = 9, Sink = 1.61 }),
at("Bell_TempleBackGate", "Bell_Gatehouse_Ruined", -3469.0, -1906.8, 69.2, { Road = true, Ground = true, Flat = 9, Sink = 1.61 }),
at("Bell_CloisterGate", "Bell_Gatehouse_Ruined", -3840.4, -3829.5, 54.0, { Road = true, Ground = true, Flat = 9, Sink = 1.61 }),
-- Pilgrim road: the shelter faces the giant face's mouth across the road; the burial ground lies east of the road past the face.
at("Bell_FaceShelter", "Bell_Pilgrimage_Shelter", -3234.7, -2423.8, -69.3, { Ground = true, AvoidRoad = 22, Flat = 8, Sink = 1.22 }),
at("Bell_FaceBurial_Offering", "Bell_Burial_Offering", -3233.8, -2534.0, -96.5, { Ground = true, AvoidRoad = 14, Sink = 0.76 }),
at("Bell_FaceBurial_Markers", "Bell_Burial_Markers", -3223.9, -2532.9, -96.5, { Ground = true, AvoidRoad = 22, Sink = 1.05 }),
at("Bell_FaceBurial_Wall", "Bell_Burial_Wall", -3214.4, -2536.8, -96.5, { Ground = true, AvoidRoad = 30, Sink = 1.02 }),
-- Main road to the Bamboo Shrine: a roadside grave plot, then the rest shelter, both west of the road and facing it.
at("Bell_RoadGraves_Offering", "Bell_Burial_Offering", -2897.8, -2571.1, 107.5, { Ground = true, AvoidRoad = 13, Sink = 0.76 }),
at("Bell_RoadGraves", "Bell_Burial_Markers", -2906.4, -2568.4, 107.5, { Ground = true, AvoidRoad = 20, Sink = 1.05 }),
at("Bell_RoadShelter", "Bell_Pilgrimage_Shelter", -2919.6, -2601.7, 106.2, { Ground = true, AvoidRoad = 22, Flat = 8, Sink = 1.22 }),
```

| Row | Where | Ground | Checks | Why here |
|---|---|---|---|---|
| `Bell_TerraceSouthGate` | `Altar_BellTerrace>Altar_BambooShrine` arc 180, on the road (`edge(..., 0, 0, { Arc = 180, YawAdd = 180 })`) | grade 138.2 | grid 1.27, flatOk r9.2 0.15; altar 178, encounter spot 246, Warden 180 | Where the main road leaves the terrace plateau (grade 140 at the altar) and starts down into the Headwater valley (108.6 at arc 950), 178 studs from the altar. It answers the slice's timber gate on the arrival road (`GateTerrace`, `Bell_Timber_Gate`). |
| `Bell_TempleBackGate` | The basin route's forest stretch (`Layout.route`, 14 wide), 30 studs before its end at (-3440.3, -1895.7); not a terrain road | 181.4 | grid 1.42, flatOk r9.5 1.14 (passes, narrowly); nearest road 437 | The back door of the temple valley: the walkable route from the lake gate's landing climbs the rim and comes down here. A ruined gate marks a way in that nobody keeps. |
| `Bell_CloisterGate` | `Altar_BambooShrine>Altar_DesecratedCloister` arc 1340, on the road | grade 256.8 | grid 1.15, flatOk 0.04; encounter spot 172 | The saddle of the Cloister road (crest 256.5 to 256.8 between arcs 1300 and 1400); past it the road falls to the Desecrated Cloister at 200. A ruined gate at the pass announces the desecrated precinct. |
| `Bell_FaceShelter` | 40 studs east of the pilgrim road at arc 590; 200 studs out from the mouth and 60 across | 157.4 | grid 0.80, flatOk 0.36; encounter spot 409 | Rest with the face in view. The steps and the open front face the mouth across the road. It stands outside the Grove sightline lane (LaneHalf 16, LaneTo 170). |
| `Bell_FaceBurial_*` | Pilgrim road arcs 705 to 710, off 20 (altar), 30 (markers), 39 (wall), east side | 157.6 to 158.3; road 155.9 | grids 0.54, 0.89, 0.61 | Graves past the face on a slight rise above the road. From the road the altar comes first, the steles behind it, and the wall at the back holds the rising ground. |
| `Bell_RoadGraves*` | Main road arc 645, off -18 (altar) and -27 (markers) | 121.0 to 121.3; road 121.6 | grids 0.30, 0.76; encounter spot 189 | Travellers buried beside the road, 35 studs before the shelter. |
| `Bell_RoadShelter` | Main road arc 680, off -30 | 118.9; road 119.7 | grid 0.40, flatOk 0.23; encounter spot 226 | On the descent from the terrace toward the low point by the BambooRidge rope bridge (grade 108.6 at arc 950), on the flattest shoulder of that stretch (scan worst 0.40). |

### Lake causeways

The route across the lake is the colossal approach (`LandmarkWorld.colossalApproach`): terrain Rock fills with their top at water + 1 (151.5) over the lake at 150.5 (bed 148 on the shelf, 140 in the dish).

- Main path: tunnel exit (-3647.3, -2375.9) to the stair toe (-4036.9, -2305.6), 16 wide, 395.9 long, yaw -79.77.
- Gate branch: from 24 percent of the way back up the main path (-3943.4, -2322.5) to the gate point (-4057.8, -2086.2), 12 wide, 262.5 long, yaw -25.85.
- Shen's arena box (`Layout.shenLake().Arena`, also the lake gate's trigger): x -4006.0 to -3836.0, z -2365.6 to -2185.6. The main path's edge is inside it from about run 184 to 372; the branch's edge leaves it at about run 153.

Six bays, all outside the arena box by at least 13.9 studs, at runs measured from each path's start:

```lua
-- Main path (exit to stair toe): whole near the tunnel, then sunk, then only stones before the trial's open water
at("Bell_LakeCauseway_1", "Bell_Causeway_Straight", -3670.95, -2371.64, -79.77, { Y = 150.30, Sink = 2.42, Road = true }), -- run 4..44
at("Bell_LakeCauseway_2", "Bell_Causeway_Straight", -3710.32, -2364.53, -79.77, { Y = 150.30, Sink = 2.42, Road = true }), -- run 44..84
at("Bell_LakeCauseway_3", "Bell_Causeway_Broken", -3749.68, -2357.43, -79.77, { Y = 150.25, Sink = 2.50, Road = true }), -- run 84..124
at("Bell_LakeCauseway_4", "Bell_Causeway_Ford", -3789.05, -2350.32, -79.77, { Y = 150.30, Sink = 2.01, Road = true }), -- run 124..164, 19.4 short of the arena
-- Gate branch: broken by the arena, whole where it meets the gate steps
at("Bell_LakeGateCauseway_1", "Bell_Causeway_Broken", -4027.11, -2149.66, -25.85, { Y = 150.25, Sink = 2.50, Road = true }), -- run 172..212, 13.9 past the arena
at("Bell_LakeGateCauseway_2", "Bell_Causeway_Straight", -4044.55, -2113.66, -25.85, { Y = 150.30, Sink = 2.42, Road = true }), -- run 212..252
```

Basin-relative numbers for a data list in `LandmarkLayout` (Along and Across off the basin centre, Yaw off the basin front). The pivot (Z 0) goes at water + Float, so the bounding-box foot goes at water + Float - Sink:

| Bay | Model | Path, run | Along | Across | Yaw | Float | Sink |
|---|---|---|---|---|---|---|---|
| 1 | `Bell_Causeway_Straight` | main 24 | 511.1 | -38.4 | -173.77 | -0.20 | 2.42 |
| 2 | `Bell_Causeway_Straight` | main 64 | 471.4 | -34.1 | -173.77 | -0.20 | 2.42 |
| 3 | `Bell_Causeway_Broken` | main 104 | 431.6 | -29.7 | -173.77 | -0.25 | 2.50 |
| 4 | `Bell_Causeway_Ford` | main 144 | 391.9 | -25.4 | -173.77 | -0.20 | 2.01 |
| 5 | `Bell_Causeway_Broken` | branch 192 | 140.4 | 158.2 | -119.85 | -0.25 | 2.50 |
| 6 | `Bell_Causeway_Straight` | branch 232 | 120.5 | 192.9 | -119.85 | -0.20 | 2.42 |

Required before these can go in (changes to `LandmarkWorld`, not made here):

1. Lower the approach Rock fill under the kit stretches, or the terrain swallows the masonry: the 16-wide fill topped at 151.5 would bury the flank courses and the waterline band and leave a rock lip along each side. Top it at water - 2.5 (148.0) under the Straight and Broken bays, just above their footing bottoms (147.88 and 147.75), and at water - 1.0 (149.5) under the Ford, which beds its stones in it and leaves water 1 stud deep for anyone who slips off them. Widen the branch fill to 16 under its two bays (the pieces are 15.7 to 16.3 wide; the branch is 12).
2. Give the deck its walk collision from the pieces: the Stone sub-mesh's collision, or invisible treads at deck height (Z 0 + 1.5) in the way `colossalTempleCollision` treads the temple stair.
3. Keep them out of `Basin.Shallows`: `test_vesperhold_loader` keeps every Shallows piece clear of the approach paths, and these pieces sit on them. On the branch the bays are 16 wide against the path's 12, so recheck the existing Shallows pieces' clearance there after widening the fill.
4. If the Bellwood replacement moves the temple's foot frame, the stair toe and the path yaw move with it. Place the bays by run along the recomputed path (the same runs) rather than by the X and Z above.

Reveal check from numbers only (no Studio capture): the bays top out between 153.6 (Broken) and 154.5 (Ford) at their bollards, below the eye of a character standing at the tunnel exit (about 156.5), so they lead toward the temple without cutting across it.

### Considered and not proposed

- Headwater gorge crossings: `Altar_MonasteryGate>F3_RiverRavine` arc 1352 at (-2523.9, -2347.7), grade 127.3, and `F3_RiverRavine>Altar_BambooShrine` arc 289 at (-2611.9, -3012.6), grade 123.6. The gorge floor (89 to 119) is above `Frame.WaterY` 0, so it is dry mud, and both roads already cross on their own graded fill. A causeway with a wet band and waterline moss and no water would read wrong.
- The gateway-glade lake near (-1820, -1250) is the only other open water on the surface; the nearest road is 354 studs from it.
- An intact gate at the pilgrim road's own start (`Altar_BellTerrace>F2_HermitHut` arc 170, (-3006.9, -2166.1), yaw 21.3): the ground under its footprint varies by 1.90, more than the 1.61 footing, so it needs a small terrain pad first. Nearer the altar (arcs 20 to 60) its east tower would land on the main road. Listed in `candidates.luau` as `PilgrimGate_alt`.
- A gate on the face approach would stand in the Grove sightline lane and hide the mouth from the road.
- The Warden's graveyard (`BellGraves`, the HollowBellWarden at (-3060, -2060)) already has its graves set; the burial wall and altar stay off its fight pad.

### Integration notes

Kit slot rows in BiomeDressing's kit-row form (`{ name, family, archetype, X, Y, Z, subs }`) for a Forest block. The built family's default sink (0.3 under 12 high, otherwise 0.8) is wrong for these pieces, so every row above sets its own `Sink`. The `Arch` placeholder (piers at plus and minus 0.4 of the width) keeps the gate passage open. `SliceDressing.Pieces` takes a different form, a `Structure` entry with placeholder boxes per sub-mesh like `Bell_Timber_Gate`; those entries are not written here.

```lua
{ "Bell_Causeway_Straight", "b", "Slab", 15.66, 6.21, 40.05, "Bronze:112 Stone:7248" },
{ "Bell_Causeway_Broken", "b", "Slab", 16.27, 5.89, 39.96, "Stone:5232" },
{ "Bell_Causeway_Ford", "b", "Slab", 14.82, 6.17, 40.07, "Bronze:56 Stone:4416" },
{ "Bell_Gatehouse_Intact", "b", "Arch", 46.94, 50.18, 18.29, "Bronze:1920 Roof:7318 Stone:2324 Timber:9546" },
{ "Bell_Gatehouse_Ruined", "b", "Arch", 46.94, 50.18, 18.99, "Bronze:1728 Roof:5750 Stone:2504 Timber:8194" },
{ "Bell_Burial_Markers", "b", "Slab", 15.12, 8.21, 10.31, "Earth:360 Stone:2080" },
{ "Bell_Burial_Offering", "b", "Column", 7.45, 6.05, 5.04, "Bronze:496 Stone:818" },
{ "Bell_Burial_Wall", "b", "Wall", 21.25, 6.70, 4.68, "Stone:1928" },
{ "Bell_Pilgrimage_Shelter", "b", "Hall", 22.36, 21.63, 16.19, "Bronze:808 Roof:3086 Stone:1922 Timber:4690" },
```

- Size Y counts the modelled footing below Z 0: 0.76 to 1.61 studs on the land pieces, 2.01 to 2.50 on the causeways.
- Under BiomeDressing's `HARD` list the Stone and Timber sub-meshes collide; Roof, Bronze and Earth do not. The grave mounds (Earth) are walk-through.
- The glTF exporter prints "More than one shader node tex image used for a texture" once per export. It refers to the shared ORM image feeding both roughness and metallic through Separate Color; the GLBs carry Albedo, Normal and ORM as intended.
- Studio still has to confirm the import yaw on one asymmetric piece (the shelter's steps should face +Z) before the rows go in.

## Files

- Generator: `tools/blender/overworld/bellwood_extension.py`.
- Exports: `work/vesperhold-claude/bellwood-extension/Bell_*.glb` (9), `Bellwood_Ext_{Albedo,Normal,Roughness,Metallic,ORM}_2048.png`, `manifest.json`, `render_stats.json`, `run1.log` to `run4.log`.
- Probes: `placement_probe.luau`, `candidates.luau`, `water_probe.luau`, `scan_spots.luau` and their `.log` files in the same folder. Run each from the repo root with `work/bin/luau/luau.exe <file>`.
- Offline mesh checks: `offline_harness.py` and `offline_harness.log` in the same folder. Run with `python3 -B work/vesperhold-claude/bellwood-extension/offline_harness.py [piece names]` (Pillow and numpy are not needed; it reads the generator directly).
- Renders: `outputs/claude-open-world-2026-11-14/kit/bellwood/ext_*.png` (12).

## Open items

- Superseded by the integration below: the kit is uploaded and registered, and the land rows and the six lake bays are placed. The Play check is at the end of the Integration section.
- The lake bays follow the colossal temple's frame through `LandmarkWorld.approachPaths`, so a later temple move carries them with it.

## Integration (win-132, 2 December 2026)

- **Upload.** Kit `bellwood_ext`: 9 pieces, moderation Approved (`assets/BELLWOOD_EXT_KIT_UPLOADED.json`). `src/shared/BellwoodExtKitRegistry.luau` (22 sub-meshes) is generated by `python3 tools/assets/kit_registry.py bellwood_ext` from a verified LoadAsset readback, and SliceDressing loads it (`SliceDressing.RegistryModules`).
- **Land rows.** The six land pieces are `SliceDressing` kit pieces with stand-in recipes (`gatehouse` keeps the 21-stud passage open; `shelter`, `graves`, `offering`, `plotwall`). The ten rows above are in `SliceDressing.Hero`. The Cloister gate stands 12 studs back along its road from the planned spot (arc 1328, not 1340), because the planned footprint overlapped `RouteWaystone_02` by 3 studs; the moved gate clears it by 9.
- **Import yaw (the open Studio check).** Answered by the LoadAsset readback: the shelter's Stone sub, which carries the front steps, sits 0.8 studs toward the model's local -Z, while the roof and timber sit on the plinth centre. The import lands the authored front (Blender -Y, GLB +Z) on local -Z, as it does for every overworld kit. The rows aim the front by local +Z, so `SliceDressing.ImportYaw` turns the six land pieces half round.
- **Grave mounds.** The `Earth` sub is walk-through in the stand-in. The real meshes of a Structure piece all collide, as the older `grave` piece's mounds do.
- **Lake causeways.** The six bays stand on the colossal approach, built by `LandmarkWorld.causeways` from `Basin.ColossalTemple.Approach` in `LandmarkLayout.luau`. The paths come from `LandmarkWorld.approachPaths` and the runs and pivots from the table above; every bay lands within 0.005 stud of it. The three pieces are built alike at both ends, so no bay takes the land pieces' extra 180. The Ford's carved guide bollards face a player arriving from the tunnel. Under each bay the fill drops to its model's `Fill` (water - 2.5; the Ford water - 1), only when all six stand. The run is cut at each bay's ends, so the walk from the passage and between the decks stays dry. If a piece is missing, no bay stands and the old dry causeway stays. The Stone collides with precise convex decomposition.
- **Checks.** `tools/test_slice_dressing.luau` lists the six pieces against the manifest (bounds within 5%, sub tris exact) and checks their registry meshes. Its tile-readiness check now counts the tiles the fake writes for each prefilled cell, neighbours included.
- **Causeway checks.** `test_landmark_layout` checks the six bays, their bedding and the 21.5 studs clear of the Shen gate trigger. `test_vesperhold_loader` checks the dry approach without the bays, and with them that the fill beds under each bay only.
- **Play check (2 December 2026, single client, Development v185, the clean 41fc556 export).**
  - Land rows: all ten built from the uploaded meshes, each bottom its Sink below the ground (gatehouse 1.61, shelter 1.22, offering 0.76, markers 1.05, wall 1.02).
  - Gate passages: six capsule-height rays pass through each of the three gatehouses along the passage.
  - Facings: the shelter's steps face the path. The burial markers and the altar face the gravel path.
  - Causeways: all six bays stand on the planned frame (0.000 studs off). Decks and the terrain bed against the water:

    | Bay | Model | Deck | Bed |
    | --- | --- | --- | --- |
    | 1 | Straight | +1.43 | -0.57 |
    | 2 | Straight | +1.43 | -0.65 |
    | 3 | Broken | +0.63 | -0.76 |
    | 4 | Ford | +0.88 | -1.84 |
    | 5 | Broken | +0.63 | -1.69 |
    | 6 | Straight | +1.43 | -1.33 |

  - Walk (`work/win-132/playcheck_bellwood_server.luau`, WALK): Main 40/40 waypoints, the link to the branch 10/10, Branch 26/26. The water at the feet was never deeper than 1.03 studs.
  - The client fetched all 27 Bellwood extension, causeway and route assets.
  - Not seen: dusk, and two players at Bellwood.

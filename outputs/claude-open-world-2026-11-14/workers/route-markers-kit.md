# Route marker kit

This kit replaces the fit proxies in the world-routes audit ("Marker coverage") with eight purpose-built pieces: four waystones, a standing and a broken way-pillar, and two Colossus fragments. Everything is procedural Blender (no downloads, no Meshy, no Creator Store). There is no text on any piece.

Generator: `tools/blender/overworld/route_markers.py`. Run it headless with Blender 5.3 (`-b --python-exit-code 1 -P tools/blender/overworld/route_markers.py`). Set `ROUTE_NO_RENDER=1` to skip the renders and `ROUTE_ONLY=Name1,Name2` to build a subset.

Outputs: one GLB per piece plus `manifest.json` (triangle counts, bounds, sizes) and the three atlas PNGs in `work/vesperhold-claude/route-markers/` (git-ignored). Renders are in `outputs/claude-open-world-2026-11-14/kit/routes/`.

## Convention

- One Blender unit is one stud.
- Z=0 is grade. Parts of the fragments, drums and cairn feet continue below Z=0 so they sit in the ground. Placement Sink advice below is on top of that.
- Pivot is the centre of the base footprint. For `Route_Pillar_Broken` the pivot is the stump centre, so the stump lines up with the standing pillar; the drums lie off to the sides and the footprint is not centred on the pivot. For the fragments the pivot is the centre of the overall footprint at grade.
- Carved front faces Blender -Y, which is +Z in the GLB (Y up). This is the same axis the Qasr and Saltreach kits use. The Roblox import turns it to the model's local -Z (see Where the rows live).
- Every sub-mesh is under 18,000 triangles and nothing was decimated. One material per object, one shared 2048 px atlas (albedo, normal, roughness) in 16 cells of 512 px. Each cell holds a seamless 384 px tile padded with wrapped texels. The GLBs embed the atlas as JPEG (about 3.3 MB each).
- Cloth is thin two-sided geometry (opaque, no alpha). Nothing is animated or emissive.
- Several pieces are split into sub-meshes (stele, plinth, fittings) so each stays under the cap. All sub-meshes of a piece sit in one GLB at the same origin; import them together.

## Pieces

Sizes are bounds in studs, X by Y by Z including buried parts. Eye renders are at 5.5 studs camera height with a 5-stud scale figure; the mean luminance is on a 0-255 scale.

| Piece | What it is | Size X x Y x Z | Triangles (sub-meshes) | Eye luminance |
| --- | --- | --- | --- | --- |
| `Route_Waystone_Forest` | Mossy granite arch-top stele on a two-step plinth. Shallow-carved eight-spoke wheel, an offering niche with a stone ledge, and a bronze hook, backplate and bell. | 7.4 x 6.4 x 10.2 | 23,786 (stele 16,212; low plinth 4,346; upper plinth 2,640; ledge 260; bell hook 328) | 116.5 |
| `Route_Waystone_Snow` | Frost-rimed slate slab, strata-stepped, with a scoured windward face (-X), snow crust on the windward top, a skirt of snow-capped slate plates, two rope loops and eight cloth strips in faded red, ochre and indigo. | 7.3 x 7.2 x 10.3 | 13,498 (cairn base 6,602; stele 4,004; rope and cloth 2,892) | 130.3 |
| `Route_Waystone_Basin` | Pale sandstone marker with wind-scoured horizontal grooves, a salt-crust mound at the base, three stacked caravan chevrons carved on the front, and three small rubble blocks. | 9.1 x 6.5 x 9.6 | 19,990 (stele 17,688; salt crust 1,216; rubble 1,086) | 128.4 |
| `Route_Waystone_Mountain` | Dark basalt cairn of 12 unique cleaved stones (each its own polygon, seed and tilt) topped by an upright capstone with the wheel carved on it. | 6.6 x 4.9 x 10.1 | 12,884 (cairn 6,048; capstone 6,836) | 120.6 |
| `Route_Pillar_Standing` | Way-pillar 20.7 studs tall: moulded base, 16-flute shaft in five drums with misaligned joints, three vertical cracks, weathered capital with a broken corner. About 1.5 degrees of lean. | 5.9 x 5.9 x 21.1 | 14,408 (shaft 9,984; capital 2,164; base 2,260) | 128.9 |
| `Route_Pillar_Broken` | The same base and shaft snapped to a stump about 6 to 8 studs high with a jagged light fracture, plus three fluted drum segments (3.4, 3.0 and 2.7 studs long) half-buried beside it. | 15.4 x 10.7 x 9.1 | 21,940 (stump 7,392; drums 4,224, 4,032, 4,032; base 2,260) | 143.5 |
| `Colossus_Fragment_Shoulder` | Cracked limestone pauldron dome, shingled with lames, broken flank faces in lighter sharper fracture stone, salt at the ground line. | 28.9 x 25.6 x 17.0 (about 12 above grade) | 12,546 (one mesh) | 131.3 |
| `Colossus_Fragment_Fingers` | Three giant broken finger segments (20, 17 and 14 studs) lying half-buried at different angles, with joint creases and light fracture ends. | 42.2 x 35.1 x 15.2 | 26,640 (10,224; 8,496; 7,920) | 130.9 |

The fragments use the Saltreach Stone Hand palette: cream and buff limestone with restrained orange streaks, with fresh fracture faces lighter and chipped to sharp edges against the eroded skin.

Renders (all in `outputs/claude-open-world-2026-11-14/kit/routes/`): `<Piece>_eye.png` for every piece, `<Piece>_detail.png` close-ups for the Forest, Snow, Basin and Mountain waystones (relief and cloth), and `route_markers_lineup_150.png` (all eight at 150 studs). At 150 studs the waystones read as a headstone with a wheel, a rope-wrapped slab, a chevron slab and a stacked cairn; the pillars read as a fluted column and a stump with drums; the fragments read as a dome and two propped fingers.

## Known weaknesses

- The Basin chevrons and the carved edges on the Forest and Mountain wheels still show a slight stair-step at 7 studs because the groove colour is assigned per face. The grooves read clearly at normal viewing distance. A baked normal or decal pass would remove it.
- The Shoulder skin is stretched by its cylindrical UVs and looks a little like wood grain from the front. The lames are visible but soft. It reads as a broken armoured dome, not as an obvious shoulder, so keep it distant from players or pair it with the Stone Hand context.
- The Fingers are plain tapered rounded segments with bulged joints. The nail on the third finger is faint.
- The Basin stele is 17,688 triangles, close to the 18,000 cap. Do not add detail to it.
- Play on 2 December 2026 showed the atlas imported on the two pieces visited (see Integration). Collision and uploaded asset sizes are not checked.

## Replacing the proxies

All scales are 1. The new pieces are larger than the proxies they replace (the Forest waystone is 10 studs against a roughly 6-stud proxy at Scale 0.65), so each row also raises `Flat` to cover the footprint. Where a row says Sink, drop the piece into the ground by that many studs on slopes; the pieces already extend below grade.

| Row | Biome and edge | Replace (proxy and scale) with | Scale | Flat | Sink |
| --- | --- | --- | --- | --- | --- |
| RouteWaystone_01 | Forest Altar_BambooShrine>DesecratedCloister | `Route_Waystone_Forest` (was Bell_Shrine_Roadside 0.65) | 1 | 7 | 0.3 |
| RouteWaystone_02 | Forest same edge | `Route_Waystone_Forest` | 1 | 7 | 0.3 |
| RouteWaystone_03 | Forest Altar_BellTerrace>BambooShrine | `Route_Waystone_Forest` | 1 | 7 | 0.3 |
| RouteWaystone_04 | Forest same edge | `Route_Waystone_Forest` | 1 | 7 | 0.3 |
| RouteFragment_05 | AridBasin Altar_BasinCistern>B3_KilnWorks | `Colossus_Fragment_Shoulder` (was Basin_Statue_Head 0.35) | 1 | 20 | 0 |
| RoutePillar_06 | AridBasin B3_KilnWorks>M1_PassFoot | `Route_Pillar_Standing` (was Salt_Pillar_Shrine_A 0.7) | 1 | 6 | 0.3 |
| RouteWaystone_07 | MountainAscent B3_KilnWorks>M1_PassFoot | `Route_Waystone_Mountain` (was Mtn_Wind_Cairn 0.8) | 1 | 5 | 0.2 |
| RoutePillar_08 | MountainAscent M1_PassFoot>M2_RockSteps | `Route_Pillar_Standing` (was Snow_Ruin_Pillar 1) | 1 | 6 | 0.3 |
| RouteWaystone_09 | MountainAscent M2_RockSteps>Altar_MountainRefuge | `Route_Waystone_Mountain` | 1 | 5 | 0.2 |
| RouteWaystone_10 | GoldenRavine G4_FarSide>B1_CaravanDescent | `Route_Waystone_Basin` (was Amber_Cairn 1.5) | 1 | 8 | 0.3 |
| RouteWaystone_11 | AridBasin B1_CaravanDescent>Altar_BasinCistern | `Route_Waystone_Basin` (was Salt_Cairn 1.5) | 1 | 8 | 0.3 |
| RoutePillar_12 | GoldenRavine G3_Crossing>G4_FarSide | `Route_Pillar_Broken` (was Amber_Lantern_Stone 1) | 1 | 10 | 0.3 |
| RoutePillar_13 | MountainAscent Altar_MountainRefuge>M4_ThousandSteps | `Route_Pillar_Broken` | 1 | 10 | 0.3 |
| RouteWaystone_14 | Forest Altar_BambooShrine>S1_HeadwaterGorge | `Route_Waystone_Forest` | 1 | 7 | 0.3 |
| RouteWaystone_15 | Snowfields Altar_BambooShrine>S1_HeadwaterGorge | `Route_Waystone_Snow` (was Frost_Cairn 0.65) | 1 | 7 | 0.5 |
| RoutePillar_16 | Snowfields S1_HeadwaterGorge>Altar_SnowRefuge | `Route_Pillar_Standing` | 1 | 6 | 0.3 |
| RouteWaystone_17 | Snowfields same edge | `Route_Waystone_Snow` | 1 | 7 | 0.5 |
| RoutePillar_18 | Snowfields Altar_SnowRefuge>S5_WhitePass | `Route_Pillar_Broken` | 1 | 10 | 0.3 |
| RouteWaystone_19 | Snowfields same edge | `Route_Waystone_Snow` | 1 | 7 | 0.5 |
| RoutePillar_20 | Snowfields same edge | `Route_Pillar_Standing` | 1 | 6 | 0.3 |
| RouteWaystone_21 | MountainAscent M1_WhitePassFoot>Altar_MountainRefuge | `Route_Waystone_Mountain` | 1 | 5 | 0.2 |
| RoutePillar_22 | MountainAscent same edge | `Route_Pillar_Broken` | 1 | 10 | 0.3 |
| RouteWaystone_23 | MountainAscent same edge | `Route_Waystone_Mountain` | 1 | 5 | 0.2 |

Counts: five Forest waystones, three Snow, two Basin, four Mountain (23 total with the pillars and the fragment: 14 waystones, 8 pillars, 1 fragment). Pillars alternate between standing (06, 08, 16, 20) and broken (12, 13, 18, 22) so no long run reads as a repeat. `Colossus_Fragment_Fingers` has no row in the audit. It is available as a second fragment (for example beside the Shoulder at row 05, which would need Flat 25 or more) if the lead wants one more landmark.

Placement notes: the audit rows sit 15 to 30 studs off the road and clear their planned footprints, and the new footprints are larger (the Shoulder is 29 studs across, the broken pillar 15). Check the clearance for rows 05, 12, 13, 18 and 22 before placing. Face the carved front (-Y in Blender, +Z in the GLB) toward the road. The Forest and Mountain wheels, the Basin chevrons and the Forest niche are all on that face.

## Integration in Roblox (win-132, Claude)

**Uploads.** All eight pieces uploaded and Approved. Registry `assets/ROUTES_KIT_UPLOADED.json`; `src/shared/RoutesKitRegistry.luau` is generated by `tools/assets/kit_registry.py routes` (`registry_readback.py region` reads the routes kit). Model asset IDs: Forest 131188559933827, Snow 101113004830670, Basin 84471854652540, Mountain 82524518801662, Standing 135909617684174, Broken 116305826533589, Shoulder 89360838809504, Fingers 101837218788058.

**Where the rows live.** `BiomeDressing` places 18 rows through `routeMarker` (kit rows `ROUTES_KIT` and `ROUTES_BASIN_KIT`). `SliceDressing.Hero` places the five Forest rows (`Route = <road>`). Every piece is at Scale 1. `Overworld.routeFace` turns local +Z to the nearest point of the row's own road. The Roblox import lands the authored front (Blender -Y, GLB +Z) on the model's local -Z, so `ImportYaw` (180, in `BiomeDressing` and `SliceDressing`) turns each piece half round at build, so the carved front faces the road. Evidence (win-132 Edit-mode readback): the Forest waystone's ledge and bell hook sit at local z -1.18 and -1.41.

**Sink replaces Flat.** A piece stands on its bounding-box foot, so Sink = its depth below grade (the manifest's min_y) + the bedding in this doc's Sink column + the ground's fall across the footprint (corners and edge midpoints at the placed yaw). The downhill edge stays bedded. Sites were chosen so the footprint's relief (fall plus rise) is within 2 studs for the waystones and the standing pillar, 2.5 for the broken pillar and 4 for the Shoulder, which caps how far the uphill side buries.

**Moves.** Thirteen rows stand on the audit's spot. These moved because the larger footprint was too steep there or too close to the road:

| Row | Audit spot | Placed | Change |
| --- | --- | --- | --- |
| RouteFragment_05 | (-8500, -3255) | (-8505.1, -3251.4) | 6 studs, clear of the road at any yaw |
| RoutePillar_08 | (-8078, -5327) | (-8076.3, -5325.5) | 2 studs |
| RouteWaystone_09 | (-7917, -6170) | (-7921.1, -6173.6) | 5 studs |
| RouteWaystone_10 | (-7219, -3015) | (-7218.7, -3015.6) | under 1 stud |
| RoutePillar_13 | (-7590, -7006) | (-7603.7, -6818.1) | 195 studs back along the road toward the Mountain Refuge, as a standing pillar: no ground within 240 studs either way keeps the broken pillar's relief within 2.5 |
| RoutePillar_16 | (-2913, -5499) | (-2910.2, -5502.6) | 5 studs |
| RoutePillar_20 | (-5276, -6863) | (-5308.1, -6863.6) | 30 studs along the road |
| RouteWaystone_21 | (-6122, -6852) | (-6123.1, -6842.2) | 10 studs nearer the road (13 from its centre line) |
| RoutePillar_22 | (-6697, -6426) | (-6609.6, -6462.5) | 90 studs back toward the White Pass foot, as a standing pillar (the broken one needed a 185-stud move) |
| RouteWaystone_23 | (-7383, -6724) | (-7378.1, -6722.6) | 5 studs |

The broken pillar now stands at 12 and 18 only, with the standing pillar at 06, 08, 13, 16, 20 and 22. `Colossus_Fragment_Fingers` is registered but not placed: with the Shoulder in, the Arid Basin plan is at 3.39M of its 3.4M LOD triangle budget.

**Checks.**

| Check | Result |
| --- | --- |
| `test_biome_dressing` | 20,168 passed, 0 failed; all 18 rows kept by the ground filter, none overlapping another hero |
| `test_slice_dressing` (plain Luau) | 1,359 passed, 0 failed |
| `test_kit_registry.py` | 28 OK |
| `audit_world_routes.luau` | 0 proposed rows (was 23); 306 placeholders, unchanged; longest marker gap 606 studs (the audit proposes rows only past 650) |

The audit's buried road samples rose from 46 to 55. The three existing buried stretches on the roads through the Qasr Melh town pad grew with the pad's wider blend; no marker sits there.

**Play check (2 December 2026, single client, Development v185, the clean 41fc556 export).**
- `RouteWaystone_03` (Forest) at (-2866, 131.8, -2458) stands built from its mesh with the wheel face toward the road, so the ImportYaw turn holds.
- `RouteFragment_05` (Shoulder) at (-8505.1, 128.0, -3251.4) lies half-buried beside the kiln road. Up close its stretched cylindrical UVs show as streaks, as the renders predicted. In the two-player test the second client fetched it too.
- Not seen yet: rows 15 to 20 on the Snowfields roads, collision, and the markers at night.

**Revision items from the renders.**
- The Basin stele's scoured grain reads a little like wood.
- The chevrons and wheel grooves stair-step, as noted above.
- The Shoulder reads as a dome before it reads as armour.

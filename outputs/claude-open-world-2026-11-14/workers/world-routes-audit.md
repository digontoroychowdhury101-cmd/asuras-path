# World routes audit

The audit sampled 37 graded roads at up to 10-stud intervals, for 5,698 road samples. It found 31 unsupported and 25 supported road samples more than 6 studs above ground, and 46 more than 4 studs below ground. Four main or alternate edges lack a graded road. The sampled paths cross seven region borders, with zero water or unexpected region samples. Coordinates are (X, Y, Z).

## Fixed in win-131/132

- **SummitSteps.** The flight was previously buried by about 11 studs. The terrain now follows the slab with 6-stud fades at both ends. The supplied snapshot and the rerun both use the new terrain and found zero buried or floating samples on the eight-point slab trace. The underlying road went from six buried samples to two when the audit recognized the ramp footprint. Four of the flagged samples were inside the footprint, where the ramp carries the route and the 30-degree road grade rule is waived. The summit edge had zero float samples in both runs. Across all roads, buried samples fell from 50 to 46 and float counts stayed at 31 unsupported and 25 supported. In Play on 2 December 2026 a scripted walk up the flight reached 16/16 waypoints and the Antechamber (feet at 1550.8) with no falls. Two plain red pillar Parts with no lintel stand beside the flight; they are older blockout, not win-132.
- **Amberfall market street.** The 330-stud graded road from `G1_MouthSurface` to `Altar_RavineOverlook` contributed 40 samples in both runs. The market gate is 3.5 studs from a graded sample, down from 282 studs in the original report. Both win-132 audit runs found zero off-road gates. The road-only junction has no pad, pin or marker requirement. The Amber Cave pin formerly listed in the report now falls within the 250-stud road threshold.

## Findings by severity

1. **The Amberfall main road dips below the stone deck.** `Altar_RavineOverlook>G3_Crossing` and `G3_Crossing>G4_FarSide` follow the straight deck at Z -3150. The audit classifies 12 and 19 samples as unsupported where the road grade falls more than 6 studs below the deck. The grade reaches Y 280 at `G3_Crossing`, about 12 studs below the deck surface. Those road samples sit up to 450 studs above the chasm floor. [Overworld.luau:893](../../../src/shared/Overworld.luau#L893), [OverworldService.luau:244](../../../src/server/Services/OverworldService.luau#L244)
2. **The shelf crossing has buried ramps.** The alternate edge `Altar_RavineOverlook>G4_FarSide` uses the shelf ramps and rope bridge. ShelfEast is 31.8 studs below ground at (-5708, 266, -3239), and ShelfWest is 62.6 studs below at (-6082, 100, -3459). Their grades are 74.8% and 67.2%. Both ramps meet ShelfBridge at its endpoints. The three structures plus straight rim approaches total 1,520 studs along the slopes. The reverse 800-stud shortcut `G4_FarSide>Altar_RavineOverlook` uses ChainLift. Its grounded stations at (-6330, 289, -3180) and (-5590, 302, -3180) use prompt transit across 740 horizontal studs. [Overworld.luau:475](../../../src/shared/Overworld.luau#L475), [OverworldService.luau:471](../../../src/server/Services/OverworldService.luau#L471)
3. **Three main edges through the cave section have no road.** `Altar_DesecratedCloister>F6_GullyCave`, `F6_GullyCave>G1_AmberCave` and `G1_AmberCave>Altar_RavineOverlook` hit the underground exclusion. The surface mouths are (-4950, 308, -3500) and (-5300, 297, -3350), 420.5 and 42.4 studs from the market road. The blockout portal builder makes arches. The script found no mapped crossing for the optional `G3_Crossing>G3_Grotto` descent to (-5900, -60, -3000). [Overworld.luau:611](../../../src/shared/Overworld.luau#L611), [OverworldService.luau:396](../../../src/server/Services/OverworldService.luau#L396)
4. **Two road samples past SummitSteps are still buried.** On `M4_ThousandSteps>Altar_ColosseumAntechamber`, both samples are beyond the upper end of the bed. The deepest is 8.6 studs below ground at (-7203, 1541, -7982). The road's maximum sampled ground grade outside the bed is 54.5%. At the Qasr Melh terrace, `B3_KilnWorks>B4_SaltPan` still has 16 buried samples, reaching 12.8 studs below ground at (-8685, 140, -3359).
5. **White Pass has the biggest border change.** `S5_WhitePass>M1_WhitePassFoot` crosses at (-5600, 838, -6767). Ground drops 12.5 studs over 30, with a largest 5-stud step of 2.6. win-132 tried raising `M1_WhitePassFoot` from Y 700 to 780. That eased the drop to 7.0 studs over 30, but `Overworld.baseAt` weights every node by 1/d^2, so the raise moved the ground everywhere. It lifted 16 encounter spawns 0.5 to 12 studs off their ground (Fo07 in the Forest to Sn06 by the pass) and buried three more road samples. Reverted. A fix needs a term with local reach, such as a ramp or ease across the border. Pavement continues through the boundary. The other material changes are Ground to Pavement on `Altar_BambooShrine>S1_HeadwaterGorge` at (-2757, 290, -4200) and Ground to Limestone on `G4_FarSide>B1_CaravanDescent` at (-7600, 163, -3041).
6. **306 placements within 60 studs use the source fallback.** Frostmere has 156, the Ashen Stair 77 and Saltreach 73. Amberfall has zero planned kit fallbacks. Examples include Snowfields `Trail_M1_002` at (-2830, 478, -5171) on `S1_HeadwaterGorge>Altar_SnowRefuge`, `ThousandStepsGate` at (-7400, 1300, -7300) on `Altar_MountainRefuge>M4_ThousandSteps`, and `CanyonGate_N` at (-8950, 161, -3920) on `Altar_BasinCistern>B5_Canyon`.

A fallback is a placement from `BiomeDressing.plan` with neither a complete mesh-ID set after slot resolution and the hero fallback nor a registered asset fit. The service uses primitive silhouettes or step blocks when these sources and any Studio template fail. The script prints each affected placement and lists nearby primitive Blockout structures separately. Water uses the terrain packer's waterline and dry-chasm rule. [BiomeDressingService.luau:169](../../../src/server/Services/BiomeDressingService.luau#L169), [line 211](../../../src/server/Services/BiomeDressingService.luau#L211), [line 285](../../../src/server/Services/BiomeDressingService.luau#L285), [OverworldTerrainCompute.luau:82](../../../src/server/Services/OverworldTerrainCompute.luau#L82)

### Pins and landmark origins over 250 studs from a road

| Pin or origin (X, Y, Z) | Studs | Nearest graded edge |
| --- | ---: | --- |
| Broken Bell Tower (-5100, 300, -3950) | 670.7 | `G1_MouthSurface>Altar_RavineOverlook` |
| Salt Palace (-9560, 158, -2310) | 616.2 | `Altar_BasinCistern>B6_DuneRuin` |
| Broken Ravine Bridge (-6050, 292, -2600) | 550.0 | `G3_Crossing>G4_FarSide` |
| Vesperhold (-2800, 650, -6400) | 453.7 | `S1_HeadwaterGorge>Altar_SnowRefuge` |
| Gully Cave (-4950, 150, -3500) | 420.5 | `G1_MouthSurface>Altar_RavineOverlook` |
| Cliff Monastery (-6160, 196, -3720) | 370.7 | `G4_FarSide>G4_NorthRim` |

These are horizontal distances to the nearest graded sample. Local approaches can exist beyond the graded road network.

## Marker coverage

The audit measures connected main-road runs with no landmark, shrine, waystone, pillar or fragment within 150 studs in 3D. It stops each run at an unbuilt edge. Trail stakes aren't counted as waystones. Times use 22.4 studs/s over the horizontal road length.

| Gap, from edge and (X, Y, Z) to edge and (X, Y, Z) | Studs | Seconds |
| --- | ---: | ---: |
| `Altar_BasinCistern>B3_KilnWorks` (-8372, 155, -2912) to `M2_RockSteps>Altar_MountainRefuge` (-7752, 949, -6354) | 3,795 | 169 |
| `Altar_BambooShrine>S1_HeadwaterGorge` (-2565, 224, -3752) to `S1_HeadwaterGorge>Altar_SnowRefuge` (-3280, 611, -6274) | 2,916 | 130 |
| `Altar_SnowRefuge>S5_WhitePass` (-3536, 622, -6469) to `S5_WhitePass>M1_WhitePassFoot` (-5678, 781, -6716) | 2,519 | 112 |
| `M1_WhitePassFoot>Altar_MountainRefuge`, (-5941, 737, -6730) to (-7612, 990, -6563) | 1,951 | 87 |
| `G4_FarSide>B1_CaravanDescent` (-6727, 292, -3160) to `B1_CaravanDescent>Altar_BasinCistern` (-8087, 66, -2447) | 1,846 | 82 |
| `Altar_BambooShrine>Altar_DesecratedCloister`, (-2740, 220, -3657) to (-4249, 216, -3908) | 1,630 | 73 |
| `Altar_BellTerrace>Altar_BambooShrine`, (-2924, 139, -2130) to (-2594, 207, -3450) | 1,496 | 67 |

The 23 sites target 750-stud spacing within long gaps. Each is 15 to 30 studs off a graded centerline and clears the planned footprint bounds. Eight ground probes around each footprint stay within 1.2 studs of its center height. The named pieces are fit proxies, including the statue head for the Colossus fragment. The five Forest rows use Bellwood's `SliceDressing` piece and need its placement format for integration.

```lua
at("RouteWaystone_01", "Bell_Shrine_Roadside", -3149, -3686, -163, { Scale = 0.65, Ground = true, Flat = 5 }), -- Forest Altar_BambooShrine>Altar_DesecratedCloister, 28.5 off, Y 229.6
at("RouteWaystone_02", "Bell_Shrine_Roadside", -3836, -3853, -36, { Scale = 0.65, Ground = true, Flat = 5 }), -- Forest Altar_BambooShrine>Altar_DesecratedCloister, 21.7 off, Y 257.0
at("RouteWaystone_03", "Bell_Shrine_Roadside", -2866, -2458, 106, { Scale = 0.65, Ground = true, Flat = 5 }), -- Forest Altar_BellTerrace>Altar_BambooShrine, 22.2 off, Y 125.7
at("RouteWaystone_04", "Bell_Shrine_Roadside", -2692, -3138, 47, { Scale = 0.65, Ground = true, Flat = 5 }), -- Forest Altar_BellTerrace>Altar_BambooShrine, 22.0 off, Y 138.8
at("RouteFragment_05", "Basin_Statue_Head", -8500, -3255, 125, { Scale = 0.35, Ground = true, Flat = 7 }), -- AridBasin Altar_BasinCistern>B3_KilnWorks, 21.8 off, Y 123.1
at("RoutePillar_06", "Salt_Pillar_Shrine_A", -8492, -4013, 82, { Scale = 0.7, Ground = true, Flat = 7 }), -- AridBasin B3_KilnWorks>M1_PassFoot, 16.6 off, Y 250.5
at("RouteWaystone_07", "Mtn_Wind_Cairn", -8280, -4679, -96, { Scale = 0.8, Ground = true, Flat = 3 }), -- MountainAscent B3_KilnWorks>M1_PassFoot, 15.4 off, Y 283.7
at("RoutePillar_08", "Snow_Ruin_Pillar", -8078, -5327, -132, { Scale = 1, Ground = true, Flat = 3 }), -- MountainAscent M1_PassFoot>M2_RockSteps, 21.7 off, Y 573.2
at("RouteWaystone_09", "Mtn_Wind_Cairn", -7917, -6170, 48, { Scale = 0.8, Ground = true, Flat = 3 }), -- MountainAscent M2_RockSteps>Altar_MountainRefuge, 27.5 off, Y 837.4
at("RouteWaystone_10", "Amber_Cairn", -7219, -3015, 152, { Scale = 1.5, Ground = true, Flat = 4 }), -- GoldenRavine G4_FarSide>B1_CaravanDescent, 16.6 off, Y 234.3
at("RouteWaystone_11", "Salt_Cairn", -7858, -2864, 83, { Scale = 1.5, Ground = true, Flat = 5 }), -- AridBasin B1_CaravanDescent>Altar_BasinCistern, 21.6 off, Y 156.8
at("RoutePillar_12", "Amber_Lantern_Stone", -6196, -3121, 148, { Scale = 1, Ground = true, Flat = 3 }), -- GoldenRavine G3_Crossing>G4_FarSide, 21.8 off, Y 288.9
at("RoutePillar_13", "Snow_Ruin_Pillar", -7590, -7006, 41, { Scale = 1, Ground = true, Flat = 3 }), -- MountainAscent Altar_MountainRefuge>M4_ThousandSteps, 21.5 off, Y 1119.8
at("RouteWaystone_14", "Bell_Shrine_Roadside", -2658, -4051, 134, { Scale = 0.65, Ground = true, Flat = 5 }), -- Forest Altar_BambooShrine>S1_HeadwaterGorge, 27.8 off, Y 267.2
at("RouteWaystone_15", "Frost_Cairn", -2625, -4825, -92, { Scale = 0.65, Ground = true, Flat = 5 }), -- Snowfields Altar_BambooShrine>S1_HeadwaterGorge, 21.5 off, Y 442.5
at("RoutePillar_16", "Snow_Ruin_Pillar", -2913, -5499, -38, { Scale = 1, Ground = true, Flat = 3 }), -- Snowfields S1_HeadwaterGorge>Altar_SnowRefuge, 22.5 off, Y 484.9
at("RouteWaystone_17", "Frost_Cairn", -3165, -6124, -85, { Scale = 0.65, Ground = true, Flat = 5 }), -- Snowfields S1_HeadwaterGorge>Altar_SnowRefuge, 27.8 off, Y 594.3
at("RoutePillar_18", "Snow_Ruin_Pillar", -3984, -6610, 22, { Scale = 1, Ground = true, Flat = 3 }), -- Snowfields Altar_SnowRefuge>S5_WhitePass, 21.5 off, Y 630.0
at("RouteWaystone_19", "Frost_Cairn", -4649, -6554, -40, { Scale = 0.65, Ground = true, Flat = 5 }), -- Snowfields Altar_SnowRefuge>S5_WhitePass, 27.5 off, Y 669.5
at("RoutePillar_20", "Snow_Ruin_Pillar", -5276, -6863, 23, { Scale = 1, Ground = true, Flat = 3 }), -- Snowfields Altar_SnowRefuge>S5_WhitePass, 21.7 off, Y 847.2
at("RouteWaystone_21", "Mtn_Wind_Cairn", -6122, -6852, -17, { Scale = 0.8, Ground = true, Flat = 3 }), -- MountainAscent M1_WhitePassFoot>Altar_MountainRefuge, 22.5 off, Y 810.1
at("RoutePillar_22", "Snow_Ruin_Pillar", -6697, -6426, -164, { Scale = 1, Ground = true, Flat = 3 }), -- MountainAscent M1_WhitePassFoot>Altar_MountainRefuge, 17.4 off, Y 1038.4
at("RouteWaystone_23", "Mtn_Wind_Cairn", -7383, -6724, -6, { Scale = 0.8, Ground = true, Flat = 3 }), -- MountainAscent M1_WhitePassFoot>Altar_MountainRefuge, 21.9 off, Y 1002.9
```

## Verification

The verbose compatibility audit exited 0 and printed its Summary and PASS lines. Windows denied the scratchpad wrapper's Python launch, so the rerun used the standalone Python 3.13 interpreter bundled with Blender. The direct Luau run printed the same Summary. The audit syntax compile and all 14 steps of `bash tools/verify_all.sh` passed with a temporary place build. The `roadPoints` copy matches the executable source at `Overworld.luau:749–809`, and the audit verified road selection, lengths and points against the live terrain cache.

Studio is needed to check road visibility, deck and ramp collision, actual mesh placement and bounds, uploaded asset access, and foot travel to the off-road origins. Multiplayer and device profiling remain unverified.

## Fixed in win-128 (Claude)

- **Amberfall deck alignment:** the road builder (`Overworld.luau`, road loop) now reads `Blockout.Bridges`.
  - Edges carried by a stone deck are graded straight along it.
  - Edges carried by a rope bridge (the shelf route) get no graded road, the same as shortcuts. The ramps and the rope bridge carry the walk.
  - This script copies the same rule.
  - After the fix: unsupported floats fell from 143 to 31. The rest lie on the deck line, where the graded road dips to the `G3_Crossing` node (Y 280), 12 studs under the deck surface (292). The deck carries the player.
- **Chain lift pylons** now stand on the far side of the lift line, clear of the straight deck road. All four place; three placed before.
- **Play check:** `captures/win/amberfall_deck_road_straight.jpg` shows the road running straight onto the deck from the Overlook rim.
- **Still open:** `G3_Crossing` sits about 12 studs below the deck, and the shelf ramps still intersect the ground.

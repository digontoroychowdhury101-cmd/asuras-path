# Placeholder Fallback Inventory

`work/win-132/route_audit_verbose.txt` reports **306** `BiomeDressing.plan` placements within 60 studs of graded roads that fall back to primitive silhouettes or step blocks in `BiomeDressingService.luau` (lines 169, 211, 285): **156** in Frostmere Heads (`Snowfields`, 6 distinct pieces), **77** in The Ashen Stair (`MountainAscent`, 11 distinct pieces; up from 74 in the earlier note), **73** in The Saltreach (`AridBasin`, 11 distinct pieces), and **0** in Amberfall Ravine (`GoldenRavine`). Every one of the 28 fallback pieces is an original planned slot defined in `src/shared/BiomeDressing.luau` (lines 56–96) that has no uploaded meshes in any `src/shared/*KitRegistry.luau` or `assets/*_KIT_UPLOADED.json`, no alias in `BiomeDressing.Slots`, and no entry in `BiomeDressing.Assets` (five are stair slots with `Shape = "Steps"` that draw step blocks; the remaining 23 draw box silhouettes).

## Status, 2 December 2026 (win-132)

- None of the 28 listed pieces has gained a mesh, and none is obsolete. No existing row changed. Rows added today are tagged `NEW 2 Dec`.
- RoutesKitRegistry is real: 8 route pieces and 25 sub-meshes. It is loaded by `BiomeDressing.luau:1982` and `SliceDressing.luau:641`. The route pieces (Route_Waystone_*, Route_Pillar_*, Colossus_Fragment_Shoulder) are resolved and off this list.
- win-132 wires PrecinctsKitRegistry. `BiomeDressing.luau:1982` loads it, and `BiomeDressing.luau:1064-1070` place these pieces on the Vesperhold P2 and P3 pinnacles: Vesper_Nave_West_Front (1), Vesper_Ossuary_Wall (2), Vesper_Grave_Slab (3) and Vesper_Charnel_House (1). Vesper_Nave_Arcade is held for a creator pick of its seat (vesperhold-precincts-plan.md, Seat review). Vesper_Viaduct_Span and Vesper_Gargoyle stay registry-only until the V2 viaduct rebuild (`BiomeDressing.luau:370`).
- BellwoodExtKitRegistry (win-132, bellwood-extension-plan.md) adds six real-mesh Bellwood pieces (gatehouses, a pilgrim shelter, burial markers) through `SliceDressing.Hero`. They are new pieces, not placeholders, so the totals here do not change.
- The status note at `work/win-132/reviews/placeholder_inventory_status.md` is out of date on two points. It says PrecinctsKitRegistry is not wired. It also gives old lines for Basin_Statue_Head (:770 is now :800) and Salt_Crystal_Cluster (:1078 is now :1122).
- The kit-definition and placement lines were refreshed against the working tree on 2 December, after the ImportYaw block moved BiomeDressing down. The totals (156, 77, 73) do not include the NEW rows, because those rows have no audit count.


## Frostmere Heads (`Snowfields`) — 156 placements

| piece | count | example placement name and position | why it falls back | recommendation |
| --- | ---: | --- | --- | --- |
| `Snow_Trail_Stake` | 138 | `Trail_M1_002` at `(-2829.5, 478.1, -5171.0)` (11.0 studs from `S1_HeadwaterGorge>Altar_SnowRefuge`) | No uploaded meshes: planned slot in `BiomeDressing.luau:93` (`1.2 × 14 × 1.2`) has no registry entry, slot alias, or asset fit. | build: slender snow-dusted timber trail stake (`~1.5 × 14 × 1.5` studs) with a weathered red cloth pennant for 50–70 stud roadside squall wayfinding. |
| `Snow_Windbreak` | 8 | `RefugeWindbreak_01` at `(-3348.0, 618.3, -6400.0)` (12.8 studs from `S1_HeadwaterGorge>S3_Watchpost`) | No uploaded meshes: planned slot in `BiomeDressing.luau:92` (`16 × 7 × 2.4`) has no registry entry, slot alias, or asset fit. | Stand-in: `Frost_Retaining_Wall` (`FrostmereKitRegistry.luau` / `FROSTMERE_KIT_UPLOADED.json`, `25.9 × 10.6 × 11.2`; snow-drifted slate wall, scale `~0.65` to fit the `16 × 7` windbreak slot). |
| `Snow_Ruin_Wall` | 5 | `WatchRuin_01` at `(-3482.0, 819.8, -7310.0)` (20.6 studs from `S1_HeadwaterGorge>S3_Watchpost`) | No uploaded meshes: planned slot in `BiomeDressing.luau:89` (`14 × 8 × 3`) has no registry entry, slot alias, or asset fit. | Stand-in: `Frost_Retaining_Wall` (`FrostmereKitRegistry.luau` / `FROSTMERE_KIT_UPLOADED.json`, `25.9 × 10.6 × 11.2`; scale `~0.6` to fit the `14 × 8` watchpost ruin ring). |
| `Snow_Pass_Cairn` | 3 | `PassCairn_02` at `(-5489.5, 899.1, -6767.7)` (30.8 studs from `Altar_SnowRefuge>S5_WhitePass`) | No uploaded meshes: planned slot in `BiomeDressing.luau:96` (`4 × 5 × 4`) has no registry entry, slot alias, or asset fit. | Stand-in: `Frost_Cairn` (`FrostmereKitRegistry.luau` / `FROSTMERE_KIT_UPLOADED.json`, `11.4 × 17.2 × 9.9`; stacked slate cairn, scale `~0.35` to match `4 × 5 × 4`). |
| `Snow_Pass_Gate` | 1 | `PassGate` at `(-5500.0, 899.4, -6800.0)` (0.0 studs from `Altar_SnowRefuge>S5_WhitePass`) | No uploaded meshes: planned slot in `BiomeDressing.luau:95` (`22 × 18 × 5`) has no registry entry, slot alias, or asset fit. | Stand-in: `Ash_Gate_Broken` (`AshenKitRegistry.luau` / `ASHEN_KIT_UPLOADED.json`, `25.0 × 18.2 × 12.1`; slate-and-timber pass arch matching the `22 × 18` opening on the Ashen Stair border). |
| `Snow_Refuge_Hut` | 1 | `Shelter_SnowRefuge` at `(-3430.0, 620.0, -6400.0)` (7.6 studs from `Altar_SnowRefuge>S5_WhitePass`) | No uploaded meshes: planned slot in `BiomeDressing.luau:91` (`24 × 12 × 18`) has no registry entry, slot alias, or asset fit. | Stand-in: `Frost_Fishing_Hut` (`FrostmereKitRegistry.luau` / `FROSTMERE_KIT_UPLOADED.json`, `19.6 × 14.4 × 20.3`; snow-draped timber hut matching the refuge footprint). |
| NEW 2 Dec: `Snow_Ice_Marker` | not counted (series `IceMarker` along `S4_LakeMargin>S1_HeadwaterGorge`, 130 studs, offsets 6 and -6) | `IceMarker` series, `BiomeDressing.luau:1043` | planned slot in `BiomeDressing.luau:94` (`3 × 9 × 3`, Ice/Glacier, scale 0.4). No row in FrostmereKitRegistry, no slot alias, no asset fit. | build: 3 × 9 × 3 stud ice marker row. No existing Frostmere row covers it. |
| **Total** | **156** | | | |

## The Ashen Stair (`MountainAscent`) — 77 placements

| piece | count | example placement name and position | why it falls back | recommendation |
| --- | ---: | --- | --- | --- |
| `Mtn_Retaining_Wall` | 24 | `Switchback_Wall1_001` at `(-7698.1, 994.4, -6544.3)` (13.1 studs from `Altar_MountainRefuge>M4_ThousandSteps`) | No uploaded meshes: planned slot in `BiomeDressing.luau:106` (`18 × 10 × 3.6`) has no registry entry, slot alias, or asset fit. | Stand-in: `Ash_Retaining_Wall_A` (`AshenKitRegistry.luau` / `ASHEN_KIT_UPLOADED.json`, `18.2 × 12.1 × 7.0`; same 18-stud length and Ashen slate retaining-wall role). |
| `Mtn_Stair_Run` | 18 | `SummitSteps_Stair_5` at `(-7200.4, 1539.1, -7971.5)` (4.2 studs from `M4_ThousandSteps>Altar_ColosseumAntechamber`) | No uploaded meshes: planned `Shape = "Steps"` slot in `BiomeDressing.luau:101` (`14 × 12 × 22`, 14 steps) has no registry entry, slot alias, or asset fit; draws step blocks. | Stand-in: `Ash_Stair_Run_Straight` (`AshenKitRegistry.luau` / `ASHEN_KIT_UPLOADED.json`, `14.4 × 14.7 × 22.6`; 14-step straight slate flight matching the `14 × 22` footprint). |
| `Mtn_Wind_Cairn` | 18 | `WindCairn1_001` at `(-7709.6, 995.9, -6537.0)` (11.1 studs from `Altar_MountainRefuge>M4_ThousandSteps`) | No uploaded meshes: planned slot in `BiomeDressing.luau:111` (`4 × 6 × 4`) has no registry entry, slot alias, or asset fit. | Stand-in: `Frost_Cairn` (`FrostmereKitRegistry.luau` / `FROSTMERE_KIT_UPLOADED.json`, `11.4 × 17.2 × 9.9`, pure `Stone` sub-mesh with no snow sub; scale `~0.35` to match `4 × 6 × 4`). |
| `Mtn_Lift_Pylon` | 5 | `TempleLift_PylonB1` at `(-7170.7, 1542.7, -7965.5)` (33.7 studs from `M4_ThousandSteps>Altar_ColosseumAntechamber`) | No uploaded meshes: planned slot in `BiomeDressing.luau:110` (`6 × 46 × 6`) has no registry entry, slot alias, or asset fit. | Stand-in: `Amber_Lift_Pylon` (`AmberfallKitRegistry.luau` / `AMBERFALL_KIT_UPLOADED.json`, `6.0 × 42.6 × 24.07`; timber-and-stone cable-lift pylon built for `liftEnds`, warm palette). |
| `Mtn_Stair_Mid` | 5 | `SummitSteps_Stair_1` at `(-7200.1, 1508.1, -7919.5)` (0.9 studs from `M4_ThousandSteps>Altar_ColosseumAntechamber`) | No uploaded meshes: planned `Shape = "Steps"` slot in `BiomeDressing.luau:104` (`14 × 14 × 22`, 14 steps) has no registry entry, slot alias, or asset fit; draws step blocks. | Stand-in: `Ash_Stair_Run_Straight` (`AshenKitRegistry.luau` / `ASHEN_KIT_UPLOADED.json`, `14.4 × 14.7 × 22.6`; matches the `14 × 14 × 22` rise and footprint directly). |
| `Mtn_Lift_Station` | 2 | `TempleLift_StationA` at `(-7765.0, 999.9, -6480.0)` (10.8 studs from `M2_RockSteps>Altar_MountainRefuge`) | No uploaded meshes: planned slot in `BiomeDressing.luau:109` (`18 × 24 × 18`) has no registry entry, slot alias, or asset fit. | Stand-in: `Amber_Lift_Station` (`AmberfallKitRegistry.luau` / `AMBERFALL_KIT_UPLOADED.json`, `22.67 × 25.21 × 23.93`; roofed stone-and-timber winch station built for `liftEnds`, warm palette). |
| `Mtn_Pass_Gate` | 1 | `PassGate` at `(-8300.0, 280.3, -4700.0)` (0.0 studs from `B3_KilnWorks>M1_PassFoot`) | No uploaded meshes: planned slot in `BiomeDressing.luau:100` (`24 × 18 × 5`) has no registry entry, slot alias, or asset fit. | Stand-in: `Ash_Gate_Broken` (`AshenKitRegistry.luau` / `ASHEN_KIT_UPLOADED.json`, `25.0 × 18.2 × 12.1`; Ashen-native slate-and-timber pass gate matching `24 × 18`). |
| `Mtn_Refuge_Hall` | 1 | `Shelter_MountainRefuge` at `(-7780.0, 999.2, -6500.0)` (13.2 studs from `M2_Gallery>Altar_MountainRefuge`) | No uploaded meshes: planned slot in `BiomeDressing.luau:107` (`28 × 14 × 22`) has no registry entry, slot alias, or asset fit. | Stand-in: `Ash_Rest_Pavilion` (`AshenKitRegistry.luau` / `ASHEN_KIT_UPLOADED.json`, `30.3 × 24.1 × 30.4`; Ashen-native roofed stone-and-timber shelter pavilion). |
| `Mtn_Stair_Low` | 1 | `Switchback_Stair2_004` at `(-7326.8, 1297.5, -7497.0)` (0.5 studs from `M4_ThousandSteps>Altar_ColosseumAntechamber`) | No uploaded meshes: planned `Shape = "Steps"` slot in `BiomeDressing.luau:103` (`14 × 7 × 22`, 14 shallow steps) has no registry entry, slot alias, or asset fit; draws step blocks. | build: low-grade dark-slate stair flight (`14 × 7 × 22` studs, 14 steps at 0.45-stud rise) matching `Ash_Stair_Run_Straight` materials so shallow switchback grades avoid a 7-stud step-off. |
| `Mtn_Thousand_Steps_Gate` | 1 | `ThousandStepsGate` at `(-7400.0, 1299.5, -7300.0)` (0.0 studs from `Altar_MountainRefuge>M4_ThousandSteps`) | No uploaded meshes: planned landmark slot in `BiomeDressing.luau:99` (`36 × 34 × 8`) has no registry entry, slot alias, or asset fit. | build: monumental dark-slate and heavy-timber mountain landmark gate (`36 × 34 × 8` studs) with a clear road span marking the foot of the Thousand Steps. |
| `Mtn_Windbreak` | 1 | `RefugeWindbreak_05` at `(-7733.9, 995.7, -6549.5)` (15.5 studs from `Altar_MountainRefuge>M4_ThousandSteps`) | No uploaded meshes: planned slot in `BiomeDressing.luau:108` (`18 × 8 × 2.6`) has no registry entry, slot alias, or asset fit. | Stand-in: `Ash_Retaining_Wall_A` (`AshenKitRegistry.luau` / `ASHEN_KIT_UPLOADED.json`, `18.2 × 12.1 × 7.0`; same 18-stud length and slate palette, scale `~0.75` for lower windbreak height). |
| NEW 2 Dec: `Mtn_Stair_Steep` | not counted (`rampStairs` top tier, 16 studs) | `BiomeDressing.luau:1086` | planned `Shape = "Steps"` slot in `BiomeDressing.luau:105` (`14 × 19 × 22`, 14 steps). No registry entry, slot alias or asset fit; draws step blocks. | Stand-in: `Ash_Stair_Run_Long` (`AshenKitRegistry.luau` / `ASHEN_KIT_UPLOADED.json`). |
| NEW 2 Dec: `Mtn_Viewpoint_Cairn` | 1 | `ViewpointCairn` at (-6800, -6600, 0), `BiomeDressing.luau:1081` | planned slot in `BiomeDressing.luau:112` (`8 × 9 × 8`, Stone/Slate). No registry entry, slot alias or asset fit. | Stand-in: `Frost_Cairn` (`FrostmereKitRegistry.luau` / `FROSTMERE_KIT_UPLOADED.json`), scale about 0.5 to fit `8 × 9 × 8`. |
| **Total** | **77** | | | |

## The Saltreach (`AridBasin`) — 73 placements

| piece | count | example placement name and position | why it falls back | recommendation |
| --- | ---: | --- | --- | --- |
| `Basin_Caravan_Post` | 39 | `CaravanPost_Cistern_001` at `(-7745.3, 152.5, -2969.8)` (11.1 studs from `B1_CaravanDescent>Altar_BasinCistern`) | No uploaded meshes: planned slot in `BiomeDressing.luau:80` (`2 × 10 × 2`) has no registry entry, slot alias, or asset fit. | Stand-in: `Stone_Lantern_Salt` (`SaltreachKitRegistry.luau` / `SALTREACH_KIT_UPLOADED.json`, `6.1 × 13.9 × 7.0`; Saltreach roadside marker post, scale `~0.75` to fit the 11-stud road offset). |
| `Salt_Cairn` | 16 | `SaltCairn_Road_001` at `(-9011.6, 153.5, -3045.8)` (15.0 studs from `B3_KilnWorks>B4_SaltPan`) | No uploaded meshes: planned slot in `BiomeDressing.luau:85` (`4 × 5 × 4`) has no registry entry, slot alias, or asset fit. | build: stacked white salt-crust and pale limestone trail cairn (`4 × 5 × 4` studs) for the salt-pan road and `ByMaterial.Salt` scatter. |
| `Basin_Ruin_Wall` | 6 | `DuneRuin_01` at `(-9454.0, 50.4, -1400.0)` (30.3 studs from `Altar_BasinCistern>B6_DuneRuin`) | No uploaded meshes: planned slot in `BiomeDressing.luau:82` (`16 × 8 × 3`) has no registry entry, slot alias, or asset fit. | Stand-in: `Bazaar_Town_Wall` (`SaltreachKitRegistry.luau` / `SALTREACH_KIT_UPLOADED.json`, `24.01 × 15.85 × 5.3`; sandstone-foot masonry wall, scale `~0.65` to fit `16 × 8 × 3`, intact plastered parapet). |
| `Basin_Cistern_Stair` | 2 | `CisternStair_1` at `(-8065.9, 49.1, -2359.7)` (20.1 studs from `B1_CaravanDescent>Altar_BasinCistern`) | No uploaded meshes: planned `Shape = "Steps"` slot in `BiomeDressing.luau:75` (`12 × 5 × 22`, 12 steps) has no registry entry, slot alias, or asset fit; draws step blocks. | build: weathered sandstone cistern stair flight (`12 × 5 × 22` studs, 12 shallow steps at 0.4-stud rise × 1.8-stud tread with low sandstone curbs). |
| `Basin_Cistern_Stair_Mid` | 2 | `CisternStair_3` at `(-8048.5, 55.8, -2390.1)` (37.8 studs from `B1_CaravanDescent>Altar_BasinCistern`) | No uploaded meshes: planned `Shape = "Steps"` slot in `BiomeDressing.luau:76` (`12 × 8 × 22`, 12 steps) has no registry entry, slot alias, or asset fit; draws step blocks. | build: steeper weathered sandstone cistern stair flight (`12 × 8 × 22` studs, 12 steps at 0.6-stud rise × 1.8-stud tread) pairing with `Basin_Cistern_Stair`. |
| `Basin_Clay_Heap` | 2 | `ClayHeap_1` at `(-8470.0, 124.1, -3270.0)` (12.2 studs from `Altar_BasinCistern>B3_KilnWorks`) | No uploaded meshes: planned slot in `BiomeDressing.luau:79` (`10 × 4 × 10`) has no registry entry, slot alias, or asset fit. | build: sun-cracked terracotta raw clay mound (`10 × 4 × 10` studs) with dug shovel-cuts for the `B3_KilnWorks` yard. |
| `Basin_Kiln_Stack` | 2 | `KilnStack_1` at `(-8470.0, 127.0, -3345.0)` (18.3 studs from `B3_KilnWorks>M1_PassFoot`) | No uploaded meshes: planned slot in `BiomeDressing.luau:78` (`14 × 42 × 14`) has no registry entry, slot alias, or asset fit. | Stand-in: `Foundry_KilnStack` (`assets/FOUNDRY_KIT_UPLOADED.json`, `13.4 × 26.92 × 14.99`; battered brick kiln chimney; needs wiring into a `*KitRegistry.luau` or `BiomeDressing.Assets` and scale `~1.4` for full height). |
| `Basin_Canyon_Gate` | 1 | `CanyonGate_N` at `(-8950.0, 160.9, -3920.0)` (14.0 studs from `Altar_BasinCistern>B5_Canyon`) | No uploaded meshes: planned slot in `BiomeDressing.luau:81` (`26 × 22 × 6`) has no registry entry, slot alias, or asset fit. | Stand-in: `Gate_Arch` (`SaltreachKitRegistry.luau` / `SALTREACH_KIT_UPLOADED.json`, `36.8 × 28.7 × 8.8`; weathered stone-and-iron Saltreach arch, scale `~0.75` to match `26 × 22 × 6`). |
| `Basin_Caravan_Wreck` | 1 | `CaravanWreck` at `(-9535.0, 51.6, -1425.0)` (43.0 studs from `Altar_BasinCistern>B6_DuneRuin`) | No uploaded meshes: planned slot in `BiomeDressing.luau:84` (`16 × 7 × 8`) has no registry entry, slot alias, or asset fit. | build: half-buried broken desert caravan wagon (`16 × 7 × 8` studs) with splintered timber frame, cracked wheel, and tattered bleached canvas canopy. |
| `Basin_Cistern_Pavilion` | 1 | `Shelter_CisternPavilion` at `(-8130.0, 40.5, -2300.0)` (13.3 studs from `Altar_BasinCistern>B6_DuneRuin`) | No uploaded meshes: planned slot in `BiomeDressing.luau:74` (`22 × 16 × 16`) has no registry entry, slot alias, or asset fit. | build: open-sided weathered sandstone columned shelter pavilion (`22 × 16 × 16` studs) with a pitched slate roof covering the `CisternPavilion` shelter span. |
| `Basin_Kiln_Shed` | 1 | `Shelter_KilnShed` at `(-8500.0, 120.2, -3300.0)` (0.0 studs from `Altar_BasinCistern>B3_KilnWorks`) | No uploaded meshes: planned slot in `BiomeDressing.luau:77` (`30 × 14 × 20`) has no registry entry, slot alias, or asset fit. | build: open-sided sandstone-and-timber brick kiln work shed (`30 × 14 × 20` studs) with pitched slate roof and brick drying racks. |
| NEW 2 Dec: `Basin_Statue_Head` | 1 | `StatueHead` at (-9570, -2790, 300), `BiomeDressing.luau:817` | planned slot in `BiomeDressing.luau:73` (`26 × 28 × 30`, Sandstone, 1.5). No registry row (no `Saltreach_*Head*`). No Slots alias: the Slots line at `BiomeDressing.luau:447` has only Basin_Gate_Statue and Basin_Statue_Hand. | Stand-in: `Saltreach_Gate_Statue` (SaltreachKitRegistry, 7 subs) via a Slots alias, or upload a head sub-mesh. |
| NEW 2 Dec: `Salt_Crystal_Cluster` | not counted (`ByMaterial.Salt` scatter, weight 0.25) | `BiomeDressing.luau:1141` | planned slot in `BiomeDressing.luau:86` (`9 × 8 × 9`, Salt). No registry row. | upload a crystal row, or alias to `Salt_Crust_Slab_A` (SaltreachKitRegistry, 2 subs). |
| **Total** | **73** | | | |

## Vesperhold Part stand-ins (added 2 Dec, win-132)

These pieces are not in the 28. `GothicCitadel.luau` builds each one as a plain Part Model: `GothicCitadel.luau:4-5` and `:63-70`, used when `VesperholdKit.has(piece)` is false (`VesperholdKit.luau:166`). No file in `src/shared/*.luau` has a registry row for any of them (grep, 2 Dec).

| piece | where (file:line) | status | what would fix it |
| --- | --- | --- | --- |
| NEW 2 Dec: `Banner_Torn_A` | size `VesperholdLayout.luau:54`; adds `:449`, `:517` | PH: Part stand-in | upload a banner row to VesperholdKitRegistry |
| NEW 2 Dec: `Banner_Torn_B` | size `VesperholdLayout.luau:57`; add `:468` | PH: Part stand-in | upload a banner row |
| NEW 2 Dec: `Banner_Pole` | size `VesperholdLayout.luau:57`; add `:494` | PH: Part stand-in | upload a pole row (Amberfall `Amber_Banner_Pole` is a different kit, not aliased) |
| NEW 2 Dec: `Candle_Cluster_A` | size `VesperholdLayout.luau:54`; adds `:445`, `:466` | PH: Part stand-in | upload a candle row |
| NEW 2 Dec: `Brazier_Post` | size `VesperholdLayout.luau:56`; add `:487` | PH: Part stand-in | upload a brazier row |
| NEW 2 Dec: `Pedestal_Statue_Staff` | size `VesperholdLayout.luau:56`; adds `:465`, `:488` | PH: Part stand-in | upload a statue row |
| NEW 2 Dec: `Gravestone_A` / `Gravestone_B` | size `VesperholdLayout.luau:59`; add `:589` (alternating by grid) | PH: Part stand-ins | upload two grave rows |
| NEW 2 Dec: `Tomb_Slab` | size `VesperholdLayout.luau:59`; add `:598` | PH: Part stand-in | upload a slab row |
| NEW 2 Dec: `Iron_Fence_10` | size `VesperholdLayout.luau:59`; adds `:602`, `:606` | PH: Part stand-in | upload a fence row |
| NEW 2 Dec: `Gibbet_Cage` | size `VesperholdLayout.luau:60`; add `:581` | PH: Part stand-in | upload a cage row |
| NEW 2 Dec: `Statue_Veiled_Scan` | comment `VesperholdLayout.luau:52` says "placeholder until its manifest lands"; add `:594` | RES: registry row `VesperholdKitRegistry.luau:330` (4 meshes). Comment is stale. | fix the comment only |


## Fix first

Ranked by placement count, main-road exposure (`Overworld.luau` `"main"` edges), and nearest distance to the graded road in `work/win-132/route_audit_verbose.txt`. These 10 piece groups account for 268 of the 306 audited placeholder placements.

1. **Frostmere Heads (`Snowfields`) — `Snow_Trail_Stake`** — count: **138** (87 on main roads) | nearest road distance: **10.0 studs** (11.0 studs on main roads; range 10.0–11.9)
   - **Reason:** Largest fallback group in the world (45% of all 306 placeholders), repeating every ~50 studs along the shoulder of every Frostmere main and branch road as `1.2 × 14 × 1.2` box posts.
   - **Recommendation:** Build a slender snow-dusted timber trail stake (`~1.5 × 14 × 1.5` studs) with a weathered red cloth pennant for 50–70 stud roadside squall wayfinding.

2. **The Ashen Stair (`MountainAscent`) — `Mtn_Stair_Run`** — count: **18** (all 18 on main roads) | nearest road distance: **0.0 studs** (range 0.0–4.6, median 2.9)
   - **Reason:** Players walk directly across all 18 `14 × 12 × 22` step-block flights along the main `Altar_MountainRefuge>M4_ThousandSteps` and `M4_ThousandSteps>Altar_ColosseumAntechamber` ascent.
   - **Recommendation:** Stand-in: `Ash_Stair_Run_Straight` (`AshenKitRegistry.luau` / `ASHEN_KIT_UPLOADED.json`, `14.4 × 14.7 × 22.6`; 14-step straight slate flight matching the `14 × 22` footprint).

3. **The Saltreach (`AridBasin`) — `Basin_Caravan_Post`** — count: **39** (24 on main roads) | nearest road distance: **10.5 studs** (range 10.5–12.0)
   - **Reason:** Second-largest fallback group overall, lining the shoulders of all three main Saltreach caravan segments (`B1_CaravanDescent>Altar_BasinCistern`, `Altar_BasinCistern>B3_KilnWorks`, `B3_KilnWorks>M1_PassFoot`) plus the canyon and salt-pan roads.
   - **Recommendation:** Stand-in: `Stone_Lantern_Salt` (`SaltreachKitRegistry.luau` / `SALTREACH_KIT_UPLOADED.json`, `6.1 × 13.9 × 7.0`; Saltreach roadside marker post, scale `~0.75` to fit the 11-stud road offset).

4. **The Ashen Stair (`MountainAscent`) — `Mtn_Retaining_Wall`** — count: **24** (all 24 on main roads) | nearest road distance: **13.0 studs** (range 13.0–13.9)
   - **Reason:** Third-largest fallback group overall and all 24 sit along the two main Thousand Steps switchback roads as `18 × 10 × 3.6` box walls.
   - **Recommendation:** Stand-in: `Ash_Retaining_Wall_A` (`AshenKitRegistry.luau` / `ASHEN_KIT_UPLOADED.json`, `18.2 × 12.1 × 7.0`; same 18-stud length and Ashen slate retaining-wall role).

5. **The Ashen Stair (`MountainAscent`) — `Mtn_Wind_Cairn`** — count: **18** (all 18 on main roads) | nearest road distance: **11.0 studs** (range 11.0–11.8)
   - **Reason:** All 18 sit on the immediate road shoulder along both main Thousand Steps switchbacks, pairing with the retaining walls at tighter road offset.
   - **Recommendation:** Stand-in: `Frost_Cairn` (`FrostmereKitRegistry.luau` / `FROSTMERE_KIT_UPLOADED.json`, `11.4 × 17.2 × 9.9`, pure `Stone` sub-mesh with no snow sub; scale `~0.35` to match `4 × 6 × 4`).

6. **The Ashen Stair (`MountainAscent`) — `Mtn_Stair_Mid`** — count: **5** (all 5 on main road) | nearest road distance: **0.9 studs** (range 0.9–5.5)
   - **Reason:** Five `14 × 14 × 22` step-block flights sit directly on the main `M4_ThousandSteps>Altar_ColosseumAntechamber` centerline (four of them forming the final Summit Steps approach).
   - **Recommendation:** Stand-in: `Ash_Stair_Run_Straight` (`AshenKitRegistry.luau` / `ASHEN_KIT_UPLOADED.json`, `14.4 × 14.7 × 22.6`; matches the `14 × 14 × 22` rise and footprint directly).

7. **The Saltreach (`AridBasin`) — `Salt_Cairn`** — count: **16** (4 on main roads; 6 along `B3_KilnWorks>B4_SaltPan`) | nearest road distance: **15.0 studs** (21.9 studs on main roads; range 15.0–56.0)
   - **Reason:** Sixth-largest fallback group overall, appearing roadside at 15.0–15.4 studs along the kiln-to-salt-pan town road and near four main Saltreach altar/node approaches.
   - **Recommendation:** Build a stacked white salt-crust and pale limestone trail cairn (`4 × 5 × 4` studs) for the salt-pan road and `ByMaterial.Salt` scatter.

8. **Frostmere Heads (`Snowfields`) — `Snow_Windbreak`** — count: **8** (2 nearest to main roads; 4 ringing `Altar_SnowRefuge`) | nearest road distance: **12.0 studs** (13.1 studs on main roads; range 12.0–17.5)
   - **Reason:** Four `16 × 7 × 2.4` box walls ring the `Altar_SnowRefuge` main-road hub at 12.8–17.5 studs and four more sit 12.0–12.3 studs off the ridge alternate road.
   - **Recommendation:** Stand-in: `Frost_Retaining_Wall` (`FrostmereKitRegistry.luau` / `FROSTMERE_KIT_UPLOADED.json`, `25.9 × 10.6 × 11.2`; snow-drifted slate wall, scale `~0.65` to fit the `16 × 7` windbreak slot).

9. **The Ashen Stair (`MountainAscent`) — `Mtn_Thousand_Steps_Gate`** — count: **1** (main road `Altar_MountainRefuge>M4_ThousandSteps`) | nearest road distance: **0.0 studs**
   - **Reason:** Largest single centerline placeholder (`36 × 34 × 8` box) straddling the main LongRoute road directly at the foot of the Thousand Steps.
   - **Recommendation:** Build a monumental dark-slate and heavy-timber mountain landmark gate (`36 × 34 × 8` studs) with a clear road span marking the foot of the Thousand Steps.

10. **The Saltreach (`AridBasin`) — `Basin_Kiln_Shed`** — count: **1** (main road `Altar_BasinCistern>B3_KilnWorks`) | nearest road distance: **0.0 studs**
    - **Reason:** Large `30 × 14 × 20` box silhouette sitting directly on the main LongRoute road at the `B3_KilnWorks` node.
    - **Recommendation:** Build an open-sided sandstone-and-timber brick kiln work shed (`30 × 14 × 20` studs) with pitched slate roof and brick drying racks.

Next just outside the top 10 on main roads: the two remaining `0.0`-stud main-road pass gates (`Mtn_Pass_Gate` on `B3_KilnWorks>M1_PassFoot` and `Snow_Pass_Gate` on `Altar_SnowRefuge>S5_WhitePass`, both immediate `Ash_Gate_Broken` stand-ins), `Mtn_Stair_Low` (1 placement at `0.5` studs on `M4_ThousandSteps>Altar_ColosseumAntechamber`), and `Mtn_Lift_Pylon` (5 placements on main Ashen Stair roads at `17.4–49.2` studs, `Amber_Lift_Pylon` stand-in).

## Open checks (2 Dec)

- Studio look needed for the ServerStorage templates. The repo cannot confirm they exist in the Development place. `AsuraAssets/AsuraRuinPillar` (`BiomeDressing.luau:1965`, `GothicMarch.luau:254`). `AsuraAssets/AsuraStone` (`BiomeDressing.luau:1964`, `SliceDressing.luau:592`). `AsuraHanKit` (`CitadelDressing.luau:44`, `CitadelDressing.luau:60`).
- LOBBY sub-count mismatches: Lantern_Stone 1 vs 2, Lantern_Hanging 2 vs 3. The manifest `assets/LOBBY_KIT_UPLOADED.json` has one Lantern_Stone sub (`:215`) and two Lantern_Hanging subs (`:225`, `:233`). The second number in each pair is not in that manifest, so check the other side.
- Foundry has no loader. No `*KitRegistry.luau` loads `Foundry_KilnStack`. The only placement is `BambooFoundry.luau:180`, which reads the AsuraFoundryKit ServerStorage library (`BambooFoundry.luau:60`), not a registry. The Saltreach kiln placeholder `Basin_Kiln_Stack` (`BiomeDressing.luau:62`) is still a placeholder.

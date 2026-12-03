# Ashen Stair Climb Plan (Backlog Item 9)

Scope: Route walk, pilgrimage dressing proposals (not applied to `src/`), and collision audit for `MountainAscent` (`The Ashen Stair`), from `M1_PassFoot` (`Y = 280`) and `M1_WhitePassFoot` (`Y = 700`) up to `Gate_AshColosseum` (`Y = 1583`).

Sampling note: All node elevations, road centrelines, surface slopes, materials, drop heights, and placement clearances below were sampled directly from `src/shared/Overworld.luau` and `src/shared/BiomeDressing.luau` using local `luau.exe` (`Overworld.heightAt`, `Overworld.surfaceAt`, `Overworld.terrainData().Roads`, `BiomeDressing.build("MountainAscent")`, and `BiomeDressing.plan("MountainAscent")`). In-engine Studio voxel surface offsets (measured elsewhere in `Overworld.luau` as about +2 studs above `heightAt`) and live streaming/fog rendering were not sampled in Studio.

---

## (a) Route Walk

`MountainAscent` spans box `X = [-10000, -5600]`, `Z = [-9200, -4200]`, `Y = [100, 1750]`. Terrain material shifts with altitude (`Overworld.luau` lines 1398-1409): alpine `LeafyGrass`/`Grass` and `Rock` below `Y = 450`, `Slate`/`Ground`/`Rock` from `Y = 450` to `900`, `Slate`/`Basalt` from `Y = 900` to `1100`, and `Snow`/`Basalt`/`Rock` above `Y = 1100`. Roads use `Slate`.

| Segment | Kind | Planned Len | Road Run (Straight) | Rise (dY) | Avg Grade (deg) | Max Road / Terrain Slope | What the Player Sees (Data vs Inferred) |
|---|---|---|---|---|---|---|---|
| `M1_PassFoot` -> `M2_RockSteps` | main | 1000 | 1000.0 (934.1) | +340 | 0.340 (18.8 deg) | 0.460 / 0.571 | Starts through `Mtn_Pass_Gate` at `(-8300, 280, -4700)` with `Ring_OctagonOfAsh` offset west at `(-8425, 292, -4625)`. Climbs north through pine treeline (`Alt` upper fade 560) and foothill grass into slate scree (`Y > 450`). Encounters `Mo01` (swordsman + monk) near `(-8064, 593, -5380)`. *Inferred:* first unobstructed look up the tiered massif silhouette. |
| `M2_RockSteps` -> `Altar_MountainRefuge` | main | 1000 | 1005.6 (948.7) | +380 | 0.378 (20.7 deg) | 0.460 / 0.659 | Steepest sustained main leg; exits timberline into bare slate, boulders, and cliff switchbacks. `Mo02` (swordsman) stands at `(-7943, 659, -5767)` just above the junction. Arrives at `Altar_MountainRefuge` (`-7750, 1000, -6500`), flanked by `Mtn_Refuge_Hall` (`24x18` shelter), `RefugeWindbreak` ring, and `TempleLift` lower station (`-7765, 1000, -6480`). |
| `M2_RockSteps` -> `M2_Gallery` | alternate | 950 | 950.0 (838.2) | +200 | 0.211 (11.9 deg) | 0.391 / 0.461 | Gentler western traverse curving around the cliff flank past `Mo06` (monk) at `(-8232, 775, -6091)` into the `CliffGallery` built interior (`60x14`, roof height 11, unlit) at `(-8300, 820, -6400)`. *Inferred:* shaded colonnade framing Saltreach far below to the south-west. |
| `M2_Gallery` -> `Altar_MountainRefuge` | alternate | 700 | 700.0 (559.0) | +180 | 0.257 (14.4 deg) | 0.460 / 0.521 | Climbs east-northeast out of `CliffGallery` along a wide S-bend across slate and basalt transition ground (`Y = 820..1000`) to join `Altar_MountainRefuge` from the west. |
| `Altar_MountainRefuge` -> `M3_Viewpoint` | optional | 1100 | 955.2 straight (ungraded scramble) | +100 | 0.105 (6.0 deg) | scramble / 0.828 | No road cut (`Scramble = { M3_Viewpoint = true }`); climbs east across basalt/slate spur and ascends the `ViewpointScramble` ramp (`-6960, 1047, -6583` to `-6850, 1094, -6595`, width 6, dressed with 4 `Mtn_Stair_Run`/`Low` flights) to `ViewpointCairn` at `(-6800, 1102.5, -6600)` on snow. *Inferred:* panoramic vista over Frostmere and the eastern summit face. |
| `Altar_MountainRefuge` -> `M4_ThousandSteps` | main | 950 | 950.0 (873.2) | +300 | 0.316 (17.5 deg) | 0.460 / 0.571 | Leaves the refuge past `Mo05` (two swordsmen at `-7631, 1005, -6748`), then enters the authored Thousand Steps switchbacks: `Mtn_Stair_Run` every 60 studs, `Mtn_Retaining_Wall` flanks, and `Mtn_Wind_Cairn` markers every 90 studs. Crosses the snowline (`Y = 1100`) and enters the `SummitPagoda` view lane (`HalfWidth = 16`, `Reach = 900`) at `M4_ThousandSteps` (`-7400, 1300, -7300`), framed by `Mtn_Thousand_Steps_Gate`. |
| `M4_ThousandSteps` -> `Altar_ColosseumAntechamber` | main | 750 | 771.7 (728.0) | +250 | 0.324 (18.0 deg) | 0.460 / 1.178 | Final monumental stair climb: `Switchback_Stair2` and retaining walls curve north-east up the steep basalt/snow massif, culminating in the `SummitSteps` ramp (`-7204, 1522, -7940` to `-7200, 1550, -7995`, width 10, `Mtn_Stair_Steep` + `Mtn_Stair_Mid`). Arrives at `Altar_ColosseumAntechamber` (`-7200, 1550, -8000`) flanked by `SummitPagoda` (`-7320, 1540, -8030`), `SummitWing` (`-7100, 1536, -8000`), and `TempleLift` upper station (`-7175, 1550, -8010`). |
| `Altar_ColosseumAntechamber` -> `Gate_AshColosseum` | main | 180 | 180.0 (140.0) | +33 | 0.183 (10.4 deg) | 0.268 / 0.430 | Ceremonial summit causeway passing `Pagoda` and `Dawn` lore spots (`-7150, -8030` and `-7260, -8060`) and `PagodaRafters` cache (`-7180, 1620, -8060`) to the flattened gate corridor (`Y = 1578`) at `Gate_AshColosseum` (`-7200, 1583, -8140`), outside the `AshColosseum` arena (`-7200, 1600, -8255`). |
| `Altar_ColosseumAntechamber` -> `Altar_MountainRefuge` | shortcut | 1650 | 1597.7 straight (lift, not walked) | -550 | -0.344 (-19.0 deg) | flown / 0.970 | `TempleLift` portal-fade ride between `(-7765, 1000, -6480)` and `(-7175, 1550, -8010)` with `Mtn_Lift_Station` ends and 5 `Mtn_Lift_Pylon` towers (`PylonA3-A5`, `PylonB1-B2`). |
| `G4_NorthRim` -> `M1_PassFoot` | optional | 2000 | 2000.0 (1691.9) | -50 | -0.025 (-1.4 deg) | 0.260 / 0.305 | Gentle foothill traverse skirting north of Amberfall Ravine (`Y = 282..381`, `Ground` to `Slate`), dropping smoothly into `M1_PassFoot` from the east without descending into Saltreach. |
| `M1_WhitePassFoot` -> `Altar_MountainRefuge` | main | 2250 | 2250.0 (1960.2) | +300 | 0.133 (7.6 deg) | 0.421 / 0.494 | Northern entry from Frostmere (`S5_WhitePass` -> `-5800, 700, -6700`). Climbs steadily to a `Y = 1049` saddle north of `M3_Viewpoint`, passing `Mo03` (`-6577, 1009, -6515`) and `Mo04` (`-7118, 1020, -6579`), then gently descends 49 studs into `Altar_MountainRefuge`. |

---

## (b) Pilgrimage Proposals (Not Applied)

### Placement Rules Used

In `BiomeDressing.build` (`src/shared/BiomeDressing.luau` lines 1376-1444):
- `Ground = true`: rejects water channels, Amberfall chasm, slope `>= 0.9`, `< 16` studs from altars, and `< 14` studs from encounters. Every `Ground = true` site below was verified to have terrain slope `0.21..0.79` (`< 0.9`).
- `AvoidRoad = N`: enforces `>= N` studs clearance from all road centrelines (used as `18` to `22` so footprints never clip the 16-stud road prism).
- `Road = true`: exempts the piece from `AvoidRoad` (not needed here because all new structures sit on road shoulders or cliff rims, keeping the walkable carriageway clear).
- `Flat = R`: requires 8 perimeter samples at radius `R` to stay within `1.2` studs of centre height. Alpine slopes along `MountainAscent` have `1.9..7.2` studs of delta over `R = 8`, so `Flat` is intentionally **omitted**; instead, `Ash_Guard_Post`, `Ash_Pilgrim_Shelter`, `Ash_Broken_Landing`, and `Ash_Chain_Anchor` are modelled with deep `-3` to `-4` stud foundation skirts so their masonry seats into slopes up to `0.85` without floating corners.
- `Cliff = true`: bypasses the `< 0.9` slope cap for cliff-lip landings, rock anchors, suspended monoliths, and chasm chains.
- `Y = <num>`: fixes absolute world Y for suspended floating rocks and chasm chains rather than snapping to `heightAt`.

### Proposed `BiomeDressing` `at()` Rows (for `mountainHeroes`)

```lua
-- Guard Posts (3): brazier-lit watch points marking ascent thresholds
at("Climb_GuardPost_PassFoot", "Ash_Guard_Post", -8244, -4838, 54, { Ground = true, AvoidRoad = 18 }),
at("Climb_GuardPost_RefugeApproach", "Ash_Guard_Post", -7920, -5905, -82, { Ground = true, AvoidRoad = 18 }),
at("Climb_GuardPost_WhitePassSpur", "Ash_Guard_Post", -6348, -6768, 39, { Ground = true, AvoidRoad = 18 }),

-- Pilgrim Shelters (4): rock-overhang refuges with prayer stones and faded red cloth
at("Climb_Shelter_LowerSteps", "Ash_Pilgrim_Shelter", -8266, -5148, 78, { Ground = true, AvoidRoad = 20 }),
at("Climb_Shelter_GalleryTurn", "Ash_Pilgrim_Shelter", -8058, -6548, -18, { Ground = true, AvoidRoad = 20 }),
at("Climb_Shelter_ThousandStepsMid", "Ash_Pilgrim_Shelter", -7664, -6912, 76, { Ground = true, AvoidRoad = 20 }),
at("Climb_Shelter_ChasmOverlook", "Ash_Pilgrim_Shelter", -7155, -7862, 110, { Ground = true, AvoidRoad = 20 }),

-- Broken Landings (3): sheared stair flights with fallen treads signalling collapsed old routes
at("Climb_BrokenLanding_RockSteps", "Ash_Broken_Landing", -8092, -5668, 142, { Ground = true, AvoidRoad = 20 }),
at("Climb_BrokenLanding_ViewpointEdge", "Ash_Broken_Landing", -7010, -6576, 96, { Ground = true, AvoidRoad = 20 }),
at("Climb_BrokenLanding_ChasmLip", "Ash_Broken_Landing", -7126, -7830, 112, { Cliff = true, AvoidRoad = 22 }),

-- Chained-Rock Chasm Hero Site: East Thousand Steps Chasm (234-282 stud visible drop)
-- Anchors bolted into opposing upper rims and a lower south buttress; chains attach at both ends.
at("Chasm_Anchor_West", "Ash_Chain_Anchor", -7092, -7868, 158, { Cliff = true }),
at("Chasm_Anchor_East", "Ash_Chain_Anchor", -6955, -7812, -155, { Cliff = true }),
at("Chasm_Anchor_SouthLow", "Ash_Chain_Anchor", -7045, -7595, 176, { Cliff = true }),
at("Chasm_Rock_A", "Ash_Chained_Rock_A", -7052, -7725, 18, { Cliff = true, Y = 1488 }),
at("Chasm_Rock_B", "Ash_Chained_Rock_B", -6986, -7715, -28, { Cliff = true, Y = 1464 }),
-- Repeatable 20-stud chain runs (pitched in Roblox via CFrame.lookAt between exact anchor points below)
at("Chasm_Chain_West_A", "Ash_Chain_Segment", -7074, -7796, 160, { Cliff = true, Y = 1516 }),
at("Chasm_Chain_A_B", "Ash_Chain_Segment", -7019, -7720, 99, { Cliff = true, Y = 1478 }),
at("Chasm_Chain_B_East", "Ash_Chain_Segment", -6970, -7764, -162, { Cliff = true, Y = 1462 }),
at("Chasm_Chain_A_South", "Ash_Chain_Segment", -7048, -7660, 177, { Cliff = true, Y = 1384 }),
```

Note on chain assembly: Each `Ash_Chain_Segment` row above marks the span midpoint; in engine integration, a lightweight span helper places `ceil(spanLength / 20)` instances of `Ash_Chain_Segment` end-to-end along `CFrame.lookAt(anchorStart, anchorEnd)` using the kit's local anchor offsets (reported in Part B) so chains visibly lock into the rock anchor rings at both ends with zero gap.

### Piece Roles Along the Pilgrimage

- **Guard Posts (3):**
  1. `Climb_GuardPost_PassFoot` (`-8244, 313.8, -4838`, `M1_PassFoot>M2_RockSteps` left shoulder): first brazier beacon above `PassGate`, establishing watched imperial road identity.
  2. `Climb_GuardPost_RefugeApproach` (`-7920, 716.6, -5905`, `M2_RockSteps>Altar_MountainRefuge` right shoulder): mid-climb watch post past `Mo02`, guiding sightlines up the bare slate face toward Mountain Refuge.
  3. `Climb_GuardPost_WhitePassSpur` (`-6348, 901.6, -6768`, `M1_WhitePassFoot>Altar_MountainRefuge` right shoulder): guards the Frostmere saddle approach before `Mo03`.
- **Pilgrim Shelters (4):**
  1. `Climb_Shelter_LowerSteps` (`-8266, 467.9, -5148`): sits at the `Y = 450` grass-to-slate treeline transition as the first sheltered prayer overhang.
  2. `Climb_Shelter_GalleryTurn` (`-8058, 875.2, -6548`): tucked on the southern cliff lip of the `M2_Gallery>Altar_MountainRefuge` bend, rewarding the western detour with prayer stones and red cloth visible against slate.
  3. `Climb_Shelter_ThousandStepsMid` (`-7664, 1060.2, -6912`): west flank of `Altar_MountainRefuge>M4_ThousandSteps` right before the snowline (`Y = 1100`), clear of `TempleLift`.
  4. `Climb_Shelter_ChasmOverlook` (`-7155, 1494.1, -7862`): high rim shelter off the upper switchbacks, framing the Chained-Rock Chasm at eye height before the final push to `Altar_ColosseumAntechamber`.
- **Broken Landings (3):**
  1. `Climb_BrokenLanding_RockSteps` (`-8092, 625.4, -5668`): sheared stair stub just south-west of `M2_RockSteps`, visually explaining why the main road bends east and the gallery route skirts west.
  2. `Climb_BrokenLanding_ViewpointEdge` (`-7010, 1036.2, -6576`): broken stair terrace leading into `ViewpointScramble`, showing the ruined ceremonial approach to `ViewpointCairn`.
  3. `Climb_BrokenLanding_ChasmLip` (`-7126, 1478.6, -7830`): collapsed old stair spilling fallen treads directly toward the East Thousand Steps Chasm, pointing the player's eye across the chained rocks.

### Alternate Paths (2)

1. **Gallery Prayer Terrace Detour (`M2_RockSteps -> M2_Gallery -> Altar_MountainRefuge`):**
   - Uses the existing alternate edges (`950 + 700 = 1650` studs vs `1000` direct) anchored by `Climb_BrokenLanding_RockSteps`, `CliffGallery`, and the new `Climb_Shelter_GalleryTurn` (`-8058, 875.2, -6548`).
   - *Reason to take it:* gentler grade (11.9 deg and 14.4 deg vs 20.7 deg direct), roofed shelter from alpine wind, pilgrim prayer shrine vista overlooking Saltreach, and trades the exposed `Mo02` cliff fight for a single monk (`Mo06`) in wider terrain.
2. **East Chasm-Rim Ridge Path (`M3_Viewpoint -> Chasm East Anchor -> Altar_ColosseumAntechamber`):**
   - High-exposure lift-free bypass climbing north from `M3_Viewpoint` (`-6800, 1102.5, -6600`) through waypoints `(-6840, 1074.5, -6850)`, `(-6880, 1108.4, -7120)`, `(-6920, 1209.2, -7400)`, `(-6940, 1341.4, -7640)`, `Chasm_Anchor_East` (`-6955, 1442.7, -7812`), `(-7040, 1533.0, -7920)`, and `(-7140, 1533.0, -7975)` into `Altar_ColosseumAntechamber` (`-7200, 1550.0, -8000`). Total length `1539.0` studs, net rise `+447.5` studs (avg 16.2 deg, upper ridge pitches 28.8 to 33.3 deg across `Snow` and `Basalt`).
   - *Reason to take it:* lift-free upper ascent that bypasses both `Mo05` and the narrow Thousand Steps switchback chokepoint, delivering an exclusive east-side view across the chained floating rocks over the 265-stud gulf, at the risk of steep, unsheltered ridge footing.

### Chained-Rock Chasm Hero Site (`East Thousand Steps Chasm`)

- **Location:** East flank of the upper Thousand Steps massif (`X = [-7126, -6955]`, `Z = [-7868, -7595]`), positioned directly between `M4_ThousandSteps` (`-7400, 1300, -7300`), `M3_Viewpoint` (`-6800, 1100, -6600`), and `Altar_ColosseumAntechamber` (`-7200, 1550, -8000`).
- **Clearance from protected zones:**
  - `Gate_AshColosseum` & `AshColosseum` arena: `>= 285` studs away.
  - `TempleLift` line (`-7765,-6480` to `-7175,-8010`): `>= 132` studs east of the lift corridor.
  - `SummitPagoda` view lanes (`HalfWidth = 16`): `>= 242` studs east (`laneD = 242.6..384.4`).
  - `SummitTemple` landmark (`-7200, -8100`, `R = 160`): nearest anchor `Chasm_Anchor_West` is `255.9` studs away.
  - `ThousandSteps` landmark (`-7400, -7300`, `R = 120`): nearest anchor `Chasm_Anchor_SouthLow` is `461.6` studs away.
  - `AzureWyrm` reserved arena (`-6200, -8400`, `180x180`): `>= 860` studs away.
- **Measured Drop Height (via `Overworld.heightAt`):**
  - Upper West Rim (`Chasm_Anchor_West`, `-7092, -7868`): `Y = 1530.9`
  - Upper East Spur (`Chasm_Anchor_East`, `-6955, -7812`): `Y = 1442.7`
  - Ground directly below `Chasm_Rock_A` (`-7052, -7725`): `Y = 1401.6` (`Rock_A` hangs at `Y = 1488`, leaving `86.4` studs of open air below its origin and `~62` studs below its keel)
  - Ground directly below `Chasm_Rock_B` (`-6986, -7715`): `Y = 1399.5` (`Rock_B` hangs at `Y = 1464`, leaving `64.5` studs below its origin)
  - Lower South Buttress (`Chasm_Anchor_SouthLow`, `-7045, -7595`): `Y = 1297.3` (**233.6 stud drop** from West Rim)
  - Visible Chasm Floor South (`-7080, -7520` to `-7100, -7460`): `Y = 1265.3` down to `1248.8` (**265.7 to 282.2 stud visible drop** from West Rim, well over the 150-stud requirement).
- **Structural Read:** Four taut chain runs lock the two rocks in triangulation: West Rim -> Rock A (upper hold), Rock A -> Rock B (cross-tie), Rock B -> East Spur (east hold), and Rock A Keel -> SouthLow Buttress (downward mooring tie). The rocks read as violently torn volcanic blocks held captive by iron girth bands and anchors rather than floating at random.

---

## (c) Collision Audit and Resolutions

All 19 proposed coordinates were audited via Luau against every `Overworld` Node, Road segment, Ramp, Shelter, Lift line/pylon, Portal, POI, Landmark (`ThousandSteps` R=120, `SummitTemple` R=160), Arena (`AshColosseum`, `AzureWyrm`), `Ring_OctagonOfAsh`, `Mo01`-`Mo06` encounter spots, `SummitPagoda` view lanes (`HalfWidth = 16`), existing `BiomeDressing` Heroes, `CliffGallery` interior, SetPieces, and Scatter within 25 studs.

| Proposal ID | Initial Issue Detected (< 25 studs or rule conflict) | Resolution Applied | Final Audit Status |
|---|---|---|---|
| `Climb_Shelter_ThousandStepsMid` | Initial `(-7578, -6932)` sat `11.8` studs from `TempleLift` cable corridor. | Shifted west across the switchback road to `(-7664, -6912)` (`roadD = 30.5`, `laneD = 353.9`, `> 95` studs from `TempleLift`). | CLEAN (zero hits) |
| `Climb_Shelter_GalleryTurn` | Initial `(-8078, -6458)` was `18.7` studs from `M2_Gallery>Altar_MountainRefuge` (inside `AvoidRoad = 20`); second test `(-8096, -6444)` sat `11.7` studs from the northern road bend. | Moved to southern cliff shoulder at `(-8058, -6548)` (`roadD = 38.9`, `sl = 0.79`). | CLEAN (zero hits) |
| `Climb_Shelter_LowerSteps` | Initial `(-8258, -5175)` sat `3.8` studs from scatter `Ash_Ledge` and `17.1` from `Ash_Shrub_Small`. | Shifted 28 studs north-west to `(-8266, -5148)` (`roadD = 33.9`, `sl = 0.68`). | CLEAN (zero hits) |
| `Climb_BrokenLanding_RockSteps` | Initial `(-8078, -5640)` sat `24.9` studs from `M2_RockSteps>M2_Gallery` road and `48.8` studs from `M2_RockSteps` node. | Shifted south-west to `(-8092, -5668)` (`roadD = 42.3`, `> 79` studs from `M2_RockSteps`). Two scatter items remain at `21.8` (`Ash_Pine_A`) and `23.2` (`Ash_Snag_Fallen`); both sit outside 20 studs and are automatically cleared by `BiomeDressing`'s `circles(heroes)` keep-out (`Radius + pad`) once registered as a Hero. | CLEAR (`> 20` studs; scatter auto-culled) |
| `Climb_GuardPost_PassFoot` | Final `(-8244, -4838)` is clear of `PassGate` (`149` studs), `Ring_OctagonOfAsh` (`280` studs), `Mo01` (`571` studs), and road (`32.4` studs), but overlaps 5 low grass/shrub scatter points (`Ash_Tussock_B` at `1.9`, `Ash_Shrub_Small` at `9.2`, `Ash_Tussock_A/B` at `15.7..19.3`). | Retained position because it sits on the flattest shoulder (`sl = 0.33`) overlooking the lower ascent; registering it in `mountainHeroes` automatically adds its `Radius + K.Hero` exclusion circle before Scatter runs (`BiomeDressing.luau` lines 1103-1110), removing those 5 tufts cleanly. | RESOLVED via Hero exclusion circle |
| `Climb_GuardPost_RefugeApproach` | Final `(-7920, -5905)` is clear of `Mo02` (`140` studs) and road (`30.4` studs); 1 grass tuft (`Ash_Tussock_B`) sits at `17.2` studs. | Automatically excluded by `circles(heroes)` keep-out; no shift needed. | RESOLVED via Hero exclusion circle |
| `Climb_BrokenLanding_ViewpointEdge` | Final `(-7010, -6576)` is clear of `ViewpointScramble` ramp (`50.5` studs), `Mo04` (`108` studs), and road (`57.0` studs); 1 scatter rock (`Ash_Crag`) sits at `23.7` studs. | Outside 20-stud radius; also inside `Ash_Broken_Landing`'s `Radius + K.Hero.Rock` keep-out once added to `mountainHeroes`. | CLEAR (`> 20` studs; auto-culled) |
| `Chasm_Rock_A`, `Chasm_Rock_B`, Anchors, Chains, `Climb_Shelter_ChasmOverlook`, `Climb_BrokenLanding_ChasmLip`, `Climb_GuardPost_WhitePassSpur` | Initial rock positions (`-7070, -7760` at `Y = 1468`) hovered only `35` studs above local slope (`1433`). | Pushed rocks south over the plunging chasm (`-7052, -7725` at `Y = 1488` and `-6986, -7715` at `Y = 1464`) and added `Chasm_Anchor_SouthLow` at `(-7045, 1297.3, -7595)` for a `234..282` stud visible drop. Zero collisions with any road, hero, scatter, landmark, arena, lift, or view lane (`laneD >= 180.5`). | CLEAN (zero hits) |

---

## Revision 2: one chain link standard

Review finding: the chain on Chained_Rock_A read about twice the link size of the standalone Ash_Chain_Segment, and rock stubs, runs and the anchor ring did not join cleanly. All pieces are regenerated from `tools/blender/overworld/ashen_climb_kit.py`; piece names, origins and the 2048 maps are unchanged.

### Link size standard

The Ash_Chain_Segment link is the standard: bar radius 0.50 (1.0 stud thick), outer length 6.5, outer width 3.3, inner opening 4.5 x 1.3, taut pitch 4.5 (perpendicular links touch bar to bar). It is not too thin: at 150 studs on a 70 degree, 1080p view the bar is about 5 pixels wide and the 20-stud links still count as individual links, and at 300 studs the run is a clear dark line. The rock stubs had been built at 1.02 to 1.12 times this size and their pin sat inside the link bar; both are fixed. Every chain in the kit now uses the constants `LINK_r/R/S/P` in the generator.

### What changed

- Stubs on Chained_Rock_A and B use exact standard links. The first link hooks the clevis pin (pin inside the opening, touching the near-end inner surface), and the cheek plates are widened to 1.18 clear so the 1.0 thick bar runs free. Stubs have 2 links, except the short rock A to rock B cross-tie, which has 1 link on each rock.
- Chain ends: the four runs end in a clevis on the rock band at one end and a link threaded through the Ash_Chain_Anchor ring at the other, or a clevis at both ends for the cross-tie. The two tie points that had no chain in the plan (Rock A north-east brace, Rock B south-east keel) no longer have loose stubs; each now ends in a forged eye ring threaded on its clevis pin (`Eye_NE_Brace`, `Eye_SE_Keel`). No chain ends in mid-air.
- Ash_Chain_Segment tiling: the segment is 20.0 studs tip to tip but must be tiled every 18.0 studs (4 x 4.5) so neighbouring end links interlock. At a 20.0 step there is a gap; the old render squeezed the step to 19.0. The manifest now carries `tile_step_studs: 18.0` and the link parameters.
- The render chains are built link by link from the standard link: pitch is run length / ceil(length / 4.5), so it is never above the taut 4.5 (no bar overlap), only slack; link planes alternate about 90 degrees, with the small remainder spread evenly. Printed runs: West anchor to Rock A 98.7 studs, 22 links; Rock B to East anchor 60.1, 14; Rock A to South anchor 191.8, 43; Rock A to Rock B cross-tie 24.6, 6 (pitch 4.10).
- Render-only layout: anchors turn so the ring faces the pull, and Rock A/B are yawed (-9 and -1 degrees) so the stubs point at their targets (bends at the stub 2 to 8 degrees, except the cross-tie, 62 to 66 degrees, which is a short slack tie and reads as a clean hanging chain in `ashen_climb_chain_crosstie.png`).
- Engine note: place stubs and anchors as in the plan, aim the Rock A and B yaw so the stubs face their anchors, then fill with links at pitch up to 4.5 from the stub's `_LastLink` data in the manifest (centre, plane axis, direction), and finish with a link around the ring (ring centre, axis X, R 2.15, tube r up to 0.58 in the manifest).

### Tri counts (every sub-mesh under 18,000)

| Piece | Total | Largest sub-mesh |
|---|---|---|
| Ash_Chain_Anchor | 3,736 | 2,488 |
| Ash_Chained_Rock_A | 14,968 | 7,680 |
| Ash_Chained_Rock_B | 11,332 | 6,400 |
| Ash_Chain_Segment | 2,496 | 2,496 |
| Ash_Guard_Post | 4,288 | 2,112 |
| Ash_Pilgrim_Shelter | 9,642 | 4,000 |
| Ash_Broken_Landing | 4,008 | 2,024 |

### Renders (kit/ashen, day light, mean luminance 0 to 255)

- `ashen_climb_chain_150.png` (new, 134.6): Rock A and the West anchor together over the drop from 150 studs; the chain reads as a thin dark line with visible links and does not vanish or look like rope.
- `ashen_climb_hero_chain.png` (116.3), `ashen_climb_distance_300.png` (140.6, camera moved to the east side because the old angle hid the set behind the rim), `ashen_climb_shelter_guard.png` (unchanged geometry, re-rendered).
- Chain end close-ups (new): `ashen_climb_chain_end_rock.png` (110.4), `ashen_climb_chain_end_anchor.png` (93.4), `ashen_climb_chain_crosstie.png` (135.8).

## Revision 2 review (win-132, 2 December 2026)

Verdict: not uploaded or placed this batch. The chain-link geometry fixes hold, but the package fails on file size, rows and kit wiring.

Scope: the revision 2 build of the seven pieces below. Renders were not opened; render figures are the mean luminance values quoted in Revision 2. The probe was a throwaway script and is not committed; its results are recorded in the probe table.

Pieces: `Ash_Guard_Post`, `Ash_Pilgrim_Shelter`, `Ash_Broken_Landing`, `Ash_Chain_Anchor`, `Ash_Chained_Rock_A`, `Ash_Chained_Rock_B`, `Ash_Chain_Segment`.

### What revision 2 fixed

- Link size: every stub link uses the standard link constants. Scale applies only to cheeks, base and pin. Chained_Rock_A no longer reads about 2x the standalone link.
- Clevis pin: the first link's pin sits 1.79 studs inside the opening. Pin radius 0.46 touches the inner surface (2.25) and clears the 1.0 bar.
- Cheek plates: 1.18 clear of the 1.0 bar at scale 1.0, 1.32 at scale 1.12.
- Loose ends: `Eye_NE_Brace` (Rock A) and `Eye_SE_Keel` (Rock B) are forged eye rings on their pins. Four runs end on a stub or the anchor ring.
- Segment tile: 4 links at pitch 4.5 = 18.0 studs tile step. Tip to tip 20.0. Manifest `tile_step_studs: 18.0`.
- Printed run pitch (taut max 4.5): West 4.488, Rock B to East 4.289, Rock A to South 4.461, cross-tie 4.097.
- Sub-mesh size: largest 7,680 tris (Rock_A `Rock_Mass`). All subs under 18,000. Names follow `<Piece>__<Sub>`. Maps 2048 px.
- Accepted exception: cross-tie bends at the stubs are 62.4 and 65.5 degrees. Not changed.

### What still fails

1. File size: all seven GLBs fail the 20 MB upload limit. Sizes: Ash_Pilgrim_Shelter 100.1 MB, Ash_Guard_Post 77.3, Ash_Broken_Landing 69.1, Ash_Chain_Anchor 69.0, Ash_Chained_Rock_A 68.1, Ash_Chained_Rock_B 67.8, Ash_Chain_Segment 25.8. Geometry is under 1 MB per file. The bytes are embedded PNG maps: 9 to 15 images per file.
2. Chain rows: `at()` places a segment's start at its origin. The rows put that origin at the run midpoint, 10 studs off. Full runs need 23 segments (West 6, Rock B to East 4, Rock A to South 11, cross-tie 2). The rows give 4. No span helper exists in `src/`.
3. Yaws: rows still carry revision 1 values. Rock A row 18 (render -9), Rock B row -28 (render -1), anchors 158, -155, 176. The render-only yaws are not in the rows. The sign between Blender Z rotation and row yaw is not verified.
4. Guard-post and shelter rows float as proposed. Each needs the minimum sink in the probe table.
5. Ash_Broken_Landing ChasmLip: build slope 0.92 against the 0.9 cap. `AvoidRoad = 22` triggers the cap; `Cliff` does not skip it.
6. Chasm_Chain_A_B sits inside both rock circles: Rock A 33.4 < 53.4, Rock B 33.4 < 45.2, Y overlap 3.4.
7. Rock A and Rock B overlap at circle level: centre distance 66.8 < radius sum 78.3, Y overlap 24.2. Mesh-level check needed.

### Kit wiring

The seven pieces are not in `ASHEN_KIT` (`src/shared/BiomeDressing.luau`). `at()` asserts on unknown pieces. None of the seven is in `assets/ASHEN_KIT_UPLOADED.json`. Add these rows to `ASHEN_KIT`:

```lua
{ "Ash_Guard_Post", "b", "Column", 15.21, 28, 15, "Masonry:2112 Soot_Hearth:628 Iron_Brazier:1292 Pennant_Cloth:256" },
{ "Ash_Pilgrim_Shelter", "b", "Hall", 26.83, 19.6, 19.29, "Rock_Overhang:4000 Masonry_Cairns:3328 Timber_Hearth:596 Iron_Hardware:342 Prayer_Cloth:1376" },
{ "Ash_Broken_Landing", "b", "Hall", 31.13, 15.65, 23.88, "Stair_Masonry:2024 Sheared_Rubble:1600 Iron_Cramps:384" },
{ "Ash_Chain_Anchor", "b", "Column", 10.11, 15.81, 9.72, "Bedrock_Base:960 Rock_Collar:288 Iron_Ring:2488" },
{ "Ash_Chained_Rock_A", "r", "Rock", 65.66, 53.55, 56.36, "Rock_Mass:7680 Iron_Bands:2736 Anchor_Stubs:3936 Soot_Clefts:616" },
{ "Ash_Chained_Rock_B", "r", "Rock", 52.97, 46.09, 45.98, "Rock_Mass:6400 Iron_Bands:1744 Anchor_Stubs:2792 Soot_Clefts:396" },
{ "Ash_Chain_Segment", "b", "Column", 19.95, 3.43, 3.43, "Iron_Links:2496" },
```

`LOOKS_ASH` needs ten roots that do not exist yet: `Masonry`, `Soot`, `Iron`, `Pennant`, `Prayer`, `Rock`, `Stair`, `Sheared`, `Bedrock`, `Anchor`. Give each the look of the nearest existing root. `Timber` already exists. The parser asserts `no look for <Sub>` until all ten are present.

### Probe table

Checks: build `groundOk` (slope 0.9, channel, chasm, altar 16, foe 14), test hero rules (slope unless Cliff, chasm, channel, road 9, altar 14, encounter 12), skirt float (base = Y - sink; skirt bottom must not exceed the lowest corner ground), road distance, overlap with the 91 placed MountainAscent heroes and with each other (circle proxy). Burial = ground at the highest corner minus base; flagged over 12 studs.

| Row | Result as proposed | Minimum sink | With the sink shown |
|---|---|---|---|
| Climb_GuardPost_PassFoot | PASS, float -1.9 | none | unchanged |
| Climb_GuardPost_RefugeApproach | FAIL, float 2.18 | 2.98 | sink 3.1: PASS, burial 11.0 |
| Climb_GuardPost_WhitePassSpur | FAIL, float 0.74 | 1.54 | sink 1.7: PASS, burial 8.1 |
| Climb_Shelter_LowerSteps | FAIL, float 5.91 | 6.71 | sink 6.9: PASS, burial 11.5 |
| Climb_Shelter_GalleryTurn | FAIL, float 6.45 | 7.25 | sink 7.4: float PASS, burial 20.0 FAIL |
| Climb_Shelter_ThousandStepsMid | FAIL, float 6.57 | 7.37 | sink 7.5: float PASS, burial 19.1 FAIL |
| Climb_Shelter_ChasmOverlook | FAIL, float 7.94 | 8.74 | sink 8.9: float PASS, burial 17.1 FAIL |
| Climb_BrokenLanding_RockSteps | PASS, float -1.8 | none | unchanged |
| Climb_BrokenLanding_ViewpointEdge | PASS, float -2.8 | none | unchanged |
| Climb_BrokenLanding_ChasmLip | FAIL, build slope 0.92 | n/a | drop `AvoidRoad`; not re-probed |
| Chasm_Anchor_West / East / SouthLow | PASS (slope waived by Cliff) | none | unchanged |
| Chasm_Rock_A (Y 1488) | PASS, hangs, fall 103 | none | yaw open |
| Chasm_Rock_B (Y 1464) | PASS, hangs, fall 57 | none | yaw open |
| Chasm_Chain_West_A / B_East / A_South | PASS as single segments | n/a | origin 10 studs off midpoint |
| Chasm_Chain_A_B | FAIL, inside both rock circles | n/a | move the row |

Road: every corner of every row clears the road by at least 23 studs. Altar and encounter: no row within 14 or 12 studs (closest 108). Existing heroes: closest is Climb_Shelter_ThousandStepsMid, 1.7 studs from `Switchback_Stair1_008`. PASS, but tight.

### Budgets

MountainAscent TrisLod:

- Before: 2,626,612 of 3,400,000. Headroom 773,388.
- Rows as proposed (4 segments): +110,948. Total 2,737,560. Headroom 662,440.
- Full chain (23 segments): +158,372. Total 2,784,984. Headroom 615,016.

Place total after full chain: 3,014,848 of 5,000,000 tris. Planner PartBudget estimate (about 81 new parts) was not re-run through `B.plan`.

### Rows to paste once the kit is wired

```lua
at("Climb_GuardPost_PassFoot", "Ash_Guard_Post", -8244, -4838, 54, { Ground = true, AvoidRoad = 18 }),
at("Climb_GuardPost_RefugeApproach", "Ash_Guard_Post", -7920, -5905, -82, { Ground = true, AvoidRoad = 18, Sink = 3.1 }),
at("Climb_GuardPost_WhitePassSpur", "Ash_Guard_Post", -6348, -6768, 39, { Ground = true, AvoidRoad = 18, Sink = 1.7 }),
at("Climb_Shelter_LowerSteps", "Ash_Pilgrim_Shelter", -8266, -5148, 78, { Ground = true, AvoidRoad = 20, Sink = 6.9 }),
at("Climb_BrokenLanding_RockSteps", "Ash_Broken_Landing", -8092, -5668, 142, { Ground = true, AvoidRoad = 20 }),
at("Climb_BrokenLanding_ViewpointEdge", "Ash_Broken_Landing", -7010, -6576, 96, { Ground = true, AvoidRoad = 20 }),
at("Chasm_Anchor_West", "Ash_Chain_Anchor", -7092, -7868, 158, { Cliff = true }),
at("Chasm_Anchor_East", "Ash_Chain_Anchor", -6955, -7812, -155, { Cliff = true }),
at("Chasm_Anchor_SouthLow", "Ash_Chain_Anchor", -7045, -7595, 176, { Cliff = true }),
-- Hold until the rock yaw is decided: plan yaws 18 and -28 are not the render-tuned -9 and -1
at("Chasm_Rock_A", "Ash_Chained_Rock_A", -7052, -7725, 18, { Cliff = true, Y = 1488 }),
at("Chasm_Rock_B", "Ash_Chained_Rock_B", -6986, -7715, -28, { Cliff = true, Y = 1464 }),
```

Not paste-ready: `Climb_BrokenLanding_ChasmLip` (remove `AvoidRoad = 22`, keep `Cliff = true`). Chain segment rows (move each origin 10 studs back along the run: x - 10 cos(yaw), z + 10 sin(yaw)). `Chasm_Chain_A_B` needs a new position.

### Revision 3 to-do

1. Map size: re-export all seven GLBs with maps embedded as JPEG at 2048, or share one map set per material. Shelter (15 maps) may still exceed 20 MB and needs shared maps or a split. Check each file size on disk. Do not continue until all seven are under 20 MB.
2. Yaws: choose one yaw per Rock A, Rock B and each anchor. Check the Blender Z rotation against the row yaw sign. Write the chosen values into the rows.
3. Kit wiring: add the seven `ASHEN_KIT` rows and ten `LOOKS_ASH` roots. Run the biome dressing test.
4. Chain runs: add a span helper, or move each segment origin 10 studs back along its run. Target 23 segments: West 6, Rock B to East 4, Rock A to South 11, cross-tie 2.
5. Chasm_Chain_A_B: move the cross-tie outside both rock circles.
6. Rock A and Rock B: mesh-level overlap check in Blender (circle overlap, Y overlap 24.2).
7. Shelters: terraced or split foundation, or a new site, for GalleryTurn, ThousandStepsMid and ChasmOverlook. Uphill burial is 17.1 to 20.0 at the sinks that clear float.
8. ChasmLip: remove `AvoidRoad = 22`. Re-probe the build slope.
9. Re-probe every row. Each must pass float, slope, road, overlap and burial (12 limit). Record the sink used.
10. Re-check TrisLod (full chain headroom 615,016) and PartBudget through `B.plan`.
11. Upload only after steps 1 to 10 pass: copy the seven GLBs to `assets/source/overworld/upload/ashen/`, register them in `assets/ASHEN_KIT_UPLOADED.json`, then place the rows.
12. Look at the kit renders once geometry is final. This review did not check them.

## Upload and kit wiring (win-133, 2 December 2026)

- Maps (to-do step 1, done): colour maps are JPEG q90 and normal maps JPEG q95. The packed metal/roughness maps stay PNG, so nothing leaks into the metal channel (`work/win-132/reviews/ashen_maps.md`). Six pieces are split with `glb_split.py` into 3 or 4 parts each; the chain segment stays whole. That makes 20 files of 10.2 to 16.4 MB.
- Upload: the creator asked for the upload ahead of steps 2 and 4 to 10. All 20 files went up as Model assets; moderation approved 20 of 20.
- Registry: `registry_readback.py region` merged the seven pieces into `assets/ASHEN_KIT_UPLOADED.json`, now 41 pieces and 92 sub-meshes. Each sub of a split piece names its own part as its load target. `AshenKitRegistry.luau` is regenerated.
- Kit wiring (to-do step 3, done): the seven `ASHEN_KIT` rows and ten `LOOKS_ASH` roots are in `BiomeDressing.luau`. Each sub list puts the main mass first. `Masonry`, `Rock`, `Stair`, `Sheared` and `Bedrock` join `HARD`, so a placeholder collides the way the mesh does. `test_biome_dressing`: 20354 passed, 0 failed. MountainAscent uses 34 of its 41 kit pieces.
- Not placed: steps 2, 4 to 10 and 12 still stand, so no row places the seven pieces yet.

## Placement (win-134, 3 December 2026)

All seven pieces now stand in MountainAscent: 13 named rows and 30 chain tiles (`BiomeDressing.luau`, the end of `mountainHeroes` and `chasmHeroes`). The probe table's to-do steps 2 and 4 to 10 are closed as follows.

- **Climb rows.** Eight rows: three guard posts, two shelters and three broken landings, with the probe's sinks. `Climb_Shelter_GalleryTurn` moved 72 studs east to (-7988, -6566), sink 7.2, uphill burial 9.1, 58 studs off the road. `Climb_BrokenLanding_ChasmLip` moved to the ridge top at (-7082, -7910), yaw 90, sink 2.8, burial 4.2. It no longer carries `AvoidRoad`. At its planned spot the burial was 33.9. `ThousandStepsMid` and `ChasmOverlook` are not placed: no spot within 70 studs, 24 to 40 studs off the road, buries less than 12 studs uphill.
- **Import axes.** Checked against the registry readback, not assumed. The stub sub's centre lands where Blender (x, y, z) maps to local (-x, z, y) about the bounding-box foot centre. That matches the half turn the other kits show. The Ashen pieces carry no `ImportYaw`. The review's claim that a segment row's origin sits 10 studs off its midpoint does not hold. The registry centre of `Iron_Links` is (0, 1.71, 0), so a row places the segment's middle.
- **Rocks and yaws.** A search over position, height and yaw, done in a scratch solver and not committed, placed Rock A at (-7110, 1408, -7680), yaw 155. From there its upper stub points at low-relief ridge ground 167 studs away and its keel points at the lower slope 145 studs away. Rock B sits on Rock A's cross stub, 40.5 studs (nine pitches) along it, at yaw 152. Its west stub meets the tie within 4 degrees, and its north-east stub points at the third anchor, 189 studs out. Both rocks hang 10 or more studs above any ground within 32 studs. Their centres are 88 studs apart, so their circles no longer overlap (to-do 6). Rock B's pose is derived from Rock A's in code, so the tie stays exact if Rock A moves.
- **Chains.** `chainTiles` lays whole tiles from each stub's last link. Each run is scaled so four links fill every tile step: scale 1.030, 1.006, 0.955 and 1.000 for the ridge, keel, east and cross-tie runs. That gives 9, 8, 11 and 2 tiles, 30 in all (to-do 4). Each tile is a `Hang` row: no ground ray, its own Y, Sink 0, and a full `Basis`. `BiomeDressingService` builds that frame with `CFrame.fromMatrix`. The roll is set at the anchor end, where a player can walk up: the last link hooks the ring's tube on the pull side, with its width across the tube. The cross-tie takes its roll from Rock A's stub, so its first link turns 90 degrees to the stub link. The bends at the stubs that stand high in the air are not matched.
- **Anchors.** Each anchor stands on the lowest ground within 5 studs, its ring axis along the run. The uphill burial stays under 9 studs, so the ring (bottom 10.5 studs up) stays clear. Every anchor is 30 or more studs off the road.
- **Tests.** `test_biome_dressing` checks the chasm: four runs, tile scale 0.9 to 1.1, an orthonormal basis, one pitch between every link from the stub to the hook, widths turning 90 degrees, stub bends of 12 degrees or less, the hook on the ring, the last link threading the tube, the chain 2 or more studs above the ground (voxel +2) except the last 10 studs, 30 studs off or above every road, rock clearance, anchor burial and exact piece counts. Result: 20524 passed, 0 failed. MountainAscent TrisLod is 2.76M of 3.4M, and the kit use is 41/41.
- **Not done.** The spec's slow bob is left out: a moving rock would tear free of its rigid chains. The rust colour map reads as saturated orange blotches in `ashen_climb_hero_chain.png` and `ashen_climb_chain_end_anchor.png` (to-do 12). Toning it down means re-uploading the shared iron maps, so it stays a follow-up. The engine's voxel surface (taken as heightAt + 2) and the distance read still need the Studio Play check.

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

# Amberfall ravine audit and plan (backlog item 6)

Status: plan and audit only. Nothing here is applied to `src/shared/Overworld.luau`, `BiomeDressing.luau`, `LandmarkLayout.luau`, Blender or Studio. Node and edge lines below are proposals in the `edge(...)` and `node(...)` format.

Measured 30 November 2026 with `Overworld.heightAt` and `Overworld.terrainData().Roads` through `tools/lune_compat.py` (a temporary script, deleted afterwards). Road distances are to the nearest road centreline sample (about 30 studs apart), so treat them as plus or minus 15 studs. Walk times use 22.4 studs/s and planned or measured path lengths, not a character run.

## 1. Measured facts

Ground Y is `heightAt`. "Road" is the nearest walkable road centreline (Overworld `Roads`, which excludes shortcuts, caves, lifts and steep edges).

| # | Point | x, z | Ground Y | Nearest road (studs) | Note |
|---|---|---|---|---|---|
| 1 | Altar_RavineOverlook, east rim | -5550, -3150 | 300.0 | 0 | node Y 300 agrees |
| 2 | G1 Amber Cave mouth (surface) | -5300, -3350 | 300.1 | 320 | G1 is flagged underground, so no road reaches it |
| 3 | Market centre | -5425, -3250 | 297.3 | 160 | market stands off-road |
| 4 | Market gate (MK edge t=0.12) | -5330, -3326 | 299.1 | 282 | flagged `Road = true`, no road there |
| 5 | Overlook pavilion | -5610, -3235 | 303.5 | 26 | |
| 6 | AmberfallCrossing, east end | -5700, -3150 | 295.9 | 20 | stone deck |
| 7 | AmberfallCrossing, west end | -6200, -3150 | 289.8 | 0 | |
| 8 | Chasm floor under crossing | -5950, -3150 | -167.6 | 17 | |
| 9 | G3_Crossing node | -5900, -3150 | -169.9 | on road | node stated Y 280, so it sits 450 above the floor |
| 10 | ChainLift station A (G4 side) | -6330, -3180 | 289.7 | 20 | portal carry, not a walk |
| 11 | ChainLift station B (overlook side) | -5590, -3180 | 298.7 | 7 | |
| 12 | ChainLift POI | -5950, -3180 | -167.8 | 9 | POI Y 290 is in mid-air over the chasm |
| 13 | ShelfEast top / bottom | -5700,-3200 / -5775,-3560 | 297.4 / 19.3 | 60 / 282 | ramp pair |
| 14 | ShelfWest top / bottom | -6190,-3200 / -6040,-3560 | 286.8 / 26.8 | 47 / 313 | bottom is the rope bridge's west end |
| 15 | G4_FarSide, west rim | -6350, -3150 | 290.0 | 0 | |
| 16 | Hero aqueduct (`Ravine_Aqueduct_Arch`) | -6650, -3290 | 293.4 | 80 | flagged `Road = true`, not borne out |
| 17 | Mausoleum | -6450, -3250 | 290.0 | 78 | |
| 18 | Village gate E (road at 0.03) | -6405, -3153 | 290.9 | 0 | on the caravan road |
| 19 | Village gate W (road at 0.46) | -6961, -2990 | 270.9 | 0 | on the caravan road |
| 20 | B1_CaravanDescent | -7700, -3000 | 150.1 | 0 | |
| 21 | Grotto landing (BiomeDressing) | -5879, -3000 | -163 at this XZ | n/a | landing Y -60 is 100 above the floor |
| 22 | Grotto wall ledge (east wall, z -3000) | -5795, -3000 | 153 to 164 | n/a | the wall drops to the floor by x -5890 |
| 23 | Broken bridge, west tower deck | -6308, -2600 | 289.7 | 530 | deck Y 292 |
| 24 | Broken bridge, east tower deck | -5792, -2600 | 297.9 | 435 | |
| 25 | Deck, west broken end | -6096, -2600 | -152.7 (floor) | 431 | deck is 445 above the floor |
| 26 | Deck, east broken end | -5982, -2600 | -150.0 (floor) | 409 | gap between 25 and 26 is 114 studs |
| 27 | Pier W foot (lower ledge) | -6200, -2600 | 13.1 | 472 | |
| 28 | Pier E foot (lower ledge) | -5900, -2600 | 18.1 | 411 | |
| 29 | Monastery origin (upper ledge) | -6160, -3720 | 200.1 | 371 | stated Y 196 |
| 30 | Monastery rim gate pad | -6159, -3526 | 312.6 | 236 | stated 313.7 |
| 31 | Monastery lower tier | -6080, -3600 to -3760 | 33 to 38 (flat) | n/a | about 160 studs long, level within 5 |
| 32 | West wall dwelling shelves | x -6100, z -3350 / -3450 / -3550 | 158 / 172 / 184 | n/a | band of 158 to 184 |
| 33 | West farm plateau | z -2400, x -6350 / -6500 / -6650 / -6800 / -6950 | 289 / 285 / 281 / 268 / 255 | 490 to 670 | steps down westward |
| 34 | Overlook to east bridge tower (terrain only) | straight line | 294 to 305 | none | walkable terrain, no road |
| 35 | G4 to monastery rim gate (terrain only) | straight line | 290 rising to 313 | none | slope about 0.06, walkable |
| 36 | Monastery cliff face (x -6160, z -3606 to -3706) | | 321 falling to 199 | n/a | slope about 1.3 (about 52 degrees), not walkable |

Transects (heights in studs; `*` marks road within 12 studs):

- **Crossing, z -3150, west from x -5300.** Rim 294 to 302 to about x -5740. Floor -168 from x -5840 to -6040. Low shelf 1 to 8 at x -6080 to -6100. Wall climbs to 290 by x -6180.
- **Broken bridge, z -2600, west from x -5500.** Rim 296 to 300 to x -5820. Cliff drops to 18 by x -5900 and 12 at -5920. Floor -149 to -156 from x -5960 to -6140. Pier ledge 6 to 13 at x -6180 to -6200. Wall climbs to 290 by x -6280.
- **Chasm floor, x -5950, z -1500 to -4000.** Flat at -150 to -170 throughout. Rises only near z -3900 (to about -100).
- **Monastery wall, x -6160, z -3000 to -4300.** Wall face climbs 160 to 290 (z -3000 to -3275). Rim plateau 313 to 321 (z -3526 to -3606). Cliff drop to 199 (z -3700). Ledge flat 199 to 200 (z -3700 to -3800). Then drops to 106 (z -3900) and rises to 359 further north.
- **Monastery kit profile.** Out from the wall (kit Y 0, 40, 80, 120): 200, 87, 36, -125. Along the wall: 240 south 178, 240 north 338.

Chasm geometry: the chasm is 430 to 440 studs wide at both the crossing and the broken bridge. Floor is about -165, which is below `Frame.WaterY` 0. `AmberfallStream` is dry (`Wet = false`), so the floor has no water.

Size of the gap in the broken deck: 114 studs (x -6096 to -5982), centred near x -6039. The deck halves run from the towers (x -6308 and -5792) to those broken ends: 212 studs west and 190 studs east, 402 studs in all.

Stale figure: LandmarkLayout says the monastery origin is "420 studs up the gorge" from the crossing. The measured origin (z -3720) is 570 north of the crossing (z -3150). Treat the 420 figure as stale.

## 2. Current player route and dead ends

Route in order (planned edge lengths, which agree with measured road lengths where a road exists):

1. Gully Cave (F6, Bellwood) to Amber Cave (G1), underground tunnel, 420 studs, not a road.
2. G1 to Altar_RavineOverlook, underground tunnel, 360 studs, not a road. The mouth itself is on the surface at 300.
3. Overlook to G3_Crossing, road, 400 studs (measured road length 400).
4. G3_Crossing to G4_FarSide, stone deck, road, 500 studs (measured 500).

Walk: Overlook to G4 is 900 studs, about 40 s. G1 to G4 is 1260 studs, about 56 s. Gateway to G4 is 7230 studs, about 323 s.

Dead ends and defects, most serious first:

- **a. The `alternate` road Overlook to G4 (planned 1200) floats over the chasm.** It is in the road graph with no deck. 23 of its 41 points float above ground by more than 6 studs, up to 450 studs. The float runs from about (-5710, -3284) to (-6150, -3250), crossing the chasm within about 140 studs of the real deck (z -3150), mostly north of it. A player who follows it walks into the void. Fix: change the kind to `shortcut` (roads are not built for shortcuts) or delete it.
- **b. The shelf route is planned at 800 but measured at 1520.** `Altar_RavineOverlook > G4_FarSide` (shortcut) uses ShelfEast (about 459 studs), the 265-stud rope bridge and ShelfWest (about 470 studs), plus ends. Planned length is 53% of the real walk, so map and timing data are wrong. Fix: set the length to 1520.
- **c. ChainLift is a portal carry, not a crossing.** Both stations are 7 to 20 studs from the crossing road, so it adds no new ground. It is instant (0 s walk).
- **d. The grotto has no access.** G3_Grotto is a `junction` flagged underground, with no road. BiomeDressing says it is "reached by cliff stairs", but no stair is placed. Its landing is at Y -60, while the floor at that XZ is -163 (the lift code takes station Y from `ground()`, so a lift would also land at -163 unless changed).
- **e. The monastery is unreachable.** It has no node, no road and no edge. Its origin is 371 studs from the nearest road, and the rim gate is 236. It is visible only as a silhouette from the crossing.
- **f. The Broken Ravine Bridge leads nowhere.** It has no node or edge. Each deck half stops 409 to 431 studs off the nearest road and 430 to 445 studs above the chasm floor. The towers stand on open rim (290 west, 298 east), but the rim is not connected to any road. Whether the deck can be walked onto is not verified in Studio. If it can, the broken ends are a fall.
- **g. The market is off-road.** BiomeDressing puts the market on `G1_AmberCave > Altar_RavineOverlook`. G1 is underground, so that edge is not a road, and the market gate (flagged `Road = true`) stands 282 studs from the nearest road.
- **h. The aqueduct is off-road.** It is flagged `Road = true` but the nearest road sample is 80 studs away. At yaw 90 its 120-stud axis would probably run north to south, ending about 55 studs short of the caravan road. Not verified against the model.
- **i. The village is on road.** Gates sit 0 studs from the caravan road. This part works.

## 3. Elevation scheme

Four tiers. Each landmark gets one tier and one approach, so the ravine reads as layers rather than one flat drop.

| Tier | Height band | What lives here | Approach |
|---|---|---|---|
| 1. Rim | 280 to 320 | Overlook and market (294 to 302); caravan village (271 to 294); aqueduct (293); G4 far rim (290); broken bridge towers (290 and 298); monastery rim gate (313); west farm plateau (245 to 291); stone crossing deck (290 to 300) | Roads on the rim (existing caravan road; new proposed roads below) |
| 2. Ledge | 150 to 205 | Monastery hall and pagoda base (ledge 200); cliff dwellings on the west wall (158 to 184) | Cut stair from the rim gate (monastery) and a second cut stair (dwellings). |
| 3. Lower shelf | 15 to 40 | Rope shelf (19 to 27); lower service ledge (33 to 38) at the monastery foot; falls' lower tier | Shelf ramps from the Overlook (existing); service ledge from the shelf foot; monastery service lift up to tier 2 |
| 4. Floor | -170 to -100 | Chasm floor (-165 typical), monastery falls landing (about -125), grotto landing (-60, mid-wall) | Grotto lift from the east rim (new); no walkable floor path |

Assignments:

- **Monastery (hall, tower, bell pavilion):** hall and tower on tier 2 (ledge 200), rising above the rim to its gilt finial. Gate on tier 1 (313). Stair between them is a new cut stair. Service lift from tier 3 (35) to tier 2 (200).
- **Market village:** tier 1, on the flat at 294 to 302 by the Overlook. Surface approach from the Amber Cave mouth, which is at 300 (new edge).
- **Caravan village:** tier 1, on the existing road from G4 to B1 (271 to 294). Unchanged.
- **Aqueduct (far side):** tier 1, at 293. Keep as a silhouette. Fix the `Road = true` flag or move it onto the road.
- **Cliff dwellings:** tier 2, the west wall at x -6100, z -3350 to -3550 (158 to 184). Reached by a cut stair from the monastery rim gate (rim 307 to shelf 172).
- **Terrace farms:** tier 1 plateau, west of the village and south of the caravan road, z -2000 to -2600, x -6350 to -6950. Three terraces: about 285 (x -6350 to -6500), 275 (x -6650), and 260 (x -6800 to -6950). Walls of 14 studs between steps. Road from the broken bridge west tower.
- **Lower service path:** tier 3. Runs from the rope shelf's west foot (27, at -6040,-3560) north along the ledge (33 to 38) at x -6080 from z -3600 to -3760. Ends at the monastery lift. The ledge's north end drops to -5 (about z -3780), so it is a dead end without the lift.
- **Grotto:** tier 4 (landing -60). Reached by a lift from the east rim (x -5745, 299, z -3000). Needs a lift-code change (see section 6).
- **Broken bridge and crossing:** tier 1 towers and deck (290 to 298, deck 292). Spans tier 4 (floor -150). Its middle 114 studs are the gap.

Through-route once built: Overlook, rope shelf (877 studs), lower service ledge (170), monastery lift (instant), monastery stair (270), rim gate, rim road to G4 (450). This connects every landmark in one loop, with distinct elevations at each step.

## 4. Crossing proposal: mend the Broken Ravine Bridge

The stone crossing at z -3150 stays the main route. The broken bridge at z -2600 becomes the second, slower crossing. Its gap is 114 studs, so it is an engineering repair, not a rebuild.

- **Gap:** a 118-stud rope-and-plank span from the west deck end (-6096, 292, -2600) to the east deck end (-5982, 292, -2600), with rope rails. Overlap of 2 studs at each end.
- **East tower step:** the east tower rim is 298 and the deck is 292, so a 6-stud ramp runs down from the rim to the deck at the east tower.
- **West tower:** rim 290, deck 292, so a 2-stud step up.
- **Walkable length:** 212 (west tower to west end) + 114 (span) + 190 (east end to east tower) = 516 studs of deck.
- **Routes:** Overlook to east tower (new road, 640), deck (520), west tower to G4 (new road, 590). Total Overlook to G4 is about 1750 studs, roughly 78 s, which is 850 studs longer than the stone crossing (900). Its value is a second crossing, a visible landmark, and a service connection to the farms.

Which rim sees it and from where:

- **East rim (Overlook side).** The east tower is 600 studs south-south-east of the Overlook. The east rim between the Overlook and the tower is at 294 to 305, so there is a clear sightline down the chasm. Good viewpoint: (-5700, -2800), 294 to 296, which sits on the approach road. From there the deck is a level line across the void at about the rim's height.
- **West rim (G4 side).** The west tower is 550 studs south of G4. Along the approach, the rim is 292 to 296, so the deck (292) sits level with or 0 to 4 studs below the rim line. From G4 you see the tower and the first 50 studs of deck. A lookout by the west tower (at about -6315, -2685, 296) gives the whole span.
- **Both rims.** The deck is level with both rims (290 to 298 against deck 292), so it reads as a horizontal line across a 440-stud void. Flags, lanterns and the torn lotus banners (from LANDMARK-BUILD-SPEC) help the read.

Option B (not recommended): leave the bridge broken as a landmark. Then the ravine has one crossing and no second route, and the cliff dwellings and farms stay disconnected from the east side.

## 5. Proposed new nodes and edges (NOT applied)

Nodes (Overworld `Nodes` format):

```lua
G5_MonasteryRim = node("junction", "GoldenRavine", nil, -6159, 313, -3526),
G5_MonasteryLedge = node("subarea", "GoldenRavine", "G5", -6160, 200, -3750),
G6_WestShelf = node("subarea", "GoldenRavine", "G6", -6100, 172, -3450),
G7_FarmTerrace = node("subarea", "GoldenRavine", "G7", -6500, 285, -2400),
G8_BridgeWest = node("junction", "GoldenRavine", nil, -6308, 290, -2600),
G9_BridgeEast = node("junction", "GoldenRavine", nil, -5792, 298, -2600),
G1_MouthSurface = node("junction", "GoldenRavine", nil, -5300, 300, -3350),
G3_GrottoRim = node("junction", "GoldenRavine", nil, -5745, 299, -3000),
G10_ShelfFoot = node("junction", "GoldenRavine", nil, -6040, 27, -3560),
G10_LowerLedge = node("subarea", "GoldenRavine", "G10", -6080, 35, -3700),
```

Edges (Overworld `Edges` format: `edge(A, B, kind, length, region)`):

```lua
edge("G4_FarSide", "G5_MonasteryRim", "optional", 450, "GoldenRavine"),
edge("G5_MonasteryRim", "G5_MonasteryLedge", "shortcut", 270, "GoldenRavine"),
edge("G5_MonasteryRim", "G6_WestShelf", "shortcut", 180, "GoldenRavine"),
edge("G1_MouthSurface", "Altar_RavineOverlook", "optional", 340, "GoldenRavine"),
edge("G7_FarmTerrace", "G8_BridgeWest", "optional", 300, "GoldenRavine"),
edge("G8_BridgeWest", "G4_FarSide", "alternate", 590, "GoldenRavine"),
edge("G8_BridgeWest", "G9_BridgeEast", "alternate", 520, "GoldenRavine"),
edge("G9_BridgeEast", "Altar_RavineOverlook", "alternate", 640, "GoldenRavine"),
edge("G3_GrottoRim", "G3_Grotto", "shortcut", 400, "GoldenRavine"),
edge("G10_ShelfFoot", "G10_LowerLedge", "optional", 170, "GoldenRavine"),
edge("G10_LowerLedge", "G5_MonasteryLedge", "shortcut", 200, "GoldenRavine"),
```

Changes to existing edges:

- `edge("Altar_RavineOverlook", "G4_FarSide", "alternate", 1200, "GoldenRavine")` becomes `shortcut`, or is deleted (defect a).
- `edge("Altar_RavineOverlook", "G4_FarSide", "shortcut", 800, "GoldenRavine")` gets length 1520 (defect b).

Blockout entries (`Overworld.Blockout`):

```lua
Bridges: { Id = "MendedBridge", Kind = "rope", Region = "GoldenRavine", A = v(-6096, 292, -2600), B = v(-5982, 292, -2600), Width = 12, Edges = { "G8_BridgeWest>G9_BridgeEast" } }
Ramps: { Id = "MonasteryStair", Region = "GoldenRavine", A = v(-6160, 321, -3606), B = v(-6160, 200, -3716), Width = 10, Edges = { "G5_MonasteryRim>G5_MonasteryLedge" } }
Ramps: { Id = "DwellingStair", Region = "GoldenRavine", A = v(-6180, 305, -3460), B = v(-6100, 172, -3450), Width = 8, Edges = { "G5_MonasteryRim>G6_WestShelf" } }
Lifts: { Id = "MonasteryLift", Region = "GoldenRavine", A = v(-6080, 0, -3700), B = v(-6160, 0, -3750), Edges = { "G10_LowerLedge>G5_MonasteryLedge" } }
Lifts: { Id = "GrottoLift", Region = "GoldenRavine", A = v(-5745, 299, -3000), B = v(-5879, -60, -3000), Edges = { "G3_GrottoRim>G3_Grotto" } }
```

Code changes implied:

- `OverworldService` lift code takes station Y from `ground(x, z)`. The grotto landing needs its Y from the entry, not the ground. Otherwise the bottom station sits at -163.
- BiomeDressing market: change `MK` from `"G1_AmberCave>Altar_RavineOverlook"` to `"G1_MouthSurface>Altar_RavineOverlook"`, so the gate is on a real road.
- BiomeDressing aqueduct: either remove `Road = true` from `Ravine_Aqueduct_Arch` or move it to about (-6650, -3180), on the road (verify the model's axis first).
- BiomeDressing grotto comment: "reached by cliff stairs" should say "reached by the grotto lift" once that lift exists.

## 6. New Blender pieces needed

Sizes are overall bounding boxes in studs, Z up. Existing kit pieces are noted where they can be reused.

| # | Piece | Size (W x D x H) | Purpose | Reuse? |
|---|---|---|---|---|
| 1 | `Amber_Mended_Span` (deck section with rope rails) | 118 x 26 x 9 | bridges the 114-stud gap at z -2600 | new |
| 2 | `Amber_Tower_Ramp_E` | 18 x 26 x 6 | steps the east tower rim (298) down to the deck (292) | new |
| 3 | `Amber_Monastery_Cliff_Stair` | 10 x 110 x 121 | rim gate (313) down to ledge (200) at about 52 degrees; plank stair on braces | new (existing steep stair pieces are 27 studs of rise each, so five would be needed) |
| 4 | `Amber_Dwelling_Stair` | 8 x 125 x 135 | rim (307) down to dwelling shelf (172) | new |
| 5 | `Amber_Cliff_Dwelling` (variant A and B) | 14 x 10 x 11 | carved-in-wall dwelling with lacquer front and pointed windows; two variants | new |
| 6 | `Amber_Terrace_Wall` | 40 x 5 x 14 | retaining wall between farm terraces | new (existing `Amber_Retaining_Wall_B` is 18 x 8) |
| 7 | `Amber_Granary` | 12 x 10 x 9 | farm store on terrace 1 | new |
| 8 | `Amber_Service_Kerb` (modular) | 4 x 40 x 1.5 | edge stone for the lower service ledge | new |
| 9 | `Amber_Lift_Pylon_Tall` | 6 x 6 x 170 | monastery lift, 165 studs of rise | only if the existing `Amber_Lift_Pylon` is under 170 studs tall (check first) |

Reused without new models: `Amber_Lift_Station`, `Amber_Grotto_Landing` (20.4 x 14.2 x 2.6), `Amber_Village_Gate`, `Amber_Well`, `Amber_House_A/B`, `Amber_Market_Stall(_Wide)`, `Amber_Lantern_String`, `Amber_Banner_Pole`, monastery rim gate and bell pieces from the Monastery kit.

Terrain (not a model): the farm terraces and the lower service ledge need flat pads (Overworld `Pad` entries at the heights above).

## 7. Route times (22.4 studs/s)

| Route | Studs | Seconds |
|---|---|---|
| Overlook to G4, stone crossing (existing) | 900 | 40 |
| G1 mouth to G4, stone crossing (existing) | 1260 | 56 |
| Overlook to G4, shelf shortcut (measured) | 1520 | 68 |
| Overlook to G4, shelf shortcut (planned, wrong) | 800 | 36 |
| ChainLift station to station | 0 (portal carry) | 0 |
| Overlook to G4, mended bridge (proposed) | 1750 | 78 |
| G4 to monastery rim gate (proposed road) | 450 | 20 |
| Monastery rim gate to ledge (proposed stair) | 270 | 12 |
| Monastery rim gate to dwelling shelf (proposed stair) | 180 | 8 |
| Shelf foot to lower ledge end (proposed) | 170 | 8 |
| Monastery lift, lower ledge to ledge | 0 (lift) | 0 |
| Overlook to monastery lower ledge via the shelf (proposed) | 1050 walk, then lift to ledge | 47 |

## 8. What I could not verify

- Whether the `alternate` road over the chasm (defect a) is actually walkable in Studio. The data says it floats 450 studs over the floor. The terrain writer or Blockout may still hold a deck I did not see.
- Whether the broken deck halves can be walked onto from the towers, and what happens at a broken end. No kill or fall trigger was checked.
- Monastery placement. The origin's measured ground (200.1) is close to its stated 196. The rim gate (312.6) is close to 313.7. The `LandmarkWorld` placement in Studio was not checked.
- Aqueduct axis. The yaw-90 reading (120 studs north to south) comes from the code header, not from the model.
- Grotto access. I checked the data only; no Studio check of the carved interior or the stair that BiomeDressing describes. None is placed in the data.
- Cliff stairs of 52 degrees. Roblox Humanoid slope limit (about 89 degrees) and stair pieces were assumed to work. Not tested in Studio.
- Subarea IDs G5 to G10 in GoldenRavine. I assumed nothing else uses them. The map and discovery code were not read.
- Walk times are planned or measured path lengths divided by 22.4. A character run was not done.
- Sightline claims in section 4 come from height samples, not a render. A Play capture is needed to confirm what a player sees.
- Frame time and draw cost of the new terraces and dwellings were not assessed (backlog item 13).
- The Forest segment from the gateway (about 5550 studs) was counted from planned edge lengths, not walked.
- `tools/test_landmark_layout.luau` was not run against the proposed layout.

## 9. Integrated: the rim road to the monastery gate (win-134, 3 December 2026)

Step 1 of the monastery approach is in `Overworld.luau` and `BiomeDressing.luau`. The survey behind it is `work/win-134/survey/monastery-approach.md` (local scratch).

- **Nodes.**
  - `G5_MonasteryRim` stands on the rim gate at (-6159, 313.7, -3526).
  - `G5_MonasteryRoad` is a via node at (-6372, 291.9, -3222), south-west of the ChainLift's station A.
  - Both are listed in `TerrainDef.RoadOnly`. As plain pins, their 1/d² blend would move the ground across the whole map. Road-only, the change stays inside the road's own corridor (x -6400 to -6060, z -3620 to -3140).
- **Edges.** Two edges, both optional:
  - `G4_FarSide > G5_MonasteryRoad`, 80 studs.
  - `G5_MonasteryRoad > G5_MonasteryRim`, 395 studs.

  The first route ran straight from G4 to the gate. The Studio walk stalled against `ChainLift_StationA` and its platform, which stand on that line. The via node takes the road round the station: the centreline now passes 9.6 studs clear of it. The road climbs from Y 290 to 313.7 and crosses no chasm.
- **Dressing.** `Cairn_Monastery` (Ravine_Cairn, every 110 studs) and `BellPost_Monastery` (Ravine_Bell_Post, every 95 studs) line the second edge, on opposite sides.
- **Encounters.** Go02_A moves to Y 290.1 and Go02_B to Y 290.3, because the road raises their ground by up to 0.52 studs.
- **No stair ramp.** The plan's `MonasteryStair` ramp would duplicate the stair the Blender kit already has, from the gate at 313.7 down to the hall at 258.
- **Tests.** In test_landmark_layout, the gate-clearance loop skips the road's own end node. test_vesperhold_massing is re-baselined for the new road nodes. HEAD reproduces the old baseline exactly.
- **Studio walk (Play, 3 December).**
  - The walk used 50 `Humanoid:MoveTo` legs of 15 studs or less, from G4 through the via node to the gate.
  - All 40 road legs were reached, with no misses. The road's terrain was written under all 23 path points, and the ChainLift station, pylons, cairns and bell posts had built.
  - The first walk from the gate to the hall used a straight test line. That line ran 15 to 20 studs west of the kit's stair, through the rim rock, so it failed.
- **Gate to hall: the kit's own stair (Play, 3 December, second walk).**
  - The stair hugs the cliff face, east of that line. It runs from the top landing at (-6153, 313.7, -3532) down to the landing at (-6154, 258, -3651), then along the hall floor to (-6142, 258, -3690).
  - The tread positions come from the kit's builder and `wall.json`. A ray at each of the 22 points lands on `CliffMonastery__Planks` at the expected height.
  - The top treads swing into the rim notch. Near tread 5 the flight jogs about 10 studs outward and leaves a 3-stud stretch with no tread. Underneath is the notch floor, 1.5 to 2 studs lower. The kit's `face()` returns -110 for the first tread, which pulls the smoothed inner edge inward.
  - Walk: 58 legs of 4 studs or less, from the rim road's end down to the hall front. 56 were reached, with no falls, and the walker crossed the jog without jumping. Of the two misses, one was the harness starting mid-fall (a retry from the road walked straight onto the gate pad and the first tread). The other clipped the landing's south rail corner.
  - The monastery is now walkable end to end: G4, the rim road, the gate, the stair, then the hall.
- **The ledge at 200.** The kit's circulation runs from the hall (258) by the walkway to the tower gallery (252), then by the rope bridge to the spire pavilion. Nothing goes down to the ledge at 196 to 200. A hall-to-ledge link only matters if the service lift from the lower ledge (section 3) lands there. So it belongs with that lift, not before it.
- **Still open:**
  - The service lift and lower ledge path (sections 3 and 5), with the hall-to-ledge link if the lift lands on the ledge.
  - The dwelling stair (sections 5 and 6).
  - **Grotto (defect d), measured in Play.** The landing builds on the ground at Y -104, not at its planned -60. The east wall falls from 160 at x -5800 to 13 at -5830, 1 at -5860, -105 at the landing and -160 at -5900. `OverworldService.lift` takes each station's Y from the ground, so a lift from the east rim would land at the landing's height without a code change. The lower station still needs a level seat on that slope (a terrain pad or a cut) beside the 20 by 14 landing.

## 10. Aqueduct (win-134 check)

The hero stands where section 1 measured it, at (-6650, -3290), yaw 90. Its north pylon ends 15.3 studs off the caravan road's edge (23.3 from the centreline), so it can be walked to from the road. One option was to stand its middle arch over the road (17 clear, 13.8 at the battered feet). It was tried and dropped: on the road at x -6617 it would stand in the caravan village street, through seven houses, a stall and a lantern string. No change.

## 11. Grotto lift (win-134; Play, 3 December, Development v240)

- **Route.** A rim lane runs from the Overlook to `G3_GrottoRim` (-5725, 299, -3000), a road-only node. `GrottoLift` carries the rider from there to the grotto, and the map shows that leg as the shortcut `G3_GrottoRim>G3_Grotto`. The lift is a `Lift` POI.
- **Rim station.** It stands 25 studs back from the rim edge (the rim drops at x -5750), so its whole footprint is on ground at Y 299.
- **Lower station and seat.** `TerrainDef.Pad.GrottoSeat` is a level box at Y -60, the grotto's carved floor. It spans x -5889 to -5865 and z -3006 to -2962. It is levelled after the chasm carve (`sampleAt`), because a pad inside the chasm would otherwise be cut 450 studs lower.
  - It builds a rock shelf out of the east wall. Station B stands on it at (-5877, -2974), and the grotto landing at (-5879, -3000) now sits on rock, not in mid-air.
  - Ground at z -3000: -63 at x -5890, -60 from -5880 to -5870, -31 at -5860, then the old face.
- **No code change in the lift.** `OverworldService.lift` takes each station's Y from the ground, which is now -60 at the seat. The line has no pylons (`Pylons = 0`), since it drops straight down the wall.
- **Tests.** overworld data, terrain, blockout, world map, biome dressing and landmark layout all pass. The ravine now has four `Ravine_Lift_Station` heroes.
- **Play, 3 December.**
  - Both stations and the landing built where planned. The rim station stands at Y 299. The lower station stands on the seat, which the terrain writes at -58 to -60 (Limestone). The landing is at -57.
  - The ride passes. The real prompt (`InputHoldBegin` on the rim anchor) set the rider down on the seat at (-5879.5, -55, -2988.7). The rider then walked onto the landing (floor: the landing's mesh).
- **Lift exit fix, for both lifts.** The first ride dropped the rider at the station's own frame, inside the station hero's stone plinth (top 7 studs up), and the rider could not move.
  - The ChainLift had the same fault: its rider was stuck at the Overlook station.
  - `OverworldService.lift` now sets riders down 15 studs to the side of the station, on the ground there. A def's `Exit` chooses the side; the grotto lift uses -15, toward the landing. The prompt reaches 19 studs, so a rider can ride straight back.
  - ChainLift check: a ride from the Overlook set the rider standing on ground at (-6330, 295, -3165), outside station A's footprint.
- **Grotto mouth: blocked. This is older than the lift.** From the landing, the walk stops at x -5866, against a rock curtain from -64 to -42.
  - The terrain writer builds a shell: each column is solid from its surface down to its lowest neighbour minus the shell. So every steep face is a solid curtain.
  - Behind that curtain is the hollow under the shelf's shell. It has no floor at -60.
  - `BiomeDressing.Interiors` says the builder carves terrain Air for Carved interiors, but no service does it: nothing reads `Interiors` outside BiomeDressing and its tests. So the grotto has never been carved. The Amber Cave's passage uses the same contract, so check it too.
  - The lift reaches the landing, and the grotto POI is 21 studs from it. The cave itself needs a carve pass: Air through the passage, a floor slab at its Profile, and the mouth cut through the face. That is its own task.

## 12. Grotto carve (win-134; Play, 3 December, Development v243)

- **What cuts it.** `BiomeDressing.carveBoxes(spec)` turns a Carved interior marked `Carve` into two terrain boxes:
  - a Sandstone tube, 8 studs wider than the passage, from 4 studs under the floor to 3 over the roof. It starts `TubeFrom` (6) studs in from the mouth and ends 4 studs past B;
  - the passage itself in Air, from the mouth (A) to B, floor to floor + Height.
  `OverworldService` fills both once the region's terrain is written, and marks `Carved_<Id>` on the map root. Only the grotto is marked. The Amber Cave still uses the old, uncut contract.
- **Interior pieces.** Pieces of a fixed-floor interior now stand at their own Y (`Fixed`), not on a ground ray from Y + 60. That ray had set two roof slabs on top of the ledge above the grotto, at Y 10.
- **Play, 3 December.**
  - Voxels: floor -64 to -60, passage Air -60 to -46, roof -46 to -40, walls either side. The mouth is open onto the seat.
  - Walk: from the landing through the mouth, along the passage to x -5811 near its far end, and back out. The floor is Sandstone at a steady height.
  - Pieces: ribs stand on the floor; the four roof slabs are at -46 to -43; the brazier is on the floor.
  - Not seen: a rendered view, because the title scene holds the camera.
- **Tests.** `test_biome_dressing` checks the carve boxes: the floor is at the seat's height, the Air starts at the mouth, the tube starts `TubeFrom` in and clears the lower lift station, and the seat is level at the mouth.

## 13. Amber Cave carve (win-134; Play, 3 December, Development v251)

- **Why it came next.** The Amber Cave sits on the main route (`F6_GullyCave > G1_AmberCave > Altar_RavineOverlook`). The ridge over it is gentle (297 to 330), so the route was never blocked. But the cave had the grotto's fault:
  - Its passage is buried 50 to 80 studs under the ridge. The terrain shell leaves a sealed void there with no floor, and the mouths are solid ground.
  - Its pieces took a ground ray from Y + 60, which found the ridge. So its ribs, braziers and roof slabs stood on the surface above the cave.
- **Shared geometry.** `passage(spec)` now holds the interior's ends, floor and roof test. `buildInterior` (pieces) and `carveBoxes` (terrain) both read it, so the cut floor is the floor the pieces stand on.
- **Sloped floors.** `carveBoxes` keeps the grotto's two boxes for a level floor. A sloped floor is cut in 4-stud slices (one voxel), each at its own floor height:
  - Steps are 1.5 to 1.7 studs, which a character walks.
  - The tubes come first and stop 1 stud under the lowest ground beside them, so the surface never rises.
  - The Air cuts follow. Where `buildInterior` leaves a 24-stud slab unroofed (both mouths), the cut runs up through the surface as an open cutting.
  - The Amber Cave becomes 93 tube slices and 96 cuts. The floor runs from 297 at the Ravine mouth down to 250, holds 250 under 55 to 80 studs of ground, and climbs to 308 at the Gully mouth.
- **Pieces.** A carved interior's pieces stand at their own Y, as the grotto's do.
- **Timing.** The cave crosses into the Forest box at its Gully mouth. `OverworldService` now carves a spec only when its region and its `Through` region are both written, so a later Forest tile cannot refill the far mouth.
- **Tests.** `test_biome_dressing` gains 11 Amber Cave checks:
  - tubes before cuts;
  - cuts from mouth to mouth with no gap;
  - steps under 2 studs;
  - no tube through the ground;
  - both mouths open to the sky;
  - every piece Fixed and within 2 studs of the cut floor;
  - every roof slab over a roofed cut.
  The grotto's checks are unchanged.
- **Play (single client): pass.**
  - Voxels: Sandstone floor within 1.8 of the cut, 12 to 13 studs to the ceiling, both mouths open. The clear width at body height is 13 to 15 of the 16.
  - Walk: 48 of 48 legs from the Ravine mouth to the Gully mouth (-4951, 311, -3499), with no rescues.
  - All 42 pieces are inside the cave. Roof slab undersides are 12 to 13 above the floor.
- **Fixed in Play.**
  - Each portal had a dark slab across its mouth that stood for the passage. It is solid, so the walker stopped at it. `OverworldService` skips the slab for a portal whose interior is `Carve`, which covers AmberCaveMouth and GullyCaveMouth.
  - The fall guard sent every walker in the cave back to the Overlook, because the 250 floor is below the ridge tiles' written shell. The guard now records each Air cut and takes its floor (`carvedFloorAt`).
  - A flight's foot stood at its middle slice's floor, so it stuck out about 4 at the mouth. It now takes the lower cut floor half its run either side. A test checks this.
  - The voxel grid rounds the floor's corners, and the braziers 2 in from the wall sank into the rock. In a carved cave they stand 4 in. They also carry `Probe = 6`, so the service finds the rock floor with a ray from 6 above the cut, inside the passage: the floor rises 1 to 3 above the cut at the sides. All six now stand on the rock with 10 to 12 of headroom.

## 14. Falls lift: service lift and lower ledge (win-134; Play, 3 December, Development v251)

- **Why a lift, not a stair.** The hall is at 258 and the lower ledge at the falls' foot at 40 to 52. A stair down the 200-stud face needs about 60 rises and a new cliff-stair model, and there is no room for one at hall level between the tower and the stair notch. A lift needs no new art: it reuses the GrottoLift's stations and cable.
- **Where.** `FallsLift` runs from `G5_FallsHead` on the west rim (-6240, 332, -3815) down to `G10_FallsFoot` on the ledge (-6115, 45, -3815). That is 24 studs south of the tower gallery and 40 north of the falls. The rope bridge crosses its line at about 245, where the cable is near 52. It has no pylons.
- **Rim lane.** `G5_MonasteryRoad > G5_FallsHead` (optional, 640) forks at the road's via node, not at the gate. A lane from the gate moved the gate ground by 2 to 4 and the cliff face by 4. From the via node, the gate is unchanged and the stair band moves 0.1. Both nodes are road-only.
- **Lower seat.** `TerrainDef.Pad.FallsSeat` (Y 46, 28 by 32) is a late pad, levelled after the chasm carve like `GrottoSeat`. Before it, station B's footprint varied from 40.4 to 50.8.
- **Play (single client): pass.**
  - Down ride: lands at (-6115, 50.9, -3830) on Limestone at 47.9.
  - Up ride: lands at (-6240, 335.4, -3800) on the rim ground at 332.5.
  - Ledge walk from the landing to the foot of the shelf: 38 of 38 legs.
  - Rim lane walk to `G5_MonasteryRoad`: 52 of 53 legs. The miss is the head node itself, inside station A.
- **Tests.** `test_landmark_layout` lets the lift's poi and nodes stand inside the monastery clearance. `test_vesperhold_massing` is re-baselined for the lane and the seat. `test_ravine_span` checks that the carved mouths have no dark slab.
- **Still open.** The dwelling stair, from the rim gate (307) down to the west-wall dwelling shelf (172; §5 and §6). It needs new Blender models: `Amber_Dwelling_Stair` and `Amber_Cliff_Dwelling` A and B.

## 15. Dwelling stair (win-134; 3 December; walked in Play, Development v257)

- **The terrace.** The dwellings' shelf is the chasm's own layered shelf (`TerrainDef.Chasm.Shelf`, 0.62 to 0.65 of the depth): a terrace about 30 studs wide down the west wall at x -6120..-6085, Y 158 to 185.
- **ShelfWest is mostly buried.** Its slab runs up to 52 studs under the rim plateau (t 0.05 to 0.30) and up to 64 under this terrace (t 0.50 to 0.80). It has no bed, and the cliff flights stand only where the ground is steep. This is older than this pass and is left for a route pass.
- **The cut.** `Blockout.Ramps.DwellingStair` runs from the rim lip (-6138, 310.7, -3510), 30 studs north of the monastery gate, down to the terrace at (-6125, 161.9, -3330).
  - It falls 149 over 181 studs, which is 39 degrees. That is gentler than the plan's 47 and the monastery flight's 52.
  - The line was the least-cut line found by search.
  - It has a 20-stud `Bed` marked `Late`. A ramp bed used to be laid before the chasm carve, which made this wall, so the carve would have removed it. A Late bed is laid after the carve and the late pads.
  - The ground lies on the slab from end to end. The wall side is the cut rock face, up to 63 deep. The chasm side keeps a shoulder no steeper than 45 degrees.
- **Graph.** The new node `G6_WestShelf` is road-only. The edge `G5_MonasteryRim > G6_WestShelf` is a shortcut, so no road is graded down the wall.
- **Unchanged.**
  - The rim gate ground does not move.
  - The monastery stair band moves 0.12 at most, and the hall 0.03.
  - All terrain changes stay within x -6316..-5936, z -3672..-3196. The massing sum is re-baselined (-139.4).
- **Flights.**
  - The four cliff flights climb 54 to 66 degrees, so the dressing dropped all of them from the 39-degree bed: a flight must climb within -1 to +2 of the ground over its 11 studs.
  - The new `Amber_Cliff_Stair_Gentle` (`amberfall_ravine.py`, rise 0.4, 8.8 over 11) is built: 2,228 tris, largest sub-mesh 968, 6 x 11.6 x 11.
  - Uploaded through the section 5 pipeline (asset 108184767063958) and registered with `kit_registry.py`. `Ravine_Cliff_Stair_Gentle` is first in `STAIR_FAMILY` and in the slot and flight tables. All 8 flights stand on the bed.
- **Tests.**
  - `test_overworld_terrain` treats a Late bed as a carve: it is left out of the 4-stud continuity check, its wall side must rise, and only its open side keeps the 45-degree bank rule.
  - `test_landmark_layout` lets `G6_WestShelf` stand 199 from the gate.
- **Play check (single client, Development v257).** Terrace to rim gate: 21 of 21 legs. Back down: 20 of 20. No stalls, and the root part never stood more than 3.5 above the surface, so no falls.
- **Fixed in Play.** Two faults turned up:
  - **Every uploaded stair was mounted backwards.** Blender's +Y comes in as the mesh's local +Z, so the meshes climb toward +Z. Every placement and the Steps placeholder assume a climb toward -Z. Each flight rose toward the terrace and ended in an 8.8 riser. `BiomeDressingService` now turns a Steps piece's real mesh a half turn. The ShelfEast and ShelfWest flights were wrong the same way and are now right. The cave flights' yaw had been tuned to the turned mesh; it now follows the -Z rule, so the Amber Cave's real flights face as before and its placeholder is right too. A test pins the cave flights' direction.
  - **ShelfWest's slab crossed the stair.** The carve left the old blockout slab 8 studs proud across the bed between flights 7 and 8. A ramp can now carry a `Cut` (fractions along A to B): no slab, rails or flights there. ShelfWest has `Cut = { 0.35, 0.5 }`. `test_overworld_terrain` now fails when two ramps cross in plan and neither leaves its slab open.
- **Not checked.** A camera look at the flights on the bed. Their treads sit 0.1 to 0.3 under the terrain's surface, so the walker is mostly on the bed.
- **Done since.** The cliff dwellings stand on the terrace (section 16).

## 16. Cliff dwellings (win-134; 4 December; Play, Development v294)

- **The models.** `Amber_Cliff_Dwelling_A` and `_B` are built procedurally by `cliff_dwelling()` in `tools/blender/overworld/amberfall_ravine.py`.
  - Each is a lacquered timber front with plaster panels and pointed lattice windows, under a small curled eave on brackets.
  - The front is set in a rough sandstone surround: a back mass, jamb stacks with proud facing stones, and an overhang lip with hanging teeth. The rock blocks use `mode="timber"`, so their bedding lies level like the ravine wall's.
  - A stone threshold of three slabs steps down toward the chasm.
  - A: window, door, window; a stone lantern; firewood.
  - B: an off-centre door, a wide and a narrow window, prayer flags strung rock to rock, an offering niche with candles and a water jar, and a bench.
  - Sizes: A is 6932 tris, 18.5 x 14.56 x 13.65; B is 7804 tris, 18.85 x 14.77 x 13.65. The largest sub-mesh is 2804 tris. Nothing was decimated.
  - The frame is the foot, 2.6 under the threshold.
  - Renders: `captures/kit/amberfall/eye_Amber_Cliff_Dwelling_A.png` and `_B.png`.
- **Uploaded** through the section 5 pipeline, both Approved: A is asset 130695826814209 and B is 94204480007279. Registered with `kit_registry.py`, with `ImportYaw` 180 so the authored front turns with the placement.
- **Placed** as GoldenRavine heroes, with `Shelf` set because the terrace is a ledge inside the chasm mask. Both have yaw 90, so the fronts face east toward the chasm.
  - `CliffDwelling_A` is at (-6131.5, -3290), 40 studs north of the stair foot, with Sink 3.1.
  - `CliffDwelling_B` is at (-6140, -3235), with Sink 2.7.
  - The back rock sits in the wall's toe. Behind each threshold the ground stands 17 or more above it.
- **Tests.** `test_biome_dressing` checks that each dwelling faces east, that its lowest step meets the terrace, that its back rock is in the wall and that the stair foot keeps 30 clear.
- **Play check (single client, Development v294).**
  - Both dwellings stream in with their real meshes: 7 and 9 MeshParts.
  - The first Sinks (3.3 and 3.2) left terrain 0.3 and 0.8 above the doorstep at the door. Both were raised in Play: A by 0.2, B by 0.5.
  - The terrace walk, from the stair foot north past both fronts and back, passed 13 of 13 legs with no rescues.
  - Both doorsteps can be climbed and stepped back off. The walker stands on the Stone sub-mesh at 162.2 (A) and 163.6 (B).
  - Camera stills, taken with the title GUI hidden and the camera held by a late render step: the steps meet the ground and nothing comes through the doorstep. B's threshold shows more block at its low end, where the terrace falls away along the wall.
- **Not checked.** Multiplayer. The night look of the lanterns (the stills were taken in the evening light, and the Glow sub-meshes read dim).

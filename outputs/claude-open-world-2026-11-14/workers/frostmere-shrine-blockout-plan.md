# Frostmere Frozen Waterfall Shrine: layout blockout for approval

> **Superseded by the creator, 4 Dec 2026.** The creator said the shrine and waterfall "do not look colossal and grand enough" and approved the colossal redesign ("Yes, build it"): `tools/blender/landmarks/frostmere_colossal_massing.py`, stills in `captures/frostmere-colossal/`. This page is kept for its measurements and reveals only.
>
> **Orchestrator decisions (creator may overrule):**
> - Baize's court is 220 x 220 with a 6-stud architecture margin. The court is entered from the west (`Arena.Entrance = "-X"`).
> - Ownership: win-134 owns the basin art, the terrain, and the `ReservedArenas.VenerableBaize` site and slab. The Titan session owns the spawn, rules, perch pillars and BossBodies. The expansion loop owns `ArenaLightPlan` (above 200 x 200, declare `FillSpacing`).
>
> **Terrain built (commit 089cf8d, `Overworld.TerrainDef.Frostmere`):**
> - A cirque round (-2010, -4720), open to the west: the floor at 373, rising about 150 to a crest at r 420, higher on the north shoulder.
> - Pads at 373: the court (-1990, -4720, 126 x 116), the tower foot (-1834, 40 x 70) and the forecourt (-2178, 62 x 70).
> - The gate terrace at 410 (-2600, -4690).
> - A 40-wide processional way bed from (-2556, 410) down to (-2234, 373).
> - The written surface is 375. The planned arena is centre (-2000, 378, -4720), slab top 376, the tower face at x -1884.
>
> **Hero tower:** `Frost_OssuaryBellTower`, 340 tall, from `tools/blender/landmarks/frost_ossuary_tower.py`.

This blockout is built only while Play is running, from `tools/blockout/frostmere_shrine_blockout.server.luau`. Paste the file into a Server `execute_luau` during Play. Nothing is saved to the place, and no meshes or terrain are locked until the creator approves the layout.

The captures are in `captures/blockout/`. Each shot is listed below with the file it was saved as.

## Site

- **Face centre:** (-2000, -4720), looking 26° south of west. That direction sits between the far-road glimpse and the mid-climb, so both see the face front-on.
- **Earlier sites rejected:**
  - (-2380, -5330) and (-2150, -5100) both put the cliff on Vesperhold's skyline from the road.
  - A due-west face showed the far road an edge-on stack of beds.
- **Override:** workspace attributes `ShrineFace` (Vector3) and `ShrineFaceYaw` (degrees) move the site without editing the file.

## Measured in Play

| Element | Target | Blockout |
|---|---|---|
| Cliff and icefall above the cliff foot | 300–500 | 346 (foot 391, skyline 737) |
| Belfry silhouette above the platform | 140–220 | 181 (bell chamber +124 to +154, finial +181) |
| Lower terrace | 120–180 | 160 × 150 |
| First glimpse distance on the road | 700–1,200 | 1,137 (dry road point at -2571, -3737) |
| Player scale | doors, rails, treads | 45 risers of 1.0 in 3 flights of 15, 2.4 treads, 12-stud landings, 3.2 balustrades, 5.5-stud avatars at the gate, stair foot, threshold, belfry arch and grotto |

## The three reveals

1. **Far road, 1,137 studs** (`frostmere_shrine_1_far_road_day.jpg`; night version `1b_far_road_night`): the face and icefall read front-on. Vesperhold's spires sit about 35° to the left, as a separate skyline.
2. **Mid climb, 654 studs** (`2_mid_climb_hidden.jpg`): a 70 × 150 × 120 rock shoulder beside the road hides the shrine completely. In the final build this becomes a sculpted outcrop.
3. **Lower terrace** (`3_lower_terrace_full_height.jpg`): the full height is visible. The icefall branches over the front shoulder and around the arch and side wall, and the bell shows in a clear gap.

Further shots:
- `4_stair_foot.jpg`: the stair framed through the processional gate.
- `5_sanctuary_threshold.jpg`: the walkable pavilion porch with the altar.
- `6_side.jpg`: the tower held between the shoulders.
- `7_overhead.jpg`: a Play overhead, which fog washes out.
- `0_overhead_route_plan.png`: the overhead route plan, drawn from the same numbers.

## Layout pieces (local frame: x along the face, z out from the face)

- **Cliff:**
  - 8 beds of 47 studs, alternating setbacks, with snow ledges on the even beds.
  - A notched crown and an upper ravine of 6 steps feeding the fall.
  - An overhang 205 studs above the platform.
  - Shoulders at ±290–362 studs, stepping down toward the front.
  - A 620-stud rear mass and 26 talus blocks.
- **Ice:**
  - One source and trunk, a spill over the overhang, and two branches: A over the front shoulder and eave, B over the wall and pier.
  - A bank at the base, 14 veils, and 40 icicles, mostly short with every seventh a long spear.
  - Nothing within 22 studs of the bell axis.
- **Belfry:**
  - Deep arched base with load-bearing piers and buttresses.
  - Open chamber on four piers, with a yoke and bell.
  - Three roof tiers with snow caps, and a broken eave on the strike side.
- **Pavilion:** oxblood columns, back and side walls, gold altar, a sagging roof bay where the fall struck, lanterns and banners.
- **Approach:**
  - 3 flights of 15 steps with lantern landings.
  - A 160 × 150 terrace on retaining walls.
  - A processional gate standing and an outer gate fallen.
  - 8 frost-buried lanterns with drifts, and 4 torn banners.
- **Side route:** a ledge passage of 10 steps down to a grotto shrine at x -210. This is the return shortcut.

## Problems the blockout shows

- **Cliff shape:** the beds read as a stepped ziggurat from the far road. The real cliff needs irregular strata, gullies and a broken skyline, built in Blender as sculpted pieces under 18k tris each.
- **Sanctuary light:** the sanctuary is very dark under the overhang. It needs amber lantern pockets and a cool light bounce off the ice.
- **Platform height:** the cliff foot (391) is 12 studs above the platform (379). The terrain must be cut to seat the podium.
- **Road connection:** the terrace is about 320 studs from the main road. A spur is needed; it is dashed on the plan.
- **Snow:** large star-shaped snowflakes are visible in shot 3. A worker is changing them to fine, low, directional drift (backlog item 2).

## Terrain proposal (after approval; Overworld.luau, Claude only)

- **Shrine pad:** flatten the terrace to 334 and the platform to 379, carved into the slope with a 40-stud blend. Add a spur road node from the terrace gate to the Bamboo>S1 road near (-2690, -4640).
- **Ravine terrain:** raise the terrain behind the face into the ravine, so the cliff meshes sit on rock rather than floating above it.
- **Melt stream:** a small stream from the icefall's base runs west to join the Headwater river. The source of the river stays at S1.

## Not checked yet

- Dusk is done only for the far road (`1c`) and the lower terrace (`3b`). At dusk the ice is the brightest element and the silhouette stays clear of Vesperhold. The other cameras have no dusk shot yet.
- The lower graphics quality setting.
- Walking the site both ways: collision, streaming, discovery and respawn.
- The two-client check.

These come after the layout is approved and the pad exists.

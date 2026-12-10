# Map greybox audit, 9 December 2026

The creator asked for a greybox pass before more art goes in: check silhouettes, check that sizes make sense against each other and the player, check spacing for large empty areas, and time the travel between zones. This audit measures the world as it is authored today. It changes nothing in the world; the fix list at the end is for the creator to decide.

Sources: `Overworld.luau` (regions, altars, the route graph, landmarks, POIs, caches, lore, minibosses, encounters, rings, reserved arenas), `LandmarkLayout.luau` (the four kit landmarks), `BiomeDressing.plan` for the four dressed biomes, `SliceDressing.build` for the Bellwood slice, `VesperholdLayout.Tiers`, the asset manifests for kit heights, and `Overworld.heightAt` on a 25-stud grid. The dump is `tools/map_audit_dump.luau`; the analysis is `tools/map_audit.py`; the greybox render is `tools/blender/map_greybox.py`. Raw tables are in `captures/map-audit/`.

Speeds are from `CombatSettings.Movement`: walk 22.4 studs/s, sprint 33.6 studs/s, with weapon and armour multipliers at 1. Leg lengths are the route graph's planned path lengths (`Overworld.Edges`), which include each road's bends.

## What the numbers miss

- The forest outside the Gateway Glade to Bell Terrace slice has no dressing data in these modules, so forest cells further out count only their POIs, fights and landmarks.
- Vesperhold is modelled from its four tiers and the road viaduct. The west and east keeps and the crag outposts are left out.
- A cell counts as "on a route" when its centre is within 250 studs of a route-graph edge. Edges are drawn as straight lines, so a road with a wide bend can pass a cell that is not counted.
- Interiors, caves and the Underhall are counted where they sit on the map, not by their own space.

## 1. Inventory

Full table: `captures/map-audit/inventory.csv`, 600 rows:
- 53 route nodes, 7 landmarks, 4 kit landmarks and 5 boss arenas
- 27 POIs, 9 lore spots, 4 minibosses (the Bell Warden and three camp captains), and 2 rings
- 35 fight groups
- 454 large props (set pieces, interiors, landmark props, and anything 40 studs tall or 60 wide)

Each row has X, Y, Z, footprint and height.

| Zone | Box (studs) | Altars | Major points* | Fight groups |
|---|---|---|---|---|
| The Bellwood (Forest) | 3600 x 3400 | 4 | Bellwood face, Broken Bell Tower, Twins court, Titan hall, Hermit Hut, rope bridge, graves | 10 |
| Amberfall Ravine | 2400 x 3400 | 1 | Cliff Monastery, broken bridge, crossing, three lifts, observatory (Wu) | 5 |
| The Saltreach | 2400 x 3400 | 1 | Salt Palace, Gate Statue, kiln works, canyon tomb, dune ruin, cistern | 7 + 2 camps |
| Frostmere Heads | 4000 x 5000 | 2 | Vesperhold, Ossuary court (Baize), frozen lake, watch beacon, White Pass | 7 |
| The Ashen Stair | 4400 x 5000 | 2 | Thousand Steps, Summit Temple, galleries, Storm Crown (Wyrm), deserter post | 6 + 1 camp |

*Gold dots on the density map. Kit and landmark sizes against the 5-stud player:

| Thing | Footprint | Height | Player heights |
|---|---|---|---|
| Amberfall Cliff Monastery | 337 x 221 | 448 (falls foot to roof) | 90 |
| Frostmere Ossuary bell tower | 175 x 212 | 343 | 69 |
| Vesperhold citadel (tiers) | 330 x 680 | 330 above the gate, bastions 150 below | 66 |
| Amberfall broken bridge | 585 span | 127 above the deck, piers 300 down | 25 |
| Salt Palace | 292 x 127 | 234 | 47 |
| Summit Temple (final goal) | 92 x 100, pagoda 60 x 60 | 160 | 32 |
| Gate Statue (Saltreach) | 74 x 30 | 140 | 28 |
| Thousand Steps | 70 x 70 | 120 | 24 |
| Watch Beacon | 28 x 28 | 100 | 20 |
| Bellwood giant face | 127 x 142 | 90 | 18 |
| Broken Bell Tower | 16 x 16 | 90 | 18 |
| Boss floors | Titan 180, Baize 220, Wu 240, Twins 240 x 280, Wyrm 440 | | |

## 2. Travel times

The full tour without fast travel (`Overworld.LongRoute`, 17 legs) is **16,110 studs: 12.0 minutes at a walk, 8.0 minutes at a sprint**, before fights. The plan's 15 to 25 minutes of play leaves 7 to 17 minutes for fights, finds and detours.

Hub to hub by the shortest unlocked roads (`zones.csv`):

| From | To | Studs | Walk | Sprint |
|---|---|---|---|---|
| Gateway Glade | Ravine Overlook | 6,330 | 4.7 min | 3.1 min |
| Gateway Glade | Snow Refuge | 6,150 | 4.6 | 3.1 |
| Ravine Overlook | Basin Cistern | 3,150 | 2.3 | 1.6 |
| Ravine Overlook | Mountain Refuge | 6,000 | 4.5 | 3.0 |
| Basin Cistern | Mountain Refuge | 4,600 | 3.4 | 2.3 |
| Snow Refuge | Mountain Refuge | 5,100 | 3.8 | 2.5 |
| Mountain Refuge | Ash Colosseum gate | 1,830 | 1.4 | 0.9 |
| Gateway Glade | Ash Colosseum gate | 13,080 | 9.7 | 6.5 |

Legs (`legs.csv`). "Empty run" is the longest stretch of a leg with no point of interest within 150 studs of its line. That stretch counts every altar, POI, landmark, arena, lore spot, cache, camp, set piece and landmark prop, but not fights.

| Leg | Kind | Studs | Sprint | Empty run (sprint) | Fights | Flag |
|---|---|---|---|---|---|---|
| Snow Refuge > White Pass | main | 2,400 | 71 s | 70 s | 2 | long and empty |
| Gateway Glade > River Ravine | alternate | 2,000 | 60 s | 60 s | 0 | nothing on it |
| Basin Cistern > Dune Ruin | optional | 2,100 | 63 s | 58 s | 0 | nothing on it |
| North Rim > Pass Foot | optional | 2,000 | 60 s | 57 s | 0 | nothing on it |
| Watchpost > White Pass | alternate | 2,400 | 71 s | 47 s | 0 | nothing on it |
| Headwater Gorge > Watchpost | alternate | 2,700 | 80 s | 47 s | 2 | long and empty |
| Lake Margin > Headwater Gorge | shortcut | 1,800 | 54 s | 45 s | 0 | nothing on it |
| Headwater Gorge > Snow Refuge | main | 1,550 | 46 s | 43 s | 3 | near the line |
| Ravine Far Side > Caravan Descent | main | 1,500 | 45 s | 41 s | 4 | near the line |
| Kiln Works > Pass Foot | main | 1,450 | 43 s | 39 s | 1 | near the line |
| Colosseum Antechamber > gate | main | 180 | 5 s | | 0 | trivially short (a threshold; fine) |

Amberfall Ravine is the model to copy: its main legs are 360 to 500 studs (11 to 15 s) with a sight at each end and the crossing in between. The White Pass climb is the opposite: the longest main leg in the game and the emptiest.

## 3. Spacing

![Density map](captures/map-audit/density_map.png)

200-stud grid. Of 498 cells on the route network, **314 (63%) are empty**: no POI, landmark, fight, set piece or more than two hero props in the cell. By zone: Ashen Stair 72%, Saltreach 64%, Frostmere 62%, Bellwood 61% (dressing outside the slice is not counted), Amberfall 49%. A road passing one or two empty cells in a row is normal pacing. Long chains of them are the problem. The largest connected empty areas (`empty_cells.csv`):

| # on map | Where | Cells | Span | Note |
|---|---|---|---|---|
| 1 | Saltreach to Ashen Stair foothills (Kiln Works, Pass Foot, North Rim road, canyon) | 79 | 3,200 x 3,800 | the biggest gap; three roads cross it with one deserter camp |
| 2 | Bellwood centre and Frostmere's south (River Ravine road, Bamboo Shrine to the Gorge) | 44 | 1,800 x 3,400 | partly the missing forest data |
| 3 | Storm Trail glen to the crown stair | 28 | 1,200 x 1,600 | the Wyrm's approach has no build-up |
| 4 | Frostmere: lake shortcut and the Refuge's west | 28 | 1,400 x 1,600 | |
| 5 | Watchpost to White Pass | 21 | 2,000 x 800 | |
| 6 | Amberfall to the observatory (Wu) road | 18 | 1,400 x 1,400 | |
| 7 | Dune Ruin road | 18 | 1,200 x 1,400 | |

## 4. Greybox and silhouettes

Rendered 11:36, 9 Dec (heavy.lock MG1, `tools/blender/map_greybox.py`, Blender 5.3 Workbench, 12 s). The scene has 5,075 grey blocks at true size:
- terrain from `heightAt` on a 25-stud grid
- 26 landmark masses
- the 5 boss floors (purple)
- every dressing placement as its bounding box: 5,004 props
- altar discs, POI pins, and a red 2 x 5 stud player

The vantages use the Roblox follow camera: 70° vertical field of view, 14 studs behind the player and 4 above the head.

Blocks overstate trees and shrubs, which are bounding boxes and not crowns, so near forest views look more walled-in than the game. Vesperhold's west and east keeps are not modelled, so two of its pinnacle props float.

![Top-down](captures/map-greybox/greybox_topdown.jpg)

**Top-down.** The dressing sits in tight pockets around the altars, and the ground between them is bare terrain. This is the density map's red areas seen as ground. The Ashen Stair's middle and Frostmere's west half are the largest bare stretches. The Ravine and the Bellwood's southeast corner are the only areas where dressing carries between stops.

| Vantage | Distance to target | What reads | Verdict |
|---|---|---|---|
| ![](captures/map-greybox/vantage1_glade_to_bellterrace.jpg) Gateway Glade to Bell Terrace | 968 | Close cover and one gold landmark through the gap | Reads as a framed reveal. Tree boxes overstate the wall; check in Studio. |
| ![](captures/map-greybox/vantage2_bambooshrine_to_frostmere.jpg) Bamboo Shrine to Frostmere | 1,213 | A ridge and peak hide the Ossuary court; only a sliver of the tower top shows | The 343-stud tower does not read from the shrine. The arch-axis reveal from the Gate Terrace (7.1) is where it must land; add that vantage to the next Studio slot. |
| ![](captures/map-greybox/vantage3_overlook_across_ravine.jpg) Ravine Overlook across the chasm | 838 | Far rim cliffs and a line of small blocks; the near market blocks frame the view | The far side has no single silhouette. The Cliff Monastery is 28° right of this line, 800 studs away, and is hidden behind the near market blocks. |
| ![](captures/map-greybox/vantage4_snowrefuge_to_vesperhold.jpg) Snow Refuge to Vesperhold | 701 | The citadel fills a third of the frame above the refuge buildings | The strongest landmark read in the game. Scale against the player is right for a citadel. |
| ![](captures/map-greybox/vantage5_mountainrefuge_to_summit.jpg) Mountain Refuge to the Summit Temple | 1,654 | The Thousand Steps and the Summit Temple sit small on the skyline, with the stair line leading to them | Reads as the goal but small, about 40 px in a 619 px frame. This supports fix C1. The player block is hidden behind a refuge prop in this shot. |

### Studio check: the Gate Terrace arch axis (ARCH, 9 Dec 11:42 to 11:46)

![Arch axis to the Ossuary tower](captures/map-greybox/studio_arch_axis_to_ossuary_tower.jpg)

This is the Development place in Play memory, at dusk (17:33), with nothing saved. The camera is at player height (412 ground, eye 421) on the arch axis 72 studs west of the arch, looking east toward the Ossuary bell tower 856 studs away.

The arch frames the tower: the 343-stud tower sits inside the passage, with the great bell visible at its top. This is the reveal the Bamboo Shrine shot (vantage 2) lacks. It confirms the 7.1 design, so the tower does not need to be taller or moved.

The dark mass across the lower half is almost certainly the player character, close to the lens. The scripted camera sat 14 studs behind the root, and a raycast along the view hit the character's head 13.8 studs out. No other part or terrain blocks the view (ground is flat at 412 from x -2660 to -2560).

Not done: the Studio viewport froze after this frame (Studio unfocused), so I took no Bamboo Shrine comparison and no reshot with the character moved out of frame. Both go on the after-the-reset list.

## 5. Ranked fix list (greybox first, for the creator)

Each fix starts as a grey block in Studio or Blender. It is timed again and seen from the vantage before any art is made.

### A. Legs, ranked by how long they run with nothing to find

1. **Snow Refuge > White Pass (main, 71 s sprint, 70 s empty).** Put a mid-leg stop near (-4500, -6650): a ruined pilgrim shelter or a bell cairn with a view down to the frozen lake. Or bend the road 300 studs north past the observatory ribs at (-4200, -7400). Either way the empty run drops under 35 s.
2. **Gateway Glade > River Ravine (alternate, 60 s, nothing on it).** This is the first alternate a new player sees. Put a riverside stop at its middle, near (-2450, -2150): a ford with stepping stones and a mill or shrine. Or shorten the road to the 1,100 to 1,400 range.
3. **Basin Cistern > Dune Ruin (optional, 58 s, nothing on it).** Put a caravan wreck or well at the midpoint, or move the Dune Ruin 600 studs nearer the cistern.
4. **North Rim > Pass Foot (optional, 57 s, nothing on it).** Give the road a destination halfway, or cut it. It crosses the foothills gap (B1).
5. **Watchpost > White Pass and Headwater Gorge > Watchpost (alternates, 47 s each).** One stop on Watchpost > White Pass, near (-4600, -7250).
6. **Lake Margin > Headwater Gorge (shortcut, 45 s).** Let the shortcut run along the shore so the frozen lake is the sight.
7. **Near-line main legs: Gorge > Snow Refuge (43 s), Far Side > Caravan Descent (41 s), Kiln Works > Pass Foot (39 s).** No new build. Check them in the vantage shots first; one sightline to a landmark ahead may be enough.

### B. Empty areas, largest first

1. **Saltreach to Ashen Stair foothills (area 1: 79 cells, 3,200 x 3,800 studs).** Put one landmark-scale structure halfway along Kiln Works > Pass Foot, near (-8400, -4050): a broken toll gate or way-fort, 60 to 80 studs tall, visible from the Kiln Works and from the Pass Foot. Together with A4, that covers the three roads crossing this gap.
2. **Bellwood centre and Frostmere's south (area 2: 44 cells).** Check this after the forest's dressing outside the slice is counted. A2 covers its worst road.
3. **Storm Crown approach (area 3: 28 cells).** Signs of the Wyrm along the 1,100-stud glen: shed scales, scorched rock, a wrecked camp. That builds anticipation before the face climb.
4. **Frostmere lake and the Refuge's west (area 4) and Watchpost to White Pass (area 5).** These are covered by A1, A5 and A6.
5. **Amberfall to the observatory road (area 6) and the Dune Ruin road (area 7).** Area 7 is covered by A3. Area 6 needs one stop on the 1,096-stud observatory road.

### C. Sizes

1. **Summit Temple.** At 160 studs it is smaller than Vesperhold (330), the Ossuary tower (343) and the Cliff Monastery (448). After the vantage shot, decide whether the end goal needs a taller crown or a beacon to own the skyline.

Not flagged: the Amberfall legs and the forest main road (Glade > Bell Terrace > Bamboo Shrine > Cloister, 15 to 35 s empty runs), and the 180-stud antechamber threshold.

## 6. The fixes in greybox (creator, 9 Dec: "Yes, all eight", then "Yes, keep both")

All ten approved fixes now stand in the game as plain grey blocks, with no art. The data is `src/shared/MapGreybox.luau`, built by `src/server/Services/MapGreyboxBuild.luau` once the landmarks stand. `tools/test_map_greybox.luau` checks each fix is:
- beside its leg
- off the road (the toll gate straddles it, with the road clear between its towers)
- on ground flat enough that nothing floats
- clear of altars, nodes, POIs, caches, lore, rings and encounters

None of the fixes is a discovery or a saved id, so any of them can be moved or dropped without touching player data. `MapGreybox.Enabled` turns them all off.

| Item | Fix | Where | Tallest |
|---|---|---|---|
| A1 | Pilgrim shelter and bell cairn | halfway up Snow Refuge > White Pass, north side | 34 |
| A2 | Water mill and ford | the River Ravine road's middle | 24 |
| A3 | Caravan wreck, well and a colonnade pillar | Cistern > Dune Ruin | 26 |
| A4 | Broken toll gate, the road between its towers | Kiln Works > Pass Foot, in the foothills gap | 70 |
| A4 (B1) | Shrine tower, the North Rim road's destination | North Rim > Pass Foot, halfway | 42 |
| A5 | Herdsman's byre | Watchpost > White Pass | 18 |
| A5 | Waymark and woodcutter's lean-to | Headwater Gorge > Watchpost (it sat on the 45 s line) | 29 |
| A6 | Three shore cairns | the lake shortcut | 14 to 21 |
| B3 | Shed scale, scorched outcrop, wrecked camp | the Storm glen | 4 to 12 |
| C1 | Beacon spire on the temple crown | the Summit Temple, to about 280 above its base | 278 |
| B5 | Caravan rest and signal post | Caravan Descent > Observatory Shelf | 32 |
| B2 | Six grove masses (canopy volumes, 44 to 50) | the Bellwood centre's roads | 50 |

A7 (the near-line legs) needs no build: it is a check in the vantages.

The B2 recheck found that the data has no forest dressing outside the Bellwood slice. SliceDressing covers Glade > Bell Terrace only. So the Bellwood centre is bare in the game too, not just in the count.

A6 places cairns along the shortcut but does not move it. Moving it onto the shore is a route change (`Overworld.Nodes`) for after the creator has seen these.

### Numbers, before and after

The audit now measures each leg along its carved road, not along the straight line between its nodes, so "before" here is re-measured the same way. Two of the committed section 2 flags came from the old method:
- Dune Ruin: its 58 s is really 33 s, because the road passes the cistern cave.
- Watchpost > White Pass: 47 s is really 50 s.

Longest run with nothing to find, at a sprint (`captures/map-audit-fixes/legs.csv`, before in `.../before/legs.csv`):

| Leg | Kind | Before | After |
|---|---|---|---|
| Snow Refuge > White Pass | main | 70 s | 35 s |
| Gateway Glade > River Ravine | alternate | 60 s | 31 s |
| North Rim > Pass Foot | optional | 58 s | 29 s |
| Watchpost > White Pass | alternate | 50 s | 35 s |
| Lake Margin > Headwater Gorge | shortcut | 45 s | 14 s |
| Headwater Gorge > Watchpost | alternate | 45 s | 30 s |
| Kiln Works > Pass Foot | main | 40 s | 20 s |
| Bamboo Shrine > Cloister | main | 36 s | 25 s |
| Bamboo Shrine > Gate Terrace | optional | 34 s | 14 s |
| Cistern > Dune Ruin | optional | 33 s | 31 s |
| Storm Trail > Storm Glen | optional | 31 s | 12 s |
| Caravan Descent > Observatory | optional | 31 s | 16 s |
| Bamboo Shrine > Headwater Gorge | main | 30 s | 16 s |

- No leg is flagged now: every road's longest empty run is under 45 s.
- Three main or alternate legs the ten fixes did not touch sat just under the flag at 40 to 44 s. The orchestrator asked for one greybox stop on each, at the middle of its empty run (D1 to D3, same rules and tests as the others):

  | Stop | Leg | Before | After |
  |---|---|---|---|
  | D3 fisher hut: hut, drying rack, upturned boat, marker pole | Headwater Gorge > Snow Refuge (main) | 44 s | 22 s |
  | D2 watch-tower stump with a herder's lean-to, 52 studs from the Ar06 enemy group | Cistern > Canyon (alternate) | 41 s | 21 s |
  | D1 fallen guardian: plinth, toppled body, head, its spear still standing | Far Side > Caravan Descent (main) | 40 s | 20 s |

  The longest empty run on any road is now 36 s (Snow Refuge > Lake Margin, optional). D1 to D3 are in the labelled top-down but not in the Blender renders, which were made before them.
- The only flag left is the 5-stud antechamber step, which was kept on purpose.
- Travel times do not change: no road moved. The long route is still 16,110 studs (8.0 min sprint).

Empty route cells (200-stud grid, `empty_cells.csv`): 314 before, 292 after the ten fixes, 291 with D1 to D3.

| Area | Before | After |
|---|---|---|
| Saltreach to Ashen Stair foothills | 79 cells | 76 cells |
| Bellwood centre | 44 | 15 (the rest near the Cloister road, at -3113, -3567) |
| Storm Crown approach | 28 | below the top seven |
| Frostmere lake and the Refuge's west | 28 | 17 |
| Watchpost to White Pass | 21 | 20 |

**The foothills are still the biggest empty area.** The toll gate and the shrine fixed the two roads across it, but the 3,200 x 3,800 stud area between the roads has nothing in it. Filling it is a new decision for the creator, for example:
- a ruined aqueduct line from the Ravine's north rim toward the Pass Foot
- a herders' village on the shelf at about (-7900, -4700)

Greybox it first like the rest.

![Density after](captures/map-audit-fixes/density_map.png)

### Renders and the in-game check

Workbench renders from the same data, before (fixes off) and after (fixes in cyan): `captures/map-greybox-fixes/before/` and `.../after/`. Side by side:

![Vantages, before left, after right](captures/map-greybox-fixes/before_after_vantages.jpg)

The rows, top to bottom:
1. Refuge road: the shelter mid-frame, and the beacon on the skyline.
2. Kiln road: the toll gate's towers astride the road.
3. Glade road: the mill in the ravine.
4. Storm Trail: the wrecked camp, and the beacon over the temple.
5. Mountain refuge: the beacon on the summit.

![Top-down, labelled: each fix ringed with its leg's before > after seconds, the foothills gap outlined](captures/map-greybox-fixes/after_topdown_labelled.jpg)

At full-map scale the blocks are specks, so the plain pair (`before_after_topdown.jpg`) looks the same on both sides. The labelled sheet above is the one to read.

The blocks were also raised in Studio Play memory: no save and no script change. They were checked against the real terrain with rays, then shot at eye height (`captures/map-greybox-fixes/studio/`).

The check found a fault the data test had missed. The first `place()` stood every block of a fix on the lowest ground under the whole fix. On a slope, 28 short blocks (steps, rubble, low walls, a byre) ended up wholly under the uphill ground.

`place()` now reaches each ground block down to that base, so nothing floats. It also raises the block past the drawn surface over its own highest ground (`MapGreybox.Surface`: terrain draws about 2 above `heightAt`, from 1.5 to 2.7 at 14 points). The test now checks that every ground block shows.

The beacon's base also hung 26 studs over the temple's flat roof (1656.5, with the finial to 1691). Its base now starts at the roof.

After the fix, every block in the game clears the terrain and none floats. The only exception is the tilted shed scale, which lies half sunk in the glen's scree.

From 250 studs along its road, each fix reads as a mass on the skyline or the shelf. From 600 studs, the pilgrim cairn is a thin mark: enough to steer by, not yet a landmark. That is a size question for the art pass.

**For the art pass (orchestrator, 9 Dec):** the beacon reads thin from the roads too, like the cairn at 600 studs. That is fine for a greybox. A marker meant to be read from far away needs mass (a broad crown, a fire cage, a banner), not only height.

## Item 3: the Studio stills and the forest recount (10 Dec, 14:40 to 14:56)

Development place, Play memory, nothing saved. The camera was scripted at player eye height (ground + 9), with the HUD off and the character parked behind the lens and drawn hidden. Snowfields and the forest were at night in this session. Setting the server clock had no effect, so the stills show what a player sees at that hour.

![Arch axis to the Ossuary tower, no character](captures/map-greybox-fixes/studio/it3_arch_axis_to_ossuary_tower.jpg)

**Arch axis.** The camera stands 72 studs west of the arch on its real axis (Z -4720; the 9 Dec shot used -4690), looking east to the tower 856 studs away. With the character gone, the arch frames the whole 343-stud tower inside the passage, and the stair, the forecourt and the two porch lights read at its foot. The 9 Dec reading stands: the tower needs no change. The lantern glow now reads as warm points at the base; the bell crown does not read at night.

![Bamboo Shrine, south-east toward Frostmere](captures/map-greybox-fixes/studio/it3_bambooshrine_to_frostmere.jpg)

**Bamboo Shrine.** The road climbs south-east between grass banks to Vesperhold's spires. There is no bamboo, no tree and no shrine dressing in sight, and the Ossuary tower is hidden behind the hill. This matches vantage 2 in the greybox: the forest's south half is bare in the game too.

![Gateway Glade with real tree crowns](captures/map-greybox-fixes/studio/it3_glade_real_crowns.jpg)

**Gateway Glade.** With the real crowns, the glade reads as a framed path, not a wall. Canopy overhead, gaps between the trunks, and the torii and two lanterns lead the eye down the road. The greybox's tree boxes (bounding boxes, not crowns) overstated the enclosure, as section 4 warned.

**Forest recount.** With a player standing in the Bellwood centre (-2600, -3200) for 30 s, the server's objects inside the Forest region's bounds were counted, by container:

| Container | Objects | What it is |
|---|---|---|
| Map_Overworld.Forest | 2,292 | The Bellwood landmark's own loose parts (vein, glowstone, iris and temple-tree parts) plus the six forest landmarks. These are the landmarks, not dressing. |
| AsurasPath, TitanUnderhall, AsuraArenaLighting, JadeCataclysm | 253 | Altars, the Underhall, arena lights, the Jade Cataclysm set |
| SliceDressing | 82 | The Glade to Bell Terrace slice |
| BiomeDressing | 0 | Its regions are Golden Ravine, Arid Basin, Snowfields and Mountain Ascent. The forest is not one of them. |

So no forest dressing exists outside the slice, in the data or in the game. The audit's count of the forest's empty cells stands, and rerunning `tools/map_audit.py` on the same data gives the same numbers (291 empty route cells, longest empty run 36 s). The Bellwood centre and the Bamboo Shrine road need forest dressing (BiomeDressing has no Forest biome yet). That is a scope question for the creator, not a greybox fix.

## After the reset (19:00, 9 Dec)

- Done 10 Dec (item 3 above): the arch reshoot, the Bamboo Shrine and Glade stills, and the forest recount.
- The Underhall lights (next loop item). The Titan is not in `World.Bosses`, so `ArenaLighting` never lights the hall. Its floor rule (centre minus 20) would also put the braziers at Y 142, under the 154 floor. Planned lights, built with the Underhall in `OverworldService`:
  - a spotlight down the oculus onto the dais
  - eight warm wall sconces at floor +14
  - a 3 x 3 grid of neutral fills at floor +18
  - no green cast
  The orchestrator approved this plan (9 Dec, about 11:20): a new `UnderhallLights` module and test own the lights. The orchestrator clears the `OverworldService` hook with the Titan session at the reset.
- The Ossuary tower's emissive lantern glow, so the lanterns read from the arch at 770 studs.

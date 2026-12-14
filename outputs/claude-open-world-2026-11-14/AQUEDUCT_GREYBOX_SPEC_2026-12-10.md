# Aqueduct greybox: build spec for the landmark session

Written 10 Dec 2026. Supersedes nothing. Linked from `MAP_GREYBOX_AUDIT_2026-12-09.md` section 6 and from the orchestrator's brief to the landmark session. One synthesis of three designs (silhouette, coverage, place) and their checkers' verdicts; every number below was re-run on the final route, not carried over.

Nothing here has been built, seen in Studio or rendered. What is measured and what is assumed is marked.

## 1. Decision and brief

The creator, on the map audit: "as for our map we cannot afford it to be slop. we need to do the grey box first, check the silhouettes, make sure the sizing and everything makes sense. do a spacing check, there should not be a whole lot of large empty space. also need to check how long it takes from one zone to another."

Asked on 10 Dec whether to fill the empty foothills with an aqueduct line or a herders' village, the creator answered: "Aqueduct line".

**The gap.** On the audit's 200-stud grid the largest empty area is 76 connected route cells between X -9600..-6400 and Z -7000..-3200 (the next largest is 20). It has three arms that meet at the Pass Foot: the Ashen Stair's flank to the north, the Kiln valley and the Canyon side to the south-west, and the North Rim band to the east. 291 of the map's 498 route cells are empty.

**Decision.** One water system with three arms, so that each arm of the gap gets a part of it:

- two sources on the Stair (a spring by the Mountain Refuge, a spring under the Gallery) that step down to a divide above the Pass Foot;
- a main line on tall arches from the divide, over the North Rim road, down the Kiln valley and across the ravine to a castellum on the Cistern's north rim;
- a small ruined leat west and south to a tank at the Kiln Works;
- a small ruined branch east along the North Rim road to the ruined span that already stands at the North Rim.

The main line stands and carries a deck. The two branches are a smaller module and mostly broken, so the three read as one work in different states, not as three copies.

**Before** (unchanged `tools/map_audit.py` on `work/map-audit/after/world.json`, reproduced byte for byte): gap 76 cells; 291 empty route cells; longest empty run on any road 36.2 s at sprint (Snow Refuge > Lake Margin); long route 16,110 studs, 12.0 min walk, 8.0 min sprint; 24 greybox fixes, 95 parts.

## 2. The route

Yaw convention used throughout: a run's local +x points downstream, `Yaw = deg(atan2(-uz, ux))` for the run's unit direction (ux, uz). On a run heading due south the local +z side is the west.

### Nodes (ground is `Overworld.heightAt`, exact; deck is the deck's top)

| Node | X | Z | Ground Y | Deck top Y |
|---|---|---|---|---|
| E1 Refuge Spring (east source) | -7330 | -6630 | 1021 | none |
| Water stair, station 7 of 14 | -7792 | -5990 | 776 | none |
| Water stair, station 14 | -8040 | -5185 | 527 | none |
| E2 Gallery Spring (west source) | -8340 | -5915 | 743 | none |
| West cascade, tower 1 of 4 | -8300 | -5746 | 663 | none |
| West cascade, tower 4 | -8121 | -5190 | 515 | none |
| E3 Divide House | -8080 | -5060 | 465 | none |
| Bank arcade leaves the hillside | -8110 | -4984 | 413 | 420 |
| E4 Rim Road Arch | -8110 | -4722 | 321 | 420 |
| E5 Bank Tower | -8110 | -4390 | 315 | 420 in, 376 out |
| E6 The Fall | -8250 | -4055 | 283 | 376 in |
| Valley arcade starts | -8248 | -3960 | 234 | 272 |
| E7 Broken Span | -8240 | -3578 | 160 | 272 (three spans down) |
| E8 Knoll Tower | -8235 | -3340 | 204 | 272 in |
| Ravine deck leaves the knoll | -8208 | -3248 | 193 | 206 |
| Ravine low point | -8135 | -2994 | 67 | 206 |
| E9 Castellum (outfall) | -8055 | -2717 | 135 | 206 in |
| Last stump toward the Cistern | -8038 | -2564 | 100 | none |
| Leat: E10 Pass Foot Arch | -8275 | -4390 | 303 | 360 |
| Leat: drop tower 1 | -8599 | -4390 | 283 | 360 in |
| Leat: south run starts | -8640 | -4332 | 276 | 310 |
| Leat: fallen drop tower (stump) | -8640 | -3972 | 223 | none |
| Leat: drop tower 3 | -8590 | -3640 | 174 | 256 in, 202 out |
| E11 Kiln Tank | -8566 | -3440 | 139 | 202 in |
| Rim: drop tower 1 | -7986 | -4921 | 429 | 484 in, 448 out |
| Rim: turn onto the shelf | -7890 | -4780 | 394 | 448 |
| Rim: turn east | -7600 | -4460 | 390 | 448 |
| Rim: drop tower 2 | -7052 | -4460 | 386 | 448 in, 418 out |
| Rim: bend toward the Rim Tower | -6915 | -4460 | 376 | 418 (span down) |
| E12 Rim Tower | -6790 | -4380 | 367 | 418 in |
| Existing ruined span (already in the map) | -6700 | -4173 | 331 | kit, top about 364 |
| Tail stump | -6480 | -3990 | 344 | none |

### Lengths (centre line, including the stretches that are lost)

| Arm | Polyline | Length | Standing deck |
|---|---|---|---|
| East water stair | E1, 14 stations, divide | 1,818 | none (towers and basins) |
| West cascade | E2, 4 towers, divide | 902 | none |
| Main line | divide, bank, Bank Tower, the Fall, Knoll Tower, Castellum, last stump | 2,557 | 1,887 (74%) |
| Kiln leat | Bank Tower, drop tower 1, south run, drop tower 3, Kiln Tank | 1,457 | 924 (63%) |
| Rim branch | divide, shelf, east run, bend at (-6915, -4460), Rim Tower, existing span | 1,829 | 797 (44%) |
| Total | | 8,563 | |

Source to outfall along the east stair and the main line: 4,221 studs to the Castellum, falling 886 (1,021 to 135); 4,375 to the last stump (ground 100).

**Source and outfall.** Sources: E1 on the Refuge shelf, E2 under the Gallery cliffs. Outfall: E9 on the Cistern's north rim, 419 studs north of the Cistern altar (-8100, -2300), with two pier stumps carrying the line on toward the bowl. The Cistern is where the water was going; the line stops short of the hub so it does not stand over it (the place design's 105-tall outfall at the hub was the checker's complaint).

### Modules

| | Main line | Branches (Kiln leat, Rim branch) |
|---|---|---|
| Pier (along the line x across) | 22 x 26 | 16 x 20 |
| Impost block on each pier | 38 x 12 x 28 | none |
| Deck (width x thickness) | 28 x 12 | 18 x 10 |
| Pier spacing, centre to centre | 58.8 to 64.6 (68 at the road arch) | 58 to 72 |
| Clear span between piers | 37 to 43 (46 at the road arch) | 42 to 56 |
| Height, ground to the deck's underside | 29 to 130 | 32 to 60 |
| Channel wall where the deck is near the ground | 22 wide, top at the deck's underside | 16 wide |

The greybox draws piers and a flat deck; the arches themselves are not drawn. On the main line the openings are taller than wide almost everywhere (37 to 43 wide, 47 to 130 tall), which answers the "squat bays read as a viaduct" finding. On the branches they are near square; that is a silhouette check in section 6 with a fallback.

**Levels.** Decks are level within a run. The water drops only inside towers: main line 420, 376, 272, 206; leat 360, 310, 256, 202; Rim branch 484, 448, 418. No sloped deck, no drawn water. Assumption: a real gradient within a run is not modelled.

**Tower inlets (art note, orchestrator ruling 11 Dec).** A run's deck ends at a tower face, because the water drops only inside towers. The two ends a player can walk to are The Fall at 376 and the Rim Tower at 418. Each of those faces, and each tower face a deck runs into, needs an inlet arch at deck level, cut over the channel, so that the end reads as where the water goes in, not as a wall someone forgot. The greybox draws no inlets.

**Tallest pier.** Ravine arcade at (-8135, -2994), lowest ground under the pier 62 (67 at its centre, as in the node table): the pier's own top is 118 above the ground on its downhill side, the deck's underside 130, the deck's top 142. Tallest tower: E5 Bank Tower, 114 above its foot (120 with its cap).

**Road crossings.**

| Road | Where | Block | Deck underside | Road surface under it | Clear | Nearest pier corner to the centreline |
|---|---|---|---|---|---|---|
| North Rim > Pass Foot | (-8110, -4722) | E4 Rim Road Arch | 408 | 318 to 327 | 81 | 17 |
| Kiln Works > Pass Foot | (-8275, -4390) | E10 Pass Foot Arch | 350 | 305 | 45 | 20 |
| Pass Foot > Rock Steps | (-8160, -5272) | none: the west cascade's chute is lost here | | | open | 72 (tower 4) |

The road is 16 wide. The bar used is the toll gate's 40 clear (a precedent, not a rule in the test; section 6 makes it one). No other centre line of the built system crosses a road. Outside the two arch fixes every block is at least 28 from a road centreline; the arches' own piers are 17 and 20 from it, as in the table (the test asks for 12), and E4's imposts reach to 9 from it, 73 above the road. The unbuilt line on from the tail stump to the Falls Head abutment would cross the Monastery Road > Falls Head road at (-6241, -3802); nothing is placed there.

## 3. Stops

Runs between stops carry `Item = "E0"`. Heights are above the ground at the stop's own foot, on the downhill side.

| Stop | Position (X, Z) | Footprint | Height | Why it is there |
|---|---|---|---|---|
| E1 Refuge Spring | (-7330, -6630) | 54 x 22 | 35 | The east source: tank, spring house, outlet. The one thing on the last 1,000 studs of the White Pass Foot road before the Refuge. |
| E2 Gallery Spring | (-8340, -5915) | 55 x 44 | 66 | The west source: spring house and a 56-tall intake tower. Fills the west neck of the gap, which the coverage design left empty. Moved 43 studs off a 28-tall scatter rock the silhouette design sat on. |
| E3 Divide House | (-8080, -5060) | 24 x 24 | 55 (49 over its centre) | Where both sources meet and the system splits: sluice house and standard. Seen from the Pass Foot (422 studs). |
| E4 Rim Road Arch | (-8110, -4722) | 106 x 28 | 108 | The North Rim road walks under the main line. The first full-size contact with the work for anyone leaving the Pass Foot east. |
| E5 Bank Tower | (-8110, -4390) | 55 x 40 | 120 | The junction: the main line turns and drops 44, the Kiln leat leaves west. Tower 34 x 34, buttress, cap. |
| E6 The Fall | (-8250, -4055) | 110 x 30 | 104 | The 104-stud drop off the scarp: tower on the lip and three cascade steps (60, 46, 34 tall) down to the valley floor. |
| E7 Broken Span | (-8240, -3578) | 105 x 105 | 64 | Three spans down, 176 between the standing piers: two stumps (56 and 34), deck in three pieces on the west side toward the Kiln road, one impost on the east. The road is 78 studs away. |
| E8 Knoll Tower | (-8235, -3340) | 36 x 51 | 90 | The turn for the Cistern and a 66 drop. Keeper's lean-to against the west face, toward the Kiln Works (268 studs). |
| E9 Castellum | (-8055, -2717) | 186 x 62 | 87 | The end tank on the Cistern's rim, its outfall block, and two stumps of the last fall. |
| E10 Pass Foot Arch | (-8275, -4390) | 84 x 22 | 65 | The small module's road arch on the Kiln Works road, with an attic block. Scale partner to E4: same idea, half the size. |
| E11 Kiln Tank | (-8566, -3440) | 83 x 28 | 69 | Why the leat exists: delivery tower, settling tank, sluice gate frame, trough toward the kiln stacks (10 studs clear of the nearer stack, 54 from the Founder's Kiln cache). |
| E12 Rim Tower | (-6790, -4380) | 171 x 30 | 63 | The branch's last drop, then two stumps at the existing kit's scale (12 x 14, tops 374 and 364) stepping down to the ruined span that already stands at the North Rim (top about 364). This is the answer to the scale mismatch at the junction. |

Not stops, but the same family: 14 water-stair stations and 4 west-cascade towers (one fix each: a 16 x 16 drop tower, 42 or 54 tall, with an 18 x 18 basin at its downhill foot), three leat drop towers (one fallen), two Rim drop towers.

## 4. Block data

50 fixes, 199 blocks. Paste before the closing brace of `MapGreybox.Fixes` in `src/shared/MapGreybox.luau`.

**One type change is needed.** The data uses a new optional field. Add to the `Fix` type, after `OnLandmark`:

```luau
	Line: boolean?, -- an aqueduct run or tower too long or steep for the compact-stop rules: tested block by block (tools/test_map_greybox.luau)
```

`Line = true` is set on 35 of the 50 fixes: exactly those that break one of the two compact-stop rules in the test (origin within 120 of its leg; ground relief under the whole fix at most 14, or 20 for a gate). The other 15 pass the test as it stands. Section 6 gives the rules that replace those two for `Line` fixes. No other field is new; `Straddles` is the existing one.

**How the numbers were generated** (the generator is in scratch only; this is the rule to regenerate from if `heightAt` changes):

- A run is one straight segment with one deck level T. Its fix origin is its first station, or the road crossing for an arch. Stations are at fixed distances along the segment.
- A fix never spans a region line (runs are cut at Z -4200), a road (each crossing is its own `Straddles` fix, origin on the crossing, piers at 34 either side), or a level change. Two decks overhang the region line where a run is cut, because a deck's end is not square to it: E0_ScarpNorth's by 11 studs, E0_LeatSouthB's by 2. Every ground block is inside its region.
- Pier top = T minus the deck and impost (main: T - 24; branch: T - 10). If a pier would show less than 28 over the highest ground under it, it becomes a channel wall with its top at the deck's underside; under 4, nothing is placed.
- A stump is a fraction of the full pier (0.3 to 0.5), never under 10.
- **Seating each pier on its own ground.** For a ground block, the data height is `shown + Sink`, where `shown = target top - (highest ground under the block's own five sample points + Surface)`, and `dy = height / 2`. `place()` then puts its top at exactly `own highest ground + 2 + shown` and its bottom at the fix's base. So each pier's top is set from the ground under that pier, not from the fix's origin.
- A raised block (impost, deck, cap, tier, lintel) has `dy = target centre Y - top of the first box + height of the first box`. The first box of every run is the pier on the run's lowest ground, so every raised `dy` is positive. **Box order matters: the first box must stay first.**
- Checked after generation with the real `MapGreybox.place`: all 199 placed tops and centres match their targets within 0.06.

**Known consequence.** In a run, every pier's part reaches down to the run's lowest ground (that is how `place()` seats a fix), so a pier that shows 40 can be a 121-tall part with the rest inside the hill. The largest part is 154 tall (the Fall's tower, 104 showing). The water stair is one fix per station for this reason: grouped, its towers became 214-tall parts.

**Baked for today's terrain.** All heights are right for `Overworld.heightAt` in the working tree on 10 Dec 2026 (HEAD fc672753; `Overworld.luau` and `MapGreybox.luau` matched the repo when the numbers were run, and `src/shared` is unchanged at HEAD 29d09876, where the critic pass re-ran them). If the terrain under the line changes, regenerate; do not hand-edit.

```luau
	-- E: the foothills aqueduct (creator, 10 Dec 2026: "Aqueduct line").
	fix({
		Id = "E1_RefugeSpring", Item = "E1", Region = "MountainAscent", Leg = "M1_WhitePassFoot>Altar_MountainRefuge",
		X = -7330, Z = -6630, Yaw = -152.98, Sink = 2, Tone = "Stone",
		Boxes = {
			{ 0, 5, 0, 30, 10, 22 }, -- intake tank
			{ -23, 13, 0, 16, 26, 20 }, -- spring house
			{ 19, 3.5, 0, 8, 7, 8 }, -- outlet
		},
		Note = "the east source: intake tank and spring house on the Refuge shelf, where the water stair starts",
	}),
	fix({
		Id = "E0_Stair_01", Item = "E0", Region = "MountainAscent", Leg = "M1_WhitePassFoot>Altar_MountainRefuge",
		X = -7430, Z = -6579, Yaw = -130.19, Sink = 2, Tone = "Stone",
		Boxes = {
			{ 0, 22, 0, 16, 44, 16 }, -- drop tower
			{ 17, 4, 0, 18, 8, 18 }, -- basin at its downhill foot
		},
		Note = "water stair, station 1 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E0_Stair_02", Item = "E0", Region = "MountainAscent", Leg = "M1_WhitePassFoot>Altar_MountainRefuge",
		X = -7528, Z = -6463, Yaw = -114.34, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 28, 0, 16, 56, 16 }, -- drop tower
			{ 17, 4, 0, 18, 8, 18 }, -- basin at its downhill foot
		},
		Note = "water stair, station 2 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E0_Stair_03", Item = "E0", Region = "MountainAscent", Leg = "M1_WhitePassFoot>Altar_MountainRefuge",
		X = -7566, Z = -6379, Yaw = -141.63, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 22, 0, 16, 44, 16 }, -- drop tower
			{ 17, 4, 0, 18, 8, 18 }, -- basin at its downhill foot
		},
		Note = "water stair, station 3 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E0_Stair_04", Item = "E0", Region = "MountainAscent", Leg = "M2_RockSteps>Altar_MountainRefuge",
		X = -7686, Z = -6284, Yaw = -135.97, Sink = 2, Tone = "Stone",
		Boxes = {
			{ 0, 28, 0, 16, 56, 16 }, -- drop tower
			{ 17, 4, 0, 18, 8, 18 }, -- basin at its downhill foot
		},
		Note = "water stair, station 4 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E0_Stair_05", Item = "E0", Region = "MountainAscent", Leg = "M2_RockSteps>Altar_MountainRefuge",
		X = -7746, Z = -6226, Yaw = -110.22, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 22, 0, 16, 44, 16 }, -- drop tower
			{ 17, 4, 0, 18, 8, 18 }, -- basin at its downhill foot
		},
		Note = "water stair, station 5 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E0_Stair_06", Item = "E0", Region = "MountainAscent", Leg = "M2_RockSteps>Altar_MountainRefuge",
		X = -7788, Z = -6112, Yaw = -91.88, Sink = 2, Tone = "Stone",
		Boxes = {
			{ 0, 28, 0, 16, 56, 16 }, -- drop tower
			{ 17, 4, 0, 18, 8, 18 }, -- basin at its downhill foot
		},
		Note = "water stair, station 6 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E0_Stair_07", Item = "E0", Region = "MountainAscent", Leg = "M2_RockSteps>Altar_MountainRefuge",
		X = -7792, Z = -5990, Yaw = -113.93, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 22, 0, 16, 44, 16 }, -- drop tower
			{ 17, 4, 0, 18, 8, 18 }, -- basin at its downhill foot
		},
		Note = "water stair, station 7 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E0_Stair_08", Item = "E0", Region = "MountainAscent", Leg = "M2_RockSteps>Altar_MountainRefuge",
		X = -7855, Z = -5848, Yaw = -91.32, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 28, 0, 16, 56, 16 }, -- drop tower
			{ 17, 4, 0, 18, 8, 18 }, -- basin at its downhill foot
		},
		Note = "water stair, station 8 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E0_Stair_09", Item = "E0", Region = "MountainAscent", Leg = "M2_RockSteps>Altar_MountainRefuge",
		X = -7858, Z = -5718, Yaw = -104.42, Sink = 2, Tone = "Stone",
		Boxes = {
			{ 0, 22, 0, 16, 44, 16 }, -- drop tower
			{ 17, 4, 0, 18, 8, 18 }, -- basin at its downhill foot
		},
		Note = "water stair, station 9 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E0_Stair_10", Item = "E0", Region = "MountainAscent", Leg = "M2_RockSteps>Altar_MountainRefuge",
		X = -7885, Z = -5613, Yaw = -105.42, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 28, 0, 16, 56, 16 }, -- drop tower
			{ 17, 4, 0, 18, 8, 18 }, -- basin at its downhill foot
		},
		Note = "water stair, station 10 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E0_Stair_11", Item = "E0", Region = "MountainAscent", Leg = "M1_PassFoot>M2_RockSteps",
		X = -7909, Z = -5526, Yaw = -109.04, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 22, 0, 16, 44, 16 }, -- drop tower
			{ 17, 4, 0, 18, 8, 18 }, -- basin at its downhill foot
		},
		Note = "water stair, station 11 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E0_Stair_12", Item = "E0", Region = "MountainAscent", Leg = "M1_PassFoot>M2_RockSteps",
		X = -7958, Z = -5384, Yaw = -106.31, Sink = 2, Tone = "Stone",
		Boxes = {
			{ 0, 28, 0, 16, 56, 16 }, -- drop tower
			{ 17, 4, 0, 18, 8, 18 }, -- basin at its downhill foot
		},
		Note = "water stair, station 12 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E0_Stair_13", Item = "E0", Region = "MountainAscent", Leg = "M1_PassFoot>M2_RockSteps",
		X = -7982, Z = -5302, Yaw = -116.37, Sink = 2, Tone = "Stone",
		Boxes = {
			{ 0, 22, 0, 16, 44, 16 }, -- drop tower
			{ 17, 4, 0, 18, 8, 18 }, -- basin at its downhill foot
		},
		Note = "water stair, station 13 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E0_Stair_14", Item = "E0", Region = "MountainAscent", Leg = "M1_PassFoot>M2_RockSteps",
		X = -8040, Z = -5185, Yaw = -107.74, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 28, 0, 16, 56, 16 }, -- drop tower
			{ 17, 4, 0, 18, 8, 18 }, -- basin at its downhill foot
		},
		Note = "water stair, station 14 of 14 from the Refuge spring down to the divide: a drop tower and its basin; the chutes between stations are lost",
	}),
	fix({
		Id = "E2_GallerySpring", Item = "E2", Region = "MountainAscent", Leg = "M2_RockSteps>M2_Gallery",
		X = -8340, Z = -5915, Yaw = -76.68, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 11, 0, 30, 22, 40 }, -- spring house
			{ 27, 29, 0, 22, 58, 22 }, -- intake tower
			{ 0, 25, 0, 34, 6, 44 }, -- roof slab
		},
		Note = "the west source: a spring house and intake tower under the cliff galleries",
	}),
	fix({
		Id = "E0_WestCascade_1", Item = "E0", Region = "MountainAscent", Leg = "M2_RockSteps>M2_Gallery",
		X = -8300, Z = -5746, Yaw = -85.51, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 28, 0, 16, 56, 16 }, -- drop tower
			{ 17, 4, 0, 18, 8, 18 }, -- basin at its downhill foot
		},
		Note = "west cascade, drop tower 1 of 4 down the Stair's flank from the Gallery spring",
	}),
	fix({
		Id = "E0_WestCascade_2", Item = "E0", Region = "MountainAscent", Leg = "M1_PassFoot>M2_RockSteps",
		X = -8285, Z = -5555, Yaw = -67, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 28, 0, 16, 56, 16 }, -- drop tower
			{ 17, 4, 0, 18, 8, 18 }, -- basin at its downhill foot
		},
		Note = "west cascade, drop tower 2 of 4 down the Stair's flank from the Gallery spring",
	}),
	fix({
		Id = "E0_WestCascade_3", Item = "E0", Region = "MountainAscent", Leg = "M1_PassFoot>M2_RockSteps",
		X = -8212, Z = -5383, Yaw = -64.76, Sink = 2, Tone = "Stone",
		Boxes = {
			{ 0, 28, 0, 16, 56, 16 }, -- drop tower
			{ 17, 4, 0, 18, 8, 18 }, -- basin at its downhill foot
		},
		Note = "west cascade, drop tower 3 of 4 down the Stair's flank from the Gallery spring; the lost chute crossed the Rock Steps road below it",
	}),
	fix({
		Id = "E0_WestCascade_4", Item = "E0", Region = "MountainAscent", Leg = "M1_PassFoot>M2_RockSteps",
		X = -8121, Z = -5190, Yaw = -72.5, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 28, 0, 16, 56, 16 }, -- drop tower
			{ 17, 4, 0, 18, 8, 18 }, -- basin at its downhill foot
		},
		Note = "west cascade, drop tower 4 of 4 down the Stair's flank from the Gallery spring",
	}),
	fix({
		Id = "E3_DivideHouse", Item = "E3", Region = "MountainAscent", Leg = "M1_PassFoot>M2_RockSteps",
		X = -8080, Z = -5060, Yaw = -55.84, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 9.55, 0, 24, 19.1, 24 }, -- sluice house
			{ 0, 30.1, 0, 8, 22, 8 }, -- sluice standard
		},
		Note = "the divide: a sluice house where the two sources meet; the Rim branch leaves east on arches and the main line drops south to the bank arcade",
	}),
	fix({
		Id = "E0_BankNorth", Item = "E0", Region = "MountainAscent", Leg = "M1_PassFoot>M2_RockSteps",
		X = -8110, Z = -4928, Yaw = -90, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 107.2, 26.7, 0, 22, 53.4, 26 }, -- pier
			{ 0, 9, 0, 30, 18, 22 }, -- wall
			{ 42.6, 14.4, 0, 22, 28.8, 26 }, -- pier
			{ 42.6, 59.43, 0, 38, 12, 28 }, { 107.2, 59.43, 0, 38, 12, 28 }, -- impost
			{ 54.4, 71.43, 0, 212.8, 12, 28 }, -- deck
		},
		Note = "bank arcade, north run: the channel leaves the hillside below the divide and walks out on walls, then piers, to the road arch",
	}),
	fix({
		Id = "E4_RimRoadArch", Item = "E4", Region = "MountainAscent", Leg = "G4_NorthRim>M1_PassFoot",
		X = -8110, Z = -4722.2, Yaw = -90, Sink = 2, Tone = "Stone", Straddles = true, Line = true,
		Boxes = {
			{ 34, 36, 0, 22, 72, 26 }, { -34, 31.25, 0, 22, 62.5, 26 }, -- pier
			{ -34, 78.01, 0, 38, 12, 28 }, { 34, 78.01, 0, 38, 12, 28 }, -- impost
			{ 0, 90.01, 0, 90, 12, 28 }, -- deck
		},
		Note = "the North Rim road passes under this arch of the bank arcade",
	}),
	fix({
		Id = "E0_BankSouth", Item = "E0", Region = "MountainAscent", Leg = "G4_NorthRim>M1_PassFoot",
		X = -8110, Z = -4628.5, Yaw = -90, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 178.9, 36.85, 0, 22, 73.7, 26 }, { 0, 34.85, 0, 22, 69.7, 26 }, { 59.6, 34.2, 0, 22, 68.4, 26 }, { 119.3, 34.9, 0, 22, 69.8, 26 }, -- pier
			{ 0, 79.67, 0, 38, 12, 28 }, { 59.6, 79.67, 0, 38, 12, 28 }, { 119.3, 79.67, 0, 38, 12, 28 }, { 178.9, 79.67, 0, 38, 12, 28 }, -- impost
			{ 86.5, 91.67, 0, 270.2, 12, 28 }, -- deck
		},
		Note = "bank arcade, south run, from the road arch to the bank tower",
	}),
	fix({
		Id = "E5_BankTower", Item = "E5", Region = "MountainAscent", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8110, Z = -4390, Yaw = -90, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 55.9, 0, 34, 111.8, 34 }, -- tower
			{ 26, 15, -10, 18, 30, 14 }, -- buttress
			{ 0, 114.8, 0, 40, 6, 40 }, -- cap
		},
		Note = "the bank tower above the Pass Foot: the main line turns for the Kiln valley and drops a level, and the Kiln leat leaves west",
	}),
	fix({
		Id = "E0_ScarpNorth", Item = "E0", Region = "MountainAscent", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8133.3, Z = -4334.2, Yaw = -112.68, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 60.5, 23.1, 0, 22, 46.2, 26 }, { 0, 18.35, 0, 22, 36.7, 26 }, { 121, 22.3, 0, 22, 44.6, 26 }, -- pier
			{ 0, 52.25, 0, 38, 12, 28 }, { 60.5, 52.25, 0, 38, 12, 28 }, { 121, 52.25, 0, 38, 12, 28 }, -- impost
			{ 53.9, 64.25, 0, 194.8, 12, 28 }, -- deck
		},
		Note = "scarp arcade, north half, from the bank tower",
	}),
	fix({
		Id = "E0_ScarpSouth", Item = "E0", Region = "AridBasin", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8203.3, Z = -4166.7, Yaw = -112.68, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 60.5, 27.4, 0, 22, 54.8, 26 }, { 0, 27.2, 0, 22, 54.4, 26 }, -- pier
			{ 0, 60.85, 0, 38, 12, 28 }, { 60.5, 60.85, 0, 38, 12, 28 }, -- impost
			{ 37.9, 72.85, 0, 136.3, 12, 28 }, -- deck
		},
		Note = "scarp arcade, south half, to the Fall",
	}),
	fix({
		Id = "E6_TheFall", Item = "E6", Region = "AridBasin", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8250, Z = -4055, Yaw = -88.8, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 47.8, 0, 30, 95.6, 30 }, -- drop tower on the lip
			{ 30, 31, 0, 26, 62, 24 }, { 56, 24, 0, 26, 48, 24 }, { 82, 18, 0, 26, 36, 24 }, -- cascade steps
		},
		Note = "the Fall: the drop tower on the scarp lip and three cascade steps down into the Kiln valley",
	}),
	fix({
		Id = "E0_ValleyNorth", Item = "E0", Region = "AridBasin", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8247.4, Z = -3931, Yaw = -88.8, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 176.4, 36.65, 0, 22, 73.3, 26 }, { 0, 11.05, 0, 22, 22.1, 26 }, { 58.8, 26.3, 0, 22, 52.6, 26 }, { 117.6, 35.45, 0, 22, 70.9, 26 }, -- pier
			{ 235.2, 35.5, 0, 22, 71, 26 },
			{ 0, 79.27, 0, 38, 12, 28 }, { 58.8, 79.27, 0, 38, 12, 28 }, { 117.6, 79.27, 0, 38, 12, 28 }, { 176.4, 79.27, 0, 38, 12, 28 }, -- impost
			{ 235.2, 79.27, 0, 38, 12, 28 },
			{ 108.6, 91.27, 0, 275.2, 12, 28 }, -- deck
		},
		Note = "valley arcade, north run, from the foot of the Fall to the broken span",
	}),
	fix({
		Id = "E7_BrokenSpan", Item = "E7", Region = "AridBasin", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8240, Z = -3578.3, Yaw = -88.8, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 18, 0, 22, 36, 26 }, { -58.8, 29, 0, 22, 58, 26 }, -- pier stumps
			{ 20, 4.5, 36, 30, 9, 20 }, { -16, 3.5, 44, 22, 7, 16 }, { 6, 3, 64, 14, 6, 12 }, -- fallen deck, west of the line toward the Kiln road
			{ -30, 4, -28, 16, 8, 14 }, -- fallen impost, east of the line
		},
		Note = "the broken span: three arches down, the two piers between them stumps, the deck lying in pieces on the valley floor toward the road",
	}),
	fix({
		Id = "E0_ValleySouth", Item = "E0", Region = "AridBasin", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8238.8, Z = -3519.5, Yaw = -88.8, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 43.5, 0, 22, 87, 26 }, { 58.8, 37.8, 0, 22, 75.6, 26 }, { 117.6, 29.6, 0, 22, 59.2, 26 }, -- pier
			{ 0, 93.01, 0, 38, 12, 28 }, { 58.8, 93.01, 0, 38, 12, 28 }, { 117.6, 93.01, 0, 38, 12, 28 }, -- impost
			{ 76.8, 105.01, 0, 175.6, 12, 28 }, -- deck
		},
		Note = "valley arcade, south run, from the broken span to the knoll tower",
	}),
	fix({
		Id = "E8_KnollTower", Item = "E8", Region = "AridBasin", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8235, Z = -3340, Yaw = -88.8, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 35.9, 0, 30, 71.8, 30 }, -- tower
			{ 0, 10, 25, 20, 20, 16 }, -- keeper's lean-to on the west face
			{ 0, 74.8, 0, 36, 6, 36 }, -- cap
		},
		Note = "the knoll tower east of the Kiln Works: the line turns for the Cistern and drops a level; a keeper's lean-to against its west face",
	}),
	fix({
		Id = "E0_RavineArcade", Item = "E0", Region = "AridBasin", Leg = "Altar_BasinCistern>B3_KilnWorks",
		X = -8196.7, Z = -3207.4, Yaw = -73.88, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 222, 52.75, 0, 22, 105.5, 26 }, -- pier
			{ 0, 3.85, 0, 30, 7.7, 22 }, -- wall
			{ 42, 9.4, 0, 22, 18.8, 26 }, { 102, 22.25, 0, 22, 44.5, 26 }, { 162, 39, 0, 22, 78, 26 }, { 282, 34, 0, 22, 68, 26 }, -- pier
			{ 342, 21.35, 0, 22, 42.7, 26 }, { 402, 18.7, 0, 22, 37.4, 26 }, { 462, 18.95, 0, 22, 37.9, 26 },
			{ 42, 111.5, 0, 38, 12, 28 }, { 102, 111.5, 0, 38, 12, 28 }, { 162, 111.5, 0, 38, 12, 28 }, { 222, 111.5, 0, 38, 12, 28 }, -- impost
			{ 282, 111.5, 0, 38, 12, 28 }, { 342, 111.5, 0, 38, 12, 28 }, { 402, 111.5, 0, 38, 12, 28 }, { 462, 111.5, 0, 38, 12, 28 },
			{ 224.2, 123.5, 0, 532.5, 12, 28 }, -- deck
			{ 222, 70.5, 0, 142, 10, 26 }, -- lower tier
		},
		Note = "ravine arcade: from the knoll, where the channel leaves the ground, across the ravine to the castellum; the tall piers tied by a lower tier",
	}),
	fix({
		Id = "E9_Castellum", Item = "E9", Region = "AridBasin", Leg = "Altar_BasinCistern>B5_Canyon",
		X = -8055, Z = -2717, Yaw = -73.88, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 35.7, 0, 40, 71.4, 40 }, -- end tank
			{ 34, 15, 0, 26, 30, 30 }, -- outfall block
			{ 80, 20, 14, 22, 40, 26 }, { 152, 11, 26, 22, 22, 26 }, -- pier stumps of the last fall
			{ 0, 74.4, 0, 46, 6, 46 }, -- tank rim
		},
		Note = "the castellum on the Cistern's north rim: the end tank, and two pier stumps of the last fall toward the bowl",
	}),
	fix({
		Id = "E0_LeatHead", Item = "E0", Region = "MountainAscent", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8175.7, Z = -4390, Yaw = -180, Sink = 2, Tone = "Stone",
		Boxes = {
			{ 0, 17.5, 0, 16, 35, 20 }, -- pier
			{ 4.5, 39.98, 0, 106.4, 10, 18 }, -- deck
		},
		Note = "Kiln leat, head: the branch leaves the bank tower west toward the Kiln road",
	}),
	fix({
		Id = "E10_PassFootArch", Item = "E10", Region = "MountainAscent", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8275.4, Z = -4390, Yaw = -180, Sink = 2, Tone = "Stone", Straddles = true,
		Boxes = {
			{ 34, 18.1, 0, 16, 36.2, 20 }, { -34, 18.05, 0, 16, 36.1, 20 }, -- pier
			{ 0, 41.21, 0, 84, 10, 18 }, -- deck
			{ 0, 51.21, 0, 44, 10, 22 }, -- attic
		},
		Note = "the Pass Foot arch: the Kiln leat crosses the Kiln Works road on one span with an attic block over it",
	}),
	fix({
		Id = "E0_LeatWest", Item = "E0", Region = "MountainAscent", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8367.4, Z = -4390, Yaw = -180, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 232, 40.6, 0, 24, 81.2, 24 }, -- tower
			{ 0, 20.05, 0, 16, 40.1, 20 }, { 58, 21.8, 0, 16, 43.6, 20 }, -- pier
			{ 116, 12.5, 0, 16, 25, 20 }, -- stump
			{ 174, 26.5, 0, 16, 53, 20 }, -- pier
			{ 8, 70.16, 0, 116, 10, 18 }, { 193, 70.16, 0, 54, 10, 18 }, -- deck
		},
		Note = "Kiln leat, west run along the shelf to its first drop tower; one pier a stump, its two spans down",
	}),
	fix({
		Id = "E0_LeatSouthA", Item = "E0", Region = "MountainAscent", Leg = "B5_Canyon>M1_PassFoot",
		X = -8640, Z = -4332, Yaw = -90, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 72, 16.9, 0, 16, 33.8, 20 }, -- pier
			{ 0, 8.45, 0, 60, 16.9, 16 }, -- wall
			{ 61, 38.8, 0, 138, 10, 18 }, -- deck
		},
		Note = "Kiln leat, south run above the scarp (the corner span from the drop tower is down)",
	}),
	fix({
		Id = "E0_LeatSouthB", Item = "E0", Region = "AridBasin", Leg = "B5_Canyon>M1_PassFoot",
		X = -8640, Z = -4188, Yaw = -90, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 216, 16, 0, 24, 32, 24 }, -- stump of the fallen drop tower
			{ 0, 22.8, 0, 16, 45.6, 20 }, -- pier
			{ 72, 13, 0, 16, 26, 20 }, { 144, 11, 0, 16, 22, 20 }, -- stump
			{ -3, 80.4, 0, 22, 10, 18 }, -- deck
		},
		Note = "Kiln leat, ruined stretch beside the toll gate: one pier, two stumps and the stump of the fallen second drop tower, kept lower than the gate",
	}),
	fix({
		Id = "E0_LeatMid", Item = "E0", Region = "AridBasin", Leg = "Altar_BasinCistern>B5_Canyon",
		X = -8620, Z = -3839.2, Yaw = -81.44, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 201.4, 42.15, 0, 24, 84.3, 24 }, -- tower
			{ 0, 11.15, 0, 60, 22.3, 16 }, -- wall
			{ 67.1, 18.05, 0, 16, 36.1, 20 }, { 134.3, 26.1, 0, 16, 52.2, 20 }, -- pier
			{ 77.9, 73.33, 0, 223, 10, 18 }, -- deck
		},
		Note = "Kiln leat, lower run: a low channel wall rising to piers as the ground falls, to the third drop tower",
	}),
	fix({
		Id = "E0_LeatFoot", Item = "E0", Region = "AridBasin", Leg = "Altar_BasinCistern>B5_Canyon",
		X = -8582, Z = -3573.3, Yaw = -83.16, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 67.1, 20.15, 0, 16, 40.3, 20 }, -- pier
			{ 0, 12, 0, 60, 24, 16 }, -- wall
			{ 35.1, 45.33, 0, 180.4, 10, 18 }, -- deck
		},
		Note = "Kiln leat, foot: the last two bays to the Kiln tank",
	}),
	fix({
		Id = "E11_KilnTank", Item = "E11", Region = "AridBasin", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8566, Z = -3440, Yaw = -83.16, Sink = 2, Tone = "Stone",
		Boxes = {
			{ 66, 3, -10, 16, 6, 8 }, -- trough toward the kiln stacks
			{ 0, 33.8, 0, 18, 67.6, 18 }, -- delivery tower
			{ 30, 6, 0, 36, 12, 28 }, -- settling tank
			{ 52, 12, -7, 3, 24, 3 }, { 52, 12, 7, 3, 24, 3 }, -- sluice gate posts
			{ 52, 27.72, 0, 3, 3, 20 }, -- gate lintel
		},
		Note = "the Kiln tank: delivery tower where the leat ends, a settling tank with its sluice gate frame, and a trough toward the kiln stacks",
	}),
	fix({
		Id = "E0_RimHead", Item = "E0", Region = "MountainAscent", Leg = "M1_PassFoot>M2_RockSteps",
		X = -8053, Z = -5020.3, Yaw = -55.84, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 120, 29.25, 0, 20, 58.5, 20 }, -- tower
			{ 0, 6.35, 0, 60, 12.7, 16 }, -- wall
			{ 37, 47.48, 0, 146, 10, 18 }, -- deck
		},
		Note = "Rim branch, head: the first spans from the divide to the branch's first drop tower",
	}),
	fix({
		Id = "E0_RimA", Item = "E0", Region = "MountainAscent", Leg = "G4_NorthRim>M1_PassFoot",
		X = -7937.9, Z = -4850.6, Yaw = -55.84, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 85.4, 19.15, 0, 16, 38.3, 20 }, -- pier
			{ 0, 9.45, 0, 60, 18.9, 16 }, -- wall
			{ 9.2, 43.29, 0, 168.4, 10, 18 }, -- deck
		},
		Note = "Rim branch, down to the shelf above the North Rim road",
	}),
	fix({
		Id = "E0_RimB", Item = "E0", Region = "MountainAscent", Leg = "G4_NorthRim>M1_PassFoot",
		X = -7848.6, Z = -4734.3, Yaw = -47.82, Sink = 2, Tone = "Stone",
		Boxes = {
			{ 0, 24.05, 0, 16, 48.1, 20 }, { 61.7, 22.75, 0, 16, 45.5, 20 }, { 123.4, 21.75, 0, 16, 43.5, 20 }, -- pier
			{ 246.8, 10.5, 0, 16, 21, 20 }, -- stump
			{ 308.5, 22.45, 0, 16, 44.9, 20 }, { 370.2, 23, 0, 16, 46, 20 }, -- pier
			{ 38.8, 53.07, 0, 185.1, 10, 18 }, { 339.3, 53.07, 0, 77.7, 10, 18 }, -- deck
		},
		Note = "Rim branch, along the shelf north of the road: standing spans at each end, one station gone and one a stump between",
	}),
	fix({
		Id = "E0_RimC", Item = "E0", Region = "MountainAscent", Leg = "G4_NorthRim>M1_PassFoot",
		X = -7463, Z = -4460, Yaw = 0, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 411, 33.65, 0, 24, 67.3, 24 }, -- tower
			{ 0, 9, 0, 16, 18, 20 }, -- stump
			{ 137, 17.1, 0, 16, 34.2, 20 }, { 205.5, 17.75, 0, 16, 35.5, 20 }, -- pier
			{ 342.5, 9.5, 0, 16, 19, 20 }, -- stump
			{ 171.2, 56.31, 0, 84.5, 10, 18 }, -- deck
		},
		Note = "Rim branch, the long ruined run east: two stumps, one standing span and the second drop tower; four stations gone",
	}),
	fix({
		Id = "E0_RimD", Item = "E0", Region = "MountainAscent", Leg = "G4_NorthRim>M1_PassFoot",
		X = -6983.5, Z = -4460, Yaw = 0, Sink = 2, Tone = "Stone",
		Boxes = {
			{ 68.5, 6.5, 0, 16, 13, 20 }, -- stump
			{ 0, 12, 0, 60, 24, 16 }, -- wall
			{ -24.2, 34.94, 0, 64.5, 10, 18 }, -- deck
		},
		Note = "Rim branch, one span past the drop tower, then a stump",
	}),
	fix({
		Id = "E0_RimE", Item = "E0", Region = "MountainAscent", Leg = "G4_NorthRim>M1_PassFoot",
		X = -6852.5, Z = -4420, Yaw = -32.62, Sink = 2, Tone = "Stone",
		Boxes = {
			{ 0, 17.8, 0, 16, 35.6, 20 }, -- pier
			{ 27.6, 40.58, 0, 71.2, 10, 18 }, -- deck
		},
		Note = "Rim branch, the last standing span into the Rim tower",
	}),
	fix({
		Id = "E12_RimTower", Item = "E12", Region = "MountainAscent", Leg = "G4_NorthRim>M1_PassFoot",
		X = -6790, Z = -4380, Yaw = -66.5, Sink = 2, Tone = "Stone", Line = true,
		Boxes = {
			{ 0, 28.3, 0, 22, 56.6, 22 }, -- tower
			{ 75, 8.1, 0, 12, 16.2, 14 }, { 150, 12.85, 0, 12, 25.7, 14 }, -- low stumps stepping down to the standing ruined span at the rim
			{ 0, 59.6, 0, 30, 6, 30 }, -- cap
		},
		Note = "the Rim tower: the branch's last drop, from the big arcade down to the small one whose last span still stands at the North Rim",
	}),
	fix({
		Id = "E0_TailStump", Item = "E0", Region = "GoldenRavine", Leg = "G4_FarSide>G4_NorthRim",
		X = -6480, Z = -3990, Yaw = -38.93, Sink = 2, Tone = "Stone",
		Boxes = {
			{ 0, 13, 0, 12, 26, 14 }, -- pier stump
		},
		Note = "Rim branch tail: one small pier stump on the line from the North Rim's ruined span to the Falls Head abutment",
	}),
```

## 5. Predicted results

All from the unchanged `tools/map_audit_dump.luau` and `tools/map_audit.py`, run on a shadow copy of `src/shared` with the block above pasted in. The baseline dump from the same shadow is byte-identical to `work/map-audit/after/world.json`.

**Empty cells.**

| | Before | After |
|---|---|---|
| Foothills gap (the 76-cell area) | 76 | 41 |
| Same, counted strictly | 76 | 43 |
| Empty route cells, whole map (of 498) | 291 | 252 |
| Largest empty area on the map | 76 | 20 (elsewhere; the gap's largest remnant is 10) |

The audit counts a cell as filled if it holds a fix origin, a block whose part is 40 or taller or 60 or longer (the part's height includes what is buried in the hill), or three blocks of any size. The strict count ignores origins and buried height and asks for real mass in the cell: three of the aqueduct's blocks, or one showing 40 or more above its own ground, or one 60 or longer. Two of the 35 filled cells fail that: (-7500, -4500), one Rim stump, and (-6500, -3900), the tail stump. 64 of the 199 blocks show 40 or more.

Also filled, outside the gap: (-8100, -2900), (-8100, -2700), (-7900, -5500), (-7900, -5300). No cell became empty.

What is left of the gap (41 cells, 13 pieces; the ranges are cell centres): 10 on the Canyon side west of the Kiln Works (X -9500..-8900, Z -3900..-3300), which the line does not reach; 6 between the two sources on the Stair (X -8100..-7900, Z -6500..-5900); 6 south of the Rim branch along the North Rim road (X -7300..-6900, Z -4300..-4100); then pieces of 3, 3, 3, 2, 2, 2, 1, 1, 1, 1. The largest three are open question 1's subject.

What each arm buys (audit re-run with that arm left out; run before the stair was split into one fix per station, the total was 41 both before and after that split):

| Left out | Gap cells | Cells that arm fills |
|---|---|---|
| nothing | 41 | |
| both sources and the divide | 52 | 11 |
| west source and cascade only | 45 | 4 |
| main line | 48 | 7 |
| Kiln leat | 48 | 7 |
| Rim branch and tail | 49 | 8 |
| tail stump only | 42 | 1 |

**Longest empty run per nearby road leg** (longest stretch of the carved road with nothing within 150 studs; sprint 33.6 studs/s; flagged at 45 s).

| Leg | Before | After |
|---|---|---|
| Canyon > Pass Foot | 1,073 st, 31.9 s | 262 st, 7.8 s |
| North Rim > Pass Foot | 972 st, 28.9 s | 321 st, 9.6 s |
| Pass Foot > Rock Steps | 882 st, 26.2 s | 226 st, 6.7 s |
| Rock Steps > Mountain Refuge | 931 st, 27.7 s | 376 st, 11.2 s |
| Rock Steps > Gallery | 912 st, 27.1 s | 473 st, 14.1 s |
| Mountain Refuge > Viewpoint | 982 st, 29.2 s | 587 st, 17.5 s |
| Kiln Works > Pass Foot | 673 st, 20.0 s | 437 st, 13.0 s |
| Far Side > North Rim | 1,090 st, 32.4 s | 877 st, 26.1 s (tail stump; 32.4 s without it) |
| White Pass Foot > Mountain Refuge | 1,063 st, 31.6 s | 969 st, 28.8 s |
| Caravan Descent > Cistern | 695 st, 20.7 s | 618 st, 18.4 s (shortcut 19.5 to 17.4 s) |
| Cistern > Canyon | 720 st, 21.4 s | 651 st, 19.4 s |
| Cistern > Dune Ruin | 1,041 st, 31.0 s | unchanged |
| Cistern > Kiln Works | 516 st, 15.4 s | unchanged |
| Kiln Works > Salt Pan | 478 st, 14.2 s | unchanged |

Longest empty run after, on the legs near the line: 31.0 s (Cistern > Dune Ruin, which the line does not serve; the coverage design's ruined outfall bought 2 s there at the cost of two more road crossings and was dropped). Next: 28.8 s. Map-wide the longest is still 36.2 s (Snow Refuge > Lake Margin). No leg is flagged for an empty run; the audit's one flag is the Colosseum antechamber's short leg, as before.

**The same runs, counting only what shows** (critic pass). The audit takes every fix origin as a sight, and a block by its part's height. With origins left out and a block counted only if it shows 40 or more above its own ground or is 60 or longer, five rows gain less: Kiln Works > Pass Foot 633 st, 18.8 s; Mountain Refuge > Viewpoint 708 st, 21.1 s; Pass Foot > Rock Steps 387 st, 11.5 s; Canyon > Pass Foot 318 st, 9.5 s; Caravan Descent > Cistern unchanged at 695 st, 20.7 s (its gain came from the Castellum's outfall block and first stump, which show 28 and 38 and are 68 and 66-tall parts). Far Side > North Rim stays at 32.4 s, as the table says. The other rows move 5 studs or less. Nothing reaches 45 s on either count.

**Travel times.** No change between zones. No road is moved, narrowed or blocked; the long route is still 16,110 studs (12.0 min walk, 8.0 min sprint). The decks are not counted as routes (open question 2).

Leaving the road for a stop (critic pass: straight line from the nearest carved road to the stop's origin, exact `heightAt`; not walked, and a real path is longer):

| Stop | Nearest road | Studs | Sprint | Walk | Climb | Steepest 10-stud step |
|---|---|---|---|---|---|---|
| E1 Refuge Spring | White Pass Foot > Mountain Refuge | 58 | 1.7 s | 2.6 s | +17 | 38 deg |
| E2 Gallery Spring | Rock Steps > Gallery | 116 | 3.5 s | 5.2 s | +15 | 35 deg |
| E3 Divide House | Pass Foot > Rock Steps | 147 | 4.4 s | 6.5 s | +57 | 32 deg |
| E4 Rim Road Arch | North Rim > Pass Foot | 0 | on the road | | | |
| E5 Bank Tower | Kiln Works > Pass Foot | 158 | 4.7 s | 7.1 s | +13 | 25 deg |
| E6 The Fall | Kiln Works > Pass Foot | 196 | 5.8 s | 8.8 s | +5 | 9 deg |
| E7 Broken Span | Kiln Works > Pass Foot | 148 | 4.4 s | 6.6 s | -12 | 15 deg |
| E8 Knoll Tower | Kiln Works > Pass Foot | 227 | 6.7 s | 10.1 s | +57 | 28 deg |
| E9 Castellum | Cistern > Canyon | 71 | 2.1 s | 3.2 s | +10 | 24 deg |
| E10 Pass Foot Arch | Kiln Works > Pass Foot | 0 | on the road | | | |
| E11 Kiln Tank | Kiln Works > Pass Foot | 109 | 3.2 s | 4.9 s | +6 | 9 deg |
| E12 Rim Tower | North Rim > Pass Foot | 90 | 2.7 s | 4.0 s | +14 | 29 deg |

Stop to stop in a straight line: E3 > E4 339, E4 > E5 332, E5 > E6 363, E6 > E7 477, E7 > E8 238, E8 > E9 648 (7 to 19 s at sprint); E5 > E10 165 (5 s); E10 > E11 994 (30 s); E2 > E3 894 (27 s); E3 > E12 1,458 (43 s); E1 > E3 1,740 (52 s). The last four have runs, drop towers or stair stations between them; the longest stretch of any arm with no block is 213 (west cascade, towers 3 to 4), and the tail stump stands 286 beyond the existing ruined span. E9 to the Cistern altar is 419 (12.5 s).

**Part count.** 199 anchored parts in 50 fixes, which `MapGreyboxBuild` makes into 50 Persistent models. With the 24 existing fixes: 294 parts, 74 models. 138 ground blocks, 61 raised. The three input designs had 82, 124 and 180 boxes in 12, 67 and 16 fixes.

**Checks run on the placed blocks** (real `place()`, exact `heightAt`, footprints sampled every 4 studs):

- No ground block floats. Every ground block shows; the least is 4.0 (a fallen slab at E7).
- Steepest ground under one block: 27.7 (a ravine pier, which still shows 76 on its uphill side).
- Raised blocks clear the drawn ground by 6 or more, except two decks that are meant to meet the hillside: the bank deck's north end and the ravine deck's knoll end sit up to 8 into the slope so the channel reads as coming out of the ground. Each has a 30-long channel wall under the deck just past that end.
- Nearest gameplay point to any block edge: 54 (Kiln Tank's trough to the Founder's Kiln cache); then 81 (the same trough to the Kiln Works node) and 88 (stair stations 9 and 12 to the Mo02 and Mo01 encounter spawns). The test asks for 40 from the origin. Nearest levelled terrain pad: the Founder's Kiln pad, 25 clear of its blend; Qasr Melh's first town pad, 24 clear.
- Nearest existing fix, edge to edge: A4 toll gate 105, D2 watch stump 142, B1 north rim shrine 208. Nearest arena or kit landmark: 309. Nearest cave interior piece: 318.
- E7's fallen deck is west of the line and E8's lean-to is on the tower's west face (asserted on world X; the silhouette design had both mirrored).
- Every ground block is inside its fix's region.

## 6. Acceptance checks for the build

### Lune test (`tools/test_map_greybox.luau`)

Unchanged, the test fails 49 checks on 35 of the new fixes (22 "beside its leg", 27 "ground relief"); it passes all checks on the other 15. With the patch below it passes 1,064 checks, 0 failed, on the shadow copy. `tools/verify_all.sh` runs this test, so the block data, the type change and the patch must land in one commit. Apply the patch from the repo root with `git apply`. The patch:

- for `Line` fixes, the leg limit is 240 (measured worst 230) instead of 120;
- for `Line` fixes, the relief limit applies to the ground under each ground block, at most 30 (measured worst 27.7), instead of 14 under the whole fix;
- the item list gains E0 to E12;
- new, for every fix whose item starts with E: every block that stands on the ground is 12 or more from every road, in a gate fix too (the existing gate rule only looks at blocks 40 or taller); every ground block's centre is inside the fix's region; every block's edge is 40 or more from every gameplay point; a gate's deck clears the road surface by 40 or more;
- new, coverage: each of the 33 gap cells the line fills strictly holds three blocks, or one showing 40, or one 60 long.

Already covered by the existing test for all fixes: no ground block floats, every ground block shows.

```diff
--- a/tools/test_map_greybox.luau
+++ b/tools/test_map_greybox.luau
@@ -47,6 +47,7 @@
 for _, e in O.Edges do edges[e.A .. ">" .. e.B], edges[e.B .. ">" .. e.A] = e, e end
 
 local corners = G.corners
+local LINE_LEG, LINE_RELIEF, ROAD_CLEAR = 240, 30, 40 -- the aqueduct line (fixes with Line = true)
 
 local seen = {}
 for _, f in G.Fixes do
@@ -67,7 +68,7 @@
 		if pa and pb then leg = { { { pa.X, pa.Z }, { pb.X, pb.Z } } } end
 	end
 	local dLeg = leg and segDist(f.X, f.Z, leg) or math.huge
-	check(f.Id .. " beside its leg (" .. math.floor(dLeg) .. ")", dLeg <= 120)
+	check(f.Id .. " beside its leg (" .. math.floor(dLeg) .. ")", dLeg <= (if f.Line then LINE_LEG else 120))
 	-- Off every road (box footprints clear of the carved road by 4), unless it is a gate the road passes through.
 	local minRoad, lo, hi = math.huge, math.huge, -math.huge
 	for _, b in f.Boxes do
@@ -93,7 +94,21 @@
 		check(f.Id .. " off the road (" .. math.floor(minRoad) .. ")", minRoad >= HALF + 4)
 	end
 	-- Ground relief under the whole fix: blocks neither float nor bury (Sink seats them).
-	if not f.OnLandmark then
+	if f.Line then
+		-- a run of the aqueduct steps down a slope, so the limit is on the ground under each block, not under the whole fix
+		local worst = 0
+		for _, b in f.Boxes do
+			if G.lift(b) <= 0.5 then
+				local blo, bhi = math.huge, -math.huge
+				for _, p in corners(f, b) do
+					local h = O.heightAt(p[1], p[2])
+					blo, bhi = math.min(blo, h), math.max(bhi, h)
+				end
+				worst = math.max(worst, bhi - blo)
+			end
+		end
+		check(f.Id .. " ground relief under one block " .. math.floor(worst) .. " <= " .. LINE_RELIEF, worst <= LINE_RELIEF)
+	elseif not f.OnLandmark then
 		-- place() grows each ground block by the relief under it, so a steep site gives tall plinths: 14 at most, 20 for a gate
 		-- the road climbs through.
 		local limit = if f.Straddles then 20 else 14
@@ -110,7 +125,7 @@
 	end
 	print(string.format("%-20s leg %4.0f road %5.0f relief %4.1f nearest %s %.0f", f.Id, dLeg, minRoad, hi - lo, kind, nearest))
 end
-for _, item in { "A1", "A2", "A3", "A4", "A5", "A6", "B2", "B3", "B5", "C1", "D1", "D2", "D3" } do
+for _, item in { "A1", "A2", "A3", "A4", "A5", "A6", "B2", "B3", "B5", "C1", "D1", "D2", "D3", "E0", "E1", "E2", "E3", "E4", "E5", "E6", "E7", "E8", "E9", "E10", "E11", "E12" } do
 	local any = false
 	for _, f in G.Fixes do any = any or f.Item == item end
 	check("fix " .. item .. " has blocks", any)
@@ -142,6 +157,62 @@
 	check(f.Id .. " no ground block floats", not floats)
 	check(f.Id .. " every ground block shows" .. (if buried then " (box " .. buried .. " buried)" else ""), buried == nil)
 end
+local GAP_CELLS = { { -7300, -6700 }, { -7500, -6500 }, { -7700, -6300 }, { -7500, -6300 }, { -7700, -6100 }, { -8300, -5900 }, { -7900, -5900 }, { -7700, -5900 }, { -8300, -5700 }, { -8300, -5500 }, { -8300, -5300 }, { -8100, -5100 }, { -8100, -4900 }, { -8100, -4700 }, { -7900, -4700 }, { -7700, -4700 }, { -8100, -4500 }, { -7700, -4500 }, { -7300, -4500 }, { -7100, -4500 }, { -8700, -4300 }, { -8500, -4300 }, { -8300, -4300 }, { -6700, -4300 }, { -8700, -4100 }, { -8300, -4100 }, { -8700, -3900 }, { -8300, -3900 }, { -8700, -3700 }, { -8300, -3700 }, { -8500, -3500 }, { -8300, -3500 }, { -8300, -3300 } } -- cell centres
+
+-- The aqueduct (items E0..E12). Its blocks are checked one by one, because a run is long and its origin says little.
+local function inBox(f, b, x, z) -- is (x, z) under the footprint of box b
+	local c, s = math.cos(math.rad(f.Yaw)), math.sin(math.rad(f.Yaw))
+	local ox, oz = x - f.X, z - f.Z
+	local lx, lz = ox * c - oz * s, ox * s + oz * c
+	return math.abs(lx - b[1]) <= b[4] / 2 and math.abs(lz - b[3]) <= b[6] / 2
+end
+local function edgeDist(f, b, x, z) -- from (x, z) to the nearest edge of box b's footprint
+	local c, s = math.cos(math.rad(f.Yaw)), math.sin(math.rad(f.Yaw))
+	local ox, oz = x - f.X, z - f.Z
+	local lx, lz = ox * c - oz * s, ox * s + oz * c
+	return math.sqrt(math.max(math.abs(lx - b[1]) - b[4] / 2, 0) ^ 2 + math.max(math.abs(lz - b[3]) - b[6] / 2, 0) ^ 2)
+end
+local cellHas = {}
+for _, f in G.Fixes do
+	if f.Item:sub(1, 1) ~= "E" then continue end
+	local bounds = O.Regions[f.Region].Bounds
+	local placed = G.place(f, O.heightAt)
+	local offRoad, inRegion, clearPts, overRoad = true, true, true, math.huge
+	for i, b in f.Boxes do
+		local p = placed[i]
+		local ground = G.lift(b) <= 0.5
+		-- every block that stands on the ground keeps off every road, in a gate fix too
+		if ground or not f.Straddles then
+			for _, c in corners(f, b) do offRoad = offRoad and segDist(c[1], c[2], roadSegs) >= HALF + 4 end
+		end
+		if ground then
+			inRegion = inRegion and math.abs(p.X - bounds.Center.X) <= bounds.Size.X / 2 and math.abs(p.Z - bounds.Center.Z) <= bounds.Size.Z / 2
+		end
+		for _, q in points do
+			clearPts = clearPts and edgeDist(f, b, q.x, q.z) >= 40
+		end
+		if f.Straddles and not ground and inBox(f, b, f.X, f.Z) then
+			overRoad = math.min(overRoad, p.Y - p.SY / 2 - (O.heightAt(f.X, f.Z) + G.Surface))
+		end
+		-- what a cell needs: three blocks, or one that shows 40 above its own ground, or one 60 long
+		local key = math.floor(p.X / 200) .. "," .. math.floor(p.Z / 200)
+		local hi = -math.huge
+		for _, c in corners(f, b) do hi = math.max(hi, O.heightAt(c[1], c[2])) end
+		local big = (ground and p.Y + p.SY / 2 - (hi + G.Surface) >= 40) or math.max(p.SX, p.SZ) >= 60
+		cellHas[key] = (cellHas[key] or 0) + (if big then 3 else 1)
+	end
+	check(f.Id .. " every standing block is off the road", offRoad)
+	check(f.Id .. " every standing block is in " .. f.Region, inRegion)
+	check(f.Id .. " every block is clear of gameplay points", clearPts)
+	if f.Straddles then check(f.Id .. " clears the road by " .. math.floor(overRoad) .. " >= " .. ROAD_CLEAR, overRoad >= ROAD_CLEAR) end
+end
+-- Coverage: each cell of the foothills gap the line was drawn to fill holds real mass (a fix origin alone does not count).
+local filled = 0
+for _, c in GAP_CELLS do
+	local n = cellHas[math.floor(c[1] / 200) .. "," .. math.floor(c[2] / 200)] or 0
+	if n >= 3 then filled += 1 else print("aqueduct leaves cell " .. c[1] .. ", " .. c[2] .. " empty") end
+end
+check("aqueduct fills " .. filled .. " of " .. #GAP_CELLS .. " gap cells", filled == #GAP_CELLS)
 
 print(string.format("map greybox: %d passed, %d failed", passed, failed))
 if failed > 0 then error("map greybox checks failed") end
```

Not in the Lune test, because it needs the audit: after the build, `python tools/map_audit.py` must report the gap at 41 or fewer and no leg near the line above 31.0 s.

### Renders and Studio stills

Sightlines below are terrain only (eye 7 above the ground at the node, to the block's top); trees and props are ignored, so each is a prediction to confirm, not a result. Distances are to the stop's tallest block, not its origin (row 5: E7's origin is 381 away, its taller stump 425; row 12: E1's origin is 440 away, its spring house 462).

The offline greybox render can make these before Studio: add each row to `VANTAGES` in `tools/blender/map_greybox.py` as (name, stand X Z, look-at X Z). It reads the audit dump, stands a 5-stud player marker at the first point and puts the camera 14 behind it and 4 above its head. It aims 40 above the ground at the look-at point, so a row whose subject stands much higher or lower than that needs its point moved. The Blender rules apply (both skills, `heavy.lock`).

| # | Stand at | Look at | Distance | What to judge |
|---|---|---|---|---|
| 1 | Pass Foot (-8300, -4700) | E4 arch, E5 Bank Tower, E10 arch, E3, leat drop tower 1 | 191, 364, 311, 422, 431 | The junction reads as one work at two sizes. |
| 2 | On the North Rim road under E4 (-8110, -4722) | South along the bank arcade | 0 | 81 clear over a 5-stud player; pier 22 wide. |
| 3 | Deserter Quartermaster's post (-8272, -4806) | E4 | 182 | The arcade is the fight's backdrop, 142 from the nearest crew spawn. Check it does not crowd the fight. |
| 4 | Toll gate A4 (-8474, -4011) | E6 the Fall; the leat stumps | 228; 171 | See the scale check below. |
| 5 | Kiln Works (-8500, -3300) | E11, E8, E7, E6 | 155, 268, 425, 795 | The valley arcade as a skyline; the tank as the reason for the leat. |
| 6 | Kiln road beside E7 (-8388, -3573) | E7 | 78 to the nearest slab | The break reads as a collapse, not as missing data. |
| 7 | Cistern altar (-8100, -2300) | E9, ravine arcade | 419, 693 | The line arrives without standing over the hub. Margin on the far deck is 3 studs: it may be hidden. |
| 8 | Caravan Descent (-7700, -3000) | Ravine arcade, E9, E8 | 434, 454, 634 | The tallest piers side on, with the lower tier. |
| 9 | North Rim (-6700, -4150) | E12, Rim drop tower 2 | 247, 469 | The step from the big module to the kit's ruined span. |
| 10 | Canyon (-9000, -4000) | Leat stumps, drop tower 1, E6 | 361, 559, 752 | The Canyon side sees the system at all. |
| 11 | Rock Steps (-8050, -5600) | Stair tower 12, west cascade tower 3 | 235, 271 | The stair reads as waterworks, not crates. E3 is hidden from here by terrain. |
| 12 | Mountain Refuge (-7750, -6500) | Stair tower 4, E1 | 225, 462 | Margin on the tower is 1 stud: likely needs the camera raised. |
| 13 | Gallery (-8300, -6400) | E2's intake tower | 512 | Margin 4 studs. |

Also: one top-down orthographic of the whole system with roads, and two long elevations (from the west, from the south) with the toll gate and the Summit Temple silhouette to scale.

Before the stills, deal with 12 scatter props 12 or taller that stand inside block footprints (`BiomeDressing` has no keep-out for greybox blocks, and 42 scatter props touch a footprint in all):

| Prop | X, Z | Tall | Inside |
|---|---|---|---|
| Ash_Pine_B | -6789, -4369 | 78 | E12 tower |
| Ash_Pine_B | -7633, -4499 | 74 | Rim B pier |
| Ash_Pine_B | -7249, -4447 | 66 | Rim C pier |
| Ash_Pine_B | -8121, -4742 | 61 | E4 pier |
| Ash_Pine_A | -7876, -4771 | 61 | Rim A pier |
| Ash_Pine_A | -7861, -4751 | 60 | under the Rim B deck, tops it by 2 |
| Ash_Snag_A | -6843, -4406 | 38 | under the Rim E deck |
| Ash_Pine_C | -7608, -4449 | 36 | Rim B pier |
| Ash_Pine_C | -8107, -4787 | 34 | under the bank deck |
| Ash_Pine_C | -8120, -4798 | 33 | under a bank impost |
| Shore_Reeds | -8083, -2720 | 20 | under the Castellum's rim |
| Tide_Boulder_B | -8588, -3512 | 15 | Leat foot pier |

### Scale check

Player 5. Toll gate 81. Summit Temple 160. Vesperhold 330. Ossuary bell tower 343. Monastery 448.

- Bank Tower 114 (120 with cap), the Fall 104, Knoll Tower 90, Castellum 87 (79 for the tank), ravine arcade 142 to the deck's top. All under the Summit Temple, all over the toll gate. The creator asked for Vesperhold-scale landmarks; this is a long thing of middling height, not a tall one.
- **Toll gate.** The gate's top is at Y 321 (the dump's Y for a fix is its base: `tools/map_audit_dump.luau` writes `Y = base`, `Height = top - base`). The Fall's top is at 384, 228 studs east on ground 43 higher, so it stands 63 above the gate in the same view. The leat beside the gate is cut down for this reason: nothing of it within 240 studs of the gate tops 272. If still 4 shows the gate dwarfed, cut the Fall's tower to a 40-stud stump and end the scarp deck one bay short; do not shrink the arcade.
- **Branch proportions.** If stills 1 and 9 show the branches reading as a low viaduct, halve the bay on their standing stretches (about 8 more piers on the Rim branch, 5 on the leat).
- **Water stair.** 16 x 16 towers 42 and 54 tall, 83 to 155 studs apart on the east stair and 187 to 213 on the west cascade. The coverage checker's "row of crates" risk is reduced (towers, not 6-tall basins) but not retired. If still 11 fails, the fix is fewer, larger stations, not more small ones.

## 7. Open questions for the creator

1. **The Canyon side is still empty (10 cells west of the Kiln Works), as are 6 cells between the two sources and 6 along the North Rim road.** An aqueduct has no reason to go to the first, and the other two would need a second line beside the first. The Canyon side is less bare than its count: the Canyon Tomb (facade 96, cliffs 104 and 109 tall) and the Colossal Sword (69) stand among those ten cells, each of which is within 365 studs of one of them, six within 240. Recommendation: accept 41 for the aqueduct and give the Canyon side its own small fix in the next greybox batch (the audit's B and D items already sit there: D2 watch stump, the Canyon gate).
2. **Can players walk the decks?** The bank deck meets the hillside below the divide and the ravine deck meets the knoll, so both can be reached with a jump (their tops stand 4 to 5 above the drawn ground there); the bank run ends at the Bank Tower, 8 above the deck (14 with its cap), and the ravine run at the Castellum's tank, 4 above it (10 with its rim). Falls are up to 142 studs. No fall-damage rule was found in the source (reported by the place design's checker; a grep of `src/` for "fall damage" in the critic pass finds nothing). Recommendation: leave the decks solid and reachable for the greybox review, walk them once in Play, then decide. Nothing in this spec depends on the answer.
3. **Keep the tail stump at (-6480, -3990)?** It is one 12 x 14 stump on the line from the North Rim's ruined span to the Falls Head abutment, inside Amberfall, where the big aqueduct hero was dropped on 8 Dec "as a borrowed beat". It buys one cell (only by the audit's origin rule) and takes Far Side > North Rim from 32 s to 26 s. Recommendation: keep it for the review; it is one fix and deleting it changes nothing else.
4. **Is the whole system wanted, or only the line the audit offered?** The option put to the creator was "a ruined aqueduct line from the Ravine's north rim toward the Pass Foot" (audit, section 6). The Rim branch is that line and fills 8 cells. The two sources, the main line to the Cistern and the Kiln leat go beyond it and fill the other 27. Recommendation: build all of it in grey, since each arm deletes cleanly (the table in section 5), and let the review cut.

## 8. Rejected alternatives

- **Herders' village.** The creator chose the aqueduct.
- **One north to south skyline line (the silhouette design).** 76 to 63. Two blocks were mirrored, 11 of 12 fixes failed the test, the North Rim band was untouched, and a whole flank in one fix made 302-tall parts. Its good parts are kept: the tall main line, the Fall, the ravine crossing, the castellum stumps.
- **One walkable line of six stops from a rim spring (the place design).** 76 to 67, no road crossings. The keeper's ramp did not reach the deck, the data used a field the type does not have, and its outfall stood 105 tall at the Cistern hub. Kept from it: named stops with a reason each, the sluice gate frame, the keeper's lean-to.
- **The coverage design as it stood.** 76 to 48 and the base of this spec, but its 16 x 18 pier under a 14-wide deck was one thin module everywhere, its Rim road arch cleared only about 25, the west neck stayed empty, 67 fixes meant 67 models, and its ruined outfall crossed two more roads for 2 s on a leg outside the foothills.
- **The bank line on X -8030.** The Rim branch leaves the divide across it; a Rim drop tower would stand 44 studs from the arcade. Moved to X -8110.
- **A source at the Amberfall falls head, or a true siphon across the ravine.** The first drags the line through Amberfall after the 8 Dec ruling; the second leaves nothing to see where the map most needs a skyline.

## Assumptions and what was not checked

- Not seen in Studio, not rendered. Silhouettes, sightlines through trees, the look from inside the Deserter fight and deck walkability are all unchecked.
- The ruined span at the North Rim and the abutment at the Falls Head are treated as remains of this same system. That is a reading of two existing props, not canon.
- Names are working labels. No builder is named and no faction is added (`docs/canon/CANON_MAP.md`; there is no `GLOSSARY.md` at the repo root). "Castellum" is Latin and needs a name in the world's own register before it reaches any in-game text; the fixes' `Note` strings are not shown to players.
- The 40-stud road clearance is the toll gate's precedent, proposed here as a rule.
- Scatter keep-out is listed, not solved.
- The generator and the shadow test live only in scratch (`C:/Users/disha/AppData/Local/Temp/claude/s/327337398384/scratchpad/syn`, which a reboot can clear). The rules in section 4 are enough to rebuild it.

## Critic pass (10 Dec 2026, 16:59 AEDT)

Re-run independently on a fresh shadow copy of `src/shared` at HEAD 29d09876, with the block data and the patch taken from this file. Reproduced: the baseline dump byte for byte; gap 76 to 41 (strict 43), 291 to 252 empty route cells, 13 remnant pieces; every row of the empty-run table and of the arm table; 199 blocks in 50 fixes (138 ground, 61 raised); all deck levels and node ground heights; arm lengths and the 8,563 total; the test at 49 failures unpatched (22 leg, 27 relief) and 1,064 passed, 0 failed patched. Every block is inside the map frame, at least 28 from every road outside the two arches, more than 53 from every gameplay point, clear of the terrain pads, 105 or more from the existing fixes and 300 or more from every arena and kit landmark. The data matches the `Fix` type field for field once `Line` is added, and the file passes `luau-analyze`.

Changed in this file:

- Source to outfall was 4,375 (that is to the last stump); it is 4,221 to the Castellum.
- E7 has three spans down, not two: two stumps stand between two standing piers 176 apart. Node table, stop table and the fix's `Note` corrected; no geometry changed.
- Main-line pier spacing is 58.8 to 64.6 and clear span 37 to 43; the two bays north of the road arch are 64.6.
- E3's height is 55 by the table's own rule (49 was over its centre).
- The road sentence said every block but a gate's deck is 28 from a road; the arch piers are 17 and 20, as its own table says.
- The audit's fill rule was misdescribed: it also counts a block by its part's height, buried length included. Added the empty runs counted on what shows; the conclusion holds.
- Nearest gameplay points: 81 was missing between 54 and 88. Added the terrain-pad check.
- "A fix never spans a region line": two decks overhang it by 11 and 2 studs.
- The patch had no file header, so `git apply` refused it; headers added. Noted that `verify_all.sh` needs data, type and patch in one commit.
- The `Line` comment claimed every aqueduct fix carries it; 15 do not. Reworded.
- Open question 2: the Castellum's tank stands 4 above the deck, not 8, and the decks are reached by a 4 to 5 stud jump.
- The dump's Y for a fix is its base: confirmed in the dump script, so it is no longer an assumption.
- Added: the Rim bend node the 1,829 length depends on; road-to-stop and stop-to-stop travel; how to make the 13 stills with the offline render; what already stands on the Canyon-side remnant; open question 4 on scope; a note that "Castellum" is a placeholder.

Not changed, and still open: the scatter-prop list was checked only for props whose centre is inside a footprint (8 of its 12 found that way; the other 4 are edge overlaps). Where a deck meets a tower off square (the scarp runs at the Bank Tower and the Fall, the Rim's last span at the Rim Tower) one corner sits 4 to 5 inside the tower and the other leaves a wedge about as wide open; judge it in the stills. Everything under "Assumptions and what was not checked" still needs Studio or a render.

## Build step 2: stills and the three risks (10 Dec 2026, 19:22 AEDT)

The data from section 4 landed in f597ad42 with three changes: the tail stump at (-6480, -3990) is cut; three decks run longer at a tower end so both corners sit inside an off-square tower; BiomeDressing keeps scatter clear of every greybox block, so the 12 tall props are gone. The renders are headless Workbench in Blender, from `tools/blender/map_greybox.py` in `aqueduct` mode. They are in `captures/aqueduct-greybox-2026-12-10/`: a before|after sheet for each of the 13 stills, the top-down (plain and labelled), the two elevations, and `risk_fixes_before_after.jpg` for the data changes below. Each elevation is clipped to a band: the west one keeps X -8700 to -7950 and the south one keeps Z -4300 to -4950, so the far slope does not hide the line. Two stills moved stand to see past landmark silhouettes: 02 now stands beside the Rim road arch, and 04 stands behind the toll gate.

**Risk 1, the branches as a low viaduct: failed, fixed in the data.** Under the spec, the Rim branch and the kiln leat read as long flat decks on sparse legs; next to the main line in still 01 they looked like a road bridge. Each gap wider than 30 studs under a branch deck now gets a pier, 10 in all: 6 on the Rim branch (RimHead, RimA, RimB three, RimC), 4 on the leat (LeatWest, LeatSouthA, LeatMid two). Each pier is the spec's branch module, 16 × 20 under an 18 deck. Its top meets the deck underside within 0.013 studs; Codex checked this separately. Still 01 now shows an arcade rhythm on both branches.

**Risk 2, the 18 stair towers as crates: failed, fixed by the spec's own fallback.** The 14 water-stair stations read as a scatter of identical 16-stud posts. Now there are 10 stations: 02, 05, 10 and 13 are cut, and each kept station grows from a 16 tower and 18 basin to a 22 tower and 26 basin, at the same heights. Stations 01, 04, 06 and 09 are flagged Line, because the wider footprint crosses ground with more than 14 studs of relief. The 4 west-cascade towers are unchanged. In stills 11 and 12 the stations read as built towers, each with a basin at its foot. They still stand as separate stations; the chutes between them are lost, as the spec intends. Station 03's basin sits 2.6 studs above its tower's ground: it was 1.2 above under the spec, and the ground there is near level. It does not show in any still.

**Risk 3, the Fall 63 studs above the toll gate: passes, no change.** In still 04, taken from behind the toll gate, the gate frames the road and the stepped drop tower and scarp arcade stand to its right as background mass. The two do not compete for one silhouette. The west elevation shows the same order. The fallback (a 40-stud stump, deck one bay short) is not needed.

**Audit after the fixes** (`tools/map_audit.py`, same tool and grid as the 9 Dec audit):
- The foothills gap goes from 76 empty cells to 42, and route cells from 291 empty to 253. No new empty cells. The four cells outside the gap that the spec predicted are all filled.
- The longest empty run is still 36 s sprint (Snow Refuge > Lake Margin, away from the line). Only the Colosseum antechamber leg is still flagged, as before.
- The legs the line serves, as sprint seconds to the nearest thing on route:

| Leg | Before | After |
|---|---|---|
| Canyon > Pass Foot | 30 | 6 |
| North Rim > Pass Foot | 29 | 10 |
| Rock Steps > Mountain Refuge | 22 | 11 |
| Kiln Works > Pass Foot | 20 | 10 |
| Pass Foot > Rock Steps | 20 | 7 |
| Mountain Refuge > Viewpoint | 19 | 11 |

These seconds use the audit tool's measure, which is not the per-leg measure in section 5, so they differ from its table.

**Checks:** `tools/test_map_greybox.luau` passes 989, fails 0; `test_biome_dressing` passes 21,637. verify_all is run in a clean worktree for this data.

**Not checked yet (step 3, Studio):** walking the two +57 road-to-stop climbs, whether terrain water stands at the ravine piers and castellum stumps, and walking the decks for falls and stuck spots.

## Build step 3: Studio Play checks (11 Dec 2026, 06:30 AEDT)

Development place v580; Studio's scripts matched HEAD 78f66da1, which carries the cacbd6ff data (10 bay piers, 10 stair stations). Single client, functional only, Studio unfocused (game time ran at about 0.45 of real time; the walkers time on `DistributedGameTime`, so the slowdown does not read as a stall). Nothing was saved.

**Water at the piers: none.** Terrain voxels were read at 4-stud resolution over each pier's footprint plus 12 studs, from 24 studs below its base to 8 above its top, after terrain finished building. The 9 ravine piers and 4 castellum stumps show 0 water voxels; the terrain around them is Sandstone, Sand and Limestone. The piers stand on bases at y 61 and are buried 8 to 117 studs into the ravine sides.

**The decks: walked once, solid, no fall rule.** Each of the 22 decks was walked end to end once, with the walk order reissued every 3 s, because a Humanoid's walk order lapses after 8 s.
- 18 decks are crossed cleanly, with no stall over 0.25 s. The 532-stud ravine arcade deck takes 23.5 s.
- No walker fell off any deck edge.
- Four stuck spots, three of them deck ends running into the next structure:
  - **E0_ScarpSouth** ends against The Fall's drop tower, which stands 8 studs above the deck. This is the end of the walk.
  - **E0_RimE** ends against the Rim Tower, which stands 6 studs above the deck (its cap is 12). This is the end of the walk.
  - **E10_PassFootArch#3**: the arch's 44 × 10 × 22 upper block (Block4, top 370) sits on the 360 leat deck. A walker on the leat stops 14 studs in, so the leat cannot be walked across the road arch.
  - **E0_RavineArcade#19**, the lower tier at 142–152: piers 1, 5 and 6 run through it to the upper deck and fill its full 26-stud width. Its two ends lie inside piers 5 and 6, so it is two open 38-stud bays either side of pier 1, not one deck. A walker stops at each pier face, and the test's start point fell inside pier 5.

**The road-to-stop climbs: both reached, no stall.** The walker starts on the road and ends 22 studs short of the stop's origin, outside the building.
- **E3_DivideHouse**: 125 studs, 7.1 s, climbing 48.8 studs. The steepest quarter-second step is about 40°.
- **E8_KnollTower**: 205 studs, 9.6 s, climbing 45.4 studs. The steepest step is about 31°.

**Not checked:**
- a player walking by hand, or jumping between decks
- two players
- any frame-rate reading
- the leat beyond the arch block
- whether The Fall and the Rim Tower dead ends read as an end of the route

Scripts: `work/win-134/t/aq_water.luau`, `aq_decks2.luau`, and `aq_climbs.luau` run on game time with 3 s reissue (scratch).

## Build step 3b: the ruling on the four stuck spots, and the re-walk (11 Dec 2026, 08:05 AEDT)

The orchestrator ruled on the four stuck spots.
- The Fall and Rim Tower ends are **by design**: the deck walk now expects a stop at each tower face.
- The Pass Foot arch is a **fault**, fixed in 7324a21b. The 44 × 10 × 22 attic sat across the leat. It is now two 44 × 10 × 4 parapets on the deck edges, at dz ±9, with a 14-wide channel between; the span under the deck is unchanged. test_map_greybox passes 989/0, test_biome_dressing passes 21,665/0, and verify_all passes in a clean worktree.
- The ravine lower tier is **structure, not a route**. It is taken out of the deck walk and tested as bays.

Re-walk run on v580, which held 7324a21b (the sync dry run showed 0 scripts differing). Single client, unfocused, timed on game time. Nothing was saved. Jump height is 7.2 studs, and the game has no fall damage (no code in `src` handles a landing).

**Ways back from the two tower ends**, found by raycasts along the deck from the tower face. A walk-off means the ground beside the deck is within 3 studs.
- **The Fall (376):** no walk-off on this level. The deck runs on 344 studs back to where it ends, with a 58.5 drop off that end. Ground beside the deck is 86 below at the tower face; the smallest drop over the side is 16, at 332 back.
- **Rim Tower (418):** no walk-off. The deck ends 70 back (the fallen spans), with a 45.7 drop. Ground beside the deck is 43.5 to 49.5 below.
- With no fall damage, a player who walks out to either end drops off rather than retracing.

**The leat across the Pass Foot arch:** crossed with no stall. The walker from the Leat Head goes over the arch between the parapets and on to the end of the first Leat West deck. It drops off the next gap (the two fallen spans, as built) at x −8446 and lands 54 below. The far deck walks to drop tower 1 and stops at its face (x −8586.8 against a face at −8587.4), which is the expected tower-end stop.

**The ravine lower tier (two bays, 142–152, roofed by the upper deck at 194):**
- **From the ravine sides: not reachable.** Ground 15 to 30 studs out from either bay is at 58 to 107, at least 45 below the tier.
- **From a pier: not reachable.** The pier tops and imposts are covered by the upper deck.
- **From the upper deck: reachable.** A player who steps off the edge and steers back under lands on either bay. The drop is 54.
- **Getting off:** walking off the side lands on the ravine floor, 90 below (bay at −30) or 76 below (bay at +30), at full health. The 42-stud roof is beyond the 7.2 jump, so the only way off is down.
- **Neither bay is a trap**, so no openings in the piers are needed on this evidence.

**Jump pass** (jumps scripted on stalls, not keyboard input):
- **The Fall:** a jumping walker climbs onto The Fall tower's top (384, 8 above the deck) and stands there. From there the only way down is to drop.
- **Rim Tower:** the jumping walker cannot get onto the tower: the 30-wide cap overhangs the 22-wide shaft at 6 to 12 studs above the deck. It glanced off the 18-wide deck and fell 41 to the ground below, at full health.
- **Pass Foot arch:** jumping all the way, the walker crosses in 3.9 s. Jumping at a parapet reaches 369.3 against its top of 370, so a player cannot get onto the parapets.

**Not checked:**
- keyboard play by a person
- two players
- frame rate
- how a player reaches the 376 level or the Rim branch decks at all
- whether standing on The Fall tower's top should be allowed. Answered 12 Dec (orchestrator, on the creator's word): allowed, since there is no fall damage. The art pass gives it a paved top and its inlet arch.

## Next: the art kit

The masonry kit that replaces these blocks is planned in [aqueduct-kit/KIT_SPEC.md](aqueduct-kit/KIT_SPEC.md) (12 Dec).

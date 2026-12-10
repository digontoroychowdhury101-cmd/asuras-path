# Bellwood look test card: before (Studio single client, 10 Dec 2026, about 20:24)

canon-world item 1 (docs/reference/creator-videos-2026-12-10/02_world_look.md). The probe is
tools/studio_probes/bellwood_look_card.luau. It places a 6-stud Slate block (rgb 150), a grey ball (128) and a white ball
(240) on open Grass east of Bellwood at (-3215, 131, -2125). The parts exist only on this client, in Play memory. A low
camera, 3 studs up and 22 back, looks along the bisector of the block's sunward face (30 deg off the sun) and its far
face (120 deg off). The clock was 12.54 in a Clear Bellwood weather slot. Nothing was saved. HUD hidden, FOV 70,
viewport 1274x623.

The spot from the server's raycast search, (-3040, -2125), put the camera inside client-only foliage dressing, so the card
moved to a spot that is clear on the client.

## Readings (tools/look_readings.py)

`python tools/look_readings.py bellwood_card_before_1254.jpg --lit 565,250,630,360 --shade 650,255,715,360`

| Reading | Before | Pilot target (item 2) |
|---|---|---|
| Frame mean luma | 58.8 | 140 to 170 |
| Frame mean HSV saturation | 149.2 | at least 95 |
| Block lit face (left): luma, saturation, hue | 66.7, 85.7, 65 deg | |
| Block shade face (right): luma, saturation, hue | 32.4, 106.4, 93 deg | hue 225 to 245, more saturated than the lit face |
| Shade/lit luma ratio | 0.49 | 0.50 to 0.70 |

The shade face is olive-green, not blue-violet. The frame is dark mainly because a cliff and a canopy fill the left third.
Saturation already passes because the grass is strongly yellow-green. The "after" must reuse this camera and clock.

## After: Bellwood pilot 9aa812c2 (Studio single client, 11 Dec 2026, 03:19)

Same probe, spot, camera and boxes; clock 12.55, Clear. Place v580 with EnvironmentProfiles at HEAD. Nothing saved.
`bellwood_card_after_1255.jpg`; the two side by side, with the boxes drawn, in `bellwood_card_before_after.jpg`.

| Reading | Before | After | Target |
|---|---|---|---|
| Frame mean luma | 58.8 | 77.5 | 140 to 170 (miss) |
| Frame mean HSV saturation | 149.2 | 132.3 | at least 95 (pass) |
| Block lit face: luma, saturation, hue | 66.7, 85.7, 65 deg | 93.7, 33.4, 216 deg | |
| Block shade face: luma, saturation, hue | 32.4, 106.4, 93 deg | 63.9, 86.1, 221 deg | hue 225 to 245 (4 deg short), more saturated than lit (pass) |
| Shade/lit luma ratio | 0.49 | 0.68 | 0.50 to 0.70 (pass) |

The shade now reads cool, but so does the sunlit face (hue 216, saturation 33): the sky fill outweighs the warm sun on
the lit face, so the warm/cool split is weak. The frame is still dark, mostly from the cliff and canopy on the left.

In the Underhall the same fill lifts the cave: the sconce wall went from luma 36.7 to 68.2 and reads blue-grey
(`../studio-sconce-glow-v2/underhall_sconce_wall_before_after_pilot.jpg`). The wide oculus view still reads dark.

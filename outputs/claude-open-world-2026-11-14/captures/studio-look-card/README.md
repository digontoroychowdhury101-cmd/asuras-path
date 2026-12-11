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

### Surfaces sampled (no bark)

The hero tree is out of frame on this card, so no reading touches its bark (its saved-place bark renders through the
wrong UV set and reads too dark until the re-upload). Lit and shade boxes sit on the Slate block. Frame luma covers grass,
the dirt path, the cliff, small pines, a canopy edge and sky. Re-read on the same stills with other surfaces only:

| Box | Before | After 9aa812c2 |
|---|---|---|
| Dirt path, sunlit (720,420 to 1150,600): luma, saturation, hue | 52.1, 193.8, 32 deg | 70.0, 153.2, 30 deg |
| Cliff stone in shade (330,60 to 700,220): luma, saturation, hue | 18.5, 142.9, 89 deg | 39.6, 68.2, 138 deg |

Pass 2 keeps these surfaces and does not lift the scene to make the tree read.

All pass-1 stills came after Begin Journey and Confirm (both MCP clicks, before each card or Underhall camera). Client
readouts at capture time show game lighting, not the title's: before card clock 12.55, Ambient 78,92,70, OutdoorAmbient
126,140,112; after card clock 13.13, Lighting effects only CB_ColorCorrection, CB_Bloom and CB_Atmosphere (no AsuraTitle
effects); Underhall after, clock 14.84, Ambient 96,108,150, OutdoorAmbient 150,165,210.

### Depends on the temple map fix

If the Bellwood fork's finding holds (temple Color maps saved linear, not sRGB, so about 38 percent dark), two settings in
`src/shared/EnvironmentProfiles.luau` were tuned against dark temple textures. Both are left as they are until corrected
maps and the creator's stair reference can be judged side by side:

- the Bellwood basin lift in compose (`basin > 0`: ExposureCompensation +0.2, OutdoorAmbient x1.35, Ambient x1.2);
- the Forest grade from this pilot (`CB_ColorCorrection` Contrast 0.1, Brightness 0.02).

Scene brightness is not lifted in pass 2 for the same reason; card luma is kept as reference only.

## Pass 2 (Studio single client, 11 Dec 2026, 06:41 to 06:54)

Place v580, EnvironmentProfiles at 9ad3c54c (the Ambient back to 78,92,70, cool fill in OutdoorAmbient only; the sync
dry run found no difference). Begin Journey and Confirm clicked first; every card asserted that Lighting has no
AsuraTitleSky, AsuraTitleBloom or AsuraTitleGrade. Viewport 1914x812 this time, so card boxes are read on the centre
1660x812 crop (the 1274x623 view at the same vertical field of view). Nothing saved. Luma is reference only: the
temple maps may be saved linear (see above), and no reading is on the temple or on bark.

| Card | Lighting at capture | Frame luma | Block lit face (luma, sat, hue) | Block shade face | Shade/lit |
|---|---|---|---|---|---|
| Clear 12.54 (`bellwood_card_pass2_base.jpg`) | Amb 78,92,70, OutAmb 150,165,210, ColorShift_Top 255,244,214, Brightness 2, exposure 0 | 77.9 | 94.8, 35.5, 217 deg | 65.2, 87.0, 221 deg | 0.69 |
| Clear 12.54, ColorShift_Top 255,215,160 (live override) | as above | 76.1 | 94.2, 39.0, 223 deg | 69.4, 87.4, 222 deg | 0.74 |
| Overcast 12.57 (`bellwood_card_pass2_overcast.jpg`) | Amb 73,86,66, OutAmb 141,155,197, top 237,233,217 | 69.6 | 83.9, 57.9, 222 deg | 61.1, 94.1, 224 deg | 0.73 |
| Clear night 23.58 (`bellwood_card_pass2_night.jpg`) | Amb 84,100,142, OutAmb 106,126,170, top 150,175,235, Brightness 1.3, exposure 0.52 | 34.3 | 45.0, 154.8, 222 deg | 41.4, 163.2, 222 deg | 0.92 |
| Open ground, clear 12.54 (`bellwood_open_ground_pass2.jpg`) | as the base card | 77.5 | sunlit grass 92.9, 209, 63 deg | shaded grass 33.0, 219, 77 deg | |

**Warm key.** The block's "lit" face is a vertical face under a noon sun about 70 deg high, so the sky fill outweighs the
sun on it and it reads cool whatever the sun colour: warming ColorShift_Top to 255,215,160 moved it 217 to 223 deg and
cost the dirt path 6 luma. Surfaces that face the sun read warm already. The white sphere's top was 48, 44 and 45 deg
(before, pilot, pass 2), and the sunlit path 32, 30 and 29 deg. The pilot's change shows on the sphere's underside,
which went from olive (77 deg) to cool (213 deg). So the warm/cool split is in place: sun warm, shade and sky fill cool.
The key was not changed; the block face is the wrong probe for sun colour at noon.

**Luma.** The open-ground frame reads the same as the card (77.5 against 77.9), so the card's position is not what
holds luma down. No lift was tried; that decision waits for the corrected temple maps.

**Night and overcast.** Night reads moonlit blue and legible (white sphere peak 170, nothing crushed); overcast is
flatter and dimmer than clear, with softer shadows. Neither looks broken.

Sheets: `bellwood_card_three_up.jpg` (before, pilot 9aa812c2, pass 2; the pass-2 panel is the centre crop scaled to
1274x623, so its framing differs slightly) and `bellwood_pass2_states.jpg` (overcast, night, open ground).

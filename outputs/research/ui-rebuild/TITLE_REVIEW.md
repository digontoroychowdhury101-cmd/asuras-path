# Title screen visual review, 4 December 2026

## Verdict

- Alive and smooth, not yet stunning. After 4 s the field moves without pops, seams or black frames.
- The title block and menu sit on the brightest zone of the frame. By estimate the unfocused menu line has almost no contrast with its background.
- The loading-to-title handoff has one hard step at 1.97 s, which the code does not explain.

## Method and limits

- I could not view images or video. Measurements come from decoding the MP4 at native 30 fps (900 frames, 1904x800) and from the still JPG, using numpy and PIL in the scratchpad.
- The clip is 30 s, not the 14 s in the brief.
- Torii, pampas, mountains, leaves and horizon are not judged, because I could not see them.

## 1. Composition and hierarchy

- The brightest zone (luma about 190 to 237) spans roughly 23 to 44% across and 18 to 50% down. The title block spans 8 to 37% across and 28 to 53% down, so the two overlap.
- The sun, not the name, sets the focal point.
- The torii should sit in the right third. Its silhouette cannot be confirmed from numbers.

## 2. Legibility

Estimated against the block's mean luma (about 158), not local pixels.

| Element | Colour | Est. contrast |
| --- | --- | --- |
| Name, 66 pt | white | about 2.7:1 |
| "Begin Journey" (focused) | Ivory | about 2.1:1 |
| "Settings" (unfocused) | Muted | about 1:1 |

- The wash (`TitleScreen.luau` lines 54 to 56) is about 48% opaque at the block's left edge and 15% at its right, so it fades where the text sits.
- The still's brightest pixel is 237 of 255. Either the name is not at full strength in this capture, or the tone curve caps it. I cannot tell which.

## 3. Motion

- After 4.0 s the largest frame change is 1.4 luma units (0 to 255). There are no pops or seams.
- Mean luma drifts from 98 to 93.5. That is slow darkening, not flicker.
- From about 4 s every other frame repeats, so the capture runs at about 15 fps. It does not show the game's own rate.
- Leaves, gust, horizon and field edge are not confirmed.

## 4. Loading-to-title transition

| Time | Event |
| --- | --- |
| 0.00 to 0.70 s | Static at mean 91.7 |
| 0.73 to 1.27 s | Brightens to 119.9 in steps |
| 1.27 to 1.97 s | Held near 120, the brightest part of the clip |
| 1.97 s | One-frame step down to 98.0 |

- No black frame occurs. The minimum mean is 91.7.
- The 1.97 s step is a hard cut or flash, not a dissolve.
- `Loading.client.luau` line 125 lifts the veil over 2.4 s, and line 129 fades the loading text over 0.7 s. The capture matches neither.

## 5. Placeholder and cheap signals

- Nothing in the numbers reads as placeholder. The menu is plain 26 pt text with a gilt hairline on focus.
- The 237 ceiling may make the frame look washed out. I cannot judge that by eye.

## Top 5 fixes

| # | Fix | Where on screen | Why | Likely owner |
| --- | --- | --- | --- | --- |
| 1 | Raise the wash across the block's right half, and brighten the unfocused menu colour or strengthen its stroke. | Menu lines, about 43 to 53% down | Unfocused line is about 1:1 | `src/client/Controllers/TitleScreen.luau` (wash lines 54 to 56, Muted line 88) |
| 2 | Move the sun glow or the framing away from the text, or darken the glow behind the block. | Brightest zone, 23 to 44% across | The glow sits behind the title | `src/loading/TitleScene.luau` (sun, Lighting, exposure); `TitleMotion.luau` if the camera moves |
| 3 | Deepen the name's stroke or add a shadow, and confirm full white. | Name, 28 to 36% down | About 2.7:1 and a 237 peak | `src/client/Controllers/TitleScreen.luau` (line 62); `TitleScene.luau` (exposure, grade) |
| 4 | Replace the 1.97 s single-frame step with a tween, and join the 0 to 2 s brightening to one curve. | 0 to 2 s | Hard step, and veil timing does not match the code | `src/loading/Loading.client.luau` (lines 125, 129 to 135) |
| 5 | Confirm drift and gust update every frame at the player's rate, and re-record at a fixed rate. | Whole clip, from 4 s | Frames repeat in pairs, so the capture may be limited | `src/loading/TitleMotion.luau` (render loop, about lines 195 to 220) |

Fix 5 is a check, not a visual fix.

## Not judged

- Torii, pampas, mountains, leaves, sky, horizon, field edge and the audio track.
- Menu hover, the Settings panel, and whether the name reaches full strength in Play.
- Single-client and multiplayer results.

## Orchestrating session's check of the still (by eye)

I looked at `captures/title_playcheck_2026-12-04.jpg` directly.
- Agreed: "Settings" in muted ivory is barely readable against the sun's glow, and "ASURA'S PATH" holds only because of its stroke.
- The torii sits small in the right third, against the hazy ranges, and reads as a clean silhouette.
- The pampas foreground is soft and warm. No field edge or hard horizon is visible in the still.
- Fixes 1 to 3 (the text against the sun) are the next title work. Fix 4 (the 1.97 s step) needs a frame-by-frame look in Studio before anyone changes `Loading.client.luau`.

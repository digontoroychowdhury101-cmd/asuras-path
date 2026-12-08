# agy readability review of the second video

8 Dec 2026, 12:45 to 12:48 AEDT. agy (Gemini, through one agy-worker in slot 2) watched `work/styl-vfx/video2/wob-37904000035.mp4`. That video is 6.43 s at 1904×800, has a default avatar, and is kept out of git. agy also viewed `captures/readability-samsung-galaxy-a06-q01-tone/contact_sheet.png`. The notes below are agy's, summarised; the recommendations are styl-vfx's.

## Limits of this review

- agy sampled the video at 1 frame per second (00:00 to 00:05), so the timings are only approximate.
- The two hit moments fall between its samples: the slam at about 1.5 s and the wave front reaching the player at about 4.6 to 4.8 s. The 60 fps hit timing comes from the Studio measurements in RECIPE.md, not from this review.
- The video predates the grass fix (ad2f39d). It shows the old bright fill, and it has no basalt or clay. The contact sheet also predates the fix. The new (255, 72, 60) fill has not been reviewed by eye yet. Queue item 20's re-capture is for that.
- agy reported that `--mode auto` is not available on this account, so it ran in its default mode.

## Verdict

**PASS WITH ISSUES.**

| Telegraph | Where it lands | When it lands |
|---|---|---|
| Ground slam | PASS | PASS |
| ColossalHammer wave | FAIL | FAIL |

On the slam, the place and the moment both read. On the hammer wave, agy could not tell where the wave started or when its front would arrive.

## Notes, with timestamps

**Ground slam, on sand, dark fill**
- 00:00: the place reads at once from the outlined ring.
- 00:01: the moment reads as the crimson fill closes on the ring. The warning feels about 1 to 1.5 s long, enough to dodge.
- The ring and fill read at a glance at the mid, late and impact stages.
- The onset frames are faint on sand and on snow: the low-opacity centre nearly vanishes, so only the ring shows.

**ColossalHammer wave, on grass and sand**
- 00:02: the far ring appears on grass.
- 00:02 to 00:03: a curved fill comes in from the right and nearly reaches the far ring by 00:03.
- 00:04: the pale front is close, coming from the right.
- 00:05: the front has passed the far-left edge.
- There are more than 2 s of warning in total. But the ring edges are off screen, so the front's arrival is hard to judge before 00:04.
- From 00:03 to 00:05 the red fill covers about 70% of the view and hides where sand meets grass. The grey player stays visible.
- The front is cream, about the colour of bare sand. It shows only because the red fill is still behind it.
- 00:03: the red fill merges with the red outer ring near the horizon.
- 00:01 and 00:04: the outer ring looks peach, which echoes the wave's own colour.

**Contact sheet, old bright fill**
- Clay is weakest: the onset dot and the ring sink into the red-brown ground. It reads only at the late and impact stages.
- Grass is dim at onset but reads from mid to impact, and in the player view.
- Basalt loses the black ring border at onset, then reads strongly from mid onward.

**What confuses**
- The slam teaches that the fill reaching the ring means damage now. The hammer breaks that rule: the whole floor stays red while the real danger, the front, travels through it.

## Recommendations (styl-vfx)

These are visual changes, so they need no change to the timing contract. Make them in the prototype's `RobloxDraw`, then re-capture.

1. **Hammer: draw the danger, not the disc.**
   - During the active phase, clear the fill behind the front instead of dimming it to 40%.
   - Draw the front band as the only bright element, in a colour that is not sand, such as the bright red with a white core.
   - Before the front starts, mark the origin with a small solid disc at the boss's feet, so players know where the wave comes from.
2. **Onset contrast.**
   - Raise the onset fill floor (the `Base` value) on light ground, so that the first frames show more than a ring.
   - Thicken the onset ring edge on clay and basalt.
   - Check these against the item 20 phone captures before choosing numbers.
3. **Hit frames.** If an eye check of the hit frame is wanted, send agy stills at 0.1 s steps around 1.5 s and 4.7 s instead of the video.

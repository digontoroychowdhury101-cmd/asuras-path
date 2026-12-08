# agy critique of turn c19, with Combat's check

9 December 2026. agy (Gemini 4 Neon High) read two frame strips, 30 JPEGs each at 5 frames a second: `m1_05_stair_deserters.mp4` from 8.0 to 13.8 s and `titan5.mp4` from 12.0 to 17.8 s.

## What was and was not critiqued

- Three runs that gave agy the mp4 clips ended at their 9 to 12 minute caps with no output (03:54 run of eight clips, 04:07 run of four, 04:20 run of one). A test at 04:30 showed agy opens a still from the same folder in about 20 s, so it stalled on the video. The fourth run, frames only, answered in under 7 minutes.
- So there is no audio in this critique: hit sounds, hit-stop and timing are not judged.
- `trails.mp4`, `sun.mp4`, `m1_04`, `m1_06` and `titan4` were not critiqued. The trail colours and the silhouette pose rest on the probe readings in `README.md`.
- The m1_05 window missed the fighting: the quartermaster falls at 8.4 s, so agy saw no swing. The six server strike rows for that probe (five Hit or CounterHit, one Block, all contact) stand unchecked by video.

## Combat's check of agy's points

| agy says | Check against the server rows and the test setup | Verdict |
| --- | --- | --- |
| No swing visible in 8.0 to 13.8 s | The window began as the fight ended. Not a whiff: the rows show contact on every Light | Window missed, no reading |
| No spark, flash, flinch or foe health change on the kill | Only the fall and fade were in the window, so hit feedback on a living foe was not seen | Not judged |
| The Titan's empty boss bar stays up and overlaps the quartermaster's banner and the ledger title | True in the frames. In this Play I had fought the Titan and then moved the player away by script, so the bar may be left over from that. Whether it clears when a player walks away from him is not tested | For the HUD owner, unconfirmed as a real path |
| The boss jumps position at 15.6 to 16.0 s | The server root never moved faster than 17.3 studs/s, and the client's largest step was 3.7 studs. A QA script moved the player round him every 10 s in this clip, so the jump is the camera's, not his | Not supported |
| "PERILOUS, AIR GLIDE" does not match what he does | The banner names the player's answer, not the boss's move. It showed at 15.0 s with the WorldTremor Telegraph, and the wave rings began at 16.6 s, which is the cue's 1.5 s lead | Timing matches the cue; the wording can be misread |
| The first ring is cut off at both screen edges and then is a thin dim line | Likely: the ring is 240 studs in radius, so a player inside it sees a short arc. Rings showed at all only because this clip lifted them to the floor | For the effects owner |
| He glides closer with frozen limbs and a flat foot at 13.2 to 14.0 s | This Play predates his clips being written into Development, so he played a fallback. The Titan session's rerun with its clips replaces this | Out of date |
| The hall is so dark that he is nearly invisible | True in the frames | For the Underhall's lighting owner |

## agy's text

SET 1 (m1_05, 8.0–13.8 s)
1. No player sword swing is visible. From 8.0–11.0 s the sword stays fixed up-left and stamina stays 100/100; at 11.2–13.8 s the player is frozen hunched by a chest. The grey foe dies at 8.4 s ("THE QUARTERMASTER FALLS", essence 2300 to 3450, falls 8.6 s), so any blow landed before 8.0 s or between 0.2 s frames; unsure if a swing occurred in 8.0–8.4 s.
2. Unsure; no swing is visible (at 8.6 s the static blade overlaps the falling corpse).
3. Visible: collapse (8.6–9.8 s), fade-out (10.0–10.4 s), defeat banner, essence jump, loot text. Missing/weak: no spark, flash, trail, flinch, camera shake, or foe HP change; tall grass blocks the clash.
4. Grass and HUD hide legs, knees, and feet in all frames (unsure on knee bend and foot sliding). The player's arm (11.2–13.8 s) bends normally at the elbow without stretch or detachment, though static. The grey foe falls as a rigid block without visible joint bends.
5. Yes. A stale empty boss bar ("CAIRN / The Unwoken Colossus") stays stuck across 8.0–13.8 s. "THE QUARTERMASTER FALLS" (8.4–11.4 s) and "STAIR TOLL LEDGER" (11.6–13.8 s) overlap Cairn's bar and subtitle. Loot text (8.0–10.8 s) crosses the player's torso.

SET 2 (titan5, 12.0–17.8 s)
6. Ring 1 (15.0–15.6 s): bright yellow-gold around boss/hall at 15.0 s, cut off at both edges, then a dim thin line behind the pillar (15.2–15.6 s); poor warning. Ring 2 (16.6–17.8 s): bright yellow-gold segmented ring expanding from under the boss to the player's feet, plus a small Ring 3 under the boss at 17.8 s; clear contrast, but reads as an active wave, not an advance warning. "PERILOUS — AIR GLIDE" (15.0–16.6 s) mismatches boss action: he stays frozen behind the pillar (15.0–15.6 s), jumps far away (15.8–16.0 s), never glides, and Ring 2 starts as the banner fades.
7. Turning: negligible in 12.0–15.6 s; unsure in 16.0–17.8 s (too dark/distant). Walk: glides closer (13.2–14.0 s) with frozen limbs and flat foot, then freezes at the pillar (14.0–15.6 s). Position jump: yes, abrupt jump across 15.6–16.0 s. Limbs: jointed stone segments without detachment/stretch at 13.2–15.6 s, though static; unsure in motion due to darkness.

8. Top three issues:
1) Broken telegraph and position jump (Set 2, 15.0–16.6 s): PERILOUS banner mismatches a frozen-then-snapping boss and cut-off or late rings.
2) Darkness and gliding walk (Set 2, 12.0–15.6 s): near-invisible boss slides without stepping.
3) Stale, overlapping HUD (Set 1, 8.4–13.8 s): empty Cairn bar collides with defeat and discovery banners while grass obscures combat.

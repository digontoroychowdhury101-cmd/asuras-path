# Studio item 19b: one mainline duel, and a single-client clip for a video critique

8 Dec 2026, 12:36 to 12:49 AEDT. Studio `e968921f`, Development place, nothing saved. Player ids are redacted.

Build: mainline `7b16b4a2` (git-archive snapshot, 0 scripts differ on sync). Digest 396 / 5,856,165 / 607091011 before Play and after cleanup. Duel harness `1b359c88` from `claude/combat-systems-8be57a`.

## Two players (`duel_mainline_*`)

Ran, functional only, paging-bound. `heavy.lock` 12:41:00 to 12:42:40; the duel 12:41:05 to 12:42:35.

- 12 of 13 checks pass. The challenge was accepted on the first try and both duelists reached Fighting. The aimed Light hit, the same Light aimed 35 degrees aside whiffed, and the air-light check passes.
- B's client dodge, cued at A's heavy windup, avoided the strike 3 of 3. Each time A's heavy whiffed: the dodge left its reach. There was no Evade and nothing was paid.
- The harness pressed the Light only after a paid Evade, so that row is empty. **The real-client gap at the press is still unread.**
- B's client deflect failed: 0 of 4 parried, and B was hit twice.
- Paging: page-ins a second median 41,744, p95 92,977, max 165,039; available memory min 0 MB, median 334 MB. Cues timed against the windup are not trustworthy at that load, so the dodge and deflect outcomes say little about the rules.

The harness now presses the Light after an unpaid dodge as well and labels the row paid or unpaid.

## Single client, for the video (`single-client_clip_*`)

Not a measured run: a verify_all held `heavy.lock` while it recorded. Play from 12:43:33, opening flow driven through the Studio MCP, player list and name tag off, Studio focused. 30 s recorded from about 12:46 (the capture stops at 30 s, so the last guard exchanges may be cut). Five frame gaps over 100 ms, worst 312 ms.

Forced heavy, side dash, three trials a cell, the same server-pushed dash as item 19 (timing only):

| Foe | Light at the cancel point | Light when the dash ends |
| --- | --- | --- |
| Oath-Bound Monk (Hanging Palm) | CounterHit 2 of 3; one press came while still dashing and did not start | CounterHit 2 of 3; 1 whiff at 6.6 studs |
| Unrelieved Guard (Dao heavy) | CounterHit 2 of 3; 1 whiff at 6.3 studs (the heavy had missed the player) | 0 of 3; whiffs at 9.1 to 11.2 studs (the heavy missed the player each time) |

The clip itself (`take1.mp4`, 23.7 MB) is kept in the ignored scratch folder `work/item19/clip/`, not in the repository. Five stills were checked for the account name before it was sent for critique; none shows it.

## Video critique (agy-worker, Gemini)

The creator asked on 8 Dec that every combat Play check gets a video and an agy-worker critique. Full text: `agy_critique_single-client_clip.md`.

How it was made: `gemini-4-neon-high` through agy. The first run (12:49 to 13:35) hit agy's 45-minute timeout and wrote nothing. The retry, capped at 12 minutes, wrote the critique. agy read the clip as 30 frames, one a second, plus the full audio track. Anything shorter than a second (hit-stop, camera shake, foot slide, limb pops, the exact contact frame) it marks unsure.

What it says, with the server rows beside it:

| Question | agy's critique | Against the server rows |
| --- | --- | --- |
| Does the dodge read? | No. The stance barely changes, there is no trail, dust or lean, and the camera does not follow. The on-screen text carries it. The monk is a dark shape in a dark forest (0:15 to 0:22), so his palm strike cannot be seen missing. | The probe's dash starts about 0.2 s late and the body moved 0.0 to 2.6 studs before the press at the cancel point, so there was little travel to see. A real client's dodge was not recorded. |
| Does the Light land? | Monk: lands at 0:16, 0:18, 0:21; whiffs at 0:20, off to one side by 1.5 to 2 sword lengths; 0:12, 0:14 and 0:23 show COUNTER text with no hit. Guard: hit sounds at 0:26 to 0:29. | Monk: 4 counter-hits and 2 misses of 6, so agy missed one landed hit. The 0:20 miss matches the whiff at 6.6 studs, inside the thrust's 8.0 reach: it missed by direction, not range. Guard: 2 counter-hits of 6; agy counted hit sounds, and some of those are the guard blocking. |
| Hit feedback | Sound is clear but is the same metal clang on the unarmed monk as on the armoured guard, with no counter sting. Sparks show on some hits only (0:18, 0:29). Foe flinch, camera punch and hit-stop are weak or unseen. The health bar loses a thin sliver with no drain trail. The COUNTER text is small and pale, and appears on a clean evade when no hit follows. | The server did put the foe in Hitstun on the landed counters. The callout on a paid evade is the evade's, not a hit's. |
| Limbs | No detached or stretched limbs. The player's sword arm is held out stiffly in the same pose across six frames. Foot slide and sink are unsure at one frame a second. The monk's limbs cannot be seen in the dark. | Not something the rows measure. |

agy's three changes, in its order: make the dodge readable (a lean, a trail, light on the monk); keep the thrust after a dodge on target and show COUNTER only for a landed hit; give a landed counter a foe flinch, a sound that fits the target and a health-bar drain.

Limits of this critique:
- It is one model's reading of 30 stills and the audio. It was not checked frame by frame here.
- The clip is the probe's scripted input with its late dash, recorded while a verify_all ran.
- The clip shows the game's dressed fighter with the account name hidden. Whether any part of the account's own avatar shows through was not checked. A clip from a two-player test client avoids the question.
- For limbs and hit-stop, agy needs more than one frame a second: a slowed clip or a strip of frames around one exchange.

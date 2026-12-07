# Reference recording: timestamped breakdown

Source: the creator's screen recording of 6 Dec 2026 (`Screen Recording 2026-12-06 161824.mp4`), 1:15.0 to 1:55.0, read from 21 contact sheets and 401 single frames at 10 frames a second (`work/combat-ref-frames/`, not in git).

**Who read it.** A fresh Opus reader with no view of the code (review log run 2b), 8 Dec 2026, 01:14 to 01:25 AEDT. agy returned nothing on two tries, so this is a stand-in and not the different-model review the master prompt asks for. agy gets the same material again when its quota is back.

**Limits.** Timing is plus or minus 100 ms. No audio. No input overlay, so which button the player pressed is inferred from sparks and health. Distances are estimates from 960 px frames. The reader judged the footage to be another studio's game used as a reference, not Asura's Path. Nothing here is copied from it: the numbers below are used as yardsticks for our own rules.

Each line is marked V (visible in a frame), M (counted from timestamps) or I (the reader's inference).

## Handover from cinematic to play

- V: subtitles end at 1:17.6. The camera settles behind the player's right shoulder at 1:19.5.
- V: the boss bar fades in at 1:20.6; the player's HUD is clear at 1:20.9.
- V: the boss attacks first, at 1:20.8. The player's first movement is at 1:21.2.
- M: 600 ms from the boss bar appearing to the first player movement.

## Exchanges

| # | Time | Boss | Player | Outcome |
|---|---|---|---|---|
| B1 | 1:20.8 to 1:22.6 | Dash in with a mist burst, arrives in about 400 ms | Runs straight in, arm raised | Unclear |
| B2 | 1:22.7 to 1:23.9 | | Wind-up, then a lunge forward-right | V: flash at 1:23.6, the boss bows 300 ms later |
| B3 | 1:23.9 to 1:26.3 | Bowed for 2.4 s (I: stagger) | Five strikes, 200 to 300 ms apart after the first | V: boss bar drops on the contact frame |
| B4 | 1:26.4 to 1:27.1 | Recovers with a spin; bar turns from teal to gold (I: second phase) | Hidden behind the boss | Camera on the boss's face |
| B5 | 1:27.2 to 1:28.4 | Overhead raise 1:27.7, slam 1:28.0 | Dashes left 1:28.1 to 1:28.3 | Dodge; health unchanged |
| B6 | 1:28.5 to 1:29.9 | Ranged waves and beams | Strafes left and back | Walked out of all of them |
| B7 | 1:30.1 to 1:30.2 | | | V: spark on the player's blade, boss bar drops (I: deflect) |
| B8 | 1:31.0 to 1:32.6 | Leap, airborne 500 ms | Six spark frames | I: deflect chain; boss bar drops, health unchanged |
| B9 | 1:32.8 to 1:34.1 | Red flare at the eyes from 1:32.8 | | Hit at 1:33.3; the boss's body hides the contact |
| B10 | 1:34.2 to 1:36.4 | | | Camera wedged against a cart; unreadable |
| B11 | 1:37.1 to 1:39.1 | Glowing blade from 1:37.1 | About ten spark frames, 100 to 300 ms apart | I: deflect chain; health unchanged |
| B12 | 1:39.5 to 1:40.9 | Beam and waves | Moves sideways | Walked out |
| B13 | 1:41.0 to 1:43.3 | Leap, floor flash, ring | Sparks at 1:42.6 to 1:43.3 | Partly unclear; camera whips with heavy blur |
| B14 | 1:43.4 to 1:43.7 | Beam at chest height | Afterimage | Dodge |
| B15 | 1:44.2 to 1:45.0 | Ranged hit from a distance, no tell seen | Rolls back-left, rises swinging up and left | Hit; most of the remaining health gone |
| B16 | 1:45.1 to 1:47.3 | Pink flare 1:46.3, red line 1:46.4 | Rising from a knockdown | Killed at 1:46.9; death screen at 1:47.3 |

## Measured intervals (plus or minus 100 ms)

| Interval | ms |
|---|---|
| Overhead raise to slam (B5) | 300 |
| Leap to first contact (B8) | 800 |
| Red flare to contact (B9, B16) | 500 to 600 |
| Glowing blade to first contact (B11) | 600 |
| Flash to the boss's stagger pose (B2) | 300 |
| Stagger length (B3) | 2,400 |
| Contact to bar change | same frame |
| Contact to the red screen tint (B9) | 400 |
| Dodge travel time (B5) | 300 |
| Roll travel time (B15) | 400 |
| Hit to upright again (B15) | about 1,800 |
| Contacts inside a deflect chain (B11) | 100 to 300 apart |

Dodge distance: about 1 to 1.5 character heights (low confidence). Roll: about 1 (low confidence).

## Which answer the player used (I, from sparks and health)

| Answer | Count | Exchanges |
|---|---|---|
| Strike first | 1 | B2 |
| Deflect | 4 | B7, B8, B11, B13 |
| Dodge | 2 | B5, B14 |
| Walk out | 2 | B6, B12 |
| Got hit | 3 | B9, B15, B16 |
| Unclear | 3 | B1, B5 (first part), B10 |

- V: only B9 and B16 carried a marker of their own before contact, the red or pink flare, 500 to 600 ms ahead. The player was hit by both.
- Every other attack was told by the wind-up pose or the glowing blade alone. No ground marker, no prompt, no lock marker.

## Clearest and worst reads

Clearest:
1. B2, 1:23.6 to 1:24.1 (`f0086`, `f0087`, `f0091`): flash, the boss bows, its bar drops. Cause and effect inside half a second.
2. B11, 1:37.7 to 1:39.1 (`f0221`, `f0227`): the glowing blade is in view, the sparks land on the player's blade, health holds.
3. B5, 1:27.7 to 1:28.3 (`f0128`, `f0131`): the overhead raise reads, the afterimage shows the escape, health holds.

Worst:
1. B9, 1:33.0 to 1:33.3 (`f0181` to `f0183`): a clear tell, but the boss's body hides the contact, and the red tint comes 400 ms after the health drop.
2. B10, 1:34.2 to 1:36.4: the camera is wedged against a cart.
3. B15, 1:44.7 to 1:45.0 (`f0297`, `f0300`): a ranged hit with no visible tell takes most of the health left.

## Strikes not aimed at the boss

- V: at 1:44.6 (`f0296`) the player swings up and to the left while the boss stands ahead. Body and weapon trail agree; the camera does not follow the swing and the body is not pulled back to the boss.
- V: teal rings surround the player at 1:37.7 and 1:42.0. Teal is otherwise the boss's colour, so whose rings they are is unclear.

## What this gives Asura's Path

| Reference observation | Our build today | What to compare in Studio |
|---|---|---|
| All three answers appear in one 26-second fight: deflect 4, dodge 2, walk out 2, strike first 1 | Before batch 1 a timed deflect beat a dodge against every move (`ANSWER_TABLE_BASELINE.md`) | Count the answers a player uses over 30 exchanges, before and after |
| Stagger of 2.4 s buys five free strikes | `Stun.StanceBroken` 2.5 s | Strikes landed inside one stance break, Jian and Dao |
| Deflect chains run at 100 to 300 ms between contacts, health holding | A timed deflect clears the tap chain; only missed taps count toward `DeflectChainMax` | A boss flurry deflected link by link: does every timed press still deflect |
| The marked attack lands 500 to 600 ms after its flare | Our perilous marks | Mark-to-contact time for each perilous attack; anything under about 450 ms is harsher than the reference |
| Bars change on the contact frame; the screen tint lags 400 ms | HUD owner's work | Frames from contact to bar change and to the hit tint |
| Dodge: 300 ms, about 1 to 1.5 character heights | Dash 14 studs in 0.22 s, roll 11 studs in 0.36 s: roughly twice the distance | After a side dash through a heavy, is the player still inside light reach for the counter |
| An off-target swing keeps its line; nothing turns the body back | Locked on, `CameraController` turns the body back toward the lock during an off-target heavy | Decision A with the orchestrator |
| The camera loses the player three times (B4, B9, B10) | Not measured | Walls and the arena edge, beat 7 of `BASELINE_PLAN.md`. This is a fault in the reference to avoid, not a target |

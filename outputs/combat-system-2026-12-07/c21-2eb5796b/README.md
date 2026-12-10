# Studio turn c21: the Titan's fight on his own floor

9 December 2026, Combat Systems. Single client, Studio focused. Nothing was saved or published. No two-player run.

## Build and ledger

- Place: Development `118614906972571`. Studio started on the `6ed7bc13` snapshot (SourceDigest 405 scripts, 6,008,145 bytes, digest 618622896).
- Synced to combat head `2eb5796b` from a git-archive snapshot: 6 scripts differed (BossEncounterRules, AIService, BossAttackService, CameraController, InputController, CombatHud); digest after the sync 1284163538, 0 differing.
- Both studio.locks held 12:48:36 to 12:59:17, lane entry `c21-1213`, released as `studio.lock.released-8036ed34-c21-1213-125917`. Play ran 12:49 to 12:58.
- After Play the six scripts were put back from the `6ed7bc13` snapshot: digest 618622896 again. QA objects left in Edit: 0.
- The fight was started with `AI.SpawnBoss` on the one player (his site has no fog gate). A first spawn 30 s after the opening flow stood idle while the overworld was still building; the second, about two minutes later, fought. The readings below are from the second.

## What was read

Logged on the server by wrapping `Characters.Cue`, `ApplyArea` and `ApplyBossAttack` (`logs/floor.txt`, 48 cues and 66 contacts over about 3.5 minutes), and on the client from the neon parts BossEffects puts under the camera (`logs/rings.txt`).

| Reading | Result |
| --- | --- |
| Telegraph height, all three moves (WorldTremor, MagmaWake, CryptHand; 29 cues) | y 154.0 on every row. The hall floor is 154; his root rode at 163.3 to 163.6. Before the fix these were at y 0 |
| BossHazard height (WorldTremor waves, MagmaWake; 19 cues) | y 154.3 on every row |
| Rings the client drew | y 154.0 (warnings) and 154.3 (hazards) on every row |
| Contacts queued on the player standing on his floor (root y 156.9) | 66: MagmaWake 43, WorldTremor 16, CryptHand 7 |
| Did they hurt | Yes. The stills show the player's health at 1 / 88 (the probe keeps the player from falling) and "Posture broken!" through both clips. The log records each contact as queued; the resolved result per contact was not logged |
| His walk, server (`logs/vel_server.txt`, 4 samples a second) | 69 moving samples: 11.00 studs/s at p50 and p90, 11.20 at most. Cap 11 holds |
| His velocity while he stands, server | 0.00 on all 330 standing samples; 0 stale samples after each of 5 stops |
| His velocity while he stands, client (`logs/vel_client.txt`) | 4 of 328 standing samples still read 11.00: one 0.25 s sample after 4 of his 6 stops, then 0 |

The fight floor is now seen in Play for the Titan. Baize and Wu at their sites are still unseen.

### The stale velocity perf-lag reported

perf-lag's F1s run read 10.99 studs/s through his stands. Here the server's value drops to zero the moment he stops, and the client's follows within one quarter-second sample. That run held him on a staging platform with the gait harness; this one let him walk on the hall floor to a player 95 studs off. So an ordinary fight does not show a velocity that stays stale through a stand, and no server change was made. His walk cycle and footsteps in his pauses could not be judged from this recording: the far teleport put the player outside the hall facing away, so `walk1.mp4` does not show him.

## Recordings

Three clips, kept locally in `work/c21/clips` (not committed): `fight1.mp4` and `fight2.mp4` (30 s each, the player standing 13 to 30 studs in front of him) and `walk1.mp4` (21 s, not usable as video, see above). Stills every 2 s were laid out as four contact sheets, plus one dense sheet (0.4 s steps through one WorldTremor), in `work/c21/sheets`. No player name appears in any still.

Seen in the stills:

- WorldTremor's wave rings, CryptHand's red ring and MagmaWake's disc all lie on the hall floor at the feet of the player and the boss, with nothing floating or sunk.
- The new banner reads "PERILOUS - GLIDE OVER IT" for WorldTremor and MagmaWake and "PERILOUS - SLIDE AWAY" for CryptHand, as `BossEncounterRules.classify` and `CounterCall` give.
- WorldTremor's 1.5 s warning ring is drawn, but so wide that from the chase camera it is a thin line near the far wall. The first shape a player can place is the wave leaving his feet at impact.
- MagmaWake's disc (radius 135) is an opaque flat yellow that covers the whole visible floor and washes out the lower HUD and the "Posture broken!" line.
- Across twelve stills 0.4 s apart through one WorldTremor (warning, impact and two later pulses) his pose shows no change that can be seen at this size.

## agy critique

Four contact sheets, frames only (`agy_critique.md`; prompt kept in `work/c21/agy_prompt.txt`). It agrees the shapes sit flush on the floor. Its three fixes:

1. Replace the opaque full-floor yellow disc with a translucent one that shows a crisp edge.
2. Make the floor warning readable at the moment the banner shows, tell the wave ring from the grab ring by more than colour, and move the banner off his chest.
3. Give him a visible windup, and put a dark plate behind "Posture broken!" and the lower HUD.

One correction to it: it reports the banner showing "with no floor warning" (fight2 17.0s). The dense sheet shows the warning ring is there, as the thin far line described above.

## Owners

- Disc opacity and the warning ring's width and look: the VFX owner (BossEffects).
- His windup pose: the Titan session.
- Banner position and HUD plates: the HUD (its session has ended; noted here).
- Nothing here needed a change in the combat rules.

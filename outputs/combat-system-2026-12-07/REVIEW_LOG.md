# agy-worker review and closure log

One log for the independent video reviews the master prompt asks for. Each finding keeps its evidence, disposition and next comparison. A finding closes when a retest supports it or evidence shows the current behaviour is intended.

Reference recording: `C:\Users\disha\Videos\Screen Recordings\Screen Recording 2026-12-06 161824.mp4` (155.9 MB, creator, 6 Dec 2026).

## Runs

| # | When (AEDT) | Material sent | Slot | Result |
|---|---|---|---|---|
| 1 | 7 Dec 23:14 | The MP4 path, with a read-only brief: handover from cinematic to play, exchange-by-exchange breakdown from about 1:20, measured intervals, best and worst reads. Statements labelled VISIBLE, MEASURED or INFERRED. | `work/agy-slot-2`, claimed 23:13, released 23:58 | No review. The run ended after 43 minutes with exit code 0 and no quota error, but the worker saw none of the video: its file reader stops at 100 MB (the MP4 is 148.7 MB), its shell sandbox cannot open `C:\Users\disha\Videos`, neither `ffmpeg` nor `ffprobe` is on PATH, and the brief was read-only, so it could not cut a smaller clip. It reported that plainly and invented nothing. |
| 2 | 8 Dec 00:13 | The 21 contact sheets and 401 single frames, with the same brief adapted to 100 ms sampling and no audio. | `work/agy-slot-2`, claimed 00:13, released 01:12 | No review. agy ran 59 minutes, past its 45-minute limit, and printed one line: the `--mode auto` fallback warning. Exit code 0, no quota error shown. I stopped it and released the slot. A shared note from 5 Dec says agy's quota was exhausted for about 93 hours, which would end near 21:20 on 8 Dec. |
| 2b | 8 Dec 01:14 to 01:25 | The same sheets and frames, the same brief. | none (Claude subagent, `opus`) | Reviewed: all 21 sheets and about 30 single frames. Full breakdown in `REFERENCE_BREAKDOWN.md`. This is a stand-in, not agy: a fresh Opus reader with no view of the code. It is a second pair of eyes on the frames, not the different-model review the master prompt asks for. agy is retried with the Studio baseline clips once its quota is back. |

No current-game baseline has been sent yet, because none exists (see `BASELINE_PLAN.md`).

## Findings

All from run 2b (the Opus stand-in) so far. They are observations of the reference footage; each becomes a comparison against our build in the Studio baseline turn. None is closed.

| Id | Reference time | Build time | What the player sees | Repro | Likely subsystem | Disposition | Next comparison |
|---|---|---|---|---|---|---|---|
| R-01 | whole fight | none yet | Deflect 4, dodge 2, walk out 2, strike first 1 in 26 s: every answer gets used | 30 exchanges on the Monk and on Shen, count the answers | `CombatRules` rewards | Open. Batch 1 gave the dodge and the riposte a payoff offline | Baseline against the changed build, same encounters |
| R-02 | 1:23.9 to 1:26.3 | none yet | A 2.4 s stagger buys five free strikes | Break the Monk's posture, count strikes landed before it recovers | `Stun.StanceBroken` (2.5 s) | Open. Our length matches; the strike count is unmeasured | Baseline turn |
| R-03 | 1:37.1 to 1:39.1 | none yet | A flurry deflected link by link, contacts 100 to 300 ms apart, health holding | Server-timed deflects against a boss flurry | Deflect window, `DeflectChainMax` | Open. A success clears the tap chain in the rules; not yet seen in Play | Shen's string, baseline and changed build |
| R-04 | 1:32.8, 1:46.3 | none yet | The marked attack lands 500 to 600 ms after its flare; the player is still hit by both | Time each perilous mark to its contact | Boss telegraphs (boss owners), threat marks (HUD) | Open | Baseline turn; send owners any mark under about 450 ms |
| R-05 | 1:33.3 | none yet | Bars change on the contact frame, the red tint 400 ms later | Frame-count contact to bar change and to hit tint | HUD (game-ui-rebuild) | Open | Baseline capture at 60 fps |
| R-06 | 1:28.1, 1:44.2 | none yet | Dodge 300 ms and about 1 to 1.5 character heights; roll 400 ms and about 1 | `dashTrack` distance and time; reach of the counter light after a side dash | `Backdash` distances (dash 14 studs, roll 11) | Open. Ours travel about twice as far; the estimate is low confidence | Baseline turn: is the dodger inside light reach after a side dash |
| R-07 | 1:44.6 | none yet | A swing away from the boss keeps its line; nothing pulls the body back | Locked on, heavy at a second foe | `CameraController` locked body turn | Open. Decision A is with the orchestrator | Baseline beat 4, locked and unlocked |
| R-08 | 1:26.6, 1:33.3, 1:34.2 | none yet | The camera loses the player three times (boss body, a cart) | Fight against walls and the arena edge | Camera collision | Open. A fault in the reference to avoid, not a target | Baseline beat 7 |

## How run 2's material was made

Blender 5.3 is the only video decoder on this PC. Under the Blender heavy lock (taken 00:09, released 00:11 on 8 Dec) a headless script loaded the MP4 in the sequencer and wrote 401 frames for 1:15.0 to 1:55.0, one every 100 ms, 960 px wide, into `work/combat-ref-frames/` in this worktree (ignored by git). The source is 30 frames a second, 1914 x 1078, 2:21 long. The frames were then joined into 21 sheets of 20 frames (5 by 4, two seconds a sheet), each cell stamped with its source time, 13.8 MB in all.

Studio captures use the same cut later: the baseline and after-change clips at the same window and sampling, so the worker compares like with like.

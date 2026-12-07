# agy-worker review and closure log

One log for the independent video reviews the master prompt asks for. Each finding keeps its evidence, disposition and next comparison. A finding closes when a retest supports it or evidence shows the current behaviour is intended.

Reference recording: `C:\Users\disha\Videos\Screen Recordings\Screen Recording 2026-12-06 161824.mp4` (155.9 MB, creator, 6 Dec 2026).

## Runs

| # | When (AEDT) | Material sent | Slot | Result |
|---|---|---|---|---|
| 1 | 7 Dec 23:14 | The MP4 path, with a read-only brief: handover from cinematic to play, exchange-by-exchange breakdown from about 1:20, measured intervals, best and worst reads. Statements labelled VISIBLE, MEASURED or INFERRED. | `work/agy-slot-2`, claimed 23:13, released 23:58 | No review. The run ended after 43 minutes with exit code 0 and no quota error, but the worker saw none of the video: its file reader stops at 100 MB (the MP4 is 148.7 MB), its shell sandbox cannot open `C:\Users\disha\Videos`, neither `ffmpeg` nor `ffprobe` is on PATH, and the brief was read-only, so it could not cut a smaller clip. It reported that plainly and invented nothing. |
| 2 | 8 Dec 00:13 | The 21 contact sheets and 401 single frames, with the same brief adapted to 100 ms sampling and no audio. | `work/agy-slot-2`, claimed 00:13, released 01:12 | No review. agy ran 59 minutes, past its 45-minute limit, and printed one line: the `--mode auto` fallback warning. Exit code 0, no quota error shown. I stopped it and released the slot. A shared note from 5 Dec says agy's quota was exhausted for about 93 hours, which would end near 21:20 on 8 Dec. |
| 2b | 8 Dec 01:14 | The same sheets and frames, the same brief. | none (Claude subagent, `opus`) | Running. This is a stand-in, not agy: a fresh Opus reader with no view of the code. It gives a second pair of eyes on the frames; it is not the different-model review the master prompt asks for. agy is retried with the Studio baseline clips once its quota is back. |

No current-game baseline has been sent yet, because none exists (see `BASELINE_PLAN.md`).

## Findings

None yet. Runs 1 and 2 produced no observations. Run 2b's findings go here, marked as the stand-in's.

| Id | Reference time | Build time | What the player sees | Repro | Likely subsystem | Disposition | Next comparison |
|---|---|---|---|---|---|---|---|

## How run 2's material was made

Blender 5.3 is the only video decoder on this PC. Under the Blender heavy lock (taken 00:09, released 00:11 on 8 Dec) a headless script loaded the MP4 in the sequencer and wrote 401 frames for 1:15.0 to 1:55.0, one every 100 ms, 960 px wide, into `work/combat-ref-frames/` in this worktree (ignored by git). The source is 30 frames a second, 1914 x 1078, 2:21 long. The frames were then joined into 21 sheets of 20 frames (5 by 4, two seconds a sheet), each cell stamped with its source time, 13.8 MB in all.

Studio captures use the same cut later: the baseline and after-change clips at the same window and sampling, so the worker compares like with like.

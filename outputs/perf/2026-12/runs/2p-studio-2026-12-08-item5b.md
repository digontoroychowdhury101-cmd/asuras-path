# Two-player Studio rerun (queue item 5b): boot passes, frame data lost (8 Dec 2026, 10:41 to 11:30 AEDT)

Evidence type: Studio multiplayer (`StudioTestService:ExecuteMultiplayerTestAsync(2, {})`: one server process and two
client processes). Functional evidence only, and paging-bound. Nothing was saved to Roblox.

**Result: pass on the queue's three checks** (`AsuraReady` comes, both clients reach control, the boss route runs).
Item 5's failure, a script timeout in SliceDressing that stopped the server's startup, did not come back.
**Not captured:** the per-phase frame statistics and the fight-window result. The launch call dropped the JSON that
`EndTest` returns, so no frame numbers from this run exist. See "What was lost" below.

## Build and setup

- **Build.** `ux/onboarding-overhaul` @ 5925446d (fix 4), from git-archive snapshots through `tools/qa/studio_sync.py`.
  The first sync was to 75a88654 (dry run 0 differ; SourceDigest 396 / 5,854,868 / 136775438, no leftovers). After the
  harness went in, LandmarkWorld was synced from 5925446d. That was the only file that differed, and a second dry run
  found 0 differing. Combat's merge cfa9154b is in both builds.
- **SourceDigest.**
  - With the harness in (3 QA scripts), 10:46:53: 399 / 5,914,789 / 271491634.
  - After cleanup, 11:31: 396 / 5,856,036 / 2037621199.
  - HEAD at the close is 530f0f0a, a notes-only commit after 5925446d, so the place matches HEAD's source.
- **Harness.** `tools/qa/PerfQA.server.luau`, `PerfQA.client.luau` and `SiteWait.luau` as at 75a88654, injected with
  `inject_2p_site`. Settings: PerfQA_Players 2, PerfQA_Routes "entry,boss", PerfQA_Wait "site", PerfQA_Delay 60,
  QualityLevel 21. No profiling and no carve probe. `QA_CourtCameraHold` was not used, because no pass condition
  depends on what a client draws.
- **Locks.** Both studio.locks from 10:41 (owner line naming the run from 10:43). heavy.lock from 10:48:11, after
  entry 13's bake released it, to the end. All three were released by renaming at 11:29:51
  (`*.released-perf-lag-5b-20261208-112951`).
- **Machine.** PC, 15.1 GB RAM. The monitor was off, so all windows were unfocused, which throttles them.

## What happened

Server times (`t`) are seconds from `server harness up`. Marks were read from `PerfQACall` by a 30 s poller.

| Server t | Wall time | Event |
|---|---|---|
| | 10:48:28 | Test launched from the Edit data model |
| 0.0 | about 10:48:37 | Server harness up, 2 players expected |
| 8.4 | | Players joined (2) |
| 10.1 | | `AsuraReady` and phase join. The server finished its startup: no script timeout. |
| 80.4 | | First client in control |
| 88.4 | | Second client in control; phase settle at 88.5 |
| 118.5 | | Phase generation (site wait) |
| 395.0 | | Site ground ready |
| 400.0 | | Phase delay (60 s) |
| 469.2 | 10:56:26 | Phase boss (fight window 60 s) |
| 502 | 10:56:59 | Last poll that reached the server: phase boss, status running, **harness errors 0** |
| about 529 | 10:57:27 | The test processes closed. Committed memory fell from 49.2 to 33.6 GB over 10:57:25 to 10:57:45. |

The close fits the harness's own ending. After the fight window it marks `harness done`, waits 1 s and calls
`StudioTestService:EndTest(result)`: 469.2 + 60 + 1 is about t 530, at 10:57:27. Nothing points to a crash, but the
server's console went with the processes, so the `harness done` line itself was not seen.

## What was lost

- The launch ran `ExecuteMultiplayerTestAsync` inside `task.spawn` and kept only a failure warning, so the `EndTest`
  JSON was dropped. That JSON held the per-phase frame percentiles, the spikes, the client summaries and the fight
  window's `inFight`. `_G.PerfQAMulti` in the Edit session still held item 5's aborted result (8 Dec 00:23), not this
  run's.
- The server's `[Asura] Boot ... slowest:` line was not read before the server closed. So the Dressing stage time under
  two players is still owed; the single-client boot line after fix 1 reads 0.55 s and 0.33 s with Dressing not among
  the slowest stages (FIXES section 1).
- No MeshPart-cap or streaming warning was looked for in the server or client output, for the same reason.
- **For the next two-player run:** store the return value (`_G.PerfQAMulti = { ok = ok, result = result }`, as item 5's
  launch did) and read `[Asura] Boot` from the server as soon as `AsuraReady` comes.

## Paging (tools/qa/os_sampler.ps1, 1 s samples)

| Window | Samples | Free memory, min / median (MB) | Page-ins a second, median / p95 / max | Committed max (GB) |
|---|---|---|---|---|
| Whole run, 10:48:28 to 10:59:00 | 588 | 0 / 2,193 | 5,323 / 29,502 / 194,758 | 51.0 |
| Boot and join, to 10:50:30 | 116 | 0 / 764 | 9,712 / 56,692 / 194,758 | 45.4 |
| Generation, 10:50:30 to 10:55:13 | 257 | 3 / 1,954 | 6,712 / 27,377 / 151,848 | 50.0 |
| Site ready and delay, to 10:56:27 | 64 | 713 / 2,517 | 3,512 / 21,837 / 29,702 | 51.0 |
| Boss window and close, to 10:58:30 | 122 | 1,888 / 3,465 | 1,205 / 26,520 / 89,582 | 49.3 |

- Free memory was under 500 MB for 41 samples, 37 of them during boot and join.
- Sampling gaps of 3.0 s (10:53:42) and 5.5 s (10:55:21) mark machine-wide stalls.
- The poller's abort rule (free memory under 500 MB with more than 50,000 page-ins a second for 5 minutes) never fired.
- Any frame number from this machine with two players would be paging-bound anyway. Device timing stays with the phone
  pass.

## Cleanup (as on 8 Dec 00:23)

- `remove.luau` removed `ServerScriptService.QA_SiteWait`, `ServerScriptService.PerfQA`, `ReplicatedFirst.PerfQA` and
  `ReplicatedStorage.PerfQA`, and cleared `PerfQA_Players`, `PerfQA_Delay`, `PerfQA_Wait` and `PerfQA_Routes`.
- QualityLevel is back to Level01. `_G.PerfQAMulti`, `PerfQASrc` and `PerfQAQualityWas` were cleared.
- The leftover scan found no StylAnimator, RBX_ANIMSAVES, `__Rojo_SessionLock`, PerfQAHold or QA_CourtCameraHold.
- Studio is in Edit; no test windows are open.
- Not saved: 5b is functional only and the instruction was "nothing saved".

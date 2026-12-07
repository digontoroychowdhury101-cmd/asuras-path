# Two-player Studio attempt 2 (queue item 5): server boot failed under paging (8 Dec 2026, 04:32 to 05:07 AEDT)

Evidence type: Studio multiplayer (`StudioTestService:ExecuteMultiplayerTestAsync(2, {})`: one server process and two
client processes). Functional evidence only, and paging-bound. **No boss data:** the server never finished booting.

## Build and setup

- **Build.** `ux/onboarding-overhaul` @ de4ab752, from a git-archive snapshot through `tools/qa/studio_sync.py`. The sync
  wrote 5 scripts (P-02: WorldDefinitions, ProgressionRules, RobberCrews, AIService, WorldService); a second dry run found
  0 differing. That makes this Development v444 (bce9d8a, digest 1021164785) plus P-02. It is **not** Combat Systems'
  d619c37 baseline (402 scripts, digest 43679271); say so in any comparison.
- **SourceDigest.** 391 scripts / 5,789,021 bytes / 1010911208, before Play (04:36:49) and again after cleanup
  (05:07:00).
- **Harness.** `tools/qa/PerfQA.server.luau`, `PerfQA.client.luau` and `SiteWait.luau` as at abcfd768 (no change in
  `tools/qa` up to de4ab752). Settings: PerfQA_Players 2, PerfQA_Routes "entry,boss", PerfQA_Wait "site",
  PerfQA_Delay 60, QualityLevel 21. No profiling.
- **Machine.** PC, 15.1 GB RAM. The monitor was off (the creator was away), so both client windows were unfocused.
  heavy.lock was held from 04:59:21; the Wyrm's verify_all and clay render held it from 04:35 to 04:59.

## What happened

| Time | Event |
|---|---|
| 04:59:44 | Test launched from the Edit data model |
| 05:00:30 | Server: `Map_Overworld` raised |
| 05:00:34 | `ReplicatedStorage.AsurasPath.Shared.SliceDressing:1492: Script timeout: exhausted allowed execution time`. Stack: `nearRoad` (line 1271), `build` (line 1492), `SliceDressingService.run` (line 488). A second "Script timeout" followed in `ServerScriptService.AsurasPath.Bootstrap` line 561. |
| 05:00:34 | `[PerfQA] 0.0 s server harness up {"players":2}` |
| 05:01:09 | `[PerfQA] 34.4 s players joined {"count":2}` |
| 05:04 | Both clients: loading veil up, text "Server failed to start. Check Studio Output."; workspace `AsuraReady` false. Client: `AsuraClientReady` true, HUD Vitals present, no character. |
| 05:05:16 | Server heartbeat 7.6 Hz; the SliceDressing folder was never made. LandmarkWorld still warmed AmberfallBridge (267.1 s after its build began). |
| 05:06:03 | Stopped with `StudioTestService:EndTest`, inside the orchestrator's 50-minute cap. No retry: about 0.5 GB was free. |

- **Clients.** Both loaded: `gameLoaded` at 4.47 s and 3.99 s. Each drew about 1.7 fps (155 frames in 91 s): Studio
  throttles unfocused test windows, so these frame times say nothing about the game.
- **SiteWait** never ran, because the harness waits for the boot to finish first.

## Paging log

From `tools/qa/os_sampler.ps1`, 1 s rows, 04:36:29 to 05:07. It started after the Titan's chat stopped every typeperf
process between 04:29 and 04:31, so there is no gap.

| Window | Available MB (median / min) | Pages in per s (median / max) | Committed GB (max) |
|---|---|---|---|
| Before launch (04:36 to 04:59) | 1,996 / 100 | 557 / 82,051 | 46.8 |
| Test running (04:59 to 05:06) | 680 / 91 | 3,065 / 52,859 | 49.3 |

## Finding: SliceDressing runs its whole build inside the server's startup

Static review, with this run as the Studio evidence:
- `SliceDressingService.Start` calls `task.spawn(run)`. `task.spawn` resumes `run` at once and runs it until its first
  yield.
- `run` waits on `Workspace:WaitForChild(Overworld.Root, 60)`. Once the map exists, `Slice.build()` runs to the end
  without a single `task.wait`: `src/shared/SliceDressing.luau` has none.
- So, once the map is up, the whole build runs in one resumption. On this run that happened inside Bootstrap's startup.
- In Studio, a resumption that runs past the script timeout is killed. Here that took Bootstrap's startup with it:
  its `pcall` failed and it set `AsuraReady` to false.
- **Live servers** have no Studio script timeout, but the same block is one long server frame at boot. Every player who
  is already in sees it as a hitch.
- **Likely fixes, for the owner** (not changed here):
  - Yield inside `build` every N cells, or every few milliseconds.
  - Or start it with `task.defer`, and yield between the scatter classes.

  Either way the output must stay identical: same placements, same seeds.
- **Not measured.** How long the block takes on a quiet machine. The single-client logs give `SliceDressing 80/80
  cells ... 53.1 s`, but that is wall time from `run`'s start, waits included.

## Clean-up

- Removed: the PerfQA Script, LocalScript and RemoteEvent, and `QA_SiteWait`.
- Cleared: PerfQA_Players, PerfQA_Delay, PerfQA_Wait and PerfQA_Routes.
- Studio state: QualityLevel back to Level01; the profiler was never started; no QA, StylAnimator or RBX_ANIMSAVES
  objects left; the digest matches the pre-run value.
- No save.
- Locks renamed to `*.released-21be2a3c-item5-050719`.

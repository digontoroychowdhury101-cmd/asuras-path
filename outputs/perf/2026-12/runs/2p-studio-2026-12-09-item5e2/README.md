# Queue 5e-2, two players: entry route, 9 Dec 2026 (Studio multiplayer, functional only)

The raw data for the 5e-2 two-player line in `../../BASELINE.md` (section 7) and `../../FIXES.md` section 5. The
single-client half is `../1p-studio-2026-12-09-item5e2/`.

- **Build.** Development as synced from the snapshot of 5070bc84, digest 401 / 5,953,451 / 627519367 before and after
  (cleanup 01:08:49). `ExecuteMultiplayerTestAsync(2)` through `tools/qa/perfqa_multiplayer.py`, launched 00:52:38 and
  finished at 01:08:37 (957 s, `ok=true`, 163,575 characters kept). Nothing saved.
- **Harness.** PerfQA only (route `entry`, carve probe, `PerfQA_Players` 2), injected in Edit and removed after. Both
  studio.locks and heavy.lock were held throughout and released at 01:08:55. Server t 0 = 00:52:45.
- **Redaction.** The player name reads PLAYER and the user id USERID. The two test clients report as users -1 and -2.

## What it shows

- **Boot line (owed since 5b).** `[Asura] Boot 18.58s to ready; slowest: World 18.23s, Overworld 0.11s, Sanctuary 0.09s,
  CombatAndDialogue 0.07s, TutorialPresentation 0.03s`. This is the same WorldService.Start wait as the single client's
  15.3 s; see that README's "Boot" section for the probable cause (Wu's court kit loads, 31e3fdad).
- **Nobody pressed Begin Journey on the test clients**, so neither reached control. The join phase waited its full
  900 s and moved on, then settle (30 s) and generation. There are no in-control frames, and the entry route's
  title-to-control timing is not measured here.
- **The PC paged throughout.** Free RAM reached 0 MB at its lowest (median 2.6 GB), with commit up to 49.6 GB and
  page-ins up to 108,585 a second (OS sampler, `../1p-studio-2026-12-09-item5e2/os_sampler.csv`). Server steps of
  1.9 to 2.0 s at t 63 and t 105 and a 5.1 s worst heartbeat sit in that window. Treat every timing here as paging-bound
  (the 15.1 GB limit), not as game cost.
- **Server heartbeat by phase** (p95 / max / steps over 100 ms): boot 69.1 / 1,109.9 / 17; join 34.5 / 5,137.8 / 640;
  settle 18.0 / 323.4 / 2; end 18.1 / 52.1 / 0.
- **Client frames on the title screen** (p95 / max / frames over 100 ms, 893 s each): client -2, focused, 18.9 /
  482.2 / 14; client -1, never focused (Studio throttles it), 95.7 / 5,042.7 / 541.
- **Errors.** All 6 are SurfaceAppearance texture loads for Vesperhold's Hooded_Statue_A at t 366-368: the load, not
  game code.
- **Entities.** 67 with two players (66 with one).

## Owed

A two-player entry with both clients pressed through Begin Journey and Enter the Path, in a window where the PC is not
paging. Device numbers stay deferred (creator, 8 Dec 15:31).

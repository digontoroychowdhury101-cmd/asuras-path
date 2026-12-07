# Queue 5c: fixes 2 and 3 in Studio, and the carve frame, 8 Dec 2026, Studio single-client (quiet PC)

The write-up is in `../../FIXES.md`, the Studio rows of sections 2 and 3 and all of section 4, and in `../../BASELINE.md`
section 7, at 10:32. The files here are the raw data behind them.

- **Build.** 497951d8, a git-archive snapshot. studio_sync wrote one script (AnimationCatalog), and the dry run then
  showed 0 differing. Digest 396 / 5,849,033 / 1457774436, before Play and again after cleanup. Play Solo, Studio
  focused, QualityLevel 21. Nothing saved: HEAD moved to 613183a1 during the run.
- **Harness.** PerfQA from HEAD with travel and boss, a gate at arrival, a 90 s delay and the opt-in
  `PerfQA_CarveProbe`. The probe marks each LandmarkWorld carve phase with its item count and milliseconds.
- **Captures.** ScriptProfiler, started and stopped from the MCP.
  - `profile_*_carve`: from Play to 3 s after `carve AsuraCavern`, about 95 s.
  - `profile_*_arrival`: from the arrival hold to 8 s after release, about 14 s.
  - Each file has the 30 functions with the largest `TotalDuration`, plus `focus`, every BiomeDressing,
    SliceDressing and LandmarkWorld function.
- **Results.**
  - `server_result.json` holds the server marks (the carve phases among them), spikes and heartbeat.
  - `client_summary.json` holds frames by phase, spikes and LandscapeBudget rows.
  - `console.txt` is the Studio output. It shows no MeshPart-cap or streaming warnings.
- **Reading.** Both were read whole, in 7 KB chunks, because the MCP cuts each result at about 8 KB.
- **Clocks.** Client t runs 0.49 s behind server t: the client's `loadingShown` came at server time ...824.62 and the
  harness at ...824.13.
- **Redaction.** The player name is replaced by `PLAYER` and the user id by `USERID`.

# Lag fixes, December 2026 (perf-lag)

Each fix records:
- the measured cause;
- the owner's agreement;
- what changed;
- before and after, at the same settings.

Evidence types are kept apart: static review, local regression (Lune suites), Studio single-client, Studio multiplayer
and device profiling. Baselines and capture labels are in `BASELINE.md`.

## 1. SliceDressing pauses during its build (8 Dec 2026)

**Cause.**
- `SliceDressingService.Start` calls `task.spawn(run)`, and `task.spawn` runs `run` at once, until its first yield.
- `run`'s `WaitForChild(Map_Overworld)` returns at once, because `OverworldWorld.Start` has already raised the map.
- So `Slice.build()`, which never yielded, ran inside Bootstrap's "Dressing" stage as one long server frame. The quiet
  Studio boot line reads `Boot 1.90s to ready; slowest: Dressing 1.42s`.
- Under load it was fatal. On 8 Dec 04:59 (queue item 5, two players, paging), Studio's script timeout killed the build
  and Bootstrap's startup with it, so `AsuraReady` never came. Record: `runs/2p-studio-2026-12-08-item5.md`.

**Owner.** The orchestrator gave perf-lag the fix (05:14, 8 Dec). SliceDressingService's last writer, win-132, is idle.
The expansion loop writes `SliceDressing.luau` and was told only `build`'s pacing changes; its M-card data is untouched.

**Change.**
- `src/shared/SliceDressing.luau` gets a new `SliceDressing.Pacing = { Budget = 0.005, Clock = os.clock, Pause = task.wait }`.
  `Pause` is nil where there is no task library, so plain Luau and the Lune suites run straight through.
- `build()` calls `step()` once per hero, per set, per scatter grid point, per floor grid point and per placement.
  `step()` pauses for a frame once 5 ms of work have passed.
- The pauses sit between grid points, so the order and the output are unchanged.
- `SliceDressingService.luau` is unchanged.

**Why this is not a risky deferral.**
- `build()` returns pure placement data.
- The service already raises the cell instances afterwards, one per frame, after `Ready("Glade")`.
- Nothing else reads the plan or the `SliceDressing` folder at boot. WorldService, AIService, BiomeDressingService
  (only `SliceDressingService.Template`), RoofFades and the client controllers were checked. Roads and collision come
  from Overworld.
- So `AsuraReady` may now come about 1.4 s before the plan is done, and nothing waits on that.

**Before and after.**

| Evidence | Before | After |
|---|---|---|
| Static review | the build ran inside startup with no yield (one resumption) | 5 pause points; at most 5 ms of work between pauses on Roblox |
| Local regression (Lune) | existing `test_slice_dressing` checks | All pass, unchanged; 1,495 passed, 0 failed in all. Unpaced, as before, because there is no task library. New fake-clock case (4 checks): 0.4 ms per clock read, 50 or more pauses, same placements, cells, piece counts and memo as the unpaced build. The 5 suites that call `Slice.build()` pass: cleared_ground, bowl_memories, easter_eggs, odd_corners, odd_corners_second |
| Pause spacing (plain Luau probe, Budget 0) | n/a | 125,917 pause points over a 4.8 to 6.5 s interpreted build. 41 gaps were over 5 ms, scattered single grid points. A 130 ms stall even after the last pause shows the same kind of noise, so they look like interpreter collector pauses rather than build code; Luau cannot switch the collector off to prove it. Roblox runs the build about 4x faster |
| Studio single-client | Dressing stage 1.42 s of a 1.90 s boot | Done 8 Dec, queue 12, 9cb92690, quiet PC, two boots: `[Asura] Boot` 0.55 s and 0.33 s to ready, Dressing not among the five slowest stages, AsuraReady at 0.3 to 0.8 s; SliceDressing paced itself over 49.5 to 55.9 s (80/80 cells) |
| Studio multiplayer | item 5 boot failed (script timeout) | owed: queue item 5b, same boss baseline, functional only |
| Device | none | owed (phone last) |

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

## 2. Long teleports stream the destination before the pivot (8 Dec 2026)

**Cause.**
- Studio queue 12 (BASELINE 3.4), on a quiet PC:
  - the court arrival cost 574 ms in three client frames (240, 166, 168 ms);
  - the travel teleport cost 310 ms (144, 60, 106 ms).
- In those frames client Lua is under 10 ms and LandscapeBudget under 8.7 ms, so the client is taking in the
  destination's instances.
- `CharacterService.Teleport` asks for the stream (`RequestStreamAroundAsync`), but without waiting and in the same frame
  as the pivot. So the client lands in space it has not loaded, and the whole area arrives in a burst.
- `StreamingEnabled` is on (`default.project.json`; target radius 1,024, minimum 128).

**Owner.** The orchestrator gave perf-lag the fix (07:42, 8 Dec), in a new module, with the call sites hooked.
`CharacterService.luau`, which Combat Systems writes, is unchanged.

**Change.**
- New module `src/server/Services/PreStream.luau`, mapped in `default.project.json`.
  - `PreStream.start(player, from, to)` sends the stream request at once, on its own thread. It returns a waiter;
    `waiter(budget)` yields until the stream is in or `budget` seconds have passed since the start.
  - Moves of 128 studs or less start nothing. That is the same threshold `Teleport` uses.
  - A failed request only ends the wait.
- Where a fade already covers the move, the stream starts with the fade, and nothing waits longer than before:
  - `OverworldService.carry`, for the return gate and lifts;
  - the Sanctuary portal (`SanctuaryService.onPortal`). On the glade-not-ready path it starts again once the glade
    is written.
- Where the pivot was instant, it now waits at most 1 s, then checks everything again and pivots:
  - the court portals (`BossArenas` `portal`): KO, duel and distance to the portal; a second press during the wait
    is ignored;
  - altar travel (`WorldService.travel`): fight, hunting and at-an-altar via the new `travelRefusal`, plus the session
    and player still being there. A second request during the wait gets "Travelling".
- Combat-only teleports (fight gate resets, rescues, the Colosseum) are unchanged.

**Before and after.**

| Evidence | Before | After |
|---|---|---|
| Static review | stream request sent in the pivot's frame | sent at the fade's start, or up to 1 s before an instant pivot |
| Local regression (Lune) | none | new `test_prestream` (20 checks): fake clock, spawn and request; short moves skip, the budget is honoured, the fade path does not wait, a failed request returns; every hooked site starts the stream before it pivots; the module is mapped. It fails without the change (no module). The suites that load the touched files pass: overworld_blockout 10, live_world_mechanics 1,259, cutover 583, boss_encounters 362, the_lift 161, recovery_lifecycle 109, underhall_runtime 16 |
| Studio single-client | arrival 574 ms in 3 frames; travel 310 ms | owed: queue 5c (court portal, altar travel, return gate), same settings |
| Studio multiplayer | n/a | owed: queue 5b, functional only |
| Device | none | owed (phone last) |

## 3. Vesperhold arrives over several frames (8 Dec 2026)

**Cause.**
- In both queue 12 runs a client frame of 121 to 168 ms fell as `[Overworld] Map_Overworld blockout built` printed.
  In run 2 about 3,600 instances arrived at once (75,229 to 78,845).
- The last step of the blockout builds Vesperhold:
  - `GothicMarch.build` makes the March inside the Snowfields folder with no yield;
  - `GothicCitadel.build` builds the whole castle off-world and parents it in one assignment.
- The castle body and the kit meshes are `Persistent` models, so every client receives all of it in that frame,
  wherever the player stands.

**Owner.** perf-lag (orchestrator, 07:42, 8 Dec). GothicMarch and GothicCitadel are unchanged. The change is in the
blockout block of `OverworldService.luau`. The landmark loop has the list of functions touched.

**Change.**
- New module `src/server/Services/Trickle.luau`, mapped in `default.project.json`.
  - `Trickle.into(node, parent)` parents a small tree whole.
  - A large tree is parented empty, then its children are added, recursing into any child still too large, with a
    `task.wait()` whenever the next piece would push the frame past `Batch` (200) new instances.
  - Models keep their `PrimaryPart`. The finished tree is the same one.
- `OverworldService` builds the March and the castle into an off-world Folder, then trickles each into
  `folders.Snowfields`. Both builders are pure (no raycasts or lookups on the world), so building off-world changes
  nothing they compute.
- `AsuraBlockoutBuilt` and the part count are still set after both are in.

**Before and after.**

| Evidence | Before | After |
|---|---|---|
| Static review | about 3,600 instances parented in one frame | at most 200 new instances a frame, about 18 frames (0.3 s) |
| Local regression (Lune) | none | new `test_trickle` (11 checks): a castle-shaped tree of 1,000 or more instances arrives over several frames, none over 200, identical tree, every Model keeps its PrimaryPart; a small tree arrives whole with no wait; OverworldService builds both pieces off-world and trickles them. It fails without the change. overworld_blockout passes |
| Studio single-client | 121 to 168 ms frame at the blockout's end | owed: queue 5c, the same boot and delay window |
| Studio multiplayer | n/a | owed: queue 5b |
| Device | none | owed (phone last) |

## Not changed: Bellwood's terrain carve (223 ms at about 91 s)

The orchestrator asked for the carve to be spread over frames. The evidence does not support that change yet.
- **It is already paced.** A probe of the build (`test_vesperhold_loader`'s fake terrain, with the fill volume counted
  per pause) gives 1,477 pauses.
- **The end is light.** The largest frames are early air cuts of about 7.5 million studs³ (two fills), not the end.
  The last seven frames write 0.1 to 2.5 million studs³.
- **The hitch falls at the end.** The 223 ms client frame lands at the carve's end in both runs (91.1 and 91.9 s),
  with almost no new instances.
- **What else happens at the end:** the stalactite balls are written, the cavern lights are parented and
  `Workspace.AsuraCavern` is set.
- **Next:** a short Studio attribution goes in queue 5c. It needs a client capture across t 85 to 95 s and the server
  logging each carve phase's start, and comes before any edit.

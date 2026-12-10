# Lag fixes, December 2026 (perf-lag)

Each fix records:
- the measured cause;
- the owner's agreement;
- what changed;
- before and after, at the same settings.

Evidence types are kept apart: static review, local regression (Lune suites), Studio single-client, Studio multiplayer
and device profiling. Baselines and capture labels are in `BASELINE.md`. Device (phone) rows are deferred: the creator
put mobile work months away (8 Dec, 15:31). Lag players see on a PC is still in scope.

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
| Studio multiplayer | item 5 boot failed (script timeout) | queue 5b on 5925446d (functional only, paging-bound): `AsuraReady` at t 10.1 with no script timeout, both clients in control (80.4, 88.4), boss route ran with harness errors 0. The boot line was not read, so the Dressing time under two players is still owed. `runs/2p-studio-2026-12-08-item5b.md` |
| Device | none | deferred: mobile work is months away (creator, 8 Dec 15:31) |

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
| Studio single-client | arrival 574 ms in 3 frames; travel 310 ms | Queue 5c, 8 Dec, 497951d8, quiet PC, focused, Level21. Neither harness teleport is a fix 2 site, so both are the control: the court arrival took 233 ms in 3 frames (115, 61, 57), and the travel teleport 358 ms (169, 138, 52). No fix 2 site was measured. The court portals are not built in the open world (`BossArenas` returns before them when `Overworld.Active`), so that hook is inert in the live game. Altar travel could not be pressed without editing the player's session. Still owed: an altar-travel press and a return-gate carry. |
| Studio multiplayer | n/a | not measured: 5b ran the boss route with no errors, but its frame data was lost (launch dropped the `EndTest` JSON). Two-player Studio frames are paging-bound here anyway; teleport timing comes from single-client runs and devices |
| Device | none | deferred: mobile work is months away (creator, 8 Dec 15:31) |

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
| Studio single-client | 121 to 168 ms frame at the blockout's end | Queue 5c, 8 Dec, 497951d8: `blockout built in 130.0s: 12708 parts`, and no client frame over 50 ms from t 103 to the travel setup at 132.1 s. Done. |
| Studio multiplayer | n/a | not measured: 5b's server ran well past the point where the blockout ends (about 130 s single-client) with no harness errors; frame data lost (see fix 2 row) |
| Device | none | deferred: mobile work is months away (creator, 8 Dec 15:31) |

## 4. Bellwood's cavern lights are built in slices (8 Dec 2026; attributed in queue 5c)

The carve itself is not the hitch. Queue 5c logged each carve phase on the server (the harness's opt-in
`PerfQA_CarveProbe`, 85d1fa1e) and captured both sides across it.
- **Cause.** `LandmarkWorld.cavernLights` took 202.4 ms of server Lua in a single call at server t 93.1, with no
  yield. It casts the vault rays (`onVault`), lays the veins and the iris (`vein`, `crack`, `glow`) and builds 1,357
  lights. `lights.Parent = model` then parents the whole model in one assignment.
- **Effect.** The server's spike list shows 215.9 ms at t 93.13. The client frame at the same moment (client t 92.64,
  0.49 s clock offset) is 211.4 ms with 4.7 ms of client CPU. In Play Solo the server and client share Studio's
  thread, so the client waits out the server's call. In a live server, the same call stalls every player's server
  for about 200 ms, and the 1,357 lights then replicate in one burst.
- **Ruled out.** Every other phase is light: the basin 13.9 ms (10,220 fills, paced), the cavern shell 5.6 ms
  (14,198 fills), the rest under 3 ms.

**Owner.** perf-lag, under the orchestrator's 07:42 grant (the Bellwood carve). LandmarkWorld is shared with the landmark
loop, which was told at 10:35 that only `World.cavernLights` and the line that parents its lights would change.

**Change** (`src/server/Services/LandmarkWorld.luau`).
- `cavernLights` hands the frame back whenever a slice has run `World.LightsBudget` seconds (4 ms). It checks after each
  vein joint, iris spoke, stalactite try and glowstone ray.
- The check draws no random numbers and keeps the ray order, so the cavern is unchanged.
- `World.Yield` (`task.wait`) and `World.Clock` (`os.clock`) are seams for tests.
- The Bellwood carve now parents the lights (about 1,400 instances) with `Trickle.into` after the stalactite fills,
  not in one assignment. Where `script` is not an Instance (the Lune loaders), it falls back to the plain parent.

| Evidence | Before | After |
|---|---|---|
| Static review | 202 ms in one call; about 1,400 instances parented in one assignment | slices of at most 4 ms; at most 200 new instances a frame |
| Local regression (Lune) | none | new `tools/test_cavern_lights_pace.luau`, 16/0. On the real Bellwood layout with a fake terrain ray and a one-tick-per-ray clock, 1,351 rays, 1,411 instances and 534 fills: the paced build (budget 3 rays) pauses 446 times, never more than 4 rays apart, and matches the unpaced build exactly. On the unfixed LandmarkWorld it fails 9 checks (0 pauses, all 1,351 rays in one call). test_vesperhold_loader 264/0, test_bellwood_fit 13/0, test_landmark_layout 194/0 and test_slice_dressing 1,496/0 all still pass. |
| Studio single-client | 202 ms server call, 215.9 ms server spike, 211.4 ms client frame at t 93 | PASS, queue 5d on a0d28018 (13:10, focused): from `carve cavernShell` (t 81.4) to `carve AsuraCavern` (88.6), no server step and no client frame over 50 ms. `cavernLights` now spans 869.6 ms of wall time in slices. Data in `runs/1p-studio-2026-12-08-item5d/` |
| Studio multiplayer | n/a | not measured: 5b's server ran the Bellwood carve (the run went well past its 93 s point) with no harness errors; no carve probe, and frame data lost |
| Device | none | deferred: mobile work is months away (creator, 8 Dec 15:31) |

## 5. Boot enemies arrive one rig a frame (8 Dec 2026; seen in queue 5e-1)

- **Cause (probable, to be confirmed in 5e-2).** The server stepped 498.6 ms at t 11.30 and 498.1 ms at t 12.33. The
  instance count went from 70.9k to 93.5k, just after the altar sites became ready at 10.3 s.
  `WorldService.Start` populates every region in one loop. Each `AI.SpawnMob` waits (polling 0.1 s) until the ground
  under its spawn is written. After that, the region's remaining spawns run back to back, so its rigs are built in one
  server frame.
- **Effect.** In Play Solo the client waits out the same frame: the 491.8 and 534.5 ms title-screen frames, with about
  2.3 ms of client CPU. On a live server, only the first player on a fresh server meets it, as a half-second stall
  before Begin.
- **Owner.** perf-lag owns the one line (orchestrator, 14:12). The expansion loop, which writes WorldService most, was
  told at 14:15. It has no WorldService edits pending, and its probes wait for `AllReadySeconds` and spawn their own
  foes, so the stagger does not touch them.
- **Change** (`src/server/Services/WorldService.luau`). One `task.wait()` after each boot `AI.SpawnMob`.
- **Cost.** 5e-1 counted 66 entities with one player, so about 65 boot enemies. The last one appears at most 65 frames
  (about 1.1 s at 60 Hz) later. Most spawns already wait on their ground, so the real delay is smaller. Rests and
  respawns (`RespawnRegion`) are unchanged.

| Evidence | Before | After |
|---|---|---|
| Static review | a region's spawns built back to back once its ground is ready | one rig a frame |
| Local regression (Lune) | none | `test_perfqa_harness` checks the yield (42/0). WorldService-driven suites pass: warden stays down 111/0, live world mechanics 1259/0, party scaling 134/0, opening tutorial 124/0, cleared ground 5217/0, recovery lifecycle 109/0, damage share 72/0, ordinary foe fairness 26/0 |
| Studio single-client | two 0.5 s server steps at t 11-12 (5e-1) | 5e-2 (9 Dec 00:41): no server step reached 250 ms from AltarsReadySeconds (13.59) to 5 s after it. Entities rose from 0 to 66 between t 15.7 and 22, and the largest steps were 87.9 ms (1 entity) and 66 ms (5). `runs/1p-studio-2026-12-09-item5e2/` |
| Studio multiplayer | n/a | 5e-2 (functional only, PC paging): boot line 18.58 s, all in WorldService.Start (BASELINE section 7); 67 entities. Clients never pressed Begin, so no control frames. `runs/2p-studio-2026-12-09-item5e2/` |
| Device | none | deferred: mobile work is months away (creator, 8 Dec 15:31) |

## 6. PerfBudget's scan yields inside big regions (8 Dec 2026; Studio only)

- **Cause.** Every 15 s, PerfBudget walks `Map_Overworld` one region per frame. Its `scan=` cost grew from 5.7 to
  22.2 ms as the map filled. Snowfields alone is about 12.4k instances, roughly 11 ms in one frame.
- **Effect.** Studio only: `PerfBudget.Boot` returns nil outside Studio unless `Perf.Enabled` is set, and nothing sets
  it. Players never feel it, but it adds a scan frame to Studio readings every 15 s.
- **Owner.** perf-lag (no other owner; last changed by the 2 Dec R&D pass).
- **Change** (`src/server/Services/PerfBudget.luau`). It tallies `PerfBudget.CHUNK` (2,000) instances between yields.
  Counts and published attributes are unchanged.

| Evidence | Before | After |
|---|---|---|
| Static review | one whole region per frame | at most 2,000 instances a frame |
| Local regression (Lune) | `test_perf_budget` 26/0 | 29/0: the chunk default, yields every CHUNK instances, and a chunked tally equal to one pass |
| Studio single-client | scan 22.2 ms in total, mostly in one frame | still owed: 5e-2's kept log had no `scan=` line, only `HeartbeatHz=45.5 breaches min 55` at t 21, during the boot population |
| Studio multiplayer / Device | n/a (off in live) | n/a |

## 7. Court Landmark shells load off the boot path (9 Dec 2026; seen in queue 5e-2)

- **Cause.** Since 31e3fdad, `BossArenas.dressCourt` placed Wu's Starless Observatory through `VesperholdKit.place`
  inline. That call waits on `LoadAsset` and `CreateMeshPartAsync`, so WorldService.Start held boot for 15.3 s, and with
  it AsuraReady, the client's profile request and the boot enemies.
- **Owner.** Wu's court. The orchestrator approved the fix for Wu (9 Dec 01:05).
- **Change** (`src/server/Services/BossArenas.luau`, 216200d9). `landShell` places each shell on its own thread. The
  primitive stays visible until its shell lands, and a shell that lands after a rebuild is dropped.

| Evidence | Before | After |
|---|---|---|
| Static review | the kit's yields ran inside dressCourt | dressCourt never calls `LandmarkKit.place` or requires the kit |
| Local regression (Lune) | none | `test_court_shells` 22/0 (a parked stub `place`); verify_all SUCCESS 01:38 |
| Studio single-client | 5e-2: boot 15.58 s, World 15.34 s | canon-world item 27 (about 01:44, 1fdbd061): boot 0.33 s, World 0.04 s (BASELINE section 7) |
| Studio multiplayer | 5e-2: boot 18.58 s, World 18.23 s | still owed, with the pressed-through two-player entry |
| Device | none | deferred (mobile months away) |

## 8. RootFollow: client follow for stepping NPC roots (9 Dec 2026; DARK, Studio check failed)

- **Cause it targets.** Server-owned NPC roots reach the client in steps (Combat c19: the Titan at 25.6 changes a second,
  worst 3.7 studs). That reads as judder.
- **Change.** `src/client/Controllers/RootFollow.luau` (ce8ff2ce, 613c6a23). It is off unless the LocalPlayer attribute
  `AsuraRootFollow` is true.

| Evidence | Before | After |
|---|---|---|
| Static review | n/a | the root, hitboxes and server timing are never written; limbs are untouched |
| Local regression (Lune) | none | `test_root_follow` 51/0; verify_all SUCCESS twice (F1v, F1d) |
| Studio single-client (F1s, `runs/1p-studio-2026-12-09-f1s.md`) | Titan: 12% of moving frames over 2x the expected step | **switched on: 67%, worst 7.44 studs, toes below the terrain. FAIL** |
| Studio multiplayer / Device | none | none |

- **Why it failed** (corrected 12:50).
  - The replicated velocity stays at 10.99 studs/s through his stands, while only his facing updates. Trusted, it drew
    the body up to about 2.2 studs ahead of a standing root.
  - Height was predicted, so toes sank on slopes.
  - The body-step count also includes yaw snaps eased over several frames, so it overstates jitter.
  - An earlier note blaming CreatureMotion is withdrawn: it writes the attire welds' C1, RootFollow their C0.
- **Fix F1g** (still dark).
  - The body is drawn on the path through the received updates: a playout clock about one update gap behind, which
    never passes the newest update (zero overshoot) and catches up at up to 1.3x.
  - The replicated velocity is never read, and only the ground plane is drawn.
  - `test_root_follow` 61/0. Its stand-after-a-move case drew 2.36 studs on the old module.
  - Cost: a median lag behind the replicated root of 0.9 studs (Titan pattern) to 2.5 (Digger's 23-frame gaps).
  - **Studio rerun F1r (10 Dec, `runs/1p-studio-2026-12-10-f1r.md`): FAIL.**
    - Switched on, the Titan was drawn up to 8.2 studs behind his root.
    - Planted-foot slide median 6.8 studs, against 1.5 with the follow off.
    - His toes went below the terrain.
    - His root reached the client at only 3 to 7 Hz, with stalls of up to 6.5 s. No client follow can smooth that.
- **State.** RootFollow stays dark and is not switched on.
  - The Titan's visible lag is his server pacing (how often his root moves and replicates), which goes back to its owner.
  - Combat's camera (ad387d46) reads the replicated root while the follow is dark, so nothing changed for players.

## 9. Bellwood's maps load in batches of 64, with retries (10 Dec 2026)

- **Fault.** One `PreloadAsync` of all 865 Hollow maps left 753 reported Failure for the session, and they drew white
  (`runs/1p-studio-2026-12-10-bellwood-textures.md`).
- **Change.** `EnvironmentController.fetchMaps` preloads 64 at a time. Anything not reported Success (Failure, TimedOut,
  no callback before an error) is asked again, at most twice; it returns the ids still failing.
  - Test: `tools/test_hollow_fetch.luau`, 10 checks. Codex reviewed it and found one defect (ids silently dropped when
    PreloadAsync throws mid-batch), fixed before landing.
- **Studio check (10 Dec, single client, no manual retry).**
  - 865 of 865 Success at arrival + 20 s and + 80 s; none still failing.
  - The roofs draw textured.
  - Client texture memory 695 MB against 213 MB with the failures. That is the cost of the maps loading, and it
    counts against the 60 fps floor on smaller machines.
- **Left open.**
  - Pale shapes remain: a band on the tower, twigs, and a faceted mass by Roots20_01. Every map in view reports
    Success, so these are not fetch failures; they went to the Bellwood lead.
  - The arrival frame cost after the fix still needs a reading with the heavy lane idle.

## Not changed: Bellwood's terrain carve (superseded by section 4)

Earlier reasoning, kept for the record:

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

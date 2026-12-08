# Queue 5e-2 run sheet (perf-lag, prepared 8 Dec 2026, 16:02)

The orchestrator hands this over by message, at about 18:15 to 18:30. Nothing is saved, published, or written to a real profile.
Evidence types are recorded apart: Studio single client (part A) and Studio two players (part B).

## What it settles

| Question | Lead from 5e-1 or offline | Settled by |
|---|---|---|
| Are the two 0.5 s server steps at t 11-12 the boot mob burst? | Fixed in 4ddfc5ad: one rig a frame, ~65 mobs | No server step over 250 ms from `map AltarsReadySeconds` to 5 s after it; the spike rows' `entities` rise by one a frame or less |
| Are the t 38-41 steps (64 to 104 ms) the interior carve? | Offline (`BiomeDressing.carveBoxes`): the Amber Cave is 189 boxes (96 Air cuts, at most 84 voxels each) and the grotto 2 boxes (at most 918 voxels). That is one box a frame for about 3.2 s, against a 2.8 s cluster. The timing fits, but each write is tiny. | `map Carved_AmberCave` falls inside or right after the cluster, **and** CarveReplay finds frames over 33 ms whose time is in FillBlock or the physics step. If the replay frames are clean, the cause is the overworld's last tiles (`terrain complete` came at 41.6 s), not the carve. |
| What do the AnimationConstraint joints cost per character? | The 7 Dec runs put whole-server physics at p95 1.2 to 1.5 ms with about 67 characters. If all of it were joints, that is at most about 0.02 ms a character. Those runs may predate the joint upgrade. | JointCostProbe: per-rig physics ms, primitives and contacts, constraint joints against the same rig rebuilt with Motor6D |
| PerfBudget's scan cost | 16-21 ms in one frame before 4ddfc5ad | The `scan=` value in the `[PerfBudget]` lines (now summed across frames, at most 2,000 instances a frame) |

## Before Play (Edit)

1. Check both studio.locks and heavy.lock, then take both studio.locks. Record the head the run is on, and whether SFX's joint fix (queue 37: ActorPose writes Transform on AnimationConstraint joints every frame, plus a Transform-based waist lean) is in it. An animated fighter's cost can change with that fix; the idle-rig A/B cannot. Snapshot HEAD (4ddfc5ad or newer) and sync it with hash guards; befb23f0's AsuraBossAnimations.model.json stays as it is until it lands. The Edit digest must match the snapshot.
2. Inject (in memory only):
   - `PerfQA.server.luau` as ServerScriptService.PerfQA, with `PerfQA.client.luau` and the `PerfQA` RemoteEvent. Attributes: PerfQA_Players 1, PerfQA_Routes "entry", PerfQA_CarveProbe true.
   - `AltarTravelQA.luau` as ServerScriptService.QA_AltarTravel.
   - `JointCostProbe.luau` as ServerScriptService.QA_JointCost.
   - `CarveReplay.luau` as ServerScriptService.QA_CarveReplay.
3. MicroTrap is not needed; the spike rows and marks carry the attribution.

## Part A: single client (about 15 minutes)

1. Play, then Begin Journey (MCP `user_mouse_input`). Let the entry route run to settle. Read `PerfQACall:Invoke("result")`: the boot line, spikes with `entities`, and the `map ...` marks (SiteReady_, AltarsReadySeconds, Carved_*, RegionReadySeconds_*, AllReadySeconds).
2. Once AllReadySeconds is set: `QA_CarveReplay.Call:Invoke("plan")`, then `("replay")`. About 4 s later, read `("read")`.
3. Root pace (orchestrator 19:26, the 19:11 boss brief): inject `RootPaceProbe.luau` as ServerScriptService.QA_RootPace. Take its first reading right after Play, before step 1 presses Begin Journey, and the second here: `Call:Invoke("start", nil, 20, false)` on the nearest boss, and once with drive = true on the nearest NPC. On the client, set `_G.RootPace_Step = "arm"` and run the file, then "read" both sides and compare them with `analyse_rootpace.py` (updates per moving second, stall frames, lag, client-read velocity, StreamingEnabled, ModelStreamingMode). Share the numbers with the Titan.
4. `QA_JointCost.Call:Invoke("census")`, then `("ab", 16, 8)`. About 35 s later, read `("read")`. Record `source`, the joint classes in each window's `place.anatomy`, `rebuilt` and `dropped`, and `perRig`.
5. Altar travel: `QA_AltarTravel.Call:Invoke("place")`, hold Z for at least 0.4 s at the altar (the Rest prompt), through the MCP `user_keyboard_input` (VirtualInputManager from execute_luau is refused), then `("arm")`. Run the client half with `_G.AltarQA_Step = "arm"`, open Travel, click the destination, then read both halves.
6. Before Stop, confirm `workspace:FindFirstChild("QA_JointCost")` is nil (the probe destroys its 16 clones and pad after each window), so none reach the two-player half. Stop. Remove every injected script, the RemoteEvent and the attributes in Edit as well (the harness was injected in Edit). Then check the digest against the snapshot.

## Part B: two players (about 10 minutes, under heavy.lock)

`python tools/qa/perfqa_multiplayer.py launch`, then `wait`, then `fetch outputs/perf/2026-12/runs/2p-studio-2026-12-08-item5e2/server_result.json`. Run the entry route only, with PerfQA_Players 2. This gives the boot line 5b owed and the EndTest frames. Treat it as functional only (the PC pages with two clients); no physics A/B here.

## Record

- Write `runs/1p-studio-2026-12-08-item5e2/` and `runs/2p-studio-2026-12-08-item5e2/`, each with a README, redacted (PLAYER, USERID).
- Update BASELINE section 7 and FIXES 5. If the carve is confirmed, its fix is the owner's: OverworldService, landmark loop and Bellwood.
- Release the locks by rename. Add a ledger row to STUDIO_QUEUE.

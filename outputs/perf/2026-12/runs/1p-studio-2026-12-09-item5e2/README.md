# Queue 5e-2, single client: carve replay, root pace, joint cost, altar travel (9 Dec 2026, Studio single-client)

The raw data for the 5e-2 entry in `../../BASELINE.md` (section 7) and `../../FIXES.md` sections 5 and 6. The run sheet
is `../RUNSHEET_5e2.md`.

- **Build.** Development as synced from the snapshot of 5070bc84 (00:27), which includes the SFX joint fix 37
  (03590af4). Digest 401 / 5,953,451 / 627519367 before and after (cleanup 00:52:24). Play Solo, Studio focused except
  where noted. Nothing saved.
- **Harness.** PerfQA (route `entry`, delay 0, carve probe) with `QA_AltarTravel`, `QA_JointCost`, `QA_CarveReplay`
  and `QA_RootPace`, injected in Edit before Play and removed from Edit after it. Both studio.locks were held from
  00:40:00 and heavy.lock from 00:40:19. Server t 0 = 00:41:25.
- **Redaction.** The player name reads PLAYER and the user id USERID.

## Boot: WorldService.Start now takes 15.3 s

`[Asura] Boot 15.58s to ready; slowest: World 15.34s, Overworld 0.11s, Sanctuary 0.09s, ...` (5e-1: 0.49 s, World
0.03 s). The boot mobs began at t 15.85, when Start reached its populate loop, so the 15 s are spent before it.

- **Probable cause (static review and timing; no profile).** Since 31e3fdad (8 Dec 14:32, after the 5e-1 head)
  `BossArenas.dressCourt` places Wu's Starless Observatory pieces through `VesperholdKit.place`. That calls
  `InsertService:LoadAsset` and `AssetService:CreateMeshPartAsync` and queues for the request slots shared with the
  other kit builders. `BossArenas.build` runs inside `WorldService.Start`, so the boot waits on those loads.
- **What it holds up.** AsuraReady, so the client's profile request (`Bootstrap.client.luau` waits for it). Also
  `onPlayerAdded` for players already present, and the boot enemies. On a live server only the first player on a fresh
  server meets it.
- **Proposed fix, for the court's owner.** Dress Landmark pieces after Start returns, or in a `task.spawn`. The
  primitive stays as the hidden collider, so the fight is unchanged while the shell loads.

## Boot enemies (FIXES 5): confirmed

From AltarsReadySeconds (13.59) to 5 s after it, no server step reached 250 ms. Entities rose from 0 to 66 between
t 15.7 and t 22. The largest steps were 87.9 ms at t 15.69 (1 entity) and 66 ms at t 15.83 (5). The two 0.5 s steps
5e-1 saw at t 11-12 are gone. The early boot steps (683.5 ms at t 0.5, 625.8 at 1.79 and 723.2 at 2.74, 0 entities)
are the map build, as in earlier runs.

## Carve replay: the carve is cheap

After AllReadySeconds (70.87), `QA_CarveReplay` filled each of `carveInteriors`' boxes in order, one a frame:

| Interior | Boxes | Total fill | Worst box | Mean | Frames over 33 ms |
|---|---|---|---|---|---|
| AmberCave | 189 | 7.3 ms | 0.47 ms | 0.04 ms | none |
| UnderCrossingGrotto | 2 | 0.4 ms | 0.31 ms | 0.18 ms | none |

The cluster of 64-104 ms steps at t 38-41 in 5e-1 is therefore the last terrain tiles, not the interiors' carve.
Caveat: the replay writes air over terrain that is already air, which may be cheaper than the first carve.

## Root pace: the client sees a server-owned root every frame

`QA_RootPace` logs the server's root every Heartbeat and the client's copy every RenderStepped, in server time.

- **Title screen, Sparring Phantom (3,222 studs, server-owned, ModelStreamingMode Default).** The client held no copy
  for all 975 frames: StreamingEnabled had streamed it out. Pressing Begin Journey led to the Appearance screen, which
  keeps the character at (0, 603, 920), so a second 20 s run from there (no drive, 1,201 frames) also saw it streamed
  out throughout.
- **Driven, 52 studs away** (the character moved next to it by the server; `Humanoid:MoveTo` ±30 studs every 3 s):

| Reading | Value |
|---|---|
| Window / server moving | 16.3 s / 10.1 s |
| Client position changes | 650: 39.8/s over the window, 64.6/s while the server moved |
| Gap between changes | p50 17 ms, p90 18 ms |
| Client lag behind the server track | p50 185 ms, p90 250 ms (n 119) |
| Client-read velocity while moving | 8.9 studs/s (not 0, unlike the Titan's reading) |
| Client frame / server step, worst | 21 ms / 24 ms |

  The analyser flagged 5 stall frames of 599, longest 1,633 ms. Each long gap falls where the server root moved under
  0.7 studs (the pause between MoveTo legs) or after the server's window closed, so none is a real stall.
  `rootpace_driven_analysis.txt` has the output.

## Joint cost: the AnimationConstraint rigs cost nothing measurable

Census: 91 Humanoid characters. Every one, players included, has 15 AnimationConstraint and 14 BallSocketConstraint
joints. The large groups are Unrelieved Guard ×27 and Oath-Bound Monk ×27 (55-62 parts each).

A/B with 16 clones of the Sparring Phantom on a pad at Y 4000, 8 s a window, about 480 server steps each:

| Window | PhysicsStepTimeMs mean | p95 | Moving | Primitives |
|---|---|---|---|---|
| Pad alone | 0.956 | 1.135 | 3,466 | 22,223 |
| 16 clones, Motor6D (224 constraints dropped, 240 rebuilt) | 0.939 | 1.034 | 3,734 | 22,495 |
| 16 clones as built (AnimationConstraint) | 0.899 | 0.984 | 3,743 | 22,495 |

Per rig: Motor6D −0.001 ms and AnimationConstraint −0.004 ms. Both are within noise, so the joint upgrade is not a lag
source. Caveat: the clones stood idle and were not animating.

## Altar travel (fix 2): smooth

The player was placed at Altar_SnowRefuge. The Rest prompt (Z, 0.4 s hold, 9-stud range) needed the player within
9 studs: they were 9.1 studs away, so the server moved them 4 studs closer. Z was then held 0.9 s through the MCP
keyboard tool. Travel → Primal Bonfire was clicked through the MCP mouse tool.

| Side | Pivot | Worst step before | Pivot step | Worst in the 10 s after | Over 50 ms after |
|---|---|---|---|---|---|
| Server | 16.16 s after arming, 8,064 studs | 19 ms | 16 ms | 36 ms | none |
| Client | 13.09 s after arming | 24 ms | 21 ms | 32 ms | none |

## Other readings

- **A 1.35 s stall at t 125.85 (00:43:31) was the PC, not the game.** No probe of mine ran in Studio between 00:43:14
  and 00:44:32. The client's 1,353.9 ms frame at the same moment used 2.2 ms of CPU. The OS sampler shows Studio's
  working set jumping from 2.94 to 4.19 GB at 00:43:29 and free RAM falling to about 1 GB with 35.7 GB committed. It
  then wrote no row from 00:43:31 to 00:43:33, so the whole machine stalled. Treat it as host memory pressure (the PC
  has 15.1 GB).
- **Steps at t 283, 419-434, 449-450 and 460** follow my own actions: the teleport beside the Phantom, the placement at
  Snow Refuge with the Snowfields dressing around it, and Enter the Path. Studio was also unfocused from client t 425.
- **Errors.** All 23 are texture loads at t 454.6-455.5 that failed with `HttpError: NetFail` (Ossuary Bell Tower
  SurfaceAppearances) when the player arrived at Snow Refuge: the network, not game code.
- **PerfBudget `scan=`** (FIXES 6) was not in the kept log; it stays owed. PerfBudget did warn `HeartbeatHz=45.5
  breaches min 55` at t 21, during the boot population.
- **Client frames by phase** (p95 / max / frames over 100 ms): loading 38.8 / 1,910.9 / 4; title 33.3 / 144.5 / 5;
  transition 18.5 / 1,353.9 / 16; settle 18.6 / 34.3 / 0; end 18.6 / 31.6 / 0.

## Files

- `server_result.json`, `client_summary.json`: the PerfQA result and the client summary.
- `carve_replay.json`, `joint_cost.json`, `altar_travel.txt`: the three probes' readings.
- `rootpace_title_*.txt`, `rootpace_appearance_*.txt`, `rootpace_driven_*.txt`, `rootpace_driven_analysis.txt`: root pace rows (`t,x,z;` on the
  server, `t,x,z,v;` or `t,out;` on the client, server time in ms).
- `os_sampler.csv`: the OS sampler for the whole slot.

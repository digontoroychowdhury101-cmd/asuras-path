# Bellwood retake at the start: near band, walk, memory, start forest. 15 Dec 2026, 12:58-13:03 (single client, Play only, nothing saved)

perf-lag, for the orchestrator's retake list after Bellwood went Persistent (a595c6bc) and the v22 tree landed.
- **Place:** Development as saved after the Bellwood v22 swap (v690, bark tint v692). The tree is **v22, 642 sub-meshes**, per the Bellwood lead's swap record. `Landmark_Bellwood` was already **Persistent** on the server, so a595c6bc is in the place. The client held 2,418 Bellwood parts at 09:36 (2,466 on 13 Dec).
- **How:** one Play through `lane_take` (heavy and Studio held). Studio was in front, the title checked as Development. CPU was 18-41% and 2.6-3.7 GB was free during the reads. "Without Bellwood" means the same spot, with `Landmark_Bellwood` unparented on the client for 6 s and then restored.
- **Void take before this one:** at 09:34 two Studios were open, and my focus script raised the start-page one. That Play ran unfocused at a steady 16 fps, so its frame times are void. Its triangle, call and memory counts agree with the table below.

| Spot (6 s, facing the temple) | fps | p95 / max ms | render CPU / GPU p95 ms | tris / calls |
|---|---|---|---|---|
| Glade spawn (-2200, -1440), with Bellwood | 60 | 18.6 / 27.8 | 6.3 / 3.7 | 1,591 k / 592 |
| Glade spawn, without Bellwood | 60 | 18.5 / 28.9 | 6.4 / 3.4 | 1,581 k / 586 |
| 130 studs down the road (-2321, -1513), with Bellwood | 60 | 18.3 / 19.0 | 5.7 / 4.0 | 1,806 k / 627 |
| 130 studs down the road, without Bellwood | 60 | 18.4 / 19.2 | 5.5 / 3.5 | 1,796 k / 620 |
| Start forest, standing at the spawn facing west | 60 | 18.1 / 24.9 | 5.7 / 4.0 | 1,647 k / 676 |

**Reading:**
- **Bellwood near the start costs about 10 k triangles and 6-7 draw calls, and no frame time.** Both spots hold 60 fps with and without it, so Bellwood cannot be what drops the near band. No floor fails.
- **The 45 ms walk frame of 13 Dec is gone.** One lap of the glade walk had 1,711 frames in 29 s and none over 33 ms. I could not name its cause, because it did not happen.
  - The MicroProfiler run straight after showed one 472 ms frame. That frame is the profiler starting its capture: the same walk had no slow frame without it, and no scope in the capture is longer than 10 ms.
- **Render cost is under the 120 fps aim** (8.3 ms) everywhere here: CPU p95 at most 6.4 ms, GPU at most 4.0 ms. Studio caps the frame at 60, so 120 fps itself is not shown.
- **Start forest, west:** shadows draw 2.0 M of the frame's 3.66 M pass triangles and 827 of its 1,503 calls. Shadows are still the largest cost, as in the 12 Dec census. Only the west camera was kept: the harness printed one line per direction, and the runner logged only the last. N, E and S were not recorded.
- **Memory after v22:** 2,342 MB in total at the glade once the world was built, and 2,375 MB 130 studs down the road. That is 2,329 MB on 13 Dec with Persistent and the v21 tree, so v22 adds roughly 15-45 MB.

Raw log: kept in the session scratchpad (bwt4.out), not committed.

## Start forest, four directions (bwf3, 16 Dec 20:18-20:20)

Valid: CPU 7-21%, free RAM 2.7-3.4 GB, Studio in front, read after TerrainDone = TerrainTotal. Standing at the glade spawn (-2200, -1440), 6 s per direction. The census counts parts within 300 studs and in front of the camera.

| Facing | fps | p95 / max ms | render CPU p50 / p95 | GPU p95 | tris / calls | Shadows pass | heartbeat / physics p95 | casters / fx / lights (shadowed) |
|---|---|---|---|---|---|---|---|---|
| N | 60 | 18.4 / 18.9 | 4.2 / 4.6 | 3.2 | 1,364k / 623 | 1,919k / 699 | 0.3 / 0.5 | 64 / 0 / 0 |
| E | 60 | 18.5 / 32.1 | 4.4 / 5.5 | 3.8 | 1,621k / 638 | 1,839k / 691 | 0.4 / 0.6 | 75 / 0 / 0 |
| S | 60 | 18.4 / 29.0 | 4.9 / 5.3 | 4.0 | 1,621k / 637 | 1,833k / 692 | 0.4 / 0.5 | 167 / 2 / 7 (4) |
| W | 60 | 18.5 / 30.2 | 4.9 / **14.9** | 4.0 | 1,621k / 637 | 1,840k / 691 | 0.4 / 0.5 | 110 / 0 / 4 (4) |

- All four views pass the 60 fps floor: nothing over 33 ms, nothing over 50.
- Three of four views meet the 120 aim (render p95 at most 8.3 ms). West misses it: its median is 4.9 ms, the same as south, but at least 5% of its frames cost over 14.9 ms. Triangles and calls match east and south, so this is a burst, not standing load. It is being re-read in the next take.
- Ranked cause, all views: the shadow pass. It draws 1.83-1.92M triangles and 691-699 calls, more than the visible opaque pass (0.97-1.22M / 258-270) and more than half of all 1.32-1.33k calls. Scripts (heartbeat p95 0.4 ms), physics (0.6 ms) and effects (0-2 emitters in view) are not causes. Terrain is 224k / 246 calls and grass 161k / 50 in every view.
- Fix: none here. The casters are forest planting, which forest-look owns, so its numbers go to forest-look on the board.

## Three heaviest places, plus the west repeat (bwp1, 16 Dec 21:07-21:11)

Valid: CPU 15-56% before each read (under the 80% void line), free RAM 3.0-3.7 GB, Studio in front, read after TerrainDone = TerrainTotal. One view per place, 8 s each. Positions: the Bell Terrace altar facing the temple; west of the basin facing the temple; the Sanctuary facing its inner side; the glade spawn facing west.

| Place | fps | p95 / max ms | render CPU p95 | GPU p95 | tris / calls | Shadows pass | heartbeat / physics p95 | casters / fx / lights (shadowed) |
|---|---|---|---|---|---|---|---|---|
| Bellwood approach | 60 | 18.6 / 23.8 | 6.3 | 5.0 | 2,656k / 803 | 6,350k / 1,478 | 0.5 / 0.7 | 180 / 3 / 1 (0) |
| Bellwood temple basin | 60 | 18.4 / 19.3 | 6.2 | 4.7 | 1,409k / 358 | **16,820k / 2,521** | 0.5 / 0.6 | 220 / 20 / 2 (0) |
| Lobby | 60 | 18.6 / 19.4 | 6.3 | 4.9 | 1,242k / 424 | 1,743k / 428 | 0.5 / 0.4 | 301 / 8 / 18 (13) |
| Forest W, repeat | 60 | 18.3 / 19.2 | 6.0 | 4.2 | 1,621k / 638 | 1,931k / 778 | 0.5 / 0.5 | 117 / 0 / 16 (4) |

- Every place passes the 60 fps floor, and every place meets the 120 aim: render CPU p95 6.0-6.3 ms, GPU p95 at most 5.0 ms.
- The west burst did not come back (6.0 against 14.9), so the bwf3 figure was a one-off: likely streaming or a background task during that read. West now meets the aim.
- Ranked cause: again the shadow pass. At the temple basin it draws 16.8M triangles and 2,521 calls for a view whose visible opaque pass is 0.89M / 89. On the approach it draws 6.35M / 1,478, against 2.07M / 318 visible. This machine has the headroom: the GPU spends 4.7 ms. Weaker GPUs will feel it first, and it is the one big lever left. Scripts, physics and effects are not causes anywhere.
- Fix: none yet. Turning off CastShadow changes the look unless the piece's shadow can't be seen (buried, inside other geometry, or under a canopy that is already in shadow). Finding those needs a caster census by model at the basin. That is the next step.

## Reread after the 17-19 Dec landings (bws1, 20 Dec 07:55-08:00)

Valid: idle 60 fps at every spot (well above the 30 void line), CPU 18-50% before each read, free RAM 2.9-4.8 GB, Studio in front, read after WORLD_BUILT. Place v774, origin 502c8662. Same positions and method as bwp1.

| Place | fps | p95 / max ms | render CPU p95 | GPU p95 | tris / calls | Shadows pass | heartbeat / physics p95 | CPU / free RAM |
|---|---|---|---|---|---|---|---|---|
| Bellwood temple basin | 59.7 | 19.1 / 41.9 | **8.5** | 4.9 | 1,409k / 356 | **17,694k / 2,603** | 0.7 / 1.0 | 39% / 3.6 GB |
| Bellwood approach | 60 | 18.6 / 24.2 | 7.5 | 5.9 | 3,257k / 933 | 7,286k / 1,648 | 0.7 / 0.6 | 18% / 3.9 GB |
| Lobby | 60 | 18.5 / 19.2 | 6.9 | 2.2 | 1,260k / 442 | 537k / 159 | 0.5 / 0.5 | 34% / 3.8 GB |
| Forest W | 60 | 18.6 / 19.8 | 7.6 | 4.4 | 1,598k / 658 | 1,849k / 726 | 0.7 / 0.7 | 50% / 2.9 GB |

- All four pass the 60 fps floor: p95 at most 19.1 ms, nothing over 50 ms.
- Three of four meet the 120 aim. The basin misses it by 0.2 ms (8.5 against 8.3). Render CPU p95 rose 0.9-2.3 ms at every place since 16 Dec. The approach drew 0.6M more triangles and 130 more calls, from the 17-19 Dec landings.
- Basin shadow test: the enclosed-caster finder found 0 of the 158 Landmark_Bellwood casters that no upward ray reaches. Every caster's shadow can be seen, so there is no look-neutral CastShadow cut, and nothing was landed. The before and after reads differ only by noise (17.69M against 17.51M shadow triangles).
- Ranked cause, unchanged: the basin shadow pass, 17.7M triangles and 2,603 calls, against a visible opaque pass of 0.89M / 87. Any further cut there changes the look, which is the creator's call.
- Biome-dressing spot: no read. densest.luau found no pieces, because BiomeDressingService builds a region only when a player is inside its range. A second short take (bwb1) reads the mountain, snow and basin clusters.

## Biome dressing (99e54cfa), second short take (bwb1, 20 Dec 13:01-13:06)

The view stands 140 studs east of the densest cell of the 23 new biome-dressing slots near each cluster, after waiting for the region to build. Studio was in front, the world was built, and the frame rate was 60 between reads.

| Spot | pieces in cell | fps | p95 / max ms | render CPU p95 | GPU p95 | tris / calls | Shadows pass | CPU / free RAM |
|---|---|---|---|---|---|---|---|---|
| Mountain refuge (-7694, -6584) | 12 | 60 | 18.2 / 19.1 | 3.3 | 1.5 | 296k / 300 | 680k / 376 | 20% / 3.0 GB |
| Snow refuge (-3429, -6400) | 1 | *void* | 18.5 / 468.7 | 4.9 | 2.6 | 1,162k / 295 | 2,644k / 703 | **95%** / 2.2 GB |
| Basin dune ruin (-9510, -1399) | 9 | 60 | 18.3 / 19.5 | 5.1 | 1.6 | 350k / 399 | 558k / 379 | 35% / 2.7 GB |

- The mountain and basin clusters pass the floor and the 120 aim, with render CPU p95 at most 5.1 ms. The new kit meshes are not a frame-cost risk there.
- The snow read is void: CPU was at 95% before it, and only 1 piece had built. Its single 469 ms frame cannot be told apart from the machine load. It is being reread (bwb2) at the refuge and the pass cairn ring, after waiting for at least 4 pieces to build.

## Snow reread (bwb2, 20 Dec 16:32-16:35)

Valid: CPU 40% / 15% before the reads, free RAM 2.6-2.7 GB, Studio in front, world built, at least 4 pieces built in the cell before reading.

| Spot | pieces in cell | fps | p95 / max ms | >50 / >100 | render CPU p95 | GPU p95 | tris / calls | Shadows pass | heartbeat p95 |
|---|---|---|---|---|---|---|---|---|---|
| Snow refuge (-3454, -6461) | 8 | **42.1** | **29.2 / 549.8** | 9 / 7 | 8.3 | 5.7 | 1,016k / 363 | 1,652k / 600 | 1.2 |
| Snow pass cairn (-5411, -6825) | 8 | 60 | 18.4 / 19.2 | 0 / 0 | 4.6 | 1.9 | 270k / 317 | 798k / 591 | 0.6 |

- The snow refuge **fails the 60 fps floor**: 7 frames over 100 ms, and the worst is 550 ms. The bwb1 read there also had a 469 ms frame, so the stall is repeatable at this spot and not machine load.
- Rendering is not the cause. Render CPU p95 is 8.3 ms and GPU p95 is 5.7 ms, while the frames stall for 100-550 ms. Those are hitches, not standing load. The suspects, unmeasured: the region still building pieces near the player (the BiomeDressing sweep), streaming, or terrain at the refuge. Finding it needs a MicroProfiler or script-profiler capture at this spot.
- The snow pass cairn passes the floor and the 120 aim.

## snc1: snow refuge stall capture (20 Dec 19:00-19:05, valid: CPU 35/41/19%, free RAM 2.5-2.8 GB, Studio in front)

Method: terrain done + 60 s, start 300 studs east (-3154, -6461), Humanoid walk to (-3454, -6461), 30 s stand. Logged on server and client: every frame over 50 ms with the instances parented under BiomeDressing and workspace in that frame, plus per second the same counts, client receive kbps and Perf terrain/instance counters. Server ScriptProfiler at 1 kHz. Client MicroProfiler snapshot every 2 s.

- The walk stuck after 46 s, 169 studs short. The stand was at about (-3285, -6461), not at the refuge itself.
- Two stalls, the only frames over 50 ms in about 115 s. Each hit server and client in the same frame (Studio Play runs both in one process).
  - S1: 478 ms, ending 807.73 s. It ended 70 ms before the harness's next step, as the MicroProfiler turn-on call returned. Probably the harness; not counted.
  - S2: 661 ms (server 654), 816.73-817.39 s, 9 s into the walk.
- S2 evidence:
  - The stall frame itself parented 0 instances under BiomeDressing and 0 in workspace, on both sides.
  - The 1.7 s before it brought 32 new biome pieces (22 in second 815, 10 in 816 before the stall). Client receive peaked at 486 kbps that second against a 290 baseline.
  - No terrain counter change near it.
  - Server Luau: nothing of stall size in the profile. BiomeDressingService is not in the top 20; the top is CharacterService step and AIService. Its build yields every 2.5 ms (pace).
  - The 30 s stand afterwards had no frame over 50 ms.
- Reading: the stall is the client's first handling of newly replicated dressing pieces (template MeshPart clones with SurfaceAppearance), on the engine side. It is not a server Luau build step and not terrain.
  - Other bursts (26 pieces in 812, 85 in 806) did not stall, so it is not a per-piece parenting cost.
  - Not proven: the MicroProfiler scan found no frame over 100 ms in its snapshots, and the client ScriptProfiler did not start ("Unable to cast value to Object"). Client Luau and the engine scope are unmeasured.
- File: src/server/Services/BiomeDressingService.luau, owner landmark-biome. No fix made.

## snc2: snow refuge A/B (20 Dec 22:21-22:34): VOID, harness failures, nothing decided

- **CPU:** the gate before each walk read 100% (pass A) and 91% (pass B), so both passes are void.
- **Walk:** it never moved in either pass. The pathfinding loop counted the path's first waypoint, the start itself, as no progress and recomputed 896 paths in 90 s. The player stood at (-3154, -6461) throughout, no dressing piece arrived (bd+0 every second), and the refuge's standing fps was not read.
- **Preload:** bare id strings failed, 111 of 111 in 0.1 s. It needs instances (Decal, SpecialMesh).
- **MicroProfiler:** the default buffers held only 20-34 frames, about 0.5 s, so polls every 2 s covered about a quarter of the time. This explains snc1's empty scan.
- **What worked:**
  - The client script profiler now starts. LandscapeBudget sweep and step lead the client list, LandscapePeakMs is 0.71-0.74 ms and FoliagePeakUpdateMs 0.03 ms.
  - Standing 300 studs east of the refuge ran 60 frames every second in both passes.
  - Pass B had one 245 ms stall (server 232 ms), about 3 s before its walk started, as the harness started the profilers and loggers. It counts as a harness stall, like snc1 S1.
- **Fixed for a rerun, syntax-checked only:**
  - the walk starts from waypoint 2;
  - the preload goes through SpecialMesh and Decal instances;
  - the MicroProfiler memory target is 128 MB, polled every 1 s.

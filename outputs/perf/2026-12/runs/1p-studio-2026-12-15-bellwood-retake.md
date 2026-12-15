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

# Scene sweep against 60 and 120 fps: Studio single client, 10 Dec 2026

perf-lag for the orchestrator, after the creator set the bar: "Every scene must at a minimum be 60fps if not 120fps".
- Studio lane 18:08 to 18:25. Mainline f597ad42, synced from a git-archive snapshot. Nothing saved; QA objects removed (0
  left).
- Studio was in front: GPU time was never 0, so no row is throttled.
- Evidence type: Studio single-client. Client and server share this PC: 8 cores, 15.1 GB RAM, with other chats running.
  PC load is beside every row; rows marked STARVED were taken at 95% CPU or more, or under 1 GB free.

## How each row was read

- **Frame:** the client's whole-frame time (RenderStepped). Studio caps at 60, so 16.7 ms is the cap.
- **Render CPU and GPU:** `Stats.RenderCPUFrameTime` and `RenderGPUFrameTime`, uncapped and read only. They show the 120
  headroom.
- **Heartbeat and physics:** `Stats.HeartbeatTimeMs` and `PhysicsStepTimeMs` on the client. Both stay at or under 1 ms,
  so script and physics time do not decide either verdict. The MicroProfiler split was not taken: no scene missed the
  floor standing still.
- **Triangles and draw calls:** `Stats.SceneTriangleCount` and `SceneDrawcallCount`. The triangle count includes the
  shadow and depth passes.
- **Texture:** `GetMemoryUsageMbForTag(GraphicsTexture)`.
- **Standing:** 20 to 30 s still, at least 4 s after arriving, with the camera on the scene.
- **Arrival:** the 4 s from the teleport until the player stands still.
  - The harness teleport (`CharacterService.Teleport`) does not wait for the destination to stream in.
  - The game's own travel does: altar travel, boss portals and the sanctuary pre-stream behind a fade (`PreStream`, 8
    Dec). So arrival rows are the worst case, not what a player sees on fast travel.
- **60 verdict:** pass if p95 is 20 ms or less and no frame is over 100 ms.
- **120 verdict:** pass if render CPU and GPU p95 are both 8.3 ms or less.

## Results

| Scene | Frame p50 / p95 / max ms | Frames >50 / >100 | Render CPU p50 / p95 | GPU p50 / p95 | Heartbeat / physics p50 | Tris | Draw calls | Instances | Texture MB | PC CPU / min free | 60 | 120 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Title (run 1) | 18.5 / 35.9 / 211 | 11 / 3 | 3.8 / 6.7 | 1.9 / 3.7 | 0.2 / 0.4 | 173k | 771 | 79.7k | 269 | 100% / 0.4 GB STARVED | FAIL | pass |
| Title (run 2) | 18.7 / 35.8 / 55 | 2 / 0 | 3.6 / 5.0 | 1.9 / 3.7 | 0.2 / 0.4 | 173k | 758 | 79.7k | 264 | 98% / 1.6 GB STARVED | FAIL | pass |
| Lobby, standing | 16.7 / 18.4 / 57 | 1 / 0 | 5.9 / 6.8 | 2.6 / 3.6 | 0.2 / 0.3 | 1.38 M | 521 | 78.1k | 227 | 73% / 2.3 GB | pass | pass |
| Bellwood approach, arrival | 16.8 / 28.0 / 419 | 5 / 4 | 9.8 / 16.6 | 3.0 / 4.6 | 0.5 / 1.0 | 0.76 M | 439 | 92.0k | 202 | 90% / 1.9 GB | FAIL | miss |
| Bellwood approach, standing (3 reads) | 16.6 to 16.7 / 18.3 to 18.7 / 27 | 0 / 0 | 6.0 to 7.6 / 7.2 to 10.0 | 4.8 / 5.2 to 5.5 | 0.3 / 0.4 | 1.18 to 1.35 M | 473 to 551 | 97 to 100k | 198 to 201 | 51 to 80% / 1.5 to 1.8 GB | pass | borderline |
| Bellwood temple (basin), arrival | 16.8 / 26.2 / 184 | 4 / 2 | 9.1 / 20.8 | 1.9 / 4.6 | 0.5 / 0.7 | 1.58 M | 591 | 93.7k | 434 | 99% / 1.0 GB STARVED | FAIL | miss |
| Bellwood temple (basin), standing | 16.7 / 18.6 / 74 | 2 / 0 | 5.5 / 7.1 | 1.8 / 2.0 | 0.4 / 0.4 | 1.59 M | 621 | 93.7k | 434 | 66% / 1.1 GB | pass | pass |
| Twins court, fight (gap run) | 16.6 / 19.0 | 0 / 0 | 5.1 to 5.3 / 6.2 to 6.6 | 3.1 to 3.6 / 3.8 to 3.9 | | 1.22 M | 366 | 88.5k | | 55 to 85% | pass | pass |
| Underhall, Titan's hall, arrival | 16.6 / 36.5 / 169 | 6 / 3 | 9.0 / 14.3 | 2.6 / 3.2 | 0.4 / 0.8 | 1.10 M | 382 | 84.9k | 202 | 92% / 2.1 GB | FAIL | miss |
| Underhall, Titan's hall, standing | 16.7 / 18.4 / 52 | 1 / 0 | 5.0 / 6.4 | 2.5 / 2.8 | 0.2 / 0.3 | 1.10 M | 382 | 89.6k | 198 | 78% / 1.7 GB | pass | pass |
| Wyrm apex (outside the court), arrival | 16.9 / 27.1 / 145 | 6 / 1 | 4.0 / 8.7 | 1.3 / 1.5 | 0.4 / 0.3 | 125k | 101 | 83.9k | 267 | 69% / 2.2 GB | FAIL | miss |
| Wyrm apex, standing | 16.7 / 18.4 / 44 | 0 / 0 | 3.3 / 4.3 | 1.3 / 1.7 | 0.3 / 0.2 | 125k | 101 | 83.7k | 197 | 59% / 2.3 GB | pass | pass |
| Headwater Gorge vista, arrival | 16.9 / 29.9 / 64 | 2 / 0 | 5.0 / 14.3 | 3.0 / 3.5 | 0.4 / 0.4 | 1.53 M | 453 | 91.2k | 199 | 47% / 3.0 GB | FAIL | miss |
| Headwater Gorge vista, standing | 16.7 / 18.3 / 27 | 0 / 0 | 4.8 / 6.3 | 3.0 / 3.3 | 0.3 / 0.3 | 1.54 M | 460 | 91.4k | 200 | 44% / 2.7 GB | pass | pass |
| Amberfall vista, arrival | 16.4 / 24.8 / 149 | 4 / 3 | 8.4 / 15.2 | 2.9 / 3.7 | 0.4 / 0.8 | 1.11 M | 414 | 89.1k | 203 | 67% / 2.1 GB | FAIL | miss |
| Amberfall vista, standing | 16.7 / 18.6 / 29 | 0 / 0 | 5.0 / 7.7 | 3.2 / 3.9 | 0.3 / 0.3 | 1.13 M | 423 | 89.8k | 241 | 54% / 0.5 GB STARVED | pass | pass |

- The first Underhall row in run 1 stood on the shelf above the hall (Y 248), so it is replaced by run 2's row inside the
  hall (Y 165).
- The Titan and Wyrm fights were not run in this sweep.
  - The Wyrm fight's earlier baseline is in BASELINE section 3.3: median 16.6 to 17.0 ms, with move spikes.
  - The Twins fight is the one fight measured against both bars.

## What this says

- **Every scene holds 60 fps standing still**, and every one except the Bellwood approach is inside the 120 render budget.
  - The approach read render CPU p95 7.2, 8.3 and 10.0 ms in three standing reads, which is borderline.
  - It has the most instances (97k to 100k) and draw calls (up to 551) of any outdoor view.
- **Arrival is what fails the floor.**
  - A teleport without pre-streaming gives 1 to 4 frames over 100 ms (worst 419 ms at the Bellwood approach) and render
    CPU p95 up to 21 ms while the destination streams in.
  - The game's own travel pre-streams behind a fade. That path was not measured in this sweep.
- **The title screen fails the floor** (p95 36 ms), while the server builds the world (Bellwood's warm-up alone takes 74
  s) on a starved PC. Its render cost is low (CPU p95 5 to 7 ms), so the cost is the world build sharing this PC, not the
  title's drawing. A live client does not share a machine with its server.
- **Bellwood's basin holds 434 MB of textures**, twice any other scene (198 to 269 MB). With the 753 maps that fail on
  arrival still white, the full set would be larger (`runs/1p-studio-2026-12-10-bellwood-textures.md`).

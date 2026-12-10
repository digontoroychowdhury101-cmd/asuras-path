# Frame readings on v572 with the title gone: Studio single client, 11 Dec 2026

perf-lag, studio lane `quietfps2-0311`, claimed 06:30:03 and released 06:41:01. heavy.lock was held as a floating hold from
06:31:04 to 06:41:01, so no verify_all ran beside it. Edit was synced from a git-archive snapshot of a125e575. Nothing was
saved. Every QA object was injected in memory, and Play was stopped at the end.

Evidence type: Studio single client. Studio's client and server share this PC. Studio caps frames at 60, so the 120
aim is judged by the uncapped render cost (`RenderCPUFrameTime` and `RenderGPUFrameTime`, p95 at or under 8.3 ms). The
60 floor passes when frame p95 is at or under 20 ms and no frame goes over 100 ms. Not measured: a live server, devices,
or several players.

## Machine load

- **At the claim (06:31:11):** 71% CPU and 2,970 MB free.
- **Process sizes:**
  - claude: 21 processes, 1,943 MB.
  - RobloxStudioBeta: 1,606 MB.
  - chrome: 15 processes, 740 MB.
  - Discord: 6 processes, 583 MB.
  - blender: idle, 10 MB.
- **Roblox player:** no process was found under that name. The orchestrator's note said a player sits in the tray.
- **CPU and free RAM** were logged before each part and are in the rows below.

## The title is gone before every reading

- **Opening flow.** Part 1 walked the flow with `tools/qa/OpeningFlow.luau`: Begin Journey, creation, Understood and the
  prologue. It returned `DONE` at 06:32:54.
- **Title checks.** The client check (`_G.QA_TitleOnly`) returned `TITLE_GONE` five times:
  - before the scene readings;
  - after part 1;
  - before Skarn;
  - before Cairn;
  - before the swipes.
- **What the check covers.** None of these was left: AsuraTitleSky and AsuraTitleAtmosphere in Lighting, AsuraTitleScene
  in Workspace, and AsuraTitleDOF, AsuraTitleBloom, AsuraTitleSunRays and AsuraTitleGrade on the camera.
- **The title row** was taken on purpose, before Begin Journey.

## Scenes (part 1; arrival rows follow an un-faded teleport)

| Scene | Frame p50 / p95 / max ms | >50 / >100 ms | Render CPU p50 / p95 | Render GPU p50 / p95 | Tris | Draw calls | Texture MB | PC CPU / min free RAM | 60 | 120 |
|---|---|---|---|---|---|---|---|---|---|---|
| title (before Begin) | 18.5 / 35.2 / 94.8 | 7 / 0 | 3.4 / 4.8 | 1.9 / 1.9 | 173k | 759 | 242 | 100% / 1.7 GB, starved | FAIL | pass |
| arrive lobby | 16.7 / 18.4 / 19.1 | 0 / 0 | 5.9 / 7.2 | 3.2 / 3.6 | 1.38M | 525 | 205 | 70% / 3.1 GB | pass | pass |
| lobby | 16.7 / 18.4 / 50.9 | 1 / 0 | 5.1 / 6.2 | 2.3 / 3.1 | 1.38M | 527 | 205 | 56% / 2.9 GB | pass | pass |
| arrive Bellwood approach | 16.7 / 31.8 / 371.7 | 5 / 3 | 9.1 / 17.8 | 3.0 / 4.3 | 747k | 443 | 180 | 65% / 2.5 GB | FAIL | miss |
| Bellwood approach | 16.7 / 18.6 / 33.6 | 0 / 0 | 6.0 / 8.3 | 4.5 / 4.7 | 1.18M | 480 | 182 | 62% / 1.5 GB | pass | pass (at the line) |
| arrive Bellwood temple | 16.8 / 19.1 / 160.2 | 3 / 2 | 5.3 / 9.8 | 1.9 / 2.2 | 1.59M | 628 | 244 | 85% / 2.5 GB | FAIL | miss |
| Bellwood temple | 16.7 / 18.5 / 29.6 | 0 / 0 | 4.5 / 6.0 | 1.8 / 1.9 | 1.59M | 628 | 416 | 75% / 2.1 GB | pass | pass |

- **Standing still, every scene holds 60, and the 120 render budget holds.** The Bellwood approach sits right at 8.3 ms.
- **The title still fails the floor.** The PC was at 100% CPU while the server built the world. A live client does not
  share a machine with its server, so this row is not a client reading.
- **Arrival after an un-faded teleport still fails the floor.**
  - The Bellwood approach has 3 frames over 100 ms, the worst 372 ms. The 10 Dec 19:35 rerun, taken at 96 to 100% CPU,
    read 487 ms.
  - The temple has 2 frames over 100 ms, the worst 160 ms.
  - This time the PC was not starved, so these are stream-in, not host load. The fix stays PreStream plus a fade on the
    long moves in BASELINE's list.

## Altar travel (part 2): not measured

The harness placed the player at Bell Terrace and then at Snow Refuge, and pressed E at each. Neither altar kindled; only
the sanctuary bonfire stayed kindled. With nothing to travel to, the menu offered no Travel button, and neither watch
saw a pivot. Next time, kindle the two altars on the server (the same call the prompt makes) before opening the menu.

## Fights on v572 (parts 3 and 4)

Frames are grouped by the attack showing on the boss (`AsuraBossAttack`). The player swung Lights within 30 studs and
was protected from knockout.

| Fight / attack | Frames | Frame p50 / p95 / max ms | >50 / >100 | Render CPU p50 / p95 | Render GPU p50 / p95 | Tris | Calls | Beams p50 / max | 60 | 120 |
|---|---|---|---|---|---|---|---|---|---|---|
| Skarn, before the gate | 1,198 | 16.6 / 18.5 / 59.1 | 1 / 0 | 3.2 / 3.9 | 1.2 / 1.4 | 86k | 68 | 0 / 0 | pass | pass |
| Skarn, Leap (54 s) | 3,609 | 16.6 / 18.7 / 58.8 | 2 / 0 | 3.1 / 3.8 | 1.7 / 2.5 | 312k | 85 | 0 / 9 | pass | pass |
| Skarn, Breath | 412 | 16.7 / 18.7 / 21.7 | 0 / 0 | 3.1 / 3.4 | 2.0 / 2.6 | 312k | 77 | 0 / 0 | pass | pass |
| Skarn, Tail | 153 | 16.5 / 18.5 / 22.9 | 0 / 0 | 3.2 / 3.6 | 1.5 / 1.6 | 371k | 100 | 3 / 11 | pass | pass |
| Skarn, WingSweep | 151 | 16.9 / 19.0 / 22.9 | 0 / 0 | 3.7 / 5.4 | 1.5 / 2.5 | 371k | 93 | 0 / 4 | pass | pass |
| Cairn, before the spawn | 1,202 | 16.6 / 18.5 / 29.9 | 0 / 0 | 4.2 / 5.5 | 2.9 / 3.2 | 1.19M | 383 | 0 / 0 | pass | pass |
| Cairn, Shockwave | 1,238 | 16.6 / 18.8 / 21.0 | 0 / 0 | 4.6 / 6.1 | 3.3 / 3.6 | 1.47M | 395 | 2 / 4 | pass | pass |
| Cairn, Ritual | 716 | 16.6 / 18.6 / 45.5 | 0 / 0 | 4.4 / 5.5 | 3.2 / 3.4 | 1.47M | 397 | 2 / 4 | pass | pass |
| Cairn, PerilousGrab | 546 | 16.5 / 18.7 / 21.7 | 0 / 0 | 5.3 / 6.5 | 3.3 / 3.6 | 1.47M | 397 | 2 / 4 | pass | pass |
| Cairn, between attacks | 2,005 | 16.6 / 18.6 / 42.2 | 0 / 0 | 4.7 / 6.2 | 3.3 / 3.7 | 1.47M | 393 | 0 / 4 | pass | pass |

- **Both fights hold 60 with room to spare, and the 120 render budget.**
  - The heaviest attack on screen is Cairn's PerilousGrab, at render CPU p95 6.5 ms.
  - The Titan in view adds about 0.4 ms of GPU over his empty site.
- **Machine load.** The PC ran at 29 to 47% CPU with 3.4 to 4.7 GB free.

## Swipe Beam budget, today's build (part 5)

This is four players' worth of swipes on one client, not a four-player figure. The player and three spawned Jian fighters
stood 10 studs apart and each pushed a Light every 0.5 s for 20 s, 40 pushes each. It leaves out three other clients'
animation and replication.

| Condition | Frames | Frame p50 / p95 / max ms | Render CPU p50 / p95 | Render GPU p50 / p95 | Beams p50 / max | 60 | 120 |
|---|---|---|---|---|---|---|---|
| idle, four fighters | 600 | 16.7 / 18.6 / 19.6 | 4.8 / 5.8 | 3.1 / 3.3 | 0 / 0 | pass | pass |
| four swinging | 1,226 | 16.6 / 19.0 / 27.8 | 4.7 / 5.9 | 3.1 / 3.3 | 7 / 14 | pass | pass |

- **Today's weapon trails cost nothing measurable:** render CPU p95 rose by 0.1 ms with up to 14 Beams live.
- **This is the "before" reading.** The same harness reruns once styl-vfx's 16-Beam swipe surface lands.

# Lag baselines, December 2026

Lag pass (perf-lag session, started by the orchestrator), 7 to 8 December 2026 AEDT. Development place 118614906972571.

- **Raw numbers.** `runs/1p-studio-2026-12-07-run1.md` and `runs/2p-studio-2026-12-07-attempt1-degraded.md`. Runs 2 and 3
  are summarised in full here.
- **Earlier work, kept as it was.**
  - `outputs/claude-followup-2026-10-21/F01_BASELINE.md`: October, older build.
  - `outputs/research/asuras-path-development/perf-baseline.md`.
  - `outputs/research/asuras-path-development/perf-scripts.md`: static leads.
  - `outputs/research-2026-11-26/vesperhold-perf-baseline-proposal.md`.
  - `.scratch/asuras-open-world/issues/18-performance-budget.md`.
- **Fixes and retests** go in `FIXES.md`.

## The bar (creator, 10 Dec 2026)

"Every scene must at a minimum be 60fps if not 120fps."
- **Floor:** a 16.6 ms frame.
- **Aim:** 8.3 ms.
- Studio caps at 60 (16.6 ms), so the cap proves the floor only. Judge the 120 aim by the uncapped render cost,
  `Stats.RenderCPUFrameTime` and `RenderGPUFrameTime`, which are read only.
- **Boss-fight readings before the joint repair are superseded.** Before Development v571 (Skarn) and v572 (the other
  bosses), their skin was not deformed, so the readings below leave out skinning cost: the Twins court, the Azure Wyrm
  rows in the table under 2 and section 3.3. Rereads go in the frame-reading window.
- **Twins court (10 Dec, `runs/1p-studio-2026-12-10-twins-lag.md`; superseded, before v572):**
  - 60 fps in every condition.
  - Fight render CPU 5.3 ms p50 and 6.6 p95; GPU 3.2 ms p50 and 4.0 p95.
  - The Twins' meshes (the Bull's 504k plus Voss's 22k triangles) cost about 0.9 ms of GPU.
- **Bellwood textures (10 Dec, `runs/1p-studio-2026-12-10-bellwood-textures.md`):** 753 of 865 preloaded maps failed in one
  burst and stay white until re-requested.
- **Scene sweep (10 Dec, `runs/1p-studio-2026-12-10-scenes.md`):**
  - Every scene holds 60 fps standing still, and all but the Bellwood approach are inside the 120 render budget. The
    approach reads render CPU p95 7.2 to 10 ms, which is borderline.
  - Arrival after an un-faded teleport fails the floor everywhere: up to 4 frames over 100 ms, worst 419 ms.
  - The title screen fails the floor (p95 36 ms) while the server builds the world on this starved PC.
  - Script and physics time is 1 ms or less in every scene.
- **Frame readings on v572 with the title gone (11 Dec, `runs/1p-studio-2026-12-11-quietfps2.md`):**
  - These replace the boss rows from before the repair. Skarn's and Cairn's fights hold 60 under every attack. They also
    hold the 120 render budget: the worst is Cairn's PerilousGrab, at render CPU p95 6.5 ms and GPU 3.6.
  - Four players' worth of today's swipe trails on one client cost 0.1 ms, with up to 14 Beams.
  - Standing scenes hold 60 and 120. Arrival at Bellwood still fails the floor on a PC that was not starved: 3 frames
    over 100 ms, worst 372 ms. Altar travel was not measured, because the harness's altars did not kindle.
  - **Title check.** Every reading above was taken after Begin Journey, checked by `tools/qa/OpeningFlow.luau`. So were
    the 7 to 10 Dec profiles: their logs show the flow DONE or titleClosed. The exceptions are the 9 Dec two-player
    run, already marked functional-only, and the F1s and F1r Titan motion runs.

### Fixes, ranked (10 Dec)

Misses the 60 floor:
1. **Arrival stream-in.**
   - First measure the player's real travel paths (altar travel with `tools/qa/AltarTravelQA.luau`, boss portals,
     respawn) to see whether PreStream's fade covers the stall.
   - Then route any path that still calls `CharacterService.Teleport` across more than 128 studs without a fade through
     PreStream.
   - Owner: perf-lag, plus the owner of each path.
   - Static audit (10 Dec), moves that pre-stream: altar travel (`WorldService.luau:954`), boss portals
     (`BossArenas.luau:82`), sanctuary departure and return (`SanctuaryService.luau:332`, `:348`) and overworld transit
     (`OverworldService.luau:442`).
   - Player moves that can cover a long distance with no PreStream and no fade, all catches and rescues:
     - the campaign-edge mist return, `CampaignBounds.luau:43`;
     - the rescue off unwritten ground or after a fall, to the nearest altar, `OverworldService.luau:589`;
     - the sanctuary fall catch, back to the bonfire, `SanctuaryService.luau:378`;
     - the ravine return to the bridgehead, `MonasteryBounds.luau:62`.
   - Fix for each: `PreStream.start` before the pivot, timed to the cue's fade. Each is in another chat's file, so it goes
     through the orchestrator with the measured stall.
   - Respawn goes through `LoadCharacter` behind the death screen. Fog-gate and court moves stay inside the 128-stud
     streamed area. Both still need a reading.
   - Measuring needs the heavy lane idle: a 19:35 rerun taken during another chat's verify_all ran at 100% CPU with 0 GB
     free.
2. **Bellwood's white maps: fixed 10 Dec.**
   - `EnvironmentController.fetchMaps` preloads 64 at a time with retries. 865 of 865 maps load, against 112 before.
   - Record: `runs/1p-studio-2026-12-10-bellwood-textures.md`.
   - Pale shapes that remain are not fetch failures; they are with the Bellwood lead.
3. **The title and join window.**
   - The world build runs beside the title: Bellwood's warm-up takes 74 s and the blockout about 130 s.
   - Measure it on a live server or a device before spending on it; on this PC the client shares a machine with the
     server.
   - What a player sees: the title draws its own twilight field under a slowly drifting camera (`TitleScreen.luau`). It
     does not wait for the world build, so the stutter shows on that drift.
   - A cheap cover, if devices show the stutter: hold the drift still until the server's build reports done. That is
     not the design today.
   - **Blocked on publishing (11 Dec 2026).** A timed join on a freshly started live server needs a published place, and
     the creator's rule is never to publish. The measurement is the creator's to unlock, so don't estimate it by
     guesswork.
     - The known unmeasured risk: the first players on each fresh server may feel late hits and popping ground for up to
       the build's length.
     - Build order softens it (`OverworldTerrain.Build`, as read from the code): ground within 256 studs of any player and
       their look-ahead point is written first, then the glade and arrival sites, then the rest along the route, nearest
       the players first.

Misses the 120 aim:
1. **Bellwood approach render CPU**, about 100k instances and up to 551 draw calls.
   - The lever is the Bellwood re-pack: shared atlases let parts batch, and the 269 unique 2048 sets also hold the
     basin's 434 MB of textures.
   - Kits are never decimated.
2. **The Twins' shadow pass**, 0.5 to 1 ms of GPU.
   - It is not needed on this PC. It is a weak-GPU lever only, the Twins owner's call after a look check.

## What this decides (short version)

Steady play is smooth: in every settled phase the median frame is 16.6 to 17.0 ms and p95 is 18 to 19 ms, close to 60 fps.
The lag players feel comes in bursts:

| Rank | Burst | Measured (Studio single-client) | Proposed cap | Owner |
|---|---|---|---|---|
| 1 | Arrival after a long teleport (court entry, fast travel, respawn far away) | 0.26 to 3.2 s of stalls in the first 5 s; 6 to 14 frames over 100 ms | No frame over 100 ms after the first second of an arrival; at most 500 ms of stall in total in the first 5 s | Lag pass attributes it next (Studio turn); then the owner of what it finds |
| 2 | Region dressing on the first visit (Snowfields: 854 placements, 1,094 parts) | Run 1: 1.7 s stall and 14.5 fps for 10 s at the travel teleport, the same moment Snowfields was planned | At most 4 ms of dressing work a frame on the server; a region's parts arrive over at least 2 s | Landmark and biome loop (`local_61c51544`) |
| 3 | Azure Wyrm moves (superseded, before v571) | WingSweep 300 ms, AzureTail 209 ms, HeavenlyBreathRun 127 ms (run 3); fight max 662 to 697 ms (runs 1 and 2) | No frame over 50 ms when a telegraph or hazard starts | Azure Wyrm (`local_bde69e06`) |
| 4 | Boot and join (Play Solo) | Play-start stall 3.2 to 4.0 s; join max 2.1 to 2.2 s, 16 to 28 frames over 100 ms; title max 444 ms | After the menu is ready, no frame over 100 ms on the title screen | UI rebuild (`local_648d051f`) for the client boot; lag pass for the server share |
| 5 | This PC's memory | 15.1 GB RAM, 43 to 61 GB committed, about 15,000 pages/s (median) paged in even during single-client runs | Two-player performance comes from real devices only | Orchestrator and creator (`local_49bb5ffa`) |

Queue 12 (section 3.4, 8 Dec) measured the same routes on a quiet PC. Every burst above shrank: the court arrival to
574 ms, the travel teleport to 310 ms and the fight maximum to 168 ms. The engine's stream-in is the arrival cost, not
script. Server world-building also reaches the client: the Bellwood terrain carve costs 223 ms and the blockout's end
costs 121 to 168 ms.

Two-player numbers are not in yet (section 5); phone numbers are deferred (section 6). Every number below is Studio's own load on a PC short of
memory. Use them to rank causes, not as what a player sees.

## Reading Studio frame times on this PC (for every chat)

- **The PC is short of memory.** It has 15.1 GB of RAM, but with about ten chats, Studio and other apps open, 43 to 61 GB
  is committed, and Windows keeps paging.
  - In the single-client runs here: 15,000 pages/s read back from disk at the median, 44,000 to 47,000 at p95, and up to
    167,000.
  - Studio held about 6 GB private, with only about 1 GB resident.
  - During the Titan's two-player rerun on 8 Dec, at 01:05, the test server held 8 GB private with 0.5 GB resident, at
    57,000 pages/s.
- **So a frame-time spike in Studio may be the OS reading Studio's memory back in, not the game.**
- **How to tell them apart:**
  - **Repeat the event.** A game stall comes back at the same event in every run. A paging stall changes size from run to
    run: the same court arrival measured 415 ms, 3,180 ms and 1,761 ms in runs 1 to 3.
  - **Log OS paging beside every capture** with `tools/qa/os_sampler.ps1`. It writes 1 Hz CSV: available MB, pages read
    per second, page faults, committed GB, and Studio's resident and private MB.
  - **Line the spikes up against bursts** in pages/s.
  - **Report available MB and pages/s with the numbers.**
- **Studio out of the foreground renders at 15 fps.** Its signature is frames of exactly 66.6 ms (4 x 16.6) with
  `RenderGPUFrameTime` 0.
  - Another chat's computer-use can take the foreground at any time.
  - On 10 Dec this throttle made two Twins runs read 12 to 15 fps that the game does not have.
  - Keep Studio in front, and drop any row with GPU time 0.
- **Two-player Studio here is functional evidence only:** replication, outcomes, ownership. Label it paging-bound.
  - With two players, terrain generation took 585 s in the Titan's rerun, against 41 to 45 s single-client.
  - Two-player performance numbers come from real devices.
- **The heaviest consumers besides Studio**, at 23:58 on 7 Dec: 26 Claude processes held 11.5 GB private, Discord
  1.8 GB, node 1.8 GB, Defender 1.3 GB and ChatGPT 1.2 GB.
  - Closing or pausing them for a capture window frees more memory than any change to the place.

## Capture labels (for reuse by other chats)

| Run | When (AEDT) | SourceDigest | Encounter | Players | Graphics | Device | Studio focus |
|---|---|---|---|---|---|---|---|
| 1 | 7 Dec 23:36 to 23:43 | not recorded (the ledger rule came later; perf-lag synced nothing, so Studio held what earlier holders synced) | entry, travel seam, Azure Wyrm court, 60 s, seeded light attacks, HP held | 1 (Play Solo) | Studio QualityLevel 21, saved in-game 10, 1914x801 | PC Studio, paging | focused |
| 2p attempt | 7 Dec 23:52 to 8 Dec 00:01 | not recorded | entry, generation (aborted) | 2 (ExecuteMultiplayerTestAsync) | as run 1 | PC Studio, paging-bound | client 1 focused, client 2 background |
| 2 | 8 Dec 00:01 to 00:09 | not recorded | as run 1 | 1 | as run 1 | PC Studio, paging logged | focused |
| 3 | 8 Dec 00:14 to 00:19 | not recorded | Azure Wyrm only, after a 90 s delay, with the cue probe | 1 | as run 1 | PC Studio, paging logged | focused |
| 2p attempt 2 (queue 5) | 8 Dec 04:59 to 05:06 | 391 / 5,789,021 / 1010911208 (de4ab752: v444 + P-02; not Combat's d619c37) | entry, then boot failed (no boss) | 2 (ExecuteMultiplayerTestAsync) | as run 1 | PC Studio, paging-bound, heavy.lock held | both unfocused (monitor off) |

- **No digest, so none of these can be matched to another chat's capture.** The next perf-lag turn logs
  `tools/qa/SourceDigest.luau` before Play.
- **The landmark loop's overlap.** It thought it held the locks during 23:20 to 23:30, and its Frostmere run then is
  suspect. These captures come after that window:
  - At 23:26:48 the Edit model held no QA objects: only the game's own `AsurasPathLoading` among the scripts and remote
    events at the top of ServerScriptService, ReplicatedFirst, ReplicatedStorage, StarterPlayer and Workspace.
  - The first perf-lag Play began at 23:32, and run 1 at 23:36:45.
  - At 23:52 the only Studio processes were the editor, the styl-vfx sandbox and this run's own three test processes.

## Start-forest take (12 Dec; runs only inside an announced screen window)

The creator reported "our map is quite choppy especially the initial forest where we start". These are the steps for
the timed "before" and "after" takes at the Gateway Glade spawn (about x -2200, z -1440). The data-only counts need no
window: `tools/qa/StartAreaCensus.luau`, with figures on `work/STATUS_BOARD.md` under perf-lag.

1. **Studio lane.** Take it with `lane_append.sh` and `lane_wait.sh`; check for CLAIMED and that both owner files are
   yours. Sync Edit from a git-archive snapshot of the commit under test. Never save.
2. **Machine load.** Record CPU %, free MB, the processes over 300 MB, and any heavy.lock holder.
3. **Wait for the window.** The window must be listed under "Screen window" on the board. Check that Studio is the
   foreground window and that nothing covers it. Never pull Studio to the front.
4. **Play.** Loop `tools/qa/OpeningFlow.luau` until DONE, then `tools/qa/WorldBuilt.luau` until `WORLD_BUILT`. Keep that
   line: its `t` is the build time.
5. **Move to the glade.** From the server: raycast down at (-2200, -1440), `RequestStreamAroundAsync`, then `PivotTo` 4
   studs above the hit. Wait 30 s.
6. **Standing, 30 s.** Log every RenderStepped dt, plus `RenderCPUFrameTime` and `RenderGPUFrameTime`. Use a Scriptable
   camera at eye height facing N, E, S and W for 7 s each.
7. **Walking, 60 s.** Walk the first 300 studs of path out of the glade and back, logging the same.
8. **Census and stop.** Run `StartAreaCensus` once at the spawn, stop Play, and release the lane.
9. **Read the take.**
   - It is valid only if render GPU p50 is above 0 and no frame reads exactly 66.6 ms with GPU 0.
   - **Floor (60 fps):** frame p95 at or under 20 ms, and no frame over 100 ms.
   - **Aim (120 fps):** render CPU p95 and GPU p95 both at or under 8.3 ms.
   - Report standing and walking apart. The after-take repeats every step on forest-look's commit.

**Before-take, 12 Dec 20:52** (`runs/1p-studio-2026-12-12-glade-take.md`). This was a clean before: the Canopy fog was not yet in the place, and the PC ran at 27-35% CPU.
- **Standing:** 60 fps, frame p95 at most 18.7 ms, render CPU p95 at most 7.7 ms. Passes 60 and the 120 aim.
- **Walking:** 5 frames over 50 ms and one of 117 ms, render CPU p95 10.5 ms. Fails the floor.
- **Cause of the walking hitch (12 Dec, 21:59 and 22:52):**
  - Across three laps, only 4 of 5,131 frames were slow, all on the first lap out at (-2326, -1516). There, 7,200 instances arrived within two frames: 66 ms and 198 ms.
  - 2,466 of those parts are `Map_Overworld/Forest/Landmark_Bellwood`, which `LandmarkWorld` streams Atomic, so it arrives whole the first time a client nears it.
  - Render CPU stayed at 5.5 ms. The cost is the stream-in, not drawing.
  - Pre-streaming does not fix it (13 Dec, 19:03). Bellwood's pivot is about 2,050 studs from the glade, but its terrain box reaches x -3360, so the model enters the 1,024-stud radius from its near edge. A request around its pivot at arrival still left all 2,466 parts to arrive mid-walk. The PreStream change was dropped.
  - The fix belongs to LandmarkWorld: stream Bellwood Persistent (sent once at join, behind the title), as GothicCitadel does for its castle body. Posted to the bellwood lane on 13 Dec.
  - **Measured and accepted** (13 Dec 20:06, `runs/1p-studio-2026-12-13-bellwood-streaming.md`). With Persistent, the walk's worst frame is 45 ms, and the three far views hold 60 fps with unchanged triangles.
  - **Known cost:** about 125 MB more client memory for the whole game, for 2,466 Bellwood parts. Revisit when mobile work resumes.
  - **Join time is not measured:** in Studio the player joins before the world builds.
  - **Retake** (15 Dec, v22 tree, Persistent in the place, `runs/1p-studio-2026-12-15-bellwood-retake.md`). The glade and 130 studs down the road hold 60 fps with or without Bellwood, which adds about 10 k tris and 6-7 calls there. The 45 ms walk frame is gone: 1,711 walk frames, none over 33 ms. Memory 2,342-2,375 MB.

## 1. Method

- **Harness.** `tools/qa/PerfQA.server.luau` (Script in ServerScriptService) and `tools/qa/PerfQA.client.luau` (LocalScript
  in ReplicatedFirst), with a RemoteEvent `ReplicatedStorage.PerfQA`. Neither is mapped in `default.project.json`. They are
  injected into Studio only for a run and removed before any save.
  - The server records every Heartbeat delta.
  - The client records every RenderStepped delta, plus render CPU and GPU time, window focus and `GameplayPaused`.
  - The server drives the routes and wraps `Characters.Cue`, `SpawnEnemy`, `DespawnEnemy`, `Teleport`,
    `AIService.SpawnBoss` and `DespawnBoss`. Any stall can then be tied to the last combat cue, and slow calls get timed.
- **Routes**, run in this order in one Play session:
  1. **Entry.** Cold Play start, title, Begin Journey, character creation (newcomer), story prologue, player in control.
  2. **Settle**, 30 s.
  3. **Traversal seam.** Teleport to Headwater Gorge (-2800, -5100), then a glide north to (-2800, -5900), on to (-2850,
     -6400) at the Vesperhold gate, then east to (-2560, -6400). That is 1,592 studs at 32 studs/s, 8 studs above the
     ground, with the camera looking ahead. It runs first cold, then warm along the same line back.
  4. **Boss.** Teleport to the Azure Wyrm court gate, `Interact` to open the fight, then 60 s of seeded light attacks with
     HP held.
- **Settings.**
  - Studio Rendering.QualityLevel Level21 (set for comparability with the October baseline; restored to Level01 after).
  - In-game graphics level saved at 10.
  - Viewport 1914x801, Studio window in front.
  - `Workspace` streaming as in `default.project.json`: on, PauseOutsideLoadedArea, Opportunistic, radius 128 to 1024.
- **Play Solo shares one thread.** The server and client run on Studio's one main thread, so a stall on either side
  stops both. The server heartbeat therefore also measures the client's frame, give or take the render. In run 1 the two
  lists agree to within a few ms per phase.
- **Machine.** Ryzen 7 7800X3D, 8 logical cores, 15.1 GB RAM. An OS sampler logged paging every second during runs 2
  and 3: available memory 16 to 1,800 MB (median about 740 MB), 15,000 pages/s paged in at the median, 44,000 to 47,000
  at p95, and up to 167,000. Studio held about 6 GB private with only about 1 GB resident. Stall sizes therefore vary a lot
  from run to run. Only stalls that come back at the same event are ranked here.

## 2. Evidence by type

| Type | Status |
|---|---|
| Static review | Earlier leads in `outputs/research/asuras-path-development/perf-scripts.md`. One new sample: a 2 s client ScriptProfiler capture puts `WorldStateController` `decode` (state attribute replication, line 284) at 40 ms of 2 s, about 2% of the client's time. That is a steady cost, not a hitch. |
| Local regression | None yet. No game code has changed. |
| Studio single-client | Three runs, below. |
| Studio multiplayer | One attempt, aborted as paging-bound. Functional only (section 5). |
| Device profiling | Deferred: the creator put mobile work months away (8 Dec, 15:31; section 6). |

## 3. Studio single-client baselines

All values are milliseconds per frame. n is the frame count, mean is the average, and >50 and >100 count hitches.

- **Server** is the Heartbeat delta on the server. In Play Solo this tracks the client's frame.
- **Client** is the RenderStepped delta. Run 1 only; runs 2 and 3 pulled the server side only.

### 3.1 Cold entry: title to the player in control

Client entry marks, run 1 (seconds from the client's first frame):

| loading shown | game loaded | client ready | loading gone | menu ready | Begin to title closed | creation shown | control |
|---|---|---|---|---|---|---|---|
| 0.00 | 0.38 | 3.42 | 5.92 | 8.54 | 0.79 s after the press | 0.12 s after | 27.6 s after Confirm |

- The 27.6 s from Confirm to control is the newcomer story: 4 lines of 6.07 s, a 1.6 s settle and a 1.4 s lift, skippable
  by any key. It is not load time.
- A returning player skips creation and the story, and waits at most 8 s for ready, then a 0.6 s lift. That path was not
  measured.
- The two-player attempt's focused client matched: loading gone 6.28 s, menu ready 8.83 s.

| Phase | Run | Side | n | mean | p50 | p95 | p99 | max | >50 | >100 |
|---|---|---|---|---|---|---|---|---|---|---|
| Play start (boot) | 1 / 2 / 3 | server | 3 | | | | | 4,031 / 3,517 / 3,153 | | |
| Join (title, creation, story) | 1 | server | 8,168 | 18.22 | 16.95 | 21.04 | 32.84 | 2,230 | 48 | 28 |
| Join | 2 | server | 9,275 | 17.90 | 16.95 | 20.99 | 29.90 | 2,129 | 36 | 16 |
| Join, before the title | 1 | client | 183 | 46.68 | 17.52 | 34.48 | 674.64 | 3,850 | 7 | 6 |
| Title screen | 1 | client | 1,779 | 18.86 | 17.37 | 28.04 | 65.16 | 444 | 24 | 6 |
| Creation and story | 1 | client | 6,193 | 17.06 | 16.69 | 18.75 | 22.27 | 655 | 15 | 10 |
| Settle, in control | 1 | client | 1,774 | 17.08 | 16.67 | 21.14 | 38.07 | 135 | 13 | 2 |

- **During the title and creation screens, the server is still building the world.**
  - Terrain: 4,356 tiles in 41 to 45 s.
  - Map_Overworld blockout: 12,580 parts in 127 to 133 s.
  - Slice dressing: 80 cells in 50 to 57 s.
  - Bellwood: 221 model assets and 57 collision cooks warmed in 76 to 80 s.
  - PerfBudget logged "HeartbeatHz 1.4 to 1.6 breaches min 55" in that window.
- **On a live server**, that work runs on the server's own thread. A player feels it as late or rubber-banding server
  responses and as streamed parts arriving, not as the same frame stalls. The client-only share needs the two-player or
  device run to separate.

### 3.2 Traversal through the heaviest seam (Headwater Gorge to the Vesperhold gate)

| Phase | Run | Side | n | mean | p50 | p95 | p99 | max | >50 | >100 |
|---|---|---|---|---|---|---|---|---|---|---|
| Teleport and first stream-in (10 s) | 1 | server | 146 | 67.91 | 17.04 | 411.44 | 889.59 | 1,698 | 18 | 12 |
| | 1 | client | 143 | 69.08 | 17.81 | 434.06 | 885.73 | 1,697 | 18 | 14 |
| | 2 | server | 529 | 18.97 | 16.95 | 18.03 | 134.57 | 263 | 8 | 6 |
| Cold glide (50 s) | 1 | server | 2,874 | 17.40 | 16.95 | 18.05 | 39.79 | 245 | 20 | 11 |
| | 1 | client | 2,873 | 17.36 | 16.59 | 19.26 | 40.98 | 258 | 22 | 11 |
| | 2 | server | 2,975 | 16.84 | 16.94 | 18.04 | 20.01 | 144 | 7 | 1 |
| Warm glide back (50 s) | 1 | server | 2,971 | 16.83 | 16.95 | 18.04 | 25.06 | 117 | 5 | 1 |
| | 1 | client | 2,972 | 16.83 | 16.62 | 19.12 | 27.95 | 119 | 5 | 1 |
| | 2 | server | 2,996 | 16.72 | 16.87 | 18.13 | 19.82 | 91 | 3 | 0 |

- **Run 1.** The teleport frames show render CPU of 182 to 452 ms, which is client-side work, not only server.
  - The game log shows PerfBudget sampling 13.2 Hz at the teleport, followed by "Snowfields planned: 854 placements,
    1094/1500 parts, 72 set pieces, 20.6 s".
  - Region-lazy dressing for the region the player had just entered was therefore planned and placed during this window.
- **Run 2** had the same teleport, but the worst frame was only 263 ms. Its console was not kept, so it is not known
  whether Snowfields dressing ran in the same window. The attribution run settles this (section 7).
- **Static review, 8 Dec: the server's planning is not the stall.**
  - `BiomeDressing.plan` and `build` call the service's `pace()`, which yields after 2.5 ms, in every grid point and
    placement loop. A plain-Luau probe counted 75,000 to 197,000 pause points per region.
  - The only unpaced code is the tail of `plan()`: the set-overlap pass, the budget trim and the per-cell totals. That
    is about 1,000 placements against roughly 100 set pieces, each a cheap distance check, so a few milliseconds on
    Roblox.
  - The probe's longer gaps did not repeat between runs and appear even after the last pause point. That matches the
    interpreter's garbage collector on this paging PC, not unpaced code.
  - So the 1.7 s is more likely the client streaming in and drawing the new region; run 1's render CPU was 182 to
    452 ms. The attribution turn (queue 12) checks this with the client profiler.
- **In both runs:**
  - the cold glide hitches more than the warm one: 11 against 1 frame over 100 ms in run 1, and 1 against 0 in run 2;
  - the client never paused for streaming during the glides (0 pauses);
  - instances rose only from 122,978 to 123,100 on the cold glide.

### 3.3 Boss fight: Azure Wyrm, one player (superseded: before v571, skin not deformed)

| Phase | Run | Side | n | mean | p50 | p95 | p99 | max | >50 | >100 |
|---|---|---|---|---|---|---|---|---|---|---|
| Court arrival (teleport to the gate, wyrm spawn, intro, gate seal; 8 s) | 1 | server | 448 | 18.90 | 16.95 | 26.18 | 61.21 | 415 | 6 | 3 |
| | 1 | client | 448 | 18.94 | 16.93 | 27.34 | 66.22 | 405 | 8 | 2 |
| | 2 | server | 375 | 30.94 | 16.86 | 19.13 | 261.81 | 3,180 | 10 | 8 |
| | 3 | server | 262 | 35.18 | 16.95 | 71.10 | 464.12 | 1,761 | 16 | 12 |
| Fight (60 s) | 1 | server | 3,406 | 17.66 | 16.95 | 18.04 | 31.51 | 698 | 22 | 12 |
| | 1 | client | 3,404 | 17.66 | 16.66 | 19.16 | 34.72 | 711 | 23 | 13 |
| | 2 | server | 3,473 | 17.30 | 16.94 | 18.13 | 30.06 | 662 | 12 | 7 |
| | 3 | server | 3,528 | 17.09 | 16.95 | 18.05 | 26.99 | 300 | 16 | 6 |

Run 3 is the boss route only, after a 90 s wait once generation had finished, with the cue and call probe on.

- **Arrival.** 13 stalls of 81 to 1,761 ms in the 5 s after the court teleport: 132, 118, 127, 229, 464, 180, 1,091,
  1,761, 194, 117, 208, 81 and 199 ms.
  - Over the same window, the wrapped server calls took only 108 ms: Teleport 21.9 ms and the wyrm's SpawnEnemy 86.4 ms.
  - About 95% of the arrival stall is therefore outside the calls the probe wraps. Not wrapped:
    - the combat step itself (in run 1, one combat step took 368 ms at the wyrm's arrival, so Lua stays a suspect);
    - AI ticks and other Heartbeat handlers;
    - client scripts;
    - engine work, such as stream-in of the court region. The teleport moves the player across the map, and
      `Characters.Teleport` (`src/server/CharacterService.luau:1910`) asks the client to stream around the destination
      without waiting for it.
  - The OS log shows bursts of 46,000 and 54,000 pages/s in that window, so part of the size is this PC's paging.
  - **Client lead (static review and Lune probe, 8 Dec).** On any camera move over 120 studs in one frame (a teleport,
    respawn or cut), `LandscapeBudget.Step` calls `Refresh()`.
    - `Refresh()` runs `updatePart` on every tracked map mesh and `updateShadow` on every tagged foliage shadow, all in
      that frame. Each row reads `Position`, and any that change write `LocalTransparencyModifier`, `Transparency` or
      `CastShadow`.
    - The suite pins this on purpose ("a camera jump settles every mesh in one frame"), so nothing pops.
    - A probe on `test_landscape_far`'s fakes, with rows spread over 8,000 studs and a 7,000-stud jump:

      | Rows | Ordinary frame | Jump frame | Meshes changed in that frame |
      |---|---|---|---|
      | 5,000 | 0.3 ms | 3.6 ms | 230 |
      | 20,000 | 0.4 ms | 18.2 ms | 895 |
      | 50,000 | 3.4 ms | 87.9 ms | 2,245 |

      That is plain Luau. Roblox property reads and writes cost more per row.
    - The real row count is unknown. The harness now keeps the module's own `LandscapePeakMs` and `LandscapeTracked`
      publishes (64e627b), and queue 12 reads them at both teleports.
    - **Outcome (queue 12, 8 Dec, section 3.4): ruled out.** At the travel teleport the module's peak was 8.66 ms with
      4,125 rows tracked. At the court teleport no publish passed 8 ms. Both are well under the 33 ms trigger, so the
      module stays as it is. A bounded jump settle is drafted and tested offline (20,000 rows: jump frame 2.3 ms instead
      of 19.1 ms) in case the row count grows a lot.
    - Ruled out statically: `FoliageWind` (a short ancestor walk per added part) and `CameraClearance` (it only marks a
      box stale).
- **Moves.** Stalls follow specific moves:
  - AzureTail telegraph: 209 ms, 1.2 s after the telegraph.
  - WingSweep hazard: 121, 116 and 300 ms in the 0.7 s after it starts.
  - HeavenlyBreathRun hazard: 127 and 122 ms, starting within 10 ms of it.
  - Orbit, the 13 DescendingThunder hazards, StormVanish and the intro left no stall over 80 ms.
- **Move sequence seen:** Orbit, AzureTail, WingSweep, DescendingThunder, HeavenlyBreathRun, with 3 StormVanish teleports.
- **Static leads for the move stalls**, for the Azure Wyrm owner, not yet proven:
  - WingSweep and HeavenlyBreathRun both call `BossMotion.begin("Aerial")`. It anchors the wyrm's root
    (`src/server/Services/BossMotion.luau:154`), pivots the whole model every step (`:204`), and restores the anchor
    afterwards (`:212`).
  - AzureTail does not take that path, and Orbit anchors too (`:172`) yet left no stall, so anchoring alone does not
    explain all three.
  - The client side is light. `WyrmEffects` builds a few dozen anchored, non-colliding neon parts per cue, and
    `CreatureMotion` rewrites `Weld.C1` on the attire joints each frame. Neither accounts for 100 to 300 ms.
- **Server step.** In run 1, one combat step of 368 ms fell at the wyrm's arrival; otherwise the step p95 stayed at 1.2
  to 1.5 ms.

### 3.4 Attribution turn (queue 12, 8 Dec, 07:22 to 07:32): Studio single-client, on a quiet PC

**Setup.**
- Play Solo with Studio focused, at QualityLevel 21, built from 9cb92690 (391 scripts, digest 464608259 before Play and
  after cleanup). Nothing was saved.
- The PC was quiet: available memory median 1,125 MB, pages in median 733 a second. The sections above saw 15,000 to
  31,000.
- Run 1 ran the travel route twice and then stopped on a harness bug before the boss: in `fight()` a local `gate`
  shadowed the hold-point function. The bug is now fixed.
- Run 2 ran the boss route with a hold at arrival. All six ScriptProfiler captures were started and stopped from the
  MCP, because a script calling `ServerStart` or `ClientStart` fails with "lacking capability Plugin".
- The raw data is in `runs/1p-studio-2026-12-08-item12/`.

**The bursts are much smaller without paging.** On the same routes:

| Burst | Paging PC (sections 3.1 to 3.3) | Quiet PC, today |
|---|---|---|
| Court arrival | 0.26 to 3.2 s of stalls, 6 to 14 frames over 100 ms | 574 ms in 3 frames (240, 166, 168) within 0.35 s, then nothing for 17 s |
| Travel teleport | 1.7 s and 14.5 fps for 10 s | 310 ms in 3 frames (144, 60, 106) |
| Wyrm fight, 60 s (superseded, before v571) | max 662 to 697 ms | p50 16.6, p95 18.8, p99 19.6 ms; max 168 ms; 2 frames over 50 ms, 1 over 100 ms |
| Server boot | Dressing stage 1.42 s of 1.90 s | 0.55 s and 0.33 s, with Dressing not among the five slowest stages (fix 1) |

**Answers.**
- **A. Is the court-arrival stall LandscapeBudget?** No.
  - No `LandscapePeakMs` publish passed 8 ms at the court teleport (3,793 rows tracked).
  - The three long frames carry 7.5 to 9.8 ms of client CPU each. Instances rose from 75,053 to 75,598.
  - Client Lua in the arrival capture is ordinary: `WorldStateController.decode` and `CombatRules.unpackString` lead,
    as they do at rest.
  - So the stall is the engine streaming the court in, not script. The fix to try is pre-streaming the destination
    before the pivot (`Player:RequestStreamAroundAsync` on the server, before `C.Teleport`). Its owner is whoever owns
    the teleport call sites.
  - The target is "at most 500 ms in the first 5 s", and today's 574 ms is close to it.
- **B. Server Lua at arrival.** The arrival window held about 5.2 s of server Lua in a capture of about 16.7 s.
  - The largest share is BiomeDressing planning the next region: `planRegion` and `plan` 4.36 s, of which
    `corridorWeight` 3.43 s and `spineDist` 3.37 s (inclusive times; they call `SliceDressing.segDist`, 2.16 s).
  - It is paced, and the server heartbeat stayed at 57.6 to 60 Hz, so it is not a server stall.
  - It is the largest Lua cost measured, and the corridor and spine distance work is the hot path to make cheaper.
    That goes to its owner, the landmark and biome loop.
- **C. Is the travel teleport dressing or the client?** It is neither.
  - LandscapeBudget peaked at 8.66 ms (4,125 rows).
  - Snowfields planning (13.3 s, paced) started after the teleport, so it was not in that frame.
  - The 144 ms frame had 6.2 ms of client CPU.
  - As with A, this is engine stream-in.
- **D. Fight.** Nothing outsized at a quiet 60 fps.
  - Server: `CharacterService.step` 2.6 s of the 52 s capture (5%), then `AIService` and `CombatRules.packString`.
  - Client: `WorldStateController.decode` 1.03 s, `LandscapeBudget` 0.48 s (0.9%) and `CreatureMotion.Update` 0.37 s.
  - The capture covers the last 43 s of the fight. Frame stats cover all 60 s.
  - Run 3's WingSweep, AzureTail and HeavenlyBreathRun stalls of 127 to 300 ms did not recur at that size. The one
    168 ms frame (t 123.9) matches the Overworld blockout finishing, not a move.
- **E. At rest.**
  - Server Lua is LandmarkWorld building Bellwood: `fill` 2.07 s and `Terrain.FillBlock` 2.0 s of a 31.7 s capture.
  - Client Lua is about 4% of the frame.

**Hitches the client sees from server world-building, on every fresh server** (both runs, the player standing in the
Sanctuary):

| When | Client frame | Matching server line |
|---|---|---|
| t 78 to 79 s | 91 to 99 ms | `[LandmarkWorld] Bellwood: 221 model assets … standing 78.3 s` |
| t 91 s | 223 ms, in both runs, with instances almost unchanged (terrain) | `[LandmarkWorld] Bellwood: terrain carved 91.1 s` (91.9 s in run 1) |
| t 124 to 128 s | 164 and 121 ms (run 1); 168 ms, with 3,600 instances arriving (run 2) | `[Overworld] Map_Overworld blockout built in 124 to 129 s: 12,708 parts` |

These are now the largest client stalls a player meets in ordinary play on a quiet PC, apart from the join and the
title screen (446 and 398 ms at about t 8 to 10, rank 4).
- The terrain carve is one replication burst. Splitting the carve into smaller regions over several frames should
  remove it.
- The blockout's last batch should be spread out the same way.
- Owners: LandmarkWorld (Bellwood) and Overworld.

## 4. What does not lag

- Steady movement, the warm glide, the settled overworld and most of the fight sit at p50 16.6 to 17.0 ms and p95 18 to
  19 ms.
- Server heartbeat cost in settled phases averages 1.0 to 1.8 ms a frame.
- Physics step p95 stays at 1.2 to 1.5 ms.
- Send rate is about 275 kbps.

These phases need no caps beyond the existing PerfBudget ones: HeartbeatHz at least 55, StepP95 at most 18.2 ms, terrain
voxels at most 200 MB, at most 8,000 parts per region.

## 5. Two players

- **Status: not measured.** Attempt 1 (7 Dec, 23:52) ran `StudioTestService:ExecuteMultiplayerTestAsync(2, {})` and was
  aborted in the generation phase.
- **Why.** The PC had 1.3 GB available and 61.3 GB committed, and was paging at 24,700 pages/s. The test server held
  7.9 GB private with 470 MB resident and ran at 4 to 15 Hz. Terrain reached 2,663 of 4,356 tiles in 502 s (the
  single-client run finished in 45 s).
- **Studio rule since 8 Dec 00:05.** Two-player Studio counts as functional evidence only (replication, outcomes,
  ownership), labelled paging-bound. Two-player performance comes from real devices.
- **Reproduction:** `runs/2p-studio-2026-12-07-attempt1-degraded.md`.
- **Attempt 2 (queue item 5, 8 Dec 04:59): the server failed to boot.**
  - Setup: heavy.lock was held and the site wait was on. The build was de4ab752, digest 1010911208.
  - What failed: 4 s after the map was raised, Studio's script timeout killed `SliceDressing.build` and Bootstrap's
    startup with it, so `AsuraReady` stayed false.
  - Conditions: the server ran at 7.6 Hz, with 680 MB available (median) and 3,065 pages/s.
  - Cause (static review): `SliceDressingService.Start` uses `task.spawn(run)`, and `Slice.build` never yields. So once
    the map exists, the whole build runs in one resumption, here inside the server's startup. On a live server that is
    one long boot frame, not a crash.
  - The fix goes to the file's owner: yield inside the build, or defer it, keeping the same placements.
  - Record: `runs/2p-studio-2026-12-08-item5.md`.
- **Attempt 3 (queue item 5b, 8 Dec 10:48, build 5925446d): functional pass, frame numbers lost.**
  - Passed all three checks:
    - `AsuraReady` came at t 10.1, with no script timeout, so fix 1 holds under two players.
    - Both clients reached control, at 80.4 and 88.4.
    - The boss route ran: site ground ready at 395.0, boss phase at 469.2, harness errors 0 at t 502.
  - The test closed itself through the harness's `EndTest` at about t 530 (10:57:27).
  - What was not captured:
    - The launch dropped `EndTest`'s JSON, so there are no frame percentiles, spikes or client summaries.
    - The server's boot line was not read, so the Dressing time under two players is still owed.
  - Paging: free memory median 2,193 MB, minimum 0 MB, under 500 MB for 41 s, mostly during boot and join. Page-ins
    median 5,323 a second, maximum 194,758.
  - Record: `runs/2p-studio-2026-12-08-item5b.md`.
- **Owner:** orchestrator, to schedule a quiet window or two real clients.

### A smaller place for two-player functional checks (assessed 8 Dec, not built)

**Do these first, with no game change:**
- **Two-player harnesses should wait on their own area.** Built on 8 Dec as `tools/qa/SiteWait.luau`; see the next
  subsection. A plain teleport to the site at spawn does not work, because the ground guard undoes it.
- **Run two-player windows with fewer chats open.** At 23:58 the Claude processes alone held 11.5 GB.

### Waiting on the site, not on every tile (`tools/qa/SiteWait.luau`, 8 Dec)

The Titan's rerun spent 585 s waiting for all 4,356 tiles. `SiteWait` waits only for the ground the test needs.

**Usage.** Inject the module, in memory only, as a ModuleScript named `QA_SiteWait` in ServerScriptService beside the
harness. PreSaveAssetCheck flags it if it is left in. Once both entities exist, replace the all-tiles wait with:

    local SiteWait = require(game:GetService("ServerScriptService"):WaitForChild("QA_SiteWait"))
    local r = SiteWait.hold({ players = { A, B }, site = CFrame.new(x, y, z), area = "MountainAscent", timeout = 900 })
    -- r.ok, r.reason, r.seconds, r.siteSeconds, r.hops, r.moves, r.atSite, r.done, r.total; one "[SiteWait]" line is printed

- **`area`.**
  - A boss court waits for its region (`BossArenas.ready`), so pass `Overworld.ReservedArenas.<Boss>.Region`.
  - A landmark takes `"Landmark_<id>"` if LandmarkLayout gives it a TerrainBox. Today that is Bellwood, AmberfallBridge,
    AmberfallMonastery and SaltPalace. Any other `Landmark_` id makes `Ready` wait for every tile, and the report says so.
  - Leave it out to wait for the region under the site.
- **`site`.** Where the players should stand, outside any court, such as the gate landing. A court puts a visitor with no
  fight back at its gate.
- **How it works.** Every 0.2 s the ground guard sends anyone on unwritten ground to the nearest written altar. A teleport
  to an unwritten site is therefore undone before the generator re-ranks the tiles round the player. The helper instead:
  1. waits on the written ground nearest the site;
  2. moves closer as the generator writes round the players;
  3. stands them at the site once its tile is written.

  The players are KO-protected while they wait, and their previous setting is restored afterwards.
- **Expected gain.** In the test's model the site's region was ready in 20 s, against 45 s idle at the glade. The plain
  teleport gained nothing. This is a model, not a Studio measurement; the first harness that adopts the helper gives the
  Studio number.
- **Cost.** Each move is a long teleport, and costs that client an arrival stall (section 3.3). Measure after `hold()`
  returns.

**What a cut-down place would take:**
1. **A Studio-only box switch.** For example, a workspace attribute naming a box, which these boot services read to
   build only inside it:
   - `OverworldService` and `OverworldTerrain` (terrain plan and blockout);
   - `LandmarkWorld`;
   - `BiomeDressingService` and `SliceDressingService`;
   - perhaps `AIService` spawns.

   These files belong to the landmark and biome loop and the expansion loop, so the change needs their agreement and
   tests. Live play must never read the switch.
2. **Build it** with `python tools/build.py --output work/<name>.rbxlx`.
3. **Open the local file in Studio.** It has no place ID, so it has no DataStore access through Studio. And CLAUDE.md
   says a place saved to Roblox is what lets Studio grant the MCP and script permissions. Saving it to Roblox as a new
   place in the universe is the creator's call.

**What it would and would not save:**
- It would save time: terrain and blockout in seconds.
- It would not save much memory. In run 1 the engine's own tracked memory was 0.9 to 1.5 GB of a roughly 6 GB Studio
  process. Most of each test process is Studio itself plus the place's asset libraries in ServerStorage, which a smaller
  world keeps. Expect perhaps 1 to 3 GB saved across a server and two clients. The test needs about 14 GB more than is
  free, so two-player performance numbers would still be paging-bound.

## 6. Devices

- **Status: deferred (creator, 8 Dec 15:31).** "I don't think it's worth the effort to make this mobile compatible we
  will work on that months down the line." No phone runs, phone budgets or phone-only fixes until then. Mobile support
  that already works stays; none is added. The steps below are kept for that later pass.
- **Steps (deferred).**
  1. Join the Development place on the phone (it needs a published build; never Publish without the creator, so this
     waits on them).
  2. Press Ctrl+F7 or open the MicroProfiler from the in-game settings.
  3. Walk the traversal route.
  4. Enter the Azure Wyrm court.
  5. Fight for 60 s.
  6. Dump the MicroProfiler at the court arrival and at a WingSweep.

## 7. Next steps (in order)

1. **Attribute the arrival stall.** It needs one Studio turn of about 25 minutes, with the same harness, the boss route
   and `PerfQA_Delay` at 90, plus `PerfQA_Profile = true`. The harness then takes ScriptProfiler captures on server and
   client:
   - "control": 10 s late in the delay;
   - "arrival": 8 s from the court teleport;
   - "fight": the 60 s fight, which covers AzureTail, WingSweep and HeavenlyBreathRun.

   The results go in `result().profiles` and the client's `summary().profiles`.
   - If a game script may not start the profiler, the error is recorded. Then set `PerfQA_Gate = true` and start the
     captures from the MCP while the server holds at `PerfQA_Waiting = "arrival"`: `ServerStart(1000)`, and
     `ClientStart(player, 1000)` from the Client data model. Both work from the MCP, as checked on 8 Dec.
   - Set `PerfQA_Go = "arrival"` to go on.

   If Lua is under about 300 ms of the 5 s, the cost is stream-in volume, and the fixes are pre-streaming before the
   pivot and less content in the court's streaming radius. Otherwise it is the scripts the profile names.
2. **Check what dressing costs at the moment of the teleport.** Re-run the traversal route with the console kept, to see
   whether Snowfields planning lines up with the 1.7 s stall.
3. **Fix the largest measured cause first.** Agree each change with its owner, then retest the same routes at the same
   settings and record before and after in `FIXES.md`.
4. **Make SliceDressing yield** (with its owner). Its unyielding build is a boot hitch on live servers, and under load it
   failed the Studio boot (section 5, attempt 2). Measure the block's length on a quiet single-client boot first.
5. **Collect the missing evidence.** Two players in a quiet window (5e-2), plus the carve replay and the joint-cost A/B in its single-client part; run sheet `runs/RUNSHEET_5e2.md`. The phone is deferred (section 6).

Status, 8 Dec 07:35:
- Steps 1 and 2 are done (section 3.4). The arrival is the engine's stream-in, and the travel teleport is not
  dressing.
- Step 4 is fix 1 (ceeab20).
- For step 3, the next candidates are:
  - pre-streaming the destination before a long teleport;
  - spreading Bellwood's terrain carve and the blockout's last batch over frames;
  - cheaper corridor and spine distances in BiomeDressing planning.
  Each needs its owner's agreement.
- 07:58: the orchestrator gave perf-lag the first two (07:42), and they are fixes 2 (PreStream) and 3 (Trickle for
  Vesperhold) in FIXES.md. Bellwood's carve stays unchanged until queue 5c attributes its 223 ms frame. The BiomeDressing
  planning measurements went to the landmark loop.
- 10:32, queue 5c (single client, 497951d8, quiet PC; data in `runs/1p-studio-2026-12-08-item5c/`):
  - **Carve (the 223 ms frame).** It is `LandmarkWorld.cavernLights`: 202.4 ms of server Lua in one call at t 93.1
    (1,357 lights), seen as a 215.9 ms server spike and a 211.4 ms client frame. The carve's fills are light. FIXES
    section 4 proposes the change.
  - **Blockout end.** No frame over 50 ms (was 121 to 168 ms), so fix 3 holds.
  - **Court arrival.** 233 ms in 3 frames (was 574). That is the harness teleport, not a fix 2 site.
  - **Travel teleport.** 358 ms (was 310), the control.
  - **Fight.** p99 19.5 ms, max 44 ms.
  - **BiomeDressing planning.** With the landmark loop's spine index (8a539fe9), Snowfields planned in 2.9 s (was
    13.3 s). In the arrival capture `plan` took 0.78 s of 14.0 s (was 4.36 s of 16.7 s), and `corridorWeight` 0.15 s
    (was 3.43 s).
  - **Open.** A 479 ms server stall at t 160.8, mid cold glide, with no capture running. Earlier baselines also show
    cold-glide hitches.
    - **Provisional attribution (offline, 11:40): a burst of multi-core engine work inside Studio, not game Lua and
      not paging.**
      - Server t 160.8 is 10:26:25.5 wall time (t0 10:23:44.7).
      - The OS sampler (`os_item5c.csv`, about 1.008 s apart) has one late sample after boot: 1.74 s from 10:26:23.4 to
        10:26:25.2.
      - In that interval Studio's CPU time rose by 8.1 s, about 4.7 cores. The 8 s before ran at about 1.9 cores.
      - Faults reached 188,000 a second, but page-ins only 3,090 and free memory stayed at 1.9 to 2.2 GB, so it was
        not hard paging.
      - Server Lua runs on one thread, so a 4.7-core burst points at engine work (terrain, physics, streaming or
        garbage collection), which can also hold the server's frame.
      - The server's instance count did not change across the stall, and no build step or harness mark was logged
        between 142.3 (travelCold) and 192.4.
    - A single-client capture across the cold glide was owed to confirm it. 5b could not name it: its frame data was
      lost, and two-player frames are paging-bound anyway. Queue 5d (13:17, below) armed one, and the stall did not
      recur.
  - **Data note.** Item 12's `run1_server_result.json` and `run2_server_result.json` are cut at about 8 KB, the MCP
    output limit. The numbers in 3.4 were read from the live session. 5c's files were read in 7 KB chunks and are
    whole.
- 12:35, **a 10 s wait in every server boot** (static; reported by game-ui on 16063cb0, attributed offline):
  - game-ui's server console shows `ExpansionServices` taking 10.03 s of a 10.55 s boot. 5b's AsuraReady at t 10.1
    fits.
  - Cause: 613183a1 (the lookout detour, landmark loop) added `FindService` and `FindSites` and Bootstrap's
    `require(Services:WaitForChild("FindService", 10))`, but not their `default.project.json` entries. Built and synced
    places have no FindService, so the wait runs its full 10 s. The require then fails inside the pcall, and Bootstrap
    warns "[Asura] Finds startup failed". The lookout slate also never appears.
  - It is not the expansion loop's code. 5c on 497951d8, before 613183a1, booted in 0.53 s.
  - The fix is the owner's: commit the two mapping entries, which sit uncommitted in the shared checkout. The guard
    `tools/test_bootstrap_services_mapped.py` (every service Bootstrap waits for, and every shared module and sibling
    those services read, is mapped) fails on 16063cb0 on FindService alone and passes 836/0 with the mapping. It was
    then widened to every src file, with a listed set of retired files, and it also caught BellPull, unmapped since 5 Dec.
  - Fixed: the landmark loop mapped FindService, FindSites and BellPull in 27ae3c76 (12:49). The guard joined verify_all
    in the 5d commit (a0d28018).
- 13:17, **queue 5d** (Studio single-client, a0d28018, focused; data in `runs/1p-studio-2026-12-08-item5d/`):
  - **Boot.** "[Asura] Boot 0.45s to ready", with ExpansionServices no longer among the slowest. AsuraReady at t 0.33
    (5b: 10.1). The 10 s wait is gone.
  - **Carve.** Fix 4 passes. No server step and no client frame over 50 ms from `cavernShell` to `AsuraCavern` (5c:
    215.9 ms and 211.4 ms).
  - **Cold glide.** The 479 ms stall did not recur. A MicroProfiler trap was armed across the whole glide for any server
    step of 250 ms or more, and it caught only its own arming step at the gate. The worst glide server step was 57.7 ms.
    The client had p99 20.7 ms and a max of 57.7 ms. 5c's stall stays a one-off, provisionally a burst of engine work
    under PC load (see the 11:40 attribution above). If it shows again, the trap is the tool to name it.
  - **Altar travel.** Not run: the test player has one kindled altar, and kindling a second writes the save.
- 13:51, **queue 5e-1** (Studio single-client, Development v486 unchanged, focused, nothing saved; data in
  `runs/1p-studio-2026-12-08-item5e1/`):
  - **Title-screen frames are the server's world build.** The client's 492 and 534 ms title frames (client CPU about
    2.3 ms) fall on the server's 499 ms steps at t 11.30 and 12.33, before Begin. Play Solo shares one process. So it
    is perf-lag's server load work, not game-ui's title screen. What builds them is still to be found; the Overworld
    altar terrain phase ends near there (10.3 s).
  - **t 54 and t 75.** No step at t 54 this run. The basin carve (96 ms at t 77.0) came 0.9 s after Bellwood stood. It
    follows the world build, not the player, who had control at t 71.3.
  - **t 38 to 41.** A cluster of 64 to 104 ms server steps ends at `terrain complete` (41.6 s).
  - **MicroTrap** caught nothing at 200 ms: it armed at t 12.3, too late. A boot-time trap must arm before t 10.
  - **Altar travel.** Not measured. The Studio save is a mock, so resting is safe, but the Rest prompt (Z, 0.4 s hold)
    did not open the menu from injected input within the slot. It moves to 5e-2.
- 00:41, 9 Dec, **queue 5e-2, single client** (Studio single-client, 5070bc84 synced from a snapshot with fix 37,
  focused, nothing saved; data and caveats in `runs/1p-studio-2026-12-09-item5e2/README.md`):
  - **Boot enemies (fix 5) confirmed.** No server step reached 250 ms from AltarsReadySeconds (13.59) to 5 s after. The
    entities rose from 0 to 66 between t 15.7 and 22. 5e-1's two 0.5 s steps are gone.
  - **New: the boot now takes 15.6 s, all of it in WorldService.Start (15.34 s; 5e-1: 0.03 s).** Probable cause (static
    review and timing): since 31e3fdad, `BossArenas.dressCourt` places Wu's Starless Observatory kit through
    `VesperholdKit.place`, which waits on `LoadAsset` and `CreateMeshPartAsync`. That holds AsuraReady, the client's
    profile request and the boot enemies. On a live server only a fresh server's first player meets it. The proposed fix
    (dress Landmark pieces off the boot path) is the court owner's.
  - **Carve replay.** All 191 interior boxes filled in 7.7 ms in total, worst 0.47 ms, no frame over 33 ms. 5e-1's
    t 38 to 41 cluster is the last terrain tiles.
  - **Root pace.** A driven server-owned NPC root, 52 studs away, reached the client 64.6 times a second while moving
    (gap p50 17 ms), about 185 ms behind the server's track, with no real stall. Before Begin, and on the Appearance
    screen, the NPC (3,222 studs away) was streamed out on the client throughout. Shared with the Titan.
  - **Joint cost.** 91 characters, all on AnimationConstraint joints. Sixteen idle clones cost −0.004 ms per rig as built
    and −0.001 ms as Motor6D, both within noise. The joint upgrade is not a lag source.
  - **Altar travel (fix 2).** Snow Refuge to Primal Bonfire (8,064 studs): worst step in the 10 s after the pivot 36 ms
    on the server and 32 ms on the client. Nothing went over 50 ms.
  - **A 1.35 s stall at t 125.85 was the PC.** The client's frame used 2.2 ms of CPU. Studio's working set jumped by
    1.25 GB, free RAM fell to about 1 GB and the OS sampler missed 3 s. That is host memory pressure.
  - **Owed.** PerfBudget's `scan=` line (fix 6) was not in the kept log.
- 00:52, 9 Dec, **queue 5e-2, two players** (Studio multiplayer, functional only; `runs/2p-studio-2026-12-09-item5e2/`):
  - **Boot line** (owed since 5b): 18.58 s, World 18.23 s. This is the same WorldService.Start wait.
  - **No control frames.** Nobody pressed Begin Journey on the test clients, so the join phase ran out its 900 s.
  - **The PC paged.** Free RAM reached 0 MB and commit 49.6 GB, so its 1.9 to 5.1 s server steps are not game cost.
  - **Still owed:** a pressed-through two-player entry in a window where the PC is not paging.
- About 01:44, 9 Dec, **canon-world's Studio item 27, single client** (Development synced from a git-archive snapshot of
  1fdbd061, which contains the boot fix 216200d9; the snapshot also carried canon's uncommitted SealedGateCue caption,
  client-only). Reported by canon-world, not read by perf-lag:
  - **Boot line:** "[Asura] Boot 0.33s to ready; slowest: Sanctuary 0.12s, Overworld 0.11s, World 0.04s,
    CombatAndDialogue 0.02s, RoofsTownsfolk 0.01s".
  - **The 15.6 s wait is gone.** WorldService.Start took 0.04 s (5e-2: 15.34 s), back to 5e-1's 0.03 s.

## 8. Reproduction

1. Take both Studio locks (`work/STUDIO_QUEUE.md`).
2. Open the Development place.
3. In the Edit data model, inject the harness:
   - the source of `tools/qa/PerfQA.server.luau` as Script `ServerScriptService.PerfQA`;
   - `tools/qa/PerfQA.client.luau` as LocalScript `ReplicatedFirst.PerfQA`;
   - a RemoteEvent `ReplicatedStorage.PerfQA`.
4. Set ReplicatedStorage attributes:
   - `PerfQA_Players` = 1;
   - `PerfQA_Routes`: leave it unset for all routes, or set it to "boss" for the boss route only;
   - `PerfQA_Delay` (optional) = seconds to wait after generation;
   - `PerfQA_Profile` and `PerfQA_Gate` (optional) for profiler captures (section 7).
5. Set `settings().Rendering.QualityLevel = Enum.QualityLevel.Level21`.
6. Start Play, bring the window to the front, press Return on the title and click `AsuraCreation.Confirm`.
7. Read the results through the BindableFunction `PerfQACall` under each harness script, from the Server and Client data
   models: `Invoke("result")` on the server; `Invoke("summary")` and `Invoke("rows")` on the client.
8. After the run:
   1. Stop Play.
   2. Destroy the three objects and clear every `PerfQA_*` attribute.
   3. Restore QualityLevel to Level01.
   4. Release the locks.

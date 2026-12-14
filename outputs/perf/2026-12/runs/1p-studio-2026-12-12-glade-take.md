# Start-forest take, 12 Dec 2026, 20:52-20:56 (screen window, single client, Play only, nothing saved)

perf-lag. This is the timed "before" at the Gateway Glade spawn (-2200, -1440), following BASELINE "Start-forest take".

**Validity.** The take is valid:
- Studio was the foreground window throughout.
- Render GPU p50 was above 0 in every phase.
- The title had gone (`AsuraTitleSky` nil) and the world had finished building (`WORLD_BUILT` at t 71).
- forest-look's Canopy fog (56042739) was not yet in the place. This is a clean before.

**Machine load.** CPU was 27-35% with 3.7-4.7 GB free. The heavy lane was held, so no verify_all or Blender job ran beside the take.

| Phase | Frames | fps | p50 / p95 / max ms | Frames >50 / >100 ms | Render CPU p50 / p95 | Render GPU p50 / p95 | Scene tris / calls |
|---|---|---|---|---|---|---|---|
| Standing, N | 361 | 60.0 | 16.7 / 18.3 / 19.2 | 0 / 0 | 3.9 / 5.0 | 2.9 / 3.1 | 1.84 M / 573 |
| Standing, E | 360 | 60.0 | 16.6 / 18.5 / 30.8 | 0 / 0 | 4.6 / 5.8 | 2.9 / 3.3 | 2.15 M / 584 |
| Standing, S | 361 | 60.0 | 16.5 / 18.4 / 19.8 | 0 / 0 | 5.0 / 6.0 | 3.6 / 3.9 | 2.09 M / 585 |
| Standing, W | 360 | 60.0 | 16.6 / 18.7 / 24.6 | 0 / 0 | 6.1 / 7.7 | 3.9 / 4.4 | 2.09 M / 585 |
| Walking the Bell Terrace road out about 340 studs and back (WalkSpeed 22) | 1,699 | 59.4 | 16.6 / 18.6 / **116.7** | **5 / 1** | 5.6 / **10.5** | 3.9 / 4.3 | 2.18 M / 669 |

**Reading against the creator's bar:**
- **Standing:** passes 60 and the 120 aim. Render CPU p95 is at most 7.7 ms and GPU p95 at most 4.4 ms.
- **Walking:** fails the floor. One frame took 117 ms and four more took over 50 ms. It also misses the aim, with render CPU p95 at 10.5 ms.
- On this PC the start forest is smooth while standing still and hitches while moving. The hitches arrive as the view changes: the shadow pass rose from 2.9 M triangles and 795 calls to 3.3 M and 984.
- The creator's own playtests ran with the PC at 97% CPU (10 Dec), which makes every hitch longer.

**Render passes standing (on screen, so these vary with the view):**
- Shadows: 2.88-2.92 M triangles, about 800 calls.
- Opaque: 1.29-1.60 M triangles, 256-268 calls.
- Grass: 311 k triangles, 49 calls.
- Terrain: 233 k triangles, 258 calls.
- The shadow pass is still the largest cost, as in the census.

**Next:** a MicroProfiler capture across the walk would name the 117 ms frame (streaming-in, physics or script). It needs another screen-window slot.

## Raw log

```
CLAIMED 20:27:33
CLAIMED 20:52:39
20:52:39 CLAIMED both
foreground=True title=Asura's Path - Development - Roblox Studio
20:52:44 LOAD cpu 35% free 4118 MB | Memory Compression 2,006MB, claude 612MB, RobloxStudioBeta 494MB  FOREGROUND studio=True  
- Current Studio Mode: Edit
Game Started
20:52:52 Play
20:53:19 opening flow: DONE camera Enum.CameraType.Scriptable
20:53:22 title: nil
20:53:24 fog marker: no Canopy key (before)
20:54:02 WORLD_BUILT 35 s waited, t 71
moved to y 61
foreground=True title=Asura's Path - Development - Roblox Studio
20:54:38 LOAD cpu 27% free 4737 MB | Memory Compression 2,580MB, RobloxStudioBeta 927MB, claude 566MB  FOREGROUND studio=True  
stand-N n 361 fps 60.0 p50 16.7 p95 18.3 max 19.2 >50 0 >100 0 | rcpu p50 3.9 p95 5.0 | rgpu p50 2.9 p95 3.1 | tris 1836478 calls 573 | passes 4726k/1368: Opaque 1290k/256, Transparent 0k/4, Terrain 233k/258, Grass 311k/49, Cloud 0k/5, Particles 0k/1, Shadows 2890k/795
stand-E n 360 fps 60.0 p50 16.6 p95 18.5 max 30.8 >50 0 >100 0 | rcpu p50 4.6 p95 5.8 | rgpu p50 2.9 p95 3.3 | tris 2150161 calls 584 | passes 5065k/1389: Opaque 1602k/266, Transparent 0k/4, Terrain 233k/258, Grass 311k/49, Cloud 0k/6, Particles 2k/1, Shadows 2915k/805
stand-S n 361 fps 60.0 p50 16.5 p95 18.4 max 19.8 >50 0 >100 0 | rcpu p50 5.0 p95 6.0 | rgpu p50 3.6 p95 3.9 | tris 2087644 calls 585 | passes 4970k/1382: Opaque 1536k/268, Transparent 0k/4, Terrain 233k/258, Grass 311k/49, Cloud 0k/5, Particles 5k/1, Shadows 2882k/797
stand-W n 360 fps 60.0 p50 16.6 p95 18.7 max 24.6 >50 0 >100 0 | rcpu p50 6.1 p95 7.7 | rgpu p50 3.9 p95 4.4 | tris 2087668 calls 585 | passes 4982k/1380: Opaque 1536k/268, Transparent 0k/4, Terrain 233k/258, Grass 311k/49, Cloud 0k/5, Particles 5k/1, Shadows 2894k/795
20:55:13 LOAD cpu 34% free 4385 MB | Memory Compression 2,599MB, RobloxStudioBeta 925MB, claude 575MB  FOREGROUND studio=True  
walk ws 22 n 1699 fps 59.4 p50 16.6 p95 18.6 max 116.7 >50 5 >100 1 | rcpu p50 5.6 p95 10.5 | rgpu p50 3.9 p95 4.3 | tris 2177307 calls 669 | passes 5459k/1653: Opaque 1541k/274, Transparent 5k/9, Terrain 277k/327, Grass 342k/53, Cloud 0k/5, Particles 10k/1, Shadows 3281k/984
walk end at -2199,-1439
20:55:49 LOAD cpu 28% free 3701 MB | Memory Compression 2,459MB, RobloxStudioBeta 1,592MB, claude 583MB  FOREGROUND studio=True  
20:55:55 census: CENSUS {"streaming":true,"scene":{"tris":2179515,"calls":667},"t":183,"bands":{"512":{"lights":30,"shadow":768,"meshParts":1588,"surfaceAppearance":1543,"instances":4026,"beams":0,"transparent":26,"decals":0,"particles":14,"unions":0,"parts":1751},"128":{"lights":10,"shadow":258,"meshParts":386,"surfaceAppearance":356,"instances":1245,"beams":0,"transparent":17,"decals":0,"particles":6,"unions":0,"parts":427},"256":{"lights":22,"shadow":517,"meshParts":1007,"surfaceAppearance":977,"instances":2552,"beams":0,"transparent":26,"decals":0,"particles":11,"unions":0,"parts":1095}},"views":[{"calls":
Game Stopped
- Current Studio Mode: Edit
released /c/Users/disha/AsurasPath/work/studio.lock.released-21be2a3c-glade-2010-205601
released /c/Users/disha/AsurasPath/work/vesperhold-claude/studio.lock.released-21be2a3c-glade-2010-205601
released /c/Users/disha/AsurasPath/work/vesperhold-claude/heavy.lock.released-21be2a3c-glade-2010-205601
20:56:01 RUN_DONE
[exited with code 0]
```

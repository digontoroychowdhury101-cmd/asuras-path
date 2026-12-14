# Bellwood streaming modes: Atomic vs Persistent, 13 Dec 2026, 19:57-20:06 (screen window, single client, Play only, nothing saved)

perf-lag, for the orchestrator's ruling ("measure it in Play before anyone lands it").
- **How:** two Plays back to back. In the Persistent Play, a server eval set `Landmark_Bellwood.ModelStreamingMode = Persistent` once the world had built. Nothing was saved or committed, and LandmarkWorld was not changed.
- **Place measured:** the Development place as of 13 Dec 19:57, where `Landmark_Bellwood` is 2,466 parts on the client. This is whichever Bellwood is in the saved place today. I did not identify it as v22 (642 tree pieces) or the earlier version (686).

| | Atomic (today) | Persistent |
|---|---|---|
| **Glade walk**, one lap out and back on the Bell Terrace road | 5 slow frames. Worst **127 ms** plus 51 ms, when all 2,466 Bellwood parts arrive at (-2321, -1513); render CPU 31.5 ms in that frame | 4 slow frames, **all 45 ms or less**, nothing arrives. The hitch is gone |
| **When it reaches the client** | Mid-walk, about 130 studs from the spawn | Once, when the mode is set. Worst frame 88 ms, 2 frames over 50 ms in the next 25 s. On a live server this lands in the join payload, behind the title |
| **Client memory at the glade** (total / texture / mesh MB) | 2,204 / 159 / 46 | 2,329 / 174 / 47, so **+125 MB** (texture +15) |
| **Facing the temple from Amberfall Monastery**, 3,054 studs | Bellwood not on the client; 376 k tris, 214 calls | Bellwood on the client; 376 k tris, 214 calls. **60 fps, p95 18.5 ms, render CPU p95 4.8 ms, GPU p95 2.2 ms** |
| **Facing the temple from Snow Refuge**, 4,090 studs | Not on the client; 852 k tris, 313 calls | On the client; 852 k tris, 312 calls. **60 fps, p95 18.1 ms, render CPU p95 3.9 ms** |
| **Facing the temple from Mountain Refuge**, 6,018 studs | Not on the client; 316 k tris, 301 calls | On the client; 316 k tris, 301 calls. **60 fps, p95 18.2 ms, render CPU p95 3.6 ms** |

**Reading:**
- Persistent removes the walking hitch. It adds no drawn triangles or draw calls at the three far views: the counts match Atomic to within 0.1%, so the far Bellwood is not drawn there. All three far views hold 60 fps, and the 120 aim by render cost.
- The cost is about 125 MB of client memory for the whole game. There is also a larger join payload, which Studio cannot time: here the player joins before the world is built.
- **Validity of the Atomic far views:** their frame times are void. Studio was behind another window (GPU 0, 66.7 ms frames) and the PC hit 100% CPU at Snow Refuge. Their triangle and call counts are valid, since those do not depend on focus.
- **Validity of the Persistent Play:** valid throughout. Studio was in front, CPU was 31-38% during the reads (81% at the switch, before the arrival read), and 2.9-4.0 GB was free.
- Client memory at the far views is not comparable between the two runs. The Atomic run hit 0.97 GB free RAM, and the client streamed out to cope, so only the glade figure is a like-for-like comparison.

**Pick: Persistent.** It is the cheapest option that removes the hitch and holds 60 fps at every view measured. The alternatives (PersistentPerPlayer, or splitting into Atomic sub-models) were not needed, because Persistent passes every floor.
- **Watch:** Persistent's memory cost on low-memory devices. Mobile is deferred, but recheck if the client total nears budget.
- **Recheck after the v22 upload**, which changes the tree's piece count.

## Raw log

```
19:30:02 studio waits studio.lock.released-8c129aae-filmD2-1926-; heavy waits heavy.lock.released-8c129aae-filmD2-1926-
19:56:55 CLAIMED both
19:57:01 [Atomic] Play
19:57:32 [Atomic] opening: DONE camera Enum.CameraType.Scriptable; title nil
19:58:11 [Atomic] WORLD_BUILT 37 s waited, t 71
19:58:14 [Atomic] bellwood on server: Enum.ModelStreamingMode.Atomic parts 1141
at -2200,-1440 y 61
19:58:49 [Atomic] LOAD cpu 35% free 3206 MB | RobloxStudioBeta 2,196MB, Memory Compression 2,045MB, claude 509MB  FOREGROUND studio=True  
19:58:51 [Atomic] glade mem: total 2204 tex 159 mesh 46
HITCH frames 1699 in 29 s, slow 5
t 4.0 dt 39 | +inst 1401 +parts 657 | rcpu 5.3 rgpu 2.4 hb 0.5 phys 0.7 | tris 1879393 calls 624 | at -2271,-1484
t 5.8 dt 53 | +inst 0 +parts 0 | rcpu 4.9 rgpu 2.3 hb 0.3 phys 0.4 | tris 1657311 calls 611 | at -2305,-1504
t 6.6 dt 42 | +inst 0 +parts 0 | rcpu 5.2 rgpu 3.2 hb 0.1 phys 0.6 | tris 1846979 calls 613 | at -2320,-1513
t 6.6 dt 51 | +inst 3708 +parts 2466 | rcpu 5.5 rgpu 3.4 hb 0.1 phys 1.3 | tris 1840915 calls 609 | at -2321,-1513
t 6.8 dt 127 | +inst 520 +parts 222 | rcpu 31.5 rgpu 3.4 hb 0.3 phys 1.3 | tris 1850709 calls 611 | at -2322,-1514
at -6160,-3720 y 201
19:59:48 [Atomic] LOAD cpu 54% free 3155 MB | Memory Compression 2,554MB, RobloxStudioBeta 1,339MB, claude 937MB, claude 632MB  FOREGROUND studio=False  
20:00:02 [Atomic] FAR AmberfallMonastery | dist 3054 | bellwood parts 0 | n 105 p50 66.7 p95 122.1 max 373.5 >50 102 | rcpu p95 25.1 rgpu p95 0.0 | tris 375936 calls 214 | memMB total 1377 tex 340 mesh 46
at -3400,-6440 y 622
20:00:28 [Atomic] LOAD cpu 100% free 973 MB | Memory Compression 2,364MB, RobloxStudioBeta 1,470MB, node 702MB, node 699MB, claude 691MB, claude 426MB  FOREGROUND studio=False  
20:00:43 [Atomic] FAR SnowRefuge | dist 4090 | bellwood parts 0 | n 115 p50 66.8 p95 102.1 max 145.6 >50 113 | rcpu p95 25.4 rgpu p95 0.0 | tris 851972 calls 313 | memMB total 676 tex 306 mesh 46
at -7750,-6540 y 999
20:01:08 [Atomic] LOAD cpu 45% free 2966 MB | Memory Compression 3,018MB, RobloxStudioBeta 1,365MB, claude 595MB  FOREGROUND studio=False  
20:01:21 [Atomic] FAR MountainRefuge | dist 6018 | bellwood parts 0 | n 120 p50 66.6 p95 67.7 max 80.5 >50 120 | rcpu p95 4.1 rgpu p95 0.0 | tris 315521 calls 301 | memMB total 1404 tex 198 mesh 46
20:01:26 [Atomic] stopped
20:01:33 [Persistent] Play
20:02:11 [Persistent] opening: DONE camera Enum.CameraType.Scriptable; title nil
20:02:42 [Persistent] WORLD_BUILT 29 s waited, t 71
20:02:44 [Persistent] bellwood on server: nil parts 0
20:02:47 [Persistent] LOAD cpu 81% free 4044 MB | Memory Compression 3,176MB, RobloxStudioBeta 1,523MB  FOREGROUND studio=True  
set
20:03:17 [Persistent] ARRIVE bellwood on client after 0.0 s | 25 s: frames 1489 worst 88 ms >50 2 | memMB total 1995
at -2200,-1440 y 61
20:03:51 [Persistent] LOAD cpu 38% free 3291 MB | Memory Compression 2,513MB, RobloxStudioBeta 2,327MB  FOREGROUND studio=True  
20:03:53 [Persistent] glade mem: total 2329 tex 174 mesh 47
HITCH frames 1712 in 29 s, slow 4
t 3.0 dt 45 | +inst 0 +parts 0 | rcpu 5.4 rgpu 2.3 hb 0.2 phys 2.4 | tris 1629145 calls 622 | at -2256,-1473
t 18.6 dt 33 | +inst 0 +parts 0 | rcpu 5.8 rgpu 3.9 hb 0.2 phys 0.3 | tris 1846750 calls 623 | at -2385,-1550
t 19.3 dt 34 | +inst 0 +parts 0 | rcpu 5.9 rgpu 3.6 hb 0.2 phys 0.3 | tris 1870164 calls 665 | at -2372,-1542
t 26.9 dt 33 | +inst 0 +parts 0 | rcpu 5.1 rgpu 3.7 hb 0.2 phys 0.5 | tris 1657954 calls 658 | at -2230,-1459
at -6160,-3720 y 201
20:04:50 [Persistent] LOAD cpu 34% free 3084 MB | RobloxStudioBeta 2,524MB, Memory Compression 2,425MB  FOREGROUND studio=True  
20:05:03 [Persistent] FAR AmberfallMonastery | dist 3054 | bellwood parts 2466 | n 481 p50 16.7 p95 18.5 max 19.5 >50 0 | rcpu p95 4.8 rgpu p95 2.2 | tris 376162 calls 214 | memMB total 2551 tex 334 mesh 47
at -3400,-6440 y 622
20:05:28 [Persistent] LOAD cpu 36% free 2970 MB | RobloxStudioBeta 2,615MB, Memory Compression 2,368MB  FOREGROUND studio=True  
20:05:41 [Persistent] FAR SnowRefuge | dist 4090 | bellwood parts 2466 | n 480 p50 16.7 p95 18.1 max 18.8 >50 0 | rcpu p95 3.9 rgpu p95 1.9 | tris 852139 calls 312 | memMB total 2623 tex 285 mesh 47
at -7750,-6540 y 999
20:06:06 [Persistent] LOAD cpu 31% free 2871 MB | RobloxStudioBeta 2,643MB, Memory Compression 2,317MB  FOREGROUND studio=True  
20:06:19 [Persistent] FAR MountainRefuge | dist 6018 | bellwood parts 2466 | n 481 p50 16.6 p95 18.2 max 19.9 >50 0 | rcpu p95 3.6 rgpu p95 1.7 | tris 315507 calls 301 | memMB total 2649 tex 181 mesh 47
20:06:23 [Persistent] stopped
released /c/Users/disha/AsurasPath/work/studio.lock.released-21be2a3c-bwmode2-1930-200623
released /c/Users/disha/AsurasPath/work/vesperhold-claude/studio.lock.released-21be2a3c-bwmode2-1930-200623
released /c/Users/disha/AsurasPath/work/vesperhold-claude/heavy.lock.released-21be2a3c-bwmode2-1930-200623
20:06:24 RUN_DONE
[exited with code 0]
```

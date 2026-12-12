# Start-forest census, 12 Dec 2026 (data-only Play, single client, nothing saved)

perf-lag. The "before" for forest-look. The Gateway Glade spawn is at (-2200, -1440). Run with `tools/qa/StartAreaCensus.luau`
after `OpeningFlow` DONE and `WorldBuilt`. Studio was not on screen: counts and memory are valid, but view numbers are a single
reading (see the caveat).

## Figures

| Within (horizontal) | Parts | MeshParts | SurfaceAppearance | Shadow casters | Transparent | Lights | Particle emitters |
|---|---|---|---|---|---|---|---|
| 128 studs | 427 | 386 | 356 | 262 | 17 | 11 | 6 |
| 256 studs | 1,095 | 1,007 | 977 | 521 | 26 | 23 | 11 |
| 512 studs | 1,710 | 1,588 | 1,543 | 731 | 26 | 31 | 14 |

- **By kind, within 512:**
  - `Map_Overworld/SliceDressing`: 1,509 parts, 597 of them shadow casters.
  - Entities: 72. Colosseums: 47. `Map_Overworld/Forest`: 10.
  - The start forest is SliceDressing.
- **Whole client scene:** 2.33 M triangles and 720 draw calls (`Stats.Scene*`). The client holds 27.4 k instances and 9.8 k parts.
- **Render passes:** 5.3 M triangles and 1,560 calls in total.

  | Pass | Triangles | Calls |
  |---|---|---|
  | Shadows | 3.0 M | 838 |
  | Opaque | 1.76 M | 353 |
  | Grass | 302 k | 48 |
  | Terrain | 265 k | 306 |
  | Transparent | 0.3 k | 7 |
  | Particles | 5 k | 1 |

- **Memory (MB):**

  | Texture | Terrain | MeshParts | Parts | Particles | PhysicsParts | Instances |
  |---|---|---|---|---|---|---|
  | 179 | 77 | 45 | 18 | 16 | 158 | 141 |

- **Streaming:**
  - The world finished building at t 176 (`WORLD_BUILT`).
  - At the first spawn, nothing within 256 studs of the glade was streamed in.
  - About 5 s after moving to the glade, 1,095 parts within 256 had arrived together. Triangles went from 1.31 M to 2.33 M by t 191.
  - The count was steady from t 191 to t 269.

## Caveat

The per-pass numbers were the same facing N, E, S and W. Two explanations fit:
- Studio, being off screen, did not draw a new frame.
- The query reports the whole render list rather than the view.

Treat them as one reading of the whole scene. The window take (BASELINE, "Start-forest take") repeats them on screen.

## Raw log

```
18:52:11 heavy: owner=owner=ab593821 w30strips Skarn Glide side and Orbit close strips, headless Blender read-only, 
18:52:26 Play
18:53:11 opening flow: DONE camera Enum.CameraType.Scriptable
18:54:17 WORLD_TIMEOUT after 60 s, terrain 2079/4356
18:55:23 WORLD_TIMEOUT after 60 s, terrain 3747/4356
18:55:33 WORLD_BUILT 8 s waited, t 176
18:55:37 at spawn: STREAM t 179 inst 13851 parts 4260 parts256 0 texMB 174 tris 1311733
18:55:42 STREAM t 184 inst 21952 parts 7292 parts256 1095 texMB 208 tris 1364317
18:55:54 STREAM t 191 inst 27365 parts 9813 parts256 1095 texMB 145 tris 2236811
18:56:00 STREAM t 200 inst 27365 parts 9813 parts256 1095 texMB 179 tris 2328432
18:56:06 STREAM t 206 inst 27365 parts 9813 parts256 1095 texMB 179 tris 2328450
18:56:13 STREAM t 212 inst 27365 parts 9813 parts256 1095 texMB 179 tris 2328256
18:56:20 STREAM t 219 inst 27366 parts 9813 parts256 1095 texMB 179 tris 2328100
18:56:26 STREAM t 225 inst 27366 parts 9813 parts256 1095 texMB 179 tris 2328271
18:56:32 STREAM t 232 inst 27366 parts 9813 parts256 1095 texMB 179 tris 2328207
18:56:44 census 1: CENSUS {"streaming":true,"scene":{"tris":2328392,"calls":720},"t":243,"bands":{"512":{"lights":31,"shadow":731,"meshParts":1588,"surfaceAppearance":1543,"instances":3982,"beams":0,"transparent":26,"decals":0,"particles":14,"unions":0,"parts":1710},"128":{"lights":11,"shadow":262,"meshParts":386,"surfaceAppearance":356,"instances":1246,"beams":0,"transparent":17,"decals":0,"particles":6,"unions":0,"parts":427},"256":{"lights":23,"shadow":521,"meshParts":1007,"surfaceAppearance":977,"instances":2553,"beams":0,"transparent":26,"decals":0,"particles":11,"unions":0,"parts":1095}},"views":[{"calls":1590,"passes":{"Grass":[302389,48],"Shadows":[3051309,872],"Transparent":[239,5],"Terrain":[265134,306],"Opaque":[1755210,353],"Particles":[5358,1],"Cloud":[5,5]},"tris":5379644,"dir":"N"},{"calls":1591,"passes":{"Grass":[302389,48],"Shadows":[3050969,872],"Transparent":[239,5],"Terrain":[265134,306],"Opaque":[1755210,353],"Particles":[5316,1],"Cloud":[6,6]},"tris":5379263,"dir":"E"},{"calls":1592,"passes":{"Grass":[302389,48],"Shadows":[3051353,873],"Transparent":[245,5],"Terrain":[265134,306],"Opaque":[1755210,353],"Particles":[5336,1],"Cloud":[6,6]},"tris":5379673,"dir":"S"},{"calls":1591,"passes":{"Grass":[302389,48],"Shadows":[3050647,871],"Transparent":[247,6],"Terrain":[265134,306],"Opaque":[1755210,353],"Particles":[5406,1],"Cloud":[6,6]},"tris":5379039,"dir":"W"}],"centre":[-2200,-1440],"clientInstances":27366,"memMB":{"GraphicsMeshParts":45,"PhysicsParts":158,"GraphicsParticles":16,"GraphicsTerrain":77,"Instances":141,"GraphicsParts":18,"GraphicsTexture":179},"kinds512":[{"transparent":0,"kind":"Map_Overworld/SliceDressing","shadow":597,"parts":1509},{"transparent":16,"kind":"AsurasPath/Entities","shadow":31,"parts":72},{"transparent":9,"kind":"AsurasPath/Colosseums","shadow":38,"parts":47},{"transparent":0,"kind":"PLAYER/AsuraAttire","shadow":23,"parts":23},{"transparent":0,"kind":"PLAYER","shadow":1,"parts":17},{"transparent":0,"kind":"PLAYER/Asur
18:57:10 census 2: CENSUS {"streaming":true,"scene":{"tris":2328422,"calls":721},"t":269,"bands":{"512":{"lights":31,"shadow":731,"meshParts":1588,"surfaceAppearance":1543,"instances":3984,"beams":0,"transparent":26,"decals":0,"particles":16,"unions":0,"parts":1710},"128":{"lights":11,"shadow":262,"meshParts":386,"surfaceAppearance":356,"instances":1248,"beams":0,"transparent":17,"decals":0,"particles":8,"unions":0,"parts":427},"256":{"lights":23,"shadow":521,"meshParts":1007,"surfaceAppearance":977,"instances":2555,"beams":0,"transparent":26,"decals":0,"particles":13,"unions":0,"parts":1095}},"views":[{"calls":1560,"passes":{"Grass":[302389,48],"Shadows":[2975938,838],"Transparent":[263,7],"Terrain":[265134,306],"Opaque":[1755210,353],"Particles":[5382,1],"Cloud":[7,7]},"tris":5304323,"dir":"N"},{"calls":1559,"passes":{"Grass":[302389,48],"Shadows":[2964990,838],"Transparent":[269,7],"Terrain":[265134,306],"Opaque":[1755210,353],"Particles":[5374,1],"Cloud":[6,6]},"tris":5293372,"dir":"E"},{"calls":1558,"passes":{"Grass":[302389,48],"Shadows":[2957582,837],"Transparent":[253,7],"Terrain":[265134,306],"Opaque":[1755210,353],"Particles":[5394,1],"Cloud":[6,6]},"tris":5285968,"dir":"S"},{"calls":1556,"passes":{"Grass":[302389,48],"Shadows":[2954794,835],"Transparent":[247,7],"Terrain":[265134,306],"Opaque":[1755210,353],"Particles":[5436,1],"Cloud":[6,6]},"tris":5283216,"dir":"W"}],"centre":[-2200,-1440],"clientInstances":27368,"memMB":{"GraphicsMeshParts":45,"PhysicsParts":158,"GraphicsParticles":16,"GraphicsTerrain":77,"Instances":141,"GraphicsParts":18,"GraphicsTexture":179},"kinds512":[{"transparent":0,"kind":"Map_Overworld/SliceDressing","shadow":597,"parts":1509},{"transparent":16,"kind":"AsurasPath/Entities","shadow":31,"parts":72},{"transparent":9,"kind":"AsurasPath/Colosseums","shadow":38,"parts":47},{"transparent":0,"kind":"PLAYER/AsuraAttire","shadow":23,"parts":23},{"transparent":0,"kind":"PLAYER","shadow":1,"parts":17},{"transparent":0,"kind":"PLAYER/Asur
18:57:17 RUN_DONE
```

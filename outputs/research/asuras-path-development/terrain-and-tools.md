# Card R4: terrain, route concept and external tools

Date: 1 December 2026. Antislop (core and copywriting) read first, "during" mode applied to this text: no em dashes, specific claims only, nothing invented. Anything not cited is marked "inference".

## 1. Image access

All three screenshots opened with the Read tool and were inspected directly. No access gap.

| File | Opened | What I can see (my own reading of the pixels) |
|---|---|---|
| `C:\Users\disha\Pictures\Screenshots\Screenshot 2026-11-30 212000.png` | Yes | Low camera looking up at a multi-tier pagoda stack fused to a black smokestack mass, on a rocky hill. Dark bare branches frame left and right. Two smoke plumes lean right. Crows in the sky. A small orange fire at lower right. Heavy fog darkens the base. |
| `C:\Users\disha\Pictures\Screenshots\Screenshot 2026-11-30 174347.png` | Yes | A wide, flat stone and shallow-water floor between two steep sides. A cloaked player stands left in the foreground, one enemy mid-floor with a raised sword. A two-tier pavilion on an outcrop closes the far end under a narrow bright sky gap. Pines on both slopes, mist between layers. |
| `C:\Users\disha\Pictures\Screenshots\Screenshot 2026-11-30 174351.png` | Yes | A tall, narrow cliff corridor. Bamboo and pine mass on the left, a sheer rock face on the right with a broken bamboo scaffold and fence. A pale sky slot sits between two cliff towers, with a second layer of rock in haze beyond. Player in motion in the foreground. |

Caveat: the screenshots carry a "LIVE" badge and a Windows activation watermark, so they are stream or desktop captures. The images do not say what game they show. I treat them as the lead's reference images, as the task did, and I do not attribute them to any title.

Observations by purpose (the lead's notes defined each purpose; the observations are mine):

- Image 212000, landmark silhouette and framing. The landmark reads as one tall, dark, stepped shape against the brightest part of the sky. Foreground branches are the darkest value in the frame and sit at both edges, so they act as a window. Fog dims the base and leaves the top clear. Smoke gives a moving direction line toward the upper right. Reading order: foreground silhouette, mid-ground landmark base, summit.
- Image 174347, elevation and orientation. The fight floor is wider than the player is tall by roughly an order of magnitude (inference from relative figure size). Both sides rise well above the fight. The pavilion on its outcrop is the only man-made roof in view, placed at the far end under the sky gap, so it tells the player which way the route continues. Light falls in a shaft onto the floor behind the enemy, which marks the fight area.
- Image 174351, corridor, vegetation, transition. Left side dense and vertical (bamboo), right side bare rock. That asymmetry gives one open side and one closed side. A fence line and scaffold wreck run parallel to travel and point at the exit. The sky slot is the exit signal. Rock further back is hazed, so depth reads without any marker.

## 2. Phantom Blade Zero, official footage

Hard limit: I cannot watch video, and WebFetch could not return any YouTube video URL or timestamp (the channel page returned navigation text only; the articles embed the video without a link). So there is no mm:ss citation in this section, and I am not inventing any. Nothing below was viewed as thumbnails or stills by me. Each note says its actual source type.

| Note | Source type | Source |
|---|---|---|
| S-GAME published an 11-minute trailer with pre-orders on 11 August 2026, posted by the game's official YouTube account. | Article (text) | [Gamingtrend](https://gamingtrend.com/news/phantom-blade-zero-unveils-an-11-minute-trailer-and-opens-pre-orders/), [Game Informer](https://gameinformer.com/2026/08/12/new-phantom-blade-zero-trailer-reveals-donnie-yen-and-an-upcoming-state-of-play) |
| The opening encounter has fights atop a speeding wagon; the article gives no location detail. | Article (text) | Game Informer, same URL |
| The demo mainly shows two stages named Fog Forest Hunt and Lone City Showdown, ink-wash-inspired visuals, dynamic lighting, rain-soaked Jiangnan-style alleys, weather that changes with combat intensity. | Article (text) | [TechNode](https://technode.com/2026/08/13/phantom-blade-zero-releases-11-minute-gameplay-demo-hits-eight-million-views-in-one-day/), which also links a Bilibili copy: https://www.bilibili.com/video/BV1Hmuv68EWW/ (not S-GAME's YouTube channel; I did not open it) |
| World described as eight hand-crafted maps, from huge lakes to narrow valleys packed with bandits. | Search-result snippet summarising press coverage | WebSearch result for the 11-minute trailer query; the underlying article was not individually opened, so treat as secondhand |
| Other official uploads exist: a June 2026 Special Teaser, an October 2026 launch trailer. | Article (text) | [RPG Site](https://www.rpgsite.net/news/20513-phantom-blade-zero-gets-new-special-teaser-trailer-at-june-2026-state-play), [Gematsu](https://gematsu.com/2026/10/phantom-blade-zero-launch-trailer-ps5-physical-editions-launch-in-2027) (the Gematsu page gave no runtime or location detail) |

What this supports: the press descriptions name "narrow valleys" and a lake-and-valley variety, and ink-wash mood with weather tied to combat. They do not describe route layout, arena size or elevation, so no layout claim below is drawn from the footage. The route concept in section 3 rests on the three screenshots and on this repo's own data. Gap for the lead: someone who can watch the S-GAME YouTube uploads needs to supply real mm:ss references if footage evidence is required.

## 3. Original route and arena concept: Amberfall Ravine (GoldenRavine)

Chosen region: Amberfall, not Bellwood. Reason: its measured ravine already matches the three images (steep sides, a flat floor, a bridge and a monastery as landmarks), and picking it avoids touching the Bellwood temple work order. I read the Bellwood handoff (`outputs/claude-open-world-2026-11-14/handoff/CLAUDE_BELLWOOD_REPLACEMENT_HANDOFF.md:3`, `:53`) and nothing here changes Bellwood, its creator stair reference, its guardian lions or its order (art first, Roblox replacement after).

### 3.1 Repo facts used

- Region box and biome: `src/shared/Overworld.luau:53` (GoldenRavine, "DryRavine", x -7600..-5200, z -4200..-800).
- Chasm: HalfWidth 225, Depth 450, centreline points (-6000,-3900), (-5900,-3500), (-5950,-3150), (-6050,-2600); Shelf profile `{0,1},{0.4,1},{0.5,0.65},{0.68,0.62},{0.78,0.3},{0.9,0.28},{1,0}` at `src/shared/Overworld.luau:652-654`. Inference from the Shelf data: the floor is flat to 0.4 x 225 = 90 studs either side of the centreline (about 180 wide), a lower ledge sits near 0.62 depth, a higher ledge near 0.28 depth.
- Measured heights from the earlier plan: rim 294 to 302, chasm floor about -165 (flat along x -5950 from z -1500 to -4000), lower shelf 15 to 40, ledge band 158 to 205. `outputs/claude-open-world-2026-11-14/workers/amberfall-ravine-plan.md:7-60` and `:87-110`. Those are the earlier worker's numbers, measured with `heightAt`; no Studio check.
- Existing route pieces: Overlook node (-5550,300,-3150) `Overworld.luau:367`; ShelfEast ramp from (-5700,296,-3200) to (-5775,21,-3560), width 8, `:481`; stone AmberfallCrossing deck at z -3150, width 18, `:473`; Grotto node (-5900,-60,-3000), underground, `:369` and `:611`.
- Landmarks: Cliff Monastery origin (-6160,196,-3720), waterfall mist with `Roar = 300` and amber leaves, `src/shared/LandmarkLayout.luau:257-292`; Broken Ravine Bridge origin (-6050,292,-2600), footprint radius 290, `:216-223`.
- The reserved arena in this region is 180 x 100 x 180 at (-7100,0,-1700), `Overworld.luau:281`. It is elsewhere, so this concept does not displace it.
- Floor has no walkable path today (plan `:64-86`, defect d) and the grotto has no access. This concept proposes one. Everything about the new stair is a proposal, unverified in Studio.

### 3.2 Concept: "the Floor of Amberfall"

Idea (original): the player leaves the rim, drops through the shelf, comes down into the ravine floor through a pinched neck, and meets a wide fight floor with the viaduct and the monastery overhead. The viaduct and the Broken Bridge are the orienting silhouettes. Nothing here is a copy of a reference layout. It borrows three principles only: one open side and one closed side in the corridor, a bright slot as the exit cue, and a fight floor much wider than the approach.

Sequence, with a local frame: floor centreline x about -5920, floor Y about -165, north = -Z.

| # | Space | Position (world) | Size (studs) | Elevation | Notes |
|---|---|---|---|---|---|
| 1 | Approach | Overlook (-5550,300,-3150) to ShelfEast top (-5700,296,-3200) | about 160 long, rim road width 18 | flat, 296 to 300 | Open sky, long sightline north-west to the monastery finial and south to the viaduct. Existing. |
| 2 | Shelf descent | ShelfEast (-5700,296,-3200) to (-5775,21,-3560) | about 368 long, width 8 now, propose 12 | drops 275 | Existing ramp. Closed side on the left (wall), open void on the right. This is the compression part 1. |
| 3 | Shelf landing | (-5775,19,-3560) | 40 x 60 pad, level | 19 | Rest space with dense cover. The player loses the rim sightline here, which resets the view. Proposed. |
| 4 | Floor stair | from the landing north-west to about (-5830,-165,-3790) | about 250 run, width 10, two 24-stud landings | drops 184 (about 36 degrees, the same grade as ShelfEast) | Proposed, unverified. Switchbacks may be needed; the shelf is only about 40 studs wide by the Shelf data (inference). |
| 5 | Neck (compression) | floor at z -3790 to -3610 | 46 wide x 90 long, then a 40 stud ramp-up of width | -165 | Two fallen sandstone masses (Rock seats, as `LandmarkLayout.luau:231-240` uses) pinch the floor from 180 to 46. Dark, damp, bamboo-like stems on the left, bare rock on the right (image 174351 treatment, adapted to a dry biome). |
| 6 | Reveal | neck mouth (-5920,-165,-3610) | the floor opens to 180 | -165 | Sky slot overhead is about 450 wide. First view of the viaduct deck 457 above and 460 south, and the monastery up-left. Waterfall sound arrives here (Roar 300, `LandmarkLayout.luau:288`). |
| 7 | Arena | centre (-5920,-165,-3420) | 180 wide x 360 long (z -3600 to -3240), area 64,800 | -165, with a 6 stud rubble plinth and a 3 stud dry channel inside | Twice the area of the reserved 180 x 180 arenas (`Overworld.luau:281`). Optional widening: move the Shelf `0.4` knot to `0.55` for about 250 wide, but that is a terrain change affecting every Chasm sample, so test first. |
| 8 | Exit | south end, pier bases of the crossing at z -3150 | 90 studs of pier cover | -165 | Exit through the Grotto (-5900,-60,-3000) by cut stair or lift, a Lift definition like `Overworld.luau:492`. Not designed beyond that; the plan flags that a lift lands at floor Y unless changed. |

### 3.3 Sightlines to the orienting landmarks

Angles use the origin numbers above; deck Y 292 from `LandmarkLayout.luau:216-223`. All are inference from coordinates and need a Play capture.

| From | To | Horizontal | Vertical | Elevation angle |
|---|---|---|---|---|
| Neck mouth (-5920,-165,-3610) | Broken Bridge deck centre (-6050,292,-2600) | about 1017 | 457 | about 24 degrees |
| Arena centre (-5920,-165,-3420) | Broken Bridge deck centre | about 829 | 457 | about 29 degrees |
| Arena centre | Monastery origin (-6160,196,-3720) | about 384 | 361 | about 43 degrees |
| Arena centre | Crossing deck above (-5920,290,-3150) | 270 | 455 | about 59 degrees |

Reading: the bridge (24 to 29 degrees) is the long orienting line. It reads as a horizontal bar with a 114-stud gap (plan `:56`), which tells the player "south". The monastery is the near, high landmark on the west wall. The crossing is overhead and works as a ceiling and a shadow edge, not as a landmark.

### 3.4 Vegetation density

Targets are design values, not measured. "Cover" means share of ground area with planting or debris within the stated band.

- Rim approach: sparse, about 10 percent. Dry scrub and amber leaves so the sky and the void stay visible.
- Shelf descent and landing: dense on the closed (wall) side, about 60 percent, clinging scrub and vines; open side bare. Mirrors the one-dense-side, one-bare-side split in image 174351.
- Floor stair: 40 percent, thinning.
- Neck: 50 percent on the left wall base, 0 on the right; dark and damp.
- Arena: under 10 percent inside the fight area so footing and enemy reads stay clean. Dense planting only above the 6 stud plinth line and at the edges, about 30 percent. Fallen amber leaves (the monastery's leaf sheet, `LandmarkLayout.luau:292`) drift across at low density.

### 3.5 Reading the route without UI

- Light: the shelf and stair are in shade, the neck is darkest, the arena has one lit shaft on the floor (image 174347 treatment). Bright means "go here".
- Silhouette order: viaduct as ceiling, bridge as the far bar, monastery finial as the near vertical. Three shapes with different heights prevent confusion.
- Sound: waterfall roar rises toward the arena (Roar 300). Bell and chimes from the monastery fade in behind it. Inference that this suffices as a distance cue.
- Colour: amber leaves drift downstream along the route. Red paper lanterns (the monastery's, `LandmarkLayout.luau:298-303`) mark side branches only, never the main line.
- Geometry: a fence and scaffold line along the stair edge, parallel to travel and pointing at the neck (image 174351). The closed wall side stays on the player's left on the descent, so "keep the wall" is the rule.

### 3.6 Open risks for the lead

1. The Floor stair is proposed ground, not measured. Humanoid climbing at 36 degrees is assumed from ShelfEast (existing, plan `:64-86`), not tested.
2. Whether the floor is really flat and 180 wide at z -3240 to -3600 is from the Shelf data and one transect (plan `:48-58`). Check with `heightAt` before placing anything.
3. The crossing's piers (stated in the Blockout comment, `Overworld.luau:471`) may stand inside the arena's south end; confirm.
4. Frame cost of a 450-stud-deep ravine view is unmeasured.

## 4. External tools

Rule applied: repository URL opened and the licence file fetched from the repository itself. Roblox runs Luau only, so a native library cannot run in-engine. "Offline" means it helps author, bake or precompute data that Luau then loads (this project already keeps engine-free Luau data, for example `Overworld.luau:1-9`).

| Tool | Upstream | Licence (file) | Runs in Roblox? |
|---|---|---|---|
| Jolt Physics | https://github.com/jrouwe/JoltPhysics, "A multi core friendly rigid body physics and collision detection library" | MIT. https://raw.githubusercontent.com/jrouwe/JoltPhysics/master/LICENSE (copyright Jorrit Rouwe; the file excerpt did not print the title, its terms match MIT; the repo page sidebar says MIT) | No |
| Terrain3D | https://github.com/TokisanGames/Terrain3D, "A high performance, editable terrain system for Godot 4" | MIT License. https://raw.githubusercontent.com/TokisanGames/Terrain3D/main/LICENSE.txt (Cory Petkovsek, Roope Palmroos and contributors) | No (Godot only) |
| Effekseer | https://github.com/effekseer/Effekseer, particle effect editing tool | The MIT License at https://raw.githubusercontent.com/effekseer/Effekseer/master/LICENSE (Effekseer Project). The editor's `LICENSE_TOOL` (https://raw.githubusercontent.com/effekseer/Effekseer/master/LICENSE_TOOL) lists mixed third-party terms: MIT for most, Microsoft Public License for DirectX Tool Kit, SIL Open Font License 1.1 for a bundled font, and several permissive licences whose names the file does not state | No (runtimes for Unity, Unreal, Godot and others, not Roblox) |
| Godot Voxel Tools | https://github.com/Zylann/godot_voxel, "Voxel module for Godot Engine" | MIT. https://raw.githubusercontent.com/Zylann/godot_voxel/master/LICENSE.md (Marc Gilleron, 2016-2024) | No (Godot module) |
| Recast Navigation | https://github.com/recastnavigation/recastnavigation, "Industry-standard navigation-mesh toolset for games" | zlib. https://raw.githubusercontent.com/recastnavigation/recastnavigation/main/License.txt (Mikko Mononen, 2009; the file does not print the name, its terms match zlib, and the repo page says Zlib) | No |

Identity flags:

- "Godot Voxel Tools" is ambiguous. I took it to mean Zylann's `godot_voxel` (the README titles itself "Voxel Tools for Godot"). The page lists 394 forks; I did not audit any fork, so any fork's licence must be checked on its own page before use. The README itself shows a "GDExtension Builds" badge but also lists GDExtension support as future work, so which build form is primary is unclear.
- Jolt: I only opened the C++ repository. Other projects that wrap Jolt (for example JavaScript ports) are separate repositories with their own licences; I did not check them.
- Terrain3D: the name is generic; the one checked is the Godot 4 addon by TokisanGames. A repo for a different engine with the same name would have a different licence.
- Effekseer: the repository licence is MIT, but its editor bundles components under other licences (above). The runtimes have their own files (`LICENSE_RUNTIME_DIRECTX`, `LICENSE_RUNTIME_VULKAN` exist on the repo page, terms not read). Do not assume the tool and runtime terms match.
- Recast: the repo is under the `recastnavigation` organisation. That it continues the original author's repository is inference; I did not open the original.

### Assessment

| Tool | Concrete use here | Roblox runtime or offline | Integration cost | Verdict |
|---|---|---|---|---|
| Jolt | Settle the neck's fallen sandstone masses and rubble into natural rest poses, then write the poses as placements. | Offline only | C++ build or a wrapper, plus an export step to Luau placements. Blender's built-in rigid body should give the same result (inference), so this adds a dependency for no new capability. | Pass |
| Terrain3D | Sculpt and erode the ravine floor and shelves with brushes. | Offline only | The world is procedural Luau (`Overworld.TerrainDef`, `Overworld.luau:652`), so heightmaps from Terrain3D would need a new import path replacing the data model. High. | Pass |
| Effekseer | Design a falling-leaf or spray effect and see its timing. | Offline reference only. Roblox's `ParticleEmitter` would need hand-rebuilding. Whether Effekseer can export sprite sheets was not verified. | Learn a second editor, then recreate by hand. | Pass, until sprite-sheet export is confirmed |
| Godot Voxel Tools | Generate overhang and cave SDF shapes for the neck, bake to meshes in Blender, upload as MeshParts. | Offline only | New Godot toolchain and a mesh export; Blender already covers procedural modelling in this project (`CLAUDE.md` Blender section). | Pass |
| Recast Navigation | One-off check that the arena, neck and stair have no unreachable pockets and that clearances hold, using a heightfield sampled from `heightAt`. | Offline only | Build C++ (cost unverified), export a mesh, read the result. The repo already has route audits (`tools/audit_world_routes.luau` appears in the changed-file list) and Roblox has its own pathfinding service. | Prototype only if the existing audit cannot test the new stair; otherwise pass |

## 5. Blockers

- No mm:ss video citations are possible from this session (video not viewable, no YouTube URLs returned). Section 2 states this.
- The new stair, floor flatness and sightline angles are unverified until a Studio check, which this task forbids.

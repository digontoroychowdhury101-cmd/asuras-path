# Saltreach Stone Hand v2

## (a) Production Brief: Saltreach_Stone_Hand (v2)

**Type:** Environment hero landmark (static)
**Target:** Roblox game engine (The Saltreach / AridBasin open-world biome)
**Style:** Realistic weathered desert monument (sun-bleached sandstone and limestone carving, iron-stained strata, wind-scoured flutes, crystalline salt efflorescence)
**Poly Budget:** Under 18,000 triangles per sub-mesh, no total triangle cap, no decimation (ref: polycount-budgets.md and project standing rules)
**Texture Budget:** 2048x2048 px PBR maps (Base Color, Roughness/ORM, OpenGL Normal) for `Hand_Sandstone` and `Hand_SaltCrust`, GLB under 20 MB
**Export:** glTF 2.0 binary (`Saltreach_Stone_Hand.glb`), 1 BU = 1 stud (0.28 m), Blender +Z up (glTF +Y up), palm facing Blender -Y, X/Y recentred at ground origin with Z = 0 at the desert salt surface and buried forearm extending below Z = 0
**Pivot:** Ground centre (0, 0, 0) at desert floor entry; buried stone extends below Z = 0 to seat cleanly on sloped terrain
**Animation:** None (static landmark)

### Active Skills
1. `blender-director` : pipeline planning, production brief, QA gates
2. `blender-modeler` : parametric BMesh lofting, clean quad-dominant topology, sharp edge splitting, origin recentring
3. `sculpting` : anatomical palm/finger relief, unidirectional wind-scour grooves, rounded windward edges, mated conchoidal fracture surfaces
4. `environment-artist` : canyon-scale silhouette (40-60 studs above ground once placed, clear at 300+ studs), diagonal burial in organic salt drifts, grounded debris composition
5. `antislop` (during mode) : intentional geological and sculptural choices, evidence over claims, clean comments and documentation

### Pipeline Phases
- [x] Reference & Planning (audited v1 script, v1 renders, BiomeDressing LOOKS_SALT/HARD tables, creator critique)
- [x] Blockout & Silhouette (diagonal ~34 deg burial pose, no plinth/slab, five digits breaking horizon at distinct heights)
- [x] Modeling (high-res palm, buried wrist, intact index/middle/thumb, snapped ring and pinky stumps, separate `Spalls_*` fallen pieces and shards, asymmetric salt drifts)
- [x] Cleanup & Topology (verified manifold solids, fixed fracture rim ring clearance, split sharp edges cleanly, every sub-mesh < 18,000 tris)
- [x] UVs (shared smart-projected 2048 stone atlas at 63.52% coverage / 18.3 px/stud; world-scale planar UVs on salt drifts)
- [x] Materials/Textures (sun-bleached limestone/sandstone base, iron-stained geological bands, directional wind scouring, windward and hollow salt crust, fresh pale fracture stone)
- [x] Optimization (verified 2048x2048 embedded maps and 14.79 MB GLB without decimation)
- [x] Export & Validation (headless Blender 5.3 run under `heavy.lock`, visually inspected all three 1600x1000 renders across three passes)

### Headless Execution Plan
1. Rework `tools/blender/overworld/saltreach_stone_hand.py` in place, keeping CLI conventions, GLB export naming (`Saltreach_Stone_Hand`), sub-mesh roots (`Hand`, `Finger`, `Spalls`), and bbox recentring.
2. Acquire `work/vesperhold-claude/heavy.lock`, run headless Blender 5.3 writing work/GLB/maps to `work/vesperhold-claude/saltreach-hand-v2` and the three renders to `outputs/claude-open-world-2026-11-14/kit/saltreach/`.
3. Visually inspect `hand_v2_hero_eye_level.png`, `hand_v2_grazing_low.png`, and `hand_v2_distance_300studs.png`; iterate geometry, fracture, erosion, and framing until all critique points pass.
4. Release `heavy.lock` and record measured metrics in sections (b) through (f).

## (b) Sub-mesh List and Triangle Counts

All nine sub-meshes were measured directly from `Saltreach_Stone_Hand.glb` (14,792,324 bytes; all embedded maps 2048x2048 px). Every sub-mesh is well under the 18,000-triangle limit with no decimation, and every sub-mesh uses only the allowed `LOOKS_SALT` / `HARD` roots (`Hand`, `Finger`, `Spalls`).

| Sub-mesh | Root | Material | Triangles |
|---|---|---|---:|
| `Saltreach_Stone_Hand__Hand_Palm` | `Hand` | `Hand_Sandstone` | 13,102 |
| `Saltreach_Stone_Hand__Hand_Fingers` | `Hand` | `Hand_Sandstone` | 10,008 |
| `Saltreach_Stone_Hand__Hand_Thumb` | `Hand` | `Hand_Sandstone` | 5,600 |
| `Saltreach_Stone_Hand__Finger_Stumps` | `Finger` | `Hand_Sandstone` | 4,856 |
| `Saltreach_Stone_Hand__Hand_Salt` | `Hand` | `Hand_SaltCrust` | 4,804 |
| `Saltreach_Stone_Hand__Spalls_Ring_Finger` | `Spalls` | `Hand_Sandstone` | 3,168 |
| `Saltreach_Stone_Hand__Hand_Wrist` | `Hand` | `Hand_Sandstone` | 2,000 |
| `Saltreach_Stone_Hand__Spalls_Pinky_Tip` | `Spalls` | `Hand_Sandstone` | 1,600 |
| `Saltreach_Stone_Hand__Spalls_Shards` | `Spalls` | `Hand_Sandstone` | 1,182 |
| **Total** | | | **46,320** |

## (c) Bounding Box in Studs (Roblox Y-up)

- Full GLB assembly (including buried forearm below Y = 0, `Hand_Salt`, and `Spalls_*`): **X = 85.76, Y = 80.54, Z = 48.24 studs** (`min = [-43.29, -26.06, -21.26]`, `max = [42.48, 54.48, 26.98]`).
- Stone hand core above ground (`Y >= 0`): **X = 53.27, Y = 54.48, Z = 38.88 studs** (15.25 m tall at 0.28 m/stud).
- Staggered digit peak heights above `Y = 0`: middle 54.24, index 49.79, ring stump 32.30, thumb 30.21, pinky stump 27.09 studs.

## (d) Suggested Sink Value

**Suggested Sink:** `1.0` stud. Because the buried forearm already extends 26.06 studs below `Y = 0` and the salt drift and spall skirts already feather 0.40 to 0.72 studs below `Y = 0`, sinking by `1.0` stud seats the outer drift and shard skirts cleanly into Saltreach's gentle basin slopes without burying `Spalls_Shards` (top at +1.62 studs) while leaving the landmark 53.5 studs (15.0 m) tall above ground.

## (e) What Changed Versus v1

- Removed the upright Gate-Statue-style wheel bracelet collar and vertical stalk look; the weathered forearm and lower ulnar palm now plunge diagonally underground with no plinth, slab, or rectangular base.
- Re-posed the hand at a ~34 deg diagonal burial tilt (26 deg ulnar roll, 18.5 deg palmar pitch, 5 deg wrist extension) and recentred X/Y on the above-ground footprint so all five digits break the horizon at staggered heights (27.1 to 54.2 studs).
- Scaled the landmark from 43.8 studs up to 54.48 studs above ground so it reads at canyon scale (40-60 studs once placed) and holds a clear five-digit silhouette from 325+ studs away.
- Upgraded fractures from one snapped finger to two (ring and pinky) with mathematically mated dished conchoidal break faces, concentric arrest ribs, and split cleavage steps, exporting fallen pieces and 10 angular flakes as three separate `Spalls_*` sub-meshes (`Spalls_Ring_Finger`, `Spalls_Pinky_Tip`, `Spalls_Shards`).
- Added real geometric unidirectional wind-scoured yardang flutes plus matching normal striations along one canyon wind vector, windward edge rounding on the ulnar flank, richer sun-bleached limestone/sandstone shading, iron-oxide stained diagonal strata bands, and higher-contrast crystalline salt crust on the windward face, base, and palm hollows.
- Replaced the ten v1 captures with the three requested 1600x1000 renders (`hand_v2_hero_eye_level.png` with a 1.75 m neutral capsule proxy excluded from GLB, `hand_v2_grazing_low.png`, and `hand_v2_distance_300studs.png`), while preserving the existing CLI and optional capture-directory argument.

## (f) Exact List of Files Changed or Created

- Edited: `C:\Users\disha\AsurasPath\tools\blender\overworld\saltreach_stone_hand.py`
- Created render: `C:\Users\disha\AsurasPath\outputs\claude-open-world-2026-11-14\kit\saltreach\hand_v2_hero_eye_level.png`
- Created render: `C:\Users\disha\AsurasPath\outputs\claude-open-world-2026-11-14\kit\saltreach\hand_v2_grazing_low.png`
- Created render: `C:\Users\disha\AsurasPath\outputs\claude-open-world-2026-11-14\kit\saltreach\hand_v2_distance_300studs.png`
- Created report: `C:\Users\disha\AsurasPath\outputs\claude-open-world-2026-11-14\workers\saltreach-hand-v2.md`
- Work/scratch outputs (under `C:\Users\disha\AsurasPath\work\vesperhold-claude\saltreach-hand-v2\`): `Saltreach_Stone_Hand.glb`, `maps/` (2048 px PBR maps), and headless run logs (`run_v2_pass1.log`, `run_v2_pass2.log`, `run_v2_pass3.log`).

## Placement in the game (Claude, win-126)

- **Site:** (-8480, -2800), yaw 52, Sink 27.06, on its own dune beside the Cistern-to-Canyon road.
- **Distances:** 880 studs from the Colossal Sword, 1,110 from the Gate Statue, 500 from the kilns.
  - The first trial site, (-9048, -3215), sat 111 studs from the bazaar gate wall and 183 from the Sword, so it was dropped.
- **Reveal:** a terrain raycast along the road shows the hand is hidden until the road crests a rise 300 studs out. From there the fingers appear over the crest. The palm faces travellers coming down from the Cistern.
- **Play captures:** `captures/win/stone_hand_v2_play_near.jpg` and `stone_hand_v2_play_crest_reveal.jpg`.
- **Not checked yet:** dusk, the lower graphics setting, walking around the base for collision, and two-client.

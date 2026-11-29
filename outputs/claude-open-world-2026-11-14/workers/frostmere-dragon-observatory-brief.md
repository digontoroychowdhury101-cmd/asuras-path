# Frostmere Ice Dragon & Ruined Observatory — Blender Generator Brief

## 1. Scope and Sources

- **Target scripts:** `tools/blender/overworld/frostmere_dragon.py` and `tools/blender/overworld/frostmere_observatory.py`.
- **Concept sheet:** `outputs/claude-open-world-2026-11-14/concepts/frostmere_1_sheet.webp` (referenced in `LANDMARK-BUILD-SPEC.md` §4). The implementer must open and inspect this image before modelling; this brief was authored without viewing the image, so unverified visual details are marked **`confirm on sheet`**.
- **Spec look:** cold blue fill light, snow/ice glitter, crisp long shadows.
- **Creator constraints:** 2048x2048 maps, never decimate, every sub-mesh strictly under 18k tris (target under 12k), original procedural Blender geometry only (no Meshy, no NC/ND/paid/Creator Store assets).
- **Craft standard:** apply `.agents/skills/antislop/antislop/SKILL.md` in `during` mode while building — Craftsmanship Standard C-1 (Intentionality), C-2 (Functional Completeness), C-3 (Content-Driven Composition), C-4 (Resilience), C-5 (Evidence Over Claims).
- **Implementer setup:** load the `blender-director` and `blender-modeler` skills from the user skills folder before Blender work. Run only one heavy Blender job at a time under `work/vesperhold-claude/heavy.lock`.

## 2. Helper API and Build Conventions

Reuse `tools/blender/overworld/slice_kit.py`, `saltreach_lib.py`, and `saltreach_sword.py` (following the `exec` pattern in `saltreach_*.py`):

- `obj(piece, sub, bm, mat, smooth=False)` — register sub-mesh and assert under `TRI_CAP` (18000).
- `bx(bm, x, y, z0, sx, sy, sz, rz=0, mode="stone", bev=0.12, jag=0, uvs=8)` — chamfered box, bottom-centre origin, world-stud UVs.
- `cyl(bm, x, y, z0, r0, r1, h, seg=10, uvs=8)` — cone or cylinder frustum.
- `lathe(bm, prof, x, y, z0, seg=20, turns=5, uvs=4)` — closed `(r, z)` profile, full 360° only.
- `tube(bm, pts, radii, sides=7, uvs=8)` — sweep along control points with per-point radii.
- `loft_beam(bm, length, d, t, warp, ...)` — `slice_kit` warped beam, usable for banner cloth.
- `blk(bm, x, y, z0, sx, sy, sz, rz, bev, disp, cuts, mode, uvs)` — `saltreach_lib` subdivided, noise-displaced hewn block.
- `rock(bm, c, R, rr, ...)` — `slice_kit` rubble rock; `blob(bm, c, R, seed, sub, k, uv)` — `saltreach_sword` snow/crust mound.
- `moved(bm, build, matrix, offset)` — place a sub-build.
- `shoot(sc, cam, eye, target, lens, path)` — render a named check shot; `setup_render()` and `make_figure()` (5.5-stud human scale figure) are provided in the libs.
- Materials: `mk(name, col, h, rough, k, double, metal)` in `saltreach_lib`; `slice_kit` exposes `stone_mat`, `bronze_mat`, `granite_mat`, `glow_mat`.
- **Output paths:** `saltreach` `run(fam, build, mats)` writes to `assets/source/overworld/saltreach` and `upload/saltreach`. Override output paths in both frost scripts so GLBs and `family_frostmere.json` write to `assets/source/overworld/frostmere/`. Note: `assets/source/overworld/upload/frostmere/` already holds the `Frost_` kit from another lane — confirm its owner before merging anything into it.
- **Blender invocation:** `"C:/Program Files/Blender Foundation/Blender 5.2/blender" -b --python <script>`. Support a `SALT_NORENDER`-style env switch (e.g. `FROST_NORENDER=1`) to skip renders during geometry passes.
- **Coordinates:** 1 Blender unit = 1 stud, Z up (Y up on GLB export), base centre at `(0, 0, 0)`, front faces `-Y`.

## 3. Piece Specifications

All names avoid collisions with existing `src/shared/BiomeDressing.luau` `FROSTMERE_KIT` entries (`Frost_Beacon_Hero`, `Frost_Lantern`, `Frost_Brazier`, `Frost_Cairn`, `Frost_Ice_Shards_A/B`, `Frost_Scree_A/B`, `Frost_Cliff_Wall_A/B`, `Frost_Cliff_Corner`, `Frost_Prayer_Flags`, `Frost_Retaining_Wall`, `Frost_Stair_Run`, `Frost_Dock_Section`, `Frost_Fishing_Hut`, `Frost_Sled`, `Frost_Fir*`, `Frost_Birch*`, `Frost_Boulder*`, `Frost_Shrub*`, `Frost_Grass_Tuft*`, `Frost_Dead_Snag`, `Frost_Fallen_Log`). Bbox format is `X x Y(up) x Z` in studs.

### 3A. Ice Dragon (`tools/blender/overworld/frostmere_dragon.py`)

Pieces emerge from the frozen lake as a single serpent arching through ice. Ribs are placed by the registry, not baked into the spine.

1. **`Frost_Dragon_Skull`** — Bbox `34 x 22 x 52`
   - **Silhouette:** Horned serpentine skull emerging from ice with a heavy overhanging brow ridge, tapered snout, slightly open lower jaw, and two thick horns swept back along the cranium. Jaw gape, teeth/fang presence, and horn curvature: `confirm on sheet`.
   - **Subs & budget:** `Bone` (`Frost_Bone`, ~7–10k tris: cranium lathe, snout and horn tubes), `Jaw` (`Frost_Bone`, ~2–4k tris: lower jaw `blk`), `IceGlaze` (`Frost_IceGlaze`, ~3–5k tris: thin glaze shell offset ~0.3 studs off bone to prevent z-fighting).
   - **Helpers:** `lathe`, `tube`, `blk`, `bx`.
   - **Check shots:** `dragon_skull_eye`, `dragon_road_far`.

2. **`Frost_Dragon_RibArch_A`** — Bbox `40 x 58 x 14`
   - **Silhouette:** Complete single rib arch sweeping from an ice-anchored base up and over in a tapered curve with joint swelling near the root, tied near ice level by a short sternal bar. Arch pitch and cross-section flattening: `confirm on sheet`.
   - **Subs & budget:** `Bone` (`Frost_Bone`, ~4–6k tris), `IceGlaze` (`Frost_IceGlaze`, ~2–4k tris, ~0.3-stud offset shell).
   - **Helpers:** `tube`, `bx` (sternal bar).
   - **Check shots:** `dragon_rib_close`, `dragon_road_far`.

3. **`Frost_Dragon_RibArch_B`** — Bbox `34 x 46 x 14`
   - **Silhouette:** Fractured rib variant with the upper arch snapped away, leaving an angled jagged stub on a slightly narrower, differently pitched curve. Break height and taper profile: `confirm on sheet`. When placing along the spine, alternate A and B with spacing varied ~20% and heights varied — never uniform.
   - **Subs & budget:** `Bone` (`Frost_Bone`, ~3.5–5.5k tris), `IceGlaze` (`Frost_IceGlaze`, ~2–3.5k tris).
   - **Helpers:** `tube`, `blk` (fracture stub), `bx`.
   - **Check shots:** `dragon_rib_close`, `dragon_road_far`.

4. **`Frost_Dragon_SpineTail`** — Bbox `230 x 14 x 40`
   - **Silhouette:** Long, low serpentine vertebral column partially buried along the lake ice, rising cleanly toward a curving whip tail at the rear. Individual vertebrae read as short varied-radius frustums crowned with rear-swept cone spinous processes, transitioning into a continuous tapering tail tube (`confirm on sheet` for undulation and tail curl).
   - **Subs & budget:** `Vertebrae` (`Frost_Bone`, ~8–11k tris), `Tail` (`Frost_Bone`, ~4–6k tris), `IceGlaze` (`Frost_IceGlaze`, ~6–9k tris). Keep every sub strictly under 12k tris.
   - **Helpers:** `cyl`, `tube`.
   - **Check shots:** `dragon_skull_eye` (midground spine check), `dragon_road_far`.

### 3B. Ruined Observatory (`tools/blender/overworld/frostmere_observatory.py`)

5. **`Frost_Dome_Broken`** — Bbox `46 x 30 x 46`
   - **Silhouette:** Ruined hemispherical stone shell wrapped in 12–16 bronze meridian ribs resting atop the Rotunda, with a collapsed sector exposing jagged masonry edges, bent or missing ribs, wind-packed snow caps, and irregular icicle clusters beneath the breach. Breach facing, oculus ring, and rib finial detail: `confirm on sheet`. Form the breach by deleting a sector of faces in bmesh, never by stacking boxes.
   - **Subs & budget:** `Ribs` (`Frost_Bronze`, ~6–9k tris), `Shell` (`Frost_Stone`, ~5–8k tris), `Snow` (`Frost_Snow`, ~2–3k tris), `Icicles` (`Frost_IceGlaze`, ~2–4k tris).
   - **Helpers:** `tube`, `lathe` (plus bmesh sector face deletion), `blob`, `cyl`.
   - **Check shots:** `obs_dome_courtyard`, `obs_far_silhouette`.

6. **`Frost_Rotunda`** — Bbox `66 x 16 x 66`
   - **Silhouette:** Circular stepped stone drum comprising three broad concentric tiers leading up to a thick inner cella ring wall, softened by drifted snow piled onto the top step ledge. Moulding steps and entrance openings: `confirm on sheet`.
   - **Subs & budget:** `Stone` (`Frost_Stone`, ~8–11k tris), `Snow` (`Frost_Snow`, ~2–4k tris).
   - **Helpers:** `blk`, `lathe`, `bx`.
   - **Check shots:** `obs_dome_courtyard`, `obs_far_silhouette`.

7. **`Frost_ArmillarySphere`** — Bbox `34 x 44 x 34`
   - **Silhouette:** Courtyard focal sculpture of three or four tilted, intersecting bronze rings with subtly tapering profiles encircling a tilted central axis rod, mounted on a stepped plinth of three tapered stone blocks. Ring count, tilt angles, and degree-band relief: `confirm on sheet`.
   - **Subs & budget:** `Plinth` (`Frost_Stone`, ~2–4k tris), `Rings` (`Frost_Bronze`, ~6–9k tris), `Axis` (`Frost_Bronze`, ~1–2k tris).
   - **Helpers:** `tube` (closed loop), `cyl`, `blk`.
   - **Check shots:** `obs_armillary_close`, `obs_far_silhouette`.

8. **`Frost_ArchModule`** — Bbox `24 x 26 x 6`
   - **Silhouette:** Single colonnade bay joining two chamfered stone piers with a clean half-round soffit arch, accented by a bronze keystone trim and snow drift along the upper entablature. Semicircular vs slightly pointed profile and impost moulding: `confirm on sheet`.
   - **Subs & budget:** `Stone` (`Frost_Stone`, ~4–6k tris), `BronzeTrim` (`Frost_Bronze`, ~0.5–1.5k tris), `Snow` (`Frost_Snow`, ~1–2k tris).
   - **Helpers:** `bx`, `tube`, `blob`.
   - **Check shots:** `obs_dome_courtyard`, `obs_far_silhouette`.

9. **`Frost_ArchFragment`** — Bbox `18 x 12 x 6`
   - **Silhouette:** Toppled half-arch broken into jagged courtyard rubble, with displaced masonry edges, scattered stone chunks at the base, and snow collected in recessed pockets. Fracture angle and rubble spread: `confirm on sheet`.
   - **Subs & budget:** `Stone` (`Frost_Stone`, ~3–5k tris), `Snow` (`Frost_Snow`, ~1–2k tris).
   - **Helpers:** `blk` (with `disp` and `jag`), `rock`, `blob`.
   - **Check shots:** `obs_dome_courtyard`, `obs_far_silhouette`.

10. **`Frost_Column`** — Bbox `4.5 x 24 x 4.5`
    - **Silhouette:** Fluted stone shaft (`seg=16` with subtle radial flute variation) framed by chamfered base and capital blocks, topped with a compact snow cap. Capital moulding and flute depth: `confirm on sheet`.
    - **Subs & budget:** `Stone` (`Frost_Stone`, ~2–3.5k tris), `Snow` (`Frost_Snow`, ~0.5–1k tris).
    - **Helpers:** `cyl`, `bx`, `blob`.
    - **Check shots:** `obs_dome_courtyard`, `obs_far_silhouette`.

11. **`Frost_StairModule`** — Bbox `20 x 7 x 14`
    - **Silhouette:** Three-run stone stair flight with treads ~4.5 studs deep and risers ~2.3 studs high, showing chipped front nosings and snow tucked into side corners. Presence of flanking cheek walls: `confirm on sheet`.
    - **Subs & budget:** `Stone` (`Frost_Stone`, ~2.5–4k tris), `Snow` (`Frost_Snow`, ~0.5–1.5k tris).
    - **Helpers:** `blk`, `blob`.
    - **Check shots:** `obs_dome_courtyard`, `obs_far_silhouette`.

12. **`Frost_Balustrade`** — Bbox `14 x 5 x 1.6`
    - **Silhouette:** Low stone parapet run built from a continuous bottom plinth and chamfered top rail enclosing cylindrical balusters placed at subtly varied spacing. End-post blocks, baluster profile taper, and any missing-baluster ruin gaps: `confirm on sheet`.
    - **Subs & budget:** `Stone` (`Frost_Stone`, ~2–3.5k tris).
    - **Helpers:** `bx`, `cyl`.
    - **Check shots:** `obs_dome_courtyard`, `obs_far_silhouette`.

13. **`Frost_BannerPole`** — Bbox `8 x 28 x 2`
    - **Silhouette:** Tall dark iron pole with crossbar and frozen, wind-torn cloth banner hanging asymmetrically off the shaft. Banner colour, sigil, and tear silhouette: `confirm on sheet`.
    - **Subs & budget:** `Iron` (`Frost_Iron`, ~1–2k tris), `Cloth` (`Frost_Cloth`, double-sided, ~1–2k tris).
    - **Helpers:** `cyl`, `loft_beam` (or warped `bx`).
    - **Check shots:** `obs_dome_courtyard`, `obs_far_silhouette`.

## 4. Material and Texture Plan

All maps are **2048x2048**. Enforce world-stud UVs (`bx` default) on architecture and **arc-length UVs** on long tubes (spine, ribs, bronze rings). Avoid uniform tiling, speckle noise, and equal-spaced stripes.

| Material | Albedo | Roughness | Metal | Bump / Notes |
|---|---|---|---|---|
| `Frost_Bone` | Ivory-grey with fine dark crack network | ~0.70 | 0.0 | Fine longitudinal bone grain and crack bump |
| `Frost_IceGlaze` | Deep blue-cyan with directional frost streaks (no speckle) | ~0.12 | 0.0 | Subtle directional streak bump; **no transparency** (Roblox lacks refraction — fake depth via albedo + specular only) |
| `Frost_Bronze` | Dark weathered bronze with verdigris pooled in crevices/edges (not banded) | ~0.45 | 1.0 | Fine pitted cast-metal micro-bump |
| `Frost_Stone` | Weathered dark slate grey with height-based snow-cap mask | ~0.85 | 0.0 | Hewn slate grain and chipped-edge bump |
| `Frost_Snow` | Cold white with faint blue shadow tint | ~0.80 | 0.0 | Soft wind-drift bump; subtle spec break-up for glitter, no harsh speckle |
| `Frost_Iron` | Dark cold-forged iron with frost rim | ~0.55 | 0.9 | Light hammer-scale bump (`Frost_BannerPole`) |
| `Frost_Cloth` | Tattered frozen banner fabric (`confirm on sheet` for hue/sigil) | ~0.90 | 0.0 | Coarse weave bump, double-sided (`mk(..., double=True)`) |

## 5. Anti-Slop Pitfalls (Specific to These Pieces)

Apply Craftsmanship Standard C-1 to C-5 against these failure modes:

- **Uniform stripes:** evenly spaced dragon ribs, identical arch bays, or banded bronze verdigris. Vary rib spacing ~20%, alternate `RibArch_A`/`B` with varied heights, and restrict verdigris to crevices/edges.
- **Speckle noise:** high-frequency salt-and-pepper noise on `Frost_IceGlaze` or `Frost_Snow`. Use directional frost streaks on ice and broad drift transitions on snow.
- **Stretched UVs:** default parametric UVs on long sweeps. Compute arc-length UVs for `Frost_Dragon_SpineTail`, both `RibArch` variants, and dome/armillary tubes.
- **Sausage limbs:** constant-radius tubes. Give every bone tube taper, joint swelling, and anatomical ridges; give `Frost_Dragon_Skull` a clear brow ridge, jaw line, and horn taper.
- **Stacked boxes:** approximating curved forms with rectilinear blocks. `Frost_Dome_Broken` and `Frost_Rotunda` must read as true curves (`lathe` + bmesh face deletion for the dome breach).
- **Identical icicles:** repeated cones of equal length. Randomise icicle lengths, root radii, and cluster spacing.
- **Mesh budget violations:** never run Decimate; keep every sub-mesh strictly under 18k tris (target under 12k).

## 6. Render Shots to Check

Save all renders to `outputs/claude-open-world-2026-11-14/captures/kit/frostmere/` using `setup_render()` and `shoot(sc, cam, eye, target, lens, path)`. Include `make_figure()` (5.5-stud figure) in every eye-height shot and compare a contact sheet side by side with `frostmere_1_sheet.webp`. Coordinates below are in local kit/assembly space (Z up, front `-Y`):

| Shot File | Eye `(x, y, z)` | Target `(x, y, z)` | Lens | Purpose |
|---|---|---|---|---|
| `dragon_skull_eye.png` | `(38, -58, 5.5)` | `(0, 0, 12)` | 35 mm | Dragon skull from lake shore at eye height with 5.5-stud figure; check brow, jaw, ice glaze offset |
| `dragon_road_far.png` | `(210, -210, 45)` | `(-80, 20, 14)` | 50 mm | Full dragon assembly (~300 studs, road distance); check arching silhouette and varied A/B rib rhythm |
| `dragon_rib_close.png` | `(32, -40, 6.0)` | `(0, 0, 24)` | 35 mm | Close rib arch A + fractured B with figure; check bone taper, arc-length UVs, ice shell separation |
| `obs_dome_courtyard.png` | `(28, -52, 5.5)` | `(0, 0, 22)` | 32 mm | Observatory dome, rotunda, arches, fragments, columns, stairs, balustrade, banner pole at eye height + figure |
| `obs_far_silhouette.png` | `(120, -220, 40)` | `(0, 0, 24)` | 50 mm | Full observatory (~250 studs, White Pass climb view); check broken dome breach and skyline read |
| `obs_armillary_close.png` | `(24, -34, 8.0)` | `(0, 0, 22)` | 45 mm | Armillary sphere close-up with figure at plinth foot; check ring taper, tilts, bronze verdigris |

## 7. Placement Plan (Reference Only — Do Not Edit Luau Here)

**Verified world coordinates (`src/shared/Overworld.luau`, `src/shared/BiomeDressing.luau`):**

- Snowfields region box: `X -5600..-1600`, `Z -9200..-4200`.
- `TerrainDef.FrozenLake`: `X -4400`, `Z -5800`, `R 300`; centre equals node `S4_LakeMargin`.
- Nodes: `S1_HeadwaterGorge (-2800, -5100)`, `Altar_SnowRefuge (-3400, -6400)`, `S3_Watchpost (-3500, -7300)`, `S5_WhitePass (-5500, -6800)`.
- Edges: Refuge–WhitePass (main), S4–S1 (shortcut ice path, `IceMarker` / `Snow_Ice_Marker`), S1–Refuge (main), Refuge–S4 (optional).
- Vesperhold sits at `(-2800, 650, -6400)` — keep both landmarks clear of it.
- **Unverified flag:** Frozen Waterfall Shrine location was not found in the tables read; confirm it is not placed at `S1_HeadwaterGorge` before finalising coordinates.

**Proposed Ice Dragon site:**

- Skull on NE lake shore at ~`(-4190, -5610)`; tail running SW under the ice to ~`(-4640, -6000)`; spine ~230 studs; origin at lake centre at ice surface level.
- Clears the S4–S1 ice shortcut by ~90 studs at the skull while aiming the skull toward the gorge approach. Align yaw along the tail-to-skull vector (~NE).
- No large level pad required; optional small `Pad.Dragon` (`R 40`) under the skull root. Sample terrain/ice Y via `Overworld.heightAt` in Studio before fixing Y.

**Proposed Ruined Observatory site:**

- Centre at ~`(-4950, -7300)` inside the Snowfields box: ~600 studs south of the Refuge–WhitePass road (road near `Z -6700` at `X -4950`), ~1450 studs west of WatchBeacon `(-3500, -7300)` so watchpost ruins stay clear, and readable as a skyline landmark from the White Pass climb.
- Entrance faces the road (toward smaller Z; verify facing vector toward `Z -6700` in Studio).
- Level pad `R 70`, `Blend 60`, covering rotunda, courtyard, and armillary plinth.

**Future Luau entries to add after export (describe only):**

- `Overworld.TerrainDef.Pad`: add `Observatory` (`R 70`, `Blend 60`) and optional `Dragon` (`R 40`), plus a pads insertion block following the `ColossalSword` pattern.
- `Overworld.Landmarks`: add `landmark("FrostmereObservatory", "Snowfields", <node>, x, y, z, height, silhouette)` with boxes for dome and rotunda (following `WatchBeacon`).
- `Overworld.POIs`: add `poi("ObservatoryRuin", "Ruin", "Snowfields", ...)` and `poi("IceDragon", "Lake", ...)` if map icons are wanted.
- `BiomeDressing.luau`: append `FROSTMERE_KIT` rows (name, shape code, bbox, sub-mesh tri list), add a `snowHeroes()` block with `at()` using `Landmark` and `Sink` derived from each piece's `family_frostmere.json` `Foot` offset, add a `place()` helper following `ColossalSword`, and optional `Slots` entries.

## 8. Acceptance Criteria

- Every sub-mesh across all 13 pieces is strictly under 18k tris (target under 12k) with zero decimation.
- All 13 pieces exported to `assets/source/overworld/frostmere/` alongside `family_frostmere.json`.
- Each exported piece bounding box is within 10% of its target dimensions in Section 3.
- All texture maps are 2048x2048 with verified world-stud or arc-length UVs and no speckle or banding artefacts.
- All 6 named renders in Section 6 are saved under `outputs/claude-open-world-2026-11-14/captures/kit/frostmere/` and reviewed against `frostmere_1_sheet.webp`.
- One summary line per piece (tris per sub, bbox, pass/notes) is logged in a Frostmere worker note under `outputs/claude-open-world-2026-11-14/workers/`.

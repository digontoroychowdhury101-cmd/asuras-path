# Colossal Sword v2, Saltreach (backlog item 7)

Date: 30 Nov 2026. Script: `tools/blender/overworld/saltreach_sword.py` (rewritten in place; v1 source is in git history, the commit before this change). Nothing was uploaded, committed, pushed or opened in Roblox Studio. No assets/ or workers/ file was written by this pass.

## Result

Three pieces replace the v1 sword family. The v1 hard two-tier platform is gone and is replaced by a sand-drift skirt. A night edge light and a six-marker approach are added. Blade, guard, grip and pommel are unchanged.

## Sub-meshes, tri counts, bounds

Tri counts are from the exported GLBs (triangulated). Bounds are Blender axes (Z up). Blender X is Roblox X, and Blender -Y is Roblox +Z (the saltreach axis mapping; not yet checked in Studio).

| Piece | Sub-mesh | Material | Tris |
| --- | --- | --- | --- |
| Saltreach_Colossal_Sword | Saltreach_Colossal_Sword__Blade | Salt_Iron | 8,000 |
| | __Hilt | Salt_Iron | 1,880 |
| | __Wraps | Salt_Rope | 5,258 |
| | __Crust | Salt_Crust | 2,240 |
| | __Sword_EdgeGlow | Sword_EdgeGlow (set to Neon) | 1,928 |
| | piece total | | 19,306 |
| Saltreach_Sword_Skirt | Saltreach_Sword_Skirt__Sand_Apron | Salt_Sand | 2,016 |
| | __Apron_Stones | Salt_Stone | 2,816 |
| | piece total | | 4,832 |
| Saltreach_Sword_Approach | Saltreach_Sword_Approach__Stelae | Salt_Stone | 2,592 |

Every sub-mesh is under 18,000 tris (largest: Blade, 8,000). Nothing was decimated.

Bounds (Blender min / max, studs):

- Saltreach_Colossal_Sword: min (-11.20, -2.46, -8.10), max (17.02, 13.76, 60.48). Size 28.2 x 16.2 x 68.6. The blade root is buried 8 studs below the origin. Width and height match the v1 world bbox (28 x 68).
- Saltreach_Sword_Skirt: min (-45.84, -48.09, -0.69), max (48.88, 48.19, 5.20). Size 94.7 x 96.3 x 5.9. The apron itself has minimum z exactly 0 at the rim. The -0.69 is the buried stone. Rim radius runs about 42 to 52 studs.
- Saltreach_Sword_Approach: min (-9.38, -286.34, -2.42), max (10.22, -60.39, 4.34). Size 19.6 x 226.0 x 6.8.

## Approach marker offsets

Offsets are local to the sword origin: the rim level on the sword's centre line. The Roblox column uses the saltreach mapping (Roblox Z = -Blender Y) and assumes the sword is placed with yaw 0. Every marker's base sits at local height 0, and the stelae are already half buried in the GLB, so Claude only needs to match terrain height at each spot.

| # | Kind | Blender (x, y) | Roblox offset (X, Y, Z) |
| --- | --- | --- | --- |
| 1 | broken upright, leaning 9 deg toward the road | (-9, -62) | (-9, 0, 62) |
| 2 | fallen, lying along the road | (8, -106) | (8, 0, 106) |
| 3 | broken upright | (-8, -150) | (-8, 0, 150) |
| 4 | fallen | (9, -194) | (9, 0, 194) |
| 5 | broken upright | (-9, -238) | (-9, 0, 238) |
| 6 | fallen | (8, -282) | (8, 0, 282) |

The line runs 220 studs from the first marker to the last, and about 235 from the rim. Markers alternate sides of the road, so the centre about 8 studs either side is clear. Each marker has a random scale of 0.9 to 1.12, baked in. They are baked into one `Stelae` sub-mesh, so the piece is placed once at the sword's pivot.

## What changed and why

1. Pad blend (replaces the hard plinth). The v1 two-tier platform is removed. The new skirt is a polar heightfield: a low heap of about 4 studs at the blade, a gentle apron that falls with (1 - t)^2 from radius 20 to an irregular rim (42 to 52 studs), and 14 wind-aligned drift ridges. Everything is zero at the rim, so there is no step where terrain meets it. Sixteen broken stone blocks are 55 percent buried, a third of them tipped. The apron uses a new Salt_Sand material (warm, with wind ripples), so it reads as sand rather than the pale salt crust of v1.
2. Approach. Six half-buried stelae along -Y, alternating broken uprights and fallen ones. The outline is a sword shape with a snapped tip. They are the only new props in this pass.
3. Night edge light. `Sword_EdgeGlow` is a steady emissive sub-mesh: a 0.44-stud bead on each cutting edge and a 0.18-stud line in each fuller, sampled every third ring. It follows the nicked edge profile because it reuses the blade's own edge numbers. The material is pale cold blue-white (0.78, 0.90, 1.0) at emission strength 2. It is not animated. Set it to Neon in Roblox.
4. Sword silhouette. Blade, guard, grip, pommel and the wheel emblems are unchanged. The one change is the salt collar, which moved from the old platform top to the new heap (z 2.9 to 3.5 instead of -0.6 to 0.4), so it still sits where the blade leaves the ground. The reason is the platform removal, not a flaw in the blade.
5. Textures. Every map is 2048 px (house rule). The shared library builds its salt maps at 512 and 256, so the five materials used here (Salt_Stone, Salt_Crust, Salt_Iron, Salt_Rope, Salt_Sand) are rebuilt at 2048 in this file, with the library's seeds and layout. The glow material has no texture.

## Renders

Saved to `outputs/claude-open-world-2026-11-14/kit/saltreach/`:

- `sword_v2_hero.png`: portrait 720 x 1280, lens 28 mm, camera at 5.2 studs (1.7 m eye height on a 5.5-stud avatar) and 60 studs from the blade. A 5.5-stud reference figure stands 28 studs away.
- `sword_v2_night.png`: 1280 x 720, lens 35 mm, dark blue sky and a 0.25 cool sun, camera 116 studs away.
- `sword_v2_distance.png`: 1280 x 720, lens 35 mm, day, camera 300 studs away, looking down the approach.
- `sword_v2_night_300.png` (extra): as the distance view, at night. This is the test for "reads at 300 studs at night".

Numeric check of the night renders (sampled every second pixel). The night views have a dark ground (mean luminance about 40), with no clipped white pixels. About 150 to 300 samples are bluish and mid-bright, which is where the bead falls on the sword. At 300 studs the bead is about 2 pixels wide. The glow is present but faint, and the brightest pixels are neutral sun highlights, not the bead. I did not open the images, so these numbers are the only check on them.

## Not verified

- I did not look at the renders. Composition, framing, the look of the skirt and the glow's visual weight are unchecked. Please look at them before they are used.
- Roblox import: GLB scale, axis mapping (Blender -Y to Roblox +Z), SurfaceAppearance, and the Neon setting on `Sword_EdgeGlow` are not checked in Studio.
- Terrain fit: the rim is at z=0 on flat ground. Saltreach terrain varies, so the placed skirt will need sinking or shaping into the ground.
- Night bloom: Roblox lighting bloom is not simulated. Eevee has no bloom, and the emission strength (2.0) was chosen by judgement, not tested against Roblox's bloom.
- The stone height at the blade (about 4 studs) is a formula estimate, not a measurement.
- Exporter warning: "More than one shader node tex image used for a texture" appears 3 times per export. It comes from the shared `material()` helper. I did not investigate it, and it may affect which map Roblox reads.
- Not touched: `src/shared/BiomeDressing.luau` still references `Salt_Sword_Platform` and `Salt_Colossal_Sword` for the landmark. That needs a swap to the new pieces. The old `Colossal_Sword__*` entries in `assets/SALTREACH_KIT_UPLOADED.json` are not changed. The v2 names are new.
- Not included: the Stone Hand move, and the v1 pillar shrines.

## Blockers and notes for Claude

- Texture size: the 2048 maps make the GLBs large (Colossal Sword 45 MB, Skirt 39 MB, Approach 19 MB). The shared upload manifest assumed a 1024 px cap, and Roblox may downscale or reject 2048 maps. Decide on the cap before upload. I followed the 2048 rule.
- Pivot: origin is the rim level at the sword centre line (z=0), not the old platform top (z 4.5). Placement heights have changed.
- Lock: `work/vesperhold-claude/heavy.lock` was created before each Blender run and deleted after. Two runs; the final one is the 2048 build.

## Files

- Script: `C:\Users\disha\AsurasPath\tools\blender\overworld\saltreach_sword.py`
- GLBs: `C:\Users\disha\AsurasPath\work\vesperhold-claude\saltreach-sword-v2\Saltreach_Colossal_Sword.glb`, `...\Saltreach_Sword_Skirt.glb`, `...\Saltreach_Sword_Approach.glb`
- Blend and maps: `C:\Users\disha\AsurasPath\work\vesperhold-claude\saltreach-sword-v2\saltreach_sword_v2.blend`, `...\maps\`
- Renders: `C:\Users\disha\AsurasPath\outputs\claude-open-world-2026-11-14\kit\saltreach\sword_v2_hero.png`, `sword_v2_night.png`, `sword_v2_distance.png`, `sword_v2_night_300.png`

FILES_MODIFIED: `C:\Users\disha\AsurasPath\tools\blender\overworld\saltreach_sword.py`, `C:\Users\disha\AsurasPath\outputs\claude-open-world-2026-11-14\kit\saltreach\sword_v2_hero.png`, `...\sword_v2_night.png`, `...\sword_v2_distance.png`, `...\sword_v2_night_300.png`, `C:\Users\disha\AsurasPath\outputs\claude-open-world-2026-11-14\workers\colossal-sword-v2.md`. Generated, not committed: the GLBs and blend under `work/vesperhold-claude/saltreach-sword-v2/` (the `work/` tree is outside the repo's tracked set).

VERIFICATION: Blender 5.3 headless run, exit 0, twice (second run is the final 2048 build). All three pieces exported. Each sub-mesh under 18,000 tris (max 8,000). Each map 2048 x 2048 (5 of 5 checked from PNG headers). Apron minimum z = 0 at the rim (from GLB accessor bounds). Approach runs to glTF +Z. Four renders written. Night renders checked numerically only (pixel sampling). `heavy.lock` created and removed. Not verified: images viewed by eye, Roblox import (see Not verified).

BLOCKERS: No blocker in this pass. Open decisions for Claude: (1) 2048 maps versus the likely Roblox 1024 texture cap, which drives GLB size (up to 45 MB); (2) wire the new pieces into `BiomeDressing.luau` (out of this lane); (3) terrain fit for the rim at z=0; (4) Neon and bloom check in Studio.

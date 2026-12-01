# Colossal Sword v2, Saltreach (backlog item 7)

Date: 30 Nov 2026. Script: `tools/blender/overworld/saltreach_sword.py` (rewritten in place; v1 source is in git history, the commit before this change). Nothing was uploaded, committed, pushed or opened in Roblox Studio. No assets/ or workers/ file was written by this pass.

## Result

Three pieces replace the v1 sword family. The v1 hard two-tier platform is gone and is replaced by a sand-drift skirt. A night edge light and a six-marker approach are added. Blade, guard, grip and pommel are unchanged.

## Sub-meshes, tri counts, bounds

Tri counts are from the exported GLBs (triangulated). Bounds are Blender axes (Z up). The GLB carries Blender -Y as +Z; the Roblox import then turns the model half round, which `BiomeDressing.ImportYaw` undoes at build (see Integration).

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
- Roblox import (Edit-mode readback, win-132): the authored front lands on the model's local -Z, so ImportYaw adds 180 at build. The inlay arrives as grey Plastic with no SurfaceAppearance, and the server sets its look (Integration, Night). The Play look at day and dusk is still to check.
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

## Revision 2 (30 Nov 2026, backlog 7 review pass)

Generator: `tools/blender/overworld/saltreach_sword.py` (rewritten in place). Renders overwritten in `kit/saltreach/`. GLBs in `work/vesperhold-claude/saltreach-sword-v2/`. Nothing uploaded, committed, pushed or opened in Studio. Approach offsets are unchanged from v2, so placement does not change.

### Changes against the critique

1. **Sword_EdgeGlow is now an inlay, not a bead.** Each cutting edge has a shallow channel (about 0.33 stud wide, 0.045 deep) cut into the blade, on both faces, in four broken runs per edge. Runs start at t = 0.36 (the lower third is skipped) and are cut round every nick on their own side. The inlay is a 0.17 radius bead centred 0.07 under the channel floor, so it stands about 0.05 proud. A short rune line (rail plus four ticks) sits in each fuller near the guard. Sub-mesh: 1,004 tris. Material: dull oxidised silver in the GLB (base 0.62 grey, metallic 0.55, roughness 0.55, emission 0). The night render sets emission to 2.0 and the day renders set it to 0. There is no flicker and no animation.
2. **Approach markers are four profiles, not blocks.** Sword with a snapped tip and quillons, tablet with a chipped top shoulder, broken stump with a jagged top, and a pointed pilgrim stele. The six are sword, tablet, stump, pilgrim, sword, tablet. Each has jittered outline edges, a carved or cracked line on the road-facing face, and a salt-crust sub-mesh (`Stelae_Crust`, Salt_Crust, five lumps each) at the sand line. Leans are +9, +19, -6, +24, -13 and +17 degrees (positive leans toward the road, checked numerically). Burial is 0.4 to 1.8 studs. Sub-meshes: Stelae 4,288 tris, Stelae_Crust 2,400 tris.
3. **Skirt rim is lobed.** `rim_r` now sums a noise wobble and three lobes (wavelengths 4, 7 and 11 in angle). The rim runs 40 to 53 studs out, at z = 0 along its length. 14 partly buried stones sit 1 to 5.5 studs beyond the rim. The apron has 2,016 tris and Apron_Stones has 5,280.
4. **Size.** Every map is still 2048 px. The GLBs now embed JPEG q90, which is the house colour standard (`export_image_format="JPEG"`, `export_jpeg_quality=90`). Sizes: Colossal Sword 5.24 MB (was 45), Skirt 4.07 MB (was 39), Approach 4.16 MB (was 19). The loose PNG maps in `maps/` are unchanged. Roughness and metal are JPEG inside the GLB, which is a known loss.

### Tri counts and bounds

| Sub-mesh | Tris |
| --- | --- |
| Colossal_Sword: Blade | 13,200 |
| Colossal_Sword: Hilt / Wraps / Crust | 1,880 / 5,258 / 2,240 |
| Colossal_Sword: Sword_EdgeGlow | 1,004 |
| Skirt: Sand_Apron / Apron_Stones | 2,016 / 5,280 |
| Approach: Stelae / Stelae_Crust | 4,288 / 2,400 |

Every sub-mesh is under 18,000 tris. Nothing was decimated. Blender bounds: skirt x -47.95 to 51.73, y -50.68 to 54.19, z -1.08 to 5.10 (the -1.08 is a buried stone; the rim is z = 0). Approach y -282.75 to -60.63, z -3.70 to 3.32.

### Renders (rendered headlessly, then measured in pure Python)

Files: `sword_v2_hero.png` (720x1280, day), `sword_v2_night.png` (1280x720, night, emission on), `sword_v2_distance.png` (300 studs, day), `sword_v2_night_300.png` (300 studs, night), `sword_v2_stelae.png` (three markers k=0 to 2 at eye height, day).

**I did not look at the images.** This session has no tool that opens or displays PNGs, so every visual judgement here is still open. Numbers only:

| File | Mean luminance | Share with luminance above 170 | Cool mid-bright pixels |
| --- | --- | --- | --- |
| hero (day) | 155 | 76% | 0 |
| distance (day) | 173 | 98% | 0 |
| stelae (day) | 172 | 96% | 0 |
| night | 38.5 | 0.04% | 0 |
| night_300 | 40.8 | 0.01% | 0 |

Two things need a person to look:
- The day renders are very bright (the distance and stelae shots are mostly above luminance 170). The lighting in `light(False)` is unchanged from v2, so this probably matches the old renders. I have not checked that. It may be overexposure, which would hide the skirt and the stelae.
- The night renders show no cool bright pixels, so at 116 and 300 studs the channel inlay is not measurably visible. Night glow may need a closer shot, a wider inlay, or a higher emission strength.

### Not verified

- Visual look of any render (see above).
- Roblox import: GLB scale, JPEG roughness and metal, Neon on `Sword_EdgeGlow` at night, bloom.
- Terrain fit for the lobed rim and the beyond-rim stones.
- The `BiomeDressing.luau` swap to the new pieces (still out of lane).
- The Blender exporter warning about several texture nodes per texture is not investigated.

### Files

- Script: `C:\Users\disha\AsurasPath\tools\blender\overworld\saltreach_sword.py`
- GLBs: `C:\Users\disha\AsurasPath\work\vesperhold-claude\saltreach-sword-v2\Saltreach_Colossal_Sword.glb`, `...\Saltreach_Sword_Skirt.glb`, `...\Saltreach_Sword_Approach.glb`
- Renders: `C:\Users\disha\AsurasPath\outputs\claude-open-world-2026-11-14\kit\saltreach\sword_v2_{hero,night,distance,night_300,stelae}.png`
- Run log: `C:\Users\disha\AppData\Local\Temp\claude\e54ce3b7c0163f24\80606d87-79c4-466d-ab3a-d9d08d42618a\scratchpad\sword_v2_rev2.log`

## Revision 3

The six stelae use `Salt_Stele`, a procedural sandstone material with continuous grain, wind-scour streaks and sparse hairline cracks. The texture follows the chipped outlines and puts the salt deposits at the sand line after each stone is tilted and buried. The four profiles, leans, burial depths and positions match Revision 2. The approach render looks down the road from 5.5 studs above the sand. It shows the nearest broken sword stele, the pilgrim stele and the stump, with the Colossal Sword beyond them. The preview ground carries the skirt's sand texture at the same scale.

Day previews use AgX at −1.35 EV. The hero shot uses a low sun across the rusted blade and a dimmer reflected sky on the silver. The edge inlays are flat, 0.22-stud-wide silver strips set into the existing channels. Their exported base color is (0.30, 0.32, 0.33), metallic is 0.96 and roughness is 0.56. The hero camera moved to the other side of the approach, and its scale figure stands on the skirt. Night previews use steady blue emission at strength 0.75, with bloom disabled. The new night close-up is 30 studs horizontally from the sword pivot. The GLB exports at zero emission and contains no animation.

The sword GLB contains 13,200 triangles in Blade, 1,880 in Hilt, 5,258 in Wraps, 2,240 in Crust and 864 in Sword_EdgeGlow. The skirt contains 2,016 in Sand_Apron and 5,280 in Apron_Stones. The approach contains 4,288 in Stelae and 2,400 in Stelae_Crust. All nine sub-meshes are under 18,000 triangles without decimation. Vertex positions match Revision 2 outside the inlay. All 21 embedded maps measure 2048 × 2048 pixels. The three GLBs retain their names and origins. The generator packs maps into the GLBs and writes the six PNG previews.

Mean luminance uses Rec. 709 luma weights on every pixel of each 8-bit PNG. In daylight, `sword_v2_hero.png` measured 107.86, `sword_v2_distance.png` measured 107.65 and `sword_v2_stelae.png` measured 101.89. The hero had 0.083% of pixels above 170. The other two daylight renders had zero. Two sampled silver strips measured about 27 to 29 at their centers, below a blade highlight measured at 55.

At night, `sword_v2_night.png` measured 38.57, `sword_v2_night_300.png` measured 35.78 and `sword_v2_night_close.png` measured 30.32. The respective renders had 386, 87 and 2,371 cool inlay pixels above luma 95, using blue minus red of at least 35 and green minus red of at least 20. The night close-up shows the steady light confined to the strips.

Blender 5.3 completed the build under the shared lock. All six renders were opened and reviewed. The GLB checks verified sub-mesh names, triangle counts, embedded image dimensions and the exported inlay material. The full local verifier passed all 14 stages. Studio import, multiplayer and device profiling remain unverified.

## Integration in Roblox (win-132, Claude)

Revision 3 is uploaded and placed in `src/shared/BiomeDressing.luau` (AridBasin heroes). It replaces the v1 blade and platform rows.

- **Site.** The sword and skirt stay on the existing pad, `Overworld.TerrainDef.Pad.Sword`: D 380 on `B4_SaltPan>B5_Canyon`, Off 82, R 50, Blend 55. The pad blend is unchanged.
  - Both pieces are placed at the sword pivot, at rim level. Each frame's foot is the pivot's `centre_x`, `min_y`, `centre_z`, with Sink = −(ly + min_y), so the rim (z = 0) meets the pad.
  - The frame's local +Z faces the road. The Roblox import lands the authored front (Blender -Y, GLB +Z) on the model's local -Z, so `ImportYaw` (180, in `BiomeDressing` and `SliceDressing`) turns each piece half round at build, so the carved front faces the road too. The six steles are on the same list.
- **Platform.** The skirt replaces v1's two-tier platform; its half-sunk stones are what is left of that platform.
- **Shrines.** The four v1 pillar shrines stay, because spec §3 asks for shrines at the sword. They stand on stone-free sand 0.3 into the skirt. Revision 2 dropped them, so the creator may still want them removed.
- **Approach.** The 222-stud approach was modelled for flat ground along local +Z (62 to 282 studs). On this pad, local +Z points at the road, and the road climbs about 0.19 beyond the turn-off, so a straight piece would float at one end and be buried at the other.
  - Re-siting the sword about 300 studs back on a spur was tested and rejected. The probe walked every Arid Basin road, at either side and at three angles. The best 300-stud strip still needed 8 to 13 studs of cut and fill. Several candidate sites also fell within 300 studs of the Stone Hand, the Canyon Tomb or Qasr Melh.
  - Decision: split the approach into six one-stele pieces (`Saltreach_Sword_Stele_1`..`6`, made by `work/win-132/split_approach.py`). Every triangle was kept: 4,288 in Stelae and 2,400 in Stelae_Crust.
  - Each stele stands on its own ground along the road before the turn-off, 12 studs off alternating shoulders, at the modelled 44-stud spacing. Each faces back down the road and is sunk by its footprint's fall, so no edge floats.
- **Night.** The import drops the inlay's silver factors (Studio readback: grey Plastic, no SurfaceAppearance), so the server sets its day look to dull silver Metal rgb(148, 153, 156). It also tags `Sword_EdgeGlow` with `AsuraNightNeon` (in `SliceDressingService.Template`), storing that day look. The client switch in `OverworldAmbience` turns it once at dusk, when the lantern level rises above 0.35, to steady Neon rgb(92, 150, 230). That switch is not committed yet: `OverworldAmbience.luau` is in another session's batch, so at 41fc556 the inlay stays Metal at night (Play, 2 December). It switches back once at dawn, when the level falls below 0.25. It never pulses or flickers, and `tools/test_overworld_ambience.luau` checks the hysteresis.
- **Asset ids.**
  - `Saltreach_Colossal_Sword` 138773038682686
  - `Saltreach_Sword_Skirt` 87276685332822
  - stele 1 to 6: 123759861268809, 72715695306416, 89827040016083, 87754924742265, 134901331927803, 94390872608387
  - `Saltreach_Sword_Approach` (92266654202759) stays in the registry, unplaced. So do the v1 `Salt_Colossal_Sword` and `Salt_Sword_Platform` uploads.
- **Checks.** `test_biome_dressing` passed (20,034; 20,158 after the ImportYaw and precinct changes).
- **Play check (2 December 2026, Development v185, the clean 41fc556 export).**
  - Noon, single client: the sword at (-9220, 153.2, -3278), 28 × 69 × 16, the skirt and stele 2 at (-9277, 112.6, -3191) stand built from their meshes. The blade faces the road. Steles 1 and 3 to 6 had not streamed in when checked. The capture reads well, with the shrine pavilions and Qasr Melh behind.
  - Dusk, single client (19:30 to 20:00): the inlay stayed Metal at lantern level 1.00, because the client switch is not committed. A dark round shape on the horizon behind the sword at night is not explained yet.
  - Two players: the second client fetched the sword's five meshes and the skirt's two.
  - Not win-132: the rust-red posts by the sword are `PanPost_002` and `PanPost_003`, plain Parts in the Arid Basin cells.

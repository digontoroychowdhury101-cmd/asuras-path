# Tooling research: UI and title scene

Date: 3 December 2026. Read-only research. Licences were checked on the GitHub API (SPDX field), the Poly Haven licence page, the Poly Haven API listing, the Cinzel OFL.txt, and the Quaternius, Kenney and ambientCG pages. Stars and push dates are as of today.

## Use these skills (in order)

Title scene art (the cards, mountains and sky):
1. `antislop` (project, `.agents/skills/antislop/`, MIT). Read `antislop/SKILL.md` first, then `antislop-ui` for any ScreenGui work and `antislop-layoutmobile` for phone layouts. Creator rule: apply it while building, without asking.
2. `blender-director` (user skills). Always first for Blender work. It routes the rest.
3. `vegetation-artist`. Pampas plumes as alpha cards: crossed 2 to 3 quad strips per clump, a plume atlas, and a LOD ladder. This is the main fix for the "hundreds of Parts" grass.
4. `environment-artist`. The ridgeline layers and the torii and pagoda silhouettes, as a few large MeshParts instead of many WedgeParts.
5. `texture-workflow` and `materials`. The alpha-card atlas (2048), a baked ambient-occlusion gradient at the stalk base, and rock maps for the peaks.
6. `lookdev` and `lighting`. Check the dusk look in Blender (sun angle, warm rim, haze) before porting values to Roblox Lighting.
7. `uv-workflow`, `asset-optimization`, `lod-pipeline`, `export-pipeline`. Last, in that order: texel density, then the sub-mesh budget (under 18k tris), then a 2-step LOD for far clumps, then FBX/GLB export for Studio import.
8. `vfx-fx` is for design reference only (drifting seed fluff, ash). Build the actual effects with ParticleEmitters.

Roblox-side work:
1. `ro-engineer:ro-engineer` (plugin v1.0.2 or newer) for any Luau change, as the project rules require.
2. `roblox-skills:roblox-world-building`. Lighting (LightingStyle, Atmosphere, ColorCorrection, Bloom, DepthOfField, SunRays), SurfaceAppearance and AlphaMode on MeshParts, EditableMesh/EditableImage, particles.
3. `roblox-skills:roblox-ui`. StyleSheets with tokens, RichText, `FontFace`, UIGradient/UIStroke/CanvasGroup, safe areas, gamepad navigation, tweens. Use it for the lacquer/bronze/gilt token set (see Efficiency).
4. `roblox-skills:roblox-performance`. Run before and after each scene change (MicroProfiler, Scene Analysis, streaming).
5. `roblox-skills:roblox-studio-mcp`. Screenshots, `execute_luau`, `upload_image`, and Play checks. Use it to capture before/after frames.
6. `roblox-skills:roblox-characters-animation` is only for TweenService details. Skip it for the title, which has no characters.

## Repos and assets to bring in

| Name | URL | Licence verified | What it gives us | How to integrate | Risk |
|---|---|---|---|---|---|
| WindShake (boatbomber) | https://github.com/boatbomber/WindShake | MIT (SPDX, GitHub API); 89 stars; pushed 2026-07-12 | Cheap, culled wind sway for BaseParts, with render distance and refresh-rate caps; can follow `Workspace.GlobalWind` | Vendor `init.luau` under `src/client/Vendor/` with its LICENSE. Tag the grass cards, `AddObjectShake`. Only worth it if you replace the hand-rolled sway (`SWAY_BUDGET = 900`) | Default render distance is 150 studs. The title camera sees further, so raise it. It moves parts by CFrame, so it is not free for 900 parts. Measure first |
| Spr | https://github.com/fraktality/spr | MIT; 151 stars; pushed 2024-07-31 | Critically damped springs for UI | Already vendored (`src/client/Vendor/Spr.luau`). Use it for menu hover, panel slide, bar chip trail. No new dependency | None. Stable and tiny |
| Trove | already vendored | (licence file present in `src/client/Vendor/`) | Cleanup of connections/instances | Keep for title teardown | None |
| Flipper | https://github.com/Reselim/Flipper | MIT; 144 stars; last push 2021-11-25 | Spring/linear motors with a Roact bridge | Skip: Spr already covers it | Stale |
| Fusion | https://github.com/dphfox/Fusion | MIT; 831 stars; pushed 2026-02-02 | Declarative reactive UI | Only if you rewrite screens. `HudKit`/`HudForge` already work | Adoption cost far above the visual gain |
| Vide | https://github.com/centau/vide | MIT; 372 stars; pushed 2026-10-26 | Small, fast reactive UI | Same as Fusion. Better pick if a framework is ever wanted | Same |
| react-luau | https://github.com/Roblox/react-luau | MIT; 593 stars; pushed 2026-10-30 | Roblox's maintained React port (Roact is archived) | Same as above | Heavy; needs Wally/Rojo package setup |
| RbxCameraShaker | https://github.com/Sleitnick/RbxCameraShaker | MIT; 131 stars; pushed 2023-07-06 | Camera shake presets (for menu stingers, boss intro) | Optional. A 40-line spring shake in `TitleMotion` does the same | Unmaintained but tiny |
| Poly Haven: Qwantani Dusk 1/2 (Pure Sky), Kiara 9 Dusk, Evening Road 01 (Pure Sky), Belfast Sunset (Pure Sky) | https://polyhaven.com/hdris (IDs: `qwantani_dusk_1_puresky`, `qwantani_dusk_2_puresky`, `kiara_9_dusk`, `evening_road_01_puresky`, `belfast_sunset_puresky`) | CC0 (https://polyhaven.com/license; IDs confirmed in the Poly Haven API) | Alternates to the current Qwantani Sunset sky: cooler, moodier dusk for A/B | Run `tools/hdri_to_roblox_sky.py`, upload six faces, compare in Studio. Pure Sky variants have no ground clutter, which suits a diorama | Faces are 1024 px: the sky looks soft on 4K monitors. Test 2048 faces |
| Poly Haven: Grass Medium 02 (model), Grass Bermuda 01 | https://polyhaven.com/a/grass_medium_02 | CC0 | Photoscanned tuft as shape and colour reference | Do not import (about 1M tris). Bake its albedo/opacity into the plume atlas in Blender, or just use it as reference | Wrong species: no pampas plume. Atlas must be hand-painted or procedural |
| Poly Haven rock/cliff textures (`cliff_side`, `aerial_rocks_02`, `rock_face_03`) | https://polyhaven.com/textures | CC0; `rock_face_03` already credited in `assets/CREDITS.md` | PBR rock for the ridge layers | 2048 maps on the peak MeshParts via SurfaceAppearance; far peaks can be a single flat albedo with fog | Tiling shows on big faces; break with vertex colour |
| ambientCG | https://ambientcg.com | CC0 1.0 (docs.ambientcg.com) | Grass, moss, dirt, leaf textures (Leaf Set 024 already credited) | Same pipeline as above | None |
| Quaternius packs | https://quaternius.com | CC0 per the site (check each pack's page before download) | Stylized nature meshes for silhouette reference | Reference only. Our look is painterly-real, not low-poly | Style clash |
| Kenney | https://kenney.nl | CC0 (site support page) | UI sound and icon packs | Optional for menu sounds | Low-poly style; use for audio only |
| Cinzel (Google Fonts) | https://github.com/google/fonts/tree/main/ofl/cinzel | SIL OFL 1.1, "Copyright 2020 The Cinzel Project Authors", no Reserved Font Name (OFL.txt) | Chiselled Roman capitals for the game title and boss names | See "Fonts" below. Credit in `assets/CREDITS.md` and keep OFL.txt | Roblox custom-font upload is not confirmed. Use image-baked text if it fails |

### Fonts

- Roblox's own docs do not describe uploading TTF/OTF for native text. The Font enum page lists only the built-in set, and the third-party guides that claim an upload flow are unreliable. Treat custom fonts as unproven. One 10-minute test in Studio (import a TTF in the Asset Manager, then try `Font.fromId`) settles it.
- Built-in fonts that suit the brief: `Garamond` (current, keep), `Bodoni` (high-contrast title), `Antique`, `Fondamento` (calligraphic, for lore), `GrenzeGotisch` (too gothic for lacquer and bronze; avoid), `Merriweather` (readable serif for descriptions), `Fantasy` (avoid, looks cheap).
- Fallback if upload fails: render the fixed strings ("ASURA'S PATH", boss names, the six screen titles) in Cinzel at 2x as transparent PNGs, upload with `upload_image`, and show them in ImageLabels. Fixed English strings only; keep live text in Garamond/Gotham.

## Do not use

- Any Creator Store grass, foliage, mountain or UI kit. Project rule: no Creator Store models.
- The 68-star "Roblox UI kit" repos with blank licences that GitHub search surfaced (`roblox-react-ui-kit`, `lumen-facet-ui`, `Axiom-UI-Forge`, `ui-bear-library` and similar). No licence, near-identical star counts, pushed in the last hours: looks like spam. Rejected as unclear.
- Meshy and other paid generators (project rule). Blender's `generate_3d` MCP tool may cost credits; do not use it.
- `Roact` (Apache-2.0 but archived 2023-12), `Flipper` (stale since 2021), `Knit` (archived).
- `WindUI`, `Iris`: executor/debug-menu UI kits, wrong aesthetic.
- Any "NC" or "ND" asset, any model with no explicit licence on its own page.
- Raw photoscan models (Poly Haven Grass Medium 02 at about 1M tris) in the title scene.
- Roblox Terrain for the mountains: Opportunistic stream-out strips far Terrain on the client, as already found. Keep MeshParts.

## Efficiency changes

1. **Pampas grass as cards.** In Blender, build 3 plume variants in one 2048 atlas (albedo, alpha, optional normal). Each clump is 2 to 3 crossed, slightly bent quad strips with 4 to 6 segments, which is under 400 tris. Make 3 to 5 clump meshes per sub-mesh, well under 18k tris. Import as MeshParts, set `SurfaceAppearance.AlphaMode = Transparency`, and let Roblox instance the identical meshes (many identical meshes are cheap; many unique ones are not). The result: perhaps 120 to 250 MeshParts that look far denser than 900 Parts, with less sway CPU.
2. **Mountains as 3 to 4 layered ridge meshes** (near, mid, far) with distinct fog tints, not stacked WedgeParts. Atmosphere haze does the depth work: lighter and bluer with each layer. Vertex-colour the faces to fake aerial perspective, and bake AO.
3. **Upload pipeline.** Use `upload_image` (Studio MCP) for atlases and sky faces, the Studio 3D Importer for meshes, and record every ID in `assets/*_UPLOADED.json` as you already do. Keep the 2048 maps and never decimate.
4. **Sky.** Keep the Qwantani Sunset as the baseline. Try 2048 faces (still cheap, since the sky is 6 textures) before changing anything else. Check the six seams in Studio.
5. **Lighting and grading in a table.** Put every Lighting/Atmosphere/ColorCorrection/Bloom/DoF/SunRays value in one `TITLE_LOOK` table in `TitleScene.luau` (already partly done via `LIGHTING_TARGET`). Tune with `execute_luau` in Play, screenshot with `screen_capture`, and write the winning values back. Suggested start: LightingStyle `Realistic`, Atmosphere Density about 0.3 with a warm Haze, a ColorCorrection with slight desaturation and a lift toward ember in the shadows, Bloom at low intensity with a high threshold so only the sun and lanterns glow, DoF with a far focus so only the distant ridges soften.
6. **UI tokens.** Use native `StyleSheet` with the DESIGN.md colours (lacquer, bronze, gilt, cinnabar) as tokens, then one gradient/stroke recipe per panel type. This is less code than a framework and keeps `HudKit`. Springs through the vendored `Spr`.
7. **Budgets for the title scene** (proposed; verify with Scene Analysis): under 400 draw-relevant instances at rest, under 3 ms CPU per frame in the MicroProfiler on a mid laptop, under 250 MB texture memory for the whole title, particles under 600 live, one shadow-casting light, and shadows off on grass cards (`CastShadow = false`). Hold 60 fps on desktop and 30 fps minimum on a phone, with a lite preset (fewer clumps, no DoF) chosen by `EffectsPreference`.
8. **Test loop.** Add a Lune assertion for instance counts and clump counts in `tools/test_title_scene.luau`, so a regression to hundreds of Parts fails verify.
9. **EditableMesh/EditableImage:** not worth it here. Pre-baked MeshParts load faster and need no API permission. Reserve EditableImage for a runtime vignette or noise only if a static image cannot do the job.

## Top five, in priority order

1. Replace part-based pampas with alpha-card MeshPart clumps, built with `vegetation-artist` and `texture-workflow` (largest visual and performance gain).
2. Rebuild the mountains as 3 to 4 layered, fog-tinted ridge MeshParts with Poly Haven rock textures (CC0).
3. Run the Studio test to settle custom-font upload. If it works, use Cinzel (OFL) for titles. If not, bake fixed title strings to PNG and keep Garamond for live text.
4. A/B two more CC0 Poly Haven dusk skies at 2048 px (`qwantani_dusk_2_puresky`, `kiara_9_dusk`) and put the whole look in one `TITLE_LOOK` table tuned through Studio MCP screenshots.
5. Standardise on StyleSheet tokens plus the vendored `Spr` for UI motion. Skip Fusion/Vide/react-luau. Add WindShake only if profiling shows the hand-rolled sway is the cost.

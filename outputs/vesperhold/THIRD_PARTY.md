# Vesperhold third-party sources

## Tooling: blender-skills (not redistributed)
- Repo: https://github.com/kevinbadi/blender-skills, pinned commit **b2f0f816d320b56ae86d52597a35284e0e6cc929**,
  cloned at `work/third_party/blender-skills` (gitignored), installed as user skills in `~/.claude/skills/` (16 skills).
- **No licence file in the repo.** Used locally as a tool only; none of its files are committed to this repository.
- Used: `polyhaven-texture-apply` (search + download + apply, 8 textures), `polyhaven-material-swap` (stone candidate
  renders, `outputs/vesperhold/polyhaven-swap/`). Not used: `image-to-3d`, `multi-image-to-3d` (Meshy; creator: "No Meshy,
  free parts only"; no credits spent).
- Transport (2026-11-19, lead): the skills speak the ahujasid blender-mcp socket protocol (`{"type","params"}` JSON on
  127.0.0.1:9876). This Mac's addon `~/Library/Application Support/Blender/5.2/scripts/addons/blender_mcp.py` is
  "MCP for Blender" v1.8 by Siddharth Ahuja (same lineage). Blender 5.2.2 was started in GUI mode with the addon server on
  9876 and `scene.blendermcp_use_polyhaven = True` (the server does not run under `-b`). Evidence: the skill's
  `download_polyhaven_asset` and `set_texture` calls succeeded for all 8 textures. One mismatch: the skill's `--search`
  sends `categories`, the v1.8 addon expects `category`/`query` ("unexpected keyword argument 'categories'"); searches were
  sent with `query` over the same socket instead. Models: the addon only offers `.blend` for Poly Haven models.

## CC0 assets from Poly Haven (https://polyhaven.com, licence CC0 1.0, no attribution required)
Downloaded 2026-11-19 at 2k (2048 x 2048 JPEG maps; models 2k .blend re-exported to GLB) into
`assets/source/vesperhold/polyhaven/` (gitignored; preserved on the asset snapshot branch). Re-fetch: same IDs at 2k.

| Asset ID | Type | Used as | Maps | Authors (Poly Haven) |
|---|---|---|---|---|
| castle_wall_slates | texture | Vesp_Soot (main black ashlar) | Diffuse, nor_gl, Rough, Displacement | Poly Haven |
| medieval_blocks_03 | texture | Vesp_Charcoal (tracery, pinnacles, dressings) | Diffuse, nor_gl, Rough, Displacement | Poly Haven |
| rock_04 | texture | Vesp_Weathered (statues, figures) | Diffuse, nor_gl, Rough, Displacement | Poly Haven |
| roof_slates_02 | texture | Vesp_Slate (roofs, spire cladding) | Diffuse, nor_gl, Rough, Displacement | Poly Haven |
| metal_plate_02 | texture | Vesp_Iron | Diffuse, nor_gl, Rough, Metal, Displacement | Poly Haven |
| bark_willow_02 | texture | Vesp_DeadBark (withered trees) | Diffuse, nor_gl, Rough, Displacement | Poly Haven |
| snow_02 | texture | Vesp_Frost (ledge frost) | Diffuse, nor_gl, Rough, Displacement | Poly Haven |
| dark_rock | texture | Vesp_Rock (crags, plinth rock, rubble) | Diffuse, nor_gl, Rough, Displacement | Poly Haven |
| distressed_painted_planks | texture | Bellwood temple red lacquer timber (re-tinted; fetched 2026-11-22 via api.polyhaven.com) | Diffuse, nor_gl, Rough | Rob Tuytel |
| ceramic_roof_01 | texture | Bellwood temple roof tiles (darkened, desaturated; fetched 2026-11-22) | Diffuse, nor_gl, Rough | Rob Tuytel |
| gothic_statue | model, 27,739 tris | candidate niche/graveyard statue | 2k | Benny Weimer |
| dead_tree_trunk | model, 101,802 tris | fallen log source | 2k | Rob Tuytel |
| dead_tree_trunk_02 | model, 83,128 tris | fallen log source | 2k | Jenelle van Heerden, Rico Cilliers |
| tree_stump_01 | model, 41,046 tris | stump source | 2k | Rob Tuytel |

Tone mapping to the castle palette: `tools/blender/vesperhold/vesp_polyhaven.py` (desaturate, value targets from mac-40,
grime runs, matte roughness lift). Set `VESP_PROCEDURAL=1` to fall back to the old procedural maps.

Amberfall's Broken Ravine Bridge (`tools/blender/landmarks/amberfall_broken_bridge.py`, win-114) bakes from the same CC0 sets above, re-tinted
in `vesp_bake.Look`: medieval_blocks_03 (pale gold stone), roof_slates_02 (pagoda tiles), distressed_painted_planks (vermilion lacquer, eaves,
banners) and metal_plate_02 (rusted chains, tarnished gilt).

Saltreach's Buried Salt Palace (`tools/blender/landmarks/saltreach_salt_palace.py`, win-116) bakes from the same CC0 sets: medieval_blocks_03
(bleached limestone walls and carving), metal_plate_02 (dome gilt, finials, bosses) and snow_02 (salt crust on ledges and the dome break).

## ElevenLabs generated SFX

26 sound effects (Vesperhold, Bellwood basin / Sunken Temple, Frostmere, Amberfall, Saltreach, Ashen Stair) were generated on 2026-11-22 with ElevenLabs text-to-sound (`eleven_text_to_sound_v3`) under the creator's ElevenLabs account (tier reported by account usage: `starter`). They are original generations made for this project, not third-party assets. Prompts, durations and loop flags are in `assets/source/audio/SFX_LEDGER.json`; files live in `assets/source/audio/{vesperhold,bellwood,regions}/`. Licence/commercial-use terms are those of the account's ElevenLabs plan; they have not been independently verified here, so check the plan terms before shipping.

21 slam takes for the ColossalHammer (seven layers, three takes each) were generated on 2026-12-08 with ElevenLabs text-to-sound (`eleven_text_to_sound_v3`) under the creator's ElevenLabs account (Starter plan). They are original generations made for this project, not third-party assets; the mixed gate-proof track also uses the CC0 `impact_big.wav` (FFeller, via the Godot demo projects). Prompts, generation ids and hashes are in `outputs/research/sfx-auditions-2026-12/vfx/colossal_hammer/PROVENANCE.json`. Licence and commercial-use terms are those of the account's ElevenLabs plan.

141 audition takes for the VFX audio batch 4C (the slam layers, weapon swings, hits, movement, guards and element accents) were generated on 2026-12-08 and 09 with ElevenLabs text-to-sound (`eleven_text_to_sound_v3`) under the creator's ElevenLabs account (Starter plan). They are original generations made for this project, not third-party assets. Prompts, generation ids and hashes are in `outputs/research/sfx-auditions-2026-12/vfx/batch4c/PROVENANCE.json`. Licence and commercial-use terms are those of the account's ElevenLabs plan.

11 boss music pieces (seven themes and four phase-2 variants, one take each) were generated on 2026-12-09 with ElevenLabs Music v2.5 (`eleven_music_v2_5`, instrumental) under the creator's ElevenLabs account (Starter plan). They are original generations made for this project, not third-party assets. Prompts, generation ids, hashes and loop points are in `outputs/research/sfx-auditions-2026-12/music/PROVENANCE.json`. Licence and commercial-use terms are those of the account's ElevenLabs plan.

48 stinger takes (22 musical stingers, two takes each, and two takes each of risers for the two ultimates) were generated on 2026-12-09 with ElevenLabs text-to-sound (`eleven_text_to_sound_v3`) under the creator's ElevenLabs account (Starter plan). They are original generations made for this project, not third-party assets. Prompts, generation ids, hashes and leads are in `outputs/research/sfx-auditions-2026-12/stingers/PROVENANCE.json`. Licence and commercial-use terms are those of the account's ElevenLabs plan.

## Guardian lion sculpt base — 22 November 2026 (shipped with the Bellwood replacement)
- **Lion Statue - optimized** by nebulousflynn1 (Thomas Flynn), Zenodo: https://zenodo.org/records/10324226, licence **CC0-1.0**. File `lion_scan.glb` (MD5 77f9da14228246a2758105c2368be79f, matches the Zenodo-listed checksum). Used for both Bellwood guardians. The face, mane and existing carving remain intact. Added a Bellwood wheel detail to the shield, separate granite plinths, and varied moss and wear.
- **Löwe** by www.noe-3d.at (original scan on Sketchfab): https://sketchfab.com/3d-models/lowe-4522a4cdc1c14190bf1a8811fa27da32, licence **CC0 Public Domain** (Sketchfab API license slug `cc0`). Used for both Bellwood guardians. The face, mane and existing carving remain intact. Added a Bellwood wheel detail to the shield, separate granite plinths, and varied moss and wear.
- **Skull - Realistic** by Paul Kotelevets and Tonatiuh de San Julián, Blender Studio Human Base Meshes bundle v1.2.0: https://download.blender.org/demo/asset-bundles/human-base-meshes/human-base-meshes-bundle-v1.2.0.zip (SHA-256 b7421350cbad8425dd1ba93c4248867a1c236cc8a3a3dc140d4c2a03144c4bad), licence **CC0-1.0**, read from the asset's own metadata in the bundle and matching the Wikimedia Commons record. Used for the Frostmere ossuary skulls. Its multires detail is baked onto our retopologised game meshes; three upper and two lower teeth removed; the aged bone colour is our own.
- **Universal Animation Library 1 and 2** by Quaternius, https://quaternius.itch.io/universal-animation-library and https://quaternius.itch.io/universal-animation-library-2, licence **CC0 1.0** (each zip's License.txt). These are motion reference only (5 Dec 2026), studied for joint timing and ranges in our own clips. Nothing from the packs ships.

## Storm Crown gate carving sources — 8 December 2026 (CC-BY-4.0, bake sources only)
- **DRAGON RELIEF** by DTA DESIGN STUDIO, https://sketchfab.com/3d-models/dragon-relief-0b245d69ab0c4824b3f8e21b775940b1, licence **CC-BY-4.0** (read in the Sketchfab download dialog and in the zip's license.txt). glTF zip SHA-256 6d6b88670bb0fd6121f135d1325e304468ff17cede2ba65781002e9cf90dd6c0. Bake source for the keystone dragon head. The detail is re-carved and baked onto our own gate meshes; the source mesh is never shipped or decimated. This work is based on "DRAGON RELIEF" (https://sketchfab.com/3d-models/dragon-relief-0b245d69ab0c4824b3f8e21b775940b1) by DTA DESIGN STUDIO, licensed under CC-BY-4.0 (http://creativecommons.org/licenses/by/4.0/).
- **Dragon Relief** by nguyengiss, https://sketchfab.com/3d-models/dragon-relief-c147a73460024617b50ae006824ad67e, licence **CC-BY-4.0** (read in the Sketchfab download dialog and in the zip's license.txt). glTF zip SHA-256 b547ebde948f41cce7f73a546fb5662d2525386c9ba9f92e6f2e2b4422dd8bd6. Bake source for the coiled serpents on the pier panels. The detail is re-carved and baked onto our own gate meshes; the source mesh is never shipped or decimated. This work is based on "Dragon Relief" (https://sketchfab.com/3d-models/dragon-relief-c147a73460024617b50ae006824ad67e) by nguyengiss, licensed under CC-BY-4.0 (http://creativecommons.org/licenses/by/4.0/).
- **Winged protective spirit, Nimrud** by danielpett, https://sketchfab.com/3d-models/winged-protective-spirit-nimrud-a900f8d652ab45798c3343fbce17c1a0, licence **CC-BY-4.0** (read in the Sketchfab download dialog and in the zip's license.txt). glTF zip SHA-256 f5e19f084f7b98d85966722a07f055b7f506220c0312010dff8e1dde38036430. Bake source for feather surface detail on the lintel wings. The detail is re-carved and baked onto our own gate meshes; the source mesh is never shipped or decimated. This work is based on "Winged protective spirit, Nimrud" (https://sketchfab.com/3d-models/winged-protective-spirit-nimrud-a900f8d652ab45798c3343fbce17c1a0) by danielpett, licensed under CC-BY-4.0 (http://creativecommons.org/licenses/by/4.0/).
- **Farvahar Highpoly - Persepolis Carvings** by Shahriar Shahrabi, https://sketchfab.com/3d-models/farvahar-highpoly-persepolis-carvings-b417ce96209d48ca9ce65d512f6e2d0e, licence **CC-BY-4.0** (read in the Sketchfab download dialog and in the zip's license.txt). glTF zip SHA-256 36a9aa47e3987d080ea7465167a40ceb7584ac3ef45c56725f8f4347022d1c5d. Bake source for the spread-wing layout on the lintel (wings only; the figure and disc are not used). The detail is re-carved and baked onto our own gate meshes; the source mesh is never shipped or decimated. This work is based on "Farvahar Highpoly - Persepolis Carvings" (https://sketchfab.com/3d-models/farvahar-highpoly-persepolis-carvings-b417ce96209d48ca9ce65d512f6e2d0e) by Shahriar Shahrabi, licensed under CC-BY-4.0 (http://creativecommons.org/licenses/by/4.0/).

## Start forest look sources — 12 December 2026 (CC0 1.0, creator's download yes 12 Dec)
Five CC0 assets for the start forest (Bellwood) look: bark and moss detail baked into the new Ancient Giant trees, leaf-litter ground, fern and mossy-rock references. Each sits in its own folder under `assets/source/overworld/forest_look/cc0/`. Licence read on each asset's own page (agy, then the orchestrator, 12 Dec). CC0 needs no credit; recorded under the same habit.
- **bark_brown_02** by Rob Tuytel, Poly Haven, https://polyhaven.com/a/bark_brown_02, licence **CC0**. 2K JPG maps (diffuse, GL normal, roughness), Poly Haven md5 checked.
- **fern_02** by Rob Tuytel (scan) and Rico Cilliers (model), Poly Haven, https://polyhaven.com/a/fern_02, licence **CC0**. glTF with 2K maps, md5 checked.
- **rock_moss_set_01** by Kless Gyzen, Poly Haven, https://polyhaven.com/a/rock_moss_set_01, licence **CC0**. glTF with 2K maps, md5 checked.
- **Moss002** by ambientCG (Lennart Demes), https://ambientcg.com/view?id=Moss002, licence **CC0**. Moss002_2K-JPG.zip, 39,615,085 bytes.
- **Ground023** by ambientCG (Lennart Demes), https://ambientcg.com/view?id=Ground023, licence **CC0**. Ground023_2K-JPG.zip, 35,005,586 bytes.

# 02 World look: creator reference videos, 10 Dec 2026

Watcher: Opus. Owners: `landmark-biome-loop` and `canon-world` (world art, lighting, atmosphere).
Frames, sheets, bursts, audio and spectrograms: `C:/Users/disha/Downloads/asura-creator-videos/02_world_look/`.
Linked from `docs/reference/creator-videos-2026-12-10/INDEX.md`.

| Video | Creator's note | Probe | What it is | Topic |
|---|---|---|---|---|
| `v26044gc0000dbt2nrnog65n918q52bg.mov` | "this video is about how i want our world to look like in terms of visuals and aesthetics" | 30.33 s, 30 fps, 910 frames, 480x854 portrait, AAC 44.1 kHz stereo | A TikTok repost of one static Roblox Studio viewport: a stylised anime meadow under a painted sky | **World look (this group)** |
| `v26044gc0000dc537nnog65q9uhahdf0.mov` | none | 19.76 s, 30 fps, 592 frames, 480x854, AAC 44.1 kHz stereo | A TikTok VFX performance tip, "optimization pt. 7": EmitCount, Lifetime, and Emit() instead of Clone() | **Not world look.** Belongs with VFX / performance (combat VFX owner). Summarised here so it is not lost; hand it to the VFX group. |

Sheets (all tiles stamped with time and source frame number):
- Video 1: `..._dbt2..._sheet_01` to `_08` (whole video at 4 fps), `_sheet_09`, `_sheet_10` (viewport crop at 1 fps, enlarged 1.6x), `_sheet_11`, `_sheet_12` (30 fps burst of the sky and rock, 10.000 to 11.033 s), `_viewport_t10s_x3.png` (one frame at 3x), `_spectrogram.png`.
- Video 2: `..._dc53..._sheet_01` to `_05` (whole video at 4 fps), `_sheet_06`, `_sheet_07` (30 fps burst of one hit, 3.000 to 4.033 s), `_spectrogram.png`.

## 1. What each video shows

### Video 1: the meadow ("how I want our world to look")
- **0.00 to 26.30 s:** a 480x854 portrait frame. Black bars top and bottom. The caption, white, two lines, centred at y 190 to 260, reads exactly: "Menu place that i build / for my upcoming game". Below it sits a Windows screen capture of Roblox Studio in Play (Studio tool bar at y 295, Windows taskbar at y 545). The game viewport fills x 0 to 480, y 318 to 545, so about 227 px tall: the world occupies only 27% of the video's height. A TikTok watermark reads "TikTok @xenc3nt". A German Windows toast, "Die Aufnahme wurde begonnen" ("recording has started"), shows top right from 0 to about 6 s.
- **The camera does not move.** One locked, low, slightly upward shot for 26 s (sheets 09 and 10: the rock silhouette lies in the same pixels at 1 s and 26 s). Mean frame-to-frame luma change: sky 1.2, rock 1.7, near grass 4.5 (0 to 255 scale). Only ambient motion is present:
  - grass blades sway (the largest motion, all foreground);
  - two thin cyan wind ribbons arc vertically through the sky above the rock (sheet 11, x about 0.52 of width); they slide and fade over about 1 s;
  - a four-point white star glint twinkles in the sky left of centre at 10.400 to 10.500 s (src 312 to 315, 4 frames), another at 16 s and 26 s;
  - small white motes drift over the rock;
  - the clouds hold still at this time scale.
- **26.30 to 30.33 s:** the TikTok end card ("TikTok", "@xenc3nt").
- **Audio:** licensed music (dense full band to 15.4 kHz, a percussive beat, about 2 hits per second) from 1.2 to 22.7 s, then silence, then the TikTok outro sting at 26.3 to 27.4 s. There is no game sound and no speech; the music is the poster's and is not reference for us. A transcript was attempted with the video-analyzer `get_transcript`. It failed with "No speech-to-text backend available" (no Whisper), so speech was ruled out from the spectrogram (no formant bands) and the captions.

**The composition (viewport fractions, measured on the 3x frame):**

| Layer | Screen share | Notes |
|---|---|---|
| Sky (painted, saturated) | top 0 to 0.40 of height on the left, 0 to 0.15 over the rock | Cumulus towers left of centre, lit white and shaded cyan; a dark blue tree canopy hangs into the top-left corner (frame device) |
| Hero rock mass | x 0.36 to 1.00, y 0.13 to 0.65 | One huge layered rock outcrop, flat-topped strata, broken into blocky slabs, a dark chain running from it into the sky (left of the top) |
| Mid ground | y 0.45 to 0.65 | A small sword-in-stone or banner prop at x 0.30, small rocks, a single yellow flower, distant low blue rock at the far left |
| Grass carpet | y 0.62 to 1.00 (bottom 38%) | Unbroken: no soil shows anywhere. A boulder at x 0.40 to 0.57 gives the foreground a resting point |

Horizon line at 0.62 of the height, a low camera (eye about 1 to 2 studs above the grass tips) and a slight upward tilt. That makes the rock read as monumental against the sky.

### Video 2: "your VFX might be lagging your game" (not world look)
On-screen text, exact and in order:
- 0.0 to 2.6 s, white caption over a creator's face cam: "your VFX might be lagging your game". Top panel: a violet burst on a grey plain, with the counter "particles: 220", 130, 268, 124, 289, 330, 265, 361, 234, 335, 254 (it peaks near 360).
- 2.75 s on, a list header: "how i fixed it:", then "1. lower EmitCount"; bottom caption "more particles = more to draw every frame", then "220 → 96 particles per hit".
- 5.75 s: "2. shorter Lifetime"; caption "they die faster = fewer on screen", then "peak: ~360 → ~130 particles".
- 8.75 s: "3. don't Clone() it every hit"; caption "clones never go away: +14 instances every hit". A second counter, "vfx instances:", climbs 14, 28, 42, 56, 70, 84, 98, 112.
- 12.75 s: caption "keep 1 and call :Emit() → stays at 14"; the counter holds at 14.
- 14.25 to 15.6 s: "optimization pt. 7 · follow for pt. 8". 15.8 s on: TikTok end card "@zohabdev".

The 30 fps burst (sheet 06) shows one hit. Frame 93 is a soft violet bloom ball (core #FFE9FF, body #9472BE to #9B6EC1). Frames 96 to 100 burst into crystal shards plus dark ink-like smoke slashes and a ring. By frame 105, 0.4 s later, it has decayed to sparse shards. A horizontal lens-flare streak stays on throughout. The counter updates about every 3 frames. Audio: a rising noise sweep from 0 to 2.6 s, whoosh risers at about 5.5, 8.4 and 12.5 s, and a music bed. No speech was confirmed; the face cam lips were not read.

## 2. The technique (video 1), so it can be rebuilt without the video

Hex values are sampled as 5x5 means over 22 frames (src 150 to 780). **The recording chain (screen capture to TikTok re-encode) adds saturation and blue.** Treat the hues and value relationships as the target, and pull chroma down about 15 to 20% before using a hex in Roblox.

| Element | Sampled hex | Read |
|---|---|---|
| Sky zenith | #0A76F7 | Deep saturated cobalt |
| Sky low, behind the rock | #8DD4F7 | Pale cyan; the sky gets lighter and greener toward the horizon |
| Sky left horizon | #3F6AF7 | Blue band under the clouds |
| Cloud lit face | #A2F1FA to near white | Clouds are white with cyan shade, never grey |
| Cloud core shade | #C3E7F9 | Shade is lighter than the sky behind it: high fill |
| Tree canopy (frame) | #2C65E1 | Foliage in shadow goes **blue**, not dark green |
| Rock lit face | #767FD9 | Lavender-periwinkle stone |
| Rock shade face | #909EF3 | Shade is about as bright as the lit face, only cooler: very soft, low-contrast shadow |
| Rock crevice | #3641BD | The only deep darks are thin crevice lines, saturated indigo, never black |
| Distant rock (left) | #91C7E6 | Aerial perspective pushes distance to pale sky blue |
| Grass lit | #B4F695 | Yellow-lime tips |
| Grass body | #9AE16C | Mid green |
| Grass root shade | about #2E7A55 by eye (dark teal between blades) | Ambient occlusion at the roots, teal not brown |
| Foreground boulder | #D4D5F3 | Pale lilac stone in full light |
| Sky ribbon | #21CDF8 | Cyan emissive streak |

The rules the frame follows:
1. **Shadows are coloured light, not darkness.** The rock's faces differ mainly in hue, not value, so form comes from hue shift (warm-violet light, cool-blue shade). *Critic, 10 Dec:* as sampled, the two hexes are inverted: "lit" #767FD9 has Rec.601 luma 135 and "shade" #909EF3 has 164, so the "shade" sample is 22% brighter than the "lit" one. Either the labels are swapped or the samples are not a lit/shade pair on one form. Re-sample a matched pair on one slab before using these hexes; the 70% shade/lit rule in section 5 stands on its own. The only near-darks are thin crevices and blade roots. Mean frame luma is 162/255 and mean HSV saturation is 131/255 (critic re-check on `_viewport_t10s_x3.png`: luma 166, saturation 129, 0.6% of pixels under luma 40): a bright, high-key, saturated frame.
2. **The sun is high, from behind the camera and to the left.** Top planes and left faces of the rock catch the most light. Clock about 11 to 13. Contact shadows under the boulder are short and soft.
3. **Three value planes and a strong aerial perspective.** The near grass is brightest and most saturated. The mid rock is mid-value lavender. Far shapes dissolve into pale blue (#91C7E6). Haze is blue, never grey or teal-green.
4. **Dense grass.** The grass is a full carpet of long blades, each 1/10 to 1/15 of the frame height in the foreground. Blades go from dark teal root to lime tip; there is no bare soil. Motion is a gentle sway with small phase variation (luma change 4.5 per frame).
5. **Simplified materials.** The stone has broad flat planes with soft painted gradients, chunky bevelled slabs and no fine noise. Grass blades are smooth gradients. Roughness reads high, matte, with no specular glints except the sky ribbons.
6. **A painted cumulus sky** with towering clouds, a frame of dark blue canopy in the top-left corner, and a big monolith on the right third. That is a classic "hero vista" layout: the frame (canopy), the subject (rock), the rest point (boulder), the sky.
7. **Ambient life:** wind ribbons, star glints and motes. Small, sparse, slow: one event every 2 to 5 s.

## 3. How it adapts to our game

**What the creator is asking for, as we read it:** brighter, more saturated, high-key daylight; coloured (blue-violet) shadows instead of dark ones; lush unbroken grass; a heroic painted sky with big cumulus; strong blue aerial perspective; monumental rock forms. The video is an anime-styled (Genshin-like) place. **We keep** the colour logic, value structure, composition and grass density. **We change:** no copied sky textures, rock models, sword prop, chain or names. Our stone stays our own carved, aged kit (Bellwood, Vesperhold), and the sky is our own volumetric `Clouds` deck plus our own skybox. The look must still pass "stunning" and anti-slop: stylised through colour, timing and intensity, not toon ramps or outlines.

**Current state, from the code:**
- `src/shared/EnvironmentProfiles.luau` builds every biome with `profile(...)`: `ShadowSoftness = 0.24`, `Bloom {0.15, Threshold 2.2, Size 24}`, `ColorCorrection.Contrast 0.2`. Overworld saturation is mostly negative: Forest -0.05, BambooPass -0.26, Snowfields -0.2, MountainAscent -0.3, AridBasin -0.1, GoldenRavine 0.
- The overworld `air` table sets Atmosphere Density 0.04 to 0.055, Haze 0.4 to 0.5, Offset 0.35, and neutral blue-grey mist (Forest `0xB0BECC`, decay `0x5C6A7A`).
- Forest ambient is `rgb(78,92,70)` and outdoor `rgb(126,140,112)`: green-brown fill, which gives dark olive shade.
- `default.project.json`: Lighting Technology Future, LightingStyle Realistic, Terrain `Decoration = true`, `GrassLength = 0.4`.
- `src/shared/Overworld.luau` `GroundTints` are desaturated (LeafyGrass {176,182,150}, Grass {168,180,140}) over photo variants (`AsuraGrass`, `AsuraMeadow`). LANDMARK-BUILD-SPEC section 0 says to "desaturate, set value targets ... lift roughness to matte".
- The cloud deck: `deck` in EnvironmentProfiles (Forest cover 0.67, density 0.45) on one `Terrain.Clouds`, owned by `WeatherController.luau`. Wind: `FoliageWind.luau`. Ambient life: `OverworldAmbience.luau`.

The current overworld is a muted, realistic, photo-terrain look. The video is the opposite: high-key and saturated. This is a direction change, not a tweak (see section 6).

**The concrete changes, in daylight Clear weather, starting with Bellwood (Forest) and the menu or title vista:**

| Change | Where | Target (to tune in Studio; values are starting points, "to verify") | Done when |
|---|---|---|---|
| A. Coloured fill | `EnvironmentProfiles.luau` Forest (and the combat Forest) | Ambient about rgb(96,108,150), OutdoorAmbient about rgb(150,165,210) (blue-violet sky fill instead of olive), ColorShift_Top about rgb(255,244,226), EnvironmentDiffuseScale 0.8 to 1.0 | On the neutral grey test card in shade, rock shade reads blue-violet and its luminance is at least 70% of the lit face |
| B. Saturation and contrast | same, `CB_ColorCorrection` | Saturation +0.10 to +0.20 (from -0.05), Contrast 0.08 to 0.12 (from 0.2), Brightness 0 to +0.03 | A capture's mean HSV saturation is at least 95/255 on the meadow shot (video, chain-inflated: 131) and mean luma is 140 to 170 |
| C. Softer shadows, high sun | `Lighting` Forest profile | ClockTime 12.0 to 13.0 for the "hero" hours, ShadowSoftness 0.35 to 0.5 (from 0.24) | Contact shadows have no hard edge at 20 studs; the sun comes from camera-left on the menu shot |
| D. Blue aerial perspective | the `air` table, Forest | Density 0.08 to 0.12, Haze 0.8 to 1.2, Offset 0.25 to 0.3, Color about #A9CCF0, Decay about #6F8FD0 (blue, no grey, no teal) | Ridges 600 to 1500 studs out read pale blue (hue 205 to 220, saturation over 25%), silhouettes still separate |
| E. Heroic cloud deck | `deck.Forest` in EnvironmentProfiles; WeatherController | Clear Forest cover about 0.62 (broken towers, not a lid), density about 0.55, Color white. Add our own painted daytime skybox: a deep cobalt zenith and a pale cyan horizon, no cloud layer baked in so the volumetric deck shows | In a clear-sky capture the zenith samples near #2F7FE0 and the horizon near #A8D8F2 (after chain correction), with distinct cumulus masses |
| F. Unbroken grass | `default.project.json` Terrain `GrassLength` from 0.4 up to 0.8 to 1.0 (the maximum is to verify); `CampaignTerrain.luau` grass painting; the grass `Tints` / `GroundTints` | Grass tint about rgb(150,205,110) on true Grass; LeafyGrass kept for shaded groves. A blade-card dressing pass (BiomeDressing Forest `Grass` entries) at denser spacing where the camera rests | In a low (2 stud) camera at the menu spot, no soil shows in the bottom 35% of the frame |
| G. Lime-to-teal grass value ramp | the grass blade meshes or SurfaceAppearance we author in Blender (procedural, our own) | Root #2E6E55, mid #7FC25A, tip #C4EC8A (a vertex-colour or texture gradient) | A close-up render shows a dark teal root and lime tip; no brown |
| H. Stone palette in daylight | Landmark tone-map step (LANDMARK-BUILD-SPEC section 0) and the `Rock` / `AsuraCrag` tints | Push Bellwood stone toward cool grey-lavender under the new fill (albedo about #9A9AB0 to #A6A3B8), roughness 0.75 to 0.9 | A side-by-side render of a temple block next to the video's #767FD9 / #909EF3 pair shows the same hue relationship (warm-violet light, blue shade) |
| I. Ambient sky life | `OverworldAmbience.luau` | Daylight only: one wind ribbon every 3 to 6 s (a Beam or a Trail on a moving attachment, cyan-white, LightEmission 0.6, lasting 1.0 to 1.4 s), rare star glints, sparse motes; each with a quiet authored wind SFX (ElevenLabs) | 30 s capture: 5 to 10 ribbons, 2 to 4 glints, all soft-edged, each with sound |
| J. The menu / title vista | `src/loading/TitleScene.luau` (and/or a menu camera spot in the overworld) | A locked low camera: horizon at 0.60 to 0.65 of the height, a hero landmark across the right 55 to 65% of the width, a canopy frame top-left, a boulder rest point at lower centre-left, grass bottom 35 to 40%; FOV 70 to 80 | A recorded capture matches the layout grid in the review rubric |

Combat keeps its readability floor (`Profiles.Floor`). The saturation lift must not drop fill below it, and telegraphs must still read against lime grass and a cobalt sky. Check rose, violet and white telegraph colours.

## 4. Ordered work lists

### `canon-world` (lighting, atmosphere, sky)
1. **Look test card first.** Add a Studio-only capture spot in Bellwood: a low camera, a grey ball, a white ball, a stone block. Record the before. *Accept:* the before capture is saved with readings (mean luma, mean saturation, shade/lit luminance ratio on the block).
2. **Fill and colour (changes A, B, C)** in the Forest profiles only. *Accept:* a recorded Play capture at clock 12.5 shows a shade/lit ratio of at least 0.7 on the block, shade hue 220 to 250, mean saturation at least 95, mean luma 140 to 170, and `Profiles.Floor` tests still pass.
3. **Blue aerial perspective (D).** *Accept:* the capture toward the far ridges reads hue 205 to 220 at distance, saturation over 25%, and the summit silhouette stays visible.
4. **Cloud deck and our own day skybox (E).** The sky art is made by us (procedural or painted from scratch); no sky from the video. *Accept:* a 60 s capture shows separate cumulus towers, cover 0.55 to 0.65, a cobalt zenith and a pale horizon.
5. **Roll out to the other daylight biomes** in each one's own hue family (Amberfall warm, Frostmere white-blue, Saltreach bright). Each keeps its identity but adopts the rules: coloured shade, positive saturation, blue distance. *Accept:* one capture per biome, measured against the rubric below.
6. **Day sky life (I)** with matched SFX. *Accept:* a 30 s capture with counts as above and audible, matching wind cues.

### `landmark-biome-loop` (terrain, grass, stone, composition)
1. **Grass carpet (F).** Raise `GrassLength`, paint true Grass in meadows and add denser blade cards where the camera rests. *Accept:* the low-camera capture shows no soil in the bottom 35%. Frame time is recorded before and after; a regression goes to the orchestrator.
2. **The grass blade ramp (G)**, authored in Blender (blender-director and blender-modeler skills first, Opus builds; vegetation-artist). *Accept:* a close-up render with root, mid and tip within 10% of the listed hexes, plus a Play capture of the sway.
3. **Stone in daylight (H).** Retune the landmark tone-map targets and the crag tints for the new fill. No decimation. *Accept:* a matched render beside the sheet-09 frame shows the same warm-light, cool-shade pairing on the temple stone.
4. **Menu or title vista (J).** Compose it with our own hero landmark (the Bellwood tree or temple), a canopy frame and a boulder rest point. *Accept:* the capture fits the layout grid within ±5% of the screen for horizon, landmark span and grass band.
5. **Foreground rest points.** At each road sightline (LANDMARK-BUILD-SPEC "Composition"), place one pale boulder in the grass at lower centre-left as a value anchor. *Accept:* a capture per landmark shows it.

## 5. Review rubric for agy-worker and codex-worker

Compare our recorded capture or render at the test spot (clock 12 to 13, Clear) with `..._dbt2..._sheet_09.jpg`, `_sheet_10.jpg` and `_viewport_t10s_x3.png`. Each item is yes or no.

1. **Coloured shade.** Is the shade face of a stone block at least 70% of the lit face's luminance, with a shade hue of 220 to 250 (blue-violet)? Measure 10x10 px means.
2. **No black.** Do fewer than 2% of meadow-shot pixels have luma under 40? (Darks only in crevices and blade roots.)
3. **High key and saturated.** Is the meadow shot's mean luma 140 to 170, with mean HSV saturation of at least 95/255?
4. **Blue distance.** Do terrain or rock over 600 studs away sample hue 205 to 220 and saturation over 25% (not grey, not teal)?
5. **Sky.** Is the zenith deep blue (B channel over 200, R under 80), the horizon pale cyan, and are there distinct cumulus towers rather than a flat lid or empty sky?
6. **Grass carpet.** In the low-camera shot, is the bottom 35% of the frame free of visible soil, with blades going dark teal to lime and none brown?
7. **Grass motion.** Do blades sway continuously and gently (frame-to-frame luma change in the grass band 2 to 8), with no sync pulsing visible?
8. **Composition (menu shot).** Is the horizon at 0.60 to 0.65 of the height, the hero mass spanning 55 to 65% of the width on one side, a dark frame element in a top corner and a pale rest object in the foreground?
9. **Not cartoonish.** Are there no ink outlines, no hard two-tone cel bands on stone or grass and no toon ramp: form from soft gradients and hue shift only?
10. **Sky life with sound.** In 30 s, are there 5 to 10 soft wind ribbons, each with an audible matching wind cue, and are glints rare (4 or fewer)?

## 6. Conflicts with the standing rules, and what is unverified

**Conflicts (named, not resolved here; the orchestrator or creator decides):**
1. **A direction change against current world art.** The video is a saturated, high-key, anime-styled (Genshin-like) world. Our current overworld and the landmark spec go realistic and muted: negative saturation per biome, desaturated photo terrain, and LANDMARK-BUILD-SPEC section 0's "desaturate ... lift roughness to matte". The Bellwood temple's creator-stair reference also leans painterly-realistic. Adopting the video's look means retuning every biome and the landmark tone-map step. It needs the creator's confirmation of scope: the whole overworld, or the menu place and Bellwood first.
2. **"VFX never cartoonish" versus an anime world.** The rule bans cel bands, ink outlines and toon sheets on effects. The video's world has none of those either (it uses soft gradients), but its overall style is anime. We read the creator's wish as the colour, value and density language, kept non-toon. If the creator wants actual toon shading on world materials, that conflicts with the anti-cartoon rule's spirit and must be asked.
3. **Bronze verdigris in our own spec.** LANDMARK-BUILD-SPEC section 0 lists "oxidised bronze and verdigris" as a material to add. That conflicts with the bronze rule (no green verdigris). This is pre-existing, not from the video, but anyone retuning materials for this pass should drop verdigris.
4. **Video 2 and the VFX standard.** Its advice (fewer particles, shorter lifetimes, pooled emitters with `:Emit()` instead of a `Clone()` per hit) fits our rules, but its effect has dark ink-like smoke slashes and hard crystal shards. Those are reference for the performance technique only, not the look. Hand it to the VFX group.
5. **Sourcing.** Nothing from either video (sky, rock, sword prop, chain, music, effect) may be copied. All replacements are ours: procedural Blender, CC0, CC-BY or MIT textures, ElevenLabs SFX.

**Unverified:**
- The source sky in video 1 may be a painted skybox, volumetric `Clouds` or a mesh backdrop; it cannot be told from 227 px. Grass may be terrain decoration or mesh cards. The rock is likely a custom mesh. The poster's settings (FOV, ClockTime, post effects) cannot be read; all our numbers are targets to tune, "to verify" in Studio.
- The maximum `Terrain.GrassLength` and whether terrain decoration grass colour follows `SetMaterialColor` are to verify.
- Sampled hexes are inflated by the capture-and-repost chain (the Windows capture, TikTok encode, a 480 px frame). Use the relationships, and pull chroma down about 15 to 20%.
- No speech-to-text backend was available, so no transcript exists. Speech in video 2 is unconfirmed; its on-screen text is transcribed exactly above.
- The frame-time cost of denser grass and the extra cloud density is unmeasured; the PC's 15 GB RAM limit applies to multiplayer checks.

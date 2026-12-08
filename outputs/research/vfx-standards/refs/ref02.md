# ref02: cinematic ultimate cutscene (blackout rain charge, spiraling lance vortex, city-scale violet pillar, inside-blast finale)

Source: `work/vfx-ref/src/ref02.mov`, frames at 10 fps in `work/vfx-ref/frames/ref02/`. Active footage runs 0.0 to 16.4 s (frames 0 to 164) inside a letterboxed 16:9 viewport. From 16.5 s onward is an end card and is ignored.

This clip is a full scripted Roblox ultimate cutscene for a dark hooded swordsman. It uses hard white and black cuts, pitch-black negative space, rising violet energy lances, a centered serif title card, a city-scale orbital energy pillar, and an inside-the-blast close-up that blooms back to daytime gameplay.

## 1. Distinct effects in this clip

1. **White-out silhouette reveal** (0.0 to 0.6 s). Full-screen solid white frame that pops the hooded caster in crisp pitch-black silhouette before snapping to a black void.
2. **Void rain streaks and rim-lit blade draw** (0.7 to 3.8 s). Thin vertical blue-violet streaks falling past the caster in complete darkness while a soft violet rim highlight traces the hood and drawn sword.
3. **Close-up gaze and aloft sword cut** (3.9 to 5.9 s). Dramatic camera cuts onto glowing crimson-pink eyes under the hood, then a low angle of the gauntlet holding the straight sword up against pure black.
4. **Spiraling orbital ribbons and rising energy lances** (6.0 to 7.8 s). Tapered vertical violet-white lances shooting upward across the entire frame, crossed by curved white-cored orbital streaks whipping around the blade over a blooming dark violet haze.
5. **Title card hold and glowing blade charge** (7.9 to 9.8 s). Clean return to pitch-black space with a thin glowing horizon floor line, a glowing violet sword edge, and a wide-tracked serif ultimate title centered above the caster.
6. **White-out slam cut and narrow beam ignition** (9.9 to 10.7 s). Arms-wide dark silhouette against a pure white flash, fading through pale grey-lavender mist to reveal a distant city skyline, a thin vertical magenta beam, and a spiky plasma pool on the ground.
7. **City-scale violet pillar and triple shockwave rings** (10.8 to 12.9 s). Thick multi-streaked magenta-violet energy column erupting skyward out of silhouetted crater slabs, wrapped in helical orbital rings, rolling violet base clouds, and three concentric expanding floor shockwaves.
8. **Inside-blast dolly-in and lavender bloom dissolve** (13.0 to 16.4 s). Single-frame white cut into a close rear/front view inside the roaring blast dome, with rising energy curtains, overhead orbital arcs, floating backlit debris chunks, and a progressive white-lavender overexposure fade back into normal daytime gameplay.

## 2. Timeline (10 fps)

| Time (s) | Frames | Phase | Event and short-lived layers |
|---|---|---|---|
| 0.0 to 0.3 | f0 to f3 | Open cut | Full-viewport pure white screen |
| 0.4 | f4 | Silhouette beat (1 to 2 frames) | Hooded caster appears as solid black silhouette on white |
| 0.5 to 0.6 | f5 to f6 | Hard blackout (2 frames) | Pure black void cut |
| 0.7 to 3.8 | f7 to f38 | Charge (part 1) | Falling vertical blue-violet rain streaks in black void as caster draws sword upward |
| 3.9 to 5.9 | f39 to f59 | Charge cut-ins | Close-up on hooded face with glowing eyes (3.9 to 5.1 s), then low shot of raised sword against pure black (5.2 to 5.9 s) |
| 6.0 to 7.8 | f60 to f78 | Charge surge | Rising tapered violet lances and curved orbital white-violet ribbons fill the frame over deep purple nebula glow |
| 7.9 to 9.8 | f79 to f98 | Calm before impact | Hard reset to black void; centered serif title fades in above caster; faint violet floor horizon and glowing blade sweep down at 9.6 s |
| 9.9 | f99 | Release impact (1 frame) | Arms-wide dark silhouette with thin violet rim against pure white background |
| 10.0 to 10.3 | f100 to f103 | White-out flash (4 frames) | Pure blinding white viewport |
| 10.4 to 10.7 | f104 to f107 | Ignition (3 frames) | White haze clears to grey-lavender fog, city silhouettes, narrow magenta sky beam, and spiky floor pool |
| 10.8 to 12.9 | f108 to f129 | Main pillar impact | Pitch-black night returns; massive streaked violet-magenta pillar erupts with helical rings, crater rocks, violet base smoke, and three concentric ground shockwaves |
| 13.0 | f130 | Cut flash (1 frame) | Single-frame pure white cut into the blast interior |
| 13.1 to 15.0 | f131 to f150 | Follow-through | Camera pushes toward caster inside violet energy sky with rising light curtains, overhead ribbons, and hovering debris chunks |
| 15.1 to 16.4 | f151 to f164 | Fade | Screen blooms through bright lavender-white (caster fades to pale lilac silhouette at 15.6 s) and dissolves cleanly back to daytime gameplay (16.2 s) |

Layers lasting 1 to 2 frames: the opening silhouette pop (`0.4 s`), the pre-rain blackout (`0.5 to 0.6 s`), the arms-wide white-out silhouette (`9.9 s`), and the single-frame white transition cut (`13.0 s`).

## 3. Layers, back to front

### Charge surge: rising lances and orbital ribbons (6.0 to 7.8 s)
1. **Pitch-black backdrop:** Solid `#020105` void replacing the world lighting so every light streak carries full contrast.
2. **Violet nebula glow:** Soft large radial clouds `#4B1080` to `#781CC4`, additive, pulsing behind the caster across the frame. Lifetime 1.8 s.
3. **Rising vertical lances:** Tapered elongated streak particles shooting steeply upward at slight random tilt. Bright violet outer glow `#C25CFF`, white-hot needle core `#FFFFFF`. About 2x to 4x character height. Fast linear ascent, lifetime 0.25 to 0.4 s.
4. **Curved orbital ribbons:** Fast sweeping crescent trails arcing horizontally and diagonally around the raised blade. Pure white core `#FFFFFF` with tight `#B66CFF` edge. Span 3x to 5x character width. Quick ease-out curve, lifetime 0.2 to 0.35 s.
5. **Rim-lit caster:** Dark navy-black cloak `#120D24` with crisp `#7A52C8` rim outline centered in the lower third.

### City-scale energy pillar (10.8 to 12.9 s)
1. **Night skyline backdrop:** Pitch-black sky `#030208` with very dark indigo city building silhouettes `#120C2E` along the horizon for scale.
2. **Concentric ground shockwaves:** Three distinct flat rings racing outward along the ground plane (`f_010.80`). Inner ring bright white-pink `#FFE0FF`, middle ring vivid magenta `#E45CFF`, outer ring deep electric blue-violet `#4D45FF`. Span 15x to 30x character width. Fast ease-out expansion over 1.5 s.
3. **Rolling ground mist:** Dense volumetric-looking billow clouds `#8E36F5` fading to `#2E0F54` hugging the floor around the base and spreading outward over 2.0 s.
4. **Crater rock silhouettes:** Four to six jagged dark foreground wedges `#0A0614` tilted upward around the pit rim, framing the bright base in silhouette.
5. **Multi-streaked energy pillar:** Wide vertical column (roughly 10x character width at city scale, full screen height) built from a glowing violet core cylinder (`#7C24FF` to `#D84CFF`) overlaid with dozens of fast-rising vertical white-hot plasma streaks (`#FFFFFF` concentrated at the base, fading to `#FF85FF` up the shaft).
6. **Helical orbital rings:** Thin crisp white-lavender curved ribbon beams (`#F5D8FF`) spiraling up and around the outside of the pillar (`f_012.20`, `f_012.90`).

### Inside-blast finale (13.1 to 16.2 s)
1. **Overdriven violet sky dome:** Bright glowing indigo-magenta enclosure `#4E1FE0` upper to `#D2A0FF` horizon.
2. **Vertical light curtains and overhead arcs:** Tall soft rising beams `#E5B8FF` plus giant sweeping circular arcs overhead (`#FFFFFF` core, `#A84DFF` edge).
3. **Hovering debris chunks:** Tumbling dark stone blocks `#1A102E` with bright magenta side-lit faces `#D838FF` floating slowly off the ground.
4. **Foreground fast upward shards:** Stretched soft white-lavender light streaks rushing past the camera (`f_013.80`, `f_014.40`).
5. **Caster foreground silhouette:** Dark hooded figure with arms wide, slowly turning pale lavender `#D2B4FF` as the white bloom washes over the screen (`f_015.60`).

## 4. Screen and camera

- **Impact and cut frames:** Three distinct pure-white full-viewport flashes punctuate the sequence: `0.0 to 0.4 s` (opening silhouette), `9.9 to 10.3 s` (release white-out), and `13.0 s` (1-frame cut into the blast interior).
- **Camera choreography:** Fully scripted multi-cut camera sequence: wide static void -> extreme face close-up (`4.0 s`) -> low upward gauntlet angle (`5.2 s`) -> wide charge (`6.0 s`) -> centered title framing (`7.9 s`) -> sweeping distant city-scale wide shot (`10.5 s`) -> close push-in dolly inside the detonation (`13.1 to 15.6 s`).
- **Letterbox bars:** Thin black cinematic bars frame the viewport during the cutscene and vanish as gameplay returns (`16.2 s`).
- **Bloom and exposure ramp:** Heavy Bloom (`Intensity` pushing high during `10.8 to 15.6 s`) and a smooth ColorCorrection brightness/white-frame ramp dissolve the finale cleanly back to daylight without a jarring cut.
- **Shake:** Visible micro-vibration during the pillar roar (`11.0 to 15.0 s`), kept steady during the silent title hold (`7.9 to 9.8 s`) so the calm before impact contrasts sharply with the blast.

## 5. Sound

The video carries a dark trap rap track with heavy 808 bass playing across the whole clip. There are no dry standalone blade clinks or particle whooshes, but the edit aligns the visual beats to the track's structure:
- **0.0 to 5.9 s (rain and close-ups):** Steady beat and vocal verses carry the slow build.
- **7.9 to 9.8 s (title hold):** A breathy vocal texture sits under the quiet black-void hold, building tension before the slam.
- **10.0 to 11.2 s (white-out and pillar eruption):** A heavy 808 bass drop lands right as the white-out clears into the erupting city-scale pillar.

For Asura's Path, replace the music-only cues with dedicated sound design: soft pattering rain and low bronze resonance during the dark void (`1.0 to 5.9 s`), rising wind and chanting/bell shimmer during the lance surge (`6.0 to 7.8 s`), near-total silence with a single deep breath or soft chime during the title hold (`7.9 to 9.8 s`), a sharp metallic strike + 80 ms silence on the white-out (`9.9 s`), and a cavernous low gong plus tearing wind roar for the pillar (`10.8 to 15.0 s`).

## 6. Why it reads well

1. **Extreme quiet before extreme noise:** Cutting from the chaotic lance vortex (`7.6 s`) straight to a silent pitch-black void with only a thin horizon line and clean serif text (`8.2 s`) multiplies the perceived force of the pillar detonation.
2. **Dark silhouettes framing blinding light:** Both the opening/release black silhouettes against pure white (`0.4 s`, `9.9 s`) and the jagged dark crater rocks sitting in front of the glowing pillar base (`11.2 s`) keep the image grounded and prevent bloom from turning into flat mush.
3. **Scale cues sell the size:** Adding faint city skyline silhouettes in the fog (`10.5 s`), multiple concentric ground rings, and foreground crater slabs makes the pillar feel 100+ studs wide instead of a tiny tube around a rig.
4. **Two-step ignition beats instant pop:** Showing the narrow needle beam and bubbling plasma pool through grey-lavender fog (`10.5 s`) for 0.3 s before snapping into the full roaring column (`10.8 s`) gives the explosion clear cause and progression.
5. **Overexposure bloom hides the exit cut:** Ramping exposure into white at `15.6 s` and fading down over daytime gameplay (`16.2 s`) lets the cutscene swap lighting, skybox, and camera back to normal without a harsh jump.

## 7. Roblox recreation recipe

Scale assumes a 5-stud character inside a temporary dark cutscene pocket or darkened arena lighting, with a 60-stud-wide pillar footprint at wide camera distance.

### Objects and settings
- **Void lighting override (Lighting + Atmosphere + ColorCorrectionEffect):** Save current values, then switch to `ClockTime = 0`, `Ambient = #05040A`, `OutdoorAmbient = #05040A`, `Brightness = 0`, `Atmosphere.Density = 0.65`, `Atmosphere.Color = #080412`, `BloomEffect.Intensity = 1.6`, `BloomEffect.Size = 36`, `BloomEffect.Threshold = 0.85`.
- **White/black cut frames & letterbox (ScreenGui):**
  - Full-screen `Frame` (`BackgroundColor3 = #FFFFFF`, `BackgroundTransparency = 1`, `ZIndex = 10`). Snap to `0` for white cuts and tween `0 -> 1` over 0.35 s for fog reveal (`10.4 s`) and daylight return (`16.0 s`).
  - Top and bottom black letterbox `Frames` (height `0.11` scale each), tweened in over 0.25 s.
  - Centered serif `TextLabel` (`Font = Enum.Font.Bodoni` or `Fondamento`, wide letter spacing via spaces, `TextColor3 = #F4EEFF`, `TextTransparency = 1 -> 0 -> 1`).
- **Caster rim outline (Highlight):** `FillTransparency = 1`, `OutlineColor = #8E5EFF`, `OutlineTransparency = 0.2` during void shots; swap to `FillColor = #050408`, `FillTransparency = 0` on the white-out silhouette beats (`0.4 s`, `9.9 s`).
- **Void rain streaks (ParticleEmitter on overhead part 35 studs wide):** `Texture` = thin vertical streak, `Orientation = VelocityParallel`, `Rate = 45`, `Speed = 55 to 85`, `Lifetime = 0.6`, `Size = 0.15 to 0.35`, `Squash = 3`, `Color = #5C52FF -> #A070FF`, `LightEmission = 1`.
- **Rising energy lances (ParticleEmitter on ground disc 30 studs wide):** `Orientation = VelocityParallel`, `Rate = 70`, `Speed = 60 to 100` upward, `SpreadAngle = Vector2.new(8, 8)`, `Size = 0.6 -> 0.1`, `Squash = 3`, `Lifetime = 0.3 to 0.45`, `Color = #FFFFFF -> #C25CFF`, `LightEmission = 1`.
- **Orbital ribbon arcs (4 to 6 orbiting Parts with `Trail`):** Attach invisible parts orbiting the caster at radius 6 to 16 studs at 420 to 650 deg/s with slight vertical bobbing. `Trail`: `Lifetime = 0.28`, `WidthScale = 0 -> 1 -> 0`, `Color = #FFFFFF -> #A84DFF`, `LightEmission = 1`, `Transparency = 0 -> 1`.
- **City-scale energy pillar (Nested MeshParts + ParticleEmitters + Beams + PointLight):**
  - Narrow ignition cylinder MeshPart (`Radius = 2`, `Height = 140`, `Material = Neon`, `Color = #E85CFF`), active 10.4 to 10.7 s.
  - Main core cylinder MeshPart (`Diameter = 22`, `Height = 160`, `Material = Neon`, `Color = #8E2EFF`, `Transparency = 0.15`) + outer scrolling energy-streak hollow cylinder (`Diameter = 28`, `Transparency = 0.25`, UV scroll speed `6` upward).
  - Helical outer ribbons: 3 curved `Beam` pairs spiraled vertically around radius 16 studs (`Width0 = 0.8`, `Width1 = 0.2`, `TextureSpeed = 4`, `LightEmission = 1`, `Color = #FFFFFF -> #C878FF`).
  - Vertical pillar core streaks `ParticleEmitter`: `Rate = 120`, `Orientation = VelocityParallel`, `Squash = 3`, `Speed = 90 to 140`, `Lifetime = 0.5`, `Color = #FFFFFF -> #FF66FF`, `LightEmission = 1`.
  - Rolling base smoke `ParticleEmitter` (ring emitter radius 14 studs): `Rate = 80`, `Speed = 18 to 35` radial outward, `Drag = 3`, `Size = 4 -> 14`, `Lifetime = 1.4`, `Color = #A24CFF -> #2E0F54`, `LightEmission = 0.55`.
  - Three concentric shockwave ring MeshParts (flat torus/rings): spawn staggered by 0.08 s, tween diameter `10 -> 140` studs over 1.4 s (Quad Out), `Transparency = 0.05 -> 1`; colours `#FFE0FF`, `#E45CFF`, `#4D45FF`.
  - Crater silhouette wedges: 6 anchored dark MeshPart rocks (`Color = #0A0614`, `Material = SmoothPlastic`) ringed around radius 16 studs, tilted outward 30 deg.
  - `PointLight`: `Color = #C85CFF`, `Brightness = 6`, `Range = 60` at pillar base.
- **Inside-blast floating debris (Anchored/tweened MeshParts):** 12 to 16 dark rock chunks drifting slowly upward (`Speed = 2 to 4 studs/s`, slow random tumble) illuminated by two side `PointLights` in `#D838FF`.

### Camera shake
- **Rain / title hold:** Zero shake (pure stillness).
- **Lance surge (6.0 to 7.8 s):** Subtle tremor, amplitude `0.15` studs, frequency `18 Hz`, ramping smoothly up to `0.3` studs.
- **Pillar eruption (10.8 to 15.0 s):** Heavy sustained rumble, initial impact spike `1.2` studs decaying to a continuous `0.35` stud vibration at `22 Hz` until the white bloom fade at `15.4 s`.

### Timing table (seconds, for an accelerated 6.5 s in-game ultimate or boss phase transition)

| t (s) | Ref equiv | Action |
|---|---|---|
| 0.00 | 0.0 s | White flash Frame (0.12 s), swap to void lighting, black Highlight on caster at 0.06 s |
| 0.16 | 0.6 s | Cut to black void, start falling rain streaks and violet outline Highlight |
| 1.20 | 4.5 s | Cut to tight face/blade close-up for 0.6 s |
| 1.80 | 6.0 s | Wide shot; trigger rising lances, orbiting ribbon Trails, nebula glow, light tremor |
| 2.80 | 7.9 s | Hard reset to silent black void; fade in centered title text and faint floor horizon |
| 3.60 | 9.9 s | Arms-wide black Highlight over pure white ScreenGui Frame (0.18 s) |
| 3.78 | 10.4 s | Tween white Frame to 0.65 fog; spawn narrow ignition beam and base plasma pool |
| 4.00 | 10.8 s | Clear fog to black night; erupt main pillar, helical Beams, 3 shockwave rings, crater rocks, heavy shake |
| 5.10 | 13.0 s | 1-frame white cut; move camera inside blast dome with floating debris and slow push-in |
| 5.90 | 15.2 s | Ramp white ScreenGui Frame `1 -> 0` and Bloom intensity up over 0.4 s |
| 6.30 | 16.2 s | Restore world lighting and gameplay camera; fade white Frame `0 -> 1` over 0.25 s |

### Textures to author (one line each)
1. **Rain / lance needle streak:** Thin tapered light line, bright white core with soft outer glow, 64 x 512.
2. **Orbital ribbon smear:** Long sweeping crescent trail with feathered tail, 512 x 128.
3. **Scrolling pillar streaks:** Seamless vertical plasma filaments for cylinder UVs, 512 x 1024, tileable on X and Y.
4. **Concentric shockwave ring:** Thin sharp-edged glowing circle with faint trailing haze, 512 x 512.
5. **Volumetric base mist:** Soft painted cloud puff with low contrast centre, 512 x 512.
6. **Upward foreground shard:** Stretched soft-edged diamond streak for inside-blast camera rush, 128 x 512.

## 8. Asura's Path version

- **Palette mapping:**
  - Black void shifts to deep sumi ink night `#252B30` darkened with dense ink-black fog, never pure sterile digital black.
  - Falling rain streaks use storm-frost mist `#B7C6CA` (`#9FD0FF` subtle glint), turning into glowing jade Qi `#668B7F` (`#5FE0B9` glow) or asura crimson `#9E4041` (`#FF3B4E` glow) as the rising lances ignite.
  - City-scale pillar core uses either **asura crimson `#9E4041` / `#FF3B4E`** with **ember `#D18A56` / `#FFB066`** inner sparks (wrath boss phase break) or **sacred gold `#FFD27A`** with **jade Qi `#5FE0B9`** outer rings (awakened temple ultimate).
  - Concentric ground shockwaves use **aged bronze `#877151`** inscribed rings paired with a single crisp `#FFD27A` or `#FF3B4E` leading edge, never neon magenta.
- **Motif integration:**
  - Replace the generic rising lances with **ascending paper talismans** and **ink-brush vertical strokes** tearing upward out of the stone floor.
  - Turn the serif ultimate title card into bold **vertical or centered calligraphy ink brushwork** stamped with a small crimson seal mark.
  - Replace the smooth helical beams around the pillar with **whirling bronze prayer-bead chains** and **ringing temple bell shockwaves** expanding across the courtyard.
  - Inside the blast dome, drift **charred lotus petals**, **incense smoke coils**, and fractured stone slabs rather than neon pink cubes.
- **Boss warning readability:** Never hijack player cameras with full-screen white-outs during a live dodgeable attack. Reserve the full cutscene framing strictly for **unavoidable phase transitions**. If reusing the pillar as a dodgeable boss slam, project the **three concentric aged-bronze `#877151` rings on the floor first** and shrink a clear inner boundary ring inward over 1.2 s alongside the narrow ignition needle beam, so players read safe zones strictly by ring geometry and timing before detonation.

## 9. Fit

- **Boss phase transition (Phase 1 to Phase 2):** Best fit. The silent blackout hold, title beat, arena-wide pillar, and overexposure bloom smoothly hide arena lighting changes or environmental swaps.
- **Player ultimate / awakening finisher:** Strong fit when compressed to 4 to 6 seconds (cutting the long rain intro down to 1 s).
- **World boss arena wipe / shrine ritual:** Good fit for the wide pillar and triple concentric shockwave rings without the personal face close-ups.
- **Standard melee or dash:** Not a fit. Far too long and camera-dominant.

## Measured (confirmed by eye)

- Active picture window: 0.0 to 16.4 s at 10 fps inside a 16:9 letterboxed viewport (y roughly 34 to 66 % of the 480 x 854 portrait container); 16.5 s onward is an end card.
- Confirmed white full-viewport frames matching earlier luminance spikes: 0.0 to 0.4 s (opening silhouette), 9.9 to 10.3 s (release white-out), 13.0 s (inside-blast cut), and 15.5 to 16.2 s (bloom dissolve to gameplay).
- Confirmed violet energy colour bands matching visual frames: rising lance surge (6.0 to 7.8 s) and pillar core (`#9D48D5` to `#A95AD6` core, `#68219D` mid glow), plus deep blue-violet outer shockwave ring (`#240EBD` to `#4D45FF`) at 10.8 to 14.0 s.

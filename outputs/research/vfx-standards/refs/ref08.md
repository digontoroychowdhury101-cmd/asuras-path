# ref08: In-game multi-stage ice kit (frost star slam, spike ring, wind-swirl orb, frost dome)

**Source:** Full video with audio (`ref08`), `ref08_overview.jpg`, `ref08_crop_4.4-5.5.jpg`, and 48 full-size frames at 10 fps (`f_000.60.jpg` to `f_003.70.jpg`, `f_004.90.jpg` to `f_005.10.jpg`, `f_005.60.jpg` to `f_005.80.jpg`, `f_017.70.jpg` to `f_018.20.jpg`, `f_018.90.jpg` to `f_019.20.jpg`). Studio/Roblox top-left controls, social handles, and the 25.6–29.5 s end card are ignored.

**Check against orchestrator notes:** Confirmed and clarified. Rather than disconnected test clips, `ref08` shows a **complete, snappy ~2.3 s in-game ice combo kit** cast repeatedly as the player runs around a dark grey-grid arena. Every cast chains four clean, readable beats: (1) Frost Star Slam with overhead frost smoke, geometric star floor decal, and spinning crescents, (2) Radial Faceted Ice Spike Ring with snowflake motes and hand orb charge, (3) Wind-Swirl Tunnel Orb Launch, and (4) Distant Translucent Frost Dome Detonation with cross-star sparkles and cold mist.

## 1. Distinct effects seen (single ~2.3 s kit cycle, e.g. 2.6–4.8 s)

1. **Frost star slam and spinning crescent ring (2.6–3.0 s; also 4.9–5.5 s and 17.7–18.2 s).**
   - Kind: Point-blank radial frost burst. Opens on a blinding white-cyan 8-point starburst flash paired with a soft bulbous translucent blue-grey frost smoke dome rising directly overhead (~3x character height). One frame later, a sharp double-lined geometric star frost decal stamps onto the floor (~5–6x character width) while a single dark-indigo whip ribbon flicks across the upper-left, then two crisp white-cyan crescent slashes orbit smoothly around the character as the star fades.
2. **Faceted ice spike crown and center orb charge (3.1–3.7 s; also 0.8–1.3 s and 5.6–6.1 s).**
   - Kind: Radial terrain eruption + projectile windup. Eight angular, translucent glowing glacier-ice spikes burst outward at ~45° tilt (~5–6x character diameter, ~2.5x height), surrounded by low cold mist and crisp 6-point white snowflakes. Halfway through the hold (3.4–3.6 s), a bright frost orb charges in front of the character's chest/hand while the outer spikes dissolve upward into cyan flame-like frost wisps.
3. **Wind-swirl tunnel orb launch (3.7–4.1 s; also 1.4–1.7 s and 18.9–19.0 s).**
   - Kind: Fast forward projectile launch (not a full-body dash—the character steps and fires forward). Starts with a 1-frame white-cyan muzzle starburst flash at the hand (1.4 s, 3.7 s), then fires a bright icy orb ~6–7 character lengths forward, carving a translucent cylindrical tunnel of 5–6 concentric frosted air-swirl rings behind it.
4. **Distant ice dome detonation and cold mist fade (1.8–2.5 s; also 4.1–4.8 s and 19.1–19.7 s).**
   - Kind: Ranged AoE shatter detonation. The orb flashes into a blinding white-cyan horizontal pancake burst with sharp diagonal ice needle rays, inflates into a glowing frosted-glass dome (~3.5x character width) accented by a 1-frame dark-indigo curved contrast ribbon and jagged frost lightning, then settles into a soft drifting blue-grey mist cloud twinkling with crisp 4-point cross-stars.

## 2. Timeline (10 fps, representative cycle 2.6–4.8 s; launch/dome also detailed at 1.4–2.5 s)

| Relative t (s) | Clip frames (cycle) | Phase | Event | Short-lived layers (1–2 frames) |
|---|---|---|---|---|
| 0.0 | 26 / 49 | Slam impact | Blinding white-cyan starburst + rising frost cloud + needle rays | **1 frame** white core blowout |
| 0.1 | 27 / 50 | Floor stamp | Geometric star frost decal stamps flat + dark-indigo whip flicks | **1 frame** dark indigo contrast whip |
| 0.2–0.4 | 28–30 / 51–55 | Crescent spin | Two sleek white-cyan crescent rings orbit around character; decal fades | Star decal fades over ~3 frames |
| 0.5–0.8 | 31–34 / 8–11 | Spike ring | 8 faceted glowing ice spikes erupt at ~45° + mist + 6-pt snowflakes | — |
| 0.8–1.0 | 34–36 / 11–13 | Charge & dissolve | Bright frost orb gathers at hand; ice spikes melt into cyan wisps | — |
| 1.1 | 37 / 14 | Orb release | Point-blank white-cyan launch flash at fist + twin white flare flicks | **1 frame** muzzle flash & flicks |
| 1.2–1.4 | 38–40 / 15–17 | Flight tunnel | Orb rockets ~6–7 char lengths forward, leaving 5–6 concentric wind rings | Each wind ring fades over ~3 frames |
| 1.5–1.6 | 41–42 / 18–19 | Dome impact | Blinding white-cyan horizontal burst + cobalt bloom + outward needles | **2 frames** blinding impact flash |
| 1.7–1.8 | 43–44 / 20–21 | Frost dome | Translucent glowing glass dome + frost lightning + dark-indigo arc | **1 frame** dark indigo arc (`2.1 s`) |
| 1.9–2.3 | 45–48 / 22–25 | Mist fade | Dome clears to soft cold blue-grey mist + twinkling 4-pt cross-stars + last zap | Residual zap **1–2 frames** (`2.3 s`) |

## 3. Layers, back to front

### Effect A: Frost star slam & crescent ring (0.0–0.4 s)
1. **Geometric frost star floor decal:** Crisp double-lined 6- or 8-point star polygon lying flat on the floor. Pale icy blue outline (`#8AC4FF`) with faint frosted-glass interior fill (`#3A5478`, low opacity). Diameter ~5–6x character height. Snaps in at scale 0.6 -> 1.0 over 0.1 s, holds 0.15 s, fades out. Lifetime 0.35 s.
2. **Overhead frost smoke dome:** Soft bulbous translucent cloud rising straight above the character. Cool pale steel-blue (`#8EB2D6`) with soft milky highlights (`#C8DDF0`), non-additive alpha. Height ~3x character. Expands upward with gentle ease-out and thins away. Lifetime 0.35 s.
3. **Blinding radial starburst & needle rays:** Pure white core (`#F2FBFF`) with electric sky-blue rim (`#5CA8FF`), additive, firing sharp tapered needle spikes radially along the ground. Diameter ~5x character. Peaks on frame 1, collapses rapidly. Lifetime 0.15 s.
4. **Dark-indigo contrast whip (0.1 s):** One thin, sharp curved ribbon flicking across upper-left in deep dark indigo-violet (`#361B70`, non-additive). Cuts cleanly through the white glare for 1 frame (0.1 s).
5. **Orbiting frost crescents:** Two sleek, razor-tapered horizontal crescent rings spinning rapidly around waist/ground level. Pure white leading core (`#E4F8FF`), bright cyan-blue body (`#4A9EFF`), additive. Diameter ~5x character. Smooth high-speed spin (~360° in 0.4 s) while shrinking slightly and thinning out. Lifetime 0.45 s.

### Effect B: Faceted ice spike crown & hand orb (0.5–1.0 s)
1. **Low ground frost mist:** Soft drifting cold vapor hugging the floor (`#6C98C8`, low opacity, soft blur). Diameter ~6x character. Rolls outward gently. Lifetime 0.7 s.
2. **Faceted ice spikes (8 meshes):** Angular, low-poly crystal shards arranged radially, tilted outward ~40–50°. Glowing white-cyan tips (`#C8F4FF`), glacial cyan body (`#5CC2FF`), deeper cobalt-blue bases (`#2555D4`). Length ~2.5x character height. Pop up fast (ease-out 0.1 s), hold 0.3 s, then shrink/dissolve into wispy glowing cyan flames (`#4EA4FF`). Lifetime 0.6 s.
3. **6-point snowflakes & bright motes:** Tiny crisp geometric snowflake sprites (`#FFFFFF`, 0.25x head size) plus small glowing blue dots (`#7CC8FF`) drifting outward and hovering past the spike tips. Lifetime 0.6–0.8 s.
4. **Charging hand orb:** Tight glowing white-cyan sphere (`#E8F8FF` core, `#52A6FF` glow, ~0.8x character size) with tiny spiraling blue specks at the character's chest/hand. Lifetime 0.3 s.

### Effect C: Wind-swirl orb launch & distant frost dome (1.1–2.3 s)
1. **Muzzle flash & flare flicks (1.1 s):** White-cyan radial burst (`#F4FCFF`, ~2x character size) + two bright white curved flare wisps arcing above. Lifetime 0.1 s (1 frame).
2. **Cylindrical wind-swirl tunnel:** 5–6 concentric circular shock-rings and translucent spiral air-curls aligned along the projectile path. Pale frost-white edges (`#D8EEFF`), translucent cool mist body (`#7BA0C4`). Diameter ~2x character height, length ~6–7x character lengths. Rings expand slightly as the projectile passes, fading back-to-front. Lifetime 0.35 s.
3. **Orb projectile:** Fast blinding white-cyan comet core (`#F2FBFF` / `#4A9EFF`, ~1.2x character size) travelling linearly at high speed (~90–110 studs/s). Lifetime 0.35 s.
4. **Impact flash & outward ice needles (1.5–1.6 s):** Wide blinding white-cyan burst (`#F2FBFF`) with saturated royal-blue outer bloom (`#4A7CFF`) and razor-thin white needles stabbing radially off the rim. Diameter ~4x character. Lifetime 0.2 s.
5. **Translucent frosted dome & frost lightning (1.7–1.8 s):** Semi-transparent icy hemisphere (`#60A4FF` Fresnel edge, `#DDF2FF` bright core, ~3.5x character width) crossed by jagged cyan frost-lightning arcs (`#9CE8FF`) and a 1-frame dark-indigo contrast whip (`#34267A`). Lifetime 0.25 s.
6. **Lingering mist & 4-point cross-stars (1.9–2.3 s):** Soft hazy blue-grey frost cloud (`#6B93C4`, non-additive) punctuated by 4–6 crisp twinkling 4-point white-cyan cross-stars (`#E8F8FF`, thin elongated cross arms) and one final brief lightning crackle. Lifetime 0.5–0.6 s.

## 4. Screen and camera

- **Camera framing:** Standard unlocked third-person gameplay camera following the running character—no cutscene overrides, no FOV zoom hijacks, no screen washes. Everything is 100% readable mid-combat.
- **Flash frames:** Localized world-space flashes only (no full-screen UI flashes): 1-frame white core blowout on slam (0.0 s), 1-frame muzzle flash on orb launch (1.1 s), and 2-frame white-blue detonation flash at range (1.5–1.6 s).
- **Impact / contrast accents:** Instead of full-screen impact frames, the kit uses **tiny localized dark-indigo contrast ribbons** (`#361B70` at 0.1 s and 1.8 s for 1 frame) tucked inside the brightest white-cyan bursts so the glare never looks flat.
- **Shake and hitstop:** No visible camera shake or hitstop in the showcase; in live gameplay, add light micro-impulses only on slam and dome detonation so movement stays snappy.

## 5. Sound

- **What is in the clip:** Continuous upbeat Nu-disco / electronic synth-bass track (~120 BPM); no standalone in-game frost or wind SFX are audible.
- **What Asura's Path needs:** Crisp, tactile cold-world SFX for each beat—a crystalline glass-chime crack + hollow frost thump on the star slam (0.0 s), sharp crunching ice-shard emergence as the 8 spikes burst out (0.5 s), a pressurized wind-whistle snap on the wind-swirl orb launch (1.1 s), and a shattering glacier crack + tinkling ice-chime tail over cold wind hiss on the distant dome burst (1.5–2.3 s).

## 6. Why it reads well

1. **Pure gameplay readability on a dark floor.** Every effect sits cleanly on the ground plane with clear geometric boundaries (star decal -> spike ring -> cylindrical travel tunnel -> hemispherical dome), so both caster and target instantly know the exact hitbox and travel line.
2. **Micro dark accents tame intense white-blue bloom.** Slipping a single 1-frame dark-indigo whip ribbon (`#361B70`) inside both the star slam and the frost dome prevents additive white-cyan glow from turning into an unreadable white blob.
3. **Three distinct particle vocabularies give texture variety.** Instead of spamming generic soft circles, the kit mixes **hard low-poly crystal meshes** (ice spikes), **crisp geometric icons** (6-point snowflakes, 4-point elongated cross-stars, double-line star decal), and **soft translucent volumes** (overhead frost cloud, wind tunnel rings, lingering cold mist).
4. **The cylindrical wind tunnel sells projectile speed.** Wrapping the projectile path in 5–6 stationary-then-expanding concentric frosted air rings makes a fast 0.35 s orb shot look punchy and physical instead of a tiny glowing ball flying through empty air.
5. **Ultra-snappy 2.3 s pacing with clean exits.** Every phase snaps in fast (0.1 s ease-out), holds just long enough to register (0.25–0.35 s), and dissolves cleanly into mist/snowflakes with zero lingering clutter.

## 7. Roblox recreation recipe

Scale assumes a 5-stud character. Built for live multi-player combat with zero camera lock.

### Core instances and settings

- **Frost Star Floor Decal (`MeshPart` quad or flat `Part` + `Decal`):**
  - `Size = (28, 0.1, 28)` centered at character feet (`Y + 0.05`), `Decal` texture: crisp 8-point double-lined frost star (`Color3 = #8AC4FF`). Tween `Size` `16 -> 28` over `0.08 s` (Quad Out), hold `0.12 s`, tween `Transparency 0 -> 1` over `0.18 s`.
- **Overhead Frost Cloud & Slam Flash (`ParticleEmitter` + `MeshPart`):**
  - Starburst flash: single-emit `ParticleEmitter` (`Size = 20`, `Color = #F2FBFF -> #5CA8FF`, `LightEmission = 1`, `Lifetime = 0.12`, `Emit(1)`).
  - Overhead frost smoke: `ParticleEmitter` (`Texture`: soft round stylized cloud, `LightEmission = 0.15`, `Color = #8EB2D6`, `Speed = 12–18` upward, `Drag = 4`, `Size = NumberSequence(0: 4, 0.5: 9, 1: 11)`, `Transparency = NumberSequence(0: 0.35, 1: 1)`, `Lifetime = 0.35`, `Emit(6)`).
  - Dark-indigo contrast whip (`MeshPart` curved ribbon): `Color = #361B70`, `Material = SmoothPlastic`, `Size = (10, 1.5, 4)`, rotated upper-left, visible for `0.08 s`.
  - Orbiting crescents (2 `MeshPart` curved slash rings): `Material = Neon`, `Color = #E4F8FF` inner / `#4A9EFF` outer, `Size = (24, 0.6, 24)`, spin `Y` at `720°/s` while tweening `Transparency 0.1 -> 1` over `0.42 s`.
- **Faceted Ice Spike Crown (8 pooled `MeshPart` shards + `ParticleEmitter`):**
  - 8 low-poly faceted crystal spike `MeshPart`s arranged radially at radius `4–6` studs, tilted outward `45°`. `Material = Glass` or `ForceField`/`Neon` gradient texture (`#C8F4FF` tip -> `#5CC2FF` body -> `#2555D4` base). Tween `Size` from `(1, 0.5, 1)` to `(2.8, 12, 2.8)` over `0.1 s` (Back Out), hold `0.32 s`, then shrink & fade over `0.18 s` while emitting cyan frost-flame wisps (`ParticleEmitter`, `Emit(12)` per cluster).
  - Snowflake motes (`ParticleEmitter`): `Texture`: crisp 6-point white snowflake, `Color = #FFFFFF`, `LightEmission = 0.9`, `Size = 0.5–1.0`, `Speed = 8–16`, `Drag = 3`, `Lifetime = 0.6–0.8`, `Emit(18)`.
- **Wind-Swirl Orb Shot (`MeshPart` rings + `Part` projectile):**
  - Muzzle flash: `ParticleEmitter` starburst (`Size = 10`, `Color = #F4FCFF`, `LightEmission = 1`, `Lifetime = 0.1`, `Emit(1)`).
  - Projectile core: `MeshPart` sphere (`Size = (3, 3, 3)`, `Material = Neon`, `Color = #F2FBFF`), linear move `35` studs over `0.35 s` (`100 studs/s`).
  - Wind-swirl tunnel: spawn 6 torus/sleeve `MeshPart` rings every `0.05 s` along the travel path (`Size` tween `(5, 5, 1.5) -> (11, 11, 2.5)`, `Color = #D8EEFF`, `Transparency 0.35 -> 1` over `0.3 s`, spinning `Z` at `360°/s` with helical wind alpha texture).
- **Distant Frost Dome & Cross-Star Mist (`MeshPart` dome + `Beam` + `ParticleEmitter`):**
  - Detonation flash: `ParticleEmitter` horizontal flare (`Size = 18`, `Color = #F2FBFF`, `LightEmission = 1`, `Lifetime = 0.14`, `Emit(1)`) + `PointLight` (`Color = #5CA8FF`, `Brightness = 6`, `Range = 30`, fade over `0.25 s`).
  - Frosted dome: hemisphere `MeshPart` (`Size` tween `(6, 4, 6) -> (18, 12, 18)` over `0.18 s`, `Material = ForceField`, `Color = #60A4FF`, `Transparency 0.2 -> 1` by `0.35 s`) + 4 outward needle `MeshPart`s (`Size = (0.4, 8, 0.4)`, `Neon`, `#F2FBFF`, `Lifetime = 0.15 s`).
  - Frost lightning (`Beam`, 3 arcs): `Color = #9CE8FF`, `Width0 = 0.45`, `Width1 = 0.1`, `LightEmission = 1`, re-seeded twice over `0.3 s`.
  - Cold mist (`ParticleEmitter`): soft smoke texture, `Color = #6B93C4`, `LightEmission = 0.1`, `Size = 6–11`, `Transparency 0.45 -> 1`, `Lifetime = 0.6`, `Emit(10)`.
  - 4-point cross-stars (`ParticleEmitter`): crisp thin-armed 4-point star texture, `Color = #E8F8FF`, `LightEmission = 1`, `Size = NumberSequence(0: 0.2, 0.3: 1.8, 1: 0)`, `Lifetime = 0.45–0.6`, `Emit(8)`.

### Camera shake

- **Frost star slam (0.0 s):** Tight vertical thump `0.35` studs decaying over `0.12 s` (Quad Out).
- **Spike eruption (0.5 s):** Crisp crisp-crunch micro-shake `0.25` studs over `0.15 s`.
- **Orb launch (1.1 s):** Tiny directional recoil kick `0.18` studs backward over `0.08 s`.
- **Distant dome burst (1.5 s):** Distance-attenuated thump `0.4` studs (at 35 studs) decaying over `0.18 s`.

### Timing table (seconds, single skill combo)

| t (s) | Event | Action |
|---|---|---|
| 0.00 | Star slam | Starburst `Emit(1)`, overhead frost cloud `Emit(6)`, vertical micro-shake |
| 0.08 | Floor stamp | 8-pt frost star decal scales `16 -> 28`; 0.08 s dark-indigo whip flashes |
| 0.15 | Crescents | Two neon crescent `MeshPart`s spin `720°/s` around waist/floor |
| 0.48 | Spike ring | 8 faceted ice spikes pop up (`Back Out`); `Emit(18)` 6-pt snowflakes + mist |
| 0.80 | Hand charge | Glowing frost orb scales in at hand; spikes begin dissolving into cyan wisps |
| 1.10 | Orb launch | Muzzle starburst `Emit(1)`; projectile launches at `100 studs/s` |
| 1.12–1.40 | Wind tunnel | Spawn 6 concentric spinning wind-swirl `MeshPart` rings along path |
| 1.45 | Dome hit | Impact flash + `PointLight` + outward ice needles + frosted `ForceField` dome |
| 1.55 | Contrast arc | 0.08 s dark-indigo curved arc + 3 frost-lightning `Beam`s |
| 1.65–2.25 | Cold fade | Dome dissolves into cold mist `Emit(10)` + 4-pt cross-stars `Emit(8)` |

### Textures to author (one line each)

1. `fx_frost_star_decal.png` (1024x1024): crisp double-lined 8-point geometric frost seal with subtle frosted inner facets.
2. `fx_frost_cloud_soft.png` (512x512): round stylized painterly cold vapor puff with smooth opaque core and soft edge.
3. `fx_crescent_frost_arc.png` (1024x256): sleek razor-tapered horizontal crescent slash with bright leading edge and wispy icy tail.
4. `fx_wind_ring_helix.png` (1024x256): seamless translucent swirled air-ring band for cylindrical projectile wake meshes.
5. `fx_snowflake_6pt.png` (256x256): crisp geometric 6-point crystalline snowflake sprite on transparent background.
6. `fx_cross_star_4pt.png` (256x256): sharp elongated 4-point twinkle star with bright pinpoint center.
7. `fx_ice_spike_gradient.png` (512x512): faceted crystal height gradient (white-cyan tip, glacial mid-tone, deep cool base) for spike meshes.

## 8. Asura's Path version (Frostmere Frost Kit)

Testing the creator's **Frostmere frost kit** direction: `ref08` is a near-perfect blueprint for Frostmere combat, *Venerable Baize (Drust)*'s frost attacks, and player frost/storm abilities, once tuned from generic anime ice-blue into Asura's Path's **cold mountain ink, carved seal geometry, and frost-petal aesthetic**.

- **Palette swap:**
  - Blinding icy cyan (`#5CA8FF` / `#4A9EFF`) -> **storm and frost `#B7C6CA`** body with **luminous frost glow `#9FD0FF`** edges and snow-white (`#F0F8FF`) hottest tips.
  - Dark-indigo contrast whip (`#361B70`) -> **deep sumi ink `#252B30`** brush flick (ties Frostmere ice directly to the game's ink-and-martial visual language).
  - Geometric star floor decal -> **storm-frost `#B7C6CA` / `#9FD0FF`** seal rings accented with **aged bronze `#877151`** (never green) rim ticks or faint **sacred gold `#FFD27A`** rune nodes on signature casts.
  - Deep cobalt spike bases -> dark slate-ink (`#252B30`) blending up into frost `#B7C6CA` and glowing `#9FD0FF` crystal tips, so spikes pop even against Frostmere's pale snowfields!
- **Motif translation:**
  - **Star floor decal (0.1 s):** Replace generic star polygon with an **octagonal temple seal / lotus-compass frost mandala** with dry-brush calligraphy stroke rings.
  - **Orbiting crescents (0.2–0.4 s):** Crisp frost-ink brush crescents trailing **drifting translucent frost lotus petals** instead of generic dots.
  - **6-point snowflakes & 4-point cross-stars:** Pair delicate snow crystals with fluttering **pale frost-etched paper talismans** (`#B7C6CA` / `#9FD0FF`) spun out by the wind-swirl tunnel.
  - **Overhead frost cloud & cold mist:** Sculpted curling **incense-like freezing mountain mist** (`#B7C6CA`) rather than plain spherical smoke puffs.
  - **Ice spike crown:** Sharp chiselled dark-slate-and-glacier-ice monoliths (`#252B30` base -> `#B7C6CA` -> `#9FD0FF` tip) so every spike reads with stark value contrast on snowy terrain.
- **Boss warning readability (shape and timing, not only colour):**
  - For *Venerable Baize's MeteorPounce* (currently just a flat frost cylinder disc!) or a Frostmere boss frost ring, stamp the **octagonal frost seal decal (`t = 0.0`)** first as a clear, crisp outer boundary with an **inward-closing inner ring + rising frost mist columns** at the perimeter over `0.8 s` before the **8 ice spikes burst upward**. The exact spike radius and detonation moment read cleanly from geometry, height silhouette, and crunching ice-crack audio alone, even in monochrome or on bright snow.

## 9. Fit for Asura's Path

- **Frostmere Player Ability Kit (Best fit):** Direct Q3–Q4 template for a full frost/storm martial kit—Slam (AoE stagger), Spike Crown (zone denial), Wind-Swirl Orb (ranged poke/gap-control), and Frost Dome (detonation finisher).
- **Venerable Baize / Drust Boss Overhaul (Best fit):** Replaces Baize's Q1 flat frost cylinder on *MeteorPounce* with the frost seal decal + faceted ice spike ring + spinning crescents, and upgrades Baize's *Vow Unmade* phase ice-ball cover with the frosted dome + dark ink whip + frost lightning.
- **Player Movement / Dash & Catalyst Attacks (Strong modular fit):** Lift the **cylindrical wind-swirl shock-ring tunnel** directly to upgrade Q0–Q1 player dashes, air-dashes, and *Catalyst* / *WarFan* projectile launches across every region (recolour to jade Qi `#668B7F` / `#5FE0B9` or storm `#B7C6CA`).
- **Boss & Mob Telegraphs (High value):** The crisp double-line floor seal decal (0.1 s) is vastly better than the current 32-bar neon ring in `BossEffects.luau` and stays fast and cheap in multiplayer.

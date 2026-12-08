# ref03: directional haymaker punch (cone telegraph, dark-rimmed vortex charge, manga release frame, cel-shaded blast wave and scorch trench)

Source: `work/vfx-ref/src/ref03.mov`, frames at 10 fps in `work/vfx-ref/frames/ref03/`. Active footage runs 0.0 to 12.6 s inside a centered 16:9 viewport. From 12.7 s onward is an end card and is ignored.

This clip showcases a single long-range directional punch VFX twice on a bright blue-sky mirror-reflective baseplate. Take 1 (0.0 to 5.7 s) shoots from a low side-front angle. A brief black edit transition (5.8 to 7.1 s) cuts to Take 2 (7.2 to 12.6 s), shot from an elevated front-quarter angle looking down the blast corridor. The blue sky and floor reflections are part of the environment, not an always-on effect.

## 1. Distinct effects in this clip

1. **Ground corridor cone telegraph** (Take 1: 0.7 to 2.4 s; Take 2: 7.7 to 9.4 s). Flat tapered wedge outline projected across the floor ahead of the fighter, drawn in crisp dark indigo and bright cobalt-white energy lines.
2. **Dark-rimmed spiral wind charge** (Take 1: 0.8 to 2.4 s; Take 2: 7.8 to 9.4 s). Tilted swirling disc vortex around the fighter made of pitch-black outer ink spirals, electric blue-white inner wind arcs, and jagged black debris flecks pulling inward.
3. **Single-frame manga release impact** (Take 1: 2.5 s; Take 2: 9.5 s). One-frame burst pairing horizontal black speed lines, halftone dot-grid flares, sketchy upward black ink splashes, and a hollow diamond shock core in front of the fist.
4. **Cel-shaded directional blast wave and sonic rings** (Take 1: 2.6 to 3.4 s; Take 2: 9.6 to 10.4 s). High-speed arrowhead plasma cone outlined in pitch-black ink racing down the corridor, punched through upright dark-crested circular shockwave rings, a ribbed helical wind tunnel, and arcing cel-shaded splash geysers.
5. **Ground scorch trench and cooling fissure** (Take 1: 3.5 to 5.3 s; Take 2: 10.5 to 12.2 s). Wide pale-grey floor wake framing a tapered pitch-black scorch line split by a glowing white-violet central beam that cools into a dark char mark while dark ash and blue-white motes drift upward.

## 2. Timeline (10 fps, both camera takes aligned)

| Take 1 (s / frame) | Take 2 (s / frame) | Phase | Effect and short-lived layers |
|---|---|---|---|
| 0.0 to 0.6 (f0 to f6) | 7.2 to 7.6 (f72 to f76) | Idle | Rig stands on reflective baseplate; no VFX yet |
| 0.7 (f7) | 7.7 (f77) | Telegraph start | Tapered floor cone outline shoots forward along the punch path |
| 0.8 to 2.4 (f8 to f24) | 7.8 to 9.4 (f78 to f94) | Charge (1.6 s) | Tilted dark-and-blue spiral vortex builds around fighter; floor cone brightens and fills with inward streaks |
| 2.5 (f25) | 9.5 (f95) | Release impact (1 frame) | Diamond electric shock core, horizontal manga speed lines, halftone patches, and vertical black ink hatches (all 1 frame) |
| 2.6 to 2.9 (f26 to f29) | 9.6 to 9.9 (f96 to f99) | Blast travel (0.4 s) | Black-edged arrowhead plasma cone surges forward through expanding upright sonic rings and translucent air domes |
| 3.0 to 3.5 (f30 to f35) | 10.0 to 10.5 (f100 to f105) | Follow-through plumes | Ribbed helical wind tunnel trails behind; tall white-cyan geyser plumes with thick black ink crests erupt along the lane |
| 3.6 to 4.6 (f36 to f46) | 10.6 to 11.5 (f106 to f115) | Cooling fissure | Wide pale floor wake fades; pitch-black scorch trench holds a bright white-violet central energy crack while dark ink wisps rise |
| 4.7 to 5.4 (f47 to f54) | 11.6 to 12.3 (f116 to f123) | Fade | Central glow extinguishes first, leaving the tapered black floor scorch and sparse floating sparks to fade out |

Layers lasting 1 to 2 frames: the manga speed-line sheet (`2.5 s`, `9.5 s`), the halftone dot-grid bursts (`9.5 s`), the hollow diamond shock core (`2.5 s`, `9.5 s`), and the vertical sketchy black ink hatches behind the fist (`2.5 s`).

## 3. Layers, back to front

### Charge phase (0.8 to 2.4 s / 7.8 to 9.4 s)
1. **Floor cone telegraph:** Flat ground MeshPart/Beam wedge extending roughly 12x character length (~60 studs) ahead of the rig, widening from 3 studs at the feet to 22 studs at the far end. Dark indigo shadow lines `#151236` bordered by bright neon cobalt-violet edges `#4E48FF` -> `#9AC8FF`. Appears rapidly in 0.15 s, pulses brighter as charge peaks, vanishes on impact.
2. **Dark ink spiral vortex:** Custom flat-conical mesh angled ~20 deg forward around the fighter (~4x rig width, ~20 studs across). Matte pitch-black outer ribbon `#0A0E24` spinning rapidly, giving crisp silhouette separation against the bright daytime sky.
3. **Electric inner wind arcs:** Additive cobalt `#3868FF` and ice-white `#EBF6FF` swirling streaks layered inside the dark vortex, spinning faster toward the release frame.
4. **Inward debris and dark shards:** Sharp angular black flakes `#0D1120` and tiny blue-white sparks pulled inward and whipped upward around the fist. Lifetime 0.3 to 0.5 s.

### Release impact frame (2.5 s / 9.5 s)
1. **Horizontal manga speed lines:** Thin parallel dark-navy `#121830` and bright white `#FFFFFF` streaks crossing the entire blast zone horizontally. Lasts 1 frame.
2. **Halftone dot-grid patches and upward ink hatches:** Cluster of bright pale-blue screen-tone dots (`f_009.50`) and spiky vertical black ink strokes behind the impact point (`f_002.50`). Lasts 1 frame.
3. **Hollow diamond shock core:** Bold jagged diamond-ring flash directly ahead of the fist (~3x rig height, ~15 studs). Thick blazing white edge `#FFFFFF`, glowing periwinkle interior `#8A8EFF`, framed by dark outer contrast edges `#151835`. Lasts 1 frame.

### Directional blast wave and aftermath (2.6 to 5.4 s / 9.6 to 12.3 s)
1. **Translucent air domes and ribbed wind tunnel:** Stacked hollow circular rings and dome shells (`#C2DCFF` with `#FFFFFF` spiral highlights, semi-transparent) expanding along the blast axis (~3.5x rig height, 18 studs tall). Expand outward with ease-out over 0.6 s (`f_010.20`).
2. **Arrowhead plasma cone:** Huge tapered conical mesh shooting forward ~14x rig length (~70 studs). Pure white leading ridges `#FFFFFF`, saturated cobalt body `#4B7CFF`, bounded by a sharp **opaque pitch-black cel outline `#0B1020`** (`f_009.60`). Travels the corridor in 0.35 s.
3. **Upright sonic shock rings:** Two to three vertical rings anchored near the fist launch point (`f_002.70`, `f_002.90`), glowing ice-white inside `#EBF6FF` with bold dark-ink upper arches `#0B1020`. Expand over 0.4 s.
4. **Cel-shaded splash plumes:** Tall arcing water-like shock geysers erupting along the lane (`f_003.20`, `f_003.60`), glowing white-cyan `#B8E6FF` under dark curling ink crests `#0D1426`. Peak at 3.2 s and break into drifting black ink ribbons rising high into the sky (`f_004.20`).
5. **Ground dust wake and scorch trench:** Wide fan-shaped pale smoke sheet `#C8D0DC` swept sideways off the path (`f_010.60`), revealing a long tapered pitch-black scorch strip `#080A14` split by a bright glowing white-violet central energy beam `#FFFFFF` / `#6C5CFF`. The central glow fades out by 4.7 s / 11.6 s; the dark trench and sparse rising dark ash + glowing blue-white specks linger another 0.7 s.

## 4. Screen and camera

- **Impact frame:** World-space manga impact frame at `2.5 s` / `9.5 s` (horizontal speed lines, halftone dot flares, jagged diamond burst, and black ink splashes). Does not black out the viewport; the daytime blue sky stays visible behind the shockwave.
- **Flash frames:** Localized bright white core on `2.5 to 2.7 s` (`9.5 to 9.7 s`) with subtle Bloom lift; no full-screen solid white or solid black impact cut. (The black screen at `5.8 to 7.1 s` is a video editing fade between the two showcase camera angles.)
- **Camera motion:** Locked showcase camera during each take. Subtle post-edit shake/vibration hits on the release boom (`2.5 to 3.0 s` and `9.5 to 10.0 s`) while the blast tunnel surges past.
- **Vignette and grading:** Soft dark vignette around the 16:9 viewport edges keeps the bright daytime blue-white energy popping.

## 5. Sound

This clip contains full combat sound effects and shouted voice cues, synchronized to both camera takes:
- **Charge (`0.7 to 2.4 s` and `7.7 to 9.4 s`):** Low rising wind-suction rumble layered with crisp electric crackle as the vortex tightens, topped by a shouted battle line timed to finish just before release.
- **Release impact (`2.5 s` and `9.5 s`):** Heavy thunderous sub-bass boom paired with a sharp whip-crack air cannon blast right on the single-frame diamond flash.
- **Follow-through (`2.8 to 4.8 s` and `9.8 to 11.8 s`):** Heavy tumbling rock and rubble clatter mixed with a receding low wind roar as the plumes break apart and the scorch trench cools.

## 6. Why it reads well

1. **Black ink outlines make bright VFX work in full daylight:** Against a bright blue sky and reflective floor, ordinary additive white-blue particles would wash out completely. Wrapping every charge spiral, blast cone edge, sonic ring, and geyser crest in opaque pitch-black `#0A0E24` keeps every silhouette razor-sharp.
2. **Floor corridor telegraph shows exact danger space:** Projecting the tapered floor cone 1.7 seconds before impact tells every viewer exactly how wide and how far the punch will travel, making the eventual blast feel earned and readable.
3. **One-frame manga release punch bridges charge to blast:** Dropping horizontal speed lines, halftone dots, and a hollow diamond flash for a single frame (`2.5 s` / `9.5 s`) snaps the eye from spinning suction into explosive forward velocity.
4. **Two-stage cooling aftermath sells lingering force:** Extinguishing the bright white-violet central crack (`11.6 s`) while keeping the dark floor scorch and floating ash motes visible for another second makes the ground look genuinely burned rather than simply hiding a model.
5. **Contrast between tight spin and long linear wake:** Compressing all energy into a tilted tight disc around the fighter during charge and then throwing it 60+ studs straight forward maximizes directional impact.

## 7. Roblox recreation recipe

Scale assumes a 5-stud character. Blast corridor is 60 studs long and 20 studs wide at the far mouth.

### Objects and settings
- **Floor cone telegraph (2 Beams or flat wedge MeshPart at `Y + 0.1`):** Tapered plane (`60` studs long, `3` studs near, `22` studs far) with scrolling `Texture` / `SurfaceGui` or dual edge `Beams` (`Width0 = 0.5`, `Width1 = 1.2`, `Color = #4E48FF -> #9AC8FF`, `LightEmission = 1`) over a dark indigo floor `Decal` (`Color3 = #151236`, `Transparency = 0.35 -> 1`). Tween length `0.1 -> 1.0` over 0.15 s at start; ramp brightness up over 1.5 s; destroy on release.
- **Spiraling charge vortex (2 nested Blender MeshParts tilted 20 deg forward):**
  - Outer ink spiral mesh (`20 x 4 x 20` studs), `Material = SmoothPlastic`, `Color = #0A0E24`, `Transparency = 0.1` with sharp cutout spiral alpha texture. Spin Y at `720 deg/s`, scale `0.3 -> 1.0` over 0.4 s, snap to `0` on release.
  - Inner glow spiral mesh (`18 x 4.5 x 18` studs), `Material = Neon`, `Color = #3868FF` to `#EBF6FF`, UV scroll speed `5`, spin Y at `900 deg/s`.
  - Inward debris `ParticleEmitter`: `Rate = 35`, `Speed = -18` (pull inward from ring or burst outward with `Drag = 8`), `Color = #0D1120`, `LightEmission = 0`, `Size = 0.8 -> 0.2`, `Lifetime = 0.35`.
- **Single-frame manga release burst (MeshParts + Billboard/ParticleEmitter, active 0.05 s):**
  - Jagged diamond ring MeshPart (`15 x 12 x 2` studs), `Material = Neon`, `Color = #FFFFFF`, inner fill `#8A8EFF`. Show for 0.05 s then destroy.
  - Horizontal speed-line plane MeshPart (`45 x 14 x 0.1` studs) aligned to blast axis with parallel dark-and-white line alpha texture (`LightInfluence = 0`). Show for 0.05 s.
  - Halftone flare `ParticleEmitter`: `Emit(6)`, `Lifetime = 0.06`, `Size = 8`, `LightEmission = 0.6`.
- **Arrowhead blast cone & ribbed wind tunnel (MeshParts):**
  - Inner plasma cone (`65 x 14 x 14` studs), `Material = Neon`, `Color = #5E90FF`, scrolling white streak texture; outer slightly larger shell (`66 x 15 x 15` studs), inverted normals or cutout cel-rim texture in `#0B1020`, `LightEmission = 0`. Tween length `0.1 -> 1.0` over 0.18 s (Expo Out), fade `Transparency` to `1` over 0.35 s.
  - Three upright sonic ring MeshParts spaced at 4, 14, 26 studs along the corridor: expand diameter `6 -> 22` studs over 0.4 s, `Transparency = 0.1 -> 1`, inner edge `#EBF6FF`, outer crest `#0B1020`.
  - Helical tunnel cylinder MeshPart (`50 x 16 x 16` studs) with spiraling white-cyan ring texture (`#C2DCFF`), rotate along forward axis at `480 deg/s` while expanding radius `0.8 -> 1.35` and fading over 0.65 s.
- **Cel-shaded splash geysers (ParticleEmitter with 4x4 flipbook or 4 curved arc MeshParts):** Spawn along corridor at 12, 24, 38 studs staggered by 0.05 s; white-cyan glow base `#B8E6FF` under dark ink crest `#0D1426`. Rise `16` studs in 0.25 s, break into rising thin black ink `ParticleEmitter` ribbons (`Speed = 12 to 20` upward, `Drag = 3`, `Lifetime = 0.9`, `Color = #0D1426`, `LightEmission = 0`).
- **Floor scorch trench & cooling crack (2 ground Decals/MeshParts + ParticleEmitter):**
  - Tapered scorch plane (`62 x 10` studs), dark char texture `#080A14`, `Transparency = 0.1`, hold 1.6 s then tween to `1` over 0.7 s.
  - Central energy `Beam` (`60` studs long, `Width0 = 2.2`, `Width1 = 0.4`, `Color = #FFFFFF -> #6C5CFF`, `LightEmission = 1`). Hold 0.9 s, tween `Width` to `0` and `Transparency` to `1` over 0.6 s.
  - Lingering motes `ParticleEmitter` along trench: `Rate = 40` for 1.5 s, `Speed = 3 to 7` upward, `Size = 0.25 -> 0.05`, alternating `#0B0E18` ash and `#B8E4FF` glowing sparks (`Lifetime = 1.2`).
- **PointLight:** Attached to moving blast nose (`Color = #6E9BFF`, `Brightness = 5`, `Range = 32`), fading to `0` by 0.6 s post-release.

### Camera shake
- **Charge (`0.8 to 2.4 s`):** Low rising tremor from `0.05` to `0.2` studs at `20 Hz`, slight FOV pull-in `-4 deg` to build tension.
- **Release (`2.5 s`):** Sharp 0.06 s hitstop, instant FOV punch `+10 deg` (back to normal over 0.35 s), heavy directional recoil shake `1.1` studs decaying over `0.45 s`.

### Timing table (seconds, from move start)

| t (s) | Event | Action |
|---|---|---|
| 0.00 | Wind-up | Play rig stance animation |
| 0.70 | Telegraph | Extend floor cone wedge over 0.15 s |
| 0.80 | Charge vortex | Spawn dark and blue spiral meshes, inward shards, rising tremor and FOV pull-in |
| 2.40 | Peak charge | Tighten vortex scale slightly, ramp telegraph line brightness |
| 2.50 | Release frame | 0.06 s hitstop; pop diamond shock core, horizontal speed lines, halftone flares, ink hatches (0.05 s) |
| 2.56 | Blast launch | Fire arrowhead cone, upright sonic rings, helical wind tunnel, PointLight, FOV punch, heavy shake |
| 2.90 | Splash plumes | Spawn cel-shaded geysers along corridor, release rising ink ribbons |
| 3.50 | Aftermath wake | Fade blast meshes, reveal wide dust wake, black scorch trench, glowing central crack, floating motes |
| 4.60 | Crack cools | Extinguish central glowing Beam over 0.4 s |
| 5.30 | Cleanup | Fade black scorch trench and stop lingering motes |

### Textures to author (one line each)
1. **Cone telegraph wedge:** Tapered geometric corridor outline with jagged inner energy cracks, 512 x 1024.
2. **Dark ink spiral ring:** High-contrast black brush swirl with torn outer edges, 512 x 512, alpha.
3. **Manga speed-line sheet:** Dense uneven horizontal black and white streaks, 1024 x 256.
4. **Halftone dot flare:** Soft radial burst broken into comic dot grid, 256 x 256.
5. **Cel-rimmed plasma cone:** Seamless forward energy streaks bounded by bold dark ink edge bands, 1024 x 512.
6. **Cel splash geyser flipbook (4x4):** Arcing white-bright energy crest capped with thick black ink stroke, 1024 x 1024.
7. **Scorch trench char:** Tapered cracked black burn scar with feathered sides, 256 x 1024.
8. **Drifting ink wisp:** Curved tapered black brush ribbon for post-blast rising debris, 256 x 64.

## 8. Asura's Path version

- **Palette mapping:**
  - Every pitch-black cel outline, charge spiral, splash crest, and floor scorch uses sumi ink `#252B30` (rich dark charcoal-ink, keeping crisp daylight readability in sunlit temple courtyards).
  - Blue-white storm energy maps to storm and frost `#B7C6CA` (`#9FD0FF` glow) for wind/thunder martial arts, or jade Qi `#668B7F` (`#5FE0B9` glow) for palm-strike Qi cannons, or asura crimson `#9E4041` (`#FF3B4E` glow) with ember `#D18A56` / `#FFB066` cooling cracks for boss wrath slams.
  - Floor corridor telegraph frame uses **aged bronze `#877151`** outer boundary lines with `#252B30` ink-seal markings and a filling inner progress wash, never glowing neon purple.
- **Motif integration:**
  - Turn the generic cone telegraph into a **calligraphy talisman scroll carpet** unrolling rapidly down the strike lane, edged in aged bronze `#877151` and ink seal lines.
  - Replace the halftone comic dot patch on the 1-frame release with **radial sumi ink-splatter dots** and crisp dry-brush stroke lines.
  - Style the upright sonic shock rings as **ringing temple-bell acoustic waves** with brief `#FFD27A` sacred gold or `#877151` bronze rim glints, and swap the lingering ash flecks for **incense smoke coils** and **scorched lotus petals** rising out of the cracked stone trench.
- **Boss warning readability:** This clip already has an ideal boss-warning backbone. Keep the **1.6 s tapered ground corridor shape** and add a **bright inner fill bar advancing from the boss's feet to the cone tip** as the charge completes. Players immediately read both the exact hitbox boundary (by geometry) and the exact release moment (when the fill reaches the tip and the vortex contracts) without depending on hue.

## 9. Fit

- **Boss line attack / heavy palm cannon / arena cleave:** Best fit. The long floor telegraph, distinct charge build, cel-ink daylight readability, and cooling ground scar make it a benchmark for large telegraphed boss attacks.
- **Player heavy charged finisher or Qi wave:** Strong fit at half scale (25 to 30 stud corridor, 0.7 s charge).
- **Ultimate strike:** Good fit as a directional beam finisher.
- **Light melee or dash:** Not a fit. Charge duration and corridor footprint are too large.

## Measured (confirmed by eye)

- Active footage runs 0.0 to 12.6 s at 10 fps inside a 16:9 viewport (Take 1: 0.0 to 5.7 s; black video transition: 5.8 to 7.1 s; Take 2: 7.2 to 12.6 s); 12.7 s onward is an end card.
- Confirmed sky/water-blue backdrop (`#3993D4` / `#4388D0` measured earlier is the daytime sky and mirror floor, not an active effect).
- Confirmed bright white shock core (`#F7FCFE` / `#EDF4F6`) appearing at release (`2.5 s` / `9.5 s`) and carrying down the blast corridor (`2.6 to 3.4 s` and `9.6 to 10.4 s`), plus dark ground scorch streaks (`#080A14`) lingering low across the frame after `3.6 s` and `10.6 s`.

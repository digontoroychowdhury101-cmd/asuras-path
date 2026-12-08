# ref07: Magenta-to-electric-blue greatsword dash, pillar, and explosion

**Source:** Full video with audio (`ref07`), `ref07_overview.jpg`, full cycle 1 at 10 fps (`f_000.80.jpg` to `f_005.00.jpg`, `f_005.20.jpg`), plus sub-frame cross-checks on cycles 2 and 3 (`f_008.30.jpg`, `f_008.40.jpg`, `f_013.40.jpg`, `f_013.50.jpg`). Overlay text, Studio chrome, corner logos, and the 16.8–20.3 s end card are ignored.

**Check against orchestrator notes:** Confirmed, with one structural finding: the clip plays **one complete ~4.4 s greatsword skill looped three times** (`1.0–5.2 s`, `6.5–10.7 s`, `11.6–15.8 s`) on a locked daytime horizon arena. Each pass flows through a 1-frame magenta-white horizontal dash cone, a swirling magenta flame pillar, a 1-frame cyan-white flash burst, a dark royal-blue vortex explosion dome with bright cyan slash arcs and twin deep-indigo wing ribbons, and a sustained electric-blue lightning and blade-flame finish with billowing ground dust clouds.

## 1. Distinct effects seen (single ~4.4 s skill cycle, 0.8–5.2 s)

1. **Magenta-white horizontal dash cone (1.1 s, frame 11).**
   - Kind: Gap-closer lunge burst. From a crouched greatsword stance (0.8–1.0 s), the fighter blasts rightward inside a huge feathered white-core, hot-magenta air cone (~5x character length) while turning into a flat grey silhouette for 1 frame.
2. **Skid dust and rising magenta vortex (1.2 to 1.6 s, frames 12 to 16).**
   - Kind: Brake and sword-hoist transition. Chunky tan-grey dust puffs billow behind the character as curved hot-magenta flame arcs and small dark-crimson embers spiral around the raised greatsword.
3. **Vertical magenta flame pillar (1.7 to 2.7 s, frames 17 to 27).**
   - Kind: Sustained charge pillar. The character holds the greatsword vertically overhead as a roaring magenta-pink flame column (~4x character height) with dark maroon-ink wisps inside and crisp vertical white-pink light streaks builds around the blade over a pulsing ground dust ring.
4. **Cyan-white impact flash burst (2.8 s, frame 28).**
   - Kind: Polarity-flip detonation frame. A blinding white-cyan starburst (~5x character width) with a cobalt outer halo blows out the center for 1 frame, briefly tinting the surrounding arena cool blue while the last magenta sparks scatter at the top edge.
5. **Dark royal-blue explosion dome and cyan slash arcs (2.9 to 3.1 s; sub-frames also seen at 8.3–8.4 s and 13.4–13.5 s).**
   - Kind: Heavy dark-energy blast sphere. A dense, turbulent midnight-indigo and royal-blue smoke sphere (~5–6x character width) engulfs the character, cut through by fast swirling white-cyan curved slash arcs and a crackling inner energy shell.
6. **Deep-indigo crescent wing burst (3.2 to 3.3 s, frames 32 to 33).**
   - Kind: Shockwave break-out ribbons. As the dark sphere opens, two wide sweeping midnight-blue crescent arcs (~5x character width) flare symmetrically left and right like curved blades or wings.
7. **Electric-blue blade aura, ground lightning, and radial dust wave (3.4 to 5.2 s, frames 34 to 52).**
   - Kind: Lingering elemental buff and settle. Jagged white-cyan lightning bolts and rising electric-blue flames crackle around the feet and lick up the vertical greatsword (~3x character height) while wide billowing tan-grey dust clouds roll radially outward along the ground. Lightning and dust fade cleanly by 4.6 s; small blue wisps cling to the blade until 5.0–5.2 s.

## 2. Timeline (10 fps, cycle 1; repeats at +5.5 s and +10.6 s)

| Time (s) | Frames | Phase | Event | Short-lived layers (1–2 frames) |
|---|---|---|---|---|
| 0.8–1.0 | 8–10 | Anticipation | Character crouches low, greatsword angled behind | — |
| 1.1 | 11 | Release (dash) | Horizontal white-magenta speed cone; grey character silhouette | **1 frame** dash cone & silhouette |
| 1.2–1.6 | 12–16 | Skid & hoist | Rear dust trail; magenta flame spiral wraps raising blade | — |
| 1.7–2.5 | 17–25 | Charge hold | Vertical magenta flame pillar + dark ink wisps + ground dust | Vertical pink light streaks flash **1–2 frames** (1.9–2.0 s) |
| 2.6–2.7 | 26–27 | Charge peak | Pillar narrows tight onto blade; vertical neon-pink rays spike | **2 frames** tightening spike |
| 2.8 | 28 | Impact | Blinding cyan-white starburst + cool blue arena wash | **1 frame** flash burst & scene tint |
| 2.9–3.1 | 29–31 | Explosion hold | Dense dark-indigo smoke dome + swirling white-cyan arcs | Inner cyan shell & slash arcs live **1–2 frames** |
| 3.2–3.3 | 32–33 | Break-out | Twin deep-indigo crescent wing ribbons flare left & right | **2 frames** dark wing ribbons |
| 3.4–4.2 | 34–42 | Follow-through | Ground lightning arcs + electric-blue blade flames + expanding dust ring | Individual lightning zaps swap every **1–2 frames** |
| 4.3–5.2 | 43–52 | Fade | Dust puffs drift out and fade (4.6 s); faint blue blade wisps end (5.2 s) | — |

## 3. Layers, back to front

### Effect A: Horizontal dash cone & magenta flame pillar (1.1–2.7 s)
1. **Daytime arena backdrop:** Cool slate-blue floor (`#324A63`) under a bright cyan sky (`#78C4F0`) with white clouds—effects must read cleanly in full daylight, not just dark arenas.
2. **Ground dust clouds:** Soft stylized layered smoke puffs, warm tan-brown (`#8B7E74`) shadowed cool grey (`#4E4A4E`), rim-tinted pink near the pillar (`#A86E82`). Non-glowing opaque-to-soft alpha. Spreads ~3–4x character width. Drifts backward on skid (1.2–1.5 s) then expands slowly outward. Lifetime 0.8–1.2 s.
3. **Dash shock cone (1.1 s):** Horizontal feathered cone mesh/billboard aimed forward. Blinding white core (`#FFF0FA`), electric magenta edge (`#E632D8`), additive glow. Length ~5x character height, height ~2.5x. Appears at full velocity and snaps off. Lifetime 0.1 s (1 frame).
4. **Magenta flame pillar & swirl arcs:** Layered rising stylized flame strips + curved slash spirals around the sword. Saturated hot magenta (`#FF1EA8`), deep rose outer edge (`#C9106E`), white-pink core (`#FFA8DC`), additive. Height ~4x character, width ~2–2.5x. Fast upward scroll + gentle helical twist. Lifetime 1.5 s.
5. **Dark maroon-ink wisps & embers:** Small dark negative smoke curls (`#4A0D2E`, non-additive) nested inside the bright pink pillar plus tiny drifting bright pink spark dots (`#FF54C8`). Lifetime 0.3–0.6 s.
6. **Vertical light needles (1.9–2.0 s, 2.6–2.7 s):** Thin vertical white-pink flare lines (`#FFD1F0`) shooting up beside the blade. Lifetime 0.1–0.2 s.

### Effect B: Dark royal-blue explosion dome & electric-blue finish (2.8–5.2 s)
1. **Cyan-white impact flash & blue wash (2.8 s):** Radial starburst core (`#D8FFFF`) with electric royal-blue outer halo (`#1F5EFF`), additive, plus brief blue lighting bounce across the floor (`#2340A8`). ~5x character width. Lifetime 0.1 s (1 frame).
2. **Billowing radial dust ring (2.9–4.6 s):** Wide ring of opaque stylized chunky dust clouds (`#8D7C6E` warm lit tops, `#4B474B` cool bases), lit pale cyan-blue (`#5C8FD6`) on the faces pointing inward toward the lightning. Expands from ~3x to ~8x character width with smooth ease-out. Lifetime 1.5 s.
3. **Dark indigo-blue explosion dome (2.9–3.1 s):** Dense layered dark smoke/energy sphere. Deep midnight blue (`#08104F`) and dark royal cobalt (`#1630D4`), non-additive dark core with glowing cobalt rim. ~5–6x character width. Rapidly inflates then dissolves outward. Lifetime 0.3 s.
4. **Swirling cyan slash arcs & energy shell (2.9–3.1 s):** Curved tapered anime crescents spinning inside/around the dark sphere (`#96F2FF` core, `#2076FF` rim, additive). ~3.5–4.5x character width. High-speed orbital swipe. Lifetime 0.1–0.2 s.
5. **Twin dark-indigo wing ribbons (3.2–3.3 s):** Two bold dark-navy curved tapered slash meshes (`#0C1A8A`, dark silhouette against bright sky!) sweeping symmetrically outward left and right. Span ~5x character width. Fast ease-out flare. Lifetime 0.2 s.
6. **Electric-blue blade flames & ground lightning (3.4–5.0 s):** Tight vertical cyan-blue flame licks (`#267CFF` outer, `#CCF6FF` core, additive) hugging the blade + jagged branching lightning arcs (`#D8FAFF` core, `#1F6EFF` glow) dancing around the character's feet and knees. Width ~2.5x at base, height ~3.5x up the sword. Rapid jittering re-seed every 1–2 frames, tapering off smoothly to 5.0 s.

## 4. Screen and camera

- **Camera framing:** Static mid-wide third-person camera throughout all three cycles—no cuts, no zooms, no orbiting. This proves the VFX read purely from world-space silhouette, contrast, and motion.
- **Flash frames:** One single-frame bright cyan-white detonation flash (2.8 s) that briefly washes the surrounding water/ground plane in cobalt light; one single-frame white-magenta dash cone (1.1 s) that drops the character to a flat silhouette.
- **Speed lines:** Localized to the horizontal dash cone at 1.1 s (no full-screen UI speed lines).
- **Shake and hitstop:** Subtle impact micro-jolt on the 2.8 s blue detonation; no heavy camera tumble and no multi-frame hitstop.

## 5. Sound

- **What is in the clip:** No standalone in-game sword or VFX sound effects are audible. From 0.0 to 6.0 s there is an English dramatic voiceover over a rising ambient synth pad; at 6.0 s a heavy bass-driven electronic track drops and plays through cycles 2 and 3.
- **What Asura's Path needs:** Four distinct SFX beats per cycle—a sharp wind-rip whoosh on the 1.1 s dash cone, a rising resonant flame hum + low rumble during the 1.7–2.7 s vertical blade charge, a crisp sub-bass thunder crack + metallic ring on the 2.8 s polarity flip, and crackling arcs + settling wind hiss through the 3.4–4.6 s blue aftermath.

## 6. Why it reads well

1. **Dark-against-bright daylight discipline.** Because the arena is bright daylight with a pale cyan sky, the artist pairs bright additive cores (`#FFF0FA`, `#CCF6FF`) with **dark opaque/subtractive volumes**—maroon wisps in the magenta pillar, a dense midnight-blue smoke dome (`#08104F`), and deep-indigo wing ribbons (`#0C1A8A`) that cut sharply against the clouds.
2. **Warm-to-cool polarity flip sells the climax.** Spending 1.6 s in hot magenta (`#FF1EA8`) trains the eye on warm energy so the instant 1-frame snap to freezing cyan-white and dark cobalt (`#D8FFFF` / `#08104F`) feels like a massive physical discharge even without camera cuts.
3. **Grounded dust clouds sell weight.** Soft, opaque tan-grey dust billows (`#8D7C6E`) hug the floor during the skid, charge, and detonation, catching bounced pink then blue light from the VFX above. That anchors floating magic particles to real physical force.
4. **Clear silhouette hierarchy on a static camera.** Every phase has a distinct silhouette: horizontal spear cone (1.1 s) -> tall narrow flame column (2.0 s) -> wide dark sphere (3.0 s) -> winged flare (3.2 s) -> jagged ground sparks + glowing vertical blade (3.8 s). You can read the move state from across the arena.
5. **Restrained lingering tail.** Instead of cutting off dead at 3.5 s, crackling foot arcs and small blue blade flames decay naturally over 1.5 s while dust rolls away, making the skill feel complete in real gameplay.

## 7. Roblox recreation recipe

Scale assumes a 5-stud character wielding a ~10-stud heavy weapon (Odachi / Guandao / Greatsword).

### Core instances and settings

- **Dash Cone (`MeshPart`, Neon):** Flared feathered cone mesh (`Size = (10, 10, 24)`), `Color = #E632D8`, `Transparency = 0.15`, nested inner white cone (`Size = (6, 6, 20)`, `Color = #FFF0FA`). Spawn aligned to lunge vector, hold `0.06 s`, tween `Transparency -> 1` and scale Z `1.0 -> 1.4` over `0.08 s`. Add temporary character `Highlight` (`FillColor = #52565E`, `FillTransparency = 0`, `OutlineTransparency = 1`) for `0.07 s`.
- **Magenta Blade Pillar (`ParticleEmitter` + `MeshPart` swirl):**
  - Swirl mesh: helical ribbon `MeshPart` (`Size = (9, 18, 9)`), scrolling flame texture, `Color = #FF1EA8`, spinning `300°/s`.
  - Flame emitter on blade attachments: `Lifetime = 0.35–0.5`, `Speed = 12–22`, `Rate = 50`, `Size = NumberSequence(0: 1.8, 0.5: 2.6, 1: 0.4)`, `LightEmission = 0.85`, `Color = ColorSequence(#FFA8DC, #FF1EA8, #C9106E)`.
  - Dark ink wisps (`ParticleEmitter`, non-glowing): `LightEmission = 0`, `Color = #4A0D2E`, `Rate = 18`, `Size = 1.5–2.8`, `Transparency = NumberSequence(0: 0.35, 1: 1)`, `Lifetime = 0.4`.
  - Vertical light needles (`ParticleEmitter` with `VelocityParallel` orientation): `Rate = 12`, `Speed = 35`, `Size = 0.3`, `Squash = NumberSequence(-2.5)`, `Color = #FFD1F0`, `LightEmission = 1`, `Lifetime = 0.15`.
- **Detonation Flash & Dark-Blue Dome (2.8–3.3 s):**
  - 1-frame flash: `BillboardGui` or `ParticleEmitter` single emit starburst (`Size = 22`, `Color = #D8FFFF`, `LightEmission = 1`, `Lifetime = 0.1`) + `PointLight` (`Color = #1F5EFF`, `Brightness = 8`, `Range = 45`, tween to `0` over `0.25 s`) + brief `ColorCorrection` tint `#9FD0FF` (`Brightness = 0.12` for `0.06 s`).
  - Dark explosion dome: 2 concentric inverted-normal / layered `MeshPart` spheres (`Size = (6, 6, 6) -> (28, 28, 28)` over `0.22 s`, Quad Out) with scrolling turbulent smoke alpha texture, `Material = SmoothPlastic` / unlit `SurfaceAppearance`, `Color = #08104F` inner and `#1630D4` outer, `Transparency 0.15 -> 1` by `0.35 s`.
  - Cyan slash arcs: 3 tilted crescent `MeshPart`s (`Size = (18, 2, 18)`, `Material = Neon`, `Color = #96F2FF`), rapid rotation `540°/s`, `Lifetime = 0.18 s`.
  - Twin dark-indigo wing ribbons: 2 mirrored curved wing-crescent `MeshPart`s (`Size = (12, 5, 4) -> (26, 9, 6)`), `Color = #0C1A8A`, `Material = SmoothPlastic`, `Transparency 0.1 -> 1` over `0.22 s`.
- **Electric-Blue Lightning & Blade Aura (3.4–5.0 s):**
  - Ground lightning (`Beam`, pool of 6): `Color = ColorSequence(#CCF6FF, #267CFF)`, `Width0 = 0.6`, `Width1 = 0.15`, `LightEmission = 1`, `Segments = 8`, jagged zigzag texture, re-seeded around a 6-stud ground radius every `0.07 s` for `1.1 s`.
  - Blade flames (`ParticleEmitter` along sword edge): `Rate = 35` ramping down to `0` over `1.4 s`, `Speed = 6–14`, `Size = 1.0–1.8`, `Color = #CCF6FF -> #267CFF`, `LightEmission = 1`, `Lifetime = 0.3`.
- **Billowing Ground Dust Ring (`ParticleEmitter`):**
  - 4x4 stylized anime dust flipbook, `LightEmission = 0`, `LightInfluence = 0.85` (so it catches the pink and blue `PointLight`!), `Color = ColorSequence(#8D7C6E, #5C5658)`, `Speed = 14–26` (radial ring), `Drag = 4.5`, `Size = NumberSequence(0: 2.0, 0.4: 4.8, 1: 6.2)`, `Transparency = NumberSequence(0: 0.2, 0.7: 0.45, 1: 1)`, `Lifetime = 1.1–1.5`, `Emit(26)` on detonation and `Emit(10)` on dash skid.

### Camera shake

- **Dash cone (1.1 s):** Quick horizontal directional kick `0.45` studs along dash direction, decay `0.12 s`.
- **Magenta charge (1.7–2.7 s):** Gentle rising vibration `0.08 -> 0.18` at `16 Hz` to signal building pressure.
- **Blue detonation (2.8 s):** Sharp punch `0.85` studs decaying over `0.25 s` (Expo Out), subtle FOV kick `70 -> 76 -> 70` over `0.22 s`.
- **Aftermath (3.4–4.6 s):** Soft trailing rumble `0.12 -> 0` over `0.6 s`.

### Timing table (seconds, single skill cast)

| t (s) | Event | Action |
|---|---|---|
| 0.00 | Windup | Crouch stance, weapon angled back |
| 0.25 | Dash release | Spawn magenta-white dash cone + grey character `Highlight` (0.07 s) |
| 0.35 | Skid & hoist | `Emit(10)` tan dust behind feet; start helical magenta flame swirl |
| 0.85 | Charge pillar | Vertical magenta flame pillar + dark maroon wisps + vertical pink needles |
| 1.80 | Charge peak | Pillar tightens on blade; shake peaks at `0.18`; pink `PointLight` surges |
| 1.95 | Polarity flip | Kill magenta emitters; 1-frame cyan-white flash + blue `PointLight` + camera punch |
| 2.00 | Dark dome | Expand dark-indigo smoke dome + spinning cyan slash arcs + `Emit(26)` radial dust |
| 2.30 | Wing break | Spawn twin dark-indigo crescent wing ribbons flaring left & right |
| 2.45 | Electric aura | Start ground lightning `Beam` pool + electric-blue blade flame emitter |
| 3.45 | Taper | Stop ground lightning; ramp blade flame `Rate` down to 0 |
| 4.20 | Clean end | Final wisps and dust puffs finish fading |

### Textures to author (one line each)

1. `fx_dash_cone_feathered.png` (1024x512): stretched horizontal wind-cone alpha strip with streaky jagged trailing feathers.
2. `fx_flame_pillar_stylized.png` (512x1024): vertical seamless painterly flame ribbons with sharp torn edges for pillar & blade wrap.
3. `fx_smoke_dome_turbulent.png` (1024x1024): high-contrast swirling dark cloud mask for the spherical explosion shell.
4. `fx_crescent_wing_blade.png` (1024x256): sharp tapered curved wing/crescent silhouette with notched inner tail.
5. `fx_lightning_jagged_arc.png` (512x128): branching white-core electric bolt strip with crisp forked tendrils.
6. `fx_dust_puff_4x4.png` (1024x1024): 4x4 flipbook of chunky cel-shaded ground dust puffs with crisp lit tops and flat-shaded bases.

## 8. Asura's Path version

`ref07`'s signature trick—**a warm-to-cool polarity flip plus dark opaque shapes that read cleanly in bright daylight**—is gold for Asura's Path's outdoor temples, cliffs, and bridges.

- **Palette swap:**
  - Magenta charge & dash cone -> **asura crimson `#9E4041`** with **hot crimson glow `#FF3B4E`** and pale rose-gold core (`#FFD27A` glint at peak).
  - Dark maroon wisps & dark-indigo explosion dome/wings -> **deep sumi ink `#252B30`** (with subtle `#14191D` inner core) so the blast reads as **ink-and-storm wrath** instead of superhero blue.
  - Electric cyan-blue lightning & blade aura -> **storm and frost `#B7C6CA`** with **storm-blue glow `#9FD0FF`** (or **jade Qi `#668B7F` / `#5FE0B9`** for a martial Qi variant).
  - Ground dust clouds -> warm temple-earth / aged bronze dust (`#877151` base fading to dusty `#B7C6CA`, never green).
- **Motif translation:**
  - **Dash cone (1.1 s):** Dry-brush crimson-and-ink wind cone trailing loose **paper talismans** (`#FFD27A` seal edges) whipped up in the fighter's wake.
  - **Vertical charge pillar (1.7–2.7 s):** Crimson flame and curling **incense smoke** (`#B7C6CA`) spiraling up an Odachi or Guandao, accented by a faint **bronze seal ring** (`#877151`) under the feet.
  - **Dark explosion dome & twin wing arcs (2.9–3.3 s):** A sudden **sumi-ink calligraphy splash dome (`#252B30`)** torn open by razor-thin storm-lightning brush slashes (`#9FD0FF`) and twin ink-stroke wing crescents, accompanied by a **temple bell resonance**.
  - **Aftermath blade aura (3.4–5.0 s):** Crackling pale-storm lightning and curling ink embers clinging to the weapon edge while temple dust rolls outward.
- **Boss warning readability (shape and timing, not only colour):**
  - If adapted for a boss perilous move, the **crouch + dash cone** telegraphs the lunge line with a crisp ground brush-lane whose width matches the hitbox, and the **1.0 s vertical blade-charge pillar** acts as a clear vertical silhouette warning before the radial dome blast—paired with a rising ring contracting inward to the blade base and a rising bell/hum pitch so players know the exact detonation timing from shape and rhythm alone, even without colour.

## 9. Fit for Asura's Path

- **Heavy Weapon Arts (Best fit):** Directly solves the missing bespoke VFX for *Odachi "ground-shattering" art*, *Heaven-Piercing Guandao*, and *Calamity Bone Cleaver*—the dash-in -> vertical charge -> dark explosion -> lingering weapon buff is a textbook heavy weapon art.
- **Boss Two-Beat Signature Moves (Strong fit):** Great template for *Twin Sentinels (Zhao's LightningSpear / ThunderQuickstep)* using the dash cone + storm-blue explosion/lightning, or *Grandmaster Shen's GuandaoSkyfall / RendingArc* using crimson-to-ink polarity contrast.
- **Elemental Weapon Buff / Stance Swap (Strong fit):** The 1.7–5.0 s vertical blade charge into lingering electric-blue blade flames works directly as an elemental weapon infusion or stance activation.
- **Daylight Combat Reference (Universal value):** Its dark-smoke dome and chunky lit ground dust are the exact standard Asura's Path needs so VFX stay readable on bright outdoor terrain like Bellwood and Frostmere.

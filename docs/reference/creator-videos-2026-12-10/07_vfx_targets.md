# 07 VFX targets: creator reference videos, 10 Dec 2026

Watcher: Opus. Owners: `styl-vfx`, Combat Systems, and the boss owners. Linked from `docs/reference/creator-videos-2026-12-10/INDEX.md`.
Frames, sheets, bursts and audio: `C:/Users/disha/Downloads/asura-creator-videos/07_vfx_targets/`.

The creator's notes:
- V15, `v15044gf0000db9csfvog65js19kdteg.mov`: "more vfx examples"
- V12, `v12044gd0000dcbn6vfog65mb29aboe0.mov`: "more vfx this is what we need in our game"
- V24, `v24044gl0000dc5em3nog65u1pmq59b0.mov`: "vfx we need"

| Video | Probe | What it is |
|---|---|---|
| V15 | 20.83 s, 29 fps, 604 frames, 480x854 portrait (content band y 300 to 590), H.264; AAC stereo | TikTok by @lyricvfx, caption "Day 4/5ish of learning vfx". A Roblox katana fight cut as a short cinematic: desaturated grey world, colour only on the effects. End card from 16.7 s |
| V12 | 27.6 s, 30 fps, 828 frames, 480x854 portrait (Roblox clip in y 420 to 840), H.264; AAC | TikTok by @luxite7, top caption "IMPROVE YOUR AI VFX", an "AI-generated" label. A talking-head creator over a before/after Roblox spin attack on water. End card from 23.5 s |
| V24 | 13.14 s, 24 fps, 315 frames, 480x854 portrait (content band y 290 to 560, a blurred copy fills the rest), H.264; AAC | TikTok by @the.forgotten.uni, caption "training to be a vfx pro pt.3". Hit sparks on black (0 to 4.1 s), then a ground eruption (4.1 to 9.1 s). End card from 9.2 s |

**Read this first.**
- **No tutorials here.** The three are showreels. Only V12 states a lesson, in its burned-in captions: one layer is not enough; use a combination.
- **The creator's target is V12 and V24.** He wrote "this is what we need" and "vfx we need" against them, so they set the bar. V15 is a pool of extra techniques; part of it breaks our rules (section 6).
- **Sound.** No video carries effect SFX that can be separated from its music or speech. Every adapted effect needs its own ElevenLabs SFX (rule 15).
- **Transcript.** video-analyzer `get_transcript` failed on all three files ("No speech-to-text backend available"). V12's speech is read from its burned-in captions. V15 and V24 have no speech.

Sheets (every tile stamped with time and source frame; at most 16 tiles; at most 2400 px wide), all in the folder above:
- **V15**, 29 sheets:
  - `_sheet_01` to `_06`: full frames at 4 fps.
  - `_07` to `_11`: 4 fps cropped to the band.
  - Bursts at 29 fps, cropped:
    - `_12` to `_14`: slash, 1.00 to 2.24 s.
    - `_15` and `_16`: sparks, 3.10 to 3.79 s.
    - `_17` to `_20`: glitch, 4.31 to 6.28 s.
    - `_21` to `_26`: lightning and tendrils, 7.62 to 10.59 s.
    - `_27` to `_29`: glint, 13.31 to 14.59 s.
- **V12**, 11 sheets:
  - `_01` to `_07`: full frames at 4 fps.
  - `_08` to `_11`: spin ring at 30 fps, 1.20 to 2.90 s, cropped y 420 to 840.
- **V24**, 22 sheets:
  - `_01` to `_04`: full frames at 4 fps.
  - `_05` to `_07`: 4 fps, cropped.
  - `_08` to `_14`: hit sparks at 24 fps, 0 to 4.08 s.
  - `_15` to `_22`: eruption at 24 fps, 4.12 to 9.08 s.

Raw files, under `<stem>/`:
- `f4/f_NNNN.jpg`: 4 fps.
- `all/a_NNNN.jpg`: every frame. `a_NNNN` is source frame N-1, and t = (N-1)/fps.
- `<stem>.wav`: 16 kHz mono.
- `<stem>_full.wav`: the original rate.

Frame numbers below are 0-based source frames; times are frame/fps.

Hex colours were sampled with numpy from single frames inside the content band. Two kinds of value are given:
- **mean / peak:** mean is the average of the pixel cluster; peak is the brightest tenth of it.
- **core:** the top 0.5 % brightest pixels.

The source is a TikTok re-encode at 480p, so trust each channel to about ±10.

## 1. What each video shows

### V15, "Day 4/5ish of learning vfx" (29 fps)

The world is grey and near-colourless. Every effect is in saturated blue, red or magenta, so the effect is the only colour on screen. That is the main lesson of this clip. Cuts land on the music beat.

| Id | Time (frames) | What it shows | Sheet |
|---|---|---|---|
| E1 impact | 1.28 to 1.48 s (f37 to f43) | f37 to f38: the camera cuts on the anticipation. f39: a dark-blue crescent smear across about 45 % of the frame. f40: a spiky blue starburst with a magenta core. f41 to f42: a black ink-splat radial burst with dark-blue ribbon curls and a red core dot. f43: gone, with blood decals left. The burst itself lasts 4 frames (138 ms) | 12 |
| E2 blood | 1.48 to 1.70 s | Blood spray and decals. Gore: not adapted (section 6) | 12, 13 |
| E3 wind slash | 1.72 to 2.24 s (f50 to f65) | White translucent crescent planes and speed streaks. A clear, refracting ring shockwave from f53 to f60. The target is launched | 13, 14 |
| E4 crackle | 3.24 to 3.80 s | Thin navy electric wisps crawl on the sheathed sword. One dark smoke-smear frame at f95 | 15, 16 |
| E5 red frame | f133 (4.59 s) | One frame of flat red with black silhouettes | 17 |
| E6 posterised frame | f134 | One posterised frame with an orange bolt and yellow cubes | 17 |
| E7 datamosh | f135 to f170 (4.65 to 5.86 s) | Blue, red and green pixel blocks and drips: a post-production edit, not in-engine | 17 to 19 |
| E8 rock burst | f172 to f182 (5.93 to 6.28 s) | A blue lightning-ribbon fan in a radial swirl, red lightning, and polygon rocks that hang in slow motion until about 7.0 s | 19, 20 |
| E9 rain backdrop | 7.2 to 7.7 s and 12 to 13.8 s | Heavy rain and speed streaks over the scene | 21 |
| E10 lightning ring | f225 to f248 (7.76 to 8.55 s) | f225 to f232: a looping blue lightning network with a white ring flash at the hit point. f245 to f248: concentric red, white and blue shock crescents around a black spiky core, then a white ring | 21, 22 |
| E11 tendrils | f253 to f295 (8.72 to 10.17 s) | Red and blue tendrils crawl over and engulf the target, with bloom on the red. They cluster at the sword-stab point from f261 to f275 | 23 to 25 |
| E12 impact frames | f296 to f307 (10.21 to 10.59 s) | 1-bit threshold frames alternate with edge-detect outline frames every 1 to 2 frames: anime impact frames | 25, 26 |
| E13 draw and resheathe | 13.3 to 14.6 s | The sword spins (13.3 to 13.9 s). At f407 (14.03 s) a large white starburst glint with 4 to 6 rays decays over f407 to f413 (about 240 ms). Its size depends on how it is measured (critic re-measure on `all/`, band y 300 to 590): the hot core (luma over 235) spans 25 % of band width on f407 and f408 and is gone by f409; the visible ray tips reach about 60 to 65 % by eye on sheet 28. The earlier "about 40 %" sits between the two and was not reproducible. A small glint at the hilt, f418 to f423, marks the sheath click. Thin dark hexagonal crater lines stay on the floor | 27 to 29 |

**Speech and captions.**
- No speech.
- On-screen text: the caption "Day 4/5ish of learning vfx" (0 to 16.6 s), the watermark @lyricvfx, and the TikTok end card.

**Audio** (RMS and spectral centroid per 0.25 s; onset flux at 20 ms):
- 0 to 4 s: a music bed at about -22 dB.
- 3.98 s: a bass drop.
- After the drop, beats about 0.5 s apart (about 113 to 120 BPM), with onsets at 3.98, 4.56, 5.04 and 5.62 s.
- 16.75 s: an end-card sting.
- No hit SFX can be separated from the music.

### V12, "IMPROVE YOUR AI VFX" (30 fps)

**Captions, read exactly in order** (burned in, word groups as shown on screen):
"TO GO FROM / THIS TO THIS, / YOU NEED TO / UNDERSTAND THAT YOUR / V EFFECTS CANNOT / EXIST IN JUST / ONE LAYER. / IF YOU'RE USING / A I. TO / MAKE YOUR V EFFECTS, / ONE LAYER IS / NOT ENOUGH. PURE / MESH V EFFECTS / LOOK AWFUL. / YOU NEED TO / USE A COMBINATION. / USE YOUR A / TO BREAK DOWN / TUTORIALS ON YOUTUBE / AND REPLICATE THE / EFFECTS THAT THEY USE / IN ORDER TO / GIVE YOUR A I. / A BETTER UNDERSTANDING / OF WHAT TO / DO FOR ITS / V EFFECTS."

The speech itself is quiet, at about -40 dB, and was not transcribed.

| Time (frames) | What it shows | Sheet |
|---|---|---|
| f36 to f43 (1.20 to 1.43 s) | "This", the before: a thin single-layer mesh slash arc, crimson-magenta (peak #e0125c), flat and unlit | 8 |
| f48 to f85 (1.60 to 2.83 s) | "This", the after: a layered green spin ring around the character, repeating every 10 frames (0.33 s). Spins start at f48, f56, f66, f76 and f84. The water is clean at f85 | 8 to 11 |
| 2.9 to 23.5 s | Talking head with the before and after looping. End card from 23.5 s | 1 to 7 |

**The after ring, layer by layer:**

| Layer | What it is | Colour | Size |
|---|---|---|---|
| L1 bright band | A saturated horizontal crescent band around the body at waist height | Mean #35d426, peak #21ff11 | About 48 % of frame width |
| L2 dark inner band | A thinner, darker band just inside L1, with black streaks on its trailing edge | A darker green | About 0.6 of L1's thickness |
| L3 leading glint | A white four-point star at the band's leading point, one per spin, on f56, f66, f76 and f84 | Core #b1fdad, white centre | About 8 % of frame width |
| L4 ground ripple | Concentric distortion rings on the water under the spin. They fade with the band, outlasting it by about 1 frame (critic re-read of sheets 08 and 09) | Water tint only | About 55 % of frame width |
| L5 wisps | Small white wisps thrown off the band edge | White | Small specks |

**Timing within one spin** (frames at 30 fps):

| Frames into the spin | What happens |
|---|---|
| 0 to 3 | The band is at full brightness; the glint is on frame 0 (f56, f66) and can linger to frame 1 |
| 4 to 5 | The band thins and darkens; the dark inner streaks show; the ripple is clearest here |
| 6 | A faint trace of band and ripple |
| 7 to 9 | The water is almost clean: no band and only a trace of ripple |
| 8 to 10 | The next spin starts (spin starts f48, f56, f66, f76, f84: intervals of 8 and 10 frames) |

*Critic, 10 Dec:* the first draft said frames 0 to 2 bright and 5 to 8 "only the ripple". Sheets 08 and 09 show the band bright for 3 to 4 frames and the ripple fading with the band, then 2 to 3 nearly empty frames before the next spin.

### V24, "training to be a vfx pro pt.3" (24 fps)

**Hit sparks, 0 to 4.08 s:**

| Id | Frames (time) | What it shows | Colour |
|---|---|---|---|
| H1 red X-star | f0 to f22 (0 to 0.92 s, held) | 8 jagged red brush-stroke rays spanning the full band width. A white-hot core with an orange radial glow, and thin white needle rays between them | Rays #dc2328 to #e34335; glow #ed8859; core #fde7d9 |
| H2 ring hit | f23 to f27 (0.96 to 1.13 s) | A yellow-white core flash, then an expanding red-pink ring with red radial shards. The ring thins over 4 frames | Ring #e7424b; core #faf7ed |
| H3 gold cross | f28 to f31 (1.17 to 1.29 s) | A horizontal yellow cross flash with sparks. Red arc brackets fly outward on f30 to f31 | Gold #e7c065; brackets #e03242 |
| H4 cross and sparks | f32 to f39 (1.33 to 1.63 s) | A gold cross with a spark spray | |
| H5 crosshair | f40 to f60 (1.67 to 2.50 s) | A cross with a small ring that cools to orange-red, with spark motes. The horizontal arm grows to about 55 % of width, about twice the vertical arm | #df512c, peak #f68f50 |
| H6 re-ignite | f61 to f66 (2.54 to 2.75 s) | The cross flares back to gold | #f4ac3d |
| H7 crackle and cool | f72 to f98 (3.0 to 4.08 s) | Crackle bursts and a crescent. Then the cross cools from orange to red over about 25 frames, with a small gold ember ring orbiting it | Ends #eb2b1e |

**Eruption, 4.0 to 9.08 s** (sheets 15 to 22). It runs about 4.8 s from flash to fade:

| Beat | Frames (time) | What it shows | Size (of band width) |
|---|---|---|---|
| Lock | f96 to f102 (4.00 to 4.25 s) | The red cross reticle shrinks and turns white-pink, with spark motes. This is the anticipation | Cross 40 % to 25 % |
| Strike | f103 (4.29 s) | A white bloom ball at the cross centre. A red column drops from the top of the frame. A small yellow disc appears on the ground | Ball about 15 % |
| Washout | f103 to f105 (3 frames) | The whole band floods pale peach | 100 % |
| Haze dome | f106 to f112 (4.42 to 4.67 s) | A soft orange haze dome. The red column holds, with red horizontal arms. The yellow ground disc spreads | Disc 15 % to 45 % |
| Contact | f113 to f118 (4.71 to 4.92 s) | A white cross glint at the ground contact on f113 and again on f116 to f117. Yellow and red ring fragments race out horizontally | To 100 % |
| Ring | f119 to f122 (4.96 to 5.08 s) | A full yellow ellipse ring forms. Red flame tongues rise off its rim and red drip streaks fall from above | 85 to 95 % |
| Hold | f123 to f135 (5.13 to 5.63 s) | The ring holds. The inner disc is red-orange, and a white cross glint pulses at the centre | |
| Ember rain | f134 to f135, f140 to f142, f150 to f152, f160 to f162, f170 to f172 | Thin red streaks fall around the ring in volleys about 10 frames (0.42 s) apart | |
| Fuse | f136 to f146 (5.67 to 6.08 s) | A crackling white tendril climbs from the centre, then settles into a thin white pillar | Pillar about 3 % |
| Flames | f147 to f186 (6.13 to 7.75 s) | White-hot flame tongues rise from the inner disc around the pillar. As they grow, the ring cools from yellow to a dull olive-yellow. Sparks rise. White horizontal streaks cross the frame on f181 to f186 | Flames 20 % to 60 % wide, to the top of the band |
| Re-ignite | f187 to f189 (7.79 to 7.88 s) | The flames pale. The yellow ring blazes again and thickens | |
| Dome | f190 to f210 (7.92 to 8.75 s) | A thick yellow dome ring with a white sphere core. The sphere grows, and dark horn-shaped gaps open in the yellow | Sphere 30 % to 45 % |
| White-out | f211 to f214 (8.79 to 8.92 s) | The frame fades to pale, then two full-white frames (f213, f214) | 100 % |
| Fade | f215 to f218 (8.96 to 9.08 s) | White to grey to dark over 4 frames | |

Eruption colours: ring yellow #f2e51c (peak #fee724), orange #fca34a, red #f43f16, white core #fef7d9, scorched ground #4e2d0d.

**Speech and captions.**
- No speech.
- On-screen text: the caption "training to be a vfx pro pt.3", the watermark @the.forgotten.uni, and the end card.

**Audio.**
- Transients at 0.02, 0.88, 1.16, 1.74, 4.32, 4.58, 5.42, 5.70 and 6.28 s, with a centroid of about 1.3 to 2.2 kHz.
- 4.32 s lines up with the strike at f103 (4.29 s). 1.16 s lines up with the gold cross at f28 (1.17 s).
- Whether these are designed SFX or music hits is **unverified**.
- 9.14 s: an end sting.

## 2. Techniques, layer by layer

### 2a. The lesson across all three: stack the layers and offset them in time

The creator calls V12 and V24 "what we need". Both are layered builds, and V12 says so in its captions.

Each hit has five layers:
- **Shape:** a crescent, cross or ring.
- **Core:** a white-hot flash, 1 to 2 frames.
- **Secondary:** shards, sparks, wisps or ember motes.
- **Ground:** a ripple, disc or crater.
- **Residue:** a cooling colour, a lingering glint, or scorch.

These start 1 to 4 frames apart. None of them is a single mesh.

This matches the nine-clip standard (`outputs/research/styl-vfx/VFX_KIT_PLAN.md`, items 1, 2 and 5): an overexposed hit, sharp tapered shapes, offset layers.

### 2b. V12 spin ring (Guandao class)

| Layer | Roblox build (proposal) | Colour ramp | Count and lifetime | Timing |
|---|---|---|---|---|
| L1 bright band | A crescent Beam ring (3 to 6 segments) on radial attachments around the root, or a thin MeshPart band with a UV wipe. Brightness above 1 so bloom catches it (to verify against our Bloom settings) | White, then theme rim, then transparent at the tail. Each spin is 3 frames bright, then 2 dimming | 1 band per spin, 0.17 s at 30 fps | Restarts every 0.33 s |
| L2 dark inner band | A second Beam set just inside L1, darker in value | A darker theme colour. The dark sits **inside** the stroke and is never an outline | 1 per spin | Same as L1, 1 frame later |
| L3 leading glint | A ParticleEmitter with one 4-point flare emitted at the band's leading point | White core, theme tint | 1 per spin, 0.1 s | The first frame of each spin |
| L4 ground ripple | A flat card with a ring-strip texture under the feet that expands and fades. Over water, an expanding transparent ring. True screen-space refraction is **to verify** | Water or ground tint at 0.6 to 0.8 transparency | 1 to 2 per spin, 0.25 s | Fades with the band, at most about 1 frame after it (2 at 60 fps) |
| L5 wisps | A ParticleEmitter of soft white wisps thrown tangentially | White to transparent | 6 to 10 per spin, 0.3 s | Through the spin |

### 2c. V24 hit-spark family (H1 to H7)

The shape is a cross flare whose horizontal arm is about twice the vertical, as in ref05.

The colour cools in this order:
1. Gold, #e7c065 to #f4ac3d.
2. Orange, #f68f50.
3. Red, #df512c to #eb2b1e.

The cooling takes about 25 frames at 24 fps (about 1.0 s) on the long version and about 0.4 s on the short ones.

Secondary layers:
- A ring that thins as it expands over 4 frames.
- Radial shards.
- Spark motes.
- A small ember ring that orbits the hit after the main flash (H7).

V24 draws its rays as hard-edged brush strokes, and that part is not taken (section 6). The rebuild keeps the shape and the cooling and makes the strokes soft: a tapered core with a soft falloff and bloom.

Roblox build:
- A single-emit ParticleEmitter flare (two crossed flare textures, horizontal scaled 2:1).
- A ring-strip Beam arc.
- A spark emitter with VelocityParallel and Squash (as the kit plan lists).
- Colour cooling through a ColorSequence over the particle lifetime.

### 2d. V24 eruption (ritual and ultimate class)

The eruption runs about 4.8 s in 12 beats. This is the order to keep, with its measured lengths at 24 fps:

| Beat | Length | What it does |
|---|---|---|
| Lock | 0.25 s | The marker shrinks and pales: anticipation |
| Strike | 1 frame | A bloom ball where the column from above meets the ground |
| Haze dome | 0.4 s | A soft volumetric dome of light |
| Ring race | 0.2 s | Fragments race out to the full radius |
| Ring hold | 0.6 s | Ember rain in volleys every 0.42 s |
| Fuse | 0.4 s | A thin white pillar |
| Flames | 1.6 s | Flames grow while the ring cools |
| Re-ignite | 0.1 s | The ring blazes again |
| Dome | 0.85 s | A thick ring with a white sphere core |
| White-out and fade | 0.3 s | The finish |

Roblox build:
- **Pillar:** a cylinder card with a scrolling streak texture (the kit's Pillar).
- **Ring:** a flat ring card or Beam segments.
- **Flames:** ParticleEmitter flipbook flames, from the soft volumetric smoke and flame sheets made with `docs/vfx/MAKE_FLIPBOOK.md`.
- **Haze dome:** a large soft billboard or a Neon sphere at high transparency (to verify which reads softer).
- **Light:** a PointLight that tracks the beats.
- **Ember rain:** an emitter in volleys above the ring.

### 2e. V15 techniques worth taking

| Technique | Ids | What to take |
|---|---|---|
| Colour isolation | All of V15 | Desaturate the world during an ultimate, through a ColorCorrection Saturation dip of about -0.6 for 0.3 to 0.6 s, so the effect is the only colour on screen. For player ultimates and boss phase breaks only, and to verify against our environment grading |
| Impact sequence | E1 | Smear crescent, then starburst, then radial burst with ribbon curls, then gone, in 4 frames. Blue #0300a8 (peak #1417df) with a magenta core #690cd7 |
| Wind slash | E3 | White translucent crescents with a clear ring shockwave, about 15 frames |
| Blade crackle | E4 | Thin wisps crawling on the blade or sheath during a windup |
| Lightning loop and shock crescents | E10 | Lightning loops at #230fc8 with a white ring flash, then concentric shock crescents |
| Crawling tendrils | E11 | Crawl over the target and cluster at the stab point. Red #bb4057 and magenta #b3375c, with bloom |
| Resheathe glint | E13 | A 4 to 6 ray white star (hot core about 25 % of width, ray tips about 60 to 65 %), gone in about 240 ms, then a small hilt glint on the click |

Not taken from V15:
- E2, the gore.
- E5 to E7 and E12, the post edits and outline frames.

### 2f. Sound

None of the three gives usable effect sound. Here is what each needs, for `elevenlabs-sfx`, all original and from ElevenLabs only:

| Effect | Sounds |
|---|---|
| Spin ring | One whoosh per revolution, pitched by the 0.33 s rhythm. A short shimmer on the glint frame |
| Hit-spark cross | A bright metallic tick on the core frame. A falling sizzle tail as the colour cools |
| Eruption | A low rumble through the lock beat. A deep impact on the strike frame. Crackle through the flames. A rising roar into the dome, cut on the white-out |
| Resheathe | A blade ring on the glint, then a dry wooden click on the hilt glint |

## 3. How it adapts to our game

Palette by meaning, from `VFX_KIT_PLAN.md`:

| Theme | Colour |
|---|---|
| Player qi | Jade |
| Asura and Shen phase 2 | Crimson |
| Earth and Titan | Ember-bronze, with dark bronze inside the strokes only (no ink outline) |
| Wyrm | Storm blue |

Bronze has no green. The videos' neon green, pure blue and neon yellow are re-themed.

| Video technique | Our move (source of the timing) | Concrete change | Files or modules | Done looks like | Keep / change |
|---|---|---|---|---|---|
| V12 layered spin ring | Guandao_Art "Crescent Moon Cyclone" (`src/simulation/WeaponSchema.luau`: Startup 26, Active 16, Recovery 34, Arc 360). Also Shen's WheelOfHeaven (Arc 170, Pulses 0 and 0.38) | Replace the single arc with five layers (L1 to L5), restarting each revolution | Client VFX: `src/client/Controllers/CombatVfx.luau` (today `Vfx.arc` is one layer), or the VfxKit Crescent and Shock-ring primitives once they land in `src/` | A capture of one revolution shows bright band, dark inner band, glint, ground ripple and wisps, with the glint on the band's first frame | Keep: the layers, the 3-bright and 2-dimming rhythm, the glint per revolution. Change: green becomes jade; the ripple is a ground ring on stone and grass, not water only |
| V24 hit sparks | Player heavy and art hits, deflect and parry (`CombatFeedback`, `CombatVfx.burst`). Also `BossStrike` on the struck player's client | A cross flare with a 2:1 horizontal arm, a thinning ring, radial sparks, and colour cooling to the theme's dark | `CombatVfx.luau`, `CombatFeedback.luau` | A frame strip shows the core on the contact frame, the ring thinning over 4 frames, and cooling in 0.4 s (light) or 1.0 s (art) | Keep: the shape and the cooling. Change: brush strokes become soft tapered strokes; gold-to-red becomes jade-to-deep-jade for player qi and gold-to-crimson for Asura |
| V24 eruption | Titan MagmaWake (Ritual, Windup 2, Duration 4, Radius 135, Element Magma). Variants: Wu BloodflameRitual (Windup 2.5, Duration 3.5) and the Blazing Sun Awakening ultimate | A 12-beat sequence fitted to the server timing: lock across the last 0.25 s of the windup, strike on the windup end, and the flames and dome across the 4 s duration | `src/client/Controllers/BossEffects.luau` (ritual cue path), the kit's Pillar, Ground-plate and Flash primitives | A Play capture of MagmaWake shows every beat in order. The strike lands within one frame of the server's windup end. The dome peaks before the duration ends | Keep: the beat order and the ember-rain volleys. Change: yellow becomes ember-bronze with a white-hot core. **The full white-out becomes a capped flash** under the rule Q5 settles (INDEX section 5). MagmaWake is a boss move every player sees, so under the recommended answer it takes the `EffectsPreference` cap (0.05 luminance, 0.35 s ramps), not the kit cap of 2 frames at +0.35 |
| V15 E1 impact | Boss perilous cuts: Shen FlowingJian and HesitantMoon; Chimera RendingArc and PhantomDrift (`BossStrike` kind "cut") | Smear crescent, then starburst, then radial ribbons, in 4 frames | The `BossStrike` client consumer (new); `BossEffects.luau` | The burst lands on the contact frame and is gone by frame 5 | Keep: the 4-frame build. Change: the black ink splat becomes a dark core **inside** the strokes, with no outline. Blue becomes crimson for Shen phase 2 and Chimera |
| V15 E4 crackle | Zhao LightningSpear windup (0.8 s); Wyrm AzureTail windup (1.15 s) | Thin crawling arcs on the blade during the windup that thicken toward the commit | `BossEffects.luau`, `WyrmEffects.luau` | Arcs visible through the whole windup and densest in its last 0.15 s | Storm blue, not navy |
| V15 E10 lightning ring | Wyrm DescendingThunder (Count 7, Interval 0.24, Radius 10) | A lightning loop with a white ring flash per bolt, plus one set of shock crescents on the last bolt | `WyrmEffects.luau` | 7 bolts at 0.24 s, each with its ring flash; crescents only on the 7th | Keep: the loop network. Change: the black core goes. Colour is open: the kit plan says storm blue for the Wyrm, but the 10 Dec boss sheet (commit c5885087, BOSS_SHEETS sheet 6, C10) describes Skarn as charcoal and iron, "never blue". See section 6, conflict 9 |
| V15 E11 tendrils | Grabs: CrimsonEmbrace, RidgeMaw, CryptHand. Wu BloodflameRitual | Tendrils crawl from the grab point over the target and cluster at the hold point, with bloom | `BossEffects.luau` | Tendrils reach the target within the grab's active window and clear when it ends | Crimson for Chimera; ember-bronze for Titan's CryptHand; frost white for Baize's RidgeMaw |
| V15 E13 resheathe glint | The end of Jian_Art "Seven Star Flurry" and Dao_Art "Crimson Gale Massacre" (glint at the start of Recovery). The end of Shen FlowingJian's 4th cut | A white 4 to 6 ray star at the blade, then a small hilt glint on the sheath click | `CombatVfx.luau`, `FighterAnimations.luau` (the clip marker for the sheath) | The glint peaks on the first frame of Recovery and is gone in 0.25 s; the click sound sits within one frame of the hilt glint | Keep: the size and decay. Change: the dark hexagon crater lines are dropped |
| V15 colour isolation | Player ultimates and boss phase breaks only | A ColorCorrection saturation dip while the move's effect is live | `CombatFeedback.luau`, gated by `src/shared/EffectsPreference.luau` | Saturation dips and recovers within 0.6 s. It is off under reduced effects | New. Never on a boss warning |

**Not adapted:**
- E2 gore.
- E5 and E6 one-frame flat red and posterised frames.
- E7 datamosh.
- E12 threshold and outline impact frames.
- E9 rain backdrop, except as ultimate speed lines, which the kit plan already allows.

## 4. Ordered work lists

### styl-vfx

1. **Five-layer spin ring for Guandao_Art.**
   - Proof: a 60 fps Play capture of one art.
   - Every revolution has all five layers.
   - The glint is on the band's first frame.
   - The band is bright for 3 to 4 frames at 30 fps (6 to 8 at 60), and the ripple fades with it, ending at most about 1 frame later.
   - No layer has an outline.
2. **Hit-spark cross family**, for player heavies and arts and for the struck-player `BossStrike`.
   - Proof: a frame strip of one heavy hit.
   - The horizontal arm is 1.8 to 2.2 times the vertical.
   - The ring thins over 4 frames.
   - The colour cools to the theme's dark in 0.4 s on a light hit and 1.0 s on an art.
   - The stroke edges have soft falloff, with no hard edge visible at 2x zoom.
3. **Resheathe glint for Jian_Art and Dao_Art.**
   - Proof: a capture at 1080p.
   - The hot core (pixels within 20 levels of peak white) spans 20 to 30 % of screen width at the default camera, and the soft ray tips reach 55 to 65 %. Measure both.
   - The peak is 1 to 2 frames.
   - It is gone by 0.25 s.
   - The hilt glint is within one frame of the click SFX.
4. **Four-frame cut impact** (E1 adapted), on the `BossStrike` "cut" consumer.
   - Proof: a 60 fps capture.
   - Burst start is within one frame of `at`.
   - It is clear by frame 8 at 60 fps.
   - The dark is inside the strokes only.
5. **MagmaWake eruption**, with the boss owner.
   - Proof: a Play capture against the server's windup end and duration.
   - The beats appear in the section 2d order.
   - Any flash lifts brightness by at most 0.35 for at most 2 frames, at most 3 a second.
   - There is no full white frame.
6. **Lightning loop** (E10) for DescendingThunder, with the Wyrm owner.
   - Proof: a capture.
   - 7 bolt flashes, 0.24 s apart.
   - Shock crescents only on the last bolt.
7. **Crawling tendrils** (E11) for the three grabs.
   - Proof: a capture of each grab.
   - The tendrils reach the target inside the active window.
   - They are gone within 0.2 s of its end.
8. **Ultimate colour isolation.**
   - Proof: a capture with reduced effects off and on.
   - The saturation dip appears only with reduced effects off.
   - It never appears during a boss telegraph.

### Combat Systems

1. **A client consumer for the existing `BossStrike` cue.** The server already sends it (`src/server/Services/BossAttackService.luau:451` at the critic pass; it was :447 when first read), but no client file in `src/` reads it.
   - Proof: a Play capture plus a cue log.
   - For each boss move kind, the burst starts within one frame of the cue's `at`.
   - Cues more than 0.25 s late skip the burst.
2. **Weapon-art phase cues** that let the client time the layers:
   - the art start;
   - the revolution period for Guandao_Art (Active 16 ticks);
   - the first Recovery tick, for the resheathe glint.

   Proof: logged cue times match the MoveSpec Startup, Active and Recovery to within one tick.
3. **Hit-stop and the heavy flash on the struck player only,** from the `hits` field.
   - Proof: a two-client capture.
   - Only the struck client shows the heavy flash and shake.
   - Record the single-client and two-client results separately.
4. **Reduced effects.** Through `EffectsPreference`, turn off flashes and the saturation dip and halve particle counts.
   - Proof: two captures of the same art.
   - Counts are halved and there are no flash frames.

### Boss owners

1. **Titan owner:** MagmaWake eruption beats, fitted to Windup 2 and Duration 4 (with styl-vfx item 5).
   - Proof: a capture showing the strike on the windup end and the dome ending before the duration does.
2. **Wyrm owner:** the DescendingThunder lightning loop and the AzureTail windup crackle.
   - Proof: a capture of each, with timings as in styl-vfx items 4 and 6.
3. **Shen and Chimera owner:**
   - the cut impact on FlowingJian, HesitantMoon, RendingArc and PhantomDrift;
   - crimson tendrils on CrimsonEmbrace;
   - the resheathe glint after FlowingJian's 4th cut.

   Proof: a capture per move.
4. **Wu owner:** a BloodflameRitual eruption variant in crimson.
   - Proof: a capture.
   - The beats follow section 2d, fitted to Windup 2.5 and Duration 3.5.
5. **Zhao and Bull owner:** blade crackle on the LightningSpear windup.
   - Proof: a capture with the arcs densest in the last 0.15 s.
6. **Baize owner:** frost tendrils on RidgeMaw.
   - Proof: a capture.

## 5. Review rubric (for agy-worker and codex-worker)

| # | Question (yes/no) | What to measure |
|---|---|---|
| 1 | Does each hit have at least 4 distinct layers in one frame (shape, core, secondary, ground or residue)? | Count the layers on the peak frame of a 60 fps capture |
| 2 | Do the layers start at different times? | Frame of first appearance per layer; at least 3 distinct start frames |
| 3 | Is the white core 1 to 2 frames, with brightness lifted by at most 0.35 and at most 3 flashes a second? | Mean-luma jump per frame from the capture |
| 4 | Is every edge soft (no ink outline, no cel band, no flat posterised fill)? | 2x zoom of the peak frame; look for a hard dark contour or two-tone banding |
| 5 | Is the effect re-themed (jade, crimson, ember-bronze or storm blue, with no green on bronze)? | Sample the rim hex on the peak frame and compare it to the theme table |
| 6 | Does the burst land on the server's contact frame? | Burst start minus the cue's `at`; within one frame at 60 fps |
| 7 | Does the effect clear on time? | Last frame with any effect pixel minus the end of the move's Active or Duration; at most 0.25 s, except residue that is meant to linger |
| 8 | Does a matching sound start within one frame of the core flash? | Audio onset against the flash frame in the capture |
| 9 | Under reduced effects, are flashes gone and counts halved? | Two captures side by side |
| 10 | Does a boss warning still read by shape and timing in greyscale? | Desaturate the capture; is the telegraph ring still readable? |

## 6. Conflicts with the standing rules, and what is unverified

**Conflicts.** Each is named here and none is settled silently.
1. **Gore.** V15 E2 shows blood spray and decals. The game already has a bleed stat and `CombatVfx.blood`, but V15's level of gore is not adapted. Roblox's policy on blood levels is to verify.
2. **Ink outlines and cel looks** (9 Dec rule: never cartoonish).
   - V15 E1 has a black ink-splat burst, and E10 a black spiky core.
   - V15 E12 has 1-bit threshold and edge-detect outline frames.
   - V24 draws its rays as hard brush strokes and its ring and dome as flat posterised yellow fills.

   All of these are rebuilt soft. The dark tones stay only inside strokes, as `VFX_KIT_PLAN.md` allows.
3. **The kit plan conflicts with the 9 Dec rule.** `outputs/research/styl-vfx/VFX_KIT_PLAN.md` still prescribes toon smoke: "chunky, cel-shaded puffs" with "two value bands with a hard edge". The 9 Dec rule bars cel bands. This is not from these videos; I found it while reading the context. The orchestrator should settle it.
4. **Photosensitivity.**
   - V24 has a 3-frame full washout (f103 to f105) and two full-white frames plus a fade (f211 to f218).
   - V15 E5 to E7 and E12 flash whole-frame changes at 1 to 2 frame intervals.

   All of these exceed the kit cap (at most 2 frames, at most +0.35, at most 3 a second), so they are replaced with capped flashes.
5. **Post-production.** V15 E5 to E7 (the flat red frame, the posterised frame, the datamosh) are edits made outside Roblox and cannot be done in-engine.
6. **Palette.** V12's neon green (#21ff11), V15's pure blue and magenta, and V24's neon yellow are not our themes. Copying them would break the palette-by-meaning table.
7. **Copying.** V12's captions advise replicating effects from YouTube tutorials. Our rule allows studying technique only: no textures, sounds, models, names or characters from any video or tutorial. All textures are ours (procedural or Blender), and all sounds come from ElevenLabs.
8. **V15 is a beginner's reel** ("Day 4/5ish"). It falls below the "stunning" bar as a whole. Take only the techniques listed in 2e.
9. **Wyrm colour.** `VFX_KIT_PLAN.md` gives the Wyrm and lightning "storm blue". The 10 Dec boss sheet for Skarn (commit c5885087, C10) says charcoal and iron, never blue. V15's blue lightning (E4, E10) cannot be taken as-is for the Wyrm until the Wyrm owner or the orchestrator settles which holds. I read only the commit message, not the sheet itself.

**Unverified.**
- Whether V24's audio transients at 1.16 s and 4.32 s are designed SFX or music hits.
- V15's tempo (113 to 120 BPM) is approximate.
- V12's speech was not transcribed; the text is from captions only.
- V12's "after" clip carries an "AI-generated" label. Whether the effect or only the voice-over is AI-made is unknown.
- At f50 to f60 of V12, magenta pixels (#d5115e) remain. *Critic, 10 Dec:* sheets 08 and 09 show they are the caption's red-pink word highlight box ("TO", "THIS"), not part of the effect. Resolved.
- Hex values come from a 480p re-encode, accurate to about ±10 per channel.
- Roblox engine facts to verify:
  - Whether a transparent Glass or ForceField part can stand in for V15's refracting ring.
  - Whether a ColorCorrection change lands on the same rendered frame as the cue.
  - The Beam and particle cost of five layers per Guandao revolution, against the 06 perf budget.
  - Whether Bloom picks up Beam brightness above 1 in our lighting.
- Proportions are of the content band or the frame as stated. They are not yet converted to studs at our camera distance.

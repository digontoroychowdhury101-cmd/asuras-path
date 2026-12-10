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
| V12 | 27.6 s, 30 fps, 828 frames, 480x854 portrait (Roblox clip in y 420 to 840), H.264; AAC | TikTok by @luxite7, top caption "IMPROVE YOUR AI VFX", an "AI-generated" label. A talking-head creator over a before/after Roblox spin attack on a flat dark-blue floor (not water). End card from 23.5 s |
| V24 | 13.14 s, 24 fps, 315 frames, 480x854 portrait (content band y 290 to 560, a blurred copy fills the rest), H.264; AAC | TikTok by @the.forgotten.uni, caption "training to be a vfx pro pt.3". Hit sparks on black (0 to 4.1 s), then a ground eruption (4.1 to 9.1 s). Animated mostly on twos (each drawing held 2 frames, some 3). End card from 9.2 s |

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

The 4 fps frames (`f4/` and the 4 fps sheets) are stamped 2 to 4 source frames earlier than the frame they hold (checked by exact match against `all/`: V12 stamp f45 is f48, V15 f138 is f141, V24 f102 is f104). Take frame numbers from `all/` and the burst sheets only.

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
| E1 impact | 1.28 to 1.52 s (f37 to f44) | f37 to f38: the camera cuts on the anticipation. f39: a dark-blue crescent smear across about 50 % of the band width (0.5 to 99.5 percentile of blue pixels). f40: a spiky blue starburst with a magenta core, blue spread to about 65 %. f41 to f42: a black ink-splat radial burst with dark-blue ribbon curls and a red core dot (blue to about 69 %). f43: dark-blue ribbon trails remain (about 4,100 blue pixels). f44: a faint trace (about 230). f45: clear, with blood decals left. Smear to ribbon residue lasts 5 frames (172 ms), 6 with the trace (207 ms); the starburst and radial burst proper are f40 to f42 | 12, 13 |
| E2 blood | 1.48 to 1.70 s | Blood spray and decals. Gore: not adapted (section 6) | 12, 13 |
| E3 wind slash | 1.72 to 2.24 s (f50 to f65) | White translucent crescent planes and speed streaks. f53 to f57: a translucent white swirling air ring around the target, with a flat shock ring on the ground under it (f53). f54 to f55: three short black diagonal slash streaks across the ring. The air ring trails on, partly off frame, to about f64, with white wind streaks to f65. No refraction is visible: it reads as a translucent white ring, not a distortion. The target is launched | 13, 14 |
| E4 crackle | 3.24 to 3.80 s (f94 to f110) | Thin navy electric wisps crawl over the body beside the sheathed sword (left torso, shoulder and back, around the hilt), barely on the blade itself. Two dark smoke frames: f95 a large black smoke whip across the sky plus a blue-black puff at the chest, f96 a dark puff to the right of the chest. Small dark flecks rise from f103 | 15, 16 |
| E5 red frame | f133 (4.59 s) | One frame of flat red with black silhouettes | 17 |
| E6 posterised frame | f134 | One posterised frame with an orange bolt and yellow cubes | 17 |
| E7 datamosh | f135 to f170 (4.65 to 5.86 s) | Blue, red and green pixel blocks and drips: a post-production overlay. Under it is in-engine footage of a blue-and-red ground ring shockwave with rising square debris and red and blue lightning (clearest f139 to f146) | 17 to 19 |
| E8 rock burst | f172 to f182 (5.93 to 6.28 s) | A blue lightning-ribbon fan in a radial swirl, red lightning, and polygon rocks that hang in slow motion until about 7.0 s | 19, 20 |
| E9 rain backdrop | f194 to f420 (6.69 to 14.48 s) | Heavy rain and speed streaks over the scene, nearly continuous from about f194 until it clears at f420 | 8 to 10, 21, 27 to 29 |
| E10 lightning ring | f225 to f249 (7.76 to 8.59 s) | f225 to f226: a horizontal black-and-blue beam pierces the target, with red sparks. f227 to f244: a looping blue lightning network (with black and red strands, a red vertical bolt on f234) and a white ring flash at the hit point. f245 to f248: concentric red, white and blue shock crescents around a black spiky core, then a white ring. f249: the outer ring's tail | 21, 22 |
| E11 tendrils | f250 to f295 (8.62 to 10.17 s), residue f308 to f317 | Red and blue tendrils, with thin black filaments inside them, start on the ground at f250, then crawl over and engulf the target, with bloom on the red. They cluster at the sword-stab point from f261 to f275. A 2-frame wind-streak cut (f276 to f277) leads to a close-up where they crawl over the face and body (f278 to f295). After E12 they return on the target (f308 to f317) | 22 to 26 |
| E12 impact frames | f296 to f307 (10.21 to 10.59 s) | High-contrast inverted (solarised) frames alternate with edge-detect outline frames every 1 to 2 frames: anime impact frames. The bright frames are not 1-bit: about 37 % of their pixels are mid-grey (luma 40 to 215; f297, f298, f300, f301, f304, f307, band x 70 to 470), against about 5 % in the outline frames | 25, 26 |
| E13 draw and resheathe | 13.3 to 14.7 s | The sword spins (13.3 to 13.9 s). From f400 the floor and scene brighten before the glint (band rows y 500 to 590: mean luma 37 on f399, 92 on f400, 106 by f406): a light ramp of 7 frames. At f407 (14.03 s) a large white starburst glint with 4 to 6 rays decays over f407 to f413 (about 240 ms). Its size depends on how it is measured (critic re-measure on `all/`, band y 300 to 590): the hot core (luma over 235) spans 25 % of band width on f407 and 21 % on f408 and is under 235 by f409, though a bright core (luma 200 to 235, about 2,800 pixels) still shows on f409 and fades by f411; the visible ray tips reach about 60 to 65 % by eye on sheet 28. The earlier "about 40 %" sits between the two and was not reproducible. A soft white bloom stays on the chest between the two glints (f413 to f417, low intensity). A small glint at the hilt, f418 to f425 (luma over 235 on f419 to f425, gone by f426), marks the sheath click. Thin dark outlines of irregular 4- to 6-sided polygons (not regular hexagons) stay on the floor | 27 to 29 |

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
| f35 to f47 (1.17 to 1.57 s) | "This", the before: a thin single-layer mesh slash arc, dark crimson, flat and unlit, in three pulses: f35 to f37, f41 to f43, and a third starting on f47 that the cut ends. Slash pixels (y 470 to 707, x 60 to 330, above the caption) average #4a0519; the brightest tenth is about #71022e to #78022a on f36 and f41. The earlier "peak #e0125c" was the caption's "THIS" highlight box (#da1860) | 8 |
| f48 to f84 (1.60 to 2.80 s) | "This", the after: a layered green spin ring around the character on a flat dark-blue floor, repeating every 10 frames (0.33 s). Spins start at f48, f56, f66, f76 and f84. f48 shows no glint and is 8 frames before f56, so the clip likely cuts in mid-spin. The talking head joins the top of the frame from f80. At f85 the lower clip cuts to the idle avatar on a clean floor. The after clip repeats some frames (f52, f55, f61, f64, f70, f73 equal the frame before), so it was likely captured near 25 fps: frame counts within a spin are ±1 | 8 to 11 |
| 2.9 to 23.5 s | Talking head over the idle avatar. Neither effect replays: a scan of every frame finds the green band only in f48 to f84. End card from 23.5 s | 1 to 7 |

**The after ring, layer by layer:**

| Layer | What it is | Colour | Size |
|---|---|---|---|
| L1 bright band | A saturated crescent band around the body at waist height, built from several stacked parallel ribbons. On screen it is canted about 6 to 13 degrees (principal axis of the band pixels on f48 to f84; camera tilt not separated) | Mean #35d426, peak #21ff11 | About 46 to 48 % of frame width |
| L2 dark inner band | A thinner, darker band just inside L1, with black streaks on its trailing edge | A darker green | About 0.6 of L1's thickness |
| L3 leading glint | A white four-point star at the band's leading point, one per spin, on f56, f66, f76 and f84. On the next frame it travels with the leading point, clockwise from front-bottom to the band's left end (f57, f67, f77) | Core #b1fdad, white centre | Core about 8 % of frame width; ray tips about 12 to 15 % by eye |
| L4 ground rings | Concentric translucent swirl rings drawn on the flat floor under the spin (not water ripples). They outlast the band by 2 to 3 frames (f72 to f74 after the band ends on f71; faint on f75; weaker after spin f56) | Pale grey-green, translucent | Clearly visible rings about 70 % of frame width, the faint outer ring up to about 90 % (contrast-stretched f62 and f72; estimate) |
| L5 wisps and orbs | Small white wisps and a grey-green mist thrown off the band, plus 1 to 2 bright white-green orbs orbiting on the far side (f49 to f52, f57 to f61, f67 to f70, f77 to f80) | White | Small specks; orbs a few pixels across (by eye) |
| L6 character light | The character turns lime green while the band is up and drops back to grey between spins: a light synced to the spin | Torso (x 215 to 250, y 625 to 665, brightest 30 %): G minus R about 45 to 66 on spin frames 0 to 6, about 18 between | Lights the whole character |

**Timing within one spin** (frames at 30 fps):

| Frames into the spin | What happens |
|---|---|
| 0 to 3 | The band is at full brightness; the glint is on frame 0 (f56, f66) and moves with the leading point on frame 1. The character light is on |
| 4 to 5 | The band thins and darkens; the dark inner streaks show; the ground rings are clearest here |
| 6 | A faint trace of band; the rings stay clear; the character light goes off after this frame |
| 7 to 9 | No band. The ground rings stay visible for 2 to 3 frames and are faint by frame 9 |
| 8 to 10 | The next spin starts (spin starts f48, f56, f66, f76, f84: intervals of 8 and 10 frames) |

*Critic, 10 Dec:* the first draft said frames 0 to 2 bright and 5 to 8 "only the ripple". Sheets 08 and 09 show the band bright for 3 to 4 frames. *agy second review, confirmed on `all/`:* the rings do outlast the band, by 2 to 3 frames, so the frames before the next spin are not empty.

### V24, "training to be a vfx pro pt.3" (24 fps)

**Hit sparks, 0 to 4.08 s:**

| Id | Frames (time) | What it shows | Colour |
|---|---|---|---|
| H1 red X-star | f0 to f22 (0 to 0.92 s, held) | 6 jagged red brush-stroke rays (a horizontal pair and four diagonals) spanning the full band width. A white-hot core with an orange radial glow, and 8 thin white needle rays: one inside each red ray plus a vertical pair with no red | Rays #dc2328 to #e34335; glow #ed8859; core #fde7d9 |
| H2 ring hit | f23 to f27 (0.96 to 1.13 s) | A yellow-white core flash, then an expanding red-pink ring with red radial shards. The ring thins over 4 frames, and the colour goes from yellow-white (f24 to f25) to red-pink (f26 to f27) in 5 frames | Ring #e7424b; core #faf7ed |
| H3 gold cross | f28 to f31 (1.17 to 1.29 s) | A horizontal yellow cross flash with sparks, inside a segmented red bracket ring with inward radial ticks (f28 to f29). The brackets expand outward on f30 to f31 | Gold #e7c065; brackets #e03242 |
| H4 cross and sparks | f32 to f39 (1.33 to 1.63 s) | A gold cross with a spark spray | |
| H5 crosshair | f40 to f60 (1.67 to 2.50 s) | A cross with a small ring and spark motes. It does not simply cool: orange on f40 to f44 (hue about 25), deepest red-orange on f45 to f48 (hue about 15, #c8572f), then back toward orange on f49 to f60 (hue 21 to 27) as the horizontal arm stretches to about 50 to 53 % of width (f53 to f60), about twice the vertical arm | #df512c, peak #f68f50 |
| H6 re-ignite | f61 to f71 (2.54 to 2.96 s) | The cross flares back to gold (f61 to f64, hue about 36), then becomes a sharp, wide gold crosshair with fine crackle (f65 to f71) | #f4ac3d |
| H7 crackle and cool | f72 to f97 (3.0 to 4.04 s) | Crackle bursts and a crescent. Then the cross cools from gold (hue 34, f72) to red (hue 5, f96) over 24 to 25 frames (about 1.0 s), with a small gold ember ring orbiting it and a red spark spray at upper right from about f84 | Ends #eb2b1e |

**Eruption, 4.08 to 9.08 s** (sheets 14 to 22). It runs about 4.8 s from flash to fade. H2 to H7 and the Lock flow into each other as one reticle sequence; the eruption grows out of it:

| Beat | Frames (time) | What it shows | Size (of band width) |
|---|---|---|---|
| Lock | f98 to f102 (4.08 to 4.25 s, 5 frames) | The red cross reticle shrinks and shifts red to pink to white, with spark motes. This is the anticipation. f96 to f97 are still the full-size red cross of H7 | Cross about 50 % (f97) to 27 % (f100), then a small white star |
| Strike | f103 (4.29 s) | A white bloom ball at the cross centre. A red column drops from the top of the frame, with red horizontal arms. A small yellow disc appears on the ground. The band floods soft peach at once: mean luma 30 on f102, 133 on f103 | Ball about 15 % |
| Bloom | f104 to f105 (4.33 to 4.38 s) | A soft white bloom sphere swells over the peach haze and fades into it. The band's mean luma peaks at 173 on f105. This is not a full washout: the top corners stay darker (luma 54 to 142) and under 30 % of pixels pass luma 200 | Sphere about 65 to 70 % by eye on f104; haze over 96 % of the band |
| Haze dome | f106 to f112 (4.42 to 4.67 s) | A soft orange haze dome (mean luma 167 falling to 111). The red column holds, with red horizontal arms. The yellow ground disc spreads | Disc 15 % to 45 % |
| Contact | f113 to f118 (4.71 to 4.92 s) | A white cross glint at the ground contact on f113 and again on f116 to f117. Yellow and red ring fragments race out horizontally | To 100 % |
| Ring | f119 to f122 (4.96 to 5.08 s) | A full yellow ellipse ring forms. Red flame tongues rise off its rim. A glowing brown-orange bowl shows below the rim from here to f210 (by eye, sheets 16 to 21) | 85 to 93 % (measured f119 to f160) |
| Hold | f123 to f135 (5.13 to 5.63 s) | The ring holds. The inner disc is red-orange, and a white cross glint pulses at the centre | |
| Red streak volleys | f134 to f135, f140 to f142, f150 to f152, f160 to f162, f170 to f172, f180 to f182 | Short thin red vertical streaks flash above the ring for 2 to 3 frames, then vanish. They do not measurably travel (the streak centroid moves under 1 px across f150 to f152), so the frames show neither falling rain nor rising sparks. Gaps: 6 frames, then 10 (0.42 s). A layer across Hold, Fuse and Flames | |
| Fuse | f136 to f146 (5.67 to 6.08 s) | Three or four arched, crackling white tendrils (f136 to f139) collapse into a thin white pillar from the centre. The pillar stays through Flames, to about f186 | Pillar about 3 % |
| Flames | f147 to f186 (6.13 to 7.75 s) | White-hot flame tongues rise from the inner disc around the pillar. As they grow, the ring cools from yellow to a dull olive-yellow. Sparks rise. White horizontal streaks cross the frame from f181; streaks longer than half the width run f184 to f188 | Flames 20 % to 60 % wide, to the top of the band |
| Re-ignite | f187 to f189 (7.79 to 7.88 s) | The flames pale. The yellow ring blazes again and thickens | |
| Dome | f190 to f210 (7.92 to 8.75 s) | A yellow dome inside a thick yellow torus ring, with a white sphere core. The sphere grows, peaks on f202 to f203, then contracts. The two dark shapes at the sides are the gaps between dome and torus; they shrink as the dome grows (dark pixels in the side regions fall by about half from f192 to f204) | Sphere about 30 % (f189), 47 % (f202), 29 % (f208 to f210) |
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

Each hit has these layers:
- **Shape:** a crescent, cross or ring.
- **Core:** a white-hot flash, 1 to 2 frames.
- **Secondary:** shards, sparks, wisps or ember motes.
- **Ground:** rings, a disc or a crater.
- **Light:** a light on the caster or the ground, synced to the shape (V12's character light, V24's glow).
- **Residue:** a cooling colour, a lingering glint, or scorch.

These start 1 to 4 frames apart. None of them is a single mesh.

This matches the nine-clip standard (`outputs/research/styl-vfx/VFX_KIT_PLAN.md`, items 1, 2 and 5): an overexposed hit, sharp tapered shapes, offset layers.

### 2b. V12 spin ring (Guandao class)

| Layer | Roblox build (proposal) | Colour ramp | Count and lifetime | Timing |
|---|---|---|---|---|
| L1 bright band | Two or three stacked crescent Beam ribbons (3 to 6 segments each) on radial attachments around the root, or a thin MeshPart band with a UV wipe, canted a few degrees off the floor plane. Brightness above 1 so bloom catches it (to verify against our Bloom settings) | White, then theme rim, then transparent at the tail. Each spin is 3 frames bright, then 2 dimming | 1 band per spin, 0.17 s at 30 fps | Restarts every 0.33 s |
| L2 dark inner band | A second Beam set just inside L1, darker in value | A darker theme colour. The dark sits **inside** the stroke and is never an outline | 1 per spin | Same as L1, 1 frame later |
| L3 leading glint | A 4-point flare at the band's leading point, attached so it travels with that point | White core, theme tint | 1 per spin, 2 frames at 30 fps (about 0.07 s) | The first frame of each spin, moving with the band on the second |
| L4 ground rings | A flat card with a soft concentric ring-strip texture under the feet that expands and fades, reaching about 70 % of frame width at the reference camera (faint outer ring to about 90 %) | Pale theme tint at 0.6 to 0.8 transparency | 1 to 2 per spin, about 0.3 s | Starts with the band and outlasts it by 2 to 3 frames at 30 fps (4 to 6 at 60) |
| L5 wisps and orbs | A ParticleEmitter of soft white wisps and mist thrown tangentially, plus 1 to 2 bright orbs on an orbit | White to transparent | Wisp count is a pilot target (start at 6 to 10 per spin, 0.3 s); the reference shows only 1 to 2 distinct orbs plus diffuse mist | Through the spin |
| L6 character light | A PointLight on the root in the theme colour, on with each band and off between spins | Theme colour | 1 per spin | Spin frames 0 to 6, off by frame 7 |

### 2c. V24 hit-spark family (H1 to H7)

The shape is a cross flare whose horizontal arm is about twice the vertical, as in ref05.

The colour cools in this order:
1. Gold, #e7c065 to #f4ac3d.
2. Orange, #f68f50.
3. Red, #df512c to #eb2b1e.

The long version (H7) cools gold to red over about 25 frames at 24 fps (about 1.0 s). No short clip shows a full gold-to-red cool: H2 goes from a yellow-white core to a red-pink ring in 5 frames (0.21 s), and H5 dips to red-orange and warms back. So 0.4 s for a light hit is our pilot target, to tune on our own captures, not a measurement.

V24 animates mostly on twos (each drawing held 2 frames, so about 12 drawings a second at 24 fps). That stepped timing is part of its snap; on our side it is a choice to test, not a rule.

Secondary layers:
- A ring that thins as it expands over 4 frames.
- Radial shards.
- Spark motes.
- A small ember ring that orbits the hit after the main flash (H7).
- A segmented bracket ring that expands outward (H3).

V24 draws its rays as hard-edged brush strokes, and that part is not taken (section 6). The rebuild keeps the shape and the cooling and makes the strokes soft: a tapered core with a soft falloff and bloom.

Roblox build:
- A single-emit ParticleEmitter flare (two crossed flare textures, horizontal scaled 2:1). H1's star is 6 coloured rays plus 8 thin white needles.
- A ring-strip Beam arc.
- A spark emitter with VelocityParallel and Squash (as the kit plan lists).
- Colour cooling through a ColorSequence over the particle lifetime.

### 2d. V24 eruption (ritual and ultimate class)

The eruption runs about 4.8 s. Section 1 splits it into 14 rows; here they are grouped into 10 build beats (Strike includes the Bloom; Ring race is Contact plus Ring; the red streak volleys are a layer across Ring hold, Fuse and Flames). This is the order to keep, with its measured lengths at 24 fps:

| Beat | Length | What it does |
|---|---|---|
| Lock | about 0.2 s (5 frames) | The marker shrinks and pales: anticipation |
| Strike | 1 frame, then a 2-frame bloom swell | A bloom ball where the column from above meets the ground; a soft bloom sphere swells and fades into the haze |
| Haze dome | 0.4 s | A soft volumetric dome of light |
| Ring race | 0.2 s | Fragments race out to the full radius |
| Ring hold | 0.6 s | The ring holds; short red streak volleys flash above it, mostly 0.42 s apart, continuing through Fuse and Flames |
| Fuse | 0.4 s | Arched white tendrils collapse into a thin white pillar that stays through Flames |
| Flames | 1.6 s | Flames grow while the ring cools |
| Re-ignite | 0.1 s | The ring blazes again |
| Dome | 0.85 s | A dome inside a thick torus ring; the white sphere core swells to a peak and contracts before the white-out |
| White-out and fade | 0.3 s | The finish |

Roblox build:
- **Pillar:** a cylinder card with a scrolling streak texture (the kit's Pillar).
- **Ring:** a flat ring card or Beam segments, with a soft glowing bowl card below the rim.
- **Dome:** a soft dome inside a torus ring, both soft-edged; the sphere core scales up then down.
- **Flames:** ParticleEmitter flipbook flames, from the soft volumetric smoke and flame sheets made with `docs/vfx/MAKE_FLIPBOOK.md`.
- **Haze dome:** a large soft billboard or a Neon sphere at high transparency (to verify which reads softer).
- **Light:** a PointLight that tracks the beats.
- **Red streak volleys:** a burst emitter above the rim, streaks living 2 to 3 frames. Their direction is ours to choose; the reference shows none.

### 2e. V15 techniques worth taking

| Technique | Ids | What to take |
|---|---|---|
| Colour isolation | All of V15 | Desaturate the world during an ultimate, through a ColorCorrection Saturation dip of about -0.6 for 0.3 to 0.6 s, so the effect is the only colour on screen. For player ultimates and boss phase breaks only, and to verify against our environment grading |
| Impact sequence | E1 | Smear crescent, then starburst, then radial burst with ribbon curls, then ribbon residue, in 5 frames at 29 fps (172 ms), with a faint trace on a 6th. Blue on f40: mean #050371, peak (brightest tenth) #231bbf; magenta core on f40: mean #890047, peak #ac0082 (x 212 to 245, y 406 to 433); red core dot on f41: mean #801b30 |
| Wind slash | E3 | White translucent crescents, a translucent white swirl ring (no refraction) with a flat ground shock ring, about 15 frames. The three black slash streaks become dark tones inside soft strokes. No move is mapped to it yet (section 3) |
| Blade crackle | E4 | Thin wisps crawling over the wielder's body around the hilt (the reference), which we extend onto the blade during a windup |
| Lightning loop and shock crescents | E10 | A piercing beam, then lightning loops at #230fc8 with a white ring flash, then concentric shock crescents and a ring tail |
| Crawling tendrils | E11 | Start on the ground, crawl over the target and cluster at the stab point, with bloom, and a thin dark filament inside each tendril. Measured on f261 to f295 (band x 90 to 480): red cluster mean #902d47, most saturated tenth #b00836; blue mean #3f488f, most saturated tenth #2c4cbc. The earlier #bb4057 and #b3375c were averages that took in the pale bloom |
| Resheathe glint | E13 | A 4 to 6 ray white star (hot core about 25 % of width, ray tips about 60 to 65 %), gone in about 240 ms, then a small hilt glint on the click |

Not taken from V15:
- E2, the gore.
- E5 to E7 and E12, the post edits and outline frames.

Not yet decided: E8 rock burst (a blue lightning-ribbon pinwheel, red lightning, slow-motion rocks and a dust cloud) has no move mapped. It may suit rock and earth moves; the orchestrator decides.

### 2f. Sound

None of the three gives usable effect sound. Here is what each needs, for `elevenlabs-sfx`, all original and from ElevenLabs only:

| Effect | Sounds |
|---|---|
| Spin ring | One whoosh per revolution, pitched by the 0.33 s rhythm. A short shimmer on the glint frame |
| Hit-spark cross | A bright metallic tick on the core frame. A falling sizzle tail as the colour cools |
| Eruption | A low rumble through the lock beat. A deep impact on the strike frame. Crackle through the flames. A rising roar into the dome, cut on the white-out |
| Resheathe | A blade ring on the glint, then a dry wooden click on the hilt glint |
| Cut impact | A sharp air tear on the smear frame, a dense low thump on the burst, a short hiss as the ribbons clear |
| Blade crackle | A thin dry electric crackle through the windup that thickens toward the commit, cut on the release |
| Lightning loop | One snap per bolt on its ring flash (7 at 0.24 s for DescendingThunder), a deeper boom on the last bolt's crescents |
| Tendrils | A low creeping crackle that swells as the tendrils cluster, cut when the grab ends |
| Colour isolation | No new sound: duck the ambience bed while the saturation dip is live (depth a pilot target) |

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
| V12 layered spin ring | Guandao_Art "Crescent Moon Cyclone" (`src/simulation/WeaponSchema.luau`: Startup 26, Active 16, Recovery 34, Arc 360). Also Shen's WheelOfHeaven (Arc 170, Pulses 0 and 0.38) | Replace the single arc with five layers (L1 to L5) plus a character light (L6), restarting each revolution | Client VFX: `src/client/Controllers/CombatVfx.luau` (today `Vfx.arc` is one layer), or the VfxKit Crescent and Shock-ring primitives once they land in `src/` | A capture of one revolution shows bright band, dark inner band, glint, ground rings, wisps and the character light, with the glint on the band's first frame | Keep: the layers, the 3-bright and 2-dimming rhythm, the glint per revolution, the rings outlasting the band. Change: green becomes jade; the ground rings sit on stone and grass |
| V24 hit sparks | Player heavy and art hits, deflect and parry (`CombatFeedback`, `CombatVfx.burst`). Also `BossStrike` on the struck player's client | A cross flare with a 2:1 horizontal arm, a thinning ring, radial sparks, and colour cooling to the theme's dark | `CombatVfx.luau`, `CombatFeedback.luau` | A frame strip shows the core on the contact frame, the ring thinning over 4 frames, and cooling in about 0.4 s (light, pilot target) or 1.0 s (art, measured on H7) | Keep: the shape and the cooling. Change: brush strokes become soft tapered strokes; gold-to-red becomes jade-to-deep-jade for player qi and gold-to-crimson for Asura |
| V24 eruption | Titan MagmaWake (Ritual, Windup 2, Duration 4, Radius 135, Element Magma). Variants: Wu BloodflameRitual (Windup 2.5, Duration 3.5) and the Blazing Sun Awakening ultimate | The 10-beat sequence of section 2d fitted to the server timing: lock across the last 0.2 s of the windup, strike on the windup end, and the flames and dome across the 4 s duration | `src/client/Controllers/BossEffects.luau` (ritual cue path), the kit's Pillar, Ground-plate and Flash primitives | A Play capture of MagmaWake shows every beat in order. The strike lands within one frame of the server's windup end. The dome peaks before the duration ends | Keep: the beat order and the red streak volleys. Change: yellow becomes ember-bronze with a white-hot core. **The full white-out becomes a capped flash** under the rule Q5 settles (INDEX section 5). MagmaWake is a boss move every player sees, so under the recommended answer it takes the `EffectsPreference` cap (0.05 luminance, 0.35 s ramps), not the kit cap of 2 frames at +0.35 |
| V15 E1 impact | Boss perilous cuts: Shen FlowingJian and HesitantMoon; Chimera RendingArc and PhantomDrift (`BossStrike` kind "cut") | Smear crescent, then starburst, then radial ribbons, then ribbon residue, in 5 frames at 30 fps | The `BossStrike` client consumer (new); `BossEffects.luau` | The burst lands on the contact frame and is clear by about 0.2 s (frame 12 at 60 fps) | Keep: the 5-frame build. Change: the black ink splat becomes a dark core **inside** the strokes, with no outline. Blue becomes crimson for Shen phase 2 and Chimera |
| V15 E4 crackle | Zhao LightningSpear windup (0.8 s); Wyrm AzureTail windup (1.15 s) | Thin crawling arcs over the hand, guard and blade during the windup that thicken toward the commit (the reference puts them on the body around the hilt) | `BossEffects.luau`, `WyrmEffects.luau` | Arcs visible through the whole windup and densest in its last 0.15 s | Storm blue, not navy |
| V15 E10 lightning ring | Wyrm DescendingThunder (Count 7, Interval 0.24, Radius 10) | A lightning loop with a white ring flash per bolt, plus one set of shock crescents on the last bolt | `WyrmEffects.luau` | 7 bolts at 0.24 s, each with its ring flash; crescents only on the 7th | Keep: the loop network. Change: the black core goes. Colour is open: the kit plan says storm blue for the Wyrm, but the 10 Dec boss sheet (commit c5885087, BOSS_SHEETS sheet 6, C10) describes Skarn as charcoal and iron, "never blue". See section 6, conflict 9 |
| V15 E11 tendrils | Grabs: CrimsonEmbrace, RidgeMaw, CryptHand. Wu BloodflameRitual | Tendrils crawl from the grab point over the target and cluster at the hold point, with bloom | `BossEffects.luau` | Tendrils reach the target within the grab's active window and clear when it ends | Crimson for Chimera; ember-bronze for Titan's CryptHand; frost white for Baize's RidgeMaw |
| V15 E13 resheathe glint | The end of Jian_Art "Seven Star Flurry" and Dao_Art "Crimson Gale Massacre" (glint at the start of Recovery). The end of Shen FlowingJian's 4th cut | A white 4 to 6 ray star at the blade, then a small hilt glint on the sheath click | `CombatVfx.luau`, `FighterAnimations.luau` (the clip marker for the sheath) | The glint peaks on the first frame of Recovery and is gone in 0.25 s; the click sound sits within one frame of the hilt glint | Keep: the size and decay, and the short light ramp on the ground before the glint. Change: the dark polygon outlines on the floor are dropped (they are ink lines) |
| V15 colour isolation | Player ultimates and boss phase breaks only | A ColorCorrection saturation dip while the move's effect is live | `CombatFeedback.luau`, gated by `src/shared/EffectsPreference.luau` | Saturation dips and recovers within 0.6 s. It is off under reduced effects | New. Never on a boss warning |

**Not adapted:**
- E2 gore.
- E5 and E6 one-frame flat red and posterised frames.
- E7 datamosh.
- E12 threshold and outline impact frames.
- E9 rain backdrop, except as ultimate speed lines, which the kit plan already allows.

**Not mapped yet:** E3 wind slash (in 2e, no move chosen) and E8 rock burst. The orchestrator assigns or drops them.

## 4. Ordered work lists

Every item ships with its section 2f sound, made by `elevenlabs-sfx`. Each proof also answers rubric 8: the sound's onset is within one frame of the core flash, or of the beat it belongs to.

### styl-vfx

1. **Five-layer spin ring for Guandao_Art**, plus the character light.
   - Proof: a 60 fps Play capture of one art.
   - Every revolution has all five layers and the character light, which is on with the band and off between revolutions.
   - The glint is on the band's first frame and travels with the leading point on the next.
   - The band is bright for 3 to 4 frames at 30 fps (6 to 8 at 60), and the ground rings outlast it by 2 to 3 frames at 30 fps (4 to 6 at 60).
   - The rings reach about 70 % of screen width at the reference framing (pilot target; convert to studs at our camera).
   - No layer has an outline.
2. **Hit-spark cross family**, for player heavies and arts and for the struck-player `BossStrike`.
   - Proof: a frame strip of one heavy hit.
   - The horizontal arm is 1.8 to 2.2 times the vertical.
   - The ring thins over 4 frames.
   - The colour cools to the theme's dark in 1.0 s on an art (measured on H7) and in about 0.4 s on a light hit (pilot target; no short V24 clip measures it).
   - The stroke edges have soft falloff, with no hard edge visible at 2x zoom.
3. **Resheathe glint for Jian_Art and Dao_Art.**
   - Proof: a capture at 1080p.
   - The hot core (pixels within 20 levels of peak white) spans 20 to 30 % of screen width at the default camera, and the soft ray tips reach 55 to 65 %. Measure both.
   - The peak is 1 to 2 frames.
   - It is gone by 0.25 s.
   - A short ground light ramp (about 7 frames at 30 fps) leads the glint.
   - The hilt glint is within one frame of the click SFX.
4. **Five-frame cut impact** (E1 adapted), on the `BossStrike` "cut" consumer.
   - Proof: a 60 fps capture.
   - Burst start is within one frame of `at`.
   - It is clear by frame 12 at 60 fps (the reference: 5 frames plus a faint trace at 29 fps, 207 ms).
   - The dark is inside the strokes only.
5. **MagmaWake eruption**, with the boss owner.
   - Proof: a Play capture against the server's windup end and duration.
   - The beats appear in the section 2d order.
   - Every player sees MagmaWake, so under Q5's recommended answer its flashes take the `EffectsPreference` cap: whole-frame luminance change at most 0.05, ramps of at least 0.35 s. The kit cap (+0.35 for 2 frames) does not apply.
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
9. **Blade crackle** (E4 adapted), for Zhao's LightningSpear and the Wyrm's AzureTail windups, with their owners.
   - Proof: a capture of each windup.
   - Arcs are visible through the whole windup and densest in its last 0.15 s.
   - No dark smoke frame (the reference's f95 and f96 are not taken).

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
   - Proof: a capture of each, with timings as in styl-vfx items 6 and 9.
3. **Shen and Chimera owner:**
   - the cut impact on FlowingJian, HesitantMoon, RendingArc and PhantomDrift;
   - crimson tendrils on CrimsonEmbrace;
   - the resheathe glint after FlowingJian's 4th cut.

   Proof: a capture per move.
4. **Wu owner:** a BloodflameRitual eruption variant in crimson.
   - Proof: a capture.
   - The beats follow section 2d, fitted to Windup 2.5 and Duration 3.5.
5. **Zhao and Bull owner:** blade crackle on the LightningSpear windup (with styl-vfx item 9).
   - Proof: a capture with the arcs densest in the last 0.15 s.
6. **Baize owner:** frost tendrils on RidgeMaw.
   - Proof: a capture.

## 5. Review rubric (for agy-worker and codex-worker)

| # | Question (yes/no) | What to measure |
|---|---|---|
| 1 | Does each hit have at least 4 distinct layers in one frame (shape, core, secondary, ground or residue)? | Count the layers on the peak frame of a 60 fps capture |
| 2 | Do the layers start at different times? | Frame of first appearance per layer; at least 3 distinct start frames |
| 3 | Is the white core 1 to 2 frames and within its flash cap? For the player's own hits and ultimates, the kit cap: brightness lifted by at most 0.35, at most 3 flashes a second. For boss moves and anything other players see, the `EffectsPreference` cap (Q5): at most 0.05, with ramps of at least 0.35 s | Mean-luma jump per frame from the capture |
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
   - V15 E1 has a black ink-splat burst, E3 black slash streaks, E10 a black spiky core, and E13 dark polygon outlines on the floor.
   - V15 E12 has 1-bit threshold and edge-detect outline frames.
   - V24 draws its rays as hard brush strokes and its ring and dome as flat posterised yellow fills.

   All of these are rebuilt soft. The dark tones stay only inside strokes, as `VFX_KIT_PLAN.md` allows.
3. **The kit plan conflicts with the 9 Dec rule.** `outputs/research/styl-vfx/VFX_KIT_PLAN.md` still prescribes toon smoke: "chunky, cel-shaded puffs" with "two value bands with a hard edge". The 9 Dec rule bars cel bands. This is not from these videos; I found it while reading the context. The orchestrator should settle it.
4. **Photosensitivity.**
   - V24 lifts the band's mean luma from 30 to 133 in one frame (f102 to f103), peaking at 173 on f105 and staying above 110 to f112, and has two full-white frames plus a fade (f211 to f218).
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
  - Optional: whether a Glass or ForceField part reads better than a soft translucent ring card for E3's air ring. The reference shows no refraction, so this is not required.
  - Whether a ColorCorrection change lands on the same rendered frame as the cue.
  - The Beam and particle cost of five layers per Guandao revolution, against the 06 perf budget.
  - Whether Bloom picks up Beam brightness above 1 in our lighting.
- Proportions are of the content band or the frame as stated. They are not yet converted to studs at our camera distance.
- agy reports a dark-red cross pattern on V24's basin floor (f122 to f155). Not checked.
- Audio claims (V15 bed, drop and tempo; V12 speech level; V24 transients) were not re-measured in the second review; agy could not hear them.

## agy second review, 10 Dec 2026

agy reviewed from the contact sheets only. Each claim was checked on the per-frame JPEGs in `all/` (crops, contrast stretches and numpy samples, regions stated in the lines above). Verdicts:

**Claims of error**
- V12 "talking head with the before and after looping": confirmed. A scan of all 828 frames finds the green band only in f48 to f84. Row rewritten.
- V12 spin "on water": confirmed. The after floor is a flat dark-blue plane with a straight edge, no wave texture; the rings are an effect layer. Water removed from the probe row, V12 rows, L4, 2b and section 3.
- V12 before slash f36 to f43, peak #e0125c: confirmed. Three pulses f35 to f37, f41 to f43 and f47; slash pixels average #4a0519, brightest tenth about #71022e to #78022a; #e0125c was the caption box (#da1860). agy's by-eye #800c1e to #a81028 is a little bright.
- V12 rings outlast the band by about 1 frame: confirmed as 2 to 3 frames (f72 to f74 after the band ends on f71). L4, timing table, 2b and styl-vfx item 1 changed.
- V12 glint "can linger to frame 1": confirmed as moving. It travels with the leading point to the band's left end on f57, f67, f77. L3 and 2b changed.
- V15 E1 "gone at f43, 4 frames": confirmed in part. Blue pixels run f39 to f43 (5 frames, 172 ms) with a 230-pixel trace on f44. E1 row, 2e, section 3 and styl-vfx item 4 (now five-frame, clear by frame 12 at 60 fps) changed.
- V15 E3 "refracting" ring to f60: confirmed. No refraction is visible, and the ring trails to about f64. Row, 2e and the engine-check line relabelled.
- V15 E4 crackle on the sword, one smoke frame: confirmed. The wisps are on the body around the hilt; smoke is f95 and f96.
- V15 E7 "not in-engine": confirmed. The datamosh overlays in-engine ring, debris and lightning footage.
- V15 E9 rain at 7.2 to 7.7 s and 12 to 13.8 s: confirmed wrong. Rain runs about f194 to f420.
- V15 E11 starts f253: confirmed. Tendrils start on the ground at f250 and return f308 to f317.
- V15 E12 "1-bit": confirmed wrong. The bright frames hold about 37 % mid-grey pixels.
- V15 E13 core "gone by f409", "hexagonal" lines: half confirmed. The luma-over-235 core is gone by f409 (the old line was right), but a luma 200 to 235 core shows on f409 and fades by f411; both are now stated. The floor marks are irregular 4- to 6-sided polygons.
- V24 H1 8 red rays: confirmed. 6 red rays, 8 white needles.
- V24 H3 brackets fly out on f30: confirmed. They are present from f28 and expand on f30 to f31.
- V24 H5 cools to orange-red: confirmed. Hue dips to about 15 on f45 to f48, then warms back to 21 to 27.
- V24 Lock f96 to f102 (0.25 s): confirmed in part. f96 and f97 are still the full red cross; shrinking and the pink shift start on f98 (5 frames, about 0.2 s), not f99 as agy says. Lock rows in sections 1, 2d and 3 changed.
- V24 3-frame 100 % washout: confirmed in part. There is no white washout; the band floods soft peach from f103 (mean luma 30 to 133), peaks at 173 on f105 with darker corners, and stays above 110 to f112. agy's "f105 identical to f106" is refuted (luma 180 against 167). Table rows and conflict 4 changed.
- V24 ember rain falls: refuted for both readings. The streaks flash in place for 2 to 3 frames (centroid moves under 1 px across f150 to f152), so neither falling nor agy's "shoot upward" is shown. agy's 6-frame first gap and sixth volley at f180 to f182 are confirmed. Renamed "red streak volleys".
- V24 white streaks f181 to f186: confirmed in part. Streaks appear from f181; rows with a white run longer than half the width occur on f184 to f188, the longest about 54 % of width.
- V24 Dome horn gaps open: confirmed wrong. The side gaps shrink (dark pixels about halve from f192 to f204); the sphere grows from about 30 % to 47 % (f202), not agy's 42 to 45 %, then contracts to 29 %, not 33 to 36 %.

**Missed items**
- V12 character light: confirmed (G minus R 45 to 66 on spin frames 0 to 6, about 18 between). Added as L6 in sections 1, 2b, 3 and styl-vfx item 1.
- V12 canted, stacked ribbons: confirmed in part. Stacked ribbons yes; the on-screen cant measures 6 to 13 degrees, not 15 to 20, and camera tilt is not separated.
- V12 orbiting orbs and mist: confirmed; added to L5. The 6 to 10 wisp count is relabelled a pilot target.
- V12 spin 1 cuts in mid-spin: confirmed as far as the frames show (no glint on f48, 8 frames to f56).
- V12 duplicate frames: found in this review (f52, f55, f61, f64, f70, f73), so spin frame counts are ±1.
- V24 on twos and one continuous reticle sequence: confirmed (alternating large and near-zero frame differences from about f120). Added to the probe row, 2c and the eruption intro.
- V24 f67 to f71 missing: confirmed. H6 now runs f61 to f71, H7 f72 to f97.
- V24 outer crater bowl and persistent pillar: confirmed by eye and added. The Fuse tendrils (f136 to f139) were added. The basin cross pattern was not checked (Unverified).
- V15 E3 ground shock ring and black streaks, E10 beam and lightning to f244 with the f249 tail, E11 black filaments and the f276 to f277 cut, E13 light ramp (f400 to f406) and chest bloom: confirmed and added.
- E4 missing from styl-vfx, wrong pointer in boss item 2: confirmed. Added styl-vfx item 9; boss items 2 and 5 point to it.
- E3 and E8 undecided: confirmed. Both listed as not mapped, for the orchestrator.
- Sound missing for five effects and from section 4: confirmed. 2f gained cut impact, blade crackle, lightning loop, tendrils and colour isolation rows; section 4 now requires each item's sound and rubric 8.
- Flash-cap contradiction: confirmed. styl-vfx item 5 and rubric 3 now follow Q5 (`EffectsPreference` cap for boss moves and effects others see, kit cap for the player's own hits and ultimates).
- Beat count 12, 14 and 10: confirmed. Section 1 has 14 rows, 2d groups them into 10 build beats, and both say so.

**Unsupported**
- V24 short-spark cooling of 0.4 s: confirmed unsupported. H2 changes colour in 0.21 s; no short clip cools gold to red. 0.4 s is now a pilot target in 2c, section 3 and styl-vfx item 2.
- V12 wisp count: confirmed unsupported; pilot target.
- Hex values: E11 confirmed as washed out by the bloom; remeasured (#b00836, #2c4cbc as most-saturated tenths). V12 #e0125c confirmed as the caption. Other hex values stand with the ±10 note.
- 4 fps sheet offset: confirmed. Stamps run 2 to 4 frames early in all three videos; a note was added under Raw files.
- Audio, probe data and repo references: not re-checked here; they stand as measured by the watcher and critic.

**agy's own measurements, where they differ from ours**
- V12 rings at 65 to 75 % of width: about 70 % for the clear rings, up to 90 % for the faint outer one (estimate).
- V15 E1 crescent 65 to 70 % on f39: refuted; 52 % on f39, 65 to 69 % on f40 to f43. Magenta about #c814a0: refuted; f40 core mean #890047, peak #ac0082.
- V15 E11 red about #e01830 to #ff2442: refuted as too bright; the most saturated tenth is #b00836.
- V24 H5 arm 45 to 50 %: measured 50 to 53 %.
- V24 ring 95 to 100 % wide: refuted; 85 to 93 % from f119 to f160.

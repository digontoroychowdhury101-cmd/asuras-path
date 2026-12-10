# 04 VFX and SFX reverse-engineering: creator reference videos, 10 Dec 2026

Watcher: Opus. Owners: `styl-vfx` (VFX), `elevenlabs-sfx` (audio), Combat Systems (cue timing).
Frames, sheets, bursts, audio, spectrograms and waveforms: `C:/Users/disha/Downloads/asura-creator-videos/04_vfx_sfx_reverse/`.
Linked from `docs/reference/creator-videos-2026-12-10/INDEX.md`.

Creator's note on both videos: "vfx and sfx that you need to be able to reverse engineer and adapt to our own game and all our own vfx/sfx".

| Video | Probe | What it is |
|---|---|---|
| `v15025gf0000dcbnhrfog65kli3lcieg.mov` (V1, "lotus") | 28.78 s, 30 fps, 863 frames, 480x854 portrait, H.264; AAC 44.1 kHz stereo | A TikTok by @lokio289: "How did I design this SFX for the VFX by Claude?" A violet lotus domain effect (VFX credited "Rnek") scored by a Claude skill called `/sfx-designer` |
| `v15025gf0000dccgpl7og65r4k7vul90.mov` (V2, "data dome") | 36.37 s, 30 fps, 1091 frames, 480x854, H.264; AAC 44.1 kHz stereo | The same poster and format, on a blue hologram "data dome" effect, also by Rnek |

Both videos are the same template. A silent-VFX hook plays first, then a 4-step explainer of an SFX workflow, then "THE RESULT / sound on" with the effect scored. So each teaches two things: **a VFX structure** and **an SFX production method**. The method is the larger lesson for us.

Sheets (every tile stamped with time and source frame number, at most 16 tiles, at most 2400 px wide):
- V1: `..._dcbn..._sheet_01` to `_08` (whole video at 4 fps). Bursts at 30 fps: `_burst_lands_sheet_01`, `_02` (src 525 to 556); `_burst_implode_blast_sheet_01` to `_04` (src 645 to 708). Plus `_spectrogram.png` and `_waveform.png`.
- V2: `..._dccg..._sheet_01` to `_10` (whole video at 4 fps). Bursts at 30 fps: `_burst_dome1_sheet_01`, `_02` (src 730 to 761); `_burst_target_launch_sheet_01` to `_05` (src 760 to 839); `_burst_dome2_sheet_01`, `_02` (src 940 to 971). Plus `_spectrogram.png` and `_waveform.png`.
- Raw frames: `<stem>/f4/` (4 fps), `<stem>/all/` (every frame, `a_NNNN.jpg` = source frame NNNN-1), `<stem>/<stem>.wav` (mono 44.1 kHz).

Transcript: the video-analyzer `get_transcript` failed with "No speech-to-text backend available" (no Whisper installed). The spectrograms show no formant bands and no syllable-rate modulation. Under the explainer the only content is sustained harmonic lines that glide, which is a music bed. **I found no speech.** All text below was read from the frames.

## 1. What each video shows

### V1, the lotus domain

| Time (s) | Source frames | On screen (text exact) |
|---|---|---|
| 0.00 to 7.10 | 0 to 213 | Hook. Caption "How did I design / this SFX for the VFX / by Claude?" (third line in orange), subcaption "(VFX cre: Rnek)". Below it is a 16:9 game shot: a beam drops (0.1 s), a pink ground burst (0.4 s), a violet domain with lightning veins and a thorn ring framing the screen (0.6 to 4.1 s), dark (4.4 to 5.1 s), then a bloom blast (5.4 to 6.9 s). Sound plays under it |
| 7.10 to 8.85 | 213 to 265 | "STEP 1 / Download a clip of your no-sound VFX", over the domain clip |
| 8.85 to 11.55 | 266 to 346 | "STEP 2 / Run my Claude skill /sfx-designer". A Claude desktop chat with a video attached, then the slash menu (`/sfx-designer`). Then a checklist: "Check setup and get the video", "Study the picture frame by frame", "Interview and write brief", "Write concept and beat sheet", "Pick and measure sources", "Build recipe, render, measure, fix", "Put sound on video and deliver". Five are ticked; "Build recipe" is spinning |
| 11.55 to 14.05 | 347 to 421 | "STEP 3 / It interviews me / like a sound designer". Question "What style should the reel have?" (2 of 4): "Hybrid game-cinematic (Recommended)", "Real recordings (guns, explosions, water, beasts) plus magic and energy layers, like Riot or Valorant skill sounds"; "Anime / stylized", "Exaggerated whooshes, crisp cracks, big glue-compressed hits"; "Realistic / gritty", "Military and physical, magic kept understated"; "Other". Question 3 of 4: "Should there be a background bed or music under the reel, or only SFX?": "SFX + dark room tone (Recommended)", "A quiet dark-hall air bed carries the silences so nothing is dead-digital; no music"; "SFX only", "Pure silence between skills"; "Add a music bed", "A tonal underscore (I would tune the magic to it)"; "Other". Questions 1 and 4 are not shown |
| 14.05 to 15.00 | 422 to 449 | "STEP 4 · UNDER THE HOOD / 89 layers / 80 real recordings + 9 synth", over a stepped layer timeline (pink bars early, yellow bars late; it reads as a DAW-style layer list) |
| 15.00 to 15.75 | 450 to 472 | "every layer is code / pitched, filtered, timed", over JSON (transcribed below) |
| 15.75 to 16.80 | 473 to 503 | "timed to the frame / every hit on its picture frame", over a waveform with markers "LANDS 2.95s", "IMPLODE 6.98s", "BLAST 7.93s" |
| 16.80 to 17.50 | 504 to 524 | "measured, not guessed / Claude can't hear, so it measures": "-11.24 LUFS loudness", "-1.0 dB true peak", "21/22 checks passed", "89 stems rendered" |
| 17.50 to 24.70 | 525 to 741 | "THE RESULT / sound on", then credit "VFX: Rnek / SFX: Claude + /sfx-designer". The full effect, zoomed in, with sound |
| 24.75 to 28.78 | 742 to 863 | TikTok end card "@lokio289", with its outro sting |

The JSON layer, verbatim as far as it is legible:
```
"name": "crimson-blast-crunch",
"role": "Crimson Explosion: crispy mid crunch at t…",
"at": 7.935, "gain_db": -3.0, "jitter": { "time_ms": 0 },
"source": { "gen": "sample", "path": "freesound/fs397596.mp3", "start": 0.28, "dur": 1.6 },
"chain": [ { "op": "distort", "drive_db": 22, "mode": "hard", "mix": 0.8 },
           { "op": "bandpass", "freq": 1200, "width_oct": 2.5 }, …
```

### V2, the data dome

| Time (s) | Source frames | On screen |
|---|---|---|
| 0.00 to 8.10 | 0 to 243 | The same hook caption, over a dark void. A glass-crystal snowboarder figure sends a cyan tether to a floating particle disc. Hex and pentagon cages form (1.1 to 2.6 s), a ground sigil, a holographic table outlined in cyan, three beams that turn violet, then pink, then one red laser (4.1 to 6.9 s), and a blue dome blast (7.1 to 7.9 s) |
| 8.10 to 9.90 | 244 to 296 | "STEP 1 / Download a clip of your no-SFX VFX" (note "no-SFX" here, "no-sound" in V1) |
| 9.90 to 12.30 | 297 to 369 | "STEP 2 / Run my Claude skill /sfx-designer". The slash menu also lists `skill-doctor`, `security-review`, `send-to-project`, `config`, `anthropic-skills:skill-creator` |
| 12.30 to 14.10 | 370 to 423 | "STEP 3", the same two interview questions |
| 14.10 to 15.00 | 424 to 449 | "254 layers / 186 real recordings + 68 synth" |
| 15.00 to 15.80 | 450 to 473 | "every layer is code". The same JSON, with `"at": 16.565` |
| 15.80 to 16.80 | 474 to 503 | "timed to the frame", markers "DATA DOME 9.5x s" (the last digit is hidden by an overlapping label) and "LAUNCH 12.05s" |
| 16.80 to 17.50 | 504 to 524 | "-11.21 LUFS loudness", "-1.0 dB true peak", "36/38 checks passed", "254 stems rendered" |
| 17.50 to 32.37 | 525 to 970 | "THE RESULT / sound on". Two dome cycles plus a lock-on launch |
| 32.37 to 36.37 | 971 to 1091 | End card (first card frame src 971, agy second review) with the outro sting |

### Clip time against video time (derived)
- **V1:** the labels LANDS 2.95, IMPLODE 6.98 and BLAST 7.93 fall on the picture at 17.833, 21.833 and 22.733 to 22.800 s. So in the result section, clip time = video time − 14.88 s.
- **V2:** LAUNCH 12.05 falls at 26.967 s, so the offset is −14.92 s. DATA DOME then sits at about clip 9.6 s (video 24.53 s). The JSON's `at 16.565` lands at video 31.49 s, the second dome strike.

So the "crimson-blast-crunch" layer sits on the blast in both scores, but not on the first impact frame. V1 `at 7.935` maps to video 22.815 s (src 684), 2 frames after the shell's first frame (src 682) and on the frame it makes its biggest jump. V2 `at 16.565` maps to 31.485 s (src 944), 1 frame after the strike (src 943), on the outer-shell frame. The audio agrees (10 ms RMS, re-measured 10 Dec): V1 main onset 22.80 s, V2 31.47 s. Working rule: the mid-crunch and boom land 1 to 2 frames after the first impact frame, on the biggest expansion frame, with zero jitter; a soft lead-in may start on the impact frame itself. V2's slide still reads "crimson-blast-crunch" / "Crimson Explosion" for a blue dome, so the poster probably reused V1's slide and changed only `at`; treat the V2 JSON as weak evidence.

### Audio transcription: sound events (50 ms analysis hop; dB is RMS of the mono mix)
Under steps 1 to 4 (V1 7.1 to 17.5 s, V2 8.0 to 17.5 s) a melodic music bed plays at about −20 dB RMS, with nothing above 8 kHz. That is the poster's own track and not reference material.

**V1, result section** (the clip offset is −14.88 s):

| Video t (s) | Clip t | Event | Band and level |
|---|---|---|---|
| 17.50 to 17.75 | 2.62 to 2.87 | Rising air/hiss as the glow descends the sky beam | Centroid 1.7 to 3.0 kHz, −22 dB |
| 17.80 | 2.92 | **LANDS**: sharp crack | +7.4 dB onset, centroid 4.7 to 4.9 kHz, −15 dB, 8 kHz+ band at −23 dB |
| 18.10 | 3.22 | Low thump under the burst | 150 to 600 Hz dominant, −15.6 dB |
| 18.8, 19.2, 19.3, 20.0 | 3.9 to 5.1 | Electric crackle ticks (the veins) | Centroid 1.4 to 2.7 kHz, −21 to −25 dB |
| 20.70 | 5.82 | Whoosh/thud (src 621). The first petals open at src 584, about 1.2 s earlier; this lines up only with a small petal flare at src 619 to 623. Recheck before using it as a sync reference | +8.3 dB, 150 to 600 Hz |
| 21.60 | 6.72 | Crack: the ring starts to contract | Centroid 5.1 kHz |
| 21.85 | 6.97 | **IMPLODE**: crack plus shatter | +5.9 dB, centroid 3.4 kHz |
| 22.20 to 22.50 | 7.32 to 7.62 | Suction riser; highs rise to −26 dB | 8 kHz+ band climbs |
| 22.55 to 22.70 | 7.67 to 7.82 | **Silence gap**: re-measured at a 10 ms hop, −25 to −28 dB for about 150 ms (4 to 5 frames), 11 to 14 dB under the riser just before it. Then a soft lead-in, −16 to −22 dB, 22.71 to 22.79 (on the shell's first frames, src 682 to 683) | Spans the bud's last bright frames and the dark frames 680 and 681 |
| 22.80 | 7.92 | **BLAST**: sub boom (src 684, 2 frames after the shell's first frame) | +8 dB, centroid 75 to 140 Hz, −8 dB RMS for 1.0 s |
| 23.90 | 9.02 | Boom tail gone | −18.7 dB |
| 24.10 to 24.40 | 9.2 to 9.5 | Sparkle tail (falling motes) | Centroid 3.4 to 6.7 kHz, −17 to −23 dB |

**V2, result section** (the clip offset is −14.92 s):

| Video t (s) | Event |
|---|---|
| 17.8 to 19.0 | Soft data chirps, centroid 1.3 to 2.1 kHz, −21 dB |
| 19.15, 19.30 | Tether pulses (cyan orb), centroid 3.8 kHz |
| 20.55, 20.75 | Violet flare and cage materialise, +5 dB |
| 21.0 to 22.0 | Bright glitch texture, centroid 2.7 to 3.6 kHz |
| 23.0 to 24.0 | Bleeps as the three cube icons rise, centroid 5.1 to 5.8 kHz; 23.95 is +10.8 dB |
| 24.50 to 25.30 | **DATA DOME**: onset 24.50, sub boom 24.6 to 25.3 (−10.5 to −12 dB, centroid 100 to 300 Hz) |
| 25.85 | Lock-on: the reticle appears, centroid 4.3 kHz |
| 26.2 to 26.6 | Targeting ticks, centroid up to 10.9 kHz |
| 26.95 | **LAUNCH**: +6.4 dB, 150 to 600 Hz body, with a hiss tail |
| 28.35 to 29.2 | Diagonal scanner beams sweep the table (src 851 to 881), then three beams drop: −15 dB, centroid 2 to 2.8 kHz |
| 29.60 | Beams converge, +8 dB |
| 30.4 to 31.0 | Laser charge, centroid 2 to 3.6 kHz |
| 31.45 to 32.2 | **Second dome**: crack at 31.45, main onset 31.47 (src 944, 10 ms hop), sub boom 31.6 to 32.1 (−7 to −8 dB). The quiet dip before it is short: about 30 ms, about 6 dB down (31.40 to 31.42) |

**Measured in the TikTok copies** (ffmpeg ebur128, mono, music included): V1 result is −18.5 LUFS integrated (LRA 5.8 LU), V2 result −18.7 LUFS (LRA 3.7 LU). The −11.2 LUFS shown on screen is their master before TikTok normalised it.

## 2. The technique, broken down

### 2a. The SFX method (the main lesson)
1. **Picture first.** Study the silent clip frame by frame and write a beat sheet of named picture events with clip times (LANDS 2.95, IMPLODE 6.98, BLAST 7.93). Every sound layer is placed by `at` in seconds on that clock.
2. **An interview fixes the style before any sound is chosen.** There are 4 questions; we saw 2: the style family (hybrid game-cinematic, anime/stylised, realistic) and the bed (SFX plus dark room tone, SFX only, or a music bed). The recommended bed is a quiet room tone under the whole cue, "so nothing is dead-digital".
3. **Many thin layers, each a short text recipe.** V1 has 89 layers (80 recordings, 9 synth) for an 8 s effect, about 11 per second. V2 has 254 (186 recordings, 68 synth) for about 17 s, about 15 per second. Each layer records:
   - name and role;
   - `at` (start, s) and `gain_db`;
   - `jitter.time_ms` (0 on the main hits);
   - source: sample path, `start` offset into the file, `dur`;
   - an effect chain, for example hard distortion at 22 dB drive mixed at 0.8, then a 1.2 kHz bandpass 2.5 octaves wide, giving a "crispy mid crunch".
4. **Render, then measure; never judge by ear alone.** The script checks integrated loudness, true peak and a checklist (21 of 22 and 36 of 38 passed), and renders every stem separately.
5. **The anatomy of a big hit, read from the audio above:**
   - an anticipation riser (air or suction, highs climbing over about 0.3 to 0.6 s);
   - a **near-silence** right before contact: V1 about 150 ms (4 to 5 frames), 11 to 14 dB under the riser, then a soft lead-in on the impact frame; V2 only about 30 ms and 6 dB;
   - a transient crack (4 to 5 kHz centroid, under 50 ms);
   - a mid crunch (distorted, bandpassed near 1.2 kHz);
   - a sub boom (60 to 140 Hz, about 1.0 s decay);
   - a high sparkle tail (3 to 7 kHz, 0.3 to 0.5 s) as the debris falls.

   Small events (vein crackles, glitches, bleeps) sit 10 to 15 dB under the main hits.

### 2b. V1 VFX, layer by layer
F0 = source frame 525 (first frame of the result). At F0 a winged caster lies on the floor under a floating pink lotus, a thin beam runs from the sky to her, and a small white glow is descending the beam. At F+10 caster and lotus are replaced by the seed bud and the burst fires. There is no camera move in the result after src 533 (see layer 15). At 30 fps. Colours come from frame pixels: "core" is the brightest 0.5%, "body" the dominant saturated cluster. The TikTok re-encode shifts colour, so read these as targets for hue and value, not exact values.

| # | Layer | Likely build in Roblox (to verify per item) | Shape and texture | Colour ramp | Size and transparency over life | Count | Timing (frames from F0) | Matching sound |
|---|---|---|---|---|---|---|---|---|
| 1 | Sky tether and descending glow (agy second review: corrected) | A Beam from the sky to the caster, thin (about 1% of screen width), plus a glow sprite sliding down it | Thin straight streak; soft glow ball; a pink lotus halo over the caster that shrinks as the glow nears | Core #F5D6FB, glow #DB6BCA | Halo and glow shrink 1.0 to 0.4 as the glow nears the ground | 1 beam, 1 sprite | Glow F0 to F+10; **beam F0 to F+17, gone at src 543** | Air riser, 1.7 to 3 kHz, −22 dB |
| 2 | Falling petals | ParticleEmitter, slow, drifting | Small petal cards | #DB6BCA | Small, fade at end | about 6 visible | F0 to F+10, again after the blast | none |
| 3 | Land burst | Single-emit flipbook burst plus a ring | Bright spiky starburst on the ground, flat to camera | Core #FBF4FD, rim #B54487 | Re-measured (pink-or-white mask, rows 300 to 470 of `all/`): 33% of frame width on its first frame F+10 (white core alone 25%), 37% F+11, 49% F+12, 79% F+13, 90% F+14, 100% F+15. It appears big on frame 1; there is no grow-from-zero | 1 | Starts F+10 (src 535) | **LANDS crack** on F+10, low thump at F+18 |
| 4 | Swirl ring | Beam arc segments or a ring card, rotating | Partial crescent arcs, soft edge | #D0306F to #B054A8 | Expands 0.3 to 1.1 of screen width over 5 frames, then holds as the domain edge | 3 to 4 arcs | F+12 to F+20 | Whoosh |
| 5 | Lightning veins | Polyline Beams on the ground, regenerated | 10 to 14 branched jagged strands with tiny thorn barbs, radiating from the seed | Peak core #FEF4FE, rim #BF418B; at hold #903692 | White and thick at F+15 to F+19; thin and violet by F+24; flicker while holding | 10 to 14 | Peak F+15 to F+19; hold to F+121 | Crackle ticks 1.4 to 2.7 kHz, 4 over 1.2 s |
| 6 | Domain floor | Ground disc (decal or card) with a dark vignette inside | Dark violet pool with ripple rings | Shadow #2E0839 to #301D46, ripple #CA7AD7 | Full radius from F+20, holds | 1 | F+20 to F+157 | Room-tone hum |
| 7 | Seed bud | Mesh with a glow material | Lotus bud | Pink #F0A0B0 to #FEEBFE when charged | Constant | 1 | F+10 to F+157 | none |
| 8 | Petal wings (timing corrected, agy second review) | Two large glow cards behind the bud, then a second tier | A periwinkle-blue flash behind the bud, then magenta lotus petals | Flash #7888F5 to #B8C8FF (agy sample); petals #AA26B4 | Blue flash F+51 to F+52 and F+55 to F+57 (src 576 to 577, 580 to 582); first magenta pair open F+59 to F+61 (src 584 to 586) and holds; second tier F+77 to F+80 (src 602 to 605). Measured as magenta-pixel share in boxes either side of the bud | 2, then 5 to 6 | F+51 to F+122 | See the 20.70 s caveat in section 1 |
| 9 | **Implode** | Ring contracts; blue petals flare; the ring tears | Ring arcs; periwinkle-blue translucent petals behind the bud (src 649 to 653); then a ruffled dark-violet ring with white edges that tears into fragments (src 653 to 656). It reads as one torn ring, not separate flakes | #AA26B4, white edges, blue #7888F5 to #B8C8FF | Ring radius 1.0 to 0.3 of screen over 8 frames (F+122 to F+130, not re-measured) | One torn ring (the earlier "20 to 30 flakes" was not countable) | F+122 to F+131 | Crack at F+123, **IMPLODE** crack at F+130 |
| 10 | Inward speed streaks | Gather streaks (VelocityParallel particles, inward) | Thin white streaks aimed at the bud | #FEF5FE | Short, 2 to 4 frames each | about 12 to 20 at once (eye count) | **F+128 to F+135 (src 653 to 660), about 7 frames; none from src 661** | Suction riser |
| 11 | Light shafts in an X | 4 to 6 Beams or cards on the bud, additive | Soft wide cones: 4 main rays in an X, plus 1 to 2 fainter near-vertical rays by src 677 | #A933BA to #D150D4 | Grow over the hold | 4 main, up to 6 | F+131 to F+157 | Riser |
| 12 | Bud brightness pulse | Emission or Highlight swap | Bud dims on frames 656, 660, 664, 668, 672 (deep) with shallower dips on 662, 666, 670, 674 (critic, bud-region luma 166/138/178... on `all/`). Second-review re-measure, box x 190-300, y 170-390: deep dips 650 (129), 654 (121), 656 (123), 660 (118), 664 (121), 668 (122), 672 (116) against about 142 to 152; shallow 662 (128), 666 (131), 670 (136), 674 (128); no dip 675 to 679; then 680, 681 (107). The 1-in-4 cadence holds from 656 to 672; 650 and 654 are earlier single dims | Dim #7B3099 to bright #F3DAF9 | **A deep dim every 4 frames (7.5 Hz) with a weaker alternate-frame dip (15 Hz)** | — | F+131 to F+149 | none |
| 13 | **Dark beat** | Picture dims | Bud dark, rays dim. The dim is **local**: critic re-measure (480x854 frames in `all/`) gives whole-frame mean luma 52 to 50 (-4%), and a centre box round the bud 112 to 82 (-27%). The 107/68 figures were not reproducible | Bud region luma 112 to 82 | 2 frames (src 680, 681) | — | F+155, F+156 | **Silence gap** of about 3 frames |
| 14 | **Blast shell** | Flattened translucent bubble, Fresnel-like rim, expanding (a squashed hemisphere, wider than tall, hugging the ground) | Translucent pink-white lens with a white ruffled rim; then a thin magenta spherical rim (src 685 to 688) | Rim #FEF3FE, body #D065D9 | About 0.4 to 0.6 of frame width at src 682 (eye 0.42; a luma mask gives 0.62 because the rays share its brightness), 0.46 to 0.70 at 683, 0.83 to 0.89 at 684, fills the frame at 685: 4 frames. Size past the frame edge cannot be measured | 1 | F+157 | Soft lead-in on F+157; **BLAST sub boom** at F+159 (src 684) |
| 15 | No camera move (corrected) | none | none | none | Floor checker period, bottom strip y 790-850 of `all/`: 120 px at src 533 to 556, 120 at 681, 116 to 119 at 708 to 740. The only move is a slight zoom-out of about 8% over src 525 to 533 (130 to 120 px). Frames 685 to 692 are too washed out to measure; what looked like a dolly at 685 to 686 is the shell passing the camera. The apparent push at the land is the bud and burst growing, not the camera | none | none | none |
| 16 | Light lotus bloom | A tiered lotus that reads as a 3D form: a soft-shaded petal mesh or layered cards with depth, not a flat fan | About 12 to 20 visible pointed, overlapping petals in 2 to 3 tiers (eye count, src 693 to 731); no outline; translucent magenta as it fades; the caster rises out of its centre (src 693 to 739) | Fills screen #FDA2F8; core #FEF0FE | Whole-frame mean luma 50 (src 681) to 74, 80, 102, 125, 152 (src 682 to 686): a 5-frame ramp, about 150 for the next 10 frames, 90 by F+195 (src 720). Middle third of the frame: 48 to 198, 125 by F+195 (critic re-measure) | 1 flower | F+161 to F+214 | Boom decay, 1.0 s |
| 17 | Sparkle motes, petals and butterfly flakes | ParticleEmitter, upward and outward, then drift | Dots, petal flakes and small pink butterfly-like flakes (src 724 to 739); radiating magenta floor cracks under the lotus (src 709 to 724) | #FEEBFE | Small, flicker | about 60 (not counted) | F+165 to F+215 | Sparkle tail 3.4 to 6.7 kHz |
| 18 | Smoke | Soft dark smoke round the domain edge (soft, not banded) | Volumetric puffs | #301D46 | Slow | — | F+15 to F+157 | — |
| 19 | Snare cages on the targets (added, agy second review) | Crystalline binds on each enemy inside a glowing ground ring | Dark indigo thorn-crystal cages; lavender ground rings | #2A48B8 to #6882E0 (agy sample, not re-measured) | Hold, then thrown outward by the blast (src 684 to 685) | 2 | About F+24 to F+159 | none seen |
| 20 | Screen-edge thorn frame (16:9 hook only; the portrait result crops it) | Screen-space briar border, or world-space brambles at the domain edge | Thorny briar strands framing the screen | Electric blue at src 19 (agy sample #4888FF), then magenta-violet (#C040C8) | Holds | 1 frame border | Hook 0.6 to 4.1 s (src 19 to 116) | none seen |

### 2c. V2 VFX, layer by layer
D0 = src 730 (three orbs, the first anticipation frame of dome 1). Before D0 the result runs about 6.5 s of build-up that this table does not break down (agy second review, checked on `_sheet_06`): a floating cyan particle disc fed by a cyan tether from the caster (src 536 to 611); three violet hex and pentagon shield cages with cyan rings, a wireframe cube and glitch streaks (src 626 to 671); a triple ground sigil and three rising holographic cube icons (src 694 to 724). Sizes in this table are fractions of the 480 px frame width; the 16:9 game picture is about 0.94 of it.

| # | Layer | Likely build | Shape | Colour | Timing (frames) | Sound |
|---|---|---|---|---|---|---|
| 1 | Three orbs | Three particle balls with lens glints | White-cyan spheres | Hot #E4F9FE, body #275298 | D0 to D+3 bloom; D+4 to D+5 each orb bursts **in place** into fine radial needle sparks (corrected: no collapse to the centre) | Cube bleeps 23.0 to 24.0 s |
| 2 | Ground flash | Ground decal plus a small flare | A small cyan starburst on the floor between the orbs (not a full flare) | #C7E8FE | D+4 to D+5 | Crack at 24.50 |
| 3 | Dome shell | Hemisphere, dark translucent with a blue rim | Thin rim, dark inside | Rim #487DB6, shell #2A2A7B | Re-measured (blue mask, rows 300 to 445 of `all/`): 0.41 of frame width at D+6 (overlaps the orb cluster), 0.50 D+8, 0.56 D+9, 0.61 D+11, 0.66 to 0.69 D+12 to D+14; most growth D+7 to D+12. Then it fades and shrinks, gone by about D+28. Never larger than the picture | Sub boom 24.6 to 25.3 |
| 4 | Voxel debris | Cube particles rising, lit | Small cubes; translucent blue box and pillar shapes in the mist (src 749 to 757, agy, not re-checked) | #DCE9FC to #4077B4 | Burst D+9 to D+15, rise and fade D+16 to D+29 | Fizz tail |
| 5 | Ground sigil glow | Ground decal | Glowing floor ring | #355FA3 | D+9 to D+30 | — |
| 6 | Lock-on reticle (timing corrected) | Toothed dial and two small rings, then a triangle, then 4 corner brackets closing on the target | Thin line art; a crimson crystal glow at the caster's base (src 769 to 786) | Crimson #A4436A; shifts to violet #803A7A, then cyan, over about 20 frames (src 788 to 807) | Dial and rings from src 760 to 761; triangle src 776 to 805; corner brackets src 784 to about 797 (about 14 frames, closing inward); cyan charge core src 806 to 807 | Lock tick at 25.85; ticks 26.2 to 26.6 |
| 7 | **Launch** | Smoke burst plus an upward Beam plus shake | Cyan streak to the upper right; a fan of radial ground streaks; soft smoke | Body #1C6FA5, rim #58C3DE, hot #E7FDFE | src 809, peak 809 to 812, smoke fades by 823 (14 frames; game-picture box luma back to its 36.8 baseline at 822 to 823). The blurred portrait border echoes it to about 828 | **LAUNCH** at 26.95 |
| 8 | Self-drawing zone border | Beams drawn segment by segment along a rectangle, with chevrons and "DANGER · KEEP OUT" text | Dotted neon line art with short vertical posts at the corners | #276A94, hot #BBF3FD | Draws in over 5 frames (src 824 to 828), holds to 942 | Draw-on chirps |
| 8b | Scanner sweep (added) | Two angled Beams from the sky sweeping across the table, printing blue sparks | Thin cyan beams | #276A94 to #BBF3FD | src 851 to about 874, gone by 881 | The 28.35 to 29.2 s band |
| 8c | Target rings (added) | Concentric ground rings inside the table | Thin rings | Follow the beam colour; the pad turns orange-red from about 926 | src 896 to 942 | Charge whine |
| 9 | Three sky beams, then one | Beams from the sky | 3 strands converge into 1 thin laser | Blue #276A94, violet #4C427C, pink #86395C, red #9F3F3F (beam core, brightest 2% in x 200-330, y 300-370: #E18387 at 919 to 936) | Each colour step about 8 frames (src 896, 904, 911, 919); red holds about 18 frames (919 to 936); the beam is off for one frame (937) and is cyan from 938 (#C4F4F9 at 939). The pad stays orange-red through 942 | Charge whine 30.4 to 31.0 |
| 10 | Dome 2 strike (timing corrected) | Beam lands; inner dome, a fast outer shell, a black inner hemisphere, a ground shock ring with radial streaks, then a crackling dome | Layered domes | Blue #2B71A8, hot #B9F3FE; outer shell violet-blue | Strike src 943 (inner dome); **outer shell src 944 to 947 only (4 frames), expanding past the frame edge**; black hemisphere 944 to 947; shock ring 945 to 948; vertical beam persists to 948; **crackling inner dome 948 to 965 (about 18 frames)**, sparks to 970; end card 971 | Crack 31.45, main onset 31.47; boom 31.6 |

## 3. How it adapts to our game

What we keep: the **beat structure**, the **timings in frames**, the **dark beat and silence gap before a blast**, the **layered-recipe SFX method** and the **measure-it gate**. What we change:
- every texture, mesh, colour and sound is our own;
- the hologram line art and "DANGER · KEEP OUT" text become our brush and sigil language;
- the 7.5 Hz flicker, the full-screen floods and the non-CC sample sources go.

| # | Adaptation | Files and modules it touches | Done when |
|---|---|---|---|
| A1 | **Wu, StarlessSingularity, rebuilt on V1's beats:** seed lands, domain veins, implode, dark beat, release. Wu's void purple stays the rim. Our art replaces the lotus: a black star-seed that cracks open, and on release a soft volumetric bloom of void light. | `src/client/Controllers/WuEffects.luau` (gravity(), cited at :182 in MOVE_INVENTORY), shared timeline on `outputs/research/styl-vfx/prototype/shared/KitTimeline.luau` | A Play capture shows land, veins, implode, dark and release within ±1 frame of the server cues. No frame is a cel band or ink outline. Mean-luma rise at release is ≤ KitTimeline.FlashLift |
| A2 | **Our own lotus for player jade arts** (Sutra of Mending or qi awakening): V1's bloom finale (layer 16) in jade. A tiered lotus that reads as a 3D form: about 12 to 20 soft petals in 2 to 3 rings (a soft-shaded petal mesh or layered additive cards with depth), no outline, about 1 s. | `src/client/Controllers/SutraShow.luau`, `QiVfx.luau` | Render beside V1 src 697 matches petal count (about 12 to 20 in 2 to 3 tiers), depth, softness and duration. Palette is jade, not pink |
| A3 | **Dome primitive** (V2 layers 3, 10): a translucent hemisphere with a Fresnel-like rim that grows over 5 to 8 frames (most of it in 5), plus a fast outer shell that flashes outward for only 4 frames, then a crackling inner dome that holds about 18 frames. Used for Baize "Vow Unmade" (`BossEffects.phaseCover`, :82-111 in MOVE_INVENTORY, today a single ice-ball shell) with frost shards rising in place of voxels. | New kit primitive under `prototype/client/`; `src/client/Controllers/BossEffects.luau` | Burst sheet of our phase cover shows the 5 to 8 frame growth, a 4-frame outer shell, a rim brighter than the body, and debris rising and fading by +29 frames |
| A4 | **Converging sky strike** (V2 layer 9) for Skarn DescendingThunder: 3 storm strands narrow to 1 while the ring tightens. The commit reads by **shape** (strand count, ring closing). Colour only moves within storm blue to white. | `src/client/Controllers/WyrmEffects.luau` (bolt() :125, mark rings :107) | With colour removed (greyscale capture), a viewer can still tell the 3-strand, 1-strand and strike stages |
| A5 | **Launch burst** (V2 layer 7) for Skarn StormVanish departure: an up-streak, radial ground streaks and a soft smoke fan, fading in 14 frames, with a shake. | `WyrmEffects.luau` teleport (:265) | Capture shows the streak at frame 0, smoke gone by +14, shake ≤ 0.45 s (KitTimeline.ShakeSeconds) |
| A6 | **Self-drawing zone border** (V2 layer 8) maps onto our brush telegraph ring, which draws itself as the windup fills. Keep the 5-frame draw-on speed for short telegraphs; never use text or chevrons. | `prototype/shared/SlamTelegraph.luau`, `prototype/client/InkDraw.luau` | Frame-stepped capture shows the ring completing at commit. The "brush" ring stays soft-edged: no ink outline (9 Dec rule) |
| A7 | **Dark beat plus silence gap** before every blast: 2 frames of locally dimmed focal object (V1 src 680 to 681; the whole frame barely changes) and a near-silence just before contact (V1: about 150 ms, 11 to 14 dB under the riser, then a soft lead-in, with the boom 1 to 2 frames after the first impact frame). The dim already exists as `Kit.DipSeconds 0.15` / `DipDepth 0.08`. Add the audio gap as a SoundCues beat. | `KitTimeline.luau`, `SoundCues.luau` (`Drop` at −0.15) | Pilot target, to be measured on our own stems before it is enforced: capture audio shows ≥ 50 ms (reference 150 ms) at least 12 dB under the preceding riser, ending within 1 frame of contact |
| A8 | **Layered SFX recipes** for our effects. One recipe file per effect lists layers (name, role, `at`, `gain_db`, jitter, source with licence, chain). It is rendered offline to 3 to 5 stems per effect (anticipation, impact, tail, bed), uploaded, and played on the SoundCues beats. | `prototype/shared/SoundCues.luau` (cue lists per effect), `src/client/Controllers/SkillAudio.luau`, `SpatialAudio.luau`, `src/shared/PresentationAssets.luau` (Audio ids) | Each shipped effect has a recipe with a source and licence for every layer, and stems that measure −18 LUFS short-term with peak ≤ −3 dBFS (our audio.md targets) |
| A9 | **Hybrid style, our way.** The "hybrid game-cinematic" choice fits, built from our material: bronze strikes (aged dark bronze), stone, silk and cloth, wind, temple bells as tails (never one of the three threat marks: Bell, ShenJadeChime, BasinGong), thunder for Skarn, and void hum for Wu. "Dark room tone" becomes a quiet arena air bed per region. | Per-boss sheets in `docs/canon/BOSS_SHEETS.md`; `SoundscapeController.luau` beds | No combat cue borrows a threat-mark sound (an audio owner check against the threat list) |

## 4. Ordered work lists

### styl-vfx
1. **Veins primitive** (ground-projected branched lightning, 10 to 14 strands, white core to theme rim, thin by +9 frames). Check: a 30 fps render burst matches V1 src 535 to 549 in branch count and in the thick-to-thin timing.
2. **Implode/gather reverse:** a ring that contracts 1.0 to 0.3 R in 8 frames and tears, inward streaks for about 7 frames, and soft X shafts. Check: frame-stepped capture beside V1 src 647 to 679.
3. **Dark beat** wired before every blast (2 frames, DipDepth capped). Check: focal-region luma in the capture drops for exactly 2 frames before contact (whole-frame luma barely moves in the reference).
4. **Dome primitive** (A3): a 5 to 8 frame growth, a 4-frame outer shell flash and an 18-frame crackling inner dome. Check: burst sheet beside V2 src 734 to 745 and 943 to 965.
5. **WuEffects StarlessSingularity** on beats 1 to 4 (A1). Check: a Play capture with timecodes; agy and codex score it on the rubric.
6. **Jade lotus bloom** for SutraShow (A2). Check: render side by side with V1 src 697.
7. **Skarn strike and launch** (A4, A5). Check: a greyscale capture still reads.
8. **Reduced-effects and photosensitivity pass** on all of the above: no flicker over 3 Hz, flash ≤ 2 frames, lift ≤ 0.35, halved counts. Check: a luma-per-frame graph from the capture.

### elevenlabs-sfx
1. **Recipe format:** a JSON or Luau table per effect with the fields from V1's JSON plus `licence` and `credit`. Check: one recipe (the ColossalHammer slam) exists and validates.
2. **Beat sheets from picture:** for each effect, list the KitTimeline beat times, the frame-exact events. Check: the beat times equal the SoundCues `at` values (Lune test).
3. **Source library:** only ElevenLabs-generated (within included characters; check `account_get_usage` first) and CC0/CC-BY recordings, each licence verified on its own page. Check: `assets/CREDITS.md` has an entry for every CC-BY layer.
4. **Impact template:**
   - riser 0.3 to 0.6 s;
   - near-silence 50 to 150 ms (V1 reference about 150 ms, 11 to 14 dB down), boom 1 to 2 frames after the first impact frame;
   - crack 4 to 5 kHz, under 50 ms;
   - mid crunch (distortion plus a bandpass near 1.2 kHz);
   - sub boom 60 to 140 Hz, about 1 s;
   - sparkle 3 to 7 kHz, 0.3 to 0.5 s.

   Check: a spectrogram of the stem shows all six parts in order.
5. **Measure gate:** a script measuring integrated LUFS, true peak, onset against beat time (±1 frame at 60 fps = 17 ms) and that no threat-mark sound is reused. Check: the script prints pass or fail per stem; all pass before any upload ask.
6. **Wu, Baize, Skarn and jade-lotus stems**, in the same order as the VFX list. Check: a Play capture's onsets line up with the picture events (analysis as in section 1).

### Combat Systems
1. **Server time on every blast beat.** BossStrike and phase cues carry `at` (VFX_KIT_PLAN "Server cues"), so both the dark beat and the silence gap can start before contact. Check: the client log shows the beats scheduled from server time, and late clients (over 0.25 s) skip the anticipation and play only the impact.
2. **Implode and release cue for StarlessSingularity:** a cue with the release time, so the implode starts 27 frames (0.9 s at 30 fps) before it. Check: in a two-client capture, both clients' blasts fall within 2 frames of each other.

## 5. Review rubric for agy-worker and codex-worker
Compare our captures or renders with these sheets. Answer yes or no and give the measurement.
1. **Anticipation, dark, blast order.** Is there a dim of 2 frames (±1) immediately before the blast frame? Measure mean luma at 30 fps **on the focal region** as well as the whole frame (V1 bud region: 112, 82, 82, then 188 to 215; whole frame only 52, 50, 51, then 74 to 152). The reference dark beat is a local dim of the focal object, not a whole-screen dip.
2. **Silence before the hit.** Does the audio drop at least 12 dB for 50 to 150 ms ending within 1 frame of the visual contact? (Pilot thresholds; V1 measures about 150 ms and 11 to 14 dB.) Measure on the capture's RMS at a 10 ms hop.
3. **Audio-picture sync.** Is each impact onset (crack or boom) within ±1 frame of its picture event? V1 lands at 17.80 against src 535 (17.833). For blasts the reference boom sits 1 to 2 frames after the first impact frame (V1 22.80 against src 682; V2 31.47 against src 943), so 0 to +2 frames passes for a boom.
4. **Impact layering.** Does the impact spectrogram show a crack (centroid over 4 kHz, under 50 ms), then a sub boom (centroid under 150 Hz, decay 0.8 to 1.2 s), then a high tail (3 to 7 kHz)?
5. **Burst speed.** Does the main burst reach full size in 3 to 5 frames at 30 fps? Measure the effect's screen width per frame (V1 land: 33% to 100% of frame width over 5 frames; V1 blast shell: about 0.4 to full in 4 frames; V2 dome 1: 0.41 to 0.69 over 6 to 8 frames).
6. **Vein and shard thinning.** Are bright strokes thick and white for 4 to 5 frames, then thin and theme-coloured by +9 frames? (V1 src 540 to 549.)
7. **Soft, not cartoonish.** Is every burst and bloom free of flat colour bands and dark outlines? Look for a smooth luma falloff at the edges on a 300% crop.
8. **Photosensitivity.** Is there no brightness flicker above 3 Hz, no flash longer than 2 frames, and is the lift ≤ 0.35 where the move is a boss warning? (The V1 bud flicker at 7.5 Hz is a fail if copied.)
9. **Shape-readable warnings.** Run the capture in greyscale: can each stage (gather, lock, commit, strike) still be told apart?
10. **Loudness.** Do the stems measure about −18 LUFS short-term with peak ≤ −3 dBFS? (Not the video's −11 LUFS / −1 dBTP.)

## 6. Conflicts with the standing rules, and what is unverified
**Conflicts:**
- **Sample sources.** V1's layer reads `freesound/fs397596.mp3`. Freesound licences vary per file (CC0, CC-BY and CC-BY-NC among them). We use only CC0 or CC-BY, verified on the file's own page, plus ElevenLabs. I did not look up fs397596 and we must not use it unchecked. The interview's "like Riot or Valorant skill sounds" is a style pointer only; no commercial game audio is ever sourced.
- **Loudness.** The video masters to −11.2 LUFS and −1.0 dBTP. Our combat one-shots target −18 LUFS and −3 dBFS peak (`outputs/research/asuras-path-development/audio.md` section 7). Ours wins.
- **Photosensitivity:**
  - V1's bud flickers about 7.5 Hz (one dim frame in 4).
  - The blast floods the screen (whole-frame mean luma 50 to 152 over 5 frames, src 681 to 686, held about 1 s; middle third 48 to 198).
  - V2 does **not** flash full-frame (corrected, agy second review): whole-frame mean luma rises 16 to 31 at dome 1 (src 736 to 741) and 11 to 27 at dome 2 (src 943 to 948), a lift of about 0.06. That still sits just above EffectsPreference LuminanceCap 0.05.

  Our cap is: flash ≤ 2 frames, lift ≤ 0.35, ≤ 3 flashes per second, and no floods on boss warnings. *Critic, 10 Dec:* that is the kit-plan cap. `EffectsPreference` is stricter (LuminanceCap 0.05, MinRamp 0.35 s), and INDEX Q5 recommends it for boss warnings and for anything other players see, so A1, A3 to A5 and rubric item 8 follow whichever rule Q5 settles. Floods may appear only on player ultimates and phase transitions, under that cap and the reduced-effects path.
- **Colour as the warning.** V2's sky beam changes blue to violet to pink to red as its countdown. Our rule is shape and timing first. The adaptation keeps the 3-to-1 strand narrowing and the ring closing as the cue.
- **Theme.** V2's hologram line art, chevrons and "DANGER · KEEP OUT" text are sci-fi UI and off-theme. Take timing and layer structure only.
- **Existing plan text.** `outputs/research/styl-vfx/VFX_KIT_PLAN.md` still describes "toon smoke", "cel-shaded puffs" and "dark ink edge". The creator's 9 Dec ruling (no cel bands or ink outlines) supersedes those lines, and both videos support the soft volumetric look. The plan should be updated by its owner; I did not edit it.
- **Camera punches.** Neither video moves the camera at its hits (V1 floor checker period constant from src 533; see layer 15). Any camera move we add is our own choice and must respect `ComfortSettings` and stay inside the GameFeel shake budget.

**Unverified (to verify):**
- **Roblox engine facts:**
  - whether a Beam or a hemisphere MeshPart with a Fresnel-like look is the right dome build;
  - which ParticleEmitter flipbook layouts are allowed;
  - whether runtime audio effects (AudioDistortion, AudioFilter, and the AudioPlayer / AudioEmitter API that the best-practices list prefers over Sound) can stand in for offline-rendered layers.

  I recommend offline-rendered stems until those are checked.
- **What `/sfx-designer` does inside.** Its contents, its 4 interview questions (only 2 seen) and its 22 or 38 checks are not visible. The method above is inferred from the screens.
- **Sound identity.** The music bed under steps 1 to 4 is assumed to be the poster's track. No transcript was possible (no Whisper backend), so speech was ruled out from the spectrogram only.
- **Colours.** Hex values were sampled from a re-encoded TikTok at 480x854. Treat the hue and value relationships as the target.
- **Clip offsets.** The offsets (−14.88 s, −14.92 s) and the "DATA DOME 9.5x" label are derived from matching labels to picture, not read whole.

## agy second review, 10 Dec 2026
agy reviewed from the 480p contact sheets only, without audio. An Opus reviewer settled each claim on the per-frame JPEGs in `all/` (Pillow; regions stated in the edited lines) and on the `.wav` at a 10 ms hop. Refuted claims stay listed so nobody re-raises them.

Wrong:
- V1 layer 1 is a caster under a lotus, not a falling seed; beam lasts to F+17: **confirmed**. Gone at src 543. Layer 1 rewritten; the glow does descend the beam, so the riser cue stands.
- V1 land burst is 35 to 40% wide on F+10: **confirmed in substance**. Measured 33% (white core 25%), 49% at F+12, 100% at F+15. Layer 3 and rubric 5 fixed.
- V1 petal wings start before F+85: **confirmed**. Blue flash F+51, first magenta pair F+59, second tier F+77. Layer 8 fixed; the 20.70 s whoosh flagged.
- V1 inward streaks only F+132 to F+135: **partly confirmed**. They stop at src 660, but start at about 653: F+128 to F+135. Layer 10 fixed.
- V1 bud pulse is irregular, 676 bright, 673 to 679 steady: **refuted in the main**. Box luma shows deep dips every 4 frames 656 to 672 and shallow dips 662 to 674 (674 is a dip). Confirmed: extra dims at 650 and 654, none 675 to 679. Layer 12 annotated; the 7.5 Hz rubric fail stands.
- V1 dark beat is not a whole-frame 107 to 68 dip: **confirmed, already fixed** by the first critic (whole frame 52 to 50; bud box 141 to 107 here). Rubric 1 and A7 now say focal region.
- V1 blast shell is a flattened bubble over 4 frames: **confirmed**. About 0.4 to 0.6 at 682, full frame by 685; then a thin magenta rim 685 to 688. Layer 14 fixed.
- V1 no camera dolly at 685 to 686: **confirmed** (checker period 120 px at 681, 116 to 119 at 708 to 740). agy's alternative, a zoom-in during LAND: **refuted** (period constant 120 px from 533 to 556). Layer 15 and section 6 fixed.
- V1 lotus is a tiered 3D form of 16 to 24+ petals, not 8 to 12 flat cards: **confirmed in kind**, count trimmed to about 12 to 20 visible in 2 to 3 tiers (eye count). Layer 16, A2 fixed; mesh or cards stays our build choice.
- V2 orbs burst in place, no central collapse: **confirmed**, with a small cyan floor starburst between them. Rows 1 and 2 fixed.
- V2 dome 1 never reaches 1.2x width: **confirmed**; agy's 32 to 55% **refuted** as too small. Measured 0.41 to 0.69 of frame width over D+6 to D+14. Row 3, A3, rubric 5 fixed.
- V2 reticle starts at 761 and brackets close over 22 frames: **partly confirmed**. Dial from 760 to 761 and triangle at 776 confirmed; brackets 784 to about 797 (about 14 frames), not to 805. Row 6 fixed.
- V2 launch smoke lasts 21 to 23 frames: **refuted**. Game-picture box luma is back at baseline by 822 to 823 (14 frames, as written); only the blurred portrait border echoes to about 828. Row 7 annotated.
- V2 laser already cyan at 940: **confirmed**. Red to 936, one off frame 937, cyan from 938. Row 9 fixed.
- V2 outer shell lasts 3 to 4 frames, the inner crackling dome about 20, end card 971: **confirmed**. Outer shell 944 to 947, crackling dome 948 to 965, sparks to 970, end card 971. Row 10, section 1 table, A3, styl-vfx item 4 fixed.
- V2 does not flash full-frame at the domes: **confirmed**. Whole-frame lift about 0.06. Section 6 fixed.
- JSON `at` values land 1 to 3 frames after the impact frame: **confirmed** (V1 src 684 vs 682, V2 944 vs 943; audio onsets 22.80 and 31.47). The working rule in section 1, A7, rubric 3 and the impact template now say the boom lands 1 to 2 frames after the first impact frame. The reused "crimson" slide is noted.

Missed:
- V1 screen-edge thorn frame in the 16:9 hook: **confirmed**; added as layer 20 (colours are agy's samples).
- V1 snare cages on the targets: **confirmed**; added as layer 19.
- V1 blue implode petals and the torn splash ring, not 20 to 30 flakes: **confirmed**; layer 9 rewritten.
- V1 5 to 6 light shafts: **confirmed loosely**: 4 main plus 1 to 2 fainter by src 677. Layer 11.
- V1 caster rising out of the lotus, butterfly flakes, floor cracks: **confirmed**; layers 16 and 17.
- V2 first 6.5 s of the result missing from 2c: **confirmed**; summarised above the 2c table, not broken into layers.
- V2 scanner sweep (851 to 881) and target rings (896 to 942): **confirmed**; rows 8b and 8c added; the 28.35 s audio row relabelled.
- V2 orange-red pad that stays after the beam turns cyan: **confirmed** for the pad; the beam itself shows no separate orange step (core #E18387 steady 922 to 936). Row 9.
- V2 caster base crystal and cyan charge core: **confirmed**; row 6. V2 holographic pillars in the dome-1 mist and black hemisphere: pillars **undecided** (not re-checked), hemisphere **confirmed**; rows 4 and 10.

Unsupported (agy could not hear or count):
- Audio numbers: agy **undecided** by design. Re-measured here only around the blasts: V1 silence gap is 22.55 to 22.70 (about 150 ms, 11 to 14 dB down), not "about 3 frames"; V2's dip is about 30 ms. Section 1, 2a, A7, rubric 2 and the impact template fixed; the 15 dB / 50 to 100 ms thresholds became 12 dB / 50 to 150 ms pilot targets. Other audio rows not re-measured.
- Luma 107/68: already withdrawn by the first critic; the 50 to 152 blast ramp reproduces exactly.
- Flake and mote counts: flakes withdrawn (torn ring); "about 60" motes relabelled as not counted.
- "DATA DOME 9.5x" hidden digit and `/sfx-designer` internals: already listed as unverified; unchanged.

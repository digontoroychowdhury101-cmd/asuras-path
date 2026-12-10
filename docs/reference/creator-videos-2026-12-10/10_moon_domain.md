# 10 Moon domain: creator reference video, 10 Dec 2026 (second batch)

Watcher: Opus. Owners: `styl-vfx` (builds it), `wu-twins-bosses` (Hester, the provisional home: the opening of Vow Unmade, her second phase), `elevenlabs-sfx` (its sound), `perf-lag` (the 60 fps floor), Combat Systems (when it may play and what players can do during it). Linked from `docs/reference/creator-videos-2026-12-10/INDEX.md`; this watcher edited only this file, so the index row is left for the orchestrator.

The creator's note on the video: "another vfx which you should replicate and reverse engineer but instead make it a blood moon". The batch note: "this will help immensely I hope". Standing instruction: "have an opus agent watch them as well as agy-worker and codex-worker for continuous ongoing feedback and perfect implementation".

This file follows 01 to 08 and does not repeat them. The soft-volumetric rule, the colour-by-meaning palette and the review loop are in `INDEX.md`. `styl-vfx` has already written a first beat sheet and layer list, `outputs/research/styl-vfx/BLOOD_MOON.md`, and a prototype (`outputs/research/styl-vfx/prototype/shared/BloodMoonTimeline.luau`, `client/HeroFx.luau:957-1310`, tests at `test_slam_telegraph.luau:1139-1187`). Both are uncommitted at the time of writing. This file does not restate that plan. It gives the measured reading of the reference, corrects that plan where the frames disagree (section 2h), and sets the checks.

| Video | Probe | What it is |
|---|---|---|
| `export_1796874841416.mov` | 28.77 s, 30 fps, 863 frames, 480x854 portrait, H.264; AAC 44.1 kHz stereo | TikTok by @candyousee. Burned-in caption at source y 200-259 for the whole clip: "My Craziest Claude 1 Shot to date. Opus 5.6 is insane..". A Roblox clip in the band y 290-563 (274 px, about 16:9). A watermark moves between the band's left side and the lower bar. The effect runs from f0 to f742 (0 to 24.77 s). TikTok end card from f743 (24.77 s) to the end |

Sheets: `C:/Users/disha/Downloads/asura-creator-videos/dec10b/10_moon_domain/`. Every tile is stamped with time and source frame; 16 tiles at most; 2400 px wide; each tile is the content band only (y 290-564).

| Sheet | Holds |
|---|---|
| `export_1796874841416_sheet_01..08` | Whole video at 4 fps (every 7.5 source frames) |
| `_sheet_09..11` | Burst B1, every frame f15-62 (0.50-2.07 s): the cast, the pool opens, floods, the sky darkens |
| `_sheet_12..14` | Burst B2, every frame f120-156 (4.00-5.20 s): the walls sink, the camera starts to tilt up |
| `_sheet_15..17` | Burst B3, every frame f324-360 (10.80-12.00 s): pillars and dummies rise |
| `_sheet_18..21` | Burst B4, every frame f366-414 (12.20-13.80 s): the gold ring draws on |
| `_sheet_22..26` | Burst B5, every frame f516-584 (17.20-19.47 s): eclipse, black disc, collapse to a point |
| `_sheet_27..29` | Burst B6, every frame f582-621 (19.40-20.70 s): the impact cards and the burst |
| `_sheet_30..34` | Burst B7, every frame f666-744 (22.20-24.80 s): ring returns, arena returns, cut |

Also in that folder: `export_1796874841416/all30/` (every source frame, `f_NNNN.png` is source frame NNNN), `f4/` (the 4 fps frames named by time), `full/` (f300, f450, f560, f587, f660 at 3x with 10 % ticks on the edges), `frame_stats.json` (per-frame luma, RGB, bright share, frame difference), `audio.wav` (mono) and `audio_stereo.wav`. The rough `export_1796874841416_2fps_*.jpg` in the parent folder are superseded by these.

**Read this first.**
- **The video is a showreel, not a tutorial.** No panels, no numbers on screen. Every number below was measured from frames or audio.
- **Transcript:** video-analyzer `get_transcript` failed ("No speech-to-text backend available"). There is no speech that I could detect: the audio is a continuous music bed (section 1). I cannot hear. agy heard no voice-over, only a slowed, reverbed song with a female vocal from about 2 s that swells into the drop across the burst (agy's account; the measured RMS shows no level change at 19.47 s).
- **The only on-screen text** is the caption above and the end card handle.

## 1. What the video shows

The camera starts behind a caster in a grey stone arena (blue sky, dark walls, a row of gold training dummies, a thin gold boundary line on the floor). Beat by beat (t in seconds, f = source frame at 30 fps):

| t (s) | Frames | Beat |
|---|---|---|
| 0.00-0.70 | f0-21 | Caster raises a staff. Camera eases back and down |
| 0.73-0.87 | f22-26 | A brief brightness lift of the whole picture: mean band luma 96.6 to 116.7 and back to 96.1 over 5 frames. No visible source |
| 0.83 | f25 | A pool opens at the caster's feet: a flat violet disc with a lavender rim, about 4 % of frame width. Its outline is faceted (about 14-16 straight sides, clear at f45) |
| 0.83-2.00 | f25-60 | The pool grows to the arena boundary. Slow to f40 (about 30 % width), then fast: about 60 % width at f45, past the frame edges by f52. Already shows the moon's reflection and the caster's reflection inside it |
| 1.00-2.00 | f30-60 | The sky goes from blue to dark violet. Band luma 90.2 at f30 to 29.5 at f60 |
| 2.00-4.60 | f60-138 | Floor is a dark mirror. The walls go black and sink into it; the last wall top is a thin line at f135 and gone by f138. The dummies sink with them. The reflected dummies and walls show upside down in the mirror |
| 4.50-8.00 | f135-240 | Camera tilts up. The horizon moves from about 15 % to about 50 % of frame height. The moon's top limb appears at the horizon at f138 and the moon stands about two thirds clear by f240. A thin horizontal light streak lies along the horizon at the moon's foot. Small ripple ellipses sit on the water to either side |
| 8.00-10.80 | f240-324 | Hold. The moon's swirl pattern churns. The reflection below has wavy, stair-stepped edges |
| 10.80-12.00 | f324-360 | Dark pillars and the dummies rise out of the mirror in silhouette, one after another. Small rocks start to float |
| 12.00-12.20 | f360-366 | Camera dollies back; four pillars now frame the moon |
| 12.20-13.75 | f366-412 | A gold ring draws itself round the moon: two arcs start at the horizon on each side and meet at the top at about f411 (46 frames). A thin outer ring follows the same path. Radial spikes and small glyph marks set in from 13.4 s |
| 13.0-15.0 | f390-450 | One dummy floats up in front of the moon. Pink-violet light shafts stand at the moon's foot |
| 15.2-17.0 | f456-510 | A second thin lavender ring appears inside the gold one. The pillars tilt outward |
| 16.0-17.9 | f480-537 | Eclipse: a shadow sweeps across the moon from the left. Half the face is dark at f510, about three quarters at f531, fully black at f537 (shares by eye on sheets 22-23). The moon in the reflection does not follow the sweep: it stays fully lit through f536 and goes black in one step at f537 |
| 17.6-18.8 | f528-564 | Black disc (about 32 % of frame width at f540) inside a bright corona. Soft radial rays grow out from behind it |
| 18.8-19.07 | f564-572 | Collapse: disc, ring, pillars, caster and reflection all shrink toward one point, from about 33 % to about 5 % of frame width in 8 frames. The corona rays keep about their screen length while the disc shrinks (sheet 25), so this is not a plain camera pull-back. Camera move or a scale of the whole group: not confirmed from frames |
| 19.07-19.43 | f572-583 | Hold on a small black point in a thin corona with rays, in near black. Band luma 7.0 to 7.6 |
| 19.47 | f584 | Impact card 1, one frame: white field with black spikes and the caster in silhouette. Band luma 184.3; 70 % of band pixels above luma 200 |
| 19.50-19.53 | f585-586 | Impact card 2, two frames: a white star of spikes on black. Luma 49.1 |
| 19.57-19.60 | f587-588 | Impact card 3, two frames: magenta and violet field, black spikes, gold horizon line. Luma 103.3 |
| 19.63-20.10 | f589-603 | Burst: white core, radial light streaks, a vertical white-violet beam from the top of frame, debris rocks, an orange-red flat ring on the floor at f591-593 |
| 20.13-20.20 | f604-606 | A second bright pulse (luma 39.3 to 74.4), then a dome edge sweeps out to the frame edges by f608 |
| 20.4-22.2 | f612-666 | Violet-magenta cloud bank fills the upper half of the frame. Rocks drift. Branching lightning shows in the mirror. The moon's dark outline is still faintly in the reflection |
| 22.4-23.7 | f672-711 | A gold double ring appears at the caster's feet and expands outward along the floor. The clouds give way to a dark sky of falling ember streaks. The camera swings down behind the caster |
| 23.7-24.73 | f711-742 | The arena walls and dummies fade back in, dark. The gold ring rests at the arena edge with glyphs along it. A small moon pool stays under the caster |
| 24.77 | f743 | Hard cut to the end card |

**Audio** (measured, 100 ms RMS of the mono mix; I cannot hear it):
- 0.0-1.8 s: fades in, -51 to -22 dBFS.
- 1.8-2.0 s: a dropout to -62 dBFS for about 0.2 s, at the moment the pool reaches the arena edge (f52-60).
- 2.0-25.0 s: a steady loud bed, -11 to -20 dBFS, spectral centroid 2.9-3.9 kHz, peak -5.4 dBFS. **No level change at the 19.47 s impact.** Spectral-flux onsets at 2.47, 3.55, 4.32, 12.77, 17.96 s, then a regular run every 0.30-0.31 s from 21.37 to 24.60 s.
- 25.0-26.2 s: fades out; silent from 26.2 s.
- Reading: a music track laid over the clip, not synced effect sound. The only structural move is the 0.2 s dropout at the flood. There is nothing here for elevenlabs-sfx to study beyond that.

## 2. The technique, layer by layer

Screen shares are of the 480 px content band width (W) or its 274 px height (H). Colours are medians of classified pixels in the named frame (script in section 6).

### 2a. Lighting and sky
- 1.0-2.0 s: daylight to dark violet in 1.0 s, eased. Sky band luma 90 to 30. Most likely a Sky swap plus a ColorCorrectionEffect and Atmosphere change (Roblox instance choice is inferred, to verify).
- Sky and water darkest 30 % at f300: `#090427`. At f420: `#060220`. Arena before (f0): `#78BCCE` sky, `#485169` floor.
- 20.4-22.2 s: the sky becomes a cloud bank. Cloud body `#6B1B8C` (43 % of the band at f660), dark gaps `#0C022E`. Likely several large soft particle sprites or billboards, not a Sky texture: the edges move and parallax.

### 2b. The mirror floor and the reflection
- The pool is a flat faceted disc (about 14-16 sides) that scales from about 4 % W at f25 to beyond the frame at f52. The growth is slow then fast (ease-in): about 30 % W by f40, 60 % W by f45.
- Its rim is a thin lavender glow that stays on the disc edge while it grows.
- **The silhouettes are mirrored; the moon's reflection is a separate layer.** The caster stands upside down in the pool at f90-f135; the dummies and walls are mirrored at f52-f62; the pillars and floating dummy are mirrored at f420-f540. So the silhouettes are most likely clones under a see-through floor. The moon's reflection is not a mirror of the sky moon: it is in the pool from 0.83 s, three seconds before the moon is on screen, and it stays fully lit while the sky moon is eclipsed (f516-f536), then turns black in one step at f537 (sheets 22-23). It is an image switched on cue, which is what our light path already does. The Roblox method for both is to verify.
- The reflection's edge is broken into horizontal bands offset left and right (period about 6 % of H at f300), so it reads as rippled water. Likely a stack of horizontal slices or an animated distortion; to verify.
- Water ripple ellipses, about 3-5 % W, appear at f150 onward to either side of the moon.

### 2c. The moon
- Disc diameter: 36 % W at f300 (x 465-990 of 1440 in `full/full_f0300.jpg`), 30 % W at f450 after the dolly back. Full disc height about 64 % H at f300.
- Lit highlight (brightest 3 %): `#EDC4EB` at f300. Mid swirl: `#733BC7`. Glow: `#BF88DD` in the top-6 palette.
- Surface: a pale cratered base with violet marbled swirls that slowly churn. The lower left is darker, like a terminator.
- A soft wide glow around the disc and a thin bright horizontal streak at the horizon, about 30-70 % W long.
- Built most likely from a large textured sphere or camera-facing image with an additive glow card and a streak card (to verify).

### 2d. Pillars and debris
- Four to six plain dark rectangular blocks with capitals rise from the mirror over 10.8-12.0 s, staggered. Fully black in silhouette against the moon.
- Training dummies rise with them; from 13.0 s one floats in front of the moon.
- Dark rock debris floats from 12.0 s, scattered round the ring.

### 2e. The ring
- Inner gold band: about 49 % W across at f450. Outer thin line: about 61 % W. Gold pixels `#E6B391` (0.37 % of the band at f450).
- Draw-on: two arcs from the horizon ends to the apex, 12.2 to 13.75 s (46 frames), both sides at once.
- Glyph marks (triangle, diamond, cross, loop, star, X) ride the arcs as they draw (already on them at f382, 12.73 s, sheet 19); the radial spikes on the outer line fill in by 13.4-13.8 s.
- A second thin lavender ring inside the gold one from 15.2 s.
- Most likely image segments on a plane facing the camera, revealed in order (to verify).

### 2f. Eclipse and collapse
- Shadow sweep left to right over 16.0-17.9 s (about 57 frames). About half the face is dark at f510 (53 % of the time) and about three quarters at f531; the last quarter goes in the final 0.2 s (f531-537). Shares are by eye.
- Black disc `#01000D` (46 % of band pixels at f540, with the reflection). Corona bright `#F9D4DB` (3.8 %), ray mid tone `#B58199` (10 % at f560).
- The reflection's moon goes black in the same frame the sky moon completes (f537), in one step, without the partial phases.
- Collapse 18.8-19.07 s: everything but the corona rays shrinks to a point by the same factor; the rays keep their length. Whether it is a camera move or a group scale is not confirmed from frames.
- 11-frame hold on a point (f572-583) in near black before the impact. This silence of the picture is what makes the burst land.

### 2g. Impact cards and burst
- Five frames of flat full-screen cards (f584-588): white with black spikes, white star on black, magenta with black spikes. These are anime "impact frames" in ink style.
- Burst core `#FFD1FF` (4.4 % at f610), magenta body `#B254CE` (12 %), dark gaps `#050228`.
- A vertical beam from the top of frame, radial streak particles, debris meshes, a flat orange ring on the floor (f591-593), a second pulse at f604-606, and a dome edge that reaches the frame edges by f608.

**Luminance record of the reference** (`frame_stats.json`, mean band luma): f583 7.6, f584 184.3, f585 49.1, f587 103.3, f589 75.0, f590 87.0, f600 36.3, f604 61.6, f606 74.4. That is at least three large opposing changes inside 0.7 s, the first a near full-screen white frame. The reference fails a general flash test. We do not copy any of it (section 3).

### 2h. Where `BLOOD_MOON.md` (styl-vfx) differs from these frames

| BLOOD_MOON.md says | The frames show | Why it matters |
|---|---|---|
| The clip is about 23 s | The effect runs 0 to 24.77 s; end card from f743 | Beat ratios |
| Eclipse "in about 0.3 s" | The shadow sweeps over about 1.9 s (f480-537); the last quarter of the face goes in about 0.2 s | Ours (`BloodMoonTimeline.luau:17`, 0.6 s) is the right length for a fight; keep the slow-then-fast shape |
| One-frame white starburst | Five card frames (f584-588), then a second pulse at f604-606 | Confirms dropping the cards entirely, not softening one frame |
| Reflection replaced because "a copy under the floor is hidden by the real ground" | The reference mirrors the silhouettes (caster, dummies, pillars), but its moon reflection is a separate image switched on cue (lit through the eclipse, black in one step at f537) | Keep the light path for the moon. A spike (S2) is only worth it for the silhouettes |
| Collapse is the disc scaled to zero | Everything but the rays shrinks to a point in 8 frames; camera move or group scale is not confirmed | Ours cannot take the camera in a boss fight; scaling the disc is the right substitute either way, and the 11-frame hold on the point should be kept |
| Pillars rise 10.0-12.3 s | 10.8-12.0 s, and the dummies rise with them | Minor |
| Music drop at 1.6-2.2 s | 0.2 s dropout at 1.8-2.0 s, on the flood reaching the edge | Our sound map can echo it (section 3) |

## 3. How it adapts to our game

**Keep from the video:** the order of beats (pool, flood, night, moonrise, pillars, ring, eclipse, collapse to a point, one burst, changed sky, recede); the slow build and short payoff (the build is 17 s of 24.8, the payoff 3.5 s); the mirror floor that shows the moon before the moon is seen; the moon standing behind the caster so the caster reads as a silhouette; the ring drawn from both horizon ends to the apex; the eclipse sweep that is slow then fast; the quiet hold on the point before the burst.

**Change:** the palette (violet to blood red and near-black); the gold ring to aged bronze with bone marks, ideally eight broken segments to echo Hester's eight-piece broken crimson halo in Vow Unmade (`docs/canon/BOSS_SHEETS.md:174`); the pillars from plain blocks to modelled black-lacquer kit with bronze bands; the five ink impact cards to one soft eased bloom; the camera moves to nothing (the player keeps the camera); the length from 24.8 s to the 15 s already in `BloodMoonTimeline.luau:9`, or shorter if Combat Systems asks (section 6, question).

**Palette (hex), mapped from the reference by role.** A real lunar eclipse turns the moon copper-red, so the moon's light end is copper, not pink.

| Role | Reference | Ours |
|---|---|---|
| Sky and water, darkest | `#090427` | `#0A0204` |
| Sky mid band | `#251070` | `#2A0507` |
| Moon lit limb | `#EDC4EB` | `#E8956A` (copper) |
| Moon body | `#733BC7` | `#A8321E` |
| Moon maria and swirl dark | `#5327B0` | `#5A0C0C` |
| Moon glow | `#BF88DD` | `#C8402A` (cinnabar, `HeroFx.luau:968`) at low opacity |
| Terminator and black disc | `#01000D` | `#050102` |
| Corona bright | `#F9D4DB` | `#FFB089` |
| Corona rays | `#B58199` | `#B3402A` |
| Ring | `#E6B391` gold | `#7A5632` aged bronze, highlight `#C89A5E`, never green |
| Ring marks | gold glyphs | `#E2D4BA` bone, our own marks |
| Burst core | `#FFD1FF` | `#FFC9A8`, never pure white |
| Burst body | `#B254CE` | `#C8402A` |
| Cloud body | `#6B1B8C` | `#4A0A0C`, lit edges `#7A1A14` |
| Embers | `#DEA388` | `#FF7048` (`HeroFx.luau:972`) |

**Red belongs in the emitting layers, not in the full-screen grade.** `EffectsPreference.MoodRedCeiling` (0.75, `src/shared/EffectsPreference.luau:33`) caps the linearised red ratio of a mood grade. The night grade should darken and desaturate with only a mild warm tint; the moon, rim, corona and clouds carry the red.

**Beat sheet.** Keep the 15 s sheet in `BLOOD_MOON.md` and `BloodMoonTimeline.luau:9-24` with these changes:

| Change | Where | Done when |
|---|---|---|
| Eclipse sweep eases in: the first 60 % of the face over the first 70 % of the span, the rest fast | `T.eclipse`, `BloodMoonTimeline.luau:68` | A 60 fps capture shows half the face dark at about 9.55 s and full black at 9.8 s |
| Hold on the point: 0.3 s at moon scale about 0.08 before the burst, near silence in the sound | `T.Collapse` and `T.Burst`, lines 18-19, and `T.moonScale` (line 64). The test "the moon is whole until the collapse and a point at the burst" (`test_slam_telegraph.luau`, `B.moonScale(B.Burst) == 0`, line 1155) must change with it | Capture shows 18 frames of the small point at 60 fps before the bloom |
| The one burst becomes an eased bloom: luminance change at most `EffectsPreference.LuminanceCap` (0.05) per ramp, ramps at least `MinRamp` (0.35 s) | `T.FlashSeconds` (line 20, today 2/60), the lift at `HeroFx.luau:1190` (today +0.25 brightness for two frames), and the check at `test_slam_telegraph.luau:1163` | The frame-luma script (section 5, R5) shows no frame-to-frame change in mean relative luminance above 0.05 and no rise shorter than 21 frames at 60 fps |
| Night grade passes `Effects.moodDelta` | `HeroFx.luau:1188-1194` | A test asserts worst delta at most 0.55 and red ratio at most 0.75 for the full-night grade |
| Ring becomes eight broken bronze segments with bone marks, drawn from both horizon ends to the apex | The 36 arcs in `HeroFx.bloodMoon` | Capture shows both arcs meeting at the top at `T.Ring[2]` |

**Sound events per beat.** Keys and descriptions are already in `BLOOD_MOON.md` and `SoundCues.luau:49-67`. Add to the `elevenlabs-sfx` brief: the reference's one audible structural move is a 0.2 s drop to near silence as the pool reaches the edge. Ours has its silence before the burst (9.8-10.6 s); keep that the only near-silence so the burst lands. The Burst cue should start its low boom on `T.Burst` and carry no bright transient, so the sound does not read as a flash the picture no longer has.

**Cost against the 60 fps floor.** Estimates from the prototype's build (`HeroFx.luau:957-1310`); perf-lag measures.

| Layer | Instances (estimate) | Overdraw risk |
|---|---|---|
| Mirror, rim, ripple, boundary | 1 part, 3 small parts with SurfaceGuis, about 26 ImageLabels | Low: flat, one layer over the floor |
| Moon billboard | 1 BillboardGui, about 50 ImageLabels (disc, churn, glow, streak, 36 arcs, 12 marks, outer ring) | Medium: 4-5 stacked layers over about 36 % of screen width |
| Reflection light path | 1 floor decal | Low |
| Pillars | 6 parts plus 6 bands, 12 emitters (dust 30/s, chips 14/s, only during each 0.6 s rise) | Low |
| Burst | shock ring decal, light column, debris | Short-lived |
| Blood sky | cloud emitter at 7/s with large sprites, ash and embers up to 40/s with 3-5 s life (about 120-200 alive) | **High**: big overlapping transparent sprites over the upper half of the screen |
| Lighting | 1 ColorCorrectionEffect, Atmosphere values | Cheap per frame; a full Lighting swap is to verify |

Recommendations: cap live cloud sprites at 12 (or swap them for 3-4 large cards with a slow UIGradient drift); merge the 36 arcs into 8 segment images; cut ImageLabels once their opacity is 0 (`Visible = false`). A true mirrored copy (item S2) would add one extra character and six pillars to render; measure before keeping it.

**Photosensitivity.** Every bright change goes through `ImpactFrame`'s two tiers (`src/client/Controllers/ImpactFrame.luau:3-12`): the night and the blood sky are mood moves (`Screen.settle`, line 340: cap 0.55, ramps at least 0.40 s, hold at least 1.0 s before reversing); the burst is one flash-tier move (`Screen.pulse`, line 330: cap 0.05, ramps at least 0.35 s), scaled by `Effects.flash` so reduced flashes keep 35 %. The prototype keeps its own grade (`HeroFx.luau:1188`) and so bypasses both caps today. No impact cards, no white, no spikes, nothing that reverses within a second. `ImpactFrame.luau` also draws 2D anime impact frames (sunbursts, speed lines; header lines 2-3); use only its `Screen.pulse` and `Screen.settle` grade paths here, never its frames. agy also flagged the lightning forks in the cloud bank (about 21.5 s) as a flash risk: any lightning in our blood sky stays dim and slow, inside the flash tier.

**Standalone prototype plan, no combat code.** It already lives in the sandbox (`outputs/research/styl-vfx/prototype/`, `sandbox.project.json`). Keep it there: client-only, built and torn down per cast by `HeroFx.bloodMoon`, triggered by a sandbox key or the prototype boot script, with the place's Lighting and Atmosphere restored on end (`HeroFx.luau:1149-1161`). Wiring into Hester is a later, separate change owned by wu-twins-bosses and Combat Systems.

## 4. Ordered work lists

### styl-vfx
1. **S1 Flash to the house rule.** Replace the two-frame lift with one eased bloom through the flash tier. Change `T.FlashSeconds` and the check at `test_slam_telegraph.luau:1163`. Accept: the Luau test asserts rise and fall of at least 0.35 s and a peak relative-luminance change of at most 0.05; R5 on a 60 fps capture passes.
2. **S2 Mirror spike for the silhouettes, half a day.** The reference's moon reflection is a separate image (section 2b), so the light path already matches it; only the silhouettes are mirrored. In the sandbox, hide the sandbox floor inside the domain radius on the client and place a flipped, darkened clone of the caster and pillars under a translucent mirror part. Whether hiding works on the arena's floor type (terrain or parts) is to verify. Accept: a side-by-side render against `full/full_f0300.jpg` shows the caster's reflection and the moon's reflection, and perf-lag's frame cost is within 0.5 ms of the light-path version. If it fails either, keep the light path and record why in `BLOOD_MOON.md`.
3. **S3 Palette swap** to the table in section 3, red carried by the emitting layers. Accept: a still at the hold (8.0 s) sampled by the section 6 script shows the moon highlight within 10 % of `#E8956A`, darkest 30 % within 10 % of `#0A0204`, and no pixel class with blue above red.
4. **S4 Eclipse shape and the hold on the point** (section 3 table). Accept: R3 and R4.
5. **S5 Ring as eight broken bronze segments** drawn from both horizon ends. Accept: capture at `T.Ring[2]` shows both arcs met at the apex, bone marks after the line, no green.
6. **S6 Night grade through `Effects.moodDelta`.** Accept: a test passes with worst delta at most 0.55 and red ratio at most 0.75.
7. **S7 Contact sheets of ours** at the same beats as sheets 01-08 and bursts B4-B6, named `bloodmoon_ours_sheet_NN.jpg` beside these, for agy-worker and codex-worker.

### elevenlabs-sfx
1. Author the 12 keys in `SoundCues.luau:50-67` to the notes in `BLOOD_MOON.md`, checking usage first and staying inside the included characters. Accept: each take's length matches its beat span within 10 %; the Burst take's first 50 ms is not its loudest point (no click transient); agy-worker ranks the takes.
2. Make the 9.8-10.6 s window the only near-silence. Accept: a capture's audio shows RMS at least 20 dB below the drone in the last 0.3 s before `T.Burst`.

### wu-twins-bosses (Hester)
1. Decide whether the domain opens Vow Unmade. Accept: a written yes or no in `BOSS_SHEETS.md` beside line 174, with the eight-piece halo tie named if yes.
2. If yes, call `HeroFx.bloodMoon` (or its port) from the phase-change cue on each client, with `At` at Hester and `Back` away from the arena camera. Accept: a two-client capture shows the moon behind Hester on both clients within 2 frames of each other.

### Combat Systems
1. Set when it may play: only inside Hester's existing phase-change window, never during a telegraph (INDEX item 18), skipped or shortened under reduced motion and reduced effects. Accept: a test shows no `BossStrike` telegraph overlaps the domain's 0 to `T.Burst` span.
2. Set what players can do: move and heal freely; no damage from 0 to `T.Burst`; the shock ring at the burst is cosmetic unless Combat writes a hit spec with a standard telegraph. Accept: the combat log of a Play capture shows no damage events inside the domain before the burst.

### perf-lag
1. Profile the sandbox at the worst beat (11-13 s, sky plus moon) on the PC in a quiet window, uncapped. Accept: frame cost under 16.7 ms on the target device class and a MicroProfiler capture saved beside these notes; the live cloud sprite count logged.
2. Re-profile after S2 if the mirror is kept. Accept: within 0.5 ms of the light-path build.

## 5. Review rubric for agy-worker and codex-worker

Compare our capture and sheets against `_sheet_01..34`. Each answer is yes or no with the measurement.

| # | Question | What to measure |
|---|---|---|
| R1 | Does the mirror show the moon's light before the moon itself is on screen? | First frame with moon light on the floor vs first frame with the moon's limb above the horizon (reference: f25 vs f138) |
| R2 | Is the moon 30-40 % of screen width at the hold, standing behind the caster with the caster in silhouette? | Disc width over frame width at 8 s; caster luma below 20 |
| R3 | Does the eclipse sweep slow then fast, ending in a full black disc in a corona? | Frames from first shadow to full black; share of the face dark at 70 % of that time (reference: about 60-65 % by eye at f520) |
| R4 | Is there a held small point in near darkness before the burst? | Frames between the end of the collapse and the bloom (reference: 11 at 30 fps) |
| R5 | Does the burst pass the flash rule? | Mean relative luminance per frame of a 60 fps capture: largest frame-to-frame change at most 0.05, no rise shorter than 21 frames, no more than one rise and one fall in any 1 s window. The reference fails this at f583-f606 |
| R6 | Is it free of ink and cel looks? | No impact cards, no black spike shapes, no flat-colour bands, no outlines in any burst frame |
| R7 | Is the palette red and near-black with no violet left? | Section 6 sampling script on the hold and burst frames: every class has red above blue; ring pixels bronze, not green |
| R8 | Does the ring draw from both horizon ends to the apex? | Frame where both arcs meet, vs `T.Ring[2]` |
| R9 | Does each beat have its sound? | Cue log or audio onsets within 2 frames of each beat in `SoundCues.BloodMoon` |
| R10 | Does it hold 60 fps? | Uncapped frame time at 11-13 s from perf-lag's capture |

## 6. Conflicts with the standing rules, and what is unverified

**Conflicts in the video (not copied):**
- The five impact cards (f584-588) are ink-style flat spikes: the "never cartoonish, no ink outlines" rule rules them out.
- The full-screen white frame at f584 and the opposing changes to f606 break the photosensitivity rule (section 2g).
- The pillars and ring glyphs are flat primitives; the creator rejected flat Neon primitives on 10 Dec. Ours are modelled kit and our own marks.
- The video's moon texture, swirl pattern, glyphs, models and music are not ours to use. Ours are procedural (`prototype/studio/bloodmoon_textures.py`) and ElevenLabs.

**Conflicts in our own prototype today:**
- `BloodMoonTimeline.luau:20` (`FlashSeconds = 2/60`), `HeroFx.luau:1190` (+0.25 brightness for two frames) and the test at `test_slam_telegraph.luau:1163` encode a square two-frame flash. `EffectsPreference.luau:21-34` and `ImpactFrame.luau:3-12` require eased ramps of at least 0.35 s with a 0.05 cap. Item S1 fixes it. The kit's own `Kit.FlashLift` check (`test_slam_telegraph.luau:875`) has the same shape and should be reviewed with it.
- The prototype sets the night grade directly (`HeroFx.luau:1188-1194`) instead of through `Screen.settle`, so neither cap applies. Item S6.

**Unverified (to verify in Studio or the docs):**
- How the original builds its reflection (mirrored clone under a see-through floor is my inference).
- Whether a client can hide the arena's own floor inside the domain (`LocalTransparencyModifier` on parts; terrain cannot be hidden this way as far as I know).
- The instance types named for the original's layers (Sky, sphere mesh, Beam, BillboardGui, ScreenGui cards).
- Overdraw cost of large particle sprites in Roblox and which debug view shows it.
- Whether a Lighting Sky swap mid-fight has a cost spike.
- That the audio has no speech: no transcription backend is installed, and I cannot hear.

**Open question for the creator, researched and decided by the orchestrator if unanswered:** 15 s is long for a boss phase opening. Should Vow Unmade get the full 15 s or a 9-10 s cut (pool and flood together, shorter hold)?

**Sampling script.** The colours and luma numbers came from three short Python scripts (Pillow and numpy) run from the session scratchpad: per-frame band luma and bright share, six-colour median-cut palettes per key frame, and median colour of pixels classified by hue or luma. To reproduce: crop source y 290-564, classify gold as R > 150, R > G + 30, G > B + 20; moon highlight as the brightest 3 %; sky as the darkest 30 %.

## agy second review, 10 Dec

agy-worker reviewed this video independently (`.claude/tmp/agy-vid2.review.txt`, Video D) from 1 fps frames and the rough 2 fps sheets, before these notes. Its timings are about 0.3 to 0.5 s off wherever a fast beat fell between its samples. The critic settled each difference on the per-frame bursts (sheets 10, 19, 22, 23, 25, 27).

| Point | agy said | Frames show | Result |
|---|---|---|---|
| Impact frame | 19.0-19.2 s, one white starburst card | Five card frames f584-f588 (19.47-19.60 s): white with black spikes, two white stars on black, two magenta with black spikes | Notes stand |
| Pool rim | A thin golden ring round the pool, 1.5-3.0 s | The rim is lavender (f31-f46); the gold line is the arena's floor boundary | Notes stand |
| Ring arrival | Gold rings "fade in" and counter-rotate | Two arcs draw up from the horizon on both sides (sheet 19), glyphs riding them; rotation not seen in the bursts | Notes stand on the draw-on; rotation not confirmed from frames |
| Eclipse | A black disc slides diagonally from lower left; totality 18.0 s | The dark side is left and lower left from f516; full black f537 (17.9 s) | Agree on direction; notes' frame times stand |
| Moon surface | Swirling nebula pattern, "not photographic craters" | Pale cratered base under violet swirls (sheet 19) | Notes stand |
| Collapse | Camera FOV punch-in at the point, then shake and punch-out | Everything but the rays shrinks to a point in 8 frames | Neither reading confirmed; section 2f now says so |
| Reflection | A mirror built from inverted duplicates; "Reflectance only reflects the Skybox" | Silhouettes mirrored; the moon's reflection is a separate image (lit through the eclipse, black in one step at f537) | Folded into 2b, 2h and S2. The Reflectance claim is a Roblox engine fact, to verify |
| Sound | A slowed, reverbed song with a female vocal from about 2 s, swelling into the drop at the burst | RMS shows a steady bed and no level change at 19.47 s | Recorded as "agy heard"; neither is a synced effect sound |
| Flashes | Three: the white card, the white-magenta core and beam (19.4-20.0 s), and lightning forks near 21.5 s | Cards and core confirmed (section 2g); lightning is in the watcher's 20.4-22.2 s row, not re-checked by the critic | The lightning added to the photosensitivity paragraph |

agy's points taken into the plan:
- **Teardown on interruption.** Camera, Lighting, Atmosphere and grade overrides and any mirror clones must be restored if the caster dies, respawns or the cast is cancelled, not only at the end. `HeroFx.luau:1149-1161` saves and restores the Atmosphere at the normal end. Add to S1-S7: a test that ending the domain early (destroy at a random time in 0 to `T.Duration`) restores every saved Lighting and Atmosphere value.
- **Perf limits.** One non-shadow-casting light at most; no more than 12 to 16 additive god-ray Beams; no particles under the mirror. These sit beside the cloud cap in the cost section. agy also says world-space `SurfaceGui` rings and moons cost offscreen UI textures; the prototype uses one BillboardGui with about 50 ImageLabels and floor SurfaceGuis. perf-lag item 1 measures it; whether `MeshPart` rings are cheaper is to verify.
- **Keep the build quiet.** agy's sound map (a low bronze bell at the pool, a bowed drone through moonrise, stone grinding for the pillars, a bronze chime for the ring, near-silence at totality, a deep boom with embers) fits `SoundCues.BloodMoon` and gives elevenlabs-sfx prompts. Its bell and chime are aged bronze, never verdigris in any art they inspire.

Not taken: agy's palette (lacquer `#050304`, cinnabar `#B8251C`, oxblood `#4A0A0D`, bone rim `#D8CFC0`, bronze `#8C6A3B` to `#B5894C`) is close to section 3's; section 3 keeps the copper lit limb, which matches a real eclipsed moon. agy's "sumi-ink silhouette dip" in place of the impact card is dropped: ink is ruled out, and section 3 already replaces the cards with one eased bloom.

## Codex first look, 10 Dec

Codex read this video from the rough 2 fps sheets only, before these notes existed (CODEX_REVIEW.md, Part 2). It confirms or queries; it does not overrule the frame-by-frame viewing above.

- Agrees on the order of beats: the ground opens first and shows the moon in the floor, then the rise, the ring, the eclipse, the point, the burst, the cloud sky, and a return that is only partial when the clip ends.
- Its caution, which stands: the stills cannot prove a true planar reflection, a one-frame white-out, the materials used, the sound, or a complete reset.
- For wiring it in later: `BossEffects` already takes part in encounter cue routing and cleanup, and `WuEffects` owns Hester's spatial groups; `ImpactFrame.settle` can own the slow grade and `reserve`/`pulse` the shared transient; `EnvironmentController` already blends sky and atmosphere, so a temporary grade needs one explicit owner with cleanup on phase cancel, encounter exit, death, respawn and camera replacement. A match-local trigger can use server cue time, with each client entering at the current beat age. The floor stays non-colliding; damage and warnings stay with the server.
- Cost: the whole frame has 16.67 ms. The costs to isolate are stacked translucent cloud and glow, a large glossy floor with a second image, full-screen grading, the ring images and the debris burst. Start from one depth-tested moon surface, an authored broken reflection, one ring texture or a few segments, and a bounded pool. The prototype's roughly 50 ImageLabels and layered nebula need an on and off comparison, including first activation and a repeat.

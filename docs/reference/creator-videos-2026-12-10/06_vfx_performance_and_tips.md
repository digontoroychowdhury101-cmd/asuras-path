# 06 VFX performance and craft tips: creator reference videos, 10 Dec 2026

Watcher: Opus. Owners: `perf-lag` (performance) and `styl-vfx` (craft). Linked from `docs/reference/creator-videos-2026-12-10/INDEX.md`.
Frames, sheets, bursts, zooms and audio: `C:/Users/disha/Downloads/asura-creator-videos/06_vfx_performance_and_tips/`.

The creator's notes:
- PERF, `v12025gd0000dbdbb4fog65ofs8h5m80.mov`: "contains a video explaining how to make it such that vfx do not lag our game but the implementation of this must not sacrifice visual and aesthetic integrity"
- TIPS, `v15044gf0000dbg9eg7og65mrppak5sg.mov`: "tips on improving vfx"

| Video | Probe | What it is |
|---|---|---|
| PERF | 12.93 s, 30 fps, 388 frames, 854x480 landscape, H.264; AAC 44.1 kHz stereo | A TikTok by @d86_vfx titled "Clean VFX Showcase": three looping elemental effects on a dark grid, then the TikTok end card |
| TIPS | 24.30 s, 30 fps, 729 frames, 480x854 portrait (content in a 16:9 band, y 190 to 620), H.264; AAC 44.1 kHz stereo | A TikTok by @lyricvfx captioned "Day 13ish of doing vfx": a Roblox Studio sword combo (lightning charge, slash, impact frame, shockwave), shown twice, then the end card |

**Read this first.** Neither video explains anything. There is no speech and no on-screen text beyond the two titles. PERF is a showcase of finished effects, not a tutorial; whatever explanation the creator saw was probably in the TikTok caption or comments, which these files do not carry. So the performance techniques in section 2 are **read off the picture** (what makes these effects cheap to draw), not quoted from the author, and every Roblox engine claim is marked "to verify". TIPS is a beginner's showreel; its "tips" are the techniques it demonstrates.

Transcript: video-analyzer `get_transcript` failed on both files ("No speech-to-text backend available"). Windows SAPI dictation on the extracted wav returned nonsense at confidence 0.00 to 0.08. Spectral measurements (below) show tonal music, not speech. **No speech found in either video.**

Sheets (every tile stamped with time and source frame number, at most 16 tiles, at most 2400 px wide):
- PERF: `v12025..._sheet_01` to `_04` (whole video at 4 fps). Burst at 30 fps, orbs zoomed (x 130 to 730, y 150 to 330): `v12025..._burst30fps_orbs_0.0-1.6s_sheet_01` to `_03` (source frames 1 to 48). Single frames at 3x zoom: `v12025.../zoom3x_0090.jpg` to `_0093.jpg`, plus `zoom_toolbar.jpg`, `zoom_topright.jpg`.
- TIPS: `v15044..._sheet_01` to `_06` (4 fps, cropped to the content band, frames 1 to 81, end card omitted). Bursts at 30 fps, cropped y 280 to 600: `_burst30_charge_2.4-3.5s_sheet_01`, `_02` (src 73 to 104); `_burst30_slash_hit_5.0-6.0s_sheet_01`, `_02` (src 151 to 182); `_burst30_impactframe_7.6-8.1s_sheet_01` (src 229 to 244); `_burst30_impactrelease_9.2-9.7s_sheet_01` (src 276 to 291); `_burst30_sunflare_slash_14.4-15.4s_sheet_01`, `_02` (src 433 to 464).
- 4 fps sheet stamps are about 0.1 s early: tile k is stamped (k-1) x 0.25 s but shows source frame 7.5(k-1)+4.5 rounded (pixel-matched: k 11 = frame 79, k 38 = frame 282, k 45 = frame 334), so add about 0.11 s or 4 frames when crossing to the 30 fps bursts. Burst stamps are exact.
- Raw: `<stem>/f4/` (4 fps, `NNNN.jpg` = 4 fps index), `<stem>/full/` (every frame, `NNNN.jpg` = source frame N, t = (N-1)/30), `<stem>/<stem>.wav` (mono 16 kHz).

## 1. What each video shows

### PERF, "Clean VFX Showcase"

| Time (s) | Source frames | On screen |
|---|---|---|
| 0.00 to 9.00 | 1 to 270 | Title "Clean VFX Showcase" top centre; "TikTok @d86_vfx" watermark (top left, moving to bottom right at 5.0 s). A Studio-like viewport: black sky, a perspective grid floor (#2B2C39 lines on #000000) with a steady coloured tint on the floor under each effect (section 2, P4). Three effects hover side by side and loop continuously: **fire** (left), **lightning** (centre), **frost sparkle** (right). A small plugin toolbar at bottom centre shows four icons (green house, red flame, blue picture, grey gear) and a grey round icon top right. Nothing is clicked; the camera does not move |
| 9.00 to 9.75 | 271 to 293 | TikTok logo glitch transition (cyan/white/red bars) |
| 9.75 to 12.93 | 294 to 388 | End card: TikTok logo and search bar; the bar is blank until frame 299 and shows "@d86_vfx" from frame 300 (9.967 s) |

Measured over 26 frames sampled 1/3 s apart (threshold: luma > 90 inside a 200x200 box per effect). This is the whole footprint (core, halo and specks). The brightest core alone (luma > 240, 27 frames, same boxes) is much smaller: fire median 2.5% wide x 6.0% tall, lightning 2.1% x 4.8%, frost 6.7% x 12.1%; at luma > 200 it is 4.6%, 6.8% and 8.3% wide:

| Effect | Footprint (median bbox) | Share of the 854x480 frame | Bright blobs per frame (median, range) | Core / mid / edge colour (frame 90) | Behaviour |
|---|---|---|---|---|---|
| Fire | 71 x 95 px | 8.3% wide, 19.7% tall | 9 (4 to 15) | #FDFAB9 / #F3B93D / #BE550E | A bright core that stays at the base but changes shape every source frame (teardrop at frame 1, round at 47, wide and multi-lobed at 27); dim red-orange flame tongues between core and embers (median #712205, pixels of luma 35 to 90 with R > 1.8G, box x 150 to 310, y 130 to 300, 27 frames); 4 to 15 small embers rise, mostly upward, drifting left on some beats and right on others |
| Lightning | 70 x 97 px | 8.2% wide, 20.1% tall | 4 (2 to 14) | #B1F4FD / #59A3EC / #1A50AF | A cluster of thin arcs; the arc shape is completely different on every source frame (triangle at 0.567 s, scribble at 0.600 s, hollow ring at 0.700 s, filled glowing oval at 0.733 s, solid cloud at 0.867 s). It alternates between thin arcs and filled plasma frames (frames 23 and 27 filled). A few one-frame filaments and tiny detached sparks break out of the cluster |
| Frost | 91 x 112 px | 10.7% wide, 23.2% tall | 41 (29 to 53) | #E2F4FA / #85A6BD / #425E76 | A white glowing core inside a fine speckled haze (median #2D4760 for luma 40 to 120 blue-dominant pixels, box x 560 to 720, y 130 to 300), with many tiny specks (1 to 3 px) and a few larger round glints that drift outward and fade. agy reads some glints as 4-point stars; not resolvable at 480p |

Audio: no speech. 0.0 to 3.5 s a quiet tonal intro (-16 to -22 dB RMS, 90 to 96% of energy in 40 peak bins around 324 to 576 Hz); 3.5 to 9.5 s louder with sub-bass at 52 to 68 Hz (-7 to -11 dB), a beat drop; silence from 10.3 s. Tempo estimate 94 bpm. Music bed; no sound tied to the effects.

### TIPS, "Day 13ish of doing vfx"

Caption "Day 13ish of doing vfx" for the whole video. The footage is a screen capture of Roblox Studio (toolbar visible) at 16:9 inside the portrait frame. Watermark "TikTok @lyricvfx". The same combo plays twice: pass 1 at 0.00 to 11.07 s, pass 2 at 11.10 to 20.27 s (the impact frames sit 9.2 s apart: 7.767 s and 16.967 s). Pass 2 is a separate capture: its Establish shot is cut to about 0.6 s (frames 334 to 351, charge visible by frame 352) and the game view sits smaller inside a visible Studio window. End card 20.30 to 24.30 s.

Area percentages below are of the game viewport (x 0 to 480, y 273 to 585 of the portrait frame, 480 x 312 px, found from row luma over 86 frames), pass 1. The earlier "of the frame" figures mixed bases; where a number was re-measured it says so.

| Time (s) | Source frames | Beat | What happens |
|---|---|---|---|
| 0.00 to 2.23 | 1 to 68 | Establish | Two R6-style avatars in a sunlit Studio baseplate; a strong warm sun bloom behind them; the swordsman faces away with a sheathed katana |
| 2.25 to 2.97 | 68 to 90 | Charge | Cut to a close-up of the sheath. Jagged blue crackle arcs appear at the scabbard tip on frame 73 (2.400 s) and cover the scabbard by frame 81 (2.667 s): **8 frames, 0.27 s** to full cover. The build then continues to the release at frame 91: **18 frames, 0.60 s** from first crackle to release. Guard glint: faint bloom on frame 79, vertical streak on 80, bright white star 81 to 86, leaving the frame as the camera tracks on 87 and gone by 88. It switches on **12 frames before the release** |
| 2.57 to 3.13 | 78 to 95 | Spill | Pale flat splash shapes (#C1E2EC, hard-edged, no gradient) start small near the guard on frame 78, fill the lower half of the view from about frame 82 and last to frame 95, overlapping the release; the camera pushes along the blade |
| 3.00 to 3.30 | 91 to 100 | Release | A saturated blue wave of water with crackle edges (#2DA4D2) surges in from the lower left, frames 91 to 97 (**7 frames**, a corner remnant on 98). Coverage of saturated blue (B > 150 and B - R > 60) is 18% of the viewport at frame 91, 29% at 93 and 40% at 95; by eye it fills about half the view at frame 95. Vertical cyan-white light shafts from frame 93; a white water column and a foam ring round the caster's legs, frames 97 to 100. The shot changes at frame 96 |
| 3.33 to 4.75 | 101 to 143 | Aura | A horned, toothed blue water-dragon head rises behind the swordsman (frames 104 to 149); splashes and crackle at his feet; a wide pale blade-swing ribbon (frames 128 to 134, 4.23 to 4.43 s); a burst of flat pale splashes across the lower view (frames 137 to 140, about 4.53 to 4.63 s) |
| 5.00 to 5.40 | 151 to 163 | Wind-up and follow-through | Frames 151 to 155: the swordsman raises the katana, the dragon's tail at the top of the view. Frames 156 to 163: clusters of small white-blue water-spray marks (squiggles and little rings, each a few px; each cluster about 8 to 12% of the view wide) hang in the air and drift. Hard-edged, flat |
| 5.433 to 5.567 | 164 to 168 | Wipe | A blue body with a thick hard white rim (body #0B76C0, rim #E7FDFC; likely the dragon's body or tail, U-shaped) sweeps past the lens: **5 frames**. Re-measured: saturated blue 49% and 52% of the viewport on frames 166 and 167, white rim 12 to 13% more, so about 60 to 65% covered at peak. It hides a shot change between frames 164 and 168. The warm yellow glare (#E3C730) visible from frame 165 is the sky's sun, not an authored flare: the same sun bloom sits on the horizon in the Establish, launch (frames 192 to 203) and shockwave shots |
| 5.60 to 5.87 | 169 to 177 | Slash | Toothed blue dragon jaws open at the top right, frames 169 to 174, gone on 175. A translucent white-blue horizontal water-ring slash (#CCE1E7) sweeps round the caster and through the target in 4 frames (171 to 174, 5.667 to 5.767 s), spanning roughly 80% of the view's width by eye (the earlier 27% was a pixel share, not a span). Then a sharp diagonal double slash with a white hit flash launches the target, frames 175 to 177 (pass 2: 451 to 453) |
| 5.90 to 7.70 | 178 to 232 | Launch | Target knocked away; low-angle shots, sky sun on the horizon, debris; a straight cyan beam across the sky (frame 189), red blood marks on the ground (frames 192 to 203) and the target's head apparently flying free (gore: not part of our brief). Shot changes seen at frames 188, 189 and 200; frame 230 is an empty one-frame glitch |
| 7.733 | 233 | Pre-white frame | The cut to the impact shot: silhouettes and the ribbon on the normal sky, one frame before the white fill |
| 7.767 to 9.333 | 234 to 281 | **Impact frame** | The whole frame turns white (#FEFEFE, 84% of pixels). Both fighters become flat black silhouettes (#100001; the target is dark red #2B1619). A blue-violet ribbon trail (#919EDE) loops around the target. The ribbon shoots from the upper left through the swordsman into the target and loops back (frames 235 to 237); both figures move fast on 234 to 237, then drift slowly. **48 frames, 1.6 s**. Mean luma of the content band jumps from 101 to 218 in one frame and falls from 226 to 34 in one frame (viewport re-measure: 104 to 221, and 230 to 34; white 84 to 90% of the viewport) |
| 9.367 | 282 | Streak frame | **One frame** of black (#060607, 66% of the viewport) with wide rippled grey slash ribbons crossed by 3 to 4 sharp white streaks |
| 9.40 to 9.73 | 283 to 293 | Shockwave | A large translucent sphere with a bright rim (#E4F5FA; the rim pixels alone were 3.6% of the frame) around the hit point, about 40 to 45% of the view wide on frame 283 and about 31% on 286 by eye: it shrinks on screen as the camera pulls back. A white slash dart enters top right (283 to 285), spears the whole view through the sphere (286 to 287) and fades (288). The rim breaks into cloud wisps from frame 288, clearly on 289 to 290; faint wisps remain to 293, gone by 294: **about 11 frames** |
| 9.75 to 11.07 | 293 to 332 | Settle | Wide shot, both fighters on the ground, big warm sun bloom left |
| 11.10 to 20.27 | 334 to 609 | Repeat | Pass 2, the same beats with a short Establish (impact frame 510 to 557, 16.967 to 18.533 s, 48 frames; frame 558 silhouettes on the normal sky; streak frame 559 only, 18.600 s; shockwave from 560) |

Audio: no speech. A continuous music bed, median -18 dB, tempo estimate 69 bpm; quieter at 13.5 to 16.0 s (-23 to -28 dB); silence 19.0 to 19.9 s; the end-card sting at 20.0 to 21.0 s is the loudest part (-8 dB). Peaks of +7 to +8 dB sit near the effect beats in pass 1 but only +2.5 dB at the pass 2 streak frame, so the music is not cut to the hits. **The video has no authored effect sound.** (Second review re-measured the 0.5 s loudness envelopes of both wavs: the quiet stretches, silences and the -8 dB sting match.)

## 2. The techniques, broken down

### PERF: why these effects are cheap to draw

Read from the frames. The author states none of this. Engine behaviour is "to verify in Studio or the docs".

| # | Technique | Evidence on the sheets | How to rebuild it |
|---|---|---|---|
| P1 | **Small screen footprint.** Each effect's whole footprint (luma > 90) fills about 8 to 11% of the frame width and 17 to 23% of its height; the brightest core (luma > 240) is only 2 to 7% wide | Footprint table above | Size the bright core, not the halo, to the gameplay read. Particle fill cost grows with the screen area covered and the number of overlapping transparent layers (general GPU fact; Roblox specifics to verify with the MicroProfiler) |
| P2 | **Detail in the texture, not in the count.** The lightning has 2 to 14 bright blobs yet a new arc shape every 1/30 s; the fire core changes outline every frame | Orb burst sheets 01 to 03, zooms 0090 to 0093 | A flipbook texture (an animated sprite sheet on one particle) or a set of arc textures swapped per particle. Roblox `ParticleEmitter.FlipbookLayout` / `FlipbookMode` exist (to verify the grid sizes and texture-size limit in the docs). One flipbook particle replaces dozens of plain ones |
| P3 | **One hot core plus many tiny specks, few big cards.** Frost uses 29 to 53 specks of 1 to 3 px around one core; nothing large overlaps | Frost column of the burst sheets | Density from many very small particles is cheap in fill. Large camera-facing cards stacked on each other are the expensive case |
| P4 | **Glow mostly from blending; a steady floor tint under each effect.** The cores read as light. The floor directly under each effect carries a coloured tint that does not pulse: mean RGB over frames 1 to 270, boxes 70 x 30 px just below each effect (y 295 to 330): fire (23,9,5) against (4,4,4) on bare floor, lightning (6,15,54) against (8,9,23), frost (16,27,41) against (6,10,16); p10 to p90 within 3 levels, correlation with the effect's own brightness 0.2 to 0.3. The lightning tint is the strongest and has hard tile-shaped edges | Frames 1 to 270; frame 27 brightened 3x | Additive-looking particles (`LightEmission` 1) carry the glow. The floor tint could be one constant light per effect, a floor decal or bloom spill (unknown); either way it is steady, not a flickering light per particle |
| P5 | **Short particle lives, constant population.** Embers and specks fade within about 0.3 to 0.6 s; the count per frame stays inside a narrow band | Blob counts stay in range across 9 s | A low steady `Rate` with short `Lifetime` keeps the live count bounded |

### TIPS: the craft

| # | Technique | Numbers from the frames | Rebuild |
|---|---|---|---|
| T1 | Anticipation on the weapon before the release | 18 frames (0.60 s) from first crackle to release, the crackle at full cover after 8; a guard glint on from frame 79, 12 frames before the release, bright for 6 frames (81 to 86); a spill of splashes overlapping the release; then 7 frames of saturated release | Emit a growing crackle on the sheath or blade, a star glint at the guard, then the release burst |
| T2 | Cut-ins and close-ups per beat | Shot changes checked by eye on the frames: 3.167 (frame 96), 5.167 (156), one hidden under the wipe between 164 and 168, 6.233 (188), 6.267 (189), 6.633 (200), 7.733 (233), 9.367 (282), 9.400 (283). 3.0 s is the wave arriving and 7.77 s the white fill, not cuts; 6.0 s is a fast camera move or a cut (undecided). The wipe is used to hide a cut | Scripted camera shots on the caster's own client for showcase moves |
| T3 | Wipe that hides a cut | Blue body with a white rim for 5 frames, about 60 to 65% of the view at peak | A camera-facing crescent card swept across the view |
| T4 | Complementary accent (our idea, not the video's) | The warm glare #E3C730 against the blue #0B76C0 is the sky's sun, present in shots with no effect; the video shows the contrast but did not author it | One warm light accent at the contact point of a cold element |
| T5 | Impact frame | One pre-white frame with silhouettes on the normal sky, then a white field, black silhouettes, a coloured trail that traces the dash path; 48 frames; then a 1-frame black streak frame | See section 6: we can keep the composition, not the flash |
| T6 | Shockwave that dissolves rather than pops | Translucent sphere with a bright rim, about 11 frames, fraying from its 6th frame; a slash beam staged through it (3 frames enter, 2 full, 1 fade) | A sphere mesh or a camera-facing rim card with an erosion (alpha threshold) texture so it frays at the end. Whether a Roblox material can give the sphere's bright rim (for example ForceField) is to verify |
| T7 | Hanging spray after the hit | Clusters of small flat water-spray marks drift for about 0.27 s (frames 156 to 163) | Low-speed, high-drag droplets or sparks with short lifetime, rendered soft |

## 3. How it adapts to our game

What we have today (read from `src/` at HEAD):
- Hit effects build new instances per hit and clean up with `Debris:AddItem`: `CombatVfx.luau` (carrier part, emitter and beams per burst, lines 25 to 122), `GameFeelController.luau:251-259`, `EnemyDissolve.luau:41-61`, `BossEffects.luau:32`, `MasteryEffects.luau:29`. Bursts are capped (`PresentationAssets.Limits.Bursts = 16`, oldest removed first) but never reused.
- `SkillKit.emitter` creates a fresh `ParticleEmitter` per call, and `SkillFx.burst` (`SkillFx.luau:158-163`) makes one per burst.
- No flipbooks anywhere: `FlipbookLayout` appears 0 times in `src/`. The pipeline to make them exists (`docs/vfx/MAKE_FLIPBOOK.md`, black/white render pairs to straight-alpha sheets).
- High continuous rates: `FireStorm.luau:153` drives flames at `Rate = 260 * env`; `WuEffects.luau:252` smoke 30/s; `MovementEffects.luau:76` dust 35/s.
- Comfort switches: `EffectsPreference` has `ReducedEffects`, `Decor` density shares (Combat 0.25) and the flash tier (`LuminanceCap` 0.05, `MinRamp` 0.35 s). There is no client-wide live-particle budget yet; perf-lag proposed one (300) in `outputs/perf/2026-12/VFX_COST_AUDIT.md` rule 3.
- `ImpactFrame.luau` already draws 2D impact frames with the caster's silhouette and a coloured rim, inside the flash budget, and never fills the screen.

### Performance techniques, ranked by lag saved per unit of visual risk

| Rank | Change | Already done? | Where | Visual cost | How the look is kept | "Done" looks like |
|---|---|---|---|---|---|---|
| 1 | **Pool hit-effect carriers and emitters.** Keep N prebuilt carriers (part + emitter + beams) per kind in the client folder; on a hit, move one, retint, `:Emit(n)`, and return it after its life instead of `Instance.new` + `Debris` | No (capped, not reused). Pooling exists only for telegraph billboards (`InterfaceController.luau:1121-1141`) | `CombatVfx.luau` `carrier`, `Vfx.ring`, the spark burst at 86-94 and 116-121; `GameFeelController.luau:251`; `EnemyDissolve.luau:41`; `SkillFx.burst` | None: the same emitter settings fire | The pooled emitter keeps every property; only CFrame and colour change per use | 50 hits in 10 s: Workspace descendant count returns to its start, zero `ParticleEmitter` creations after warm-up (debug counter), matched-frame captures identical |
| 2 | **One client-wide live-particle budget**, with each spawn's density `min(preference, budget left / its peak)` | Proposed (`VFX_COST_AUDIT.md` rule 3), not built | `src/shared/EffectsPreference.luau` (new `ParticleBudget`), read by `SkillKit.emitter`, `SkillFx.burst`, `CombatVfx` | Low: only under overload (boss slam plus several casts) do emits thin | Thin the far and other players' effects first; the caster's own and every telegraph keep full density (telegraphs are never thinned, as `EffectsPreference` already promises) | In a capture of one boss slam plus four casts, the live count stays at or under the budget; a single cast alone is pixel-identical to today |
| 3 | **Bystander scale for other players' effects** (density 0.5, no grade, capped size), as in the cost audit | Proposed, not built | Wherever a cue plays for a non-caster: `SkillFx`, `HeroFx` (styl-vfx working copy) | Low: other players' moves are smaller on your screen | The caster always sees the full version; bystanders keep the silhouette and colour, lose only density | Two-client capture: client B sees A's move at half density, A sees it full |
| 4 | **Cap and fade large camera-facing cards near the camera** (audit: 26-stud star cap; shrink under 30 studs) | Proposed | Slam and hero builders in styl-vfx; `CombatVfx.ring` BillboardGui size | Low to medium: very close hits lose some screen fill | Keep the bright core size; cap only the soft halo; PERF shows the core carries the read (P1, P3) | Overdraw view (to verify the Studio render-debug option) at melee range shows fewer stacked layers; side-by-side at 15 studs reads the same |
| 5 | **Flipbooks to replace particle count** for fire, smoke and lightning (P2) | No (0 flipbooks) | `FireStorm.luau:153` (260/s), `WuEffects.luau:252`, `MovementEffects.luau:76`, `SkinWeaponFx.luau:56-72`; textures in `PresentationAssets.Textures` | Medium: a flipbook can look canned if it loops visibly | Render the sheets from soft volumetric Blender smoke and fire with `docs/vfx/MAKE_FLIPBOOK.md` (fits "never cartoonish"); randomise start frame and rotation per particle; keep a few plain embers on top for life | FireStorm at about 60/s with an 8x8 flipbook matches today's 260/s in a matched-frame render, judged side by side, with fewer live particles in the stats |
| 6 | **Few, steady lights** (P4: PERF shows one steady floor tint per effect, no flicker) | Partly: `SkillKit.light` sets `Shadows = false` | `SkillKit.light` callers; short bursts in `CombatVfx`, `SkillFx` | Low | Keep one light for big moves whose glow should touch the ground; use `LightEmission` glow for hit sparks | Count of PointLights alive during a 4-player fight is at most one per big move |
| 7 | **Short lives, steady rate** (P5) for ambient emitters | Mostly | `WuEffects`, `MovementEffects`, ambience controllers | Low | Keep the look by raising per-particle size slightly when lifetime drops | Live count per emitter stays flat over a 30 s capture |

Debris versus `task.delay`: both are fine for cleanup; switching gives no measurable gain on its own. Pooling (rank 1) is the change that matters.

### Craft techniques, adapted to our themes

| Video technique | What we keep | What we change for Asura's Path | Where |
|---|---|---|---|
| T1 charge on the sheath | The 0.60 s build (crackle full by 8 frames, then the spill) and a glint that lights about 12 frames before the release | Our elements and palettes (Qi gold, Sanguine red, Wyrm storm), soft crackle, not flat flecks | `SkillFx.converge` already gathers motes; add a weapon-bound crackle layer for sword arts (`SkinWeaponFx.luau`) |
| T2 cut-ins | Short close-ups on the caster's client for showcase moves only | Never for ordinary hits; bystanders never get camera moves; Reduced motion skips them | Showcase shot modules (`SupernovaShots`, `SunShots`) |
| T3 sweep wipe | A sweeping shape as the slash's leading edge | Soft-edged, translucent, no hard white outline; well under the video's 60 to 65% of the screen | A slash card in `CombatVfx` or HeroFx |
| T4 warm accent (our own idea; the video's warm glare is its sky sun) | One warm point at the contact of a cold move | Bronze-gold or ember, never a full sun bloom | Spark colour sequences in `CombatVfx` |
| T5 impact frame | The composition: dark figures plus a coloured trail along the dash path on a lifted field | Inside the flash tier: no full-screen white, no 1-frame black, eased 0.35 s ramps. Figures are soft rim-lit dark shapes with atmospheric falloff, never flat black cel fills | `ImpactFrame.luau` (already this design) |
| T6 fraying shockwave | A translucent sphere or ring that breaks into wisps over about 11 frames | Erosion texture, soft edge | `CombatVfx.ring`, `SkillFx` pressure wave |
| T7 hanging spray or sparks | Slow, high-drag droplets or sparks for about 0.3 to 0.4 s | Our colours; matching crackle SFX | `CombatVfx` spark burst |

Every one of these ships with sound (standing rule): the videos carry none, so `elevenlabs-sfx` authors a crackle build, a release, a slash and a ring for each.

## 4. Work lists

### perf-lag (ordered)

1. **Pool the hit carriers and emitters** in `CombatVfx.luau`, `GameFeelController.luau`, `EnemyDissolve.luau` and `SkillFx.burst`. Accept: a recorded Play capture of 50 hits in 10 s shows the Workspace descendant count back at its start and zero emitter creations after warm-up (logged counter); a matched-frame still of one hit is identical before and after.
2. **Live-particle budget** in `EffectsPreference` (start at 300, as the audit proposes), applied in `SkillKit.emitter`, `SkillFx.burst` and `CombatVfx`; telegraphs exempt. Accept: Play capture of a boss slam plus four casts with the live particle count overlaid, never above the budget; a single cast alone matches today frame for frame.
3. **Bystander scale** for other players' moves. Accept: two-client capture, client B's view of A's move at half density and no grade, A's own view unchanged.
4. **Card size cap and near-camera fade.** Accept: capture at 10, 15 and 30 studs from a hit; halo shrinks only under 30 studs; core size unchanged.
5. **Light audit.** Accept: a 4-player fight capture with a PointLight count overlay, at most one per big move.
6. **Measure.** A focused-window MicroProfiler capture (rbx-perf-profiling skill) of the worst case before and after items 1 to 5. Accept: frame time and particle counts recorded in `outputs/perf/2026-12/`.

### styl-vfx (ordered)

1. **Flipbooks** for fire, smoke and lightning via `docs/vfx/MAKE_FLIPBOOK.md` (soft volumetric renders, our own). Accept: matched-frame render of FireStorm today versus the flipbook version at about a quarter of the rate, judged side by side; no visible loop over 5 s.
2. **Sword charge beat** (T1): crackle build reaching full cover in about 8 frames, total build to release 16 to 20 frames at 30 fps equivalents (0.53 to 0.67 s), glint lit about 12 frames before release, release burst. Accept: 60 fps capture, build length and glint lead counted in 30 fps equivalents within those ranges (pilot targets from one video; tune on our own captures).
3. **Fraying shockwave** (T6). Accept: capture shows the sphere or ring gone within 9 to 13 frames at 30 fps, frayed edge visible in the last 4 to 6.
4. **Hanging sparks** (T7) and **warm accent** (T4, our own idea) on the heavy hit. Accept: capture shows sparks alive 0.3 to 0.5 s and one warm point at contact.
5. **Impact-frame composition** inside the flash tier (T5): soft rim-lit dark figures (no flat black cel fill) plus a coloured trail along the dash path, lifted field. Accept: capture passes the photosensitivity suite (`test_photosensitivity`) and the luma of the frame never jumps more than the flash budget allows.
6. **Sound for each** with `elevenlabs-sfx`. Accept: each effect's capture plays its own sound on the beat.

## 5. Review rubric for agy-worker and codex-worker

Compare our capture against the sheets named in brackets. Each is yes or no.

1. For ordinary hit effects (not showcase moves), is the whole footprint (luma > 90) at or under about 11% of the screen width, and the brightest core (luma > 240) at or under about 7%, at mid range? Measure both bboxes in a 1280-wide still. Pilot target: PERF's camera distance is unknown, so confirm on our own captures before enforcing. [PERF sheets 01 to 03]
2. Does the fire or lightning silhouette change at least every 2 frames at 30 fps without a visible loop over 5 s? Step through 60 frames. [PERF burst 01 to 03]
3. Does the live particle count stay at or under the budget in the worst-case capture? Read the overlay.
4. After 50 hits, is the Workspace descendant count back to its starting value, with no emitters created after warm-up? Read the debug log.
5. Does a sword art show a build of 16 to 20 frames (30 fps equivalent) from first crackle to release, with a glint lit before the release? Count frames. [TIPS charge bursts 01 and 02, frames 73 to 91]
6. Does the shockwave fray and vanish within 9 to 13 frames (30 fps equivalent)? Count frames. [TIPS impactrelease burst, 283 to 291, plus full frames to 294]
7. Is every effect soft-edged, with no hard flat fills, cel bands or outlines? Zoom a still to 3x. [Contrast with TIPS charge burst 02: the splashes there are the flat look we reject]
8. Does no frame change mean luma by more than the flash tier allows, and is there no full-screen white or black frame? Plot mean luma per frame. [TIPS impact frame 7.767 s: 101 to 218 in one frame is the failure case]
9. Does the caster's view match today's frame for frame when alone (no visual loss from the perf work)? Matched-frame diff.
10. Does each effect have its own sound on its beat? Listen with the capture.

## 6. Conflicts with the standing rules, and what is unverified

Conflicts (named, not resolved here):
- **Flash and strobe.** TIPS's impact frame turns the whole frame white for 48 frames and then black for 1 frame; mean luma jumps 101 to 218 and 226 to 34 in single frames. `EffectsPreference` says "Nothing may flash or strobe" (LuminanceCap 0.05, MinRamp 0.35 s, MinRecut 0.35 s). We cannot copy it; only the composition carries over.
- **Cartoonish fills.** TIPS's splashes (#C1E2EC flat fill, hard edge), the spray marks, the wipe's hard white rim and the flat black silhouettes are cel-style. The standing rule bans cel bands, ink outlines and toon sheets. Keep the timing and composition, render soft.
- **Sound.** Neither video has effect sound; ours must.
- **Sourcing.** Both videos are someone else's work (@d86_vfx, @lyricvfx). We take measurements and technique only; no textures, frames, plugin or names.
- PERF's toolbar suggests a VFX plugin made these; nothing says what it is or its licence. Do not seek it out on that basis.

Unverified:
- That PERF explains anything: it does not, in picture or sound. The creator may have read the TikTok caption; ask if a specific tip was meant.
- That PERF uses flipbooks (inferred from the per-frame shape changes; could be random texture swaps or several emitters).
- Roblox facts to verify in Studio or the docs: `ParticleEmitter.FlipbookLayout` grid sizes and texture-size limit; how particle fill cost scales in Roblox's renderer; whether off-screen emitters still simulate; which render-debug view shows overdraw.
- TIPS's 48-frame impact frame may be slowed in editing, not in game.
- What makes PERF's floor tints (constant lights, decals or bloom spill).
- Frost's star-shaped glints (agy) and the target's detached head in TIPS: not resolvable at 480p.
- Tempo estimates (94 and 69 bpm) come from an autocorrelation of the loudness envelope and may be half or double the real tempo.

## agy second review, 10 Dec 2026

agy reviewed from the JPEG sheets only (no audio, no `src/`). Each claim was checked by an Opus reviewer on the full-resolution extracted frames (`<stem>/full/`) with Pillow; regions are named in the lines above.

- PERF floor "no light pool except a blue strip" (P4): **confirmed in part.** A steady coloured tint sits under all three effects (fire, lightning, frost; RGB in P4). agy's "dynamically pulsing" pool is **refuted**: p10 to p90 within 3 levels over 270 frames, correlation 0.2 to 0.3. "Glossy vertical reflections" not seen. P4 and perf rank 6 rewritten.
- PERF lightning ring at 0.733 s: **confirmed wrong.** Hollow ring is frame 22 (0.700 s); frame 23 is a filled oval; arcs alternate with filled plasma frames. Fixed.
- PERF fire "fixed teardrop core", embers "up-left": **confirmed.** Core stays at the base but changes shape; embers rise mostly up, drifting either way. Fixed.
- PERF end card handle from 9.75 s: **confirmed.** Blank to frame 299, handle from frame 300 (9.967 s). Fixed.
- TIPS charge "lightning flecks": **refuted.** Frames 73 to 81 show jagged crackle arcs, not smoke wisps. Kept as crackle.
- TIPS spill from frame 82, glint lit to frame 88: **confirmed.** Splashes from 78 to 95; glint bright 81 to 86, gone by 88, lit 12 frames before the release at 91. Build to release is 18 frames (0.60 s). T1, adaptation row, styl-vfx item 2 and rubric 5 changed.
- TIPS release "blue lightning burst, 18%, 5 frames, shafts 3.20 s": **confirmed in part.** It is a blue water wave with crackle edges, frames 91 to 97 (7 frames); shafts from 93. Coverage re-measured on the viewport: 40% saturated blue at frame 95 by threshold, about half by eye. agy's 55 to 65% is not supported by the threshold; stated as a range.
- TIPS follow-through "2 to 8 px crackle sparks": **confirmed.** Frames 151 to 155 are the wind-up; 156 to 163 are flat water-spray marks in clusters about 8 to 12% wide. T7 relabelled.
- TIPS wipe "crescent, 45%" and the warm flare as an authored accent: **confirmed.** Blue body with a hard white rim, about 60 to 65% of the viewport at peak, hiding a cut; the warm glare is the sky's sun, seen in shots with no effect. T3, T4 and their adaptation rows relabelled (T4 kept as our own idea).
- TIPS camera cuts in T2: **confirmed in part.** 3.0 s and 7.77 s are not cuts (cut at 7.733 s, frame 233); one cut sits under the wipe (164 to 168) rather than two at 5.43 and 5.57 s. 6.0 s is **undecided** (fast move or cut). T2 replaced with a list checked by eye.
- TIPS shockwave "3.6%, ring card, fray at 9.633 s": **confirmed.** A translucent sphere about 40 to 45% of the view wide on frame 283 (agy said 28 to 32%; that fits frame 286, 31%). Fray from frame 288, faint wisps to 293, gone by 294: about 11 frames. Section 1 row, T6, adaptation row, styl-vfx item 3 and rubric 6 changed to 9 to 13 frames.
- Rubric 1 conflates footprint with core: **confirmed.** Core (luma > 240) measured at 2 to 7% wide against an 8 to 11% footprint. Rubric 1 now checks both, ordinary hits only, as a pilot target.
- Missed fire flame tongues: **confirmed**, median #712205. Added.
- Missed frost mist and 4-point stars: **confirmed** for a fine speckled haze; star shapes **undecided** at 480p. Added.
- Missed lightning detached sparks and plasma frames: **confirmed.** Added.
- Missed water-dragon head, slash ribbon, ground splash burst: **confirmed** (frames 104 to 149, 128 to 134, 137 to 140). Added to the Aura row.
- Missed dragon jaws 169 to 174 and diagonal launch slash 175 to 177: **confirmed.** Added to the Slash row.
- Missed blood, sky beam, detached head: blood marks and the beam **confirmed** (frames 189, 192 to 203); detached head **undecided**. Noted as not part of our brief.
- Missed pre-white frame 233, glitch frame 230, ribbon path: **confirmed.** Added.
- Missed staged slash beam through the shockwave: **confirmed** (283 to 285, 286 to 287, 288). Added to the row and T6.
- Missed streak-frame shading: **confirmed** (grey rippled ribbons, white streaks; 66% dark). Fixed.
- Missed pass 2 pacing: **confirmed.** Establish about 0.6 s; pass 2 is a separate, smaller capture. Pass 2 streak is frame 559 only, not 18.567 to 18.633 s. Fixed.
- Missed 4 fps sheet offset: **confirmed** by pixel match (tile k = frame 7.5(k-1)+4.5). Added to the sheets list.
- Silhouettes flagged cel-style yet prescribed: **confirmed.** T5 adaptation row and styl-vfx item 5 now ask for soft rim-lit dark figures.
- Unsupported, audio claims: **refuted as unsupported.** Loudness envelopes re-measured from the wavs and match; "no speech" rests on the watcher's spectral check and failed dictation.
- Unsupported, PERF toolbar icons: **refuted.** `zoom_toolbar.jpg` shows green house, red flame, blue picture, grey gear.
- Unsupported, PERF bboxes, blob counts, frame-90 hexes: **refuted.** Bboxes re-measured on 27 frames (luma > 90): fire 71 x 97, frost 91 x 106, lightning 69 x 81 px, so widths reproduce and lightning height is 81 to 97 px depending on the sample; full frames exist for frame 90.
- Unsupported, TIPS area and luma numbers on a mixed base: **confirmed.** Re-measured on the viewport where it matters; luma jumps reproduce (104 to 221, 230 to 34).
- Unsupported, "gone by 9.70 s": **confirmed**; faint wisps to 9.733 s, gone by 9.767 s. Fixed.
- Unsupported, `src/` claims: spot-checked (0 `FlipbookLayout` in `src/`; `ImpactFrame.luau`, `VFX_COST_AUDIT.md`, `MAKE_FLIPBOOK.md` exist). Not re-audited line by line.

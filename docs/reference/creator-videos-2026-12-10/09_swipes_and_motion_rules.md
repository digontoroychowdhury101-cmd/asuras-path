# 09 Swipes and motion rules: creator reference videos, 10 Dec 2026 (second batch)

Watcher: Opus. Owners: `styl-vfx` (weapon trails and every effect), Combat Systems (hit freeze and cue timing), `elevenlabs-sfx` (the sound on each beat), and the boss owners (tail swipes, wing sweeps, weapon arcs). Linked from `docs/reference/creator-videos-2026-12-10/INDEX.md`.
Frames, sheets, bursts and audio: `C:/Users/disha/Downloads/asura-creator-videos/dec10b/09_swipes_and_motion_rules/`.

The creator's notes:
- SW, `v14044g50000db9qjavog65snkuagn60.mov`: "for animation" (a five-step lesson: how to make sword swipes)
- RU, `v14044g50000db92bmnog65m6jmb3ea0.mov`: "for animation" (a lesson titled "VFX = cartoon rules", five rules)

| Video | Probe | What it is |
|---|---|---|
| SW | 34.67 s, 30 fps, 1040 frames, 480x854 portrait, H.264; AAC 44.1 kHz stereo | TikTok by @qutsune. A dark navy grid stage (#0C141F), an orange capsule hero with a white sword and a purple capsule target. Five numbered steps with hand-lettered captions. End card from 30.7 s |
| RU | 51.34 s, 30 fps, 1540 frames, 480x854 portrait, H.264; AAC 44.1 kHz stereo | TikTok by the same author, same stage. The hero throws an amber fireball at the target. Split screen "RULES OFF" against "RULES ON!", then five numbered rules, each taught on a bouncing ball first and then on the fireball. End card from 47.2 s |

**Read this first.**
- These are tutorials, not showreels. Both state their lesson in burned-in captions, read exactly below.
- **Transcript.** video-analyzer `get_transcript` failed on both files ("No speech-to-text backend available"). Neither shows a speaker. I cannot hear. agy heard a narrator in both (it quotes RU calling the floating figures "the damage numbers" near 42 s); no transcript exists, so nothing here rests on the speech.
- **What we keep:** the swipe build (tip path, filled arc, start fade, streak texture under a moving mask) and the motion and timing rules (anticipation, follow-through, a hold on the hit, arcs). **What we do not keep:** the cel look, squash on bodies, and the author's shapes, colours or names.
- Earlier notes this extends without repeating: the crescent wipe and impact frame (06 section 2, T3 and T5), the one-frame crescent (05 section 2 beat 1), the five-layer spin ring and hit-spark family (07 sections 2b and 2c), and the frame-timed SFX method (04 section 2a).

## 1. What each video shows

### SW, "HOW TO: MAKE SWORD SWIPES!" (30 fps)

Captions are hand-lettered capitals in pale blue (#A8D0F0 range) with yellow for the call to action. A row of five numbered dots at the bottom marks the current step.

| Time (s) | Frames | Caption, exact | What happens |
|---|---|---|---|
| 0.00 to 3.30 | 0 to 99 | "HOW TO: MAKE SWORD SWIPES!" / "IF YOU WANT A SWIPE LIKE THIS," / "DO THESE 5 STEPS!" | Three finished swipes at full speed. Swing 1 rises low-left to high-right (f10 to f29). Swing 2 is a flat back-swing and rising cut (f38 to f55). Swing 3 is an overhead cut from behind (f61 to f79). Each hit turns the target white |
| 3.45 to 6.70 | 104 to 201 | "1 TRACE THE TIP!" / "FOLLOW THE BLADE... THROUGH THE WHOLE SWING!" | The sword swings slowly. A thin yellow curve with dots grows behind the tip and stays. About 9 dots, evenly spaced, from the low-left start to the high end behind the target |
| 6.75 to 10.10 | 202 to 303 | "2 MAKE AN ARC!" / "AROUND THE TIP... ALMOST DOWN TO THE HILT!" | A second, white arc is drawn inside the yellow tip path, near the hilt. A small blue ring marks the hilt. The two arcs bound a band |
| 10.25 to 15.10 | 308 to 453 | "3 MAKE IT A MESH!" / "FILL THE ARC... THE TEXTURE GOES ON IT!" | The band fills with a blue-and-white UV checker, sector by sector (f345 to f352). A faint yellow label reads "240" plus a short illegible word, most likely "TRIS" (crop `crop_angle_strip.jpg`, f362 to f382). The checker mesh then plays at speed with three swings (13.5 to 15.0 s) |
| 15.25 to 21.25 | 458 to 638 | "4 FADE THE TAIL!" / "ALPHA 0 AT THE START... BLEND IT IN!" | The mesh turns solid white with a soft grey falloff. A yellow ring travels from the start end of the arc toward the leading end (16.0 to 17.0 s), marking the gradient. At speed (19.25 to 21.0 s) the white sweep is faint where it began and solid at the blade |
| 21.50 to 28.25 | 645 to 848 | "5 SLASH X MASK!" / "TILE A SLASH TEXTURE..." / "PAN A MASK ALONG IT!" | The arc shows a tiled streak texture in blue on dark (21.5 to 24.6 s). Two thumbnails appear: "SLASH TEXTURE" (grey horizontal streaks, about 4:1) "x" "MASK" (black on the left to white on the right, feathered, with a yellow arrow pointing up-right). The texture times the mask then sweeps along the arc as a bright head with a fading tail (f743 to f757, a slowed demo). Three swings at full speed follow (25.75 to 28.2 s) |
| 28.50 to 30.70 | 855 to 921 | "SEND THIS TO YOUR FRIENDS!" | Idle hero, a paper-plane icon |
| 30.75 to 34.67 | 922 to 1039 | (TikTok end card, "@qutsune") | Not content |

**The finished swipe, frame by frame** (SW burst `_burst_final`, the overhead cut at 26.3 to 27.4 s; swings 1 and 3 in `_burst_hook1` and `_burst_hook3` agree within a frame):

| Frames | Count | Beat |
|---|---|---|
| f794 to f800 | 7 | Wind-up. The blade swings back behind the hero. The capsule leans back |
| f801 to f802 | 2 | A star glint on the blade tip at the top of the wind-up (swing 3 shows the same glint at f69) |
| f803 | 1 | Strike. The blade is vertical overhead with a short smear; the arc starts here |
| f804 | 1 | Contact. The arc is full, from far behind to the target. The target is still purple on this frame; it turns white on f805 |
| f804 to f807 | 4 | Near-hold. The blade stays at the target (it dips slightly on f807); the arc stays full and bright; the target is white f805 to f808 (4 frames) |
| f808 to f811 | 4 | Follow-through. The blade carries on down past the target. The arc shrinks from its start end and is gone at f812 |
| f809 to f813 | 5 | Target recoil. The capsule tips back and returns; it is purple again from f809 |
| f812 to f821 | 10 | Recovery to the rest pose |

The arc lives 9 frames (f803 to f811, 0.30 s). The whole attack, wind-up to rest, is 28 frames (0.93 s). Swing 1 measures the same: wind-up f10 to f17 (8), strike f18 to f19 (2), white target f20 to f22 (3), arc f18 to f26 (9), gone at f27.

Colours sampled: arc core #FEFEFE (top 0.5% of pixels, f72 and f806), arc glow #F4FBFD to #F6FCFE, saturated blue edge #87ABD0 (3247 pixels in f806), stage #0C141F. Small white flecks ride the arc edge.

### RU, "VFX = CARTOON RULES!" (30 fps)

| Time (s) | Frames | Caption, exact | What happens |
|---|---|---|---|
| 0.00 to 4.40 | 0 to 132 | "VFX = CARTOON RULES!" / "RULES OFF" (red) above a wavy line / "RULES ON!" (yellow) below | Split screen, the same throw twice. Off: a small flick at the hand (f14 to f16), then a round dot leaves at constant speed in a straight line (f16 to f23, 8 frames); the target is white for 1 frame (f24), then keeps a pale tint and a thin gold rim through f29, and a number "35" appears where it hit. On: a swirling charge, a stretched comet, a long white contact with a hold, sparks thrown on through |
| 4.50 to 8.70 | 135 to 261 | "MORE PARTICLES?" / "MORE GLOW?" then both struck through in red | The off throw again with more sparkle. The strike-through says more particles and glow is not the fix |
| 9.00 to 11.25 | 270 to 338 | "DISNEY'S 1930s RULES!" | A bouncing ball: stretched on the fall, squashed flat on the floor |
| 11.50 to 17.00 | 345 to 510 | "1 ANTICIPATION!" / ball: "WIND UP..." "GO!" / "THE HERO LEANS BACK..." "...THEN THROWS!" with labels "LEANS BACK..." "THROW!" | The ball squashes and draws back before it launches. Then the hero capsule tips back while a charge swirls at its hand, then throws |
| 17.00 to 23.00 | 510 to 690 | "2 SQUASH & STRETCH!" / ball: "STRETCH" "SQUASH!" / "THE FIREBALL STRETCHES..." "THE ENEMY SQUASHES!" | The ball again. Then the fireball, labelled "STRETCH!", is a long ellipse with speed lines; on contact the enemy capsule goes round and short, labelled "SQUASH!", and holds that shape (21.0 to 22.0 s) |
| 23.25 to 31.75 | 698 to 952 | ball: "BUT HERE'S THE BETTER WAY..." "IT STOPS..." "THE TAIL KEEPS GOING!" / "3 FOLLOW-THROUGH!" / "THE BODY SETTLES, THE TRAIL LAGS..." "AND THE BURST FLIES ON!" with labels "SETTLES" "LAGS!" "FLIES ON!" | A ball with a tail hits a wall: the ball stops, the tail whips past it. Then the hero settles after the throw while the trail lags behind the fireball; on contact the sparks keep travelling past the target with three arrows |
| 32.00 to 37.60 | 960 to 1128 | ball: "NONE OF THIS LANDS UNLESS..." "HOLD..." "4 FRAMES!" / "4 TIMING!" / "FREEZE THE GAME..." "FOR A FEW FRAMES ON THE HIT!" / "HOLD IT!" | The squashed ball holds while a counter of four squares fills. Then the fireball hit is shown slowed, with the same four-square counter over the white enemy and the label "HOLD IT!" |
| 37.75 to 43.30 | 1132 to 1299 | ball: "AND HERE'S THE BEST PART:" "NOT STRAIGHT..." "AN ARC!" / "5 ARCS!" / "NOTHING FLIES STRAIGHT..." "NOT THE SPARKS, NOT THE NUMBERS!" | A dotted straight line is crossed out; the ball travels on an arc. Then the damage number "31" follows a dotted curve up and over, and the sparks fall in curves |
| 43.50 to 45.25 | 1305 to 1358 | "NINETY YEARS OLD..." "STILL WORKS!" | The full rules-on throw twice |
| 45.25 to 47.00 | 1358 to 1410 | "SEND THIS TO YOUR FRIENDS!" | Two more throws |
| 47.25 to 51.34 | 1418 to 1539 | (TikTok end card) | Not content |

**The rules-on throw at real speed** (RU burst `_burst_cast_real`, f1338 to f1369):

| Frames | Count | Beat |
|---|---|---|
| f1338 to f1344 | 7 (charge began earlier) | Charge: a swirling amber orb at the hand, brightening |
| f1345 | 1 | Release: the orb pops off the hand |
| f1346 to f1347 | 2 | The hero capsule tips back (recoil); the projectile is already stretched |
| f1348 to f1356 | 9 | Travel: a comet with a white core and a tapered amber tail (#DA9556 mean, 2806 amber pixels in f1352), on a slight rise |
| f1357 to f1361 | 5 | **Hold.** Contact on f1357: the enemy turns white-lavender and wide and stays in place, white, through f1361; the number "33" pops large and white over it. Only f1357 to f1358 are truly still (whole-frame mean difference 0.57, against 1.5 to 3.5 on the frames around). On f1359 the contact glow swells and the first spark streak shows on the far side |
| f1359 to f1361 | 3 | The burst: sparks shoot out the far side of the enemy, along the travel line, while the enemy is still white. They come out of the last frames of the hold, not after it |
| f1360 to f1362 | 3 | The number shrinks (from f1360) and turns amber (f1362) |
| f1362 to f1364 | 3 | The enemy returns to purple. Its warm gold rim was there before the hit too (f1338), so the rim is the target's look, not a hit effect |
| f1364 to f1369+ | 6+ | Sparks drift and fall; the next charge starts at f1365 |

The rules-off throw has none of this: no charge, no lean, a round dot, 8 frames of constant speed on a straight line, a 1-frame white flash, no hold, no burst, the number appears in place.

### Sound (both videos)

I cannot hear; this is what can be measured from the .wav files (mono 16 kHz copies next to the sheets).
- SW: integrated loudness -22.3 LUFS, loudness range 9.0 LU. RU: -24.0 LUFS, 11.2 LU. Both carry a continuous bed (0.5 s windows mostly -23 to -31 dBFS), most likely music, with many onsets that do not line up with the hits.
- SW swing 2 (contact 1.50 s): the level rises 16 dB (from -34 to -18 dBFS) starting about 100 ms before contact, holds about 0.2 s, then decays over about 0.3 s. That shape fits a whoosh that peaks into the hit. The other hits sit inside the bed and show no clear onset.
- RU hit at 45.23 s: no clear onset; the level dips 7 to 9 dB during the four-frame hold and the 0.2 s after it. That could be a deliberate drop under the freeze, or the music. Unconfirmed.
- No sound here can be separated from its bed. Every beat we build gets its own ElevenLabs SFX (rule 15).

## 2. The technique, broken down

### 2a. The swipe, five steps

The swipe is not a particle effect. It is one curved surface swept out by the blade, coloured by a texture, faded by a gradient, and revealed by a moving mask.

1. **Trace the tip.** Record the blade tip's position every frame of the swing, from the first frame of the strike to the last frame of the active cut. The video keeps about 9 points for a swing of roughly 220 to 240 degrees. The path is the outer edge of the swipe.
2. **Make an arc.** Add a second path inside the first, "almost down to the hilt". It runs along the blade at a fixed fraction of its length. Measured by eye on f352, the inner edge sits at about 0.25 to 0.35 of the tip's radius from the pivot. The two paths bound a band; the blade's inner third is left bare so the arc reads as cut by the edge, not as a disc.
3. **Make it a mesh.** Join the two paths into a strip of quads, one quad per pair of samples (8 quads for 9 points). Give it UVs: U runs along the swing (0 at the start, 1 at the blade), V across the band (0 inner, 1 tip). The checker shows U and V are even, with no pinching at the inner edge.
4. **Fade the tail.** Set alpha by U: 0 at the start of the swing, rising to full at the blade. The video shows a smooth ramp over most of the length, solid only in the last third. Blend additively ("BLEND IT IN"), so overlaps brighten and the dark stage shows through the faint part.
5. **Slash x mask.** Multiply two textures. The slash texture is greyscale horizontal streaks (about 4:1, tiled along U, so the streaks follow the arc). The mask is a horizontal ramp, black to white with a feathered, streaky front. Pan the mask along U over the swing's life. Where the mask is white the streaks show; the white front becomes the bright head that rides with the blade, and the black end eats the tail. Colour comes last: white core where both are bright, the theme colour (#87ABD0 blue in the video) where they are mid.

**Timing at 30 fps** (section 1 table): 7 to 8 frames of wind-up with a 2-frame tip glint at its top, 1 to 2 frames of strike, contact, a 4-frame hold with the arc full, 4 frames of follow-through while the mask eats the arc from its start end, arc gone 9 frames after it appeared, target white for 3 to 4 frames, recoil over 5.

### 2b. The five rules, with the example each one shows

| Rule | Caption | Example shown | What it means for an effect |
|---|---|---|---|
| 1 Anticipation | "THE HERO LEANS BACK... ...THEN THROWS!" | Ball squashes and draws back before launch; hero tips back while the charge swirls for 7+ frames | Every release has a readable build: a charge, a draw-back, a glint. The bigger the hit, the longer the build |
| 2 Squash and stretch | "THE FIREBALL STRETCHES... THE ENEMY SQUASHES!" | Fireball an ellipse with speed lines in flight; enemy capsule goes round and short on contact | Fast things stretch along their velocity; impacts compress. Applied to the projectile and, in the video, to the enemy body |
| 3 Follow-through | "THE BODY SETTLES, THE TRAIL LAGS..." "AND THE BURST FLIES ON!" | Ball stops, tail whips past; hero settles while the trail lags; sparks continue past the target along the travel line | Parts of an effect stop at different times. Trails lag their source. Impact debris keeps the incoming momentum |
| 4 Timing | "FREEZE THE GAME... FOR A FEW FRAMES ON THE HIT!" "HOLD..." "4 FRAMES!" | Four-square counter on the caption. At real speed (f1357 to f1361) the enemy holds white and in place for 5 frames; only 2 are fully still | The caption's rule is 4 frames at 30 fps, 133 ms. The burst starts in the last frames of the hold and carries on after it |
| 5 Arcs | "NOTHING FLIES STRAIGHT..." "NOT THE SPARKS, NOT THE NUMBERS!" | Damage number "31" travels on a dotted curve up and over; sparks fall in curves | Projectiles, sparks and floating numbers follow curves (gravity, a lateral bias), never straight lines |

The preface makes one more point: "MORE PARTICLES? MORE GLOW?" is struck through. The rules-on version uses about the same number of elements as rules-off. The difference is timing and shape, not quantity.

## 3. How it adapts to our game

### 3a. What we have today

- `src/client/Controllers/WeaponTrails.luau` already does step 1. It places the tip point of every baked sample in world space (`grow`, lines 76 to 89; samples from `Trajectories.segment`, line 178, which returns both hilt and tip). It draws the tip path only: one camera-facing Beam per pair of samples (`beam`, lines 32 to 45), width 0.3 (line 166), transparency 0.1 to 0.35 along each segment, LightEmission 0.6, and each segment shrinks to width 0 over `FADE` 0.15 s (line 23). It runs at a 30 Hz tick (line 281). There is no fill, no texture, no start fade along the whole arc, and no mask. It stops growing in hitstop because it grows on the clip's clock (header, lines 4 to 5): keep that. But each segment's shrink is a `TweenService` tween over `FADE` (line 44), which runs on real time and so keeps fading through a hit freeze; the new surface must not reuse that tween. The header (line 8) makes the trail a tier-1 gameplay cue that must read in grayscale and with reduced effects: the tip line stays that cue, and the surface below is the cosmetic layer over it. `Jian_Heavy` has its own authored unlit brass trace (`STYLES`, line 30). Two tests pin this file's beams: `tools/test_jian_heavy_presentation.luau` T-01 (Jian_Heavy: every beam on the carrier is the brass style, count = samples - 1) and T-02 (Jian_L1: every beam has LightEmission 0.6 and width 0.3).
- `src/client/Controllers/SkinWeaponFx.luau` lines 40 to 55 already fill from hilt to tip with a Roblox Trail (Lifetime 0.2, transparency 0.05 to 1, WidthScale 1 to 0.2, LightEmission 0.9) on boss-skin blades. No texture, no mask, and Trail segments age in real time, so they fade during a hit freeze.
- Hit freeze exists: `CombatFeedback.luau` lines 9 to 17 (`HITSTOP`: Hit 0.04 s, Armored 0.04, CounterHit 0.07, DeflectSpark 0.05, GuardBreak 0.06, StanceBreak 0.07, Deathblow 0.08), applied to attacker and target through `PlaybackScale` (lines 79 to 93). `GameFeelController.luau` line 111 adds 0.04 s on the attacker for authored swings. 0.04 s is 1.2 frames at 30 fps and 2.4 at 60: under a third of the video's hold.
- Damage numbers: `CombatCallouts.luau` `popup`, lines 59 to 77, rise straight up 2.2 studs over `POPUP_TIME` and fade. Rule 5 says they should arc.
- Skarn's WingSweep impact in the committed `WyrmEffects.luau` (HEAD, `strike` near line 144) is an `outline` of Edge parts fading 0.24 to 1, the flat-primitive look the creator rejected on 10 Dec. The working tree already replaces it (uncommitted, about 560 changed lines, another session's): `strike` (line 368) now draws a footprint of textured Beam strips with `FaceCamera = false`, and `front()` (line 154) already drives a moving brightest-front Transparency NumberSequence on a Beam. Reuse both here.

### 3b. The Roblox build of the swipe

One new helper inside `WeaponTrails.luau` (no new module), drawn on the same samples and the same clip clock.

- **Points.** For sample i, tip `T_i` and hilt `H_i` come from `Trajectories.segment`. Inner point `I_i = H_i + (T_i - H_i) * 0.3` (step 2). A baked blade has `#data.Samples` samples (`SAMPLES + 1 = 9` when there is no record, line 113), so one quad per pair: 8 quads for 9 samples. Use the real count, not a fixed 8.
- **Surface (step 3).** One Beam per pair of samples with `FaceCamera = false`, `Attachment0` at the midpoint of `I_i` and `T_i`, `Attachment1` at the midpoint of `I_(i+1)` and `T_(i+1)`, `Width0 = |T_i - I_i|`, `Width1 = |T_(i+1) - I_(i+1)|`, each attachment turned so the beam's width runs along the blade. Which attachment axis sets a non-camera-facing Beam's width: the working-tree `WyrmEffects.luau` (lines 124 to 125, uncommitted) records it as Studio-checked: the attachment's X runs along the beam and its Y across it, where the width lies with FaceCamera off. Confirm once in a scratch place before relying on it; if it cannot be made to lie along the blade, fall back to a Trail on an invisible anchored carrier moved through the same samples each frame, with `Attachment0` at the inner point and `Attachment1` at the tip. The Trail fallback fades in real time during a hit freeze, so it loses the hold; the Beam route keeps it.
- **Two layers per quad.** A glow layer over the full band in the weapon's theme colour (`COLORS`, lines 19 to 21; Transparency about 0.45, LightEmission 1, LightInfluence 0) and a core layer on the outer 35% of the band only (tip side) in near white (LightEmission 1). Parent the surface Beams to their own carrier (or tag them and update T-01 and T-02), or the two Jian tests above fail. Two layers times 8 quads is 16 Beams per swing; `Assets.Limits.TrailActors = 24` (`src/shared/PresentationAssets.luau` line 128) caps actors, so at most 384 Beams in a full crowd. Pool the Beams per ribbon and reuse them; do not create them per segment per frame.
- **Texture (step 5).** Our own streak texture: greyscale horizontal streaks, 512x128, made procedurally (Pillow or Blender noise stretched along one axis), soft-edged, no hard bands. `TextureMode = Wrap`, `TextureLength` = arc length / 2, so two repeats run along the swing. A slow `TextureSpeed` (about 1 to 2) makes the streaks flow toward the blade. The exact TextureSpeed units are **to verify**.
- **Start fade and moving mask (steps 4 and 5).** Script the mask; do not paint it. Each quad k spans U from `u0 = (k-1)/8` to `u1 = k/8`. Each tick, with head position `h` (the clip's progress through the active window, 0 to 1, frozen in hitstop), set each Beam's `Transparency` NumberSequence from its two end alphas: `alpha(u) = smoothstep(h - 0.55, h, u)` for u up to h, and 1 ahead of the head. That gives alpha 0 at the start of the swing (step 4) and a bright front that rides with the blade (step 5). After the active window ends, keep h at 1 and move the tail edge forward: `alpha(u) = smoothstep(t, t + 0.4, u)` with t running 0 to 1 over 4 frames at 30 fps (0.133 s), which is the video's follow-through eat. A NumberSequence on a Beam maps along its length (**to verify** that it is evaluated per Beam, not per chain; it is per Beam in the API as I know it).
- **Glint (anticipation).** One small soft star (a ParticleEmitter with `:Emit(1)`, pooled, as 07 and 06 already require) at the blade tip for 2 frames at 30 fps, landing 1 to 2 frames before the arc starts. Only on heavies and arts; light swings skip it so the glint stays a heavy-attack read.
- **Timing, at 60 fps** (double the 30 fps counts): arc appears on the strike frame, reaches the blade at contact, holds full and bright through the hit freeze, eats from its start end over 8 frames after the freeze, gone 18 frames after it appeared for a light swing. A heavy keeps the same shape with a longer active window.
- **Keep from the video:** the build order, the inner edge at about 0.3, alpha 0 at the start, a streak texture under a moving mask, a white core on the outer edge, the 4-frame hold with the arc full, the tail eaten after the hold.
- **Change:** our colours (weapon `COLORS`, jade for player Qi, crimson for Asura, ember-bronze for Titan, never verdigris on bronze), our own streak texture, soft volumetric edges with no hard rim, and our trajectory data instead of a hand-drawn arc.

### 3c. The motion rules, applied and not applied

| Rule | Apply to | Must NOT apply to | Where |
|---|---|---|---|
| 1 Anticipation | Charge glows, tip glints, gather and implode beats before blasts (04 item 7, 06 item 2 already ask for these); character wind-ups through authored clips (joint rotations, hips lean) | Never add a wind-up by moving or scaling a limb joint. Never lengthen a player's wind-up in a way that changes the server's timing: the build is cosmetic over the existing clip | `CombatVfx.luau`, `SkillFx.luau`, boss effect modules; clips under `assets/animations/` |
| 2 Squash and stretch | Effects only: projectile cards and cores stretched along velocity (a comet, 1.5 to 3 times longer than wide at peak speed), impact flashes that compress then expand, shockwave rings | **Never on a character body or limb.** The video squashes the enemy capsule; we show the hit with a flash, a recoil rotation of the hips or root, and the hit freeze instead | `SpellVfx.luau`, `CombatVfx.luau`, `SkillFx.luau` projectile and impact parts |
| 3 Follow-through | Trails that lag their source (WeaponTrails eat after the hold), burst sparks emitted along the incoming direction, not radially, cloth and hair lag through the existing clips | Never let a body part trail its socket. Follow-through on a body is rotation overshoot and settle through the joint chain | `WeaponTrails.luau`, `CombatVfx.luau` thrust sparks (GameFeelController line 104 already passes the attack direction) |
| 4 Timing | The hit freeze, longer for heavier hits. The burst starts late in the freeze and carries past its end; the number shrinks as it ends | The server timeline. The freeze is client-side presentation through `PlaybackScale` only; it must not move hitboxes, i-frames or the next input window | `CombatFeedback.luau` lines 9 to 17, `GameFeelController.luau` line 111 |
| 5 Arcs | Sparks (gravity on), projectile paths with a small rise or curve where the move allows, damage numbers on a short ballistic arc | Projectiles whose straight path is the gameplay read (a telegraphed lance, a beam) stay straight; only their sparks arc | `CombatCallouts.luau` lines 59 to 77, spark emitters |

## 4. Ordered work lists

Every acceptance check is proved by a recorded Play capture at 60 fps (or 30 fps where noted), a frame-stepped burst sheet beside the sheets named, or a test. Every effect ships with its SFX.

### styl-vfx

1. **Swipe surface in WeaponTrails.** Add the filled two-layer Beam strip (section 3b) beside the existing tip line, on the same samples and clip clock. Keep `Jian_Heavy` (a thrust with its own authored unlit brass trace) as it is; the surface is for slashing swings. Keep T-01 and T-02 in `tools/test_jian_heavy_presentation.luau` passing (separate carrier) and add one check that the surface's Transparency is driven from the clip clock, not a tween. Accept: in a frame-stepped capture of Jian light slashes and one slashing heavy of another weapon, the arc fills from about 0.3 of the blade to the tip on every frame it shows; it is invisible on the first sample and solid at the blade; it stays full and does not fade during the hit freeze; it is gone 18 frames (60 fps) after it appeared on a light swing; no edge is hard at 2x zoom. Compare beside `v14044g50000db9qjavog65snkuagn60_burst_final_01.jpg` and `_02.jpg`.
2. **Confirm the Beam width axis first** (a Studio scratch place, not the Development place). The working-tree `WyrmEffects.luau` comment (lines 124 to 125) already says the attachment's Y sets the width with FaceCamera off; this is a one-render confirmation, not a research spike. Accept: a render shows one non-camera-facing Beam whose width lies along the attachment's Y; record the result in this notes file. If it fails, switch item 1 to the Trail fallback and say so.
3. **Streak texture and moving mask.** Author the 512x128 streak texture procedurally and drive per-Beam transparency from the head (section 3b). Accept: in a burst of a slowed swing (playback scale 0.25 in a test place), a bright front stays within one sample of the blade on every frame, streaks run along the arc, and the tail is eaten from its start end over 8 frames at 60 fps after the freeze, as in `_burst_maskpanB_01.jpg` f743 to f757.
4. **Tip glint on heavies and arts.** Accept: the glint shows for 3 to 4 frames at 60 fps, ending 2 to 4 frames before the arc starts, pooled with `:Emit()`, never on light swings.
5. **Re-theme by weapon.** Accept: one capture per weapon in `COLORS` shows the white core on the tip side and the theme colour on the band; no green on bronze weapons.
6. **Apply squash and stretch to effects only.** Projectile cores stretch along velocity and impact flashes compress then expand (`SpellVfx.luau`, `CombatVfx.luau`). Accept: a test asserts no code path writes `Size` or `Scale` on a character model or a Motor6D or AnimationConstraint; a capture shows a comet 1.5 to 3 times longer than wide at peak speed.
7. **Burst along the incoming direction.** Impact sparks emit in a cone along the hit direction (follow-through), not radially, with gravity so they fall in curves. Accept: in a burst sheet, more than half the sparks on the frame after the freeze are on the far side of the target from the attacker, and they curve down within 0.4 s.
8. **SkinWeaponFx trail.** Give the skin trail the same start fade and streak texture, and move its inner attachment from the hilt to 0.3 of the blade. Accept: side by side with item 1 on a boss-skin blade, both read as one family.

### Combat Systems

1. **Retune the hit freeze.** Today Hit is 0.04 s. The video holds 4 frames at 30 fps (133 ms) on a big fireball and about 4 frames on the overhead sword cut. Proposal, to tune on our captures: Hit 0.067 s (4 frames at 60 fps), Armored 0.05, DeflectSpark 0.07, CounterHit 0.10, GuardBreak and StanceBreak 0.11, Deathblow 0.133; `GameFeelController.luau` line 111 to read the same table, not a fixed 0.04. Accept: a 60 fps capture of each kind shows attacker and target frozen for the listed frame count (plus or minus 1); a test reads `HITSTOP` and checks each value against the table. Two existing tests pin today's 0.04 s and must be updated in the same change: `tools/test_jian_heavy_presentation.luau` G-06 ("one 40 ms stop", line 746) and the `Feedback.HitStop(..., 0.04, ...)` cases in `tools/test_stage3_motion.luau` (T-HS-06, lines 773 to 785). The server combat suites (`tools/test_omni_combat.luau`, `tools/test_stage2_timing.luau`) still pass, showing no hitbox or input window moved; which of them pins the server window is to confirm.
2. **Cue order around the freeze.** On contact: target flash and number pop at once; trail held full. The burst sparks start in the last part of the freeze (the reference shows the first spark on the third frame of its five-frame white hold, f1359) and carry on after it; the number's shrink starts at the end of the freeze; the target's recoil comes after it. Accept: in a frame-stepped 60 fps capture, the first burst spark appears no earlier than halfway through the freeze and no later than the first frame after it, and the number is at its largest during the freeze.
3. **Damage numbers on an arc.** In `CombatCallouts.luau` `popup` (lines 59 to 77), replace the straight 2.2-stud rise with a short arc: up and to one side, then falling, over the same `POPUP_TIME`; the number pops large during the freeze and settles smaller. Accept: a capture shows the number's path is visibly curved (its peak at least 0.5 studs off the straight line from start to end) and it never overlaps the target's head at the peak. `CombatCallouts.luau` may belong to the HUD session; confirm the owner before editing.
4. **Charge before release on spells.** The cast windows that already exist get a visible charge beat of at least 7 frames at 30 fps (14 at 60) before release; no server timing changes. Accept: every spell capture shows a charge on the caster for 14 or more frames before the projectile leaves.

### elevenlabs-sfx

1. **Swipe whoosh that peaks into contact.** One whoosh per swing class (light, heavy, art), rising from about 100 ms before contact, peaking at contact, decaying over about 300 ms (the SW swing-2 envelope). Accept: in a capture's audio, the whoosh's loudest 20 ms window lies within 1 frame of the contact frame.
2. **A hit layer that respects the freeze.** A short transient on contact, then a tail that starts when the freeze ends (the burst). Accept: two onsets in the capture, one at contact and one within 1 frame of the freeze's end.
3. **Tip glint sound** for heavies and arts: a short high ting landing with the glint. Accept: onset within 1 frame of the glint's first frame.
4. **Charge loop for spells** that builds through the charge beat and cuts on release. Accept: level rises at least 6 dB across the charge and drops within 2 frames of release.

### Boss owners

1. **Skarn (Wyrm) WingSweep and AzureTail.** The committed `outline` Edge parts (HEAD `WyrmEffects.luau` near line 144) are already being replaced in the working tree by a Beam-strip footprint (`strike`, line 368, uncommitted). Coordinate with that session: add the swipe surface (item 1 above), traced along the wing or tail tip, in white-hot with iron-grey streaks (Q-W, never blue), the inner edge at about 0.3 of the wing span. Accept: a capture shows the arc fading in from its start and holding full through the boss's freeze; no flat Neon part remains in the sweep.
2. **Titan (Cairn) and Baize tail swipes, and every boss weapon arc** (Zhao and Shen guandao): the same surface, themed (ember-bronze for Titan with no green; crimson for Asura phase 2). Accept: one capture per move, rubric section 5 passes.
3. **Wind-up glint or charge on boss telegraphs** follows rule 1 and the existing telegraph rules: the glint lands on the telegraph's last beat and never shortens the telegraph. Accept: in a capture the glint ends no later than the telegraph's end frame.

## 5. Review rubric for agy-worker and codex-worker

Compare our capture beside `v14044g50000db9qjavog65snkuagn60_burst_final_01.jpg` to `_03.jpg` (swipe), `_burst_maskpanB_01.jpg` (mask pan) and `v14044g50000db92bmnog65m6jmb3ea0_burst_cast_real_01.jpg` and `_02.jpg` (throw).

1. Does the arc fill a band from about 0.3 of the blade to the tip, not a thin line? Measure the inner edge's distance from the pivot as a fraction of the tip's on the contact frame.
2. Is the arc's alpha 0 at the start of the swing and full at the blade? Sample brightness at U = 0.1, 0.5 and 0.9 on the contact frame; it must rise.
3. Does a bright front stay at the blade on every frame of the cut, within one sample? Mark the brightest point per frame against the blade tip.
4. Does the arc stay full through the hit freeze and only then shrink from its start end? Count the frames it holds, then the frames it takes to vanish (target 8 at 60 fps).
5. Is the hit freeze the listed length for the hit kind (Hit 4 frames at 60 fps, Deathblow 8)? Count frames where attacker and target do not move.
6. Do the burst sparks start in the second half of the freeze or on the first frame after it, mostly on the far side of the target, and fall in curves? Count sparks per side on the first frame after the freeze.
7. Does the damage number pop largest during the freeze and travel on a visible curve? Trace its centre over its life.
8. Is squash and stretch only on effects? Check every frame: no character or limb changes length or shape.
9. Is there a build before release (a glint for heavies, a charge of at least 14 frames at 60 fps for spells)? Count frames from the build's start to release.
10. Is it soft, with no cel bands, ink outline or hard rim at 2x zoom, and does it ship with its sound landing within 1 frame of each beat? Inspect, then read the audio onsets.

## 6. Conflicts with the standing rules, and what is unverified

**Conflicts (named, not resolved here):**
- **Squash on a body.** RU rule 2 squashes the enemy capsule ("THE ENEMY SQUASHES!", 20.5 to 23.0 s). Our animation rules forbid scaling or stretching any body or limb. The standing reading holds: squash and stretch on effects only. The video and our reading pull apart here.
- **"Cartoon" as a look.** RU's title is "VFX = CARTOON RULES!" and it cites "DISNEY'S 1930s RULES!". It teaches motion, not a cel look, and its effects are soft glows with no bands or outlines. We take the motion rules and keep the cel ban. The repo still has cartoon-leaning modules (`MangaFx.luau` header: a comic "BOOM." bubble; `InkFrames.luau`, `NovaInk.luau`); this lesson must not be read as licence to grow them.
- **The hold length.** RU's 4-frame hold is 133 ms. Our freezes are 40 to 80 ms (`CombatFeedback.luau` lines 9 to 17). Raising them is Combat Systems' call; a long hold on every light hit can make combos feel sticky and adds catch-up time that `PlaybackScale` repays afterwards. The proposal keeps the long hold for heavies.
- **Hard white flashes.** The target turns fully white for 3 to 4 frames in both videos. Our flash rules (06 section 6; `EffectsPreference` LuminanceCap 0.05, MinRamp 0.35 s) limit flashes. A target-local white tint on a small part of the screen is likely within the budget, but it must be checked against `test_photosensitivity`, and Reduced Flashes must soften it.
- **Rim glow on the enemy.** RU's target has a thin warm gold rim on every frame, before and after the hit (f1338, f1363). It is the target's look, not a hit effect, and a thin hard rim would break the no-outline rule. Do not copy it; any hit glow stays soft and wide.
- **Verdigris (seen in passing, outside this group).** `SkinWeaponFx.luau` lines 18 to 20 comment the HollowBellWarden smoke as "grave-verdigris" (#22342C). If that warden is a bronze bell, the bronze rule (no green) may apply. Flagged for its owner, not changed.

**Unverified:**
- The "240" label word in SW step 3 (likely "TRIS", possibly an angle note). Crop: `crop_angle_strip.jpg`.
- The inner-edge fraction (0.25 to 0.35) and the swing angle (about 220 to 240 degrees) are by eye, not measured in 3D.
- Roblox facts, all **to verify** in a prototype: the Beam width axis (Studio-checked per the uncommitted WyrmEffects comment, still to confirm here); whether a non-camera-facing Beam draws from both sides (agy's "DoubleSided" concern; Beams have no such property as far as known, to verify); Beam `TextureSpeed` units; that a Beam's Transparency NumberSequence maps per Beam along its length; that a Trail on an anchored part moved by CFrame emits smoothly each frame.
- Speech: no transcript backend; I cannot hear, so a voice under the music is not ruled out. The SW 16 dB rise before contact is one measured swing; the RU dip under the freeze may be music.
- Sheets were viewed in full; the end cards (SW sheet 09, RU sheet 13 after 47.2 s) were skimmed as non-content.

## agy second review, 10 Dec

agy-worker reviewed both videos independently (`.claude/tmp/agy-vid2.review.txt`, Videos B and C) before these notes. The critic settled each difference on the burst sheets and full frames; one crop was cut for it: `dec10b/09_swipes_and_motion_rules/critic/ru_hold_crop_f1355-1364.jpg` (2x, every frame of the rules-on hit).

| Point | agy said | Frames show | Result |
|---|---|---|---|
| RU hit hold | A 4-frame freeze, burst after it | Enemy white and in place f1357 to f1361 (5 frames), fully still only f1357 to f1358, first spark on f1359 | Both were loose. Sections 1, 2b, Combat item 2 and rubric item 6 now say the burst starts inside the hold |
| RU rules-off hit | Faint outline or tint, no flash | White for 1 frame (f24), then a pale tint and gold rim to f29 | Both partly right; section 1 now has both |
| SW contact | (not separated) | Target still purple on f804, white f805 to f808 | Section 1 corrected |
| SW "240" label | "240 tris" | "240" plus a blurred word, most likely TRIS | Still not confirmed from frames |
| SW mask arrow | `MASK` with an arrow | A yellow arrow pointing up-right | Agrees |
| Speech | A narrator in both; RU calls the figures "the damage numbers" near 42 s | Cannot be checked | Recorded as "agy heard" |
| Hit freeze length | 2 to 4 frames (33 to 67 ms) on normal hits, 5 to 6 on heavy or parry finishers, at 60 fps; local to attacker, victim and impact effects, never a global freeze | Not a frame question | Close to Combat item 1 (4 frames normal, 8 on a Deathblow). agy's lower range is the better start for light combos; Combat Systems picks |

agy's points taken into the plan:
- A Roblox `Trail` on a 3 to 5 frame swing looks faceted. This supports the Beam surface over the Trail fallback.
- Never invert the gradient: alpha 0 at the swing's start, full at the blade. Already in section 2a step 4 and rubric item 2.
- A narrow ribbon disappears at oblique angles; keep the inner edge near 0.3 of the blade. Already rubric item 1.
- Floating numbers: agy suggests dropping arcade pop-up numbers if the HUD stays restrained. The game already has them (`CombatCallouts.popup`); Combat item 3 only changes their path. Left to the HUD owner.

Not taken: agy's per-vertex alpha and `SurfaceAppearance` UV-offset notes describe engine limits that the Beam route avoids. Its flipbook option (pre-rendered slash sheets) is a fallback for flat cuts only.

## Codex first look, 10 Dec

Codex read both videos from the rough 2 fps sheets only, before these notes existed (CODEX_REVIEW.md, Part 2). It confirms or queries; it does not overrule the frame-by-frame viewing above.

- Agrees on the five swipe steps and their captions, and on the five rules and theirs.
- Differs: it reads the step 3 label as an angle, "240 degrees". The notes and agy read "240" plus a word, most likely TRIS. Still not confirmed from frames; nothing in the build depends on it.
- On the hit hold: Codex confirms from the code that we already have client hit-stop of 40 to 80 ms on confirmed combat events, through `PlaybackScale`, which freezes action layers and leaves locomotion and server time running (`CombatFeedback.luau:9-18,77-102`, `PlaybackScale.luau:3-34`, `tools/test_stage3_motion.luau:804-901`). Lengthening it is a retune of that path. Add no world pause and no second freeze, and never change track speeds from an effect.
- On the swipe build: a single translated Beam texture only approximates the lesson's separate panning mask. Try the textured fade on one authored swing first, on its sampled hilt and tip and its active window, and keep the swept hit path and the fallback for clients without the clip (`WeaponTrails.luau:151-213,235-313`).
- Any damaging projectile's drawn arc must match its server path; only sparks, numbers and other secondary visuals are free to curve.

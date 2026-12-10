# 05 Magic pathway: creator reference video, 10 Dec 2026

Creator's note: "vfx that we need especially for magic based pathway/sequence". The Opus watcher for group 05_magic_pathway watched it on 10 Dec 2026. Owners: `styl-vfx`, Combat Systems (ArcaneQi abilities) and `elevenlabs-sfx`. Linked from `docs/reference/creator-videos-2026-12-10/INDEX.md`.

Source: `C:/Users/disha/Downloads/v15044gf0000daulatnog65usfgknrv0.mov`. Frames, audio and sheets: `C:/Users/disha/Downloads/asura-creator-videos/05_magic_pathway/`.

| Property | Value |
|---|---|
| Duration | 66.31 s (1989 frames) |
| Video | H.264, 480 x 854 portrait, 30 fps. The game picture is a letterboxed band at y 314-540 (480 x 226); the rest is black with captions. |
| Audio | AAC 44.1 kHz stereo, mean -18.4 dB, peak 0.0 dB |
| Origin | TikTok repost of a Roblox creator's VFX showcase, with the poster's watermark. 62.30-66.31 s is the TikTok end card. |

Sheets for agy-worker and codex-worker. Every tile is stamped with its time and source frame number, and shows the game band only, scaled x1.25 (so the captions and the later watermark position are not on the sheets; see the frames in `all/`).
- `v15044gf0000daulatnog65usfgknrv0_sheet_01..17.jpg`: the whole video at 4 fps (265 frames, 16 per sheet, 4 x 4 tiles, 2400 px wide). **Their stamps run 3 to 4 frames early:** each tile actually shows source frame stamp + 3 (sometimes + 4 or + 2), measured by matching 12 `f4/` PNGs against `all/` (for example the tile stamped f15 is f18, f608 is f611, f1462 is f1466). Read exact frames only from the burst sheets or `all/`, whose stamps are correct (burst B's f610 tile is the first fire frame, as in `all/00611.jpg`).
- `..._burstA_take1_sound_01..04.jpg`: every source frame f12-f63, the first take, the one with game sound.
- `..._burstB_midangle_01..04.jpg`: every source frame f600-f663, a full take at middle distance.
- `..._burstC_closeup_01..03.jpg`: every source frame f1452-f1499, a full take in close-up. Best sheet for shapes and colours.
- `..._burstD_ring_01.jpg`: every source frame f1215-f1230, high oblique view (camera roughly 50-60 degrees down, not straight overhead) of the vanish, the wind ring and the gold rings.
- Raw material in `v15044gf0000daulatnog65usfgknrv0/`: `f4/` (4 fps PNGs), `all/` (every frame as JPG, file number = frame + 1) and `audio.wav` (mono 22.05 kHz).

## 1. What the video shows

**It is one ability, recorded about 28 times from different cameras.** It is not a set of spells. A blocky R15 avatar in black and white with a long spear (red bladed head, gold collar) stands on a grey checker baseplate, and casts the same three-beat fire move each time. There is no target, no HUD and no damage number. Takes 1-3 are separated by hard cuts (about f61 and f117, then f172/f173 into the "more angles" part). After that most casts are joined by a continuous camera orbit while the avatar walks and re-aims between casts (for example 16.0-18.0 s), so ffmpeg's scene detection found only the end card (62.3 s).

On-screen text, read exactly:
- Top, 0-5.73 s (to f172): "2 posts in one month" and, below it, "heavily inspired by hu tao".
- Bottom, 0-5.73 s: "sfx not mine, look in caption".
- Bottom, 5.77-62.27 s (f173-f1868): "more angles without sound".
- TikTok watermark with the poster's handle the whole time: inside the game band on the left for takes 1-3 (to 5.73 s), then below the band at bottom right, so it leaves the cropped sheets from 5.77 s. From 62.30 s the TikTok end card with the handle in a search box.

"Hu tao" names a character from another company's game. We take nothing from that character: no name, look, weapon design or move name. The weapon in the clip is also someone else's model. Only the technique and the timing are studied here.

Speech: none. The video-analyzer `get_transcript` call returned "No speech-to-text backend available", so it was not transcribed by machine; by ear and by spectrum (below) there is no voice in the game-sound part.

Audio, measured in 33 ms windows:
- 0-5.73 s: game sound of three takes, the only part with the effect's own audio. It is third-party ("sfx not mine"), so it is a timing reference only and must never be reused or imitated closely.
- 5.77-62.27 s: a steady music bed (about -17 to -20 dB RMS, a dip every 0.5 s, about 120 BPM). No effect audio, so these takes carry nothing for sound.
- 62.30-63.7 s: the TikTok end-card sting.

### Takes (impact frame I = first frame with fire)

| Take | Impact | Camera | Best for |
|---|---|---|---|
| 1 | f18 (0.60 s) | high, far, 3/4 | with sound |
| 2-3 | f75, f132 | low behind / high | with sound |
| 4-14 | 6.2-31.5 s, about every 2.0 s | middle distance, several yaws | overall read, mid burst B at f610 |
| 15-20 | 31.5-42.3 s | high 3/4 oblique (about 45-60 degrees down, never straight overhead) | the crescent and wind ring as shapes, burst D |
| 21-28 | 46.2-60.2 s (impacts f1386 to f1807) | low, close, sky behind | colour and sprite detail, burst C at f1461 |

Cast count, measured: 28 impacts, found as jumps in the band's warmth (mean red minus blue) at f18, 75, 132, 189, 251, 317, 381, 446, 546, 610, 663, 720, 781, 839, 946, 1005, 1055, 1142, 1204, 1268, 1386, 1461, 1520, 1568, 1626, 1699, 1755, 1807. In every one the lance relights the floor 18 or 19 frames after the impact. Gaps longer than 2 s are walking and re-aiming, not missing casts.

The "?"-shaped fire hook seen at 6.25, 8.5, 10.5 and 12.75 s is the same flat crescent seen from a low camera; the vertical gold ring seen at 9.0, 15.5, 35.75, 40.75 and 57.25 s is beat 3's ring. Nothing else appears.

## 2. The technique, layer by layer

### 2.1 Timeline (30 fps, relative to the impact frame I)

The three measured takes agree to within one frame: take 1 I = f18, burst B I = f610, burst C I = f1461.

| Frames | Time | Beat | What is on screen |
|---|---|---|---|
| I-9 to I-1 | -0.30 to -0.03 s | Wind-up | The spear twirls behind the back and swings level (f1452-f1460). No effect; the spear head's red glow (#B8415D) is the only colour. Sound starts at I-4 (a 0.13 s rising whoosh). |
| I | 0 | 1. Crescent | One frame: a thin ring of fire around hip height, about 270-300 degrees, open at the back. From the high cameras (f251, f1142, f1204) its plane reads tilted, low at one end and rising to about shoulder height at the other, so build it as a slightly tilted slash plane (tilt not measured). A thin dark stroke runs along its inner edge and ends in a near-black tapered tail (#250F12, darkest 20% of x 123-140, y 398-418 in f251). In the close-up (f1461) the first billows already sit on the arc in this frame. Bright core #FFE786, body #B94E1A to #D98D51. Ground light snaps fully on in this same frame. |
| I+1 to I+9 (I+10 in close-up) | 0.03-0.33 s | 1. Billow | The ring breaks into overlapping fireball flipbook sprites along its path. They swell, brighten to a peak at I+5, then cool and darken. Dark flakes and red sparks fly out. |
| I+10 to I+14 | 0.33-0.47 s | 2. Vanish | The character is replaced by horizontal dark streaks (#170D10 to #191319) stacked like a sliced smear, 1.5-2 body widths wide, with thin orange heat lines between them, a bright gold horizontal streak along the top and a white glowing puff at the base (burst D f1218-f1220, burst C f1473-f1476). The white legs still show through the first smear frames. Fire sprites shrink to scattered dark-red flakes. The ground light has been fading since about I+3 and is down to roughly a quarter to a half of its lift here. |
| I+15 to I+17 | 0.50-0.57 s | 2. Reappear | A white wind ring flattens on the ground at the departure spot, where the smear was (median #DCC3D4, hottest #E8F9FF), a partial ring about 1.5 body heights across with a crescent gap. The character reappears about 1-2 body widths (estimate) straight forward along the thrust axis, spear forward, with the ring behind the heels (burst B f625-f627, burst C f1477-f1479, burst D f1220-f1222). Soft white ground dust starts here and trails behind through the lance. The ground light is fully off (floor back to its unlit value by I+15 to I+17 in takes 1, B and C). |
| I+18 to I+21 (to I+23 in close-up) | 0.60-0.70 s | 3. Lance | A yellow-white flame jet shoots along the spear: core #FFF154 / #F0E325, edge #C67A2E, rim #953C04. A short flame spike also fires backward past the caster's shoulder along the spear axis, and the cone ends in a thin dim-red needle tip. 2-3 thin gold rings stand perpendicular to the thrust axis at the spear's root, with one sometimes further out along the shaft (I+19 to I+24), like pressure rings; as they expand they cool to dark crimson-brown (#67292E, darkest pixels on the ring in f1488) and fade. The caster's legs and lower body blow out to near white (median #FCECD5 at f1481 against #8295A6 unlit at f1479), so there is a strong light at body height besides the floor pool. Ground light relights brighter than beat 1 in all three measured takes (burst C floor lower third: base 0.17, beat 1 peak 0.33, lance 0.39 relative luminance). |
| I+22 to I+37 | 0.73-1.23 s | Dissipate | The jet breaks into wisps (#AF4841 to #E8977A) drifting back along the thrust axis; flakes fall; the ground light fades over 16 frames. |
| I+38 on | 1.27 s on | Residue | Floor back to unlit (#666E81). Two or three soft white smoke puffs, which began at the reappear, stay on the ground for 0.3-0.5 s more. |

*Critic, 10 Dec (burst C re-read):* in the close-up take every beat after the billow runs about 1 frame late (slices f1472 to f1476 = I+11 to I+15, wind ring f1477 to f1479, jet f1480 = I+19, rings f1481 to f1483), and the ground light goes fully off for f1476 to f1479 rather than to "about a quarter". In burst B the crescent still reads as a ring on f611 as the billows start, so treat "one frame" as 1 to 2.

Total: 47 frames (1.57 s) from the first twirl to the light going out; 38 frames (1.27 s) of effect. The pattern is slow-fast-slow: a 9-frame build, three hits 8-10 frames apart, a 16-frame tail.

### 2.2 Layers

| # | Layer | Likely Roblox build (to verify) | Numbers read off the frames |
|---|---|---|---|
| 1 | Crescent ring | One mesh ring or Beam arc on a slightly tilted plane, emissive, shown for 1 frame then replaced. The video's dark inner stroke and black tail are not copied (ink rule, section 6); use a soft heat-darkened smoke edge instead | Flat ellipse 30% of frame width x 17% height in burst B (aspect 3.7:1, camera about 16 degrees up). Roughly 3-4 body heights across. Colours above. |
| 2 | Fireball billows | ParticleEmitter with an explosion flipbook, `:Emit()` in a burst along the arc | About 14-18 sprites along the arc at middle distance, 20-25 in close-up (counted by eye, approximate). Lifetime about 10 frames (0.33 s). Size grows to about 0.6 body height. Colour ramp by brightness (5th to 99.5th percentile at peak, f1466): #A61F09, #994F44, #D37416, #C76D6D, #F5C280, #FFE08C. Cooling (f1470): #8E291D to #FFB878, with dark smoke holes inside. Close-up peak fills 73% of frame width and 61% of height. |
| 3 | Debris flakes and sparks | Second emitter, small square or shard texture, gravity on | About 30-60 per beat, mixed dark (#3A2A28 range) and red (#C0302A range). Lifetime 0.5-1.0 s; they outlive the fire. |
| 4 | Ground light | One large PointLight or SurfaceLight near the floor, plus a small light at body height (the leg blowout) | Floor goes #666E81 to #D48389 in one frame (relative luminance about 0.16 to 0.32). Radius covers about half the visible floor in the mid shots, so about 20-25 studs at a guess (to verify). In the video it fades from about I+3 to fully off by I+15 to I+17, relights brighter than beat 1 at the lance, then fades over about 16-18 frames. We do not copy the off-and-relight (section 3.2). |
| 5 | Vanish smear | Body hidden; 6-10 thin dark horizontal planes or Beams at body height, offset left and right, plus orange slits, a gold streak on top and a white glow at the base | 5 frames. Dark #170D10 to #191319. |
| 6 | Wind ring | One flat decal ring or flipbook, white, scale up and fade, placed at the departure spot | 3 frames bright, fades by I+24. Partial ring with a gap, a second fainter arc inside. |
| 7 | Flame jet | Tapered cone (Beam or stretched flipbook) along the spear's look vector, a thin needle tip, a short rear spike, plus an emitter | Bright cone 32% of frame width at f630 and 35% at f566 (pixels with R > 150 and G > B + 30; about 4 body heights). The dim red needle tip and the rear spike take the whole shape to about 47% (x 80-307 of 480 at f630, read from a 3x zoom; about 6 body heights, estimate). Runs off frame in close-up. 4-5 frames at full. |
| 8 | Pressure rings | 2-3 thin gold rings (mesh or Beam circles) perpendicular to the thrust | Thin bright gold (#F0C040 range), scale out, cool to dark crimson-brown and fade in about 6 frames, 1-2 frames apart. |
| 9 | Ground smoke | Soft white puff emitter along the dash path, from the departure spot | Starts at the reappear (I+15), 2-3 puffs, lingers about 0.4 s after the lance fades. |

### 2.3 Sound (take 1, game sound only; third-party, timing reference only)

| Frames (I = f18) | Level | Character |
|---|---|---|
| I-4 to I | -54 to -18 dB | Rising whoosh, centroid about 2.5-3.5 kHz. Starts 0.13 s before the hit, so the sound leads the picture. |
| I+1 to I+6 | peak -13.2 dB, then -15 to -21 dB | Ignition crack into bright crackling fire; centroid 2.9-3.9 kHz, 33-45% of energy above 4 kHz. |
| I+7 to I+8 | -26 dB | A short gap. |
| I+10 to I+14 | about -15 dB | The vanish: a low thump under an air whoosh; energy below 250 Hz rises to 44-47%. |
| I+16 to I+22 | -15 to -18 dB | The lance: a jet roar, centroid 2.6-3.7 kHz. |
| I+23 to I+37 | falls to -40 dB | Crackle decays. |
| I+38 to I+48 | -33 to -53 dB | A low rumble tail, centroid 350-900 Hz, 70-87% of energy below 250 Hz, about 0.35 s. |

Takes 2 and 3 repeat the same shape at 2.3-3.3 s and 4.2-5.1 s.

## 3. How it adapts to our game

### 3.1 Where it lands

- **There is no "pathway" or "sequence" system in the code.** A search of `src/` and `docs/` finds neither word as a system (only `ColorSequence`/`NumberSequence`). Magic today is the four disciplines in `src/simulation/SpellSchema.luau` (CelestialThunder, CrimsonFlame, AbyssalVoid, SpiritTalismans), cast with Qi, scaled by ArcaneQi through `SpellScale` and `MaxQi` in `src/shared/ProgressionRules.luau`. What the creator means by "pathway/sequence" (a progression ladder of spells, or a chained cast) is unverified; the orchestrator should research it and decide, per the standing practice for creator questions.
- **The fire belongs to CrimsonFlame.** Its colour is #FF5B2A in `src/client/Controllers/SpellVfx.luau:13`, and `src/client/Controllers/FlameForms.luau` already has a fire palette (Core #FBFC1D, Body #FF4500, Heat #FF6A00, Plasma #FFF59D, Coal #E17051). The video's ramp sits inside that palette, so no new colours are needed.
- **Existing moves it improves:**
  - Dragon's Maw (CrimsonFlame, Cone, Burn, 3 pulses): today a ring and nothing per pulse. Beat 3's jet and pressure rings are its natural look.
  - Fissure Slam and Ember Cataclysm (CrimsonFlame): beat 1's billow breakup and the ground light are their missing impact layers.
  - Gale Step (SpiritTalismans, Teleport + Decoy): today a 0.65-transparent neon phantom (`SpellVfx.luau:102-116`). Beat 2's vanish, wind ring and reposition timing are the reference, recoloured jade.
- **New move it suggests (our own name, Combat Systems to confirm):** a three-beat CrimsonFlame spell, working id `CinderWheel` ("Cinder Wheel"). Beat 1 is a 300-degree ground sweep around the caster, beat 2 a short ember-step reposition, beat 3 a forward flame thrust along the facing. It fits Catalyst users today; no player polearm exists (player weapons are Catalyst, ChainScythe, Odachi, TwinDaggers, WarFan). General Zhao and Grandmaster Shen hold guandao and have a `Guandao_Art` clip (`src/shared/BossAnimationRules.luau:47-48`); a boss version is a later option, not part of this ask.

### 3.2 Keep and change

| From the video | Keep | Change for us |
|---|---|---|
| Three beats, 9-frame build, hits 8-10 frames apart, 16-frame tail | Keep exactly; this rhythm is the main lesson | Startup and hit frames are set by Combat Systems from the server, and the client plays the same 1.57 s timeline scaled to the server's release, as Blazing Sun does |
| One-frame flat crescent then billow breakup | Keep | Our own fire flipbooks, rendered in Blender with `tools/vfx/make_flipbook.py` (`docs/vfx/MAKE_FLIPBOOK.md`). Soft and volumetric: no cel bands, no outlines |
| Ground light snapping on, dipping and relighting | Keep the warm pool on the floor and its colour | Ease in over at least `EffectsPreference.MinRamp` (0.35 s) and cap it (see section 6). Let the fire sprites carry the punch, not the light. One rise and one fall per cast, no dip and relight |
| Black sliced smear on the vanish | Keep the idea: the body disappears into the motion for 5 frames, with a warm glow at its base | Replace the hard black bars with a soft dark-crimson ash-and-heat afterimage (smoke streaks with ember sparks, #3A1410 to #8E291D, soft edges) so it is not an ink graphic |
| Dark stroke and black tail on the crescent; dark-rimmed flame droplets (f1773, rim about #B0412C) | Nothing | Soft heat-darkened smoke at the crescent's inner edge; ember droplets with soft falloff, no rim |
| Gold rings cooling to dark crimson | Keep the cooling as a colour fade | No dark outline; the ring thins and fades as it darkens |
| Strong light on the caster's body at beats 1 and 3 | Keep a small warm light at body height | Inside the same `EffectsPreference` caps as the floor pool, one rise and one fall |
| White wind ring on reappear, left at the departure spot | Keep shape, place and timing | Soft and pale, with a faint warm tint for CrimsonFlame (jade for Gale Step) |
| Yellow-white tapered jet with needle tip, short rear spike and gold pressure rings | Keep | Gold rings stay thin and soft-edged and fade fast; no hard outline |
| Dark debris flakes outliving the fire | Keep | Ash flakes, not shards |
| Third-party sound | Nothing | Our own ElevenLabs layers on the same timing (section 4.3) |

### 3.3 Files and what "done" means

| File | Owner | Change | Done when |
|---|---|---|---|
| `src/simulation/SpellSchema.luau` | Combat Systems | Add `CinderWheel` (or fold the beats into existing CrimsonFlame spells). Needs either a multi-shape spell or three linked pulses: Pulses 3, Delay about 0.3 s, beat 1 Arc 300, beat 2 Teleport, beat 3 Line | Schema validates; the Lune suite for spells passes; values written down with a reason |
| `src/server/Services/SpellEffects.luau`, `MagicService.luau` | Combat Systems | Per-pulse hit shapes, the reposition, Burn on beats 1 and 3, cues `SpellPulse` with a beat index | A Play capture shows three server hits on a dummy at I, I+10 and I+18 frames, plus or minus 1 |
| `src/client/Controllers/SpellVfx.luau` and a new `CinderWheelVfx.luau` | styl-vfx | Dispatch the three beats to a dedicated module built on `SkillKit` (trove, emitters, lights) and the `FlameForms` palette; pooled emitters with `:Emit()` | Capture matches the rubric in section 5 |
| `src/shared/PresentationAssets.luau` | styl-vfx | New textures: fire billow flipbook (8 x 8 or 4 x 4), crescent ribbon, flame jet, wind ring, ash afterimage | Each asset made with `make_flipbook.py`, lint passes, credited as our own |
| `src/shared/EffectsPreference.luau` (read only) | styl-vfx | Use `Comfort.flash()`, `MinRamp` and Reduced Effects (halve counts) | Reduced Flashes and Reduced Effects captures show the scaled versions |
| `src/shared/SfxCues.luau` and the SFX audition record | elevenlabs-sfx | Five-layer cue for the spell | Sounds land on the frames in 4.3 in a capture |

## 4. Work lists

Every acceptance check is proved by a recorded Play capture at 30 fps or more (or a Blender render for assets), compared against the sheets named.

### 4.1 styl-vfx

1. **Fire billow flipbook.** Render our own explosion-billow sequence in Blender (soft volumetric fire with dark smoke holes, cooling over 10-12 frames) and pack it. Accept: a render sheet whose peak frame reads as burst C f1466 in value structure (white-yellow core, orange body, dark holes) and whose colours stay inside the FlameForms palette; no cel bands.
2. **Beat 1 crescent and billow.** One-frame crescent (300 degrees, about 3-4 body heights across, at hip height on a slightly tilted plane, no dark stroke or black tail) then 14-18 billows emitted along the arc, lifetime 0.33 s, plus 30-60 ash flakes. Accept: capture from burst B's camera shows the crescent for exactly 1 frame at I and the billows peaking at I+5 and gone by I+10.
3. **Ground light.** A warm pool (#FF5B2A-ish light) under the caster, eased in over at least 0.35 s, held through beat 3, eased out. Accept: floor colour in the capture never changes faster than `MinRamp` allows and the pool is visible from burst B's camera; no dip and relight.
4. **Beat 2 vanish and reappear.** Soft ash-and-heat afterimage for 5 frames, then the wind ring at the departure spot for 3 frames while the caster reappears forward along the facing; ground dust starts here. Accept: frames I+10 to I+14 show no hard black bars; frame I+15 shows the ring behind the caster, not under the arrival feet; burst D's high oblique camera shows a partial ring with a gap.
5. **Beat 3 jet and pressure rings.** Tapered jet along the facing, bright cone about 4 body heights with a dim needle tip to about 6 (pilot target, measure on our build), plus a short rear spike, 4-5 frames at full; 2-3 thin rings 1-2 frames apart that cool and fade with no outline. Accept: capture from burst C's low camera shows the rings perpendicular to the thrust axis and the jet breaking into backward-drifting wisps by I+22.
6. **Dissipate and residue.** 16-frame tail and 2-3 ground smoke puffs. Accept: all effect parts gone by I+50 and nothing left in Workspace (count before and after).
7. **Reuse for existing moves.** Apply beat 3's jet to Dragon's Maw, beat 1's billows and ground light to Fissure Slam and Ember Cataclysm, and beat 2's vanish (jade) to Gale Step. Accept: one capture per move, each with matching sound.
8. **Budget and comfort.** About 150 live particles at peak, pooled; Reduced Effects halves counts; Reduced Flashes scales the light by `FlashFloor`. Accept: a particle count read in Play at I+5 at or under 150, and the two comfort captures.

### 4.2 Combat Systems (ArcaneQi abilities)

1. **Decide the shape of the move.** New `CinderWheel` spell, or beats folded into existing CrimsonFlame spells. Write the decision and the reason in the spell's comment. Accept: SpellSchema validates and the spell tests pass.
2. **Server timing.** Startup 9 frames (0.30 s) from cast to beat 1; beat hits at +10 and +18 frames; recovery to about +38. Accept: server log or capture shows the three hit times within 1 frame of the client's beats.
3. **Reposition.** Beat 2 moves the caster 1-2 body widths (about 3-5 studs, estimate) straight forward along the facing, server-authoritative, never through walls (raycast). Accept: a capture beside a wall shows no clipping, and the client sees no snap-back.
4. **ArcaneQi scaling.** Damage and Burn scale through `SpellScale`; Qi cost in line with the other CrimsonFlame spells (24-40). Accept: unit test values at ArcaneQi 10 and 40.
5. **Pathway question.** Raise "what does pathway/sequence mean" with the orchestrator, so the spell is placed in the right progression. Accept: a recorded decision.

### 4.3 elevenlabs-sfx

Check ElevenLabs usage first and stay inside the included characters; no overage. Author five original layers on the video's timing, not its sounds:
1. **Pre-roll whoosh,** 0.15 s, rising, bright air. Plays at I-4. Accept: in a capture its onset is 3-5 frames before the crescent.
2. **Ignition and crackle,** 0.35 s: a sharp crack into bright crackling fire, energy weighted 2.5-4 kHz. Plays at I. Accept: peak within 1 frame of the crescent.
3. **Ember-step,** 0.2 s: a low thump under a soft air whoosh. Plays at I+10.
4. **Flame jet,** 0.3 s: a roaring jet whoosh. Plays at I+18.
5. **Tail,** 0.4 s: low rumble (mostly below 250 Hz) with fading crackle. Plays at I+30.

Accept for the set: one capture with all five, each within 1 frame of its beat, the mix peaking at the ignition, and nothing clipping.

## 5. Review rubric for agy-worker and codex-worker

Compare our Play capture (or render) with the sheets named. Each is yes or no.

1. **Rhythm.** Do the three beats land at I, I+10 (plus or minus 1) and I+18 (plus or minus 1) frames at 30 fps, after a 9-frame build? Measure by stepping the capture frame by frame against `burstB_midangle_01..03`.
2. **Crescent.** Is the crescent a flat ring of about 300 degrees, open at the back, visible for 1 frame before it breaks into billows? Compare `burstB_midangle_01` f610-f611.
3. **Billow life.** Do the billows peak around I+5 and clear by I+10, with dark smoke holes inside the fire (not flat orange discs)? Compare `burstC_closeup_01` f1461-f1471.
4. **Palette.** Do sampled fire pixels run from near #FFE08C at the core to #A61F09 at the edge, inside the FlameForms palette, with no green and no blue fringes? Sample 3 frames.
5. **Vanish.** Does the body disappear for about 5 frames into a soft ash-and-heat afterimage (no hard black bars) and reappear 3-5 studs forward along the facing, with a pale partial wind ring left at the departure spot behind it? Compare `burstD_ring_01` and `burstB_midangle_02` f625-f627.
6. **Jet and rings.** Is the flame jet a tapered cone about 4 body heights long (about 6 with its needle tip), with a short rear spike, at full for 4-5 frames, and 2-3 thin rings perpendicular to the thrust that fade with no outline? Compare `burstC_closeup_02` f1480-f1485.
7. **Ground light.** Is there a warm pool under the caster that eases in and out with no snap, no dip and relight, and within the `EffectsPreference` caps? Measure floor colour per frame.
8. **Tail.** Does everything fade over about 16 frames after the jet, with ash flakes outliving the fire, and is Workspace clean by I+50?
9. **Not cartoonish.** Are there zero cel bands, ink outlines and toon sheets anywhere in the effect, including the crescent's edge, the ember droplets and the cooling rings? Inspect 5 frames at full size.
10. **Sound.** Do the five sound layers start within 1 frame of their beats, with the pre-roll whoosh 3-5 frames before the crescent?

## 6. Conflicts with the standing rules, and what is unverified

Conflicts (named, not resolved here):
- **Photosensitivity.** The video's ground light jumps from about 0.16 to 0.32 relative luminance in one frame over half the screen, fades fully off by I+15 to I+17, and relights brighter (about 0.39 in burst C) 0.6 s after the first flash, so the cast is two full flashes. `src/shared/EffectsPreference.luau` caps transient luminance change at 0.05 with ramps of at least 0.35 s and forbids strobing. The kit plan's flash rule (at most 2 frames, at most 0.35 brightness lift, at most 3 a second) is looser. Both are stricter than the video. Recommendation: the code's caps win; the orchestrator should confirm which of the two written rules governs.
- **No ink graphics.** The vanish's black sliced smear, the crescent's dark stroke and black tail, the dark-rimmed ember droplets and the dark-cored fire read close to ink and manga treatment. The creator's 9 Dec rule (no cel bands or ink outlines) and the kit plan's "dark ink inside strokes only" leave it unclear; this note replaces them with a soft ash afterimage, soft smoke edges and rimless embers.
- **Sourcing.** The video's sounds are third-party ("sfx not mine"), and its fire sprites and spear are someone else's. Nothing is reused; all assets are ours.
- **Named character.** The caption names another company's character as the inspiration. Nothing of that character is used.

Unverified:
- What the creator means by "pathway/sequence".
- Light type, Range and Brightness in the video (PointLight vs SurfaceLight); the stud sizes are estimates from body height.
- Particle counts are counted by eye from 480 px frames.
- Whether a Roblox PointLight at the range needed lights a whole baseplate as evenly as in the video (to verify in Studio).
- Whether there is any speech; machine transcription was not available.

## agy second review, 10 Dec 2026

agy-worker reviewed these notes from the 4 fps sheets only (no burst sheets, no full frames, no audio). An Opus reviewer settled each claim against the burst sheets and the frames in `all/`, sampling pixel regions with Pillow (regions named in the lines above).

Wrong:
- Reposition is straight forward along the thrust, wind ring left at the departure spot: **confirmed** (burst B f625-f627, burst C f1477-f1479, burst D f1220-f1222). Fixed in 2.1, 2.2 layers 6 and 9, 3.2, 4.1 item 4, 4.2 item 3, rubric 5.
- Crescent is a tilted slash with a black ink ribbon, billows already on the arc: **confirmed in part**. A dark inner stroke and a near-black tail (#250F12, f251) are real and billows sit on the arc at I in close-up (f1461). The tilt reads from high cameras but its angle cannot be separated from perspective; written as "slightly tilted, not measured". Fixed in 2.1, layer 1, 3.2, 4.1 item 2, section 6.
- Ground light goes fully off at the reappear, not to a quarter: **confirmed**. Floor lower third (linear luminance) is back to base by I+15 to I+17 in take 1, burst B and burst C; it fades from about I+3, so it is about a quarter to a half at the vanish. Also found: the lance relights brighter than beat 1 in all three takes. Fixed in 2.1, layer 4, section 6.
- Not all hard cuts; continuous camera orbit between casts: **confirmed** (16.0-18.0 s). Fixed in section 1.
- Watermark absent after 5.75 s: **refuted**. It moves below the game band (bottom right) and stays to the end; the sheets crop it out (full frames f300-f1800). The line now says where it sits.
- Take grouping: **confirmed**. Cast 21 (f1386, 46.2 s) is already low with sky; takes 15-20 are high oblique, not top-down. Table and burst D description fixed. Also found: take 3's impact is f132, not f135.
- 4 fps sheet stamps 3-4 frames early: **confirmed** (12 PNGs matched to `all/`: + 2 to + 4, mostly + 3). Burst sheet stamps are correct. Caveat added to the sheet list.
- Ground smoke starts at the reappear, not after I+38: **confirmed** (burst C f1477 on, burst B f625 on). Fixed in 2.1 and layer 9.
- A pressure ring also out along the shaft: **confirmed in part** (burst C f1482 shows one ring ahead of the body); added as "sometimes".

Missed:
- Ink elements beyond the vanish: crescent stroke **confirmed**; flame droplets have a dark rim but it is dark red (#B0412C at f1773), not black; the cooling ring goes dark crimson-brown (#67292E at f1488), not black. All three now named in 3.2 and section 6 with our replacement.
- Rear counter-spike on the lance: **confirmed** (burst B f629-f631). Added to 2.1, layer 7, 4.1 item 5, rubric 6.
- Tapered needle cone about 45% of frame: **confirmed in part**. The bright cone is 32-35% (f630, f566), matching the old 30%; the dim needle tip and rear spike take it to about 47%. Both numbers now in layer 7; the 6 body heights is a pilot target.
- Body-height blowout light: **confirmed** (legs median #FCECD5 at f1481 against #8295A6 at f1479). Added to 2.1, layer 4 and 3.2, capped like the floor pool.
- White puff and gold streak in the vanish, legs showing through: **confirmed** (burst D f1218-f1220, burst C f1472-f1476). Added to 2.1 and layer 5.
- Forward step during beat 1: **undecided**. The camera moves during the takes cited and no floor-anchored measurement was made; not added.

Unsupported:
- Audio claims: **refuted** as unsupported. `audio.wav` exists; re-measured take 1 rises from -52 dB at f14 (I-4) to -12.8 dB at f19 (I+1), matching section 2.3 within 0.4 dB.
- Single-frame timings: **refuted** as unsupported. Re-measured from `all/`: impact and lance onsets at I and I+18 (take 1, burst B) or I+19 (burst C), and the lance follows the impact by 18-19 frames in all 28 casts.
- Captions: **refuted** as unsupported; all four read in full frames f100 and f300.
- Particle counts and light radius: **confirmed** as eye estimates; already labelled so, unchanged.

Own measurements:
- 28 takes: **confirmed** by measurement (impact list in section 1).
- Floor colours #7D8496 / #5D6475 unlit, #E29894 peak: **consistent** with the sampled #666E81 unlit average and #DF9291 at the burst C lance peak; no change.
- Reposition 1.5-2 body widths forward: **confirmed** as an estimate (1-2 body widths written).

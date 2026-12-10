# Creator reference videos, 10 Dec 2026: index

The creator's instruction (10 Dec 2026): "have an opus agent watch them as well as agy-worker and codex-worker for continuous ongoing feedback and perfect implementation".

Seven Opus watchers each took one topic group, watched every frame and wrote one notes file in this folder. This index merges their work: which video is which, what each owner session does next, the principles the videos share, the review loop, and the open questions. Written 10 Dec 2026, 15:45 AEDT. It edits nothing else; the per-group notes stay the detailed record.

Sheets (every tile stamped with time and source frame, at most 16 tiles, at most 2400 px wide) live outside the repo so agy-worker can read them: `C:/Users/disha/Downloads/asura-creator-videos/<group>/`. None of the 12 videos has a machine transcript, because no speech-to-text backend is installed. Text was read from the frames. Two videos have speech: V12, whose burned-in captions carry it, and the Depth Method video (01), whose voice runs 0 to 19 s untranscribed while its cards carry the method. The unlabelled perf video (02 video 2) has a face cam; its speech is unconfirmed.

## 1. The videos

All source files are in `C:/Users/disha/Downloads/`. "Owner sessions" lists who acts on the video; the first named leads.

| Video file | Creator's note | Topic | Notes file | Sheets folder | Owner sessions |
|---|---|---|---|---|---|
| `v12044gd0000dccs2pfog65qkeuqke8g.mov` | "this video is about blender models looking better" | The Depth Method: depth guide, relief calls, three-quarter check render | [01_models.md](01_models.md) | `01_models/` | kense-3d-study, every Blender model session |
| `v26044gc0000dbt2nrnog65n918q52bg.mov` | "this video is about how i want our world to look like in terms of visuals and aesthetics" | High-key saturated meadow: coloured shade, blue distance, grass carpet, cumulus sky | [02_world_look.md](02_world_look.md) | `02_world_look/` | canon-world, landmark-biome-loop |
| `v26044gc0000dc537nnog65q9uhahdf0.mov` | none (unlabelled) | VFX performance tip: lower EmitCount, shorter Lifetime, one emitter with `:Emit()` instead of a `Clone()` per hit. Three hits 13 to 14 frames apart (src 93, 106, 120), counter lag up to 2 frames, end card at 15.73 s | [02_world_look.md](02_world_look.md) section 1 (video 2) | `02_world_look/` | perf-lag, styl-vfx |
| `v12025gd0000dc8tehfog65lpb8topqg.mov` | "this video is about a hotbar that we should implement directly" | Pixel-art speedrun of one hotbar slot sprite (no live hotbar shown) | [03_hotbar.md](03_hotbar.md) | `03_hotbar/` | game-ui-rebuild, elevenlabs-sfx (ready tick) |
| `v15025gf0000dcbnhrfog65kli3lcieg.mov` | "vfx and sfx that you need to be able to reverse engineer and adapt to our own game and all our own vfx/sfx" | Lotus domain effect plus a frame-timed, layered SFX recipe method | [04_vfx_sfx_reverse.md](04_vfx_sfx_reverse.md) | `04_vfx_sfx_reverse/` | styl-vfx, elevenlabs-sfx, Combat Systems, Wu owner |
| `v15025gf0000dccgpl7og65r4k7vul90.mov` | (same note as above) | Data dome, lock-on launch and converging sky strike, same SFX method | [04_vfx_sfx_reverse.md](04_vfx_sfx_reverse.md) | `04_vfx_sfx_reverse/` | styl-vfx, elevenlabs-sfx, Baize and Wyrm owners |
| `v15044gf0000daulatnog65usfgknrv0.mov` | "vfx that we need especially for magic based pathway/sequence" | One three-beat fire spear ability: crescent, vanish, lance | [05_magic_pathway.md](05_magic_pathway.md) | `05_magic_pathway/` | Combat Systems, styl-vfx, elevenlabs-sfx |
| `v12025gd0000dbdbb4fog65ofs8h5m80.mov` | "contains a video explaining how to make it such that vfx do not lag our game but the implementation of this must not sacrifice visual and aesthetic integrity" | "Clean VFX Showcase": three small looping effects; no explanation in the file | [06_vfx_performance_and_tips.md](06_vfx_performance_and_tips.md) | `06_vfx_performance_and_tips/` | perf-lag, styl-vfx |
| `v15044gf0000dbg9eg7og65mrppak5sg.mov` | "tips on improving vfx" | Sword combo: charge, crescent wipe, impact frame, fraying shockwave | [06_vfx_performance_and_tips.md](06_vfx_performance_and_tips.md) | `06_vfx_performance_and_tips/` | styl-vfx, elevenlabs-sfx |
| `v15044gf0000db9csfvog65js19kdteg.mov` | "more vfx examples" | Beginner katana reel: colour isolation, cut impact, crackle, tendrils, resheathe glint | [07_vfx_targets.md](07_vfx_targets.md) | `07_vfx_targets/` | styl-vfx, Shen/Chimera, Zhao/Bull, Wyrm and Baize owners |
| `v12044gd0000dcbn6vfog65mb29aboe0.mov` | "more vfx this is what we need in our game" | "One layer is not enough": a five-layer spin ring plus a synced character light, on a flat floor (no water) | [07_vfx_targets.md](07_vfx_targets.md) | `07_vfx_targets/` | styl-vfx, Combat Systems |
| `v24044gl0000dc5em3nog65u1pmq59b0.mov` | "vfx we need" | Hit-spark cross family and a 10-beat ground eruption (07 section 2d) | [07_vfx_targets.md](07_vfx_targets.md) | `07_vfx_targets/` | styl-vfx, Titan and Wu owners |

The creator's bar is set by the two clips he marked "what we need" (V12 spin ring, V24 sparks and eruption) and by the world-look meadow. The rest are technique pools.

## 2. Work lists per owner session

Items are merged across groups and de-duplicated. Within each list, small and landable work comes first. "Source" names the notes file and section. Every acceptance check is proved by a recorded capture or render and reviewed through the loop in section 4.

**Shared files.** Several sessions touch the same files. Rule: one owner edits a file at a time, in this order.
- `CombatVfx.luau`: perf-lag pooling lands first, then styl-vfx layers build on the pooled carriers.
- `EffectsPreference.luau`: perf-lag owns its edits (particle budget). Combat Systems and styl-vfx read it and do not edit it.
- `BossEffects.luau`, `WyrmEffects.luau`, `WuEffects.luau`: Combat Systems first adds the cue consumer, then styl-vfx and the boss owner work one move at a time under the boss owner's lock.

### styl-vfx

All new effects use pooled emitters with `:Emit()`, stay soft and volumetric (no cel bands, no ink outlines, dark tones only inside strokes), are re-themed to the palette by meaning (jade for player Qi, crimson for Asura and Shen phase 2, ember-bronze for earth and Titan, storm blue for the Wyrm pending question Q-W below; no green on bronze), and each ships with its elevenlabs-sfx sound.

1. **Correct VFX_KIT_PLAN.md** to drop "toon smoke", "cel-shaded puffs" and "two value bands with a hard edge", once the orchestrator confirms the 9 Dec ruling governs. Accept: no cel or toon prescription is left; "dark inside strokes only" stays. Source: 04 section 6, 07 section 6 conflict 3.
2. **Resheathe glint** (V15 E13) at the end of Jian_Art and Dao_Art, and after Shen's FlowingJian 4th cut. Accept: in a 1080p capture, the hot core spans 20-30% of the width and the soft ray tips 55-65% (the reference measures 25% and about 60-65%; the old "35-45%" was not reproducible), the peak lasts 1-2 frames, the glint is gone by 0.25 s, a short ground light ramp (about 7 frames at 30 fps) leads the glint, and the hilt glint lands within 1 frame of the click sound. Source: 07 section 4 item 3.
3. **Fraying shockwave ring** (erosion texture). Accept: the sphere or ring is gone within 9-13 frames at 30 fps, with a frayed edge in the last 4-6 (the video measures about 11 frames, fraying from the 6th). Source: 06 section 4 item 3.
4. **Hanging sparks and one warm accent** on heavy hits. The warm accent is our own idea: the video's warm glare is the Roblox sky's sun, not an authored contact accent. Accept: sparks live 0.3-0.5 s, with one warm point at contact. Source: 06 item 4.
5. **Hit-spark cross family** for player heavies, arts and deflects. Accept: on a frame strip, the horizontal arm is 1.8-2.2 times the vertical, the ring thins over 4 frames, the colour cools in 1.0 s on an art (measured on V24 H7) and in about 0.4 s on a light hit (pilot target; no short V24 clip measures it), and no edge is hard at 2x zoom. Source: 07 item 2.
6. **Sword charge beat**: a crackle that reaches full cover in about 8 frames, a guard glint lit about 12 frames before release that holds through it, then the release burst. Accept: a 60 fps capture shows a build to release of 16-20 frames at 30 fps (0.53-0.67 s) with the glint first; pilot targets. Source: 06 item 2.
7. **Dark beat plus implode/gather** before every blast. The ring contracts from 1.0 to 0.3 R in 8 frames and tears, inward streaks run for about 7 frames (V1 src 653-660), soft X shafts cross it (4 main rays plus 1-2 faint), and the focal object dims for 2 frames within DipDepth (in V1 the dim is local: the bud region drops 27%, the whole frame only 4%). Accept: a frame-stepped capture shows the 8-frame contraction and the focal-region luma dropping for exactly 2 frames before contact; whole-frame luma barely moves in the reference. Source: 04 items 2-3.
8. **Veins primitive**: 10-14 ground-projected branched strands, thick and white for 4-5 frames, thin and themed by +9. Accept: a 30 fps burst beside V1 src 535-549 matches the branch count and the thinning. Source: 04 item 1.
9. **Flipbooks** for fire billows, smoke and lightning, rendered soft and volumetric in Blender (this is Blender work: an Opus model session with blender-director and blender-modeler), packed with `tools/vfx/make_flipbook.py`. Then cut FireStorm from 260/s to about 60/s. Accept: the flipbook lint passes; the billow peak matches 05 burst C f1466 in value structure inside the FlameForms palette; side by side with today the matched frame holds; no visible loop over 5 s. Source: 05 item 1, 06 styl-vfx item 1.
10. **Dome primitive** (an inner dome growing over 5-8 frames, V2 dome 1 going from 0.41 to 0.69 of frame width over D+6 to D+14; a rim brighter than the body; an outer shell that flashes for only 4 frames, src 944-947; a crackling inner dome that holds about 18 frames, src 948-965; debris rising and gone by +29), first used for Baize Vow Unmade with frost shards. Accept: a burst sheet matches V2 src 734-745 and 943-965. Source: 04 item 4 / A3.
11. **CinderWheel effect** (after Combat Systems item 5 settles the move): a one-frame crescent on a slightly tilted plane (no dark stroke or black tail), 14-18 billows, an eased ground light, a soft ash vanish (no black bars), the wind ring left behind the caster at the departure spot, a tapered jet (bright cone about 4 body heights, needle tip to about 6 as a pilot target, a short rear spike) with 2-3 pressure rings that cool and fade with no outline, and a 16-frame tail. Accept: 05 rubric items 1-9 pass; at most 150 live particles at peak; Workspace is clean by I+50. Source: 05 items 2-6, 8.
12. **Reuse the CinderWheel layers**: the jet on Dragon's Maw, billows and ground light on Fissure Slam and Ember Cataclysm, and the vanish in jade on Gale Step. Accept: one capture per move with its sound, plus Reduced Effects and Reduced Flashes captures. Source: 05 item 7.
13. **Five-layer spin ring** for Guandao_Art "Crescent Moon Cyclone" (needs Combat Systems item 2): bright band, dark inner band, a leading glint per revolution, ground rings and wisps, in jade, plus a character light. Accept: every revolution of a 60 fps capture shows all five layers, a theme-coloured character light on with each band and off between revolutions, the glint on the band's first frame, the glint travels with the leading point on the next frame, the band bright for 6-8 frames, the ground rings outlasting the band by 4 to 6 frames at 60 fps (2 to 3 at 30), rings reach about 70 % of screen width at the reference framing (pilot target), and no outline. Source: 07 item 1.
14. **Five-frame cut impact** on the BossStrike "cut" consumer (needs Combat Systems item 1). Accept: the burst starts within 1 frame of `at`, the screen is clear by frame 12 at 60 fps (reference: 5 frames plus a faint trace at 29 fps, 207 ms), and there is no outline at 2x. Source: 07 item 4.
15. **Boss effects with their owners**: Wu StarlessSingularity, MagmaWake eruption, Skarn converging strike and StormVanish launch, the DescendingThunder loop, tendrils. The acceptance checks are in the boss-owner lists below. Source: 04 items 5, 7; 07 items 5-7.
16. **Jade lotus bloom** for SutraShow and QiVfx: a tiered lotus reading as a 3D form, about 12-20 petals in 2-3 rings (soft-shaded mesh or layered cards with depth), no outline, about 1 s. Accept: side by side with V1 src 697, the tiers, petal count, softness and duration match. Source: 04 item 6.
17. **Impact-frame composition** inside the flash tier: soft rim-lit dark figures (no flat black cel fill) plus a coloured trail along the dash path on a lifted field, with no full-screen white and no 1-frame black. Accept: `test_photosensitivity` passes and the per-frame luma plot stays within the flash budget. Source: 06 item 5.
18. **Ultimate colour isolation**: a ColorCorrection saturation dip of about -0.6 for 0.3-0.6 s, on player ultimates and boss phase breaks only. Accept: it recovers within 0.6 s, never runs during a telegraph, and is off under reduced effects. Source: 07 item 8.
19. **Photosensitivity and reduced-effects pass** on everything above. Accept: a luma-per-frame graph shows no flicker above 3 Hz and flashes within the rule chosen in Q5; reduced effects halves counts. Source: 04 item 8, 05 item 8.
20. **Blade crackle** (V15 E4 adapted) on Zhao's LightningSpear and the Wyrm's AzureTail windups, with their owners, in each boss's own colour. Accept: arcs visible through the whole windup, densest in its last 0.15 s, no dark smoke frame; it also passes the item 19 pass. Source: 07 styl-vfx item 9.

### elevenlabs-sfx

Before every generation, check `account_get_usage` and stay inside the included characters, with no overage and no top-ups. Sources are ElevenLabs output, or CC0 or CC-BY files whose licence was checked on their own page. Never use freesound fs397596 unchecked. Stems target about -18 LUFS short-term with peaks at or under -3 dBFS, not the video's -11 LUFS.

1. **Hotbar ready tick**: a bronze tick of about 0.15 s at volume 0.35, played through `HudKit.cue`. Accept: it lands within 1 frame of the pip flare at 30 fps. Source: 03 item 4.
2. **Recipe format**: one table per effect giving each layer's name, role, `at`, `gain_db`, jitter, source with licence and credit, and effect chain. Write the ColossalHammer slam recipe first. Accept: the recipe validates and every layer names a licensed source. Source: 04 item 1.
3. **Measure gate script** for LUFS, true peak, onset against beat time (within 17 ms) and threat-mark reuse. Accept: it prints a pass or fail for each stem, and every stem passes before any upload ask. Source: 04 item 5.
4. **Impact template stems**, in order: a riser of 0.3-0.6 s, 50-150 ms of near-silence (the V1 reference is about 150 ms, 11-14 dB under the riser), a 4-5 kHz crack under 50 ms, a mid crunch near 1.2 kHz, a 60-140 Hz sub boom of about 1 s, and a 3-7 kHz sparkle tail. The mid crunch and boom land 1-2 frames after the first impact frame, on the biggest expansion frame (V1 src 684 against 682, V2 944 against 943), with zero jitter; a soft lead-in may start on the impact frame. They are built from our bronze, stone, silk, wind and thunder palette and never use a threat-mark sound. Accept: the stem's spectrogram shows all six parts in order. Source: 04 item 4.
5. **CinderWheel's five layers**: a pre-roll whoosh at I-4, ignition crackle at I, an ember-step at I+10, the jet roar at I+18 and a tail at I+30. Accept: each layer is within 1 frame of its beat, the pre-roll leads by 3-5 frames, and nothing clips. Source: 05 section 4.3.
6. **Sounds for the 06 and 07 effects**: crackle build, release, slash and ring (06); a spin whoosh per revolution with a glint shimmer, a spark tick with a cooling sizzle, the eruption rumble, strike, crackle and roar, the resheathe blade ring and click, a cut impact (air tear, low thump, ribbon hiss), blade crackle (thin dry crackle thickening to the commit), the lightning loop (one snap per bolt, 7 at 0.24 s, deeper boom on the last), tendrils (creeping crackle swelling as they cluster), and for colour isolation a duck of the ambience bed during the dip (depth is a pilot target) (07). Accept: each effect's capture plays its own sound on its beat. Source: 06 item 6, 07 section 2f.
7. **Boss stems for Wu, Baize, Skarn and the jade lotus**, in the VFX order. Accept: capture onsets line up with the picture events. Source: 04 item 6.
8. **Wind cues for day sky life**, quiet and matched to the wind arc's pulses and the glints. Accept: every pulse and glint in a 30 s capture has an audible cue. Source: 02 change I.

### Combat Systems

1. **BossStrike client consumer with server time.** The server already sends `BossStrike` (`BossAttackService.luau:451`), but no client reads it. Add the consumer, pair each cue with its telegraph, carry `at` on strike, phase and release cues, and skip the anticipation (and the burst) when a cue is more than 0.25 s late. Accept: the cue log shows bursts within 1 frame of `at`, and in a two-client capture the blasts land within 2 frames of each other. Source: 07 item 1, 04 item 1.
2. **Weapon-art phase cues**: the art start, the Guandao_Art revolution period, and the first Recovery tick. Accept: the logged times match the MoveSpec to within 1 tick. Source: 07 item 2.
3. **StarlessSingularity release cue**, so the implode starts 0.9 s before release. Accept: the implode begins 27 ±1 frames before release on both clients. Source: 04 item 2.
4. **Hit-stop and heavy flash on the struck client only**, from the `hits` field. Accept: in a two-client capture only the struck client flashes; single-client and two-client results are recorded separately. Source: 07 item 3.
5. **Reduced-effects gate** in `CombatFeedback`, read from `EffectsPreference`: flashes and the saturation dip off, counts halved. Accept: two captures of the same art. Source: 07 item 4.
6. **CinderWheel decision and server side**: either a new three-beat CrimsonFlame spell or beats folded into existing spells. Startup is 9 frames, with hits at +10 and +18. The beat-2 reposition is 3-5 studs (estimate) straight forward along the facing, server-side and raycast against walls. Damage and Burn scale through `SpellScale`. Accept: SpellSchema validates and the spell tests pass; a dummy capture shows the three hits within 1 frame; nothing clips at a wall; unit values are pinned at ArcaneQi 10 and 40. Source: 05 section 4.2 items 1-4.
7. **The "pathway/sequence" question** (Q3) placed and recorded. Source: 05 item 5.

### perf-lag

1. **Pool the hit carriers and emitters**: move, retint, `:Emit(n)` and return, with no `Instance.new` or `Clone()` per hit. This covers `CombatVfx`, `GameFeelController`, `EnemyDissolve` and `SkillFx.burst`. Accept: after 50 hits in 10 s the Workspace descendant count is back at its start, no emitters are created after warm-up, and a matched still is identical. Source: 06 item 1, 02 video 2.
2. **Client-wide live-particle budget** of 300 in `EffectsPreference`. Each spawn gets `min(preference, budget left / peak)`; telegraphs and the caster's own effects are exempt. Accept: a slam plus four casts never exceed the budget, and a lone cast matches today frame for frame. Source: 06 item 2.
3. **Bystander scale** for other players' moves: half density, no grade. Accept: a two-client capture. Source: 06 item 3.
4. **Card-size cap and near-camera halo fade**, keeping the core. Accept: captures at 10, 15 and 30 studs. Source: 06 item 4.
5. **Light audit**: at most one PointLight per big move; sparks glow through LightEmission instead. PERF shows one steady floor tint per effect (mechanism unknown), not a light per particle. Accept: a capture of a 4-player fight with a light-count overlay. Source: 06 item 5.
6. **MicroProfiler before and after**, in a focused window. Accept: numbers recorded in `outputs/perf/2026-12/`. Source: 06 item 6.

### game-ui-rebuild

Q2's layout is answered (creator, 10 Dec: "Yes, do that" to merging Parry and Block into Guard, dropping Lock from the bar and putting the two spells on it), and the look is the forged bronze adaptation by orchestrator ruling, so building can start. The key-badge fit is measured in Studio as part of item 2.
Prerequisites in our own modules: add Patina to `HudForge.Color`; add a Guard icon, a blank kind and an ivory tint to `MoveIcons`; add `Hotbar.setVisible` (`CombatHud` stops setting `Bar.Root.Visible`); add a SpellController-to-Hotbar spells feed and cast press; call `HudKit.cue(id, 0.35, 1)`. Source: 03 section 3 and second review.
1. **One slot**: first author our own halo, vignette and pip images in-house (upload through Open Cloud, record the ids). Then `Hotbar.slot()` in a new `Hotbar.luau`: a frame inset 2 px with a Lacquer background and a 1 px Bronze stroke drawn outside (BorderStrokePosition Outer), giving Lacquer, Bronze, Lacquer; studs; 2 notches per side; a corner-weighted vignette built from Lacquer overlays or our own smoky image (never a Lacquer UIGradient Color over Trough); a feathered halo (our addition for bright-sky backgrounds; the video's final slot has almost none, 0-7% darker than the canvas); a MoveIcons icon; a key badge; and a pip: a 10x8 oval (about 1.3:1) at Position (0.5,0,1,1), about 19% of the slot's width wide and 15% tall, with radial shading (our own radial ImageLabel or a centred highlight Frame). Accept: a screenshot at 52 px and 0.84 scale beside `final_slot_f720_x2.png` shows a corner-heavy vignette and an oval pip hanging below the edge. Source: 03 item 1.
2. **Row and layout**: 8 slots, `ActionBarSize {472, 61}`. Accept: no overlap at 1920x1080 or 1096x604; key labels at least 10 px on screen after UIScale; `Shift/Q`, `D-Down` and `Start` fit without covering the icon (shorten them or enlarge the slot). Source: 03 item 2.
3. **Live state**: press, hold, dim, Qi gating, cooldown drain and number. Accept: a recorded capture. Source: 03 item 3.
4. **Ready flare with the tick** (elevenlabs-sfx item 1): the pip flares 10x8 to 13x10 to 10x8. Source: 03 item 4.
5. **Spell slots move to the hotbar on desktop only**; touch is unchanged. Give the SpellHud ArsenalSeal (B / Select) a desktop home before hiding the desktop spell slots. Accept: the Arsenal seal is still visible and clickable. Source: 03 item 5.
6. **Gamepad labels and reduced motion.** Source: 03 items 6-7.
7. **Lune tests** for the size, the slot order and the cooldown text. Source: 03 item 8.

### canon-world

**Gate (canon-world and landmark-biome-loop):** until the creator answers the scope question (Q1; 02 section 6, conflict 1), apply this work to the menu/title vista and Bellwood (Forest) only. canon-world item 5 (other biomes) and the LANDMARK-BUILD-SPEC section 0 retune wait. All 02 numbers are pilot targets until our own first captures confirm them; a near miss goes to the orchestrator.
1. **Bellwood look test card and before capture**: mean luma, mean saturation and the shade/lit ratio. Source: 02 section 4.
2. **Forest coloured fill, saturation, softer shadows, and the sun behind the camera's right shoulder** (camera-facing fronts outshine left faces and top planes; ClockTime 12 to 13 is our pick, not read from the video). Accept: shade/lit ratio 0.50 to 0.70, shade hue 225 to 245 and more saturated than the lit face (video 0.55 to 0.61), saturation at least 95/255, luma 140-170, and `Profiles.Floor` still passes. Source: 02 changes A-C.
3. **Blue aerial perspective.** Accept: terrain beyond 600 studs reads hue 205-220 at over 25% saturation. Source: 02 change D.
4. **Heroic cloud deck and our own day skybox.** Accept: a 60 s capture shows cumulus towers, a cobalt zenith and a pale horizon. Source: 02 change E.
5. **Day sky life** with wind cues: one soft pale-cyan arc anchored behind the hero landmark, always faintly visible, pulsing every 1.5 to 3 s for 0.3 to 1.2 s. Accept: in a 30 s capture the arc stays in place, 8 to 15 pulses (pilot target), 2 to 5 glints, each pulse and glint with sound. Source: 02 change I.
6. **Roll out to the other daylight biomes**, each in its own hue family. Accept: one capture per biome passes 02 rubric items 1-5. Source: 02 section 4 item 5.

### landmark-biome-loop

The canon-world gate above applies here too. Item 1 is the bronze rule, not the section 0 retune, and can land now.
1. **Remove verdigris from LANDMARK-BUILD-SPEC section 0** (this follows the existing bronze rule and needs no question). Accept: the spec names aged dark bronze only. Source: 02 conflict 3.
2. **Grass carpet**: raise `GrassLength` (its maximum is to verify), paint true Grass, and add blade cards at camera rest spots. Accept: no soil in the bottom 35% from a 2-stud camera; frame time recorded before and after. Source: 02 change F.
3. **Stone in daylight**: cool grey-lavender albedo, roughness 0.75-0.9, no decimation. Accept: a matched render beside `sheet_09` shows the video's pairing (reference #7D86E0 lit, #3744BC shade): shade in the lit hue family, more saturated, 0.50 to 0.70 of lit luma, never grey. Source: 02 change H.
4. **Title or menu vista** with our own hero landmark. Accept: the layout grid fits within ±5%. Source: 02 change J.
5. **Foreground rest boulders** at road sightlines. Source: 02 section 4 item 5.
6. **Grass blade ramp meshes**: hand this to a Blender model session (Opus). Source: 02 change G.

### kense-3d-study

1. **Verify the Depth Anything V2 licences** on the repository and model cards and record them in section 13 with the date. Only the Small checkpoint may be allowed; NC checkpoints never. Source: 01 section 4.
2. **Get the creator's yes to download** (Q4) and quote it before any download.
3. **Add notes entries**: section 2 (depth guide), section 3 (relief calls), and checklist lines 17-21 from 01_models.md. Accept: the diff touches only those parts.
4. **Write `tools/modeling/depth_guide.py` and `compare_depth.py`.** Accept: run on `creator-stair-reference.png` and `kit_03_crown_gate.jpg`, it writes a map at plate size, reports the measured edge offset and rho, and writes the sheet (plate, guide, ours, difference; IoU, rho and mismatch count). Then propose enforced thresholds (2 px and 0.80 are pilot targets) to the orchestrator with the measured values.

### Every Blender model session

Load `blender-director` and `blender-modeler` fresh for each task, then the specialists. Only Opus builds models. Read `0XKENSE1_NOTES.md` and run its checklist. Take one heavy job at a time under `heavy.lock`.
1. **Storm Crown gate reliefs**: depth guide, relief calls, reliefs rebuilt as real geometry. Accept: IoU 0.85 or better and zero call mismatches are hard gates; rho recorded against a 0.80 pilot target; a 768 px three-quarter render plus three-quarter close-ups of each hero relief zone beside the plate. Source: 01 section 4.
2. **Bellwood stair tier order** from the creator's stair reference. Accept: IoU and zero call mismatches as gates, rho reported against the 0.80 pilot target, plus the three-quarter render and relief close-ups. Source: 01 section 4.
3. **Every new hero model starts with the guide and checked calls; existing hero props get a three-quarter render on their next touch.** Source: 01.
4. **Grass blade meshes** with a teal root to lime tip (vegetation-artist). Accept: within 10% of #2E6E55, #7FC25A and #C4EC8A, and the sway shows in Play. Source: 02 change G.
5. **VFX flipbook renders** for styl-vfx item 9 (vfx-fx). Source: 05 and 06.

### Boss owners

Each works with styl-vfx and elevenlabs-sfx, one move at a time. Every flash obeys the rule chosen in Q5, and no move has a full-white frame.
- **Titan**: the MagmaWake 10-beat eruption (07 section 2d) in ember-bronze with a white-hot core, fitted to Windup 2 and Duration 4, with the lock across the last 0.2 s of the windup. Accept: every beat is in order, the strike lands within 1 frame of the windup end, the dome ends before the duration, and flashes take the EffectsPreference cap (whole-frame luminance change at most 0.05, ramps at least 0.35 s) under Q5; no full white frame. Also ember-bronze tendrils on CryptHand. Source: 07 boss item 1, 07 section 3.
- **Wyrm (Skarn)**: settle the colour (Q-W) first. Then the DescendingThunder loop (7 bolts 0.24 s apart, crescents only on the 7th), blade crackle through the AzureTail windup, densest in its last 0.15 s (07 styl-vfx item 9), the converging 3-to-1 strike readable in greyscale, and the StormVanish launch with smoke gone by +14 frames. Source: 07 boss item 2, 07 styl-vfx item 9, 04 item 7.
- **Shen and Chimera**: the cut impact on FlowingJian, HesitantMoon, RendingArc and PhantomDrift; crimson tendrils on CrimsonEmbrace, inside the active window and cleared within 0.2 s of its end; the resheathe glint. Source: 07 boss item 3.
- **Wu**: StarlessSingularity rebuilt on V1's beats (land, veins, domain, implode, dark, release) in void purple, within ±1 frame of the server cues. Then a crimson BloodflameRitual eruption at Windup 2.5 and Duration 3.5. Source: 04 item 5 / A1, 07 boss item 4.
- **Zhao and Bull**: blade crackle through the 0.8 s LightningSpear windup, densest in its last 0.15 s, no dark smoke frame. Source: 07 boss item 5, 07 styl-vfx item 9.
- **Baize**: the Vow Unmade dome (styl-vfx item 10) and frost-white tendrils on RidgeMaw. Source: 04 A3, 07 boss item 6.

## 3. Principles that recur across the videos

1. **Build in layers and offset them in time.** Every strong effect is a shape, a 1-2 frame white core, secondaries, a ground layer and residue, each starting 1-4 frames apart. V12 states it outright ("one layer is not enough"). The same holds in 04, 05, 06 and V24. (04, 05, 06, 07)
2. **Anticipation, then a beat of rest, then the hit.** A gather, charge or lock precedes every blast. The best ones put a 2-frame dark beat and a 2-3 frame audio gap right before contact. (04 dark beat, 05 9-frame wind-up, 06 16-20 frame charge, 07 V24 lock)
3. **Time everything to the frame against a written beat sheet.** Picture events get frame numbers, and sound layers are placed on them by `at`. Rhythm is the lesson more than the look, as with the 05 move's 9/10/8/16-frame slow-fast-slow pattern. (04, 05, 07)
4. **Put detail in textures, not counts, and reuse instances.** Small bright cores, flipbook texture change every frame, short lives, and one pooled emitter fired with `:Emit()`. This is how an effect stays rich without lag. (02 video 2, 05, 06)
5. **Measure, don't guess.** Silhouette IoU and depth rho for models, LUFS and onset timing for sound, mean luma and saturation for the world look, luma per frame for flashes. (01, 02, 04, 06)
6. **Control value so the important thing reads.** Coloured shade instead of black in the world, a grey world so the effect is the only colour, a dark recessed slot so its icon reads, and a check at real size or from the three-quarter view. (02, 03, 07 V15, 01)
7. **Take the technique, rebuild the look soft.** Every video contains hard brush strokes, ink splats, flat fills, full-screen white-outs or flicker. We keep timing, structure and composition and rebuild soft and volumetric under the flash caps. Nothing is copied: textures, sounds, models, names and characters are all our own. (all)
8. **Sound is part of the effect.** Only 04 gives a sound method; the other videos carry music beds. Every adapted effect needs its own authored sound on its beat. (04, 05, 06, 07, 03)

## 4. The review loop ("continuous ongoing feedback")

**Who does what.**
- The implementing session records the result and builds the strips.
- **agy-worker** judges the look against the reference sheets. It takes frame strips, not long videos, and it cannot read gitignored folders such as `work/`.
- **codex-worker** checks the numbers: it reruns the measurement scripts, checks timings against the cue log, and reviews the code diff.
- **Opus** (the implementing session, or the orchestrator if the session is not Opus) settles disagreements.

Every combat Play check is recorded on video, and agy critiques it beside the reading (standing rule of 8 Dec). Recording needs a Studio focus slot (unfocused Play steps at about 5 Hz).

**Where strips go.** Put them in `C:/Users/disha/Downloads/asura-creator-videos/review/<owner>/<item>_<YYYYMMDD-HHMM>/`. Build them the same way as the reference sheets: tiles stamped with time and frame, at most 16 per sheet, at most 2400 px wide, with the reference sheet named in the brief. Take the stamp from `date`.

| Kind | What the implementing session records | Sent to agy-worker | Sent to codex-worker | Pass |
|---|---|---|---|---|
| **An effect** (VFX + SFX) | A Play capture at 60 fps (30 at minimum), from the reference sheet's camera where possible. A burst strip at full frame rate over the effect's life. A per-frame mean-luma CSV and plot. The cue log with `at` and the burst start. The audio onset table. The live particle and instance counts before and after | Our burst strip, the named reference burst sheet (for example `04_vfx_sfx_reverse/..._burst_implode_blast_sheet_01`), the group rubric (04 section 5, 05 section 5, 06 section 5 or 07 section 5), and the soft/no-cel check at 2x zoom | The luma CSV, cue log, onset table and counts; the diff of the effect module; the `test_photosensitivity` result | Every rubric item is yes from both workers, every number is in range, the photosensitivity suite passes, the counts return to baseline, and a sound is on its beat |
| **The hotbar** | Play stills of one slot at 52 px and at 0.84 scale; a recorded capture of press, hold, cooldown drain, ready flare and tick; captures at 1920x1080 and 1096x604, with gamepad and reduced motion | The stills and a 30 fps strip of the ready flare, beside `03_hotbar/.../final_slot_f720_x2.png` and `sheet_06`/`sheet_07`, with 03 rubric section 5 | Measured slot aspect, corner and edge-midpoint vignette ratios (pilot target), pip width and height, tick-to-flare frame offset, `HudLayout.overlaps` and Lune results | Rubric items 1-10 are yes (item 10 "nothing copied" must be yes), there are no overlaps, and the tests pass |
| **A world-look change** | Before and after captures at the Bellwood test card and the menu spot (clock 12-13, Clear); a 60 s sky capture; a 30 s ambience capture; frame time before and after | A strip of 1 fps stills beside `02_world_look/..._sheet_09`, `_sheet_10` and `_viewport_t10s_x3.png`, with 02 rubric section 5 | Mean luma, saturation, the shade/lit ratio, hue at distance, the grass-band luma motion, the `Profiles.Floor` result and frame-time numbers | Rubric items 1-10 are yes (numbers are pilot targets; a near miss goes to the orchestrator), telegraphs still read against the new palette, and there is no frame-time regression (or the orchestrator accepts it) |
| **A model** | Per the 0XKENSE1 checklist: the depth guide, the relief call table with its checker, a matched-camera render, a 768 px three-quarter render (35/15 degrees; angles and size are house choices, not from the video) plus three-quarter close-ups of each hero relief zone on large assets (landmarks, gates, stairs), the IoU, rho and mismatch numbers, and colour hexes beside the plate | A sheet laid out plate, guide, ours, difference, plus the three-quarter render and close-ups, with 01 rubric section 5. For landmarks, also the creator plate side by side before any upload ask | The compare script output (IoU, Spearman rho, mismatches) and the build script diff (one part per script) | IoU at least 0.85 and zero mismatches (gates); edge offset (2 px) and rho (0.80) are pilot targets, reported not failed, until the Storm Crown and Bellwood pilots set enforced values; recesses show walls in the three-quarter view, materials meet the bar (2048 SurfaceAppearance; on any bronze part, aged dark bronze with no green, not applicable where there is no bronze), and the checklist is complete |

**Rounds.** A fail returns the workers' findings to the implementing session. Allow three fix rounds, then escalate to the orchestrator with the strips. A pass, a fail or a disagreement is appended, dated, as one line under a "Reviews" heading at the end of the group's notes file: the item, the strip folder, agy's verdict, codex's verdict and the deciding note.

## 5. Conflicts with the standing rules, and questions for the creator

**Conflicts the watchers named.** These are settled by the rules already in force; none is resolved silently.
- **Flashes, white-outs and flicker** appear in 04 (7.5 Hz bud flicker, V1 screen flood; V2 has no full-frame flash, its whole-frame lift at both domes is about 0.06, just above the EffectsPreference LuminanceCap 0.05), 05 (one-frame ground light), 06 (48-frame white impact frame) and V24 (a peach flood peaking at luma 173 on f105, not a full white washout, plus white frames f213-214). None is copied. Every flash goes under the cap chosen in Q5.
- **Ink, cel and flat looks** appear in 05 (black smear), 06 (flat splashes), V15 (ink splats, 1-bit and outline frames, datamosh) and V24 (brush strokes, posterised fills). All are rebuilt soft, and the post-production edits are dropped.
- **Gore (V15 E2)** is not adapted.
- **Sourcing.** No sample, sprite, model, plugin, name or character from any video is used: not freesound fs397596, not the "hu tao" reference, not the PERF plugin. The Depth Anything checkpoints other than Small are believed CC-BY-NC and are never allowed.
- **Loudness.** The video's -11 LUFS / -1 dBTP masters lose to our -18 LUFS / -3 dBFS.
- **Colour as a countdown (V2) and off-palette hues** (neon green, pure blue, neon yellow): warnings read by shape and timing, and colours are re-themed.
- **"From one picture"** (01) loses to "three or four views, never one". The video's one-shot model prompt loses to one part per script and the mandatory Blender skills.
- **Inside our own docs**: VFX_KIT_PLAN.md's toon-smoke lines contradict the 9 Dec ruling (styl-vfx item 1), and LANDMARK-BUILD-SPEC's verdigris contradicts the bronze rule (landmark-biome-loop item 1).
- **Q-W (orchestrator, not the creator)**: VFX_KIT_PLAN says storm blue for the Wyrm, while the 10 Dec Skarn boss sheet (commit c5885087, C10) says charcoal and iron, never blue. Recommendation: the newer boss sheet wins; Skarn's lightning is white-hot with iron-grey arcs, and blue stays for player CelestialThunder. The Wyrm owner should confirm against BOSS_SHEETS.md itself.

**Questions for the creator** (at most five, each with a recommendation):

1. **World-look scope.** Does the bright, saturated meadow look apply to the whole overworld, or to Bellwood and the title vista first? And should it stay non-toon (soft gradients, colour-led, no outlines)? *Recommend:* Bellwood (Forest) and the title vista first, non-toon, then the other biomes in their own hue families after a side-by-side review. It reverses today's muted, realistic tuning and the "desaturate" step in LANDMARK-BUILD-SPEC.
2. **Hotbar fidelity and layout.** Do you want the full pixel-art filigree (about 5 notches per side, a white line, pixelated resampling), or the same structure forged in our bronze with 2 notches? And may the bar merge Parry and Block into Guard, drop Lock, and move the two spells onto it on desktop? *Recommend:* the forged version (DESIGN.md: "Forged, not filigreed"), with yes to the merge and the spell move. Touch stays as it is.
3. **What "magic based pathway/sequence" means.** No pathway or sequence system exists. Does it mean a progression ladder of spells per discipline, or chained multi-beat casts like the video's? *Recommend:* treat it as chained multi-beat casts within each discipline, starting with a three-beat CrimsonFlame spell (working name Cinder Wheel). A Sonnet research pass should look at a per-discipline ladder before any progression change.
4. **Depth Anything V2 Small download.** Its licence is believed Apache-2.0 (to verify). May kense-3d-study download it (file name, source and size to be stated in the ask) and treat Apache-2.0 as MIT-style? *Recommend:* yes, the Small checkpoint only. The notes already accept Apache-2.0 tools, and no code is copied into the repo.
5. **Which flash rule governs.** `EffectsPreference` caps a transient change at 0.05 luminance with ramps of at least 0.35 s; the VFX kit plan allows a flash of 2 frames at +0.35, up to 3 a second. Every "what we need" clip punches harder than either. *Recommend:* EffectsPreference for boss warnings and for every effect seen by other players. The kit cap applies only to the player's own hits and ultimates, and Reduced Flashes in settings brings even those down to the EffectsPreference cap.

Also open but not a question: PERF (`v12025gd0000dbdbb4fog65ofs8h5m80.mov`) contains no explanation. The unlabelled `v26044gc0000dc537nnog65q9uhahdf0.mov` ("your VFX might be lagging your game": EmitCount, Lifetime, `:Emit()` instead of `Clone()`) matches the creator's PERF description exactly, so the label may belong to it (unconfirmed; worth one line to the creator). If the creator meant a specific tip from its TikTok caption or comments, he can paste it. Until then, the perf work follows 06 section 3.

Also open: V15 E3 wind slash and E8 rock burst have no mapped move; the orchestrator assigns or drops them (07 section 3).

## Critic pass, 10 Dec 2026

An Opus critic checked every notes file against the sheets: at least two sheets per video at the notes' strongest claims, plus pixel re-measurements on the raw frames. Changed:
- **01:** frame count is 693 (0-692), not 694.
- **02:** the sampled rock "lit" #767FD9 (luma 135) is darker than "shade" #909EF3 (luma 164); flagged for re-sampling. Mean luma and saturation confirmed (166 and 129 against 162 and 131).
- **03:** the wing mass is hidden on f549 (18.30 s), not f550.
- **04:** the V1 dark beat is a local dim of the bud (centre region 112 to 82), not a whole-frame drop (52 to 50); the 107/68/199 luma figures were not reproducible and were replaced with measured ones. The bud flicker starts at f656, with a weaker 15 Hz component. A6's brush ring must stay outline-free. The flash cap in 04 is tied to Q5. V2 4 fps sheets `_09` and `_10` were missing (the last 4.2 s, end card only) and are now built.
- **05:** the close-up take runs about 1 frame late after the billow, and its ground light goes fully off during the vanish.
- **06:** the TIPS guard glint switches on at frame 79 and stays lit through the spill. The 48-frame impact frame and the PERF lightning shape changes are confirmed.
- **07:** the V12 spin timing was wrong. The band is bright for 3-4 frames, and the ripple fades with it instead of outlasting it by 3-4 frames (second review: the rings outlast the band by 2-3 frames at 30 fps). The V15 glint is 25% wide (hot core) to about 60-65% (ray tips), not 40%. The magenta pixels in V12 are the caption highlight. MagmaWake's flash follows Q5. "Dark-bronze ink" now reads "dark bronze inside strokes only". `BossStrike` is sent at `BossAttackService.luau:451` and still has no client reader.
- **INDEX:** speech exists in 01 as well as V12. styl-vfx items 2, 6, 7 and 13 now carry the corrected numbers. Added a likely label swap for the PERF video.

Confirmed on the sheets: 01 card text and the 10.867 s cut; 02 caption, wind arc, glint from src 312 (about 16 frames above half peak, src 312-327, 0.53 s; corrected in the second review) and layout fractions; the 02 video 2 counters; the 03 colour test from f558; the 04 V1 JSON/credits and the V2 dome-2 strike at 943, shell 944 and beam colours 896/904/911/919; the 05 impact f610 and the jet with rings; the 06 PERF orb shapes; the 07 V12 captions, the V24 strike f103, contact f113 and white frames f213-214, and the V15 glint f407.

Not confirmed: any speech content (no speech-to-text), most single-pixel hexes (±10, re-encoded), the 04 audio event table and LUFS figures (not re-run), and particle counts read by eye.

Ready to hand over (01 to 07 updated after the second review, below): 01 yes, as a working brief for kense-3d-study and the Blender model sessions, now correct against the frames; three things still gate it: the Depth Anything V2 licence check, the creator's yes before downloading the Small checkpoint (Q4), and the Storm Crown and Bellwood pilots that set enforced values for the 2 px and rho 0.80 targets; a transcript is still wanted. 02 yes for canon-world and landmark-biome-loop, for the menu/title vista and Bellwood only; rollout to other biomes waits on Q1, and every rubric number, including the chroma pull-down (which needs our own capture chain to check), is a pilot target until our first captures confirm it. 03 yes as a reference and spec for game-ui-rebuild; building waits on the creator's answers in Q2 (faithful pixel art versus the HudForge bronze adaptation, moving the spell slots, dropping Lock), and the key-badge fit must be measured in Studio. 04 yes for styl-vfx and elevenlabs-sfx, with every disputed visual number settled on the per-frame JPEGs and the blast audio re-checked from the .wav; the new audio thresholds (12 dB, 50 to 150 ms) are pilot targets to measure on our own stems before anything is enforced, and a few agy-only colour samples, agy's dome-1 pillar shapes and the implode ring contraction are still unverified. 05 yes for styl-vfx, Combat Systems and elevenlabs-sfx; only the beat 1 forward step and the crescent tilt angle are unmeasured, and the 6-body-height jet length is a pilot target to measure on our build. 06 yes for perf-lag and styl-vfx; the floor-tint mechanism, the 6.0 s cut and the src/ line-by-line audit are open, and every timing target is a pilot to tune on our own captures; 07 yes, as a build brief for styl-vfx, Combat Systems and the boss owners, with every disputed visual number checked against the all/ frames; still gating it: the Wyrm colour (Q-W) and the flash rule (Q5); the pilot targets (0.4 s light-hit cooling, the wisp count, the ring width in studs) need measuring on our own captures; the E3 and E8 mapping is for the orchestrator; and the unchecked basin cross pattern and the un-re-measured audio claims remain.

## agy second review, 10 Dec 2026

agy reviewed 01, 02 and 03 from the sheets; Opus agents settled each claim on the frames, and the notes files are corrected. Changed in this index:
- **01:** Storm Crown and Bellwood acceptance make IoU 0.85 and zero call mismatches the gates, report rho against a 0.80 pilot target and add three-quarter close-ups of each hero relief zone; kense-3d-study item 4 runs on both plates and proposes enforced thresholds; the model review row treats 2 px and rho as pilot targets, adds the close-ups (35/15 degrees and 768 px are house choices) and limits the bronze clause to bronze parts.
- **02:** gate added (menu/title vista and Bellwood only until Q1); canon-world item 2 now 0.50 to 0.70 shade/lit, hue 225 to 245, shade more saturated, sun behind the camera's right shoulder, ClockTime 12 to 13 our pick; item 5 and elevenlabs-sfx item 8 describe one anchored pulsing arc (8 to 15 pulses, 2 to 5 glints); landmark item 3 uses #7D86E0 / #3744BC; rubric numbers are pilot targets; star glint is src 312-327 (0.53 s); video 2 row gains the hit and end-card timings.
- **03:** prerequisites added (Patina, Guard icon, `Hotbar.setVisible`, spells feed, `HudKit.cue(id, 0.35, 1)`); item 1 authors our halo, vignette and pip images first and specifies the 2 px inset Lacquer, Bronze, Lacquer frame, the corner-weighted vignette, the 10x8 oval radial pip and the halo as our addition; item 2 adds the 10 px label floor and label fit; item 4 flare is 10x8 to 13x10; item 5 gives the ArsenalSeal a desktop home; the hotbar review row measures corner and midpoint vignette ratios and pip width and height; for reference, the colour test ends at 19.43 s (f583), not 19.40 s (f582).

## Creator answers and orchestrator rulings, 10 Dec 2026

Creator answers (verbatim):
- Hotbar layout. Asked "Hotbar: merge Parry and Block into Guard, drop Lock, and put the two spells on the bar?", the creator said "Yes, do that". No key changes: Guard is the existing tap-parry and hold-block on one slot, lock-on keeps its key and loses only its plate, touch is unchanged.

Orchestrator rulings (provisional; the creator was told and can overturn any of them):
- Q1 world look: the menu and title vista and Bellwood first, non-toon; other biomes after a side-by-side review.
- Q2 look: the slot is forged in our bronze (DESIGN.md: "Forged, not filigreed"), not copied as pixel art.
- Q3 magic pathway: chained multi-beat casts inside a discipline. Effects only; no progression or spell-schema change.
- Q4 Depth Anything V2 Small: still open. The download needs the creator's yes, asked by kense-3d-study with file name, source and size after the licence is verified on the model's own page.
- Q5 flashes: EffectsPreference's cap governs boss warnings and every effect other players see. The kit cap applies only to the player's own hits and ultimates, and Reduced Flashes brings those down to the EffectsPreference cap. No white-outs, no flicker near 7.5 or 15 Hz.
- Q-W Skarn: never blue. White-hot lightning with iron-grey arcs (now in BOSS_SHEETS.md, d890d6df).
- VFX_KIT_PLAN.md's toon-smoke and cel lines are corrected to the 9 Dec ruling (styl-vfx item 1, confirmed).
- The unlabelled video (v26044gc0000dc537nnog65q9uhahdf0) is treated as the performance video; the creator has been told the label may be swapped.
- 07's two unmapped effects: E8 rock burst goes to Cairn's rock magic (the HeaveStone landing and the CairnMaul impact): the polygon rocks that hang for a beat and the dust cloud only, in granite with faint ember seams; its blue ribbon fan and red lightning are dropped. E3 wind slash is dropped until a wind move exists.

## agy second review, 10 Dec 2026: 04 to 06

agy reviewed 04, 05 and 06; Opus agents settled each claim against the frame strips (and the .wav for 04's blast audio), and the notes files are corrected. Changed in this index:
- **04:** styl-vfx item 7 implode tears and has about 7 frames of inward streaks and soft X shafts (4 plus 1-2 faint), and its check adds that whole-frame luma barely moves; item 10 dome grows over 5-8 frames with a 4-frame outer shell and an 18-frame crackling inner dome, checked against src 943-965; item 16 lotus is tiered, 12-20 petals in 2-3 rings with depth, no outline; elevenlabs-sfx item 4 uses 50-150 ms near-silence and puts the crunch and boom 1-2 frames after the first impact frame; the flash conflict notes V2 has no full-frame flash (lift about 0.06).
- **05:** styl-vfx item 11 crescent on a slightly tilted plane with no dark stroke, wind ring left at the departure spot, tapered jet about 4 body heights (6 with tip, pilot) with a rear spike and outline-free cooling rings; Combat Systems item 6 reposition is straight forward along the facing (3-5 studs, estimate).
- **06:** styl-vfx item 3 shockwave gone within 9-13 frames, fraying in the last 4-6; item 4 warm accent marked as our own idea (the video's glare is the sky sun); item 6 charge builds 16-20 frames to release with the glint about 12 frames early (pilot); item 17 uses soft rim-lit dark figures and a trail along the dash path; perf-lag item 5 premise is one steady floor tint per effect; principle 2 reads a 16-20 frame charge.
- **Not in this index, so not applied here:** the 04 camera-punch note, the A7 acceptance, rubric items 2, 3 and 5, the V2 end card and sky-laser timings; the 05 takes table, sheet stamps and rubric; the 06 rubric numbers and TIPS measurements. They live in the notes files.

## agy second review, 10 Dec 2026: 07

agy reviewed 07 on the all/ frames; Opus agents settled each claim, and the notes file is corrected. Changed in this index:
- **Videos table:** V12 is a five-layer spin ring plus a synced character light on a flat floor (no water); V24 is a 10-beat eruption (07 section 2d).
- **styl-vfx:** item 2 adds the 7-frame ground light ramp before the glint; item 5 cools in 1.0 s on an art (H7) and about 0.4 s on a light hit (pilot); item 13 adds the character light, the travelling glint, rings outlasting the band by 4-6 frames at 60 fps and about 70 % width (pilot); item 14 is a five-frame cut impact clear by frame 12 at 60 fps; new item 20 blade crackle (07 styl-vfx item 9).
- **elevenlabs-sfx:** item 6 adds the cut impact, blade crackle, lightning loop, tendrils and colour-isolation duck from 07 section 2f.
- **Boss owners:** Titan runs 10 beats with the lock in the last 0.2 s and the EffectsPreference flash cap, no full white frame; Wyrm and Zhao/Bull crackle cite 07 styl-vfx item 9.
- **Section 5:** V24 has a peach flood (luma 173 on f105), not a white washout; E3 and E8 have no mapped move, for the orchestrator.
- **Hand-over:** 07's statement now lists Q-W, Q5, the pilot targets, the E3/E8 mapping, the basin cross pattern and the audio claims as open.
- **Not in this index, so not applied here:** the before-slash colour (dark crimson #4a0519), the V24 Lock frames f98-f102, the in-place red streak volleys, V15 E1's 5 frames plus a trace detail beyond item 14. Section 4's sound-on-every-item rule was already in the styl-vfx preamble. The rest live in 07_vfx_targets.md.

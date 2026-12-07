# Skarn, the Azure Wyrm: Placidusax reference study

8 December 2026, rbx-openworld-ref (Claude, built-in browser). For the Wyrm chat, to tune Skarn's motion after the 7e478e8 rescale (look scale 5.8, about 55 studs).

**Scope.** Function and feel only. Skarn keeps his own body, colours and moves. Nothing here copies the reference's likeness, and his lightning stays azure and white. No video was downloaded; every observation comes from paused frames, 0.5 to 1 s seeks and YouTube's own storyboard previews, with the sound muted.

**Evidence tags.** *(frame)* means seen on a paused frame, cited as video@m:ss. *(sheet)* means seen only on the storyboard previews. *(physics)* means reasoned from how flight works, not seen. *(design)* means our proposal.

**What this adds.** It checks the text-only agy study (`outputs/boss-integration-2026-12-03/wyrm-apex/research/PLACIDUSAX_STUDY.md`) against frames. Its biggest assumption, a continuous slow flap aloft, does not hold.

## Sources

| Key | Video | Camera | Used for |
|---|---|---|---|
| A | F4CvS5MModQ, ONGBAL, level-1 solo no-damage run, 4:36 | close, follows the player | wake, take-off, both vanish-and-dive cycles, size at close range |
| B | qWDGIJaX96I, ProHunter & Sayori, all roars and special attacks, 11:56 | wider, more of the body in frame | grounded wing posture, lightning tells, breath tell |

## 1. The headline: he does not flap to hover

Across both videos he never holds height with a steady wing beat. His wings do four distinct jobs, each a held shape with a sharp change between shapes:

1. **The pod.** Before the fight he floats motionless between the central pillars, wrapped tight in his own wings. *(frame A@0:20, A@0:33)*
2. **The brake flare.** On waking, the wings snap open, the body unwraps and drops, the wings flare fully out, and he lands with them raised in a high V. Pod to touchdown takes about 2.5 to 3 s, with one flare and no beats. *(frame A@0:34.7, A@0:35.4, A@0:37.0, A@0:38.5)*
3. **The threat V.** Grounded, he keeps the wings raised high and arched over his back, with the tips drooping. This is his resting stance, not a special pose. *(frame A@0:38.5, B@0:05, B@0:07, B@0:08, B@1:35)*
4. **The rigid glide.** On the dive back into the arena, the wings are spread wide and held still. *(frame A@2:04, A@2:57)*

Take-off is a launch, not a climb: about 1 s straight up out of frame, hind claws hanging. *(frame A@1:51.6 to A@1:52.7)*

**What this means for Skarn.** The creator's complaint ("barely anything moves he just hovers in the air") is about contrast, not flap speed. A small even flap reads as idle. A dominant creature reads alive when it has a few big, readable wing events (flare, raised V, glide, launch) and a heavy, powered beat that visibly lifts the body when he does fly. Skarn's code keeps flying in the air longer than the reference does, so he still needs a beat aloft. The fix is to give that beat weight and to add the events.

## 2. The wing beat aloft (for the time Skarn flies)

The frames show no sustained beat to measure, so the cycle below is *(physics)*, built from how heavy fliers move. It keeps Skarn's rig as it is, with two wing roles per side: humerus (WingL/R) and tip (WingTipL/R).

- **Period: 2.4 s.** Slower than the current 2.0 s, so each stroke has weight at 55 studs.
- **Fast down, slow up.** The downstroke takes about 37% of the cycle and the upstroke about 63%. Warp the phase: `s = sin(p - 0.45 * sin(p))` with `p = t * rate`. The downstroke falls around p = π, where the warp runs about 1.45 times faster.
- **Order of lead and follow.** The shoulder (humerus) leads. The tip trails by about 1.0 rad, a sixth of the cycle. On the upstroke the tip also folds under at the wrist, so the wing rises edge-first and opens again for the next downstroke. Without that fold, a two-bone wing looks like a flat paddle.
- **Body lift follows the downstroke.** The hips should be highest just after the wings bottom out and lowest as they top out. Today's `Lag = 0.6` puts the hips' peak 0.6 rad after the wings' **top**, so the body rises with the wings, as if the wings hung off a bobbing body. Moving the peak to just after the wings' **bottom** makes the wings carry him. *(physics; checked against `CreatureBones.heave` and `CreatureMotion` line 74)*
- **The head holds still.** While the body heaves and rears, the heads stay trained on the player. *(frame B@0:05 to B@0:16, A@1:48 to A@1:51)* The neck should counter part of the chest's pitch so the face holds still. That steadiness reads as intent.

## 3. Size and how it reads

- Close range: his head and neck fill the screen, and the player is smaller than one foreleg. *(frame A@1:48 to A@1:51)*
- Mid range: wings raised, he is roughly 9 player-heights wide and 4 tall even with the player nearer the camera. Corrected for distance, the wingspan is about 12 to 15 player-heights. *(frame B@5:34.6; estimate from pixel spans)*
- Skarn at 55 studs against a 5 to 5.5-stud avatar is about 10 to 11 times player height. That is close to the reference, so **scale is not the lever now**. The silhouette is. Raising the wings from the current droop (−14°) to the threat V adds about a third to his height on screen, with no scale change. *(design)*

## 4. Attack timings

Times are frame seeks at 0.5 to 1 s steps, so they are accurate to about ±0.3 s.

| Event | Tell | Active | Recovery | Evidence |
|---|---|---|---|---|
| Vanish and storm dive | Takes off (≈1 s). The arena stays empty 8 to 10 s. A storm cloud forms high at the re-entry point, about 1.0 to 1.5 s before he emerges. | He emerges in a rigid glide, crosses the arena over the player and impacts about 1 s after emerging, past the player. | Lands beyond the player, wings settle, then turns back over about 3 to 4 s. A punish window. | *(frame A@1:51.6 to A@2:09.5; A@2:56 to A@3:03)* |
| Breath | Heads rear back with the wings half raised (≈0.6 s), then the mouth glows (≈0.6 to 0.8 s). | Fire cone forward. | Not timed. | *(frame B@5:34.6, B@5:35.2, B@5:36.0)* |
| Lightning column | A ring marks the floor about 1 s before the bolt lands. | The bolt drops as a column. | None. It is an area hazard. | *(frame B@0:10, B@0:11)* |
| Self-charge bolt | Wings raised, a bolt strikes through his own body. | Charges the next move. | None. | *(frame B@0:11)* |
| Wake | Pod floats still. | Flare and drop, about 2.5 to 3 s. | Lands in the threat V. | *(frame A@0:34 to A@0:38.5)* |

Long lines of lightning columns appear on the previews at about A@3:50 to A@3:54 and through B's middle third. *(sheet)*

## 5. Lightning, translated

Keep the function and change the colour: red becomes azure with white cores.

- **Floor ring first, bolt second.** Every bolt gets a ground ring at least 0.8 s ahead. With DescendingThunder's 0.24 s interval, the rings then walk toward the player ahead of the bolts. That makes a readable line to step out of. *(frame B@0:10; design)*
- **The storm cloud is the dive's tell.** A dark cloud with azure veins forms over the re-entry point, so players look up and find him before he dives. *(frame A@2:02.5, A@2:56; design)*
- **A self-strike before big moves.** One bolt hits Skarn himself as he raises the threat V before WingSweep or the breath run. It signals that a big move is coming, and it lights his silhouette against the sky. *(frame B@0:11; design)*
- The sky behind him keeps striking at random, far off. Ambient only, no damage. *(frame A@0:20, B@0:05)*

## 6. Sound layers

The videos were muted for this study, so this section is *(design)*, not observation.

- A wing *whump* on each downstroke, at the downstroke's midpoint, low and felt more than heard. At a 2.4 s period it stays clear of the combat sounds.
- A crack and roll on each bolt, timed to the bolt and not the ring. The ring gets a rising hiss.
- A roar on the landing flare and on the self-strike.
- A storm-bed rumble that swells while he is vanished and peaks with the cloud tell.
- These need ElevenLabs SFX inside the included characters (check usage first; never bill the card).

## 7. Arena use

- He starts at the centre, between the pillars, as the focal point. *(frame A@0:20)*
- He leaves the arena entirely to vanish, then re-enters from high on the far side. *(frame A@2:02.5, A@2:56)*
- Each dive crosses the arena's length, passes over the player and lands beyond them. The player turns to follow, and he turns back. *(frame A@2:57 to A@3:03)*
- For the 440-stud Storm Crown summit: run dive lanes across the summit's diameter from the rim at about 50 studs height. Land 40 to 60 studs past the target, so the recovery turn plays out in open ground. *(design)*

## 8. Tuning table for Skarn

Joint-chain rule: rotations only on the wing, neck, spine and tail roles; only the Hips (the heave) and the root move position; no stretch or scale. The motion rows belong to the Wyrm chat (`CreatureMotion.luau`, `CreatureBones.luau`). The catalog rows are combat rules, which Combat Systems owns, so they are proposals to hand over.

| # | Value (file) | Current | Proposed | Reason |
|---|---|---|---|---|
| 1 | `Motion.WingRate` (CreatureMotion:14) | π (2.0 s beat) | 2π/2.4 ≈ 2.62 (2.4 s beat) | Slower strokes read as heavy at 55 studs. *(physics)* |
| 2 | Beat shape aloft (CreatureMotion:74) | `sin(p)` | `sin(p - 0.45*sin(p))` | The downstroke takes about 37% of the cycle, a power stroke. Export it as one phase helper so the heave uses the same beat. *(physics)* |
| 3 | Humerus aloft, up and down (CreatureMotion:75) | +38° / −32° | +50° / −38° | A bigger arc at the same rig. Check that the wing mesh clears the flanks at −38° in Play. *(design)* |
| 4 | Tip aloft, amplitude and lag (CreatureMotion:74-75) | ±26°, 0.75 rad | ±30°, 1.0 rad, plus a fold of −12° × max(0, cos(phase)) on the upstroke | The tip trails the shoulder and folds at the wrist going up, so the wing rises edge-first instead of as a paddle. *(physics)* |
| 5 | Hover heave `Rise` (CreatureBones:121) | 0.31 (0 to 3.6 studs) | 0.45 (0 to 5.2 studs) | Each downstroke visibly lifts him. Hips only, a permitted translation. *(design)* |
| 6 | Hover heave `Lag` (CreatureBones:121) | 0.6 rad | 3.0 rad | The body peaks just after the wings bottom out, not after they top out. Today the body rises with the wings. *(physics)* |
| 7 | Spine1 Hover pitch (CreatureMotion:64) | sin(p − 0.6) × 6° | sin(p − 2.7) × 5° | The chest pitches up as the downstroke lifts him, leading the hips slightly. *(physics)* |
| 8 | Neck aloft (CreatureMotion:52-53) | 3° bob at rate 1.3, independent | Keep the bob and subtract 0.6 × the Spine1 pitch while airborne | The heads stay trained on the target while the body heaves. *(frame B@0:05 to 0:16)* |
| 9 | Grounded humerus (CreatureMotion:81) | −14° ± 5° at rate 1.8 (drooped) | +35° ± 4° at rate 1.2 (raised threat V) | His resting stance is wings high and arched, which adds about a third to his on-screen height with no scale change. *(frame A@0:38.5, B@0:05, B@1:35)* |
| 10 | Grounded tip (CreatureMotion:79) | −8° ± 3° | −22° ± 3°, 0.75 rad behind | Tips droop from the raised humerus, which gives the arched silhouette. *(frame B@0:05, B@0:07)* |
| 11 | WingSweep (CreatureMotion:77) | humerus 46° ± 8° at rate 4, tip −10° | Windup: raise to 70° (tip +5°) over the first 70% of the windup. Active: one sweep to −30° in 0.25 s. Then back to the threat V. | One big readable stroke instead of a jitter at rate 4. The tell is the raise. *(design)* |
| 12 | Landing flare (new state) | none | On air-to-ground: humerus +60°, tip +10° for 0.5 s, then ease into the threat V over 1.0 s | The brake flare on every landing, his most visible wing event. *(frame A@0:34.7 to A@0:38.5)* |
| 13 | Dive glide (new state, Orbit and StormVanish return) | flapping beat | Humerus +6°, tip 0°, no beat; ±2° flutter at rate 9 | Rigid spread wings on the dive read as speed. *(frame A@2:04, A@2:57)* |
| 14 | Take-off (Orbit and StormVanish windup) | beat fades in | One full downstroke (+55° to −40° in 0.35 s) at launch, then the glide or the beat | A launch, not a drift upward. *(frame A@1:51.6 to A@1:52.7)* |
| 15 | Tail aloft (CreatureMotion:60-61) | yaw (8 + 3k)° at rate 2, lag 0.6 a bone | Keep the yaw, and add a pitch wave of sin(p − 3.0 − 0.6k) × (3 + 2k)° aloft | The tail ripples behind the heave as a counterweight. *(physics)* |
| 16 | StormVanish (catalog; Combat Systems) | windup 1.5, Duration 1.2 | Keep the short vanish (an empty 10 s arena drags in a Roblox fight), but show an azure storm-cloud tell ≥ 1.2 s over the re-entry point before the dive | Players look up and find him. *(frame A@2:02.5, A@2:56)* |
| 17 | Post-dive recovery (catalog; Combat Systems) | not set | A grounded recovery of 2.5 to 3 s after an Orbit or StormVanish landing, facing away | The reference's punish window after each dive. *(frame A@2:58.8 to A@3:03)* |
| 18 | DescendingThunder (catalog; Combat Systems) | Count 7, Interval 0.24, windup 1.2 | Keep, and show each bolt's floor ring ≥ 0.8 s ahead of its bolt | Rings walk ahead of the bolts. *(frame B@0:10, B@0:11)* |
| 19 | HeavenlyBreathRun (catalog; Combat Systems) | windup 2.0 | Keep 2.0. Rear back in the first 1.2 s, and the mouth glows in the last 0.8 s | It matches the two-step tell. *(frame B@5:34.6 to B@5:36.0)* |
| 20 | Look scale (BossRoster) | 5.8 (≈55 studs) | Keep 5.8 | Already about 10 to 11 player-heights, near the reference. Rows 9, 10 and 12 grow his silhouette without a rescale. *(frame A@1:48, B@5:34.6)* |

**Order to try them.** Rows 6 and 9 first. They are one number each and change the read the most. Then rows 1 to 4 together, then 12 to 14. Measure the wing angles in Play with the same probe 7e478e8 used. Run the two-player court check after the tuning, as the roster says.

## 9. Not covered

- The frames show no sustained flapping, so rows 1 to 4 are reasoned, not measured. If the Wyrm chat finds a CC0 or CC-BY flight-cycle reference, check the ratios against it.
- No audio was sampled.
- The tail and the second head's independent motion were not frame-stepped.

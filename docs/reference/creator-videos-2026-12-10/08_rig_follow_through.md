# 08 Rig follow-through: creator reference video, 10 Dec 2026 (second batch)

Creator's note on the video: "this is for animation". The batch note: "this will help immensely I hope". Standing instruction: "have an opus agent watch them as well as agy-worker and codex-worker for continuous ongoing feedback and perfect implementation".

This file follows the layout of 01 to 07 and does not repeat them. The joint-chain and 12-principles rules it leans on are in the project `CLAUDE.md` (Animation rules) and `docs/animation/REFERENCE_MOTION_NOTES.md` item 5 (distal peaks arrive after the shoulder). It should be linked from `INDEX.md` section 1; this watcher was limited to this one file, so the index row is left for the orchestrator.

Sheets: `C:/Users/disha/Downloads/asura-creator-videos/dec10b/08_rig_follow_through/`

| Sheet | What it holds |
|---|---|
| `v24025gl0000dbtpc7fog65pevfq23v0_sheet_01..12.jpg` | Whole video at 4 fps, 16 tiles each, every tile stamped with time and source frame |
| `v24025gl0000dbtpc7fog65pevfq23v0_panelburst_sheet_01..03.jpg` | Constraint panel crops (source y 525 to 735, 2.5x), every 6th source frame, f618 to f870: owner bone, target bone, track axis, influence |
| `v24025gl0000dbtpc7fog65pevfq23v0_panelburst_f_sheet_01.jpg` | Every 2nd source frame, f744 to f774: the DEF_spine_f value and the cross-fade that skips three bones |
| `v24025gl0000dbtpc7fog65pevfq23v0_burst_open_sheet_01.jpg` | Every 2nd source frame, f40 to f70: the opening drag, finished rig |
| `v24025gl0000dbtpc7fog65pevfq23v0_burst_regrab_sheet_01.jpg` | Every 2nd source frame, f888 to f918: the same drag after the constraints are added |
| `v24025gl0000dbtpc7fog65pevfq23v0_panelburst_sheet_04.jpg` | Stale: an earlier crop of the same range without the influence row. Ignore it |

Every source frame is in `v24025gl0000dbtpc7fog65pevfq23v0/full/` (`f_NNNN.jpg` is source frame NNNN-1).

## 1. What the video shows

File `C:/Users/disha/Downloads/v24025gl0000dbtpc7fog65pevfq23v0.mov`. 45.76 s, 480 x 854 portrait, 29 fps (1327 frames), H.264, AAC stereo 44.1 kHz. A TikTok repost from a Blender tutorial account (handle watermarked on every frame). Blender 5.2.2 (status bar), Pose Mode, Cycles, GPU Compute. One rig: an armature object `GreatWhiteShark_Rig_grp` with deforming bones `DEF_head`, `DEF_spine_b` to `DEF_spine_g`, `DEF_TailFin_cc` to `DEF_TailFin_ee` (and, inferred, two more TailFin bones).

Sound: no machine transcript (no speech-to-text backend is installed; the video-analyzer `get_transcript` call returned that warning). I cannot hear. agy heard a spoken voice-over in this video (see the agy section); its words are not recorded anywhere. Measured: integrated loudness -13.5 LUFS, LRA 15.8 LU. The tutorial part (0 to 37.6 s) sits at -13 to -29 dBFS per half second and drops to digital silence (below -100 dB) at 18.3 to 20.8 s, 24.3 to 28.4 s, 30.5 s, 34.3 to 35.3 s and 37.0 s. Hard cuts to digital silence are typical of an edited voice-over, so the tutorial probably has narration I could not transcribe. The ad section 37.6 to 43 s is louder (-8 to -14 dBFS) with onsets at 38.59, 39.07, 40.06, 40.58 and 41.76 s. No burned-in captions; the only on-screen text is Blender UI and a key-overlay addon (bottom left of the viewport).

| Time (source frames) | What happens |
|---|---|
| 0.0 to 4.9 s (f0 to f142) | The finished result. Front three-quarter view. The author drags `DEF_head` with G (header reads Dx, Dy, Dz; distance in brackets peaks 1.5388 m at f56). The whole shark travels with the head; the body bends behind it and the tail swings through and curls (tight curl at f58 to f62 when the drag reverses). |
| 5.0 to 5.4 s (f145 to f156) | Cross-fade to a side view with bones shown, properties editor docked below. |
| 5.4 to 9.0 s (f156 to f262) | Before the setup: G on `DEF_head` moves the shark as one rigid body (f199 to f250: pitched and moved, no bend). `DEF_head` is already drawn green (constrained) from f163, so its two constraints (f864) predate the tutorial; only the ten chain bones are grey. This shows the bend comes from the chain constraints added next, not from the head's own pair. |
| 9.0 to 12.9 s (f262 to f374) | Zoom on the front of the chain. Ctrl-click and Shift-click select two neighbouring bones (overlay shows "Ctrl", "Shift", "Shift + Ctrl"). |
| 12.9 to 14.4 s (f374 to f417) | Shift+Ctrl+C opens "Add Constraint (with Targets)". Columns: Motion Tracking, Transform, Tracking. Tooltip read at f410: "Add a constraint to the active bone, with target (where applicable) set to the selected Objects/Bones: Damped Track. Point towards a target by performing the smallest rotation necessary". Damped Track is picked. |
| 14.4 to 21.4 s (f417 to f620) | Shift+R (Repeat Last) down the chain, one bone pair at a time, toward the tail. Overlay counts "Shift + R x2" (16.1 s) up to "Shift + R x9" (20.1 to 21.4 s). So 10 Damped Track constraints in all. |
| 21.6 to 29.6 s (f627 to f860) | Bone Constraints tab. For each owner the author types a new Influence. Values in section 2. A cross-fade at 26.0 to 26.4 s (f754 to f766) skips three bones. |
| 29.8 to 30.4 s (f864 to f881) | `DEF_head` selected: its stack shows two collapsed constraints, Damped Track and Limit Distance. Neither panel is ever expanded. Their settings are not in the video. |
| 30.6 to 37.4 s (f888 to f1085) | The result again: G on `DEF_head`. The head leads, the body follows in an S, the tail whips (f906 to f918: the drag reverses and the tail swings through the curl). At 33.9 s Shift+Alt+Z hides overlays; the same drag is shown clean from the front to 37.4 s. |
| 37.6 to 45.8 s (f1091 to f1327) | Unrelated promotion (a sale card) and the platform end card. Ignored. |

## 2. The technique

### 2a. The constraint recipe, as read off the panels

All ten constraints are Damped Track, Target `GreatWhiteShark_Rig_grp`, Head/Tail 0.000, Track Axis Y (highlighted on every panel read). Each owner targets the next bone toward the tail. Influence rises from the head end to the tail end.

| # | Owner bone | Target bone | Influence | Read at |
|---|---|---|---|---|
| 1 | DEF_spine_b | DEF_spine_c | 0.100 | f654 (typed over the default 1.000 at f648) |
| 2 | DEF_spine_c | DEF_spine_d | 0.200 | f672 |
| 3 | DEF_spine_d | DEF_spine_e | 0.300 | f708 |
| 4 | DEF_spine_e | DEF_spine_f | 0.400 | ".4" typed f732, 0.400 shown 25.38 s |
| 5 | DEF_spine_f | DEF_spine_g | 0.5 | ".5" typed f758 to f760; the committed value is under the cross-fade |
| 6 | DEF_spine_g (inferred) | next TailFin bone (inferred) | 0.6 (inferred) | not shown |
| 7 | TailFin bone (name inferred, likely `DEF_TailFin_aa`) | next | 0.7 (inferred) | not shown |
| 8 | TailFin bone (likely `DEF_TailFin_bb`) | DEF_TailFin_cc (inferred) | 0.8 (inferred) | not shown |
| 9 | DEF_TailFin_cc | DEF_TailFin_dd | 0.900 | f766 |
| 10 | DEF_TailFin_dd | DEF_TailFin_ee | 0.950 | ".95" typed f810, 0.950 shown f816 to f858 |
| head | DEF_head | unknown | Damped Track + Limit Distance, collapsed | f864 to f1085 |

Rows 6 to 8 follow from the count (Shift+R x9 means ten constraints; seven are read) and from the step of 0.1 the author keeps on every visible bone. The shape is a linear ramp of 0.1 per bone, capped at 0.95 so the last bone never locks fully.

Workflow for someone rebuilding it in Blender: Pose Mode; click the target bone, Shift-click the owner so it is active; Shift+Ctrl+C, Damped Track; select the next pair and Shift+R; repeat to the tail tip; then set each influence by hand.

### 2b. What makes it move, and the part the video does not show

Damped Track is stateless: it turns a bone by the smallest rotation that points its Y axis at the target. With the chain at rest, every owner already points at its target, so the constraints do nothing until the chain is disturbed. The ramp means the front of the body keeps nearly all of its parent-driven pose (0.1) and the tail tip takes nearly all of the tracking (0.95), so the bend grows toward the tail.

The video shows real lag while dragging: the tail keeps swinging after the head reverses (f906 to f918). A stateless constraint cannot store time. Each owner here tracks its own child, which is a dependency cycle; Blender then evaluates part of the chain with positions from the previous update, which reads as lag on a live drag. This is my reading of the frames, to verify in Blender. If it holds, the effect depends on redraw and evaluation order. It would not render or bake the same way twice, and it would not reproduce when stepping frames for a bake. The `DEF_head` Limit Distance (settings unseen) probably clamps how far the head can leave a reference point so the cycle cannot run away; also to verify.

What we take from the video: the chain order (head drives, tail answers), the falloff shape (influence rising linearly toward the tip, capped below 1), and that only the head is moved by hand. What we do not take: the live dependency-cycle lag. We get lag deterministically from time, below.

## 3. How it adapts to our game

Constraints live only in authoring. Nothing in the game runs a constraint, translates a limb joint or scales one. Our bakers are pure Python and numpy (no Blender in the bake), so the video's constraint becomes a baked, rotation-only pass.

### 3a. The baked equivalent (what (b) asks for)

For a chain `driver, b1 .. bn`, at clip time t, bone k takes the driver's world turn from k steps earlier:

- `c_k = D(t - k * step) @ D(t)^T` (the driver's world rotation over that delay; a negative step makes a leading chain).
- `W_k = slerp(I, c_k @ c_(k-1)^T, w_k)`, laid over the bone's FK world rotation: `A_k = W_k @ A_k_fk`.
- Children inherit their parent's laid-on turn through FK, so the increments compound down the chain.
- `w_k` is the video's influence, per bone, ramped toward the tip.

This is already in Skarn's baker: `tools/animation/wyrm/wyrm_clips.py` lines 943 to 977 (comment, `FOLLOW` at 947, `posed()` at 955), applied in `fk()` (line 895) at lines 918 to 919. It landed in commit 617b57c5. It uses one flat influence per chain (0.8 tail, 0.6 neck, 0.5 wings). The video's lesson is the ramp. Recommended change: make the influence a per-bone list, `w_k = min(0.95, w0 + (k - 1) * dw)`.

Why it passes `tools/test_animation_rigidity.py`: the test (lines 13 to 21 and 38 to 43) fails any Pose whose name is not Root-like when its CFrame translation exceeds 0.01 studs, and any rotation column whose length differs from 1 by more than 0.001. The pass only multiplies rotations; head positions are still computed from the parent's rotation and the rest offset, so a bone's local translation stays zero. The Wyrm `check()` (from line 1029) also asserts det = 1 and orthonormality per bone per frame. On the Roblox skinned rig each bone's `Bone.Transform` is `rest^T . turn . rest` (file header, line 15), rotation only.

If an owner ever wants to author in Blender with the real constraints instead: build them on a duplicate armature, add the time delay with a driver or NLA strip offset (not a dependency cycle), Bake Action with Visual Keying and Clear Constraints, then delete every location and scale F-curve except the root's before export. To verify on our exporter; the numpy pass is the house route.

Loops: wrap the delayed time with `t % L` (Wyrm does) so the seam closes. Non-loops: clamp to [0, L]. Wu's baker does the same (`wu_clips.py` lines 736 to 737).

### 3b. Which chains take it, per boss

Starting values. "Delay" is seconds per bone at 30 fps bakes; "w" is the influence ramp from the first bone to the last.

| Boss (code id) | Chain | Driver | Delay | w ramp | Why |
|---|---|---|---|---|---|
| Skarn (AzureWyrm) | Tail1..Tail9 | Hips | 0.05 (tip 0.45 s) | 0.35 to 0.95 | Nine links like the shark's ten; the video's ramp. Today: flat 0.8 |
| Skarn | Neck1..Neck4, Head | Spine3 | -0.04 (leads) | 0.3 to 0.6 | Head leads in travelling flight only. Exclude Hover (see 4) |
| Skarn | L/R_Wing2, Wing3 | Wing1 | 0.05 | 0.5 to 0.7 | Hand trails the beat. The authored tip already trails "a radian behind" (file header, line 23; `wing_pose` docstring, line 287): keep the total in check |
| Drust (VenerableBaize) | Tail1..Tail8 | Hips | 0.06 (tip 0.48 s) | 0.3 to 0.95 | Heavier, slower tail. Lay it under the existing `tail_wave` (`baize_clips.py` 267 to 288), which sways but does not answer body turns |
| Drust | Neck1..Neck3, Head | Spine4 | 0.04 (trails) | 0.2 to 0.4 | A walking quadruped's head trails a little. Attacks: author the head leading |
| Drust | ears | Head | 0.06 | 0.5 | No ear bones exist: `baize/data/rest_p1.json` and `rest_p2.json` hold 37 bones, none an ear. Adding them is Blender rig work (Opus, with blender-director and blender-modeler) |
| Cairn (SlumberingTitan) | Column, Antler | Chest, Head | 0.10, 0.06 | 0.6 | Today `titan_clips.py` line 334 lags their own tracks (LAG), which does not answer a chest turn. Drive them from the parent's world turn |
| Cairn | L/R_Fingers | Hand | 0.04 | 0.4 | Small, so the weight still reads |
| Cairn | spine | none | none | none | Heavy biped: the hips lead and the spine is keyed. No drag on the spine, or he reads as rubber |
| Hester (SovereignWu) | Sleeve1, Sleeve2 | Forearm | 0.10, 0.06 (existing) | gain 0.8 then 0.9 | Already in `SECONDARY` (`wu_clips.py`: `SLEEVE` line 110, `SECONDARY` lines 117 to 118; both links have gain 0.8 today). Raise the tip link's gain, the video's rising ramp |
| Hester | CrownString_01..05 (her hair) | Head | 0.12 (existing) | gain 0.9, hang 0.7 | Already in place. Keep |
| Hester | Charm_01..05 | their parent | 0.10 to 0.14 | gain 0.9, hang 0.8 | Missing today: only the ambient sway at lines 130 to 132. Hanging charms must drag on a turn |
| Hester P2 | BloodOrb_01..05, Halo | none | none | none | Floating props: keep ambient. Props may move |
| Later rigs | any tail, hair, cloth, tentacle, wing hand | nearest heavy parent | 0.04 to 0.06 per link | 0.1 to 0.3 at the root, 0.9 to 0.95 at the tip | The video's shape. Cap at 0.95 |

Note on Wu's solver: it delays Euler sums (`delayed - pacc`, line 741) and soft-caps at 22 degrees (`SWING_CAP`). That is fine for cloth. For long bone chains with large turns use the matrix form of 3a.

### 3c. What the Wyrm session should check in the 26 rebaked clips

I measured the bake files in `work/wyrm_anim/bake/` (26 clips, written 18:45, same minute as the last edit to `wyrm_clips.py`), per bone: peak turn from rest, largest per-frame step at 30 fps, and loop seam or last-frame motion.

1. **In-game turns do not reach the pass.** The bank clips hold a constant bank, so the driver's world turn does not change and the pass adds almost nothing: Tail9 peaks at 6 degrees in FlyBankLeft and 2 degrees in GlideBankLeft. The drag only shows where the body turns inside a clip (AzureTail, Tail1 to Tail9 at 29 to 32 degrees; Orbit; StormVanish; WingSweep). Yaw from the BossFlight steering and the crossfade from FlyForward into a bank do not drag the tail. Check in a recorded Play capture of a flight turn. If the drag is missing there, the fix is either banking-in clips (FlyBankLeftIn, with the bank changing over the clip) or a client-side rotation-only tail lag at runtime (perf cost to measure first, 60 fps floor).
2. **Hover breaks the head-holds-aim rule.** Hover is priority "Movement" (line 839), so the neck lead applies, while `c_hover` has "the neck counters the chest so the head holds its aim" (line 300). Measure the head's world pitch range in Hover with and without the lead. Exclude Hover from the lead chain (restrict to FlyForward, FlyBank, Glide, GlideBank).
3. **Wing pops.** Largest per-frame steps on L_Wing2: StormVanish 23.4 degrees, DeathblowVictim 16.8, HeavenlyBreathRun 10.0, Orbit 8.3. Frame-step those ranges on the review render and confirm each is authored, not the lag pass stacking on the authored tip lag.
4. **Double lag on the wing hand.** The beat already puts the tip a radian behind (line 287). Measure the phase of the Wing3 peak against the Wing1 peak on FlyForward. Target: the hand peaks 8 to 15 % of the 2.4 s beat after the humerus. More reads as a broken wrist.
5. **Membrane bones.** `Sec_L_Membrane` and `Sec_R_Membrane` are in `WING` (line 58) but not in a FOLLOW chain. If the membrane mesh is weighted across Wing2 and Wing3, check a render at the deepest hand lag for stretching skin.
6. **Flat tail influence.** Change 0.8 per bone to the ramp in 3b, rebake and compare the Tail9 curve shape in AzureTail. Expect a looser tip and a stiffer root.
7. **Seams and ends pass.** Every loop seam is at most 0.2 degrees, and every non-loop ends with at most 0.7 degrees of motion on its last frame (Takeoff and PostureBreak wings are the largest). Keep it that way after changes.
8. **Commit state.** Landed: commit 617b57c5 (10 Dec, 19:49) carries the baker, the review script and the 26 re-exported clips; `git status` is clean for `tools/animation/wyrm/`. The critic re-measured four of the figures above from the bake JSONs (L_Wing2 max steps 23.4, 16.8, 10.0, 8.3 degrees; Tail9 peak 5.8 in FlyBankLeft and 1.7 in GlideBankLeft) and they hold.

## 4. Ordered work lists

### wyrm-mountain-apex (Skarn)

1. Restrict the neck lead to travelling flight clips; remove it from Hover. Accept: in a render of Hover, the head's world pitch range is no larger than before the follow pass (measured from the bake), and the tail still trails.
2. Per-bone influence ramp on the tail (0.35 to 0.95) and wings (0.5 to 0.7). Accept: `python tools/animation/wyrm/wyrm_clips.py bake` reports no problems, and `python tools/test_animation_rigidity.py` prints `failures=0` for `assets/animations/azure_wyrm`.
3. Wing hand phase. Accept: on FlyForward, the Wing3 peak follows the Wing1 peak by 0.19 to 0.36 s (8 to 15 % of 2.4 s), read from the bake JSON.
4. Pop audit on StormVanish, DeathblowVictim, HeavenlyBreathRun and Orbit. Accept: a frame-stepped render strip of each flagged range, with each large step explained as authored or smoothed.
5. Runtime turn check. Accept: a recorded Play capture of Skarn turning in flight, reviewed by agy-worker against `burst_regrab_sheet_01.jpg`, shows the tail tip still swinging at least 0.2 s after the body stops turning. If it fails, raise the banking-in clip or runtime lag option with the orchestrator.
6. Commit every later rebake (items 1 to 3) with its baker change in one commit, as 617b57c5 did. Accept: `git status` clean for those paths and the full `verify_all` passes under the heavy lock (registry change rule).

### slumbering-titan-blender (Cairn and Drust)

1. Drust tail: add a Hips-driven follow pass under `tail_wave`. Accept: in a render of a Drust turn or pounce, the Tail8 world yaw peak arrives 0.3 to 0.5 s after the Hips yaw peak (measured from the bake), and the rigidity test passes.
2. Cairn Column and Antler: drive from Chest and Head world turns instead of own-track LAG. Accept: on a chest-turn attack the Column's peak lags the Chest's by 0.08 to 0.12 s, with no bone over its limit.
3. Drust ears: add ear bones in Blender (Opus, blender-director and blender-modeler, heavy lock). Accept: a matched render showing ears trailing a head turn, and the skin-bone count updated in the rig records.

### wu-twins-bosses (Hester)

1. Add Charm_01 to Charm_05 to `SECONDARY` with lag 0.10 to 0.14, gain 0.9, hang 0.8, keeping the ambient sway. Accept: in a render of a fast turn, each charm swings against the turn and settles within 0.6 s; rigidity test passes.
2. Raise the sleeve tip link's gain to 0.9. Accept: on a staff swing render, Sleeve2's peak follows Sleeve1's, which follows the Forearm's (distal peaks later, `REFERENCE_MOTION_NOTES.md` item 5).

### Every later rig

1. Use one shared helper for the chain pass (driver, chain, delay, ramp) rather than a fourth copy. Accept: one function used by every baker, with a unit check that a still driver produces identity turns.

## 5. Review rubric for agy-worker and codex-worker

Compare our renders or Play captures with the sheets named.

1. Does the tail tip keep moving at least 0.2 s after the body stops turning? Measure from frame strips (compare `burst_regrab_sheet_01.jpg` f906 to f918).
2. Does the bend grow toward the tip, with the front of the body nearly rigid? Count bones bent more than 10 degrees from the front half versus the back half.
3. Is the root link stiff and the tip loose, matching the 0.1 to 0.95 ramp? Compare the angle at Tail1 against the tip at the deepest curl.
4. Does anything stretch, detach or slide? Check that bone lengths hold and that planted paws do not move (Wyrm `check()` reports `paw_miss_studs`). For Hester's sleeves and charms, also check no cloth link swings through the torso on a fast turn: the pass has no gravity and no collision (agy's point).
5. Does the head lead in flight but hold its aim in Hover? Measure head world pitch range in Hover.
6. Does the wing hand peak 8 to 15 % of the beat after the humerus, with no single-frame jump over 10 degrees on a wing bone?
7. Do loops close (seam at most 0.5 degrees) and non-loops end still (last-frame motion at most 1 degree)?
8. Does `tools/test_animation_rigidity.py` print `failures=0`?
9. Does the follow-through read as weight, not jelly? A yes/no visual call on the capture beside `burst_open_sheet_01.jpg`, naming the frame where it fails.

## 6. Conflicts with the standing rules, and what is unverified

Conflicts:

- None in what we keep. The video moves `DEF_head` by translation; in our rigs only the root moves, which matches. The video's constraints run live; ours exist only in authoring and are baked to rotations.
- The video's lag probably comes from a dependency cycle. Copying that would give non-deterministic bakes, so we do not; this is a deliberate change, not a rule conflict.
- Skarn's Hover rule (the neck counters the chest so the head holds its aim) versus the head lead: the follow pass must not override authored aim (Skarn item 1).

Unverified:

- The constraints on rows 6 to 8, their bone names and their influences (0.6, 0.7, 0.8 inferred).
- The committed value on DEF_spine_f (typed ".5", panel cut before commit).
- The `DEF_head` Damped Track target and every Limit Distance setting (distance, clamp region, target). Never expanded on screen.
- That the drag lag comes from a dependency cycle. To verify in Blender with a test armature.
- Any narration. agy heard a voice-over; there is no written transcript, so nothing it says is used here.
- Whether BossFlight's runtime yaw ever reaches Skarn's tail (3c item 1). Needs a Play capture.
- Blender's Bake Action round trip with our exporter, if someone authors with live constraints (3a).

We copy nothing from the video: not the shark model, its textures, names or the account's material. We take the constraint order, the influence shape and the behaviour.

## agy second review, 10 Dec

agy-worker reviewed this video independently (`.claude/tmp/agy-vid2.review.txt`, Video A) before these notes existed. The critic settled each difference on the panel crops and 4 fps sheets.

| Point | agy said | Frames show | Result |
|---|---|---|---|
| Armature name | `GreatWhiteShark_Rig.grp` | `GreatWhiteShark_Rig_grp` on every panel (f630 to f870) | Notes stand |
| `DEF_spine_f` influence | Shown at 1.000 before a jump cut | 1.000 at f744, ".5" typed at f758 to f760, then the cross-fade | Notes stand: typed 0.5, commit unseen |
| `DEF_head` in the before state | Already green, constrained | Green from f163 (sheet 02) | agy right; folded into section 1 |
| Tail tip | `DEF_TailFin_ee` is the unconstrained tip | Its panel never appears; `DEF_TailFin_dd` targets it | Agrees with the notes |
| Selection order | Child first, then Shift-click the parent (active) | The same thing in other words | Agrees |
| Why it lags | A deliberate cyclic dependency, the parent reads the child's previous position | Not visible in frames | Still to verify in Blender, as section 6 says |
| Speech | A spoken voice-over | Cannot be checked: no transcript, and the critic cannot hear | Recorded as "agy heard" |

agy's points taken into the plan:
- Damped Track has no gravity and no collision. Hanging cloth driven by a lag pass can swing through the body on a fast turn. Added to rubric item 4.
- Never on load-bearing parts: not on a quadruped spine, not on the wing's humerus and forearm power stroke. Section 3b already keeps Cairn's spine keyed and lags only the wing hand.
- If anyone does bake live constraints in Blender (section 3a, the non-house route), agy's recipe is: 15 to 30 frames of pre-roll or two to three loop cycles keeping the last, Bake Action with Visual Keying and Clear Constraints on a copy, rotation channels only on chain bones, Clean Curves off, then scrub and check for zero location and scale F-curves. To verify; the numpy pass remains the house route.

Not taken: agy's influence ramps for a dragon and a quadruped (0.05 to 0.15 at the wing roots, 0.15 to 0.92 down a tail) are close to section 3b and add nothing measurable.

## Codex first look, 10 Dec

Codex read this video from the rough 2 fps sheets only, before these notes existed (CODEX_REVIEW.md, Part 2). It is a weaker viewing than the watcher's, so it confirms or queries; it does not overrule.

- Agrees: Damped Track on consecutive deform bones, target `GreatWhiteShark_Rig_grp`, Head/Tail 0.000, Track Axis Y, Shift+R repeated nine times; `spine_c` to `spine_d` at 0.200, ".4" typed for `spine_e` to `spine_f`, `TailFin_dd` to `TailFin_ee` at 0.950; `DEF_head` carries collapsed Damped Track and Limit Distance entries.
- Adds: the changing Dx/Dy/Dz numbers are mouse-drag readouts, not settings. The Cycles, GPU Compute and Open Shading Language fields in the Render panel are viewport context, not part of the technique.
- Its caution, which stands: the stills cannot give the final influence on every bone, the head's targets, the weights or the export. Damped Track gives a rotation toward a target; the follow-through timing is authored separately, and only approved local rotations are baked onto our deform chains (`tools/animation/wyrm/wyrm_clips.py:254-265,948-949`, `tools/test_animation_rigidity.py:24-55`).

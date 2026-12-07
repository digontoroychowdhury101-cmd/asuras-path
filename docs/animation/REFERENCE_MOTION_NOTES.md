# Reference motion notes

The tables use the in-place GLBs, sampled at 30 fps with the exact end time included. Run `map_r15_r6.py <glb> --study` to reproduce them. Each of the four files has 43 clips and 65 skin joints. Every clip keys translation on all 65 joints. At a per-axis range threshold of 0.00001 source units, only pelvis keys vary in either in-place file. The RM files also vary the root in 10 UAL1 clips and 17 UAL2 clips.

`gltf_motion.py` reports local rotation and `inverse(rest) * local` in intrinsic XYZ degrees. Those axes belong to each bone. The study uses chain geometry for limb angles and common anatomical axes for the torso.

- **Arm and thigh.** Forward swing is the signed angle out of the torso's frontal plane. The right upper arm uses the chest frame. The left thigh uses the pelvis frame. Lag is the right arm's forward peak minus the left thigh's forward peak. Loop offsets take the shortest wrap. One-shot offsets use elapsed clip time.
- **Yaw.** Chest yaw is `spine_03` relative to the pelvis. Pelvis yaw is relative to the root. The correlation is between those traces. Negative values indicate opposition. When the pelvis is almost still, correlation is too sensitive to be useful. A heading projection also becomes unstable when its forward axis points close to vertical.
- **Bob and gaze.** Bob is pelvis Y relative to root Y in source units. Head and spine spans are the largest angular separations between any two world orientations in the clip. Bend ratios divide right elbow and left knee flexion ranges by the respective upper-arm and thigh swing ranges.
- **Beats.** The dip is the last interior trough before the main peak at least 3% of the signal range below its starting value. Overshoot is the first later trough that passes the ending value by the same threshold. These are trace landmarks. A dash means the selected signal has no qualifying extremum. In a gait loop, the dip and rebound mark weight shifts around the loop seam.

## A. Locomotion

All five clips are from UAL1. Angles are in degrees. Peaks and lag are fractions of clip length.

| Action and clip | Seconds | Arm / thigh range | Arm / thigh peak | Arm lag | Chest / pelvis yaw | Yaw correlation | Pelvis Y range | Head / spine span | Elbow / knee ratio |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Idle `Idle_Loop` | 2.500 | 4.821 / 5.083 | 0.787 / 0.773 | +0.013 | 0.005 / 0.000 | -0.041 | 0.009 | 4.475 / 5.393 | 0.000 / 1.303 |
| Walk `Walk_Loop` | 1.333 | 27.653 / 57.910 | 0.050 / 0.850 | +0.200 | 10.579 / 4.000 | +0.947 | 0.053 | 4.473 / 16.339 | 0.338 / 1.279 |
| Jog `Jog_Fwd_Loop` | 0.933 | 27.186 / 117.259 | 0.000 / 0.714 | +0.286 | 96.206 / 0.000 | +0.075 | 0.245 | 0.000 / 83.981 | 0.557 / 1.101 |
| Sprint `Sprint_Loop` | 0.667 | 27.241 / 104.312 | 0.050 / 0.750 | +0.300 | 66.846 / 0.000 | +0.207 | 0.138 | 6.175 / 63.719 | 0.556 / 1.247 |
| Jump `Jump_Start` | 1.333 | 57.898 / 63.569 | 0.000 / 0.000 | 0.000 | 14.273 / 7.978 | +0.444 | 0.354 | 42.362 / 66.152 | 0.917 / 1.935 |

| Clip | Timing signal | Dip | Main peak | Overshoot |
| --- | --- | ---: | ---: | ---: |
| `Idle_Loop` | Pelvis Y | — | 0.000 | 0.253 |
| `Walk_Loop` | Pelvis Y | 0.050 | 0.300 | 0.550 |
| `Jog_Fwd_Loop` | Pelvis Y | 0.107 | 0.321 | 0.607 |
| `Sprint_Loop` | Pelvis Y | 0.100 | 0.300 | 0.600 |
| `Jump_Start` | Pelvis Y | — | 0.325 | — |

The idle chest pitches through 5.272°, with barely any elbow flexion change. The walk's chest yaw has more range than the pelvis and tracks it in the same direction in these frames. The head moves through 4.473° while the chest moves through 16.339°. Keep the head quiet while the torso and shoulders move. The original sample uses a small opposing waist turn by design. The jump starts in its deepest crouch. Give a new jump time to load that crouch if the starting pose is upright.

## B. Combat

The sword clips are from UAL2. The hit and death are from UAL1.

| Action and clip | Seconds | Arm / thigh range | Arm / thigh peak | Arm lag | Chest / pelvis yaw | Yaw correlation | Pelvis Y range | Head / spine span | Elbow / knee ratio |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Light attack `Sword_Regular_A` | 0.433 | 84.112 / 46.919 | 1.000 / 1.000 | 0.000 | 89.013 / 131.225 | +0.890 | 0.300 | 94.175 / 179.913 | 0.442 / 1.103 |
| Heavy attack `Sword_Heavy_Combo` | 4.333 | 105.358 / 124.105 | 0.215 / 0.354 | -0.138 | 113.770 / 575.267 | +0.387 | 0.384 | 179.990 / 179.986 | 0.636 / 0.907 |
| Block `Sword_Block` | 1.233 | 54.626 / 46.152 | 0.081 / 0.297 | -0.216 | 57.794 / 2.934 | +0.450 | 0.228 | 9.466 / 56.224 | 0.838 / 1.255 |
| Hit-react `Hit_Chest` | 0.333 | 10.433 / 7.583 | 0.300 / 1.000 | -0.700 | 0.753 / 0.446 | -0.920 | 0.021 | 48.735 / 29.476 | 0.715 / 1.004 |
| Death `Death01` | 2.400 | 99.905 / 49.383 | 0.375 / 0.333 | +0.042 | 11.568 / 118.955 | +0.671 | 0.825 | 171.160 / 114.787 | 0.724 / 1.621 |

| Clip | Timing signal | Dip | Main peak | Overshoot |
| --- | --- | ---: | ---: | ---: |
| `Sword_Regular_A` | World chest yaw | 0.385 | 0.923 | — |
| `Sword_Heavy_Combo` | World chest pitch | 0.092 | 0.208 | 0.238 |
| `Sword_Block` | World chest yaw | 0.054 | 0.324 | — |
| `Hit_Chest` | Right arm forward | — | 0.300 | — |
| `Death01` | Pelvis downward travel | — | 0.389 | 0.458 |

The light attack winds its chest back before the turn. Its forward arm and thigh peaks land on the final frame. The block turns the chest through 57.794° against just 2.934° at the pelvis, while the head spans 9.466°. The chest hit reverses that emphasis. Its head sweeps farther than its chest. The heavy combo's yaw range is an unwrapped heading across a sequence of turns. Use its windup and release as cues for staging, with a fresh silhouette and timing for each authored strike.

## C. R6 vs R15

Both files face +Z in glTF's right-handed +Y-up coordinates. In UAL1, each ball joint is about 0.149 source units ahead of its ankle on +Z. The conversion to Roblox -Z-forward is a 180° yaw, the matrix `diag(-1, 1, -1)`. It preserves handedness. The rest root itself has a -90° X rotation, which is why reading pelvis local Y as world up gives the wrong bob.

| R15 pose or chain | Source bones | R6 pose |
| --- | --- | --- |
| `Root` | `root` | `HumanoidRootPart` anchor |
| `LowerTorso` | `pelvis` | `Torso` |
| `UpperTorso` | `spine_02` | `Torso` |
| `Head` | `Head` | `Head` |
| `LeftUpperArm → LeftLowerArm → LeftHand` | `upperarm_l → lowerarm_l → hand_l` | `Left Arm` |
| `RightUpperArm → RightLowerArm → RightHand` | `upperarm_r → lowerarm_r → hand_r` | `Right Arm` |
| `LeftUpperLeg → LeftLowerLeg → LeftFoot` | `thigh_l → calf_l → foot_l` | `Left Leg` |
| `RightUpperLeg → RightLowerLeg → RightFoot` | `thigh_r → calf_r → foot_r` | `Right Leg` |

The spine runs `pelvis → spine_01 → spine_02 → spine_03 → neck_01 → Head`. The middle spine joint gives R15 one upper-torso target. The study uses `spine_03` to measure the full chest chain because it parents the clavicles and neck. An R15 retarget would also have to account for the skipped spine, clavicle and neck transforms.

For R6, take the vector from the upper arm joint to the hand joint, or from the thigh joint to the foot joint. At rest and every sample, transform that vector into the pelvis frame and normalize it. Express both vectors in the same Roblox anatomical basis. Apply the shortest swing rotation that takes the rest direction to the current one. This preserves endpoint direction. Endpoint distance and axial twist drop out of the calculation. `--rig r6 --clip Walk_Loop --frames` prints those swing quaternions.

In `Walk_Loop`, the collapsed right arm sweeps through 35.436° forward against the pelvis. The collapsed left leg sweeps through 49.011°. The arm endpoint arc includes what the elbow and chest added in the source. R6 has no elbow or knee, and its rigid leg cannot level a separate foot. Stage the swing at the shoulder and hip. Shift the torso over the supporting leg to clear the other foot.

The search for `Right Shoulder` and `RootJoint` in the project's animation assets and tools found no R6 Motor6D reference. The recalled defaults are unverified. Neck `C0` uses position `(0, 1, 0)` and recalled basis columns `(-1, 0, 0)`, `(0, 0, 1)`, `(0, 1, 0)`. Right Shoulder uses `C0` position `(1, 0.5, 0)` and `C1` position `(-0.5, 0.5, 0)`. Right Hip uses `C0` position `(1, -1, 0)` and `C1` position `(0.5, 1, 0)`. The author uses nominal link lengths and never treats these recalled frames as rig data.

## D. Author checklist

1. **Squash and stretch.** Compare the loaded and extended poses. Get compression from linked knees and hips. Check that bone lengths and all rotation basis lengths stay constant.
2. **Anticipation.** Freeze the three frames before a release. Check that the weight shift or windup reads while the support foot holds its mark.
3. **Staging.** View each key pose from the gameplay camera. Check that the loaded limb, supporting foot, and direction of travel read in silhouette.
4. **Straight ahead and pose to pose.** Block contact, passing, and release poses first. Scrub the in-betweens in order to catch unplanned reversals.
5. **Follow-through and overlap.** Graph shoulder, elbow, and wrist angles. Check that the distal peaks arrive after the shoulder where the action needs a trailing arc.
6. **Slow in and slow out.** Step through the samples around each peak. Distances between successive wrist samples should shrink into a hold. For stance, compare ground-space contact across the same frames.
7. **Arcs.** Trace the wrist and swing toe from the gameplay camera and the side. Fix a kink by adjusting parent and child rotations together.
8. **Secondary action.** Hide the head or wrist channels during a preview. Restore them and check that the main action reads just as clearly.
9. **Timing.** Check contact, lift, and recovery against the timeline at full speed. Scrub through the loop seam and compare the first and last transforms.
10. **Exaggeration.** Increase the lead rotation in a trial key. Check that the silhouette reads better and that the limb stays within joint range and the foot clears the floor.
11. **Solid drawing.** Check front and side views. Verify proper orthonormal CFrame bases and zero limb translation, then check sockets and body intersections on the target rig.
12. **Appeal.** Play three loops from the gameplay camera. Check arm and leg silhouettes at each passing pose and watch for a distracting mirrored beat in the head or hands.

## E. Credit

Universal Animation Library 1 and 2 by Quaternius, CC0 1.0

[Universal Animation Library 1](https://quaternius.itch.io/universal-animation-library) · [Universal Animation Library 2](https://quaternius.itch.io/universal-animation-library-2)

## F. What the study cannot prove

The export checks prove XML structure, proper rotation matrices, and zero limb translation at the keys. Positive X pitch moves a hanging limb toward -Z in the author's neutral frame. In Studio, test a small positive X rotation on each shoulder, knee, hip, and wrist. Motor6D `C0` and `C1` make direction and axis signs joint-specific. Check the elbow and ankle as well, then replay the full clip on each rig.

The walk model assumes 1.35 studs per step at a 1.2-second cycle, or 2.25 studs per second, with a flat R15 stance foot and an R6 heel-to-toe rocker. The nominal models hold contact at the keys. With linear position interpolation and quaternion slerp between exported keys, the largest modeled plant error was 0.00109 studs in R15 and 0.00021 studs in R6. Studio must verify the actual floor, character scale, blend, and root speed. Put a marker at each planted heel or toe and inspect its world position and height through contact. Repeat at the intended game speed and through the loop seam.

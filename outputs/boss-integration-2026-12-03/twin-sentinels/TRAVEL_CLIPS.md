# Twin Sentinels: travel clips and turns (8 Dec 2026)

The orchestrator's 19:11 order asked for a full authored set for the Twins, because their feet slide. Most of that set
already exists: Zhao (shown as Marshal Voss) has 59 published clips and the Ox (the Horned Bulwark) has 45. They cover
idle, walk, run, strafes, every attack, the Oath set, stagger, posture break and death. Both sets pass
`tools/test_animation_rigidity.py` with no failures, and the gaits are speed-matched (BossAnimationRules.Stride).

The Twins still glide in two places.

## 1. Moves that carry them

Each of these is `Motion = "Lunge"`. BossMotion flies the anchored root in a straight line from the windup's start to
impact, with a 4-stud hop. The clips are in place: the LowerTorso moves less than 2 studs.

| Move | Who | Windup (impact) | Distance | Clip now |
|---|---|---|---|---|
| Pursuit (gap closer, BossTactics) | both | 1.0 s | over 40 studs, to the engage point | Strike, in place |
| LightningSpear | Zhao; the Ox on the Oath | 0.8 s (pulses 0.8, 1.5, 2.2) | up to 30 | in place |
| ThunderQuickstep | Zhao; the Ox on the Oath | 1.0 s | up to 35 | in place |
| IronCharge | the Ox; Zhao on the Oath | 1.5 s | up to 50 | paws twice in place |

Planted feet cannot track a flight of any length at constant speed. The distance changes every time, but the impact time
is fixed by the telegraph. So each move becomes an anticipation with planted feet, the root held still, then one airborne
bound that lands on the impact. With no foot on the ground while the root travels, nothing slides at any distance.

**Server side (done 9 Dec, heavy.lock 48b, to the orchestrator's 02:43 layout):** each move carries a `Depart`, the
second of the windup at which the flight leaves.
- `BossMotion.begin` takes an optional depart. `step` holds the root at From until then, then lerps to Impact. With nil
  the behaviour is unchanged (`tools/test_boss_depart.luau` proves the nil path).
- `BossAttackService` passes `now + Depart * (impact - now) / Windup`. The client plays the clip at windup / (impact -
  now), so the departure scales the same way and stays on the clip's lift-off.
- Pursuit takes `Depart = closer.Depart` from the phase's GapCloser. Only the Twins' GapCloser sets 0.6; other bosses
  keep the glide until their owners opt in.
- A 0.4 s flight with the 4-stud hop matches Roblox gravity (apex = g t^2 / 8 = 3.9 studs at g = 196.2).

| Move | Depart | Flight | Height |
|---|---|---|---|
| Pursuit | 0.6 | 0.4 s | 4 |
| LightningSpear | 0.4 | 0.4 s | 4 |
| ThunderQuickstep | 0.6 | 0.4 s | 4 |
| IronCharge | 0.95 | 0.55 s | 7 |

Without Depart, the anticipation slides as it does today. The clips are authored to these times either way.

**Clips (new or replaced):**
- Zhao: Pursuit, LightningSpear, ThunderQuickstep and IronCharge, with Oath_Pursuit, Oath_LightningSpear and Oath_ThunderQuickstep.
- The Ox: Pursuit, IronCharge, LightningSpear and ThunderQuickstep, with Oath_Pursuit, Oath_LightningSpear and Oath_ThunderQuickstep.
- BossAnimationRules.Contacts gets `Pursuit = { 1.0 }` for both looks.

**Authored (8 Dec, evening; not yet uploaded):**
- The Ox (`tools/animation/opening_cast/bull_clips.py`): all seven travel clips plus TurnLeft and TurnRight. Export OK,
  rigidity 49/0 in the folder. In flight, the lowest foot sits at least 0.053 off the ground on every travel clip.
- Zhao (`tools/animation/general_zhao/clips.py`): Pursuit (new: a leaping overhead chop, built from Strike's raise and
  cut), LightningSpear, ThunderQuickstep and IronCharge, with the Oath versions. Each holds both feet planted until
  Depart, flies with both feet clear (the lowest foot is 0.09 off the ground, on LightningSpear), and lands on the
  contact.
- Zhao's TurnLeft and TurnRight were remade as 0.9 s loops at 220 deg/s, Shen's convention.

**Zhao's lean sign.** In `general_zhao/rig.py`, `euler` is CFrame.Angles, so a positive X pitch turns +Y toward +Z,
which is behind him. Positive `chest` and `rootR` pitch therefore lean him back. The Zhao library uses positive
values where its notes say "forward": the ram, the thrusts, the lowered charge and the Oath layer's "+3 forward". A bake
measured 17 to 29 degrees of backward lean at the moment each attack drives forward. The travel clips above now use
negative pitch, so they fold forward into the hit (Pursuit arches back only at its apex, on purpose). The other
published Zhao clips, and the Oath layer, still carry the backward lean. That is a follow-up: re-sign them, then
republish. The Ox's library (`bull_lib`) leans forward correctly.

**Status 00:25, 9 Dec (resumed):** every clip is authored and passes its export checks, and nothing is uploaded yet.
- Rigidity passes: 408 clips, 0 failures.
- Both feet are clear from Depart to the contact. The lowest lift is 0.09, on Zhao's LightningSpear, and 0.053 on the Ox.
- LightningSpear's thrusts drive from the hips: the pelvis pitches forward and the chest stays near upright over the
  haft. A forward fold of the chest lays the ribs on the haft, as the shaft checks showed.
- The Ox has no Blender preview on Windows, because `Bull_v1_Game.glb` and `pieces.json` are Mac-era build outputs.
  Its visual check is the Studio recording after upload.

**Status 03:50, 9 Dec:** clips landed in 48 (03efcd05). The upload, Rules entries and server Depart land in 48b.
- Studio slot twinsup (03:18): the six new clips are uploaded and read back; the ledgers hold Zhao 61 and the Ox 49.
  The shared folder binds 218 with Skarn's 18. Development v531 is saved.
- Registration rule (orchestrator, 9 Dec): registration patches into Studio's AsuraBossAnimations only add or replace
  their own named entries, and never rebuild the folder. twinsup appended its six and set AnimationIds only. The
  Titan's 14, missing from Studio's folder before it, return in the Titan's own slot.
- Play probe (`work/twins48/play/probe_log_0313.txt`): 19 lunges, all 19 held at 0.00 studs before Depart, 14
  travelled. The Ox's IronCharge covered 16 to 44 studs and his Pursuit 42.
- agy critique of the recording (24 stills, 8.0 to 19.5 s; most lunges were off-screen or occluded, so the probe log is
  the count):
  - Agrees on the two fully visible bounds. Zhao (14.5 to 16.0 s) and the Ox (17.0 to 18.5 s) hold their ground, then
    leave in one airborne bound. No pre-departure glide, slide or sinking is visible.
  - The Ox lands on the maul impact. Zhao lands crouched with the blade high, then stands to thrust: the landing pops
    instead of carrying into the strike.
  - Anticipation poses are under-staged. Zhao waits nearly upright, the Ox with the maul low.
  - A 20 to 44 stud bound in under half a second makes the Ox read catapulted, not heavy.
  - A possible gap between the Ox's shin armour and hoof on the lifted leg (18.0 s). Unchecked; it may be the sculpt's
    seam.
  - Outside these clips: the Twins overlap each other and Zhao's guandao clips through the Ox. "THE BELLWOOD" overlaps
    the boss bars, and the PERILOUS banner covers heads.

**Twin spacing (48c, 9 Dec):** both Twins lunging together each flanked the other's take-off point, so they landed on
one spot. `Motion.approach` now flanks `Motion.standing(partner)`: the partner's landing mark while its flight is
planned or under way, its root otherwise (`tools/test_boss_depart.luau` section 4). The gap itself (2.5 studs per unit
of scale, about 7 studs for Zhao 1.2 and the Ox 1.7) is unchanged. Idle re-spacing in AIService still reads the
partner's root; a Play check owes the walking case.

**After the 19:00 reset, in this order (orchestrator 04:09 and 11:0x, 9 Dec):**
1. Re-sign Zhao's library lean. In `general_zhao/clips.py` a positive chest or rootR pitch leans him back. Still
   positive where the notes mean forward:
   - GUARD's chest (6), which every clip inherits;
   - the Oath layer's "+3 forward" (`oath_layer`, every Oath_ clip);
   - Strike's cut and follow (14, 16);
   - the melee set (`melee()`), Colossal Hammer, Transform and Idle.
   Flip each where it drives forward, re-bake, keep rigidity at 0 failures, then upload the changed clips in one
   Studio slot with read-back. The travel clips are already negative.
2. Stage the anticipations deeper: Zhao coiled and low, the Ox's maul drawn back. Carry Zhao's landing into the thrust.
3. Cap or slow the Ox's long bounds, so he reads heavy: IronCharge covered 16 to 44 studs in 0.55 s.
4. The banner and title overlaps (UI owner).

## 2. Turning

Rules.Turns now lists GeneralZhao and IronBull beside Shen (48b). Both use Shen's convention: the server turns the
root, and the clip holds the LowerTorso yaw and steps the feet, a 0.9 s loop at 220 deg/s. The Ox's TurnLeft and
TurnRight were authored in 48. In the recording's 0.5 s stills the Ox's turns read as a pivot; a frame-by-frame look
is still owed.

## Rules

- Joint chains only, and nothing moves but the root.
- Feet planted or clear of the ground, never sliding or sinking.
- The 12 principles.
- `tools/test_animation_rigidity.py` on every clip.
- Blender holds only under heavy.lock entry 48.

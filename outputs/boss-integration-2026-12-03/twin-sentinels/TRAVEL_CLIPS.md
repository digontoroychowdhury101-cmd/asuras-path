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

**Server side (not yet done; Combat Systems or the BossMotion owner):** add a `Depart` to each of these moves, the
second of the windup at which the flight leaves. Motion.begin takes it, and Motion.step holds the root at From until
Depart, then lerps from Depart to Impact. A 0.4 s flight with the 4-stud hop matches Roblox gravity (apex = g t^2 / 8 =
3.9 studs at g = 196.2).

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

**Next:**
- heavy.lock 48: Zhao's contact sheets, then verify_all, then the commit.
- The upload slot.
- The ledgers and the registry.
- The Rules entries: Contacts `Pursuit = { 1.0 }` for both looks, and Turns for GeneralZhao and IronBull.
- The test counts.
- A Studio check, recorded and critiqued by agy.
- The server's `Depart`, which Combat Systems owns.

## 2. Turning

BossAnimationRules.Turns lists only Shen, so the Twins pivot on planted feet. Zhao's TurnLeft and TurnRight clips use
Shen's convention: the server turns the root, and the clip holds the LowerTorso yaw and steps the feet. They are unused.
The Ox has no turn clips. The fix is to author the Ox's TurnLeft and TurnRight, then add both looks to Rules.Turns.

## Rules

- Joint chains only, and nothing moves but the root.
- Feet planted or clear of the ground, never sliding or sinking.
- The 12 principles.
- `tools/test_animation_rigidity.py` on every clip.
- Blender holds only under heavy.lock entry 48.

# Combat design research: strike, parry, dodge in one fight (7 December 2026)

Scope: research for the combat lead, read-only on the repository. Every number marked *current* was read from source at worktree HEAD `82d434b`. Numbers marked *proposed* are hypotheses until a Studio comparison and a human playtest support them. Old notes are treated as evidence. Where they disagree with the code, the code is described and the conflict is flagged.

Sources used:
- **Repository:**
  - `src/shared/CombatSettings.luau`
  - `src/simulation/CombatRules.luau`, `MoveSchema.luau`, `WeaponSchema.luau` and `StrikeGeometry.luau`
  - `src/server/CharacterService.luau`
  - `src/server/Services/AIService.luau` and `BossAttackService.luau`
  - `src/shared/BossAttackCatalog.luau`, `BossEncounterRules.luau`, `ThreatCode.luau`, `GuardRoster.luau`, `MobSpacing.luau` and `WorldDefinitions.luau`
  - `src/client/Controllers/InputController.luau`, `ThreatMarks.luau`, `CombatFeedback.luau`, `CombatCallouts.luau` and `ComfortSettings.luau`
- **November evidence:** `outputs/combat-recovery-2026-11-02/*` and `outputs/claude-followup-2026-10-21/OMNI_COMBAT.md`.
- **Vault:** `C:\Users\disha\AsurasPath\AsurasPath\00 - Maps of Content\03 - Combat, Bosses & Progression.md`. The linked combat notes under `05 - Outputs & Handoffs/combat-recovery-2026-11-02/` are mirrors of the repository files above. The vault holds no separate combat playtest notes beyond `PROJECT_STATE.md` lines and the mirrored November documents.
- **External sources** are linked where they are used.

---

## 0. Confirming the lead's reading of the current rules

| Lead's statement | Verdict | What the code does |
|---|---|---|
| Deflect window 100 ms from the press, 60 ms minimum under head injury, 200 ms recovery | **Confirmed** | `Posture.DeflectWindow 0.10`, `DeflectWindowMin 0.060`, `DeflectRecovery 0.20`. `isDeflectTimed` adds half a tick on each side, so the effective window is about 117 ms. |
| Spam within 300 ms shrinks the window by 0.55× per press, down to 30 ms | **Confirmed** | `(1 − DeflectSpamDecay 0.45)^chain`, `DeflectChainFloor 0.030`. A success resets the chain. |
| A whiffed press costs no stamina | **Confirmed** | `tryDeflect` spends nothing (`Costs.DeflectSuccess 0`). |
| A mistimed press guards for the whole Deflecting state and costs 12 stamina on contact | **Confirmed, with an addition** | `resolveHit` treats `Deflecting` as a guard (`Costs.DeflectMiss 12`). It also applies the full block posture and chip from `blockOutcome`. A mistimed press therefore costs exactly the same as a held block (`Costs.Block 12`). |
| "200 ms recovery" | **Correct to:** recovery is not a lockout | `ALLOWED.Deflecting` permits Light, Heavy, Block, Deflect and Move at once. The 200 ms only extends the guard. A whiffed press has no cost in time either. |
| Timed deflect: posture to the attacker (at least 8), +15 Qi, rally heal, 320 ms recoil | **Confirmed for melee contacts only** | The rally heal applies only if the defender has RecoverableHP inside the rally window, capped at 4 HP (`Rally.DeflectBonus`). **Area contacts** (`applyArea`: mob signatures such as TollThrust, boss hazards) get no minimum reflect, no recoil and no rally; the attacker takes posture only if the defender's weapon has `PostureReflect`. **Boss perilous deflects** (`applyBossAttack`) give posture ×2.5 onto the boss, with no recoil and no rally. |
| Held guard blocks every non-unblockable facing hit for stamina and chip | **Confirmed** | The stamina cost is a flat 12 for any move. The posture cost is the attacker's full posture ÷ `BlockPostureResistance`. A guarded Dao L1 costs the defender 9.9 posture. The same hit taken clean costs 4.95 posture (`HitScale 0.5`). |
| Dash and roll numbers, the 6 stamina cost, the decay and the 60% cancel | **Confirmed** | `Movement`, `Backdash`, `tryDash`. |
| A successful evade emits `Evade` and nothing else | **Confirmed** | `resolveHit` also writes `HitRegistry` before the Evade return, so that swing cannot hit the same defender later in its active frames. |
| Strike aim, 240°/s windup turn, commit 150 ms before the first active frame | **Confirmed** | `StrikeGeometry`, `InputController.AttackDirection`. **Addition:** an attack started from `Dashing` or from a guard ignores the sent aim and leaves along the body (`CharacterService.aimStrike`, lines 1016–1026). |
| Combo follow-ups redirect 0–24° | **Confirmed** | `aimStrike` turns from the last committed yaw at 240°/s × time since Recovery began, and the combo window is 100 ms. Light startups ≤ 150 ms add no windup budget (`windupBudget`). |
| Perilous Thrust and Cut deflectable with a deliberate press; other perilous kinds unblockable; Barrage and ShieldCharge blockable | **Confirmed** | `applyBossAttack`, `isPerilousDeflectTimed` (`PerilousDeflectChainMax 1`). **Addition:** a PerilousGrab whiffs on any target moving ≥ 24 studs/s on the ground (`CharacterService.resolveBossContact`), so sprinting (33.6 studs/s) beats a grab with no dodge at all. |
| Borrowed Force was never approved or built | **Confirmed** | There is no field in `Fighter` and no code path. `DESIGN_INTENT.md` §5 is a proposal only. |

**Conflicts between old notes and current code**
1. `TIMING_CONTRACT.md` §5.2 specifies a 1:1 parry token. The code deflects every distinct contact inside one window. This follows the creator's Stage 2 clarification (`DEFECT_LEDGER.md`, Stage 2 row 8). The code is the decision; §5.2 is out of date.
2. `DESIGN_INTENT.md` §3 lists "Deflecting (missed)" as a commitment with a 200 ms recovery. In code, a missed press commits to nothing except an extended guard (see the table above). This is the root of the mash problem in §3.
3. `TIMING_CONTRACT.md` §0 records that boss and AI area contacts get **no defender grace** and no press-anchored dodge. This still holds (`Service.ApplyBossAttack` queues with no `graceFor`; `ApplyArea` resolves at once). It matters for touch and high-ping players (§7).
4. Bosses and ordinary foes use two answer vocabularies:
   - Ordinary foes: `ThreatCode` marks (Deflect, Dodge, Clear) on perilous melee and signatures.
   - Bosses: `BossEncounterRules.classify` hint names (Double Jump, Deflect, Slide Dash, Bullet Jump, Air Glide, Evade).
   - Nothing maps one onto the other.

---

## 1. Distinct rewards

### Findings
- **Sloclap on Sifu** ([PlayStation Blog, Nov 2021](https://blog.playstation.com/2021/11/18/how-sifus-kung-fu-combat-works/)):
  - Blocking is the weak, costly default.
  - A parry unbalances the attacker and opens a counter.
  - Dodging buys space.
  - "Avoid" (ducking under or jumping over a strike) is the answer for heavies that cannot be parried.
  - Each answer has its own job. They are not ranked versions of one answer.
  - [Nintendo Life's interview](https://www.nintendolife.com/features/we-had-a-lot-to-learn-sloclap-talks-bringing-sifu-to-switch) names Sekiro as the source of their parry and structure system, and God Hand for crowd control and the avoid system.
- **Epic Fight** (`RESEARCH.md`, `ParryingSkill.java`, concept only, GPL): failed parries carry a growing penalty, and a success clears the re-arm.
- **Overgrowth** (`RESEARCH.md`, `aschar.as`, Apache-2.0): a press inside the recharge refreshes the recharge without opening a new window. Mashing therefore never chains windows.
- **Current split, read from the code.** Two asymmetries already exist; they were never named as design:
  - **Parry needs facing; i-frames do not.** `hit.Facing` gates deflect and guard (`FACING_DOT 0.15`). `isInvulnerable` ignores direction. Parry is the duel and string tool. Dodge is the flank and group tool.
  - **Parry ends a string; dodge only leaves it.** A deflect puts the attacker in `Blockstun` for 320 ms. An evade leaves the attacker free to continue its combo.
- **Where the split collapses today:**
  1. **Mashing costs nothing.** A mistimed press guards at block cost, and the next press is legal at once. Pressing guard repeatedly beats holding it: the same block outcome plus a ~30 ms window per press.
  2. **Dodging pays nothing beyond the escape.** No posture, no Qi, no stamina back. Repeated evades decay even when each one answered a real attack. A boss pulse train with intervals under 1.2 s, such as WorldTremor at 1.15 s, decays the second correct dodge by 18% distance and 25% i-frames.
  3. **A dodge cannot reach a punish.** A side dash covers 14 studs and a roll 11. Jian reach is 7.5. A lateral dodge out of a 5-stud standoff ends about 15 studs away. The attacker's recovery is then out of reach, unless the dodge goes forward and diagonally past the attacker.
  4. **Parry beats dodge even on dodge-shaped attacks.** A deflect recoils the attacker through `HyperArmor` (`resolveHit` never checks it), so the safest answer to a wide hyper-armoured heavy is still a parry.
  5. **The Deflect answer on area contacts pays nothing.** The TollThrust signature is marked Deflect, but `applyArea` gives the captain no posture unless the player's weapon has `PostureReflect`.
  6. **A light deflect pays little posture.** Most light deflects hit the 8-point floor: Jian defender vs Dao L1 is 9.9 × 0.6 × 1.35 × 0.6 = 4.8, raised to 8. Posture decays at 14/s after 0.9 s, so posture built across exchanges a few seconds apart mostly drains. `PROJECT_STATE.md` (5 Dec) records that Seln needs 11 clean deflects.

### Proposed reward table by attack class

| Attack class | Timed parry earns | Clean dodge earns (i-frames absorbed it, or the body left the volume) | Why the difference |
|---|---|---|---|
| Light, single or string link (deflectable, facing) | Reflected posture, floor raised 8 → 12. Attacker recoil 320 ms, ending the string. +15 Qi. Rally ≤ 4 HP. | Escape only. No refund (lights are not a dodge target). | Strings are parry territory. Dodging a light should not be farmable. |
| Heavy or running attack, no hyper armour | Reflected posture (about 15–25) and recoil: a guaranteed riposte. | Stamina refund 6. Dash chain reset. +5 Qi. The next hit on that attacker during this move's recovery counts as a counter-hit (×1.25 damage and posture). A rear hit adds the existing ×1.5 critical. | Both are good. Parry gives posture and a safe counter. Dodge gives damage and position. |
| Heavy or art **with hyper armour**, or any sweep ≥ 150° | Reflected posture only, **no recoil**: the armour holds and the swing continues. | As above. This is the best answer. | It gives the dodge a class it owns. A wide armoured swing cannot be outfaced. |
| Perilous Thrust or Cut (boss, deliberate press) | ×2.5 posture onto the boss (current). | Refund and chain reset. | No change. The parry already dominates by design here (Shen's lesson). |
| Grab | — | Refund and chain reset. | Grabs are dodge-only. |
| Area pulse or lingering hazard | — (guard or timed deflect only where `unblockable = false`) | Clearance. The refund applies only to the pulse whose i-frames absorbed it. | Leaving the area, not timing, is the answer. |
| **Group, attacker outside the front arc** | Not possible (no facing). | Full: i-frames are omnidirectional. | The group tool. |

What keeps parry from dominating:
- Mashing loses its windows (C1).
- Hyper-armoured and wide attacks give no recoil (C4).
- Parry needs facing.

What keeps dodge from dominating:
- The reward applies only on Heavy, Art, perilous and area contacts.
- The spam decay still applies to unearned dodges.
- Dodges never build posture, so a posture break still needs parries or hits.

---

## 2. Which attack wants which answer

### Findings
- Naughty Dog's GDC 2021 melee AI talk on *The Last of Us Part II* ([Game Developer report](https://gamedeveloper.com/design/how-naughty-dog-defined-melee-attacks-and-behaviors-in-i-the-last-of-us-part-ii-i-)) describes:
  - longer, more obvious tells than in earlier games;
  - per-attack markers for hit frames and tracking;
  - start conditions on range, facing and a clear line.
  - The answer comes from the attack's shape and tracking data, not from its name.
- `GuardRoster.Lessons` already names shapes (Thrust, Sweep, Grab, Lunge, FastString, Shockwave, Thrown), and `ThreatCode` has three marks. The data supports a shape rule. Two things are missing:
  - **Ordinary non-perilous moves publish no answer.** `meleeAnswer` returns nil unless `Unblockable`.
  - **Bosses use their own hint vocabulary.**

### Classification rule (apply in this order; the first match wins)

| # | Test on the attack's data | Class | ThreatCode mark |
|---|---|---|---|
| 1 | The hazard persists after impact (`Duration` > 0: Ritual, Gravity, Breath, a pillar Leap) | **Jump-clear / leave** | Clear |
| 2 | An expanding ring or ground pulse whose hit height is under jump clearance (Shockwave, a Leap landing, `waveHit` clearance) | **Jump-clear** | Clear |
| 3 | A grab (`PerilousGrab`) | **Dodge** | Dodge |
| 4 | A low sweep or tail (`PerilousSweep`, `Tail`, `Height` ≤ 8) | **Jump-clear**, dodge allowed | Clear |
| 5 | Unblockable and not deflectable, or a charge or projectile fan (`ShieldCharge`, `Barrage`) | **Dodge** (lateral, out of the lane) | Dodge |
| 6 | Arc ≥ 150°, or `HyperArmor` on a Heavy or Art | **Dodge** (go through on i-frames, punish the recovery) | Dodge |
| 7 | A delayed strike: visible windup ≥ 1.2 s with a hold, or an uneven pulse rhythm (`Pulses` with gaps ≥ 0.4 s) | **Parry** (an early dodge expires; this tests timing) | Deflect |
| 8 | A thrust lane (Arc ≤ 40° or a segment test) committed ≥ 0.25 s before contact | **Either.** Parry pays posture; a sidestep out of the lane leaves the attacker in recovery. | Deflect (higher reward) |
| 9 | Any other deflectable fan or light | **Parry** | Deflect (gold plate ring, as today) |

**Tracking and commit timing modify the class.** If the windup tracks until less than 150 ms before contact (`CommitLeadSeconds`), a sidestep cannot beat it. Rows 8–9 then become **parry, or a dodge on i-frames**, never a sidestep. The data already holds this: lights have no tracking after the press, and heavies track for 32–84°.

### Applied to `BossAttackCatalog` (a proposal for the encounter owners)

| Boss | Attack (kind) | Rule row | Proposed answer | Current hint (`classify`) | Note |
|---|---|---|---|---|---|
| Shen | FlowingJian (PerilousCut ×4, 0.65 s) | 9 | Deflect | Deflect | Each of the 4 deflects puts 24 × 2.5 = 60 posture on Shen. 240 matches phase 1 `PostureCapacity 240`. One perfect read breaks him. Open question Q3. |
| Shen | HesitantMoon (PerilousCut, 1.3 s windup) | 7 | Deflect | Deflect | Matches. |
| Shen | WheelOfHeaven (2 pulses, 0.38 s apart, 170°) | 6/7 | Deflect | Deflect | A 170° arc defeats a sidestep. Two pulses inside one dodge only work with the C2 chain reset. |
| Shen | PrayerBeads (Barrage, 7-shot fan) | 5 | Dodge (lateral), guard allowed | Evade | Matches. |
| Shen | AbbotSweep (PerilousSweep) | 4 | Clear | Double Jump | Map to Clear. |
| Chimera | BloodWave (Shockwave) | 2 | Clear | Air Glide | Map to Clear. |
| Chimera | GuandaoSkyfall (Leap, aerial, r 28) | 2 | Clear (leave the landing) | Air Glide | Map to Clear. |
| Chimera | CrimsonEmbrace (Grab) | 3 | Dodge | Slide Dash | Map to Dodge. |
| Chimera | RendingArc (3 pulses: 0, 0.42, 1.05 s) | 7 | Deflect | Deflect | The delayed third pulse is a good timing test. |
| Chimera | PhantomDrift (PerilousCut, lunge) | 9 | Deflect | Deflect | Matches. |
| Baize | MeteorPounce (Leap, pillar, 2.6 s) | 1 | Clear | Air Glide | Map to Clear. |
| Baize | FeralClaws (PerilousSweep) | 4 | Clear | Double Jump | Map to Clear. |
| Baize | RidgeMaw (Grab) | 3 | Dodge | Slide Dash | Map to Dodge. |
| Titan | WorldTremor (Shockwave ×2, 1.15 s) | 2 | Clear | Air Glide | The interval is under the 1.2 s spam window. With C2, a dodge also works. |
| Titan | CryptHand (Grab, r 22) | 3 | Dodge | Slide Dash | 22 studs is more than a 14-stud dash. The speed rule (≥ 24 studs/s) and the i-frames carry it. Check in Studio. |
| Titan | MagmaWake (Ritual, 4 s) | 1 | Clear | Air Glide | Map to Clear. |
| Wu | SoulSpears (Barrage) | 5 | Dodge | Evade | Matches. |
| Wu | StarlessSingularity (Gravity) | 1 | Clear | Bullet Jump | Map to Clear. |
| Wu | BloodflameRitual (Ritual) | 1 | Clear | Air Glide | Map to Clear. |
| Zhao | LightningSpear (PerilousThrust ×3, 0.7 s) | 8 | Deflect (a sidestep also works) | Deflect | Matches. |
| Zhao | ThunderQuickstep (ShieldCharge) | 5 | Dodge (lateral) | Evade | Matches. |
| Bull | IronCharge (ShieldCharge) | 5 | Dodge (lateral) | Evade | Matches. |
| Bull | ColossalHammer (Shockwave) | 2 | Clear | Air Glide | Map to Clear. |
| Wyrm | Orbit (Leap, orbit) | 2 | Clear | Air Glide | Map to Clear. |
| Wyrm | AzureTail (Tail, rear only) | 4 | Clear, or stay in front | Double Jump | Map to Clear. |
| Wyrm | WingSweep (PerilousSweep, gust) | 4 | Clear | Double Jump | Map to Clear. |
| Wyrm | DescendingThunder (7 strikes, 0.24 s apart) | 5 | Dodge by moving, not by i-frames | Air Glide | Strikes come faster than a dash and its cancel. Running is the answer. |
| Wyrm | StormVanish (no damage) | — | none | Air Glide | Should publish no mark. |
| Wyrm | HeavenlyBreathRun (Breath, 3 s sweep) | 1 | Clear (stay ahead of the sweep) | Air Glide | Map to Clear. |

### Applied to ordinary move sets (`WeaponSchema`, `WorldDefinitions.Mobs`)

| Foe (weapon) | Move | Rule row | Proposed answer |
|---|---|---|---|
| Monk, Sparring Phantom (Unarmed) | L1–L4, Heavy | 9 | Deflect |
| Monk, Sparring Phantom (Unarmed) | Art Sundering Qi Palm (unblockable, deflectable, hyper armour) | 9 (perilous) | Deflect (current). The opening tutorial teaches this. Keep. |
| Swordsman, Digger, Bandit, Deserter (Dao) | L1, L2, L4 (arc 60–90°) | 9 | Deflect |
| Swordsman, Digger, Bandit, Deserter (Dao) | L3 Whirling Butcher Cut (150°) | 6 | Dodge, deflect allowed. It is a light inside a string, so keep the plate gold and do not add a Dodge mark. |
| Swordsman, Digger, Bandit, Deserter (Dao) | Heavy Butcher's Moon Arc (110°, hyper armour) | 6 | **Dodge** (new `Answer`) |
| Swordsman, Digger, Bandit, Deserter (Dao) | Running Charging Tiger (7.5 lunge, 80°) | 8 | Either |
| Swordsman, Digger, Bandit, Deserter (Dao) | Art Crimson Gale (180°, hyper armour) | 6 | **Dodge** |
| Warden, Grave-Robber Captain, Toll Captain (Guandao) | L1, L2 (120°), L3 (30°) | 9 | Deflect |
| Warden, Grave-Robber Captain, Toll Captain (Guandao) | Heavy Green Dragon (160°, hyper armour) | 6 | **Dodge** |
| Warden, Grave-Robber Captain, Toll Captain (Guandao) | Running thrust (15°, 8 lunge) | 8 | Either |
| Warden, Grave-Robber Captain, Toll Captain (Guandao) | Art Cyclone (360°, unblockable, deflectable) | 9 (perilous) | Deflect (current) |
| Seln (Jian) | L1–L4 | 9 | Deflect (the FastString lesson) |
| Signatures | HollowToll | 2 | Clear (current) |
| Signatures | LowSweep | 4 | Clear. The current Dodge works, but a jump is the shape's answer (GuardRoster lesson "jump or dodge"). |
| Signatures | ThrownSalt | 5 | Dodge (current) |
| Signatures | TollThrust | 8 | Deflect (current). It needs C5 to pay a reward. |

---

## 3. Timing

### Findings
- **Window sizes elsewhere:**
  - Epic Fight's parry window defaults to 8 ticks at 20 Hz, 400 ms (`RESEARCH.md`).
  - Overgrowth's active block opens 0.2–0.4 s (`RESEARCH.md`).
  - Street Fighter 6's perfect parry is reported at about 2 frames, 33 ms, by third-party guides ([Destructoid](https://www.destructoid.com/street-fighter-6-guide-drive-parry-and-how-to-use-it/), [Prima](https://primagames.com/tips/street-fighter-6-season-3-perfect-parry-guide)). I found no official Capcom figure. It sits inside a parry that still guards, so a near miss costs little.
  - Our 100 ms (about 117 ms with tolerance) sits between a one-on-one fighting game and a forgiving action game. It is consistent with light startups of 83–150 ms at 1.4× tempo (`frame_table_stage2.md`).
- **Mashing at the current numbers.** Presses every 100 ms open windows of 100, 55, 30, 30 … ms. That covers about 30% of the timeline at block cost, so mashing beats holding. Perilous strikes already refuse chain ≥ 2. Ordinary strikes do not.
- **Repeated pulses.** Boss pulse intervals are 0.24–1.15 s. The dash spam window is 1.2 s, so an honest answer to every pulse decays.
- **Grace.** Player-vs-player and mob melee contacts wait up to G = min(ping/2 + 1 tick, 100 ms) for an in-flight press. Boss and area contacts do not.

### Recommended windows (60 Hz server, 1.4× tempo, ≤ 150 ms rewind)

| Item | Current | Proposed | Reason |
|---|---|---|---|
| Parry window | 100 ms + ½ tick each side | **Keep** | It already matches startups. Widening it to cover latency is banned (`DESIGN_INTENT.md` §7). |
| Early press (contact in the 200 ms tail) | Guard at block cost | **Keep**, and label it "EARLY" (C12) | Fair, and readable once labelled. |
| Late press (after t_c) | No effect. From light hitstun a press is legal after 100 ms. | **Keep** | No retroactive parries. |
| Failed-parry cost | None | **No windows after 2 consecutive failed presses within 300 ms** (C1). Stamina stays at block cost. | Removes mashing without punishing a single miss. |
| Re-arm | Immediate on success | **Keep** | Strings stay parryable link by link. |
| Multi-hit strings | Each contact needs its own press. Light-hitstun defend point at 100 ms. | **Keep** | — |
| Two contacts in one tick | One press deflects every facing contact (creator decision) | **Keep.** Grant Qi once per press, not per contact (part of C1). | Prevents doubling Qi against pairs. |
| Perilous strikes | Chain ≤ 1, window capped at 100 ms, no grace | **Add grace** (C8) | Touch and high ping (§7). |
| Mash protection | Perilous only | All strikes (C1), at chain ≤ 2 for ordinary and ≤ 1 for perilous | — |
| Dash i-frames | 0–100 ms; movement at grant (predicted locally) | **Keep** | — |
| Roll i-frames | 40–240 ms | **Keep** | The 40 ms delay is the roll's commitment. |
| Recovery and cancel | Dash 220 ms (cancel at 132); roll 360 ms (cancel at 216) | **Keep** | — |
| Chain decay | 18% distance and 25% i-frames per use within 1.2 s | **Keep, but reset the chain on an earned Evade** (C2) | Pulse trains stay answerable. Spam still decays. |
| Delayed attacks | No special rule | None needed | An early dodge's i-frames expire: the intended test. The delayed windup must show a visible hold pose (presentation). |
| Lingering hazards | Each pulse is an area contact; i-frames evade only the pulse they cover | **Keep.** Classify as Clear. | Leaving the hazard is the answer. |
| Repeated pulses faster than a dash cycle (< 0.35 s) | — | Classify as "Dodge by moving" | DescendingThunder (0.24 s). |

---

## 4. Directional commitment

### Findings
- **Windup turn (current).** 240°/s until 150 ms before the first active frame.
  - Lights (startup ≤ 150 ms) do not turn after the press.
  - Heavies turn by 32–40° (Unarmed, Jian, Dao), 56° (Guandao) or 84° (Odachi, BoneCleaver) (`OMNI_COMBAT.md` §3).
  - Committed swings never turn. A sidestep after the commit makes them whiff (`test_omni_combat`, 60 Hz circling simulation).
- **Combo links (current).** 0–24°, from time spent in Recovery.
- **The awkward part of the current rule.** From `Idle` the turn is free (`FREE.Idle`). A player who lets the combo window lapse can start a fresh L1 in any direction. A string gives up direction in exchange for continuing; it is not a cost that keeps play honest. `DESIGN_INTENT.md` §2 proposed 90°, 45° and 30° by family in November. T-MX-04 has been open since then.

### Decision proposed for T-MX-04
Give each combo link a turn budget at the press, set by weapon weight. Apply it once, from the last committed yaw toward the press aim. The existing windup rules then apply unchanged.

`LinkTurn = clamp(LinkTurnMax − LinkTurnPerWeight × weapon.Weight, LinkTurnMin, LinkTurnMax)`, with 90°, 15°/weight and 30°.

| Family (Weight) | Budget | 45° foe | 90° foe | 135° foe (outcome depends on the arc's half-width) |
|---|---|---|---|---|
| Unarmed (0) | 90° | hit | hit | L3 (60° arc) reaches 120°: whiff. Others whiff. |
| Jian (1.2) | 72° | hit | L2 (70° arc, half 35°) reaches 107°: hit. L1 and L4 thrusts reach 77°: whiff. | whiff |
| Dao (1.8) | 63° | hit | L1, L2, L3 (≥ 90° arcs) reach ≥ 108°: hit | L3 (150° arc) reaches 138°: hit. Others whiff. |
| Guandao (4.5) | 30° (floor) | L1, L2 hit | L1, L2 (120° arcs) reach 90°: hit at the edge | whiff |

I checked expansion family weights only through the clamp. The 30° floor covers any heavier family.

**What keeps it honest:**
1. The budget is spent at the press. Lights then have no windup tracking, so a foe who moves after the press still escapes.
2. The aim comes from lock or stick input only, with no auto-snap to the nearest foe.
3. The arc and sweep the server validates are the same ones the client draws (`AsuraStrike`).
4. Heavy weapons keep their wide arcs but turn little, so the swing's direction is still readable.

**Second gap:** attacks out of a `Dashing` cancel ignore the stick and leave along the body. An unlocked side dash followed by a light therefore swings wherever the body faced. Apply the same link budget from the dash heading (C7).

---

## 5. Multi-enemy pressure

### Findings
- **The token pattern.** A shared pool where each enemy takes a token before attacking and returns it afterwards is widely described:
  - [Game Developer, DOOM push-forward combat](https://www.gamedeveloper.com/design/cyber-demons-the-ai-of-doom-2016-);
  - the GDC 2018 talk ["Embracing Push Forward Combat in DOOM"](https://gdcvault.com/play/1024940/Embracing-Push-Forward-Combat-in);
  - the "battle circle" pattern ([Envato Tuts+](https://code.tutsplus.com/battle-circle-ai-let-your-player-feel-like-theyre-fighting-lots-of-enemies--gamedev-13535t)).
  - I could not confirm a token description in a primary id Software source. Treat the pattern as established practice, not an id quote.
- **Sloclap on many foes** ([PlayStation Blog](https://blog.playstation.com/2021/11/18/how-sifus-kung-fu-combat-works/)): fast target switching, crowd control and positioning keep many attackers fair.
- **What exists here:**
  - `MobSpacing` turns give one attack holder per target, held while its swing or its stagger lasts, plus `TurnGap` 0.8 s, never longer than `TurnMax` 3 s.
  - Waiting foes move to the target's front arc at 0.8 × reach (`AIService.decide`, lines 693–701).
  - Allies keep `AllyGap` 3.4 studs (`closeIn`).
  - Ordinary openers wait for `defendableAt`, so the target can answer.
  - Twin bosses space themselves (`BossRules.crowded`, `Bodies.flank`).
  - Perilous threats get a positional sound and a billboard mark (`ThreatMarks`).
- **What is missing:**
  1. **Bosses are outside the token** (`turn = if agent.Boss then nil`). A boss perilous and an add's light can land together.
  2. **The holder itself may stand behind the player.** It took the token where it stood, and nothing checks its angle to the target's facing. A rear hit then takes the ×1.5 critical (`resolveHit`, `critical`) and cannot be guarded.
  3. **No off-screen cue for ordinary attacks.** Plates and marks are billboards. Only perilous marks play sound. `AsuraTelegraph` is published for every class, but nothing draws it at the screen edge.
  4. **No stagger between a token release and the next opener beyond `TurnGap`.** That is adequate today (0.8 s) and needs no change.

### Proposed rules
- **R1.** A boss perilous telegraph holds its target's token from the warning until the impact plus `TurnGap`. Adds circle meanwhile (C11).
- **R2.** **Rear openers are announced.** An ordinary foe outside the target's front half-plane at plan time adds `RearLead` 0.2 s to its telegraph lead and plays the cue. Enemy-to-player rear hits do not take the ×1.5 critical. Player hits keep it, as the punish reward (C9).
- **R3.** **Edge mark.** Any hostile within 20 studs that publishes a telegraph while off screen gets a screen-edge chevron in its direction, coloured by class, from the warning time. This is client only and uses existing attributes (C10).

---

## 6. Feedback

### Findings
- [Nielsen Norman Group, response time limits](https://www.nngroup.com/articles/response-times-3-important-limits/): about 0.1 s reads as instant cause and effect.
- In this game the local defender sees a server-decided outcome at one-way latency + G + one frame.
  - The guard pose is predicted at the press (`PredictGuard`).
  - Parry and evade outcomes cannot be predicted safely.
  - **Sound must therefore carry the verdict**, and it must differ per outcome.
- **Current presentation:**
  - Hitstop (`CombatFeedback.HITSTOP`): Hit 40 ms, CounterHit 70, DeflectSpark 50, GuardBreak 60.
  - Callouts: "PARRY!", "BLOCKED", "GUARD BROKEN".
  - `Evade` produces a callout only while the player is still Dashing. `Whiff` names the nearest foe and the gap.
  - **No event separates a mistimed press from a held block, or a clipped dodge from a plain hit.**

### Required feedback per outcome

| Outcome | Event (current, or proposed tag) | Player must see | Player must hear | Budget after the outcome reaches the client |
|---|---|---|---|---|
| Timed parry | `DeflectSpark` | Spark at the contact point, attacker recoil pose, "PARRY!", attacker posture bar jump | Bright metallic ring, distinct from block | 1 frame. Hitstop 50 ms on both bodies (current). |
| Late or early press that only guarded | `Block` + tag `Early`/`Late` and the miss in ms (C12) | "BLOCKED", plus a small "EARLY" or "LATE" tag. The defender's posture pulse. | Dull block thud, not the ring | 1 frame, no hitstop |
| Held block | `Block` + tag `Held` | "BLOCKED" | Thud | 1 frame |
| Clean dodge | `Evade` + tag `Clean` | A brief afterimage on the defender at the contact instant. The attacker's committed arc (already drawn). The refund tick on the stamina bar (C2). | Air-cut whoosh | 1 frame, no hitstop |
| Dodge that clipped (hit while Dashing outside the i-frames) | `Hit` + tag `DodgeEarly`/`DodgeLate` (C12) | The hit reaction, plus "DODGE EARLY" or "LATE" | Normal hit sound | Same as hit |
| Hit taken | `Hit` / `CounterHit` | Flash on the struck body, and a directional damage wedge if the attacker was off screen | Impact | Hitstop 40 (70 for a counter) |
| Whiff | `Whiff` | The attacker's arc fades in 0.15 s (current). For the punisher: a highlight on the attacker during the counter-hit window (C3). | Light swish | 1 frame |
| Guard break | `GuardBreak` | "GUARD BROKEN", stagger | Crack | 60 ms hitstop |

Comfort settings: `ReducedFlashes` and `ReducedEffects` may remove sparks and flashes. The ring sound, the callout text and the hitstop must stay, so the verdict survives every comfort mode. `ReducedMotion` should drop the field-of-view punch but keep hitstop.

---

## 7. Accessibility and devices

### Findings
- **Touch.** Guard is an on-screen button that deflects on press and blocks while held (`InputController.Press`). Pressing on touch-down is right for timing; [XAG 107](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/107) advises activation on release only for UI controls. Dodge direction comes from the thumbstick, otherwise straight back.
- **Frame rate.** Phones at 30 fps stamp presses up to 33 ms late, a third of the window. Studio clients measured 23 fps (`DEFECT_LEDGER.md` #14).
- **Difficulty precedent.** Jedi: Fallen Order lets players change the parry timing window, damage and enemy aggression by difficulty at any time ([EA accessibility page](https://www.ea.com/games/starwars/jedi/news/star-wars-jedi-fallen-order-accessibility-features)).
- **XAG guidance.**
  - XAG 116 exempts core gameplay timing from its time-limit rules ([XAG 116](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/116)).
  - Difficulty options are XAG 108's subject ([XAG 108](https://learn.microsoft.com/vi-vn/gaming/accessibility/xbox-accessibility-guidelines/108)).
  - The Game Accessibility Guidelines entry linked from XAG 116 says not to make precise timing essential, and to offer alternatives ([GAG](http://gameaccessibilityguidelines.com/do-not-make-precise-timing-essential-to-gameplay-offer-alternatives-actions-that-can-be-carried-out-while-paused-or-a-skip-mechanism)).
- **Existing comfort settings:** ReducedEffects, ReducedMotion, ReducedFlashes and TextScale (`ComfortSettings.luau`, `ProfileSchema` `settings.comfort`). None of them changes timing.
- **`GetNetworkPing`.** Per DevForum reports, it can read 0 just after joining and excludes engine processing time ([DevForum](https://devforum.roblox.com/t/playergetnetworkping-lacks-documentation/1544599)). A grace derived from it may underestimate. The 100 ms cap bounds the error in the other direction.

### Rules that are unfair on touch (and high-ping players)
1. **No grace on boss and area contacts** (C8). A press that was on time on a phone at 120 ms ping loses to every perilous strike. A held or mashed guard does not have this problem, so the rule also pushes touch players toward the worse play. **This is the most unfair rule found.**
2. **The off-screen threat has no edge mark** (C10). A phone camera shows less of the arena.
3. **A guard press during your own windup feints** (`InputController.Press`). On a crowded touch layout, a stray tap during a heavy cancels it and costs 4 stamina. Consider requiring the Guard button's own press, not a slide onto it, on touch.
4. **Clear answers on touch.** The boss hint for Air Glide is "Jump Jump, hold Jump". The Clear class should also accept a lateral dodge out of the radius where the geometry allows it, so the answer never depends on a three-step touch input alone. This needs a Studio check per move.

**Not unfair:** C1's mash gate applies the same to every device. The `DuplicateWindow` of 33 ms already absorbs touch double-fires.

---

## 8. Change list

Sizes: S = data only; M = rule change; L = new state or packet field. "Worse for" names the encounter that could suffer.

| ID | Field or rule | Current | Proposed | Why | Worse for | Acceptance test (input → expected) | Size |
|---|---|---|---|---|---|---|---|
| C1 | `CombatRules.isDeflectTimed`; new `Posture.DeflectChainMax = 2`; Qi once per press | Any chain may deflect ordinary strikes (30 ms floor); Qi +15 per deflected contact | No deflect when `DeflectChain > DeflectChainMax` (ordinary) or > `PerilousDeflectChainMax` (perilous). `GainOnDeflect` at most once per press. | Mashing currently beats holding at no cost | Seln's fast string: a player who misses L1 and L2 within 300 ms only guards L3 | Offline: guard pressed every 100 ms against 20 Dao L1 contacts → 0 deflects after the second failed press, and the outcomes match a held guard. One timed press after a single miss → Deflected. Two attackers on one tick with one press → 2 DeflectSparks, Qi +15 once. | M |
| C2 | Evade branches in `resolveHit`, `applyArea`, `applyBossAttack`; new `Stamina.EvadeRefund 6`, `Qi.GainOnEvade 5` | Evade emits an event only | If the evaded move is Heavy, RunningAttack, WeaponArt, unblockable, area or boss: refund 6 stamina, set `DashChain = 0`, +5 Qi. Lights excluded. | Gives the dodge its own reward, and keeps pulse trains answerable | PvP: dodging a heavy refunds; check that roll spam against heavies cannot outlast stamina | Roll through Dao Heavy → `Evade`, net stamina 0, a second dodge within 1.2 s travels the full 14 studs. Roll through Dao L1 → no refund, the second dash travels 11.5 studs. WorldTremor: two correct dodges → both at full i-frames. | M |
| C3 | `resolveHit` counter rule; server-only fighter field `EvadedBy` (not packed) | Counter-hit only on Startup | A hit on a fighter in Recovery of a move that Evade'd against this attacker counts as CounterHit (×1.25 damage and posture) | Turns a dodge into a punish | Bosses with a long recovery melt faster: playtest Shen and the Twins | Roll Dao Heavy, then Jian L1 into its recovery → `CounterHit`, damage 8 × 1.25 (× 1.5 from the rear). An unrelated third fighter's hit → plain Hit. | M |
| C4 | `resolveHit` deflect branch | Recoil 320 ms on every deflect, hyper armour included | No recoil when `move.HyperArmor`. Posture still reflected. | Gives the dodge a class it owns; armour means armour | Warden, Captains (Guandao heavy) and Dao Art: parry no longer ends the swing. Also players' armoured heavies against AI deflects. | Deflect Dao Heavy → `DeflectSpark`, the attacker's State stays Active or Recovery (no Blockstun), attacker posture rises by about 19.7 (Jian defender). Deflect Dao L1 → Blockstun 320 ms (unchanged). | M |
| C5 | `CombatRules.applyArea` deflect branch | Attacker posture only via `PostureReflect`; no minimum, recoil or rally | Reflect `max(posture × DeflectReflectScale × DeflectEfficiency, DeflectMinimumReflect) + PostureReflect bonus`; rally bonus as in melee | The Deflect-marked TollThrust pays nothing today | Every non-unblockable area contact: check each signature | Deflect TollThrust (posture 36) with a Jian → the captain gains ≥ 29 posture (36 × 0.6 × 1.35). Before: 0. | S/M |
| C6 | `CombatSettings.Tracking`: `LinkTurnMax 90`, `LinkTurnPerWeight 15`, `LinkTurnMin 30`; `CharacterService.aimStrike` and `InputController.FaceAttack` mirror | Link turn 0–24° from time spent in Recovery | Link turn = the weight formula, applied once at the press | Decides T-MX-04 | Guandao strings keep 30°: check that heavy weapons still feel weighty, not stuck | T-MX-04 rows in §4: Jian L1 at X then L2 at Y, 45° → Hit; 90° → Hit (L2 arc); Jian L4 thrust at 90° → Whiff with record yaw = commit + 72°. Server and client yaw agree within 1°. | M |
| C7 | `CharacterService.aimStrike` from `Dashing` | Aim = body yaw | Aim = press aim, limited to the link budget from the dash heading | An unlocked dodge-to-punish goes where the stick points | Locked play is unchanged; check that an unlocked backdash followed by an attack cannot spin 180° | Unlocked side dash, then Light with the stick 60° toward a foe → swing yaw within the Jian budget of 72°, Hit. | M |
| C8 | `CharacterService.ApplyBossAttack`/`ApplyArea` → the same `graceFor` queue | No grace | `G = min(ping/2 + 1 tick, 100 ms)`, the same hold rule as melee | Touch and high-ping fairness | Feedback for boss hits delays by ≤ 100 ms. AI area waves move into the contact queue (Stage 4 note). | Simulated 80 ms one-way: a press 40 ms before Shen HesitantMoon contact on the client's clock → Deflected. Before: Hit. A press after t_c → Hit (no retroactive parry). | M |
| C9 | `AIService.decide`/`Telegraph.plan` (`Spacing.RearLead 0.2`); `resolveHit` critical gated by a `hit.Critical` flag from `CharacterService` | Rear openers lead like front ones; ×1.5 rear critical for any attacker | Add 0.2 s lead and cue for an opener behind the target; no rear critical for enemy attackers | Rear hits are currently the least readable and the most damaging | Groups get easier; Pair guards lose some threat | Seeded monk opener at 150° behind the player → warning-to-impact ≥ lead + 0.2 s, damage without ×1.5. Player hits a monk from behind → ×1.5 (unchanged). | M |
| C10 | Client `ThreatMarks`/`EnemyPlate`: edge chevron | Billboard only; sound for perilous only | Edge chevron for off-screen hostiles within 20 studs with an `AsuraTelegraph`, from the warning time; uses the existing ramp and photosensitivity cap | Off-camera cue | Screen clutter in large fights: cap at 3 chevrons | A foe behind the camera starts Dao L1 → chevron visible on the matching edge before impact. On screen → none. | M (client) |
| C11 | `AIService` turns: bosses join the token | Bosses ignore tokens | A boss perilous warning holds the target's token until impact + `TurnGap` | A boss perilous and an add never land together | Boss fights with adds feel quieter; tune `TurnGap` per fight | A boss with one add: the add queues no opener between the boss's perilous warning and impact + 0.8 s. | M |
| C12 | `emit` region string for `Block`/`Evade`/`Hit`; `CombatCallouts` | No timing tag | Tags `Early`/`Late`/`Held` on Block, `Clean` on Evade, `DodgeEarly`/`DodgeLate` on Hit while Dashing, with the miss in ms | The player sees why | None in rules. Check that event transport keeps the region string for non-Hit kinds (else this becomes L). | A press 150 ms before contact → Block tagged Early (150 ms) → "EARLY" callout. A dash 120 ms before a Dao Heavy contact → Hit tagged DodgeEarly. | M (L if the packet needs a field) |
| C13 | `Posture.DeflectMinimumReflect` | 8 | 12 | Light parries currently lose to posture decay | Seln breaks in about 8 deflects, not 11. PvP posture pressure rises. | Jian defender deflects Dao L1 → the attacker gains 12 posture. Monk (80) breaks after 7 consecutive deflects within the decay delay. | S |
| C14 | `WeaponSchema` `Answer = "Dodge"` on Dao_Heavy, Dao_Art, Guandao_Heavy; `AIService.meleeAnswer` publishes an explicit `Answer` on non-unblockable moves | Answer only on unblockable moves | Dodge mark on these moves | Ties the classification to the HUD | More marks on screen: the photosensitivity cap already applies | A swordsman starts Butcher's Moon Arc → `ThreatAnswer = Dodge` during Startup, cleared after Active. | S |
| C15 | `BossEncounterRules`: `Rules.answer(kind)` → ThreatCode | Two vocabularies | Map kinds to Deflect, Dodge or Clear as in §2; keep the counter names as hint text | One visual language for bosses and foes | None | Each catalog kind returns the §2 answer; boss telegraphs set `ThreatAnswer`. | S/M |
| C16 (optional) | Lock-on lateral dodge follows an arc at the current radius, capped at 100° of travel | Straight-line dodge | Orbit dodge that ends on the flank inside weapon reach | A dodge that reaches a punish without a manual diagonal | Every locked fight; prediction and correction code | Locked at 5 studs, side dash → ends ≥ 60° round the target, ≤ 7.5 studs away; the server distance check passes. | L |

---

## 9. Recommended first complete exchange

**Player Jian vs Unrelieved Guard** (`CursedSwordsman`: Dao, scale 1.2, posture 110, `DeflectChance 0.4`, `ReactionTime 0.22`). It has a fast light string, a wide hyper-armoured heavy and a recompose retreat, so each answer has a clear best moment. Assume C1–C5, C13 and C14.

| Their action | Best answer | Why it is best | Opening and timing (current frame data) |
|---|---|---|---|
| Dao L1 → L2 (gold plate ring; 100 ms startup each) | **Parry** the first link, by reading his step-in | Parry ends the string: 320 ms recoil. A dodge only leaves it. | Riposte: Jian L1 (100 ms startup) lands at about +100–133 ms inside the 320 ms recoil. Attacker posture +12 (C13), +3.6 from the hit. |
| Butcher's Moon Arc (Dodge mark, ≥ 250 ms telegraph, 110°, hyper armour, 317 ms recovery) | **Dodge**: a roll forward and diagonal past his lead shoulder | Parrying gives posture but no recoil (C4). Guarding costs 28.6 posture and 12 stamina. | Roll pressed about 100 ms before contact (i-frames 40–240 ms) → cancel at 216 ms, Jian L1 lands about 316 ms after the press. His recovery ends about 384 ms after contact. That is a counter-hit (C3), from behind for ×1.5. Stamina refunded (C2). |
| Recompose (posture near `PostureGuard`: he dashes back and strafes for 1.2–2.0 s) | **Strike**: sprint, then Swallow Skims Water (running attack, 7-stud lunge) | His dash ends with no i-frames, and posture decay waits 0.9 s after the last gain. | Running attack, 183 ms startup. Catch him inside the decay delay. If posture breaks, Heavy → Deathblow. |

**Mixed three-beat sequence (a repeatable Studio script):**
1. He opens L1. The player taps guard on contact → `DeflectSpark` → Jian L1 riposte → `Hit`.
2. He opens Butcher's Moon Arc. The player rolls diagonally through → `Evade` (Clean) → L1, L2 into his recovery → `CounterHit` ×2.
3. He dashes back to recompose. The player sprints, then attacks → running attack `Hit` before his posture decays → if broken, Deathblow.

**Pass criteria:**
- Each beat's best answer gives a measurably better result than the other two in a seeded probe:
  - posture delta;
  - damage dealt;
  - the defender's stamina.
- The player can name why after one viewing, from the callouts and sounds in §6.

**Second weapon (follow-up, per the master prompt):** Guandao vs Toll Captain.
- TollThrust: parry (C5) or sidestep the lane.
- Green Dragon Reaping: dodge.
- Light strings: parry.

---

## 10. Open questions for a human playtest

1. **The mash gate (C1).** Is a chain limit of 2 forgiving enough on touch at 30 fps, or should it be 3?
2. **The link budget (C6).** Do 72° (Jian) and 30° (Guandao) let a player switch to a flanker naturally, without strings turning into a spin attack?
3. **Shen FlowingJian.** Four deflects × 60 posture equals his phase-1 capacity of 240. Is one perfect read meant to break him? Decide before C2 and C3 make dodging him rewarding too.
4. **Armour and parry (C4).** Do armoured heavies with no recoil feel fair, or does it feel like the parry "didn't work"? The feedback in §6 has to sell it.
5. **The dodge reward (C2).** Does a +6 stamina refund make roll-through spam against heavy users too strong in Colosseum duels?
6. **Dodge distance.** Does a 14-stud dash read as "escape only" even with the diagonal roll? That decides whether C16 is needed.
7. **Rear attacks (C9).** With the critical removed for enemies, do group fights stay threatening enough? Recheck the open question in `OMNI_COMBAT.md` §5 about two Twins with 120–160° arcs.
8. **A timing assist.** Should there be a PvE-only deflect assist (+25 ms, never in Colosseum), following the Fallen Order precedent? It needs a creator decision: it touches `settings.comfort` in the profile schema, and the server must read it.
9. **Feedback latency.** At 100–200 ms RTT, does the parry verdict sound arrive soon enough to feel caused by the press? Measure press to ring sound on a phone.

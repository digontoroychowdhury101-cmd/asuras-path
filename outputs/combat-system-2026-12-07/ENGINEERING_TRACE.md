# Combat engineering trace: strikes, parries and dodges (7 Dec 2026)

Branch `claude/combat-systems-8be57a` at 82d434b. This is a read-only trace; no source was changed. Paths are relative to the worktree root.

Evidence is labelled by type:
- **Static**: read from the code.
- **Probe**: a scratch Luau run against the real `CombatRules` (scripts kept outside the repo).
- **Local regression**: the existing suites.

None of this is Studio, two-client, latency or human-feel evidence.

Prior notes were checked against the current code:
- `outputs/claude-followup-2026-10-21/OMNI_COMBAT.md`
- `outputs/combat-recovery-2026-11-02/{TIMING_CONTRACT,DESIGN_INTENT,DEFECT_LEDGER}.md`

The Obsidian vault copies of these notes are mirrors of the same files.

---

## 1. State and timing diagram

All seconds are real time at the 1.4× tempo and the 60 Hz tick (`src/shared/CombatSettings.luau:25-28`). Frame data is authored at baseline and scaled by `Tempo.scaleFrames`, with a telegraph floor of 5 frames for lights and 13 frames for heavies and weapon arts (`src/simulation/Tempo.luau:36-39`, `src/simulation/WeaponSchema.luau:138-161`).

```
                 press (client stamp, rewound <=150 ms)   receipt -> InputBuffer (lifetime 100 ms from receipt,
                                                            dies 250 ms after the press; priority Deflect 100 > Roll 85
                                                            > Dash 80 > Art 70 > Heavy 60 > Running 55 > Light 40)
                                                            CombatSettings.luau:267-287, InputBuffer.luau:132-139
                                    |
 Idle --Light/Heavy/Art--> STARTUP ----------> ACTIVE ---------> RECOVERY ------------------> Idle
   |                        |  turn 240 deg/s    | no turn          | Deflect/Block always
   |                        |  until startup-150 | sweep each tick  | combo Light/Heavy within ComboWindow
   |                        |  ms, then locked   | 1 contact per    | Roll/Dash/Art after CancelFrame
   |                        |  feint (Heavy/Art) | defender (Hit-   | turn 240 deg/s
   |                        |  <=150 ms, 4 sta   | Registry)        |
   |                        |  counter-hit x1.25 if struck here (no armour)
   |
   +--Guard press--> DEFLECTING (window W = 100 ms from press, then 200 ms recovery = 300 ms state)
   |                   contact at press+[0..W] (+/- half tick)  -> DEFLECTED: 0 stamina, +15 Qi, attacker
   |                                                              posture, attacker -> Blockstun 320 ms
   |                   contact at press+(W..300 ms]              -> treated as GUARD: Block result, 12 stamina
   |                   re-press within 300 ms: W *= 0.55^chain (floor 30 ms); a perilous strike needs chain <= 1
   |                   Light/Heavy/Block/Deflect/Move allowed from Deflecting (MoveSchema.luau:146)
   |
   +--Guard held--> BLOCKING (no upkeep cost; 12 stamina + full posture per blocked hit; chip = Base x GuardChip)
   |                   -> BLOCKSTUN 180 ms -> Blocking/Idle; stamina at 0 -> GUARDBROKEN 1.4 s
   |
   +--Roll/Dash--> DASHING  Roll: 11 studs, 360 ms, i-frames 40-240 ms, 6 stamina
   |                        Dash: 14 studs, 220 ms, i-frames 0-100 ms,  6 stamina
   |                        cancel to Light/Heavy/Running/Deflect/Block at 0.6 x duration (216 / 132 ms)
   |                        no recovery after the duration; repeats within 1.2 s: -18 % distance, -25 % i-frames each
   |
 hit taken: HITSTUN light 280 ms (Deflect/Block allowed after 100 ms) / heavy 480 ms; area hits always 480 ms
 posture full: STANCEBROKEN 2.5 s -> Deathblow (range 5, 60 % max HP)
```

### Resolved move data

Probe through `WeaponSchema`, in milliseconds. "turn" is the windup re-aim budget, `240°/s × max(0, startup − 150 ms)`.

| Move | Startup | Active | Recovery | Combo window | Cancel from swing start | Turn | Arc / reach / lunge | Flags |
|---|---|---|---|---|---|---|---|---|
| Unarmed L1–L4 | 83–100 | 33–50 | 117–183 | 83–100 | 183–250 | 0° | 20–60° / 4–4.5 | — |
| Unarmed Heavy | 283 | 50 | 283 | 0 | 500 | 32° | 30° / 4.2 / 3 | — |
| Unarmed Art | 233 | 50 | 317 | 0 | 500 | 20° | 25° / 5 / 2.5 | **Unblockable, perilous**, HyperArmor |
| Jian L1 / L4 | 100 / 133 | 33 / 50 | 150 / 217 | 100 / 0 | 200 / 300 | 0° | 10° / 7.5–8.5 | — |
| Jian Heavy | 317 | 50 | 317 | 0 | 550 | 40° | 12° / 9 / 3.5 | — |
| Jian Art | 233 | 150 | 333 | 0 | 617 | 20° | 30° / 8 | one contact per target |
| Dao L1–L4 | 100–150 | 50–67 | 150–233 | 100 | 233–350 | 0° | 60–150° / 6.8–7.2 | — |
| Dao Heavy | 317 | 67 | 317 | 0 | 583 | 40° | 110° / 7.5 | HyperArmor |
| Guandao L1–L3 | 150–183 | 67 | 183–267 | 100 | 317–400 | 0–8° | 30–120° / 10.5–11 | — |
| Guandao Heavy | 383 | 67 | 383 | 0 | 717 | 56° | 160° / 12 | HyperArmor |
| Guandao Art | 317 | 183 | 400 | 0 | 817 | 40° | 360° / 11.5 | **Unblockable, perilous**, HyperArmor |
| Odachi L1–L3 | 250 | 50 | 333 | 100 | 417 | 24° | 85° / 13 | HyperArmor on lights |
| Expansion weapons (Odachi, TwinDaggers, ChainScythe, WarFan, Catalyst, Prayer, Cleaver, HPGuandao) | lights 83–250 | | | | | | | Running and Art copy the Heavy row exactly; none is Unblockable (`src/simulation/WeaponExpansion.luau:9,58`) |
| IronBullMaul (boss) | 167–517 | | | | | 4–88° | | Heavy has HyperArmor |

### Other numbers

- **Stamina:** max 100, regen 32/s after 0.45 s, and half that while guarding. Light costs 3–4, Heavy 8–10, Art 10–14 plus 35–50 Qi, Roll/Dash 6, Block 12, missed deflect 12, successful deflect 0, feint 4 (`CombatSettings.luau:110-135`).
- **Posture:** max 100, decays 14/s after 0.9 s. A hit adds 0.5 × move posture. A held block adds full posture divided by BlockPostureResistance. A successful deflect adds `posture × DeflectVulnerability × DeflectEfficiency × 0.6` to the attacker (minimum 8) and `0.35 × posture / DeflectEfficiency` to the defender (`WeaponSchema.luau:657-666`).
- **Damage modifiers:** a hit on a defender who is not facing the attacker multiplies damage by the weapon's CriticalMultiplier (default 1.5) and cannot be guarded (`src/simulation/CombatRules.luau:1457`; facing dot ≥ 0.15, about ±81°, `src/server/CharacterService.luau:138`).
- **Lag compensation:** 30-frame history, rewind at most 150 ms (`src/server/LagCompensation.luau:28-30`). Defender grace is `min(ping/2 + 1 tick, 100 ms)` for player defenders only (`CharacterService.luau:1256, 1274-1280`).

---

## 2. Answers

### Q1. State and timing

**States and transitions.**
- There are 16 states (`src/simulation/MoveSchema.luau:83-100`).
- Allowed actions per state: `ALLOWED` (`:141-158`). Actions unlocked by the combo window: `COMBO_UNLOCKS` (`:161-163`). Actions unlocked by a cancel window: `CANCEL_UNLOCKS` (`:165-171`). Transition graph: `:173-190`.
- Eligibility is decided by `Schema.canAct` (`:438-508`).
- The `Startup` row of `CANCEL_UNLOCKS` (Deflect/Roll/Dash) is dead. `Rules.cancelWindowOpen` returns false for Startup (`CombatRules.luau:569-579`), so a windup can only be left by a feint.

**Authored data.**
- Frames: `WeaponSchema.luau` (lights at `:302-335` and similar), resolved at `:138-161`.
- Stun, deflect and dodge numbers: `CombatSettings.luau:86-108, 148-162, 184-192, 227-248`.
- Turn rules: `CombatSettings.luau:252-265`.

**Server enforcement.**
- Fixed 60 Hz `step()` (`CharacterService.luau:1572-1672`).
- `Rules.step`/`expire` advance Startup→Active→Recovery on exact boundaries (`CombatRules.luau:765-812, 891-923`).
- Attack start: `tryAttack` (`:941-962`). Deflect: `tryDeflect` (`:987-1012`). Guard: `setGuard` (`:1022-1044`). Dodge: `tryDash` (`:1075-1113`).
- Contacts: `resolveHit` (`:1358-1521`).

**Client prediction.**
- `LocalPrediction` predicts Light and Heavy openers, light combo links, and Dash/Roll with real movement through a LinearVelocity drive (`src/simulation/LocalPrediction.luau:84-180`; `src/client/Controllers/WorldStateController.luau:784-807`).
- Guard is predicted as a pose only.
- WeaponArt, Deflect and Feint are not predicted (`src/client/Controllers/InputController.luau:662`).

**Reconciliation.**
- A prediction is confirmed when a snapshot carries the matching `IntentSeq` (`CombatRules.luau:1645-1656, 1718`), or when an `AsuraIntent` record says "Executed" (`CharacterService.luau:956-967`).
- Any other terminal status, or 0.5 s with no confirmation, rolls the prediction back. The clip stops, and a dash takes back only its own travel (`WorldStateController.luau:167-189, 641-713`).
- The facing written by `FaceAttack` is never undone (`InputController.luau:446-460`).

### Q2. Omnidirectional strikes

**Aim precedence.** Set on the client in `InputController.AttackDirection` (`InputController.luau:424-442`):
1. Lock target, if any.
2. Otherwise the move input (`Humanoid.MoveDirection`).
3. Otherwise the camera look (keyboard) or the body's facing (gamepad and touch).

With lock on, the move input is ignored for attacks: every swing goes at the locked target. The server never learns the lock target. The intent carries only `seq/action/time/variant/x/z/held` (`CharacterService.luau:164-172`).

**Server aim and commit.**
- `aimStrike` takes the sent `x,z` (`CharacterService.luau:1016-1026`).
- **Combo follow-up:** the swing turns from the last committed yaw by at most 240°/s × the time since that swing's recovery began (about 30° for a light link).
- **Swing out of a guard:** the swing goes where the body faces, and the sent direction is ignored (`:1021-1024`).
- `commitStrike` fixes the yaw at the first active frame: the aim, plus the body's turn clamped to `windupBudget` (`:1199-1219`; `src/simulation/StrikeGeometry.luau:94-117`).
- Lights have a budget of 0°. Heavies have 32–88° (table above).
- The sweep uses that committed frame even if the root spins afterwards (`CharacterService.luau:385-391, 1320`).

**Steering returns** in Recovery, at 240°/s (`StrikeGeometry.luau:101-110`).

**Who turns the player's body.** Client only:
- `FaceAttack`, when an attack is sent, at the shared rate in Recovery, otherwise instantly (`InputController.luau:446-460`).
- `CameraController`, every frame while locked (`src/client/Controllers/CameraController.luau:487-496`).
- `Humanoid.AutoRotate`, only in Idle and RestingAtShrine while unlocked (`:497-501`).

So an unlocked player in Blocking, Deflecting, Blockstun or Recovery cannot turn at all, although the server rule allows 240°/s there (`StrikeGeometry.luau:106-107`).

**Do footwork, animation, trail and sweep agree?**
- **Footwork:** `Lunge` never moves the body. It only lengthens the sweep by `0.35 × Lunge × progress` (`StrikeGeometry.luau:42`). Body speed during a swing is 0.35× (Startup) and 0.25× (Active) walk speed along whatever the stick says (`CombatRules.luau:290-307`).
- **Clip choice:** one clip per move slot, with no direction variants (`src/client/Controllers/FighterAnimations.luau:68-76`). Only dodges have Forward/Left/Right/Back clips (`:459-469`).
- **Generic sweep:** it always runs left to right (`StrikeGeometry.luau:44-45`). Baked moves use the clip's own blade path (`CharacterService.luau:367-376, 1210`).
- **Trail before the strike record arrives:** until `AsuraStrike` arrives, `WeaponTrails` draws at the body's current facing (`src/client/Controllers/WeaponTrails.luau:174-176`).
- **Stale turn clock when locked:** `CameraController` turns a locked body with `snapshot.StateElapsed` uncorrected for snapshot age (`CameraController.luau:491`). The body can keep turning about one snapshot interval plus latency after the server has committed. `FighterAnimations` does correct the age (`FighterAnimations.luau:497`).
- **Verdict:** forward, back, lateral and diagonal strikes are equally valid on the server. Visually they are the same forward clip, played toward the committed yaw.

**Edge cases.**

| Case | Behaviour |
|---|---|
| Target change | Lock switches by screen side with a 0.25 s cooldown (`CameraController.luau:255-310`). The next press aims at the new target. A swing already in windup keeps its aim within its budget. |
| Enemy crossing behind | A light cannot follow (0° budget). A heavy follows by at most its budget and whiffs past that (test `tools/test_omni_combat.luau:280`). |
| Walls | The sweep is a capsule against rewound hurtboxes, with no world occlusion check (`CharacterService.luau:1338`; `LagCompensation.queryHit`), so a blade can pass through thin walls. Lock-on has no line-of-sight check (`CameraController.luau:203-252`). Both unverified in Studio. |
| Slopes | The sweep is at root height +0.6 in root space (`StrikeGeometry.luau:46`). It is not projected onto the slope, so a target on a steep incline can sit above or below a thrust. |
| Multiple targets | The sweep hits every hostile it crosses, once each per swing (`CharacterService.luau:1336-1356`). |
| Locked target dies, goes past 80 studs, or streams out | The lock drops (`CameraController.luau:454-459`). It does not come back when the target streams back in. The lock persists through your own KO and respawn (`:132-141`). |

### Q3. Parry

**Eligibility.** All of these must hold (`CombatRules.luau:1384`, `:1337-1352`):
- The defender faces the attacker at the rewound instant (`CharacterService.luau:1232-1240, 1346`).
- The move has `Deflectable` set; every weapon move does.
- `t_c − pressedAt` is in `[−½ tick, W + ½ tick]`. The press is rewound by up to 150 ms and clamped to the server tick grid (`CharacterService.luau:1163`; `Tempo.luau:102-106`).
- For an `Unblockable` move, `DeflectChain` must also be ≤ 1.

**Cases.**

| Case | Result |
|---|---|
| Held guard | Blocked: 12 stamina, full posture, chip `Base × GuardChip` (`CombatRules.luau:1409-1439`; `WeaponSchema.luau:669-681`). |
| Early press (100–300 ms before contact) | Still in `Deflecting`, which is counted as guard. The result is **Blocked at 12 stamina, the same as a held block**. Probe: a press 150 ms early gives Blocked and costs 12, and a held guard gives Blocked and costs 12. |
| Late press (after t_c) | Never deflects. A player defender's contact is held for the grace so that a press stamped at or before t_c can still count (`CharacterService.luau:1370-1398`). |
| Failed parry | A Block is emitted, so the client cannot tell it from a held block. Nothing marks "early" or "late". |
| Re-arm | A press inside 300 ms of the last one multiplies the window by 0.55 per chain step, down to a 30 ms floor (`CombatRules.luau:997-1004`). A success resets the chain (`:1390-1391`). `Deflect` is legal again from `Deflecting` (`MoveSchema.luau:146`). |
| Multi-hit strings | Each link is a separate move, so each needs its own press, but one press covers every contact inside its window. A multi-frame art such as Jian Art (150 ms active) touches each defender once per swing (HitRegistry, `CharacterService.luau:1337-1340`). |
| Two contacts in one tick | Both are deflected by one press. Probe: two attackers on the same tick gave Deflected and Deflected, and contacts 60 ms apart gave Deflected and Deflected. This is a recorded creator decision (TIMING_CONTRACT §5.2 row, line 31), reversing the 1:1 parry token proposed at `:80-84`. |
| Perilous / unblockable | A deliberate press (chain ≤ 1) deflects it. A guard or a mistimed deflect shatters the guard, and the strike then lands as a hit (`CombatRules.luau:1440-1447, 1509-1512`). |
| Boss perilous | Cut and Thrust use the same press rule, capped at the 100 ms baseline window (`:1245-1255`). |
| Other boss and area attacks | `applyArea` uses plain `isDeflectTimed` (`:1197`). A deflect gives the source no posture beyond the defender weapon's `PostureReflect` (0 for most weapons) and does not reset the chain (`:1197-1204`). A press outside the window is not treated as guard there: only Blocking/Blockstun guard (`:1205`), so the attack lands as a hit. |

**What an earned parry gives** (`CombatRules.luau:1383-1406`):
- The attacker takes `max(reflect, 8)` posture, which varies by move through `DeflectVulnerability` (0.5–0.95).
- The attacker goes to Blockstun for 320 ms.
- The defender gains +15 Qi and +4 rally HP while rally is active.
- Against bosses, a perilous deflect gives the boss `2.5 × posture` and no recoil (`:1249`).

**The punish window does not exist in practice.** Deflect recoil is the state `Blockstun`, and `resolveHit` counts `Blockstun` as guarding (`CombatRules.luau:1404, 1410`). `Blockstun` also allows Deflect and Block (`MoveSchema.luau:148`). Probe: Jian deflects a Jian L1 and counters at once; the counter contacts 117 ms later while the attacker is still in recoil, and resolves as **Blocked**. `DESIGN_INTENT.md:14` assumes a "guaranteed punish". No test covers parry→counter: `T-MX-02` is specified but absent from `tools/`.

**Can mashing dominate?**
- **Ordinary attacks: yes.** A guard tap is press-deflect plus a held block (`InputController.luau:478-490`). Tapping at about 0.31 s or slower keeps chain 0 and the full 100 ms window. Every contact that misses the window is still a Block at the same stamina as holding. Probe at a 0.31 s cadence across 31 phases: 9 Deflected, 17 Blocked, 5 Hit (gaps between states). `test_perilous_guard.luau:208-209` accepts this as intended for ordinary strikes.
- **Perilous: no.** Mashing fails because a mistimed press shatters the guard.

### Q4. Dodge

**Direction.**
- The client sends the move input, or straight back from the camera if there is none. Lock is ignored (`InputController.luau:410-420`).
- The server normalises it. A zero vector moves an enemy backwards (`CombatRules.luau:1098-1100`; `CharacterService.luau:1005-1008`).

**Movement.**
- Players move themselves: the client drives the replicated grant with a LinearVelocity drive (`CharacterService.luau:1001-1004`; `WorldStateController.luau:784-807`).
- No server-side movement or position limit was found in `CharacterService` (unverified elsewhere).
- Walls stop the drive. Nothing stops at a ledge or arena edge, so a dodge off a ledge falls.

**Invulnerability window.**
- Roll: 40–240 ms. Dash: 0–100 ms. Both are counted from the server grant, not the press (`CombatRules.luau:1104-1108`).
- For a melee contact held in grace, `dashCovers` re-anchors the window to the press (`:1309-1316`). Boss and area contacts do not.

**Cost and recovery.**
- 6 stamina (`CombatSettings.luau:123-124`).
- There is no recovery: Dashing ends in Idle (`CombatRules.luau:805-807`), and attacks are allowed from 0.6 × duration (`MoveSchema.luau:168`).

**Chaining.**
- Dashing cannot cancel into another dodge (`MoveSchema.luau:168`), so chains wait for the full duration.
- Probe, five rolls each started one tick after the previous ended:

  | Roll | Distance | I-frames |
  |---|---|---|
  | 1 | 11 | 40–240 ms |
  | 2 | 9 | 40–190 ms |
  | 3 | 7 | 40–140 ms |
  | 4 | 5 | 40–90 ms |
  | 5 | 4.95 | none |

- Dodges cannot skip a swing's commitment: a dodge is only allowed out of Recovery after `CancelFrame`, and never out of Startup or Active.

**Delayed attacks, hazards and pulses** against a dodging player:
- Boss pulses are checked at the pulse tick with `isInvulnerable(now)`.
- Zone hazards re-hit every 0.8 s for their whole duration (`src/server/Services/BossHazards.luau:80`).
- Rings hit once.
- The hit key is consumed before resolution, so an evaded ring cannot hit again (`BossHazards.luau:36-39`).

### Q5. Shared rules

**Buffer.** Covered in the §1 diagram. Repeated presses within 33 ms refresh rather than stack (`InputBuffer.luau:211-226`). One action starts per tick; lower-priority entries are marked outranked (`CharacterService.luau:1186-1190`).

**Cancels.** The `ALLOWED` / `COMBO_UNLOCKS` / `CANCEL_UNLOCKS` tables in MoveSchema (Q1).

**Same-tick order** (`CharacterService.luau:1611-1653`):
1. Step listeners (AI, boss schedulers).
2. Every fighter's timers and buffered intents (closing active windows wait).
3. Held contacts settle.
4. Every active sweep runs against defender state at t_c.
5. Contacts are held in grace or resolved.
6. Queued boss contacts resolve.
7. Closing fighters step.

A deflect pressed for the impact tick therefore counts. Mutual strikes trade (TIMING_CONTRACT §4).

**Accepted latency.**
- The press is rewound by at most `min(150 ms, ping + 1/30 s + 1 tick)` (`LagCompensation.luau:166-170`).
- The sweep rewinds the defender to the attacker's view.
- Facing is read at that same rewound instant.
- The defender's grace is capped at 100 ms.
- Boss contacts get none of the above: present-time facing, no grace, no press anchor (`CharacterService.luau:2068-2091`; `CombatRules.luau:1193`). This is recorded as intended by test `G-07` (`tools/test_stage2_closure.luau`).

**Defence-eligibility data.**

| Source | Where eligibility lives | Who sets what |
|---|---|---|
| Weapon moves | `Deflectable`, `Unblockable`, `Answer` (`WeaponSchema.luau:58-60`) | All are Deflectable. Only Unarmed Art and Guandao Art are Unblockable with Answer "Deflect" (`:356, :567`). |
| Mob signature waves | `Unblockable` / `Answer` set in `WorldDefinitions.luau` (`:478, 521, 530, 597, 861, 867`) | — |
| Boss attacks | The `kind` string alone, via `applyBossAttack` (`CombatRules.luau:1256`). The catalog's `Unblockable` field is never read at runtime (`src/shared/BossAttackCatalog.luau:12`). | PerilousCut and PerilousThrust: perilous-deflect or dodge. Barrage and ShieldCharge: deflect, block or dodge. Every other kind (Sweep, Tail, Grab, Shockwave, Leap, Ritual, Breath, Gravity): dodge, jump or speed only. |

There is no "dodge-only" flag; it is implied by kind.

### Q6. Lifecycle

**Server, contacts and buffers.**
- Held contacts re-check that both entities are alive and still registered (`CharacterService.luau:1387`).
- Boss contacts do not check that the source is alive (`:2069-2070`), so a pulse queued on the tick the boss dies still lands.
- The input buffer is flushed on character load and restore (`:739, 2007, 2030`).
- `AsuraStrike` is never cleared after a swing. Clients gate it by its `Start`/`Active` times (`:1216`).

**Bosses** (traced by an Opus sub-trace and spot-checked):

| Event | What happens |
|---|---|
| Boss KO | `update` returns before `BossAttacks.step` (`src/server/Services/AIService.luau:1191`). A non-Wyrm attack is frozen rather than cancelled: its `AsuraTelegraph` and any anchored flight remain, and no `BossHazardCancel` is sent. |
| `DespawnBoss` | Clears `agents[id]` before `DespawnEnemy` (`AIService.luau:1745-1749`), so `onRemoved` returns early (`:1918-1922`) and `BossTactics.reset` never runs. For non-Wyrm bosses this leaks schedule, active and flight entries (ids are never reused) and skips the client hazard cancel. |
| Phase change | `BossTactics.reset` cancels the attack (`AIService.luau:821-823`). |
| Movement owners | The Wyrm's HeavenlyBreathRun is pivoted by both `Motion.step` and `stepWyrm` in one tick (`src/server/Services/BossAttackService.luau:312, 357`). |

**Client.**
- `FighterAnimations` releases tracks and connections when a model becomes ineligible (`:321-340, 710-715`).
- `WeaponTrails` clears its per-id tables (`:285-310`).
- Root facing has three writers: `InputController:458`, `CameraController:494`, and dash rollback (`WorldStateController:696`). `CameraController` also sets `AutoRotate` every frame (`:483, 500`).
- The lock survives your own death (`CameraController.luau:132-141`).
- Not verified: whether Roblox's default Animate script and the FighterAnimations base layer both drive locomotion.

### Q7. Enemy side

**Ordinary enemies.**
- `Settings.Enemy` (`CombatSettings.luau:214-225`) is never read. The live profile is `WorldDefinitions.luau:230-251`: think 10 Hz, aggression 0.6, deflect 0.3, guard 0.4, reaction 0.24 s.
- `decide` chooses art, heavy or light by chance (`AIService.luau:686-724`).
- `Telegraph.plan` delays an attack so impact − warning ≥ the lead for its class: light ≥ 83 ms, heavy or art 250 ms, perilous 450 ms. The lead is counted from when the player can next defend (`AIService.luau:109-110, 146-167`).
- Every attack sets `AsuraTelegraph`, which drives the plate ring. Only non-lights also send a `Telegraph` cue (`:481-492`).
- Enemies turn through `Characters.Face` at the shared rule, instantly in Idle (`CharacterService.luau:1876-1908`). They strike through the same `tryAttack`, commit and sweep path as players.

**Enemy defence** (`react`, `AIService.luau:510-549`):
- **Deflect:** planned at impact − W/2 ± 35 ms, only when that press falls at least ReactionTime after the swing started. This rules out deflecting most player lights.
- **Guard:** with GuardChance, raised the moment it sees the player's Startup, with no reaction delay.
- **Perilous:** deflect, otherwise dash away.
- **What it ignores:** the player's strike direction or side. It never dodges ordinary attacks.

**Readability with several attackers.**
- One "turn" per target (`AIService.luau:117, 623-626, 706-712`; `src/shared/MobSpacing.luau`).
- Others may open only when the turn expires: TurnGap 0.8 s after the holder stops refreshing it, or 3 s after it started.
- Waiting foes stand at 0.8 × reach on the target's front arc.
- There is no token cap beyond that.
- Turns are never released on death, stun or stream-out; they lapse. Bosses are exempt.

**Bosses.**
- `BossTactics.step` picks by cursor or weighted mix-up, every `AttackInterval` (`src/server/Services/BossTactics.luau:36-123`).
- Impact is at least 0.65 s after the warning (`src/shared/BossEncounterRules.luau:4, 105-107`).
- `BossAttackService` sets the telegraph and sends the cue (`:170-178`).
- Geometry is checked by the scheduler. The outcome comes from `applyBossAttack`.

**Off-camera threat cue: none.**
- `ThreatMarks` draws a world billboard over attackers within 70 studs, only for mobs whose move carries an Answer (unblockable moves and signature waves), plus a positional sound (`src/client/Controllers/ThreatMarks.luau:27, 95-101, 155-158, 196-199`).
- There is no screen-edge indicator. Ordinary lights, heavies and all boss moves get no mark.

---

## 3. Ranked mismatches

Each entry gives:
- the scenario a player hits,
- where it comes from,
- the smallest compatible change,
- what that change could regress,
- the test that covers it, or the test that is missing.

Changes to boss tables, HUD controllers and VFX/SFX are written as requests to their owners.

### 1. An earned parry does not open the attacker

- **Scenario:** you deflect a swordsman's light and counter at once with your own light. The counter shows "Blocked" and chip. Parrying gives posture, but no hit.
- **Where:**
  - The deflect recoil is the state `Blockstun` (`src/simulation/CombatRules.luau:1404`).
  - `resolveHit` treats `Blockstun` as guarding (`:1410`).
  - `Blockstun` also allows Deflect and Block (`src/simulation/MoveSchema.luau:148`).
  - Probe: deflect, then counter 117 ms later, resolves Blocked.
- **Smallest change:**
  - Record the recoil on the fighter, for example `RecoilUntil` set at `:1404`.
  - In `resolveHit`, do not count a Blockstun inside that recoil as guarding.
  - Refuse Deflect and Block until the recoil ends.
  - Keep the 320 ms recoil length as data.
- **Could regress:**
  - Colosseum PvP: both duellists gain a real punish.
  - AI that is deflected (their `react` deflect plan).
  - Boss melee through `decide`, whose recoil would now be hittable.
  - `D-08` in `tools/test_stage2_closure.luau:421`, which expects a late deflect to recoil the attacker into Blockstun.
- **Test:** missing. Add `T-MX-02` (counter lands as Hit for every family with startup < 320 ms) to `tools/test_stage2_timing.luau`.

### 2. A mistimed parry is exactly a block, so tapping guard beats holding it, and the plate says "PARRY!" too early

- **Scenario:** a player who taps guard at about 3 per second never loses guard coverage and gets free deflects on about a third of ordinary hits. Holding guard is never better. A player who presses when the plate turns gold and reads "PARRY!" (220 ms out) gets a Block, and learns nothing from it.
- **Where:**
  - Deflecting is counted as guard (`CombatRules.luau:1410`).
  - `DeflectMiss` = `Block` = 12 stamina (`src/shared/CombatSettings.luau:128-129`). The posture is identical (`:1413`).
  - `PARRY_WINDOW = 0.22` (`src/client/Controllers/EnemyPlate.luau:16, 112, 123`), against the 0.10 s rule (`CombatSettings.luau:92`).
  - Probe: a 0.31 s tap cadence gives 9 Deflected, 17 Blocked and 5 Hit out of 31.
- **Smallest change (rules):** pick one.
  - Make the post-window part of Deflecting a worse guard: `DeflectMiss` above `Block`, or extra posture through a `MissedDeflectPostureScale` setting.
  - Or end guard coverage at the window, leaving the 200 ms recovery open.
- **Request to the HUD owner:** set `PARRY_WINDOW` to `Settings.Posture.DeflectWindow`.
- **Could regress:**
  - `test_perilous_guard.luau:208-209`, which expects tap-spam to Block ordinary lights.
  - Touch players who rely on one guard button.
  - The AI guard and deflect mix.
  - Wu and Shen fights tuned around held guard.
- **Test:** missing for stamina and posture parity between a mistimed deflect and a held block. Add an offline case.

### 3. You cannot turn your guard, and flank hits are unguardable at 1.5× with no warning

- **Scenario:** two bandits. You hold guard against one, unlocked. The second walks behind you. Your body cannot rotate, the hit lands at ×1.5 with no guard and no deflect possible, and nothing on screen said it was coming.
- **Where:**
  - Unlocked `AutoRotate` is off outside Idle, and nothing else turns the body (`src/client/Controllers/CameraController.luau:497-501`). The server rule allows 240°/s while guarding (`src/simulation/StrikeGeometry.luau:106-107`).
  - Critical multiplier for a non-facing hit (`CombatRules.luau:1457`).
  - Facing threshold 0.15 (`src/server/CharacterService.luau:138`).
  - `ThreatMarks` covers only Answer moves within 70 studs (`ThreatMarks.luau:155-158`).
- **Smallest change:**
  - On the client, while unlocked and in a guard or Recovery state, turn the root toward the stick or camera direction at `Strike.turnStep`. This mirrors the existing locked path (`CameraController.luau:487-496`).
  - **Request to the HUD owner:** a screen-edge indicator for a hostile in Startup within reach that is outside the camera frustum.
- **Could regress:** camera feel on touch, the guard pose look, the `test_omni_combat.luau:168-170` flank-cone arithmetic, and two-mob encounters (Salt Road, Robber crews).
- **Test:** missing. No test asserts that an unlocked guard can turn.

### 4. Lock-on removes omnidirectional striking

- **Scenario:** locked on a boss, a skirmisher closes from your left. You push the stick left and press Light. The swing goes at the boss.
- **Where:**
  - The lock overrides the move input (`src/client/Controllers/InputController.luau:427-432`).
  - The server never sees the lock and accepts whatever is sent (`CharacterService.luau:164-172, 1016-1026`).
- **Smallest change (client only):** while locked, aim along the move input when the stick points more than about 60° away from the target bearing; otherwise aim at the target. No server change is needed, because the server already validates any aim.
- **Could regress:**
  - The `T-MX-05` locked-circling expectation ("attack aim follows lock", `DESIGN_INTENT.md:88`). Strafing with the stick must not throw swings sideways, which is why a threshold is needed.
  - Gamepad users who circle with the stick.
- **Test:** `test_omni_combat.luau` checks only that "client sends attack aim". Add a pure `AttackDirection` precedence test with the lock on.

### 5. Boss and area attacks judge dodges and facing at server receipt, not at your press

- **Scenario:** at 120 ms ping, you roll at the moment the Titan's ring reaches you on your screen. A melee hit in the same situation would be evaded. The ring hits you.
- **Where:**
  - `resolveBossContact` has no grace and uses present-time `facingDot` (`CharacterService.luau:2068-2091`).
  - `applyArea` checks only `isInvulnerable(now)` and not `dashCovers` (`CombatRules.luau:1193`).
  - Test `G-07` in `tools/test_stage2_closure.luau` enshrines this.
- **Smallest change:**
  - In `resolveBossContact`, check `Combat.dashCovers(target.Fighter, now)` alongside invulnerability.
  - Hold boss contacts on player defenders for `graceFor`, through the existing `deferContact`/`settleContacts` path, with a snapshot of state and facing at queue time.
- **Could regress:** `G-07` (needs a deliberate update), `test_boss_hazard_cancel`, `test_boss_encounters`, the PerilousGrab speed test (`:2072`), Wyrm pulses and the Titan World Tremor.
- **Test:** `G-07` proves the current, opposite behaviour. A boss-grace fixture is missing.

### 6. No feedback explains why a defence failed

- **Scenario:** you get "BLOCKED" whether you held guard, pressed 150 ms early, or mashed. Being hit while pressing 30 ms late shows nothing about the late press. A HyperArmor heavy that eats your hit shows no text.
- **Where:**
  - The same `Block` event serves both a guard and a mistimed deflect (`CombatRules.luau:1409-1438`).
  - There is no late-press record: a press after `t_c` simply starts Deflecting.
  - `Armored` is missing from the callout list (`src/client/Controllers/CombatCallouts.luau:12`).
  - `Evade` has no VFX (GameFeel table, client sub-trace).
- **Smallest change (server, presentation only):**
  - Set `Value` or `Region` on the `Block` event to "Early" when `defenderState == "Deflecting"`.
  - Emit a "Late" marker when a Deflect is accepted within one window after a Hit on that defender.
- **Requests to the HUD and VFX owners:** callouts "EARLY" and "LATE", an `Armored` callout, and an evade shimmer.
- **Could regress:** event code stability (`test_combat_contact` "existing codes stable"), so add values rather than new codes; and the callout density limits.
- **Test:** missing.

### 7. Parrying non-perilous boss and area attacks earns nothing, and a slightly early press takes the full hit

- **Scenario:** you perfectly deflect Iron Bull's ShieldCharge or Wu's Barrage. The boss's posture does not move. Press 150 ms early and you eat the whole hit; against a weapon swing the same press would have blocked.
- **Where:**
  - The `applyArea` deflect branch gives only `PostureReflect` and does not reset the chain (`CombatRules.luau:1197-1204`).
  - Its guard check omits `Deflecting` (`:1205`), unlike `resolveHit` (`:1410`).
- **Smallest change:**
  - In `applyArea`'s deflect branch: add `posture × DeflectReflectScale` (or a boss-scale value) to the source, and reset `DeflectChain` and `LastDeflectPress`.
  - Count `Deflecting` as guard for blockable kinds.
- **Could regress:** Wu, Iron Bull and Sorcerer barrage balance; mob signature waves (Toll Captain `TollThrust`); `test_boss_encounters` posture expectations.
- **Test:** missing for posture on an area deflect.
- **Request to the boss-table owner:** the counter hint for Barrage and ShieldCharge says "Evade" only, though guard and deflect are legal (`src/shared/BossEncounterRules.luau:56, 61`).

### 8. Footwork and flanking mean nothing against ordinary AI

- **Scenario:**
  - You circle a monk and strike from its side. It has snapped back to face you on its next think tick, and guards your light the instant your windup starts.
  - It never sidesteps your heavy. It reacts to your timing, not your angle.
- **Where:**
  - `Face` is instant in Idle (`CharacterService.luau:1876-1899`; `StrikeGeometry.luau:31, 102-103`).
  - The guard branch of `react` has no reaction check (`src/server/Services/AIService.luau:543-548`).
  - `react` reads only distance and timing (`:525-531`).
- **Smallest change:**
  - Limit enemy `Face` in Idle to a body turn rate. The per-model `AsuraTurnRate` already exists (`CharacterService.luau:1896-1897`); a profile default would do.
  - Gate the guard branch on `readable` (the same reaction check the deflect branch uses), so a guard also waits for ReactionTime.
- **Could regress:** `test_ordinary_foe_fairness`, the chase and spacing checks in `test_combat_contact`, and mob difficulty on the first route (the monastery opener).
- **Test:** missing for AI reaction to strike angle.

### 9. The visible swing does not show the direction the server commits

- **Scenario:** a backward or diagonal strike plays the forward clip spun toward the aim. A locked heavy keeps turning on screen after the server has committed it. The trail's first segments are drawn at the body's facing. Players read a different arc from the one that hit them.
- **Where:**
  - No directional attack clips (`src/client/Controllers/FighterAnimations.luau:68-76`).
  - Stale `StateElapsed` in the camera turn (`CameraController.luau:491`).
  - Pre-record trail segments (`src/client/Controllers/WeaponTrails.luau:174-176`).
  - Lunge is reach only, with no root motion (`StrikeGeometry.luau:42`).
- **Smallest change:**
  - Add the snapshot age to `StateElapsed` at `CameraController.luau:491`, as `FighterAnimations.luau:497` already does.
  - Have `WeaponTrails` hold its baked trail until `AsuraStrike` arrives, or re-base it when it does.
- **Request to the animation owner:** directional slash variants, or a hip yaw layer toward the commit.
- **Could regress:**
  - The text check `test_omni_combat.luau:228`, which matches the exact `turnStep(... StateElapsed ...)` call.
  - Jian heavy presentation (`test_jian_heavy_presentation`).
- **Test:** only that text check. Behaviour is untested.

### 10. Boss teardown leaves live attack state, and a dead boss can still hit

- **Scenario:**
  - You kill a boss on the tick its pulse lands, and you still take the hit.
  - After an arena reset, a ring that was already queued plays on clients with no cancel.
- **Where:**
  - No source-alive check (`CharacterService.luau:2069-2070`).
  - KO freezes rather than cancels (`AIService.luau:1191`).
  - `DespawnBoss` clears the agent before removal, so `BossTactics.reset` is skipped (`:1745-1749, 1918-1922`).
- **Smallest change:**
  - Require `alive(source)` in `resolveBossContact`.
  - Call `BossTactics.reset(id)` (or `BossAttacks.cancel`) for every member in `DespawnBoss` before `agents[id] = nil`, and on KO.
- **Could regress:**
  - Twin Sentinels and duos, where one member dies first.
  - Deliberate death-throe hazards, if any exist; none were found.
  - `test_boss_hazard_cancel` ("a stagger during the windup sends no cancel").
- **Test:** `test_boss_hazard_cancel` covers stagger and phase cancel. Missing: KO and despawn.

### Smaller findings

- `CANCEL_UNLOCKS.Startup` is unreachable (`CombatRules.luau:569-579`).
- `Settings.Enemy` is unused.
- The catalog `Unblockable` field is unused.
- Expansion weapons reuse their Heavy row for Running and Art (`WeaponExpansion.luau`).
- `WeaponTrails` colour lookup uses the move-id prefix, so expansion trails fall back to the default colour (client sub-trace, unverified).
- The reach-arc effect is dead code (`src/client/Controllers/CombatVfx.luau:64-81`).
- Zone hazards re-hit every 0.8 s (`BossHazards.luau:80`).
- Area hits always apply heavy hitstun and the region "Torso" (`CombatRules.luau:1222, 1235`).

---

## 4. What each suite and harness proves

| Suite or harness | Proves | Does not prove |
|---|---|---|
| `tools/test_omni_combat.luau` (84) | Turn and commit rules. Lights commit exactly. The heavy budget stays under 90°. The committed side is struck through a spin. Air rules. Input wiring by text match. | Lock-on aim precedence by behaviour, an unlocked guard turning, visual and sweep agreement, Studio feel. Several checks are text matches against source (e.g. `:225, :228`). |
| `tools/test_combat_contact.luau` (68) | Event codes are stable. Whiff/Evade semantics and callouts. Corpse lifecycle. KO credit. Chase spacing. | Feedback for a mistimed parry; feedback for armour. |
| `tools/test_perilous_guard.luau` (107) | A perilous strike is never Blocked under a held or fast-tapped guard. A deliberate press and dash i-frames work. Taps faster than 300 ms never deflect a perilous strike. | Slow-cadence tapping (≥ 0.31 s) against ordinary strikes; it *expects* ordinary tap-blocks. |
| `tools/test_stage2_timing.luau` (111) | Buffer lifetimes and priorities. Terminal intent records. Deflect window edges (±½ tick, no retroactive press). Grace cap. Snapshot v4–v6 round trip. Dash prediction and rollback. | Parry → counter (`T-MX-02` absent). Real latency. |
| `tools/test_stage2_closure.luau` (57) | The contact snapshot at `t_c`, deferred contacts, a dash pressed before `t_c` that evades through grace, dash rollback. | `G-07` asserts that area waves get *no* grace, which is mismatch 5. |
| `tools/test_stage3_motion.luau` (284) | Local motion and clip-start rules (offline). | Engine playback, double owners. |
| `tools/test_ordinary_foe_fairness.luau` (26) | Telegraph lead from the defend point; foe reset on death and rest. | AI reaction to angle; guard reaction delay. |
| `tools/test_boss_hazard_cancel.luau` (53) | Cancel cues on stagger and phase change. | Cancel on KO or despawn; posthumous boss contacts. |
| `tools/test_boss_encounters.luau` (333), `test_boss_mixup.luau` (115), `test_boss_phase_transition.luau` (17) | Encounter rules, mix-up selection, phase handoff. | Lag fairness of boss contacts; deflect reward on area attacks. |
| `tools/test_threat_code.luau` (53), `test_guard_knots.luau` (93), `test_input_map.luau` (563) | Answer mapping, guard knots, bindings on every device. | Any off-screen cue. |
| `tools/test_asura_stage1/3.luau`, `test_asura_stage2.py`, `test_weapons_and_spells.luau` (404), `test_movement.py` (59) | Schema validity, frame data, the codec, weapon and spell resolution, movement under engine fakes. | Feel, Studio physics. |
| `tools/qa/OmniCombatProbe.server.luau`, `OmniPvP.*`, `DashRefusal.*`, `Stage2Timing.*` | Studio harnesses for seeded scenarios and two-client runs. | Read for scope only. Not run here, since they need Studio. Their results are not evidence for this report. |

---

## 5. Suites run (local regression only)

Run with the pinned Luau 0.748 (`work/bin/luau/luau.exe`) and `tools/lune_compat.py` under the repo venv Python. This is local regression only: no Studio, latency, two-client or human-feel claims.

| Suite | Result |
|---|---|
| test_asura_stage1 | pass (all) |
| test_asura_stage2.py | pass (all) |
| test_asura_stage3 | pass (all) |
| test_perilous_guard | 107 / 0 |
| test_boss_encounters | 333 / 0 |
| test_boss_mixup | 115 / 0 |
| test_weapons_and_spells | 404 / 0 |
| test_omni_combat | 84 / 0 |
| test_combat_contact | 68 / 0 |
| test_stage2_timing | 111 / 0 |
| test_stage2_closure | 57 / 0 |
| test_stage3_motion | 284 / 0 |
| test_boss_hazard_cancel | 53 / 0 |
| test_ordinary_foe_fairness | 26 / 0 |
| test_threat_code | 53 / 0 |
| test_guard_knots | 93 / 0 |
| test_boss_phase_transition | 17 / 0 |
| test_finisher_credit | 14 / 0 |
| test_input_map | 563 / 0 |
| test_movement.py | 59 / 0 |

Not run:
- `tools/verify_all.sh`
- The six legacy suites
- Studio QA harnesses

The probes quoted above (parry→counter, tap cadence, early press, two contacts, the roll chain) were scratch scripts against the unmodified `CombatRules`. They are not part of the repo.

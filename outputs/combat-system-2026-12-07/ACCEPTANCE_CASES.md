# Combat change: acceptance cases, regression watch and baseline review (7–8 Dec 2026)

Written by the playtest and regression reviewer for the Combat Systems lead. Read-only review of worktree `claude/combat-systems-8be57a` at HEAD `a363b31`. At the time of writing the working tree also held the lead's uncommitted start on C1–C3 (`CombatSettings` gains `DeflectChainMax`, `Backdash.CleanEvade`; `CombatRules` gains `DeflectQiAt`, `RecoilUntil`, `EvadePaid`, `EvadedBy`, `EvadedMove`; new `tools/test_combat_styles.luau`). Statements about "today" mean HEAD behaviour. That diff only adds fields, so HEAD behaviour still holds.

Suites run here with `work/bin/luau/luau.exe` (plain Luau, offline): `test_perilous_guard` 107/107, `test_boss_mixup` 115, `test_boss_encounters` 333, `test_guard_roster` 213. One scratch probe (outside the repo) confirmed the riposte finding in §1.2.

## Evidence classes and marks

| Code | Class | What it can prove |
|---|---|---|
| SR | Static review | Callers, data, lifecycle and ownership by reading source |
| LR | Local regression | Offline suites through real `CombatRules`, `CharacterService` chunks and fakes. Nothing about Studio physics, feel or latency |
| S1 | Windows Studio, single client | Real engine and geometry, one client. Seeded, server-timed or ordinary input, labelled per run |
| MP | Windows Studio, multiplayer | Two real local clients on one server. Loopback unless Studio network simulation is set |
| DH | Device profiling and human play | Hardware, frame times, gamepad, and a person's judgment of feel. Touch is deferred (see below) |

**HUMAN** marks a case that needs a person playing. **HW** marks a case that needs real hardware (a gamepad). No automated run stands in for either.

**DEFERRED (mobile)** marks the touch or phone part of a case. The creator deferred all mobile work on 8 Dec 2026: "I don't think it's worth the effort to make this mobile compatible we will work on that months down the line". Those parts are not run and are not counted against this push. No touch-control work is added. Keyboard and mouse is the target, gamepad stays wherever it already works, and the mobile code that exists stays in place.

Input classes: **ordinary** (real keys or scheduled OS clicks), **seeded** (placement, weapon, heal, KO protection set by a probe), **server-timed** (`OmniQA react`, `TwinsQA` runs: intent pushed on the server at an exact offset, `pressTime = now`, so it never exercises grace or client prediction), **live AI**.

Numbers used below (current values, `CombatSettings`): deflect window 100 ms plus ½ tick (8.3 ms) each side; recoil 320 ms; deflect recovery 200 ms; spam lockout 300 ms; dash i-frames 0–100 ms of 220 (cancel at 132); roll 40–240 ms of 360 (cancel at 216); dash spam window 1.2 s, −18% distance and −25% i-frames per use; dash 14 studs, roll about 11.5; facing dot 0.15 (front arc about ±81°); grace `G = min(ping/2 + 1 tick, 100 ms)`, player melee only; grab whiffs at ≥ 24 studs/s horizontal; sprint 33.6 studs/s; lock range 60, lock break 80 studs, switch cooldown 0.25 s; Jian L1 startup 100 ms.

---

## 1. Acceptance cases

### 1.1 Camera and aim

| Id | Setup | Input | Expected | Class | Harness today / missing |
|---|---|---|---|---|---|
| CAM-01 | B1 monk 5 studs ahead, player Jian, **locked** | ordinary: hold each of 8 move directions, press Light | Committed yaw in `AsuraStrike` within 1° of the bearing to the monk in all 8 cases (lock beats stick). Never a Whiff while the monk is inside 7.5 studs | S1 | `OmniCombatProbe` trace. Missing: probe logging of sent aim beside committed yaw (the plan asks for it; the probe does not record sent aim yet) |
| CAM-02 | Same, **unlocked**, camera held north | ordinary: 8 directions + Light; then Light with no move input | Light yaw = move-direction yaw ± 1° (0° windup budget). With no move input: camera look on keyboard, body facing on gamepad and touch. A swing 135° off the monk gives `Whiff` naming the monk | S1; DH **HW** for gamepad; touch **DEFERRED (mobile)** | Same probe. Gamepad needs hardware |
| CAM-03 (T-MX-04) | Two dummies at 45°, 90°, 135° from the first target (seeded) | seeded placement, ordinary L1 at X then L2 with stick at Y | Today: 0–24° link turn, so 45° whiffs. After C6: Jian budget 72°: 45° Hit; 90° Hit for L2 (70° arc) and Whiff for L1/L4 thrusts with yaw = previous commit + 72° ± 1°; 135° Whiff. Server yaw, client `FaceAttack` facing and trail agree within 1° | LR, S1 | **Missing:** no offline case exists (T-MX-04 was specified in November, never written). Add to `test_omni_combat` |
| CAM-04 | Locked on A, B 60° to the side | ordinary mouse flick ≥ 45 px during L1 recovery, then L2 | Lock moves to B; L2 aims at B (within the link budget); a second flick inside 0.25 s is ignored; the swing already in windup keeps its aim | S1 (mouse); DH **HW** (stick ≥ 0.85); touch swipe **DEFERRED (mobile)** | **Missing:** the Studio injector reports stick flicks as keyboard (`OMNI_COMBAT.md` §4), so stick and touch switching have never run. Open since October (§5 Q5) |
| CAM-05 | Locked on A in front; swordsman B walks from 90° to 180° behind during the player's heavy windup | seeded placement, live AI | Light: 0° tracking. Jian heavy: tracks ≤ 40° then whiffs B. B's opener from behind: today ×1.5 critical and unguardable; after C9 (if adopted) lead + 0.2 s, no critical. Record whether any cue reaches the player | S1 | `OmniCombatProbe` + live AI |
| CAM-06 | Locked target dies mid-swing | seeded KO of the target during the player's Startup | Lock drops that frame; the swing continues on its committed yaw; the next press aims by stick or camera; no snap toward the body; no Output errors | S1 | Missing: a probe op to KO the locked foe on cue |
| CAM-07 | Locked target leaves range or streams out | seeded teleport to 85 studs; separately, stream-out | Lock drops above 80 studs; controls usable on the next frame; no auto re-lock when it streams back (documented). Attacks fall back to move direction | S1 | Teleport: `OmniCombatProbe`. Stream-out: missing (needs a place with streaming and a far target) |
| CAM-08 | Back to a wall or pillar (Cloister wall, Ash Colosseum pillar), locked | ordinary: strike, dodge back into the wall | Dash stops at the wall, never inside it; server and client end within 0.5 stud. Record whether a blade hits a foe through a thin wall (sweep has no occlusion check, `ENGINEERING_TRACE.md` Q2): needs a decision | S1; **HUMAN** for camera readability | `DashRefusal` (W-07) for refused dashes; wall hits: missing |
| CAM-09 (T-MX-05/06) | Locked, then unlocked circling for 5 s each way | ordinary | Body faces the target within 10°; strike yaw = sent aim; planted foot drift ≤ 0.2 stud | S1; **HUMAN** | `Stage2Timing` foot channel |
| CAM-10 | Foe behind the camera starts Dao L1 | seeded placement, live AI | Today: no cue (baseline). After C10: chevron on the matching edge from the warning, ≥ 250 ms before impact, at most 3 on screen; none when the foe is on screen | S1; **HUMAN** | Missing: client probe to read the chevron |
| CAM-11 (C7) | Unlocked side dash, foe 60° off the dash heading | ordinary: dash, then Light with stick toward the foe | Today: swing leaves along the body. After C7: yaw within the Jian link budget (72°), Hit. A backdash then Light can never turn more than the budget | LR, S1 | **Missing:** no test pins attacks out of `Dashing` |
| CAM-12 | Attack out of a held guard | seeded flank foe at 90° | Swing leaves along the body; a 90° flank stays guarded and 150° behind lands (`test_omni_combat.luau:169-170`) | LR | Exists. Must not change with C6/C7 |

### 1.2 Timing: parry

| Id | Setup | Input | Expected | Class | Harness |
|---|---|---|---|---|---|
| TIM-P01 | Jian vs Dao L1 | server-timed press at leads 150, 125, 108, 100, 50, 0, −8, −17 ms | Deflected for leads 0–108 and −8 (½-tick tolerance); Blocked for 109–300 (Deflecting counts as guard on melee); Hit at −17 with no guard | LR, S1 | `test_stage2_timing` T-PA-03; `combat_answer_table.luau`; S1 via `OmniQA react` |
| TIM-P02 (C12) | Same | server-timed press 150 ms early | `Block` tagged Early (150 ms); "EARLY" callout; dull thud, no ring | LR, S1, **HUMAN** (can the player hear it) | Missing until C12 |
| TIM-P03 | Player defender, Studio lag 100 ms | ordinary press 30 ms before t_c on the client clock; another 20 ms after | First Deflected; second Hit. Hit-confirm delay 67 ms (4 ticks) at 100 ms ping | LR, S1 (lag), MP | T-PA-04, G-06 offline; live: `Stage2Timing` + network simulation |
| TIM-P04 | Two Dao lights 250 ms apart | server-timed press per contact | Both Deflected; `DeflectChain` 0 after each (re-arm) | LR | T-PA-07 |
| TIM-P05 (C1) | Dao L1 string | guard tapped every 100 ms for 2 s | After the third press inside 300 ms: no window. Outcomes equal a held guard (Blocked, 12 stamina each), 0 Deflected | LR, S1 (scheduled OS clicks) | `test_combat_styles.luau:96-97`. S1: adapt `jian_combo_clicks.ps1` for the Guard key (missing) |
| TIM-P06 | Same | guard tapped every 317 ms (about 3 a second, above the 300 ms lockout) | **Not touched by C1.** Today: Jian L1 37% Deflected, 58% Blocked, 5% Hit; held guard 100% Blocked. Boss PerilousThrust: 37% Deflected with no read; held guard 0%. Needs a creator decision; record before and after | LR, **HUMAN** | Answer table rhythm rows |
| TIM-P07 | AI Dao L1→L2→L3 | press per link | Each pressed link Deflected; the first deflect recoils the attacker 320 ms and ends the string (no L2 contact) | LR, S1 | `test_stair_deserters` (deflect interrupts chain) |
| TIM-P08 | Two monks striking on one tick | server-timed, one press | 2 DeflectSpark; Qi +15 once (C1); each attacker reflects ≥ 8 posture (≥ 12 after C13) | LR, S1 | T-PA-06 (sparks); `test_combat_styles.luau:121-122` (Qi once) |
| TIM-P09 | Sparring Phantom Sundering Qi Palm; boss PerilousThrust | held guard; tap burst; one timed press; press + one correction | Held: GuardBreak then Hit for full damage. Burst: never Deflected. Timed (chain 0 or 1): Deflected. Third rapid press: Hit | LR | `test_perilous_guard` |
| TIM-P10 (T-MX-02) | Jian deflects Dao L1, then ripostes Jian L1 | server-timed | **Riposte = Hit, not Blocked.** Today it is Blocked and costs the recoiled attacker 12 stamina (confirmed offline: the recoil is `Blockstun`, which `resolveHit` treats as guard). From behind it already lands | LR, S1, MP | `test_combat_styles.luau:340-344` (lead's new case); `ENGINEERING_TRACE.md` Q3 found it independently |
| TIM-P11 (C4) | Deflect Dao Heavy, Guandao Heavy, Odachi Heavy (all hyper armour) | server-timed | DeflectSpark; attacker stays Active/Recovery (no Blockstun); posture +19.7 (Dao, Jian defender). Deflect Dao L1 still recoils 320 ms | LR, S1, **HUMAN** (does the parry read as working, `DESIGN_RESEARCH.md` §10 Q4) | Update `test_asura_stage2.luau:183` (see §2) |
| TIM-P12 (C5) | Toll Captain TollThrust, Jian defender | server-timed deflect | Captain posture ≥ 29 (today 0) | LR, S1 | `test_salt_road_bandits.luau:165` checks only "Deflected"; extend |
| TIM-P13 | Boss Barrage, blockable area pulse | press 150 ms early, key still held | Today: **Hit 20 HP** (on area contacts only `Blocking`/`Blockstun` guard, not `Deflecting`), while held guard gives Blocked 4 HP. Lead's draft makes the early press guard (`test_combat_styles.luau:134-147`). Decide and make the tutorial text agree | LR, S1 | Answer table rows "boss Barrage", "area pulse, blockable" |

### 1.3 Timing: dodge, buffering and cancels

| Id | Setup | Input | Expected | Class | Harness |
|---|---|---|---|---|---|
| TIM-D01 | Dao Heavy contact | server-timed dash at leads 200…0; roll at 300…0 | Dash Whiff for 0–100 (+½ tick), Hit ≥ 109. Roll Whiff 50–200 (i-frames 40–240), Hit at 0, 250, 300 | LR, S1 | Answer table; `TwinsQA`/`OmniQA` dash and roll runs |
| TIM-D02 | Player defender, lag 100 ms | dash pressed 30 ms before t_c, arriving 3 ticks later | Evade (G-02). Roll pressed 30 ms before: Hit (G-04). Boss and area contacts: Hit today (no grace, G-07); Evade after C8 | LR, S1 | `test_stage2_closure` G-02..G-07 |
| TIM-D03 | Dash into a wall, a corner, up and down a slope | ordinary keys | No penetration; end position server vs client ≤ 0.5 stud; refused dash returns only its own travel | S1 | W-07, `DashRefusal` |
| TIM-D04 | Dash off a ledge (Cloister stairs, Colosseum edge) | ordinary | Leaves the ledge; first air dodge allowed, second refused; landing recovery applies (`test_omni_combat.luau:182-207`); i-frames unchanged | S1 | Missing: no ledge station or probe |
| TIM-D05 | Dash at the Shen arena wall and the Twins court edge | ordinary | Body stopped at the barrier, never outside; no expulsion or re-capture | S1 | `ShenProbe`, `TwinsProbe` placement |
| TIM-D06 | Standing in a lingering hazard (Titan MagmaWake, Wu ritual) | ordinary: dash every pulse | i-frames evade only the pulse they cover. After C2: at most one refund per dash; stamina after N dashes ≤ stamina before the first. Leaving is the answer | LR, S1 | `test_combat_styles.luau:183-184` (paid once per dash); S1 via `BossProbe` |
| TIM-D07 | Titan WorldTremor, 2 pulses 1.15 s apart | server-timed then ordinary, lag 0 and 100 ms | Today: second dodge 11.5 studs, 75 ms i-frames. After C2: both full (14 studs, 100 ms). **The second dodge is not predicted on the client** (`LocalPrediction.dash` refuses inside 1.25 s), so at 100 ms lag it starts moving about one round trip late. Expect local motion ≤ 1 frame (A7) only if prediction learns the reset | LR, S1 | `test_combat_styles.luau:231-233`; live: `Stage2Timing` dash channel |
| TIM-D08 | Four dashes in 1.2 s dodging nothing | ordinary | Distances 14 → 11.5 → 9.0 → 6.4 studs; i-frames 100 → 75 → 50 → 25 ms. Still decays after C2 | LR | `test_perilous_guard.luau:196-198`, `test_combat_styles.luau:244` |
| TIM-D09 | Shen HesitantMoon (1.3 s windup), Chimera RendingArc third pulse (+1.05 s) | server-timed early dodge (300 ms), on-time dodge | Early: Hit (i-frames expired). On time: Whiff. Delayed windup shows a hold pose | S1; **HUMAN** for the hold pose | `BossProbe` |
| TIM-B01 | Press 0–140 ms transit into Recovery with 90 ms left | offline | Executes on the first legal tick; exactly one terminal record per seq | LR | T-IN-01, T-IN-05 |
| TIM-B02 (T-MX-03) | Dash or roll out of a heavy, Light buffered during the dash | ordinary | Light starts at 132 ms (dash) or 216 ms (roll) after the grant; never Expired | LR, S1 | Partly offline; S1 missing |
| TIM-B03 | Guard pressed in the first 150 ms of the player's own heavy | ordinary; touch | Feint (4 stamina) plus a deflect press. On touch a stray tap does the same | S1; touch **DEFERRED (mobile)** | The touch half waits for the mobile work |
| TIM-B04 | Light and Deflect on one tick; deflect from light hitstun after 100 ms | offline | Deterministic order; Deflect/Block legal after 100 ms of light hitstun, attack and dash not | LR | T-IN-04, T-HS |

### 1.4 Bosses

| Id | Setup | Input | Expected | Class | Harness |
|---|---|---|---|---|---|
| BOS-S01 | Shen, phases 1 and 2 | live AI, seeded entry | Move list, phase change at its HP threshold, skin swap, barrier seal and reset identical to the pre-change fingerprint | S1 | `ShenProbe`, `ShenFingerprint`, `test_boss_phase_transition` |
| BOS-S02 | Shen FlowingJian (4 PerilousCuts, 0.65 s apart) | server-timed timed presses; then a 10/s mash | Timed: 4 Deflected, +60 posture each = 240 = phase-1 capacity, so one perfect read breaks him (record; open question Q3). Mash: 0 Deflected | S1; **HUMAN** | `ShenProbe` |
| BOS-S03 | Shen WheelOfHeaven (2 pulses 0.38 s, 170°) | one press per pulse; one dodge | Two presses 380 ms apart stay at chain 0: both Deflected. One dash (100 ms) or roll (200 ms) cannot cover both: second pulse Hit unless a second dodge | LR, S1 | `ShenProbe` |
| BOS-S04 | Shen PrayerBeads (7-shot Barrage) | held guard; lateral dash; early tap | Held: Blocked each, 4 HP chip, 12 stamina each (84 total: record guard break). Lateral dash out of the lane: 0 hits. Early tap: see TIM-P13 | S1 | `ShenProbe` |
| BOS-S05 | Shen AbbotSweep (PerilousSweep) | held guard; jump; dash | Guard: Hit. Jump over: no contact. Dash i-frames: Whiff | S1 | `ShenProbe` |
| BOS-S06 | **Shen barrier**, two clients | seeded entry by `MoveTo` and prompt | A enters, wall seals; B refused with ArenaOccupied or expelled; A KO → Reset (wall open, Shen despawned); B can then start a fight | MP | `ShenMultiClient` (all PASS lines unchanged) |
| BOS-S07 | Death and retry against Shen | seeded KO during recoil, during a dash and during a held contact | On respawn: `DashChain` 0, `DeflectChain` 0, `RecoilUntil`, `EvadedBy`, `EvadePaid` and `DeflectQiAt` reset; no pending contact or boss contact resolves on the new body; Shen back to full HP and posture | LR (restore), S1 | `Rules.restore` check (the lead's diff resets `RecoilUntil` and `EvadedBy` only; `EvadePaid` and `DeflectQiAt` are not reset there) |
| BOS-S08 (C8) | Shen HesitantMoon at 100 ms one-way | ordinary press 40 ms before contact on the client clock | Deflected (today Hit). Press after t_c: Hit. Hit feedback delay ≤ 100 ms | S1 (lag), MP | Missing until C8 |
| BOS-T01 | Twins: Zhao LightningSpear (3 PerilousThrusts 0.7 s), ThunderQuickstep (ShieldCharge); Bull IronCharge, ColossalHammer | server-timed `deflect`, `roll`, `dash` runs | Each thrust Deflected by a timed press; charges dodged laterally with 0 hits or Blocked by a held guard; Hammer shockwave cleared by a jump | S1 | `TwinsProbe` |
| BOS-T02 | Twins both within 11 studs | **HUMAN**, ordinary, 3 runs | Hits taken per 30 s and deaths before vs after. C4 lets Zhao's armoured Guandao heavy continue through a parry; C9 changes rear hits. Answers `OMNI_COMBAT.md` §5 Q3 | DH **HUMAN** | `HumanPlaytest` (needs a Twins station) |
| BOS-T03 | Twins, one falls | live AI | Survivor enrages once; Oath and lifecycle unchanged; death and retry restore both | S1, LR | `test_boss_encounters` enrage/lifecycle; `TwinsProbe` |
| BOS-M01 | Chimera: CrimsonEmbrace (grab, dodge-only) and RendingArc (parry) | held guard; dash; sprint; timed press | Grab: guard → Hit + 1.2 s cinematic; dash i-frames → Whiff (+ C2 reward); sprint ≥ 24 studs/s → Whiff with **no Evade event and no reward**. RendingArc: timed press per pulse Deflected | S1 | `BossProbe` (BOSS_ID Chimera) |
| BOS-M02 (C3) | Dodge a boss catalog attack, then strike the boss | server-timed | Boss catalog attacks carry no fighter `Move`, so C3's counter-hit cannot apply to them; Zhao's ordinary Guandao swings can. Decide whether that split is intended | SR, LR | Missing |

### 1.5 Multiplayer

| Id | Setup | Input | Expected | Class | Harness |
|---|---|---|---|---|---|
| MP-01 | Casual Colosseum duel, 2 clients | seeded placement, real client remotes | The 12 OmniPvP checks pass (hit vs 35° whiff, spin exploit, cued dodge and deflect, air limits) | MP | `OmniPvP.*`. Proves remote and server paths with client-owned bodies; no human input, loopback only |
| MP-02 | Same | A strikes, B deflects then ripostes | Both clients log the same outcome per contact (one ContactId, one outcome). A's view of the spark within `D_interp` (67 ms) + 1 tick of B's. Riposte Hit on both views | MP | Missing: per-client event log in `OmniPvP.client` |
| MP-03 | Same, RTT 0/60/120/200 ms | Studio network simulation per client | On-time press Deflected for one-way ≤ G cap (A8); 0 unexplained expiries | MP | Lag: Studio setting. **Jitter: missing** (Studio has fixed lag only; needs a seeded server-side delay shim, labelled seeded) |
| MP-04 | Same | both press Light on one tick; one deflects while the other attacks; both dash through each other's heavies | Trade: both Hit, no id bias. Deflect beats a same-tick attack. Both Evade, each paid once (C2) | LR, MP | T-OR-01 offline |
| MP-05 | Co-op: two players vs one monk, then vs Shen (both enter together) | ordinary | One swing contacting both: each deflect resolves on its own; each defender's Qi once. Two players evading one heavy: C3's single `EvadedBy` credits one of them; decide which | MP; **HUMAN** | **Missing:** no co-op PvE combat harness |
| MP-06 | Duel and co-op respawn | seeded KO | No stale lock, prediction, `EvadedBy` or held contact; the survivor's next hit is plain Hit | MP | Missing |
| MP-07 | Opponent leaves mid-swing | client leaves | No error; pending contacts dropped; lock released; duel ends per its rules | MP | `OmniPvP` with a leave op (missing) |
| MP-08 | Private grounded duel path | as MP-01 | Same outcomes as casual | MP | Missing: harness covers casual only |
| MP-09 | Duel with spells | caster throws a projectile; target parries, dodges, or burns | `SpellEffects` calls `ApplyArea` for hits, parries (0 damage) and burn ticks. After C2/C5: dodging a spell or a burn tick must not pay a refund per tick; a projectile parry must not reflect the 8–12 minimum posture onto the caster unless intended | SR, LR, MP | Missing |
| MP-10 (T-MX-08) | Observer client | live | ≥ 90% of each windup visible; catch-up ≤ 1.5× | MP | Missing observer trace |

### 1.6 Opening tutorial and lobby

What the tutorial teaches today (`src/shared/TutorialRules.luau`, credited by `TutorialService.onEvent`):

| Step | Text the player reads | Credited by | What a change could make false or unreachable |
|---|---|---|---|
| Guard | "Hold {Guard} and block one of its strikes." "Blocking costs stamina and posture; it keeps your health." | a `Block` event targeting the player | If C12 gives early presses a new event kind instead of a tag on `Block`, mistimed presses stop crediting |
| Deflect | "Tap {Guard} just as a strike lands." "A deflect costs nothing and breaks the attacker's posture." | `DeflectSpark` from the player | C1: a new player who mashes gets only blocks after the third press. C4: the phantom's armoured Palm keeps going after a deflect, so "breaks" reads wrong there. If a missed press ever costs anything, "costs nothing" needs care |
| Dodge | "Press {Dash} as a strike lands to pass through it." "The first instant of a dash cannot be hit." | `Evade` while the player is still `Dashing` | True for Dash (0–100 ms), false for Roll (40 ms delay). If C8 or grace resolves the Evade after the player cancelled into an attack, the step is not credited |
| Perilous | "When ▲ PERILOUS flashes, deflect with {Guard} or dodge with {Dash}." "Bosses name the counter on the warning." | `DeflectSpark`/`Evade` while the attacker's `AsuraTelegraph` is `Perilous` within 1.0 s of impact, parsed by `^(%a+)|([^|]*)|([%d%.%-]+)$` | **Any extra field in `AsuraTelegraph` (C14/C15) breaks the match and the step can never complete**; the player is stuck until Skip. C15 changes the boss counter names the text promises |
| Deathblow | "Deflects and steady hits fill posture." | `Deathblow` | C13 changes how many deflects break the phantom (capacity 60) |
| Glide | "A boss cue reading \"Counter: Air Glide\" means get airborne over the sweep." | client signal | C15 replaces those boss hint names |

| Id | Setup | Input | Expected | Class | Harness |
|---|---|---|---|---|---|
| TUT-01 | Fresh profile at the Sparring Phantom | ordinary, full run | Every step credits; record attempts and seconds per step before and after; no step needs Skip | S1; **HUMAN** for a first-time player | `OpeningWalk.luau`, `OpeningMilestones.server`. `test_opening_tutorial` is a legacy suite that fails falsely, so **there is no working offline gate** for the tutorial |
| TUT-02 | Telegraph format | offline | `TutorialService.perilous` parses every telegraph string that `AIService.publishTelegraph`, the Shockwave path and `BossAttackService` write | LR | Missing: add a parse check |
| TUT-03 | Mash through Deflect step | ordinary 10/s taps | Step still completable with one deliberate press after a pause; the card text matches what happened | S1 | Same |
| TUT-04 | Ring protection | KO-protected ring at 32 studs | Unchanged by rule work: no death inside the ring | S1 | `OpeningDiagnostic` |
| LOB-01 | Lobby, 2 clients | join, walk, open UI | Boots with 0 errors from shared combat modules; HUD and callouts load; no combat event fired | MP | `LobbyMultiplayer.*` |

---

## 2. What pins the current behaviour

"Intended" means an earlier batch chose the behaviour on purpose. "Accident" means the check pins text or an incidental value, not a design decision.

| Change | Checks that would fail | Pins | Behaviour with no test |
|---|---|---|---|
| **C1** mash gate, Qi once per press | `test_perilous_guard.luau:209-210` "Jian light through tap-spammed guard is still deflected at some timings (ordinary strikes keep the spam floor)". Comments that become false: `CombatRules.luau:1346-1349`, `CombatSettings` beside `PerilousDeflectChainMax` | Intended (that batch chose to keep the floor for ordinary strikes); superseded. Replace with `test_combat_styles.luau:96-97` | Rhythm tapping above 300 ms (TIM-P06). Qi for two contacts on one press before the lead's new case. AI deflect under the gate. Off-by-one at chain = `DeflectChainMax` (perilous line 182 relies on chain 2 still being "timed") |
| **C2** evade reward | None directly. `test_stage2_timing` T-PR-01 (`:538`) and T-PR-02 (`:636`) pin "no dash prediction inside the spam window"; they keep passing, but they now hide a feel gap (TIM-D07). They fail if prediction is taught about the reset | Intended (client cannot know the chain) | Refund count per dash with several sources; burn ticks and spell hits through `ApplyArea`; NPC dodgers getting the refund; respawn reset of `EvadePaid` |
| **C3** counter-hit after evade | None today. `test_asura_stage2.luau:257` pins Startup counter-hit; unaffected | — | Boss catalog attacks (no `Move`); two evaders of one move; `EvadedBy` across phase change and death |
| **C4** no recoil on hyper armour | `test_asura_stage2.luau:183` (Guandao Heavy deflect → `Blockstun or StanceBroken`). `test_stair_deserters.luau:232` if any move in its chain is armoured. The answer table's Dao, Odachi and Guandao_Art "Attacker free 320" rows change | Accident for `:183` (it chose a Guandao heavy to test posture; the state assert came along). Intended for the deserter chain | AI reaction after a deflected armoured move; the player's own armoured heavies deflected by AI |
| **C5** area deflect reflect | None. `test_salt_road_bandits.luau:165` checks only "Deflected" | — | Captain posture after deflect; the 0-posture projectile-parry call in `SpellEffects.luau:26` (would gain the minimum reflect) |
| **C6** link turn | `test_omni_combat.luau:222` (string `Strike.yaw(dirX, dirZ) or yawOf(e.Root.CFrame)`) and `:228` (client turn string) if the lines are edited; `:87` if `turnStep("Recovery")` changes | Accident (source-text pins) for `:222`/`:228`; intended for `:87` (enemy Face shares it) | The 0–24° budget itself; server and client parity of link yaw; T-MX-04 |
| **C7** aim from a dash | `test_omni_combat.luau:88` only if `turnStep("Dashing")` changes; `:222` if the `aimStrike` text changes | Intended (`:88`, dodges hold facing); accident (`:222`) | Attacks out of `Dashing` aim along the body: no check |
| **C8** grace on boss and area contacts | `test_stage2_closure` G-07 (`:560`, `:565`) call `CombatRules` directly, so they keep passing but their stated contract becomes false. The chunk extraction in `test_omni_combat:251-253`, `test_combat_contact:190-192`, `test_stage2_timing:41-46, 686-688` and `test_stage2_closure:437-439` uses text markers (`local function facingAt(` … `-- Whiffs (batch 09)`): moving code across them breaks the suites for reasons unrelated to behaviour | G-07 intended (documented limit, `TIMING_CONTRACT.md` §0 5.3); markers accident | **Callers that read `ApplyArea`'s return synchronously:** `SpellEffects.luau:31` (status, root and burn apply only on Hit/KO/GuardBroken) and the Wyrm gust (`BossAttackService.luau:229`). If C8 queues `ApplyArea` and returns "Queued", spells stop applying status and the gust never pushes. No test covers either |
| **C13** minimum reflect 8 → 12 | None. T-PA-01 checks `Posture > before` only | — | Deflects to break each foe (monk 80, phantom 60, Seln 11 today, captains); PvP posture pressure |

Other unpinned behaviour that the change touches:
- Parry → counter outcome (T-MX-02) had no test until the lead's new file. Today it is Blocked.
- `Deflecting` is guard against melee but not against area or boss contacts (TIM-P13).
- Grab whiff by speed (`CharacterService.luau:2072`) reads `target.Root.AssemblyLinearVelocity`, which the client owns. No test.
- `TutorialService` telegraph parsing (TUT-02).
- Rear critical for enemy attackers (C9) has no offline case.

---

## 3. Regression watch-list

Ranked by likelihood × cost of a break. Each with the cheapest check that would catch it.

| Rank | Risk | Why it is at risk | Cheapest check |
|---|---|---|---|
| 1 | **Spells, burn and Wyrm gust** if C8 queues `ApplyArea` | Two callers branch on the synchronous outcome | `grep` callers of `ApplyArea(`; an LR case that a queued area hit still applies spell status and the gust |
| 2 | **Opening tutorial Perilous step** | Fixed 3-field telegraph regex; C14/C15 add answer data; the only offline suite is a false-failing legacy one | TUT-02 parse check (LR, minutes) |
| 3 | **Shen** (FlowingJian, barrier, phase change, death and retry) | Shared deflect, evade and posture rules all reach him; he is a hard limit | `ShenProbe` fingerprint + `ShenMultiClient` (S1/MP), and a seeded FlowingJian deflect count |
| 4 | **Dodge feel in pulse trains** | C2 resets the chain on the server; the client still refuses to predict inside 1.25 s | TIM-D07 at 100 ms lag: dash body-move time from `Stage2Timing` |
| 5 | **Armoured foes** (Warden, Grave-Robber and Toll Captains, Dao swordsmen, Zhao) under C4 | A parry no longer ends their swing; with two attackers this compounds | Seeded deflect of Guandao Heavy: attacker state (LR), then one human run on the Twins (BOS-T02) |
| 6 | **Colosseum duels** | Every resolveHit change applies to PvP; refunds and counter-hits stack between players | `OmniPvP` 12 checks + MP-04 trade and evade cases |
| 7 | **Touch and gamepad** | Guard-press feint on touch, stick flick lock switch, 30 fps press stamping against any gate tuned on a 60 fps PC | DH on a pad: 20 timed deflects, hit rate recorded (**HW**, **HUMAN**). The phone half is **DEFERRED (mobile)** |
| 8 | **Locked camera turn clock** | `CameraController` turns a locked body with uncorrected `StateElapsed`; C6 link turns make that visible | S1 trace: body yaw vs committed yaw during links, locked |
| 9 | **AI defence** | AI presses once per incoming move at `impact − window/2`; C1 and C4 change what that earns; NPC dodgers would also earn C2 refunds | LR: AI react against a feinted heavy then a real one inside 300 ms |
| 10 | **Text-marker test extraction** | Any CharacterService edit near the contact block can break four suites at load | Run the four suites after every CharacterService edit (LR, seconds) |

---

## 4. Critique of the baseline plan

**Wrong as written today**
1. "No source change, so its scripts equal `ux/onboarding-overhaul`" is no longer true of the working tree: it holds uncommitted rule fields and settings. Sync only from a `git archive` of a named commit (the plan's step 2 does this), and write the commit and SourceDigest of that archive into every capture label, not the branch name.
2. Step 1 merges `origin/ux/onboarding-overhaul` first. Other sessions (Titan, Wyrm) change encounters on that branch. Freeze the merge commit as the baseline base, and take the after-captures on the same base, or re-take the baseline when the base moves.
3. B4 is marked optional "only if shared duel behaviour changes". C1–C4 and C13 all change `resolveHit`, which duels use. B4 is required.
4. "`AsuraIntent` terminal records and counts of Hit, Block, DeflectSpark…": `AsuraIntent` holds intent terminals only, in a rolling window of 8. Outcome counts come from the event stream. Poll `AsuraIntent` every tick or lose records.

**Missing encounters**
5. The Twins (the brief and BOS-T*), a grab (Chimera, Baize or Titan) for the sprint-versus-grab and C2 cases, the opening tutorial (the master prompt lists it for single-client), and co-op PvE (two players, one foe; two players, Shen).
6. Latency. The plan is loopback only. C8 changes boss and area grace, so B1 and B3 deflects need a 100 ms run before the change, or there is no before.

**Missing measurements that the candidate changes move**
7. Riposte outcome after a deflect (Blocked today). This is the headline before/after and it is not in the beat list.
8. Deflects and seconds to posture break for the monk, phantom, swordsman, Seln and Shen; time to kill per encounter.
9. Stamina, posture and Qi time series through a held guard, a 10/s mash and a 3/s rhythm; Qi with two attackers.
10. Second-dodge distance, i-frames and local start time in a pulse train (WorldTremor).
11. Attacker state after deflecting an armoured heavy.
12. Press-to-verdict time (press → ring sound or callout) for C8 and C12.
13. `tools/combat_frame_table.luau` regenerated before the change. `DESIGN_INTENT.md` §7 requires before/after link tables for any window or recoil change, and the plan does not mention it.

**Not comparable before and after**
14. Live AI is seeded from `os.time()` (`AIService.luau:1374`). Live-AI rows need at least 30 exchanges per cell and must be reported as rates with counts, or the probe must fix the seed (then label them seeded).
15. Server-timed presses use `pressTime = now`. They cannot show grace, prediction or "late on the client". Keep them out of ordinary rows; the "50 ms late" server-timed step is simply a post-contact press.
16. Capture names `<encounter>_<camera>_<input class>` have no commit or run number, so repeats overwrite. Add both.
17. Frame times will share a Studio session with perf-lag work. Record Studio version, quality level, focus and whether Titan or Wyrm assets are loaded.

**The answer table (`ANSWER_TABLE_BASELINE.md`)**
18. Not stamped with commit or SourceDigest. Add them, and freeze the tool at that commit; regenerating later with an edited tool is not a before.
19. "Margin ms" reads as "the counter lands". Against a facing attacker it does not: the riposte is Blocked (TIM-P10). Add an outcome column for the punish.
20. Not modelled: presses after contact; `Facing = false` (parry needs facing, dodge does not, which is the main split the research relies on); a second contact in one window; the guard re-raised while the key stays held; defender weapons other than Jian; the attacker continuing its combo (free time ignores links, so margins over-state for strings).
21. The rhythm rows show what C1 cannot fix: at 317, 400 and 500 ms periods the chain resets, so blind tapping deflects 23–37% of ordinary lights and of boss PerilousThrust. Keep these rows in the after-table.

**What cannot be recovered once the rules change**
- The creator's first impression of the current build. Ask for five minutes of play on the baseline build before any rule commit lands (DH, **HUMAN**). Once they have felt the new rules, that judgment is gone.
- The Studio engine version. Roblox updates Studio weekly; a later rebuild of the old commit runs on different physics and networking. Record the version and capture video at normal speed now.
- The Development place version and its live content as other sessions save over it.
- The agy-worker baseline review: the master prompt requires sending current-game captures before fixes are chosen. Real-speed video is needed, and `ffmpeg` is not installed, so plan the capture format now.

---

## 5. Exploits and degenerate play to test after the change

Every case below states the server-authority expectation. Class is LR unless noted; anything a client can forge also needs an MP run with a modified client script (seeded, labelled).

| Id | Abuse | Test | Must hold |
|---|---|---|---|
| EX-01 | Guard mash 10/s | TIM-P05 | Never better than holding. Server owns `DeflectChain`; client cannot reset it |
| EX-02 | Rhythm tap at 300–330 ms | TIM-P06 | Bounded by a creator decision; record deflect rate on ordinary and perilous |
| EX-03 | Dodge-refund loop in a lingering hazard or a burn | Dash every pulse in MagmaWake; dash on each 1 s burn tick from `SpellEffects` | At most one refund per dash; stamina after N dashes ≤ before; Qi gain bounded per second; no full-distance dash chain sustained by hazard pulses alone (or an explicit decision that it is allowed) |
| EX-04 | Multi-source refund | One dash through three adds' heavies and an area pulse at once | Paid once (`EvadePaid`) |
| EX-05 | Colluding duel partners farming Qi | A swings heavies, B dodges, 60 s | Qi is per life and not persistent; confirm no reward, progression or Essence changes |
| EX-06 | Sprint against grabs | Sprint past Chimera/Titan grab | Today: sprint ≥ 24 studs/s whiffs any grab with no dodge. The check reads client-owned `AssemblyLinearVelocity`, so a modified client can report speed and never be grabbed (MP, modified client). Use server-side displacement over the last ticks instead |
| EX-07 | Stun-lock | Monk lights on a passive player (13 hits in 4 s, `OMNI_COMBAT.md` §5 Q2); a player riposte chain after C-recoil fix; deflect → riposte → deflect loops in PvP | Light-hitstun defend point at 100 ms still lets the defender answer; recoil cannot chain into recoil without a fresh earned deflect; `MobSpacing` `TurnMax` 3 s still frees the target |
| EX-08 | Riposte guaranteed against a fighter with hyper armour | Deflect an armoured heavy, then riposte (C4 with recoil fix) | No `RecoilUntil` set when there is no recoil, so the armoured attacker still guards normally |
| EX-09 | Counter-hit stacking | Evade, then hit with rear critical and counter (×1.5 × 1.25) on a boss's ordinary swings; two players both evading | Damage multiplier bounded as designed; only the credited evader gets it |
| EX-10 | Projectile parry posture farm | Parry 0-damage projectile calls after C5 | Caster takes no minimum reflect from a 0-posture call unless intended |
| EX-11 | Forged intents | Modified client sends Deflect/Dash with `pressTime` far in the past, aim vectors of length 0 or NaN, 100 intents a second | Press clamped to receipt − 150 ms (T-IN-03); aim with no length falls back to body yaw; rate limit drops extras with a terminal record; no NaN in `AsuraStrike` |
| EX-12 | Dash distance and position | Modified client moves the body farther than the grant during a dash, or keeps i-frame timing while not moving | Server grants i-frames by time only; check there is a server bound on displacement per dash (none was found in `CharacterService`; only `MAX_SWEEP_TRAVEL` for sweeps). Flag for static review |
| EX-13 | Facing spoof | Client turns its body to face every attacker instantly to make every contact parryable | Facing is read from the server's lag history of the client-owned root; record how fast a body can turn while `Deflecting` (client rules forbid it, the server does not check) |
| EX-14 | Rewards | Kill a miniboss after any of the above | Essence and flags paid once (`test_salt_road_bandits` 60/kill, 400 once), server-side only |
| EX-15 | Respawn carry-over | Die with `EvadePaid`, `DeflectQiAt`, `RecoilUntil` or `EvadedBy` set | All reset; no counter-hit or refund on the new life |

---

## Gate: minimum set before a Development save

**SR**
- Every caller of `ApplyArea` and `ApplyBossAttack` still gets the outcome it branches on (spells, burn, Wyrm gust).
- Every new fighter field is reset in `Rules.restore`, on respawn and on boss phase change.
- `AsuraTelegraph` format unchanged, or `TutorialService.perilous` updated with it.
- Tutorial, `CombatSettings` and `CombatRules` comments match the new rules.

**LR**
- `bash tools/verify_all.sh` with `ASURA_BUILD_OUTPUT=work/verify.rbxlx`.
- `test_combat_styles`, `test_perilous_guard` (with line 209 replaced, not deleted), `test_stage2_timing`, `test_stage2_closure`, `test_omni_combat`, `test_combat_contact`, `test_asura_stage2` (line 183 updated for C4), `test_salt_road_bandits`, `test_stair_deserters`, `test_boss_encounters`, `test_boss_mixup`, `python tools/qa/mutation_stage3.py`.
- New: T-MX-02 riposte Hit; T-MX-04 link budget (if C6 lands); TUT-02 telegraph parse; EX-03/EX-04 refund bounds; MP-04 trade/evade.
- `combat_answer_table.luau` and `combat_frame_table.luau` regenerated, beside the stamped baselines.

**S1 (Windows Studio, one client, digest-verified)**
- CAM-01, CAM-02, CAM-06, CAM-07.
- TIM-P01, TIM-P05, TIM-P10, TIM-P11, TIM-D01, TIM-D03, TIM-D07 at 0 and 100 ms lag.
- BOS-S01–S05, BOS-S07, BOS-T01, BOS-M01.
- TUT-01 full run on a fresh profile.
- Death and retry on one boss.

**MP (two real clients)**
- MP-01 (12/12), MP-02, MP-03 at RTT 0 and 120 ms, MP-04.
- BOS-S06 Shen barrier.
- LOB-01 lobby.

**DH (human and hardware: cannot be automated)**
- **HUMAN:** the creator plays the baseline build before the change and the final build after: B1, one group, Shen. Separate feel notes for parry, dodge and strike.
- **HUMAN:** BOS-T02 Twins, three runs.
- **HW:** keyboard and mouse on this PC with frame times; a gamepad if one is attached. Write down which of these were not run. The phone checks (touch guard timing, lock switching) are **DEFERRED (mobile)**.

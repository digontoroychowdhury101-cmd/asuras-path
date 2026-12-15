# Combat Systems verification record

Five kinds of evidence, kept apart. A row here says what was run, on which commit, and what it showed. Nothing is carried from one kind to another.

## Batch 1: deflect recoil, tap limit, clean-dodge reward (commit `c4d1c38`, branch `claude/combat-systems-8be57a`)

| Rule | Before (`a363b31`) | After |
|---|---|---|
| Counter after a timed deflect | The attacker's recoil counted as a guard. A Jian light 117 ms later was Blocked for 0.8 | The recoil neither guards nor lets the attacker deflect. The same light is a Hit for 8.0 |
| Guard tapped five times a second | 25% of Jian lights deflected, 75% blocked | 0% deflected, 100% blocked. Past a chain of two rapid presses the press only guards |
| Guard tapped three times a second | 37% deflected | Unchanged at 37%. Presses 317 ms apart fall outside the 300 ms chain window. Held for tuning against the Studio baseline |
| Qi from one press that meets two contacts | 30 | 15, paid once per press |
| Deflect pressed 125 to 150 ms early against a blockable area pulse | Hit for 20 | Blocked for 4, at the mistimed-deflect stamina cost |
| Dash or roll through a heavy, an area pulse or a boss grab | 6 stamina spent, nothing gained | Stamina back, 5 Qi, dodge-spam decay cleared, once per dash |
| The dodger's counter into that heavy's recovery | Blocked for 0.8 by a foe that guards at once | CounterHit for 10.0. A dodged committed swing cannot cancel its recovery into a guard |
| Dodging a light | 6 stamina | Unchanged: lights pay nothing, so dodging everything is not free |

Source: `ANSWER_TABLE_BASELINE.md` and `ANSWER_TABLE_BATCH1.md`, both printed by `tools/combat_answer_table.luau` through the real `CombatRules`, the first against `a363b31`, the second against the changed rules.

## Batch 2a: aim (commit `c350c4b`)

| Rule | Before | After |
|---|---|---|
| Locked on, a second foe at your side, move input pointed at it | The strike went at the locked foe | The strike goes at the foe the input points to, if it is within 40 degrees of the input and 13 studs (`StrikeGeometry.flankAim`). The lock itself does not move |
| A strike pressed during a dash | It left along the body's facing | It goes where it was pointed, on the server and in the client's prediction |

## Batch 2b: follow-up turn, dash prediction, boss contact (commit `361fec9`)

| Rule | Before | After |
|---|---|---|
| Turn allowed between two swings of a player's combo | One shared rate for every weapon | A floor by weapon weight: 90 degrees unarmed, 72 Jian, 63 Dao, 30 Guandao (`StrikeGeometry.linkBudget`). Enemies keep the shared rate |
| Client prediction of the next dash after a paid dodge | Refused inside 1.25 s, so the dash started a round trip late | Predicted at once (closes TIM-D07) |
| A boss knocked out or removed with a contact still queued | The contact landed | Ignored |

## Review fixes for batch 1 (commit `073fdfe`)

The Opus review of the integrated batch 1 diff reported nine findings. Five were fixed:

| Finding | Fix |
|---|---|
| Burn ticks, zero-damage probes and repeating hazards paid the dodge reward | A contact with no damage or no posture pays nothing, and one source pays the same dodger at most once a second (`CleanEvade.SourceGap`) |
| The server's input buffer refused a Guard press during a recoil or a dodged recovery | The buffer holds it until the lock ends (`Rules.defenceLocked` in `eligibleFor`) |
| `couldDefend` hid a legal dash cancel, so a contact skipped its grace | It reports the dash when the root lock has ended |
| A contact held for grace could mark the attacker's next swing as dodged | The mark is set only while the attacker is still in that move |
| A recoil overwritten by another stun kept locking defence | Entering any state ends the recoil |

One was judged moot (the dash that covers the contact instant is already the dash that is paid). Three are noted, not fixed: only one dodger is remembered per attacker; a dash cancel leaves the recovery lock at its cancel frames; the client shows a recoiling foe as guarding.

## Batch 3: lag grace for boss contacts (commit `f36e9de`)

| Rule | Before | After |
|---|---|---|
| A deflect or dash pressed before a boss attack's contact, arriving after it (a player at 100 ms ping loses about half the deflect window this way) | Judged when the server resolved the contact, so the press was late | The contact is stamped with its instant and held for the player's grace, `min(ping/2 + 1 tick, 100 ms)`. A press at or before the instant counts |
| A guard raised after the contact | Not applicable (no hold) | Does not block: the contact is judged against the state it met |
| Area pulses from spells and the Wyrm gust (`Service.ApplyArea`) | No grace | Unchanged. Their callers read the result in the same frame |

## Review fixes for batches 2a, 2b and 3 (second Opus review, 8 Dec)

The review found no blockers. Confirmed and fixed:

| Finding | Fix |
|---|---|
| Invulnerability gained during a boss contact's hold (a deathblow started 30 ms after the contact) escaped it | The contact stamps the target's invulnerability when first seen (`HeldContact.Invulnerable`), as weapon contacts do |
| A block judged as of the contact replaced a guard break or hitstun taken during the hold with 0.18 s of blockstun | The block still costs chip, stamina and posture, but the worse stun stays |
| Locked on and pushing straight at the locked foe, the strike went to a bystander 24 degrees off that line | `flankAim` takes the lock's offset; the lock keeps the aim whenever the input points at it at least as closely |
| Two foes at the same angle: the pick depended on list order | Ties go to the nearer foe, then a fixed order |
| A late paid-dodge event could reset the prediction of a newer dash (not proved) | The client skips the reset while a newer dash is predicted and unanswered |
| Three hollow checks in `test_combat_styles` | Replaced with cases that exercise the rule; 9 checks added (96) |

Noted, not fixed:
- Held boss contacts can resolve out of order when a weapon hit lands between two pulses.
- A boss knocked out or removed drops its queued contacts, while a weapon contact from a knocked-out attacker still lands. The difference favours the player.
- If the server clock is snapped back by more than 0.25 s a hold can outlast its 100 ms cap, to about 0.35 s.
- A contact held in grace still lands on a player who began a deathblow inside the grace. Weapon contacts have always done this.
- Nothing offline drives `resolveBossContacts` itself (hold, settle, expiry, source KO). The rules under it are tested; the queue is for the Studio turn.

Checked and found sound by the reviewer: a held contact cannot resolve twice or hang; a press after the contact cannot change it; lying press stamps are clamped as for weapon contacts; every `ApplyBossAttack` caller is fire-and-forget; client and server agree on flank, link and dash aim; enemies keep the shared turn rate; no path pays a dodger twice or traps a fighter with no answer; nothing outside combat files changed.

## Batch 4: guard taps on a rhythm (tuning, one number)

`Posture.DeflectSpamLockout` goes from 0.30 s to 0.40 s. Presses closer together than this chain: the second has a 55 ms window, the third 30 ms, and past that the press only guards. A timed deflect or a longer pause clears the chain.

Blind taps with no read of the attack, Jian light, from `tools/combat_answer_table.luau` (the contact swept across one tap period):

| Presses | Before: deflected / blocked / hit | After: deflected / blocked / hit |
|---|---|---|
| Every 200 ms | 0 / 100 / 0 | 0 / 100 / 0 |
| Every 317 ms (three a second) | 37 / 58 / 5 | 0 / 74 / 26 |
| Every 400 ms | 29 / 46 / 25 | 29 / 46 / 25 |
| Every 500 ms | 23 / 37 / 40 | 23 / 37 / 40 |
| Held guard, for comparison | 0 / 100 / 0 | 0 / 100 / 0 |

Before, three taps a second beat a held guard outright: more than a third of contacts deflected for Qi, less stamina spent, one contact in twenty taken. After, every blind rhythm either deflects nothing or takes at least a quarter of the contacts.

What it costs a player who is reading the attack: a second press within 0.4 s of a press that missed has the 55 ms window instead of the full 100 ms. A press that deflects is unaffected, so a string deflected link by link keeps its full window on every link. Lockouts of 0.45 and 0.50 were tabled too and push the same trade further; 0.40 is the smallest value that closes the three-a-second rhythm. This is a feel number: it wants the creator's hands, and reverting it is one line.

The full table regenerated on batch 4 differs from `ANSWER_TABLE_BATCH1.md` in exactly three rows, the 317 ms rhythm against the Jian light, the Dao heavy and the boss thrust (37% deflected becomes 0%).

## Batch 5: the opening is replicated (data only)

The fighter snapshot gains `Open`, true while a fighter cannot guard or deflect: during a deflect's recoil and during the recovery of a swing that was dodged. It uses a spare bit of the existing flags byte, so the packet's size and version are unchanged. Nothing reads it yet. `CombatCallouts` still draws a recoiling foe as guarding, because the recoil is a `Blockstun`; that file belongs to the HUD owner, who has the request. Four checks in `test_combat_styles` cover the flag (104).

## Batch 6: a strike off the lock keeps the body (client only)

Review finding (second Opus review): locked on, a strike sent at a second foe was swept by the server at that foe, but the camera's locked body turn pulled the body back toward the locked foe during the windup, so the body and the arc disagreed.

- `StrikeGeometry.heldAim(aim, state, sinceSent)` and `offLock(aim, lock)`: a strike aimed more than 5 degrees off the lock keeps the body through its windup, swing and recovery, and for 0.25 s after it is sent while the fighter still reads as neutral. A stun, a guard or a dodge gives the body back to the lock.
- `InputController.FaceAttack` tells the camera the aim when it sends the strike; `CameraController`'s locked body turn (the block the orchestrator handed to this branch) turns to that aim while it is held. The camera's own framing of the locked foe is unchanged, and so is the unlocked path.
- No server change. The server already swept the aimed yaw.
- Seven checks added to `tools/test_combat_styles.luau` (111 pass). Also run on this change: omni combat 84, camera frame 31, camera shake 7, stage 2 timing, stage 2 closure 57, perilous guard 107, movement 59. The three changed files compile.
- `verify_all` (`ASURA_BUILD_OUTPUT=work/verify.rbxlx`): **clean on `b958da2`** (batch 6 merged with mainline `b0cea28`), 02:26 to 02:38 AEDT on 8 Dec, exit 0, place built (log: `work/verify_batch6.log`, not in git). It ran under the shared heavy lock, outside a quiet window.
- Not run in Studio: the batteries of 8 Dec push the player's intents on the server, so the client's body turn was never exercised. Whether the turn looks right in play is unverified.

Also recorded in `TIMING_CONTRACT.md` 5.5: telegraph countdowns end at the server impact time, the parry cue lead, the threat mark's lead, and when contact sounds start.

## Batch 7: the monk's Hanging Palm (rules and data; the monk opted in on 8 Dec)

Boss-storytelling asked for a slow, readable heavy for the Oath-Bound Monk in place of Iron Mountain Elbow, and confirmed the numbers on 8 Dec.

- `WeaponSchema`: a weapon may list `Alternates`, heavies that are validated and built like its other moves but are nobody's default. Unarmed gains `Unarmed_HangingPalm`: startup 92 base frames (66 ticks, 1.100 s), active 4 (3 ticks), recovery 34 (24 ticks, 0.400 s), so contact is at 1.100 s, the active end at 1.150 s and the recovery end at 1.550 s. It can be guarded and deflected and has no armour. Damage 14, posture 26, reach 4.2, arc 30 and lunge 3.0 are the elbow's; only the timing was agreed.
- `CombatRules`: `Stats.HeavyMove` names a heavy of the fighter's weapon to throw in place of the weapon's own. `Rules.selectMove` is the one place a heavy is chosen (the AI's telegraph plan and the server's attack both call it), so the warning and the swing agree. An id that is not a heavy of the fighter's weapon is an error at spawn. After a weapon swap the new weapon's own heavy is thrown.
- The rule batch itself opted nobody in. Players, the Sparring Phantom and every other Unarmed fighter keep the elbow. The move is in the snapshot's move list, whose indices shift by one; snapshots are not stored.
- **The monk's opt-in (8 Dec, 09:45, at the orchestrator's request).** `CorruptWanderingMonk.Stats` in `WorldDefinitions` now carries `HeavyMove = "Unarmed_HangingPalm"`, and that file's `Stats` type declares the field. Every Oath-Bound Monk in the world throws the palm for each heavy his AI picks (`HeavyChance` 0.25); his lights and stats are unchanged. It follows the two things it needed: the client mapping (`baaaed0`) and the published clip, rbxassetid://130794519613496 (62 keyframes, 1.55 s), in the monk's `AnimationCatalog` set. Two checks added to `tools/test_combat_styles.luau` (139 pass): a fighter built from the monk's own row selects the palm, and he is the only foe whose row names a heavy, which must be a heavy of its weapon. Also run on this change, none failing: alternate heavy clip 13, quest rules 61, opening tutorial 124, overworld encounters 2,412, cast visuals 57, region essence 81, omni combat 84, threat code 53, live world mechanics 1,259, guard roster 213. Not yet seen in Play with the clip: queue item 19 reads it.
- 26 checks added to `tools/test_combat_styles.luau` (137 pass): the tick counts and seconds, the states sampled tick by tick, the default heavy of every weapon, the opt-in, the snapshot, a refused id, a weapon swap. Also run on this change, none failing: omni combat 84, stage 2 closure 57, stage 2 timing 111, perilous guard 107, combat contact 68, threat code 53, weapons and spells 406, iron bull 74, boss presentation 365, boss encounters 362, boss mix-up 115, boss harness 38, cast visuals 57, Asura stages 1 to 3, movement 59.
- Thrown in Play on 8 Dec (changed-build turn, `e9836b5`), through the probe setting `HeavyMove` on a spawned monk: contact at 1.100 s (the server reports 1.117 s when it is deflected or evaded and 1.150 s when it lands or is blocked), guarded 6 of 6, deflected 6 of 6, evaded 5 of 6 with 6.0 stamina paid back, 12.6 damage unanswered. No clip was in the build, so nothing was watched. Rows: `changed-e9836b5/hanging_palm_seeded.txt`.

## Batch 9: a light keeps its foe through the body's travel, and strikes from the body to the tip (8 Dec, offline only)

Two faults with one symptom, a Light that misses a foe inside its reach. Both were reproduced with the server's own `aimStrike`, `commitStrike` and `resolveContacts` and the real `LagCompensation` (`tools/test_omni_combat.luau`, section 8c). Neither has been read in Studio yet; that is Studio item 19c.

**Settle (aim out of a dash).** The orchestrator's provisional rule: the Light settles its direction at its first active frame, toward the foe it is facing, within a narrow cone; reach unchanged. What was built, with the numbers in `CombatSettings.Tracking`:

- *Which swings:* those pressed out of a dash (while dashing, or within `SettleAfterDash` = 9 frames of the dash's end) that have no windup turn of their own, a startup within the 9-frame commit lead (0.15 s). Anywhere else the pressed line stands: the Opus review showed that two fighters walking the same way would have been missed by a line turned onto the spot the foe had left. That is 33 light-chain moves (startup 0.083 to 0.150 s): every light of the Jian, Dao, Twin Daggers, War Fan, Chain Scythe, Catalyst, Prayer of the Defiled, Heaven-Piercing Guandao and bare hands, and the Guandao's first two. The Odachi, Bone Cleaver and Iron Bull Maul lights, the Guandao's third, and every running attack, heavy and weapon art turn with the body during their windup and are untouched.
- *Which foe (the cone):* at the press, the hostile body nearest the pressed line, within `SettleCone` = 20 degrees either side and no further than the move's reach plus `SettleCarry` = 6.5 studs (a dash covers 6.4 studs in a light's 0.10 s windup). No such body, no settle.
- *Which frame:* once, at the first active frame, as the yaw is committed. Nothing turns during the active frames.
- *How far:* the line turns by the angle the attacker's own travel moved that spot through, at most `SettleMaxTurn` = 60 degrees. The spot is where the foe stood at the press. A foe that left it is not followed, and a press that was 18 degrees off its foe stays 18 degrees off, so this is not aim assist and a sidestep works as before.
- *Why 60 and not the cone:* a side dash cancelled into a Light carries the body 3 to 5.6 studs during the windup, which is 25 to 40 degrees at 6.6 studs and more when closer. A 20-degree limit would leave the fault in place. The cone stays narrow because it only decides which foe the press meant.

Checks: standing still, a light at 6.6 studs lands; carried from 1 to 5.2 studs sideways in the windup with the foe 6.6 studs away at the first active frame, the pressed line misses (the reproduction) and the settled swing lands; a foe that slid 6 studs aside during the windup is missed either way; a 5-stud carry (48 degrees) lands; the turn stops at 60 degrees; a body standing on the spot turns nothing.

**The arm behind the blade (point blank).** The server sweeps the baked blade, hilt to tip, and a stepping clip carries the hilt ahead of the root: 4.2 studs for the Jian light. A foe nearer than about 3.2 studs stood inside the blade and was never touched (offline: misses at 0.8 to 3 studs, hits from 3.5 to 9). `resolveContacts` now also sweeps from where the arm leaves the body (`StrikeTrajectories.arm`, the generic path's hilt at 0.8 studs) to the hilt, when the blade is baked. The far end is the same. Checks: a standing light lands at 1, 2, 2.5, 3, 4, 6.6 and 8 studs and misses at 9.5; a foe that stepped 3 studs aside from 2.5 studs is not touched.

Suites after both and the review fixes: omni combat 108/0, combat contact 73/0, stage 2 timing 111/0, stage 2 closure 57/0, stage 3 motion 284/0, combat styles 139/0, colosseum runtime 135/0, jian heavy presentation 106/0, boss presentation 369/0, iron bull 74/0, slice audio hooks 164/0, Asura Stage 2 passes.

Known limits, from the review (`REVIEW_LOG.md`): out of a dash, a foe carried the same way as the attacker is missed where the old line would have landed (both dashing together is rare; the spot rule is what stops a Light following a dodge); of two foes in the cone the one nearer the line is noted, whatever their distances; the cone's range uses the move's reach, not a scaled model's.

Not covered: enemies and duels use the same code, so an enemy's light now also lands on a player hugging it; no balance read has been taken. The client's debug outline still draws the blade only.

**Full local verify, 8 Dec 15:47:19 to 15:51:34 AEDT: SUCCESS on `a822116c`.** That commit is batch 9 with its review fixes, the mobile-deferral record and a merge of mainline `489d70a3`. `verify_all` ran all 14 steps in this worktree under heavy.lock (queue entry 30) and built `work/verify.rbxlx` (432 mapped sources). A first hold at 15:45:02 on `2f0f7304` failed at step 10 after 19 seconds: `tools/test_review_regressions.luau` stubs `weaponSegment` by hand and had no stub for batch 9's `armRoot`. One stub line fixed it (21 checks pass). This is static and local evidence only; batch 9 has not been read in Studio.

### Server cues for the VFX kit (8 Dec, `1b2a4c39` and `795f197d`)

The orchestrator's 17:22 slice: cues only, nothing drawn. `BossAttackService.strike` sends one `BossStrike` per pulse at contact (move, kind, element, server time, pulse, ground point, origin, yaw, radius, arc, width, height, and `hits`: the fighters the shape caught, an empty table for none). `AIService.publishTelegraph` and `scheduleShockwave` add kind, radius and the foe's ground position to their Telegraph cues (plus arc and yaw for a swing, width for a lane). No rule, damage or timing change. Field definitions and five findings for the kit are in the shared note `combat-vfx-server-cues-2026-12-08.md`.

- Local: `tools/test_vfx_cues.luau` 618/0 (payload shapes: types, finite numbers, the hits list). The suites that load or cut text from the two services pass unchanged.
- **Full local verify, 8 Dec 17:49:20 to 17:55:05 AEDT: SUCCESS on `795f197d`** (the two commits on mainline `185afb68`), under heavy.lock, queue entry 41.
- Studio: not run. Nothing reads `BossStrike` yet. One visible change is unseen: an encounter boss's weapon Heavy and Perilous telegraphs and AIService shockwaves now carry a `kind`, so BossEffects draws its existing warning ring for them.
- `hits` lists who the shape caught, not who took damage: the contact resolves later, after any lag grace.

### VFX cues, round 2 (8 Dec, `fbabd65c`, `3bab9387`, `6373cd36`)

The orchestrator's 18:29 order. Cues, attributes and one client guard; no rule, damage, timing, reach, targeting or wire-format change. Field definitions are in the shared note `combat-vfx-server-cues-2026-12-08.md`, sections 6 to 8.

- Decisions: BossEffects draws a warning ring only where the hit is a circle (no ring for a weapon cut under 360 degrees, a thrust, a lane or a thrown wave); `ShockwaveLock` is sent once when a thrown wave or a lane stops following its target; WeaponTrails colours are keyed by weapon id.
- Boss gaps: every later pulse of a boss warning carries the first one's shape and a pulse number; a ritual is warned at its arena's centre; `motion` on the first warning; `BossOrbit` and `gust` for the Wyrm; Wu's `BossTeleport` carries where she left; `BossDeathblow` with `phaseBreak`; Earth and Magma colours. `AsuraAIMode` already covers mob alert. ThunderQuickstep's catalogue element was left alone.
- Player side: `WeaponEffect` (Pull and Launch connect), pillar `points` on `SpellRelease`, `WardBreak`, `HealDrink`, `HealComplete`, `HealInterrupted`, `BurnUntil` and `BurnStacks` attributes, `DashDetail`. Written by one Sonnet subagent in a scratch copy, reviewed and adjusted here.
- Local: `tools/test_vfx_cues.luau` 786/0 and `tools/test_vfx_player_cues.luau` 133/0. Each new check was shown to fail by breaking its code (eight breaks in the first suite, four by the subagent in the second).
- **Full local verify, 8 Dec 19:22:32 to 19:31:04 AEDT: SUCCESS on `2d183874`** (the three commits merged with mainline `46729ce2`), under heavy.lock, queue entry 46.
- Studio: not run. Visible changes still unseen: the Titan's warnings in ember and molten orange; MagmaWake's ring at the arena's centre; later pulses of multi-hit boss moves drawn where the first was; ring shockwaves from an encounter boss's AIService specials; violet and jade trails on the twin daggers and the catalyst.

### Boss pacing (9 Dec, `e069499a`, `7b1757a8`, `2941cc30`)

Asked by the Titan session after the creator saw the Titan glide (8 Dec). Four opt-in knobs; a boss that sets none is unchanged. The Titan's values live in its own files (BossRoster, BossAttackCatalog) and land with the Titan session's commit.

- `Rest` (phase, BossTactics): free seconds after an attack ends, however it ended, before the next attack or a gap closer may start. AttackInterval still counts from an attack's start; the later of the two wins.
- `Hold` (move, BossAttackService): the boss is let go that many seconds after the move started while its hazard runs on. A released hazard survives the next attack and a flinch; it ends on stance break, deathblow, KO or cancel.
- `MoveSpeedCap` and `TurnRate` (boss definition; CharacterService.SetMotionLimits, set by AIService at spawn): a ground-speed cap, and a turn limit that replaces the skin's turn rate. A body with a turn limit turns every sim tick at its limit toward the point Face last named (AutoRotate off; the aim lapses 0.25 s after the last Face), turns toward its goal when the AI walks it without facing it, and in neutral stands and steps round while it faces more than 60 degrees off its path, for at most 1.5 s.
- AIService: a boss with a `TurnRate` has no dash away, back-step or strafe; it closes or holds its ground.
- Local: `tools/test_boss_pacing.luau` 65/0 on the real BossTactics, BossAttackService and BossHazards with stub entities, and on the CharacterService functions cut from source. Each of 26 single-line breaks of the code made it fail.
- **Full local verify, 9 Dec 01:16:50 to 01:21:46 AEDT: SUCCESS on `f5d4bd03`**, under heavy.lock, queue entry 51 (slot 51b).
- That head did not hold the Titan's values (his commit `d36684c2` landed a minute before it). Merged with them, `test_boss_allowed` and `test_boss_hazard_cancel` failed: with `Hold = 3.7` on World Tremor the boss is let go while the rings travel on, and `BossAttackService.lastImpact` returned nil from then. Fix `b0932b58`: `lastImpact` also reports a hazard a Hold left running, at its last-pulse time, until the hazard ends, so the Twins' one-perilous rule and the party-rescale guard act as before. `test_boss_hazard_cancel`'s "runs its course" loop now follows the hazard, not the boss being busy. `test_boss_pacing` 67/0, 28 breaks caught.
- **Full local verify with the Titan's values, 9 Dec 02:20:18 to 02:24:51 AEDT: SUCCESS on `b16c14b9`**, under heavy.lock, queue entry 51 (slot 51c).
- Studio: not run. The Titan session measures the longest stand while chasing and the yaw step per client frame in its Play walk.

### Boss music (9 Dec, `b431573e`, `4e3c072f`)

The audio plan's three code gaps (outputs/research/vfx-standards/specs/AUDIO.md 4.2). No track exists yet, so nothing new is heard until the themes are generated and uploaded with the creator's yes.

- Twins second act: `BossEncounterRules.scoreTracks` names the theme and, from intensity 2, the `_P2` track for Shen, Baize, Wu and the Twins. `BossMusic.set` asks that rule and no longer reads the animation prewarm, which the Twins stay off.
- Miniboss theme: AIService tells each player once (`MinibossEngaged`) when a mob with a Reward fights them or they strike it, and tells everyone (`MinibossDisengaged`) when it returns, idles, patrols or is removed. InterfaceController starts `BossMusic_Miniboss` on the first engage while no boss fight is on and stops it on that mob's disengage or KO. With no such Sound in the place nothing plays; a miniboss has no drone fallback.
- Stinger duck: `BossMusic.duck(score, decibels, seconds)`. Every score track plays through one SoundGroup nested in the Music bus; the duck sets that group's volume (12 dB is 0.251), holds, and returns over 30 ms. Nothing calls it until the stinger cues exist.
- Local: `tools/test_boss_music.luau` 57/0 on the real BossMusic (stub sounds, tweens and timers) and the AIService hook cut from source. Each of 33 single-line breaks of the code made it fail. `test_boss_rewards` and `test_twins_orders` now slice the real helpers.
- **Full local verify, 9 Dec 03:10:51 to 03:16:16 AEDT: SUCCESS on `4ccf6bf0`**, under heavy.lock, queue entry 54 (slot 51d).
- Studio: not run. A nested SoundGroup's gain multiplying its parent's is engine behaviour the stubs do not show; it needs one listen once a track exists.

### The floor a boss fights on, and the Titan's pace (9 Dec)

Found in Studio turn c19: on a reserved site a boss's warnings were drawn at Y 0 and its hazards measured a player's height from Y 3. In the Titan's hall (floor Y 154) the rings were under the floor, and WorldTremor and MagmaWake could not hit: every player read as about 150 studs in the air. Baize and Wu would have the same fault at their sites.

- `BossAttackService.fightFloor`: Shen's lake and a court keep the spawn's height, the old arenas keep Y 0, and a boss on a reserved site (`Inactive`) is measured where he stands (root height less HipHeight and half the root). The first standing measure is kept for the fight. In the air, anchored or more than 8 studs from the spawn's guess, the guess (`Spawn.Y - 3`) is used and not kept.
- The Titan's `MoveSpeedCap` goes from 17 to 11 studs/s (Titan session's clips-live rerun: RunForward plays at 1.88 and 4.1 steps a second at 17, 1.22 and 2.7 at 11, no in-clip slip at either). The player walks at 22.4, so he closes only on a player who stands; WorldTremor carries his range.
- Local: `tools/test_boss_pacing.luau` 77/0, with 11 new checks on the real BossAttackService and BossHazards (ring at 154, a standing player hit, a player 12 studs up missed, the guess in the air, the measure kept, a perch and an anchored body refused, old arena and lake unchanged). Five single-line breaks of the rule each failed it. The 17 suites that load BossAttackService or BossRoster pass.
- verify_all: FAILED 11:26 on one text pin in `test_twins_court` (it quoted the old line; repinned in 84c7d1ea), then SUCCESS 11:48:21 to 11:52:46 on e9aa833e, 207 suites. Landed on mainline as 307f406a.
- Studio: not run.

### Twins re-space from the partner's landing mark; a site boss's weapon-art wave (9 Dec)

- `AIService` idle re-spacing and the walking engage point now read `BossMotion.standing(partner)`: the partner's landing mark while its lunge is planned or under way, its root otherwise (Wu's 48c gave lunges the same rule). An idle Twin clears a landing mark before the lunge arrives, and a walker does not head for it.
- `AIService.releaseShockwave`: a boss on a reserved site throws a weapon-art wave from his own floor's standing height (`BossAttackService.floor`), not an arena's Y 3. The same fault as the fight floor above; no site boss lists such a wave today.
- Local: `tools/test_boss_pacing.luau` 88/0. The three blocks are cut from AIService and run on stubs (11 new checks); undoing each of the three changes failed it. Ten related suites pass (twins court, monastery, orders, iron bull, boss depart, allowed, hazard cancel, root ownership, live world mechanics, grave robbers).
- Studio: not run. Owed: two Twins lunging and walking together, on a recording.

### Lock and aim follow the drawn body (9 Dec, with perf-lag's RootFollow)

- `CameraController.drawnPosition(entity)`: `RootFollow.drawnPosition(model)` when the follow draws that NPC or boss, else the replicated root. The lock point, the target pick and switch (screen positions), and `InputController`'s attack aim, flank aim and strike-aim hold read it. Lock range and break range stay on the replicated root. The follow is dark (off unless the LocalPlayer attribute `AsuraRootFollow` is true), so nothing changes for players today.
- Local: `tools/test_omni_combat.luau` 115/0 (7 new checks; the function is cut from the source and run on stubs, and dropping the drawn read failed it). Camera frame 31/0, camera shake 7/0, input map 589/0, threat code 54/0, root follow 51/0.
- Studio: not run. Owed with perf-lag's F1s: lock ring and aim on a walking Titan with the follow on, and an NPC that stops dead.

### The PERILOUS banner gives an order (9 Dec, from the c19 critique)

The banner read "▲ PERILOUS — AIR GLIDE ▲" under the Titan, and the critique took Air Glide for his move. It now gives the order: Air Glide "GLIDE OVER IT", Double Jump "JUMP TWICE", Deflect "DEFLECT IT", Slide Dash "SLIDE AWAY", Bullet Jump "SLIDE-JUMP OUT", Evade "DASH THROUGH" (`BossEncounterRules.CounterCall`, shown by `CombatHud`). The counter ids, the key hint after the dot and the plate over the boss ("AIR GLIDE!") are unchanged. The longest line grows by four characters. The HUD owner's session has ended, so Combat made the change; the words are one table if the creator wants others.
- Local: `tools/test_boss_presentation.luau` 443/0 (12 new checks: every attack kind's banner is an order, upper case, at most 20 characters, never the counter's name). Counter callout 74/0, hud layout 276/0, device layout 90/0, opening tutorial 124/0.
- Studio: not run. Owed: one still of the banner with and without the key hint.

### verify_all for the four changes above (9 Dec)

SUCCESS 12:16:21 to 12:24:56 on 1e5ca1fc (ca1593bd merged with mainline bb79cdae), 207 suites, heavy lane entry twinspace-1203. It covers the Twins re-spacing, the site boss's wave floor, lock and aim on the drawn body, and the banner orders. Studio: not run; the recorded Titan check is queued in the studio lane as c21-1213.

### Boss-music intro playback (10 Dec)

`BossMusic` plays a theme's intro once and then its loop from the top with no fade, when SoundService holds a Sound named `<theme>_Intro` (for example `BossMusic_GrandmasterShen_Intro`, `BossMusic_GrandmasterShen_P2_Intro`). With no such Sound it plays as before. The loop is the score's track from the start, so the crossfade, keep and duck rules are untouched; the intro follows the loop's volume and speed, so a crossfade or a stop fades it too.

Local: `test_boss_music` 62/0 (5 new: the intro plays once at the loop's level while the loop waits, a repeated set starts nothing, the loop starts when the intro ends, a stop fades both, an intro ending after a stop starts nothing). Not checked: nothing heard. No intro is uploaded yet (the ledger holds the 11 intros for the monthly upload quota), so no fight plays one. The hand-over from intro to loop waits on the Sound's `Ended` event, so it can land a frame late; whether that seam is audible needs a listen in Studio once an intro is in the place.

### MeteorPounce's dive limit, and Wu's travel data (10 Dec)

**Dive limit** (orchestrator's ruling, provisional: a plunging dive is not a glide, so 100 studs/s across the floor, not 50). `BossMotion` starts the fall early enough to keep to it, and `Motion.plungeImpact` moves the impact later for a far landing; `BossAttackService` warns for that time. The rise (to 30% of the 2.1 s windup) and the hold on the column (to 65%) keep their time.

| Target | Dive | Lands |
| --- | --- | --- |
| Arena centre (72 studs from the column) | 0.735 s, 98 studs/s, as before | 2.1 s |
| Farthest landing in his arena (163 studs) | 1.63 s, 100 studs/s | 3.0 s |
| No built column | leaps straight, unchanged | 2.1 s |

Local: `test_boss_bound_caps` 30/0 (6 new, on the real flight module over a grid of 121 targets in Baize's arena: fastest dive 100.0 studs/s, the rise and hold times, the dive length rule, the centre target, the unbuilt site, the warning's pin). Earlier figures in this file (78 studs, 106 studs/s, 188 and 256) measured to the mark and the arena corner; the body lands short of the mark and the arena clamps the corner. Not checked: whether a 3 s pounce reads as a dive or a drift, and how the clip looks slowed to land on a later impact. Both are the Titan session's recorded check; if it drifts, the answer is a shorter reach.

**Wu's travel data** (asked by the Wu session, data only): `Locomotion.SovereignWu` (8, 13, 8, 8, 8), `Turns.SovereignWu`, and `Rules.Floats.SovereignWu` (Takeoff 0.55 s, Land 0.9 s) for the hook Wu writes in `BossAnimations`. Her gait and turn clips are not committed yet, so these slots resolve to nothing until they are. `test_boss_presentation` 462/0 (4 new).

### Wu's blink in two beats, and the Wyrm's slots that never apply (10 Dec)

**Wu's blink** (`BossTactics`, asked by the Wu session). The cornered-oracle branch used to send its cue and teleport on one tick, so no clip could show a gather. Now:

| When | Server | Cue |
| --- | --- | --- |
| t0 (cornered inside 16 studs, cooldown up) | `StopMoving`; the step holds her: no move, no new attack | `BossTeleport` with `stage = "gather"`, `at = t0 + 0.5`, landing as `tx, ty, tz` |
| t0 + 0.5 | Teleports 35 studs away, facing where the player now stands (it used to turn her to -Z) | `BossTeleport` with `stage = "arrive"` and today's `x, y, z, ox, oy, oz`, sent before the move |
| to t0 + 0.9 | Recovers 0.4 s, as before | |

Rules: a hit during the gather lands and she still goes; a knockout or a broken stance cancels it, and it does not fire late. She is not invulnerable in the gather (she is for the 0.4 s after landing, as before). The cooldown stays 7 s, counted from the gather. The gather cue has no `x, y, z`, so today's client draws one bloom at her feet for it and the usual bloom and shade on arrival; the Wu session keys its clips and effects to `stage`.

Local: `test_wu_blink` 11/0 (the real tactics step on stubs: gather, hold, vanish, facing, recovery, hit, knockout, broken stance); `test_vfx_cues` 789/0 (3 new pins). Studio: not run; the clip, the effect and the feel of a 0.5 s tell are the Wu session's recorded check.

**Not applicable slots** (`BossAnimationRules.NotApplicable`, `Rules.applies`, asked by the Wyrm chat). Skarn's GuardLoop, GuardHit, TurnLeft, TurnRight, WalkBackward, StrafeLeft and StrafeRight are marked: `updateWyrm` never guards, and a flying look's gait comes from `BossFlight.gait`. `Rules.status` counts only slots that apply. Local: `test_boss_presentation` 458/0 (4 new: the seven names are real gait or guard slots, live slots and other looks still apply, the flying gait never returns a marked slot over 350 sampled states, the status count).

### Baize's gait, turn and contact rules (10 Dec)

`BossAnimationRules` now lists Venerable Baize: `Locomotion` (walk 1.5, gallop 6.5, back 1.1, strafes 1.2 studs/s at scale 1, both forms), `TurnRates` 50 with `Turns` true, and `Contacts` (Strike 0.5, FeralClaws 0.9, RidgeMaw 1.15, MeteorPounce 2.1, Transform 1.55). Values are the Titan session's bake (BAIZE_ANIM_AUDIT.md). `BossRoster` gives him `MoveSpeedCap = 18`.

Speeds against the ground, at his roster scale of 1.5:

| Gait | Planted range (playback 0.45 to 1.9) | What the server asks of him | Result |
| --- | --- | --- | --- |
| Gallop | 4.4 to 18.5 studs/s | 15.7 engaging, 12.3 in combat pace, 22.4 when far off (uncapped) | 22.4 slid; capped at 18 (playback 1.85) |
| Walk | 1.0 to 4.3 studs/s (the rules hand over to the gallop above 3.6) | patrol 8.5 and up, so he gallops | From 3.6 to 4.4 studs/s the gallop plays at its floor and the paws outrun the ground by up to 22%; he only passes through it while speeding up or slowing |
| Strafe, back-step | to 3.4 and 3.1 studs/s | combat pace 12.3 | Slides if he strafes or backs off at combat pace. The Bull, Zhao and Shen have the same gap today |
| Turn | 30 to 70 deg/s (clip 50, playback 0.6 to 1.4) | the skin's turn rate (220 unless the skin says otherwise) | Faster turns outrun the clip. No `TurnRate` set: naming one also removes his strafe and back-step |

MeteorPounce against the 50 studs/s bound rule: it does not meet it. The Pillar flight goes to the pillar opposite the target in the first 30% of the 2.1 s windup, holds, and comes down in the last 35% (0.735 s). The pillars stand 60 by 50 studs from the arena's centre, so the descent to a target near the centre is about 78 studs, 106 studs/s, and to a far corner up to 188 studs, 256 studs/s. Where the site has no built column it leaps straight at the mark over the whole windup: 40 to 80 studs is 19 to 38 studs/s. His clip is airborne 0.22 to 2.05 s; the server flight starts at 0, so a `Depart` of 0.22 would hold the root through the coil (not set).

Local: `test_boss_presentation` 454/0 (11 new: contacts on catalogued windups, the rates, both forms, the cap inside the gallop's range and unclamped, no TurnRate, the 50 deg/s turn); every suite that reads Baize or the gait rules passes (19 run). Studio: not run; the Titan session's recorded Baize check follows the landing.

Full verify: `verify_all` SUCCESS on 029923d0 (this change merged with mainline c5885087), 15:14:35 to 15:26:51 on 10 Dec, 209 suites, 0 failed; pushed to the branch. It also covers the running charge's server half below.

### A running charge: the server half (10 Dec)

`BossMotion.begin` takes a run (`Bound`, `Speed`): a Lunge with a depart runs whatever lies beyond the bound's reach on the ground first, timed to reach its take-off point as the feet leave, then bounds as before. `BossAttackService.start` passes it for a ShieldCharge that has `Depart` and `Run`, and adds `Run` to the charge's limit; the catalogue type gains `Run` and `RunSpeed`. No listed move carries `Run`, so nothing in play changes.

Why it is not switched on for Iron Charge: his clip holds planted feet for the 0.95 s the run would use, so the root would glide under it. The clips are the Twins owner's. The numbers the clip has to meet: the Bull's run cycle keeps its feet planted up to 5.25 x 1.7 x 1.9 = 16.96 studs/s, so `RunSpeed = 16` and `Run = 15` (15 studs fit the 0.95 s before the depart). Reach becomes 28 + 15 = 43, not the old 50; 50 would need a faster run cycle or a longer windup.

Local: `tools/test_boss_running_charge.luau` 25/0 on the real BossMotion with a stand-in entity (run speed, take-off on time, bound 28 studs, no backward motion, near targets unchanged, reach 43, speed inside the run cycle); `test_boss_depart` 16/0, `test_boss_bound_caps` 24/0, `test_boss_pacing` 88/0, `test_twins_court` 163/0, `test_iron_bull` 74/0. Studio: not run; there is nothing to see until a move carries `Run`.

### Studio c21: the Titan's fight on his own floor (9 Dec, single client)

Record: `c21-2eb5796b/README.md`. Combat head 2eb5796b synced into Studio from a snapshot (digest before 618622896, synced 1284163538, restored 618622896), nothing saved. All 29 Telegraph cues read y 154.0 and all 19 BossHazard cues y 154.3, on the hall floor; the client drew its rings at the same heights. 66 contacts were queued on a player standing on that floor and the stills show the player at 1 / 88 health. His walk read 11.00 studs/s on the server; his velocity is 0 through every stand on the server and settles within 0.25 s on the client. The new banner showed GLIDE OVER IT and SLIDE AWAY. agy critiqued four contact sheets (`c21-2eb5796b/agy_critique.md`). Not shown: his walk cycle and footsteps in his pauses (the walk clip does not have him in frame), Baize and Wu at their sites, two players.

### The boss bar after a boss is removed (9 Dec, from the c19 critique)

Not a path a player can reach. The bar goes up on `BossIntro` and comes down on `BossDefeated`, `BossReset` or `BossParticipantLeft`. Every end of a WorldService fight sends one: a fallen or respawning participant, a reset, a victory, teardown. A participant who walks out of bounds is teleported back inside. The c19 harness called `AI.SpawnBoss` and `AI.DespawnBoss` directly, which starts no fight and sends no end cue. No code changed. Left for the HUD owner to judge: drop the bar when the boss entity has been absent from the client's state for a few seconds.

## Evidence for the current head (batches 4 and 5 on top of `4c5fe93`)

### 1. Static review

- Opus engineering trace (`ENGINEERING_TRACE.md`) and Opus regression review (`ACCEPTANCE_CASES.md`) read the rules before the change. Both found the blocked riposte independently.
- Batch 1 as integrated had its own Opus review; its fixes are `073fdfe` (above).
- Batches 2a, 2b, the fix commit and batch 3 had a second Opus review (above). Its fixes have not been reviewed in turn.
- `luau-compile` accepts every changed module.

### 2. Local regression (offline, no Roblox runtime)

Run on batches 4 and 5, 01:50 to 02:00 AEDT on 8 Dec, each suite on its own:

| Suite | Result |
|---|---|
| `test_combat_styles` | 104 passed, 0 failed |
| `test_perilous_guard` | 107 passed, 0 failed |
| `test_asura_stage2.py` | all checks passed |
| `test_weapons_and_spells` | 404 passed |
| `test_boss_encounters` | 333 passed |
| `test_boss_mixup` | 115 passed |
| `test_boss_phase_transition` | 17 passed, 0 failed |
| `test_boss_harness` | 38 passed, 0 failed |
| `test_stage2_closure` | 57 passed, 0 failed |
| `test_stage2_timing` | 111 passed, 0 failed |
| `test_omni_combat` | 84 passed, 0 failed |
| `test_combat_contact` | 68 passed, 0 failed |
| `test_movement.py` | 59 passed |

Also passing on batch 4: `test_asura_stage1`, `test_asura_stage3`. The other suites (`test_miniboss_reward`, `test_stair_deserters`, `test_salt_road_bandits` and the rest of the 14 steps) last ran in the clean `verify_all` on `4c5fe93`.

`verify_all` (`ASURA_BUILD_OUTPUT=work/verify.rbxlx`): **clean on `ea72827`** (mainline `497951d`, which carries the published Hanging Palm clip id, plus the monk's `Stats.HeavyMove` opt-in and its project-state line), 09:49:43 to 09:53:56 AEDT on 8 Dec, exit 0, place built (log: `work/verify_monkpalm.log`, not in git). It ran under the shared heavy lock, from waiting-list entry 9.

Before it, `verify_all` (`ASURA_BUILD_OUTPUT=work/verify.rbxlx`): **clean on `cca0d17`** (batches 1 to 7 and the changed-build record, merged with mainline `9cb9269`), 07:17:54 to 07:24:08 AEDT on 8 Dec, exit 0, place built (log: `work/verify_merge9cb.log`, not in git), under the shared heavy lock. Its `src/` differs from mainline in the eight combat files only. The build tested in Studio, `e9836b5`, differs from it by mainline's own `BiomeDressing` and `ClearedGround` and nothing in combat. Before it: **clean on `26ca33c`** (batches 1 to 7 merged with mainline `4d3c2fa`), 06:30 to 06:36 AEDT on 8 Dec, all 14 steps, exit 0, place built with 422 mapped sources (log: `work/verify_batch7.log`, not in git). It ran under the shared heavy lock with nothing else running, which is why it took six minutes. This is the build the changed-build Studio turn syncs.

Before it, `verify_all`: **clean on `20922fa`** (batches 1 to 6 merged with mainline `c6da21a`), 05:20 to 05:37 AEDT on 8 Dec, all 14 steps, exit 0, place built with 422 mapped sources (log: `work/verify_merge2.log`, not in git). It ran under the shared heavy lock, outside a quiet window. This is the latest full run of every batch together.

Mainline `b50c2ae` was merged after that run (`8d0b3ff`, no conflicts; it brings Skarn's Orbit recovery of 2.5 s and the region pay scale, and touches none of this branch's seven source files). On `8d0b3ff`: `test_combat_styles` 111 passed, `test_omni_combat` 84, `test_stage2_closure` 57, `test_region_essence` 81, none failed. No full `verify_all` finished on that head: one started at 05:52 from a waiter that had survived being stopped, while batch 7 was being edited, so it was stopped at 06:00 and counts for nothing. The next full run is on batch 7, queued behind game-ui-rebuild's and the expansion loop's runs (the shared heavy-lock order), and is recorded here when it finishes. Before it started, mainline `4d3c2fa` was merged as well (`f4d0536`; one conflict, the top lines of `PROJECT_STATE.md`, both sides kept). It brings the HUD cues below and a paced `SliceDressing.build`. On `f4d0536`: `test_combat_styles` 137, `test_combat_contact` 73, `test_enemy_bars` 17, `test_hud_layout` 276, `test_omni_combat` 84, `test_stage2_closure` 57, `test_slice_dressing` 1495, `test_threat_code` 53, none failed.

Earlier full run: `verify_all`: **clean on `4c5fe93`**, 01:34 to 01:48 AEDT on 8 Dec, all 14 steps, exit 0, place built with 414 mapped sources (log: `work/verify_batch3.log`, not in git). It ran under the Blender heavy lock while Studio was held for an Edit-mode fix, with no two-player run. It covers everything except batches 4 and 5, which changed one setting, one snapshot flag and two test files after it; the protocol and rule suites below were rerun on batch 5, the boss and weapon suites on batch 4. Earlier runs, for the record:
- Batch 1: one run returned 0 but started before the last two rule edits. A second printed SUCCESS, but I had stopped one of its children because a two-player Development run held Studio (the queue's quiet-window rule). Not clean evidence.
- `361fec9`: a clean run failed at step 7. The movement harness had no `WeaponSchema` for `InputController`'s new require. Fixed in `073fdfe`; `test_movement.py` passes on its own.

### 3. Studio, single client

**Pre-change baseline: run, 8 Dec 02:41 to 03:37 AEDT** (queue item 4). Mainline `d619c37`, digest 43679271 before Play, one player, Studio focused, seeded and server-timed input against the live AI, load-affected. Monk and Unrelieved Guard, 36 exchanges per punish cell, deflect and dash lead sweeps, guard taps, dash travel. Results and labels: `BASELINE_RESULTS.md`; raw rows: `baseline-d619c37/`. In short: the riposte after a deflect was blocked 71 of 72 times, a clean dodge paid nothing and its punish never landed on the monk, and deflect taps at three a second answered 110 of 117 contacts.

After Play the digest read 1443090311: one dialogue line in `NarrativeCatalog`, written into Studio by something other than this session. No combat code differed.

**Changed build: run, 8 Dec 06:37 to 07:15 AEDT** (queue item 17). Branch `e9836b5` (batches 1 to 7 on mainline `4d3c2fa`; verify_all clean on `26ca33c`, which differs by one docs commit), digest 1281001465 before Play and again after it, one player, Studio focused, the same seeded and server-timed cells as the baseline, batteries under `heavy.lock` with the server at 60.0 Hz. Results and labels: `CHANGED_RESULTS.md`; raw rows: `changed-e9836b5/`. In short:

- The Light after a deflect hits 71 of 72 times (baseline: blocked 71 of 72).
- A dodged Heavy or Art pays 6.0 stamina back every time (baseline: nothing). A dodged light pays nothing, as designed.
- Deflect taps at 2.9 a second deflect 4 contacts across both foes (baseline 44) and take a hit on 40 of 123. A single timed deflect reads as before.
- The Light pressed when the dash state ends never landed after an ordinary move (0 of 72, baseline 1 of 72), and read as a counter-hit after the forced palm (7 of 9). Why is not established. Open finding.
- HUD cues from mainline `4d3c2fa`, watched frame by frame after Begin Journey: the OPEN mark shows for 0.17 to 0.27 s after each deflect and paid evade (9 times); the ring turned gold 0.23 and 0.29 s before a deflect on a 1.1 s windup (target 0.27 s); "CLEAN EVADE · COUNTER" shows.
- Not checked: "Guarding" hidden while Open, the armoured-contact text, the locked body turn (batch 6), ordinary keyboard and mouse input.

**Item 19: run, 8 Dec 11:35 to 12:05 AEDT.** Mainline `16063cb0` (digest 2037621199 before Play, after the restore and after cleanup) and, labelled apart, candidate-57d9221b (digest 1145460318; side branch, not merged). One player, seeded and server-timed input, `heavy.lock` for the measured minutes, server at 60.0 Hz. Rows: `item19-16063cb0/`.

- Mainline: a Light pressed at the dash's cancel point counter-hit the forced Hanging Palm 7 of 8 and the forced Dao heavy 5 of 8. Pressed when the dash state ends it landed 0 of 8 on the guard and 2 of 12 on the monk.
- The monk throws the palm as his heavy in Play, with contact reported 1.117 to 1.150 s after the windup began.
- candidate-57d9221b: the rule fired on every paid evade (15 of 15) and its running attack whiffed 15 of 15. The likely cause is the probe's late dash leaving the foe inside the blade's near end; not tested.
- These rows read timing, not distance: the probe's dash is pushed by the server and reaches the client about 0.23 s late.

**Turn c19 (items 19d, 19c, 18s): run, 9 Dec 03:19 to 03:48 AEDT.** Development as Wu's Twins upload left it (`5f435d67` plus Wu's unlanded Depart edits in 8 scripts; nothing synced by this session), digest 2067737451 before and after Play, one player, Studio focused, untimed, nothing saved. Results and logs: `c19-5f435d67/`.

- Warnings: the Titan's WorldTremor (Earth, r=240), MagmaWake (Magma, r=135, at the arena centre) and CryptHand (no element) each drew a ring in the cue's colour at the cue's place. Frontal cuts (10 `WeaponCut` Telegraphs) drew no ring, as designed. Thrust, lane and thrown-wave warnings did not occur and are not read.
- **Finding: the Titan's rings are drawn at Y 0 to 0.3, about 154 studs under his hall floor**, so a player cannot see them. `BossAttackService` uses `boss.Spawn.Y` only for a boss with a Summons or Court gate and 3 otherwise. Not fixed yet: the file is held until Wu's 48b lands.
- Trails: TwinDaggers 12 beams, white to (139,66,221); Catalyst 32 beams, white to (83,241,208).
- Blazing Sun silhouette: 58 parts, worst gap 0.455 studs, no constraints or unanchored parts left, so the pose is held. It is drawn for the local caster only.
- Neutral Lights from 2.5 studs with the Jian, captain probes with the opening set to "Open": m1_04 28 PASS, 0 FAIL; m1_05 40, 0; m1_06 13, 1 (the HUD's objective tracker, not a combat row). Every first strike made contact (Hit at +0.09 to +0.15 s, or Block at +0.10 s), and each captain went through knots 2, 1, KO on the first attempt.
- The Titan's root: speed p90 17.1 studs/s against the 17 cap, turn 100 degrees a second, 140 degrees in 1.5 s after a Ritual or WorldTremor exit. The client's copy of every server-owned NPC root arrives in steps in this Studio client (Titan 25.6 position changes a second, an ordinary foe 11.5).
- Recorded as eight clips. agy stalled on the mp4 files three times and critiqued two frame strips only, without audio (`c19-5f435d67/agy_critique.md`). Its window missed the fighting, so no strike row is confirmed by video. Its supported points: the Titan's empty boss bar stayed up over later banners (after a scripted move away from him, so unconfirmed as a real path), his 240-stud ring shows as a short arc from inside, and his hall is very dark.

### 4. Studio, two players

**Run, 8 Dec 07:08 to 07:14 AEDT, functional only and paging-bound** (free memory down to 16 MB, page-ins a median 10,000 a second). The OmniPvP duel (B4), two local clients, harness `2aa28d5`, a quiet window under `heavy.lock`. Table: `CHANGED_RESULTS.md`, Part 2; rows: `changed-e9836b5/B4_duel_two-player.txt`.

- Changed build `e9836b5`: 12 of 13 checks pass. A dodge cued at the heavy's windup evaded 3 of 3 and each paid 6.0; the Light after a deflect hit 2 of 2.
- It failed one check, so the same duel ran on mainline `9cb9269` in the same turn: 11 of 13. The same dodge was hit 2 of 3 there, and the Light after a deflect was guarded 3 of 3.
- Both builds fail the same check, "one air light only, then a landing recovery" (air attacks read 0, no landing owed). It is not from the rule batches: an old fault or a harness timing fault, not settled.

Studio was left on the `9cb9269` snapshot (digest 464608259, 0 scripts differ), with no QA object in the Edit model. Nothing was saved.

**Item 19: run, 8 Dec 11:56 to 12:01 AEDT, no reading, paging-bound.** The duel ran on candidate-57d9221b and then on mainline `16063cb0` in one quiet window. In both, two clients booted and the challenge was not accepted into a match, so nothing after it counts. Page-ins peaked near 97,000 a second and available memory fell to 9 MB. The harness now records the server's reason for a refused challenge. Studio was left on mainline (digest 2037621199), no QA object in the Edit model, nothing saved.

**Item 19b: run, 8 Dec 12:41 to 12:43 AEDT, functional only, paging-bound.** One duel on mainline `7b16b4a2` (digest 607091011 before Play and after cleanup), harness `1b359c88`. 12 of 13 checks: the challenge was accepted on the first try, the aimed Light hit, and the air-light check passes. B's dodge avoided A's heavy 3 of 3 by distance, with no Evade and nothing paid; B's deflect parried 0 of 4. Page-ins ran at a median 41,744 a second (max 165,039) and available memory reached 0 MB, so cues timed against the windup say little about the rules. The Light after a paid dodge was never pressed. Nothing saved. A 30 s single-client clip was recorded in the same hold for a video critique; rows and the critique's state: `item19b-7b16b4a2/README.md`.

### 5. Device profiling

Not run. The phone and touch checks are no longer owed in this push: deferred with all mobile work (creator, 8 Dec 2026: "I don't think it's worth the effort to make this mobile compatible we will work on that months down the line"). Keyboard and mouse on this PC is the target; a gamepad check stays open wherever a pad already works. No touch-control work was added and no mobile code was removed.

## Known gaps

- A recoiling foe, or one held to its recovery, is marked OPEN on its plate since mainline `4d3c2fa` (it reads the snapshot's `Open` flag), and a paid dodge and an armoured contact have their own callouts. The marks were seen to show and hide on the monk's plate in Play on 8 Dec; whether a player reads them in a fight has not been checked.
- AI foes press Deflect while recoiling and are refused. Their behaviour in that window has not been watched in Play.
- AI dodgers earn the clean-dodge refund and Qi, which feeds their weapon-art roll. Not measured.
- The tap tuning (batch 4) is measured in Play (8 Dec) but has not been felt by anyone.
- Partly settled 15 Dec: in the two-client run (PW1_RESULTS section 8), B's client Light after its dodge was paid and landed as a counter at a gap of 4.5 studs, with A in Recovery and the press 0.050 s into Dashing. That is one try, at 96-99% CPU. Whether the dodge counter can be reached from a real client's dash distance was not settled before this. Item 19 (8 Dec) showed the timing works when the Light is pressed at the dash's cancel point; the two-player reading failed under paging and is owed. Earlier note: Pressed when the dash state ends, the Light never landed after an ordinary move (0 of 72). The timing allows it: the Dashing state lasts 0.22 s, so that Light is active about 0.27 s after contact and committed moves stay in their move for 0.30 to 0.58 s. The likely limits are distance (a 14-stud dash, a 7.5-stud Jian reach) and a probe fault (a server-pushed dash on a client-owned body). The instruments for it are in (8 Dec, after the merge; not yet run): the probe's punish rows carry the gap, the player's travel and the foe's state as the Light goes active, its dash track keeps a row every tenth of a second, and in the duel the dodger's own client aims a Light at the attacker the moment the dodge is seen. Corrected 8 Dec after the merge: this line first gave the dash as 0.967 s, which was the probe's sampling window.
- A deathblow leaves an unhurt ordinary foe standing at 40% health (`DamageFraction` 0.6, pinned by `test_guard_knots` and `test_combat_contact` 10a). The expansion loop saw it in Studio on 8 Dec and its probes now finish with up to three. Whether a finish should always fell an ordinary foe is undecided; no change in this checkpoint.
- Settled 15 Dec: the duel's air-light row passed in the two-client run (PW1_RESULTS section 8: one air light, no air heavy, a move-less landing). History: it failed on mainline and on this branch alike. `Omni.Air` is in `CharacterService`, so the cause is this session's to find. A first reading points at the harness, not the rule: it reads the air counters about 0.38 s after the jump is confirmed, the landing clears them, and both runs did record one air whiff and a landing recovery. The harness now samples the counters every frame from the jump on (8 Dec, after the merge); not yet rerun in Studio.
- The locked body turn during an off-target strike is changed in batch 6 (the orchestrator handed that block to this branch). It has not been seen in Play.
- Every change here also applies between players in a duel. The scripted duel ran on it (8 Dec, paging-bound); no human duel has been played.
- The Titan's cap of 11 is seen in Studio (perf-lag's F1s run, 9 Dec, record `outputs/perf/2026-12/runs/1p-studio-2026-12-09-f1s.md`, f13dfb62): the replicated root read 10.993 studs/s at p50, p90 and max in both runs. The same run staged him at Y 210 with players held at Y 203, so its warnings read the spawn's guess (Telegraph y 156.0 on 13 rows, as the rule gives for a body held off its floor) and no hazard could reach a player. Combat's c21 then showed his rings on the hall floor (154.0) and his waves hurting a player who stands there. Still not seen in Play: Baize or Wu at their sites, and his walk cycle in his pauses.
- The Twins' re-spacing from a landing mark (9 Dec) is tested on stubs only; the walking case needs a recorded Play check.
- Turn c19 did not read thrust, lane or thrown-wave warnings, a Shen multi-pulse move, or the two-player duel rows (Light after an unpaid dodge, `press=` on deflect rows).

## Owed to other sessions

- **Monk's hanging palm strike** (boss-storytelling, confirmed 8 Dec). Built as batch 7: `Unarmed_HangingPalm`, contact 1.100 s, active end 1.150 s, recovery end 1.550 s. The client mapping landed on mainline in `baaaed0` (8 Dec): `FighterAnimations` maps every extra heavy in a weapon's moves to its Heavy slot and plays the fighter's own clip named by the `Animation` suffix (`Unarmed.HangingPalm` gives `HangingPalm`), falling back to the weapon's Heavy; `tools/test_alternate_heavy_clip.luau` (13 pass) also pins the snapshot's move id. The clip was published on 8 Dec (rbxassetid://130794519613496, Studio item 8a, orchestrator) and the monk's `Stats` name the palm from the same day (batch 7 above), so nothing is owed here; watching the clip against the 1.100 s contact in Play is part of queue item 19. A further alternate needs an `Animation` of the form `<Weapon>.<ClipKey>`, and the orchestrator told the clip key.
- **HUD** (game-ui-rebuild): checked in the changed-build turn, 8 Dec: OPEN mark, parry cue lead (0.23 and 0.29 s measured against 0.27 s) and the clean-evade callout, in `changed-e9836b5/hud_plate_watch.txt`. Still unchecked: "Guarding" hidden while Open and the armoured-contact text. The cues themselves landed on mainline in `4d3c2fa` (8 Dec): the parry cue is `DeflectWindow` plus a 0.17 s reaction lead, enemy plates show an OPEN mark while the snapshot's `Open` is set and hide "Guarding" then, a paid evade reads "CLEAN EVADE · COUNTER", and an armoured contact that cost no health pops no number.
- **Edge-aware knockback** (Wyrm, through the orchestrator): Skarn's WingSweep gust pushes a hit fighter 40 studs and can carry them off the summit. The Wyrm clamps it in its own move data. A change to the shared contact rules comes here only if it asks.
- **Skarn's four moves** (orchestrator, 8 Dec 03:30): rulings in `TIMING_CONTRACT.md` 5.6. The Wyrm chat landed them on mainline in `2cb64ec` (8 Dec): Orbit's recovery is now a catalog field, `Recovery = 2.5`, read by `BossAttackService`; the rest are presentation hooks on cues that already carry the times. A general floor-mark lead rule is there too. Not yet seen in Play by this session.
- **`BossEffects.ring()`**: done on mainline in `1c9ad2d` (8 Dec). The ring now counts down to the server impact time, per `TIMING_CONTRACT.md` 5.5. Not yet seen in Play by this session.

Full verify (10 Dec 2026): 63f4388c (blink beats, Wyrm not-applicable slots, MeteorPounce dive limit, Wu travel data, boss-music intros, the presentation-suite fix, merged with mainline 0db3a5ae), verify_all 16:17:18-16:26:48 in the heavy lane, 212 PASS, SUCCESS; pushed.

## Cairn at scale 5.8, his mass-pass timings, and his melee measured on the ground (10 Dec)

Orchestrator's order and rulings; creator: "Yes, double him". Offline only so far; the recorded Play check with the agy critique comes after the verify, and the commit lands as a pair with the Titan session's clip commit (new ids), so old clips never meet new windups.

- Timings from the Titan session's bake: contacts Strike 1.47, WorldTremor 2.15 and 3.75, CryptHand 2.25, MagmaWake 2.65; catalogue windups WorldTremor 2.15 (Interval 1.6, Hold 5.1), CryptHand 2.25, MagmaWake 2.65; Locomotion 1.056, 1.984, 0.768, 0.64, 0.64; TurnRates 45.
- Roster: scale 3 to 5.8, MoveSpeedCap 11.5 (his run plants at 1.984 x 5.8 = 11.5, playback 1.0), TurnRate 60, Colossal = true.
- Finding (from code, not seen in Play): his melee could not land at scale 3 either. The AI measured root to root in 3D, and his root rides about 6.5 studs above a player's at scale 3, so the Engage-to-Combat switch (reach x 1.1) and the swing gate (reach x 0.95) were rarely met; and the generic blow path sweeps at his root, over a player's head. Now, for a Colossal boss only: both distances are measured on the ground (AIService `apart`), the swing gate is reach - 0.5 (5% of his reach is more than the stud his standoff leaves), and his blow is swept at a standing player's root (CharacterService, `StrikeLow`).
- MeleeLead.SlumberingTitan = 1.47: every swing of his (light, heavy, running, art) lands at least 1.47 s after its cue, so the one Strike clip plays at speed 1 to its contact; his lights get the BossSwing cue. Damage per blow (base x StrengthScale 1.6, before armour): lights 6.4/8/9.6/12.8, knee 16, art 19.2, elbow 22.4, at most 22% of a fresh player's 100 HP.
- CryptHand radius 22 to 43 (3D from his root: 22 x 5.8 / 3).
- Cover he cannot walk into (orchestrator's ruling; pillars stay): he walks no further than BossMotion.clamp, so his hull holds 7.4 studs off the east row's plinths; a foe more than 4 x scale beyond that box is in cover, and after 3 s there his next special comes, chosen only from those that reach it (BossTactics.reaches). From where he holds, over 202 sampled points of the east strip and the west pocket: WorldTremor reaches 202, MagmaWake 116, CryptHand 93 (the near part of the strip).
- Tests: new tools/test_titan_pocket.luau (13/0); moved pins in test_boss_bones_pace (30/0), test_boss_hazard_cancel (53/0), test_boss_presentation (462/0), test_boss_allowed (24/0, the second ring now 1.6 s after the first), test_boss_pacing (88/0), test_iron_bull (74/0), test_stair_deserters (1719/0, its decide harness stubs `apart`). 110 suites that read the changed modules re-run; review_regressions, campaign_regions and audiovisual run through their Python wrappers (21, 421, pass).
- Not checked: lock-on height and camera framing for a 25-stud boss, his spawn settle at the larger hip height, Baize's and Skarn's melee (they keep the 3D measure and may have the same fault), the client's drawn strike path (still at his root; the server decides hits).

Full verify of the pair (10 Dec): 9bd5adb5 (this commit merged with mainline 6d92a999, holding the Titan's registration 5c2131c2 and the re-pin eee65570), `verify_all` 18:54:33-19:01:28, 214 PASS, build SUCCESS. Landed on mainline as 3048c602.

## Cairn's rock magic on the server (10 Dec)

Three rows in `BossAttackCatalog.TitanRock`, after the Titan session's draft and the orchestrator's ruling. **They are not in his fight yet**: BossRoster still gives him `Attacks.Titan` alone. Adding the list to his phases is one line, and waits for each move's clip, rock and effect, then a recorded Play check with the agy critique.

| Id (display name) | Server shape | Range gate | Damage (x 1.6 on a player) |
|---|---|---|---|
| SlabSweep ("Clear the Board") | PerilousSweep, radius 32, arc 150, contact 2.3, Height 4 | within 30 | 40 (64) |
| CairnMaul ("The Lid Comes Down") | Leap with no Motion, radius 14 at most 22 ahead (Travel), impact 2.6, counter "Evade" | within 34 | 45 (72) |
| HeaveStone ("Pass the Bowl") | new kind Hurl: release 3.0, lands 1.0 s later, radius 10, Travel 120 | beyond 34, or cover | 30 (48); pillar burst 15 (24) |

Enraged (x 1.2) the largest is 86 of a fresh player's 100.

- **Hurl** is in all four AttackKind lists (BossAttackCatalog, BossTypes, WorldDefinitions, BossEncounterRules.AttackKinds). The mob Thrown path could not carry it: it lives in AIService's signature loop, not the boss attack service, locks 0.35 s before impact rather than at a release, and has no pillar check.
- **The stone:**
  - Until the release it is aimed at his current target (`current.Target`, not the lowest id). From the release on it never moves.
  - It is never pulled into his walking box, so it reaches the east strip.
  - At the release a flat ray 6 studs above his floor runs to the landing. Anything but a fighter that it strikes takes the stone: a radius-8 burst at the struck part's centre (or at the hit point on a part wider than that), for Burst damage only.
- **The sweep** now honours Arc on the server (PerilousSweep ignored it before; no other sweep row sets one).
  - Its height gate is measured from his floor, not his root, so scale 5.8 does not move it.
  - Height 4 is the blade's top. The game's jump (7.2 at gravity 196.2) clears it by 3.2 studs and stays above it for 0.36 s.
- **The maul's counter** comes from a new row field, Counter, which overrides `Rules.classify`'s "Air Glide" for a Leap.
- **His picker (BossTactics):**
  - MinRange and MaxRange gate a move on the ground distance to the foe.
  - In cover, a thrown stone is the only answer when the phase has one.
  - The rotation counts in his whole order, so a skipped move does not reshuffle it.
- **Cue contract for the client controller (styl-vfx):**
  - The Telegraph for HeaveStone carries `impact` = release (his clip's contact) and `land` = landing. Its x, z are where the target stood at the cue.
  - At the release, `ShockwaveLock` { kind "Hurl", move, impact = landing, x, z, radius 10 or 8, pillar, target, ox, oz } fixes the mark. It is the same cue a foe's thrown wave sends.
  - BossStrike at the landing carries x, z at the landing, and `pillar` with radius 8 when a pillar took it.
  - Until BossEffects treats "Hurl" as shaped, its generic ring would draw at the cue spot.
- **Tests:**
  - `tools/test_titan_rock.luau` (29/0): every row; the arc, blade height and jump margin; the maul's capped circle and counter; the stone's release timing, its target's own aim, its lock, and the pillar burst.
  - `test_titan_pocket` (18/0) adds the range gates at 20, 32 and 60 studs, and the stone as the only cover answer.
  - `test_boss_hazard_cancel` gains an open-hall raycast stub, as it probes every kind.
- **Not checked:**
  - No Studio run. No clips, rock or effects exist.
  - A stone in flight is lost if he is staggered before it lands.
  - Whether the maul's aim, locked at the cue, threatens a player who keeps walking (the ruling's check, for the recorded run).


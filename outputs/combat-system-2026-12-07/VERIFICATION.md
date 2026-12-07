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

## Evidence for the current head (review fixes on top of merge `1fc2334`)

### 1. Static review

- Opus engineering trace (`ENGINEERING_TRACE.md`) and Opus regression review (`ACCEPTANCE_CASES.md`) read the rules before the change. Both found the blocked riposte independently.
- Batch 1 as integrated had its own Opus review; its fixes are `073fdfe` (above).
- Batches 2a, 2b, the fix commit and batch 3 had a second Opus review (above). Its fixes have not been reviewed in turn.
- `luau-compile` accepts every changed module.

### 2. Local regression (offline, no Roblox runtime)

Run after the merge of `origin/ux/onboarding-overhaul` (`9d9b5dc`) and the second review's fixes, 01:15 to 01:22 AEDT on 8 Dec, each suite on its own:

| Suite | Result |
|---|---|
| `test_combat_styles` | 96 passed, 0 failed |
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

Last run on `073fdfe` and not rerun since: `test_asura_stage1`, `test_asura_stage3`, `test_miniboss_reward` (16), `test_stair_deserters` (1718), `test_salt_road_bandits` (1665).

`verify_all` (`ASURA_BUILD_OUTPUT=work/verify.rbxlx`): no clean full run exists for this head.
- Batch 1: one run returned 0 but started before the last two rule edits. A second printed SUCCESS, but I had stopped one of its children because a two-player Development run held Studio (the queue's quiet-window rule). Not clean evidence.
- `361fec9`: a clean run failed at step 7. The movement harness had no `WeaponSchema` for `InputController`'s new require. Fixed in `073fdfe`; `test_movement.py` passes on its own.
- A clean run is owed before the Studio turn. It waits for the two-player run to release Studio and runs under the Blender heavy lock.

### 3. Studio, single client

Not run. The pre-change baseline is item 4 in `work/STUDIO_QUEUE.md`.

### 4. Studio, two players

Not run.

### 5. Device profiling

Not run.

## Known gaps

- Nothing on screen marks a recoiling foe or a foe held to its recovery. The HUD owner has the request (parry window from `Settings.Posture.DeflectWindow`, a clean-dodge callout, an armoured callout).
- AI foes press Deflect while recoiling and are refused. Their behaviour in that window has not been watched in Play.
- AI dodgers earn the clean-dodge refund and Qi, which feeds their weapon-art roll. Not measured.
- Guard tapped three times a second still deflects 37% of Jian lights. Held for tuning against the Studio baseline.
- Locked on, the camera's body-turn (`CameraController`, about lines 485 to 501) turns the body back toward the locked foe during an off-target heavy. That file is not mine; the question is with the orchestrator.
- Every change here also applies between players in a duel. No duel has been played on it.

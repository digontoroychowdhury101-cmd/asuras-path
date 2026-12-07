# Combat Systems verification record

Five kinds of evidence, kept apart. A row here says what was run, on which commit, and what it showed. Nothing is carried from one kind to another.

## Batch 1: deflect recoil, tap limit, clean-dodge reward (commit `c4d1c38`, branch `claude/combat-systems-8be57a`)

### What changed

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

### 1. Static review

- Opus engineering trace (`ENGINEERING_TRACE.md`) and Opus regression review (`ACCEPTANCE_CASES.md`) read the rules before the change. Both found the blocked riposte independently.
- The integrated diff of batch 1 has not had its own Opus review yet. That review is due before any Studio sync.
- `luau-compile` accepts both changed modules.

### 2. Local regression (offline, no Roblox runtime)

Run on the final batch 1 tree, about 00:15 AEDT on 8 Dec:

| Suite | Result |
|---|---|
| `test_combat_styles` (new) | 61 passed, 0 failed |
| `test_perilous_guard` (one pinned check rewritten for the tap limit) | 107 passed, 0 failed |
| `test_asura_stage1`, `test_asura_stage2.py`, `test_asura_stage3` | all checks passed |
| `test_weapons_and_spells` | 404 passed |
| `test_boss_encounters` | 333 passed |
| `test_boss_mixup` | 115 passed |
| `test_miniboss_reward` | 16 passed, 0 failed |
| `test_stage2_closure` | 57 passed, 0 failed |
| `test_stage2_timing` | 111 passed, 0 failed |
| `test_omni_combat` | 84 passed, 0 failed |
| `test_combat_contact` | 68 passed, 0 failed |
| `test_stair_deserters` | 1718 passed, 0 failed |
| `test_salt_road_bandits` | 1665 passed, 0 failed |

`verify_all` (`ASURA_BUILD_OUTPUT=work/verify.rbxlx`): the first full run returned 0, but it started before the last two rule edits (the recoil interval and the dodged-swing recovery lock). A second run on the final tree printed SUCCESS; I had stopped one of its child processes part-way, because a two-player Development run was holding Studio and the queue's quiet-window rule forbids `verify_all` beside one. So the second result is not clean evidence. A clean full run is owed before the Studio turn.

### 3. Studio, single client

Not run. The pre-change baseline is item 4 in `work/STUDIO_QUEUE.md`.

### 4. Studio, two players

Not run.

### 5. Device profiling

Not run.

## Known gaps in batch 1

- The client still refuses to predict a second dash inside 1.25 s. After a paid dodge the server allows a full dash, so at 100 ms lag that dash starts about one round trip late (`ACCEPTANCE_CASES.md`, TIM-D07).
- The client does not yet know a foe is recoiling or held to its recovery. Nothing on screen marks the opening.
- AI foes press Deflect while recoiling and are refused. Their behaviour in that window has not been watched in Play.
- Every change here also applies between players in a duel. No duel has been played on it.

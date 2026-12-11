# Dodge punish: what happens today and three options (11 Dec 2026)

This answers the orchestrator's 08:00 question. The trigger was the information row in the 07:56 two-client OmniPvP duel: "B's light straight after its dodge: paid, not started, gap 11–13", 3 of 3. The rules decision belongs to Combat Systems. The orchestrator rules on it, and the creator sees a recorded before and after if dodging feels different.

## 1. What the row means, read from the code

- **"paid"** is the dodge's own reward, not a charge for the light. Defender B's dash absorbed A's heavy on its i-frames. `evade` paid B its `CleanEvade` refund: 6.0 stamina back and 5 Qi, and it opened a counter-hit window on A (`src/simulation/CombatRules.luau:1278-1290`).
- **"not started"** means the harness never saw B's fighter in `Active` during a 0.6 s server poll after it cued B's client to press Light (`tools/qa/OmniPvP.server.luau`, the Dash branch of `cued`).
- **Stamina for a light is spent in one place:** `Rules.tryAttack`, after `Schema.canAct` passes, on the same call that starts the move (`CombatRules.luau:993-1000`). A light that is queued and then expires, goes stale or is rejected never reaches that line (`CharacterService.luau:1254-1268`). So from the code, **no stamina is taken for a light that never starts.** That is not yet confirmed live.
- **Why it might not start** (to be settled live):
  - A light pressed during a dash is eligible only once the dash's cancel window opens, at 60% of 0.22 s, which is 0.132 s (`CombatRules.luau:617`, `MoveSchema.luau:168`).
  - The queue holds a press for 0.10 s from receipt (`CombatSettings.Input.BufferWindow`), and for at most 0.25 s from the press (`ExecuteBy`).
  - So a press that reaches the server in roughly the first 0.03 s of the dash expires unexecuted.
  - The other possibility is that the light did start, but its short Active span fell between two polls of a throttled server.
  - Codex's review supports the polling explanation: the old row polled every 0.1 s on `os.clock()`, so a light active for about 33 ms could start and whiff unseen. That would also be the only path that charges without a visible result.
- **The harness now records the answer** (commit 193d0640):
  - Start detection runs every frame on sim time, and a new MoveStart for a Light counts as a start.
  - It logs B's state and time into the dash at the cue.
  - It logs the light's own terminal, matched by seq: Executed, Rejected, Expired or Stale, with its reason.
  - The rerun is queued as studio lane `dodgediag-0804`.

**Rule either way:** an attack that charges stamina must start. If the rerun shows a light that is charged but never plays, that is a bug and gets fixed before anything else.

## 2. The geometry

The numbers are a dash of 14 studs over 0.22 s, a Jian light reach of 7.5, light startup of 0.10 s, and a duel standoff of 4.5.

| Dodge from 4.5 studs | Gap after a full dash | Gap if the light cancels the dash at 0.132 s (8.4 studs travelled) |
|---|---|---|
| Sideways | about 14.7 (measured 11–13) | about 9.5: out of reach |
| Backwards | 18.5 | 12.9: out of reach |
| Forward through, past the attacker | 9.5 beyond them | 3.9 beyond them: **in reach**, behind the attacker |

A light cancelling a dash stops the travel. The client drive stops once the server shows any state other than Dashing or Idle (`src/client/Controllers/WorldStateController.luau:794`). So today the only dodge that can be punished is a dodge through the attacker, cancelled into a light at the cancel point. A sideways or backward dodge can never be punished with a light.

## 3. Options

| | Option | What changes | Code cost | Effect on today's duel checks |
|---|---|---|---|---|
| A | **A forward carry on the first light after a paid evade** | Within the counter window the evade already opens, the first light aimed at the evaded attacker (inside `SettleCone` 20°) carries the dodger forward during its 0.10 s startup. The carry is `min(gap - reach + 1, 6.5)` studs, so the dash flows into the cut at about dash speed. One carry per evade. | Medium, about 80–120 lines and tests: the carry length in StrikeGeometry, a bounded grant in CharacterService (it reuses `EvadePaidBy`/`EvadePaidAt`), and the client drive in `WorldStateController`, which is not Combat's file and needs its owner. The server bound on displacement is still missing (ACCEPTANCE_CASES EX-12), so it is added here. | The post-dodge row becomes hit or guarded. Dodge evade, the 35° miss and anti-spin are unchanged, because the carry needs a paid evade and a foe in the cone. |
| B | **A shorter dodge** | `Movement.DashDistance` drops. | One number. But a sideways dodge from 4.5 only comes within 7.5 studs if the dash is 6 studs or less, which is a sidestep. That weakens the dodge against wide attacks (WorldTremor rings, CryptHand at 22 studs, TIM-D07), and the settle note "a dash covers 6.4 in a light's windup" goes stale. | The dodge-evade row is at risk, because a short sidestep may stay inside a heavy's arc and lean on i-frames alone. The post-dodge row is still out of reach at any distance that keeps the dodge useful. **Not recommended.** |
| C | **Reach unchanged: the light whiffs honestly, at full cost** | No rule change. The punish is "dodge through and cancel into the light" (section 2). The only fix is that a light pressed during a dash always starts at the cancel point instead of expiring, so it is charged and whiffs visibly. | Small, if the rerun shows the press expiring: let a buffered Light wait for the dash's cancel point, the way Deflect and Block already wait for recoil (`CharacterService.luau:489-491`). Zero code if it already starts. | The post-dodge row becomes "whiff" for sideways dodges. A dodge-through row could be added to show the punish lands. |

**Recommendation: C now, then A if the creator wants sideways dodges to be punishable.**
- C fixes the possible fault and keeps today's tuning.
- C rewards the riskier play, which is to dodge through the attacker instead of away. That matches DESIGN_RESEARCH row 6: "Dodge: go through on i-frames, punish the recovery."
- A is the larger change to how combat feels, so it goes to the creator with a recorded before and after.
- B is rejected on the geometry above.

## 4. The creator's reference videos

None of the 12 videos from 10 Dec shows a dodge or a punish after a dodge:
- 01–04 and 06–08 cover models, world look, the hotbar, VFX reverse-engineering, VFX performance, VFX targets and rig follow-through.
- 09 covers swipes, the hit freeze and arcs.
- 10 is the moon domain.

The only forward travel into a strike is in 05, the magic pathway: the caster vanishes and reappears "3-5 studs forward along the facing" before the thrust (section 1 of that document, beat 2). That is a spell, but it is the closest support for A's forward carry. No video bears on B or C.

## 5. The rerun's answer (PW1, 11 Dec 11:03)

The tightened two-client duel (30c54dd7, every-frame detection, the Light's own intent record by seq) settles the cause:
- B's dash ended `1:Executed:Dash:3216`; the Light pressed straight after it ended `2:Executed:Jian_L1:3224`.
- The server tick is 1/60 s (`CombatSettings` TickSeconds), so the Light started 8 ticks, 0.133 s, after the dash: the dash's cancel point (0.22 s × CancelFraction 0.6 = 0.132 s).
- B was 0.033 s into Dashing at the cue. The Light was charged and swung, and whiffed: B stood 5.2 studs from A after moving 0.6 studs, and A was in Recovery.

So C's fix is already the behaviour: a Light pressed during a dash waits for the cancel point, starts, is charged and whiffs honestly. C needs no code. The earlier "not started" came from the old harness polling every 0.1 s on os.clock, which can miss a Light active for about 33 ms (Codex). Option A goes to the creator as the orchestrator ruled, with the recorded before and after of a sideways dodge and a dodge through. That recording is not taken yet.

## 6. Not checked

- The rerun is one try. The geometry table predicts the same result for every sideways dodge, but only one was measured.
- Whether a light pressed facing away after a dodge through swings at the pressed aim or at the body's facing. Settle turns are capped at 60° (`CombatSettings` SettleMaxTurn).
- Roll (11 studs, cancel at 216 ms) gets the same treatment but has not been measured.

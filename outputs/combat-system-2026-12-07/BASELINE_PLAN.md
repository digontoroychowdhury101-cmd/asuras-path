# Pre-change combat baseline: capture plan

Written 7 Dec 2026 by Combat Systems. Nothing here has been captured yet.

**Queue position.** Item 4 in `C:\Users\disha\AsurasPath\work\STUDIO_QUEUE.md`, behind the Titan two-player look (holding both Studio locks since 22:58 AEDT) and the Wyrm. perf-lag is item 5 on the same build, so we share captures.

**Build under test.** `claude/combat-systems-8be57a` with no source change, so its scripts equal `ux/onboarding-overhaul`. The turn logs branch, commit and SourceDigest (count, bytes, digest) in the queue ledger before Play.

## Labels on every capture

| Field | Values |
|---|---|
| Build | branch @ commit, SourceDigest |
| Encounter | B1 to B4 below |
| Players | 1 or 2 |
| Camera | locked or unlocked |
| Input class | ordinary, seeded, server-timed, live AI |
| Graphics | Studio quality level |
| Device | this Windows PC, keyboard and mouse |
| Studio focus | focused or not |

Input classes follow the October note:
- **ordinary:** keyboard and mouse through the Studio injector or scheduled OS clicks;
- **seeded:** placement, weapon, heal and KO protection set by a probe;
- **server-timed:** `OmniQA react` pushes the player's own intent at an exact offset from an enemy windup;
- **live AI:** the game's own AIService.

Seeded and server-timed runs are filed apart from ordinary play.

## Encounters

| Id | Encounter | How it is reached | Why |
|---|---|---|---|
| B1 | One Cloister monk, player on Jian | `HumanPlaytest` station Monk | An ordinary melee enemy |
| B2 | Monk and swordsman sharing the player | The Cloister pair from the 2 Nov group trace; station confirmed in Play | Two attackers, the `MobSpacing` turn rule |
| B3 | Grandmaster Shen | `BossProbe` (`GrandmasterShen`, `Gate_AshColosseum`) | A boss with parryable curved cuts and orbs that want a dodge; Shen must not regress |
| B3b | Toll Captain, Grave-robber captain | Overworld camps | Ordinary-world foes that already carry the three-answer threat marks |
| B4 | Casual Colosseum duel, two clients | `OmniPvP.server` and `.client` | Required: the first rule batch changes `resolveHit`, which duels share. The 12 smoke checks run as well |

## Beats, each with the camera locked and unlocked

1. Approach and first strike.
2. Strikes forward, back, to each side and on both diagonals, relative to the camera. Record the sent aim against the committed yaw in `AsuraStrike`.
3. Circle the foe both ways and strike mid-orbit.
4. A second foe crosses behind; strike it without unlocking, then after unlocking.
5. Deflect at leads from 150 ms early to 50 ms late in 25 ms steps (server-timed), then by ordinary input.
6. Hold guard through a string. Tap guard at about 3 presses a second through a string.
7. Dash and roll forward, back and to each side at the same leads, into open ground, a wall and the arena edge.
8. Punish after a deflect, after a dodge to the flank and after a whiff.
9. Lock target dies, leaves range, or streams out mid-swing.
10. Death and retry.

## Diagnostics collected with the captures

- `Stage2Timing` server and client halves: press to terminal record, changed-pose delay, tick spacing.
- `OmniCombatProbe` trace: per-frame positions of the player and one foe during windups, swings and dashes.
- `AsuraIntent` terminal records and counts of `Hit`, `Block`, `DeflectSpark`, `Evade`, `Whiff`, `GuardBreak`.
- Frame time p50 and p95, with Studio focus noted.

Files go under `outputs/combat-system-2026-12-07/baseline/`, named `<encounter>_<camera>_<input class>`.

## One Studio turn

1. Take both locks in the main checkout. Merge `origin/ux/onboarding-overhaul` into the branch.
2. Sync scripts with `tools/qa/studio_sync.py` from a git-archive snapshot of the commit.
3. Run `tools/qa/SourceDigest.luau` and log it in the ledger.
4. Play, capture, record single-client and two-player results apart.
5. Remove the QA scripts. Sync Studio back to the `origin/ux/onboarding-overhaul` snapshot. Release both locks by renaming them.

No save to Development happens on a baseline turn.

## Added after the regression review (8 Dec)

`ACCEPTANCE_CASES.md` found that the plan above missed the outcomes the first rule batch changes. The baseline turn also records:

- **The build, exactly.** Every capture carries the commit and the SourceDigest, never just the branch. The baseline is commit `a363b31` (its `src/` equals mainline `82d434b`); the rule batch sits in later commits.
- **The riposte.** After a timed deflect of a Jian light and of a Dao heavy, the player's first light: Blocked or Hit, and the damage. Offline today it is Blocked for 0.8.
- **The dodge punish.** After a dash through a Dao heavy, the player's first light against a foe that guards: Blocked or Hit.
- **Deflects to break posture** on the Monk and the Cursed Swordsman, counted.
- **The second dodge in a pulse train** (Titan WorldTremor, 1.15 s apart): distance and start time from the `Stage2Timing` dash channel, at 0 and 100 ms added lag.
- **Guard taps at three a second** against the Monk for 30 contacts: deflected, blocked and hit counts.
- **The duel (B4) is required**, not optional: every `resolveHit` change applies between players.
- **Rates, not single exchanges.** The live AI seeds from the clock, so each cell is at least 30 exchanges.
- **The creator's hands.** Ask the creator for five minutes on the baseline build before the rules change in Development, since their feel of the current build cannot be recaptured afterwards.

Not in this turn, and listed so nobody assumes otherwise: the Twins, a grab, the tutorial and co-op. They are acceptance cases for the changed build and have no baseline of their own.

## What this baseline cannot show

- Gamepad on hardware. Touch: deferred with all mobile work (creator, 8 Dec 2026: "I don't think it's worth the effort to make this mobile compatible we will work on that months down the line").
- Human judgment of feel. The creator's recording is the reference for that.
- Latency above loopback unless `IncomingReplicationLag` is set, and that is a single-client approximation.

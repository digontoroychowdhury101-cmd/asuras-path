# Pre-change combat baseline: results (8 Dec 2026)

Studio single-client captures of mainline combat before any Combat Systems rule lands in Development.
The plan is `BASELINE_PLAN.md`; the raw rows are in `baseline-d619c37/`.

## Labels

| Field | Value |
|---|---|
| Build | `ux/onboarding-overhaul` @ `d619c37`, synced from a git-archive snapshot. Its `src/` equals `3d1f93a`, saved as Development v436 |
| SourceDigest before Play (02:46:52 AEDT) | 402 scripts, 5,859,970 bytes, digest 43679271 |
| SourceDigest after Play (03:37:31) | 402, 5,859,984, digest 1443090311. One script differed: `NarrativeCatalog`, one dialogue line. See "Digest drift" |
| Encounters | B1 Oath-Bound Monk (Unarmed, post near -2539, 88, -1593) and the Unrelieved Guard (Dao, post near -2750, 131, -1855), one foe at a time |
| Players | 1 |
| Camera | not exercised: the player's intents were pushed on the server |
| Input class | seeded (placement, Jian, heal, KO protection), server-timed (player intents at set leads before the foe's impact), live AI |
| Graphics | Studio quality as found |
| Device | this Windows PC, Studio window focused |
| Load | load-affected: another session's verify_all ran from 03:15 and from 03:26, and a Blender job from 03:22. Server heartbeat read 60.0 Hz in 37 of 43 `[PerfBudget]` samples, lowest 51.0 |
| Play window | 02:50:11 to 03:37, batteries from 03:15:46 |

Outcomes are decided on server ticks, so load can move the lead a press achieves (each row records it) but not which rule answers a contact.

## How it was measured

`tools/qa/CombatStylesProbe.server.luau` runs inside the Play server; `tools/qa/combat_styles_run.py` drives it.
For each foe attack the probe answers at a set lead before the impact with a deflect, a sideways dash, a held guard or nothing, and may then press Light at the foe: 30 ms after the foe's active frames, or the moment the dash ends.
Each row gives the foe's move, the lead achieved, how the foe's attack resolved on the player, how the player's Light resolved on the foe, the gap at the press, and (in the diagnostic rows) the player's state at the press and 0.1 s later.

Three instrument faults were found and fixed before these runs:

1. After a sideways dash nothing turned the server-driven body, so guard and deflect were struck from the flank and read Hit. The probe now faces the foe before each answer.
2. The fight walked about 45 studs sideways and the foe stopped swinging. The probe now returns the player to the station spot after every exchange.
3. The driver's encounter coordinates were stale. They now hold the two real posts.

The first quick run (before fix 1) is not evidence for guard or deflect.

## Results

Counts are exchanges. Punish cells hold 36 each (12 in the battery, 18 in the supplement, 6 with the press diagnostic). No cell needed a nudge.

### Answer, then Light (lead 0.05 s requested)

| Answer | Monk: foe's attack | Monk: player's Light | Guard: foe's attack | Guard: player's Light |
|---|---|---|---|---|
| Deflect | DeflectSpark 36/36 (posture 8.0 on lights, 17.9 Heavy, 30.6 Art) | Blocked 36/36, 0.8 damage | DeflectSpark 36/36 (8.0 lights, 19.7 Heavy) | Blocked 35, GuardBreak 1 |
| Sideways dash | Evade 36/36, all unpaid (value 0) | no contact 36/36 | Evade 21, out of reach 14, Hit 1 | no contact 35, Armored 1 |
| Held guard | Block 31 (chip 0.2 to 0.7), GuardBreak 5 (Art, 67.2) | no contact 36/36 | Block 36 (chip 2.2 to 7.0) | no contact 34, Hit 2 |
| Nothing | Hit 6/6 (3.6 light, 12.6 Heavy, 10.8 Art) | n/a | Hit 6/6 (7.6 light, 18.7 and 32.3 Heavy) | n/a |

Why the Light made no contact (press diagnostic, 6 exchanges per cell):

- After a dash, monk: 3 of 6 the player was in Hitstun within 0.1 s, struck by the next blow of the monk's string. The other 3 the Light started and whiffed at 3.4 to 3.6 studs.
- After a dash, guard: 2 of 6 in Hitstun, 4 whiffed at 6.1 to 8.1 studs.
- After a held guard: the player was still in Blockstun (or GuardBroken) 30 ms after the foe's active frames, so the Light was not taken. One of 6 on the guard came out and hit for 8.0.
- After a deflect: the Light started every time and was blocked.

### Deflect by the lead achieved (all deflect rows)

| Lead achieved (s) | Monk | Guard |
|---|---|---|
| 0.150 | none reached | Block 2 |
| 0.100 | none reached | Block 4 |
| 0.083 | Deflect 9 | Block 2 |
| 0.067 | Deflect 9 | Deflect 11, Block 1 |
| 0.050 | Deflect 28 | Deflect 30 |
| 0.033 | Deflect 16 | Deflect 14 |
| 0.017 | Deflect 15 | Deflect 11 |
| 0.000 | Deflect 1 | Deflect 3 |

The monk's lights are too short for a press to land earlier than 0.083 s ahead. On the guard a press 0.083 s or more ahead becomes a plain guard.

### Dash by the lead achieved (all dash rows)

| Lead achieved (s) | Monk | Guard |
|---|---|---|
| 0.200 | Hit 4 | Hit 4 |
| 0.100 | none reached | Hit 5, Evade 1 |
| 0.083 to 0.067 | Evade 8 | Evade 2 |
| 0.050 | Evade 25 | Evade 14, out of reach 8 |
| 0.033 | Evade 10 | Evade 7, out of reach 6, Hit 1 |
| 0.017 | Evade 6, Hit 1 | Evade 6 |

### Deflect taps on a rhythm, 30 s beside the foe

| Rate | Monk | Guard |
|---|---|---|
| 2.9 a second (87 or 88 presses) | Deflect 24, Block 29, Hit 2 | Deflect 20, Block 37, Hit 5 |
| 4.7 a second (143 presses) | Deflect 1, Hit 2 | Deflect 10, Block 53, Hit 0 |

The monk made only 3 contacts in its 4.7-a-second cell. Why it swung so little there was not examined.

### Dash travel

One forward dash from rest: 14.03 studs (monk station) and 12.94 studs (guard station, sloped ground), read 0.967 s after the dash began. That is the probe's sampling window; the Dashing state itself lasts 0.22 s.

## What the baseline says

- A timed deflect earns nothing. The riposte was blocked for 0.8 damage in 71 of 72 exchanges.
- A clean dodge earns nothing. Every evade paid 0, and the Light after it never landed on the monk: half the time the monk's next blow arrived first.
- Mashing deflect at about three a second is safe. It turned 53 of 55 monk contacts and 57 of 62 guard contacts into a deflect or a block.
- The deflect is easy at any late lead: from 0.067 s ahead down to 0 s it deflected 138 of 139.

These are the behaviours the rule batches set out to change, so the changed-build run repeats the same cells.

## Observations for other owners

- **A foe idles beside the player away from its post** (AIService, not mine). About 45 studs from its post the monk stood in reach in Combat mode and never swung, twice, until the player was back by the post. A stance-break nudge did not restart it.
- **Machine load.** Free memory was about 1.1 to 1.2 GB during the turn. Studio dropped to 9 to 22 Hz whenever it lost focus to the Claude app; it held 60 Hz focused.

## Digest drift

After Play the digest no longer matched. A dry-run sync showed one script, `ReplicatedStorage.AsurasPath.Shared.NarrativeCatalog`: mainline `d619c37` plus the bell line that later shipped in `aff44de`, without that commit's other two edits to the file. It was written into Studio during this turn by the Rojo live sync from the shared checkout: an early save of the canon batch's file (02:55:42 or before). The orchestrator stopped `rojo.exe` at about 02:58, so it is the known cause and not a new one. It is dialogue text and touches no combat code. Reported to the orchestrator at once; nothing was saved. The script was re-synced from the snapshot and the digest read 43679271 again at 03:48:55, with no QA object in the Edit model. Both Studio locks were released at 03:49:37.

## Not captured

- B4, the two-client Colosseum duel. `heavy.lock` was held by other sessions through the single-client captures. The orchestrator moved it to the changed-build turn; if it fails there, the same duel runs on the pre-change snapshot in that turn.
- B2 (two attackers), B3 (Shen), B3b (camp captains).
- Ordinary keyboard and mouse input, camera locked and unlocked, strikes by direction, lock loss mid-swing, death and retry.
- Deflects needed to break posture, and the second dodge in a pulse train.
- The creator's five minutes on the baseline build.

## Running the same cells on another build

```
python3 tools/qa/combat_styles_run.py e968921f <label> B1_monk 12
python3 tools/qa/combat_styles_run.py e968921f <label> B1_swordsman 12
```

Press Play with one player first, keep the Studio window focused, and wait for the world. The output lands in `outputs/combat-system-2026-12-07/<label>/`. The driver replaces the player's Roblox user id with `<id>`; a probe op called by hand does not, so redact its output before committing.

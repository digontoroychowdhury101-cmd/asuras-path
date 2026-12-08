# Studio item 19: the dodge counter, read in Play

8 Dec 2026, 11:35 to 12:05 AEDT. Studio `e968921f`, Development place, nothing saved. Player ids are redacted in every file here.

## Builds

| Label | Commit | Digest (scripts / bytes / digest) |
| --- | --- | --- |
| mainline | `16063cb0`, git-archive snapshot, 0 scripts differ on sync | 396 / 5,856,036 / 2037621199 before Play, after the restore and after cleanup |
| candidate-57d9221b | side branch `claude/combat-dodge-counter`, not merged | 396 / 5,855,554 / 1145460318 |

The candidate snapshot is based on `cfa9154b`. Besides its rule (`CombatRules`, `CharacterService`) it lacks perf-lag's cavern-light pacing in `LandmarkWorld`. That does not touch combat.

The candidate rule: a Light pressed out of a dash that was paid as a clean evade becomes the weapon's running attack.

## Single client (files `single-client_*`)

One player, seeded and server-timed input against the live AI, `heavy.lock` held for the measured minutes, server at 60.0 Hz. Probe: `tools/qa/CombatStylesProbe.server.luau` at `d8728239`.

**Limit.** The probe pushes the dash from the server. The client owns the body and starts moving only when a snapshot shows the dash, about 0.23 s later, so the body has barely moved when the Light is pressed. These rows read timing. They do not read distance.

Mainline, Unrelieved Guard (Dao), 8 trials a cell:

| Cell | Result |
| --- | --- |
| Side dash, Light when the dash state ends | 0 of 8 landed (gap 8.7 to 10.4 studs just after the press) |
| Side dash, Light at the cancel point (0.132 s) | 8 of 8 landed |
| Dash in, Light at the cancel point | 7 of 8 landed, 1 blocked |
| Side dash, seeded running attack when the dash ends | 0 of 8 landed; the player was hit once |
| Forced Dao heavy, Light at the cancel point | CounterHit 5 of 8 (10.0 damage); 2 plain hits where the heavy did not connect; the player was hit once |
| Forced heavy, seeded running attack when the dash ends | 2 of 8 landed; the player was hit twice |

Mainline, Oath-Bound Monk:

| Cell | Result |
| --- | --- |
| Light when the dash ends (12) | 2 CounterHit, both on the palm; 10 did not land |
| Light at the cancel point (12) | 5 CounterHit, 2 Hit, 5 did not land |
| Forced Hanging Palm, Light at the cancel point (8) | CounterHit 7, 1 did not land |
| Forced elbow (heavy cleared), Light at the cancel point (8) | CounterHit 2 of the 2 evades; on the other 6 the elbow did not reach the player (Hit 3, Block 1, none 2) |
| Dash track | 0.00 studs to 0.233 s, 3.13 at 0.317 s, 7.69 at 0.400 s, 9.02 at 0.5 s |

The first two monk cells ran 12 trials, not 8: the runner had read the piece file before it was trimmed. Cells C, D, E, F2 and G2 were not run on the monk. A first monk script (88 exchanges) hit the Studio MCP's 5-minute request limit and its rows were lost; the cells above are the rerun in short pieces.

candidate-57d9221b:

| Reading | Result |
| --- | --- |
| Paid evade, Light at the cancel point | became `Jian_Running` 15 of 15 (monk 9, guard 6) |
| Those running attacks | whiffed 15 of 15, at gaps of 3.6 to 6.2 studs |
| Unpaid dashes | threw `Jian_L1`, as on mainline |

Why they whiffed is inferred from the data, not tested: the running attack's baked blade sits 5.2 to 9.1 studs ahead of the root (the thrust's sits 4.2 to 7.6), so a foe 4 studs away stands inside the blade's near end. With the probe's late dash the foe is that close. A real client would be further off.

## Two players (files `duel_*`)

No reading. Both duels ran as one quiet window under `heavy.lock` (11:56:50 to 12:00:44): candidate-57d9221b 11:56:54 to 11:58:42, then mainline (restored, digest checked) 11:58:55 to 12:00:42. In both, two clients booted and the check "challenge / accept allocates both duelists" failed, so no duel began. The dodge and deflect rows after it are empty swings outside a match.

Paging while they ran (`duel_*_paging.csv`):

| Duel | Pages in a second: median, p95, max | Available memory: min, median |
| --- | --- | --- |
| candidate-57d9221b | 2,830 / 30,811 / 96,937 | 9 MB / 4,678 MB |
| mainline | 1,502 / 26,192 / 96,946 | 186 MB / 4,998 MB |

The harness did not record why the server refused the challenge. It does now (`tools/qa/OmniPvP.*`: the server's answer to each client and each duelist's distance from the ring). Neither duel was rerun: two other sessions were waiting for `heavy.lock` and the turn was capped at 12:30.

## What this settles

- By timing, the dodge counter works on mainline today: a Light pressed at the dash's cancel point counter-hits a dodged heavy (palm 7 of 8, Dao heavy 5 of 8). Pressed when the dash state ends it is too late or too far.
- The candidate rule is not supported by these rows and stays off mainline.
- Where a real client's body is at the press is still unread. That needs the duel in a quieter window.

## Correction

An earlier note gave the running attack's reach as reach plus lunge (10.8 to 20.5 studs). A move's lunge does not carry the body. It adds 35% of its length to the blade's reach (`StrikeGeometry`), so the Jian thrust reaches 8.0 studs and the Jian running attack 10.45.

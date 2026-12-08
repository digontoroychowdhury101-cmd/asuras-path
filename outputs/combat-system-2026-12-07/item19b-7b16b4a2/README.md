# Studio item 19b: one mainline duel, and a single-client clip for a video critique

8 Dec 2026, 12:36 to 12:49 AEDT. Studio `e968921f`, Development place, nothing saved. Player ids are redacted.

Build: mainline `7b16b4a2` (git-archive snapshot, 0 scripts differ on sync). Digest 396 / 5,856,165 / 607091011 before Play and after cleanup. Duel harness `1b359c88` from `claude/combat-systems-8be57a`.

## Two players (`duel_mainline_*`)

Ran, functional only, paging-bound. `heavy.lock` 12:41:00 to 12:42:40; the duel 12:41:05 to 12:42:35.

- 12 of 13 checks pass. The challenge was accepted on the first try and both duelists reached Fighting. The aimed Light hit, the same Light aimed 35 degrees aside whiffed, and the air-light check passes.
- B's client dodge, cued at A's heavy windup, avoided the strike 3 of 3. Each time A's heavy whiffed: the dodge left its reach. There was no Evade and nothing was paid.
- The harness pressed the Light only after a paid Evade, so that row is empty. **The real-client gap at the press is still unread.**
- B's client deflect failed: 0 of 4 parried, and B was hit twice.
- Paging: page-ins a second median 41,744, p95 92,977, max 165,039; available memory min 0 MB, median 334 MB. Cues timed against the windup are not trustworthy at that load, so the dodge and deflect outcomes say little about the rules.

The harness now presses the Light after an unpaid dodge as well and labels the row paid or unpaid.

## Single client, for the video (`single-client_clip_*`)

Not a measured run: a verify_all held `heavy.lock` while it recorded. Play from 12:43:33, opening flow driven through the Studio MCP, player list and name tag off, Studio focused. 30 s recorded from about 12:46 (the capture stops at 30 s, so the last guard exchanges may be cut). Five frame gaps over 100 ms, worst 312 ms.

Forced heavy, side dash, three trials a cell, the same server-pushed dash as item 19 (timing only):

| Foe | Light at the cancel point | Light when the dash ends |
| --- | --- | --- |
| Oath-Bound Monk (Hanging Palm) | CounterHit 2 of 3; one press came while still dashing and did not start | CounterHit 2 of 3; 1 whiff at 6.6 studs |
| Unrelieved Guard (Dao heavy) | CounterHit 2 of 3; 1 whiff at 6.3 studs (the heavy had missed the player) | 0 of 3; whiffs at 9.1 to 11.2 studs (the heavy missed the player each time) |

The clip itself (`take1.mp4`, 23.7 MB) is kept in the ignored scratch folder `work/item19/clip/`, not in the repository. Five stills were checked for the account name before it was sent for critique; none shows it.

## Video critique (agy-worker, Gemini)

The creator asked on 8 Dec that every combat Play check gets a video and an agy-worker critique.

- First run, 12:49 to 13:35: no critique. agy hit its 45-minute print timeout with the turn still running (`DEADLINE_EXCEEDED`, marked not retryable), and wrote nothing. Whether it decoded the mp4 is not known.
- One retry with a 12-minute cap was started at 13:37. Its result is added here when it reports.
- The capture has no confirmed audio track, so sound may not be judged from it.
- The clip shows the game's dressed fighter with the account name hidden. Whether any part of the account's own avatar shows through the game's appearance was not checked. A clip from a two-player test client (test accounts) avoids the question.

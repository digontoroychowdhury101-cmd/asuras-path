# Bellwood milestone verification, 4 December 2026

## Local checks

| Item | Result |
|---|---|
| Commit verified | `c7f2e3f` (Title ground reads at low graphics quality) |
| How | A detached worktree at that exact commit with no uncommitted tracked changes, so other sessions' edits could not affect the result. Ignored asset folders were linked in read-only. |
| Run | `tools/verify_all.sh`, 20:20:15 to 20:26:36 AEDT |
| Result | **SUCCESS**: all 14 stages passed, 398 mapped sources compiled, 6643 asset IDs resolved, place built to `work/verify-c7f2e3f.rbxlx` |
| Log | [verify_all_c7f2e3f_2026-12-04.log](verify_all_c7f2e3f_2026-12-04.log) |

Since then, two commits have landed on top of `c7f2e3f`:

- `5f257b0`: Title Settings Back. Its focused tests pass. Its verify_all run stopped at another session's uncommitted test.
- `7cadc11`: Ossuary bell rope. Its commit message reports verify_all SUCCESS on a clean snapshot.

The milestone result above applies to `c7f2e3f` only.

verify_all checks local regressions under engine emulation. It does not show that Studio physics, appearance, real play or phone hardware are correct.

## Playtest evidence (single-client and two-player recorded separately)

| Area | Single client | Two players | Notes |
|---|---|---|---|
| Bellwood v21 temple (124/124 approved, 905 parts, place v317) | PASS | PASS | Low-quality renders at levels 2, 4 and 10 (`520bdab`). Studio, throttled: 11.8 to 13.3 fps single, 7.2 to 11.9 fps with two players |
| Ashen climb (v229) | PASS | **Incomplete** | Two-player run 2: client 2 passed, client 1 was never read |
| Title screen | Level21 PASS (v324); Level02 fixed at `c7f2e3f` (test_title_scene 76/0) | Not run since `c7f2e3f` | Studio cannot test Level01. There is no real-phone evidence |
| Title Settings Back | Backspace returns to the title (`5f257b0`) | n/a | Real mouse click and gamepad ButtonB not seen in Play |
| Game UI harness | 14/14 (v309) | n/a | Party strip 16/16 (v324), with attributes set by hand, not a real party |
| Boot path (`9b44452`, `753d3fb`) | Boot 1.67 s, spawn 5.0 s | Boot 1.79 s, spawn 7.5 s | Full background build finishes at about 128 s, Bellwood first |
| Baize phase 1 | n/a | 10/10 (v303) | Before the court moved in `ec0afea` |
| Slumbering Titan | n/a | 9/9 | Underhall pieces registered (`667d6c3`), not yet played |

## Remaining checks

| # | Check | Owner | Where |
|---|---|---|---|
| 1 | **Ashen two-player, both clients read in the same run** | Landmark loop | Studio queue, first |
| 2 | **Title at minimum graphics (Level01) on a real phone** | Creator | Phone |
| 3 | Bellwood approach frame time on a low-end real phone | Creator | Phone |
| 4 | Bellwood at quality 1 on a real phone | Creator | Phone |
| 5 | Title two-player after `c7f2e3f` | UI rebuild | Studio queue, second |
| 6 | Settings Back with a real mouse click and gamepad ButtonB | UI rebuild | Studio |
| 7 | Party strip with a real party; needs a Studio-only seam because of the friend rule | UI rebuild | Studio |
| 8 | Guardian lions plus side and rear foundations, single client and two players | Landmark loop | Studio |
| 9 | Upper roots in clear weather | Landmark loop | Studio |
| 10 | Baize in the Frostmere court, single client and two players | Slumbering Titan | Studio queue, third |
| 11 | Underhall placement and Play | Slumbering Titan | Studio |
| 12 | O-03 two-player sweep and Twins court low-end frame time | Expansion loop | Studio queue, fourth |
| 13 | Boot timing in a saved Development build | Orchestrator | Studio, low priority |

The Studio queue runs through `work/studio.lock`, in this order: landmark loop, UI rebuild, Titan, expansion. Each session already has its worker assigned. The two agy slots are held by the expansion loop and the landmark loop, and each session keeps one codex-worker on its own slice.

## Update, 21:40

Closed since the report was written:

- **Check 1 (Ashen two-player), PASS in `516cd59`.** In one run, after MountainAscent was ready (306 s), both clients read the chasm (30 tiles, 3 anchors, 2 rocks), both Ashen Stair crows and Deng's bowl. Development v336.
- **Check 8, PASS in `516cd59`.** The guardian lions and all 17 side and rear footings passed single-client and two-player.
- **Check 9, PASS in `516cd59`.** The v21 upper roots read as bark in clear weather. Two capture artefacts are noted, cause unknown.
- **Check 5 (title two-player at HEAD), PASS 16/16.** Run by the UI session. Development v339.
- **Check 6, PASS.** Settings Back works with a real mouse click and with gamepad ButtonB.

Still open:

- Checks 2 to 4 need the creator on a real phone.
- Check 7: IsFriendsWithAsync returns false for local test players -1 and -2, so the party-strip check still needs a Studio-only seam.
- Checks 10 to 13.
- New: during the title-to-game handover, a cyan band and a teal torii show on the far ground from about 2.5 s to 8.4 s after Play. The UI session owns it; the cause is not found yet.

## Verdict

- **Local checks:** PASS at `c7f2e3f`.
- **Target acceptance:** NOT COMPLETE. Ashen two-player still has to read both clients in one run, and the real-phone checks (2 to 4) need the creator holding a phone.

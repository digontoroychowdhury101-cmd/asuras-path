# Expansion loop notes

The loop's own log ([LOOP.md](LOOP.md) section 6). Newest iteration first. The loop reads this every iteration.

## Console-error baseline (check 5)

Recorded on the first iteration (3 Dec 2026), Development place, one player, read about 90 seconds into Play. Check 5 fails on any console error line that is not listed here.

- `Assistant plugin version changed from … to …` (Studio's Assistant plugin; twice).
- `ContentId: rbxassetid://203785492 failed due to: Asset type does not match requested type` (three times).

Start-up prints and warnings that are not errors, so check 5 ignores them:
- `[CharacterService] Respawn of <id> displaced to …; restored to …`
- `[PerfBudget] HeartbeatHz=… breaches min 55` (the first seconds of Play)
- the `[Overworld]`, `[SliceDressing]`, `[LandmarkWorld]` and `[PerfBudget] hb=…` reports.

## Creator answers recorded

- **3 Dec 2026:** the creator answered D1 to D9 with the lead's recommendation on each ("I agree with the lead's suggestion for all of them"). Under LOOP.md section 12, the cards these answers unblock move to `Ready` at the start of iteration 2.

## Studio queue

Run oldest first when `work/studio.lock` frees (LOOP.md section 6, step 6, "Studio busy").

1. **M1-01.**
   - Hash-patch from HEAD: AIService, WorldDefinitions and the new `Shared.GuardRoster`.
   - Add a temporary `Knots = 2` line to the `SparringPhantom` row in the Edit place.
   - In Play, run `tools/probes/m1_01_guard_knots.luau` as a temporary server `Script`. It expects `KnotsLeft` 2, 1, 0 and a KO, then logs `PASS`.
   - Restore `WorldDefinitions` by hash.
   - Delete `StylAnimator`, then save to Development.

## Iteration 1, rework · M1-01

- **Restarted:** 3 Dec 2026, by hand, after the creator chose "Rework, split burn". The code came back from `expansion/m1-01-parked`.
- **Fix:** `GuardRoster.sighted` is called on every sighting in AIService's think step, so the opener is spent for the fight. Three new tests cover it.
- **Split:** the burn-KO credit is card M1-10 (Ready).
- **Judge:** checks 1 to 4 passed, and the fresh review gave PASS. The review rounds start again at one for a rework.
- **Studio:** the UI session held the lock (taken 11:34), so the card landed as `Built: Studio owed` under the new LOOP.md rule.
- **Learned:** before writing `work/studio.lock`, check whether it exists and is fresh. I overwrote the UI session's lock once, and restored it at once.

## Iteration 1 · M1-01 · Guard roster and the two-knot rule

- **Started:** 3 Dec 2026, 11:08 AEDT, by hand (stage 1).
- **Start commit:** b03676e.
- **Result:** `Blocked` after three failed judge rounds. Nothing landed on `ux/onboarding-overhaul`, and nothing was saved to Development.
- **Parked:** commit 6f5f120 on the local ref `expansion/m1-01-parked`, parent 26dfed0. It holds `GuardRoster.luau`, the `AIService` and `WorldDefinitions` changes, the `default.project.json` mapping, the `verify_all.sh` line and both tests. The card's edits were taken back out of the shared tree and out of Studio (AIService and WorldDefinitions hash to HEAD; the module is deleted).

### What the checks found

- Checks 1 to 4 passed: `test_guard_roster` 207/0, `test_guard_knots` 58/0 at the last round, and `verify_all` SUCCESS. The guard suites had no diff.
- **Check 5, the Play probe on the real path, passed.** A temporary `Knots = 2` line on the Sparring Phantom gave this sequence:
  - spawned with `KnotsLeft` 2;
  - after the posture break and a Heavy, the server reported `Deathblow:84.0`;
  - the Phantom stood again at 140/140 with `KnotsLeft` 1;
  - a second break and finish set `KnotsLeft` to 0 and the KO followed.
- **The first probe run is unexplained.** Started about 10 seconds into Play, it saw the Phantom at 0 HP with full posture and no finish. Two later runs did not repeat it. The terrain was still generating, so a fall is the likely cause; that is not confirmed.
- **The quiet opener was not shown on the real path.** The Phantom sees all round within 11 studs, and `CLOSE_DETECT` (6 studs) engages it on its next think, before a strike lands. The opener rules are covered by the Lune suite only.
- **Check 6.** Round 1: the opener left a stance-broken guard open to a finish (fixed: the rise returns it to Idle). Round 2: an `Armored` first strike skipped the opener (fixed), and co-op Alert memory (patched by allowing the opener in Alert only when `Target == 0`). Round 3: that patch is incomplete. `AIService` (around line 778) clears `Target` to 0 when the target becomes untargetable, and the guard stays Alert.

### Open items for the rework

1. **Co-op opener.** Spend the opener on the first sighting: when the guard perceives anyone (`seen` in the think step), set `Knots.Opened = true`. `GuardRoster.arm` already resets it for each fight. Add a test that a guard which sighted any player gives no opener after its target clears.
2. **Burn-KO credit (disputed; needs the lead's ruling).** Round 3 calls it blocking: the last knot's finish sets `ActiveHP = 0` during the 1.6 s finish, so a burn tick can KO first and credit `BurnSource`. The builder's view: every killing finish on an ordinary foe also leaves `ActiveHP` at 0 for that window, so the race predates M1-01; only how often it happens changes. A proper fix credits the finisher in `CombatRules` and belongs to its own card.
3. **Acceptance 3.** Its wording, "dies on one break, as today", is inexact; record that when the card is reworded.

### Learned (fixes made to LOOP.md)

- **Check 3.** A range diff over all of `tools/` counted the UI session's uncommitted test edits. The check now covers the card's own paths: before the commit with `git diff --numstat HEAD`, after it with `git show --numstat`.
- **Check 2 on Windows** needs the `python3` shim (UTF-8 and the `work/.venv` interpreter), or `lune_compat` fails on a cp1252 decode.
- **Check 1.** A suite that imports `@lune/` runs in `lune_compat.py --all`; a plain Luau suite needs its own `verify_all.sh` line.
- **Step 6 sync.** The card lands only in step 7, so step 6 syncs the working files, hash-checked against the start commit. Studio may already hold them through another session's live sync: on 3 Dec it held all three files before any patch.
- **Step 6 probe.**
  - An `execute_luau` `require` gets a separate copy of every module, not the running game's.
  - Probes run as a temporary server `Script` that reports through attributes.
  - `WorldDefinitions` is deep-frozen, so a probe-only row is a temporary Edit-mode line, removed and checked by hash before saving.
- **Step 7 shared files.** `default.project.json` held the UI session's hunks beside the card's, so a card's hunk is committed alone through a temporary index.
- **Blocked cards.** LOOP.md did not say what happens to a blocked card's uncommitted work in a shared tree. Leaving it there risks another session committing half of it, such as a project-file mapping without its file. It now says to park the work on a local ref and take it out of the tree and Studio.
- `BOARD.md` is shared with the lead, so read it again right before each edit.

### Next

- Stage 2 (`/loop`) waits: iteration 1 was not clean, and the lead decides how to proceed.
- Before M1-01 can become `Rework`, the lead needs to rule on open item 2, and decide whether a disputed finding counts as a failed round.
- M1-02 and M1-03 depend on M1-01, so no Ready card can start until it is unblocked.

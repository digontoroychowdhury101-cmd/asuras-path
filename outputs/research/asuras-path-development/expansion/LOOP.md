# The expansion loop

**What it is.** A repeating job that takes one card at a time from [BOARD.md](BOARD.md), builds it, proves it works, saves it to Development and pushes it. Then it waits for the creator to accept the card. It keeps going until no card is ready or it needs a creator decision.

**Status:** ready for stage 1 (section 10), 3 Dec 2026. All five research reports are in, `DESIGN.md` is complete, and `BOARD.md` holds a policy card and four milestones. The creator answered decisions D1 to D9 the same day (section 12). Written with `ecc:loop-design-check`, `ecc:continuous-agent-loop` and `ecc:autonomous-loops`.

## 1. Should this be a loop?

| Condition | Answer |
|---|---|
| The work repeats | Yes. The creator wants a steady flow of mini-bosses, mini-quests, easter eggs and lore. |
| A machine can check it | Yes. `tools/verify_all.sh` runs 91 test files in 14 stages. Each card adds its own tests and a Studio Play probe. |
| The budget can take it | Yes, with pacing. The Pro plan's 5-hour window is the limit, so the loop checks usage before each card and sleeps through resets. |
| The loop can run things and see the results | Yes: Bash, the Roblox Studio MCP and the Blender MCP. |

## 2. Who decides what

- **The creator judges.** The creator approves templates and new systems, answers decision cards, accepts finished cards or sends them back, and can stop the loop at any time.
- **The loop executes.** It builds each card to its fixed acceptance list and records the evidence. It never accepts its own work.

## 3. The board

Every card moves one way:

`Proposed → Ready → Building → Verified → Accepted`

Side states: `Needs creator`, `Blocked`, `Rework`.

- The loop writes only a card's `Status:` and `Evidence:` lines. It never edits a card's acceptance list.
- The creator writes the `Creator:` line (`Accept`, `Rework: <note>`, `Hold` or `Drop`), orders the Ready cards, and promotes Proposed cards that fall outside the templates (section 8).
- Only the creator sets Accepted. Verified is as far as the loop goes.
- A dependency counts as met once it is Verified, so the loop does not stall while the creator reviews. If the creator sends a card back, the loop re-checks the Verified cards that depend on it.

## 4. When one card is done

A card becomes Verified only when all seven checks pass on the commit being pushed:

1. **Its own tests.** The acceptance tests were written first as Lune tests under `tools/`, seen to fail, and now pass. A suite that imports `@lune/` runs in `lune_compat.py --all`; a plain Luau suite runs only if it has its own line in `verify_all.sh`, so add one.
2. **The full suite.** `ASURA_BUILD_OUTPUT=work/verify.rbxlx bash tools/verify_all.sh` ends with `SUCCESS`. On Windows, put the `python3` shim first on `PATH` (project memory `windows-python-verify`: UTF-8 and the `work/.venv` interpreter), or `lune_compat` fails on a cp1252 decode.
3. **Nothing weakened.** The card's own test changes delete no test lines, unless the card names that test: before the commit, `git diff --numstat HEAD -- <the card's tools/ paths>`; after it, `git show --numstat <card commit> -- tools/`. A range diff over all of `tools/` is wrong here, because it counts other sessions' uncommitted work. The number of `tools/test_*` files does not fall.
4. **Guard suites untouched.** `test_profile_integrity`, `test_persistence_migration`, `test_shen_integration`, `test_shen_lake`, `test_combat_*` and `test_progression_*` show no diff and stay green. A card may change one only if the creator approved that change on the card.
5. **Studio Play, one player.** The card's probe script prints `PASS`, and the console shows no error line that is missing from the baseline list in `loop-notes.md`. The first iteration records that baseline. Read the console after the server prints `Server ready` and the terrain completes, about 90 seconds into Play.
6. **An independent review.** A reviewer agent with a fresh context, never the builder, reads the diff, the card and section 5, and reports no blocking finding.
7. **Landed.** Saved to Development, committed with explicit paths and pushed. The Development version and the commit go in the card's `Evidence:` line.

Cards with co-op or other multiplayer parts also need the two-player Play check, recorded apart from the single-player result. If the loop cannot run it, the card stays Verified for one player and its evidence says the two-player check is still owed.

## 5. What the loop must never do

- Delete, skip or loosen a test or an assertion, or edit a card's acceptance list.
- Change persistent ids, the save schema (version 4), DataStore keys or the five attributes.
- Break the lobby, combat, progression, persistent ids or the Shen barrier.
- Modify `places/AsurasPath.rbxlx` or `outputs/AsurasPath.rbxlx`, or Publish. It only saves to Development 118614906972571.
- Create game passes or developer products, or spend Robux. Use ElevenLabs only inside the included credits: check usage first, and never allow overage or top-ups.
- Add anything that flashes or strobes (the `EffectsPreference.luau` limits).
- Use assets outside CC0, CC-BY (credited) or MIT, Creator Store models or Meshy.
- Copy any studied game's names, characters, story, art, music, levels or UI. Borrow no Malazan names, races, gods, places, factions, plot events or named systems.
- Edit files another session owns (section 9) without a hand-off.
- Open issues, posts or anything public outside the repository.

## 6. One iteration

0. **Budget.** Call `get_usage`. If the 5-hour window is at 75% or more, sleep until it resets. If the weekly window is at 85% or more, stop and report.
1. **Sync.** Run `git status` and `git fetch`, then fast-forward `ux/onboarding-overhaul` if the tree allows. Never stash or reset. Read the top of `BOARD.md`, `loop-notes.md` and `PROJECT_STATE.md`. The lead edits `BOARD.md` too: read it again right before every edit to it.
2. **Pick.** Resume a card left `Building` by an earlier iteration (an L card may need more than one). Otherwise take the first `Rework` card. Otherwise take the first Ready card whose dependencies are Verified or Accepted and whose files no other session owns. Set it to `Building` with the time, and record the start commit in `loop-notes.md`.
3. **Tests first.** Write the card's acceptance tests, run them and see them fail (`ecc:tdd-workflow`).
4. **Build.**
   - Luau: follow `ro-engineer`.
   - Models: only Opus builds them, with `blender-director` and the skills it routes to. Run one heavy Blender job at a time, under `work/vesperhold-claude/heavy.lock`.
   - Writing and art: follow `antislop`.
   - Code slices may go to codex-worker and audits to agy-worker, within the agent limits in section 9.
5. **Judge.** Run checks 1 to 4, then the reviewer (check 6). On a failure, fix and judge again. After three failed rounds, mark the card `Blocked` with the reason and go to step 8.
   - A blocked card's code must not stay uncommitted in the shared tree, where another session could commit half of it. Park it first: commit the card's files through a temporary index onto a local ref `expansion/<card>-parked`, which is never pushed or checked out. Then take only the card's own edits back out of the tree. If Studio holds them, revert them there by hash-guarded patch. Record the ref in the card's status and in `loop-notes.md`.
   - When the builder disputes a finding, it records the dispute and its evidence for the lead. The finding still counts as a failed round.
6. **Studio.**
   1. Take the Studio lock (section 9).
   2. Sync the card's working files by the hash-guarded method (project memory `studio-sync-without-rojo`): each Studio script must hash to the start commit's version before the patch and to the working file after it. The card lands only in step 7, so there is no commit to sync from yet. Hash Studio's copies first: a live sync from another session may already hold the working files.
   3. Run the card's Play probe (check 5). An `execute_luau` `require` gets its own copy of every module, not the running game's, so run the probe as a temporary server `Script` in `ServerScriptService` that reports through attributes. `WorldDefinitions` is deep-frozen, so a probe-only row goes in as a temporary Edit-mode line before Play and comes out, checked by hash, after.
   4. Delete `ServerStorage.StylAnimator`, the probe script, any probe-only line and any temporary rig.
   5. Save to Development, then release the lock.
   - A failed probe counts as a judge round: go back to step 5.
   - **Studio busy** (the creator, 3 Dec: "chats should be continuously working"). If another session holds the lock, do not wait. Land the card in step 7 with checks 1 to 4 and 6 passed, as `Built: Studio owed`, and queue its probe and save under "Studio queue" in `loop-notes.md`. When the lock frees, run the queue oldest first. A card becomes `Verified` only after its probe and the save. Cards that depend on a `Built` card wait until it is `Verified`.
7. **Land.**
   1. Add a `PROJECT_STATE.md` line of at most 60 words through an index blob, so the creator's STYL line stays unstaged.
   2. Check that `git diff --cached` is empty before staging anything else.
   3. Stage explicit paths, commit and push. If a file the card touched also holds another session's uncommitted hunks (`default.project.json` often does), commit only the card's hunk: build that file's blob from `git show HEAD:<file>` plus the card's change, and commit through a temporary index (`GIT_INDEX_FILE`, `read-tree HEAD`, `update-index --cacheinfo`, `write-tree`, `commit-tree`, `update-ref` with the old value).
8. **Record.** Set the card to `Verified` or `Blocked`, with its evidence. In `loop-notes.md`, write what was learned and what comes next.
9. **Pace.** Call `ScheduleWakeup` with the same loop prompt:
   - 120 s if the 5-hour window is under 50%;
   - 900 s from 50% to 75%;
   - above 75%, wake at the reset, at most an hour per wake, then check again.

## 7. Damping and stopping

- **Limits:** one card per iteration, and at most three judge rounds per card.
- **Two `Blocked` cards in a row:** stop and report.
- **A boundary breach found by the judge:** undo that card's own uncommitted edits (only the files the card touched), mark it `Blocked: boundary`, and stop.
- **No Ready card after the refill step (section 8):** stop and report.
- **The creator stops the loop** with a `Loop: stop` line at the top of `BOARD.md`, or by telling the loop session.
- **Every tenth iteration,** compare `CONTEXT.md` with the code, and list stale lines in `loop-notes.md` for the lead.

## 8. Keeping the board full

- When fewer than three cards are Ready, the loop may draft up to three new `Proposed` cards a day from the idea pool in `DESIGN.md`.
- It may promote its own Proposed card to Ready only if the card uses an approved template unchanged and touches nothing on the creator-only list. Every other card waits for the creator.
- **Approved templates** (set in `DESIGN.md` and approved by the creator):
  - a lore prop;
  - an easter egg;
  - a mini-quest on the existing dialogue, flag and objective systems;
  - a variant of an approved mini-boss archetype;
  - an ambient encounter.
- **Creator-only list:**
  - economy and prices, and progression numbers;
  - save data and monetization;
  - co-op networking;
  - new bosses and new regions;
  - anything that changes an existing quest's outcome.

## 9. Shared resources

- **Studio.** One user at a time.
  - Before taking it, message the other live Asura's Path sessions (find them with `ListAgents`).
  - Write `work/studio.lock` with the session, the card and the time.
  - Wait while another session's lock is under 45 minutes old.
  - Release the lock after the save.
- **Blender.** One heavy job at a time, under `work/vesperhold-claude/heavy.lock`. Only Opus builds models.
- **Git.** The index is shared with other sessions. Stage right before committing, and only explicit paths.
- **Files other sessions own** (3 Dec 2026):
  - The UI session: the HUD, menus, title, character creation and the Arsenal panel.
  - The original session: `ItemInspection`, `InspectionStage`, `InspectionCues`, `ArmorView`, `RoofFades` and `CameraClearance`.
  - A card that needs one of these gets `Needs creator` and a message to the owner.
- **Agents.** At most two background agents at a time, and at most one agy-worker.

## 10. Bringing it up in three stages

1. Run the first iteration by hand in the loop session, gate by gate. Fix this file wherever it was wrong.
2. Then run it self-paced with `/loop` in its own session.
3. Move to a cron schedule only after five clean iterations.

## 11. Review against the five failure modes

| Failure mode | How this loop avoids it |
|---|---|
| A vague goal that spins | Each card has a fixed, machine-checked acceptance list. The loop stops when no card is Ready or a decision is needed. |
| The builder grades itself | The suite, the no-weakening check, an independent reviewer and the Play probe decide. Only the creator sets Accepted. |
| Deleting tests to pass | Checks 3 and 4 fail any deleted or loosened test and any change to a guard suite. |
| Waiting to ask mid-run | Decisions come before launch (section 12). Anything new becomes a `Needs creator` card, not a guess. |
| Stale docs | The loop reads the board, its notes and `PROJECT_STATE.md` every iteration, and checks `CONTEXT.md` every tenth. |

## 12. The creator's decisions

The decisions, with options and the lead's recommendations, are in `DESIGN.md` section 9. On 3 December 2026 the creator answered D1 to D9 by taking every recommendation. The answers are in the table at the foot of `BOARD.md`.

- **What the answers unblock:**
  - D2: Milestone 2. The loop moves its cards to `Ready` at the start of its next iteration and records the answer in `loop-notes.md`. M2-02 still needs the creator's word on that card before it changes `test_combat_*`.
  - D3: the loop may promote its own template cards (section 8), up to three a day.
  - D4: card P-01, which the loop takes as soon as its current card is done.
  - D7: the default guard reward stands for Milestone 1.
  - D9: Milestone 4, the Twin Sentinels.
  - D1: card M1-09, vow beads. The creator set its numbers the same day.
- **Still waiting:** Borrowed Breath (D5) waits until the Lift ships, combat tuning (D6) until the first guards ship, and endings (D8) and the D10 calls until later.
- **New decisions** go in new rows of the same table. Until the creator answers one, the cards it blocks wait as `Needs creator`, and the loop moves them to `Ready` at the start of the iteration after the answer.

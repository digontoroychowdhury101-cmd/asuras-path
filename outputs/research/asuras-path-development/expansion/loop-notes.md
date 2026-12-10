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
- **4 Dec 2026, after iteration 25:** the creator answered three M5 questions. On the Warden coming back and on the bowls paying Essence, they asked the lead to decide from how successful RPGs like this one do it; on modelling the monk and porter, "yes". Recorded as D11 to D13; cards M5-04 to M5-06 are Ready, so the loop restarts.

## 11 Dec 2026 · M1-08 built offline (session 98ba4c46)

- M1-08 landed as db40af9b: one new altar, Altar_CanyonShoulder, serves both far arenas (22.2 s and 24.0 s at run speed). No shortcut gate; acceptance 2 is recorded as not applicable. The Play walk is still owed.
- **Terrain height is a global inverse-distance blend of node pins.** A new pinned node moves written Y values across the whole map. A new altar takes `TerrainDef.Unpinned`, which keeps its local pad and adds no pin.
- **Any new pad moves the massing sum.** `test_vesperhold_massing` sums heights over the map. Re-baseline it with a comment saying where the ground moved and by how much, measured against the old module.
- **verify_all stops at the first failing step.** A fail in `--all` hides every later suite, so rerun the whole thing after a fix. Its log cuts off FAIL names; to read one, run the suite alone with `check` changed to `error` on the first failure.
- Copying an old clean-worktree script needs every path changed, including the Windows-style `work\e38\<name>` ones passed to the junction scripts.

## 10 Dec 2026 · M3-07 landed, M3-01 and O-04 in Studio (session 98ba4c46)

- M3-07 built, reviewed twice, verified and landed (0db3a5ae). The orchestrator relaxed "expects no change" for the service (option A: an optional row `Clue`).
- M3-01's "one swing late" was the probe: the first swing after a long teleport has no blade tip. The probe now swings once out of reach first.
- O-04: Studio's `screen_capture` leaves out BillboardGuis, so notes look unopened in it. Take reading pages as window captures (computer-use `app_screenshot`) while the note is open. The Interact key (Z) and Space now reach the Play client through `user_keyboard_input`.
- The M5-03 probe predates the paid first touch and fails 13 checks for that one reason. Studio runs on the mock store (`IsMock`), so paid touches save nothing.

## Iteration 36 · Studio item 18 (8 Dec 2026)

- Ran 13:21 to 13:33 on 6fd8dace, single client, one fresh Play per probe. Digest 852804250 before and after; nothing changed, so no save. M1-04 FAIL 5, M1-05 FAIL 12, M1-06 FAIL 3. Captain 1 and both deserters passed.
- **Lesson: a Light pushed during the foe's swing never lands.** `openFight` waited only for the player to be Idle. Against a foe in Startup or Active the foe's hit lands first, the player drops into Hitstun, and the probe logs "no Light contact". Strike only when the foe is in an open state (Idle, Recovery, Blocking, Guard, Walking).
- **Lesson: knotless foes need wearing down.** A full-health deathblow (60% of max) leaves an ordinary foe at about 30 HP. The probes now set knotless foes to half health before the break, as Combat Systems advised, and log it.
- **Lesson: a server script cannot set `RunContext`.** It needs the PluginOrOpenCloud capability. A probe that needs a client half has the injector place it, as the same file again under a `.client.luau` name. The two halves meet on a RemoteEvent in ReplicatedStorage.
- M1-06's objective tracker stays on the onboarding step for a profile that has not finished onboarding. That needs a finished-onboarding test profile or a ruling.
- Next: rerun item 18 with the fixed probes.

## Iterations 34 and 35 · M5-09, Studio item 7 and the item 18 probes (8 Dec 2026)

- **M5-09** (a still bell at the Bell Terrace) landed as 9df7cb1: 39 parts, suite 434/0, review PASS, verify_all SUCCESS. Studio owed.
- **Studio item 7** (v450, 622932121): P-02, M3-06 and M5-08 pass for one player; the M1-04 and M1-05 captains pass at the scaled pay; ordinary foes failed the probe finish. Ledger row in `work/STUDIO_QUEUE.md`.
- **Item 18** (feb809d): the M1-04 and M1-05 probes wait out the player's stun, park idle foes and retry a survived deathblow; new M1-06 door-1 probe. READY in the queue, with M2-06 in its two-player line.

What they taught:
- **heavy.lock has a queue order** (orchestrator, 05:18): quiet windows first, then commit-unblocking verify_all runs oldest first, then Blender. A waiter takes the lock only after the chat ahead of it has had it.
- **A pay change breaks every probe that pins pay.** P-02 doubled the salt road and scaled the stair by 2.5; the M1-04 and M1-05 probes still expected the old numbers. Grep `tools/probes/` as well as `tools/` when a card changes a value.
- **Move a probe's player only after `AllReadySeconds`.** On unwritten ground Overworld returns the player to an altar, so a post or camp never streams in (M3-06 failed twice this way).
- **Discovery is a sweep every 60 server ticks.** At 5 to 40 Hz a first find can take 10 s or more to pay; wait up to 60 s.
- **A deathblow deals max(30, 60% of max health).** A fresh one-knot foe survives one; Combat Systems confirmed it is intended. A probe finishes ordinary foes with repeated deathblows, or wears them to half health first, and counts only deathblow falls.
- **No yield between a readiness check and the action it guards.** A 0.3 s wait let the break land during the player's recovery.
- `tools/qa/qa_inject.py` injects a `.server.luau` probe into Play; copy a probe to that name.

### Next

- Item 18 waits for its Studio turn. M1-07 and M1-08 wait on M1-04 and M1-05 being Verified. M3-07 is promoted on 9 Dec.

## Iterations 31 to 33 · M3-06, M5-08 and P-02 (8 Dec 2026)

- **Refill:** a Sonnet drafter wrote M3-06, M3-07 and M5-09 from the idea pool. It also found that O-D18 had already answered M5-08's question 4. Today's three promotions went to M5-08, M3-06 and M5-09; M3-07 waits until 9 Dec.
- **M3-06** (ab7a954): two witness crows and the canon C21 fix to the porter's sack prompts. The review caught a missing keep-out for M3-05's notices.
- **M5-08** (9d7e0be): the played memory. Codex left the Rojo mappings out; the loop added them and swapped a defensive `pcall` for a plain require, which took two harness edits in `test_bowl_memories`.
- **P-02** (abcfd76): the orchestrator's level bands, rows 4 to 10. The new `ProgressionRules` require broke six suites' stub environments; the loop wired them, each with its camp's real region. A summoned mob takes the region at its position, since no summoner link exists.
- **Studio:** still item 7. The orchestrator hands it over; the loop makes no Studio call before then.
- **Learned:**
  - Take `work/vesperhold-claude/heavy.lock` yourself for verify_all (`mkdir`, an `owner` file, release by renaming to `heavy.lock.released-<id>-<tag>`). Waiting for it to be free is not enough: a run that merely waits overlaps the next session's.
  - Pushing from Git Bash can fail on credentials (`/dev/tty`). Push from PowerShell.
  - After a worktree-built card lands, `git apply` its patch to the main tree, then `git reset -q -- <paths>`. That keeps other sessions' hunks in shared files, which overwriting from HEAD would drop.
  - A suite that loads a service from source with a fixed require map breaks when the service gains a require. Grep `tools/` for the service's name before adding one.

## Iterations 29 and 30 · M5-07 and M3-05 (7 to 8 Dec 2026)

- **M5-07, cleared ground at the Canyon Tomb:** landed as 1b47fd1, Built: Studio owed. Codex started it and Sonnet finished it, restoring the strict road check and moving the site off a slope. Sonnet review PASS.
- **M3-05, three more odd corners:** landed as 4317e12, Built: Studio owed. A codex build with Sonnet review fixes. Six rooms now share three regions, so the old one-room-per-region rule became at most two per region (orchestrator decision, creator may overrule).
- **Studio queue:** the shared queue in `work/STUDIO_QUEUE.md` now governs. This loop is item 7: M1-04, M1-05 (with the cut-one deflect step), M1-06 door 1, M2-06, then M5-07 and M3-05, single-client and two-player recorded apart.
- **Next:** no Ready card is eligible (M1-07 and M1-08 wait on M1-04 and M1-05). A Sonnet drafter is refilling the board under section 8 and researching M5-08's question 4.
- **Learned:**
  - A private-index commit failed when another session moved HEAD mid-commit. Use `commit-tree` plus `update-ref <new> <old>`, which refuses a moved ref.
  - Then write HEAD's versions of the card's files into the main tree, since a worktree-built card leaves the main tree looking like a revert.
  - `test_bowl_memories` pins every count of rooms and scenes, so two cards in flight that add rooms or scenes conflict on its one `check` line.

## Iteration 28 · M2-06 · Robber Crew hunts (5 Dec 2026)

- **Started:** from a2b7acf, usage 55% of the 5-hour window (weekly 82%).
- **Why this card:** it is the only Ready card whose dependencies are met. M1-03 and M2-03 are Verified for one player. M1-07 and M1-08 wait on M1-04 and M1-05, which are Built with Studio owed. O-03, O-04 and O-06 need a Studio turn.
- **How it is built:** a Sonnet builder writes the tests first, in the clean worktree `work/m1_06/clean`, then a Sonnet review. agy is out of quota.
- **Paused, 01:10:**
  - The Sonnet builder was cut off when the session ended. Its partial work stays in the worktree: `RobberCrews.luau`, the test, the Hermit dialogue and the `WorldService` start.
  - Codex hit its usage limit; it resets at about 04:19.
  - The weekly window is at 84%, so the card waits for codex rather than another Claude builder. The same brief is rerun when codex resets.
- **Stopped, 02:07:** weekly usage reached 86% (the stop is at 85%) and the 5-hour window 87%. The loop stops under section 6 step 0. Nothing else is in flight. M1-04, M1-05 and M1-06 wait on the Studio queue.
- **Landed later on 5 Dec:** the lead said to resume with codex only. M2-06 is Built: Studio owed.
- **Learned:** the Hermit's greetings are pinned by the protected `test_progression_runtime` (both their order and Farewell's place), and `test_witness` caps `DialogueService` at 149 lines. Add new NPC lines under a sub-node, and keep new logic in `DialogueActions`.

## Iteration 27 · O-01 · A fair probe for the grave-robber captain (4 Dec 2026)

- **Build:** a Sonnet builder rewrote only `finish()` in `tools/probes/m1_03_grave_robbers.luau`: a real Light opens the fight, then break, check, Heavy.
- **Studio (same lock, v296):** run 1 failed on captain 2 (the break landed during its own Startup; the Heavy came as a plain hit). The loop tightened readiness to "open, not mid-swing" and the Heavy to an Idle player; run 2 PASS. The hand fight by keyboard (item 4) is owed.
- **For the lead:** M1-03's round-3 failure was the probe's. M1-03 stays Blocked until the creator writes on it.

## Iteration 26 · M5-04 · The Warden stays down for those who beat him (4 Dec 2026)

- **Started:** from dcb990a, usage 3% of a new window (weekly 50%).
- **Build:** an Opus builder, tests first; data opt-in (`StaysDown` on the Warden's row), a gate in `AIService` and a flag check handed over by `WorldService`. Review (Sonnet) PASS; the loop fixed the stuck-`rising` path and the probe's restore order, and added a failed-rise case (107/0). `verify_all` SUCCESS.
- **Studio:** owed. The lock was held by other sessions (12:38, then 12:49), so the card lands as `Built: Studio owed`.
- **Studio (lock 12:56 to 13:02, Development v296):** the lock freed after the commit. Three files patched in one guarded batch; `m5_04_warden` PASS 12 checks; card Verified for one player.
- **Lead's queue:** O-01 to O-06 next, in order, then M5-05 and M5-06. From now on a card commit carries only its own card's scope.

## Iteration 25 · M5-03 · Bowl Memories: three cracked bowls (4 Dec 2026)

- **Started:** from 5f4694c, usage 23% (weekly 48%).
- **Build:** an Opus builder, tests first; a standalone start-up Script keeps Bootstrap untouched. Review PASS; the loop fixed two nits (canon names in Ren's line, the require inside the pcall). `verify_all` SUCCESS. Commit 84c0d6e.
- **Studio (lock 08:04 to 08:11, Development v292):** three scripts created in one guarded batch. `m5_03_bowls` failed once on Yun only, because the Snowfields terrain was not yet written and the Overworld returned the player to the altar; the rerun once every region was ready passed 41 checks.
- **Learned:**
  - A probe that stands a player in a far region must first wait for that region's `RegionReadySeconds_<region>` (or `AllReadySeconds`) on `Map_Overworld`; otherwise the unwritten-ground guard sends the player home.
  - A new server feature can start from its own Script that waits for the ready attribute, when Bootstrap belongs to another session.
- **Next:** Milestone 5 is built. Every other Ready card still waits on M1-03, so the board needs a refill (LOOP.md section 8). Today's three drafts are used, so the next refill is due on 5 December.

## Iteration 24 · M5-02 · A hearth scene: Lin and Gao after the first sovereign (4 Dec 2026)

- **Started:** from f8902f4, usage 16% (weekly 47%).
- **Build:** an Opus builder, tests first. Review round 1 FAIL: the title-screen trigger (the bonfire is the start altar, so the scene saved as seen under the title and the dismissing click skipped it) and "the disciple" for Shen. Fixed with a walk-6-studs begin rule on the server, a title wait on the client, neutral lines and a readable discovery id. Round 2 PASS. `verify_all` SUCCESS. Commit 7b75d6b.
- **Studio (lock 07:36 to 07:40, Development v291):** three scripts synced in one guarded batch (hashes match). `m5_02_hearth` PASS; with the title closed on the client, the whole scene played (41.7 s) and cleaned up.
- **Learned:**
  - The server never hears when the title screen closes. Anything that triggers near the start altar needs a begin rule the title cannot satisfy, such as walking a few studs.
  - To watch a client scene in a probe Play, destroy `PlayerGui.AsuraTitle` on the client first.
- **Next:** M5-03 (Bowl Memories).

## Iteration 23 · M5-01 · Cleared ground at the Warden's graves (4 Dec 2026)

- **Started:** from 379b8e4, usage 11% (weekly 47%).
- **Build:** an Opus builder wrote `test_cleared_ground` first, then the scene data, the client LocalScript and a read-only `AsuraGuardsCleared` attribute in `WorldService`. Review PASS; the loop fixed one probe nit. `verify_all` SUCCESS. Commit 047d19d.
- **Studio (lock 07:00 to 07:06, Development v290):** three scripts synced in one guarded batch. The first Play never loaded the profile (title screen, no errors, no world session); a restarted Play loaded it in 43 s. `m5_01_cleared` PASS; a client watcher confirmed the 43-part scene appears and goes with the flag.
- **Learned:**
  - If a probe reports "no world session", check the player's attributes for `AsuraEssence`. With none, the profile never loaded: restart Play rather than rerun the probe.
  - A client-only scene can be shown for a still by setting the gate attribute on the client alone; it does not replicate, so the server's state is untouched.
- **Next:** M5-02 (the Lin and Gao hearth scene).

## Iteration 22 · Board refill: Milestone 5 (4 Dec 2026)

- **Started:** from 552f910, usage 11% (weekly 47%). No Ready card had its dependencies met: M1-04 to M1-08 and M2-06 all wait on the Blocked M1-03.
- **Refill (LOOP.md section 8, D3):** three cards drafted from `DESIGN.md` ideas not yet on the board, each on an approved template unchanged and clear of the creator-only list, so each was promoted to Ready. M5-01 Cleared ground at the Warden's graves (EX-36, T5); M5-02 a Lin and Gao hearth scene after the first sovereign (EX-23, T5); M5-03 Bowl Memories, three cracked bowls (EX-32 held to T1, without the played memory). That is the day's three.
- **Passed over:** guard variants (T4) wait until M1-03's knot fault is understood, since a new guard could hit it too. Named Wanderers (EX-26) and Last Words (EX-22) need more than one template's systems.
- **Next:** M5-01.

## Iteration 21 · M4-05 · Entrance, oath and the pair's clue (4 Dec 2026)

- **Started:** from 84bf5ee, usage 61% (weekly 45%).
- **Build:** an Opus builder wrote `test_twins_entrance` first, then the entrance, sounds, clue, codex reveal and registry guard. It edited 10 files beyond the card's list, each justified, plus a safe snapshot addition to `lune_compat.py`. Review PASS; `verify_all` SUCCESS. Commit db3a01d.
- **Studio (lock 06:28 to 06:35, Development v289):** nine scripts synced through one combined batch of guarded patches (two created, seven patched). `m4_05_entrance` PASS after a one-line probe fix (`ProfileSchema` sits beside `Shared`, not in it).
- **Learned:**
  - The patch generator's combined batch can be written by a script and pasted by a Sonnet helper; resume the same helper with SendMessage for the probe paste.
  - A client watcher misses the first clip on a model that streams in already playing. Read clip starts on the server, or watch from before the spawn.
- **Next:** Milestone 4's cards are all built. The board needs a refill (LOOP.md section 8), or M1-03's ruling to unblock M1-04 to M1-08.

## Iteration 20 · M4-04 · Rewards and old profiles in both kill orders (4 Dec 2026)

- **Started:** from 633b385, usage 55% (weekly 44%).
- **Build:** an Opus builder traced the payout, appended 95 checks to `test_boss_rewards`, found no fault and changed no src. Review FAIL on the probe only (its deep compare would trip on the autosave stamp), fixed by the loop. `verify_all` SUCCESS. Commit 1438d68.
- **Studio (lock 05:34 to 05:38):** no sync needed. `m4_04_rewards` PASS on the third run; the first two failed one probe check that read Zhao's credit before the KO event had landed. The probe was patched in place in Studio and in the repo, with lengths checked equal. Nothing new to save.
- **Learned:** a probe that pays rewards can point `Persistence.Engine` at in-memory test stores. It is safe only on Studio's mock (`StudioLiveData = false`); prove it with a deep compare that leaves `lastSaveTime` out.
- **Next:** M4-05 (entrance, oath and the pair's clue) is Ready with both dependencies met.

## Iteration 19 · M4-03 · Move reads that match the server (4 Dec 2026)

- **Started:** from 390eb82, usage 48% (weekly 43%).
- **Build:** an Opus builder wrote the tests first (23 failed on HEAD), then the lane and the hammer's warning in BossEffects. Review PASS; its two notes fixed (a wrong comment, the probe's cleanup now in separate `pcall`s). `verify_all` SUCCESS on the second run. Commit 0bbe95a.
- **Studio (lock 04:51 to 05:05, Development v288):** BossEffects synced by hash; `m4_03_reads` PASS for one player; client sizes match the server.
- **Learned:**
  - Run nothing else that uses `lune_compat` while `verify_all` runs. Both write `tools/_lune_<suite>.generated.luau`, and `test_photosensitivity` failed once on a clash.
  - A probe player stays on the title screen, whose camera and depth of field cover the view. For a capture, bind a client camera at a late render priority and turn the title's depth of field off.
  - Screenshots take about 2 s each, too slow for beats 0.7 s apart. Use `video_capture` and check on-screen state with a client log. There is no ffmpeg on this PC to pull frames.
- **Next:** M4-04 (rewards in both kill orders) is Ready; M4-05 now has both dependencies met.

## Iteration 18 · M4-02 · Both kill orders, wipe and retry (4 Dec 2026)

- **Started:** from e50e185, usage 41% (weekly 42%).
- **Build:** an Opus builder wrote the tests first; only the fall-during-execution case failed on HEAD. BossDuo fix (9 lines). Review PASS, `verify_all` SUCCESS. Commit d88e386.
- **Studio (Development v287):** BossDuo synced by hash; `m4_02_orders` PASS after one probe fix (world ambience counted as a fight leftover).
- **Learned:** a probe that counts Workspace-wide leftovers must leave out world builds that finish during Play (the landmark builder runs for about 70 s).
- **Hand-off:** the overhead-tag fix in `DuoBars` belongs to the UI session; the exact line is on the card.
- **Next:** M4-03 (move reads) is Ready; M4-04 now has its dependency met too.

## Iteration 17 · M4-01 · The Twins' court (4 Dec 2026)

- **Started:** from 66f2659, usage 21% (weekly 40%). M1-04 to M1-08 and M2-06 wait on M1-03, so M4-01 is the first Ready card with its dependencies met.
- **Build:** an Opus builder surveyed the site offline, checked the Bellwood overlap, wrote `test_twins_court` first, then the court. Review round 1 FAIL (a second player could never join), round 2 PASS. `verify_all` SUCCESS twice.
- **Studio (lock about 04:00 to 04:25, Development v286):** nine scripts synced by hash. `m4_01_court` 22/22 PASS for one player.
- **Learned:**
  - The patch generator lost a blank line at the start of an inserted block, because Lua drops the line break straight after an opening `[==[`. The post-hash check caught it before any write. Test patches with `work/bin/luau/luau.exe` against `git show HEAD:<file>` first (memory `studio-sync-without-rojo`).
  - A sub-agent can paste large patch and probe scripts into `execute_luau` verbatim, which keeps them out of the loop's own context.
- **Next:** M4-02 (both kill orders, wipe and retry) and M4-03 (move reads) are Ready now that M4-01 is Verified. Owed for M4-01: the two-player check, a Studio replay of Shen's reset and victory, and the AR02 meshes.

## Iteration 16 · M2-04 · The Lift (4 Dec 2026)

- **Started:** from 42630eb, usage 10% (weekly 38%).
- **Build:** an Opus builder wrote `test_the_lift` first, then `LiftRules`, `LiftService`, the `Lift` client script and small hooks in WorldService and CharacterService. Review round 1 FAIL (an early release locked other friends out), round 2 PASS. `verify_all` SUCCESS.
- **Studio (lock 02:05 to 02:40, Development v284):** five files synced by hash; `m2_04_lift` 26/26 PASS for one player after a probe fix.
- **Learned:**
  - A fresh body sits at a displaced point for up to about 2 s before CharacterService restores it to its spawn. A probe that reads a respawn's position must wait for `IsSettling` to clear.
  - A Python sync generator on Windows must write with `newline=''` and emit `\n` escapes, or the Luau patch carries raw line breaks inside quoted strings and fails to parse.
- **Next:** M2-04's two-player check joins the owed list. The next Ready card with its dependencies met is M4-01, unless the lead settles M1-03 first.

## Iteration 15 · M1-03 rework · Blocked (4 Dec 2026)

- **Started:** 01:01 after the usage reset. An Opus builder traced the v276 failure to the walk-home re-arm in AIService: a guard with no recent sighting walked home and re-armed both knots. A finish now targets the finisher. Review PASS, `verify_all` SUCCESS, commit ccbf76b.
- **Studio (lock 01:26 to 01:42, Development v283):** AIService synced to ccbf76b by hash. The probe still fails 11 checks. Captain 1 drops one knot, then stands Idle after the second finish; captain 2 keeps both knots. Both read mode Patrol, target nil, lastSeen nil before the finish.
- **Result:** Blocked after three failed rounds (review round 1, the v276 probe, this probe). The code was already landed, so nothing is parked.
- **Also:** the boss session ran the two-client boss-health check on v276 and it passed 9/9 (recorded on M2-03). Its multi-client harness `tools/qa/BossScaleMultiClient.*` can run the other owed two-player checks.
- **Learned:** offline harnesses stub sight and timing, so they can pass where Play fails. For a guard fight, a short hand test in Play is worth doing before the third round.
- **Next:** the lead decides on M1-03, either a hand test in Play or a probe that fights through real input. Meanwhile M2-04 (The Lift) is Ready, since M2-03 is Verified.

## Studio run · the queue of eight cards (3-4 Dec 2026)

- **Lock:** taken 23:41 on 3 Dec after the Titan session released it (Development v263); released 00:38 on 4 Dec. A Studio agent synced every mapped script to HEAD 90be5f2 (all 349 match by hash) and saved Development **v276**.
- **Hash guard:** CharacterService and AIService in Studio were mixes of committed hunks from earlier partial syncs, so they matched no single commit. HEAD held every hunk in both, so the lead had them patched to HEAD. The Titan session's BossMotion and BossBodies were newer than HEAD at the start, and HEAD caught up with them at 7a5d4d7.
- **Results:** Verified for one player: M2-02, M2-03, M2-05, M3-01, M3-02, M3-03, M3-04. M1-03's probe failed (the second captain never loses a knot), so it goes back to Building for its next judge round.
- **Owed:** every two-player check; the M1-03 ledger card and M3-01 note as client GUI screenshots.
- **Learned:** a probe that measures GUI text on the server always fails (card 0x0). Drop the check from server probes and take a client screenshot instead.
- **Studio profile:** the Play runs left these finds on the Studio test profile: Founder lore, the five eggs, The Short Rope and the three rooms. Later probes on this profile take their "already found" paths.
- **Next:** after the usage window resets, rework M1-03 (the captain's knots). M2-04 is now Ready, since M2-03 is Verified.

## Iteration 14 · M3-04 · Odd corners (3 Dec 2026)

- **Started:** 22:59 AEDT, start commit 209ec80. Studio was closed at the start. At 23:30 it was open in Play, but the Titan session held `work/studio.lock` (taken 22:59), so the queue waits. That session was asked to say when it releases.
- **Built:** M3-04, commit c59fb4d. An Opus builder wrote the test first. One review round, PASS; the same builder then made the review's fixes. `verify_all` SUCCESS before and after.
- **Learned:**
  - Window gaps let a server raycast reach props from outside. The odd-corners test now casts from every spot just outside each room's walls; later room kits should copy it.
  - Puzzle props that look alike need their own prompt labels and a note on pick-up, or a wrong try feels like a broken room.
  - verify_all in the shared tree failed once at stage 8 on the Titan session's uncommitted BossMotion (the harness had no `game`). A clean copy of HEAD needs `work/bin` and the ignored asset data files, so it is slow to set up. Asking the owning session to land its fix was quicker, and it did (7a5d4d7).
- **Studio:** the Titan session released the lock (Development v263). The loop took it at 23:41 and a Studio agent is running the queue.
- **Next:** record the queue's results. No Ready card is left without a dependency on a Built card (M1-04 to M1-08, M2-04, M2-06 and the M4 cards wait on Studio or on M4-01). M4-01 has no dependency but is size L. Take it next, unless the queue runs first.

## Iteration 13 · M3-03 · Witness birds (3 Dec 2026)

- **Started:** 22:20 AEDT, start commit df381e9. Studio closed; no lock taken.
- **Built:** M3-03, commit 8966672. An Opus builder wrote the test first. One review round, PASS; the same builder then made the review's fixes. `verify_all` SUCCESS before and after.
- **Also landed:** the M3-01 review follow-up (the creator, 3 Dec: "u can utilise more codex agents if needed"). Codex fixed the restart race. Its blade-tip side bound was dropped: by its own check an equipped Dao, swung square at the crack, ends 0.8 studs outside it.
- **Learned:**
  - A reviewer who knows the board can see a clash with a card not yet built: a crow 43 studs from the guard post where M1-05 will put its fight. Placement tests now keep the Stair guard posts clear.
  - Tighter hit checks need a check against real weapon reach before they land, or they refuse fair hits.
- **Next:** the Studio queue once Studio is open, then M3-04 (odd corners), the last Ready card with no dependencies. After that the board needs refilling (section 8) or Studio checks to unblock the M1 and M2 cards.

## Iteration 12 · M3-02 · Five easter eggs (3 Dec 2026)

- **Started:** 21:35 AEDT, start commit d318cfe. Studio closed; no lock taken. M1-04 to M1-08, M2-04 and M2-06 still wait on Built cards.
- **Built:** M3-02, commit d9a3611. An Opus builder wrote the test first and saw it fail. One review round, PASS. The loop fixed the bell line, the seat notice and the probe's cleanup afterwards. `verify_all` SUCCESS before and after.
- **Learned:**
  - The review read the lore source and caught a line that contradicted it (canon has one flat bell, the seventh, on the Terrace). Give the reviewer the narrative files to check egg and clue lines against.
  - NarrativeCatalog tablet text is pinned by other suites, so new clue lines go on new notice props.
- **Next:** the Studio queue once Studio is open, then M3-03 (witness birds) or M3-04 (odd corners), neither with dependencies.

## Iteration 11 · M3-01 · Walls that remember (3 Dec 2026)

- **Studio queue:** not run; Studio stayed closed (no Studio listed at 20:59 or 21:20). No lock was taken.
- **Choice:** M1-04 to M1-08 and M2-06 wait for M1-03 to be Verified, and M2-04 waits for M2-03. M3-01 has no dependencies.
- **Built:** M3-01, commit a1b07e7. An Opus builder did the work. One review round, PASS, with one should-fix for Studio (a two-client walk-through) and six nits. `verify_all` SUCCESS.
- **Learned:**
  - The builder's own placement test caught a first Saltreach spot inside Qasr Melh (it had checked the wrong road). Placement tests should loop over every keep-out table, not a chosen few.
  - Per-player doors work by turning off CanCollide on the opener's own client: the server never moves the character, so nothing re-blocks them.
- **Next:** the Studio queue once Studio is open, then M3-02 (no dependencies).

## Iteration 10 · M1-03 · The grave-robber camp (3 Dec 2026)

- **Studio queue:** not run. Studio was closed at 19:44 (both windows shut cleanly). The lock was taken at 20:01 and released, nothing was synced, and Development stays at v257. The queue waits for the creator to open the place.
- **Built:** M1-03, commit 56a2457.
  - An Opus builder did the work. Round 1 FAIL: the ledger path was never run, the text overflowed, and the captain had no animations. Round 2 PASS.
  - `verify_all` SUCCESS.
- **Learned:**
  - A server-side probe can't prove that GUI text fits. Use a Play screenshot as the evidence.
  - `test_combat_contact` caps CombatVfx under 150 lines, so new effects go in GameFeelController.
- **Next:** the Studio queue once Studio is open, then M1-04.

## Iteration 9 · M2-03 rework and the M2-05 audit (3 Dec 2026)

- **Creator, 3 Dec:**
  - "Players must do efficient damage to bosses, for now, it'll be 10% total damage and only then can they get exp, currency, etc."
  - "Use blendr and import bosses into the game, same way Shen was done" (passed to the boss session).
  - "ensure that there are no bugs like that in our code and fix".
- **Built (commit 1d3148f):**
  - A DamageShare ledger per foe. Every reward path now asks it: mob kill, contributor share, the Warden, boss loot.
  - The audit found that ProfileStore refused a second save instead of waiting, plus five smaller cases. All are fixed: codex did the persistence files, and the loop fixed the WorldService save queue.
- **Review:** round 1 FAIL (boss loot leaked, a throwing save could pay twice, a stolen last blow paid no one). Round 2 PASS. `verify_all` SUCCESS.
- **Learned:**
  - `test_retired_unreachable` only prints "REACHABLE BUT UNMAPPED". A new shared module also needs a `default.project.json` entry, or its require fails in game. `test_damage_share` now checks the entry.
  - The boss session edited AIService at the same time. Each session committed only its own hunks, and its commit landed first.
- **Next:** at 82% of the 5-hour window the loop waited for the 09:00Z reset. Then run the Studio queue when the lock frees, or M1-03 or M3-01.

## Iteration 8 · M2-05 · Witness (3 Dec 2026)

- **Started:** 18:12 AEDT, start commit 39a4d13.
  - Passed over: M1-03 (`Overworld.luau` still holds the landmark session's uncommitted edits) and M2-04 (it depends on M2-03, which is only Built).
  - Studio is held by win-134.
  - Design: a pure `WitnessRules` module picks party members within 60 studs. `DialogueService` emits a success hook and adds no require, because the progression harness copies it with a fixed import map. A new `WitnessService` then writes each witness's own flag through the existing lore and quest calls.
  - Built by codex-worker; judged here.
- **Before judging:** `test_rest_dialogue` caps `DialogueService` below 150 lines, so the hook moved into `DialogueActions`, with three `Actions.share` calls on existing lines.
- **Judge round 1:** FAIL. A server-wide `sharing` flag dropped any share made while another was still saving, so an errand step or bell lift could be lost for good. Round 2 PASS.
- **Result:** Built: Studio owed, commit ff4b32d. `verify_all` SUCCESS. One earlier run stopped at win-134's work-in-progress terrain check; a scratch copy without it passed, and the real run passed once win-134 fixed it.
- **Learned:**
  - Check line-count and require-map guards (`test_rest_dialogue`, the progression harness) before choosing where a hook goes.
  - One flag for the whole server, held across awaits, is a silent drop. Key the guard per item instead.
- **Next:** M1-03, if `Overworld.luau` is clean. Otherwise the Studio queue when the lock frees, then M3-01.

## Iteration 7 · M2-03 · Party scaling and own rewards (3 Dec 2026)

- **Started:** 17:20 AEDT, start commit 68dac02. M1-03 comes first on the board, but it was passed over this time: its placement goes in `Overworld.luau` at the Canyon Tomb forecourt, and the landmark and boss sessions have uncommitted edits in that file now. M1-03 is retried next iteration. Design: a new pure `PartyScaling` module (health x1.0, 1.6, 2.1 and posture x1.0, 1.25, 1.45, keeping current fractions, rescaling only outside Startup and Active), applied from an AIService step. Mobs count the largest party within 40 studs; bosses count living fight participants. Mob Essence and ore go to each party member near the kill. A local "Sized for N" tag shows on scaled foes. Built by codex-worker; judged here.
- **Before judging:**
  - Two fixes came first. A 900-health boss at 2.1x would pass `Combat.pack`'s u16 health limit of 1638.375, so scaled values are capped there. Posture then follows a fixed share of the health rise actually given, so it still rises less than health.
  - `verify_all` also caught `test_boss_runtime`. That harness builds a boss with no scale base and runs `applyPhase`, so `applyPhase` scaling is now guarded and the harness runs as at HEAD.
- **Judge round 1:** FAIL on a boundary. I had changed the wiring in `test_progression_runtime.py` (the harness copies `onEvent` alone), and LOOP.md:41 bars any diff to `test_progression_*`. It was reverted. Party pay moved to its own KO listener, `onPartyKill`, so `onEvent` matches HEAD byte for byte.
- **Judge round 2:** PASS.
- **Result:** Built: Studio owed, commit 99a4e26. `verify_all` SUCCESS, on the fourth run: three runs collided with other sessions' `verify_all` over the shared `work/legacy` files, so the fourth waited until no other run was going.
- **Learned:**
  - Harnesses lift private functions out of service source by text slices (`onEvent`, the `applyPhase` range). Keep a new helper outside those slices, or add a new listener, rather than calling it from inside one.
  - Concurrent `verify_all` runs clobber `work/legacy`, so wait for others to finish.
- **Next:** M1-03, if the landmark and boss sessions have committed their `Overworld.luau` edits. Otherwise M2-05.

## Iteration 6 · M2-02 · Safety kit and bell-calls (3 Dec 2026)

- **Started:** 16:40 AEDT, start commit 7562f44. M1-03 waits on M1-02's Studio probe, so M2-02 is the first eligible card. Open-world PvP is already off unless the debug attribute `AsuraOpenPvP` is set, and no `test_combat_*` reads it, so the card needs no combat test change. Built by codex-worker; judged here.
- **Judge round 1:** FAIL on acceptance 4 only. `verify_all` passed, and the code and remote checks hold. The failure is that PartySafety, SendBellCall and the remove handler had no behavioural tests. Seven smaller fixes ride along: un-hide during a duel, charge the request budget for invalid calls, cap the Look here ray at 60 studs, gate the wheel on the menu, hide particles and trails too, split the start line, and record the gamepad gap. Sent back to codex-worker.
- **Result:** Built: Studio owed, commit 6e121a2. Review round 2 PASS: the reviewer broke the code nine ways in a scratch copy and each break failed its test. `verify_all` SUCCESS. The landmark loop held Studio, so the probe is queued.
- **Learned:** a test that only greps the source proves little. The reviewer asked for mock-driven tests that fail when the behaviour breaks, and the builder's 41 mutation checks were the evidence that convinced it.
- **Next:** run the Studio queue when the lock frees. M1-03 is eligible now that M1-02 is Verified; M2-03 and M2-05 are also open.

## Iteration 5 · M1-02 · Rework (3 Dec 2026)

- **Started:** 16:20 AEDT, start commit b21c61a. The creator chose Rework. Code restored from `expansion/m1-02-parked` (applied cleanly over M2-01).
- **Result:** Built: Studio owed, commit fdfea71. Review round 4 PASS, `test_threat_code` 53/0, `test_photosensitivity` 240/0, `verify_all` SUCCESS. The UI session held Studio, so the probe is queued.
- **Learned:** a cosine ramp peaks at pi/2 times the linear rate, so a fixed 0.35 s eased ramp would step faster than the old limit; stretching the length with the size of the change keeps both rules. The cap must jump while no mark shows, or a first mark under ReducedFlashes waits 0.35 s for the cap.
- **Next:** run the Studio queue when the UI session frees the lock, then M2-03 or M2-05 (both depend on M2-01) or M1-03.
- **Studio (during iteration 6):** probe PASS for all three answers, Development v237, M1-02 Verified. Learned: an AI-driven probe must check the foe can see the test player; the Warden's court walls hid a player 10 studs ahead.

## Iteration 4 · M2-01 · Altar party (3 Dec 2026)

- **Started:** 15:10 AEDT, start commit 0007d09. Built by codex-worker; judged here.
- **Result:** Verified for one player, commit 147fe18, Development v233. Review round 1 FAIL (party prompts on Interact hid Rest), round 2 PASS. `test_party_rules` 75/0, `verify_all` SUCCESS, single-client Play probe PASS.
- **Learned:** ProximityPrompts on one key show only one at a time, so new world prompts need their own key or Rest disappears. Roblox no longer returns invite recipients, so joins are friend-gated with the party id in `LaunchData`.
- **Owed:** the two-player Play check; a gamepad button for party prompts (creator's call).

## Iteration 3 · M1-02 · Blocked after three rounds (3 Dec 2026)

- **Built by** codex-worker (round 1) and agy-worker (rounds 2 and 3). `verify_all` SUCCESS with the card in the tree (threat code 47/0, photosensitivity 240/0).
- **Round 1 FAIL:** marks were about 2% opaque (the full-screen flash cap applied to a small mark), the probe did not find the client mark, and interrupted fades were short. Fixed: 56 px marks with an area-weighted cap.
- **Round 2 FAIL:** the cap stepped with the mark count, Dodge was unreachable, and the probe ignored resolution. Fixed. The leash case is truthful: the queued attack still fires.
- **Round 3 FAIL (blocking):** fades are rate-limited (`dt/0.35`), so a partial change (to a capped sub-full peak) takes under 0.35 s. Fix: drive each mark and the cap with a fixed-length eased ramp (`ThreatCode.stepRamp`) and test a sub-full ramp. Not blocking: guard `anchorMark` with `IsDescendantOf(game)`, and rebind a retiring mark to a re-added root.
- **State:** parked (3 Dec, after the usage reset) as commit on `expansion/m1-02-parked`, taken out of the tree by hash check, set `Blocked` on BOARD. Waiting on the creator: rework or hold.
- **Paths:** new `src/shared/ThreatCode.luau`, `src/client/Controllers/ThreatMarks.luau`, `tools/test_threat_code.luau`, `tools/probes/m1_02_threat_marks.luau`. Edited: `AIService`, `GuardRoster`, `WorldDefinitions`, `CombatRules`, `WeaponSchema`, `Bootstrap.client`, `default.project.json` (two M1-02 entries only), `tools/test_photosensitivity.luau`. Not ours: `BiomeDressing`, `Overworld`, `test_landmark_layout`, `test_vesperhold_massing`.

## Iteration 2 · section 12 moves (3 Dec 2026)

- **D1:** the creator approved the vow-bead numbers ("Use those numbers": +6 health and +3 posture per four beads, at most six steps). M1-09 moved to Ready.
- **D2:** the altar party of three comes first. M2-01 to M2-06 moved to Ready. M2-02 still needs the creator's word on its card before it changes `test_combat_*`.
- **D3:** the loop may promote its own template cards, up to three a day.
- **D4:** P-01 (no pot) is Ready, and its approval covers its named wager checks only.

## Studio queue

Run oldest first when `work/studio.lock` frees (LOOP.md section 6, step 6, "Studio busy").

- Ran 4 Dec 2026 (Development v276); see "Studio run" above. Still owed: every two-player check, the M1-03 and M3-01 GUI screenshots, and M1-03's probe after its knot fix.

## Iteration 2 · M1-09, M1-10, P-01, and the M1-01 probe (3 Dec 2026)

- **Studio:** took the lock after the UI session saved v220. Each card's files were hash-patched from the tree and checked against HEAD first. Saved to Development v222, then the lock was removed and the UI, Bellwood and landmark sessions were told.
- **M1-01:** the reworked code passed its Play probe (`KnotsLeft` 2, 1, 0, then KO). Verified, commit 623f20f.
- **M1-09:** vow beads. Review PASS, `test_vow_beads` 39/0, live DeriveStats probe on copies PASS. Verified, commit 87561cb.
- **M1-10:** the finisher keeps the kill. Review PASS, `test_finisher_credit` 14/0. Verified, commit 75d3e1d.
- **P-01:** wagers closed, built by codex-worker. Review PASS, `test_wagers_closed` 10/0, Play probe PASS. Verified, commit 79748f8.
- **verify_all:** SUCCESS over the whole tree with all three cards.

### Learned

- **Profiles in Play.** The player sits on the title screen, so `PersistenceService.Get` is nil until a slot loads. A probe that needs a profile calls `PersistenceService.Load` itself. Studio uses the mock store (`IsMock`), so no real save is touched; a probe still removes any record it seeds.
- **Plain Luau has no `io`.** A suite that reads source files imports `@lune/fs`, so `lune_compat --all` runs it and it needs no `verify_all.sh` line.
- **Check for the lock first.** Before writing `work/studio.lock`, read it; a lock under 45 minutes old belongs to another session.

### Next

- M1-02 (three-answer threat code) now that M1-01 is Verified, then M1-03 onward.
- M2-02 needs the creator's word on its card before it changes `test_combat_*`.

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

## 11 Dec 2026 · O-03 owed checks, as playtest steps for the creator (session 98ba4c46)

The two-client sweep cannot do these: Studio's test accounts are not Roblox friends, and a script cannot press keys, swing, or hear. Each needs two real players unless marked. Card in brackets.

**With a Roblox friend in the same server**

1. Form a party at an altar: one invites, the other accepts. Both see the party on screen. [M2-01]
2. In the party, hit each other outside the Colosseum: no damage lands. [M2-02]
3. The leader removes the other member: the member leaves the party on both screens. [M2-02]
4. Hold N ("Walk on") on the other player: only your own view changes. [M2-02]
5. Walk into a Colosseum ring together and duel: hits land there, and only there. [M2-02]
6. Fight one foe together: it is visibly tougher for two. [M2-03]
7. Get knocked down: your friend sees the lift prompt on their screen and lifts you. [M2-04]
8. Read a memorial tablet while your friend stands by: both get the quest step, and the reader sees the dialogue window. [M2-05]

**With any second player (a friend not needed)**

9. Swing three times at a hidden wall: it cracks and opens for you only. Take a front, left and right still of the crack. [M3-01]
10. Press Listen at a crow pair: only you hear the line. [M3-03]
11. Both press the Twins' gate prompt after walking from the Bamboo Shrine. [M4-01]
12. Die to the Twins' own attacks (not seeded), and wipe together once. [M4-02]
13. Finish the Twins together with throwaway accounts: the clear and the Essence are paid to each player once. [M4-02]
14. One player runs far enough for the Twins to stream out, then returns: the overhead tag comes back right. [M4-02]
15. Listen at the Twins' entrance: both fighters hear the sounds, and a third player outside the gate hears none. [M4-05]
16. Fight the Warden beside a player who has already cleared him: that player's world is untouched. [M5-01]
17. Skip the hearth scene with a key or a tap. [M5-02]

M4-05's entrance clips and oath change were not seen on either client in the 11 Dec run, because both title screens were still up (the harness never passed them). The harness now passes the opening first; the rerun is owed in the next Studio turn.

## 11 Dec 2026 · Placement changes: run the neighbours' suites (session 98ba4c46)

- Moving any camp, crew or guard: run `test_robber_crews` locally with the camp's own suite, `test_odd_corners`, `test_salt_road_bandits` and `test_stair_deserters`. The toll-camp move to segment 19 passed thirteen local suites and failed verify_all on `test_robber_crews` (Saltreach_Rise spacing), which I had not run.
- Time a run back to first contact (a foe's AI.SightRange, or AIService.IsHunting in Play), not to the captain's spot; and time it from the stamina rules, not SprintSpeed.

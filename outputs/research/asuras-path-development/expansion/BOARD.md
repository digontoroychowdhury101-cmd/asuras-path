# The expansion board

Loop: run

*The creator stops the loop by changing the line above to `Loop: stop`.*

## How this board works

- One card is one piece of work the loop can build, prove and land. Cards come from [DESIGN.md](DESIGN.md), and the rules are in [LOOP.md](LOOP.md).
- States: `Proposed → Ready → Building → Verified → Accepted`, plus `Needs creator`, `Blocked` and `Rework`.
- The loop writes only `Status:` and `Evidence:`. The creator writes `Creator:` (`Accept`, `Rework: <note>`, `Hold` or `Drop`).
- The loop takes cards in board order: a card left `Building` first, then the first `Rework` card, then the first `Ready` card whose dependencies are `Verified` or `Accepted`.
- Every card also passes the seven checks in `LOOP.md` section 4 and the "every card" list in `DESIGN.md` section 10.
- The lead wrote this first board from the creator's request: "small mini mini bosses like grave robbers, bandits", and "endless lore and small easter eggs and mini quests".
- On 3 December 2026 the creator answered decisions D1 to D9, taking the lead's recommendation on each. The answers are in the table at the foot of this board.

## Facts every card relies on

- **Guards.** A mini-boss is a row in `WorldDefinitions.Mobs` (the Warden is at `src/shared/WorldDefinitions.luau:411`), placed in `Overworld.Minibosses` (`src/shared/Overworld.luau:133`).
- **Saves.** The first defeat saves a flag through `RecordMinibossDefeat` (`src/server/ProfileStore.luau:950`). Hidden finds save through `RecordDiscovery` (`ProfileStore.luau:978`). Neither needs a save change.
- **Default guard reward (D7):** 60 Essence per kill, 400 once, no gourd charge.
- **Files the loop must not edit:**
  - The UI session's files: the HUD, menus, title, character creation and the Arsenal panel. Among them are `BossHud`, `HudKit`, `HudVisibility`, `InterfaceController`, `PauseMenu`, `UiKit`, `VitalsTags`, `ArsenalEquipment`, `ArsenalPanel` and `Bootstrap`.
  - The original session's files: `ItemInspection`, `InspectionStage`, `InspectionCues`, `ArmorView`, `RoofFades` and `CameraClearance`.
  - Any file with uncommitted changes the loop did not make (check `git status`).
  - A card that needs one of these gets a hand-off message to the owner, noted in its Evidence.

---

## Policy: before the next guard

The loop takes this card as soon as its current card is done.

### P-01 · Colosseum duels without a pot
- **Status:** Verified (3 Dec 2026), commit 79748f8, Development v222.
- **Creator:**
- **Size:** S · **Depends on:** nothing · **Design:** `DESIGN.md` section 7 (the wager risk), decision D4
- **Files:**
  - `src/server/Services/WagerService.luau` and `src/shared/ArenaRules.luau`;
  - the wager checks in `tools/test_progression_runtime.py` and `tools/test_colosseum_runtime.luau`;
  - new `tools/test_wagers_closed.luau`.
- **What the player sees:** spectators still watch duels from the balcony, but they can no longer stake Essence on them. The wager panel says wagers are closed. Duelists still fight for rank.
- **Why:** a spectator stakes 50 to 500 Essence on another player's duel, and winners receive 1.8 times the stake (`WagerService.luau:104`). Roblox's rules, as quoted in 2023, bar simulated betting with items of value, and the current text has not been read. The creator chose no pot until the rule is checked (D4, 3 Dec).
- **Acceptance:**
  1. One switch in `ArenaRules` closes wagers. While it is off, the server refuses every `Wager` action and takes no Essence. `Refresh` still answers, with a message that wagers are closed.
  2. Every wager still `Pending` settles as a full refund of its stake, whether its match ends, the server shuts down or `Recover` runs at the next join. Nothing pays out and nothing is lost. `Settled` records stay as they are.
  3. The save schema (version 4), the `arenaWagers` field and the `AsuraSpectatorWagers_v1` store are unchanged. No record is deleted.
  4. Duels, ranks (ELO), match ids and the match journal are unchanged. `test_colosseum_runtime` keeps its duel and ELO checks, and they pass.
  5. The creator's D4 answer approves changing the wager checks in `tools/test_progression_runtime.py` (lines 637 to 673 today) and in `tools/test_colosseum_runtime.luau`. The 1.8× payout checks become checks that wagers are refused and pending stakes refunded. No other line of a guard suite changes, and no check is removed without a replacement.
  6. The rule check: read Roblox's current Community Standards and Terms of Use on gambling. Record the links, the date read and a one-sentence summary in Evidence. The pot stays off whatever they say; whether it ever returns is the creator's call.
  7. Play probe: a spectator's wager is refused with the closed message and their Essence does not change, and a seeded pending wager refunds in full. `PASS`.
- **Boundaries:**
  - Keep the wager code behind the switch. Do not delete it.
  - No change to the duel queue, ranks or duel rewards.
  - The panel's layout belongs to the UI session. If it needs more than the server's message, hand it off.
- **Evidence:**
  - **Studio, queue item 25 (8 Dec 2026, Development as v486, one player, build edc49d66, digest 852804250 before and after; under load):** `tools/probes/p_01_wagers_closed.luau` printed PASS, with its client block run through execute_luau in Client mode at Stage "wager". A spectator's wager gets the exact refusal, Qi is unchanged, and no wager record is made. The refresh lists the closed duel with the same message. A winning Pending wager returns exactly its stake (its item 7).
  - Switch: `ArenaRules.WagersEnabled=false`. `WagerService` refuses a wager before any escrow, and the balcony panel always reads "Wagers are closed." with `open=false`. The wager code, the ledger store and schema 4 are kept.
  - Refunds: every Pending stake is refunded in full on match end, on `Recover` (the 5 s loop and each join) and on `Close`. Settled records are untouched. A record already settled pays nothing a second time.
  - Tests: `test_wagers_closed` 10/0, colosseum runtime 135/0, progression runtime 193 checks, `verify_all` SUCCESS. Only wager checks changed in both guard suites, and each removed payout check has a refund or refusal check in its place.
  - Play probe (mock store): a seeded 120 stake was refunded by `Recover`, so Essence went from 500 to 620 with the record Settled. The probe then removed its record and Essence was 500 again. No console error beyond the baseline.
  - Review: PASS. Not blocking: an off-balcony Refresh gets no reply while closed. The builder added a 512-record history cap in place of the old prune, which matters only if wagers reopen; that is for a reopen card.
  - Roblox rule read on 3 Dec 2026 at about.roblox.com/community-standards (no update date shown): "No real money, Robux, or in-game items of value may be exchanged in connection with any gambling activities." Essence is likely an item of value, so the pot stays closed. The Terms of Use page refused automated reading.
  - Hand-off: the balcony's "Bell sounded" rows and the panel's look are the UI session's.

### P-02 · Enemies and places pay by region
- **Status:** Built: Studio owed (8 Dec 2026). Queue item 7 (8 Dec, v450): region pay seen in Play. Still owed: Essence logged at each first kindle against section 2.4 of the doc (its risk 9), and the two-player check (party shares).
- **Creator:** Orchestrator decision on the creator's delegation, 8 Dec 2026: [LEVEL_BANDS_RESEARCH_2026-12-08.md](../../../orchestration/LEVEL_BANDS_RESEARCH_2026-12-08.md) section 4, rows 4 to 10 (committed 27b55ca). It also answers D7 for guards outside the Bellwood.
- **Size:** M · **Depends on:** nothing · **Design:** the level-bands doc, sections 1, 2 and 4
- **Files:**
  - `src/shared/ProgressionRules.luau`: `Rules.RegionEssence = { Forest = 1, Snowfields = 1.5, GoldenRavine = 1.5, AridBasin = 2, MountainAscent = 2.5 }`, `Rules.regionEssence(base, regionId)` (rounded; an unknown region pays ×1) and `Rules.PlaceEssence = 50`;
  - `src/server/Services/AIService.luau`: the mob spawn and the summoned-mob spawn pass `Rules.regionEssence(mob.Essence, region)` to `newAgent`. The boss spawn is not touched;
  - `src/server/Services/WorldService.luau`: `grantMinibossReward` scales `reward.Essence` by the guard's region in both the store call and the cue; `discover` pays `Rules.regionEssence(Rules.PlaceEssence, place.Region)` through `RecordDiscovery` for landmarks and POIs whose Kind is not `Cache`. The read-find path is not touched;
  - `src/shared/RobberCrews.luau`: the drop (10 to 20) and `Ceiling = 60` scale by Saltreach's 2;
  - `src/shared/WorldDefinitions.luau`: comments only, noting the scale beside D7; the bases stay 45, 80, 40, 60 and 400;
  - suites that assert pay outside the Bellwood (`test_robber_crews`; check `test_party_scaling`, `test_party_strip`, `test_profile_integrity`, `test_quest_rules`, `test_compass_bearing`, `test_hearth_scene`), and a new `tools/test_region_essence.luau`.
- **What the player sees:** foes, guards and robber crews pay more the further the road goes from the Bellwood, and finding a landmark or POI for the first time pays a little Essence, more in harder regions.
- **Acceptance:**
  1. `regionEssence` rounds, pays ×1 for an unknown region and ×1 in the Forest, so every Bellwood number is unchanged and its suites pass untouched.
  2. Kill pay is set at spawn for ordinary and summoned mobs; bosses pay as today. Party shares follow from the spawn value.
  3. A guard's once reward and its cue show the same scaled number.
  4. A place pays once per id through the store's existing once-per-id rule. No place id collides with a tablet, read-find or other discovery id (a test checks every id against the real data), and caches pay nothing new.
  5. No persistent id, flag or schema change (schema 4).
  6. `test_region_essence` covers 1 to 5 on the real modules. Changed assertions in existing suites are pay values only, each listed in Evidence. Protected suites (`test_profile_integrity` and the `test_combat_*`, `test_boss_*` and `test_progression_*` families) get appended cases only; if one pins pay outside the Bellwood, stop and ask the orchestrator.
  7. `verify_all` SUCCESS, run only while `work/vesperhold-claude/heavy.lock` is free.
  8. Studio (the next turn the orchestrator hands over): log Essence at each first kindle and compare with section 2.4 of the doc (its risk 9). Single-client and two-player recorded apart.
- **Boundaries:** rows 1 to 3 and 11 to 14 of the doc belong to other chats (RegionGates, RegionSigils, Objectives, ObjectiveController). No combat rule, timing or contact change. Bosses' pay is not touched.
- **Evidence:**
  - **Studio, queue item 7 (8 Dec 2026, Development v450, one player, build ceeab20b):** new probe `tools/probes/p_02_region_essence.luau`. The same mob carries 45 Essence at Fo01_A (Forest x1) and 68 at Sn01_A (Snowfields x1.5) on the live agents. First finds paid 50 at BrokenBellTower (Forest) and 75 at WatchBeacon (Snowfields), once each, with no pay on a second visit. The discovery sweep runs every 60 server ticks, so the probe waits up to 60 s for a find. Guard rewards scaled in Play through M1-04 (toll captain 920 then 120) and M1-05 (quartermaster 1150).
  - Code: `ProgressionRules` (table, `regionEssence`, `PlaceEssence = 50`); `AIService` scales the ordinary spawn by its entry's region and a mob added later by the region at its position (no summoner link exists; outside every region it pays ×1); `WorldService.grantMinibossReward` pays and cues one scaled amount from the agent's region; `discover` pays landmarks and non-cache POIs once per id and publishes the new balance, and a failed save may retry once the last attempt has failed; `RobberCrews` derives 20 to 40 and the 120 ceiling from the AridBasin scale; `WorldDefinitions` gains one comment.
  - Pay values changed in existing suites: `test_robber_crews` (drops 10/17/20 to 20/34/40, ceiling 60 to 120), `test_grave_robbers` and `test_salt_road_bandits` (kill 60 to 120, once reward 400 to 800), `test_stair_deserters` (kill 60 to 150, once 400 to 1,000). Harness wiring only in `test_damage_share`, `test_guard_knots` and `test_warden_stays_down` (each camp's real region; Bellwood cases stay ×1). `test_profile_integrity`: appended cases only.
  - Tests: region_essence 81/0 (including every place id checked against lore, tablet, egg, wall, corner, crow, bowl, scene, crew, camp, hearth and quest ids), robber_crews 411/0, grave_robbers 1545/0, salt_road_bandits 1665/0, stair_deserters 1718/0, damage_share 72/0, guard_knots 93/0, warden_stays_down 111/0. verify_all SUCCESS on a clean worktree (heavy.lock held 04:06 to 04:21).
  - Codex build; the loop wired the six harnesses and added the publish. Sonnet review PASS.

---

## Owed checks

*The lead's sweep, 4 Dec 2026. Many cards are Verified for one player but still owe checks the loop could not run at the time. These cards gather those checks, so they are done before more is built. The loop takes them in this order once its current card is done. A failure found here goes back to its card as a Rework note for the creator. Apart from O-05, these cards change no game code.*

### O-01 · A fair probe for the grave-robber captain
- **Status:** Verified for one player (4 Dec 2026), Development v296. Still owed: item 4, the hand fight driven by keyboard input.
- **Creator:**
- **Size:** S · **Depends on:** nothing · **Design:** M1-03's round-3 evidence
- **Files:** `tools/probes/m1_03_grave_robbers.luau` only.
- **Why:** this answers M1-03's open question for the lead. The probe's `finish()` is not a fair stand-in for a real deathblow:
  - it breaks posture with `Combat.addPosture`, which raises no `Hit` event, so the captain never engages. Before each finish it reads Patrol with no target, and only a hit moves a guard to Engage (`AIService.luau`, the `onEvent` hit branch);
  - its fixed waits (0.3, 0.1 and 2.5 s) do not wait for the captain to be finishable again. `addPosture` does nothing while a fighter is `StanceBroken`, `DeathblowVictim` or `DeathblowAttacker` (`CombatRules.luau:647`), so a second break that lands during the first finish turns the Heavy into a plain hit. That matches captain 1 standing in Recovery with no KO.
- **Acceptance:**
  1. Before each finish, the probe opens the fight as a player does: at least one real Light strike through `Chars.PushIntent`. The captain's mode before the finish is no longer Patrol or Idle, and the log shows it.
  2. The probe waits, with a timeout, until the captain can take a posture break, breaks it, checks `StanceBroken`, then pushes the Heavy and checks that the knot count dropped.
  3. Captains 1 and 2 each go 2, 1, then KO, paying 60 a kill and 400 once, and the ledger checks pass as before. `PASS` on Development.
  4. A hand fight in Play beats the captain with two finishes and a fall, driven by keyboard input through the Studio MCP. Recorded apart from the probe.
  5. If the fair probe still fails, record the state trace (mode, target, fighter state and knots at each step) and set this card `Blocked` with the cause.
- **Boundaries:** no `src` change on this card. M1-03 stays Blocked until the creator writes on it; the evidence goes on both cards.
- **Evidence:** the probe's finish now opens each fight with a real Light through `Chars.PushIntent` (each logged in Combat mode, hunting the player), waits until the player is Idle and the captain is open (Idle or Recovery, not mid-swing), breaks it, checks `StanceBroken`, and pushes the Heavy only while the player can act; the trace logs mode, hunting, fighter state, knots and the player's state at each step. Run 1 (Development, before the save): captain 1 went 2, 1, KO on two real finishes and paid 460 (60 and the 400 once), the ledger read and set its discovery once; captain 2 failed, `2,2`, because the break landed during the captain's own Startup and the Heavy came as a plain hit (the trace showed it Idle after). The readiness rule was tightened to "open, not mid-swing" and the Heavy waits for an Idle player. Run 2: `PASS`, both captains 2, 1, KO on two finishes each, 60 a kill and no second 400, the ledger Known. Neither run hit the quiet opener. `AIService.GetAgent` carries no Target, so "hunting" is `AI.IsHunting(pid)`. No `src` change.

### O-02 · Shen's reset and victory, played again after the Twins work
- **Status:** Built: Studio owed (4 Dec 2026). The probe needs a real hold of the relic prompt, and Studio MCP keyboard and mouse input did not reach the Play client (neither the title's Begin Journey nor the prompt), so items 2 to 5 wait for a hand at the keys.
- **Creator:**
- **Size:** S · **Depends on:** nothing · **Design:** the Milestone 4 rules
- **Files:** a new probe under `tools/probes/`. Reuse `tools/qa/BossProbe.server.luau` where it fits.
- **Why:** M4-01 and M4-02 changed shared boss code (court gates beside the fog gates, and the rule for a fall under a pending deathblow). So did the boss-health scaling in 758ce4f. The Milestone 4 rules ask for Shen's reset and victory to be played again in Studio, and Shen's barrier is a hard limit.
- **Acceptance:**
  1. `test_shen_integration`, `test_shen_lake`, `test_cutover` and `test_overworld_data` pass on HEAD, with counts in Evidence.
  2. Studio, one player, on Development, with a test profile: take the relic and enter the stilled lake, then wipe. Shen resets in full, and the lake and gate return to their state before the fight, with no bar, hazard or music left behind.
  3. Then win: the victory pays once, the flag saves, and the barrier (`Gate_AshColosseum`) behaves as before.
  4. In the same session, the Twins' court gate stays shut before the win and opens after it.
  5. The real profile is unchanged, compared in full as in M4-04's probe. The probe prints `PASS`.
- **Boundaries:** no `src` change. A failure goes to the lead and the creator at once, as a `Blocked` card with the trace.
- **Evidence:** item 1 on HEAD: `test_shen_lake` 31/0, `test_cutover` 537/0, `test_overworld_data` 5072/0, `test_shen_integration.py` "Shen integration: ok" (it prints no count). The new probe `tools/probes/o_02_shen.luau` (Sonnet builder) runs on an in-memory test profile and compares the real profile in full: setup, court-before (the Twins' gate refused without Shen's flag), relic, fight and wipe (full reset, lake back to its snapshot, one BossReset, nothing paid), win (paid once, flag held, the lake Dormant again, no Ash Colosseum wall), court-after (the Twins' gate opens), restore. Studio, Development, three Plays: setup and court-before PASS each time; the relic stage timed out with no press. Run 1 also showed the restore requiring the lake rules from a wrong path, so the test engine stayed in that Play's memory (the real profile compared unchanged); fixed, with a fallback that always puts the real engine and cue path back. Hazards and music are client-only; the probe checks their server proxies. To finish: click Begin Journey, hold Z at the plinth when Stage reads "relic".

### O-03 · The two-player sweep
- **Status:** Built (11 Dec 2026): both parts ran on two clients. Each card has its Two-player line; M4-05 failed and carries a Rework note.
- **Creator:**
- **Size:** M · **Depends on:** nothing · **Design:** `LOOP.md` section 4
- **Files:** probes under `tools/probes/two_player/`, on the pattern of the two-client boss check (`tools/qa/BossScaleMultiClient.*`, commit bb4ac22).
- **Why:** twelve cards are Verified for one player only.
- **Acceptance:**
  1. Studio two-client sessions on Development (a server and two players) run each owed check:
     - M2-01: two clients form a party, and each sees the other's party state;
     - M2-02: no damage between party members, or between strangers outside the Colosseum; "Walk on" applies to one viewer only; bell-calls are rate-limited;
     - M2-03: a foe scales for two in range, and each player gets their own reward under the 10 percent rule;
     - M2-04: one player lifts the other, once per fight;
     - M2-05: a shared tablet read and quest step, with Essence once per player;
     - M3-01: a wall opened by one player stays shut for the other;
     - M3-03: one player hears a crow pair, and the other's flags do not change;
     - M4-01: two flagged players enter together, and an unflagged one stays out;
     - M4-02: items 1, 3 and 5;
     - M4-05: both players see the entrance and the oath change;
     - M5-01: a player without the Warden's flag, beside one with it, sees no scene;
     - M5-02: a second player sees no bubbles.
  2. Each result goes in its card's Evidence as a "Two-player:" line with the Development version, and its Status drops "still owed".
  3. Test profiles only. Nothing is saved to a real profile.
- **Boundaries:** a failure becomes a Rework note on its card for the creator. It is not fixed here.
- **Evidence:** (4 Dec, expansion loop; in progress)
  - **QaOpening landed (11 Dec 2026, e8676ea9, orchestrator ruling b):** a Studio-only hook so a two-client harness passes the title and the appearance screen through their own handlers. It is gated by `ReplicatedStorage.AsuraQAPassOpening`, set during Play only, and PreSaveAssetCheck reports it as a stray. verify_all SUCCESS (qaov2), with `tools/test_qa_opening.luau` 15/15. **Single-client proof (12:37 to 12:44, origin e8676ea9 synced, 0 differ, attribute unset, nothing saved):** with a newcomer mock profile (bonfire only), the title and then the appearance screen each stayed up 30 s after showing; they were pressed by `user_mouse_input` and the opening reached DONE. With a returning profile (BellTerrace added through `Persistence.Transaction` and `WorldService.Refresh`), the title stayed up 30 s, only Begin Journey was pressed, no appearance screen came, and the opening reached DONE. Next: the two-client M4-05 rerun, which also logs each client's ShopIntent requests and equipped set. Until it passes, M4-05's view checks stay on the creator's two-client playtest.
  - **Part 2 rerun after the title fix (11 Dec 2026 10:54, paired window PW1, heavy and Studio held together, two local clients, Development v580 + origin 63c3c31d synced, nothing saved; `work/expansion/o03/part2c.json`):** 39 passed, 5 failed, 10 owed (the same 10 hand items). The title fix did not work: `PassOpening` calls `ContextActionService:CallFunction` from the client LocalScript, and Roblox refuses it there ("lacking capability RobloxScript"). After 120 s and about 117 presses, AsuraTitleSky, AsuraTitleScene and AsuraTitle were still up on both clients, so the four M4-05 fails (entrance clips, entry framing, oath change, oath framing) are still the harness, not the game. A script cannot press the title for two clients: `tools/qa/OpeningFlow.luau` drives it with `user_mouse_input` on one client. Ways forward are for the orchestrator.
  - **Harness fix (11 Dec 2026):** Part 2 never passed the clients' title, which holds the camera and lighting, so M4-05's four view checks failed for the harness, not the game. `PassOpening` now presses Return through the title and creation menus' own bound actions on both clients, waits out the prologue, and checks the title scene is gone before any section. Untested in Play; the M4-05 rerun is owed.
  - **Ran (11 Dec 2026, Development v580 + sync 9bba388a, two local clients, mock profiles, nothing saved):** part 1 23/23 PASS with 9 owed; part 2 39/43 PASS with 10 owed. The 4 FAILs are all M4-05 (Rework note on that card). Each card has its "Two-player:" line; Statuses keep "still owed" where a hand or real Roblox friends are still needed. Results: `work/expansion/o03/part1.json`, `part2.json`.
  - The harness is written: `tools/probes/two_player/` holds Part 1 (M2-01 to M2-05) and Part 2 (M3-01, M3-03, M4-01, M4-02 items 1, 3 and 5, M4-05, M5-01, M5-02), with a README.
  - It runs the in-memory pattern of `BossScaleMultiClient` (two local clients through `StudioTestService`) and works on Studio mock profiles only. Nothing is saved, everything changed is restored, and no `Probe*` is left behind.
  - Both parts compile. Neither has run yet; the Studio runs are owed.
  - Known gaps:
    - Studio's two test accounts are not Roblox friends, so the friend-gated party join cannot form. Party-dependent checks then report "owed" rather than pass.
    - Real input (prompt holds, skips) and sounds stay owed to a hand.
    - M4-02's completed-fight pay is not run, because it would write both profiles.

### O-04 · Stills, hand presses and the creator's questions
- **Status:** Building (11 Dec 2026): every owed capture is taken but one, the still of Gao's bubble, which needs the Studio-window capture (computer-use) with the creator at the PC. The tap and phone checks wait with mobile (creator, 8 Dec).
- **Creator:**
- **Size:** S · **Depends on:** nothing
- **Files:** stills under `work/stills/` (local); new `expansion/CREATOR_REVIEW.md`.
- **Acceptance:**
  1. Owed captures, each with the Development version:
     - M1-03 and M3-01: the open reading pages (the GUI screenshots owed since the v276 run);
     - M4-05: Zhao's Intro in the entry shot (V1);
     - M5-02: both bubbles, and a live skip by key and by tap;
     - M5-03: each bowl seen from its road, a press of each prompt by hand, and a phone-sized check in the Device Emulator.
  2. `CREATOR_REVIEW.md` lists each still or clip (with the existing `work/m4_03/lightning_spear_twins_court.mp4`), with its card and what to look at.
  3. The same page gathers every open "For the creator" question from Verified cards, grouped by card with a one-line recommendation each, so the creator can answer them in one sitting.
- **Boundaries:** nothing in `work/` is staged.
- **Evidence:** (4 Dec, expansion loop; in progress)
  - **Bowls and the bonfire (11 Dec 2026 10:21, studio lane o03p4, one player, Development v580 + origin ea4f1e27 synced, nothing saved):** each bowl seen from the nearest point of its road, camera pinned at eye height: Ren 38 studs (`m503_ren_from_road.jpg`, post and roof read at the centre), Yun 44 (`m503_yun_from_road.jpg`, a dark post on snow), Deng 39 (`m503_deng_from_road.jpg`); every sight line reaches the bowl's own post. The Deng bowl is the weak read: dark on dark rock, hard to pick out (for M5-03's owner, not a fail of this card). Ren and Yun pressed by hand with a real Z (the prompt's key): each note opens with its line and the find pays 60 (Essence 500, 560, 620; `m503_ren_press.jpg`). With Deng on 10 Dec, all three bowls are pressed by hand. The note is a BillboardGui, so `screen_capture` leaves it out, as it does the hearth bubbles. Gao's head is 86.3 studs from the bonfire's sit point and 88.7 from its spawn (read in Play). His bubble's MaxDistance of 150 equals the scene's Leave distance, so it renders wherever the scene plays and needs no fix. Studio's camera controller rewrites the camera even when it is Scriptable; a still needs the view pinned with BindToRenderStep at Last + 50.
  - **Gao's bubble (11 Dec 2026 09:41, studio lane o03p3, one player, Development v580 + origin 998fa09b synced, nothing saved; `tools/probes/m5_02_hearth.luau` run twice):** Gao's lines show on `MasterSmithGao.Head` in the loggia: 320 by 200 px, AlwaysOnTop, 36 px text, MaxDistance 150. They render from the spot beside Lin, 95 studs away, but hide from the promenade (178 studs, past MaxDistance). This is a reading, not a still: `screen_capture` leaves out BillboardGuis, and the Studio-window capture needs computer-use access, which timed out with no one at the PC. Still owed: the Gao still, and the M5-03 bowls (Ren and Yun pressed by hand, each bowl from its road).
  - Items 2 and 3 done: `expansion/CREATOR_REVIEW.md` lists the questions, decisions and captures. An agy-worker sweep found 52 creator questions across 18 cards; none is open, and each is answered by a D-row, an O-D row or the orchestrator file. The page lists every orchestrator decision for overruling, plus three small points: a creator note on the M4-03 lead, gamepad buttons for the bell wheel and "Walk on", and the P-01 pot.
  - **Studio, studio lane o04 (10 Dec 2026, one player, Development as open, digest 408/6041529/409101720 before and after, mock store, nothing saved):** stills in `work/expansion/o04_stills/`. Studio's `screen_capture` leaves out BillboardGuis, so the pages were taken as window captures; the Interact key now reaches the client.
    - M3-01: the Bellwood tally note reads whole (`m301_wall_note.jpg`); at the room's camera angle its top padding meets the screen edge. The crack set was taken on 10 Dec (M3-01 evidence).
    - M1-03: the dig ledger reads whole (`m103_ledger_page.jpg`). Two overlaps: the flask tutorial line sits over the page's last line, and the live crew's nameplates and bars cross its top.
    - M4-05: the entry shot holds both Twins whole, heads to feet (`m405_entry_1.6.jpg`, clip `m405_entry.mp4`), but Zhao stands about 60 px tall at 1280 wide, so his face does not read: V1's "face readable" is not met (for the Twins' owner). The HUD stays up through the shot. Probe 32/0.
    - M5-02: Lin's bubble reads (`m502_hearth_bubble.jpg`); Space skipped the scene (`[HearthScene] skipped`). Probe 8/0. Gao's bubble and the tap skip were not taken; the tap and phone checks wait with mobile (creator, 8 Dec).
    - M5-03: a real Z press at the Deng bowl opens its note (`m503_deng_prompt_press.jpg`); the Ren bowl on its post (`m503_ren_bowl.jpg`). Still owed: Ren and Yun pressed by hand, and each bowl from its road. `tools/probes/m5_03_bowls.luau` predates the paid first touch (ReadPaidFind, 60 Essence), so it reports 28/13, every failure that one cause.
  - **Follow-ups (orchestrator, 10 Dec):** an open reading page now gives the screen to the page through the HUD's one rule (`HudVisibility` input Reading, set by `LedgerPanel`): enemy plates, the target bar, guidance and prompts hide, vitals, the boss bar and notices stay, and the tutorial holds a due hint until the page closes. `tools/probes/m5_03_bowls.luau` now drives the paid first touch (ReadPaidFind, +60 once) and refuses unless Studio's mock store. The `screen_capture` limit is in the shared harness notes. Sonnet review PASS (three nits taken); `verify_all` SUCCESS on 6abc1261 plus the six files. Studio 10 Dec (v558 run): the paid bowls probe 53/0; the open ledger shows no hint, bars or target plate. Roblox's own name tags still crossed its top: `CoreGuiPolicy` hid enemy names only at track time, and under streaming the Humanoid arrives later (65 of 65 enemies showed names). It now also quiets a Humanoid added to the model later; in Play 0 of 65, ledger still `work/expansion/o04_stills/m103_ledger_page_fixed.jpg`; `verify_all` SUCCESS on eee65570 plus the fix. The fix is not yet in a saved place.
  - Item 1 owed: the clip `work/m4_03/lightning_spear_twins_court.mp4` is ready. The GUI pages (M1-03, M4-05 bars) and the key and tap presses (M5-02, M5-03) need a hand, because MCP input does not reach the Play client. The M3-01 crack set and the M5-03 road views can be taken from an Edit-mode camera on the next Studio turn.

### O-05 · A nested profile write refuses at once again
- **Status:** Verified for one player (offline card; no Studio part)
- **Creator:**
- **Size:** S · **Depends on:** nothing · **Design:** the lead's audit of 1d3148f, 4 Dec
- **Files:** `src/server/ProfileStore.luau` (`Store.Transaction` only), `tools/test_transaction_semantics.luau` (section 3).
- **Why:** 1d3148f, titled M2-03, also carried the M2-05 save fixes. One of them makes `Store.Transaction` wait up to 10 s for a busy profile instead of refusing. That is right for a second thread, but a call made from inside another write's own mutate callback now waits on itself for 10 s, yielding inside the write, before it fails. The test that proved a nested call is refused at once was removed in the same commit and not replaced.
- **Acceptance:**
  1. Test first. Restore a section 3 check: a `Transaction` on the same profile from inside a mutate callback returns `false` with the exact busy text at once, never calls `wait`, and never reaches the DataStore; the outer write applies once. It fails on HEAD.
  2. Keep the new checks: a second thread waits for the first write and both apply in order; the 10 s deadline still refuses.
  3. Fix: `Transaction` remembers which thread holds the profile, refuses its own nested call at once, and waits only for another thread.
  4. Search `src/` for any write made from inside a mutate callback, and list what you find in Evidence. None should rely on the wait.
  5. `test_profile_integrity`, `test_persistence_migration` and every `test_progression_*` pass unchanged. A Sonnet review passes. `verify_all` SUCCESS.
- **Boundaries:** schema 4, DataStore names and saved fields unchanged. No other `ProfileStore` change. Persistence is a hard limit: a doubt goes to the lead before commit.
- **Evidence:** (4 Dec, expansion loop)
  - Test first: the restored section 3 block failed on HEAD (the nested call waited 10 s, then failed). It now passes, with a fifth check that a later write applies after the refusal, so the profile is never left wedged.
  - Fix: `Store.Transaction` keeps a weak table, per engine, of which thread holds each profile. A nested call from that same thread returns `false, "Profile is busy"` at once. Another thread still waits up to 10 s. The write runs under `pcall`, so the holder and the busy mark clear on every exit, an error included. Nothing else in `ProfileStore` changed. Schema, DataStore names and saved fields are unchanged.
  - Search of `src/` for writes made inside a mutate callback: none. `ShopService:127`, `ProfileStore:1004` and `LootService:100` each call `Transaction` from plain server code, so none relies on the wait.
  - Suites: `test_transaction_semantics` 58/0. `test_profile_integrity`, `test_persistence_migration` and every `test_progression_*` pass unchanged.
  - `verify_all` rc=1, but its only failures are two other cards' test-first cases, which are not in this commit: R-01 in `test_boss_presentation` and C-01 in `test_damage_share`. Every other suite passed.
  - A Sonnet review passed.

### O-06 · Evidence the audit could not reproduce
- **Status:** Building
- **Creator:**
- **Size:** S · **Depends on:** O-01 to O-04 · **Design:** the lead's audit of every Verified card, 4 Dec
- **Files:** probes under `tools/probes/`; `CREATOR_REVIEW.md`; Evidence lines on the named cards.
- **Why:** each named commit exists, the guard suites are untouched and pass, and schema 4 holds. But some Verified cards rest on evidence that cannot be run again from the repo, or on a probe that did not print `PASS`.
- **Acceptance:**
  1. P-01, M1-09 and M1-10: commit the Studio probe each used (or write one) and run it on Development until it prints `PASS`. P-01's probe also refuses a spectator's wager and leaves Essence unchanged (its item 7).
  2. M3-01: rerun its probe. Its last run passed 18 checks and failed the server-side text fit, and its acceptance asks for `PASS`. Replace the blurred crack stills.
  3. M4-05: cover item 4 (Zhao's face and grip, the Ox's outline, turns, death holds) or list it as owed. Explain why the Twins moved 98.9 studs in the 2.4 s shot while the server held them, and why the watcher never saw Zhao's `Intro` clip.
  4. M2-03: bring its Evidence up to date with 758ce4f (x1.2 and x1.4, combat `PACKET_VERSION` 6).
  5. M4-04: record what `test_boss_rewards` prints today (95 checks) beside the 255 claimed, and say why they differ.
  6. In `CREATOR_REVIEW.md`, add one question each for:
     - 4e73cb6, which changed two tests outside M4-01's files: the terrain checksum constant in `test_vesperhold_massing`, and `test_weather_composition`'s Shen-lake light count, narrowed to Shen's arena. LOOP section 5 needs the creator's yes for both.
     - the six commits that edited `Bootstrap.server` with no OK from the UI session recorded: 1d3148f, ff4b32d, a1b07e7, d9a3611, 8966672 and c59fb4d. The lead has asked the UI session to look at them; record its answer.
- **Boundaries:** no `src` change. A probe that fails becomes a Rework note on its card for the creator.
- **Evidence:** (4 Dec, expansion loop; in progress)
  - Item 2 run (queue item 27 (8 Dec 2026, build 9bb0248d)): M3-01's client fit check passes after the entry 38 MaxDistance fix; its swing steps ran late under load (see M3-01).
  - Items 2 and 3 run (queue item 26 (8 Dec 2026, one player, build 3c9ca40d, digest 1269339230 before and after; under load)): M4-05's question is answered (see M4-05). M3-01's client fit check failed because the note never showed on the client (see M3-01); the M3-01 owner rules on that. The crack stills are still owed.
  - Items 2 and 3, probes ready (8 Dec, Sonnet subagents; Studio owed): `tools/probes/m3_01_walls_textfit.luau` is a client probe that measures `PlayerGui.HiddenWallNote` (Card, Title, Lines: TextFits or TextBounds inside AbsoluteSize). Inject it before `m3_01_walls.luau`, because the server probe closes the note about 0.2 s after reading. `m4_05_entrance.luau` gains a per-frame trace of the bosses through the shot, plus 1 s (rows over 0.05 studs, a summary of the biggest step with state, anchored, velocity and attack flag). Its client Intro watcher now attaches whether or not AsuraEncounter is already set, and also hooks Animator.AnimationPlayed.
  - Item 1 done (queue item 25 (8 Dec 2026, Development as v486, one player, build edc49d66, digest 852804250 before and after; under load)): the P-01, M1-09 and M1-10 probes each printed PASS; Evidence is on each card. Items 2 (M3-01's rerun and stills) and 3 (M4-05 item 4) are still owed.
  - Item 4 done: M2-03's Evidence gains a dated update for 758ce4f (`HP_SCALE` 16, `PACKET_VERSION` 6, every boss at x1.2 and x1.4). `test_party_scaling` reruns 134/0.
  - Item 5 done: the 255 is real. The top-level block prints 160 and the M4-04 block 95, and the runner shows only the last line. Recorded on M4-04.
  - Item 6 settled: the creator said "Yes" to 4e73cb6 (D14). The UI session gave its OK for the six `Bootstrap.server` edits (1d3148f, ff4b32d, a1b07e7, d9a3611, 8966672, c59fb4d) on 4 Dec. Neither needs a `CREATOR_REVIEW.md` question now.
  - Later (UI session's notes on ff4b32d, not blocking): `Bootstrap.server` line 422 is semicolon-chained; and five `WaitForChild(name, 10)` calls in turn could add 50 s to server start, where `FindFirstChild` would fail fast. Any `Bootstrap` edit still needs the UI session's OK.
  - Items 1 to 3 owed: the P-01, M1-09 and M1-10 probes are written (`tools/probes/p_01_wagers_closed`, `m1_09_vow_beads`, `m1_10_finisher_credit`; all compile) and await a Studio run. P-01 needs a client paste at Stage "wager". M1-09's ranked check mirrors the projection on a copy; M3-01 needs a client probe for its text fit; M4-05 item 4 needs a per-frame trace (98.9 studs: likely in-flight attack motion or Humanoid momentum, which the hold does not stop) and the Intro watcher fix (it attaches only if `AsuraEncounter` is already set).


### Orchestrator rework queue

*From the O-D rows (4 Dec), in priority order. The loop takes them after O-06, before M5-05 and M5-06. Each lands as its own commit under its own title, with a test that fails first and a Sonnet review. Protected suites gain appended cases only. EX-32 is drafted at the next day's refill (today's three drafted cards are used).*

- **R-01 · Twins strike reads (O-D13, M4-03).** Raise the Twins' light lead from 0.16 s to 0.25 s, as Shen's; give Lightning Spear a ground lane in the same telegraph language as the other strikes; cap each charge at its listed distance. Acceptance: the reads suite proves all three; the M4 probes still pass; no flashing. **Status:** Built: Studio owed (the M4 probes). **Evidence (4 Dec):**
  - Test first: 17 appended cases in `test_boss_presentation` failed on HEAD. They now pass, 358/0.
  - `LightLead` gains GeneralZhao and IronBull at 0.25 s, Shen's lead. They are keyed as AIService reads `AsuraLookKey`.
  - Lightning Spear draws the charge's lane, matching the server's segment and its 5-stud reach. Its later pulses carry the lane's origin and aim, for Twins moves only, so other bosses' pulses are unchanged.
  - A ShieldCharge (Thunder Quickstep 35, Iron Charge 50) caps its aim at its listed distance, so the lane, the strike and the body all stop there. `Bodies.chargeStop` caps the body's travel on both the close-in and flank paths, and a near target is still closed on.
  - No transparency tween was added; every tween lasts at least 1/3 s.
  - Suites pass: `test_twins_orders` 79, `test_twins_court` 119, `test_twins_entrance` 174, `test_twins_monastery` 46, `test_iron_bull` 74, `test_boss_hazard_cancel` 53, `test_boss_allowed` 24, `test_boss_encounters` 361, `test_photosensitivity` 259, `test_combat_presentation` 225.
  - A Sonnet review passed, with no finding at medium or above. Its one low note: a capped body ends about one body-stop short of the lane's end, the same gap as before.
  - Owed: the M4 Studio probes.
- **R-02 · The shared finish shot (O-D12, M4-02).** When both Twins fall together, one finish camera covers both. Acceptance: tests for the together and apart orders; the camera hands back cleanly; nothing flashes. **Status:** Built: Studio owed (a look in Studio and the two-player check). **Evidence (4 Dec):**
  - The finish shot is the `BossFinish` cue. In a true together fall it was never sent, so there was no finish shot at all. `BossDuo` now sends it once no oath was sworn, naming the partner (`with`, and the `AsuraFinishPair` attribute). `BossCinematics` frames both bodies with the existing pair framing. Apart falls are unchanged.
  - Review fixes:
    - At most one `BossFinish` goes out per fight (`Duo.claimFinish`, a one-line guard at `AIService:1716`). A retry after a wipe claims it again.
    - `Cinematics.begin` and `CameraController.BossShot` take an optional partner, so the pair shot can start at once.
    - A partner learned late from the attribute eases in over 0.4 s with no snap.
  - Owed (UI session): `InterfaceController` should pass `tonumber(data.with)` to `BossShot`.
  - Test first: 15 cases (9 in orders, 6 in entrance) failed before the fix, and 9 more before the review fixes. All pass now: `test_twins_orders` 100/0, `test_twins_entrance` 221/0.
  - Other suites pass: `test_photosensitivity` 259, `test_boss_presentation` 358, `test_boss_encounters` 361, `test_camera_frame` 31, `test_twins_court` 119 and `test_boss_runtime.py`.
  - The Sonnet review's third note stands as intended: two Twins dying by plain damage in the same step now get the shared finish shot.
- **R-03 · The Twins' clue on the shrine route (O-D9, M4-01).** Move the clue onto the Bamboo Shrine route. Acceptance: the clue stands on the route on written ground; a test pins its place; the old spot is empty. **Status:** Built: Studio owed (the court probe's clue ground check). **Evidence (4 Dec, codex-worker build):**
  - The clue (two standards and the fallen wheel stone) moves from (-1790, -2766) to (-2050, -3210), the vertex where the Bamboo Shrine route turns north along the court's west wall. Each piece sits on its own terrain sample (largest footing gap 0.87); no pad was added, and the Vesperhold checksum is unchanged.
  - `test_twins_court`: the route-grade and Bellwood checks were rewritten for the new spot (the walk from the clue to the gate stays under grade 0.35, steepest 0.075; the clue itself is 1000+ from the Bellwood TerrainBox), and an R-03 section pins the clue to the route, its footing, its clearance from the outer walls and an empty old spot. 141 to 147, 0 failed. Terrain 172, biome dressing 21197, easter eggs 4147, campaign regions 421.
  - `tools/probes/m4_01_court.luau` now checks the clue's ground against the written surface, not the court floor.
  - A Sonnet review found nothing blocking. Notes: a player cutting the corner meets the standards (they stand 8 to 12 studs west of the route's legs, as a signpost at a bend); the test pins the clue to a hand-copied route; the Way pad north of the forecourt now leads from nothing and is a candidate for a later clean-up card; the clue's Y 178 is a literal; biome scatter could touch the standards (unproven).
- **R-04 · A victor may help a friend in the court (O-D11, M4-01).** A flagged victor re-enters the court only while helping a friend's fight; the Twins stay down for the victor alone (D11). Acceptance: tests for victor alone (kept out, no Twins), victor with an unflagged friend (both in), and no second reward; a two-player check is owed. **Status:** Built: Studio owed (the two-player check). **Evidence (4 Dec):**
  - `WorldService`, court gates only. A victor counts as helping when the roster that seals the fight holds at least one non-victor who has Shen's flag, is alive, is out of any duel or other fight, and stands in the forecourt or the fight box.
  - It works whichever of them presses the gate, and when both walk in together. A lone victor's press still answers `BossFelled`; the protected pin in `test_boss_encounters` is byte-identical. A lone victor who gets inside is put back at the gate.
  - Shen's fog gate is unchanged. A victor cannot join a fight already under way (`ArenaOccupied`).
  - Test first: section 7b of `test_twins_court`, six cases failed before the change. All pass now, 136/0. One case runs the real store: the victor's Essence does not move on the repeat win, and the friend earns the first clear.
  - Other suites pass: orders 100, entrance 221, `test_boss_rewards` 101, `test_boss_encounters` 361, `test_damage_share` 72, `test_warden_stays_down` 107, and `test_boss_runtime.py`.
  - A Sonnet review passed, with three low notes:
    - If the friend leaves mid-fight, the victor fights on alone and is paid nothing.
    - `helpFriend` skips the entry condition for the victor, which a victor already meets.
    - For the creator: the 10% share counts the victor's damage, so a strong helper can leave the friend owed (C-01) and paid at their next credited clear. Excluding a victor's damage from the total would be a design change.
- **R-05 · The codex reveals the pair after an earned clear (O-D15, M4-05).** Acceptance: the codex entry stays hidden until the clear is earned, and old profiles that hold the clear see it. Schema 4. **Status:** Verified for one player (offline). **Evidence (4 Dec):**
  - An earned clear is `world.bosses.TwinSentinels` with no `world.unpaidBosses` mark (C-01, 7b35c61). `DialogueActions`' view payload now carries `unpaidBosses`. `CodexView.summary` hides the pair, its name and its rested count while a mark stands, and leaves every other sovereign as it was.
  - Test first: a new block 6b in `test_twins_entrance` runs the real store through an uncredited, then a credited, Twins defeat. Five cases failed on the HEAD sources (185/5); all pass now (190/0). The no-clear, earned, old-profile (no field) and other-sovereign cases pass too.
  - Suites that load `CodexView` or `DialogueActions` all pass: `test_arsenal_codex` 182, `test_hearth_scene` 372, `test_live_world_mechanics` 1105, `test_witness` 63 and eight more. Schema 4.
  - Note: as D15 says, an uncredited defeat still moves progression, so the ending still counts the owed clear. Only the codex reveal waits.
  - A Sonnet review passed. Two low notes, left as they are under D15: Lin's "N/6 souls at rest" line (`DialogueView`, the UI session's) and the codex's crossing stage still count an owed Twins clear, as progression does.

### Creator-answer cards

*From D15 to D18 (4 Dec; spec in `ORCHESTRATOR-DECISIONS-2026-12-04.md`, 63f84b7). These come from the creator's answers, so the day's drafting cap does not apply. The loop takes them after the rework queue, smallest first; codex-workers may write their tests in parallel on disjoint files.*

- **C-02 · Old Ash Pagoda profiles earn the Twins' clear (D16).** Files: the comment at `BossArmaments.luau:13`; an appended `test_boss_rewards` check. Acceptance: a profile holding only AshPagodaGeneral is owed the Twins' first clear and Iron Oath stays closed; no other change. **Status:** Verified for one player (offline). **Evidence (4 Dec):** the comment now says remembrance tokens are re-keyed and defeat records are not. An appended 6j block in `test_boss_rewards` (profile 851, `world.bosses` holding only AshPagodaGeneral) checks five things. Iron Oath is closed before the Twins. The Twins' first clear is recorded and pays the first-defeat Essence and materials once. Iron Oath then opens, and a repeat record pays nothing. The M4-04 block passes 101/0. No game code changed.
- **C-01 · A carried first defeat pays once later (D15).** Files: `ProfileStore.luau` (`RecordBossDefeat`, after O-05 lands), `ProfileSchema` (the additive field), `test_damage_share`. Acceptance: uncredited, then uncredited, then credited pays the first-defeat Essence and materials once, then nothing more; a profile without the field loads; `unpaidBosses` counts against `MAX_WORLD_ENTRIES`; schema 4; protected suites unchanged. The BossHud banner is the UI session's. **Status:** Verified for one player (offline; the banner wiring is a follow-up). **Evidence (4 Dec):**
  - Test first: six C-01 cases in `test_damage_share` failed on HEAD (63/6). They now pass, 69/0.
  - `ProfileStore` only: `DefaultSouls` adds `world.unpaidBosses = {}`. `MigrateSouls` keeps a valid set and seeds `{}` when it is missing. `ValidateSouls` checks it with `validFlagSet`, which allows at most 512 entries.
  - `RecordBossDefeat` keeps its signature and one Transaction. An uncredited first defeat sets the boss flag and one owed mark, and pays nothing. A credited victory pays the first-defeat Essence and materials through one `pay()`, when it is a first defeat or clears a mark.
  - It now also returns `paid = { essence, materials, owed }` for the banner. `ProfileSchema` is unchanged, and the schema stays 4.
  - Suites: `test_profile_integrity`, `test_persistence_migration` 61, `test_transaction_semantics` 58, `test_boss_rewards` (160 + 101), and `test_progression_and_lore` 186 all pass.
  - Sonnet review: the pay-once paths, the old behaviour, validation and the byte budget are all sound. Its one medium finding: an older server saving the profile mid-update drops the mark, so that defeat is never paid. This is the same accepted limitation as `discoveries`. It needs a player to land on an older server after earning the mark, so it is accepted and recorded here.
  - Banner data, agreed with the UI session: the record runs in the save queue after the `BossDefeated` cue. So once the write lands, `WorldService` sends that player alone a `BossPaid` cue through the new `CharacterService.CueTo`: `{ boss, paid = { essence, materials = "1 Crimson Fire Gem, 8 Spirit Iron Ore", owed } }`. A victory that paid nothing, or a refused write, sends none.
  - Three appended cases prove the cue: an earner gets it, an owed payment says so, and an unpaid victory sends none. `test_damage_share` passes 72/0 and `test_boss_rewards` 101/0.
  - `verify_all` (second run): its only failures were those two suites, fixed and rerun green. A full run follows once the open workers land.
- **C-03 · The Twins' court on its own light budget (D17).** Files: `ArenaLightPlan`, the Twins' arena data, `test_combat_presentation.luau:84`, `test_twins_court`. Acceptance: 16 fills at range 60 only for an arena that declares `FillSpacing`; every other arena 9 or fewer; a spacing above 70 fails; the pad and west embankment re-checked; frame time on Studio's low-end phone emulation, with a 12-light fallback. Lead's conditions (4 Dec): the 0.85 reach and every other threshold in `test_weather_composition` and `test_combat_presentation` stay; other arenas keep spacing 80 and their counts; the protected test changes only to read `FillSpacing`, citing D17 with before and after counts; Shen's lake light check runs unchanged; a Sonnet review before the commit. **Status:** Built: Studio owed (the low-end phone frame time). **Evidence (4 Dec):**
  - `ArenaLightPlan.fills` reads an optional `Arena.FillSpacing` (default 80). The court is AR02's 240 x 280 with `FillSpacing = 70`: 16 lanterns of range 60, worst reach 0.81. It grew south (centre Z -3100 to -3140), so the gate face, forecourt, way and clue did not move. The grounds, the arena pad (HX 136, HZ 156) and `ReservedArenas.TwinSentinels` grew with it. The spawns stay at Z -3120.
  - `test_combat_presentation` (protected, D17): the guard now reads `FillSpacing` through `withinFillBudget`. It allows 16 only where an arena declares a spacing of 70 or less; every other arena keeps 9 and range 60. Section 2b adds cases: a declared 220 arena gets 16, all lit; the same arena undeclared keeps 9 and leaves dark floor; a declared 75 fails; 16 undeclared fails; an arena may declare only where the default grid leaves dark floor, which Baize's 220 court will meet. Before 225/0, after 237/0.
  - `test_twins_court`: five C-03 cases. Before 136/0, after 141/0. The survey, the level terrace, the outer-wall inset and the west embankment's fill (75 or less) all pass on the larger box.
  - Shen's lake check is unchanged: `test_weather_composition` 541/0. Terrain 172/0, boss presentation 358/0, campaign regions 421/0, biome dressing 21197/0, encounters 361.
  - `test_vesperhold_massing`'s terrain checksum is re-baselined with its owner's OK (the landmark loop): -7470.8, changes only within x -2175..-1625, z -3425..-2850.
  - `tools/probes/m4_01_court.luau`: the walk from the Bamboo Shrine is re-routed round the larger walls (route search `work/m4_01/route3.luau`, 1,258 studs).
  - A Sonnet review found nothing blocking. Its notes: the probe's old route (fixed); an old court centre in `test_boss_presentation`'s geometry cases (still inside the court, protected, left alone); the survey figures in the Overworld comment describe the old 180 box.
  - Owed in Studio: frame time on the low-end phone emulation. The 12-light fallback needs a new layout: a 3 x 4 grid at the default spacing reaches 0.92, over 0.85.
- **S-01 · Three sounds (D18).** The M3-01 draught, the M3-03 caw and the M4-05 thunder from ElevenLabs sound effects: `account_get_usage` first, current overage 0, an estimate that fits the included characters, `generations_count` 1, the counter logged in `audio.md`. Each sound gets an agy-worker audit (loudness, clipping, loop seams, dark-fantasy fit) before it is uploaded and wired in place of the Wind sound and placeholders. Credits recorded. **Status:** Building (the three sounds are made and audited; upload and wiring wait on a Studio turn). **Evidence (4 Dec):**
  - ElevenLabs `eleven_text_to_sound_v3`, one generation each plus one allowed retry of the draught: the counter went 10,965 to 11,027 of 40,000 (62), overage $0 before and after. Credits in `assets/CREDITS.md`; every take, measurement and audit is in `audio.md`, section S-01.
  - Caw `s01_crow_caw_trim.mp3` (0.52 s, -18.4 LUFS) and thunder `s01_thunder.mp3` (5.0 s, -18.4 LUFS, peak -3.9): agy audits PASS.
  - Draught: the generated bed was low room rumble and the retry a 1.7 kHz whine, so the orchestrator chose a procedural air layer over a third generation. `s01_draught_loop_v4_xf.ogg` (3.2 s gapless loop, -28.1 LUFS, mono air share 15.4%, the bed's rings notched, hiss following the bed): agy audit PASS on all five checks after v1 and v3 failed on character.
  - Wiring (new keys, since the current ids are shared): draught at `HiddenWalls.luau:148` (now `Wind`), caw at `WitnessBirds.luau:69` (now `VesperRaven`, also the ridge ambience; `test_witness_birds.luau:773` pins it), thunder as a new layer of `TwinsPresentationData` `Sfx.Lightning.Impact`.
  - Owed: an ear check on the draught and the caw (no one has listened), the uploads, the wiring with tests, and a Play check.

---

## Milestone 1: foes worth meeting on the roads

First the system, then the grave robbers and bandits the creator asked for, then the quest and the art around them.

### M1-01 · Guard roster and the two-knot rule
- **Status:** Verified (3 Dec 2026), commit 623f20f, Development v222.
- **Creator:** Rework approved, 3 Dec: fix the co-op opener here, and move the burn-KO credit to its own card (M1-10).
- **Size:** M · **Depends on:** nothing · **Design:** EX-01, EX-02, EX-03
- **Files:**
  - new `src/shared/GuardRoster.luau`;
  - foe posture-break handling in `src/server/Services/AIService.luau`;
  - new tests `tools/test_guard_roster.luau` and `tools/test_guard_knots.luau`.
- **What the player sees:** A guard does not fall to one posture break. It has two knots: the first break takes one, the second finishes it. Reach a guard unseen and your first strike takes a knot.
- **Lore hook:** each guard keeps two vows, and you break them one at a time.
- **Acceptance:**
  1. `GuardRoster` lists every guard in `DESIGN.md` section 2.3, each with an id, region, archetype, lesson, reward flag and one lore line. Rows not yet built are marked `Planned`.
  2. `test_guard_roster`:
     - ids and reward flags are unique, valid identifiers;
     - every region and archetype is a known one;
     - no two guards in one region share a lesson;
     - the reward flags, with the existing ones, stay under the 512 cap.
  3. `test_guard_knots`: a foe with `Knots = 2` survives its first posture break with `KnotsLeft = 1` and dies on the second. A foe without `Knots` dies on one break, as today.
  4. `test_guard_knots`: the quiet opener takes one knot only if the foe has not seen the player, and only once per fight.
  5. The server sets `KnotsLeft` as an attribute on the foe's model. The client sends nothing about knots.
  6. No existing row in `WorldDefinitions.Mobs` changes. `test_combat_*`, `test_miniboss_reward` and `test_perilous_guard` show no diff and pass.
  7. Play probe: a test foe with two knots, broken twice by the probe, reports `KnotsLeft` 2, 1, 0 and dies. The probe prints `PASS`.
- **Boundaries:**
  - Do not draw the knots: message the UI session with the attribute name and note it in Evidence.
  - No change to Shen, the Warden or any existing foe.
- **Evidence:**
  - Rework (3 Dec): every sighting now spends the quiet opener (`GuardRoster.sighted`), so in co-op a target that clears gives no one a fresh opener. `test_guard_knots` 61/0, `test_guard_roster` 207/0, `verify_all` SUCCESS, and the guard suites have no diff.
  - Review (fresh, after the rework): PASS. Not blocking: with one knot left, ordinary damage can kill the guard, which is the one-knot rule for every other foe.
  - The burn-KO credit race predates this card and moved to M1-10.
  - Play probe on the parked code, before the co-op fix: a two-knot Sparring Phantom took the first finish and stood at 140/140 with `KnotsLeft` 1. The second finish set `KnotsLeft` to 0 and killed it. No console error beyond the baseline.
  - The opener is not shown in Play: the Phantom sees all round, so it engages before a strike lands.
  - Play probe of the reworked code (3 Dec, after the UI session freed Studio): a two-knot Sparring Phantom went `KnotsLeft` 2, then 1 standing at 140/140, then 0 and KO, with `Deathblow:84.0`. `tools/probes/m1_01_guard_knots.luau` logged PASS. The temporary `Knots = 2` line was removed and `WorldDefinitions` checked by hash. Saved to Development v222.
  - The acceptance-3 wording "dies on one break, as today" is inexact: a finish deals 60% of max HP, so an unhurt knotless foe survives one. The test checks that today's rule is unchanged.
  - The UI session has the `KnotsLeft` attribute name for the knot pips.

### M1-02 · The three-answer threat code
- **Status:** Verified (3 Dec 2026), rework commit fdfea71, Development v237.
- **Creator:** Rework, 3 Dec ("Yes, rework it"): bring the code back from `expansion/m1-02-parked` and drive every mark fade with ThreatCode's fixed-length eased ramp, so a mark that settles below full strength still fades over at least 0.35 s, on small screens and with several marks showing.
- **Size:** M · **Depends on:** M1-01 · **Design:** EX-33, EX-05
- **Files:**
  - attack data for new guards;
  - new client controller `src/client/Controllers/ThreatMarks.luau`;
  - `tools/test_photosensitivity.luau` (add checks, remove none);
  - new `tools/test_threat_code.luau`.
- **What the player sees:** Before a dangerous attack, a mark rises over the foe:
  - a bell-gold closed ring: deflect it;
  - a salt-white broken ring: dodge it;
  - an ash-grey ring with a bar through it: get clear.

  Each mark has its own tone, and each fades in and out slowly.
- **Lore hook:** bells did three things for the order: call, warn and mourn.
- **Acceptance:**
  1. Every perilous attack of every new guard sets `Answer` to `Deflect`, `Dodge` or `Clear`. The Warden's Hollow Toll gets `Answer = "Clear"` as a data addition; its timing and damage do not change.
  2. Each answer has its own shape and its own sound. Sounds come from the project, or from new ElevenLabs sounds inside the included credits.
  3. The server replicates the answer as an attribute when the windup starts. The client only draws it.
  4. Fades take at least 0.35 s, and the mark's luminance change stays inside the `EffectsPreference` cap. `test_photosensitivity` gains a check for the marks and passes.
  5. With sound muted, the shapes alone tell the three answers apart.
  6. Play probe: a test foe performs one attack of each answer, and the probe reads the attribute and finds the mark. `PASS`.
- **Boundaries:**
  - No edits to `EnemyBars`, `EnemyPlate`, `BossHud` or any other HUD file.
  - Nothing flashes.
- **Evidence:**
  - **Range fix (8 Dec 2026, heavy.lock entry 38b, verify_all SUCCESS on 09b2e4c0 plus the fix; from agy's label-range audit):** the marks' BillboardGui MaxDistance was RANGE (70), but the engine measures it from the camera, about 16.2 studs behind the player, so marks vanished between about 54 and 70 studs while the player-distance gate still admitted them. The billboard now draws to DRAW_RANGE 90 (70 plus the boom plus a margin), and RANGE 70 still gates both checks. `test_threat_code` gains a check that fails on the old value (53/1 before, 54/0 after); `test_photosensitivity` 259/0 and `test_sfx_cues` 100/0 unchanged.
  - Built through workers. With the card in the tree, `verify_all` passed (`test_threat_code` 47/0, `test_photosensitivity` 240/0, no line removed). `test_combat_*`, `test_perilous_guard` and `test_shen_*` had no diff.
  - Design: attribute `ThreatAnswer` in a new `Shared.ThreatCode`. Answers: Hollow Toll Clear (timing and damage unchanged), Sundering Qi Palm and Crescent Moon Cyclone Deflect, and guards by archetype (VowKeeper, CaptainAndCrew and Pair Deflect; Brute, Hunter and Beast Dodge). Tones from the project: `Bell`, `ShenJadeChime`, `BasinGong`.
  - Round 1: the marks were about 2% opaque, because the full-screen flash cap was applied to a small mark. Fixed with 56 px marks and an area-weighted cap, since WCAG's flash thresholds depend on screen area.
  - Round 2: the cap stepped when a second mark appeared, Dodge was unreachable, and the probe passed on a cancelled attack. All fixed. The leash case was found truthful: a queued attack still fires after the leash.
  - Round 3, still blocking: fades are speed-limited, so a mark that settles below full strength (small screens with several marks) fades in under 0.35 s. The fix is small: drive each mark and the cap with the fixed-length eased ramp `ThreatCode.stepRamp` already has, and test a partial ramp.
  - Not run: the Play probe (`tools/probes/m1_02_threat_marks.luau`, parked).
  - Rework (creator, 3 Dec), round 4 PASS. Code restored from `expansion/m1-02-parked`; it applied cleanly over M2-01. Marks and the shared cap now move only on `ThreatCode.easeTo`. Each ramp lasts `max(0.35, 0.35 * pi/2 * change)` seconds, so even a small change takes 0.35 s, and the eased peak never beats the linear 0.35 s rate. A new goal restarts the ramp from the value on screen. The cap jumps only while no mark shows, so the first mark never waits. A retiring mark goes when its ramp to 0 ends. The old `approach` and `stepRamp` are gone.
  - Tests: `test_threat_code` 53/0 adds ramp timing and per-frame step checks for full, sub-full (0.3, 0.807 to 0.538) and tiny changes. `test_photosensitivity` 240/0 retimes its mark checks to the ramp length; no check was removed. `verify_all` SUCCESS.
  - The reviewer ran a 200k-frame model with answer swaps, despawns, resizes, ReducedFlashes toggles and dt spikes: no step above dt/0.35, no motion under 0.35 s.
  - The round-3 `anchorMark` note is fixed: a GUI whose foe model was destroyed is skipped, not reparented.
  - Not blocking, left for later: dragging the window resizes the cap target every frame, so the marks lag over the budget during a drag (nothing flashes). A foe on the 70-stud range edge can rebuild its pending mark and replay its tone. A retiring mark is not rebound when its foe streams back in. The `FadeIn`/`FadeOut` constants are not read by the controller.
  - The four `Bootstrap.client` lines were committed with the UI session's OK.
  - Studio (3 Dec): the eight scripts were hash-checked against the start commit and patched to HEAD fdfea71. Play probe PASS: the Warden's model carried `ThreatAnswer` in the windup for Deflect (Crescent Moon Cyclone), Dodge (the Brute row's default) and Clear (the Hollow Toll), each resolved with a warning window of at least 0.6 s, and the client saw the matching shape at about 0.66 opacity. Console matched the baseline. Saved to Development v237.
  - The probe's first runs failed Clear for a probe reason: the terrace-court walls round the Warden's spawn block its sight on most bearings, so it never noticed the test player 10 studs ahead. The probe now picks a clear bearing and, for Clear, keeps the player within the Warden's 6-stud close range until it engages. The landmark session was told about the walls.

### M1-03 · The grave-robber camp at the Canyon Tomb
- **Status:** Verified for one player (4 Dec 2026), Development v296, unblocked by O-D1. Its own probe, made fair by O-01, passed: both captains 2, 1, KO on real finishes, 60 a kill and 400 once (commit 299a6b6). Still owed: a screenshot of the open page (O-04), the hand fight (O-01 item 4) and the two-player check. M1-04 to M1-08 and M2-06 no longer wait on it.
- **Creator:**
- **Size:** L · **Depends on:** M1-01, M1-02 · **Design:** `DESIGN.md` 2.4, EX-02 · **Template:** T4 (Captain and crew)
- **Files:**
  - new rows in `WorldDefinitions.luau` and a placement in `Overworld.luau`;
  - camp dressing and a ledger prop;
  - new `tools/test_grave_robbers.luau`.
- **What the player sees:** A dig camp beside the Canyon Tomb's forecourt: spades, torn sacks, lamp oil, and an opened grave holding old bones in cloth and a bowl. Two or three diggers come first, then the captain, who swings a pick-staff and throws salt.
- **Lore hook:** the Salt Compact's diggers. Old graves hold bell-bronze relics. The Ossuary Chapter calls them grave robbers.
- **Acceptance:**
  1. New rows:
     - `GraveRobberCaptain`: `Knots = 2`; its lesson is the low sweep, answered by a jump or a dodge;
     - `GraveRobberDigger`: a common foe with one knot.
  2. The captain's lesson is unique in the Saltreach (`test_guard_roster`).
  3. The captain uses the Guandao moveset with an existing weapon mesh as a stand-in until M1-07. The thrown salt is a perilous attack with `Answer = "Dodge"`.
  4. The default reward goes through `RecordMinibossDefeat` with flag `GraveRobberCaptain`. A test shows the 400 is paid once and the 60 on every kill.
  5. After the captain falls, the ledger page can be read at the camp:
     - it lists what was dug up and who bought it, as a soldier's-eye list;
     - reading it sets a discovery flag;
     - it pays no Essence.
  6. No gore: bones in cloth only.
  7. The camp costs at most 250 parts and 4 sounds, and it streams with its region.
  8. Play probe: at the forecourt, the probe defeats the diggers and the captain, checks that the flag is set once, and reads the ledger. `PASS`.
- **Boundaries:** build on the existing forecourt (`src/shared/Overworld.luau:650`, win-124). Do not move the road or the Tomb.
- **Evidence:**
  - **Note fix (8 Dec 2026, heavy.lock entry 38, verify_all SUCCESS on 4889f6ec plus the fix):** the note BillboardGui's MaxDistance was 20 studs, measured from the camera, and the camera boom stands about 11 to 16 studs back, so a reader at the camp could stand in range while the note never drew. It is now math.huge; the server sweep that closes the note (walking off or its timer) still bounds it. `test_grave_robbers` gains a check that fails on the old value (1545/1 before, 1546/0 after).
  - **Built (commit 56a2457):**
    - **Foes:** rows for `GraveRobberCaptain` (Knots 2) and `GraveRobberDigger` (one knot) in WorldDefinitions. The captain's two signature attacks are chosen by range: LowSweep, whose 2.5-stud reach a jump or dodge clears, and ThrownSalt (perilous, `Answer = "Dodge"`), which tracks its target until 0.35 s before impact. The Warden behaves and looks exactly as before.
    - **Camp:** placed at the forecourt with three diggers (Overworld.Minibosses Crew), and the dressing keeps their spots clear. The camp has 86 parts, 2 sounds, one steady light and no Neon, and streams in within 1000 studs of the Saltreach.
    - **Reward:** 400 once and 60 a kill through `RecordMinibossDefeat`, flag `GraveRobberCaptain`, under the 10% damage rule.
    - **Ledger page:** after the captain falls, a player who earned the reward can read it at the camp. It records a discovery, pays no Essence, and the card's text fits.
  - **Tests:** `test_grave_robbers` 1545/0 runs the real signature code, WorldService, ProfileStore, the camp service, the clip seating and the landing cue. `test_guard_roster`, `test_cutover`, `test_biome_dressing` and `test_slice_dressing` were updated for the new built guard, with no assertion loosened. The protected suites have no diff. `verify_all` SUCCESS.
  - **Review:** round 1 FAIL: the ledger's player path was never run, its text overflowed, and the captain's attacks had no animation. All were fixed, and round 2 PASS.
  - **Owed:** the Studio probe `tools/probes/m1_03_grave_robbers.luau` (acceptance 8), with a screenshot of the open page, because a server-side text-fit check may read 0.
  - **Notes:**
    - Fighting the diggers first comes only from where they stand.
    - The stacked crates sit above the sweep's reach.
    - The swing and throw clips are borrowed stand-ins until M1-07.
  - **For the creator:**
    - The salt's warning ring is drawn at the captain, not where the salt lands. Moving it needs a client change.
    - The ledger opens on a simple server-made card. Should the UI session give it a proper reading panel?
    - The ledger prices things in "ore". Is that the currency you want?
    - Only a player who earned the reward can read the ledger. Should the whole party be able to?
  - Studio (v276): `m1_03_grave_robbers` FAIL. The second captain never loses a knot: the first deathblow leaves it at 2, and the next checks then read "(Recovery)" and "pays 60 (0)". The text-fit check also fails on the server (card 0x0), while the client measured the card at 470x400 with TextFits true, so that check is the probe's. The next iteration fixes the knot fault first.
  - Round 3 (ccbf76b, Development v283, 4 Dec 01:40): the fix made a finish target the finisher; offline `test_guard_knots` reproduces the walk-home re-arm and passes with the fix (89/0). In Studio the probe still fails 11 checks. Captain 1 now loses its first knot but stands Idle after the second finish (no KO, pays 0); captain 2 still holds 2 knots after the first. Before each finish the captain reads mode Patrol, target nil, lastSeen nil. So in Studio it never sees the player 2.5 studs away, and its state after the finish differs from the offline harness. Open question for the lead: is the probe's `finish()` a fair stand-in for a real deathblow in Play, or does the captain's sight ray hit the grave props? A hand test (fight the captain in Play) would settle it.
  - **O-01 (4 Dec, Development v296):** a fair probe (a real Light opens each fight, the break waits until the captain is open and the Heavy until the player can act) felled both captains 2, 1, KO on two real finishes each, 60 a kill and 400 once: `PASS`. The round-3 failure was the old probe's, not the captain's: a break during a finish or the captain's own swing turned the Heavy into a plain hit. The card stays Blocked until the creator writes on it.

### M1-04 · Salt-road bandits and the toll captain
- **Status:** Built: Studio owed (4 Dec 2026). Queue item 7 (8 Dec, v450): the toll captain passed in Play. Queue item 18 (8 Dec, 6fd8dace) reran it: still the bandits' finishes and captain 2 (the probe's Light, fixed after). Still owed: the two bandits' finishes (probe timing), a screenshot of the open cargo list, and the two-player check.
- **Creator:**
- **Size:** M · **Depends on:** M1-03 · **Design:** `DESIGN.md` 2.5 · **Template:** T4 (Captain and crew)
- **Files:** new rows and a placement; a cart prop; new `tools/test_salt_road_bandits.luau`.
- **What the player sees:** On a Saltreach caravan road, unpaid caravan guards have stopped a Compact cart. First two bandits, then the toll captain with a long toll-pole.
- **Lore hook:** the Compact stopped paying them. Now they rob its caravans and sell the ore back to it.
- **Acceptance:**
  1. New rows:
     - `TollCaptain`: `Knots = 2`; its lesson is the thrust;
     - `SaltRoadBandit`: a common foe.
  2. The toll captain's lesson is unique in the Saltreach.
  3. The default reward, with flag `TollCaptain`, is paid once.
  4. The cart holds one readable note: the Compact's cargo list with one line struck out. Reading it sets a discovery flag and pays no Essence.
  5. The same cost cap and probe pattern as M1-03. `PASS`.
- **Boundaries:** place it on a built Saltreach road and record the spot in Evidence.
- **Evidence:**
  - **Range fix (8 Dec 2026, heavy.lock entry 38b, verify_all SUCCESS on 09b2e4c0 plus the fix; from agy's label-range audit):** the cargo list page BillboardGui's MaxDistance was 20 studs, measured from the camera, which trails the reader by about 11 to 16 studs, so the page drew only within about 9 studs of the camera. It is now math.huge; the sweep (walking more than ReadDistance + 6 studs off, or the timer) still closes it. `test_salt_road_bandits` gains a check that fails on the old value (1665/1 before, 1666/0 after).
  - **Studio, queue item 18r (8 Dec 2026, one player, build 066e8548, digest 852804250 before and after):** FAIL 12. Camp and both bandits PASS: 80 each on a real deathblow, after the probe wore them to half health. Captains 1 and 2: 0 of 24 Lights made contact. Each started at 2.5 studs (player anchored, facing the foe, no dash) and ended at 2.5 to 4.7 studs, usually with the player in Hitstun or DeathblowVictim. From its open state the captain's answer beats the Light's 0.35 s startup. Captain 1 passed in items 7 and 18 with the older probe, which pressed whenever the player was Idle. Sent to Combat Systems through the orchestrator to rule: captain speed, or press only in the captain's Recovery.
  - **Studio, queue item 18 (8 Dec 2026, Development as v486, one player, build 6fd8dace, digest 852804250 before and after):** FAIL 5. Camp, cargo list, captain 1 (knots 2, 1, KO; 920 paid) and the reading PASS again. Both bandits and captain 2 failed the finish. A full-health bandit survived the deathblow (100 to 30 HP, the intended 60% rule). Every retry then pushed its Light during the foe's swing, so the player sat in Hitstun and no Light landed. Probe fix after the run: strike only in the foe's open frames, and wear knotless foes to half health before the break. Rerun owed.
  - **Studio, queue item 7 (8 Dec 2026, Development v450, one player, build ceeab20b):** probe run with the pay scaled for P-02 (AridBasin x2; the probe now carries those values). Camp, budget, light, Atomic streaming and the locked cargo list PASS. Captains 1 and 2 PASS: 2, 1, KO each on real finishes, paying 920 (120 a kill and 800 once) then 120, with TollCaptain held; the cargo list then reads, sets its discovery once and pays nothing. Both bandits FAIL the probe finish: each bandit hit the player between the posture break and the Heavy, so the Heavy took no knot. That is the probe's timing, not the game's pay.
  - **Built:** drafted by agy-worker in scratch, integrated and fixed by the orchestrator.
    - **Foes:** `TollCaptain` (Knots 2) and `SaltRoadBandit` (a common foe) in WorldDefinitions. The captain's `TollThrust` is a Deflect-answered corridor: half-width 2.5, wind-up 0.85, blockable. It is the only Thrust lesson in the Saltreach (GuardRoster).
    - **AI and cues:** `AIService` gains the corridor shape. `GameFeelController` and `SanguineDispatch` gain a `Thrust` branch. Each is gated on the new fields or the new kind, so the Warden, the boss waves and the M1-03 salt behave exactly as before.
    - **Spot:** segment 38 of the Basin Cistern to Dune Ruin road, frame (-8748.5, 151.4, -1659.9), yaw -77.7. It is 202 studs from the bowl store and 280 or more from every other site; the test needs at least 160.
    - **Camp:** `SaltRoadCamp` / `SaltRoadCampService`, started from `WorldService` (Bootstrap untouched). It has 103 parts, 2 sounds, one steady light and no Neon.
    - **Reward and note:** 400 once and 60 a kill, flag `TollCaptain`, under the 10% damage rule. The cargo list (one line struck) reads through `ReadFind`: a discovery and no Essence.
    - **Orchestrator fixes from the review:** the right half of the toll beam is now swung up 75 degrees, leaving a lane about 5 studs wide with 5 or more studs of headroom (before, the lowered beam blocked the road at head height). The redundant "(struck through)" text is gone; the line is still drawn struck.
  - **Tests:** `test_salt_road_bandits` 1665/0 (red first in agy's scratch worktree). guard_roster 211, cutover 558, grave_robbers 1545, slice_dressing 1488, all 0 failed. Protected suites: no diff.
  - **Review (Sonnet):** PASS, no must-fix. Nits taken: the beam and the text. Nits left: the no-Neon check reads prop data, not built parts (the probe checks the real model); the Telegraph cue still carries radius 14, so confirm in Studio that no circle is drawn; the note uses a BillboardGui card, which is M1-03's open question.
  - **For the creator:** the toll captain's thrust is answered by a deflect (the card named the thrust, not the answer).

### M1-05 · Stair deserters and the quartermaster
- **Status:** Built: Studio owed (5 Dec 2026). Queue item 7 (8 Dec, v450): quartermaster round 1 passed in Play. Queue item 18 (8 Dec, 6fd8dace): both deserters passed at 100; both quartermaster rounds missed the Light (probe, fixed after). Still owed: round 2's finish (probe timing), the Studio-measured cost, a screenshot and the two-player check.
- **Creator:**
- **Size:** M · **Depends on:** M1-03 · **Design:** `DESIGN.md` 2.5 · **Template:** T4 (Vow-keeper)
- **Files:** new rows and a placement; a toll-box prop; new `tools/test_stair_deserters.luau`.
- **What the player sees:** At the Ashen Stair's guard post, deserters still ask a toll for a pass nobody guards. The quartermaster fights with a fast string of strikes that rewards clean deflects.
- **Lore hook:** a vow that outlived its cause. The garrison is gone, but the toll is still counted.
- **Acceptance:**
  1. New rows:
     - `DeserterQuartermaster`: `Knots = 2`; its lesson is deflect timing on a fast string;
     - `StairDeserter`: a common foe.
  2. The quartermaster's lesson is unique in the Ashen Stair.
  3. The default reward, with flag `DeserterQuartermaster`, is paid once.
  4. The toll box holds a ledger that still counts coins for the garrison. Reading it sets a discovery flag.
  5. The same cost cap and probe pattern as M1-03. `PASS`.
- **Boundaries:** place it at the built guard post. If the post is not built, use the nearest built Ashen Stair site and record it in Evidence.
- **Evidence:**
  - **Range fix (8 Dec 2026, heavy.lock entry 38b, verify_all SUCCESS on 09b2e4c0 plus the fix; from agy's label-range audit):** the toll ledger page BillboardGui's MaxDistance was 20 studs, measured from the camera, which trails the reader by about 11 to 16 studs, so the page drew only within about 9 studs of the camera. It is now math.huge; the sweep (walking more than ReadDistance + 6 studs off, or the timer) still closes it. `test_stair_deserters` gains a check that fails on the old value (1718/1 before, 1719/0 after).
  - **Studio, queue item 18r (8 Dec 2026, one player, build 066e8548):** FAIL 3. Both deserters (100 each) PASS. Quartermaster 1 PASS in full: knots 2, 1, KO; 1150 paid; the ledger reads, one discovery, a second reading known. Quartermaster 2 lost one knot, then 0 of 12 Lights landed (2.5 studs at the start). Same captain question as M1-04.
  - **Studio, queue item 18 (8 Dec 2026, Development as v486, one player, build 6fd8dace):** FAIL 12. Post, footing and both deserters PASS: 100 each on a real deathblow, inside the leash, quartermaster not drawn in. Quartermaster round 1 (passed in item 7) and round 2 both got no Light contact, so the ledger checks behind them failed too. Same probe fix as M1-04; rerun owed.
  - **Studio, queue item 7 (8 Dec 2026, Development v450, one player, build ceeab20b):** probe run with the pay scaled for P-02 (MountainAscent x2.5). Post, budget, light, Atomic streaming, ground normals, the locked toll ledger, the three-cut string and the pre-pressed deflect on cut 1 PASS. Quartermaster 1 PASS: 2, 1, KO, paying 1150 (150 and 1000 once), flag held; the ledger reads once and pays nothing. Both deserters and quartermaster 2 FAIL the same way as M1-04's bandits: the break landed while the player was in hitstun, so the Heavy took no knot (2, 2).
  - **Built:** drafted by a Sonnet builder (two agy attempts failed on the headless permission block and then the agy quota). Review fixes were made by codex. The orchestrator reviewed the fixes and corrected one stale comment.
    - **Rows:**
      - `DeserterQuartermaster` "Quartermaster Seln": `Knots = 2`, Jian. Lesson `FastString`, unique in the Ashen Stair; its only other guard, `ChainedRockBrute`, keeps `Grab`. Settings: `ComboContinueChance = 1`, `ThinkRate = 9`, `PostureGuard = 1`, no heavy, no art, PostureCapacity 88.
      - `StairDeserter`: a common foe with a Dao.
      - Plain AI tuning; `AIService`, the cues and Bootstrap are untouched.
    - **Spot:** the guard post was built. The toll box is at (-8276, 300.08, -4814), about 40 studs from `Climb_GuardPost_PassFoot`. The camp is at least 30 studs from the road (Seln's sight range is 28). One companion spawn sits 24 studs from the road, under a 20-stud gate.
    - **Camp:** `StairDeserterPost` / `StairDeserterPostService`, started from `WorldService`. It has 104 parts, 2 sounds, one steady light, no Neon and no particles.
    - **Reward:** 400 once, 60 a kill, flag `DeserterQuartermaster`, through RecordMinibossDefeat.
    - **Ledger:** the toll book reads through `ReadFind` only (discovery `StairTollLedger`, no Essence), with a server distance check. Its tally agrees line to line (four counted plus one under the hinge, 12 + 5 = 17).
  - **Tests:** `test_stair_deserters` 1718/0 (red first, 13/19); guard_roster 213/0. Protected suites: no diff.
    - Clean deflects break him in 11, with real posture decay.
    - The minimum gap between impacts is 0.217 s.
    - After a hit, the next cut lands 0.117 s after defence opens, which is 0.017 s beyond the deflect window. That margin is thin; judge it in Studio.
    - Every cut telegraphs.
  - **verify_all:** SUCCESS on a clean snapshot. In the shared checkout, `test_stair_deserters` cannot load because of another session's uncommitted `BiomeDressing.luau` ("no look for LowerJawTeeth").
  - **Review (Sonnet):** FAIL, with two must-fixes; both are fixed.
    - Deflects barely broke him: capacity was 155, and the test disabled decay.
    - Nothing proved the string was readable: the gap and defendable-after-hit checks were added, plus a probe deflect step.
    - Nits taken: the road gate, the ledger names, the stray ledger line, and the probe fighting the deserter away from Seln.
    - Nits left: the service near-copies `SaltRoadCampService`, so a shared helper should come with the next camp card.

### M1-06 · The Chapter's ledger: the first road story with three doors
- **Status:** Built: Studio owed (5 Dec 2026). Queue item 18 (8 Dec, 6fd8dace): dialogue and acceptance passed in Play; the tracker and the captain's finish did not. Owed: the Play probe for door 1 (acceptance 8), the greyed-line UI hand-off, a screenshot and the two-player check.
- **Creator:**
- **Size:** M · **Depends on:** M1-03 · **Design:** EX-18, EX-19, EX-20, EX-21 · **Template:** T3 (mini-quest)
- **Files:**
  - quest data in the existing dialogue, flag and objective systems (find them through `tools/test_quest_rules.luau` and `tools/test_objectives.luau`);
  - new `tools/test_road_story_ledger.luau`.
- **What the player sees:** A Chapter gravedigger at the Frostmere ossuary asks for the grave robbers' ledger, to learn whose graves were opened. There are three ways through:
  1. beat the captain and take the ledger;
  2. talk a frightened digger into handing it over, with a Weighed Words line such as "ArcaneQi 12: name the bowl";
  3. bring back the bowl from the robbed grave, and the gravedigger reads the names cut under its foot.
- **Lore hook:** the Chapter buries and does not ring. Each door ends the vow differently: broken, released or settled.
- **Acceptance:**
  1. The objective card shows one step at a time, and each step saves a set-only flag.
  2. All three doors complete the story, and each sets its own ending flag. Taking one door never locks the story.
  3. A failed Weighed Words check shows the line greyed out with its number. Another line keeps the story moving.
  4. The server checks each door: the captain's flag, the player's attribute (read on the server), or a `CarryingRobbedBowl` quest flag. The client cannot skip a door.
  5. If the gravedigger cannot be reached, a stand-in Chapter digger takes the role.
  6. The test covers all three doors, a failed check, and a log-off after each step (progress is kept).
  7. Each door gets one notice line, which Frostmere townsfolk say to that player alone (EX-21).
  8. Play probe: walk door 1 from start to end. `PASS`.
- **Boundaries:**
  - No change to the Bell quest or to any existing quest's outcome.
  - Change quest data only. If the dialogue window needs a change, hand it off to the UI session.
- **Evidence:**
  - **Studio, queue item 18r (8 Dec 2026, one player, build 066e8548):** FAIL 2. LedgerAsk opens, acceptance saves only LedgerAccepted, and the objective tracker shows step 1 (PASS this time). The captain's first finish: 0 of 12 Lights from 2.5 studs. Same captain question as M1-04. Door 1's dialogue and save half of acceptance 8 is shown in Play.
  - **Studio, queue item 18 (8 Dec 2026, Development as v486, one player, build 6fd8dace):** the first run stopped at once: a server script cannot set RunContext. The probe now injects its client half separately (the same file again as `.client.luau`; the halves meet on ReplicatedStorage.M1_06_ProbeRelay). Rerun FAIL 3. The Chapter Gravedigger opens LedgerAsk, acceptance saves only LedgerAccepted, the captain starts with two knots, and the pose is restored. The objective tracker stayed hidden on the onboarding step ("Kneel at the Primal Bonfire"); the test profile has not finished onboarding, so step 1 never showed (owed: a finished-onboarding profile, or a ruling on which objective wins). The captain's finish got no Light contact (same probe fix as M1-04). Rerun owed.
  - **Probe (8 Dec 2026):** new `tools/probes/m1_06_ledger_door1.luau` walks door 1 through the real dialogue entry points (accept, objective step, the captain on real finishes, the ledger taken and returned, `LedgerBroken`, set-only flags, the Frostmere notice to this player alone). It waits for `AllReadySeconds` before moving the player. Studio run queued as item 18.
  - **Built:** drafted by agy-worker; reworked twice by codex-worker after the orchestrator's design check and the Sonnet review; integrated by the orchestrator.
    - **The three doors**, each checked on the server inside the save transaction:
      - door 1, the ledger taken from the fallen captain (flag `GraveRobberCaptain`), ending `LedgerBroken`;
      - door 2, Weighed Words ArcaneQi 12 with the frightened digger at the M1-03 camp (`LedgerFromDigger`), then the gravedigger, ending `LedgerReleased`;
      - door 3, the robbed bowl from the opened grave (`CarryingRobbedBowl`, a server ProximityPrompt with an 8-stud reach check, only after accepting, set-only, no Essence), ending `LedgerSettled`.
    - Flags are set-only, and no door locks the story. A failed check returns its number and sets nothing.
    - The objective card shows one step at a time: get the ledger, then return the ledger or return the bowl.
    - The accept line hides once the quest is accepted. One Frostmere notice goes to the finishing player only.
    - **Placement:** the Chapter Gravedigger is at (-2200, 376.8, -4696) on the Frostmere ossuary forecourt. The stand-in Chapter Digger, at (-2232, 376.8, -4696), takes the role when the gravedigger is missing, disabled or out of reach.
    - Save schema 4 is unchanged, and so is the Bell quest. M1-03 gains only the bowl prompt and its digger's dialogue (still 86 parts, 2 sounds).
  - **Tests:** `test_road_story_ledger` went 307/9 red, then 320/0. It drives DialogueService.Open with stub remotes for the stand-in and the per-player notice. Also passing: quest_rules 61, grave_robbers 1545, witness 63, progression_and_lore 212 and persistence_migration 61. lune --all is 92/0 on a clean HEAD+M1-06. verify_all SUCCESS on a clean snapshot (HEAD 99129e2 plus this patch, with the ignored assets linked in). The shared checkout's verify fails `test_overworld_terrain` only because of the Wyrm apex session's uncommitted Overworld.luau.
  - **Review (Sonnet):**
    - Round 1 FAIL: loose source-grep wiring checks, no per-player notice test, and an objective card stuck on step one.
    - Round 2 PASS after codex's fixes.
    - Before that, the orchestrator's design check moved door 2 to the camp digger, placed both diggers (they had sat at 0,0,0), added the bowl pickup and rewrote the door-1 line.
  - **Hand-off (UI session):** DialogueView should draw a failed `Requires` line greyed, with its number. The server already sends the data.
  - **For the creator:**
    - All the ledger, digger and notice wording is new and provisional (`work/m1_06/NOTES.md` lists it).
    - Door 2 needs the player free of foes at the hostile camp.
    - The stand-in always stands 32 studs from the gravedigger. Should it appear only when he is absent?

### M1-07 · Weapons and looks for the first three guards
- **Status:** Ready
- **Creator:**
- **Size:** L · **Depends on:** M1-03, M1-04, M1-05 · **Design:** `DESIGN.md` 2.2
- **Files:**
  - new Blender generators under `tools/blender/guards/`;
  - exports under `assets/source/guards/`;
  - uploads and registry entries as `docs/BUILD.md` describes;
  - the three guards' weapon and look rows.
- **What the player sees:** the captain's pick-staff, the toll captain's toll-pole with a small bell, the quartermaster's blade, and their clothes, in place of the stand-ins.
- **Acceptance:**
  1. Built by Opus only, with `blender-director` and the skills it routes to, under `work/vesperhold-claude/heavy.lock`.
  2. Every upload sub-mesh is under 18,000 triangles, with no decimation and 2048 maps.
  3. Sources:
     - only our own procedural work or CC0, CC-BY or MIT sources;
     - CC-BY credited in `assets/CREDITS.md` and `outputs/vesperhold/THIRD_PARTY.md`.
  4. The rows point at the new meshes, and the three guards' tests still pass.
  5. Play probe: a capture of each guard in its arena, recorded in Evidence.
- **Boundaries:** never Meshy, never Creator Store. Workers do not build these models.
- **Evidence:**

### M1-08 · A short way back to each new arena
- **Status:** Verified (11 Dec 2026): first contact under 40 s at all three arenas in Play, the toll camp three times out of three (about 1.6 s of margin); hard 40 s on every row, no exception.
- **Creator:**
- **Size:** S · **Depends on:** M1-03, M1-04, M1-05 · **Design:** EX-04
- **Files:** placement data in `Overworld.luau`; new `tools/test_short_way_back.luau`.
- **What the player sees:** each new arena is 20 to 40 seconds' walk from an altar, and a gate or ladder on the arena side opens a shortcut.
- **Acceptance:**
  1. The Play probe walks from the nearest altar to each new arena at run speed and records the time. Each is under 40 s, or the card adds an altar with a new id.
  2. Each shortcut opens from the far side only and saves as a discovery flag.
  3. The test checks that no existing altar id or position changed.
- **Boundaries:** existing altar ids and positions stay as they are.
- **Evidence:**
  - **Verified walk (11 Dec 2026 08:22, one player, Development v580 + origin f3dccae8 synced, title gone, nothing saved; CPU means 68, 72 and 76% over the toll runs, 562 MB free at worst):** first contact, timed until one of the camp's own foes turns Alert, with the camp sent home before each run: grave-robber camp 24.1 s (687 studs), deserter post 27.5 s (762), toll camp 38.4, 38.2 and 38.4 s (1056 to 1058 studs, model 1061). A camp foe engaged within 10 s each time. The 07:34 figures timed to 20 studs from the camp; the first 08:15 try stopped on any hunting foe (a road foe or the last camp), so both were replaced.
  - **First-contact walk (11 Dec 2026 07:34, one player, Development v580 + origin 7324a21b synced, title gone, nothing saved):** grave-robber camp 24.9 s (716 studs), deserter post 28.5 s, toll camp 38.9 s (1081 studs); a camp foe hunted the player within 10 s at each. These runs ended 20 studs from the first foe. The probe now stops at AIService.IsHunting, and the test subtracts each foe's AI.SightRange (bandits and diggers 45, deserters 38, captains 30 and 28). Model at ROAD 0.91 (refit on these walks; a regression guard): 24.6, 27.2 and 38.7 s. `test_short_way_back` 46/0 with a hard 40 s on every row; verify_all SUCCESS 07:54 (clean worktree, heavy.lock). The segment 19 move was tried and dropped: it met every camp rule but test_robber_crews (Saltreach_Rise 46 studs from a bandit, 160 needed), and no other segment passes.
  - **Stamina model and the camp search (11 Dec 2026, offline):** `test_short_way_back` now times each walk from the stamina rules (sprint to 1, regen after RegenDelay x 0.5, re-press at SprintMinimum) at a road factor of 0.88 fitted to the Play walk. It predicts the grave-robber camp at 27.7 s (Play 26.9) and the deserter post at 30.1 s (Play 29.8), both within 5%. The toll row prints OWED (42.8 s) rather than failing. Moving the camp along Altar_BasinCistern>B6_DuneRuin: 36 s needs the meeting point within about 940 studs (segment 31 or nearer). Segments 29 to 37 come within 160 studs of BowlStore (test_odd_corners), segments 21 to 28 within 200 of SaltreachHiddenRoom, and segments 18 to 20 (about 480 to 550 studs, 17 to 19 s) put a prop 0.89 to 0.98 studs off the frame against the camp's 0.8 limit. Segment 38 stays.
  - **Play walk (11 Dec 2026, one player, Development v580 + sync 9bba388a, mock profiles, nothing saved; `tools/probes/m1_08_short_way_back.luau`):** sprint held with stamina rules (it runs dry; the average is 24.5 to 27 studs/s, not 33.6). Grave-robber camp 26.9 s (730 studs), deserter post 29.8 s (785 studs), both PASS. Toll camp 45.5 s FAIL: it was held up by the toll bandits 26 studs short, about 40.5 s in. The offline test assumes an unbroken sprint and reads 33.6 s; trust the Play figure.
  - New altar `Altar_CanyonShoulder` ("Canyon Shoulder", MountainAscent M1) at (-8710, 266.5, -4360), 47 studs off the B5_Canyon>M1_PassFoot road. Run-speed walk (33.6 studs/s) along the graded road plus straight legs checked for 30-degree slopes: grave-robber camp 22.2 s, deserter post 24.0 s (were 71 s and 58 s from Basin Cistern and Mountain Refuge); toll camp 33.6 s from Basin Cistern, unchanged.
  - The altar pins no terrain (`TerrainDef.Unpinned`): its pad moves 16 grid samples beside it by up to 3.87 studs and nothing else (test_vesperhold_massing re-baselined, -2.2 on the sum; the old sum still matched before the pad). `tools/test_short_way_back.luau` 43/0 also pins every old altar id, placement and exit.
  - Acceptance 2: not applicable, no shortcut shipped. Every arena is inside 40 s by road, so a gate would shorten nothing. If the creator wants the gate or ladder anyway, this card goes to Rework.
  - Sonnet judge: Built-pending-Play; its pin-proof and edge-comment notes applied. Not checked: the altar's look and facing (yaw 62) in Studio.

### M1-09 · Vow beads
- **Status:** Verified (3 Dec 2026), commit 87561cb, Development v222.
- **Creator:** Numbers approved, 3 Dec ("Use those numbers"). The loop moves this card to Ready at its next iteration.
- **Size:** S · **Depends on:** nothing · **Design:** `DESIGN.md` section 8, decision D1
- **Files:**
  - the derived-stat step (`Store.DeriveStats`, `src/server/ProfileStore.luau:213`, with `src/shared/ProgressionRules.luau`);
  - new `tools/test_vow_beads.luau`.
- **What the player sees:** every guard beaten for the first time leaves a vow bead. Every fourth bead raises maximum health and posture a little. Beads come only from first defeats, so they cannot be farmed.
- **Lore hook:** the order tied one bead to a cord for every vow kept. The guards' vows are broken, and you keep the beads.
- **Numbers (set by the creator, 3 Dec):** each step of four beads gives +6 maximum health (about one early Vigor level) and +3 posture (about two early Endurance levels). At most six steps (24 beads), so +36 health and +18 posture in all.
- **Acceptance:**
  1. The bead count is the number of `world.minibosses` flags, so the Warden's flag counts. No save change; schema version 4 is unchanged.
  2. Steps are the bead count divided by four, rounded down, up to the cap. The numbers live in one data table.
  3. The server adds the bonus where derived stats are computed. The client sends nothing.
  4. With no beads, every derived stat equals today's value, so `test_progression_*` show no diff and pass.
  5. Ranked Colosseum duels carry no bead bonus, the same way they carry no forge reinforcement (`rankedStats` in `ColosseumService.luau`).
  6. `test_vow_beads`: 0, 3, 4, 8, 24 and 40 beads give 0, 0, 1, 2, 6 and 6 steps, with the expected health and posture.
  7. Play probe: a test profile with four flags has the step's extra health and posture after an altar rest, and one with three has none. `PASS`.
- **Boundaries:**
  - A bead count on screen is a hand-off to the UI session.
  - No new saved count. That would be pillar shards, which the creator did not choose.
- **Evidence:**
  - **Studio, queue item 25 (8 Dec 2026, Development as v486, one player, build edc49d66, digest 852804250 before and after; under load):** `tools/probes/m1_09_vow_beads.luau` printed PASS. 3 beads: a rest refills health with +0 max HP and +0 posture. 4 beads: +6 max HP and +3 posture. The ranked stat view (on a copied record) drops both bonuses.
  - `ProgressionRules.VowBeads` holds the numbers (4 beads a step, 6 steps, +6 health and +3 posture a step). `ProfileStore.DeriveStats` counts the `world.minibosses` flags, so the save is unchanged. Ranked views drop `world`, so duels carry no beads.
  - `test_vow_beads` 39/0 and `verify_all` SUCCESS. Review: PASS.
  - Live-server probe on copies of `DefaultSouls`, never a real record: 3 beads gave +0/+0 and 4 beads gave +6/+3. No console error beyond the baseline.
  - Hand-off: the `LevelPreview` client preview does not add beads yet, and any bead count on screen is the UI session's.

### M1-10 · The finisher keeps the kill
- **Status:** Verified (3 Dec 2026), commit 75d3e1d, Development v222.
- **Creator:** Split out of M1-01 at the creator's word, 3 Dec ("Rework, split burn").
- **Size:** S · **Depends on:** nothing · **Design:** found in M1-01's third review
- **Files:**
  - the `DeathblowVictim` window and the burn tick in `src/simulation/CombatRules.luau`;
  - new `tools/test_finisher_credit.luau`.
- **What the player sees:** a finish that kills always pays the player who landed it, even when a burn ticks during the finish.
- **The fault:** a killing finish leaves the victim at 0 health for the 1.6 s `DeathblowVictim` window. A burn tick in that window can end it first, so the KO names `BurnSource` instead of the finisher, and the Essence, mastery and ore go to the burn's owner. This happens with any foe today. Guards make it more common, because their last knot's finish always kills.
- **Acceptance:**
  1. `test_finisher_credit`, on the real `CombatRules`: a foe finished to 0 health while burning by another fighter is KO'd with the finisher as the source, on time, once.
  2. A burn that kills a foe outside any finish still credits `BurnSource`, as today.
  3. A finish that does not kill is unchanged: the foe stands up at the window's end.
  4. `test_combat_*`, `test_perilous_guard` and `test_shen_*` show no diff and pass. If one must change, set `Needs creator` first.
- **Boundaries:** combat rules only. No change to Essence amounts, rewards or the save.
- **Evidence:**
  - **Studio, queue item 25 (8 Dec 2026, Development as v486, one player, build edc49d66, digest 852804250 before and after; under load):** `tools/probes/m1_10_finisher_credit.luau` printed PASS. Live burn ticks leave the finish intact and the finisher gets the only KO. A burn alone credits BurnSource once.
  - The burn tick no longer KOs a foe in `DeathblowVictim`; the finish's end KOs it and credits `DeathblowPartner`.
  - `test_finisher_credit` 14/0 covers all three acceptance cases plus a burn that drops a finished foe to 0 inside the window. `verify_all` SUCCESS, and `test_combat_*`, `test_perilous_guard` and `test_shen_*` have no diff. Review: PASS.
  - The race is a timing case, so it is covered by the suite on the real `CombatRules`. In Play the patched module loaded with no console error beyond the baseline.

---

## Milestone 2: play with friends

*Decision D2 (3 Dec): the altar party of three, built in this order. The loop moves these cards from `Needs creator` to `Ready` at the start of its next iteration (`LOOP.md` section 12). M2-02 still needs the creator's word, written on that card, before it changes `test_combat_*`. Every card here also needs the two-player Play check, recorded apart from the single-player one. Where the loop cannot run it, the card stays Verified for one player, and its Evidence says the two-player check is still owed.*

### M2-01 · Altar party
- **Status:** Verified for one player (3 Dec 2026), commit 147fe18, Development v233. The two-player check is still owed.
- **Creator:** D2 agreed, 3 Dec (an altar party of three first). Moved to Ready by the loop, iteration 2.
- **Size:** M · **Depends on:** nothing · **Design:** EX-40
- **What the player sees:** at an incense altar, "Invite" opens Roblox's own invite prompt. Up to three friends form a party.
- **Acceptance:**
  1. The server keeps the party table (party id, members, leader). It rejects any request that names a party the player is not in.
  2. Invites use `SocialService:CanSendGameInviteAsync`, then `PromptGameInvite`.
  3. After a member leaves, disconnects, or the leader leaves, the party is still valid: it has a new leader, or it ends.
  4. Tests cover the party rules with stand-in players.
  5. Two-player check: two clients form a party and each sees the other's party state.
- **Boundaries:** the party marks by the health bar are a hand-off to the UI session. No chat of our own.
- **Evidence:**
  - **Two-player (11 Dec 2026, O-03 part 1, Development v580 + sync 9bba388a, two local clients, mock profiles, nothing saved):** 3 PASS. Owed to a hand: join.
  - `PartyRules` (shared) holds the rules; `PartyService` owns the table. Requests go through one remote with an exact field set, a GUID check, a rate budget and a 12-stud altar range. A request naming a party the player is not in is rejected.
  - Roblox no longer tells the game who was invited, so a join is friend-gated: the invite carries the party id in `LaunchData`, and the server accepts a joiner only while the party is live, has room (three with the leader), and the joiner is a Roblox friend of a member (`IsFriendsWithAsync`, cached 60 s).
  - Leaving, disconnecting or the leader leaving passes the lead to the next member; a party of one ends. `test_party_rules` 75/0 covers these with stand-in players, and `test_input_map` 491/0.
  - Review round 1 FAIL: the party prompts shared Rest's key, and Roblox shows one prompt per key, so Rest vanished. Fixed: party prompts use U and their own binding; Rest keeps Z / X. Round 2 PASS.
  - `verify_all` SUCCESS. Single-client Play probe PASS: Rest enabled on Z, all three party prompts on U, solo `PartyId`, `PartyLeader` and `PartyMembers` replicate. Console matches the baseline. Saved Development v233.
  - Both Bootstrap start lines (one each) were committed with the UI session's OK, by explicit path.
  - Hand-off to the UI session: party marks read `PartyId`, `PartyLeader` and `PartyMembers`.
  - Open: the two-player check (acceptance 5) is owed. Party prompts have no gamepad button, because every pad button is bound; that is the creator's call. A member's Invite and Leave share U, and Roblox shows one. An invite may land on a different server. A failed friend lookup is not cached.

### M2-02 · Safety kit and bell-calls
- **Status:** Verified for one player (4 Dec 2026), commit 6e121a2, Development v276. The two-player check is still owed.
- **Creator:** D2 agreed, 3 Dec (an altar party of three first). Moved to Ready by the loop, iteration 2.
- **Size:** M · **Depends on:** M2-01 · **Design:** EX-41
- **What the player sees:**
  - Outside the Colosseum, you cannot hurt party members or strangers.
  - "Walk on" hides a player from your view.
  - A leader can remove a member.
  - A wheel of bell-calls ("Danger", "Rest", "Look here") needs no typing.
- **Acceptance:**
  1. The server checks both sides of every hit, so players outside the Colosseum cannot damage each other. Colosseum duels work as before.
  2. "Walk on" applies to that viewer only.
  3. Bell-calls come from a fixed list and are rate-limited on the server.
  4. Tests cover each rule, and the two-player check passes.
- **Boundaries:** this changes who can be hit, so it may change `test_combat_*` only with the creator's approval written on this card.
- **Evidence:**
  - **Two-player (11 Dec 2026, O-03 part 1, Development v580 + sync 9bba388a, two local clients, mock profiles, nothing saved):** 4 PASS. Owed to a hand: colosseum duel hits; walk on; party members no damage; leader removes member.
  - **Design:**
    - **Hostility:** outside a shared duel, players are never hostile to each other, on the server (`CharacterService` `hostile`) or the client (`WorldStateController.IsHostile`). The `AsuraOpenPvP` debug branch is gone, and duel rules are unchanged. Every damage path checks `hostile`: weapon and area hits, boss contact, deathblows, spells and burns.
    - **Walk on:** each player gets local-only prompts on other players (key N) to hide or show them. The hide uses `LocalTransparencyModifier` and disables particles, trails, beams and billboards, then restores each one's previous state. It sends no remote and never touches party members. Hidden players reappear during a shared duel, and the hide is reapplied after a respawn.
    - **Remove:** a leader looking at a member gets "Remove from party", which sends the exact fields `{action, partyId, targetUserId}`.
    - **Bell-calls:** Y opens a three-option wheel. The wheel stays shut on the title, prologue and Respite screens and while the Roblox menu is open. The server takes only Danger, Rest and LookHere. A LookHere point must be finite and within 60 studs of the caller. Calls are rate-limited per player (burst 3, then one every 2 s) and go to the caller and their party only. Receivers see a marker for 4 s with eased fades of at least 0.35 s, at opacity 0.85 or less.
  - **Tests:**
    - `test_party_safety` 74/0, `test_party_safety_client` 32/0, `test_party_service_calls` 47/0, `test_party_rules` 75/0.
    - `test_input_map` 497/0, `test_photosensitivity` 246/0, `verify_all` SUCCESS.
    - `test_combat_*`, `test_perilous_guard` and `test_shen_*` are unchanged.
  - **Review:** round 1 FAIL, because Walk on, bell-call fan-out and remove had no behavioural tests. Round 2 PASS. The reviewer broke the code nine ways in a scratch copy, and each break failed the test it should.
  - **Gaps (not blocking):**
    - A gamepad has no button for the wheel or for Walk on, and touch cannot open the wheel.
    - The wheel can open over the Codex, Map and Arsenal windows. Y closes it.
    - The Look here range is measured from the camera, so a long camera boom can pick a point the server drops.
    - The server probe `tools/probes/m2_02_safety.luau` is owed in Studio.
    - The two-player Play check is owed. The remove action needs two real accounts.
  - Studio (v276): every solo check in `m2_02_safety` passes. "Players outside a duel are not hostile" needs two players and is owed.

### M2-03 · Party scaling and own rewards
- **Status:** Verified for one player (4 Dec 2026), commits 99a4e26, 1d3148f and 758ce4f, Development v276. The two-player checks are still owed.
- **Creator:** D2 agreed, 3 Dec (an altar party of three first). Moved to Ready by the loop, iteration 2. Rework (3 Dec): "Players must do efficient damage to bosses, for now, it'll be 10% total damage and only then can they get exp, currency, etc." Capped bosses: "Use blendr and import bosses into the game, same way Shen was done" (passed to the boss integration session). Boss health, told to the boss session: "Raise the boss's health by 20% for every party member that is fighting the boss". Built there as commit 758ce4f: health is base x (1 + 0.2 x (fighters - 1)), counting living fighters in the arena up to 8. Posture rises by 0.4 of that rise. The combat packet now stores health in sixteenths (v6, ceiling 4095.9), so 1600-health bosses scale fully.
- **Size:** M · **Depends on:** M2-01 · **Design:** EX-42
- **What the player sees:** foes fought by a party are tougher, and a banner says "Sized for 2". Every player gets their own Essence and drop.
- **Acceptance:**
  1. The server computes the health multiplier from the party members inside the arena. Starting values are 1.0, 1.6 and 2.1, a guess for the creator to tune. Posture rises less than health.
  2. Scaling updates on a join or leave at the next hit window, never mid-attack.
  3. Each player's reward is their own and goes through the existing reward calls.
  4. Tests cover one, two and three players. The two-player check passes.
- **Evidence:**
  - **Two-player (11 Dec 2026, O-03 part 1, Development v580 + sync 9bba388a, two local clients, mock profiles, nothing saved):** 6 PASS. Owed to a hand: party of two scaling.
  - **Design:**
    - **Scaling module:** a pure `PartyScaling` module. Health is x1.0, x1.6 and x2.1. Posture rises by the same share of whatever health rise a foe actually gets (about 0.41 of it), so it always rises less than health. Current fractions are kept, and every rescale starts from base, so nothing compounds.
    - **When it rescales:** AIService rescales each agent every 0.25 s, but never in Startup, Active or KO, during a pending shockwave, or in a phase transition. A phase change unscales first, then rescales from the new phase's base.
    - **Who counts:** for a mob, the largest party within 40 studs; strangers never add to another party's count. For a boss, its living fight participants; every participant already receives the boss reward through RecordBossDefeat.
    - **Rewards:** the kill handler pays the killer exactly as before. A second KO listener pays each of the killer's party members within 40 studs their own Essence and ore, never mastery. Duellists, dead players and leaving players get nothing.
    - **Tag:** a local "Sized for 2" or "Sized for 3" tag appears over scaled foes within 70 studs. It fades in and out over 0.4 s at no more than 0.85 opacity.
  - **Packet cap:**
    - `Combat.pack` sends health and posture as u16 values, which top out at 1638.375 health and 655.35 posture. Scaled health is capped there, so the bars never wrap.
    - Bosses held below the table multiplier (effective health multiplier at two and three players):
      - Shen: 1.6 and 1.82;
      - Baize: 1.49;
      - Wu: 1.31;
      - General Zhao: 1.6 and 1.64;
      - Iron Ox, Azure Wyrm and Titan: about 1.02.
  - **Update (4 Dec, O-06): since 758ce4f, 3 Dec, the two lists above are out of date.**
    - Combat now packs health at `HP_SCALE = 16` (`Rules.PACKET_VERSION = 6`), so the health cap is 4095.94 (`PartyScaling.PACKET_MAX_HP = 65535 / 16`). Posture still tops out at 655.35.
    - Every boss now scales by `1 + 0.2 x (fighters - 1)`: x1.2 with two, x1.4 with three, up to eight fighters. A boss's posture takes 0.4 of its health rise. No boss is held below its multiplier any more.
    - Mobs are unchanged: health x1.0, x1.6 and x2.1, posture about 0.41 of the health rise.
    - `test_party_scaling` reruns 134/0 on HEAD after the C-02 commit, 67dbf0a.
  - **Tests:**
    - `test_party_scaling` 113/0 runs the real `applyPhase`, the AIService step and both WorldService KO handlers with mocks.
    - `test_photosensitivity` 259/0 includes the tag's fades. `verify_all` SUCCESS.
    - `test_combat_*`, `test_perilous_guard`, `test_shen_*`, `test_boss_*` and `test_progression_*` are unchanged.
  - **Review:**
    - Round 1 FAIL on a boundary: a wiring change to `test_progression_runtime.py`. It was reverted, and party pay moved to its own listener so the kill handler matches HEAD.
    - Round 2 PASS. The reviewer broke the code six ways in a scratch copy, and each break failed its test.
    - Before judging, `applyPhase` scaling was guarded so the boss runtime harness, which builds a boss without a scale base, runs as at HEAD.
  - **Rework, the 10% rule (commit 1d3148f):**
    - **Ledger:** each foe keeps a `DamageShare` ledger of the health every player takes off it, from Hit, CounterHit, Armored, Deathblow and Block events. A KO is not counted, because it repeats the blow before it. A boss fight keeps one ledger, shared by a duo. A mob that walks home and heals starts a new one.
    - **The rule:** a player earns if their share is at least 10% of all the health players took off the foe.
    - **Mobs:** the killer needs 10% for mastery, ore and Essence. Every other player within 40 studs with 10% gets their own Essence and ore, party or not, but never mastery. A stolen last blow still pays the fighter who did the work.
    - **The Hollow-Bell Warden:** only fighters with 10% claim its one-time reward.
    - **Bosses:** a participant under 10% keeps the defeat, so progression moves, but gets no remembrance, materials or Essence (`RecordBossDefeat` takes `credited`). A later victory with 10% still grants the remembrance.
    - **Tests:** `test_damage_share` 51/0 covers the ledger, the real WorldService mob, party and Warden paths, endFight with onBossDefeated, and the real store. `test_party_scaling` 134/0. Both protected harnesses are unchanged and pass. `verify_all` SUCCESS.
    - **Review:** round 1 FAIL. Uncredited players still got the boss loot, a throwing save could pay twice, and a stolen last blow paid no one. All three were fixed, and round 2 PASS.
  - **For the creator:**
    - Answered by the 10% rule: step-in farming (partners waiting 41 studs away to take the last hit).
    - Answered, and built by the boss session: the capped bosses now scale (see the Creator line).
    - New: a player who reaches a boss's first defeat under 10% loses that boss's Essence and materials for good, because they are a first-defeat reward. Should a later victory with 10% pay them?
  - **Gaps (not blocking):**
    - The `Pending`, `Shockwave` and `TransitionEnd` guards are untested.
    - The tag is not counted in the luminance budget, and its text changes from 2 to 3 with no fade.
    - `applyStats` clamps health and posture at 1600 and 600, below the packet caps.
    - Not counted toward a share: the last chip of a guarded KO and weapon-infusion burn ticks. A Block from an area attack counts damage before armour.
    - The boss victory banner still shows the boss's Essence to a player who earned none. The banner is in BossHud, a UI file.
    - The Studio probe `tools/probes/m2_03_scaling.luau` and the two-player Play check are owed.
  - Studio (v276): `m2_03_scaling` PASS. The Iron Ox reads MaxHP 1600 alone and 2240 with three fighters, and the packet v6 (74 bytes) round-trips. The two-player boss check (x1.2 health, x1.08 posture, "Sized for 2") is owed.
  - Two-client boss check (the boss session, 4 Dec, Development v276, 9/9): Shen goes from 900/240 to 1080/259.2 with "Sized for 2" on both clients, and back to base 0.05 s after one player falls. The two-player mob-scaling and own-reward checks are still owed. Its harness is `tools/qa/BossScaleMultiClient.*` (boss session's next commit).

### M2-04 · The Lift
- **Status:** Verified for one player (4 Dec 2026), commit 6344878, Development v284. The two-player check is still owed.
- **Creator:** D2 agreed, 3 Dec (an altar party of three first). Moved to Ready by the loop, iteration 2.
- **Size:** S · **Depends on:** M2-03 · **Design:** EX-43
- **What the player sees:** a fallen player kneels for 20 seconds. A friend holds interact to lift them at half health, once per fight. The fallen player can give up and return to the altar.
- **Acceptance:**
  1. The server holds the down timer and the lifted-once flag, and it checks the lifter's range.
  2. Carried Essence still drops where the player fell. The Lift restores health only.
  3. Tests cover the timer, the once-per-fight rule and giving up. The two-player check passes.
- **Evidence:**
  - **Two-player (11 Dec 2026, O-03 part 1, Development v580 + sync 9bba388a, two local clients, mock profiles, nothing saved):** 6 PASS. Owed to a hand: friend prompt.
  - **Design:**
    - **Who stays down:** a knocked-out party player on the ground who has not been lifted this fight, with a party friend within 60 studs who is standing and not in a duel, a boss fight or leaving. The server holds the respawn for 20 s (`CharacterService.HoldRespawn`). Solo knockouts, duel knockouts and boss-fight knockouts behave exactly as before.
    - **The Lift:** a friend holds interact for 1.5 s. The prompt shows at 8 studs, the server checks 10 studs every 0.1 s and times the hold itself. The player wakes where they fell, at half health. A hold let go early frees the body for another friend.
    - **Returning:** giving up, the 20 s timer, or every friend going down or leaving sends the player to the altar at once.
    - **Once per fight:** the flag clears after 20 s out of combat or on waking at the altar.
    - **Essence and the region:** the death record and the Essence drop happen at the knockout, as before. For a held player the gourd refill and the region reset wait for the altar return; a Lift skips both, so enemies don't refill mid-fight. Leaving while held still refills the gourd before the save.
    - `LiftRules` (pure), `LiftService`, the `Lift` client script and `Net.LiftRemote`. WorldService starts the service, so Bootstrap is untouched. The save schema is unchanged.
  - **Tests:** `test_the_lift` 161/0 (rules, the real service on stubs, the real `HoldRespawn` and `onPlayerDeath`, wiring). `--all` 78/78. Protected suites pass with no diff. `verify_all` SUCCESS.
  - **Review:** round 1 FAIL: a friend who let go early locked every other friend out. Four smaller fixes went in with it (a lift on a body already respawning, leaving while held skipped the gourd refill, the prompt floated at a mid-air knockout point, Destroy left state). Round 2 PASS.
  - **Studio (v284):** `m2_04_lift` 26/26 PASS for one player, with the Studio-only unseen friend: solo knockout unchanged, held down with the timer and prompt, no respawn at 3.5 s, give-up and the 20 s timer return to the altar, the Lift wakes the player where they fell at half health with the Essence still dropped, and a second knockout in the same fight is not held. The first run failed one check because the probe read the position during CharacterService's normal spawn settle (about 2 s); the probe now waits for the settle.
  - **For the creator:**
    1. A lifted player wakes beside their own bloodstain and can pick the Essence straight back up, so a party death costs nothing. Keep it, or make the stain recoverable only after an altar visit?
    2. No kneel pose was built; the fallen body uses the existing knockout fall. Do you want a kneel pose?
    3. Numbers: 60-stud friend range, 1.5 s hold, 20 s of calm to end a fight, Qi kept from the fall. Keep?
  - **Owed:** the two-player check: the prompt shows only on a friend's client, a real 1.5 s hold lifts, walking out of 10 studs cancels it, the card's countdown and give-up button work, and the friend falling too sends the first player home.

### M2-05 · Witness: shared steps, own conversations
- **Status:** Verified for one player (4 Dec 2026), commit ff4b32d, Development v276. The two-player witness check is still owed.
- **Creator:** D2 agreed, 3 Dec (an altar party of three first). Moved to Ready by the loop, iteration 2. 3 Dec: "ensure that there are no bugs like that in our code and fix" (the dropped-share flag: audit the code for the same bug). Done in commit 1d3148f:
  - The root cause: ProfileStore refused a second save while one was running. It now waits up to 10 s.
  - Fixed with it: tutorial progress, wagers, lore reading, ranked recovery, the WorldService save queue and the Warden's gourd charge.
- **Size:** M · **Depends on:** M2-01 · **Design:** EX-44
- **What the player sees:** a friend in bell-range shares your tablet reads and quest steps. Each of you gets your own dialogue window.
- **Acceptance:**
  1. A shared step writes each player's own flag. One client never sets another player's flag.
  2. Tablet Essence stays once per tablet per player.
  3. Tests cover the range check and double reads. The two-player check passes.
- **Evidence:**
  - **Two-player (11 Dec 2026, O-03 part 1, Development v580 + sync 9bba388a, two local clients, mock profiles, nothing saved):** 3 PASS. Owed to a hand: witness share; tablet prompt and window.
  - **Design:**
    - **Who witnesses:** a pure `WitnessRules` module picks party members within 60 studs of the reader, the same range as a Look here bell-call. A witness must be alive, not in a duel or boss fight, not leaving and not hunted.
    - **How shares start:** `DialogueActions` keeps the listener list, and `DialogueService` announces only the reader's own successful tablet read, errand step or bell lift. It does this with three `Actions.share` calls appended to existing lines, so it stays at 149 lines under `test_rest_dialogue`'s cap and adds no require. The progression harness copies both files with a fixed require map and stays unchanged.
    - **How witnesses are written:** `WitnessService` writes each witness's own flag through the existing `Actions.lore` and `Actions.quest`, re-checking range at write time. A tablet is written once per witness, kind and id per server session, and a busy profile is retried. Tablet Essence is paid once per tablet per player by `Progress.discover`. A witness who already read the tablet gets nothing.
    - **What the witness sees:** a "Witnessed with ..." notice. The reader's dialogue window is unchanged.
  - **Tests:**
    - `test_witness` 63/0 covers the range edge (60 in, 60.01 out), strangers, duels, hunted players, KO, boss fights, double reads, quiet refusals, no re-entry, concurrent shares from two parties and from two readers, and the source checks.
    - `test_rest_dialogue` 71/0 and `test_progression_runtime` (193 checks, no diff) still pass.
  - **Review:** round 1 FAIL, because a server-wide `sharing` flag silently dropped any share made while another was saving. A dropped errand step or bell lift was lost for good. Round 2 PASS.
  - **For the creator:** a shared bell lift pays the witness 205 Essence and 1 ore without going to the bell. They only need to be within 60 studs of the reader. It pays once per profile and keeps story order. Keep it or limit it?
  - **Gaps (not blocking):**
    - A shared write can briefly make the witness's own action fail with "Profile is busy". They can retry.
    - The Studio probe `tools/probes/m2_05_witness.luau` and the two-player Play check are owed.
  - Studio (v276): `m2_05_witness` PASS (solo).

### M2-06 · Robber Crew hunts
- **Status:** Built: Studio owed (5 Dec 2026). Owed: the Play probe (`tools/probes/m2_06_robber_crews.luau`), the two-player check, a screenshot and the device cost check.
- **Creator:** D2 agreed, 3 Dec (an altar party of three first). Moved to Ready by the loop, iteration 2.
- **Size:** M · **Depends on:** M1-03, M2-03 · **Design:** EX-45
- **What the player sees:** the Hermit sells a rumour that a crew has opened a grave. Tracks (spades, torn sacks, lamp oil) lead to a camp.
- **Acceptance:**
  1. At most one crew per region per server, with 6 to 10 minutes between spawns.
  2. The server picks the camp and rolls drops per player. Crews give lore, ore and a little Essence, never a sovereign's reward.
  3. The crew despawns out of range.
  4. Tests cover the spawn limits, and the two-player check passes.
- **Evidence:**
  - **Built:** a Sonnet builder started it; after the session ended it was finished by codex. The orchestrator fixed two protected-suite breaks: the rumour moved out of the Hermit's greetings, and the packet-stripping path was removed (see below).
  - **Rumour:**
    - The Hermit sells it for 80 Essence from his "Whisper a sovereign's weakness" reply, once per player per crew, through `Persistence.Transaction`.
    - Both greetings keep their choices, because the protected `test_progression_runtime` pins their order.
    - A packet that carries a client price, target or amount is rejected and charges nothing.
    - If the crew has gone by the time the sale confirms, the same flow refunds the 80.
  - **Crews:** `RobberCrews` and `RobberCrewService`, started from `WorldService`.
    - Three `GraveRobberDigger` rows at one of four Saltreach sites: Wash, Shoulder, Rise and Flats.
    - At most one crew per region.
    - A spawn starts a 6 to 10 minute cooldown before the next crew becomes eligible. This is an orchestrator decision; the creator may overrule it.
    - A camp raises within 260 studs of a player and despawns after 45 seconds with nobody within 420 studs.
  - **Drops:**
    - Each player rolls separately, under the M2-03 rules, rechecked at the final kill: 10 to 20 Essence and 1 to 2 Spirit Iron Ore.
    - The tally reads through `ReadFind`, as an unpaid discovery. No miniboss reward.
  - **Cost:** 49 parts, one light, one looping sound, no Neon and no particles.
  - **Tests:**
    - `test_robber_crews` 411/0, `test_witness` 63/0 (its dialogue stub was updated), `test_progression_runtime` 193.
    - quest_rules, road_story_ledger, damage_share and party_scaling are all 0 failed.
    - `verify_all` SUCCESS on the clean worktree.
    - No red count was recorded: codex's runner was denied at the time.
  - **Review (codex, in place of Sonnet to save Claude usage):** FAIL with four must-fixes, all fixed.
    1. A charge for a hunt that had gone: now refunded.
    2. The interval: settled as the eligibility cooldown.
    3. Bonus eligibility: now rechecked at the final kill.
    4. The purchase test: now drives the real `DialogueService` handler.
    - Codex's first answer to item 4 accepted packets with extra fields and stripped them. The orchestrator removed that path: such packets are rejected, as before.

---

## Milestone 3: secrets and lore

### M3-01 · Walls that remember
- **Status:** Verified for one player (4 Dec 2026), commit a1b07e7 (and the 8966672 follow-up), Development v276. The two-client walk-through is still owed.
- **Creator:**
- **Size:** M · **Depends on:** nothing · **Design:** EX-12 · **Template:** T2
- **What the player sees:** a thin crack shows in a wall from one angle. Three hits open a hidden room with one find. There are three such walls: in the Bellwood, the Saltreach and Frostmere.
- **Acceptance:**
  1. A kit builds the wall, the crack and the room from data, with one row per wall.
  2. The server counts the hits. Opening a wall saves a discovery flag, and an opened wall stays open for that player.
  3. Each room holds one lore prop (template T1).
  4. Tests cover the hit count and the saved flag. The Play probe opens one wall. `PASS`.
- **Evidence:** built by an Opus builder; one review round, PASS (no blockers). `verify_all` SUCCESS.
  - **Two-player (11 Dec 2026, O-03 part 2, Development v580 + sync 9bba388a, two local clients, mock profiles, nothing saved):** 7 PASS. Owed to a hand: third hit by a real swing; real swing and crack stills.
  - **Studio, studio lane m301 (10 Dec 2026, one player, Development as open at HEAD ebed840f, digest 409101720 before and after; under load):** the "one swing late" was the probe. The first swing after its long teleport ends with no blade tip, so the service rightly reads it as Short; every later swing counted within 0.2 s, and timed runs on the Saltreach and Frostmere walls counted 3 of 3. `m3_01_walls.luau` now swings once out of reach before the counted swings; rerun from far away: 18 PASS plus the known server-side text-fit FAIL (the client probe measures it). The joined crack seam, from an Edit build of the kit rows in daylight: one zig-zag seam from the left, a hairline from the front, hidden from the right (`work/expansion/m3_01_crack_stills/*_seam_1210.jpg`). The swing steps and the crack look are no longer owed.
  - **Crack seam (9 Dec 2026, heavy.lock H3 (38c), verify_all SUCCESS on 35b0709d plus the fix; the orchestrator's 8 Dec 19:32 decision from the 17:17 stills):** the left face's three dark slabs now join end to end into one zig-zag fracture. Each leans only about local X, in the face's own plane (+5, -7, +5 degrees; 1.96 by 0.22), and each slab's top meets the next one's foot. The old lean about Z buried each slab's ends in the stone, which left the gaps. The front stays edge-on and the right side hidden. `test_walls_that_remember` gains two checks: in-plane only, and joined end to end (1555/0; the old rows fail the in-plane check). Owed: the look in the next M3-01 Studio item.
  - **Studio, queue item 27 (8 Dec 2026, one player, build 9bb0248d, digest 1663809817 before and after; under load from a Blender CPU sim):** the client fit probe `m3_01_walls_textfit` printed `PASS`. The note reaches the client, enabled, with its Adornee (TallyBoard) and MaxDistance inf, so the entry 38 fix holds. Measured on a copy (the camera had not followed the server teleport): Title 107x22 in 412x26, Lines 400x51 in 412x138 at TextSize 17, TextFits true. `m3_01_walls` 15 PASS, 5 FAIL. Besides the known server-side text fit, the crack hits landed one swing late: swing 1 counted 0, swing 2 counted 1, and the wall was not open 2 s after the third. A rerun in the same session found the wall already open, so the hits arrive late rather than being lost. Item 26 passed these steps; the only combat change since (StrikeGeometry settle) applies only out of a dash. Owed: the swing steps in a quiet window, or a longer wait in the probe, before this is called a game fault.
  - **Note fix (8 Dec 2026, heavy.lock entry 38, verify_all SUCCESS on 4889f6ec plus the fix):** the note BillboardGui's MaxDistance was 16 studs, measured from the camera, and the camera boom stands about 11 to 16 studs back, so a reader at the crack could stand in range while the note never drew. It is now math.huge; the server sweep that closes the note (walking off or its timer) still bounds it. `test_walls_that_remember` gains a check that fails on the old value (1552/1 before, 1553/0 after). This is the cause of item 26's client fit FAIL (the client never saw the note drawn); the client fit probe reruns in Studio next. Crack stills (17:17, Edit, daylight; `work/expansion/m3_01_crack_stills`): hidden from the right, plain from the left as three dark slabs with small gaps, a hairline from the front.
  - **Studio, queue item 26 (8 Dec 2026, one player, build 3c9ca40d, digest 1269339230 before and after; under load):** `m3_01_walls` 18 PASS again, plus the known server-side fit FAIL (card 0x0). The new client probe `m3_01_walls_textfit` FAILED: `PlayerGui.HiddenWallNote` was never visible on the client, even with a scratch server copy holding the note open 4 s, though the server saw it in the reader's PlayerGui. Either the BillboardGui does not reach the client in a visible state (adornee, streaming or replication), or the client check is wrong. Rework note for the creator and the card's owner; the crack stills are still owed.
  - Walls: Bellwood "Founders' store" (-2790.6, -2204.2), Saltreach "Weigher's cell" (-8626.2, -1915.8), Frostmere "Chapter lake store" (-3748.6, -6042.2). Each sits 45-60 studs off a road, and the placement test checks every keep-out list in Overworld, the landmarks and the dressing. 40, 40 and 32 parts, one steady light and one sound each.
  - Hits come from CharacterService's Whiff event only (reach, facing, 1-stud blade tip, minimum gap); no new remote. The third hit saves a discovery through `WorldService.ReadFind` (its `after` flag is now optional; the M1-03 ledger lock is unchanged). Only the opener's client opens its copy; the seal stays solid on the server for everyone else.
  - `test_walls_that_remember` 1439/0 on the real service, ReadFind and ProfileStore. Probe `tools/probes/m3_01_walls.luau` written, not yet run.
  - Owed in Studio (from the review): run the probe; a two-client check where the opener walks in unanchored and the second player is blocked by the seal, each recorded separately; screenshots of one crack from the front, left and right; confirm a character steps onto the plinth without jumping.
  - Review nits left for later: the blade tip is checked on depth only, so a swing ending on a pier can count; a Destroy then Start within one sweep would run two loops (Bootstrap never restarts it).
  - Follow-up (commit 8966672, codex): a restart can no longer run two sweep loops. A sideways and height bound on the blade tip was tried and dropped: an equipped Dao swung square at the crack ends 0.8 studs past it, so the bound would refuse fair hits. The depth check stays.
  - Creator questions: (1) other players see the seal and cannot follow the opener in. Is that the intended per-player behaviour? (2) The draught uses the existing Wind sound at volume 0.12. Want a dedicated sound? (3) The Saltreach wall sits on the Basin Cistern to Dune Ruin road, not the town road. Is the weigher's text fine there?
  - Studio (v276): `m3_01_walls` 18 checks pass. The one failure is the server-side text-fit check (card 0x0), which a server cannot measure. The note's client screenshot is owed. Front, left and right shots of the crack were taken at dusk and are blurred, so the crack is hard to read.

### M3-02 · Five easter eggs from the lore's props
- **Status:** Verified for one player (4 Dec 2026), commit d9a3611, Development v276.
- **Creator:**
- **Size:** M · **Depends on:** nothing · **Design:** `DESIGN.md` section 3 · **Template:** T2
- **What the player sees:**
  - a seventh censer stand that will not take a flame;
  - seven hooks with six cords;
  - a bell that rings flat;
  - an empty seventh bowl;
  - a seventh seat at a table.

  Each gives one short line when touched.
- **Acceptance:**
  1. Each egg sets a discovery flag and pays no Essence.
  2. Each has a fair clue somewhere else, such as a tablet line or a notice line.
  3. No line explains why the seventh vow failed.
  4. The flat bell's tone is eased, with no sudden loud start.
  5. Tests cover the five flags. The Play probe touches each egg. `PASS`.
- **Evidence:** built by an Opus builder, tests first; one review round, PASS (no blockers). The loop then fixed three of the review's points: the bell line no longer implies tuned bells on the Terrace (canon: the seventh, flat bell hangs there), the seat notice names the shrine road, and the probe always frees its player. `verify_all` SUCCESS.
  - **Note fix (8 Dec 2026, heavy.lock entry 38, verify_all SUCCESS on 4889f6ec plus the fix):** the note BillboardGui's MaxDistance was 18 studs, measured from the camera, and the camera boom stands about 11 to 16 studs back, so a reader at the prop could stand in range while the note never drew. It is now math.huge; the server sweep that closes the note (walking off or its timer) still bounds it. `test_easter_eggs` gains a check that fails on the old value (4507/1 before, 4508/0 after).
  - Eggs: flat bell on the Hermit's road below the Bell Terrace (-2992.7, -2243.6); seventh censer above the Amberfall monastery (-6621.1, -3972.3); seventh bowl on the Saltreach canyon road ledge (-8617.4, -2905.5); seventh hook at a Frostmere cord rack (-3505.5, -6699.4); seventh seat at a table on the Bamboo Shrine to Cloister road (-3972.8, -3836.8). Each has a roadside notice 450-1060 studs away as its clue (the voiced tablets are pinned by other suites, so they were left alone).
  - Each touch saves a discovery through `WorldService.ReadFind` and pays nothing; no new remote, schema 4. The bell rises from silence over 0.9 s, a half-tone flat, with a 5 s cooldown. No lights, Neon, particles or tweens. 127 parts in all, one sound.
  - `test_easter_eggs` 4077/0 on the real service, ReadFind and ProfileStore; every line is checked against a banned list (vow, because, why, fail, curse and others). Probe `tools/probes/m3_02_eggs.luau` written, not yet run.
  - Owed in Studio: run the probe; press one prompt by hand (the probe calls the service directly); screenshots of each egg and notice from its road; listen to the bell at 0.3 and to the discovery stinger that plays with it.
  - Creator questions: (1) the banner names read FLAT BELL, SEVENTH CENSER, SEVENTH BOWL, SEVENTH HOOK, SEVENTH SEAT. Right? (2) Two eggs in the Bellwood and none on the Ashen Stair (no level, clear ground there). Fine? (3) The censer embers are colour only, no light. Want a dim steady light? (4) Everyone nearby hears the bell; the line and flag are per player. Intended?
  - Studio (v276): `m3_02_eggs` PASS. All five eggs and five notices work and all five flags are set. Screenshots of every egg and notice were taken.

### M3-03 · Witness birds
- **Status:** Verified for one player (4 Dec 2026), commit 8966672, Development v276. The two-player check is still owed.
- **Creator:**
- **Size:** S · **Depends on:** nothing · **Design:** EX-31 · **Template:** T5
- **What the player sees:** six crows sit at old posts on the Bell Terrace road, in Qasr Melh and on the Ashen Stair. Each repeats half of what a dead monk once said, and pairs of halves make three short stories.
- **Acceptance:**
  1. The lines come from a fixed list, with no gore.
  2. Hearing both halves of a story sets a discovery flag.
  3. The crows run on the client and stream with their region.
  4. The Play probe hears one pair. `PASS`.
- **Evidence:** built by an Opus builder, tests first; one review round, PASS (no blockers). The builder then made the review's fixes: one Ashen Stair crow moved 360 studs from the guard posts (M1-05 plans a fight there), the bowls line now sets out all seven and fills six (canon's empty seventh bowl), Listen needs line of sight, and the probe picks an unheard story. `verify_all` SUCCESS.
  - **Two-player (11 Dec 2026, O-03 part 2, Development v580 + sync 9bba388a, two local clients, mock profiles, nothing saved):** 5 PASS. Owed to a hand: real listen prompt press.
  - Stories and crows: The Short Rope (Terrace road -2882.0, -2673.0; Ashen Stair -7850.2, -6157.4); The Seven Bowls (Qasr Melh well plaza -8872.5, -3151.0; Terrace road -3237.5, -2487.4); The Stair Roll (Ashen Stair -7915.7, -4688.2; Qasr Melh stalls -8926.3, -3037.3). The halves of each story are 1,900 to 6,000 studs apart.
  - The server raises 5-part posts with a Listen prompt (12 studs, line of sight, 0.5 s repeat guard). Hearing both halves saves the story through `WorldService.ReadFind`, pays nothing; no new remote, schema 4. The crow (11 parts), its steady idle motion, a 9 s speech bubble and an eased caw (VesperRaven slot, 0.22) run on each player's client, near the player only. Nothing flashes.
  - `test_witness_birds` 2640/0 on the real service, ReadFind, ProfileStore and client functions. Probe `tools/probes/m3_03_crows.luau` written, not yet run.
  - Owed in Studio: run the probe right after starting Play; press Listen by hand and watch the idle motion, bubble and caw on desktop and the mobile emulator (the caw clip may hold several caws); screenshots of each post from its road; a two-player check that halves are kept per player.
  - Creator questions: (1) banner names "The Short Rope", "The Seven Bowls", "The Stair Roll". Right? (2) Heard halves last only for the session; a player who logs off between halves starts that story again. Saving each half would show a discovery banner per half. Which do you want? (3) A dedicated caw sound instead of VesperRaven? (4) The crow is about 2.4 studs long so it reads at a distance. Right size? (5) Once a story is found, either crow shows both halves. Keep that?
  - Studio (v276): `m3_03_crows` PASS. Six posts; The Short Rope heard, flag set once, no Essence. All six posts were photographed. The CrowBowlsMarket post stands against a palm trunk and may overlap it.

### M3-04 · Odd corners: the kit and the first three
- **Status:** Verified for one player (4 Dec 2026), commit c59fb4d, Development v276.
- **Creator:**
- **Size:** M · **Depends on:** nothing · **Design:** EX-30 · **Template:** T1 and T2
- **What the player sees:** small strange places off the road, such as a hut where a monk teaches a goat to ring a bell, or a cellar of unlabelled bowls. Each has one puzzle and one line.
- **Acceptance:**
  1. A room kit with a part cap of 150 per room, streaming on.
  2. Three rooms, in three different regions.
  3. Each room sets a discovery flag when solved.
  4. The Play probe solves one room. `PASS`.
- **Evidence:** built by an Opus builder, tests first; one review round, PASS (no blockers). The builder then made the review's fixes: each loose bowl has its own label by position and a note says which one you carry; a restart guard like M3-01's; a repeated press is refused before the raycast; windows moved or raised so no prop can be pressed from outside; the tile line no longer claims the tile moves. `verify_all` SUCCESS.
  - **Note fix (8 Dec 2026, heavy.lock entry 38, verify_all SUCCESS on 4889f6ec plus the fix):** the note BillboardGui's MaxDistance was 20 studs, measured from the camera, and the camera boom stands about 11 to 16 studs back, so a reader at the corner could stand in range while the note never drew. It is now math.huge; the server sweep that closes the note (walking off or its timer) still bounds it. `test_odd_corners` gains a check that fails on the old value (6014/1 before, 6015/0 after).
  - Rooms: "The goat's lesson" (Forest, -3266.4, -2683.7, 72 parts): ring three bells in the order a painted board shows. "The bowl store" (AridBasin, -8565.2, -1744.6, 52 parts): set the one bowl whose width and chip match the stand's ring and notch. "The tile floor" (GoldenRavine, -6946.8, -2944.4, 52 parts): press three floor tiles in the order a painted strip shows.
  - Each room is one Atomic model under the 150-part cap, raised near players and removed 60 s after the last leaves. Presses are checked on the server (session, reach, line of sight, repeat guard); a wrong step resets quietly; progress is per player for the session. Solving saves a discovery through `WorldService.ReadFind` and pays nothing. One sound, the bell-hut chime (Bell slot, eased in). No lights, Neon, particles or tweens.
  - `test_odd_corners` 3144/0 on the real service, ReadFind and ProfileStore, including a ray from every spot outside each room's walls. Probe `tools/probes/m3_04_corners.luau` written, not yet run.
  - Owed in Studio: run the probe; walk into each room through its door (step, camera, darkness); press each prompt by hand; listen to the chime at its three pitches; screenshots from each road; mobile and two-player checks.
  - For later cards: M1-04 (salt-road bandits) and M2-06 (crew camps) should keep their fights about 100 studs from the bowl store, 62 studs off the Basin Cistern to Dune Ruin road.
  - Creator questions: (1) names "The goat's lesson", "The bowl store", "The tile floor". Right? (2) Puzzle progress lasts only for the session. Fine? (3) The rooms have no lights, only window gaps. A dim, steady light inside? (4) The bell hut and the M3-02 flat bell are on the same Hermit's road, about 500 studs apart. Fine?

### M3-05 · Odd corners: three more rooms
- **Status:** Built: Studio owed (7 Dec 2026). Owed: the Play probe (`tools/probes/m3_05_corners.luau`), a still of each room and its notice, and the two-player check.
- **Creator:** Drafted by the loop, 7 Dec 2026. Approved templates T1 and T2 unchanged: three new data rows on the M3-04 kit, with the two puzzle kinds it already has (Order and Match). No new puzzle kind, no Essence, no save change beyond the set-only discovery that `WorldService.ReadFind` already writes, no new region, no quest touched. Promoted under LOOP section 8 (D3).
- **Size:** M · **Depends on:** M3-04 (Verified) · **Design:** EX-30 · **Template:** T1 and T2
- **Files:**
  - `src/shared/OddCorners.luau`: three new rows in `Kit.Rooms` and their part builders (one function each, as `goatHut`, `bowlStore` and `tileFloor`). The kit's rules, `Kit.step` and `Kit.Page` stay as they are;
  - `src/server/Services/OddCornerService.luau`: only if a row needs a name or prop it cannot already carry; the card expects no change;
  - new `tools/test_odd_corners_second.luau` and `tools/probes/m3_05_corners.luau`;
  - `tools/test_odd_corners.luau`: only line 69, the count `#Kit.Rooms == 3`, becomes `== 6`. No other assertion in that suite is changed, and the diff goes in Evidence for the reviewer.
- **What the player sees:** three more small strange rooms off the road, each with one puzzle and one line, as the first three:
  1. **The fishers' floats** (Snowfields, on a Frostmere road): three floats hang at an ice hut's door, each with a different number of notches. A painted lintel shows the order to lift them in (Order).
  2. **The porter's tally** (Mountain Ascent, a road below the Ashen Stair guard posts): three sacks and a chalk tally on the wall. Carry the sack whose rope has as many knots as the chalk marks and set it on the weighing hook (Match).
  3. **The sandal rack** (Forest, on a road other than the Hermit's): three worn sandals and a print in the dust at the door. Set down the one that fits the print (Match).
- **Lore hook:** the road's small keepers, who left a habit behind and not a speech. Each line says what is there and nothing more. It never says why the seventh vow failed.
- **Acceptance:**
  1. Three new rows in `Kit.Rooms` with unique ids (`FisherFloats`, `PorterTally`, `SandalRack`), each in a built region (Snowfields, MountainAscent, Forest). Each room has at most 150 parts, no sound, no light, no Neon, no particle and no tween, and is raised near players and taken down after the last one leaves, as M3-04's rooms are.
  2. Each room uses only `Kind = "Order"` or `Kind = "Match"`. `Kit.step` is not edited, and the test runs all six rooms through it.
  3. Each site is level ground 40 to 80 studs off its road, with the floor flush at the door (the kit's step rule). Each is clear of every altar, landmark, POI, arena, river, dressing placement, hidden wall, egg, notice, crow post, bowl memory and odd corner, and at least 600 studs from every other room. The Mountain Ascent room is at least 300 studs from the Ashen Stair guard posts (M1-05), and the Forest room is clear of the Warden's fight ground and the cleared-ground scene. `test_odd_corners_second` re-checks every one of these against the real data.
  4. Solving a room saves its id once through `WorldService.ReadFind` and pays no Essence. A wrong step resets quietly. Progress is per player for the session. A second solve saves nothing.
  5. Each room's line is one sentence, follows antislop, contains no gore and no word on the banned list that `test_easter_eggs` and `test_odd_corners` use. No line explains why the seventh vow failed.
  6. Each prompt works only from inside its room: a ray from every spot outside each new room's walls to each prop is blocked, as `test_odd_corners` checks for the first three.
  7. A fair clue for each room sits somewhere else: a roadside notice or a line from an existing tablet, 300 studs or more away. Existing voiced tablets are not edited (other suites pin them), so clues go on new roadside notices only.
  8. Tests: `test_odd_corners_second` covers acceptance 1 to 7 on the real kit, `WorldService.ReadFind` and `ProfileStore` (a log-off after a step loses nothing already saved). `test_odd_corners` and every suite that reads `OddCorners.Rooms` (`test_bowl_memories`, `test_salt_road_bandits`) still pass with no assertion loosened. `--all` and `verify_all` SUCCESS.
  9. Play probe `tools/probes/m3_05_corners.luau`, following `m3_04_corners.luau`: for one new room, stream it in, check the part budget, solve it through the prompts' own server path with `ReadFind` swapped for a stand-in that queues no save (put back at the end), check the flag once and no Essence moved, check a wrong step resets, then restore the player's state. `PASS`.
- **Boundaries:**
  - Do not edit M3-04's three rooms, their lines or their sites.
  - Do not touch `HiddenWalls`, `EasterEggs`, `WitnessBirds` or `BowlMemories`.
  - No change to the Bell quest or any quest.
  - Do not place a room within a planned fight zone of M1-04, M1-05 or M2-06.
- **Evidence:**
  - Rooms: `FisherFloats` (Snowfields, Order, 50 parts), `PorterTally` (MountainAscent, Match, 40) and `SandalRack` (Forest, Match, 41). No sound, light, Neon, particle or tween. Each clue is a new roadside notice 300+ studs away, turned to face its road within 10 degrees.
  - `OddCornerService`: raises and takes down the three notices with their rooms (`buildNotice`, `unload`), so it changed after all. `Kit.step` and the first three rooms are untouched.
  - `test_odd_corners`: line 69 `3` to `6`. The one-per-region rule is now at most two rooms per region, since six rooms share three regions (orchestrator decision, creator may overrule). `test_bowl_memories`: `cornerCount` 3 to 6.
  - Tests: odd_corners_second 334/0, odd_corners 5972/0, bowl_memories 1610/0, salt_road_bandits 1665/0, easter_eggs 4467/0, cleared_ground 5215/0, progression runtime 193. Codex start, Sonnet review fixes (sandal text says three sandals; left stand moved off the wall). verify_all SUCCESS on a clean worktree.
  - Follow-up (canon map C21, 8 Dec): the porter's sack prompts used compass words that the room's turn reversed. They now read "Sack by the hook", "Middle sack" and "Sack at the far end" (the suite caps a prompt at 24 characters). Part names and the Match are unchanged. Landed with M3-06.

### M3-06 · Witness birds: a fourth story across the Saltreach and Frostmere
- **Status:** Verified for one player (8 Dec 2026), Development v450. Still owed: a still at each post and the two-player check.
- **Creator:** Drafted by the loop, 8 Dec 2026. Approved template T5 unchanged: one more story and two more crows on the M3-03 kit, with its rules, prompt, client crow and caw as they are. No new sound, no Essence, no save change beyond the set-only discovery that `WorldService.ReadFind` already writes, no new region, no quest touched. Promoted under LOOP section 8 (D3).
- **Size:** S · **Depends on:** M3-03 (Verified for one player) · **Design:** EX-31 · **Template:** T5
- **Files:**
  - `src/shared/WitnessBirds.luau`: one new row in `Kit.Stories` and two new rows in `Kit.Crows` (post sites, lines, stones). The kit's functions, `postRows`, `CrowRows` and `Pose` stay as they are;
  - `src/server/Services/WitnessBirdService.luau` and `src/client/Controllers/WitnessBirds.client.luau`: the card expects no change, since both loop over the kit's rows;
  - new `tools/test_witness_birds_second.luau` and `tools/probes/m3_06_crows.luau`;
  - existing suites, count lines only: `tools/test_witness_birds.luau` lines 60 and 61 (stories 3 to 4, crows 6 to 8), `tools/test_odd_corners.luau` line 472 (`crowCount == 6` to `8`) and `tools/test_bowl_memories.luau` line 236 (`crowCount == 6` to `8`). No other assertion is changed, and the diffs go in Evidence for the reviewer.
- **What the player sees:** two more crows at old posts, one beside a Saltreach road and one beside a Frostmere road. Each repeats half of what a dead monk once said. Heard together, they make one short story:
  1. **The same question** (halves `CrowCountSalt` in AridBasin and `CrowCountFrost` in Snowfields). First half: "The salt buyer asked what six chains weigh. I told him I only count them." Second half: "The grave-digger asked the same. I told him the same, and he took off his hat."
- **Lore hook:** the Salt Compact wants to price the chains and the Ossuary Chapter wants to bury what hangs on them (`story.md` 2.6). The monk answers both with a count and nothing more. It never says why the seventh vow failed, and the count stays at six.
- **Acceptance:**
  1. One new story id (`TheSameQuestion`) and two new crow ids (`CrowCountSalt`, `CrowCountFrost`), each unique, in AridBasin and Snowfields. Each post is the kit's five-part post, with no light, no Neon, no new sound and no tween.
  2. Each site is level ground 2 to 30 studs off a road and clear of every altar, landmark, POI, arena, river, dressing placement, hidden wall, egg, notice, crow post, bowl memory, odd corner and cleared-ground scene. Each is at least 300 studs from every guard in `GuardRoster` (built or planned), from the planned fight zones of M1-04 and M2-06, and from the Canyon Tomb camp. The AridBasin post is not inside Qasr Melh's streets, so it does not crowd M3-03's two market crows. `test_witness_birds_second` re-checks all of this against the real data.
  3. The two halves are at least 1,900 studs apart, as M3-03's are, so the listener walks between them.
  4. Each line is one sentence of 16 words or fewer, follows antislop, has no gore and none of the banned words that `test_witness_birds` uses. No line explains why the seventh vow failed, and neither names a sovereign.
  5. Hearing both halves saves `TheSameQuestion` once through `WorldService.ReadFind` and pays no Essence. A half heard alone saves nothing. Heard halves last for the session, as M3-03's do. A second hearing saves nothing.
  6. The crow, its speech bubble and its caw are built on the listener's client only, near that player, and stream with their region, as M3-03's are.
  7. Tests: `test_witness_birds_second` covers acceptance 1 to 6 on the real kit, `WitnessBirdService`, `WorldService.ReadFind` and `ProfileStore` (a log-off after one half loses nothing already saved). `test_witness_birds`, `test_odd_corners` and `test_bowl_memories` pass with only the count lines above changed. `--all` and `verify_all` SUCCESS.
  8. Play probe `tools/probes/m3_06_crows.luau`, following `m3_03_crows.luau`: stand at the Frostmere post, hear its half, stand at the Saltreach post, hear the other, check the flag once and no Essence moved, check a repeat saves nothing, then restore the player's state. `ReadFind` is swapped for a stand-in that queues no save and put back at the end. `PASS`.
- **Boundaries:**
  - Do not edit M3-03's three stories, six crows, lines or sites.
  - Do not edit any tablet, notice or dialogue node. The new story needs no clue elsewhere.
  - No change to `ProfileStore`, `WorldService` or any quest.
- **Evidence:**
  - **Studio, queue item 7 (8 Dec 2026, Development v450, one player, build ceeab20b):** `m3_06_crows` PASS 17 of 17 in a fresh Play once every region's terrain was written. In the first two Plays the probe stood the player on unwritten AridBasin ground, Overworld returned them to Altar_BasinCistern, and CrowCountSalt never streamed in; the probe now waits for `AllReadySeconds` first.
  - Rows: story `TheSameQuestion`; crows `CrowCountSalt` (AridBasin, place `SaltreachRoad`, 28.5 studs off the Caravan Descent road, east of Qasr Melh) and `CrowCountFrost` (Snowfields, place `FrostmereRoad`, 28.5 studs off the White Pass road). Each line is 16 words. The kit's functions, service, client and M3-03's rows are unchanged.
  - Existing suites, data and count lines only: `test_witness_birds` stories 3 to 4 and crows 6 to 8. Its `PLACES` table gains the two new places, and a `CROWS_AT` table keeps the original three at exactly two crows each and the new ones at one. `test_odd_corners:472` and `test_bowl_memories:236` change `crowCount` from 6 to 8.
  - Tests: witness_birds_second 219/0 (keep-outs include M3-05's rooms and notices, the Canyon Tomb camp, the M1-04 and M2-06 fight zones, every guard at 300 studs and Qasr Melh's streets), witness_birds 3809/0, bowl_memories 1616/0, progression runtime 193. verify_all SUCCESS on a clean worktree.
  - Codex build. Sonnet review FAIL on one gap: the keep-outs missed M3-05's notices. Fixed, then re-run.

### M3-07 · Walls that remember: the Wardens' cord store in Amberfall Ravine
- **Status:** Verified for one player (10 Dec 2026): Play probe `tools/probes/m3_07_wall.luau` 27/0 on be352d4b; stills of the notice and the wall from the road in `work/expansion/m3_07_stills/`; Development saved v558. Owed: the two-player check (O-03).
- **Creator:** Drafted by the loop, 8 Dec 2026. Approved template T2 unchanged: one new data row on the M3-01 kit, with its crack, three-hit rule, seal, room shell, one steady light, one sound and one reading. No new puzzle, no Essence, no save change beyond the set-only discovery that `WorldService.ReadFind` already writes, no new region, no quest touched. It stays Proposed for now: the three promotions D3 allows on 8 Dec went to M5-08, M3-06 and M5-09. The loop may promote it on 9 Dec. Promoted under LOOP section 8 (D3), 10 Dec 2026, the first of the day.
- **Size:** M · **Depends on:** M3-01 (Verified for one player) · **Design:** EX-12 · **Template:** T2
- **Files:**
  - `src/shared/HiddenWalls.luau`: one new row in `Kit.Walls` (its site, paints, room parts, prop and lines). The kit's shell, rules and functions stay as they are;
  - `src/server/Services/HiddenWallService.luau` and `src/client/Controllers/HiddenWalls.client.luau`: the card expects no change. The hit count reads CharacterService's existing Whiff event; CharacterService is not edited;
  - new `tools/test_walls_that_remember_amberfall.luau` and `tools/probes/m3_07_wall.luau`;
  - existing suites, count lines only: `tools/test_walls_that_remember.luau` line 54 (`#Kit.Walls == 3` to `4`), `tools/test_witness_birds.luau` line 174 and `tools/test_odd_corners.luau` line 472 (`wallCount == 3` to `4`) and `tools/test_bowl_memories.luau` line 235 (`wallCount == 3` to `4`). No other assertion is changed, and the diffs go in Evidence for the reviewer.
- **What the player sees:** a thin crack in a stone wall beside an Amberfall Ravine road, showing from one angle. Three hits open a small store, as in the Bellwood, the Saltreach and Frostmere. Inside, a rack of cords from the Wardens' sister house holds one reading:
  - Title: "Wardens' cord rack".
  - "Six bell cords hang oiled and coiled. The sister house rang them every dawn."
  - "The seventh peg holds a loop of grey twine, never oiled."
  - "A margin note: ring the six. A quiet bell is not a bell at rest."
- **Lore hook:** the Bell Wardens want the bells kept ringing (`CANON_MAP.md` 1.4), and no Warden has spoken yet (gap G8). This is their first voice, a record of a habit and a belief, with no speech and no hero. It never says why the seventh vow failed, and it says nothing about what resting the six does.
- **Acceptance:**
  1. A new row `AmberfallHiddenRoom` in `Kit.Walls` in region GoldenRavine (display name "Amberfall Ravine" in any text), with a unique id that doubles as its discovery id. Shell and room together stay at 60 parts or fewer, with one steady light (the candle) and one sound (the kit's draught). No Neon, particle or tween.
  2. The site is level ground 45 to 60 studs off an Amberfall road, the front facing it, and 290 or more studs from any altar. It is clear of every landmark, POI, arena, river, dressing placement, egg, notice, crow post, bowl memory, odd corner, cleared-ground scene and other hidden wall (120 studs), and at least 300 studs from the Wardens' cliff monastery landmark footprint, the planned guards in `GuardRoster` and any crew camp site in `RobberCrews`. `test_walls_that_remember_amberfall` re-checks every one of these against the real data, and a ray from every spot outside the walls to the prop is blocked.
  3. Hits are counted on the server from the Whiff event only. Three hits open the wall for the player who struck it, and it stays open for that player. Other players see the seal, as in M3-01.
  4. Opening the wall saves its id once through `WorldService.ReadFind` and pays no Essence. A second opening saves nothing.
  5. The reading is the three lines above (final wording may change under test). Each is one sentence, follows antislop, has no gore and none of the banned words that `test_walls_that_remember` uses. No line explains why the seventh vow failed, none names a sovereign, and none says whether the six may be rested or what follows.
  6. A fair clue sits somewhere else: a roadside notice 300 studs or more away (a new notice; existing voiced tablets are not edited).
  7. Tests: `test_walls_that_remember_amberfall` covers acceptance 1 to 6 on the real kit, `HiddenWallService`, `WorldService.ReadFind` and `ProfileStore` (a log-off after two hits loses nothing already saved; hits do not carry across a rejoin, as in M3-01). The four suites above pass with only their count lines changed. `--all` and `verify_all` SUCCESS.
  8. Play probe `tools/probes/m3_07_wall.luau`, following `m3_01_walls.luau`: stream the wall in, check the part budget, send three Whiff-equivalent hits through the service's own path with `ReadFind` swapped for a stand-in that queues no save (put back at the end), check the wall opens, the flag is set once and no Essence moved, then restore the player's state. `PASS`.
- **Boundaries:**
  - Do not edit M3-01's three walls, their rooms, lines or sites.
  - Do not touch `CharacterService`, `CombatSettings`, `InputMap` or any combat file.
  - Do not touch `EasterEggs`, `WitnessBirds`, `OddCorners` or `BowlMemories`.
  - No change to the Bell quest or any quest.
- **Evidence:** (10 Dec 2026, expansion loop; Opus build, two Sonnet reviews PASS, `verify_all` SUCCESS on f3679d91 plus the card in a clean worktree, heavy.lock m307v)
  - Row `AmberfallHiddenRoom` at (-6648.0, -3807.2), yaw -107.42, 58.5 studs off the G4_FarSide>G4_NorthRim road with the front facing it; 53 parts (24 shell, 29 room: a seven-peg rail, six oiled coils, the grey twine loop, bench, ledger, oil jar, one candle). One light, the kit's draught, nothing Neon, no particles or tweens. Nearest keep-outs: altar 1280, monastery box 448, landmark 496, planned guard CliffBellRinger 564, crew camp 2097, egg 167, encounter Go05_A 191.
  - Reading: title "Wardens' cord rack"; "Six bell cords hang oiled and coiled, rung each dawn by the sister house."; "The seventh peg holds a loop of grey twine, never oiled."; "A margin note reads: ring the six, since a quiet bell is not a bell at rest." Lines 1 and 3 were rewritten as one sentence each (accepted by the orchestrator, 10 Dec).
  - Dressing keep-out: no spot 45 to 60 studs off an Amberfall road is 120 studs from grass and trees, so the suite requires no dressing on the plinth plus a 4-stud gap instead (4.9 to Tree_0010; accepted by the orchestrator, 10 Dec). Rays from 11,551 outside spots to the rack are all blocked.
  - Acceptance 6 (orchestrator ruling, 10 Dec, option A): the draught alone is not a fair clue at Amberfall, where the falls' roar carries 300 studs. A row may carry an optional `Clue`, nil for M3-01's three walls (pinned by a test: no notice, same parts, one prompt). `HiddenWallService` builds the notice from the row, so the card's "expects no change" line for the service was relaxed by the orchestrator. The notice (four parts, a "Wardens' notice" board) stands 44 studs off the same G4 road, 380 studs before the wall: "Spare cords for the Wardens' bells are kept up this road, where the stone breathes cold." Anyone may read it; it saves and pays nothing. Service diff 86/13 (the part loop moved into `addParts`; the note sweep measures from the part the note opened on, the same for the walls).
  - Tests: `test_walls_that_remember_amberfall` 1288/0 (0/2 before the row, 796/2 before the clue); count lines only in `test_walls_that_remember` (plus its REGIONS row for GoldenRavine), `test_witness_birds`, `test_odd_corners`, `test_bowl_memories`; those and seven neighbours pass.

---

## Milestone 4: the Twin Sentinels

*Decision D9 (3 Dec): the court goes on the reserved Forest site, the fight opens after Shen, and the existing rewards are kept. The cards follow the ranked list in [../twins-audit-codex.md](../twins-audit-codex.md) (Codex, 3 Dec 2026). Today players cannot reach the Twins: the cutover removed the gate and marks the encounter inactive (`src/shared/Overworld.luau:277-283`, `:1739-1763`). Both fighters have mapped models, published clips (59 for Zhao, 45 for the Iron Ox) and working pair logic.*

**Rules for every card in this milestone:**
- The ids `GeneralZhao`, `IronBull` and `TwinSentinels`, and the legacy alias, never change.
- Shen's barrier (`Overworld.Barrier`, `Gate_AshColosseum`), Shen's lake, the lobby arrival and the corridor cutover stay as they are. `test_shen_integration` and `test_shen_lake` show no diff and pass. If shared boss code changes, Shen's reset and victory are played again in Studio.
- The other four archived bosses stay inactive.
- Each card needs the two-player Play check, recorded apart from the single-player one.
- Kept as they are today (D9): the survivor's full restore and the Iron and Lightning exchange after the first fall; the clear's rewards; Iron Oath armor as the Ox's share; and the mastery and ore paid for Zhao's fall even when the attempt then fails (`outputs/post-f26-step6-2026-10-26/README.md`, "Bull weapon mastery"). The creator can change any of these on a card.
  - Studio (v276): `m3_04_corners` PASS three times in one Play, solving each room in turn, with the wrong-step reset, one flag each and no Essence. All three rooms were photographed from their roads.

### M4-01 · The court on the reserved Forest site
- **Status:** Verified for one player (4 Dec 2026), commit 4e73cb6, Development v286. Still owed: the two-player check, a Studio replay of Shen's reset and victory (shared boss code changed), the AR02 meshes, and the creator's answer on the fight box size.
- **Creator:**
- **Size:** L · **Depends on:** nothing · **Design:** audit rank 1, decision D9
- **Files:**
  - `src/shared/Overworld.luau` (the reserved site and the cutover loop);
  - `src/server/Services/BossArenas.luau`, `src/server/Services/WorldService.luau` (gate registration) and `src/shared/Objectives.luau`;
  - the court's dressing;
  - the Twins' lines in `tools/test_overworld_data.luau` (304 to 318 today) and `tools/test_cutover.luau`;
  - new `tools/test_twins_court.luau`.
- **What the player sees:** after Shen falls, a new objective points to a broken processional court in the Bellwood. Its gate opens for players who have beaten Shen. Before that it stays shut and gives one line of lore.
- **Acceptance:**
  1. Survey the ground at the reserved site (`-1900, 150, -3100`; the height 150 is a placeholder). The court, gate, entry, both spawn points and the return points use the surveyed height, which goes in Evidence.
  2. Only `TwinSentinels` becomes active. Its gate, trigger, bounds and both spawn points are registered together, and the arena is checked ready before anyone is let in.
  3. The server admits a player only if `world.bosses.GrandmasterShen` is set. The client cannot open the gate.
  4. The court fits both fighters (the Ox stands 16 studs off Zhao), the 50-stud charge path and the camera boom. Nothing decorative stands in a fight lane, and lunges that end near each wall are tested, reusing the `test_twins_monastery` checks that still apply.
  5. The objective appears only after Shen's defeat, and a clue to the route stands at a real entrance.
  6. In `test_overworld_data` and `test_cutover`, only the Twins' lines change. The checks on Shen's barrier and on the other four archived bosses stay as they are and pass.
  7. The court does not overlap the Bellwood temple work. Check the landmark layout and `outputs/claude-open-world-2026-11-14/handoff/CLAUDE_BELLWOOD_REPLACEMENT_HANDOFF.md` first. If it would overlap, stop, message the original session, and let the creator choose.
  8. The court follows the AR02 brief (`outputs/visual-audit-2026-11-05/production/prompts/AR02_TWINSENTINELS_ARENA.md`) at the larger arena scale the creator asked for. Any new mesh is built by Opus with `blender-director`, under the heavy-job lock.
  9. Play probe: a profile with Shen's flag walks from the nearest altar to the gate and enters, and both Twins spawn. A profile without the flag is refused. `PASS`.
- **Boundaries:**
  - Do not restart the retired monastery builder. Use its layout only as a reference, and keep terrain ownership local (audit section 5).
  - The old summit gate stays unregistered.
- **Evidence:**
  - **Two-player (11 Dec 2026, O-03 part 2, Development v580 + sync 9bba388a, two local clients, mock profiles, nothing saved):** 7 PASS. Owed to a hand: gate prompt and walk from the altar.
  - **Overlap (acceptance 7):** none. The court, forecourt and way stand 1,346 studs from the Bellwood terrain box, 2,534 from the colossal temple and 2,382 from its gate towers. No altar, node, POI, encounter or miniboss sits on the site. The Bellwood session confirmed it has no work there.
  - **Survey (acceptance 1), done offline from the terrain code:** ground at the centre 177.5 (123.9 to 207.0 across 200 x 200). The court floor is at 179. The west side is built up over a valley falling to about 55, with pads that blend out over 150 studs (arena) and 120 (forecourt). The clue-to-gate way is level within 1 stud.
  - **Design:**
    - The court gate lives in a new `World.CourtGates`, so Shen's lake stays the only fog gate. A lookup fallback on `World.FogGates` still finds the court gate by id, while iterating `FogGates` yields only Shen's.
    - Admission is checked on the server against `world.bosses.GrandmasterShen` on every path: the prompt, the Interact key, the trigger and the pull-in. Flagged players waiting in the forecourt (the Muster box) go in together on one press; unflagged ones stay outside and are never targeted. `SetBossTargets` keeps both Twins' Allowed lists equal.
    - Before Shen the bronze door stays shut and shows one line: "The gate is barred from the far side. Scratched under the bar: not until Shen has fallen." The lore line comes from the real refusal, so a knocked-out player sees none.
    - With no fight running, anyone inside the grounds is put back at the gate; during a fight, a non-fighter is ejected. Two gate cheeks close the corridor beside the door.
    - The objective "Challenge the Twin Sentinels" appears after Shen and names the walk from the Bamboo Shrine, the nearest altar by walking route (1,284 studs, against 1,886 from the Gateway Glade).
    - The Twins strike from the court floor (Y 182) through a one-line change each in AIService and BossAttackService, applied only when the gate is a court.
    - Dressing uses primitives and the existing `Ruin_Pillar` kit part; every solid piece stands 8 or more studs outside the fight box.
  - **Fight box 200 x 200, not AR02's 240 x 280:** the protected `test_combat_presentation` allows at most 9 fill lights of range 60, which light about 206 studs square.
  - **Tests:** `test_twins_court` 119/0 (it failed on HEAD first), `test_overworld_data` 5,072 and `test_cutover` 537 (Twins lines only), `--all` 79/0. Protected suites pass with no diff. `verify_all` SUCCESS.
  - **Two test lines outside the card's list (LOOP section 4, check 3):**
    - `test_vesperhold_massing`: its whole-world terrain checksum covers the court; the court pads change ground only inside x -2160..-1640, z -3360..-2720. Re-baselined from 177236126.8703 to 177238547.2966, with a comment.
    - `test_weather_composition`: the lake fill-light check assumed Shen's lake was the only live arena. It now counts only the lights inside Shen's arena, and still requires the lake's full set in place.
  - **Review:** round 1 FAIL: a second flagged player could never join (the door moved only the presser). Fixed with the forecourt pull-in, plus the probe's altar walk, the lore line from the real refusal and the corridor. Round 2 PASS.
  - **Studio (v286):** `m4_01_court` 22/22 PASS for one player. The court reports ready; the player walked 21 legs from the Bamboo Shrine to the gate in 58 s with no stalls; without Shen's flag the gate is refused and nothing spawns; placed inside with no fight the player is put back at the gate; with the flag the gate opens and both Twins spawn on the court floor, sized for the same party. No console errors beyond the baseline.
  - **For the creator:**
    1. Keep the 200 x 200 fight box, or raise the fill-light budget (a protected test) for AR02's 240 x 280?
    2. Is the route right: from the Bamboo Shrine, with the clue at (-1790, 179, -2766)? The reviewer notes the clue stands at the north end of the way, off the shrine route.
    3. Are the two lore lines right ("The gate is barred from the far side. Scratched under the bar: not until Shen has fallen." and "The court is still settling. Try the gate again shortly.")?
    4. Victors are put outside the gate and cannot re-enter. Fine?
    5. Any flagged player standing in the forecourt is pulled in when the gate opens, as on Shen's approach. Fine?
  - **Owed:** the two-player check (two flagged players enter together and the Twins scale for two; an unflagged friend stays out); a Studio replay of Shen's reset and victory; a visual check of the west embankment (fill up to 73.6 studs) and of the clue from the route; the AR02 meshes for domes, arcades and statues (Opus with `blender-director`, under the heavy lock).

### M4-02 · Both kill orders, wipe and retry
- **Status:** Verified for one player (4 Dec 2026), commit d88e386, Development v287. Still owed: the two-player check (items 1, 3 and 5), a Studio replay of Shen's reset and victory, and the overhead-tag fix in the UI session's `DuoBars`.
- **Creator:**
- **Size:** M · **Depends on:** M4-01 · **Design:** audit rank 2
- **Files:**
  - `BossDuo`, `AIService`, `WorldService` and `BossEffects`, only where a check fails;
  - `tools/test_boss_runtime.py` (add cases, remove none);
  - the Twins probe in `tools/qa/`, rewired to the new gate.
- **What the player sees:** the fight plays the same whichever Twin falls first, and after a wipe it can be tried again at once, with no stuck gate, bar, fighter or hazard.
- **Acceptance:**
  1. Zhao first and Ox first: the survivor takes the oath once, fully restored, and the second fall completes the fight once.
  2. Two falls at almost the same moment complete the fight once, with no oath.
  3. A wipe resets both fighters and cancels their tactics, motion and pending waves. A retry from the same client works.
  4. A player outside the court is kept out, and a late player stays outside.
  5. In a two-player fight, one player's death leaves the fight running for the other.
  6. After a disconnect or a stream-out, the fighters and their bars are still correct. The audit's guess that the overhead tag can point at an old root is checked, and the result recorded.
  7. After cleanup, the court holds no leftover parts, sounds or connections from the fight. The counts before and after go in Evidence.
  8. Tests cover items 1 to 5. The two-player Play check covers items 1, 3 and 5.
- **Evidence:**
  - **Two-player (11 Dec 2026, O-03 part 2, Development v580 + sync 9bba388a, two local clients, mock profiles, nothing saved):** 10 PASS. Owed to a hand: second fall completes once and pays each; real deaths and real blows; overhead tag after a stream out on a second client.
  - **Tests first:** `test_twins_orders` (new, 79/0) and 15 appended checks in `test_boss_runtime.py` (nothing removed). On HEAD only one case failed, in both orders: a Twin that fell while its partner was under a killing deathblow swore the oath, and the oath's full restore cleared the partner's pending KO, so the dying Twin came back at full health.
  - **Fix:** `BossDuo.luau:33-36` adds `executed(id)`, the same test CombatRules uses when a deathblow ends. The survivor of such a fall swears nothing, and its own KO completes the fight once. AIService, WorldService and BossEffects are unchanged, and the party-scale code is untouched. Shen has one member, so the branch never runs for him.
  - **Covered offline:** both kill orders (one oath, full restore, one completion, repeated KO events pay nothing twice); two falls in one step and a fall during an execution (no oath); a wipe (no reward; both Twins, their attacks, the pending wave and the handoff gone) and a same-client retry with fresh Twins at base health for the new roster; unflagged, distant and late players kept out; one death of two leaves the fight running and both Twins rescale; a disconnect behaves the same. `--all` 80/0. Protected suites pass with no diff (`test_boss_runtime` only gains lines).
  - **Review:** PASS in one round.
  - **Studio (v287):** `m4_02_orders` PASS for one player: Zhao first and Ox first each swear one oath with a full restore; three seeded wipes end the fight with one reset and no victory; the same client re-enters with fresh Twins on new root parts; the double fall swears no oath. The first run failed one count because the Amberfall falls' roar, built by the landmark builder during Play, was counted as a fight leftover; the probe now leaves world ambience under `Map_Overworld` out.
  - **Counts (acceptance 7):** before the first fight: 49 parts, 0 sounds and 0 emitters in the grounds, 0 sounds in the Workspace, 0 Twin bodies, no handoff. During: 81 parts, 2 Twin bodies, 2 pair members, handoff open. After the last cleanup: 49 parts, 0 sounds, 0 emitters, 0 Workspace sounds, 0 bodies, no handoff. Roblox cannot count script connections, so the probe counts the server's fight registrations instead.
  - **Acceptance 6 (overhead tag): the audit's guess is right.** The bars stay correct after a stream-out or disconnect, but `DuoBars.luau:117` attaches the overhead tag to the Twin's root once and never re-attaches it. When the Twin streams back in on a new root part, the tag stays on the old one and disappears for the rest of the fight. `DuoBars` is a UI-session file, so the loop did not edit it. **Hand-off for the UI session:** right after line 117, add `if row.Tag and entity.Root and row.Tag.Adornee ~= entity.Root then row.Tag.Adornee = entity.Root end`.
  - **For the creator:** when both Twins are executed close together, the finish camera does not play (`AIService.luau:1572-1576` still counts the executed partner as standing). HEAD behaved the same. Want the camera? It is a one-line change.
  - **Owed:** the two-player check (both orders with the clear paid once to each player, a wipe of two and a retry, one death leaving the fight running, both Twins sized for two, the tag on a second client after a stream-out); a Studio replay of Shen's reset and victory.

### M4-03 · Move reads that match the server
- **Status:** Verified for one player (4 Dec 2026), commit 0bbe95a, Development v288. Still owed: the creator's look at the spear capture (`work/m4_03/lightning_spear_twins_court.mp4`) and the three questions below.
- **Creator:**
- **Size:** M · **Depends on:** M4-01 · **Design:** audit rank 3
- **Files:**
  - `src/client/Controllers/BossEffects.luau`;
  - the Twins' cases in `tools/test_boss_presentation.luau` and `tools/test_iron_bull.luau` (add cases, remove none).
- **What the player sees:** each charge shows its full lane, and the hammer's shockwave shows its full reach as it travels.
- **Acceptance:**
  1. Iron Charge (50 studs) and Thunder Quickstep (35 studs) draw lanes that match the server's segment check. The Colossal Hammer wave draws its full 65-stud radius as it travels. The shared ring keeps its 30-stud cap for every other boss.
  2. Zhao's light-swing lead, and the overlap of one Twin's pulse with the other's melee, are measured in the court before anything changes. The numbers go in Evidence.
  3. A capture shows Lightning Spear's three deflect beats (0.8, 1.5 and 2.2 s) can be read with the Ox in frame.
  4. `test_combat_*` show no diff and pass. Nothing flashes, and `test_photosensitivity` passes.
  5. Play probe: each special plays once in the court, and the probe finds its lane or wave. `PASS`.
- **Boundaries:** a timing change is scoped to the Twins' looks and moves, and needs the creator's approval written on this card.
- **Evidence:**
  - **What was wrong:** the server strikes Iron Charge and Thunder Quickstep at anyone within 5 studs of the line from where the Twin stood to where its target stood at windup (`BossAttackService` strike, `segmentHit(..., 5)`). The client drew a ring capped at 30 studs on the target. Colossal Hammer's wave already ran its full 65 from the Ox, but its warning was a 30-stud ring on the target.
  - **Fix (client only, no timing change):** `BossEffects.luau` looks the Twins' specials up by move id in `BossAttackCatalog`, so a Twin under the oath keeps the inherited reads. A charge draws a lane 10 studs wide over the struck segment, 5 studs past each end, with a fill that reaches the far end at impact. Both hold their transparency, so nothing flashes. The hammer's warning is centred on the Ox at 65. Every other boss keeps the 30-stud ring cap, Shen's included.
  - **Tests first:** `test_iron_bull` +25 and `test_boss_presentation` +9, appended only, through a new helper (`tools/boss_effects_scene.luau`) that runs the real BossEffects. 23 failed on HEAD. Now 74/0 and 339/0; `test_photosensitivity` 259/0; `test_combat_*`, `test_shen_*`, `test_boss_*`, `test_progression_*` and `test_perilous_guard` pass with no diff. `--all` 80/0. Review PASS; `verify_all` SUCCESS.
  - **Studio (v288), `m4_03_reads` PASS for one player:** each special played once in the court. Thunder Quickstep's segment was 24.67 studs and the client drew a lane 10.00 wide and 34.67 long; Iron Charge's 43.19 drew 10.00 by 53.19. The server struck the player at each lane's far end. The hammer's wave and warning share the Ox as centre, radius 65 at speed 26, and every wave piece the client drew reached 65.0.
  - **Measured before any change (acceptance 2), a 40 s free fight:**
    - Zhao's light-swing lead: 45 swings, 0.159 to 0.192 s, median 0.159 (planned 0.150, 0.150, 0.183 for his three lights). The Ox's: 19 swings, 0.176 to 0.326 s, median 0.226 (planned 0.217, 0.167, 0.317). Shen has a 0.25 s override; the Twins have none.
    - Pulses against partner melee: 28 perilous pulses (Zhao 19, the Ox 9) against 71 partner melee impacts. Distance to the nearest pulse: median 0.808 s, min 0.026 s. 38 of the 71 land within the pair's 0.9 s gap, and 14 land while the hammer's wave is still travelling. The closest were the Ox's swings 0.03 to 0.37 s from Zhao's Lightning Spear beats.
  - **Spear capture (acceptance 3):** the beats land at 0.800, 1.500 and 2.200 s. A client log showed all three warnings with Zhao and the Ox both on screen, the Ox 6 to 8 studs from Zhao. The video is in `work/m4_03/` for the creator to judge readability. The first take is blurred by the title screen's depth of field, which a probe player never leaves.
  - **For the creator:**
    1. Zhao's light lead is 0.16 s, below Shen's 0.25. With the Ox's melee often within 0.4 s of a spear beat, raise the Twins' light lead to 0.25? That is a timing change and needs your approval.
    2. Lightning Spear is struck by the same 5-stud line but still draws a 30-stud ring on the target and 15-stud rings on Zhao. Give it a lane too?
    3. A charge runs to wherever the target stood, not its listed 35 or 50 studs: one free-fight lane was 111 studs long. Cap the charge at its listed distance? That changes reach and needs your approval.
  - **Known:** the server sends no cancel for a charge, so a staggered Twin's lane stays up until its impact time, as the old ring did.

### M4-04 · Rewards and old profiles in both kill orders
- **Status:** Verified for one player (4 Dec 2026), commit 1438d68, probe fix in the records commit; Development v288 (no script change, nothing new to save). Still owed: the two creator questions below.
- **Creator:**
- **Size:** M · **Depends on:** M4-02 · **Design:** audit rank 4, decision D9
- **Files:** `tools/test_boss_rewards.luau` and `tools/test_boss_runtime.py` (add cases, remove none); reward code only where a test finds a fault.
- **What the player sees:** whichever Twin falls first, the clear pays as it always has, and returning players keep what they earned before the court moved.
- **Acceptance:**
  1. The first full clear pays once per profile in either kill order: one sovereign, one remembrance, 4,000 Essence and the usual first-boss materials.
  2. A wipe after Zhao falls pays his mastery and ore, as today. A later clear still pays the clear once.
  3. Iron Oath armor still needs the pair's defeat flag, 3,600 Essence and two Starfall Shards.
  4. A migrated profile with the legacy alias and a spent token keeps its claims and cannot claim twice.
  5. Thunderfall's Salt Caravan cache listing is unchanged.
  6. `test_profile_integrity`, `test_persistence_migration` and `test_progression_*` show no diff and pass. Schema version 4 is unchanged.
  7. Play probe: two test profiles clear the fight, one in each order, and each gets the clear once. `PASS`.
- **Evidence:**
  - **Payout as traced (no fault, no src change):**
    - **The clear:** 4,000 Essence (`BossRoster.luau:56`, Zhao's 1,000 hp × 4), banked by `endFight` through `RecordBossDefeat` (`ProfileStore.luau:939-966`). It pays on the first defeat only: one remembrance, the pair's flag, 8 Spirit Iron Ore, 4 Starfall Shards, 2 Dragonite Cores and one gem. The gem rotates with the number of bosses beaten; after Shen it is the Celestial Lightning gem.
    - **Kill credit:** 250 mastery and 1 ore for whoever fells Zhao (`WorldService.luau:1363-1365`). The Ox pays none.
    - **Iron Oath:** the pair's flag, 3,600 Essence and 2 Starfall Shards (`ArmorRules.luau:30-32`).
    - **Salt Caravan:** pays Thunderfall only (`ArsenalCatalog.luau:41`).
    - **Legacy alias:** `AshPagodaGeneral` → `TwinSentinels` (`ArsenalCatalog.luau:85`).
  - **Tests:** `test_boss_rewards` +95 checks (append only), driving the real BossDuo, AIService, WorldService and ProfileStore.
    - **Kill orders:** Zhao first and Ox first, each in both subscriber orders, pay the clear and Zhao's kill credit once.
    - **No double pay:** a repeated KO, a repeated defeat and a replayed record pay nothing.
    - **Wipes:** a wipe after Zhao falls pays his credit and no clear; a wipe after the Ox falls pays nothing; a retry pays the clear once.
    - **Also covered:** the double fall, two players, Iron Oath's limits, migrated profiles (spent and unspent token) and the Salt Caravan claim and reload.
    - **Results:** on HEAD no case showed a fault. 255/0; the protected suites pass with no diff; `--all` 80/0. Review: no reward fault found, one blocking probe fix. `verify_all` SUCCESS.
    - **Count (4 Dec, O-06):** the 255 holds. `test_boss_rewards` prints two totals: the top-level block (160) and the M4-04 block (95). `lune_compat` shows only the last line, so the audit saw 95. With the six C-02 checks (67dbf0a), the M4-04 block now prints 101, so the file runs 261.
  - **Studio, `m4_04_rewards` PASS for one player:**
    - **How it ran:** Studio's in-memory mock only. The probe pointed the save engine at test profiles and deep-compared the real profile afterwards: unchanged.
    - **Profile A, Zhao first:** one clear with 4,000 Essence and the materials, one kill credit, a replayed record paid nothing, and the victor was refused at the gate.
    - **Profile B:** Zhao fell, then a wipe: his credit, no clear. The retry, Ox first, paid the clear once.
    - **Profile C, migrated with a spent token:** the token stayed spent, with no forge before or after, and a replayed record paid nothing.
    - **Probe fixes along the way:** the first run failed one check that read Zhao's kill credit straight after the blow, before WorldService had handled the KO. The check now waits up to 6 s. Review fixes: the autosave stamp is left out of the compare, and the session is restored before the engine swap.
  - **For the creator:**
    1. Zhao's kill credit (250 mastery, 1 ore) pays every attempt where he falls, so repeated Zhao-first wipes repeat it. Keep, or pay once per clear?
    2. Old Ash Pagoda profiles keep their token and spent flag, but the old defeat flag does not count as the pair's (`BossArmaments.luau:13` says defeat records are re-keyed; no code does). So such a profile needs a court clear for Iron Oath and the sovereign count. That first clear pays the full first-defeat reward again: 4,000 Essence, 4 shards and 8 ore, plus Zhao's kill ore. Keep that, or re-key the old flag (no second pay, Iron Oath open at once)?

### M4-05 · Entrance, oath and the pair's clue
- **Status:** Verified for one player (4 Dec 2026), commit db3a01d, Development v289. Still owed: a look at Zhao's Intro in the entry shot (V1), the bars and overhead-tag capture (UI session), the two-player check, and the creator questions below.
- **Creator:**
- **Size:** M · **Depends on:** M4-02, M4-03 · **Design:** audit ranks 5 to 7
- **Files:**
  - `src/client/Controllers/EncounterHandoffController.luau`, `src/client/Controllers/BossMusic.luau` and the Twins' sound bindings;
  - `src/shared/NarrativeCatalog.luau` for the clue;
  - clip work under `tools/animation/`, only where a check finds a gap.
- **What the player sees:** the two fighters are framed together at the start, and the Ox strikes his maul on his shield. Iron and lightning each have their own sound. A carved line near the court hints at the oath they share.
- **Acceptance:**
  1. The entrance frames both fighters and plays Zhao's `Intro` and `IntroReady` clips, which today's cue never asks for. The shield strike leads, taken from the end of the Ox's transform clip or a new clip cut from it. This is the lead's default for the audit's fifth question; a voiced line is a later creator call.
  2. The fight uses the exact full title. The two named bars and the Ox's overhead tag can be read at fight distance, shown by a capture.
  3. Iron and lightning moves have different sounds, tied to their cues: project sounds, or new ElevenLabs sounds inside the included credits after a usage check.
  4. In play, check Zhao's face at intro distance and his grip at contact, and the Ox's outline and weapon contact at full speed, the turns, the oath change and both death holds. Add clips only where a check finds a gap.
  5. Zhao's clip exporter rewrites the shared animation registry from his own ledger. After any run, the Ox's and Shen's entries are restored and checked.
  6. One clue to the shared oath stands near the court, on a tablet or a notice line, and the codex reveals the pair after the first earned clear. Existing sovereign, reward and ending keys are unchanged.
  7. Nothing flashes, and fades are eased.
  8. The two-player Play check covers the entrance and the oath change.
- **Boundaries:**
  - The title card, the bars and the overhead tag are UI-session files (`InterfaceController`, `BossHud`, `DuoBars`). Hand those changes off.
  - Models are rebuilt by Opus only.
- **Evidence:**
  - **Two-player (11 Dec 2026, O-03 part 2, Development v580 + sync 9bba388a, two local clients, mock profiles, nothing saved):** 0 PASS, 4 FAIL (both clients see the entrance clips; both clients camera frames the pair in the entry shot; both clients see the oath change; both clients oath shot frames the survivor). Owed to a hand: sounds heard by both players and an outsider hearing none.
  - **Rework note (O-03, for the creator):** neither client logged the entrance clips or the oath change, and both camera-framing checks failed, although each client sampled the shot (311 and 387 frames). The one-player run at v289 saw the clips. Cause found (orchestrator check, 11 Dec): the harness never passed either client's title, and the title holds the camera and lighting while it lives; both clients still had it up at M5-02, which runs after M4-05. Not a game fault. Part 2 now passes the opening on both clients first and checks it; the rerun is owed.
  - **Studio, queue item 26 (8 Dec 2026, one player, build 3c9ca40d, digest 1269339230 before and after; under load):** `m4_05_entrance` 32 PASS. A per-frame trace over the 2.4 s shot plus 1 s shows Zhao moved 9.16 studs in total and the Ox 9.32. The biggest step was a 1.5 to 2.9 stud vertical settle on the first frame (+0.022 s), unanchored, in Recovery, with no attack. The probe's MEASURE of 95.35 studs (98.9 earlier) is an artefact: it waits up to 12 s for the hand-off window to close, so it counts the fight's first moves. The hold works. The client watcher saw Zhao's Intro: every later clip is stamped from it.
  - **Built (db3a01d):**
    - **Entrance:** the shot frames both Twins (`BossCinematics.pairFrame`). Zhao plays `Intro`, then `IntroReady` when control returns. The Ox plays his Transform clip from 1.1 s, starting 0.78 s in, so the maul meets the shield at 1.4 s with an AnvilHammer clang. No new clip was needed.
    - **Sounds:** each element has its own project sounds, tied to each warning's impact time. Lightning: a NovaCharge riser, a NovaInk crack and a light whoosh. Iron: AnvilHammer, then a heavy impact and Stone. A cancel, reset or player leaving silences them.
    - **The clue:** an `OathTablet` on the west guard plinth, with no collision. It reads: "Two names were cut into this stone, and one oath beneath them: what the first lays down, the second takes up."
    - **Codex:** the pair is revealed only after the clear flag.
    - **Registry guard:** `tools/animation/registry_guard.py` keeps the Ox's and Shen's entries whenever Zhao's exporter runs (168 bound; the file is byte-identical).
    - **Unchanged:** Shen's entrance.
  - **Tests:** `test_twins_entrance` is new (174/0; it failed on HEAD). `--all` 81/0; the protected suites pass with no diff. Review PASS. `verify_all` SUCCESS.
  - **Studio (v289), `m4_05_entrance` PASS for one player:**
    - **Codex:** the pair is unbound on a fresh profile and after Shen, and named after a seeded first clear.
    - **Tablet:** there is one, carrying the line, decorative and unlit, 32 studs from the gate.
    - **Entry cue:** it lists both Twins, Zhao first, under the exact title "The Twin Sentinels: Zhao and the Iron Ox". The shot lasts 2.4 s, and the three clips are bound.
    - **Specials:** every special warned with its element.
    - **Client log:**
      - The Ox's Transform, the AnvilHammer clang and Zhao's IntroReady all played.
      - Lightning Spear gave one riser and three cracks, and every Zhao special used only lightning keys. Every Ox special used only iron keys.
      - Iron Charge's impact sounds came 1.56 s after its clang (expected 1.50), and Colossal Hammer's 1.86 s after (expected 1.80).
    - **Stills:** in V2 the carving is legible and unlit; in V3 it reads as part of the empty plinth from the approach.
  - **Not seen:** the client watcher never logged Zhao's `Intro`. Zhao's model streamed in with the clip already started, so the watcher connected late; the server shows the clip bound. The entry video is in `work/m4_05/twins_entrance_v1.mp4`. The probe also measured the Twins moving 98.9 studs during the 2.4 s shot, although the server holds them. Both need a look.
  - **For the creator:**
    1. Is the carving's wording right?
    2. Should the codex reveal the pair after any clear, or only an earned one? Today it follows the clear flag.
    3. The lightning sounds are stand-ins, since the project has no thunder sound. A real thunderclap needs an ElevenLabs sound (within the credits) and your upload.

---

## Milestone 5: small things between fights

The loop drafted these three cards on 4 December 2026 under `LOOP.md` section 8, because every Ready card waited on the Blocked M1-03. Each uses an approved template unchanged and touches nothing on the creator-only list, so the loop promoted them to Ready itself (D3, the first three of the day). The creator may still `Hold` or `Drop` any of them.

### M5-01 · Cleared ground at the Warden's graves
- **Status:** Verified for one player (4 Dec 2026), commit 047d19d, Development v290. The two-player check (a player without the flag beside one with it) is still owed.
- **Creator:**
- **Size:** S · **Depends on:** nothing · **Design:** EX-36 · **Template:** T5
- **What the player sees:** once you have beaten the Hollow-Bell Warden, his arena in the Bellwood graves is quiet for you: a lit censer on a stone, a monk kneeling at the grave line, a porter resting on his pack. A player who has not beaten him sees the arena as it was.
- **Acceptance:**
  1. The scene shows only for a player whose session holds the Warden's existing defeat flag. The server tells that player's client without a save change (schema 4 stays).
  2. It is built on the client, streams with the Forest region and stays under 60 parts, with at most one steady light. Nothing flashes.
  3. It never blocks the arena floor, the Warden's spawn or another player's fight with him.
  4. Tests cover the flag gate and the part cap. The Play probe sees the scene on a test profile that holds the flag, and not on one without it. `PASS`.
- **Evidence:** built by an Opus builder, tests first (`test_cleared_ground` failed on the missing module, then 5215/0). One review round, PASS (no blockers); the loop fixed one probe nit (it now puts the player's KO protection back as it was). `verify_all` SUCCESS; `--all` 82/0.
  - **Two-player (11 Dec 2026, O-03 part 2, Development v580 + sync 9bba388a, two local clients, mock profiles, nothing saved):** 5 PASS. Owed to a hand: fight with the warden untouched.
  - New: `src/shared/ClearedGround.luau` (scene data and gate), `src/client/Controllers/ClearedGround.client.luau` (LocalScript, builds near the player, twice a second). `WorldService` publishes `AsuraGuardsCleared`, a read-only mirror of the session's guard flags, from `publish()` and after each reward outcome. Nothing new is saved; schema 4.
  - The scene sits at the grave field's edge, at (-3073.9, -2089.9): censer, kneeling monk and resting porter, 30.6 to 35.3 studs from the Warden's spawn. No corner comes within 27 studs (his held ground is 25). Mobile cap: 43 parts, 1 steady PointLight (no shadows), 1 thin Smoke, 0 sounds, 1 LocalScript; every part anchored, no collision, query or touch.
  - Studio (Development v290): three scripts synced by guarded patch (two created, one patched; hashes match the working files). The first Play hung before the profile loaded, with no errors; a restarted Play loaded in 43 s. `m5_01_cleared` PASS (17 checks): the attribute follows the flag both ways, terrain under each group within 1.2 studs, every group outside the fight, nothing on the server, flag restored. A client watcher saw the scene built (43 parts, 1 light at 1.2, 1 smoke, 0 solid, 0 query), the log line `[ClearedGround] shown HollowBellWarden`, and the scene removed when the flag went.
  - Looked at in a still: the three figures sit on the ground at the field's edge, lit by the ember, clear of the graves. They are plain blocks, so they read as shapes at a distance rather than as a monk and a porter.
  - **For the creator:** (1) the Warden still respawns for a player who has beaten him, so the quiet scene sits beside a living Warden. Keep that, or keep him away for cleared players? (2) The figures are plain Parts. Want them modelled (an Opus Blender task) or kept simple? (3) Found while building, not changed: the Bell Terrace altar's dressing puts three retaining walls (`Set_TerraceCourt_08`, `_10`, `_11`) 4.5 to 16 studs from the Warden's spawn, inside his held ground. Intended?

### M5-02 · A hearth scene: Lin and Gao after the first sovereign
- **Status:** Verified for one player (4 Dec 2026), commit 7b75d6b, Development v291. Still owed: a live skip by key and by tap, stills of both bubbles, and the two-player check (a second player sees nothing).
- **Creator:**
- **Size:** S · **Depends on:** nothing · **Design:** EX-23 · **Template:** T5
- **What the player sees:** after the first sovereign falls, Lin and Gao talk once by the fire where they stand. They disagree about the six in a few short lines. The scene lasts under 45 seconds and can be skipped.
- **Acceptance:**
  1. It triggers from an existing sovereign defeat flag and plays once per player. Its "seen" mark is a set-only discovery through `WorldService.ReadFind` that pays nothing.
  2. It runs on that player's client; players nearby see nothing. It uses speech bubbles near the two NPCs, not a file the UI session owns.
  3. The lines come from a fixed list, follow antislop, and change no dialogue node, choice or quest outcome.
  4. Any key or tap skips it. Nothing flashes.
  5. Tests cover the trigger gate, the length cap and the skip. The Play probe sees it trigger once. `PASS`.
- **Evidence:** built by an Opus builder, tests first. Review round 1 FAIL on two blockers: the scene could fire, save as seen and be skipped by the click that dismisses the title screen; and lines 1 to 3 called the fallen sovereign "the disciple", which does not fit Shen. Round 2 PASS. `test_hearth_scene` 372/0, `--all` 83/0, `verify_all` SUCCESS.
  - **Two-player (11 Dec 2026, O-03 part 2, Development v580 + sync 9bba388a, two local clients, mock profiles, nothing saved):** 4 PASS. Owed to a hand: skip by key or tap.
  - New: `src/shared/HearthScene.luau` (lines, timing, gate, skip rule) and `src/client/Controllers/HearthScene.client.luau` (LocalScript). `WorldService` adds a step to its once-a-second sweep. No remote; no dialogue node, choice or quest outcome changed.
  - The gate is on the server: any sovereign flag, no boss fight, within 24 studs of Lin or Gao for 2 s, after the player has walked 6 flat studs from where the session was first seen (the server gets no title signal, and a player under the title cannot move). It then saves the `ByTheFire` discovery through `ReadFind` (pays nothing, schema 4) and only after a "Read" sets `AsuraHearthScene`. The client also waits until the title gui is gone.
  - The lines: Lin, "A chain has gone slack. I lit incense for the one who wore it." Gao, "Light it for the Emissary. That one would have killed them." Lin, "I keep incense for all six. Each had a name before your chains." Gao, "And I forged the links that held them. I heard each one pull." Lin, "Then you heard them suffer, and you still call the chains a mercy." Gao, "They kept the Abyss shut. I never asked the chains to be kind." Lin, "Then why do you still listen for them at night?" Gao, "Because the others are still pulling, Lin. Your incense will not hold them." 41.6 s in all.
  - Mobile cap: 0 parts, 0 sounds, 1 LocalScript, 2 BillboardGuis (plus at most two local markers if a speaker has not streamed in).
  - Studio (Development v291): three scripts synced by guarded patch (hashes match). `m5_02_hearth` PASS (7 checks, ReadFind stood in, so no save was queued): no scene while not begun, without a flag, or when seen; marked once and told to the client beside Lin; nothing on the promenade; all restored. With the title closed on the client, a watcher saw `[HearthScene] played LinGao`, the eight lines one bubble at a time (Lin, Gao, alternating), and `[HearthScene] done` 41.7 s later with both bubbles removed.
  - Not checked live: the skip (the client plays once per session, so a replay needs a fresh Play; the suite covers it), and readable stills of the bubbles (the one still taken was blocked by a pillar and the Colosseum panel).
  - **For the creator:** (1) the scene starts about 2 s after the player walks up to Lin or Gao. Fine, or wait longer? (2) It is marked seen when it starts, so a skipped or interrupted scene never replays. Want a replay instead? (3) The discovery banner "BY THE FIRE · Discovered" and its stinger play as the scene opens (the banner is the UI session's). Keep, or ask the UI session to hide this one?

### M5-03 · Bowl Memories: three cracked bowls
- **Status:** Verified for one player (4 Dec 2026), commit 84c0d6e, Development v292. Still owed: a still of each bowl from its road, a press of each prompt by hand, and the mobile and two-player checks.
- **Creator:**
- **Size:** S · **Depends on:** nothing · **Design:** EX-32, held to T1 · **Template:** T1
- **What the player sees:** a cracked offering bowl at three old sites, in three regions. Touching one gives a single line: one person and one fact about them.
- **Acceptance:**
  1. One data row per bowl with a unique id, each placed inside a built region, off the fight zones planned for M1-04 and M2-06 and clear of every keep-out list.
  2. Reading saves a discovery through `WorldService.ReadFind`. Any Essence follows the tablet rule, once per player.
  3. The lines are fixed, have no gore, and never explain why the seventh vow failed.
  4. EX-32's ten-second played memory is left out: T1 is a one-line reading.
  5. Tests cover the three ids and flags. The Play probe reads one bowl. `PASS`.
- **Evidence:** built by an Opus builder, tests first (`test_bowl_memories` failed on the missing service, then 1480/0). One review round, PASS (no blockers); the loop then fixed two nits: Ren's line now names the Cliff Monastery and a plain bell cord (canon has no "cliff house" or "falls bell"), and the start-up require sits inside the pcall. `--all` 84/0, `verify_all` SUCCESS.
  - **Readability note (11 Dec 2026, O-04 run, Development v580 + origin ea4f1e27):** from the nearest point of its road (39 studs, clear sight line), the Deng bowl and its post read dark on dark rock and are hard to pick out (`work/expansion/o04_stills/m503_deng_from_road.jpg`; Ren and Yun read clearly in `m503_ren_from_road.jpg` and `m503_yun_from_road.jpg`). A note for the card's owner, not a fail: a lighter post, a cord colour, or a pale stone under the bowl would lift it.
  - **Note fix (8 Dec 2026, heavy.lock entry 38, verify_all SUCCESS on 4889f6ec plus the fix):** the note BillboardGui's MaxDistance was 18 studs, measured from the camera, and the camera boom stands about 11 to 16 studs back, so a reader at the bowl could stand in range while the note never drew. It is now math.huge; the server sweep that closes the note (walking off or its timer) still bounds it. `test_bowl_memories` gains a check that fails on the old value (1634/1 before, 1635/0 after).
  - Bowls (the Bellwood and the Saltreach were left out: the most crowded, and M1-04 and M2-06 plan fights there):
    - `BowlMemoryRen`, "Bowl on the monastery road", GoldenRavine (-6258.0, 301.6, -3351.0), 37.8 studs off the road: "Brother Ren of the Cliff Monastery kept a spare bell cord coiled in this bowl."
    - `BowlMemoryYun`, "Bowl on the White Pass road", Snowfields (-4342.5, 686.8, -6982.1), 43.9 studs off the road: "Sister Yun of the Ossuary Chapter dropped a pebble in this bowl for every grave she dug."
    - `BowlMemoryDeng`, "Bowl on the stair road", MountainAscent (-7551.2, 984.9, -6562.6), 38.0 studs off the road: "Deng, a Compact porter, left a pinch of salt in this bowl each time he climbed the stair."
  - New: `src/shared/BowlMemories.luau`, `src/server/Services/BowlMemoryService.luau`, and `src/server/BowlMemories.server.luau`, a start-up Script that waits for the server's ready attribute, so Bootstrap (another session's) stays untouched. Raised near players once the region is written, removed after. The prompt is checked on the server (session, reach, 0.3 s repeat guard, line of sight); the line goes to that player's PlayerGui only. No new remote; schema 4.
  - Mobile cap: 8, 10 and 8 parts (26 in all), 0 sounds, no lights, Neon, particles or tweens, 1 Script.
  - Studio (Development v292): three scripts created by guarded patch (hashes match). `m5_03_bowls` first run: Ren and Deng passed, Yun failed "raised near the player". The Overworld's safety had returned the player to the Snow Refuge altar ("stood over unwritten ground") because the Snowfields terrain was not yet written (region ready at 97.6 s). A manual stand raised Yun in 0.5 s on terrain within 1 stud of its floor, and a second run once every region was ready passed 41 checks with no failure (stand-in ReadFind, no save queued, Discoveries restored). A still of Deng's post shows it on the ground at the stair road; the player's avatar hid the bowl.
  - **For the creator:** (1) the card allowed Essence by the tablet rule; the bowls pay nothing. Should each pay once? (2) Move the start-up Script into Bootstrap when its owner allows? (3) Are the names (Brother Ren, Sister Yun, Deng), their groups and the titles right? (4) Should EX-32's ten-second played memory become its own later card?

### M5-04 · The Warden stays down for those who beat him
- **Status:** Verified for one player (4 Dec 2026), commit f7af544, Development v296. Still owed: a still of the risen Warden beside the quiet scene, and the two-player check (one cleared, one not).
- **Creator:** D11
- **Size:** M · **Depends on:** M5-01 · **Design:** D11 · **Template:** none (creator-approved change to an existing foe)
- **What the player sees:** after you beat the Hollow-Bell Warden, resting at an altar no longer brings him back for you. His graves hold only the quiet scene. If a friend who has not beaten him comes, he rises for them, and you can stand with them and help, as a summoned helper does.
- **Acceptance:**
  1. The server does not raise or respawn the Warden while every player near his arena already holds his defeat flag. Resting at an altar still brings back ordinary foes.
  2. When a player without the flag is near, he rises for that player as today. He does not start a fight with a player who holds the flag, but such a player may join a fight already under way. That player earns no second reward; the kill pays as M2-03's party rules already do.
  3. Nothing else changes: other foes, the guard roster, the two knots, the threat marks, the default reward (D7), save schema 4, and the party-scale code in `AIService`.
  4. Tests cover the gate with every mix of players near: none cleared, all cleared, mixed, and a cleared player who joins a fight already under way. The Play probe shows him absent for a cleared player after a rest and present for one without the flag. `PASS`.
- **Evidence:** built by an Opus builder, tests first (`test_warden_stays_down` failed on the missing gate, then 103/0). The Warden's row carries `StaysDown = { Near = 150, Settle = 200 }`; `AIService` holds his spawn while no standing player without the flag is within 150 studs, spares flag holders as new foes outside a fight, and takes him down once no such player is within 200 and his foe is not one; a rest puts him down instead of resetting him. `WorldService` hands over the live session's flag check. `RespawnRegion`, the reward paths and the party-scale code are unchanged; despawning him fires no KO, reward or boss event. One review round, PASS; the loop fixed two findings: a failed rise (a rig error) no longer leaves his spawn stuck, and the probe restores the player before anything that can throw. A new case covers the failed rise: 107/0. Not taken: caching the flag lookup in `perceive` (a few table reads). Known edge: a flag holder whose session has not loaded yet counts as uncleared, so he can stand for about a second after they join near him. `verify_all` SUCCESS.
- **Studio (Development v296, 4 Dec):** `m5_04_warden` PASS, 12 checks, the player anchored 30 studs from his post with every region written. With the flag, a region respawn leaves him absent for 5 s while the Forest's ordinary foes return; without it he rises at his post within the sweep's second and a region respawn keeps him; with the flag again he goes down. The flag and the player were restored, and the Warden stayed down after, as the gate says for a player at the altar. No new console error.
- **Questions for the creator:** (1) Are 150 studs (he rises) and 200 (he goes down) right? He stands well before his 40-stud sight reaches anyone. (2) A cleared helper sees the quiet scene (M5-01) beside the risen Warden while helping a friend. Is that fine? (3) He vanishes mid-fight once the friend without the flag has gone (left, or moved past 200 studs), as a Souls boss resets when the host dies. Is that right?

### M5-05 · Bowls pay once
- **Status:** Built: Studio owed (the Play probe's +60 once on a test store; the M5-03 probe stubs ReadFind, so it needs a paid variant) (creator decision D12, 4 Dec 2026)
- **Creator:** D12
- **Size:** S · **Depends on:** M5-03 · **Design:** D12 · **Template:** T1 (the tablet rule)
- **What the player sees:** the first reading of each cracked bowl pays 60 Essence, as a tablet pays on its first reading. Later readings pay nothing.
- **Acceptance:**
  1. The payment goes through the same path a tablet's first reading uses, once per player per bowl, and is saved with the discovery in one step: never paid twice, never a discovery without its payment.
  2. A player who read a bowl before this card is not paid later.
  3. Tests cover the first reading, a repeat, a rejoin and a failed save. The Play probe sees +60 once on a test store. `PASS`.
- **Evidence (4 Dec, codex-worker build, orchestrator fixes):**
  - `ProfileStore.RecordDiscovery` takes an optional Essence and pays it through the tablet rule (`ProgressionRules.discover`) over `world.discoveries`, in the same transaction as the flag. A flag already saved pays nothing, so bowls read before this card are never paid later. Schema 4 unchanged.
  - New `WorldService.ReadPaidFind` queues that save; the find joins the live set, and `publish` shows the banked Essence, only after the save confirms. `ReadFind` is byte-identical, so the six suites that pin "ReadFind pays nothing" are untouched. `BowlMemoryService` calls `ReadPaidFind(player.UserId, bowl.Id, Kit.Essence)`; `Kit.Essence = 60`.
  - Test first: the new section of `test_bowl_memories` failed 14 before the change; first reading, repeat, rejoin on a fresh store, a legacy flag and a refused save then retry all pass: 1502/0 (1492 before). `test_transaction_semantics` 62/0 (58 before): a lost reply, no second pay and the balance cap.
  - Other suites: damage share 72, grave robbers 1545, easter eggs 4147, hearth 372, odd corners 3165, walls 1462, witness birds 2682. verify_all: every suite passes except one landmark-layout check that fails on another session's uncommitted registry merge.
  - A Sonnet review found nothing blocking: rapid touches cannot pay twice (the store run is ordered and the flag is checked inside it), and the two Essence views stay in step. Low notes: a known discovery still writes a revision, as before this card; a refused save shows the line without the pay and retries on the next touch; bowls count in `world.discoveries`, not the Lore milestone, as before.

### M5-06 · A real monk and porter at the Warden's graves
- **Status:** Built: Studio owed (4 Dec 2026). The Blender pass is done, by Opus under the heavy lock. Reuse check: nothing fitted, so the meshes are new, made by the project's own script with no third-party sources. There are nine game sub-meshes, 1.2k to 14.1k tris each, with 2048 maps and no decimation. The porter had a fix pass: continuous wrists, rolled cuffs and jointed hands; thin woven-straw sandals with cords; soft stubble; a wrapped collar and a cloth sash. Orchestrator review: all three figures are ready. Matched Blender stills (before and after, day and dusk) and notes are in `outputs/expansion/m5_06/`. Small faults left, seen only in close-ups: a faint bake seam on the porter's left hand, hard-edged brows, and the monk's shoulder seam. Owed: the creator's upload, the client-side swap (the probe now reports `parts 10`; update the `test_cleared_ground` rows), Studio stills and a Play probe.
- **Creator:** D13
- **Size:** L · **Depends on:** M5-01 · **Design:** D13 · **Template:** none (creator-approved art)
- **What the player sees:** the kneeling monk and the resting porter of M5-01's quiet scene are proper figures, robed and posed, in the game's art style, instead of stacks of blocks. The censer gets a matching model.
- **Acceptance:**
  1. First check what the project already has: a monk or porter mesh, a rig or a pose clip that can be reused. Reuse comes before a new build.
  2. Any new model is built only by Opus, with `blender-director` and `blender-modeler` and the specialists they route to, under `work/vesperhold-claude/heavy.lock`. Every source is CC0, CC-BY (credited) or MIT; no Meshy and no Creator Store. Each upload sub-mesh stays under 18 to 20 thousand triangles, with 2048 maps, never decimated.
  3. The scene keeps its rules: client-side, no collision, query or touch, at most one steady light, nothing flashes, and the same gate and place.
  4. Matched stills of the scene before and after, from the probe's spot, by day and at dusk. The Play probe still passes. `PASS`.

### M5-07 · Cleared ground at the Canyon Tomb
- **Status:** Built: Studio owed (7 Dec 2026). Owed: the Play probe (`tools/probes/m5_07_cleared_tomb.luau`, with its client snippet), stills at day and dusk, a look at the kneel, and the two-player check.
- **Creator:** Drafted by the loop, 7 Dec 2026. Approved template T5 unchanged, and the same pattern M5-01 shipped: one new scene row for `ClearedGround`, shown to a player whose session already holds an existing guard flag. It saves nothing, changes no fight, no reward and no quest. Promoted under LOOP section 8 (D3).
- **Size:** S · **Depends on:** M5-01 (Verified), M1-03 (Verified) · **Design:** EX-36 · **Template:** T5
- **Files:**
  - `src/shared/ClearedGround.luau`: one new row in `Kit.Scenes`, with new figure rows if the existing ones do not fit. The rows stay plain Parts, as M5-01's are (M5-06 may replace them later);
  - `src/client/Controllers/ClearedGround.client.luau` and `WorldService`'s `AsuraGuardsCleared` mirror: the card expects no change, because the controller already loops `Kit.Scenes` and the mirror already carries every guard flag;
  - new `tools/test_cleared_ground_tomb.luau` and `tools/probes/m5_07_cleared_tomb.luau`;
  - `tools/test_cleared_ground.luau`: only line 50, the count `#Kit.Scenes == 1`, becomes `== 2`. No other assertion is changed, and the diff goes in Evidence for the reviewer.
- **What the player sees:** once you have beaten the grave-robber captain at the Canyon Tomb, the camp is quiet for you. A lit censer stands on a flat stone, a Chapter gravedigger kneels at the edge of the camp with a folded cloth, and a spade leans against a post. A player who has not beaten him sees the camp as it was.
- **Lore hook:** the Chapter buries and does not ring. After the diggers are gone, someone from the Chapter comes to set the ground right.
- **Acceptance:**
  1. A new scene `TombCamp` with `Flag = "GraveRobberCaptain"`, `Guard = "GraveRobberCaptain"` and `Region = "AridBasin"`. It shows only for a player whose session holds that existing flag. Nothing new is saved (schema 4).
  2. It is built on that player's client, near the player only, once the region's ground is written. It stays at or under 60 parts (`Kit.MaxParts`) with at most one steady light (`Kit.MaxLights`), and has no sound, no flash and no motion.
  3. It never blocks or crowds the fight or the camp: every part is non-solid and unhit by rays and touches, stands outside the captain's held ground plus 2 studs, and is clear of the diggers' homes, the opened grave, the ledger page, the robbed-bowl prompt of M1-06, the camp's dressing (`GraveRobberCamp`), the road and the Canyon Tomb forecourt.
  4. Every figure sits on the written ground within 1.5 studs, as `test_cleared_ground` checks for M5-01.
  5. The scene is gone, and the camp reads as before, for a player without the flag.
  6. Tests: `test_cleared_ground_tomb` covers the flag gate (the real `WorldService` mirror and the real controller code), the part and light caps, the ground, the keep-outs above and the "not shown without the flag" case. `test_cleared_ground`, `test_grave_robbers` and `test_road_story_ledger` still pass with no assertion loosened.
  7. Play probe `tools/probes/m5_07_cleared_tomb.luau`, following `m5_01_cleared.luau`: with the flag put on the live session, the client builds the scene (part count, one light, nothing solid); with it taken off, the scene is removed; the flag is restored as it was. A still from the probe's spot, by day and at dusk. `PASS`.
- **Boundaries:**
  - No change to the captain, the diggers, the reward, the ledger page or the M1-06 quest.
  - Do not edit `GraveRobberCamp` or any camp part. The scene is a separate client-side set.
  - Do not touch `HollowBellWarden`'s scene row.
- **Evidence:**
  - **Built:** codex started it, and a Sonnet builder finished it after codex hit its usage limit.
    - The builder restored the strict road check (road weight under 0.01), which codex had loosened to 0.5.
    - The site moved to a level shelf at (-9080.6, -3940.7), yaw 155, 71.8 studs from the captain. The old site sat on a 4.4-stud slope.
  - **Kneel:** the gravedigger kneels like the M5-01 monk. Every limb is a box turned about X only, with its ends on its joints. Knees, shins and boots sit at the sink depth.
  - **Scene:** `TombCamp`, flag `GraveRobberCaptain`, client only. Nothing new is saved. The camp, the ledger and the M1-06 bowl prompt are untouched.
  - **Cost:** 35 parts (censer 8, digger 22, spade 5), one steady light, no sound or particles. Every part is anchored, with collide, query and touch off.
  - **Tests:**
    - `test_cleared_ground_tomb` 3679/0 (red 6/4 with the row out), `test_cleared_ground` 5215/0, `test_bowl_memories` 1601/0.
    - grave_robbers 1545, road_story_ledger 320, progression runtime 193.
    - `verify_all` SUCCESS on a clean worktree.
  - **Edits outside the card's allowed list:** `test_bowl_memories` `clearedCount` 1 to 2 (it keeps the bowls out of both scenes). This is a count update, not a loosened check.
  - **Review (Sonnet; codex was out):** PASS, no must-fix.
    - Nit taken: the stale "one scene so far" label.
    - Nits left: `ClearedGround` uses `if script` instead of the `hasScript` pcall. The probe's server PASS covers only the flag mirror; the client snippet carries the scene checks.

### M5-08 · Bowl Memories: the played memory
- **Status:** Verified for one player (8 Dec 2026), Development v450. Still owed: a still of the figure beside a bowl and the two-player check (the other player sees nothing).
- **Creator:** Drafted by the loop, 7 Dec 2026. Approved template T5 unchanged, and it pays nothing of its own. The creator's question 4 on M5-03 was answered by O-D18 (the played memory becomes a low-priority card), and M5-05 is committed, so the card sits on top of it. Promoted under LOOP section 8 (D3), 8 Dec 2026.
- **Size:** S · **Depends on:** M5-03 (Verified for one player). It shares `BowlMemoryService.luau` with M5-05 (committed) and needs nothing from M5-05's payment · **Design:** EX-32 · **Template:** T5
- **Files:**
  - new `src/shared/BowlMemoryScenes.luau` (the three scenes' lines, timing, skip rule and caps; engine-free);
  - new `src/client/Controllers/BowlMemoryScene.client.luau`, a LocalScript that plays the scene on that player's client;
  - `src/server/Services/BowlMemoryService.luau`: in `onTouch`, after `showNote` and before the return, when `ReadPaidFind` answered `"Read"`, set one read-only player attribute `AsuraBowlMemory` to the bowl id. Nothing else in the file changes: not the payout, the saved flag, the repeat guard or the note card. The attribute name lives in `BowlMemoryScenes.luau`;
  - new `tools/test_bowl_memory_scenes.luau` and `tools/probes/m5_08_memory.luau`.
- **What the player sees:** read one of the three cracked bowls (Ren, Yun or Deng) and, once, a pale outline of that person kneels beside the bowl and says three short lines. The scene lasts about ten seconds and any key or tap skips it. Then it fades.
- **Lore hook:** the bowls keep one small habit of one person. The played memory shows the habit being done, nothing more.
- **Acceptance:**
  1. It plays only for the player who just made the first reading of that bowl (the server's "Read" outcome from `WorldService.ReadPaidFind`). A "Known" reading plays nothing. It adds no payment of its own (M5-05's 60 Essence is unchanged) and saves nothing new (schema 4). The client plays each bowl's scene at most once per session.
  2. The three scenes have a fixed line list each (three lines, 12 words or fewer a line), follow antislop, contain no gore and never explain why the seventh vow failed. The whole scene lasts 10 seconds or less, and a test sums the timings.
  3. It runs on that player's client alone: other players nearby see nothing. It uses speech bubbles and a figure of at most 20 plain Parts, partly transparent, with no light, no sound, no particle, no flash and no limb motion (the figure holds one posed shape). It is taken down on skip, on completion and when the player moves 60 studs away. The figure kneels at least 2.5 studs from the prompt part and off the line between the prompt and the camera side of the road. Its speech bubbles sit above its head, not over the note card (`BowlMemoryNote`, 2.5 studs above the bowl). The note card is not touched.
  4. It never blocks the bowl's prompt or any path: every part is non-solid and unhit by rays and touches, and sits on the written ground.
  5. Any key or tap skips it, with a short grace for a key already held as it begins (as M5-02).
  6. Tests: `test_bowl_memory_scenes` covers the first-read gate (real `BowlMemoryService` and `WorldService.ReadPaidFind` on a test profile; a refused save that returns "Read" a second time plays no second scene), the "Known plays nothing" case, the line and time caps, the part cap and the skip rule. `test_bowl_memories` still passes with no assertion loosened.
  7. Play probe `tools/probes/m5_08_memory.luau`, following `m5_03_bowls.luau`: with `ReadPaidFind` swapped for a stand-in that queues no save and answers "Read" then "Known" (put back at the end), read one bowl, see the scene play and end on its own, read it again and see nothing, and check no Essence moved. A still of the figure beside the bowl. `PASS`.
- **Boundaries:**
  - Do not change what a bowl pays, which M5-05 owns. Do not edit `BowlMemories.luau`'s lines or sites.
  - No dialogue node, choice or quest flag is touched.
  - Do not move the start-up Script (`BowlMemories.server.luau`) into `Bootstrap`.
  - Do not edit `WorldService.ReadPaidFind`, `ProfileStore.RecordDiscovery` or `Kit.Essence`. `test_bowl_memories` keeps every assertion; M5-08 adds no site.
  - A player who read a bowl before M5-08 lands gets "Known" and never sees that bowl's scene. Accepted; say so in Evidence.
- **Evidence:**
  - **Studio, queue item 7 (8 Dec 2026, Development v450, one player, build ceeab20b):** `m5_08_memory` server PASS (Read once and only the reader signalled, Known on the repeat with no scene id, no Essence moved, everything restored) and its client snippet PASS (one figure, three lines, natural teardown, no second playback). No still was taken.
  - New: `BowlMemoryScenes.luau` (three scenes of three lines: Ren winds the spare cord, Yun drops a pebble from the dug earth, Deng leaves a pinch of salt; 9.7 s in all, skip grace 0.75 s as in M5-02), `BowlMemoryScene.client.luau` (plays once per bowl per session on that client only; torn down on skip, completion, 60 studs and respawn). Both are mapped in `default.project.json`.
  - `BowlMemoryService`: one top-level `require` and one line after `showNote` that sets `AsuraBowlMemory` when `ReadPaidFind` answers "Read". Payout, flag, repeat guard and note are unchanged.
  - `test_bowl_memories`: harness only (a substitution for the new require and `SetAttribute` on the fake player); no assertion changed, 1616/0. `test_bowl_memory_scenes` 154/0, progression runtime 193. verify_all SUCCESS on a clean worktree.
  - Players who read a bowl before this card get "Known" and never see that bowl's scene (accepted on the card). Codex build, Sonnet review PASS.

### M5-09 · Cleared ground at the Bell Terrace: a bell hanging still
- **Status:** Built: Studio owed (8 Dec 2026). Owed: the Play probe `tools/probes/m5_09_terrace_bell.luau`, the day and dusk stills, and the two-player check.
- **Creator:** Drafted by the loop, 8 Dec 2026. Approved template T5 unchanged, and the same pattern M5-01 and M5-07 shipped: one new scene row for `ClearedGround`, shown to a player whose session already holds an existing guard flag (`HollowBellWarden`). It saves nothing, changes no fight, no reward and no quest. Promoted under LOOP section 8 (D3).
- **Size:** S · **Depends on:** M5-01 (Verified for one player) · **Design:** EX-36, canon gap G2 · **Template:** T5
- **Files:**
  - `src/shared/ClearedGround.luau`: one new row in `Kit.Scenes` (`TerraceBell`, flag `HollowBellWarden`) and its part rows. The rows stay plain Parts, as M5-01's and M5-07's are;
  - `src/client/Controllers/ClearedGround.client.luau` and `WorldService`'s `AsuraGuardsCleared` mirror: the card expects no change, because the controller already loops `Kit.Scenes` and the mirror already carries the Warden's flag;
  - new `tools/test_cleared_ground_bell.luau` and `tools/probes/m5_09_terrace_bell.luau`;
  - existing suites, count lines only: `tools/test_cleared_ground.luau` line 50 (`#Kit.Scenes == 2` to `3`, and its label) and `tools/test_bowl_memories.luau` line 236 (`clearedCount == 2` to `3`). No other assertion is changed, and the diffs go in Evidence for the reviewer.
- **What the player sees:** once you have beaten the Hollow-Bell Warden, a bell hangs still from a timber frame at the edge of the Terrace road, its rope tied up to the frame and no clapper swinging. It has no prompt and no text, and it makes no sound. A player who has not beaten him sees the road as it was.
- **Lore hook:** the Wardens kept bells ringing, and the Warden kept ringing after the bells were silenced for the dead. Once his hands are still, the bell on the Terrace hangs still too. The scene never says which bell it is, and the flat-bell egg on the Hermit's road is not echoed (canon C15).
- **Acceptance:**
  1. A new scene `TerraceBell` with `Flag = "HollowBellWarden"`, `Guard = "HollowBellWarden"` and `Region = "Forest"`. It shows only for a player whose session holds that existing flag. Nothing new is saved (schema 4).
  2. It is built on that player's client, near the player only, once the Forest's ground is written. It stays at 45 parts or fewer (the cap is `Kit.MaxParts`, 60) with no light, no sound, no smoke, no flash and no motion: the bell is posed at rest and its rope is tied up.
  3. Its site is level ground at the Terrace road's edge, 40 to 140 studs from the Terrace altar (-3000, 140, -2000), clear of the Warden's held ground plus 2 studs (the existing scene's `Fight` rule), and clear of the Warden's own scene (`WardenGraves`, 20 studs), the Terrace altar and its pavilion, the Hermit's road and hut, the flat-bell egg, every notice, crow post, hidden wall, bowl memory, odd corner and the planned cracked-bell captain's ground (`GuardRoster`, "The Bell Terrace road"). `test_cleared_ground_bell` re-checks each against the real data.
  4. Every part is non-solid and unhit by rays and touches, so no one is blocked and no prompt is shadowed. Every footing sits on the written ground within 1.5 studs, as `test_cleared_ground` checks for M5-01.
  5. The bell is not taken for a second flat bell: no tone, no tilt that reads as a crack, and nothing carved or written on it. Its colour is aged dark bronze with no green patina (creator, on the Bellwood bells).
  6. The scene is gone, and the road reads as before, for a player without the flag.
  7. Tests: `test_cleared_ground_bell` covers the flag gate (the real `WorldService` mirror and the real controller code), the part cap, no light and no sound, the ground, the keep-outs above and the "not shown without the flag" case. `test_cleared_ground`, `test_cleared_ground_tomb` and `test_bowl_memories` pass with only the count lines above changed. `--all` and `verify_all` SUCCESS.
  8. Play probe `tools/probes/m5_09_terrace_bell.luau`, following `m5_07_cleared_tomb.luau` and `m5_01_cleared.luau`: with the flag put on the live session, the client builds the scene (part count, no light, nothing solid); with it taken off, the scene is removed; the flag is restored as it was. A still from the probe's spot, by day and at dusk. `PASS`.
- **Boundaries:**
  - Do not edit `WardenGraves`'s row or figures (M5-06 will replace them), the Warden, his reward, M5-04's gate or any Terrace landmark.
  - Do not touch `TombCamp`'s row.
  - No sound is added, and no text appears on or near the bell.
  - If the builder finds an existing bell prop at the Terrace, it leaves that prop alone and moves the scene's site.
- **Evidence:**
  - **Built:** codex-worker (8 Dec), in a clean worktree from de4ab752. `TerraceBell` is a 39-part scene of plain Parts, on level ground about 108 studs from the Terrace altar: two timber posts and a beam on footings, a bell of stacked cylinders with a 16-box rim hanging at rest from an iron hanger, a still clapper, and the rope run along the beam and down a post with three wraps and a knot. Aged dark bronze, no green. The client controller and the `AsuraGuardsCleared` mirror needed no change.
  - **Tests:** the new `test_cleared_ground_bell` failed 4 of 11 checks before the scene existed, then 434/0. `test_cleared_ground` 5,217/0, `test_cleared_ground_tomb` 3,679/0, `test_bowl_memories` 1,631/0, `test_warden_stays_down` 111/0, `test_witness_birds` 3,841/0, `test_odd_corners` 6,008/0. verify_all SUCCESS on the clean worktree (heavy.lock taken in the queue order, 06:13 to 06:19).
  - **Count lines changed (only these):** `test_cleared_ground.luau:50` `check("two scenes so far", #Kit.Scenes == 2, ...)` to `check("three scenes so far", #Kit.Scenes == 3, ...)`; `test_bowl_memories.luau:236` `clearedCount == 2` to `clearedCount == 3`.
  - **Review (Sonnet):** PASS. Every acceptance item and keep-out is read from the real data. Nits left for the Studio still: the bell's sound bow disc sits 0.3 studs above the rim, so from below it reads slightly lidded; the clapper ball hangs 0.3 below the rim.

## Creator decisions

On 3 December 2026 the creator answered D1 to D9: "I agree with the lead's suggestion for all of them." Options and reasons are in `DESIGN.md` section 9. New questions go in new rows.

| # | Decision | Lead's recommendation | Creator |
|---|---|---|---|
| D1 | Mini-boss progress: vow beads, pillar shards, or neither | Vow beads, counted from the existing mini-boss flags | Agreed, 3 Dec. Bonus numbers set the same day: +6 health and +3 posture per four beads, six steps at most (M1-09) |
| D2 | Co-op first step | Altar party of three (Milestone 2) | Agreed, 3 Dec |
| D3 | May the loop promote its own template cards, up to three a day? | Yes | Agreed, 3 Dec |
| D4 | Wagers: winners receive 1.8 times an Essence stake | No pot until the Roblox rule is checked | Agreed, 3 Dec. Card P-01 |
| D5 | Borrowed Breath | Later, after the Lift | Agreed, 3 Dec |
| D6 | Combat tuning: deflect payback, two-weapon swap | Not before the first guards ship | Agreed, 3 Dec |
| D7 | Guard rewards | Keep the default for Milestone 1 | Agreed, 3 Dec |
| D8 | Endings that remember | Later | Agreed, 3 Dec |
| D9 | The Twin Sentinels: where their court goes, whether they open before or after Shen, and the reward rules (the audit's five questions) | The reserved Forest site, open after Shen; keep the existing rewards | Agreed, 3 Dec. Milestone 4 cards |
| D11 | Does the Hollow-Bell Warden come back for a player who has beaten him (M5-01)? | The creator: "I don't think so but decide based on mechanics of highly successful rpg games similar to ours". Lead's call: no. In Elden Ring, Sekiro and Dark Souls a beaten boss or mini-boss stays dead through rests, while ordinary foes return; a player can still be summoned to help someone else. So he stays down for those who beat him, and they can still help a player who has not | Decided by the lead on the creator's word, 4 Dec. Card M5-04 |
| D12 | Should the M5-03 bowls pay Essence once? | The creator: "decide based on mechanics of highly successful rpg games similar to ours". Lead's call: yes, a small amount once. Elden Ring and Sekiro pay small sums for out-of-the-way finds, while lore alone (messages, Hollow Knight's tablets) pays nothing; this game's tablets already pay once on their first reading. Each bowl pays 60 Essence once, one guard kill's worth (D7), below the smallest tablet (100) | Decided by the lead on the creator's word, 4 Dec. Card M5-05 |
| D13 | Should the Cleared ground's monk and porter be properly modelled? | The creator: "yes" | Agreed, 4 Dec. Card M5-06 |
| D14 | O-06: 4e73cb6 changed two tests outside M4-01's files (the `test_vesperhold_massing` checksum and `test_weather_composition`'s Shen-lake light count) | Ask the creator (LOOP section 5) | "Yes", 4 Dec. Accepted |
| D15 | M2-03: should a later victory at 10% or more pay the first-defeat rewards after an uncredited first defeat? | The orchestrator, under the creator's delegation ("this is for you to decide, as long as the core loops are interesting"): yes, once. An additive `world.unpaidBosses` set (schema 4); `RecordBossDefeat` pays through one `pay()` | Delegated, 4 Dec. Card C-01 |
| D16 | M4-04 Q2: re-key old Ash Pagoda flags, or pay the Twins' first clear again? | The orchestrator, under delegation ("whichever looks better"): keep the full first clear, no re-key; fix the comment at `BossArmaments.luau:13` | Delegated, 4 Dec. Card C-02 |
| D17 | M4-01 Q1: a 240x280 court and the protected fill-light budget | The orchestrator, under delegation ("whatever looks better"): a per-arena budget, `Arena.FillSpacing` (Twins 70, 16 fills at range 60); `test_combat_presentation` allows 16 only for arenas that declare a spacing | Delegated, 4 Dec. Card C-03. The protected test's change is covered by this delegation |
| D18 | New sounds: the M3-01 draught, the M3-03 caw, the M4-05 thunder | ElevenLabs sound effects inside the included characters (no card charges), an agy-worker audit of each, uploads approved; VoiceStudio not adopted (speech only, AGPL app, CC-BY-NC model) | "feel free to use elevenlabs ... always have agy-worker audit sound", 4 Dec. Card S-01 |

*O-D rows: the orchestrator's answers to open creator questions (`ORCHESTRATOR-DECISIONS-2026-12-04.md`, bba030b), under the creator's standing rule of 4 Dec. Only the expansion loop's rows are copied here. The six hard-limit items in that file stay with the creator.*

| # | Decision | Orchestrator decision | Creator |
|---|---|---|---|
| O-D1 | M1-03: the Blocked card | Unblock it; re-run its probe the way O-01 does (real finishes); Verified only on a pass. Orchestrator decision, creator may overrule | Not yet answered; the loop builds on it |
| O-D2 | M1-03 Q1: the salt's warning ring sits on the captain, not where the salt lands | Leave it; revisit with the M4-03 lane work if players misread it. Orchestrator decision, creator may overrule | Not yet answered; the loop builds on it |
| O-D3 | M1-03 Q3: ledger prices in "ore" | Keep: a diegetic record; Essence stays the one currency. Orchestrator decision, creator may overrule | Not yet answered; the loop builds on it |
| O-D4 | M1-03 Q4: does the whole party read the ledger? | Yes, as M2-05's shared reads. Orchestrator decision, creator may overrule | Not yet answered; the loop builds on it |
| O-D5 | M2-04 Q1 to Q3: a lifted player picks their Essence back up; a kneel pose; 60 studs, 1.5 s hold, 20 s calm | Keep the pick-up and the numbers; no kneel pose for now. Orchestrator decision, creator may overrule | Not yet answered; the loop builds on it |
| O-D6 | M2-05 Q1: the witness is paid by a shared bell lift | Keep; it pays once per profile. Orchestrator decision, creator may overrule | Not yet answered; the loop builds on it |
| O-D7 | M3-01 Q1, Q3: others cannot follow the seal's opener in; the Saltreach wall on the Cistern to Ruin road | Intended (discoveries are per player); the wall's place is fine. Orchestrator decision, creator may overrule | Not yet answered; the loop builds on it |
| O-D8 | M3-02, M3-03, M3-04: banner and find names; no egg on the Ashen Stair; dim lights; everyone near hears the bell; session-only halves and puzzle progress; crow size and halves; the bell hut 500 studs off | Keep all; no added lights (colour and window gaps carry the dark, and it saves the mobile light budget). Orchestrator decision, creator may overrule | Not yet answered; the loop builds on it |
| O-D9 | M4-01 Q2: the Twins' clue is off the shrine route | Move it onto the Bamboo Shrine route. Orchestrator decision, creator may overrule | Not yet answered; the loop builds on it |
| O-D10 | M4-01 Q3, Q5: lore lines; forecourt players pulled in | Keep both. Orchestrator decision, creator may overrule | Not yet answered; the loop builds on it |
| O-D11 | M4-01 Q4: victors kept out of the court | A flagged victor may re-enter only while helping a friend's fight; the boss stays down for the victor (D11). Orchestrator decision, creator may overrule | Not yet answered; the loop builds on it |
| O-D12 | M4-02: a finish camera when both Twins fall together | Yes: add the shared finish shot. Orchestrator decision, creator may overrule | Not yet answered; the loop builds on it |
| O-D13 | M4-03 Q1 to Q3: the Twins' light lead; a Lightning Spear lane; charge length | Raise the lead from 0.16 s to 0.25 s, as Shen's; give Lightning Spear a lane (one telegraph language); cap each charge at its listed distance. Orchestrator decision, creator may overrule | Not yet answered; the loop builds on it |
| O-D14 | M4-04 Q1: Zhao's kill credit pays on every attempt | Keep; the yield is small. Orchestrator decision, creator may overrule | Not yet answered; the loop builds on it |
| O-D15 | M4-05 Q1, Q2: carving wording; codex reveal | Keep the wording (judge it again in the still); reveal the pair only after an earned clear. Orchestrator decision, creator may overrule | Not yet answered; the loop builds on it |
| O-D16 | M5-01 Q3: retaining walls inside the Warden's held ground | Intended, while the hull and approach stay clear. Orchestrator decision, creator may overrule | Not yet answered; the loop builds on it |
| O-D17 | M5-02 Q1, Q2: the 2 s start; a skipped scene never replays | Keep both. Orchestrator decision, creator may overrule | Not yet answered; the loop builds on it |
| O-D18 | M5-03 Q2 to Q4: the bowls' start-up Script; Ren, Yun and Deng; EX-32 played memory | The Script stays separate; keep the three; EX-32 as a low-priority card. Orchestrator decision, creator may overrule | Not yet answered; the loop builds on it |
| O-D19 | M5-04 Q1 to Q3: rises at 150, down at 200; the helper sees the quiet scene; he vanishes when the friend leaves | Keep all three: Souls-style leashing and reset. Orchestrator decision, creator may overrule | Not yet answered; the loop builds on it |

## Hand-offs to other sessions

- **The UI session:**
  - knots on the boss bar (M1-01);
  - the wager panel, if it needs more than the server's message (P-01);
  - a bead count on screen (M1-09);
  - party marks by the health bar (M2-01);
  - the Twins' title card, bars and overhead tag (M4-05);
  - the open-vow ledger and Bell Tally pages (idea pool).
- **The original session:** finishers with a camera cut and the camera and lock-on assist pack (PBZ P8 and P9).

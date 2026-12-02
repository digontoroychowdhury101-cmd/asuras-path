# The expansion board

Loop: run

*The creator stops the loop by changing the line above to `Loop: stop`.*

## How this board works

- One card is one piece of work the loop can build, prove and land. Cards come from [DESIGN.md](DESIGN.md), and the rules are in [LOOP.md](LOOP.md).
- States: `Proposed → Ready → Building → Verified → Accepted`, plus `Needs creator`, `Blocked` and `Rework`.
- The loop writes only `Status:` and `Evidence:`. The creator writes `Creator:` (`Accept`, `Rework: <note>`, `Hold` or `Drop`).
- The loop takes cards in board order: a card left `Building` first, then the first `Rework` card, then the first `Ready` card whose dependencies are `Verified` or `Accepted`.
- Every card also passes the seven checks in `LOOP.md` section 4 and the "every card" list in `DESIGN.md` section 10.
- The lead wrote this first board from the creator's request: "small mini mini bosses like grave robbers, bandits", and "endless lore and small easter eggs and mini quests". Milestone 2 waits for decision D2.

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

## Milestone 1: foes worth meeting on the roads

First the system, then the grave robbers and bandits the creator asked for, then the quest and the art around them.

### M1-01 · Guard roster and the two-knot rule
- **Status:** Ready
- **Creator:**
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

### M1-02 · The three-answer threat code
- **Status:** Ready
- **Creator:**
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

### M1-03 · The grave-robber camp at the Canyon Tomb
- **Status:** Ready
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

### M1-04 · Salt-road bandits and the toll captain
- **Status:** Ready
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

### M1-05 · Stair deserters and the quartermaster
- **Status:** Ready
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

### M1-06 · The Chapter's ledger: the first road story with three doors
- **Status:** Ready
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
- **Status:** Ready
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

---

## Milestone 2: play with friends

*Waits for decision D2. Every card here also needs the two-player Play check, recorded apart from the single-player one. Where the loop cannot run it, the card stays Verified for one player, and its Evidence says the two-player check is still owed.*

### M2-01 · Altar party
- **Status:** Needs creator (D2)
- **Creator:**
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

### M2-02 · Safety kit and bell-calls
- **Status:** Needs creator (D2)
- **Creator:**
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

### M2-03 · Party scaling and own rewards
- **Status:** Needs creator (D2)
- **Creator:**
- **Size:** M · **Depends on:** M2-01 · **Design:** EX-42
- **What the player sees:** foes fought by a party are tougher, and a banner says "Sized for 2". Every player gets their own Essence and drop.
- **Acceptance:**
  1. The server computes the health multiplier from the party members inside the arena. Starting values are 1.0, 1.6 and 2.1, a guess for the creator to tune. Posture rises less than health.
  2. Scaling updates on a join or leave at the next hit window, never mid-attack.
  3. Each player's reward is their own and goes through the existing reward calls.
  4. Tests cover one, two and three players. The two-player check passes.
- **Evidence:**

### M2-04 · The Lift
- **Status:** Needs creator (D2)
- **Creator:**
- **Size:** S · **Depends on:** M2-03 · **Design:** EX-43
- **What the player sees:** a fallen player kneels for 20 seconds. A friend holds interact to lift them at half health, once per fight. The fallen player can give up and return to the altar.
- **Acceptance:**
  1. The server holds the down timer and the lifted-once flag, and it checks the lifter's range.
  2. Carried Essence still drops where the player fell. The Lift restores health only.
  3. Tests cover the timer, the once-per-fight rule and giving up. The two-player check passes.
- **Evidence:**

### M2-05 · Witness: shared steps, own conversations
- **Status:** Needs creator (D2)
- **Creator:**
- **Size:** M · **Depends on:** M2-01 · **Design:** EX-44
- **What the player sees:** a friend in bell-range shares your tablet reads and quest steps. Each of you gets your own dialogue window.
- **Acceptance:**
  1. A shared step writes each player's own flag. One client never sets another player's flag.
  2. Tablet Essence stays once per tablet per player.
  3. Tests cover the range check and double reads. The two-player check passes.
- **Evidence:**

### M2-06 · Robber Crew hunts
- **Status:** Needs creator (D2)
- **Creator:**
- **Size:** M · **Depends on:** M1-03, M2-03 · **Design:** EX-45
- **What the player sees:** the Hermit sells a rumour that a crew has opened a grave. Tracks (spades, torn sacks, lamp oil) lead to a camp.
- **Acceptance:**
  1. At most one crew per region per server, with 6 to 10 minutes between spawns.
  2. The server picks the camp and rolls drops per player. Crews give lore, ore and a little Essence, never a sovereign's reward.
  3. The crew despawns out of range.
  4. Tests cover the spawn limits, and the two-player check passes.
- **Evidence:**

---

## Milestone 3: secrets and lore

### M3-01 · Walls that remember
- **Status:** Ready
- **Creator:**
- **Size:** M · **Depends on:** nothing · **Design:** EX-12 · **Template:** T2
- **What the player sees:** a thin crack shows in a wall from one angle. Three hits open a hidden room with one find. There are three such walls: in the Bellwood, the Saltreach and Frostmere.
- **Acceptance:**
  1. A kit builds the wall, the crack and the room from data, with one row per wall.
  2. The server counts the hits. Opening a wall saves a discovery flag, and an opened wall stays open for that player.
  3. Each room holds one lore prop (template T1).
  4. Tests cover the hit count and the saved flag. The Play probe opens one wall. `PASS`.
- **Evidence:**

### M3-02 · Five easter eggs from the lore's props
- **Status:** Ready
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
- **Evidence:**

### M3-03 · Witness birds
- **Status:** Ready
- **Creator:**
- **Size:** S · **Depends on:** nothing · **Design:** EX-31 · **Template:** T5
- **What the player sees:** six crows sit at old posts on the Bell Terrace road, in Qasr Melh and on the Ashen Stair. Each repeats half of what a dead monk once said, and pairs of halves make three short stories.
- **Acceptance:**
  1. The lines come from a fixed list, with no gore.
  2. Hearing both halves of a story sets a discovery flag.
  3. The crows run on the client and stream with their region.
  4. The Play probe hears one pair. `PASS`.
- **Evidence:**

### M3-04 · Odd corners: the kit and the first three
- **Status:** Ready
- **Creator:**
- **Size:** M · **Depends on:** nothing · **Design:** EX-30 · **Template:** T1 and T2
- **What the player sees:** small strange places off the road, such as a hut where a monk teaches a goat to ring a bell, or a cellar of unlabelled bowls. Each has one puzzle and one line.
- **Acceptance:**
  1. A room kit with a part cap of 150 per room, streaming on.
  2. Three rooms, in three different regions.
  3. Each room sets a discovery flag when solved.
  4. The Play probe solves one room. `PASS`.
- **Evidence:**

---

## Milestone 4: the Twin Sentinels

*Waits for decision D9. The audit is [../twins-audit-codex.md](../twins-audit-codex.md) (Codex, 3 Dec 2026). Players cannot reach the Twins in the active world: the cutover removed the gate and marks the encounter inactive (`src/shared/Overworld.luau:277-283`, `:1739-1763`). Both fighters have mapped models, published clips (59 for Zhao, 45 for the Iron Ox) and working pair logic. Detailed acceptance lists are written once D9 is answered, from the audit's ranked list.*

| Card | Audit rank | Work | Size | Risk |
|---|---|---|---|---|
| M4-01 | 1 | Choose the court site and make it playable: approach, floor, gate, spawn and return | L | High: world progression and the Shen barrier, if shared setup changes |
| M4-02 | 2 | Prove both kill orders, wipe and retry, disconnect and stream-out, with two clients | M | Medium |
| M4-03 | 3 | Make the move reads match the server: charge lanes, the hammer wave, Zhao's light lead | M | High for combat, if shared timings change |
| M4-04 | 4 | Verify rewards and old profiles for both kill orders | M | High: progression and persistent ids |
| M4-05 | 5 to 7 | Entrance and oath presentation, model and clip polish in play, the oath clue and codex entry | M | Medium |

- **Status:** Needs creator (D9)
- **Creator:**

## Decisions waiting for the creator

Write the answer in the Creator column. Options and the lead's recommendations are in `DESIGN.md` section 9.

| # | Decision | Lead's recommendation | Creator |
|---|---|---|---|
| D1 | Mini-boss progress: vow beads, pillar shards, or neither | Vow beads, counted from the existing mini-boss flags | |
| D2 | Co-op first step | Altar party of three (Milestone 2) | |
| D3 | May the loop promote its own template cards, up to three a day? | Yes | |
| D4 | Wagers: winners receive 1.8 times an Essence stake | No pot until the Roblox rule is checked | |
| D5 | Borrowed Breath | Later, after the Lift | |
| D6 | Combat tuning: deflect payback, two-weapon swap | Not before the first guards ship | |
| D7 | Guard rewards | Keep the default for Milestone 1 | |
| D8 | Endings that remember | Later | |
| D9 | The Twin Sentinels: where their court goes, whether they open before or after Shen, and the reward rules (the audit's five questions) | The reserved Forest site, open after Shen; keep the existing rewards | |

## Hand-offs to other sessions

- **The UI session:**
  - knots on the boss bar (M1-01);
  - party marks by the health bar (M2-01);
  - the open-vow ledger and Bell Tally pages (idea pool).
- **The original session:** finishers with a camera cut and the camera and lock-on assist pack (PBZ P8 and P9).

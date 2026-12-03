# Making the world lively: the expansion design

**Status:** 3 Dec 2026, by the lead (Opus 5.5). All five research reports are in:
- [elden-ring.md](elden-ring.md), [sekiro.md](sekiro.md), [phantom-blade-zero.md](phantom-blade-zero.md), [baldurs-gate-3.md](baldurs-gate-3.md) and [engagement-and-multiplayer.md](engagement-and-multiplayer.md).
- Proposals are cited by report and number. "PBZ" is Phantom Blade Zero, "BG3" is Baldur's Gate 3 and "Co-op" is the engagement and multiplayer report.
- [BOARD.md](BOARD.md) turns this design into cards, and [LOOP.md](LOOP.md) says how the loop builds them.

Everything hangs on the approved lore: `../story-decisions.md` 1.3 and 2.3, `../story.md` sections 1 to 3, and `../story-grimdark.md` section 3. Names below are display names. Ids never change.

## 0. The short version

- **What's missing.** Between the six sovereigns the world has four foes and one named elite. It needs many more things to find and fight. The five reports agree on how:
  - a few strong places in each region;
  - a named mini-boss about every 10 to 15 minutes of travel;
  - secrets with fair clues;
  - small stories told through objects, lists and short choices.
- **Grave robbers and bandits come first, and they fit the lore:**
  - The grave robbers are the Salt Compact's diggers in the ossuaries. The Ossuary Chapter already calls the Compact "grave robbers".
  - The bandits are caravan guards the Compact stopped paying, on the Saltreach roads.
  - Deserters keep an old toll on the Ashen Stair.
- **The mini-boss system already exists.** The Hollow-Bell Warden is one data row, and its one-time reward is saved as a flag. New guards are new rows, so they need no save change (section 2.0).
- **Fights read clearly.** Each dangerous attack shows the answer it wants: deflect, dodge or get clear.
- **Quests react.** Every road story has three ways through, and the world answers what you did in one line.
- **Co-op.** Friends form a party of up to three at an altar. Foes scale to the party, each player gets their own rewards, and nobody can hurt a friend.
- **Healthy hooks only:** curiosity, mastery and friends. There is no daily-login pressure, no paid randomness, and no punishment for missing a day.
- **Your decisions.** Section 9 lists what only the creator can decide. On 3 December the creator took the recommendation on D1 to D9.

## 1. What the research agrees on

| # | Rule | Evidence |
|---|---|---|
| R1 | Fewer but stronger places, with something unusual in view from the last find. | Elden Ring §1 to §2 (Bycer's three tiers; PCGamesN's "no filler") |
| R2 | Many more mini-bosses than bosses, and each one tests a different counter. | Sekiro §5: about 30 mini-bosses against 17 to 19 bosses (counts vary by source). Kotaku's main complaint is near-duplicate mid-bosses. PBZ §5: many bosses is not the same as good pacing. |
| R3 | Mini-bosses pay in progress that is not mob farming. | Sekiro §5.2: 29 of 40 prayer beads come from mini-bosses. Our pacing problem: past level 10, a level takes 2 to 5 hours of farming. |
| R4 | A returning foe says so and changes one rule. | Elden Ring §5: hidden reuse is the top complaint. |
| R5 | Failure costs time, not progress. | Sekiro §2 and P9 to P10; BG3 §7 (no lockouts) |
| R6 | Lore comes through objects and lists, no quest ever breaks on progress, and each NPC can be met more than one way. | Elden Ring P8, §7; BG3 P4 |
| R7 | Friends want to play the whole game together, and scaling keeps fights fair. | Elden Ring §4 (the co-op mod); Co-op P1 and P3; PBZ P14 |
| R8 | Talking without typing: fixed phrases and pings. | Elden Ring §4; Co-op P2 (Nightreign's top complaint) |
| R9 | Healthy hooks only. | All five reports, §3 and §7 |
| R10 | Every dangerous attack shows the answer it wants, by shape and tone as well as colour. | PBZ P1 (the most repeated praise in reviews); Sekiro P8 |
| R11 | Choices are visible and never lock a story. A failed check changes the line, not the outcome. | BG3 P2 and P4; BG3 §7 (dice locks invite save-scumming) |
| R12 | In co-op, each player gets their own rewards, nobody takes friendly damage, and every piece has a solo version. | Co-op §6.0; BG3 P11 |

## 2. Mini-bosses

### 2.0 What exists today

- **The data row.** `src/shared/WorldDefinitions.luau:405-442` holds the Hollow-Bell Warden: a weapon, a scale, stats (MaxHP 480, PostureCapacity 190, PoiseArmor 0.45), an AI profile, a telegraphed signature (the Hollow Toll), 60 Essence per kill, and a one-time reward (400 Essence, a gourd charge and a banner).
- **The placement.** `src/shared/Overworld.luau:133-135`, `Overworld.Minibosses`.
- **The save.** `RecordMinibossDefeat` (`src/server/ProfileStore.luau:946-975`) sets `world.minibosses[flag]` once and banks the Essence. The flag set is already part of save schema 4 (`ProfileStore.luau:42`) and holds up to 512 entries (`ProfileStore.luau:147`).
- **So a new guard is a new row, a placement and a new flag.** Until the creator sets numbers, the default reward is the Warden's 60 Essence per kill and 400 once, without the gourd charge (decision D7).

### 2.1 How a mini-boss fight works

| Id | Rule | Source |
|---|---|---|
| EX-01 | **Two knots.** A mini-boss has two knots. Break its posture once to finish one knot, then do it again. The server owns the count and publishes it as a `KnotsLeft` attribute. Existing foes keep one knot, so nothing in `test_combat_*` changes. The boss bar belongs to the UI session, which draws the knots. | Sekiro P1 |
| EX-02 | **One lesson per guard.** Each guard tests one counter: a thrust, a sweep, a grab or a lunge. No two guards in a region test the same one. The roster table lists each guard's lesson, and a test checks it. | Sekiro P7 |
| EX-03 | **The quiet opener.** Reach a guard unseen and your first strike takes one knot. If it sees you first, the fight is normal. The server checks "unseen", and the opener works once per fight. | Sekiro P2 |
| EX-04 | **Short way back.** An altar sits 20 to 40 seconds' walk from each arena, and a shortcut gate opens from the far side. | Sekiro P10 |
| EX-05 | **Readable warnings.** Each perilous attack has its own tone and mark, faded in and out slowly. It is built as the three-answer threat code (EX-33). | Sekiro P8, PBZ P1 |

### 2.2 Archetypes (the template for every new mini-boss)

| Archetype | The lesson it tests | Lore source |
|---|---|---|
| Vow-keeper | Deflect timing against an elite duelist | Order members still keeping a vow: the Oath-Bound Monk and Unrelieved Guard family (Elden Ring P3) |
| Brute | Grabs and sweeps, so jump or dodge | Chained-rock labourers, ogre-sized |
| Captain and crew | Clear two or three minions, then a duel | Grave robbers and bandits |
| Pair | Positioning between two foes | Sworn pairs, a small echo of Zhao and the Iron Ox |
| Hunter | Closing distance against thrown or ranged attacks | Salt-throwers, rope-perch watchers |
| Beast | Spacing against lunges | Use sparingly: Sekiro warns that beasts and posture duels fight the camera |

Each mini-boss is one data row: a shared rig, a weapon, a moveset, its lesson, its reward flag and one lore line. That keeps memory and streaming costs low on mobile (Sekiro P4 Roblox note). Every gimmick has at least two answers (EX-37), and every string follows a beat sheet (EX-34).

### 2.3 First roster: 18 to 24 guards

| Region | Guards (working descriptions; names come later) |
|---|---|
| The Bellwood | Hollow-Bell Warden (exists), a cracked-bell captain, a sworn gate-keeper |
| Amberfall Ravine | A bridge sentinel, a cliff-monastery bell-ringer |
| The Saltreach | **Grave-robber captain** (Canyon Tomb), **salt-road toll captain** (bandits), a cistern thief-master |
| Frostmere Heads | An ossuary warden, a frozen fisher, **a grave-robber dig boss** |
| The Ashen Stair | A chained-rock brute, **a deserter quartermaster** (the old toll) |
| Vesperhold | A charnel keeper, a Chapter exile, **a grave-robber crew** in the graves over graves |

The cadence target is one guard per 10 to 15 minutes of travel. That figure is a design guess, not a sourced number.

### 2.4 Grave robbers (the creator's ask)

- **Who.** The Salt Compact's diggers. Chained sovereigns leak ore, the Compact sells it, and old graves hold bell-bronze relics. The Ossuary Chapter calls them grave robbers (`../story.md` 2.6).
- **Where.** The Frostmere ossuary, Vesperhold's graves over graves, and the Saltreach Canyon Tomb.
- **The fight.** A dig camp holds a captain, who fights with a pick-staff and thrown salt, plus two or three diggers.
- **The find.** The captain's ledger page lists what was dug up and who bought it. That is the soldier's-eye pattern (`story-grimdark` 3.6): a list, not a speech. The robbed grave holds a bowl. The Chapter's side quest asks for the ledger (a road story, EX-18).
- **With friends.** The camp becomes a hunt: the Hermit sells a rumour, and tracks lead to it (EX-45).
- **For a young audience.** Graves read as old bones in cloth. There is no gore.

### 2.5 Bandits

- **Salt-road bandits (the Saltreach).** They are caravan guards the Compact stopped paying. Now they rob Compact caravans and sell the ore back to the Compact, which is the "powers use mortals as pieces" pattern. Their mini-boss is the toll captain.
- **Stair deserters (the Ashen Stair).** The quartermaster's road once had a garrison. Its deserters still collect a toll for a pass nobody guards, a vow that outlived its cause. Their mini-boss is the deserter quartermaster.

### 2.6 Reuse done right

- **EX-06, announced reuse.** When a guard returns, the game says so and changes one rule. For example, the Hollow-Bell Warden returns in a bell the Compact bought, with one swapped move (Elden Ring P5).
- **EX-07, veterans.** After you beat a region's first brute, weaker brutes appear as common foes in later regions (Sekiro P6).
- **EX-08, echoes.** Lin can raise an echo of any guard you have beaten, for practice with no reward. It builds on the Sparring Phantom (Sekiro P15).

### 2.7 Living encounters

- **EX-09, the Dusk Round.** At dusk, a bell rings in one region and a named guard walks a fixed round. You can fight it, avoid it or watch it pass. It repeats every night, with no timer and no scarcity (Elden Ring P15).

## 3. Exploration and secrets

| Id | What the player gets | Source |
|---|---|---|
| EX-10 | **Three sizes of place.** Small finds of a few minutes, mid places of about an hour, and set pieces at the sovereigns' approaches, laid out so something unusual is always in view. | Elden Ring P2 |
| EX-11 | **Incense smoke.** Resting at an altar sends a thin smoke trail toward the nearest landmark you have not visited. It never puts an icon on the map. | Elden Ring P1 |
| EX-12 | **Walls that remember.** A thin crack shows from one angle. Three hits open a hidden room. | Elden Ring P6 |
| EX-13 | **Hollow crypts.** Five to eight three-room crypts, cut from one kit and dressed differently. Each holds a guard, a find and often a hidden wall. | Elden Ring P14 |
| EX-14 | **The Hermit's index.** At fixed Essence prices, the Hermit hints where the next unread tablet or hidden room lies. No percent-complete counter ever appears. | Elden Ring P9 |
| EX-15 | **Bell notes and last-breath wraiths.** Leave a note at an altar from a fixed phrase list. A faint wraith replays another player's last seconds; it is the lore's bloodstain wraith. | Elden Ring P7 |
| EX-28 | **Sealed-bowl rooms.** One small room kit with three ways in: break the seal (Strength), find the key from a note, or quiet it with a line (ArcaneQi). | BG3 P12 |
| EX-29 | **Two-reading notes.** After a later reveal, a tablet shows one extra line. The second reading pays nothing. | BG3 P13 |
| EX-30 | **Odd corners.** About twenty one-room oddities off the road, each with one puzzle and one line. | BG3 P14 |
| EX-31 | **Witness birds.** Six crows at old posts each repeat half of what a dead monk once said. Put the halves together. | BG3 P15 |
| EX-32 | **Bowl Memories.** A cracked bowl or a worn cord plays a ten-second memory of one person and one fact, with a small fixed reward. | PBZ P13 |

Easter eggs grow from props the lore already has:
- the seventh censer stand that stays cold;
- seven hooks and six cords;
- the bell that rings flat;
- the empty seventh bowl;
- the seventh seat at every table.

Never explain why the seventh vow failed.

## 4. Death and retries

- **EX-16, Borrowed Breath.** The first death after a rest raises you on the spot with part of your health, and the foe keeps the damage it took. A second death works as today. In the lore, the ferryman lent you a body, so the breath is spent once per rest (Sekiro P9). *This changes death handling, so it is a creator decision (D5).*
- **EX-17, the Ferryman's Tally.** Deaths add marks to a tally. After several, a named villager goes quiet and kind ("The count follows you. Ask Lin to light a censer."). Lin clears it for free in under a minute. It never locks a quest or lowers drops (Sekiro P11).
- **In co-op**, a friend can lift you once per fight (the Lift, EX-43).

## 5. Quests and reactivity

The base is Sekiro's six road stories (P13). Baldur's Gate 3 shows how to write them so they react. Everything here runs on systems that exist: dialogue with choices, set-only story flags, the objective card and the nine tablets.

| Id | What the player gets | Source |
|---|---|---|
| EX-18 | **Road stories with three doors.** Six stories of 5 to 8 minutes. Each is one old vow still being kept. You can fight (the vow breaks), speak (it is released) or use an item (a bowl, a cord or a clapper settles it). A flag saves after every step. | Sekiro P13, BG3 P1 |
| EX-19 | **Weighed Words.** Some lines show an attribute and a number, such as "ArcaneQi 14: name the bowl". Meet it and the line works. If not, it shows greyed out, and another line still moves the story on. There are no dice. In the lore, the bell rings true or flat. | BG3 P2 |
| EX-20 | **Stand-ins.** If a quest person dies or is missed, someone with the same job takes over nearby, such as a ferry-hand for the ferry-keeper. No quest breaks. | BG3 P4 |
| EX-21 | **Notice lines.** Townsfolk, monks and sellers react in one line to the biggest thing you did lately. The server picks the line from your own flags and sends it to you alone. | BG3 P6 |
| EX-22 | **Last Words.** At some graves you light a bowl and ask the dead up to three questions from a fixed list. Some will not answer the one who killed them. | BG3 P3 |
| EX-23 | **Hearth scenes.** After a milestone, Lin and Gao talk by the fire at Sanctuary and disagree about the six. Each scene is under 45 seconds, skippable, and runs on your client only. | BG3 P5 |
| EX-24 | **The Ferryman's Ledger and paired quests.** A few choices in one region change the next one. Two quests in different regions share one object, such as a bell clapper. Flags only add; nothing is ever taken away. | BG3 P7, P8 |
| EX-25 | **The last-bowl warning.** Before a one-way step, Lin lists your open threads in plain words. Anything left behind can be heard later from the Hermit for Essence, never for Robux. | BG3 P9 |
| EX-26 | **Named Wanderers.** Three wanderers move to a new place after each sovereign falls, and each can be met more than one way. | Elden Ring P3, P8 |
| EX-27 | **Endings that remember.** Small differences in the last scene of Cross or Remain. *This changes an existing ending, so it is the creator's call (D8).* | Sekiro P14 |

**The quest template (rules for every quest):**
- One human problem and one choice per story. The objective card shows one step at a time.
- A failed check never locks a story, and no story is time-limited.
- Every quest person has a stand-in (EX-20).
- The server checks the three doors, so a client cannot skip one.
- In a shared server, quest people and their stand-ins exist per player or per quest state, so one player cannot block another.
- The dead speak without gore. Text comes from fixed lists, never free chat.

## 6. Combat feel

Combat already has stamina, posture, guard, deflect, perilous attacks, stance break and four weapons. Phantom Blade Zero shows how to make it read better and feel sharper. Anything that changes existing combat numbers touches the `test_combat_*` guard suites, so it needs the creator's approval.

| Id | What the player gets | Source | Needs |
|---|---|---|---|
| EX-33 | **The three-answer threat code.** Each dangerous attack carries one mark: a bell-gold ring (deflect it), a salt-white ring (dodge it) or an ash-grey ring (get clear). Each mark has its own shape and tone, so it works without colour or sound. In the lore, bells did three things for the order: call, warn and mourn. | PBZ P1, Sekiro P8 | Nothing. New guards first, then the Warden. |
| EX-34 | **Beat sheets.** Every foe's string pauses on purpose: a held pose before a big hit, and a clear recovery after. | PBZ P11 | Nothing. A rule for all new foes. |
| EX-35 | **Weapon voices.** Each weapon has its own hit, deflect and clash sounds, and a deflect always sounds on top for a moment. | PBZ P10 | ElevenLabs inside the included credits |
| EX-36 | **Cleared ground.** A beaten guard's arena becomes a calm scene for you: a lit censer, a kneeling monk, a porter resting. | PBZ P12 | Nothing |
| EX-37 | **Answers by weapon.** Each guard or boss gimmick has at least two answers, and the Hermit sells a hint at his fixed price. | PBZ P15 | Nothing for guards |
| EX-38 | **A deflect that pays back.** Holding guard costs stamina. A timed deflect keeps your stamina and drains the foe's posture. The server judges timing with a latency allowance, and touch gets a looser window. | PBZ P2 | Creator (D6): combat tuning |
| EX-39 | **Two-weapon swap.** Equip two weapons and swap mid-string. The swap carries the combo and refunds a little stamina, less each time. | PBZ P3 | Creator (D6): changes combat |

- **Keep:** hit-stop at 40 ms (`../vfx-animation.md`). Sound and readable marks do more than longer stops.
- **Hand-offs, not loop work:** short finishers with a camera cut (PBZ P8) and the camera and lock-on assist pack (PBZ P9) both change `CameraClearance`, which the original session owns.
- **Later:** phase-kept checkpoints for new bosses of three or more phases, never Shen (PBZ P5); the Harder Road, which changes how foes think, not their health (PBZ P6).

## 7. Play with friends

Shared servers, Colosseum duels, wagers and the ally-heal Sutra exist. Co-op does not, and the two-player Play check has never been run. The plan is the engagement report's build order (Co-op P1 to P10), with the other reports' ideas folded in. Co-op networking is on the creator-only list, so these cards wait for decision D2.

**Rules for every step:**
- The server owns party membership, health, damage, drops, Essence, flags and revives. The client only asks (Co-op §6C).
- Each player gets their own Essence and drops. Nobody carries and nobody loses by helping.
- No friendly damage. No loss from a friend's mistake.
- Every co-op piece has a solo version.
- Each card needs the two-player Play check, recorded apart from the single-player result.

| Step | Id | What the player gets | Source |
|---|---|---|---|
| 1 | EX-40 | **Altar party.** At an incense altar you invite friends through Roblox's own invite prompt, up to three in a party. | Co-op P1, Elden Ring P10 |
| 2 | EX-41 | **Safety kit and bell-calls.** No damage to party members, or to strangers outside the Colosseum. "Walk on" hides a player from your view, and a leader can remove one. A wheel of bell-calls ("Danger", "Rest", "Look here") needs no typing. | Co-op P2, Elden Ring P12 |
| 3 | EX-42 | **Party scaling, own rewards.** A foe's health rises for each extra player; the starting guess is 100, 160 and 210 percent, tuned in Play. Posture rises less, so duels stay readable. A banner says "Sized for 2". | Co-op P3, Sekiro P16 |
| 4 | EX-43 | **The Lift.** A fallen player kneels for 20 seconds. A friend holds interact to lift them at half health, once per fight. Carried Essence still drops where you fall. | Co-op P4, Sekiro P16 |
| 5 | EX-44 | **Witness.** A friend in bell-range shares your tablet reads and quest steps. Each of you gets your own dialogue window, and tablet Essence stays once per player. | Co-op P5, BG3 P10 |
| 6 | EX-45 | **Robber Crew hunts.** The Hermit sells a rumour, and friends follow tracks (spades, torn sacks, lamp oil) to a grave-robber camp. At most one crew per region per server. | Co-op P6 |
| 7 | EX-46 | **Bell Toll events.** A faction's task starts over a region on server time, one per region every 45 minutes. Anyone nearby can help and get a share. No push for every toll and no loss for missing one. | Co-op P7 |
| 8 | EX-47 | **Two-hand rooms.** Rooms that want two people, such as ringing two bells in turn. Each has a slow solo way. | BG3 P11 |
| Later | — | Co-op sovereign fights in a sealed arena, built inside the main place first (Co-op P8); Open Road and Closed Road (PBZ P14); Companies of up to eight (Co-op P16); Colosseum spectating (Co-op P9); a three-player vigil (Elden Ring P11). | |

- **Party size:** three (Elden Ring P10, Co-op P1). PBZ P14 suggests five; three keeps scaling and phones manageable.
- **Talking:** Roblox's own text and voice tools only. The game builds no chat of its own (Co-op P17).
- **A risk the research found: wagers.** The Colosseum wager stakes Essence, and winners receive 1.8 times the stake (`src/server/Services/WagerService.luau:104`). Roblox's rules, as quoted in 2023, bar simulated betting with in-experience items of value. The current text was not read, so this is unverified. The safe version is duels for rank and a title, with no pot (Co-op P9). This is decision D4: the creator chose no pot until the rule is checked (3 Dec), and card P-01 closes the pot.

## 8. Progress without mob farming

- **Vow beads** (Sekiro P3) need no save change: the bead count can be the number of `world.minibosses` flags (section 2.0). Every four beads would raise maximum health and posture at an altar. The creator chose vow beads (D1, 3 Dec). The bonus is a progression number, so the creator set it on card M1-09: +6 maximum health and +3 posture per four beads, six steps at most. `test_progression_*` stays green.
- **Pillar shards** (Elden Ring P13) would need a new saved count, so a schema decision.
- **Earned drops with odds shown** and a bad-luck counter (Co-op P14). Earned, never sold.
- **A rested bonus, not streaks** (Co-op P15): a little extra Essence after a long break, with nothing lost for time away. An economy decision.
- **The Bell Tally** (Co-op P12): a book of found bells, bowls, tablets and chains, paying titles and cosmetics only. It is a menu page, so it goes to the UI session.
- **Mastery trials** (Co-op P13): personal bests against the Sparring Phantom, with cosmetic rewards.
- **Gao's reforge** (PBZ P16): melt a weapon back for most of its ore and Essence, under 100 percent. An economy decision.

## 9. Decisions for the creator

Each row gives the lead's recommendation. On 3 December 2026 the creator took it for D1 to D9: "I agree with the lead's suggestion for all of them." The answers are recorded at the foot of `BOARD.md`, and D10 stays later. A card that needs a decision not yet made waits as `Needs creator`.

| # | Decision | Options | Recommendation | Blocks |
|---|---|---|---|---|
| D1 | Mini-boss progress | Vow beads, pillar shards, or neither for now | Vow beads, counted from the existing mini-boss flags, so no save change. You set the bonus. | The beads card |
| D2 | Co-op first step | Altar party of three (steps 1 to 4 of section 7), two-player guards only, or later | Altar party of three, in the section 7 order | All of section 7 |
| D3 | The loop's own cards | It may promote cards on the five templates (section 10), up to three a day; or every card waits for you | Up to three a day | `LOOP.md` section 8 |
| D4 | Wagers | No pot until the rule is checked; keep wagers and check first; or keep them as they are | No pot until checked | The wager card |
| D5 | Borrowed Breath (EX-16) | Yes, no, or later | Later: build the Lift first, then judge whether solo play still needs it | EX-16 |
| D6 | Combat tuning: deflect payback (EX-38) and two-weapon swap (EX-39) | Approve a change to combat, or not now | Not before the first guards ship | EX-38, EX-39 |
| D7 | Guard rewards | Keep the default (60 per kill, 400 once, no gourd charge), or set new numbers | Keep the default for the first milestone | Nothing; the default stands |
| D8 | Endings that remember (EX-27) | Yes, no, or later | Later | EX-27 |
| D9 | The Twin Sentinels (`../twins-audit-codex.md`) | Where their court goes; whether they open before or after Shen; the reward rules for each kill order | The reserved Forest site, open after Shen, existing rewards kept | Milestone 4 on the board |
| D10 | Later calls | Borrowed Hands origins (BG3 P16); Gao's reforge share (PBZ P16); Vow Tools saved as flags (PBZ P4); the Open Road default (PBZ P14) | Later. None blocks the first milestones. | Idea pool |

## 10. Templates the loop may use

The loop may promote its own card to Ready only if the card uses one of these templates unchanged, touches nothing on the creator-only list (`LOOP.md` section 8), and the creator has approved self-promotion (D3).

| Template | What it is | Acceptance every card on it adds |
|---|---|---|
| T1 Lore prop | A prop with a one-line reading, placed in a built area | A data row with a unique id; a placement inside a built region; any Essence once per player, by the tablet rule; the Play probe finds it and reads it |
| T2 Easter egg | A small hidden thing made from props the lore already has (section 3) | As T1, plus it sits off the main path and has a fair clue somewhere else |
| T3 Mini-quest | Three to five steps on the dialogue, flag and objective systems, with three doors (EX-18) | Set-only flags; every step saves; no door locks the story; a stand-in for every quest person; the server checks each door; tests cover all three doors and a log-off mid-quest |
| T4 Guard variant | A new mini-boss on an approved archetype (section 2.2) | One row in `WorldDefinitions` and one placement in `Overworld.Minibosses`; a lesson unused in its region (EX-02); the default reward (D7) through `RecordMinibossDefeat`; threat marks on its perilous attacks (EX-33); no change to any existing foe; the Play probe beats it |
| T5 Ambient encounter | A moment that is not a fight: a walking NPC, a scene, a sound | Client-side where it can be; streaming-safe; the Play probe sees it trigger |

**Every card, on any template, also meets these:**
- writing follows antislop;
- nothing flashes or strobes;
- only CC0, CC-BY (credited) or MIT assets;
- no file another session owns;
- a mobile check: part, sound and script counts stay under the card's stated cap.

## 11. Idea pool

Every proposal not yet on the board stays here, with its report and number. It is the source for `LOOP.md` section 8 refills.
- **Elden Ring:** P11 (three-player vigil), P13 (pillar shards), P16 (Second Vow replay).
- **Sekiro:** P3 (vow beads, D1), P12 (bell-rope anchors), P14 (endings, D8), P17 (gentle assists and vow-weights).
- **Phantom Blade Zero:**
  - P4 (Vow Tools), P5 (phase-kept checkpoints), P6 (Harder Road), P7 (Six-Chain Vow);
  - P8 and P9 (finishers and camera assist, a hand-off to the session that owns `CameraClearance`);
  - P14 (Open Road), P16 (Gao's reforge), P17 (the Courier, a rival in three duels);
  - a two-layer boss track whose second layer fades in at phase two.
- **Baldur's Gate 3:** P16 (Borrowed Hands origins), P17 (Ash Vow, a single-life vigil).
- **Engagement and multiplayer:**
  - P8 (co-op sovereign fights), P9 (Colosseum spectating), P11 (open-vow ledger);
  - P10 (badges and funnels; badges past five a day cost Robux, so creator-only);
  - P12 (Bell Tally), P13 (mastery trials), P14 (odds shown), P15 (rested bonus), P16 (Companies).

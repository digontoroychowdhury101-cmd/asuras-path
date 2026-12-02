# Making the world lively: the expansion design

**Status:** draft, 3 Dec 2026, by the lead (Opus 5.5). It is built from the research reports in this folder:
- In: [elden-ring.md](elden-ring.md) and [sekiro.md](sekiro.md).
- Pending: Phantom Blade Zero, Baldur's Gate 3, and engagement and multiplayer. Sections that wait on them are marked *pending*.

Everything hangs on the approved lore: `../story-decisions.md` 1.3 and 2.3, `../story.md` sections 1 to 3, and `../story-grimdark.md` section 3. Names below are display names. Ids never change.

## 0. The short version

- **What's missing.** The world needs many more things to find and fight between the six sovereigns. The research agrees on how to fill it:
  - a few strong places in each region;
  - a named mini-boss about every 10 to 15 minutes of travel;
  - secrets with fair clues;
  - small stories told through objects and lists.
- **Grave robbers and bandits already fit the lore:**
  - The grave robbers are the Salt Compact's diggers in the ossuaries. The Ossuary Chapter already calls the Compact "grave robbers".
  - The bandits are caravan guards the Compact stopped paying, on the Saltreach roads.
  - Deserters keep an old toll on the Ashen Stair.
- **Co-op:** friends can play the whole world together, not just one fight, and foes scale to the party.
- **Healthy hooks only:** curiosity, mastery and friends. There is no daily-login pressure, no paid randomness, and no punishment for missing a day.
- **Your decisions:** a few choices are yours before the loop starts (section 9).

## 1. What the research agrees on

| # | Rule | Evidence |
|---|---|---|
| R1 | Fewer but stronger places, with something unusual in view from the last find. | Elden Ring §1 to §2 (Bycer's three tiers; PCGamesN's "no filler") |
| R2 | Many more mini-bosses than bosses, and each one tests a different counter. | Sekiro §5: about 30 mini-bosses against 17 to 19 bosses (counts vary by source). Kotaku's main complaint is near-duplicate mid-bosses. |
| R3 | Mini-bosses pay in progress that is not mob farming. | Sekiro §5.2: 29 of 40 prayer beads come from mini-bosses. Our pacing problem: past level 10, a level takes 2 to 5 hours of farming. |
| R4 | A returning foe says so and changes one rule. | Elden Ring §5: hidden reuse is the top complaint. |
| R5 | Failure costs time, not progress. | Sekiro §2 and P9 to P10: resurrection keeps fights flowing, and short runbacks help. |
| R6 | Lore comes through objects and lists, no quest ever breaks on progress, and each NPC can be met more than one way. | Elden Ring P8, §7 |
| R7 | Friends want to play the whole game together, and scaling keeps duels fair. | Elden Ring §4: the co-op mod's 3.6 to 3.8 million downloads (search-level). Sekiro P16. |
| R8 | Talking without typing: fixed phrases and pings. | Elden Ring §4, Nightreign's complaints |
| R9 | Healthy hooks only. | Both reports, §3 and §7 |

## 2. Mini-bosses

### 2.1 How a mini-boss fight works

| Id | Rule | Source |
|---|---|---|
| EX-01 | **Two knots.** A mini-boss shows two knots by its bar. Break its posture once to finish one knot, then do it again. The counter belongs to the server, and the HUD only shows it, using a shape as well as a colour. | Sekiro P1 |
| EX-02 | **One lesson per guard.** Each guard tests one counter: a thrust, a sweep, a grab or a lunge. No two guards in a region test the same one. A data table lists the counter for each guard. | Sekiro P7 |
| EX-03 | **The quiet opener.** Reach a guard unseen and your first strike takes one knot. If it sees you first, the fight is normal. The server checks "unseen", and the opener works once per fight. | Sekiro P2 |
| EX-04 | **Short way back.** An altar sits 20 to 40 seconds' walk from each arena, and a shortcut gate opens from the far side. | Sekiro P10 |
| EX-05 | **Readable warnings.** Each perilous attack has its own bell tone and glyph shape, faded in and out slowly. A shape-only mode covers muted phones. | Sekiro P8 |

### 2.2 Archetypes (the template for every new mini-boss)

| Archetype | The lesson it tests | Lore source |
|---|---|---|
| Vow-keeper | Deflect timing against an elite duelist | Order members still keeping a vow: the Oath-Bound Monk and Unrelieved Guard family (Elden Ring P3) |
| Brute | Grabs and sweeps, so jump or dodge | Chained-rock labourers, ogre-sized |
| Captain and crew | Clear two or three minions, then a duel | Grave robbers and bandits |
| Pair | Positioning between two foes | Sworn pairs, a small echo of Zhao and the Iron Ox |
| Hunter | Closing distance against thrown or ranged attacks | Salt-throwers, rope-perch watchers |
| Beast | Spacing against lunges | Use sparingly: Sekiro warns that beasts and posture duels fight the camera |

Each mini-boss is one data row: a shared rig, a weapon, a moveset, its lesson, its drop and one lore line. That keeps memory and streaming costs low on mobile (Sekiro P4 Roblox note).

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
- **The find.** The captain's ledger page lists what was dug up and who bought it. That is the soldier's-eye pattern (`story-grimdark` 3.6): a list, not a speech. The Chapter's side quest asks for the ledger.
- **For a young audience.** Graves read as old bones in cloth. There is no gore.

### 2.5 Bandits

- **Salt-road bandits (the Saltreach).** They are caravan guards the Compact stopped paying. Now they rob Compact caravans and sell the ore back to the Compact, which is the "powers use mortals as pieces" pattern. Their mini-boss is the toll captain.
- **Stair deserters (the Ashen Stair).** The quartermaster's road once had a garrison. Its deserters still collect a toll for a pass nobody guards, a vow that outlived its cause. Their mini-boss is the deserter quartermaster.

### 2.6 Reuse done right

- **EX-06, announced reuse.** When a guard returns, the game says so and changes one rule. For example, the Hollow-Bell Warden returns in a bell the Compact bought, with one swapped move (Elden Ring P5).
- **EX-07, veterans.** After you beat a region's first brute, weaker brutes appear as common foes in later regions (Sekiro P6).
- **EX-08, echoes.** Lin can raise an echo of any guard you have beaten, for practice with no reward. It builds on the Sparring Phantom (Sekiro P15).

### 2.7 Living encounters

- **EX-09, Dusk Toll.** At dusk, a bell rings in one region and a named guard walks a fixed route. You can fight it, avoid it or watch it pass. It repeats every night, with no timer and no scarcity (Elden Ring P15).

## 3. Exploration and secrets

| Id | What the player gets | Source |
|---|---|---|
| EX-10 | **Three sizes of place.** Small finds of a few minutes, mid places of about an hour, and set pieces at the sovereigns' approaches, laid out so something unusual is always in view. | Elden Ring P2 |
| EX-11 | **Incense smoke.** Resting at an altar sends a thin smoke trail toward the nearest landmark you have not visited. It never puts an icon on the map. | Elden Ring P1 |
| EX-12 | **Walls that remember.** A thin crack shows from one angle. Three hits open a hidden room. | Elden Ring P6 |
| EX-13 | **Hollow crypts.** Five to eight three-room crypts, cut from one kit and dressed differently. Each holds a guard, a find and often a hidden wall. | Elden Ring P14 |
| EX-14 | **The Hermit's index.** At fixed Essence prices, the Hermit hints where the next unread tablet or hidden room lies. No percent-complete counter ever appears. | Elden Ring P9 |
| EX-15 | **Bell notes and last-breath wraiths.** Leave a note at an altar from a fixed phrase list. A faint wraith replays another player's last seconds; it is the lore's bloodstain wraith. | Elden Ring P7 |

Easter eggs grow from props the lore already has:
- the seventh censer stand that stays cold;
- seven hooks and six cords;
- the bell that rings flat;
- the empty seventh bowl.

Section 5 adds more once the Baldur's Gate 3 report is in.

## 4. Death and retries

- **EX-16, Borrowed Breath.** The first death after a rest raises you on the spot with part of your health, and the foe keeps the damage it took. A second death works as today. In the lore, the ferryman lent you a body, so the breath is spent once per rest (Sekiro P9). *This changes death handling, so it is a creator decision (section 9).*
- **EX-17, the Ferryman's Tally.** Deaths add marks to a tally. After several, a named villager goes quiet and kind ("The count follows you. Ask Lin to light a censer."). Lin clears it for free in under a minute. It never locks a quest or lowers drops (Sekiro P11).

## 5. Quests and reactivity (*pending: Baldur's Gate 3*)

Already proposed:
- **Road stories:** six short quests of three to five steps, each with one human problem and one choice (Sekiro P13).
- **Moving NPCs:** three wanderers who move after a sovereign falls, each with more than one way to meet them (Elden Ring P8).
- **Endings that remember:** small differences in the last scene of Cross or Remain (Sekiro P14).

## 6. Combat feel (*pending: Phantom Blade Zero*)

## 7. Play with friends (*pending: engagement and multiplayer*)

Already proposed:
- **Open-world party** of up to three, where foes and guards scale to the party (Elden Ring P10).
- **A ping wheel** with no typing (Elden Ring P12).
- **Two-player guards** that gain a third knot, where each player can lift the other once (Sekiro P16).
- **A short three-player bell vigil** with duo and solo queues (Elden Ring P11).

## 8. Progress without mob farming (a decision)

Two shapes were proposed, and both touch saved progress:
- **Vow beads** (Sekiro P3). Each mini-boss drops a bead, and every four beads raise maximum health and posture at an altar. In the lore, the beads are pieces of the vows the six swallowed.
- **Pillar shards** (Elden Ring P13). Shards raise power only inside one sovereign's zone.

Either one needs a save decision. It would be a field under Schema 4, or the existing flag set. Neither is built until the creator chooses.

## 9. Decisions for the creator before the loop starts

*Pending: completed after the last report.* Known so far:
1. **Mini-boss progress:** vow beads, pillar shards, or neither for now.
2. **Borrowed Breath:** yes or no.
3. **Co-op first step:** an open-world party, or two-player guards only.
4. **Self-promotion:** may the loop promote template cards to Ready by itself, at most three a day (`LOOP.md` §8)?

## 10. Templates the loop may use

*Completed with the board.* Planned shapes: a lore prop, an easter egg, a mini-quest on the existing systems, a variant of an approved mini-boss archetype (section 2.2), and an ambient encounter.

## 11. Idea pool

Every proposal not yet on the board stays here, with its report and number. It is a source for `LOOP.md` §8 refills.
- Elden Ring: P11 (three-player vigil), P13 (pillar shards), P16 (Second Vow replay).
- Sekiro: P3 (vow beads), P12 (bell-rope anchors), P14 (endings), P17 (gentle assists and vow-weights).

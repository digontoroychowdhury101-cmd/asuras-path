# Sekiro: Shadows Die Twice, studied for Asura's Path (slice S2)

Written 3 Dec 2026. Read-only research. Nothing in `src/`, `assets/` or `tools/` was changed.
Method: web search plus page reads (the `ecc:deep-research` method, using WebSearch and WebFetch because firecrawl and exa were not connected). I cannot watch video, so every source is an article, interview, wiki page or forum thread.
Citation key: `[S#]` points to section 8. "Read" means I opened the page. "Search-level" means I only saw the search summary, so the claim is unverified until someone opens the page. "Proposal" and "inference" mark my own reasoning.
Lore base: `../story-decisions.md` section 1.3 and `../story.md` sections 1 to 3, as summarised in `CONTEXT.md`. I did not research lore.

## 1. What makes it enjoyable

What players and critics say, grouped by theme.

- **Combat feels like a duel, not a stat check.** Kotaku's reviewer compares it to a dance and to a fast choose-your-own-adventure, where each parry or block leads to a different follow-up [S7]. PCGamesN calls the swordfighting the best in the business and says timed deflections damage enemy posture while bosses demand accurate reflexes and pattern learning [S11].
- **Skill, not grind, is the progress.** PCGamesN says progression comes from player skill rather than character levels or farmed resources, and that prayer beads and skill points are finite [S11]. Search-level: PC Gamer frames the game's thesis as practice and patience, in contrast to Souls games where you can grind stats [S19].
- **Mastery makes you feel better, not just stronger.** Den of Geek's reviewer says repeated learning made them feel like a better player, and that beating a boss brought a strong sense of accomplishment [S9]. Kotaku's reviewer found that bosses reveal their patterns only after many deaths, and that learning them through repetition made progress "click" [S7].
- **Choice in how to open a fight.** Kotaku notes bosses can often be handled in more than one way, such as luring one into a poison pit [S7]. Miyazaki says stealth, attacking from above, exploiting weaknesses with tools, or charging in with a sword are all valid approaches [S2].
- **A world you move through, not along.** PCGamesN says levels are more open, vertical and intricate than typical Souls areas, and that the design rewards initiative and observation. Environment and item text can hint at boss tactics [S11]. Kotaku says the non-linear world shows its themes of decay and immortality in the environment [S7].
- **Mini-bosses grow with you.** PCGamesN observes that early mini-bosses later become ordinary enemies, which proves the player, not only the character, has grown [S11].

What critics dislike (this matters because it tells us what not to copy):
- **Mid-boss repetition.** Kotaku calls mid-boss encounters near-duplicates that rarely push the player to change tactics. Most are optional, which the reviewer liked [S7].
- **Stealth is the weak system.** Kotaku says it starts exciting and gets stale, with sections that feel interchangeable [S7]. PCGamesN calls it the weakest system: enemies detect you easily but forget you quickly, which makes dead time [S11].
- **Accessibility.** Den of Geek says it is nearly impossible to recommend to casual players, partly because there is no multiplayer help and lost experience cannot be recovered [S9]. PCGamesN regrets the audience limit but argues that broadening access would hurt the design [S11].
- **Cheap deaths and input trouble.** Den of Geek reports parry windows that feel very short, attacks that cannot be blocked, and some boss-fight inputs that failed to register [S9]. This is one reviewer's report, not a measured fact.
- **Trivial death penalty.** Kotaku's reviewer found the death system became trivial with coin purses and planning, and found the Dragonrot sickness anticlimactic [S7]. More in section 3.

## 2. The mechanics behind that

### 2.1 Posture and the deflect loop
- Every character, the player included, has a posture bar. Blocking raises it. It drains when you are not fighting. The Game Developer analyst estimates by eye that the drain slows around 75% health and almost stops below 50%. No exact numbers are published in that piece, so treat this as an estimate [S1].
- Activision's support page states the rule plainly: breaking an enemy's posture is the main goal, you do it by attacking and by deflecting just before a hit lands, and an enemy's vitality is tied to how fast its posture recovers. Lower vitality means slower recovery, so fast-recovering enemies should have vitality reduced first [S10].
- Deflecting causes no damage and builds the most posture. Dodging and jumping answer sweeps and vertical attacks. The Mikiri counter answers thrusts. Player attacks cannot be interrupted, so a boss can hit back mid-swing [S1].
- A full posture bar stuns the player for a few seconds. A full enemy bar opens a deathblow regardless of health [S1][S10].
- Kotaku adds the feel: a full posture meter on you leaves you open to a heavy punish, so the system rewards aggression and pressure [S7].
- **Why the rhythm feels good (inference from [S1], [S7], [S10]):** the safest play (block) slowly hurts you, so the game pushes you toward the riskier, better play (deflect). Reading a telegraph and answering it pays twice: no damage to you, and posture damage to them. That is a clear, immediate reward for a correct read.
- The analyst argues staying close is easier than hit-and-run, and that enemies repeat combos and skip their worst moves when you stay close and react [S1]. That is design analysis from one writer, not developer-confirmed.

### 2.2 Perilous attacks and counters
- Perilous attacks are telegraphed with a warning and have a specific counter (the thrust counter, or a dodge or jump for sweeps and vertical attacks) [S1]. Search-level: Fandom and Bit-tech pages describe the Mikiri counter as an unlockable skill that steps onto the blade [S19 search results]; I did not open them.
- Wiki note: some mini-boss attacks cannot be deflected [S3]. So not every attack has a deflect answer; some demand a dodge.

### 2.3 Deathblows and the marks system
- A deathblow is a finishing move available after posture breaks or when an enemy is unaware of you. A red marker shows when it is ready, and the window is limited. Stronger enemies need several, shown as red markers above the vitality bar [S10].
- Miyazaki: the deathblow was partly inspired by Tenchu. It differs from backstabs and ripostes because it can start from stealth and is built around a moment of weakness. He calls it a payoff at the end of a sword clash [S8].
- The Chained Ogre fight in Ashina Castle has two deathblows: you strip the health bar twice, each time with a fatal blow [S12]. Search-level: Samurai Gamers lists "number of deathblow markers: 2" for that fight [S24].

### 2.4 Prosthetic tools and combat arts
- Up to three prosthetic tools can be equipped. Shuriken do extra damage to airborne enemies and briefly stun them. Fire stuns red-eyed enemies. Firecrackers stagger humanoid enemies and reset their AI. Tools cost spirit talismans, which the analyst calls an unreliable resource and wants replaced by per-tool uses that reset at idols [S1].
- Takeaway: the tool kit gives answers to specific problems (an air attack, a fire-weak foe). This is what makes "one more try" feel like a puzzle, not a repeat.

### 2.5 Enemy design: three tiers
The analyst groups foes into grunts (basic AI, exploitable), humanoid bosses (best fit for posture and reaction) and non-humanoid bosses (erratic motion, posture is not the focus, big bodies strain the camera). He names the Demon of Hatred as the clearest clash [S1]. **Inference:** posture duels work best against human-shaped foes with readable swings. Beasts and giants need a different test.

### 2.6 Difficulty as design
- Miyazaki says resurrection does not make the game easier. Difficulty was built around it, so players can die at any moment. It also keeps the pace up when a ninja fights on a razor's edge [S2].
- Miyazaki: optional bosses will be tough, and the team wants death to stay meaningful through a new mechanism [S8].
- The team dropped corpse runs because they felt messy and raised the stakes too high. A new kind of death penalty was meant to keep players wary [S8]. This is a direct contrast with Asura's Path, which still has a one-run Essence recovery (CONTEXT.md).
- Search-level: PC Gamer argues difficulty is about progress lost per death and the time spent re-running areas, not just the death count [S19].
- Search-level: the Backloggd review says resource loss comes close to a full negative feedback loop, though the resources are not important [S19 search results].

## 3. Why people keep playing

### 3.1 The "one more try" loop
- **Short, specific lessons.** Each attempt teaches one thing: which attack is perilous, which opening to take. Kotaku describes learning moves, then many deaths before the "real fight" begins [S19 search results]. Kotaku's own reviewer says repetition made it click [S7].
- **Clear feedback.** The red deathblow marker, the posture bar and the perilous warning tell you what happened and what to do next [S10]. **Inference:** a loss is never random, so retrying feels fair. Den of Geek's complaints about input trouble show what happens when it does not [S9].
- **Near-win bias.** Den of Geek's reviewer kept retrying because victory always seemed close [S9].
- **Short loss, quick return.** Resurrection lets you re-engage on the spot without a walk [S2]. The Chained Ogre fight took one reviewer about 50 deaths, which shows the loop works even when the wall is high [S9].

### 3.2 Healthy loops (keep)
| Loop | Evidence | Type |
|---|---|---|
| Mastery of the posture duel | [S1][S7][S9][S11] | Mastery |
| Curiosity: hidden beads in banner walls, attics, ponds, reached by grappling or diving | Of 40 beads, 10 are hidden or found in the world [S4] | Curiosity |
| Choice of approach | Poison pit, stealth, tools [S2][S7] | Mastery and agency |
| Finite upgrades that reward skill | Beads and skill points are finite [S11] | Mastery |
| Sharing tactics | **Unverified:** I found no source on this. It is a common pattern in the genre. | Social |

### 3.3 Exploitative loops (Sekiro mostly avoids; Asura must too)
- Sekiro has no random drop tables for power, no daily streaks and no paid power in the sources I read. Beads are fixed: 40 total, 29 from mini-bosses, 10 hidden, 1 bought from a merchant for 1,400 sen [S4].
- The nearest thing to a pressure loop is death loss: dying costs money and experience, and lost experience cannot be recovered [S7][S9]. Unseen Aid softens it. Critics split. Kotaku found the penalty trivial by mid-game [S7]. Den of Geek found it harsh for casual players [S9].
- **Recommendation for Asura (inference):** do not add fear-of-loss that a young player feels as punishment. Keep Essence loss as one recovery run, add a free resurrection per rest (proposal 9), and never sell revives.

### 3.4 Dragonrot: death as a social consequence
Facts, with confidence:
- Only a true death can trigger it. The first death after each rest is an automatic resurrection and does not cause Dragonrot [S6].
- Chance rises with repeated deaths. TheGamer says most players get their first Rot Essence around 10 deaths [S6]. GameWith, one site, says the first spread is certain after the first 4 deaths and the next comes after 16 deaths following a cure [S14]. Treat the numbers as one site's findings.
- Infected NPCs have trouble speaking to you, which halts their quests. They do not die [S6]. Example: one NPC will not give the bell needed to enter Hirata Estate while infected [S6].
- Each spread gives a Rot Essence item that names the sick NPC. It lowers your chance of Unseen Aid [S14].
- Cure: bring Emma a blood sample, get a Dragon's Blood Droplet, use it at a Sculptor's Idol to cure all sick NPCs at once. Only 17 droplets are found per playthrough, but merchants restock them, so supply is near-unlimited [S6].
- Player view: a minor annoyance. It blocks some questlines, does not affect endings, and one droplet cures everyone [S13]. Critic view: anticlimactic, with limited effect on the world [S7].
- Design verdict (inference): the idea is strong, because your failure leaves a mark on the people around you. The execution is weak, because the cost is cheap and invisible. The best part to keep is the **visible, named consequence**. The part to drop is the **drop in aid chance**, which punishes the player who is already struggling.

## 4. Multiplayer

**What exists:** Nothing official. Den of Geek notes there is no multiplayer help, unlike earlier FromSoftware games [S9]. Kotaku's mod coverage says the game is a solitary experience by design, with combat built around one-on-one duels [S5].

**The fan mod (Sekiro Online):**
- Made by the independent developer LukeYui. Up to six players, with invasions like Dark Souls and friends summoned as phantoms. PC only, Steam version only [S5].
- Invaders and phantoms scale to the local player's level. One example: a player with 40 attack power faces an opponent with 1, and each side hits as if the other had the local player's stats. The developer called this the best compromise found [S5].
- The mod is described as unstable beta, and the developer compared early play to playing with very high ping [S5]. Search-level: GamesRadar, PC Gamer, Shacknews and Siliconera cover the release in 2020 [S17][S18]. Search-level: the Nexus page says development stopped and a new version was in progress as of 9 March 2025 [S5 search results]. I could not open the Nexus page (403).
- **What players love (limited evidence):** the existence of it. Kotaku's article frames it as filling a gap for players who missed asynchronous play [S5].
- **What they hate:** bugs, and the design clash: Sekiro is "heavily PvE-oriented", so balancing multiplayer is hard [S5].
- **Fan requests:** I found no reliable thread listing what fans asked for. Reddit was blocked from my search tool, and the one Steam thread I opened was about Dragonrot [S13]. **Unverified.**

**Lesson for Asura (inference):** a posture duel is built for 1 v 1. Adding a second player changes the math. Scale the foe's bars and keep one clear target at a time.

## 5. Encounters and mini-bosses

### 5.1 Counts and types (what is known)
- The Fextralife wiki lists **30** mini-bosses in one alphabetical list. Most entries do not name an area. They do not respawn once killed. They "drop some of the best loot" [S3].
- Named examples by area [S3]:
  - Ashina Outskirts: a general.
  - Ashina Castle: a gate leader and a general.
  - Dojo and tower: elites and a spear-wielder.
  - Senpou Temple: an armored warrior and a centipede.
  - Sunken Valley and Gun Fort: a great serpent, two "snake eyes" fighters, a long-arm centipede.
  - Fountainhead Palace: a mist noble, a bull, a leader, a great carp.
- One search result claims 17 bosses and 19 mini-bosses; another list gives 30. Counts depend on what a source calls a mini-boss. **Unverified which is right.** For Asura's design, only the shape matters: many more mini-bosses than bosses.
- Archetypes visible in the lists (inference from [S3][S12]): a named human general or elite, a hulking brute (the Chained Ogre), a beast or creature, a fighter-pair, a stealthy hunter, a ranged or gun-fort fighter.
- Kotaku's critique: many mid-bosses feel the same. They rarely force a new tactic [S7].

### 5.2 Rewards and the bead path
- 40 prayer beads exist. Four beads let you boost health and posture at a Sculptor's Idol [S4].
- Of the 40: **29** come from mini-bosses, **10** are hidden or found in the world, **1** is bought (bead 12, 1,400 sen) [S4]. All ten late-game beads (31 to 40) are mini-boss drops [S4].
- Some beads sit behind story choices or post-game conditions [S4].
- The Chained Ogre drops a bead and a passive skill (Shinobi Medicine, three ranks) [S12].
- **Meaning:** mini-bosses are the real progression path. A player who skips them is weaker in vitality and posture. This is how the game replaces level grinding with skill gates [S11].

### 5.3 Two marks and the stealth opener
- Bosses and many mini-bosses have two deathblow marks [S10][S12][S24].
- Search-level: guides say an unaware deathblow can strip one mark (about half the health bar) once, and that if you retreat the enemy recovers [Gamingbolt, S21]. One guide says the Ashina Outskirts variant needs only one deathblow and can be stealthed. Another says the armored warrior cannot be stealth-killed. Guides disagree, so verify per enemy.
- Stealth is "supplemental", not the core, says Miyazaki per search-level coverage [S15]. Reviewers agree it is the weakest part [S7][S11].

### 5.4 Placement and pacing
- Mini-bosses stand at gates, in side rooms and in dead ends. The Chained Ogre sits in a lower hall of the castle, optional and unlocked after finding three artifacts for the story [S12].
- Pacing effect (inference): each region has a few mini-bosses between its idols and its boss. The first one, the Ogre, was a wall for one reviewer at about 50 deaths [S9], so it also works as a skill check before the world opens up.
- Search-level on recurrence: grapple-enabled routes let you bypass or approach from above [S2][S11][S16].
- Recurrence in time: **I found no source giving fights per hour.** For Asura I propose a design target in section 6.

## 6. Adaptation to Asura's Path

Names below are display-name suggestions only. Persistent ids never change. Lore hooks use the approved premise: six sovereigns chained to the broken pillars, the seventh seat, vows, bells, bowls, ore and the Emissary's borrowed body. Per `story-grimdark.md` section 3, I use patterns only: a consequence that outlives its cause, the soldier's-eye view, witness. I do not state why the seventh vow failed or whether resting the six opens the Abyss.

Build size: S = a few days or less of one system; M = a week or two; L = a month or more. These are my estimates (inference).

### P1. Two-knot mini-bosses
- **Player sees and does:** a mini-boss shows two glowing knots beside its bar. You break its posture to finish one knot, then do it again. Two clean finishes win the fight.
- **Attaches to:** existing stance break and posture; all new foes.
- **Why:** two marks give a fight a clear middle and an end, which is what makes Sekiro's duels readable [S10][S12].
- **Size:** M.
- **Dependencies:** the stance-break finisher (built); a new mini-boss template.
- **Roblox note:** keep marks as a server-owned counter replicated to the client; the HUD only displays it. Large text and a shape, not just color, so it reads on phones.

### P2. The quiet opener
- **Player sees and does:** if you reach a mini-boss unseen, from a rope perch or around a pillar, you can land one opening strike that finishes one knot. If it sees you first, it is a normal fight.
- **Attaches to:** Bellwood and Amberfall (roofs, bridges, rope), plus the Saltreach ruins.
- **Why:** a stealth opener adds a choice at the start of a fight without making stealth the main game [S2][S8]. Keep it a one-time bonus, because stealth drags if it must be repeated [S7][S11].
- **Size:** M.
- **Dependencies:** a detection state on foes; P1.
- **Roblox note:** do the "unseen" check on the server so exploits cannot fake it. Keep it a single use per fight and make it cancel on sprint, so it works with touch controls.

### P3. Vow beads (progression that is not mob farming)
- **Player sees and does:** each mini-boss drops a Vow Bead. Every four beads you rest at an incense altar to "tie a knot", which adds a fixed bump to maximum health and posture capacity.
- **Attaches to:** Lin's censer altars, `PostureCapacity`, level pacing in `level-hours.md`.
- **Why:** 29 of 40 Sekiro beads come from mini-bosses, which makes them the real upgrade path, finite and skill-gated [S4][S11]. Asura's own pacing note says past level 10 a level takes 2 to 5 hours of mob farming (CONTEXT.md). Beads give a second path.
- **Lore hook:** the beads are fragments of the vows the six swallowed; carrying them is carrying someone's promise. Gao can say the beads "ring flat" in the seventh bell's tone.
- **Size:** M.
- **Dependencies:** a bead count must be saved. Profiles use Schema version 4, so **adding a field is a schema change and needs the lead's decision**. Alternative with no schema change: store bead ids inside an existing flag set (proposal; the lead must confirm).
- **Roblox note:** server grants each bead id once per profile; beads cannot be traded or sold. No paid beads, ever.

### P4. Area guards: a roster of about 18 to 24
- **Player sees and does:** each region has three or four named guards between its altars, each on a different attack pattern. Some sit on the road, some in side rooms.
- **Attaches to:** all seven regions; the Hollow-Bell Warden is the first of the set.
- **Why:** Sekiro lists around 30 mini-bosses against about 17 to 19 bosses (counts vary by source) [S3]. Asura has one named elite today (CONTEXT.md). The world is thin on foes.
- **Roster idea (proposal):**
  - Bellwood: Hollow-Bell Warden (existing), a cracked-bell captain, a sworn gate-keeper.
  - Amberfall: a bridge sentinel, a cliff-monastery bell-ringer.
  - Saltreach: a grave-robber captain (P5), a cistern thief-master.
  - Frostmere: an ossuary warden, a frozen fisher.
  - Ashen Stair: a chained-rock brute, a guard-post captain.
  - Vesperhold: a charnel keeper, a Chapter exile.
- **Target cadence (inference, not sourced):** one guard per 10 to 15 minutes of travel.
- **Size:** L in total, S per guard once the template exists.
- **Dependencies:** P1, P7.
- **Roblox note:** use a shared model rig with swappable weapon and a data table, to keep memory and streaming cost low on mobile.

### P5. Grave robbers and the Compact collector
- **Player sees and does:** in Saltreach and Vesperhold you meet diggers who plunder graves for ore-bearing relics. Their captain is a mini-boss who fights with a pick-staff and thrown salt.
- **Attaches to:** the Salt Compact (wants the sovereigns chained so ore keeps seeping), the Ossuary Chapter ("grave robbers" is the Chapter's name for the Compact). This is the creator's requested grave-robber mini-boss.
- **Why:** it uses the faction incentive map already written and matches the "bandits and grave robbers" ask. Sekiro's mini-bosses are human generals and elites tied to a place and its politics [S3].
- **Lore hook (soldier's-eye view):** the captain carries a ledger of bone-counts, and a page shows which grave was robbed. The Chapter's side quest asks for the ledger.
- **Size:** M.
- **Dependencies:** P1, P4.
- **Roblox note:** keep the language factual; no gore on the bodies. The "grave" prop should read as old bones in cloth, in line with a young audience.

### P6. Veterans: old guards return as common foes
- **Player sees and does:** after you beat a region's first guard, a weaker version of its type appears as a common foe in later regions. You meet the brute again and it is now a plain enemy.
- **Attaches to:** the foe roster (four foes today); AI and spawn tables.
- **Why:** PCGamesN says early mini-bosses becoming ordinary foes is proof the player has grown [S11]. It also fills the thin roster cheaply.
- **Size:** S.
- **Dependencies:** P4.
- **Roblox note:** reuse the same rig and animations to protect memory budget; lower foe counts per cell on mobile.

### P7. One lesson per guard
- **Player sees and does:** each guard teaches or tests one counter: a thrust, a sweep, a grab, a beast lunge. No two guards in the same region test the same one.
- **Attaches to:** perilous attacks and guard and deflect.
- **Why:** Kotaku's main criticism is that mid-bosses feel like near-duplicates that rarely change your tactics [S7]. The Chained Ogre test works because it is a different kind of problem (grabs, flips) [S12].
- **Size:** S as a design rule; M to build the variety.
- **Dependencies:** none.
- **Roblox note:** document the counter per guard in a data table so QA can test one per region on phone and PC.

### P8. Readable warnings (sound and shape)
- **Player sees and does:** each perilous attack gets its own bell tone and a glyph shape. A thrust sounds different from a sweep. The glyph fades in and out slowly.
- **Attaches to:** `audio-hooks-map.md`, perilous attacks, HUD.
- **Why:** Sekiro's feedback is clear because every state has a marker [S10]. Den of Geek's complaints about unfair-feeling parries show the cost of unclear feedback [S9].
- **Size:** S.
- **Dependencies:** audio hooks; ElevenLabs SFX allowed.
- **Roblox note:** **no flashing.** Ramps must be at least 0.35 s with at most 0.05 change in relative luminance (`src/shared/EffectsPreference.luau`). Offer a shape-only mode for players who mute audio on mobile.

### P9. Borrowed Breath (one free resurrection per rest)
- **Player sees and does:** the first time you die after resting at an altar, you rise on the spot with part of your health, and the foe keeps what it lost. A second death works as today: your Essence drops where you fell.
- **Attaches to:** death handling, incense altars, the Emissary's borrowed body.
- **Why:** Miyazaki says resurrection keeps risky combat flowing and does not make the game easier [S2]. TheGamer confirms the first death after rest is a free resurrection [S6]. It makes mini-boss retries cheaper.
- **Lore hook:** the ferryman counted six chains around its heart and lent it a body. The breath is borrowed, so it is spent once per rest.
- **Size:** M.
- **Dependencies:** the death handler and recovery run, which sit close to combat and progression and must not break; Play check needed.
- **Roblox note:** keep the "has breath" flag on the server and reset it at rest only. Never sell or restore it with Robux. For the young audience, show the state clearly.

### P10. Short runbacks
- **Player sees and does:** every guard arena has an altar close by, and a shortcut gate opens from the far side so the way back is short.
- **Attaches to:** Lin's altars, level layout in each region.
- **Why:** PC Gamer's argument, at search-level, is that difficulty is about progress lost and time spent re-running [S19]. Miyazaki dropped corpse runs as messy [S8].
- **Design target (proposal, not sourced):** a walk from altar to arena of roughly 20 to 40 seconds.
- **Size:** M.
- **Dependencies:** world placement for each guard.
- **Roblox note:** streaming means a short path loads faster; place altars so the arena streams in before the player arrives.

### P11. The Ferryman's Tally (a visible death consequence)
- **Player sees and does:** each time you truly die, a small chime marks a count. After several deaths a named NPC, such as the Hermit's stall or a villager, goes quiet: "The count follows you. Ask Lin to light a censer." Lin clears it at an altar for free.
- **Attaches to:** Lin, townsfolk in Qasr Melh, the objective card.
- **Why:** Dragonrot's best idea is that your failure touches other people [S6][S13]. Its weakness is that it is cheap and easy to ignore [S7][S13]. A named, visible mark with a short in-world fix keeps the idea and drops the cost to aid chance [S14].
- **Lore hook (consequence outlives its cause):** the ferryman counts. Every death is a tally mark in the book the Ossuary Chapter keeps. Do not say why the count matters.
- **Size:** M.
- **Dependencies:** dialogue flags (set-only); a death counter held in memory, not saved, to avoid a schema change.
- **Roblox note:** **do not punish young players for dying.** The mark must be recoverable in under a minute, must never lock a quest permanently, and must never reduce drops or revives. It should not stack shame; make the NPC's line kind.

### P12. Bell-rope anchors (vertical traversal)
- **Player sees and does:** glowing rope points on bells, beams and cliff posts let you swing or climb to roofs and ledges with one button.
- **Attaches to:** Bellwood terraces and gatehouses, Amberfall rope bridges and cliffs, Ashen Stair.
- **Why:** Miyazaki says the levels were built with the grappling hook in mind (search-level, [S15]) and that verticality made exploring dynamic [S2]. It also enables P2 and hidden items (10 of 40 beads were hidden) [S4].
- **Size:** L.
- **Dependencies:** camera and character movement code; a way to mark points.
- **Roblox note:** use `workspace:Raycast` with `RaycastParams` to find anchors, and `AlignPosition` or `LinearVelocity` for movement, never BodyMovers. Validate range on the server. On mobile use one context button; no aiming.

### P13. Small road stories
- **Player sees and does:** six short quests of three to five steps each, with one human problem and one choice. A ferry-keeper wants a bell rung for a drowned son; a bone-collector wants a grave found.
- **Attaches to:** the dialogue system, the objective card, lore tablets, the Bell quest (the one voiced quest).
- **Why:** Sekiro's NPC quests are small and tied to its themes, and some change how the endings play out (search-level [S22]). Players saw Dragonrot's quest blocking as a real effect on those stories [S6].
- **Lore hook:** each is a soldier's-eye story of a vow that outlived its cause. Pay with a lore line, a bead-like trinket, or ore, never rare power.
- **Size:** S each; M for six with voice.
- **Dependencies:** story flags, voice budget (ElevenLabs only; check usage first per the standing rule).
- **Roblox note:** keep text short for small screens; use the existing one-step objective card with a waypoint.

### P14. Small choices change the ending's last scene
- **Player sees and does:** the quests in P13 set flags. At the end, Cross or Remain shows small differences: a lit lantern, a bell hung or left down.
- **Attaches to:** `EndingRules`, the flag set.
- **Why:** quest choices that touch the endings give small stories weight [S22 search-level]. Asura already has set-only flags.
- **Size:** S.
- **Dependencies:** P13; no change to the ending's core rules or rewards.
- **Roblox note:** flags only, no extra saved fields beyond the flag set.

### P15. Echoes: replay a beaten guard
- **Player sees and does:** at an altar you can ask Lin for an "echo" of a guard you defeated. It fights as before, shows its pattern in slow-motion hints, and gives no reward.
- **Attaches to:** the Sparring Phantom (training only today), Lin.
- **Why:** Sekiro has an NPC you can practice on [S11]. Practice with no loss supports the retry loop [S9]. It turns a wall into a skill you can rehearse.
- **Size:** M.
- **Dependencies:** P4.
- **Roblox note:** run each echo in a private instance space or a cell far from the lobby; make it safe for mobile by capping foe count to one.

### P16. Two-player guards (shared, scaled)
- **Player sees and does:** a friend can join you at a guard. The guard gains a third knot and more posture, and either of you can lift the other once after a fall.
- **Attaches to:** shared servers today; co-op is not designed yet (CONTEXT.md).
- **Why:** Sekiro offers no co-op [S5][S9], and the mod's lesson is that scaling is the only way to keep 1 v 1 design working with extra players [S5].
- **Lore hook (witness):** a second Emissary-shaped silhouette appears briefly, the "witness" who watches a vow kept.
- **Size:** L.
- **Dependencies:** a party system, which is not designed; the two-player Play check is not yet done.
- **Roblox note:** server-authoritative scaling by player count; party via friends only; test latency. Keep rewards per player so nobody must carry.

### P17. Gentle assists, optional vow-weights
- **Player sees and does:** two toggles. "Gentle" widens the deflect window a little. "Vow weight" is a self-imposed handicap (for example, no healing gourd) that pays a cosmetic only.
- **Attaches to:** combat settings; cosmetics.
- **Why:** reviewers say the difficulty limits the audience [S9][S11], and the design argument is that compromise would harm the core [S11]. Assists that do not change rewards avoid that trade-off. Cosmetic-only prizes keep the loop healthy.
- **Size:** M.
- **Dependencies:** combat timing tables; cosmetics list.
- **Roblox note:** young players and a wide device range make assists a safety net. Keep leaderboards and ranked duels on default settings.

## 7. What not to copy

**Intellectual property (principles only):**
- Do not copy Sekiro's names (the characters, places, and the Ogre, Dragonrot, Mikiri, Unseen Aid and similar), story, art, music, levels or UI. Rebuild the principles with bells, bowls, pillars, ore, vows and the six sovereigns.
- Do not mirror the red deathblow marker art, the specific idol and sculptor motif, or the iconic posture-bar look. Use your own shapes (knots, a bell-shaped meter).
- The shinobi-with-prosthetic-arm toolkit is a Sekiro signature. Take only the idea that tools answer specific problems [S1].

**Does not fit Roblox or a young audience:**
- **Heavy loss on death.** Lost experience that cannot be recovered [S9] and an aid chance that falls as you die [S14] hurt struggling players. Skip both.
- **Dragonrot's cost on quests.** A quest blocked by your deaths can feel like blame. P11 keeps the mark and removes the lock.
- **Stealth as a main mode.** Reviewers rate it the weakest system [S7][S11]. Keep P2 small.
- **Duplicate mid-bosses** [S7]. Use P7.
- **Beasts and giants in a posture-duel game** need a different test, or the camera and the duel clash [S1].
- **Strict 1 v 1 design** without scaling in a game with shared servers [S5].
- **Anything tied to money:** no paid beads, revives or marks. Paid random items fall under Roblox policy, and the project has retired paid progression.
- **Flashing effects.** Follow `EffectsPreference.luau` limits.
- **Gore and body horror** beyond what a young audience can see; the grave-robber theme should read as old bones and cloth.

## 8. Sources

Date read for all: 2 to 3 December 2026. "Read" = page opened. "Search-level" = I only saw the search summary, so treat claims as unverified.

| # | Source | URL | Status |
|---|---|---|---|
| S1 | Game Developer, "How I Broke Sekiro: Shadows Die Twice" (design analysis) | https://www.gamedeveloper.com/design/how-i-broke-sekiro-shadows-die-twice | Read |
| S2 | PlayStation Blog, "Interview: Miyazaki on the Limbs and Lore of Sekiro" (13 Jul 2018) | https://blog.playstation.com/2018/07/13/interview-miyazaki-on-the-limbs-and-lore-of-sekiro-shadows-die-twice/ | Read |
| S3 | Fextralife Sekiro wiki, "Mini-Bosses" | https://sekiroshadowsdietwice.wiki.fextralife.com/Mini-Bosses | Read |
| S4 | Push Square, "All Prayer Bead Locations" (2019) | https://www.pushsquare.com/news/2019/04/guide_sekiro_shadows_die_twice_-_all_prayer_bead_locations | Read |
| S5 | Kotaku, "Sekiro Multiplayer Mod Lets Friends Die Horribly Together" | https://kotaku.com/sekiro-multiplayer-mod-lets-friends-die-horribly-toget-1843265922 | Read |
| S6 | TheGamer, Sekiro Dragonrot cures and facts | https://www.thegamer.com/sekiro-shadows-die-twice-dragonrot-cures-facts/ | Read |
| S7 | Kotaku, "Sekiro: Shadows Die Twice, The Kotaku Review" | https://kotaku.com/sekiro-shadows-die-twice-the-kotaku-review-1833579694 | Read |
| S8 | Game Informer, "Hidetaka Miyazaki on the inspirations behind Sekiro, avoiding stagnation" (24 Jan 2019) | https://www.gameinformer.com/2019/01/24/hidetaka-miyazaki-on-the-inspirations-behind-sekiro-avoiding-stagnation-and-the | Read |
| S9 | Den of Geek, "Sekiro: Shadows Die Twice Review, Game of the Year Revisited" | https://www.denofgeek.com/games/sekiro-shadows-die-twice-review/ | Read |
| S10 | Activision support, "Sekiro game mechanics" | https://support.activision.com/no/sekiro/articles/sekiro-shadows-die-twice-game-mechanics | Read |
| S11 | PCGamesN, "Sekiro: Shadows Die Twice review: an empowering action masterpiece" | https://www.pcgamesn.com/sekiro-shadows-die-twice/review | Read |
| S12 | Gamepressure, "Chained Ogre 2 (Ashina Castle)" | https://www.gamepressure.com/sekiro-shadows-die-twice/chained-ogre-2-ashina-castle/z7c112 | Read |
| S13 | Steam Community discussion on Dragonrot | https://steamcommunity.com/app/814380/discussions/0/1850323802582814919 | Read (player discussion) |
| S14 | GameWith, "Dragonrot and Rot Essence" | https://gamewith.net/sekiro/article/show/8517 | Read |
| S15 | Stevivor, "Hidetaka Miyazaki on Sekiro's level design verticality" | https://stevivor.com/features/interviews/hidetaka-miyazaki-on-sekiros-level-design-verticality | Search-level (page returned 403) |
| S16 | TweakTown, "Sekiro's verticality adds tons of freedom" | https://www.tweaktown.com/news/64498/sekiro-shadows-die-twices-verticality-adds-tons-freedom/index.html | Search-level (403) |
| S17 | PC Gamer, "Sekiro multiplayer mod adds Souls-style co-op and PvP" | https://www.pcgamer.com/sekiro-multiplayer-mod-adds-souls-style-co-op-and-pvp-invasions-included | Search-level (body not returned) |
| S18 | GamesRadar, Sekiro mod adds invasions and summonings | https://gamesradar.com/sekiro-shadows-die-twice-mod-adds-dark-souls-style-invasions-and-summonings | Search-level |
| S19 | PC Gamer, "Is Sekiro too hard?" and "I am never going to finish Sekiro" | https://www.pcgamer.com/is-sekiro-too-hard/ and https://www.pcgamer.com/uk/i-am-never-going-to-finish-sekiro-shadows-die-twice | Search-level (bodies not returned) |
| S20 | Twinfinite, "Dragonrot Disease Explained in Sekiro" | https://twinfinite.net/guides/sekiro-dragonrot-explained-what-how-cure/ | Search-level (403) |
| S21 | GamingBolt, Sekiro boss guide (Chained Ogre, Armored Warrior, Snake Eyes Shirafuji) | https://gamingbolt.com/?p=392876 | Search-level |
| S22 | GamesRadar, "Sekiro endings explained" | https://www.gamesradar.com/sekiro-endings-good-bad-shura-immortal-severance-purif/ | Search-level (404 on fetch) |
| S23 | Newsweek, Dragonrot cure and Emma | https://www.newsweek.com/entertainment/video-games/sekiro-shadows-die-twice-cure-dragonrot-rot-essence-emma-1371505 | Search-level |
| S24 | Samurai Gamers, Chained Ogre mini-boss guide | https://samurai-gamers.com/sekiro-shadows-die-twice/chained-ogre-boss-guide/ | Search-level |

Gaps (stated plainly):
- No Reddit or forum thread about fan multiplayer requests was reachable. Reddit was blocked from my search tool.
- No source gave the number of mini-boss fights per hour of play, or the size of the posture numbers. The Game Developer analyst's drain thresholds are an eyeball estimate [S1].
- Sekiro's side-quest and ending details are search-level only [S22]. A later pass should open the GamesRadar or GameSpot endings guide.
- No GDC talk on Sekiro was found. The developer voice comes from two interviews [S2][S8].

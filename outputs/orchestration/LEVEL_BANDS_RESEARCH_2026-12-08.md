# Level bands: research and decisions (8 December 2026)

This answers the three creator questions in [LEVEL_BANDS_2026-12-08.md](LEVEL_BANDS_2026-12-08.md). The creator said: "research and do what you think is best and based on other successful games". It is a recommendation. No game or test file was changed. Region names: Bellwood is `Forest`, Frostmere is `Snowfields`, Amberfall is `GoldenRavine`, Saltreach is `AridBasin`, the Ashen Stair is `MountainAscent`.

## 1. Decisions

### Q1. Should the sigil count forge tiers? Yes.

- **Power = AsuraLevel + the reinforcement tier of the weapon in hand.** One tier counts as one level. The server already publishes the tier as `AsuraReinforce` (0 to 10).
- Region sigils compare power with the band minimum. The four boss levels (Shen 6, Twins 8, Wu 9, Wyrm 10) use the same number when their markers are built.
- Bands and boss levels stay as they are. The HUD still shows "Lv. N". The sigil stays advisory and never blocks.
- Armour and vow beads do not count. Souls matchmaking counts soul level and weapon level and ignores armour (section 3). Our first armour is a large optional purchase (1,200); risk 8 covers it.
- Why weight 1. A tier adds 10% weapon damage for 250 to 2,000 Essence. A level adds one attribute point: 1.8% damage, or 6 health, or stamina and posture. In damage alone a tier is worth about five Strength points. It adds no health, and bosses test both. Weight 2 would show a level 4 player with a +3 weapon as power 10, gold at the Wyrm's court. Weight 1 never shows gold to someone who cannot survive the region.
- Why count it at all. The opening sends every player to Gao for the first tier: the bell errand's 205 plus the first monk's 45 pay exactly 250. Today that player reads ember one region early because they spent Essence the way the game told them to.

### Q2. How much should each region pay, and from where? Enemies, scaled by region.

- **Common foes and guard camps pay their base Essence times a region scale: Bellwood 1, Frostmere 1.5, Amberfall 1.5, Saltreach 2, Ashen Stair 2.5.** The scale is the cost of a level at the band's middle divided by the cost at level 3, rounded down to the half: 1,044 / 698 = 1.50, 1,427 / 698 = 2.04, 1,842 / 698 = 2.64. A kill then buys the same share of a level in every region.
- Per kill, rounded: a Monk pays 45, 68, 68, 90 and 113, and a Guard 80, 120, 120, 160 and 200 (Bellwood, Frostmere, Amberfall, Saltreach, Stair).
- The main roads after the Bellwood then pay **616, 840 and 913** in place of 410, 420 and 365. Frostmere's pays 700 in place of 465.
- Guard rewards scale too, which answers expansion D7. Base stays 60 a kill and 400 once. Hollow-Bell Warden: 60 and 400. Grave-Robber and Toll captains: 120 and 800. Quartermaster: 150 and 1,000. Camp foes: 40 becomes 80 in Saltreach and 100 on the Stair. The robber crews' drop (10 to 20) and their ceiling (60) take Saltreach's 2: 20 to 40, ceiling 120.
- **Every named place pays 50 times its region's scale once, when first discovered.** Landmarks and POIs count; caches do not. If every place is found: Bellwood 300, Frostmere 375, Amberfall 450, Saltreach 500, Ashen Stair 625. That is 2,250 in all, about half a boss. It rewards exploring, as Elden Ring's golden runes, Genshin's waypoints and Deepwoken's new places do.
- Bosses, tablets, bowls and the bell errand stay as they are. Boss pay already sits inside the reference range (section 2.6). Bowls were reviewed by the creator at 60 (D12).
- Result: a first-time player who follows the tracker meets each band on arrival with at least one point of power to spare, and gains two levels across Amberfall, Saltreach and the Stair instead of one.

### Q3. Is Shen's order and timing right? The order is stale.

- The long route was written when Shen fought at the summit barrier. Shen moved to the Bellwood lake (win-106, creator, 27 November). The tracker now tours all four regions and then sends the player back to the start. After the +1 forge, players arrive at about level 4 to 5, power 5 to 6, not level 5 to 7.
- **Make the Shen step level-aware.** Once the Bellwood's altars are kindled (through the Desecrated Cloister), the tracker names Shen as soon as power reaches 6. Until then it keeps naming the next route altar. If the route ends first, today's step stands.
- With the Q2 scale: a player who clears the whole Bellwood meets Shen right after it (power 6). A player who reads the road's tablets meets him after Amberfall. A player who only runs the road meets him around the end of Saltreach.
- Keep Shen 6, Twins 8, Wu 9 and Wyrm 10. Shen's 4,000 then lands in the middle of the tour, where income is thinnest. The court chain still holds after him (section 2.5).
- Precedent: Blox Fruits' compass marks the island whose quest giver suits your level. First bosses close the first area (Margit, Vordt). The Hero of the Grand Soul study found its first boss within ten minutes.

Confidence: high on Q1, medium-high on the size of the Q2 scale, medium on Q3's timing. Shen at power 6 needs a playtest (section 5).

## 2. Our numbers and the arithmetic

### 2.1 Level curve

A level costs `floor(150 * L^1.4)` (ProgressionRules.levelCost). AsuraLevel is 1 plus the attribute points above 10.

| Level | 1→2 | 2→3 | 3→4 | 4→5 | 5→6 | 6→7 | 7→8 | 8→9 | 9→10 | 10→11 |
|---|---|---|---|---|---|---|---|---|---|---|
| Cost | 150 | 395 | 698 | 1,044 | 1,427 | 1,842 | 2,286 | 2,756 | 3,251 | 3,767 |
| Total to reach the next level | 150 | 545 | 1,243 | 2,287 | 3,714 | 5,556 | 7,842 | 10,598 | 13,849 | 17,616 |

### 2.2 Forge

A tier costs `floor(250 * (T+1)^1.5)` plus ore: +1 for 250, +2 for 707, +3 for 1,299, +4 for 2,000. Running totals: 250, 957, 2,256. Each tier multiplies Strength and Dexterity damage by 1 + 0.1 × tier (ProgressionRules.stats). One level is one point: +6 health from Vigor, +1.8% damage from Strength or Dexterity, +2.5 stamina and +1.5 posture from Endurance.

### 2.3 Income today, first visit, one pass

Foe groups are Overworld.luau's encounter groups (lines 212 to 248) at WorldDefinitions' pay: Monk 45, Guard 80, captain 60 a kill and 400 once, camp foe 40.

| Region | Main-road foes | Other foes | Guard camps | Tablets | Other, once | Full sweep |
|---|---|---|---|---|---|---|
| Bellwood | 795 | 170 (river ravine) | Warden 460 | 950 (Bamboo Shrine 450, Cloister 500) | bell errand 205 | 2,580 |
| Frostmere | 465 | 125 | none | none | bowl 60 | 650 |
| Amberfall | 410 | 45 | none | none | bowl 60 | 515 |
| Saltreach | 420 | 330 | Grave-Robber 580, Toll 540 | none | crews (repeatable) | 1,870 |
| Ashen Stair | 365 | 45 | Quartermaster 540 | 450 (summit) | bowl 60 | 1,460 |

Main-road groups: Bellwood 45, 80, 90, 80, 125, 125, 90, 160. Amberfall 80, 125, 125, 80. Saltreach 125, 90, 80, 125. Stair 125, 80, 160 (the White Pass branch also totals 365). Frostmere 45, 90, 80, 45, 125, 80. Bosses on first defeat: Shen 4,000, Twins 4,000, Wu 5,000, Wyrm 6,400 (BossRoster pays health × 4).

The Bellwood pays more than the next three regions together. That is the thin stretch the creator saw.

### 2.4 Arrival levels

Two first-time players. Both follow the tracker, kill every main-road group, do the bell errand and buy +1 at Gao as the opening asks.

- **Runner:** reads only the Pillars tablet the opening needs (100).
- **Reader:** reads every tablet on the road (950 in the Bellwood, 450 at the summit).

Cells show Essence earned, then level, then power (level + 1). The band minimum is in the second column. Scaled figures use the exact multipliers; rounding each kill moves them by a few Essence at most.

| Point | Min | Runner today | Reader today | Runner, scaled | Reader, scaled |
|---|---|---|---|---|---|
| Arrive Amberfall | 3 | 850, L3, 4 | 1,700, L4, 5 | 850, L3, 4 | 1,700, L4, 5 |
| Arrive Saltreach | 4 | 1,260, L4, 5 | 2,110, L4, 5 | 1,465, L4, 5 | 2,315, L5, 6 |
| Arrive Ashen Stair | 5 | 1,680, L4, 5 | 2,530, L5, 6 | 2,305, L5, 6 | 3,155, L5, 6 |
| End of tour (Shen today) | 6 | 2,045, L4, 5 | 3,345, L5, 6 | 3,218, L5, 6 | 4,518, L6, 7 |

What this shows:

- Today, by level alone, the runner reads ember at the Stair (L4 against 5). Counting the forge fixes that with nothing to spare.
- Today the runner gains one level across three regions (L3 to L4). So does the reader (L4 to L5). With the scale each gains two.
- With the scale, every arrival clears its minimum by at least one power.
- Places add up to 300 (Bellwood), 450 (Amberfall), 500 (Saltreach) and 625 (Stair) on top. A road player finds some of them. If found, the reader reaches the Stair at L6.
- Frostmere: the runner arrives at 850 (L3, power 4, minimum 3) and leaves at about 1,550 with the scale.
- A reader who never forges: 1,950, 2,360, 2,780 and 3,595 today, so L4, L5, L5, L5. The last is 119 short of L6.

### 2.5 Shen timing under the Q3 rule

| Player | Power 6 reached | Shen comes |
|---|---|---|
| Clears the whole Bellwood | 2,330 after the forge, L5 | right after the Bellwood, with or without the scale |
| Reader | 2,315, L5 (scaled) | after Amberfall (today: on reaching the Stair) |
| Runner | 2,305, L5 (scaled) | around the end of Saltreach (today: after the tour, at power 5) |

After an early Shen the player holds about 6,300 (L7, power 8 with +1). That meets the Twins' 8 before the rest of the tour adds anything. The Twins add 4,000 (L8, power 9: Wu's 9). Wu adds 5,000 (L10, power 11: the Wyrm's 10). Levels change only when the player spends at an altar, so each switch happens at the first altar where they buy the level.

### 2.6 Boss pay, in levels at the boss's gate

For the other games the level is a typical community figure [2], not a gate.

| Boss | Pay | Gate or typical level | Cost of that level | Levels |
|---|---|---|---|---|
| Shen | 4,000 | 6 | 1,842 | 2.2 |
| Twins | 4,000 | 8 | 2,756 | 1.45 |
| Wu | 5,000 | 9 | 3,251 | 1.5 |
| Wyrm | 6,400 | 10 | 3,767 | 1.7 |
| Margit (Elden Ring) | 12,000 | about 20 | 2,857 | 4.2 |
| Godrick (Elden Ring) | 20,000 | about 30 | 5,915 | 3.4 |
| Vordt (Dark Souls III) | 3,000 | about 20 | 2,857 | 1.05 |
| Abyss Watchers (Dark Souls III) | 13,500 | about 40 | 9,956 | 1.4 |

Ours sit inside the range, so boss pay stays.

### 2.7 Corrections to LEVEL_BANDS_2026-12-08.md

- "795 Essence, enough for L4": 795 reaches L3. L4 needs 1,243. With the road's tablets and the bell errand the Bellwood pays 1,950, which is L4.
- "Road arrival is 162 Essence short of L5" at the Stair: it depends on tablets. The runner has 1,680 after the forge (607 short). The reader has 2,530 (L5).
- "About L5–7" at Shen: today it is L4 to L5 after the forge, power 5 to 6.

## 3. What other games do

| Game | How it shows "under-levelled" | Does gear count? | How income avoids grinding |
|---|---|---|---|
| Elden Ring | No warning. Enemy health and damage are multiplied by an area tier (Limgrave 2 to 4, Leyndell 12) [1]. Community guides put West Limgrave at RL 1 to 15 with a +0 to +2 weapon and Stormveil at 30 to 40 with +3 to +4 [2]. | Matchmaking pairs soul level and weapon level. Typical pairs: RL 11 with +2, RL 34 with +7, RL 61 with +12 [3]. The weapon level used is the highest ever held [4]. | Kill pay rises by area: a Godrick Soldier pays 64 to 67, a Leyndell Soldier 345 to 773 [5][6]. Golden runes are one-time finds worth 200 to 10,000, larger in later areas [7]. Margit pays 12,000, Godrick 20,000 [8][9]. Level costs match Dark Souls III: 2,857 at RL 20, 21,472 at RL 60 [10]. |
| Dark Souls III | No warning. Areas pay more souls as they get harder. | Matchmaking uses soul level plus weapon upgrade level [4]. | Same cost curve as Elden Ring [11]. Vordt pays 3,000, the Abyss Watchers 13,500 [12][13]. |
| Sekiro | No levels. | Not applicable. | Attack Power rises only from boss memories (1 to 99) [14]. Health and posture come from Prayer Beads, four to a necklace. About 27 of the 40 come from mini-boss-type foes [15]. Power is never ground. |
| Destiny 2 | Each activity shows a recommended Power. Players up to 50 below still deal damage; past that, enemies show as immune. The window later widened to 100 [16]. | Power is the average of equipped gear. | Drops climb to a soft cap, then weekly Powerful and Pinnacle rewards add +3 to +6 each [17]. |
| Lost Ark | Raids have a hard item-level entry: Valtan Normal 1415, Hard 1445 [18]. | Gear is the level. | Not studied. |
| Diablo IV | Monsters show their level. Before Season 1 they matched the player. Later, World Tier III and IV monsters trail the player by up to five levels [19]. | Character level only. | XP rises 15%, 20% and 25% for monsters 1, 2 and 3+ levels above, and falls 10% per level below. World tiers add 20%, 100% and 200% [20]. |
| Genshin Impact | World Level rises with Adventure Rank: WL1 at AR 20 up to WL8 at AR 55, some steps behind quests [21]. | Character level and gear sit apart from AR. | One-time exploration pays Adventure EXP: statues, waypoints, one-time domains (200 to 500). Daily commissions pay 200 each plus 500 for all four [22]. |
| Blox Fruits (Roblox) | Each island has a level range: Starter 1 to 15, Jungle 15 to 30, up to Fountain City 625 to 700. The compass marks the island whose quest giver matches your level [23]. | Level only. | Quest EXP climbs steeply: 300 at level 0, 1.1 million at 250, 8.75 million at 700. A quest's level is the minimum to take it [24]. |
| Deepwoken (Roblox) | The starting island suits Power 1 to 7. Players grind to about 10 before leaving [25]. Power caps at 20 [28]. | Power comes from experience. Gear sits apart. | Experience comes from kills, from visiting new places and from artifacts [26]. |
| Arcane Odyssey (Roblox) | Chest loot is based on the player's level. Scroll chests give a treasure chart from level 40 [27]. Low confidence: one forum source. | Level only. | Not found. |
| Hero of the Grand Soul (Roblox) | Internal study: the first boss arrives within ten minutes (outputs/research/open-world-reference/HERO_OF_THE_GRAND_SOUL.md). | Not studied. | Not studied. |

What we take from them, in our own words:

1. Every levelled game raises income per kill with the area's level: Elden Ring about 5 to 12 times from Stormveil to Leyndell, Blox Fruits by orders of magnitude, Diablo IV through XP bonuses. Our flat 45 and 80 is the outlier. That is Q2.
2. Gear counts toward a power number in Destiny and Lost Ark. Souls matchmaking counts the weapon beside the level and leaves armour out. That is Q1.
3. Open worlds keep the warning advisory: Elden Ring shows none, Destiny shows a number, Diablo IV shows monster levels. Only MMO raids lock the door. Ours stays advisory.
4. One-time pay for exploring (golden runes, Genshin statues and waypoints, Deepwoken's new places) gives a first-time player a pace without grinding. That is the places pay.
5. Guides that point by level work. Blox Fruits' compass is the clearest case. That is Q3.

Sources:

1. https://eldenring.wiki.gg/wiki/Recommended_Level_by_Location
2. https://twinfinite.net/guides/elden-ring-recommended-areas-by-level/ and https://www.game.guide/elden-ring-areas-by-level (community estimates; they vary)
3. https://eldenring.wiki.fextralife.com/Summon+Range+Calculator
4. https://darksouls3.wiki.fextralife.com/Weapon+Matchmaking
5. https://eldenring.wiki.fextralife.com/Godrick+Soldier
6. https://eldenring.wiki.fextralife.com/Leyndell+Soldier
7. https://eldenring.wiki.fextralife.com/Runes
8. https://eldenring.wiki.fextralife.com/Margit,+The+Fell+Omen
9. https://eldenring.wiki.fextralife.com/Godrick+the+Grafted
10. https://eldenring.wiki.gg/wiki/Level
11. https://darksouls3.wiki.fextralife.com/Level
12. https://darksouls3.wiki.fextralife.com/Vordt+of+the+Boreal+Valley
13. https://darksouls3.wiki.fextralife.com/Abyss+Watchers
14. https://sekiroshadowsdietwice.wiki.fextralife.com/Attack+Power
15. https://sekiroshadowsdietwice.wiki.fextralife.com/Prayer+Bead
16. https://gamerant.com/destiny-2-power-level-scaling-challenge-shadowkeep/
17. https://www.shacknews.com/article/114391/all-powerful-gear-tiers-and-sources-in-destiny-2
18. https://www.playlostark.com/news/articles/lost-ark-academy-valtan
19. https://www.videogamer.com/news/diablo-4-season-1-level-scaling
20. https://www.purediablo.com/diablo4/Experience_Gain
21. https://mein-mmo.de/en/genshin-impact-how-to-increase-and-decrease-world-level,932142/
22. https://www.pcgamesn.com/genshin-impact/leveling-how-to-increase-adventure-rank-fast
23. https://beebom.com/blox-fruits-map-islands-locations/
24. https://bloxodes.com/wiki/blox-fruits/quests
25. https://deepwoken.fandom.com/wiki/Lower_Erisia (read through outputs/research/open-world-reference/DEEPWOKEN_COMPARISON.md; the wiki refused a direct fetch)
26. https://deepwoken.fandom.com/wiki/Power (same route)
27. https://forum.arcaneodyssey.dev/t/w-ws-in-complete-arcane-odyssey-help-doc/90000
28. https://web.roblox.com/games/4111023553/Deepwoken (game page, seen through a search result)

## 4. Change list, by file and owner

Line numbers are from the shared tree on 8 December. Other chats have uncommitted edits in Overworld.luau, Objectives.luau and RegionGates.luau, so match on the function names.

| # | File | Change | Owner | Last commits |
|---|---|---|---|---|
| 1 | `src/shared/RegionGates.luau`, `state` (lines 35 to 42) | Add `RegionGates.power(level, tier)` = level + tier. Give `state` an optional tier. Add `RegionGates.BossLevels = { GrandmasterShen = 6, TwinSentinels = 8, SovereignWu = 9, AzureWyrm = 10 }` so sigils, gate markers and the tracker read one table. | landmark-biome-loop | 1f93453 |
| 2 | `src/client/Controllers/RegionSigils.client.luau`, `level()` (lines 16 to 18) and the signal at line 60 | Read `AsuraReinforce` too, and reapply on its change. | landmark-biome-loop | 1f93453 |
| 3 | `tools/test_region_gates.luau` | Saltreach: L4 with +0 is gold, L3 with +1 gold, L3 with +0 ember, no tier behaves as today. | landmark-biome-loop | 1f93453 |
| 4 | `src/shared/ProgressionRules.luau` | Add `Rules.RegionEssence = { Forest = 1, Snowfields = 1.5, GoldenRavine = 1.5, AridBasin = 2, MountainAscent = 2.5 }`, `Rules.regionEssence(base, regionId)` (rounded; unknown region pays ×1) and `Rules.PlaceEssence = 50`. | expansion loop | 87561cb, 768e014, 1a8ae24 |
| 5 | `src/server/Services/AIService.luau`, line 1501 (mob spawn) and line 1959 (summoned mobs) | Pass `Rules.regionEssence(mob.Essence, region)` to `newAgent`. Leave the boss spawn (line 1601) alone. | expansion loop | ccb1f8e, da29dc9, d692b07 |
| 6 | `src/server/Services/WorldService.luau`, `grantMinibossReward` (from line 1427) | Scale `reward.Essence` by the guard's region in the store call (line 1445) and the cue (line 1455). | expansion loop | 0bd64eb, ccb1f8e, b1939d9 |
| 7 | `src/server/Services/WorldService.luau`, `discover` (lines 346 to 356) | Pass `Rules.regionEssence(Rules.PlaceEssence, place.Region)` to `RecordDiscovery` for landmarks and POIs whose Kind is not `Cache`. The store already pays once per id. Leave the read-find path (around line 1993) alone. | expansion loop | as row 6 |
| 8 | `src/shared/RobberCrews.luau`, lines 70 and 72 | Scale the drop (10 to 20) and `Ceiling = 60` by Saltreach's 2, or read the scale. | expansion loop | 0bd64eb |
| 9 | `src/shared/WorldDefinitions.luau` | No number changes; bases stay 45, 80, 40, 60 and 400. Note the region scale in the D7 comments. | expansion loop | 0bd64eb, a2b7acf, da29dc9 |
| 10 | Suites that assert pay outside the Bellwood: `tools/test_robber_crews.luau`, and check `test_party_scaling`, `test_party_strip`, `test_profile_integrity`, `test_quest_rules`, `test_compass_bearing`, `test_hearth_scene` | Update expected pay where a kill happens outside the Bellwood. The Bellwood's scale is 1, so its suites stay as they are. | expansion loop | per suite |
| 11 | `src/shared/Objectives.luau`: the `Facts` type (lines 7 to 27) and the route loop in `resolve` (lines 304 to 329) | Add `Power: number?`. In the loop, when the next unkindled altar is outside the Bellwood and the Sanctuary, `Overworld.Active` is set, Shen is not felled and `facts.Power >= RegionGates.BossLevels.GrandmasterShen`, break to the Shen block (lines 330 to 345). Without `Power`, nothing changes. | canon-world (route-and-boss slice) | 8b66385, 690d6da, b1939d9 |
| 12 | `src/client/Controllers/ObjectiveController.luau`, facts builder (lines 96 to 116) | Set `Power = RegionGates.power(AsuraLevel, tier)`; the tier is already read at line 101. The tracker refreshes on its timer, so no new signal is needed. | canon-world | cc08243, e020ade, 17d0e70 |
| 13 | `tools/test_objectives_overworld.luau` | Add: Bellwood kindled with power 6 gives `Boss:GrandmasterShen`; power 5 gives the next altar; no power gives today's order. The existing "route ends at Shen" check still holds. | canon-world | 17d0e70, b658140 |
| 14 | `outputs/orchestration/LEVEL_BANDS_2026-12-08.md` | Make the corrections in 2.7, link this file and mark the three questions answered. Run `python tools/obsidian_sync.py --path` on both files and link this one from the roster. | orchestrator | n/a |

Combat Systems: nothing. UI: nothing needed. An optional sigil label such as "Lv 4 · +1" is the game-ui-rebuild chat's call.

## 5. Risks, and what to playtest

1. **Shen at power 6** (L5 with a +1 weapon). This is the biggest unknown. Have three fresh players reach him through the new step. Count attempts and the time to the first win. If most need more than about eight tries, raise Shen's number to 7. That is one value in `RegionGates.BossLevels`.
2. **The mid-tour switch can feel like backtracking.** The reader goes Amberfall, back to the lake, then through Amberfall again. Time the walk from the Ravine Overlook altar to the lake. If it feels wrong, the simpler fallback is a fixed order: Shen right after the Cloister, with Shen's number lowered to 5.
3. **Farming.** At ×2.5 a Stair Guard pays 200. Death resets a region's foes, so an altar loop pays faster there. Elden Ring has the same thing. Watch for a loop that beats playing forward.
4. **Saltreach's full sweep grows from 1,870 to about 3,740,** mostly from the two captains at 800 each. Sweepers will be ahead of the Stair's band. That suits the genre. If it feels too generous, scale only the per-kill pay and leave the once rewards at 400.
5. **Parties.** Kill pay is set when a foe spawns, so party shares scale with it. Check that party scaling (more foe health per fighter) still feels fair. Run single-client and two-player checks separately, as the project requires.
6. **Places pay.** Landmarks reveal from 150 studs, so some pay when seen from the road. Profiles that already found a place get nothing; that only matters for test accounts. Check that no place id collides with a tablet or read-find id.
7. **Heavy forgers.** An L3 player with a +3 weapon reads power 6. Put one such character through Saltreach to check the gold sigil is honest.
8. **Armour buyers.** The Cinnabar Guard costs 1,200 and is not counted, so a buyer can read one band low for a region. Count armour only if playtesters complain.
9. **Route assumptions.** The tables assume every main-road group spawns once as listed and the player banks what they earn. Log Essence at each first kindle in Studio and compare with section 2.4.

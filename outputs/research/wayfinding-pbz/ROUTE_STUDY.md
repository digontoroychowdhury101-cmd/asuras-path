# Wayfinding route study: Phantom Blade Zero's first route, and an Asura's Path route

Research for two readers:
- the route the landmark loop builds next;
- canon-world's first route-and-boss slice.

Session pbz-wayfinding (`local_da4d4032-a841-448b-86d4-f0cc5d31f7c5`), 8 December 2026.

**Status:**
- **Checkpoint 1 (aabfa49):** sources and the traced route (sections 1 and 2).
- **Checkpoint 2:** containment, guidance tools, getting lost and lessons (sections 3 to 6).
- **Still to come:** the Asura's Path route (section 7) and the open checks (section 8).

**Scope:**
- The 3 Dec note `outputs/research/asuras-path-development/expansion/phantom-blade-zero.md` covers the game's combat and reviews, without video. This study covers routes only and does not repeat it.
- The reference game is studied for function and feel only. Section 6 will list what we must not take: names, places, characters, the red-thread look and bell checkpoints.

## 1. Sources and how to read the evidence

Evidence is written `url@mm:ss` for video and `page <url>` for written guides. Below, a video is shortened to its label, as in V1@06:56.

| Mark | Meaning |
|---|---|
| **(chapter)** | Where the uploader's chapter starts: usually the start of the leg toward the named place, not the arrival. |
| **(frame)** | I paused the video at that second in the built-in browser and looked at the frame myself. |
| **(caption)** | The video's own transcript at that second. These walkthroughs have no commentary, so the captions carry the game's dialogue. |

**Videos:**

| Label | Source | Use |
|---|---|---|
| V1 | Gamerpillar, full 100% walkthrough of the valley: https://youtu.be/1C5801LC7Ss (61:16, 2 Nov 2026) | Main timeline. Chapters, captions and frames checked. |
| V2 | Game Guides Channel, 100% collectibles, one chapter per Bell: https://youtu.be/jp2kioQxVzU (32:31, 31 Oct 2026) | Edited. Chapters, and one map frame. |
| V3 | ZaFrostPet, walkthrough: https://youtu.be/MZJnPIb84tE (62:46) | Chapters and captions. |
| V4 | Just Human, part 3: https://youtu.be/SfLYXO98kR8 | The whole valley map at 90%, and the load on the way out. |
| V5 | ZaFrostPet, all of the valley's Bells: https://youtu.be/3kr5QruNMHU | Chapter times, as a cross-check. |

**Written guides:**

| Label | Page |
|---|---|
| W1 | GrindnStrat, valley walkthrough: https://grindnstrat.com/?p=9510 |
| W2 | Into Indie Games, Against the Flow, part 1: https://intoindiegames.com/walkthroughs/phantom-blade-zero-against-the-flow-walkthrough-part-1/ |
| W3 | allthings.how, Red Thread Barrier: https://allthings.how/phantom-blade-zero-red-thread-barrier/ |
| W4 | allthings.how, Broken Puppet Valley Bell: https://allthings.how/phantom-blade-zero-broken-puppet-valley-bell/ |
| W5 | allthings.how, Bells: https://allthings.how/phantom-blade-zero-bells/ |
| W6 | allthings.how, map guide: https://allthings.how/phantom-blade-zero-map-guide/ |
| W7 | allthings.how, climbing walls: https://allthings.how/phantom-blade-zero-how-to-climb-walls/ |
| W8 | allthings.how, Jagged Steel boss: https://allthings.how/phantom-blade-zero-jagged-steel-boss/ |
| W9 | GamerFuzion, 13 things the game doesn't tell you: https://www.gamerfuzion.com/phantom-blade-zero-13-things-game-doesnt-tell-you-hidden-mechanics/ |
| W10 | patchcrazy, valley collectables: https://patchcrazy.co.uk/weeping-creek-valley-collectables-phantom-blade-zero/ |
| W11 | LDShop, valley guide: https://www.ldshop.gg/blog/action-games/phantom-blade-zero-weeping-creek-valley-guide.html |
| W12 | xboxplay.games, Red Thread Barrier: https://xboxplay.games/phantom-blade-zero/how-to-go-through-red-thread-barrier-in-phantom-blade-zero-77040 |
| W13 | GamerFuzion, progression guide: https://www.gamerfuzion.com/phantom-blade-zero-complete-progression-guide-every-region-quest-in-order/ |
| W14 | allthings.how, Crimson Forest Bell: https://allthings.how/phantom-blade-zero-crimson-forest-bell/ |
| W15 | GamerFuzion, missable quests before Crimson Forest: https://gamerfuzion.com/phantom-blade-zero-missable-quests-before-crimson-forest-weeping-creek-checklist/ |

**Reviews and interviews:**

| Label | Source |
|---|---|
| R1 | Tech4Gamers, 25 Jul 2024: a write-up of the director's GamesRadar interview, https://tech4gamers.com/phantom-blade-to-feature-seamless-map. The GamesRadar original did not load; only its headline was read: https://www.gamesradar.com/games/action-rpg/dev-behind-action-rpg-phantom-blade-zero-says-its-seamless-non-linear-map-is-just-like-the-souls-games-before-elden-ring |
| R2 | RPG Site, Tokyo Game Show 2025 hands-on: https://www.rpgsite.net/preview/18633-now-that-ive-seen-phantom-blade-zeros-structure-s-game-making-something-special |
| R3 | ComicBook.com review, 25 Oct 2026: https://comicbook.com/gaming/review/phantom-blade-zero-review/ |
| R4 | Digital Trends review, 14 Nov 2026: https://www.digitaltrends.com/gaming/phantom-blade-zero-review/ |
| R5 | iXBT.games review, 5 Nov 2026, the site's machine translation of the Russian original: https://ixbt.games/en/reviews/2026/11/05/obzor-phantom-blade-zero-krasivoe-razocarovanie.amp.html |
| R6 | Kotaku review, 13 Nov 2026: https://kotaku.com/phantom-blade-zero-the-kotaku-review-2000756640 |
| R7 | Shacknews review, 25 Oct 2026: https://shacknews.com/article/151138/phantom-blade-zero-review-score |
| R8 | Creative Bloq review, 26 Oct 2026; only the verdict box was readable: https://creativebloq.com/reviews/phantom-blade-zero-review-dark-wuxia-martial-arts-masters-with-an-apprentices-execution |
| PC Gamer | Headline only (eight hand-painted ink-wash maps): https://www.pcgamer.com/games/action/phantom-blade-zero-finally-shows-off-its-interconnected-game-world-with-exploration-guided-by-8-authentic-hand-painted-chinese-ink-wash-maps/ |

**Confidence and gaps:**
- **Bell order.** The guides disagree on whether The Lady's Rift, a short side trip down a ladder, comes before or after First Meeting with Yu'er. The step list follows V1's order.
- **Map Completion depends on the run.** At the barrier Bell:
  - W5 lists 9%;
  - V2 shows 13% (V2@02:05, frame);
  - V1 shows 15% (V1@07:10, frame).

  The 100% runs clear side pockets first.
- **Not answered by any source:**
  - whether the pagoda over the boss arena can be seen from the barrier Bell;
  - how long the walk back from the barrier's source takes.

  Section 8 lists both for the video pass.

## 2. The traced route: Weeping Creek Valley, first Bell to Jagged Steel

**Setting.**
- This is the game's first region and Chapter 1, after the prologue duel. The story quest is Against the Flow, and its only objective tells the player to follow the path upstream (page https://allthings.how/phantom-blade-zero-map-guide/).
- Soul, the protagonist, has two goals from the start:
  - a far one, named in his first line: the town of Pangzhen, which he reaches several regions later (page https://www.gamerfuzion.com/phantom-blade-zero-complete-progression-guide-every-region-quest-in-order/);
  - a near one: upstream.
- Checkpoints are called Bells. They are numbered B1 to B6 here, in V1's order.

**Map Completion at each Bell**, from W5: The Beginning 1%, First Meeting with Yu'er 5%, The Lady's Rift 7%, Red Thread Barrier 9%, Broken Puppet Valley 11%, Rustblade Pavilion 17%.

**Shape:**

```
B1 The Beginning --upstream--> B2 The Lady's Rift (side pocket; optional rift boss, "later")
      |
   chains, a wall-run, a waterwheel --> Yu'er at the waterfall --> B3 First Meeting with Yu'er
      |
   B4 Red Thread Barrier ==screen==> through the waterfall --> riverbed arena: Jagged Steel --> B6 Rustblade Pavilion
      |                                        ^
      +-- chain -- ledge -- dead-end walkway   |
          -- valley floor -- B5 Broken Puppet Valley -- the source (guard at the campfire)
                                 \-- Bell travel back to B4 --/
```

### Steps

1. **Wake in the gorge.** Soul comes to in a wooded gorge, under a dead horse caught in the branches. His first line names the goal: reach Pangzhen fast. A distant weeping starts an optional quest, which W1 advises leaving for now.
   - *Guides:* the stream, which is the only way on, and a named far goal.
   - *Evidence:*
     - https://youtu.be/1C5801LC7Ss@00:03 (frame)
     - https://youtu.be/1C5801LC7Ss@00:07 (caption)
     - page https://grindnstrat.com/?p=9510

2. **The map and the marker.** The map's first tutorial screen warns that it gives only a rough guide and leaves hidden paths for the player to find. Holding Mind's Eye shows the tracked objective's marker and its distance in the world. In the gorge the marker floats above a rock face, and the only way on is to climb that rock where it carries bright white crossed scratches. Early on, the map pins an out-of-reach chest with the weapon it needs.
   - *Guides:* a direction, a marker overhead, the white climb marks.
   - *Evidence:*
     - page https://allthings.how/phantom-blade-zero-map-guide/
     - page https://allthings.how/phantom-blade-zero-how-to-climb-walls/
     - page https://intoindiegames.com/walkthroughs/phantom-blade-zero-against-the-flow-walkthrough-part-1/
     - page https://www.gamerfuzion.com/phantom-blade-zero-13-things-game-doesnt-tell-you-hidden-mechanics/

3. **Wade upstream; the old man.** The path is the streambed itself, past a wrecked cart. Thugs are beating an old man. Once they are dead, he sends Soul on to a village further upstream.
   - *Guides:* the water, and a person who repeats the direction.
   - *Evidence:*
     - https://youtu.be/1C5801LC7Ss@00:40 (frame)
     - page https://intoindiegames.com/walkthroughs/phantom-blade-zero-against-the-flow-walkthrough-part-1/
     - page https://grindnstrat.com/?p=9510

4. **Climb to B1, The Beginning.**
   - A few steps left of the real climb, a big boulder with dull brown scratches shows a climb prompt that never works. The marked wall leads straight to the Bell.
   - The Bell is a wooden post holding a small bronze bell with red cloth, with white kneeling figures beneath.
   - On the way up, Soul feels threads pulling him toward it. A voice says the Bell rings for him alone, mends wounds and may help him find the right path.
   - The first touch uncovers the map around it, to 1%. This Bell's menu has no travel option.
   - *Evidence:*
     - https://youtu.be/MZJnPIb84tE@00:18 (caption, to 00:39)
     - page https://allthings.how/phantom-blade-zero-how-to-climb-walls/
     - page https://allthings.how/phantom-blade-zero-bells/
     - page https://intoindiegames.com/walkthroughs/phantom-blade-zero-against-the-flow-walkthrough-part-1/

5. **Up the cliff to B2, The Lady's Rift.** Timber platforms first shown in a cutscene lead on, then a ladder and a wall. An opening in the rocks on the right leads down a ladder to the Bell, a short side trip below the line of travel. The map is still almost all cloud.
   - *Evidence:*
     - https://youtu.be/1C5801LC7Ss@01:07 (chapter)
     - https://youtu.be/1C5801LC7Ss@01:12 (frame: the map)
     - https://youtu.be/1C5801LC7Ss@02:30 (frame: the timber stair on the cliff)
     - https://youtu.be/jp2kioQxVzU@00:14 (chapter)
     - page https://patchcrazy.co.uk/weeping-creek-valley-collectables-phantom-blade-zero/
     - page https://www.ldshop.gg/blog/action-games/phantom-blade-zero-weeping-creek-valley-guide.html

6. **Optional: the rift.** A few metres from B2, stone statues of seated monks in a golden haze mark a challenge rift with an optional boss. The player is not meant to win yet. On death, Soul says it is more than he can handle now, a tale starts, and the map pins the fight for later. R6 notes that this boss can kill in one hit and tells the player outright to come back later.
   - *Guides:* the game says to leave, and pins the place for the return.
   - *Evidence:*
     - https://youtu.be/MZJnPIb84tE@02:59 (chapter, which its uploader titled "too hard now")
     - https://youtu.be/MZJnPIb84tE@03:36 (caption, to 04:01)
     - page https://allthings.how/phantom-blade-zero-bells/
     - page https://intoindiegames.com/walkthroughs/phantom-blade-zero-against-the-flow-walkthrough-part-1/

7. **Chains and a wall-run to Yu'er.**
   - Soul climbs back out and crosses a chain.
   - A ladder and a wall-run lead to a purple pickup, the Traversal Talisman, which warps Soul to any visited Bell from anywhere.
   - On another chain swing, the enemy waiting there drops an accessory.
   - A marked wall and a large waterwheel lead to the waterfall where Yu'er stands. She is a brewer's daughter. When Soul asks for the main road, she says it is just ahead, in the forest above the waterfall.
   - *Guides:* a person who answers the question the player has.
   - *Evidence:*
     - https://youtu.be/1C5801LC7Ss@03:13 (chapter)
     - https://youtu.be/1C5801LC7Ss@03:53 (chapter)
     - https://youtu.be/1C5801LC7Ss@04:48 (caption, to 05:06)
     - page https://grindnstrat.com/?p=9510
     - page https://patchcrazy.co.uk/weeping-creek-valley-collectables-phantom-blade-zero/

8. **B3, First Meeting with Yu'er.** The Bell is on a ledge at the top of a tall ladder, with a glowing weapon rack beside it.
   - *Evidence:*
     - https://youtu.be/1C5801LC7Ss@05:10 (chapter)
     - https://youtu.be/1C5801LC7Ss@05:42 (chapter)
     - https://youtu.be/jp2kioQxVzU@01:27 (chapter)
     - https://youtu.be/MZJnPIb84tE@07:11 (chapter)
     - page https://www.ldshop.gg/blog/action-games/phantom-blade-zero-weeping-creek-valley-guide.html
     - page https://allthings.how/phantom-blade-zero-bells/

9. **B4, Red Thread Barrier.**
   - The road and a bridge lead past a group of enemies to the next waterfall, then two left turns.
   - The Bell stands in a waterfall gorge, where a hanging screen of red thread closes the uphill path.
   - One strand leaves the screen and runs high across the gorge to the left. In V1's frame it is the only saturated line in a green and grey scene.
   - Ringing the Bell draws threads over that spot on the map. Hitting the threads does nothing.
   - *Guides:* a gate in plain view, a line leading out of it, and the map marking the block.
   - *Evidence:*
     - https://youtu.be/1C5801LC7Ss@06:46 (chapter)
     - https://youtu.be/1C5801LC7Ss@06:48 (frame: the waterfall approach)
     - https://youtu.be/1C5801LC7Ss@06:56 (frame: the strand across the gorge, the Bell ahead, a fall at upper right)
     - https://youtu.be/1C5801LC7Ss@07:04 (frame: the Bell's red glow)
     - https://youtu.be/1C5801LC7Ss@07:10 (frame: the map, threads drawn at the Bell)
     - https://youtu.be/jp2kioQxVzU@02:03 (chapter)
     - page https://patchcrazy.co.uk/weeping-creek-valley-collectables-phantom-blade-zero/
     - page https://allthings.how/phantom-blade-zero-red-thread-barrier/
     - page https://xboxplay.games/phantom-blade-zero/how-to-go-through-red-thread-barrier-in-phantom-blade-zero-77040

10. **The loop round the screen.**
    - The threads block the direct line between B4 and the next Bell, so the way goes round along the cliff faces.
    - About 13 m from the ledge, a chain hangs over the gorge. Its prompt shows only when the camera tilts up.
    - Past the chain, a ledge climbs to a plank walkway on the cliff, which dead-ends at railings under hanging threads.
    - The way on doubles back and climbs down timber scaffolding to the valley floor.
    - *Evidence:*
      - https://youtu.be/1C5801LC7Ss@07:25 (frame: the chain swing, with a crimson tree beyond)
      - https://youtu.be/1C5801LC7Ss@07:50 (frame: the scaffold descent past a torch)
      - page https://allthings.how/phantom-blade-zero-broken-puppet-valley-bell/

11. **B5, Broken Puppet Valley.** The Bell stands on the valley floor beside a house on stilts, with threads strung across the area. Its menu offers Traverse, the Bell-to-Bell travel that B1 lacked, along with upgrades, storage, training, save and leave. Map Completion reaches 11%.
    - *Evidence:*
      - https://youtu.be/1C5801LC7Ss@07:06 (chapter)
      - https://youtu.be/1C5801LC7Ss@08:20 (frame: the menu, threads overhead)
      - https://youtu.be/jp2kioQxVzU@02:22 (chapter)
      - page https://allthings.how/phantom-blade-zero-broken-puppet-valley-bell/

12. **The source.**
    - Threads on the ground lead a short walk from the Bell to a campfire ringed with crates, where many threads meet.
    - A guard with a round spiked shield and a club attacks on sight. An on-screen tip says frontal hits barely hurt a shield, and that parrying a blue-flash attack lets Soul step behind him.
    - When he dies, a cut shows the tunnel stair on the mountain path opening, and an on-screen line reports the blocking threads gone.
    - Soul says the Bell might take him back to where the threads blocked the way. A chest sits by the fire.
    - *Guides:* lines that lead to the cause, a cut that shows the effect, and a spoken way back.
    - *Evidence:*
      - https://youtu.be/1C5801LC7Ss@08:40 (frame: the threads converging on the campfire)
      - https://youtu.be/1C5801LC7Ss@09:03 (caption)
      - https://youtu.be/1C5801LC7Ss@09:08 (frame: the message, the chest and Soul's line)
      - page https://allthings.how/phantom-blade-zero-red-thread-barrier/
      - page https://allthings.how/phantom-blade-zero-broken-puppet-valley-bell/

13. **Back by Bell travel.** V1 travels straight to the barrier Bell. W11 also sends the player back to that Bell, and on through the waterfall.
    - *Evidence:*
      - https://youtu.be/1C5801LC7Ss@09:22 (frame: the map at 17%, B4 selected)
      - page https://www.ldshop.gg/blog/action-games/phantom-blade-zero-weeping-creek-valley-guide.html

14. **Through the opened screen.** The threads now hang apart in an arch over a dark path. The game's recurring pursuer, The Hunt, calls out that he will be waiting ahead. W10 and W11 describe the way on as passing through the waterfall to the arena behind it.
    - *Guides:* a threat that pulls the player forward.
    - *Evidence:*
      - https://youtu.be/1C5801LC7Ss@09:35 (frame: the parted screen)
      - https://youtu.be/1C5801LC7Ss@09:43 (caption)
      - https://youtu.be/1C5801LC7Ss@09:44 (frame)
      - page https://patchcrazy.co.uk/weeping-creek-valley-collectables-phantom-blade-zero/

15. **The arena.**
    - Past the spray, the gorge opens onto a wide, shallow riverbed.
    - The boss is already fighting two masked men in the middle distance, and he kills both. A two-tier pagoda stands high on the cliff to the right.
    - On the approach a corpse lies under a hanging fire basket, beside a letter that points to the boss.
    - His name bar appears at about 17 m.
    - *Guides:* the place is in view before the fight, and the fight has already started.
    - *Evidence:*
      - https://youtu.be/1C5801LC7Ss@09:58 (frame: the riverbed, the fighters, the pagoda at upper right)
      - https://youtu.be/1C5801LC7Ss@10:08 (frame: the boss bar for Jagged Steel, the Frenzied Brute)
      - page https://allthings.how/phantom-blade-zero-jagged-steel-boss/

16. **After the fight: B6, Rustblade Pavilion.** The Bell is at the foot of the arena's stairs and is rung after the fight. It is a wooden frame ringed with red candles, on the slope between the pagoda above and the riverbed below. Map Completion reaches 17%. The stairs lead on to the next Bell.
    - *Evidence:*
      - https://youtu.be/1C5801LC7Ss@10:25 (chapter)
      - https://youtu.be/1C5801LC7Ss@10:27 (frame)
      - https://youtu.be/jp2kioQxVzU@03:31 (chapter)
      - page https://patchcrazy.co.uk/weeping-creek-valley-collectables-phantom-blade-zero/
      - page https://allthings.how/phantom-blade-zero-bells/

### Cross-checks and timing

**Other runs, chapter starts:**

| Run | B2 | B3 | B4 | B5 | Boss | B6 |
|---|---|---|---|---|---|---|
| V3 | 01:29 | 07:11 | 08:36 | 09:06 | 11:17 (the boss's weapon) | 11:50 |
| V5 | | | 03:25 | 03:54 | | 05:10 |
| V2 (edited) | | | 02:03 | 02:22 | 03:02 | 03:31 |

**Times in V1:**
- First Bell to the arena: about ten minutes, 00:00 to 09:58, in a run that clears every pickup.
- The barrier loop: 2:49, from the B4 chapter (06:46) to the parted screen (09:35). That includes the fight at the source, a chest and the travel back.
- Parted screen to the arena in view: 23 seconds (09:35 to 09:58).

## 3. How each region stays contained while the world stays connected

**What the developers and critics count:**
- **One map.** The director describes one continuous map of connected regions, not a sprawling open world (R1). The GamesRadar headline calls it non-linear and compares it with the Souls games before Elden Ring.
- **Eight regions.** PC Gamer's headline counts eight hand-painted ink-wash maps, and R4 counts eight regions. R5 says seven are explored and the eighth only holds the final battle.
- **Order.** The valley leads to Crimson Forest, then Village of Lu, then Pangzhen (page https://www.gamerfuzion.com/phantom-blade-zero-complete-progression-guide-every-region-quest-in-order/).

**How the valley keeps itself contained:**
- **One spine.** The river runs the length of the valley, and the first objective names it. Waterfalls mark the thresholds:
  - the barrier gorge (step 9);
  - the arena behind the falls (step 14);
  - at the far end, the Great Waterfall, whose pool holds The Hunt's arena (page https://patchcrazy.co.uk/weeping-creek-valley-collectables-phantom-blade-zero/).
- **Walls.** Steep gorges. V4's map at 90% shows the whole region as one painting of peaks, with pale paths between them (https://youtu.be/SfLYXO98kR8@48:10, frame).
- **Chapter cards inside the region.** Walking through the gate past the hamlet at Bell 10 shows the end card for Against the Flow. The next chapter's title appears on the road beyond (page https://allthings.how/phantom-blade-zero-bells/).
- **One exit.** A cave behind the Great Waterfall leads out to Crimson Forest. Leaving shows an end card and a short flashback, and the new region starts with its map at 0% (page https://allthings.how/phantom-blade-zero-crimson-forest-bell/).
- **One-way doors between regions.** W13 calls the lift beyond the smugglers' tunnel into Pangzhen the point of no return.
- **Getting back.** Switch the map to the valley and travel to any of its Bells (page https://gamerfuzion.com/phantom-blade-zero-missable-quests-before-crimson-forest-weeping-creek-checklist/). The move shows a loading screen (https://youtu.be/SfLYXO98kR8@48:55, frame).

**Reading.** On paper the world is one map. In play, each region is a closed valley with one way out, joined to the next by a walk and to the rest by travel. The reviews split along those two scales:
- Digital Trends and ComicBook call the route mostly linear (R4, R3).
- iXBT says the early areas are corridors and the later ones are layered (R5).
- Kotaku and Shacknews stress how much it branches (R6, R7).

## 4. The guidance tools, one at a time

### Terrain
- **Water.** The streambed is the first path, and "upstream" is the instruction (steps 1 and 3).
- **Built timber.** Scaffolds, plank walkways and ladders read as a made route along the cliffs (steps 5 and 10). Chains mark crossings (steps 7 and 10).
- **Climb marks.** White X-shaped scratches mean climb, and long white horizontal lines mean wall-run (page https://allthings.how/phantom-blade-zero-how-to-climb-walls/).
- **Weak spot.** The brown-scratched decoy boulder beside the first real climb shows a prompt that never works (same page).

### Sightlines
- **Short on this route.** The gorge walls stop long views.
- **The one long line** is the barrier strand across the gorge, which points the loop (step 9).
- **The pagoda over the riverbed** names the arena as the player enters (step 15).
- **A long-range landmark comes later.** From a river bridge after the Against the Flow end card, the smoking Sha-Chi Tower is in view, and the next camp sits below it (page https://allthings.how/phantom-blade-zero-bells/).
- **The map can't stand in for a view.** It uncovers only ground already explored.

### Gates
- **The barrier is the model gate** (steps 9 to 14):
  - It stands in plain view.
  - Attacks do nothing to it (W12).
  - A line leads from it to its cause.
  - Killing the cause opens it, a cut shows the opening, and a line of text confirms it (W3).
- **Other gates in the valley** (W5, W10, W11):
  - a chained barrier at an arena exit, and a palisade sealed with chains, both broken with an axe won later;
  - a camp gate beside Bell 11, below the tower, whose key a disciple asks the player to fetch from the tower's top;
  - a bridge held by people until later in the story;
  - out-of-reach chests, pinned on the map with the weapon they need.
- **Lock and key.** R5 calls the gating rudimentary: new tools open old doors but do not change how you move.

### Maps
- **Fog.** An ink-wash painting with unexplored ground drawn as cloud (V1@01:12 and V2@02:05, frames). A Bell uncovers its surroundings on first touch, and a Map Completion percentage counts explored ground.
- **Blocks.** The map draws the barrier as threads (step 9).
- **Locks.** Pins mark them. Hovering names the item needed: red until the player owns it, green once they do (W9, R4).
- **Markers.** There is no minimap and no compass. Holding Mind's Eye shows the tracked objective's marker and distance in the world (W6, W9). R4 notes there is no on-screen interface at all during exploration.
- **A disclaimer.** The map's tutorial calls it only a rough guide (step 2).

### People and voices
- **People give the direction the player needs, when they need it.** The old man says upstream (step 3). Yu'er answers where the main road is (step 7).
- **The protagonist states the next step:**
  - the threads pull him to the Bell (step 4);
  - the rift is too much for now (step 6);
  - the Bell can take him back (step 12).
- **A pursuer's call** gives a reason to push on through the opened gate (step 14).
- **A letter on a corpse** points to the boss before the fight (step 15).
- **The preview build had a pointer.** R2's Tokyo Game Show build drew a colourless thread toward nearby checkpoints.

### Shortcuts
- **This segment has none.** Its loop closes by Bell travel.
- **Later ones.** W9 says a door that will not open from the player's side is a shortcut. R5 reports layered shortcuts in later regions.
- **Short runbacks.** R6 notes few runbacks to bosses: Bells sit close to fights, with B4 before the arena and B6 inside it.

### Return paths
- **Bells are dense.** The valley has 23 (W11; V2's chapters run to B23 at 30:28).
- **They bracket the fight.** One Bell stands at the gate before it (B4), and one inside the arena works after the win (B6).
- **Travel arrives in stages.** The first Bell has none. Later Bells offer Traverse (step 11), and a talisman found on this route travels from anywhere (step 7).
- **A fall has a way back.** The hollow 12 to 15 m below the path to Bell 11 can't be climbed directly, but a ramp at its far end leads back up (W5).
- **The cost.** Enemies stay dead once killed. ComicBook and iXBT find the walks back empty as a result (R3, R5), and Shacknews misses farming (R7).

## 5. Where players get lost, and how the game reorients them

**Documented trouble spots:**
- **The first climb.**
  - The decoy boulder (W7).
  - The marker can sit overhead, where the map shows no road. W6's advice is to use Mind's Eye and look up.
- **The barrier.**
  - Hitting the threads does nothing (W12).
  - The way on is one strand overhead (step 9).
  - The chain's prompt shows only when the camera tilts up (W4).
  - The ledge past the chain ends at a dead-end walkway (W4).
- **The map.**
  - R3's main complaint is that it shows little of how routes connect. R3 picked a waypoint that looked close to the goal, travelled there, and found the real route far more roundabout, through empty ground. At times the map sent them the wrong way.
  - R3 also reports invisible walls.
  - R5 names map flow among the game's core problems.
  - R8's verdict faults the readability and calls the exploration restrictive.
- **Missables.** Quests and items lock out with no warning. R6 advises checking a guide at the start of each chapter.

**How the game reorients the player:**
- the Mind's Eye marker and its distance;
- the first touch of a Bell, which uncovers the map around it;
- the map drawing the blocked spot;
- pins that name the missing item;
- the protagonist saying the next step aloud;
- chapter cards that close a section;
- Bell travel to a known place.

Each of these gives the player a fresh fixed point: a Bell, a named direction or a stated goal. None draws the route between them, and the reviewers' complaints fall in that gap.

## 6. What Asura's Path takes, and what it leaves

### 6.1 Take the function
1. **A gate whose cause is visible from the gate,** with a line in the world leading to the cause.
2. **A checkpoint at the gate,** and another past the fight that the win opens.
3. **One line, spoken or written, that names the way back** at the moment the loop closes.
4. **A far goal and a near direction,** with the near direction tied to something in view.
5. **The boss's place readable before the fight:** a landmark over the arena, visible from its threshold.
6. **One climb mark, used consistently,** with no decoy beside it on the main path.
7. **Dead ends that are short,** look like dead ends from where they start, or pay something.
8. **Fixes for the reviewed faults:**
   - The world map shows how the roads connect. Our road graph, `Overworld.Edges`, already holds this.
   - No invisible walls where the ground looks open.
   - Every walk back has a reason: a shortcut, a view, or a change in the place.

### 6.2 Leave the look and the names
- red thread as a barrier or a guide line;
- bells as checkpoints: our checkpoints stay altars, and our bells stay landmarks and sound;
- an ink-wash map;
- a pursuer who calls out from off-screen, as The Hunt does;
- the reference game's region, place and character names;
- a pagoda over a riverbed as an arena composition to copy.

Section 7 builds the same functions from our own pieces:
- altars, waystone shrines, sealing pillars and the region level-band pillars;
- lanterns tagged `AsuraLanternLight`;
- the ossuary bells;
- the rivers and roads in `Overworld.luau`.

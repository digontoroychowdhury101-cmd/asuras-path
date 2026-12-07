# Deepwoken comparison: onboarding and exploration

Companion to [HERO_OF_THE_GRAND_SOUL.md](HERO_OF_THE_GRAND_SOUL.md). Research chat, 7 December 2026 (AEDT). **Draft 1.**

**Sources.** Every observation here comes from the Deepwoken Fandom wiki, read on 7 Dec 2026.
- The wiki is CC-BY-SA, so it is paraphrased here and never copied.
- The wiki is written by players, and nothing here was played or watched in this session. Treat each line as a claim to check.
- Each observation is labelled `page <url>`. The base address is `https://deepwoken.fandom.com/wiki/`.

**Originality.** Deepwoken's names (its seas, islands, characters and systems) appear only to identify what was read. Nothing of its names, characters, story, art, music, levels or interface may be reused (`outputs/research/asuras-path-development/expansion/CONTEXT.md`, "No copying").

## 1. Observations

| Id | What the wiki describes | Source |
|---|---|---|
| D-01 | The tutorial is a dungeon aboard a ship. Its captain teaches combat, resting, equipment, the Antiquarians, and the two hands of cards for Talents and Mantras. A crew member foreshadows an attack by pointing out a ship on the horizon. Training gear costs 25. | page https://deepwoken.fandom.com/wiki/The_Scoundrel%27s_Bounty |
| D-02 | The beginner island suits Power 1–7, and players grind there to about Power 10 while they learn the basics. Its rest stop has a job board and a smuggler. A row of statues of the island's nobles stands at an archway. An NPC at the entrance tells the player about the island's current ruler, who is a boss. | page https://deepwoken.fandom.com/wiki/Lower_Erisia; page https://deepwoken.fandom.com/wiki/Path%27s_Respite |
| D-03 | Free in-game maps on every slot show the player's position, allies, most landmarks, nearby Antiquarians and Smiths, and the cardinal directions. The open sea between islands is unmapped, and some places in the Depths stay hidden until visited. Landmarks used to be blurred until visited. Maps credit a surveyor, and one warns the reader not to trust it. | page https://deepwoken.fandom.com/wiki/Maps |
| D-04 | Teleportation is a rare Resonance, a special power. It lets the player place personal waypoint markers that show through walls and persist across servers, from 1 to 5 per Luminant (sea). Each jump uses a charge that depends on distance, and it cannot be used in combat. Players use the markers as a compass. A drowned variant adds preset points. | page https://deepwoken.fandom.com/wiki/Teleportation |
| D-05 | Fountain Gates, a travel network, open when the player washes their face at a fountain on one island. Every slot gains access after entering the Eastern Luminant once. | page https://deepwoken.fandom.com/wiki/Fountain_Gates; page https://deepwoken.fandom.com/wiki/The_Aratel_Sea |
| D-06 | Sea Highways were removed on 25 Oct 2025. Boats now speed up the further they sail from land. | page https://deepwoken.fandom.com/wiki/Sea_Highway |
| D-07 | The second sea lies through gates in a wall from the first. Its water is rougher, and its players more experienced. | page https://deepwoken.fandom.com/wiki/Luminants |
| D-08 | A door on one island (the Trial of One, under an outpost) admits only characters at Power 1, once per life. | page https://deepwoken.fandom.com/wiki/Minityrsa; page https://deepwoken.fandom.com/wiki/Trial_of_One |
| D-09 | Experience comes from kills, from visiting new places and from artifacts. White sparkles show experience gained; gold sparkles show that a threshold has been reached. | page https://deepwoken.fandom.com/wiki/Power |
| D-10 | A character has two lives. After the first death the health bar is stained and the warning message changes. A second death drowns the character into the Depths, where dying again wipes the character unless someone revives them. Escaping the Depths means beating a challenge scaled to the character's Power. | page https://deepwoken.fandom.com/wiki/Death; page https://deepwoken.fandom.com/wiki/The_Depths |
| D-11 | The beginner island's ruler is fought at the end of a named quest. Beating bosses raises the caps on weapon and attunement attributes. | page https://deepwoken.fandom.com/wiki/Duke_Erisia |

## 2. Side by side

| Question | Hero of the Grand Soul | Deepwoken (wiki) | Asura's Path today |
|---|---|---|---|
| First session | Narration points at places. A tutorial boss comes within ten minutes, and leaving the first region is a doorway and a teleport into a vista (HotGS section 2). | A ship tutorial run by its captain teaches combat, resting, equipment and builds, then lands the player on an island sized for the lowest power band (D-01, D-02). | The title leads to the Sanctuary, then through the northern gate to the Monastery Gate altar. The objective card leads through training at the gate, the first foe at the Bell Terrace, the Pillars tablet, the Cloister and Gao (`Objectives`). |
| Region progression | Chapter badges, greyed regions on the map, four kinds of gate, and server teleports between regions (HotGS section 4). | Islands within seas. A harder sea lies behind gates in a wall, each island has a power band, one door admits only the weakest characters, and a travel network opens through an act at a fountain (D-02, D-05, D-07, D-08). | One connected overworld. Regions in `Overworld.Regions` are joined by authored border bands of 150–400 studs. The long route runs through Bellwood, Amberfall, the Saltreach and the Ashen Stair to the Ash Colosseum, past Shen's barrier. |
| Landmarks | Tall backlit silhouettes at several depths, a doorway landmark, and banners that name places (HotGS section 5). | Statues of the nobles at an archway foreshadow the island's ruler, and the free map marks most landmarks (D-02, D-03). | `Overworld.Landmarks` holds six greybox-era entries, and the hero landmarks are in the build spec. `WorldMap` counts a landmark as sighted from within 20 times its height. |
| Boss access | Bosses sit on the path behind a caption, or stand as walls on the route, or are reached through NPC leads; players refight them. Fragments stand at or near the boss doors checked, and today a white rune lets a player walk round the tutorial boss (HotGS section 6, row 10a). | An NPC at the island's entrance talks about the ruler, a quest leads to the fight, and beating bosses raises attribute caps (D-02, D-11). | Shen sleeps until the relic in the temple's upper hall is taken (`Objectives`, BOSS_APPROACH). The five courts open after Shen, with text directions (`Objectives`, COURT_LINES). |
| Getting lost | A map with greyed regions, fragments, a compass, waypoints added late, a proximity narration line and companion hints (HotGS section 3). | A free map with cardinal directions, allies, landmarks and services; a rare power that places personal markers through walls; experience for visiting new places (D-03, D-04, D-09). | SakuraCompass, WaypointMarker, the objective card, RouteGuide's staged route, the minimap route line, the M map with one placed waypoint, altars with a Travel page, and the void rescue. |

## 3. What Deepwoken adds to the recommendations

1. **Danger shows at the threshold, before the fight (feeds R5).**
   - The harder sea lies behind a wall with gates (D-07), the starter island has a stated power band (D-02), and one door admits only the weakest characters (D-08).
   - The level-band sigils on R5's pillar gateways do the same job in Asura's Path's own form.
2. **A boss is introduced at its region's door (feeds R6 and R8).**
   - Statues of the ruler's family and an NPC at the entrance introduce the island's boss before the player meets him (D-02).
   - The Asura's Path version: each court's approach carries a sign of its sovereign before the gate, such as a link of that sovereign's chain set into the road's last waystone.
   - The canon-into-world chat decides what each sign shows, within the rule that nothing explains why the seventh vow failed.
3. **The map can belong to someone in the world (optional, feeds R9).**
   - Deepwoken's maps credit a surveyor, and one warns not to trust it (D-03).
   - A map with an author in the fiction can be incomplete for a reason, which gives exploration a purpose.
   - Asura's Path could credit its M map to a pilgrim or the monks, and let found pages fill it in. This is a canon question for the canon-into-world chat, not a requirement.
4. **Hidden places stay off the map until found (feeds R8).**
   - Some places in the Depths stay off the map until visited, and landmarks were once blurred until visited (D-03).
   - R8's found flag for the sunken temple follows the same rule.
5. **Players turn any lasting marker into a compass (feeds R2 and R9).**
   - Players use personal teleport markers as a compass (D-04).
   - Asura's Path lets the player place one waypoint on the M map, and it shows on the compass. Check whether it survives a rejoin, since a marker that persists is the one players lean on.
6. **Travel opens through an act the player remembers (feeds R3).**
   - Deepwoken's travel network opens when the player washes at a fountain (D-05).
   - Asura's Path already ties travel to kneeling at an altar. R3's first-kneel card makes that act legible.

**Left out on purpose.**
- **Experience for exploring (D-09).** It is a progression and economy choice, so it is for the orchestrator and the creator, not this research.
- **Two lives (D-10).** This is combat and death design, which belongs to the Combat Systems chat.

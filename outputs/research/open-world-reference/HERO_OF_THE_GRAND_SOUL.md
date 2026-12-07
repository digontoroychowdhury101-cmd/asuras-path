# Hero of the Grand Soul: open-world reference for Asura's Path

Research chat, 7–8 December 2026 (AEDT). **Draft 1, the first checkpoint**, updated on 8 Dec with the orchestrator's decisions (R4, R5), a direction-word audit (section 9) and a frame check of the videos. It covers all five questions, with the first session and the lost player in most depth. It ends with nine recommendations, and an answer to canon-world's question about the detour to the Twins' court (section 9).

**Frame check, 8 Dec.** This draft was built from transcripts. agy could not take a YouTube link as video input, so this chat checked the key moments itself in the built-in browser, from paused frames and YouTube's preview sheets, with nothing downloaded. Sources seen on screen say *(frame)*. The check added the current opening (V6) and one boss run (V7). The frame log is [video-frames.md](video-frames.md).

Deepwoken is compared in [DEEPWOKEN_COMPARISON.md](DEEPWOKEN_COMPARISON.md).

**Decision this informs:** how the first journey and the region chain guide a new player.

**Originality.** This document describes how the reference game works and feels.
- Every recommendation is a new design built from Asura's Path's own material: bells, altars, pillars, vows and the Emissary's six chains.
- None of the reference game's names, characters, story, art, music, levels or interface may be reused (`outputs/research/asuras-path-development/expansion/CONTEXT.md`, "No copying").
- Section 8 flags one place where our existing plans already follow the reference too closely.

## How to read the labels

- **`live 2026-11-09 <id>`** marks something seen in the reference game during the 9 Nov 2026 field session. A Claude session played on this PC then, with the creator's help.
  - The ids point into `outputs/hero-grand-soul-review-2026-11-09/`:
    - R01–R04 are in `SESSION.md`;
    - A01–A11 are in `ACTIVE_SESSION.md`;
    - E01–E16 are in `ENVIRONMENT_FIELD_LOG.md`;
    - the key-input notes are in `INPUT_RECOVERY.md`.
  - That session played about 15 minutes in two sittings, and it is the only first-hand evidence.
  - Nothing was played live in this session.
- **`video <key>@m:ss`** comes from a video's transcript: the player's speech, plus any in-game text or narration they read aloud. The keys stand for the URLs in the table below.
  - A transcript does not show the screen, so visual claims that rest on one are marked *(transcript)*.
  - Narration and commentary are paraphrased, not quoted. Each window cited in sections 2, 3 and 6 was re-read on 7 Dec.
- **`video <key>@m:ss (frame)`** is something seen on screen, in a paused frame of the video or in YouTube's preview sheet for it, checked on 8 Dec. On-screen text is paraphrased.
- **`page <url>`** is a web page or API record, read on 7 Dec 2026.

| Key | Video | Uploaded | Used for |
|---|---|---|---|
| V1 | VoiderzX, "Dark Souls in Roblox? (Hero of The Grand Soul) - Part 1", https://www.youtube.com/watch?v=OKkib94RvB0 | 22 Mar 2025 | A new character's first 30 minutes, with the narration read aloud |
| V2 | Eclipse, "This ROBLOX Souls Like is Criminally UNDERRATED!", https://www.youtube.com/watch?v=ZW-Yz30B8No | 26 May 2026 | A review after about 2.5 hours of play |
| V3 | VoiderzX, "How to get to the Factory (Hero of the Grand Soul)", https://www.youtube.com/watch?v=5fM5zYR4DeQ | 27 Dec 2025 | Finding a mid-game destination; waypoints |
| V4 | TheClawedRat, "playing a game on roblox called Hero of the Grand Soul", https://www.youtube.com/watch?v=EPyAX_XPlno | 3 Jan 2026 | A mid-game player losing the way and finding it again |
| V5 | Corn_Stud, "Location of All Crystals in Thonia's Maw (TUTORIAL)", https://www.youtube.com/watch?v=KXFwqw2hHaM | 13 Sep 2025 | The uploader's chapter list only (the video has no transcript) |
| V6 | Project_plays, "I found the coolest Roblox game!! \| Hero of the grand soul", https://www.youtube.com/watch?v=PdblH5ICRxs | 16 May 2026 | The current opening in the touch layout, with no speech; frames only |
| V7 | CrossedKing, "Hero of The Grand Soul Part 1 mage no hit running all main bosses", https://www.youtube.com/watch?v=xsD82hCOdTg | 11 Jul 2026 | Part 1 of a run through every main boss, music only; frames only |

**Version caution.** The game keeps changing.
- The badge for leaving the opening area was created on 23 Oct 2025 (page badges, section 1).
- An in-game notice read aloud in V3 announces an early-game revamp (video V3@9:53–10:02).
- V1 predates both, so its opening may differ from today's. Where V1 and the 9 Nov session agree, the pattern survived the revamp.
- V6 (May 2026) comes after both. Where it overlaps the 9 Nov session (rows 10a and 13), the two agree.

## 1. The game in brief

From the games API (page https://games.roblox.com/v1/games?universeIds=1783358098):
- It is a PvE soulslike RPG inspired by Elden Ring. The developer claims 50+ hours, with chapters up to 7 part 1.
- Servers hold up to 15 players.
- On 7 Dec 2026 it had 762,513 visits and 37,311 favourites.
- The group Denvov Creations created it on 3 Jun 2020 and last updated it on 21 Nov 2026.
- Its description sends players to B and the settings menu for the keybinds.

The seven badges trace the game's spine (page https://badges.roblox.com/v1/universes/1783358098/badges?limit=100&sortOrder=Asc):

| Badge | What it asks | Awarded | Created |
|---|---|---|---|
| AWAKENED | Leave the First Void Sea and step into a Goldland | 26,288 | 23 Oct 2025 |
| Golden Man's Honor | Defeat the tutorial boss, the Knight of The Golden Man | 22,610 | 21 Aug 2023 |
| First Note of The Song | Reach Head's Ridge and acquire the Dreamcatcher (chapter 3) | 1,288 | 18 Dec 2025 |
| Depths of Hysteria | Reach the end of Reiz Amura and upgrade the Dreamcatcher (chapter 4) | 944 | 18 Dec 2025 |
| A Step Before a Deep Dream | Defeat Goldveil Eilora (chapters 5 and 6) | 312 | 6 Feb 2026 |
| COMMUNICATIONS : 100% | Start the true-ending route | 218 | 1 Jul 2025 |
| A Piece of Myself | Find the first piece of the puzzle | 166 | 18 Dec 2025 |

## 2. The first session (the first 10–30 minutes)

### 2.1 What the player sees, is told and does

The rows run in the order a new player meets them. "Told" covers narration, captions and a companion's voice.

| # | Moment | What happens | Source |
|---|---|---|---|
| 1 | Launch | A disclaimer says the game is very hard and not for players who are unused to frequent death. The store description repeats the warning. The reviewer said a message like that tells a new player to shut the game off. | video V2@0:59–1:33 |
| 2 | Title | A large wordmark and a press-any-key prompt sit over a defocused navy-and-cyan scene. There is no HUD. | live 2026-11-09 R01 |
| 3 | Save slot | Each slot shows the character's current region, level, title, play time and a stat card. A later slot read "Thonia's Maw" after the character moved there, so the slot tells a returning player where they are. | live 2026-11-09 R02, E04 |
| 4 | Server | A server list with region filters and Quick Join. | live 2026-11-09 R03 |
| 5 | Character | The player edits the avatar and picks a starting class. | video V1@1:05–1:49 |
| 6 | Arrival | Narration treats the player as someone who can hear a song coming from beyond a castle. It says that leaving the void means dreaming, and tells them to follow a white light marked by bright butterflies. On screen, a small white wisp floats just ahead of the player. No butterflies show in the frames checked (2:05, 2:17, 2:24, 2:38). | video V1@1:57–2:19; V1@2:38 (frame) |
| 7 | First lessons | Tips say there is no parry, and that fragments are resting points with fast travel between them from their menu. Kills drop white flame dust, and resting at a fragment turns it into experience. The current opening teaches the same in one panel, which adds that flask charges can be split between two kinds of flask. Its first fragment is a purple glow on the ground in a dark hollow, about 2.5 minutes in. | video V1@2:47–3:06, 5:13–5:27; V6@2:30, 2:40 (frame) |
| 8 | First accident | The player fell off an edge he had not met on his first playthrough, and wondered whether the fall was intended. | video V1@4:10–4:21 |
| 9 | Wrong way | A narration line says the song grows louder, and the player realises he has been heading the wrong way. The current opening shows the line as a caption, then asks whether the player hears it. | video V1@5:39–5:53; V6@6:31–6:36 (frame) |
| 10 | Boss warning | A caption warns that a strong foe is near, just before the arena, and tells the player to draw on old memories. It sits low on the screen in a serif face, over a frosted path into a blue-lit cave mouth. In the 9 Nov session, a foe-warning caption appeared as soon as the character walked away from the exit portal. In the current opening the warning comes on warm orange grass, and the next caption says a feat this hard needs others' help. | video V1@6:23–6:37, 6:25 (frame); live 2026-11-09 INPUT_RECOVERY; video V6@7:31–7:36 (frame) |
| 10a | A rest point and a way round | In the current opening, a third caption offers a way out: a white rune nearby leaves the first region without the fight. A vertical beam of white light stands beside a fragment named Entrance to Thonia, whose menu offers flasks, fast travel, storage and spell attunement. Past it, the player walks through a pale blue curtain and along a short path, and the boss leaps in about 30 s after the fragment's menu. This settles what the 9 Nov session left open: that prompt is the boss door's rest point, the curtain leads on to the boss, and the white light post is the way round (rows 11, 13). | video V6@7:41–8:28 (frame); live 2026-11-09 A08, MAP_COVERAGE |
| 11 | Tutorial boss | The Knight of The Golden Man. The player said the winning attempt was about his sixth. In V1's build a defeated player came back just outside the boss's cave, beside a dark curved structure lit orange-red and under the region banner, and was fighting again about 7 s later. In the current opening, pale stone arches stand round the arena. That player lost at least twice to a red DEFEAT screen, came back at the door's fragment, and took the white rune instead: a prompt asked to teleport to a different server, and the badge for leaving the first region popped with the boss unbeaten. | page badges; video V1@6:44–9:09, 8:20–8:32 (frame); V6@9:00–10:32 (frame) |
| 12 | Next goal | After the kill, narration tells the player they were chosen and names the place to go next. | video V1@9:18–9:36 |
| 13 | Leaving the first region | In the 9 Nov 2026 build, the opening area (the First Void Sea) ends at a rock face. It holds a pale cyan curtain, flanked by two curled dragon statues on stepped plinths. The path is warm orange, and the grass turns icy white at the threshold. One prompt reads Entrance to Thonia. A white light post beside it offers Enter The Goldland, and holding E brings up a confirmation to teleport to a different server. V6's frames show what each one does: the curtain leads on to the tutorial boss, Entrance to Thonia is the fragment at its door, and the light post leads into the next region even with the boss unbeaten (row 10a). | live 2026-11-09 R04, A08; video V6@7:46–8:09, 10:28–10:30 (frame) |
| 14 | Arrival in the new region | After about 15 s of loading, the player stands in a warm amber cave. A banner names the place at the cave mouth (Thonia's Tongue). Outside is a bright gold vista of tall, narrow pillars and one huge pointed tower, and narration names the land and its patron. In the current opening, the region's own name hangs over a low sun as the player comes out of the dark, and the captions print the land's and the patron's names in gold. | live 2026-11-09 A09–A11; video V6@10:36, 10:53–11:03 (frame) |
| 15 | The first instruction there | Narration points across the chasm as the destination. In the current opening, a caption says the speaker waits on the far side of the chasm. | live 2026-11-09 E02, E06; video V6@11:08–11:13 (frame) |
| 16 | First fragment | Pressing E at a marker on the overlook unearths a pink crystal, the Fragment. Its fast travel opens the map with an illustrated preview of the selected destination. | live 2026-11-09 E09, E10 |
| 17 | Falls | Walking off the unfenced overlook shows a loading tip. The tip says fragments refill carried items and give fast travel and levelling. The player then returns to the cave, or (once the fragment is found) beside the fragment at full health. A different drop ends in a Defeat screen. The walkable way down is a narrow notch screened by ferns. | live 2026-11-09 E03, E11, E12 |
| 18 | Companion | A companion voice offers to travel with the player and help with strength drawn from old memories. It names the land, warns that it is unsafe and senses a haven in a small village not far east. The player reaches the town and a merchant about half a minute later: the line ends at 14:40, a boardwalk under a pink column of light shows at 15:02, and the merchant's window at 15:14. | video V1@13:28–15:17; V1@14:40–15:14 (frame) |
| 19 | First losses | In a 2.5-hour session the reviewer died a couple of times, nearly always by falling. The one enemy death he describes came at the very start, in about two hits, on a wrong path. He read it as the developers telling him not to go that way yet. | video V2@1:41–2:06, 3:34–3:58 |
| 20 | Second wall | A cave prison holds ambushing skeleton archers *(transcript)*, then a boss that took the V1 player about two hours. The way on opens only after it falls. An NPC stuck in a chest asks for a key from the catacombs. Frames of the prison show a dark interior behind vertical bars, and close combat with a pale, thin foe under timber beams. No archer could be picked out, so the archers stay *(transcript)*. | video V1@17:54–19:25, 26:38–26:56, 29:45–30:52; V1@18:10, 18:42 (frame) |

**HUD and menus from the first view** (live 2026-11-09 R04, A01–A05, INPUT_RECOVERY):
- **Top left:** a level card and three bars.
- **Top centre:** a compass with cardinal letters and a pointer.
- **Bottom left:** tilted diamond quick slots, including a flask count.
- **Bottom right:** two currency counters.
- **B menu:** Equipment, Inventory, Quests, Map, Crafting, Settings, Status and Multiplayer tabs.
- **Quest journal:** Main, Npc and Faction tabs, and a Track Quest button.

### 2.2 What the opening teaches, in order

1. **Instructions come as a voice in the world**: narration, captions and later a companion. Each one points at a place: beyond the castle, the white light, the far side of the chasm, the village to the east (rows 6, 12, 15, 18).
2. **The first rest point does three jobs**: resting and levelling, fast travel, and catching falls (rows 7, 16, 17).
3. **The first boss arrives within the first ten minutes**, announced by a caption, with a rest point at its door. Today a white rune beside that rest point lets a player leave the region without the fight (rows 10, 10a, 11).
4. **Leaving the first region is staged as a ceremony**: a guarded doorway, a teleport, a dark cave, then a framed and lit vista with a banner (rows 13–14).
5. **The early dangers are the ground and the wrong turn**, not the enemies (rows 8, 9, 17, 19).

### 2.3 Where the opening fails a new player

- **Falls kill or reset players more than enemies do**, from edges with no lip (video V2@1:41–2:06; live 2026-11-09 E03, E11, E12).
- **The wrong-way signal comes too late.** It is either a death to an enemy far too strong for the player (video V2@3:34–3:58), or a text line after the wrong turn (video V1@5:39–5:53).
- **Tall grass and backlit branches cover the camera on slopes** (live 2026-11-09 E02, E05, E06). A mid-game player looked for a setting to delete the grass, because it filled his view every time he looked up (video V4@34:10–34:27).
- **Frustration comes early.** The launch warning and a punishing second boss front-load it (video V2@0:59–1:33; video V1@30:36–30:52).

## 3. Getting lost and finding the way again

| Tool | How it works in the reference | What players did with it | Source |
|---|---|---|---|
| Map | A painted top-down parchment with building footprints and paths, and a region list on the left with unreached regions greyed. It has zoom buttons but no scale bar. It opens from the B menu, or from a fragment's fast travel with an illustrated preview of the selected destination. | One player found himself on it and planned a route across a bridge. He also noticed markers for things he could not reach yet, and for things he had missed. | live 2026-11-09 A02, E10; video V4@25:00–25:57, 36:35–36:46 |
| Fast travel | Between discovered fragments, from each fragment's menu. | A player opened the list and could not remember where the entries led. | video V1@2:47–3:06; live 2026-11-09 E10; video V4@45:51–46:55 |
| Compass | A strip at top centre with cardinal letters and a pointer, in the touch layout too. | No transcript mentions using it. | live 2026-11-09 R04; video V6@4:41 (frame) |
| Waypoints | Added in an update around December 2025. On screen, a round marker labelled with the destination's name floats in the world over the route ahead. | Noticed by a returning player. | video V3@0:09–0:19, 0:16 (frame) |
| NPC and companion hints | The companion names a compass direction (east), and an NPC names a meeting place (the docks). The companion suggests going round the back of a locked door, and another NPC says where to get more echoes. | The player followed each hint, but nearly walked past the NPC he was looking for. | video V1@14:27–15:11; V3@2:56–3:04, 4:27–4:59, 10:30–10:38 |
| A proximity line | A recurring narration line says the song grows louder near a goal. Once it adds that the place cannot be entered until it is remembered. | Players used it to notice a wrong turn and to note a place for later. | video V1@5:39–5:53; V3@13:12–13:34; V4@28:22 |
| Sightlines | From the new region's cave mouth, the goal stands across a chasm, framed and lit. Elsewhere the goal is in view, but the straight line to it is the wrong way. | A player said out loud which way the layout wanted him to go, then deliberately went the other way. | live 2026-11-09 E02, E13; video V3@1:44–1:53; V4@28:08–28:16 |
| Respawn points | Fragments are rest, travel and fall-recovery points. The save slot names the character's region. A player beaten by the tutorial boss comes back at the fragment by its door, under the region's banner. | Players who fell came back beside the fragment. | live 2026-11-09 E03, E11, E04; video V1@8:25, V6@10:26 (frame) |
| Ability and memory gates | Some places need a power the player does not have yet. One place must be "remembered" first. | Players named the requirement when they met it. | video V4@29:01–29:08; V3@13:12–13:34 |

**Where players still got lost:**
- **Not knowing where to go.** A mid-game player had the map and fast travel, but said several times that he did not know where to go. He could not recall where the fast-travel entries led (video V4@45:51–46:37, 50:06–50:15).
- **A blocked route.** The same player found a passage blocked on the route the map suggested, with no reason given (video V4@44:33–45:06).
- **A missed area.** He realised he had missed a whole area (video V4@10:46–10:50). Early on, he climbed walls to leave the map's bounds for fun (video V4@1:26–1:42).
- **Landmarks lost in the dark.** In the dark lighting state, the far bridge and towers that players steered by grew much dimmer (live 2026-11-09 E14, E15).
- **Routes kept in memory.** A returning player had to find a route from memory (video V3@2:42–2:56).

## 4. Region progression

- **Chapters carry the spine.** Each chapter badge names a place and an item or boss (page badges):
  - chapter 3: Head's Ridge and the Dreamcatcher;
  - chapter 4: the end of Reiz Amura and the upgraded Dreamcatcher;
  - chapters 5 and 6: the defeat of Goldveil Eilora.
- **The map lists regions and greys the unreached ones.** On 9 Nov, the Sanctuary and Thonia's Maw were lit; Sianth En Eau and two Aurorias Depths rows were greyed (live 2026-11-09 A02).
- **Regions are separate places.** Leaving the opening area means a server teleport behind a confirmation. The new server held up to 15 players, against 5 in the entry world (live 2026-11-09 A05, A08, A09).
- **Four kinds of gate were seen:**
  - a boss that opens the way on (video V1@26:38–26:56);
  - a power the player lacks (video V4@29:01–29:08);
  - a story memory the player has not yet found (video V3@13:12–13:34);
  - an over-levelled enemy on the wrong path (video V2@3:34–3:58).
- **Each region holds many named sub-areas.** The uploader's chapters for Thonia's Maw walk through six of them: Novalight Chasm, Arudne, Endura, Strider Sanctum, Thonia's Asunder and the Sunken District (video V5, description chapters 0:32–10:47).
- **Few players get far.** 26,288 players hold AWAKENED, but only 1,288 hold the chapter 3 badge (page badges).
  - Both badges were created in late 2025, so players who passed either point earlier do not hold it. The ratio is a rough signal, not a measured funnel.
  - The reviewer saw about 20 concurrent players (video V2@14:10–14:19).
  - The API showed 1 player online when read (page games API).

## 5. Landmarks and orientation

- **A doorway landmark ends the first region.** It is a luminous curtain in a rock face, with two statues on plinths, framing trees and a change in grass colour at the threshold (live 2026-11-09 R04).
- **The second region opens on a vista that promises the goal.**
  - The first view from the cave mouth holds tall, narrow pillars and one huge pointed tower in gold haze (live 2026-11-09 A11).
  - From the ridge they read as pale silhouettes, and narration points across the chasm (live 2026-11-09 E02).
  - Below, a long row of repeated masonry arches spans the chasm floor (live 2026-11-09 E03, E13).
- **Tall accents repeat at several depths.** The store images repeat tall, narrow forms (rock needles, a keep with a vertical light shaft) at several distances. This comes from the store-thumbnail study, `outputs/research-2026-11-25/aesthetics-grand-soul.md` section 2.
- **Banners name places on arrival**, and the save slot keeps the name (live 2026-11-09 A10, E04).
- **Fragments sit on overlooks**, where the view explains the next leg (live 2026-11-09 E09).
- **Weak points.**
  - On the descent, a tree's canopy cuts the sightline to both the architecture and the next stretch of path (live 2026-11-09 E13).
  - The dark lighting state dims distant landmarks (live 2026-11-09 E15).

## 6. Boss access

- **Finding a boss.**
  - The tutorial boss sits on the opening path, behind a warning caption (video V1@6:23–6:37). Today the captions also offer a way round it (video V6@7:41 (frame); row 10a).
  - Later bosses stand as walls on the main route (video V1@26:38–26:56).
  - Some are reached through NPC leads. The NPCs that teach echoes appear only after the player first beats the Tereth boss (V3, the uploader's description).
- **Opening the way.**
  - Bosses open the way on (video V1@26:38–26:56). The tutorial boss no longer does: in the current opening, the white rune at its door leads into the next region, and earns the region badge, with the boss unbeaten (video V6@10:26–10:32 (frame)).
  - Some first wins bring out new NPCs (V3 description).
  - Chapter badges hang on bosses (page badges: Goldveil Eilora).
- **Returning and retrying.**
  - Fragments are the respawn points, and they catch falls (live 2026-11-09 E03, E11).
  - **Both boss doors checked have a fragment close by.**
    - The tutorial boss has one at its door in both builds. In V1's build, a defeated player was fighting again about 7 s after coming back (video V1@8:20–8:32 (frame)). In the current opening, the boss leaps in about 30 s after the fragment's menu, through a curtain and along a short path (video V6@7:58–8:28 (frame)).
    - In V7, the runner unearthed a fragment at 14:20. After a short walk, a black screen and a red tunnel, a named boss's bar is up by 16:30 in a red arena (video V7@14:20–16:30 (frame)).
    - Not checked: V7's other fights, and all of part 2, which its description says is not damage-free (https://www.youtube.com/watch?v=6yfR-SK77F0, 85 min, 13 Jul 2026). V7 is billed as no-hit and has music only.
  - Players retry a great deal: about six attempts on the tutorial boss, and about two hours on the second (video V1@8:24–9:09, 30:36–30:52).
  - Players refight bosses. People in the game's Discord talk about farming one (video V4@8:58–9:07), and the Tereth boss has to be fought again later in the story (V3 description).
  - One player believed a gold marker at a beaten boss's arena lets you skip it on return. This is unverified (video V4@22:51–23:04).
- **Arena tasks.** Some fights add a job (video V2@8:12–8:52):
  - destroying flesh masses around the arena starts one fight;
  - in another, the boss falls over after enough damage, and the player can strike its head for heavy damage.
- **A fixed main-boss sequence.** Players publish runs of "all main bosses", so the main bosses form a list players can name. Two videos have this in their titles: V7 and https://www.youtube.com/watch?v=6yfR-SK77F0.

## 7. Recommendations for Asura's Path

Each recommendation names:
- the part of Asura's Path it changes;
- the evidence behind it;
- the check that would prove it.

The owners named are the sessions that hold those files today.

### R1. The arrival view shows the first leg and the far goal (first journey)

- **Where.** Every new player goes through the Sanctuary's northern gate to the Monastery Gate altar in the gateway glade (`Overworld.Gateway`; `Objectives.portalDetail`). The card then leads through training at the gate, the first foe at the Bell Terrace and the Pillars tablet (`Objectives.Opening`).
- **Change.** Set the altar's spawn yaw, and open one gap in the canopy, so that the first frame holds two things:
  - the Bell Terrace pavilion roof, lit by its lanterns. It is the card's first destination, about 1,100 studs up the road (`GEOGRAPHY_PLAN.md`, long-route distances).
  - the summit temple, which the geography plan already makes visible from every region.

  The card's first line names the pavilion. The summit stays unnamed until later.
- **Why.**
  - The reference's narration names a far goal in its first minute (beyond the castle) and a near one (the white light) (video V1@1:57–2:19).
  - Phantom Blade Zero does the same in its first region: the hero's first line names a far town, and the stream is the near goal (`outputs/research/wayfinding-pbz/ROUTE_STUDY.md`, section 2, step 1).
  - It opens its main region by walking the player out of a dark cave into a lit vista, with the goal across a chasm (live 2026-11-09 A09–A11, E02).
  - Where it gives no such cue, players learn the wrong way by dying (video V2@3:34–3:58).
- **Check.**
  - A raycast from the spawn eye, at player height and default FOV, reaches the pavilion roof and the summit silhouette without hitting terrain or foliage.
  - One Studio Play capture of the arrival frame.
- **Owner.** Landmark and biome loop (`local_61c51544`).

### R2. Wayfinding toll: a bell rings from the direction of the next leg (first journey, then everywhere)

- **Where.**
  - `SakuraCompass`.
  - `WaypointMarker`.
  - `RouteGuide`, which already points at the next usable step (a doorway or bridgehead) rather than straight across a ravine.
- **Change.** When the player stands still for a few seconds with an objective tracked, or taps the compass, one bell tolls from the direction of RouteGuide's next step.
  - The toll is a 3D sound placed on that bearing at a short distance.
  - The compass shows a small, steady bell mark at that bearing for a moment.
  - There is no text. The toll is off in combat and in the lobby.
- **Why.**
  - The reference's most-used direction cue is a narration line that tracks distance (the song grows louder), and players act on it (video V1@5:39–5:53; V3@13:12–13:34; V4@28:22).
  - The reference also has a companion who names a compass direction (video V1@14:27–14:47).
  - A bell from the true direction carries the same information without words. It belongs in a game about bells, and it reaches players who skip text.
- **Check.**
  - A pure test that the toll's bearing equals RouteGuide's staged target, never the straight line across a ravine.
  - A Play capture with the sound source marked.
- **Watch.** The existing bell calls (`BellCallRules`: Danger, Rest and Look here) are player-to-player pings within 60 studs. The toll is a solo cue and needs its own bell sound, so the two are never confused.
- **Originality.** Phantom Blade Zero's checkpoints are bells. One heals, opens the map and is said to help find the path, and ringing one draws threads on the map (`ROUTE_STUDY.md` section 2, steps 4 and 9). That study's section 6 will rule out bell checkpoints and the red-thread look. The toll stays a sound from a bearing: it marks no rest point, heals nothing, draws nothing on the map, and no voice explains it. Our altars stay the rest points.
- **Owner.** UI rebuild session (`local_648d051f`) for the compass mark; audio as the orchestrator assigns it.

### R3. The first overworld altar shows what altars do (first journey)

- **Where.**
  - New profiles kneel first at the Primal Bonfire. Its card says resting sets the respawn point and refills the gourd (`Objectives`, the FirstRest step).
  - The Monastery Gate altar is the first altar in the overworld.
  - The altar menu has a Travel page (`InterfaceController`).
- **Change.** The first time the player kneels at the Monastery Gate, show one short card:
  - this altar is now your respawn point;
  - Travel now lists two altars, the Bonfire and the Gate, so it reads as a network rather than a single home button;
  - kindled altars appear on the M map.
- **Why.**
  - The reference's first rest point teaches resting, levelling and fast travel inside the first minutes (video V1@2:47–3:06; live 2026-11-09 E03).
  - A returning player later could not remember where fast-travel entries led (video V4@45:51–46:55). The list should say what each entry is from the start (see R9).
- **Check.** A test that the card's lines match what the altar really does, plus a Play run through the first two kneels. The card says nothing about falls: under R4's decision, a fall on the overworld returns the player to the last safe ground, not to an altar.
- **Owner.** UI rebuild session.

### R4. No unmarked lethal edge on the first journey's main route (first journey; later Amberfall and the Ashen Stair)

- **Where.**
  - The route from the Monastery Gate past the Bell Terrace to the Bellwood face.
  - The eye tunnel's descent, and the basin route from the gate terrace over the rim to the forest (`BELLWOOD_EXPANSION_PLAN.md`, section 3).
  - Later, the Amberfall chasm and the Ashen Stair.
- **Change.**
  - Give every main-route edge with a lethal drop a lip the player can read: a root, kerb stones, a rail or a rope. Open drops are allowed only where the landing is walkable.
  - Extend the expansion plan's route probe (gate 4, which already samples the switchback every 4 studs for gradient and width). It should also report any lethal edge, within a set distance of the route's centre line, that has no lip.
- **Why.**
  - The V2 reviewer's deaths in 2.5 hours were nearly all falls (video V2@1:41–2:06).
  - The 9 Nov session went off an unfenced overlook three times (live 2026-11-09 E03, E11, E12).
  - V1 fell within the first five minutes (video V1@4:10–4:21).
- **Check.**
  - The probe reports no unmarked lethal edge on the first journey.
  - A Studio Play walk ends with zero rescues (gate 8 of the expansion plan, widened to the whole first journey).
- **Decided (orchestrator, 8 Dec, provisional; the creator may overrule).**
  - On the overworld, a fall costs less than a combat death. The player returns to the last safe ground at a cost of 15–30% of maximum health, keeps progress and essence, and sees no death screen.
  - Inside a boss arena, a fall counts as that fight's normal defeat and retry.
  - The landmark loop builds both halves.
- **What the decision changes here.**
  - Today a fall does no damage. Health drops only through the void, hazards and scripts (`CharacterService.luau:502`). An edge is lethal in effect when its drop ends over unwritten ground or below the written floor. There the overworld guard sends the body to the nearest written altar's spawn at no cost (`OverworldService.luau:571-597`). Under the decision, the guard returns the player to the last safe ground at the 15–30% health cost instead. That needs a safe-ground point and the health cost in the guard.
  - The reference had three outcomes for a fall: back to the cave, back beside the fragment, or a Defeat screen (live 2026-11-09 E03, E11, E12). One rule for the overworld and one for arenas removes that guesswork.
  - The lip rule still stands. A cheaper fall still costs the player the route they were reading.
  - Every arena with an open edge must show that edge before the fight starts, because a fall there now ends the attempt. Today that is the Storm Crown:
    - it has no perimeter walls, and its fight box stops 42 studs short of the rim (`Overworld.luau:414-416`);
    - a fighter who drops 25 studs below the floor already goes through the normal knockout (`WorldService.luau:1366-1368`), so the code matches the arena half of the decision;
    - the blockout's twelve broken pillars stand far apart in that margin and do not mark the edge (`Overworld.luau:502-523`), and the authored crown kit already owes a rim lip (`Overworld.luau:454`).
    - The check: the lip runs the whole rim and reads from anywhere in the fight box at the combat camera's distance.
- **Owner.** Landmark and biome loop.

### R5. Region thresholds you can read before you cross (region chain)

- **Where.**
  - The authored border bands between regions, each 150–400 studs (`GEOGRAPHY_PLAN.md`, line 6).
  - The long route crosses three of them: Bellwood to Amberfall (the gully cave), Amberfall to the Saltreach (the caravan descent), and the Saltreach to the Ashen Stair (the pass foot) (`Overworld.LongRoute`).
  - The sealing pillars in `LANDMARK-BUILD-SPEC.md` section 7.
- **Change.**
  - Mark each of those crossings, and every other border a main road crosses, with a pair of sealing pillars standing as a gateway. The existing region banner fires as the player walks between them.
  - Give each region a recommended level band, set in `Overworld.Regions`.
  - The pillars' sigils hold a steady gold when the player's level meets the band, and a steady ember red when it falls short. The sigil also changes shape (closed when the band is met, broken when not), so the cue never rests on colour alone.
  - Nothing pulses or flickers: the project bans flashing and strobing.
- **Why.**
  - The reference warns of a too-hard place only through a greyed map list (live 2026-11-09 A02), or by letting an over-levelled enemy kill the player (video V2@3:34–3:58).
  - Deepwoken puts its harder sea behind gates in a wall, and its wiki gives a power band for the starter island (DEEPWOKEN_COMPARISON.md, D-02 and D-07).
  - A visible gate that states the level a region was made for lets the player choose, instead of learning by dying.
- **Check.**
  - A layout test that each main-road crossing has a pillar pair within 60 studs of the road.
  - A pure test of the sigil rule against the level bands.
- **Settled (orchestrator, 8 Dec; the creator may overrule).** The bands, the sigil rule and the pillar sites are in [LEVEL_BANDS_2026-12-08.md](../../orchestration/LEVEL_BANDS_2026-12-08.md). One correction to this recommendation: no foe is stronger in a later region, so a band states the level a region was made for, not how strong its enemies are.
- **Owner.** Landmark and biome loop for the pillars, the sigil states and the band data.

### R6. Six chains point the way to the six sovereigns (boss access: finding and returning)

- **Where.** The six sovereigns, by the names in force (`docs/canon/CANON_MAP.md` section 1.3):
  - Anselm, the Fallen Abbot (GrandmasterShen), at the lake;
  - Marshal Voss and the Horned Bulwark, the Twin Sentinels, on the shelf east of the Bellwood;
  - Hester, the Starless Oracle (SovereignWu), at the Starless Observatory in the Golden Ravine;
  - Skarn, Wyrm of the Ashen Stair (AzureWyrm), on the Storm Crown;
  - Cairn, the Unwoken Colossus (SlumberingTitan), in the Bellwood;
  - Drust, the Blood-Rimed Mute (VenerableBaize), in the Ossuary court of the Frostmere basin.

  The five courts are in `Overworld.Courts` and `ReservedArenas`. Today each court's objective line is a text direction (`Objectives`, COURT_LINES).
- **The canon it rests on** (`docs/canon/CANON_MAP.md` section 1.1):
  - the six eaten souls were chained to the broken pillars;
  - Voss and the Bulwark share one chain;
  - the ferryman counted six chains around the seventh's heart;
  - laid to rest, the chains fall silent.
- **Change.**
  - Once the Abbot falls and the courts open, each court's chain appears on the SakuraCompass. It is a small chain mark at the court's bearing, shown whenever the player is in that court's region. The Twins get one mark, since they share one chain.
  - When a sovereign is laid to rest, its chain falls silent: the mark hangs still and grey, and stays as the way back to the court. The Abbot's chain is the first to fall silent.
  - The M map shows a court only after it has been sighted, or after its chain has appeared.
- **Why.**
  - Reference players reach later bosses by memory and NPC leads, and still lose the way (video V3@2:42–2:56; V4@44:33–46:37).
  - This turns a fact of our canon into the finder, so the cue explains itself inside the story.
- **Originality.** In Phantom Blade Zero, red threads pull the hero toward a checkpoint and close paths (`ROUTE_STUDY.md` section 2, steps 4 and 9). The chains here stay a compass mark at a bearing: no strand in the world, no line on the map, and nothing that blocks a path.
- **Check.**
  - A pure test that each chain's bearing equals the court gate's bearing.
  - A pure test that a chain appears only after its court's required boss has fallen.
  - Every line about the chains keeps the never-say list (`CANON_MAP.md` section 1.2): never why the seventh vow failed, or what resting the six does.
  - Nothing on the HUD hints that the Emissary is the seventh before the Abbot says it in his fight. The marks appear only after that fight.
- **Owner.** canon-world to approve the fiction; the UI rebuild session for the compass mark.

### R7. An altar near every court door, with a measured runback (boss access: retrying)

- **Where.** Every court and boss arena. Two known runbacks:
  - The Storm Trail took 127 s to walk from its trailhead to the Storm Crown (`PROJECT_STATE.md`, 5 Dec 2026).
  - The Twin Sentinels' objective line starts from the Bamboo Shrine.
- **Change.**
  - Give each court an altar within a short, tested walk of its gate. It is kindled on first arrival and listed on the Travel page.
  - Use the geography plan's existing target for the Ashen Stair as the bar: a runback of 90 s or less from the refuge to the barrier (`GEOGRAPHY_PLAN.md`, the MountainAscent row).
- **Why.**
  - Reference players retry bosses many times: about six attempts on the tutorial boss, and about two hours on the second (video V1@8:24–9:09, 30:36–30:52).
  - The reference keeps those retries short. A fragment stands at the tutorial boss's door, about 7 s from the fight in the older build and about 30 s in the current one, and another stands a short walk before a later boss (section 6).
  - Long runbacks turn each retry into a chore.
- **Not taken.** The reference now lets a player walk round its tutorial boss through a white rune at the door (row 10a). Shen's barrier stays as it is, because the project's hard limits protect it.
- **Check.** A walker run from each court's altar to its gate, the same kind used for the Storm Trail, comes in at 90 s or less.
- **Owner.** The boss sessions (Wyrm, Titan, Wu, and whoever holds the Twins) for their courts; the orchestrator for Baize.

### R8. Every landmark gets an orientation role and a map entry, and the sunken temple stays secret until the tunnel (landmarks)

- **Where.**
  - `LANDMARK-BUILD-SPEC.md`.
  - `Overworld.Landmarks`, which today holds six entries from the greybox era: BrokenBellTower, FarSideAqueduct, GateStatue, WatchBeacon, ThousandSteps and SummitTemple.
  - `WorldMap.sighted`, which counts a landmark as sighted from within 20 times its height, by distance alone.
- **Change.**
  1. Give each landmark in the spec one orientation role, then confirm it with sightline tests. A first proposal:

     | Role | Seen from | Landmarks |
     |---|---|---|
     | Far beacon | Two or more regions | The summit temple; the Chained Floating Rocks; the Colossal Sword |
     | Region anchor | Most of its own region | The Fallen Giant's crown spires; the Cliff Monastery; the Frozen Waterfall Shrine; the Burning Fortress Gate |
     | Road marker | Along the roads | Sealing pillars; waystone shrines |

  2. Register the built hero landmarks in `Overworld.Landmarks` so the M map can show them. Of the spec's landmarks, only the Thousand Steps has an entry today.
  3. When the sunken temple is registered, exempt it from distance sighting. Mark it only once the player leaves the eye tunnel, through a found flag set at the exit. Otherwise the 20-times-height rule would put it on the map from the road and spoil the reveal the whole Bellwood design is built around.
  4. Give each far beacon a night signature from its tagged lanterns (`AsuraLanternLight`), so it still reads in the dark.
- **Why.**
  - The reference's first vista steers by tall, backlit silhouettes at several depths (live 2026-11-09 A11, E02, E13).
  - But its dark state dims them (live 2026-11-09 E15), and its canopy cuts their sightlines (live 2026-11-09 E13).
  - Deepwoken's free map marks most landmarks, and keeps some hidden places off the map until visited (DEEPWOKEN_COMPARISON.md, D-03).
- **Check.**
  - Sightline raycasts from road points in each region, as `sightlines.luau` already does for the basin, with each role's visibility as the pass mark.
  - A map test that the sunken temple stays hidden until its found flag is set.
- **Owner.** Landmark and biome loop; `WorldMap` is shared with the UI rebuild session.

### R9. Signs, Travel entries and spoken directions agree with what the player can see (getting lost)

- **Where.**
  - The waystone shrines at every road fork, with their signposts, cairns and steles (`LANDMARK-BUILD-SPEC.md`, section 7).
  - The Travel page.
  - Directions spoken by Lin, Gao, the Hermit, the Qasr Melh townsfolk and the witness birds.
- **Change.**
  1. Each signpost names the landmark visible down its road ("to the fallen face"), not a region.
  2. Each Travel entry says in one line what its altar overlooks (for example, "below the broken bell tower"), with its region.
  3. Any line that gives a direction names a landmark and a compass word that matches the SakuraCompass labels. One line fails this today: the Twins' card sends the player "north" along a leg the compass calls south (section 9).
- **Why.**
  - A reference player with the map and fast travel still said he did not know where to go, and could not recall where entries led (video V4@45:51–46:37, 50:06–50:15).
  - The hints players followed most directly were spoken directions that named a direction or a place (video V1@14:27–15:11; V3@4:27–4:59).
- **Check.**
  - A layout test that each signpost's named landmark is in the sightline from its fork.
  - A data test that every Travel entry has an overlook line.
  - A pure test that every compass word in a direction line falls in the compass sector of the leg it describes. Compute the bearing with `SakuraCompass.bearing` from the leg's route points.
- **Owner.** Landmark and biome loop for the signposts; the UI rebuild session for Travel; the canon-into-world chat for the spoken lines.

## 8. Originality risk found in our own plans

The Golden Ravine (Amberfall) design in `GEOGRAPHY_PLAN.md` follows the reference's second region step by step:
- an "amber cave approach → bright overlook → 450-stud layered chasm → far-side structure" (line 24);
- a map landmark, `FarSideAqueduct`, described as a far-side arched aqueduct seen through peach haze;
- a cool alternate lighting state for the same region.

The 9 Nov session walked the same sequence in the reference's Goldland:
- an amber cave (live 2026-11-09 A09);
- an overlook with a rest point (live 2026-11-09 E09);
- a chasm (live 2026-11-09 E02);
- far-side arches in peach haze (live 2026-11-09 E11, E13);
- a switch from gold light to blue (live 2026-11-09 E14, E15).

The earlier review even proposed the same contrast, an enclosed approach opening onto a readable vista, for Longfields' first reveal (`outputs/hero-grand-soul-review-2026-11-09/MAP_COVERAGE.md`, last paragraph). The plan dropped the reference's names, but the layout and lighting beats still match. The route nodes remain in code (`Overworld.LongRoute`: G1_AmberCave, Altar_RavineOverlook, G3_Crossing, G4_FarSide). The newer spec's Amberfall (the Cliff Monastery and the Broken Ravine Bridge) changes the landmark, though a ravine with a crossing remains.

**Recommendation for the landmark loop:** check which of these beats are still built or planned, then change at least the approach and the far-side form:
- the cave approach;
- the overlook altar;
- the chasm crossing;
- the far-side aqueduct;
- the cool lighting state.

## 9. For canon-world's first slice: how the detour from the shrine route reads

canon-world asks this chat how the detour from the shrine route to the Twins' court reads (`docs/canon/CANON_MAP.md` section 5.5, which in draft 2 records this answer). pbz-wayfinding holds the turn at the clue standards and what the gate shows from a distance, so this section leaves those to it.

**The route today.**
- **The card** (`src/shared/Objectives.luau:248-249`) places the court on the high shelf east of the Bellwood. It tells the player to go east from the Bamboo Shrine, then north along the court's west wall to its gate.
- **The surveyed walk** (`tools/test_twins_court.luau:43-48`) runs in three legs:
  - from the Bamboo Shrine altar at (-2600, -3600), east and a little south to (-2130, -3330);
  - along the court's west wall at x ≈ -2050, from z -3270 to -2980;
  - east into the gate at (-1900, -2980).
- **Length.** 1,176 studs on the flat. At the player's walk speed of 22.4 studs/s (`CombatSettings.luau:240`), that is about 53 s, or 35 s at sprint speed, before slopes and fights.

**Finding: the card's "north" points the wrong way on the compass.**
- SakuraCompass puts north at world -Z (`src/client/Controllers/SakuraCompass.luau:3`; the bearing is `atan2(x, -z)`). The wall leg runs toward +Z, which the compass shows as south, and the gate faces south.
- The court's own test calls the gate's face "the north wall line" (`tools/test_twins_court.luau:243`). The code's +Z-as-north usage has reached the player's text.
- A player who turns until the compass reads N and walks along the wall walks away from the gate.
- The other two court lines agree with the compass:
  - the Storm Trail runs toward -Z (north) to the Crown gate (`Overworld.luau:812-818`);
  - the Caravan Descent road runs toward +Z (south) to Hester's shelf, then +X (east) up the stair (`Overworld.luau:785-787`).
- **Fix: one word in the card.** "then south along the court's west wall to its gate". It is claim C13 in canon-world's slice (`CANON_MAP.md` sections 2 and 5.3, draft 2). **Landed on 8 Dec in 8b66385** (`Objectives.luau:249`), with R9's bearing test, `tools/test_direction_words.luau`, which the old wording fails.
- **Audit of every other live direction line (8 Dec).** A search of `src/` for compass words in strings found no other wrong direction:
  - the Sanctuary's northern gate lies toward -Z (the region "extends north past the Ascension gate", `WorldDefinitions.luau:281`);
  - Gao's forge is the Blacksmith Loggia at the plaza's -X side, so "west of the bonfire" holds (`WorldDefinitions.luau:267`);
  - the rival's east balcony is the Promenade at +X (`WorldDefinitions.luau:268`);
  - the Hermit's crew rumours compute their compass words with north at -Z (`RobberCrews.luau:284-286`);
  - the Amberfall shrine board's "north rim stands" lie about 420 studs toward -Z of the board (`EasterEggs.luau:242-250`).
- **One label disagrees with the compass, a minor case.** The porter's tally (Mountain Ascent) labels its three sacks West, Middle and East along its own axis. The room is turned 87°, so the "West sack" stands at the south end of the row and the "East sack" at the north end (`OddCorners.luau:466-485, 611-618`, placed by `Kit.toWorld`). The labels send no one anywhere, because the puzzle is solved by counting knots, but the prompt and the compass disagree. Labels without compass words would fix it. **Fixed on 8 Dec in ab7a954** (canon map C21): the prompts now name the sack by the hook, the middle sack and the sack at the far end (`OddCorners.luau:613-615`).
- **Where "+Z is north" comes from.** The code holds two conventions.
  - The compass, the world map, the wind and the crew rumours put north at -Z, as `Overworld.luau:5` states for the whole world (`WorldMap.luau:34`, `Wind.luau:12`, `RobberCrews.luau:285`).
  - Arena code calls +Z north. An arena's default entrance is "the +Z (north) face" (`ArenaFaces.luau:3`, `BossArenas.luau:187`, `WorldDefinitions.luau:21`).
  - The Twins court's notes, wall builder and test follow the arena convention ("The gate is on the north face", `Overworld.luau:357`; `north = c.Z + hz + ring + 3`, `Overworld.luau:619`; `tools/test_twins_court.luau:243`). So do Shen's colosseum layout (`AshColosseumLayout.luau:4`), the deserter post's frame (`StairDeserterPost.luau:12`) and the retired campaign (`MonasteryZones.luau:13`, under `Overworld.RetiredRegions`, `Overworld.luau:106`).
  - The Storm Crown's notes use the compass's words: its +Z stair face is the "south face" (`Overworld.luau:436`).
  - Only the Twins card carries the arena convention to the player. A line written from the court's notes says north, which is the likely way the card went wrong. R9's test computes bearings from coordinates, so it holds whichever word the code uses.

**How the detour should read.**
1. **Leaving the main road is a visible choice.**
   - The long route leaves the Bamboo Shrine for the Desecrated Cloister (`Overworld.LongRoute`).
   - At the shrine, a waystone names both ways by what lies down each (R9): the court's way, and the road on to the Cloister.
   - Reference players treat the obvious way as a suggestion, and one refused it on purpose (video V4@28:08–28:16). A detour that is plainly optional, and plainly returnable, suits that.
2. **Two legs and a handrail, with the right compass word.** Once the word is fixed, the card gives a compass word, a handrail (the west wall) and a goal (the gate). That is the shape of the line the reference's player followed straight into the town: a compass word, a short distance and a place (video V1@14:27–15:11).
3. **The toll (R2) follows the legs, not the straight line.**
   - The straight line from the shrine to the gate meets the court's west wall at about z -3100, roughly 115 studs short of its south-west corner.
   - RouteGuide's next step should be the corner where the wall leg starts, about (-2070, -3270), and then the gate.
4. **The way back is short enough.**
   - The surveyed walk is about 53 s at walk speed, inside R7's 90 s bar, so this court needs no new altar if the player rested at the shrine.
   - A Play walk from the altar to the gate should confirm it, the same kind of walk as the Storm Trail's.
5. **One chain mark for the pair, falling silent after.**
   - Voss and the Bulwark share one chain (`CANON_MAP.md` section 1.1), so the compass shows one mark (R6).
   - When the pair falls, the mark falls silent as the After scene's braziers go cold (`CANON_MAP.md` section 5.2). The two cues say the same thing in two places.

## 10. Next steps

1. **The video pass is done (8 Dec).**
   - The orchestrator gave this chat agy slot 1. agy could not take a YouTube link as video input and saw nothing, so the slot went back the same night, and this chat checked frames in the built-in browser instead.
   - Checked:
     - V6 end to end through its preview sheets, with paused frames at the captions, the first fragment, the boss door, both defeats, the way round and the arrival;
     - V1 at 2:05–2:38, 6:25, 8:20–8:32, 14:40–15:14 and 18:10–18:42;
     - V3 at 0:12–0:21;
     - V7 through its preview sheets, with paused frames at 14:20–16:30 and 19:10–20:15.
   - Not checked: the map in motion, the rest of V3, V7's other fights and all of part 2.
   - The frame log is [video-frames.md](video-frames.md). One mark stays *(transcript)*: the archers in row 20.
2. **Hand-offs made.**
   - canon-world (`local_efaaec27`) has R2, R3, R6, R9 and section 9, merged into CANON_MAP draft 2 (e6fd200) as proposals, with C13 among the slice's claims. The direction-word audit and the sack labels in section 9 went to it on 8 Dec.
   - The orchestrator relayed R1, R4, R5, R8 and section 8 to the landmark loop (`local_61c51544`), with the Golden Ravine redesign as the top item. The Storm Crown's rim lip under R4's arena rule went the same way on 8 Dec.
   - Combat Systems (`local_8036ed34`) has the boss-access and combat-onboarding points.
3. **Open.**
   - pbz-wayfinding (`local_da4d4032`) landed checkpoints 1 and 2 of `outputs/research/wayfinding-pbz/ROUTE_STUDY.md` on 8 Dec (sections 1–6). Compared the same day, the two references agree, and nothing conflicts:
     - both name a far goal and a near direction early (R1; its section 6.1, item 4);
     - both lose players who hold the tools. Here, a player with the map and fast travel did not know where to go or where the entries led (video V4@45:51–46:37). There, nothing shows the route between fixed points (its section 5). R8 and R9 here, and its item 8 (a map that shows how the roads connect, from `Overworld.Edges`), answer both;
     - both studies recommend a rest point at the boss door (R7; its item 2). The frame check found one at the tutorial boss's door and one a short walk before a later boss (section 6);
     - both keep our bells as landmarks and sound, never checkpoints, and our altars as the rest points (R2; its section 6.2). Its bell checkpoints and red threads set the originality limits in R2 and R6.
   - Its section 7, the Asura's Path route, was compared on 8 Dec in `PBZ_SECTION7_COMPARISON.md`: the rest point at the boss door, the way round, and the rest point before a later boss, with a change list for canon-world. This chat's notes for it are in the shared folder (`open-world-reference-for-pbz-wayfinding.md`).
   - Boss-storytelling (`local_e963c545`) overlaps R6 and R7; canon-world merges the two.

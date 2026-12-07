# Canon map: where the story meets the player

Draft 1, 7 December 2026, by the canon session (started by the orchestrator). The two audit passes (boss lore and handoffs; expansion cards) merge into draft 2.

This map answers one question: which piece of the approved story goes where in the world, and who builds it. It covers the lore research, the shipped narrative code, the boss data and the expansion board. Each row says where a first-time player meets the fact and who owns that place.

Nothing enters the game from this map until the owner of each file has agreed the claim.

## 0. How to read it

A fact reaches the player through one of five carriers:

| Carrier | What it is | Systems that exist |
|---|---|---|
| Route | The road and what stands on it: a prop, a carving, a gate line, a sightline | NarrativeWorld, BossArenas dressing, BiomeDressing, EasterEggs, OddCorners |
| NPC | A spoken line, a choice, a node that changes with progress | NarrativeCatalog nodes, DialogueActions.opening and followup, HearthScene |
| Fight | An encounter, a phase change, a banner | BossRoster phases, the BossDuo oath, Victory banners |
| Find | A tablet, a bowl, a cache, a forge card, a Codex entry | NarrativeCatalog.Lore, BowlMemories, ArsenalCatalog, CodexView |
| After | Something that looks or reads different once a fight or step is done | ClearedGround, HearthScene, QuestRules flags, ShenLakeRules |

Status words:
- **Shipped**: in `src/` (path given).
- **Planned**: a board card or backlog row exists.
- **Proposal**: this map's suggestion; it needs its owner's yes.
- **Gap**: approved canon with nothing in the game yet.

## 1. The canon in force

### 1.1 The premise
Source: `outputs/research/asuras-path-development/story-decisions.md` section 1.3 ("The Seventh Seat"), approved by the creator (backlog ST-1 and ST-6, both DONE). Restated here with the names in force (1.3 below); the source still uses the old names.

1. The Abbot kept the bell monastery on the jade mountain. Six celestial pillars held the Abyss shut.
2. Seven disciples each poured a bell and swore a vow to keep a pillar. Six vows took. The seventh bell rang flat, and nobody would say why. It was hung on the terrace, where no pilgrim would ask.
3. The Abbot feared the vows would die with the people who held them. He set bowls for seven and, before dawn, ate the six who held vows. The seventh was gone by morning.
4. Swallowing the vows broke the pillars. Jade splintered and fell like rain (the Splintering) and took Gao's eyes. The Abyss woke.
5. The six eaten souls were chained to the broken pillars. The two sentinels went into one chain together, and their grief became one. The Abbot's own soul was chained with them; he sleeps at the Bellwood until his relic is taken.
6. That makes six sovereigns: the Abbot, the frost beast, the colossus, the Oracle, the Twin Sentinels and the wyrm.
7. The seventh died later, unchained and unmourned. It had shared their table, so their six chains hold it too. The ferryman counted six chains around its heart and sent it back in a borrowed body. That is the Emissary, the player.
8. Lay the six to rest and the chains fall silent. Then the seventh chooses. Cross: the seventh seat stays empty. Remain: the Emissary takes the seat and carries their names.

The count, so later lines agree:
- Seven disciples sat at the table. Six were eaten: Drust, Cairn, Hester, Voss, the Bulwark and Skarn. The seventh is the Emissary.
- Voss and the Bulwark share one chain, and the Abbot wears the sixth. Seven souls, six chains, six sovereigns.
- Lin's voiced "Six disciples became sovereigns" is the order's tidy version. Her later voiced "The table says otherwise" points at the seventh bowl.

### 1.2 Never say
Source: `story-decisions.md:74-79`.
- Why the seventh vow failed.
- Whether resting the six opens the Abyss. A character may fear it (the Bell Wardens, Gao), but narration, tablets and the Codex never confirm it.
- Which bell the first errand robs. The errand bell and the Hermit's "seventh is on the Terrace" stay unjoined.
- That the Emissary is the seventh, until the Abbot says it in his fight (reveal stage 6, not built).
- The first keepers stay nameless. The Abbot is the only abbot.

### 1.3 Names in force
Display names only; ids never change. Source: `outputs/research/boss-names/PROPOSAL.md` Option 1, applied on 4 December as an orchestrator decision (`expansion/ORCHESTRATOR-DECISIONS-2026-12-04.md`). The creator may overrule it.

| Id | Name and title | What the soul paid (forge line, `src/shared/ArsenalCatalog.luau:93-95`) |
|---|---|---|
| GrandmasterShen | Anselm, the Fallen Abbot | six vows that were not his |
| DemonicChimera (his second phase) | The Sundered Host | the last of Anselm |
| VenerableBaize | Drust, the Blood-Rimed Mute | his voice |
| SlumberingTitan | Cairn, the Unwoken Colossus | his waking |
| SovereignWu | Hester, the Starless Oracle | her sight of the stars |
| TwinSentinels | Marshal Voss and the Horned Bulwark, the Twin Sentinels | being two |
| AzureWyrm | Skarn, Wyrm of the Ashen Stair | his human shape |

Other names in force: the Emissary; Lady Lin, Keeper of the Censers; Master Smith Gao; the Wandering Hermit (`src/shared/NarrativeCatalog.luau:16, 23, 29`); the Splintering; phase names Chained Vow and Vow Unmade.

Rule for new diegetic text (carvings, gate lines, signs, tablets): name a sovereign by office ("the Abbot", "the sentinels", "the Oracle", "the wyrm") wherever a personal name is not needed. The offices survived both naming passes.

### 1.4 Factions
Source: `story.md` section 2, `story-grimdark.md` section 4.

| Faction | Home | Wants | Where it shows now |
|---|---|---|---|
| The Hearth (Lin, Gao) | The Sanctuary | The six at rest, then the crossing | Lin's and Gao's nodes; HearthScene. Gao voices the doubt (C7) |
| The Bell Wardens | The Bellwood; a sister house in Amberfall's cliff monastery | The bells ringing and the six chained | The Hollow-Bell Warden at the Bell Graves. No Warden speaks yet |
| The Salt Compact | The Saltreach, Qasr Melh | The six chained so the ore keeps seeping; sells ore, buys remembrances | The grave-robber camp on the Canyon Tomb forecourt (M1-03), the Grave-Robber Captain, toll captain and salt-road bandits, the crew rumour (M2-06) |
| The Ossuary Chapter | Frostmere, Vesperhold | The dead buried, not rung | The Chapter diggers and the ledger quest (M1-06) |
| The Hermit | His hut in the Bellwood | Nothing; fixed prices | Trades, weaknesses, rumours, the bell answers |

### 1.5 History layers, dug up in order
1. The nameless first keepers, before the Abbot (proposal: the Underhall is their work).
2. The Abbot's order: seven bells, seven bowls.
3. The Feast and the Splintering.
4. The Emissary's borrowed body and the bloodstain wraith.
5. The present road.

### 1.6 The eight reveal stages
Source: `story.md` section 3, `story-grimdark.md` section 5. Tablets can be read in any order, so no stage depends on one.

| # | Where | What the player learns | Status |
|---|---|---|---|
| 1 | The tongueless bell on the road from Gateway Glade to the Bell Terrace; Lin's "Who hung the bell?" | Seven bells, six hang | Shipped: `src/server/Services/NarrativeWorld.luau:23` (bell, prompt at `:52`), `NarrativeCatalog.luau:69` |
| 2 | Gao's forge | The ore was a bell, and a man gave himself to it | Shipped: `NarrativeCatalog.luau:74-76` |
| 3 | The Hermit, once the iron is lifted | The seventh bell is on the Terrace | Shipped: `NarrativeCatalog.luau:85-86`, `src/shared/QuestRules.luau:147` |
| 4 | The Bell Graves: the Hollow-Bell Warden falls | The seventh bell was never silent | Partly shipped: the banner (`src/shared/WorldDefinitions.luau:480`) and the cleared grave field (M5-01). Gap: the seventh bell left hanging silent (ST-3.4) |
| 5 | Lin, after the Feast and Founder tablets | The table had seven | Shipped: `NarrativeCatalog.luau:73`, `QuestRules.luau:155` |
| 6 | The Abbot's fight on the lake | "Seventh. You crawled back." | Gap: SG-1d and ST-3.6 |
| 7 | The Ashen Stair chain run and guard post | The chained rocks are pillar shards; the roster has seven names, six legible | Gap: ST-3.7 (landmark-owned) |
| 8 | Lin's Release, then the Dawn tablet | Remain takes the seventh seat | Shipped as the ending; the seat itself stays unsaid |

## 2. Contradictions to settle first

Ranked by how soon a first-time player meets them.

| # | Conflict | One side | Other side | Fix | Owner |
|---|---|---|---|---|---|
| C1 | The event has two names in the first minutes | Prologue card one: "THE JADE CATACLYSM" (`src/client/Controllers/PrologueController.luau:23`); Codex title "MEMORIES OF THE JADE CATACLYSM" (`src/client/Controllers/CodexView.luau:14`) | Gao's voiced greeting, re-recorded 2 December: "I lost my eyes to the Splintering" (`NarrativeCatalog.luau:17`, commit 2e0d2b3) | "THE SPLINTERING" and "MEMORIES OF THE SPLINTERING" (story-decisions group B, never applied). Two strings | Opening voice (prologue), UI rebuild (Codex) |
| C2 | The Abbot is Anselm on his bar and Shen in a voiced line | Boss bar, prologue, objectives, forge say Anselm (`WorldDefinitions.luau:776`, `PrologueController.luau:23`, `src/shared/Objectives.luau:341`, `ArsenalCatalog.luau:93`) | The Hermit's voiced weakness line: "Deflect Shen's discipline... Leap over the frost serpent's sweep. Strike the titan's ankles" (`NarrativeCatalog.luau:33`, clip `Voice_Hermit_Weakness`, `src/shared/PresentationAssets.luau:94`) | Re-voice that one clip with offices, so it survives a rename: "Deflect the Abbot's discipline, evade his hunger. Leap the frost beast's sweep. Strike the colossus at the ankles; separate the twin sentinels before their grief becomes one." Text and clip id change in one commit; the node id stays (the M2-06 rumour hangs off it) | ElevenLabs session (clip, after a usage check); upload needs the creator's yes |
| C3 | All three court gates name Shen | "not until Shen has fallen" (`src/shared/Overworld.luau:404`), "felled Shen" (`:451`, `:487`); the wyrm's objective "east of Shen's peak" (`Objectives.luau:251`) | Every bar and objective says Anselm | Offices: "not until the Abbot has fallen", "felled the Abbot", "east of the Abbot's peak". Text only, plus `tools/test_twins_court.luau:577`, which asserts the word Shen | The Twins line ships in the slice (section 5). Wyrm and Oracle lines: their owners |
| C4 | Drust is a serpent in voice and a four-legged beast in the fight | `NarrativeCatalog.luau:33` "the frost serpent's sweep" | The quadruped sculpt and fight | Folded into the C2 re-voice | As C2 |
| C5 | Hester's observatory appears twice | Her court is the Starless Observatory in Amberfall (`Overworld.luau:487`, commit 690d6da) | Frostmere's ruined observatory reuses her kit under snow (commit 09fa346) | Give the Frostmere ruin its own story: an older watch post of the Oracle's order, abandoned before the Splintering, or a Chapter ossuary in a borrowed shell. Never a second Hester | Landmark and biome loop |
| C6 | The Salt Compact lost its sovereign | `story.md` 2.3 ties the Compact to "the reserved Titan arena" in the Saltreach | The colossus now sleeps under the Bellwood (creator, 4 December; `Overworld.luau:338`) | The Compact keeps its trade, robbers and ledger quest. Its tie becomes its want (all six chained, ore seeping) and its buying of remembrances. No sovereign sits in the Saltreach | Canon session (this map), expansion loop (cards) |
| C7 | Gao sounds like a Warden | `story.md` 2.1: the Hearth, Lin and Gao, wants the six at rest | HearthScene, Gao: "They kept the Abyss shut" and "Your incense will not hold them" (`src/shared/HearthScene.luau:54-56`) | Keep it: it is Gao's fear, which 1.2 allows. Gao is the Hearth's doubter. No later line may confirm the fear | Canon session (this map) |
| C8 | The docs still use the old names | story-decisions 1.3 and the expansion CONTEXT say Shen, Zhao and the Ox, the Azure Wyrm | Option 1 names in the game | Docs only. Section 1 here is the restatement to use | Canon session |

C1 to C4 change text or one voice clip and nothing else. C5 needs a story for an existing landmark. C6 to C8 are settled in this map.

## 3. The map, in walking order

### 3.1 The Sanctuary (the lobby)
- NPC, shipped: Lin's greeting and "Tell me of Anselm" (`NarrativeCatalog.luau:23-27`, voiced); Gao's greeting (`:17`, voiced); Lin's bell errand nodes (`:67-73`, voiced).
- After, shipped: HearthScene, once after any sovereign falls (M5-02).
- Find, shipped: the prologue cards and the Codex (C1 applies to both); the forge price lines at Gao's forge.
- Gap, planned: six lit censers and one cold stand (ST-2.1, `src/server/Services/SanctuaryBonfire.luau`). Lobby dressing, so it needs a lobby look check.

### 3.2 The road from Gateway Glade to the Bell Terrace (Bellwood)
- Route, shipped: the tongueless bell and its iron, between the Gateway Glade altar (-2200, 60, -1400) and the Bell Terrace altar (-3000, 140, -2000) (stage 1).
- Fight, shipped: the Hollow-Bell Warden at the Bell Graves (-3060, 140, -2060), beside the Terrace altar (stage 4).
- After, shipped: the cleared grave field (M5-01).
- Gap: the seventh bell left hanging silent on the Terrace (ST-3.4).
- NPC, shipped: the Hermit's hut (-3400, 160, -2700), on an optional path from the Terrace altar (`Overworld.luau:724, 834`). Greeting, trades, the voiced weakness line (C2, C4), the bell answers (stage 3), the crew rumour.

### 3.3 The Bamboo Shrine and the F4 tablets (Bellwood)
- Find, shipped: the Bamboo, Founder ("The seventh rang flat, so we hung it on the terrace", `NarrativeCatalog.luau:44`) and Wraith tablets near the shrine altar (-2600, 220, -3600). Reading Founder and Feast changes Lin's answer (stage 5).
- Route, shipped: the Twins' clue standards on the west verge of their court, on the shrine route (M4-01; `Overworld.luau:402`).

### 3.4 The Desecrated Cloister and the F5 tablets (Bellwood)
- Find, shipped: the Pillars ("Anselm alone was trusted with their names"), Feast, Bell and Emissary tablets near the cloister altar (-4400, 200, -3900).
- Find, shipped: the easter eggs of the seventh (`src/shared/EasterEggs.luau`: a seventh censer stand, a rack of seven hooks and six cords, a flat bell, an empty seventh bowl, a seventh seat) and the bowl memories (M5-03, M5-05).

### 3.5 The Bellwood temple, the relic and the lake: the Abbot
- Route, shipped: "Take the Abbot's relic from the upper hall", then "Step onto the stilled water to face Anselm" (`Objectives.luau:341-344`).
- Fight, shipped: Anselm, then the Sundered Host. The lake and its barrier are protected.
- Gap: stage 6, "Seventh. You crawled back." Needs a voice clip and the Abbot's presentation owner.

### 3.6 The Broken Processional Court: the Twin Sentinels (Bellwood, east shelf)
- Route, shipped: the objective card (`Objectives.luau:247-254`), the clue standards, two empty guard plinths at the gate, the oath carving on the west plinth: "what the first lays down, the second takes up" (`NarrativeCatalog.luau:55`).
- Fight, shipped: the pair; when one falls, the survivor takes the Oath of the Fallen (`src/server/Services/BossDuo.luau:69`).
- After, shipped: LEGEND FELLED; the forge line "paid with being two"; the Codex shows the pair only after an earned clear.
- Gap: nothing at the court changes after the fight. This is the first slice (section 5).

### 3.7 The Underhall: Cairn (under the Bellwood)
- Behind `Overworld.UnderhallEnabled = false` (`Overworld.luau:14`); the arena box waits on the shelf (`:338`).
- Proposal: the Underhall is the first keepers' work (layer 1), the only place that layer shows. Owner: the Titan session.

### 3.8 Amberfall Ravine: Hester and the Wardens' sister house
- Route and fight, shipped: the Starless Observatory court (gate line C3).
- Gap: the Wardens' cliff monastery has no carrier in `src/`. Cheapest: a notice line (EX-21) or a named wanderer (EX-26) who speaks for the Wardens.

### 3.9 The Saltreach: the Salt Compact
- Shipped: Qasr Melh, the grave-robber camp on the Canyon Tomb forecourt, the Grave-Robber Captain (-9070.93, 159.578, -3869.48), the frightened digger, the ledger quest, toll captain and bandits, the crew rumour.
- Gap: the Compact's want (chains for ore) has no line. Cheapest: one line in the captain's banner or the ledger (C6).

### 3.10 Frostmere Heads: the Ossuary Chapter and Drust
- Shipped: Vesperhold (-2800, 650, -6400); the Chapter diggers; the ruined observatory (C5).
- Planned: Drust's ossuary court (reserved at -2000, 378, -4720); its bell tower pad is in progress in another session's working copy.

### 3.11 The Ashen Stair and the Storm Crown: Skarn
- Shipped: the stair deserters and Quartermaster Seln; the Storm Crown court (gate line C3, objective line C3).
- Gap: stage 7, the chain run and the guard post roster (ST-3.7, landmark-owned).

### 3.12 The Ash Colosseum summit
- Find, shipped: the Pagoda and Dawn tablets. Dawn: "Gao forged no chain for the seventh soul. Lin kept no incense for its passing." (`NarrativeCatalog.luau:47`)

### 3.13 The ending
- Shipped: Lin's Release, Cross or Remain, and the closing scene "Six chains have fallen silent" (`src/shared/EndingRules.luau`).

## 4. Gaps, with the cheapest carrier

| Gap | Cheapest carrier | Owner |
|---|---|---|
| No court changes after its fight | Per-player After scene keyed on the felled list (`AsuraBosses`), one row per court | Canon session: the Twins first (section 5); other courts by their owners |
| Stage 4: the silent seventh bell | Per-player prop after the Warden, as in M5-01 | Expansion loop |
| Stage 6: the Abbot's line | A bark at his phase change; needs a clip | Abbot presentation owner (orchestrator) |
| Stage 7: the chain run roster | Route props on the Ashen Stair | Landmark and biome loop |
| Six censers, one cold stand | Lobby dressing | Needs an owner; lobby look check |
| The Wardens have no voice | A notice line or a named wanderer | Expansion loop (EX-21, EX-26) |
| The Compact's want is unsaid | One line on the captain or the ledger | Expansion loop |
| The first keepers have no trace | Underhall carvings | Titan session |

## 5. The first slice: the Broken Processional Court

### 5.1 Why this slice
- **Least overlap.** The Twins' fight belongs to the Wu and Twins session, idle since 5 December. Their court came from expansion cards M4-01 to M4-05, all built; the expansion loop works elsewhere now. No other session has uncommitted edits in the slice's files. The one pending edit in `Overworld.luau` is a Frostmere pad far from the gate line.
- **The other sovereigns overlap more.** The Abbot's lake is shared with the orchestrator's Shen recovery, the opening voice work and the protected barrier. Skarn's court is being worked on. Cairn's Underhall is behind a flag. Drust has no live court. Hester's observatory shares its kit with the Frostmere ruin (C5).
- **It is the next place a new player is sent.** After the Abbot, the objective card offers a court in the player's region first, then by region order (`Objectives.luau:357`), and the Twins' court is the Bellwood's only live court.
- **Its canon is confirmed but unjoined.** One chain for two; their grief became one; "paid with being two"; the carving at the gate; the survivor's oath. Nothing ties the carving to the fight, and nothing at the court changes afterwards.

### 5.2 The beats

| Beat | Carrier | What the player meets | Files |
|---|---|---|---|
| Approach | Route | The sealed gate names the office: "Scratched under the bar: not until the Abbot has fallen." | `src/shared/Overworld.luau:404`, `tools/test_twins_court.luau:577` |
| Approach | Route, Find (shipped) | Objective card, clue standards, empty guard plinths, the oath carving | none |
| Fight | Fight | When the survivor takes the Oath of the Fallen, the banner's second line is the carving's own words: "What the first lays down, the second takes up." | `src/shared/NarrativeCatalog.luau:55` (the carving gains `Oath` and `After`), `src/server/Services/BossDuo.luau:69` (the cue carries `line`), `src/client/Controllers/InterfaceController.luau:1291` (the banner shows it) |
| After | After | For a player who has felled the pair: the carving gains one line, "Both have laid it down." (EX-29), and the two gate braziers stand cold, with a thin smoke. Players who have not felled them see the court as before | new `src/shared/CourtAftermath.luau`, new `src/client/Controllers/CourtAftermath.client.luau`, new `tools/test_court_aftermath.luau` |
| After | Find (shipped) | Forge line "paid with being two"; the Codex pair | none |

Why these lines: the carving promises the oath passes from one to the other; the fight shows it pass; the second reading closes it. The cold braziers say the court is no longer kept. Nothing explains why the seventh vow failed or what resting does to the Abyss.

The After scene reads only the felled list WorldService already mirrors to the player (`src/server/Services/WorldService.luau:283`). It adds no server state, no persistence and no remote, builds nothing solid, and changes only the local player's view. Its table has one row per court, so the other court owners can add theirs.

### 5.3 File claims to agree before editing

| File | Change | Owner to ask |
|---|---|---|
| `src/shared/Overworld.luau:404` | One string | Expansion loop (M4-01); committed from a patched HEAD copy, leaving the pending Frostmere pad alone |
| `tools/test_twins_court.luau:577` | Expect "Abbot" instead of "Shen" | Expansion loop |
| `src/shared/NarrativeCatalog.luau:55` | Two fields on the TwinOath carving | Expansion loop (M4-05); opening voice, in case it is editing this file |
| `src/server/Services/BossDuo.luau:69` | One cue field | Wu and Twins session, idle: the orchestrator approves for it |
| `src/client/Controllers/InterfaceController.luau:1291` | The enrage banner's second line | UI rebuild |
| Three new files | The After scene and its test | Nobody (new) |

### 5.4 Verification
- Static: the new test and the updated Twins tests; `ASURA_BUILD_OUTPUT=work/verify.rbxlx bash tools/verify_all.sh`.
- Studio, one client: a player who has felled the Abbot follows the objective card from the Bamboo Shrine to the gate, detours to the Hermit's hut and back, reads the carving, fights, sees the oath line at the enrage, leaves through the gate and sees the second reading and the cold braziers, then reads where the card sends them next.
- Studio, two players: one has felled the pair and one has not. Only the first sees the After scene. In a shared fight, both see the oath line.
- Results are reported separately: static review, local regression, Studio single client, Studio multiplayer.

### 5.5 What the research sessions may change
- Boss storytelling: the wording of the oath line and the second reading, and whether the braziers or the plinths carry the change.
- Phantom Blade Zero wayfinding: the turn at the clue standards and what the gate shows from a distance.
- Open-world reference: how the detour from the shrine route reads.

## 6. Owners

| Area | Session |
|---|---|
| Orchestrator; the Abbot's animation recovery | local_49bb5ffa-b0a0-4bdc-af6f-d8224aa197cb |
| UI rebuild: title, HUD, character creation, inventory | local_648d051f-7ce7-4832-b8cc-1a8929a29c2c |
| Skarn (Azure Wyrm) | local_bde69e06-8df6-43ab-92d4-702cc9b6d069 |
| Cairn (Slumbering Titan) | local_85adc2c5-5afc-4874-b191-b7e726842706 |
| Hester and the Twin Sentinels (idle since 5 December) | local_7915fa1b-1412-4f46-a5cb-f435e7a53b90 |
| Landmark and biome loop | local_61c51544-7023-426d-a9b0-eef2a381076b |
| Expansion loop (board cards) | local_98ba4c46-6cdd-4353-a349-23d2e560f7b0 |
| Opening voice | local_ad3d990b-6a58-419e-82b9-b449d2b630a4 |
| ElevenLabs audit | local_2c2b9e64-dc0c-4c79-9c41-a83a35898387 |
| Research: boss storytelling | local_e963c545-7cce-41e0-bcb1-1cbf681dc352 |
| Research: Phantom Blade Zero wayfinding | local_da4d4032-a841-448b-86d4-f0cc5d31f7c5 |
| Research: open-world reference | local_cddc1736-7909-4c43-b8be-1b1497ab4859 |

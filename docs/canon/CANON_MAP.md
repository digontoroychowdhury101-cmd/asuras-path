# Canon map: where the story meets the player

Draft 2, 8 December 2026, by the canon session (started by the orchestrator). Draft 1 was commit 96a229d.

This map answers one question: which piece of the approved story goes where in the world, and who builds it. It covers the lore research, the shipped narrative code, the boss data and the expansion board. Each row says where a first-time player meets the fact and who owns that place.

Nothing enters the game from this map until the owner of each file has agreed the claim.

**Changes since draft 1.**
- Two audits merged: boss lore and handoffs, and the expansion board's cards. Their notes stay in the canon session's scratch space; every finding used here was rechecked against the working tree on 8 December.
- The ending is not shipped in any reachable sense: it needs all six sovereigns rested, and two of them never spawn (C11). This is the highest-impact finding.
- Twelve new contradictions, C9 to C20, ranked with the first eight by when a new player meets them.
- The open-world reference answered the slice's detour question. Its first finding is a defect on the slice's own route: the Twins' card says north where the compass shows south (C13).
- The slice now covers the card's direction word and all four court braziers, and its claims table has a status column.

## 0. How to read it

A fact reaches the player through one of five carriers:

| Carrier | What it is | Systems that exist |
|---|---|---|
| Route | The road and what stands on it: a prop, a carving, a gate line, a sightline | NarrativeWorld, BossArenas dressing, BiomeDressing, EasterEggs, OddCorners |
| NPC | A spoken line, a choice, a node that changes with progress | NarrativeCatalog nodes, DialogueActions.opening and followup, HearthScene |
| Fight | An encounter, a phase change, a banner | BossRoster phases, the BossDuo oath, Victory banners |
| Find | A tablet, a bowl, a cache, a forge card, a Codex entry | NarrativeCatalog.Lore, BowlMemories, ArsenalCatalog, CodexView |
| After | Something that looks or reads different once a fight or step is done | ClearedGround, HearthScene, QuestRules flags, ShenLakeRules, CourtAftermath (new, section 5) |

Status words:
- **Shipped**: in `src/` and reachable (path given).
- **Built, unreachable**: in `src/`, but no player can get to it.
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
9. (Added 24 December 2026, approved by the creator.) Skarn paid with his human shape and became the weather itself. One of his bolts struck the gate of the Twin Sentinels; Voss caught it and has held it, frozen, ever since. Voss has one bolt, Skarn has the whole sky.

The count, so later lines agree:
- Seven disciples sat at the table. Six were eaten: Drust, Cairn, Hester, Voss, the Bulwark and Skarn. The seventh is the Emissary.
- Voss and the Bulwark share one chain, and the Abbot wears the sixth. Seven souls, six chains, six sovereigns.
- Lin's voiced "Six disciples became sovereigns" is the order's tidy version. Her later voiced "The table says otherwise" points at the seventh bowl.
- One bell rings flat: the seventh, on the Terrace. Any other flat bell reads as a second seventh (C15). It is the Hollow-Bell Warden's bell. "Silent" means nobody rings it now: it hangs unrung on the Terrace, and its flat note is heard only when the Warden strikes it, in his toll in the opening and in his fight (orchestrator ruling, 15 Dec; creator may overturn).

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
| DemonicChimera (his second phase) | The Sundered Host, Vessel of Six Vows (the subtitle is Option 1's, `PROPOSAL.md:33`; the game shows none yet, C12) | the last of Anselm |
| VenerableBaize | Drust, the Blood-Rimed Mute | his voice |
| SlumberingTitan | Cairn, the Unwoken Colossus | his waking |
| SovereignWu | Hester, the Starless Oracle | her sight of the stars |
| TwinSentinels | Marshal Voss and the Horned Bulwark, the Twin Sentinels | being two |
| AzureWyrm | Skarn, Wyrm of the Ashen Stair | his human shape |

The Twins' price: the shipped "being two" stands as the canon wording. `story-decisions.md:221` has "what kept them two", but the forge line has a 40-character limit (`PROPOSAL.md:128`) and the meaning is the same.

Other names in force: the Emissary; Lady Lin, Keeper of the Censers; Master Smith Gao; the Wandering Hermit (`src/shared/NarrativeCatalog.luau:16, 23, 29`); the Splintering; phase names Chained Vow and Vow Unmade. Region display names: the Bellwood, Amberfall Ravine, the Saltreach, Frostmere Heads, the Ashen Stair (`src/shared/Overworld.luau:51-55`). "GoldenRavine" and the other region keys are ids, never display text.

Rule for new diegetic text (carvings, gate lines, signs, tablets): name a sovereign by office ("the Abbot", "the sentinels", "the Oracle", "the wyrm") wherever a personal name is not needed. The offices survived both naming passes.

### 1.4 Factions
Source: `story.md` section 2, `story-grimdark.md` section 4.

| Faction | Home | Wants | Where it shows now |
|---|---|---|---|
| The Hearth (Lin, Gao) | The Sanctuary | The six at rest, then the crossing | Lin's and Gao's nodes; HearthScene. Gao voices the doubt (C7) |
| The Bell Wardens | The Bellwood; a sister house in Amberfall's cliff monastery | The bells ringing and the six chained | The Hollow-Bell Warden at the Bell Graves. No Warden speaks yet |
| The Salt Compact | The Saltreach, Qasr Melh | The six chained so the ore keeps seeping; sells ore, buys remembrances | The grave-robber camp on the Canyon Tomb forecourt (M1-03), the Grave-Robber Captain, toll captain and salt-road bandits, the crew rumour (M2-06) |
| The Ossuary Chapter | Frostmere, Vesperhold | The dead buried, not rung; remembrances buried unforged | The Chapter diggers and the ledger quest (M1-06), Sister Yun's bowl, the kneeling gravedigger at the Canyon Tomb (M5-07). Its bell tower is C17 |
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
| 1 | The tongueless bell on the road from Gateway Glade to the Bell Terrace; Lin's "Who hung the bell?" | Seven bells, six hang | Shipped: `src/server/Services/NarrativeWorld.luau:23` (bell, prompt at `:52`), `NarrativeCatalog.luau:69`. Gap: the rest of the stage 1 props (G1) |
| 2 | Gao's forge | The ore was a bell, and a man gave himself to it | Shipped: `NarrativeCatalog.luau:74-76` |
| 3 | The Hermit, once the iron is lifted | The seventh bell is on the Terrace | Shipped: `NarrativeCatalog.luau:85-86`, `src/shared/QuestRules.luau:147` |
| 4 | The Bell Graves: the Hollow-Bell Warden falls | The seventh bell was never silent | Partly shipped: the banner (`src/shared/WorldDefinitions.luau:480`), the cleared grave field (M5-01) and the Warden staying down (M5-04). Gap: the seventh bell left hanging silent (G2) |
| 5 | Lin, after the Feast and Founder tablets | The table had seven | Shipped: `NarrativeCatalog.luau:73`, `QuestRules.luau:155` |
| 6 | The Abbot's fight on the lake | "Seventh. You crawled back." | Gap: SG-1d and ST-3.6 (G3) |
| 7 | The Ashen Stair chain run and guard post | The chained rocks are pillar shards; the roster has seven names, six legible | Gap: ST-3.7 (landmark-owned). A crow already promises the roster (C19) |
| 8 | Lin's Release, then the Dawn tablet | Remain takes the seventh seat | Built, unreachable (C11). The Dawn tablet itself can be read early (C20) |

### 1.7 The creator's story answers (14 December 2026)
Source: `work/CREATOR_INTERVIEW_2026-12-14.md`, its spoken direction and the six answers the creator accepted at 15:47, all six of them. These rule over anything above that disagrees; 1.1 to 1.6 stand where nothing here changes them.

1. **Seven souls, six fights.** The creator's "seven sovereigns" are the seven souls in the chains: the Abbot, Drust, Cairn, Hester, Voss, the Bulwark and Skarn. Voss and the Bulwark count as two souls in one chain and one fight. No seventh boss is added. The great boss Verity (approved by the creator, 24 December 2026; `docs/canon/BOSS_SHEETS.md`, sheet 8) is not one of the six and wears no chain. The statue woman stands above them all.
2. **Two sevens, kept apart.** Seven disciples sat at the table (1.1): the six eaten and the Emissary. Seven souls wear the chains: the Abbot and the six eaten. Story text never adds the two sevens together.
3. **Six stays true as chains.** The code's six sovereigns (`EndingRules.Sovereigns`) and Lin's voiced lines ("six sovereigns", "Lay all six to rest") count chains, not souls, so they stay true. No voiced line changes for this canon.
4. **The Ascetic.** The statue woman in the Sanctuary (the fused tree and statue) is named by office only: the Ascetic. She gave the Emissary the string of fate; a flashback shows it (the creator's wish). At the end she tries to kill the player and they fight; the player doubts before that fight. Her fight comes after the six rest; where it sits against Lin's Release is open.
5. **The Bell Warden.** The friend is named by office only: the Bell Warden. He walked with the Emissary, and he dies trying to stop the Emissary cutting the first chain. Both die in that fight; the string lets only the Emissary live. He does not come back, as a foe, an underling or a ghost.
6. **The string of fate.** One silver-white thread, never red (that is Phantom Blade Zero's look). In the world it guides the player along the road to the next sovereign (FateThread, 14 Dec). In the story it is the Ascetic's strand, and why the Emissary woke.
7. **Guided order.** The Abbot (Anselm), the Twins, Hester, Skarn. Cairn and Drust take their places once their fights are live (lore's order puts them after the Twins).
8. **Put off.** The ocean and the ship wait until the string and the shrines are in.

How this meets the older rules:
- 1.2 still binds. Nothing says the Emissary is the seventh before the Abbot's line in his fight. The opening shows an unnamed fighter, never called a disciple or the seventh.
- "Asura" stays out of story text. It names the game only (SG-2.9); the player is the Emissary.
- The first keepers stay nameless. The Ascetic is an office, not a name, and her tie to the first keepers is not canon yet.
- Never confirm that resting the chains opens the Abyss. The Bell Warden may fear it; that fear is why he draws.
- The waking: the Emissary wakes stripped of everything, follows the thread, regains weapons and skills, then faces the sovereigns (the creator's words). This fits 1.1's "sent it back": the ferryman counted six chains, and the Ascetic's strand was the seventh hold.

## 2. Contradictions to settle first

**Read first.** C11 and C17 need a decision now. C11: no player can reach the ending. C17: the Chapter's court is about to get a bell anyone can ring, and its placement is not committed yet, so this is the cheapest moment to decide.

Ranked by when a first-time player meets them, in walking order: the Sanctuary, the Bellwood road, the Hermit, the Bamboo Shrine and the Twins' gate, the Abbot, Amberfall, the Saltreach, Frostmere, the Ashen Stair, the summit, the ending. Ids are stable across drafts; the table is in rank order.

| Rank | # | Conflict | One side | Other side | Fix | Owner |
|---|---|---|---|---|---|---|
| 1 | C1 | The event has two names in the first minutes | Prologue card one: "THE JADE CATACLYSM" (`src/client/Controllers/PrologueController.luau:23`); Codex title "MEMORIES OF THE JADE CATACLYSM" (`src/client/Controllers/CodexView.luau:14`) | Gao's voiced greeting, re-recorded 2 December: "I lost my eyes to the Splintering" (`NarrativeCatalog.luau:17`, commit 2e0d2b3) | "THE SPLINTERING" and "MEMORIES OF THE SPLINTERING" (story-decisions group B, never applied). Two strings. Both done 8 Dec: the Codex title (this session, at the UI owner's request) and card one, which now reads THE SPLINTERING in `OpeningVoice.luau` (3d1f93a) | Opening voice (prologue), UI rebuild (Codex) |
| 2 | C9 | Lin's first line gives the wrong reason the Emissary cannot cross, and leans on a never-say rule | Lin's voiced greeting: "Your soul cannot cross while the six sovereigns bind the Abyss." (`NarrativeCatalog.luau:24`, clip `Voice_Lin_Greeting`, `src/shared/PresentationAssets.luau:85`). With "Lay all six to rest, and the road beyond death may open" (`:27`), a player can conclude that resting the six frees the Abyss | Premise point 7: the six chains hold the seventh because it shared their table. 1.2: narration never confirms the Abyss fear | Re-voice: "Your soul cannot cross while six chains hold it." Text and clip change in one commit; the node id stays. Done 8 Dec: voiced and Approved in 2995d67, wired in aff44de; the greeting is now that sentence alone, word for word with the clip | Opening voice or ElevenLabs session (clip, after a usage check); upload needs the creator's yes |
| 3 | C10 | The forge, open from the start, lists two sovereigns who cannot be found, under old place names | Locked cards "Remembrance of Drust", "Defeat Drust to earn its remembrance" (`src/client/Controllers/ArsenalTabs.luau:100-112`); titles "Iron Tessen of the Frosted Ridge", "Colossal Odachi of the Crypt", "Azure Chain Scythe", "Heaven-Piercing Guandao", "Starless Jade Spell Staff" (`ArsenalCatalog.luau:13-24`) | Drust and Cairn never spawn (C11). The regions are Frostmere Heads and the Bellwood's Underhall. Option 1 drops the blue label. The guandao is "Heaven-Piercing Lightning Guandao" elsewhere (`src/simulation/WeaponExpansion.luau:47`) | Titles by place and office: Frostmere for the tessen, the Underhall for the odachi, no "Azure", one name for the guandao. Locked cards for the two missing sovereigns wait on C11 | Owner to agree: ArsenalCatalog has no active owner |
| 4 | C15 | A second flat bell near the Terrace road | Easter egg: "It rings flat, a half-tone low." (`src/shared/EasterEggs.luau:218`); its clue: "A small bell on the Hermit's road, below the Bell Terrace, rings flat. Leave it be." (`:229`) | The seventh "rang a half-tone flat" (`src/shared/HiddenWalls.luau:195`) and hangs on the Terrace (`NarrativeCatalog.luau:44`). It is the only flat bell a player can find, so it reads as the seventh, against 1.2 | Drop "flat" from both lines, or the creator keeps it as a deliberate echo | Expansion loop |
| 5 | C2 | The Abbot is Anselm on his bar and Shen in a voiced line. The crew rumour (M2-06) hangs off the same node, so every rumour buyer hears it again (`NarrativeCatalog.luau:82-83`) | Boss bar, prologue, objectives, forge say Anselm (`WorldDefinitions.luau:776`, `PrologueController.luau:23`, `src/shared/Objectives.luau:341`, `ArsenalCatalog.luau:93`) | The Hermit's voiced weakness line: "Deflect Shen's discipline... Leap over the frost serpent's sweep. Strike the titan's ankles" (`NarrativeCatalog.luau:33`, clip `Voice_Hermit_Weakness`, `PresentationAssets.luau:94`) | Re-voice that one clip with offices, so it survives a rename: "Deflect the Abbot's discipline, evade his hunger. Leap the frost beast's sweep. Strike the colossus at the ankles; separate the twin sentinels before their grief becomes one." Text and clip id change in one commit; the node id and its `CrewAsked` choice stay. Two of the four it names cannot be fought yet (C11): the line can wait for C11 or drop them. Done 8 Dec with all four named: voiced and Approved in 2995d67, wired in aff44de | ElevenLabs session (clip, after a usage check); upload needs the creator's yes; tell the expansion loop before the node changes |
| 6 | C4 | Drust is a serpent in voice and a four-legged beast in the fight | `NarrativeCatalog.luau:33` "the frost serpent's sweep" | The quadruped sculpt and fight | Folded into the C2 re-voice; done with it ("the frost beast's sweep", aff44de) | As C2 |
| 7 | C3 | All three court gates name Shen | "not until Shen has fallen" (`src/shared/Overworld.luau:404`), "felled Shen" (`:451`, `:487`); the wyrm's objective "east of Shen's peak" (`Objectives.luau:251`) | Every bar and objective says Anselm | Offices: "not until the Abbot has fallen", "felled the Abbot", "east of the Abbot's peak". Text only, plus `tools/test_twins_court.luau:577`, which asserts the word Shen | The Twins line is done (8 Dec, the slice). Wyrm and Oracle lines: their owners |
| 8 | C13 | The Twins' card sends the player the wrong way along the wall | "from the Bamboo Shrine, go east, then north along the court's west wall to its gate" (`Objectives.luau:249`) | The compass puts north at world -Z (`src/client/Controllers/SakuraCompass.luau:3`). The surveyed wall leg runs from z -3270 to -2980 (`tools/test_twins_court.luau:43-48`), and the gate stands on the court's +Z face at z -3000 (`Overworld.luau:369, 380`). The compass shows that leg as south | "south". One word. Done 8 Dec; the slice's test now derives the word from the gate's face and the compass. The test's "north wall line" (`tools/test_twins_court.luau:243`) is internal and can stay. The other two cards were checked against the route nodes: Skarn's "Storm Trail north" and Hester's "road south", "stair east" and "west door" are right, and the open-world reference's audit (8 Dec) found every other live compass word right. Likely cause: arena code calls +Z north (`src/shared/ArenaFaces.luau:3`, `src/server/Services/BossArenas.luau:187`, `src/shared/WorldDefinitions.luau:21`), and the Twins notes follow it (`Overworld.luau:357, 619`). Those comments stay; `tools/test_direction_words.luau` (R9) checks every court line's compass words against bearings from its legs, so a line written from those notes fails the build | Expansion loop (M4-05); in the slice |
| 9 | C16 | The seventh seat is "set for seven" and also has no cup | Clue: "the table is set for seven. Six sit." (`EasterEggs.luau:313`) | Egg: "The end seat is swept. No cup is set before it." (`:302`) | "the table has seven seats" | Expansion loop |
| 10 | C12 | The Abbot's second phase has no subtitle | The phase banner's second line is empty (`src/client/Controllers/InterfaceController.luau:1291`; phase name at `WorldDefinitions.luau:827`) | Option 1: "The Sundered Host, Vessel of Six Vows" (`PROPOSAL.md:33`) | Show "Vessel of Six Vows" through the banner line the slice adds (section 5) | The Abbot's presentation owner (orchestrator); UI rebuild |
| 11 | C14 | Hester's card uses a retired region name | "Her ruined observatory stands on the Golden Ravine plateau" (`Objectives.luau:253`) | The region is "Amberfall Ravine" (`Overworld.luau:52`) | "the Amberfall Ravine plateau", or "the plateau above Amberfall Ravine". One string | The Wu and Twins session (idle): the orchestrator approves for it |
| 12 | C5 | Hester's observatory appears twice | Her court is the Starless Observatory in Amberfall (`Overworld.luau:487`, commit 690d6da) | Frostmere's ruined observatory reuses her kit under snow (commit 09fa346) | Give the Frostmere ruin its own story: an older watch post of the Oracle's order, abandoned before the Splintering, or a Chapter ossuary in a borrowed shell. Never a second Hester | Landmark and biome loop |
| 13 | C18 | The ledger quest's endings slip on place and on "vow" | "Every opened grave in Frostmere has its name again." (`QuestRules.luau:65`); "The Chapter's vow is loosed at last." (`:61`) | The opened graves are at the Canyon Tomb (`NarrativeCatalog.luau:104`, `QuestRules.luau:57`). "Vow" is the canon's word for the seven | "Every opened grave at the Canyon Tomb has its name again." and a word other than vow, such as "The Chapter's watch is done at last." The board already marks the wording provisional | Expansion loop (M1-06) |
| 14 | C17 | The Chapter's own court gets a bell anyone can ring | "Ring" prompts on a "Great Bell" and a "Mourning Bell" (`src/server/Services/BellService.luau:13, 86`); tower and bells placed at the ossuary court in the landmark loop's working copy (`BiomeDressing.luau:1322-1325`, not committed) | "No bell will ring for them, only earth and stone as the Chapter promised." (`NarrativeCatalog.luau:126`); the Chapter buries and does not ring (`story.md:88`); planned guards turn away anyone who rings for the dead (`GuardRoster.luau:108, 117`) | Creator's call before the placement lands. This map recommends keeping the bell and making the taboo the point: the Chapter refuses it and a Chapter line names the bell it refuses; later, ringing it wakes Drust ("The bell gives back his voice", `outputs/boss-integration-2026-12-03/titan-underhall/BRIEF.md:148`). The alternative is one string: make the porch bell a bell for the living and the tower older than the Chapter. Orchestrator, 8 Dec (provisional, with the creator): keep the ringable bell as committed in 8cfd2ad and name the refused bell in one Chapter line; wire "wakes Drust" only once Drust exists. Done in aff44de: "The Mourning Bell will not ring for them, only earth and stone as the Chapter promised." (`NarrativeCatalog.luau:126`, not voiced) | Landmark and biome loop (bell), expansion loop (Chapter lines), creator |
| 15 | C21 | The porter's tally names its sacks against the compass (minor) | Prompts "West sack", "Middle sack", "East sack" (`src/shared/OddCorners.luau:613-615`), set out along the room's own X axis (`:466-485`) | The room is turned 87.11 degrees (`:618`), so by `Kit.toWorld` (`:695-698`) the West sack stands at the south end of the row and the East sack at the north end; the compass puts north at world -Z. The puzzle is solved by counting knots, so the labels send no one the wrong way | Names without compass words, counted from the weighing hook: "Near sack", "Middle sack", "Far sack". Prompt text only; the part names and the puzzle's `Match` stay. Done 8 Dec (ab7a954): "Sack by the hook", "Middle sack", "Sack at the far end" | Expansion loop (M3-05); done |
| 16 | C19 | A crow promises a slate that is not there | "Seven names are cut in the slate at the Stair post. I swept it on my way down." (`src/shared/WitnessBirds.luau:124`) | The deserters' post has a blank notice board (`src/shared/StairDeserterPost.luau:191-199`) | Write the slate on that board: seven names, the seventh worn away. That also carries stage 7's roster (G4). Keep the crow's line (`tools/test_witness_birds.luau:140` pins it) | Expansion loop (slate); landmark loop keeps the chain-shard reveal |
| 17 | C20 | The Dawn tablet can be read before its reveal stage | "Gao forged no chain for the seventh soul..." (`NarrativeCatalog.luau:47`), on the summit, readable any time (`Overworld.luau:130`) | Stage 8; 1.2 keeps "the Emissary is the seventh" unsaid until stage 6 | Keep it. It never names the Emissary, and a player reading it early holds a question, not an answer. Watch any edit to it | Canon session (settled here) |
| 18 | C11 | **The ending cannot be reached.** Highest impact | Lin: "Lay all six to rest, and the road beyond death may open." (`NarrativeCatalog.luau:27`). `Ending.stage` returns "Bound" while fewer than all six are rested (`src/shared/EndingRules.luau:14, 33-34`), and the "Return to Lady Lin" objective comes only from a later stage (`Objectives.luau:285`) | Drust and Cairn never spawn: bosses without a court are marked inactive (`Overworld.luau:2415-2431`); Cairn's Underhall is behind `UnderhallEnabled = false` (`:14`) | Not a text fix, and the canon count stays six. The ending opens when Drust and Cairn are fightable: Cairn through the Titan session's Underhall, Drust through a court like the other three (his court site is reserved, `Overworld.luau:329`). Until then a player who rests the four live sovereigns meets no next step. Orchestrator, 8 Dec (provisional; flagged to the creator): the ending asks for every live sovereign, one whose encounter the build enables. Done in aff44de: `Ending.Live` reads WorldDefinitions' Inactive flags, four this build (Shen, the Twins, Wu, Skarn); Cairn and Drust join the build their encounters go live, and story flags never stand in for a defeat (`tools/test_ending_live.luau`). Still open: the scene, the card and Lin's Release say six | Orchestrator; Titan session (Cairn); Drust has no owner |
| 19 | C6 | The Salt Compact lost its sovereign | `story.md` 2.3 ties the Compact to "the reserved Titan arena" in the Saltreach | The colossus now sleeps under the Bellwood (creator, 4 December; `Overworld.luau:338`) | Settled: the Compact keeps its trade, robbers and ledger quest. Its tie is its want (all six chained, ore seeping) and its buying of remembrances. No sovereign sits in the Saltreach | Canon session (settled) |
| 20 | C7 | Gao sounds like a Warden | `story.md` 2.1: the Hearth, Lin and Gao, wants the six at rest | HearthScene, Gao: "They kept the Abyss shut" and "Your incense will not hold them" (`src/shared/HearthScene.luau:54-56`) | Settled: it is Gao's fear, which 1.2 allows. Gao is the Hearth's doubter. No later line may confirm the fear | Canon session (settled) |
| 21 | C8 | The docs and some data still use old names | Docs: story-decisions 1.3 and the expansion CONTEXT say Shen, Zhao and the Ox, the Azure Wyrm; `expansion/DESIGN.md:71` | Data and comments: the Bulwark's kit "Iron Ox's Maul and Tower Shield" and "Ox-Yoke Crush" (`WeaponExpansion.luau:65, 72`, shown or not unchecked); `CodexView.luau:36`; `Overworld.luau:370, 1108`; the wyrm's fallback look still has two phases (`src/shared/LooksSovereigns.luau:114`) | Docs: section 1 here is the restatement to use. Data: rename when each owner next touches the file | Canon session (docs); each file's owner (data) |

Two lines that are not shown yet but will contradict canon once they are (the guard lore lines, G12): the cracked-bell captain's watch "still marches to the flat note" (`GuardRoster.luau:91`) gives a Warden watch the seventh's note, and the chained-rock brute "Hauled chained rock up the Ashen Stair for the summit temple" (`:122`) undercuts stage 7's reveal that the rocks are pillar shards. Reword both before any guard line is shown.

Checks that pass, from both audits: no shipped text says why the seventh vow failed; the ending's own text never says the Abyss opens (`EndingRules.luau:118`); the six-of-seven count agrees across the eggs, crows, walls, tallies and bowls; the Hermit stays neutral; every expansion string uses the Option 1 names or none; the one exception, `Overworld.luau:404` (C3), is fixed in the slice.

## 3. The map, in walking order

### 3.1 The Sanctuary (the lobby)
- NPC, shipped: Lin's greeting (C9) and "Tell me of Anselm" (`NarrativeCatalog.luau:23-27`, voiced); Gao's greeting (`:17`, voiced); Lin's bell errand nodes (`:67-73`, voiced).
- After, shipped: HearthScene, once after any sovereign falls (M5-02).
- Find, shipped: the prologue cards and the Codex (C1 applies to both); the forge cards and price lines (C10).
- Gap: six lit censers and one cold stand (G6).

### 3.2 The road from Gateway Glade to the Bell Terrace (Bellwood)
- Route, shipped: the tongueless bell and its iron, between the Gateway Glade altar (-2200, 60, -1400) and the Bell Terrace altar (-3000, 140, -2000) (stage 1). The flat-bell egg's clue stands on this road (C15).
- Fight, shipped: the Hollow-Bell Warden at the Bell Graves (-3060, 140, -2060), beside the Terrace altar (stage 4). He stays down for a player who beat him (M5-04).
- After, shipped: the cleared grave field (M5-01).
- Gap: the rest of stage 1's props beside the errand bell (G1); the seventh bell left hanging silent on the Terrace (G2).
- NPC, shipped: the Hermit's hut (-3400, 160, -2700), on an optional path from the Terrace altar (`Overworld.luau:724, 834`). Greeting, trades, the voiced weakness line (C2, C4), the bell answers (stage 3), the crew rumour.

### 3.3 The Bamboo Shrine and the F4 tablets (Bellwood)
- Find, shipped: the Bamboo, Founder ("The seventh rang flat, so we hung it on the terrace", `NarrativeCatalog.luau:44`) and Wraith tablets near the shrine altar (-2600, 220, -3600). Reading Founder and Feast changes Lin's answer (stage 5).
- Route, shipped: the Twins' clue standards at the turn along the west wall of their court (M4-01; `Overworld.luau:402`).
- Proposal (open-world reference): a waystone at the shrine that names both ways by what lies down each, the court and the road on to the Cloister, so leaving the road reads as a choice. Owner to agree; not in the slice.

### 3.4 The Desecrated Cloister and the F5 tablets (Bellwood)
- Find, shipped: the Pillars ("Anselm alone was trusted with their names"), Feast, Bell and Emissary tablets near the cloister altar (-4400, 200, -3900).
- Find, shipped: the easter eggs of the seventh (`src/shared/EasterEggs.luau`: a seventh censer stand, a rack of seven hooks and six cords, a flat bell, an empty seventh bowl, a seventh seat; C15, C16) and the bowl memories (M5-03, M5-05).

### 3.5 The Bellwood temple, the relic and the lake: the Abbot
- Route, shipped: "Take the Abbot's relic from the upper hall", then "Step onto the stilled water to face Anselm" (`Objectives.luau:341-344`).
- Fight, shipped: Anselm, then the Sundered Host (subtitle missing, C12). The lake and its barrier are protected.
- Gap: stage 6, "Seventh. You crawled back." (G3).

### 3.6 The Broken Processional Court: the Twin Sentinels (Bellwood, east shelf)
- Route, shipped: the objective card (`Objectives.luau:247-249`; its direction word is C13), the clue standards, two empty guard plinths at the gate, the oath carving on the west plinth: "what the first lays down, the second takes up" (`NarrativeCatalog.luau:55`). The gate line names Shen (C3).
- Fight, shipped: the pair; when one falls, the survivor takes the Oath of the Fallen (`src/server/Services/BossDuo.luau:69`).
- After, shipped: LEGEND FELLED; the forge line "paid with being two"; the Codex shows the pair only after an earned clear.
- The first slice changes the approach, the fight banner and the court after the fight (section 5).

### 3.7 The Underhall: Cairn (under the Bellwood)
- Behind `Overworld.UnderhallEnabled = false` (`Overworld.luau:14`); the arena box waits on the shelf (`:338`). Cairn is one of the two sovereigns the ending waits on (C11).
- Proposal: the Underhall is the first keepers' work (layer 1), the only place that layer shows. Owner: the Titan session.

### 3.8 Amberfall Ravine: Hester and the Wardens' sister house
- Route and fight, shipped: the Starless Observatory court (gate line C3; card C14).
- Gap: the Wardens' cliff monastery has no voice (G8).

### 3.9 The Saltreach: the Salt Compact
- Shipped: Qasr Melh, the grave-robber camp on the Canyon Tomb forecourt, the Grave-Robber Captain (-9070.93, 159.578, -3869.48), the frightened digger, the ledger quest, toll captain and bandits, the crew rumour and its tally.
- After, built (Studio owed): the kneeling Chapter gravedigger at the tomb once the captain falls (M5-07, commit 1b47fd1).
- Gap: the Compact's want (chains for ore) has no line (G9).

### 3.10 Frostmere Heads: the Ossuary Chapter and Drust
- Shipped: Vesperhold (-2800, 650, -6400); the Chapter diggers and the Gravedigger (-2200, 376.8, -4696); the ledger quest (C18); the ruined observatory (C5).
- In progress, another session's working copy: the bell tower, Great Bell and Mourning Bell at Drust's ossuary court (C17).
- Drust's court is reserved at (-2000, 378, -4720) and has no fight (C11).
- Written 8 Dec, placement owed: the find on the Gate Terrace's south-shoulder lookout (ROUTE_STUDY 7.1), `NarrativeCatalog.Finds.OssuaryLookout`, a Chapter watcher's slate under the ledge's lantern. "One scratch for each night someone watched the court, and beside every scratch the same word: silent." It holds the Chapter's rule (no bell rung) and the frost beast's price (his voice) without naming him or promising a fight. The landmark loop raises it at the east end of the LookoutLedge pad, with the lantern just behind (`src/shared/FindSites.luau` holds the place), read through ReadFind under the same id and never a POI (a POI records and pays on arrival); `tools/test_finds.luau` keeps its text rules.

### 3.11 The Ashen Stair and the Storm Crown: Skarn
- Shipped: the stair deserters, Quartermaster Seln and the toll book; the crows' Stair roll (C19); the Storm Crown court (gate line C3, objective line C3).
- Gap: stage 7, the chain run and the guard post roster (G4); the ration tally and the boots with no owner (G5).

### 3.12 The Ash Colosseum summit
- Find, shipped: the Pagoda and Dawn tablets. Dawn: "Gao forged no chain for the seventh soul. Lin kept no incense for its passing." (`NarrativeCatalog.luau:47`; C20)

### 3.13 The ending
- Built: Lin's Release, Cross or Remain, and the closing scene "Six chains have fallen silent" (`src/shared/EndingRules.luau`). Reachable from aff44de once the four live sovereigns rest (C11); its lines still count six.

## 4. Gaps, with the cheapest carrier

| # | Gap | Cheapest carrier | Owner |
|---|---|---|---|
| G0 | No court changes after its fight | Per-player After scene keyed on the felled list (`AsuraBosses`), one row per court | Canon session: the Twins first (section 5); other courts by their owners |
| G1 | Stage 1's props at the errand bell: the seven-hook rack with one bare hook, the cut road bell, seven bowls with one face down, six tally strokes and a struck seventh, the kneeling mat (ST-5.1, 5.2, 5.4 to 5.8). Lin's "I count six and stop there" (`NarrativeCatalog.luau:69`) points at a rack the player cannot see | Static props beside the errand bell, reusing the hook-rack and bowl part lists in `EasterEggs.luau` | NarrativeWorld's owner to agree; the expansion loop has the builders |
| G2 | Stage 4: the seventh bell hangs silent on the Terrace | One more ClearedGround row on the Warden's flag: a still bell with no prompt at the Terrace (-3000, 140, -2000) | Expansion loop |
| G3 | Stage 6: the Abbot's line | A bark at his phase change; needs a clip | The Abbot's presentation owner (orchestrator) |
| G4 | Stage 7: the post roster, seven names, six legible | The deserters' blank notice board (C19) | Expansion loop (slate); landmark loop (chain run) |
| G5 | The Ashen Stair ration tally and one set of boots with no owner (`story-grimdark.md:81-82`) | Two prop rows beside the toll book in `StairDeserterPost.luau` | Expansion loop |
| G6 | Six lit censers and one cold stand at the Hearth (ST-2.1) | Reuse the censer egg's parts as lobby dressing in `SanctuaryBonfire.luau` | Needs an owner; lobby look check |
| G7 | Witness acts: stand the turned bowl upright, lay the cut cord back; they pay nothing (`story-grimdark.md:94-97`) | Two finds on G1's bowl and cord once they exist. Lin's extra Release line touches the ending: creator's call | Expansion loop (props); creator (Lin) |
| G8 | The Wardens have no voice | A notice line or a named wanderer (EX-21, EX-26) | Expansion loop |
| G9 | The Compact's want is unsaid | One line on a paper that exists: a buyer's entry on the cargo list or the dig ledger | Expansion loop |
| G10 | The Chapter's belief: destroy, not rest; remembrances buried unforged (ST-2.4) | A Gravedigger line after the ledger. Burying remembrances would change the inventory: creator only | Expansion loop (line); creator (inventory) |
| G11 | After the first sovereign falls, a Compact camp, a Chapter gravedigger and a Warden pilgrim on the Bellwood roads (`story-grimdark.md:89-92`) | Client-only rows on the sovereign flags, as HearthScene and ClearedGround do | Expansion loop |
| G12 | One lore line per guard, written but never shown (`GuardRoster.luau:88-124`) | The second line of the guard's defeat banner. Two lines need rewording first (section 2, after the table) | UI rebuild (banner); expansion loop (lines) |
| G13 | Tablet authors: a kitchen servant, a lay brother, the ferryman's tally, a bell-founder, a guard, the Hermit (`story-grimdark.md:85-87`) | A byline under each tablet in the Codex | UI rebuild |
| G14 | The first keepers have no trace | Underhall carvings | Titan session |

Proposals from the open-world reference for the wider world (draft 1 in commit 211ba02, `outputs/research/open-world-reference/HERO_OF_THE_GRAND_SOUL.md`), with their owners still to agree:
- The six chains on the compass after the Abbot's fight, under the names in force. A rested sovereign's chain falls silent and stays as the way back. It keeps 1.2: nothing hints that the Emissary is the seventh before the Abbot's line. The chains stay a compass mark at a bearing: no line on the map, nothing that blocks a path (R6). Changed 14 Dec 2026 on the creator's word: one faint silver-white thread, never red, now runs from the player along the road to the next sovereign (FateThread). Before that, the wayfinding study's red threads had set "no strand in the world".
- A bell that tolls from the bearing of the route guide's next step when the player is idle or taps the compass; no text. It stays a sound from a bearing: no rest point, no healing, nothing on the map (R2; the study's bell checkpoints set that limit).
- Signposts that name the landmark visible down each road, Travel entries that say what each altar overlooks, and direction words that match the compass, kept true by a bearing test. C13 is the case that test would have caught. The test is in (`tools/test_direction_words.luau`, 8 Dec). It checks the court lines; the Sanctuary's northern gate, Gao's forge and the east balcony; the Amberfall shrine board; and the Hermit's crew rumour at every site. It also scans the eleven modules that hold the cards, route labels, clue boards and the lines of Lin, Gao, the Hermit, the Qasr Melh townsfolk and the birds, and fails on any compass word without a leg. None of those spoken lines uses a compass word today. On the tree before ab7a954 the scan caught C21's sack prompts.
- One chain mark for Voss and the Bulwark, who share one chain, falling silent with them. (On hold since 24 December 2026: the creator wants no chain seen between the brothers; ask before anything like this is built.)

## 5. The first slice: the Broken Processional Court

### 5.1 Why this slice
- **Least overlap when chosen.** The Twins' fight belongs to the Wu and Twins session, idle since 5 December. Their court came from expansion cards M4-01 to M4-05, all built. No other session had uncommitted edits in the slice's files. Since this session claimed the court, the boss audit ranks Hester's observatory as the least touched; the slice stays with the Twins because its claims are out and its aftermath is built and passes its test offline.
- **The other sovereigns overlap more.** The Abbot's lake is shared with the orchestrator's animation recovery, the opening voice work and the protected barrier. Skarn's court is being scaled up. Cairn's Underhall is behind a flag. Drust has no live court.
- **It is the next place a new player is sent.** After the Abbot, the objective card offers a court in the player's region first, then by region order (`Objectives.luau:357`), and the Twins' court is the Bellwood's only live court.
- **Its canon is confirmed but unjoined.** One chain for two; their grief became one; "paid with being two"; the carving at the gate; the survivor's oath. Nothing ties the carving to the fight, and nothing at the court changes afterwards.

### 5.2 The beats

| Beat | Carrier | What the player meets | Files |
|---|---|---|---|
| Approach | Route | The card points the right way: "go east, then south along the court's west wall to its gate" (C13) | `src/shared/Objectives.luau:249` |
| Approach | Route | The sealed gate names the office: "Scratched under the bar: not until the Abbot has fallen." (C3) | `src/shared/Overworld.luau:404`, `tools/test_twins_court.luau:577` |
| Approach | Route, Find (shipped) | Clue standards, empty guard plinths, the oath carving | none |
| Fight | Fight | When the survivor takes the Oath of the Fallen, the banner's second line is the carving's own words: "What the first lays down, the second takes up." | `src/shared/NarrativeCatalog.luau:55` (the carving gains `Oath` and `After`), `src/server/Services/BossDuo.luau:69` (the cue carries `line`; waits on approval), `src/client/Controllers/InterfaceController.luau:1291` (the banner shows it) |
| After | After | For a player who has felled the pair: the carving gains one line, "Both have laid it down." (EX-29), and the court's four braziers, two on the gate piers and two by the far stair, stand cold with a thin smoke. Players who have not felled them see the court as before | new `src/shared/CourtAftermath.luau`, new `src/client/Controllers/CourtAftermath.client.luau`, new `tools/test_court_aftermath.luau`, two entries in `default.project.json` |
| After | Find (shipped) | Forge line "paid with being two"; the Codex pair | none |

Why these lines: the carving promises the oath passes from one to the other; the fight shows it pass; the second reading closes it. The cold braziers say the court is no longer kept. Nothing explains why the seventh vow failed or what resting does to the Abyss.

The After scene reads only the felled list WorldService already mirrors to the player (`src/server/Services/WorldService.luau:283`). It adds no server state, no persistence and no remote, builds nothing solid, and changes only the local player's view. It re-applies when streamed parts arrive and reverts if the pair leaves the list. Its table has one row per court, so the other court owners can add theirs.

### 5.3 File claims

| File | Change | Owner | Status, 8 Dec 02:45 |
|---|---|---|---|
| `src/shared/Objectives.luau:249` | "north" to "south" | Expansion loop (M4-05) | Agreed; done |
| `src/shared/Overworld.luau:404` | One string, committed from a patched HEAD copy that leaves the landmark loop's pending pad edit alone | Expansion loop (M4-01) | Agreed; done |
| `tools/test_twins_court.luau:577` | Expect "the Abbot" instead of "Shen" | Expansion loop | Agreed; done |
| `src/shared/NarrativeCatalog.luau:11, 55` | Two optional fields on the `Carving` type and on the TwinOath row | Expansion loop (M4-05) | Agreed; done. The Hermit greetings and the crew rumour are untouched |
| `src/server/Services/BossDuo.luau:69` | One cue field, `line`, found through the carving's `Court` | Wu and Twins session, idle | Approved by the orchestrator (01:05); done in aff44de |
| `src/client/Controllers/InterfaceController.luau:1291` | The phase and enrage banner's second line from `data.line` | UI rebuild | Agreed; done. Cues without `line` look as before |
| `src/client/Controllers/CodexView.luau:14` | "MEMORIES OF THE SPLINTERING" (C1) | UI rebuild, which asked this session to make it | Done |
| `default.project.json` | Two entries beside ClearedGround, committed from a patched HEAD copy | Shared file | Done; others' uncommitted entries stay out of the commit |
| Three new files | The After scene and its test | Nobody (new) | Committed; the test passes 84 of 84 |
| `tools/test_direction_words.luau` | New: R9's bearing test. Every court line's compass words against its legs, then every other direction line in the text modules (the Sanctuary cards, the shrine board, the crew rumours) | This session (R9 gives it the spoken directions) | Passes 61 of 61. The old Twins wording, a flipped forge line, an unregistered line and rumours that call +Z north each fail it |

Every row marked done or committed landed in 8b66385 (8 Dec 02:04), except the spoken-line half of the bearing test, which follows it.

### 5.4 Verification
- Static: the new test and the updated Twins tests; `ASURA_BUILD_OUTPUT=work/verify.rbxlx bash tools/verify_all.sh`. Done 8 Dec for 8b66385: court_aftermath 84/0, direction_words 23/0, twins_court 163/0, and every verify_all stage passes on HEAD plus the slice. In the shared tree three suites fail on other chats' uncommitted edits (biome_dressing, overworld_blockout, vesperhold_massing); each passes on a clean copy with the slice. Studio is queued as item 14 in `work/STUDIO_QUEUE.md`, ready since 02:04.
- Studio, one client: a player who has felled the Abbot follows the card from the Bamboo Shrine to the gate and checks each direction word against the compass; detours to the Hermit's hut and back; reads the carving; fights; sees the oath line at the enrage; leaves through the gate and sees the second reading and the cold braziers, and checks that the arena's own corner lights (`src/server/Services/ArenaLighting.luau:40-41`) do not keep the court looking lit (if they do, the After scene dims them too); reads where the card sends them next. Time the walk back from the shrine altar: the open-world reference estimates about 53 seconds at walking speed, inside a 90-second bar, so no new altar is planned unless the Play walk says otherwise.
  - Done 8 Dec, 08:35 to 08:56, Development synced from 3e632a15 (digest 395 / 5,837,092 / 980557631; `outputs/research/canon-slice/studio/item14_single_client.json`). The card, the drums, the kneel cue and the court before and after all hold. The walk from the Bamboo Shrine spawn to the court door takes 51.1 s at run speed (WalkSpeed 22.4, 1,111 studs, two runs), under the 60 s ruling, so Altar_TwinsForecourt is not added. The enrage cue carries the oath line to the banner's subline. The court has no corner brazier lights; its 16 fill lanterns stay on after the pair falls, and the gate stays shut then, so the court is seen only from outside its walls. The far stair cannot be reached: the fight's AshPerimeter stops a player 23 studs short. The far-stair braziers show over the eastbound leg's last 40 % (240 studs and closer); the pier braziers are hidden from every standard by the court wall. Not checked: the Hermit's dialogue (its prompt did not open through the Studio input tools).
- Studio, two players: one has felled the pair and one has not. Only the first sees the After scene. In a shared fight, both see the oath line.
  - Done 8 Dec, 08:58 to 09:13, functional only (paging-bound: 129 MB free at the low point; `outputs/research/canon-slice/studio/item14_two_player.json`). Only the player who has felled the pair sees the second reading, the cold braziers and the smoke; the other's court is unchanged, and the felled player's card moves on to Hester. The level-bands card holds: Power 6 with the Bellwood kindled names the Abbot, Power 5 reads on. The fight was seeded, so the shared-fight oath line is the single-client result. Not shown: the sealed gate's refusal (the test client's prompt press did not register). Saved as Development v465.
- Results are reported separately: static review, local regression, Studio single client, Studio multiplayer.

### 5.5 Research inputs
- Open-world reference (answered, commit 211ba02, section 9): leaving the road should read as a choice; the card's direction word was wrong (C13, now in the slice; its direction-word audit of 8 Dec found no other wrong word, and the porter's tally labels, C21); the runback needs no altar (to confirm in Play); the route guide's next step should be the wall-leg corner near (-2070, -3270), not a straight line to the gate (`src/shared/RouteGuide.luau`, no active owner); one chain mark for the pair (section 4 proposal).
- Boss storytelling (checkpoint 1, commit 7d95cc2): the techniques are in; its pass over our bosses (parts 4 and 5) may change the oath line's wording and whether the braziers or the plinths carry the change. Its answers, 8 Dec: the oath stays word for word and the second reading stays. Follow-up, no owner yet, on hold (the creator, 24 December 2026: no chain between the brothers; ask first): a broken chain on each plinth, about ten links, unlit and without collision. Names on the court stay illegible, and nothing names the Bulwark. Its other proposals go to their owners.
- Phantom Blade Zero wayfinding (checkpoints 1 and 2, commits aabfa49 and aab18e8; `outputs/research/wayfinding-pbz/ROUTE_STUDY.md` sections 1 to 6, with the Asura's Path route in section 7 to come): it agrees with the open-world reference (a far goal and a near direction, players lost with the tools in hand, a rest point at the boss door, bells as landmarks and sound, never checkpoints) and sets two originality limits, carried into section 4: the toll stays a sound, and the chains stay a compass mark. Its section 7.2 on our route, 8 Dec: the far-stair braziers can read as a decoy (one option: leave them unlit until the pair falls), and the pier braziers cannot be seen from the standards (a smoke column or a bronze bar would carry them). Three Studio checks join item 14: can the far-stair braziers be seen from the eastbound leg, can the pier braziers be seen from the standards, and can a player reach the far stair.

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
| Combat Systems (attack, parry, dodge, contact and timing rules) | local_8036ed34-e289-40e5-84db-28cec0a334cf |
| Research: boss storytelling | local_e963c545-7cce-41e0-bcb1-1cbf681dc352 |
| Research: Phantom Blade Zero wayfinding | local_da4d4032-a841-448b-86d4-f0cc5d31f7c5 |
| Research: open-world reference | local_cddc1736-7909-4c43-b8be-1b1497ab4859 |

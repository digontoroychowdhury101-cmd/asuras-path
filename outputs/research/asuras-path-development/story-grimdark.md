# Card R2, second pass: grimdark direction

`story.md` stays the approved baseline. This file changes tone and goes deeper on structure. Repo facts cite `path:line`; "proposal" and "inference" mark my own design. Antislop applies: `.agents/skills/antislop/antislop/SKILL.md`, `.agents/skills/antislop/antislop-copywriting/SKILL.md`.

Unchanged by this file: every persistent id (`GrandmasterShen`, `VenerableBaize`, `SlumberingTitan`, `SovereignWu`, `TwinSentinels`, `AzureWyrm` at `src/shared/NarrativeCatalog.luau:48`; NPC ids `Gao`, `Lin`, `Hermit` at `:12, 19, 25`; region, POI, altar ids in `src/shared/Overworld.luau:49-56, 87-96, 322-342`), the story flags `BellQuest`, `BellQuestOre`, `BellQuestDone`, the group `Fo01`, the beats, the reward and the ending code (`src/shared/EndingRules.luau:49-64`).

## 1. Slice lines v2 (same ids Q1-Q15, same speakers)

Each line is two short sentences or fewer. Voice them flat and low. Nobody shouts.

| ID | Speaker | v2 line | v1 line (`story.md` 4.6) |
|---|---|---|---|
| Q1 | Lin, offer | Gao's forge is out of ore. A monk on the Bell Terrace road guards a bell with its tongue cut out. | Gao's forge has no ore. A monk on the Bell Terrace road sits beside a bell with no tongue. |
| Q2 | Lin, "Who hung the bell?" | I do not know. I count six and stop there. | I do not know. I keep incense for six. |
| Q3 | Lin, accept | Take what is under the bell. Bring it to Gao. | Take what lies under the bell. Bring it to Gao. |
| Q4 | Lin, reminder | The monk is past the glade, where the road bends. Gao has nothing to hammer until you return. | The monk is on the road past the glade. Gao is waiting for the ore. |
| Q5 | Monk, on sighting you | Leave it hanging. It has cost enough. | Leave the bell be. |
| Q6 | Monk, on defeat | Let it hang. | Let it hang. |
| Q7 | Prompt narration | Under the bell is dark iron, still warm. Someone paid for it. | Under the bell lies dark iron. It is warm. |
| Q8 | Gao, first talk after the lift | Put it in my hand. I know that weight. | Put it in my hand. I know that weight by sound. |
| Q9 | Gao, after | It rings. This was a bell, and a man gave himself to it. | It rings. This was a bell once. |
| Q10 | Gao, forge hook | Bring me more. I will make your blade worth what it cost. | Bring me more like it, and I will reinforce your blade. |
| Q11 | Lin, after Gao | Gao says the iron rang. Spend what it earned and ask no questions. | Gao says the iron rang. Rest, then spend what it earned. |
| Q12 | Hermit, stage 3 | Seven were poured. Six still hang. | Seven were poured. Six hang where they were meant to. |
| Q13 | Hermit, stage 3 follow-up | The seventh is on the Terrace. Nobody wants to explain it. | The seventh hangs on the Terrace. Nobody asks why. |
| Q14 | Lin, stage 5 | I told you six disciples. The table says otherwise. | I said six disciples. Count the table again. |
| Q15 | Shen, stage 6 | Seventh. You crawled back. | Seventh. You came back. |

Checks: Q2 and Q14 still point at the canon of seven bowls and no incense for the seventh (`NarrativeCatalog.luau:36, 43`). Q9 hints the ore came from a person, which fits the revealed stage 2. Q8 keeps Gao blind: he judges by weight, not sight (`:13`). Q5, Q6 and Q15 keep the monk and Shen as speakers of the existing quest and boss framing (`story.md` 4.6).

## 2. Display-name proposals (ids unchanged; for the creator)

| Current | Proposed | Reason |
|---|---|---|
| Grandmaster Shen (`WorldDefinitions` boss name; id `GrandmasterShen`) | "Shen, Master of the Seventh Table" | Keeps the name, drops the martial-title register, ties him to the bowls (`NarrativeCatalog.luau:36`) |
| Venerable Baize, "Beast of the Frosted Ridge" (`src/shared/BossRoster.luau:52`) | "Baize, the Frostbound" | "Venerable" is a monastic honorific. The frost already carries the place |
| Sovereign Wu, "The Starless Oracle" (`BossRoster.luau:54`) | "Wu, the Starless Oracle" (drop "Sovereign") | Sovereign is the faction word; the sovereigns are listed together |
| General Zhao, "The Twin Sentinels: Zhao & the Iron Bull" (`BossRoster.luau:55`) | "The Twin Sentinels: Zhao and the Iron Bull" (title only) | Title already works. Optionally "the Iron Pair" in UI space |
| The Slumbering Titan, Azure Wyrm (`BossRoster.luau:53, 56`) | No change | Already generic fantasy |
| Jade Cataclysm (`NarrativeCatalog.luau:13`) | "the Breaking" | Material word out, event word in. Jade stays on the tablets and Gao says it once |
| Lady Lin, "Shrine Maiden" (`NarrativeCatalog.luau:19`) | "Lin, Keeper of the Censers" | "Shrine maiden" is a specific cultural role. The censers are already hers (`:43`) |
| Wandering Hermit (`:25`) | No change | Neutral, already generic |
| Corrupt Wandering Monk (`WorldDefinitions.luau:358-360`) | "Oath-Bound Monk" | Corrupt is a moral label. The mechanism (section 3.5) is that the oath outlived its reason |
| Cursed Swordsman (`WorldDefinitions.luau:380-382`) | "Post-Holder" | Same: duty without a cause |
| Asura Emissary (`NarrativeCatalog.luau:10`) | Keep "Emissary", drop "Asura" in prose; the game title stays | The title is the product. Prose can say Emissary |

I did not touch regions or POI names: Amberfall, Saltreach, Frostmere, Vesperhold and the Ashen Stair already read as multiple cultures (Gothic Vesperhold: `outputs/claude-open-world-2026-11-14/workers/vesperhold-precincts-plan.md:3`; Saltreach bazaar town: `PROJECT_STATE.md` win-121).

Cultural mix (proposal): Bellwood stays the order's home, with the wuxia register on the temple only. Saltreach reads as caravan and cistern country, Frostmere as chapel and ossuary, Amberfall as cliff monastery and rope bridge, the Ashen Stair as a quartermaster's road. No faction below needs a Chinese fantasy element to work.

## 3. The ten mechanisms

Malazan patterns are summarised from my general knowledge of the series and from commentary read last pass (https://malazan-wiki.pages.dev/pages/themes/archeology.html, https://fantasy-faction.com/2011/an-overview-of-malazan, search snippets, 1 Dec 2026). The patterns below are mine, in my words. I borrow no names, races, gods, places, factions, plot events or named systems.

### 3.1 Deep time and stacked histories
- **Pattern:** the past is many layers, not one. Ruins sit on older ruins. The reader meets the top layer first, and each deeper layer changes what the upper one meant.
- **Adaptation:** every region gets a different layer, and none is explained by a tablet. Bellwood: the colossal temple stands on footings cut for something bigger (the footings exist: `PROJECT_STATE.md` win-112; proposal: one lower course in a different, older cut). Saltreach: the Buried Salt Palace, Colossal Sword, Canyon Tomb and the Stone Hand are four different ages of stone (`PROJECT_STATE.md` win-116, win-122, win-124, win-126; the ages are proposal). Vesperhold's graves are built over older graves (precincts plan).
- **How it surfaces:** by what the player stands on, not by text. Props with wear that contradicts the surrounding style. The nine tablets say what the order told itself, not what lies below.

### 3.2 Ascendancy: how mortals become powers, and the cost
- **Pattern:** a mortal climbs by taking something that does not belong to them, and the climb takes something back. Power is never free and the payment is personal.
- **Adaptation:** a sovereign is a mortal who took a seat at the table. Each paid in one specific human thing: Baize his voice, Wu her sight of stars, Titan his waking, the Twins their separateness, the Wyrm his shape (proposal, matching boss silhouettes in `BossRoster.luau:52-56` and `Hermit` weaknesses at `NarrativeCatalog.luau:29`). Shen paid with the others' vows.
- **The player pays too.** Lin's Ascension spends "stolen Qi" (`NarrativeCatalog.luau:20`). Reframe: every attribute point is paid for with Essence taken from the dead. Essence the player carries falls where they die (`src/shared/TutorialRules.luau:40`). No numbers change.

### 3.3 Powers using mortals as pieces
- **Pattern:** larger beings play long games with mortals as stakes and tools. The mortals mostly cannot see the board.
- **Adaptation:** two powers want the seventh seat filled and neither lies. The Abyss presses at the pillars (`NarrativeCatalog:35`). The ferryman counts chains and keeps a ledger of debts (`:38`). The Emissary is the piece both move (inference). The factions are the same: each thinks it plays, and each is a piece too.
- **How it surfaces:** the Hermit and the ferryman's lines never match what either benefits from. The player learns the board only at stage 6 (section 5).

### 3.4 Magic as paths or places with a price
- **Pattern:** power is reached by entering a place or a road, not by learning a spell. Each has its own cost, and the road reshapes whoever walks it.
- **Adaptation:** a remembrance is a place the player has stood. Gao's rule, "One soul, one choice" (`NarrativeCatalog.luau:17`), means each sovereign's weapon or sorcery is a road the player takes and cannot take twice. The Abbot's Sutra of Mending (`PROJECT_STATE.md` win-110) is the Abbot's road. Casting it is described in text as drawing on his vow, never as a generic buff (UI text proposal).
- **Price (text only):** the Arsenal descriptions state what each remembrance took from its owner. Gameplay numbers stay with the economy worker.

### 3.5 Ancient vows and undying armies
- **Pattern:** soldiers who keep a vow after the cause is gone. They do not know it is over, or they know and cannot stop.
- **Adaptation:** the Oath-Bound Monks and Post-Holders hold the road. They keep patrol radii and leashes (`WorldDefinitions.luau:358-400`) because the vow is the leash. Enemy behaviour (inference, needs animation): at Fo01, the monk bows to the rack before it attacks and returns to kneel after a leash reset.
- **Reveal:** after Q9, Gao's line makes the player see that every foe's drop is melted vow. Killing them is paying the war's bill, not winning it.

### 3.6 The soldier's-eye view
- **Pattern:** history seen from the ranks: rations, boots, marching order, the quartermaster who survived. Grand events appear as the thing that happened to a company.
- **Adaptation:** guard posts and shelters carry mundane records. The Ashen Stair guard post and pilgrim shelter (`PROJECT_STATE.md` win-129) get a roster slate, a ration tally and one set of boots with no owner. The Founders' Ledger is already the model: the order recorded bells, not wars (`NarrativeCatalog.luau:40`).
- **Rule:** no hero speaks in these. They are lists and objects.

### 3.7 Unreliable historians
- **Pattern:** every account has a motive. The accounts contradict, and the reader must weigh who wrote what and why.
- **Adaptation:** each tablet gets a named hand (proposal, shown as a line under the title): Pillars by the order, Feast by a kitchen servant, Bell by a lay brother, Emissary by the ferryman's tally, Founder by a bell-founder, Wraith by an anonymous survivor, Pagoda by a guard, Dawn by the Hermit (`NarrativeCatalog.luau:35-43`). Lin's six disciples (`:23`) is the order's tale. Gao is blind and judges by sound (`:13`). The Hermit sells information at fixed prices (`:28`). None of them is lying; all of them are selling something.

### 3.8 Convergence: power draws power
- **Pattern:** significant people and forces are pulled toward the same places. Where something large happens, others of its kind arrive.
- **Adaptation:** taking the Abbot's relic wakes Shen and the lake storms and stills (`PROJECT_STATE.md` win-106). Proposal: after Shen falls, the faction agents (3.x below) appear on the Bellwood roads. The five reserved arenas (`Overworld.luau:278-284`) are the later convergence points: each sovereign sits where one faction's interest peaks.
- **Surface:** a Compact caravan camp, a Chapter gravedigger, a Warden pilgrim appear after the first sovereign falls. They are props and NPC lines, not new enemies (proposal).

### 3.9 Compassion and witness as the moral centre
- **Pattern:** the cruelty is huge and the story keeps returning to someone who sees it and does not look away. The act that matters is small.
- **Adaptation:** the Remain ending already carries this: "carry their names where the living have forgotten" (`NarrativeCatalog.luau:52`). Add optional witness acts at the quest site, with no reward and one flag each (proposal; story flags are set-only, `ProfileStore.luau:271-279`): stand the turned bowl upright, lay the cut cord back on the rack. Lin's Release text may open one line longer if both acts are done.
- **Rule:** witness never pays Essence or ore.

### 3.10 Consequence that outlives its cause
- **Pattern:** the war ends, the cause is dead, and the machinery of that war keeps killing.
- **Adaptation:** bells silenced for the dead still ring in the Warden's hands. Ore still seeps from chained souls. The Compact's trade (below) was built on the Breaking. Gao's blindness is a living consequence (`NarrativeCatalog.luau:13`). After Cross, the Compact still sells ore and the monks still hold their posts, because crossing grants nothing (`EndingRules.luau:3-8`; `NarrativeCatalog.luau:54`).

## 4. Factions reworked through the mechanisms

Same four factions and same costs as `story.md` section 2, with the framing made grimdark. No faction needs Chinese fantasy elements. All proposals.

| Faction | Mechanism it embodies | What it wants and trades | Cost to the player | What the world shows |
|---|---|---|---|---|
| The Hearth (Lin, Gao; Sanctuary) | 3.9 witness, 3.10 consequence | Wants the six at rest, the crossing. Trades Ascension and forging (`NarrativeCatalog.luau:13-24`) | Will not name the seventh. Lin keeps no incense for it (`:43`) | Six censers lit, one cold stand |
| The Bell Wardens (Bellwood, Cliff Monastery in Amberfall) | 3.5 vows, 3.10 | Wants the bells kept ringing. They are right: empty pillars open the Abyss | A token makes monks idle; no ore or Essence from them while held | Bells keep ringing. Kill the Warden and its bell falls silent (`WorldDefinitions.luau:441`) |
| The Salt Compact (Saltreach, Qasr Melh; reserved Titan arena) | 3.3 pieces, 3.10 | Wants the sovereigns chained so ore keeps seeping. Sells ore and buys remembrances | Gao forges Compact ore only on a second ask | Lanterns stay lit; residents fall below the cap if the player sides elsewhere (`TownsfolkData.luau:34`) |
| The Ossuary Chapter (Frostmere, Vesperhold; reserved Baize arena) | 3.2 cost, 3.1 deep time | Wants the dead buried, not rested. Distrusts the ferryman | Asks the player to bury a remembrance unforged (`NarrativeCatalog.luau:17`) | Ossuary fills; charnel house door opens |
| The Hermit (neutral) | 3.7 historian | Sells everything at fixed prices (`:28`) | None | None |

Incentive tension (ASOIAF-style, see `story.md` Sources): each faction's interest is served by a different treatment of the same six souls, so no alliance is stable.

## 5. Reveal sequence reworked

Same eight stages as `story.md` section 3. Each is now tagged with the mechanism it uses. The tablets can be read in any order, so no stage depends on one.

| # | Where and action | Revealed | Mechanism | Recontextualises |
|---|---|---|---|---|
| 1 | `Fo01` (-2540, 83.8, -1606): see the rack with seven hooks, six cords; ask Lin (Q2) | Seven bells, six hang | 3.6 soldier's view, 3.7 | Tablet "seven" (`NarrativeCatalog.luau:36, 40`) becomes a place |
| 2 | Gao's forge (Q9) | The ore was a bell, and a man was in it | 3.2 cost, 3.10 | Every foe's ore (`WorldService.luau:349-350`) |
| 3 | HermitHut, `EmptyHook` choice (Q12, Q13) | The seventh bell is on Bell Terrace | 3.7 | Founder tablet (`:40`) |
| 4 | BellGraves: fell the Hollow-Bell Warden | Its toll was the flat note. The banner "THE HOLLOW BELL FALLS SILENT" (`WorldDefinitions.luau:441`) | 3.5, 3.10 | The seventh bell was never silent |
| 5 | Lin after Feast and Founder read (`DialogueActions.luau:12-18`) (Q14) | The table had seven; Shen was one of six | 3.7 | Lin's "six disciples" (`:23`) |
| 6 | Bellwood lake: take the relic, face Shen (Q15) | The Emissary sat at the table | 3.3 pieces, 3.2 | Whole canon: the Emissary is the seventh |
| 7 | Ashen Stair chain run, guard post (`PROJECT_STATE.md` win-129) | The chained rocks are pillar shards; the post roster lists seven names, six legible | 3.1 deep time, 3.6 | The pillars were broken on purpose |
| 8 | Lin's Release, Dawn tablet | Remain takes the seventh seat; Cross leaves it empty | 3.9 witness, 3.10 | The ending choice is about the Abyss and the names |

Stages 1-6 work in today's build, because only Shen is live (`Overworld.luau:278-284, 1587-1608`; `Objectives.luau:103-105`). Stages 7-8 add props and text only.

## 6. Guardrail check

- No named character, race, god, place, faction, plot event or named system from the series appears, even renamed. Every pattern above was rebuilt around this game's bells, bowls, pillars, ore and sovereigns.
- The vows-and-armies mechanism (3.5) uses the game's existing monks and post-holders as soldiers still holding an oath. It does not reuse any specific undying army.
- The cost-of-power mechanism (3.2) lists a human thing each sovereign gave up. That is a general device. The specific losses are mine and tied to existing boss silhouettes.
- No quotation from any work.
- Open items for the creator: the display-name table (section 2), the optional witness acts (3.9), and the post-Shen faction camps (3.8). The monk bow and kneel (3.5) needs an animation check by the lead.

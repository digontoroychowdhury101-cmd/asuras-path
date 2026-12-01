# Card R2: Story and lore for Asura's Path

Written 1 Dec 2026. Read-only research: nothing in `src/`, `assets/` or `tools/` was changed.
Citation style: `path:line` is a repo fact, a URL is web reading, "proposal" and "inference" mark my own design or reasoning. All text follows the vendored antislop rules (plain, specific, no stock phrases): `.agents/skills/antislop/antislop/SKILL.md`, `.agents/skills/antislop/antislop-copywriting/SKILL.md`.

## 0. What the repo already says

| Canon fact | Source |
|---|---|
| Shen "devoured his disciples and shattered the celestial pillars". The player is an Asura Emissary, barred from the afterlife until six Fallen Sovereigns rest | `src/shared/NarrativeCatalog.luau:10` |
| Sovereign list: Shen, Baize, Slumbering Titan, Wu, Twin Sentinels (one entry), Azure Wyrm | `NarrativeCatalog.luau:48`, `src/shared/EndingRules.luau:14` |
| Gao is blind from the "Jade Cataclysm"; he forges, and a sovereign's remembrance gives one weapon or sorcery: "One soul, one choice" | `NarrativeCatalog.luau:13-17` |
| Lin: "Six disciples became sovereigns, their souls chained to the broken pillars" | `NarrativeCatalog.luau:23` |
| Hermit: sells talismans and gems at fixed prices, whispers boss weaknesses | `NarrativeCatalog.luau:26-29, 45-47` |
| Nine tablets (Pillars, Feast, Bell, Emissary, Bamboo, Founder, Wraith, Pagoda, Dawn) | `NarrativeCatalog.luau:35-43` |
| Seven bowls were set; the master's shadow cast six faces | `NarrativeCatalog.luau:36` |
| Seven bells poured; six went to temples; the seventh rang flat and hangs "on the terrace" | `NarrativeCatalog.luau:40` |
| Six chains around the Emissary's heart; the ferryman will come back for it | `NarrativeCatalog.luau:38` |
| "Gao forged no chain for the seventh soul. Lin kept no incense for its passing." "Some endings must be chosen by the dead." | `NarrativeCatalog.luau:43` |
| Endings: six rested, then Lin offers Cross or Remain. Crossing grants nothing, flags only gain entries | `EndingRules.luau:3-8, 49-64`, `NarrativeCatalog.luau:52-54` |
| Only Shen is live. The other five sit on reserved arena sites: Baize in Frostmere, Titan in Saltreach, Wu in Amberfall, Twin Sentinels in Bellwood, Wyrm on the Ashen Stair | `src/shared/Overworld.luau:278-284, 1587-1608`, `src/shared/Objectives.luau:103-105` |
| Shen sleeps until the Abbot's relic (prayer beads, Sutra of Mending) is taken in the Bellwood temple's upper hall; the lake then stills | `Objectives.luau:59-61, 277-283`, `PROJECT_STATE.md` win-106, win-110 |
| The Hollow-Bell Warden (bell-crowned miniboss at BellGraves) pays 400 Essence and a gourd charge, banner "THE HOLLOW BELL FALLS SILENT" | `src/shared/WorldDefinitions.luau:408-441`, `Overworld.luau:134, 114` (POI `BellGraves`, line 296) |

Two tensions in canon. I do not resolve them by editing; section 1 turns them into mystery.

1. **Six or seven.** Shen counts as one of the six sovereigns (`EndingRules.luau:14`) yet Lin says six disciples became sovereigns (`NarrativeCatalog.luau:23`) and the table had seven bowls (`:36`).
2. **Seventh soul.** No sovereign matches the seventh bell, the seventh bowl or the seventh soul with no chain (`:40, :36, :43`).

Tablets can be read in any order. Overworld places the F4 tablets (Bamboo, Founder, Wraith) on the road before the F5 tablets (Pillars, Feast, Bell, Emissary), and `Objectives.luau:114-116` still points the first read at Pillars (`Overworld.luau:121-129`). So no reveal below depends on a tablet order. Each reveal is keyed to a play action and written to work if the player already knows later facts (inference).

## 1. Premise: "The Seventh Seat" (proposal, extends canon)

Before Shen, the jade mountain's pillars were kept by monks who made vows and rang bells to renew them. Those monks were the Fallen Abbot's line. When their vows wore thin, Shen's order took over. It poured seven bells, one per pillar-vow, and sat seven at one table: Shen and six others.

Shen's "salvation" was to carry the vows himself. He swallowed five disciples to hold their vows, and wore his own face as the sixth. The Cataclysm broke the pillars. The five became sovereigns chained to the fragments. Shen became the sixth chain. That is why the six sovereigns include the master, and Lin's "six disciples" is the story the order told, not the count.

The seventh seat held the one disciple Shen did not swallow. Its bell rang flat and was hung where nobody would ask. Its soul was never chained. It died, wandered, and was made into the Emissary: a borrowed body with six chains around its heart (the ferryman's count, `NarrativeCatalog.luau:38`). Resting the six sovereigns empties the pillars. Cross leaves the seat empty. Remain takes the seat.

What is invented: the Abbot's earlier line, Shen swallowing five and wearing his own face as the sixth, and the Emissary as the seventh disciple. Everything else restates the tablets. The existing ending code needs no change: Cross and Remain keep their meaning and their rewards (`EndingRules.luau:49-64`).

History layers (structure taken from Malazan's method of burying one stratum of history under another, where later events recast earlier finds, see Sources):
1. Abbot's keepers: bells rung to renew vows (the Corrupt Wandering Monks are their remnant, inference).
2. Shen's order: seven bells, seven bowls.
3. The Feast and the Cataclysm.
4. The Emissary's borrowed body and the bloodstain wraith (`NarrativeCatalog.luau:41`; the wraith is the existing bloodstain mechanic, inference).
5. The present road.

## 2. Faction conflicts

Structure from ASOIAF-style analysis: each party has an incentive that makes continued conflict the rational choice, and each answers the same question differently (see Sources). The question here is what to do with the six chained souls. All faction names, wants and costs are proposals. Costs are story flags, NPC line changes, prop states and access, not power or prices. Numbers belong to the economy worker. No choice touches the ending code, which grants nothing.

### 2.1 The Hearth: Lady Lin and Master Smith Gao (Sanctuary, every kindled altar)
- **Wants:** all six chains silent, then the crossing (`NarrativeCatalog.luau:23, 52`).
- **Trades:** Ascension, reinforcement, armour, remembrance forging (`:13-24`). Lin can be summoned from any kindled altar (`DialogueService.luau:41-52, 111-120`).
- **Costs the player:** the Hearth will not name the seventh. Lin keeps no incense for it (`:43`).
- **World shows:** six censers lit beside the bonfire, one stand cold and unlit. It stays cold in every outcome.

### 2.2 The Bell Wardens (Bellwood, with a sister house in Amberfall's Cliff Monastery)
- **Wants:** the bells kept ringing and the six kept chained. They believe empty pillars open the Abyss (proposal, and in section 1 they are right).
- **Trades:** passage. A warden token keeps Bellwood monks and the Hollow-Bell Warden from attacking on the Bell Terrace road (proposal, needs an AI gate; inference, I did not read AIService).
- **Costs the player:** no Essence or Spirit Iron Ore from those foes while the token is carried. Gao says: "You walked past the bell-keepers. Iron remembers that."
- **World shows:** Bellwood bells keep ringing. Kill the Warden and its bell falls silent (`WorldDefinitions.luau:441`), and the Terrace goes quiet.
- Evidence the monks are keepers: `Corrupt Wandering Monk` is the commonest Bellwood foe, mix 0.55 (`Overworld.luau:172`).

### 2.3 The Salt Compact (Saltreach, Qasr Melh bazaar; reserved Titan arena at (-9300, 130, -2000))
- **Wants:** the sovereigns chained, because chained souls leak Spirit Iron Ore. The Compact sells it and buys remembrances (proposal).
- **Trades:** ore at a discount, access to bazaar goods, and word of the Founders' Kiln (cache at `Overworld.luau:114`; Qasr Melh: `PROJECT_STATE.md` win-121, win-123).
- **Costs the player:** Gao forges Compact ore only when asked twice. He says: "This ore hums wrong."
- **World shows:** the lantern lines at Qasr Melh stay lit at night. Side with the Hearth and the caravan thins: the town's resident count (`TownsfolkData.luau:34`, `CAP = 24`) drops (proposal).

### 2.4 The Ossuary Chapter (Frostmere, Vesperhold; reserved Baize arena at (-2400, 700, -8200))
- **Wants:** the dead stay dead. It says the river of souls pays nobody back and that the ferryman only counts (`NarrativeCatalog.luau:38`). It would destroy the sovereigns, not rest them.
- **Trades:** burial rites and knowledge, not goods: it names boss weaknesses the way the Hermit does (`:29`).
- **Costs the player:** the Chapter asks you to bury remembrances unforged. Gao's rule is one soul, one choice (`:17`), so burying one means giving up its weapon.
- **World shows:** Vesperhold's ossuary and grave slabs fill, the charnel house door opens (`outputs/claude-open-world-2026-11-14/workers/vesperhold-precincts-plan.md:3`).
- The Chapter is wrong that nobody returns: after Cross, Lin says "the river carried you back" (`NarrativeCatalog.luau:54`).

### 2.5 Neutral: the Wandering Hermit
He trades with everyone at fixed prices (`NarrativeCatalog.luau:28`). He is the player's broker between factions and holds the one hint that stages 3 and 4 below need.

### 2.6 Incentive map
| | Hearth | Wardens | Compact | Chapter |
|---|---|---|---|---|
| Hearth | | Release unbinds the Abyss | Hearth ends the ore supply | River is a lie |
| Wardens | Ring, do not rest | | Same: keep them chained, for different reasons | Ring the dead, do not bury them |
| Compact | Rest costs profit | Allies of convenience | | Chapter ends the ore too |
| Chapter | Destroy, do not rest | Dead should be buried, not rung | Grave robbers | |

Ashen Stair has no faction. It is the last reveal site (section 3, stage 7).

## 3. Staged reveals

Mystery structure: each stage gives a fact that makes an earlier stage read differently, the way Lord of the Mysteries ranks its secrets in tiers from low to high (Sources). Only Shen is a live fight today (`Objectives.luau:103-105`). Stages 1-5 work now. Stages 6-8 are dormant until their reserved sites are built.

| # | Where | Play action | What the player learns | What it recontextualises |
|---|---|---|---|---|
| 1 | Bellwood road, group `Fo01` (-2540, 83.8, -1606) | Walk up to the bell rack (props, section 5) and ask Lin "Who hung the bell?" | Seven hooks, six cords. Lin: "I keep incense for six." | The nine tablets' "seven" now has a place in the world (`NarrativeCatalog.luau:36, 40`) |
| 2 | Gao's forge | Show Gao the iron (quest beat 4) | The ore was bell bronze. It rings | Every foe's ore (`WorldService.luau:349-350`) is melted vow. The player's weapon is built from keepers' vows |
| 3 | HermitHut (-3400, 160, -2700), `Overworld.luau:326` | Talk to the Hermit once the bell is lifted: new choice "The empty hook" | The seventh bell was hung where no pilgrim would ask. It is Bell Terrace | Turns the Founder tablet (`NarrativeCatalog.luau:40`) into a place to go |
| 4 | BellGraves (-3060, 140, -2060) | Fight the Hollow-Bell Warden | Its toll is the flat note. The banner reads "THE HOLLOW BELL FALLS SILENT" (`WorldDefinitions.luau:441`). The bell then hangs silent on the Terrace (prop, proposal) | The seventh bell was never silent. The Warden rang it to cover the others |
| 5 | Lin at the bonfire, after reading Feast and Founder (check `inventory.LoreEntries`, `Actions.view` at `DialogueActions.luau:12-18`) | Ask Lin about Shen: the node text changes | "I said six disciples. Count the table again." | Lin's old line (`:23`) was the order's story. Shen is one of the six chains |
| 6 | The Bellwood temple upper hall, then the lake | Take the Abbot's relic. Shen's phase 2 line is spoken by the boss | Shen: "Seventh. You came back." | The Emissary sat at the table. Dormant for the other five sovereigns |
| 7 | Ashen Stair, chain run and the two chained floating rocks (`ashen-stair-climb-plan.md`, `PROJECT_STATE.md` win-129) | Walk the chain to its anchor | The chained rocks are pillar shards | The pillars were shattered by Shen, not fallen on their own. The sovereigns are tied to them |
| 8 | Lin's Release node, then the Dawn tablet | Choose Cross or Remain | Remain takes the seventh seat. Cross leaves it empty | Reframes Cross and Remain as a choice about the Abyss, not only about the player |

Stage 6 is the first Shen line and it plays in the current build. Stage 4 needs only a prop and a banner already in `WorldDefinitions`. Lines for stages 3, 5, 6 are in section 4.5.

## 4. Opening quest: "The Bell With No Tongue"

### 4.1 Giver and why
**Lady Lin.** She stands beside Gao in the Sanctuary (Lin (8, 603, 918), Gao (-86, 603, 899): about 96 studs apart, `NarrativeCatalog.luau:12, 19`). From the encounter, any kindled altar summons her (`DialogueService.luau:41-52`). The Gateway Glade altar is kindled on arrival (`Objectives.luau:63, 162-166`) and Bell Terrace is the next altar (`Overworld.luau:88`). So she is reachable at both ends without a long walk. I chose her over the Hermit because he lives off the Glade road (`HermitHut`, `Overworld.luau:326`) and cannot be summoned.

### 4.2 Encounter site
Group **`Fo01`**: one `CorruptWanderingMonk`, member `Fo01_A` at (-2540, 83.8, -1606), yaw 263, on the road `Altar_MonasteryGate>Altar_BellTerrace` (`Overworld.luau:174`). It is the weakest ordinary foe (85 HP, `WorldDefinitions.luau:358-360`) and the glade stays fight-free out to 300 studs (`Overworld.luau:170`). The Hollow-Bell Warden at the `BellGraves` POI (`Overworld.luau:324`) is stage 4, not the opener.

### 4.3 Trigger and beats
Trigger (proposal): Lin shows a new Greeting choice, "The road to Bell Terrace", whenever flag `BellQuest` is unset. Never a wall: the bell can be lifted without the offer, in the same spirit as `Objectives.luau:108-111`.

| Beat | Player does | Objective text (Title / Detail) |
|---|---|---|
| 1 Offer | Speak to Lin, choose "I will go" | `Walk to the bell on the Bell Terrace road` / `A monk keeps watch over it · it stands on the road from the Gateway Glade` |
| 2 Fight | Defeat `Fo01_A` | `Defeat the monk at the bell` / `Foes leave Essence and Spirit Iron Ore · deflect or evade its strikes` |
| 3 Find | Use the prompt "Lift the bell" | `Lift the bell` / `Take the iron beneath it` |
| 4 Gao | Speak to Gao | `Show the iron to Master Smith Gao` / `His forge is west of the Primal Bonfire · kneel at an altar and Travel there` |

If beat 2 and 3 happen out of order, the objective follows the first unmet beat.

### 4.4 What the player finds
Section 5 props. In play: a warm heap of dark ore under a cracked bell with its tongue cut out, and a rack with seven hooks and six cords.

### 4.5 Reward
- **Spirit Iron Ore** from the heap, taken once per profile (flag `BellQuestOre`). The forge asks for it (`ArmorRules.luau:29`, `Objectives.luau:141-160`).
- **Qi Essence:** the monk's normal drop (`WorldDefinitions.luau:358-378`) plus a one-time bonus if the economy worker wants one.
Exact numbers: economy worker. Gao's lines send the player to the forge.

### 4.6 Every voiced line
Two short sentences or fewer. IDs are for the audio card.

| ID | Speaker | Line |
|---|---|---|
| Q1 | Lin, offer | Gao's forge has no ore. A monk on the Bell Terrace road sits beside a bell with no tongue. |
| Q2 | Lin, "Who hung the bell?" | I do not know. I keep incense for six. |
| Q3 | Lin, accept | Take what lies under the bell. Bring it to Gao. |
| Q4 | Lin, reminder | The monk is on the road past the glade. Gao is waiting for the ore. |
| Q5 | Monk, on sighting you | Leave the bell be. |
| Q6 | Monk, on defeat | Let it hang. |
| Q7 | Player prompt text (read as narration) | Under the bell lies dark iron. It is warm. |
| Q8 | Gao, on first talk after the lift | Put it in my hand. I know that weight by sound. |
| Q9 | Gao, after | It rings. This was a bell once. |
| Q10 | Gao, forge hook | Bring me more like it, and I will reinforce your blade. |
| Q11 | Lin, after Gao | Gao says the iron rang. Rest, then spend what it earned. |
| Q12 | Hermit, stage 3 | Seven were poured. Six hang where they were meant to. |
| Q13 | Hermit, stage 3 follow-up | The seventh hangs on the Terrace. Nobody asks why. |
| Q14 | Lin, stage 5 (changed Shen node) | I said six disciples. Count the table again. |
| Q15 | Shen, stage 6 | Seventh. You came back. |

Out of scope: voice casting and numbers.

### 4.7 Exact files and nodes the lead would change (not edited here)
1. `src/shared/NarrativeCatalog.luau`
   - Add Lin nodes `BellOffer` (Q1), `BellWho` (Q2), `BellAccepted` (Q3), `BellReminder` (Q4), `BellDone` (Q11), in the style of `:52-54`.
   - Add Gao nodes `BellOre` (Q8), `BellRing` (Q9, Q10).
   - Add Hermit nodes `EmptyHook` (Q12, Q13), and a choice "The empty hook" in Hermit `Greeting` (`:26-27`).
   - Add Lin node `ShenLate` (Q14), reached from the existing `Shen` node (`:23`).
   - Choice actions needed: `QuestAccept`, `QuestLift`, `QuestShow`.
2. New `src/shared/QuestRules.luau` (modelled on `EndingRules.luau:43-47`): `stage(story)` and `linNode`, `gaoNode`, `hermitNode` that pick the opening node from story flags and `LoreEntries`.
3. `src/server/Services/DialogueService.luau`: `Service.Open` node selection (`:53-55`) extended for Gao and Hermit; `Choose` branch (`:90-98`) handles the new actions, in the pattern of `Cross` and `Remain`.
4. `src/server/Services/DialogueActions.luau`: add `Actions.quest(player, s, action, valid)` modelled on `Actions.decide` (`:45-62`). Use `Persistence.Transaction` and write flags to `p.souls.world.story`; grant ore through `p.inventory.Materials.SpiritIronOre` (pattern at `WorldService.luau:349-350`).
5. `src/server/Services/NarrativeWorld.luau`: the bell prompt (reuse the `prompt()` helper at `:11-16`, as lore stones do at `:30-45`), plus the stage 4 silent-bell prop. `DialogueService.Start` passes the callback (`:122-124`).
6. `src/shared/Objectives.luau`: a bell step inside `opening()` (`:162-189`), reading `facts.Story` (field already exists, `:19`; fed by `ObjectiveController.luau:120` from the `AsuraStory` attribute, `WorldService.luau:262`). The Target is the `Fo01_A` point read from `Overworld.Encounters.Groups`.
7. Story-flag ids: `BellQuest`, `BellQuestOre`, `BellQuestDone`. They pass the store's rule (letters, digits, underscore; `ProfileStore.luau:173-175`) and are set-only (`ProfileStore.luau:271-279, 354`). No new profile field, so Schema version 4 is untouched.
8. Hook for beat 2: a kill event for spawn `Fo01_A`. I did not find it; it lives in `WorldService`, inference.
9. Tests: extend the existing Objectives tests under `tools/` (find with grep `Objectives`).

## 5. Environmental storytelling props at `Fo01`

Place offsets from `Fo01_A`, snapped with `Overworld.heightAt` (`Overworld.luau:153`). Steady light only, nothing that pulses.

1. **Pilgrim bell rack**, 8 studs behind the monk: a timber frame with seven hooks. Six hold bells on cords, one hook is empty with a worn groove on the beam. (Stage 1.)
2. **The cracked road bell** on the ground below the empty hook: tongue cut out, cord cut clean, not frayed. Someone silenced it on purpose (`NarrativeCatalog.luau:37`, "The sixth silenced the dead").
3. **Warm ore heap** under the bell, a low steady glow, with the ore showing bronze-green streaks. (Stage 2.)
4. **Seven bowls** on a flat stone: six upright, one turned face down. Dry rice in the monk's bowl. (`:36`)
5. **Tally marks** scratched into the post: six strokes and a seventh struck through.
6. **Kneeling mat** worn bare in the shape of one person, red cloth ties on the rack (the Bellwood temple already uses red cloth, `PROJECT_STATE.md` mac-103).
7. **Bell-note bed** (audio card, flagged only): one flat tone at low level inside 40 studs.
8. **Beaten path** from the rack toward Bell Terrace, so the road points the player at stage 3.

Props are built procedurally in Blender or from CC0/CC-BY/MIT sources (project sourcing rule, `CLAUDE.md`). No Meshy.

## 6. Open questions for the lead
- Do you want Shen to count among the six sovereigns in new text, as `EndingRules.luau:14` does? Q14 assumes yes and treats Lin's old line as the order's story.
- Is the Emissary-as-seventh reveal acceptable? It changes how Cross and Remain read, not what they grant. If not, stop at stage 5.
- The AI gate for the Wardens' token (2.2) is not verified.

## Sources
- Malazan: archaeology as method, history as layers dug up in order. https://malazan-wiki.pages.dev/pages/themes/archeology.html and https://fantasy-faction.com/2011/an-overview-of-malazan (read as search snippets, fan commentary, 1 Dec 2026).
- ASOIAF: patronage and reputation costs give every party reason to keep fighting. https://theconversation.com/game-of-thrones-will-there-ever-be-peace-on-westeros-81407 (search snippet, 1 Dec 2026).
- Lord of the Mysteries: ten ranked Sequences per pathway, secrets released in tiers. https://lordofthemysteries.fandom.com/wiki/Sequence (search snippet, 1 Dec 2026). The results did not cover reveal pacing, so I took only the tier structure.
- Only structure was used. No names, characters, places, events or quotations from those works appear here.

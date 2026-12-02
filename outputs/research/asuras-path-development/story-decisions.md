# Story decisions: premise, names and forge prices

Follow-up to `story.md` and `story-grimdark.md`, 2 December 2026. It answers backlog rows ST-1, ST-6, SG-2.1 to SG-2.9 and SG-3.4. This is research only: no game file was changed. Line numbers come from the working tree on 2 December (HEAD a8c363b). `InterfaceController.luau`, `CharacterService.luau` and `AIService.luau` have uncommitted changes, so their line numbers may shift when those land.

## 0. Summary for the creator

- **Premise.** Approve "The Seventh Seat" with two fixes.
  - Shen is the Fallen Abbot, as the game already says.
  - Seven disciples sat at his table, not Shen and six others. He ate the six who held the pillar vows. The seventh disciple's vow never held, so Shen left that one alone. The seventh came back as you, the Emissary.
  - This version agrees with every tablet and every voiced line in the game. It needs no code change.
- **Is Shen one of the six?** Yes, one of the six sovereigns. He is not one of the six disciples.
- **Is the Emissary the seventh?** Yes. Keep it unsaid until Shen's planned line, "Seventh. You crawled back."
- **Should the Bell Wardens get an AI gate?** Not now. It needs a change to saved profiles. It would also let a player skip the first errand's fight, and that fight pays for the first weapon upgrade.
- **Names.** I kept five of the research's nine proposals and changed four:
  - Shen, with the title "The Fallen Abbot". I rejected "Master of the Seventh Table" because it gives the twist away on the first boss screen.
  - Baize, "The Frostbound". Wu, "The Starless Oracle".
  - The Iron Bull becomes **the Iron Ox**, because "The Iron Bull" is a well-known Dragon Age character. This one is your call: you supplied the sculpt under that name.
  - "Jade Cataclysm" becomes **"the Splintering"**. The research's "the Breaking" is already an event in A Song of Ice and Fire.
  - Lady Lin · Keeper of the Censers. Oath-Bound Monk. **Unrelieved Guard**, not "Post-Holder", which is job-advert jargon.
  - "Asura" leaves the story text. It stays in the game title.
- **Forge price lines.** These are words only, with no new cost. "One soul, one choice" is already what the player pays.
  - Each line names the soul first ("Baize paid with his voice"), so it never reads like a price tag.
  - A line appears on that soul's two forge cards once you hold its remembrance.
  - The seven lines are in section 3.4.
- **Voice.** Only Gao's greeting says a changed word. Regenerate that one clip, for about 104 to 125 credits. The other 25 clips stay.
- **For the lead.** Section 5 lists every edit by file and line, in four groups, with the tests for each.

## 1. Premise and story (ST-1, ST-6)

### 1.1 What the game already says (findings)

| Shipped fact | Where |
|---|---|
| Shen is "the Fallen Abbot", and his relic in the Bellwood temple's upper hall wakes him | `WorldDefinitions.luau:533` "Grandmaster Shen, the Fallen Abbot"; `Objectives.luau:312` "Take the Abbot's relic from the upper hall"; `Objectives.luau:325` "Take what the Fallen Abbot left in the upper hall"; `ArsenalCatalog.luau:64` "The Fallen Abbot's beads" |
| Six pillars, each with one disciple's vow | `NarrativeCatalog.luau:35` "Each bore a disciple's vow." |
| Bowls for seven. At dawn only the master's shadow, casting six faces | `NarrativeCatalog.luau:36` |
| Six chains around the phantom's heart | `NarrativeCatalog.luau:38` |
| Seven bells poured, six went up, the seventh "rang flat" and hangs on the terrace | `NarrativeCatalog.luau:40` |
| No chain and no incense for the seventh soul | `NarrativeCatalog.luau:43` |
| Lin: "Six disciples became sovereigns, their souls chained to the broken pillars." | `NarrativeCatalog.luau:23` (voiced) |
| Lin: "I count six and stop there." | `NarrativeCatalog.luau:63` (voiced) |
| Lin, after the Feast and Founder tablets: "I told you six disciples. The table says otherwise." | `NarrativeCatalog.luau:67` (voiced) |
| Gao: "This was a bell, and a man gave himself to it." | `NarrativeCatalog.luau:69` (voiced) |
| Hermit: "Seven were poured. Six still hang." and "The seventh is on the Terrace." | `NarrativeCatalog.luau:76-77` (voiced) |
| Hermit: "separate the twin sentinels before their grief becomes one" | `NarrativeCatalog.luau:29` (voiced) |
| The six sovereigns include Shen and count the Twins once | `NarrativeCatalog.luau:48`; `EndingRules.luau:14` |
| The Twins fight as two bodies, General Zhao and the Iron Bull | `BossRoster.luau:55, 60` |
| Cross and Remain grant nothing and can be repeated. The world stays open afterwards | `NarrativeCatalog.luau:50-51`; `EndingRules.luau:121-122` |

### 1.2 Two problems in `story.md` section 1 (findings)

1. **Two Abbots.** `story.md:34` calls an older line of monks before Shen "the Fallen Abbot's line". The game calls Shen himself the Fallen Abbot (table above). `story.md:22` already calls the upper-hall relic "the Abbot's relic". Two Abbots would muddle the one clue the player follows to wake Shen.
2. **The count.** `story.md:34-36` says the order "sat seven at one table: Shen and six others", and that Shen "swallowed five disciples to hold their vows, and wore his own face as the sixth". Three shipped facts disagree:
   - Its seven bells are "one per pillar-vow", but there are six pillars (`NarrativeCatalog.luau:35`), and the seventh bell rang flat (`:40`).
   - Five swallowed disciples makes Zhao and the Iron Bull one disciple. The game shows two people (`BossRoster.luau:55, 60`).
   - If six disciples sat with Shen, the table agrees with Lin's "six disciples". Her voiced line "The table says otherwise" (`:67`) would then point at nothing.

### 1.3 The premise, corrected (recommendation)

The story, in plain words:

> Shen was abbot of the bell monastery on the jade mountain. Six celestial pillars held the Abyss shut. Seven disciples each poured a bell and swore a vow to keep a pillar. Six vows took. The seventh bell rang flat: that disciple's vow never held, and nobody would say why. The flat bell was hung on the terrace, where no pilgrim would ask.
>
> Shen feared the vows would die with the people who held them. His "salvation" was to carry the vows himself. He set bowls for his seven disciples and, before dawn, ate the six who held vows. He had no use for the seventh, whose vow was empty, and the seventh was gone by morning. Only his shadow remained, and it cast six faces on the wall.
>
> Swallowing the vows broke the pillars instead of saving them. Jade splintered and fell like rain, and it took Gao's eyes. The Abyss woke. The six eaten souls were torn loose and chained to the broken pillars. Zhao and the Ox went into one chain together, and their grief became one. Shen's own soul was chained with them; he sleeps at Bellwood until his relic is taken. That makes six sovereigns: Shen, Baize, the Titan, Wu, the Twin Sentinels and the Azure Wyrm.
>
> The seventh died later, unchained and unmourned. It had shared their table, so their six chains hold it too. The ferryman counted the six chains around its heart and sent it back in a borrowed body. That is the Emissary.
>
> Lay the six to rest and the chains fall silent. Then the seventh chooses at last. **Cross**: the seventh seat stays empty, and the order of seven ends with you. **Remain**: you take the seat and carry their names. That is the vow the seventh never made.

What is invented (proposal): Shen's fear for the vows; the seventh vow failing; Shen eating exactly the six vow-holders; Zhao and the Ox sharing one chain; the shared table binding the seventh to the six. Everything else restates shipped text.

What stays unsaid:
- Which bell the first errand robs. The errand bell sits on the Bell Terrace road, and the Hermit says the seventh bell is on the Terrace, but no line joins them. Leave that gap for players to argue over.
- Why the seventh vow failed.
- Whether resting the six opens the Abyss. Keep that as the Bell Wardens' fear, not a fact. The postgame world does not change (`EndingRules.luau:121-122`), so the game cannot show it. `story-grimdark.md:110` says the Wardens "are right"; I recommend against stating it, because it would make Lin's goal the villain's.

If `story.md` keeps an older layer of pillar-keepers before Shen (its "deep time" layer, `story.md:43`), call them the first keepers and leave them nameless. Shen alone is the Abbot.

How each shipped line fits:

| Shipped line | Fits because |
|---|---|
| Pillars, `:35`, "Each bore a disciple's vow" | Six vow-holders |
| Feast, `:36`, bowls for seven, six faces | Seven disciples, six eaten |
| Bell, `:37`, the sixth pillar silenced the dead | Six pillars fell |
| Emissary, `:38`, six chains | The six sovereigns hold the seventh |
| Founder, `:40`, the seventh rang flat | The seventh vow never held |
| Dawn, `:43`, no chain and no incense for the seventh | Never eaten, never chained, never mourned |
| Lin, `:23`, "Six disciples became sovereigns" | True of the six eaten. Her "all six" to rest are the six sovereigns, which include Shen. The two sixes are different people: that is the order's tidy story (`story-grimdark.md:87`) |
| Lin, `:63`, "I count six and stop there" | She will not count the seventh |
| Lin, `:67`, "The table says otherwise" | Seven bowls means seven disciples |
| Gao, `:69`, "a man gave himself to it" | Each bell held a disciple's vow |
| Hermit, `:76-77`, seven poured, six hang | Unchanged |
| Hermit, `:29`, "their grief becomes one" | Zhao and the Ox share one chain |
| Prologue, `PrologueController.luau:23`, "Shen devoured the souls of his disciples." | True of six of seven. The opening tells the order's version |
| Sovereign list, `NarrativeCatalog.luau:48`, `EndingRules.luau:14` | Six sovereigns, Shen included, the Twins once |
| Planned Shen line "Seventh. You crawled back." (`story-grimdark.md:27`) | The seventh left the table, died and came back |

Reason: this is the only count I found that every shipped line agrees with, including three voiced lines (`:63`, `:67`, `:29`) that cannot change without new clips.

Cost: none in code. Ids, quests, the ending, Lin's bell errand and the Shen barrier are untouched. Later props and lines should use this count. Two already do: ST-2.1's six lit censers and one cold stand (`IMPLEMENTATION-BACKLOG.md:500`), and the Fo01 rack with seven hooks and six cords (`story-grimdark.md:123`).

### 1.4 The open questions (ST-6)

**Q1. Is Shen among the six?**
- Recommendation: yes, among the six sovereigns. No, not among the six disciples: he is the master who ate them.
- Reason: the code already counts him (`NarrativeCatalog.luau:48`, `EndingRules.luau:14`), and the Codex shows "6 / 6 Sovereigns at rest" with him in it (`tools/test_arsenal_codex.luau:125`).
- Cost: none.

**Q2. Is the Emissary the seventh?**
- Recommendation: yes. Say it in no text until Shen says it.
- Reason: the seven bowls, the seven bells, the missing chain and incense, and Lin refusing to count past six all point there. The planned reveal is Shen's stage-6 line, "Seventh. You crawled back." (`story-grimdark.md:27`). That line is backlog SG-1d and ST-3.6, both pending, and it is not in `src/` today.
- Cost: none now.

**Q3. Should the Bell Wardens' token get an AI gate?**

Findings:
- The AI already has one "leave this player alone" rule, the altar shelter. Ordinary foes ignore a sheltered player until the player steps out or attacks, and bosses ignore the rule (`AIService.luau:206-235`). A token gate could copy that pattern.
- Story flags can only be set to true. They "only ever gain entries" (`ProfileStore.luau:247`), and any value but `true` fails validation (`ProfileStore.luau:279`). A token a player can hold and lose is not a story flag. It needs a new saved field, and a schema change needs the lead's decision.
- The errand's monk is exactly the foe a Warden token would calm. His Essence plus the ore "pays exactly the Jian's first reinforcement" (`QuestRules.luau:20-21`). Without the fight, the player arrives at Gao's anvil short.
- In multiplayer, a monk facing one player with a token and one without needs its own rule.

Recommendation: no gate in this pass. The Wardens stay as lines and props, and ST-2.2 stays pending.

Reason: the gate touches combat AI and saved data. The only live place it would act is the opening errand, where it breaks the reward.

Cost: none. If you build it later, spare the holder only until they strike first, as the shelter does. Bosses and the errand's guard (`Fo01_A`, `QuestRules.luau:17`) should ignore it. Payouts need no exception, because a spared foe is not killed.

## 2. Display names (SG-2.1 to SG-2.9)

### 2.1 How Erikson and Martin name people (findings)

These patterns come from my general knowledge of the two series. I did not check them page by page and quote nothing (unverified).

- **L1. Plain names, bynames from others.** A person has a short name; the colour comes from what other people call them. Martin: the Kingslayer, the Hound, the Imp. Erikson: Quick Ben, Fiddler, Onearm.
- **L2. Titles are offices, not praise.** Martin: Hand of the King, Lord Commander, Maester. Erikson: Adjunct, Fist, Mortal Sword. A title says what the person holds or does.
- **L3. One event, several names.** Each name shows who is speaking. Martin: Robert's Rebellion, which the losing side calls the War of the Usurper.
- **L4. Groups are named for what they swore or do.** Martin: the Night's Watch. Erikson: the Bridgeburners.
- **L5. A catastrophe is "the" plus one short word for the act or what was seen.** Martin: the Doom, the Long Night. Erikson: the Chaining, the Fall. Never a category word such as "disaster".
- **L6. Borrow the method, never the names** (`story-grimdark.md:136`).

What that means here:
- Drop words that praise or judge inside the name: Grandmaster, Venerable, Sovereign (as a personal title), Corrupt, Cursed.
- Keep offices: General, Abbot, Master Smith, Lady, Keeper.
- Put each byname in the boss's title line. The boss bar shows the name large and the title in gold beneath it (`InterfaceController.luau:1260-1261`, `BossHud.luau:11`), so the title must not repeat the name. Today Shen's bar reads "Grandmaster Shen" over "Grandmaster Shen, the Fallen Abbot" (`WorldDefinitions.luau:532-533`).

### 2.2 Name clashes checked on the web (findings, 2 December)

- **"The Iron Bull"** is a companion character in Dragon Age: Inquisition ([Wikipedia](https://en.wikipedia.org/wiki/Iron_Bull)).
- **"the Breaking"** is an event in the histories of A Song of Ice and Fire ([A Wiki of Ice and Fire, "Dornish"](https://awoiaf.westeros.org/index.php/Dornish)). Using it breaks the research's own guardrail (`story-grimdark.md:136`). The Wheel of Time's "Breaking of the World" is general knowledge, unverified.
- **"post-holder"** is UK job-description jargon. It turned up in Royal Holloway and gov.uk job documents and on Law Insider (search results; I did not keep the URLs).
- **"the Splintering"**: the only use I found was one amateur World Anvil setting.
- **"Iron Ox"**: no game character found. The nearest results were Ox in Breath of Fire ([VS Battles Wiki](https://vsbattles.fandom.com/wiki/Ox_(Breath_of_Fire))) and Ox-Head in Swords of Legends ([The Games Wiki](https://thegameswiki.com/swords-of-legends/wiki/ox-head)), who comes from the Chinese underworld guardians Ox-Head and Horse-Face. Iron and bronze oxen were cast in China as river guardians, for example the Kaifeng iron ox (1446) and the Summer Palace bronze ox (1755). Those dates come from search results; I did not keep the URLs.
- **"Frostbound"** is a common word: there is an indie game called FrostBound ([Steam](https://store.steampowered.com/app/3649580/FrostBound/)) and a fan-mod boss, the Frostbound Huntsman ([Craftics](https://chrisatwell27.github.io/Craftics/bosses/frostbound-huntsman.html)). As a byname it is low risk.
- **"Oath-Bound Monk"** and **"Unrelieved Guard"**: no exact match. Guild Wars has a "Bound Monk" ([Guild Wars Wiki](https://wiki.guildwars.com/wiki/Bound_Monk)); it is close, but not the same name.
- **"Cataclysm"** as an event name is the central disaster of Dragonlance and the title of a World of Warcraft expansion (general knowledge, unverified).

### 2.3 Decisions, one per row

| Row | Now | Recommended | Reason | Cost |
|---|---|---|---|---|
| SG-2.1 Shen | Name "Grandmaster Shen"; title "Grandmaster Shen, the Fallen Abbot" | Name **"Shen"**; title **"The Fallen Abbot"** | L1 and L2. He is already "the Fallen Abbot" or "the Abbot" in at least eight player-facing strings, from the relic's prompt to his sweep and his spell (`WorldService.luau:943`, `Objectives.luau:312, 325`, `ArsenalCatalog.luau:12, 64`, `BossAttackCatalog.luau:23`, `WeaponExpansion.luau:42-43`). The research's "Shen, Master of the Seventh Table" announces the twist on the first boss screen, and the table seated seven disciples, not a "seventh table" | 6 strings and 1 test line. No voiced line says his title (`IMPLEMENTATION-BACKLOG.md:561`) |
| SG-2.2 Baize | "Venerable Baize"; "Beast of the Frosted Ridge" | **"Baize"**; **"The Frostbound"** | L2 drops the honorific. No region in the overworld is called the Frosted Ridge; the name lives on in his Tessen (`ArsenalCatalog.luau:15`), which can keep it. "-bound" echoes the chains | 3 strings |
| SG-2.3 Wu | "Sovereign Wu"; "The Starless Oracle" | **"Wu"**; title unchanged | "Sovereign" is the word for all six; as a personal title it reads like "Grandmaster". "Starless" matches her price line (section 3.4) | 2 strings |
| SG-2.4 Twins | Name "General Zhao"; title "The Twin Sentinels: Zhao & the Iron Bull"; partner "The Iron Bull" | Keep "General Zhao". Title **"The Twin Sentinels: Zhao and the Iron Ox"**; partner **"The Iron Ox"** | "General" is an office (L2). "The Iron Bull" clashes with Dragon Age. Iron oxen were China's river sentinels, and his heavy attack is already called "Ox-Yoke Crush" (`WeaponExpansion.luau:72`). His skin and animations are found by the key `IronBull` (`AIService.luau:1136`), not by his display name. Ids (`IronBull`, `IronBullMaul`) and the sculpt files keep their names | 2 strings (a third is optional). **Your call:** if you keep "Bull", change only "&" to "and" |
| SG-2.5 the event | "Jade Cataclysm" | **"the Splintering"** | L5: "the" plus what was seen. It grows from the shipped tablet "Jade splinters fell like rain" (`NarrativeCatalog.luau:39`) and Lin's "broken pillars" (`:23`). It also names what happened to the order afterwards: it split into the Hearth, the Wardens, the Compact and the Chapter. "The Breaking" clashes with A Song of Ice and Fire; "Cataclysm" is a category word | 3 strings, one of them voiced (section 4). The workspace folder `JadeCataclysm` is an internal name that four scripts look up, so leave it |
| SG-2.6 Lin | "Lady Lin · Shrine Maiden" | **"Lady Lin · Keeper of the Censers"** | L2: an office named for what she tends. The incense is already hers (`:20`, `:43`). Keep "Lady": it is a courtesy style both series use, and "Lady Lin" appears in at least seven other player-facing strings (`CodexView.luau:38-39`, `EndingRules.luau:53, 83, 87, 89`, `QuestRules.luau:80`) | 1 string, plus a width check (below) |
| SG-2.7 monk | "Corrupt Wandering Monk" | **"Oath-Bound Monk"** | L4: named for the oath that still holds him, not for a verdict. The errand's code already calls him "the oath-bound monk" (`QuestRules.luau:3`) | 1 string, plus the Studio-only test harness. His voiced barks are tied to his spawn id, not his name (`GameFeelController.luau:165-168, 191-192`) |
| SG-2.8 swordsman | "Cursed Swordsman" | **"Unrelieved Guard"** | L4: named for the duty he still does. He is a pagoda guard whose watch was never relieved; his model notes call him "a dead pagoda guard still keeping his post" (`tools/blender/opening_cast/swordsman.py:1`). "Post-Holder" is job-advert jargon | 1 string, plus the Studio-only harness |
| SG-2.9 "Asura" | "an Asura Emissary" in two places | **"the Emissary"** | The game title stays. "The Emissary" also fits the premise: you are one particular soul, not one of a kind | 2 strings. No voiced line says "Asura" |

Left alone on purpose:
- The Slumbering Titan, the Azure Wyrm, Master Smith Gao, the Wandering Hermit, Shen's phase names (Disciplined Master, Demonic Chimera), and every weapon and spell name.
- The title phrase "Asura's Path" (`PrologueController.luau:30`, `EndingRules.luau:82, 119`, `CodexView.luau:40`). It is the game's name.
- The Colosseum rank "Asura Sovereign" (`ArenaRules.luau:6`). It is a ranked-league label, not story text.
- Code comments and Blender script notes that still use the old names. Players never see them.

What the boss bar will show (name over gold title):
- Shen / The Fallen Abbot, with the phase names below as today
- Baize / The Frostbound
- The Slumbering Titan / Ancient of the Sunken Crypt (unchanged)
- Wu / The Starless Oracle
- The Twin Sentinels, with one row each for General Zhao and The Iron Ox. Each twin also has a name tag overhead (`DuoBars.luau:103, 114`)
- Azure Wyrm / Overlord of the Heavenly Summit (unchanged)

**Lin's title width (unverified).** At an altar, Lin's title gets the suffix "  ·  spirit projection" (`DialogueView.luau:91`). The new title with the suffix is 54 characters, against 46 today. It is drawn at 26 pt in the Antique font, in a box at most 780 px wide: the panel's 900 px maximum less 120 (`DialogueView.luau:19, 35`). It does not shrink. My estimate is that it fills the box on desktop and overflows on a phone. Today's title may already overflow on phones. Check both in Studio. If it clips, let the title shrink to fit, but keep that fix on line 35: `DialogueView.luau` is at 149 of the 150 lines its tests allow.

## 3. Forge price lines (SG-3.4)

### 3.1 Findings

- Each sovereign's two forge cards (one weapon, one spell) carry one muted line, the second line under the card's title (`ArsenalTabs.luau:108-111`). The text is in `ArsenalCatalog.luau:92-94`, for example "Paid with Baize's voice".
- The forge lists a card for every soul in `TokenOrder`, earned or not (`ArsenalTabs.luau:100`, `ArsenalCatalog.luau:90`). So the line also shows on Locked cards. In the overworld only Shen is live, so today a player reads "Paid with Wu's sight of the stars" for a boss they cannot find.
- Remembrance forging is free and one-shot. Remembrance tokens are not a currency and are never tradable (`economy.md:17, 140, 209`).
- Forging one gift spends the soul. The other card then reads "Already forged from this remembrance" (`ArsenalCatalog.luau:87`). That is "One soul, one choice", which Gao says aloud (`NarrativeCatalog.luau:17`). The player already pays a price at the forge: the gift they did not take.
- On a card, "Paid with Baize's voice" sits right above "Remembrance held: forging is permanent and spends it". With no subject, the line can read as the player's cost.
- The card spells the soul's name out of its id: "GrandmasterShen" prints as "Grandmaster Shen" (`ArsenalTabs.luau:106`). The renames in section 2 will not reach the forge unless this changes.
- The test caps the line at 48 characters only for the six sovereigns (`tools/test_boss_rewards.luau:35-36`). The Chimera's line is only checked to be text (`:44-46`). `PLAN.md:210` says every token in the forge order is length-checked, which is not quite right.

### 3.2 Recommendation: words only, shown once the soul is held

- **Kind.** Flavour text, with no new cost. Each line says what the soul paid. The card's state line already says what the player pays. A real cost in Essence or materials would change the economy, which the research left to the economy worker (`story-grimdark.md:73`).
- **When.** Only once the player holds that soul's remembrance: every state except Locked. A remembrance is the soul's memory, and its price is part of that memory. This matches the Codex, which hides unbound sovereigns (`tools/test_arsenal_codex.luau:120`, "Unbound sovereign"). In today's overworld, where only Shen is live, 10 of the 14 cards stay Locked even after he falls, and none of them would show a line.
- **Where.** Unchanged: second line on both of that soul's forge cards, muted, 14 pt.
- **Form.** "[Soul] paid with [one human thing]". The soul comes first, so the line never reads as a price tag. No numbers, no full stop, at most 48 characters. Each line explains the boss's byname: the Starless Oracle paid with her sight of the stars; the Slumbering Titan paid with his waking.
- **Names on the card.** Add a short table of forge names, so the cards say "Remembrance of Shen" and "Defeat the Twin Sentinels to earn its remembrance".

Reason: it uses the forge's own rule as the player's half of the bargain, adds no system, and hides no gift.

Cost: two changed lines of game code, the seven new lines, one new data table, one changed and four new test checks, and one look at the forge in Studio (Locked cards against earned ones).

### 3.3 What each soul paid

- **Shen**: the six vows he ate. His "salvation" was spent with what was not his. The number matches the premise and repeats only what Lin has already said.
- **The Demonic Chimera** (Shen's second form): what was left of the man.
- **Baize**: his voice. He is a beast now.
- **The Titan**: his waking. Hence "Slumbering".
- **Wu**: her sight of the stars. Hence "the Starless Oracle".
- **The Twin Sentinels**: what kept them two. Their grief became one (`NarrativeCatalog.luau:29`).
- **The Azure Wyrm**: his human shape.

These are the research's prices (`story-grimdark.md:62`). Only the wording changes.

### 3.4 The seven lines

Counted with PowerShell's `.Length` on 2 December. All seven are plain ASCII, so the game's own count (bytes) gives the same numbers.

| Token | Line | Characters |
|---|---|---|
| GrandmasterShen | Shen paid with six vows that were not his | 41 |
| DemonicChimera | The Chimera paid with the last of Shen | 38 |
| VenerableBaize | Baize paid with his voice | 25 |
| SlumberingTitan | The Titan paid with his waking | 30 |
| SovereignWu | Wu paid with her sight of the stars | 35 |
| TwinSentinels | Zhao and the Ox paid with what kept them two | 44 |
| AzureWyrm | The Wyrm paid with his human shape | 34 |

If you keep the Bull: "Zhao and the Bull paid with what kept them two" (46). The current wording turned around, "Zhao and the Bull paid with the line between them", is 49: one over the limit.

Spoiler check: no line mentions the seventh.

## 4. Voice impact

There are 26 clips: 24 dialogue clips for 25 dialogue keys (the Hermit's GreetingBells reuses his Greeting clip, `PresentationAssets.luau:91-92`) and 2 monk barks (`:79-80`). I checked each one against sections 1 to 3. Only one clashes.

| Clip key | What it says (short) | Clash? | Action |
|---|---|---|---|
| Voice_Gao_Greeting | "I lost my eyes to the Jade Cataclysm…" | Yes: the old event name | **Regenerate** |
| Voice_Gao_Armor | "A suit does not spare you the blow…" | No | Keep |
| Voice_Gao_Forge | "Iron remembers every wound…" | No | Keep |
| Voice_Gao_Remembrance | "…One soul, one choice." | No. It is the player's half of the price | Keep |
| Voice_Gao_BellOre | "Put it in my hand. I know that weight." | No | Keep |
| Voice_Gao_BellRing | "…a man gave himself to it." | No. Each bell held a disciple's vow | Keep |
| Voice_Gao_BellForge | "…worth what it cost." | No | Keep |
| Voice_Lin_Greeting | "…while the six sovereigns bind the Abyss…" | No | Keep |
| Voice_Lin_Ascend | The five attributes | No | Keep |
| Voice_Lin_Shen | "…Six disciples became sovereigns…" | No. True of the six eaten | Keep |
| Voice_Lin_ShenLate | "I told you six disciples. The table says otherwise." | No. The premise makes it exact | Keep |
| Voice_Lin_BellOffer | "…a bell with its tongue cut out." | No | Keep |
| Voice_Lin_BellWho | "I count six and stop there." | No | Keep |
| Voice_Lin_BellAccepted | "Take what is under the bell…" | No | Keep |
| Voice_Lin_BellReminder | "The monk is past the glade…" | No. He is still a monk | Keep |
| Voice_Lin_BellDone | "Gao says the iron rang…" | No | Keep |
| Voice_Lin_Release | "…carry their names where the living have forgotten." | No. It is the Remain choice | Keep |
| Voice_Lin_Summons | "Six chains have fallen silent…" | No | Keep |
| Voice_Lin_Postgame | "You crossed, and the river carried you back…" | No | Keep |
| Voice_Hermit_Greeting (also GreetingBells) | "…Or the price of knowing?" | No | Keep |
| Voice_Hermit_Trade | "…My prices are fixed…" | No | Keep |
| Voice_Hermit_Weakness | "…the frost serpent's sweep… the twin sentinels…" | No new clash. "Frost serpent" was already unclear, since Baize is a beast. The Twins keep their group name | Keep |
| Voice_Hermit_SevenPoured | "Seven were poured. Six still hang." | No | Keep |
| Voice_Hermit_SeventhBell | "The seventh is on the Terrace…" | No | Keep |
| Bark_Monk_Sighted | "Leave it hanging. It has cost enough." | No. The barks never say his name | Keep |
| Bark_Monk_Falls | "Let it hang." | No | Keep |

**Gao's greeting**

- Recommendation: regenerate the clip.
- Spoken text: "I lost my eyes to the Splintering. Still, I can hear the blood upon your blade. What burden have you brought?" The game text keeps its italics tags around "Splintering"; the voice text drops them, as before (`audio.md:49`).
- Settings, to match the other Gao clips:
  - voice Eldrin, `LvmvHEBEmMJBJw9UuhwO` (`audio.md:53`)
  - model `eleven_v4`, plain text, no tags, generations_count 1 (`audio.md:63`)
- Normalise with Gao's gain, -3.8 dB, to -20 LUFS (`audio/normalised/manifest.csv:4`).
- Upload it like the other clips and wait until Roblox approves it. Then swap the id at `PresentationAssets.luau:81` in the same commit as the text change.
- Cost: about 104 to 125 credits, going by Gao's other clips (`audio.md:123-125`). The first greeting was a copy of the audition, so its own price is unknown.
- Why not change the text alone: the subtitle would say "Splintering" while Gao says "Jade Cataclysm".
- Fallback if you would rather not spend credits: leave this one line as it is. Gao then keeps his own name for the event, which L3 allows, while the prologue and the Codex say "the Splintering". I do not recommend it: it is his opening line on most visits, and it keeps the category word.

## 5. Implementation list (for the lead)

One pass: apply groups A, B and D together, run the tests, then do the Studio checks. Group C waits until the new Gao clip is approved; land it as its own commit. Group D must land with or before group A, or the forge cards keep spelling "Grandmaster Shen" out of the id.

Do not change: any id (`GrandmasterShen`, `VenerableBaize`, `SovereignWu`, `TwinSentinels`, `IronBull`, `IronBullMaul`, `CorruptWanderingMonk`, `CursedSwordsman`), recipe ids, asset and template names, the `JadeCataclysm` workspace folder, `EndingRules`, `QuestRules`, or the Shen lake and barrier rules. No change below touches saved data.

### Group A: display names (SG-2.1 to 2.4, 2.6 to 2.8)

| File:line | Old | New |
|---|---|---|
| `src/shared/WorldDefinitions.luau:532` | `Name = "Grandmaster Shen",` | `Name = "Shen",` |
| `src/shared/WorldDefinitions.luau:533` | `Title = "Grandmaster Shen, the Fallen Abbot",` | `Title = "The Fallen Abbot",` |
| `src/shared/WorldDefinitions.luau:360` | `Name = "Corrupt Wandering Monk",` | `Name = "Oath-Bound Monk",` |
| `src/shared/WorldDefinitions.luau:382` | `Name = "Cursed Swordsman",` | `Name = "Unrelieved Guard",` |
| `src/shared/BossRoster.luau:52` | `"Venerable Baize", "Beast of the Frosted Ridge"` | `"Baize", "The Frostbound"` |
| `src/shared/BossRoster.luau:54` | `"Sovereign Wu", "The Starless Oracle"` | `"Wu", "The Starless Oracle"` |
| `src/shared/BossRoster.luau:55` | `"The Twin Sentinels: Zhao & the Iron Bull"` | `"The Twin Sentinels: Zhao and the Iron Ox"` |
| `src/shared/BossRoster.luau:60` | `Name = "The Iron Bull"` | `Name = "The Iron Ox"` |
| `src/shared/Objectives.luau:98` | `Name = "Venerable Baize"` | `Name = "Baize"` |
| `src/shared/Objectives.luau:99` | `Name = "Grandmaster Shen"` | `Name = "Shen"` |
| `src/shared/Objectives.luau:101` | `Name = "Sovereign Wu"` | `Name = "Wu"` |
| `src/shared/Objectives.luau:105` | `Name = "Grandmaster Shen"` | `Name = "Shen"` |
| `src/shared/Objectives.luau:309` | `"Step onto the stilled water to face Grandmaster Shen"` | `"Step onto the stilled water to face Shen"` |
| `src/shared/Objectives.luau:325` | `"Grandmaster Shen awaits beyond the Ash Colosseum"` | `"Shen awaits beyond the Ash Colosseum"` |
| `src/shared/NarrativeCatalog.luau:19` | `Name="Lady Lin · Shrine Maiden"` | `Name="Lady Lin · Keeper of the Censers"` |
| `tools/test_arsenal_codex.luau:120` | `partial.Souls[1].Title == "Grandmaster Shen"` | `partial.Souls[1].Title == "Shen"` |
| `tools/qa/HumanPlaytest.server.luau:44` | `Kind = "Corrupt Wandering Monk"` | `Kind = "Oath-Bound Monk"` |
| `tools/qa/HumanPlaytest.server.luau:45` | `Kind = "Cursed Swordsman"` | `Kind = "Unrelieved Guard"` |
| Optional: `src/simulation/WeaponExpansion.luau:65` | `Name="Iron Bull's Maul and Tower Shield"` | `Name="Iron Ox's Maul and Tower Shield"` |

Notes:
- If the creator keeps the Bull, skip `BossRoster.luau:60` and the optional row, and use `"The Twin Sentinels: Zhao and the Iron Bull"` at `:55`.
- The Studio-only harness finds foes by their model name (`tools/qa/HumanPlaytest.server.luau:24`, `string.find(e.Model.Name, kind, 1, true)`), so its two rows must change with `WorldDefinitions.luau:360` and `:382`.
- Enemy models and their nameplates take `spec.Name` (`CharacterService.luau:852-853`). No code in `src/` looks a foe up by these display names, and telemetry records boss ids, not names (`Telemetry.luau:90-96`).

### Group B: the event name and "Asura" in story text (SG-2.5 part 1, SG-2.9)

| File:line | Old | New |
|---|---|---|
| `src/client/Controllers/PrologueController.luau:23` | `"THE JADE CATACLYSM"` | `"THE SPLINTERING"` |
| `src/client/Controllers/CodexView.luau:14` | `Codex.Title = "MEMORIES OF THE JADE CATACLYSM"` | `Codex.Title = "MEMORIES OF THE SPLINTERING"` |
| `src/client/Controllers/PrologueController.luau:25` | `"You are an Asura Emissary, a phantom without an afterlife."` | `"You are the Emissary, a phantom without an afterlife."` |
| `src/shared/NarrativeCatalog.luau:10` | `Catalog.Premise="Grandmaster Shen devoured his disciples and shattered the celestial pillars. You are an Asura Emissary: a wandering phantom barred from the afterlife until the six Fallen Sovereigns are laid to rest."` | `Catalog.Premise="Shen, the Fallen Abbot, devoured his disciples and shattered the celestial pillars. You are the Emissary: a wandering phantom barred from the afterlife until the six Fallen Sovereigns are laid to rest."` |
| Optional, outside SG-2: `src/client/Controllers/CodexView.luau:15` | `"Eight inscriptions. Six souls. One path beyond death."` | `"Nine inscriptions. Six souls. One path beyond death."` |

Notes:
- Nothing in `src/` reads `Catalog.Premise` today. The change keeps the record straight.
- The tagline fix is optional. There are nine inscriptions (`NarrativeCatalog.luau:49`), and the Codex test expects "0 / 9 Inscriptions" (`tools/test_arsenal_codex.luau:102`). The test only checks that the tagline appears, so either wording passes.
- Until group C lands, Gao's greeting is the one place the old event name survives.

### Group C: Gao's greeting (SG-2.5 part 2, one commit with the new clip)

| File:line | Old | New |
|---|---|---|
| `src/shared/NarrativeCatalog.luau:13` | `I lost my eyes to the <i>Jade Cataclysm</i>.` | `I lost my eyes to the <i>Splintering</i>.` |
| `src/shared/PresentationAssets.luau:81` | `Voice_Gao_Greeting = "rbxassetid://98721260447964",` | the new approved asset id |

Never land the text without the clip. Section 4 has the generation settings.

### Group D: forge price lines and forge names (SG-3.4)

`src/shared/ArsenalCatalog.luau:91-94`: replace the comment and the `Catalog.Prices` table with:

```lua
-- What each soul paid for its power. Shown on its forge cards once its remembrance is held; the soul comes first,
-- so the line never reads as the player's cost (story-decisions.md section 3; text only).
Catalog.Prices={GrandmasterShen="Shen paid with six vows that were not his",DemonicChimera="The Chimera paid with the last of Shen",
 VenerableBaize="Baize paid with his voice",SlumberingTitan="The Titan paid with his waking",SovereignWu="Wu paid with her sight of the stars",
 TwinSentinels="Zhao and the Ox paid with what kept them two",AzureWyrm="The Wyrm paid with his human shape"} :: {[string]: string}
-- The soul's name on its forge cards (ids stay; the cards used to spell out the id).
Catalog.SoulNames={GrandmasterShen="Shen",DemonicChimera="the Demonic Chimera",VenerableBaize="Baize",SlumberingTitan="the Slumbering Titan",
 SovereignWu="Wu",TwinSentinels="the Twin Sentinels",AzureWyrm="the Azure Wyrm"} :: {[string]: string}
```

The file grows from 100 to 104 lines; its limit is 150. If the creator keeps the Bull, the Twins' line is `"Zhao and the Bull paid with what kept them two"`.

`src/client/Controllers/ArsenalTabs.luau:106`. Keep the literal `Inventory.recipeState(inv, id)`, which `tools/test_boss_rewards.luau:122` looks for.
- Old: `local r, name, state = Catalog.Recipes[id], (string.gsub(boss, "(%l)(%u)", "%1 %2")), Inventory.recipeState(inv, id)`
- New: `local r, name, state = Catalog.Recipes[id], Catalog.SoulNames[boss] or (string.gsub(boss, "(%l)(%u)", "%1 %2")), Inventory.recipeState(inv, id)`

`src/client/Controllers/ArsenalTabs.luau:111`
- Old: `if price then table.insert(detail, 2, { Text = price, Color = T.Muted, Size = 14 }) end -- what the soul paid`
- New: `if price and state ~= "Locked" then table.insert(detail, 2, { Text = price, Color = T.Muted, Size = 14 }) end -- what the soul paid, once its remembrance is held`

The line count of `ArsenalTabs.luau` stays at 122.

`tools/test_boss_rewards.luau:45`: replace the single check with:

```lua
	local price = Catalog.Prices[boss]
	check(boss .. "'s forge cards carry a price line of at most 48 characters", type(price) == "string" and #price > 0 and #price <= 48)
	check(boss .. "'s price line names the soul first", type(price) == "string" and string.find(price, " paid with ", 1, true) ~= nil)
	check(boss .. " has a forge name", type(Catalog.SoulNames[boss]) == "string" and #Catalog.SoulNames[boss] > 0)
```

`tools/test_boss_rewards.luau`, after `:122`, add:

```lua
check("forge cards take the soul's name from SoulNames", string.find(tabs, "Catalog.SoulNames[boss]", 1, true) ~= nil)
check("a price line waits for its remembrance", string.find(tabs, 'if price and state ~= "Locked" then', 1, true) ~= nil)
```

This puts the Chimera's line under the 48-character cap too, which `PLAN.md:210` assumed was already true.

### Tests

Run each suite with `python3 tools/lune_compat.py tools/<suite>.luau` (usage at `tools/lune_compat.py:11-12`). The script writes a generated copy of each suite into `tools/` and removes it afterwards. In my shell, `python3` reached the Windows Store alias instead of Python, so use the Windows python3 shim from your setup notes.

| Group | Suites |
|---|---|
| A | `test_arsenal_codex`, `test_objectives`, `test_objectives_overworld`, `test_boss_rewards`, `test_iron_bull`, `test_quest_rules`, `test_boss_presentation` |
| B | `test_opening_tutorial`, `test_arsenal_codex`, `test_live_world_mechanics` |
| C | `test_dialogue_voice`, `test_slice_audio_hooks`, `test_quest_rules`, `test_rest_dialogue` |
| D | `test_boss_rewards`, `test_arsenal_codex`, `test_iron_bull`, `test_live_world_mechanics` (the acceptance list at `IMPLEMENTATION-BACKLOG.md:495`) |

Then the full check: `ASURA_BUILD_OUTPUT=work/verify.rbxlx bash tools/verify_all.sh`.

### Studio checks (tests cannot see these)

1. Shen's boss bar reads "Shen" over "The Fallen Abbot".
2. The Twins: "The Twin Sentinels" over two rows, "General Zhao" and "The Iron Ox", with matching overhead tags.
3. Nameplates read "Oath-Bound Monk" and "Unrelieved Guard". The monk's two barks still play.
4. Lin's title at an altar, with the projection suffix, at desktop and phone width (section 2.3).
5. The forge: Locked cards show no price line. After Shen falls, his two cards and the Chimera's two show their lines, and the cards say "Remembrance of Shen".
6. The prologue card reads "THE SPLINTERING", and the Codex title fits.
7. After group C: Gao's new greeting plays and matches its subtitle.

## 6. Sources and what is unverified

Read in the repository:
- `outputs/research/asuras-path-development/story.md` sections 0 to 6, and `story-grimdark.md` sections 1 to 6.
- `IMPLEMENTATION-BACKLOG.md` rows SG-2.1 to SG-2.9 (lines 318-326), SG-3.4 (329), ST-1 (340) and ST-6 (361), with the desync table (549-561).
- `economy.md`, `audio.md`, `audio/normalised/manifest.csv` and `PLAN.md`.
- The shipped text and the code that shows it, cited by line above.

Web, searched 2 December:
- Dragon Age's Iron Bull: [Wikipedia, "Iron Bull"](https://en.wikipedia.org/wiki/Iron_Bull).
- "The Breaking" in A Song of Ice and Fire: [A Wiki of Ice and Fire, "Dornish"](https://awoiaf.westeros.org/index.php/Dornish).
- Ox in Breath of Fire: [VS Battles Wiki](https://vsbattles.fandom.com/wiki/Ox_(Breath_of_Fire)). Ox-Head in Swords of Legends: [The Games Wiki](https://thegameswiki.com/swords-of-legends/wiki/ox-head).
- FrostBound, an indie game: [Steam](https://store.steampowered.com/app/3649580/FrostBound/). The Frostbound Huntsman, a fan-mod boss: [Craftics](https://chrisatwell27.github.io/Craftics/bosses/frostbound-huntsman.html).
- Guild Wars' Bound Monk: [Guild Wars Wiki](https://wiki.guildwars.com/wiki/Bound_Monk).
- Seen in search results, URLs not kept: "post-holder" in UK job documents (Royal Holloway, gov.uk, Law Insider); "the Splintering" in one amateur World Anvil setting; the Kaifeng iron ox (1446) and the Summer Palace bronze ox (1755) as flood guardians.

Unverified:
- The Erikson and Martin naming patterns in section 2.1. They come from my general knowledge of the books, not checked page by page. No text from either series is quoted.
- The Wheel of Time's "Breaking of the World", Dragonlance's "the Cataclysm" and World of Warcraft's "Cataclysm" (general knowledge).
- Every on-screen claim: boss bars, nameplates, forge cards, the prologue and Codex titles, and especially Lin's title width (section 2.3). None was checked in Studio.
- The credit cost of the new Gao clip. It is an estimate from his other clips.

Measured: the character counts in sections 2 and 3, with PowerShell's `.Length`, on 2 December.

# Economy Decisions: EC-2, EC-3, and EC-13

Date: 2026-12-02
Scope: Read-only research on branch `ux/onboarding-overhaul` for the creator's three open economy decisions in `outputs/research/asuras-path-development/IMPLEMENTATION-BACKLOG.md:115,116,126`. No source files were modified.

## Summary of recommendations

| Backlog row | Question | One-line recommendation | Code or schema cost |
|---|---|---|---|
| **EC-2** | Is 600 (gem) + 300 (infusion fee) = 900 Essence the intended price? | **Yes — keep 600 + 300 = 900 Essence.** Add one plain note in the Hermit's trade panel so buyers know Gao charges 300 Essence to infuse. | No price change. Optional 1-line UI label edit; 1 test addition. |
| **EC-3** | Should the bloodstain also hold the banked purse? | **Yes — keep all carried Essence dropping into the bloodstain.** Stop splitting the HUD into two numbers ("banked" vs "+carried"), because the split is only a 20-second save buffer and tricks players into thinking the left number is safe. | No `ProfileStore` or schema change. 1-line HUD display fix; keep 5 existing death test suites green. |
| **EC-13 (a)** | Should weapons break or lose durability? | **No — weapons never break or lose durability.** Bloodstains already punish death; weapon breakage slows boss retries, cuts net Mixed income by 21% at `+3`, and adds up to 3.25 h of farming per 5 boss deaths at `+10`. | Closes EC-5 to EC-10 and EC-18 as won't-do. Zero code or schema changes. |
| **EC-13 (b)** | May weapons ever be listed for sale between players? | **No — never list weapons; keep any later auction house materials-only** (the 7 stackable `Catalog.Trades` items). Every non-starter weapon is a one-time, irreplaceable unlock with no random rolls, and reselling forged blades bypasses ~95% of the 35,666+ Essence forge sink. | Zero code or schema changes now (no auction house now; schema stays v4). If ever reversed later, fix `ProfileStore.Migrate` unknown-field preservation plus all 5 weapon rules in Section 3.4 first. |

---

## Shared Essence income baseline

All time-to-upgrade math below uses the verified progression curve in `src/shared/ProgressionRules.luau:9-12,24-27`, the repeatable enemy payouts in `src/shared/WorldDefinitions.luau:377,403,432,466`, the boss payouts in `src/shared/WorldDefinitions.luau:538` and `src/shared/BossRoster.luau:47,52-56`, and the live output of `work/bin/luau/luau.exe tools/sim_level_hours.luau` (matching `outputs/research/asuras-path-development/level-hours.md:34-77`).

### Repeatable income per hour (enemies)

Assume 40 kills per hour of active play (1 kill per 90 s, from `outputs/research/asuras-path-development/economy.md:114-122`; unverified in live play telemetry).

| Farming profile | Per kill | Gross Essence/hr | With excess ore sold at Hermit (+400/hr) | Mixed net after bloodstain loss (-600/hr) |
|---|---|---|---|---|
| **Monks** (100% Corrupt Wandering Monk, `WorldDefinitions.luau:377`) | 45 + 1 ore | **1,800/hr** | 2,200/hr | 1,200/hr |
| **Mixed** (55% Monk / 45% Swordsman, `economy.md:115`) | 60.75 + 1 ore | **2,430/hr** | 2,830/hr | **1,830/hr** |
| **Swordsmen** (100% Cursed Swordsman, `WorldDefinitions.luau:403`) | 80 + 1 ore | **3,200/hr** | 3,600/hr | 2,600/hr |

- **Sparring Phantom** pays 0 Essence and 0 ore (`src/shared/WorldDefinitions.luau:466`, `src/server/Services/WorldService.luau:1221`).
- **Hollow-Bell Warden** pays 60 Essence on repeat kills (`src/shared/WorldDefinitions.luau:432`), plus 1 SpiritIronOre (`src/server/Services/WorldService.luau:1229`).
- **Hermit sell-back** (`src/shared/NarrativeCatalog.luau:45-47`, `src/server/ForgeService.luau:97-112`) pays 10 Essence per SpiritIronOre; selling 40 ore/hr adds up to +400 Essence/hr.
- **Bloodstain loss baseline** (`economy.md:116,123`): 3 deaths/hr, 25% unrecovered (0.75 lost stains/hr), 800 Essence mean purse at death = **-600 Essence/hr** expected sink.

### One-time payouts (never repeatable)

Boss Essence is paid **only on a player's first defeat** of each boss (`src/server/ProfileStore.luau:934-943`, `src/server/ProfileStore.luau:964-970`). The glowing Essence orbs spawned in `src/server/Services/BossArenas.luau:152-160` are cosmetic (`orb:SetAttribute("CosmeticReward", true)` at `:157`).

| One-time source | Essence | Bonus materials | Code reference |
|---|---|---|---|
| Fresh profile start | 500 | none | `src/shared/RPGProfile.luau:14-15` |
| Opening bell errand ("lift") | 205 | +1 SpiritIronOre | `src/shared/QuestRules.luau:22,88-90` |
| 9 Lore memorials | 1,400 | none | `src/shared/NarrativeCatalog.luau:35-43` |
| Hollow-Bell Warden (first defeat) | 400 (+60 body) | +1 gourd charge | `src/shared/WorldDefinitions.luau:441` |
| Grandmaster Shen (first defeat) | 4,000 | +8 ore, +4 shard, +2 core, +1 gem | `src/shared/WorldDefinitions.luau:538`; `src/server/ProfileStore.luau:937-942` |
| Venerable Baize (`1100 * 4`) | 4,400 | +8 ore, +4 shard, +2 core, +1 gem | `src/shared/BossRoster.luau:47,52` |
| Slumbering Titan (`1600 * 4`) | 6,400 | +8 ore, +4 shard, +2 core, +1 gem | `src/shared/BossRoster.luau:47,53` |
| Sovereign Wu (`1250 * 4`) | 5,000 | +8 ore, +4 shard, +2 core, +1 gem | `src/shared/BossRoster.luau:47,54` |
| Twin Sentinels (`1000 * 4`) | 4,000 | +8 ore, +4 shard, +2 core, +1 gem | `src/shared/BossRoster.luau:47,55` |
| Azure Wyrm (`1600 * 4`) | 6,400 | +8 ore, +4 shard, +2 core, +1 gem | `src/shared/BossRoster.luau:47,56` |
| **Total one-time campaign** | **32,705** | **49 ore, 24 shards, 12 cores, 6 gems** | (plus Founders' Kiln cache: +2 shards, +3 ore at `ArsenalCatalog.luau:33`) |

### Key upgrade milestones (`tools/sim_level_hours.luau`)

- **Weapon forge `+0` to `+10`:** 35,666 Essence direct (`ProgressionRules.luau:24-27`), or 40,166 Essence if buying all 10 Starfall Shards and 3 Dragonite Cores from the Hermit (`economy.md:79`). At Mixed gross (2,430/hr), direct forging takes **14.68 hours** (19.49 hours at Mixed net 1,830/hr).
- **Character levels (`floor(150 * n^1.4)`):** L1→5 takes 2,287 Essence (0.94 h Mixed gross); L1→10 takes 13,849 Essence (5.70 h); L1→20 takes 77,931 Essence (32.07 h, or 46.75 h interleaved with `+10` forge). A single level passes 1 hour of farming at **Level 9** on Mixed (3,251 Essence for L9→10 = 1.34 h) and 2 hours at **Level 13** (4,863 Essence = 2.00 h; `level-hours.md:71-76`).

---

## 1. EC-2: Confirm that a bought gem plus the infusion fee (600 + 300 = 900 Essence) is the intended price

### 1.1 What the game does now

Infusing a weapon currently has two separate costs when the player buys the gem from the Wandering Hermit:

1. **Buying a gem at the Wandering Hermit costs 600 Essence** (`src/shared/NarrativeCatalog.luau:46`, executed by `src/server/ForgeService.luau:84-94`):
   > `CrimsonFireGem={Name="Crimson Fire Gem",Price=600,Sell=150},CelestialLightningGem={Name="Celestial Lightning Gem",Price=600,Sell=150},AbyssalVoidGem={Name="Abyssal Void Gem",Price=600,Sell=150},`
2. **Setting that gem into a weapon at Master Smith Gao costs 300 Essence plus 1 gem** (`src/shared/ProgressionRules.luau:8,45-50`, executed by `src/server/ForgeService.luau:36-46`):
   > `Rules.InfusionCost = 300` (`src/shared/ProgressionRules.luau:8`)
   > `p.inventory.Materials[gem]-=1;p.qiEssence-=Rules.InfusionCost;w.Infusion=affinity;return "Infused "..weapon` (`src/shared/ProgressionRules.luau:49`)
3. **Free gems come from Sovereign first defeats** (`src/server/ProfileStore.luau:940-941`):
   > `local gems={"CrimsonFireGem","CelestialLightningGem","AbyssalVoidGem"}`
   > `local gem=gems[(count%3)+1];materials[gem]=(materials[gem] or 0)+1`
   So the **total cost** of an infusion is **900 Essence** if you buy the gem early from the Hermit, and **300 Essence** if you use one of the 6 free gems earned by defeating the six Sovereigns.
4. **What an infusion actually adds in combat** (`src/shared/ProgressionRules.luau:51-56`, `src/simulation/CombatRules.luau:1405-1406,1415,1450-1452,1491,1508`):
   - **Crimson Fire:** Applies a 4-second burn on every damaging hit (`CombatRules.luau:1450-1451`) at `2 * (1 + (Strength - 10) * 0.025)` HP/s — **8 bonus damage per proc at base Strength 10**, rising to 14 damage at Strength 40.
   - **Celestial Lightning:** Adds **+5 posture damage** (scaling with Dexterity up to +8.75 at Dex 40) on every hit **and** blocked hit (`CombatRules.luau:1415,1491`), plus **+0.15 s extra hitstun** on clean hits (`CombatRules.luau:1508`).
   - **Abyssal Void:** Adds **30% guard pierce** (`0.3 * BaseDamage * DamageScale` through a held guard, `CombatRules.luau:1405-1406`) plus `VoidScale` scaling with ArcaneQi (`ProgressionRules.luau:54-55`).
   - An infusion is **permanent** on that weapon until overwritten (`ProgressionRules.luau:47-49`) and never wears out.
5. **UI gap found in the code:** Gao's Forge panel explicitly prints the 300 Essence fee (`src/client/Controllers/DialogueView.luau:134`: `" · "..Progress.InfusionCost.." Essence + 1 gem ("..have.." owned)"`), but the Hermit's Trade panel prints only `"Crimson Fire Gem · 600 Essence"` (`src/client/Controllers/DialogueView.luau:138`). A new player with 600 Essence who buys a gem at the Hermit does not learn about Gao's 300 Essence fee until they walk back to Gao.

### 1.2 Numbers: farming time and delay to the next upgrade

| Option | Bought gem + Gao fee | Boss-dropped gem + Gao fee | Time to earn (Monks 1,800/hr) | Time to earn (Mixed 2,430/hr) | Time to earn (Swordsmen 3,200/hr) | Mixed net (1,830/hr, with stain loss) |
|---|---|---|---|---|---|---|
| **Current (keep 600 + 300)** | **900 Essence** | **300 Essence** | 30.0 min (10.0 min) | **22.2 min** (7.4 min) | 16.9 min (5.6 min) | **29.5 min** (9.8 min) |
| Lower gem to 300 (300 + 300) | 600 Essence | 300 Essence | 20.0 min (10.0 min) | 14.8 min (7.4 min) | 11.3 min (5.6 min) | 19.7 min (9.8 min) |
| Drop Gao fee to 0 (600 + 0) | 600 Essence | 0 Essence | 20.0 min (0 min) | 14.8 min (0 min) | 11.3 min (0 min) | 19.7 min (0 min) |

**How 900 Essence compares to neighbouring early-game upgrades:**

| Neighbouring purchase | Essence cost | Mixed gross time | Power gained | Code reference |
|---|---|---|---|---|
| Last Breath Talisman (single-use) | 400 | 9.9 min | Blocks 1 fatal blow for 30 s | `NarrativeCatalog.luau:47` |
| Jian `+1 → +2` | 707 | 17.5 min | +10% weapon scaling | `ProgressionRules.luau:17,26` |
| **Bought infusion (600 + 300)** | **900** | **22.2 min** | **Permanent burn / stun+posture / 30% guard pierce** | `NarrativeCatalog.luau:46`; `ProgressionRules.luau:8` |
| Level 4 → 5 | 1,044 | 25.8 min | +1 attribute point | `ProgressionRules.luau:12` |
| Cinnabar Guard armour | 1,200 (+3 ore) | 29.6 min | 10% protection, +15 posture | `ArmorRules.luau:28-29` |
| Jian `+2 → +3` | 1,299 | 32.1 min | +10% weapon scaling | `ProgressionRules.luau:17,26` |

- **Effect on time to next upgrade:** Buying a gem early delays the next early milestone (such as Jian `+2 → +3` or Level 5) by **22.2 minutes** (Mixed gross) or **29.5 minutes** (Mixed net) — about 15 mixed enemy kills. Dropping the combined price to 600 saves only **7.4 minutes** of gross farming, but underprices a permanent elemental effect below Jian `+1 → +2` (707 Essence) and barely above a single-use talisman (400 Essence).
- **Mid-game and late-game impact:** Every Sovereign first defeat pays 4,000–6,400 Essence **and** drops 1 free gem (`ProfileStore.luau:940-942`), so post-Sovereign infusions cost only 300 Essence (~7.4 min Mixed, or 5%–7.5% of one boss payout).

### 1.3 Comparable games

- **Dark Souls III** (`https://darksouls3.wiki.fextralife.com/Infusion`): Infusing a weapon at Blacksmith Andre consumes **both** the elemental gem **and** a separate Soul fee (after unlocking the matching Coal). Even when a player buys or farms a gem elsewhere, Andre still charges Souls for the forge work. Overwriting an infusion costs another gem and another Soul fee.
- **Elden Ring** (`https://eldenring.wiki.fextralife.com/Affinities`): Switched to zero-Rune affinity switching at Sites of Grace via reusable Ashes of War and Whetblades, because Elden Ring does not sell consumable infusion gems at merchants. Asura's Path instead uses the Dark Souls III consumable-gem model (with gems sold by the Hermit and dropped by bosses), where a two-part cost (gem + smith labour) is standard.

### 1.4 Recommendation for EC-2

**Recommendation: Confirm and keep 600 (gem) + 300 (infusion fee) = 900 Essence as the intended price, and add a one-line notice in the Hermit's Trade UI telling players that Gao charges 300 Essence to infuse.**

- **Reason:**
  1. **Right power-to-price slot:** 900 Essence (~22 min Mixed) places a permanent combat-changing element right between Jian `+2` (707) and Jian `+3` (1,299), and below Cinnabar Guard armour (1,200).
  2. **Rewards boss kills without walling off early builds:** Players who kill Sovereigns get 6 free gems and pay only Gao's 300 Essence fee; players who want an element before their first Sovereign pay the 600 Essence convenience price to the Hermit.
  3. **Preserves the Hermit sell-back math:** Gems already have a clean 4:1 buy/sell spread (`Price=600, Sell=150` in `NarrativeCatalog.luau:46`, verified by `tools/test_merchant_sell.luau:66-79`). Lowering gem price to 300 would also force revisiting `Sell` and auction price bands.
- **Risks and cost:**
  - **Main risk:** Surprise at Gao's anvil if a player spends their last 600 Essence on a gem and finds they still need 300 Essence to infuse. The 1-line Trade panel note removes this surprise completely.
  - **Cost:** Zero balance churn, zero schema change, 1 line of optional UI copy.
- **Exact code or data changes needed:**
  - `src/shared/NarrativeCatalog.luau:46`: **No change** (keep `Price=600, Sell=150`).
  - `src/shared/ProgressionRules.luau:8`: **No change** (keep `Rules.InfusionCost = 300`).
  - `src/client/Controllers/DialogueView.luau:138` (optional clarity fix): Append a short note under the Trade section (or next to gem names) stating `"Gems are set into a blade at Master Smith Gao for " .. Progress.InfusionCost .. " Essence."`
- **Tests that should prove it:**
  - Extend `tools/test_economy_slice.luau` with a table test over `{"CrimsonFire", "CelestialLightning", "AbyssalVoid"}` asserting that `Catalog.Trades[Progress.Infusions[affinity]].Price + Progress.InfusionCost == 900`, and that buying a gem (`qiEssence -= 600`) then calling `Progress.infuse(profile, "Jian", affinity)` debits exactly 900 Essence total and leaves 0 gems.

---

## 2. EC-3: Decide whether the bloodstain should also hold the banked purse

### 2.1 What the game does now

Today, **100% of the player's Essence — both the saved profile purse (`souls.essence` / `qiEssence`) and the in-memory `Session.Unbanked` counter — drops into a single bloodstain on death.**

1. **Death handler in `src/server/ProfileStore.luau:842-867` (`Store.RecordDeath`):**
   > `-- Death: unbanked session essence joins the carried total, all of it drops into a new bloodstain,`
   > `-- and any previous unrecovered bloodstain is destroyed. Returns the essence now in the stain.` (`:842-843`)
   > `dropped = math.min(MAX_SAFE_INTEGER, souls.essence + unbanked)` (`:852`)
   > `souls.essence = 0` (`:853`)
   > `souls.world.bloodstain = if dropped > 0 then { ..., essence = dropped, death = souls.deaths } else nil` (`:854-863`)
2. **Recovery in `src/server/ProfileStore.luau:869-885` (`Store.RecoverBloodstain`):** Touching the bloodstain (`src/server/Services/WorldService.luau:617-654`, 0.6 s hold prompt) returns 100% of `stain.essence` once and clears the stain. Dying a second time before recovering destroys the old stain (`WorldService.luau:665-666`). Duels are exempt (`WorldService.luau:1215`).
3. **Crucial technical finding — `Session.Unbanked` is NOT a safe bank, it is a 20-second DataStore write buffer:**
   - Mob kills add Essence to `killer.Unbanked` (`src/server/Services/WorldService.luau:1231`).
   - Every **20 seconds**, the server automatically flushes `s.Unbanked` into `p.souls.essence` (`src/server/Services/WorldService.luau:82`: `local FLUSH_INTERVAL = 20`; `:322-337`; `:1464-1466`: `if clock - s.LastFlush >= FLUSH_INTERVAL then flush(s) end`) — even while the player is deep in a dungeon or mid-fight, far from any altar.
   - `flush(s)` also fires on resting (`:741`), levelling (`:793`), boss victory (`:1005`), miniboss reward (`:1185`), opening any NPC dialogue (`DialogueService.luau:47`, `DialogueActions.luau:31`), and leaving (`:1478`).
   - One-time rewards — Lore (`ProgressionRules.luau:62`), Bell errand (`QuestRules.luau:88`), Warden (`ProfileStore.luau:968`), Sovereigns (`ProfileStore.luau:942`), and Hermit sell-back (`ForgeService.luau:108`) — write straight into `qiEssence` / `souls.essence` and never pass through `Session.Unbanked`.
4. **Misleading HUD wording found in the code:** `src/client/Controllers/InterfaceController.luau:791-793` reads both attributes and displays them as two separate numbers:
   > `local carried = tonumber(player:GetAttribute("AsuraUnbanked")) or 0`
   > `local banked = tonumber(player:GetAttribute("AsuraEssence")) or 0`
   > `setText(essence, if carried > 0 then string.format("%d ESSENCE  +%d carried", banked, carried) else string.format("%d ESSENCE", banked))`
   By contrast, `src/client/Controllers/ObjectiveController.luau:111` already adds them into one total, and `src/shared/TutorialRules.luau:40-41` explicitly tells the player the real rule:
   > `"Essence you carry is dropped where you fall. Return to your bloodstain to reclaim it; fall again first and it is lost. Spend Essence at an altar to keep it safe. The courtyard beyond is not training."`
   Lore VI (`src/shared/NarrativeCatalog.luau:41`) states the same rule. Because `AsuraUnbanked` silently merges into `AsuraEssence` every 20 seconds and **both** drop on death, showing `"%d ESSENCE  +%d carried"` falsely suggests the left number is safely banked.

### 2.2 Numbers: what each choice does to Essence/hr and time to next upgrade

| Option | Expected death loss/hr (Mixed, 3 deaths/hr, 25% unrecovered) | Mixed net Essence/hr | Jian `+1→+2` (707) | Level `9→10` (3,251) | Full `+0→+10` forge (35,666) | Worst-case double-death while saving for `+10` (7,905) |
|---|---|---|---|---|---|---|
| **A. Current: bloodstain holds full purse (`souls.essence + unbanked`)** | **-600/hr** (mean purse 800, `economy.md:123`) | **1,830/hr** (-24.7% vs gross) | 23.2 min (+5.7 min vs gross) | 1.78 h (+26 min vs gross) | 19.49 h (+4.81 h vs gross) | Loses 7,905 Essence (3.25 h gross) |
| **B1. Drop `unbanked` only (no flush change)** | **~-10/hr** (78% of deaths drop 0; mean drop 13.5) | **2,420/hr** (-0.4% vs gross) | 17.5 min (+0.1 min) | 1.34 h (+0.3 min) | 14.74 h (+0.06 h) | Loses 0–80 Essence (boss deaths drop 0) |
| **B2. Drop `unbanked` only + redesign to altar-only banking** | **~-100 to -200/hr** (players bank every 2–5 min; estimate) | **~2,230–2,330/hr** | ~18–19 min | ~1.40–1.46 h | ~15.3–16.0 h | Loses 1 short run (~200–400 Essence); boss deaths drop ~0 |
| **C. Drop 50% of purse into stain (hybrid)** | **-300/hr** | **2,130/hr** (-12.3% vs gross) | 19.9 min (+2.4 min) | 1.53 h (+11 min) | 16.74 h (+2.06 h) | Loses 3,952 Essence (1.63 h gross) |

Why **Option B1** fails mathematically: at 40 kills/hr (1 kill every 90 s), a 20-second flush window means `Session.Unbanked` is empty for **70 out of every 90 seconds (77.8% of the time)**, and holds a single kill (45–80 Essence) for the remaining 20 seconds. Inside a boss arena, where no mobs die, `Session.Unbanked` is **always 0**. Exempting `souls.essence` without redesigning flushing destroys the bloodstain mechanic completely.

Why **Option B2** (altar-only banking) creates new problems:
1. Holding unbanked Essence only in server memory risks wiping a player's whole dungeon run on a disconnect or crash; saving it durably requires a new persistent profile field (schema work).
2. Because players can rest at altars freely, they would bank every few minutes and enter every boss fight with 0 Essence at risk, removing the game's primary organic Essence sink (important for controlling inflation once the auction house opens) and removing the core soulslike risk-reward decision ("push to the next altar or turn back and spend?").

### 2.3 Comparable games

- **Dark Souls & Elden Ring** (`https://eldenring.wiki.fextralife.com/Runes`): There is **no bank account**. 100% of held Souls/Runes drop into one bloodstain where you died, including inside boss arenas. One recovery run returns 100%; a second death erases the old stain permanently. The only way to protect currency is to **spend it** at a Bonfire/Site of Grace or hold consumable Golden Rune items. This exact rule is also in `arpg-genre-practice` (`genre-research.md`, G3 02:53: *"One recovery run per death, then it is lost"*).
- **Sekiro: Shadows Die Twice** (`https://sekiroshadowsdietwice.wiki.fextralife.com/Resurrection`, `https://sekiroshadowsdietwice.wiki.fextralife.com/Sen`): Removes the bloodstain recovery run altogether and instead **permanently deletes 50% of held Sen and 50% of current-bar skill XP on every true death** (unless random Unseen Aid triggers). To let players save up for large purchases, Sekiro sells **Coin Purses** at merchants for a **10% fee** (buy a 100-Sen purse for 110 Sen; it survives death until cracked open). Notice that even Sekiro does **not** give players a free bank — keeping money safe costs a 10% sink.

### 2.4 Recommendation for EC-3

**Recommendation: Yes — keep the bloodstain holding the entire purse (`souls.essence + unbanked`), matching Dark Souls and Elden Ring. Fix the HUD so it stops displaying a fake "banked vs +carried" split.**

- **Reason:**
  1. **Matches the game's written promise and genre contract:** `TutorialRules.luau:40-41`, Lore VI (`NarrativeCatalog.luau:41`), and `arpg-genre-practice` (V5, G3) all teach "spend Essence at an altar to keep it safe; everything you carry drops on death; one run to recover it."
  2. **Asura's Path already gives fair recovery tools:** Players can summon Lady Lin to level up at **any** kindled altar (`DialogueService.luau:72-79`), get a live route marker straight to their bloodstain (`Objectives.luau:230-246`), can buy a Last Breath Talisman (400 Essence) to survive a fatal hit on recovery runs (`LootService.luau:78-112`), and never drop Essence in Colosseum duels (`WorldService.luau:1215`).
  3. **Preserves the main Essence sink without a schema change:** Keeping full-purse drop retains the ~600 Essence/hr organic sink (especially valuable if broken weapons are cut under EC-13) and leaves `ProfileStore.RecordDeath` and all 5 existing bloodstain test suites intact.
- **Risks and mitigations:**
  - **Risk 1 — Late-game saving pain:** Saving 3,600 Essence (Iron Oath armour) or 6,750–7,905 Essence (`+9`/`+10` weapon) means carrying 1.5–3.3 hours of farming on your body. *Mitigation:* Sovereign first defeats drop 4,000–6,400 Essence in a single burst right after the fight ends, covering late-game upgrades without long risky carries. If live play telemetry later shows players quitting after losing 5,000+ Essence stains, add a **Sekiro-style Essence Pouch** at the Hermit (buy for 1,100 Essence, crack open for 1,000 Essence — a 10% banking fee) rather than removing bloodstain risk.
  - **Risk 2 — Real-money Robux bundles:** `ShopCatalog.luau:222-248` still contains legacy `Cash_Small/Medium/Large` bundles that grant `qiEssence` (`ShopService.luau:110`). Never enable paid Essence bundles (`Config.Features.PaidPurchases` / GEN-27): letting a player lose Robux-purchased Essence in a bloodstain would violate player trust and `arpg-genre-practice` (V5).
  - **Risk 3 — Auction house death-vault abuse:** As flagged in `auction-house-design.md:309`, players may try listing junk or opening buy holds to hide Essence from death. Keeping the 2% non-refundable listing deposit, 5% sale fee, and strict Hermit price bands (`auction-house-design.md:312`) prevents free vaulting.
- **Exact code or data changes needed:**
  - `src/server/ProfileStore.luau:844-867`: **No change** (keep `dropped = math.min(MAX_SAFE_INTEGER, souls.essence + unbanked)`).
  - `src/client/Controllers/InterfaceController.luau:790-794`: Change the HUD text from `"%d ESSENCE  +%d carried"` to the combined total `string.format("%d ESSENCE", banked + carried)` (matching `src/client/Controllers/ObjectiveController.luau:111`), so players see one honest carried balance and never mistake the persisted portion for a safe bank.
- **Tests that should prove it:**
  - Keep all 5 existing bloodstain suites passing (`tools/test_progression_and_lore.luau:103-106`, `tools/test_asura_stage3.luau:68-90`, `tools/test_campaign_ledger.luau:108-118`, `tools/test_live_world_mechanics.luau:120-129`, `tools/test_recovery_lifecycle.luau:118-129`).
  - Add one assertion in `tools/test_progression_and_lore.luau` verifying that `RecordDeath` with both `qiEssence > 0` and `unbanked > 0` drops the exact sum, leaves `qiEssence == 0`, and recovers the exact sum once via `RecoverBloodstain`.

---

## 3. EC-13: Broken weapons and weapon auctions

**Already decided (not re-decided here):** There is no auction house now and no profile schema bump. If an auction house is built later, it will live in an optional `market` field under schema version 4 behind a `Features.AuctionHouse` flag that stays `false`, and `ProfileStore.Migrate` (`src/server/ProfileStore.luau:657`, calling `ProfileSchema.Migrate` at `src/shared/ProfileSchema.luau:225-290`) must first be fixed to keep fields it does not recognise. The full auction and schema research is in `outputs/research/asuras-path-development/auction-and-schema-research.md`.

This section decides only:
- **(a)** whether weapons can break or lose durability, and
- **(b)** whether weapons may ever be listed for sale between players — and if that is ever allowed later, what rules the auction design must obey.

### 3.1 What the game does now

#### (a) Weapon durability and breakage
Today, **weapons never lose durability, never break, and have no repair system.**

1. **Zero durability code in `src/`:** Searching every `.luau` file under `src/` for `durability`, `repair`, or `auction` returns no weapon-wear system. The only match for `durability` is a comment about ranked match logs (`src/server/Services/ColosseumService.luau:452`: `-- Ranked durability (match journal + participant inbox)`).
2. **Weapon save shape has only `Level` and `Infusion`:** `src/shared/RPGInventory.luau:24-25` builds every saved weapon from just two fields:
   > `i.Weapons[id]={Level=if Inventory.integer(w.Level,0,10) then w.Level else 0,`
   > ` Infusion=if type(w.Infusion)=="string" and Rules.Infusions[w.Infusion] then w.Infusion else nil}`
   `Inventory.validate` (`src/shared/RPGInventory.luau:51-54`) validates only those fields. Any `Broken` or durability field added to a profile today would be dropped on the next `ProfileStore.Transaction`, because every write runs `self.schema.Migrate(old.profile, id)` (`src/server/ProfileStore.luau:657`).
3. **Boss-death repair was only a proposal:** `outputs/research/asuras-path-development/economy.md:146-159` proposed adding a one-bit `Broken` flag set on boss death (halving the weapon's forge bonus to `floor(Level/2)` until repaired at Gao for `max(100, floor(0.2 * upgradeCost(Level - 1)))` Essence). None of backlog rows EC-5 through EC-10 or EC-18 have been implemented.

#### (b) Weapons and player-to-player trade
Today, **there is no player-to-player trade, no weapon selling, and no repeatable weapon drop.** Every weapon in a player's arsenal is a fixed, unique unlock:

1. **Only 12 player weapons exist, with zero random stats:** `src/simulation/WeaponSchema.luau:120,572-583` and `src/simulation/WeaponExpansion.luau:26-49` define 12 authored weapons with fixed move tables and zero random rolls, perks, or quality tiers. Every `+5 CrimsonFire Odachi` is identical to every other `+5 CrimsonFire Odachi`.
2. **At most one copy per weapon ID:** `p.inventory.Weapons` is a map keyed by weapon ID (`src/shared/RPGInventory.luau:18,22-27`), not an instance list with serial numbers. A player cannot hold two copies of the same weapon.
3. **Two starters are mandatory and cannot leave a profile:** `src/shared/RPGInventory.luau:59` rejects any profile missing `Unarmed` or `Jian`:
   > `return i.Weapons.Unarmed~=nil and i.Weapons.Jian~=nil`
   And `src/shared/RPGProfile.luau:57` rejects any profile whose equipped `MainWeapon` or `OffWeapon` is not owned.
4. **All 10 non-starter weapons come from one-time, irreplaceable sources:**
   - **3 Remembrance-only Sovereign weapons:** `PrayerOfTheDefiled` (Grandmaster Shen), `CalamityBoneCleaver` (Demonic Chimera), and `HeavenPiercingGuandao` (Twin Sentinels) (`src/shared/ArsenalCatalog.luau:11,13,21`). Boss remembrances are granted once (`src/simulation/ArsenalInventory.luau:30-34`), and forging sets `i.spentRemembrances[r.Boss]=true` (`:96`), which permanently locks the recipe (`if i.spentRemembrances[r.Boss]==true then return "Spent" end`, `:41`).
   - **3 Cache-only weapons:** `Dao` (`PagodaRafters`), `TwinDaggers` (`PagodaRafters`), and `Guandao` (`SealedMausoleum`) (`src/shared/ArsenalCatalog.luau:30-31`). Caches can only be claimed once (`if i.caches[cacheId] then return false,"Cache already discovered" end`, `src/simulation/ArsenalInventory.luau:102`).
   - **4 Dual-source weapons** (1 one-time cache + 1 one-time remembrance): `ChainScythe`, `Odachi`, `WarFan`, and `Catalyst` (`src/shared/ArsenalCatalog.luau:15,17,19,23,29,31,34-35`). Still non-repeatable — and `WarFan` and `Catalyst` sit in Sanctuary caches (`:34-35`) reachable on a fresh account with zero combat.
5. **Two persistence traps block safe weapon removal today:**
   - **Resurrection / duplication trap (`src/server/ProfileBridge.luau:28-34`):** Right after a transaction mutates a profile, `Store.Transaction` calls `Bridge.reconcile(candidate, baseline)` (`src/server/ProfileStore.luau:668`):
     > `for id,owned in i.weapons do`
     > ` if owned then`
     > `  if not p.inventory.Weapons[id] then p.inventory.Weapons[id]={Level=0} end`
     If a trade removes `p.inventory.Weapons[id]` without also clearing `p.souls.inventory.weapons[id]` and `p.souls.inventory.reinforcement[id]`, `Bridge.reconcile` immediately re-creates a `+0` copy in the seller's inventory — duplicating the weapon on save.
   - **Mastery validation crash (`src/shared/RPGProfile.luau:68`):**
     > `for id,xp in p.weaponMastery do if not p.inventory.Weapons[id] or not I.integer(xp,0,9007199254740991) then return false,"Invalid mastery" end end`
     Any seller who ever landed a kill with a weapon has `weaponMastery[id] > 0`. Removing that weapon fails profile validation unless mastery is cleared (destroying earned rank progress) or the rule is changed.
6. **Only the 7 stackable `Catalog.Trades` materials are fungible:** `SpiritIronOre`, `StarfallShard`, `DragoniteCore`, the 3 elemental gems, and `LastBreathTalisman` (`src/shared/NarrativeCatalog.luau:45-47`, bought and sold at the Hermit in `src/server/ForgeService.luau:84-112`).

### 3.2 Numbers: repair drag and weapon-auction sink bypass

#### (a) What broken weapons (`economy.md:146-159`) cost the player

Using `ProgressionRules.upgradeCost` (`floor(250 * (tier + 1)^1.5)`, `src/shared/ProgressionRules.luau:26`), `forge = 1 + 0.1 * tier` (`:17`), and the proposed repair price `max(100, floor(0.2 * upgradeCost(Level - 1)))` (`economy.md:156`):

| Weapon tier | Forge scaling while unbroken → broken (`floor(L/2)`) | Damage scaling loss | Repair cost (Essence) | Farming time per repair (Mixed gross 2,430/hr) | Farming time per repair (Mixed net 1,830/hr) | 5 boss deaths while learning a Sovereign (Mixed gross) |
|---|---|---|---:|---:|---:|---:|
| `+1` | `1.10x` → `1.00x` (`+0`) | -9.1% | 100 | 2.5 min | 3.3 min | 500 Essence (12.3 min) |
| `+3` | `1.30x` → `1.10x` (`+1`) | -15.4% | 259 | 6.4 min | 8.5 min | 1,295 Essence (32.0 min) |
| `+5` | `1.50x` → `1.20x` (`+2`) | -20.0% | 559 | 13.8 min | 18.3 min | 2,795 Essence (69.0 min) |
| `+8` | `1.80x` → `1.40x` (`+4`) | -22.2% | 1,131 | 27.9 min | 37.1 min | 5,655 Essence (**2.33 h**) |
| `+10` | `2.00x` → `1.50x` (`+5`) | -25.0% | 1,581 | 39.0 min | 51.8 min | 7,905 Essence (**3.25 h**) |

**Effect on time to the next upgrade** (using `economy.md:117,124` assumption of 1.5 boss deaths/hr; unverified in live play):

| Scenario | Net Mixed Essence/hr | Level `9 → 10` (3,251) | Full `+0 → +10` forge (35,666) | Level `1 → 20` + `+10` forge (113,597, `level-hours.md:55`) |
|---|---:|---:|---:|---:|
| Gross farming (no death loss) | 2,430/hr | 1.34 h | 14.68 h | 46.75 h |
| **Current: bloodstain loss only (`-600/hr`)** | **1,830/hr** | **1.78 h** | **19.49 h** | **62.07 h** |
| Proposed `+3` repair on top (`-600 - 390/hr`) | 1,440/hr (-21.3%) | 2.26 h (+29 min) | 24.77 h (+5.28 h) | 78.89 h (+16.82 h) |
| Proposed `+8` repair at 1.5 boss deaths/hr (`-600 - 1,697/hr`) | **133/hr** (-92.7%) | 24.4 h | 268.2 h | effectively stalled |

Two numbers stand out:
1. Even at `+3`, adding repair on top of bloodstain loss cuts net Mixed income by **21.3%** (from 1,830/hr to 1,440/hr) and pushes the Level 20 + `+10` journey out by **+16.8 hours** on a curve that already takes over 1 hour per level by Level 9 and 2 hours per level by Level 13 (`level-hours.md:75`).
2. At `+8` to `+10`, **5 attempts on a hard Sovereign** cost 5,655–7,905 Essence in repairs alone (2.33–3.25 hours of Mixed gross farming — equal to forging `+9 → +10` all over again), and force the player to leave the boss gate and walk back to Gao in the Sanctuary after every death. That breaks the soulslike rule of fast, low-friction boss retries (`genre-research.md:159`, G4 11:54).

#### (b) What weapon auctions do to Essence sinks and progression

| Forged weapon traded | Sunk Essence inside weapon (forge + bought mats + infusion) | Hours of Mixed gross farming skipped by buyer | Essence destroyed if 2 players each forge their own | Essence destroyed if Player A resells to Player B at 70% of sunk cost (5% fee + 2% deposit) | Sink lost per resale |
|---|---:|---:|---:|---:|---:|
| `+5` infused blade | 7,591–8,191 | 3.1–3.4 h | 15,182–16,382 | ~372–401 (on resale) | **~95%** |
| `+10` infused blade | 35,966–41,066 | 14.8–16.9 h | 71,932–82,132 | ~1,762–2,012 (on resale) | **~95%** |

Because weapons never leave the economy (no breakage, no binding), a single `+10` weapon passed through 5 buyers collects only ~5%–7% in auction fees per handoff instead of destroying **143,864+ Essence**, **40 Starfall Shards**, and **12 Dragonite Cores** across those 4 later buyers. At the same time, a fresh account starts with 500 Essence (`src/shared/RPGProfile.luau:15`) and can grab `WarFan` and `Catalyst` from Sanctuary caches (`src/shared/ArsenalCatalog.luau:34-35`) with zero kills, creating a free weapon-farming loop for throwaway alts if weapons could be sold.

### 3.3 Comparable games

- **Dark Souls III** (`https://darksouls3.wiki.fextralife.com/Durability`): Kept weapon durability on paper, but resting at any bonfire automatically repairs all unbroken gear. Players almost never visit Blacksmith Andre for repairs unless they spam specific brittle weapon arts. Even FromSoftware reduced durability to near-zero friction in DS3.
- **Elden Ring** (`https://eldenring.wiki.fextralife.com/Player+Trade`) and **Sekiro: Shadows Die Twice**: FromSoftware removed weapon durability and repair completely in both games. There is no auction house. In Elden Ring, co-op players may drop weapons on the ground, **but the game strictly blocks a recipient from seeing or picking up any weapon upgraded higher than the highest weapon tier that player has already forged themselves** — specifically to prevent skipping the smithing ladder.
- **Path of Exile** (`https://www.pathofexile.com/forum/view-thread/2025870`): Has **no weapon durability** at all. Grinding Gear Games' 2017 Trade Manifesto explains why they refused to build an automated auction house even in a loot-roll ARPG: frictionless gear trading lets players buy end-game power instead of earning it, collapsing the core loop. And Path of Exile only has item trade at all because gear has thousands of random modifier rolls — something Asura's Path does not have.
- **Diablo III** (`https://news.blizzard.com/en-us/diablo3/10974978/diablo-iii-auction-house-update`) and **Diablo IV** (`https://maxroll.gg/d4/resources/trading`):
  - Blizzard permanently shut down both the Gold and Real-Money Auction Houses in Diablo III on 18 March 2014 because buying gear on the market undermined the core loop of killing monsters for loot.
  - Diablo IV keeps a gold-sink durability penalty (10% durability lost per death, repaired at the Blacksmith with gold — unverified exact gold formula here), because Diablo IV has **no bloodstain currency loss on death**. Even with player trading restored in Diablo IV, **any item that is upgraded, Enchanted, Tempered, or Masterworked becomes permanently Account Bound**, and top-tier **Mythic Uniques** are always Account Bound.

### 3.4 Recommendation for EC-13

#### Decision (a): Broken weapons and durability

**Recommendation: No — weapons should never break or lose durability. Cut the broken-weapon and repair proposal completely.**

- **Reason:**
  1. **Death already has a sharp, fair sink:** Under EC-3, dying already puts 100% of carried Essence at risk in a bloodstain (~`-600 Essence/hr` expected sink). Diablo IV needs death durability only because it has no bloodstain; Dark Souls III auto-repaired at bonfires and Sekiro and Elden Ring deleted durability outright.
  2. **Protects fast boss retries:** Boss learning in a soulslike depends on rapid retries (`genre-research.md:159`). Forcing a player to leave a boss arena, walk back to Gao, and farm 1,131–1,581 Essence per death (`+8` to `+10`) turns learning a Sovereign into a chore.
  3. **Respects the steep progression curve:** `level-hours.md:71-82` shows that character levels already pass 1 hour/level at Level 9 and 2 hours/level at Level 13 before any death losses. Adding another 21%+ Essence drain makes progression feel punishing rather than earned.
  4. **Zero schema and maintenance cost:** Closes backlog rows EC-5, EC-6, EC-7, EC-8, EC-9, EC-10, and EC-18 as won't-do without adding a `Broken` field to `RPGInventory` or hooking boss death in `WorldService`.
- **Risks and cost:**
  - **Risk:** If live play telemetry later shows players hoarding excess Essence at end-game with nothing to spend it on, we gave up one optional late-game Essence sink (~390/hr). *Mitigation:* Spend sinks that feel good — consumables (Last Breath Talismans, future Sekiro-style Essence Pouches with a 10% fee), cosmetics, or new armour/weapon upgrades — outperform punishment taxes like repair bills.
  - **Cost:** Zero code, zero schema work, zero new tests to maintain.

#### Decision (b): Weapon auctions between players

**Recommendation: No — never allow weapons to be listed or sold between players. When an auction house is eventually built later (under schema version 4 with optional `market` behind `Features.AuctionHouse`, after fixing `ProfileStore.Migrate`), keep it strictly materials-only (the 7 stackable `Catalog.Trades` items).**

- **Reason:**
  1. **Weapons are one-time campaign milestones, not loot drops:** Every non-starter weapon in `ArsenalCatalog.luau:8-36` is a unique, fixed-stat reward from a one-time cache or Sovereign remembrance (`ArsenalInventory.luau:41,96,102`). Selling a cache-only or remembrance-only weapon permanently locks the seller out of ever earning it again, while letting the buyer skip the boss or exploration that unlocks it.
  2. **Zero item variety means no real gear market:** Because weapons have no random affixes or rolls (`WeaponSchema.luau:572-583`, `RPGInventory.luau:24-25`), there is nothing to compare or hunt on a market — only discounted second-hand upgrades.
  3. **Protects the core Essence sink:** Reselling `+10` infused weapons lets buyers skip 35,966–41,066 Essence and 13 rare materials per blade while paying only ~5%–7% in auction fees, collapsing the forge sink by ~95% per resale.
  4. **Eliminates the hardest duplication bugs by construction:** Materials-only trading never triggers the `ProfileBridge.reconcile` weapon-resurrection bug (`src/server/ProfileBridge.luau:28-34`), the `RPG.validate` mastery-crash bug (`src/shared/RPGProfile.luau:68`), or starter/equipped-weapon removal edge cases (`src/shared/RPGInventory.luau:59`, `src/shared/RPGProfile.luau:57`).

- **Risks and cost:**
  - **Risk:** As noted in `auction-and-schema-research.md:38,114`, a materials-only auction house has less excitement than a gear-trading game because the Hermit already sells unlimited materials at fixed prices (`src/shared/NarrativeCatalog.luau:45-47`). *Mitigation:* If player trading is built later, give players a real tradable supply of **rare boss-drop crafting materials or cosmetic scrolls** (fungible, stackable items the Hermit does not sell) rather than turning unique campaign weapons into tradable goods.
  - **Cost:** Zero code or schema changes now.

#### Mandatory rules if weapon trading is EVER reversed later

If a future version of Asura's Path adds repeatable weapon drops or crafted variants and chooses to allow weapon listings inside the later schema-v4 `market` auction house, **all six prerequisites below must hold before `Features.AuctionHouse` is turned on:**

1. **Preserve unknown fields in `ProfileStore.Migrate` first (already decided):** Before shipping any optional `market` field under schema v4, fix `ProfileSchema.Migrate` (`src/shared/ProfileSchema.luau:225-290`, called at `src/server/ProfileStore.luau:657`) so unknown top-level fields survive migration intact instead of being stripped on save. Keep `Features.AuctionHouse = false` until every running server carries both the unknown-field fix and `market` handling.
2. **Unique weapons & starters:**
   - Never allow listing `Unarmed`, `Jian` (`src/shared/RPGInventory.luau:59`), or any currently equipped `MainWeapon` / `OffWeapon` (`src/shared/RPGProfile.luau:57`).
   - Either keep one-time Sovereign remembrance and cache weapons **permanently Account Bound** (only allowing future repeatable/crafted weapon variants to be listed), or add a repeatable re-acquisition path before allowing them to leave a profile.
   - Because `p.inventory.Weapons` allows only one copy per weapon ID (`src/shared/RPGInventory.luau:22-27`), refuse a buyer who already owns `item.id` (or holds an active buy hold for `item.id`) **both** at hold time and again inside the delivery `Transaction` — rolling back to a refund if the buyer acquired the weapon mid-flight.
3. **Forge levels (Elden Ring / Diablo IV guard):**
   - Either bind weapons once reinforced above `+0` (the Diablo IV rule: forged/infused gear is Account Bound, only `+0` base weapons trade), **or** enforce the Elden Ring rule: a buyer can only purchase a `+N` weapon if their own profile already owns a weapon of tier `>= N` (or resets `Level` to `0` on transfer). Never let a fresh player buy a `+10` weapon to skip the forge ladder.
4. **Infusions:**
   - Either strip `w.Infusion` on transfer (so the buyer must still pay Gao's 300 Essence + 1 gem) or treat any infused weapon as Account Bound (matching Diablo IV's Enchant/Temper lock). If an infusion is allowed to transfer intact, verify `Rules.Infusions[item.infusion]` (`src/shared/ProgressionRules.luau:4,6`) at list, hold, and delivery time and include the 900 Essence infusion value in the minimum price floor.
5. **Essence sinks & anti-laundering:**
   - Enforce a server-side minimum price floor on any forged/infused weapon (for example, at least 50% of total sunk forge + material + infusion Essence) plus a higher transfer tax (e.g., 10%–15% sale fee plus 2% non-refundable listing deposit) so reselling forged blades cannot undercut Gao's forge sink or launder Essence between alts.
   - Gate weapon trading behind a meaningful progression milestone (e.g., Grandmaster Shen defeated, `p.defeatedBosses.GrandmasterShen == true`, not just the Hollow-Bell Warden) so fresh accounts cannot farm Sanctuary caches (`WarFan`, `Catalyst`) for free market inventory.
6. **Duplication safety (repo-specific invariants):**
   - **Fix `Bridge.reconcile` resurrection (`src/server/ProfileBridge.luau:28-34`):** When moving a weapon into `p.market.escrow[listingId]` inside `Store.Transaction` (`src/server/ProfileStore.luau:647-668`), clear `p.inventory.Weapons[id]`, `p.souls.inventory.weapons[id]`, and `p.souls.inventory.reinforcement[id]` in the same `UpdateAsync` callback so `Bridge.reconcile` cannot re-create a `+0` copy.
   - **Handle `weaponMastery` (`src/shared/RPGProfile.luau:68`):** Relax `RPG.validate` to allow preserved mastery XP for known `WeaponSchema.Weapons[id]` entries even when temporarily unowned (so selling a weapon does not crash validation or wipe earned mastery), or explicitly clear `p.weaponMastery[id]` in the same transaction with a clear seller warning.
   - **Mint a unique `listingId` (`HttpService:GenerateGUID(false)`)** as the escrowed weapon's transfer serial, move the weapon out of `p.inventory.Weapons` into `p.market.escrow[listingId]` in Phase 1 before creating `"L_" .. listingId`, and gate every delivery/return on atomic `p.market.receipts[reqId]` inside the same `UpdateAsync` (`auction-house-design.md:108-115,294-303`).

#### Exact code or data changes needed

- **Now (under the recommended "No / No" decision):**
  - `src/shared/RPGInventory.luau`, `src/shared/ProgressionRules.luau`, `src/server/ForgeService.luau`, `src/server/Services/WorldService.luau`, `src/shared/ForgeQuote.luau`: **No change.** Close backlog rows EC-5, EC-6, EC-7, EC-8, EC-9, EC-10, and EC-18 in `IMPLEMENTATION-BACKLOG.md` as won't-do.
  - `src/shared/ProfileSchema.luau:52`: **No change** (keep `CURRENT_SCHEMA_VERSION = 4`).
  - `src/shared/Config.luau:33-36`: **No change now** (no auction house now).
- **Only when an auction house is built later (materials-only under v4):**
  - `src/shared/ProfileSchema.luau:225-290` (invoked by `src/server/ProfileStore.luau:657`): Update `Migrate` first to preserve unknown top-level fields (rather than dropping everything absent from `ProfileSchema.Default`) before any server ever writes an optional `market` table under version 4.
  - `src/shared/Config.luau:33-36` and `src/shared/ConfigValidator.luau:107-109`: Add `Features.AuctionHouse = false` and keep it off until all servers carry the `Migrate` fix and `market` handling.
  - Keep the tradable allowlist restricted to the 7 keys in `Catalog.Trades` (`src/shared/NarrativeCatalog.luau:45-47`) — do not wire `Weapons` into `AuctionService`.

#### Tests that should prove it

- **Now (proving no breakage and no weapon-removal regressions):**
  - Keep existing progression, arsenal, and persistence suites passing: `tools/test_progression_and_lore.luau` (`upgradeCost`, `infuse`, `RPGInventory` validation), `tools/test_arsenal_codex.luau` (one-time caches and remembrances), `tools/test_economy_slice.luau`, `tools/test_merchant_sell.luau`, `tools/test_transaction_semantics.luau`, and `tools/test_persistence_migration.luau`.
  - Confirm in `tools/test_merchant_sell.luau` that `Forge.Sell` refuses every weapon ID in `WeaponSchema.WeaponKeys` (only `Catalog.Trades` items are accepted).
- **When the later materials-only auction house is built (schema v4):**
  - Add a migration round-trip test in `tools/test_persistence_migration.luau` proving `ProfileSchema.Migrate` preserves an unknown top-level field (and later a non-empty `market` table) under `schemaVersion == 4` without stripping or failing validation.
  - Add `tools/test_auction_model.luau` (backlog row EC-14) verifying that listing any weapon ID (`Jian`, `Odachi`, `PrayerOfTheDefiled`, etc.) is refused with zero state change, and that Essence and material conservation invariants hold across duplicate `requestId`s, concurrent buyers, and crash recovery.
  - If weapon listings are ever enabled in a future release, add targeted regression tests proving: (1) `Bridge.reconcile` (`src/server/ProfileBridge.luau:28-34`) does not resurrect an escrowed weapon, (2) `RPG.validate` (`src/shared/RPGProfile.luau:68`) handles `weaponMastery` cleanly, (3) `Unarmed`, `Jian`, equipped weapons, and already-owned target weapon IDs are refused at both hold and delivery, and (4) forge-level / binding / minimum-price-floor rules cannot be bypassed.



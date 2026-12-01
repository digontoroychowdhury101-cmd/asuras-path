# Level hours measurement (GEN-12)

Measurement for backlog row GEN-12 (`outputs/research/asuras-path-development/genre-research.md:154`): how many hours of play each character level costs under the current progression curve, before any economy decision is made.

## Command

```powershell
work/bin/luau/luau.exe tools/sim_level_hours.luau
```

`tools/sim_level_hours.luau` requires `src/shared/ProgressionRules.luau` directly (`tools/sim_level_hours.luau:4`) because `ProgressionRules.luau` has no Roblox-only dependencies (`src/shared/ProgressionRules.luau:2`). It calls the real `Rules.level`, `Rules.levelCost`, and `Rules.upgradeCost` functions (`src/shared/ProgressionRules.luau:9-12,24-27`) and asserts agreement with the cumulative totals recorded in `outputs/research/asuras-path-development/economy.md:77,79`.

## Assumptions and sources

Progression rules:
- Five attributes: `Vigor`, `Endurance`, `Strength`, `Dexterity`, `ArcaneQi` (`src/shared/ProgressionRules.luau:5`).
- Starting attribute value is 10 (`src/shared/RPGProfile.luau:21`, `src/server/ProfileStore.luau:142`); maximum attribute value is 99 (`src/shared/RPGProfile.luau:21,54`, `src/server/ProfileStore.luau:143`, `src/server/Services/DialogueActions.luau:45,49`).
- Character level is `1 + sum(attr - 10)` (`src/shared/ProgressionRules.luau:9-11`), giving a starting level of 1 and a maximum level of 446 (`1 + 5 x 89`).
- Advancing from level `n` to `n + 1` costs `math.floor(150 * math.max(1, n)^1.4)` Essence (`src/shared/ProgressionRules.luau:12`, charged at `src/server/Services/DialogueActions.luau:48-50`).
- Weapon reinforcement from `+0` to `+10` (`src/shared/ProgressionRules.luau:7`) costs `math.floor(250 * (tier + 1)^1.5)` per tier (`src/shared/ProgressionRules.luau:24-27`), totalling 35,666 Essence (`outputs/research/asuras-path-development/economy.md:65-77`). Case (b) counts direct forge Essence only and assumes ore, shards, and dragonite come from drops, cache, and bosses (`outputs/research/asuras-path-development/economy.md:36,39,41`). Buying all 10 StarfallShards and 3 DragoniteCores from the Hermit would add 4,500 Essence (`outputs/research/asuras-path-development/economy.md:79`), or 1.41 h to 2.50 h across the three profiles.

Income profiles (constant Essence per hour, derived from the 40 kills/hr pace and mob payouts in `outputs/research/asuras-path-development/economy.md` section 2):
- Monks: 1,800 Essence/hr (`40 x 45`, all Corrupt Wandering Monks; `outputs/research/asuras-path-development/economy.md:35,114-115`).
- Mixed: 2,430 Essence/hr (`40 x 60.75`, 55% monks and 45% swordsmen; `outputs/research/asuras-path-development/economy.md:114-115,122`).
- Swordsmen: 3,200 Essence/hr (`40 x 80`, all Cursed Swordsmen; `outputs/research/asuras-path-development/economy.md:35,114-115`).

Scope boundaries:
- Death loss (bloodstain loss, `outputs/research/asuras-path-development/economy.md:60,123`) is out of scope. For the same reason, this run does not use the 1,440 Essence/hr net figure from `outputs/research/asuras-path-development/economy.md:127`, which subtracts 600 Essence/hr of expected stain loss (`economy.md:123`) and 390 Essence/hr for a proposed repair sink (`economy.md:124`) that is not implemented (`economy.md:144`).
- Starting Essence is 0 so the tables measure earned play time. The fresh-profile grant of 500 Essence (`src/shared/RPGProfile.luau:14-15`, `outputs/research/asuras-path-development/economy.md:13`) and one-off payouts such as lore (1,400), Hollow-Bell Warden (460), and Shen (4,000) (`outputs/research/asuras-path-development/economy.md:39,129`) are excluded. At the Mixed rate, the 500 starting Essence equals 0.21 hours.
- In case (b), Essence accumulates continuously from 0 and the player buys whichever next purchase (next weapon tier or next level) costs less, breaking ties in favour of the weapon tier so each tier is bought as soon as it is affordable (`tools/sim_level_hours.luau:85-97`).

## Script output

```text
Asura's Path level-hours simulation (ProgressionRules.levelCost / upgradeCost)
Attributes: 5 (base 10, cap 99) -> max level 446
Forge ladder (+0 to +10): 35666 Essence (direct upgradeCost only; materials assumed from drops/bosses)
Starting Essence: 0 (excludes 500-Essence fresh profile grant and one-off lore/boss payouts).
Scope note: Death loss (bloodstain loss) is out of scope.

Income profiles (constant Essence/hour):
  Monks        1800/hr  [outputs/research/asuras-path-development/economy.md:35,114-115 (40 kills/hr x 45)]
  Mixed        2430/hr  [outputs/research/asuras-path-development/economy.md:114-115,122 (40 kills/hr x 60.75)]
  Swordsmen    3200/hr  [outputs/research/asuras-path-development/economy.md:35,114-115 (40 kills/hr x 80)]

Case (a): all Essence goes to levels.
Case (b): forge ladder (+0 to +10) bought as soon as affordable (ties to forge), rest to levels.

Table 1: Cumulative hours to reach level
Level | Essence (a) | Essence (b) | Tier |  Monk (a) |  Monk (b) |   Mix (a) |   Mix (b) |   Swd (a) |   Swd (b)
-------------------------------------------------------------------------------------------------------------
5     |        2287 |        3244 | +2   |     1.27h |     1.80h |     0.94h |     1.33h |     0.71h |     1.01h
10    |       13849 |       20900 | +5   |     7.69h |    11.61h |     5.70h |     8.60h |     4.33h |     6.53h
15    |       38258 |       59269 | +8   |    21.25h |    32.93h |    15.74h |    24.39h |    11.96h |    18.52h
20    |       77931 |      113597 | +10  |    43.30h |    63.11h |    32.07h |    46.75h |    24.35h |    35.50h
30    |      210542 |      246208 | +10  |    117.0h |    136.8h |    86.64h |    101.3h |    65.79h |    76.94h
40    |      424274 |      459940 | +10  |    235.7h |    255.5h |    174.6h |    189.3h |    132.6h |    143.7h
60    |     1134200 |     1169866 | +10  |    630.1h |    649.9h |    466.7h |    481.4h |    354.4h |    365.6h
80    |     2273750 |     2309416 | +10  |     1263h |     1283h |    935.7h |    950.4h |    710.5h |    721.7h
446   |   142270062 |   142305728 | +10  |    79039h |    79059h |    58547h |    58562h |    44459h |    44471h

Table 2: Level reached at elapsed hours (Case b shows weapon tier reached)
Hours |  Monk (a) |    Monk (b) |   Mix (a) |     Mix (b) |   Swd (a) |     Swd (b)
--------------------------------------------------------------------------------
1     |         4 |      4 (+1) |         5 |      4 (+2) |         5 |      4 (+2)
5     |         8 |      7 (+3) |         9 |      8 (+4) |        10 |      9 (+4)
10    |        11 |      9 (+5) |        12 |     10 (+5) |        13 |     11 (+6)
25    |        16 |     13 (+7) |        18 |     15 (+8) |        20 |     17 (+9)
50    |        21 |    17 (+10) |        23 |    20 (+10) |        26 |    24 (+10)

Table 3: Single-level pace thresholds (case a, first level whose step takes >= target hours)
Profile    |  >= 1 hr/lvl |   >= 2 hrs/lvl |   >= 5 hrs/lvl |   Lvl 445->446
----------------------------------------------------------------------------
Monks      | L7   ( 1.02h) | L11  (  2.09h) | L20  (  5.14h) |  425.13h (765235)
Mixed      | L9   ( 1.13h) | L13  (  2.00h) | L25  (  5.28h) |  314.91h (765235)
Swordsmen  | L10  ( 1.02h) | L16  (  2.08h) | L30  (  5.23h) |  239.14h (765235)
```

## Findings

1. A single level-up passes one hour of mob farming before level 10 on the Monks and Mixed profiles (level 7 at 1.02 h for Monks, level 9 at 1.13 h for Mixed) and at level 10 for Swordsmen (1.02 h). By levels 11 to 16 a single level takes at least 2 hours, and by levels 20 to 30 a single level takes at least 5 hours.
2. Fifty hours of continuous kill farming without deaths reaches level 21 to 26 in case (a), or level 17 to 24 in case (b), where every profile holds a `+10` weapon by then. No profile reaches level 30 in 50 hours. The first attribute soft cap is an attribute at 40; past it, each point is worth less (`src/shared/ProgressionRules.luau:13-15`, `src/server/ProfileStore.luau:190`). Every attribute starts at 10, so reaching 40 takes 30 points in one attribute: level 31 at the earliest. Level 30 alone takes 65.79 h to 117.0 h in case (a) and 76.94 h to 136.8 h in case (b), so no farming player meets the soft cap in the first 50 hours.
3. Under case (b), the ten forge tiers interleave with levels. The next purchase is always the cheaper of the next level and the next tier. `+1` is bought at level 2 and `+10` at level 17, because the last tier (7,905 Essence) costs less than level 18 (7,920). Table 2 shows the same point: Swordsmen hold `+9` at level 17 after 25 h, and Monks hold `+10` at level 17 after 50 h. The ladder delays levels 5, 10 and 15 by 41.8%, 50.9% and 54.9% on all three profiles (for Mixed, level 15 moves from 15.74 h to 24.39 h). After `+10` it is a flat delay of 19.81 h (Monks), 14.68 h (Mixed) or 11.15 h (Swordsmen), which is 3.1% of Mixed playtime by level 60 (466.7 h against 481.4 h).
4. Reaching the cap of level 446 requires 142,270,062 Essence in case (a), or 44,459 hours (Swordsmen) to 79,039 hours (Monks) at constant mob kill rates. The final level step from 445 to 446 costs 765,235 Essence (239.14 h to 425.13 h).

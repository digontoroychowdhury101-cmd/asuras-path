# Region level bands (R5), 8 December 2026

Orchestrator decision, made under the 7 December mandate. The creator may overrule any line. The evidence comes from an Opus research pass over the source on 8 December. Paths are under `src/`.

## What the numbers rest on

- There are no enemy levels. A character's level is 1 plus the sum of (attribute − 10). Each level costs `floor(150·n^1.4)` Essence (`shared/ProgressionRules.luau:9-12`). The running total is 545 to reach L3, 1,243 to L4, 2,287 to L5, 3,714 to L6 and 5,556 to L7.
- Every region uses the same two common foes: the Monk (85 HP, 45 Essence) and the Guard (120 HP, 80 Essence). Regions differ only in their share of Guards, their optional guards and their bosses (`shared/WorldDefinitions.luau:397-444`, `shared/Overworld.luau:205`).
- Nothing scales with player level. `PartyScaling` scales only with the number of nearby fighters.

So a band states design intent: the level a first-time player should have when they arrive. It does not measure enemy strength.

## The bands

| Region id | Name | Band | Why |
|---|---|---|---|
| `Forest` | The Bellwood | 1–4 | Players start at L1. The main road pays 795 Essence in about 20–30 minutes, which is L3 (L4 needs 1,243). With the road's tablets and the bell errand it pays 1,950, which is L4. |
| `Snowfields` | Frostmere Heads | 3–5 | It branches off at the Bamboo Shrine, where a road fighter has about 920 Essence (L3). It has the gentlest foe mix (40% Guards). |
| `GoldenRavine` | Amberfall Ravine | 3–5 | Players reach it by road at L4. A full Bellwood sweep gives L5. Wu's court sits behind Shen. |
| `AridBasin` | The Saltreach | 4–6 | The road gets players there at L4. Two optional captains with crews raise the ceiling. |
| `MountainAscent` | The Ashen Stair | 5–7 | 67% Guards, a Guard pair on the road, the Quartermaster, lethal falls and the Wyrm's court. Road arrival depends on the tablets. After the +1 forge, a player who reads only the Pillars tablet arrives with 1,680 Essence (L4, 607 short of L5), and one who reads every road tablet arrives with 2,530 (L5). |
| `AshColosseum` | Ash Colosseum | none | It is empty and inherits the Ashen Stair's band. |

## How the sigil works

1. Each player's client compares that player's power with the band minimum. Power is the `AsuraLevel` attribute (`server/Services/WorldService.luau:253`, the "Lv. N" on the HUD) plus the forge tier of the weapon in hand (`AsuraReinforce`), one tier counting as one level. This was decided on 8 Dec (Q1 below), and the landmark loop is implementing it; until it lands, sigils compare `AsuraLevel` alone. Gold and closed means at or above the minimum. Ember and broken means below it. Do not use the style level, weapon mastery rank or Colosseum rank.
2. The sigil only advises. No pillar blocks a path, and none is placed on `Overworld.Barrier`, `BarrierNode`, `Gate_BellwoodLake` or `Gate_AshColosseum`. The Shen barrier stays exactly as it is.
3. Pillars stand at all five main-road crossings, not three. The two the R5 draft missed are Bamboo Shrine → Headwater Gorge and White Pass → White Pass Foot (`shared/Overworld.luau:867, 870`).
4. Boss levels go at the lake and court gates, never on region pillars: Shen 6, Twins 8, Wu 9, Wyrm 10. These are estimates from the Essence flow. Baize and the Titan will need their own when they go live.

## Owners

- **Landmark loop:** pillar art and placement, the sigil states, and the band data. Add one `LevelBand = { Min, Max }` field per region in `Overworld.Regions`. If another chat holds `Overworld.luau`, route the edit through that chat. Test it: every region has a band, Min ≤ Max, the bands follow the order above, and no pillar sits within 30 studs of a barrier node or a gate.
- **UI chat:** no new HUD element. The pillar is the message.
- **Combat Systems:** nothing. Bands do not change combat rules.

## For the creator: answered 8 Dec

The creator's answer (about 01:23, 8 Dec): "research and do what you think is best and based on other successful games". The research and the full change list are in [LEVEL_BANDS_RESEARCH_2026-12-08.md](LEVEL_BANDS_RESEARCH_2026-12-08.md). The orchestrator adopted its decisions on 8 Dec and routed each change to the chat that owns the file. The creator can overrule any of them.

1. **Effective level. Answer: count the forge.** Power is `AsuraLevel` plus the forge tier of the weapon in hand, one tier counting as one level. Armour and vow beads do not count. Bands and boss levels stay, and the sigil still only advises. Before this, the +1 forge the opening asks for left a road-only player reading ember one region early.
2. **Essence after the Bellwood. Answer: enemies pay by region.** Common foes and guard camps pay their base Essence times a region scale: Bellwood 1, Frostmere 1.5, Amberfall 1.5, Saltreach 2, Ashen Stair 2.5. Each named place pays 50 times its region's scale once, on first discovery. The main roads after the Bellwood then pay 616, 840 and 913 (formerly 410, 420 and 365). Bosses, tablets, bowls and the bell errand are unchanged.
3. **When Shen comes. Answer: the tracker becomes level-aware.** Once the Bellwood's altars are kindled, the tracker names Shen as soon as power reaches 6. Until then it names the next route altar. Today players meet him at about L4–5 after the forge (power 5–6), not L5–7 as first written here. With the change, a full Bellwood sweep meets him right after the Bellwood, and a road-only player around the end of Saltreach.

Playtest owed: fresh players fighting Shen at power 6. If most need more than about eight tries, his number goes to 7.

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
| `Forest` | The Bellwood | 1–4 | Players start at L1. The main road pays 795 Essence, enough for L4, in about 20–30 minutes. |
| `Snowfields` | Frostmere Heads | 3–5 | It branches off at the Bamboo Shrine, where a road fighter has about 920 Essence (L3). It has the gentlest foe mix (40% Guards). |
| `GoldenRavine` | Amberfall Ravine | 3–5 | Players reach it by road at L4. A full Bellwood sweep gives L5. Wu's court sits behind Shen. |
| `AridBasin` | The Saltreach | 4–6 | The road gets players there at L4. Two optional captains with crews raise the ceiling. |
| `MountainAscent` | The Ashen Stair | 5–7 | 67% Guards, a Guard pair on the road, the Quartermaster, lethal falls and the Wyrm's court. Road arrival is 162 Essence short of L5, and one captain closes the gap. |
| `AshColosseum` | Ash Colosseum | none | It is empty and inherits the Ashen Stair's band. |

## How the sigil works

1. Each player's client compares that player's `AsuraLevel` attribute (`server/Services/WorldService.luau:253`, the "Lv. N" on the HUD) with the band minimum. Gold and closed means at or above the minimum. Ember and broken means below it. Do not use the style level, weapon mastery rank or Colosseum rank.
2. The sigil only advises. No pillar blocks a path, and none is placed on `Overworld.Barrier`, `BarrierNode`, `Gate_BellwoodLake` or `Gate_AshColosseum`. The Shen barrier stays exactly as it is.
3. Pillars stand at all five main-road crossings, not three. The two the R5 draft missed are Bamboo Shrine → Headwater Gorge and White Pass → White Pass Foot (`shared/Overworld.luau:867, 870`).
4. Boss levels go at the lake and court gates, never on region pillars: Shen 6, Twins 8, Wu 9, Wyrm 10. These are estimates from the Essence flow. Baize and the Titan will need their own when they go live.

## Owners

- **Landmark loop:** pillar art and placement, the sigil states, and the band data. Add one `LevelBand = { Min, Max }` field per region in `Overworld.Regions`. If another chat holds `Overworld.luau`, route the edit through that chat. Test it: every region has a band, Min ≤ Max, the bands follow the order above, and no pillar sits within 30 studs of a barrier node or a gate.
- **UI chat:** no new HUD element. The pillar is the message.
- **Combat Systems:** nothing. Bands do not change combat rules.

## For the creator

1. **Effective level.** A player who spends Essence on the forge (+10% damage per tier, from 250 Essence) or on vow beads can be strong enough and still see an ember sigil. Should the sigil count the forge? Default: no. It uses `AsuraLevel` only.
2. **Essence after the Bellwood is thin.** The main road pays 410, 420 and 365 Essence in the next three regions, against 1,000–1,400 Essence per level. Rising bands depend on optional content or on farming foes, which respawn when the player rests. Dying drops all carried Essence. This is a balance question and stays open.
3. **The objective tracker sends a new player to every long-route altar before it names Shen.** Players therefore meet him at about L5–7 in a band of 1–4. The bands keep that order. The fix belongs to whoever owns `Objectives.luau` if the creator wants Shen earlier.

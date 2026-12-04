# The Storm Crown: Azure Wyrm apex (4 Dec 2026)

Skarn, Wyrm of the Ashen Stair, fights on a second summit east of Shen's peak, after a climb. The creator asked for a boss fight on a tall mountain range that players trek up, with a very wide apex. Dragonlord Placidusax is the reference for how the fight works and feels, never for his look. The concept plates are in `inspiration/` (PROMPTS.md has the prompts).

## Place

| Part | Where | Notes |
|---|---|---|
| The crown | `Overworld.TerrainDef.WyrmApex`, centre (-6400, -8250) | Flat rounded-square top at 1638 (Shen's summit is 1650), half-width 262, falling at 1.25 outside. Relief noise and massif terraces fade out within 470 of the rim, so the faces stay walkable. |
| The court | `Overworld.Courts.AzureWyrm`, "The Storm Crown" | Floor 1640, pad 1638. The arena is 440 × 440 with OpenSky and no walls. OpenRim: a fighter who falls 25 below the floor is knocked out. Requires Grandmaster Shen. |
| Dressing | `Overworld.crownDressing` | 12 broken slate pillars in the rim margin, and arch piers at the stair head (blockout until the Blender kit lands). |
| The trail | M6_ nodes, `Blockout.Ramps` StormLedge1-4 and CrownStair, `WyrmApex.Landings` | Leaves the White Pass road at the viewpoint saddle and follows a glen to a spur at the face's toe. A 25° spur stair climbs to a corner landing. Three flights cross the south face (about 19°) on level landings cut into it. A 28° crown stair runs up to the arch. |

### Why the trail is stairs, not roads
A road levels a bench up to 148 studs wide. On a 1.25 face, ledges stacked 80 apart fought over the ground between them, with steps up to 27 studs. The face legs are shortcut edges carried by Late ramps: each is a slab plus a cut bed, laid after the landings. At each hairpin a flight leaves 24 studs uphill of where the one below arrives, so neither the flights nor their beds touch. The glen road ends on the spur, away from the face, so its blend does not crease the slope.

## Fight (function, not likeness)
- On arrival he lies coiled on the plaza and wakes when a player crosses the gate.
- He flies laps round the crown, then dives.
- He vanishes into the storm and reappears at the rim, with a telegraph.
- Descending Thunder is several bolts, each with a ground ring, in azure and white, never red.
- Heavenly Breath sweeps across the floor.
- Azure Tail is a 360° sweep. Wing Sweep is a perilous cone that shoves fighters toward the rim. The edge matters, but a gust alone never throws anyone off from the centre.
- One phase, unarmed.

## Status
- Terrain and court data are done. `test_overworld_terrain` section 21 covers the floor, the rim drop, the gate, the landings and the flight grades.
- Court plumbing and the fight kit are in progress (codex slices; files listed in the boss-integration HANDOFF).
- Still owed:
  - the Blender wyrm skin and rig, and the crown kit (pillars, arch, balustrades, ledge walls, banners);
  - the storm sky and the cloud sea;
  - Studio Play (single-client and two-player) and Save to Development.

# The Starless Observatory

Sovereign Wu is registered in a walled court in GoldenRavine, centred at X −7100, Z −1830. Wu spawns at Y 241 facing west. The west gate at X −7220 uses the existing court admission and readiness checks and requires a Grandmaster Shen defeat. Its trigger and arrival are 11 and 19 studs inside the wall. The return point and muster centre are 24 and 16 studs outside.

BossArenas already supports a west aperture and approach. The door's local size is 26 × 34 × 1.5, with yaw −90° turning its width along Z. The sole builder change is an optional roll that stands the armillary's cylinder tiers upright. The blockout has 76 parts, including 12 ring piers, two taller entrance piers, violet banners, two bronze-toned star-chart rings, eight rays, and the fallen armillary. The nearest solid dressing is 8 studs outside the fight box. The inlays are flush with the slab and have collision, touch and query disabled.

## Ground and approach

| Check | Result |
| --- | --- |
| Fight box | 240 × 100 × 240 studs, centre Y 258 |
| Arena and forecourt | Sampled pad Y 236.00, voxel surface Y 238, slab top Y 239 |
| Shelf landing | Sampled pad Y 210.00, voxel surface Y 212 |
| Route junctions | Shelf at (−7500, 212, −1925), forecourt at (−7280, 238, −1830). Each is 2 studs above headless terrain height. |
| Caravan Descent road | 1159.06 studs after the existing road meander. Maximum grade 0.141 for the designed profile and 0.266 on the sampled ground. Both pass Road.MaxGrade 0.46, so the direct graph edge needed no waypoints. |
| Observatory stair | 239.64 studs horizontally, rises 26 studs from Y 210 to 236. Grade 0.108, about 6.2°. Width 12, bed 12. A 3-stud level shoulder supports the slab edges over the shelf fill within the specified bed. |
| West edge | 30.00 studs from the nearest court pad blend to X −7600. The incoming road crosses the region border from AridBasin. |
| AmberfallStream | Minimum clearance beyond the 60-stud carve zone is at least 52.70 studs at the flat arena pad, 108.15 at the forecourt, 112.05 at the landing, and 112.46 for the stair bed. |

## Verification

Counts are passed / failed assertions. The baseline ran on the scratch copy before edits.

| Suite | Baseline | After |
| --- | --- | --- |
| `test_wu_court` | New suite | 28 / 0 |
| `test_overworld_data` | 5564 / 1 | 5747 / 0 |
| `test_overworld_terrain` | 203 / 4 | 212 / 4 |
| `test_biome_dressing` | 0 / 0, one load error | 0 / 0, same load error |
| `test_twins_court` | 145 / 2 | 145 / 0 |
| `test_boss_presentation` | 360 / 0 | 360 / 0 |

- The overworld data and Twins suites now derive live courts from `Overworld.Courts`. The baseline failures in those suites came from treating the active Wyrm as archived and expecting only one court gate.
- The terrain suite reports the same four pre-existing StormLedge1 failures in both runs, covering the foot, end fade, bank grade and cut face. BiomeDressing stops before assertions because `LowerJawTeeth` has no look.
- Baseline used the Luau CLI directly for the plain suites and the compatibility runner's Luau prelude for the Lune suites. All six after runs used `tools/lune_compat.py` through a scratch-only adapter that skips missing snapshot files and uses `luau.exe`. The stock runner and `bash tools/verify_all.sh` stop because the scratch copy lacks `assets/models/AsuraFoundryKit.rbxmx`. The full verifier reached step 4.
- `luau-compile.exe --null` passed on all five Luau files. A direct before/after comparison matched the Twins and Wyrm court definitions and dressing lists and Shen's barrier data. The patch produced by `diff -ruN` applied with `patch --binary -p1` and reproduced all five files byte for byte.
- Studio integration, multiplayer, and device profiling were outside this headless run. The project skills, handoff and build docs were absent from the scratch copy. Obsidian sync used a vault inside the scratch copy.

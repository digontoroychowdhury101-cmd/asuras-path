# Terrain relief research: White Pass border and flat ground

Scope: research and prototype only. Nothing under `src/` or `tools/` was edited. All probes, prototypes and outputs are under `work/terrain-research/`. The proposed change is `work/terrain-research/white_pass_fix.diff` (unified diff against HEAD 8802377; it applies cleanly with `patch --binary -p1` and the result is byte-identical to the prototype).

Method: scratch trees `tree/` (HEAD, via `git archive`), `proto/` (White Pass fix), `proto2/` (relief option A). Tests ran with `work/bin/luau/luau.exe` or `python3 tools/lune_compat.py` (the eight `@lune` suites need the compat runner). Baseline on `tree/`: `test_overworld_encounters` 2307 passed, 0 failed, as expected.

## 1. Diagnosis of the White Pass border

The border is not where the problem is. The whole road is at the road grade limit.

- `S5_WhitePass>M1_WhitePassFoot` runs 450 studs and drops 200 (900 to 700). `Road.MaxGrade` is 0.46, so the road may use at most 207 studs of drop. `roadPoints` clamps each point to the cone reachable from both pinned ends. With 200 of 207 used, the road is forced to y in [900 - 0.46 s, 907 - 0.46 s].
- Measured segment grades on HEAD: 0.44, 0.32, 0.46, 0.46, 0.42, 0.45, then 0.46 on every segment from s = 200 to 450. The crossing (-5600, -6767) is at s = 148.5, and its grade is no worse than the rest.
- The pinned field is an S-curve between the two nodes. Base height at the road points: 857.7 at s 148, 834.7 at 186, 742.9 at 301, 701.4 at 450. Between s 150 and 300 it falls about 0.74 per stud of road. The road cannot follow it (clamp), so it sits on a fill there.
- Consequence: no local reshaping of ground that keeps both road ends fixed can meet the target. A bench of grade 0.10 over 60 studs would force the rest of the road to 0.54, above `MaxGrade`. The end heights have to change, and the 1/d^2 weights make any node change global. That is why the raise to 780 moved 16 spawns.

My measurement of the crossing (arc-length sampling at 1 stud on the road centreline): HEAD drops 14.6 over 30 studs at s = 148.5, largest 5-stud step 2.83 inside s 120 to 215, 3.00 over the whole road. The audit script uses a different sampling and reports 12.5 and 2.6 for the same place; both are given below for each version.

## 2. Recommended fix: a local ground lift

Idea: keep M1's pin in the Shepard field at its old Y (700), raise M1's node Y to 800 (so the road end is at 800), and add the missing 100 studs back as a term with compact support.

The term (`liftAt`, called from `baseAt` after the summit and crest terms, so `roadPoints`' end tilt is unchanged):

- Along the S5 to M1 line, parameter t from 0 (S5) to 1 (M1): 0 up to t = 0.25, smoothstep up to the full Rise at t = 0.75, held beyond. This is where the pinned field falls fastest (0.25 to 0.75), so the lift cancels the steepest stretch. I read the needed lift off the road (0 at t 0.33, 15.7 at 0.40, 32 at 0.47, 49 at 0.53, 65 at 0.60, 77 at 0.67, 80+ at 0.73 and later, for a uniform grade to 780) and it matches `Rise * smoothstep((t - 0.25) / 0.5)` within a few studs.
- Across: full within Core = 110 of the line, gone by Core + Fade = 410. Past M1 the line end is rounded off, so the lift fades into a cap.
- Outside the term's box and before t = 0.25 it returns 0 exactly (one box test, then one dot product).
- Data: `TerrainDef.GroundLifts = { { From = "S5_WhitePass", To = "M1_WhitePassFoot", Rise = 100, Start = 0.25, End = 0.75, Core = 110, Fade = 300 } }`. `data()` feeds Shepard `Y - Rise` for the To node.

Why Rise 100 and not 80: with 80 the crossing window has a largest 5-stud step of 1.85; with 90, 1.65; with 100, 1.45 (target about 1.5). Core 60/150/200 variants were worse or no better on side slopes (Core 110, Fade 300 lowers the maximum slope in the moved area from 1.14 to 0.91 and leaves none above 1.0).

### Results, HEAD against prototype

| Measure | HEAD | Prototype |
|---|---|---|
| Crossing, 30-stud drop at s 148.5 (my sampling) | 14.59 | 5.90 |
| Largest 5-stud step, crossing window s 120-215 | 2.83 | 1.45 |
| Largest 30-stud change, crossing window | 14.90 | 6.99 |
| Largest 5-stud step, whole road | 3.00 | 1.68 |
| 5-stud steps over 1.5, whole road (of 450) | 425 | 31 |
| Audit: ground over 30 at the border | -12.5 | -5.2 |
| Audit: largest 5-stud step at the border | 2.6 | 1.1 |
| Audit: road max line grade / max ground grade | 46.0% / 55.9% | 31.5% / 33.2% |
| `M1>Altar_MountainRefuge` max line / ground grade | 42.1% / 48.8% | 35.7% / 41.4% |

Road y along `S5>M1` every 25 studs of arc: 900, 893, 888, 881, 875, 870, 866, 861, 856, 849, 842, 838, 833, 828, 823, 818, 812, 806, 800 (HEAD ended 899 at 0, 838 at 150, 769 at 300, 701 at 450). Border y is now 865.9 (was 838.2).

The audit's other counts are unchanged: 55 buried, 31 unsupported float, 25 supported float, 306 placeholders. Only the White Pass route, border and nearby placeholder lines differ.

### Locality proof

Grid: 10 studs over the whole frame (-10000..-1600, -9200..-800), 694,008 points beyond 650 studs of `M1_WhitePassFoot` (probe `p13_local.luau`), `heightAt` HEAD against prototype.

| Outside radius | Largest abs change | Points moved at all |
|---|---|---|
| 650 | 0.155 | 1461 |
| 700 | 0.040 | 1264 |
| 750 | 0.0030 | 1070 |
| 800 | 0.00011 | 889 |
| 900 | 0.000002 | 559 |
| 1000 | 0.000000 | 241 |

Stated radius: 800 studs from M1. Outside it the largest change is 0.00011 (below 0.01; the requirement). On the 25-stud whole-map grid the largest change inside is 106.8 (the 100 lift plus a re-phased terrace term, see risks). The lift term itself is exactly 0 beyond Core + Fade = 410 of the line; the tail from 410 to about 1150 is the road smoothing in `roadPoints` (30 passes of a 1-2-1 filter along the 2250-stud `M1>Altar_MountainRefuge` road).

Pinned things, whole map (probe `p16_pins_global.luau`): 1835 points checked (nodes, spawns, altars with arrival and exit, rings, caches, landmarks, minibosses, pads, road samples, bridge and ramp ends). 65 moved by more than 1e-7. Largest move among the ones beyond 800 studs: 0.000009 (road sample `M1>Altar_MountainRefuge#32`).

Everything within 800 studs of M1 (probe `p14_pins_in_radius.luau`, full list in `out/pins800.txt`):

| Item | r from M1 | Change |
|---|---|---|
| node `M1_WhitePassFoot` (recorded Y 700 to 800) | 0 | ground +99.69 |
| node `S5_WhitePass` | 316 | +0.12 |
| spawn `Mo03_A` | 798.7 | +0.0000 |
| road `S5>M1`, 16 samples | 0 to 316 | +0.12 (S5 end) rising to +99.69 (M1 end); e.g. border sample #6 838.25 to 865.89 |
| road `M1>Altar_MountainRefuge`, 31 samples | 0 to 800 | +99.69 at M1, falling to 0 |
| road `Altar_SnowRefuge>S5` and `S3_Watchpost>S5`, 18 samples each | 208 to 800 | at most +0.12 |
| altars, arrival/exit points, rings, caches, pads, landmarks, bridge/ramp ends | none within 800 | none |

The nearest other spawns: `Sn06_A` is 898 studs from M1 (the earlier raise of the node lifted it); the encounter test passes.

Placed rows (probe `p5_dress.luau` dumps every `BiomeDressing.build` placement and hero; `dress_diff.py` matches by position because scatter Ids are a running count):

- No row beyond 800 studs of M1 changes.
- Within 800: 16 scatter pieces removed, 4 added, 34 rows change Y (23 by 1 stud or more). Every row is `Ground` or edge/series (none has a literal Y here), so they follow the ground. Counts: Snowfields 1353 to 1352, MountainAscent 1199 to 1188 placements; mesh parts 1590 to 1578.
- Heroes moved: `Trail_M3_001` +3.01, `Trail_M3_002` +12.48, `Trail_M3_004` +35.10 (stakes on the lifted road), `PassCairn_02` +1.05, `PassCairn_03` +3.11, `PassCairn_05` +0.39, `PassGate` +0.12, `Trail_M2_048` +0.04, `RouteWaystone_21` +25.25 (on `M1>refuge`, 353 from M1). `RouteWaystone_21`, `RoutePillar_20` etc. are `routeMarker` rows; `test_route_face` still passes 122/0.
- Full list: `out/dress_diff.txt`. `SliceDressing` (Forest) is more than 3000 studs away and unaffected.

### Test results with the prototype

| Test | HEAD | Prototype |
|---|---|---|
| `test_overworld_encounters` | 2307/0 | 2307/0 |
| `test_overworld_terrain` | 137/0 (81 steps over 6) | 137/0 (75 steps over 6) |
| `test_overworld_data` | 4647/0 | 4657/0 |
| `test_overworld_blockout`, `_order` | 10/0, 496/0 | 10/0, 496/0 |
| `test_biome_dressing` | 20242/0 | 20210/0 (placement counts changed) |
| `test_slice_dressing`, `test_route_face`, `test_bellwood_fit` | 1429, 122, 13 | same |
| `test_boss_encounters`, `test_cutover`, `test_landmark_layout`, `test_live_world_mechanics`, `test_ravine_span` | 303, 507, 139, 1050, 25 | same |
| `test_vesperhold_atmosphere`, `_loader`, `test_weather_composition`, `test_world_map` | 27, 249, 531, 464 | same |
| `test_vesperhold_massing` | 15428/0 | 1 failed: the height checksum (below), 15428/0 after re-baselining |

The one expected break: `test_vesperhold_massing` section 1, "terrain outside the Vesperhold weight is unchanged", pins a weighted sum of `heightAt` over the whole map (177141255.3852, relative 1e-8, so a tolerance of about 1.8). It has been re-baselined eight times already (win-87 to win-132). The new value for this fix is 177235982.3426. The change in the sum (94726.96) is entirely inside 800 studs of M1 (94726.956 inside; 0.0014 outside). A checksum cannot tell a local change from a global one, so the locality proof above is the real check. The diff includes the re-baselined line and comment.

Cost: the new code in `baseAt` is one loop over a one-entry list, with a box test that returns early. Timing in the plain Luau CLI (interpreted, so an upper bound for `@native`): HEAD 11.7 to 12.1 microseconds per `heightAt`, prototype 12.9 to 13.0 (+7 to 10%, noise about 5%). Dressing build for the four biomes: 6.4 s against 6.8 s. Route audit: 9.4 s. I did not measure Studio terrain generation.

### Risks and notes

- The lifted ground re-phases the Ashen Stair terrace term (`relief()` reads `h`), so the area inside the lift gets different terrace steps. That is why the largest change is 106.8 not 100. Nothing in the tests pinned it.
- `M1_WhitePassFoot` Y becomes 800 in the node table. Everything reading node Y sees it (map, objectives, dressing keys, route length checks). The tests found no use that broke.
- The M1 side now has an ~100-stud swell 800 wide. West of M1 the first 300 studs of the refuge road climb at 0.05 to 0.15 and then at up to 0.36, instead of 0.24 to 0.42. That is a shelf at the pass foot.
- The live place needs its terrain regenerated; no cache version exists, so run the usual OverworldService terrain write after applying.
- Not run: Studio Play, the multiplayer check, and `tools/verify_all.sh`.

## 3. Why the ground reads flat

Numbers from `work/terrain-research/probes/` (`p4`, `p6`, `p7`, `p7b`, `p8`, `p19` to `p21`). Interior samples only (250 to 450 studs inside the biome box); the table of slope uses a 16-stud central difference.

**Slope is not low; local bumps are.**

| Biome | slope p10 / p50 / p90 / p99 | share under 0.10 | median grade at lag 32 | off-plane at lag 16, 32, 64, 128 (studs) |
|---|---|---|---|---|
| Forest | 0.07 / 0.20 / 0.56 / 0.92 | 20.7% | 0.19 | 0.59, 1.69, 4.91, 12.0 |
| GoldenRavine | 0.03 / 0.10 / 1.41 / 6.1 (chasm) | 51.9% | n/a | 8.5, 17.3, 23.8, 55.8 (chasm) |
| AridBasin | 0.06 / 0.23 / 0.54 / 0.86 | 17.4% | 0.30 | 0.75, 2.50, 8.33, 23.5 |
| Snowfields | 0.09 / 0.24 / 0.52 / 0.89 | 11.4% | 0.25 | 0.85, 2.29, 6.42, 15.6 |
| MountainAscent | 0.14 / 0.35 / 0.72 / 1.14 | 4.7% | 0.30 | 1.21, 2.83, 5.88, 10.8 |

"Off-plane" is the rms height a point stands off the line through two points L studs either side (a tilted plane scores 0). Mean grade (rms height difference over lag) is flat from 8 to 64 studs (Forest 0.20, 0.20, 0.19, 0.18), which means the ground is smooth tilted planes at that scale. A 64-stud wide bump is 1.7 to 2.8 studs; a 32-wide one is 0.6 to 1.2. The player is about 5 studs tall.

**Relief amplitude actually applied.** `TerrainDef.Relief` (Forest 14, Ravine 10, Arid 12, Snow 22, Mountain 34) multiplies four noise octaves of weight 1, 0.35, 0.1 and 0.03 at wavelengths 260, 90, 33, 13. `math.noise` has an rms of only 0.256 per octave (peak 0.89), so the sum is 0.272 of the amplitude rms and the octaves are 0.256, 0.089, 0.026, 0.008. For Forest that is 3.6, 1.25, 0.36 and 0.11 studs. Measured rms of the whole term: Forest 3.9, Ravine 3.0, Arid 3.6, Snow 5.9, Mountain 8.7. Below 33 studs wavelength it adds under 0.4 studs. Without the term, the off-plane roughness at lag 32 drops only from 1.69 to 1.38 in Forest, so it is not the main source of bumps either.

**The rolling hills carry the relief, and masks remove them from most of the ground.** `Hills` (Amp 90 to 95, Scale 760, Detail 260) contributes rms 25 to 27 studs in Forest, Arid and Snow. Share of ground where its term is under 1 stud: Forest 63.4%, Arid 43.0%, Snow 32.4% (Ravine 91% and Mountain 97% by design, Amp 0). Switching off one mask at a time (`p21`): the calm discs (`Hills.Calm`, Bellwood and salt pan and lake areas) take the most in Forest (mean hills 11.2 to 30.4, under-1-stud share 63.4% to 32.1%); road calm (300 studs round every road) takes the most in Arid (13.6 to 20.1; 70% of Arid is within 290 studs of a road); the view lane, gorge, crest and trail masks are each 1 to 3 points. With every mask off Forest is 44.2 mean and 6.6% flat. Roads: 8.6% of Forest, 14.0% of Arid lie within 40 studs of a road, and 30.6% and 48.7% within 165.

**Bull's-eye plateau from the 1/d^2 weights: real but small.** 35 pinned nodes, median spacing 728 studs (min 120). The field stays within 1 stud of a node's Y out to a mean of 46 studs (median 36), within 2 studs to a mean of 79, within 5 studs to 143 (median 116). Those plateaus add up to 0.42 km2, 0.6% of the 70.6 km2 frame box. Mean base gradient: 0.023 inside 25 studs of a node, 0.057 at 25 to 50, 0.11 at 50 to 100, then 0.18 to 0.21 beyond. So the bull's-eye explains a few hundred studs round each node, not the overall feel.

Summary: slopes of 0.2 to 0.35 exist, but they come from kilometre swells and are planar at 8 to 64 studs; the masks switch the swells off over half the ground; the fine noise adds under half a stud below 33 studs.

## 4. Options to add relief with pinned heights stable

Why pins stay put: `relief()` runs before roads, pads and ramp beds in `sampleAt`, so roads (road y comes from `baseAt`, not from relief), altar and cache pads, and arena pads override it at their centres. `relief()` ends with `e * ko`, where `ko` is the `keepIndex` mask (spawn homes 25 studs with a 70 fade, scramble nodes, bridge and ramp ends, bell tower). Anything added inside `relief()` before that multiplication inherits both.

### Option A: more octaves in the existing Hills block (prototyped)

Add two fine octaves to `n` in the Hills block, as shares of the swell amplitude, so the existing calm and keep-out masks apply: `Fine = { { L = 130, W = 0.16 }, { L = 50, W = 0.06 } }`. Diff: `work/terrain-research/relief_option_a.diff` (22 lines, Overworld.luau only; not combined with the White Pass diff, which touches different lines).

| | HEAD | Option A |
|---|---|---|
| Off-plane at lag 32, Forest / Arid / Snow | 1.69 / 2.50 / 2.29 | 2.15 / 3.67 / 3.06 |
| Off-plane at lag 64, Forest / Arid / Snow | 4.91 / 8.33 / 6.42 | 5.50 / 10.35 / 7.56 |
| Slope p90, Forest / Arid / Snow | 0.44 / 0.68 / 0.55 | 0.48 / 0.81 / 0.64 |
| Added height rms, Forest / Arid / Snow | 0 | 3.05 / 4.65 / 3.78 (max 27) |
| Ground that receives no change (under 0.05) | n/a | Forest 59%, Arid 38%, Snow 28% |

- Pins: 1652 road samples, 38 pads, 9 altars (and arrival and exit), 35 nodes, 54 spawns, 2 rings, 6 caches, 6 landmarks, 1 miniboss: none moved by more than 0.01.
- Cost per `heightAt`: two extra `math.noise` calls inside the Hills block (Forest, Arid, Snow only). Measured 12.2 against 12.4 microseconds in one run, 13.6 to 15.1 against 11.7 to 12.1 in another; call it +2 to +25% in the interpreted CLI, noise included.
- Test risk, measured: all suites pass except the checksum (new value 177148897.4266). `test_overworld_terrain` "steps over 6 are rare (<0.02%)" is the binding limit: HEAD has 81 of 469,026 pairs (limit 93). Option A 0.16 gives 92. Heavier fine octaves (W 0.22 and 0.09) gave 94+ and failed that check. The dressing suites passed with these weights but their counts moved (`test_biome_dressing` 20176 with the heavier variant). Not tested together with the White Pass lift (which alone lowers the over-6 count to 75).
- Limit: it only raises the bumps by about 30%. The calm discs and road calm remain the main cause (section 3), so Option A cannot make Forest read hilly where the discs sit.

### Option B: compact-support knolls (Wendland), authored (not prototyped)

`TerrainDef.Knolls = { { X, Z, R, H }, ... }`, each a bump or hollow `H * (1 - q)^4 * (4q + 1)` with `q = d / R` (zero and flat at the edge, C2). Indexed by the existing `buildIndex` so a call touches only the cells it lies in. Place them where the masks currently flatten the ground and where nothing is pinned, and assert at build time that every pin (spawn, altar, pad, ring, cache, road sample) is at least `R + margin` away.

- Cost per `heightAt`: one hash lookup and, near a knoll, a few multiplies and a square root. Estimated well under 0.5 microseconds near knolls and about zero elsewhere (not measured).
- Test risk: the checksum, the "steps over 6" budget (a Wendland bump has a maximum slope of about 1.9 H / R, so keep H / R at or under 0.15), and dressing counts near them. Pins are safe by construction.
- Use: hero vistas, the lane approaches, the Bellwood basin edges. It gives the creator direct control of where relief goes.

### Rejected

- Local Shepard (compact weights `((R - d) / (R d))^2`): removes the bull's-eye globally but changes the whole field, so all 54 recorded spawn Ys and every road would need re-surveying.
- Raising `M1_WhitePassFoot` alone: the failed attempt.
- Changing the `S5>M1` edge length (a longer road): moves the centre line and everything keyed to it (route markers, trail stakes), over the whole edge.

## 5. Which tests and data pin heights

Tests that read `heightAt`, `sampleAt` or `baseAt` and ran against the prototype (all pass unless noted):

- `tools/test_overworld_encounters.luau`: every spawn `Y` within 0.5 of `heightAt`; live root = `heightAt + 5` (World.Spawns); 10-stud ring spread (Forest 1.6, Ravine 1.6, Arid 1.8, Snow 2.4, Mountain 3.2); `h >= 8`; channel and chasm weights.
- `tools/test_overworld_terrain.luau`: continuity (no step over 12; under 0.02% over 6), determinism, edge ring, pads, Cistern pit and others.
- `tools/test_vesperhold_massing.luau`: the whole-map height checksum. The only test that detects any change anywhere; it must be re-baselined for any terrain change.
- `tools/test_biome_dressing.luau`, `tools/test_slice_dressing.luau`: placements stand on the surface within 0.5, slope and ring checks, per-biome counts, part and triangle budgets, hero footing.
- `tools/test_route_face.luau`, `tools/test_bellwood_fit.luau`, `tools/test_landmark_layout.luau`, `tools/test_overworld_data.luau` (node, altar, pad and region data), `tools/test_overworld_blockout.luau`, `test_overworld_order`, `test_live_world_mechanics`, `test_cutover`, `test_boss_encounters`, `test_ravine_span`, `test_world_map`, `test_weather_composition`, `test_vesperhold_loader`, `test_vesperhold_atmosphere`.
- `tools/audit_world_routes.luau` (not a pass/fail test): prints borders, buried and floating road samples, placeholders. It carries its own copy of `roadPoints`, so a change to road building must be mirrored there.

Data that records heights: node Y in `Overworld.Nodes`; altar, ring and cache Y; `Overworld.Encounters` spawn Y; `Overworld.Landmarks`, `Minibosses`; `World.Spawns` placements (derived as `heightAt + 5`); `Blockout` bridge and ramp ends; literal Y rows in `BiomeDressing` (`GrottoLanding` Y -60, interior floors, Vesperhold masonry rows). Rows built with `at`, `edge` or `series` take Y from `heightAt` at build time and do not pin.

## 6. Open questions for the creator

1. Is M1_WhitePassFoot at Y 800 acceptable (100 studs above its old 700), and a broad swell round the pass foot? The alternative that keeps M1 at 700 is a much longer road (switchbacks), which moves the road and all dressing on it.
2. Do you want the crossing at the road limit (Rise 80, 5-stud step 1.85) or gentler (Rise 100, 1.45)? Rise 120 gives 1.2 but a 120-stud swell.
3. For flat ground: should the Bellwood and lake calm discs stay? They keep authored set pieces flat, but they are the main reason Forest reads flat. Which areas may get real hills?
4. How much "steps over 6" budget may relief use? The test caps it at 0.02% and HEAD is already at 81 of 93. Raising the cap to 0.05% would allow roughly twice the Option A strength.
5. Which spots should get hand-placed knolls (Option B), if any?
6. Should the checksum in `test_vesperhold_massing` stay as a one-number guard, or become a list of regional sums that can show where a change landed?

## Files

- Diff: `work/terrain-research/white_pass_fix.diff` (Overworld.luau and the re-baselined checksum line), `work/terrain-research/relief_option_a.diff`.
- Prototypes: `work/terrain-research/proto/` (lift), `work/terrain-research/proto2/` (relief A), generators `patch_proto.py`, `patch_relief.py`, `patch_test.py`.
- Probes: `work/terrain-research/probes/p1` to `p22` (road profile, pins, profile metrics, flatness, plateau, scales, locality, checksum, dressing diff, masks, timing).
- Outputs: `work/terrain-research/out/` (`base`, `proto_final`, `proto2_A16` test logs, `pins800.txt`, `dress_diff.txt`, `audit_base.txt`, `audit_proto.txt`).

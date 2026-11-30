# Frostmere (Snowfields): Routes, Sightlines, Districts, Borders, and Arenas

Region box (MEASURED, `src/shared/Overworld.luau:53`): `X = -5600..-1600`, `Z = -9200..-4200`, `Y = 250..1050` (4000 x 5000 studs in XZ). North is world `-Z`; east is `+X` (`Overworld.luau:5`).

Tag convention: every numeric value below is labeled **MEASURED** (queried directly from `src/shared/Overworld.luau` via Luau CLI scripts in the scratch directory, or read from `src/` constants) or **PROPOSED** (design target).

---

## A1. Routes

### Movement speeds (MEASURED)

| Parameter | Value (MEASURED) | Source (`file:line`) | Notes |
|---|---|---|---|
| `WalkSpeed` | `22.4` studs/s (`16 * 1.4`) | `src/shared/CombatSettings.luau:239` | Applied to `Humanoid.WalkSpeed` in `src/server/CharacterService.luau:469,1485` |
| `SprintSpeed` | `33.6` studs/s (`24 * 1.4`) | `src/shared/CombatSettings.luau:240` | Ratio `1.5x` walk (`src/simulation/CombatRules.luau:529`) |
| `Stamina.Max` / `SprintCostPerSecond` | `100` / `9.0` per s (`SprintMinimum = 5.0`) | `src/shared/CombatSettings.luau:110,117-118` | Continuous sprint caps at `10.6` s (`355` studs) before regen (`32.0`/s after `0.45` s delay); sprint times below are pure lower bounds at `33.6` studs/s |

### Key node elevations (MEASURED)

| Node / Site | World `(X, Z)` (MEASURED) | Authored `Y` (MEASURED) | `Overworld.heightAt(X, Z)` (MEASURED) | Surface Material / Slope (MEASURED) |
|---|---|---|---|---|
| `Altar_BambooShrine` (Forest entry) | `(-2600, -3600)` | `220` | `220.00` | `Ground` / `0.000` |
| `S1_HeadwaterGorge` | `(-2800, -5100)` | `480` | `479.92` | `Slate` / `0.037` |
| `Altar_SnowRefuge` | `(-3400, -6400)` | `620` | `620.00` | `Slate` / `0.000` |
| `S3_Watchpost` (`WatchBeacon`) | `(-3500, -7300)` | `820` (`880` landmark) | `817.72` | `Slate` / `0.346` |
| `S4_LakeMargin` (`FrozenLake` centre, `R = 300`) | `(-4400, -5800)` | `540` | `540.06` | `Slate` / `0.034` |
| `S5_WhitePass` | `(-5500, -6800)` | `900` | `899.40` | `Slate` / `0.175` |
| `M1_WhitePassFoot` (MountainAscent) | `(-5800, -6700)` | `700` | `700.74` | `Slate` / `0.233` |
| `Overworld.Vesperhold` (existing citadel gate) | `(-2800, -6400)` | `650` | `585.70` | `Rock` / `0.804` |
| Proposed Observatory site (current brief) | `(-4950, -7300)` | none | `827.42` | `Rock` / `0.540` |
| `ReservedArenas.VenerableBaize` | `(-2400, -8200)` | `700` | `608.85` | `Snow` / `0.104` |

Note on `FrozenLake` flatness (MEASURED): sampling `Overworld.heightAt` on a 30-stud grid inside radius `300` of `(-4400, -5800)` gives min `526.86`, max `577.60`, mean `545.61` studs (`50.74` studs of vertical relief across the disk). There is no flat terrain pad under the lake yet.

### Snowfields routes from `Overworld.terrainData().Roads` (all values MEASURED)

`Overworld.Edges` (`src/shared/Overworld.luau:427-435`) defines `9` Snowfields edges: `8` are graded into `Overworld.terrainData().Roads`, while `S4_LakeMargin -> S1_HeadwaterGorge` (`Kind = "shortcut"`) is excluded from `D.Roads` by `Overworld.luau:872` and stored as a straight `trailSegs` line instead. All lengths, climbs, and descents below were computed along `r.Points` sampled with `Overworld.heightAt(x, z)`.

| Route (`A -> B`) | Kind | 2D Length (studs) | 3D Polyline Length (studs) | Total Climb (studs) | Total Descent (studs) | Max Grade (rise/run) | Walk Time at `22.4` st/s | Sprint Time at `33.6` st/s |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| `Altar_BambooShrine -> S1_HeadwaterGorge` | `main` | `1700.0` | `1724.0` | `259.9` | `0.0` | `0.255` | `77.0` s (`1m 17s`) | `51.3` s |
| `S1_HeadwaterGorge -> Altar_SnowRefuge` | `main` | `1550.0` | `1559.9` | `144.3` | `4.2` | `0.180` | `69.6` s (`1m 10s`) | `46.4` s |
| `Altar_SnowRefuge -> S5_WhitePass` | `main` | `2400.0` | `2431.4` | `295.1` | `15.7` | `0.270` | `108.5` s (`1m 49s`) | `72.4` s |
| `S5_WhitePass -> M1_WhitePassFoot` | `main` | `450.0` | `492.1` | `0.0` | `198.7` | `0.476` | `22.0` s (`0m 22s`) | `14.6` s |
| `S1_HeadwaterGorge -> S3_Watchpost` | `alternate` | `2700.0` | `2732.7` | `343.0` | `5.2` | `0.333` | `122.0` s (`2m 02s`) | `81.3` s |
| `S3_Watchpost -> S5_WhitePass` | `alternate` | `2400.0` | `2429.4` | `217.7` | `136.0` | `0.218` | `108.5` s (`1m 49s`) | `72.3` s |
| `Altar_SnowRefuge -> S3_Watchpost` | `optional` | `1100.0` | `1123.0` | `197.7` | `0.0` | `0.350` | `50.1` s (`0m 50s`) | `33.4` s |
| `Altar_SnowRefuge -> S4_LakeMargin` | `optional` | `1300.0` | `1303.0` | `0.0` | `79.9` | `0.110` | `58.2` s (`0m 58s`) | `38.8` s |
| *Ungraded shortcut:* `S4_LakeMargin -> S1_HeadwaterGorge` | `shortcut` (not in `D.Roads`) | `1746.4` straight (planned `1800`) | `1753.7` straight | `35.6` | `95.8` | n/a (ungraded) | `78.3` s (`1m 18s`) | `52.2` s |

### Through-route totals (MEASURED)

- **Main valley route** (`Altar_BambooShrine -> S1 -> Altar_SnowRefuge -> S5_WhitePass -> M1_WhitePassFoot`): 3D length `6207.4` studs, total climb `699.3` studs, total descent `218.6` studs, walk time `277.1` s (`4m 37s`), sprint lower bound `184.7` s (`3m 05s`).
- **High ridge alternate** (`S1_HeadwaterGorge -> S3_Watchpost -> S5_WhitePass`): 3D length `5162.1` studs, total climb `560.7` studs, total descent `141.2` studs, walk time `230.5` s (`3m 51s`), sprint lower bound `153.6` s (`2m 34s`).
- **Steepest existing grade:** `S5_WhitePass -> M1_WhitePassFoot` hits `0.476` (`25.5` degrees, right against `TerrainDef.Road.MaxGrade = 0.46` at `Overworld.luau:630`).

---

## A2. Sightlines

Method (MEASURED): Luau CLI scratch script (`scratchpad/agy/measure_frostmere.luau`) sampled every `25` studs along all `8` Snowfields `D.Roads`, set eye elevation to `Overworld.heightAt(x, z) + 5.5` studs, and tested straight 3D lines of sight against `Overworld.heightAt` every `10` studs (skipping the first `8` studs and last `12` studs to prevent self-hit on local ground). Terrain only; foliage, structures, fog, and streaming radius (`1024` studs for non-persistent props) are not simulated here.

### 1. Frozen Waterfall Shrine (Headwater Gorge)

- **Site selection and height assumption:** Around `S1_HeadwaterGorge (-2800, -5100, heightAt = 479.92 MEASURED)`, the existing terrain is an open rising shelf (`425..549` studs), not a deep gorge (`Headwater` river only carves `6` studs deep at `S1`, `Overworld.luau:636`). Best **PROPOSED** site: the eastern cliff wall overlooking the gorge entry at `(-2550, -5050)` (base `heightAt = 439.4` studs MEASURED; `190.9` studs east of `Altar_BambooShrine -> S1` at `(-2695, -4926)`, `255.0` studs east of `S1_HeadwaterGorge`, and `1373` studs south-southeast of Vesperhold so Vesperhold stays clear). Assuming a **PROPOSED** `350`-stud frozen cataract cliff (within `300..500` studs) embedding a `180`-stud stone belfry (within `140..220` studs), top target is `Y = 789.4` studs (`439.4 + 350`). Sensitivity tested directly at `S1` (`-2800, -5100`) at `+220` (`Y = 699.9` PROPOSED) and `+400` (`Y = 879.9` PROPOSED).
- **First visible road point (MEASURED):** `s = 0` on `Altar_BambooShrine -> S1_HeadwaterGorge` at `(-2600, -3600, y = 220.0)`, straight-line distance `1450.9` studs (at `(-2550, -5050)`). On the Bellwood roads further south, it is already clear at `73/73` points on `Altar_BellTerrace -> Altar_BambooShrine` and `44/44` points on `F3_RiverRavine -> Altar_BambooShrine`.
- **Reveal sequence on existing inbound route (`Altar_BambooShrine -> S1_HeadwaterGorge`): NO.**
  - Evidence (MEASURED): visible on `69/69` samples (`VIS[0..1700]`) for every tested height (`+220`, `+350`, `+400`) and both `(-2550, -5050)` and `(-2800, -5100)`. Because `Altar_BambooShrine -> S1_HeadwaterGorge` is a smooth monotonic climb (`y = 220` to `480`, `0.0` studs descent) with no cross-ridge in front of the gorge, the shrine never drops out of sight during the climb.
  - Achieving a 3-beat reveal (glimpse from Bellwood -> hide mid-climb -> emerge on a gorge terrace) requires either curving the approach behind an authored shoulder ridge around `z = -4400..-4700` or recessing the shrine inside an angled gorge amphitheatre behind a rock spur.

### 2. Ice Dragon (Frozen Lake, centre `-4400, -5800`, `R = 300`)

- **Height assumption:** Lake centre `heightAt = 540.06` studs (MEASURED). Assumed dragon skull/head crest is `+50` studs above lake surface (`Y = 590.1` studs, PROPOSED; midpoint of `40..60` studs). Sensitivity also tested at `+40` (`Y = 580.1`), `+60` (`Y = 600.1`), and NE shore skull `(-4220, -5650)` at `+50` (`Y = 580.1`).
- **First visible road point (MEASURED):** `Altar_BambooShrine -> S1_HeadwaterGorge` at `s = 1600`, `(-2762, -5009, y = 472)`, distance `1819.4` studs (`1593.1` studs to NE shore skull). Hidden on `s = 0..1575` (`-2600, -3600` to `-2747, -4988`).
- **Reveal sequence on existing route: YES.**
  - Evidence on `S1_HeadwaterGorge -> Altar_SnowRefuge` (`+50` studs, MEASURED): far glimpse across `VIS[0..1125]` from `(-2800, -5100)` (`1746.4` studs) to `(-3192, -6057)`; **lost during the climb** across `HID[1150..1475]` from `(-3191, -6082)` to `(-3357, -6338)` (`14` consecutive road samples); **revealed on the Snow Refuge terrace** at `VIS[1500..1550]` from `(-3373, -6357)` to `(-3400, -6400)` (`1166.2` studs), then continuously visible (`53/53`) down `Altar_SnowRefuge -> S4_LakeMargin`.
  - Evidence on `Altar_SnowRefuge -> S5_WhitePass` (`+50` studs, MEASURED): second glimpse leaving Refuge `VIS[0..200]` (`-3400, -6400` to `-3571, -6498`), **hidden for `900` studs** across `HID[225..1125]` (`-3589, -6515` to `-4406, -6430`), then **full high overlook reveal** across `VIS[1150..1800]` (`-4431, -6429` to `-4941, -6806`, closing to `630.2` studs directly north of the lake). Same reveal holds at `+40` and `+60` studs.

### 3. Ruined Observatory (High Ridge, current proposal `-4950, -7300`)

- **Height assumption and ridge audit:** Terrain at `(-4950, -7300)` measures `827.42` studs with slope `0.540` (`28.4` deg, MEASURED). That point is on the east slope, `158.1` studs ESE of the actual local ridge crest at `(-5100, -7350)` (`heightAt = 887.9` studs MEASURED, `+60.5` studs higher). Assumed top height is terrain `+75` studs (`Y = 902.4` at `-4950, -7300` PROPOSED; midpoint of `60..90` studs; also tested `+60` -> `887.4`, `+90` -> `917.4`, and ridge crest `(-5100, -7350)` `+75` -> `962.9`).
- **First visible road point (MEASURED):** `Altar_BambooShrine -> S1_HeadwaterGorge` at `s = 1400`, `(-2647, -4848, y = 447)`, distance `3364.4` studs (`3504.3` studs to crest `-5100, -7350`). Hidden `s = 0..1375`.
- **Reveal sequence on existing main route (`Altar_SnowRefuge -> S5_WhitePass`): YES.**
  - Evidence (`-4950, -7300` at `+75`, MEASURED): far glimpse leaving Snow Refuge `VIS[0..150]` (`-3400, -6400` to `-3533, -6466`, `1792.3` studs); **hidden for `850` studs** across `HID[175..1025]` (`-3552, -6481` to `-4308, -6446`); re-emerges mid-climb `VIS[1050..1525]` with brief shoulder dips at `s = 1550, 1600, 1700` (`-4765, -6629` to `-4867, -6738`), then **full reveal across the upper climb terrace** `VIS[1725..2400]` (`-4885, -6756` to `-5500, -6800`, closing to `431.8` studs at `(-5075, -6887)`). At `+90` (`917.4`) or on the true crest `(-5100, -7350)` `+75` (`962.9`), the mid-climb dips disappear and the reveal is clean: glimpse `VIS[0..300]` -> hidden `HID[325..975]` (`-3661, -6584` to `-4260, -6462`) -> full reveal `VIS[1000..2400]`.
  - **On high alternate `S3_Watchpost -> S5_WhitePass`: NO** at `+75` and `+90` (`97/97` continuously visible from `1450.0` studs away; only a `50`-stud dip `HID[750..800]` at `+60`).

### 4. WatchBeacon (`-3500, 880, -7300`)

- **Height basis (MEASURED):** `Overworld.Landmarks.WatchBeacon` gives `Position = (-3500, 880, -7300)`, `Height = 100` (`Overworld.luau:304`), while `OverworldService.luau:155-162` builds the tower top at `ground - 3 + 100 = 914.7` studs (at `(-3500, -7300)` where `heightAt = 817.72`). Both `Y = 880.0` and `Y = 914.7` were tested.
- **First visible road point (MEASURED):** `Altar_BambooShrine -> S1_HeadwaterGorge` at `s = 1350`, `(-2650, -4798, y = 437)`, distance `2642.8` studs (`Y = 914.7`; at `Y = 880`, `s = 1375`, `(-2647, -4823)`, distance `2620.1` studs).
- **Reveal sequence on existing route: YES on `S1_HeadwaterGorge -> S3_Watchpost` (high traverse); NO on `Altar_SnowRefuge -> S3_Watchpost` (direct spur).**
  - Evidence on `S1 -> S3_Watchpost` (`Y = 914.7`, MEASURED): far glimpse `VIS[0..600]` (`-2800, -5100` to `-2790, -5659`, `2308.7` studs), **hidden during the climb** across `HID[625..875]` (`-2808, -5677` to `-3012, -5820`) and `HID[1125..1225]` (`-3221, -5957` to `-3293, -6026`), then full sustained reveal `VIS[1250..2700]` up to the beacon. (At `Y = 880`, hidden `HID[275..400]`, `HID[575..925]`, `HID[1100..1225]`.)
  - Evidence on `Altar_SnowRefuge -> S3_Watchpost` (MEASURED): `45/45` continuously visible (`VIS[0..1100]`), no occlusion.

### 5. White Pass Gate (`S5_WhitePass`, `-5500, 900, -6800`)

- **Height basis:** Terrain `heightAt = 899.40` studs (MEASURED). Existing `Snow_Pass_Gate` height is `18` studs (`BiomeDressing.luau:79`, top `917.4` MEASURED); also tested a **PROPOSED** taller hero gate at `+35` (`934.4`) and `+55` (`954.4`).
- **First visible road point (MEASURED):** `Altar_BambooShrine -> S1_HeadwaterGorge` at `s = 1425`, `(-2654, -4871, y = 451)`, distance `3438.0` studs (for `+18` and `+35`; at `+55`, a single grazing glimpse at `s = 0` from `4318.6` studs, then hidden `25..1400`).
- **Reveal sequence on existing main route (`Altar_SnowRefuge -> S5_WhitePass`): YES.**
  - Evidence at `+18` (existing gate, MEASURED): far glimpse leaving Refuge `VIS[0..325]` (`-3400, -6400` to `-3661, -6584`, `2137.8` studs), hidden `HID[350..700]` (`-3680, -6600` to `-4010, -6575`), mid-route glimpse `VIS[725..1275]`, **hidden during the steep pass climb** across `HID[1300..1750]` (`-4575, -6468` to `-4903, -6773`), then **final terrace reveal** `VIS[1775..2400]` (`-4922, -6790` to `-5500, -6800`). At `+35`, hidden `HID[375..700]` and `HID[1700..1750]`.
  - **On high alternate `S3_Watchpost -> S5_WhitePass`: NO** (`96/97` visible at `+18`/`+35` with only a single sample dip at `s = 1725`, `(-4944, -7021)`).

### Summary table of sightlines (MEASURED unless marked PROPOSED)

| Landmark | Test Target `(X, Z, Y)` | First Visible Road Point & Distance | Reveal Sequence? | Key Occluding Road Segment |
|---|---|---|---|---|
| Frozen Waterfall Shrine | `(-2550, -5050, 789.4)` (`+350` PROPOSED) | `BambooShrine->S1` `s=0` `(-2600,-3600)`, `1450.9` st | **NO** | None on inbound road (`69/69` visible) |
| Ice Dragon | `(-4400, -5800, 590.1)` (`+50` PROPOSED) | `BambooShrine->S1` `s=1600` `(-2762,-5009)`, `1819.4` st | **YES** | `S1->Refuge` `s=1150..1475`; `Refuge->Pass` `s=225..1125` |
| Ruined Observatory | `(-4950, -7300, 902.4)` (`+75` PROPOSED) | `BambooShrine->S1` `s=1400` `(-2647,-4848)`, `3364.4` st | **YES** (main) / **NO** (high alt) | `Refuge->Pass` `s=175..1025` (and `1550..1700`) |
| WatchBeacon | `(-3500, -7300, 914.7)` (`+97` MEASURED) | `BambooShrine->S1` `s=1350` `(-2650,-4798)`, `2642.8` st | **YES** (`S1->S3`) / **NO** (`Refuge->S3`) | `S1->S3` `s=625..875`, `1125..1225` |
| White Pass Gate | `(-5500, -6800, 917.4)` (`+18` MEASURED) | `BambooShrine->S1` `s=1425` `(-2654,-4871)`, `3438.0` st | **YES** (main) / **NO** (high alt) | `Refuge->Pass` `s=350..700`, `1300..1750` |

---

## A3. Districts

### Two-corridor structure

Frostmere splits naturally into two linked corridors around the central basin, while keeping clear of existing **Vesperhold** at `(-2800, 650, -6400)` (`600.0` studs east of `Altar_SnowRefuge`, MEASURED):

1. **Valley Road (lower loop):** `Altar_BambooShrine` -> **Headwater Gorge** (`S1`) -> **Snow Refuge** (`Altar_SnowRefuge`) -> **Frozen Lake** (`S4_LakeMargin`) -> **White Pass** (`S5_WhitePass`) -> `M1_WhitePassFoot`.
2. **High Traverse (upper ridge):** **Headwater Gorge** (`S1`) -> `S3_Watchpost` (`WatchBeacon`) -> **High Ridge Observatory** (new node `S6_Observatory` PROPOSED) -> **White Pass** (`S5_WhitePass`), with the existing vertical connector `Altar_SnowRefuge -> S3_Watchpost` (`50.1` s walk MEASURED) bridging the two corridors.

### District specifications

| District | Centre `(X, Y, Z)` | Footprint (PROPOSED, studs) | Existing Road Reaching It (MEASURED) | Neighbour Walk Time at `22.4` st/s | Wilderness Stretch Between Districts |
|---|---|---|---|---|---|
| **1. Headwater Gorge** (frozen cataract + shrine) | `(-2675, 460, -5075)` PROPOSED (anchored on `S1` `-2800, 480, -5100` MEASURED + east headwall `-2550, -5050` PROPOSED) | `500 x 600` | `Altar_BambooShrine -> S1_HeadwaterGorge`, `S1 -> Altar_SnowRefuge`, `S1 -> S3_Watchpost` | From `BambooShrine`: `77.0` s (MEASURED); to `Snow Refuge`: `69.6` s (MEASURED); to `Watchpost`: `122.0` s (MEASURED); to `Frozen Lake` via shortcut: `78.3` s (MEASURED) | `~1050` studs of snow-laden fir slope (`Sn02`, `Sn03` encounters) between gorge exit and Snow Refuge yard |
| **2. Snow Refuge** (fortified hospice + supply yard) | `(-3400, 620, -6400)` MEASURED (`Altar_SnowRefuge`) | `320 x 280` | `S1 -> Altar_SnowRefuge`, `Altar_SnowRefuge -> S5_WhitePass`, `-> S3_Watchpost`, `-> S4_LakeMargin` | From `Headwater Gorge`: `69.6` s (MEASURED); to `Frozen Lake`: `58.2` s (MEASURED); to `Watchpost`: `50.1` s (MEASURED); to `White Pass`: `108.5` s (MEASURED); to `Vesperhold` gate: `26.8` s straight (`600` st MEASURED) | `~650` studs of open drift meadow descending to Frozen Lake shore; `~1400` studs of wind-scoured snowfield (`Sn04..Sn06`) to White Pass climb |
| **3. Frozen Lake** (Ice Dragon + fishing hamlets) | `(-4400, 540, -5800)` MEASURED (`S4_LakeMargin`, `R = 300`) | `850 x 850` (600-stud lake + shore docks/huts) | `Altar_SnowRefuge -> S4_LakeMargin` (optional); `S4 -> S1` is an ungraded shortcut only | From `Snow Refuge`: `58.2` s (MEASURED); to `Headwater Gorge` (shortcut): `78.3` s (MEASURED); to `White Pass` (new west climb PROPOSED ~`1650` st): `~73.7` s (PROPOSED) | `~800` studs of glacier-shale bank and frozen fir scrub between west shore and the White Pass road (`minDist = 630.2` st MEASURED) |
| **4. High Ridge (Ruined Observatory)** | `(-5100, 888, -7350)` PROPOSED (true crest; current proposal `(-4950, 827, -7300)` sits on `0.540` slope MEASURED) | `320 x 320` (pad `R = 95`, `Blend = 60` PROPOSED) | **None** (`277.0` st north of `S3 -> S5` at `(-5117, -7073)`, `455.1` st north of `Refuge -> S5` at `(-5128, -6896)`, MEASURED) | From `S3_Watchpost` (proposed rerouted ridge `~1720` st): `~76.8` s (PROPOSED); to `White Pass` (proposed ridge spur `~780` st): `~34.8` s (PROPOSED) | `~1100` studs of bare wind-stripped alpine scree between `S3_Watchpost` (`-3500, -7300`) and the Observatory crest (above `Tree` altitude cap `720` in `BiomeDressing.luau:966`) |
| **5. White Pass** (gate, beacons, wind-exposed crossing) | `(-5500, 899, -6800)` MEASURED (`S5_WhitePass`) | `450 x 350` | `Altar_SnowRefuge -> S5_WhitePass`, `S3_Watchpost -> S5_WhitePass`, `S5_WhitePass -> M1_WhitePassFoot` | From `Snow Refuge`: `108.5` s (MEASURED); from `Watchpost`: `108.5` s (MEASURED); from `Observatory`: `~34.8` s (PROPOSED); to `M1_WhitePassFoot`: `22.0` s (MEASURED) | `~450` studs steep descent west into Ashen Stair; `~1421` studs of roadless tundra separate `S3_Watchpost` from the NE `VenerableBaize` arena (`-2400, -8200`) |

### Playable footprint growth and reroute flags

- **Box extent (`X -5600..-1600, Z -9200..-4200`):** All five districts, Vesperhold (`-2800, -6400`), and `VenerableBaize` (`-2400, -8200`) fit inside the existing `Snowfields` box except two intentional border overlaps:
  1. **White Pass west apron** (`X = -5725..-5600`) crosses `125` studs into `MountainAscent` inside the existing `300`-stud `Snowfields / MountainAscent` border band (`Overworld.luau:67`). No box expansion is needed; keep `M1_WhitePassFoot` as the MountainAscent landing.
  2. **Headwater Gorge south mouth** (`Z = -4200..-4000`) overlaps the `250`-stud `Forest / Snowfields` river band (`Overworld.luau:63`). Do **not** expand Headwater Gorge east of `X = -2100` because the compressed east edge cliff foot starts around `X = -1736` (`Edge.Foot / Scale.E = 300 / 2.2 = 136.4` studs inside `MaxX = -1600`, MEASURED).
- **Mandatory road reroutes / additions (PROPOSED):**
  1. **Observatory access (blocking):** Neither `(-4950, -7300)` nor the true crest `(-5100, -7350)` has a graded road. Reroute `S3_Watchpost -> S5_WhitePass` through a new node `S6_Observatory` (`-5100, 888, -7350`) or add a graded switchback spur from `(-5033, -7055, y = 781.5)` climbing `~106` studs over `~350` studs (`grade ~ 0.30`).
  2. **Frozen Lake valley link:** `S4_LakeMargin` is currently a cul-de-sac off `Altar_SnowRefuge` (`S4 -> S1` is an ungraded shortcut). Add a graded road from `S4_LakeMargin` northwest to join `Altar_SnowRefuge -> S5_WhitePass` near `(-4850, -6600)` (or grade `S4 -> S1`) so players can complete the valley loop without backtracking `58.2` s to Snow Refuge.
  3. **Frozen Lake terrain pad:** Add a flat pad (`R = 300`, `Blend = 80`, `Y = 540` PROPOSED) under `TerrainDef.FrozenLake`; right now the lake surface varies by `50.7` studs (`526.86..577.60` MEASURED), which will bury or float dragon rib bases.
  4. **Headwater Gorge reveal bend:** Add a lateral S-bend or foreground spur around `(-2650, -4550)` on `Altar_BambooShrine -> S1_HeadwaterGorge` if a 3-beat sightline reveal is required for the Frozen Waterfall Shrine.
  5. **`VenerableBaize` access:** The reserved arena at `(-2400, -8200)` has zero road access (`1421.3` studs NE of `S3_Watchpost`, MEASURED). When activated, add an optional spur from `S3_Watchpost`.

### Systems that must be updated together (verified file list)

| System | Files to Update Together | Key Symbols / Contracts |
|---|---|---|
| Terrain generation & pads | `src/shared/Overworld.luau`, `src/server/Services/OverworldTerrain.luau`, `src/server/Services/OverworldTerrainCompute.luau`, `src/server/Services/OverworldTerrainWorker.server.luau` | `Frame`, `Regions`, `Bands`, `TerrainDef.Pad`, `TerrainDef.FrozenLake`, `TerrainDef.Hills.Calm`, `TerrainDef.Rivers`, `TerrainDef.Edge` |
| Road nodes, edges & encounters | `src/shared/Overworld.luau`, `src/shared/WorldDefinitions.luau`, `src/server/Services/OverworldService.luau`, `src/shared/Objectives.luau`, `src/shared/RouteGuide.luau` | `Nodes`, `Edges`, `LongRoute`, `Encounters`, `Blockout`, `Altars`, `Caches` |
| Biome dressing & landmark geometry | `src/shared/BiomeDressing.luau`, `src/shared/FrostmereKitRegistry.luau`, `src/server/Services/BiomeDressingService.luau`, `src/shared/LandmarkLayout.luau`, `src/shared/LandmarkKitRegistry.luau`, `src/server/Services/LandmarkWorld.luau`, `src/shared/VesperholdLayout.luau` | `FROSTMERE_KIT`, `snowHeroes()`, `Defs.Snowfields`, `Slots`, `Landmarks` |
| Map extents & world map raster | `src/shared/Overworld.luau`, `src/shared/WorldMap.luau`, `src/client/Controllers/WorldMapController.luau`, `src/client/Controllers/TutorialController.luau`, `src/client/Controllers/SoundscapeController.luau` | `Overworld.Frame`, `toMap`, `fromMap`, `WorldMap.Resolution` (`256`), `regionLabels`, `paintRow` |
| Discovery distances & persistence | `src/shared/Overworld.luau`, `src/shared/WorldMap.luau`, `src/server/Services/WorldService.luau`, `src/client/Controllers/InterfaceController.luau`, `src/server/ProfileStore.luau` | `Overworld.RevealRadius` (`POI = 40`, `Landmark = 150` MEASURED), `WorldMap.SightFactor` (`20` MEASURED), `POIs`, `Landmarks`, `revealedAt`, `AsuraDiscoveries` |
| Waypoints & compass | `src/client/Controllers/WorldMapController.luau`, `src/client/Controllers/SakuraCompass.luau`, `src/client/Controllers/SakuraHud.luau`, `src/client/Controllers/WaypointMarker.luau`, `src/client/Controllers/ObjectiveController.luau`, `src/client/Controllers/MinimapRoute.luau` | `Waypoint`, `ARRIVED = 30` (MEASURED), `WaypointBearing`, `Compass.setMarker` |
| Automated regressions | `tools/test_overworld_data.luau`, `tools/test_overworld_terrain.luau`, `tools/test_overworld_encounters.luau`, `tools/test_overworld_order.luau`, `tools/test_biome_dressing.luau`, `tools/test_landmark_layout.luau`, `tools/test_world_map.luau`, `tools/test_objectives_overworld.luau` | Pad flatness, road grade `<= 30 deg`, encounter clearance, landmark clearances |

---

## A4. Borders and World Edge

### Frostmere-Bellwood border (`z = -4200`, `x = -5200..-1600`, MEASURED every 50 studs)

- **On the border line (`n = 73` samples):** min `254.9` studs (at `x = -4300`), max `417.8` studs (at `x = -5200`), mean `306.7` studs.
- **Across the `250`-stud transition band (`Overworld.Bands`, `z = -4075` Bellwood -> `z = -4325` Frostmere):** mean Bellwood `284.0`, mean Frostmere `335.1`, mean rise `+51.1` studs heading north into Frostmere (range `-11.8` to `+218.5` studs; the `+194.1..+218.5` spike sits at `x = -1600` on the east edge cliff).
- **Short Frostmere-Amberfall corner (`z = -4200`, `x = -5600..-5200`, `n = 9`):** min `369.7`, max `417.8`, mean `389.7` studs.
- **Proposed transitions (PROPOSED):**
  - **Headwater river gorge (`x = -2900..-2200`):** Deepen `TerrainDef.Rivers[1]` north of `z = -4200` from `6..12` studs to `45..90` studs with stepped frozen ledges so the river genuinely enters Bellwood out of a cataract chasm, grading from `LeafyGrass`/`Mud` (`z = -4050`) through wet `Rock`/`Ground` (`z = -4200`) to `Glacier`/`Snow` (`z = -4400`).
  - **Foothill timber apron (`x = -4800..-2900`):** Gentle `50`-stud rise across `250` studs dressed with mixed Bellwood conifers, `Frost_Birch_A/B`, and snow-dusted boulders so the snowline reads as altitude rather than a box edge.
  - **Divide saddle (`x = -5400..-5000`, `h = 370..418`):** Tie into `Overworld.Divide` (`-5400, 520, -5000` -> `-5150, 350, -4000`, `Overworld.luau:73`) as a high rocky wind-gap separating Bellwood, Amberfall, and Frostmere.

### Frostmere-Ashen Stair border (`x = -5600`, `z = -9200..-4200`, MEASURED every 50 studs)

- **On the border line (`n = 101` samples):** min `376.6` studs (at `z = -4200`), max `939.3` studs (at `z = -8500`), mean `740.4` studs.
- **Across the `300`-stud transition band (`Overworld.Bands`, `x = -5450` Frostmere -> `x = -5750` Ashen Stair):** mean Frostmere `733.4`, mean Ashen Stair `759.4`, mean rise `+26.1` studs heading west into Ashen Stair (range `-153.0` to `+324.5` studs).
- **Profile contrast (MEASURED):** At the south end (`z = -4700..-4200`) heights stay `377..446` (`d = -5.5..-30.3`); at the White Pass notch (`z = -6700`) Frostmere stands at `872.1` and drops **`-145.6` studs** across the band into Ashen Stair (`726.4`) down to `M1_WhitePassFoot` (`700.7`); at the far north (`z = -9200`) the summit massif lifts Ashen Stair by **`+307.3` studs** (`891.4 -> 1198.7`).
- **Proposed transitions (PROPOSED):**
  - **White Pass saddle (`z = -7000..-6550`):** Treat the `198.7`-stud plunge (`S5_WhitePass` `899.4` -> `M1_WhitePassFoot` `700.7`) as a wind-cut stone cleft with switchback retaining walls (`Frost_Retaining_Wall` -> `Ash_Retaining_Wall_A`) and signal beacons to soften the `0.476` grade.
  - **Southern foothills (`z = -5800..-4200`):** Scree slopes and sparse snags easing from `Snow`/`Rock` (`631` studs) down into `MountainAscent` lower `Slate`/`Grass` foothills (`377` studs).
  - **Northern alpine ridge (`z = -9200..-7400`):** Leave unroaded as a glaciated basalt/snow massif wall (`854..939` studs) framing the Ruined Observatory and hiding the north edge.

### World edge visibility (MEASURED)

Map extents constant: `Overworld.Frame = { MinX = -10000, MaxX = -1600, MinZ = -9200, MaxZ = -800 }` (`src/shared/Overworld.luau:17`). Outer cliff parameters: `TerrainDef.Edge = { Foot = 300, Wobble = 60, Rise = 370, RiseVar = 190, Scale = { W = 1, E = 2.2, N = 1, S = 2.2 } }` (`Overworld.luau:654-655`).

Frostmere touches the **East edge (`MaxX = -1600`)** and **North edge (`MinZ = -9200`)**. Sightlines were tested every `50` studs along all `8` Snowfields roads (eye `heightAt + 5.5`) to points every `400` studs along both frame lines (`x = -1600`, `z = -9200`) and inner ridge crests (`x = -1680`, `z = -9000`):

- **East frame boundary (`x = -1600`, `y = 694..925`) IS directly visible from 7 of 8 Snowfields roads (MEASURED):**
  - `S3_Watchpost -> S5_WhitePass`: `22/48` road points see `x = -1600` (nearest `1952` studs from `s = 50`, `(-3549, -7294)`).
  - `Altar_SnowRefuge -> S5_WhitePass`: `21/49` points (nearest `2068` studs from `s = 150`, `(-3533, -6466)`).
  - `S1_HeadwaterGorge -> S3_Watchpost`: `14/55` points (nearest `1587` studs from `s = 2200`, `(-3166, -6948)`).
  - `Altar_SnowRefuge -> S4_LakeMargin`: `12/27` points (nearest `1946` studs from `s = 150`).
  - `Altar_SnowRefuge -> S3_Watchpost`: `8/22` points (nearest `1757` studs from `s = 250`).
  - `S1_HeadwaterGorge -> Altar_SnowRefuge`: `4/32` points (nearest `1635` studs from `s = 1100`).
  - `Altar_BambooShrine -> S1_HeadwaterGorge`: `3/35` points (nearest `1079` studs from `s = 500`, `(-2621, -4052)` to `(-1600, -4400)`).
  - **East crest (`x = -1680`)** is visible from `100%` of points on `S1->Refuge`, `Refuge->WhitePass`, `Refuge->S3`, `Refuge->S4`, and `34/35` on `BambooShrine->S1` (nearest `968` studs).
  - **Cause:** `Edge.Scale.E = 2.2` compresses the east barrier ring to `~136` studs wide (`300 / 2.2`), so the outer crest falls off right at `MaxX = -1600` and high Snowfields roads look over it to the frame cut.
- **North frame boundary (`z = -9200`, `y = 833..919`) is NOT visible from any Snowfields road (`0` hits across all 8 roads, MEASURED).** The `300`-stud wide north barrier (`Scale.N = 1`) successfully hides the frame cut behind the **North crest (`z = -9000`, `y = 767..935`)**, which itself is visible as a distant mountain rim from `29/48` points on `S3->WhitePass` (nearest `1623` studs), `9/49` on `Refuge->WhitePass` (nearest `2154` studs), and `7/55` on `S1->S3` (nearest `2310` studs).
- **Mitigation (PROPOSED):** Relax `Edge.Scale.E` toward `1.0` north of `z = -4200` (or add a secondary east alpine screen ridge around `x = -1950..-1750` in Snowfields) so the `MaxX = -1600` frame edge is occluded like the north edge.

---

## A5. Arenas

### Reserved and active boss arenas in `src/shared/Overworld.luau` (MEASURED)

| Boss / Site | Region | Status | Centre `(X, Y, Z)` (MEASURED) | Footprint `X x Y x Z` (studs, MEASURED) | Source (`file:line`) |
|---|---|---|---|---|---|
| `VenerableBaize` | `Snowfields` | Reserved (inactive) | `(-2400, 700, -8200)` (`heightAt = 608.85`) | `180 x 100 x 180` | `Overworld.luau:277` |
| `SlumberingTitan` | `AridBasin` | Reserved (inactive) | `(-9300, 130, -2000)` | `180 x 100 x 180` | `Overworld.luau:278` |
| `SovereignWu` | `GoldenRavine` | Reserved (inactive) | `(-7100, 0, -1700)` | `180 x 100 x 180` | `Overworld.luau:279` |
| `TwinSentinels` | `Forest` | Reserved (inactive) | `(-1900, 150, -3100)` | `180 x 100 x 180` | `Overworld.luau:280` |
| `AzureWyrm` | `MountainAscent` | Reserved (inactive) | `(-6200, 1300, -8400)` | `180 x 100 x 180` | `Overworld.luau:281` |
| `GrandmasterShen` (legacy summit) | `AshColosseum` | Scenery only | `(-7200, 1600, -8255)` | `120 x 60 x 130` | `Overworld.luau:227` |
| `GrandmasterShen` (active lake trial) | `Forest` | Active | derived via `shenLake()` | `170 x 100 x 180` | `LandmarkLayout.luau:159,684` |

### Combat, dodge, camera, and boss reach values (MEASURED)

| Category | Metric | Value (MEASURED) | Source (`file:line`) |
|---|---|---|---|
| Player dodge | `DashDistance` / `DashDuration` | `14` studs / `0.22` s | `src/shared/CombatSettings.luau:241-242` |
| Player dodge | `RollDistance` / `RollDuration` | `11` studs / `0.36` s | `src/shared/CombatSettings.luau:243-244` |
| Player mobility | `SlideMaxSpeed`, `BulletSpeed`, `DoubleJumpForward` | `95`, `75`, `25` studs/s | `src/shared/CombatSettings.luau:229,233,235` |
| Player weapons | `Unarmed` / `Dao` / `Jian` / `Guandao` reach | `4.0..5.0` / `6.8..7.5` / `7.0..9.0` / `10.5..11.0` studs (lunge `1.0..7.5`) | `src/simulation/WeaponSchema.luau:293-542` |
| Camera boom | `BASE_OFFSET.Z`, `MIN_DISTANCE`, `MAX_DISTANCE` | `10.5`, `8`, `16` studs (`PROBE_RADIUS = 0.6`) | `src/client/Controllers/CameraController.luau:26,28,34` |
| Camera lock | `LOCK_RANGE` / `LOCK_BREAK_RANGE` | `60` / `80` studs | `src/client/Controllers/CameraController.luau:29-30` |
| Camera clearance | `CraneFrom` (`0.8` of boom), `OwnNear` | Craning begins at `12.8` studs wall clearance (`0.8 * 16`); self-fade under `4` studs | `src/client/Controllers/CameraClearance.luau:59,65` |
| Boss: `VenerableBaize` (Snowfields) | `Scale = 1.5`, Beast body `Reach = 5.4` st (`3.6 * 1.5`); 4 `FrostPillar`s (`8 x 30 x 8`) at `+-60 X, +-50 Z` | `MeteorPounce` leap `Radius = 100` st; `FeralClaws` `18` st; `RidgeMaw` `13` st; `GapCloser.Range = 40` st; Phase 2 shockwave `32` st | `src/shared/BossRoster.luau:39-41,52`; `src/shared/BossAttackCatalog.luau:33-37`; `src/shared/BossBodies.luau:28,55`; `src/server/Services/BossArenas.luau:127-130` |
| Boss comparison (Dragon / Colossus / Sorcerer / Duelist) | `AzureWyrm` (`Scale 2.2`, body `Reach 12.8` st), `SlumberingTitan` (`Scale 3`), `SovereignWu`, `Shen` | `Wyrm`: `140` (Breath), `110` (Leap), `28` (Tail); `Titan`: `240` (Tremor), `135` (Ritual); `Wu`: `140` (Barrage), `130` (Ritual); `Shen`: `90` (Barrage/Wave), `12..28` (melee) | `src/shared/BossAttackCatalog.luau:16-60`; `src/shared/BossRoster.luau:53-56`; `src/shared/BossBodies.luau:38` |

### Footprint comparison and Frostmere recommendations

Why `180 x 180` studs (half-extent `90` studs) is tight for Frostmere bosses:

1. **Camera buffer shrinks playable radius:** `CameraController` pulls out to `MAX_DISTANCE = 16` studs when locked onto a tall boss, and `CameraClearance.crane` triggers once a perimeter wall or pillar squeezes the boom below `12.8` studs (`0.8 * 16`). That cuts the clean camera-free combat half-width on a `180 x 180` pad from `90` to `74` studs.
2. **Baize pillars pinch the outer rim:** `BossBodies.pillars()` places four `8 x 8` `CameraProbe`-colliding frost pillars at `X = +-60, Z = +-50` (`BossBodies.luau:55`, `BossArenas.luau:127`). Between `X = 60` and the `X = 90` perimeter wall only `26` studs of clear floor remain (`30 - 4` half-pillar). One outward dash (`14` studs) plus full camera boom (`16` studs) equals `30` studs, forcing the camera into the wall whenever the player kites behind a pillar.
3. **Boss leap / breath radii exceed half-width:** `VenerableBaize`'s `MeteorPounce` has `Radius = 100` studs (`111%` of the `90`-stud half-width). A dragon-class encounter (comparable to `AzureWyrm`'s `110..140`-stud leap/breath) covers nearly the entire `180`-stud span in one move.

**Recommended Frostmere arena sizes (PROPOSED):**

- **Venerable Baize (`Snowfields` NE beast arena):** **`240 x 240` studs** (`Y` clearance `120` studs). Expands half-width to `120` studs, leaving `56` studs clear outside the `+-60` frost pillars (`2` full `14`-stud dashes + `16`-stud camera boom + `12`-stud margin) and room to out-space a `100`-stud `MeteorPounce` without backing into the fog wall.
- **Frozen Lake / Dragon-scale boss arena (if staged on the lake):** **`280 x 280` to `320 x 320` studs** (`Y` clearance `140` studs). Fits inside the `600`-stud Frozen Lake disk while accommodating `110..140`-stud dragon breath/leap arcs plus `16`-stud camera clearance and rib-arch flanking routes.
- **Observatory courtyard / duelist or miniboss arena:** **`160 x 160` to `180 x 180` studs** clear interior floor (`Y` clearance `100` studs), sized to `2 x LOCK_BREAK_RANGE` (`160` studs) with colonnade piers kept outside the fighting perimeter so `CameraProbe` does not crane during sidesteps.

---

## A6. World Edge Summary and Unverified Numbers

### World edge note

Frostmere sits in the northeast corner of `Overworld.Frame` (`MaxX = -1600`, `MinZ = -9200`). Its north boundary (`z = -9200`) is hidden behind a `300`-stud outer range (`0` visible road points, MEASURED), whereas its east boundary (`x = -1600`) is compressed by `Edge.Scale.E = 2.2` (`~136` studs wide) and is directly visible from `7` of `8` Snowfields roads (closest `1079` studs, MEASURED). `VenerableBaize` at `(-2400, -8200)` has `edgeInset = 700.0` studs (MEASURED), which is safe if expanded to `240 x 240` (edges at `x = -2280`, `z = -8320`), leaving `>540` studs inside the edge foot.

### Items that could not be verified (and why)

1. **Frozen Waterfall Shrine coordinates and dimensions in code:** Not present anywhere in `src/` (`Overworld.luau`, `LandmarkLayout.luau`, `BiomeDressing.luau`, `FrostmereKitRegistry.luau`). Only described qualitatively in `outputs/claude-open-world-2026-11-14/LANDMARK-BUILD-SPEC.md` §4; site `(-2550, -5050)` and heights (`350` cliff / `180` belfry) are **PROPOSED**.
2. **Ice Dragon and Ruined Observatory placement in code:** Neither exists in `src/` yet; coordinates and heights are **PROPOSED** from the existing brief and our terrain survey.
3. **Boss-specific camera distance override:** None found in `src/client/Controllers/CameraController.luau` or `CameraClearance.luau`; all bosses appear to share `MIN_DISTANCE = 8`, `MAX_DISTANCE = 16`, `LOCK_RANGE = 60`, `LOCK_BREAK_RANGE = 80`.
4. **Per-attack boss lunge travel distances:** `src/shared/BossAttackCatalog.luau` stores `Radius` and `Motion = "Lunge" | "Pillar" | "Aerial"` rather than numeric lunge distances; only `GapCloser.Range = 40` (`BossRoster.luau:39`) and attack `Radius` values are defined in data.
5. **Dedicated Ice Dragon boss combat stats:** No Ice Dragon boss exists in `BossRoster.luau` or `BossAttackCatalog.luau`; dragon-class reach figures (`110..140` studs) were taken by analogy from `AzureWyrm` (`MountainAscent`).
6. **In-engine Roblox Studio visual occlusion:** Studio could not be launched (prohibited by task constraints). Sightlines account for `Overworld.heightAt` terrain only, not the `+2`-stud written voxel surface offset, foliage/architecture occlusion, `EnvironmentProfiles` snow fog, or `StreamingTargetRadius = 1024` (`Config.luau:134`) for non-persistent models.

# Titan Underhall: site heights (offline sample)

Scratch script: `work/titan_site_heights.luau` (untracked). Raw output: `work/titan_site_heights.out.txt`.

**Runner note.** Lune is not installed on this PC (`lune: command not found`). The repo's own offline tests run on the plain Luau CLI (`tools/test_overworld_terrain.luau` header, `tools/lune_compat.py:1-5`). The scratch script uses the same CLI and the same `require` pattern. It loads `src/shared/Overworld.luau` and `src/shared/LandmarkLayout.luau` directly, with no Lune APIs.

**Command run** (from the project root):

```
work/bin/luau/luau.exe work/titan_site_heights.luau
```

Exit code 0. Output summary: 43 lines, no assertion failures. The first run had a script bug (the arena lookup needed `.Arena.Center`). It was fixed and rerun. The output below is from the final run.

## Results

**Centre and 13x13 grid** (30-stud step, +/-180 studs around (-3950, -3500))

| Sample | Height (studs) |
|---|---|
| Centre `heightAt(-3950, -3500)` | **241.03** |
| Grid min (169 points) | 232.01 |
| Grid max | 255.40 |
| Grid mean | 243.53 |

**Footprint** (240x240 box at the centre, +/-120 studs)

| Sample | Height (studs) |
|---|---|
| Min, 2-stud step (14,641 points) | 237.47 |
| Min, 1-stud step (about 56,500 points, outside oculus) | **237.46** at (-3967, -3556) |
| Max | 248.75 |
| Mean | 241.81 |
| Oculus centre `heightAt(-3942, -3428)` | 241.96 |

The 1-stud pass confirms the 2-stud minimum. The oculus is centred at (centre.x + 8, centre.z + 72) with radius 22, as the brief states.

**Reserved Arena Centre Y**

- Source: `src/shared/Overworld.luau:301`, `SlumberingTitan`. Centre = (-3950, **246**, -3500), Size 180 x 100 x 180.
- Formula (`Overworld.luau:289-290`): Centre Y = `ceil(heightAt(centre) + 4.5)`.
- Check: `ceil(241.03 + 4.5) = ceil(245.53) = 246`. Matches the reserved Y.
- Implied slab top `Y - 2 = 244`, against a surface of `heightAt + 2 = 243.03`. The formula holds.

**Bellwood basin and TerrainBox** (`src/shared/LandmarkLayout.luau:450-456` for `basinEllipse`, `:48` for `TerrainBox`)

| Point | (x, z) | basinEllipse | > 1 (outside basin) | Inside Bellwood TerrainBox |
|---|---|---|---|---|
| Centre | (-3950, -3500) | 3.168 | yes | no |
| -X -Z corner | (-4080, -3630) | 3.684 | yes | no |
| +X -Z corner | (-3820, -3630) | 4.117 | yes | no |
| -X +Z corner | (-4080, -3370) | 2.401 | yes | no |
| +X +Z corner | (-3820, -3370) | 2.823 | yes | no |

TerrainBox is X -4920..-3360, Z -3160..-1432. Every Titan point has Z below -3160, so all five sit south of it.

## Floor recommendation

Rules: the nave ceiling is floor + 68, the oculus ceiling is floor + 78 (the oculus is open, so it has no rock rule). Require at least 16 studs of rock between the nave ceiling and the lowest surface sample outside the oculus.

```
Rock under lowest sample:  S_min - (floor + 68) >= 16
S_min = 237.46 (1-stud, outside oculus)
  => floor <= 237.46 - 68 - 16 = 153.46
  => floor <= 237.46 - 84 = 153.46
Round down to the 4-stud grid: floor = 152
  check: 152 + 84 = 236 <= 237.46          OK
  rock under lowest sample = 237.46 - 220 = 17.46 >= 16   OK
```

**Recommended hall floor Y = 152.** Ceilings: nave 220, oculus 230 (the oculus is open).

Margin: `Overworld.luau:289-290` says written voxels sit about 2 studs above `heightAt`. The real rock margin is then about 19.5 studs, so 152 is conservative.

The floor sits about 89 studs below the current arena centre (246). The box stays on the shelf until the Underhall is carved below it (`Overworld.luau:298-300`), then drops to the hall floor. This means the arena Y needs changing with the floor. The reserved Y (246) and the hall floor (152) are not the same value.

## Caveats

- Samples come from `Overworld.heightAt`, the canonical base surface. Final terrain also includes the pads and the carve. Re-check in Studio after the Underhall is written.
- The lowest samples are on the shelf's south-east side (about (-3967, -3556)). If the hall footprint is moved, rerun the script.
- Nothing in the code or the saved places was changed. This is a read-only analysis.

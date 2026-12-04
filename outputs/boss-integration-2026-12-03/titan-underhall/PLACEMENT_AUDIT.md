# Titan Underhall: placement audit

Read-only audit, 4 Dec 2026. Paths are repo-relative. Line numbers are from the checked-out tree on `ux/onboarding-overhaul`.

**Not verified in this pass:** no Luau, Lune or Studio run; `Overworld.heightAt` was not evaluated; `tools/assets/upload_batch.py` and `registry_readback.py` were not opened (their steps are cited from the Windows handoff).

## Blockers (settle before any edit)

- **B1. The hall floor Y conflicts with the surface.** The brief gives the floor as "about Y 246" (`outputs/boss-integration-2026-12-03/titan-underhall/BRIEF.md:7`, the same 246 as the reserved centre). But `Overworld.luau:289-290` defines a reserved centre as `heightAt + 4.5`, rounded up. `test_boss_encounters.luau:219-220` requires the slab top to sit within 0.05 to 2 studs of `heightAt + 2`. Together those put the surface near Y 240 to 242 at the centre. A floor at 246 would be about 5 studs above ground, and a 60 to 68 stud ceiling would then float in the air. Either 246 is the dais or spawn height, or the floor should sit near Y 170 to 180. Sample `Overworld.heightAt(-3950, -3500)` offline before fixing `Origin.Y`, the floor, the ceiling and `TerrainBox`.
- **B2. Players on the hall floor would be rescued.** `OverworldTerrain.Verdict` (`src/server/Services/OverworldTerrain.luau:669-679`, `FALL_MARGIN = 24` at line 657) returns "Fell" for any body below the written tile floor minus 24. `OverworldService.luau:570` then asks `Landmarks.lowerFloorAt` and `carvedFloorAt` (`:550-558`) for a lower floor. `LandmarkWorld.lowerFloorAt` (`src/server/Services/LandmarkWorld.luau:97-112`) only knows Landmarks with a `Tunnel` or `Basin`. Without a new branch, every player on the hall floor is teleported to an altar. The fix is a hall branch in `lowerFloorAt` that returns the hall floor Y (the margin is applied by `Verdict`).
- **B3. The ground is void below 8 studs.** `OverworldTerrain.luau:22` (`SHELL = 8`) leaves only 8 studs of solid under the surface. Everything deeper is void, so the carve must fill rock round the hall, not just cut air. The 12-stud watertight shell in `BRIEF.md:88` needs a rock pack step like `LandmarkWorld.packs` (`:461-489`).
- **B4. A Tunnel-less landmark crashes `lowerFloorAt`.** `boreFloorAt` (`LandmarkWorld.luau:75-93`) calls `route(lm.Tunnel)` (`:49-53`), which indexes `t.Path` with no nil check. If the Titan entry sets `BoreCarved` (`:1379`) without a `Tunnel`, `lowerFloorAt` errors on every fall check. Guard `boreFloorAt` for a nil `Tunnel`, or leave the Titan without the `BoreCarved` attribute.

## 1. Upload and registry

- **Upload.** The handoff pipeline is in `outputs/claude-open-world-2026-11-14/handoff/WINDOWS_HANDOFF_2026-11-26.md:68-75`: Blender bake, `vesp_embed.embed`, `glb_split.py`, then `tools/assets/upload_batch.py <ledger> landmark=<dir>` with `ASURA_CLOUD_STUDIO` set to the Development window id (pilot first). `LANDMARK-BUILD-SPEC.md:36` says the same. The ledger is read back by `tools/assets/registry_readback.py`, which rewrites the whole JSON. Merge only the new pieces into `assets/LANDMARK_KIT_UPLOADED.json`.
- **Source manifest.** `tools/blender/landmarks/titan_underhall_pillars.py:374` calls `G.merge_manifest(out, ...)`, writing `assets/source/landmarks/titan_underhall_kit/manifest.json`. That folder currently holds only `renders/`, so no manifest exists yet.
- **Registry generator.** `tools/assets/kit_registry.py`:
  - The `landmark` kit (lines 27-31) lists its packs. `titan_underhall_kit` must be added there.
  - Line 34 marks `landmark` as OPTIONAL. Line 36 sets the manifest path `assets/source/landmarks/{pack}/manifest.json`.
  - Line 39 lets the landmark maps travel in the GLB.
  - Output is `src/shared/LandmarkKitRegistry.luau` (generated; header on line 1). `test_kit_registry.py` holds the fixture.
- **Runtime read.** `VesperholdKit.luau:66` (`Kit.LandmarkModules`) merges `LandmarkKitRegistry` first. `Kit.landmarks()` is at `:67-84`. `loadModel` calls `InsertService:LoadAsset` at `:86-113`.
- **Fields a kit entry needs** (`kit_registry.py:3`):
  - `assets/LANDMARK_KIT_UPLOADED.json`: `modelAssets.<Piece>.assetId`, plus `pieces.<Piece>.<Piece__Sub>` with `MeshId`, `ColorMap`, `NormalMap`, `RoughnessMap`, optional `MetalnessMap`, and optional `center`.
  - `kit_registry.py` fills `Asset` from `modelAssets`. The validator also checks `rbxassetid://` IDs.
- **Piece names.** `titan_underhall_pillars.py:236-238`: `Underhall_PillarStanding`, `Underhall_PillarSnapped`, `Underhall_PillarFallen`. `LandmarkKitRegistry.luau` has no Titan entries yet.
- **Layout entry.** The landmark lives in `src/shared/LandmarkLayout.luau:37` (`Layout.Landmarks`). Bellwood (`:40-48`) is the template: `Region`, `Origin`, `Yaw`, `TerrainBox`, `Pieces`. The Titan needs `Region = "Forest"` and no `Tunnel`.

## 2. Placement and collision

- **Frame and axes.** `LandmarkWorld.frame` (`:38-41`) is `Origin` plus `Yaw`. `kitToWorld` (`:43-46`) maps Blender `(x, y, z)` to `(-x, z, y)` in the frame. `LandmarkLayout.kitToWorld` (`:697-701`) is the same map in plain numbers. The map is a proper rotation (det +1), so rotations convert by conjugation. Yaw 0 puts the Blender +Y dais at Roblox +Z, which matches the north convention in `ArenaFaces.luau:25`.
- **Placement loop.** `World.build` (`:1203`) places `lm.Pieces` at `base * Foot` (`:1225-1234`) with `Fidelity = World.Fidelity`. Pieces have no per-piece `Yaw` (contrast the colossal pack, `:1258-1261`).
- **Fidelity.** `World.Fidelity` (`:23-26`) makes `Stone` PRECISE, so a Titan piece would cook a precise mesh collider unless it is placed with `Fidelity = {}`. The colossal pack does exactly that (`:1250`, `:1261`). `warmList` (`:1166-1189`) must match.
- **Collision rule.** `VesperholdKit.place` (`:309`) sets `collides` as `fid ~= nil` when a Fidelity table is passed (`:27-28`). Non-core roles fall back to Box (`:31`). So a mesh collides only if its role is in the Fidelity table.
- **Primitive colliders are not supported.** `titan_underhall_pillars.py:371` writes `colliders` (shape, size, position, quat_wxyz) into the manifest. A search of `src/` finds no reader. Support has to be added. The precedents are:
  - `World.blockers` (`LandmarkWorld.luau:313-327`): invisible Box Parts in kit axes, placed at `:1304`. It handles Box only.
  - `World.colossalTempleCollision` (`:501-531`): invisible solid Parts from the temple frame, placed at `:1267-1268`.
  - Add `World.kitColliders(lm)` beside `blockers`. Read the manifest collider list (or an equivalent `lm.Colliders` in `LandmarkLayout`). Build a `Part`, with `Shape = Enum.PartType.Cylinder` for cylinders. The manifest's size[0] is the cylinder length along local X (`titan_underhall_pillars.py:19-20`). Convert position and rotation with the same `(-x, z, y)` map. Call it from `build()` next to line 1304, under `placed > 0`.
- **Pillar inputs.** `titan_underhall_pillars.py:97`, `:187-188` and `:199` produce the Cylinder and Box colliders, with rotations `ry = pi/2` for cylinders. The conversion must carry the rotation, not just the centre.
- **Ring pillars, blockout cross-check.** `tools/blender/landmarks/titan_underhall.py:208-209` puts the four ring pillars at Blender `(+-52, 18)` and `(+-52, -46)`, matching `BRIEF.md:89`.

## 3. Terrain void and carve

- **Gate.** `LandmarkWorld.build` waits for the tiles under the landmark's `TerrainBox` before carving: `groundArea = "Landmark_" .. id` (`:1327`) and `waitReady(groundArea)` (`:1336`). `OverworldService` writes those tiles and sets `GroundReadySeconds_<area>` (`:629-653`). `Ready("Landmark_" .. id)` is at `:726`. Without that wait, the generator refills the carve.
- **Bellwood carve order** (`:1336-1385`):
  1. `World.packs` fills Rock from `c.Y - 18` to `min(c.Y + Radius + 10, ground - 1)` (`:461-489`).
  2. `World.basin` (`:163`) fills the basin and rim.
  3. `World.carves` cuts Air along the bore in `CarveStep = 3` slices (`:56-73`, `:10`).
  4. The lake, approach, gate, and cavern follow.
  5. `BoreCarved` (`:1379`), then the `AsuraCarvedSeconds` attribute (`:1381`).
  6. The "terrain carved ... after the build began" log is at `:1383`. It prints only when `warm` is set (`:1382`).
- **Titan carve.** No Titan code path exists yet. Add a block gated `placed > 0 and lm.Hall and waitReady(groundArea)`, after `:1336`:
  - a Rock shell round the hall (floor minus 18 up to the surface minus 1, footprint plus 12 studs);
  - Air for the hall in slabs of up to about 16 studs, with `task.wait()` yields on the `YieldVolume` budget (`:123`);
  - an Air shaft for the oculus, through the crust and the shell;
  - the cleft and tunnel as `carves`-style slices.
- **Conflict with Bellwood: none found.**
  - Bellwood's `TerrainBox` is X -4920..-3360, Z -3160..-1432 (`LandmarkLayout.luau:48`). The Titan box ends at about Z -3350 (placeholder), roughly 190 studs short of it.
  - Bellwood's basin is centred 750 studs behind its origin, width 1400, depth 1120 (`:73`, `:425-429`). By hand, the Titan centre gives an ellipse value of about 3.2, outside. Recheck with `Layout.basinEllipse` offline.
  - `SliceDressingService.luau:54` uses `carvedSurface`, which returns nothing outside basins. No effect.
- **Terrain box.** Placeholder: about X -4100..-3740, Z -3650..-3350. That is the 240 hall plus shell plus the 50-stud sinkhole and the cleft to the east. Derive the final box from the Blender bounds plus the 8-stud margin in `LandmarkLayout.luau:44-47`.
- **Volume.** A 240 x 240 x 70 hall is about 4 million studs cubed. Write it in slabs with yields, as `packs` and `carves` already do.

## 4. Arena move

- **Data.** `src/shared/Overworld.luau:301`: `SlumberingTitan = { Region = "Forest", Arena = { Center = v(-3950, 246, -3500), Size = v(180, 100, 180) } }`. The comment at `:296-300` already says the box "drops to the hall floor" once the Underhall is carved.
- **Inactive path.** `Overworld.luau:2092-2097` gives inactive bosses `Spawn = Center` with `Yaw = 180`, sets `Inactive`, and clears the fog gate. `BossArenas.build` skips Inactive bosses (`src/server/Services/BossArenas.luau:141`). So no floor or walls are built for the Titan today.
- **Test that breaks.** `tools/test_boss_encounters.luau:217-222` asserts `gap = c.Y - 3 + FloorLift - (heightAt + 2)` lies in [0.05, 2] for every reserved site. An underground floor fails this by about 70 studs. The `FloorLift` is `Arenas.FloorLift = 1` at `BossArenas.luau:29`.
  - Fix: add a site flag (for example `Hall = "Landmark_TitanUnderhall"`) and branch the test. For a Hall site, assert the floor top is inside the landmark's `TerrainBox` and at least 40 studs under `heightAt`, and that the hall ceiling is at or below the surface.
- **Tests that stay safe.** `test_live_world_mechanics.luau:449-452` compares X and Z only. The clearance checks in `test_landmark_layout.luau:316` and `:765-770` and `test_overworld_terrain.luau:429-433` use X and Z. Keep X and Z fixed when moving the site.
- **Surface dressing.** `BiomeDressing.luau:2362` (`arena(ra.Arena)`) excludes each reserved box. If `arena()` uses the full Y extent, Centre Y 170 with `Size.Y = 100` reaches only Y 120 to 220. That misses the surface near the sinkhole (around Y 240). Use a taller `Size.Y`, or check `arena()` first.
- **Spawn and floor offsets.**
  - `BossArenas.luau:168-171` puts the floor top at `spawn.Y - 2`.
  - `BossBodies.luau:174` uses `Base = spawn.Y - 3`.
  - The one-stud gap already exists for Baize. For the hall, set `Center.Y` so the kit floor top equals `Center.Y - 3`, and skip the slab.
- **Walls and approach** (`src/shared/ArenaFaces.luau`, used by `BossArenas.luau:187-196`):
  - `Faces.walls` builds four perimeter pieces: `WallHeight = 100` (`:12`), `Aperture = 26` (`:11`), Y offset 48 (`:37`, `:45`).
  - `entrance or "+Z"` (`:25`) defaults the open face to north.
  - `Bounds.Entrance` is typed at `WorldDefinitions.luau:22`.
  - The walls are `ForceField` material (`BossArenas.luau:192-194`), which would show inside the hall.
  - Activation also needs a `FogGate` (`WorldDefinitions.luau:967-973` asserts its arena). The Overworld code deleted the Titan's gate (`Overworld.luau:2097` (the first clear is at `:2088`)), so a new one is required.
  - The south vestibule is the entrance, so set `Entrance = "-Z"`. Make the ring walls invisible (Transparency 1) or replace them with invisible collision boxes, as `Blockers` does.
  - Skip the floor slab (`BossArenas.luau:171`) when the kit supplies the floor.

## 5. `BossBodies.pillars`: every caller

`src/shared/BossBodies.luau:168-178`. It returns `{}` unless `boss.Archetype == "Beast"` (line 169). For Beast it returns four columns at `Arena.Center + (+-60, +-50)` with `Half = 4`, `Top = 30`, `Base = Spawn.Y - 3`.

| Caller | Lines | What it does with the list | Effect of a Colossus branch |
|---|---|---|---|
| `AIService.luau:1457` | assigned once per boss agent; the type is at `:95`, reset at `:1255` | Stored in `agent.Pillars`, read by `moveTo` (`:548-558`), which calls `Bodies.steer` (`BossBodies.luau:187`) on every walk | Good: walks bend round the kit pillars. Half and Top must match the kit (4.5 to 5.5 half-width on the 11 x 11 plinths, 46 to 54 tall). |
| `BossArenas.luau:200-207` | builds one `FrostPillar` Part per entry, `WorldGeometry`, plus `Ruin_Pillar` decor for BambooPass only (`:204-206`) | Visible frost columns, 8 x 30 studs | Bad: it would add frost columns on top of the kit pillars. Split the function (below). |
| `BossMotion.luau:22-35` (`pillarPerch`) | called from `Motion.begin` at `:119` for every kind | Picks a perch on a pillar top (`:29-32`), else falls back to a mid-air point (`Motion.clamp(...)` with `+50, +31, -50`) | Only `kind == "Pillar"` uses the perch (`:121-122`, `:139-148`). The Titan's `GapCloser` is `"Lunge"` (`BossRoster.luau:62`, `:46`), and its attacks (`BossAttackCatalog.luau:38-42`) have no Pillar move. `MeteorPounce` (`:34`) is Baize's. So the Titan never reaches the Pillar branch today. Future risk: a Pillar move would perch the Titan on a kit pillar. |
| `tools/test_boss_presentation.luau:303-304` | asserts four pillars for `VenerableBaize` and that `BossArenas.luau` contains `Bodies.pillars(boss)` | Test only | Leave Beast output unchanged. If the `BossArenas` call changes, update the string match on line 304. |

**Recommended split.** Keep `Bodies.pillars` for Beast and BossArenas. Add `Bodies.steerPillars(boss)` for steering, which returns the Beast set or the Colossus set. Point `AIService.luau:1457` at it. Point `BossMotion.pillarPerch` at the Beast-only function, or add a `Perch = false` flag, so the Titan never perches. Leave `BossArenas.luau:200` on Beast. The Colossus positions are `ring centre + (+-52, 18)` and `ring centre + (+-52, -46)` (see `BRIEF.md:89`). The `+-1` loop in `:168-176` cannot express them. Add an offline test first.

## 6. Risks and ordered steps

Risks:
- The floor Y is unresolved (B1), and everything else depends on it.
- The fall-rescue loop (B2) would teleport every player on the hall floor, so it must be checked in Play.
- The hall carve (B3, B4) and the volume (about 4 million studs cubed) need Studio timing checks.
- Visible frost columns (section 5) and ForceField walls (section 4) would ruin the look if the wrong path is used.
- The collider conversion (section 2) must be checked on a live Part.
- The base-Y mismatch of one stud (section 4) affects steering, not the floor.

Ordered steps (smallest safe first):

1. **Offline.** Sample `Overworld.heightAt` at the centre, then fix the floor, ceiling, `Origin` and `TerrainBox` in the brief. No Studio needed.
2. **Offline.** Run the Blender pillar script to produce the manifest. Add Roblox-axis conversion for colliders, with a Lune test.
3. **Offline.** Add `titan_underhall_kit` to `kit_registry.py` (lines 27-31) and to `test_kit_registry.py`. Run `kit_registry.py landmark --check`.
4. **Needs Studio or the Development place.** Upload one pilot piece with `upload_batch.py`, read it back with `registry_readback.py`, merge into `assets/LANDMARK_KIT_UPLOADED.json`, and regenerate `LandmarkKitRegistry.luau`.
5. **Offline.** Add `TitanUnderhall` to `LandmarkLayout.Landmarks` (`:37`) with no `Tunnel`. Extend the Lune layout test.
6. **Offline.** In `LandmarkWorld.luau`: add `kitColliders` (near `:313`), set `Fidelity = {}` for Titan pieces (`:1226-1234`, `:1166-1189`), add the hall branch to `lowerFloorAt` (`:97-112`), and guard `boreFloorAt` for a nil `Tunnel` (`:75`). Add the hall carve after `:1336`.
7. **Offline.** Add the Hall flag to the site (`Overworld.luau:301`), branch `test_boss_encounters.luau:217-222`, and run the test. Check `BiomeDressing.luau:2362`.
8. **Offline.** Add `Bodies.steerPillars` for the Colossus, point `AIService.luau:1457` at it, and keep `BossMotion` and `BossArenas` on Beast. Update `test_boss_presentation.luau:303-304`. Add a new offline test.
9. **Needs Studio.** Play check: the carve time, that the hall floor is not a fall, the pillar walls and wall stop, the dais step-down, and the camera. Run single-client and two-player on Windows, and record the two results separately.
10. **Needs Studio.** Only then wire the activation: a FogGate, `Entrance = "-Z"`, invisible ring walls, and no slab. Do it after the Play check passes.
11. **Needs Studio.** After Play verification, Save to Roblox to the Development place 118614906972571 (universe 10777041159). Never Publish.

Run `ASURA_BUILD_OUTPUT=work/verify.rbxlx bash tools/verify_all.sh` after any code change.

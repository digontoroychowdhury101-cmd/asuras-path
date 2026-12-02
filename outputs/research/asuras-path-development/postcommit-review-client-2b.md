Commit reviewed: e020ade (parent 9853a1f)
Date: 2026-12-02
Files reviewed: 18

## 1. SakuraHud.luau
No findings.

## 2. SakuraMinimap.luau
No findings.

## 3. SakuraCompass.luau
No findings.

## 4. MinimapRoute.luau
No findings.

## 5. WaypointMarker.luau
No findings.

## 6. WorldMapController.luau
No findings.

## 7. ObjectiveController.luau
- **low** `src/client/Controllers/ObjectiveController.luau:15-21` (line 21 added in `e020ade`; lines 15–20 pre-existing `--!strict` issue)
  Quoted line:
  `local Quest = require(ReplicatedStorage.AsurasPath.Shared.QuestRules)`
  What goes wrong: In a `--!strict` module, dot-indexing `ReplicatedStorage.AsurasPath.Shared.*` fails strict typechecking because `ReplicatedStorage` has no `.AsurasPath` property, and if `QuestRules` (or one of the sibling modules on lines 15–20) has not finished replicating when the client boots, the dot index throws a runtime error.
  Smallest fix: Save the `Shared` folder resolved with `WaitForChild` on line 10 and load each module with `:WaitForChild("<Name>") :: ModuleScript`.

## 8. HudVisibility.luau
No findings.

## 9. SpellHud.luau
- **low** `src/client/Controllers/SpellHud.luau:11` (pre-existing `--!strict` issue)
  Quoted line:
  `local C = require(script.Parent.CombatHudStyle)`
  What goes wrong: In a `--!strict` module, dot-indexing `script.Parent.CombatHudStyle` fails strict typechecking because `script.Parent` has type `Instance?`, and can error at startup if `CombatHudStyle` has not replicated yet.
  Smallest fix: Resolve `script.Parent:WaitForChild("CombatHudStyle") :: ModuleScript` before `require`, matching lines 5–8.

## 10. EnvironmentController.luau
- **medium** `src/client/Controllers/EnvironmentController.luau:123-128` (changed in `e020ade`)
  Quoted lines:
  `local clock = Controller.sunStep(values.ClockTime, Lighting.ClockTime)`
  `if clock then Lighting.ClockTime = clock end`
  What goes wrong: Whenever the overworld `composed` path runs, `sunStep` snaps `Lighting.ClockTime` straight to the target hour in a single frame. Starting or ending an overworld boss fight at night (for example jumping between 2:00 and `Combat:Forest` at 14.4), or entering daytime overworld from the Sanctuary or Depths, switches full sunlight on or off in 0 s — breaking the `EffectsPreference` 0.35 s minimum ramp and 0.05 luminance change cap.
  Smallest fix: Keep single-frame `sunStep` snaps for small clock drift (such as under 0.1 hours), and step or ease larger hour jumps across ticks over at least `EffectsPreference.MinRamp` (or `2.4` s when `entering`), using the shortest path around 24 hours.
- **low** `src/client/Controllers/EnvironmentController.luau:7-11, 98` (pre-existing `--!strict` issue)
  Quoted line:
  `local Profiles = require(Shared.Shared.EnvironmentProfiles)`
  What goes wrong: `Shared` comes from `WaitForChild("AsurasPath")` (type `Instance`), so dot-indexing `Shared.Shared.*` on lines 7–10 and 98 (and `script.Parent.ArenaAsh` on line 11) fails `--!strict` typechecking and can error on client boot if a module has not replicated yet.
  Smallest fix: Resolve the `Shared` folder and each module with `:WaitForChild(...) :: ModuleScript` before `require`.

## 11. FoliageWind.luau
- **low** `src/client/Controllers/FoliageWind.luau:10` (pre-existing `--!strict` issue)
  Quoted line:
  `local Effects = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.EffectsPreference)`
  What goes wrong: Dot-indexing `ReplicatedStorage.AsurasPath.Shared.EffectsPreference` fails `--!strict` typechecking and can throw a missing-child error if `AsurasPath` has not finished replicating when the script loads.
  Smallest fix: Resolve each child with `:WaitForChild(...) :: ModuleScript` before `require`.

## 12. FighterAnimations.luau
- **low** `src/client/Controllers/FighterAnimations.luau:22-33` (pre-existing `--!strict` issue)
  Quoted lines:
  `local Shared = game:GetService("ReplicatedStorage").AsurasPath`
  `local Catalog = require(Shared.Shared.AnimationCatalog)`
  What goes wrong: Dot-indexing `ReplicatedStorage.AsurasPath`, `Shared.Shared.*`, `Shared.Simulation.*`, and `script.Parent.*` on lines 22–33 fails `--!strict` typechecking and can error on client boot if a module has not finished replicating.
  Smallest fix: Resolve each folder and module with `:WaitForChild(...) :: ModuleScript` before `require`.

## 13. BossMusic.luau
- **low** `src/client/Controllers/BossMusic.luau:4` (pre-existing `--!strict` issue)
  Quoted line:
  `local Audio = require(script.Parent.SpatialAudio)`
  What goes wrong: In a `--!strict` file, dot-indexing `script.Parent.SpatialAudio` fails strict typechecking because `script.Parent` is `Instance?`, and can error at startup if `SpatialAudio` has not replicated yet.
  Smallest fix: Resolve `script.Parent:WaitForChild("SpatialAudio") :: ModuleScript` before `require`.

## 14. LandscapeBudget.luau
- **low** `src/client/Controllers/LandscapeBudget.luau:10-12` (pre-existing `--!strict` issue)
  Quoted lines:
  `local Shared = game:GetService("ReplicatedStorage").AsurasPath.Shared`
  `local Effects = require(Shared.EffectsPreference)`
  What goes wrong: Dot-indexing `ReplicatedStorage.AsurasPath.Shared` and its child modules fails `--!strict` typechecking and can error on client boot if the folder or modules have not finished replicating.
  Smallest fix: Resolve `AsurasPath`, `Shared`, `EffectsPreference`, and `WorldMap` with `:WaitForChild(...) :: ModuleScript`.

## 15. DuoBars.luau
No findings.

## 16. PlateLayout.luau
- **high** `src/client/Controllers/PlateLayout.luau:55-64` (lines 57–60 edited in `e020ade`; underlying loop condition pre-existing)
  Quoted lines:
  `while moved do`
  `	moved = false`
  `	for i, otherY in placedY do`
  `		if math.abs(placedX[i] - c.X) < Layout.Gap.X and math.abs(otherY - y) < Layout.Gap.Y and c.Y - (otherY - Layout.Gap.Y) <= Layout.MaxLift then`
  `			y = otherY - Layout.Gap.Y`
  `			moved = true`
  `			break`
  What goes wrong: `EnemyBars.luau:58` feeds raw `Camera:WorldToViewportPoint` coordinates for every hostile within range, including foes above the top of the screen or behind the camera where `Y < 0` (and lifting stacked plates near the top of the screen also produces negative `otherY`). When `otherY` is negative (for example `-59.2344504591238` with a second foe at `c.Y = -60`), IEEE-754 float64 rounding of `otherY - 46` rounds toward zero so `math.abs(otherY - y)` stays strictly less than `46`. The `while moved do` loop then writes the exact same `y` on every pass forever, freezing the client on that frame.
  Smallest fix: Compute `local nextY = otherY - Layout.Gap.Y` and require `nextY < y` (and cap the loop to at most `#placedY` passes) before lifting `y = nextY`.

## 17. TargetPlate.luau
- **low** `src/client/Controllers/TargetPlate.luau:8` (pre-existing `--!strict` issue)
  Quoted line:
  `local C = require(script.Parent.CombatHudStyle)`
  What goes wrong: Dot-indexing `script.Parent.CombatHudStyle` fails `--!strict` typechecking because `script.Parent` has type `Instance?`, and can error at startup if `CombatHudStyle` has not replicated yet.
  Smallest fix: Resolve `script.Parent:WaitForChild("CombatHudStyle") :: ModuleScript` before `require`, matching line 7.

## 18. VitalsTags.luau
No findings.

## Summary

| File | Findings | Highest Severity |
| --- | ---: | --- |
| SakuraHud.luau | 0 | none |
| SakuraMinimap.luau | 0 | none |
| SakuraCompass.luau | 0 | none |
| MinimapRoute.luau | 0 | none |
| WaypointMarker.luau | 0 | none |
| WorldMapController.luau | 0 | none |
| ObjectiveController.luau | 1 | low |
| HudVisibility.luau | 0 | none |
| SpellHud.luau | 1 | low |
| EnvironmentController.luau | 2 | medium |
| FoliageWind.luau | 1 | low |
| FighterAnimations.luau | 1 | low |
| BossMusic.luau | 1 | low |
| LandscapeBudget.luau | 1 | low |
| DuoBars.luau | 0 | none |
| PlateLayout.luau | 1 | high |
| TargetPlate.luau | 1 | low |
| VitalsTags.luau | 0 | none |
| **Total** | **10** | **high** |

Notes on verification:
- Static code review, `git diff 9853a1f e020ade`, deprecated-API scan, and `luau-compile --null` syntax compilation passed on all 18 files.
- The `PlateLayout.luau` infinite-loop reproducer (`otherY = -59.2344504591238`, `c.Y = -60`) was confirmed in IEEE-754 float64 arithmetic.
- Full `--!strict` typechecking with Roblox Studio engine definitions, Studio integration, runtime visuals, and multiplayer tests were **unverified** (read-only review; Roblox Studio was not opened).

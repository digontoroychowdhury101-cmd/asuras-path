Commit reviewed: e020ade (parent 9853a1f)
Date: 2026-12-02
Files reviewed: 14

## 1. BossHud.luau
No findings.

## 2. CombatVfx.luau
- **medium** `src/client/Controllers/CombatVfx.luau:107-108` (pre-existing in `Vfx.burst`, adjacent to the commit's changes; the new `Vfx.thrust` obeys the no-flash rule)
  Quoted lines:
  `flash.Color, flash.Range, flash.Brightness, flash.Parent = color, 10, Comfort.flash(3), p`
  `Tween:Create(flash, TweenInfo.new(0.1), { Brightness = 0 }):Play()`
  What goes wrong: Every non-blood hit spawns a 10-stud `PointLight` that snaps on at brightness 3 (1.05 even with Reduced Flashes) and drops to 0 in 0.1 s. That is faster than the 0.35 s minimum ramp in `EffectsPreference.luau`, so rapid melee combos or parry exchanges strobe the character and nearby floor.
  Smallest fix: Remove the `PointLight` from `Vfx.burst`, or ramp it in and out with eased tweens of at least `Comfort.MinRamp` (0.35 s) at low brightness so it never spikes.

## 3. SpellVfx.luau
- **medium** `src/client/Controllers/SpellVfx.luau:69-70` (light creation is pre-existing; line 70 was edited in `e020ade`)
  Quoted lines:
  `local light=Instance.new("PointLight");light.Color=color;light.Range=10;light.Brightness=2;light.Parent=hand`
  `Debris:AddItem(light,duration);items[light]=true`
  What goes wrong: Casting a spell snaps a 10-stud `PointLight` straight to brightness 2 with no ramp, ignoring `EffectsPreference`, and snaps it off after `duration` (as short as 0.1 s on line 62) or on interrupt. Repeated cast starts or interrupts can strobe the caster's surroundings faster than the 0.35 s minimum ramp.
  Smallest fix: Tween `light.Brightness` up from 0 and back down over at least `EffectsPreference.MinRamp` (0.35 s) and scale brightness through `EffectsPreference.flash`, or remove the `PointLight`.
- **low** `src/client/Controllers/SpellVfx.luau:8` (pre-existing `--!strict` type issue)
  Quoted line:
  `local Assets=require(Shared.Shared.PresentationAssets)`
  What goes wrong: `Shared` comes from `WaitForChild("AsurasPath")`, whose type is `Instance`, so dot-indexing `.Shared.PresentationAssets` fails `--!strict` typechecking and can error at startup if the `Shared` folder has not replicated yet.
  Smallest fix: Resolve `Shared:WaitForChild("Shared"):WaitForChild("PresentationAssets") :: ModuleScript` before `require`.

## 4. WeaponTrails.luau
No findings.

## 5. BossEffects.luau
No findings.

## 6. BillboardFx.luau
No findings.

## 7. SkillKit.luau
No findings.

## 8. SunForms.luau
No findings.

## 9. BlazingSunShow.luau
- **high** `src/client/Controllers/BlazingSunShow.luau:117-123` (pre-existing, untouched by `e020ade`'s flash pass)
  Quoted lines:
  `Ink.splatter(cast.Trove, 0.05)`
  `Kit.after(cast.Trove, 0.055, function() Ink.shards(cast.Trove, 0.06) end)`
  `Kit.after(cast.Trove, 0.115, function() Manga.groundFlash(cast.Trove, 0.1) end)`
  `Kit.after(cast.Trove, 2.67, function() Canvas.wash(cast.Trove, 0.45) end)`
  `Kit.after(cast.Trove, 3.12, function() Canvas.sunFrame(cast.Trove, 0.42) end)`
  What goes wrong: On release, three opaque full-screen overlays flash back to back in 0.215 s: black/red/white (`Ink.splatter`, 0.05 s), warm white (`Ink.shards`, 0.06 s), and black/white (`Manga.groundFlash`, 0.10 s), re-cutting every 1/30 s with no ramp. At +2.67 s and +3.12 s, `Canvas.wash` and `Canvas.sunFrame` also snap opaque full-screen orange/yellow layers on in 0 s and hard-cut them off. All five bypass `ImpactFrame` and break the `EffectsPreference` budget (at most 0.05 relative luminance change and at least 0.35 s eased ramps), causing a full-screen strobe.
  Smallest fix: Route the three release beats through `Screen.frame` (which obeys the 0.05 luminance cap and 0.35 s eased ramp), and either remove `Canvas.wash`/`Canvas.sunFrame` or fade them in and out over at least 0.35 s within the luminance cap.
- **high** `src/client/Controllers/BlazingSunShow.luau:135, 146` (pre-existing, adjacent to the `e020ade` streaming guards)
  Quoted lines:
  `if cast.Bag.Void then Stage.tint(cast.Trove, cast.Bag.Void, rgb(96, 26, 10), 0.05) end`
  `if cast.Own and cast.Bag.Void then Stage.tint(cast.Trove, cast.Bag.Void, rgb(8, 4, 3), 0.3) end`
  What goes wrong: The Neon void walls fill the entire background around the caster. Snapping them from near-black `rgb(4, 2, 2)` to red-orange `rgb(96, 26, 10)` in 0.05 s (and back in 0.3 s) is faster than the 0.35 s minimum ramp and shifts background luminance far past 0.05.
  Smallest fix: Raise both durations to at least `EffectsPreference.MinRamp` (0.35 s) and pick a darker ember wall color that stays within the 0.05 luminance change cap.
- **medium** `src/client/Controllers/BlazingSunShow.luau:94-95` (inside the `e020ade` diff hunk)
  Quoted lines:
  `Kit.tween(tension, burst, w * 0.11, { Size = UDim2.fromScale(16, 16) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)`
  `Kit.light(chest, Sun.Burst[3], 30, 6)`
  What goes wrong: Near the end of startup, a 30-stud `PointLight` snaps straight to brightness 6 (ignoring `EffectsPreference`) while a bright 16-stud starburst fills the close-up camera. When release fires (`line 106`), `Kit.clean(cast.Bag.Tension)` kills both in one frame, producing a sharp bright flash.
  Smallest fix: Scale the light with `EffectsPreference.flash`, ramp it up from 0 over at least 0.35 s, and ease it back down instead of snapping it on and off.

## 10. VoidStage.luau
- **high** `src/client/Controllers/VoidStage.luau:100, 117, 131-132` (pre-existing, surrounding the `e020ade` restore change)
  Quoted lines:
  `local unhide = blackout(keep)`
  `local wall = Kit.part(folder, "VoidWall", color, s[1], CFrame.new(mid + s[2]))`
  `void.Restore()`
  `for _, w in void.Walls do w:Destroy() end`
  What goes wrong: `Stage.void` hides the lit world and spawns opaque black Neon walls around the camera in 0 s, and `Stage.remove` destroys those walls and snaps the lit world back in 0 s. In a bright outdoor area, the whole screen cuts hard from daylight to black and back, breaking both the 0.05 luminance cap and the 0.35 s minimum ramp.
  Smallest fix: Fade the void walls in from `Transparency = 1` over at least `Comfort.MinRamp` (0.35 s) before hiding the world, and restore the world before fading the walls back out over `Comfort.MinRamp`.
- **medium** `src/client/Controllers/VoidStage.luau:125-127` (pre-existing)
  Quoted line:
  `for _, w in void.Walls do Kit.tween(trove, w, seconds, { Color = color }) end`
  What goes wrong: `Stage.tint` lets callers change the full-viewport Neon void walls in under 0.35 s (for example 0.05 s in `BlazingSunShow.luau:135`) with no brightness cap, flashing the entire background.
  Smallest fix: Clamp the tween duration to `math.max(Comfort.MinRamp, seconds)` using `Enum.EasingStyle.Sine, Enum.EasingDirection.InOut`, and limit how far the wall color can shift in luminance.

## 11. EnemyDissolve.luau
No findings.

## 12. BossCinematics.luau
No findings.

## 13. ImpactFrame.luau
- **medium** `src/client/Controllers/ImpactFrame.luau:82-84` (added in `e020ade`)
  Quoted lines:
  `local amplitude = Effects.gradeAmplitude(want)`
  `local share = (if amplitude > 0 then math.min(1, room(cc) / amplitude) else 1) * Effects.flash(1)`
  `local cost = amplitude * share`
  What goes wrong: `move` measures each target grade only from neutral and excludes `cc`'s own current hold via `room(cc)`. If a cast transitions the same `ColorCorrectionEffect` from a brightening grade (`+0.05` luminance, such as `Stage.Grades.White`) straight to a darkening grade (`-0.05` luminance, such as `Stage.Grades.Ember`), relative luminance swings by up to 0.10 in a single 0.35 s tween — twice `EffectsPreference.LuminanceCap`.
  Smallest fix: Measure the step amplitude from `cc`'s current values (or cap brightening and darkening shifts so the delta between old and new grades cannot exceed `Effects.LuminanceCap` in one move).

## 14. SkillFx.luau
- **low** `src/client/Controllers/SkillFx.luau:138` (added in `e020ade`)
  Quoted line:
  `Kit.tween(trove, shell, rise, { Transparency = 1 - Comfort.flash(Comfort.LuminanceCap) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)`
  What goes wrong: `Fx.flash` always takes the full `Comfort.LuminanceCap` (0.05) on its own without checking how much budget `ImpactFrame` already holds. When `BlazingSunShow.release` spawns the 26-stud sphere over the caster while `cast.Bag.Grade` already holds 0.05, pixels covered by the sphere can shift by up to 0.10 relative luminance.
  Smallest fix: Expose a budget reservation helper from `ImpactFrame` (or a shared budget module) and scale the pressure wave's peak opacity to the remaining room instead of the full `Comfort.LuminanceCap`.

## Summary

| File | Findings | Highest Severity |
| --- | ---: | --- |
| BossHud.luau | 0 | none |
| CombatVfx.luau | 1 | medium |
| SpellVfx.luau | 2 | medium |
| WeaponTrails.luau | 0 | none |
| BossEffects.luau | 0 | none |
| BillboardFx.luau | 0 | none |
| SkillKit.luau | 0 | none |
| SunForms.luau | 0 | none |
| BlazingSunShow.luau | 3 | high |
| VoidStage.luau | 2 | high |
| EnemyDissolve.luau | 0 | none |
| BossCinematics.luau | 0 | none |
| ImpactFrame.luau | 1 | medium |
| SkillFx.luau | 1 | low |
| **Total** | **10** | **high** |

Notes on verification:
- Static code review, `git diff 9853a1f e020ade`, deprecated-API scan, and `luau-compile --null` syntax compilation passed on all 14 files.
- Full `--!strict` typechecking with Roblox Studio engine definitions, Studio integration, runtime visuals, and multiplayer tests were **unverified** (read-only review; Roblox Studio was not opened).

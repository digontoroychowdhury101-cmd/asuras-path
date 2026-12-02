# FireStorm Screen Grade Opinion (Blazing Sun)

Read-only code review (3 Dec 2026). Live Studio look and exact phone timings are unverified.

## 1. What the code does today (facts)

Blazing Sun (`BlazingSunAwakening`) is a player sorcery, not one of Shen's attacks (`src/simulation/SpellSchema.luau:53`, `src/client/Controllers/SkillShowcase.luau:16`, `src/shared/BossAttackCatalog.luau:16-32`). `FireStorm` and the screen grade run only for the player casting it (`src/client/Controllers/BlazingSunShow.luau:135,139`).

1. **Duotone holds through the whole firestorm.** At startup, Blazing Sun creates one screen grade and settles it to `Duotone` (`BlazingSunShow.luau:69,72`):
   > `cast.Bag.Grade = Screen.grade(cast.Trove)` (`BlazingSunShow.luau:69`)
   > `Screen.settle(cast.Trove, cast.Bag.Grade, Stage.Grades.Duotone, 0.04)` (`BlazingSunShow.luau:72`)
   `Duotone` (`{ Brightness = -0.04, Contrast = 0.6, Saturation = -1, TintColor = rgb(255, 120, 62) }`, `src/client/Controllers/VoidStage.luau:19`) stays active until `3.55 s` after release, when `Ember` takes over (`BlazingSunShow.luau:32,147,156`).
2. **Duotone fills almost the whole mood budget.** Fast flashes keep a `0.05` luminance cap and `0.35 s` minimum ramp (`src/shared/EffectsPreference.luau:27-28`). Slow mood grades share one `0.55` cap, `0.40 s` ramp, `1.0 s` reversal hold, and `0.75` red ceiling (`EffectsPreference.luau:30-33`). On default settings, `Duotone` keeps `68.55%` (`702/1024`, `src/client/Controllers/ImpactFrame.luau:153`) and reserves `0.5497` of `0.55` (`ImpactFrame.luau:263,272`), leaving `0.0003` of room (`ImpactFrame.luau:58-64`).
3. **FireStorm's own grade gets 0% on default settings, not 3%.** `Storm.engulf(cast.Trove, 2.45)` runs `+0.22 s` to `+2.67 s` after release (`BlazingSunShow.luau:139`), fully inside Duotone. It creates a second grade instead of reusing `cast.Bag.Grade` (`src/client/Controllers/FireStorm.luau:96-97`):
   > `local grade = Screen.grade(trove)` (`FireStorm.luau:96`)
   > `Screen.settle(trove, grade, PEAK_GRADE, ramp)` (`FireStorm.luau:97`)
   With only `0.0003` left, even `1/1024` of `PEAK_GRADE` (`FireStorm.luau:21`, delta `0.0016`) or `COOL_GRADE` (`FireStorm.luau:22`, delta `0.00033`) does not fit, so both get `0.00%`. (The "about 3%" note in `outputs/research/asuras-path-development/PLAN.md:296` matches `PEAK_GRADE` alone under a `0.05` cap, `3.2%`.)
4. **Reduced Flashes accidentally makes FireStorm brighter.** When `ReducedFlashes` is on, Duotone scales by `FlashFloor = 0.35` (`EffectsPreference.luau:19`, `ImpactFrame.luau:247`) and drops to `0.2477` cost. That frees `0.3023` of room, so FireStorm's `PEAK_GRADE` jumps from `0.00%` up to `7.66%` (`cost = 0.1098`).
5. **The 3D fire carries the blast.** FireStorm spawns 34 flame balls, 18 sparks, 260/s flame particles, 30/s smoke particles, and `BlurEffect` `Size = 9` (`FireStorm.luau:49-77,153-156`), alongside `Stage.bloom` (`BlazingSunShow.luau:71`) and `Canvas.emerge` (`BlazingSunShow.luau:140`). Its three unused `Screen.settle` calls (`FireStorm.luau:97,101,105`) still run the 3,375-probe search on first cast (`ImpactFrame.luau:151-153`; `PLAN.md:290-294` timed `104 ms` across six settles on desktop; phone ms unverified).

## 2. Four options compared

| Option | Attack readability | Mood | No-flash limits (VFX-4.x) | Mobile cost |
| --- | --- | --- | --- | --- |
| **1. Keep 3% (today: 0% default / 7.66% reduced)** | 3% adds `+0.014` brightness and `< 1/255` tint shift: invisible. Default is already 0%. 3D fire carries the read (unverified live). | Holds Duotone on default, but breaks intent when Reduced Flashes turns FireStorm up to 7.66%. | Inside `0.55` cap, `0.40 s` ramp, `0.75` red limit. Reduced Flashes inversion hurts comfort. | Extra `ColorCorrectionEffect` pass plus 3 first-cast searches for zero default look. |
| **2. 0% (remove FireStorm's grade)** | Matches default today; keeps dark smoke holes (`FireStorm.luau:63`) and silhouette crisp (unverified live). | Cleanest arc: Duotone holds the blast, then eases once to `Ember` (`+3.55 s`) and `Neutral` (`+8.60 s`). Fixes Reduced Flashes. | Safest: zero extra luminance swing, reversal, or red shift. | Lowest: drops 1 full-screen grade pass and 3 of 6 first-cast searches (phone ms unverified). |
| **3. 8 to 12% warm grade outside Duotone** | FireStorm (`+0.22 s` to `+2.67 s`) sits wholly inside Duotone (`0` to `+3.55 s`). No outside window exists without cutting Duotone early. Even alone, 8 to 12% `PEAK_GRADE` adds mostly white lift (`+0.036` to `+0.054`). | Cutting Duotone early breaks the orange-duotone look mid-blast and bounces dark to bright to dark (`Ember`). | Standalone delta `0.111 to 0.171` (red `0.34`). Stepping from Duotone to 8 to 12% `PEAK` hits `0.581 to 0.598`, tripping the `0.55` step cap (`ImpactFrame.luau:250-262`). | Same or higher: keeps a grade pass, adds handoff logic in `BlazingSunShow.luau`, still runs searches. |
| **4. Vignette-only heat edge** | Keeps centre clear while warming edges. Modest gain since 34 flame balls, 260/s flames, and blur already crowd edges (unverified live). | Fits if tinted safe amber (`rgb(200, 120, 40)`, red `0.73 < 0.75`, like `FireCanvas.luau:102`). | Needs `>= 0.35 s` ramps and Reduced Flashes scaling. Under `0.05` flash budget it competes with `Ink.splatter` (~2% opacity, barely visible); under mood tier it risks stacking past `0.55`. | Highest GPU cost: full-screen blended UI over 260/s flames, blur, and bloom, plus a new vignette texture (none in `src/shared/PresentationAssets.luau:96-103`). |

## 3. Recommendation (opinion)

**Pick Option 2: 0% (remove FireStorm's own screen grade).**

**Reason:** 3% is invisible, and default settings already produce 0.00% while still paying CPU and GPU cost. Dropping FireStorm's grade fixes the Reduced Flashes inversion (7.66% brightness added when reduced flashes is on), removes 3 of 6 heavy first-cast grade searches on mobile (`PLAN.md:290-295`, AF-7), and keeps the widest photosensitivity margin. Option 3 breaks Duotone and trips the `0.55` step cap. Option 4 adds phone UI draw cost and a new texture; only consider it later if Studio Play shows cold edges.

**Cost (no code changed here):** remove ~15 lines in `src/client/Controllers/FireStorm.luau` (line 15, lines 21-23, lines 94-106) and update 2 lines in `tools/test_photosensitivity.luau:1392-1396` (check `F-05`) so it asserts FireStorm creates no `ColorCorrectionEffect`. Lobby, combat, progression, persistent ids, and the Shen barrier stay untouched.

**Unverified:** live Studio look in default and Reduced Flashes modes (VFX-4.5) and phone MicroProfiler timings (AF-7).

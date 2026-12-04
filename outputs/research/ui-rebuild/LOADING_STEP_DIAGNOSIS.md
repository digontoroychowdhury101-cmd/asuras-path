# Loading-to-title brightness step: code diagnosis

Scope: read-only review of the code. No Studio, no Lune, no edits. Checked against TITLE_REVIEW.md section 4 (clip values: 91.7 static, 119.9 at 1.27 s, a one-frame step to 98.0 at 1.97 s).

## Top candidate

The title screen's dark wash is hard-enabled in one frame when the loading GUI is gone, at TitleScreen.luau:126. Its timing lands inside the 1.97 s step if the dissolve started at the review's 0.73 s mark. This is a hypothesis until a frame check runs.

## Timeline from game start

Times are relative to game start. Where a clip time is given, it assumes the dissolve began at the review's 0.73 s mark, which the code does not prove.

1. Loading.client.luau:25–110. The loading GUI is built and parented. Its veil is opaque. `RemoveDefaultLoadingScreen` runs at line 110.
2. Loading.client.luau:113–126. The spawned build waits for the title folder and the camera, then calls `TitleScene.build` (line 120) and `TitleMotion.start` (line 122). The camera goes Scriptable here. Line 125 starts the veil tween: 2.4 s, Sine Out, to transparency 1.
3. TitleMotion.luau:192–200. `refresh` runs once per 1 s of accumulated render time. The clamp at line 194 (0.1 s per frame) can push these later in wall time on slow frames. The first run is about 1 s after camera start, the second about 2 s.
4. Loading.client.luau:147–154. A 0.1 s poll waits for `AsuraClientReady`, `AsuraHUD.Vitals`, and the character's `HumanoidRootPart`. Bootstrap.client.luau:267 sets `AsuraClientReady` true. Bootstrap.client.luau:270 starts `TitleScreen.Run`.
5. Loading.client.luau:129–137. `dissolve()` runs. It tweens every loading Frame and TextLabel to transparency 1 over 0.7 s. This includes the dark wash and the veil.
6. Loading.client.luau:138. The loading GUI is destroyed 0.75 s after the dissolve starts.
7. TitleScreen.luau:121–126. The title's poll sees the loading GUI leave (checks every 0.1 s), waits 0.4 s, then sets `gui.Enabled = true`. The title GUI's wash is created at line 55 with default transparency 0. Its gradient (lines 56–58) is 70% opaque at the left edge. It covers 55% of the width.
8. Timing: from ready to enable is 0.75 s + up to 0.1 s + 0.4 s, so 1.15–1.25 s. With ready at 0.73 s, the wash appears at 1.88–1.98 s. The 1.97 s step falls in that window.

## Candidates

### 1. Title wash enabled in one frame (c). Most likely.

- Line 55 creates `Wash` at transparency 0. Nothing tweens it in. The title's own fade (line 130) only tweens `cover`, and `cover` is already transparent on the live path (line 51).
- Line 126 turns the whole title GUI on in one frame. The dark wash appears at once.
- The loading dissolve has already faded the loading wash by then, so the frame gets darker where the title wash lands.
- Hard set or tween: hard set (gui enable, no tween on the wash).
- Direction: a drop. This matches the review.
- Open point: the review calls the step "one-frame". If the mean stays near 98 after 1.97 s, this fits. If it returns to about 120, this is a different cause. The review does not say which.
- Fix: start `Wash` at transparency 1 and tween it to its target over 0.4 s when the GUI is enabled (TweenService, Sine Out). Keep the 0.4 s wait, or lift it with the loading fade.
- Lune test (describe, not written): drive the readiness flag and the loading GUI removal with a fake clock. Assert the wash is transparent on the first enabled frame. Assert it passes through intermediate opacity. Assert it ends at its target. Assert the title scene is adopted, not rebuilt.

### 2. `TitleScene.refresh` swaps values that replicated late (a). Plausible, second.

- TitleMotion.luau:197–199 calls `refresh` once per second of accumulated time. Refresh #2 is at about 2 s.
- TitleScene.luau:798–804 hard-sets each changed Lighting key back to the title value. The title value includes Brightness 1.65 (line 70) and ExposureCompensation 0.05 (line 75).
- The server sets Brightness 2.2 for the Sanctuary profile (src/shared/EnvironmentProfiles.luau:24). It writes Lighting at src/server/Services/EnvironmentService.luau:44. If that value reaches the client after build, refresh #1 or #2 pulls Brightness from 2.2 down to 1.65. That is a hard drop of about 25% in one frame.
- Refresh also parks any late Sky or Atmosphere (TitleScene.luau:805–811). Removing a server Sky or Atmosphere is a hard change too. Its direction is not known from the code.
- A refresh with no incoming changes does no visual work. So this only causes a step if a value really arrived in that window.
- Hard set, not a tween. It affects Lighting values (Brightness, ExposureCompensation, Ambient, fog) and Sky or Atmosphere parenting.
- Fix: tween numeric and colour corrections over 0.4 s. Swap Sky or Atmosphere only under the veil or the wash. Or apply the server baseline once, before the veil lifts.
- Lune test (describe): inject a Brightness of 2.2 and a late Sky after build. Advance the clock past one and two seconds. Assert no single-tick jump in Brightness or ExposureCompensation larger than one frame's step. Assert the change is interpolated over the tween time. Assert values are restored exactly on destroy.

### 3. Server Lighting or global effects arriving late (b, d, e). Less likely.

- Post effects created by the title: `buildPostEffects` (TitleScene.luau:677–722) parents SunRays, DepthOfField, Bloom and the grade to the camera during `build`, at t ≈ 0. Nothing creates them later. Ruled out for (d).
- Title post effects are never toggled. `refresh` does not touch them. Ruled out for (b) on the title side.
- Server global effects (Bloom, SunRays, DOF, Atmosphere) are written by the server (EnvironmentService), not by this file. They could arrive at any time and cause a step. This is not checked here.
- Client environment tweens are gated off during the title. Bootstrap.client.luau:112 sets `ui.TitleActive = true`. Bootstrap.client.luau:249 skips weather and environment updates while it is set.
- Server profile values: src/shared/EnvironmentProfiles.luau:24 (Sanctuary Brightness 2.2), line 321 (Brightness scaled by time of day).
- Fix: apply the server baseline under the veil, and restore on exit.
- Lune test (describe): inject a late server Lighting write and a late global effect. Assert no unmasked jump in Brightness or Enabled.

### 4. Loading GUI destroyed early (c). Low.

- The veil tween (Loading.client.luau:125, 2.4 s) and the dissolve (lines 129–137, 0.7 s) both target transparency 1. The dissolve finishes first and sets 1.
- Destruction at line 138 happens 0.75 s after the dissolve starts. By then every loading layer is transparent, so destruction is not a visible drop.
- Only a late dissolve would make destruction visible. Not found in the code.
- Fix if needed: destroy after the dissolve's `Completed` event.
- Lune test (describe): trigger readiness mid-reveal. Assert every visible loading layer reaches transparency 1 before the GUI is destroyed.

### Ruled out

- The title's cover fade-in (TitleScreen.luau:130) brightens, it does not drop. On the live path the cover starts transparent.
- Veil and text fade durations (Loading.client.luau:125 and 129–137) do not match the review's clip. They explain the brightening only. The review's mismatch is explained by candidate 1, which the review did not model.

## What the code cannot settle

A Studio frame check is needed for each of these:

- Which event shares the frame of the 1.97 s step. Compare GUI enable (TitleScreen.luau:126), refresh calls (TitleMotion.luau:199), and any Lighting or Atmosphere change on that frame.
- Whether the mean stays near 98 after the step (wash, candidate 1) or returns to about 120 (a refresh revert, candidate 2).
- The actual value of Lighting Brightness and ExposureCompensation on the client around 1 s and 2 s.
- Whether the recording predates commit e50ccb0, which deepened the wash. The git history confirms that commit changed the wash; the recording's date is not in the code.
- Where the clip's zero sits relative to game start. The 0.73 s mapping above is an assumption.

Suggested Studio check: log wash and veil transparency, title GUI Enabled, Lighting values, and Sky or Atmosphere children on each frame with a frame clock. Then compare pixels on the left 55% of the frame across the 1.97 s boundary.

## Action taken (orchestrating session, 4 December)

The top candidate is a hard step whether or not it is the one in the clip, so it is fixed:
- `src/client/Controllers/TitleScreen.luau` now creates the wash clear and tweens it in with the cover (1.8 s, Sine Out).
- `tools/test_ui_rebuild.luau` has a new check, "title wash fades in rather than appearing in one frame". It failed before the fix (94 passed, 1 failed) and passes after it (95 passed, 0 failed).
- The Studio frame check is still owed: re-record the handover and confirm that no single-frame step remains. If one does, candidate 2 (refresh pulling Brightness from 2.2 to 1.65) is next.

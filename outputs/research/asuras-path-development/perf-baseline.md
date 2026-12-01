# Performance baseline and first fix (R&D pass, 1 Dec 2026)

Evidence type: seeded Studio diagnostics on this Windows PC (single client, Studio Play), not a device benchmark. No device profiling was done. Static leads from the code reviews are listed separately at the end, unmeasured.

## Method

Harness: `tools/qa/RdBaseline.luau`, run on the client with `execute_luau` during Play. For each view it:
1. moves the character to the stand point and calls `RequestStreamAroundAsync`;
2. anchors the character, hides the HUD and fixes the camera (FOV 70);
3. waits 8 s;
4. samples every `RenderStepped` for the view's duration: frame time, `RenderCPUFrameTime`, `RenderGPUFrameTime` and `ShadowsTriangleCount`;
5. counts `Lighting.ClockTime` writes (added for the after runs);
6. reads the scene counters and memory by tag at the end.

| View | Stand point | Camera | Seconds |
|---|---|---|---|
| S1_forge | (-80, 606, 912), beside Master Smith Gao | (-62, 616, 935) to (-86, 605, 899) | 30 |
| S2_bellwood | (-3650, 160, -2375), the Bellwood exit reveal | from the stand point to (-4200, 300, -2200) | 12 |
| S2_vesperhold | (-3140, 700, -6400), the gate | from the stand point to (-2900, 700, -6400) | 12 |

Graphics quality was Level21 (Studio editor). The saved user quality was QualityLevel10.

**Throttle caveat.** When the Development window is not the foreground window, Studio caps rendering at 15 fps (66.7 ms frames) and `RenderGPUFrameTime` reads 0. The Studio Start Page and the desktop kept taking focus, so most runs are throttled.
- Compare throttled runs only with throttled runs.
- Render CPU time per rendered frame is comparable across both.
- One after-run held focus (GPU time non-zero); it is marked "focused".

## Baseline, ranked by measured impact

| View | Run | Frames | Frame p50 / p95 / max (ms) | Render CPU p50 / p95 / max (ms) | Scene tris / draw calls | Shadow tris / draw calls | Texture MB |
|---|---|---|---|---|---|---|---|
| S2_vesperhold | cold | 88 in 12 s | 119.4 / 301.4 / 357.5 | 8.64 / 110.3 / 182.2 | 3.85M / 374 | 4.26M / 503 | 654 |
| S2_vesperhold | warm | 81 in 12 s | **128.0** / 328.9 / 599.9 | 6.59 / **30.8** / 268.6 | 3.85M / 380 | 4.40M / 507 | 298 |
| S2_bellwood | cold | 178 in 12 s | 66.7 / 79.1 / 132.9 | 5.97 / 24.3 / 59.0 | 5.56M / 877 | 0 (shadows off in the cavern) | 942 |
| S1_forge | 1 | 451 in 30 s | 66.6 / 67.9 / 70.8 | 4.15 / 5.38 / 13.0 | 0.99M / 441 | 0.69M / 250 | 200 |
| S1_forge | 2 | 691 in 30 s (partly focused) | 65.3 / 67.9 / 179.5 | 4.37 / 6.84 / 134.2 | 0.99M / 441 | 0.69M / 250 | 202 |

Vesperhold was the only view that could not hold even the 15 fps cap. Two experiments on the warm Vesperhold view, in the same session, isolate the cause:

| Experiment | Frames in 12 s | Frame p50 / p95 / max (ms) | Render CPU p50 / p95 / max (ms) | Shadow draw calls |
|---|---|---|---|---|
| As shipped | 81 | 128.0 / 328.9 / 599.9 | 6.59 / 30.8 / 268.6 | 507 |
| `GlobalShadows` off | 181 | 66.7 / 68.0 / 71.9 | 4.65 / 5.60 / 7.36 | 0 |
| Clock held still, shadows on | 172 | 66.7 / 105.3 / 145.7 | 6.20 / 8.98 / 36.4 | 602 |

The client wrote `Lighting.ClockTime` on 59 of 60 frames. `EnvironmentController` re-created a 0.4 s tween of the composed weather profile, clock included, every 0.2 s, so the sun moved on every frame and the shadow maps were rebuilt every frame. Holding the clock recovered almost all of the loss with shadows still on.

## Fix 1: the sun moves in steps

`src/client/Controllers/EnvironmentController.luau`:
- `Controller.sunStep` snaps the composed clock to whole steps of 1/120 hour (30 game seconds, an eighth of a degree of sun).
- It writes `ClockTime` only when the target is half a step away, taking the shortest way round the dial, which also covers the midnight wrap.
- Every other profile value still tweens.

## After: same harness, same views, fresh Play session

| View | Run | Frames | ClockTime writes | Frame p50 / p95 / max (ms) | Render CPU p50 / p95 / max (ms) | Render GPU p50 / p95 (ms) | Shadow draw calls |
|---|---|---|---|---|---|---|---|
| S2_vesperhold | cold, throttled | 181 in 12 s | 19 | 66.7 / 69.1 / 76.4 | 7.12 / **9.69** / 15.3 | n/a | 779 |
| S2_vesperhold | warm, focused | 587 in 12 s | 19 | **16.9** / 66.5 / 70.9 | 5.45 / 6.76 / 11.4 | 4.08 / 4.83 | 979 |
| S1_forge | throttled | 446 in 30 s | 0 | 66.7 / 68.8 / 274.5 | 5.14 / 7.42 / 37.6 | n/a | 307 |
| S2_bellwood | throttled | 181 in 12 s | 0 | 66.7 / 70.2 / 94.6 | 5.61 / 8.89 / 20.4 | n/a | 0 |

### Deltas at Vesperhold, throttled against throttled

- Frames in 12 s: 81 to 181 (2.2 times). The view now sits on the 15 fps background cap, so the real gain is larger. The focused run shows 59 fps at p50 (16.9 ms).
- Frame p50: 128.0 ms to 66.7 ms (the cap).
- Render CPU p95: 30.8 ms to 9.7 ms (69% lower). Focused: 6.8 ms.
- Worst frame: 600 ms to 76 ms.
- `ClockTime` writes: about 80 to 19 per 12 s.

### Controls

S1_forge and S2_bellwood wrote the clock 0 times before and after. The Sanctuary uses the keyed lighting path, and the Bellwood stand point is in the cavern.
- Their small differences are within run-to-run noise. More content was streamed in after the character had visited Vesperhold, so the instance count rose from 78K to 87.5K at the forge.
- No regression.

### What the numbers do not show

- `ShadowsTriangleCount` stayed at 5.5 to 6.2 million after the fix. It reports shadow-map content, not per-frame re-renders, so I don't use it as evidence either way.
- Total memory is not comparable across Play restarts: 1.3 to 1.7 GB before, 1.6 to 2.8 GB after, with LuaHeap near 1.0 GB in the after session. Re-check this in a freshly opened Studio before attributing it to any script.

## Next bottlenecks, by measured impact

1. **Vesperhold shadow pass (measured).**
   - Evidence:
     - The shadow pass draws 2 to 2.5 times the scene's draw calls: 779 to 979 against 372 to 402.
     - It carries more triangles than the scene: 5.5 to 6.2M against 3.9M.
     - With the clock held, turning shadows off still cut render CPU p95 from 9.0 ms to 5.6 ms.
     - Earlier per-model attribution put 88% of the shadow triangles on Vesperhold kit meshes.
   - Fix candidate: no shadows from small or interior kit pieces, and shadow LOD for the far kit.
   - The kit and its builder belong to the landmark session (`GothicCitadel.luau`, kit registries), so this is a handoff, not a change from this pass.
2. **Bellwood texture memory (measured on PC; a device risk).**
   - 0.92 to 0.94 GB of texture memory at the exit reveal, with 877 to 1,117 scene draw calls and 5.6 to 5.7M scene triangles.
   - It holds 15 fps here. On phones the texture memory is the risk.
   - Needs device profiling before any fix.
3. **Sanctuary forge: no measured problem.** Render CPU p95 is 5 to 7 ms.

## Static leads (not measured)

From the code reviews in this folder. Each needs its own capture before a fix.
- `perf-ui.md`:
  - about 34 unconditional GUI property writes per frame at idle in `InterfaceController` and `VitalsTags`;
  - 51 rotated hatch frames resized every frame.
- `perf-effects-lifetime.md`, five confirmed lifetime bugs:
  - strike carriers that lose their cleanup path;
  - spell startup records that outlive Debris;
  - a boss wave that can start after cancellation;
  - in-flight boss attacks that keep an old participant set;
  - Jade Aegis duplicating its visual on refresh.
- `perf-parts-models.md`:
  - `LevelOfDetail` is Automatic on all 123 kit models and none use `StreamingMesh`;
  - all 272 Vesperhold FAR kit models are `Persistent`.
- `perf-parts-dressing.md`:
  - `LandscapeBudget` writes `CastShadow` per part;
  - `OverworldAmbience` loops every tagged lantern light with no distance check;
  - `Conifer_Tall` needles are untagged, so they never fade.
- `perf-scripts.md`: the capture plan for scripts (S1 to S3), including the encounter harness `tools/qa/RdEncounterLoop.server.luau` and `RdEncounterSample.client.luau`.

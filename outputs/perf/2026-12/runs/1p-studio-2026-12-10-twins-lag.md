# Twin Sentinels lag: Studio single client, 10 Dec 2026

perf-lag, studio lane 16:33 to 17:33 (`texfail-1558`); heavy.lock held by the orchestrator 16:42 to 16:48 for run (b).
Synced to mainline before each Play (fc672753, d3a9d361, 29d09876). Nothing saved. Every QA object was injected in
memory and removed afterwards (0 left, checked).

Evidence type: Studio single-client, seeded diagnostic. Studio's client and server share this PC. Not measured: a live
server or devices.

Why: the creator found the Twins fight "exceptionally laggy" in their own Studio test and asked whether high-polygon
models were the cause.

## Answer

- **The Twins' meshes are not the cause.**
  - Drawing both Twins costs about 0.9 ms of GPU at the median.
  - The render CPU shows no measurable difference.
  - The fight holds the 60 fps cap with them drawn or hidden.
- **The 12 to 15 fps in runs (a) and (b) was Studio's background-window throttle, not the game.**
  - Studio renders at 15 fps when its window is not in front.
  - Its signature is frames of exactly 66.6 ms (4 x 16.6) with render GPU time 0. It appeared mid-run in the
    render-time run (conditions D2 and C2).
- **What the creator most likely saw.** Their report came at 16:24:19, and three things were true then:
  - The expansion loop's O-04 stills run held Studio, from 16:09 to 16:29, including Zhao's entry shot. It was driven
    through the MCP while the creator typed in the Claude app, so Studio was not in front.
  - A verify_all held the heavy lane from 16:17 to 16:22.
  - So this was an agent-driven Twins scene, watched in an unfocused Studio at 15 fps, on a loaded machine (orchestrator,
    from the queue).
  - Kense's Effekseer recording was not running then.
- **Early-session work is a real cost.**
  - In (a) terrain was still building (1271 of 4356 chunks) and the server ran at 37 Hz, against 59 Hz once terrain was
    done.

## Runs

| Run | What | Client frame p50 / p95 / p99 / max ms | Server heartbeat p50 / p95 / p99 ms | PC CPU / free RAM |
|---|---|---|---|---|
| (a) | 60 s scripted fight, under load, terrain still building | 83.7 / 167 / 249 / 544 (Studio throttled) | 19.0 / 51 / 96 | 100% / 0.9 to 2.1 GB |
| (b) | Same, heavy.lock held, terrain done | 66.8 / 105 / 153 / 294 (Studio throttled) | 16.9 / 29 / 57 | 98% / 1.0 GB, min 0.24 GB |

- In (b) CharacterService's step was p95 1.77 ms, worst 34 ms, with 0 dropped steps over 68 entities.
- The quiet window did not quiet the PC: with Studio in Play and no fight the CPU was at 100%. The top users in cores
  of 8 were 25 claude processes 1.5, Studio 0.9, svchost 0.6, System 0.6 and git 0.5.

### A/B in the court (player held at one spot, 30 s each, order A B C D D C B A)

| Condition | Frame p50 / p95 ms | Triangles drawn | Draw calls | PC CPU / free RAM |
|---|---|---|---|---|
| A1 empty court | 16.5 / 18.8 | 182k | 98 | 100% / 0.98 GB (starved) |
| B1 Twins idle | 16.5 / 18.7 | 1.216 M | 356 | 100% / 2.74 GB |
| C1 fight | 16.6 / 19.2 | 1.218 M | 368 | 85% / 2.42 GB |
| D1 fight, Twins hidden on the client | 16.6 / 19.0 | 691k | 357 | 73% / 2.50 GB |
| D2 | 16.6 / 19.3 | 691k | 354 | 94% / 2.30 GB |
| C2 | 16.6 / 18.8 | 1.218 M | 370 | 55% / 2.43 GB |
| B2 | 16.6 / 18.5 | 1.218 M | 358 | 49% / 2.07 GB |
| A2 | 16.6 / 18.5 | 187k | 99 | 54% / 1.55 GB |

Two follow-up runs, each with Studio in front:
- **The fight with the player teleported beside a Twin and swinging nonstop** (the (a)/(b) driver): 16.5 to 16.6 ms.
- **The fight with the RootPace probe armed:** 16.6 ms.

### Uncapped render cost (`Stats.RenderCPUFrameTime` and `RenderGPUFrameTime`, read only)

| Condition | Render CPU p50 / p95 ms | Render GPU p50 / p95 ms |
|---|---|---|
| Fight, Twins drawn | 5.3 / 6.6 | 3.2 / 4.0 |
| Fight, Twins hidden | 5.1 / 6.9 | 2.3 / 2.7 |

- Both are under 8.3 ms, the 120 fps budget on this PC.
- These figures cover the render thread only. Scripts and physics are not in them.
- The whole frame sat at the 16.6 ms vsync cap in every condition.

### Viewpoint and shadows (gap run, 18:10 to 18:14)

- **The A rows are not comparable with B, C and D.** With no fight, the court holds the player at its gate.
  - In A0 and A1 the player stood at z -2992 and -2976.
  - In B, C and D the player stood at z -3060, about 80 studs deeper, with the court's walls and floor in view.
  - That viewpoint change is the 509k triangles between A and D.
  - The encounter adds nothing large besides the Twins: a container diff found 943 instances in Entities (the Twins' 461
    parts) and off-screen Snowfields dressing streaming in.
- **C against D, at the same spot, is the Twins' true cost** (median ms, p95 in brackets):

  | Condition | Render CPU | GPU |
  |---|---|---|
  | C1 fight | 5.05 | 3.60 (3.91) |
  | C2 fight | 5.34 | 3.05 (3.81) |
  | Twins' CastShadow off, this client only | 5.0 to 5.4 | 2.59 to 2.62 (2.95 to 2.99) |
  | D1 Twins hidden | 5.19 | 2.22 (2.47) |

  - The Twins cost 0.8 to 1.4 ms of GPU, mostly their shadow pass (0.5 to 1.0 ms), and nothing measurable on the render
    CPU.
  - The triangle counter barely moves with shadows off, so it does not show the shadow pass.
  - No change is needed for 60 or 120 on this PC. CastShadow off on the Bull's parts is a lever for weak GPUs only; that is
    the Twins owner's call, after a look check.

### What the 0.5 M triangles are

- Hiding both Twins removes 526,542 triangles drawn.
  - That equals the recorded meshes: the Horned Bulwark (the Bull) is the creator's sculpt split without decimation, 39
    MeshParts and 504,480 triangles (`outputs/mac-followup-2026-11-02/iron-bull/RESULTS.md`). Marshal Voss is about 22k.
  - Their 58 shadow-casting parts add 64k triangles in the shadow pass.
- Hiding one part at a time gave drops that do not add up (1.73 M summed against the 526k total), so only per-model
  figures are reported.

### Root pace (`tools/qa/RootPaceProbe.luau`, both runs)

- While a Twin moves, the client follows at 28 to 38 updates per moving second, with no stall frames.
- The 3 to 8 s gaps between updates are while the Twins stand. This is not the Titan's stepped motion (F1r).

### Checked by others, not the cause

- Opus agents checked agy's static suspects against the code. None explains the frame time; together they are a few ms
  at most. See `.claude/tmp/twins-lag-rank.txt` and `.claude/tmp/twins-lag-verdicts.json` in the main checkout.
- One small real fix went to styl-vfx: `BossEffects.spark` leaves CastShadow on.
- PerfBudget's `CountMs` (37.8) sums the chunked census frames (`PerfBudget.luau:62-73`). It is not a one-frame hitch, so
  there is nothing to fix.

## Next

- Keep Studio in front for every timed Play check. A reading of exactly 66.6 ms with GPU time 0 means a throttled
  window, not lag.
- Scene sweep against the 60 fps floor and the 120 fps aim (creator, 10 Dec).

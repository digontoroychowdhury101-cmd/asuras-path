# Runtime validation, 30 November 2026 (single client, Studio Play, Windows)

This is backlog item 13. The 3.2M → 3.4M figure is the AridBasin dressing budget (TrisLod) in `BiomeDressing.luau`. It is a sizing limit for the asset pipeline. It does not show that the game runs well. This page records what the running client actually loaded, so the two stay separate.

## Method

- **Client probe:** `_G.Measure`, run as a Client `execute_luau`. It counts the BaseParts and MeshParts in the workspace, and the BiomeDressing parts that have streamed in.
- **Frame time:** sampled from RenderStepped for 5 s.
- **Memory:** read from `Stats`, in total and for the MeshParts, Texture and TerrainVoxels tags.
- **Setup:** the character was anchored at each site after 25 s of streaming. The blockout folders were moved to ServerStorage first, so the counts are the shipped game only.

## Results

| Site | Parts streamed | MeshParts | Dressing parts | Total memory MB | MeshParts MB | Texture MB | Terrain voxels MB | Frame time |
|---|---|---|---|---|---|---|---|---|
| Saltreach, Canyon Tomb and Qasr Melh (-8960, -4080) | 8,095 | 4,542 | 195 | 1,594 | 42 | 195 | 124 | invalid, see below |
| Vesperhold approach (-2800, -5900) | 10,452 | 6,402 | 134 | 1,661 | 42 | 190 | 123 | invalid, see below |

**Frame time is not valid yet.** Both sites read exactly 66.7 ms average with a worst of about 71–74 ms. That is a flat 15 fps cap: Studio throttles rendering when its window is not focused, as it was while being driven over MCP. To get real numbers, use a focused Studio window or the Roblox client on the target device, with a MicroProfiler capture (`rbx-perf-profiling` skill).

**Memory includes Studio itself.** The total-memory figure counts Studio's own overhead. The per-tag numbers are the useful ones: 42 MB of mesh and about 190 MB of texture at both sites.

**Draw cost was not measured.** It needs the MicroProfiler or the Render stats overlay (Shift+F2) on a focused client.

## Still to do before any performance claim

1. Focused-window frame time at the same two sites, plus Bellwood and the Frostmere shrine once it is built, at Automatic graphics and at quality level 3.
2. A MicroProfiler dump at each site: draw calls and triangles rendered.
3. A two-client session, recorded separately from the single-client results.
4. A device profile on a low-end phone, through the Device Simulator only as a first pass.

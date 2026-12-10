# Bellwood landmark texture fetch: Studio single client, 10 Dec 2026

perf-lag for the orchestrator, after the Bellwood lead (local_42cbce2e) saw about 303 of the landmark's maps report fetch
Failure on each Play, with white patches on the temple roofs and crown. Studio lane 16:49 to 16:52, mainline fc672753.
Nothing saved.

Evidence type: Studio single-client, seeded diagnostic. Not testable here: a published place on Roblox's servers (we
never publish), and devices.

## What the probe did

- The client probe was injected in Play memory as `QA_TexProbe`.
- It stood the player in the Bellwood basin, so the game's own approach preload runs.
  - That preload is `EnvironmentController.luau:117`: one `PreloadAsync` of `Layout.hollowMaps`, the ColossalTemple,
    Guardian and GateTowers maps, 865 unique ids.
- It read `ContentProvider:GetAssetFetchStatus` for every id:
  - 20 s after arriving;
  - 60 s later;
  - after re-requesting every non-Success id in batches of 64;
  - 60 s after that.

## Results

| When | Success | Failure | Loading | Client texture MB |
|---|---|---|---|---|
| Arrival + 20 s | 112 | 753 | 0 | 195 |
| Arrival + 80 s | 112 | 753 | 0 | 214 |
| Right after the batched retry (4 s) | 790 | 26 | 49 | 213 |
| Retry + 60 s | 839 | 26 | 0 | 213 |

- **A failed fetch stays failed.** Waiting 60 s changed nothing. Nothing in the game retries, so those maps draw white
  for the rest of the session.
- **The failures come from asking for everything at once.** The same ids succeed when re-requested 64 at a time: 97%
  recovered within a minute. They are not wrong ids or moderation holds; 26 ids still failed after the retry.
- **Studio or live?** Studio fetches through the same asset delivery as a live client. Whether a live server throttles
  the same burst the same way can only be checked in a published place, which we never make. The safe assumption is
  that players see it too.
- **The 26 persistent failures** are not yet identified. The next probe prints their ids, to check moderation state or
  access against the upload registry.

## How much the landmark asks for

- `assets/LANDMARK_KIT_UPLOADED.json` holds 1,170 unique Bellwood maps, about half of the 2,285 maps in every kit
  registry. The next largest region, Frost, holds 187.
- `Bellwood_ColossalTemple` alone holds 1,003: 905 parts over 269 texture sets. Each set has its own ColorMap, NormalMap
  and RoughnessMap at 2048 (`stage_full.py:68` asserts 2048), and the sets share 16 MetalnessMaps.
- At 2048 with compressed mip chains this is roughly 3 to 4 GB if every map were resident at full size. This is an
  estimate: Roblox chooses the formats and drops mips to fit.
  - Studio showed about 1.2 GB of texture memory with the landmark streamed in.
  - Roblox's guidance keeps a low-end phone's whole client near 1 to 1.5 GB, with most textures at 1024 or less.

## After the fix (19:23 to 19:39, eeb74a13 + the change)

The fix: `EnvironmentController.fetchMaps` preloads 64 maps at a time and asks again, at most twice, for any not reported
Success. It is tested by `tools/test_hollow_fetch.luau`.

| When (no manual retry) | Success | Failure | Client texture MB |
|---|---|---|---|
| Arrival + 20 s | 865 | 0 | |
| Arrival + 80 s | 865 | 0 | 695 (213 before the fix) |

- **No ids are left failing.** The 26 that failed after the probe's own retry earlier now load.
- **Crown36_01, Tile34_01 and Roots20_01** carry their registry ids on their SurfaceAppearances, and all four maps of each
  report Success.
- **Every visible MeshPart within 700 studs of the temple:** 893 have their colour map loaded, and the other 102 were never
  requested by this client. None failed.
- **Window capture with Studio in front** (`media/2026-12-10-bellwood-after-fix-west.jpg`): the roof tiles draw textured,
  with no white roofs.
- **What still looks pale:**
  - a band winding down the tower, and twigs at the top right of the tree;
  - in `media/2026-12-10-bellwood-after-fix-roots20-view.jpg`, a pale faceted mass beside the Roots20_01 view.
  - Hiding Roots20_01 on the client did not remove that mass, so it is a different part. Its parts cannot be queried, so
    this check could not name it.
  - None of these is a fetch failure: every map in view reports Success. They are for the Bellwood lead to check against
    the art: the map content, the UVs, or the mesh.
- **Frost (177 maps) and Amberfall (94), 80 s in each region:** every map reports None, never requested.
  - `GetAssetFetchStatus` only tracks ContentProvider requests, and neither region preloads, so this probe cannot see
    their render-time fetches.
  - No failures shown, but not a clean bill either.
- **The arrival rerun at the Bellwood approach** (19:35) was taken at 96 to 100% CPU with as little as 0 GB free, while
  another chat's verify_all ran. It is not comparable with the sweep and still has to be measured in a quiet slot.

## Recommendations

### Code, perf-lag, `EnvironmentController.luau:117`

- Replace the single 865-id preload with batches of 64 that re-request any id reporting Failure, once or twice.
- This removes the white patches without touching an asset.
- EnvironmentController is a shared client controller. Per the ownership rule, this goes through the orchestrator first.

### Assets, Bellwood lead, in the coming full re-pack

- Cut the unique map count; the rule stays 2048 per map.
- Pack sets that share a material family into shared atlases:
  - bark, roots and twigs (the bark atlas pilot already does this);
  - stone and ashlar;
  - roof tiles;
  - bronze.
- Unique bakes stay only where a surface reads as one-off: the giant face and the crown.
- Going from 269 sets to a few dozen cuts the fetch count and texture memory together, at the same texel quality.
- Geometry is untouched (never decimated).

### Other

- No fetch-failure check yet exists for the other regions, so their state is unknown.

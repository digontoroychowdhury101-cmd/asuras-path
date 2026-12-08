# Bellwood hero tree v21 (4 December 2026)

The creator said "Yes, build v21", then "Yes, upload them". This note covers the tree rebuild, the bake, the upload, the registry merge and the Play checks. The v21 tree is in Development v317.

## What changed from v20

The recipe is `assets/source/landmarks/bellwood_temple_colossal/stair_reference_v21.py` (raw source, gitignored; v20's `stair_reference.py` is untouched). Only the tree changed. The temple, guardians and terraces are as v20 left them.

- **Crown.** Limbs kink at every internode instead of sweeping in smooth arcs. A third of the young children cross over toward the far side, so the crown reads as crossed lace, as in the creator's reference. Children keep more of their parent's girth, and each limb throws more side branches.
- **Twig shoots.** Each tip is now a forked zigzag spray (a leader and two to four side shoots) instead of one straight shoot. The fringe spawns more shoots toward the crown's edge.
- **Bark.** Grain in the gallery band (about z 175 to 405) is deeper, so the limbs above the temple read as old wood.
- **Roots are pinned to v20.** v21 restores v20's random state at the start of the root section (`VESP_ROOT_RNG`, saved from a depth-5 v20 run). All eight root-grip cuts sit on a v21 root ring (worst 0.06 studs), so the shipped `Bellwood_RootGrip` still joins. The recipe refuses to build v21 without this state.

| | v20 | v21 |
|---|---|---|
| Twigs | 23,027 | 28,872 |
| Bark branches | 291 | 440 |
| Fringe shoots | 16,381 | 32,028 |
| Bark vertices | 1.44 M | 1.59 M |
| Root contacts | 319 | 319 |

## Renders

Matched views, 100%, 8 samples, CPU: `outputs/claude-open-world-2026-11-14/captures/win/bellwood_v21/`, `v20_*` against `v21_*` (view, neutral_side, upper_root, fork, above, rear).

Two things differ from the shipped look because of this PC, not the tree: `ceramic_roof_01` is missing, so the roofs use `roof_slates_02`; and the lion scan GLB is missing, so the guardians are absent. Neither is in the tree pack.

## Pack

`preserve_pack.py` on the saved v21 scene, roles `Bark,BarkTwigs,CrownShoots` only, 2048 atlases, no decimation. It took 28 minutes.

- 686 parts, at most 17,480 triangles each, 9.75 M triangles in all.
- Crown 169, Roots 53, BarkTwigs 204, CrownShoots 260.
- Bounds: x −452 to 470, y −354 to 264, z 0 to 788 (Blender, studs).

`python tools/assets/bellwood_tree_delta.py work/claude-bellwood-v21/pack/manifest.json` against the current registry:

- Remove 335 v20 tree parts (Crown 151, Roots 54, BarkTwigs 94, CrownShoots 36). Keep the 219 temple parts.
- Add 686. No foreign names.
- The root grip's `Replaces` list comes out the same 21 names as the one in `LandmarkLayout`, so the layout does not change.

## Staging

`stage_full.py` with `BELLWOOD_TASK=work/claude-bellwood-v21`, `BELLWOOD_PACK=work/claude-bellwood-v21/pack` and `BELLWOOD_NO_PILOT=1` wrote 124 GLBs to `work/claude-bellwood-v21/upload/temple/` (`Bellwood_ColossalTemple__p1.glb` to `p124.glb`). Each file is at most 19.5 MB; together they hold 686 meshes and 9,749,792 triangles, about 2 GB.

These are local files under `work/` and are not committed. They go up through `tools/assets/upload_batch.py` with a new ledger (`work/claude-bellwood-v21/upload-ledger.json`, `landmark=work/claude-bellwood-v21/upload/temple`), scoped to the verified Studio session as in `CODEX_BELLWOOD_V20_HANDOFF.md` section "Roblox upload and registration". There is no pilot part this time.

The new tree doubles the old tree's part count and is the largest single landmark so far. There is no total triangle cap, but the Play check below should watch the frame time at the approach.

## Upload, merge and Play (4 December 2026)

- **Upload.** All 124 GLBs Approved, no moderation failures (`work/claude-bellwood-v21/upload-ledger.json`; p1 is asset 123016742660374). Two Studio reconnects interrupted the run; the ledger resumed without re-sending anything.
- **Readback and merge.** `read_full.py` tree-only mode: kept 219, added 686, final 905. Every temple record is byte-identical. Two fixes went into `read_full.py` first: the registry is written in its existing layout (insertion order, no trailing newline), and the three part-1 tree subs get their own `Asset` (the p1 model), because `vesp()` leaves part-1 subs to inherit `modelAssets`, which still names the v20 pilot. `kit_registry.py landmark` regenerated `LandmarkKitRegistry.luau` (1108 sub-meshes in 28 pieces).
- **Tests.** test_kit_registry OK, bellwood tree delta 6/0, bellwood fit 13/0, test_read_full_tree 8 OK, verify_all 14/14. `test_landmark_layout` had checked for a v20 crown map as its "colossal pack" sentinel; it now checks one kept temple map (Masonry00) and one v21 crown map (Crown32).
- **Studio probe.** `TREE PROBE PASS`: 665 expected and found (686 less the 21 the root grip replaces), no empty meshes, no map failures, 40 preloads with no failures.
- **Single-client Play.** The overworld built in 117 s. The crown reads as crossed limbs and the root grip joins cleanly. In storm light the bark and fringe read pale lavender, and some upper root faces read flat white; the bark material is v20's, so this is likely not new, but it is worth a look in clear weather. Frame time in Studio (throttled, 66.8 ms floor): facing the temple 11.8 fps, p95 146 to 210 ms; tree hidden 12.7 fps, p95 74 ms; facing away 13.3 fps, p95 84 ms. The tree costs little on average but adds hitches.
- **Two-player Play** (`tools/qa/BellwoodTreeMultiClient.*`, two local clients, stations swapped): PASS. The client at the temple had all 665 tree parts, the root grip and no empty parts each round (7.2 fps p95 300 ms, then 11.9 fps p95 143 ms); the far client had streamed the tree out.
- **Saved** to Development 118614906972571 as v317. Studio's `Overworld.luau` was set back to HEAD first, so another session's uncommitted edit stayed out of the save.

### Low-quality check in Studio (4 December 2026, after v317)

Single client, past the title and creation screens, camera held on the approach view (temple foot, 45 up and 580 out), all 665 tree parts streamed in.

- **Looks.** At graphics quality 2, 4 and 10 the tree and temple render in full: `captures/win/bellwood_v21/play_quality2_approach.jpg` and `play_quality10_approach.jpg`. Quality 2 drops the storm and reads the crown more crisply. Studio would not hold quality 1: it accepts the setting, then returns to 2 within seconds. A first frame taken at "1" showed the temple as dark stepped blocks with no tree, but that frame came seconds after the character was moved, and the tree was back once the level read 2, so it was most likely meshes still loading. Quality 1 itself is untested.
- **Cost.** The MicroProfiler's `gpu_device_time` read 1.70 ms a frame with the tree shown, hidden (its 665 parts moved out locally), and with the camera facing away, so on this PC the counter does not separate the tree from the rest of the frame. Wall frame time is no better: Studio throttles to about 15 fps when its window is not in front. The main thread was busy about 1.2 ms a frame. No Studio measurement here stands in for a weak phone.

Owed: frame time and the quality-1 look on a real low-end phone at the approach, in the Roblox app on the phone itself (deferred: the creator has put mobile off for months).

### Upper roots look (9 December 2026, Development on 5f435d67)

Single client in Play, past the title, camera held 430 up and 150 out from the temple foot, then 170 to the right. Nothing saved or synced.

- **The pale wash is the hollow's light shaft, not the bark.** `IrisShaft` (a camera-facing additive Beam from `HollowLights.IrisPupilCore` down to the lake, width 26 to 150, built in `LandmarkWorld.luau`) crosses the trunk and upper roots from the approach and tints them pale amber. With only that beam hidden on the client, the same roots read as grained grey bark with their relief intact: `captures/win/bellwood_v21/roots_front_irisshaft_on.jpg` against `roots_front_irisshaft_off.jpg`, and `roots_frontright_irisshaft_on.jpg` against `roots_frontright_irisshaft_off.jpg`.
- **No clear-weather frame.** The game's lighting held the storm. A client override of clock, brightness, ambient, atmosphere and colour correction, set every frame, did not change the render. So these stills are in storm light, and a clear-weather look still needs a supported weather switch.
- **Shaft fix (orchestrator ruling, 9 Dec):** keep the shaft, fix how it renders. It is now four nested faint beams (`World.IrisShaft` in `LandmarkWorld.luau`): 12 studs at the pupil and 44 at the lake, each layer at least 0.8 transparent, all faded out by 45% of the drop, so the edge steps down softly and the light stops above the roots and roofs. `tools/test_cavern_lights_pace.luau` checks this. Done means the same two cameras with the shaft on show no hard edge, the bark grain reads through it, and the roofs keep their storm values. The Play re-shoot is Studio queue entry 30.
- **Re-shoot (entry 30, 9 Dec 04:09 to 04:12, single client, Development v535 already on the fix, nothing synced or saved): PASS.** From both cameras with the shaft on there is no hard edge, the bark grain reads, and the roofs keep their storm values. On and off are near-identical, because the shaft has faded out above these frames: `captures/win/bellwood_v21/shaftfix_front_on.jpg` and `shaftfix_front_off.jpg`, `shaftfix_frontright_on.jpg` and `shaftfix_frontright_off.jpg`. Not checked: a wide view of the shaft itself, so how strongly it still reads as the landmark's light is open.
- **Art pass, from the shaft-off frame (orchestrator):** the trunk bark reads as a tiled scale pattern rather than grain, and a square patch on the trunk just above the upper roof has a different texture and reads like a UV or texture seam. Both are for the next tree art pass in Blender.

## Steps used after the upload

1. Rebuild the `Bellwood_ColossalTemple` registry entry: drop the 335 old tree names, add the 686 new ones, keep the 219 temple parts with their current IDs. `read_full.py` (raw branch) now has a tree-only mode: `BELLWOOD_TREE_ONLY=1 BELLWOOD_DELTA=work/claude-bellwood-v21/delta.json`, with `--dry-run` offline (old 554, remove 335, keep 219, add 686, final 905) and 8 offline tests in `test_read_full_tree.py`. It keeps every temple record byte-identical. 332 of the 335 old names come back with new records, because the names follow the same sector scheme; 3 go away. Leave `modelAssets["Bellwood_ColossalTemple"]` as it is: it records the v20 pilot (Lantern02, a kept temple part), and the game reads each part's own `Asset` id.
2. Run `./work/bin/luau/luau.exe tools/test_bellwood_fit.luau` and `python tools/test_bellwood_tree_delta.py`.
3. In Studio, run `handoff_tools/studio_tree_probe.luau` through execute_luau. It must return `TREE PROBE PASS` with 686 expected minus the 21 root-grip parts.
4. Play-check the approach and the stair foot, single-client and then two players, and record each separately.

# Bellwood hero tree v21 (4 December 2026)

The creator said "Yes, build v21". This note covers the tree rebuild, the bake and the staged upload. The upload itself is the creator's call; nothing has been uploaded or saved to Roblox.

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

These are local files under `work/` and are not committed. They go up through `tools/assets/upload_batch.py` with a new ledger (`work/claude-bellwood-v21/upload-ledger.json`, `landmark=work/claude-bellwood-v21/upload/temple`), scoped to the verified Studio session as in `CODEX_BELLWOOD_V20_HANDOFF.md` section "Roblox upload and registration". There is no pilot part this time. The creator decides when.

The new tree doubles the old tree's part count and is the largest single landmark so far. There is no total triangle cap, but the Play check below should watch the frame time at the approach.

## After the creator uploads

1. Rebuild the `Bellwood_ColossalTemple` registry entry: drop the 335 old tree names, add the 686 new ones, keep the 219 temple parts with their current IDs. `read_full.py` (raw branch) now has a tree-only mode: `BELLWOOD_TREE_ONLY=1 BELLWOOD_DELTA=work/claude-bellwood-v21/delta.json`, with `--dry-run` offline (old 554, remove 335, keep 219, add 686, final 905) and 8 offline tests in `test_read_full_tree.py`. It keeps every temple record byte-identical. 332 of the 335 old names come back with new records, because the names follow the same sector scheme; 3 go away. Leave `modelAssets["Bellwood_ColossalTemple"]` as it is: it records the v20 pilot (Lantern02, a kept temple part), and the game reads each part's own `Asset` id.
2. Run `./work/bin/luau/luau.exe tools/test_bellwood_fit.luau` and `python tools/test_bellwood_tree_delta.py`.
3. In Studio, run `handoff_tools/studio_tree_probe.luau` through execute_luau. It must return `TREE PROBE PASS` with 686 expected minus the 21 root-grip parts.
4. Play-check the approach and the stair foot, single-client and then two players, and record each separately.

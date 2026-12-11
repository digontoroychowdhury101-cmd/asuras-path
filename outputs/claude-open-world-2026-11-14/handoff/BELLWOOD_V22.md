# Bellwood v22: where it stands (11 December 2026)

Nothing is uploaded, the registry is unchanged, and nothing was saved to Roblox. Evidence is in `outputs/claude-open-world-2026-11-14/captures/win/bellwood_v22/` (commit 09362f19). Scripts and packs are local, under `work/claude-bellwood-v22/` (gitignored).

## Stone (temple Color re-bake)

- The live temple maps were stored as linear values, so the stone reads far too dark in game. The fix re-bakes each Color atlas onto the decoded live meshes, with their own UVs, and stores it as sRGB. Geometry, Normal, Roughness and Metalness stay live.
- `stone_sheet.jpg`:
  - Cycles rows on Masonry00_01: luma 31 to 48 at 15 studs, 30 to 57 at 7.5.
  - "In the game today" at 40 studs, from bwingame9 with the textures preloaded.
- There is no in-game after, and that check is closed. `AssetService:CreateSurfaceAppearanceAsync` refused the swap with "NormalMap value should be an EditableImage Content".
- Re-baked so far: DarkStone, Tile, Masonry, and the 11 ivy and moss atlases (baked from the v20 blend, where they register at 1.000).
- **Tile and Masonry are unverified.**
  - The Tile comparison panel shows the re-bake glossy, with no tile courses. That panel did not wire the Normal and Roughness maps.
  - Dense atlases show blotchy cells with black cross-shaped gaps.
  - Masonry00_01 matches its live map well. The dense ones have not been compared against the decoded live maps yet.
- Not baked yet: Gold, Lacquer, Lantern, MapleDeep, Soffit and the 8 Moss project atlases.
- Upload route for the 114 temple Colors (orchestrator ruling): Open Cloud `assetType` Image. The returned id works directly as a ColorMap. Send one image as a trial inside the batch the creator approves.

## Tree

- v22 is 642 sub-meshes (largest 17,480 triangles, nothing decimated) and 179 atlases at 2048. It replaces all 686 live v21 tree entries; the names differ, so the swap is the whole tree block.
- Every v22 Metal map is flat 0. stage_full packs roughness and metal into one image, so the upload carries 537 embedded images.
- Staging plan (`stage_plan_v22.py`, stage_full's rule over per-chunk docs): 102 GLBs, 1.87 GB, largest 19.4 MB. A real stage_full run on a merged pack is still owed.
- `tree_scale_sheet.jpg`:
  - Twigs and shoots cover 30% of the limb pixels at the stair camera.
  - Toning them to the limb bark (pack_tone, one luma curve on 197 Color atlases) is the direction.
  - Ruling: the crown's problem is now density, not colour.
- Root grip:
  - The v22 `RootGrip.Replaces` list is 21 names, from the v21 rule with the z-range checked (`work/claude-bellwood-v22/replaces_v22.json`).
  - `bellwood_tree_delta.py` needs the tier letter (R/M/F) stripped from its label pattern.
  - **The grip render is owed.** The first pair did not show whether the kept bark rises out of the grip or pokes through it.

## Next, in order (orchestrator, 11 Dec)

1. A toned crown panel with about half the shoot objects removed (whole objects, no decimation), beside the bare-limb panel, the toned panel and the reference.
2. Tile and Masonry dense atlases against the decoded live maps, with Normal and Roughness wired.
3. A root-grip re-render framed to answer the poke-through question.
4. A real stage_full count.

Only then is the one-sitting upload question written for the creator. The trunk below the fork is a separate model job, planned around the root grip.

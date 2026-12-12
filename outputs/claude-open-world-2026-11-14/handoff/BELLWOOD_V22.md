# Bellwood v22: where it stands (12 December 2026)

Nothing is uploaded, the registry is unchanged, and nothing was saved to Roblox. Evidence is in `outputs/claude-open-world-2026-11-14/captures/win/bellwood_v22/`. Scripts and packs are local, under `work/claude-bellwood-v22/` (gitignored).

## Stone and the other temple Colors

- The live temple maps were stored as linear values, so the temple reads far too dark in game. The fix re-bakes each Color atlas onto the decoded live meshes, with their own UVs, and stores it as sRGB. Geometry, Normal, Roughness and Metalness stay live.
- `stone_sheet.jpg`:
  - Cycles rows on Masonry00_01: luma 31 to 48 at 15 studs, 30 to 57 at 7.5.
  - "In the game today" at 40 studs, from bwingame9 with the textures preloaded.
- There is no in-game after, and that check is closed. `AssetService:CreateSurfaceAppearanceAsync` refused the swap with "NormalMap value should be an EditableImage Content".
- **Tile and Masonry (12 Dec): accepted.**
  - The six live maps for Tile18_01 and Masonry05_01 were downloaded through asset-delivery and decoded.
  - `tile_masonry_texels.jpg`: the dense live atlases are tiny islands (20% and 29% of the sheet). Inside them the re-bake has no holes, so its black crosses are gutters. The re-bake has about half the live per-texel variation (luma std 7.2 to 3.1, 17.2 to 8.8).
  - `tile_masonry_live_vs_rebake.jpg`: live Color against re-bake Color, both with the live Normal and Roughness, at 15 and 7.5 studs. The islands read as flat colour per face at game distance, so the lost variation does not show. What shows is the brightness fix (Masonry luma 24 to 49, Tile 22 to 29). The Tile re-bake runs about 15% bluer than live, which is faint at these distances.
- Re-baked: all of DarkStone (11), Tile (13), Masonry (16), Ivy (7) and the 4 direct-mode Moss atlases. That is 51 of the 114.
- The other 63 (Cloth 1, Gold 10, Lacquer 10, Lantern 9, MapleDeep 10, Soffit 15, Moss project 8) were re-baked in heavy slot rebakeD-1933, none refused. All 114 are now done.
  - `rebake_other_families.jpg`: the largest atlas of each family.
  - `lacquer_gold_live_vs_rebake.jpg`: Lacquer36_01 and Gold20_01 against their live maps, downloaded and converted to sRGB. The hue holds. Live converted to sRGB averages (75, 30, 23) and (129, 99, 62); the re-bakes average (80, 32, 24) and (144, 112, 66). The lacquer's deep red-brown is the model's own colour, not a fault of the fix. Accepted.
- Upload route for the 114 temple Colors (orchestrator ruling): Open Cloud `assetType` Image. The returned id works directly as a ColorMap. Send one image as a trial inside the batch the creator approves.

## Tree

- v22 is 642 sub-meshes (largest 17,480 triangles, nothing decimated) and 179 atlases at 2048. It replaces all 686 live v21 tree entries; the names differ, so the swap is the whole tree block.
- Every v22 Metal map is flat 0. stage_full packs roughness and metal into one image, so the upload carries 537 embedded images.
- **Staging, real count (12 Dec).**
  - `work/claude-bellwood-v22/merge_pack.py` builds one pack from the 7 chunks: 642 nodes, 179 atlases, 111 toned Colors from pack_tone. Its self-check passes.
  - `stage_full.py --dry-run` on it plans **104 GLBs, 1.89 GB, largest 19,419,679 bytes** (limit 19,500,000). All 642 nodes are placed once.
  - At about 20 GLBs per Studio slot, that is 6 slots.
- **Crown (12 Dec): keep (c), no thinning.**
  - `thin_crown_sheet.jpg`: halving the shoots moves the cover share only from 30% to 25% (every other shoot object) or 26% (every other strand, by island parity; nothing decimated).
  - Against the stair reference, the reference reads as limbs running out into a branched lace. Ours reads as bristle clumps at the limb ends, and half the bristles is still bristles.
  - Shoots are about 10 of the 30 points; the rest is BarkTwigs. So the lever is twig form, not count. That is a model task for after the upload.
- **Root grip (12 Dec).**
  - The v22 `RootGrip.Replaces` list is 21 names, from the v21 rule with the z-range checked (`work/claude-bellwood-v22/replaces_v22.json`).
  - `grip_closeups.jpg`: one close-up per kept section that reaches below z 165, with the grip grey and the section red.
    - 00 to 03 are the front cascade roots running to the ground, which is intended.
    - Of the 10 sections cut at z 159 to 164, six read as joined: 04 and 13 sit on the grip, 11 and 12 are covered by it, and 08 and 09 rise out of other kept bark.
    - In 05, 06, 07 and 10 the camera sits inside the root mass, so they are unreadable.
  - No poke-through is seen. The Studio grip proof after landing covers the four unreadable ones.
  - `bellwood_tree_delta.py` needs the tier letter (R/M/F) stripped from its label pattern.

## Next

1. The one-sitting upload question for the creator (sent to the orchestrator, 12 Dec): 104 tree GLBs in about 6 Studio slots, then the 114 temple Colors as Image assets, with one trial first.
2. After the creator's yes: the upload, the registry swap, the new Replaces list, the delta tier-letter fix with its tests, a full verify_all and the Studio grip proof.

The trunk below the fork and the twig form are separate model jobs.

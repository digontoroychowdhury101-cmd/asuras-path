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
- **UV check, all 114 (orchestrator, 12 Dec), by script, no Studio.** The concern was that a re-bake with a different island packing would scramble on the live UVs, as v21's bark did. `work/claude-bellwood-v22/uv_fill.py` rasterises each decoded uploaded mesh's faces at 2048 and measures the painted share of those UV pixels, which are what the game samples.
  - The islands cover only 1 to 3% of the dense sheets. The rest of both maps is padding, so the island shapes that differ by eye are padding, not packing. `lacquer_gold_uv_overlay.jpg` shows the same crop of both maps with the live islands outlined. Inside the outlines both are painted with the same colour.
  - Island interiors (eroded 1 px): painted 99.98 to 100% on all 114.
  - Island edge pixels as baked: Soffit as low as 0.842 and Tile 0.877; Lacquer 0.984, Masonry 0.994, Gold 0.996; the rest 1.0. The live maps miss more: Tile18_01 0.337, Masonry05_01 0.592, Lacquer36_01 0.839, Gold20_01 0.866.
  - Fix: `pad_rebake.py` writes `rebake/out_pad/`. It grows paint 8 px into black texels only; texels still black after that (tiny islands the bake never reached, at most 2,218 px in Soffit22_01) take the atlas's mean painted colour, since each atlas is one material. Painted texels are unchanged (asserted). After padding, all 114 paint 100% of their UV pixels. **out_pad is the set to upload.**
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
  - The v22 `RootGrip.Replaces` list is 25 names, from the v21 rule with the z-range checked (`work/claude-bellwood-v22/replaces_v22.json`).
    - It was 21 until 13 Dec: the name pattern missed split pieces (`_01a_`, `_01aab_`), so `RootsR03_01a/b` and `RootsR05_01a/b` dropped out.
    - v21 replaced the whole of `Roots03_01` and `Roots05_01`, and these four sit at z 0 to 59, under the grip's z 160 cut, so they belong on the list.
  - `grip_closeups.jpg`: one close-up per kept section that reaches below z 165, with the grip grey and the section red.
    - 00 to 03 are the front cascade roots running to the ground, which is intended.
    - Of the 10 sections cut at z 159 to 164, six read as joined: 04 and 13 sit on the grip, 11 and 12 are covered by it, and 08 and 09 rise out of other kept bark.
    - In 05, 06, 07 and 10 the camera sits inside the root mass, so they are unreadable.
  - No poke-through is seen. The Studio grip proof after landing covers the four unreadable ones.
  - `bellwood_tree_delta.py` now reads the tier letter (R/M/F) and split letters on the index, with a test (`test_tier_letters`).
    - On the v22 pack it finds no foreign parts and gives the same 25 Replaces.

## Upload state at the pause (13 Dec, 21:07)

The creator's "Yes, upload" (12 Dec, 22:34) covers the 104 tree GLBs and the 114 padded temple Colors. Paused on the creator's word at 21:06.

- **Temple Colors: 114 of 114 uploaded** as Image assets, with no errors (ledger `work/claude-bellwood-v22/upload-ledger-colors.json`).
  - The trial, Lacquer36_01's Color, is image 77660979246912. Read back in Play, it matches the file within 1/255 (served at 1024).
  - At 19:45, 42 were Approved and 72 were still Reviewing. Re-read moderation before the swap.
- **Tree GLBs: 31 of 104 uploaded and Approved, p1 to p31** (ledger `work/claude-bellwood-v22/upload-ledger.json`, key prefix `landmark/`).
  - Studio restarted during slot 2, so p33 to p36 failed with "studio_id not connected" and sent nothing.
  - p32 has an Open Cloud operation (`1c784133-cfb6-47f9-8032-5a08259b4490`) but no asset id. Reconcile that operation before any retry, so p32 is not uploaded twice.
  - p37 to p104 were never sent. Slots 3 to 6 were withdrawn.
  - Slot folders are `work/claude-bellwood-v22/up/tree1` to `tree6` (18 hard links each, 14 in tree6). Rerunning `up/tree_run.sh` from slot 2 resumes on the ledger; set `ASURA_CLOUD_STUDIO` to the current Studio id first.
- **Swap: registry merged 14 Dec (below); the place stays on v21 until the Studio sync.**
  - Built locally but not committed:
    - `tools/assets/build_stone_finish.py` (Gold and Lantern finishes keep their MetalnessMap, plus the colour overrides);
    - `assets/STONE_FINISH_COLOURS.json` (old ColorMap id to new image id, 114 rows);
    - the rebuilt `assets/models/AsuraStoneFinish.rbxmx` (282 finishes).
  - The committed library is stale. A rebuild of today's registry with HEAD's builder gives 263 finishes, not 210. The new one differs from that only by the 19 metal finishes and the 114 colour swaps.
  - Rerun the builder after the tree registry merge, then commit all three together.

## Upload and registry merge (14 Dec)

- **Uploads done.** All 104 tree GLBs and all 114 temple Colors are Approved. Ledgers: `work/claude-bellwood-v22/upload-ledger.json` and `upload-ledger-colors.json`.
- **The "200 OK" bug.** After the 14 Dec reboot, Studio's `open_cloud_invoke` answered `-> 200` with no reason phrase. `upload_batch.py` matched the text `200 OK`, so its polling never saw a finished job and a 40-minute slot timed out. The read-back had the same fault: it saw 0 changes while 72 Colors were already Approved. Both now match the status code. No file was uploaded twice: jobs that had an operation id were polled, not resent.
- **Registry.** `read_full.py` (tree-only, `BELLWOOD_TASK=work/claude-bellwood-v22`, `BELLWOOD_DELTA=work/claude-bellwood-v22/delta_v22.json`) read back all 104 models and merged them: 219 kept, 642 added, 861 in all.
  - The v21 registry is kept for a restore at `work/claude-bellwood-v22/LANDMARK_KIT_UPLOADED.v21.json` (also at this commit's parent).
- **Generator manifest.** `kit_registry.py landmark` checks registry subs against the gitignored `assets/source/landmarks/bellwood_temple_colossal/manifest.json`. That file still listed the v21 tree, so it was rebuilt: the 219 kept temple subs plus the 642 from `work/claude-bellwood-v22/pack_merged/manifest.json`, with the piece's bbox, map size and no-decimation flag kept. It equals the registry's 861. The v21 copy is `work/claude-bellwood-v22/manifest.v21_live.json`.
- **Other changes.**
  - `RootGrip.Replaces` lists the 25 v22 names.
  - The fit test's root and twig patterns allow the tier letter.
  - `test_landmark_layout`'s tree sentinel now uses a v22 CrownF32 map. It fails on the v21 registry.
  - The stone-finish library was rebuilt: 282 finishes, 19 keep metalness, 114 re-baked colours.

## Studio swap (15 Dec)

- Full verify_all of the merge passed in a clean worktree (05:46); committed as 32e77e06.
- Studio, Development place in Edit: scripts synced to 32e77e06, then 0 differ. `studio_sync.py` now writes sources of 200k+ characters through ScriptEditorService, because the 388k registry was refused by `.Source`.
- Stone-finish library written in: old 210 finishes, new 282, 269 new or changed.
- Tree probe in Play: 617 of 617 placed, 25 left out by RootGrip, no empty meshes, no map failures. The 40-asset preload sample timed out in the stock 10 s window on a loaded machine and completed in 90 s with no failures.
- Grip proof: the four sections unreadable offline (05, 06, 07, 10) were measured with rays against the grip alone. Each foot is under the grip surface or touching it (06 at 1.0 stud). Details in `captures/win/bellwood_v22_swap/grip_proof.txt`. Camera stills there stay unreadable: temple walls surround the root mass.
- Pre-save: DuplicateSiblingScan PASS, PreSaveAssetCheck PASS (56), no Rojo lock or StylAnimator. Saved to Roblox, version 690. Not published.
- Before/after: `captures/win/bellwood_v22_swap/before_after.jpg` (approach, lower fork, front; same camera, same Play conditions).
  - Better: the crown is an open twig canopy instead of dark mush, the white shoot clusters and the white stair patches of v21 are gone, the roof tiles and red columns read clean.
  - Worse or open: the v22 bark reads pale ash-grey with horizontal streaks along the trunk and limbs, far lighter than v21's dark brown. One pale-blue cluster stays on the left of the crown in both after shots. Both are for the creator's eye.

## Bark tint (15 Dec)

The v22 tree read bone white in game, with pale streaks on every limb. The orchestrator ruled it a defect. Cause, checked in order:

- The uploaded maps equal the local ones. Decoded in Studio, the bark Color map averages about 51 and the Crown map about 83; the shared Metal map is black. No gamma, channel or upload fault.
- Slots and settings are right: ColorMap in the Color slot, AlphaMode Overlay, tint white, Material Plastic. The v21 and v22 registry entries carry the same fields.
- The v22 bake is bright: bark islands average about 125 of 255, while the whole v21 map averaged about 12. The place's light lifts that to near white, and the grain lines read as streaks.

Fix, a setting: `LandmarkLayout` ColossalTemple `BarkTint = {0.45, 0.40, 0.34}`, tuned in Play. `LandmarkWorld` passes it to `Kit.place` as a new optional `Tint` option, which sets `SurfaceAppearance.Color` on every Crown, Roots and BarkTwigs part (617 placed; no other part changes). `test_bellwood_fit` pins the value. No map was re-uploaded. The pale-blue clump left of the crown was not cured by the tint: see the next section.

Checks: verify_all passed (commit 1a21940a); synced, 0 scripts differ; tree probe 617/617, map failures 0; DuplicateSiblingScan and PreSaveAssetCheck pass. Saved to Roblox as v692; not published. Sheet: `captures/win/bellwood_v22_swap/tint_before_after.jpg` (v690 left, v692 right, same three views).

## Dropped maps and the dark fallback (15 Dec)

White clumps and a flat white sheet showed on the crown in an 11:00 Play run with 2.8 GB free RAM. They were tree parts the client drew without their SurfaceAppearance: tinting their part Color magenta turned exactly those patches magenta, and all 617 maps reported a successful fetch. A client short of texture memory drops some SurfaceAppearances and draws the bare part, which was pale grey. `Kit.place` now also sets a tinted part's Color to half the tint (0.225, 0.20, 0.17), about the tinted bark's mean, so a dropped part reads as dark bark. Commit 809b0048, verify_all passed, saved v705. The tree's texture budget (about 537 unique 2048 maps) is with perf-lag.

## The Hollow's vault veins (15 Dec)

The creator's "yellow sky lines" are the Neon veins `LandmarkWorld.cavernLights` lays on the Hollow's vault. The front view is inside the cave (ceiling at y 1069 straight overhead), and the vault's slate bands read as cloud. Of 955 bars, 172 partly floated and 134 partly sank into the stepped vault, which made the dashes. A joint is now kept only within 14 studs of the drawn vault, and a bar only where a ray at its middle lands within 2.5 studs of it; 448 remain (14 partly floating, 1 facing away from the interior). Colour (112, 86, 56): the first dark amber, (128, 66, 28), read red under Neon. Commits 8f9794fd and 7e8940c7, saved v706 and v708. Sheet: `captures/win/bellwood_v22_swap/vein_before_after.jpg`. Creator, 15 Dec: "Keep, dim amber". The veins stay as landed in 7e8940c7 and saved in v708; no further vein work. No answer on the iris ring, so it stays as it is.

## Twig form study (15 Dec)

Render-only, on the v21c study blend (nothing saved, exported or uploaded). A is today's crown fringe: 12 forked bristle sprays on all 32,028 tips, about 3.72 M triangles. B is 12 dendritic fans (a leader forking in two four times, roughly planar, kinked internodes) on one tip in three, scaled 1.45, about 3.83 M triangles. From the crown and from under it, A reads as dark bristle clumps at the limb ends; B reads as branched lace against the sky, closer to the stair reference. In the portrait the gain is small. Sheet: `captures/win/bellwood_v22_swap/twig_AB_sheet.jpg`; script: `work/claude-bellwood-v22/twig/twig_study.py` (local only).

## Crown fans built (15 Dec)

The orchestrator approved B without waiting for the creator; the build is offline only. `assets/source/landmarks/bellwood_temple_colossal/crown_fans.py` (local, gitignored) builds the 12 fans with the recipe's own sweep (same UVMap and fixed_uv/open_surface layers) and thins the fringe points to 1 in 3 at x1.45. `stair_reference.crown_fringe` calls it; on the built v21c blend it runs as a `-P` pre-pass before `preserve_pack.py`.

- Bake (heavy slot fanpack, 21 min): CrownShoots role only, all tiers, coverage 3,828,780 of 3,828,780 faces, 85 atlases (R 1, M 33, F 51), every map 2048. Library 4,308 tris, the study's exact count; nothing decimated.
- Tone: `tone_fans.py` matches the fan Colors to the limbs alone, so the uploaded twig maps keep their tone.
- Staging (local, nothing uploaded): the fans are staged on their own as 36 GLBs, 644 MB, largest 19,387,444 bytes (limit 19,500,000), 261 sub-meshes, largest 17,480 tris. A full restage would reshuffle most of the 104 uploaded GLBs, so they stay: the registry would drop today's 244 CrownShoots entries (87 atlases, 3.71 M tris) and add the 261. 74 names exist in both sets and get new ids. Delta: `work/claude-bellwood-v22/twig/fan_delta.json`; files: `work/claude-bellwood-v22/upload/fans/`.
- Sheet of the exported files: `captures/win/bellwood_v22_swap/fans_exported_sheet.jpg` (plate, then portrait, crown, from below, and eye height halfway up the stair at (0, 118, 58), today above fans) and `fans_exported_zoom.jpg`. Colour maps only, temple in flat colours. With the exported maps the gain is smaller than in the study: the brush-head clumps become finer, more open branching; the crown's overall mass is about the same.
- Not run: the checklist's silhouette score against the plate and an in-game check. Nothing reaches Studio before the creator's yes on the upload.

## Bare-crown study (15 Dec)

The orchestrator recommended "not yet" on the fan upload: on the exported files the fans and today's shoots look nearly alike, and both read as a fuzzy, pine-like crown where the plate's is bare. One render-only variant on the v21c blend (`work/claude-bellwood-v22/twig/twig_bare.py`, never saved), on the exported sheet's four cameras: the fringe on one tip in ten (3,203 of 32,028) at x1.6, long fans forking three times at wide angles with no side shoots (224 tris each, about 0.72 M shoot tris against today's 3.71 M), and the shared twig material's colour multiplied by 0.4. From below and halfway up the stair it reads as the plate does: limbs forking into fine dark lace with open sky between. Sheets: `captures/win/bellwood_v22_swap/bare_crown_sheet.jpg` (plate, today, bare) and `bare_crown_zoom.jpg`. The 36 staged fan GLBs are kept until this is decided.

## Bare crown built (15 Dec, route a)

The orchestrator chose route (a): the bare fans on the crown shoots only, one tip in eight. The crown fans above are superseded, and their upload question with the creator is withdrawn. `crown_fans.py` now builds the bare form: long fans forking three times at wide angles, no side shoots, 224 tris each, 2,688 in the library, on 4,004 of 32,028 fringe points at x1.6, seed 2215.

- Bake (heavy slot barepack, 8 min): CrownShoots only, coverage 896,896 of 896,896 faces, 41 atlases (R 1, M 16, F 24), every map 2048, nothing decimated.
- Darker than the limbs: `tone_bare.py` scales the baked Colors by 0.66 (the study's x0.4 in linear light). Pooled luma: limbs 119, shoots 79 before, 52 after. The uploaded twig maps along the limbs are unchanged.
- Staging (local, nothing uploaded): 11 GLBs, 191 MB, largest 19,375,352 bytes, holding 74 sub-meshes (largest 17,480 tris), 0.90 M tris in all. The 104 uploaded GLBs stay; the registry would drop today's 244 CrownShoots entries (87 atlases, 3.71 M tris) and add the 74, of which 54 reuse a name and take new ids. Files: `work/claude-bellwood-v22/upload/bare/`; delta: `twig/bare_delta.json`.
- Sheet of the exported files: `captures/win/bellwood_v22_swap/bare_exported_sheet.jpg` (plate; today above, bare below; portrait, crown, from below, stair). The crown reads as limbs forking into dark lace with open sky between and a ragged outline, as on the plate.
- Limb twigs, route (b): `bare_limb_twig_crop.jpg` (below and stair, today above, bare below). The light BarkTwigs show only as a few paler twigs beside the pale limbs and read as the step from limb to lace; they do not fight the dark crown, so (b) is not proposed.
- Tint and fallback: `Kit.place` keys the tint by the role's first word, so CrownShoots get the saved tint and the dark fallback colour with no code change.
- Not run: an in-game check. Nothing reaches Studio before the creator's yes on the 11 GLBs.

## Bare crown uploaded and merged (15-16 Dec)

Creator: "Yes, upload" (15 Dec, relayed by the orchestrator) for the 11 bare-crown GLBs only.

- Upload (studio lane, 15 Dec 15:23-15:28): all 11 Approved on the first pass. Ledger: `work/claude-bellwood-v22/bare/upload-ledger.json`.
- Merge: `read_full.py` tree-only (`BELLWOOD_TASK=work/claude-bellwood-v22/bare`, `BELLWOOD_DELTA=bare/delta.json`, `BELLWOOD_STAGE_OUT=upload/bare`) read back all 11 models. Kept 617, added 74, final 691. The other pieces and the 617 kept records are byte-identical; the 74 sit in 11 models with 41 colour maps.
- Generator manifest: `bare/manifest_swap.py` swaps the same 244 for the 74 (backup `bare/manifest.v22_live.json`); `kit_registry.py landmark` regenerated the module. The piece bbox is unchanged, since neither the builder nor the game reads it.
- verify_all in a clean worktree (16 Dec, 12:23): SUCCESS.
- In game, the first Play showed the 74 new parts hanging 355 studs low, under the limbs. The read-back had measured their centres against the bare set's own bounds, not the whole tree's. `bare/fix_centres.py` re-derived them from the staged GLBs with the offset all 398 kept tree records share with their own GLBs (constant to 0.0001; the bad set was equally constant, so only the base was wrong). Commit 850ff231 changes only those 74 centres; verify_all SUCCESS on it (16 Dec, 13:13).
- Play on 850ff231 (16 Dec): 74 placed, all with colour maps, tint 0.45/0.40/0.34, and the dark fallback colour on all 74. Centres Y 417-737, along the limbs. Stills: `captures/win/bellwood_v22_swap/bare_after_front.jpg`, `bare_after_stairMid.jpg`; before/after sheet `bare_before_after.jpg`.
- agy blind read (sides randomised): picked the new crown as closer to the plate in both views, high confidence. Only fault noted: faint pale speckle on the finest upper twigs from the stair, read as distance aliasing.
- Pre-save: DuplicateSiblingScan PASS, PreSaveAssetCheck PASS (56), no STYL data. Saved to Roblox as v722 (16 Dec, 13:22). Never Published.
- The 36 unuploaded fan GLBs in `upload/fans` are deleted.

## Trunk below the fork: cords study (16 Dec, offline, not uploaded)

Orchestrator's order, 16 Dec: one offline build for the trunk below the fork, nothing uploaded. The new crown, the vault veins and the iris ring are untouched.

Three biggest gaps against the stair plate, read from the v22 trunk renders:
1. Cord relief. The plate's trunk is a bundle of distinct twisted cords with deep dark crevices. Ours is one fluted column: its 18 strands are 3-7.5 studs against a 40-stud core and mostly sunk.
2. Base flare. The plate's trunk spreads at the foot into cords that pour over the upper roofs. Ours tapers 40 to 22 studs and runs straight into the roofs.
3. Twist. The plate's cords spiral visibly; ours turn 0.34 rad per segment and read straight.

Build: `tools/blender/landmarks/bellwood_trunk_cords.py`, a pre-pass on the v21c scene like `crown_fans.py`. It adds a new role, RootsCords: 26 cords, 4.7-7.75 studs thick, half proud of the live bark, twisting 79-136 degrees, one in four counter-wound. The tops taper and bury under the fork. Where the trunk meets a roof, the front cords drape over it (12 of them, 3-63 studs) and bury their tips. They use the live bark material, with the 6-stud UVs and the `bark_ridge`/`bark_moss`/`bark_blend` attributes it reads. LandmarkWorld would tint them as Roots. No live sub-mesh changes. `preserve_pack.py` gained the RootsCords entry in its tree table (local, gitignored).

- Checks (`work/claude-bellwood-v22/cords/cords_parts.json`): all 26 tops buried in the bark, max gap to bark or stone 0.0 studs, 24,440 tris. Export: 17 atlases at 2048, 17 sub-meshes, largest 3,118 tris, GLB 1.0 MB, nothing decimated. The re-import in the sheet render loads all 17.
- Rounds: 1 failed its own no-hanging-span check (5.2 studs); 2 rendered untextured (missing bark attributes, UVs six times too dense) and too fat; 3 is the export.
- Sheet of the exported files at matched cameras, plate at left: `captures/win/bellwood_v22_swap/trunk_cords_sheet.jpg`.
- agy blind (sides randomised): picked the cords as closer to the plate in all three pairs, medium confidence. Overall "partly". The cords add braided relief, but they read as a sleeve over the old shaft. Faults: blunt or claw-like tips above the middle roof, cord bark paler than the trunk, some clipping into eaves. My own read agrees.
- Cost: at the bark's near-tier density, 17 atlases means 68 map files for 24k tris.

Verdict: not upload-ready. The sleeve look comes from adding cords on top of a finished shaft. Closing it properly means building the cords into the trunk before the voxel fuse in `stair_reference.py`, so they share one surface, shading and bake with the limbs and roots. That is the full bark repack (about 90 minutes of heavy lane), a bigger job than this one.

## Trunk cords, fused into the recipe (16 Dec, code only, not run)

Orchestrator's ruling: the overlay is not uploaded; the cords go into the recipe before the voxel fuse. The bake waits for the creator's next round. The overlay script stays as the record.

- Code: `tools/blender/landmarks/bellwood_fused_cords_patch.py` adds `trunk_cords` to `stair_reference_v21.py` (private, gitignored, already patched here). It runs only with `VESP_TRUNK_CORDS=1`. It is built last in `aged_tree`, with the RNG restored after, so v21c's limbs, roots, root-grip cuts and grain phases stay the same. Stage 1 checks this: the `Tree {...}` stats line must match v21c's.
- Form, aimed at the stair cameras: six bundles of 26 cords (4.5-8 studs, as round 3). Each bundle winds 150-250 degrees round the trunk at about 48 degrees off vertical; its cords counter-twist inside it. A cord that meets a roof swells, spreads from its bundle and pours on as a root through the recipe's own `root()` (cling, eave arches, tapered diving tips, player route kept clear). That makes the splayed foot over the middle roofs. A cord that meets no roof sinks back into the trunk. Tops are buried under the fork. One bark tone, since it is the same fused shell, grain and attributes.
- Stages, each its own heavy-lane claim, scripts in `work/claude-bellwood-v22/cords/fused/`:
  1. `s1_fuse.sh`, about 10 min: rebuild with the cords, then the grey gate, clay renders of v21c and the fused tree at the plate, approach and trunk cameras (`work/claude-bellwood-v23/gate/pair.jpg`). Stop here if the foot and twist do not read.
  2. `s2_pack.sh barkR`, about 15 min: near-tier atlases, bake, export.
  3. `s2_pack.sh barkMF`, about 6 min: mid and far tiers.
  4. `s4_sheet.sh`, about 5 min: `fused_check.py` (chunks cover the bark exactly once, parts at most 17,480 tris, maps 2048), then the exported-file sheet against v722.
- Times come from the v21c build (under 2 min) and the v22 bark chunks (15 and 6 min). The whole job is about 36 min, not the 90 I estimated earlier.
- Upload, when the creator says yes, is bigger than the change looks. The fuse remeshes the whole bark shell, so every Crown and Roots part is new. Before any upload, `tools/assets/bellwood_tree_delta.py` must show the root grip's `Replaces` list unchanged.

### Stage 1 result (16 Dec, 15:33-15:36, one heavy claim)

- Build under 2 min. `Tree {...}` stats MATCH v21c, so limbs, roots and root-grip cuts are unchanged. 26 of 26 cords poured into roots. Twist 65-200 degrees. Bark is one shell (28 islands, largest 99.8%), 1.76 M vertices (v21c 1.59 M).
- Grey gate: `captures/win/bellwood_v22_swap/fused_gate_pair.jpg` (v21c above, fused below; plate, approach and trunk cameras).
- My read: the twist reads on the upper trunk from both stair cameras. The foot does not spill over the middle roofs: the cords leave the trunk at z 383-436 and pile on the top roofs beside it.
- agy blind (sides randomised): picked the fused tree for the twist in both views (high confidence) and for the spill in both (medium). Overall "partly": the trunk still reads as one solid column, not separated cords fanning wide.
- Verdict: the twist passes, the foot fails. No second fuse today (orchestrator). Next round, change these numbers before stage 1 again:
  1. Twist: set each bundle's turn rate from its own roof contact, so every bundle turns 150-200 degrees before it leaves. Today bundles 2-4 turned only 65-97 degrees because they meet a roof at z 409-436.
  2. Separation: 6 bundles become 5, half-width 9.5-12 becomes 11-14, centres pushed out from 1.15 to 1.6 bundle half-widths, so bark shows in dark grooves between bundles. Cords 26 become 20 at 6-9 studs, so the braid survives the voxel fuse at 250+ studs.
  3. Foot: give `root()` a cords-only option (existing roots unchanged). Stair-side pours of 160-240 studs instead of 80-150, fork depth 2 instead of 1, and allow eave drops up to 30 studs where a wall or roof is found below. Today root() turns along any open-air lip, which is why nothing reaches the middle roofs.
- Upload ids for the next round: `handoff/bellwood_fused_live_bark_ids.json`, made by `work/claude-bellwood-v22/cords/fused/upload_ids.py`. Live bark is 221 parts (Crown 149, Roots 72): 221 mesh ids and 209 map ids, all replaced. 24 are hidden in game today by the root grip. Run the script again with the stage 2-3 pack dirs and it lists which names are re-uploaded, which live ids go unused, which names are new, and any root-grip `Replaces` name that disappears.
- `s4_sheet.sh` now adds a matched crown view (stair foot, looking up at the crown) and prints the share of changed crown pixels. That proves the crown approved today is unchanged.

### Stage 1, round 2 (16 Dec, 15:40-15:43): fail, stopped for today

The orchestrator allowed one more fuse with the three changes: foot first, then separation, then twist.

- Code (`work/claude-bellwood-v22/cords/patch_fused_cords_r2.py`): `root()` gained a cords-only `spill` option. It allows eave drops up to 30 studs, and when it is off the existing roots are unchanged. Also 5 bundles of 4 cords at 6-9 studs, standing 1.6 half-widths out, and a per-bundle twist rate.
- Pre-fuse checks are asserts in the build. They need the temple's collision geometry, which only exists in Blender. All passed: tree stats match v21c, and all 46 pour roots end on stone with none on the player route or the gate front.
- Grey gate with the plate beside it: `captures/win/bellwood_v22_swap/fused_gate_pair_r2.jpg`.
- My read: worse than round 1. The twist became a near-horizontal collar round the upper trunk (twist up to 325 degrees). The foot still does not spill.
- agy blind: the fused tree's collar reads as "a sash or torus, with blobby lumps". Neither tree spills over the middle roofs (high confidence). Target match "no".
- The recipe is back at round 1 (the better gate). Round 2 is kept as `work/claude-bellwood-v22/cords/stair_reference_v21.round2.py`.

What round 2 taught:
1. Geometry, the real blocker. The trunk rises through tiers 3-5, so a cord can only meet the top roofs: tier 3 at about z 377 and tier 4 at about z 435. Every pour ended at tier 3's west eave lip (x about -85, z 375-390). The middle roofs are tier 2 (z about 311) and tier 1 (z about 237), at least 66 studs below any lip the cords reach. A 30-stud drop rule never gets there, and `root()` rightly treats an open 66-stud drop as a strut. So no setting of length, depth or drop makes the foot spill from where the cords leave the trunk.
2. The fix is authored routes, not settings. The terrace roots already pour over the lower tiers from hand-placed guides (`ROOT_GUIDES`, `terrace_roots`). The foot needs 4-6 guides like them on the stair side: from the trunk foot on tier 3's roof, down tier 3's front and side walls (wall-hugging drops, which `root()` supports when `face()` finds the wall), onto the tier 2 and tier 1 roofs. Each drop must record that it found a wall.
3. Twist: cap the lean, not the total angle. Each bundle's visible run is short (30-60 studs before its roof), so 150-200 degrees over that run makes rings. Round 1's fixed rate (about 48 degrees off vertical, 65-200 degrees in total) read correctly. Keep it.
4. Separation could not be judged under the collar. Retest the 5-bundle, 1.6-half-width layout with round 1's twist.

### Rounds 3 and 4 (16 Dec evening, after the week reset): the foot spills; the look is not there yet

The orchestrator asked for authored root routes and a separation retest, with two gate rounds at most.

- **Geometry probe** (`work/claude-bellwood-v23/r3/probe.py`, read-only, on the v21c blend). It corrects my round 2 note: the trunk foot already stands on the tier 1 roof (z about 250, x 0-80). The cords stopped short because of my own `z > 300` loop limit. Roof heights in front of the trunk:
  - tier 2 roof: z 335 to 320, y -130 to -104;
  - tier 1 roof: z 258 to 240, y -100 to -74;
  - tier 0 (gate hall) roof: z 186 to 178.
- **Code** (recipe gitignored; tracked record in `tools/blender/landmarks/bellwood_fused_cords_r3_patch.py` and `..._r4_patch.py`): six `STAIR_ROUTES` swept by `stair_roots()` into the bark.
  - Every 3 studs the spine is pressed onto the nearest stone, roof or timber within r+16 studs. Walls sit back under the eaves; at r+6 three routes found no wall.
  - A route with any sample off a surface is dropped and logged.
  - An assert keeps every sample off the player route (y < -46) and above the gate front (z >= 176 where |x| < 72).
  - It uses no global randomness, so tree stats still match v21c.
- **Round 3** (round 1 twist, separation retest at 5 bundles of 4 and 1.6 half-widths out, routes lying on the roofs) failed. Pair: `captures/win/bellwood_v22_swap/fused_gate_pair_r3.jpg`. The wider bundles brought the collar back. Roots lying on roofs barely show from the stairs, because the roofs are seen edge-on.
  - agy, blind: collar and blobs, tips stuck on, no spill (high confidence). Target match "no".
  - **Separation verdict: keep round 1's six bundles.**
- **Round 4** (round 1's cords exactly, plus six thick drapes): 10-stud roots tapering slowly, from the trunk foot over the tier 2 and tier 1 eaves, hanging down the front to the gate-hall roof (z 175-185). Pair, with the creator's plate beside it: `captures/win/bellwood_v22_swap/fused_gate_pair_r4.jpg`.
  - Tree stats MATCH v21c. 26/26 cords, 6/6 routes kept (94-274 studs each). Bark is one shell (30 islands, largest 99.8%), 1.80 M vertices.
  - My read: the foot now spills over the middle roofs and down the front from both stair cameras. The drapes hang too straight and evenly, a little like columns, and the wrap under the fork shows.
  - agy, blind: the fused tree visibly spills over the middle roofs and down to the entrance gable, in both views, high confidence. It reads wrong in four places: a horizontal collar under the fork, blobby lumps where roots cross the left-center eave, roots that look stuck on, and stiff pipe-like drapes on the right. Overall "partly".
- **Status:** the gate's pass condition (visible spill) is met; the look is not. Stages 2-4 not run, pending the orchestrator. The recipe is left at round 4. Backups are in `work/claude-bellwood-v22/cords/` (`after_round1`, `round2`, `round3`).
- **Next round fixes, in order:**
  1. **Collar:** ease the twist in from the fork (`rate x smoothstep(drop / 60)`) so cords leave the fork near vertical instead of turning at full rate at once.
  2. **Stiff pipes:** give each drape a sideways meander of 6-10 studs and vary its radius. Split each drape's lower third into 2-3 fingers that grip the gable, as terrace_roots' fingers do.
  3. **Blobs at the eaves:** smooth the pressed spine (moving average over 3 samples) and arch over each lip at 0.6r above it. Today the samples snap between the lip and the wall behind it.
  4. **Continuity:** start each route at a cord's hand-off point, so the cords flow into the drapes instead of the drapes starting on their own inside the bark.

### Bronze crown colour, no green (16 Dec evening)

- Live `Vesp_Bellwood_GiantCrown__Bronze_Color` (`rbxassetid://94965113237175`, used by all seven `Bellwood_GiantCrown__Bronze*` subs of model `rbxassetid://70377213417316`) measured 46/51/36 mean RGB, with green above red in 89.8% of pixels.
- Regraded by `tools/blender/landmarks/bellwood_bronze_nogreen.py`. Each pixel keeps its luminance and takes a new hue, with R >= G >= B everywhere. The result is `assets/source/landmarks/bellwood_face/maps/Vesp_Bellwood_GiantCrown__Bronze_Color_nogreen.png` (2048, gitignored): mean 61/46/31, G>R 0.00%, mean luminance -0.2%.
- Side-by-side in Bellwood v21 light and in a warm low sun: `captures/win/bellwood_v22_swap/bronze_nogreen_sidebyside.jpg`. The new bronze reads as aged dark bronze with no green; in flat light it leans a little towards dark wood. Raising the mean towards 70/52/34 or lowering roughness would add shine.
- Where the green came from: `tools/blender/landmarks/bellwood_giant_crown.py` `materials()`, `Hi_Bronze tint=(0.42, 0.55, 0.42)` and `stone_tint=(0.6, 0.75, 0.6), moss=0.5`. Change these before any crown rebake.
- **Uploaded (17 Dec, creator "Resume. Yes").** sha256 rechecked (94fa973f...) and uploaded once as an Image: `rbxassetid://81374502496375`, Approved. Ledger: `work/claude-bellwood-v23/bronze_up/upload-ledger.json`.
- Registry: the seven `Bellwood_GiantCrown__Bronze*` ColorMaps point at it in `assets/LANDMARK_KIT_UPLOADED.json`; `kit_registry.py landmark` regenerated `LandmarkKitRegistry.luau` (14 lines, nothing else).
- In game a registry ColorMap alone changes nothing: the server cannot write SurfaceAppearance maps, so VesperholdKit swaps in a build-time finish from `ServerStorage.AsuraStoneFinish` keyed by ColorMap id. `build_stone_finish.py` now includes the crown bronze (metal, keeps its metalness map). Only that one item was added to `AsuraStoneFinish.rbxmx`.
- **Stale finish file (not fixed, out of scope):** the committed `AsuraStoneFinish.rbxmx` was built from an older registry. A full rerun of `build_stone_finish.py` today would drop 155 temple finishes and add 133 for the current ColorMaps. Check the place's copy before rerunning it.
- **In place (18 Dec 02:35).** The Edit patch (`work/claude-bellwood-v23/bronze_up/studio/edit_patch.luau`) added the finish item; the registry rows were already synced. In Play all seven parts drew 81374502496375. The crown sits on the GiantFace about 850 studs out along the approach, not in the stair view, so the still is a close shot of the bells. Old map, swapped in during Play only, beside the new: `captures/win/bellwood_v22_swap/crown_bronze_ingame_old_new.jpg`. The old reads olive-grey; the new reads warm dark bronze.

### Pass A: the left terrace fan (16 Dec night)

The orchestrator compared round 4 with the plate. Ruling: remove the six drapes and the collar; keep round 1's cords with the twist eased in from the fork; build the fan over the left terrace walls beside the entrance first (Pass A), and the spill from under the second roof (Pass B) after it.

- **Trunk:** `bellwood_cords_ease_patch.py`. The twist runs at `rate * min(drop, 110) * smoothstep(drop / 60)`, so cords leave the fork near vertical. The drapes now build only with `VESP_STAIR_DRAPES=1`. The orchestrator judged the trunk "clearly better without the drapes": leave it.
- **A1 (`bellwood_left_fan_patch.py`):** five roots through `root()` from the podium. They knotted on the first terrace. Cause: `steer()` pushes every root away from the gate hall while |x| < 104 and z > 60, even far in front of the hall.
- **A2 (`bellwood_left_fan_steer_patch.py`):** fan roots skip that push once y > -40, behind a `FAN_ON` flag. They still stopped short: the goals sat inside the stair's keep-clear band (|x| < half-width + 7), where `blocked()` ends a root.
- **A3:** the goals moved outside the band. A forked fan now runs diagonally toward the rail, but it stops at the middle terrace, clumps where it leaves the podium and is narrow. Pair: `captures/win/bellwood_v22_swap/fused_gate_pair_passA3.jpg`. The orchestrator called it the right direction.
- **Probe:** `work/claude-bellwood-v23/a4/heights_left.json`, stone tops on a 3-stud grid over x 20-232, y -90-270. Left-side lips at y -37 (hall front, from z 113 on the podium, 157-173 on the wing), 40 (81 to 66), 77 (67 to 52), 113 (53 to 35), 151 (36 to 23; the wall directly behind the left lion), 187 (22 to 8) and 226 (to ground). The lion plinth (z 30) covers x 41-68, y 189-216. `blocked()`'s gate rule (|x| < 72 below z 176) has no y limit, so it covers the whole rail side; under `FAN_ON` it now applies only at y < -40.
- **A4 (`bellwood_left_fan_a4_patch.py`):** six authored spines (`FAN_SPINES`, `fan_path()`), skinned by `root(path=...)`; `root()` grows only the forks. One dominant limb (r0 13, others 5.5-7.5). Starts at x 84-208, none side by side. Taper r0 to about r0/2 to 1. Stats match v21c; spines 1 and 2 kept whole down to the lion; spines 3-6 cut by cling's strut check at about z 122 on the tall hall and wing fronts. Raking-light plate camera (`clay_rake.py`): `captures/win/bellwood_v22_swap/leftfan_plate_live_a4_2x.jpg`.
- **My read of A4: fail.** It reads as a narrow stack of lumps in one column down the middle terraces, not a fan. The authored spines run mostly toward the camera (along +Y) over the terrace tops and drop almost straight down each face, so from the stair they foreshorten into a column. The plate's roots sweep sideways across the wall faces in long diagonals.
- **agy blind read (A = A4, B = live; key in work/claude-bellwood-v23/gate/agy_key_a4.txt):** it picked B, the live tree, as closer to the target (medium confidence). Not a fan: "a vertical column" with sparse, disconnected arcs; no roots cross the lowest wall or reach the rail; ends mostly blunt; pieces look stuck on under the upper balustrade. Verdict: fail. Biggest gap: no continuous, sweeping, multi-forked fan from the upper trunk down to the lowest walls. Per the ruling (no A5), Pass A stopped here and Pass B was not started.
- **Lesson for a next attempt:** author the runs ACROSS the wall faces (mostly along X on each face, dropping slowly) and keep the terrace-top crossings short. Lay the face runs on the faces themselves, not over the tops. Split the tall hall and wing fronts into supported steps, or start below them.
- **Recipe state:** left at A4. A3 is in `work/claude-bellwood-v22/cords/stair_reference_v21.passA3.py`; the patch scripts rebuild any step.

### Fan Gate 1: root lines only, parked (17-18 Dec)

After A4 the orchestrator ruled one new method, tested with bare tubes before any skinning. Scripts and logs are in `work/claude-bellwood-v23/g1` (gitignored).

- **Tries 1-2 (screen space):** a smooth shell lofted through the outer lips, with curves drawn in plate-camera pixels and cast onto it. Both failed: the single limb reads as a pole, and from the left the runs make one parallel bundle down the slope. The plate camera looks down the stair, so every screen curve becomes a downhill run. Sheet: `captures/win/bellwood_v22_swap/fan_gate1_lines_t1_t2.jpg`.
- **Try 3 (plan view, the last):** five runs start hidden in the live root bundle on the top terrace. Each runs sideways to its own drop point, then steps lip by lip. Heights come from a stone-only raycast grid, with an envelope that arches 3.5 studs off each riser; tips are tapered and end on stone. From the left the runs are apart and stepped; the approach is clean; the stair band and the lanterns are clear. Sheet: `fan_gate1_lines_t3.jpg`.
- **Why it fails:** our plate camera sits at z14 and looks steeply up, so no tread is visible, and runs lying on treads show only as stubs on the risers. The creator's plate is shot from about terrace height. agy blind read: marginal, low confidence, "scattered stubs".
- **Ruling:** the fan is parked. The recipe default stays the approved trunk with the fan off (`bellwood_default_trunk_patch.py`). Any future fan must hang across the wall faces, or the plate camera must be raised to terrace height first.

## Next

1. The creator's read of the tinted bark. Against the dark storm sky the tree's silhouette now has less contrast in the front view.
2. Vault veins: kept, dim amber (creator, 15 Dec). The iris ring is unchanged; no answer on it.
3. Bare crown: live in the place (v722). The creator's look at it in game is next. The trunk below the fork is a separate model job.

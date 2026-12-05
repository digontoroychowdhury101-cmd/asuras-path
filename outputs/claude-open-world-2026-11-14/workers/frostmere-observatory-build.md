# Frostmere Ruined Observatory: build notes (5 Dec 2026)

LANDMARK-BUILD-SPEC section 4, the Ruined Observatory. The art is Sovereign Wu's observatory kit under snow and ice. Opus built the snow pass with blender-director and blender-modeler, under `work/vesperhold-claude/heavy.lock`. codex-worker wrote the placement. The plan is in `frostmere-dragon-observatory-brief.md`.

## Builder

`tools/blender/landmarks/frostmere_observatory.py` (headless):

```
"C:/Program Files/Blender Foundation/Blender 5.3/blender" -b --python tools/blender/landmarks/frostmere_observatory.py
```

- It imports Wu's six GLBs from `assets/source/landmarks/starless_observatory_kit/` and wires in Wu's 2048 maps from that kit's `maps/`. The GLBs carry only flat colours.
- Wu's Stone and Bronze sub-meshes are unchanged, so an upload can reuse Wu's mesh and map assets.
- It adds two sub-meshes to each piece:
  - **Snow:** a cap on every up-facing face that is open to the sky. The cap is lifted, thickened by a noise field and rolled at its rim. The piers also get a drift round their foot.
  - **Ice:** icicles under every down-facing face with clear air below it, with uneven lengths.
- Snow uses Frost_Snow and ice uses Frost_Ice (frostmere_common).
- Outputs go to `assets/source/overworld/frostmere/` (git-ignored) and `parts/observatory.json`. Eye renders go to `captures/kit/frostmere/eye_Frost_Obs_*.png`.

| Piece | Studs (X, Y, Z) | Sub-meshes (tris) |
|---|---|---|
| Frost_Obs_Pier | 36.8 x 74.8 x 35.5 | Stone 3,098 · Ice 3,460 · Bronze 1,132 · Snow 808 |
| Frost_Obs_PierSnapped | 43.6 x 48.3 x 42.7 | Stone 3,348 · Snow 3,292 · Ice 2,280 · Bronze 1,032 |
| Frost_Obs_Rib | 150.2 x 81.3 x 25.2 | Bronze 5,216 · Snow 1,512 · Ice 940 |
| Frost_Obs_RibBroken | 45.0 x 53.7 x 6.6 | Bronze 4,284 · Snow 632 · Ice 240 |
| Frost_Obs_Armillary | 45.4 x 26.6 x 29.8 | Stone 3,694 · Bronze 2,648 · Snow 2,304 · Ice 1,020 |
| Frost_Obs_Balustrade | 16.2 x 9.8 x 2.6 | Stone 1,350 · Snow 192 · Ice 140 |

The Pier and PierSnapped sizes include the foot drift. Their placeholder collides only on the 15 x 15 stone column.

## Placement

- **Pad:** `FrostObservatory` in Overworld `data()` at (-4230, -7410), Y 707, R 165, Blend 251. A blend of 251 is the smallest that keeps the rim slope under 0.35.
- **Slots:** in `snowHeroes()` in BiomeDressing, as a ring of radius 140:
  - six Piers and four PierSnapped, the snapped ones together on one side;
  - three Ribs on intact piers, each springing 59.2 up and 5.2 in from its pier's origin, with the crown meeting near the ring centre;
  - three RibBroken on the collapsed side;
  - the Armillary off centre;
  - eight Balustrade runs in two arcs at radius 155.
- `tools/test_frostmere_observatory.luau` checks the ring, the pad height and slope, the rib facing, and the road, marker, egg and hero clearances.
- test_vesperhold_massing is re-baselined for the pad: -15,228.8 on the sum.
- The site is 738 studs from Watchpost Ruins. No site within 600 studs met the relief and clearance rules.

## Upload (5 Dec 2026)

- The six Observatory GLBs and the six Ice Dragon GLBs carried 2048 PNG maps and came to 10–63 MB. `work/win-134/pack_frost.py` re-encodes the embedded maps in place, using the same rules as vesp_embed: colour becomes JPEG q90 and the normal map JPEG q92 4:4:4, metal/roughness stays lossless PNG, and the geometry and 2048 size are unchanged. The Observatory pieces dropped to 4–8 MB and the dragon to 10–26 MB.
- `glb_split.py` split the Skull, both RibArches and the SpineTail into two parts each.
- 16 uploads, all Approved; ledger at `win-134-frost-obs-dragon-ledger.json`.
- `registry_readback.py region` merged 12 pieces, and `kit_registry.py frostmere` now lists 44 pieces. The 13 new materials (Drg_*, Vesp_Observatory_*) were added to the git-ignored `upload_manifest.json`.
- Play, single client:
  - all 11 dragon slots are textured meshes; the skull is 64 x 67 x 193;
  - all 25 Observatory slots are textured: 6 Pier, 4 PierSnapped, 3 Rib, 3 RibBroken, the Armillary and 8 Balustrade at radius 155.
- PreSaveAssetCheck PASS (51). Development v386 saved.

## Owed

- The two-player Play check.
- In-game captures (the title-screen camera blocked a capture).
- An establishing render of the assembled ring, to check against the concept's dome silhouette.

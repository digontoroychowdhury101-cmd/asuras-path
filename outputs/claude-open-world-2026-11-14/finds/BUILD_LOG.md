# Story finds: five hero props (expansion 98ba4c46, 18 Dec 2026)

Brief (orchestrator, 18 Dec): one small hero prop per story find, readable from 15 studs without text, at the canon sizes and prompt points (canon-world's FOR Expansion lines, 01:51). Two builds at most, agy names each blind, bar 4 of 5 named and 7+ on looks. Upload nothing.

- Script: `tools/blender/finds/story_finds.py` (headless, procedural maps 512 px, the scale map 1024 px; no outside sources). Sheets: `tools/blender/finds/finds_sheet.py`.
- GLBs (private, gitignored): `assets/source/finds/upload/Find_*.glb`. Pivot is the site origin on the floor; front is the site's -Z.

## Builds

| Build | agy named right | Looks (crate, slate, scale, ward, chart) | Sheet |
|---|---|---|---|
| 1 (after a helper fix) | 2 of 5 at 15 studs | 5, 3, 3, 6, 4.5 | `finds_b1_review_sheet.jpg` |
| 2 (last) | 4 of 5 (scale unread) | 5, 3, 3, 5, 4 | `finds_b2_review_sheet.jpg`, blind `finds_b2_blind_sheet.jpg` |

- The naming bar is met. The looks bar (7+) is not met on any prop.
- agy's main build 2 faults:
  - **Scale:** reads as a teardrop plaque; the ring and boss read as a face.
  - **Slate:** the tallies read as pasted bars, and the snow cap meets the rock in sawtooth edges.
  - **Crate:** the ore reads as mud, and the tag as clay.
  - **Ward:** the cloth reads as clay, and the rope tail is stiff.
  - **Chart:** too small at 15 studs.
- An early bug: `grab()` used a set of BMVert wrappers, which did not survive the bmesh ops, so earlier pieces were moved twice. It now uses an int layer.

## Build 2 numbers

| Prop | Size x,y,z (studs; canon) | Tris | Largest sub-mesh | Sub-meshes |
|---|---|---|---|---|
| OssuaryLookout | 3.65, 2.65, 3.69 (4.3, 2.7, 3.3) | 9128 | Rock 5440 | 5 |
| WardenRopeWard | 1.80, 4.36, 1.48 (1.6, 4.2, 1.4) | 3800 | Footstones 1600 | 7 |
| ScrapedStarChart | 2.92, 1.44, 2.23 (2.8, 1.2, 2.2) | 2784 | Stone 1280 | 4 |
| CompactBuyersTag | 2.82, 1.87, 2.32 (2.9, 1.8, 2.2) | 3774 | Wood 1048 | 6 |
| RingedScale | 2.64, 2.24, 3.45 (3.0, 2.3, 3.1) | 6030 | Scale 3776 | 4 |

Not checked: a Studio import, the prompt points against the mesh, and the Snowfields MeshParts budget. FindSites.luau says Snowfields stands at its budget, and OssuaryLookout is 5 sub-meshes.

## 20 Dec: slate r19 and scale r11, held for the creator

`story_finds.py` now rebuilds both GLBs (gitignored under `assets/source/finds/upload/`): run it with AMBER_ONLY=Find_OssuaryLookout for the slate.

| Find | Build | Size (target) | Tris, max sub-mesh | sha256 | Blind read |
|---|---|---|---|---|---|
| RingedScale | r11 | as passed | as passed | 2e7405186e75644e6292a633420eb85cd4ed2d63cf07d1c8d9e8d26f6e324e60 | passed (READY) |
| OssuaryLookout | r19 + rime | 3.65, 2.44, 3.61 (4.3, 2.7, 3.3) | 14002, 13558 | 2d5e61483908a37833853ed0df4e5b11dd7c8abc752e046ee2bc566d11c2a8ef | 5/10 |

- Slate r19 is the fallback: no in-world rock lies within 14 studs of its site, so it keeps its own boulders.
- Last pass (orchestrator, 20 Dec) was texture only: rime packed into the six tally grooves, and a frost line on the top edge and the lee side.
- agy's remaining faults:
  - six ungrouped bars read as a rune or a fence motif as easily as a count;
  - the strokes look uniform and chalky;
  - the line of writing under them pulls it toward a sign.
- Per the ruling, it goes on the held list as it is, with its score, and slate work ends.
- The three frozen finds still match finds3_asked_2026-12-18.sha256.
- Nothing is uploaded.

## 20 Dec: scale uploaded (creator yes)

- The creator answered "yes for the rest" on the held list, relayed by the orchestrator.
- RingedScale r11 (sha256 2e740518…, as on the held list) was uploaded once and Approved: rbxassetid://84221593438454, operation 155ce63e-6a9b-4f38-b424-79adbaa15899, ledger `work/finds_up4/ledger.json`. It is now in `FindSites.Models`.
- No credit row: the props use no outside sources.
- The slate (2d5e6148…, 23.8 MB) is above the 20 MB Open Cloud limit and is not uploaded yet.

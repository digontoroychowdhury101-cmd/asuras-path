# Frost_Lantern_One: the Frost_Lantern as one MeshPart (8 Dec 2026)

Why: the lookout ledge needs a lantern, and Snowfields sits at 2,998 of 3,000 MeshParts. The orchestrator ruled (09:55) that the
ledge lantern is one MeshPart, and approved a bake (10:20), because the four source subs do not share an atlas and
`glb_merge.py` cannot join them. Script: `tools/blender/overworld/frost_lantern_one.py` (Blender 5.3, headless, one
heavy.lock hold 10:47:19 to 10:48:07 including the compare renders).

Skills: blender-director and blender-modeler were invoked fresh for this bake (8 Dec, after the orchestrator's 10:20 approval). texture-workflow and uv-workflow were loaded for the bake and the atlas. Accepted by the orchestrator at 10:52.

## What the script does
- It joins Frost_Lantern's Stone, Iron, Snow and Glow subs into `Frost_Lantern_One__Stone`. No vertex moves: the bounds drift
  is asserted under 1e-5 and the triangle count is asserted equal.
- It gives the join a new UV map. The seams come from the source islands and the material borders. The map is
  angle-unwrapped, area-averaged and packed into 0 to 1 with a 16 px margin at 2048. The script asserts that the source UVs
  are unchanged.
- It bakes the four source materials as Emit, so no light enters the maps. Colour is sRGB. Roughness and metalness are linear.
  Tangent normals come from the source normal maps. An emissive mask is white on the glass only.
- It exports one GLB primitive with one material, re-imports it into an empty scene, and checks it.

## Numbers
| Check | Result |
|---|---|
| Triangles | 740 (source 740), one sub-mesh, far under the 18k cap |
| Re-import | 1 mesh, 1 material, height 12.256 (source 12.256) |
| Bounds (Blender, z up) | x -3.48..3.498, y -3.57..3.363, z -1.556..10.7, same as the source |
| Maps | 2048: Color, Normal, Roughness, Metalness, Emissive |
| Colour, baked against source per face | mean abs 0.0076, p95 0.059 (0 to 1 scale) |
| Zero-area faces, zero-length edges, loose vertices | 0, 0, 0 |
| Open edges, shells | 1,128 and 305: the kit's own separate shells and sheets, kept as they are (no vertex may move) |
| Glass centre | (0, 0, 7.5) Blender. From the mesh centre in Roblox: about (0, 2.93, -0.10). The committed LampHead value (0.01, 2.93, 0.1) is within 0.2 stud; set it exactly at placement. |

## 0xkense1 checklist
- 1 Route: our own kit mesh, re-baked. Nothing sourced.
- 4 Rules: origin unchanged, one sub-mesh under 18k tris, 2048 maps.
- 7 Assembly: the bounds and triangle count match the source.
- 8 Cleanup: counted only, because the ruling forbids moving vertices. No new defects.
- 10 and 11: no modifiers, no decimation.
- 14 Export: re-imported and counted, as above.
- 2, 3, 5, 6, 9, 12, 13 and 15 do not apply: no new geometry, no rig, no clips. Placement is checked in Studio.

## Matched before and after renders
The four-sub original is on the left and the baked lantern is on the right. The camera and light are the same, and at night
both glass faces glow at strength 6.
- `compare_day_front.png`, `compare_day_high.png`, `compare_day_lamp.png`
- `compare_night_front.png`, `compare_night_high.png`, `compare_night_lamp.png`

Verdict: same silhouette, iron, snow patches and glass colour by day; same glow through the mask by night. The roof stone
reads slightly softer in the high view, where the 512 source map is resampled into the atlas.

The first hold (10:38) failed: the script switched the active UV map in Edit Mode, so the unwrap rewrote the source map and the
lantern rendered black. The script now switches the map in Object Mode and asserts the source UVs are unchanged.

## Backlog (later polish, not this upload)
- From above, the roof's snow patches read as flat white triangles. Feather their edges along the roof planes (orchestrator, 10:52).

## Owed in the 6b/21b Studio turn
- Upload the mesh and its five maps, then a LoadAsset readback.
- Add the registry row, the GATE_KIT row (`Stone:740`), and an AsuraForestFinish SurfaceAppearance with EmissiveMaskContent.
- Place it on the ledge behind the slate. Snowfields goes to 2,999.
- Check that the night light and the glass glow switch on at dusk.

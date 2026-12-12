# Ancient Giant

Run from the repository root in PowerShell. The orchestrator holds `work/vesperhold-claude/heavy.lock` for each Blender command and runs one job at a time. Use Blender 5.x with Cycles and the bundled glTF importer and exporter. The scripts print the exact version.

```powershell
python -m py_compile tools/blender/overworld/forest_look/ancient_giant.py tools/blender/overworld/forest_look/render_giant.py tools/test_ancient_giant_spec.py
python tools/test_ancient_giant_spec.py
blender -b --python-exit-code 1 --python tools/blender/overworld/forest_look/ancient_giant.py -- --variant both
blender -b --python-exit-code 1 --python tools/blender/overworld/forest_look/render_giant.py -- --variant both
```

Use `--variant A` or `--variant B` on either command for one tree. Both commands default to both trees. A single build preserves the other manifest entry. Set `$env:VESP_CYCLES_CPU="1"` to force CPU baking. Allow roughly 5–25 minutes per tree for generation and 3–20 minutes for its four previews. These are planning estimates pending the first timed run. The previews use 24 Cycles samples.

## Scale and shape

Bellwood uses one Blender unit per stud, Z up, facing -Y. The exporter converts to Y up. Keep Scale 1 and the trunk centre at ground level. At 0.28 m per stud, A reaches 238 studs (66.64 m) and B reaches 251 (70.28 m). Their full bounding heights include another 3.5 and 3.8 studs below ground.

Edit `SPECS` for seeds (317 and 853), height, crown base and width, trunk diameter at six studs, flare, lean in degrees, seat depth and counts. Each root drives one buttress. The skirt has 56 channels that merge into 40 furrows. The low mesh carries the full relief through 40 studs and blends it out by 48. The high mesh continues the furrows into the crown. Each bark role gets its own UV space to keep detail at path level. Cycles projects tangent normals and an emission pass carrying height, slope and noise. The latter controls the colour and roughness of moss. All surfaces are procedural.

## Files and import

The generator writes to `assets/source/overworld/forest_look/`.

- `Ancient_Giant_A.glb` and `Ancient_Giant_B.glb` contain six named meshes each with embedded textures.
- `ancient_giant_parts.json` uses Bellwood's upload manifest structure. Each piece includes triangle counts, Roblox XYZ bounds, material assignments, loose map paths and the ground pivot. The generator records the existing Bellwood registry and Studio target as metadata only. It neither uploads nor registers assets.
- `maps/Ancient_Giant_{A,B}_Bark_{Trunk,Roots,Limbs}_{Color,Normal,Roughness}.png` holds the per-role bakes. Both variants share `maps/Ancient_Giant_Leaf_{Color,Normal}.png` and `maps/Ancient_Giant_MossHang_Color.png`. All maps are 2048 square. Use OpenGL normals. Set DoubleSided on both crowns and MossHang, with SurfaceAppearance AlphaMode set to Transparency.
- The preview command reads the GLBs and writes `renders/Ancient_Giant_{A,B}_{whole,path,roots,crown}.png`. The path camera sits five studs high, 25 studs from the pivot. The ground plane and 5.5-stud capsule appear only in the preview scene.

## Triangle checks

Each tube interval contributes two triangles per side. Each end fan adds one per side. Cards rely on double-sided materials. No decimation runs.

| Mesh | Construction | A | B |
|---|---|---:|---:|
| Trunk | 160 sides × (54 × 2 + 2 caps) | 17,600 | 17,600 |
| Roots | 8 or 9 × 20 × (28 × 2 + 2), plus 12 forks × 10 × (14 × 2 + 2) | 12,880 | 14,040 |
| Limbs | 5 or 6 × [24 × (30 × 2 + 2) + 3 branches × 12 × (16 × 2 + 2)] | 13,560 | 16,272 |
| Crown_1 | 48 clusters × 48 cards × 2 quads × 2 | 9,216 | 9,216 |
| Crown_2 | Same count, separate clusters | 9,216 | 9,216 |
| MossHang | 34 or 41 strands × 2 crossed strips × 10 quads × 2 | 1,360 | 1,640 |
| Total | Six meshes | 63,832 | 67,984 |

The generator logs the layout before meshing. It checks closed bark topology and contact between each mesh and its parent, then compares names, materials, triangles and bounds after importing into an empty scene. The checks cover whole meshes. Inspect individual forks, floating leaf cards, alpha edges, moss placement and bake seams in the stills. Compare the path view to the creator plate before approval. Camera fit, silhouette overlap (target 0.85), depth and relief review still need the reference. Check the measured size and map resolution again in Studio before placement.

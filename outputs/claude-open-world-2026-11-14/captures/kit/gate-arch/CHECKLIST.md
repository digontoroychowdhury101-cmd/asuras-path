# Gate Terrace arch and fingerpost: modelling checklist (docs/modeling/0XKENSE1_NOTES.md)

Scripts: `tools/blender/overworld/gate_terrace_arch.py` (`Frost_Gate_Arch`) and `tools/blender/overworld/waystone_sign.py`
(`Waystone_Sign_Post`, `_ArmHigh`, `_ArmLow`), both headless Blender 5.3.0, sharing `region_seal_pillar.py`'s part pipeline.
The numbers come from each build's `manifest.json` (work/vesperhold-claude/gate-arch, waystone-sign; second pass, 8 Dec).
Renders sit beside this file and in `../waystone-sign/`.

| # | Check | Arch | Fingerpost |
|---|---|---|---|
| 1 | Route | Ruler shapes, coded. No generator and no store asset | Same |
| 2 | Size | 66.06 x 15.28 on plan, 51.02 above grade, 2.0 below; studs are Blender units | Post 2.02 across, 10.84 tall (0.81 below grade); arms 8.51 long |
| 3 | Parts list | `parts.json` written before any geometry, every part checked against it | Same |
| 4 | Rules | Base-centre origin on grade; opening on Roblox local Z; 2048 atlas | Post foot on grade, shared by all three; an arm points local -X |
| 5, 6 | Renders | Two rounds; the first found the impost notch, bare pinnacles, thin snow and oversized collars, all fixed in round 2 | The text field was too small and the figure blocked the camera in round 1; fixed in round 2 |
| 7 | Assembly | Every part touches its parent; 1,261 rays through the passage, none blocked; bell's lowest point at 29.86, clear of the 34.83 apex path | Both arms touch the post; each face's text field is 8.91 sq studs, flat (plane error 0) |
| 8 | Cleanup | Transforms applied; no coplanar faces; normals checked on reimport | Same |
| 9 | Lettering | Not modelled | Carved field only; the words are a SurfaceGui (WaystoneSigns) |
| 10 | Edges | Bevelled blocks and voussoirs, modifiers applied | Same |
| 11 | Decimation | None (kit geometry) | None |
| 12, 13 | Rig, clips | Static | Static |
| 14 | Export | Reimported: the counts below, bounds equal to the parts list | Reimported: the counts below |
| 15 | Placement | BiomeDressing `GateArch`, (-2542, -4720), yaw 90, Sink 2.4 | `GateTerraceSign_*`, post at (-2626, -4706); arms aimed down their legs (339 and 85 degrees) |

**Triangles per uploaded mesh.** The arch and post upload as joined sub-meshes (`tools/assets/glb_merge.py`; they share one atlas, and Snowfields sits at its MeshParts budget). The join leaves every triangle and image unchanged.

- Arch Base (plinths 4,834, buttresses 2,144, imposts 6,960): 13,938
- Arch Walls (WallLeft 4,453, WallRight 4,624, coping 2,416, ring 6,236): 17,729
- Arch Crown (pinnacles 12,112, snow 4,779): 16,891
- Arch Bronze (bell 2,688, emblem 5,920): 8,608
- Post Body (stone 4,488, bronze straps 3,680): 8,168
- ArmHigh Stone 776, ArmLow Stone 752

Every mesh is under 18,000 triangles.

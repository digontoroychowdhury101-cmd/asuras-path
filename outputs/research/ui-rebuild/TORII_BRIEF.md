# Production brief: title torii and foreground ground

The creator asked on 3 December 2026 for "maximal aesthetic realism" on the title screen. This pass replaces the block-built torii and works on the flat foreground and the hard horizon seam.

## Torii (`tools/blender/ui/title_torii.py`)

| Item | Decision |
|------|----------|
| Type | Hero prop, static. A stone myojin torii: weathered granite, moss on the upward faces and the feet, lichen, and rain streaks under the beam ends. |
| Camera | Fixed title camera 282 studs away, 4.5 studs above the torii's base, gate on the right third. It stands about 170 px tall at 1080p, so the silhouette and value carry it, not micro-detail. |
| Silhouette | Curved kasagi and shimaki (sori), with end faces cut so the tips lift. Round pillars taper and lean 2 degrees inward. The daiwa collars, nuki, kusabi wedges and gakuzuka strut are kept. Stone footings are rounded. |
| Size | The old Part torii's size in studs is kept: 40-stud pillars, half span 13.5, kasagi about 52 long. The camera framing is unchanged. 1 Blender unit is 1 stud. |
| Budget | One mesh under 18k tris, never decimated. One 2048 set: colour, normal and roughness, metalness none. |
| Material | A procedural granite shader, original, so it needs no licence. It is baked to the low mesh in Cycles. The OpenGL tangent normal matches Roblox. |
| Collections | COL_TitleTorii / COL_Geo / COL_Camera / COL_Reference. The mesh is SM_TitleTorii, the material MAT_TitleToriiGranite, the textures T_TitleTorii_{Color,Normal,Roughness}. |
| Pivot | Ground centre between the footings. |
| Route | Export a GLB, upload it through Open Cloud as a Model, read the mesh and texture ids with InsertService:LoadAsset, then write a MeshPart template mapped into ReplicatedFirst.AsurasTitle. TitleScene clones it, and falls back to the Part torii if it is missing. |

## Ground (next)

- The 2048-stud Part ends about 1.9k studs out, just under the horizon. There the dark field meets the hazed foothills of the sky in a straight line.
- Planned fix: a low rolling foreground mesh, plus far undulating rises whose crests cut the horizon line. Their colour fades by distance into the sky's horizon haze, as the ranges render does.

## Validation

- A JSON scene-state report is written before the bake: objects, tris, bounds, materials and images.
- Preview renders are taken from the title camera and from a close three-quarter view.
- A Play capture in Studio compares the new torii with the old one.

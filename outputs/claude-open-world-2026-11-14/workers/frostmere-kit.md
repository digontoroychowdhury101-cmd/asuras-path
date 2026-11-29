# Frostmere Frozen Waterfall Shrine

Bounding boxes are width x depth x height in studs. GLB sizes are decimal MB. Render links are relative to this note.

- Frost_BellTower_Iced | Plinth 484, Shaft 10,208, Belfry 5,740, HippedRoof 1,784, Bell 4,692, Glaze 8,032, IceFringes 10,590, Rime 7,760 tris | 31.22 x 31.0 x 84.63 | 6.21 MB | [Eye-height render](../captures/kit/frostmere/eye_Frost_BellTower_Iced.png)
- Frost_IceCurtain_A | DeepFlow 5,680, Veils 6,064, Icicles 5,112, SnowLip 2,004 tris | 53.06 x 17.16 x 91.38 | 8.16 MB | [Eye-height render](../captures/kit/frostmere/eye_Frost_IceCurtain_A.png)
- Frost_IceCurtain_B | DeepFlow 5,680, Veils 3,032, Icicles 3,206, SnowLip 1,336 tris | 33.61 x 10.73 x 74.49 | 7.80 MB | [Eye-height render](../captures/kit/frostmere/eye_Frost_IceCurtain_B.png)
- Frost_IceCurtain_C | DeepFlow 5,680, Veils 9,096, Icicles 5,558, SnowLip 2,672 tris | 47.31 x 15.58 x 96.82 | 8.39 MB | [Eye-height render](../captures/kit/frostmere/eye_Frost_IceCurtain_C.png)
- Frost_Waterfall_Shrine | Platform 1,188, LacqueredFrame 3,272, RoofPans 4,088, TileRolls 15,800, Gilding 10,598, Banners 1,344, LanternPaper 3,024, Snow 6,400 tris | 42.32 x 26.08 x 28.18 | 6.29 MB | [Eye-height render](../captures/kit/frostmere/eye_Frost_Waterfall_Shrine.png)
- Frost_StoneLantern | CarvedStone 1,388, Snow 2,240 tris | 2.98 x 2.95 x 6.61 | 7.31 MB | [Eye-height render](../captures/kit/frostmere/eye_Frost_StoneLantern.png)
- Frost_Shrine_Stair | Treads 968, SideCheeks 880, SnowBanks 3,200 tris | 19.81 x 12.88 x 5.11 | 7.50 MB | [Eye-height render](../captures/kit/frostmere/eye_Frost_Shrine_Stair.png)

<!-- Render review log -->

## Render review

- Round 1, exit 0. Reviewed all nine PNGs. Blue cores were hidden by broad chalky veils, face UV seams broke the flow, and roof snow looked dotted. The figure, bell, warm lanterns and stair already read at their intended scale.
- Round 2, exit 0. Unrolled the ice across its corrugations, narrowed the veils and anchored the icicles to the sheet profiles. The three silhouettes separated and the cracks became continuous. Snow at the crests still read as rounded clumps.
- Round 3, exit 0. Wrapped snow around the lips, added staggered roof tile laps and sparse baked glints, and reframed the full landmark to hold both cliff shoulders. The lower view kept the red lacquer, gilding, banner hems, lanterns and shadowed risers clear. The exporter flagged tangents on several n-gon caps.
- Round 4, exit 0. Triangulated the n-gon caps and checked that the tangent warnings cleared. Shared the ice and rime normal in the embedded materials and reduced roughness variation where the surface finish is uniform. The caps and snow introduced a floating-point warning at a feathered edge.
- Round 5, exit 0. Clamped the snow feather curves at their endpoints and recessed cliff snow into the staging rock. Reviewed all nine PNGs again. No tangent or feather-curve warning remained. The ice retained pale edge highlights without visible speckle at the review scale, and the long shadows showed the tread breaks and lantern openings.

[Assembled landmark with scale figure](../captures/kit/frostmere/assembled_Frozen_Waterfall_Shrine.png) · [Low eye-height approach](../captures/kit/frostmere/low_Frozen_Waterfall_Shrine.png)

## Verification and limits

Blender 5.3 produced 7 GLBs and 33 sub-meshes. The largest sub-mesh was 15,800 triangles and the largest GLB was 8.39 MB. All seven base pivots and all four mandated height ranges passed. The upload index retains the 32 Frostmere Heads entries. The seven waterfall entries point to `assets/source/overworld/frostmere/UPLOADED_IDS.json`.

The bell tower and shrine use quality-96 JPEG embedding to meet the size limit. All ten materials have loose lossless 2048 px PNGs for their baked channels. The final runs still logged the glTF roughness/metallic sampler notice and Blender cache or shutdown cleanup warnings. The packaged assets and captures were present and the heavy-job lock was released.

The ice has a sculpted look at grazing angles. Fine fractures and bubbles fade in the wide view, and the stone and roof snow are more stylized than the concept sheet. The cliff and ground are render staging. Studio importer behavior, collision, multiplayer and device performance remain unverified. The repo regression script passed Stage 1 and stopped at Stage 2 because Git Bash could not find `python3`.

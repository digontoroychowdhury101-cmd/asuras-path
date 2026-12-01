# Qasr Melh courts

Four separate yards along the kiln road give the town four rooflines. A pointed iwan shelters loading and the badgir serves as a marker for arriving caravans. Dyed canvas and a high-drum dome mark the existing market. An eight-step descent and squat well-house signal the cistern. The residential roof stair and an open watch balcony mark the western crossing. All four yards use the existing terrace at Y **153.50145**.

## Footprint and occupancy

Coordinates are Roblox X, Z in studs. **d** is arc distance along the actual 1,300-stud `B3_KilnWorks>B4_SaltPan` polyline. Kiln Works is at (-8500, 120, -3300) and Salt Pan at (-9500, 60, -3000). **Off** is positive to the right while walking toward the salt pan, the side the existing IDs call N. A mesh's front is local +Z in Roblox. The authoring yaw is `deg(atan2(tx, tz)) + YawAdd`.

The nominal road-aligned rectangle follows the bends from d 270 to 690 and Off -58 to +58, for a **420 × 116** stud strip. Actual fill is the union of fifteen discs at d 270, 300, …, 690. They share the mean of the sampled road grades. Between consecutive discs on a straight segment, the full-height width is about 112 studs (±56). Each disc eases out over a further 60 studs to radius 118. Both end discs extend the usable terrace beyond the first and last stations.

| Road station | Center X, Z | Off -58 | Off +58 | Off -118 | Off +118 |
|---|---|---|---|---|---|
| 270 | -8748.17, -3337.02 | -8708.83, -3294.40 | -8787.51, -3379.64 | -8668.13, -3250.32 | -8828.21, -3423.73 |
| 690 | -9004.85, -3030.58 | -9007.18, -2972.63 | -9002.53, -3088.54 | -9009.58, -2912.68 | -9000.12, -3148.49 |

The road first shapes height with `Half=8, Blend=26, MaxBlend=140, MaxGrade=0.46`; the town pads then flatten it. Town uses `R=58, Step=30, Blend=60`. The Ash Colosseum's `Pad.GateBlend=56` and `Pad.ArenaBlend=56` are separate.

The temporary sampler ran with the in-repo Luau CLI and required both shared modules directly. Python 3 was unavailable in the task shell for `lune_compat.py`. The sampler used `BiomeDressing.pathOf`, reproduced `pointAt` and the series expansion, and checked the resulting IDs against `BiomeDressing.build("AridBasin").Heroes`. It found **78 active placements out of 85 candidates**. Raw data and clearance checks are under `work/vesperhold-claude/qasr-courts/`. The three final sites in `caravan-check.tsv` supersede the caravan candidates in `footprint-check.tsv`.

- **Camp, d 284–318.** Existing tents, palms, and goods sit at Off about ±18–64. The separate `Altar_BasinCistern>B5_Canyon` road runs through the outer negative flank near X -8724, Z -3293. It ruled out the first caravan site.
- **Gate lines, d 335 and 690.** Existing openings are on the carriageway. Wall flanks extend to nominal Off ±83.5. Approach around the gates through their existing openings.
- **House and stall rows, d 352–470 and 572–668.** Houses sit near Off ±28–30, stalls near ±16, and back houses near ±52–54. Source limits are d 470 for east fronts, 662 for west fronts, and 668 for the back rows. The overhead lanterns in d 351–645 are non-colliding.
- **Well plaza, d 490–550.** Legacy arcades A/B face the road from the negative flank. Arcade C, the well, and both palm crowns constrain the positive flank.

### Existing Bazaar placements

Prefix both names with `Bazaar_`. The table includes culled rows so a later terrain change can be checked for reactivation.

| ID | Piece | d | Off | X | Z | Yaw° | Build |
|---|---|---:|---:|---:|---:|---:|---|
| GateEast | Gate | 335 | 0 | -8788.13 | -3286.07 | -32.97 | Active |
| GateWest | Gate | 690 | 0 | -9004.85 | -3030.58 | -92.30 | Active |
| FrontA_N_001 | House_A | 358 | 30 | -8825.89 | -3280.74 | 60.97 | Active |
| FrontA_N_002 | House_A | 442 | 30 | -8864.57 | -3204.32 | 64.15 | Active |
| FrontB_N_001 | House_B | 386 | 29 | -8838.74 | -3254.52 | 63.27 | Active |
| FrontB_N_002 | House_B | 470 | 29 | -8875.95 | -3178.97 | 63.71 | Active |
| FrontT_N_001 | Tower_House | 414 | 28 | -8850.56 | -3228.65 | 64.15 | Active |
| FrontB_S_001 | House_B | 358 | -29 | -8774.30 | -3252.11 | -119.03 | Active |
| FrontB_S_002 | House_B | 442 | -29 | -8811.47 | -3178.59 | -115.85 | Active |
| FrontT_S_001 | Tower_House | 386 | -28 | -8787.83 | -3228.88 | -116.73 | Active |
| FrontT_S_002 | Tower_House | 470 | -28 | -8824.85 | -3153.73 | -116.29 | Active |
| FrontA_S_001 | House_A | 414 | -30 | -8798.36 | -3203.36 | -115.85 | Active |
| WestA_N_001 | House_A | 572 | 30 | -8926.93 | -3097.10 | 53.31 | Active |
| WestA_N_002 | House_A | 656 | 30 | -8976.38 | -3062.60 | 10.05 | Active |
| WestT_N_001 | Tower_House | 600 | 28 | -8942.28 | -3078.47 | 45.79 | Active |
| WestB_N_001 | House_B | 628 | 29 | -8956.53 | -3069.45 | 23.35 | Active |
| WestB_S_001 | House_B | 572 | -29 | -8879.62 | -3061.84 | -126.69 | Active |
| WestB_S_002 | House_B | 656 | -29 | -8966.08 | -3004.51 | -169.95 | Active |
| WestA_S_001 | House_A | 600 | -30 | -8900.71 | -3038.03 | -134.21 | Active |
| WestT_S_001 | Tower_House | 628 | -28 | -8933.94 | -3017.12 | -156.65 | Active |
| Spice_N_001 | Stall_Spice | 372 | 16 | -8820.44 | -3261.70 | 60.97 | Active |
| Rugs_N_001 | Stall_Rugs | 414 | 16 | -8839.76 | -3223.41 | 64.15 | Active |
| Pots_N_001 | Stall_Pottery | 456 | 16 | -8858.10 | -3185.77 | 63.71 | Active |
| Pots_S_001 | Stall_Pottery | 393 | -16 | -8801.69 | -3228.03 | -116.73 | Active |
| Spice_S_001 | Stall_Spice | 435 | -16 | -8820.12 | -3190.56 | -115.85 | Active |
| Spice_WN_001 | Stall_Spice | 586 | 16 | -8923.92 | -3080.14 | 45.79 | Active |
| Pots_WN_001 | Stall_Pottery | 628 | 16 | -8951.37 | -3057.52 | 23.35 | Active |
| Rugs_WS_001 | Stall_Rugs | 586 | -16 | -8900.98 | -3057.82 | -134.21 | Active |
| Spice_WS_001 | Stall_Spice | 628 | -16 | -8938.69 | -3028.14 | -156.65 | Active |
| Lanterns_001 | Lantern_Line | 351 | 0 | -8796.26 | -3272.30 | -29.03 | Active |
| Lanterns_002 | Lantern_Line | 393 | 0 | -8815.98 | -3235.23 | -26.73 | Active |
| Lanterns_003 | Lantern_Line | 435 | 0 | -8834.51 | -3197.54 | -25.85 | Active |
| Lanterns_004 | Lantern_Line | 477 | 0 | -8853.05 | -3159.85 | -26.29 | Active |
| Lanterns_005 | Lantern_Line | 519 | 0 | -8873.12 | -3122.97 | -31.46 | Active |
| Lanterns_006 | Lantern_Line | 561 | 0 | -8896.30 | -3087.99 | -36.69 | Active |
| Lanterns_007 | Lantern_Line | 603 | 0 | -8924.53 | -3057.06 | -54.30 | Active |
| Lanterns_008 | Lantern_Line | 645 | 0 | -8960.64 | -3036.09 | -66.65 | Active |
| BackT_N_001 | Tower_House | 352 | 52 | -8842.21 | -3296.66 | 60.97 | Active |
| BackT_N_002 | Tower_House | 416 | 52 | -8873.03 | -3237.31 | 64.15 | Active |
| BackT_N_003 | Tower_House | 480 | 52 | -8900.29 | -3181.67 | 61.90 | Active |
| BackT_N_004 | Tower_House | 544 | 52 | -8930.52 | -3128.78 | 58.54 | Active |
| BackT_N_005 | Tower_House | 608 | 52 | -8958.93 | -3096.37 | 35.70 | Active |
| BackB_N_001 | House_B | 384 | 54 | -8860.16 | -3267.56 | 63.27 | Active |
| BackB_N_002 | House_B | 448 | 54 | -8888.63 | -3209.77 | 63.71 | Active |
| BackB_N_003 | House_B | 512 | 54 | -8917.12 | -3154.38 | 61.90 | Active |
| BackB_N_004 | House_B | 576 | 54 | -8944.18 | -3113.80 | 45.79 | Active |
| BackB_N_005 | House_B | 640 | 54 | -8977.45 | -3087.65 | 23.35 | Active |
| BackB_S_001 | House_B | 352 | -54 | -8749.53 | -3245.22 | -119.03 | Culled |
| BackB_S_002 | House_B | 416 | -54 | -8777.63 | -3191.09 | -115.85 | Active |
| BackB_S_003 | House_B | 480 | -54 | -8806.78 | -3131.75 | -118.10 | Active |
| BackB_S_004 | House_B | 544 | -54 | -8840.10 | -3073.46 | -121.46 | Active |
| BackB_S_005 | House_B | 608 | -54 | -8897.08 | -3010.29 | -144.30 | Active |
| BackT_S_001 | Tower_House | 384 | -52 | -8765.49 | -3219.87 | -116.73 | Culled |
| BackT_S_002 | Tower_House | 448 | -52 | -8793.59 | -3162.82 | -116.29 | Active |
| BackT_S_003 | Tower_House | 512 | -52 | -8823.61 | -3104.46 | -118.10 | Active |
| BackT_S_004 | Tower_House | 576 | -52 | -8868.20 | -3039.89 | -134.21 | Active |
| BackT_S_005 | Tower_House | 640 | -52 | -8935.44 | -2990.33 | -156.65 | Active |
| ArcadeA | Arcade | 496 | -30 | -8835.49 | -3128.94 | -118.10 | Active |
| ArcadeB | Arcade | 521 | -30 | -8848.57 | -3105.60 | -121.46 | Active |
| ArcadeC | Arcade | 549 | 31 | -8913.99 | -3116.14 | 53.31 | Active |
| Well | Well | 514 | 24 | -8890.98 | -3139.76 | 58.54 | Active |
| PlazaPalm_1 | Palm_A | 490 | 34 | -8889.12 | -3164.37 | -28.10 | Active |
| PlazaPalm_2 | Palm_B | 531 | 40 | -8913.50 | -3133.60 | -31.46 | Active |
| PlazaGoods | Goods_Pile | 509 | -16 | -8853.96 | -3124.06 | -118.10 | Active |
| Camp_Tent1 | Tent | 292 | 36 | -8791.21 | -3343.66 | 51.07 | Active |
| Camp_Tent2 | Tent | 300 | -36 | -8740.22 | -3292.19 | -128.93 | Culled |
| Camp_Tent3 | Tent | 314 | 38 | -8808.58 | -3324.37 | 37.03 | Active |
| Camp_Goods1 | Goods_Pile | 304 | 18 | -8784.75 | -3323.01 | 51.07 | Active |
| Camp_Goods2 | Goods_Pile | 318 | -19 | -8762.94 | -3289.99 | -132.97 | Active |
| Camp_Palm1 | Palm_A | 284 | 60 | -8804.85 | -3364.96 | -38.93 | Active |
| Camp_Palm2 | Palm_B | 310 | 64 | -8824.30 | -3347.25 | -38.93 | Active |
| Camp_Palm3 | Palm_A | 290 | -62 | -8713.71 | -3283.64 | -38.93 | Culled |
| Camp_Palm4 | Palm_B | 318 | -60 | -8728.54 | -3267.67 | -32.97 | Culled |
| GateWall_1S1 | Town_Wall | 335 | -35.5 | -8758.35 | -3266.75 | -32.97 | Active |
| GateWall_1S2 | Town_Wall | 335 | -59.5 | -8738.21 | -3253.69 | -32.97 | Culled |
| GateWall_1S3 | Town_Wall | 335 | -83.5 | -8718.08 | -3240.62 | -32.97 | Culled |
| GateWall_1N1 | Town_Wall | 335 | 35.5 | -8817.91 | -3305.39 | -32.97 | Active |
| GateWall_1N2 | Town_Wall | 335 | 59.5 | -8838.05 | -3318.45 | -32.97 | Active |
| GateWall_1N3 | Town_Wall | 335 | 83.5 | -8858.18 | -3331.52 | -32.97 | Active |
| GateWall_2S1 | Town_Wall | 690 | -35.5 | -9006.28 | -2995.11 | -92.30 | Active |
| GateWall_2S2 | Town_Wall | 690 | -59.5 | -9007.24 | -2971.13 | -92.30 | Active |
| GateWall_2S3 | Town_Wall | 690 | -83.5 | -9008.20 | -2947.15 | -92.30 | Active |
| GateWall_2N1 | Town_Wall | 690 | 35.5 | -9003.43 | -3066.06 | -92.30 | Active |
| GateWall_2N2 | Town_Wall | 690 | 59.5 | -9002.47 | -3090.04 | -92.30 | Active |
| GateWall_2N3 | Town_Wall | 690 | 83.5 | -9001.50 | -3114.02 | -92.30 | Active |

## Four court layout

Yard envelopes are given in road coordinates. Clip paving to the 58-stud pad discs, the road reserve, and the existing solid footprints. The market and caravan yards use their 60–75 stud length for scale. The occupied western cap allows more compact yards.

The road-aligned yard axes at the listed centers are yaw -47.29° for Caravan, -31.46° for Market, and -102.39° for Cistern and Residential. Entry facings follow the architecture below.

| Court | Center X, Z | Yard envelope | Gate and facing | Architecture |
|---|---|---|---|---|
| Caravan | -8756.93, -3365.68 | d 226–291, Off +10 to +45 | Iwan at (-8738.63, -3378.05), yaw 121.79° toward the kiln. Center passage about 10.4 studs wide. | Pointed caravan gate, two-storey arcade along the outer flank, 34-stud split-duct badgir at the camp end. |
| Market | -8851.27, -3110.77 | d 483–556, Off -42 to -9. Gallery across the road at d 540. | Walk off at d 508, Off -9, (-8859.66, -3128.24). Dome porch faces yaw -126.69°. Opposite gallery faces yaw 58.54°. | High-drum dome house, paired madder and indigo awnings, and gallery on the edge of the existing well plaza. Retain all three old arcades. |
| Cistern | -9034.62, -3010.94 | d 698–741, Off -9 to -43 | Stair-side mouth near d 715, Off -9, (-9031.40, -3025.59), yaw 167.61° toward the road. Stair width about 12.6 studs. | Recessed lined pool, eight treads, low tiled rims, and a lower domed well-house with a draw beam and rope. |
| Residential | -9026.61, -3061.40 | d 697–744, Off +9 to +49 | Entry after the watch tower near d 718, Off +8, (-9030.69, -3042.84). Watch and flat house face the road at yaw -12.39°. The dome porch faces the yard at yaw 70.09°. | Flat house with two parapet heights, exposed roof stair and roof storage, dome house, and 41-stud circular watch tower with an open upper lantern and balcony. |

**Walking route.** Turn off the kiln road near d 231, Off +25, (-8729.92, -3381.09). Go through the caravan iwan and follow the roughly 10-stud verge at Off +9 to +19 by d 275. Rejoin before the occupied tents and enter town through the east gate. The old arcades leave about 13 studs on the market's negative verge where open. Follow the main road past the pinches at the stall supports and goods pile. Reserve a roughly 10-stud-long crosswalk centered at d 540 between the old south arcades and the dome porch. At that station it runs from (-8876.40, -3100.36) to (-8891.75, -3109.75) and meets the open north gallery bays, each about 5.6 studs wide.

Continue through the west gate to the western pair. A roughly 6-stud access lane centered at d 718 goes between the watch tower and dome on the positive flank. Cross at d 718 toward (-9034.33, -3026.23) and turn to the cistern mouth at d 715. Keep the full 16-stud carriageway clear at both crossings. Narrow seams between roofs or foundations serve as setbacks.

**Clearance.** The tightest legacy separation is the residential watch against the west gate (1.13 studs on a separating axis). The new market gallery keeps 1.78 studs to Arcade C, the dome keeps 4.39 studs to the nearest west house, and the awnings keep 3.57 studs to Arcade A. All ten new rectangles lie within 57 studs of a town pad center, and the eight-point `Flat` checks are level to rounding precision. The 17 × 17 footprint probe measured at least 8.89 studs to the nearest centerline of any road, including the canyon branch. `AvoidRoad` filters centers only. Recheck the rectangles if asset sizes change.

### Proposed dressing rows

Register the assets and verify the collision assemblies before integrating. The cistern row uses the authored grade pivot at Blender Z=0. A bounding-box-foot import needs `Sink=3.85` so the grade meets the rim. Confine the eventual terrain carve to the pool and stair run. Keep the road voxels intact and let the apron cover the lip of the 4-stud voxel cut. The water surface is part of the visual mesh. Give the floor, steps, and well surround separate collision and use a runtime water volume so the visual surface stays passable. Check the iwan mouth and gallery traversal in the same Studio pass.

```luau
at("QasrCaravanIwan", "Qasr_Caravan_Gate", -8738.62675, -3378.05270, 121.78778, { Flat = 14, AvoidRoad = 25 }),
at("QasrCaravanGallery", "Qasr_Arcade_Gallery", -8767.22044, -3373.87343, 42.71064, { Flat = 17, AvoidRoad = 36 }),
at("QasrCaravanBadgir", "Qasr_Wind_Tower", -8769.59390, -3349.90748, 42.71064, { Flat = 6, AvoidRoad = 22 }),
at("QasrMarketCanvas", "Qasr_Awning_Set", -8847.71822, -3140.00047, -118.09564, { Flat = 9, AvoidRoad = 13 }),
at("QasrMarketDome", "Qasr_Court_Dome_House", -8864.88395, -3083.28981, -126.69353, { Flat = 15, AvoidRoad = 26 }),
at("QasrMarketGallery", "Qasr_Arcade_Gallery", -8896.87170, -3112.88005, 58.54331, { Flat = 17, AvoidRoad = 14 }),
at("QasrCistern", "Qasr_Cistern_Court", -9034.62145, -3010.93917, -192.38711, { Flat = 22, AvoidRoad = 22, Sink = 0 }),
at("QasrResidentialWatch", "Qasr_Watch_Tower", -9019.41830, -3047.52966, -12.38711, { Flat = 8, AvoidRoad = 13 }),
at("QasrResidentialTerrace", "Qasr_Court_Flat_House", -9017.74777, -3073.78246, -12.38711, { Flat = 13, AvoidRoad = 36 }),
at("QasrResidentialDome", "Qasr_Court_Dome_House", -9038.11292, -3057.23048, 70.09202, { Flat = 15, AvoidRoad = 18 }),
```

## Terrain material transitions

`Overworld.surfaceAt` calls `sampleAt` and then `materialAt` with a 4-stud forward-difference slope, as the terrain worker does. The survey sampled ten cross-sections, both shoulders, both pad rings, 140 studs from the road, and 258 studs from the road (140 beyond the nominal skirt). A second sweep used one-stud intervals on selected transects.

| d | Off | X, Z | Y | Material | Slope | Road weight |
|---:|---:|---|---:|---|---:|---:|
| 300 | 8 | -8774.45, -3319.84 | 153.50 | Limestone | 0.000 | 1.00 |
| 300 | 18 | -8782.23, -3326.12 | 153.50 | Limestone | 0.000 | 0.67 |
| 300 | 21 | -8784.57, -3328.01 | 153.50 | Sand | 0.000 | 0.50 |
| 510 | 22 | -8887.95, -3141.08 | 153.50 | Salt | 0.000 | 0.44 |
| 510 | 26 | -8891.48, -3142.96 | 153.50 | Salt | 0.000 | 0.23 |
| 510 | 54 | -8916.18, -3156.15 | 153.50 | Sand | 0.000 | 0.00 |
| 300 | 58 | -8813.35, -3351.26 | 153.50 | Sand | 0.000 | 0.00 |
| 300 | 74 | -8825.80, -3361.31 | 155.82 | Sand | 0.270 | 0.00 |
| 300 | 90 | -8838.25, -3371.36 | 163.55 | Sandstone | 0.610 | 0.00 |
| 300 | 118 | -8860.03, -3388.96 | 180.07 | Sand | 0.280 | 0.00 |
| 300 | 140 | -8877.14, -3402.78 | 179.61 | Sand | 0.136 | 0.00 |
| 300 | 258 | -8968.94, -3476.92 | 181.00 | Sand | 0.124 | 0.00 |
| 660 | -58 | -8964.96, -2975.25 | 153.50 | Salt | 0.006 | 0.00 |
| 660 | -118 | -8954.48, -2916.17 | 154.99 | Sand | 0.184 | 0.00 |
| 660 | -140 | -8950.64, -2894.51 | 153.90 | Salt | 0.048 | 0.00 |
| 660 | -258 | -8930.05, -2778.32 | 157.32 | Salt | 0.015 | 0.00 |

AridBasin checks the road override, the Salt pan, the Sandstone slope test, and then the Limestone/Sand score. The `channelW > 0.4` Sand override belongs to GoldenRavine. Salt is keyed to one pan centered at (-9500, -3000), with `R=650` and a radius factor of `1+0.25*n1+0.08*nf`. The `Paint` table remaps LeafyGrass, Slate and Basalt. The global `Blend=200` and `softWeights` are for regional transitions. Both roads matter locally: d 300, Off -58 has road weight 1 from the canyon branch.

| Edge | Observed | Proposed change |
|---|---|---|
| Salt patch radius and slope | At d 510, Off -45 → -44, Sand flips to Salt on level ground as the radius gap crosses +0.28 → -1.11. At Off +82 → +85 the point stays inside the radius but slope rises from 0.134 to 0.158 and Salt flips to Sand. | Keep `TerrainDef.SaltPan.R=650`. Add `EdgeBlend=36` as the full radial band and `SlopeFrom=0.11, SlopeTo=0.19`. Multiply the radial and slope weights and apply deterministic world-space dither at 4-stud voxel scale. Preserve solid salt on the flat pan interior. |
| Limestone/Sand score | d 300, Off -106, (-8685.77, -3248.21), scores 0.377 and is Limestone. Off -104, (-8687.32, -3249.47), scores 0.357 and is Sand at nearly the same slope. | Add `TerrainDef.AridPaint.LimestoneCenter=0.36` and `LimestoneBlend=0.14`. Smooth the choice over scores 0.29–0.43 with stable world-space dither. Preserve the existing steep Sandstone branch. |
| Road paint edge | d 300, Off +21 changes Limestone to Sand while Y stays 153.50. At d 510, Off +22 instead turns to Salt. The binary `roadW>0.5` switch drives both. | Add `TerrainDef.Road.TownPaintCore=8`, `TownPaintBlend=18`, and `TownPaintEndBlend=24`. On the kiln-road edge use actual edge distance, with full limestone at 8 studs and a smooth return to basin paint by 26. Fade the town rule over 24 studs outside d 226–744. Keep the geometric road blend and the canyon branch's existing paint rule. |
| Terrace shoulder | At d 300, Off +58 stays level, but by +90 the shoulder has risen 10.05 studs and reached 0.61 slope. By +118 the rise is 26.57. The west shoulder is gentler and still crosses the Salt slope threshold. | Set `TerrainDef.Pad.Town.Blend=100` instead of 60. Keep radius 58, 30-stud spacing and the pad level. This takes the feather to radius 158 and spreads the bank over an additional 40 studs. Keep the 56-stud arena and gate blends. Recheck the canyon crossing and all seven culled placements after the change. |

A terrain voxel carries one material, so these paint bands use deterministic material selection. Re-sample actual 4-stud voxel centers on the positive shoulders at d 300 and 510 and the negative shoulders at d 600 and 660 after integrating. All gameplay terrain and dressing changes above are proposals.

## Preview and export evidence

The kit uses pale limewash with salt bloom on the bases, cobalt and turquoise diamond tiles, clay, timber, rope and sun-faded cloth. It shares a 2048 albedo, normal and roughness atlas. Each piece exports as one named mesh primitive. The overhead is a preview of the proposed footprint coordinates with paving. The 300-stud frame is from d 35 on the kiln road, 300 road studs before the existing east gate at d 335, and looks toward the new caravan yard. The 5.5-stud staged eye-height view brings both towers, a dome, a flat roof and the iwan into one view. The cistern eye-height frame shows the separate grade break.

The GLB manifest records evaluated bounds and triangle counts. Blender 5.3 exited 0. The GLB readback found one primitive and three embedded 2048 maps per piece. The Luau terrain suite passed 125 checks and the dressing suite passed 19,822. Studio integration, multiplayer, and device profiling were outside this pass.

## Integration (win-132, 2 December 2026)

- **Rows.** Ten rows in `src/shared/BiomeDressing.luau` (AridBasin heroes, `QasrCaravanIwan` to `QasrResidentialDome`) stand at this plan's gate points and yaws. The cistern row takes its centre and yaw from `Overworld.TerrainDef.Pad.Cistern`, the pit under its pool (Depth 4.5, Blend 3).
- **Import axis.** The yaws in the court table aim local +Z. The Roblox import lands the authored front (Blender -Y, GLB +Z) on the model's local -Z, so `ImportYaw` (180, in `BiomeDressing` and `SliceDressing`) turns each piece half round at build, so the iwan, porches and cistern stair face the yaws listed. Without the turn the stair mouth faced away from the road.
- **Cistern.** After the turn the pool sits at the pit's local z -7.34 to +6.15 and the stair at +8.36, the frame `test_overworld_terrain` section 18 checks. The ground sample (`Foot`, local x 19) is taken in the row's frame, so it is unchanged.
- **Play check (2 December 2026, Development v185, the clean 41fc556 export).**
  - Noon, single client: all ten rows are built from their meshes. The iwan's arch faces out to the road, and a walk through its passage reached 8/8 waypoints. The cistern stair walks from the front rim down to the pool centre (8/8, feet 155.5 to 152.6).
  - **Defect: the cistern's far side.** From the centre to the back the walk reached 3/8 and stopped at the domed well pavilion, at (-9036, 158.4, -3004). The court is one MeshPart cloned from the upload, with CollisionFidelity Default. Rays down onto the pool find nothing at the centre but a surface at 155.51 four studs off it and at 156.84 eight studs west: a lid at rim height over part of the pool. Fix: give `Qasr_Cistern_Court__Body` a precise (PreciseConvexDecomposition) collision, as `VesperholdKit.collisionTemplate` does for walkable pieces.
  - Two players: the second client fetched the iwan, gallery, cistern and market canvas and saw the first player standing in the court. A raw server PivotTo of the first player held on the server and on the second client, but that player's own client stayed at the spawn shrine until the server put the character back. This is a test-script teleport; in-game travel was not tried.
  - Not seen: Qasr Melh at dusk.

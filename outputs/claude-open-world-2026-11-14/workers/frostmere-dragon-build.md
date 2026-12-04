# Frostmere Ice Dragon: build notes (5 Dec 2026)

LANDMARK-BUILD-SPEC section 4, the Ice Dragon. Built by Opus with blender-director and blender-modeler, under `work/vesperhold-claude/heavy.lock`.

## Builder

`tools/blender/landmarks/frostmere_dragon.py` (headless):

```
"C:/Program Files/Blender Foundation/Blender 5.3/blender" -b --python tools/blender/landmarks/frostmere_dragon.py
```

- It writes GLBs, maps, `parts/dragon.json` and `amberfall_dragon_kit.blend` to `assets/source/overworld/frostmere/` (git-ignored; private recovery copy).
- It also writes copies to `upload/frostmere`.
- Captures go to `outputs/claude-open-world-2026-11-14/captures/kit/frostmere/`.
- `FROST_ONLY=Frost_Dragon_Skull` builds one piece. The lake shots render only on a full build.

| Piece | Studs (X, Y, Z) | Sub-meshes (tris) |
|---|---|---|
| Frost_Dragon_Skull | 46.8 x 42.6 x 125.1 | Cranium 14,948 · Jaw 7,576 · HornsTeeth 7,084 · IceHeaveIcicles 3,950 |
| Frost_Dragon_RibArch_Tall | 61.5 x 55.4 x 44.1 | Bone 8,304 · Ice 5,986 · Snow 124 |
| Frost_Dragon_RibArch_Broken | 58.7 x 41.8 x 29.5 | Bone 4,208 · Ice 2,424 · Snow 108 |
| Frost_Dragon_SpineTail | 20.8 x 27.7 x 133.9 | Vertebrae 9,408 · TailTip 2,732 · Ice 2,726 · Snow 440 |
| Frost_Dragon_IceHeave_A | 24.8 x 7.6 x 15.6 | SnowDrift 960 · IceSlabs 900 |
| Frost_Dragon_IceHeave_B | 16.8 x 5.9 x 12.8 | SnowDrift 1,600 · IceSlabs 704 |

## Maps and conventions

- Every sub-mesh is under 17,500 tris. No decimation.
- Maps are 2048: Drg_Bone, Drg_Ice, Drg_Skull and Drg_Jaw. Frost_Snow is reused.
- The front is the head end: Blender -Y, which is Roblox local +Z.
- Yaw in BiomeDressing is atan2(dx, dz).

## How the skull is made

1. A metaball body, with the eye sockets, skull openings, nostrils and palate cut by one exact boolean. Metaball negatives only dented the field, which left a smooth blob.
2. A voxel remesh at the game resolution, then Corrective Smooth.
3. Cycles bakes from the fine copy: normal, AO and object-space normal. Frost is laid on up-facing surfaces.
4. Pose: the jaw lies on the ice and the cranium opens 22 degrees about the hinge. The great horns sweep back.

## Placement

The slots are in `snowHeroes()` in `src/shared/BiomeDressing.luau`, on the FrozenLake: the skull at (-4235, -5675), then two Tall arches, the Broken arch, two SpineTails and six ice heaves.

- The bones are hero-family and collide in the placeholder; the heaves do not.
- `tools/test_frostmere_dragon.luau` checks the lake radius, IceMarker and road clearance, the rib gaps and the yaw toward the approach.

## Owed

- Upload the six GLBs and their maps, register them in FrostmereKitRegistry, run Play with one client and with two, then Save to Roblox.
- Skull bake: a stepped, polygonal patch shows on the snout and brow in close shots (`dragon_skull_eye.png`). It looks like UV-island seams in the AO and frost bake. Fix it before upload: add bake margin and blur the frost mask across seams.
- FrozenLake flat pad (Y 540, R 300, Blend 80) and an Overworld landmark entry. These wait on the Wyrm session's Overworld.luau commit. Ice heights now run from 528 to 549 across the slots.
- The Broken arch's flank overlaps the end of the S4 road at the lake centre. Players can walk around it. Check this in Play.
- Ruined Observatory: the Sovereign Wu session builds a reusable observatory kit (Dome_Broken, ArmillarySphere and plinth, Column, ArchModule and ArchFragment, StairModule, Balustrade) for Wu's Starless Observatory. The Frostmere observatory should reuse it with a snow and ice pass.

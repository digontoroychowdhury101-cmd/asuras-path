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
| Frost_Dragon_Skull | 64.5 x 67.8 x 194.0 | Cranium 15,156 · HornsTeeth 13,052 · Jaw 11,500 · IceHeaveIcicles 3,700 |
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

### Polish pass (creator, 5 Dec: "teeth are hanging mid air, it does not look imposing or colossal")

- Teeth: each row has bone sockets, and every tooth is seated by a BVH raycast onto the remeshed bone (`seat()`). The root sinks below the surface and the tooth curves along a Bezier. The radii scale with the skull. There are 13 upper and 11 lower teeth per side, plus long fangs.
- Scale and menace: the skull is 2.3 times its first size (S) and grows from 125 to 194 studs long. It has a heavy brow ridge, sagittal and nasal crests, nostril rims, thicker great horns and deeper sockets.
- Weathering: darker bone with AO-driven grime in the recesses, rain streaks under overhangs, and hairline cracks.
- Bake seams: the noise fields are baked in object space (`bake_noise()`), which removed the stepped UV-seam patches on the snout and brow.
- Ice: icicles grow from between the upper teeth and from the palate and brow. The collars sit lower so the jaw stays visible.
- Before and after: `eye_Frost_Dragon_Skull.png` and `dragon_skull_eye.png` at 9066396 (before) against this commit.

## Placement

The slots are in `snowHeroes()` in `src/shared/BiomeDressing.luau`, on the FrozenLake: the skull at (-4213, -5658) (moved for the longer skull), then two Tall arches, the Broken arch, two SpineTails and six ice heaves.

- The bones are hero-family and collide in the placeholder; the heaves do not.
- `tools/test_frostmere_dragon.luau` checks the lake radius, IceMarker and road clearance, the rib gaps and the yaw toward the approach.

## Owed

- Upload the six GLBs and their maps, register them in FrostmereKitRegistry, run Play with one client and with two, then Save to Roblox.
- The FrozenLake pad is done: a pad entry in `Overworld.luau` `data()` (Y 540, R 300, Blend 140). A blend of 80 left a 0.50 shore slope. Every slot stands at 540 within 1 stud, which test (g) checks.
- Re-baselined test_vesperhold_massing for the pad: -16,246.1 on the sum. The ground moves only within x -4825..-3975, z -6225..-5375.
- Scatter now keeps clear of every easter egg and notice site (`circles()` in BiomeDressing). Before this, the pad shifted the grass budget trim, and a tuft landed on SeventhHook.
- The Broken arch's flank overlaps the end of the S4 road at the lake centre. Players can walk around it. Check this in Play.
- Ruined Observatory: the Sovereign Wu session builds a reusable observatory kit (Dome_Broken, ArmillarySphere and plinth, Column, ArchModule and ArchFragment, StairModule, Balustrade) for Wu's Starless Observatory. The Frostmere observatory should reuse it with a snow and ice pass.

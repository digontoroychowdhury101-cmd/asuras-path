# M5-06: a real monk and porter at the Warden's graves (Blender side)

The kneeling monk, the resting porter and the censer altar of the M5-01 quiet scene, built as textured meshes to replace
the block figures in `src/shared/ClearedGround.luau`. This pass did the Blender work only. Nothing was uploaded and
`src/` was not touched.

## Reuse check

Nothing in the project fitted as a mesh or a pose:

- The Corrupt Wandering Monk is a boss. It has a bare chest, a scorched kasaya, ember eyes and a face wrap. It is posed
  in the R15 rest pose with 1024 maps, and its clips (Idle, Guard, L1 to L4, Heavy, Death) include no kneel.
- The Vesperhold hooded and mourner statues are 20-stud standing stone figures.
- Lin, the Hermit and Gao are CostumeKit block costumes, and AshenPilgrim is player armour.
- No CC0 human base mesh appears in the asset candidate lists.

The code was reused instead:

- the opening cast's modelling helpers (`tools/blender/zhao_v2/lib.py`);
- its head sculptor (`tools/blender/opening_cast/heads.py`), giving each man his own profile, lids and stubble;
- its cloth, straw, rope and bead recipes (`opening_cast/cast_mats.py`, `zhao_v2/mats.py`);
- its master-to-game bake method;
- the Vesperhold map embedder (`vesp_embed.py`) and `glb_split.py`.

## Sources and licences

All geometry and materials are built procedurally by the project's own script. No third-party models, scans,
textures or Meshy output were used. Nothing new is owed to `assets/CREDITS.md` or `outputs/vesperhold/THIRD_PARTY.md`.

## Files

| What | Where |
|---|---|
| Build script | `tools/blender/expansion/m5_06_quiet_scene.py` (`-- clay` for form previews, `-- full` for bake, export and stills) |
| GLBs (no maps) | `work/expansion/m5_06/QuietScene_{Monk,Porter,Censer}.glb` |
| Maps | `work/expansion/m5_06/maps/Vesp_QuietScene_<Group>__<Atlas>_{Color,Roughness,Metal,Normal}.png` |
| Maps embedded, ready to upload | `work/expansion/m5_06/embedded/QuietScene_<Group>.glb` |
| Split for upload | `work/expansion/m5_06/upload/<Group>/` (`glb_split.py` output with `split.json`) |
| Data | `work/expansion/m5_06/manifest.json` (offsets, sizes, tris, maps), `quiet_scene.blend` (first pass, all groups), `quiet_scene_porter.blend` (porter fix pass) |
| Stills | `outputs/expansion/m5_06/*.png` (listed below) |

`work/` is never committed. Re-run the script to rebuild everything.

## Triangles (game meshes; never decimated)

The script refuses any game sub-mesh at or over 17,500 tris, under the 18–20k upload limit. Each game mesh is built at its own resolution from the same landmarks as its dense
master. The master's detail (weave, folds, wrinkles, chips) is baked into the normal map.

| Sub-mesh | Game tris | Master tris (baked) |
|---|---:|---:|
| QuietScene_Monk__Robe | 12,368 | 126,660 |
| QuietScene_Monk__Head | 7,590 | 46,044 |
| QuietScene_Monk__Gear | 2,004 | 5,060 |
| QuietScene_Porter__Body | 10,170 | 99,608 |
| QuietScene_Porter__Head | 14,142 | 69,120 |
| QuietScene_Porter__Gear | 9,228 | 73,820 |
| QuietScene_Censer__Stone | 2,816 | 32,384 |
| QuietScene_Censer__Censer | 1,880 | 5,280 |
| QuietScene_Censer__Offerings | 1,218 | 2,280 |

The scene totals 61,416 triangles across nine MeshParts.

## Textures

There are five 2048 x 2048 sets, each with Color, Roughness, Metal and Normal (OpenGL tangent space):

- `Vesp_QuietScene_Monk__Figure` covers the robe, kasaya, sash, head, hands and mala.
- `Vesp_QuietScene_Monk__Gear` covers the khakkhara staff and the lacquer bowl.
- `Vesp_QuietScene_Porter__Figure` covers the jacket, obi, trousers, leg wraps, waraji, arms, hands, feet, head and headband.
- `Vesp_QuietScene_Porter__Gear` covers the bundle, carrying frame, stick and straw hat.
- `Vesp_QuietScene_Censer__Censer` is shared by the altar stone, the bronze censer, the incense, the mandarins and the
  tea cup.

`vesp_embed` writes Color as JPEG q90, with metallic-roughness and normal as PNG. Each sub-mesh carries one material,
named after its atlas, so SurfaceAppearance maps one to one. The embedded GLBs are 11.8 MB (Monk), 15.1 MB (Porter, re-embedded after the fix pass)
and 6.8 MB (Censer). Each splits into a single part, under the 20 MB upload limit.

The first bake left ghost outlines on the robe's lap, the porter's chest and the altar stone. The cause was the
recipes' cavity AO: it saw the game shells that overlap the masters during the bake. The script now sets every AO node
to only-local, and the robe, jacket and stone get a deeper cage (0.15 extrusion, 0.35 ray). The censer's rubbed-edge
mask was also narrowed, because Cycles' pointiness had turned the whole belly gold.

## How the pieces map onto the scene's parts

Each GLB's origin is the ClearedGround group frame, so 0,0,0 is the group's floor point:
`CFrame.new(x, group.Floor, z) * CFrame.Angles(0, rad(yaw), 0)`, as `Kit.groupAt` gives it. The figures were modelled
on the block rows' layout and keep their positions, scale (1 stud = 1 unit) and facing (front = Roblox -Z). The base
sinks 0.3 studs below the floor, matching `Kit.Sink`.

| Group | New sub-meshes | Replaces these rows | Keep |
|---|---|---|---|
| Censer (At 0, -2.4; yaw 0) | Censer__Stone, Censer__Censer, Censer__Offerings | CenserStone, CenserBowl, CenserLip, IncenseA/B/C, OfferingA/B, OfferingCup | **Ember** stays a Part with its PointLight and Smoke. The middle stick's tip is modelled to end at the Ember's spot (0.02, 2.98, -0.1). |
| Monk (At 0, 0.6; yaw 0) | Monk__Robe, Monk__Head, Monk__Gear | MonkShins, MonkLap, MonkTorso, MonkSash, MonkHead, MonkArmL/R, MonkForearmL/R, MonkHands, MonkStaff, MonkBowl | none |
| Porter (At -6, 1.8; yaw -30) | Porter__Body, Porter__Head, Porter__Gear | PackBundle, PackRopeLow/High, PackRailL/R, PackCrossbar, PorterSeat, PorterLegL/R, PorterFootL/R, PorterTorso, PorterHead, PorterHeadband, PorterArmL/R, PorterForearmL/R, PorterHatBrim, PorterHatCrown, PorterStick | none |

Placement offsets come from `manifest.json`, in Roblox axes relative to the group frame:

- **Monk:** Robe (0, 1.108, 0.179), Head (0, 2.261, -0.354), Gear (0.067, 0.175, -0.29). Overall size 3.45 x 3.40 x 5.52.
- **Porter:** Body (0, 0.857, -0.453), Head (0, 1.387, -0.552), Gear (0.722, 1.832, 0.743). Overall size 3.89 x 4.40 x 5.43.
  The fix pass moved the Head sub-mesh's centre, because its feet and hands changed shape. The pose and footprint did not change.
- **Censer:** Stone (0.01, 0.409, 0.008), Censer (0, 2.019, 0), Offerings (0.025, 1.294, -0.32). Overall size 2.42 x 3.25 x 2.01.

These offsets are each MeshPart's bounding-box centre, which is where Roblox puts a MeshPart's CFrame. Set each part to
`frame * CFrame.new(offset)`.

`glb_split.py` records the same centres in `upload/<Group>/QuietScene_<Group>.split.json`, but measured from each
group's bottom-centre point. The registry readback stores those split centres. Add `group_origin_to_foot_roblox` from
`manifest.json` to get back to the group frame:

- Monk: (0.067, -0.3, -0.29)
- Porter: (0.722, -0.368, 0.341)
- Censer: (0.01, -0.3, 0.008)

Then set each part to `frame * CFrame.new(foot) * CFrame.new(split_centre)`. Both routes give the same placement:
the Monk's Head is at (-0.0675, 2.5615, -0.0631) from the foot, which is (0, 2.261, -0.354) from the frame.

There are two deliberate departures from the block layout:

- The monk's staff lies on the ground beside him. The block staff sat at y -0.2, half buried.
- The mandarins sit at x 0.84 to 0.86 so they clear the censer's legs.

## What the Studio step owes

1. **Upload.** In the creator's cloud window, run `python tools/assets/upload_batch.py <ledger.json> quiet=work/expansion/m5_06/upload`.
   Then read the asset ids back into a registry with `tools/assets/registry_readback.py` (`landmark` or `region`) and
   `kit_registry.py`. Check each MeshPart's SurfaceAppearance (Color, Normal, Roughness, Metalness) after import.
2. **Swap the figures, client-side only.** In `ClearedGround.client.luau`, build the nine MeshParts in place of the
   rows listed above. Keep `Anchored = true` and `CanCollide`, `CanQuery` and `CanTouch` all false, and give each the
   group frame times its offset. Keep the Ember as a Part with its one PointLight (255,150,80; range 10; brightness
   1.2; no shadows) and its Smoke. Keep the gate, the Raise/Drop distances, the region-ready check and the place
   unchanged.
3. **Update the counts.**
   - The probe's client snippet should now print `parts 10 lights 1 smoke 1 solid 0 query 0` (9 MeshParts plus the
     Ember), not `parts 43`. Update the comment in `tools/probes/m5_01_cleared.luau`.
   - `Kit.MaxParts` (60) still holds. `tools/test_cleared_ground.luau` needs its row checks adjusted for the mesh rows.
4. **Take matched stills and re-run the probe.**
   - Take stills from the probe's spot: 14 studs from the site on the side away from the Warden's spawn, at floor + 3,
     facing the site. Take one by day and one at dusk, before and after the swap.
   - Check V1: the three groups sit on the ground, nothing floats, and nothing is buried past the knees.
   - Check V2: over 10 seconds the ember's light is steady and nothing moves.
   - Check V3: from the Warden's spawn the scene still sits outside the graves and the fence.
   - Re-run the Play probe in a one-player Play.
5. **Save.** Save to Roblox at the Development place. Do not Publish.

## Stills from this pass (Blender, EEVEE)

The Blender camera stands in the probe's spot: 14 studs back on the site's +Z, at floor + 3, with a 70 degree FOV.
The before-stills rebuild the block rows from `ClearedGround.luau`. Five placeholder grave stones mark the grave field.

- Probe spot: `Scene_probe_{day,dusk}_{before,after}.png`
- Scene front 3/4: `Scene_front34_{day,dusk}_{before,after}.png`
- Per figure front 3/4: `{Monk,Porter,Censer}_front34_{day,dusk}_game.png`

The dusk stills use a low warm sun and a dim sky. The ember's point light matches `Kit.Light`. These stills stand in
for the in-game ones until Studio takes them.

## Known small faults (from the stills; fix if they show in game)

- A thin light seam runs along the top of the monk's left shoulder, at a UV island edge.
- A faint light bake seam crosses the back of the porter's left hand near the wrist, and a small light fleck shows on
  his left sleeve beside the obi. Both are UV island edges and are only visible in close-ups.
- The porter's eyebrows are still hard-edged painted strokes. Softening them was outside this pass.

## Porter fix pass (4 Dec)

Opus with blender-director, blender-modeler, character-artist, materials, texture-workflow and qa-review. The monk and
the censer altar were not rebuilt or re-baked. Only the Porter group was baked, exported, embedded and split again.
The scene stills were rendered from the shipped GLBs (the accepted Monk and Censer, plus the new Porter). The
per-figure Porter stills come from the bake run. One Porter-only run was needed: the three-group run ran out of memory
while four Studio sessions were open. Matched before/after stills from the same camera were compared, then the `_prev`
copy was deleted.

- **Wrists and hands.** The forearm, wrist and hand are now one continuous surface. The forearm has a muscle belly in
  its upper third and tapers to a flat wrist. The surface bends into the back of the hand, with a slight crease and a
  thenar pad. The game mesh now has four jointed fingers and a thumb. Each finger bends a little more at every joint,
  and the fingertips are rounded. Before, the game hand was a mitten. The hands now lie on top of the thighs, palm down
  and turned inwards. Before, they sank into the trousers.
- **Sleeves.** Each sleeve ends in a rolled cuff with two soft turns. The cuff turns in and hugs the forearm's
  elliptical section, so there is no gap and no step from any angle. The flat cap and separate ring are gone. The elbow
  is rounded, and the master has folds bunched in the crook of the arm.
- **Waraji.** The foot's sole is pressed flat onto the straw. The sole is a woven mat 0.058 studs (about 1.7 cm) thick,
  with a rounded-rectangle outline, rounded edges and a slight hollow under the foot. Its new `WARAJI` material has
  rope warps and packed rice-straw weft on the slab's UV. It is darker at the heel and grimed underneath. The foot ends
  at the ball, and five separate toes lie on the sole. The big toe is longest, and the tips are rounded. The cords
  follow the foot's surface: a thong between the big and second toes, a V over the instep to the front loops, cords
  crossing the instep from those loops, and heel-loop cords. All of them end in a turn and a half round the ankle, with
  a knot and two short ends. Previously the sole was a square-ended flat slab that floated up to about 2 cm clear of the
  foot, so it read as a thick board.
- **Stubble.** The beard weight is now 0.34 at most. It follows the jaw from the mouth corner up to the sideburn, fills
  the chin and upper lip, and spares the lips. It fades over 0.1 design units at the cheek and fades again down the
  neck and round the jaw. The porter's skin material reads weights under 0.5 as a grainy grey-brown shadow and
  weights of 0.5 and over as hair. The scalp and brows are unchanged. The monk's material and weights are unchanged.
- **Collar and obi.** The crossed collar was an X like a harness. It is now a proper left-over-right wrap. The under
  panel's edge ends where it tucks, and the over edge runs down under the obi. The obi is now a flat cloth sash with a
  soft square section, about 5 cm deep. It is tied with a knot at his right front, and two ends hang over the jacket's
  skirt. Before, it was a round tube with a disc button.
- **Not changed.** The knees and trouser legs, the head shape, the gear, the pose, the footprint and the Body and Gear
  offsets.
- **Script.** `M506_RENDERS` now overrides the stills folder, so preview and staging runs do not overwrite `outputs/`.

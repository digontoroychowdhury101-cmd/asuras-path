# Storm Crown gate (kit_03): Reference Analyses and rebuild plan

Written 8 Dec 2026, after the creator rejected the clay gate. This follows blender-director's reference-image-match workflow, using `~/.claude/skills/references/reference-analysis-template.md` and `visual-match-checklist.md`.
- Skills loaded for this task: blender-director, blender-modeler, sculpting, texture-workflow, environment-artist, fantasy-worlds and prop-artist.
- The model checklist in `docs/modeling/0XKENSE1_NOTES.md` was read; our rules win where they differ.
- This replaces the primitive carving code in `tools/blender/landmarks/storm_crown_gate.py` (`head_height`, `wing_spread`, `serpent_path`). The masonry and placement parts of that file stay.

**Plate:** `outputs/boss-integration-2026-12-03/wyrm-apex/inspiration/kit/kit_03_crown_gate.jpg`, 1536 × 1024.
- Crops are in `work/storm-crown/refanalysis/`.
- Hex values are 10th, 50th and 90th percentile samples of those crops.

**Scale from the plate:**
- The front of the left pier is 235 px wide, which is 22 studs in parts.json, so the plate runs about 10.7 px per stud on the front plane.
- The 1.8 m figure stands nearer the camera than the gate, so its scale is used only as a sanity check.

**What went wrong last time:** the carvings were built from code primitives (capsules, sweeps, stamped cones) and never scored against the plate. So these analyses come first. Every piece now gets a solved camera, a rectified plate crop, a silhouette IoU score and the visual-match checklist before anyone sees it.

---

## A. Whole gate

### 1. Subject
- **Type:** environment landmark, two kit meshes. `StormCrown_GatePier` is placed twice (the second turned 180°), plus `StormCrown_GateLintel`.
- **Style:** realistic AAA dark fantasy: weathered rock-faced granite ashlar, a dusting of snow, high-relief dragon carving.
- **Forward axis:** +Y (world +Z).
- **Scale:** about 77 × 20 × 57 studs; opening 29 × 42.6 to the soffit.

### 2. Silhouette and proportions
- **Primary masses:**
  - two square piers, each about 29% of the front width;
  - a full-width lintel about 15 studs deep, with a slight cap overhang;
  - flared pedestals with a sloped chamfer into a wider base;
  - a rough rock skirt.
- **Proportions:** the opening is about 38% of the front width. The lintel is about 26% of the total height. The pedestal reaches about 20% of the pier height.
- **Shape language:**
  - blocky and monumental;
  - every block edge chipped, nothing razor straight;
  - the courses are small: about 2.8 studs high on the plate, about 15 on the shaft. We have 8 courses of 3.55, which is too coarse.

### 3. Camera (match first)
- **Angle:** three-quarter view from the front right, yaw about 30° off the front normal. The side face of the right pier shows about 145 px for 20 studs of depth.
- **Elevation:** a little above mid-height, about 10–15° down; the top of the cap is visible.
- **Lens:** about 40–50 mm; the verticals converge slightly.
- **Fill:** the subject is about 90% of the frame width.
- **Setup:** `CAM_Gate_Plate` with `EMPTY_CamTarget_Gate`, solved from plate correspondences:
  - the 8 lintel and cap box corners;
  - the 4 pier pedestal corners;
  - the corners of the opening.
  - The solve is a DLT/PnP fit in NumPy (no OpenCV on this PC). The reprojection error is reported and must be ≤ 4 px.
- **Rectification:** the same solve gives a homography per plane (pier front, lintel front). These turn the plate's panel, wing and head crops into orthographic stencils.

### 4. Lighting
- **Key:** soft overcast from the upper left front, neutral grey, no hard cast shadows.
- **Fill:** high. Recesses sit at about #2d2d2d, not crushed.
- **Rim:** none; the light-grey backdrop (#78787b) separates the subject.
- **Planned lights:**
  - `LGT_Key_Sun`, angle 8–12°, low energy;
  - world #78787b at 1.0 for the plate match;
  - the in-game look is checked separately in Studio.

### 5. Palette
| Role | Hex | Notes |
|---|---|---|
| Stone face (mid) | #454547 | pier front, 50th percentile |
| Stone face (light) | #929193 | carved relief highs |
| Stone recess | #2d2d2d | soffit, joints |
| Relief mid | #605e60 | serpent panel |
| Snow | #d0d1d8 | ledges, crevices, top |
| Iron | #2e2e2f | hooks, plates |
| Backdrop | #78787b | plate background |

### 6. Materials
- Rock-faced granite with light flecks, roughness 0.75–0.9.
- The carved faces are slightly smoother than the split block faces (roughness about 0.65).
- Snow sits only on up-facing ledges and in the upper lips of carvings.
- The iron is dark, roughness 0.5, with no rust colour and no green.

### 7. Hero features (must include)
- [ ] Keystone dragon head (B)
- [ ] Spread feathered wings across the lintel front (C)
- [ ] An S-coiled serpent relief on each pier face, heads toward the passage (D)
- [ ] Iron banner hooks (E)
- [ ] The big chipped corner on the outer front edge of the +X pier: a jagged fracture from the impost down about 60% of the shaft, with rough interior showing.
- [ ] A pier capital of two stepped mouldings under the lintel.
- [ ] A pedestal with a sloped chamfer and a wider base block.
- [ ] Small chipped courses everywhere, with the carvings cut across the block joints. On the plate the joints run behind the serpent.
- [ ] **Front stair.** The orchestrator's order of 14:46 includes it.
  - 8 broad risers, about 1.9 studs each, about 15 studs of rise in all, running down from the threshold to the approach.
  - The treads are coursed blocks with chipped noses.
  - The stair flares slightly toward the bottom.
  - It has sloped cheek walls (parapets) of large blocks under a sloped coping, ending in square newel blocks.
  - Snow sits along the back of each tread.
  - The pier bases sit on a battered plinth of huge rough blocks, with rubble and spalls at their feet.

### 3b. Camera fit result (`work/storm-crown/solve_plate_camera.py` → `refanalysis/plate_camera.json`)
- The camera and the block proportions were fitted to the plate silhouette mask (`plate_mask.py`; figure and floor strip left out).
- **Best IoU 0.839.** A long lens (79 mm on a 36 mm sensor), camera about 37 studs right of centre and 232 out, pitch about 7° down.
- **The plate is not perspective-consistent** (it is concept art):
  - both pier fronts are the same width (235 px), yet about 115 px of the left pier's passage face shows;
  - no single pinhole camera gives both.
  - So the fitted camera is the review camera for the whole gate. Each carving is checked front-on against its own crop.
- **Plate proportions taken isotropically from the front plane** (10.7 px per stud from the 22-stud pier, which agrees with the 1.8 m figure at 10.6):
  - the gate is about 77 wide × 81 tall;
  - the opening is about 46 wide × 48 tall, over a stair about 15 studs high;
  - the base to the shaft foot is about 23; the lintel is about 18.
- **Those isotropic measures mislead.** With the block sizes held at the current 77 × 57 and only the camera fitted (`solve_camera_fixed_dims.py`), the fit scores **IoU 0.852** (`refanalysis/plate_camera_current.json`, 65 mm lens). A 70-tall gate with a 3.6 stair scores only 0.797.
- **Decision (orchestrator, 8 Dec):** keep 77 × 57 with the opening 32.8 × 42.6. Add the approved stair: three risers of 1.2 to a 3.6 threshold, and a flight down on the inside. `plate_camera_current.json` is the whole-gate review camera.

### 8. Gap against the current build (`tools/blender/landmarks/storm_crown_gate.py`)
| Area | Plate | Current | Priority |
|---|---|---|---|
| Keystone head | 11 × 11 studs, high relief (about 3–4 proud), crown of 6–8 swept horns and spines, snarling jaw with fangs | 8.8 wide, 2.2 proud, primitive skull | P0 |
| Wings | about 70 studs span; leading-edge arc rising to the tips; 3 feather tiers with rachis grooves; layered and overlapping | stamped feather strips | P0 |
| Serpent panels | 10.7 × 31 studs, 2.5 S-loops, diamond scale net, spiny mane, 2 clawed legs, tail curl | sweep of the pillar wyrm, about 14 × 26 | P0 |
| Hooks | arm about 7.5 studs, backplate about 6 × 1.4 with 3 rivets, J-scroll about 2 studs across; front: by the passage, pointing toward it; back: by the outer edge, pointing outward | reach 3.4, both by the passage | P1 |
| Courses | about 15 per shaft, chipped rock face | 8, cleaner faces | P1 |
| Chip | deep fracture from the impost down about 60% | 18–36, depth 1.5–4 | P2 |

### 9. Silhouette score target
- IoU ≥ 0.85 for the whole gate against the plate mask, from `CAM_Gate_Plate`.
- IoU ≥ 0.85 for each carving against its rectified crop, as a front orthographic mask.

---

## B. Keystone head

### 1. Subject
- **Type:** a dragon head seen face on, in high relief, coming out of the lintel centre over the keystone.
- **Scale:** about 11 wide × 11 tall × 3.5–4 proud, in studs.
- **Position:** horn tips reach the top course; the chin stops about 3 studs above the soffit.

### 2. Silhouette and proportions
- **Primary masses:**
  - a wedge-shaped skull, widest at the brow;
  - a snout tapering to about 45% of the brow width, with flared nostrils;
  - a lower jaw dropped open about 20°, with 4 visible fangs;
  - the horn crown: two large outer horns sweeping up and out to the top corners, an inner pair, and cheek and jaw spines fanning sideways (6–8 per side);
  - a dorsal scale ridge running up the forehead between the inner horns.
- **Proportions:**
  - the face (brow to chin) is about 55% of the head height; the horns are the rest;
  - the eyes sit at about 52% height under a heavy brow ridge, angled down toward the snout.
- **Shape language:**
  - symmetric, aggressive and downward-glaring;
  - large plate scales on the snout and forehead (about 0.8–1.2 studs);
  - the horns have spiral ridges.

### 3. Camera
- Front orthographic, matched to the rectified lintel crop (`crop_head.png`).
- Plus `CAM_Gate_Plate`, to check how far it projects in three-quarter view.

### 5. Palette
- Lit planes #b4b3b6, mid #6d6c6e, mouth and eye recess #323131.

### 7. Hero features
- [ ] An open snarling mouth with fangs, the mouth recess dark.
- [ ] Glaring eyes under a brow.
- [ ] The horn crown breaking the top course line.
- [ ] Snow on the top surfaces of the horns and brow.

### Route
- **Preferred:** a CC0 or CC-BY scan, if `SCAN_SEARCH.md` finds a frontal horned dragon head that is close (fit 4–5 of 5).
  - Use it as-is apart from fitting, as with the Bellwood lions; no heavy resculpt.
- **Otherwise, a real sculpt in live Blender through the MCP:**
  - a base mesh at game resolution (the low mesh, about 8–12k tris), built as a skull, snout and jaw block-in with horns as tapered swept tubes;
  - a Multires modifier at levels 5–6;
  - sculpt strokes run as `bpy.ops.sculpt.brush_stroke` paths with a VIEW_3D context override:
    - Clay Strips for brow, cheek and jaw masses;
    - Crease for lips, eyelids and horn ridges;
    - Draw and Inflate for scales;
    - Pinch on fang and horn edges;
  - the rectified crop as a stencil image behind the sculpt;
  - check with `look` after each pass.
- Then bake a 2048 normal map and AO from the multires top level onto the level-0 mesh.
- The game mesh is the base cage, with no decimation. The horns stay real geometry for the silhouette.

---

## C. Wings (lintel front and back)

### 1. Subject
- **Type:** a pair of spread feathered wings in shallow relief (about 0.5–1.3 proud), coming from behind the head.
- **Span:** about 70 studs in all (x ±5 to ±35), z about 43–55.

### 2. Silhouette and proportions
- **Leading edge:** a smooth arc from a curled "wrist" beside the head, rising slightly to the tips, which reach the top course.
- **Three feather tiers:**
  - small scale-like lesser coverts along the leading edge;
  - mid coverts in a second row;
  - long primaries and secondaries, 10–12 per side visible, fanning down and outward, each tip rounded and pointed.
- Each feather has a central rachis groove and light barb striation. The feathers overlap, each tier over the one below.
- The lower edge of the wing is scalloped by the feather tips.

### 3. Camera
- Front orthographic against the rectified lintel crop (`crop_wingL.png` plus its mirror).

### 5. Palette
- Highs #908f91, mid #6a696b, joints #343435.

### Route
- **Low (game mesh):** each feather modelled as its own bevelled, slightly cupped plate, layered by tier. Outlines are traced from the rectified crop (Pillow contour, about 30 points per feather, the 0xkense1 trace method), not placed by formula.
  - About 6–8k tris per wing, as its own sub-mesh, mirrored.
- **High:** Multires level 4 plus a sculpt pass. Crease along the rachis, Draw for barb striation, Scrape and Dam Standard for chips. Then bake normal and AO to 2048.
- A feathered-wing scan from `SCAN_SEARCH.md` is used only if it is a close fit; feather relief is easy to trace and sculpt.

---

## D. Pier serpent panel (front of each pier; the back by rotation)

### 1. Subject
- **Type:** a serpentine dragon in medium relief (about 0.8–1.5 proud) on the pier face, carved across the block joints.
- **Scale:** about 10.7 wide × 31 tall, from just under the capital to just above the pedestal cornice.

### 2. Silhouette and proportions
- **Head** at the top, turned toward the passage:
  - open jaws;
  - a fan-like mane of spines behind the skull;
  - two backswept horns.
- **Neck and fore leg:** the neck drops into the body; a fore leg with three claws sits just below the head on the passage side.
- **Body:**
  - 2.5 S-loops down the panel;
  - the body is about 2.3 studs wide at the shoulder, tapering to about 0.6 at the tail;
  - the loops overlap at two crossings, the upper strand carved over the lower;
  - a rear leg sits at the lower loop, and the tail tip curls at the bottom.
- **Scales:**
  - a diamond (reticulate) net across the body, about 0.5 studs, getting smaller toward the tail;
  - a smoother belly band on the inner curve of each loop.

### 3. Camera
- Front orthographic against the rectified `crop_panelL.png`.
- The +X pier's front carries the head-left version (the plate's right pier). Its back carries the mirror, which becomes the left pier's front once the copy is turned 180°.

### 5. Palette
- Highs #929193, mid #605e60, recess #3f3e3f.

### Route
- **Low (game mesh):** the body as a swept half-tube on a centreline traced from the rectified crop. Profile: a rounded top with an undercut edge, about 16 segments around and about 260 along.
  - Head, mane, legs and claws as modelled block-ins.
  - About 10–14k tris per panel, as its own sub-mesh.
- **High:**
  - Multires level 4–5;
  - the scale net from an authored tileable scale alpha (our own, drawn in code), stamped along the body's UV (u along the length, v around);
  - a sculpt pass on the head, mane and claws, as in B;
  - Dam Standard chips where the panel crosses block joints.
- Bake normal and AO to 2048.
- A coiled-serpent scan is used only if it is a close fit.

---

## E. Banner hooks

### 1. Subject
- **Type:** a forged iron bracket: a backplate fixed to the pier face, a horizontal square bar, and a J-scroll hook at the end.
- **Measured:**
  - backplate about 6 × 1.4 × 0.3 studs, with 3 domed rivets (top, middle, bottom);
  - arm about 7.5 studs long, about 0.5 square, rising about 4° toward the wall;
  - J-scroll about 2 studs across, with a small knob finial on the bar end above the hook;
  - height about 74% up the shaft (z about 33.6).
- **Placement on the one pier mesh:**
  - front face: x 18.3 (by the passage), arm pointing −X, toward the passage;
  - back face: x 35.7 (by the outer edge), arm pointing +X, outward, overhanging the edge.
  - After the 180° copy, this reproduces both hooks on the plate: the left pier's points outward, the right pier's toward the passage.

### Route
- A ruler shape, so it is built in code (prop-artist, hero tier, about 1.5–2.5k tris):
  - a square bar with chamfered edges and a hammered-face normal map;
  - the scroll as a swept square section on a spiral curve;
  - a riveted plate;
  - `Basalt`-role iron, no rust colour.
- Real-world check: the arm is long enough to hang a 4 × 12 stud banner.

---

## Process for every piece (gates before any upload request)

1. Solve `CAM_Gate_Plate` and the plane homographies from the plate. Report the reprojection error.
2. One piece per script, in this order:
   1. hooks (E, quick, proves the matched camera);
   2. serpent panel (D);
   3. wings (C);
   4. head (B);
   5. masonry pass (courses, chips, capital, pedestal);
   6. assembly.
3. A 768 px check render beside the rectified crop, a silhouette IoU score, and gaps listed in studs. At most 3 fix rounds; a round is kept only if the score rises.
4. Visual-match checklist: 8/10 or better, rated honestly.
5. Assembly numbers:
   - zero gap to each parent;
   - triangle count per sub-mesh ≤ 17.5k;
   - bounds checked against parts.json;
   - 2048 maps, no decimation.
6. A side-by-side goes to the orchestrator for review. Only after the orchestrator approves does an upload request go to the creator.
7. heavy.lock for every bake or render job, one at a time.

---

## Clay round 3 (8 December 2026, 18:56 to 19:02, heavy.lock entry 45)

Orchestrator's 18:27 order: stair 6 × 0.6 to 3.6 on 2-stud treads, as wide as the passage plus cheek walls, the walls low and stepping down; Gate.Outside on the centre line at least 4 studs off the bottom nose; deeper arched wings; larger irregular plinth ashlar; the serpent carved straight on the pier with no frame and bent into a tall S.

- Sheet: `work/storm-crown/round3/compare_round3_clay.jpg`. IoU 0.882 (round 2: 0.904). The loss is the band under the opening: the plate's stair reaches a higher threshold, and ours stops at 3.6 by order, so the round is kept.
- Wings: proud 2.2, tips rise 1.6 (the cap stops more). The Farvahar's ring arc, which read as a plank at the root, is cut. Scan noise is cleaned in `storm_crown_relief_prep.py post()`: a median patch where the residual is high, harmonic fill of enclosed dropouts, and the notches in the top rows closed.
- Serpent: only the figure is built, its edge sunk 0.15 into the coursing. It is bent by a curve deform along x = −sway·sin(2πz/h), with each row laid across the curve's normal, so the scales are not sheared. The amplitude is capped so no part of the carving is squeezed or stretched past 0.6 (sway 1.41; kept length 0.40 to 1.60). The carving stays intact, but it reads as a lean, not the plate's slender S: the scan is a compact coil. A slender S needs a long-bodied source, and a new licensed search needs the creator's yes.
- Pilasters are off, since the plate's pier faces carry no jamb strips.
- Plinth: blocks 8 to 14 studs long, uneven course heights (4.2, 3.0, 2.0), each block's top set up or down, 0.45 chamfers, more spalled arrises.
- Lower plinth tier: its front-to-back growth is cut to 2.4 (x width stays 3.0), so the arena face stops at the fight box face (layout test 2a). The piers are mirrored by a 180° turn, so front and back grow alike.
- Checklist against the plate, 10 categories, rated Match / Close / Miss:
  - camera Match;
  - overall silhouette Close;
  - lintel and cap mass Match;
  - keystone head Close;
  - wings Close;
  - shaft masonry Close;
  - plinth tiers Close;
  - weathering and chips Close;
  - pier serpents Miss (no S);
  - stair and cheek walls Miss (low and shallow by order; the plate's flight is deeper with flared block cheeks).
- Total: 8/10 Match or Close, which is the pass bar.

# 3D-modelling notes from @0xkense1

Study of the X account [@0xKense1](https://x.com/0xKense1) ("Kensei"), written 5 December 2026 for the Asura's Path Blender sessions. He builds game models with Claude Code driving Blender from Python, Tripo for organic shapes, and Unity for the game. Everything below is in our own words. Where his advice clashes with our rules, our rules win. The conflicts are listed in [section 11](#11-where-his-advice-conflicts-with-our-rules).

## Proposed CLAUDE.md pointer (for the orchestrator to review; not applied)

Add under "Standing creator decisions", after the Blender skills bullet:

```markdown
- **Modelling study (creator, 5 Dec 2026).** Every Blender model task also reads `docs/modeling/0XKENSE1_NOTES.md` and runs its end-of-file checklist on the model before export. Where those notes and these rules disagree, these rules win (section 11 lists the cases).
```

## Sources read

23 posts, three of them long articles, read signed in on 5 December 2026.

| Key | Post | What it is |
|---|---|---|
| S1 | [2118717647357395170](https://x.com/0xKense1/status/2118717647357395170) | Article, 7 Nov: free game models with Opus, Blender and Tripo, 15 steps. The main source. |
| S2 | [2128587415069548877](https://x.com/0xKense1/status/2128587415069548877) | 4 Dec: single pictures to moving characters, plus 3 tool repos. |
| S3 | [2112557260375298530](https://x.com/0xKense1/status/2112557260375298530) | Article, 21 Oct: Opus, Blender and Unity, a 3D game level in 14 steps. |
| S4 | [2128960467322253804](https://x.com/0xKense1/status/2128960467322253804) | 5 Dec: one character built two ways (generator, and code only). |
| S5 | [2128960566454808851](https://x.com/0xKense1/status/2128960566454808851) | 5 Dec: the full code-only build prompt for that character. |
| S6 | [2128844212904829411](https://x.com/0xKense1/status/2128844212904829411) | 5 Dec: six free tools (Blender MCP, rembg, retargeting, Wiggle 2, Principled Baker). |
| S7 | [2128245453510660442](https://x.com/0xKense1/status/2128245453510660442) | 3 Dec: a 28-skill Blender pipeline for Claude Code, and its QA pass. |
| S8 | [2127859748506886172](https://x.com/0xKense1/status/2127859748506886172) | 2 Dec: 13 projects for building, rigging and texturing characters. |
| S9 | [2117273092284112963](https://x.com/0xKense1/status/2117273092284112963) | 3 Nov: the short form of his character workflow. |
| S10 | [2114484608284643606](https://x.com/0xKense1/status/2114484608284643606) | 26 Oct: a horror game in 8 briefs; the town grown from a small house kit. |
| S11 | [2120624970653134926](https://x.com/0xKense1/status/2120624970653134926) | 12 Nov: a sword fight from measured hit frames. |
| S12 | [2120905014084239824](https://x.com/0xKense1/status/2120905014084239824) | 13 Nov: a pointer from S11 to S1. |
| S13 | [2116639754598903932](https://x.com/0xKense1/status/2116639754598903932) | Article, 1 Nov: Opus with the Roblox Studio MCP, one-person studio, 13 steps. |
| S14 | [2127142495716774245](https://x.com/0xKense1/status/2127142495716774245) | 30 Nov: a character built from a 3-view drawing by 1,949 lines of Blender Python; 12 tools. |
| S15 | [2126452050410037699](https://x.com/0xKense1/status/2126452050410037699) | 28 Nov: sheet to rigged character in 6 steps, one tool per step. |
| S16 | [2126453721961783733](https://x.com/0xKense1/status/2126453721961783733) | 28 Nov: the one-paragraph cleanup and rig prompt. |
| S17 | [2126475174136500707](https://x.com/0xKense1/status/2126475174136500707) | 28 Nov: reply on LOD UVs and on fixing import scale. |
| S18 | [2122093651178213575](https://x.com/0xKense1/status/2122093651178213575) | 16 Nov: a 26 m river monster finished in Blender by code. |
| S19 | [2122357233472168258](https://x.com/0xKense1/status/2122357233472168258) | 17 Nov: a cable-swinging hero; LODs, 86 bones, separate hard parts. |
| S20 | [2122384457315516828](https://x.com/0xKense1/status/2122384457315516828) | 17 Nov: replies on silhouette match and on thumb retargeting. |
| S21 | [2123461802340082172](https://x.com/0xKense1/status/2123461802340082172) | 20 Nov: reply on armpit stretch. |
| S22 | [2126115207802147030](https://x.com/0xKense1/status/2126115207802147030) | 27 Nov: reply with the time per stage. |
| S23 | [2126061549563326606](https://x.com/0xKense1/status/2126061549563326606) | 27 Nov: 13 tools to rig, texture, light and ship characters. |

Also seen as a search snippet only: [2128851679630053634](https://x.com/0xKense1/status/2128851679630053634), where he says the agent wrote the spring bones in Python without touching the UI. His other articles (agents, security, assistants, memory) are not about modelling and were skipped. The linked tools, Tripo, Mixamo and Roblox's `generate_mesh` are checked against our sourcing rules in section 13.

## 1. Pick the route by the object

**Code for what a ruler can measure; sculpt or source what it cannot.** Crates, buildings, weapons, furniture and vehicles are built by Python in Blender. Organic shapes (bodies, creatures, cloth folds) come from elsewhere.
- Why: code gives exact sizes, low counts and parts you can edit by number. A character built from primitives by code tends to read as a toy robot.
- Blender 5.3: `bmesh` and modifier stacks for hard-surface parts; sculpted, scanned or supplied meshes for organics.
- Source: S1 step 01, S3 step 02.

**A generator makes only what code cannot make well.** Anything with a simple shape stays a script, even next to generated hero pieces.
- Why: generators are good at solid hero objects. They are weak at thin, loose detail: hair strands, cloth, grass, wires, text and logos. They also return near-square footprints, so long objects (buses, fences, streets) come out squashed.
- Blender 5.3: build thin parts, lettering and long objects in code, even on a sourced model.
- Source: S1 steps 01 and 05 and "When it breaks", S3 step 01.

**Grow a whole set from one parametric generator.** Buildings come from one function per type, with width, depth, floor count, roof type and colour as parameters. Windows and doors are placed by rule. Several seeds give several variants.
- Why: one script yields a consistent family, and a fix lands on every variant.
- Blender 5.3: a Python generator, or Geometry Nodes with exposed inputs; render the variants in a row to compare.
- Source: S1 step 05, S10 step 3.

## 2. References you can measure

**Orthographic views, flat light, same scale.** Ask for exact side, front and top views: no perspective, plain background, no shadows or reflections, nothing cut off at the edge.
- Why: an agent can look at a perspective picture but cannot measure it. Every guessed number becomes a gap or a floating part.
- Blender 5.3: split a multi-view sheet into one image per view at the same pixel height. Load each as a Reference image on an orthographic camera.
- Source: S1 step 02.

**Character sheets: empty hands, A-pose, true views.** Draw the body with nothing in its hands, arms away from the body and legs apart. Put props on their own sheet. Label each view by what it shows, because image tools often mirror one side.
- Why: anything held melts into the hand and cannot be cut free. A mirrored side view moves straps and weapons to the wrong side.
- Source: S1 step 06, S3 step 04, S9 step 1 (the prompt line he rates most important is "EMPTY HANDS").

**Three or four views, never one.** Feed front, side and back.
- Why: from the front alone the back is guessed. His cat grew a second tail. A side view in the wrong slot gave a face on the back of the head.
- Source: S1 step 07, S3 step 05, S9.

**Give the real height.** State the true size of the subject (1.85 m, a 45 cm dagger) with the sheet.
- Why: the build fits the sheet in shape and is right in scale from the first step.
- Source: S5 section 1.

**Give sizes in engine units.** For Roblox he states every size in studs, against a character about 5 studs tall: base width, step height, gap between platforms. The same generator built a usable climb with sizes and an unusable one without.
- Source: S13 step 05.

**Redraw a messy sketch first.** A rough sketch is redrawn into three clean views before modelling. Only what the views show clearly survives.
- Source: S20.

**A depth guide from the plate (ours, from the creator's "Depth Method" video, 10 Dec 2026).** Run Depth Anything V2 **Small** (Apache-2.0; section 13) on each creator plate with `tools/modeling/depth_guide.py PLATE OUT_DIR [--mask MASK.npy]`. It writes `plate_depth.png` and `.npy` (lighter = closer) at the plate's exact size and the guide's edge offset against the plate's own edges (median and p90, in px).
- Why: outline and size come from the silhouette and the parts list; neither says what stands out. The guide adds relative depth.
- It adds to the views and never replaces side and back views (the "three or four views" rule stands).
- Its limits (pilot, 10 Dec): it carries a ground prior (the lower part of a face reads nearer by up to 0.07 of its range), and shallow carving shows at only 1–2% of its range. Read shallow relief from a 12 px high-pass of the guide and from the plate by eye, not from the raw map.
- Source: `docs/reference/creator-videos-2026-12-10/01_models.md`; pilot in `work/depth-pilot/`.

## 3. Numbers before geometry

**Write a parts list first.** Before any mesh, list every part with its start and end along the length, its height, width, colour and parent. Check that list by eye.
- Why: a wrong number in the list costs one line; after modelling it costs a rebuild.
- Blender 5.3: keep it as `parts.json` beside the build script. The script reads it, and every later check compares against it.
- Source: S1 step 03.

**Trace outlines from the reference.** For a profiled part, threshold the side view, trace the contour, simplify to about 30 points, extrude to the width, then bevel.
- Why: the outline comes from the picture instead of a guess.
- Blender 5.3: trace with Pillow or NumPy into a 2D point list, build a face with `bmesh`, then Solidify or extrude, then Bevel.
- Source: S1 step 04.

**Fix the standing rules once.** Units in metres, origin at the base centre, a fixed forward axis, a triangle budget, a material cap, the bevel width, and the render size and view for checks. Write them once in the project rules, not in every prompt.
- Source: S1 step 04, S3 step 02.

**Relief calls and depth gates (ours; provisional until five plates are scored, orchestrator ruling 10 Dec 2026).** Each part in the parts list gets a call, raised, recessed or flush, and says which parts sit in front of which; check every call against the plate by eye, because painted highlights fool the depth model. Then score the build at the fitted plate camera: `tools/modeling/zpass_raycast.py` (Z pass by ray-cast, NaN = miss) and `tools/modeling/compare_depth.py PLATE GUIDE.npy OURS_Z.npy MASK.npy SHEET.jpg --regions R.json --pairs P.json` (sheet: plate | guide | ours | rank difference). The gates:
1. Silhouette IoU ≥ 0.85 at the fitted camera: enforced; necessary, not sufficient. The Storm Crown gate passed at 0.88 with its near and far piers swapped and its stair running through the passage instead of standing out front.
2. Depth rank (Spearman rho, inside plate mask ∩ our hits): ≥ 0.75 passes; < 0.5 is a hard fail; 0.5–0.75 passes only with a written reason per region on the sheet. Target 0.80. Enforced only when the camera is fitted (IoU ≥ 0.85) and the guide is usable (3); otherwise advisory.
3. Guide usability: median edge offset ≤ 3 px, p90 reported beside it. Above 3 px the guide gives coarse ordering only and rho is advisory. Pilot: gate 3.0 / 18.7 px, Bellwood 1.0 / 5.0 px.
4. Relief calls: zero mismatches, counted only where the guide calls raised or sunk; a flat guide call is unscored, and shallow carving is judged by eye from the plate and the high-pass sheet.
5. Near/far pairs: for named pairs (left pier and right pier, stair and lintel) the nearer in the guide must be the nearer in ours. Zero reversed pairs, counted only where the guide separates the pair by at least 0.10 of its range (the pilot's same-face noise reached 0.07, Bellwood's near-symmetric guardians 0.12; real separations ran 0.21 to 0.53).
- None of this replaces the matched-camera side-by-side the creator sees: these gates decide whether a model is ready to be shown.
- Pilot (10 Dec): Storm Crown gate rho −0.57, 2 relief mismatches, 1 reversed pair (stair and lintel), at IoU 0.88; Bellwood rho 0.858 advisory (camera not fitted).

## 4. Build in small steps, then check by numbers

**One part per prompt, in a fresh session.** Build one part, render it beside its reference, list the differences in centimetres, fix, rerender. Stop after three rounds and show what is left.
- Why: a brief for a whole prop re-renders everything on every fix. The renders fill the context and the session dies halfway.
- Blender 5.3: one script per part; 768 px orthographic check renders from the reference's own view.
- Source: S1 step 04, S3 step 14.

**Match the model to the job.** Simple parts (barrels, planks, boxes) and clear, checkable jobs go to a lighter model. Outlines, joints and art direction go to the strongest one.
- Source: S1 step 04, S3 step 14.

**Fit the silhouette, scored.** Render the model from orthographic cameras matched to each reference view. Score the overlap of the two silhouettes (intersection over union, IoU) per view. Aim for 0.85 or more. Measure after the blockout, after any cloth sim, and at the end. Keep a fix round only if the score rises. Score the bottom fifth separately where a hem or tail matters.
- Why: a number catches a wrong silhouette that the eye forgives, and stops endless fiddling.
- Blender 5.3: render a flat-white holdout pass on a black world from each matched camera, mask the reference by background colour, and compare the masks with NumPy or OpenCV.
- Results he reports: a code-built character went from 0.49 at block-in to 0.92 at the end; a generated hero matched about 0.93 front and back and 0.86 from the side.
- Source: S5 sections 2 and 4, S14, S20.

**Check the assembly by numbers.** Print the gap from every part to its parent (must be zero), the total triangle count and the bounding size against the parts list. Then render front, side and three-quarter views.
- Why: a render shows what looks wrong; only numbers show what is a few centimetres off. His spoon bridge looked fine and floated 2.8 m above the counter.
- Blender 5.3: `mathutils.bvhtree.BVHTree` distance queries between parts; `obj.evaluated_get(depsgraph)` for counts and bounds after modifiers.
- Source: S1 step 05, S3 step 12.

**Snap props to the surface under them.** After dressing a scene, cast a ray down from every item, drop it onto what lies below, and list anything moved by more than 1 cm.
- Why: one ray per item fixes every hovering cup or rock at once.
- Blender 5.3: `scene.ray_cast(depsgraph, origin, (0, 0, -1))` per object.
- Source: S3 step 11.

**Make the build replayable.** Keep every step as a script you can rerun after any change. His code-only character logged each operation with a label and a snapshot, so any step could be rebuilt; the whole character rebuilt from zero in about four minutes. A larger one logged 368 steps and rebuilt in eight minutes.
- Source: S1 setup, S5 section 2, S4, S14.

**Pin the Blender build.** Keep the exact Blender version the scripts were written for (he uses Blender Launcher), because the Python API shifts between releases.
- Blender 5.3: record `bpy.app.version_string` in each script's log and fail loudly on a mismatch.
- Source: S14 item 12.

**Write node graphs as code.** Geometry Script writes Geometry Nodes and shaders as Python; Node To Python turns an existing graph into readable Python.
- Why: a graph in code can be diffed, reviewed and rebuilt like the rest of the model.
- Source: S14 items 05 and 06.

**Report every number measured.** His one-paragraph cleanup prompt ends by asking for every number the agent measured: heights, counts, scale, clip checks.
- Source: S16.

## 5. Topology, cleanup and normals

**Clean before anything else.** Turn the model to the engine's forward axis, feet on zero, true height, transforms applied. Merge vertices by distance and count loose parts. Recalculate normals; list flipped faces, holes and zero-length normals.
- Why: duplicate seam vertices get different skin weights and tear in motion. Zero-length normals show as white discs or black triangles.
- Blender 5.3: `bpy.ops.mesh.remove_doubles` (Merge by Distance), `bpy.ops.mesh.separate(type='LOOSE')` to count parts, `bpy.ops.mesh.normals_make_consistent`, Select All by Trait > Non Manifold for holes.
- Source: S1 step 08 and "When it breaks".

**Weld loose pieces, set true size, then add the detail the source lacks.** His river monster arrived as 359 loose pieces. The agent welded them into one body, reshaped it to its stated length and width, cut the mouth open, and added teeth, glowing eyes and back plants by code. That took about 15 minutes.
- Why: a sourced mesh is a starting shape. The readable details (teeth, eyes, trims) are cleaner built on top than hoped for in the source.
- Source: S18.

**Scale by measuring, then confirm on re-import.** His generated mesh came in 0.978 units tall. He measured the height, scaled to 1.85 m, exported, and the re-import read 1.8496 m.
- Blender 5.3: scale from the evaluated bounding box, apply, export, re-import and print the height.
- Source: S17.

**Keep hard parts as their own objects.** Visor, cable spools and claws stayed separate parts on his hero.
- Why: they can carry their own material, rig to one bone, and be fixed without touching the body.
- Source: S19.

**Retopologise dense scans to quads before rigging.** He points to QuadriFlow, Instant Meshes and QRemeshify for turning a dense triangle mesh into clean quads.
- Why: even quads deform and unwrap better than a triangle soup.
- Blender 5.3: Remesh in Quad mode (QuadriFlow is built in), or the `retopology` skill.
- Source: S8 items 07 and 08, S14 item 08.

**Bevel the hard edges.** His low-poly props bevel hard edges by 2 mm with one segment and apply all modifiers before export.
- Why: a small bevel catches light, so edges read and do not look like CG knife cuts.
- Blender 5.3: Bevel modifier (limit by angle) plus Weighted Normal modifier, both applied before export.
- Source: S1 step 04.

**Check for z-fighting before export.** He ran a QA skill on a model and it flagged 48 likely z-fighting spots and 30 errors.
- Blender 5.3: our `qa-review` skill; also test for overlapping coplanar faces between separate parts.
- Source: S7.

## 6. Decimation, baking and maps

**Decimate a copy and bake the lost detail into a normal map.** Keep the dense original. Decimate a copy to a stated budget with its UVs kept. Bake a tangent-space normal map from the original onto the copy with a cage and a small ray distance. His 2-million-triangle cat went to 80,000; the fur survived in the normal map.
- Why: the silhouette stays and the surface detail moves into the texture.
- Blender 5.3: Decimate modifier (Collapse) on a duplicate; Cycles bake, type Normal, Selected to Active, with a cage or extrusion and a short max ray distance.
- Source: S1 step 08, S3 step 06.

**Bake base colour as Emit, not Diffuse.** Route the base-colour texture into an Emission shader and bake Emit.
- Why: a Diffuse bake multiplies in lighting and metalness, and metal comes out black.
- Blender 5.3: temporarily wire the colour into Emission, bake type Emit, then restore the material.
- Source: S3 step 06.

**Keep maps that still fit.** When the low copy keeps the original UVs, the original roughness and metal maps still line up and need no rebake.
- Source: S3 step 06.

**Procedural materials baked to textures are fair game.** His code-only character used procedural node materials (weave bump, crevice dirt, worn gold, Voronoi cracks with emission), baked to maps, on top of a colour pass projected from the matched reference views.
- Blender 5.3: build the nodes, then bake each channel to an image on the final UVs; the `materials` and `texture-workflow` skills.
- Source: S5 sections 2 and 3.

**Check colours against the sheet.** After cleanup he compares the model's colours with the reference sheet and corrects them; one recolour pass took about seven minutes.
- Source: S16, S22.

**LODs share one UV set; far LODs deserve smaller maps.** His LODs came from Decimate Collapse, so all four kept the first LOD's UVs and one 2k texture set. He agreed that a 512 set for the two farthest LODs would be cleaner.
- Source: S17, S19.

**Atlas materials to cut draw calls.** Material Combiner merges several materials into one atlas.
- Source: S23 item 07.

**Bake tools.** He uses Principled Baker for PBR bakes, Magic UV and TexTools for UVs and bakes, UVgami for automatic unwraps and Ucupaint for layered texture painting.
- Source: S6 item 06, S8 items 12 and 13, S14 item 09, S23 items 06 and 08.

## 7. Cloth, capes and secondary motion

**Real cloth sims for hoods and capes, then bake.** Pin the sim at the hood rim and shoulders, run it, bake it, then cut torn hems and holes by code.
- Why: simulated drape reads as cloth; a hand-shaped cape reads as plastic.
- Blender 5.3: Cloth modifier with a pin vertex group, bake, then apply the modifier at the chosen frame.
- Source: S5 section 3, S4.

**Build wraps and straps as real ribbons.** Bandages were curves with a flat bevel profile, 3 to 5 cm wide, wound helically with overlaps, a slight random twist and loose ends. They had real thickness so they cast small shadows.
- Blender 5.3: Curve objects with a rectangular bevel profile, converted to mesh.
- Source: S5 section 3.

**Spring chains for plates, cords and cloth.** His samurai had 29 spring chains. A torn cloak took 78 of a character's 129 bones. He uses Wiggle 2 or Spring Bones, and has the agent write the chains in Python.
- Source: S6 item 05, S8, S23 item 03 and closing note, search snippet 2128851679630053634.

**Code-written garments and threads.** GarmentCode writes sewing patterns as Python and drapes them in a simulator. His code-built robe used nine cloth sims and over 12,000 hanging threads on the torn edges.
- Source: S14.

## 8. Rigging and weights

**Split a fused generated shell into parts before any bone.** Tag every face as one part (head, torso, arms, hands, legs, coat, scarf, belt) by texture colour and position on the body. Split edges where two parts only touch.
- Why: automatic weights cannot tell clothes from body, so a raised arm drags the coat and chest. Tagging by colour alone gets dark patches wrong.
- Source: S1 step 09.

**Read joints off a grid.** Render front and side orthographic views on a 5 cm grid, write the joint positions to `joints.json`, draw them as dots on the renders and check them before any bone. A shoulder 3 cm too high stretches the whole sleeve.
- Source: S1 step 10, S3 step 07, S9 step 4.

**Weights by rules, in a rerunnable script.** Torso and collar get zero weight from arm bones. The head bone moves only head and hair. Hands are 100% on their hand bone. Belts and pouches are 100% on the hips. Long cloth below the hips gets its own front and back bones. At most four bones per vertex, then normalise. Every vertex gets its nearest bone (his cat's whiskers trailed behind because 180 vertices had none).
- Why: rules stop clothes stretching with the arms. With the rules, the worst stretched edge on a raised arm fell from 40 times to 16 times its rest length.
- Blender 5.3: bind with automatic weights, then a script sets the rules. If auto-weights fail on a holed mesh, bind a voxel-remeshed copy and transfer the weights back (Data Transfer modifier).
- Source: S1 step 11, S3 steps 07 and 08.

**Never smooth weights across two parts.** Smooth only around shoulders, elbows and knees, inside one part.
- Why: smoothing leaks the hand bone into the coat and pulls a spike out of it.
- Source: S1 step 11.

**Pose-test and measure the tears.** Arms up 90, arms forward 60, a step with each leg, head turned 60. Print the longest stretched edge against rest and the ten worst vertices with their bone. Fix, rerun, three rounds at most. Arms over the head and deep squats stretch the armpit most; fix the hand and forearm weights after the first test.
- Source: S1 step 12, S3 step 07, S21.

**Weight every finger on its own.** His hero had each finger weighted separately (86 bones in all).
- Source: S19.

**Weight-transfer tools.** He points to Robust Weight Transfer (armpits and crotch included), Dem Bones (bones and weights from example poses) and Bone Widget (control shapes).
- Source: S8 items 09 to 11.

## 9. Clips

**Author clips on one stored rest pose, with joint limits.** Knees and elbows bend one way; wrists at most 60 degrees; spine at most 30 degrees per bone; head at most 70 each side. Feet planted with IK on the ground. The last frame of a loop matches the first. Key the poses first (guard, wind-up, strike, follow-through) and add in-betweens only after approval.
- Why: a clip copied from a rig with a different rest pose twists the knees.
- Source: S1 step 13, S3 steps 08 and 09.

**Check every clip by numbers.** Foot slide while planted, in centimetres; the lowest vertex must stay above the floor; the hips height range; the first-to-last-frame difference of loops. A pose that looks wrong still needs eyes.
- Source: S1 step 14.

**Hand-keyed walks can look stiff; study real motion.** His own hand-keyed walk made a hero stand like a penguin, so he moved to motion capture.
- For us: this supports our rule to study a licensed reference pack before authoring clips.
- Source: S19.

**Rest-pose mismatch breaks fingers on retarget.** A source thumb with a different rest pose stretched 3.38 times and pushed into the palm. He gave the thumb half the source rotation and clamped the other fingers to 15–35 degrees of curl.
- Source: S20.

**Drive creature motion from the game's numbers.** His monster's swim wave and lunge used the same numbers as the game code, so the clip and the gameplay agree.
- Source: S18.

**Measure the hit frame instead of guessing it.** Take the frame where the weapon hand moves fastest in each clip. All hit, block and clash timing hangs off it.
- Source: S11.

**Export clips as NLA strips.** Blender 5's FBX exporter dropped his animations until each clip was an NLA strip. Import the file back and confirm every clip is there.
- Source: S3 step 08.

## 10. Export and the engine

**Re-import and measure after export.** Import the export into an empty scene. Print the bone count, triangle count and height, and play every clip.
- Source: S1 step 15, S3 step 08.

**Rigged FBX: Apply Transform off, leaf bones off, scale 1.** Apply the transforms in Blender during cleanup instead. Blender's own documentation flags the exporter's Apply Transform option as unreliable with armatures.
- Blender 5.3: read the current exporter option names first (`bpy.ops.export_scene.fbx.get_rna_type().properties`), then set leaf bones and NLA strip baking.
- Source: S1 step 15.

**Roblox import, from his notes.** Import with File > Import 3D, rig type Custom for our own skeletons. Keep Zero Influence Bones on if there are helper bones such as weapon sockets; it is off by default. Bones need scale 1 and rotation 0, the root at the origin and no skin weight on the root. At most four bones per vertex. Roblox reads OpenGL-style normal maps. Put a small probe cube in the file and measure it after import, because the importer can rescale the whole file.
- Source: S1 step 15.

**Sockets as empties.** Weapons attach to named empties on the hands (for example `socket_hand_r`), and are placed there only for beauty stills.
- Source: S5 section 3.

**Roblox Studio MCP habits.** Ask for a tool by name to prove the connection. Ask the console for errors only, never the whole log. One mechanic per request. Check anything on screen yourself, because screenshots during Play can fail.
- Source: S13 steps 02, 03 and 06, "When it breaks".

**Studio's own generators upload what they make.** Every `generate_mesh` result uploads to the account as a Model asset, even if deleted from the game, and the creator answers for its rights.
- Source: S13 step 07.

**Free CC0 fill.** He dressed his scenes with CC0 Poly Haven models and textures mapped at real size, so a plank still reads as a plank at scale.
- Source: S3 steps 10 and 11.

## 11. Where his advice conflicts with our rules

Our rules win in every row.

| His advice | Our rule | What we do |
|---|---|---|
| Decimate every generated mesh, then bake normals (S1, S3). | Kit and landmark geometry is never decimated. Only the supplied boss sculpts may be slightly decimated. | Decimate-and-bake only for boss sculpts, keeping silhouette, face, eyes, claws and crest edges, with matched before/after renders. Kits keep full geometry and are split into sub-meshes instead. |
| 1024 px textures are the safe size for Roblox (S1). | 2048 maps. | Keep 2048. After upload, confirm in Studio that the map was not downscaled. |
| Up to 20,000 triangles per Roblox mesh (S1). | Upload sub-meshes under 18–20k triangles; no total cap. | Agrees on the per-mesh ceiling. Keep a margin under 20k and split large pieces. Never treat it as a total budget. |
| Low-poly props: 2,000 triangles, three flat colours, no image textures, 2 mm one-segment bevel (S1). | Quality bar "stunning"; 2048 PBR maps through SurfaceAppearance. | Keep the habit of stating a budget and a bevel rule per piece. Do not adopt the low-poly look or the flat colours. |
| A 3,000-triangle crowd copy per character (S1). | No decimation of kits. | Let Roblox RenderFidelity handle distance detail for kits. A crowd copy is possible only for a boss sculpt or a character, and only on a creator decision. |
| Tripo (paid credits) or Hunyuan3D for organic models (S1, S3, S8). | Never paid or unclear licences. Meshy is unavailable and credits are never spent. Hunyuan3D's licence excludes the EU, the UK and South Korea. | Not adopted. Organics come from supplied sculpts, verified CC0/CC-BY/MIT sources, or procedural builds. Any paid generator needs the creator's yes first. |
| LODs by Decimate, 512 maps for far LODs (S15, S17, S19). | No decimation of kits; 2048 maps. | Roblox builds distance detail from the uploaded MeshPart itself. No hand-made decimated LODs for kits. |
| Publish a version before every big request (S13). | Never Publish. Save to Roblox (As) to the Development place. | Save to Roblox only. |
| Studio `generate_mesh` and `generate_procedural_model` for props and levels, low-poly toy style (S13). | Sourcing: CC0, CC-BY or MIT, or our own builds; quality bar "stunning". | Not used for shipped art. Each call also uploads a Model asset to the account. |
| Mixamo clips and mocap for moves (S2, S6, S11, S15, S19). | Clips are authored by us after studying a CC0, CC-BY or MIT reference pack. | Not adopted. Take the techniques (hit-frame measurement, NLA export) and apply them to our own clips. |
| Unity Humanoid and Mixamo bone names (S1, S3). | Roblox R15 and custom Roblox rigs. | Use Roblox rig names and the Roblox import rules above. |
| Hood and cape motion from a cloth sim or spring chains (S5, S6, S8). | Animation joint-chain rules: limbs rotate at joints, no translation or stretch on limb joints. | Sim cloth only for static drape or for cloth bones; never move limb joints by translation. |
| A 28-skill Blender pipeline from EL4CTEO/blender-skills (S7). | Our installed Blender skills come from arjun988/blender-skills; `blender-director` and `blender-modeler` are mandatory. | Keep our installed skills. His QA example maps onto our `qa-review` skill. |
| Linked tools (Blender MCP servers, rembg, Wiggle 2, Spring Bones, Principled Baker, QuadriFlow, Instant Meshes, QRemeshify, Robust Weight Transfer, Dem Bones, Bone Widget, Magic UV, TexTools, UVgami, Ucupaint, Material Combiner, Geometry Script, Node To Python, GarmentCode, BlenderProc, Expy Kit and others). | Verify each licence on its own page before download. | Checked on 5 Dec 2026; see [section 13](#13-his-tools-and-services-checked-against-our-sourcing-rules). |

## 12. How this applies to Asura's Path

**Landmarks and kits (Bellwood, Vesperhold, Frostmere, Underhall).** These are ruler shapes, so they stay procedural, as he advises. Before geometry, write a parts list in metres and studs with each part's parent, and check it. Build one part per script with a check render from the reference's view. Print gaps to parents, so no step or plinth floats. Split pieces into sub-meshes under 18–20k triangles and never decimate them. Bevel with Weighted Normals, unwrap, and texture at 2048 through SurfaceAppearance.

**Matching a creator reference.** For the Bellwood stair reference and similar targets, his silhouette score is the most useful single idea. That reference is a perspective painting, not an orthographic sheet, so match a camera to it first (focal length, height, angle), render a silhouette mask from that camera and score the overlap. Target 0.85 or more. Keep a fix round only if the score rises. Ask for orthographic sheets for any new hero piece.

**Boss sculpts (Baize, Sovereign Wu, Twin Sentinels, Azure Wyrm, Titan).** This is the one place his decimate-and-bake workflow fits. Decimate a copy, keep its UVs, bake the normal map from the full sculpt with a cage, bake colour as Emit, and keep roughness and metal if the UVs held. Show matched before/after renders. Merge vertices by distance and fix zero-length normals before any bone.

**Characters and rigs (Shen, bosses).** Use his weight rules and pose tests with our joint-chain rules. No weight smoothing across parts. Four influences at most. No weight on the root. Bones at scale 1 and rotation 0. Probe cube in every import. Clips keep feet planted and loops closed, as `tools/test_animation_rigidity.py` enforces.

**Session discipline.** One part or one clip per session. 768 px check renders. Three fix rounds, then stop and report. Every step a rerunnable script. Numbers printed next to every screenshot.

## 13. His tools and services, checked against our sourcing rules

Checked on 5 December 2026. Repository licences come from GitHub's licence field, then the licence file, the Blender extension manifest or the source header where GitHub reported none. Our rule allows CC0, CC-BY and MIT-style licences and forbids NC, ND, paid and unclear ones. He links to Tripo with referral offers, so read his Tripo advice with that in mind (S8 reply, S19 reply).

**How GPL tools fit (creator approved, 5 Dec 2026).** Blender itself is GPL, and GPL covers a tool's code, not the models made with it. So GPL Blender add-ons may be installed locally as tools. Never copy their code into this repository, because that would bring GPL duties with it.

**Repositories with no licence are off limits.** No licence means all rights reserved, so they count as unclear.

### Services

| Service | What the terms say | Verdict for Asura's Path |
|---|---|---|
| Tripo ([pricing](https://www.tripo3d.ai/pricing)) | The free plan (200 credits a month) gives public models for non-commercial use only. Commercial use and private models need a paid plan: Pro is $20 a month for 3,000 credits, Max $90 a month. Credit packs start at $10. | **Not allowed.** Free output is non-commercial (NC). Commercial output costs money, which needs the creator's explicit yes. The Tripo-Developer SDKs and MCP (MIT) only drive this paid service, and Tripo-Studio-MCP has no licence. |
| TripoSR ([repo](https://github.com/VAST-AI-Research/TripoSR)) | Open single-image-to-mesh model; the code is MIT. | **Possible, unverified.** Check the model-weights licence on its own page first. Single-image output guesses the back (S3) and is unlikely to meet "stunning"; use it only as a blockout aid. |
| Mixamo ([Adobe FAQ](https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html)) | Free with an Adobe ID, no subscription. Characters and animations are royalty-free for personal, commercial and non-profit work, video games included. It runs under Adobe's own terms, not an open licence. | **Not allowed under current rules.** The creator's 5 Dec animation rule names CC0, CC-BY or MIT reference packs, and Mixamo is none of these. Using it also needs an Adobe account, which only the creator can create. Changing this is the creator's decision. |
| Roblox Studio Assistant `generate_mesh` ([docs](https://create.roblox.com/docs/assistant/guide)) | Text or image prompt to a textured mesh. Optional triangle cap, default 10,000. A selected Part sets the bounding box. Up to eight named segments per model. Every result uploads to the account as a Model asset, even if deleted (S13), and the creator answers for its rights. | **Not for shipped art.** It is neither CC0, CC-BY nor MIT, the generated look falls short of "stunning", and each call leaves an asset on the account. `generate_procedural_model` (limited to 50 per rolling 24 hours) is the same. |
| Roblox Assistant asset insertion | Assistant can search and insert free and paid Creator Store assets on its own (`InsertService:GetFreeModels`). | **Forbidden** by our Creator Store rule. When using Assistant, say "no Creator Store assets" and check what it inserts. |
| Roblox mesh segmentation | Splits an imported mesh into named parts (early preview). | **Worth a trial on our own meshes,** because the input is our asset. Untested. |

### Repositories

| Tool | What it does (his words, summarised) | Licence | Verdict |
|---|---|---|---|
| [rembg](https://github.com/danielgatis/rembg) | Cuts the background off a concept image. | MIT | Allowed. Its segmentation models download separately; check their licences. |
| [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) | 28-skill Blender pipeline for agents. | MIT | Allowed; compare with our installed arjun988 skills before adding anything. |
| [djeada/blender-mcp-server](https://github.com/djeada/blender-mcp-server) | Typed Blender MCP tools. | MIT | Allowed. We already have a Blender MCP. |
| [seehiong/blender-mcp-bridge](https://github.com/seehiong/blender-mcp-bridge) | 98-tool Blender MCP. | MIT | Allowed; same note. |
| [fake-bpy-module](https://github.com/nutti/fake-bpy-module) | Blender API stubs for code completion. | MIT | Allowed; development aid only. |
| [blender_vscode](https://github.com/JacquesLucke/blender_vscode) | Run and debug Blender Python from VS Code. | MIT | Allowed. |
| [GarmentCode](https://github.com/maria-korosteleva/GarmentCode) | Sewing patterns as Python, then draped. | MIT | Allowed; promising for robes and capes. |
| [EpicGames/BlenderTools](https://github.com/EpicGames/BlenderTools) | Send to Unreal. | MIT | Allowed, but of no use for Roblox. |
| [QuadriFlow](https://github.com/hjwdzh/QuadriFlow) | Quad remeshing. | MIT (README) | Allowed; already built into Blender's Remesh. |
| [Instant Meshes](https://github.com/wjakob/instant-meshes) | Quad remeshing. | BSD-style licence file | Allowed once the licence text is read in full. |
| [Dem Bones](https://github.com/electronicarts/dem-bones) | Bones and weights from example poses. | BSD-3-Clause | Allowed. |
| [OpenCV](https://github.com/opencv/opencv) | Image maths; he uses it for silhouette scoring. | Apache-2.0 | Allowed; NumPy alone also works. |
| [Depth Anything V2](https://github.com/DepthAnything/Depth-Anything-V2) code | Monocular depth from one image; the depth guide in creator-videos 01_models.md. | Apache-2.0 (GitHub licence field and README, checked 10 Dec 2026) | Allowed. |
| [Depth-Anything-V2-Small](https://huggingface.co/depth-anything/Depth-Anything-V2-Small) weights: `depth_anything_v2_vits.pth`, 99.2 MB, or the transformers copy [-Small-hf](https://huggingface.co/depth-anything/Depth-Anything-V2-Small-hf) `model.safetensors`, 99.2 MB | The only checkpoint we may use. | Apache-2.0 (model card and README, checked 10 Dec 2026) | **Allowed.** The creator's yes, 10 Dec 2026: "Yes, download". The -hf copy is in `work/models/depth-anything-v2-small-hf`, run with torch 2.15.0 and transformers 5.27.0 in `work/.venv`. |
| [Depth-Anything-V2-Base](https://huggingface.co/depth-anything/Depth-Anything-V2-Base), [-Large](https://huggingface.co/depth-anything/Depth-Anything-V2-Large) and Giant weights, and the Metric fine-tunes built on them | Larger checkpoints (Giant not yet released). | CC-BY-NC-4.0 (model cards and README, checked 10 Dec 2026) | **Not allowed** (NC). |
| [rin-23 Robust Skin Weights Transfer](https://github.com/rin-23/RobustSkinWeightsTransferCode) | Original code behind the weight-transfer add-on. | MIT | Allowed as the permissive route. |
| [Robust Weight Transfer add-on](https://github.com/sentfromspacevr/robust-weight-transfer) | One-click weight transfer, armpits and crotch included. | GPL-3.0 | GPL tool (see above). |
| [Blender MCP, ahujasid](https://github.com/ahujasid/blender-mcp) | Claude drives Blender. | GPL-3.0 | GPL tool. |
| [bpy-dev/blender-mcp](https://github.com/bpy-dev/blender-mcp) | Headless .blend editing, API lookup. | GPL-3.0 | GPL tool. |
| [Animation Retargeting](https://github.com/Mwni/blender-animation-retargeting) | Moves clips between skeletons. | GPL-3.0-or-later (manifest) | GPL tool. Useful for our CC0 reference packs, not for Mixamo. |
| [Wiggle 2](https://github.com/shteeve3d/blender-wiggle-2) | Spring motion on chains, capes, hair. | GPL-3.0 | GPL tool. Bake the result to keyframes; Roblox will not run it. |
| [Principled Baker](https://github.com/danielenger/Principled-Baker) | Bakes PBR maps. Last updated 2023. | GPL header in source, no licence file | GPL tool; check it works in Blender 5.3. |
| [Expy Kit](https://github.com/pKrime/Expy-Kit) | Flattens and renames rigs for game export. | GPL header in source, no licence file | GPL tool. |
| [Geometry Script](https://github.com/carson-katri/geometry-script) | Geometry Nodes and shaders as Python. | GPL-3.0 | GPL tool. |
| [Node To Python](https://github.com/BrendanParmer/NodeToPython) | Node graph to readable Python. | GPL-3.0 | GPL tool. |
| [QRemeshify](https://github.com/ksami/QRemeshify) | Quad remeshing in Blender. | GPL-3.0 | GPL tool. |
| [TexTools](https://github.com/franMarz/TexTools-Blender) | UV and bake tools. | GPL (licence file) | GPL tool. |
| [Magic UV](https://github.com/nutti/Magic-UV) | UV copy and paste and more. | GPL (licence file) | GPL tool. |
| [UVgami](https://github.com/danielboxer/UVgami) | Automatic unwrapping. | GPL-3.0 | GPL tool. |
| [Ucupaint](https://github.com/ucupumar/ucupaint) | Layered texture painting. | GPL-3.0 | GPL tool. |
| [Material Combiner](https://github.com/Grim-es/material-combiner-addon) | Atlases materials. | GPL-3.0 | GPL tool. |
| [Bone Widget](https://github.com/waylow/boneWidget) | Rig control shapes. | GPL-3.0 | GPL tool. |
| [ActionPoser](https://github.com/Arminando/ActionPoser) | Action-constraint rigs. | GPL-2.0 | GPL tool. |
| [Tissue](https://github.com/alessandro-zomparelli/tissue) | Pattern repeats over surfaces. | GPL-3.0-or-later (source header) | GPL tool. |
| [Sverchok](https://github.com/nortikin/sverchok) | Node-based parametric modelling. | GPL-3.0 | GPL tool. |
| [BlenderProc](https://github.com/DLR-RM/BlenderProc) | Renders colour, depth, normals and masks. | GPL-3.0 | GPL tool. |
| [blender-cli-rendering](https://github.com/yuki-koyama/blender-cli-rendering) | Command-line render scripts. | GPL-3.0 | GPL tool. |
| [Blender Launcher V2](https://github.com/Victor-IX/Blender-Launcher-V2) | Keeps exact Blender builds. | GPL-3.0 | GPL tool. |
| [LeoMoon LightStudio](https://github.com/leomoon-studios/leomoon-lightstudio) | Studio lighting rig. | GPL-3.0 | GPL tool. |
| [Camera Shakify](https://github.com/EatTheFuture/camera_shakify) | Handheld camera shake. | GPL-3.0 (code) | GPL tool. |
| [io_scene_psk_psa](https://github.com/DarklightGames/io_scene_psk_psa) | Unreal PSK/PSA formats. | GPL-3.0 | No use for Roblox. |
| [AnimAide](https://github.com/aresdevo/animaide) | Easing and blending keys. | No licence file; the source header names no licence | **Unclear: not allowed** until a licence is found. |
| [Spring Bones](https://github.com/artellblender/springbones) | Spring on bone chains. | None found | **Unclear: not allowed.** Use Wiggle 2 or our own script. |
| [Blender MCP Assembly Skill](https://github.com/ProfRino/Blender-MCP-Assembly-Skill) | Teaches scale, rotation and overlap checks. | None found | **Unclear: not allowed.** Section 4 covers the same checks. |
| [Tripo-Studio-MCP](https://github.com/Tripo-Developer/Tripo-Studio-MCP) | Agent control of Tripo Studio. | None found, and the service is paid | **Not allowed.** |
| Blender Lab MCP (projects.blender.org/lab/blender_mcp) | Blender's own MCP. | Not checked (not on GitHub) | Check before use. |

**Most worth trying, all permissive:** GarmentCode for cloth, Dem Bones and the MIT weight-transfer code for rigs, OpenCV or NumPy for silhouette scoring, and fake-bpy-module for writing scripts. GPL tools are approved as local tools (see above).

## 14. Related repository: Blender-in-html

[ruizitoestudioso-png/Blender-in-html](https://github.com/ruizitoestudioso-png/Blender-in-html), read 7 December 2026 at the creator's request. It is two days old, has 2 stars and was built with Claude and GPT. It holds single-file HTML viewers (WebGL point clouds and glowing line strands, plus a solid view, each with a GLB embedded as base64 and a download button) and two headless Blender 5.3 pipelines: a rigid-bone T. rex walk and a guitar turntable.

**Licence: none.** No licence file, and the lily piece it builds on is credited to an upstream repo that also has none. Under our rules nothing in it may be copied: no code, no GLBs, no textures. The T. rex skeleton's source is not stated. The "Sunskip Armory" props are low-poly generator output and fall short of "stunning" anyway. What we can take is ideas, rebuilt in our own code.

**Ideas worth taking**

1. **A one-file model review page for the creator.** One HTML file with the GLB embedded, drag to orbit, zoom, spin and a lighting toggle, so the creator can inspect a model without Blender or Studio. Build our own with three.js (MIT) or `<model-viewer>` (Apache-2.0), published as a private artifact. It suits approval rounds and the matched before/after boss decimation proofs (two models side by side, one camera). Watch the size: base64 adds about a third, and a single artifact file caps at 32 MiB, so boss models may need a preview-weight GLB. **Built 7 Dec 2026:** `tools/review/make_review_page.py`, documented in [MODEL_REVIEW_PAGE.md](MODEL_REVIEW_PAGE.md).
2. **Rigid-segment rigs from empties at the joints.** When each bone is a separate rigid mesh (skeletons, armour plates, constructs, mechanical bosses), parent the pieces to joint empties instead of skinning. Joints come from each piece's end caps along its main axis. Fit one leg and mirror it with a Kabsch fit so both legs share lengths. This maps cleanly onto Roblox Motor6D rigs and our joint-chain rule: pure rotation, nothing stretches.
3. **A walk built from foot paths and a planar 2-bone IK.** Each foot follows a stance and swing path (about 62% of the cycle on the ground, with heel roll and toe curl). The IK solves hip to knee to ankle every frame with the knee forward. The stride is searched downward until no leg over-reaches. The body bobs twice per cycle and sways; the tail runs a travelling wave, one joint per vertebra. This is a good model for quadruped and dragon gaits, and it keeps planted feet planted as our rule demands.
4. **Blender 5.3 headless render gotcha.** It reports that `render(animation=True)` crashes in background mode on its scenes, so it renders frame by frame and joins the frames with ffmpeg. We run 5.3 headless too, so render turntables and clip previews frame by frame.
5. **The glTF exporter splits animation per object.** It writes one clip per animated object (60 for the T. rex), and most viewers play only one. Merge them into one clip before review. Our Roblox path is FBX, but this matters for any GLB review page.
6. **Turntable lighting for dark, glossy models.** Two tall rim strips in contrasting colours outline dark lacquer; soft key and fill with reduced specular so they don't print squares on gloss; AgX Medium High Contrast; ease-in-out holds and a seamless loop. Use this for review renders of dark bronze bells, black-scaled bosses and polished stone.
7. **Bonsai vocabulary for the Bellwood hero tree.** Its bonsai piece builds fluted bark with shari (stripped deadwood) and jin (dead branch tips), nebari (the surface root flare), cloud-pad foliage, and sway that grows with height. These are useful terms and targets for the bare hero tree and its root grip, built in our own Blender code.
8. **The point-and-line look as a VFX idea only.** Seeded points sampled over parametric surfaces, with short glowing strands and a breathing vertex wobble. In Roblox this would be particles or Beams, perhaps for a spirit form, not mesh art. Low priority.

**Not useful:** its GLBs, its viewer code (no licence), the low-poly armoury, and the photo-to-model guitars (generator output).

## Modelling checklist (from 0xkense1)

Run on every model, before export. Our rules win where they differ.

1. Route: is it a ruler shape (code it) or organic (supplied sculpt, verified CC0/CC-BY/MIT source)? No paid generator without the creator's yes. No Tripo, Mixamo, Studio `generate_mesh` or Creator Store output. Tools only from section 13's allowed list.
2. Reference: orthographic views at one scale, or a camera matched to a perspective reference. True size written down in metres and studs. Blender version recorded.
3. Parts list: every part's size, position and parent in a JSON file, checked before any geometry.
4. Rules fixed: metres, origin at the base centre, forward axis, sub-mesh budget under 18–20k triangles, bevel rule, 2048 maps.
5. One part per script and session. Check render at 768 px beside the reference. Three fix rounds at most, then report.
6. Silhouette score per matched view, 0.85 or better. Keep a round only if it improves.
6a. Depth guide on each plate (median edge offset ≤ 3 px for rho to count) and a relief call per part, checked by eye.
6b. Depth gates at the fitted plate camera (section 3, provisional): rho ≥ 0.75 (< 0.5 fails, between needs a reason per region), zero relief mismatches where the guide calls raised or sunk, zero reversed near/far pairs past the 0.10 margin.
7. Assembly numbers: zero gap to each parent, bounding size against the parts list, triangle count per sub-mesh.
8. Cleanup: transforms applied, merge by distance, loose parts counted, normals consistent, no zero-length normals, no holes, no z-fighting. Hard parts (visors, claws, trims) kept as their own objects. Colours checked against the reference.
9. Thin parts, lettering and long objects built in code.
10. Hard edges bevelled, Weighted Normals applied, all modifiers applied before export.
11. Decimation: never on kits. Boss sculpts only: decimated copy, normal bake with a cage, colour baked as Emit, matched before/after renders.
12. Rigs: parts tagged, joints read off a grid, weights set by rerunnable rules, no smoothing across parts, at most four influences, nothing on the root, pose test with stretch numbers.
13. Clips: one rest pose, joint limits, feet planted, loops closed, numbers checked, exported as NLA strips.
14. Export: re-import into an empty scene and print counts, height (must match the stated size) and clips. For Roblox, a probe cube to catch a rescale, and Zero Influence Bones on if there are sockets.
15. Props in a scene: ray-snap each onto the surface below and list anything moved by more than 1 cm.
16. Report: end every model task with every number measured, beside the check renders.

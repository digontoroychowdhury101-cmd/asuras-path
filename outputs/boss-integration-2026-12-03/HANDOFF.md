# Boss integration, December 2026: handoff

Started 3 December 2026. Creator: "get the boss integrations done and in the game ... move away from the chinese style to more dark fantasy, make sure transitions between phase 1 and 2 are perfect where it applies." Process: `outputs/boss-integration-playbook-2026-11-09/NEXT_BOSS_PROMPT.md`.

## Inputs

- The nine GLBs and the prompt pack come from the branch `boss-inputs-2026-11-05`, through `python3 tools/assets/fetch_boss_inputs.py --apply`: 35 files with matching SHA-256 hashes, written to `work/boss_inputs/`.
- The creator's Drive folder asked for a Google sign-in, so it hasn't been compared against the branch copies.
- Phases (creator's final choice, prompt pack line 9):
  - Shen, Baize (crimson phase 2) and Wu have two phases.
  - Titan and Wyrm have one.
  - The Iron Bull keeps the Twin Sentinels survivor oath.
  - `BossRoster.luau`'s `boss()` helper still gives every boss two phases.

## Survey (M1 step 2)

`python3 tools/blender/boss_import/survey.py` writes `work/boss_import/<stem>/survey.json`. Every GLB is one unrigged sculpt with no skin and no animation, and has 2048 maps.

| Sculpt | Triangles | Meshes of 18k (at least) | Shells | Size (glTF units) |
|---|---|---|---|---|
| Baize phase 1 | 1,000,000 | 56 | 1 | 0.99 × 0.84 × 1.90 |
| Baize phase 2, crimson | 1,000,000 | 56 | 2 | 1.81 × 1.00 × 1.90 |
| Wu phase 1 | 1,000,000 | 56 | 11 | 1.15 × 1.90 × 0.75 |
| Wu phase 2 | 1,000,000 | 56 | 7 | 1.27 × 1.90 × 0.74 |
| Slumbering Titan | 1,000,000 | 56 | 2 | 1.64 × 1.90 × 1.54 |
| Azure Wyrm | 1,000,000 | 56 | 1 | 0.71 × 0.57 × 1.90 |
| Iron Bull | 500,000 | 28 | 2 | 1.39 × 1.91 × 0.92 |

Shen's two 500k sculpts are already integrated (`outputs/grandmaster-shen-2026-11-05/`).

## Gate A turnarounds

Run with `Blender -b --factory-startup --python tools/blender/boss_import/render_source.py -- GLB OUTDIR 700`. The sheets are in `work/boss_import/sheets/<stem>.jpg`, with the concept on the left, then front, three-quarter, side and back.

- **Baize phase 1:** matches the concept: ivory fur, swept horns, three cyan flank eyes and a plumed tail. Two differences:
  - the forehead eye reads cyan in the texture, where the brief asks for red;
  - the mane is golden-white, as the brief says.
- **Baize phase 2, crimson:** needs repair before rigging.
  - The sculpt is mirrored: one tail sweeps out on each side of the body, where the concept has one tail.
  - It has many dorsal spikes, where the brief asks for exactly three prominent blades.
  - The horns are black, where the concept has marble.
  - The texture is flat red and white, with none of phase 1's fur and crystal detail.
  - The brief allows local Blender repair ("detach fused ... repair ... malformed details") but not inventing a new beast.
- **Wu, both phases:** close matches.
  - The staff orb, the star charms (phase 1), the red orbs (phase 2) and the phase-2 halo are separate shells, so they become owned props.
  - The robes are long cloth and will need lattices.
- **Titan:** a close match, and one phase. The stone plates are rigid over the root body, with a pillar on the back.
- **Wyrm:** a close match: charcoal scales, a long neck and tail, and two membrane wings. One phase.
- **Iron Bull:** the silhouette matches, but the texture is flat clay-brown.
  - It has no rusted iron.
  - The eyes, mouth and shield rune don't glow as in the concept.
  - The brief says to use only this GLB, so the fix is a texture and emissive pass, not a new model.

## Parallel work

- **Phase 1→2 transitions** (codex-worker): audit and fixes in the boss services and controllers, with `tools/test_boss_phase_transition.luau`. The report goes to `outputs/research/boss-phase-transitions/AUDIT.md`.
- **Dark-fantasy names** (agy-worker): an inventory of every name, title and voiced line, with three options per boss, in `outputs/research/boss-names/PROPOSAL.md`. IDs stay unchanged. The creator picks the names before any rename.

## Baize phase 2 repair (creator: "Yes, repair it")

`Blender -b --factory-startup --python tools/blender/boss_import/baize_p2_repair.py -- MODE work/boss_import/baize_p2`, where MODE is `preview`, `crest` or `tail`.

- **Tail.** The -X tail is removed: 142,600 faces, found by a flood fill over welded positions inside a measured region. The +X tail was kept, but the creator found it lopsided ("the tail is lopsided and not centred").
  - It is now detached at its root (156,851 faces) and turned 53.7° about that root so its run points straight back.
  - Its root is set into the rump on the midline, sunk by half its radius. Phase 1's tail does the same: it rises from the midline and curls in the side plane.
- **Hip spikes.** The paired haunch spikes are removed: 4,201 faces. From the side they read as a fourth dorsal spine.
- **Caps.** Each cut is capped on its own rim: 4 loops, 359 faces, using the UV of the nearest fur.
  - The rim counts faces per welded edge. The importer splits every UV seam, so the plain `is_boundary` test also matched 304k seam edges. A first fill on those added 84k doubled faces, and that run was discarded.
  - 2 welded edges remain open, a pinhole.
- **Caps, revised.** Each cap is poked twice, relaxed with its rim fixed and domed out along the surface normal, by 0.3 of its radius at the centre.
  - It takes one planar UV patch from the fur nearest its middle, at 0.6 of the local texel density.
  - A flat fill had read as a sliced facet on the haunch, and per-vertex nearest UVs drew streaks.
  - `subdivide_edges` with grid fill destroyed the fan's rim vertices, so the script pokes instead.
- **Result.** 860,804 triangles, in `work/boss_import/baize_p2/Venerable-Baize-Phase-2-Crimson-OneTail.glb`. The sheets are `work/boss_import/sheets/baize_p2_repair.jpg` and `baize_p2_tail_centred.jpg`.
- **Crest.** The `crest` survey shows the crystal over the back is one fused sail of 96,551 faces. It runs from behind the head to mid-back, with the ruff and blades in a single piece.
  - From the side it now reads as three blades: tall forward, large middle and smaller rear. That is the brief's order, and the concept has the same ruff-plus-three-blades layout.
  - From behind it fans into about seven paired points.
  - Reducing it further means resculpting the sail and growing fur under it. That is the creator's decision; the guardian lions are the warning against heavy resculpting.

## Baize phase 2 rig (creator: "fully animated, appendages moving, mouth, etc.")

The crest stays as it is, by the creator's word ("do with the crest whatever you want as long as it looks good"). It is rigid on the spine and chest.

1. **Decimation.** `decimate_study.py` rendered matched cameras at 0.5, 0.3 and 0.2.
   - At 0.5 and 0.3 the face, eyes, fangs and claws look the same as the source. At 0.2 the horns show slight facets.
   - The chosen ratio is 0.3: 860,804 to 258,241 triangles.
   - Sheets: `work/boss_import/sheets/baize_p2_decimate*.jpg`.
2. **Skeleton.** `fit_quadruped.py` (numpy, no Blender) writes `skeleton.json` and overlay views. It has 37 bones:
   - `Root`, `Hips`, `Spine1`-`4`, `Neck1`-`3`, `Head` and `Jaw`.
   - Each forelimb: `L_`/`R_` `Scapula`, `UpperArm`, `Forearm`, `ForePaw` and `ForeToes`.
   - Each hind limb: `Thigh`, `Shin`, `HindPaw` and `HindToes`.
   - `Tail1`-`8`.
   - How it fits:
     - Legs are traced up from each paw at that paw's own height, since the pose is a lunge.
     - The spine is fitted to a quadratic.
     - The tail is the separate piece `centre_tail` left, ordered by hops from where it meets the rump.
   - The sculpt looks about 45° to its left, so the head is off the midline. Its face comes from `baize_p2_landmarks.json`, measured from a front-surface depth map.
3. **Skin.** `rig_quadruped.py` decimates, builds `ARM_VenerableBaizeP2`, weights, splits and renders the pose gate.
   - Weights are a function of position: inverse cube of the distance to each allowed bone, then 60 Laplacian passes over the welded surface, keeping the top four. Seam duplicates therefore weigh alike.
   - The tail piece follows only `Hips` and the tail chain. Left bones never move the right side, and the reverse.
   - The jaw is a flood fill from the chin below the mouth plane, so the upper sabres stay on the skull.
   - The output is 15 chunks of about 17.2k triangles: 12 body and 3 tail. It writes `work/boss_import/baize_p2/rig/VenerableBaizeP2_rig.blend`, `.glb` and `manifest.json`.
4. **Pose gate.** Sheets: `work/boss_import/baize_p2/rig/sheet_*.jpg` (rest, jaw open, jaw shut, extreme) and `sheet_wv.jpg` (weight colours).
   - The jaw opens and shuts cleanly.
   - Legs, spine and tail deform without tears.
   - The first extreme pose turned each neck bone 10-12° about its local Z, which pitched the head into the forepaw. The angles are now halved; re-render on the next run.
   - The bone names differ from RIG_RUNTIME.md's suggestion (`FrontL_Upper` and so on). `skeleton.json` is the contract, and clips must key those names.

## Baize phase 1 rig

The source is `work/boss_inputs/glb/Venerable-Baize-Phase-1-PBR.glb`, 1,000,000 triangles.

- **Decimation.** At 0.5, 0.3 and 0.2 the face, cyan eyes, fangs and claws look the same as the source; 0.2 holds up too. The chosen ratio is 0.3: 300,000 triangles. Sheet: `work/boss_import/sheets/baize_p1_decimate.jpg`.
- **Head.** It is turned about 46° to its left, like phase 2.
  - The landmarks in `baize_p1_landmarks.json` come from the base-colour texture rather than depth: the cyan eyes give the facing, and the red mouth interior gives the mouth. That method suits any boss whose eyes or mouth have their own colour.
- **Tail.** Phase 1's tail is joined to the body, not a separate piece.
  - `fit_quadruped.py` now floods from the rump midline through everything behind the rump, leaving out the hind legs below the hips.
  - `rig_quadruped.py` takes as tail what lies behind `Tail1` and is nearest a tail bone. It lets the rump follow `Tail1`, so the join bends instead of creasing.
- **Result.** 17 chunks of about 17.6k triangles: 14 body and 3 tail.
  - The pose gate passes: the jaw opens and shuts, the raised-paw swipe, spine and tail deform cleanly, and the third eye and horns ride the head.
  - Output: `work/boss_import/baize_p1/rig/`.

## Phase transition Play check, Baize (3 December 2026)

Studio was first synced to HEAD: seven boss scripts were patched, and 34 related scripts already matched. In Play, a temporary server probe script spawned Baize and set its HP to 45%. A client sampler logged every 0.1 s.

- **Timing passes.**
  - The crystal cover closes from 0.12 s.
  - The body swaps to phase 2 at about 0.8 s, under the full cover.
  - The cover opens from 1.0 s and is gone by 1.2 s.
  - Baize is on the CreatureMotion stand-in and the Costume skin fallback, so no clips or score played.
- **Defect, older than this work.** `Bodies.pillars` placed the four frost pillars, and the Meteor Pounce perch, from Y 0. On the summit the arena floor is at Spawn.Y − 3, about 697.
  - Each pounce anchored Baize about 580 studs underground.
  - A phase change mid-pounce cancels the flight and releases the anchor. Baize fell to Y −401 and died 2.6 s into the transition.
- **Fix.** Each pillar now has `Base = boss.Spawn.Y - 3` (0 in the old corridor). `BossArenas` builds the columns on that base, and `perchY` adds it.
  - `test_boss_presentation.luau` checks that the pillars stand on the arena floor.
  - Still to do: a Play re-run, then the same check for Wu.

## Baize bone-clip spike: export (3 December 2026)

Exports are in `work/boss_import/baize_p2/spike/`, from the phase 2 rig blend (left unchanged).

- **Size.** With the three 2048 maps embedded, a GLB holds only about three chunks under Open Cloud's 20 MB file limit.
- **Geometry only.** Without materials, all 15 chunks with the 37-bone skin come to 17.8 MB in one file, `BaizeP2_Rig_Geo.glb`. One Model upload therefore keeps every chunk on one skeleton, and no rejoin is needed.
- **Maps.** They are uploaded once as Images: `T_BaizeP2_diffuse`, `_normal` and `_roughness` (the green channel of glTF's packed map). Metalness (the blue channel) is almost all zero, so it is left at SurfaceAppearance's default.
- **Chunks.** They are spatial cuts, so each one carries several bones. The jaw shares chunk 03 with the left foreleg, and the head spans chunks 00, 02, 04 and 05.
- **Spare test exports.** `BaizeP2_SpikeA.glb` (chunks 00, 02 and 03 with maps, 14.1 MB) and `BaizeP2_SpikeB.glb` (chunks 07 and 12, geometry only, 2.4 MB).
- **Next.**
  1. With the creator's consent, upload the model and the three maps.
  2. Insert the model and give each MeshPart a SurfaceAppearance.
  3. Check that the bones import under their names.
  4. Build a KeyframeSequence on the bone names and register it with `AnimationClipProvider:RegisterAnimationClip` (jaw open, neck turn, foreleg swipe, tail sweep).
  5. Play it through an Animator under an AnimationController, then under a Humanoid.

## Next

1. Get the creator's verdict on the Iron Bull texture pass.
2. Baize: a Studio spike from RIG_RUNTIME.md, with one skinned chunk and a clip keyed on these bone names, played by a Creature actor's Animator. Then author clips (Idle, Walk, Run, Strike, MeteorPounce, FeralClaws, RidgeMaw, Transform, PostureBreak, Death) and bake the decimated detail into the normal maps. Ask the creator before the first push of boss asset files, because the repo is public.
3. Write the boss-agnostic `tools/bootstrap.py` and the `BossProbe`, `boss_preview` and `BossFingerprint` harness (M2).

## Phase transition Play re-run, Baize and Wu (3 December 2026)

Single-client Play on Development, saved as v238. Studio's BossBodies and BossArenas now match 220a95d (hashes 59805422 and 882388984).

- **Baize, phase change from standing.** Phase 2 at about 1.0 s, Recovery until 2.9 s, HP kept (495 of 1100). The first phase 2 pounce rose to the perch at Y 731.7, then landed back on the summit terrain at Y 615.
- **Baize, phase change in mid-pounce** (the case that killed it before the fix). HP was cut while Baize was anchored in the air at Y 648. The flight cancelled, the root unanchored, and Baize dropped onto the terrain at Y 616 alive. It reached phase 2 at 1.0 s.
- **Wu.** Phase 2 at about 0.66 s (reveal 0.55), Recovery until about 2.9 s, HP kept (562 of 1250), no drift on the ravine floor.
- **Not yet tested:** multiplayer.
- **Found: the reserved arena sites are placeholders.** Every boss but Shen is Inactive in the overworld (`Overworld.ReservedArenas`), so no arena, floor or pillars are built and nothing spawns them. The reserved heights do not match the terrain:
  - Baize: Y 700 against summit terrain at about Y 611, so its pounce perch floats about 115 studs above the ground.
  - Wu: Y 0 against ravine terrain at about Y 238, so a probe spawn falls into the void (to Y -406).

  For both tests, the probe moved the body onto the terrain. Before activating any of these bosses:
  1. Set each reserved Center Y to the terrain, or to a built arena slab, three studs under the spawn.
  2. Add a test that each reserved site's floor sits on the terrain.

## Reserved arena heights set to the terrain (3 December 2026)

`Overworld.ReservedArenas` centre Y (which is also the archived boss's spawn) is now heightAt + 4.5 rounded up. The future slab top (Y - 2) therefore sits 0.5 to 1.4 studs above the terrain surface at the centre. A new check in `test_boss_encounters.luau` fails if any site leaves that band.

| Boss | Old Y | New Y | Footprint relief (heightAt) |
|---|---|---|---|
| VenerableBaize | 700 | 614 | 607-625 |
| SovereignWu | 0 | 241 | 230-244 |
| SlumberingTitan | 130 | 170 | 137-172 |
| TwinSentinels | 150 | 182 | 131-206 |
| AzureWyrm | 1300 | 1166 | 1102-1187 |

The footprints are not flat. Activating a site needs a rectangular arena pad, like the barrier arena's, so the slab does not bury its uphill side or float on its downhill side. Twins and Wyrm need it most. verify_all passes.

Studio sync and Play check, Development v241 (single client). Studio's `Overworld.ReservedArenas` block was patched by exact-text match; the landmark loop's GrottoLift edit is untouched. Spawned with no manual move, Baize settled at root Y 615.7 on terrain at 610.9, and Wu at 242.1 on terrain at 238.2. Neither fell.

## Baize bone-clip spike: result (3 December 2026), PASS

With the creator's approval ("Yes"), uploaded to user 3148600636. All four assets are approved. The ledger is `work/boss_import/baize_p2/spike/uploads.json`.

| Asset | ID |
|---|---|
| Model `AsuraBoss_VenerableBaize_P2_Rig` (BaizeP2_Rig_Geo.glb, 17.8 MB) | 114892056678829 |
| Image `T_BaizeP2_diffuse` | 125671719914758 |
| Image `T_BaizeP2_normal` | 113201976133876 |
| Image `T_BaizeP2_roughness` | 122314387946256 |

**Import**
- 15 skinned MeshParts (names come in as `model`, `model.001` and so on, not the chunk names).
- 37 bones, all with their source names, under `RootPart > Root`. The importer added an AnimationController.
- The model inserts as a package.
- Scale came in at 1 m = 1 stud, so the body was about 2 studs long. ScaleTo(7) gives 9.4 x 7.0 x 12.8 studs and scales the bones with it.
- With a SurfaceAppearance on each part (colour, normal and roughness; no metalness), it matches the Blender look: black horns, red eyes, crimson mane and claws. No seams show between pieces.

**Bones**
- Setting `Bone.Transform` opens the jaw, turns the neck, lifts the left foreleg forward and sweeps the tail.
- The skin, horns and mane follow, with no tearing at chunk borders.

**Clip**
- A KeyframeSequence was built on the bone names: a 2 s loop with jaw, neck, a swipe with each foreleg, and a tail sweep each way.
- It was registered with `AnimationClipProvider:RegisterAnimationClip` and played in Play.
- It runs under the AnimationController's Animator, and the client sees the same bone motion once the model is streamed (Persistent).
- It runs the same way under a Humanoid's Animator on a copy; the anchored root stayed still.

**Studio.** The rig is kept at `ServerStorage.BossRigSpikes.BaizeP2_RigSpike`, scaled and with its maps on. It is not wired into BossSkin. Saved Development v244.

**Next**
1. Upload the phase 1 rig the same way (it needs the creator's yes again).
2. Teach BossSkin to use a skinned rig: bones driven by the boss Animator, the root kept as the entity's HumanoidRootPart.
3. Author the clips (Idle, Walk, Run, Strike, MeteorPounce, FeralClaws, RidgeMaw, Transform, PostureBreak, Death) and publish them as Animation assets.
4. Add BossAnimationRules entries for Baize.

Registered clips work in Studio only, so live servers need uploaded animations.

## Baize phase 2 skinned body wired into the fight (3 December 2026)

Phase 2 of the Venerable Baize fight now shows the uploaded crimson rig instead of the block costume. Phase 1 keeps the costume until its own rig is uploaded (that upload still needs the creator's yes).

**Template (Studio only, Development v246).** The template is `ServerStorage.AsuraAssets.AsuraBoss_VenerableBaize_P2`, built from rig model 114892056678829.
- It is scaled 5.5× the 1 m = 1 stud import and rebuilt as a fresh Model, so its scale factor is 1. The roster's 1.5 then gives the in-game size.
- At scale 1 it measures 7.3 wide, 5.5 tall and 9.9 long (tail included).
- The paws are at y = -3 below the root, and the paw midpoint is at z 0.05 (the hull centre).
- Each of the 15 MeshParts carries `AsuraBone=HumanoidRootPart`, `AsuraSkinned="true"`, an `AsuraBind` attachment, and all four maps.
- Metalness uses the existing flat-black map `125081447625785`, checked in Studio by reading its pixels (all 0). Asset `81553928851811` is flat white, so it was not used. No new upload was needed.
- `RootPart` holds the 37 bones and hangs off `model` by one Motor6D. The other 14 Motor6Ds, the AnimationController, InitialPoses and PackageLink were removed.

**Code.**
- `src/shared/CreatureBones.luau` maps the rig's bones to CreatureMotion roles, with weights.
- `src/client/Controllers/BossBones.luau` drives those bones on each client: legs, jaw (negative weight, so it opens downward), neck and head, shoulder sway, and the eight tail links. It rests while `AsuraAuthoredMotion` is set and beyond 260 studs.
- `BossCloth` starts BossBones, and stops polling skins that have no cloth data every frame.
- The test is `tools/test_creature_bones.luau` (108 checks).
- Gameplay is unchanged: hurtboxes, hull, AI and turn rate. Skinned skins already get `AsuraTurnRate` 220.

**Play check, single client (Studio, 3 December 2026).**
- **Spawn:** Baize stood on the Snowfields site at Y 614.6.
- **Phase 1:** `Fallback:Costume`.
- **Transition:** HP was set to 45%. Phase 2 began within 0.9 s with `Template:AsuraBoss_VenerableBaize_P2`: 15 of 15 meshes visible, tagged `AsuraSkinnedBoss`.
- **Bones on the client:** the jaw idles and opens about 28° for PerilousGrab. The tail sweeps and the neck breathes. The legs swing up to 28° at 23.5 studs/s.
- **Footing:** the toes sit within 0.4 studs of the uneven terrain.
- **Screenshots:** in `baize-p2-wired/`. They show no skinning tears.
- **Not covered:** multiplayer.

**Fit gap.** Closed by the refit below.

**Next.**
- Phase 1 rig upload (needs consent).
- Authored clips uploaded as Animation assets.
- Multiplayer check.

## Baize sculpt hitboxes (3 December 2026)

The creator approved the refit ("Yes, refit them"). Phase 2 now fights with a body fitted to the sculpt. Phase 1 keeps the Beast body, which matches its costume.

**Fit.** The fit was measured offline against the rig's 311,774 vertices, in the root's frame at scale 1.
- The Beast capsules held 4% of the vertices.
- The `BaizeSculpt` capsules hold 47%, and 73% lie within 0.3 studs. Fur tips and crest spikes stand clear.
- There are seven capsules: head, trunk, tail plume, two splayed forelegs (x ±2.7) and two hind legs.
- The broad-phase box is 3.5 × 2.55 × 5.4 half-size, and Reach is 6.0.
- The world hull is 3.0 × 1.8 × 7.2, offset (0, -0.4, -1.0). It covers the trunk from muzzle to haunch.

**Code.**
- `BossBodies` gained `Shapes.BaizeSculpt`, `Hulls.BaizeSculpt`, `ByTemplate`, `hullFor` and `clearance`.
- When a skin attaches, `BossSkin.applyBody` swaps the hurt capsules (`CharacterService.ScaleEnemy`) and resizes `AsuraHull` and its weld. It marks the actor `AsuraBody`. A skin without its own body puts the archetype's body back.
- `BossMotion` (lunge stop, pillar perch) and the `AIService` pillar steering read the hull the actor has now.
- At scale 1.5, the lunge stop is 7.4 (was 5.75) and the pillar clearance is 5.9 (was 4.25).
- `tools/test_boss_presentation.luau` checks that the bones lie on their capsules, that the box holds every capsule, the reach, the ground line, the hull, and the wiring.

**Play check, single client (Studio, Development v252).**
- **Phase 1:** hull 3.3 × 2.25 × 7.5, which is Beast × 1.5. No body attribute is set.
- **Phase 2 at 45% HP:** `AsuraBody = BaizeSculpt`. The hull is 4.5 × 2.7 × 10.8 with weld offset (0, -0.6, -1.5). The server profile holds 7 capsules scaled ×1.5, a box of 5.25 × 3.83 × 8.1 and reach 9.
- **AI:** it walked in from 24 studs and ran Startup, Active and Recovery cycles.
- **Not covered:** multiplayer.
- **Studio sync:** Studio's AIService is still the pre-M2-03 copy, so only the steering line was patched there.

**Walk-in spacing.** Settled in the next section.

**Next.**
- Phase 1 rig upload (needs consent).
- Authored clips.
- Multiplayer check.

## Baize walk-in spacing (3 December 2026)

The creator said to "decide based on player experience and aesthetics". The decision: a beast that fights with its own jaws and claws stands with its muzzle 1.5 studs short of the player's root, about half a stud clear of the chest. Its claws reach 2.5 studs past the muzzle. The beast reads as close and threatening, its head never sinks into the player, and its strikes land at the face the player sees.

**Rule (`BossBodies.bodyFight`).**
- The front is the furthest capsule surface ahead of the root.
- Standoff = front + `MuzzleGap` (1.5).
- ReachBonus = front + `ClawReach` (2.5) − the weapon's first light reach, capped at 8.
- It applies only to Unarmed bosses, so today only Baize. A boss holding a weapon (the Azure Wyrm's guandao) keeps its weapon's reach and spacing, because a bonus would let hits land past the visible blade.
- It follows the body worn now (`shapeFor`), so the phase 2 sculpt stands further off than the costume.

**Code.**
- `AIService.fitBody` sets the bonus before both reach reads, and `closeIn` stops at the larger of reach × 0.6 and the standoff.
- `BossMotion.bodyStop` lands lunges and pounces at least at the standoff.
- `test_boss_presentation` section 3c checks the following, for both bodies:
  - every Unarmed move reaches past the player's root from the standoff;
  - the AI swings from where it stops;
  - the bonus stays within the cap.

| Body (scale 1.5) | Front | Old stop | New stop | Claw reach |
|---|---|---|---|---|
| Beast costume (phase 1) | 5.1 | 2.4 | 6.6 | 7.6 |
| Baize sculpt (phase 2) | 7.6 | 2.4 | 9.1 | 10.1 |

**Play check, single client (Studio, Development v253).** The player was held still on the arena floor.
- **Phase 1:** Baize stopped at 6.6 and landed 13 hits in 20 s.
- **Phase 2:** it stopped at 8.7 to 9.1 and landed 16 hits in 24 s.
- **Side view:** the muzzle stops just short of the player's chest with no clipping (`baize-spacing/play_phase2_walkin_side.jpg`).
- **Not covered:** multiplayer, and players moving freely.
- **Studio sync:** Studio's BossBodies and BossMotion match the repo. Studio's AIService is still pre-M2-03, so it got anchored edits only.

**Next.**
- Phase 1 rig upload (needs consent).
- Authored clips.
- Multiplayer check.

## Boss health by fighter count (3 December 2026)

Creator rule: a boss gains 20% health for every party member fighting it. Read as base × (1 + 0.2 × (fighters − 1)): a solo fight is unchanged, two fighters face ×1.2, three ×1.4. Fighters are the living players sealed in with the boss (the fight roster, `agent.Allowed`), counted up to 8. Anyone who falls or leaves drops the count at the next safe moment.

| Fighters | Health | Posture | Iron Ox (1600 / 460) |
| --- | --- | --- | --- |
| 1 | ×1.0 | ×1.0 | 1600 / 460 |
| 2 | ×1.2 | ×1.08 | 1920 / 496.8 |
| 3 | ×1.4 | ×1.16 | 2240 / 533.6 |

- Posture rises by 0.4 of the health rise, close to the share the mob table already used, so a larger fight still breaks the boss's stance at a similar pace per player.
- Mobs keep their own table (×1.0 / 1.6 / 2.1 by the largest party in 40 studs). Only bosses changed.
- The combat packet stored health in fortieths of a point, which capped any fighter at 1638 HP. That cap held Iron Ox, Azure Wyrm and the Titan near ×1.02 whatever the party size. The packet now stores sixteenths (ceiling 4095.9, packet version 6), so the rise is applied in full.
- The "Sized for N" tag over the boss now shows the real count, above 3 included.
- Code: `PartyScaling.applyBoss` and `bossSize`; AIService `updatePartyScale` and `applyPhase`; `CombatRules` HP_SCALE. Tests: `tools/test_party_scaling.luau` (134 checks).
- Studio, single client (expansion loop, Development v276 synced to 90be5f2, 4 December): Iron Ox reads 1600 alone and 2240 with three fighters (x1.4), and the 74-byte packet v6 round-trips.
- Studio, multiplayer (two real local clients, Development v276, 4 December; nothing saved): 9 of 9 checks pass. Shen, spawned with both players as the roster, goes from 900 / 240 to 1080 / 259.2 with `AsuraSizedFor` 2. Both clients read his MaxHealth as 1080 and show "Sized for 2" over him from 15 studs. When one player is felled, Shen returns to 900 / 240 within 0.05 s, and the other client then reads 900.
  - Evidence type: a seeded diagnostic, not a played fight. The harness is `tools/qa/BossScaleMultiClient.server.luau` and `.client.luau`. It is unmapped and runs from memory through `StudioTestService:ExecuteMultiplayerTestAsync(2)`.
  - The lake has no floor until the relic wake. In runs 2 and 3 Shen fell to y −408 and was KO for the whole window, and the ground guard returned both players to an altar. The probe now sets Shen on written ground beside them, anchored and under the combat lock. The attack-timing guards on the rescale (no change mid-swing) are therefore covered by the unit tests, not by this run.

## Slumbering Titan rig (3 December 2026)

The creator's word: import the bosses the way Shen was done, the Slumbering Titan first. The Titan is one sculpt (1,000,000 triangles, unrigged), so it fights in one phase.

1. **Decimation.** `decimate_study.py` rendered matched cameras at 0.5, 0.3 and 0.2, with close-ups on both hands and the face (`STUDY_FOCUS`, since the hands hang further forward than the head).
   - At 0.3 the fingers, face mask and chipped slab edges match the source. At 0.2 the antler tips thin and dark specks show on the foot stones and the ankle cuff.
   - The rig uses 0.28 (280k triangles), one step under 0.3, so the geometry-only upload fits Open Cloud's 20 MB limit. Weights as floats take 5.9 MB of it.
   - Sheets: `titan-rig/decimate_*.jpg`.
2. **Skeleton.** `grid_views.py` renders exact orthographic views. Joint seeds were read from them into `tools/blender/boss_import/titan_landmarks.json`.
   - `fit_colossus.py` traces each leg up from the ground and each arm up from the fingertips, and snaps the joints to the traced centreline. A snap over 0.12 is refused: the right elbow kept its seed.
   - 28 bones: `Root`, `Hips`, `Spine1`-`3`, `Chest`, `Neck`, `Head`, `Antler`, `Column`, and for each side `Clavicle`, `UpperArm`, `Forearm`, `Hand`, `Fingers`, `Thigh`, `Shin`, `Foot`, `Toes`.
   - Frame: glTF +X is the Titan's left. Overlays: `titan-rig/skeleton_*.jpg`.
3. **Skin.** `rig_colossus.py`.
   - **Weights.** Inverse cube of the distance to each bone, then 60 surface smoothing passes, at most four influences.
   - **Surface regions.** The hand hangs by the knee and the arm lies against the back boulder, so straight-line distance pulled the wrong limb. Each vertex now takes the bone it reaches first across the welded surface, and blends only with that bone's parent and children. The leg and back streaks of the first run are gone.
   - **Stone.** Stone is told from root by the base-colour map: grey or light is stone, 30% of the surface. The map's pixels are used as stored (sRGB); converting them again first marked 97% as stone.
   - **Slabs.** Each slab of 40 or more vertices moves rigidly per bone, with a three-pass blend at its seams, so plates crack apart instead of stretching. The column and antler follow their own bone whole.
   - **Output.** 16 chunks of 17.5k triangles or fewer on `ARM_SlumberingTitan` (`work/boss_import/titan/rig/`).
4. **Pose gate.** Sheet: `titan-rig/pose_gate_rest_reach_stomp_crouch_grab.jpg`, with class colours in `titan-rig/stone_root_classes.jpg`.
   - Stomp, crouch, head turn and the finger grab deform without tears.
   - A 65° overhead reach still stretches the root fibres at the left armpit. In-game motion stays well inside that: the arms swing up to 22° walking and lift 50° from the collarbone for the stomp.
5. **Upload files.** `export_upload.py` writes `work/boss_import/titan/upload/`: `SlumberingTitan_Rig_Geo.glb` plus `T_SlumberingTitan_diffuse`, `_normal` and `_roughness` (2048). The upload needs the creator's yes.

**Code ready for the template** (inert until `ServerStorage.AsuraAssets.AsuraBoss_SlumberingTitan_P1` exists):
- `BossRoster`: the Titan fights one phase, so the KO ends it.
- `CreatureBones` gives `AsuraBoss_SlumberingTitan_P1` a biped map:
  - Each arm swings with the opposite leg, and the knees fold back.
  - Both collarbones lift on the stomp (Shockwave) and the ritual, using the new CreatureMotion role `Slam`.
  - The fingers close on CryptHand, and the neck, spine and back column breathe.
- `BossBodies.TitanSculpt` holds the hurt capsules fitted to the sculpt: 57% of vertices inside, 88% within 0.3 studs. The legs keep `LeftLeg`/`RightLeg`, so the Ankles visceral target still works. It has no hull, because the Colossus never had one.
- `BossSkin`: a template with `AsuraOwnsWeapon=true` hides the costume weapon and held weapon, because the Titan's fists are its weapon.

**Template plan** (as Baize P2): 3.2 studs per sculpt unit at scale 1, so it stands about 6 studs tall and the roster's 3 makes it 18. Feet at y = -3, facing -Z, the root over the pelvis.

## Slumbering Titan in the game (3 December 2026)

The creator's word: "Fix eveyrthing first, ensure that the boss model looks high tier and ensure that there is no phasing. Then upload", and "Unarmed (Recommended)".

1. **Before upload** (commit d9e7583):
   - `phase_check.py` posed the rig 34 times: eight walk phases, each attack standing and at every walk phase, the breath and the kneel. It found no new intersection between body regions. The largest gap at a chunk seam is 1.4e-05, and the furthest a posed fist reaches in front is 3.55 studs (`titan-rig/phase_check.json`, `phase_sweep_*.jpg`).
   - `bake_normals.py` baked the 1M sculpt into the 280k rig's normal map. The `titan-rig/beauty_*_source_decimated_baked.jpg` strips compare source, decimated and baked at the same cameras for the face, head, stone, both fists and the whole body.
2. **Upload** (Open Cloud, Development universe):
   - Model 101807583124820.
   - Diffuse 82798624493592, normal 87454507777764, roughness 119171874822428, metalness 125081447625785.
3. **Template.** `ServerStorage.AsuraAssets.AsuraBoss_SlumberingTitan_P1` is saved in the Development place (version 263). Every MeshPart's `AsuraBind` sits 0.17 studs lower at scale 1 (`AsuraSoleDrop = 0.17`), 0.51 at the fight's scale 3. Without that drop the soles stood 0.58 studs above the floor; with it they stand 0.08 above.
4. **Probe method.** `execute_luau` keeps its own module cache, so a boss spawned through `require` there lives in shadow state, and the skin looks as if it never attached. Run the checks through a temporary server Script and a BindableFunction in Play instead, and read bones at RenderStepped after clicking past the title screen (BossBones rests beyond 260 studs from the camera).
5. **Play results** (single client, Development place, reserved site at (-9300, 177, -2000)):
   - The skin attaches through the normal spawn path. The bones animate on walk, stomp, grab and breath.
   - The fists never enter the player. The closest finger bone came within 6.3 to 7.4 studs of the player's capsule. The Titan stands off at 11.4 to 12.1 studs (target 12.15).
   - The kneel does not sink the body, and the deathblow reaches it (3.86 studs, limit 5).
   - Screenshots: `titan-play/play_fight_front.jpg`, `play_fight_side_fist_clear.jpg`, `play_kneel_cue.jpg`.
6. **Fixes from Play:**
   - **Hull.** The trunk-only hull left the right fist 0.25 studs and the back stones 0.27 studs outside it, so a wall could take a fist. `BossBodies.TitanSculpt` now covers the standing body above the knees, the fists and the back stones included: 15.75 × 7.8 × 15.15 studs at scale 3.
   - **Lunge into a wall.** A lunge is an anchored flight, so nothing stopped it. A Titan lunging at a player behind a wall ended 2.86 studs inside the wall. `BossMotion.wallStop` now sweeps the hull along the lunge (a Blockcast that ignores bodies and characters and only hits collidable parts) and ends the lunge 0.5 studs short of the first hit.
   - **Lunge landing height.** The lunge also landed at the player's root height, which sank the scale-3 Titan's legs about 10 studs into the floor. It now lands standing on the ground.
   - Re-test against a test wall: the hull stays 0.50 studs clear of the wall face, the deepest bone stays 2.55 studs short, no toe goes below the terrain, and the root holds at y 173.7 through the lunge.
   - Tests: boss presentation 330/0, boss encounters 327/0, creature bones 177/0, boss allowed 24/0, hazard cancel 53/0, Twins monastery 46/0.

**Not covered yet:**
- Multiplayer.
- A real arena's walls and pillars. The Titan's site is reserved and inactive: nothing spawns the Titan in normal play, and no arena is built there. The wall test used a temporary wall.
- The wall stop changes every hull body's lunge: Beast, Dragon, Baize and Colossus. Their lunges should be watched once in Play.
- While walking, a toe dips about 0.22 studs at the forward swing.

## Lunges after the wall stop (4 December 2026)

The question was whether Shen, Zhao, the Ox and the Titan still lunge and charge the same distance in open ground. Baize uses Pillar, Wu Teleport and the Wyrm Aerial, so the wall stop never runs for them. The Twins are Zhao and the Ox.

- **Offline** (`tools/test_boss_runtime.py`, 50 checks):
  - Shen and the Twins: no hull, so no sweep is cast, and each lands exactly on its mark.
  - The scale-3 Titan in open ground: one sweep of the 15.75 × 7.8 × 15.15 hull. The flat gap to the mark is under 0.01 studs, and he lands standing on the ground.
  - A wall 10 studs out stops him at 9.5 on the flight line.
  - With no ground under the mark, he keeps his height.
- **Studio** (single client, Play, Development place, through a temporary probe Script):

  | Boss | Flat distance | Wanted | Note |
  |---|---|---|---|
  | Shen | 50.99 | 50.99 | |
  | Zhao | 50.99 | 50.99 | Drops 3-9 studs after the flight, as before (no hull) |
  | The Ox | 50.99 | 50.99 | Drops 3-9 studs after the flight, as before (no hull) |
  | Titan, meadow site | 84.85 and 77.78 | 84.85 and 77.78 | Landed root 9.58 above the ground (stand height 9.60); lowest root in flight 8.05 and 9.60 |

## The Titan's arena moves underground (4 December 2026)

The creator, about the site: "The slumbering titan does not match his environment."

Then: "it should be an arena-style battle, thinking of some massive underground ruined temple/cave like structure … the way the slumbering titan activates or wakes up is by the player mistakenly thinking he is good."

- **Brief, wake design and Baize contrast:** `titan-underhall/BRIEF.md`.
- **Site:** under the deep Bellwood shelf, (-3950, 246, -3500).
- **The wake:** the pilgrims' "Sleeping Elder" and an empty cracked clay bowl the player chooses to fill with water from the drip pool. It costs nothing, so a player with 0 Essence is never locked out. He rises and says "The bowls are set." The line never says "Seventh"; only Shen does.
- **Agy audit (`titan-underhall/AUDIT.md`), applied to the brief:**
  - The ceiling is 60-68 and the pillars 46-54, to suit the real 20-stud rig.
  - The dais and the bowl sit inside the ring. His pillar shard is offset east, with one chain.
  - Debris is outside the ring, and the entry is a wall gallery from an east tunnel into the south vestibule.
  - The four ring pillars are to be registered in `BossBodies.pillars` for the Colossus.
  - Lighting has at most three shadow-casting lights and 12 studs of Terrain shell. The kit uses shared tiling materials.
  - Orchestrator decision, creator may overrule. The audit's claim that phase 2 isn't crimson was wrong: the supplied sculpt is crimson.
- **Blockout:** `tools/blender/landmarks/titan_underhall.py`, now at v2; renders are in `titan-underhall/blockout/*.jpg`.
- **Concept images and audit:** `titan-underhall/inspiration/*.jpg` (Codex, gpt-image) and `titan-underhall/AUDIT.md`.
- **Not built yet:** the kit pieces, the terrain void, the placement, the wake prompt and the seated pose. Item 2 (pillars and walls in a real arena) waits for this hall.

## Titan with two players (4 December 2026), recorded apart from the single-client results

Run: `tools/qa/BossScaleMultiClient.*` with `ReplicatedStorage.BossScaleQA_Boss = "SlumberingTitan"`, launched with `StudioTestService:ExecuteMultiplayerTestAsync(2, {})` on the Development place. The harness was injected in memory and removed afterwards; nothing was saved.

Rule: health = base × (1 + 0.2 × (fighters − 1)), and posture rises by 0.4 of that rise.

Result: **9 of 9 PASS.**

| Check | Result |
|---|---|
| Two real clients | Booted |
| Spawn roster | The Titan spawned with both players |
| Two fighters, server | Health 1920 (1600 × 1.2); posture 414.72 (384 × 1.08); `AsuraSizedFor` 2 |
| Two fighters, clients | Both see MaxHealth 1920 and the "Sized for 2" label |
| Player A KO (seeded damage) | Back to 1600 and 384 within 0.27 s; player B alive |

Note: after the drop, client B's label still read "Sized for 2" while its MaxHealth showed 1600, at label transparency 0.15. The report came within 0.4 s of the drop. That is inside `PartyScaleTag.luau` lines 96-106, where the label keeps its text while it fades and is then destroyed, so this is the designed fade, not a stale label. The harness now waits 0.6 s before that report; the next two-player sweep (O-03) should find the label gone.

Terrain generation took 350 s with three Studio windows open.

## Baize phase 1 in the game (4 December 2026)

The creator approved the upload ("Yes."), relayed by the orchestrator. Uploaded to user 3148600636; all four assets are approved. The ledger is `work/boss_import/baize_p1/upload/uploads.json` (local only; `work/` is ignored).

| Asset | ID |
|---|---|
| Model `VenerableBaizeP1_Rig_Geo.glb` (19.8 MB, 17 chunks of about 17.6k triangles, 37 bones) | 112369283687288 |
| Image `T_VenerableBaizeP1_diffuse` | 94199861667996 |
| Image `T_VenerableBaizeP1_normal` (baked from the 1M sculpt) | 110180991341930 |
| Image `T_VenerableBaizeP1_roughness` | 121533797281513 |
| Metalness: the existing flat-black map | 125081447625785 |

**Normal bake.** The 1,000,000-triangle sculpt was baked onto the 300,000-triangle rig at 2048, tangent space, in Cycles. In the matched before and after renders, the face, eyes, fangs, claws, tail and mane read the same, and the bake brings back the skin wrinkles the decimation flattened. Sheet: `work/boss_import/sheets/baize_p1_bake.jpg`.

**Template.** `ServerStorage.AsuraAssets.AsuraBoss_VenerableBaize_P1` was built by `tools/qa/BuildBossTemplate.luau` (Codex) at scale 5.5. It matches the phase 2 template bone for bone:
- 17 MeshParts, each with `AsuraBone = HumanoidRootPart`, `AsuraSkinned = "true"`, an `AsuraBind` and a SurfaceAppearance with all four maps;
- one Motor6D, and 37 bones under `RootPart`;
- the head toward -Z, the paws at y -3, and a size of 5.46 x 4.64 x 10.45 studs at scale 1.

`BossTemplateCheck` does not apply: its R15 limb checks are for upright humanoids.

**Studio sync.** Studio's BossBodies (it was at 7a5d4d7) and CreatureBones (at d9e7583) were replaced with HEAD, and both hashes were checked. The change only adds: `BaizeP1Sculpt`, the P1 template's body and bone map, and `chargeStop`.

**Play check, single client (Studio).**
- **Phase 1:** `Template:AsuraBoss_VenerableBaize_P1`, `AsuraBody = BaizeP1Sculpt`. The hull is 4.2 x 2.7 x 9.5 at scale 1.5, and all 17 meshes are visible.
- **Walk-in:** Baize holds at 7.1 to 7.3 studs from the held player. The P1 body's standoff is 7.29.
  - Twice in 20 s he pounced to the perch at Y 645.7 and came back.
- **Phase change:** HP was set to 45%. Phase 2 came in 0.8 s: `Template:..._P2`, `BaizeSculpt`, hull 4.5 x 2.7 x 10.8, 15 meshes. HP was kept (495 of 1100).
- **Bones on the client:** over 3 s the jaw moved 5.4°, the tail 14.2°, the neck 7.3° and the spine 4.2°. The legs rest while he stands.
  - Bones only move once the player is past the title screen. Before that, the camera is 16,800 studs away, outside BossBones' 260-stud range.
- **Screenshot:** `baize-p1-wired/play_p1_single.jpg`. Ivory fur, the cyan eyes, mane, claws and the plumed tail render with no skinning tears.
- **Open:** the perch pillars stand on the old summit site. Their base (Y 611) is 8.8 studs under the ground at the perch, so the perch is 26 studs up. This is waiting on the Frostmere shrine move.

**Play check, two players (recorded apart).** This run used `tools/qa/BossScaleMultiClient.*` with `BossScaleQA_Boss = "VenerableBaize"`, injected in memory and removed before the save.

Result: **10 of 10 PASS.**
- Health scaled to 1320 (1100 × 1.2) and posture to 285.12.
- Each client sees `Template:AsuraBoss_VenerableBaize_P1`, 17 meshes shown, `BaizeP1Sculpt`, MaxHealth 1320 and "Sized for 2".
- When player A was knocked out, Baize went back to 1100 and 264 within 0.05 s.

The client report now carries the skin status, template, meshes shown and body.

**Saved** to Development as version 303. Nothing was published.

**Next.**
- Authored clips, uploaded as Animation assets.
- Re-fit the frost pillars and perch when the landmark loop sends the shrine site.
- Activating Baize in the overworld has no owner yet.

## Titan Underhall kit, pieces 1 and 2 (4 December 2026)

**Pillars** (`tools/blender/landmarks/titan_underhall_pillars.py`). Each pillar is 50 studs tall: an 11 x 11 plinth, seven drums settled off true, a cushion capital, and one carved band of seven bowls on the third drum.
- **Standing:** 5,230 LOW tris.
- **Snapped:** 3,406 stone and 940 iron. The fourth drum is sheared across with a hard arris and a stepped ledge, and two spalls lie on the floor. An iron collar and a stub of chain sit on the second drum.
- **Fallen:** 5,652. A sheared stump, the drums turned on the floor, and the capital farthest out, on its side, with one abacus corner broken off.
- **Bake:** each is baked onto Poly Haven `rock_04` (CC0, already credited) at 2048. `medieval_blocks_03` was tried first and dropped, because its block grid made the monolithic drums look brick-clad.
- **Deviation from the brief:** each variant has one baked 2048 set, shared by every instance of it, instead of one tiling set across the kit.
- **Collision:** primitive Box and Cylinder colliders are listed in the manifest (piece space, Z up).

**Upload** (creator's yes, relayed by the orchestrator). The maps were embedded with `vesp_embed`, at 5.4 to 6.8 MB per file. A pilot went first. All three are **Approved**:

| Piece | Model asset |
|---|---|
| Underhall_PillarStanding | 116984133360786 |
| Underhall_PillarSnapped | 100356586041561 |
| Underhall_PillarFallen | 104205401341602 |

The ledger is `work/titan_underhall_upload/uploads.json`. **Registered (4 Dec):** the readback read all four models (six sub-meshes). Only the Underhall entries were merged into `assets/LANDMARK_KIT_UPLOADED.json`, and `titan_underhall_kit` was added to the `kit_registry.py` landmark pack list and its test fixtures, so `LandmarkKitRegistry` carries all four pieces.

**Registry caveat:** `kit_registry.py landmark` on the live tree now refuses 357 `Bellwood_ColossalTemple__*` subs. The colossal manifest was rewritten for the v21 temple, with v20 kept as `manifest.v20.json`, while the committed registry still holds v20. The module was therefore generated in a temp root with the v20 manifest. Its diff against HEAD is only the four Underhall pieces. Whoever lands v21 regenerates against its own manifest.

**Dais** (`tools/blender/landmarks/titan_underhall_dais.py`). It is 44 x 28 x 4 in three steps.
- **Steps:** a riser course set back under oversailing tread slabs, so each step throws a shadow line.
- **Wear:** the back and sides have heaved: slabs lifted, risers shoved out, and one tread cracked in two. The front flight has held.
- **Seat:** a chamfered monolith, worn hollow on top.
- **Riser carving:** seven bowls on the top riser.
- **Iron:** two leaded staples with chain stubs.
- **Status:** clay passed at 8,792 stone and 1,160 iron tris.
- **Bake:** the first GPU bake crashed the AMD HIP driver (0xC0000005) at 561k HIGH tris. The HIGH is now subdivided to 0.42 studs (272k), and `VESP_CYCLES_CPU=1` forced a CPU bake, which passed on `rock_04` and `metal_plate_02` at 2048.
- **Upload:** embedded at 10.8 MB, one file, no split. **Approved** as model asset **107032331960377** (same ledger). Read back and registered with the pillars.

**Sealing pillar** (`tools/blender/landmarks/titan_underhall_sealing.py`, `UHS_MODE=clay|bake`). It is 36.6 tall, the sleeve is radius 6, and the footing is radius 7.6.
- **Story:** a jade core sleeved in coursed granite. The binding staple was driven into the jade, the core split along it, and the sleeve burst open course by course on the side facing the dais. The opening, staple and chain face **-Y**, so the layout yaws the pillar toward the Titan.
- **Pieces:** the two jade halves are hewn octagonal and lean apart, with stepped fracture tops at 33.4 and 36.6. The staple plate and eye carry four heavy links (2.4-stud links) falling 22 degrees toward his back. The full taut run is placed in Roblox. There are three fallen sleeve blocks and two jade flakes.
- **Tris:** LOW Stone 6,854, Jade 1,340 and Iron 840 (9,034 total, under the 15k hero budget). HIGH is 272k, baked on CPU.
- **Bake:** Stone on `rock_04` with ashlar joints carved into the HIGH. Jade on `dark_rock` tinted to the brief's jade: the first bake measured (92,146,98), the re-bake (86,156,116), against a target of (88,160,128). Iron on `metal_plate_02`.
- **Crack glow:** not baked. A shadowless light and a thin Neon strip go in at placement.
- **Normals:** clay pass 2 found the open sleeve grid inside-out (1,667 faces inward). Cycles renders backfaces, but Roblox would cull them. The grid now orients from its own reference face. A probe shows the outer faces outward, the inner faces toward the axis and the cap up. The uploaded Snapped pillar's fracture face was probed too: 226 faces up, 1 down.
- **Upload:** embedded at 14.5 MB, one file. **Approved** as model asset **87384250307730**. It was read back (three sub-meshes) and registered after v21 landed (376fe6b), so `kit_registry.py landmark` now runs on the live tree. `LandmarkKitRegistry` holds all five Underhall pieces.
- **Sheets:** `titan-underhall/kit/Underhall_SealingPillar_clay_sheet.jpg` and `Underhall_SealingPillar_bake_sheet.jpg`.

**Site.** The hall floor is at **Y 152** (agy-worker, `titan-underhall/SITE_HEIGHTS.md`). The lowest surface over the 240 x 240 footprint is 237.46, which leaves 17.5 studs of rock over a 68-stud nave ceiling. The placement findings are in `titan-underhall/PLACEMENT_AUDIT.md`. Its B4 is fixed: `LandmarkWorld.boreFloorAt` returns nil for a landmark with no `Tunnel`.

**Review sheets:** `titan-underhall/kit/Underhall_Pillars_clay_sheet.jpg`, `Underhall_Pillars_baked_sheet.jpg` and `Underhall_Dais_bake_sheet.jpg`.

**Cave shell and sinkhole lip (uploaded 4 Dec).** Built by `titan_underhall_shell.py` and `titan_underhall_lip.py` (ddc85e0). Each was embedded as one file under 12 MB with no split, and uploaded in three batches: bases, mirrors and lip. All nine are **Approved**:

| Piece | Model asset |
|---|---|
| Underhall_ShellWall | 97135998935130 |
| Underhall_ShellWall_M | 126561112129368 |
| Underhall_ShellHaunch | 133708998510768 |
| Underhall_ShellHaunch_M | 124847525660321 |
| Underhall_ShellCeiling | 79029147545903 |
| Underhall_ShellCeiling_MX | 98993722467683 |
| Underhall_ShellCeiling_MY | 95110407246374 |
| Underhall_ShellCeiling_MXY | 84231400458186 |
| Underhall_SinkholeLip | 70374112583081 |

- **Registered:** the readback read all nine (14 sub-meshes), and they were merged into `assets/LANDMARK_KIT_UPLOADED.json` by `work/titan_underhall_upload/prep_new_pieces.mjs`. `LandmarkKitRegistry` now holds 1,125 sub-meshes in 38 pieces. `test_underhall_kit.py` reports 0 pending.
- **Shared maps:** Roblox deduplicated the mirrors' Color, Normal and Roughness maps onto the base piece's IDs. Only the ceiling Roots MetalnessMap came back as a second ID, one shared by all three ceiling mirrors.
- **Placement:** follows `titan-underhall/shell_layout.json` (70 instances). The lip's `barrier` is an invisible anchored Cylinder over the oculus (local Z 95.5, size 7 x 52 x 52).

## Baize in the Frostmere court, and the lost templates (4 to 5 December 2026)

**Why the templates kept vanishing.** `rojo serve` (7.7.1) runs beside Studio, and the Rojo plugin is connected. `ServerStorage.AsuraAssets` is mapped by `$path` to an rbxmx, so `ignoreUnknownInstances` defaulted to false. Each time the plugin reconnected, it deleted every AsuraAssets child the project does not list, including the three Studio-only boss templates. That is why the window that opened at v306 already lacked them, and why they were gone again after Studio closed at 23:36. The loss came from the sync, not from one particular save.
- **Fix:** `default.project.json` now sets `"$ignoreUnknownInstances": true` on AsuraAssets. Mapped children still sync, and the place still builds (400 mapped sources).
- **Rebuilt:** all three templates, with `tools/qa/BuildBossTemplate.luau`, from rigs 112369283687288, 114892056678829 and 101807583124820. Baize P1 has 17 meshes and 37 bones; P2 has 15 and 37; Titan P1 has 16 and 28.
- **Every session, before Save to Roblox:** run `tools/qa/PreSaveAssetCheck.luau` in Edit.
- **Rojo also pushes uncommitted working-tree edits into Studio.** In this run, an unfinished `BiomeDressing` stopped the server from booting ("no look for LowerJawTeeth"). Before a Play check or a save, sync Studio to HEAD (`tools/qa/studio_sync.py`), then confirm with `--dry-run` that 0 scripts differ.

**Perches on air.** BossArenas builds no FrostPillars for an inactive boss, yet Baize pounced to the perches of all four unbuilt pillars and held at Y 409.7. The fix is in `BossMotion` (0830122): a Pillar pounce needs a built column, found by a raycast at its top. Where none stands, the pounce becomes an Aerial leap that lands short of the mark.

**Play check, single client (Studio, scripts at HEAD).**
- **Spawn:** court floor at terrain Y 375, with no columns built (each pillar spot hits Terrain at 375). Baize spawned at (-2000, 378, -4720) with MaxHP 1100.
- **Pounces:** over 90 s, Baize pounced 7 times; all were Pillar moves, now Aerial. Each peaked at Y 407.5 to 407.8 over his own spot, 33 studs from the centre. None went to a pillar spot (±60, ±50), so he never held on air.
  - The player was held 7 studs away, inside his stop distance, so each leap rose and came down in place.
- **Phase change:** HP set to 45%. Phase 2 came in 0.91 s: `Template:AsuraBoss_VenerableBaize_P2` and `BaizeSculpt`, with HP kept (495 of 1100). The client sees 15 skinned meshes and 37 bones.

**Play check, two players (recorded apart).** This used `tools/qa/BossScaleMultiClient.*` with `BossScaleQA_Boss = "VenerableBaize"`, injected in memory and removed afterwards. Both players were held in the court at Y 380.
- **Run 1 failed in the harness, not in the game.** Terrain generation took 437 s, and afterwards a player entity was nil. The harness now waits up to 60 s for both bodies before holding them.
- **Run 2: PASS, 9 of 9.**
  - Health scaled to 1320 (1100 x 1.2) and posture to 285.12.
  - Both clients see `Template:AsuraBoss_VenerableBaize_P1`, 17 meshes shown, `BaizeP1Sculpt`, MaxHealth 1320 and "Sized for 2".
  - When A was knocked out, Baize went back to 1100 and 264 in 0.11 s.

**Underhall shell preview (Studio, Edit, 5 December 2026).** All 70 layout instances were placed by `VesperholdKit.place` at the hall origin (-3950, 152, -3500): 92 MeshParts, none failed. The preview was removed before the save.
- **Walls, haunches and ceiling** join into one stratified rock vault, with root strands hanging from the haunches and ceiling. See `titan-underhall/kit/Underhall_shell_studio_nave.jpg`.
- **The oculus lip** reads as a rock ring with roots through the opening (`Underhall_shell_studio_oculus.jpg`).
- **Fit gap to fix:** the layout leaves out four ceiling tiles (x 0 and -43 at z 40 and 80; about 86 x 80 studs), but the lip covers only about a 52-stud disc. Sky showed past the ring in Edit; in the game it would be terrain rock. Before the runtime build, either fill the corners with ceiling mirror tiles or leave out fewer tiles.
- **The Play view was not checked.** The title rig keeps the client camera and streaming at the title field, so a Play capture of the hall needs the player past Begin Journey.

**Saved** to Development as **version 358**, with scripts at cc08243 (0 differing), `PreSaveAssetCheck` PASS (49 checks) and no StylAnimator. Nothing was published.

## Azure Wyrm rig (5 December 2026)

Skarn, Wyrm of the Ashen Stair: the supplied sculpt `Azure-Wyrm-Grimdark-PBR.glb` (1M tris, one shell, 2048 maps), rigged for the Storm Crown fight. The Blender skills ran fresh for this model (blender-director, blender-modeler, creature-artist, rigging, texture-workflow).

1. **Decimation.** The study (`decimate_study.py`, 1.0/0.5/0.3/0.2) showed 0.3 matching the source and 0.2 thinning the barbels slightly. The rig first ran at 0.28, but its geometry-only GLB came to **20.2 MB, over Open Cloud's 20 MB limit**: the 46 bones' float weights take 5.7 MB. It now runs at **0.26** (260k tris), and the GLB is 18.7 MB.
2. **Skeleton.** `fit_quadruped.py` found only one paw: the Wyrm crouches with its feet at four depths. So `fit_dragon.py` builds the skeleton from joints measured off the `grid_views.py` renders (`wyrm_landmarks.json`), with overlays to check them. It has 46 bones with Baize's names: Hips, Spine1..4, Neck1..4, Head, Jaw, the legs, and Tail1..9. Each wing adds `L_Wing1..3` (humerus, forearm, leading finger) and `Sec_L_Membrane`.
3. **Rig.** `rig_quadruped.py` (now with `ASURA_STEM`) keeps each wing to its own bones and the chest, so the back never lifts with a beat. Body skin follows a wing only through Wing1, at the shoulder. That makes 16 skinned chunks, the largest 16,956 tris, with at most 4 influences.
4. **Proof.** `outputs/boss-integration-2026-12-03/wyrm-apex/` holds the evidence:
   - `bake_source_decimated_baked.jpg`: source, decimated and baked-normal renders matched for the face, teeth, barbels, claws, wing membrane and tail fin.
   - `rig_jaw_rest_shut_open.jpg`: the jaw at rest, shut and open.
   - `rig_wings_fold_spread.jpg`: the wings folded over the back and spread wide, with no tears.
5. **Upload files.** `work/boss_import/wyrm/upload/` holds `AzureWyrm_Rig_Geo.glb` plus `T_AzureWyrm_diffuse`, `_normal` (baked) and `_roughness` (2048). **Not uploaded yet.** The orchestrator approved the upload on 5 Dec on the creator's standing rulings. As with Baize and the Titan, it waits for the creator's own yes.
6. **Game side.** `CreatureBones.Maps.AsuraBoss_AzureWyrm_P1` uses Baize's quadruped roles plus `WingL/WingR` on Wing1 and `WingTipL/WingTipR` on Wing3. The tail weight is 0.2 per bone across nine bones. Check the wing roll sign in Play: beast-left is taken as the root's -X.
7. **Rojo.** `default.project.json` now maps `WyrmEffects` and `WyrmApexAtmosphere` (client Controllers). It also maps `ArenaFaces` (Shared), which `BossArenas` requires but no entry mapped; the UI session's pre-save check found the gap.

**Next.**
- After upload: the `AsuraBoss_AzureWyrm_P1` template, the `BossBodies` WyrmSculpt capsules and hull fitted to the rig's vertices, and a `PreSaveAssetCheck` entry.
- Studio: sync to HEAD, then Play with one client and with two, recorded apart, then Save to Development.
- The Storm Crown kit in Blender, from the six plates in `wyrm-apex/inspiration/kit/`.

## Azure Wyrm in Play on the Storm Crown (5 December 2026), single client and two players recorded apart

Studio ran source identical to HEAD (0bd64eb; 7bbbd57 changes no source). The Wyrm wore the stand-in Dragon costume (scale 2.2) because the rig is not uploaded: `Skarn skin Fallback:Costume`. Court floor top: Y 1641.

**Single client (PASS).**
- Skarn waits coiled at the court centre (`AsuraBossAwaiting`) while the player stands on the landing.
- Interact at the gate returned `true FogTraversed`, followed by BossIntro and FogGateSealed.
- All six moves cycled: Orbit, AzureTail, WingSweep, DescendingThunder (7 marks, 7 strikes), StormVanish (3 teleports) and HeavenlyBreathRun.
- He orbited at Y 1690 (about 49 above the floor) with a radius of about 200.
- Grounded, his root sat at Y 1648 and his lowest visible part at Y 1641.4, so he was not perched on air.
- The vanish arrival hovers at Y 1670 for about 3 s, then drops to the floor.
- The player's root never came within 2.0 studs of the floor.
- The HUD showed the "SKARN, Wyrm of the Ashen Stair" boss bar.

**Two players (PASS, 10/10).** `tools/qa/WyrmCourtMultiClient.server.luau` runs with the BossScaleMultiClient client half, both injected in memory through `ExecuteMultiplayerTestAsync(2)` and never saved.
- Both clients booted.
- Skarn waited coiled when the climbers reached the gate.
- One Interact admitted both players and sealed them in.
- Skarn was sized for two: MaxHP 1920 = 1600 × 1.2, `AsuraSizedFor` 2.
- In 80 s of live fight, he was grounded and idle in 13 samples, every one with his lowest part within 1.5 studs of the floor. He was airborne in 173 samples, with his highest root 51 above the floor.
- Neither fighter went lower than 2 studs above the floor.
- All six moves were cued: Orbit 4, AzureTail 4, WingSweep 4, DescendingThunder 14, StormVanish 3 (depart, warn, arrive), HeavenlyBreathRun 2.
- Both clients saw Skarn at MaxHealth 1920.

Two harness fixes came first; neither was a game fault:
- The gate prompt reaches 20 studs from the wall's centre, which stands 17 above the floor, so the climbers now stand 12 studs in front of it.
- StormVanish is cued only as `BossTeleport`, so its move name is now read from that cue.

Studio was left clean, with no QA objects and no StylAnimator, and PreSaveAssetCheck read PASS (51). The place content still matches the saved v379, so nothing new was saved. `work/studio.lock` is released.

**Not covered yet.**
- The skinned rig in the fight: it waits for the creator's yes to the upload, then the template.
- The wing roll sign, which needs the rig.
- A walked climb of the Storm Trail: both checks entered at the gate landing.

## Titan Underhall in Play with the flag on (5 December 2026), single client and two players recorded apart

The flag `Overworld.UnderhallEnabled` was set to true in Studio's memory only, with scripts at fb8b49c (studio_sync dry-run: 0 differing). It was set back to false afterwards. Nothing was saved or published.

**Single client: pass.**
- `Workspace.Map_Overworld.TitanUnderhall` reached `UnderhallBuilt` 67 s after Play started. It holds 89 models: the 76 shell rows plus 13 kit pieces, 145 parts in all.
- Terrain-only raycasts:
  - The slate floor reads Y 154.0 at five points across the hall.
  - The ceiling over the nave reads Y 222.
  - A ray down the oculus from Y 300 reaches the floor, so the shaft is open.
- The `OculusBarrier` collides at (-3958, 242.9, -3428).
- The reserved Titan arena centre is (-3950, 157, -3500).
- The client streamed the container and the ceiling terrain.
- A test `AIService.SpawnBoss("SlumberingTitan")` put him at root (-3950, 163.6, -3500.6), Idle. His box runs from 153.6 to 175.1, which leaves 47 studs of headroom.
- Heartbeat held at 60 Hz.
- **Floor offset:** the floor reads 2 studs above the layout origin (152). That is how smooth terrain renders one solid voxel layer of the 4-stud slate slab. The kit feet sit 2 studs into the slate. That may hide the plinth bases slightly. Look at it in a capture before changing `Floor`.

**Two players: 9 of 9 pass** (`BossScaleMultiClient`, Boss = SlumberingTitan, two local clients):
- The Titan's health was 1920 and his posture 414.72, sized for 2. Both clients saw MaxHealth 1920 and the "Sized for 2" label.
- After A's seeded knockout, he returned to 1600 and 384 within 0.14 s.
- The harness stages the boss beside the players at the title area, not in the hall. This run therefore proves scaling and replication with the flag on, not two players inside the Underhall.

**Not covered.**
- In-game captures: there was no desktop access to bring the Studio window forward. The client view stayed on a stale frame, even with the camera in the nave.
- To get captures: focus Studio, then use `tools/qa/underhall_play_view.py`. With the flag on, first stop it from placing its own preview (its server half would duplicate the runtime build).
- Two players walking into the hall, the east tunnel, and the wake flow.
- Unrelated to the Titan: the console showed nine meshes that are not in the repo still being processed ("Asset content representation is being generated"), probably another session's new uploads.

## Azure Wyrm rig uploaded (5 December 2026)

The creator said "Yes, upload it", relayed by the orchestrator. Uploaded by Open Cloud as the creator (user 3148600636). Every asset was Approved:
- Rig model `AzureWyrm_Rig_Geo` (0.26, 46 bones, 16 chunks, 18.7 MB): **105400497517891**.
- Decals, 2048 each: diffuse **92547535230063**, baked normal **120094596773139**, roughness **99149594275481**.
- The Decal uploads' child operations name the image IDs, still pending moderation at upload: diffuse 105237148039804, normal 90348142292862, roughness 80555618742603. Confirm each by resolving the Decal's Texture in Studio before wiring the SurfaceAppearance.
- The ledger is at `work/boss_import/wyrm/upload/ledger.json` (gitignored).

**Next (needs Studio):**
- the `AsuraBoss_AzureWyrm_P1` template from the rig (`BuildBossTemplate.luau`)
- the `BossBodies` WyrmSculpt capsules and hull fitted to the rig
- a `PreSaveAssetCheck` entry
- Play with one client and with two, checking the wing roll sign
- PreSaveAssetCheck, then Save to Development

## Azure Wyrm template and skinned Play (5 December 2026)

**Template.** `ServerStorage.AsuraAssets.AsuraBoss_AzureWyrm_P1` is saved in Development **v393**. It was built with `BuildBossTemplate.luau` from rig 105400497517891:
- scale 5, 16 MeshParts, 46 bones
- 3.57 × 2.84 × 9.51 studs at scale 1, head toward −Z, paws at y = −3
- maps: colour 105237148039804, normal 90348142292862 and roughness 80555618742603 (each image ID resolved from its Decal in Studio), plus metalness 125081447625785, the existing flat-black map Baize uses. PbrAssets rejects a skin without all four maps ("incomplete PBR maps"), so no new upload was needed.
- **`AsuraSoleDrop = 0.18`**: without it, his lowest skinned point stood 0.42 studs above the floor when grounded; with it, 0.03.

**Body.** `BossBodies.WyrmSculpt` has 14 capsules along the skeleton: head and jaw, neck, trunk, two tail segments, four legs, and two thin Torso capsules per wing. Scored by `fit_body.py` at scale 5 against the rig's 347,050 rest vertices: 78% lie inside and 99% within 0.3 studs. The hull runs from muzzle to haunch, `ByTemplate.AsuraBoss_AzureWyrm_P1 = "WyrmSculpt"`, and `PreSaveAssetCheck` has the template entry (16 meshes, 46 bones).

**Joint chains (creator's rule, 5 Dec).** The Wyrm has no exported clips. BossBones poses each bone with `CreatureBones.transform`, a pure rotation about its own joint. `test_creature_bones` now checks every Wyrm link in every attack and in flight: it turns in place, with no translation and no scale. Root and Hips are never turned, and every link names a real rig bone. The dragon map's `Spine4` link, which named no bone, is now `Spine2`.

**Single client (PASS).**
- The skin attaches with all 16 meshes (`Template:AsuraBoss_AzureWyrm_P1`, body WyrmSculpt).
- The gate admits by Interact (`FogTraversed`), and MaxHP is 1600.
- In 70 s of fight he was grounded and idle in 11 samples, each with his lowest skinned point 0.03 studs above the floor, and airborne in 206, with his highest root 51 above the floor.
- The player never went lower than 2 studs above the floor.
- **Wing roll sign checked:** on the client, the two wingtips rose and fell together in 39 of 44 moving samples, with the beast's left wing at −X.

**Two players (PASS, 10/10, skinned).** `WyrmCourtMultiClient`:
- one Interact admitted and sealed both players
- MaxHP 1920 on the server and on both clients
- 13 grounded samples, all within 1.5 studs of the floor
- highest flight 51 studs above the floor
- all six moves cued: Orbit 4, AzureTail 4, WingSweep 4, DescendingThunder 14, StormVanish 3, HeavenlyBreathRun 2
- neither fighter went lower than 2 studs above the floor

Studio was cleaned before saving (QA objects removed, no StylAnimator) and PreSaveAssetCheck read PASS (52). The save is **v393**, and `work/studio.lock` is released.

**Next.**
- A walked climb of the Storm Trail.
- The Storm Crown kit in Blender, from the six plates.
- Beauty captures of the skinned fight: in Play the scripted camera kept framing the court floor, so no stills of him were taken.

## Titan motion against the 5 December animation rule (offline check)

- **Joints: pass.** The Titan has no authored clips: there are no Titan files under `assets/animations`, and `BossAnimationRules.Custom` is empty. All his limb motion is `BossBones` applying `CreatureBones.transform`, which is `rest⁻¹ · Angles · rest`, a pure rotation at each bone's joint. No limb bone gets any translation or scale. The root moves him as a whole.
- **Stretch probe:** `work/anim_stretch_probe.py` flags only Shen's 64 clips, worst 3.875 on `Glaive`. That is a held prop, which the rule allows to move. Every other set reads 0.000.
- **Sink: pass.** `titan-rig/phase_check.json` gives at most 0.0007 studs below rest across the walk poses.
- **Foot slide: fails. Not fixed, because the fix is not clear-cut.**
  - The `colossus()` weights are thigh 0.7, shin -0.5 and foot -0.2 of 28°. On the `titan_landmarks.json` leg (hip, knee and ankle about 0.30 units apart vertically, 3.2 studs per unit at scale 1), the foot swings only about ±0.42 studs at full stride.
  - `BossBones` advances the gait at 0.9 rad per scale-1 stud. Over the stance half of each cycle, the planted foot therefore travels about 24% of the ground the body covers. Below stride 1 (speed / scale under 10) the swing shrinks further.
  - Result: the feet skate forward. A per-template cadence alone cannot fix it, because a small swing then needs very fast steps.
  - Proposed fix: a per-template leg length in `CreatureBones` that sets both the stride floor and the cadence, then a foot-contact probe in `phase_check.py` to prove it. Measure his real walk speed first. In the Underhall he may mostly stand and stomp, which would make this minor.

## Storm Trail walked, and the skinned fight captured (5 December 2026)

**Walked climb (single client, PASS).** Studio was synced to 02f72b1. The client's own Humanoid walked from the trailhead (`M6_StormTrail`) to the court:
- the road to `M6_StormGlen` by pathfinding (the path solved)
- then each stair end to end: `StormLedge1..4` and their landings, then `CrownStair` to the gate landing

The walk took **127 s**, with **0 stalls**, no jumps needed, no gaps or invisible walls, and no drop over **1.7 studs**. A server Script injected in memory KO-protected the player and started them at the trailhead.

Walking on into the fog wall admits the player: they come out inside the court at z −8063, and the fight starts without an Interact.

**Captures** (`wyrm-apex/play/`): `skinned_fight_wide.jpg` shows Skarn on the summit among the blockout pillars, and `skinned_fight_close.jpg` shows him beside the player with his wings raised. The scales, claws and wing membranes read under the storm light.

**Finding for the creator: scale.** At the fight's look scale of 2.2, the skinned Wyrm is about 21 studs long and two to three player heights tall. On the 440-stud summit that reads small for a Placidusax-scale apex. Raising it means changing his scale in the boss data (hitboxes, hull, orbit radius and breath reach scale with it, and Play needs rechecking). That is a creator decision; nothing was changed.

The place is unchanged from v393, so nothing new was saved. PreSaveAssetCheck read PASS (52), and `work/studio.lock` is released.

## Titan planted-foot gait (5 December 2026): the foot-skate fix

The orchestrator asked for the fix the offline check proposed. It is applied for the Titan only. Baize, the Wyrm and Wu keep the old trot.

- **`CreatureBones.Gaits.AsuraBoss_SlumberingTitan_P1`:**
  - Stance wave (`Bones.stance`): each leg sweeps linearly from front to back through its stance half and returns on a cosine through its swing half.
  - Cadence (`Bones.cadence`): the phase rate makes the planted foot move back as fast as the ground moves under it, `Reach` 1.24 scale-1 studs per radian. Under 1 stud/s (scale 1) the stride shrinks and the cadence holds, so a standing Titan rests at his bind pose.
  - Swing lift: the knee flexes 30° and the foot levels again.
  - Hips bob: `Hips` drops by `plantedHeight`, so the planted ball stays at its rest height. The rule allows hips to move; every limb bone still only rotates.
- **Colossus leg weights:** shin -0.5 → -0.1 and foot -0.2 → -0.6. The sum stays 0, so the sole stays level. With the old fold the foot stood 0.145 studs (scale 1) higher at the front of a stance than at the back, so no hips bob could keep both ends down. The new weights level them to within 0.0001. The thigh, and so the knee and fist clearance, is unchanged.
- **`BossBones`:** walking backwards runs the wave backwards. Hips reset with the other bones when authored motion takes over.
- **Skate measure:** `tools/test_creature_bones.luau`, 546/0. It runs the landmark leg through the full rotation chain at 0.4, 1, 2.3 and 4 studs/s:
  - Foot slip: 0.4-0.7% of the ground travelled per stance, down from about 76%.
  - Planted ball height: exactly rest height, -2.8160, so there is no sink and no float.
  - The swinging foot clears the ground by more than 0.1 studs at scale 1.
- **Joint rule:** `test_animation_rigidity.py` still finds 42 failing clips, all Shen's (the open LeftUpperArm glide). The Titan has no clips.
- **Not re-checked:** `phase_check.py` (Blender) has the new weights and wave but was not rerun, so the shin and foot poses haven't been re-checked for intersections. Play hasn't been checked either.

**Underhall captures of the tunnel and the wake:** left for later. The runtime build has no east tunnel and no wake prompt yet. Without window focus, the earlier Play attempt left the MCP capture on a stale frame.

## Titan planted-foot gait in Play (6 December 2026), single client

The creator approved re-uploading the fixed clips ("Yes, re-upload them"). The Titan has none: his walk is code (`CreatureBones` and `BossBones`), so there are no clip or asset IDs to change. The fix ships with the scripts.

Studio already ran f6d2396: `plantedHeight` was present in both modules.

- **Setup:** the Titan was spawned on the shelf, at scale 3. He sleeps until woken, so the AI never walks him. A Play-only server script drove `Humanoid:Move` along his facing at WalkSpeed 12, forward and back, with AutoRotate on.
- **Client measurement:** `L_Toes` and `R_Toes` `TransformedWorldCFrame` were sampled every frame, taking the lower toe as the planted one.
- **Slip:** the planted toe's step is a median 3.4% of the body's, frame by frame. The 90th percentile, 130%, is the handover frames: the background client drew about 15 fps, and the "lower toe" choice flips between frames.
- **Sink:** over 150 walking frames the planted toe stayed 0.15 to 1.24 studs above the terrain under it (5th to 95th percentile, median 0.69). It never went below the ground.
- **Walking sideways:** an earlier drive along world X, which doesn't turn him to face his travel, read 94-100% slip. The stride swings only fore and aft, so a sideways move can't be held. In a fight the AI turns him toward his target first.
- **Save:** I did not save to Development. The UI session saved v405 at ad67142, which contains f6d2396, after Studio was confirmed to hold the fix. PreSaveAssetCheck: PASS (52 checks).
- **Lock:** another session started Play while I held `studio.lock`, so I released it and handed Studio over.
- **Mistake:** my one sync from a stale f6d2396 snapshot set Studio's in-memory TitleScene back to its f6d2396 version. I told the UI session to re-sync it before its next save.

## Titan phase_check rerun with the planted-foot weights (7 December 2026)

`phase_check.py` already copied the f6d2396 leg weights (shin -0.1, foot -0.6) and the stance wave. This reruns it on `work/boss_import/titan/rig/SlumberingTitan_rig.blend` (headless Blender 5.3, under `heavy.lock`). Nothing in the rig changed.

- **Result: PASS.** 34 poses, 0 failing: eight walk phases, each attack standing and at every walk phase, the breath and the kneel. No body regions intersect that didn't already touch at rest.
- **Seams:** the largest gap is 1.4e-05 units, the same as on 3 December.
- **Reach:** a fist reaches at most 3.55 studs ahead (2.85 at rest), unchanged, so `BossBodies.TitanSculpt.Front` still holds.
- **Sink:**
  - The worst is 0.024 glTF units, about 0.08 studs at scale 1, at `walk4` on the right leg. The 3 December file read 0.029.
  - phase_check doesn't pose the hips bob, which in game lifts the body by the planted foot's height, so this figure is an upper bound.
- **Evidence:** `titan-rig/phase_check.json` (replaced) and `titan-rig/phase_sweep_walk_2026-12-07.jpg`, which shows the eight walk phases side-on and from the front. The soles stay level through the stance, the knees fold back, and no limb cuts the body.
- **Still open:** the two-player Play look at the gait. The harness `tools/qa/TitanGaitMultiClient.*` is written and waits for Studio.

## Titan planted-foot gait, two players (8 December 2026): inconclusive, paging-bound

This is the two-player result, kept apart from the single-client one (6 December: the planted toe slips a median 3.4% and never sinks).

- **Harness:** `tools/qa/TitanGaitMultiClient.server.luau` and `.client.luau`.
  - Injected in memory and launched with `ExecuteMultiplayerTestAsync(2)`; removed afterwards.
  - The server waits for the whole overworld (capped at 1,500 s), wakes the Titan's state and gates on both clients drawing at least 10 fps. It then drives him with `Humanoid:Move` for three 6 s legs.
  - Each client samples `L_Toes`, `R_Toes` and the `L_Thigh` turn every frame.
- **Build:** Studio was synced from a git-archive of `aab18e8`. SourceDigest 384 / 5,723,138 / 1828387241, before Play and after cleanup. Nothing was saved.
- **Functional, both clients: PASS.** Both booted and saw him as their boss. Each client ends with him where the server has him (0.00-stud gap, no desync).
- **Gait: not measurable.** Both clients read 0° of thigh turn: BossBones never posed him, so the toes rode the body and "slip" read 100%.
  - Run 2: he spawns awaiting his wake. `AsuraBossAwaiting` makes `CreatureMotion.rangeFor` 0, and AIService anchors him under an endless Cinematic lock.
  - Run 3 cleared the attribute and the lock (`Characters.Cinematic(id, 0)`), and the thigh still read 0.
  - The drive moved him only 3 to 14 studs per 6 s leg, and he started the drive about 35 studs from where he was staged.
  - Cause open. Next, in a short single-client slot: confirm BossBones builds a session for his `AsuraBossSkin`, read his WalkSpeed and fighter state during the drive, and see what moved him between staging and the drive.
- **Paging (typeperf, 15 s):**
  - Available memory 12 to 2,630 MB (median 802); pages/s median 30,779, max 107,675.
  - Terrain took 585 s in run 2 and 1,253 s in run 3. Client fps was 8 and 59 in run 2, then 5 and 5 in run 3.
  - Run 1 (7 Dec) was void: generation hadn't finished and both clients drew 1 fps.
  - Raw results are in `work/titan_gait_2p_2026-12-08/`.

**Story inputs for the Underhall wake.** These came from the boss-storytelling session (`outputs/research/boss-storytelling/BOSS_STORYTELLING.md` 4.4, Part 5) and are not built yet:
- Gate the bowl's seventh-bell tone behind Shen (`Requires = "GrandmasterShen"`) or drop the tone.
- Keep his eyes shut through the fight. They open amber as he dies, then dim.
- Pose the knockout kneel as a disciple at table: both knees down, head bowed. Combat Systems checks the deathblow reach.
- Afterwards, for that player: a descent ribbon, "The bowl is full. Who filled it?", and the broken chain lying slack by the tablet.
- Keep the first keepers' carvings nameless.

## Skarn at a Placidusax scale, with moving wings (7–8 December 2026), single client only

**Creator, 5 Dec:** "He is far too small" and "his wings do not move, barely anything moves he just hovers in he air". The orchestrator set the target at 50–60 studs nose to tail, and the code landed in 7e478e8.

**Research.** `wyrm-apex/research/PLACIDUSAX_STUDY.md` (agy-worker, from wiki pages and gameplay videos) covers scale, locomotion, the moveset, VFX and SFX, plus ten takeaways. It is for function and feel only: no likeness, and the lightning stays azure and white.

**Size.**
- Scale goes from 2.2 to 5.8. The skinned template is 9.51 studs long at scale 1.
- In Play, Skarn measures 55.2 long, 16.5 tall and 20.7 wide.
- The AzureTail reach goes from 30 to 34 studs, because the tail tip lies about 35 studs behind the root.
- The 200-stud orbit plus his 17-stud half hull fits inside the 440 box.
- The boss cinematic camera already frames him whole, since its span clamps at 40.
- The sole drop scales with him.

**Motion.** It is rotations only, except Hips, which the joint-chain rule lets move.
- **Wings aloft:** a 2 s beat, +38/−32° at the humerus, with the tip whipping 26° and 0.75 rad behind. Before, this was a 0.9 s flutter at ±34°.
- **Wings on the ground:** a breathing half-fold. WingSweep flares them to 46°.
- **Body:** a new Hover role heaves Spine1 ±6° with the beat. The Hips rise 0–3.6 studs on each beat aloft and never sink, fading over about 0.4 s at take-off and landing.
- **Neck and tail:** neck weight 0.3 → 0.45, tail 0.2 → 0.35.

**Play, single client (8 Dec), WyrmScaleQA in memory, passed 8/8 twice.**
- Run 1 tested digest 92983582 at e725b5c; run 2 tested digest 43679271 at 3d1f93a. The figures were the same in both runs:
  - His lowest skinned point sits +0.07 studs above the floor, measured on the bind box.
  - His root stays inside the fight box.
  - His highest root height is 51 studs above the floor.
  - The player never sank.
  - All six moves were cued in 90 s.
- His client bones moved as designed:
  - wings: a 38° humerus beat aloft and 53° in WingSweep, with a 26° tip
  - tail: 12° at Tail9
  - hips: a 0–3.6 stud heave
- Development was saved as **v436** at digest 43679271, after PreSaveAssetCheck PASS (52).
- Another session synced into Studio during my turn both times. The first sync blocked the run 1 save. For run 2, re-syncing 3d1f93a restored the tested digest before the save (see `work/STUDIO_QUEUE.md`).

**Captures (`wyrm-apex/play/`).** Before, at 2.2: `skinned_fight_wide.jpg` and `skinned_fight_close.jpg`. After, at 5.8: `rescale_after_wide.jpg`, his whole body beside the 20-stud DescendingThunder rings, and `rescale_after_close.jpg`, wings raised over the player's hat.

**Found in Play, now fixed in code.** The WingSweep gust pushed a hit fighter 40 studs outward from the centre. The fight box ends 42 studs short of the open rim, so near the edge the gust threw the idle test player off the summit. The gust now stops at the box edge: a hit 10 studs inside it carries the fighter 10 studs, and a hit at the edge still lands its damage but pushes nothing (`test_wyrm_kit` 45/0). Only a fighter's own step can now take them over the rim. Still to recheck in Play.

**Next.**
- The two-player court harness at 5.8. It is not run yet; its thresholds now scale with him.
- The Storm Crown kit.
- The boss-storytelling items: the jade chain shard, the kneeling figure at death, the CourtAftermath row, and the Abbot's peak text.

## Titan gait harness: offline diagnosis of the two-player runs (8 December 2026)

Runs 2 and 3 of the two-player gait check above failed in the harness, not the gait code:
- **0° thigh turn: the camera.** `AsuraClientReady` is set just before `TitleScreen.Run` (`Bootstrap.client.luau` 283), so a test client reports ready while still on the title. Its camera is the title's, near (0, 6000, -24000), about 24,000 studs from the Titan. BossBones skips any boss beyond `CreatureMotion.Range` (260 studs) of the camera, so it rested him on every frame. The 6 December single-client run had passed the title.
- **The Wyrm change (7e478e8) is not involved.** It adds a `Hover` profile, and `Map.Hover` is nil for the Titan, so his session build, ranges and scale are unchanged.
- **Run 2's awaiting theory was wrong.** `AIService.SpawnBoss` calls `spawnBoss(id, false)`, so he wakes straight into Engage with the players as his roster.
- **The 3–14 studs per 6 s leg:** the AI chased the players and fought the harness's `Humanoid:Move` every frame, which is why he started the drive about 35 studs toward them.
- **Harness fixes:**
  - Each client holds the camera 70 studs beside him while sampling, bound one step after TitleMotion's `RenderPriority.Last`.
  - The thigh is read as a turn angle (`ToAxisAngle`).
  - The AI walks him: the held, KO-protected players are moved about 90 studs to one side of him, then the other.
  - Desync is checked against a server-time-stamped track.
  - The harness waits for `OverworldService.Ready("Forest")` instead of all tiles.
  - `TitanGaitQA_Players = 1` runs it single-client.
- Confirmation is queued as Studio slot #15, single-client.

## Titan gait harness confirmed in Studio, single client (8 December 2026, slot #15)

The two causes found offline were both in the harness, and the run confirms both fixes. Studio was synced from a git-archive snapshot of 2d22aeb (digest 391 scripts, 5,787,555 bytes, 2059559835) with harness 6c29650 and perf-lag's QA_SiteWait injected in memory. No save was needed.

- **BossBones poses his legs.** With the camera held 70 studs from him, the client read his toe bones and a thigh turn of 18.8° (the two-player runs read 0°). He travelled 159.6 studs on that client.
- **The AI walks him.** Luring the player 90 studs to each side, he walked 71.4, 16.6 and 54.5 studs per 7.5 s leg (the old Humanoid drive managed 3 to 14). He broke off leg 2 for a Leap and leg 3 for a Shockwave, which is his fight, not a fault.
- **No desync and no sinking.** He stood where the server had him (0.00-stud gap). His lower toe cleared the terrain on every frame (min and p5 +0.19, median +0.60).
- **Slip not measured.** The client drew 3 fps, so it saw 14 walking frames (30 needed), and between frames that far apart the planted toe's step equals the body's (median ratio 1.0). That is a frame-rate artefact, not a reading of his gait. The 6 December single-client result (slip within budget at full frame rate) still stands as the gait figure.
- **Load.** The expansion loop's verify_all ran for the whole slot. Available memory fell to 0 MB, and paging ran at a median of 7,321 pages/s. Record this as functional only.
- **Site wait.** QA_SiteWait put the player at his spawn 3.1 s into the wait after 2 moves. His region was ready after 676.5 s, with 1,729 of 4,356 tiles written (the all-tiles wait took 585 s to 1,253 s).

What is left: a slip reading at 10 fps or more, from a quiet machine or a real device. No game code needs changing.

## Titan foot slip per plant, single client (8 December 2026, Studio item 22): inconclusive, probe fixed

Item 22 ran the new per-plant probe (37e6a05) in Play solo, from a git-archive of 6fd8dace (398 / 5,871,881 / 852804250, unchanged after cleanup). Nothing was saved.

- **What worked:** the client drew 58 fps. The site wait took 22.1 s with no load (at the site in 9.3 s after 5 moves). His legs posed (thigh turn 19.5°, 318 studs travelled), there was no desync (0.00 studs), and the lowest toe clearance was +0.09.
- **Why it measured nothing:** the probe dropped every frame with `AsuraBossAttack` set, and that was 2,495 of 2,800 frames. The flag stays set until an attack's hazard ends (`BossAttackService.cancel`): a WorldTremor's two rings run out to 240 studs, and MagmaWake's ground lasts 4 s. Meanwhile the AI walks him again, and BossBones keeps the leg gait running (each leg's pitch comes from the stance wave whatever the attack). So those frames are walking frames, and dropping them was the probe's mistake.
- **A lead:** on the 126 frames the per-frame measure counted, the planted toe moved exactly as far as the body (slip 1.0 at the median, p75 and p90). A foot that moves rigidly with the body means a stride that isn't turning. It may be his walk at fight speed (WalkSpeed 35 at scale 3), or a stretch where BossBones holds the pose. The data can't say which yet.
- **Probe fix:** FootPlants keeps attack frames (counted) and drops only airborne ones (BossBones' own rule: anchored, or |vy| > 12). It now reports each foot separately (slide, drift, sink, clearance). It counts glide frames, where the root moves more than 2 studs/s faster than its replicated velocity, the speed BossBones paces the stride from. The client counts frozen-leg frames, where the body moves but the thigh doesn't turn. `tools/test_foot_plants.luau` passes 44 of 44 and fails when either new rule is broken.

Next: a rerun (item 22b, about 6 minutes, single client). If frozen-leg or glide frames show up, the next step is a BossBones diagnosis with Combat Systems, which owns the shared combat files.

## Titan foot slip, rerun 22b (8 December 2026, 13:52 to 13:56): a frozen stride is seen, the cause is not yet known

The fixed probe (db02371) ran in Play solo from a git-archive of db023715 (398 / 5,871,881 / 852804250, unchanged after cleanup), holding heavy.lock. Nothing was saved.

- **Seen:** on this client the Titan's body moved on only 173 of 2,778 frames, yet travelled 318 studs, about 1.8 studs per moving frame. So he jumped rather than moved smoothly. His thigh didn't turn on 167 of those 173 frames. On 170 frames his root outran its replicated velocity, which BossBones uses to pace the stride. Frame-by-frame slip read 1.0 (median, p75 and p90). The legs hold still while the body is carried along in jumps.
- **Fine:** 58 fps, no desync (0.00 studs), no sink (lowest toe +0.13). Only 1 plant was measured (left foot: slide 0.50, drift 0.50, sink 0, clearance +0.14 studs; right foot none), so there are no per-foot slip figures yet.
- **Not yet told apart:**
  - (a) *Slow server step.* Terrain generation was still running (2,109 of 4,356 tiles), and the PC was paging hard (18 MB free at worst, a median of 16,250 pages/s). In Play solo the server shares Studio's process, so a starved server would move him in steps.
  - (b) *Replication.* His root's position reaches the client without interpolation and with no velocity.
  - (c) *Gait.* BossBones reads his speed from `AssemblyLinearVelocity`, which is 0 on those frames, so the stride stops.

  Only (c) would be ours to fix in the gait. Even then, the jumps themselves would show as stutter.
- **Next (proposed as 22c, about 6 minutes):** log the server's Heartbeat rate during the sample, the client's gap between root updates, and the root's Anchored state and velocity on both sides. Sample once while terrain is still being written and once after all tiles are done. If the server rate is low only while terrain is written, it is a load artefact for perf-lag. If the jumps persist with the server at full rate, the possible gait fix is to pace the stride from the root's observed ground speed (position change over about 0.2 s) when its replicated velocity reads near zero. That change sits in BossBones, which the other bosses share, so it needs agreement first.

## Titan pace diagnostic 22c (8 December 2026, 14:06 to 14:14): the steps start on the server, not in the gait or the load

The Titan pace harness (`tools/qa/titan_foot_slip.py <sid> inject --mode pace`) ran in Play solo. It took one reading while terrain was still generating, then one after all 4,356 tiles were written; the full overworld finished in 175 s this time. Source was a git-archive of edc49d66, digest 398 / 5,871,881 / 852804250 before Play and after cleanup. Nothing was saved, and heavy.lock was held throughout.

- **Load did not cause it.** The server stepped at 28.7 Hz while terrain generated and 35.2 Hz after. He moved in steps both times.
  - Client root updates came 1.8 and then 1.2 times a second (gaps: p50 0.12 s, max 4.0 s and 11.4 s).
  - His thigh did not turn on 26 of 37 moving frames, then 26 of 26.
- **The server itself moves him without velocity.**
  - The server's own reading of his root shows a speed of 0 at the median in both windows.
  - 67 of 125 and 84 of 87 moving server steps cover more ground than his velocity explains.
  - He travelled 78 studs per 7.5 s leg while in Shockwave and Ritual attacks.
  - His root was anchored on 73 and 93 server steps. None of his three moves uses BossMotion, so the source of the anchor is still to be found.
- **His root's network owner is the player, not the server.** Roblox drops a `SetNetworkOwner(nil)` when a part is anchored, and when it is unanchored the nearest player takes ownership automatically. BossMotion.cancel and AIService's entry unanchor do not set server ownership again (AIService does once, at entry). A client that owns a boss's physics can also move that boss, so this is a security risk as well as a smoothness one.
- **Caveats.** Studio was unfocused (client 7 and 9 fps) and the PC paged hard (1 MB free at worst, a median of 20,188 pages/s). Only 1 plant was measured, so these are pace readings, not slip readings.
- **What follows.** The legs freeze because his body is moved by teleports with no velocity, so the fix belongs in server movement and ownership (Combat Systems), not in the gait alone. The opt-in measured-pace stride (CreatureBones `Measured`, BossBones) is drafted with a Lune test but not landed. It would keep his legs walking, but his body would still jump about 1.2 times a second.

## Boss roots stay server-owned, and the Titan's stride is paced by his actual travel (8 December 2026, after 22c)

- **Ownership.** Studio 22c found the Titan's root owned by the player's client. Anchoring a part drops `SetNetworkOwner(nil)`, and BossMotion.cancel then unanchored his root without giving ownership back.
  - `BossMotion.own(root)` now runs after every boss unanchor: BossMotion.cancel and AIService's entry.
  - `BossMotion.holdOwner(e)` runs on every boss in AIService's tick, as a backstop. It re-asserts server ownership whenever the root is player-owned or back on automatic ownership, and adds 1 to the model attribute `AsuraOwnerReasserts` each time.
  - `tools/test_boss_root_ownership.luau` fails if any root unanchor in src/server lacks a re-assert within three lines.
- **Stride (opt-in, Titan only).** A `CreatureBones.Gaits` entry with `Measured = { Window, Top, Jump }` paces its stride from the root's measured horizontal travel (`Bones.measure`) instead of its replicated velocity. That travel is averaged over 0.4 s, capped at 8 scale-1 studs a second, and a single-frame move over 4 is treated as a teleport.
  - While the root is anchored (a leap, orbit or teleport) the stride rests, and the measurement window restarts on landing.
  - Every other boss keeps its velocity pace. Old and new BossBones pose the Wyrm P1, Wu P1 and P2, and Baize P1 and P2 identically over 600 frames.
  - `tools/test_boss_bones_pace.luau`, 18 checks: stepped travel with no velocity still walks him, an anchored flight gives no stride, and other bosses ignore root travel.
- **Next: Studio 22d.** A focused single-client rerun that records his legs and the ownership numbers separately: player-owned steps, automatic-ownership steps and `AsuraOwnerReasserts`.

## Titan pace read 22d (8 December 2026, 15:39 to 15:44): ownership fixed; the glide is his gap-closer lunge

Single client, Play solo, pace harness. Studio synced to 4ddfc5ad (0 scripts differ). Digest 400 / 5,894,812 / 1269339230 before Play and after cleanup. Quiet heavy.lock hold. Nothing saved; probe removed; StylAnimator absent.

**Ownership: PASS.**
- The server owned his root on every unanchored step in both windows: playerOwnedSteps 0, autoOwnershipSteps 0.
- AsuraOwnerReasserts stayed 0: the unanchor calls kept him server-owned, so the per-tick backstop never had to fire.
- Server heartbeat was 55.8 Hz while terrain generated and 59 Hz after; in 22c it was 28.7 and 35.2 Hz.

**Legs: FAIL. The cause is a gap closer, not ownership or load.**

| Window | Server steps | Moved steps | Velocity-free jumps | Anchored steps | Server speed p50 |
| --- | --- | --- | --- | --- | --- |
| During terrain generation | 1,859 | 233 | 111 | 114 | 0.66 |
| After terrain generation | 1,960 | 263 | 166 | 171 | 0 |

| Window | Client root updates | Replicated speed at updates (p50, p90) | Frozen thigh / moving frames | Glide frames | Attack frames | Plants |
| --- | --- | --- | --- | --- | --- | --- |
| During | 2.2 per second | 0, 0 | 31 / 59 | 57 | 422 of 462 | 1 |
| After | 2.3 per second | 0, 0 | 37 / 62 | 62 | 417 of 488 | 0 |

- **Client framing:** the client drew 14 to 15 fps; the focus request was queued, not confirmed.
- **Paging:** at worst 1 MB was free; the median was 6,668 pages/s.

**Cause.**
- The Titan's boss entry carries `GapCloser = { Range = 40, Delay = 2.5, Cooldown = 7, Motion = "Lunge" }` (BossRoster `phase()`, line 46).
- Once a player is more than 40 studs off, he fires it ("Leap" in the walk log). BossMotion anchors his root and moves it by PivotTo, so the root travels with no velocity.
- The Titan's own catalog moves (WorldTremor, CryptHand, MagmaWake) carry no Motion. No other server code anchors him.
- The harness lures the player 78 studs away each leg, so nearly every leg is a lunge.
- The a8cfb791 safeguard rests his stride while his root is anchored. That rule was meant for leaps and orbits. On a ground lunge it leaves his legs still while the body slides about 77 studs, which is the glide.
- **A second defect in the measured gait:** at 2.2 client updates per second, a chase-speed step is about 16 studs, more than the teleport cut (Jump 4 template studs x scale 3 = 12). The track resets, and the stride drops to zero.

**Fix options (a combat-rule choice).**
1. Remove the Titan's gap closer, as the Wyrm's was (`titan.Phases[1].GapCloser = nil`), so he walks the whole way.
2. Keep the lunge, and let the measured gait stride through an anchored ground lunge. It would rest only while he is airborne, and the Jump cut would rise to about 10 template studs.

## Titan without his gap closer, 22e (8 December 2026, 16:44 to 17:00): the server walks him; the client still sees him in jumps

**Change (heavy.lock entry 36):**
- `titan.Phases[1].GapCloser = nil` (BossRoster), so he walks the whole way.
- His Measured gait now uses Jump 10 (was 4) and Top 12 (was 8).
- `test_boss_bones_pace` has 26 checks, mutation-checked.

**Run.** Single client, Play solo, pace harness, Studio in front (`focus_studio.ps1`, foreground true), heavy.lock held for the measured minutes. The snapshot was 044686f1 plus the three files, and `studio_sync` left 0 scripts different. Digest: 402 / 5,909,480 / 1224875508 after the sync and after cleanup. Nothing was saved.

**Server: PASS.**
- No lunge: anchored steps 0 and velocity-free jumps 0 in both windows (22d: 114/171 and 111/166).
- He walks with a real Humanoid velocity: speed p50 35.2 and 35.1.
- The server owned his root on every step, and AsuraOwnerReasserts stayed 0.

**Legs.**
- His thigh froze on 0 of 39 and 0 of 49 moving frames (22d: 31 of 59 and 37 of 62).

**Client: still FAIL.**
- His root reached the client 1.5 and 1.9 times a second, with a replicated speed of 0 at every update, although the server had 35. It arrived in jumps of about 16 studs.
- Planted feet are carried with the body: slide over travel has a median of 1.08 and 0.90 (3 plants, then 2). Glide showed on 37 of 38 and 47 of 49 walking frames.
- After terrain, one toe went 0.57 studs below the terrain (sink p90 1.66).
- The client drew 11 and 15 fps.

**What is left.** The gait is no longer the fault. A server-owned, Humanoid-driven root should reach the client at physics rate with its velocity. Possible causes: interpolation throttling or streaming for a large model, or the probe client sitting at the title screen (it never presses Begin Journey). A read-only client probe at 60 Hz, run with and without Begin Journey, would tell them apart.

**Run notes.**
- **Harness left in the place.** The landmark loop's two-player harness was already in the Development place as it opened: QA_Route, QA_RouteClient and the RouteQA remote. It ran in the first Play (16:49), timed out on "two players" and ended the test early. For the rerun it was disabled in memory, then re-enabled afterwards.
- **Studio id changed.** Studio restarted at 16:31, and the MCP id is now 04fd878e.
- **The recording shows nothing useful.** The 30-second clip (`work/titan_slip_22e/video`) shows only the title screen, because the title UI covers the harness camera. No account name is visible. The next recording has to hide the title GUI first, so the agy critique waits for it.

## Azure Wyrm skin colour lift (13 December 2026)

The creator said "Yes, lift 95", relayed by the orchestrator: one 2048 colour map with the dark scales' median lifted from 49 to 95 sRGB (luminance gamma, RGB ratios kept; `work/wyrm_anim/w29albedo/lift.py`).
- Uploaded as Image **110957056270301** (operation 5780a4e5-0e11-4e6a-837f-b607d6fcbf8d, moderation "Reviewing" at upload; it loaded in Studio).
- Swapped on all 16 SurfaceAppearances of `AsuraBoss_AzureWyrm_P1`; the old colour id **105237148039804** is used nowhere else. Normal, roughness and metalness unchanged.
- Saved to Development **v661** after DuplicateSiblingScan and PreSaveAssetCheck passed. Never published.
- Revert: run `work/wyrm_anim/skin31/swap.luau` in Edit with FROM 110957056270301 and TO 105237148039804, then the pre-save checks and a save.

## Azure Wyrm skin colour: lift 70 (13 December 2026)

Lift 95 read slightly chalky by day and at his court (agy, blind), and the original map sank into the rock, so the creator chose the middle: "Yes, upload" to the lift-70 colour map (dark scales' median 49 to 70 sRGB, same method as lift 95).
- Uploaded as Image **72154776703061** (operation bfff6b35-ddd0-40f6-8790-ba417ea75032, Approved at upload).
- Swapped on all 16 SurfaceAppearances of `AsuraBoss_AzureWyrm_P1`, replacing lift 95 (**110957056270301**). The original **105237148039804** is kept for a revert.
- Saved to Development **v664** after DuplicateSiblingScan and PreSaveAssetCheck passed. Never published.
- Revert to either older map: run `work/wyrm_anim/skin31/swap.luau` in Edit with FROM 72154776703061 and TO the older id, then the pre-save checks and a save.

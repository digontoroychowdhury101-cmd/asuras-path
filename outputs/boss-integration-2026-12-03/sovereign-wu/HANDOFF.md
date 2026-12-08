# Sovereign Wu (Hester, the Starless Oracle): handoff, 5 Dec 2026

Session 709512818842. The court, the route and the client presentation are in the game build. Both body models are uploaded, built as templates, and fight in Play.

## In the build (committed)

- **Court.** `Overworld.Courts.SovereignWu`, "The Starless Observatory", on the Golden Ravine plateau at (-7100, -1830).
  - Floor 238, pad 236, fight box 240 x 100 x 240, gate on the west face (x -7220). It opens after Grandmaster Shen falls.
  - The dressing is a primitive blockout from `Overworld.observatoryDressing`: 76 pieces, including a pier ring, star-chart inlays and the fallen armillary. The authored kit replaces it once uploaded.
  - Survey: `SITE.md`. Build numbers: `COURT_REPORT.md`.
- **Route.** An optional road from B1_CaravanDescent to the shelf (G11_ObservatoryShelf, Y 212), grade 0.141 at most. Then the ObservatoryStair (Blockout.Ramps, 6.2 degrees) up to the forecourt (G11_ObservatoryGate).
  - The road gets no corridor scatter (`BARE` in `BiomeDressing.walks`). With scatter, the Golden Ravine went over its LOD tris budget (3.48M against 3.4M). Without it, the ravine sits at 3.22M.
  - Objectives sends players to the Observatory after the Twins, then to the Storm Crown.
- **Client.**
  - `WuOrbits` / `BossOrbits`: five star charms in phase 1; five bloodflame orbs and an eight-arc broken halo in phase 2. The orbiting objects are sockets on the rig.
  - `WuEffects`: the Soul Spears volley, the Starless Singularity lens, the Bloodflame pentagon sigil and columns, and the teleport void slit. BossEffects routes Wu's cues to it.
  - The `sorceress` bone map in `CreatureBones` (P1 and P2).
- **Tests.** test_biome_dressing: no new failures (the five MountainAscent plan failures predate this work and belong to the Storm Trail terrain). bowl_memories, easter_eggs and walls_that_remember (heightAt) also came from the Storm Crown terrain (25db4f2, found by a heightAt bisect); the Wyrm session fixes them in its next commit, which also re-baselines test_vesperhold_massing and accounts for the Observatory pad there. boss_rewards' harness got Overworld in ccb1f8e. test_wu_court 28/0, test_wu_effects 43/0, test_wu_orbits 118/0, test_twins_court 163/0, test_cutover 580/0, test_overworld_data 5783/0.

## Uploaded (5 Dec 2026, creator: "for iron bull adopt it, upload sovereign wu")

All uploads are to user 3148600636, Development universe, and every asset is **Approved**. The ledgers are in `work/wu_upload/` (local only).

- **P1 rig** 100782015096643, 19,497,748 bytes. Maps: diffuse 77885880044617, normal 122903258862951 (baked from the sculpt), roughness 72229344873512, metalness 125081447625785 (the shared flat black).
- **P2 rig** 71798617834221, 20,233,764 bytes. Open Cloud's cap is 20 MiB, not 20,000,000; the Titan precedent showed this. Maps: diffuse 72406273243575, normal 77496385591032, roughness 119738777075963.
- **Templates** (Studio, BuildBossTemplate at scale 3.2), both 6.08 studs tall at scale 1:
  - `AsuraBoss_SovereignWu_P1`: 16 MeshParts, 44 bones.
  - `AsuraBoss_SovereignWu_P2`: 15 MeshParts, 47 bones.
- **Re-cut rigs (8 Dec, 13:52 to 13:54, both Approved; ledger `work/wu_upload/uploads_wu_split.json`).** These are the same glbs after `wu_split_staff.py`, with the same byte sizes and maps:
  - P1 138195499610329 replaces 100782015096643;
  - P2 80222861200875 replaces 71798617834221.
  The templates in the place still use the old rigs until 24b rebuilds them.
  - SoleDrop is -0.2 for both: she hovers about 0.64 studs, with the hem clear of the floor. Nothing authored a hover height, so this is a choice; tune it in Play if needed.
  - PreSaveAssetCheck lists both templates (51 checks).
- **Observatory kit**, six pieces, read back as 9 sub-meshes. Merged into `assets/LANDMARK_KIT_UPLOADED.json` and registered (`starless_observatory_kit` in `kit_registry.py`):
  - Armillary 129320461676930;
  - Balustrade 109071119209603;
  - Pier 127442511662142;
  - PierSnapped 121309898022449;
  - Rib 83760477703935;
  - RibBroken 90041720356115.
- **Still to do:** swap `observatoryDressing` to Kit pieces. That needs Overworld.luau; tell the Wyrm and landmark-loop sessions before editing it.
- **The inspiration JPGs** stay out of git. The arena prompt drew on the commercial mood screenshot.

## Play, single client (5 Dec 2026): PASS

Studio synced to 1475e0c, with a temporary BossProbe copy (`BOSS_ID = "SovereignWu"`) that was removed before the save.

- **Gate.** A player without Grandmaster Shen is put back outside (x -7244). With the flag granted on the mock session, walking into the trigger starts the fight (`AsuraEncounter = SovereignWu`).
- **Phase 1, "Chained Vow".**
  - The P1 template is worn: 16 MeshParts, 44 bones, scale 1.2. She hovers 0.47 studs over the floor (mesh base 239.47, floor 239.0).
  - She keeps her distance as the Sorcerer archetype does (she held about 32 studs), throws Soul Spears (`AsuraBossAttack = Barrage`), and opens with Catalyst light and heavy strikes.
  - The perilous "Air Glide" prompt showed. The boss bar shows "Hester, The Starless Oracle" with its phase mark, and the star charms orbit.
- **Phase 2, "Vow Unmade".** The phase change and the P2 skin swap land on the same server tick: 15 MeshParts, 47 bones, no gap. The grade turns to bloodflame, with red orbs and the halo. In Combat mode she keeps casting Soul Spears.
- **Console.** No script errors from the fight. The only noise is "content representation is being generated" on fresh uploads, which is Roblox still processing them.
- **Animations.** `AsuraAnimationStatus = Fallback:Stock 0/5 authored`: no Wu clips are authored yet, so she moves on stock clips. Authoring Wu's five clips is a follow-up.

## Play, two players (5 Dec 2026): PASS, 9/9

`tools/qa/BossScaleMultiClient` with `BossScaleQA_Boss = "SovereignWu"`, run in memory through StudioTestService (two local clients). The scripts were removed afterwards and nothing was saved.

- Both clients booted. Hester spawned with both players as the roster.
- Two fighters scale her to health x1.2 (1500) and posture x1.08 (324), with `AsuraSizedFor 2`.
- Each client sees MaxHealth 1500, "Sized for 2" over her, and her P1 skin (`AsuraBoss_SovereignWu_P1`, 16 of 16 meshes shown).
- When player A falls to seeded damage, she drops back to her base 1250 and 300 within 0.08 s. Client B still sees her at 1250.

**Saved.** Studio was synced to HEAD 0bd64eb (0 scripts differ), the QA scripts were removed, and PreSaveAssetCheck passed 51 checks. Then it was saved to Development 118614906972571 as **v379**. Not published.

## Animation clips (8 Dec 2026)

Wu's body is a skinned mesh whose bones BossBones poses by procedure, not R15 Motor6Ds. So her clips key her skin bones by name (Root, Hips, Spine1, Spine2, Neck, Head, clavicles, arms, hands, Staff, sleeves, robe and collar chains, and the P1 charms and crown strings or the P2 blood orbs and halo). When `AsuraAuthoredMotion` is set, BossBones rests the bones once and the Animator owns them.

- **Clips, 6 per phase (12 in all):** Idle 4.0 s loop; Strike 1.2 s (contact 0.5); SoulSpears 2.3 s (1.25); StarlessSingularity 3.0 s (1.8); BloodflameRitual 3.4 s (2.5); Transform, one 2.8 s performance cut at the reveal (0.55 x 2.8 = 1.54 s). `SovereignWu_P1_Transform` runs 0 to 1.54 s, where she strains against her vow's chains, and `SovereignWu_P2_Transform` runs 1.54 to 2.8 s, where the chains break, she arches with her arms flung wide, and she settles into the P2 idle's first pose. BossAnimations.syncPhase plays them in that order, as it does for Shen.
- **Axes:** the glTF export keeps Blender bone frames, so a pose bone's basis rotation is exactly the Roblox Bone.Transform (checked offline by `work/wu_anim/axis_check.py`: 30 degree test turns read back exactly). In Blender, +X is her left, -Y her front and +Z up.
- **Joint rules:** rotation only. No bone translates or scales, so tools/test_animation_rigidity.py passes on every clip. Each limb turns under its parent. Secondary chains (sleeves, robes, collar, crown strings) follow with lag and drag on their tilt axes only, under a 22 degree soft cap. The charms, orbs and halo sway on a 4 s period.
- **Pipeline (`tools/animation/wu/`, copied from the Shen pipeline's approach, not shared with it):** `wu_rest.py` dumps the rest bones from Blender into `data/rest_p<n>.json`. `wu_clips.py` authors and bakes the clips with numpy, checking per-bone limits, rotation validity, pops and the loop seam. `wu_review.py` and `wu_sheet.py` render EEVEE review frames and contact sheets. `wu_export.py` writes `assets/animations/sovereign_wu/*.rbxmx` and `manifest.json`, with the pose-tree layout taken from `data/layout.json`. `wu_publish.py` uploads with a KeyframeSequenceProvider read-back, and `--register` merges the ids into AsuraBossAnimations.
- **Contacts:** `BossAnimationRules.Contacts.SovereignWu` (Strike 0.5, SoulSpears 1.25, StarlessSingularity 1.8, BloodflameRitual 2.5) belongs to Combat Systems. It landed in 82b8a4ad on claude/combat-systems-8be57a and reaches mainline with Combat's next checkpoint, so this branch never adds a copy of it. test_boss_presentation pins each contact to her catalogued windup. Still to check once the ids register: that each clip's release or impact key sits on its contact time.
- **Studio probe (queue 24a, 8 Dec 13:17 to 13:19, Development v486, digest unchanged, nothing saved):**
  - Each template's main MeshPart is `model`, whose `modelMotor6D` drives RootPart, with the bones under RootPart.
  - A registered test clip keyed `model > RootPart > Root > Hips > Spine1 ...` turned Spine1 by 30.00 and the Head by 20.00, and nothing reached the actor's R15 Neck.
  - Every bone's rest rotation in Studio equals the Blender dump exactly.
  - The clips use that layout (`tools/animation/wu/data/layout.json`), and all 12 pass `tools/test_animation_rigidity.py`. Each attack clip has a key on its contact time.
- **Review renders (8 Dec 13:37; EEVEE contact sheets in `work/wu_anim/review/p<n>/sheet_*.png`, local):** every clip shows a wind-up before its contact, with the staff and free hand leading. Robes and sleeves follow behind. Staging reads from the quarter view.
- **Mesh defect the renders found, and its fix:** the supplied sculpt fuses the staff to the robe, and the sleeves and forearms to the hips and chest. The rig binds each side to its own bone, so once a clip moves the arm or staff, the bridging triangles stretch into "rungs" (up to about 4 studs in P2 BloodflameRitual). That was confirmed on the uploaded glbs by numpy skinning, not only in Blender.
  - `tools/animation/wu/wu_split_staff.py` degenerates those triangles in place. It cuts any staff or orb triangle joined to anything but the hand. It cuts forearm, hand and sleeve triangles joined to the torso or robe when they stretch over 0.08 glb units in any baked frame, and upper-arm triangles over 0.3, so the shoulder seam stays whole. That is 1,058 triangles in P1 and 1,014 in P2.
  - Vertices, UVs, byte size and maps are unchanged, and the rest pose renders identical.
  - Robe-to-robe seams keep their stretch of up to about 0.3 units, which reads as cloth.
  - Run the cut again after any clip change: it measures against the current bakes.
- **Studio 24b (8 Dec 14:41 to 15:22, Development v499, synced to 31e3fdad, digest 398 / 5,874,473 / 941566980):**
  - **Templates:** both are rebuilt from the cut rigs (P1 138195499610329, P2 80222861200875). Exactly the 9 sub-meshes per phase that `wu_split_staff.py` cut have new MeshIds; Roblox gives the untouched ones the same ids as before. `BossTemplateCheck` does not apply, because its R15 limb checks are for humanoids; the skinned contract passes in PreSaveAssetCheck (53) and `tools/qa/WuTemplateClipCheck.luau`.
  - **Clips:** all 12 are uploaded and registered in AsuraBossAnimations, with ids in `assets/animations/sovereign_wu/published.json`, and all 12 read back. The first P1_Strike upload failed its read-back and was uploaded again; the orphaned first asset is unused. Read clips back with AnimationClipProvider: after a test session, KeyframeSequenceProvider returned an empty cached sequence for a good id.
  - **Single client (harness `tools/qa/WuCourtMultiClient.*`): 6/6.**
    - She spawns in the Starless Observatory wearing P1 and attacks 9 times. Each move plays its own clip on the client, and a melee Pursuit plays Strike.
    - Repeated clips are at about 0.32 s at the +0.3 s sample; each clip's first play still reads 0.000 there (asset load).
    - Her Transform plays P1_Transform into P2_Transform, swaps the skin to the P2 template, and 5 attacks follow.
  - **Iron Bull close-up (Twin Sentinels court): 3/3.** His own clips play, and the amber eye and shield sigil show.
  - **Two players: 6/6**, and both clients saw the same clips through the Transform. This was functional only.
  - **Video:** recorded, with the agy critique in `work/wu_anim/play24b` (local). agy saw no rungs or detached limbs. It could not confirm her wind-up or the Bull's feet: the court is very dark at that time of day, and agy samples 1 fps. A brighter, closer recording is still owed.
- **Observatory kit facing (same probe):** VesperholdKit.place centres each piece's footprint on its foot, and the import mirrors Blender X, so Blender +Y lands on +Z. The snapped pier's shaft stands 8.85, -7.54 off centre, and the broken rib springs from 16.17, -0.69. Overworld's `OBS_*` constants carry these numbers.

**For other agents (skinned-boss clips):** key the skin bones, never R15 limbs. A Weight-0 pose is an unkeyed container, so the path from the main MeshPart down to Root carries no motion. Cut a transformation at the server's reveal into a P1 clip and a P2 clip. Put lag on cloth tilt only; yaw drag on a hanging sleeve shears it, and the rig shears past about 35 degrees of arm turn.

## Still to do

- Sound effects: ElevenLabs inside the included characters (check usage first). Each new sound needs the agy-worker audit, which is out of quota until about 9 Dec.
- Wu animation clips: in the game since Development v499 (24b). Owed: a brighter, closer recording to confirm her wind-ups and the Iron Bull's feet.
- `observatoryDressing` now wears the kit pieces, landed with the clips (38 MeshParts outside BiomeDressing.Budget).
- Sound: elevenlabs-sfx owns the twelve `Wu_*` cues (agreed 8 Dec); WuEffects wiring follows their upload.

## Scripts

- `tools/blender/boss_import/fit_sorceress.py`, `rig_sorceress.py` and `wu_props.py`: the survey, fit, rig and props.
- `tools/blender/landmarks/starless_observatory.py`: the kit, run with `SO_MODE=low|clay|bake`. Set `VESP_PYTHON` to a real Python for the contact sheet; the WindowsApps `python3` stub fails it.

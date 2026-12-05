# Sovereign Wu (Hester, the Starless Oracle): handoff, 5 Dec 2026

Session 709512818842. The court, the route and the client presentation are in the game build. The two body models are rigged, baked and exported, and wait on the creator's consent to upload.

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

## Remaining Studio steps

1. Upload P1 and P2, read back the mesh and map IDs, and record them here.
2. In Studio (claim `work/studio.lock`), import each rig and run `tools/qa/BuildBossTemplate.luau` with this Config:
   - TemplateName `AsuraBoss_SovereignWu_P1` / `_P2`.
   - Scale: about 1.9 units tall, so roughly 3.2 studs per unit like the Titan; check against the roster's 1.2.
   - The baked Maps.
   - OwnsWeapon true (the staff is part of the body).
   - SoleDrop from the read-back: she hovers, so set it to the levitation gap, not her feet.
3. Run `tools/qa/PreSaveAssetCheck.luau`, remove `ServerStorage.StylAnimator`, then Play:
   - single client: the court gate, the fight, phase 2 prewarm with no gap, the orbits and the move VFX;
   - two players.
   Record the two results separately. Save to Roblox, Development 118614906972571 only. Never Publish.
4. Sound effects: ElevenLabs inside the included characters (check usage first). Each new sound needs the agy-worker audit, which is out of quota until about 9 Dec.

## Scripts

- `tools/blender/boss_import/fit_sorceress.py`, `rig_sorceress.py` and `wu_props.py`: the survey, fit, rig and props.
- `tools/blender/landmarks/starless_observatory.py`: the kit, run with `SO_MODE=low|clay|bake`. Set `VESP_PYTHON` to a real Python for the contact sheet; the WindowsApps `python3` stub fails it.

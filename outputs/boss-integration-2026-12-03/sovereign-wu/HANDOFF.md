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
- **Tests.** test_biome_dressing: no new failures (the five MountainAscent plan failures predate this work and belong to the Storm Trail terrain). test_wu_court 28/0, test_wu_effects 43/0, test_wu_orbits 118/0, test_twins_court 163/0, test_cutover 580/0, test_overworld_data 5783/0.

## Waiting on the creator

1. **Upload consent** for the two body models (Roblox asset uploads):
   - `work/boss_import/wu/upload_p1/`: SovereignWuP1_Rig_Geo.glb (18.6 MB, 16 chunks of at most 17.5k tris, 43 bones) plus the diffuse and roughness maps. Use `bake_p1/T_SovereignWuP1_normal.png` as the normal map, not the export's copy.
   - `work/boss_import/wu/upload_p2/`: SovereignWuP2_Rig_Geo.glb (19.3 MB, 15 chunks) plus maps. The normal map is `bake_p2/T_SovereignWuP2_normal.png`.
   - Slight decimation (allowed for supplied boss sculpts). Matched source, decimated and baked stills are in `work/boss_import/wu/bake_p1_sheet.jpg` and the `bake_p*/beauty_*` files.
2. **The Starless Observatory kit** (six pieces, 2048 maps, no decimation), in `assets/source/landmarks/starless_observatory_kit/`:
   - Pier, PierSnapped, Rib, RibBroken, Armillary and Balustrade.
   - Contact sheet: `renders/Observatory_bake_sheet.jpg`.
   - Upload, register in a kit registry, then swap `observatoryDressing` to Kit pieces.
3. **Pushing the inspiration JPGs.** `inspiration/` is held out of git. The arena prompt drew on the creator's mood screenshot (commercial; it stays local), so it needs a yes before it goes into the public repo.

## After consent, in order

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

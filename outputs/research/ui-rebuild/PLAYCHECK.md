# UI rebuild: Play checks

The single-client and two-player results are recorded separately, as the project rules require.

## 4 December 2026, Development v309

**Build in Studio.** Every client script from c668bd5 matched HEAD, checked by source hash:
- InterfaceController, DuoBars, CharacterCreation, InputController, LedgerPanel, HearthScene and the client Bootstrap;
- the shared InputMap and HearthScene modules.

**Fix made before the run.** `ReplicatedStorage.AsurasPath.Shared.ArenaFaces` was missing, because the boss session's partial sync (42b3810) did not include it. `BossArenas` requires it, so the Play server failed to boot (`AsuraReady` stayed false). I added it from HEAD (hash 383216067). No other shared module was missing against `default.project.json`.

**Not in Studio.** The orchestrator's later commit 9b44452 (loading follow-up) is not synced. Bootstrap.server and OverworldService were left as they were.

### Single client

| Check | Result | Evidence |
| --- | --- | --- |
| Server boot | Pass. Ready in 1.71 s. No script errors in the console. | Boot line `[Asura] Boot 1.71s to ready` |
| Title | Pass. The loading plate dissolves into the live field. The mesh torii, pampas and drifting leaves render. The name and "Begin Journey · Settings" fade in. | `captures/title_playcheck_2026-12-04.mp4` (about 14 s), `captures/title_playcheck_2026-12-04.jpg` |
| Settings from the title | Pass for rendering: lacquer panel, gilt corners, Camera and Accessibility rows. See note 1. | Screenshot in session |
| Begin Journey with Up then Return | Pass. The title gives way to the appearance screen. | |
| Creation corner scrim and hint | Pass. The bottom-right shade sits behind "Enter the Path", and the hint "Change it later from the Respite menu." reads clearly over the bright floor. | `captures/creation_scrim_playcheck_2026-12-04.jpg` |
| Return confirms creation | Pass. The prologue card follows: "The celestial pillars shattered. The Abyss awoke." | |
| Combat HUD | Pass. The cinnabar health trough reads 100 / 100, with the posture hairline, stamina and Qi split, flask gourd, level, 500 essence, key row, compass, minimap, objective card and the Arts and Arsenal seals. | `captures/hud_playcheck_2026-12-04.jpg` |
| Ledger reading panel | Not run in Play. It needs the Grave Robber camp. `tools/test_ledger_panel.luau` covers it (29 checks). | |
| Twins tag after streaming, BossPaid banner, party prompt pad | Not run in Play. These need a Twins fight, a boss kill with a payout, or a gamepad. Lune suites cover them: `test_ui_rebuild`, `test_boss_paid_banner`, `test_party_rules`, `test_input_map`. | |

Notes:
1. Studio's synthetic mouse clicks did not reach the Settings footer's Back button, and the synthetic Escape did not close the panel. I hid the panel from a client script so the title loop could resume, which proves the title waits on `window.Visible` as its code says. Whether Back works for a real player was not proved in this run. Fixed and checked on 4 December, fifth pass, below.
2. On the creation screen, the queue hair and the face wrap render as dark noisy blocks. That is character art, not UI. It is noted here for the art loop.
3. Place data asks for asset 203785492 with the wrong content type, three times at boot. It is not in `src/` and predates this work.

### Two players (StudioTestService, 2 local clients)

The harness was `tools/qa/UiMultiClient.server.luau` and `.client.luau`. It was injected in memory, removed before the save, and never saved. **14 of 14 checks passed, 0 failed.**

| Check | Client -1 | Client -2 |
| --- | --- | --- |
| Both players joined, both characters spawned, both clients booted | Pass | Pass |
| Both clients reported within 60 s | Pass | Pass |
| `ReplicatedFirst.AsurasTitle.TitleKit` has its 5 MeshParts | Pass | Pass |
| Title ran (loading, AsuraTitle and AsuraTitleScene all seen) | Pass | Pass |
| Forged HUD present (AsuraHUD > Vitals > HealthValue) | Pass | Pass |
| HUD health matches its own fighter (100 / 100 against the server's 100 / 100) | Pass | Pass |
| Own character's attire and looks match the server (23 pieces; Tan, Crop, White wrap, no accessory) | Pass | Pass |
| The other player's character matches the server | Pass | Pass |
| No other player's private GUI visible | Pass (no leaks) | Pass (no leaks) |

Info:
- Both players had the same health (100), so the own-versus-other health check cannot tell them apart in this run.
- At report time both clients were still on the title, with the loading plate and title GUI present. Neither client pressed Begin Journey, and no `AsuraCreation` GUI was open.

Saved to Roblox as Development v309, with `ServerStorage.StylAnimator` absent. Never published.

## 4 December, second pass: party strip and title legibility (Development v324)

### Party strip, single client

Pass. In a solo session the strip hides, as it should with no party. With party attributes set by hand and the second member not in the server, both rows read "Away" and are dimmed. Evidence: `captures/party_strip_single_absent_2026-12-04.jpg`.

### Party strip, two players (StudioTestService, 2 local clients)

The harness was `tools/qa/PartyStripQA.server.luau` and `.client.luau`. It was injected in memory, removed before the save, and never saved. Studio test players are not friends, so the harness writes the three attributes PartyService would write. The health each client reads is the real replicated fighter. **16 of 16 checks passed, 0 failed.**

| Round | Check | Result |
| --- | --- | --- |
| 0, no party | Both clients hide the strip | Pass |
| 1, party of two | Each client shows one row naming the other player, and no second row | Pass |
| 1 | The leader tag shows only on the non-leader's client | Pass |
| 1 | Both clients show the other at full health | Pass |
| 2, B at 30 % | The leader's client sees B's trough at 30 %, and B still sees the leader at full | Pass |
| 3, B at 0 | The leader's client reads FALLEN over an empty trough | Pass |
| 4, disbanded | Both clients hide the strip | Pass |
| Setup | Both players joined, fighters exist, both clients booted | Pass |

Placement (info): the strip sat at x 311 to 461, with the vitals plate starting at x 479. That is the left-of-plate placement with an 18 px gap. The full-screen layer stayed hidden in this run because both clients remained on the title. The rows were read from the GUI tree, not seen on screen.

### Title legibility fix

Pass at graphics Level21. The name holds against the sunset, and the unfocused menu items read in Bone. Evidence: `captures/title_legibility_fix_q21_2026-12-04.jpg`.

**New finding:** at Automatic quality on this machine (Level02), the title field draws nothing behind the menu. The torii, the pampas and the ground are all missing, leaving an empty plain under the sky. Evidence: `captures/title_low_quality_level02_empty_field_2026-12-04.jpg`. The field is fine at Level21. Fixed in the next pass, below.

### Studio hygiene

Rojo had synced the uncommitted working-copy `WorldService.luau` into Studio. I restored it to HEAD (hash 351395954) before saving. WorldService, TitleScreen, the client Bootstrap and PartyStrip all matched HEAD at save time. QualityLevel was returned to Automatic, `ServerStorage.StylAnimator` was absent, and the QA harness was removed. Saved to Roblox as Development v324. Never published.

## 4 December, third pass: the title field at low graphics quality

Cause: the title camera is Scriptable, and `src/loading/TitleMotion.luau` set its CFrame every frame but never its `Focus`. Focus stayed at the spawn, about 24,000 studs from the title field. Roblox keeps geometry and lighting detail near Focus, so at low quality it dropped the whole field.

Fix: the title's render step now holds `camera.Focus` on the torii. `tools/test_title_scene.luau` has a new check, "step holds camera Focus on the torii". It failed before the fix (73 passed, 1 failed) and passes after it (74 passed, 0 failed).

Play, single client, at Level02: Focus sits on the torii (282.5 studs from the camera). The torii, pampas, leaves and ground all render. Evidence: `captures/title_low_quality_level02_focus_fix_2026-12-04.jpg`, against the empty plain in `captures/title_low_quality_level02_empty_field_2026-12-04.jpg`. At this quality the near ground reads close to black because the low-quality lighting has no shadow or fill. The field is still readable. Level01 could not be tested: Studio returns it to Level02, so Level02 is the lowest this PC can check. A real low-end phone is still owed.

## 4 December, fourth pass: the title ground at low quality

Cause: the place sets a MaterialService base override on Grass (`AsuraMeadow`), and its texture is dark. That texture multiplies each part's tint. The title's ground, mound and 240 wedge "GroundTuft" pieces were Grass with dark tints, (96, 78, 52) and darker. At Level21, sun rays, bloom and atmosphere glare lift the frame. Level02 has none of these, so the ground averaged about (10, 8, 6), and the tufts' backlit faces read as black shards whichever way they were turned. Studio trials at Level02, one variable at a time:
- SmoothPlastic ground was clearly brighter. This proved the light was arriving and the material was the dark part.
- A tint of (200, 165, 115) on Grass lifted the field to a warm brown: `captures/title_ground_lifted_tufts_q02_2026-12-04.jpg`.
- Brighter tuft tints, and turning every tuft toward or away from the camera, still left dark shards.
- With the tufts gone the foreground is clean.

Fix (orchestrator decision, creator may overrule): `src/loading/TitleScene.luau` sets the ground and mound tint to (200, 165, 115) and drops the wedge tufts. The painted pampas clumps already carry the foreground. Two new checks in `tools/test_title_scene.luau`, "no wedge ground tufts" and "ground tint is bright enough for the meadow texture", failed before the fix (74 passed, 2 failed) and pass after it (76 passed, 0 failed).

Play, single client, with the committed code: at Level02 there are 0 tufts and the field is a readable warm brown (`captures/title_ground_lifted_no_tufts_q02_2026-12-04.jpg`). At Level21 the field reads as sunlit ground rather than a dark void (`captures/title_ground_lifted_no_tufts_q21_2026-12-04.jpg`, taken during the trial with the same tint and no tufts).

## 4 December, fifth pass: Back from the title's Settings

Bug: the title opened Settings through the Respite menu. Back (the button, ButtonB and Backspace) then showed the Respite main page instead of returning to the title. That page offers World map, Codex, Training and other routes that don't apply before the player has a character.

Fix, built by codex-worker and reviewed here:
- `src/client/Controllers/PauseMenu.luau` has `OpenSettings(fromTitle)`. When Settings was opened from the title, Back reverts unsaved changes and closes the window, and the title resumes. Inside the game, Back still returns to Respite Main.
- `src/client/Bootstrap.client.luau` calls `pause:OpenSettings(true)` from the title.

New test, `tools/test_title_settings_back.luau`: it failed before the fix (16 passed, 7 failed) and passes after it (23 passed, 0 failed). test_ui_rebuild (94/0) and test_device_layout (90/0) also pass.

Play, single client: from the title, Down then Return opened Settings with Main hidden (`captures/title_settings_open_2026-12-04.jpg`). Backspace closed the window and the title came back with Settings focused, and Main was never shown (`captures/title_settings_back_returns_2026-12-04.jpg`). The in-game path (Respite > Settings > Back) is covered by the test only. It was not played.

## 4 December, sixth pass: handover, title two-player at HEAD, Settings Back by mouse and gamepad, friend probe

Studio session under `work/studio.lock` (a2b87bb1, claimed 21:21, released 21:36). Before any Play, all 366 mapped scripts matched HEAD ddc85e0 by source hash. No source changed between ddc85e0 and 516cd59, and the only working-tree change in `src` is the loading fix below.

### Single client

**Handover, loading to title (open defect).** The title wash fades in as intended, with no one-frame drop where it appears. Two recordings and plain screenshots all show the same problem. From about 2.5 s to 8.4 s after Play starts, a cyan band lies along the far ground, and the torii reads teal. Then the band goes and the torii turns dark in one frame. The mean frame brightness steps +7.7 at the band's start and −2.7 at its end. These steps, not the wash, fit the title review's "one-frame step". Evidence: `captures/2026-12-04_handover_cyan_band_frames.png` (the frames just before the start and just before the end), `captures/2026-12-04_handover_band_present.jpg` and `captures/2026-12-04_handover_band_settled.jpg`.
- Ruled out by experiment:
  - No instance added near the field, and no change to Lighting, the Atmosphere, the post effects or the camera children during the window.
  - Not the video recorder: the band appears without it.
  - Not the sky's environment map: removing and restoring the sky did not bring it back.
  - Not the camera arriving or new geometry: a second field built 1 s earlier at a new location had no band.
  - Not quality Level04 or Level08 held still.
- Untested lead: the server builds the world in the same Studio process during those seconds (`PerfBudget` reported 24.9 Hz). The band may come from the engine's automatic quality stepping through levels as the frame rate recovers. Owed: find the level or engine state that draws it, and check a live client, where the server runs elsewhere.

**Loading preload (built, reasoned, not proven on a cold cache).** The first recording opened on a default blue sky for a few frames: the title skybox had not arrived when the loading veil lifted. `src/loading/Loading.client.luau` now preloads the field (scene root, the title sky, and the MaterialService overrides for Grass and Slate) before the veil lifts. It caps the wait at 8 s, and the loading text waits for it before dissolving. Two new checks in `tools/test_ui_rebuild.luau` failed before the change (95 passed, 2 failed) and pass after it (97/0). In Studio the content was already cached, so only the absence of the blue sky is shown: the preload's effect on a cold first join is owed.

**Settings Back, real input.** From the title, a real mouse click on Settings opened the Respite settings page and hid the title. A real click on the footer Back button closed the window and brought the title back. ButtonB, sent through Studio's input injection rather than a physical pad, did the same. Respite Main was never shown.

### Two players (StudioTestService, 2 local clients, HEAD plus the loading change)

16 checks passed, 0 failed:
- Both clients ran the title, with the five-piece TitleKit.
- Each HUD shows its own health ("100 / 100"; both players are at 100, so this check cannot tell own from other).
- Each client sees both characters with the server's attire and looks (23 pieces each).
- No private GUI leaks.
- Observed, not judged: both clients still had the loading screen at report time, about 1 s after both were ready. No earlier run recorded this value.

Friend probe: `IsFriendsWithAsync` between local test players −1 and −2 returns false both ways, without error. PartyService's friend rule therefore cannot form a party between Studio test players. I did not add the Studio-only seam (orchestrator decision, creator may overrule). The party strip with two real members is owed: it needs a live pair of friends, or a seam limited to `RunService:IsStudio()` and negative UserIds.

### Studio hygiene

Harness removed, `ServerStorage.StylAnimator` absent, and QualityLevel returned to Automatic in Edit (it had carried Level04 over from a Client test). Saved to Roblox as Development v339. Never published.

## 5 December, seventh pass: flowers and the engraved wordmark (Development v370)

Single client, Studio Play at HEAD 9151bed, viewport 1914 x 801. Creator's request (4 Dec): "the game title font should be more elaborate and intricate, there should be way more flowers as well."

Before Play, Studio was restored to HEAD. Eight scripts had drifted: BiomeDressing, CreatureBones, EnvironmentProfiles, Overworld, WorldService, Bells, BossCloth and BossEffects. They were restored with `tools/qa/studio_sync.py` run from a git-archive snapshot of HEAD; the recheck showed 0 differences. Five identical duplicate scripts were removed: BellSwing, SaltRoadCamp, BellService, SaltRoadCampService and PartyStrip.

- **Flowers.** The field holds 364 FlowerCards (red spider lily, kikyō, patrinia, cosmos) in drifts along both sides of the path. At Level02 they keep full colour, because the cards use LightInfluence 0. The pale pampas in the foreground is softened by the depth of field at Level21.
  - Captures: `captures/2026-12-05_flowers_wordmark_menu_L21.jpg` and `…_menu_L02.jpg`.
- **Wordmark on the menu.** It is crisp at both levels.
  - Phone size: the menu's UIScale at its 0.55 floor gives a wordmark 341 x 64 px. It reads at that width, inline engraving and centre rule included.
  - Captures: `captures/2026-12-05_wordmark_phone_341px_actual.png` (true pixels), `…_341px_x3.png` (enlarged 3x with nearest-neighbour scaling) and `…_phone_scale055_full.jpg`.
  - This was a 0.55 scale in the Studio viewport, not a device emulator.
- **Wordmark on the loading plate.** A copy of the plate was frozen by a temporary ReplicatedFirst helper, removed before the save.
  - Captures: `captures/2026-12-05_flowers_wordmark_plate_L21.jpg` and `…_plate_L02.jpg`.
  - **Open finding:** the plate's wordmark sits 75 px lower than the menu's, so the setting sun lands right behind "PATH". At Level21 the bloom softens "TH". Lift the plate's wordmark or deepen the plate's wash there.
- **Style note** for the creator: the wordmark leans toward Western wood type.
- **Save checks.**
  - QualityLevel was reset to Automatic in Client and Edit. Edit had been left at Level04.
  - PreSaveAssetCheck PASS (49 checks). StylAnimator was absent.
  - Saved to Development v370, never published.
- **Defect at HEAD** (another session's area): default.project.json maps neither `src/shared/ArenaFaces.luau`, which BossArenas requires, nor `src/client/Controllers/WyrmEffects.luau`. The Studio copy of ArenaFaces matches HEAD and was kept.
- **Still open:** the cyan handover band and the party seam (Studio test players are never friends).

## 5 December, eighth pass: a fuller field in a strong wind (Development v395)

Single client, Studio Play at HEAD cdb2bb3 plus this change. Creator's request: "the loading screen should have more flowers, there is empty space, also some strong wind flowing such that flowers are always swaying violently".

- **More flowers, within budget.** Past the near band, cards carry two or three painted clumps on one SurfaceGui. The field now holds 704 clumps on 267 cards, up from 374 on 374.
  - Thirteen new drifts fill the bare ground: just before the lens, the left foreground under the hint, the path's edges, the right foreground, both midfield flanks and the far band either side of the torii mound.
  - The scene is 1,962 instances against its 2,000 cap. The flower share is capped at 1,240.
  - Capture: `captures/2026-12-05_wind_flowers_plate_L21.jpg`.
- **Strong, constant wind.** Flower cards now lean with the pampas: 476 cards in one `BulkMoveTo` a frame, which creates no instances and redraws no SurfaceGui.
  - The wind combines a steady downwind lean, gust fronts at 14 studs/s, a slow gust envelope, a per-clump flutter rate and a small twist. MaxSway is 0.6 rad.
  - Tests check that every point swings at least 0.2 rad within 8 s and that neighbours stay out of step.
  - Reduced motion keeps 30% of the sway.
  - Clip: `captures/2026-12-05_wind_flowers_plate_L21.mp4` (13 s).
- **On the wind.** New WindPetals (spider-lily red, kikyō violet, cosmos pink) and PampasFluff streams join faster, denser leaves. At Level01 the engine thins the particles; the leaning cards carry the wind there.
- **Minimum graphics.**
  - Capture: `captures/2026-12-05_wind_flowers_plate_L01.jpg`. Flowers keep full colour and the title stays readable.
  - The wind maths measured 0.24 ms a frame for 476 cards on this PC.
  - Studio Play ran at about 15 fps at both Level21 and Level01. That is Studio's server, client and capture load, not a phone figure; check on a real phone.
- **Save checks.** PreSaveAssetCheck PASS (52 checks); StylAnimator absent; QualityLevel back to Automatic in Client and Edit; the temporary plate helper removed.
- **Still open:** the cyan handover band showed again, along the horizon about 5 s in. The sun still sits behind "PATH" on the plate.

## 5 December, ninth pass: sun, handover band, left strip and the broken spear (Development v401)

Single client, Studio Play at HEAD 806f271 plus this change. Orchestrator: move the sun clear of "PATH", remove the cyan handover band at its source and fill the thin strip left of centre. Creator, mid-pass: "maybe a rusted sword sticking out as half broken spear with a red ribbon attached to the top that also sways and moves with the wind".

- **Sun.** The title origin turns 70° instead of 55°, so the low sun sits right of "PATH" and below its rule. The wordmark reads against open sky, and the light still rakes across the field toward the lens.
- **Handover band: found and fixed.** The server's Sky (`AsuraSky`), Atmosphere and Lighting values replicate in the first 0.3 s. They sat beside the title's until the once-a-second refresh parked them, about 3 s in. That lit the field from a daylight sky: a cyan sheet along the far ground and a teal torii from about 5 s to 10 s.
  - A 0.1 s probe of Lighting, Sky, Atmosphere, Terrain and descendant counts timed the swap. In three runs on the old code, horizon green stepped from about 100 to 145 at 2.5 to 3 s on video and settled near 7.5 s. Lighting changed at no point during the band.
  - The fix: `TitleScene.build` now listens to `Lighting.ChildAdded` and `Lighting.Changed`. It parks a late Sky or Atmosphere, and reasserts the title's values, on the next deferred step. The server sky now leaves at 0.33 s.
  - With the fix, one recorded run shows no step at all: horizon green stays at about 112 from 2 s on. Capture: `captures/2026-12-05_handover_band_before_after.jpg` (top: old code at 5 s; bottom: the fix at 4 s).
  - The band was timing-dependent before, so one more clean run on a live client would close it for good.
- **Left strip.** Four drifts (hagi, kikyō, cosmos, higanbana, ominaeshi) fill the strip under the title. Two-clump cards now start at depth 14 instead of 60, and the left third thins by 15% instead of 30%.
- **Broken spear, rusted jian and red ribbon: first cut rejected, rebuilding.** A first version built from Parts (a splintered shaft with a red knot, a jian, and two red Beam ribbons bent by the flowers' wind) stood 30 to 38 studs out beside the path.
  - The creator rejected it: "they look absolutely terrible, the quality is garbage, they need to be much larger and appear at the forefront of the screen".
  - Its captures are kept as the record: `captures/2026-12-05_relics_menu_L21.jpg`, `captures/2026-12-05_relics_menu_L01.jpg` and `captures/2026-12-05_relics_ribbon_L21.mp4`.
  - **Now.** `TitleScene` clones `SM_TitleRelic_Spear` and `SM_TitleRelic_Jian` from the TitleKit and stands them in the foreground, their feet below the frame: the spear right of the torii at 14 studs, the jian left of the path at 11 studs. The ribbon Beams hang from the spear mesh's `RibbonKnot` attachment and keep the wind motion.
  - Without the kit meshes nothing is drawn. There is no Part stand-in.
  - **Meshes.** An Opus subagent is building both as Blender hero meshes (`tools/blender/ui/title_relics.py`, 2048 maps) for upload into the kit. v401 carries no relics yet.
- **Tests.** test_title_scene 94/0. New checks: kit relics placed with no Parts, two wired ribbons, the ribbon moves and keeps its length with no new instances, no relics without the kit, and a late server Sky parked at once. test_ui_rebuild 100/0.
- **Save checks.** PreSaveAssetCheck PASS (52 checks). StylAnimator absent. QualityLevel back to Automatic in Client and Edit. The band probe removed. Studio matched HEAD plus this change. A Play smoke run of the saved code showed the title sky and atmosphere only and no new errors. Saved as Development v401. Never published.
- **Still open:** the hero relic meshes, then their Play captures at Level21 and Level01. The near depth of field may need easing so the foreground relics stay crisp. Smoothness on a real phone also needs checking.

## 6 December, tenth pass: hero spear and jian in the foreground (Development v405)

Single client, Studio Play at HEAD f6d2396 plus this change. The creator rejected the Part-built relics and asked for them "much larger" and "at the forefront of the screen", built with an Opus subagent.

- **Meshes.** The Opus subagent built both relics in Blender (`tools/blender/ui/title_relics.py`, procedural only, 2048 maps, no third-party sources) and uploaded them into the TitleKit, which now holds 7 pieces.
  - `SM_TitleRelic_Spear`: a splintered, rust-banded shaft with a broken head, 12,370 tris. A `RibbonKnot` attachment marks where the ribbons tie on.
  - `SM_TitleRelic_Jian`: a rusted jian with a guard, tassel and pommel ring, 15,278 tris, with a metalness map.
  - Blender renders: `captures/2026-12-05_relic_spear_render.jpg` and `captures/2026-12-05_relic_jian_render.jpg`.
  - At upload, moderation still showed the spear's roughness map and the jian's metalness map as "Reviewing". They rendered in this Play check.
- **Placement.**
  - The spear stands at scale 1.4, 10 studs out and right of the torii, with its foot below the frame. It reads as a dark foreground silhouette against the higanbana, and its two red ribbons stream on the field's wind.
  - The jian stands at scale 1.7, 19 studs out, on the path's left verge, right of the sun's glare. Its hilt and guard read against the hazy far ranges.
  - Pampas cards and flowers no longer spawn on the line of sight to the jian.
  - Near depth-of-field intensity is now 0.12, down from 0.35, so the foreground relics stay crisp.
- **Captures.**
  - At Level21 (`captures/2026-12-06_hero_relics_menu_L21.jpg`), both relics read and the sun glare washes the field gold.
  - At Level01 (`captures/2026-12-06_hero_relics_menu_L01.jpg`), both read as dark silhouettes. The ribbon flattens into a thin red arc, still clearly a ribbon.
  - Ribbon motion: `captures/2026-12-06_hero_relics_ribbon_L21.mp4` (8 s, cropped).
- **Tests.** test_title_scene 94/0 and test_ui_rebuild 114/0, whose kit count is now 7.
- **Save checks.** PreSaveAssetCheck PASS (52 checks). StylAnimator absent. No QA_ instances. QualityLevel back to Automatic in Client and Edit. Studio scripts matched HEAD plus this change (0 differ). Saved as Development v405. Never published.
- **Still open.**
  - The creator's look at the relics.
  - One more clean live-client run for the handover band.
  - Smoothness on a real phone.

## 6 December, eleventh pass: a fallen battlefield, a full foreground and a cloth ribbon (Development v407)

Single client, Studio Play at HEAD a44edd5 plus this change. Creator: "add some more details now, determine what is best and fits the game aesthetic"; "add more surrounding flowers, need to really fill up the foreground"; the red ribbon's "movement physics need work and the colour is too vibrant, it should be a more sordid red colour and also longer".

- **Creator decision (6 Dec, via the orchestrator).** Asked "Keep the spear and jian like this, or make them bigger?", the creator answered "Keep as is". The hero spear (scale 1.4, 10 studs out) and jian (scale 1.7, 19 studs out) keep their v405 size and placement; do not resize them.
- **Detail chosen: an old battlefield.** Eight more weapons stand in the midfield, leaning and sunk in the grass 26 to 110 studs out, tips breaking the skyline on the way to the torii. They reuse the two approved hero meshes at scales 1.2 to 1.4, so there are no new uploads and the art standard stays the same. Each was placed in screen space, clear of the menu, the torii column and the path. Only the hero spear keeps a ribbon knot.
- **Foreground flowers.** Six new drifts pack the band 14 to 26 studs out, edge to edge and taller than the field, so they rise into the bottom of the frame. The drift list now runs near to far, so the flower instance cap trims the far band (flowers about 10 px tall) instead of the lens edge. The scene stays under the phone budget: 1,980 of 2,000 instances.
- **Ribbon.**
  - **Colour.** Dried oxblood (64, 18, 17), greying to (46, 23, 20) at the tail, fully lit, so it no longer glows.
  - **Length.** 9.5 and 7.5 studs, up from 5.6 and 4.2.
  - **Motion.** Each ribbon is now a 9-point verlet chain in the spear's space. Gravity and drag act toward moving air, and a flutter wave in the air runs from the knot to the tail, growing along it, mostly in the screen plane. It droops to about 40° in a lull and streams to about 65° in a gust. Two Beams per ribbon meet smoothly at a middle knot, and the tail narrows as if turning. It is simulated for 3 s before the first frame.
  - **Bug fixed.** The ribbon took the field wind as a world direction, but the field's wind is relative to the title origin, which is turned 70°. That pointed it at the lens, where its flap was invisible. It now flies across the frame.
- **Captures.** `captures/2026-12-06_title_details_L21.jpg`, `captures/2026-12-06_title_details_L01.jpg` and `captures/2026-12-06_ribbon_cloth_L21.mp4` (10 s, cropped). At L01 both ribbons read as long dark curves, and the fallen weapons read across the field.
- **Tests.** test_title_scene 99/0. New checks: eight fallen weapons with no knot, a dull oxblood colour, the ribbon lengths, the chain keeping its length, and a probe chain that streams near flat in a full gust and sags lower but still trails downwind in a lull.
- **Save checks.** PreSaveAssetCheck PASS (52 checks). StylAnimator absent. No QA_ instances. QualityLevel back to Automatic in Client and Edit. Studio scripts matched HEAD plus this change (0 differ), which supersedes the stale TitleScene sync flagged in a44edd5. Saved as Development v407. Never published.
- **Still open.**
  - The creator's look.
  - One clean live-client handover-band run.
  - Smoothness on a real phone.

## 7 December: the handover band is gone on a live client (Development v407)

Studio was closed, so the run used a fresh Studio session cold-opened from the cloud save of Development v407, with no Rojo sync and no edits. It was one Play on a single client, recorded from the start.

- For the first 9 s the screen is the loading veil. From 9.5 s, when the field appears, to the end of the recording at 24 s, the far ground (36 to 60% across, 55 to 60% down) holds a steady warm brown of about (54, 34, 18). Green and blue stay 20 and 36 below red in every half-second frame, with no teal step. Before the fix, horizon green stepped from about 100 to 145 at 2.5 to 3 s.
- Frames from 9.5 s to 15 s show no cyan sheet on the far ground and no teal torii. Capture: `captures/2026-12-07_handover_band_clean_v407.jpg`.
- Lighting held only `AsuraTitleSky` and `AsuraTitleAtmosphere` at 12 s, so the server's Sky and Atmosphere were parked.
- Finding, not changed: the server's `CB_ColorCorrection`, `CB_Bloom` and `CB_SunRays` stay enabled in Lighting under the title's own camera effects. Every approved title capture includes them, so the look the creator approved already has them.
- The handover-band item is closed. The phone smoothness check is the creator's to run on a real phone.

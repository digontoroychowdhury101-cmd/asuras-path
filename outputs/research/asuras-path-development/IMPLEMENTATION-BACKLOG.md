# Asura's Path implementation backlog
2026-12-02
One row per actionable finding in the 17 R&D reports under `outputs/research/asuras-path-development/`, checked against the working tree on `ux/onboarding-overhaul` (HEAD 41fc556, R&D work uncommitted) at 03:35 AEDT, with statuses rechecked at 08:15 and 08:40 AEDT, and again on the afternoon of 2 Dec after the creator's calls. DROPPED marks a row that a creator call closed. The row counts below are from 08:40.

## Row counts

| report | rows written | PENDING | DONE | CLAIMED |
|---|---|---|---|---|
| PLAN.md (PL) | 14 | 10 | 4 | 0 |
| audio.md (AU) | 28 | 15 | 13 | 0 |
| audio-hooks-map.md (AH) | 7 | 0 | 6 | 1 |
| economy.md (EC) | 22 | 13 | 8 | 1 |
| genre-research.md (GEN-1 to GEN-22) | 17 | 3 | 1 | 13 |
| genre-videos-agy.md (GEN-24 to GEN-35) | 13 | 6 | 0 | 7 |
| perf-baseline.md (PB) | 4 | 3 | 1 | 0 |
| perf-effects-lifetime.md (LT) | 12 | 1 | 8 | 3 |
| perf-parts-dressing.md (PD) | 8 | 7 | 0 | 1 |
| perf-parts-models.md (PM) | 21 | 15 | 1 | 5 |
| perf-scripts.md (SC) | 23 | 19 | 4 | 0 |
| perf-ui.md (UI) | 24 | 8 | 16 | 0 |
| slice-integration-map.md (SI) | 9 | 1 | 8 | 0 |
| story-grimdark.md (SG) | 21 | 19 | 2 | 0 |
| story.md (ST) | 22 | 17 | 5 | 0 |
| terrain-and-tools.md (TR) | 10 | 10 | 0 | 0 |
| vfx-animation.md (VFX) | 10 | 5 | 5 | 0 |
| `audio/` listing and `audio/normalised/manifest.csv` | 0 | 0 | 0 | 0 |
| **Total** | **265** | **152** | **82** | **31** |

The audio listing and the manifest produce no rows of their own. They are the evidence for Sections 2 and 3.

## How the status column was set
- **DONE:** the working tree shows the fix. Each one was read in the file and in `git diff`. No row is DONE on a report's word.
- **CLAIMED** replaces the brief's IN-FLIGHT, per the lead's check-ins and the PLAN.md wave log. It means running work owns the row:
  - card I: stream guards U1, U2b and U3. Its diffs are in all five of its files, but it has not handed off.
  - card L: the EC-20 and GEN-4 suites
  - card M: the AH-2b hurt cue
  - card N: onboarding and boss win/loss logging (GEN-1, GEN-10, GEN-28a, GEN-28b)
  - card O: six perf leads outside the landmark files (PD-1, PM-A4b, PM-B1a, PM-A6, PM-A7, PM-B5)
  - audit: agy's read-only check of 15 GEN rows, written to `gen-checks-audit.md`. The audit only decides whether each row needs a fix.
- **Finished since 03:35:** card C (PL-M3, LT-C1, VFX-3.1 to VFX-3.5), card G (UI-6b, UI-9, UI-10b, UI-11, UI-13a, UI-13b), card H (LT-C4), card J (PL-M6, EC-11, EC-12, EC-19), agy (GEN-12) and the lead (AU-13, AU-15, the Sell packet shape, and the WorldStateController root fix, LT-U2a). EC-1 needed no change: it holds by design. These edits are in the tree and not committed.
- **Codex:** its cards K1 to K6 exited before doing any work (PLAN.md wave 3). EC-20 and GEN-4 went to card L, AH-2b to card M and AU-13 to the lead. AU-4 is PENDING again, and EC-14 waits for the creator's auction answers.
- **PENDING:** everything else. Where the code shows only part of a fix, the remainder has its own row: PENDING for UI-1b, UI-3b, UI-6c, UI-7b, UI-8b, UI-9b, UI-13c, UI-13d, SC-17b, SI-7b and VFX-4.3, and CLAIMED for LT-U2b.
- **Files:** every cited path was checked on disk. `NEW:` marks a proposed file whose parent folder exists. No cited path is missing.
- **(landmark-owned)** after a path means the landmark session owns that file. Section 1 lists those files and why.

## PLAN.md (PL)

| id | action (one line) | source (report + section) | files touched | kind | risk | Studio verify? | status |
|---|---|---|---|---|---|---|---|
| PL-M1 | Play the bell errand in Studio: Lin's offer, the monk fight, the lift, Gao's ore, Lin's close-out, the bell frame along the road. Run single-client, then multiplayer, and record each separately | PLAN.md: milestones M1; Status "Next" 4 | none | tooling | low: read-only Play check | yes | PENDING |
| PL-M2 | Listen in Studio to the nine combat and forge cues and the forge bed | PLAN.md: milestones M2 | none | audio | none: listening only | yes | PENDING |
| PL-M3 | Finish the Jian heavy sequence, with the release at the 300 ms clip-clock crossing | PLAN.md: milestones M3; Styl Editor record | `src/client/Controllers/FighterAnimations.luau`; `src/client/Controllers/WeaponTrails.luau`; `src/server/CharacterService.luau`; `src/client/Controllers/WorldStateController.luau`; `src/client/Controllers/GameFeelController.luau`; `src/client/Controllers/CombatVfx.luau`; `tools/test_jian_heavy_presentation.luau` | vfx-anim | med: combat presentation and event path | yes | DONE |
| PL-M4 | Hand the Vesperhold shadow pass, the next measured bottleneck, to the landmark session | PLAN.md: milestones M4 | `src/server/Services/GothicCitadel.luau` (landmark-owned); `src/server/Services/VesperholdKit.luau` (landmark-owned) | perf | low: landmark visuals only | yes | PENDING |
| PL-M5 | Voice all 24 dialogue nodes, including Lin's ShenLate after the Feast and Founder tablets | PLAN.md: milestones M5 | `src/shared/NarrativeCatalog.luau`; `src/shared/QuestRules.luau`; `src/server/Services/DialogueService.luau`; `src/shared/PresentationAssets.luau` | story | low: new node, old ids kept | no | DONE |
| PL-M6 | Build Hermit sell-back (economy.md §4, test §7.3) | PLAN.md: milestones M6 | `src/server/ForgeService.luau`; `src/server/ShopService.luau`; `src/server/Services/DialogueActions.luau`; `src/shared/NarrativeCatalog.luau`; `src/client/Controllers/DialogueView.luau`; `src/shared/DialogueRules.luau`; `src/server/Services/DialogueService.luau`; `tools/test_merchant_sell.luau` | economy | med: new Essence source on persistent profiles | no | DONE |
| PL-M7a | Write the auction design: escrow and holds in the leased profile, one listing key per sale, request ids, recovery on rejoin | PLAN.md: milestones M7 | `outputs/research/asuras-path-development/auction-house-design.md` | economy | none: document only | no | DONE |
| PL-M7b | Get the creator's answers to design questions 1 to 4 and 7. Question 7 is the schema bump from 4 to 5 | PLAN.md: milestones M7; auction-house-design.md §9 | none | economy | high: schema bump on persistent profiles | no | PENDING |
| PL-S1 | Before each Save to Roblox, confirm that ServerStorage.StylAnimator and any audition rig are gone | PLAN.md: Styl Editor record, place hygiene | none | tooling | low: place hygiene only | yes | PENDING |
| PL-N1 | Review the wave-2 Handoff Blocks | PLAN.md: Status "Next" 1 | none | tooling | none: review only | no | PENDING |
| PL-N2 | Dispatch the backlog clusters: Opus now, Codex after 04:55, agy when its quota returns | PLAN.md: Status "Next" 2 | none | tooling | none: scheduling only | no | PENDING |
| PL-N3 | Run `ASURA_BUILD_OUTPUT=work/verify.rbxlx bash tools/verify_all.sh` on the integrated tree | PLAN.md: Status "Next" 3 | `tools/verify_all.sh` (run only) | tooling | low: writes work/verify.rbxlx only | no | PENDING |
| PL-N5 | Save to the Development place, add the PROJECT_STATE line, commit explicit paths, push | PLAN.md: Status "Next" 5 | `PROJECT_STATE.md` | tooling | med: shared place; agree a window with the landmark session | yes | PENDING |
| PL-N6 | Write the final R&D report, then return to the landmark loop | PLAN.md: Status "Next" 6 | not named in PLAN.md | tooling | none: document only | no | PENDING |

## audio.md (AU)

| id | action (one line) | source (report + section) | files touched | kind | risk | Studio verify? | status |
|---|---|---|---|---|---|---|---|
| AU-1 | Creator listens to the auditions, loops and limited dialogue and chooses the monk voice | audio.md: headline 1; §9.1; Wave 2 | none | audio | none: listening and choice only | no | DONE |
| AU-2 | Release voice and one-shot sounds at clip length (ClipLength lifetime) | audio.md: headline 2; §6.3 | `src/client/Controllers/SpatialAudio.luau` | audio | low: client sound lifetime | no | DONE |
| AU-3 | Play speech at pitch 1 | audio.md: headline 3; §6.3 | `src/client/Controllers/SpatialAudio.luau` | audio | none: playback pitch only | no | DONE |
| AU-4 | Add Music, Ambience, Sfx and Ui SoundGroups and duck them 4 to 6 dB under dialogue | audio.md: headline 4; §6 table | `src/client/Controllers/SpatialAudio.luau`; `src/client/Controllers/SoundscapeController.luau` | audio | low: mix levels only | yes | DONE |
| AU-5 | Pace the typewriter to the voice clip length | audio.md: §6.2 | `src/client/Controllers/DialogueController.luau`; `src/client/Controllers/SpatialAudio.luau` | audio | low: dialogue pacing | no | DONE |
| AU-6 | Play one voice clip per node and stop it on advance or close | audio.md: §6.1 | `src/client/Controllers/DialogueController.luau`; `src/client/Controllers/SpatialAudio.luau` | audio | low: dialogue only | no | DONE |
| AU-7 | Wire the combat cues: blade clash, deflect, heavy impact on armour, stance break | audio.md: §4 SFX 1 to 2; §6.4 | `src/client/Controllers/GameFeelController.luau` | audio | low: client cues only | no | DONE |
| AU-8 | Loop the low-health heartbeat below about 25% health | audio.md: §6.5 | `src/client/Controllers/SoundscapeController.luau` | audio | low: client loop only | no | DONE |
| AU-9 | Add an AridBasin ambient bed and A/B the mountain wind bed after a listen | audio.md: §4 SFX 5; §6.6 | `src/client/Controllers/SoundscapeController.luau`; `src/shared/PresentationAssets.luau` | audio | low: ambience only | yes | PENDING |
| AU-10 | Loop the forge interior and play AnvilHammer on reinforce | audio.md: §6.7 | `src/client/Controllers/SoundscapeController.luau`; `src/client/Controllers/GameFeelController.luau` | audio | low: client cues only | no | DONE |
| AU-11a | Give each townsfolk resident a Role attribute for barks | audio.md: §6.8 | `src/server/Services/TownsfolkService.luau`; `src/shared/TownsfolkData.luau` | audio | low: one attribute per NPC | no | PENDING |
| AU-11b | Add a client bark player that plays the resident's role bark nearby | audio.md: §6.8 | `NEW: src/client/Controllers/TownsfolkBarks.luau`; `src/shared/PresentationAssets.luau`; `default.project.json` | audio | low: new client module near towns | yes | PENDING |
| AU-12 | Upload and register the approved clips | audio.md: §6 upload step; §9 | `src/shared/PresentationAssets.luau`; `assets/RD_SLICE_AUDIO_UPLOADED.json` | audio | low: asset ids only | no | DONE |
| AU-13 | Give dialogue voices priority in the 32-voice eviction | audio.md: §6 step 6 | `src/client/Controllers/SpatialAudio.luau` | audio | low: eviction order only | no | DONE |
| AU-14 | Normalise dialogue to -20 LUFS | audio.md: §7 | `outputs/research/asuras-path-development/audio/normalised/normalise.py` | audio | none: offline files | no | DONE |
| AU-15 | Credit the ElevenLabs voices (with voice names) and SFX | audio.md: §8 | `assets/CREDITS.md` | audio | none: credits text | no | DONE |
| AU-16 | Confirm the ElevenLabs voice-library terms for each voice used | audio.md: §8 | none | audio | med: licence gate for shipped voices | no | PENDING |
| AU-17 | Confirm Roblox policy on AI-generated voice | audio.md: §8 | none | audio | med: platform policy gate | no | PENDING |
| AU-18 | List every Sound and SoundGroup in a running Studio session | audio.md: headline 6; §9.2 | none | audio | none: read-only | yes | PENDING |
| AU-19 | Hook death and health reads for PlayerHurt and the heartbeat | audio.md: §9.4 | `src/client/Controllers/GameFeelController.luau`; `src/client/Controllers/SoundscapeController.luau` | audio | low: client cues only | no | DONE |
| AU-20 | Record the second-wave lines and the monk voice | audio.md: §9.5; Wave 2 | `outputs/research/asuras-path-development/audio/voice_v2/` | audio | none: offline files | no | DONE |
| AU-21 | Write and voice Gao's reaction lines | audio.md: §3 | `src/shared/NarrativeCatalog.luau`; `src/shared/PresentationAssets.luau` | audio | low: new lines and keys | no | PENDING |
| AU-22 | Write and voice Lin's level-up and farewell lines | audio.md: §3 | `src/shared/NarrativeCatalog.luau`; `src/shared/PresentationAssets.luau` | audio | low: new lines and keys | no | PENDING |
| AU-23 | Write and voice the Hermit's per-boss hints | audio.md: §3 | `src/shared/NarrativeCatalog.luau`; `src/shared/PresentationAssets.luau` | audio | low: new lines and keys | no | PENDING |
| AU-24 | Generate the 12 remaining townsfolk barks | audio.md: §3 | `NEW: outputs/research/asuras-path-development/audio/voice/bark_<role>_<line>.mp3` (12 files) | audio | none: offline files | no | PENDING |
| AU-25 | Generate about 50 boss vocals | audio.md: §3 | `NEW: outputs/research/asuras-path-development/audio/sfx/<boss>_<cue>.mp3` (about 50 files) | audio | none: offline files | no | PENDING |
| AU-26 | Plan lore read-aloud for after the slice ships | audio.md: §3 | none | audio | none: planning only | no | PENDING |
| AU-27 | Normalise the barks and wind beds and add them to the manifest | audio.md: Wave 2, "Files and re-run" | `outputs/research/asuras-path-development/audio/normalised/normalise.py`; `outputs/research/asuras-path-development/audio/normalised/manifest.csv` | audio | none: offline files | no | PENDING |

## audio-hooks-map.md (AH)

| id | action (one line) | source (report + section) | files touched | kind | risk | Studio verify? | status |
|---|---|---|---|---|---|---|---|
| AH-1 | Play EnemyDefeat when a hostile is KO'd | audio-hooks-map.md: §1 | `src/client/Controllers/GameFeelController.luau` | audio | low: client cue only | no | DONE |
| AH-2 | Play PlayerHurt when the local player takes damage | audio-hooks-map.md: §2 | `src/client/Controllers/GameFeelController.luau` | audio | low: client cue only | no | DONE |
| AH-2b | Add an HP-drop cue for damage that has no combat event (falls, hazards, burn ticks) | audio-hooks-map.md: §2 caveat | `src/client/Controllers/GameFeelController.luau` | audio | low: client cue only | yes | DONE |
| AH-3 | Read current and max health for the low-health heartbeat | audio-hooks-map.md: §3 | `src/client/Controllers/SoundscapeController.luau` | audio | low: client read only | no | DONE |
| AH-4 | Split StanceBreak from Block in the contact branches | audio-hooks-map.md: §4 | `src/client/Controllers/GameFeelController.luau` | audio | low: client cue only | no | DONE |
| AH-5 | Play AnvilHammer on the WeaponReinforced cue | audio-hooks-map.md: §5 | `src/client/Controllers/GameFeelController.luau` | audio | low: client cue only | no | DONE |
| AH-6 | Add the ForgeInterior proximity loop on the VesperTorch pattern | audio-hooks-map.md: §6 | `src/client/Controllers/SoundscapeController.luau` | audio | low: client loop only | no | DONE |

## economy.md (EC)

| id | action (one line) | source (report + section) | files touched | kind | risk | Studio verify? | status |
|---|---|---|---|---|---|---|---|
| EC-1 | Stop a double click trading twice. It holds by design: DialogueService drops packets while a trade is in flight (line 69) and bumps the panel revision before charging (line 114) | economy.md: §1.5 | `src/server/Services/DialogueService.luau` | economy | none: verified, no change needed | no | DONE |
| EC-2 | Creator: confirm that a bought gem plus the infusion fee (600 + 300 = 900) is the intended price | economy.md: §1.5 | `src/shared/NarrativeCatalog.luau` or `src/shared/ProgressionRules.luau`, only if changed | economy | low: price data only | no | DONE |
| EC-3 | Creator: decide whether the bloodstain should also hold the banked purse | economy.md: §1.5 | `src/server/ProfileStore.luau`, only if changed | economy | high: death-loss rule on persistent profiles | no | DONE |
| EC-4 | Verify the boss loot faucet: the orbs are cosmetic, and Essence comes only on a first defeat | economy.md: §1.5 | `src/server/Services/BossArenas.luau`; `src/server/Services/WorldService.luau` | economy | none: verified, no change needed | no | DONE |
| EC-5 | Make the Broken flag survive `RPGInventory.migrate` and `validate` | economy.md: §3.2 | `src/shared/RPGInventory.luau` | economy | high: persistent inventory shape | no | DROPPED |
| EC-6 | Add `repairRefusal` and `repair`: cost max(100, floor(0.2 x upgradeCost(L-1))), half forge bonus while broken, no upgrade while broken | economy.md: §3.2 to §3.3 | `src/shared/ProgressionRules.luau` | economy | med: progression cost rules | no | DROPPED |
| EC-7 | Add `Forge.Repair`, re-checking distance and state inside the Transaction | economy.md: §3.4 steps 1 to 5 | `src/server/ForgeService.luau` | economy | med: new server purchase path | yes | DROPPED |
| EC-8 | Mark the equipped weapon Broken on a boss death when its Level is 1 or more | economy.md: §3.4 step 6 | `src/server/Services/WorldService.luau` | economy | high: death penalty on persistent gear | yes | DROPPED |
| EC-9 | Show Broken and RepairCost in `ForgeQuote.of` | economy.md: §3.4 step 7 | `src/shared/ForgeQuote.luau` | economy | low: panel data only | no | DROPPED |
| EC-10 | Add Repair to PURCHASES, to DialogueActions and to the DialogueRules packet shapes (a Sell packet was dropped until its shape existed) | economy.md: §3.4; PLAN.md wave log (card J, M6) | `src/server/Services/DialogueService.luau`; `src/server/Services/DialogueActions.luau`; `src/shared/DialogueRules.luau` | economy | low: dialogue routing | no | DROPPED |
| EC-11 | Add `Forge.Sell`: sell table (ore 10, shard 60, core 175, gems 150, talisman 100), count 1 to 99, re-assert inside the Transaction, rate limit with `IntentProtocol.Take` | economy.md: §4 | `src/server/ForgeService.luau` | economy | med: new Essence source on persistent profiles | no | DONE |
| EC-12 | Offer Sell at the Hermit: a Sell branch, the Trades lines and the trade panel | economy.md: §4 | `src/shared/NarrativeCatalog.luau`; `src/server/Services/DialogueActions.luau`; `src/client/Controllers/DialogueView.luau`; `src/shared/DialogueRules.luau`; `src/server/Services/DialogueService.luau` | economy | low: dialogue and panel only | yes | DONE |
| EC-13 | Creator: decide on broken weapons and on weapon auctions | economy.md: Blockers | none | economy | high: persistent gear rules | no | DONE |
| EC-14 | Write a pure auction-model test: list, buy, cancel, expire, fee and deposit, duplicate requests | economy.md: §7.5 | `NEW: tools/test_auction_model.luau` | tooling | none: offline test | no | PENDING |
| EC-15 | Build the auction service: two-phase writes, request ids, recovery, 5% fee and 2% deposit | economy.md: §5.1 to §5.8 | `NEW: src/server/Services/AuctionService.luau`; `NEW: src/server/Services/AuctionLedger.luau`; `src/shared/ProfileSchema.luau`; `src/shared/RPGProfile.luau`; `src/server/Bootstrap.server.luau`; `src/shared/Config.luau`; `default.project.json` | economy | high: schema 4 to 5; items cross servers | yes | PENDING |
| EC-16 | Make the slice loop pay for the first forge: 45 + 205 Essence and 2 ore buy Jian +1 | economy.md: §6 | `src/shared/QuestRules.luau`; `src/server/Services/DialogueActions.luau` | economy | low: one-time reward, paid once | no | DONE |
| EC-17 | Add the economy slice suite | economy.md: §7.1 | `tools/test_economy_slice.luau` | tooling | none: test only | no | DONE |
| EC-18 | Add a repair suite | economy.md: §7.2 | `NEW: tools/test_forge_repair.luau` | tooling | none: test only | no | DROPPED |
| EC-19 | Add a merchant sell suite (114 checks pass) | economy.md: §7.3 | `tools/test_merchant_sell.luau` | tooling | none: test only | no | DONE |
| EC-20 | Add a transaction-semantics suite: busy mutex, lastOperation idempotency, retries | economy.md: §7.4 | `tools/test_transaction_semantics.luau` | tooling | none: test only | no | DONE |
| EC-21 | Add the settle-twice regression | economy.md: §7.6 | `tools/test_progression_and_lore.luau` | tooling | none: test only | no | DONE |
| EC-22 | Before any auction ships, run live DataStore, MemoryStore, MessagingService and two-client checks | economy.md: §7, closing paragraph | none | tooling | none: checks only | yes | PENDING |

## genre-research.md and genre-videos-agy.md (GEN)

GEN-1 to GEN-22 follow the row order of genre-research.md §4. Rows 7, 8, 11, 13, 20 and 23 restate a rule the code already keeps, so they have no row.

| id | action (one line) | source (report + section) | files touched | kind | risk | Studio verify? | status |
|---|---|---|---|---|---|---|---|
| GEN-1 | Log per-step drop-off in the ten-step training so its length is measured, not guessed | genre-research.md: §4 row 1 | `src/shared/TutorialRules.luau`; `src/server/Services/TutorialService.luau` | tooling | low: logging only | no | DONE |
| GEN-2 | Check each just-in-time hint against the training step it backs up | genre-research.md: §4 row 2 | `src/shared/TutorialRules.luau` | UI-UX | none: review | no | PENDING |
| GEN-3 | Show the Essence stakes card once, before the first loss. Today it shows while only the opening altars are kindled | genre-research.md: §4 row 3 | `src/shared/TutorialRules.luau` | UI-UX | low: onboarding text timing | yes | PENDING |
| GEN-4 | Write a test proving that tap-spamming guard cannot hold off a perilous attack | genre-research.md: §4 row 4 | `tools/test_perilous_guard.luau` (reads `src/simulation/CombatRules.luau`) | tooling | none: test only | no | DONE |
| GEN-5 | Check that the boss counter-hint cap (CounterHintCount = 3) suits a player who dies and returns | genre-research.md: §4 row 5 | `src/client/Controllers/CombatHud.luau`; `src/shared/BossEncounterRules.luau` | UI-UX | low: hint count only | yes | PENDING |
| GEN-6 | Check whether an attacker outside the frame gets any cue; add one if not | genre-research.md: §4 row 6 | `src/client/Controllers/CombatHud.luau` | UI-UX | low: HUD only | yes | PENDING |
| GEN-9 | Check that the objective card never contradicts an active training step | genre-research.md: §4 row 9 | `src/client/Controllers/ObjectiveController.luau`; `src/shared/Objectives.luau` | UI-UX | low: card text | yes | PENDING |
| GEN-10 | Use the Fought, Read and Forged flags as analytics drop-off markers, not as rewards | genre-research.md: §4 row 10 | `src/server/Services/TutorialService.luau` | tooling | low: logging only | no | DONE |
| GEN-12 | Simulate hours-to-level on the 150 x n^1.4 curve before any economy decision | genre-research.md: §4 row 12 | `tools/sim_level_hours.luau`; `outputs/research/asuras-path-development/level-hours.md` | tooling | none: offline model | no | DONE |
| GEN-14 | Study the ally-heal Sutra as a later co-op retention lever | genre-research.md: §4 row 14 | none | UI-UX | none: research only | no | PENDING |
| GEN-15 | Check the combat rules against uncancellable attack phases, poise and hit-stop | genre-research.md: §4 row 15 | `src/simulation/CombatRules.luau` | vfx-anim | low: review first; edits would touch combat | no | PENDING |
| GEN-16 | Confirm that every action spends from one stamina pool | genre-research.md: §4 row 16 | `src/simulation/CombatRules.luau` | vfx-anim | low: review only | no | PENDING |
| GEN-17 | Time death-to-play and confirm that no prompt sits between death and control | genre-research.md: §4 row 17 | none | UI-UX | none: Play check | yes | PENDING |
| GEN-18 | Check that exploration shows no combat gauges | genre-research.md: §4 row 18 | `src/client/Controllers/CombatHud.luau` | UI-UX | low: HUD visibility | yes | PENDING |
| GEN-19 | Check a two-boss or boss-plus-adds fight against the single boss strip | genre-research.md: §4 row 19 | `src/client/Controllers/HudLayout.luau` | UI-UX | low: layout region only | yes | PENDING |
| GEN-21 | Creator: consider a small reward for each training step on the Sparring Phantom | genre-research.md: §4 row 21 | `src/shared/TutorialRules.luau`, only if approved | economy | med: adds an Essence source to onboarding | no | PENDING |
| GEN-22 | Keep the forge, infusion and lore menus hidden until they are first needed on the opening road | genre-research.md: §4 row 22 | `src/shared/NarrativeCatalog.luau`; `src/server/Services/DialogueService.luau` | UI-UX | low: menu gating | yes | PENDING |
| GEN-24 | Creator: consider strengthening the enemy that kills the player | genre-videos-agy.md: (a) "Redesigning Death" | `src/server/Services/AIService.luau`; `src/server/Services/WorldService.luau` | economy | high: changes AI and death outcomes | yes | PENDING |
| GEN-25 | Add facing forgiveness so attacks turn toward the intended target | genre-videos-agy.md: (a) "Dead Cells" | `src/server/CharacterService.luau`; `src/simulation/CombatRules.luau` | vfx-anim | high: server combat targeting | yes | PENDING |
| GEN-26 | Research only: front-loaded daily rewards | genre-videos-agy.md: (b) "Deep Systems, Deep Engagement" | none | economy | none: research only | no | PENDING |
| GEN-27 | Keep any starter offer cosmetic, and check the shop catalogue against that rule | genre-videos-agy.md: (b) "Mastering Monetization" | `src/server/ShopService.luau`; `src/shared/ShopCatalog.luau` | economy | low: review; offers must not buy progression | no | DONE (2 Dec): the Essence bundles, paid Style Spins and VIP Style XP doubling are retired, and `test_commercial_systems` now rejects any non-cosmetic product. The cosmetic VIP pass and products wait on the creator (`monetization-integration.md`) |
| GEN-28a | Log the onboarding funnel step by step | genre-videos-agy.md: (b) "Finding Success with your LiveOps Strategy" | `src/server/Services/TutorialService.luau` | tooling | low: logging only | no | DONE |
| GEN-28b | Log boss wins and losses for each encounter | genre-videos-agy.md: (b) "Finding Success with your LiveOps Strategy" | `src/server/Services/WorldService.luau` | tooling | low: logging only | no | DONE |
| GEN-29 | Give lethal and parryable warnings visual priority over the rest of the HUD | genre-videos-agy.md: (c) "The Power of Video Game HUDs" | `src/client/Controllers/CombatHud.luau`; `src/client/Controllers/EnemyPlate.luau` | UI-UX | low: HUD priority only | yes | PENDING |
| GEN-30 | Check that the Hollow-Bell Warden works as an early optional boss | genre-videos-agy.md: (c) "FromSoftware's Outstanding Tutorial Design" | none | UI-UX | none: Play check | yes | DONE |
| GEN-31 | Keep banners and toasts out of the combat queue during fights | genre-videos-agy.md: (c) "God of War Ragnarök" | `src/client/Controllers/InterfaceController.luau` | UI-UX | low: HUD timing | yes | PENDING |
| GEN-32 | Teach locks before keys, and prompt keybinds again at 15 to 20 minutes | genre-videos-agy.md: (c) "The Gamer's Brain, Part 2" | `src/shared/TutorialRules.luau` | UI-UX | low: onboarding prompts | yes | PENDING |
| GEN-33 | Review the time-to-kill edge of slow stances | genre-videos-agy.md: (a) "Dead Cells" | `src/simulation/WeaponSchema.luau`; `src/simulation/CombatRules.luau` | vfx-anim | med: weapon balance | no | PENDING |
| GEN-34 | Research only: preview late-game arts to new players | genre-videos-agy.md: (b) "Finding Success with your LiveOps Strategy" | none | UI-UX | none: research only | no | PENDING |
| GEN-35 | Start new players with two or three inputs | genre-videos-agy.md: (c) "The Gamer's Brain, Part 2" | `src/shared/TutorialRules.luau` | UI-UX | low: onboarding order | yes | PENDING |

## perf-baseline.md (PB)

| id | action (one line) | source (report + section) | files touched | kind | risk | Studio verify? | status |
|---|---|---|---|---|---|---|---|
| PB-1 | Move the sun in steps instead of every frame | perf-baseline.md: "Fix 1: the sun moves in steps" | `src/client/Controllers/EnvironmentController.luau` | perf | low: lighting cadence only | yes | DONE |
| PB-2 | Cut the Vesperhold shadow pass, the worst measured region | perf-baseline.md: "Next bottlenecks" 1 | `src/server/Services/GothicCitadel.luau` (landmark-owned); `src/server/Services/VesperholdKit.luau` (landmark-owned) | perf | low: landmark visuals only | yes | PENDING |
| PB-3 | Measure Bellwood texture memory on a target device | perf-baseline.md: "Next bottlenecks" 2 | none | perf | none: measurement only | yes | PENDING |
| PB-4 | Measure memory again in a freshly opened Studio session | perf-baseline.md: "What the numbers do not show" | none | perf | none: measurement only | yes | PENDING |

## perf-effects-lifetime.md (LT)

| id | action (one line) | source (report + section) | files touched | kind | risk | Studio verify? | status |
|---|---|---|---|---|---|---|---|
| LT-C1 | Finish each strike carrier exactly once, whether the swing completes, is cancelled or replaced, leaves range, streams out or respawns | perf-effects-lifetime.md: Confirmed C1 | `src/client/Controllers/WeaponTrails.luau` | lifetime-bug | low: client visuals only | yes | DONE |
| LT-C2 | Release spell startup records when Debris removes them | perf-effects-lifetime.md: Confirmed C2 | `src/client/Controllers/SpellVfx.luau` | lifetime-bug | low: client visuals only | no | DONE |
| LT-C3 | Stop a boss visual starting after its attack is cancelled (queued waves cancel; one BossHazardCancel cue) | perf-effects-lifetime.md: Confirmed C3 | `src/client/Controllers/BossEffects.luau`; `src/server/Services/BossAttackService.luau` | lifetime-bug | low: client visuals; one server cue | yes | DONE |
| LT-C4 | Make in-flight boss attacks and hazards hit only the current participants | perf-effects-lifetime.md: Confirmed C4 | `src/server/Services/AIService.luau` (SetBossTargets, rewritten in place); `tools/test_boss_allowed.luau` | lifetime-bug | high: server hit rules in boss fights | yes | DONE |
| LT-C5 | Stop Jade Aegis duplicating its visual on refresh | perf-effects-lifetime.md: Confirmed C5 | `src/client/Controllers/SpellVfx.luau` | lifetime-bug | low: client visuals only | no | DONE |
| LT-C6 | Cancel a sound's fallback timeout when the sound is released early | perf-effects-lifetime.md: Confirmed C6 | `src/client/Controllers/SpatialAudio.luau` | lifetime-bug | low: client sound lifetime | no | DONE |
| LT-C7 | End ring callbacks and sparkle records when their visual ends, not at cast cleanup | perf-effects-lifetime.md: Confirmed C7 | `src/client/Controllers/BillboardFx.luau`; `src/client/Controllers/SkillKit.luau`; `src/client/Controllers/SunForms.luau` | lifetime-bug | low: client visuals only | no | DONE |
| LT-U1 | Guard a corpse that streams back in against a second dissolve | perf-effects-lifetime.md: Unconfirmed U1 | `src/client/Controllers/EnemyDissolve.luau` | lifetime-bug | low: client visual | yes | DONE |
| LT-U2a | Clear a tracked model's cached Root or Humanoid when that exact part leaves the model, so delayed work cannot use it | perf-effects-lifetime.md: Unconfirmed U2 | `src/client/Controllers/WorldStateController.luau`; `tools/test_session_cleanup.luau` | lifetime-bug | med: world-state tracking feeds combat | yes | DONE |
| LT-U2b | Stop delayed showcase work and blackout restores writing to parts that streamed out. The Supernova blackout is VoidStage's, so SupernovaShow needs no edit | perf-effects-lifetime.md: Unconfirmed U2 | `src/client/Controllers/BlazingSunShow.luau`; `src/client/Controllers/SunForms.luau`; `src/client/Controllers/VoidStage.luau`; `src/client/Controllers/EnemyDissolve.luau` | lifetime-bug | low: client visuals only | yes | DONE |
| LT-U3 | Stop a boss shot following a root that was removed on its own | perf-effects-lifetime.md: Unconfirmed U3 | `src/client/Controllers/BossCinematics.luau` | lifetime-bug | low: camera only | yes | DONE |
| LT-M1 | Run the S3 measurement: three matched attempts, ownership counts, zero residue at +45 s | perf-effects-lifetime.md: "S3 measurement plan" | `tools/qa/RdEncounterLoop.server.luau`; `tools/qa/RdEncounterSample.client.luau` | perf | none: measurement only | yes | PENDING |

## perf-parts-dressing.md (PD)

| id | action (one line) | source (report + section) | files touched | kind | risk | Studio verify? | status |
|---|---|---|---|---|---|---|---|
| PD-1 | Read `LodDetail`, so high-poly canopy sub-meshes cull at distance | perf-parts-dressing.md: ranked 1 | `src/client/Controllers/LandscapeBudget.luau` | perf | low: foliage detail culling | yes | DONE |
| PD-2 | Stop forcing shadows back on for small foliage tagged AsuraFoliageShadow | perf-parts-dressing.md: ranked 2 | `src/server/Services/BiomeDressingService.luau` (landmark-owned); `src/server/Services/SliceDressingService.luau` (landmark-owned) | perf | low: foliage shadows | yes | PENDING |
| PD-3 | Set CollisionFidelity, RenderFidelity and DoubleSided on dressing parts | perf-parts-dressing.md: ranked 3 | `src/server/Services/BiomeDressingService.luau` (landmark-owned); `src/server/Services/SliceDressingService.luau` (landmark-owned) | perf | low: dressing parts only | yes | PENDING |
| PD-4 | Tag the Conifer_Tall needles and Frostmere snow boughs AsuraFoliageShadow | perf-parts-dressing.md: ranked 4 | `src/shared/BiomeDressing.luau` (landmark-owned); `src/shared/SliceDressing.luau` (landmark-owned); `src/server/Services/BiomeDressingService.luau` (landmark-owned); `src/server/Services/SliceDressingService.luau` (landmark-owned) | perf | low: tags only | yes | PENDING |
| PD-5 | Cull the template `__Glow` PointLights and Mushroom cap emitters by distance | perf-parts-dressing.md: ranked 5 | `src/client/Controllers/OverworldAmbience.luau` (landmark-owned); `src/server/Services/BiomeDressingService.luau` (landmark-owned); `src/server/Services/SliceDressingService.luau` (landmark-owned); `src/client/Controllers/LandscapeBudget.luau` | perf | low: decorative lights | yes | PENDING |
| PD-6 | Fix the PartBudget mismatch between real and placeholder parts that builds parts and then destroys them in the sweep | perf-parts-dressing.md: ranked 6 | `src/server/Services/BiomeDressingService.luau` (landmark-owned); `src/client/Controllers/LandscapeBudget.luau` | perf | med: streaming build order | yes | PENDING |
| PD-7 | Strip CanTouch, CanQuery and CastShadow in the kitTemplate branches, and tag them | perf-parts-dressing.md: ranked 7 | `src/server/Services/BiomeDressingService.luau` (landmark-owned); `src/server/Services/SliceDressingService.luau` (landmark-owned) | perf | low: dressing parts only | yes | PENDING |
| PD-8 | Pace `SliceDressingService.buildCell` within a cell | perf-parts-dressing.md: ranked 8 | `src/server/Services/SliceDressingService.luau` (landmark-owned) | perf | low: startup only | yes | PENDING |

## perf-parts-models.md (PM)

| id | action (one line) | source (report + section) | files touched | kind | risk | Studio verify? | status |
|---|---|---|---|---|---|---|---|
| PM-A1 | Split the Atomic Landmark_Bellwood container and drop the blanket AsuraKeepFar on the colossal temple | perf-parts-models.md: Part 1 lead 1 | `src/server/Services/LandmarkWorld.luau` (landmark-owned) | perf | med: Bellwood temple streaming | yes | PENDING |
| PM-A2 | Stop marking the 272 Vesperhold FAR, Massing and Rock models Persistent | perf-parts-models.md: Part 1 lead 2 | `src/server/Services/GothicCitadel.luau` (landmark-owned) | perf | med: Vesperhold silhouette at distance | yes | PENDING |
| PM-A3 | Turn off shadows on the Sanctuary glow lights, cap shadow lights to the nearest few, and check the spectator balcony | perf-parts-models.md: Part 1 lead 3 | `src/server/Services/SanctuaryKit.luau`; `src/client/Controllers/LandscapeBudget.luau`; `src/server/Services/WagerWorld.luau` | perf | med: lobby lighting look | yes | PENDING |
| PM-A4a | Turn off Tracery shadows and cull Pinnacles detail in Vesperhold | perf-parts-models.md: Part 1 lead 4 | `src/server/Services/VesperholdKit.luau` (landmark-owned) | perf | low: landmark visuals | yes | PENDING |
| PM-A4b | Add Dress, Pinnacles and Frost to detail culling, and cull Sanctuary detail past 900 studs | perf-parts-models.md: Part 1 lead 4 | `src/client/Controllers/LandscapeBudget.luau` | perf | low: detail culling | yes | DONE |
| PM-A5a | Lower StreamingTargetRadius from 1024 to 640 to 768 | perf-parts-models.md: Part 1 lead 5 | `default.project.json` | perf | high: radius affects every region and the lobby | yes | PENDING |
| PM-A5b | Drop Persistent from the whole Sanctuary and from duplicate near and far landmarks; adopt StreamingMesh LOD | perf-parts-models.md: Part 1 lead 5 | `src/server/Services/SanctuaryService.luau`; `src/server/Services/OverworldService.luau` (landmark-owned) | perf | high: lobby and landmark streaming | yes | PENDING |
| PM-A6 | Replace PerfBudget's double GetDescendants scan every 15 s; add Sanctuary and client metrics | perf-parts-models.md: Part 1 lead 6 | `src/server/Services/PerfBudget.luau` | perf | low: diagnostics only | no | DONE |
| PM-A7 | Cull the ArenaLighting folder and stop LandscapeBudget's workspace-wide DescendantAdded churn | perf-parts-models.md: Part 1 lead 7 | `src/server/Services/ArenaLighting.luau`; `src/client/Controllers/LandscapeBudget.luau` | perf | low: arena lights | yes | DONE |
| PM-A8 | Use one ShadowSoftness (today 0.35, 0.25 and 0.24) and stop the 5 Hz Lighting tweens in the overworld | perf-parts-models.md: Part 1 lead 8 | `default.project.json`; `src/shared/Config.luau`; `src/shared/EnvironmentProfiles.luau` (landmark-owned); `src/client/Controllers/EnvironmentController.luau` | perf | low: lighting look | yes | PENDING |
| PM-B1a | Raise LandscapeBudget's small-foliage threshold so forced CastShadow drops on about 1,884 foliage parts | perf-parts-models.md: Part 2b lead 1 | `src/client/Controllers/LandscapeBudget.luau` | perf | low: foliage shadows | yes | DONE |
| PM-B1b | Set fidelity and DoubleSided on the Biome and Slice foliage | perf-parts-models.md: Part 2b lead 1 | `src/server/Services/BiomeDressingService.luau` (landmark-owned); `src/server/Services/SliceDressingService.luau` (landmark-owned) | perf | low: foliage parts | yes | PENDING |
| PM-B2 | Drop PreciseConvexDecomposition, Atomic and AsuraKeepFar on the 10 architectural landmark roles; set RenderFidelity | perf-parts-models.md: Part 2b lead 2 | `src/server/Services/LandmarkWorld.luau` (landmark-owned) | perf | med: landmark collision | yes | PENDING |
| PM-B3 | Cut the Bellwood Hollow cavernLights burst of Neon parts, particles and a Beam | perf-parts-models.md: Part 2b lead 3 | `src/server/Services/LandmarkWorld.luau` (landmark-owned) | perf | low: cave visuals | yes | PENDING |
| PM-B4 | Strip CanTouch, CanQuery and CastShadow in the dressing kitTemplate branches | perf-parts-models.md: Part 2b lead 4 | `src/server/Services/BiomeDressingService.luau` (landmark-owned); `src/server/Services/SliceDressingService.luau` (landmark-owned) | perf | low: dressing parts | yes | PENDING |
| PM-B5 | Stop townsfolk casting double shadows and set R15 RenderFidelity | perf-parts-models.md: Part 2b lead 5 | `src/server/Services/TownsfolkService.luau` | perf | low: town NPC look | yes | DONE |
| PM-B6 | Strip CanTouch, CanQuery and CastShadow in `OverworldService` `part()` | perf-parts-models.md: Part 2b lead 6 | `src/server/Services/OverworldService.luau` (landmark-owned) | perf | med: collidable route parts | yes | PENDING |
| PM-B7 | Strip BasePart properties in `RegionDecor.placeKit` and cap shadows on han, nature and Water | perf-parts-models.md: Part 2b lead 7 | `src/server/Services/RegionDecor.luau` (landmark-owned) | perf | low: decor only | yes | PENDING |
| PM-B8 | Stop CampaignWorld mounting all five regions at startup | perf-parts-models.md: Part 2b lead 8 | `src/server/Bootstrap.server.luau` | perf | none: retired at line 399 | no | DONE |
| PM-B9 | Reduce gorgeFx mist overdraw and the DoubleSided translucent waterfalls | perf-parts-models.md: Part 2b lead 9 | `src/server/Services/LandmarkWorld.luau` (landmark-owned) | perf | low: landmark visuals | yes | PENDING |
| PM-B10 | Turn off CanQuery and CanTouch on route lanterns, drop the second PointLight, and turn off shadows on the shenRelic light | perf-parts-models.md: Part 2b lead 10 | `src/server/Services/LandmarkWorld.luau` (landmark-owned) | perf | low: lights only; barrier logic untouched | yes | PENDING |

## perf-scripts.md (SC)

| id | action (one line) | source (report + section) | files touched | kind | risk | Studio verify? | status |
|---|---|---|---|---|---|---|---|
| SC-1 | Give terrain refocus its own work budget, and skip reranking while focus is stable | perf-scripts.md: rank 1 | `src/server/Services/OverworldTerrain.luau` (landmark-owned) | perf | med: terrain tile readiness | yes | PENDING |
| SC-2 | Notify the terrain writer when worker results arrive; keep write order, timeout and teardown | perf-scripts.md: rank 2 | `src/server/Services/OverworldTerrain.luau` (landmark-owned); `src/server/Services/OverworldTerrainCompute.luau` (landmark-owned); `src/server/Services/OverworldTerrainWorker.server.luau` (landmark-owned) | perf | med: terrain streaming order | yes | PENDING |
| SC-3 | Reuse step-owned arrays, and filter rewind candidates before the combat queries | perf-scripts.md: rank 3 | `src/server/CharacterService.luau` | perf | high: server hit resolution | yes | PENDING |
| SC-4 | Budget world-map raster work and run it only while the map is open | perf-scripts.md: rank 4 | `src/client/Controllers/WorldMapController.luau` | perf | low: map UI only | no | DONE |
| SC-5 | Reuse FoliageWind's transform arrays and drain due updates in deadline order | perf-scripts.md: rank 5 | `src/client/Controllers/FoliageWind.luau` | perf | low: foliage sway only | yes | DONE |
| SC-6 | Keep targetable-player and ally lists, and stagger expensive AI perception | perf-scripts.md: rank 6 | `src/server/Services/AIService.luau` | perf | high: enemy reactions in combat | yes | PENDING |
| SC-7 | Drop the decode quartet tables and reuse encoder scratch in state replication | perf-scripts.md: rank 7 | `src/client/Controllers/WorldStateController.luau`; `src/server/CharacterService.luau`; `src/shared/Config.luau`; `src/simulation/CombatRules.luau` | perf | high: replication feeds prediction | yes | PENDING |
| SC-8 | Cache townsfolk stride and seed, bind joints to stream events, and slow far poses | perf-scripts.md: rank 8 | `src/client/Controllers/TownsfolkAnimator.client.luau`; `src/server/Services/TownsfolkService.luau` | perf | low: town NPC animation | yes | PENDING |
| SC-9 | Wait for the rig pieces before building boss cloth solver state, and reduce far work | perf-scripts.md: rank 9 | `src/client/Controllers/BossCloth.luau`; `src/client/Controllers/ShenPresentation.luau` | perf | med: Shen presentation; barrier untouched | yes | PENDING |
| SC-10 | Remove stale LandscapeBudget entries on stream-out; bucket or stagger the refresh | perf-scripts.md: rank 10 | `src/client/Controllers/LandscapeBudget.luau` | perf | low: client culling | yes | DONE |
| SC-11 | Update weather inputs only on change, cache cover tags, and slow decorative work | perf-scripts.md: rank 11 | `src/client/Controllers/WeatherController.luau` (landmark-owned); `src/client/Controllers/OverworldAmbience.luau` (landmark-owned); `src/client/Controllers/VesperholdAtmosphere.luau` (landmark-owned) | perf | low: weather visuals | yes | PENDING |
| SC-12 | Reuse camera frame scratch, cache clearance parts, and write transparency only on transitions | perf-scripts.md: rank 12 | `src/client/Controllers/CameraController.luau`; `src/client/Controllers/CameraClearance.luau` | perf | med: camera feel in combat | yes | DONE |
| SC-13 | Reuse animation selection storage; cache attire and joint references | perf-scripts.md: rank 13 | `src/client/Controllers/CreatureMotion.luau`; `src/client/Controllers/FighterAnimations.luau` | perf | med: combat animation playback | yes | PENDING |
| SC-14 | Resolve boss partners from encounter membership, and cache phase move lists | perf-scripts.md: rank 14 | `src/server/Services/BossTactics.luau`; `src/server/Services/BossMotion.luau`; `src/server/Services/AIService.luau` | perf | high: boss timing and telegraphs | yes | PENDING |
| SC-15 | Send high-volume cosmetic cues only to relevant clients, or coalesce them | perf-scripts.md: rank 15 | `src/server/CharacterService.luau`; `src/client/Controllers/InputController.luau`; `src/client/Bootstrap.client.luau` | perf | high: combat event delivery | yes | PENDING |
| SC-16 | Reuse skill-scenery transform arrays, and end each effect's frame work with the effect | perf-scripts.md: rank 16 | `src/client/Controllers/SunForms.luau`; `src/client/Controllers/FireStorm.luau`; `src/client/Controllers/NovaScenery.luau`; `src/client/Controllers/CelestialPillar.luau` | perf | low: skill visuals | yes | PENDING |
| SC-17a | Cache vitals display strings by displayed value, and reuse plate candidate storage | perf-scripts.md: rank 17 | `src/client/Controllers/InterfaceController.luau`; `src/client/Controllers/EnemyBars.luau` | perf | low: HUD only | no | DONE |
| SC-17b | Rerun plate layout only after a meaningful change, not on every step | perf-scripts.md: rank 17 | `src/client/Controllers/EnemyBars.luau`; `src/client/Controllers/PlateLayout.luau` | perf | low: warnings must stay same-frame | yes | PENDING |
| SC-18 | Queue ready dressing work, and budget expensive placements within a cell | perf-scripts.md: rank 18 | `src/server/Services/BiomeDressingService.luau` (landmark-owned); `src/server/Services/SliceDressingService.luau` (landmark-owned) | perf | med: streaming readiness | yes | PENDING |
| SC-19 | Count PerfBudget regions in one pass, or move the scan out of the timed window | perf-scripts.md: rank 19 | `src/server/Services/PerfBudget.luau` | perf | low: diagnostics only | no | DONE |
| SC-20a | Redraw the minimap route only when the route, position or heading changes | perf-scripts.md: rank 20 | `src/client/Controllers/MinimapRoute.luau`; `src/client/Controllers/SakuraMinimap.luau`; `src/client/Controllers/SakuraHud.luau` | perf | low: lobby HUD | yes | DONE |
| SC-20b | Stop staging the objective route every 0.2 s when nothing changed (card G left `RouteGuide.next` on every refresh) | perf-scripts.md: rank 20 | `src/client/Controllers/ObjectiveController.luau` | perf | low: objective card | yes | PENDING |
| SC-21 | Precompute tunnel points, cache streamed landmark refs, and search only on movement or a region change | perf-scripts.md: rank 21 | `src/client/Controllers/SoundscapeController.luau` | perf | low: ambience only | yes | PENDING |

## perf-ui.md (UI)

| id | action (one line) | source (report + section) | files touched | kind | risk | Studio verify? | status |
|---|---|---|---|---|---|---|---|
| UI-1 | Change-guard the vitals, loadout and VitalsTags writes; move rare attributes to change signals; hide Deficit at zero | perf-ui.md: §1 | `src/client/Controllers/InterfaceController.luau`; `src/client/Controllers/VitalsTags.luau` | perf | low: HUD writes only | no | DONE |
| UI-1b | Replace the 51 rotated hatch Frames in Deficit with one tiled ImageLabel | perf-ui.md: §1 fix sketch | `src/client/Controllers/InterfaceController.luau` | perf | low: look of the deficit hatch | yes | PENDING |
| UI-2 | Change-guard the lobby minimap, route, compass and petal writes | perf-ui.md: §2 | `src/client/Controllers/SakuraHud.luau`; `src/client/Controllers/SakuraMinimap.luau`; `src/client/Controllers/MinimapRoute.luau`; `src/client/Controllers/SakuraCompass.luau` | perf | low: lobby HUD | yes | DONE |
| UI-3 | Change-guard the enemy plate writes, lay out first, skip hidden plates, and reuse tables | perf-ui.md: §3 | `src/client/Controllers/EnemyBars.luau`; `src/client/Controllers/EnemyPlate.luau`; `src/client/Controllers/PlateLayout.luau`; `src/client/Controllers/CombatHud.luau` | perf | low: HUD only | no | DONE |
| UI-3b | Pool enemy plates, disabling them instead of destroying them across death and dialogue | perf-ui.md: §3 fix sketch | `src/client/Controllers/CombatHud.luau`; `src/client/Controllers/EnemyBars.luau` | perf | low: plate lifetime | yes | PENDING |
| UI-4 | Cache spell HUD card state so ticks, names and timers are written only on change | perf-ui.md: §4 | `src/client/Controllers/SpellHud.luau` | perf | low: HUD only | no | DONE |
| UI-5 | Guard the action bar's Visible and icon transparency writes, and end the hidden-state flip-flop | perf-ui.md: §5 | `src/client/Controllers/ActionBar.luau`; `src/client/Controllers/CombatHud.luau` | perf | low: HUD only | no | DONE |
| UI-6 | Skip window and panel layout during the open and close scale tween when its inputs are unchanged | perf-ui.md: §6 | `src/client/Controllers/UiWindow.luau`; `src/client/Controllers/ArsenalPanel.luau` | perf | low: window layout | yes | DONE |
| UI-6b | Apply the same skip to ArsenalEquipment layout and WorldMapController `Fit` during the tween | perf-ui.md: §6; PLAN.md wave log (card B follow-ups) | `src/client/Controllers/ArsenalEquipment.luau`; `src/client/Controllers/WorldMapController.luau` | perf | low: window layout | yes | DONE |
| UI-6c | Keep modal shells as plain Frames at rest, or avoid a CanvasGroup around nested ViewportFrames | perf-ui.md: §6 fix sketch; PLAN.md wave log (card B, not done) | `src/client/Controllers/UiWindow.luau` | perf | low: window fade look | yes | PENDING |
| UI-7 | Fit the inspection camera from the parts' box corners, without proxy Models | perf-ui.md: §7 | `src/client/Controllers/ItemInspection.luau`; `src/client/Controllers/InspectionStage.luau`; `src/client/Controllers/ArmorView.luau` | perf | low: inspection view | yes | DONE |
| UI-7b | Cache plinth geometry, reuse one ItemInspection across ArmorView renders, and listen to InputChanged only while dragging | perf-ui.md: §7 fix sketch; PLAN.md wave log (card B, not done) | `src/client/Controllers/ItemInspection.luau`; `src/client/Controllers/InspectionStage.luau`; `src/client/Controllers/ArmorView.luau` | perf | low: inspection visuals | yes | PENDING |
| UI-8 | Connect map input only while open, raster only while open, guard arrow and pin writes, and reuse the stripe buffer | perf-ui.md: §8 | `src/client/Controllers/WorldMapController.luau` | perf | low: map UI only | no | DONE |
| UI-8b | Use a coarser fallback grid (for example 48 x 48) when EditableImage fails | perf-ui.md: §8 fix sketch | `src/client/Controllers/WorldMapController.luau` | perf | low: fallback map only | yes | PENDING |
| UI-9 | Change-guard the TargetPlate writes | perf-ui.md: §9 | `src/client/Controllers/TargetPlate.luau` | perf | low: HUD only | yes | DONE |
| UI-9b | Track and cancel the previous fade tween in `show()` (each call still creates an untracked tween) | perf-ui.md: §9 fix sketch | `src/client/Controllers/TargetPlate.luau` | perf | low: plate fade only | yes | PENDING |
| UI-10a | Guard the InterfaceController boss bar writes | perf-ui.md: §10 | `src/client/Controllers/InterfaceController.luau` | perf | low: HUD only | no | DONE |
| UI-10b | Cache boss phase segments, change-guard the DuoBars writes, and pass DuoHint instead of a recursive find | perf-ui.md: §10 | `src/client/Controllers/DuoBars.luau`; `src/client/Controllers/BossHud.luau` | perf | low: boss HUD | yes | DONE |
| UI-11 | Compute HUD layers once per frame into a reused table, and guard Visible writes | perf-ui.md: §11 | `src/client/Controllers/HudVisibility.luau` | perf | med: every HUD layer reads it | yes | DONE |
| UI-12 | Drop the permanent DescendantAdded listener, pool boss telegraphs, remove the dead LockOn children, and cache toast TextBounds | perf-ui.md: §12 | `src/client/Controllers/InterfaceController.luau` | perf | low: HUD only | no | DONE |
| UI-13a | Guard Panel.Visible and the distance text on the objective card | perf-ui.md: §13 | `src/client/Controllers/ObjectiveController.luau` | perf | low: holds the bell-errand objective | yes | DONE |
| UI-13b | Set ResetOnSpawn false on ObjectiveMarker and guard the marker writes | perf-ui.md: §13 | `src/client/Controllers/WaypointMarker.luau` | perf | low: waypoint only | yes | DONE |
| UI-13c | Find PortalTrigger by tag with backoff instead of a recursive Workspace search (card G skipped it: needs SanctuaryAscent and a streaming check) | perf-ui.md: §13; PLAN.md wave log (card G) | `src/client/Controllers/WaypointMarker.luau`; `src/server/Services/SanctuaryAscent.luau` | perf | low: lobby portal lookup | yes | PENDING |
| UI-13d | Re-parse objective facts only when an input changes, not at 5 Hz (card G skipped it: a missed input shows a stale objective) | perf-ui.md: §13; PLAN.md wave log (card G) | `src/client/Controllers/ObjectiveController.luau` | perf | med: a stale objective misleads the player | yes | PENDING |

## slice-integration-map.md (SI)

| id | action (one line) | source (report + section) | files touched | kind | risk | Studio verify? | status |
|---|---|---|---|---|---|---|---|
| SI-1 | Tie the errand to encounter Fo01 without a new WorldService kill hook: the lift pays only when no foe is hunting | slice-integration-map.md: §1 | `src/server/Services/DialogueActions.luau`; `src/shared/QuestRules.luau` | story | low: one gate | no | DONE |
| SI-2 | Feed the errand steps to the objective card through the AsuraStory facts | slice-integration-map.md: §2 | `src/shared/Objectives.luau`; `src/client/Controllers/ObjectiveController.luau` | story | low: card text | no | DONE |
| SI-3 | Place the bell 12 studs from Fo01_A on the Bell Terrace road, at (-2546.3, 86.7, -1616.2) | slice-integration-map.md: §3 | `src/shared/QuestRules.luau` | story | low: one prop position | yes | DONE |
| SI-4 | Refuse the lift while `AI.IsHunting` is true | slice-integration-map.md: §4 | `src/server/Services/DialogueActions.luau` | story | low: one gate | no | DONE |
| SI-5 | Build the bell and its prompt inside one Model with ModelStreamingMode Atomic | slice-integration-map.md: §5 | `src/server/Services/NarrativeWorld.luau` | story | low: one prop | yes | DONE |
| SI-6 | Reuse the Foundry_Bell kit model for the roadside bell | slice-integration-map.md: §6 | `src/server/Services/NarrativeWorld.luau` | story | low: one prop | yes | DONE |
| SI-7a | Play each node's voice from DialogueController | slice-integration-map.md: §7 | `src/client/Controllers/DialogueController.luau` | audio | low: dialogue only | no | DONE |
| SI-7b | Mute the typewriter tick while a voice line plays (DialogueController line 139) | slice-integration-map.md: §7 | `src/client/Controllers/DialogueController.luau` | audio | low: one sound cue | yes | PENDING |
| SI-7c | Route voices through a Dialogue SoundGroup | slice-integration-map.md: §7 | `src/client/Controllers/SpatialAudio.luau` | audio | low: mix only | no | DONE |

## story-grimdark.md (SG)

| id | action (one line) | source (report + section) | files touched | kind | risk | Studio verify? | status |
|---|---|---|---|---|---|---|---|
| SG-1a | Ship the v2 slice lines Q1 to Q4 and Q7 to Q13 under the same ids and speakers | story-grimdark.md: §1 | `src/shared/NarrativeCatalog.luau` | story | low: node ids unchanged | no | DONE |
| SG-1b | Play the monk barks Q5 (Sighted) and Q6 (Falls) from combat events | story-grimdark.md: §1 Q5, Q6 | `src/client/Controllers/GameFeelController.luau`; `src/shared/PresentationAssets.luau` | audio | low: client cue only | yes | PENDING |
| SG-1c | Add Lin's late Shen line (Q14) after the Feast and Founder tablets | story-grimdark.md: §1 Q14 | `src/shared/NarrativeCatalog.luau`; `src/shared/QuestRules.luau`; `src/server/Services/DialogueService.luau` | story | low: new node | no | DONE |
| SG-1d | Add Shen's Q15 line ("Seventh. You crawled back.") to his fight presentation | story-grimdark.md: §1 Q15 | `src/client/Controllers/ShenPresentation.luau`; `src/shared/ShenPresentationData.luau` | story | med: Shen fight presentation; barrier untouched | yes | PENDING |
| SG-2.1 | Creator: choose Shen's display name (ids unchanged) | story-grimdark.md: §2 | `src/shared/WorldDefinitions.luau`; `src/shared/NarrativeCatalog.luau` (Premise) | story | low: display text only | no | DONE |
| SG-2.2 | Creator: choose Baize's display name (ids unchanged) | story-grimdark.md: §2 | `src/shared/BossRoster.luau` | story | low: display text only | no | DONE |
| SG-2.3 | Creator: choose Wu's display name (ids unchanged) | story-grimdark.md: §2 | `src/shared/BossRoster.luau` | story | low: display text only | no | DONE |
| SG-2.4 | Creator: choose the Twin Sentinels' display name (ids unchanged) | story-grimdark.md: §2 | `src/shared/BossRoster.luau` | story | low: display text only | no | PENDING |
| SG-2.5 | Rename "Jade Cataclysm" to "the Breaking" in prose; Gao's voiced Greeting says it | story-grimdark.md: §2 | `src/shared/NarrativeCatalog.luau` | story | med: touches a voiced line (Section 2) | no | PENDING |
| SG-2.6 | Creator: choose Lin's title | story-grimdark.md: §2 | `src/shared/NarrativeCatalog.luau` | story | low: title is not spoken | no | DONE |
| SG-2.7 | Creator: choose the Oath-Bound Monk's display name | story-grimdark.md: §2 | `src/shared/WorldDefinitions.luau` | story | low: display text only | no | DONE |
| SG-2.8 | Creator: choose the Post-Holder's display name | story-grimdark.md: §2 | `src/shared/WorldDefinitions.luau` | story | low: display text only | no | DONE |
| SG-2.9 | Drop "Asura" from prose and keep it in ids | story-grimdark.md: §2 | `src/shared/NarrativeCatalog.luau` | story | low: ids unchanged; voiced lines say "Emissary" | no | DONE |
| SG-3.1 | Show deep-time layers in the landmark dressing | story-grimdark.md: §3.1 | `src/server/Services/LandmarkWorld.luau` (landmark-owned); `tools/blender/` (landmark-owned) | story | low: landmark art | yes | PENDING |
| SG-3.2 | Reframe Essence as the price the sovereigns paid, in panel text | story-grimdark.md: §3.2 | `src/shared/NarrativeCatalog.luau` | story | med: Lin's voiced lines mention it | no | PENDING |
| SG-3.4 | Put the price into the Remembrance item text | story-grimdark.md: §3.4 | `src/shared/ArsenalCatalog.luau` | story | low: description text only | no | DONE |
| SG-3.5 | Have the monk bow and kneel before he fights | story-grimdark.md: §3.5 | `src/server/Services/AIService.luau`; `NEW: assets/animations/Monk_BowKneel.rbxmx` | vfx-anim | med: encounter start timing | yes | PENDING |
| SG-3.6 | Add the Ashen roster slate: seven names, six legible | story-grimdark.md: §3.6; §5 stage 7 | `src/server/Services/LandmarkWorld.luau` (landmark-owned) | story | low: landmark prop | yes | PENDING |
| SG-3.7 | Name the hands that carved each lore tablet | story-grimdark.md: §3.7 | `src/shared/NarrativeCatalog.luau` | story | low: lore text | no | PENDING |
| SG-3.8 | Add post-Shen camps that react to the victory | story-grimdark.md: §3.8 | `src/shared/NarrativeCatalog.luau`; `src/server/Services/NarrativeWorld.luau` | story | low: new props and lines | yes | PENDING |
| SG-3.9 | Add witness acts and a longer Lin Release line | story-grimdark.md: §3.9 | `src/server/Services/NarrativeWorld.luau`; `src/shared/QuestRules.luau`; `src/shared/NarrativeCatalog.luau` | story | med: Lin.Release is voiced | yes | PENDING |

## story.md (ST)

| id | action (one line) | source (report + section) | files touched | kind | risk | Studio verify? | status |
|---|---|---|---|---|---|---|---|
| ST-1 | Creator: approve the premise "The Seventh Seat" | story.md: §1 | none | story | low: canon only | no | DONE |
| ST-2.1 | Show six lit censers and one cold stand at the Hearth | story.md: §2.1 | `src/server/Services/SanctuaryBonfire.luau` | story | low: lobby dressing; bonfire logic kept | yes | PENDING |
| ST-2.2 | Add the Bell Wardens' token and their lines | story.md: §2.2 | `src/server/Services/AIService.luau`; `src/server/Services/WorldService.luau`; `src/shared/NarrativeCatalog.luau` | story | high: new drop on enemy defeat | yes | PENDING |
| ST-2.3 | Add the Salt Compact, the Saltreach trade faction | story.md: §2.3 | `src/shared/NarrativeCatalog.luau`; `src/server/ForgeService.luau`; `src/shared/TownsfolkData.luau` | story | high: trade prices and persistence | yes | PENDING |
| ST-2.4 | Add the Ossuary Chapter (Frostmere, Vesperhold) | story.md: §2.4 | `src/shared/NarrativeCatalog.luau`; `src/simulation/ArsenalInventory.luau`; `src/server/Services/LandmarkWorld.luau` (landmark-owned) | story | high: inventory ids | yes | PENDING |
| ST-3.3 | Show the Hermit's bell choice only after the lift (today it is added unconditionally) | story.md: §3 stage 3 | `src/shared/NarrativeCatalog.luau`; `src/server/Services/DialogueService.luau` | story | low: one choice gate | no | PENDING |
| ST-3.4 | Leave the bell hanging silent after the Warden falls | story.md: §3 stage 4 | `src/server/Services/NarrativeWorld.luau` | story | low: one prop state | yes | PENDING |
| ST-3.5 | Lin's ShenLate reveal (stage 5) | story.md: §3 stage 5 | `src/shared/NarrativeCatalog.luau`; `src/shared/QuestRules.luau`; `src/server/Services/DialogueService.luau` | story | low: new node | no | DONE |
| ST-3.6 | Give Shen the stage-6 line | story.md: §3 stage 6 | `src/client/Controllers/ShenPresentation.luau`; `src/shared/ShenPresentationData.luau` | story | med: Shen fight; barrier untouched | yes | PENDING |
| ST-3.7 | Reveal the Ashen chain (stage 7) | story.md: §3 stage 7 | `src/server/Services/LandmarkWorld.luau` (landmark-owned) | story | low: landmark prop | yes | PENDING |
| ST-4.3 | Put the errand trigger and beats on the objective card | story.md: §4.3 | `src/shared/Objectives.luau`; `src/shared/QuestRules.luau` | story | low: card text | no | DONE |
| ST-4.5 | Make the errand reward pay for the first forge | story.md: §4.5 | `src/server/Services/DialogueActions.luau`; `src/shared/QuestRules.luau` | economy | low: paid once | no | DONE |
| ST-4.7 | Change the errand's nodes and files (the v2 node names were kept; the hunting gate covers item 8) | story.md: §4.7 | `src/shared/NarrativeCatalog.luau`; `src/server/Services/DialogueActions.luau`; `src/shared/QuestRules.luau`; `src/shared/PresentationAssets.luau` | story | low: ids kept | no | DONE |
| ST-5.1 | Build the pilgrim bell rack 8 studs behind the monk: seven hooks, six bells, one empty worn hook | story.md: §5 item 1 | `src/server/Services/NarrativeWorld.luau` | story | low: prop only | yes | PENDING |
| ST-5.2 | Put the cracked road bell under the empty hook, its tongue and cord cut clean | story.md: §5 item 2 | `src/server/Services/NarrativeWorld.luau` | story | low: prop only | yes | PENDING |
| ST-5.3 | Add the warm ore heap with a low, steady glow | story.md: §5 item 3 | `src/server/Services/NarrativeWorld.luau` | story | low: steady light | yes | DONE |
| ST-5.4 | Set seven bowls on a flat stone, one face down | story.md: §5 item 4 | `src/server/Services/NarrativeWorld.luau` | story | low: prop only | yes | PENDING |
| ST-5.5 | Scratch tally marks on the post: six strokes and a seventh struck through | story.md: §5 item 5 | `src/server/Services/NarrativeWorld.luau` | story | low: prop only | yes | PENDING |
| ST-5.6 | Add a worn kneeling mat and red cloth ties on the rack | story.md: §5 item 6 | `src/server/Services/NarrativeWorld.luau` | story | low: prop only | yes | PENDING |
| ST-5.7 | Add one flat bell-note bed at low level within 40 studs | story.md: §5 item 7 | `src/client/Controllers/SoundscapeController.luau`; `src/shared/PresentationAssets.luau` | audio | low: ambience only | yes | PENDING |
| ST-5.8 | Wear a beaten path from the rack toward Bell Terrace | story.md: §5 item 8 | `src/shared/Overworld.luau` (landmark-owned) | terrain | low: path dressing | yes | PENDING |
| ST-6 | Creator: answer the open questions (Shen among the six; the Emissary as seventh; the Wardens' AI gate) | story.md: §6 | none | story | low: canon decisions | no | DONE |

## terrain-and-tools.md (TR)

| id | action (one line) | source (report + section) | files touched | kind | risk | Studio verify? | status |
|---|---|---|---|---|---|---|---|
| TR-1 | Widen the ShelfEast descent from 8 to 12 studs | terrain-and-tools.md: §3.2 row 2 | `src/shared/Overworld.luau` (landmark-owned) | terrain | low: route width | yes | PENDING |
| TR-2 | Add a level 40 x 60 shelf landing at (-5775, 19, -3560) | terrain-and-tools.md: §3.2 row 3 | `src/shared/Overworld.luau` (landmark-owned); `src/shared/LandmarkLayout.luau` (landmark-owned) | terrain | low: new ground | yes | PENDING |
| TR-3 | Build the floor stair: about 250 studs, width 10, two 24-stud landings | terrain-and-tools.md: §3.2 row 4 | `src/shared/Overworld.luau` (landmark-owned) | terrain | med: 36-degree climb unverified | yes | PENDING |
| TR-4 | Pinch the neck from 180 to 46 studs with two fallen sandstone masses | terrain-and-tools.md: §3.2 row 5 | `src/shared/LandmarkLayout.luau` (landmark-owned) | terrain | low: rock placement | yes | PENDING |
| TR-5 | Lay out the 180 x 360 arena at (-5920, -165, -3420) with a rubble plinth and a dry channel | terrain-and-tools.md: §3.2 row 7 | `src/shared/Overworld.luau` (landmark-owned); `src/shared/LandmarkLayout.luau` (landmark-owned) | terrain | high: Shelf knot change moves every Chasm sample | yes | PENDING |
| TR-6 | Exit through the Grotto by a cut stair or a lift | terrain-and-tools.md: §3.2 row 8 | `src/shared/Overworld.luau` (landmark-owned) | terrain | low: route exit | yes | PENDING |
| TR-7 | Plant the vegetation bands: rim 10%, shelf 60% on the wall side, arena under 10% | terrain-and-tools.md: §3.4 | `src/shared/BiomeDressing.luau` (landmark-owned) | terrain | low: dressing density | yes | PENDING |
| TR-8 | Make the route readable without UI: one lit shaft, lanterns only on side branches, a fence line toward the neck | terrain-and-tools.md: §3.5 | `src/shared/LandmarkLayout.luau` (landmark-owned); `src/server/Services/LandmarkWorld.luau` (landmark-owned) | terrain | low: landmark dressing | yes | PENDING |
| TR-9 | In Studio, check floor flatness with heightAt, the crossing piers, the 36-degree climb and the frame cost | terrain-and-tools.md: §3.6; §5 | none | terrain | none: checks only | yes | PENDING |
| TR-10 | Test new routes with the existing route audit before any Recast prototype | terrain-and-tools.md: §4 Assessment | `tools/audit_world_routes.luau` (landmark-owned) | tooling | none: tool use only | no | PENDING |

## vfx-animation.md (VFX)

| id | action (one line) | source (report + section) | files touched | kind | risk | Studio verify? | status |
|---|---|---|---|---|---|---|---|
| VFX-3.1 | Present the Jian heavy release once per swing, at the 300 ms crossing on the clip's own clock | vfx-animation.md: §3 "Frame timing and keys" | `src/client/Controllers/FighterAnimations.luau` | vfx-anim | med: combat animation timing | yes | DONE |
| VFX-3.2 | Carry attacker, move and contact ids with each confirmed result; one primary cue, a 40 ms attacker stop and one camera nudge per hit | vfx-animation.md: §3 "Integration with existing modules" | `src/server/CharacterService.luau`; `src/client/Controllers/WorldStateController.luau`; `src/client/Controllers/GameFeelController.luau` | vfx-anim | high: server combat event packing | yes | DONE |
| VFX-3.3 | One unlit contact burst and one sound per contact, with no light, flash or ring | vfx-animation.md: §3 "Contact particles and sound" | `src/client/Controllers/CombatVfx.luau`; `src/client/Controllers/GameFeelController.luau` | vfx-anim | low: client presentation | yes | DONE |
| VFX-3.4 | Close the carrier paths that survive stream-out or range exit mid-trace; finish each occurrence once | vfx-animation.md: §3 "Cleanup ownership" | `src/client/Controllers/WeaponTrails.luau`; `src/client/Controllers/FighterAnimations.luau` | lifetime-bug | low: client visuals | yes | DONE |
| VFX-3.5 | Add the presentation test and run the timing, contact and stage-2 suites | vfx-animation.md: §3 "Test plan" | `tools/test_jian_heavy_presentation.luau` | tooling | none: tests only | yes | DONE |
| VFX-4.1 | Give Screen.grade, pulse and settle an amplitude, rate and overlap budget (per-pixel luminance change at most 0.05); scale saturation and tint under reduced flashes | vfx-animation.md: §4 table rows 1 and 2 | `src/client/Controllers/ImpactFrame.luau`; `src/shared/EffectsPreference.luau` | vfx-anim | med: changes the look of skill impacts | yes | DONE |
| VFX-4.2 | Remove the full-viewport white background and the 30 Hz radial-line regeneration from Screen.frame | vfx-animation.md: §4 table row 3 | `src/client/Controllers/ImpactFrame.luau` | vfx-anim | med: Celestial Negative presentation | yes | DONE |
| VFX-4.3 | Budget or remove the CombatVfx burst PointLight (line 106) and the bright deflect ring for every contact; the Jian heavy contact already has neither | vfx-animation.md: §4 table row 4 | `src/client/Controllers/CombatVfx.luau` | vfx-anim | low: client visuals | yes | DONE |
| VFX-4.4 | Replace SkillFx.flash's bright sphere and light with a cue that does not flash | vfx-animation.md: §4 table row 4 | `src/client/Controllers/SkillFx.luau` | vfx-anim | low: client visuals | yes | DONE |
| VFX-4.5 | Record paired luminance captures in the brightest and darkest arenas, including near-camera metal contact and overlapping cues | vfx-animation.md: §4 closing paragraph | none | vfx-anim | none: captures only | yes | PENDING |

## Afternoon additions, 2 December (AF)

These rows came from the afternoon's reports and the lead's review, after the 08:40 count. They are not in the row counts above.

| id | action (one line) | source (report + section) | files touched | kind | risk | Studio verify? | status |
|---|---|---|---|---|---|---|---|
| AF-1 | Load the eight client modules review 2b flagged with `WaitForChild(...) :: ModuleScript` instead of dot-indexing, so `--!strict` passes and a module that replicates late cannot error at boot | postcommit-review-client-2b.md: §7, §9, §10 (the low), §11 to §14, §17 | `src/client/Controllers/ObjectiveController.luau`; `src/client/Controllers/SpellHud.luau`; `src/client/Controllers/EnvironmentController.luau`; `src/client/Controllers/FoliageWind.luau`; `src/client/Controllers/FighterAnimations.luau`; `src/client/Controllers/BossMusic.luau`; `src/client/Controllers/LandscapeBudget.luau`; `src/client/Controllers/TargetPlate.luau` | code-health | low: module loading only | yes | PENDING |
| AF-2 | Make `ProfileSchema.Migrate` keep the fields it does not know. `ProfileStore.luau:657` re-runs it on every save, so a server on older code would drop a newer field. Needed before any new save field ships, `market` included | auction-and-schema-research.md (creator call 6) | `src/shared/ProfileSchema.luau`; `src/server/ProfileStore.luau` | persistence | high: every save passes through it | yes | PENDING |
| AF-3 | Add the `Master` and `Ui` SoundGroups from audio.md section 6, and play HudKit's UI sounds through `Ui` | music-ambience-levels.md: §4.1 item 3 | `src/client/Controllers/SpatialAudio.luau`; `src/client/Controllers/HudKit.luau` | audio | low: client mix | yes | PENDING |
| AF-4 | Fade the ForgeInterior loop out over 0.7 s like the other beds, instead of stopping it dead | music-ambience-levels.md: §1.5 | `src/client/Controllers/SoundscapeController.luau` | audio | low: client loop | yes | PENDING |
| AF-5 | Put WaterfallRoar on Ambience at 0.38 and cut `Roar` from 300 to 180 studs, so it stops doubling the Amberfall roar 7.4 dB above the other beds | music-ambience-levels.md: §3.2; §3.3 item 3 | `src/server/Services/LandmarkWorld.luau` (landmark-owned); `src/shared/LandmarkLayout.luau` (landmark-owned) | audio | low: one loop | yes | PENDING |
| AF-6 | Bring the Vesperhold lightning under the flash budget: two swells in 0.5 s reach grade Brightness 0.12, against a 0.05 cap eased over at least 0.35 s | PLAN.md: card P's flash-source list | `src/client/Controllers/VesperholdAtmosphere.luau` (landmark-owned) | vfx-anim | low: client visuals | yes | PENDING |
| AF-7 | Profile a first Blazing Sun cast with the MicroProfiler, on desktop and in phone emulation. The mood search costs about 104 ms on a first cast on desktop, the Ember settle about 52 ms of it | PLAN.md: creator call 2, lead fix | `src/client/Controllers/ImpactFrame.luau` | perf | none: measurement | yes | PENDING |
| AF-8 | Build Shen's VFX, starting with the first slice of the style guide; meshes by Opus with the Blender skills | shen-vfx-style.md: §4 | Shen's boss VFX (files named when the slice is planned) | vfx-anim | med: boss presentation | yes | PENDING |

## Section 1: File ownership clusters

The 152 PENDING rows split into 32 rows in 13 clusters and 120 rows in the lists after them. No file is in two clusters, and no cluster file belongs to running work. Owners follow the lead's split: Codex for server, DataStore and tests; Opus for client and presentation; agy for audits. Codex is unavailable since wave 3 (PLAN.md: the CLI's default model is rejected for this login), so until it returns Opus takes the Codex clusters, as cards L, M, N and O already do. PLAN.md fixes a static perf lead only after a capture confirms it, so every perf row below waits for its capture.

| # | cluster | owner | PENDING rows |
|---|---|---|---|
| 1 | Photosensitivity | Opus | VFX-4.1, VFX-4.2, VFX-4.3, VFX-4.4 |
| 2 | Enemy plates and combat HUD | Opus | SC-17b, GEN-29 |
| 3 | Combat core | Codex | SC-3, SC-7, SC-15, GEN-25 |
| 4 | Audio licence checks | agy | AU-16, AU-17 |
| 5 | AI perception and boss tactics | Codex; Opus for the clip | SC-6, SC-14, SG-3.5 |
| 6 | Forge repair | Codex | EC-5, EC-6, EC-7, EC-9, EC-18 |
| 7 | Boss cloth and Shen line | Opus | SC-9, SG-1d, ST-3.6 |
| 8 | Camera | Opus | SC-12 |
| 9 | HUD shell | Opus | GEN-31 |
| 10 | Animation selection | Opus | SC-13 |
| 11 | Audio generation | Opus with ElevenLabs | AU-24, AU-25, AU-26, AU-27 |
| 12 | Arsenal text | Opus | SG-3.4 |
| 13 | Sanctuary censers | Opus | ST-2.1 |

### Files held by other work (do not assign)

| owner | state | files |
|---|---|---|
| card I (Opus) | running; diffs in all five files | `src/client/Controllers/EnemyDissolve.luau`, `src/client/Controllers/BlazingSunShow.luau`, `src/client/Controllers/SunForms.luau`, `src/client/Controllers/VoidStage.luau`, `src/client/Controllers/BossCinematics.luau` |
| card L (Opus) | running | `tools/test_transaction_semantics.luau` (EC-20), `tools/test_perilous_guard.luau` (GEN-4) |
| card M (Opus) | running | `src/client/Controllers/GameFeelController.luau` (AH-2b) |
| card N (Opus) | running | `src/server/Services/TutorialService.luau`, `src/server/Services/WorldService.luau` (one hook) and a new analytics wrapper, whose path PLAN.md does not give. GEN-1 also cites `src/shared/TutorialRules.luau`, so hold that file until card N hands off. |
| card O (Opus) | running | `src/client/Controllers/LandscapeBudget.luau`, `src/server/Services/ArenaLighting.luau`, `src/server/Services/PerfBudget.luau`, `src/server/Services/TownsfolkService.luau` |
| agy | running, read-only | The audit of 15 GEN design checks writes only `outputs/research/asuras-path-development/gen-checks-audit.md`, which it began at 08:42. A fix it asks for goes to whichever cluster owns the file. |
| cards C, F, G, H, J, wave 1, agy and the lead | finished, not committed | card C: `src/client/Controllers/FighterAnimations.luau`, `src/client/Controllers/WeaponTrails.luau`, `src/client/Controllers/CombatVfx.luau`, `src/server/CharacterService.luau`, `src/client/Controllers/WorldStateController.luau`, `src/client/Controllers/GameFeelController.luau`, `tools/test_jian_heavy_presentation.luau`; card F: `src/server/Services/BossAttackService.luau`, `src/client/Controllers/BossEffects.luau`, `tools/test_boss_hazard_cancel.luau`; card G: `src/client/Controllers/TargetPlate.luau`, `src/client/Controllers/DuoBars.luau`, `src/client/Controllers/BossHud.luau`, `src/client/Controllers/HudVisibility.luau`, `src/client/Controllers/WaypointMarker.luau`, `src/client/Controllers/ObjectiveController.luau`, `src/client/Controllers/ArsenalEquipment.luau`, `src/client/Controllers/WorldMapController.luau`; card H: `src/server/Services/AIService.luau`, `tools/test_boss_allowed.luau`; card J and the lead (M6): `src/server/ForgeService.luau`, `src/server/ShopService.luau`, `src/server/Services/DialogueActions.luau`, `src/shared/NarrativeCatalog.luau`, `src/client/Controllers/DialogueView.luau`, `src/shared/DialogueRules.luau`, `src/server/Services/DialogueService.luau`, `tools/test_merchant_sell.luau`, `tools/test_progression_runtime.py`; agy: `tools/sim_level_hours.luau`, `outputs/research/asuras-path-development/level-hours.md`, `outputs/research/asuras-path-development/root-readers-audit.md`; the lead: `src/client/Controllers/SpatialAudio.luau` (AU-13), `assets/CREDITS.md` (AU-15), `src/client/Controllers/WorldStateController.luau` and `tools/test_session_cleanup.luau` (the root fix, LT-U2a); wave 1: the perf-ui and lifetime files. Commit these before a cluster edits them. |

### 1. Photosensitivity (Opus): VFX-4.1, VFX-4.2, VFX-4.3, VFX-4.4
- **Files:** `src/client/Controllers/ImpactFrame.luau`, `src/shared/EffectsPreference.luau`, `src/client/Controllers/SkillFx.luau`, `src/client/Controllers/CombatVfx.luau`
- **Value:** the standing rule is that nothing may flash. ImpactFrame's white full-viewport frame and 30 Hz line regeneration, SkillFx.flash and the CombatVfx burst light break it in ordinary casts and contacts today.
- **Acceptance:** test_jian_heavy_presentation, test_combat_presentation, test_audiovisual, test_combat_contact and test_device_layout pass. New checks fail on HEAD and pass after the fix: Screen.frame has no opaque full-viewport background and regenerates no pattern on a 30 Hz loop; reduced flashes scale saturation and tint as well as brightness; SkillFx.flash and the CombatVfx burst create no PointLight. The lead's paired captures (VFX-4.5) sign off: absolute ΔY at most 0.05 and under 2% of the viewport changed.
- **Depends on:** the lead commits card C's CombatVfx diff first.

### 2. Enemy plates and combat HUD (Opus): SC-17b, GEN-29
- **Files:** `src/client/Controllers/CombatHud.luau`, `src/client/Controllers/EnemyBars.luau`, `src/client/Controllers/EnemyPlate.luau`, `src/client/Controllers/PlateLayout.luau`
- **Value:** lethal and parryable warnings read before the rest of the HUD, and plate layout stops running every step.
- **Also fix here (found while checking; no report names it):** `src/client/Controllers/EnemyBars.luau` line 104 swaps the posture bar between Ivory and Gold at 3 Hz while stance is broken (`(os.clock() * 6) % 2 < 1`). It is in HEAD and breaks the no-flash rule.
- **Acceptance:** test_hud_layout, test_device_layout, test_boss_presentation, test_boss_encounters, test_boss_allowed and test_boss_mixup pass. Warnings still update in the same frame (SC-17b). A new check holds the posture bar to one colour while broken. EnemyBars and EnemyPlate have no suite today, so the worker adds one.
- **Depends on:** the lead commits the wave-1 diffs in these files (card E reviewed them); GEN-29 needs a Studio look by the lead. GEN-5, GEN-6 and GEN-18 are in agy's audit. A fix it asks for joins this cluster, and GEN-5's would add `src/shared/BossEncounterRules.luau`.

### 3. Combat core (Codex): SC-3, SC-7, SC-15, GEN-25
- **Files:** `src/server/CharacterService.luau`, `src/simulation/CombatRules.luau`, `src/client/Controllers/InputController.luau`, `src/client/Bootstrap.client.luau`, `src/client/Controllers/WorldStateController.luau`, `src/shared/Config.luau`
- **Value:** the server combat step, its cue traffic and the client's world-state tracking run in every fight. Facing forgiveness decides how combat feels.
- **Acceptance:** test_combat_contact, test_stage2_timing, test_stage2_closure, test_asura_stage1, test_asura_stage2, test_asura_stage3, test_stage3_motion, test_armor, test_arsenal_codex, test_boss_encounters, test_boss_allowed, test_jian_heavy_presentation, test_live_world_mechanics, test_movement, test_omni_combat and test_session_cleanup pass, plus test_perilous_guard once card L hands it off. A new GEN-25 facing check fails on HEAD.
- **Depends on:** the lead commits card C's CharacterService and WorldStateController diffs and the lead's root fix (LT-U2a); a capture confirms SC-3, SC-7 and SC-15; the lead sets the GEN-25 turn limit, since it changes server targeting. GEN-15, GEN-16 and GEN-33 are in agy's audit. A fix it asks for joins this cluster, and GEN-33's would add `src/simulation/WeaponSchema.luau`. PM-A8 and EC-15 also cite Config, but they wait for the landmark session and the creator.

### 4. Audio licence checks (agy): AU-16, AU-17
- **Files:** none. This is read-only research, and the lead records the result.
- **Value:** confirms that the 26 voiced clips may ship before any public build carries them. The credits are written (AU-15, done by the lead); the licence and platform checks are not.
- **Acceptance:** one note per library voice named in `assets/CREDITS.md`, citing the ElevenLabs voice-library terms that cover it, and one note on the Roblox policy for AI-generated voice, each with the page and the date it was read.
- **Depends on:** AU-1, the creator's choice of monk voice, fixes the final voice list.

### 5. AI perception and boss tactics (Codex; Opus for the clip): SC-6, SC-14, SG-3.5
- **Files:** `src/server/Services/AIService.luau`, `src/server/Services/BossTactics.luau`, `src/server/Services/BossMotion.luau`, `NEW: assets/animations/Monk_BowKneel.rbxmx`
- **Value:** AI perception and boss partner lookups are ranks 6 and 14 of the script cost. The monk's bow opens the slice fight.
- **Acceptance:** test_boss_allowed, test_boss_encounters, test_boss_mixup, test_boss_hazard_cancel, test_boss_presentation, test_iron_bull, test_twins_monastery, test_combat_contact, test_omni_combat, test_colosseum_runtime, test_live_world_mechanics, test_ordinary_foe_fairness and test_boss_runtime.py pass. The lead runs test_monastery_discovery and test_opening_tutorial under their own names.
- **Depends on:** the lead commits card H's AIService diff; a capture confirms SC-6 and SC-14; Opus authors the bow clip in Blender before Codex wires its timing.

### 6. Forge repair (Codex): EC-5, EC-6, EC-7, EC-9, EC-18
- **Files:** `src/shared/ProgressionRules.luau`, `src/shared/RPGInventory.luau`, `src/shared/ForgeQuote.luau`, `src/server/ForgeService.luau`, `NEW: tools/test_forge_repair.luau`
- **Value:** a boss death costs a repair at the forge, which gives Essence a sink.
- **Acceptance:** the new test_forge_repair fails on HEAD, including a check that `RPGInventory.migrate` and `validate` keep Broken. test_merchant_sell, test_progression_and_lore, test_live_world_mechanics and test_rest_dialogue pass. The lead runs test_economy_slice, test_quest_rules and test_progression_runtime.py.
- **Depends on:** the creator's EC-13 decision before any of it; the lead commits card J's ForgeService diff. EC-8, which marks the weapon Broken, waits for card N to release WorldService. EC-10, the Repair menu action, waits for the R&D commit.

### 7. Boss cloth and Shen line (Opus): SC-9, SG-1d, ST-3.6
- **Files:** `src/client/Controllers/BossCloth.luau`, `src/client/Controllers/ShenPresentation.luau`, `src/shared/ShenPresentationData.luau`
- **Value:** less cloth solver work at a distance, and Shen gets his stage-6 line.
- **Acceptance:** test_shen_presentation, test_shen_integration.py and test_cloth_sim.py pass, and `git diff` shows no change to barrier code.
- **Depends on:** the creator picks the line's wording and whether it is voiced; a capture confirms SC-9.

### 8. Camera (Opus): SC-12
- **Files:** `src/client/Controllers/CameraController.luau`, `src/client/Controllers/CameraClearance.luau`
- **Value:** the camera runs every frame. This removes its per-frame allocations and repeated transparency writes.
- **Acceptance:** test_camera_shake, test_device_layout, test_movement, test_omni_combat and test_twins_monastery pass. The lead runs test_monastery_route under its own name.
- **Depends on:** card I finishing BossCinematics, which drives boss shots through the camera; a capture confirms SC-12.

### 9. HUD shell (Opus): GEN-31
- **Files:** `src/client/Controllers/InterfaceController.luau`
- **Value:** keeps banners and toasts out of the combat queue during fights.
- **Acceptance:** test_hud_layout, test_device_layout, test_death_note, test_boss_presentation, test_boss_encounters, test_combat_contact, test_rest_dialogue and test_iron_bull pass.
- **Depends on:** the lead commits the wave-1 InterfaceController diff (UI-1, UI-10a, UI-12). GEN-19 is in agy's audit; if it asks for a fix, `src/client/Controllers/HudLayout.luau` joins this cluster. UI-1b stays unplanned.

### 10. Animation selection (Opus): SC-13
- **Files:** `src/client/Controllers/CreatureMotion.luau`, `src/client/Controllers/FighterAnimations.luau`
- **Value:** reuses animation selection storage for every fighter and creature on screen.
- **Acceptance:** test_jian_heavy_presentation, test_stage3_motion and test_boss_presentation pass. The lead runs test_slice_audio_hooks.
- **Depends on:** the lead commits card C's FighterAnimations diff; a capture confirms SC-13.

### 11. Audio generation (Opus with ElevenLabs): AU-24, AU-25, AU-26, AU-27
- **Files:** `outputs/research/asuras-path-development/audio/voice/`, `outputs/research/asuras-path-development/audio/sfx/`, `outputs/research/asuras-path-development/audio/normalised/normalise.py`, `outputs/research/asuras-path-development/audio/normalised/manifest.csv`
- **Value:** town barks and boss vocals for the next audio wave.
- **Acceptance:** normalise.py brings dialogue to -20 LUFS, and the manifest gains one row per new clip.
- **Depends on:** AU-1, AU-16 and AU-17.

### 12. Arsenal text (Opus): SG-3.4
- **Files:** `src/shared/ArsenalCatalog.luau`
- **Value:** the Remembrance description names what it cost.
- **Acceptance:** test_arsenal_codex, test_boss_rewards, test_iron_bull and test_live_world_mechanics pass, with item ids unchanged.
- **Depends on:** nothing.

### 13. Sanctuary censers (Opus): ST-2.1
- **Files:** `src/server/Services/SanctuaryBonfire.luau`
- **Value:** six lit censers and one cold stand put the premise in the lobby.
- **Acceptance:** test_objectives, test_objectives_overworld, test_live_world_mechanics, test_asura_stage3, test_campaign_regions and test_persistence_migration pass, with the bonfire logic unchanged.
- **Depends on:** ST-1, the creator's premise approval; a lobby look check in Studio.

### Landmark-owned, leave alone

Files:
- **From the brief and the wave-2 rules:** `src/shared/BiomeDressing.luau`, `src/shared/Overworld.luau`, `src/shared/SliceDressing.luau`, `src/shared/SaltreachKitRegistry.luau` and every `*KitRegistry.luau`, `src/client/Controllers/OverworldAmbience.luau`, `src/client/Controllers/WeatherController.luau`, `src/server/Services/SliceDressingService.luau`, `src/server/Services/LandmarkWorld.luau` and anything under LandmarkWorld, `tools/blender/`, `assets/*_KIT_UPLOADED.json` and the landmark suites.
- **Changed in the landmark session's recent commits (win-119 to win-132):** `src/server/Services/BiomeDressingService.luau`, `src/server/Services/VesperholdKit.luau`, `src/client/Controllers/VesperholdAtmosphere.luau`, `src/shared/LandmarkLayout.luau`, `src/shared/EnvironmentProfiles.luau`, `src/server/Services/OverworldService.luau`, `src/server/Services/OverworldTerrainCompute.luau`, `src/server/Services/OverworldTerrain.luau`, `tools/audit_world_routes.luau`.
- **World and Vesperhold builders under the lead's check-in:** `src/server/Services/GothicCitadel.luau` (perf-baseline hands it to the landmark session), `src/server/Services/OverworldTerrainWorker.server.luau`, `src/server/Services/RegionDecor.luau` (shared dressing that the Vesperhold loader uses).

**Blocked (40 rows), held until the landmark session releases these files:** PL-M4, PB-2, PD-2, PD-3, PD-4, PD-5, PD-6, PD-7, PD-8, PM-A1, PM-A2, PM-A4a, PM-A5b, PM-A8, PM-B1b, PM-B2, PM-B3, PM-B4, PM-B6, PM-B7, PM-B9, PM-B10, SC-1, SC-2, SC-11, SC-18, SG-3.1, SG-3.6, ST-2.4, ST-3.7, ST-5.8, TR-1, TR-2, TR-3, TR-4, TR-5, TR-6, TR-7, TR-8, TR-10.
- The perf leads here (PB-2, PD-2 to PD-8, PM-A1, PM-A2, PM-A4a, PM-B1b, PM-B2, PM-B3, PM-B4, PM-B6, PM-B7, PM-B9, PM-B10, SC-1, SC-2, SC-11, SC-18) could go to the landmark session as one batch, as PLAN.md M4 already does for the Vesperhold shadow pass.
- PM-A8 and ST-2.4 also wait for the R&D commit. PM-A8 also touches the lead-owned `default.project.json`, and PM-A5b also touches the lobby's `src/server/Services/SanctuaryService.luau`.

### Wait for R&D slice commit

Files: `src/shared/PresentationAssets.luau`, `src/client/Controllers/GameFeelController.luau`, `src/client/Controllers/SoundscapeController.luau`, `src/client/Controllers/SpatialAudio.luau`, `src/client/Controllers/EnvironmentController.luau`, `src/client/Controllers/DialogueController.luau`, `src/client/Controllers/ObjectiveController.luau`, `src/shared/NarrativeCatalog.luau`, `src/shared/Objectives.luau`, `src/server/Services/DialogueService.luau`, `src/server/Services/DialogueActions.luau`, `src/shared/DialogueRules.luau`, `src/server/Services/NarrativeWorld.luau`, `src/shared/QuestRules.luau`.

**Blocked until R&D slice lands (29 rows):** AU-4, AU-9, AU-11b, AU-21, AU-22, AU-23, EC-10, SC-20b, SC-21, SI-7b, SG-1b, SG-2.1, SG-2.5, SG-2.6, SG-2.9, SG-3.2, SG-3.7, SG-3.8, SG-3.9, ST-2.2, ST-2.3, ST-3.3, ST-3.4, ST-5.1, ST-5.2, ST-5.4, ST-5.5, ST-5.6, ST-5.7.
- Card M holds GameFeelController (AH-2b), so SG-1b also waits for its handoff. AU-4 goes in SpatialAudio after the lead's AU-13 edit; its Codex card exited before starting.
- ObjectiveController carries card G's uncommitted diff (SC-20b). Card G skipped the matching objective change (UI-13d) because a missed input would show a stale objective, so SC-20b needs the same care.
- Card J's Sell edits in DialogueActions and NarrativeCatalog, and the lead's DialogueRules and DialogueService edits, are finished but not committed (EC-10, ST-2.3). EC-10 also needs a `Repair` packet shape in DialogueRules: card J found that every sale was dropped until the lead added the `Sell` shape.
- SG-2.5, SG-3.2 and SG-3.9 change voiced lines (Section 2). SG-2.1 and SG-2.6 need a name from the creator first, and ST-2.2 and ST-2.3 need answers to ST-6.

### Held for running cards (7 rows)
- SC-16: `src/client/Controllers/SunForms.luau` belongs to card I. Dispatch it to Opus with FireStorm, NovaScenery and CelestialPillar when card I finishes.
- PM-A3, SC-8, SC-10, SC-19 and AU-11a: `src/client/Controllers/LandscapeBudget.luau`, `src/server/Services/TownsfolkService.luau` and `src/server/Services/PerfBudget.luau` belong to card O. When it finishes, PM-A3 and SC-10 go out together as landscape and lights, SC-8 and AU-11a together as townsfolk, and SC-19 alone.
- EC-8: `src/server/Services/WorldService.luau` belongs to card N. EC-8 joins cluster 6 when card N finishes.

### Not planned: perf-ui residuals the lead closed (8 rows)
UI-1b, UI-3b, UI-6c, UI-7b, UI-8b, UI-9b, UI-13c and UI-13d. The lead closed perf-ui leads 1 to 13 after cards A, B and G. Cards B and G left these parts because each changes what the player sees, needs Studio to judge, or risks a stale objective (PLAN.md wave log).

### Lead-owned (6 rows)
PM-A5a (StreamingTargetRadius in `default.project.json`), PL-N1, PL-N2, PL-N3, PL-N5 and PL-N6.

### Creator decisions (16 rows)
PL-M7b, EC-2, EC-3, EC-13, EC-14, EC-15, GEN-21, GEN-24, SG-2.2, SG-2.3, SG-2.4, SG-2.7, SG-2.8, ST-1, ST-6 and AU-1. EC-14 and EC-15 wait for the M7 auction answers. GEN-24 changes AI and death outcomes. GEN-21 and GEN-24 would also touch card N's files.

### Studio-only checks for the lead (11 rows)
PL-M1, PL-M2, PL-S1, AU-18, EC-22, GEN-17, PB-3, PB-4, LT-M1, TR-9 and VFX-4.5.

### Research only, no code (3 rows)
GEN-14, GEN-26 and GEN-34.

**Accounting:** 32 cluster rows + 40 landmark + 29 R&D + 7 held + 8 not planned + 6 lead + 16 creator + 11 Studio + 3 research = 152 PENDING rows.

**When the GEN audit lands:** each of its 15 rows becomes DONE if the check holds. Otherwise it becomes PENDING where its file sits: GEN-5, GEN-6 and GEN-18 in cluster 2; GEN-15, GEN-16 and GEN-33 in cluster 3; GEN-19 in cluster 9; GEN-9 and GEN-22 behind the R&D commit; GEN-2, GEN-3, GEN-32 and GEN-35 behind card N; GEN-27 and GEN-30 with the lead.

## Section 2: Story and dialogue changes that would desync recorded voice

Checked against `outputs/research/asuras-path-development/audio/normalised/manifest.csv` and the node text in `src/shared/NarrativeCatalog.luau`. Clips are found by node id, so renaming a voiced node breaks its clip as surely as rewording it.

| row id | line or node | recommended change | voiced? | desync risk |
|---|---|---|---|---|
| SG-1a | The bell-errand nodes, shipped with v2 text: Lin BellOffer, BellAccepted, BellWho, BellReminder, BellDone; Gao BellOre, BellForge, BellRing; Hermit SevenPoured, SeventhBell | Keep v2. The v1 text in story.md §4.6 is superseded | yes: `voice_v2/lin_bell_*.mp3`, `voice_v2/gao_bell_*.mp3`, `voice_v2/hermit_seven_poured.mp3`, `voice_v2/hermit_seventh_bell.mp3` | none as shipped; high if the v1 text comes back |
| ST-4.7 item 1 | Hermit SevenPoured and SeventhBell | story.md names the node EmptyHook | yes: `voice_v2/hermit_seven_poured.mp3`, `voice_v2/hermit_seventh_bell.mp3` | high if a node id is renamed |
| SG-2.5 | Gao.Greeting: "I lost my eyes to the Jade Cataclysm…" | Say "the Breaking" instead | yes: `voice/gao_greeting.mp3` (9.33 s) | high: the clip says "Jade Cataclysm" |
| SG-3.2 | Lin.Greeting ("…let stolen Qi become strength.") and Lin.Ascend | Reframe Essence as the price the sovereigns paid | yes: `voice/lin_greeting.mp3` (11.0 s), `voice/lin_ascend.mp3` (10.53 s) | high if either line changes |
| SG-3.9 | Lin.Release: "Six chains have fallen silent…" | A longer Release line | yes: `voice/lin_release.mp3` (12.12 s) | high unless the addition is a new clip or node |

No desync from: SG-1c and ST-3.5 (ShenLate is a new node with its own clip), ST-3.3 (gates a choice and keeps the text), SG-2.9 (the voiced lines say "Emissary", not "Asura"), SG-1b (wiring only; the clips exist), SG-1d and ST-3.6 (Shen's line has no clip), ST-2.2 and ST-2.3 (new lines), SG-2.1 and SG-2.6 (no voiced line speaks Shen's display name or Lin's title).

## Section 3: Milestones

### NPC voice coverage

| NPC | node | voice (manifest.csv) | node in NarrativeCatalog |
|---|---|---|---|
| Gao | Greeting | yes: `voice/gao_greeting.mp3` | yes |
| Gao | Forge | yes: `voice/gao_forge.mp3` | yes |
| Gao | Armor | yes: `voice/gao_armor.mp3` | yes |
| Gao | Remembrance | yes: `voice/gao_remembrance.mp3` | yes |
| Gao | BellOre | yes: `voice_v2/gao_bell_ore.mp3` | yes |
| Gao | BellForge | yes: `voice_v2/gao_bell_forge.mp3` | yes |
| Gao | BellRing | yes: `voice_v2/gao_bell_ring.mp3` | yes |
| Lin | Greeting | yes: `voice/lin_greeting.mp3` | yes |
| Lin | Summons | yes: `voice/lin_summons.mp3` | yes |
| Lin | Ascend | yes: `voice/lin_ascend.mp3` | yes |
| Lin | Release | yes: `voice/lin_release.mp3` | yes |
| Lin | Postgame | yes: `voice/lin_postgame.mp3` | yes |
| Lin | Shen | yes: `voice/lin_shen.mp3` | yes |
| Lin | ShenLate | yes: `voice_v2/lin_shen_late.mp3` | yes |
| Lin | BellOffer | yes: `voice_v2/lin_bell_offer.mp3` | yes |
| Lin | BellAccepted | yes: `voice_v2/lin_bell_accepted.mp3` | yes |
| Lin | BellWho | yes: `voice_v2/lin_bell_who.mp3` | yes |
| Lin | BellReminder | yes: `voice_v2/lin_bell_reminder.mp3` | yes |
| Lin | BellDone | yes: `voice_v2/lin_bell_done.mp3` | yes |
| Hermit | Greeting | yes: `voice/hermit_greeting.mp3` | yes |
| Hermit | Trade | yes: `voice/hermit_trade.mp3` | yes |
| Hermit | Weakness | yes: `voice/hermit_weakness.mp3` | yes |
| Hermit | SevenPoured | yes: `voice_v2/hermit_seven_poured.mp3` | yes |
| Hermit | SeventhBell | yes: `voice_v2/hermit_seventh_bell.mp3` | yes |
| Oath-Bound Monk | Sighted bark (Q5) | yes: `voice_v2/monk_sighted.mp3` | no: combat bark, no node |
| Oath-Bound Monk | Falls bark (Q6) | yes: `voice_v2/monk_falls.mp3` | no: combat bark, no node |
| Caravan hand | road bark | no: `audio/voice/bark_caravanHand_road.mp3` exists but is not in the manifest | no |
| Merchant | weights bark | no: `audio/voice/bark_merchant_weights.mp3`, not in the manifest | no |
| Stroller | farewell bark | no: `audio/voice/bark_stroller_farewell.mp3`, not in the manifest | no |
| Stroller | heat bark | no: `audio/voice/bark_stroller_heat.mp3`, not in the manifest | no |
| Water carrier | water bark | no: `audio/voice/bark_waterCarrier_water.mp3`, not in the manifest | no |
| Shen | Q15 "Seventh. You crawled back." | no | no |
| **Totals (32 entries)** | | **26 voiced** | **24 nodes; 24 both; 2 voiced without a node; 0 nodes without voice; 6 neither** |

The manifest has 35 rows: these 26 voice clips, 8 SFX and the forge interior loop.

### Merchant trade

| | what | where |
|---|---|---|
| Exists | Buying from the Hermit: `Forge.Trade` checks distance with `near`, then charges and grants inside one transaction | `src/server/ForgeService.luau` (`Forge.Trade`, line 84) |
| Exists | Seven trade items with buy prices: ore 80, shard 240, core 700, three gems at 600, talisman 400 | `src/shared/NarrativeCatalog.luau` (`Catalog.Trades`, line 45) |
| Exists | Trade and Sell are purchase actions, so a changed offer is refused. Packets are dropped while a trade is in flight, which already stops a double click trading twice (EC-1) | `src/server/Services/DialogueService.luau` (`PURCHASES` line 24, busy check line 69, revision bump line 114) |
| Exists | The trade panel | `src/client/Controllers/DialogueView.luau` |
| Exists | Leased-profile transactions with `lastOperation` idempotency, plus Retry and Receipt | `src/server/ProfileStore.luau` (`Store.Transaction` line 632, `lastOperation` lines 653 and 674, `Store.Retry` line 533, `Store.Receipt` line 703) |
| Exists | A token-bucket rate limit | `src/infrastructure/IntentProtocol.luau` (`Protocol.Take`, line 21) |
| Built, not committed (card J; the lead verified it) | Selling to the Hermit. `Forge.Sell` takes 1 to 99 and re-checks distance and stock inside the transaction, at 10, 60, 175, 150 and 100 Essence. `Shop.Sell`, the Sell branch and the Trade panel's Sell rows reach it, behind the dialogue rate limit. The lead added the `Sell` packet shape. test_merchant_sell (114 checks) and test_progression_runtime.py (184) pass | `src/server/ForgeService.luau` (`Forge.Sell`, line 97); `src/server/ShopService.luau` (line 134); `src/server/Services/DialogueActions.luau` (line 39); `src/client/Controllers/DialogueView.luau`; `src/shared/NarrativeCatalog.luau` (`Sell` prices, lines 45 to 47); `src/shared/DialogueRules.luau`; `tools/test_merchant_sell.luau`; `tools/test_progression_runtime.py` |
| Proposed | The Salt Compact as a trade faction | story.md §2.3 (ST-2.3) |

`src/server/ShopService.luau` is the Robux shop. Its only part in Essence trades is to forward the forge calls that DialogueActions makes (`Shop.Trade` and `Shop.Sell`, lines 133 and 134).

**Smallest next step:** the lead plays one sale and one sale against a stale panel in Studio, single-client and then multiplayer, and commits the Sell paths with the rest of the pass.

### Auctions

| | what | where |
|---|---|---|
| Exists | No auction code. Nothing in `src` uses AuctionService, MemoryStoreService or MessagingService | none |
| Reusable | A match journal with create, finish and read | `src/server/MatchJournal.luau` (`Journal:Create` line 5, `Journal:Finish` line 12, `Journal:Read` line 22) |
| Reusable | A separate DataStore ledger for cross-player stakes | `src/server/Services/WagerLedger.luau` (`AsuraSpectatorWagers_v1`, line 13) |
| Reusable | Stake recovery and settlement | `src/server/Services/WagerService.luau` (`Service.Recover` line 31, `Service.Resolve` line 54, `Service.Start` line 106, `Service.Close` line 128) |
| Reusable | Leased-profile transactions | `src/server/ProfileStore.luau` (Transaction, Retry, Receipt) |
| Constraint | The profile schema is version 4, and the reconcile step expects it | `src/shared/ProfileSchema.luau` (`CURRENT_SCHEMA_VERSION = 4`, line 52); `src/server/ProfileBridge.luau` (`Bridge.reconcile`, line 24) |
| Proposed | Listing, buying, cancelling and expiry with a 5% fee and a 2% deposit; two-phase writes; request ids; recovery | economy.md §5.1 to §5.8, test §7.5; PLAN.md M7 |
| Proposed | Escrow and holds in the leased profile, one listing key per sale, AuctionService and AuctionLedger, test_auction_house, a schema bump from 4 to 5 | `outputs/research/asuras-path-development/auction-house-design.md` (§9 lists the open questions) |

**Smallest next step:** the creator answers design questions 1 to 4 and 7 (7 is the schema bump); then EC-14, the pure auction-model test, can start.

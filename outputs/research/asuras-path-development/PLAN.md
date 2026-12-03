# Asura's Path research and development pass: plan

Lead: Claude (Opus 5.5) in the Windows checkout `C:\Users\disha\AsurasPath`, branch `ux/onboarding-overhaul`.
Started 1 Dec 2026. Update this file after each wave and before any handoff. After a context compaction, reread it before resuming.

## Objective
1. Run parallel research (audio, story, economy, terrain and tools, genre, VFX and animation) and read-only performance diagnosis.
2. Record a measured Studio baseline, fix the worst verified bottleneck, re-measure the same workload, then repeat for the next one.
3. Build one playable slice: a voiced NPC gives a quest, the player clears an encounter, and spends the reward at the blacksmith (Master Smith Gao). Add ambience, combat SFX, and one polished VFX and animation sequence.

## Skills and workers (recorded 1 Dec 2026)
| Item | Exact name | Purpose here | Status |
|---|---|---|---|
| ECC orchestration skill | `ecc:team-agent-orchestration` | One owner per card, file scope, state, evidence and a merge gate for each worker | Loaded by the lead |
| ECC performance skill | `ecc:benchmark-optimization-loop` | Baseline, change one thing, re-measure the same workload | Load at the profiling step |
| Roblox engineering | `ro-engineer:ro-engineer` plugin v1.0.2 (cache `ro-engineer/1.0.2`); project copy `.agents/skills/ro-engineer/SKILL.md` | All Luau implementation and review | Available, v1.0.2 meets the floor |
| Anti-slop | `.agents/skills/antislop/` (MIT, vendored), mode "during" | Core rules plus `antislop-copywriting` for in-game text and docs, `antislop-code` for code, `antislop-ui` and `antislop-human` for ScreenGuis | Available |
| Roblox Studio MCP skills | `rbx-perf-profiling`, `rbx-scene-analysis`, `rbx-docs-search` | MicroProfiler and scene evidence for the baseline | Load through `list_roblox_skills` first |
| Worker: Sonnet research | `general-purpose`, model `sonnet` | Five research briefs | Available |
| Worker: Gemini | `agy-worker` (Antigravity, Gemini 4 Neon High); wrapper runs on `sonnet` because Haiku hit its limit | Video selection, parts and models audit, UI audit | Available; agy has a 10-minute print timeout, so each job is kept small |
| Worker: Codex | `codex-worker` (Codex, GPT-6.2 Sol High); wrapper runs on `sonnet` | VFX and animation video study, script and effect-lifetime diagnosis | Available |
| Styl Editor | STYL plugin, installed 28 Nov as `Styl Animator.rbxmx` in `%LOCALAPPDATA%\Roblox\Plugins` | Styling work in Studio | Used 2 Dec: Animator Pro on the Jian heavy clip (see "Styl Editor record") |

Unavailable or substituted:
- agy (Gemini) hit a 429 quota limit on 2 Dec while writing the implementation backlog. Fallback: an Opus general-purpose agent ran the same brief.
- Codex hit its usage limit on 2 Dec (back at 04:55). It stopped mid-edit on WeaponTrails, BossEffects, FoliageWind and the Sakura HUD, before UiWindow, ArsenalPanel and item inspection began. Fallback: Opus general-purpose agents finished or redid each card from the same brief.

## Styl Editor record (2 Dec 2026)
- **Where it is.** STYL Pro sits on the Studio Plugins tab: Animator, 2D Draw, Asset Library, Sound Design, VFX Creator, STYL Effects, Rig Studio, STYL+, STYL Revamp and Blender Mode. Its windows are DockWidgetPluginGuis such as StylRigAnimator, StylEffects and StylSoundDesign. Its interface draws in CoreGui.
- **What was used.** Animator Pro, on a temporary R15 audition rig (`RD_StylAudition_Rig`) carrying the uploaded Jian.Heavy clip (`rbxassetid://137612205425483`). STYL imported the clip as Roblox Animation Editor work and turned its baked frames into editable keys: 15 animated tracks over frames 0 to 41 at 60 fps.
- **What it showed:**
  - The clip has 42 baked keyframes (0 to 683 ms) and no KeyframeMarkers. The heavy's release cue therefore has to come from the 300 ms clip-clock crossing, because `GetMarkerReachedSignal` would never fire. The Jian worker was told.
  - Frame 18 (300 ms) holds the lunge release (`captures/styl_jian_heavy_f18_release.jpg`).
  - STYL kept its densest keys in frames 7 to 17, the drive into the release (`captures/styl_animator_jian_heavy_timeline.jpg`). Its stock Punch recipe would place anticipation at frame 10.
- **Place hygiene.** STYL saves its project data inside the place, at `ServerStorage.StylAnimator`: rig animations, tracks and a per-user folder. If that folder is not removed, any STYL work is saved with the place. I removed that folder, the audition rig and the temporary `RBX_ANIMSAVES` entry. Afterwards, nothing STYL-related remained outside CoreGui. No STYL script was inserted. The clip was inspected, not changed, and nothing was saved to Roblox during this step.

## Wave 1 assignments (launched together)
Every worker writes only its own file under `outputs/research/asuras-path-development/` and returns only the path. Research workers do not edit `src/`, `assets/`, `tools/`, `default.project.json` or Studio. The lead owns all Studio work and all shared implementation files.

| Card | Owner | Output | Out of scope |
|---|---|---|---|
| R1 NPC voices and world audio | Sonnet `general-purpose` | `audio.md`, generated files in `audio/` | Lore canon, VFX implementation |
| R2 Story and lore | Sonnet `general-purpose` | `story.md` | Economy balancing, voice casting |
| R3 Currency, smithing and trade | Sonnet `general-purpose` | `economy.md` | Robux monetisation, production auction house |
| R4 Terrain and external tools | Sonnet `general-purpose` | `terrain-and-tools.md` | Replacing engine systems, copying reference layouts, overriding the Bellwood creator reference and work order |
| R5 Genre videos and reusable skill | Sonnet `general-purpose` (lead) paired with G1 | `genre-research.md`, project-local skill `.agents/skills/arpg-genre-practice/SKILL.md` | Live economy, monetisation implementation |
| G1 Genre video selection | `agy-worker` | `genre-videos-agy.md` (merged by R5) | Same as R5 |
| V1 VFX and animation footage | `codex-worker` | `vfx-animation.md` | Implementation (the lead builds the prototype) |
| P1 Script cost | `codex-worker` | `perf-scripts.md` | Code changes |
| P2 Combat and VFX lifetime | `codex-worker` | `perf-effects-lifetime.md` | Code changes |
| P3 Parts, models and streaming | `agy-worker` | `perf-parts-models.md` | Code changes |
| P4 UI cost | `agy-worker` | `perf-ui.md` | Code changes |
| L1 Measured baseline | Lead | `perf-baseline.md`, `captures/` | — |

Merge gate for research cards: the file exists, every claim names its source (repo path, URL with timestamp, or Studio capture), and every external asset or tool carries a verified licence.
Merge gate for performance cards: a reproducible scenario, exact file or instance paths, and static leads kept apart from measured bottlenecks.

## Dependencies
- The slice quest needs R2 (quest beats), R3 (reward and forge numbers) and R1 (voice lines and SFX files).
- The VFX and animation prototype needs V1.
- The first performance fix needs L1 plus P1 to P4. Only measured bottlenecks are fixed. A static lead is fixed only after a capture confirms it.
- R5 merges G1's file when it is ready. The lead tells R5 when G1 finishes.

## Current decisions and limits
- Never Publish. Save only to Development place 118614906972571 (universe 10777041159) after Play verification.
- Never modify `places/AsurasPath.rbxlx` or `outputs/AsurasPath.rbxlx`. Never break the lobby, combat, progression, persistent IDs or the Shen barrier.
- Keep module contracts, server authority (ForgeService checks distance and state again inside each transaction), and Schema version 4 attributes.
- Sourcing: CC0, CC-BY (credited), MIT-style, ElevenLabs. No NC, ND, paid, unclear, Creator Store or Meshy.
- Nothing may flash or strobe (photosensitivity).
- Studio is shared with the landmark session [Finish win-132 landmark integration] (`local_ad556150-847e-4495-8e69-3ed2b3aa693f`). That session owns `BiomeDressing`, `Overworld`, `SaltreachKitRegistry`, the `*_KIT_UPLOADED.json` files, `kit_registry.py`, the landmark tests, `tools/blender/overworld/*` and `outputs/claude-open-world-2026-11-14/**`. Agree Play and save windows with it before entering Play.
- Stage explicit paths only. Leave `.gitignore`, `outputs/ui-concepts-2026-11-28/`, the Obsidian sync files and the PROJECT_STATE STYL line untouched.

## Existing systems the slice builds on (read 1 Dec)
- NPCs: `src/shared/NarrativeCatalog.luau` holds Gao (Master Smith, Sanctuary forge), Lin (Shrine Maiden) and the Wandering Hermit (overworld `HermitHut`). Conversations run through `DialogueService` and `DialogueActions`, and `DialogueRules.valid` checks packet shapes.
- Blacksmith: `src/server/ForgeService.luau` (Upgrade, Infuse, Equip, Armor; Trade at the Hermit). It checks proximity and state outside and inside `PersistenceService.Transaction`. `ForgeQuote` drives Gao's panel.
- Currency: `qiEssence` in `ProfileSchema`. Materials: Spirit Iron Ore, Starfall Shard, Dragonite Core and gems in `NarrativeCatalog.Trades`.
- Audio: `assets/OVERWORLD_AUDIO_UPLOADED.json` and the controllers `SoundscapeController`, `OverworldAmbience`, `SkillAudio` and `SpatialAudio`.
- VFX: `CombatVfx`, `ImpactFrame`, `WeaponTrails`, `SkillFx`, `SpellVfx`, and on the server `SpellEffects` and `WeaponEffects`.

## Performance protocol (L1)
- The same workloads before and after each fix, with one client unless noted, Studio focused, and the same graphics settings.
  - S1: Sanctuary spawn at the forge, idle for 60 s.
  - S2: the Bellwood exit reveal camera from the handoff (`CFrame.lookAt((-3650,158.5,-2375),(-4200,300,-2200))`, FOV 70), plus Vesperhold, the known worst region.
  - S3: one encounter repeated three times with a respawn between runs. Watch the instance count and memory for growth.
- Record frame time, heartbeat, physics step, instance and primitive counts, memory by category, and MicroProfiler where available.
- Rank by measured impact. Keep static leads in their own list until a capture confirms them.

## Implementation milestones
| Milestone | State |
|---|---|
| M1 Slice: voiced quest, encounter, forge spend | Built. Lin offers the bell errand, the monk on the Bell Terrace road fights, the player lifts the bell, Gao takes the ore, Lin closes it. The local run passes (`test_progression_runtime`, 184 checks): 45 + 205 Essence and 2 ore buy Jian +1. Studio Play pending. |
| M2 Ambience and combat SFX in the slice | Built. Nine combat and forge cues plus the forge bed, all Approved and wired; `test_slice_audio_hooks` 135 passed, 0 failed. Studio listening check pending. |
| M3 One polished VFX and animation sequence | Built 2 Dec (card C): the Jian heavy. Once per swing, at the 300 ms crossing on the clip's own clock, it plays one heavy whoosh. Each contact gets one unlit ember burst and one sound. A 40 ms attacker stop and a small camera nudge for the attacker only follow. The trace is thin brass. There is no light, flash or ring. `test_jian_heavy_presentation` 104 passed. Studio Play pending. |
| M4 Worst verified bottleneck fixed and re-measured | Done 1 Dec. The sun moves in steps (`EnvironmentController`). Vesperhold, throttled: 81 to 181 frames in 12 s, render CPU p95 30.8 to 9.7 ms, worst frame 600 to 76 ms (`perf-baseline.md`). Next by impact: the Vesperhold shadow pass, a handoff to the landmark session. |
| M5 NPC voice coverage beyond the slice | 24 of 24 dialogue nodes voiced (Gao 7, Lin 12, Hermit 5) plus two monk barks, measured 2 Dec by reading `NarrativeCatalog` against `PresentationAssets`. Lin's `ShenLate` (Q14, reveal stage 5) was added on 2 Dec: it replaces `Shen` once the Feast and Founder tablets are read (`QuestRules.shenNode`; `test_progression_runtime` 181 checks). |
| M6 Merchant buying and selling | Built 2 Dec (card J, finished by the lead). The Hermit buys back his seven wares at fixed prices below his own: ore 10, shard 60, core 175, gems 150, talisman 100. Sales go one item per click, and the server sets every price. Stock and position are checked again inside the single write. `test_merchant_sell` 114 and `test_progression_runtime` 184 pass; the runtime suite sells through the real packet path. Studio Play pending: a held ware shows a "Sell 1" row, a click sells one, and the rows fit at phone width. |
| M7 Auction house (ownership, duplicate requests, concurrent purchases, interrupted transactions) | Design written 2 Dec (`auction-house-design.md`, agy): escrow and buyer holds inside the leased profile, one listing key per sale settled by `UpdateAsync`, request ids recorded with each change, and recovery on rejoin. 18 cited repo lines checked, all match. It waits on creator answers, including a schema bump from 4 to 5 that the Schema version 4 rule does not allow without approval. |

## Evidence paths
- Research: `outputs/research/asuras-path-development/*.md`
- Generated audio: `outputs/research/asuras-path-development/audio/`
- Captures: `outputs/research/asuras-path-development/captures/`
- Verification: `ASURA_BUILD_OUTPUT=work/verify.rbxlx bash tools/verify_all.sh`

## Next actions
1. Launch wave 1 (all cards above).
2. Lead: open the three reference screenshots, load `rbx-perf-profiling`, agree a Play window with the landmark session, record L1.
3. When reports land: resolve overlaps, pick the slice quest, then start the worst-bottleneck fix.

## Wave log
- Wave 1: launched 1 Dec 2026.
- Wave 2: launched 2 Dec, 02:28.
  - Card E (review of the wave-1 Codex diffs) approved with two fixes, both applied by the lead. The world map now charts at 9 ms per frame while open, so the first open takes about 1.4 s instead of 4 s. `textHeight` in InterfaceController is fixed for strict types. Suites passed: world map 464, HUD layout 274, rest dialogue 71, death note 6.
  - agy wrote the M7 auction design. The lead spot-checked its citations.
  - The lead added Lin's `ShenLate` node (Q14), so voice coverage is now 24 of 24 nodes.
  - The bell frame was checked against the road data: the beam is parallel to the road (0.0°), 9 studs from the centre line.
  - Card A finished. Boss waves queued on the client now clear on reset, defeat and the player's own leave. FoliageWind does less work per frame and sways identically: a 900-frame comparison against HEAD matched at quality levels 0, 3 and 10. The Sakura HUD writes changed properties only, so idle lobby GUI writes fell from 187 to 19 per frame (test harness, not Studio). The lead read the diffs and accepted them.
  - Card F launched (Opus): a server cue so that a boss staggered mid-attack cancels its own queued waves. This follows up card A.
  - Card B finished.
    - UiWindow, ArsenalPanel and the inspection camera now skip layout during the open and close scale tween when nothing they depend on has changed.
    - The camera fit uses the parts' box corners directly. It no longer builds proxy Models or ViewportModel objects, and it matched the old fit in 1800 of 1800 random cases.
    - Suites: test_arsenal_codex 182, HUD layout 274 and device layout 90, all passing. The lead read the diffs and accepted them.
    - Not done: the plain-frame shell, plinth caching, reuse of the ArmorView stage, and drag-only input listeners. Each would change what the player sees or needs Studio to judge.
  - Card G launched (Opus): perf-ui leads 9, 10, 11 and 13 (TargetPlate, DuoBars, BossHud, HudVisibility, WaypointMarker, ObjectiveController). It also covers card B's two follow-ups: ArsenalEquipment layout and WorldMapController `Fit` during the scale tween.
  - Card F finished. When a boss attack is cut short while a later ring is still queued on clients, the server now sends one `BossHazardCancel`, and BossEffects drops only that boss's rings. The new `test_boss_hazard_cancel.luau` (53 checks) failed against all four deliberately broken versions. The boss suites pass: presentation 247, encounters 325, Iron Bull 49, twins 46, contact 68 and omni 84. In live play only the archived Titan's World Tremor can send the cue. The lead read the diff and accepted it.
  - Card H launched (Opus): perf-effects-lifetime C4. An in-flight boss attack keeps the participant list from its windup, so a player who respawns mid-hazard can be hit. H makes hits use the current participants.
  - agy launched: read-only trace of the unconfirmed lifetime leads U1 to U3, written to `perf-effects-unconfirmed.md`.
  - Studio window: the landmark session committed and pushed win-132 (41fc556). It holds Studio until about 04:05 for its Play checks and one save to Development. It serves a clean export of 41fc556 through rojo on port 34872, so none of this pass's uncommitted work reaches the saved place. The R&D Play and save comes after it messages "Studio free".
  - Card C finished.
    - WeaponTrails now finishes each swing's trail carrier exactly once, however the swing ends: completed, cancelled, replaced, out of range, streamed out or respawned. New checks T-03 to T-08 cover every one of these. Breaking the cleanup makes T-06 and T-07 fail.
    - The Jian heavy is built as M3 describes. The server adds an optional `m` field to Jian_Heavy contact and whiff events only. Every existing field is unchanged, and no outcome reads the new field.
    - Suites: `test_jian_heavy_presentation` 104 passed, and nine single-fault mutations were each caught. Also passing: slice audio 135, stage 3 motion 284, combat contact 68, boss presentation 247, live world mechanics 1050, and others. The lead's own run after the landmark session's warning also passed 104.
    - The lead read the server, world-state, FighterAnimations and GameFeel diffs and accepted them.
    - Risks, static and unmeasured in Studio: server clock drift could skip a stop or nudge, the nudge's size against the 0.05-stud limit is unknown, and two contacts within 80 ms share one sound.
  - agy confirmed U1 to U3 statically (`perf-effects-unconfirmed.md`), and the lead's spot-check matched. Card I launched (Opus) to add guards in EnemyDissolve, BlazingSunShow, SunForms, VoidStage and BossCinematics.
  - agy's root fix (clear `entity.Root` on `ChildRemoved` in WorldStateController) is held back, because 36 client files read `entity.Root`. agy launched a read-only audit of those readers (`root-readers-audit.md`) first.
  - C6 (SpatialAudio timeouts) needed no work: the wave-1 edits already cancel the pending timeout on every release.
  - Card H finished. `AIService.SetBossTargets` now rewrites each boss's participant table in place instead of replacing it. An attack or hazard in flight therefore skips a player who has left the fight.
    - The new `test_boss_allowed.luau` (24 checks) fails 9 checks on the old code.
    - These pass: encounters 325, hazard cancel 53, Iron Bull 49, twins 46, contact 68, omni 84, presentation 247, mixup 115, boss runtime.
    - The lead checked every `Allowed` reader. All of them only read it, and nothing shares the table.
    - **Creator-visible change:** a participant downed during the 1.25 s windup of Wu's Soul Spears or Shen's Prayer Beads is no longer dealt spears. The survivors face all five spears, as a solo player does.
  - Card J launched (Opus) for M6, the Hermit sell-back. The sell prices are 12.5% of the buy price for ore and 25% for everything else.
    - It adds the new `Forge.Sell`, one Sell branch, and Sell 1 rows in the Trade panel.
    - Its new suite is `test_merchant_sell.luau`.
    - It needs no schema change.
- Wave 3 began on 2 Dec at 08:12, after the account's 5-hour usage limit (reset 07:20).
  - The limit stopped cards D, G, I and J and the agy wrapper at about 04:00. All were resumed from where they stopped.
  - Card D's backlog (`IMPLEMENTATION-BACKLOG.md`) covers PLAN, audio, economy and the genre reports. Card D is appending the perf, story, terrain and VFX sections.
  - **Card G finished:** perf-ui leads 9, 10, 11 and 13, plus card B's two follow-ups.
    - Before/after probes matched every property on every frame (2,148 frames), and all 8 negative controls were caught.
    - Writes per frame dropped: TargetPlate 6.02 to 0.14, DuoBars 20 to about 0.2, HudVisibility 4.05 to 0.19.
    - 11 suites pass. The lead accepted it.
    - Skipped:
      - the PortalTrigger tag, which needs SanctuaryAscent and a streaming check;
      - re-parsing objective facts only on change, because missing one input would show a stale objective.
  - **Codex is unavailable.** The CLI's default model `gpt-6.2-sol` is now rejected on this ChatGPT login ("not supported when using Codex with a ChatGPT account"), although earlier runs in this repo used it. Cards K1 to K6 exited before doing any work. Their work was reassigned:
    - The lead built AU-13 (K3). In a full voice pool, speech now outranks effects. An effect never cuts a line, a new line cuts the oldest line, and looped beds are never cut. `test_slice_audio_hooks` has 7 new checks (142 passed); run against the old rule, 2 of them fail.
    - Card L (Opus) writes the transaction-semantics (EC-20) and perilous-guard (GEN-4) suites.
    - Card M (Opus) adds the hurt cue for damage with no combat event (AH-2b).
    - agy simulates hours per level (GEN-12).
    - The auction model test (EC-14) waits for the creator's auction decisions.
  - The lead added the slice voices and SFX to `assets/CREDITS.md` (AU-15). The entry names the library voices (Eldrin for Gao, Simone for Lin, Arkadius for the Hermit, George for the monk) and the two models, and is written as prose, so the ending-credits check still passes (27 rows).
  - Plan for the save: once every card is reviewed, run verify_all, then commit only this pass's paths. Then serve a `git archive` export of that commit through rojo, as the landmark session does, so its uncommitted work cannot reach the place. Play single-client, then multiplayer, then Save to Development, then push.
  - **Root fix landed (lead).** agy's audit of the 36 reader files (`root-readers-audit.md`) found no reader that would break on a nil root. WorldStateController now clears `Root` or `Humanoid` when that exact instance leaves the model, and ChildAdded picks a returning one up again. A late removal of a replaced part cannot clear its successor.
    - `test_session_cleanup` has 6 new checks (13 passed). A copy without the handler fails 2 of them.
    - Every suite that loads the module passes: stage 3 motion 284, live world 1050, Jian heavy 104, combat contact 68, omni 84, stage 2 closure 57, stage 2 timing 111, hazard cancel 53, movement 59.
  - **Card J finished (M6).** The Hermit's sell-back is in, and the lead accepted the diff.
    - J found that selling could not reach the server: `DialogueRules.valid` had no `Sell` packet shape, so every sale was dropped. The lead added the shape, and added `Sell` to `PURCHASES`, so a sale against a stale panel gets "The offer changed" instead of silence.
    - `test_progression_runtime` sells through the real packet path: a sale pays the Sell price, a ware no longer held is refused, and a stale panel gets a fresh quote (184 checks).
    - EC-1 (double click) already holds. DialogueService drops packets while a trade is in flight and bumps the panel revision before charging, so a second click is refused.
  - **agy: hours to level (GEN-12).** `tools/sim_level_hours.luau` runs the real ProgressionRules, and the doc is `level-hours.md`.
    - Farming only, level 10 takes 4.3 h (Swordsmen) to 7.7 h (Monks). The forge ladder adds about half on top.
    - No profile reaches level 30, or the first attribute soft cap, in 50 hours.
    - The lead rewrote two findings. Finding 2's soft-cap sentence was garbled. Finding 3 was right (`+10` lands at level 17, since 7,905 < 7,920 Essence) but did not show why.
  - **Dispatched:**
    - Card N (Opus): onboarding funnel and boss win/loss analytics (GEN-1, 10, 28a, 28b) in TutorialService, through a new safe wrapper, plus one hook in WorldService.
    - Card O (Opus): six perf leads outside the landmark files: LandscapeBudget culling and churn, the ArenaLighting cull, PerfBudget's single scan, and townsfolk shadows (PD-1, PM-A4b, PM-B1a, PM-A7, PM-A6, PM-B5).
    - agy: read-only audit of 15 GEN design checks (`gen-checks-audit.md`).
    - Card P (Opus): photosensitivity (VFX-4.1, 4.2, 4.4). It removes the full-viewport white impact frame, its 30 Hz line regeneration, unbudgeted global grade snaps and the bright SkillFx flash. Each effect keeps its composition.
  - **Card M finished (AH-2b).** Falls, hazards and burns now play the hurt cue quietly (0.45). A combat hit's event and its health drop arrive in either order, so a drop waits 0.1 s for its event. No two hurt cues sound within 0.35 s, so a burn gives at most three a second. KO, heals, respawns and a new maximum stay silent.
    - `test_slice_audio_hooks` has 10 new checks (152 passed). Five single-rule mutants each failed their own check.
    - The lead read the block and accepted it.
  - **Card L finished (EC-20, GEN-4).** Two plain suites, both now in verify_all:
    - `test_transaction_semantics`: a lost reply debits once, a refusal never retries, and the busy lock and byte budget hold (47 checks).
    - `test_perilous_guard`: perilous strikes never read as Blocked under a held or tap-spammed guard (90 checks).
    - 13 deliberate breaks each failed a suite.
  - **The lead fixed two of L's findings:**
    - **Refusals are no longer retried.** A failed schema check, or a record over the byte budget, threw inside the UpdateAsync transform. The store retried it four times with 1, 2 and 4 s waits while the profile was locked, and the player saw a `ProfileStore.luau:131:` prefix. Both now refuse at once with the plain reason. `test_transaction_semantics` has 3 new checks (50); HEAD's store fails exactly those 3.
    - **Boss warnings now tell the truth about the guard.** Every boss telegraph used to read "Perilous", but a held guard blocks Barrage and ShieldCharge (`CombatRules.luau:1253`). The new `BossEncounterRules.warning` makes those two read "Heavy", which the client already draws smaller.
      - `test_boss_encounters` checks every attack kind against the real held-guard outcome (315). An always-Perilous copy fails the ShieldCharge and Barrage checks.
      - The boss suites pass: presentation 247, hazard cancel 53, twins 46, allowed 24, omni 84, Shen 34.
      - **Creator-visible:** the shield charge and the barrage now show the smaller Heavy warning.
  - **For the creator (card L):** tapping guard 10 to 15 times a second still deflects about half to three quarters of perilous strikes. The spam window only decays to 0.030 s, and a successful deflect resets the count (`CombatSettings.luau:99`; `CombatRules.luau:1002`, `:1244`). The suite stops this getting more lenient; whether the floor should be lower is a design call.
  - **SI-7b (lead).** The typewriter tick stays silent while a voice line plays. `test_dialogue_voice` has 2 new checks (29); the old line fails one of them.
  - **ST-3.3 (lead).** The Hermit asks about the bells only after the iron is lifted. Before this, the choice was in his greeting from the first visit.
    - `QuestRules.hermitNode` picks `GreetingBells` (his greeting plus the bell choice) from the Show stage on. `DialogueActions.opening` uses it, and Return from the bells keeps the choice.
    - `Voice_Hermit_GreetingBells` reuses the Greeting voice id.
    - The new node copies each choice, because the catalog's recursive freeze refuses a table it has already frozen.
    - Checks: `test_quest_rules` 61 and `test_progression_runtime` 190. A `hermitNode` that ignores the lift fails the runtime suite.
    - Also passing: dialogue voice 29, slice audio 152, rest dialogue 71, merchant sell 114, live world 1050, progression and lore 186.
    - `DialogueController` was trimmed back to 149 lines; `test_rest_dialogue` caps it below 150.
  - **Card D finished.** `IMPLEMENTATION-BACKLOG.md` has 265 rows: 152 pending, 82 done, 31 claimed. The pending rows sit in 13 clusters that share no files. Its next clusters are photosensitivity (card P), enemy plates and the posture-bar flash, combat core, audio licences, and AI perception.
  - **Card I finished (U1, U2b, U3).** EnemyDissolve, BlazingSunShow, SunForms, VoidStage and BossCinematics now skip a root, head or hand that has streamed out while its model stays in Workspace. `test_detached_effects` drives the real modules at a virtual 60 Hz and compares each frame's writes (102 checks). The lead re-ran it and accepted the diff.
  - **Posture bar (lead).** A broken stance flashed its bar between ivory and crimson three times a second. `EnemyBars` now holds one ivory colour, full, for the whole break. `test_enemy_bars` (4 checks) fails on HEAD's bar.
  - **SG-1b (lead).** The monk who keeps the bell (spawn `Fo01_A`, `QuestRules.Guard`) now speaks.
    - AIService tags each spawned mob with an `AsuraSpawn` attribute.
    - GameFeelController plays `Bark_Monk_Sighted` (Q5) from his body, once a life, when he turns to Alert, Engage or Combat within 70 studs. It plays `Bark_Monk_Falls` (Q6) where he falls. Other foes stay silent.
    - `test_slice_audio_hooks` has 7 new checks (159).
  - **SG-3.4 (lead).** Each sovereign's forge cards carry one line on what the soul paid for its power (`ArsenalCatalog.Prices`, from story-grimdark.md sections 3.2 and 3.4). Text only. `test_boss_rewards` checks a line of at most 48 characters for every sovereign and every token in the forge order (144). **Creator review:** the seven lines are new player-facing text.
  - **AU-4 (lead).** Music and ambience drop 5 dB while any voice line or bark plays; audio.md section 6 asks for 4 to 6. SpatialAudio adds `Music` and `Ambience` SoundGroups, fading them down in 0.25 s and back in 0.8 s. The Soundscape files its theme, wind and region beds, the water and its positional loops there. BossMusic files the boss score.
    - `test_dialogue_voice` has 5 new checks (34). A line ducks both groups, a cut to the next line holds the duck, closing lifts it, an effect leaves the music alone, and the duck lifts when the last line expires. A copy with no duck fails two of them.
    - `test_slice_audio_hooks` checks that the forge bed sits in Ambience (160).
    - Not taken:
      - audio.md's starting levels (Music 0.8, Ambience 0.7, Ui 0.8) are marked as inference and would change the mix the creator has heard. They wait for a listening pass in Studio.
      - UI cues play through `PlayLocalSound` and get no group yet.
      - `Effects` stays the Sfx group, since suites check that name.
  - **Pre-commit review of the server diff (agy, `precommit-review-server.md`).** 16 files, no high findings. The lead read both medium findings in the source and fixed them in DialogueService:
    - An errand step whose refresh threw left the dialogue lock set. The player could not talk, read or ring the bell until they rejoined. The step now runs under `pcall`, the error is logged, and the player gets a plain retry line.
    - A step saved after the Emissary walked off went on to send the next line, reopening a panel the server had closed. The handler now checks the session again after the step.
    - `test_progression_runtime` stages both (193). A copy without the `pcall` and a copy without the re-check each fail it.
    - Not taken: the low finding, Qi past 2^53 at `ForgeService.luau:108`. The store already refuses such a record, and no play reaches it.
  - **GEN audit (agy, partial).** `gen-checks-audit.md` covers 13 of the 15 GEN rows. GEN-27 and GEN-30 were not reached and stay in the backlog.
  - **Codex unavailable.** codex-worker failed because the `gpt-6.2-sol` model its config pins is not available on the ChatGPT account. Its job went to an Opus agent instead: hardening `tools/legacy_world.py` against files that vanish mid-copy, the cause of the false `test_campaign_regions` failure. **Creator decision:** change the Codex config, or keep routing its work to Opus.
  - **Studio is free.** The landmark session saved Development v185 from the clean 41fc556 sync and handed Studio back.
  - **Wrap-up (creator, 2 Dec).** The session was near its usage limit. The creator asked for the Opus work to be wrapped up and flagged the number of failed background tasks.
    - Card Q (SC-12, camera) was stopped two minutes after launch with no file changed. Its brief stays at `.claude/tmp/opus-card-q-camera.md`.
    - Cards N, O and P and the legacy_world agent were told to finish and hand off.
    - Most failed tasks in this pass were agents cut off together by the 5-hour usage limit: 9 at the 02:20 window and 5 at the 07:20 window. Every Codex run failed on its pinned model.
  - **Card N finished (GEN-1, 10, 28a, 28b).** Training steps, a skip, three opening milestones and boss wins and losses report through one wrapper, `src/server/Services/Telemetry.luau`.
    - Each report runs on its own thread inside `pcall`. TutorialService and WorldService load the wrapper guarded, so a missing or failing module only turns analytics off.
    - Events: 10 funnel steps (`LockOn` to `Glide`, numbered by their place in `TutorialRules.Steps`), and the custom events `TrainingSkipped`, `OpeningMilestone`, `BossWon` and `BossLost` (`Fell` or `Left`).
    - The lead mapped `Telemetry` in `default.project.json`.
    - `test_telemetry` passes 49/0 on the lead's re-run. A copy without the once-per-step guard fails 4 checks.
  - **Card P finished (VFX-4.1, 4.2, 4.4).** The impact frame has no opaque backdrop and redraws nothing. `SkillFx.flash` makes no light. Grades and frames now share one budget in `EffectsPreference`: at most 0.05 change in relative luminance, with eased ramps of at least 0.35 s.
    - `test_photosensitivity` fails 124 checks on HEAD and passes 188/0 after the change, on the lead's re-run. Combat presentation passes 225.
    - **Creator-visible:** the Blazing Sun and Supernova screen grades now reach only about 2 to 6% of their authored strength. The cap is one constant; raise it only after Studio captures show headroom.
    - Still flashing outside its files, and back in the backlog: the FireCanvas, MangaFx, InkFrames and NovaInk layers; FireStorm's grade; the VoidStage bloom and tint cuts; BlazingSunShow's chest light; ShenLakeController's crack flash; VesperholdAtmosphere's double lightning; and the CombatVfx burst light (VFX-4.3).
  - **legacy_world fix (Opus, for Codex).** `build()` skips a file only when another process really deleted it mid-copy, and no longer copies `lune_compat`'s generated files. In a race harness the old code failed about a third of its builds and the new code none of 300.
    - Its one regions run exited 1 with all 421 checks passing. The lead's early verify_all was rebuilding the shared `work/legacy` folder at the same time.
    - Two legacy suites must never run at once.
  - **Rojo check (creator request).** Rojo 7.7.1 matches `toolchain.env`, and `start_sync.sh` serves port 34872. In the plugin, two-way sync is off, the first patch needs confirmation, and auto-connect to playtest servers is off.
    - Auto-reconnect is on, and the plugin remembers this place as AsurasPath. So during a Studio check, serve only the committed snapshot on 34872, never the live tree.
    - No rojo serve was running.
  - **Card O finished (PD-1, PM-A4b, PM-A6, PM-A7, PM-B1a, SC-10, SC-19).** Only `LandscapeBudget` and `PerfBudget` changed.
    - LandscapeBudget culls `LodDetail` canopy sub-meshes at 300 to 340 studs. Dress, Pinnacles and Frost join the detail culling, and Sanctuary detail culls past 900 studs. It also culls the arena lights.
    - It listens on its own roots instead of all of Workspace, releases parts that stream out, and staggers its refresh. About 1,884 small foliage parts no longer have shadows forced on.
    - PerfBudget walks the map one region at a time, then the Sanctuary and the arena lights, instead of two whole-map scans every 15 s.
    - `test_landscape_far` passes 82/0. `test_perf_budget` passes 14/0 but was not extended. The new PerfBudget checks exist only in a scratch probe and still need adding to it.
    - **Watch in the Studio check:** parts inside the 40 to 80 stud fade bands may look see-through. A server write of Transparency = 1 made while a mesh is culled is undone when the mesh comes back into range.
    - PM-B5 (townsfolk shadows) was not started and is pending again.
  - **Client pre-commit review (agy, partial).** agy timed out after 19 of the 41 client files (`precommit-review-client.md`). It found nothing high or medium.
    - One low finding was not taken. `GameFeelController` indexes `Shared.Simulation` and `Shared.Shared` without `WaitForChild`. FighterAnimations, SkinWeaponFx, EnvironmentController and others already load the same way, and ReplicatedStorage is never streamed.
    - Not reviewed: BossHud, CombatVfx, SpellVfx, WeaponTrails, BossEffects, BillboardFx, SkillKit, SunForms, BlazingSunShow, VoidStage, EnemyDissolve, BossCinematics, the Sakura HUD files, MinimapRoute, WaypointMarker, WorldMapController, ObjectiveController, HudVisibility, SpellHud, EnvironmentController, FoliageWind, FighterAnimations and BossMusic.
  - **Backlog statuses.** Rows finished by cards I, L, M, N, O and P read DONE.
    - The 13 GEN rows agy audited came back PARTIAL or GAP. They are PENDING again, with their verdicts in `gen-checks-audit.md`.
    - GEN-27, GEN-30 and PM-B5 are PENDING again too.
  - **verify_all passes** on the integrated tree (2 Dec, finished 09:24, 168 s). The landmark session's later edits to LandmarkWorld, OverworldService and VesperholdKit are its own and stay out of this commit.

## Creator calls, 2 December (afternoon)

The creator answered the open calls on 2 Dec. Each entry names the agent and its file, and is filled in as the work lands.

- **1. Codex config:** the creator will fix it later. No codex-worker until then.
- **5. Deflect-spam floor (lead).** Mashing Guard beat perilous attacks about half to three quarters of the time. Each rapid press shrank the deflect window only down to a 0.030 s floor, and the half-tick tolerance widened it further.
  - Decision: a perilous strike needs a deliberate press, meaning the first press or one quick correction. This covers boss thrusts and cuts, and Unblockable weapon moves. The third rapid press keeps its window for ordinary strikes but never deflects a perilous one.
  - Code: `CombatSettings.Posture.PerilousDeflectChainMax = 1`, and `CombatRules.isPerilousDeflectTimed`, used by `applyBossAttack`, `resolveHit` and CharacterService's `contactSettled`.
  - Why: honest timing never trips it, because boss perilous combos space their contacts at least 0.38 s apart, wider than the 0.30 s spam window. Ordinary strikes keep today's feel, so fast combos can still be mashed. AI fighters press once per move.
  - `test_perilous_guard`: 8 new checks fail on HEAD and pass now (107/0). These also pass: stage 2 timing 111, closure 57, combat contact 68, omni combat 84, boss encounters 337, ordinary foe fairness 26, and the other combat suites.
- **6. Auction house and the schema bump (Sonnet research, lead decision).** See `auction-and-schema-research.md`.
  - Decision: do not build the auction house yet. Multiplayer is not verified. The Hermit also sells every material at fixed prices with unlimited supply, so an auction capped at his prices would only be a discount board.
  - No schema bump. When it is built, `market` goes in as an optional field under version 4, shipped with `Features.AuctionHouse` off until every server runs the new code. A bump would rewrite every save and cannot be undone by reverting code.
  - Fix first: `ProfileStore` re-runs `Migrate` on every save and copies only the fields it knows (`ProfileStore.luau:657`), so an older server would drop `market`. `Migrate` should keep unknown fields before any new field ships.
  - Order of work: merchant sell-back (done); telemetry on concurrent players and held materials; then the offline auction-model test (EC-14).
  - If it is built: materials only, a board in the Sanctuary beside Gao, gated on the Hollow-Bell Warden, and refused where PolicyService says paid-item trading is not allowed. Check the current PolicyService docs first.
- **2. Blazing Sun grade (agy assessment `blazing-sun-grade-assessment.md`, lead decision; agy built it and the lead verified it).** Two budgets replace one.
  - Flashes, pulses and overlays keep card P's limit: at most 0.05 change in relative luminance, eased over at least 0.35 s.
  - Slow mood grades and dissolves get a mood tier in `EffectsPreference`:
    - up to 0.55 worst-pixel change (`MoodLuminanceCap`);
    - ramps of at least 0.40 s (`MoodMinRamp`);
    - no reversal within 1.0 s (`MoodMinHold`);
    - a linearised red ratio of at most 0.75 (`MoodRedCeiling`);
    - overlay re-cuts at least 0.35 s apart (`MinRecut`);
    - the model itself is `moodDelta`.
  - Overlapping mood grades share one cap. A grade step is measured from the grade's current values (review finding 13).
  - Looks kept, modelled: Duotone about 69% and TealVoid 100%. Before, they kept 2 to 6%. The Supernova whiteout peaks at 73% opacity.
  - All 15 defects in the assessment's section 4.4 are fixed, plus the Blazing Sun chest light and the SkillFx budget. Hard snaps, 30 Hz re-cuts and saturated reds become eased fades of 0.35 to 0.40 s in ambers. NovaInk's black-and-white strobe and 96 stripes become one faint ink overlay with at most 4 soft ribbons.
  - `test_photosensitivity` passes 211/0, and 25 of its checks fail on HEAD: P-06, P-07, A-12 to A-16, B-14b, C-06, and F-01 to F-16. agy hit its quota while proving the HEAD failures, so the lead finished that run.
  - Also passing: detached effects 102 (one step moved past the 0.40 s wall fade-in), Jian heavy 106, combat presentation 225, hazard cancel 53, Shen presentation 36, session cleanup 13, stage 3 motion 284, device layout 90, weather 541, landscape far 82, merchant sell 115, audiovisual, and progression runtime.
  - **Lead fix, performance.** agy's mood search ran the 3,375-probe model about 270 times per cast. That was 338 ms of main-thread time on every Blazing Sun cast on this desktop, and several times that on a phone.
    - `moodDelta` now runs its probes unrolled: 1.6 times faster, with identical results on 121 random grades.
    - The search checks the tween path once, on its answer.
    - A memo makes repeat casts free.
    - A first cast now spends 104 ms across six settles; the worst is Ember, at about 50 ms.
    - **Studio check:** MicroProfiler on a first Blazing Sun cast, on desktop and in phone emulation.
  - **Creator-visible:** while Duotone holds the mood room, FireStorm's own screen grade keeps about 3% of its look. The storm reads through its 3D fire, not a screen blowout.
- **3. Seven forge price lines (Opus, `story-decisions.md` section 3).** Each line names the soul first, so it never reads as the player's cost. It shows on that soul's two forge cards once its remembrance is held. The cards name the soul (`ArsenalCatalog.SoulNames`) instead of spelling out its id. Words only, no new cost.
  - Shen paid with six vows that were not his. The Chimera paid with the last of Shen. Baize paid with his voice. The Titan paid with his waking. Wu paid with her sight of the stars. Zhao and the Bull paid with what kept them two. The Wyrm paid with his human shape.
  - Applied with 9 and 10 (agy edited the files before its quota ran out; the lead reviewed the diff). `test_boss_rewards` (160) checks each line is at most 48 characters and names the soul first, that each soul has a forge name, and that a Locked card shows no line.
- **4. Music and ambience levels (agy audit `music-ambience-levels.md`, lead fixes).**
  - Buses: Music 0.8 and Ambience 0.7, under Dialogue and Effects at 1. The voice duck (-5 dB) and a new boss duck (Ambience -4 dB while a boss score plays) multiply those levels.
  - A boss score fades out over 0.7 s instead of cutting off.
  - Moved onto Ambience: the Shen lake storm, the ridge cues, the Frostmere ice crack and the Monastery bell. The storm now plays at 0.65 and 0.5; at 2.4 and 1.6 it clipped. The Discovery stinger moves to Music.
  - The Vesper choir takes the theme's slot instead of playing over it. Basin birds go quiet while the lake storm is up. Amberfall's roar reaches 180 studs. The low-health heartbeat drops to 0.22. Beds and loops are trimmed to the audit's levels.
  - Passing: dialogue voice 38, slice audio 160, weather composition 541, Shen presentation 36, HUD layout 276.
  - Not taken: Master and Ui buses, and a fade-out for the forge interior loop. WaterfallRoar (0.38 on Ambience) and `LandmarkLayout`'s `Roar = 300` (to 180) are in landmark-owned files, so they went to the landmark session.
- **7. EC-2, EC-3, EC-13 (agy, `economy-calls-ec2-ec3-ec13.md`; lead decision and code).**
  - EC-2: the price stands. The Trade panel now says what Gao charges to set a gem, so a bought gem's full price is plain (`test_merchant_sell` 115).
  - EC-3: the bloodstain keeps the whole purse. The HUD shows one essence total, because a death spills saved and unsaved alike and no part of it may read as banked (`test_death_note` 7, `test_hud_layout`).
  - EC-13: weapons never break or wear, and are never listed between players. Any later auction stays materials-only. No code. EC-5 to EC-10 and EC-18 close as dropped.
- **8. Monk voice (agy story read `monk-voice-story-agy.md`, Sonnet voice research `monk-voice-recommendation.md`).** Keep the voice and retake only the delivery with ElevenLabs tags, the sighted bark (Q5) first. If the tagged Q5 still fails, audition at most two named voices (about 110 to 165 credits).
  - The creator approved the Q5 retake. One take was generated for 55 credits (counter 10,801 to 10,856); see `audio.md` Wave 3. It is 3.7 s against today's 2.8 s, and nothing is uploaded or wired yet.
  - **Creator listens:** `audio/auditions/monk_george_q5_tagged_norm.mp3` against `audio/normalised/voice_v2/monk_sighted.mp3`. If it passes, Q6 (about 29 credits) and the upload follow.
- **9 and 10. Premise and display names (Opus, `story-decisions.md`, from the Malazan and ASOIAF research).**
  - Premise: "The Seventh Seat". Seven disciples sat at Shen's table. He ate the six who held the pillar vows and left the seventh, whose vow never held. The seventh came back as the Emissary, which stays unsaid until Shen says it. Every tablet and voiced line already agrees, so the premise needs no code.
  - Names: Shen, "The Fallen Abbot"; Baize, "The Frostbound"; Wu, "The Starless Oracle"; Lady Lin · Keeper of the Censers; Oath-Bound Monk; Unrelieved Guard. "Asura" leaves the story text and stays in the title. Applied with the Emissary wording and the codex's "Nine inscriptions". No id, saved field, template or voiced line changed. Passing: arsenal codex 182, boss rewards 160, Iron Bull 49, quest rules 61, boss presentation 247, opening tutorial 124, live world 1052, rest dialogue 71, and both objectives runners.
  - **Studio check:** Shen's bar reads "Shen" over "The Fallen Abbot". Nameplates read "Oath-Bound Monk" and "Unrelieved Guard", and the monk's barks still play. Check Lin's title width at desktop and phone width. Locked forge cards show no price line.
  - Held for the creator: the Iron Bull to the Iron Ox ("The Iron Bull" is a well-known Dragon Age character, and the creator supplied the sculpt under that name), and "Jade Cataclysm" to "the Splintering", which means re-voicing Gao's greeting (about 104 to 125 credits).
- **Shen VFX (agy, `shen-vfx-style.md`).** A style guide and a first build list for Shen. The only "Rnek" found is an Unreal Engine VFX designer on YouTube (`@rnek4919`). There is no Roblox artist by that name, and agy could not play the videos, so the guide rests on the channel's descriptions and other showcases. **Creator check:** is that the Rnek meant? The build is a later pass, with meshes made by Opus with the Blender skills.
- **Morning work, finished this afternoon:**
  - Card Q (SC-12, camera, Opus): CameraController and CameraClearance. A new `test_camera_frame` (23) drives both at 60 Hz through foes in the lens, limbs and whole foes streaming out mid-fade, a body on the boom, and roofs. Shake 7, device layout 90, omni combat 84, twins 46 and movement 59 pass.
    - **Kept as on HEAD, for the creator:** a roof's box is cached when first seen, so a roof seen before its parts stream in keeps a partial box. A roof that loses its tag while faded stays faded. A limb that streams out mid-fade stays at 0.6 transparency until the next fade.
  - Client review, part 2 (agy, `postcommit-review-client-2b.md`): one high, one medium and eight low findings.
    - High: PlateLayout could loop forever when a lift rounded back onto the same height. Every lift must now raise the plate. The reproducer in `test_hud_layout` hangs HEAD.
    - Medium: a composed-clock jump, such as a night fight lighting its arena, carried the sun across the sky in one frame. The sun now walks the short way round over 1.2 s (2.4 s on the way in), still in whole sun steps (`test_weather_composition`).
    - The eight lows (strict mode, `WaitForChild`, module fakes) go to the backlog.
  - GEN-30 (agy, `gen-checks-audit-2.md`): the Hollow-Bell Warden's Hollow Toll never reached players on its terrace near Y 140, because the wave's reach height was fixed for arena floors. AIService now measures from the source's own ground (`test_live_world_mechanics`).
  - GEN-27: the shop's Essence bundles, Style Spins starter offer and VIP Pass (double Style XP) sell progression, which the genre research rules out. Purchases are off in `Config`. **Creator decision:** remove them, or keep them off.
  - PM-B5: covered townsfolk limbs and small garment pieces cast no shadow, so each resident casts one silhouette (`TownsfolkService`; new `test_townsfolk_shadows`, in verify_all).
  - PerfBudget: card O's probe checks are now in `test_perf_budget`.
  - Flash sources from card P's list: the CombatVfx hit burst makes no light (VFX-4.3), the Shen lake crack no longer grades the whole screen, and a spell's hand light eases in and out. The rest are fixed under call 2. VesperholdAtmosphere's double lightning is landmark-owned and stays in the backlog.

## Roof fades, 2 December 2026, 16:55

- **Built** (4b5c33c): `RoofFades` tags the roof part of 17 walk-in kits with `AsuraCameraFade`, both the parts already built and those the region-lazy dressing adds later.
  - The kits: Amberfall's two houses, tea house, shrine, mausoleum, village gate, well, bell cluster, bell post, lift station and overlook pavilion; Bellwood's hermit hut, well and pilgrimage shelter; the Saltreach and Frostmere fishing huts.
  - The camera probe leaves tagged roofs out in both collision modes, and CameraClearance fades a tagged part while it hides the player.
  - `test_roof_fades` 40/0 and `test_camera_frame` 29/0; verify_all passes.
- **Play, single client, then saved to Development v201** (not published, StylAnimator absent):
  - The watch tags roofs as the dressing builds them: six near the Sanctuary within about two minutes (the hermit hut, three wells and two shelters).
  - A live test with the real camera controller and a slab over the player's head: untagged, the boom is 7.81 studs and nothing fades; tagged, 10.65 studs and the slab fades to 0.80; untagged again, back to 7.81 and 0.00.
  - At the hermit hut the hut's timber frame stops the camera at the eave, before the roof. The frame is one mesh, posts to rafters (y 127.5 to 144.7).
  - Characters moved into the overworld went back to the Sanctuary within a minute (CharacterService logged a respawn), so the live fade was seen on the slab, not on a hut.
- **Measured** on the built kits: server spherecasts of the 0.6-stud probe along the 10.5-stud boom, 8 headings at pitch −12° and −30°, from spots where the roof is the first thing overhead.

  | Kit | Full booms before | Roof tagged | Roof and timber let through |
  |---|---|---|---|
  | Hermit hut | 35% | 36% | 92% |
  | Two of the wells | 53% | 61% | 97–98% |
  | Well in a walled terrace court | 28% | 32% | 48% (the court's walls) |
  | Pilgrimage shelters | no spot: the timber ceiling is first overhead | | 98% |

- **So the roof tag alone changes little for these kits.** Their timber frames block the camera first. Letting the probe through the frame as well, with the frame fading beside the roof, gives a full boom almost everywhere. It would also fade the posts, so it waits for the creator. Finer collision on the timber meshes is the other route, and those assets belong to the landmark session.
- **Not run:** the two-player check. Amberfall, Saltreach and Frostmere kits were not built near the player, so they were not measured.

## Expansion pass, 2 December 2026, 16:25

- **Creator's request** (verbatim in `expansion/BRIEFS.md`):
  - a very lively world with a lot to do: endless lore, small easter eggs, mini-quests and play with friends;
  - the feel of Phantom Blade Zero;
  - mini-bosses such as grave robbers and bandits. Baize and the other bosses come later.
  - Sonnet agents research Elden Ring, Sekiro, Baldur's Gate 3, Phantom Blade Zero, compulsion and multiplayer. Then Opus 5.5 writes the plan and a continuous loop.
- **The lore is already done.** The creator pointed at the earlier subagents' research, which sits in three files:
  - `story-decisions.md` 1.3: the canon premise.
  - `story.md`: the factions, the history layers, and the incentive map, in which the Chapter calls the Compact "grave robbers".
  - `story-grimdark.md`: the Malazan patterns.
  - The briefs build on these files and on the earlier game research: `genre-research.md`, `genre-videos-agy.md`, `../research-2026-11-25/genre-top-games.md` and `aesthetics-grand-soul.md`.
- **Briefs:**
  - `expansion/CONTEXT.md` records what exists today.
  - `expansion/BRIEFS.md` holds five slices: S1 Elden Ring, S2 Sekiro, S3 Phantom Blade Zero, S4 Baldur's Gate 3, S5 compulsion and multiplayer.
  - Each slice writes one file in `expansion/` and loads `ecc:deep-research`.
- **Held until 18:12.**
  - Reason: the 5-hour usage window read 93% at 16:25 and resets at 18:10, and the standing rule is not to launch agents near the limit.
  - Cron 52f169d1, in this session, launches S1 and S2 at 18:12. S3 to S5 follow, two at a time, then the agy queue below (A, B, then C).
  - It replaced cron 98ed1856.
- **Roof tagging stayed in the original session** (`local_b3cf0044` stood down). See "Roof fades, 2 December 2026, 16:55" above.
- **Done, 3 December:**
  - All five reports are in `expansion/`: Elden Ring, Sekiro, Phantom Blade Zero, Baldur's Gate 3, and engagement and multiplayer.
  - `expansion/DESIGN.md` merges them:
    - mini-bosses need no save change, since the Warden's row and the `world.minibosses` flags already exist;
    - quests get three doors, and attacks get a three-answer threat code;
    - a co-op plan;
    - ten creator decisions.
  - `expansion/BOARD.md` holds four milestones of cards. Milestones 1 and 3 are Ready. Co-op (2) waits for decision D2 and the Twin Sentinels (4) for D9.
  - `expansion/LOOP.md` is ready for stage 1: the first iteration runs by hand in its own session.
- **Decisions, 3 December:** the creator took the lead's recommendation on D1 to D9. The board gained:
  - P-01: Colosseum wagers closed, with pending stakes refunded (D4);
  - M1-09: vow beads, waiting for the bonus numbers (D1);
  - M4-01 to M4-05: full Twin Sentinels cards for the Forest court, open after Shen, rewards kept (D9).
- **Next:** the loop session finishes card M1-01, then takes P-01. Milestone 2 moves to Ready at its next iteration.

## Status, 2 December 2026, evening

- **Creator answers (2 Dec, evening) and what each became:**
  - **Iron Ox: yes** ("he should already be in the game but needs work. same as general zhao").
    - The boss bar, duo title, codex line and maul now say the Iron Ox (`BossRoster.luau:55,61`, `ArsenalCatalog.luau:95`, `WeaponExpansion.luau:65`).
    - Ids stay `IronBull`, `IronBullMaul` and the `Bull` clip prefix.
    - What both Twins need is agy job B below.
  - **"the Splintering": yes**, "as long as credits are never charged to my bank card".
    - Gao's greeting is re-voiced: 109 credits, counter 10,965 of 40,000, overage $0 (`audio.md` wave 4).
    - The upload, the id swap at `PresentationAssets.luau:81` and the `<i>Splintering</i>` text at `NarrativeCatalog.luau:13` land as one commit after Roblox approves the upload. The upload needs Studio.
  - **Rnek: yes, `@rnek4919`**, plus https://www.artstation.com/rnek. Agy job C.
  - **Shop:** "find a way to best integrate it, and research how roblox games integrate vip passes and roblox paid items in games".
    - The research and the plan are in `monetization-integration.md`.
    - The three progression offers and the VIP Style XP doubling are retired in code. The purchase gates stay closed.
    - A cosmetic VIP pass and cosmetic products wait on the creator: names, perks, prices, and creating them on Roblox.
  - **Camera: "fix them".** All three are fixed, test first (`test_camera_frame` 27/0):
    - a roof whose parts stream in after it was first seen re-measures its box;
    - a roof untagged while faded is drawn solid and forgotten;
    - a limb that streams out mid-fade is reset while it is away.
  - **FireStorm 3% look: "not sure ask a agy-worker what it thinks".** Agy job A.
- **Agy queue** (quota back about 18:15; at most two at once; A and B first, then C):
  - **A. FireStorm look (opinion, no code edits).** **Done, 3 Dec:** `firestorm-look-agy.md`. agy recommends 0%, dropping FireStorm's own screen grade. It also reports that `ReducedFlashes` makes the grade stronger, which is backwards.
    - The question: during the Blazing Sun, while Duotone holds the mood room, FireStorm's own screen grade keeps about 3% of its tint, and the storm reads through its 3D fire (creator-calls entry above).
    - Read the FireStorm grade and Duotone code (`grep -rn FireStorm src/client`), the no-flash rules (VFX-4.x) and `shen-vfx-style.md`.
    - Judge whether 3% reads well against other options: 0%, a warmer grade of 8–12% outside the duotone, or a vignette-only heat edge.
    - Write a recommendation with reasons, at most one page, in `firestorm-look-agy.md`.
  - **B. Twin Sentinels audit (no code edits).** **Done by Codex, 3 Dec** (the creator gave job B to codex-worker): `twins-audit-codex.md`. The Twins cannot be reached in the active world. Its ranked list is Milestone 4 on `expansion/BOARD.md`.
    - Measure General Zhao and the Iron Ox (ids `GeneralZhao`, `IronBull`, `TwinSentinels`) against the finish of Grandmaster Shen. Cover:
      - model and rig, clip coverage and quality;
      - moves and telegraphs, AI and the oath behaviour;
      - the Desecrated Monastery arena, whether they are reachable in the active overworld;
      - intro card, boss bar, music, audio, VFX;
      - rewards and codex.
    - Inputs: `BossRoster`, `BossAttackCatalog`, `BossAnimationRules`, `BossEncounterRules`, `LooksDuelists`, `tools/animation/general_zhao`, `tools/animation/opening_cast/bull_*`, `test_iron_bull`, `test_twins_monastery`, and the older handoffs.
    - Output: a ranked work list with file evidence and effort, in `twins-audit-agy.md`.
  - **C. Rnek study (writes `shen-vfx-style.md` only).** **Done, 3 Dec:** agy read the public channel and ArtStation text, but could not watch the videos, so shapes, colours and timings stay unverified. Section 2 of `shen-vfx-style.md` now lists Roblox techniques with phone budgets, and suggests five changes to sections 4 and 6.
    - Study https://www.artstation.com/rnek and YouTube `@rnek4919`: shape language, colour ramps, timing, flipbooks, mesh slashes, and any breakdown text.
    - Turn them into Roblox-feasible techniques for Shen: ParticleEmitter flipbooks, Beams and Trails, MeshPart slashes with scrolling textures, and nothing that flashes.
    - Inspiration only: none of his assets are downloaded or reused.
- **Studio after the landmark session's handover (2 Dec, about 15:20 to 15:40):**
  - Synced through Rojo's served folder (`work/win-133/rojo-src`, live on port 34872) and checked by hash in Studio: 983e78a (7 scripts), the landmark session's 3376b05 (2) and 2e0d2b3 (2). Every mapped script matches HEAD 2e0d2b3. The 26 retired, unmapped files stay out of Studio.
  - Gao's greeting is uploaded as `rbxassetid://78225790789507` and Approved. In Play it loads at 8.67 s. Committed as 2e0d2b3.
  - Single-client Play: no script errors. The console shows three "Asset type does not match" failures for `rbxassetid://203785492` (not in `src`) and one 37 Hz heartbeat dip while terrain builds. The foes carry the new names: "Oath-Bound Monk" ×27 and "Unrelieved Guard" ×27. The HUD shows one "500 ESSENCE" total, and Lin's plate fits at desktop width.
  - **Iron Ox on the boss bar: could not be checked.** The active world builds no Twin Sentinels arena (no `Gate_TwinSentinels`, no `DesecratedMonastery`), so the Twins never spawn. The partner's name reaches the bar through `Characters.SpawnEnemy({ Name = partner.Name })` (`AIService.luau:1114`) and `DuoBars.luau:114`. Agy job B starts from this.
  - **Roof fades: could not be checked live.** No roof carries `AsuraCameraFade`. Only `BambooFoundry` and `MonasterySecrets` add the tag, and both belong to the runtime retired at `Bootstrap.server.luau:399`. The three fixes stand on `test_camera_frame` (27/0). Tagging the new world's roofs needs the creator and the landmark session.
  - The landmark session's Play of 6a028fa found 168 SurfaceAppearance load failures on Amberfall's bridge, monastery and footbridge. An idle character on the Village road was killed by an Oath-Bound Monk and an Unrelieved Guard, 29 and 43 studs off the road.
  - Saved to Development 118614906972571 as version 200, with StylAnimator absent. Not published.
  - Not run: the two-player check, and the rest of the afternoon list below.
- **Waiting on the creator:**
  - the Codex config;
  - the monk's tagged Q5 ("Passes, do Q6" or "Fails");
  - the VIP pass and cosmetics decisions (`monetization-integration.md` section 6);
  - card H's spear change, the Heavy warning, AU-16 and AU-17 (carried).

## Status, 2 December 2026, afternoon (superseded by the evening status above)

- **Creator calls:** nine of the ten are applied above. Call 1, the Codex config, waits for the creator.
- **Agents:** every agent from the morning and the afternoon has finished. Both agy jobs ran out of quota (it resets about 18:15 on 2 Dec), and the lead reviewed and finished their work.
- **Committed:** this afternoon's code, tests and research are in one commit on `ux/onboarding-overhaul` (see `git log`). `verify_all` passed on the tree just before it.
- **Not done: Studio.** No Studio Play check of this pass yet, single-client or two-player, so nothing is saved to Roblox. The landmark session holds Studio and hands it over when its own Play check ends.
  - Check, single-client then two-player, with each result recorded separately:
    - the Warden's toll on its terrace;
    - a spell's hand light;
    - the Shen lake crack and storm audio;
    - one essence total on the HUD;
    - Gao's fee note on the Trade panel;
    - townsfolk shadows;
    - plates near the top of the screen;
    - a night fight's sun sweep;
    - camera fades and roofs;
    - the story names from calls 9 and 10;
    - the audio mix, by ear;
    - photosensitivity captures (VFX-4.5), the FireStorm look, and the MicroProfiler on a first Blazing Sun cast (AF-7).
  - Serve only the committed snapshot on port 34872. Remove `ServerStorage.StylAnimator`, then Save to Development 118614906972571. Never Publish.
- **Backlog leftovers:**
  - AF-1 to AF-8: review 2b's eight lows, the `Migrate` fix for unknown fields, the Master and Ui buses, the forge loop's fade, WaterfallRoar, the Vesperhold lightning, the first-cast profile and the Shen VFX build.
  - SC-16.
  - VFX-4.5.
  - The GEN audit gaps.
  - The client files the reviews did not reach.
- **Waiting on the creator:**
  - Codex config.
  - Renaming the Iron Bull to the Iron Ox.
  - Renaming "Jade Cataclysm" to "the Splintering". This means re-voicing Gao's greeting, about 104 to 125 credits.
  - The monk's Q5 retake, about 55 to 80 credits.
  - GEN-27: remove the Essence bundles, the Style Spins offer and the VIP Pass, or keep them switched off.
  - Whether `@rnek4919` is the Rnek meant.
  - The three camera behaviours kept as they were on HEAD.
  - FireStorm's screen grade keeping about 3% of its look during the Blazing Sun.
  - Carried from the morning:
    - card H's spear change;
    - the Heavy warning on the shield charge and barrage;
    - AU-16 and AU-17 (the ElevenLabs voice terms and Roblox policy on AI voice).

## Status, 2 December 2026, 09:30 (wrap-up; superseded by the afternoon status above)

- **Committed:** this pass's code, tests and research are in one commit on `ux/onboarding-overhaul` (see `git log`). `verify_all` passed on the tree just before it.
- **Not done: Studio.** This pass has had no Studio Play check yet, single-client or multiplayer, so it is not saved to Roblox.
  - Check: the bell errand (the Gao and Lin close-out, and the bell frame lying along the road), the Hermit's GreetingBells, monk barks, the posture bar, price lines, music ducking, photosensitivity captures and card O's culling.
  - Serve only the committed snapshot on port 34872. Remove `ServerStorage.StylAnimator`, then Save to Development 118614906972571. Never Publish.
- **Backlog leftovers:**
  - PM-B5.
  - The PerfBudget probe checks, which belong in `test_perf_budget`.
  - SC-12 (camera; card Q's brief is kept at `.claude/tmp/opus-card-q-camera.md`).
  - SC-16.
  - VFX-4.3 and the other flash sources listed under card P.
  - The GEN audit gaps.
  - The client files the review did not reach.
- **Waiting on the creator:**
  - Codex config.
  - The Blazing Sun and Supernova grade cap.
  - The seven SG-3.4 price lines.
  - AU-4 starting levels.
  - Card H's spear change.
  - The deflect spam floor.
  - The Heavy warning on the shield charge and barrage.
  - M7 questions 1 to 4 and 7 (schema 4 to 5).
  - EC-2, EC-3, EC-13.
  - AU-1, AU-16, AU-17.
  - SG-2 names.
  - ST-1, ST-6.

## Status, 2 December 2026, 02:40 (superseded by the 09:30 status above)

- **Commits:** nothing from this pass is committed yet. The last commit is a79e49a. `verify_all` has not run on the current tree.
- **Wave 1 (Codex), finished and verified by its own workers:**
  - SpellVfx C2/C5
  - WorldMapController (rank 4)
  - C7: BillboardFx, SkillKit, SunForms
  - ActionBar/CombatHud
  - InterfaceController/VitalsTags
  - EnemyBars/EnemyPlate/PlateLayout
  - SpellHud

  A read-only Opus review of these diffs is running (card E).
- **Codex usage limit (until 04:55):**
  - It stopped four cards partway through: WeaponTrails C1, BossEffects C3, FoliageWind and the Sakura HUD.
  - UiWindow/Arsenal and item inspection never started.
- **Wave 2 (Opus agents, launched 02:28).** Shared rules are in `.claude/tmp/opus-wave2-rules.md`.
  - A: finish and verify BossEffects, FoliageWind and the Sakura HUD (SakuraHud, SakuraMinimap, MinimapRoute, SakuraCompass).
  - B: UiWindow and ArsenalPanel, then ItemInspection, InspectionStage and ArmorView.
  - C: finish WeaponTrails C1, then the Jian heavy-attack prototype (vfx-animation.md sections 3 and 4), with a new presentation test.
  - D: IMPLEMENTATION-BACKLOG.md, from the agy brief.
  - E: review of the finished wave-1 diffs.
- **Slice audio:**
  - All 35 clips read Approved on 2 Dec (02:35). They are wired in PresentationAssets and in the ledger.
  - test_slice_audio_hooks: 135 passed, 0 failed.
  - test_dialogue_voice: 27 passed, 0 failed.
- **Styl Editor:** done; see the record above.
- **Route Foundry "failure" explained:** "the kiln stands in Bamboo Pass" fails only in a private copy of the suite. `lune_compat.py` runs the six archived-campaign suites (test_route_foundry and five others) on the pre-cutover world, and it picks them out by file name, so a renamed copy runs on the current world instead. Under its own name the suite passes on the current tree (68 passed, 0 failed, 2 Dec).
- **Next:**
  1. Review the agents' Handoff Blocks.
  2. Dispatch the backlog clusters: Opus now, Codex after 04:55, and agy when its quota returns.
  3. Run `verify_all`.
  4. Studio Play, single-client and multiplayer. This includes the bell errand: the Gao and Lin close-out, and the bell frame lying along the road.
  5. Save to Roblox, add the PROJECT_STATE line, commit and push.
  6. Write the final report, then return to the landmark loop.

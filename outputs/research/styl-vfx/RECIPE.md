# STYL VFX recipe: a readable boss ground-slam telegraph

Draft 1, 8 Dec 2026, 00:45 AEDT. Research for one decision: should boss owners author telegraphs in STYL, and how should those telegraphs play back in Asura's Path? The prototype lives in `outputs/research/styl-vfx/prototype/`, and its evidence is in `outputs/research/styl-vfx/captures/`.

## The answer

1. **Author the dressing in STYL; build the warning in code.**
   - Dust, pebbles, the impact burst and the settling chips are STYL work. Build them in STYL's VFX Creator from native Roblox instances (ParticleEmitter, Beam, Trail and the lights), give them STYL's Emit attributes, and keep them in a template Model in ReplicatedStorage.
   - The parts a player reads to survive are code: the ring at the hit radius, the fill that reaches the ring on the impact frame, and the shock ring. STYL's player has no start time, so it cannot land a fill on a server-timed frame (see "What STYL's runtime does").
2. **The server times the slam, and each client draws it.**
   - The server sends one cue whose `Start` comes from `workspace:GetServerTimeNow()`, with the phases in frames. It resolves the hit itself with `task.delay` at `Start` plus the windup.
   - Each client samples elapsed server time every frame and draws everything in its own client-only folder, so nothing is replicated or streamed.
3. **Never ship STYL's runtime.**
   - `ReplicatedStorage.StylVFX` is the plugin's paid code, and it comes with no licence to redistribute.
   - Our player reads the Emit attributes itself (`shared/EmitPlan.luau`).
   - STYL-only kinds tagged `StylVFX` (Shockwave, Decal, Debris and others) need that runtime, so the prototype switches them off and counts them as `IgnoredAddons`. Author with native kinds only.

## Evidence, by type

| Type | What ran | Result |
|---|---|---|
| Static review | Read-through of the prototype, the STYL runtime (scratch copy only, not committed) and the current boss telegraph path in `src/` | Findings below. `luau-analyze` still reports strict-mode errors (untyped `self` in metatable methods, and one cast in `SlamTelegraph`); fix them before promoting into `src/` |
| Local regression | `work/bin/luau/luau.exe outputs/research/styl-vfx/prototype/test_slam_telegraph.luau` | 204 passed, 0 failed (193 before the dark-ground checks, 169 before the ColossalHammer checks, 153 before the ground-tone checks) |
| Sandbox single-client | `work/styl-vfx-sandbox.rbxl` in its own Studio, window focused, 8 Dec 00:26 to 00:33 | Timing, cancel, respawn, accumulation, stream-out and phone-viewport captures, all below |
| Sandbox single-client, second slot | The same sandbox, rebuilt from 515879e, 8 Dec 08:25 to 08:31 (queue item 13) | Phone re-capture of the dark fill (untimed, window not focused). Then, holding heavy.lock with the window focused: the ColossalHammer 60 fps run and a 6.5 s video for the agy audit. Results below |
| Sandbox single-client, third slot | The same sandbox, rebuilt 14:27 from the working tree with the hammer look fix, 8 Dec 14:27 to 14:31 (queue item 20) | Phone re-capture, untimed, window not focused: the lighter bright fill on grass, basalt and clay, and the hammer's new look on all five grounds. Fill reads as intended; the hammer FAILED (upright rings). Results below |
| Device check | none | Deferred: the creator put all mobile work months away (8 Dec 15:31). No real-phone check and no phone variants in this pass |
| Two-player | none | Owed: the cue goes to all clients, but a second client has not been run |

The OS paged heavily during the sandbox run: 353 to 621 MB available and 16,000 to 41,000 pages a second. The timing below held at 60 Hz anyway; treat it as a floor, not a lab figure.

## Timing at 60 fps

The ground slam (`SlamTelegraph.GroundSlam`) runs a 72-frame windup, a 6-frame active window and 48 frames of recovery, all inside a radius of 18 studs.

| Phase | Frames | Seconds | What the player sees |
|---|---|---|---|
| Onset | 0 to 6 | 0 to 0.1 | The dark-backed ring appears at full radius |
| Windup | 0 to 72 | 0 to 1.2 | The fill grows from the centre; the dust tremble and pebble hops play |
| Commit | 51 to 72 | 0.85 to 1.2 | The ring widens and heats from red to orange: the last 21 frames before the hit |
| Active | 72 to 78 | 1.2 to 1.3 | The hit lands; the shock ring runs for 18 frames; the burst and chips fire |
| Recovery | 78 to 126 | 1.3 to 2.1 | The fill scorches and fades; the settle dust plays; this is the punish window |
| Cancel | 9 frames | 0.15 | The ring and fill fade out from the moment the cancel arrives |

### The reference boss move: ColossalHammer

Combat Systems (8 Dec) named ColossalHammer as the reference move and gave its phases. It is the Bull Twin's Shockwave, from `BossAttackCatalog.luau:55`. The ground slam above stays as the short case. `SlamTelegraph.ColossalHammer` carries these values:

| Phase | Frames | Seconds | Source |
|---|---|---|---|
| Windup | 0 to 108 | 0 to 1.8 | `impact = now + max(0.65, Windup)` (`BossEncounterRules.impact`) |
| Active | 108 to 258 | 1.8 to 4.3 | The hazard's life: Radius / Speed = 65 / 26 = 2.5 s (`BossHazards.step`) |
| Recovery | none | none | Catalog moves have no authored recovery. `BossTactics.luau:115` schedules the next attack `AttackInterval` (default 3 s, jittered) after this one, so it can begin while the wave still runs. Combat Systems read this from the code and has not timed it in play |

The hammer is a wave, not a filled disc:
- A front leaves the centre at 26 studs per second.
- A player at distance d is struck as it passes, d / 26 s after impact.
- The front strikes a band 3 studs either side of where it has reached, so a hit can land up to 0.115 s (6.9 frames) before the exact arrival.
- A player standing more than 7 studs above the centre is clear (`BossEncounterRules.waveHit`).

What changed in the prototype:
- **The contract.** `Telegraph.waveStruck` is the same test as the live rule. The Luau test checks they agree at every point of a grid: 41 time steps × 141 distances × 3 heights, with no disagreement.
- **The server.** `SlamDirector` sweeps a wave every step from the previous elapsed time to now, so one long server step cannot jump the front past a player. It strikes each target once and records how far each hit fell from the front's arrival.
- **The client.** `RobloxDraw` draws a wave with `shared/WaveLook.luau` (8 Dec, after the agy review below). In the windup a disc at the boss's feet fills to a 6-stud ring on the impact frame, and a faint band covers the 65 studs the front will cross. After impact the front is drawn 6 studs wide, exactly its hit band. The faint band shrinks ahead of it, and nothing is drawn behind it.
- **Measured in the sandbox** (8 Dec 08:29, window focused, holding heavy.lock, step 60.2 Hz, graphics quality 1). Ten hammers were fired 0.4 s apart, each centred 26 studs from the player at a different angle, so each front reaches the player 1 s after impact (`run_checks.py --only hammer`):

| Measure | Median | Range |
|---|---|---|
| Client: windup closes after the server's impact | 0.97 frames | 0.01 to 1.01 |
| Client: first draw after the cue | 2.1 frames | 1.1 to 3.0 |
| Server: hit against the front's exact arrival | 6.0 frames early | 6.1 to 5.0 early |
| Server: last sweep after the end of the active phase | 0.99 frames | 0.04 to 1.96 |
| Hits | 10 of 10 | |

  Every hit lands about a tenth of a second before the front's centre reaches the player, because the live rule strikes a band 3 studs either side of the front. The drawn front is 6 studs wide, so its leading edge meets the player on the frame the hit lands.

Limits enforced by `Telegraph.validate`:
- The windup is at least 39 frames, which is `BossEncounterRules.MinimumWarning` (0.65 s).
- A wave's active window lasts at least until its front reaches the radius.
- Every phase is at most 600 frames.
- The radius is at most 120 studs.

The commit ramp lasts 21 frames, which is `EffectsPreference.MinRamp` (0.35 s). Three effects are shorter than that:
- the onset (6 frames), so the warning shows at once;
- the shock ring (18 frames), after the hit;
- the cancel fade (9 frames), which ends a warning that no longer applies.

Check these three against `MinRamp` with the UI owner before promoting.

**Measured in the sandbox, window focused (10 slams):**

| Measure | Median | Range |
|---|---|---|
| Client frame rate during the telegraph | 60.05 Hz | 59.1 to 60.4 |
| Fill reaches the ring, after the server's impact time | 0.97 frames | 0.003 to 1.31 |
| Server resolves the hit, after the impact time | 0.89 frames | 0.005 to 1.02 |
| Cue sent to first drawn frame | 2.1 frames | 1.08 to 10.5 (the 10.5 was the first slam of the batch) |
| Player inside the ring at impact | 10 of 10 | |
| Server hits | 10 | |

**Why the timing holds:**
- The fill is drawn on the first rendered frame at or after the impact time, and the server's `task.delay` fires on its next heartbeat, so one frame is the floor for both.
- The client samples continuous elapsed time rather than counting frames, so a 30 fps phone still completes the fill on the impact time; the Lune test checks step 36 at 30 fps.
- A cue that arrives 30 frames late still lands its fill on time. Only its windup emit is dropped as stale.
- A cue that arrives after its slam has finished (2.1 s after the start, for the ground slam) is refused.

**Never take timing from an unfocused Studio window.** Studio throttled the unfocused sandbox to 4 to 6 Hz. There, the fill landed a median 5.5 frames late (worst 22.6) and the server resolved a median 1.6 frames late (worst 9.6). Those figures are in `studio_checks.json` under `timing@desktop-unfocused`, kept only as a warning.

## Authoring in STYL, step by step

1. **Open the VFX Creator.** Click its toolbar button in the Plugins tab; it opens a floating panel. The Studio MCP's `open_plugin` opens only built-in plugins, so a person has to click it.
2. **Build the template.** Make a Model named after the move. Inside it, add three invisible, anchored host parts named `Windup`, `Impact` and `Recovery`, each with attachments carrying native emitters. While previewing, R emits the selection and T toggles `Enabled`.
3. **Time each emitter with STYL's Emit attributes.**
   - `EmitCount`: particles per event.
   - `EmitDelay`: seconds after the phase starts.
   - `EmitDuration`: an emission window. `EmitCount = 0` with a duration gives a window and no burst.
   - `EmitRepeat`: repeats; N gives N + 1 events.
   - `EmitRepeatDelay`: seconds between repeats.
4. **Add our own attributes for ring-shaped layouts.**
   - `RimCount` copies an attachment that many times around the rim, at most 48.
   - `RimShare` sets where that ring of copies sits, as a fraction of the radius; the default is 1.
   - `AuthoredRadius` on the Model records the radius the layout was built for.
5. **Keep it readable on bright ground.** Give dust `LightEmission 0` and `LightInfluence 1` so it reads on snow. Use textures from Roblox's own content (`rbxasset://`), never third-party uploads without a licence check.
6. **Save the template.** Put it in ReplicatedStorage under the boss, for example `ReplicatedStorage.StylVfxProto.Templates.GroundSlam` in the prototype. `prototype/studio/build_template.luau` builds the same template by script, so the sandbox can be rebuilt without the plugin.
7. **Strip STYL's own data before any save.** STYL writes into the place: `ServerStorage.StylAnimator`, `RBX_ANIMSAVES`, `ReplicatedStorage.StylVFX`, `ReplicatedStorage["Styl VFX Exports"]` and a script called "StylVFX Example". Delete all of them before saving any place, and always before a Development save.

The prototype template holds 32 emitters per slam:
- Windup: 10 dust trembles round the rim, and 8 pebble hops at 96% of the radius, hopping three times.
- Impact: 12 rim bursts and one debris throw.
- Recovery: one settle.

With `ReducedEffects` on, the player halves the particle counts.

## What STYL's runtime does, and why the telegraph does not use it

These notes come from reading the plugin's runtime source in a scratch copy, which stays out of the repo.

- **`VFX.play(root, opts)`** clones the effect when given `At`, `Follow`, `Scale`, `Speed` or `Color`, emits at once, and destroys the copy after its duration plus 0.1 s, using `task.delay`. It takes no start time, so a cue that arrives 100 ms late plays 100 ms late.
- **`VFX.sync(track, binding, character, opts)`** fires effects at `AnimationTrack` markers or at a `TimePosition`. Its attributes are `StylSyncBind`, `Marker`, `Time`, `AttachTo`, `Offset`, `Follow`, `Scale`, `Speed` and `Muted`. **`VFX.bindAnimation`** hooks `Animator.AnimationPlayed`. This suits effects on the boss's body, where the animation is the clock.
- **Live copies** go into `workspace["StylVFX Live"]`, with `Archivable` false.
- **Other calls:** `emit`, `enable`, `disable`, `clear`, `resize`, `retime`, `recolor`, `register`, `preload` and `onHit`.

**For body effects tied to an animation** (a glowing fist, dust off a stamping foot), listen for the animation's own markers with `AnimationTrack:GetMarkerReachedSignal` and emit the template layer from our code. That gives the same result as `VFX.sync` without shipping STYL's runtime.

## Who owns what during playback

| Piece | Made by | Lives in | Removed by | When |
|---|---|---|---|---|
| Cue | Server (`SlamDirector:slam`) | A `RemoteEvent`, fired to all clients | Nothing to remove | Once, at the start of the windup |
| Hit | Server, `task.delay` to the impact time | Server memory | `task.cancel` on cancel or `Director:destroy` | At impact |
| Telegraph visual | Client (`TelegraphPlayer`, which uses `RobloxDraw`) | `workspace.TelegraphFX`, created on the client | `TelegraphPlayer:_finish` | When it finishes, is cancelled, loses its anchor, or is cleared |
| Frame connection | Client, one `RunService.PreRender` shared by every live telegraph | | `TelegraphPlayer` | When no telegraph is live |
| Anchor watch | Client, one `AncestryChanged` per anchored telegraph | | `TelegraphPlayer` | When the telegraph finishes or its anchor leaves |

**Respawn and death.** A telegraph marks ground, not a player, so it keeps drawing while its player is dead and after they respawn.
- Measured: a slam with a 7 s windup was cast; the player was killed at 1 s and respawned at the spawn inside the ring.
- The telegraph drew throughout. It finished on time, 0.15 frames after impact. The server hit the respawned player once.
- Afterwards nothing was left: no live telegraph, no watch, no frame connection, and Workspace back to its starting count.

**Cancel.**
- The client's fade ended about 0.33 s after the cancel was requested. That includes the test tool's own round trip; the fade itself is 9 frames.
- The server never resolved the hit (0 hits), and nothing was left on the client.

**Stream-out: the anchor reach rule.** A boss can stream out of a client that is still standing in its telegraph. An Instance argument to a `RemoteEvent` also arrives as nil when the receiving client has streamed that Instance out. So the cue carries an `Anchored` flag, and the client applies one rule:
- When the anchor is lost, or an anchored cue arrives with a nil anchor, the telegraph ends only for a player more than `Radius + AnchorReach` studs from its centre. `AnchorReach` is 32 studs, two seconds of walking.
- A nearer player keeps the warning, because the server can still land the hit.

What the sandbox showed:

| Case | Result |
|---|---|
| Player teleported 1,600 studs away during a 10 s windup | The boss streamed out after 5.3 s; the telegraph ended with reason `AnchorGone`; its watch and frame connection were released |
| Anchored cue arrives while the boss is streamed out, player at the slam | Kept (`AnchorKept`) |
| Unanchored cue 1,600 studs from the player (draw limit 600) | Refused (`Far`) |
| Boss hidden on this client only, player 18 studs from the centre | Kept |
| Boss hidden on this client only, player 120 studs from the centre | Ended (`AnchorGone`) |

## Accumulation after 1, 10 and 50 triggers

Measured on the sandbox client with a seeded burst: slams 0.05 s apart, each placed up to 20 studs from the player on each axis. Each cell reads before / peak / after.

| Triggers | Live telegraphs | Anchor watches | Frame connections | `TelegraphFX` descendants | Workspace descendants | Client instance count |
|---|---|---|---|---|---|---|
| 1 | 0 / 1 / 0 | 0 / 1 / 0 | 0 / 1 / 0 | 0 / 91 / 0 | 361 / 452 / 361 | 59,234 / 59,325 / 59,234 |
| 10 | 0 / 10 / 0 | 0 / 10 / 0 | 0 / 1 / 0 | 0 / 910 / 0 | 361 / 1,270 / 360 | 59,234 / 60,143 / 59,233 |
| 50 | 0 / 42 / 0 | 0 / 42 / 0 | 0 / 1 / 0 | 0 / 3,822 / 0 | 360 / 4,182 / 360 | 59,233 / 63,055 / 59,233 |

The peak for 50 shows 42 live telegraphs, because the first slams had finished before the burst ended.

**Per telegraph and on the server:**
- Each telegraph is 91 instances. It returns to zero, and only one frame connection is ever open.
- The server creates nothing: no slam models and no `TelegraphFX` folder, and its Workspace count holds at 351 to 352.

**Memory:**
- Engine instance memory rose 1 MB once, between the first and second rounds (106.7 MB to 107.7 MB), then stayed flat through the 50-slam round. That pattern is pooling, not a per-slam leak.
- The Lua heap figure (773 to 776 MB) covers all of Studio, plugins included, so it is not a measure of the prototype.
- `TelegraphPlayer` keeps at most 64 records, so its history is bounded.
- The Lune run agrees: script heap 157, 166 and 206 KB after 1, 10 and 50 triggers. Its 2, 12 and 62 records are the test's own log.

## Readability on a phone at minimum graphics

**Mobile is deferred** (creator, 8 Dec 15:31: "I don't think it's worth the effort to make this mobile compatible we will work on that months down the line"). The phone-viewport captures below stay as evidence: the 671 × 302 view at graphics quality 1 is the harshest framing Studio offers, so what reads there reads on PC. No phone-tier budgets or phone variants will be built. The PC budgets and cleanup rules stand.

**Setup:**
- Studio's device simulator preset "Samsung Galaxy A06" (800 × 360, scale 2) gave a 671 × 302 capture.
- `QualityLevel` 1, with CoreGui hidden.
- Five grounds, each a 52-stud swatch: grass, snow, sand, basalt and red clay.
- Captures were pinned at 0.15, 0.6, 1.1 and 1.25 s after the cue's start.
- The overhead camera sat 38 studs back and 22 up. A player-height camera was added for grass and snow.
- Every capture pairs with a shot of the bare ground.

**Method (`prototype/studio/readability.py`):**
- Mask the pixels that changed (CIE76 ΔE above 10).
- Measure ΔE and WCAG contrast between each capture and its bare ground.
- Repeat under Machado 2009 simulations of protan, deutan and tritan vision.

The contact sheet is `captures/readability-samsung-galaxy-a06-q01-focused/contact_sheet.png`.

At impact (1.25 s), overhead:

| Ground | ΔE median / 10th percentile | Contrast median | Masked pixels under 3:1 | Protan ΔE p10 | Deutan ΔE p10 | Tritan ΔE p10 |
|---|---|---|---|---|---|---|
| Basalt | 96.6 / 58.3 | 3.43 | 7% | 40.2 | 54.0 | 63.0 |
| Red clay | 83.2 / 49.4 | 3.35 | 7% | 38.1 | 47.6 | 51.3 |
| Grass | 95.6 / 51.7 | 2.84 | 77% | 23.4 | 38.8 | 58.0 |
| Snow | 55.3 / 43.2 | 1.62 | 97% | 22.5 | 24.7 | 50.3 |
| Sand | 62.4 / 29.2 | 1.32 | 97% | 11.0 | 8.7 | 31.7 |

**What this says:**
- **Dark ground reads well.** On basalt and clay the fill stands out in colour and brightness, for all four vision types.
- **Light ground loses brightness contrast.** On sand and snow the half-transparent Neon fill turns pink or salmon. The hue still differs for typical vision, but contrast falls to 1.3 to 1.6:1. On sand, protan and deutan players see a ΔE of 9 to 11 at the 10th percentile, which is faint.
- **The ring edge holds on every ground.** The 1.7-stud dark back ring under the red core shows the edge everywhere in the contact sheet. The pixel statistics mostly measure the fill, because the fill covers most of the masked area.
- **The first frames are thin.** At 0.15 s only the ring and a small centre dot show, 1.5% of the frame, and in the overhead phone view the ring is 2 to 3 pixels wide. From the player's height (0.6 s) the ring is a thick arc across the screen.

**The fix, measured.** `shared/GroundTone.luau` picks the fill from the ground under the slam. `RobloxDraw` casts five rays down (the centre and four points at 60% of the radius), skipping characters, the boss and the telegraph folder, and averages the base colour it hits.
- Ground with a relative luminance of 0.2 or more gets a dark crimson fill (122, 14, 26), lit like the ground (SmoothPlastic), reaching 85% opacity at impact.
- Darker ground keeps the Neon red fill.
- The ring is unchanged.

A linear-light blend model reproduces the measured light-ground contrast of the old fill: sand 1.36 predicted against 1.32 measured, snow 1.57 against 1.62. The same model predicted 3.18:1 on sand and 4.23:1 on snow for the dark fill.

The phone re-capture (8 Dec 08:26, Galaxy A06 preset, quality 1, `captures/readability-samsung-galaxy-a06-q01-tone/`) measured more than the model predicted:

| Ground | Contrast at impact, before -> after | Masked area under 3:1, before -> after | Deuteranope ΔE p10, before -> after |
|---|---|---|---|
| Sand | 1.32 -> 3.64 | 97% -> 18% | 8.7 -> 11.0 |
| Snow | 1.62 -> 5.51 | 97% -> 15% | 24.7 -> 36.3 |
| Basalt | 3.43 -> 3.43 | 7% -> 7% | unchanged (bright fill kept) |
| Clay | 3.35 -> 3.35 | 7% -> 7% | unchanged |
| Grass | 2.84 -> 2.83 | 77% -> 85% | 38.8 -> 37.7 |

Grass is now the weakest ground. It is dark enough to keep the bright fill, yet the red against its green reaches only 2.8:1.

**Grass: lighter red, built and awaiting its re-capture.**
- Over dark ground, the half-clear Neon fill renders as roughly its own colour. A fill of (220, 35, 52) rendered at about (225, 31, 23).
- So the contrast is the fill's luminance against the ground's rendered luminance. That simple model (`GroundTone.predictedNeon`) reproduces all three dark-ground captures: grass 2.79 against 2.83 measured, basalt 3.41 against 3.42, clay 3.28 against 3.35.
- It also shows why opacity cannot fix grass: even pure red tops out near 3.4:1 there. The red has to get lighter.
- The bright fill is now (255, 72, 60). The model predicts grass 2.78 to 4.01, basalt 3.40 to 4.90 and clay 3.28 to 4.72.
- Sand and snow keep the dark fill, so they are unchanged.
- The Lune test holds these numbers (204 passed). The phone re-capture is queued.

The shape carries the timing for colour-blind players, not red: a ring the fill closes on, and the commit pulse.

**agy's eye check (8 Dec 12:48, `captures/agy-review-video2.md`):** PASS WITH ISSUES. The slam passes on where and when. The ColossalHammer wave fails on both: the red fill covers about 70% of the view and the cream front matches the sand. The fix is to clear the fill behind the front, use a non-sand front colour and mark the origin. The video predates the lighter fill.

**The hammer's look, fixed offline (8 Dec 13:00, approved provisionally by the orchestrator on the creator's behalf).** These are look changes only. The frames, the hit rule and the server are unchanged. `shared/WaveLook.luau` decides what a wave draws, and `RobloxDraw` draws it:

- **Origin.** A disc at the boss's feet fills to a 6-stud ring on the impact frame, which is when the hit starts there, so the slam's rule still holds. It clears as the front's inner edge leaves the centre, in about 7 frames, so it never shades ground behind the front.
- **Ahead.** A faint band, at 0.6 of the fill's onset opacity, covers only the ground the front has yet to cross. Nothing is drawn behind the front.
- **Front.** The front is the struck band exactly, `max(0, front - 3)` to `min(65, front + 3)` as `waveStruck` clamps it, so 6 studs wide except at the centre and the rim. It is 90% opaque, in the ground's fill colour rather than cream. It reaches at least 4.0:1 on every ground: sand 1.39 to 5.17, snow 1.37 to 9.82, grass 4.01, basalt 4.90 and clay 4.72.
- **Trade-off.** On the three dark grounds the old cream front had more contrast (8.8 to 10.7). The fill colour was chosen so red alone means danger, and agy found the peach ring confusing. The item 20 capture checks the result.
- **Area.** While the front runs, at most 17.6% of the disc is strongly marked. Before, all of it was.

The Lune test checks each rule on every active frame, the clamped ends included, plus a cancel half way and a wave narrower than the disc: 243 passed. A code review by agy (8 Dec 14:30, `work/styl-vfx/agy-review-wave-code.md`, not committed) found the first version drew the front past both clamps and let the disc shade ground behind the front until frame 126. Both are fixed. agy's cross-check also found that a cancel just before impact let the front appear during the 9-frame fade, because the player kept sampling live time; a cancelled telegraph now holds its cancel moment while it fades (`TelegraphPlayer`, slams included), and a test that fails on the old player checks it (246 passed). Still open from that review: the 6-stud disc is unmarked between its growing edge and its ring during the windup.

**Item 20 (8 Dec 14:27, sandbox, phone preset Samsung Galaxy A06, quality 1, 53 shots in `captures/readability-samsung-galaxy-a06-q01-grass`).** The lighter bright fill on grass, basalt and clay and the dark fill on sand and snow show as intended. The hammer failed in a way the offline test could not see. Its front and its ahead band stood up as cylinder walls instead of lying on the ground: `ring` puts each Beam's width along the attachments' SecondaryAxis, and with `RibbonUp` that axis is vertical. On the slam's narrow rings an upright ribbon reads as a line, but the 59-stud ahead band became a tall translucent wall that tinted the whole view. The wave's two rings are now flat (width along the radius); the slam's rings are unchanged. This needs a second capture (queued as 20b) before the hammer look is called done. On sand and snow the hammer took the bright fill, because the sandbox swatches are 52 studs wide and its ground samples sit 39 studs out on grass: a sandbox limit, not a rule.

**Item 20b (8 Dec 15:27, the same sandbox rebuilt from 83f39495, 53 shots in `captures/readability-samsung-galaxy-a06-q01-flatrings`).** The front and the ahead band now lie flat on all five grounds, and the walls and the screen tint are gone. agy's review of the stills (`captures/agy-review-20b.md`) still gave the hammer a FAIL:
- At 0.13 opacity the ahead band turned grass olive-brown over about half the view, and on clay and sand it was too faint to read as danger.
- On sand and snow the windup's origin disc did not read at phone size, and nothing drew the 6-stud ring it fills to.
- The thin warning rings at 65 studs showed seams and stair-stepping and competed with the front.

**Round 2 (offline, look only, timings unchanged).** The ahead band is now 0.10 opaque on dark ground and 0.18 under the dark fill on sand and snow. A thin flat ring, 0.6 studs wide and 95% opaque, marks the origin's edge through the windup and clears with the disc. A wave's warning rings at full radius are drawn at 0.6 of a slam's width. agy also proposed a cream leading edge on the front, which was not taken, because cream is what matched sand before. The Lune test checks each of these, 250 passed. It needs a Studio re-capture (20c) before it is called done.

**Still to do:** round 2 captured in Studio (20c) and judged by agy, then a pass at a higher frame rate; and a comparison at graphics level 21. A real phone is deferred with all mobile work.

## How the current game draws telegraphs

1. **The server already knows the impact time.**
   - `src/server/Services/BossAttackService.luau:147` computes `impact = Rules.impact(now, attack.Windup)`.
   - Lines 176 to 177 set the `AsuraTelegraph` attribute and send `Characters.Cue("Telegraph", ...)` carrying `impact`, `radius` and the aim point.
   - `CharacterService.Cue` stamps `t` with the server's simulation time.
2. **The client draws the ring with tweens.** `src/client/Controllers/BossEffects.luau`:
   - `ring()` (lines 33 to 42) makes 32 Neon parts under `CurrentCamera` and tweens them outward from the centre.
   - Line 170 sets the tween's duration to `d.impact - cue.Time`.
   - The tween starts when the cue arrives, so the edge reaches the radius later than the hit, by the cue's transit time.
   - The ring shows the hit radius only at the end of the windup, so the player learns where the hit lands at the moment it lands.
3. **The wave starts late too.** For a Shockwave, the `BossHazard` cue carries the server's `start`. Line 191 delays each front by `i * interval` from the cue's arrival, so the drawn front trails the hit band by the transit time.
4. **Some warnings are drawn smaller than the hit.** Only the Twins' moves draw their warning ring at full radius. Every other `Telegraph` cue draws `math.min(radius, 30)` (line 179), so Blood Wave (90 studs) and World Tremor (240) warn at 30 studs.
5. **The client already reads impact against server time elsewhere.** `CombatHud.luau:53` and `FighterAnimations.luau:377` use `impact - workspace:GetServerTimeNow()`.

The prototype instead puts the edge at full radius within 6 frames and fills toward it on the server clock. Transit time costs only the first frames of the warning, never the impact frame.

## Adoption steps for boss owners

Combat Systems (`local_8036ed34-e289-40e5-84db-28cec0a334cf`) owns attack, parry, dodge, contact and timing rules. Route every change to `BossEffects`, `BossAttackService` or hit-frame alignment through it before anyone edits those shared files.

1. **Keep the server's `impact` as the only clock.** It is already sent.
2. **First, the drafted fix for the late ring and wave:** `patches/BossEffects-server-time.patch`.
   - Combat Systems agreed the rule on 8 Dec and is writing it into `TIMING_CONTRACT.md`: every telegraph countdown ends at the server's impact time.
   - The warning ring's duration becomes `impact - workspace:GetServerTimeNow()`, floored at 0.1 s.
   - Each wave front waits until `start + i * interval` on the server clock. A front already under way when its cue arrives starts part of the way out.
   - BossEffects is not Combat Systems' file. The orchestrator routed the patch to the Wyrm chat, which writes `BossEffects.luau` in this pass. It applies the patch and times it in its next Studio turn.
   - The orchestrator also decided (8 Dec) that telegraph rings draw the true hit radius. The `math.min(radius, 30)` cap goes, so Blood Wave and World Tremor warn at full size, and a very large ring draws thinner rather than smaller. That is in the same hand-off.
   - The patch applies to HEAD with `git apply --check` and compiles. It has not run in Studio.
3. **Then, later: change `BossEffects` to sample, not tween.**
   - Each frame, `elapsed = workspace:GetServerTimeNow() - start`.
   - Derive `start` from the cue: `impact` minus the windup. The windup needs adding to the packet, or use `cue.Time` as the start.
   - Show the edge at full radius at once, and grow the fill to `elapsed / windup`.
   - Use one shared frame connection and a client-only folder.
   - Add the `Anchored` flag and the anchor reach rule for bosses that stream out.
   - The prototype's `SlamTelegraph.sample`, `TelegraphPlayer` and `RobloxDraw` are the reference. Fix their strict-mode warnings when promoting them.
4. **Boss owners author one template per move in STYL, using native kinds:**
   - the Wyrm (`local_bde69e06`);
   - the Titan (`local_85adc2c5`);
   - Wu and the Twins (`local_7915fa1b`).

   Save each as `Templates/<Move>` with `Windup`, `Impact` and `Recovery` hosts, then strip STYL's data before any save.
5. **The UI owner (`local_648d051f`) owns the reduced-effects preference** that halves particle counts.

## Reproduce it

Studio steps need both Studio locks and the sandbox only: never the Development place, never Save to Roblox, never Publish.

1. Run the test: `work/bin/luau/luau.exe outputs/research/styl-vfx/prototype/test_slam_telegraph.luau` should report 204 passed.
2. Build the sandbox: `work/bin/rojo/rojo.exe build outputs/research/styl-vfx/prototype/sandbox.project.json -o work/styl-vfx-sandbox.rbxl`. Open the file in its own Studio window.
3. If Rojo is not serving, copy the sources in: `python outputs/research/styl-vfx/prototype/studio/run_checks.py --sync`.
4. Run `prototype/studio/build_template.luau` in the Edit data model (`execute_luau`).
5. Start Play, bring the sandbox window to the front, and run: `python outputs/research/styl-vfx/prototype/studio/run_checks.py --only timing,cancel,respawn,accumulation,streamout --tag focused`. For the reference move, add `--only hammer`, and give each run its own `--tag`: results are stored by label, and a repeated label overwrites that label's `when` and `environment` records.
6. Stop Play and run the phone pass: `python outputs/research/styl-vfx/prototype/studio/run_checks.py --phone "Samsung Galaxy A06" --quality 1 --only captures --tag focused`. It sets the device and quality in Edit, plays, captures, stops and resets.
7. Compute the metrics: `python outputs/research/styl-vfx/prototype/studio/readability.py outputs/research/styl-vfx/captures/readability-<label> --sheet <dir>/contact_sheet.png --json <dir>/readability.json`.
8. Close the sandbox without saving. Its contents come back from steps 2 to 4.
9. Before any video goes to an outside reviewer, pull stills and look at every one: `powershell -File outputs/research/styl-vfx/prototype/studio/video_frames.ps1 -Video <mp4> -OutDir <folder>`. It uses Windows' own media API; this PC has no ffmpeg.

## Limits

- One client only. There has been no two-player run.
- Phone readability was emulated in Studio on a desktop GPU, so there is no thermal or frame-drop data from a phone. Deferred with all mobile work (creator, 8 Dec 15:31).
- The OS paged heavily during the timing run.
- STYL-only kinds (Shockwave, Decal, Debris) cannot be used without STYL's runtime.
- The first 6.5 s video (`work/styl-vfx/video/`, kept out of git) shows the account's own avatar, so it never leaves this PC.
- The second video (`work/styl-vfx/video2/`, 8 Dec 08:30, kept out of git) went to agy for review. It shows a ground slam with the dark fill on the sand pad, then a ColossalHammer whose front sweeps past the player. agy sampled it at 1 fps, so its review does not check the hit frames.
- Seven stills from the second video (0.5, 1.5, 2.2, 3.0, 4.3, 5.2 and 6.3 s) were each checked: a plain default avatar, no interface, no names.
- One fill style covers a whole telegraph. The hammer's 65-stud disc spans grass and sand, and its five ground samples chose the bright fill, which is weaker over the sand half. A large wave on mixed ground would need the fill style chosen per sector. The lighter bright fill makes the sand half of such a wave slightly worse than before.
- ColossalHammer has its desktop timing and a video, but no phone-viewport captures. Its new look (`WaveLook`) was seen in Studio twice: upright rings in item 20, then flat rings in 20b, which agy failed on the ahead band's colour and the origin marker. Round 2 has not been seen in Studio yet. All hammer evidence so far is stills; motion, shimmer and the front's speed need video.
- `luau-analyze` reports type errors in `SlamDirector` where it infers the class's untyped `self` table, and one cast in `readCue`. HEAD has the same kinds, and the new lines add more of them. They do not affect running it. Type the class when promoting it.
- `farRimPx` in `readability.json` reads 5 pixels for the onset and mid captures, so something near the top of the frame changed between shots. Do not use that column until it is explained.

## Files

| File | Role |
|---|---|
| `prototype/shared/SlamTelegraph.luau` | The contract: phases in frames, the cue packet, validation, `sample` and the hit rule |
| `prototype/shared/EmitPlan.luau` | Reads STYL's Emit attributes into timed emit events |
| `prototype/shared/GroundTone.luau` | Picks the fill (bright Neon or dark crimson) from the ground's luminance; the contrast model |
| `prototype/client/TelegraphPlayer.luau` | Plays cues: one frame connection, anchor watch and reach rule, cancel, clear, records |
| `prototype/client/RobloxDraw.luau` | Draws the ring, fill and shock ring, or a wave's origin, ahead band and front, and lays out the template's layers |
| `prototype/shared/WaveLook.luau` | What a wave draws on each frame: the origin disc, the band ahead of the front, and the front as its struck band |
| `prototype/server/SlamDirector.luau` | Sends cues; resolves a slam with `task.delay` and sweeps a wave every step; handles cancel |
| `prototype/boot/SlamServer.server.luau`, `prototype/boot/TelegraphClient.client.luau` | Sandbox wiring: remotes, boss, probe attributes |
| `prototype/sandbox.project.json` | The sandbox place: grounds, far pad, streaming settings |
| `prototype/test_slam_telegraph.luau` | Luau CLI test with fakes (204 checks) |
| `prototype/studio/build_template.luau` | Builds the GroundSlam template, standing in for STYL authoring |
| `prototype/studio/checks.luau`, `prototype/studio/run_checks.py` | Studio checks against the sandbox only |
| `prototype/studio/readability.py` | Colour, contrast and colour-vision metrics, and the contact sheet |
| `prototype/studio/video_frames.ps1` | Pulls stills from a recorded video for the privacy check before review |
| `patches/BossEffects-server-time.patch` | Drafted fix: the live warning ring and wave fronts timed from the server clock, for the BossEffects owner |
| `captures/studio_checks.json` | Results of every Studio check, keyed by section and run label |
| `captures/readability-samsung-galaxy-a06-q01-grass/`, `captures/readability-samsung-galaxy-a06-q01-flatrings/` | Items 20 and 20b: the lighter fill on every ground, and the hammer's rings upright (20), then flat (20b), each with a contact sheet and metrics |
| `captures/agy-review-20b.md` | agy's review of the 20b stills, before and after the flat rings: verdict and top changes |
| `captures/agy-review-video2.md` | agy's timestamped readability notes on the second video and the dark-fill contact sheet, with recommendations |
| `captures/readability-samsung-galaxy-a06-q01-tone/` | The same 31 phone-viewport captures with the dark fill, the contact sheet and the metrics |
| `captures/readability-samsung-galaxy-a06-q01-focused/` | 31 phone-viewport captures, the contact sheet and the metrics |

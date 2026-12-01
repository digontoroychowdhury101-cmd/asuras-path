# Combat VFX and animation research for Asura’s Path

## 1. Videos

YouTube search returned creator descriptions and chapter lists. Direct watch-page and caption endpoint requests were throttled. No footage frames, captions, or transcripts were available for review. Times below are creator chapter starts in `mm:ss`. Each finding uses description evidence.

| Title and channel | Source and timestamp | Finding |
| --- | --- | --- |
| [How to Make Slash VFX \| Roblox Studio](https://www.youtube.com/watch?v=zlKdwujvP2A), Twist VFX | Description, 00:13, 09:48, 26:02, 35:36, 41:42, 46:16, 52:12 | The tutorial starts with a basic slash, then covers beams and animation events. Ground effects, an impact highlight, and debris have their own chapters before the final sword effect. |
| [\[Roblox Studio\] - Sword Combat VFX \| Showcase](https://www.youtube.com/watch?v=xp4dx3dULnY), DoubleCats | Description, no timestamp available | The description tags the demo as slash VFX for Roblox. It provides no details about the effect’s construction or timing. |
| [The Only Sword Slash Tutorial You Need (Roblox VFX)](https://www.youtube.com/watch?v=yRX5AqUgE8A), Silme | Description, 00:16, 01:43, 03:22 | The tutorial gives the slash, hit effect, and beam separate chapters and lists a different texture for each. |
| [Claude Opus 4.7 Just Built My Roblox VFX… (Ice Slash Effect Tutorial)](https://www.youtube.com/watch?v=r-714VT-k1U), MrWonderHow | Description, 04:11, 04:18, 04:37, 05:17 | The creator adds ice splash particles and adjusts their placement before a chapter on sound, enemies, and freeze effects. The final showcase starts at 05:17. |
| [Roblox ANIMATION Guide #1 - Moon Animator (2026)](https://www.youtube.com/watch?v=267aFypaeWU), Nisky | Description, 02:56, 04:37, 07:42 | The Moon Animator tutorial has chapters on onion skin, motion anticipation, and smoothing keyframes. |
| [How to ANIMATE a Perfect Sword Swing in Roblox Studio! (EASY)](https://www.youtube.com/watch?v=I1T5Rcm9g3E), Nobel Courses | Description, no timestamp available | The creator authors a sword swing in Roblox’s default Animation Editor. The description gives no individual pose or easing times. |
| [Make Your Animations 10x Better with Animation Events](https://www.youtube.com/watch?v=d5GGIJJyMpg), Develuper | Description, 00:38, 01:19, 02:15, 02:52, 03:26, 05:01 | A sword attack anchors the tutorial. The chapters cover events, track priority, script detection, and event parameters, then use events to cue sound, particles, and debris. |
| [How to Make Impact Frames in Roblox Studio (Easy Tutorial)](https://www.youtube.com/watch?v=8XsfwlHTmZY), MrWonderHow | Description, 00:29, 01:46, 02:31, 03:06 | The client-side tutorial combines color correction, animated screen slashes, and a player freeze in a black-and-white impact effect. Its screen treatment conflicts with the prototype’s photosensitivity limits. |
| [Stop for Big Moments! \[Design Specifics\]](https://www.youtube.com/watch?v=OdVkEOzdCPw), Masahiro Sakurai on Creating Games | Description, no timestamp available | The creator discusses hit-stop and suggests returning to normal speed quickly after a short slow-motion accent. |
| [How Hitstop Makes Game Hits Feel Heavier](https://www.youtube.com/watch?v=M7kDE8FLXww), Game Feel Explained | Description, no timestamp available | A brief pause at contact helps a hit read. The description cautions that too much pause feels sticky and calls out tuning by attack type. |

## 2. Techniques

### Anticipation

- **Sourced, Nisky’s description at 02:56 and 04:37.** Moon Animator’s onion skin and motion anticipation are separate topics in the guide. For the Jian, use onion skin to compare the lift, hold, and release poses. [Moon Animator guide](https://www.youtube.com/watch?v=267aFypaeWU)
- **General craft knowledge.** Read the Jian heavy from the back-weighted hips, raised blade, and off-hand at the wrist. Hold that silhouette long enough to distinguish it from the Jian’s level light thrust. Keep the hands and blade clear of the face from the usual combat camera.

### Timing

- **Sourced, Develuper’s description at 00:38 and 03:26.** Time cosmetic sounds and particles from animation events. Roblox exposes named markers through `AnimationTrack:GetMarkerReachedSignal()`. [Sword event tutorial](https://www.youtube.com/watch?v=d5GGIJJyMpg) · [Roblox animation events](https://create.roblox.com/docs/animation/events)
- **General craft knowledge.** Space the poses close together through the overhead hold, then open up spacing as the point accelerates. Treat clip time, server sweep time, and local event receipt as three clocks when checking sync.

### Impact

- **Sourced, Game Feel Explained’s description, no timestamp available.** Use brief hit-stop at contact and tune its duration to the action. [Hit-stop short](https://www.youtube.com/watch?v=M7kDE8FLXww)
- **General craft knowledge.** A narrow thrust reads through the contact point and a short outward spray. An all-around shockwave implies a wider hit area. On a block, send particles back toward the incoming blade so the guard reads immediately.

### Recovery

- **Sourced, Sakurai’s description, no timestamp available.** Keep the slow-motion accent brief and resume normal motion promptly. [Stop for Big Moments!](https://www.youtube.com/watch?v=OdVkEOzdCPw)
- **General craft knowledge.** Let the front leg take the lunge, then draw the blade and hips back to ready. Let the tip trace decay once. Keep the punish window readable even if the player queues the next action.

### Particle readability

- **Sourced, Silme’s description at 00:16, 01:43, and 03:22.** Treat weapon motion, contact, and the beam as separate effect layers. [Sword slash tutorial](https://www.youtube.com/watch?v=yRX5AqUgE8A)
- **Sourced, Roblox Creator Hub.** Use `ParticleEmitter:Emit()` for a one-shot burst and author a short `Lifetime` with size and transparency curves. [ParticleEmitter reference](https://create.roblox.com/docs/reference/engine/classes/ParticleEmitter)
- **General craft knowledge.** Keep the shoulder, sword tip, and defender’s hands legible. Pick the motion cue and impact cue by shape first and test them in grayscale and on bright and dark backgrounds.

### Cues that need matching SFX

- **Sourced, Develuper’s description at 03:26.** Pair sound and VFX at the same authored beat. [Sword event tutorial](https://www.youtube.com/watch?v=d5GGIJJyMpg)
- **General craft knowledge.** Put air on release, a short body contact sound on the confirmed hit, and a distinct metal transient on guard or deflect. Let the attacker finish the whiff with the release sound alone. The cue at impact should start when the particle burst starts, even if a networked result arrives late.

## 3. Roblox prototype plan for the Jian heavy attack

Use Falling Star Thrust on the standard player Jian rig. The move id and source clip are `Jian_Heavy`. The schema’s animation label is `Jian.FallingStarThrust`. The playback slot is `Jian.Heavy`, currently a non-looped `Action2` clip. Retain the narrow piercing thrust and the existing blade sweep. Compare the current clip and prototype with the same target, camera, and input sequence. [WeaponSchema](../../../src/simulation/WeaponSchema.luau#L408) · [AnimationCatalog](../../../src/shared/AnimationCatalog.luau#L154) · [Jian clip source](../../../tools/animation/jian/clips.py#L125) · [Baked trajectory](../../../src/shared/StrikeTrajectoryData.luau#L98)

### Frame timing and keys

Frame 0 is accepted move start. `WeaponSchema.resolveTiming()` scales baseline frames `26 / 4 / 26` at `1.4×` and snaps them to `19 / 3 / 19` at 60 Hz. Startup is 316.7 ms, active is 50.0 ms, recovery is 316.7 ms, and total is 683.3 ms. The cancel boundary is frame 33 (550.0 ms), subject to existing eligibility and half-tick tolerance. The heavy telegraph floor is 210 ms before tick rounding and 13 ticks (216.7 ms) after rounding. [CombatSettings](../../../src/shared/CombatSettings.luau#L25) · [WeaponSchema timing](../../../src/simulation/WeaponSchema.luau#L135) · [Tempo](../../../src/simulation/Tempo.luau) · [CombatRules](../../../src/simulation/CombatRules.luau#L568)

| 60 Hz frame | ms | Pose or cue on the nominal timeline |
| ---: | ---: | --- |
| 0 | 0.0 | `ReadyIn`. Settle from guard into the lift. |
| 1 | 16.7 | Draw the grip up and in. |
| 2 | 33.3 | Begin shifting weight back. |
| 3 | 50.0 | Open the sword elbow. |
| 4 | 66.7 | Raise the point into view. |
| 5 | 83.3 | Off-hand follows the wrist. |
| 6 | 100.0 | Front foot lightens. |
| 7 | 116.7 | Approach `Lifted`, authored at 120.0 ms. |
| 8 | 133.3 | Settle on the back foot. |
| 9 | 150.0 | Feint window boundary. Use the server’s decision. |
| 10 | 166.7 | Startup tracking cutoff, nine ticks before active. |
| 11 | 183.3 | Hold point high. |
| 12 | 200.0 | Continue the overhead hold. |
| 13 | 216.7 | Keep the blade clear of the face. |
| 14 | 233.3 | Let the torso finish coiling. |
| 15 | 250.0 | Keep the tip readable. |
| 16 | 266.7 | Approach `Coiled`, authored at 270.0 ms. |
| 17 | 283.3 | Begin the drop into the lunge. |
| 18 | 300.0 | `JianHeavyRelease` marker. Play the short air cue. |
| 19 | 316.7 | `JianHeavyActiveStart`. Server sweep opens. First baked trace sample is eligible. |
| 20 | 333.3 | Sweep continues. Hips drop as the point drives down-forward. |
| 21 | 350.0 | Sweep continues. The authored `LungePlant` pose falls between ticks at 341.7 ms. |
| 22 | 366.7 | `JianHeavyActiveEnd`. The server sweeps to full extension before entering recovery and emitting a whiff if nothing was contacted. The trace’s last sample is eligible. |
| 23 | 383.3 | Carry weight on the front leg. |
| 24 | 400.0 | Keep the blade extended as the motion decelerates. |
| 25 | 416.7 | Begin to withdraw the grip. |
| 26 | 433.3 | Start drawing the hips back. |
| 27 | 450.0 | Let the rear hand return toward center. |
| 28 | 466.7 | Continue withdrawing the point. |
| 29 | 483.3 | Keep the blade in front of the torso. |
| 30 | 500.0 | Approach `Withdraw`, authored at 506.7 ms. |
| 31 | 516.7 | Last trace segment nominally fades out, 150 ms after active end. |
| 32 | 533.3 | Ease back toward guard. |
| 33 | 550.0 | Eligible recovery cancels can open on the server. |
| 34 | 566.7 | Continue resetting the stance. |
| 35 | 583.3 | Bring the front shoulder back. |
| 36 | 600.0 | Recenter the hips. |
| 37 | 616.7 | Lower the grip toward ready height. |
| 38 | 633.3 | Ease the point into guard. |
| 39 | 650.0 | Settle the feet under the body. |
| 40 | 666.7 | Finish blending toward guard. |
| 41 | 683.3 | `ReadyOut`. End of the uncancelled move. |

The pose names are authoring labels. The three `JianHeavy...` names are proposed markers. The checked-in `Jian_Heavy.rbxmx` has ordinary keyframes and no `KeyframeMarker` entries. Confirm the loaded clip in Studio before depending on markers. For the first pass, audition the release using a once-per-occurrence crossing of 300.0 ms in the existing `FighterAnimations.Swing()` clip clock. A marker-enabled clip can use `GetMarkerReachedSignal("JianHeavyRelease")` in that playback owner. Give each occurrence one release route and drop skipped or stale cues when a late track is seated beyond the beat. The active markers are for alignment checks. [Checked-in clip](../../../assets/animations/jian/Jian_Heavy.rbxmx) · [FighterAnimations.Swing](../../../src/client/Controllers/FighterAnimations.luau#L687) · [Roblox animation events](https://create.roblox.com/docs/animation/events)

`T` is the server’s contact tick for a later confirmed result. On the nominal timeline it can fall at 316.7, 333.3, 350.0, or 366.7 ms, including the terminal sweep. `R` is when the client receives and can present the confirmed result. NPC contacts settle immediately on the server. A player contact can wait through defender grace, capped at 100 ms before transport. Feedback begins together at `R`, with a 40 ms action-layer hold on an eligible landed hit. Clip time can lag and catch up within the existing rate bounds. The authoritative active window and recovery end use server time. [Contact grace](../../../src/server/CharacterService.luau#L1249) · [Server sweep order](../../../src/server/CharacterService.luau#L1581) · [AnimationTiming](../../../src/simulation/AnimationTiming.luau#L49)

### Integration with existing modules

1. **Move and playback.** `MoveSchema.canAct()` and `CombatRules.cancelWindowOpen()` remain the rule entry points for eligibility. Use FighterAnimations’ existing track owner with the baked phase data. It calls `AnimationTiming.plan()` for late starts, `clipTime()` and `nominalRate()` for phase alignment, and `correct()` for bounded catch-up. Keep the current lunge and trajectory. If the blade or lunge pose changes across active frames, rebake with `tools/animation/bake_trajectories.py` and check the silhouette against the server’s sweep before adopting it. [MoveSchema](../../../src/simulation/MoveSchema.luau#L438) · [FighterAnimations](../../../src/client/Controllers/FighterAnimations.luau#L189) · [Trajectory baker](../../../tools/animation/bake_trajectories.py)
2. **Tip trace.** Reuse `WeaponTrails.Update()`, which calls its local `bakedTrail()` with `FighterAnimations.Swing()` and reconciles the server’s `AsuraStrike` record. The fallback `strikeTrail()` uses the server strike clock. Use the existing four baked samples and single tapered path, with a Jian-heavy style of 0.12 stud beam width, muted brass `(156, 130, 93)` throughout, `LightEmission = 0`, and transparency `0.56 → 0.85` along each segment. Keep the existing 150 ms width fade and range/actor limits. `Update()` gates near 30 Hz, so a sample can appear with its neighbor on the same render update. Hit-stop holds new clip-driven samples while already drawn beams continue fading. [WeaponTrails](../../../src/client/Controllers/WeaponTrails.luau#L132) · [Baked samples](../../../src/shared/StrikeTrajectoryData.luau#L98)
3. **Confirmed result.** Extend the existing combat event batch with optional presentation metadata for this move. Capture attacker id, move id, move start, contact tick, and defender id when creating the server `Contact`. Attach the captured values beside the point in `CharacterService.resolveContact()` and carry them through `flushEvents()` and `WorldStateController.Receive()`. Tag the heavy’s whiff in `annotateWhiffs()` so it can share the one release sound. The present wire event has kind, source, target, value, region, and point, plus batch time. Deferred resolution can outlive the attacker’s move, and deflect/evade swap source and target roles. Capture identity before deferral and use the known attacker and defender roles for matching. Scope the prototype branch to explicit `Jian_Heavy` identity and retain the existing event fields for other consumers. [CharacterService](../../../src/server/CharacterService.luau#L1241) · [Event packing](../../../src/server/CharacterService.luau#L1512) · [WorldStateController.Receive](../../../src/client/Controllers/WorldStateController.luau#L325)
4. **Presentation routing.** Select the primary cue over the received batch before `GameFeelController.OnEvent()` presents it once per attacker, move start, and defender. This matters because `BleedProc` can precede `Hit`. Preserve distinct `DeflectSpark`, `Block`/guard break/stance break, `Armored`, and `Hit`/`CounterHit` cues. Choose a break cue only when the contact has no primary hit or deflect cue. One contact can still publish its normal game events and HUD callouts. Keep `ContactCues.describe()` and the server’s `ContactCues.gap()` path for nearby whiffs, evades, and feints. The tip trace already depicts reach. [GameFeelController](../../../src/client/Controllers/GameFeelController.luau#L21) · [CombatRules.resolveHit](../../../src/simulation/CombatRules.luau#L1347) · [ContactCues](../../../src/shared/ContactCues.luau#L21) · [CombatCallouts](../../../src/client/Controllers/CombatCallouts.luau#L79)
5. **One stop and one nudge.** In the existing `CombatFeedback.Event()` route, reuse `HitStop()` and `PlaybackScale.request()` for a 40 ms stop on confirmed `Hit`/`CounterHit`, once per swing. Freeze the attacking action track only while the occurrence still matches and its clip is inside the active range or at most 33 ms into recovery. Let the defender’s existing reaction play and skip the stop for a stale or missing track. The playback owner resumes current phase speed through `PlaybackScale.of()` and bounded correction. Suppress the stock camera and stop for tagged contact events so they cannot stack with the prototype. Use one optional `CameraController:Impulse()` on the owning attacker's fresh confirmed hit, starting at magnitude `0.10`, with no FOV argument and measured output limits below. Bystanders get spatial sound and world-space cues. [CombatFeedback](../../../src/client/Controllers/CombatFeedback.luau#L79) · [PlaybackScale](../../../src/client/Controllers/PlaybackScale.luau#L14) · [CameraController](../../../src/client/Controllers/CameraController.luau#L320)

### Contact particles and sound

Add a Jian-heavy profile to `CombatVfx.burst()` in the prototype, using its existing world-space carrier ownership and an explicit particle-only branch. Build the emitter from `SkillKit.emitter()` with a complete spec and use `EffectEasing.new(10, -20)` to sample the size taper. `CombatVfx.burst()` currently adds a PointLight to every non-blood burst, including the geometry fallback. Select the particle-only branch before that logic and skip the optional burst if the texture is unavailable. `SkillFx.burst()` is a reference for `Rate = 0` and `:Emit()`. Its fixed 0.45-stud starting size, 0.5–1.2 s lifetime, 180-degree spread, and `Light = 1` make it unsuitable as the Jian contact preset. Keep `SkillFx.flash()` and `ImpactFrame` off this route. [CombatVfx.burst](../../../src/client/Controllers/CombatVfx.luau#L80) · [SkillKit.emitter](../../../src/client/Controllers/SkillKit.luau#L105) · [SkillFx.burst](../../../src/client/Controllers/SkillFx.luau#L133) · [EffectEasing.new](../../../src/shared/EffectEasing.luau#L28)

| Setting | Starting value |
| --- | --- |
| Emission | Existing `PresentationAssets.Textures.Ember`. One emitter per accepted contact burst. `Enabled = false`, `Rate = 0`, `Emit(6)` for body contact, `Emit(8)` for metal, `Emit(3)` with reduced effects. No flipbook or recurring emission. |
| Spawn and motion | Anchor at the server contact point. Set `EmissionDirection = Front`, `LockedToPart = false`, spread `(15°, 15°)`, drag `4`, acceleration `(0, -18, 0)` studs/s², spin `−20 to 20°/s`. Set speed `5–8` studs/s on body hits, `7–11` on metal. Aim along the thrust on body contact and back along the blade with a slight upward bias on metal. |
| Life and size | `Lifetime = 0.09–0.16 s`. Start at 0.09 stud diameter, taper to zero with `0.09 × (1 − easing(t))`, sampled at normalized times `0, .2, .5, .8, 1`. |
| Color and opacity | Body `(150, 100, 80) → (91, 68, 60)`. Metal `(170, 143, 99) → (105, 86, 59)`. Transparency `.72 → .54 → 1` at normalized times `0, .2, 1`. `LightEmission = 0`, `LightInfluence = 1`, and no light instance. |
| Optional local contrast | If particles alone lose the contact against the background, try one depth-tested, muted dark stroke at the contact point, up to 0.24 stud wide. Fade in over 40 ms and out over 100 ms with no repeat. Use the shared adornment budget and screen-area limits in §4. |

| Time | SFX cue via `SpatialAudio.at()` |
| --- | --- |
| 0–299 ms | Quiet windup. The raised blade and shift of weight carry the tell. |
| 300.0 ms clip time | `GithubWhooshHeavy` at the attacker, volume `0.30`. Play once per swing, including a whiff, and suppress the tagged whiff’s existing second whoosh at the end of active. |
| `R + 0 ms`, `Hit` or `CounterHit` | `Flesh` at the confirmed point, volume `0.60`. Start on the same client update as the burst and optional stop. |
| `R + 0 ms`, `Block` or `Armored` | `Clash` at the point, volume `0.45`. For a guard or stance break with no higher-priority cue in the same contact, use `Clash` at `0.60`. |
| `R + 0 ms`, `DeflectSpark` | `Clash` at `0.62` with `ParryBass` at `0.28`, once at the same point. |
| Whiff, evade, feint, and recovery | No contact sound. A feint before release has no whoosh. A late or unavailable cosmetic cue can be skipped. |

Use the repo’s existing texture and audio keys. Check permission, preload behavior and actual audible onset in Studio. [PresentationAssets](../../../src/shared/PresentationAssets.luau) · [SpatialAudio.at](../../../src/client/Controllers/SpatialAudio.luau#L77)

### Cleanup ownership

| Owner | Lifetime and teardown |
| --- | --- |
| `FighterAnimations` | Owns the track. Any prototype marker connection and release flag belong to the active occurrence. Disconnect on replacement, feint, interruption, track end, actor removal or controller destroy. Drop skipped releases after late seating. Use `Animator:LoadAnimation()` through the existing owner and supported task APIs for any delayed work. |
| `WeaponTrails` | Owns `AsuraStrikeArcs`, each carrier, its attachments and beams. Finish completed, cancelled, replaced, streamed-out, and out-of-range occurrences once. After the last sample, let the 150 ms fade finish and use the existing `finish()` 200 ms Debris bound. `Destroy()` takes the folder and clears its maps. The current removal loop drops `Generic[id]` without finishing that carrier, leaves `Ribbons[id]`, and skips out-of-range actors before finish. If an actor streams out or crosses 80 studs mid-trace, a carrier can survive until controller teardown. Exercise and close those paths in the prototype. |
| `CombatVfx` | Owns the anchored contact carrier and emitter under `AsuraFeel`. Debris destroys the carrier and emitter at `R + 200 ms`. If using the optional local contrast, make it a child of the same carrier and cancel its tween on early cleanup. Approved one-shots have no per-frame emitter work. `Vfx.Destroy()` clears the folder contents and effect tables. |
| `GameFeelController` and `CombatFeedback` | Own cue dedupe and camera/stop gating. Keep occurrence entries bounded to one second, prune from `Update()`, and clear on actor removal and controller teardown. Subscribe through `WorldStateController.OnEntityRemoved()` for early cleanup, disconnect on `Destroy()`, and guard any scheduled callback against a dead owner, a replaced occurrence, or a missing model. `PlaybackScale` expires a request on `of()`. `Feedback.Destroy()` clears `HitStop` requests. The owner computes the current playback rate every update. |
| `SpatialAudio` | Owns each non-looped `Sound` and `AsuraAudioSource`. Release on `Ended`, eviction, destruction or the existing 12 s failed-load bound. On early swing teardown, destroy any outstanding release sound handle still owned by that occurrence so the pool can release its carrier. Confirmed impact one-shots can decay at the world point after a fighter streams out. `Audio.destroy()` releases remaining voices at shutdown. |

Keep visual carriers client-side, anchored, noncolliding, nonqueryable, and non-touching. Use `task.delay` or `SkillKit.after()` for bounded work if needed, with cancellation and occurrence checks. The server owns eligibility, movement, hit results, and damage. [WeaponTrails cleanup](../../../src/client/Controllers/WeaponTrails.luau#L201) · [SpatialAudio](../../../src/client/Controllers/SpatialAudio.luau) · [SkillKit](../../../src/client/Controllers/SkillKit.luau#L11)

### Test plan

- **Static and local regression.** Verify the existing `19 / 3 / 19` timing and cancel frame 33 with `work/bin/luau/luau tools/animation/jian/timing.luau`. For a future implementation, run `bash tools/verify_all.sh` and focus on contact, timing, and audiovisual fixtures (`tools/test_combat_contact.luau`, `tools/test_stage2_timing.luau`, `tools/test_audiovisual.py`). Check the new optional metadata through packing and decode, one release per occurrence, one primary hit cue per pair, retention of callouts, absence of lights/full-screen FX on all tagged branches, and stale-actor cleanup. A local pass says nothing about rendered playback or audio.
- **Windows Studio, single client.** Record at 60 fps with and without `AsuraDebugReach`. Compare overhead silhouette, commit, contact point, tip samples and recovery with the baseline. Record whiff, confirmed hit, counter, block, deflect, armoured hit, evade, feint, lethal hit, and hit plus bleed or stance break. Check marker or fallback on first load, unloaded assets, a cancel, and the next heavy. Verify the stop is about 40 ms to within a rendered frame, with the server recovery still at 683.3 ms. Repeat 50 swings and 10 respawns or encounter resets. Check active carrier and callback counts after 250 ms of quiet and check `SpatialAudio.stats()` after sounds end or the 12 s bound. Include a respawn mid-lunge and stream-out or range exit mid-trace.
- **Windows Studio, two clients.** Record attacker and defender under normal transport and one simulated latency setting, logging sweep tick, event receipt, clip time and cue time. Include a deferred deflect or evade, traded hits, and a late result after the next action has started. Expect one authoritative outcome per defender, no wrong-action stop, and once-only presentation when the event contains several related publications. Confirm the spectator sees the spatial cues without inheriting camera motion.
- **Device profiling and accessibility.** On a target phone and Windows, record comparable baseline and prototype runs with the same camera distance, encounter, lighting, graphics setting, and nearby fighters. Record CPU/GPU frame time, peak active FX instances, and audio voice count. Inspect clips at low quality, close camera, and grayscale with default and reduced settings. Include several simultaneous contacts and concurrent environment effects in the luminance capture review in §4. Record static review, local regression, single-client Play, multiplayer and device evidence independently. After successful Play verification of a future implementation, use File > Save to Roblox on the shared Development place according to the repo workflow.

## 4. Photosensitivity

Target zero flashes and zero strobes. Use zero full-screen white frames, blackout cut-ins, Lighting pulses, saturated-red transitions, repeated highlight sweeps, or transient lights. Use the 40 ms action-layer hit-stop, the brief camera nudge, a dark local contrast stroke, and the one-shot particle burst. Reduced motion or reduced flashes omits the nudge. Reduced flashes also omits the optional contrast stroke. Gameplay still reads through the action pose, tapered trace, and sound.

Measure the camera nudge at a maximum rendered offset of **0.05 stud** and **0.25° roll**, with **0° FOV change**, and return it to rest within **150 ms**. Measure the optional contact stroke and particle cluster at maximum camera proximity. Keep the combined changed region under **2% of the viewport** and the effect-attributable per-pixel relative luminance change at **`|ΔY| ≤ 0.05`** in paired captures. Fade smoothly with a single envelope. Allow at most one discretionary contact adornment per client in any rolling **1,000 ms** across this prototype’s visible swings. That budgets two planned luminance transitions, with a review ceiling of **three effect-attributable rapid luminance transitions in any rolling second** across the assembled shot. Check the blade trace and overlapping effects in the capture too. Reduce opacity or suppress the discretionary layer if a close or stacked shot exceeds a limit. These are project acceptance limits. The W3C reference counts a flash as two opposing transitions and also considers luminance, red and area. [W3C WCAG 2.2, Three Flashes or Below Threshold](https://www.w3.org/WAI/WCAG22/Understanding/three-flashes-or-below-threshold.html)

| Existing code | Static check against the prototype limits |
| --- | --- |
| `Screen.grade()` and `Screen.pulse()`, `ImpactFrame.luau` lines 28–48 | `grade()` parents a `ColorCorrectionEffect` to `Lighting`. `pulse()` snaps brightness, contrast, saturation and tint, then resets or tweens back. It has no amplitude, area, rate, or overlap budget. Reduced flashes scale brightness and contrast to 35% through `EffectsPreference.flash()` and leave the saturation and tint assignments direct. A repeated caller can produce a global luminance sequence. |
| `Screen.settle()`, lines 50–55 | Tweens a supplied grade and leaves it there. Only brightness is scaled for reduced flashes. A short strong contrast or tint change can still affect the whole viewport. |
| `Screen.frame()`, lines 88–139 | Creates a `ScreenGui` with an opaque full-viewport background, large discs, two silhouette layers and 48 radial lines that are regenerated on a nominal 30 Hz loop. `CelestialNegative.Back` is white. Reduced flashes halve display time and keep the full background and palette. The parent trove and timed destroy bound lifetime. They do not bound luminance or rapid pattern changes. |
| Adjacent combat and skill FX | `CombatVfx.burst()` creates a 10-stud PointLight at brightness `3` at default settings (`1.05` with reduced flashes) and fades it over 100 ms on non-blood contacts. Deflect currently also calls the bright `ring()`. `SkillFx.flash()` adds a bright sphere and light. Exclude these stock paths from every tagged Jian heavy outcome, including related secondary events. |

This is a static code assessment. The current screen paths fail the design limits by construction, even with reduced flashes on. Record paired captures of the prototype, including near-camera metal contact and overlapping cues in the brightest and darkest arenas, to check rendered luminance and transition counts. [ImpactFrame](../../../src/client/Controllers/ImpactFrame.luau) · [EffectsPreference](../../../src/shared/EffectsPreference.luau#L21) · [CombatVfx](../../../src/client/Controllers/CombatVfx.luau#L107) · [SkillFx](../../../src/client/Controllers/SkillFx.luau#L115)

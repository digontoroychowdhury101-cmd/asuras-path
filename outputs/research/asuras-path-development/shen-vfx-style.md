# Grandmaster Shen VFX Style Guide and Research

Research date: 2 December 2026. Scope: read-only research for Grandmaster Shen's visual effects and matching sound design. No code, model, place or asset file was changed.

Citation style: `path:line` marks verified repo facts; URLs mark web reading; **Recommendation** and **Proposal** mark design choices. Every recommendation obeys the project's photosensitivity cap (`|ΔY| ≤ 0.05`, eased ramps `≥ 0.35 s`, no full-screen white or red flashes), sourcing rules (CC0, CC-BY, MIT, our own art, and ElevenLabs SFX only), and leaves the Shen barrier and lake state machine untouched.

---

## 1. Current State: Game Tone, Shen, and Existing VFX/SFX

### 1.1 Game Tone and Shen's Role in Canon
- **Grimdark wuxia/xianxia baseline:** The story pass sets Asura's Path in a flat, restrained register ("Voice them flat and low. Nobody shouts", `outputs/research/asuras-path-development/story-grimdark.md:9`). Bellwood is the monastic order's home (`story-grimdark.md:49`), built around bells, bowls, vows, and melted bell-bronze ore (`story.md:17, 99`).
- **Who Shen is:** Canon names him `GrandmasterShen`, title `"Grandmaster Shen, the Fallen Abbot"` (`src/shared/WorldDefinitions.luau:531-533`). He "devoured his disciples and shattered the celestial pillars" (`story.md:10`, citing `src/shared/NarrativeCatalog.luau:10`). The grimdark pass proposes displaying him as `"Shen, Master of the Seventh Table"` while keeping the persistent id `GrandmasterShen` (`story-grimdark.md:5, 35`).
- **Two distinct forms:**
  - **Phase 1 (`Disciplined Master`):** Carries the guandao (`src/shared/WorldDefinitions.luau:543-544`), scale `1.3` (`src/shared/BossRoster.luau:65`), high deflect chance (`0.75`, `WorldDefinitions.luau:563`). Current palette is pale steel/jade-grey and muted wood (`src/shared/ShenPresentationData.luau:38, 41-42`).
  - **Phase 2 (`Demonic Chimera`):** Triggers at 50% HP or deathblow (`WorldDefinitions.luau:585-586`) with a `2.4 s` transition (`Reveal = 0.9 s`, shockwave windup `1.6 s`, radius `22`, `WorldDefinitions.luau:615-617`). Same guandao silhouette with aggressive cloth and crimson-black corruption (`ShenPresentationData.luau:39`).
- **The arena (Bellwood Lake):** Shen no longer fights behind the retired Ash Colosseum summit gate; the summit barrier stays as scenery data (`Overworld.Barrier`, `src/shared/Overworld.luau:226-244`), and the live fight runs on the Bellwood lake in front of the colossal temple stair (`Overworld.shenLake()`, `src/shared/Overworld.luau:248-275`; `Overworld.luau:1695-1702`).
  - Footprint: `180 × 170` studs, `100` studs tall, standing `0.4` studs above the water surface on an invisible walkable floor (`src/shared/LandmarkLayout.luau:188`; `src/server/Services/BossArenas.luau:78-85`).
  - Perimeter barrier: four `ForceField` parts named `"StormPerimeter"` in cool mist-grey `(176, 196, 206)`, `Transparency = 0.45` when sealed and `1` when open (`src/server/Services/BossArenas.luau:45-51, 87-98`).
  - Lighting: Bellwood fights use `"Combat:Forest"` in Phase 1 (humid daylight fill `rgb(86, 100, 78)`, outdoor `rgb(130, 146, 118)`, `CB_Bloom` intensity `0.15` threshold `2.2`) and `"Unbound:Forest"` in Phase 2 (luminance-preserving crimson shift plus night skybox, `src/shared/EnvironmentProfiles.luau:80-93, 105, 142-156`). Note: `Bellwood` exploration cavern lighting (`Cavern`) turns `GlobalShadows` off and uses teal shadows with warm amber key (`EnvironmentProfiles.luau:441-470`). Because `perf-baseline.md:93-95` measured **0.92–0.94 GB of texture memory** at the Bellwood exit reveal, Shen's VFX must stay light on texture memory (reusing compact grayscale maps tinted by `ColorSequence`).
  - Lake state machine (`src/shared/ShenLakeRules.luau:12-44`): `Dormant` → `Summoning` (when the Abbot's prayer-bead relic is lifted in the temple's upper hall, `src/server/Services/WorldService.luau:919-938`) → `Stilled` (after `SummonSeconds = 9`, `CrackAt = 2.2`, `WindAt = 3.0`, `ShenLakeRules.luau:15-17`) → `Fight`. `Arenas.still()` toggles `CanCollide` and `CanQuery` on the `GrandmasterShenStillwater` slab (`BossArenas.luau:38-44, 82`). **All of this server state and barrier behaviour is off-limits to VFX changes.**

### 1.2 Complete Shen Attack List (Authoritative Server Data)
Defined in `src/shared/BossAttackCatalog.luau:16-32`, with authored clip contact times in `src/shared/BossAnimationRules.luau:64-70`:

| Phase | Move ID (`DisplayName`) | Kind & Unblockable | Windup / Contacts (s) | Geometry & Mechanics | Source |
|---|---|---|---|---|---|
| P1 | `FlowingJian` ("Flowing Glaive") | `PerilousCut` (unblockable, deflectable) | `0.8` / `{0.8, 1.45, 2.1, 2.75}` | 4 lunging cuts, `Interval = 0.65 s`, `Radius = 18`, `Arc = 150°` | `BossAttackCatalog.luau:18`, `BossAnimationRules.luau:65` |
| P1 | `HesitantMoon` ("Hesitant Moon") | `PerilousCut` (unblockable) | `1.3` / `{1.3}` | Delayed hanging lunge cut, `Radius = 14`, `Arc = 140°` | `BossAttackCatalog.luau:20`, `BossAnimationRules.luau:65` |
| P1 | `WheelOfHeaven` ("Wheel of Heaven") | `PerilousCut` (unblockable) | `1.35` / `{1.35, 1.73}` | Double cut (`Pulses = {0, 0.38}`), `Radius = 14`, `Arc = 170°` | `BossAttackCatalog.luau:21`, `BossAnimationRules.luau:65` |
| P1 | `PrayerBeads` ("Prayer Beads") | `Barrage` (blockable/deflectable) | `1.1` / `{1.1}` | `Count = 7` homing fan projectiles, `Speed = 34`, `Radius = 90`, `Rise = 5` | `BossAttackCatalog.luau:22`, `BossHazards.luau:13-30, 54-66` |
| P1 | `AbbotSweep` ("Abbot's Sweep") | `PerilousSweep` (unblockable) | `1.0` / `{1.0}` | Low sweeping perilous attack, `Radius = 16` | `BossAttackCatalog.luau:23`, `BossAnimationRules.luau:65` |
| P1 & P2 | `Guandao_L1..L3, Heavy, Running, Art` (`BossSwing`) | Ordinary weapon strikes | `0.15–0.383` (`LightLead = 0.25 s`) | Standard melee swings (`BossAnimationRules.luau:46, 68-69, 76`) | `BossAnimationRules.luau:46, 68-76` |
| P1→P2 | `BossPhase` (Transition) | Phase swap + `Shockwave` | `Duration = 2.4`, `Reveal = 0.9`, `Shockwave.Windup = 1.6` | Swap body at `0.9 s`; unblockable shockwave `Radius = 22` at `1.6 s` | `WorldDefinitions.luau:614-619` |
| P2 | `BloodWave` ("Blood Wave") | `Shockwave` (`Element = "Blood"`) | `1.1` / `{1.1}` | Expanding ring `Speed = 38`, `Radius = 90`, `Height = 7` | `BossAttackCatalog.luau:26`, `BossHazards.luau:83-88` |
| P2 | `GuandaoSkyfall` ("Guandao Skyfall") | `Leap` (`Motion = "Aerial"`) | `1.5` / `{1.5}` | Aerial leap slam, `Radius = 28`, `Speed = 45` | `BossAttackCatalog.luau:27`, `BossAnimationRules.luau:66` |
| P2 | `CrimsonEmbrace` ("Crimson Embrace") | `PerilousGrab` (`Motion = "Lunge"`) | `1.2` / `{1.2}` | Lunging claw grab, `Radius = 12` (never attaches to player) | `BossAttackCatalog.luau:29`, `BossAnimationRules.luau:66` |
| P2 | `RendingArc` ("Rending Arc") | `PerilousCut` (unblockable) | `0.9` / `{0.9, 1.32, 1.95}` | 3-pulse staggered cut (`Pulses = {0, 0.42, 1.05}`), `Radius = 14`, `Arc = 160°` | `BossAttackCatalog.luau:30`, `BossAnimationRules.luau:66` |
| P2 | `PhantomDrift` ("Phantom Drift") | `PerilousCut` (`Motion = "Lunge"`) | `1.0` / `{1.0}` | Fast lunging cut, `Radius = 15`, `Arc = 150°` | `BossAttackCatalog.luau:31`, `BossAnimationRules.luau:66` |

### 1.3 What Shen's VFX and SFX Are Right Now (Code Audit)

Routing: `src/client/Controllers/InterfaceController.luau:1229` sends every boss cue to `ShenPresentation.cue(cue, sourceEntity)` first; if it returns `false`, `BossEffects.cue(cue, self.State)` runs the generic fallback:
> `if not ShenPresentation.cue(cue, sourceEntity) then BossEffects.cue(cue, self.State) end -- his authored effect replaces the generic one for that cue` (`InterfaceController.luau:1229`).

Rig attachment points already read by `ShenPresentation.luau:43-48, 98, 140, 202`: `BladeTip`, `BladeBase`, `BeadHand`, `ChestCore`, and `HumanoidRootPart` (`Root`).

| System & File | What It Currently Draws / Plays | Gaps & Issues Found |
|---|---|---|
| **Shen Lake summoning & storm**<br>`src/client/Controllers/ShenLakeController.luau` | `Crack()` (`:170-204`) plays 3 stacked sounds (`FrostmereIceCrack`, `SunBoom`, `ShenLandImpact`, `:175`), triggers two camera impulses (`7` and `3.5`, `:184, 188`), and adds a full-screen `ColorCorrectionEffect` (`Brightness = Effects.flash(0.38)`, `TintColor = rgb(226, 236, 255)`, tweening out over `0.9 s`, `:192-198`).<br>`Gather()` (`:214-261`) spawns 3 `ParticleEmitter`s on a `156 × 1 × 156` disc (`GatherRadius = 78`, `:23, 223`): inward `Mist` (`Smoke` texture, `Rate = 26`), inward red `Leaves` (`Rate = 16`), and a rising `Column` (`Rate = 14`, `:228-245`), plus looping 3D/2D wind (`AshenStairWind` / `Wind`, `:247-258`). | **Photosensitivity breach:** `Crack()` snaps `ColorCorrectionEffect.Brightness` directly to `0.38` (or `0.133` with reduced flashes) with a `0 s` ramp-in (`:194-196`). `EffectsPreference.luau:25-26` caps `|ΔY| ≤ 0.05` and requires ramps `≥ 0.35 s`. Using `Effects.gradeAmplitude` (`EffectsPreference.luau:118-123`), `Brightness = 0.38` moves relative luminance by `~0.86`, over 17× the cap.<br>Storm particles use generic static smoke/leaf sprites with no water-surface ripple rings or bell resonance cues. |
| **Shen authored attack VFX**<br>`src/client/Controllers/ShenPresentation.luau`<br>`src/shared/ShenPresentationData.luau` | **Blade trails (`openTrail`, `:96-109`):** One untextured `Trail` between `BladeBase` and `BladeTip`, `Lifetime = 0.16`, `LightEmission = Comfort.flash(0.7)`.<br>**Prayer Beads (`gather`, `stepBeads`, `:118-154, 411-432`):** 7 solid `Wood` sphere parts (`0.42` studs) orbiting `BeadHand`, optional untextured jade `Trail` (`Lifetime = 0.14`), and a single expanding `Neon` cube (`bit`, `:426-427`) on hit.<br>**Cuts (`crescent`, `:157-177`):** 10 flat `Neon` rectangles fanned on the ground plus 5 `SmoothPlastic` cubes for dust.<br>**Skyfall (`crown`, `:179-198`):** 4–12 `Slate` wedges, 0–10 `Slate` cubes, and 1 expanding `Neon` cylinder ring.<br>**Phase 2 burst (`burst`, `:201-223`):** 1 expanding `Neon` ball, up to 12 `Fabric` rectangles, and 7 `Wood` balls.<br>**Blood Wave (`startWave`, `stepWaves`, `:228-272`):** 16–40 `Neon` block segments per layer (`1–2` layers) moved via `BulkMoveTo` at floor height (`0.55 / 0.3` studs), pale leading edge `(255, 186, 170)` and dark trailing band `(96, 8, 16)`.<br>**Crimson Embrace (`:390-401`):** 3 tiny `Neon` sticks at `BeadHand` for `0.2 s`. | **Zero `ParticleEmitter`s, zero flipbooks, zero textured `Beam`s, zero scrolling mesh shells.** Every effect except the two untextured `Trail`s is built from bare Roblox primitive Parts (`PartType.Block`, `Ball`, `Cylinder`). That reads as prototype greybox rather than finished combat art.<br>Good engineering to keep: single session owner (`sessions[model]`, `:22`), deterministic event queue (no stray `task.delay`, `:2-5, 282-288`), graphics tier scaling (`Data.Tiers`, `ShenPresentationData.luau:56-60`), and readable pale leading edge on Blood Wave (`:234-238`). |
| **Shen authored SFX**<br>`src/shared/ShenPresentationData.luau:15-34`<br>`tools/assets/build_shen_audio.py:1-6` | 16 uploaded cues (`ShenAirTear`, `ShenBeadClick`, `ShenBeadLaunch`, `ShenBowedMetal`, `ShenBreathIntake`, `ShenBronzeContact`, `ShenClothRustle`, `ShenFalter`, `ShenGrowlExhale`, `ShenJadeChime`, `ShenLandImpact`, `ShenLowSweep`, `ShenRoar`, `ShenScrape`, `ShenSteelAir`, `ShenTensionRise`) mapped in `src/shared/PresentationAssets.luau:18-21`. | All 16 layers were procedurally synthesized in `numpy` (`build_shen_audio.py:2`: "synthesized from scratch with numpy (no recordings, no third-party samples)"). They give clean timing hooks and priorities (`Priority 1–3`, `ShenPresentationData.luau:14`), but lack organic acoustic texture (real rosewood bead clacks, cast-bronze temple bells, water shear, silk whip, guttural roar). Replacing them with ElevenLabs SFX drops straight into the existing `PresentationAssets.Audio` keys. |
| **Generic boss fallbacks**<br>`src/client/Controllers/BossEffects.luau` | Runs whenever `ShenPresentation.cue()` returns `false` — which includes every `Telegraph` (`ShenPresentation.luau:403`: `return false -- the telegraph ring and warning stay generic on every tier`). Draws 32 expanding `Neon` block parts per `ring()` (`BossEffects.luau:20-28`). | Generic 32-part `Neon` rings have no texture, no ground-conforming decal/mesh ring, and no distinction between Shen's monastic Phase 1 and corrupted Phase 2 except colour. Also, `BossEffects.luau:72-79` schedules repeat waves with `task.delay` (now tracked in `pendingWaves`, `:9, 37-44`). |
| **Combat hit VFX**<br>`src/client/Controllers/CombatVfx.luau` | Shared hit system: `ring()` (`:33-61`, 20-beam shockwave + `GithubWind` BillboardGui on deflect), `burst()` (`:82-111`, `Ember`/`Blood` particles or bouncing neon shards + `PointLight` brightness `3` fading in `0.1 s`, `:105-109`), and `thrust()` (`:116-126`, the new photosensitivity-safe unlit Jian-heavy particle burst, `LightEmission = 0`, no light). | `burst()` still spawns a `PointLight` (`Brightness = Comfort.flash(3)`, 0.1 s tween) on non-blood impacts (`:105-109`) and `ring()` uses `LightEmission = 1` (`:55`). Shen's deflects and clashes hit this path unless routed or clamped. |
| **Spell VFX (reference for shared primitives)**<br>`src/client/Controllers/SpellVfx.luau`<br>`src/client/Controllers/QiVfx.luau` | `SpellVfx.luau` draws `Neon` cylinder `ring()` (`:21-26`), `Beam` (`:27-36`, `LightEmission = 1`), `Highlight` + `PointLight` on casting hand (`:68-70`). `QiVfx.luau` provides `Qi.seal()` (rotating `BillboardGui` with `Assets.Textures.Rune`, `:7-19`) and `Qi.tail()` (`Trail` using `Ribbon` + `Smoke` `ParticleEmitter`, `:20-36`). | Shows the repo's existing pattern for `Beam`, `Trail`, `BillboardGui`, and `Assets.Textures` (`PresentationAssets.luau:96-103`: 6 CC0 Effekseer textures + 12 project textures including `Ember`, `Smoke`, `Flame`, `Blood`, `Rune`, `Shockwave`, `Ribbon`, `Leaf`, `Ash`). Note `SpellVfx.luau:69` also uses a transient `PointLight` (`Brightness = 2`), which Shen effects must not copy. |
| **Player combat audio & VFX integration**<br>`outputs/research/asuras-path-development/vfx-animation.md` | Establishes the Jian heavy prototype (`vfx-animation.md:53-164`): unlit or low-emission tapered particles (`EffectEasing.new(10, -20)`), `|ΔY| ≤ 0.05`, viewport changed area `< 2%` for contact bursts, max 3 rapid luminance transitions per rolling second, zero `ImpactFrame` / `ColorCorrectionEffect` flashes. | Sets the exact safety and readability bar that Shen's boss VFX must match. |

---

## 2. Rnek

Study date: 3 December 2026. The creator confirmed the target artist: YouTube channel `@rnek4919` (`https://www.youtube.com/@rnek4919`) and ArtStation profile `https://www.artstation.com/rnek`. Both profiles belong to the same Unreal Engine VFX artist (`Unreal Realistic VFX Designer` on YouTube; `Unreal VFX Artist` on ArtStation).

### 2.1 What Could Be Opened

We fetched public text metadata (HTML, XML RSS, and JSON) only. No images, textures, flipbooks, meshes, or videos were downloaded or played.

**Opened in full (text metadata, HTTP 200):**
- YouTube channel `@rnek4919` (`https://www.youtube.com/@rnek4919`, channel ID `UCwXpbvEonkW6733P_VhwfUw`, joined 18 October 2013), About tab, Posts tab (0 community posts), Videos tab, and RSS feed (`https://www.youtube.com/feeds/videos.xml?channel_id=UCwXpbvEonkW6733P_VhwfUw`).
- All 24 owned YouTube watch pages on `@rnek4919` (titles, durations, publish dates, view counts, descriptions, chapter checks, caption checks, and comments on top uploads). Four music videos on the Playlists tab belong to other channels and are excluded.
- ArtStation profile HTML (`https://www.artstation.com/rnek`), resume HTML (`https://rnek.artstation.com/resume`), profile JSON (`https://www.artstation.com/users/rnek.json`), and project index JSON (`https://www.artstation.com/users/rnek/projects.json`, 10 public projects).

**Could not be opened or inspected:**
- Individual ArtStation artwork pages (`https://www.artstation.com/artwork/<id>`), per-project JSON endpoints (`/projects/<id>.json`), and `https://rnek.artstation.com` returned HTTP 403. Per-asset ArtStation captions beyond `projects.json` are therefore **unverified**.
- Video playback, frames, and still images were not viewed because this session has no video player and downloads no media. Every visual detail inside the clips is marked **unverified** below.

**YouTube uploads opened (24 owned videos, newest first):**

| Date | Title | Length | URL | Written Description |
|---|---|---:|---|---|
| 2026-11-30 | `OwnWork Water 06` | 18 s | `https://www.youtube.com/watch?v=-vuYa8nS0dE` | None |
| 2026-10-30 | `OwnWork Hammer 04 PPS` | 20 s | `https://www.youtube.com/watch?v=rfHZRoG-zDk` | None |
| 2026-09-28 | `Unreal_VFX FragGrenade_Explosion` | 6 s | `https://www.youtube.com/watch?v=Lu1o6hMw43w` | None |
| 2026-09-18 | `Unreal Engine VFX Portfolio_언리얼 엔진 VFX 포트폴리오` | 151 s | `https://www.youtube.com/watch?v=LvXAvcrSHf4` | `Unreal Engine Effect Porfolio_2026`, re-edited and re-uploaded; older reel made private |
| 2026-09-07 | `OwnWork Fire 08 PPS` | 19 s | `https://www.youtube.com/watch?v=fxzyqVwlHDM` | None |
| 2026-07-26 | `OwnWork SF 005 PPS` | 19 s | `https://www.youtube.com/watch?v=imnZ5PriqCs` | None |
| 2026-06-12 | `OwnWork IceWind 003 PPS` | 20 s | `https://www.youtube.com/watch?v=d_Ey8j6ebx0` | None |
| 2026-05-21 | `OwnWork Fighter 004 PPS` | 12 s | `https://www.youtube.com/watch?v=0ivoy2LmeAQ` | None |
| 2026-04-22 | `OwnWork Boss 3rd 03 PPS` | 35 s | `https://www.youtube.com/watch?v=QOvhwtvmM-8` | None |
| 2026-03-27 | `OwnWork Projectile 01` | 19 s | `https://www.youtube.com/watch?v=rgORjNsi1fY` | None |
| 2026-03-25 | `OwnWork Buff 001 06` | 21 s | `https://www.youtube.com/watch?v=oaHRV1jof4U` | None |
| 2025-08-07 | `SF_Beam` | 20 s | `https://www.youtube.com/watch?v=JfxZiJnnn1Y` | `UE5` |
| 2025-04-27 | `VFX Portpolio - HolyLight-ning` | 10 s | `https://www.youtube.com/watch?v=r6upK6j_4P8` | `라이트ㅡ닝` ("Lightning") |
| 2025-04-17 | `WaterSplash` | 8 s | `https://www.youtube.com/watch?v=pBWLdZRBmJo` | `VFX 포트폴리오` ("VFX Portfolio") |
| 2025-03-16 | `Boss 001` | 10 s | `https://www.youtube.com/watch?v=WYA5lQkA_w8` | None |
| 2024-11-17 | `Ice Arrow` | 12 s | `https://www.youtube.com/watch?v=CYKd4HSsYp8` | None |
| 2023-06-06 | `BlackHoleFX 습작` | 7 s | `https://www.youtube.com/watch?v=9OzKJ4FCc3E` | `5.1 나이아가라 습작입니다.` ("UE 5.1 Niagara study") |
| 2022-08-11 | `NukeTest - UE5 Niagara` | 19 s | `https://www.youtube.com/watch?v=jKFen6LqFKM` | `핵폭발 재현 / ShockWave 버그 때문에 렌더링 안됨` ("Nuke recreation; ShockWave failed to render due to a bug") |
| 2022-08-11 | `WorldScaning -UE5 Postprocess` | 18 s | `https://www.youtube.com/watch?v=9b1hQFTGw2o` | `에이펙스 블러드하운드 스캐닝 이펙트 재현 / 전혀 안 비슷함` ("Apex Bloodhound scan recreation; does not look similar") |
| 2022-07-30 | `Mini Project` | 23 s | `https://www.youtube.com/watch?v=AsZqvRnLoVA` | `Niagara VFX 연습` ("Niagara VFX practice") |

Four older 2022 uploads are school or first-month Unreal practice videos rather than combat VFX (`LiIExR3CKbs`, 63 s; `b-WWsv95z_I`, 66 s; `XbOVn0mHU48`, 87 s; `MdwIsVwgfzI`, 71 s).

**ArtStation projects opened via `projects.json` (10 public projects, all video or video-clip entries, zero still-image breakdowns):**
1. `Unreal Realistic Portfolio` (`https://www.artstation.com/artwork/31dgEJ`, 2026-08-06, video, description `"Unreal Realistic Portfolio"`)
2. `SF_Beam` (`https://www.artstation.com/artwork/mA4r3Z`, 2025-08-07, video)
3. `Arrow` (`https://www.artstation.com/artwork/nJeyaK`, 2025-06-27, video clip, `"UE5 VFX"`)
4. `VFX Portpolio - HolyLight-ning` (`https://www.artstation.com/artwork/1NOExq`, 2025-04-27, video)
5. `WaterSplash` (`https://www.artstation.com/artwork/5WoVA8`, 2025-04-17, video, `"VFX Portfolio"`)
6. `FlameSword` (`https://www.artstation.com/artwork/a083YL`, 2025-04-03, video clip)
7. `Boss_001` (`https://www.artstation.com/artwork/YGzR4X`, 2025-03-16, video)
8. `FlameFighter` (`https://www.artstation.com/artwork/L48RZK`, 2024-12-18, video clip, `"UE 5.4"`)
9. `Ice Arrow` (`https://www.artstation.com/artwork/5WK8lw`, 2024-11-16, video)
10. `BlackHole FX` (`https://www.artstation.com/artwork/blJw4r`, 2023-06-06, video clip, 2 assets, `"Study Works / Unreal 5.1 Niagara"`)

### 2.2 Findings

- **Shape language:** Project titles show Rnek builds realistic Unreal Engine 5 combat effects across six recurring shape families: melee weapon arcs and slams (`FlameSword`, `OwnWork Hammer 04 PPS`, `OwnWork Fighter 004 PPS`, `FlameFighter`, `Boss 001`, `OwnWork Boss 3rd 03 PPS`), directional beams (`SF_Beam`, `OwnWork SF 005 PPS`), flying projectiles (`Ice Arrow`, `Arrow`, `OwnWork Projectile 01`), water splashes (`WaterSplash`, `OwnWork Water 06`), radial shockwaves and blasts (`NukeTest`, `FragGrenade_Explosion`, `BlackHole FX`), and character auras or ground/world scans (`OwnWork Buff 001 06`, `WorldScaning`). Exact slash arc curvature, impact star geometry, ring thickness, beam cross-sections, and ground decal shapes inside the clips are **unverified** because frames were not viewed.
- **Colour ramps:** Titles and viewer comments indicate elemental domains (fire, water, ice/wind, holy lightning, sci-fi beam, black hole). Exact core, mid, and edge colours, fade curves, and HDR emissive strengths are **unverified**. Because the channel focuses on `"Unreal Realistic VFX"`, bright emissive cores and camera bloom are common risks that Shen's kit must not imitate under our `|ΔY| <= 0.05` cap.
- **Timing:** Total clip durations are verified from YouTube metadata: single-effect studies run 6 s to 21 s (`FragGrenade_Explosion` 6 s, `BlackHoleFX` 7 s, `WaterSplash` 8 s, `Boss 001` and `HolyLight-ning` 10 s, `Ice Arrow` and `Fighter 004 PPS` 12 s, `Water 06` and `WorldScaning` 18 s, `Fire 08 PPS` / `SF 005 PPS` / `Projectile 01` / `NukeTest` 19 s, `Hammer 04 PPS` / `IceWind 003 PPS` / `SF_Beam` 20 s, `Buff 001 06` 21 s). The boss sequence (`OwnWork Boss 3rd 03 PPS`) runs 35 s, and the 2026 showreel runs 151 s. Internal anticipation, impact, and linger timings in frames or seconds are **unverified** and are not invented here.
- **Flipbooks:** Every ArtStation project has `icons.image = false` and publishes only video clips (`assets_count = 1` on nine projects, `2` on `BlackHole FX`). Rnek publishes no flipbook texture sheets or metadata. Frame counts, grid layouts, and looping modes inside the videos are **unverified**.
- **Mesh slashes and trails:** Sword, hammer, fighter, boss, arrow, and water titles correspond to weapon trails, mesh slash arcs, and splash shells in UE5 Niagara, and a viewer comment on `OwnWork Hammer 04 PPS` (`rfHZRoG-zDk`) references a transforming hammer/cannon weapon. Exact mesh silhouettes, sweep angles, ribbon counts, and UV scroll speeds are **unverified**.
- **Layering:** One verified layering note comes directly from Rnek's `NukeTest` description: `"ShockWave 버그 때문에 렌더링 안됨"` (the ShockWave pass failed to render due to a bug), confirming that shockwaves are authored as a separate layer from the main explosion. Six 2026 clips also append `PPS` (`Boss 3rd 03 PPS`, `Fighter 004 PPS`, `IceWind 003 PPS`, `SF 005 PPS`, `Fire 08 PPS`, `Hammer 04 PPS`), and `WorldScaning` explicitly names `UE5 Postprocess`. What `PPS` stands for in Rnek's personal naming (likely post-process pass or portfolio sequence) is **unverified**. Exact layer counts and draw order per effect are **unverified**.
- **Breakdown and process text:** Rnek writes almost no process text. Across 24 YouTube videos and 10 ArtStation posts, there are zero YouTube chapters, zero captions, zero shader breakdowns, and zero creator technical replies in the fetched comments. Verified written text is limited to engine tags (`Unreal Engine`, `Unreal 5.1 Niagara`, `UE 5.4`, `UE5`), the 2026 portfolio re-edit notice, the `NukeTest` ShockWave render bug note, the `WorldScaning` Apex Bloodhound study note, and a 2022 practice note (`작업일 : 2일`, two days of work).

### 2.3 Roblox Techniques and Fit for Grandmaster Shen

Because Rnek's frame-level details remain **unverified**, the techniques below adapt the verified effect families in Rnek's portfolio (boss melee arcs, hammer/polearm slams, water splashes, projectiles, shockwave rings, and character auras) into native Roblox instances shaped strictly for Shen's motifs: cast bronze bells, cold censers, drifting incense, ash, and stillwater.

1. **`ParticleEmitter` flipbooks (incense, ash puffs, and water shear)**
   - **Properties:** Use `FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4` on compact `512x512` grayscale PNG sheets tinted with `ColorSequence`. Avoid `Grid8x8` across multiple sheets so Shen stays inside the 4 MB texture RAM cap on top of Bellwood's `0.92 to 0.94 GB` baseline (`perf-baseline.md:93-95`).
   - **Playback modes:** Set `FlipbookMode = Enum.ParticleFlipbookMode.OneShot` for impact ash bursts, bead-hit incense puffs, and water-shear splashes (the 16 frames map automatically across each particle's `Lifetime`, so `FlipbookFramerate` is not used). Set `FlipbookMode = Enum.ParticleFlipbookMode.Loop`, `FlipbookFramerate = NumberRange.new(12, 18)`, and `FlipbookStartRandom = true` for lingering cold-censer smoke and lake mist so particles never cycle in lockstep.
   - **Luminance control:** Keep `LightEmission = 0` on ash, incense, smoke, and water spray, and `LightEmission <= 0.20` on bronze or jade flecks.
   - **Fit for Shen:** Strong fit for rising cold-censer incense, dry ash kicked off cracked bronze, and lake spray rings (`WaterSplash` / `OwnWork Water 06` category adapted to dark foam and ash). Reject dense additive fireballs and frag blasts (`FragGrenade_Explosion`, `OwnWork Fire 08 PPS`, `NukeTest`), which clash with a cold, fallen monastery.

2. **`Beam` and `Trail` (blade arcs, low sweeps, bead cords, and wakes)**
   - **`Beam` setup:** Anchor two or three world `Attachment`s at the server hitbox radius and arc (`140°` to `170°`), bend with `CurveSize0` and `CurveSize1`, and scroll a tapered brush or ink-vein mask using `TextureMode = Enum.TextureMode.Wrap` (or `Stretch`), `TextureLength = 1.5..3.0`, and `TextureSpeed = 2.0..3.5`. Taper `Width0` and `Width1` toward the tail, or tween both widths to `0` over `>= 0.35 s`. Drive colour with a 3-stop `ColorSequence` (pale steel-mist `#E2EAE8` or bone-rose `#FFBAAA` leading edge -> weathered bronze `#BE9E5C` / jade-steel `#6E948A` / venous crimson `#D82C28` body -> dark slate `#2E3A38` or ash-ink `#221618` tail) and a 4-point `Transparency` `NumberSequence` (`0.75` head -> `0.20` crest -> `0.45` mid -> `1.0` tail). Cap `LightEmission <= 0.25` (multiplied by `EffectsPreference.flash()`).
   - **`Trail` setup:** Span `BladeBase` to `BladeTip` (`ShenPresentation.luau:98-108`) with `Lifetime = 0.14..0.18 s`, `MinLength = 0.05`, `FaceCamera = false`, `WidthScale = NumberSequence.new(1, 0.20)`, `Transparency = NumberSequence.new(0.40, 1)`, and `LightEmission <= 0.25` (lowering the current `0.7` in `ShenPresentation.luau:105`). In Phase 2, add a second unlit (`LightEmission = 0`) dark ash-ink `Trail` offset slightly behind the blade so value contrast carries the silhouette instead of glow.
   - **Fit for Shen:** Strong fit for guandao arcs, ankle-high water-shear sweeps, taut prayer-bead qi cords, and censer smoke ribbons. Reject continuous sci-fi laser beams (`SF_Beam`, `OwnWork SF 005 PPS`) and bright jagged lightning (`HolyLight-ning`), which break monastic tone and risk strobing.

3. **`MeshPart` slash shells with a scrolling texture (cracked bronze rings and heavy arcs)**
   - **Roblox API constraint:** Unlike Unreal Materials, Roblox `MeshPart` and `SurfaceAppearance` have no built-in UV panner property. Use two reliable patterns instead:
     - **Flat floor rings and bell seals (`ShenFlatRingMesh`, ~96 tris):** Parent a `Texture` (`Face = Enum.NormalId.Top`) to the flat mesh and step `OffsetStudsU` / `OffsetStudsV` inside `ShenPresentation.luau`'s `Heartbeat` loop while tweening `Transparency` out over `>= 0.35 s`.
     - **Curved 3D slash arcs and splash crowns (`ShenCrescentMesh` ~120 tris, `ShenSplashCrownMesh` ~240 tris):** Author a UV-mapped brush or cracked-bronze alpha mask on the mesh, rotate the `MeshPart` around its pivot axis to sweep the streak along the hitbox arc while tweening `Size` and `Transparency` (`>= 0.35 s` fade), and pair it with a curved `Beam` (`TextureSpeed > 0`) when extra motion along the rim is needed.
   - **Ownership:** Set `Anchored = true`, `CanCollide = false`, `CanQuery = false`, `CanTouch = false`, and `CastShadow = false` on every shell inside `workspace.CurrentCamera.ShenFx`, cleaned up by `Debris:AddItem()`.
   - **Fit for Shen:** Strong fit for concentric cast-bronze bell-seal telegraphs, delayed crescent cuts (`HesitantMoon`, `WheelOfHeaven`, `RendingArc` finisher), and `GuandaoSkyfall` water-and-ash crowns. Reject screen-space post-process passes (`WorldScaning` and any `PPS` screen flash or distortion) and tall opaque domes that hide player footing.

4. **A light at a hit, eased, never a flash (photosensitivity gate)**
   - **Hard cap:** Never copy fast hit-flash `PointLight`s (`CombatVfx.luau:105-109`, `Brightness = 3` for `0.10 s`; `SpellVfx.luau:69`, `Brightness = 2`). Snapping a light on for `0.10 s` breaks `EffectsPreference.MinRamp = 0.35 s` (`src/shared/EffectsPreference.luau:28`) and spikes relative luminance.
   - **Safe eased light pattern (heavy strikes only):** If a hit light is used on slow, single-hit impacts (`GuandaoSkyfall`, `BossPhase` shockwave, or `HesitantMoon`), spawn one anchored `Attachment` with a `PointLight` set to warm tarnished bronze `#BE9E5C` (Phase 1) or muted censer-amber `#C98A3E` (Phase 2), `Shadows = false`, `Range = 8..12` studs, and `Brightness` starting at `0`. Tween `Brightness` up with `Enum.EasingStyle.Sine` (`InOut`) over `>= 0.35 s` to at most `0.35` (`0` on `Low` tier and under `ReducedFlashes`), then tween back to `0` over `>= 0.45 s`. Allow at most one active hit light at a time, and never trigger hit lights on multi-hit strings (`FlowingJian`, `RendingArc`, `BossSwing`, `PrayerBeads`).
   - **Verification rule:** Pixel luminance delta (`|ΔY| <= 0.05`) near the camera is **unverified** until checked in 60 fps Studio captures. If close-range capture exceeds `0.05`, drop the `PointLight` completely and rely on bronze surface rim tint and ash/incense contrast.
   - **Fit for Shen:** A slow, dim bronze glow fits a struck temple bell or cold censer warming briefly on heavy impact. Quick white or red hit-flash lights do not fit Shen and are out.

5. **Phone performance budget per effect**

   Budgets align with `ShenPresentationData.Tiers` (`src/shared/ShenPresentationData.luau:56-60`), where `Low` covers phones (saved quality 1 to 3) and `ReducedEffects`. Every warning ring, primary blade trail, and `BloodWave` front edge stays visible on `Low`.

   | Effect Category | Live Particles (`High / Mid / Phone-Low`) | Active `Beam` + `Trail` (`High / Mid / Phone-Low`) | VFX `MeshPart`s (`High / Mid / Phone-Low`) | Eased `PointLight` (`High / Mid / Phone-Low`) |
   |---|---:|---:|---:|---:|
   | Ordinary melee swing (`BossSwing`) | `6 / 4 / 0` | `2 / 2 / 1` | `0 / 0 / 0` | `0 / 0 / 0` |
   | Cut / lunge (`FlowingJian`, `HesitantMoon`, `WheelOfHeaven`, `RendingArc`, `PhantomDrift`) | `14 / 9 / 4` | `3 / 3 / 2` | `1 / 1 / 0` | `0 / 0 / 0` |
   | Projectile barrage (`PrayerBeads`, 7 beads) | `24 / 16 / 10` | `13 / 13 / 3` | `7 / 7 / 7` (instanced bead) | `0 / 0 / 0` |
   | Low sweep or grab (`AbbotSweep`, `CrimsonEmbrace`) | `18 / 12 / 4` | `5 / 4 / 3` | `1 / 1 / 1` | `0 / 0 / 0` |
   | Heavy slam, wave, or phase shift (`BloodWave`, `GuandaoSkyfall`, `BossPhase`) | `20 / 12 / 5` | `24 / 20 / 12` (or `1` ring mesh) | `2 / 2 / 1` (`<= 240` tris each) | `1 / 1 / 0` (eased, `Shadows = false`) |

   **Global phone ceiling at peak overlap** (active wave + melee swing + lake mist): at most `60` live particles, `16` active `Beam`/`Trail` instances, `4` VFX `MeshPart`s, `0` shadow-casting VFX lights, and `<= 4 MB` added VFX texture RAM.

### 2.4 Recommended Changes to Sections 4 and 6

Do not apply these yet; fold them into Sections 4 and 6 on the next doc pass before implementation:
1. **Expand Section 4.1 and 4.2 with cold censers and ash:** Pair the existing bell-bronze and stillwater motifs with cold-censer incense wisps (Phase 1) and dry ash / cracked smoldering bronze (Phase 2) so Shen reads as a fallen monastic abbot rather than generic red blood magic.
2. **Fix the UV-scroll note in Sections 4.4 and 6.2:** Replace `"scrolling UV offset"` on `ShenCrescentMesh` and `ShenSplashCrownMesh` with pivot-rotated `MeshPart` + paired `Beam` (`TextureSpeed`), and restrict `Texture` `OffsetStudsU/V` scrolling to flat floor rings (`ShenFlatRingMesh`).
3. **Tighten `Trail.LightEmission` and optional hit-light policy in Section 4.3:** Note that `ShenPresentation.luau:105` currently sets `Trail.LightEmission = Comfort.flash(0.7)` and must drop to `<= 0.25`. Clarify that fast moves keep zero `PointLight`, while an optional eased bronze `PointLight` (`>= 0.35 s` up, `>= 0.45 s` down, `Brightness <= 0.35`, off on `Low` and `ReducedFlashes`) is allowed on `GuandaoSkyfall` or `BossPhase` only if Studio captures confirm `|ΔY| <= 0.05`.
4. **Add flipbook parameters and phone caps to Sections 4.3 and 6.1:** Record exact `Grid4x4` `OneShot` vs `Loop` (`12 to 18` fps, `FlipbookStartRandom = true`) settings on `ShenWaterSpray4x4` (reused with colour tint for both lake spray and censer incense/ash so texture count stays at 6), and add the phone ceiling (`<= 60` particles, `<= 16` beams/trails) beside the 4 MB texture RAM cap.
5. **Optional creator visual spot-check before Slice B:** If the creator plays `OwnWork Boss 3rd 03 PPS` (`QOvhwtvmM-8`), `OwnWork Hammer 04 PPS` (`rfHZRoG-zDk`), and `OwnWork Water 06` (`-vuYa8nS0dE`) in a browser, only timing curves and colour ramps need tuning; the 6-texture kit and `ShenPresentation.luau` architecture stay unchanged.

### 2.5 Licence Note (Inspiration Only)

Rnek's YouTube channel (`@rnek4919`) and ArtStation portfolio (`artstation.com/rnek`) carry no open licence (all rights reserved under default copyright). This study is for inspiration only. No images, textures, flipbooks, meshes, shaders, or videos were downloaded, and none may be downloaded or reused. Copy no specific effect, shape, or colour scheme one-to-one; build every Shen texture and mesh in-house or from verified CC0/MIT sources credited in `assets/CREDITS.md`, adapted to Shen's bells, incense, ash, cracked bronze, and cold censers.

---

## 3. Reference Showcases and Breakdowns

Evidence note: direct YouTube video playback and transcripts were not available in this session. Timestamps below come from verified creator chapter lists, `outputs/research/asuras-path-development/vfx-animation.md:9-15`, and published technical talks/guides. Where a game fight's frame-level particle detail was not directly inspected, it is marked **unverified** and paired with verifiable engine principles.

| # | Showcase / Talk | URL | Timestamps / Sections | Techniques to Take for Shen |
|---|---|---|---|---|
| 1 | **Simon Trümpler — *Stylized VFX in RiME 2.0 - Water Edition* (Unreal Fest 2018)** | `https://www.youtube.com/watch?v=ExD_p3hsV80` | `00:02:50` (Fire), `00:07:00` (Smoke), `00:13:05` (Water: cascades, ripples, scrolling meshes) | 1. **Scrolling panner textures on low-poly curved mesh shells** instead of dense particle clouds for water sheets and shockwaves (direct match for Bellwood Lake ripples and `BloodWave`).<br>2. **Silhouette-first stylized foam/smoke masks** using compact grayscale textures tinted in-engine, keeping texture memory low (vital because Bellwood already sits at `0.92–0.94 GB` texture memory, `perf-baseline.md:93-95`). |
| 2 | **Julian Love — *Technical Artist Bootcamp: The VFX of Diablo* (GDC 2013)** | `https://www.gdcvault.com/play/1017660/Technical-Artist-Bootcamp-The-VFX` | Full session (no public chapter timestamps; sections: Philosophy & Messaging, Avoiding Flipbooks, Shader / Alpha Blending) | 1. **Aggression-matched tempo:** slow, disciplined acceleration on Phase 1 monastic moves versus abrupt snap-acceleration on Phase 2 demonic moves.<br>2. **Avoid repetitive looping flipbooks on persistent hazards:** combine scrolling tiled `Beam`/`Trail` ribbons with short one-shot `Emit()` bursts so multi-hit combos (`FlowingJian`, `RendingArc`) never look rubber-stamped. |
| 3 | **Riot Games (Jin Yang et al.) — *League of Legends VFX Style Guide*** | `https://nexus.leagueoflegends.com/en-us/2017/10/dev-leagues-vfx-style-guide/` | Sections 1–6: Overview, Gameplay, Value, Color, Shapes, Timing | 1. **Value hierarchy over brightness:** separate primary lethal edges from secondary mist/dust by value contrast and crisp alpha masks rather than maxing emissive glow (keeps Shen readable under our `\|ΔY\| ≤ 0.05` cap).<br>2. **Shape language maps directly to hitboxes:** curved crescents for arcs (`HesitantMoon`, `WheelOfHeaven`), sharp wedges for narrow thrusts (`FlowingJian`), and clean perimeter bands for expanding AoEs (`BloodWave`). |
| 4 | **Twist VFX — *How to Make Slash VFX \| Roblox Studio*** | `https://www.youtube.com/watch?v=zlKdwujvP2A` | `00:13` (basic slash), `09:48` (beams), `26:02` (animation events), `35:36` (ground effects), `41:42` (impact highlight), `46:16` (debris), `52:12` (final sword effect) (`vfx-animation.md:9`) | 1. **Split every slash into independent Roblox layers:** curved `Beam` ribbon for the arc, separate ground-dust emitter at floor height, and a localized impact burst — never one monolithic neon part.<br>2. **Keep ground wake separate from weapon arc** so the player reads both blade height (`AbbotSweep` low vs. `GuandaoSkyfall` overhead) and arena footprint. |
| 5 | **Silme — *The Only Sword Slash Tutorial You Need (Roblox VFX)*** | `https://www.youtube.com/watch?v=yRX5AqUgE8A` | `00:16` (slash), `01:43` (hit effect), `03:22` (beam) (`vfx-animation.md:11`) | 1. **Author dedicated textures per role:** one tapered brush-stroke texture for blade trails/beams, one crisp directional burst sprite for impacts, and one soft ring mask for shockwaves.<br>2. **Short emitter lifetimes with sharp `Transparency` and `Size` decay** so multi-swing strings clear the viewport before the next telegraph starts. |
| 6 | **Develuper — *Make Your Animations 10x Better with Animation Events* (Roblox)** | `https://www.youtube.com/watch?v=d5GGIJJyMpg` | `00:38` (events), `01:19` (track priority), `02:15` (script detection), `02:52` (parameters), `03:26` (cueing sound, particles, debris), `05:01` (sword assembly) (`vfx-animation.md:15`) | 1. **Lock VFX and SFX to the exact authored beat** (in Shen's case, the deterministic server impact clock in `ShenPresentation.luau:77, 282-288` rather than stray `task.delay` timers).<br>2. **Cancel unreleased windup cues cleanly on stagger/deathblow** (`ShenPresentation.luau:312-321`) while letting already-released projectiles and waves finish on bounded timers. |
| 7 | **Tenkiei — *How to Beat the Tiger Vanguard - Black Myth: Wukong Boss Guide*** | `https://www.youtube.com/watch?v=Tkp7bietm_Q` | `00:00` (Tiger Vanguard move set), `05:32` (Full fight) | 1. **Fighting on shallow water/blood surfaces** (exact arena match for Bellwood Lake): ground wakes and shockwaves ride just above the water plane (`0.3–0.6` studs) with surface spray rings so the player never loses sight of feet or dodge timing.<br>2. **Delayed-hold slash contrast** (unverified frame-by-frame; general moveset pattern): holding the weapon charge still with subtle tension particles makes the sudden snap release of delayed moves (`HesitantMoon`, `CrimsonEmbrace`) unmistakable without screen flashes. |
| 8 | **FightinCowboy — *Sekiro: Shadows Die Twice - Git Gud Guide: Isshin, the Sword Saint*** | `https://www.youtube.com/watch?v=6x7jXMs7sHI` | Full guide (creator chapters not indexed; covers Phase 1 katana duel → Phase 2 polearm sweeps → Phase 3 storm escalation) | 1. **Phase-contrast silhouette escalation** (unverified frame-by-frame; general Sekiro design pattern): Phase 1 uses restrained steel/air-shear arcs that foreground the boss's posture; Phase 2 widens reach with sweeping polearm trails and heavier ground displacement.<br>2. **Unblockable danger reads through colour + sound + silhouette, not strobes:** a low-emission crimson/gold danger shape plus a distinct chime/breath cue separates `PerilousSweep`, `PerilousCut`, and `PerilousGrab` at a glance. |

### 3.1 Summary of What Fits Asura's Path (and What to Reject)
- **Take:** Low-emission layered `Beam` arcs, compact grayscale flipbooks tinted via `ColorSequence`, ground-hugging water/blood wakes (`0.3–0.6` studs high), and crisp anticipation-to-release silhouettes.
- **Reject:** Anime battlegrounds impact frames (`ColorCorrectionEffect` inversions, full-screen black/white flashes like `ImpactFrame.luau:88-139`), blinding `LightEmission = 1` particle stacks, and opaque waist-high shockwave walls that hide footing.

---

## 4. Shen VFX Style Guide

### 4.1 Core Visual Motifs
Every effect in Grandmaster Shen's kit draws from four grounded monastic-and-lake motifs tied directly to Bellwood canon (`story.md:17, 99`; `story-grimdark.md:49`):
1. **Prayer Beads (Rosewood & Weathered Jade):** Dark lacquered wood spheres orbiting `BeadHand`, joined by taut jade qi filaments before release and snapping into dry rosewood clacks on launch.
2. **Bell Resonance (Cast Bell-Bronze):** Standing concentric pressure rings and thin bronze-tinted halo arcs on perilous telegraphs and heavy impacts—echoing Bellwood's melted bell-bronze ore without sci-fi energy shields.
3. **Bellwood Stillwater (Lake Surface & Mist):** Every low cut, leap, and wave disturbs the stillwater plane (`0.3–0.6` studs above the lake floor) with sharp foam crescents, fine mist droplets, and expanding ripple shells.
4. **Corrupted Vows (Phase 2 Ink, Torn Linen & Oxblood):** Phase 2 keeps the same monastic geometry but cracks it open—pale bone-rose leading edges backed by dark ash-ink smoke and clotted oxblood wakes, shedding torn indigo/linen/gold monk cloth (`ShenPresentationData.luau:43`).

### 4.2 Palette (Hex Values)
Designed to sit cleanly inside `"Combat:Forest"` (Phase 1) and `"Unbound:Forest"` (Phase 2, `EnvironmentProfiles.luau:80-156`) while keeping luminance deltas within `|ΔY| ≤ 0.05`.

| Role | Phase 1: Disciplined Master | Phase 2: Demonic Chimera | Usage & Contrast Rule |
|---|---|---|---|
| **Primary Leading Edge** | `#E2EAE8` (Pale Steel-Mist, `rgb(226,234,232)`) | `#FFBAAA` (Pale Bone-Rose, `rgb(255,186,170)`) | Thin crisp hitbox edge on blade trails, crescents, and `BloodWave` front (`ShenPresentation.luau:238`). Stays readable against red Phase 2 lighting. |
| **Mid Body / Ribbon** | `#6E948A` (Weathered Jade-Steel, `rgb(110,148,138)`) | `#D82C28` (Venous Crimson, `rgb(216,44,40)`) | Main `Beam` / `Trail` fill; tempered saturation and low `LightEmission` (`≤ 0.30`). |
| **Dark Core / Backing** | `#2E3A38` (Deep Lake Slate) | `#221618` (Ash-Ink Shadow) & `#56060E` (Clotted Oxblood) | Opaque dark backing layer behind every Phase 2 slash and wave so contrast comes from dark-vs-light value separation instead of neon bloom. |
| **Peril & Bell Accent** | `#BE9E5C` (Weathered Bell-Bronze, `rgb(190,158,92)`) | `#C98A3E` (Cracked Temple Gold) | Thin concentric bell-seal ring on unblockable telegraphs and grab cues; never pure neon white or saturated strobe red. |
| **Prayer Bead & Qi** | `#3A2216` (Rosewood) + `#74C49E` (Pale Jade Halo) | `#3A2216` (Rosewood, shattered on reveal) | Physical bead material + restrained jade trail (`ShenPresentationData.luau:41-42`). |
| **Water Foam & Dust** | `#C4D0D6` (Lake Mist) / `#948876` (Silt Dust) | `#422C28` (Wet Ash) + cloth `#283060`, `#DAD0B6`, `#BE9E5C` | Unlit (`LightEmission = 0`, `LightInfluence = 1`) floor spray, ripples, and torn habit shreds. |

### 4.3 Readability & Build Rules
1. **Value contrast over glow:** Keep `ParticleEmitter.LightEmission` at `0` for water, smoke, ink, dust, and debris, and `≤ 0.25` for jade/crimson accents. Keep `Beam`/`Trail` `LightEmission` at `≤ 0.35` (`≤ 0.12` under `ReducedFlashes`). Spawn zero `PointLight` instances and zero `ColorCorrectionEffect` flashes.
2. **Silhouette maps 1:1 to hitbox:**
   - **Horizontal/diagonal cuts** (`FlowingJian`, `HesitantMoon`, `WheelOfHeaven`, `RendingArc`, `PhantomDrift`): curved horizontal `Beam` + scrolling mesh crescent matching the server `Arc` (`140°–170°`) and `Radius` (`14–18` studs).
   - **Low sweep** (`AbbotSweep`): ankle-height (`0.4–1.0` stud) water-shear ring and low mist skirt so the player reads a jumpable/evadable low sweep immediately.
   - **Expanding ring** (`BloodWave`, `BossPhase` shockwave): floor-hugging (`0.35–0.60` stud) scrolling band whose front edge matches `ShenPresentationData.waveRadius()` (`ShenPresentationData.luau:69-71`) to the stud. Never erect an opaque wall that hides player footing.
   - **Aerial slam** (`GuandaoSkyfall`): ground-level converging water ripple ring marking the `28`-stud blast zone during the `1.5 s` leap.
   - **Grab** (`CrimsonEmbrace`): inward-pulling dark ink threads converging on `BeadHand` plus three thin crimson claw ribbons on lunge (`Radius 12`).
3. **Graphics-tier parity (`Low` / `Mid` / `High`, `ShenPresentationData.luau:56-60`):** `Low` and `ReducedEffects` keep every primary blade `Trail`, crescent `Beam`, `BloodWave` leading band, telegraph ring, and physical prayer bead at 100% visibility. Only secondary droplet spray, mist puffs, debris chips, and cloth shreds scale down (`High: 100%`, `Mid: 65%`, `Low/Reduced: 30%` or off for grit).
4. **Attachment & ownership contract:** Anchor every emitter, `Beam`, and `Trail` to Shen's existing rig attachments (`BladeTip`, `BladeBase`, `BeadHand`, `ChestCore`, `HumanoidRootPart`; `ShenPresentation.luau:43-48`) or anchored, non-colliding, non-queryable world carriers inside `workspace.CurrentCamera.ShenFx`. Schedule every beat in `s.Events` (no stray `task.delay`), cancel unreleased windups in `cancelMove()` (`ShenPresentation.luau:312-321`), and cap every carrier with `Debris:AddItem()`.
5. **Memory cap:** Author all new masks as compact grayscale PNGs (`256×256` or `512×512`, `Grid4x4` for flipbooks) tinted via `ColorSequence` so Shen's entire VFX texture footprint stays under **4 MB** on top of Bellwood's existing `0.92–0.94 GB` baseline (`perf-baseline.md:93-95`).

### 4.4 Attack-by-Attack VFX & ElevenLabs SFX Specification

Times are relative to the authoritative server impact clock (`t = 0` is contact; negative times are anticipation/windup before contact; positive times are dissipation). Particle counts are listed as **`High / Mid / Low`** per burst or per second.

#### 1. `FlowingJian` ("Flowing Glaive" — Phase 1, `PerilousCut`, 4 lunging cuts)
- **Authoritative timing (`BossAttackCatalog.luau:18`, `BossAnimationRules.luau:65`):** `Windup = 0.80 s`; 4 contacts at `{0.80, 1.45, 2.10, 2.75}` (`Interval = 0.65 s`), `Radius = 18`, `Arc = 150°`.
- **Anticipation (`-0.80 s` to `-0.12 s` on thrust 1; `-0.22 s` before thrusts 2–4):** `Attachment` on `BladeTip` draws 1 narrow inward-pulling air-shear `ParticleEmitter` (`Rate 14/9/4`, `Lifetime 0.22–0.30 s`, `#C4D0D6`, `LightEmission 0`). A low ground-conforming bronze bell-arc decal (`#BE9E5C`, `Transparency 0.68→0.45` eased over `0.40 s`) marks the `150°` sector.
- **Impact (`-0.12 s` to `+0.14 s` per cut):**
  - **Blade `Trail`** (`BladeBase`→`BladeTip`, `Lifetime 0.16 s`, tapered brush-stroke texture, `#E2EAE8→#6E948A`, `LightEmission 0.25`, `Transparency 0.35→1`).
  - **Crescent `Beam` pair** (two curved `Beam`s between 3 anchored world `Attachment`s at waist height, `CurveSize0/1` forming a `150°` arc of radius `16–18` studs, `TextureSpeed = 2.4`, `Lifetime 0.22 s`, `#E2EAE8` inner edge + `#6E948A` outer mist).
  - **Water-shear spray `ParticleEmitter`** along the arc floor (`Emit 12/8/4`, `Lifetime 0.28–0.42 s`, `Grid4x4` water-mist flipbook, `#C4D0D6`, `LightEmission 0`).
- **Dissipation (`+0.14 s` to `+0.48 s`):** Crescent `Beam` width and opacity tween to `0` over `0.35 s` (`QuadOut`); water mist drifts `2` studs upward and fades cleanly before the next `0.65 s` cut arrives.
- **ElevenLabs SFX prompts (slots: `ShenSteelAir`, `ShenBronzeContact`):**
  - *Windup/Cut (`ShenSteelAir`, 0.7 s):* `"Heavy Chinese guandao polearm slicing cold lake air, crisp whistling steel wind shear, dry silk sleeve snap, restrained dark wuxia combat sound, no reverb tail, mono"`
  - *Contact/Arc (`ShenBronzeContact`, 0.6 s):* `"Dull cast bronze blade ringing lightly against wet stone mist, brief metallic resonance with muted water spray hiss, grimdark martial arts, clean transient"`

#### 2. `HesitantMoon` ("Hesitant Moon" — Phase 1, `PerilousCut`, delayed hanging lunge)
- **Authoritative timing (`BossAttackCatalog.luau:20`, `BossAnimationRules.luau:65`):** `Windup = 1.30 s`; single delayed contact at `1.30 s`, `Radius = 14`, `Arc = 140°`.
- **Anticipation (`-1.30 s` to `-0.14 s`):** The long hang is the tell. At `-1.10 s`, spawn a slow-orbiting jade-steel tension ribbon (`Trail` on a dummy `Attachment` circling `BladeTip` at `1.2`-stud radius, `Lifetime 0.35 s`, `#6E948A`, `LightEmission 0.15`) and a converging water-ripple mesh ring under Shen's front foot (`Scale 6→1.5` studs over `0.95 s`, `Transparency 0.85→0.45`, `#C4D0D6`). At `-0.35 s`, a thin bronze bell-arc shimmer (`#BE9E5C`, eased over `0.35 s`) locks the `140°` direction right as he commits.
- **Impact (`-0.14 s` to `+0.20 s`):** Wide guandao `Trail` (`WidthScale 1→0.25`, `Lifetime 0.18 s`) + one **scrolling curved mesh shell** (`140°` low-poly crescent mesh, `~120` tris, scrolling ink-and-steel streak texture via UV offset / dual `Beam` fallback, `#E2EAE8` edge over `#2E3A38` shadow core, expands `6→14` studs in `0.20 s`) + `Emit(14/9/4)` fine water-droplet flipbook particles (`Lifetime 0.32–0.50 s`, `LightEmission 0`).
- **Dissipation (`+0.20 s` to `+0.60 s`):** Mesh crescent dissolves via transparency ramp (`0.2→1` over `0.38 s`); lingering stillwater ripple ring expands to `16` studs and fades.
- **ElevenLabs SFX prompt (new slot `ShenMoonHold`, pairs with `ShenSteelAir`):**
  - *Delayed Hold (`ShenMoonHold`, 1.1 s):* `"Slow taut bronze temple bell hum building softly underwater, subtle cold wind inhale holding still before a sudden sword draw, tense quiet martial arts anticipation"`

#### 3. `WheelOfHeaven` ("Wheel of Heaven" — Phase 1, `PerilousCut`, double cut)
- **Authoritative timing (`BossAttackCatalog.luau:21`, `BossAnimationRules.luau:65`):** `Windup = 1.35 s`; 2 contacts at `{1.35, 1.73}` (`Pulses = {0, 0.38}`), `Radius = 14`, `Arc = 170°`.
- **Anticipation (`-1.35 s` to `-0.14 s`):** Two stacked thin bronze wheel rings (flat `MeshPart` rings with Bellwood wheel notch alpha mask, `#BE9E5C`, counter-rotating slowly around `ChestCore` / floor plane, `Transparency 0.90→0.48` eased over `0.55 s`). Because the second cut lands `0.38 s` after the first, the inner ring holds visible until pulse 2 so the player visually reads "two cuts coming."
- **Impact (Pulse 1 at `0.00 s`, Pulse 2 at `+0.38 s`):**
  - Pulse 1: clockwise `170°` `Beam` slash arc (`#E2EAE8` / `#6E948A`, `TextureSpeed 3.0`, `0.24 s` life) + `Emit(10/6/3)` horizontal mist ribbons (`Lifetime 0.25–0.38 s`).
  - Pulse 2 (`+0.38 s`): counter-clockwise slightly wider `170°` crescent mesh shell (`Radius 14.5`, `#E2EAE8` edge with `#BE9E5C` bronze rim) + `Emit(12/8/4)` water spray (`Lifetime 0.30–0.45 s`).
- **Dissipation (`+0.55 s` to `+0.95 s`):** Both wheel rings expand outward `14→17` studs and fade over `0.40 s`.
- **ElevenLabs SFX prompt (new slot `ShenWheelDouble`):**
  - *Double Cut (`ShenWheelDouble`, 0.9 s):* `"Two rapid back-to-back heavy polearm blade slashes in mist, first a sharp whistling steel arc, second 0.38 seconds later heavier with low cast-bronze bell overtone, dry acoustic"`

#### 4. `PrayerBeads` ("Prayer Beads" — Phase 1, `Barrage`, 7 homing fan projectiles)
- **Authoritative timing (`BossAttackCatalog.luau:22`, `BossAnimationRules.luau:65`):** `Windup = 1.10 s`; launch at `1.10 s`, `Count = 7`, `Speed = 34`, `Radius = 90`, `Rise = 5`.
- **Anticipation (`-0.95 s` to `0.00 s`):** Seven sculpted rosewood bead `MeshPart`s (`0.46` studs diameter, `#3A2216`, low-poly carved sphere `~160` tris shared instanced mesh) emerge in a crescent arc around `BeadHand` (`ShenPresentation.luau:148-152`). Thin jade `Beam` filaments (`Width 0.08`, `#74C49E`, `LightEmission 0.25`, `TextureSpeed 1.5`) tether each bead to its neighbor. At each click beat (`-0.95 s`, `-0.60 s`, `-0.32 s`, `ShenPresentationData.luau:18-19`), a tiny `Emit(3/2/1)` jade-incense puff (`Lifetime 0.22 s`, `#74C49E`, `LightEmission 0.15`) pops off the rising arc so the player counts the three beats to launch.
- **Impact / Flight (`0.00 s` to hit or TTL):** Inter-bead `Beam`s snap; each flying bead switches on a textured tapered jade-ink `Trail` (`Lifetime 0.18 s`, `#74C49E→#2E3A38`, `LightEmission 0.20`, disabled only on `Low` where a crisp bead rim halo stays on). On hit (`d.state == "hit"`), spawn a single `ParticleEmitter` carrier (`Emit 10/6/3` `Grid4x4` jade-ink dissipation burst + `Emit 4/2/0` dark wood-splinter chips, `Lifetime 0.22–0.38 s`, `LightEmission 0.15`, **replacing** the expanding neon cube at `ShenPresentation.luau:426-427`).
- **Dissipation (`+0.20 s` to `+0.55 s` post-hit):** Incense curl rises `1.8` studs and fades cleanly; no screen light.
- **ElevenLabs SFX prompts (slots: `ShenBeadClick`, `ShenTensionRise`, `ShenBeadLaunch`, `ShenJadeChime`):**
  - *Gather Click (`ShenBeadClick`, 0.3 s):* `"Single crisp dry click of large carved rosewood Buddhist prayer beads knocking together in quiet air, woody acoustic transient, close mic"`
  - *Tension Rise (`ShenTensionRise`, 1.0 s):* `"Subtle vibrating jade chime and low monastic bronze bowl hum swelling gently over one second, quiet airy tension, dark wuxia"`
  - *Launch (`ShenBeadLaunch`, 0.7 s):* `"Seven heavy wooden prayer beads snapping off a taut cord and whipping forward through cold air in a rapid fan whoosh with faint jade ring"`
  - *Bead Impact (`ShenJadeChime`, 0.4 s):* `"Hard lacquered wood bead cracking against stone armor with a brief muted jade chime and soft puff of incense dust"`

#### 5. `AbbotSweep` ("Abbot's Sweep" — Phase 1, `PerilousSweep`, low sweep)
- **Authoritative timing (`BossAttackCatalog.luau:23`, `BossAnimationRules.luau:65`):** `Windup = 1.00 s`; contact at `1.00 s`, `Radius = 16`.
- **Anticipation (`-1.00 s` to `-0.14 s`):** Shen drops his center of mass; a floor-hugging (`Y = +0.35` studs) bronze-and-mist ring (`MeshPart` annulus, radius `16`, `Transparency 0.92→0.52` over `0.45 s`, `#BE9E5C`) draws the exact sweep perimeter on the lake surface while `Rate 12/8/3` low swirling mist wisps (`Lifetime 0.40 s`, `#C4D0D6`) hug the ankles.
- **Impact (`-0.14 s` to `+0.30 s`):** Low guandao `Trail` (`WidthScale 1→0.20`, `Lifetime 0.18 s`, `#E2EAE8→#6E948A`) + a `360°` low water-shear ring built from 4 curved `Beam` quadrants at `Y = 0.65` studs (`TextureSpeed 2.8`, `Width 2.4`, `#E2EAE8` foam edge over `#6E948A` mist) + `Emit(18/12/5)` outward low-angle water-spray flipbook particles (`Speed 14–22`, `Acceleration (0, -28, 0)`, `Lifetime 0.30–0.48 s`, `LightEmission 0`).
- **Dissipation (`+0.30 s` to `+0.70 s`):** Foam ring expands from `16→19` studs and fades over `0.40 s`; droplets splash down cleanly.
- **ElevenLabs SFX prompts (slots: `ShenClothRustle`, `ShenLowSweep`):**
  - *Cloth Windup (`ShenClothRustle`, 0.6 s):* `"Heavy wet monk robes and thick linen sleeves whipping sharply in a low martial stance crouch, dry fabric snap"`
  - *Low Sweep (`ShenLowSweep`, 0.8 s):* `"Low sweeping heavy polearm skimming the surface of a still lake, deep rushing air whoosh tearing a sheet of water spray"`

#### 6. `Guandao_L1..L3, Heavy, Running, Art` (`BossSwing` — Phase 1 & Phase 2 ordinary swings)
- **Authoritative timing (`BossAnimationRules.luau:46, 68-76`):** `0.15–0.383 s` contacts with `LightLead = 0.25 s` reaction floor.
- **Anticipation (`-0.25 s` to `-0.10 s`):** No noisy ground ring (preserves visual hierarchy so perilous moves stand apart). Only a subtle glint-free tip wake (`Emit 3/2/0` mist specks in P1 or ash flecks in P2, `Lifetime 0.16 s`, `LightEmission 0`).
- **Impact (`-0.10 s` to `+0.14 s`):** Single textured blade `Trail` (`BladeBase`→`BladeTip`, `Lifetime 0.14 s`, `LightEmission 0.20` P1 / `0.25` P2, `#E2EAE8→#6E948A` in P1, `#FFBAAA→#D82C28` with dark `#221618` ink secondary `Trail` offset `0.05` studs behind in P2). On `Heavy` and `Art` only, add `Emit(6/4/2)` directional spray (`Lifetime 0.18–0.28 s`).
- **Dissipation (`+0.14 s` to `+0.30 s`):** `Trail` fades out cleanly via `NumberSequence(0.45, 1)` so rapid L1–L2–L3 chains never smear across the boss silhouette.
- **ElevenLabs SFX prompts (slots: `Melee_P1` / `Melee_P2` via `ShenSteelAir`):**
  - *Phase 1 Swing (`0.4 s`):* `"Crisp controlled heavy glaive swing cutting cool air, clean steel whoosh with disciplined weight, dry studio acoustics"`
  - *Phase 2 Swing (`0.5 s`):* `"Savage heavy polearm slash tearing through dense humid air, lower guttural wind rip and subtle scraped iron rattle"`

#### 7. `BossPhase` (Phase 1 → Phase 2 Transition: "Demonic Chimera")
- **Authoritative timing (`WorldDefinitions.luau:614-619`):** `Duration = 2.40 s`, body swap `Reveal = 0.90 s`, unblockable `Shockwave.Windup = 1.60 s`, `Radius = 22`.
- **Anticipation (`0.00 s` to `0.90 s` — Falter & Inhale):**
  - `0.00–0.40 s`: Jade mist drains off Shen's body; 7 rosewood beads crack and drop downward (`Emit 7` physics-arc wood beads, `Lifetime 0.9 s`).
  - `0.40–0.90 s`: Inward-pulling ash-ink and lake-mist vortex around `ChestCore` (`Rate 22/14/6`, `Shape = Sphere`, `ShapeInOut = Inward`, `Lifetime 0.45 s`, `#221618` and `#56060E`, `LightEmission 0`), paired with a slow, eased ground warning ring marking the `22`-stud shockwave radius (`Transparency 0.95→0.50` over `0.70 s`, `#C98A3E`).
- **Reveal (`0.90 s` — Chimera Emerges, replacing the expanding `Neon` ball at `ShenPresentation.luau:205-207`):**
  - Layered dark-ink shell (`MeshPart` inverted-fade sphere, `#221618` with `#D82C28` cracked-vein alpha mask, expands `2.5→11` studs over `0.45 s`, `Transparency 0.35→1`, `LightEmission 0.15`).
  - `Emit(12/8/4)` fluttering monk cloth shreds (`MeshPart` ribbon strips or `ParticleEmitter` with torn-cloth texture, `#283060 / #DAD0B6 / #BE9E5C`, `Lifetime 1.2 s`, `LightEmission 0`).
- **Shockwave Impact (`1.60 s`):** Floor-hugging `22`-stud expanding wave shell (`0.55` stud tall scrolling `Beam` ring, `#FFBAAA` leading rim + `#56060E` trailing band, `0.45 s` travel) + `Emit(20/12/6)` radial lake-spray and ember-ash flipbook particles (`Lifetime 0.45–0.70 s`, `LightEmission 0.10`). Zero screen brightness flash.
- **Dissipation (`1.60 s` to `2.40 s`):** Ash-ink settles onto the water plane; ambient Phase 2 aura on `ChestCore` settles to a quiet `Rate 6/4/0` dark-crimson smoke wisp (`LightEmission 0`).
- **ElevenLabs SFX prompts (slots: `ShenFalter`, `ShenBreathIntake`, `ShenRoar`, `ShenBowedMetal`):**
  - *Falter (`ShenFalter`, 0.6 s):* `"Snapping prayer-bead cord and wooden beads scattering onto shallow water with a hoarse low monastic groan"`
  - *Inhale (`ShenBreathIntake`, 0.9 s):* `"Deep cavernous ragged breath sucked inward through a cracked bronze mask, pulling lake wind and mist inward"`
  - *Roar (`ShenRoar`, 1.6 s):* `"Deep restrained demonic warlord bellow resonating like a cracked temple bell, low chest rumble, tearing silk cloth, dark soulslike boss transformation"`
  - *Shockwave Resonance (`ShenBowedMetal`, 1.4 s):* `"Massive bowed cast-bronze temple bell groan followed by a low rolling water shockwave across a frozen lake"`

#### 8. `BloodWave` ("Blood Wave" — Phase 2, `Shockwave`, expanding floor ring)
- **Authoritative timing (`BossAttackCatalog.luau:26`, `BossHazards.luau:83-88`):** `Windup = 1.10 s`; release at `1.10 s`, `Speed = 38` studs/s, `Radius = 90`, `Height = 7` (gameplay jump height).
- **Anticipation (`-1.10 s` to `0.00 s`):** Guandao scrapes the stillwater floor: `BladeTip` emits a low scraping spark/mist wake (`Rate 16/10/4`, `#FFBAAA` + `#56060E`, `Lifetime 0.25 s`, `LightEmission 0.20`) while a compact `10`-stud crimson-gold tension ring tightens inward around Shen (`10→2.5` studs over `0.85 s`, `Transparency 0.88→0.45`).
- **Impact / Travel (`0.00 s` to `2.37 s`, `90 / 38 s`):** Keep the exact `Data.waveRadius()` math (`ShenPresentationData.luau:69-71`) and `0.55 / 0.30` stud low-band philosophy (`ShenPresentation.luau:234-235`), but **replace** the 16–40 bare `Neon` block bricks with:
  - **Primary Leading Ring:** Low-poly tiled ring of `12/20/24` curved `Beam` segments (or 1 scaled procedural hollow-ring `MeshPart` with scrolling alpha-wave texture) riding at `Y = 0.55` studs, pale bone-rose `#FFBAAA` crest (`LightEmission 0.25`, `Transparency 0.15`) so the exact jump-over edge pops clearly against dark Phase 2 water.
  - **Trailing Oxblood Wake:** Second ring `2.6` studs behind at `Y = 0.35` studs, dark clotted `#56060E` scrolling texture (`LightEmission 0`, `Transparency 0.35`) with low-rate crest spray (`Rate 18/10/0` distributed on 6 moving attachments around the perimeter, `Lifetime 0.30–0.45 s`, `#D82C28→#221618`, `LightEmission 0`).
- **Dissipation (`Radius 82→90` studs, final `0.35 s`):** Both rings ease `Transparency` to `1` over `0.35 s` before destroying cleanly.
- **ElevenLabs SFX prompts (slots: `ShenScrape`, `ShenGrowlExhale`, `ShenBowedMetal`):**
  - *Blade Scrape (`ShenScrape`, 0.9 s):* `"Heavy iron polearm blade grinding slowly across wet dark slate and shallow lake water, gritty metallic drag"`
  - *Exhale (`ShenGrowlExhale`, 0.7 s):* `"Low guttural demonic exhale pushing heavy air outward, dry monstrous chest breath, no sci-fi distortion"`
  - *Wave Release (`ShenBowedMetal`, 1.5 s):* `"Low bowed bronze bell impact erupting into a fast sweeping sheet of heavy water and blood rushing across stone"`

#### 9. `GuandaoSkyfall` ("Guandao Skyfall" — Phase 2, `Leap`, aerial slam)
- **Authoritative timing (`BossAttackCatalog.luau:27`, `BossAnimationRules.luau:66`):** `Windup = 1.50 s`; slam contact at `1.50 s`, `Radius = 28`, `Speed = 45`.
- **Anticipation (`-1.50 s` to `0.00 s`):**
  - Takeoff (`-1.50 s`): Upward vortex plume at launch point (`Emit 14/9/4` rising mist/ink spirals, `Lifetime 0.50 s`, `#221618 / #C4D0D6`, `LightEmission 0`) + wide guandao `Trail` (`WidthScale 1→0.34`, `#FFBAAA→#D82C28`).
  - Airborne (`-1.20 s` to `0.00 s`): Ground-conforming landing ring (`28`-stud outer border in `#C98A3E` + inner converging ring shrinking `28→4` studs to time the slam, `Transparency 0.90→0.48` eased over `0.40 s`).
- **Impact (`0.00 s` to `+0.25 s`, replacing the Slate wedges and `Neon` cylinder at `ShenPresentation.luau:179-198`):**
  - **Water & Shock Crown:** Stylized low-poly tapered splash-crown `MeshPart` (`~240` tris, scrolling vertical water-and-ink alpha texture, `#FFBAAA` rim over `#221618` body, scales `4→26` studs wide and `1→7` studs high over `0.26 s`, `LightEmission 0.15`).
  - **Ground Fracture Decal:** Single dark cracked-slate & concentric ripple decal (`28` studs across, `#221618` with faint `#56060E` veins, `LightEmission 0`).
  - **Radial Spray & Debris:** `Emit(20/12/5)` `Grid4x4` ash-and-water flipbook bursts (`Speed 18–30`, `Lifetime 0.35–0.55 s`, `LightEmission 0`) + `Emit(10/6/0)` dark slate chips (`Lifetime 0.65 s`, gravity `-45`).
- **Dissipation (`+0.25 s` to `+1.10 s`):** Splash crown dissolves over `0.40 s`; ground fracture decal fades smoothly over `0.85 s`.
- **ElevenLabs SFX prompts (slots: `ShenAirTear`, `ShenLandImpact`):**
  - *Aerial Rise (`ShenAirTear`, 1.1 s):* `"Massive armoured body launching violently upward off still water, sharp ripping wind rush rising in pitch, wet cloak snap"`
  - *Skyfall Slam (`ShenLandImpact`, 1.3 s):* `"Colossal iron polearm slamming vertically into shallow stone lakebed, deep sub-bass thud, splashing water curtain, cracking rock and low bronze ring"`

#### 10. `CrimsonEmbrace` ("Crimson Embrace" — Phase 2, `PerilousGrab`, lunging claw)
- **Authoritative timing (`BossAttackCatalog.luau:29`, `BossAnimationRules.luau:66`):** `Windup = 1.20 s`; contact at `1.20 s`, `Radius = 12` (never attaches to player).
- **Anticipation (`-1.20 s` to `-0.12 s`):** Distinct grab tell so players never mistake it for a blockable cut. Around `BeadHand`, spawn an inward-pulling dark-ink & gold-peril emitter (`Rate 18/11/5`, `Shape = Sphere` radius `3.5`, `ShapeInOut = Inward`, `Lifetime 0.35 s`, `#221618` + `#C98A3E`, `LightEmission 0.15`) and a tight `12`-stud forward wedge/arc indicator on the floor (`#C98A3E`, eased over `0.40 s`).
- **Impact (`-0.12 s` to `+0.22 s`, replacing the 3 `Neon` sticks at `ShenPresentation.luau:396-400`):** Three curved `Beam` claw arcs anchored along `BeadHand`'s lunge vector (`Width 0.35→0.05`, `TextureSpeed 3.2`, `#FFBAAA` tips + `#D82C28` body + `#221618` ink backing, `LightEmission 0.25`, `Lifetime 0.24 s`) + `Emit(10/6/3)` crimson-ink claw slash flipbook particles (`Lifetime 0.22–0.34 s`).
- **Dissipation (`+0.22 s` to `+0.58 s`):** Claw beams taper and dissolve over `0.35 s`; dark ink wisps curl off `BeadHand` and vanish.
- **ElevenLabs SFX prompt (slots: `ShenBreathIntake`, `ShenGrowlExhale`):**
  - *Grab Lunge (`CrimsonEmbrace` claw snap, 0.7 s):* `"Sharp predatory inhale followed by a fast lunging clawed gauntlet ripping wet air with a dry metallic talon clack and low snarl"`

#### 11. `RendingArc` ("Rending Arc" — Phase 2, `PerilousCut`, 3-pulse staggered cut)
- **Authoritative timing (`BossAttackCatalog.luau:30`, `BossAnimationRules.luau:66`):** `Windup = 0.90 s`; 3 staggered contacts at `{0.90, 1.32, 1.95}` (`Pulses = {0, 0.42, 1.05}`), `Radius = 14`, `Arc = 160°`.
- **Anticipation (`-0.90 s` to `-0.14 s`):** Blade draws backward with a ragged ash-ink trail (`Rate 14/8/3`, `#221618`, `Lifetime 0.28 s`); floor arc (`160°`, radius `14`) uses three stepped tick-notches in `#C98A3E` that dim one by one on each pulse so players can read the uneven `0.42 s` then `0.63 s` rhythm.
- **Impact (Pulses 1, 2, 3 at `0.00 s`, `+0.42 s`, `+1.05 s`):**
  - Each pulse fires a progressively slightly wider `160°` crescent `Beam` pair (`#FFBAAA` edge + `#D82C28` crimson tear + `#221618` ink shadow, `TextureSpeed 3.4`, `Lifetime 0.22 s`, `LightEmission 0.25`).
  - Pulse 3 (delayed finisher at `+1.05 s`) upgrades to the scrolling curved crescent `MeshPart` shell plus `Emit(14/9/4)` blood-mist & water spray (`Lifetime 0.30–0.45 s`, `LightEmission 0`).
- **Dissipation (`+1.25 s` to `+1.65 s`):** Final crescent dissolves over `0.40 s`; ink flecks settle onto water.
- **ElevenLabs SFX prompt (new slot `ShenRendingTriad`):**
  - *Staggered 3-Cut (`ShenRendingTriad`, 1.4 s):* `"Three ferocious uneven polearm slashes in dark mist: two quick ripping steel cuts 0.4 seconds apart, brief tense breath, then a heavier tearing crimson finisher with wet stone scrape"`

#### 12. `PhantomDrift` ("Phantom Drift" — Phase 2, `PerilousCut`, fast lunging cut)
- **Authoritative timing (`BossAttackCatalog.luau:31`, `BossAnimationRules.luau:66`):** `Windup = 1.00 s`; contact at `1.00 s`, `Radius = 15`, `Arc = 150°`.
- **Anticipation (`-1.00 s` to `-0.14 s`):** Mist-step silhouette tell: Shen's torso spawns 2 static translucent ash-ink afterimage `ParticleEmitter` puffs (`Emit 8/5/2`, `#221618` soft smoke mask, `Lifetime 0.45 s`, `LightEmission 0`) while a narrow forward slipstream `Beam` (`Width 1.2`, `#6E948A→#56060E`, `TextureSpeed 3.0`, `Transparency 0.85→0.55` eased over `0.40 s`) points along his lunge line.
- **Impact (`-0.14 s` to `+0.20 s`):** High-speed `BladeBase`→`BladeTip` `Trail` (`Lifetime 0.18 s`, `#FFBAAA→#D82C28`) + `150°` scrolling crescent `Beam` (`Radius 15`, `TextureSpeed 3.8`, `Lifetime 0.20 s`) + ground hydroplane wake (`Emit 14/9/4` horizontal water-foam flipbook along the dash path, `Lifetime 0.30–0.45 s`, `LightEmission 0`).
- **Dissipation (`+0.20 s` to `+0.55 s`):** Slipstream wake and crescent fade out over `0.35 s`.
- **ElevenLabs SFX prompt (new slot `ShenPhantomDrift`):**
  - *Phantom Lunge (`ShenPhantomDrift`, 0.9 s):* `"Ghostly rush of mist skimming swiftly across still water, sudden rushing air vacuum followed by one razor-sharp heavy glaive cut and damp cloth whip"`

#### 13. Shen Lake Summoning & Stillwater Crack (`ShenLakeController.luau:170-261`)
- **Timing (`ShenLakeRules.luau:15-17`):** `SummonSeconds = 9.0`, `CrackAt = 2.2 s`, `WindAt = 3.0 s`.
- **Crack replacement (fixing the photosensitivity breach at `ShenLakeController.luau:192-198`):** Remove the `ColorCorrectionEffect` flash completely. At `CrackAt = 2.2 s`, spawn two concentric stillwater fracture/ripple `MeshPart` rings (`Scale 6→78` studs over `1.4 s`, `Transparency 0.45→1`, `#C4D0D6` edge + `#2E3A38` dark crack veins, `LightEmission 0.08`) and a vertical lake-mist curtain ring (`Emit 24/14/6`, `Lifetime 0.9–1.3 s`, `LightEmission 0`). Keep the camera impulse clamped via `Effects.motion()`.
- **Storm gather (`3.0 s` to `9.0 s`):** Keep the existing `Mist`, `Leaves`, and `Column` emitters (`ShenLakeController.luau:228-245`) and add one slow floor-level water-vortex scrolling ring (`MeshPart` disc at `Y = +0.25` studs, `Transparency 0.65`, rotating slowly, `LightEmission 0`) so the lake surface visibly turns into the stilled arena floor.
- **ElevenLabs SFX prompt (upgrade for `ShenLakeCrack` stack):**
  - *Stillwater Crack (`ShenLakeCrack`, 2.2 s):* `"Deep subterranean ice-and-stone fracture echoing across a wide mountain lake, followed by a single distant toll of a massive bronze monastery bell and rushing cold wind"`

---

## 5. Rules Check

### 5.1 Photosensitivity Budget (`src/shared/EffectsPreference.luau`)
Authoritative limits in `src/shared/EffectsPreference.luau:25-27`:
> `Effects.LuminanceCap = 0.05`
> `Effects.MinRamp = 0.35`
> `Effects.Steepest = 2.4 / 1.055 -- steepest rise of relative luminance per unit of display value (sRGB at white)`

And the combat prototype ceiling in `outputs/research/asuras-path-development/vfx-animation.md:162-164`: zero full-screen white frames, zero `ColorCorrectionEffect` flashes, zero saturated-red pulses, zero transient `PointLight`s, and at most three effect-attributable rapid luminance transitions in any rolling second.

| Effect | Screen Grade / Full-Screen Pulse | Transient Lights | World `LightEmission` & Area | Ramp Duration (`≥ 0.35 s`) | `ReducedFlashes` / `ReducedEffects` Behaviour | Pass / Fix Needed |
|---|---|---|---|---|---|---|
| `FlowingJian` (4 cuts) | None | None | Particles `0`, `Beam`/`Trail` `≤ 0.25`; localized to blade arc & water floor | Telegraph arc eases in `0.40 s`; each crescent fades out `0.35 s` | `LightEmission` × `0.35`; mist spray `12→4`; crescent shape kept | **PASS** (replaces bare `Neon` bricks at `ShenPresentation.luau:169`) |
| `HesitantMoon` | None | None | Ribbon `0.15`, water particles `0`, mesh crescent `≤ 0.20` over `#2E3A38` dark core | Water convergence `0.95 s`; lock-in shimmer `0.35 s`; fade-out `0.38 s` | `LightEmission` × `0.35`; droplets `14→4`; silhouette intact | **PASS** |
| `WheelOfHeaven` (2 cuts) | None | None | Bronze wheel rings `≤ 0.15`, `Beam`s `≤ 0.25`, mist `0` | Wheel ring ramp-in `0.55 s`; post-pulse dissolve `0.40 s` | `LightEmission` × `0.35`; mist `12→4`; both pulse timings stay distinct | **PASS** |
| `PrayerBeads` (7 beads) | None | None | Jade `Beam`s `0.25`, trails `0.20`, hit incense `0.15` (small local puffs) | Bead arc builds over `0.95 s`; hit incense fades `0.38 s` | Trails off on `Low`, jade rim kept; hit puff `10→3` (replaces `Neon` cube at `ShenPresentation.luau:426`) | **PASS** |
| `AbbotSweep` | None | None | Floor bronze ring `0.15`, water-shear `Beam` `0.20`, spray `0` | Ring ramp-in `0.45 s`; foam fade-out `0.40 s` | `LightEmission` × `0.35`; spray `18→5`; low ring intact | **PASS** |
| `BossSwing` (P1 & P2 melee) | None | None | `Trail` `0.20–0.25`, spray `0`; thin blade strip only | No full-screen change; trail tapers smoothly (`NumberSequence 0.45→1`) | `LightEmission` × `0.35`; tip grit off on `Low` | **PASS** (note: clamp deflect `PointLight` in `CombatVfx.luau:105-109` separately) |
| `BossPhase` (P1→P2 reveal + shockwave) | None (no brightness/tint snap; `"Unbound:Forest"` lighting already preserves luminance, `EnvironmentProfiles.luau:142-156`) | None | Ink shell `0.15` over `#221618` dark core; wave rim `0.25`; cloth/mist `0` | Inhale vortex `0.50 s`; ground warning `0.70 s`; shell fade `0.45 s`; shockwave fade `0.35 s` | `LightEmission` × `0.35`; shreds `12→4`; warning ring intact (replaces `Neon` ball at `ShenPresentation.luau:205`) | **PASS** |
| `BloodWave` | None | None | Leading edge `#FFBAAA` at `LightEmission 0.25` (low `0.55` stud band), dark `#56060E` wake `0` | Windup tighten `0.85 s`; outer fade `0.35 s` | Single leading layer on `Low`, crest spray off; jump edge stays 100% crisp | **PASS** |
| `GuandaoSkyfall` | None | None | Splash crown `0.15` over `#221618`, ground crack & debris `0` | Landing ring eases `0.40 s`; splash crown fades `0.40 s`; ground decal fades `0.85 s` | `LightEmission` × `0.35`; debris `10→0`; landing ring stays 100% readable | **PASS** |
| `CrimsonEmbrace` | None | None | Inward ink `0.15`, claw `Beam`s `0.25` (narrow localized arcs) | Floor wedge eases `0.40 s`; claw beams fade `0.35 s` | `LightEmission` × `0.35`; ink `18→5` (replaces `Neon` sticks at `ShenPresentation.luau:397`) | **PASS** |
| `RendingArc` (3 cuts) | None | None | Crescent `Beam`s `0.25` backed by `#221618` ink; spray `0` | Sector arc eases `0.40 s`; final crescent dissolves `0.40 s` | `LightEmission` × `0.35`; spray `14→4`; 3 stepped tick-notches kept | **PASS** |
| `PhantomDrift` | None | None | Afterimage mist `0`, slipstream `Beam` `0.15`, blade arc `0.25` | Slipstream eases `0.40 s`; wake fades `0.35 s` | `LightEmission` × `0.35`; wake `14→4` | **PASS** |
| **Shen Lake Crack & Storm** (`ShenLakeController.luau`) | **Removes** the `ColorCorrectionEffect` flash (`Brightness = Effects.flash(0.38)`, `0 s` ramp-in, `ShenLakeController.luau:192-198`, which shifts `|ΔY| ≈ 0.86`, >17× cap) | None | Water fracture/ripple shells `0.08`, mist curtain `0` | Ripple expansion `1.40 s`; mist fades `0.9–1.3 s`; camera impulse routed through `Effects.motion()` | Mist/leaves scale `0.4×` (`ShenLakeController.luau:226`); zero screen brightness snap | **FIX REQUIRED** during build (deletes `:192-198` flash) |

**Verification note:** Static math guarantees zero screen-wide luminance shifts (`|ΔY| = 0` from grades/lights). Rendered near-camera luminance (`|ΔY| ≤ 0.05` per pixel on overlapping blade arcs and `BloodWave` edges) stays **unverified** until paired 60 fps Studio captures are measured during implementation (`vfx-animation.md:164, 173`).

### 5.2 Confirmation: Shen Barrier, Lake State Machine, and Protected Systems Stay Untouched
- **Shen barrier (`StormPerimeter`):** Owned exclusively by `src/server/Services/BossArenas.luau:45-51, 87-98`:
  > `function Arenas.seal(gateId: string, sealed: boolean)` (`BossArenas.luau:45`)
  > `p.CanCollide = sealed` (`BossArenas.luau:47`)
  > `p.Transparency = if sealed then 0.45 else 1` (`BossArenas.luau:48`)
  No Shen VFX change touches `BossArenas.luau`, `StormPerimeter` collision/transparency, or `Overworld.Barrier` (`src/shared/Overworld.luau:226-244`).
- **Stilled lake floor & state machine:** Owned exclusively by `src/shared/ShenLakeRules.luau:12-44` and `WorldService.luau:919-938`, calling `Arenas.still()` (`BossArenas.luau:38-44`):
  > `p.CanCollide, p.CanQuery = on, on` (`BossArenas.luau:41`)
  `ShenLakeController.luau` only *reads* `AsuraShenLake` / `AsuraShenLakePhase` attributes to present visual ripples and mist; replacing `Controller.Crack()`'s flash with water-ripple meshes changes zero server state, zero collision, and zero timing (`CrackAt = 2.2`, `WindAt = 3.0`, `SummonSeconds = 9`, `ShenLakeRules.luau:15-17`).
- **Combat authority, progression, lobby, and persistent IDs:** All Shen VFX live purely client-side inside `workspace.CurrentCamera.ShenFx` (`ShenPresentation.luau:32-41`) and `ShenLakeController.luau`. Server damage, hitboxes, parry windows (`BossAttackCatalog.luau:16-32`), persistent boss ID (`GrandmasterShen`), ProfileSchema v4, and the Shrine lobby are untouched.
- **Modern Luau compliance:** All new client VFX code uses `ShenPresentation.luau`'s deterministic `RunService.Heartbeat` event queue (or `task.delay` only where explicitly tracked and cancelled), `TweenService`, `Debris`, and zero deprecated BodyMovers or `wait()`/`spawn()` calls.

---

## 6. First Build List for Grandmaster Shen

### 6.1 Compact Reusable Kit (Texture & Mesh Budget)
To stay under **4 MB** of added texture memory (on top of Bellwood's `0.92–0.94 GB`, `perf-baseline.md:93-95`), build **6 compact grayscale textures** (`256×256` to `512×512`) and **4 low-poly procedural Blender meshes** (`< 250` tris each, made by us) and reuse existing uploaded repo masks (`PresentationAssets.luau:96-103`):

- **Existing uploaded textures reused as-is:** `Ribbon`, `Smoke`, `Shockwave`, `Ember`, `Ash`, `Blood`, `Rune` (authored by `tools/blender/build_vfx.py`, `assets/CREDITS.md:39-40`), `GithubWind`, `GithubSmoke`, `GithubShockwave` (Effekseer CC0-1.0, `assets/CREDITS.md:96`), and `Leaf` (ambientCG `LeafSet024`, CC0-1.0, `assets/CREDITS.md:14`).
- **New textures to author or ingest:**
  1. `ShenBladeBrush` (`512×128` tapered wuxia brush strip) — **Made by us** (`tools/blender/build_vfx.py`).
  2. `ShenWaterSpray4x4` (`512×512` `Grid4x4` water/mist flipbook) — **Made by us** (Blender procedural bake) or **Kenney Particle Pack** (`https://kenney.nl/assets/particle-pack`, **CC0-1.0**, verified).
  3. `ShenBellSealRing` (`512×512` concentric Bellwood wheel/bell ring mask) — **Made by us** (`tools/blender/build_vfx.py`).
  4. `ShenInkVeinAlpha` (`512×512` tileable scrolling ink/wave mask) — **Made by us** (Blender + `FastNoiseLite`, **MIT**, `assets/CREDITS.md:94`).
  5. `ShenClawStreak` (`256×512` tapered claw/tear strip) — **Made by us** (`tools/blender/build_vfx.py`) or **Effekseer `EffectMaterials` / official CC0 samples** (`https://github.com/effekseer/EffectMaterials`, **CC0-1.0**; verify individual file licence before download).
  6. `ShenGroundCrack` (`512×512` cracked-slate & water-fracture decal) — **Made by us** (`tools/blender/build_vfx.py`).
- **New procedural meshes (all Made by us in Blender, zero third-party downloads):** `ShenCrescentMesh` (~120 tris), `ShenBeadMesh` (~160 tris), `ShenSplashCrownMesh` (~240 tris), `ShenFlatRingMesh` (~96 tris).

### 6.2 Effect-by-Effect Build Table

| Order | Effect / Move | Roblox Parts & Instances | Textures Needed | Sourcing & Licence | Audio Keys (ElevenLabs Replacement) |
|---|---|---|---|---|---|
| 1 (P0) | **Shen Lake Crack & Storm** (`ShenLakeController.luau`) | Delete `ColorCorrectionEffect` (`:192-198`); add 2 concentric `ShenFlatRingMesh` ripple shells + 1 mist-curtain `ParticleEmitter` + 1 slow floor vortex `ShenFlatRingMesh`; keep `Mist`/`Leaves`/`Column` | `ShenGroundCrack`, `ShenInkVeinAlpha`, existing `Smoke`, existing `Leaf` | Made by us (`ShenGroundCrack`, `ShenInkVeinAlpha`, `Smoke`); ambientCG `LeafSet024` CC0-1.0 (`assets/CREDITS.md:14`) | `ShenLakeCrack` (replaces stacked `FrostmereIceCrack` + `SunBoom` + `ShenLandImpact`) |
| 2 (P1) | **`BossSwing`** (P1 & P2 melee swings) | Textured `Trail` (`BladeBase`→`BladeTip`), secondary ink `Trail` (P2), tip `ParticleEmitter` (`Heavy`/`Art`) | `ShenBladeBrush`, existing `Smoke`, existing `Ash` | Made by us (`ShenBladeBrush`, `Smoke`, `Ash`) | `ShenSteelAir` (P1 & P2 variants) |
| 3 (P1) | **`PrayerBeads`** (P1 barrage, 7 beads) | 7 `ShenBeadMesh` spheres, 6 inter-bead `Beam`s, 7 per-bead `Trail`s, 1 `BeadHand` gather `ParticleEmitter`, 1 hit `ParticleEmitter` (replaces `Neon` cube at `ShenPresentation.luau:426`) | `ShenBladeBrush` (jade trail), existing `Ribbon` (tether `Beam`), `ShenWaterSpray4x4` (incense puff), existing `Ash` (wood chips) | Made by us (`ShenBladeBrush`, `Ribbon`, `Ash`); Made by us or Kenney Particle Pack CC0-1.0 (`ShenWaterSpray4x4`) | `ShenBeadClick`, `ShenTensionRise`, `ShenBeadLaunch`, `ShenJadeChime` |
| 4 (P1) | **`FlowingJian`** (P1 4-cut lunge) | Ground bronze arc `ShenFlatRingMesh`, `BladeTip` windup `ParticleEmitter`, blade `Trail`, 2 curved crescent `Beam`s, floor water-spray `ParticleEmitter` | `ShenBellSealRing`, `ShenBladeBrush`, `ShenWaterSpray4x4`, existing `GithubWind` | Made by us (`ShenBellSealRing`, `ShenBladeBrush`); Effekseer CC0-1.0 (`GithubWind`, `assets/CREDITS.md:96`); Made by us or Kenney CC0-1.0 (`ShenWaterSpray4x4`) | `ShenSteelAir`, `ShenBronzeContact` |
| 5 (P1) | **`AbbotSweep`** (P1 low sweep) | Floor bronze `ShenFlatRingMesh`, ankle mist `ParticleEmitter`, blade `Trail`, 4 quadrant low water-shear `Beam`s, outward spray `ParticleEmitter` | `ShenBellSealRing`, `ShenBladeBrush`, `ShenWaterSpray4x4`, existing `Smoke` | Made by us (`ShenBellSealRing`, `ShenBladeBrush`, `Smoke`); Made by us or Kenney CC0-1.0 (`ShenWaterSpray4x4`) | `ShenClothRustle`, `ShenLowSweep`, `ShenBronzeContact` |
| 6 (P1) | **`HesitantMoon`** (P1 delayed cut) | Orbiting `BladeTip` tension `Trail`, converging foot `ShenFlatRingMesh`, blade `Trail`, scrolling `ShenCrescentMesh` shell, droplet `ParticleEmitter` | `ShenBladeBrush`, `ShenBellSealRing`, `ShenInkVeinAlpha`, `ShenWaterSpray4x4` | Made by us (`ShenBladeBrush`, `ShenBellSealRing`, `ShenInkVeinAlpha`); Made by us or Kenney CC0-1.0 (`ShenWaterSpray4x4`) | New `ShenMoonHold` + `ShenSteelAir` |
| 7 (P1) | **`WheelOfHeaven`** (P1 double cut) | 2 counter-rotating `ShenFlatRingMesh` bronze wheels, blade `Trail`, Pulse 1 curved `Beam` arc, Pulse 2 `ShenCrescentMesh`, 2 mist/water `ParticleEmitter`s | `ShenBellSealRing`, `ShenBladeBrush`, `ShenWaterSpray4x4`, existing `GithubWind` | Made by us (`ShenBellSealRing`, `ShenBladeBrush`); Effekseer CC0-1.0 (`GithubWind`); Made by us or Kenney CC0-1.0 (`ShenWaterSpray4x4`) | New `ShenWheelDouble` |
| 8 (P2) | **`BossPhase`** (P1→P2 reveal + shockwave) | 7 falling `ShenBeadMesh` beads, inward `ChestCore` vortex `ParticleEmitter`, ground warning `ShenFlatRingMesh`, dark-ink reveal shell (`MeshPart`), cloth-shred `ParticleEmitter`, floor shockwave `Beam` ring, radial spray `ParticleEmitter` (replaces `Neon` ball at `ShenPresentation.luau:205`) | `ShenInkVeinAlpha`, `ShenBellSealRing`, `ShenWaterSpray4x4`, existing `Smoke`, existing `Ash` | Made by us (`ShenInkVeinAlpha`, `ShenBellSealRing`, `Smoke`, `Ash`); Made by us or Kenney CC0-1.0 (`ShenWaterSpray4x4`) | `ShenClothRustle`, `ShenFalter`, `ShenBreathIntake`, `ShenRoar`, `ShenBowedMetal` |
| 9 (P2) | **`BloodWave`** (P2 expanding ring) | `BladeTip` scrape `ParticleEmitter`, tightening windup `ShenFlatRingMesh`, primary leading-edge `ShenFlatRingMesh` / `Beam` ring (`#FFBAAA`), trailing oxblood ring (`#56060E`), 6 perimeter crest `ParticleEmitter`s (replaces 16–40 `Neon` bricks at `ShenPresentation.luau:236-242`) | `ShenInkVeinAlpha`, `ShenBladeBrush`, `ShenWaterSpray4x4`, existing `Blood` | Made by us (`ShenInkVeinAlpha`, `ShenBladeBrush`, `Blood`); Made by us or Kenney CC0-1.0 (`ShenWaterSpray4x4`) | `ShenScrape`, `ShenGrowlExhale`, `ShenBowedMetal` |
| 10 (P2) | **`GuandaoSkyfall`** (P2 aerial slam) | Takeoff vortex `ParticleEmitter`, blade `Trail`, converging `28`-stud landing `ShenFlatRingMesh`, `ShenSplashCrownMesh` impact crown, ground fracture `Decal` carrier, radial water/ash `ParticleEmitter`, slate-chip `ParticleEmitter` (replaces wedges & `Neon` cylinder at `ShenPresentation.luau:182-197`) | `ShenBellSealRing`, `ShenInkVeinAlpha`, `ShenGroundCrack`, `ShenWaterSpray4x4`, existing `Ash` | Made by us (`ShenBellSealRing`, `ShenInkVeinAlpha`, `ShenGroundCrack`, `Ash`); Made by us or Kenney CC0-1.0 (`ShenWaterSpray4x4`) | `ShenAirTear`, `ShenLandImpact`, `ShenBowedMetal` |
| 11 (P2) | **`CrimsonEmbrace`** (P2 lunging grab) | Inward `BeadHand` ink/gold `ParticleEmitter`, `12`-stud floor wedge `Decal` / `Beam`, 3 curved claw `Beam`s, claw-slash `ParticleEmitter` (replaces 3 `Neon` sticks at `ShenPresentation.luau:396-400`) | `ShenClawStreak`, `ShenInkVeinAlpha`, existing `Smoke`, existing `Blood` | Made by us (`ShenClawStreak`, `ShenInkVeinAlpha`, `Smoke`, `Blood`) or Effekseer CC0-1.0 (`ShenClawStreak`) | `ShenBreathIntake`, `ShenGrowlExhale` |
| 12 (P2) | **`RendingArc`** (P2 3-pulse cut) | Blade ash-ink `ParticleEmitter`, 3-notch floor `ShenFlatRingMesh`, Pulses 1–2 crescent `Beam` pairs, Pulse 3 `ShenCrescentMesh`, blood-mist `ParticleEmitter` | `ShenBellSealRing`, `ShenClawStreak`, `ShenInkVeinAlpha`, `ShenWaterSpray4x4`, existing `Blood` | Made by us (`ShenBellSealRing`, `ShenClawStreak`, `ShenInkVeinAlpha`, `Blood`); Made by us or Kenney CC0-1.0 (`ShenWaterSpray4x4`) | New `ShenRendingTriad` |
| 13 (P2) | **`PhantomDrift`** (P2 fast lunge cut) | 2 afterimage mist `ParticleEmitter` puffs, forward slipstream `Beam`, blade `Trail`, `150°` crescent `Beam`, ground hydroplane `ParticleEmitter` | `ShenBladeBrush`, `ShenInkVeinAlpha`, `ShenWaterSpray4x4`, existing `GithubWind`, existing `Smoke` | Made by us (`ShenBladeBrush`, `ShenInkVeinAlpha`, `Smoke`); Effekseer CC0-1.0 (`GithubWind`); Made by us or Kenney CC0-1.0 (`ShenWaterSpray4x4`) | New `ShenPhantomDrift` |

### 6.3 Implementation Sequencing Recommendation
- **Recommendation:** Ship in two small vertical slices inside `ShenPresentation.luau` and `ShenLakeController.luau`: **Slice A** removes the `ShenLakeController.luau:192-198` `ColorCorrectionEffect` flash, uploads the 6 grayscale textures + 4 low-poly meshes, and upgrades Phase 1 (`BossSwing`, `PrayerBeads`, `FlowingJian`, `AbbotSweep`, `HesitantMoon`, `WheelOfHeaven`); **Slice B** upgrades Phase 2 (`BossPhase`, `BloodWave`, `GuandaoSkyfall`, `CrimsonEmbrace`, `RendingArc`, `PhantomDrift`) and swaps the 16 `numpy` layers (`ShenPresentationData.luau:15-34`) plus 4 new audio slots with ElevenLabs renders.
- **Reason:** Removing the lake crack flash first fixes an active photosensitivity breach immediately, and validating the 6-texture kit on Phase 1 confirms texture RAM and `|ΔY| ≤ 0.05` Studio capture compliance before authoring Phase 2 crimson ink layers.
- **Cost:** Zero third-party asset spend; 6 procedural/CC0 grayscale PNGs, 4 small Blender meshes (`< 250` tris each), and ~20 short ElevenLabs SFX generations, all plugging directly into existing `ShenPresentation.luau` and `PresentationAssets.luau` hooks without touching server combat or the Shen barrier.

# Boss and Miniboss VFX Specs

Draft VFX specs for every boss, miniboss, and regular enemy move in Asura's Path, for each boss session to adopt or change after the creator approves the ColossalHammer slam proof.
Date: 8 Dec 2026.
Refs available: `ref01.md` to `ref08.md` (`ref09.md` was not on disk when written; moves assigned to `ref09` in `VFX_KIT_PLAN.md` note that and pair the `VFX_STANDARD.md` summary with measured `ref01`, `ref04`, and `ref07` beats).

## Conventions

- All timings are in seconds relative to server impact (`t = 0.00`). Negative times run during windup; positive times run after impact. Where code timings and reference clip timings differ, these specs follow the code and state the difference.
- All sizes are in studs at the actor's real scale in `BossRoster.luau`, `BossBodies.luau`, and `WorldDefinitions.luau` (a standard player rig is 5 studs tall).
- Primitives use `VfxKit` names from `VFX_KIT_PLAN.md` (`Kit.Flash`, `Kit.Flare`, `Kit.Shards`, `Kit.Crescent`, `Kit.ShockRing`, `Kit.ToonSmoke`, `Kit.Sparks`, `Kit.Debris`, `Kit.GroundPlate`, `Kit.BrushTelegraph`, `Kit.Pillar`, `Kit.Lightning`, `Kit.Gather`, `Kit.Shake`, `Kit.SpeedLines`) plus five section 4 kit helpers (`Kit.CrossFlash`, `Kit.Orb`, `Kit.Vortex`, `Kit.Dash`, `Kit.Drift`).
- Every texture comes from `VFX_STANDARD.md` section 4, or is marked `NEW` with a one-line description. Daylight fights use `*_inked` variants (`LightEmission = 0`, `Brightness > 1`) per rule 9.
- Every effect routes brightness, flash frames, washes, and particle counts through `EffectsPreference.luau`.

---

## 1. Grandmaster Shen (Anselm, The Fallen Abbot)

- **Region:** Ash Colosseum (sanctum above The Ashen Stair, basalt arena 120 x 130 studs; `WorldDefinitions.luau:779-786`, `Overworld.luau:58`).
- **Scale and weapon:** Scale 1.3 (~6.5 studs tall), Guandao in both phases (blade tip ~6.8 rig studs; `BossRoster.luau:89`).
- **Palette:**
  - Phase 1 ("Chained Vow"): Jade Qi + Sacred Gold accents. Identity `#668B7F` (jade) and `#877151` (dull bronze), glow `#5FE0B9` and `#FFD27A`, core flash `#EFFFF8`, dark accent `#252B30` (sumi ink).
  - Phase 2 ("The Sundered Host"): Asura Crimson. Identity `#9E4041` (crimson), glow `#FF3B4E`, core flash `#FFE3E6`, dark accent `#1A0B0E` (black-red) and `#252B30` (sumi ink).
- **Primary refs:** `ref01` (cuts, X-slash, ink blobs, wind puffs), `ref03` (travelling BloodWave and scorch), `ref04` (Skyfall shard crown, chain grab), `ref02` and `ref06` (Phase 2 transformation pillar and silhouette), `ref08` (floor seal warnings and bead wake). `ref09` (multi-cut streak storm for FlowingJian; `ref09.md` not yet on disk, so exact timings follow code and `ref01` bursts).

### 1.1 FlowingJian (Flowing Glaive, 4 cuts, Phase 1)

- **Code location:** `BossAttackCatalog.luau:20`, `BossAttackService.luau:185,354-361,381-393`, `ShenPresentation.luau:359-364`. **Current quality:** Q2.
- **Move data:** `PerilousCut`, windup `0.80 s`, 4 repeats (`Interval = 0.65 s`), radius `18 studs`, arc `150 deg`, `Motion = Lunge`, deflectable.
- **Reference beat:** `ref01` 2.7 to 3.2 s and 3.5 to 4.5 s (`ref09` multi-slash streak in `VFX_KIT_PLAN.md`; `ref09.md` unavailable). Fits a fast four-cut deflect string where each strike needs a sharp ink-core arc without muddying the next parry read.
- **Warning:** `Kit.BrushTelegraph` stamps a partial 150 deg floor arc (`seal_decal` clipped to forward fan, radius 18 studs) at `-0.80 s`, with an inner bronze line closing to the rim at `0.00 s`. Each of the three follow-up cuts (`+0.65`, `+1.30`, `+1.95 s`) pulses a compact 0.35 s forward arc mark before contact.
- **Layer table (per cut; cut 4 adds the final cross flare):**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.80 (cut 1 only) | `Kit.BrushTelegraph` | `seal_decal`, `brush_stroke` | `#877151`, `#252B30` | 18 radius (150 deg fan) | 0.80 |
| -0.30 | `Kit.Dash` | `wind_ring` | `#B7C6CA` | 6 to 10 (2 rings on lunge) | 0.25 |
| -0.14 | `Kit.Crescent` (blade trail) | `slash_strip`, `brush_stroke` | `#252B30`, `#668B7F`, `#5FE0B9` | 1.8 width along blade | 0.26 |
| 0.00 | `Kit.Crescent` | `slash_crescent_core`, `slash_crescent_rim` | `#252B30` core, `#5FE0B9` rim, `#EFFFF8` tip | 18 radius, 150 deg sweep | 0.16 |
| 0.00 (cut 4 only) | `Kit.CrossFlash` | `slash_line_core`, `slash_line_glow` | `#252B30`, `#5FE0B9`, `#EFFFF8` | 16 tip-to-tip | 0.06 |
| +0.02 | `Kit.Sparks` | `spark_streak` | `#EFFFF8`, `#5FE0B9` | 0.6 to 1.8 (10 streaks) | 0.22 |
| +0.03 | `Kit.ToonSmoke` | `smoke_toon_4x4` | `#877151`, `#252B30` | 2.5 to 5.0 (floor skid dust) | 0.38 |

- **Screen and camera:** Everyday boss string (rule 12). No screen wash, no impact frame. On hit only (target client via `hits`): shake `0.25 studs` decaying over `0.12 s` (cut 4: `0.35 studs` over `0.16 s`).
- **Sound beats:** `-0.30 s` cloth rustle and forward foot skid; `-0.18 s` blade whoosh (pitch steps up across cuts 1 to 4); `0.00 s` crisp bronze blade snap and steel air tear; cut 4 adds a brief bell harmonic ring.
- **Server cue:** Needs `BossStrike` from `BossAttackService.strike`. `BossAttackService.luau:387-391` omits `radius`, `ox`, `oz`, `x`, `z` on repeat `Telegraph` cues for non-Twins moves, and `BossStrike` lacks a `pulse` index (1 to 4) to flip crescent handedness and trigger cut 4's cross flash. Missing fields: `pulse` on `BossStrike`, plus `radius, ox, oz, x, z` on repeat `Telegraph` cues.

### 1.2 HesitantMoon (Phase 1)

- **Code location:** `BossAttackCatalog.luau:22`, `BossAttackService.luau:185,354-361`, `ShenPresentation.luau:372-377`. **Current quality:** Q2.
- **Move data:** `PerilousCut`, windup `1.30 s` (delayed hang), radius `14 studs`, arc `140 deg`, `Motion = Lunge`, deflectable.
- **Reference beat:** `ref01` 2.6 to 2.8 s (pose freeze into 1-frame black-core cut) and `ref04` 14.5 to 15.8 s (quiet glint before release). Fits a delayed parry test where the hang itself must stay crisp and quiet until the sudden cut.
- **Warning:** 140 deg bronze floor fan (`seal_decal`, radius 14 studs) draws from `-1.30 s` to `-0.20 s`, then brightness dips from `-0.20 s` to `-0.05 s` while a single quiet 4-point glint holds on the raised blade tip.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.30 | `Kit.BrushTelegraph` | `seal_decal`, `brush_stroke` | `#877151`, `#252B30` | 14 radius (140 deg fan) | 1.30 |
| -0.85 | `Kit.Gather` | `spark_streak` | `#5FE0B9`, `#EFFFF8` | 4 to 1 inward to blade tip | 0.70 |
| -0.20 | `Kit.Flare` | `flare4` | `#EFFFF8`, `#FFD27A` | 2.5 holding glint on blade | 0.18 |
| 0.00 | `Kit.Crescent` | `slash_crescent_core`, `slash_crescent_rim` | `#252B30` core, `#5FE0B9` rim, `#EFFFF8` edge | 14 radius, 140 deg | 0.18 |
| 0.00 | `Kit.CrossFlash` | `slash_line_core`, `slash_line_glow` | `#252B30`, `#EFFFF8` | 16 horizontal needle | 0.05 |
| +0.02 | `Kit.Sparks` | `spark_streak`, `lotus_petal_4x4` | `#EFFFF8`, `#668B7F` | 0.8 to 2.2 (14 sparks, 6 petals) | 0.40 |
| +0.04 | `Kit.ToonSmoke` | `smoke_toon_4x4` | `#252B30`, `#668B7F` | 2.0 to 4.5 (ink droplets behind arc) | 0.32 |

- **Screen and camera:** World flash only at contact (`PointLight` peak `0.08 s`). No screen wash. On hit only: shake `0.35 studs`, decay `0.15 s`.
- **Sound beats:** `-1.10 s` quiet inhale and soft blade hum; `-0.20 s` high singing-bowl glint as the blade hangs; `-0.04 s` silence gap; `0.00 s` razor whip-crack and low bronze hum.
- **Server cue:** Planned `BossStrike` (`move, kind, element, at, x, y, z, ox, oz, yaw, radius, arc, hits`) carries all needed fields once wired.

### 1.3 WheelOfHeaven (Phase 1)

- **Code location:** `BossAttackCatalog.luau:23`, `BossAttackService.luau:185,354-361,381-393`, `ShenPresentation.luau:372-377`. **Current quality:** Q2.
- **Move data:** `PerilousCut`, windup `1.35 s`, `Pulses = { 0, 0.38 }` (early second cut), radius `14 studs`, arc `170 deg`, deflectable.
- **Reference beat:** `ref01` 2.7 to 3.2 s (X-cut into wide horizontal wave). Fits a two-beat wheel spin whose second cut arrives early (`+0.38 s`) with opposite sweep rotation.
- **Warning:** 170 deg floor fan (`seal_decal`, radius 14 studs) closes over `1.35 s` with two concentric bronze inner rings (outer closes at `0.00 s`, inner snaps closed at `+0.38 s` so players see the double beat).
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.35 | `Kit.BrushTelegraph` | `seal_decal`, `shock_ring` | `#877151`, `#252B30` | 14 radius (170 deg, 2 inner arcs) | 1.73 |
| -0.45 | `Kit.Gather` | `wind_arcs`, `brush_stroke` | `#668B7F`, `#252B30` | 9 spin ring around torso | 0.45 |
| 0.00 | `Kit.Crescent` (cut 1, CW) | `slash_crescent_core`, `slash_crescent_rim` | `#252B30`, `#5FE0B9`, `#EFFFF8` | 14 radius, 170 deg | 0.18 |
| +0.03 | `Kit.ToonSmoke` | `smoke_toon_4x4` | `#252B30`, `#668B7F` | 2.5 to 5.0 | 0.35 |
| +0.38 | `Kit.Crescent` (cut 2, CCW) | `slash_crescent_core`, `slash_crescent_rim` | `#252B30`, `#FFD27A`, `#FFFBEA` | 15 radius, 170 deg | 0.20 |
| +0.38 | `Kit.CrossFlash` | `slash_line_core`, `slash_line_glow` | `#252B30`, `#5FE0B9` | 16 across cut 1 plane | 0.06 |
| +0.40 | `Kit.Sparks` | `spark_streak`, `shard_a` | `#EFFFF8`, `#FFD27A`, `#252B30` | 0.8 to 2.0 (16 particles) | 0.35 |

- **Screen and camera:** World flash only. On hit only: cut 1 shake `0.25 studs` (`0.12 s`), cut 2 shake `0.38 studs` (`0.18 s`).
- **Sound beats:** `-0.45 s` spinning pole air rush; `0.00 s` first blade snap; `+0.22 s` sharp reversal whistle; `+0.38 s` heavier second steel cut with a short bronze bell tail.
- **Server cue:** Needs `BossStrike` with missing `pulse` field (1 or 2) so cut 2 flips spin direction and shifts to the gold-jade highlight. Repeat `Telegraph` also needs `radius, x, z` (`BossAttackService.luau:387`).

### 1.4 PrayerBeads (Phase 1)

- **Code location:** `BossAttackCatalog.luau:24`, `BossHazards.luau:13-30,54-66`, `ShenPresentation.luau:118-154,365-368,411-432`. **Current quality:** Q3.
- **Move data:** `Barrage`, windup `1.10 s`, 7 beads in a fan (`Fan = true`, `Rise = 5`, `Speed = 34 studs/s`, `Radius = 90 studs`), blockable/deflectable.
- **Reference beat:** `ref08` 1.1 to 1.6 s (muzzle flash and ring wake along projectile path) + `ref04` 2.8 to 4.9 s (halo ring launch). Code travel speed (`34 studs/s`, up to `2.65 s` flight) is slower than `ref08` (`100 studs/s`), so wake rings spawn every `0.14 s` instead of `0.05 s`.
- **Warning:** At `-1.10 s`, seven wooden beads rise into an arc around Shen's free hand (`BeadHand`) backed by a vertical jade-bronze seal ring (`seal_decal`, 5 studs across) that snaps tighter at `-0.15 s`. No floor circle needed because beads home; the hand arc and rising clicks carry the warning.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.10 | `Kit.Gather` | `seal_decal`, `spark_streak` | `#877151`, `#5FE0B9` | 5.5 hand fan arc | 1.10 |
| -0.95 | `Kit.Orb` (7 wood beads) | `glow_disc`, `bubble_rim` | `#668B7F`, `#5FE0B9` around wood bead | 0.55 bead + 1.2 rim | 1.10 + flight |
| 0.00 | `Kit.Flare` (launch fan) | `flare4`, `impact_star` | `#EFFFF8`, `#5FE0B9`, `#252B30` | 3.0 per bead slot | 0.10 |
| +0.05 to flight end | `Kit.Orb` (wake) | `wind_ring`, `brush_stroke` | `#5FE0B9`, `#252B30` | 1.4 to 2.8 ring every 0.14 s | 0.30 per ring |
| On bead hit | `Kit.Flare` + `Kit.Sparks` | `impact_star`, `spark_streak`, `lotus_petal_4x4` | `#EFFFF8`, `#5FE0B9`, `#877151` | 3.2 burst + 6 sparks + 3 petals | 0.25 |

- **Screen and camera:** Clean screen (rule 12). On hit only: micro-shake `0.18 studs` (`0.08 s`).
- **Sound beats:** `-0.95`, `-0.60`, `-0.32 s` escalating wood-bead clicks with rising tension hum; `0.00 s` crisp breathy launch burst and high jade chime; on hit: sharp dry wood-stone crack.
- **Server cue:** Uses existing `Telegraph` + `BossHazard` + `BossProjectile` (`index, x, y, z, attack, move, target, state`). All fields needed are present.

### 1.5 AbbotSweep (Abbot's Sweep, Phase 1)

- **Code location:** `BossAttackCatalog.luau:25`, `BossAttackService.luau:185,357-361`, `ShenPresentation.luau:369-371`. **Current quality:** Q2.
- **Move data:** `PerilousSweep`, windup `1.00 s`, radius `16 studs`, clearance height `5 studs` (`BossAttackService.luau:358`), unblockable (Double Jump counter).
- **Reference beat:** `ref01` 3.0 to 3.2 s (wide low horizontal slash wave with dark ink blobs) + `ref08` 0.1 to 0.4 s (twin ground-hugging spinning crescents).
- **Warning:** Double-lined floor seal (`seal_decal`, radius 16 studs) at `-1.00 s` with a low horizontal brush ring closing inward to show a ground-level sweep (jumpable height clearly kept under waist level).
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.00 | `Kit.BrushTelegraph` | `seal_decal`, `shock_ring` | `#877151`, `#252B30` | 16 radius | 1.00 |
| -0.16 | `Kit.Crescent` (blade trail) | `brush_stroke`, `brush_stroke_glow` | `#252B30`, `#668B7F`, `#5FE0B9` | 2.2 height along blade | 0.46 |
| 0.00 | `Kit.Crescent` (360 low) | `slash_crescent_core`, `slash_crescent_rim` | `#252B30`, `#5FE0B9`, `#EFFFF8` | 16 radius, y = 1.5 | 0.24 |
| +0.02 | `Kit.ShockRing` (2 partial arcs) | `shock_ring_broken` | `#EFFFF8`, `#668B7F` | 6 to 17 radius, y = 0.6 | 0.28 |
| +0.04 | `Kit.ToonSmoke` | `smoke_toon_4x4`, `ink_splash` | `#252B30`, `#877151` | 2.5 to 5.5 floor dust ring | 0.45 |
| +0.05 | `Kit.Drift` | `lotus_petal_4x4` | `#EFFFF8`, `#668B7F` | 0.6 (12 petals swept low) | 0.65 |

- **Screen and camera:** Clean screen. On hit only: shake `0.35 studs`, decay `0.16 s`.
- **Sound beats:** `-0.72 s` low robe sweep and foot plant; `-0.16 s` deep heavy pole air cut; `+0.02 s` bronze bell graze and stone dust hiss.
- **Server cue:** Needs `BossStrike` from `BossAttackService.strike`. Planned fields (`move, kind, at, x, y, z, yaw, radius, height, hits`) carry everything needed.

### 1.6 Feint and Flourish (Phase 1 and Phase 2)

- **Code location:** `BossEncounterRules.luau:104`, `BossAttackService.luau:192-200`, `ShenPresentation.luau:404-407`. **Current quality:** Q1.
- **Move data:** `Feint` (`Length = 1.05 s`, `Contact = 0.52 s`), `Flourish` (`Length = 1.60 s`, `Contact = 0.60 s`). No warning, no hitbox.
- **Reference beat:** `ref01` 1.7 to 2.2 s (neutral non-emissive wind rings with no neon colour). Fits a non-damaging fake-out: players should see clean physical air motion without mistaking it for an active perilous flash.
- **Warning:** None by design (`BossAttackService.luau:191`).
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.10 | `Kit.Crescent` (subtle trail) | `brush_stroke` | `#252B30`, `#B7C6CA` (P1) or `#9E4041` dim (P2) | 1.1 width | 0.24 |
| 0.00 (at Contact) | `Kit.Dash` (air ring) | `wind_arcs` | `#B7C6CA` (LightEmission 0) | 7 around glaive | 0.28 |
| +0.04 | `Kit.ToonSmoke` | `smoke_toon_4x4` | `#877151` (very low opacity) | 2.0 to 3.5 foot puff | 0.30 |

- **Screen and camera:** None.
- **Sound beats:** `-0.12 s` dry steel air whoosh (lighter in P1, heavier in P2); `0.00 s` muted cloth snap, no metallic impact ring.
- **Server cue:** Uses existing `BossSwing` (`move, impact`). Carries everything needed; client reads `AsuraBossPhase` attribute for phase tint.

### 1.7 BloodWave (Phase 2)

- **Code location:** `BossAttackCatalog.luau:28`, `BossAttackService.luau:409-411`, `BossHazards.luau:83-89`, `ShenPresentation.luau:226-272,378-381,408-410`. **Current quality:** Q3.
- **Move data:** `Shockwave`, windup `1.10 s`, radius `90 studs`, speed `38 studs/s` (`2.37 s` wave travel; total `3.47 s`), height `7 studs`, `Element = Blood`, unblockable (Air Glide counter).
- **Reference beat:** `ref03` 0.8 to 4.6 s (dark-rimmed spiral charge, 1-frame release diamond, ink-crested blast wave, cooling floor scar). Code expands radially at `38 studs/s` for `2.37 s` (longer than `ref03`'s `0.4 s` directional cone), so the travelling front uses staggered partial arcs kept low (`<= 0.7 studs` crest height) so Shen's feet and player footing stay clear (`ShenPresentation.luau:234`).
- **Warning:** At `-1.10 s`, `Kit.BrushTelegraph` stamps `seal_decal` across the full `90 stud` hit radius (`BossEffects.luau:185`), paired with an inward crimson-ink spiral (`ref03` charge) tightening on the blade tip until `-0.12 s`. Because total duration exceeds 3 s (rule 13), an opening ink ring at `-1.10 s` matches a fading outer ink ring at `+2.37 s`.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.10 | `Kit.BrushTelegraph` | `seal_decal`, `shock_ring` | `#9E4041`, `#1A0B0E` | 90 radius | 1.10 |
| -0.80 | `Kit.Gather` | `spiral`, `brush_stroke` | `#1A0B0E`, `#FF3B4E` | 12 to 2 around blade | 0.72 |
| 0.00 | `Kit.Flare` (release) | `diamond_burst`, `impact_star` | `#FFE3E6`, `#FF3B4E`, `#1A0B0E` | 14 at slam point | 0.08 |
| 0.00 | `Kit.GroundPlate` | `crack_decal`, `crack_decal_glow` | `#1A0B0E`, `#FF3B4E` | 18 at slam point | 2.40 |
| 0.00 to +2.37 | `Kit.ShockRing` (3 staggered arcs on server front) | `shock_ring_broken`, `brush_stroke_glow` | `#FFE3E6` leading edge, `#FF3B4E` mid, `#1A0B0E` tail | 2 to 90 radius (38 studs/s), height 0.65 | 2.37 |
| 0.00 to +2.37 | `Kit.Shards` (low wave crests along front) | `shard_a`, `shard_b` | `#1A0B0E` tip, `#FF3B4E` base | 1.8 tall along active ring | 0.35 each |
| +0.05 to +2.45 | `Kit.ToonSmoke` | `smoke_toon_4x4`, `ink_splash` | `#1A0B0E`, `#9E4041` | 3.5 to 7.0 trailing front | 0.60 |
| +2.37 | `Kit.ShockRing` (bookend close) | `shock_ring` | `#1A0B0E`, `#9E4041` | 90 radius fade-out | 0.35 |

- **Screen and camera:** Signature Phase 2 move (rule 6). At `0.00 s`: `Kit.Flash` 1-frame crimson-ink luminance lift (`+0.25`, respects `EffectsPreference`), `Kit.Shake` `0.65 studs` decaying over `0.32 s`, FOV punch `+5 deg` over `0.06 s`. No full-screen colour flood.
- **Sound beats:** `-0.80 s` iron blade scrape along stone; `-0.50 s` low guttural exhale and rising wind suction; `0.00 s` bowed-metal sub-bass detonation; `+0.10 to +2.37 s` rushing tearing tide sweeping outward across stone.
- **Server cue:** Uses `Telegraph` + `BossHazard` (`move, start, kind, radius, speed, element, x, y, z`). All required fields exist.

### 1.8 GuandaoSkyfall (Phase 2)

- **Code location:** `BossAttackCatalog.luau:29`, `BossAttackService.luau:187-189,409-411`, `BossMotion.luau:172`, `ShenPresentation.luau:179-198,382-389`. **Current quality:** Q3.
- **Move data:** `Leap`, windup `1.50 s`, `Motion = Aerial` (arc height `28 studs`), radius `28 studs`, wave speed `45 studs/s` (`0.62 s` wave), unblockable (Air Glide counter).
- **Reference beat:** `ref04` 0.0 to 2.2 s (radial dark crystal/stone spike crown eruption) + `ref07` 2.8 to 3.3 s (dark explosion dome and billowing dust). Fits an aerial drop landing into a 28-stud shard crown.
- **Warning:** At `-1.50 s`, `Kit.BrushTelegraph` stamps `seal_decal` (`radius = 28 studs`) at landing `aim`, with an inner ring closing over `1.50 s`. At `-1.50 s`, Shen's takeoff drops a `wind_ring` dust puff, and a falling crimson-ink streak tracks his descent from `-0.45 s` to `0.00 s`.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.50 | `Kit.BrushTelegraph` | `seal_decal`, `shock_ring` | `#9E4041`, `#1A0B0E` | 28 radius at aim | 1.50 |
| -1.50 | `Kit.Dash` (takeoff) | `wind_ring`, `smoke_toon_4x4` | `#1A0B0E`, `#9E4041` | 10 ring at takeoff | 0.40 |
| -0.45 | `Kit.Crescent` (descent streak) | `energy_strip`, `brush_stroke` | `#FF3B4E`, `#1A0B0E` | 4 width x 28 vertical | 0.48 |
| 0.00 | `Kit.Flash` + `Kit.Flare` | `impact_star`, `impact_star_glow` | `#FFE3E6`, `#FF3B4E`, `#1A0B0E` | 22 burst at landing | 0.14 |
| 0.00 | `Kit.GroundPlate` | `star_decal`, `crack_decal`, `crack_decal_glow` | `#1A0B0E`, `#FF3B4E`, `#D18A56` | 30 crater plate | 2.60 |
| +0.02 | `Kit.Shards` (14 angled spikes) | `shard_a`, `shard_b`, `shard_c` | `#1A0B0E` core, `#FF3B4E` edge | 8 to 14 tall, tilted 40 deg | 0.90 |
| +0.04 | `Kit.ShockRing` (2 staggered arcs) | `shock_ring_broken` | `#FFE3E6`, `#FF3B4E` | 4 to 28 radius (45 studs/s) | 0.62 |
| +0.05 | `Kit.ToonSmoke` + `Kit.Debris` | `smoke_toon_4x4`, `shard_c` | `#252B30`, `#9E4041` | 5 to 12 billows + 14 rock chunks | 1.10 |

- **Screen and camera:** Signature slam (rule 6). `0.00 s`: `Kit.Flash` 1-frame brightness lift (`+0.30`), `0.04 s` hitstop on struck player only, `Kit.Shake` `0.75 studs` decaying over `0.30 s`, FOV punch `+6 deg`.
- **Sound beats:** `-1.45 s` heavy jump wind tear; `-0.45 s` downward whistling rush; `0.00 s` heavy stone slam and bowed-metal crack; `+0.15 s` tumbling basalt shards and settling ash.
- **Server cue:** Uses `Telegraph` (`x, y, z, radius, impact`) + `BossHazard` (`start, radius, speed, x, y, z`). All required fields exist.

### 1.9 CrimsonEmbrace (Phase 2)

- **Code location:** `BossAttackCatalog.luau:31`, `BossAttackService.luau:185,350,361`, `ShenPresentation.luau:390-401`. **Current quality:** Q2.
- **Move data:** `PerilousGrab`, windup `1.20 s`, radius `12 studs`, `Motion = Lunge`, unblockable (Slide Dash counter).
- **Reference beat:** `ref04` 9.3 to 11.7 s (binding chains snapping inward into a 1-frame ink lock). Fits a close-range corrupted grab that snaps crimson prayer-bead threads around the hand and target.
- **Warning:** At `-1.20 s`, `Kit.BrushTelegraph` stamps a tight 12-stud double seal (`seal_decal`) with three inward-pointing crimson chain markers closing toward the boss's reach, plus crimson threads coiling around `BeadHand` from `-0.60 s`.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.20 | `Kit.BrushTelegraph` | `seal_decal`, `brush_stroke` | `#9E4041`, `#1A0B0E` | 12 radius | 1.20 |
| -0.60 | `Kit.Gather` | `spark_streak`, `bead_chain` | `#9E4041`, `#FF3B4E`, `#1A0B0E` | 5 to 1 into BeadHand | 0.60 |
| -0.10 | `Kit.Flare` | `flare4`, `slash_line_core` | `#FFE3E6`, `#FF3B4E`, `#1A0B0E` | 4.5 claw flash at hand | 0.16 |
| 0.00 | `Kit.CrossFlash` (claw snap) | `slash_line_core`, `slash_line_glow`, `diamond_burst` | `#1A0B0E`, `#FF3B4E`, `#FFE3E6` | 12 snap burst | 0.10 |
| 0.00 (on hit) | `Kit.Lightning` (3 binding threads) | `bead_chain`, `brush_stroke_glow` | `#FF3B4E`, `#1A0B0E` | 0.5 width locking around target | 0.35 |
| +0.04 | `Kit.Sparks` + `Kit.ToonSmoke` | `spark_streak`, `smoke_toon_4x4` | `#FF3B4E`, `#1A0B0E` | 1.2 sparks + 4.0 ink puff | 0.40 |

- **Screen and camera:** On whiff: clean screen. On grab hit (`#hits > 0`, struck client only): `0.05 s` hitstop, `Kit.Flash` 1-frame crimson-ink tint (`+0.20`), `Kit.Shake` `0.55 studs` decaying over `0.24 s`.
- **Sound beats:** `-0.95 s` sharp inhaled breath; `-0.40 s` taut metallic bead-chain rattle; `-0.10 s` low snarl; `0.00 s` dry snapping lock clank (and heavy rib crunch if it connects).
- **Server cue:** Needs `BossStrike` from `BossAttackService.strike`. Planned fields (`move, kind, at, x, y, z, radius, hits`) carry everything needed; `hits` gates the target chain-bind visual.

### 1.10 RendingArc (Phase 2)

- **Code location:** `BossAttackCatalog.luau:32`, `BossAttackService.luau:185,354-361,381-393`, `ShenPresentation.luau:372-377`. **Current quality:** Q2.
- **Move data:** `PerilousCut`, windup `0.90 s`, `Pulses = { 0, 0.42, 1.05 }` (irregular 3-hit rhythm), radius `14 studs`, arc `160 deg`, deflectable.
- **Reference beat:** `ref01` 2.7 to 3.2 s (X-cut + wide wave + opaque ink blobs). Fits a jagged three-beat corrupted arc whose third delayed hit (`+1.05 s`) breaks into a crimson-black X-slash.
- **Warning:** 160 deg floor fan (`seal_decal`, radius 14 studs) closes over `0.90 s`. Follow-up arcs flash briefly at `+0.22 s` (for hit 2 at `+0.42 s`) and `+0.65 s` (for delayed hit 3 at `+1.05 s`).
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.90 | `Kit.BrushTelegraph` | `seal_decal`, `brush_stroke` | `#9E4041`, `#1A0B0E` | 14 radius (160 deg fan) | 0.90 |
| 0.00 (hit 1) | `Kit.Crescent` | `slash_crescent_core`, `slash_crescent_rim` | `#1A0B0E`, `#FF3B4E`, `#FFE3E6` | 14 radius, 160 deg | 0.16 |
| +0.42 (hit 2) | `Kit.Crescent` (reversed) | `slash_crescent_core`, `slash_crescent_rim` | `#1A0B0E`, `#FF3B4E`, `#FFE3E6` | 15 radius, 160 deg | 0.16 |
| +1.05 (hit 3) | `Kit.Crescent` + `Kit.CrossFlash` | `slash_crescent_core`, `slash_line_core`, `slash_line_glow` | `#1A0B0E`, `#FF3B4E`, `#FFE3E6` | 16 radius + 18 X-cut | 0.20 / 0.06 |
| +0.03, +0.45, +1.08 | `Kit.ToonSmoke` + `Kit.Sparks` | `smoke_toon_4x4`, `ink_splash`, `spark_streak` | `#1A0B0E`, `#9E4041`, `#FF3B4E` | 2.5 to 5.0 ink puffs + 10 sparks | 0.35 |

- **Screen and camera:** Clean screen on hits 1 and 2. On hit 3 (`+1.05 s`, struck client only): shake `0.40 studs` over `0.18 s`, world flash only.
- **Sound beats:** `-0.20 s` heavy blade drag; `0.00 s` sharp steel slash; `+0.42 s` fast backhand whip; `+0.80 s` rising breath; `+1.05 s` double-layered heavy cleave with metallic buzz.
- **Server cue:** Needs `BossStrike` with missing `pulse` index (1 to 3) to identify the heavier third hit. Repeat `Telegraph` needs `radius, x, z` (`BossAttackService.luau:387`).

### 1.11 PhantomDrift (Phase 2)

- **Code location:** `BossAttackCatalog.luau:33`, `BossAttackService.luau:185,354-361`, `ShenPresentation.luau:372-377`. **Current quality:** Q2.
- **Move data:** `PerilousCut`, windup `1.00 s`, radius `15 studs`, arc `150 deg`, `Motion = Lunge`, deflectable.
- **Reference beat:** `ref03` 0.7 to 2.5 s (corridor lunge telegraph + 1-frame release) + `ref01` 4.9 to 5.2 s (white-tinted speed cone and nested wind rings). Fits a fast closing lunge cut.
- **Warning:** At `-1.00 s`, `Kit.BrushTelegraph` draws a floor corridor (`cone_telegraph`, length from boss to aim, width 8 studs) ending in a 15-stud forward fan (`seal_decal`).
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.00 | `Kit.BrushTelegraph` | `cone_telegraph`, `seal_decal` | `#9E4041`, `#1A0B0E` | 8 wide corridor + 15 fan | 1.00 |
| -0.35 | `Kit.Dash` (lunge wake) | `wind_ring`, `brush_stroke` | `#1A0B0E`, `#FF3B4E` | 8 to 14 (3 rings along lunge) | 0.32 |
| 0.00 | `Kit.Crescent` | `slash_crescent_core`, `slash_crescent_rim` | `#1A0B0E`, `#FF3B4E`, `#FFE3E6` | 15 radius, 150 deg | 0.18 |
| 0.00 | `Kit.Flare` | `diamond_burst` | `#FFE3E6`, `#FF3B4E` | 10 at contact | 0.06 |
| +0.03 | `Kit.ToonSmoke` + `Kit.Drift` | `smoke_toon_4x4`, `lotus_petal_4x4` | `#1A0B0E`, `#9E4041` | 3.5 skid dust + 10 charred petals | 0.55 |

- **Screen and camera:** Clean screen. On hit only: directional shake `0.38 studs` decaying over `0.16 s`.
- **Sound beats:** `-0.40 s` sudden air-suck rush; `-0.12 s` hollow wind-tunnel crack; `0.00 s` crisp crimson steel cleave and gravel skid.
- **Server cue:** Needs `BossStrike` from `BossAttackService.strike`. Planned fields (`ox, oz, x, y, z, yaw, radius, arc, hits`) carry everything needed.

### 1.12 Phase 2 Transition: "The Sundered Host"

- **Code location:** `WorldDefinitions.luau:863-868`, `AIService.luau:820-850`, `BossHandoff.luau:11-13,32-34`, `ShenPresentation.luau:201-223,433-443`. **Current quality:** Q3.
- **Move data:** `BossPhase` cue: `Duration = 2.40 s`, `Reveal = 0.90 s` (P2 body swaps in at `+0.90 s`), `Shockwave` (`Windup = 1.60 s`, deferred by `BossHandoff.earliest` to `>= 2.45 s` after `BossPhase` so players regain control with `0.90 s` lead, `Radius = 22 studs`, unblockable).
- **Reference beat:** `ref02` 9.9 to 12.9 s (white-out silhouette cut into erupting streaked pillar and concentric ground shockwaves) + `ref06` 0.5 s (1-frame silhouette flip). Adapted to the code's `2.40 s` transition (`0.90 s` reveal) rather than `ref02`'s 16 s cutscene.
- **Warning:** `BossPhase` drives the `0.00 to 0.90 s` metamorphosis beat. The unblockable `22 stud` phase shockwave stamps `seal_decal` (`radius = 22 studs`) as soon as control returns (`+1.55 s` from `BossPhase`, closing over `0.90 s` to hit at `+2.45 s`).
- **Layer table (times relative to `BossPhase` start `t = 0.00`):**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Gather` | `spiral`, `spark_streak` | `#668B7F` fading to `#9E4041`, `#252B30` | 16 inward to chest | 0.85 |
| +0.86 | `Kit.Flash` + `Kit.SpeedLines` | `speedlines_radial` | `#FFE3E6` wash + `#1A0B0E` silhouette | full screen (2 frames) | 0.05 |
| +0.90 (Reveal) | `Kit.Pillar` | `energy_strip`, `brush_stroke_glow` | `#FFE3E6` core, `#FF3B4E` sheath, `#1A0B0E` ink ribs | 14 diameter x 85 height | 1.35 |
| +0.90 | `Kit.ShockRing` (2 concentric rings) | `shock_ring`, `shock_ring_broken` | `#FFE3E6`, `#FF3B4E`, `#877151` | 4 to 42 radius | 0.90 |
| +0.92 | `Kit.Debris` + `Kit.Drift` | `lotus_petal_4x4`, `shard_a` | `#9E4041`, `#877151`, `#1A0B0E` | 12 robe shreds, 7 broken beads, 18 petals | 1.30 |
| +1.55 (wave warn) | `Kit.BrushTelegraph` | `seal_decal`, `shock_ring` | `#FF3B4E`, `#1A0B0E` | 22 radius | 0.90 |
| +2.45 (wave hit) | `Kit.ShockRing` + `Kit.GroundPlate` | `shock_ring_broken`, `crack_decal_glow` | `#FFE3E6`, `#FF3B4E`, `#1A0B0E` | 22 radius wave + 24 cracks | 0.60 / 2.50 |

- **Screen and camera:** Phase change (rule 6). At `+0.86 s`: 2-frame white-crimson impact frame with Shen silhouetted in `#1A0B0E` (`Highlight`), `Kit.SpeedLines` (`speedlines_radial`) for `0.06 s`, camera shake `0.85 studs` decaying over `0.45 s`, FOV punch `-5 deg` during inhale then `+8 deg` on reveal. Reduced-flash turns off the 2-frame wash and keeps the pillar and seal.
- **Sound beats:** `0.00 s` falter cloth rustle; `+0.40 s` deep vacuum inhale; `+0.86 s` 40 ms silence drop; `+0.90 s` monstrous roar, snapping prayer-bead chord, and deep bowed-metal pillar boom; `+2.45 s` cracking shockwave thump.
- **Server cue:** `BossPhase` carries `{ boss, phase, duration, reveal, shot }`. The phase shockwave calls `AIService.scheduleShockwave` (`AIService.luau:840`), which today sends no `kind, x, z`, so it is HUD-only. The planned `AIService` telegraph fields (`kind, radius, x, z, impact`) fix the ground seal warning.

### 1.13 Phase 2 Periodic Shockwave (Dead Move)

- **Code location:** `WorldDefinitions.luau:869-873`, disabled by `BossRoster.luau:94` (`shen.Phases[2].Special = nil`). **Current quality:** Q0.
- **Status:** Dead move. Never fires in live code. Do not author or wire VFX for this row unless `BossRoster.luau:94` is re-enabled.

### 1.14 Intro / Entry (Grandmaster Shen)

- **Code location:** `AIService.luau:1712` (`BossIntro`), `BossHandoff.luau:11` (`Intro = 2.40 s`, `Blend = 0.35 s`). **Current quality:** Q0.
- **Reference beat:** `ref02` 7.9 to 9.8 s (stillness, subtle rim and ground line) + `ref04` 14.5 to 15.4 s (quiet pinpoint glint). Fits a disciplined opening shot without distracting from the banner and camera framing.
- **Warning:** None (players are protected through `Intro + Blend + Lead`).
- **Layer table (times relative to `BossIntro` cue `t = 0.00`):**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Drift` | `lotus_petal_4x4`, `smoke_toon_4x4` | `#668B7F`, `#B7C6CA` | 18 radius gentle incense drift | 2.40 |
| +1.10 | `Kit.GroundPlate` | `seal_decal` | `#877151` (faint) | 12 ring under Shen's stance | 1.30 |
| +1.65 | `Kit.Flare` | `flare4` | `#EFFFF8`, `#5FE0B9` | 3.0 pinpoint glint on glaive tip | 0.25 |

- **Screen and camera:** Uses existing `BossHandoff` camera shot; no extra shake or flash.
- **Sound beats:** `0.00 s` distant temple wind and low ash hush; `+1.65 s` single quiet bronze chime as the glaive settles into guard.
- **Server cue:** Existing `BossIntro` (`boss, title, phase, name, shot`) carries everything needed.

### 1.15 Deathblow Phase Break and Finish (Grandmaster Shen)

- **Code location:** `AIService.luau:1880-1888` (`BossFinish`), `CharacterService.luau:1096`, `GameFeelController.luau:221`. **Current quality:** Q1.
- **Reference beat:** `ref04` 15.5 to 16.5 s (1-frame stark ink starburst into wide anamorphic flare and orbiting ink shards) + `ref01` 2.7 s (X-cut). Fits a deathblow finish or phase-break execution.
- **Warning:** None (player-triggered on staggered boss).
- **Layer table (times relative to deathblow contact `t = 0.00`):**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Flash` + `Kit.SpeedLines` | `speedlines_radial`, `halftone` | `#252B30` ink on `#FFFBEA` (final) or `#FF3B4E` (phase break) | full screen (2 frames) | 0.06 |
| 0.00 | `Kit.CrossFlash` | `slash_line_core`, `slash_line_glow` | `#1A0B0E`, `#FF3B4E` or `#FFD27A` | 24 wide horizontal + 12 cross | 0.14 |
| +0.05 | `Kit.Flare` | `impact_star`, `flare4` | `#FFFBEA`, `#FF3B4E` | 16 starburst | 0.28 |
| +0.06 | `Kit.Shards` + `Kit.Drift` | `shard_a`, `lotus_petal_4x4` | `#252B30`, `#9E4041`, `#FFD27A` | 20 ink shards + 18 ash petals | 0.85 |
| +0.08 | `Kit.ShockRing` | `shock_ring_broken` | `#FFD27A`, `#252B30` | 3 to 26 radius | 0.45 |

- **Screen and camera:** Deathblow spectacle (rule 6). `0.08 s` hitstop (`GameFeelController` already runs `0.08 s`), 2-frame ink impact frame (`Kit.Flash` + `Kit.SpeedLines`), FOV `-8 deg` punch, shake `0.90 studs` over `0.35 s`.
- **Sound beats:** `-0.04 s` vacuum cut to silence; `0.00 s` deep bronze bell toll layered with sharp blade cleave; `+0.15 s` resonant crystalline shimmer and dispersing ash wind.
- **Server cue:** Final deathblow sends `BossFinish` (`boss`). Phase-break deathblows do not send `BossFinish`; they fire only the `CombatRules` `"Deathblow"` event. Add `phaseBreak = true` (or fire a `BossPhaseBreak` cue) if the client should trigger the full 2-frame ink burst on non-final boss deathblows too.

---

## 2. Venerable Baize (Drust, The Blood-Rimed Mute)

- **Region:** Frostmere Heads (Ossuary court, bright snow basin, 220 x 220 ring with four 30-stud frost pillars; `Overworld.luau:337-340`, `BossBodies.luau:190-199`).
- **Scale and weapon:** Scale 1.5 (quadruped beast, ~10 studs long in P1 `BaizeP1Sculpt`, ~9 studs wide paws in P2 `BaizeSculpt`; `BossRoster.luau:61`, `BossBodies.luau:33-54`), Unarmed (jaws and foreclaws).
- **Palette:** Storm and Frost + Asura Crimson veins (blood-rimed frost). Identity `#B7C6CA` (cold sky) and `#9E4041` (blood accent in P2 / grabs), glow `#9FD0FF` (frost) and `#FF3B4E` (blood-rime accent), core flash `#FFFFFF`, dark accent `#13203A` (deep blue) and `#252B30` (sumi ink). Because the Ossuary court is bright snow, every frost shape uses `*_inked` variants (rule 9).
- **Primary refs:** `ref08` (Frostmere frost kit: star decal, 8 faceted ice spikes, orbiting crescents, dark-ink contrast whip, frosted dome), `ref01` (claw sweeps and ink puffs), `ref04` (bite/grab lock), `ref02` (phase break burst).

### 2.1 MeteorPounce (Frost Leap, Phase 1 and Phase 2)

- **Code location:** `BossAttackCatalog.luau:36`, `BossAttackService.luau:185-189,409-411`, `BossMotion.luau:203-210`, `BossHazards.luau:67-81`, `BossEffects.luau:187,191-195`. **Current quality:** Q1.
- **Move data:** `Leap`, `Element = Frost`, `Motion = Pillar` (`0-30%` rise to 30-stud column, `30-65%` perch hold, `65-100%` pounce dive), windup `2.10 s`, radius `100 studs`, speed `32 studs/s`, height `9 studs`, active frost zone duration `2.60 s` (total `4.70 s`), unblockable (Air Glide counter).
- **Reference beat:** `ref08` 0.0 to 1.0 s (frost star floor decal, dark-indigo contrast whip, spinning crescents, 8 faceted ice spikes, 6-point snowflakes). Code windup (`2.10 s`) and active frost floor (`2.60 s`) are much longer than `ref08`'s `0.8 s` burst, so the seal closes across the full `2.10 s` leap and the spike crown holds for the `2.60 s` active hazard before dissolving into cold mist (bookended by opening and closing frost rings per rule 13).
- **Warning:** At `-2.10 s`, `Kit.BrushTelegraph` stamps `seal_decal_inked` across the landing zone (outer ring at `100 studs`, inner ring closing inward to `0.00 s`) plus rising perimeter frost mist columns at the 100-stud edge so players read the safe air-glide or exit boundary on white snow. While perched (`-1.47 to -0.74 s`), a frost gather (`spiral`) spins under Baize's paws; during the dive (`-0.74 to 0.00 s`), three `wind_ring` wakes trail the fall.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -2.10 | `Kit.BrushTelegraph` | `seal_decal_inked`, `shock_ring_inked` | `#252B30` ink, `#877151` rim, `#9FD0FF` fill | 100 radius | 2.10 |
| -1.47 (perch hold) | `Kit.Gather` | `spiral`, `snowflake6_inked` | `#13203A`, `#9FD0FF`, `#FFFFFF` | 16 swirl on pillar top | 0.75 |
| -0.74 (dive) | `Kit.Dash` | `wind_ring`, `spark_streak` | `#B7C6CA`, `#9FD0FF`, `#13203A` | 12 to 18 (4 rings on dive) | 0.45 |
| 0.00 | `Kit.Flash` + `Kit.Flare` | `impact_star_inked`, `impact_star_glow` | `#FFFFFF` core, `#9FD0FF` rim, `#13203A` ink | 36 burst at landing | 0.16 |
| +0.06 | `Kit.GroundPlate` | `star_decal_inked`, `crack_decal`, `crack_decal_glow` | `#252B30` ink, `#B7C6CA`, `#9FD0FF` | 100 frost floor plate (replaces flat cylinder) | 2.60 |
| +0.08 | `Kit.Crescent` (ink contrast whip) | `slash_crescent_core` | `#252B30` (LightEmission 0) | 26 single-frame whip | 0.08 |
| +0.10 | `Kit.Crescent` (2 spinning rings) | `slash_crescent_inked`, `slash_crescent_rim` | `#FFFFFF`, `#9FD0FF`, `#13203A` | 48 diameter spinning 360 deg | 0.65 |
| +0.12 | `Kit.Shards` (8 outer + 8 inner ice spikes) | `shard_a_inked`, `shard_b_inked`, `shard_c_inked` | `#252B30` base, `#B7C6CA` body, `#9FD0FF` tip | 16 to 24 tall, tilted 45 deg around 28 and 72 radii | 2.45 (shrink/sink last 0.35 s) |
| +0.14 to +2.60 | `Kit.Drift` + `Kit.ToonSmoke` | `snowflake6_inked`, `cross_star_inked`, `smoke_toon_4x4` | `#FFFFFF`, `#9FD0FF`, `#13203A` | 100 frost mist + 32 graphic snowflakes | 2.50 |
| +2.60 (bookend close) | `Kit.ShockRing` | `shock_ring_inked` | `#13203A`, `#B7C6CA` | 100 shrinking inward fade | 0.35 |

- **Screen and camera:** Signature boss leap (rule 6). `0.00 s`: `Kit.Flash` 1-frame cold-white pulse (`+0.25`), `Kit.Shake` `0.75 studs` decaying over `0.32 s`, FOV punch `+6 deg`. No screen-blocking whiteout on snow.
- **Sound beats:** `-2.10 s` heavy paw spring and snow burst; `-1.47 s` scraping stone perch and whistling frost inhale; `-0.74 s` diving wind roar; `0.00 s` deep glacier crack and sub-bass impact; `+0.12 s` eight sharp crystal-emergence crunches; `+0.40 to +2.60 s` crackling frozen wind hiss and tinkling ice chimes.
- **Server cue:** Uses `Telegraph` (`x, y, z, ox, oz, radius, impact, element`) + `BossHazard` (`start, radius, duration, element, x, y, z`). Optional missing field: `Telegraph` does not include the chosen pillar coordinates (`px, py, pz`), so the perch swirl tracks Baize's `HumanoidRootPart` position while perched (`t = -1.47 to -0.74 s`).

### 2.2 FeralClaws (Phase 1 and Phase 2)

- **Code location:** `BossAttackCatalog.luau:37`, `BossAttackService.luau:185,357-361`. **Current quality:** Q1 (telegraph ring only, nothing at impact).
- **Move data:** `PerilousSweep`, windup `0.90 s`, radius `18 studs`, clearance height `5 studs`, unblockable (Double Jump counter).
- **Reference beat:** `ref01` 2.7 to 3.2 s (sharp multi-claw ink-core arc with snow dust) + `ref08` 0.2 to 0.4 s (low frost crescent).
- **Warning:** At `-0.90 s`, `Kit.BrushTelegraph` stamps `seal_decal_inked` (`radius = 18 studs`) with a low double-ring rim closing inward over `0.90 s`, while frost motes gather on Baize's foreclaws.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.90 | `Kit.BrushTelegraph` | `seal_decal_inked`, `shock_ring_inked` | `#252B30`, `#877151`, `#9FD0FF` | 18 radius | 0.90 |
| -0.35 | `Kit.Gather` | `spark_streak`, `snowflake6_inked` | `#9FD0FF`, `#252B30` | 5 into foreclaws | 0.35 |
| 0.00 | `Kit.Crescent` (3 stacked claw arcs) | `slash_crescent_inked`, `slash_crescent_core` | `#252B30` ink core, `#9FD0FF` rim (`#FF3B4E` tips in P2) | 18 radius, y = 1.8 to 3.2 | 0.20 |
| +0.02 | `Kit.Sparks` + `Kit.Shards` | `spark_streak`, `shard_a_inked` | `#FFFFFF`, `#9FD0FF`, `#13203A` | 14 frost splinters flung low | 0.32 |
| +0.03 | `Kit.ToonSmoke` | `smoke_toon_4x4` | `#B7C6CA`, `#252B30` | 4 to 8 kicked snow cloud | 0.45 |

- **Screen and camera:** Everyday boss sweep (rule 12). No screen wash. On hit only: shake `0.38 studs` over `0.16 s`.
- **Sound beats:** `-0.60 s` low guttural throat scrape and paw dig; `-0.12 s` triple air rip; `0.00 s` sharp ice-claw tear and wet snow spray.
- **Server cue:** Needs `BossStrike` from `BossAttackService.strike` (no impact cue fires today). Planned fields (`move, kind, at, x, y, z, yaw, radius, height, hits`) carry everything needed; client reads `AsuraBossPhase` to add the P2 blood-rime claw tip tint.

### 2.3 RidgeMaw (Phase 1 and Phase 2)

- **Code location:** `BossAttackCatalog.luau:38`, `BossAttackService.luau:185,350,361`. **Current quality:** Q1 (telegraph ring only, nothing at impact).
- **Move data:** `PerilousGrab`, windup `1.15 s`, radius `13 studs`, 3D distance check (`delta.Magnitude <= 13`), unblockable (Slide Dash counter).
- **Reference beat:** `ref04` 0.8 to 2.2 s (converging crystal fang snap) + `ref01` 0.2 to 0.5 s (crimson-ink bite flash). Fits a beast jaw clamp that needs crisp fang geometry in daylight snow.
- **Warning:** At `-1.15 s`, `Kit.BrushTelegraph` draws `seal_decal_inked` (`radius = 13 studs`) with two opposing curved jaw-arc marks pinching shut at `0.00 s`. Blood-rime mist vents from Baize's jaws from `-0.55 s`.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.15 | `Kit.BrushTelegraph` | `seal_decal_inked`, `wind_arcs` | `#252B30`, `#9E4041`, `#9FD0FF` | 13 radius (pinching arcs) | 1.15 |
| -0.55 | `Kit.ToonSmoke` | `smoke_toon_4x4`, `cross_star_inked` | `#B7C6CA`, `#9E4041` | 4 breath mist at jaws | 0.55 |
| 0.00 | `Kit.Shards` (upper/lower jaw fang snap) | `shard_a_inked`, `shard_b_inked` | `#252B30` core, `#FFFFFF` tip, `#FF3B4E` rim | 10 clamp cage at muzzle | 0.22 |
| 0.00 | `Kit.CrossFlash` | `slash_line_core`, `diamond_burst_inked` | `#1A0B0E`, `#FF3B4E`, `#FFFFFF` | 13 bite cross | 0.08 |
| +0.03 | `Kit.Sparks` + `Kit.ToonSmoke` | `spark_streak`, `smoke_toon_4x4` | `#FF3B4E`, `#9FD0FF`, `#252B30` | 16 sparks + 6 snow burst | 0.40 |

- **Screen and camera:** On whiff: clean screen. On grab hit (`#hits > 0`, struck client only): `0.05 s` hitstop, `Kit.Flash` 1-frame blood-frost contrast snap (`+0.22`), `Kit.Shake` `0.55 studs` over `0.24 s`.
- **Sound beats:** `-0.80 s` wet freezing inhale; `-0.20 s` jaw hinge creak; `0.00 s` loud bone-and-ice snap crunch.
- **Server cue:** Needs `BossStrike` from `BossAttackService.strike` (no impact cue fires today). Planned fields (`move, kind, at, x, y, z, yaw, radius, hits`) carry everything needed.

### 2.4 Phase Change: "Vow Unmade" (Venerable Baize)

- **Code location:** `BossRoster.luau:47,52-53`, `BossEncounterRules.luau:6-9` (`PhaseCover`: `Begin 0.12`, `Closed 0.56`, `Open 0.99`, `Ends 1.19`; `PhaseReveal = 0.76 s`), `AIService.luau:838-840`, `BossEffects.luau:82-111`. **Current quality:** Q2 (single Ice ball shell).
- **Move data:** `Duration = 2.80 s`, `Reveal = 0.76 s` (P2 sculpt swaps inside the closed frost shell), `Shockwave` (`Windup = 1.80 s`, deferred to `>= 2.45 s` by `BossHandoff.earliest`, `Radius = 32 studs`, unblockable).
- **Reference beat:** `ref08` 1.5 to 2.3 s (translucent frosted dome + 1-frame dark-ink whip + frost lightning + cross-stars) + `ref04` 0.8 to 2.2 s (faceted shard shatter). Replaces the plain Ice ball Part with a layered frost-and-blood crystal shell that cracks open at `0.99 s`.
- **Warning:** Shell closes from `+0.12 s` to `+0.56 s` and shatters open from `+0.99 s` to `+1.19 s`. At `+1.55 s` (control return), `Kit.BrushTelegraph` stamps `seal_decal_inked` (`radius = 32 studs`) closing to the shockwave impact at `+2.45 s`.
- **Layer table (times relative to `BossPhase` start `t = 0.00`):**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| +0.12 | `Kit.Vortex` (freezing shell) | `spiral`, `bubble_rim`, `crack_decal` | `#13203A` ink veins, `#9FD0FF` frost, `#9E4041` blood frost | 3 to 18 dome covering rig | 0.87 (holds closed 0.56 to 0.99) |
| +0.56 | `Kit.Lightning` (frost cracks) | `lightning_a`, `lightning_b` | `#FFFFFF`, `#9FD0FF`, `#FF3B4E` | 18 crawling arcs on shell | 0.43 |
| +0.99 (shatter) | `Kit.Flash` + `Kit.SpeedLines` | `speedlines_radial`, `diamond_burst_inked` | `#FFFFFF`, `#9FD0FF`, `#13203A` | full screen (2 frames) | 0.05 |
| +0.99 | `Kit.Shards` (shell burst) | `shard_a_inked`, `shard_b_inked`, `shard_c_inked` | `#252B30`, `#9FD0FF`, `#FF3B4E` | 20 jagged crystal plates outward | 0.75 |
| +1.01 | `Kit.Crescent` + `Kit.Drift` | `slash_crescent_core`, `snowflake6_inked`, `cross_star_inked` | `#252B30`, `#FFFFFF`, `#9FD0FF` | 24 ink whip + 28 frost motes | 0.90 |
| +1.55 (wave warn) | `Kit.BrushTelegraph` | `seal_decal_inked`, `shock_ring_inked` | `#252B30`, `#9FD0FF`, `#FF3B4E` | 32 radius | 0.90 |
| +2.45 (wave hit) | `Kit.ShockRing` + `Kit.Shards` | `shock_ring_inked`, `shard_a_inked`, `smoke_toon_4x4` | `#FFFFFF`, `#9FD0FF`, `#252B30` | 32 radius frost wave + low spikes | 0.70 |

- **Screen and camera:** Phase change (rule 6). At `+0.99 s`: 2-frame ink-frost shatter flash (`+0.30`), `Kit.Shake` `0.85 studs` decaying over `0.40 s`, FOV punch `+7 deg`.
- **Sound beats:** `+0.12 s` rapid freezing crackle as ice encases the beast; `+0.56 s` muffled heartbeat and creaking ice pressure; `+0.99 s` explosive glacier shatter and beast roar; `+2.45 s` ground-cracking frost shockwave.
- **Server cue:** `BossPhase` carries `{ boss, phase, duration, reveal, shot }`. `BossEffects.luau:147` currently skips `BossPhase` bloom for Baize and runs `phaseCover` separately; replace `phaseCover` with this VfxKit sequence. The phase shockwave needs the planned `AIService` telegraph fields (`kind, radius, x, z, impact`).

### 2.5 Intro / Death (Venerable Baize)

- **Code location:** `AIService.luau:1712` (`BossIntro`), `AIService.luau:1888` (`BossFinish`), `BossEffects.luau:136` (`BossDefeated`). **Current quality:** Q1.
- **Reference beat:** `ref08` 1.9 to 2.3 s (cold mist and cross-stars for intro) + `ref04` 15.5 to 16.5 s (burst and dissipating shards for death).
- **Warning:** None.
- **Layer table (Intro at `BossIntro t = 0.00`; Death at `BossFinish / BossDefeated t = 0.00`):**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| Intro 0.00 | `Kit.ToonSmoke` + `Kit.Drift` | `smoke_toon_4x4`, `snowflake6_inked` | `#B7C6CA`, `#13203A` | 22 cold breath & snow swirl | 2.40 |
| Intro +1.40 | `Kit.Flare` | `cross_star_inked` | `#FFFFFF`, `#9FD0FF` | 3.0 eye/mane glint | 0.35 |
| Death 0.00 | `Kit.Flash` + `Kit.Shards` | `impact_star_inked`, `shard_a_inked` | `#FFFFFF`, `#9FD0FF`, `#252B30` | 24 frost-rime shatter | 0.85 |
| Death +0.10 | `Kit.Drift` + `Kit.ShockRing` | `snowflake6_inked`, `cross_star_inked`, `shock_ring_inked` | `#B7C6CA`, `#9FD0FF`, `#877151` | 30 fading frost ring + rising crystals | 1.60 |

- **Screen and camera:** Intro uses `BossHandoff` camera only. Death uses shared Boss Death impact frame and finish shot (see Section 7.2).
- **Sound beats:** Intro: cold howling mountain wind and low frosty exhalation. Death: cracking ice-melt collapse, distant mournful bell, and fading snow wind.
- **Server cue:** `BossIntro`, `BossFinish`, and `BossDefeated` carry all required fields.

---

## 3. Slumbering Titan (Cairn, The Unwoken Colossus)

- **Region:** The Bellwood underground ruined temple ("Underhall", mossed stone colossus over roots, 180 x 180 arena; `Overworld.luau:341-346`, `BossRoster.luau:62`).
- **Scale and weapon:** Scale 3.0 (~18 studs tall, standing root at Y + 9, swinging fist reaches ~10.65 studs ahead; `BossRoster.luau:62,75-81`, `BossBodies.luau:55-70`), single phase, no `GapCloser`, Unarmed (stone fists).
- **Palette:** Ember and Bronze (stone, earth, forge heat). Identity `#D18A56` (ember) and `#877151` (aged stone-bronze, never green), glow `#FFB066` (molten orange), core flash `#FFF3DC`, dark accent `#252B30` (sumi basalt ink).
- **Primary refs:** `ref08` (radial shard burst, ground star plate, staggered shock arcs, sinking shards), `ref07` (heavy chunky dust clouds), `ref04` (chain/hand lock for CryptHand), `ref06` (boiling cracked floor and sawtooth eruption for MagmaWake).

### 3.1 WorldTremor (x2 Rings)

- **Code location:** `BossAttackCatalog.luau:41`, `BossAttackService.luau:185,409-411`, `BossHazards.luau:83-89`, `BossEffects.luau:185-187,200-213`. **Current quality:** Q1 (defaults to red because `COLORS` has no `Earth` entry; no camera shake).
- **Move data:** `Shockwave`, `Element = Earth`, windup `1.50 s`, `Repeats = 2`, `Interval = 1.15 s`, radius `240 studs`, speed `30 studs/s` (`8.00 s` travel per wave; total `10.65 s`), height `11 studs`, unblockable (Air Glide counter).
- **Reference beat:** `ref08` 4.9 to 5.6 s (star plate, radial shards, staggered partial shock arcs, shards sinking) + `ref07` 2.9 to 4.6 s (billowing dust ring). Code waves travel out to `240 studs` over `8.00 s` (much longer than `ref08`'s `0.7 s`), so the shard ridge rises and sinks along the active wave front at `30 studs/s`, bookended by an opening ground seal at `-1.50 s` and a cooling outer ring at wave end (rule 13).
- **Warning:** At `-1.50 s`, `Kit.BrushTelegraph` stamps a dark basalt-bronze seal (`seal_decal`, 42 studs immediate slam crater + hairline outer warning ring at 240 studs) with two inner closing rings (ring 1 closes at `0.00 s`, ring 2 at `+1.15 s`). Ember fissures crawl under the Titan's raised fists during the last `0.50 s`.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.50 | `Kit.BrushTelegraph` | `seal_decal`, `shock_ring` | `#877151`, `#252B30`, `#D18A56` | 42 inner + 240 outer ring | 1.50 |
| -0.50 | `Kit.Gather` + `Kit.Lightning` | `spark_streak`, `crack_decal_glow` | `#FFB066`, `#252B30` | 18 crawling cracks under fists | 0.50 |
| 0.00 & +1.15 (slam 1 & 2) | `Kit.Flash` + `Kit.Flare` | `impact_star`, `impact_star_glow` | `#FFF3DC`, `#FFB066`, `#252B30` | 34 burst at fist strike | 0.14 |
| 0.00 & +1.15 | `Kit.GroundPlate` | `star_decal`, `crack_decal`, `crack_decal_glow` | `#252B30` basalt, `#FFB066` cooling to `#877151` | 48 crater plate | 5.00 |
| 0.00 & +1.15 | `Kit.Shards` (impact ring) | `shard_a`, `shard_b`, `shard_c` | `#252B30` stone, `#D18A56` hot edge | 16 slabs, 9 to 16 tall | 1.20 (sink last 0.40 s) |
| 0.00 to +8.00 (wave 1) & +1.15 to +9.15 (wave 2) | `Kit.ShockRing` (3 partial arcs per wave on server front) | `shock_ring_broken`, `brush_stroke_glow` | `#FFF3DC` leading edge, `#FFB066` rim, `#252B30` ink tail | 12 to 240 radius (30 studs/s), height 1.2 | 8.00 per wave |
| Active front | `Kit.Shards` + `Kit.ToonSmoke` | `shard_b`, `smoke_toon_4x4` | `#252B30`, `#877151`, `#D18A56` | 5 to 9 rising stone fins + 10 dust billows riding front | 0.45 per ridge pulse |

- **Screen and camera:** Signature colossus move (rule 6). At `0.00 s` and `+1.15 s`: `Kit.Flash` 1-frame warm-ember lift (`+0.25`), `Kit.Shake` `0.95 studs` decaying over `0.40 s` (distance-attenuated out to 140 studs), FOV punch `+5 deg`.
- **Sound beats:** `-1.50 s` grinding stone groan as both arms lift; `-0.40 s` cracking pebbles and deep sub-bass rumble; `0.00 s` cavernous earth-shattering slam; `+1.15 s` heavier second slam; `+0.20 to +9.15 s` rolling tectonic rock crack riding each advancing front.
- **Server cue:** Uses `Telegraph` + `BossHazard` (`start, radius, speed, repeats, interval, element, x, y, z`). Fix needed on client: add `Earth` and `Magma` entries to the palette map (`BossEffects.luau:23` currently falls back to red). Server cue fields are complete.

### 3.2 CryptHand

- **Code location:** `BossAttackCatalog.luau:42`, `BossAttackService.luau:185,350,361`. **Current quality:** Q1 (telegraph ring only, nothing at impact).
- **Move data:** `PerilousGrab`, windup `1.60 s`, radius `22 studs`, 48 damage, unblockable (Slide Dash counter).
- **Reference beat:** `ref04` 9.3 to 11.7 s (binding rings snapping inward around target) + `ref07` 2.9 to 3.4 s (chunky dust cloud on ground scoop). Fits a giant stone hand sweeping and clamping 22 studs of ground.
- **Warning:** At `-1.60 s`, `Kit.BrushTelegraph` stamps `seal_decal` (`radius = 22 studs`) with heavy bronze-stone closing arcs and dust pebbles rattling off the floor inside the 22-stud circle from `-0.70 s` to `0.00 s`.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.60 | `Kit.BrushTelegraph` | `seal_decal`, `shock_ring` | `#877151`, `#252B30`, `#D18A56` | 22 radius | 1.60 |
| -0.70 | `Kit.Debris` (rattling pebbles) | `shard_c` | `#252B30`, `#877151` | 18 loose pebbles lifting 1 to 3 studs | 0.70 |
| 0.00 | `Kit.Crescent` (scoop swipe) | `slash_crescent_core`, `slash_crescent_rim` | `#252B30`, `#FFB066`, `#FFF3DC` | 22 radius stone hand arc | 0.24 |
| 0.00 | `Kit.Shards` (5 stone finger pillars on clamp) | `shard_a`, `shard_b` | `#252B30`, `#877151`, `#D18A56` | 10 tall stone prongs closing inward | 0.45 |
| +0.02 | `Kit.ToonSmoke` + `Kit.Sparks` | `smoke_toon_4x4`, `spark_streak` | `#877151`, `#252B30`, `#FFB066` | 14 dust billow + 18 ember sparks | 0.80 |

- **Screen and camera:** On whiff: light thump `0.35 studs` (`0.16 s`). On grab hit (`#hits > 0`, struck client only): `0.06 s` hitstop, `Kit.Flash` 1-frame ink-ember flash (`+0.25`), `Kit.Shake` `0.80 studs` over `0.32 s`.
- **Sound beats:** `-1.40 s` heavy grating stone arm draw-back; `-0.50 s` rattling gravel; `0.00 s` heavy granite clap and dust thud.
- **Server cue:** Needs `BossStrike` from `BossAttackService.strike` (no impact cue fires today). Planned fields (`move, kind, at, x, y, z, yaw, radius, hits`) carry everything needed.

### 3.3 MagmaWake

- **Code location:** `BossAttackCatalog.luau:43`, `BossAttackService.luau:185,398-403,409-411`, `BossHazards.luau:67-81`, `BossEffects.luau:191-195`. **Current quality:** Q1 (flat red cylinder disc for 4 s).
- **Move data:** `Ritual`, `Element = Magma`, windup `2.00 s`, active duration `4.00 s` (total `6.00 s`), radius `135 studs`, height `9 studs`, centered on `boss.Arena.Center` (`BossAttackService.luau:398-402`), ticks damage every `0.80 s`, unblockable (Air Glide counter).
- **Reference beat:** `ref06` 1.3 to 2.3 s (boiling cutout ground field and sawtooth eruption crown) + `ref08` 0.5 to 1.3 s (sinking radial shards) + `ref03` 3.6 to 5.3 s (two-stage cooling char scar). Replaces the flat cylinder with a cracked magma network that erupts at `0.00 s`, pulses on each `0.80 s` tick, and cools from molten `#FFB066` to basalt `#252B30` over the last `0.80 s` (bookended per rule 13).
- **Warning:** At `-2.00 s`, `Kit.BrushTelegraph` stamps `seal_decal` (`radius = 135 studs`) centered on the arena with hairline molten cracks (`crack_decal_glow`) creeping outward from the center and brightening until `-0.15 s`, when brightness dips briefly before eruption.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -2.00 | `Kit.BrushTelegraph` | `seal_decal`, `crack_decal` | `#877151`, `#252B30`, `#D18A56` | 135 radius (arena center) | 2.00 |
| -1.20 | `Kit.GroundPlate` (pre-heat fissures) | `crack_decal_glow` | `#D18A56` ramping to `#FFB066` | 135 radial cracks | 1.20 |
| 0.00 | `Kit.Flash` + `Kit.ShockRing` | `shock_ring_broken`, `impact_star` | `#FFF3DC`, `#FFB066`, `#252B30` | 20 to 135 eruption ring | 0.65 |
| 0.00 to +4.00 | `Kit.GroundPlate` (boiling magma floor) | `crack_decal`, `crack_decal_glow`, `star_decal` | `#252B30` crust, `#D18A56` vents, `#FFB066` core | 135 radius (replaces flat cylinder) | 4.80 (cools +4.00 to +4.80) |
| 0.00, +0.80, +1.60, +2.40, +3.20 | `Kit.Shards` + `Kit.Pillar` (scattered magma vents on tick) | `shard_a`, `energy_strip`, `smoke_toon_4x4` | `#FFF3DC`, `#FFB066`, `#252B30` | 6 vents x 9 height (matches server clearance) | 0.65 per pulse |
| 0.00 to +4.00 | `Kit.Sparks` + `Kit.ToonSmoke` | `spark_streak`, `smoke_toon_4x4` | `#FFB066`, `#252B30` | rising forge embers + low ash cloud across zone | 4.20 |
| +4.00 (bookend close) | `Kit.ShockRing` | `shock_ring` | `#D18A56` cooling to `#252B30` | 135 shrinking crust ring | 0.60 |

- **Screen and camera:** Signature arena ritual (rule 6). `0.00 s`: `Kit.Flash` 1-frame ember lift (`+0.25`), `Kit.Shake` `0.80 studs` decaying to sustained `0.15 stud` ground tremor during `+0.40 to +4.00 s`.
- **Sound beats:** `-2.00 s` deep subterranean groan and cracking basalt; `-0.20 s` brief silence drop; `0.00 s` erupting forge roar; every `0.80 s` bubbling magma flare burst; `+4.00 s` hissing cooling stone crackle.
- **Server cue:** Bug/gap in `BossAttackService.luau:185-186`: `Telegraph` sends `x, z = aim` (player position), whereas `BossAttackService.luau:398-402` moves the `BossHazard` origin to `boss.Arena.Center` at impact. Fix `Telegraph` for `Kind == "Ritual"` to send `arena.Center` in `x, z` (or have the client read `World.Bosses.SlumberingTitan.Arena.Center` like `WuEffects.luau:430` does).

### 3.4 Kneel (Stance Break, Slumbering Titan)

- **Code location:** `BossTactics.luau:44-67` (`BossKneel`, `duration = 2.5 s`). **Current quality:** Q0 (toast "Ankles shattered" only).
- **Reference beat:** `ref07` 1.2 to 1.6 s (chunky tan-grey dust puffs) + `ref04` 14.5 to 15.8 s (pinpoint star glint marking the lowered head visceral target).
- **Warning:** None (player reward beat when ankles break).
- **Layer table (times relative to `BossKneel` cue `t = 0.00`):**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Shards` + `Kit.Debris` (ankle shatter) | `shard_b`, `shard_c` | `#252B30`, `#877151`, `#FFB066` | 14 cracked stone chunks at both ankles | 0.85 |
| 0.02 | `Kit.ToonSmoke` | `smoke_toon_4x4` | `#877151`, `#252B30` | 16 ground dust ring around feet | 1.10 |
| +0.25 | `Kit.Flare` + `Kit.ShockRing` (head visceral target) | `flare4`, `seal_decal` | `#FFD27A`, `#FFFBEA` | 5.0 pulsing gold ring at bowed head | 2.25 |

- **Screen and camera:** Stance break (already gets GameFeel `0.07 s` hitstop, FOV `-3`, impulse `0.55`). Add `Kit.Flash` 1-frame ember-gold micro-lift (`+0.15`) at `0.00 s`.
- **Sound beats:** `0.00 s` heavy fracturing stone snap; `+0.25 s` deep grinding knee drop and clear resonant bell ping marking the exposed head.
- **Server cue:** Existing `BossKneel` (`duration = 2.5`) carries what is needed; client locates `LeftLeg`/`RightLeg` and `Head` on the Titan model.

---

## 4. Sovereign Wu (Hester, The Starless Oracle)

- **Region:** Amberfall Ravine, Starless Observatory (240 x 240 twilight/dark court; `Overworld.luau:348`, `BossRoster.luau:63`).
- **Scale and weapon:** Scale 1.2 (~6 studs tall), Catalyst (`BossRoster.luau:63`).
- **Palette:** Sacred Gold + Sumi Ink Void (Phase 1), shifting to Asura Crimson + Ember (Phase 2 and BloodflameRitual). Identity `#877151` (dull bronze) / `#9E4041` (crimson in P2), glow `#FFD27A` (sacred gold) / `#FF3B4E` (crimson), core flash `#FFFBEA` / `#FFE3E6`, dark accent `#252B30` (sumi ink) and `#1A0B0E` (black-red). Replaces the old purple-neon `VIOLET` in `WuEffects.luau:11` with ink-and-gold/crimson per `VFX_STANDARD.md` section 2 and `ref05` section 8.
- **Primary refs:** `ref05` (StarlessSingularity: ink event horizon with bright rim, orbiting accretion disc, uprooted stone slabs, lightning, 0.25 s contraction into 10-point starburst), `ref04` (SoulSpears portal rings and spear launch; BloodflameRitual chain/seal pillar; teleport rift), `ref02` (Phase 2 transformation pillar), `ref08` (projectile wake rings).

### 4.1 SoulSpears (Phase 1 and Phase 2)

- **Code location:** `BossAttackCatalog.luau:46`, `BossHazards.luau:14,54-66`, `WuEffects.luau:301-395,417-423`. **Current quality:** Q3.
- **Move data:** `Barrage`, `Element = Void`, windup `1.25 s`, `Count = 5`, `Speed = 26 studs/s`, `Radius = 140 studs` (flight up to ~5.4 s), blockable/deflectable.
- **Reference beat:** `ref04` 2.8 to 4.9 s (vertical summon portal rings firing dark metallic spears) + `ref05` 0.0 to 1.3 s (orbiting inward gather) + `ref08` 1.1 to 1.4 s (ring wake along flight). Code travel speed (`26 studs/s`) is slower than `ref04`'s fast lance, so wake rings spawn every `0.18 s` along each spear's path.
- **Warning:** At `-1.25 s`, five spinning vertical bronze-ink seal portals (`seal_decal`, 4.5 studs diameter) pop open in an arc behind Wu's shoulders (`WuEffects.spearGatherOffset`), drawing ink-gold (P1) or ink-crimson (P2) streaks inward as the five spears assemble and aim toward the target.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.25 | `Kit.Gather` (5 vertical portals) | `seal_decal`, `spiral`, `spark_streak` | `#252B30` core, `#877151`, `#FFD27A` (P1) or `#FF3B4E` (P2) | 4.5 diameter per portal | 1.25 |
| -1.00 | `Kit.Orb` (5 forming spear silhouettes) | `slash_line_core`, `slash_line_glow` | `#252B30` shaft, `#FFD27A` / `#FF3B4E` edge | 5.2 long (P1) / 4.2 (P2) | 1.00 + flight |
| 0.00 | `Kit.Flare` (5 launch pops) | `flare4`, `diamond_burst` | `#FFFBEA` / `#FFE3E6`, `#FFD27A` / `#FF3B4E` | 4.5 per portal | 0.12 |
| +0.04 to hit | `Kit.Orb` (flight wake) | `wind_ring`, `energy_strip` | `#252B30`, `#FFD27A` (P1) or `#FF3B4E` (P2) | 1.8 to 3.4 ring every 0.18 s | 0.32 per ring |
| On spear hit | `Kit.Flare` + `Kit.Shards` | `impact_star`, `shard_a`, `spark_streak` | `#FFFBEA`, `#252B30`, `#FFD27A` / `#FF3B4E` | 5.5 burst + 8 ink splinters | 0.28 |

- **Screen and camera:** Everyday boss barrage (rule 12). Clean screen. On hit only: shake `0.25 studs` over `0.12 s`.
- **Sound beats:** `-1.25 s` five staggered metallic seal chimes; `-0.40 s` taut humming draw; `0.00 s` crisp five-beat whistling volley launch; on hit: sharp crystal-ink shatter.
- **Server cue:** Uses `Telegraph` + `BossHazard` + `BossProjectile` (`index, x, y, z, attack, move, target, state`). All fields needed exist.

### 4.2 StarlessSingularity (Phase 1 and Phase 2)

- **Code location:** `BossAttackCatalog.luau:47`, `BossAttackService.luau:185,409-411`, `BossHazards.luau:67-81`, `WuEffects.luau:182-236,424-427`. **Current quality:** Q3.
- **Move data:** `Gravity`, `Element = Void`, windup `1.80 s`, active duration `4.00 s` + `0.30 s` collapse (`WuEffects.luau:18`), total `6.10 s`, radius `32 studs`, height `10 studs`, inward pull velocity `18 studs/s` (`BossHazards.luau:77`), ticks damage every `0.80 s`, centered at `aim`, Bullet Jump counter.
- **Reference beat:** `ref05` 0.8 to 8.6 s (rising rim-lit black orb, tilted birth ring, swirling accretion disc with warm accent streak, uprooted floor slabs, branching lightning, 0.25 s contraction into 10-point white starburst and 1-frame tilted collapse ring). Code runs `1.80 s` windup + `4.00 s` pull + `0.30 s` collapse (shorter than `ref05`'s `8.6 s`), and server damage sits at `height <= 10 studs`, so the ink core floats at `+9 studs` above `aim` while the floor ring marks the exact `32 stud` pull zone (rule 13 bookends).
- **Warning:** From `-1.80 s`, `Kit.BrushTelegraph` draws the full `32 stud` pull radius on the floor (`seal_decal` in `#877151` aged bronze + `#252B30` ink) while loose pebbles tremble along the rim. At `-0.70 s`, a rim-lit `#252B30` orb rises to `+9 studs` above `aim`. At `+3.75 s` (`0.25 s` before collapse at `+4.00 s`), the sphere and accretion disc snap inward cleanly as the visual dodge cue (`VFX_STANDARD.md` section 6).
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.80 | `Kit.BrushTelegraph` | `seal_decal`, `shock_ring` | `#877151`, `#252B30`, `#FFD27A` | 32 radius on floor at aim | 1.80 |
| -0.70 | `Kit.Orb` (rising seed) | `void_disc`, `bubble_rim` | `#252B30` core, `#FFFBEA` rim | 2.0 rising to y = +9 | 0.70 |
| 0.00 (birth bookend) | `Kit.ShockRing` (tilted 20 deg) | `shock_ring`, `accretion_ring` | `#FFFBEA`, `#FFD27A` (P1) / `#FF3B4E` (P2) | 6 to 48 tilted ring | 0.45 |
| 0.00 to +4.00 | `Kit.Vortex` (event horizon + accretion) | `void_disc`, `bubble_rim`, `accretion_ring`, `spiral` | `#252B30` sphere, `#FFFBEA` Fresnel rim, `#9E4041` + `#FFB066` + `#877151` disc | 11 core, 32 tilted disc | 4.00 (contracts +3.75 to +4.00) |
| +0.20 to +3.70 | `Kit.Debris` + `Kit.Drift` (uprooted slabs) | `shard_b`, `shard_c`, `talisman_4x4` | `#252B30` stone slabs, `#877151` talismans, `#FFD27A` ink edge | 12 stone chunks (2 to 4 studs) + 20 talismans spiraling inward from r = 32 | 1.20 each |
| +0.40 to +3.60 | `Kit.Lightning` (branching arcs) | `lightning_a`, `lightning_b`, `lightning_c` | `#FFFBEA` core, `#9FD0FF` or `#FF3B4E` glow, `#252B30` rim | 16 to 32 snapping to floor every 0.25 s | 0.12 per arc |
| +4.00 (collapse) | `Kit.Flare` + `Kit.ShockRing` (bookend close) | `impact_star`, `shock_ring`, `spark_streak` | `#FFFBEA` 10-pt star, `#FFD27A` / `#FF3B4E` tilted ring | 34 starburst + 64 tilted ring (1-2 frames) | 0.65 / 0.20 |
| +4.05 | `Kit.Sparks` | `cross_star`, `spark_streak` | `#FFFBEA`, `#877151` | 30 fading star motes | 0.75 |

- **Screen and camera:** Signature gravity move (rule 6 and `ref05`). Birth (`0.00 s`): shake `0.35 studs` (`0.20 s`). Pull (`+0.40 to +3.70 s`): low continuous rumble `0.20 studs` (distance-attenuated within 45 studs). Collapse (`+4.00 s`): dark-to-light core swap acts as natural world impact frame (`ref05` rule 13), `Kit.Flash` `+0.22` pulse, `Kit.Shake` `0.75 studs` (`0.32 s`), FOV punch `+6 deg`.
- **Sound beats:** `-1.80 s` low temple drone and scraping pebbles; `-0.70 s` rising hollow whistle; `0.00 s` deep reversed suction thump; `+0.40 to +3.70 s` continuous sub-bass hum, cracking flagstones lifting, and sharp whip-crack lightning arcs; `+3.75 s` 100 ms vacuum silence as the sphere shrinks; `+4.00 s` deep bronze temple bell strike and high crystalline shimmer.
- **Server cue:** Uses `Telegraph` (`x, z` = aim, `radius = 32, duration = 4, impact`) + `BossHazard` (`ax, az, radius, duration, start`). All fields needed exist.

### 4.3 BloodflameRitual (Phase 1 and Phase 2)

- **Code location:** `BossAttackCatalog.luau:48`, `BossAttackService.luau:185,398-403,409-411`, `BossHazards.luau:67-81`, `WuEffects.luau:238-299,428-433`. **Current quality:** Q3.
- **Move data:** `Ritual`, `Element = Bloodflame`, windup `2.50 s`, active duration `3.50 s` (total `6.00 s`), radius `130 studs`, height `9 studs`, centered at `boss.Arena.Center`, ticks every `0.80 s`, unblockable (Air Glide counter).
- **Reference beat:** `ref04` 9.3 to 14.4 s (ritual seal portals, taut chains, sacred pillar and swirling floor vortex) + `ref06` 1.3 to 2.3 s (boiling floor seal). Code runs `2.50 s` windup + `3.50 s` active hazard (`6.00 s` total, bookended per rule 13), so the five pentagon seal nodes (`WuEffects.pentagon`) trace out during the `2.50 s` draw, lock with chains at `-0.35 s`, and erupt into five perimeter flame pillars plus a low boiling crimson floor field at `0.00 s`.
- **Warning:** At `-2.50 s`, `Kit.BrushTelegraph` traces `seal_decal` (`radius = 130 studs` around `arena.Center`) and five inscribed pentagon lines connecting five aged-bronze node seals. From `-0.50 s` to `0.00 s`, five taut prayer-bead chains snap from the nodes to the center and brightness dips briefly at `-0.15 s`.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -2.50 | `Kit.BrushTelegraph` | `seal_decal`, `brush_stroke` | `#877151`, `#9E4041`, `#1A0B0E` | 130 radius circle + 5 pentagon lines | 2.50 |
| -0.50 | `Kit.Lightning` (5 locking chains) | `bead_chain`, `brush_stroke_glow` | `#877151`, `#FF3B4E` | 1.2 wide along pentagon spokes | 0.50 |
| 0.00 | `Kit.Flash` + `Kit.ShockRing` | `impact_star`, `shock_ring_broken` | `#FFE3E6`, `#FF3B4E`, `#1A0B0E` | 18 to 130 outward ignition wave | 0.70 |
| 0.00 to +3.50 | `Kit.Pillar` (5 node pillars) | `energy_strip`, `brush_stroke_glow` | `#FFE3E6` core, `#FF3B4E` body, `#1A0B0E` smoke ribs | 7 diameter x 32 height at 5 vertices | 3.50 |
| 0.00 to +3.50 | `Kit.GroundPlate` | `crack_decal`, `crack_decal_glow`, `spiral` | `#1A0B0E` dark cavities, `#9E4041`, `#FFB066` | 130 ritual floor (low, height < 1) | 4.00 |
| 0.00 to +3.50 | `Kit.ToonSmoke` + `Kit.Drift` | `smoke_toon_4x4`, `lotus_petal_4x4`, `cross_star` | `#1A0B0E`, `#9E4041`, `#FFD27A` | 5 node smoke plumes + embers + charred petals | 3.80 |
| +3.50 (bookend close) | `Kit.ShockRing` | `shock_ring` | `#9E4041`, `#1A0B0E` | 130 shrinking extinguish ring | 0.45 |

- **Screen and camera:** Signature arena ritual (rule 6). `0.00 s`: `Kit.Flash` 1-frame crimson-ink pulse (`+0.25`), `Kit.Shake` `0.70 studs` (`0.35 s`), FOV punch `+5 deg`.
- **Sound beats:** `-2.50 s` low chanting hum and stone engraving hiss; `-0.50 s` five staggered bronze chain lock-clanks; `-0.10 s` brief silence drop; `0.00 s` deep temple bell boom and roaring bloodflame ignition; `+3.50 s` snapping snuff-out hiss.
- **Server cue:** Same `Ritual` telegraph fix as Titan's `MagmaWake`: `BossAttackService.luau:185-186` sends `x, z = aim` on `Telegraph`, while `BossHazard` moves origin to `arena.Center` (`WuEffects.luau:430` currently works around this on client). Send `arena.Center` on `Telegraph` for `Kind == "Ritual"`.

### 4.4 Shadow-step (Cornered Teleport)

- **Code location:** `BossTactics.luau:83-92` (`BossTeleport`), `WuEffects.luau:436-456`, `BossEffects.luau:224-241`. **Current quality:** Q2 (slit + bloom; body snaps without fade).
- **Move data:** Triggers when target is `< 16 studs` (cooldown `7 s`), moves `35 studs` away, `0.40 s` cinematic lock, `TeleportLifetime = 0.35 s`.
- **Reference beat:** `ref04` 2.8 to 4.0 s (vertical slit/ring opening) + `ref01` 3.0 to 3.1 s (opaque ink blobs left behind).
- **Warning:** None (defensive escape, not an attack).
- **Layer table (times relative to `BossTeleport` cue `t = 0.00`):**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 (departure) | `Kit.CrossFlash` (vertical ink fold) | `slash_line_core`, `slash_line_glow`, `void_disc` | `#252B30` core, `#FFD27A` (P1) / `#FF3B4E` (P2) rim | 2 wide x 8 tall slit | 0.35 |
| 0.00 (departure) | `Kit.Drift` + `Kit.ToonSmoke` | `talisman_4x4` (`NEW`), `smoke_toon_4x4` | `#252B30`, `#877151` | 10 swirling talismans + ink puff | 0.55 |
| +0.05 (destination) | `Kit.Vortex` + `Kit.ShockRing` | `seal_decal`, `wind_ring` | `#252B30`, `#FFD27A` / `#FF3B4E` | 6 vertical ring + floor seal | 0.40 |
| +0.05 to +0.35 | Body fade-in (`LocalTransparencyModifier`) | none | none | rig scale 1.2 | 0.30 |

- **Screen and camera:** Clean screen (everyday movement). No shake or flash.
- **Sound beats:** `0.00 s` crisp paper-tear snap and muffled wind fold; `+0.08 s` soft bronze chime and cloth settle at destination.
- **Server cue:** Missing fields on `BossTeleport` (`BossTactics.luau:88`): sends only destination `{ x, y, z }`, and `Characters.Teleport` runs immediately on line 89, which can race with `BossEffects.luau:226` reading `entity.Root.Position` for the departure slit. Add `ox, oy, oz` (departure coordinates) to `BossTeleport`.

### 4.5 Phase Change: "Vow Unmade" (Sovereign Wu)

- **Code location:** `BossRoster.luau:47,52-53`, `BossEncounterRules.luau:9` (`PhaseReveal = 0.55 s`), `AIService.luau:838-840`, `BossEffects.luau:219-241`. **Current quality:** Q1 (single neon bloom ball).
- **Move data:** `Duration = 2.80 s`, `Reveal = 0.55 s`, `Shockwave` (`Windup = 1.80 s`, deferred to `>= 2.45 s` by `BossHandoff.earliest`, `Radius = 32 studs`, unblockable).
- **Reference beat:** `ref02` 9.9 to 12.9 s (white-out silhouette cut into erupting pillar and concentric ground shockwaves) + `ref04` 11.5 to 13.7 s (chain snap into sacred-to-crimson pillar).
- **Warning:** At `+1.55 s` (control return), `Kit.BrushTelegraph` stamps `seal_decal` (`radius = 32 studs`) closing over `0.90 s` to shockwave contact at `+2.45 s`.
- **Layer table (times relative to `BossPhase` start `t = 0.00`):**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Gather` | `spiral`, `talisman_4x4` (`NEW`), `spark_streak` | `#FFD27A` shifting to `#FF3B4E`, `#252B30` | 16 vortex pulling into Wu | 0.52 |
| +0.51 | `Kit.Flash` + `Kit.SpeedLines` | `speedlines_radial` | `#FFFBEA` wash + `#252B30` silhouette | full screen (2 frames) | 0.05 |
| +0.55 (Reveal) | `Kit.Pillar` | `energy_strip`, `brush_stroke_glow` | `#FFE3E6` core, `#FF3B4E` sheath, `#877151` helical rings | 12 diameter x 90 height | 1.60 |
| +0.55 | `Kit.ShockRing` (2 concentric rings) | `shock_ring`, `shock_ring_broken` | `#FFD27A`, `#FF3B4E`, `#252B30` | 4 to 44 radius | 0.90 |
| +0.58 | `Kit.Drift` + `Kit.Sparks` | `talisman_4x4` (`NEW`), `cross_star` | `#877151`, `#FF3B4E`, `#FFFBEA` | 24 burning talismans + star sparks | 1.40 |
| +1.55 (wave warn) | `Kit.BrushTelegraph` | `seal_decal`, `shock_ring` | `#FF3B4E`, `#252B30` | 32 radius | 0.90 |
| +2.45 (wave hit) | `Kit.ShockRing` + `Kit.GroundPlate` | `shock_ring_broken`, `crack_decal_glow` | `#FFE3E6`, `#FF3B4E`, `#1A0B0E` | 32 radius wave + 30 scorched seal | 0.70 / 2.20 |

- **Screen and camera:** Phase change (rule 6). At `+0.51 s`: 2-frame impact cut with `#252B30` silhouette (`Highlight`), `Kit.Shake` `0.80 studs` (`0.40 s`), FOV punch `+7 deg`.
- **Sound beats:** `0.00 s` spinning paper-talisman flurry and rising chant; `+0.51 s` 40 ms silence; `+0.55 s` deep observatory gong, breaking chain chord, and roaring crimson pillar; `+2.45 s` ground-level shockwave thump.
- **Server cue:** `BossPhase` carries `{ boss, phase, duration, reveal, shot }`. Phase shockwave needs the planned `AIService` telegraph fields (`kind, radius, x, z, impact`) to draw the 32-stud floor seal.

---

## 5. Twin Sentinels (Marshal Voss / Zhao and The Horned Bulwark / Bull)

- **Region:** The Bellwood, Broken Processional Court (daylight stone terrace, 240 x 280 arena; `Overworld.luau:349,359-365`).
- **Scale and weapons:**
  - Marshal Voss (`GeneralZhao` id): Scale 1.2 (~6 studs), Guandao, `Affinity = Lightning` (`BossRoster.luau:64,86`).
  - The Horned Bulwark (`IronBull` id): Scale 1.7 (~8.5 studs), `IronBullMaul` (one-handed maul + tower shield; `BossRoster.luau:84-85`, `WeaponExpansion.luau:64-76`), `Affinity = Iron`.
  - Single phase each, plus `Oath of the Fallen` enrage (`Affinity = Lightning+Iron`, survivor inherits fallen Twin's moves at 1.2x damage/posture; `BossDuo.luau:70-82`, `BossTactics.luau:118-120`).
- **Palette (daylight court: every bright shape uses `*_inked` variants per rule 9):**
  - Zhao (Lightning): Storm and Frost. Identity `#B7C6CA`, glow `#9FD0FF`, core flash `#FFFFFF`, dark accent `#13203A` (deep blue) and `#252B30` (ink).
  - Bull (Iron): Ember and Bronze. Identity `#D18A56` (ember) and `#877151` (aged bronze, never green), glow `#FFB066`, core flash `#FFF3DC`, dark accent `#252B30` (ink).
  - Enraged (`Lightning+Iron`): Storm `#9FD0FF` arcs threaded with Forge Ember `#FFB066` sparks and `#252B30` ink cores.
- **Primary refs:** `ref08` (ColossalHammer slam proof: shard burst, star plate, staggered shock arcs, sinking shards), `ref03` (corridor warnings `cone_telegraph` and lunging blasts for LightningSpear, ThunderQuickstep, IronCharge), `ref07` (dash cone, lightning finish, chunky daylight dust), `ref05` (gather for ColossalHammer windup), `ref02` / `ref06` (Oath of the Fallen enrage).

### 5.1 LightningSpear (3 Thrusts, Zhao)

- **Code location:** `BossAttackCatalog.luau:51`, `BossAttackService.luau:185,351-353,381-393`, `BossEffects.luau:56-74,180-181`, `TwinsPresentationData.luau:33,46-52`. **Current quality:** Q1 (neon lane only; nothing at impact).
- **Move data:** `PerilousThrust`, `Element = Lightning`, windup `0.80 s`, `Repeats = 3`, `Interval = 0.70 s`, radius `30 studs`, lane half-width `5 studs` (10 studs wide), `Motion = Lunge`, deflectable.
- **Reference beat:** `ref03` 0.7 to 2.9 s (corridor floor telegraph, 1-frame diamond release, ink-edged forward lance) + `ref07` 1.1 s and 3.4 to 4.2 s (horizontal dash cone and electric ground arcs). Code fires 3 thrusts `0.70 s` apart (`0.80 s` initial windup), so each thrust runs a crisp `0.28 s` burst to keep the next deflect timing readable.
- **Warning:** At `-0.80 s` (and `-0.70 s` before thrusts 2 and 3), `Kit.BrushTelegraph` draws `cone_telegraph` across the exact `10 x 30 stud` corridor (`origin` to `aim`, widened by `5 studs` per side; `BossEffects.luau:56-62`) in `#13203A` ink and `#9FD0FF` glow, with an advancing bright fill reaching the tip at `0.00 s`.
- **Layer table (per thrust; thrust 3 adds heavier lightning and ground scorch):**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.80 (thrust 1) / -0.70 (2, 3) | `Kit.BrushTelegraph` | `cone_telegraph`, `brush_stroke` | `#13203A` ink, `#877151` edge, `#9FD0FF` advancing fill | 10 wide x 30 long | 0.80 / 0.70 |
| -0.30 | `Kit.Lightning` (blade crawl) | `lightning_a`, `lightning_b` | `#FFFFFF`, `#9FD0FF`, `#13203A` | 6 along guandao shaft | 0.30 |
| 0.00 | `Kit.Dash` (spear thrust cone) | `speedlines_linear`, `wind_ring` | `#FFFFFF` core, `#9FD0FF` rim, `#13203A` outline | 8 wide x 24 cone + 3 wind rings along lane | 0.24 |
| 0.00 | `Kit.Flare` (release point) | `diamond_burst_inked`, `slash_line_core` | `#FFFFFF`, `#9FD0FF`, `#13203A` | 10 at launch, 28 needle line | 0.08 |
| +0.02 | `Kit.Lightning` (lane ground bolts) | `lightning_c`, `lightning_d` | `#FFFFFF`, `#9FD0FF`, `#13203A` | 30 corridor ground arcs (thrust 3: double count) | 0.28 |
| +0.03 | `Kit.ToonSmoke` + `Kit.Sparks` | `smoke_toon_4x4`, `spark_streak` | `#877151` court dust, `#9FD0FF` | 4 to 7 floor puffs + 14 sparks | 0.40 |
| +0.04 (thrust 3 only) | `Kit.GroundPlate` | `crack_decal`, `crack_decal_glow` | `#13203A`, `#9FD0FF` | 6 wide x 28 scorch strip | 1.60 |

- **Screen and camera:** Everyday boss perilous thrust (rule 12). No screen wash. On hit only: shake `0.30 studs` (`0.14 s`) on thrusts 1 and 2; `0.40 studs` (`0.18 s`) on thrust 3.
- **Sound beats:** `-0.75 s` rising charged storm hum; `-0.10 s` sharp light air rip; `0.00 s` dry snapping lightning crack (pitch rises slightly on thrust 3) and stone skid.
- **Server cue:** Needs `BossStrike` from `BossAttackService.strike` (missing `pulse` field 1 to 3 so thrust 3 triggers the heavier bolts and scorch strip; `ox, oz, x, y, z, width = 5, element, hits` carry the lane). Repeat `Telegraph` cues already send `ox, oz, x, z, element` for Twins (`BossAttackService.luau:386-391`).

### 5.2 ThunderQuickstep (Zhao)

- **Code location:** `BossAttackCatalog.luau:52`, `BossAttackService.luau:185,351-353`, `BossEffects.luau:56-74,180-181`, `TwinsPresentationData.luau:34`. **Current quality:** Q1 (neon lane only; nothing at impact).
- **Move data:** `ShieldCharge`, windup `1.00 s`, radius `35 studs`, lane half-width `5 studs` (10 wide), `Motion = Lunge`, blockable/deflectable. Note: `BossAttackCatalog.luau:52` leaves `Element = nil` (`TwinsPresentationData.luau:31` maps it to `"Lightning"`).
- **Reference beat:** `ref07` 1.1 to 1.6 s (horizontal dash cone + rear skid dust) + `ref08` 1.1 to 1.4 s (cylindrical wind-ring wake).
- **Warning:** At `-1.00 s`, `Kit.BrushTelegraph` draws `cone_telegraph` (`10 x 35 studs` corridor) in `#13203A` ink and `#9FD0FF` advancing fill. Storm sparks crawl around Zhao's boots from `-0.45 s`.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.00 | `Kit.BrushTelegraph` | `cone_telegraph`, `brush_stroke` | `#13203A`, `#877151`, `#9FD0FF` | 10 wide x 35 long | 1.00 |
| -0.45 | `Kit.Gather` | `spark_streak`, `lightning_a` | `#9FD0FF`, `#13203A` | 6 at feet and blade | 0.45 |
| -0.25 to 0.00 | `Kit.Dash` (dash cone + 5 wake rings) | `wind_ring`, `speedlines_linear` | `#FFFFFF`, `#9FD0FF`, `#13203A` | 10 wide cone + 5 rings (8 to 14) along path | 0.35 |
| 0.00 | `Kit.Crescent` + `Kit.Flare` | `slash_crescent_inked`, `impact_star_inked` | `#13203A` core, `#9FD0FF` rim, `#FFFFFF` center | 12 finish slash + burst at stop | 0.18 |
| +0.02 | `Kit.ToonSmoke` + `Kit.Lightning` | `smoke_toon_4x4`, `lightning_b` | `#877151` court dust, `#9FD0FF` | 8 braking dust cloud + 3 ground zaps | 0.50 |

- **Screen and camera:** Clean screen (rule 12). On hit only: directional shake `0.35 studs` (`0.16 s`).
- **Sound beats:** `-0.75 s` rising electrical charge; `-0.25 s` whistling wind-tunnel launch; `0.00 s` crisp thunder-crack stop and sliding gravel skid.
- **Server cue:** Needs `BossStrike` from `BossAttackService.strike`. Note: `BossAttackCatalog.luau:52` has no `Element` field (`element = nil` unless enraged); either set `Element = "Lightning"` in catalog or map `ThunderQuickstep -> Lightning` on client as `TwinsPresentationData.luau:34` already does.

### 5.3 IronCharge (Bull)

- **Code location:** `BossAttackCatalog.luau:55`, `BossAttackService.luau:185,351-353`, `BossEffects.luau:56-74,180-181`, `TwinsPresentationData.luau:35,53-59`. **Current quality:** Q1 (neon lane only; nothing at impact).
- **Move data:** `ShieldCharge`, `Element = Iron`, windup `1.50 s`, radius `50 studs`, lane half-width `5 studs` (10 wide), `Motion = Lunge`, blockable/deflectable.
- **Reference beat:** `ref03` 0.7 to 3.5 s (corridor telegraph, heavy cel-edged plough wave, dust wake and cooling trench) + `ref07` 1.2 to 1.6 s (chunky lit ground dust). Fits an 8.5-stud armoured juggernaut ploughing 50 studs shield-first across daylight courtyard stone.
- **Warning:** At `-1.50 s`, `Kit.BrushTelegraph` draws `cone_telegraph` (`10 x 50 studs`) in `#252B30` ink and `#877151` aged bronze with an `#FFB066` ember fill advancing down the lane to `0.00 s`. Heavy embers and dust kick up behind Bull's bracing heel from `-0.60 s`.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.50 | `Kit.BrushTelegraph` | `cone_telegraph`, `brush_stroke` | `#252B30` ink, `#877151` edges, `#FFB066` fill | 10 wide x 50 long | 1.50 |
| -0.60 | `Kit.Gather` + `Kit.Sparks` | `spark_streak`, `smoke_toon_4x4` | `#FFB066`, `#877151`, `#252B30` | 8 forge sparks at shield + heel dust | 0.60 |
| -0.45 to 0.00 | `Kit.Dash` (shield plough wake) | `wind_ring`, `brush_stroke` | `#252B30`, `#D18A56`, `#877151` | 11 wide x 14 tall plough arcs + 4 rings | 0.50 |
| -0.40 to 0.00 | `Kit.ToonSmoke` + `Kit.Debris` | `smoke_toon_4x4`, `shard_c_inked` | `#877151`, `#252B30`, `#D18A56` | twin dust waves + chipped paving stones | 0.85 |
| 0.00 (ram finish) | `Kit.Flare` + `Kit.ShockRing` | `diamond_burst_inked`, `shock_ring_inked` | `#FFF3DC`, `#FFB066`, `#252B30` | 14 burst + 16 upright shield ring | 0.24 |
| +0.02 | `Kit.GroundPlate` | `crack_decal`, `crack_decal_glow` | `#252B30`, `#D18A56` cooling to `#877151` | 9 wide x 45 gouged skid trench | 2.20 |

- **Screen and camera:** Clean screen during windup (rule 12). At `0.00 s` (nearby or hit): shake `0.45 studs` (`0.22 s`) on hit (`0.25 studs` on nearby whiff); no screen flash.
- **Sound beats:** `-1.50 s` heavy anvil clang of maul bracing behind shield; `-0.45 s` thundering iron boot stamps and scraping stone furrow; `0.00 s` heavy iron-slab ram crunch and tumbling gravel.
- **Server cue:** Needs `BossStrike` from `BossAttackService.strike`. Planned fields (`ox, oz, x, y, z, yaw, width = 5, radius = 50, element, hits`) carry everything needed.

### 5.4 ColossalHammer (Bull, The Creator Proof Move)

- **Code location:** `BossAttackCatalog.luau:56`, `BossAttackService.luau:185,409-411`, `BossHazards.luau:83-89`, `BossEffects.luau:182-184,199-213`. **Current quality:** Q1 (32-part neon ring `"TwinsWave"`).
- **Move data:** `Shockwave`, `Element = Iron`, windup `1.80 s` (108 frames), radius `65 studs`, wave speed `26 studs/s` (`2.50 s` travel; total `4.30 s`), height `7 studs`, unblockable (Air Glide counter).
- **Reference beat:** `ref05` 0.0 to 1.3 s (orbiting inward gather) + `ref08` 4.5 to 5.6 s and 0.8 to 1.3 s (crawling pre-hit sparks, peak-on-frame-1 burst, star plate, 14 to 18 radial shards, three staggered partial shock arcs, shrinking shards) + `ref01` 2.7 s (dark-cored hammer arc crescent) + `ref07` 2.9 to 4.6 s (chunky daylight dust) + `ref03` 3.6 to 5.3 s (cooling scorch aftermath). Follows the exact proof timeline in `VFX_KIT_PLAN.md` lines 63-74; code windup (`1.80 s`) and wave travel (`2.50 s` to `65 studs`) set the durations, with matching opening/closing rings (rule 13).
- **Warning:** At `-1.80 s`, `Kit.BrushTelegraph` draws a hairline ink-brush ring (`seal_decal_inked`, `radius = 65 studs` centered on Bull's origin) that closes around the circle as windup fills, with inner gather speeding up toward commit and brightness dipping cleanly at `-0.15 to 0.00 s`. Crawling ember arcs flick on the ground at the slam target during `-0.60 to 0.00 s`.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.80 | `Kit.BrushTelegraph` | `seal_decal_inked`, `brush_stroke` | `#252B30` ink, `#877151` aged bronze, `#D18A56` | 65 radius (dip at -0.15 s) | 1.80 |
| -1.80 | `Kit.Gather` | `spark_streak`, `brush_stroke` | `#FFB066`, `#252B30` | 14 spiraling into hammer head | 1.80 |
| -0.60 | `Kit.Lightning` (ground crawl) | `lightning_a`, `crack_decal_glow` | `#FFB066`, `#252B30` | 12 crawling arcs at target | 0.60 |
| 0.00 | `Kit.Flash` + `Kit.Flare` | `impact_star_inked`, `impact_star_glow` | `#FFF3DC` core, `#FFB066` rim, `#252B30` ink | 26 white-hot starburst at contact | 0.12 |
| 0.00 | `Kit.Crescent` | `slash_crescent_core`, `slash_crescent_inked` | `#252B30` dark core, `#FFB066` rim | 18 vertical hammer swing arc | 0.18 |
| +0.02 | `Kit.Shards` (16 radial shards) | `shard_a_inked`, `shard_b_inked`, `shard_c_inked` | `#FFF3DC` core, `#D18A56` rim, `#252B30` base | 6 to 11 tall pointing outward | 0.45 burst, then sink |
| +0.02 | `Kit.GroundPlate` | `star_decal_inked`, `crack_decal`, `crack_decal_glow` | `#FFB066` cooling to `#877151` and `#252B30` | 26 crater + star crack plate | 5.20 (aftermath to +5.2 s) |
| +0.03 | `Kit.ToonSmoke` + `Kit.Debris` | `smoke_toon_4x4`, `shard_c_inked` | `#877151` court dust, `#252B30` dark flakes | 6 to 14 dust puffs + 18 flakes | 1.20 |
| 0.00 to +2.50 | `Kit.ShockRing` (3 partial arcs, 0.08 s lag) | `shock_ring_broken`, `shock_ring_inked` | `#FFF3DC` leading edge, `#FFB066` mid, `#252B30` ink tail | 4 to 65 radius (26 studs/s), height 1.0 | 2.50 |
| 0.00 to +2.50 | `Kit.Shards` + `Kit.ToonSmoke` (wave ridge) | `shard_a_inked`, `smoke_toon_4x4` | `#252B30`, `#D18A56`, `#877151` | 4 to 6 rising/sinking ridge every 10 studs + front dust | 0.35 per ridge |
| +2.50 (bookend close) | `Kit.ShockRing` | `shock_ring_inked` | `#877151`, `#252B30` | 65 fading perimeter ring | 0.40 |

- **Screen and camera:** Signature slam (rule 6, `VFX_KIT_PLAN.md`). `0.00 s`: `Kit.Flash` 2-frame brightness lift (`<= +0.35`, capped for photosensitivity), `Kit.Shake` trauma-squared `0.85 studs` decaying over `0.35 s`, FOV punch `+6 deg`. Note: when cast by an enraged Twin (`Element = "Lightning+Iron"`), add crackling `#9FD0FF` arcs along the shock front.
- **Sound beats:** `-1.80 s` low forge anvil ring and rising stone hum; `-0.60 s` crackling floor tension; `-0.15 s` brief intake drop; `0.00 s` heavy iron-bell slam and fractured stone boom; `+0.10 to +2.50 s` rolling rock-ridge crackle sweeping outward; `+2.50 to +5.20 s` settling dust and cooling ember ticks.
- **Server cue:** Uses `Telegraph` (`ox, oz, x, y, z, radius = 65, impact, element`) + `BossHazard` (`start, radius = 65, speed = 26, element, x, y, z`). All required fields exist.

### 5.5 Oath of the Fallen (Survivor Twin Enrage)

- **Code location:** `BossDuo.luau:70-82` (`BossEnrage`), `BossHandoff.luau:11` (`Enrage = 1.10 s`, `Blend = 0.35 s`, `Lead = 0.90 s`), `BossEffects.luau:23,219-241`. **Current quality:** Q1 (single bloom ball).
- **Move data:** `Duration = 2.00 s`, `Affinity = "Lightning+Iron"`, survivor heals and inherits fallen Twin's moves at `1.2x` damage/posture.
- **Reference beat:** `ref02` 9.9 to 12.9 s (1-frame silhouette cut into roaring pillar and shockwaves) + `ref07` 2.8 to 4.2 s (polarity merge: ember-iron into storm lightning aura clinging to the weapon).
- **Warning:** None (cinematic handoff; players are locked and protected for `1.45 s` and first hit waits `>= 0.90 s` after control returns).
- **Layer table (times relative to `BossEnrage` cue `t = 0.00`):**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Lightning` (oath tether from fallen Twin) | `lightning_a`, `lightning_b`, `energy_strip` | `#9FD0FF` storm + `#FFB066` ember | 2.0 wide arcing into survivor | 0.75 |
| 0.00 | `Kit.Gather` | `spiral`, `spark_streak` | `#9FD0FF`, `#FFB066`, `#252B30` | 18 inward vortex around survivor | 0.75 |
| +0.76 | `Kit.Flash` + `Kit.SpeedLines` | `speedlines_radial` | `#FFF3DC` wash + `#252B30` silhouette | full screen (2 frames) | 0.05 |
| +0.80 | `Kit.Pillar` | `energy_strip`, `lightning_c` | `#FFFFFF` core, `#9FD0FF` + `#FFB066` twin helices, `#252B30` ink ribs | 14 diameter x 85 height | 1.20 |
| +0.80 | `Kit.ShockRing` (2 rings) | `shock_ring_inked`, `shock_ring_broken` | `#9FD0FF`, `#FFB066`, `#252B30` | 4 to 38 radius | 0.85 |
| +0.85 | `Kit.ToonSmoke` + `Kit.Debris` | `smoke_toon_4x4`, `shard_a_inked` | `#877151`, `#252B30` | 24 court dust ring + stone chips | 1.15 |
| +1.40 onward | Persistent weapon aura (`SkinWeaponFx`) | `lightning_d`, `spark_streak` | `#9FD0FF` + `#FFB066` | along active weapon until KO | fight remainder |

- **Screen and camera:** Phase/enrage spectacle (rule 6). At `+0.76 s`: 2-frame silhouette cut, `Kit.Shake` `0.80 studs` (`0.38 s`), FOV punch `+7 deg`.
- **Sound beats:** `0.00 s` rising storm-wind and forge-hum convergence; `+0.76 s` 40 ms silence; `+0.80 s` thunderclap fused with giant anvil toll and dual-element roar.
- **Server cue:** `BossEnrage` sends `{ boss, duration, name, affinity, members, survivor, shot, line }`. All fields work; client reads the fallen member's position from `members` (the id != `cue.Source`) to anchor the `0.00 to +0.75 s` oath tether.

### 5.6 Entrance (Twin Sentinels)

- **Code location:** `TwinsPresentation.luau:54-117`, `TwinsPresentationData.luau:19-23`, `AIService.luau:1712` (`BossIntro`, `Intro = 2.40 s`). **Current quality:** Q0 (animation, camera, and Bull shield-strike sound at `+1.40 s` only).
- **Reference beat:** `ref07` 3.4 to 4.2 s (weapon lightning crackle + ground dust) + `ref04` 14.5 to 15.8 s (crisp star flare on maul-to-shield strike at `+1.40 s`).
- **Warning:** None (intro handoff).
- **Layer table (times relative to `BossIntro` cue `t = 0.00`):**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Lightning` (Zhao blade idle) | `lightning_a` | `#9FD0FF`, `#13203A` | 5 crackling down Zhao's guandao | 2.40 |
| +1.40 (Bull maul hits shield) | `Kit.Flare` + `Kit.Sparks` | `impact_star_inked`, `spark_streak` | `#FFF3DC`, `#FFB066`, `#252B30` | 10 spark burst off tower shield | 0.35 |
| +1.40 | `Kit.ShockRing` + `Kit.ToonSmoke` | `shock_ring_inked`, `smoke_toon_4x4` | `#877151`, `#FFB066`, `#252B30` | 16 ground dust pulse under Bull | 0.65 |
| +1.55 (Zhao head lift) | `Kit.Flare` | `cross_star_inked` | `#FFFFFF`, `#9FD0FF` | 3.5 glint on Zhao's spearhead | 0.30 |

- **Screen and camera:** Uses `BossHandoff` camera. At `+1.40 s` (shield bang): subtle `0.25 stud` shake (`0.14 s`) to sell Bull's weight.
- **Sound beats:** `0.00 s` courtyard wind and light electrical hum on Zhao's polearm; `+1.40 s` heavy iron anvil clang (`TwinsPresentationData.Entrance.IronBull.Sound`); `+1.55 s` sharp metallic ring as Zhao raises guard.
- **Server cue:** Existing `BossIntro` (`boss, members, shot`) carries everything needed.
- **Note on Bull's melee swings (`IronBullMaul`, `WeaponExpansion.luau:64-76`):** `Iron Hook`, `Shield Ram`, `Anvil Drop`, `Ox-Yoke Crush`, `Rampart Rush`, and `Bell-Breaker` fire via `AIService.publishTelegraph` (`BossSwing` for lights, `Telegraph` for Heavy/Art). Give Bull's maul a `SkinWeaponFx` ember-bronze trail (Section 7.3) and apply `Kit.BrushTelegraph` (compact bronze arc/circle) on `Ox-Yoke Crush` (Startup 44 -> 31 frames, `0.517 s`) and `Bell-Breaker` (Startup 36 -> 26 frames, `0.433 s`, 200 deg arc).

---

## 6. Azure Wyrm (Skarn, Wyrm of the Ashen Stair)

- **Region:** The Ashen Stair, Storm Crown summit (daylight alpine peak, 440 x 440 arena; `Overworld.luau:351`).
- **Scale and weapon:** Scale 5.8 (~55 studs nose to tail, muzzle ~20.6 studs ahead of root, tail tip ~35 studs behind root; `BossRoster.luau:65-67`, `BossBodies.luau:81-100`), single phase, no `GapCloser`, Unarmed.
- **Palette (daylight summit: every bright shape uses `*_inked` variants per rule 9):** Storm and Frost. Identity `#B7C6CA` (cold sky), glow `#9FD0FF` (azure lightning), core flash `#FFFFFF`, dark accent `#13203A` (deep storm blue) and `#252B30` (sumi ink).
- **Primary refs:** `ref07` (thunder strike column, dark storm explosion dome, twin wing ribbons, chunky dust clouds), `ref08` (frost/storm star plate, radial shards, wind rings, double-line floor seals), `ref03` (corridor breath blast, ink-edged plasma plume, cooling scorch wake), `ref05` (storm gather, branching sky lightning), `ref01` (wide sweeping ink-core arcs).

### 6.1 Orbit (Circle Then Dive)

- **Code location:** `BossAttackCatalog.luau:61-62`, `BossAttackService.luau:123-125,281-299,334-337`, `BossMotion.luau:177-195,213-223`, `WyrmEffects.luau:90-105,144-162`. **Current quality:** Q2.
- **Move data:** `Leap`, `Element = Thunder`, `Motion = Orbit` (`OrbitRadius = 200`, `OrbitHeight = 50`, `Laps = 1`, `Speed = 60 studs/s`, ~`21.7 s` aerial circle), then `dive` (`Windup = 1.30 s`, `Radius = 24 studs`, `Height = 8 studs`, `Recovery = 2.50 s`), Air Glide counter.
- **Reference beat:** `ref07` 2.8 to 4.2 s (blue detonation flash, dark indigo storm dome, twin wing ribbons, lightning and radial dust) + `ref08` 1.1 to 1.4 s (cylindrical wind-ring wake on the dive). Code runs an aerial lap (~21 s) before the `1.30 s` dive, so bookends (rule 13) frame takeoff and impact.
- **Warning:** During the `1.30 s` dive (`stage = "dive"`), `Kit.BrushTelegraph` stamps `seal_decal_inked` (`radius = 24 studs`) at landing `aim` with a double closing ring and downward lightning tracer from Skarn's nose to `aim`.
- **Layer table (times relative to dive impact `t = 0.00`):**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| Orbit lap (~-22 to -1.30) | `Kit.Dash` + `Kit.Lightning` | `wind_ring`, `lightning_a`, `smoke_toon_4x4` | `#13203A`, `#9FD0FF`, `#B7C6CA` | 16 wingtip wakes + sky bolts | lap duration |
| -1.30 (dive warn) | `Kit.BrushTelegraph` | `seal_decal_inked`, `shock_ring_inked` | `#13203A`, `#9FD0FF`, `#FFFFFF` | 24 radius at aim | 1.30 |
| -1.10 to 0.00 | `Kit.Dash` (dive wake) | `wind_ring`, `speedlines_linear` | `#FFFFFF`, `#9FD0FF`, `#13203A` | 16 to 28 (6 rings down dive line) | 0.45 per ring |
| 0.00 | `Kit.Flash` + `Kit.Flare` | `impact_star_inked`, `diamond_burst_inked` | `#FFFFFF` core, `#9FD0FF` rim, `#13203A` ink | 36 burst at landing | 0.16 |
| +0.04 | `Kit.Vortex` (dark storm dome) + `Kit.Crescent` | `smoke_toon_4x4`, `slash_crescent_inked` | `#13203A` dome, `#9FD0FF` arcs | 32 dome + twin 28 wing crescents | 0.35 |
| +0.04 | `Kit.GroundPlate` + `Kit.Shards` | `star_decal_inked`, `crack_decal_glow`, `shard_a_inked` | `#252B30`, `#9FD0FF`, `#FFFFFF` | 28 crater + 14 angled alpine stone shards | 2.50 (matches recovery) |
| +0.05 | `Kit.ShockRing` + `Kit.Lightning` + `Kit.ToonSmoke` | `shock_ring_broken`, `lightning_b`, `smoke_toon_4x4` | `#FFFFFF`, `#9FD0FF`, `#B7C6CA`, `#252B30` | 6 to 34 ring + 5 ground bolts + 28 dust ring | 1.40 |

- **Screen and camera:** Signature dragon dive (rule 6). `0.00 s`: `Kit.Flash` 1-frame cold-white pulse (`+0.30`), `Kit.Shake` `0.95 studs` decaying over `0.40 s`, FOV punch `+7 deg`.
- **Sound beats:** Takeoff: heavy leather wingbeat and thunder roll; `-1.30 s` piercing dive shriek and rushing wind tunnel; `0.00 s` heavy mountain-cracking impact boom and thunderclap; `+0.20 to +1.40 s` crackling static and rolling scree.
- **Server cue:** `wyrmCue` carries `stage = "dive"` and `"strike"` with `x, y, z, fx, fz, radius, impact`. **Missing cue:** `BossAttackService.luau:123-125` sends no cue when the orbit lap starts, so takeoff and sky trail cannot start until dive unless an `"orbit"` stage `Telegraph` or `BossHazard` cue is added at line 125 (`orbitRadius, orbitHeight, impact`).

### 6.2 AzureTail

- **Code location:** `BossAttackCatalog.luau:64`, `BossAttackService.luau:143-146,334-337`, `WyrmEffects.luau:90-105,144-162`. **Current quality:** Q2.
- **Move data:** `Tail`, `Element = Thunder`, windup `1.15 s`, radius `34 studs` (tail tip ~35 studs behind root), `Arc = 360 deg`, `Height = 7 studs`, `Recovery = 1.35 s`, Double Jump counter.
- **Reference beat:** `ref01` 3.0 to 3.2 s (wide horizontal ink-core wave) + `ref08` 0.2 to 0.4 s (twin spinning crescents) + `ref07` 3.4 to 4.0 s (ground lightning sparks and dust).
- **Warning:** At `-1.15 s`, `Kit.BrushTelegraph` stamps `seal_decal_inked` (`radius = 34 studs`) with a 360 deg closing ink-azure rim and crackling static along the coiled tail fin from `-0.50 s`.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.15 | `Kit.BrushTelegraph` | `seal_decal_inked`, `shock_ring_inked` | `#13203A`, `#877151`, `#9FD0FF` | 34 radius | 1.15 |
| -0.50 | `Kit.Lightning` (tail charge) | `lightning_a`, `spark_streak` | `#FFFFFF`, `#9FD0FF`, `#13203A` | 18 along tail fin | 0.50 |
| 0.00 | `Kit.Crescent` (360 tail swipe) | `slash_crescent_core`, `slash_crescent_inked` | `#13203A` ink core, `#9FD0FF` rim, `#FFFFFF` tip | 34 radius, y = 2.5 | 0.28 |
| +0.02 | `Kit.ShockRing` (2 low arcs) | `shock_ring_broken`, `shock_ring_inked` | `#FFFFFF`, `#9FD0FF`, `#13203A` | 14 to 36 radius, y = 1.0 | 0.35 |
| +0.03 | `Kit.Lightning` + `Kit.ToonSmoke` | `lightning_c`, `smoke_toon_4x4`, `shard_b_inked` | `#9FD0FF`, `#252B30`, `#B7C6CA` | 6 ground arcs + 10 kicked rock/dust ring | 0.65 |

- **Screen and camera:** Everyday wyrm sweep (rule 12). Clean screen. On hit or within 38 studs: shake `0.40 studs` (`0.18 s`).
- **Sound beats:** `-0.80 s` heavy tail drag across rock; `-0.18 s` deep tearing air whip; `0.00 s` thunderous snapping lash and spraying scree.
- **Server cue:** Existing `wyrmCue` (`stage = "mark"` and `"strike"`, `radius = 34, arc = 360, x, y, z, fx, fz`) carries all required fields.

### 6.3 WingSweep

- **Code location:** `BossAttackCatalog.luau:65`, `BossAttackService.luau:145-146,228-258,334-337`, `WyrmEffects.luau:90-101,144-162`. **Current quality:** Q2 (gust push has no VFX today).
- **Move data:** `PerilousSweep`, `Element = Thunder`, windup `1.15 s` (3-stud hop), radius `45 studs`, `Arc = 120 deg`, `Height = 8 studs`, `Gust = 40 studs` outward push over `0.40 s`, `Recovery = 1.35 s`, Double Jump counter.
- **Reference beat:** `ref07` 3.2 to 3.3 s (twin deep-indigo wing crescent ribbons) + `ref03` 2.6 to 3.4 s (air domes and ribbed wind tunnel sweeping forward). Fits a broad dragon wing blast that visibly pushes players 40 studs back.
- **Warning:** At `-1.15 s`, `Kit.BrushTelegraph` draws a 120 deg wedge (`seal_decal_inked` clipped to `120 deg`, `radius = 45 studs`) with bright leading edge lines and inward-drawing air streaks under both wings.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.15 | `Kit.BrushTelegraph` | `seal_decal_inked`, `cone_telegraph` | `#13203A`, `#877151`, `#9FD0FF` | 45 radius, 120 deg wedge | 1.15 |
| -0.50 | `Kit.Gather` | `wind_arcs`, `spark_streak` | `#B7C6CA`, `#9FD0FF`, `#13203A` | 24 pulling under raised wings | 0.50 |
| 0.00 | `Kit.Crescent` (twin wing sweeps) | `slash_crescent_core`, `slash_crescent_inked` | `#13203A` dark wing arcs, `#9FD0FF` edge | 45 radius, 120 deg | 0.28 |
| 0.00 to +0.40 (gust push) | `Kit.Dash` (4 expanding gust curtains) | `wind_ring`, `wind_arcs`, `speedlines_linear` | `#FFFFFF`, `#B7C6CA`, `#13203A` | 40 wide advancing 45 studs in 0.40 s | 0.45 |
| +0.02 | `Kit.Lightning` + `Kit.ToonSmoke` | `lightning_d`, `smoke_toon_4x4` | `#9FD0FF`, `#B7C6CA`, `#252B30` | 4 wind-borne arcs + sweeping summit snow/dust | 0.70 |

- **Screen and camera:** Clean screen. On hit or inside wedge: directional push shake `0.45 studs` (`0.22 s`) + brief FOV kick `+3 deg`.
- **Sound beats:** `-1.00 s` heavy unfurling wing leather creak; `-0.30 s` deep air inhale; `0.00 s` concussive wind boom; `+0.05 to +0.45 s` roaring alpine gale rush.
- **Server cue:** `wyrmCue` sends `stage = "mark"` and `"strike"` with `radius = 45, arc = 120, fx, fz`. **Missing field:** `wyrmCue` does not send `gust` (`40`), though the client can read `Catalog.Wyrm` or `BossAttackService.luau:80` can pass `gust = a.Gust` so the gust-curtain travel distance stays server-driven.

### 6.4 DescendingThunder (7 Bolts)

- **Code location:** `BossAttackCatalog.luau:66`, `BossAttackService.luau:88-108,305-313`, `WyrmEffects.luau:13,90-155`. **Current quality:** Q3.
- **Move data:** `Leap`, `Element = Thunder`, `Count = 7`, windup/lead `1.20 s` per bolt (`THUNDER_LEAD = 1.2`), `Interval = 0.24 s` (`1.44 s` from bolt 1 to bolt 7), `Radius = 10 studs` each, `Height = 10 studs`, recovery `1.20 s` after bolt 7. Bolts drop from `+115 studs`.
- **Reference beat:** `ref07` 2.8 to 4.2 s (vertical lightning strike column, dark indigo detonation puff, chunky dust) + `ref08` 0.0 to 0.4 s (crisp floor star stamp and radial shards).
- **Warning:** Each of the 7 sites stamps `Kit.BrushTelegraph` (`seal_decal_inked`, `radius = 10 studs`) exactly `1.20 s` before its bolt (`WyrmEffects.luau:107`), closing inward as a vertical hair-thin `#13203A` tracer line drops from the cloud deck in the last `0.25 s`.
- **Layer table (per bolt, repeated 7 times at 0.24 s intervals):**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.20 | `Kit.BrushTelegraph` | `seal_decal_inked`, `shock_ring_inked` | `#13203A`, `#9FD0FF`, `#FFFFFF` | 10 radius | 1.20 |
| -0.25 | `Kit.Lightning` (leader tracer) | `lightning_a` | `#13203A`, `#9FD0FF` | 0.6 wide x 115 vertical | 0.25 |
| 0.00 | `Kit.Lightning` (main bolt + 2 forks) | `lightning_b`, `lightning_c`, `lightning_d` | `#FFFFFF` core, `#9FD0FF` halo, `#13203A` ink edge | 3.2 core x 115 vertical | 0.20 |
| 0.00 | `Kit.Flare` + `Kit.GroundPlate` | `impact_star_inked`, `star_decal_inked`, `crack_decal_glow` | `#FFFFFF`, `#9FD0FF`, `#13203A` | 14 burst + 12 scorch star | 0.14 / 1.40 |
| +0.02 | `Kit.Shards` + `Kit.ShockRing` | `shard_a_inked`, `shock_ring_broken` | `#13203A`, `#9FD0FF`, `#FFFFFF` | 8 lightning-glass spikes + 10 ring | 0.35 |
| +0.03 | `Kit.ToonSmoke` + `Kit.Sparks` | `smoke_toon_4x4`, `spark_streak`, `cross_star_inked` | `#252B30`, `#B7C6CA`, `#9FD0FF` | 8 dust column + 14 sparks | 0.65 |

- **Screen and camera:** Everyday multi-bolt strike (rule 12). No screen wash (7 bolts in 1.44 s would violate flash safety). Per bolt within 25 studs: distance-attenuated shake `0.30 studs` (`0.12 s`).
- **Sound beats:** `-1.20 s` high rising static hum per ring; `0.00 s` crisp overhead thunder whip-crack (7 rapid staggered cracks `0.24 s` apart) and sizzle on wet summit stone.
- **Server cue:** Existing `wyrmCue` (`Telegraph` for bolt 1, `BossHazard` for bolts 2 to 7 at `"mark"`, then `"strike"` per bolt) carries all required fields.

### 6.5 StormVanish

- **Code location:** `BossAttackCatalog.luau:67`, `BossAttackService.luau:126-135,271-279,300-304`, `WyrmEffects.luau:194-208,244-308`. **Current quality:** Q3.
- **Move data:** `Leap`, `Element = Thunder`, `Duration = 1.20 s` depart rise to `+52 studs`, then `Windup = 1.50 s` invulnerable sky warn, arrival at `180 studs` from center (clamped to arena), `0` damage, `0.75 s` recovery.
- **Reference beat:** `ref07` 2.9 to 3.4 s (dense dark-indigo storm dome engulfing the body) + `ref05` 2.0 to 7.5 s (jagged lightning arcs dropping from an overhead cloud).
- **Warning:** At `depart`, Skarn dissolves into a dark storm cloud rising to `+52 studs`. At `warn` (`-1.50 s` before arrival), `Kit.BrushTelegraph` stamps `seal_decal_inked` (`radius = 14 studs`, matching `WyrmEffects.luau:269`) under a thickening dark thunderhead at `+52 studs` that flickers with internal arcs in the last `0.50 s`.
- **Layer table (times relative to arrival `t = 0.00`; depart runs `-2.70 to -1.50 s`):**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -2.70 (depart) | `Kit.ToonSmoke` + `Kit.Lightning` | `smoke_toon_4x4`, `lightning_a` | `#13203A`, `#252B30`, `#9FD0FF` | 36 dark thundercloud swallowing rig as body fades | 1.20 |
| -1.50 (warn) | `Kit.BrushTelegraph` | `seal_decal_inked`, `shock_ring_inked` | `#13203A`, `#9FD0FF` | 14 radius on floor | 1.50 |
| -1.50 (sky cloud) | `Kit.ToonSmoke` + `Kit.Gather` | `smoke_toon_4x4`, `spiral` | `#13203A`, `#252B30`, `#B7C6CA` | 48 storm cloud at y = +52 | 1.50 |
| -0.50 | `Kit.Lightning` (cloud flicker) | `lightning_b`, `lightning_c` | `#FFFFFF`, `#9FD0FF` | 20 internal cloud flashes | 0.50 |
| 0.00 (arrive) | `Kit.Lightning` + `Kit.Flare` | `lightning_d`, `impact_star_inked` | `#FFFFFF`, `#9FD0FF`, `#13203A` | 52 vertical bolt + 26 arrival burst | 0.22 |
| +0.02 | `Kit.ShockRing` + `Kit.ToonSmoke` | `shock_ring_broken`, `smoke_toon_4x4` | `#9FD0FF`, `#13203A`, `#B7C6CA` | 28 ground cloud ring (replaces body cloak) | 0.85 |

- **Screen and camera:** Clean screen (non-damaging reposition). Arrival within 60 studs: shake `0.40 studs` (`0.20 s`), world flash only.
- **Sound beats:** `-2.70 s` heavy rising thunder rush fading to distant muffled rumble; `-1.50 s` overhead rolling storm growl; `-0.50 s` sharp crackling pre-strike buildup; `0.00 s` crisp thunderbolt crack and dragon landing thud.
- **Server cue:** Existing `wyrmCue` `BossTeleport` (`stage = "depart"`, `"warn"`, `"arrive"`, `x, y, z, oy, height = 52, duration = 1.2, impact`) carries all required fields.

### 6.6 HeavenlyBreathRun

- **Code location:** `BossAttackCatalog.luau:68-69`, `BossAttackService.luau:138-142,222-227,314-332`, `WyrmEffects.luau:14,164-192,221-241`. **Current quality:** Q3.
- **Move data:** `Breath`, `Element = Thunder`, `Motion = Aerial` (hover at `+30 studs`), windup `2.00 s` (mouth glows last `0.80 s`), sweep `Duration = 3.00 s` across `Arc = 100 deg`, `Radius = 180 studs`, `HalfWidth = 7` (14 studs wide), `Height = 10 studs`, then `0.65 s` landing + `1.15 s` hold (`Ends = now + 1.80 s`), total `5.00 s` windup + sweep, Air Glide counter.
- **Reference beat:** `ref03` 0.7 to 5.3 s (corridor telegraph, spiral charge, ink-outlined plasma stream, arcing geyser plumes, lingering glowing scorch trench) + `ref05` 1.4 and 7.9 s (matching opening/closing bookend rings on a 5 s move, rule 13). Code sweeps `100 deg` over `3.00 s` from `+30 studs` hover rather than `ref03`'s single fixed punch, so the beam, impact splash, and cooling scorch strip track the moving ground tip continuously.
- **Warning:** At `-2.00 s`, `Kit.BrushTelegraph` draws the `100 deg` sweep arc (`seal_decal_inked` clipped to `100 deg`, `radius = 180 studs`) plus the bright opening corridor (`cone_telegraph`, `14 studs` wide) along the starting edge (`-50 deg`). At `-0.80 s`, `Kit.Gather` ignites an azure-white orb inside Skarn's jaw (`Muzzle`/`Jaw`) ringed by a dark-ink spiral (`ref03` charge).
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -2.00 | `Kit.BrushTelegraph` | `seal_decal_inked`, `cone_telegraph` | `#13203A`, `#877151`, `#9FD0FF` | 180 radius (100 deg fan) + 14 opening lane | 2.00 |
| -0.80 (mouth glow) | `Kit.Gather` + `Kit.Orb` | `spiral`, `glow_disc`, `lightning_a` | `#FFFFFF` core, `#9FD0FF`, `#13203A` ink spiral | 2 to 10 in jaw (Muzzle) | 0.80 |
| 0.00 (bookend open) | `Kit.Flash` + `Kit.Flare` + `Kit.ShockRing` | `diamond_burst_inked`, `shock_ring_inked` | `#FFFFFF`, `#9FD0FF`, `#13203A` | 18 muzzle burst + 22 upright sonic ring | 0.20 |
| 0.00 to +3.00 (sweep beam) | `Kit.Pillar` (angled jaw-to-floor beam) + `Kit.Lightning` | `energy_strip`, `brush_stroke_glow`, `lightning_b`, `lightning_c` | `#FFFFFF` core (3 wide), `#9FD0FF` sheath (9 wide), `#13203A` cel edge | 14 wide beam x ~182 long | 3.00 |
| 0.00 to +3.00 (moving tip) | `Kit.Shards` + `Kit.ToonSmoke` + `Kit.Sparks` | `shard_a_inked`, `smoke_toon_4x4`, `spark_streak` | `#FFFFFF`, `#9FD0FF`, `#13203A`, `#B7C6CA` | 14 wide geyser plumes + cel crests + sparks along sweep | 0.55 per plume |
| 0.00 to +3.00 (scorch arc) | `Kit.GroundPlate` (cooling trail) | `crack_decal`, `crack_decal_glow` | `#13203A` char + `#9FD0FF` cooling over 1.2 s | 14 wide arc along swept floor | 1.60 per segment |
| +3.00 (bookend close) | `Kit.ShockRing` + `Kit.ToonSmoke` | `shock_ring_inked`, `smoke_toon_4x4` | `#13203A`, `#9FD0FF`, `#B7C6CA` | 18 muzzle snuff ring + venting jaw mist | 0.55 |

- **Screen and camera:** Signature wyrm beam (rule 6). `0.00 s`: `Kit.Flash` 1-frame cold-white pulse (`+0.28`), `Kit.Shake` `0.80 studs` settling to continuous `0.25 stud` beam rumble during `+0.25 to +3.00 s`, FOV punch `+6 deg` easing back over `0.50 s`.
- **Sound beats:** `-2.00 s` heavy wing hover beats; `-0.80 s` rising turbine-like thunder inhale in the throat; `0.00 s` blinding sub-bass plasma roar; `+0.10 to +3.00 s` sustained crackling laser-thunder sweep and splitting summit rock; `+3.00 s` abrupt intake snuff and settling wind hiss.
- **Server cue:** Existing `wyrmCue` (`stage = "mark"` at `-2.00 s`, `"sweep"` at `0.00 s`, carrying `radius = 180, arc = 100, width = 7, duration = 3, oy, fx, fz`) carries all required fields.

### 6.7 Intro / Death (Azure Wyrm)

- **Code location:** `AIService.luau:1712` (`BossIntro`), `AIService.luau:1888` (`BossFinish`), `BossEffects.luau:136` (`BossDefeated`). **Current quality:** Q0.
- **Reference beat:** `ref07` 3.4 to 4.6 s (ambient ground arcs and drifting dust) + `ref02` 10.8 to 12.9 s (sky-pillar thunder dispersal on death).
- **Warning:** None.
- **Layer table (Intro at `BossIntro t = 0.00`; Death at `BossFinish / BossDefeated t = 0.00`):**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| Intro 0.00 | `Kit.Lightning` + `Kit.ToonSmoke` | `lightning_a`, `smoke_toon_4x4` | `#9FD0FF`, `#13203A`, `#B7C6CA` | 30 rolling summit fog + 3 crest sparks | 2.40 |
| Intro +1.20 | `Kit.ShockRing` | `wind_ring` | `#B7C6CA`, `#13203A` | 48 wing-unfurl gust ring | 0.65 |
| Death 0.00 | `Kit.Flash` + `Kit.Lightning` | `impact_star_inked`, `lightning_b`, `lightning_c` | `#FFFFFF`, `#9FD0FF`, `#13203A` | 45 burst + 6 skyward discharge bolts | 0.90 |
| Death +0.15 | `Kit.Pillar` + `Kit.Drift` | `energy_strip`, `cross_star_inked`, `smoke_toon_4x4` | `#9FD0FF`, `#B7C6CA`, `#13203A` | 28 fading storm column + rising mist | 2.00 |

- **Screen and camera:** Intro uses `BossHandoff` shot plus `0.25 stud` tremor on wing unfurl (`+1.20 s`). Death uses shared Boss Death impact frame and finish shot (Section 7.2).
- **Sound beats:** Intro: high summit gale, rattling thunder, and deep dragon snort. Death: cracking storm discharge fading into calm mountain wind.
- **Server cue:** `BossIntro`, `BossFinish`, and `BossDefeated` carry all required fields.

---

## 7. Shared Boss Systems (All Bosses)

### 7.1 Gap Closers (`Pursuit`: Pillar, Lunge, Aerial, Teleport)

- **Code location:** `BossRoster.luau:46,60,92`, `BossTactics.luau:72-81` (fires `Id = "Pursuit"`, `Kind = "Leap"`, `Windup = 1.00 s`, `Radius = 18 studs`), `BossMotion.luau:153-226`. **Current quality:** Q0 (no motion VFX; only generic Telegraph ring + BossHazard wave). Note: Titan and Wyrm set `GapCloser = nil` (`BossRoster.luau:72,81`).
- **Move data:** Fires when target stays beyond `40 studs` (`36` for Shen) for `2.5 s` (`Cooldown = 7 s`). `Motion` per boss: Shen = `Lunge`, Baize = `Pillar`, Wu = `Teleport`, Twins = `Lunge`.
- **Reference beat:** `ref08` 1.1 to 1.4 s (cylindrical wind-ring wake for Lunge/Aerial/Pillar) + `ref04` 2.8 to 4.0 s (vertical rift for Wu's Teleport). Palette follows the boss's own kit (jade/crimson for Shen, frost-inked for Baize, gold/crimson for Wu, storm/ember-inked for Twins).
- **Warning:** At `-1.00 s`, `Kit.BrushTelegraph` stamps `seal_decal` (or `seal_decal_inked` in daylight, `radius = 18 studs`) at landing `aim`, with a takeoff dust/rift cue at the boss's origin.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.00 | `Kit.BrushTelegraph` | `seal_decal` / `seal_decal_inked` | Boss identity + `#252B30` | 18 radius at aim | 1.00 |
| -1.00 (takeoff) | `Kit.Dash` (Lunge/Pillar/Aerial) or `Kit.CrossFlash` (Wu Teleport) | `wind_ring`, `smoke_toon_4x4` (or `void_disc`, `slash_line_core` for Wu) | Boss glow + `#252B30` | 10 takeoff burst | 0.35 |
| -0.75 to 0.00 | `Kit.Dash` (flight wake) | `wind_ring` | Boss glow + `#B7C6CA` | 4 rings (8 to 14) along travel | 0.30 per ring |
| 0.00 (landing) | `Kit.ShockRing` + `Kit.ToonSmoke` + `Kit.Sparks` | `shock_ring_broken`, `smoke_toon_4x4`, `spark_streak` | Boss core, glow, `#252B30` | 4 to 18 ring + 10 dust cloud | 0.50 |

- **Screen and camera:** Everyday gap closer (rule 12). Clean screen. On hit only: shake `0.35 studs` (`0.16 s`).
- **Sound beats:** `-1.00 s` heavy launch stomp (or paper-tear fold for Wu); `-0.40 s` rushing air wake; `0.00 s` crisp landing thud and stone scuff.
- **Server cue:** `BossAttackService.start` sends `Telegraph` (`move = "Pursuit", kind = "Leap", radius = 18, ox, oz, x, y, z, impact`) and `BossHazard`. **Missing field:** `Telegraph` does not include `motion` (`"Pillar" | "Aerial" | "Lunge" | "Teleport"`), so the client must either infer motion from `AsuraEncounter` or Combat Systems adds `motion = attack.Motion` to `Telegraph`.

### 7.2 Boss Death (`BossFinish` and `BossDefeated`)

- **Code location:** `AIService.luau:1880-1898`, `BossDuo.luau:53-59`, `BossEffects.luau:136`. **Current quality:** Q2 (Sanguine `Magic.death` ring/forks + finish camera shot).
- **Reference beat:** `ref04` 15.5 to 17.5 s (2-frame stark ink starburst cut into wide horizontal flare, orbiting ink shards, and fine dissipating sparks) + `ref02` 15.1 to 16.4 s (clean bloom settle). Fits every boss victory moment without hiding the death animation.
- **Warning:** None.
- **Layer table (times relative to `BossFinish` / `BossDefeated` `t = 0.00`):**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Flash` + `Kit.SpeedLines` | `speedlines_radial`, `halftone` | `#252B30` ink on `#FFFBEA` (2 frames) | full screen | 0.06 |
| 0.00 | `Kit.Flare` (anamorphic cross) | `flare4`, `impact_star` | `#FFFBEA` core, `#FFD27A` (or boss glow), `#252B30` | 28 horizontal x 12 vertical | 0.45 |
| +0.04 | `Kit.ShockRing` (2 concentric rings) | `shock_ring`, `shock_ring_broken` | `#FFD27A`, boss glow, `#252B30` | 4 to 38 (scaled to boss extents) | 0.85 |
| +0.06 | `Kit.Shards` + `Kit.Drift` | `shard_a`, `lotus_petal_4x4`, `cross_star` | `#252B30`, `#877151`, `#FFD27A` | 24 ink shards + 30 rising ash/essence motes | 2.20 |
| +0.40 | `Kit.ToonSmoke` (dissolve shroud) | `smoke_toon_4x4` | `#252B30`, `#877151` | boss extents rising ash veil | 1.80 |

- **Screen and camera:** Deathblow / victory spectacle (rule 6). `0.08 s` hitstop on killing deathblow, 2-frame ink impact cut (`Kit.Flash` + `Kit.SpeedLines`), `Kit.Shake` `0.90 studs` (`0.38 s`), FOV `-8 deg` punch into existing `BossShot` camera.
- **Sound beats:** `-0.04 s` vacuum silence; `0.00 s` deep resonant temple bell and sharp seal-shatter crack; `+0.25 to +2.20 s` rising crystalline essence chime and dispersing ash wind.
- **Server cue:** Existing `BossFinish` (`boss, with?`) and `BossDefeated` carry all required fields.

### 7.3 Boss Weapon Skin Trails (`SkinWeaponFx`)

- **Code location:** `SkinWeaponFx.luau:15-21` (`LOOKS` table has entries only for `CursedSwordsman` and `HollowBellWarden` today; Shen, Zhao, Bull, and Wu have none). **Current quality:** Q3 (for the two covered looks) / Q0 (for Shen, Zhao, Bull, Wu).
- **Reference beat:** `ref07` 3.4 to 5.0 s (tight lingering blade flames and crackling edge arcs) + `ref01` 2.7 s (dark ink core inside bright swing ribbon).
- **Warning:** None (always-on weapon identity and active-strike ribbon driven by `AsuraStrike`).
- **Layer table (per boss `LOOKS` entry to add in `SkinWeaponFx.luau`):**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| Idle (continuous) | Blade embers + smoke (`SkinWeaponFx`) | `spark_streak`, `smoke_toon_4x4` | Shen P1 `#5FE0B9`/`#252B30`, Shen P2 `#FF3B4E`/`#1A0B0E`, Zhao `#9FD0FF`/`#13203A`, Bull `#FFB066`/`#252B30`, Wu `#FFD27A`/`#252B30` | 0.25 to 1.2 along weapon volume | continuous while alive |
| -0.10 to Active end + 0.08 | `Kit.Crescent` (blade ribbon) | `slash_strip`, `brush_stroke` | Dark core + boss glow edge | blade base to tip | strike active + 0.18 |
| +Active * 0.5 | `Kit.Sparks` | `spark_streak` | Boss core flash + glow | 12 to 14 sparks emitted off blade mid | 0.25 |

- **Screen and camera:** None.
- **Sound beats:** None (handled by weapon swing audio).
- **Server cue:** No new server cue needed. Driven by existing `AsuraDefinition`, `AsuraBossSkin` (`AsuraRole = "Weapon"`), and `AsuraStrike` attribute (`SkinWeaponFx.luau:106-124`). Verify weapon subparts on Shen, Zhao, Bull, and Wu skins carry `AsuraRole = "Weapon"`.

---

## 8. Minibosses and Regular Enemies

All minibosses and regular enemies live in `WorldDefinitions.luau:397-718` and spawn across daylight outdoor regions (The Bellwood, The Saltreach, The Ashen Stair), so every ground warning and bright spark uses `*_inked` variants (rule 9). Because these enemies appear constantly and in packs, every move below strictly follows rule 12: no full-screen washes, no impact frames, and camera shake capped at `<= 0.40 studs` decaying in `<= 0.20 s` (distance-attenuated).

### 8.1 Hollow-Bell Warden (Miniboss)

- **Region:** The Bellwood, desecrated grave field (`Overworld.luau:143`, `WorldDefinitions.luau:454-489`).
- **Scale and weapon:** Scale 1.35 (~7 studs tall), Guandao (crescent-moon spade; already has bell-ember `SkinWeaponFx.luau:19-20`).
- **Palette:** Ember and Bronze. Identity `#877151` (cracked bronze) and `#D18A56` (bell ember), glow `#FFB066`, core flash `#FFF3DC`, dark accent `#252B30` (grave ink smoke).
- **Primary refs:** `ref08` (double-line floor seal and staggered partial shock arcs), `ref07` (chunky ground dust).

#### 8.1.1 HollowToll

- **Code location:** `WorldDefinitions.luau:477-483`, `AIService.luau:733-785,1019-1020`, `GameFeelController.luau:264-277`. **Current quality:** Q3 (impact ring + rupture decals + camera impulse; **Q0 ground warning** because `scheduleShockwave` sends no `kind, x, z`).
- **Move data:** Signature `Shockwave`, windup `1.10 s`, radius `13 studs`, height `6 studs` above root, unblockable (Clear / Air Glide counter).
- **Reference beat:** `ref08` 0.0 to 0.4 s (floor seal stamp, radial burst, two spinning ground crescents) + `ref04` 11.8 s (ringing bronze bell wave).
- **Warning:** At `-1.10 s`, `Kit.BrushTelegraph` stamps `seal_decal_inked` (`radius = 13 studs`) centered on the Warden, with an inner bronze ring closing smoothly to `0.00 s` while ember motes gather at the cracked bronze bell on its shoulders.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.10 | `Kit.BrushTelegraph` | `seal_decal_inked`, `shock_ring_inked` | `#252B30` ink, `#877151` bronze, `#FFB066` fill | 13 radius | 1.10 |
| -0.60 | `Kit.Gather` | `spark_streak`, `smoke_toon_4x4` | `#FFB066`, `#252B30` | 5 pulsing inside bell rim | 0.60 |
| 0.00 | `Kit.Flare` + `Kit.ShockRing` (2 acoustic arcs) | `impact_star_inked`, `shock_ring_broken`, `shock_ring_inked` | `#FFF3DC` core, `#FFB066` rim, `#252B30` ink | 3 to 14 expanding bell wave | 0.42 |
| +0.02 | `Kit.GroundPlate` | `crack_decal`, `crack_decal_glow` | `#252B30`, `#D18A56` cooling to `#877151` | 13 grave-earth cracks | 1.80 |
| +0.03 | `Kit.ToonSmoke` + `Kit.Sparks` | `smoke_toon_4x4`, `spark_streak` | `#877151`, `#252B30`, `#FFB066` | 12 low dust ring + 18 bell embers | 0.75 |

- **Screen and camera:** Miniboss signature (rule 12). World flash only (`PointLight` at bell `0.15 s`). Distance-attenuated shake `<= 0.40 studs` decaying in `0.20 s`.
- **Sound beats:** `-1.10 s` heavy spade haft draw-back and dull bronze vibration; `0.00 s` cracked temple bell toll with deep sub-bass ring and scattering gravel.
- **Server cue:** `AIService.scheduleShockwave` (`AIService.luau:737`) currently omits `kind, x, z`. Planned `AIService` telegraph fields (`kind = "Circle"`, `radius = 13`, `x, z`, `impact`) carry everything needed.

---

### 8.2 Grave-Robber Captain (Miniboss)

- **Region:** The Saltreach (AridBasin), Canyon Tomb forecourt (bright sand and dry stone; `Overworld.luau:146-156`, `WorldDefinitions.luau:495-541`).
- **Scale and weapon:** Scale 1.1 (~5.5 studs tall), Guandao (pick-staff stand-in).
- **Palette:** Dry Earth and Bronze + Pale Salt. Identity `#877151` (weathered bronze/sand) and `#D18A56` (dry rust-amber), glow `#FFB066` (for LowSweep spark), dark accent `#252B30` (sumi ink for daylight sand contrast). ThrownSalt stays unlit pale salt `#E2DED2` and `#B7C6CA` (`GameFeelController.luau:241-244`).
- **Primary refs:** `ref01` (low ink-core sweep and sand puffs), `ref08` (floor seal warning and crisp sand/salt wake).

#### 8.2.1 LowSweep

- **Code location:** `WorldDefinitions.luau:521-528`, `AIService.luau:733-785,1019-1020`, `GameFeelController.luau:264-277`. **Current quality:** Q3 (impact ring + rupture; **Q0 ground warning**).
- **Move data:** Signature `Shockwave`, windup `0.90 s`, radius `9 studs`, `Reach = 2.5 studs` (low ground sweep: a jump clears it; `AIService.luau:766`), unblockable (Dodge / Jump counter).
- **Reference beat:** `ref01` 3.0 to 3.2 s (low horizontal sweep wave) + `ref08` 0.1 to 0.4 s (double-line seal + low crescent).
- **Warning:** At `-0.90 s`, `Kit.BrushTelegraph` stamps `seal_decal_inked` (`radius = 9 studs`) flat on the sand with a tight low-hugging inner ring closing inward to `0.00 s`.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.90 | `Kit.BrushTelegraph` | `seal_decal_inked`, `shock_ring_inked` | `#252B30`, `#877151`, `#D18A56` | 9 radius | 0.90 |
| 0.00 | `Kit.Crescent` (low 360 sweep) | `slash_crescent_core`, `slash_crescent_inked` | `#252B30` core, `#FFB066` edge, `#FFF3DC` tip | 9 radius, y = 1.0 | 0.22 |
| +0.02 | `Kit.ToonSmoke` + `Kit.Sparks` | `smoke_toon_4x4`, `spark_streak` | `#877151` dry sand, `#252B30`, `#FFB066` | 9 low sand spray + 12 stone sparks | 0.55 |
| +0.03 | `Kit.GroundPlate` | `crack_decal` | `#252B30`, `#877151` | 9 shallow gouge ring | 1.20 |

- **Screen and camera:** Rule 12 clean screen. Shake `<= 0.30 studs` (`0.15 s`) on nearby/hit.
- **Sound beats:** `-0.60 s` pick-staff scraping sand; `0.00 s` heavy low steel whoosh and dry grit spray.
- **Server cue:** Needs planned `AIService` telegraph fields (`kind = "Sweep"`, `radius = 9`, `x, z`, `impact`) on `scheduleShockwave`.

#### 8.2.2 ThrownSalt

- **Code location:** `WorldDefinitions.luau:529-538`, `AIService.luau:752,966-981,1022-1025`, `GameFeelController.luau:241-268`. **Current quality:** Q1 (4 to 10 pale smoke motes on landing; **Q0 ground warning**).
- **Move data:** Signature `Shockwave`, `Thrown = true`, `Kind = "Salt"`, windup `1.00 s` (tracks target until `t = -0.35 s`, `THROW_LOCK = 0.35`, then locks landing spot), `Range = 9 to 20 studs`, radius `6 studs`, unblockable (Dodge counter). Deliberately quiet and non-glowing (`GameFeelController.luau:242`).
- **Reference beat:** `ref01` 2.4 to 2.6 s (non-emissive ground dust ring) + `ref08` 1.1 to 1.4 s (tiny airborne arc wake). Kept strictly non-emissive (`LightEmission = 0`) so it reads as coarse salt grit, never magic.
- **Warning:** From `-1.00 s`, `Kit.BrushTelegraph` draws a thin non-glowing `seal_decal_inked` (`radius = 6 studs`) at the target's feet, tracking gently until `-0.35 s`, then locking in crisp `#252B30` ink as the Captain's hand flicks salt along an arc (`-0.35 to 0.00 s`).
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.00 | `Kit.BrushTelegraph` | `seal_decal_inked` | `#252B30`, `#B7C6CA` (LightEmission 0) | 6 radius at landing spot | 1.00 |
| -0.35 (throw arc) | `Kit.Orb` (grit arc) | `wind_ring`, `smoke_toon_4x4` | `#E2DED2`, `#B7C6CA` (LightEmission 0) | 1.2 tossing puff + 2 tiny wake rings | 0.35 |
| 0.00 | `Kit.ToonSmoke` + `Kit.Debris` | `smoke_toon_4x4`, `salt_grit` | `#E2DED2`, `#B7C6CA`, `#877151` (LightEmission 0) | 6 low salt cloud + 14 falling grains | 0.85 |

- **Screen and camera:** None (deliberately quiet; no shake, no flash, no rupture).
- **Sound beats:** `-0.35 s` dry flick of cloth and sand; `0.00 s` soft granular salt hiss and scatter.
- **Server cue:** `AIService.luau:1020-1025` calls `scheduleShockwave` *before* setting `scheduled.Origin = target.Root.Position`, and updates `Origin` until `impact - 0.35 s` (`THROW_LOCK`). Needs planned `AIService` telegraph fields (`kind = "Salt"`, `radius = 6`, `x, z` = target aim, `impact`) plus either `target = target.Id` (so client tracks until `-0.35 s`) or a lock update cue at `t = -0.35 s`.

---

### 8.3 Toll Captain (Miniboss)

- **Region:** The Saltreach (AridBasin), Basin Cistern to Dune Ruin road (`Overworld.luau:157-167`, `WorldDefinitions.luau:571-608`).
- **Scale and weapon:** Scale 1.1 (~5.5 studs tall), Guandao (bell-tipped toll-pole stand-in).
- **Palette:** Aged Bronze and Road Dust. Identity `#877151` (aged bronze) and `#D18A56` (dry brass-ember), glow `#FFD27A` (subtle bell glint on pole tip), core flash `#FFFBEA`, dark accent `#252B30` (sumi ink).
- **Primary refs:** `ref03` (corridor thrust telegraph `cone_telegraph` and linear release), `ref01` (sharp linear needle thrust and wind rings).

#### 8.3.1 TollThrust

- **Code location:** `WorldDefinitions.luau:596-605`, `AIService.luau:752,772-777,966-981,1026-1031`, `GameFeelController.luau:270`. **Current quality:** Q0 (heavy whoosh sound only; no ground warning and no thrust visual).
- **Move data:** Signature `Shockwave`, `Kind = "Thrust"`, windup `0.85 s` (tracks facing until `t = -0.35 s`, `THROW_LOCK`), linear corridor `Radius = 14 studs` long, `HalfWidth = 2.5 studs` (5 studs wide), `Unblockable = false` (Deflect / Block / Sidestep counter).
- **Reference beat:** `ref03` 0.7 to 2.8 s (corridor floor telegraph into sharp linear thrust) + `ref01` 4.9 to 5.2 s (speed-cone needle and nested neutral wind rings). Scaled down to a grounded `5 x 14 stud` polearm lunge.
- **Warning:** At `-0.85 s`, `Kit.BrushTelegraph` draws `cone_telegraph` (`5 studs` wide x `14 studs` long) in `#252B30` ink and `#877151` aged bronze with an advancing pale-gold fill reaching the tip at `0.00 s`. A crisp `flare4` glint sits on the bell-pole tip at `-0.35 s` when aim locks.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.85 | `Kit.BrushTelegraph` | `cone_telegraph`, `brush_stroke` | `#252B30` ink, `#877151` edge, `#FFD27A` fill | 5 wide x 14 long | 0.85 |
| -0.35 (aim lock) | `Kit.Flare` | `flare4` | `#FFFBEA`, `#FFD27A` | 2.5 glint on pole tip | 0.30 |
| 0.00 | `Kit.Dash` + `Kit.CrossFlash` | `slash_line_core`, `slash_line_glow`, `wind_ring` | `#252B30` core, `#FFFBEA` needle, `#B7C6CA` 3 wind rings | 3 wide x 14 thrust line + 4 to 7 rings | 0.22 |
| +0.02 | `Kit.Sparks` + `Kit.ToonSmoke` | `spark_streak`, `smoke_toon_4x4` | `#FFD27A`, `#877151`, `#252B30` | 10 sparks + rear boot skid dust | 0.35 |

- **Screen and camera:** Clean screen (rule 12). On hit only: shake `0.25 studs` (`0.12 s`).
- **Sound beats:** `-0.85 s` iron toll-pole brace and faint brass ring; `-0.35 s` sharp bell click on lock; `0.00 s` heavy piercing air whoosh and road dust scrape.
- **Server cue:** `AIService.luau:1020-1031` calls `scheduleShockwave` *before* setting `DirX, DirZ` and updates facing until `impact - 0.35 s`. Beyond the planned `AIService` fields (`kind = "Thrust"`, `radius = 14`, `x, z`, `impact`), `TollThrust` needs `width = 2.5` (half-width) and `fx, fz` (or `yaw`, plus `target` id for pre-lock tracking). Also `Shockwave` cue at line 752 should pass `fx, fz` so the thrust line aligns with the locked server corridor.

---

### 8.4 Regular Enemy and Miniboss Weapon Swings (Shared Strings)

Light combos share their VFX per weapon family. Every swing below replaces the flat Sanguine crescent with `VfxKit` ink-core crescents and wind puffs (`ref01` 2.7 to 3.2 s) while keeping the screen completely clean (rule 12). All startup/active/recovery times below are Tempo-resolved (`Scalar = 1.4`, 60 Hz; `WeaponSchema.luau:140-163`, `Tempo.luau:66-72`).

#### 8.4.1 Unarmed Swings (Oath-Bound Monk, Sparring Phantom)

- **Code location:** `WorldDefinitions.luau:398-422,695-717`, `WeaponSchema.luau:298-382`, `AIService.luau:483-510`. **Current quality:** Q2.
- **Move data:** Scale 1.0 (~5 studs). Lights L1 to L4: startup `0.083 to 0.100 s`, active `0.033 to 0.050 s`, reach `4.0 to 4.5 studs`, arc `20 to 60 deg`. Heavy `IronMountainElbow`: startup `0.283 s`, reach `4.2`. Alternate Heavy `HangingPalm` (Oath-Bound Monk, `WorldDefinitions.luau:405`, `WeaponSchema.luau:374`): startup `1.100 s` (66 scaled ticks), active `0.050 s`, recovery `0.400 s`, reach `4.2`. Art `SunderingQiPalm` (unblockable): startup `0.233 s` (delayed to `>= 0.45 s` lead by `AIService.luau:111`), reach `5.0`.
- **Reference beat:** `ref01` 3.5 to 4.5 s (compact hit flashes and air puffs) + `ref04` 14.5 to 15.4 s (hanging palm glint during the `1.100 s` delay). Palette: weathered jade `#668B7F` / `#5FE0B9` + `#252B30` ink (Sparring Phantom uses pale mist `#B7C6CA` / `#5FE0B9`).
- **Warning:** Lights have none (`AIService.luau:488`). Heavies (`IronMountainElbow` `0.283 s`, `HangingPalm` `1.100 s`) draw a compact forward floor arc (`seal_decal_inked`, `radius = 4.5`) and a holding `flare4` glint on the raised palm during `HangingPalm`'s `1.100 s` hang. `SunderingQiPalm` (`>= 0.45 s`) stamps a crisp bronze-ink `5 stud` arc (`seal_decal_inked`) and inward palm gather.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.10 (HangingPalm) / -0.45 (Art) | `Kit.BrushTelegraph` + `Kit.Flare` | `seal_decal_inked`, `flare4` | `#252B30`, `#877151`, `#5FE0B9` | 4.5 to 5.0 arc + 2.0 palm glint | 1.10 / 0.45 |
| 0.00 (L1 to L4) | `Kit.Dash` + `Kit.Sparks` | `wind_arcs`, `spark_streak` | `#B7C6CA`, `#252B30`, `#5FE0B9` | 3.5 fist punch air arc + 6 sparks | 0.14 |
| 0.00 (Heavy / HangingPalm / Art) | `Kit.Crescent` + `Kit.Flare` + `Kit.ShockRing` | `slash_crescent_inked`, `diamond_burst_inked`, `wind_ring` | `#252B30`, `#5FE0B9`, `#EFFFF8` | 5.0 palm shock burst + 2 wind rings | 0.22 |
| +0.02 (Heavy / Art) | `Kit.ToonSmoke` | `smoke_toon_4x4` | `#877151`, `#252B30` | 3.5 ground foot dust | 0.35 |

- **Screen and camera:** Clean screen (rule 12). Hit shake from `CombatFeedback` only (`<= 0.25 studs`).
- **Sound beats:** `HangingPalm`: `-0.90 s` tense cloth-and-breath hold, `-0.12 s` palm snap whoosh, `0.00 s` heavy blunt palm crack. `SunderingQiPalm`: `-0.45 s` short resonant Qi hum, `0.00 s` hollow shock-thump.
- **Server cue:** Heavies and Art use `AIService.publishTelegraph` (`AIService.luau:489`); planned fields (`kind, radius, x, z, impact`) add the floor arc, and adding `yaw` aligns directional palm/elbow arcs.

#### 8.4.2 Dao Swings (Unrelieved Guard, Grave-Robber Digger, Salt-Road Bandit, Stair Deserter)

- **Code location:** `WorldDefinitions.luau:423-448,543-565,610-632,669-691`, `WeaponSchema.luau:457-528`, `SkinWeaponFx.luau:16-17`. **Current quality:** Q2 (Q3 for Unrelieved Guard with red `SkinWeaponFx`).
- **Move data:** Scales 1.0 (`1.2` for Unrelieved Guard, ~6 studs). Lights L1 to L4: startup `0.100 to 0.150 s`, active `0.050 to 0.067 s`, reach `6.8 to 7.2 studs`, arc `60 to 150 deg`. Heavy `ButchersMoonArc`: startup `0.317 s`, reach `7.5`, arc `110 deg`. Art `CrimsonGaleMassacre`: startup `0.267 s` (delayed to `>= 0.25 s` Heavy lead), active `0.167 s`, reach `7.5`, arc `180 deg`.
- **Reference beat:** `ref01` 2.7 to 3.2 s (dark ink-core crescent with sharp spark tail). Palette: `#252B30` ink + `#877151` steel-bronze for raiders/deserters; `#1A0B0E` ink + `#FF3B4E` crimson curse edge for Unrelieved Guard (keeping `SkinWeaponFx` blade fire).
- **Warning:** Lights have none. `Dao_Heavy` (`0.317 s`) and `Dao_Art` (`0.267 s`) stamp a `7.5 stud` forward floor arc (`seal_decal_inked`, `110 deg` or `180 deg`).
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.32 (Heavy) / -0.27 (Art) | `Kit.BrushTelegraph` | `seal_decal_inked`, `brush_stroke` | `#252B30`, `#877151` (`#FF3B4E` Guard) | 7.5 radius (110 or 180 deg) | 0.32 / 0.27 |
| 0.00 (L1 to L4) | `Kit.Crescent` | `slash_crescent_core`, `slash_crescent_inked` | `#252B30` core, `#B7C6CA` / `#FF3B4E` (Guard) rim | 7.0 radius, 60 to 150 deg | 0.14 |
| 0.00 (Heavy / Art) | `Kit.Crescent` + `Kit.Sparks` | `slash_crescent_core`, `slash_crescent_inked`, `spark_streak` | `#252B30`, `#FFB066` or `#FF3B4E`, `#FFF3DC` | 7.5 to 8.0 radius + 12 sparks | 0.20 |
| +0.02 (Heavy / Art) | `Kit.ToonSmoke` | `smoke_toon_4x4` | `#877151`, `#252B30` | 3.5 dust flick | 0.32 |

- **Screen and camera:** Clean screen (rule 12).
- **Sound beats:** Crisp steel sabre air-whooshes escalating on L4; heavier dragging sabre draw and low steel hiss on Heavy/Art (plus faint ember crackle on Unrelieved Guard).
- **Server cue:** Needs planned `AIService` telegraph fields (`kind, radius, x, z, impact`) plus `yaw, arc` on `publishTelegraph` for Heavy/Art.

#### 8.4.3 Jian Swings (Quartermaster Seln, Miniboss)

- **Code location:** `WorldDefinitions.luau:640-667`, `WeaponSchema.luau:384-455`. **Current quality:** Q2.
- **Move data:** Scale 1.06 (~5.3 studs), chains all 4 lights continuously (`ComboContinueChance = 1`, `HeavyChance = 0`, `ArtChance = 0`). L1 `DartingThrust` (`0.100 s`, reach `7.5`, arc `10 deg`), L2 `RisingWillowCut` (`0.100 s`, reach `7.0`, arc `70 deg`), L3 `HorizonSweep` (`0.100 s`, reach `7.2`, arc `120 deg`), L4 `PiercingHeronLunge` (`0.133 s`, reach `8.5`, arc `10 deg`, lunge `4.0`).
- **Reference beat:** `ref01` 2.7 s and 3.5 to 4.5 s (razor-thin ink-core sword needles and clean deflectable crescents). Palette: cold garrison steel `#B7C6CA` / `#9FD0FF` subtle sheen + `#252B30` ink core.
- **Warning:** Light chain only (`AIService` sends no telegraph UI; weapon glint and posture carry the deflect rhythm).
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 (L1, L4 thrusts) | `Kit.CrossFlash` + `Kit.Dash` | `slash_line_core`, `slash_line_glow`, `wind_ring` | `#252B30` needle, `#FFFFFF` edge, `#B7C6CA` ring | 7.5 to 8.5 thrust line + 2.5 ring | 0.14 |
| 0.00 (L2, L3 cuts) | `Kit.Crescent` | `slash_crescent_core`, `slash_crescent_inked` | `#252B30` core, `#B7C6CA` rim, `#FFFFFF` tip | 7.2 radius, 70 to 120 deg | 0.14 |
| +0.01 (L4 finisher) | `Kit.Sparks` | `spark_streak` | `#FFFFFF`, `#9FD0FF` | 10 linear thrust sparks | 0.20 |

- **Screen and camera:** Clean screen (rule 12).
- **Sound beats:** Crisp, metallic four-beat fencing cadence: two sharp steel ticks, a slicing sweep, and a piercing whistling lunge on cut 4.
- **Server cue:** Driven by standard `AsuraStrike` combat swing events; no missing cue fields.

#### 8.4.4 Guandao Swings (Hollow-Bell Warden, Grave-Robber Captain, Toll Captain)

- **Code location:** `WorldDefinitions.luau:456,497,573`, `WeaponSchema.luau:530-593`, `SkinWeaponFx.luau:19-20`. **Current quality:** Q2 (Q3 for Hollow-Bell Warden with bell-ember `SkinWeaponFx`).
- **Move data:** Scales `1.35` (Warden) and `1.1` (Captains). Lights L1 to L3: startup `0.150 to 0.183 s`, active `0.067 s`, reach `10.5 to 11.0 studs`, arc `30 to 120 deg`. Heavy `GreenDragonReaping`: startup `0.383 s`, reach `12.0`, arc `160 deg`. Art `CrescentMoonCyclone` (unblockable, 360 deg): startup `0.317 s` (delayed to `>= 0.45 s` lead), active `0.183 s`, reach `11.5`, arc `360 deg`.
- **Reference beat:** `ref01` 2.7 to 3.2 s (wide ink-core crescent and ground puffs). Fixes `MOVE_INVENTORY.md`'s 160 deg crescent clamp so `CrescentMoonCyclone` draws a true 360 deg ink-core sweep.
- **Warning:** Lights have none. `Guandao_Heavy` (`0.383 s`) stamps a `12 stud` `160 deg` bronze-ink fan (`seal_decal_inked`). `Guandao_Art` (`>= 0.45 s`) stamps a full `11.5 stud` `360 deg` `seal_decal_inked` ring.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.38 (Heavy) / -0.45 (Art) | `Kit.BrushTelegraph` | `seal_decal_inked`, `shock_ring_inked` | `#252B30`, `#877151`, `#FFB066` | 12 (160 deg) or 11.5 (360 deg) | 0.38 / 0.45 |
| 0.00 (L1 to L3) | `Kit.Crescent` | `slash_crescent_core`, `slash_crescent_inked` | `#252B30`, `#877151` (`#FFB066` Warden) | 10.5 to 11.0 radius | 0.16 |
| 0.00 (Heavy / Art 360) | `Kit.Crescent` + `Kit.Sparks` | `slash_crescent_core`, `slash_crescent_inked`, `spark_streak` | `#252B30`, `#FFB066`, `#FFF3DC` | 12.0 (160 deg) or 11.5 (true 360) + 14 sparks | 0.24 |
| +0.03 (Heavy / Art) | `Kit.ToonSmoke` | `smoke_toon_4x4` | `#877151`, `#252B30` | 4.5 floor sweep dust | 0.38 |

- **Screen and camera:** Clean screen (rule 12).
- **Sound beats:** Deep heavy polearm air cuts; resonant bronze ring on Heavy and spinning double-whoosh on `CrescentMoonCyclone`.
- **Server cue:** Needs planned `AIService` telegraph fields (`kind, radius, x, z, impact`) plus `yaw, arc` on `publishTelegraph` for Heavy/Art.

---

### 8.5 Shared Mob Warnings and Lifecycle

#### 8.5.1 Telegraph for Any Mob Heavy or Weapon Art

- **Code location:** `AIService.luau:483-495` (`publishTelegraph`), `AIService.luau:733-742` (`scheduleShockwave`), `BossEffects.luau:171`. **Current quality:** Q0 (HUD `ThreatMarks` only; no ground effect because `AIService` cues omit `kind`).
- **Move data:** Fires on every mob `Heavy` (`lead >= 0.25 s`), `WeaponArt` (`lead >= 0.45 s` if Perilous, `>= 0.25 s` if Heavy), and mob `Shockwave` (`0.85 to 1.10 s`).
- **Reference beat:** `ref08` 0.1 s (crisp double-lined floor seal) + `ref03` 0.7 s (corridor `cone_telegraph` for linear thrusts). Replaces HUD-only guessing with ground geometry readable in greyscale and bright daylight (rule 9).
- **Warning:** Shape matches the move: `seal_decal_inked` circle for 360 swings/shockwaves, clipped fan for frontal heavies, `cone_telegraph` for thrusts, with an inner ring or fill closing cleanly to `impact`.
- **Layer table:**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -lead to 0.00 | `Kit.BrushTelegraph` | `seal_decal_inked` (circle/fan) or `cone_telegraph` (thrust) | `#252B30` ink, `#877151` (Heavy) or `#FF3B4E` (Perilous) | exact move `radius` / `width` | `impact - now` |
| -0.15 to 0.00 | `Kit.Flare` (weapon glint) | `flare4` | `#FFFBEA` (Heavy) or `#FFE3E6` (Perilous) | 2.0 on weapon tip | 0.15 |

- **Screen and camera:** None.
- **Sound beats:** Brief crisp metallic glint tick (`Heavy`) or low bronze warning chime (`Perilous`) at telegraph start (`SfxCues.luau` threat-mark gap).
- **Server cue:** Planned `AIService` fields (`kind, radius, x, z, impact`) unlock ground seals for all mob heavies, arts, and shockwaves. **Missing fields for directional mob attacks:** `yaw` (or `fx, fz`), `arc`, and `width` (needed for frontal fans and `TollThrust`), plus `target` or lock update for `ThrownSalt` and `TollThrust` tracking before `THROW_LOCK` (`-0.35 s`).

#### 8.5.2 Death Burn-Away (All Mobs)

- **Code location:** `EnemyDissolve.luau:15-112`. **Current quality:** Q3 (fold forward `0.85 s`, ash fade `1.30 s`, gold Essence wisp).
- **Reference beat:** `ref01` 3.1 s (crisp cel ink puffs) + `ref04` 13.8 to 14.4 s (lingering 4-point gold sparkles as smoke clears). Upgrades the default Roblox smoke/ball wisp to `VfxKit` toon ash and crisp gold star motes while preserving the exact `0.85 s` collapse and `1.30 s` burn timeline.
- **Warning:** None.
- **Layer table (times relative to `AsuraDissolve` attribute set `t = 0.00`):**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 (non-authored fall) | `Kit.ToonSmoke` | `smoke_toon_4x4` | `#252B30`, `#9E4041` dim edge | 2.5 to 4.5 rising ash puffs | 0.90 |
| +0.85 (burn-away start) | `Kit.ToonSmoke` + `Kit.Sparks` | `smoke_toon_4x4`, `spark_streak` | `#252B30` ash, `#D18A56` cooling embers | 3.0 to 5.5 engulfing corpse | 1.30 |
| +0.85 (Essence reward) | `Kit.Orb` + `Kit.Flare` | `glow_disc`, `flare4`, `cross_star_inked` | `#FFFBEA` core, `#FFD27A` halo | 1.4 rising 5 studs + 6 gold sparkles | 1.10 |

- **Screen and camera:** None.
- **Sound beats:** `0.00 s` heavy body collapse thud; `+0.85 s` dry paper-ash crackle and gentle warm chime as the Essence wisp rises.
- **Server cue:** Triggered by `AsuraDissolve` model attribute (`EnemyDissolve.luau:87`). No server cue needed.

#### 8.5.3 Spawn, Aggro, and Alert (All Mobs)

- **Code location:** `AIService.luau:1285-1356` (`setMode` to `"Alert"` and `"Engage"`). **Current quality:** Q0. **No code hook for VFX exists today:** mode transitions stay internal to `AIService` (`agent.Mode`) and never replicate to clients.
- **Reference beat:** `ref04` 14.5 to 15.4 s (crisp pinpoint star glint) + `ref01` 1.7 s (minimal non-emissive dust cuff on stance brace). Kept very light so alert packs stay readable without clutter.
- **Warning:** None (world readability cue showing when an enemy spots the player or commits to engage).
- **Layer table (times relative to Alert or Engage transition `t = 0.00`):**

| Time from strike (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| Alert 0.00 | `Kit.Flare` (head/eye glint) | `cross_star_inked` | `#FFFBEA`, `#877151` | 1.6 brief ping above head | 0.28 |
| Engage 0.00 | `Kit.Flare` + `Kit.ShockRing` | `flare4`, `wind_arcs` | `#FFE3E6`, `#FF3B4E` (glint) + `#877151` foot dust | 2.4 glint + 3.0 foot plant puff | 0.30 |

- **Screen and camera:** None.
- **Sound beats:** Alert: short tense intake or weapon grip creak. Engage: crisp metallic draw or heel stomp.
- **Server cue:** **No hook today.** Needs either a replicated `AsuraAIMode` attribute set in `AIService.setMode` or a lightweight `MobAlert` cue `{ mode = "Alert" | "Engage" }` sent on transitions into `"Alert"` and `"Engage"`.

---

## 9. Summary of NEW Textures and Missing Server Cue Fields

### NEW textures proposed (now drawn)

The orchestrator drew all three on 8 Dec at 18:00, and they are in `VFX_STANDARD.md` section 4. `chain_link_strip` became `bead_chain`, prayer beads on a cord (our motif).

| Texture name | Description | Used by |
|---|---|---|
| `bead_chain` (was `chain_link_strip`) | Prayer beads on a cord, cel-lit, tiling along U, for `Beam`, 512 x 128 | Shen `CrimsonEmbrace`, Wu `BloodflameRitual` |
| `talisman_4x4` | 4x4 flipbook of a paper talisman turning end over end (our own abstract marks and seal), 1024 x 1024 | Wu `StarlessSingularity`, `Shadow-step`, `Phase change` |
| `salt_grit` | Faceted pale salt grains with fine dust, for `ParticleEmitter`, LightEmission 0, 256 x 256 | Grave-Robber Captain `ThrownSalt` |

### Server cue gaps found in code (for Combat Systems)

1. **`BossStrike` (`BossAttackService.strike`, `:340-363`):** Required for all perilous strike moves (Shen cuts/sweeps/grab, Baize claws/maw, Titan grab, Twins thrusts/charges). Add `pulse` (1-based hit index) to the planned `BossStrike` payload so multi-hit strings (`FlowingJian`, `WheelOfHeaven`, `RendingArc`, `LightningSpear`) flip crescent direction and trigger their final-hit accent.
2. **Repeat `Telegraph` cues (`BossAttackService.luau:386-391`):** Non-Twins multi-pulse moves (`FlowingJian`, `WheelOfHeaven`, `RendingArc`) omit `radius, ox, oz, x, y, z, element` on follow-up pulses. Send those fields for every boss, not only Twins.
3. **`Ritual` telegraph center (`BossAttackService.luau:185-186` vs `:398-402`):** `Telegraph` sends player `aim` in `x, z`, while `BossHazard` centers `MagmaWake` and `BloodflameRitual` on `boss.Arena.Center`. Send `arena.Center` on `Telegraph` for `Kind == "Ritual"`.
4. **Wyrm `Orbit` start and `WingSweep` gust (`BossAttackService.luau:80,123-125`):** Send an `"orbit"` stage cue when `Orbit` launches its aerial lap, and include `gust = a.Gust` on `wyrmCue`.
5. **Wu `BossTeleport` departure (`BossTactics.luau:88`):** Add `ox, oy, oz` (pre-teleport root position) so the departure slit cannot race with `Characters.Teleport` on line 89.
6. **`Pursuit` gap closer (`BossAttackService.luau:185`):** Add `motion = attack.Motion` to `Telegraph` so `Pursuit` selects Lunge, Pillar, Aerial, or Teleport VFX cleanly.
7. **Phase-break deathblows (`AIService.luau:1880-1888`):** `BossFinish` only fires on final KO; add a cue or `phaseBreak = true` flag if non-final boss phase-break deathblows should trigger the full 2-frame ink impact frame.
8. **`AIService` telegraphs (`AIService.luau:489,737,1020-1032`):** Beyond planned `(kind, radius, x, z, impact)`, add `yaw` (or `fx, fz`), `arc`, and `width` for directional mob heavies, arts, and `TollThrust`, plus `target` (or a lock update at `-0.35 s`) for `ThrownSalt` and `TollThrust` tracking before `THROW_LOCK`, and pass `fx, fz` on the `Shockwave` cue (`:752`) for `TollThrust`.
9. **Mob Alert / Engage (`AIService.luau:1285-1356`):** No VFX hook exists today. Expose `AsuraAIMode` attribute or a `MobAlert` cue on transitions into `"Alert"` and `"Engage"`.
10. **Client palette / catalog small fixes:** Add `Earth` and `Magma` colour entries in `BossEffects.luau:23` (Titan currently falls back to red), set `Element = "Lightning"` on `ThunderQuickstep` in `BossAttackCatalog.luau:52` (or keep client lookup), and add `LOOKS` entries for Shen, Zhao, Bull, and Wu in `SkinWeaponFx.luau:15-21`.

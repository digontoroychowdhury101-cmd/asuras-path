# Player Combat, Ability, Movement, and World VFX Specs

Draft VFX specs for every player move, ability, movement state, and feedback beat in Asura's Path, for the player-facing sessions to adopt after the creator approves the ColossalHammer slam proof.
Date: 8 Dec 2026.
Refs available: `ref01.md` to `ref09.md` (all nine clips studied and measured at 10 fps).

## Conventions

- All timings are in seconds relative to contact or release (`t = 0.00`). Negative times run during windup; positive times run after contact. Weapon and spell timings come from `WeaponSchema.luau`, `WeaponExpansion.luau`, and `SpellSchema.luau` resolved through `Tempo.luau` (1.4x scalar, 60 Hz tick, 0.083 s light floor, 0.217 s heavy/art floor). Where a reference clip runs longer than the code, the spec follows the code and notes the difference.
- All sizes are in studs at player scale (player rig is 5 studs tall). Player effects stay smaller, shorter, and lower particle count than boss effects in `BOSSES.md`.
- Every primitive uses `VfxKit` names from `VFX_KIT_PLAN.md` (`Kit.Flash`, `Kit.Flare`, `Kit.Shards`, `Kit.Crescent`, `Kit.ShockRing`, `Kit.ToonSmoke`, `Kit.Sparks`, `Kit.Debris`, `Kit.GroundPlate`, `Kit.BrushTelegraph`, `Kit.Pillar`, `Kit.Lightning`, `Kit.Gather`, `Kit.Shake`, `Kit.SpeedLines`) plus the five section 4 kit helpers (`Kit.CrossFlash`, `Kit.Orb`, `Kit.Vortex`, `Kit.Dash`, `Kit.Drift`).
- Every texture comes from `VFX_STANDARD.md` section 4 (80 textures since 18:21, when the orchestrator drew the two this file proposed: `iron_chain_strip` and `blood_drop`). Daylight outdoor readability uses `*_inked` variants (`LightEmission = 0`, `Brightness > 1`) per rule 9.
- Frequent moves (light attacks, footsteps, dodges, hit sparks) state explicit particle counts and stay short and cheap.
- Rule 12 applies strictly: light attacks, dodges, and everyday abilities use world flashes only and shake under 0.4 studs decaying in under 0.2 s. Impact frames, screen washes, and FOV punches are reserved for ultimates, deathblows, and signature finishers.
- Every effect routes flashes, washes, and particle budgets through `EffectsPreference.luau`.

---

## 3. Player Combat (50 inventory rows)

Shared baseline replaced by these specs: today every swing runs `WeaponTrails.luau:105` (0.15 s gold ribbon, with mismatched colour keys `TwinShadowSai` and `JadeCatalyst` at `:20`) plus `SanguineCombat.luau:7` (red/blue/gold crescent clamped to 160 deg at `:12`). Under `VfxKit`, each weapon family keeps one hue identity, obeys real `Reach` and `Arc` (removing the 160 deg clamp), and scales particle counts down for light strings.

### 3.1 Unarmed (Iron Fist Discipline)

Scale: 5-stud player, fist grip, base reach 4.5 studs. Palette: Jade Qi (`#252B30` ink, `#668B7F` jade, `#5FE0B9` glow, `#EFFFF8` core) with aged-bronze dust (`#877151`).

#### 3.1.1 Unarmed Lights L1 to L4 (Flicker Jab, Snapping Cross, Temple Hook, Collapsing Palm)

- **Code location:** `WeaponSchema.luau:313-337`; VFX fires in `WeaponTrails.luau:151` and `SanguineCombat.luau:7`. **Current quality:** Q2.
- **Move data:** L1 startup `0.083 s`, active `0.033 s`, recovery `0.117 s`, reach `4.0`, arc `20 deg`; L2 startup `0.083 s`, active `0.033 s`, recovery `0.133 s`, reach `4.2`, arc `20 deg`; L3 startup `0.100 s`, active `0.033 s`, recovery `0.150 s`, reach `4.0`, arc `60 deg`; L4 startup `0.100 s`, active `0.050 s`, recovery `0.183 s`, reach `4.5`, arc `25 deg`.
- **Per-hit differences:** L1 fires a straight left jab air needle; L2 flips to right straight with a faint jade knuckle mote; L3 curves left-to-right across 60 deg; L4 snaps a forward open-palm shock ring (3.5 studs) with 6 jade sparks as the string closer.
- **Reference beat:** `ref01` 3.5 to 4.5 s (compact rapid flurry strike bursts and neutral wind rings). Fits short fist hits that fire several times a second without filling the screen.
- **Readability:** No ground telegraph (light string, `0.083 to 0.100 s` windup). Another player reads the shoulder turn and a brief neutral air streak at active onset.
- **Layer table (per hit; particle cap: 4 on L1 to L3, 8 on L4):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Crescent` (L3) or `Kit.Dash` (L1, L2, L4) | `slash_crescent_inked` (L3), `wind_ring` (L1, L2, L4) | `#252B30`, `#B7C6CA`, `#5FE0B9` (L4 edge) | 4.0 to 4.5 reach, 1.4 ring | 0.10 |
| 0.00 (L4 only) | `Kit.ShockRing` | `shock_ring_broken` | `#EFFFF8`, `#5FE0B9`, `#252B30` | 1.2 to 3.5 | 0.14 |
| +0.01 | `Kit.Sparks` | `spark_streak` | `#EFFFF8`, `#668B7F` | 0.4 to 0.9 (4 on L1 to L3; 6 on L4) | 0.14 |
| +0.02 (L4 only) | `Kit.ToonSmoke` | `smoke_toon_4x4` | `#877151`, `#252B30` | 1.4 puff (2 particles) | 0.22 |

- **Screen and camera:** Clean screen (rule 12). No shake on swing; on hit, `CombatFeedback.luau:10,20` keeps light hitstop (`0.04 s`) and micro-impulse (`0.18` weight, under `0.2 studs`, decay `0.10 s`).
- **Sound beats:** `0.00 s` dry cloth snap and short fist whoosh; L4 adds a hollow open-palm air thump.
- **Client hook:** `SanguineController.luau:48-54` (snapshot `State == "Active"` + `Move`) and `WeaponTrails.luau:235` (`AsuraStrike` attribute). No hand attachment is baked for unarmed trails; add `LeftHand`/`RightHand` anchor lookup on the client rig.

#### 3.1.2 Unarmed Heavy: Iron Mountain Elbow

- **Code location:** `WeaponSchema.luau:346`; VFX fires in `WeaponTrails.luau:151` and `SanguineCombat.luau:7`. **Current quality:** Q2.
- **Move data:** Startup `0.283 s`, active `0.050 s`, recovery `0.283 s`, reach `4.2`, arc `30 deg`, lunge `3.0`, deflectable.
- **Reference beat:** `ref01` 0.7 to 0.9 s (compact compression burst with warm ground friction spark). Code startup (`0.283 s`) is faster than `ref01` buildup, so the gather holds for only `0.22 s`.
- **Readability:** During the `0.283 s` windup, the fighter tucks the elbow and draws a tight `2.2 stud` wind ring inward (`-0.22 s`) with a single glint (`-0.08 s`) before lunging `3.0 studs`.
- **Layer table (particle cap: 14):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.22 | `Kit.Gather` | `wind_arcs`, `spark_streak` | `#668B7F`, `#252B30` | 2.6 to 0.8 into elbow (4 particles) | 0.20 |
| -0.08 | `Kit.Flare` | `flare4` | `#EFFFF8`, `#5FE0B9` | 1.4 glint on elbow | 0.08 |
| 0.00 | `Kit.ShockRing` | `shock_ring_inked` | `#252B30`, `#5FE0B9`, `#EFFFF8` | 1.5 to 4.5 forward cone ring | 0.16 |
| 0.00 | `Kit.Flare` | `impact_star_inked` | `#EFFFF8`, `#5FE0B9`, `#252B30` | 3.6 burst at elbow strike | 0.10 |
| +0.02 | `Kit.Sparks` + `Kit.ToonSmoke` | `spark_streak`, `smoke_toon_4x4` | `#FFB066`, `#877151`, `#252B30` | 6 sparks + 4 floor skid dust (1.8) | 0.28 |

- **Screen and camera:** World flash only. On hit: shake `0.28 studs` decaying over `0.14 s`, no screen wash, no FOV punch.
- **Sound beats:** `-0.22 s` sharp exhaled breath and foot plant; `0.00 s` heavy blunt bone-and-stone thud.
- **Client hook:** `AsuraStrike` attribute (`CharacterService.luau:1262`) only publishes on the first active frame (`t = 0.00`), so windup tells (`-0.22 s`) must hook `Snapshot.State == "Startup"` with `Snapshot.Move == "Unarmed_Heavy"`. No missing fields.

#### 3.1.3 Unarmed Heavy Alt: Hanging Palm

- **Code location:** `WeaponSchema.luau:374`; VFX fires in `WeaponTrails.luau:151` and `SanguineCombat.luau:7`. **Current quality:** Q2.
- **Move data:** Startup `1.100 s` (66-tick hang), active `0.050 s`, recovery `0.400 s`, reach `4.2`, arc `30 deg`, lunge `3.0`, deflectable. Used by the Oath-Bound Monk (`Alternates`), also available through `Stats.HeavyMove`.
- **Reference beat:** `ref04` 14.5 to 15.8 s (long quiet pinpoint glint into crisp burst) + `ref01` 2.6 to 2.7 s (pose freeze into 1-frame ink strike). Fits the deliberate `1.100 s` delayed-parry hang.
- **Readability:** From `-1.10 s` to `-0.18 s`, slow inward jade motes circle the raised palm; at `-0.18 s`, brightness dips and a quiet 4-point glint snaps on the palm to mark the imminent drop at `0.00 s`.
- **Layer table (particle cap: 16):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -1.05 | `Kit.Gather` | `spiral`, `spark_streak` | `#668B7F`, `#252B30` | 3.2 inward to palm (6 motes) | 0.88 |
| -0.18 | `Kit.Flare` | `flare4` | `#EFFFF8`, `#FFD27A` | 1.8 crisp palm glint | 0.16 |
| 0.00 | `Kit.Flare` + `Kit.ShockRing` | `diamond_burst_inked`, `shock_ring_inked` | `#252B30`, `#5FE0B9`, `#EFFFF8` | 4.8 palm blast + 5.0 ring | 0.16 |
| +0.02 | `Kit.Sparks` + `Kit.ToonSmoke` | `spark_streak`, `smoke_toon_4x4` | `#EFFFF8`, `#877151`, `#252B30` | 6 sparks + 4 ground dust | 0.30 |

- **Screen and camera:** World flash only. On hit: shake `0.32 studs` decaying over `0.15 s`.
- **Sound beats:** `-0.90 s` slow rising breath hum; `-0.18 s` quiet bronze chime glint; `-0.04 s` silence beat; `0.00 s` sharp palm thunderclap.
- **Client hook:** `Snapshot.State == "Startup"` (`Move == "Unarmed_HangingPalm"`) for the hang gather, `AsuraStrike` for release. No missing fields.

#### 3.1.4 Unarmed Running: Flying Knee

- **Code location:** `WeaponSchema.luau:354`; VFX fires in `WeaponTrails.luau:151` and `SanguineCombat.luau:7`. **Current quality:** Q2.
- **Move data:** Startup `0.167 s`, active `0.067 s`, recovery `0.233 s`, reach `4.8`, arc `30 deg`, lunge `6.0`.
- **Reference beat:** `ref01` 4.9 to 5.2 s (compact forward speed cone and two nested wind rings) scaled down to a 5-stud player lunge.
- **Readability:** Fighter leaves the ground at `-0.17 s` with a single rear dust puff and a tight forward wind cone pointing along the 6-stud lunge vector.
- **Layer table (particle cap: 12):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.16 | `Kit.ToonSmoke` | `smoke_toon_4x4` | `#877151`, `#252B30` | 2.0 takeoff puff (4 particles) | 0.24 |
| -0.04 | `Kit.Dash` | `dash_cone`, `wind_ring` | `#EFFFF8`, `#B7C6CA`, `#252B30` | 5.0 long cone + 2 rings (3.2) | 0.18 |
| 0.00 | `Kit.Sparks` | `spark_streak` | `#EFFFF8`, `#5FE0B9` | 0.5 to 1.2 (8 streaks) | 0.18 |

- **Screen and camera:** Clean screen. On hit: shake `0.25 studs` over `0.12 s`.
- **Sound beats:** `-0.16 s` hard foot launch scrape; `0.00 s` sharp rushing wind snap and solid knee impact.
- **Client hook:** `Snapshot.State == "Startup"` / `"Active"` (`Move == "Unarmed_Running"`), `AsuraStrike`. No missing fields.

#### 3.1.5 Unarmed Art: Sundering Qi Palm

- **Code location:** `WeaponSchema.luau:362`; VFX fires only via shared trail/crescent (`WeaponTrails.luau:151`, `SanguineCombat.luau:7`). **Current quality:** Q1.
- **Move data:** Startup `0.233 s`, active `0.050 s`, recovery `0.317 s`, reach `5.0`, arc `25 deg`, lunge `2.5`, `QiCost = 35`, `Unblockable = true`, `HyperArmor = true`, deflectable.
- **Reference beat:** `ref03` 2.5 to 2.9 s (1-frame hollow diamond shock core and upright sonic rings, scaled to a 5-stud close palm) + `ref06` 0.5 s (jade-and-ink dry-brush palm contrast). Code startup (`0.233 s`) is much shorter than `ref03` (`1.6 s`), so the charge is a tight 0.23 s fist draw with no long vortex.
- **Readability:** Unblockable Qi art (`0.233 s` startup): a crisp jade-ink ring (`seal_decal_inked`, `2.5 studs`) snaps around the palm at `-0.23 s` with a subtle bronze-gold hyper-armour rim on the forearms so another player knows to deflect or evade rather than block.
- **Layer table (particle cap: 24):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.23 | `Kit.Gather` | `seal_decal_inked`, `spark_streak` | `#252B30`, `#5FE0B9`, `#FFD27A` | 2.8 palm seal + 6 inward motes | 0.23 |
| 0.00 | `Kit.Flare` (1-frame core) | `diamond_burst_inked`, `impact_star_inked` | `#EFFFF8`, `#5FE0B9`, `#252B30` | 6.0 hollow diamond ahead of palm | 0.08 |
| 0.00 | `Kit.ShockRing` (2 upright rings) | `shock_ring_inked`, `wind_ring` | `#EFFFF8`, `#5FE0B9`, `#252B30` | 2.0 to 6.5 along strike axis | 0.22 |
| +0.02 | `Kit.GroundPlate` | `crack_decal`, `crack_decal_glow` | `#252B30`, `#5FE0B9` | 5.0 small ground crack under strike | 0.90 |
| +0.03 | `Kit.Sparks` + `Kit.ToonSmoke` | `spark_streak`, `smoke_toon_4x4`, `ink_wisp` | `#5FE0B9`, `#252B30`, `#877151` | 10 sparks + 6 dust + 2 ink wisps | 0.38 |

- **Screen and camera:** Everyday Qi weapon art (rule 12). World flash only (`PointLight` peak `0.08 s`). On hit: shake `0.36 studs` over `0.16 s`, no screen wash.
- **Sound beats:** `-0.23 s` tight jade chime inhale; `0.00 s` deep open-palm air cannon boom and crisp cracking stone undertone.
- **Client hook:** `Snapshot.State == "Startup"` / `"Active"` (`Move == "Unarmed_Art"`). Unarmed Art has no `Effect` field, so it never fires `SpellStartup`; hook `Snapshot.Move` directly in the new player combat VFX controller.

---

### 3.2 Jian (Jian Sword)

Scale: 5-stud player, one-handed straight sword, base reach 7.5 studs. Palette: Jade Qi and cold steel (`#252B30` ink, `#B7C6CA` cold steel, `#5FE0B9` jade Qi on heavy/art, `#FFFFFF` / `#EFFFF8` core).

#### 3.2.1 Jian Lights L1 to L4 (Darting Thrust, Rising Willow Cut, Horizon Sweep, Piercing Heron Lunge)

- **Code location:** `WeaponSchema.luau:399-423`; VFX fires in `WeaponTrails.luau:151` and `SanguineCombat.luau:7`. **Current quality:** Q2.
- **Move data:** L1 startup `0.100 s`, active `0.033 s`, recovery `0.150 s`, reach `7.5`, arc `10 deg` (Pierce); L2 startup `0.100 s`, active `0.050 s`, recovery `0.150 s`, reach `7.0`, arc `70 deg` (Slash); L3 startup `0.100 s`, active `0.050 s`, recovery `0.167 s`, reach `7.2`, arc `120 deg` (Slash); L4 startup `0.133 s`, active `0.050 s`, recovery `0.217 s`, reach `8.5`, arc `10 deg`, lunge `4.0` (Pierce).
- **Per-hit differences:** L1 draws a thin ink-core needle thrust (`7.5 studs`); L2 draws an upward right-to-left crescent (`70 deg`); L3 draws a level left-to-right crescent (`120 deg`); L4 fires an `8.5 stud` needle lunge with one `2.4 stud` wind ring and 6 pale-jade tip sparks.
- **Reference beat:** `ref01` 2.7 s and 3.5 to 4.5 s (razor-thin ink-cored lines and quick compact arcs). Fits precise straight-sword fencing.
- **Readability:** No ground warning (`0.100 to 0.133 s` startup). Blade tip shows a subtle cold-steel line on thrusts so opponents see the `7.5 to 8.5 stud` reach honestly.
- **Layer table (per hit; particle cap: 5 on L1 to L3, 8 on L4):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 (L1, L4 thrusts) | `Kit.CrossFlash` (single needle) | `slash_line_core`, `slash_line_glow` | `#252B30` core, `#FFFFFF` edge, `#5FE0B9` (L4 rim) | 7.5 (L1) or 8.5 (L4) x 0.45 | 0.10 |
| 0.00 (L2, L3 cuts) | `Kit.Crescent` | `slash_crescent_core`, `slash_crescent_inked` | `#252B30` core, `#B7C6CA` body, `#FFFFFF` edge | 7.0 (70 deg) or 7.2 (120 deg) | 0.12 |
| 0.00 (L4 only) | `Kit.Dash` | `wind_ring` | `#B7C6CA`, `#EFFFF8` | 2.4 ring on lunge | 0.14 |
| +0.01 | `Kit.Sparks` | `spark_streak` | `#FFFFFF`, `#5FE0B9` | 0.4 to 1.0 (5 on L1 to L3; 8 on L4) | 0.14 |

- **Screen and camera:** Clean screen (rule 12).
- **Sound beats:** Crisp steel zip on L1, whistling upward cut on L2, clean horizontal shear on L3, sharp piercing whistle on L4.
- **Client hook:** `WeaponTrails.luau:151` (`Baked` trajectories) and `SanguineController.luau:48`. No missing fields.

#### 3.2.2 Jian Heavy: Falling Star Thrust

- **Code location:** `WeaponSchema.luau:432`; authored cue in `WeaponTrails.luau:30`, `CombatVfx.luau:113`, `GameFeelController.luau:24,86-125`. **Current quality:** Q3 (model for authored moves).
- **Move data:** Startup `0.317 s`, active `0.050 s`, recovery `0.317 s`, reach `9.0`, arc `12 deg`, lunge `3.5`, deflectable.
- **Reference beat:** `ref01` 4.9 to 5.2 s (focused piercing needle with two tight shock rings) + `ref04` 14.5 to 15.0 s (clean point glint before release). Keeps the restrained, realistic feel already built in `GameFeelController.luau:86` while upgrading the trace and sparks to `VfxKit` ink-and-steel craft.
- **Readability:** At `-0.30 s`, the blade draws back to the hip with a `1.6 stud` pinpoint glint (`flare4`) at `-0.12 s` before the `9.0 stud` forward pierce.
- **Layer table (particle cap: 14):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.12 | `Kit.Flare` | `flare4` | `#EFFFF8`, `#FFD27A` | 1.6 blade-tip glint | 0.11 |
| 0.00 | `Kit.CrossFlash` (pierce lance) | `slash_line_core`, `needle_strip_inked` | `#252B30` core, `#877151` bronze trace, `#EFFFF8` tip | 9.0 length x 0.7 | 0.14 |
| 0.00 | `Kit.Dash` | `wind_ring` | `#B7C6CA`, `#252B30` | 2.2 and 3.4 (2 small rings along lunge) | 0.18 |
| +0.01 (on contact) | `Kit.Sparks` | `spark_streak` | `#877151` (metal) or `#9E4041` (flesh), `#EFFFF8` | 0.5 to 1.4 (8 metal / 6 body unlit embers) | 0.16 |

- **Screen and camera:** Keeps existing `GameFeelController.luau:111-113`: `0.04 s` hitstop on attacker clip and `0.10` directional camera impulse (`< 0.2 studs`, decay `0.10 s`). No flash, no FOV punch.
- **Sound beats:** `-0.12 s` soft steel draw ring; `0.00 s` `GithubWhooshHeavy` release cut; on contact, crisp armour pierce or flesh thud.
- **Client hook:** Already authored via `GameFeelController.luau:24` (`AUTHORED.Jian_Heavy`), `WeaponTrails.luau:30`, and `FighterAnimations.OnRelease`. No missing fields.

#### 3.2.3 Jian Running: Swallow Skims Water

- **Code location:** `WeaponSchema.luau:440`; VFX fires in `WeaponTrails.luau:151` and `SanguineCombat.luau:7`. **Current quality:** Q2.
- **Move data:** Startup `0.183 s`, active `0.067 s`, recovery `0.233 s`, reach `8.0`, arc `40 deg`, lunge `7.0` (Slash).
- **Reference beat:** `ref01` 4.9 to 5.1 s (low horizontal dash streak and light skid dust). Fits a low, fast `7.0 stud` lunging skim cut.
- **Readability:** Low crouched sword draw at `-0.18 s` with heel dust, followed by a low grazing `8.0 stud` arc at knee height.
- **Layer table (particle cap: 12):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.08 | `Kit.Dash` | `dash_cone`, `wind_ring` | `#B7C6CA`, `#5FE0B9` | 6.5 low ribbon + 2.4 ring | 0.18 |
| 0.00 | `Kit.Crescent` | `slash_crescent_core`, `slash_crescent_inked` | `#252B30`, `#B7C6CA`, `#EFFFF8` | 8.0 radius, 40 deg, y = 1.4 | 0.14 |
| +0.02 | `Kit.ToonSmoke` + `Kit.Sparks` | `smoke_toon_4x4`, `spark_streak` | `#877151`, `#EFFFF8` | 4 skid dust + 6 sparks | 0.24 |

- **Screen and camera:** Clean screen. On hit: shake `0.22 studs` over `0.10 s`.
- **Sound beats:** `-0.10 s` gravel foot slide; `0.00 s` thin low blade skim whistle.
- **Client hook:** `AsuraStrike` and `Snapshot.Move == "Jian_Running"`. No missing fields.

#### 3.2.4 Jian Art: Seven Star Flurry

- **Code location:** `WeaponSchema.luau:448`; VFX fires only via shared trail/crescent. **Current quality:** Q1.
- **Move data:** Startup `0.233 s`, active `0.150 s`, recovery `0.333 s`, reach `8.0`, arc `30 deg`, lunge `3.0`, `QiCost = 40`, deflectable.
- **Reference beat:** `ref09` 7.8 to 8.4 s (rapid multi-needle fan barrage with drifting petals) compressed into `0.150 s`, paired with `ref01` 2.7 s (one closing X-cut). Code active window is `0.150 s` (vs `1.7 s` in `ref09`), so seven rapid thrusts stagger every `0.022 s`.
- **Readability:** At `-0.23 s`, a `2.4 stud` jade seal sparks at the hilt and seven tiny star points (`cross_star_inked`) blink along the blade angle before the forward `8.0 stud` needle cone erupts.
- **Layer table (particle cap: 28):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.23 | `Kit.Gather` | `cross_star_inked`, `spark_streak` | `#5FE0B9`, `#EFFFF8`, `#252B30` | 2.6 around blade (7 star motes) | 0.22 |
| 0.00 to +0.13 | `Kit.CrossFlash` (7 staggered needles) | `slash_line_core`, `needle_strip_inked` | `#252B30` core, `#5FE0B9` rim, `#EFFFF8` tip | 8.0 x 0.45 within 30 deg cone | 0.07 each |
| +0.14 | `Kit.CrossFlash` (finisher X) | `slash_line_core`, `slash_line_glow` | `#252B30`, `#5FE0B9`, `#EFFFF8` | 7.5 X-cut at tip | 0.08 |
| +0.04 to +0.18 | `Kit.Sparks` + `Kit.Drift` | `spark_streak`, `lotus_petal_4x4` | `#EFFFF8`, `#5FE0B9`, `#668B7F` | 12 sparks + 6 jade lotus petals | 0.45 |

- **Screen and camera:** Everyday weapon art (rule 12). World flash only. On hit: light rapid micro-shake `0.24 studs` over `0.16 s`.
- **Sound beats:** `-0.20 s` ringing sword vibration; `0.00 to +0.14 s` seven rapid metallic needle zips ending on one crisp resonant steel chime.
- **Client hook:** `Snapshot.State == "Startup"` / `"Active"` (`Move == "Jian_Art"`). No missing fields.

---

### 3.3 Dao (Dao Sabre)

Scale: 5-stud player, one-handed heavy curved sabre, base reach 7.0 studs, high bleed (`BleedMultiplier = 1.35`). Palette: Ink and Asura Crimson accent (`#252B30` ink, `#9E4041` crimson edge, `#FF3B4E` glow on heavy/art, `#FFE3E6` core).

#### 3.3.1 Dao Lights L1 to L4 (Rising Crescent, Descending Crescent, Whirling Butcher Cut, Tiger Tail Cleave)

- **Code location:** `WeaponSchema.luau:472-496`; VFX fires in `WeaponTrails.luau:151` and `SanguineCombat.luau:7`. **Current quality:** Q2.
- **Move data:** L1 startup `0.100 s`, active `0.050 s`, recovery `0.150 s`, reach `6.8`, arc `90 deg`; L2 startup `0.100 s`, active `0.050 s`, recovery `0.150 s`, reach `6.8`, arc `90 deg`; L3 startup `0.117 s`, active `0.067 s`, recovery `0.183 s`, reach `7.0`, arc `150 deg`; L4 startup `0.150 s`, active `0.067 s`, recovery `0.233 s`, reach `7.2`, arc `60 deg`, lunge `2.5`.
- **Per-hit differences:** L1 sweeps upward right-to-left (`90 deg`); L2 cuts downward left-to-right (`90 deg`); L3 spins through a wide `150 deg` ink-crimson swath; L4 chops down-diagonal (`60 deg`) with an ink splash tail and 8 crimson sparks.
- **Reference beat:** `ref01` 3.0 to 3.2 s (wide dark-cored horizontal slash wave shedding opaque ink droplets). Fits the heavier curved sabre bleed identity.
- **Readability:** No floor mark (`0.100 to 0.150 s` startup). Wide dry-brush ink crescents track the exact `6.8 to 7.2 stud` reach.
- **Layer table (per hit; particle cap: 6 on L1 to L3, 10 on L4):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Crescent` | `slash_crescent_core`, `slash_crescent_inked`, `brush_stroke` | `#252B30` core, `#9E4041` mid, `#FF3B4E` edge (L4 `#FFE3E6` tip) | 6.8 to 7.2 radius, move `Arc` | 0.14 |
| +0.02 | `Kit.Sparks` | `spark_streak`, `ink_wisp` | `#9E4041`, `#252B30`, `#FFE3E6` | 0.5 to 1.2 (6 on L1 to L3; 8 + 2 ink wisps on L4) | 0.18 |

- **Screen and camera:** Clean screen (rule 12).
- **Sound beats:** Broad curved sabre air rips pitching deeper on L3 and L4; L4 adds a sharp downward chop snap.
- **Client hook:** `WeaponTrails.luau:151` and `SanguineController.luau:48`. No missing fields.

#### 3.3.2 Dao Heavy: Butcher's Moon Arc

- **Code location:** `WeaponSchema.luau:505`; VFX fires in `WeaponTrails.luau:151` and `SanguineCombat.luau:7`. **Current quality:** Q2.
- **Move data:** Startup `0.317 s`, active `0.067 s`, recovery `0.317 s`, reach `7.5`, arc `110 deg`, lunge `2.5`, `HyperArmor = true`.
- **Reference beat:** `ref01` 2.7 to 3.2 s (heavy ink-core moon sweep shedding dark droplets). Fits a hyper-armour cleaving sabre arc.
- **Readability:** At `-0.31 s`, a brief bronze-iron poise gleam outlines the shoulders (`HyperArmor`) while the sabre draws back with a crimson-ink edge flare at `-0.10 s`.
- **Layer table (particle cap: 16):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.28 | `Kit.Gather` | `brush_stroke`, `spark_streak` | `#9E4041`, `#877151`, `#252B30` | 3.0 blade draw (4 sparks) | 0.26 |
| -0.10 | `Kit.Flare` | `flare4` | `#FFE3E6`, `#FF3B4E` | 1.8 blade glint | 0.09 |
| 0.00 | `Kit.Crescent` | `slash_crescent_core`, `slash_crescent_inked` | `#1A0B0E` core, `#FF3B4E` rim, `#FFE3E6` tip | 7.5 radius, 110 deg | 0.18 |
| +0.02 | `Kit.Sparks` + `Kit.ToonSmoke` | `spark_streak`, `ink_wisp`, `smoke_toon_4x4` | `#FF3B4E`, `#252B30`, `#877151` | 8 sparks + 4 ink wisps + 2 dust | 0.30 |

- **Screen and camera:** World flash only. On hit: shake `0.32 studs` over `0.15 s`.
- **Sound beats:** `-0.24 s` heavy iron draw scrape; `0.00 s` deep wet curved blade cleave.
- **Client hook:** `Snapshot.State == "Startup"` (`Move == "Dao_Heavy"`) + `AsuraStrike`. No missing fields.

#### 3.3.3 Dao Running: Charging Tiger

- **Code location:** `WeaponSchema.luau:513`; VFX fires in `WeaponTrails.luau:151` and `SanguineCombat.luau:7`. **Current quality:** Q2.
- **Move data:** Startup `0.183 s`, active `0.067 s`, recovery `0.267 s`, reach `7.5`, arc `80 deg`, lunge `7.5`.
- **Reference beat:** `ref07` 1.1 to 1.3 s (horizontal feathered dash cone and rear skid dust, trimmed to `0.20 s` for a fast running slash).
- **Readability:** Forward lunge posture with trailing gravel dust and a crimson-tinted horizontal dash ribbon across `7.5 studs`.
- **Layer table (particle cap: 14):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.10 | `Kit.Dash` | `dash_cone`, `wind_ring` | `#252B30`, `#9E4041`, `#FFE3E6` | 6.5 cone + 2.8 ring | 0.18 |
| 0.00 | `Kit.Crescent` | `slash_crescent_core`, `slash_crescent_inked` | `#1A0B0E`, `#FF3B4E`, `#FFE3E6` | 7.5 radius, 80 deg | 0.16 |
| +0.02 | `Kit.ToonSmoke` + `Kit.Sparks` | `smoke_toon_4x4`, `spark_streak` | `#877151`, `#FF3B4E` | 6 skid dust + 6 sparks | 0.28 |

- **Screen and camera:** Clean screen. On hit: shake `0.26 studs` over `0.12 s`.
- **Sound beats:** `-0.12 s` heavy sprint step skid; `0.00 s` wide snapping blade lunge.
- **Client hook:** `AsuraStrike` and `Snapshot.Move == "Dao_Running"`. No missing fields.

#### 3.3.4 Dao Art: Crimson Gale Massacre

- **Code location:** `WeaponSchema.luau:521`; VFX fires only via shared trail/crescent. **Current quality:** Q1.
- **Move data:** Startup `0.267 s`, active `0.167 s`, recovery `0.350 s`, reach `7.5`, arc `180 deg`, lunge `4.0`, `QiCost = 40`, `Bleed = 0.8`, `HyperArmor = true`.
- **Reference beat:** `ref01` 0.2 to 0.5 s (crimson spinning ribbon vortex and sparks) + `ref01` 2.7 s (X-cut closer). Fits a high-bleed `180 deg` whirling crimson art.
- **Readability:** At `-0.27 s`, a crimson-ink wind swirl coils around the sabre hand with bronze poise edge (`HyperArmor`), telegraphing the wide `180 deg` sweep.
- **Layer table (particle cap: 26):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.26 | `Kit.Gather` | `ribbon_band`, `spark_streak` | `#1A0B0E`, `#9E4041`, `#FF3B4E` | 4.5 swirl into blade (6 sparks) | 0.25 |
| 0.00 | `Kit.Crescent` (double arc) | `slash_crescent_core`, `slash_crescent_inked`, `brush_stroke_glow` | `#1A0B0E` core, `#FF3B4E` rim, `#FFE3E6` tip | 7.5 radius, 180 deg | 0.20 |
| +0.09 | `Kit.CrossFlash` (backhand X) | `slash_line_core`, `slash_line_glow` | `#1A0B0E`, `#FF3B4E`, `#FFE3E6` | 8.5 X-cut | 0.08 |
| +0.04 | `Kit.Vortex` (low floor band) | `ribbon_band`, `wind_arcs` | `#9E4041`, `#1A0B0E` | 7.5 floor swirl | 0.28 |
| +0.05 | `Kit.Sparks` + `Kit.Drift` | `spark_streak`, `lotus_petal_4x4`, `ink_wisp` | `#FF3B4E`, `#1A0B0E`, `#9E4041` | 10 sparks + 6 crimson petals + 4 ink wisps | 0.48 |

- **Screen and camera:** Everyday weapon art (rule 12). World flash only. On hit: shake `0.36 studs` over `0.16 s`.
- **Sound beats:** `-0.24 s` guttural wind coil; `0.00 s` tearing double sabre gale; `+0.09 s` crisp steel cross-snap.
- **Client hook:** `Snapshot.State == "Startup"` / `"Active"` (`Move == "Dao_Art"`). No missing fields.

---

### 3.4 Guandao (Guandao Glaive)

Scale: 5-stud player, two-handed polearm, base reach 11.0 studs. Palette: Jade Qi and aged bronze (`#252B30` ink, `#668B7F` jade, `#5FE0B9` glow, `#877151` bronze shaft accents, `#EFFFF8` core).

#### 3.4.1 Guandao Lights L1 to L3 (Crescent Reap, Returning Tide, Heaven-Splitting Cleave)

- **Code location:** `WeaponSchema.luau:545-561`; VFX fires in `WeaponTrails.luau:151` and `SanguineCombat.luau:7`. **Current quality:** Q2.
- **Move data:** L1 startup `0.150 s`, active `0.067 s`, recovery `0.183 s`, reach `10.5`, arc `120 deg`; L2 startup `0.150 s`, active `0.067 s`, recovery `0.200 s`, reach `10.5`, arc `120 deg`; L3 startup `0.183 s`, active `0.067 s`, recovery `0.267 s`, reach `11.0`, arc `30 deg`, lunge `2.0`.
- **Per-hit differences:** L1 sweeps right-to-left (`120 deg`); L2 reverses left-to-right (`120 deg`); L3 cleaves straight overhead (`30 deg`) to the ground with a small `3.0 stud` dust pop and 8 sparks.
- **Reference beat:** `ref01` 3.0 to 3.2 s (wide ink-cored polearm crescent). Smaller and lighter than Shen's boss polearm arcs (`10.5` vs `18 studs`).
- **Readability:** Clean wide blade silhouette over `0.150 to 0.183 s` windup; crescent matches the true `10.5 to 11.0 stud` polearm reach.
- **Layer table (per hit; particle cap: 6 on L1 to L2, 10 on L3):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Crescent` | `slash_crescent_core`, `slash_crescent_inked` | `#252B30` core, `#668B7F` mid, `#5FE0B9` edge | 10.5 (120 deg) or 11.0 (30 deg vertical L3) | 0.16 |
| +0.02 | `Kit.Sparks` | `spark_streak` | `#EFFFF8`, `#877151` | 0.6 to 1.4 (6 on L1 to L2; 6 on L3) | 0.18 |
| +0.02 (L3 only) | `Kit.ToonSmoke` | `smoke_toon_4x4` | `#877151`, `#252B30` | 3.0 ground puff (4 particles) | 0.28 |

- **Screen and camera:** Clean screen (rule 12).
- **Sound beats:** Deep wooden-pole air sweep on L1 and L2; heavier vertical iron chop and stone tap on L3.
- **Client hook:** `WeaponTrails.luau:151` and `SanguineController.luau:48`. No missing fields.

#### 3.4.2 Guandao Heavy: Green Dragon Reaping

- **Code location:** `WeaponSchema.luau:570`; VFX fires in `WeaponTrails.luau:151` and `SanguineCombat.luau:7`. **Current quality:** Q2.
- **Move data:** Startup `0.383 s`, active `0.067 s`, recovery `0.383 s`, reach `12.0`, arc `160 deg`, lunge `2.0`, `HyperArmor = true`.
- **Reference beat:** `ref01` 3.0 to 3.2 s (sweeping dark-cored crescent) + `ref06` 0.6 s (jade wind ribbon swirl). Fits the broad `12.0 stud`, `160 deg` dragon sweep.
- **Readability:** During `0.383 s` windup, the polearm pulls behind the hip with a `3.5 stud` jade wind curl and a glint on the crescent blade at `-0.12 s`.
- **Layer table (particle cap: 18):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.34 | `Kit.Gather` | `wind_arcs`, `spark_streak` | `#668B7F`, `#252B30` | 3.5 curl around blade (6 motes) | 0.30 |
| -0.12 | `Kit.Flare` | `flare4` | `#EFFFF8`, `#5FE0B9` | 2.0 blade glint | 0.10 |
| 0.00 | `Kit.Crescent` | `slash_crescent_core`, `slash_crescent_inked`, `ribbon_band` | `#252B30` core, `#5FE0B9` rim, `#EFFFF8` tip | 12.0 radius, 160 deg | 0.22 |
| +0.02 | `Kit.Sparks` + `Kit.ToonSmoke` | `spark_streak`, `smoke_toon_4x4` | `#5FE0B9`, `#877151`, `#252B30` | 8 sparks + 4 low floor dust | 0.34 |

- **Screen and camera:** World flash only. On hit: shake `0.34 studs` over `0.16 s`.
- **Sound beats:** `-0.30 s` heavy pole wind-up groan; `0.00 s` deep resonant dragon-blade sweep.
- **Client hook:** `Snapshot.State == "Startup"` (`Move == "Guandao_Heavy"`) + `AsuraStrike`. No missing fields.

#### 3.4.3 Guandao Running: Charging Dragon Thrust

- **Code location:** `WeaponSchema.luau:578`; VFX fires in `WeaponTrails.luau:151` and `SanguineCombat.luau:7`. **Current quality:** Q2.
- **Move data:** Startup `0.217 s`, active `0.067 s`, recovery `0.317 s`, reach `12.5`, arc `15 deg`, lunge `8.0` (Pierce).
- **Reference beat:** `ref01` 4.9 to 5.2 s (white-jade speed cone and three nested shock rings along the `8.0 stud` pole lunge).
- **Readability:** Couched polearm stance at `-0.22 s` with a narrow forward wind streak showing the `12.5 stud` reach.
- **Layer table (particle cap: 14):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.08 | `Kit.Dash` | `dash_cone`, `wind_ring` | `#EFFFF8`, `#5FE0B9`, `#252B30` | 10.0 cone + 3 rings (2.5 to 4.2) | 0.22 |
| 0.00 | `Kit.CrossFlash` | `slash_line_core`, `needle_strip_inked` | `#252B30`, `#5FE0B9`, `#EFFFF8` | 12.5 length x 0.8 | 0.14 |
| +0.02 | `Kit.Sparks` + `Kit.ToonSmoke` | `spark_streak`, `smoke_toon_4x4` | `#EFFFF8`, `#877151` | 8 sparks + 6 rear dust | 0.26 |

- **Screen and camera:** Clean screen. On hit: shake `0.28 studs` over `0.13 s`.
- **Sound beats:** `-0.14 s` sprint skid; `0.00 s` whistling polearm pierce and air-ring pop.
- **Client hook:** `AsuraStrike` and `Snapshot.Move == "Guandao_Running"`. No missing fields.

#### 3.4.4 Guandao Art: Crescent Moon Cyclone

- **Code location:** `WeaponSchema.luau:586`; VFX fires only via shared trail/crescent, which clamps 360 deg to 160 deg (`SanguineCombat.luau:12`). **Current quality:** Q1.
- **Move data:** Startup `0.317 s`, active `0.183 s`, recovery `0.400 s`, reach `11.5`, arc `360 deg`, lunge `1.5`, `QiCost = 50`, `Unblockable = true`, `HyperArmor = true`, deflectable.
- **Reference beat:** `ref08` 0.2 to 0.4 s (twin full-circle spinning crescents) + `ref01` 3.0 to 3.2 s (ink-core ring and dust). Fixes the 160 deg clamp so the player sees the true `360 deg`, `11.5 stud` threat ring.
- **Readability:** Unblockable 360 art (`0.317 s` startup): a crisp jade-bronze brush ring (`seal_decal_inked`, `11.5 studs`) sweeps around the player's feet over `0.32 s` while the blade spins up.
- **Layer table (particle cap: 26):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.32 | `Kit.BrushTelegraph` (light ring) | `seal_decal_inked`, `wind_arcs` | `#252B30`, `#668B7F`, `#FFD27A` | 11.5 radius faint ring | 0.32 |
| 0.00 | `Kit.Crescent` (true 360, 2 stacked rings) | `slash_crescent_core`, `slash_crescent_inked` | `#252B30` core, `#5FE0B9` rim, `#EFFFF8` leading tip | 11.5 radius, full 360 deg | 0.26 |
| +0.04 | `Kit.ShockRing` | `shock_ring_broken` | `#EFFFF8`, `#5FE0B9` | 5.0 to 12.0 floor graze | 0.24 |
| +0.05 | `Kit.ToonSmoke` + `Kit.Drift` | `smoke_toon_4x4`, `lotus_petal_4x4`, `spark_streak` | `#877151`, `#252B30`, `#5FE0B9` | 8 dust + 10 petals + 8 sparks | 0.48 |

- **Screen and camera:** Everyday Qi weapon art (rule 12). World flash only. On hit: shake `0.38 studs` over `0.18 s`.
- **Sound beats:** `-0.28 s` rising bronze bell hum and pole spin; `0.00 s` double-layered 360 gale cleave and swirling gravel hiss.
- **Client hook:** `Snapshot.State == "Startup"` / `"Active"` (`Move == "Guandao_Art"`), `AsuraStrike` (`Arc = 360`). Remove the `math.clamp(move.Arc, 15, 160)` clamp in `SanguineCombat.luau:12` when migrating to `VfxKit`.

---

### 3.5 Odachi (Colossal Odachi)

Scale: 5-stud player, colossal two-handed blade, reach `13.0 studs`, `WeightClass = Colossal`, `Stance = Immovable Mountain`, hyper armour on all moves. Palette: Ember and bronze (`#252B30` ink, `#877151` aged bronze, `#D18A56` ember, `#FFB066` glow, `#FFF3DC` core).

#### 3.5.1 Odachi Lights L1 to L3 (Mountain Sweep, Iron Horizon, Earthshatter)

- **Code location:** `WeaponExpansion.luau:27`; VFX fires in `WeaponTrails.luau:151` and `SanguineCombat.luau:7`. **Current quality:** Q2.
- **Move data:** L1 to L3 startup `0.250 s`, active `0.050 s`, recovery `0.333 s`, reach `13.0`, arc `85 deg`, lunge `2.0`, `HyperArmor = true`.
- **Per-hit differences:** L1 drags right-to-left low with ground sparks; L2 swings back level left-to-right; L3 (`Earthshatter`) drops overhead with a `4.5 stud` crack decal and 6 stone chips.
- **Reference beat:** `ref01` 3.0 to 3.2 s (heavy dark-cored blade sweep) + `ref07` 3.4 s (chunky lit dust clouds). Smaller than boss Titan slams.
- **Readability:** Slow `0.250 s` startup with subtle bronze-iron hyper-armour rim on the arms and blade drag sparks along the stone.
- **Layer table (per hit; particle cap: 10 on L1 to L2, 16 on L3):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Crescent` | `slash_crescent_core`, `slash_crescent_inked` | `#252B30` core, `#877151` bronze, `#FFB066` edge | 13.0 radius, 85 deg | 0.20 |
| 0.00 (L3 only) | `Kit.GroundPlate` | `crack_decal`, `crack_decal_glow` | `#252B30`, `#D18A56` | 4.5 small crack at tip | 0.90 |
| +0.02 | `Kit.Sparks` + `Kit.ToonSmoke` | `spark_streak`, `smoke_toon_4x4`, `shard_a_inked` (L3) | `#FFB066`, `#877151`, `#252B30` | 6 sparks + 4 dust (L3 adds 6 stone chips) | 0.34 |

- **Screen and camera:** Clean screen (rule 12). On L3 hit: shake `0.28 studs` over `0.14 s`.
- **Sound beats:** Slow heavy iron-wind sweeps on L1 and L2; deep anvil-on-stone crunch on L3.
- **Client hook:** `WeaponTrails.luau:151` and `SanguineController.luau:48`. No missing fields.

#### 3.5.2 Odachi Heavy, Running, and Art (Ground-Shattering Overhead, Pursuing Cut, Qi Release)

- **Code location:** `WeaponExpansion.luau:28-30`; VFX fires only via shared trail/crescent (no ground crack on the "ground-shattering" heavy). **Current quality:** Q1.
- **Move data:** Heavy (`Ground-Shattering Overhead`), Running (`Pursuing Cut`), and Art (`Qi Release`, `QiCost = 30`): all share startup `0.500 s`, active `0.083 s`, recovery `0.517 s`, reach `13.0`, arc `140 deg`, lunge `2.0`; Heavy and Art have `HyperArmor = true`.
- **Reference beat:** `ref08` 0.0 to 0.8 s (star plate, faceted radial shards, partial shock arcs) + `ref07` 2.8 to 3.4 s (dark smoke dome and billowing ground dust) for Heavy and Art; `ref01` 4.9 s (dash streak) for Running. Sized for a 5-stud player (`13 stud` reach, not boss `65 stud` slam).
- **Readability:** During the `0.500 s` windup, the Odachi lifts high while ember-bronze motes spiral into the edge (`-0.45 s`), dipping briefly at `-0.12 s` with a sharp glint before impact. Running (`Pursuing Cut`) replaces the overhead gather with a low `dash_cone` rush and skid dust.
- **Layer table (Heavy `Ground-Shattering Overhead`; Art `Qi Release` adds jade-ember Qi rim `#5FE0B9` and 2 extra shock arcs; Running swaps ground plate/shards for `dash_cone` + `Crescent`):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.45 | `Kit.Gather` | `spark_streak`, `brush_stroke` | `#D18A56`, `#252B30`, `#FFB066` (Art adds `#5FE0B9`) | 4.0 inward to blade (8 motes) | 0.38 |
| -0.10 | `Kit.Flare` | `flare4` | `#FFF3DC`, `#FFB066` | 2.4 glint at apex | 0.10 |
| 0.00 | `Kit.Crescent` + `Kit.Flare` | `slash_crescent_core`, `slash_crescent_inked`, `impact_star_inked` | `#252B30`, `#FFB066`, `#FFF3DC` | 13.0 vertical/140 deg cleave + 6.5 burst | 0.22 / 0.10 |
| 0.00 | `Kit.GroundPlate` | `star_decal_inked`, `crack_decal`, `crack_decal_glow` | `#252B30`, `#D18A56`, `#FFB066` | 11.0 shattered floor plate | 1.60 |
| +0.02 | `Kit.Shards` (6 angled rock spikes) | `shard_a_inked`, `shard_b_inked` | `#252B30` base, `#877151` body, `#FFB066` rim | 3.2 to 4.8 tall around impact | 0.65 |
| +0.03 | `Kit.ShockRing` (2 partial arcs) | `shock_ring_broken` | `#FFF3DC`, `#FFB066` (Art `#5FE0B9`) | 3.0 to 13.0 radius | 0.30 |
| +0.04 | `Kit.ToonSmoke` + `Kit.Debris` | `smoke_toon_4x4`, `shard_c_inked` | `#877151`, `#252B30` | 10 chunky dust + 8 rock chips | 0.55 |

- **Screen and camera:** World flash only (`PointLight` peak `0.10 s`, no screen wash). On Heavy/Art impact: shake `0.38 studs` decaying over `0.18 s`. Running: shake `0.28 studs` over `0.12 s`.
- **Sound beats:** `-0.42 s` heavy steel hoist and warm furnace inhale; `0.00 s` deep stone-splitting hammer-blade boom; `+0.10 s` tumbling rock chips and settling dust.
- **Client hook:** `Snapshot.State == "Startup"` / `"Active"` (`Move == "Odachi_Heavy" | "Odachi_Running" | "Odachi_Art"`). No missing fields.

---

### 3.6 TwinDaggers (Twin Shadow Sai)

Scale: 5-stud player, paired daggers, reach `5.0 studs`, `WeightClass = Light`, `Stance = Airborne Shadow`, `CriticalMultiplier = 3`. Palette: Sumi ink and pale storm-jade glint (`#252B30` ink, `#13203A` deep shadow, `#9FD0FF` cold glint, `#FFFFFF` core). Note: `WeaponTrails.luau:20` uses key `TwinShadowSai` instead of weapon id `TwinDaggers`, so today it falls back to gold.

#### 3.6.1 TwinDaggers Lights L1 to L4 (Shadow Fang, Twin Flurry, Rising Talon, Falling Sai)

- **Code location:** `WeaponExpansion.luau:31`; VFX fires in `WeaponTrails.luau:151` (gold fallback bug) and `SanguineCombat.luau:7`. **Current quality:** Q2.
- **Move data:** L1 to L4 startup `0.083 s`, active `0.050 s`, recovery `0.150 s`, reach `5.0`, arc `85 deg`, lunge `2.0`.
- **Per-hit differences:** L1 flashes a tight left shadow-ink arc; L2 crosses both blades in a quick twin X (`4.8 studs`); L3 whips upward with 4 ink sparks; L4 drops a downward double stab with a `4.5 stud` ink-core cross flash.
- **Reference beat:** `ref01` 2.7 s (1-frame dark-core X-cut) and 3.5 to 4.2 s (fast compact flurry slashes). Fits rapid twin-dagger strings.
- **Readability:** No floor warning (`0.083 s` light startup). Tight `5.0 stud` ink-edged flashes keep dual strikes readable without clutter.
- **Layer table (per hit; particle cap: 4 on L1 to L3, 8 on L4):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 (L1, L3) | `Kit.Crescent` | `slash_crescent_core`, `slash_crescent_inked` | `#252B30` core, `#13203A` body, `#9FD0FF` hairline | 5.0 radius, 85 deg | 0.10 |
| 0.00 (L2, L4) | `Kit.CrossFlash` | `slash_line_core`, `slash_line_glow` | `#252B30`, `#9FD0FF`, `#FFFFFF` | 4.8 (L2) or 5.2 (L4) X-cut | 0.07 |
| +0.01 | `Kit.Sparks` | `spark_streak`, `ink_wisp` | `#FFFFFF`, `#9FD0FF`, `#252B30` | 0.4 to 0.9 (4 on L1 to L3; 6 + 2 wisps on L4) | 0.14 |

- **Screen and camera:** Clean screen (rule 12).
- **Sound beats:** Crisp paired knife snicks in rapid cadence; L4 ends on a tight double-blade snap.
- **Client hook:** `WeaponTrails.luau:151` and `SanguineController.luau:48`. Fix colour table key `TwinShadowSai` -> `TwinDaggers` in `WeaponTrails.luau:20`.

#### 3.6.2 TwinDaggers Heavy: Airborne Launch

- **Code location:** `WeaponExpansion.luau:33`, `WeaponEffects.luau:38-49` (`target.Root.AssemblyLinearVelocity += Vector3.new(0, 40, 0)`). **Current quality:** Q0 (no VFX at all).
- **Move data:** Startup `0.317 s`, active `0.083 s`, recovery `0.333 s`, reach `5.0`, arc `140 deg`, `Effect = "Launch"`.
- **Reference beat:** `ref01` 1.7 to 2.2 s (upward wind rings and rising ink-and-air lift) + `ref01` 2.7 s (sharp rising X-cut). Fits a `+40` vertical launcher that needs to telegraph upward lift.
- **Readability:** At `-0.32 s`, fighter drops low and crosses both sai downward while `SpellStartup` (`WeaponEffects.luau:33`) fires; two rising wind rings at `0.00 s` show the upward launch clearly.
- **Layer table (particle cap: 16):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.30 | `Kit.Gather` | `wind_arcs`, `spark_streak` | `#13203A`, `#9FD0FF`, `#252B30` | 2.8 low crouch draw (4 motes) | 0.28 |
| 0.00 | `Kit.Crescent` (vertical rising pair) | `slash_crescent_core`, `slash_crescent_inked` | `#252B30`, `#9FD0FF`, `#FFFFFF` | 5.2 vertical upward sweep | 0.18 |
| 0.00 (on launch hit) | `Kit.Dash` (upward lift rings) | `wind_ring`, `needle_strip_inked` | `#B7C6CA`, `#9FD0FF`, `#252B30` | 3.0 to 5.5 rising 8 studs | 0.28 |
| +0.02 | `Kit.Sparks` + `Kit.ToonSmoke` | `spark_streak`, `smoke_toon_4x4` | `#FFFFFF`, `#252B30`, `#877151` | 8 rising sparks + 4 floor pop dust | 0.30 |

- **Screen and camera:** World flash only. On launch hit: upward camera micro-kick `0.28 studs` over `0.14 s`.
- **Sound beats:** `-0.24 s` low spring crouch; `0.00 s` dual upward steel whip and rising wind pop.
- **Client hook:** `WeaponEffects.luau:33` sends `SpellStartup` (`spell = "Launch"`, which is not in `SpellSchema` so `SpellVfx.luau:75` falls back to generic `SpiritTalismans` ring). **Missing client data:** `WeaponEffects.luau:48` sends no `WeaponEffect` cue when the launch connects, so clients do not know the exact launched target `targetId` or `targetPos` to spawn the upward lift rings under the victim.

#### 3.6.3 TwinDaggers Art and Running (Nightfall Flurry, Pursuing Cut)

- **Code location:** `WeaponExpansion.luau:33`; VFX fires only via shared trail/crescent. **Current quality:** Q1.
- **Move data:** Both `Nightfall Flurry` (`QiCost = 30`) and `Pursuing Cut` (`RunningAttack`): startup `0.317 s`, active `0.083 s`, recovery `0.333 s`, reach `5.0`, arc `140 deg`, lunge `2.0`.
- **Reference beat:** `ref01` 2.7 s and 3.5 to 4.5 s (rapid overlapping dark-core X-slashes and ink wisps) for `Nightfall Flurry`; `ref01` 4.9 s (short ink dash cone) for `Pursuing Cut`.
- **Readability:** `Nightfall Flurry` gathers a `3.2 stud` dark-ink mist curl around the daggers during the `0.317 s` windup, then fires three staggered dark-cored X-cuts across the `5.0 stud` cone. `Pursuing Cut` shows a low forward `dash_cone` into a single twin cross-slash.
- **Layer table (`Nightfall Flurry`; `Pursuing Cut` uses only the dash cone + 1 cross flash, cap 12):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.30 | `Kit.Gather` | `ink_wisp`, `spark_streak` | `#252B30`, `#13203A`, `#9FD0FF` | 3.2 dark curl (6 wisps) | 0.28 |
| 0.00, +0.03, +0.06 | `Kit.CrossFlash` (3 staggered X-cuts) | `slash_line_core`, `slash_line_glow` | `#252B30` core, `#9FD0FF` rim, `#FFFFFF` spark | 5.5 crossing cuts | 0.08 each |
| +0.02 | `Kit.ToonSmoke` + `Kit.Sparks` | `smoke_wisp_4x4`, `spark_streak`, `ink_wisp` | `#252B30`, `#9FD0FF`, `#FFFFFF` | 4 dark wisps + 10 sparks | 0.34 |

- **Screen and camera:** Everyday weapon art (rule 12). World flash only. On hit: shake `0.30 studs` over `0.15 s`.
- **Sound beats:** `-0.25 s` sharp blade-on-blade cross scrape; `0.00 to +0.08 s` triple dry shadow-blade slice and hiss.
- **Client hook:** `Snapshot.State == "Startup"` / `"Active"` (`Move == "TwinDaggers_Art" | "TwinDaggers_Running"`). No missing fields.

---

### 3.7 ChainScythe (Chain Scythe)

Scale: 5-stud player, two-handed chained kusarigama/scythe, reach `15.0 studs`, `Stance = Coiling Serpent`. Palette: Ink and aged bronze-iron (`#252B30` ink, `#877151` aged bronze/iron, `#5FE0B9` jade Qi on art, `#EFFFF8` core).

#### 3.7.1 ChainScythe Lights L1 to L3 (Reaping Arc, Weighted Crescent, Chain Reversal)

- **Code location:** `WeaponExpansion.luau:34`; VFX fires in `WeaponTrails.luau:151` and `SanguineCombat.luau:7` (no chain drawn). **Current quality:** Q2.
- **Move data:** L1 to L3 startup `0.117 s`, active `0.050 s`, recovery `0.200 s`, reach `15.0`, arc `85 deg`, lunge `2.0`.
- **Per-hit differences:** L1 whips the sickle out right-to-left along a visible taut iron chain (`15 studs`); L2 swings the weighted end back left-to-right with a bronze impact glint; L3 snaps the chain straight back in a reversal arc with 8 metallic sparks.
- **Reference beat:** `ref04` 9.8 to 10.6 s (crisp taut chain links snapping across space) + `ref01` 3.0 s (wide ink-cored outer crescent). Fits the long `15 stud` reach that currently reads as empty air.
- **Readability:** The chain beam connecting the player's hand to the outer sickle arc makes the `15.0 stud` reach unmistakable.
- **Layer table (per hit; particle cap: 6 on L1 to L2, 10 on L3):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.02 | `Kit.Lightning` (taut chain beam) | `iron_chain_strip` | `#252B30`, `#877151` | 0.45 width x 15.0 length | 0.14 |
| 0.00 | `Kit.Crescent` (outer sickle rim) | `slash_crescent_core`, `slash_crescent_inked` | `#252B30` core, `#877151` rim, `#EFFFF8` tip | 15.0 radius (outer band), 85 deg | 0.14 |
| +0.01 | `Kit.Sparks` | `spark_streak` | `#FFD27A`, `#EFFFF8` | 0.5 to 1.1 (6 on L1 to L2; 8 + 2 dust on L3) | 0.16 |

- **Screen and camera:** Clean screen (rule 12).
- **Sound beats:** Crisp metallic chain rattle on whip-out, whistling sickle arc, sharp link snap on L3 reversal.
- **Client hook:** `WeaponTrails.luau:151` and `SanguineController.luau:48`. No missing fields.

#### 3.7.2 ChainScythe Heavy: Distant Snare

- **Code location:** `WeaponExpansion.luau:35`, `WeaponEffects.luau:13-24,38-47` (`LinearVelocity` pull over `0.18 s`). **Current quality:** Q0 (no chain or pull VFX).
- **Move data:** Startup `0.367 s`, active `0.083 s`, recovery `0.400 s`, reach `15.0`, arc `140 deg`, `Effect = "Pull"` (pulls non-boss target to 4 studs in front of caster; on a boss, zips caster to 4 studs from boss). Running (`Pursuing Cut`) uses the same startup with a forward `dash_cone` + sickle arc.
- **Reference beat:** `ref04` 9.8 to 11.4 s (shooting taut chain link line that locks and jerks inward) + `ref03` 0.7 s (narrow floor corridor showing the 15-stud line).
- **Readability:** At `-0.36 s`, the fighter whirls a tight `2.2 stud` chain loop beside the hip; at `0.00 s`, a taut `iron_chain_strip` beam lances `15 studs` forward, flashes a lock glint if it hooks a target, and retracts over `0.18 s` matching `WeaponEffects.luau:18`.
- **Layer table (particle cap: 16):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.34 | `Kit.Gather` | `wind_arcs`, `iron_chain_strip` | `#252B30`, `#877151` | 2.4 spinning loop at hand | 0.32 |
| 0.00 | `Kit.Lightning` (chain lance) | `iron_chain_strip`, `slash_line_glow` | `#252B30`, `#877151`, `#FFF3DC` | 0.55 width, 15.0 reach | 0.24 |
| 0.00 (on hook) | `Kit.Flare` + `Kit.ShockRing` | `flare4`, `shock_ring_broken` | `#FFF3DC`, `#FFD27A`, `#252B30` | 3.2 hook snap + 2.8 lock ring | 0.14 |
| +0.02 to +0.20 (pull) | `Kit.Dash` + `Kit.ToonSmoke` | `wind_ring`, `smoke_toon_4x4`, `spark_streak` | `#B7C6CA`, `#877151`, `#FFD27A` | 2 drag rings + 6 skid dust + 8 sparks | 0.26 |

- **Screen and camera:** World flash only. On hook pull: quick directional tug impulse `0.26 studs` over `0.14 s`.
- **Sound beats:** `-0.30 s` spinning iron chain whirr; `0.00 s` metallic whip shoot; on hook, heavy iron latch clank and fast gravel drag over `0.18 s`.
- **Client hook:** `WeaponEffects.luau:33` sends `SpellStartup` (`spell = "Pull"`). **Missing client data:** `WeaponEffects.luau:44-47` sends no `WeaponEffect` cue on pull connect, so clients lack `targetId`, `targetPos`, and `pulledSelf` (true when target is a boss) needed to anchor the retracting chain between the two bodies.

#### 3.7.3 ChainScythe Art: Reaper's Orbit

- **Code location:** `WeaponExpansion.luau:35`; VFX fires only via shared trail/crescent (clamped to 160 deg). **Current quality:** Q1.
- **Move data:** Startup `0.367 s`, active `0.083 s`, recovery `0.400 s`, reach `15.0`, arc `360 deg`, `QiCost = 30`.
- **Reference beat:** `ref08` 0.2 to 0.4 s (full 360 spinning crescent ring) + `ref04` 9.8 s (whipping iron chain tether). Fixes the 160 deg clamp across the full `15 stud` orbit.
- **Readability:** At `-0.36 s`, the chain spins overhead (`3.5 stud` ring) while a faint `15 stud` ground sweep mark warns nearby opponents before the full 360 blade orbit snaps out.
- **Layer table (particle cap: 24):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.35 | `Kit.Gather` | `wind_arcs`, `iron_chain_strip` | `#252B30`, `#877151`, `#5FE0B9` | 3.5 overhead spin | 0.34 |
| 0.00 | `Kit.Crescent` (true 360 outer ring) | `slash_crescent_core`, `slash_crescent_inked` | `#252B30` core, `#877151` iron, `#5FE0B9` Qi tip | 15.0 radius, full 360 deg | 0.24 |
| 0.00 | `Kit.Lightning` (orbiting spoke chain) | `iron_chain_strip` | `#252B30`, `#877151` | 0.45 x 15.0 rotating 360 deg | 0.16 |
| +0.03 | `Kit.Sparks` + `Kit.ToonSmoke` | `spark_streak`, `smoke_toon_4x4`, `ink_wisp` | `#5FE0B9`, `#877151`, `#252B30` | 10 sparks + 8 perimeter dust + 4 wisps | 0.38 |

- **Screen and camera:** Everyday weapon art (rule 12). World flash only. On hit: shake `0.34 studs` over `0.16 s`.
- **Sound beats:** `-0.30 s` rising whirring chain spin; `0.00 s` whistling 360 blade orbit and metallic ring-out.
- **Client hook:** `Snapshot.State == "Startup"` / `"Active"` (`Move == "ChainScythe_Art"`), `AsuraStrike` (`Arc = 360`). Needs the 160 deg clamp removed in `VfxKit`.

---

### 3.8 WarFan (Iron Tessen)

Scale: 5-stud player, one-handed iron war fan, reach `6.0 studs`, `WeightClass = Light`, `Stance = Wind Ward`, `ProjectileParry = true`. Palette: Jade Qi and pale storm wind (`#252B30` ink, `#668B7F` jade, `#5FE0B9` glow, `#B7C6CA` wind, `#EFFFF8` core).

#### 3.8.1 WarFan Lights L1 to L3 (Silken Edge, Gale Turn, Wind-Cutting Finisher)

- **Code location:** `WeaponExpansion.luau:36-37`, `WeaponEffects.luau:33,53`, `SpellVfx.luau:100-102`. **Current quality:** Q2.
- **Move data:** L1 to L3 startup `0.083 s`, active `0.050 s`, recovery `0.167 s`, reach `6.0`, arc `85 deg`. L3 has `Effect = "WindSlash"` (launches a `30 stud` line projectile at `90 studs/s`, radius `2`, travel `0.33 s`). Heavy (`Crushing Overhead`) and Running (`Pursuing Cut`) run `0.333 s` startup with wider `140 deg` wind-ink fan arcs.
- **Per-hit differences:** L1 flicks a tight right-to-left air crescent (`6.0 studs`); L2 spins left-to-right scattering 4 jade lotus petals; L3 snaps the fan open and fires the `WindSlash` blade wave downrange with a 3-ring wake (see also 4.12).
- **Reference beat:** `ref08` 1.1 to 1.4 s (compact muzzle flash and `wind_ring` wake along the L3 blade wave) + `ref01` 3.5 s (crisp quick arcs on L1 and L2).
- **Readability:** L1 and L2 stay subtle and clean; L3 snaps a bright fan-arc flash at `0.00 s` so enemies see the incoming `90 studs/s` projectile clearly.
- **Layer table (L1 and L2 particle cap: 6; L3 cap: 14):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 (L1, L2) | `Kit.Crescent` | `slash_crescent_core`, `slash_crescent_inked`, `wind_arcs` | `#252B30`, `#B7C6CA`, `#5FE0B9` | 6.0 radius, 85 deg | 0.12 |
| 0.00 (L3 WindSlash) | `Kit.Crescent` + `Kit.Orb` (flying blade) | `slash_crescent_inked`, `wind_ring` | `#252B30`, `#5FE0B9`, `#EFFFF8` | 4.5 flying crescent travelling 30 studs + 3 rings (every 0.09 s) | 0.33 |
| +0.01 | `Kit.Drift` + `Kit.Sparks` | `lotus_petal_4x4`, `spark_streak` | `#EFFFF8`, `#5FE0B9`, `#668B7F` | 4 petals + 2 sparks (L1 to L2); 6 petals + 6 sparks (L3) | 0.35 |

- **Screen and camera:** Clean screen (rule 12).
- **Sound beats:** Snappy silk-and-iron fan flicks on L1 and L2; crisp fan snap and whistling wind blade on L3.
- **Client hook:** L1 to L2 use `WeaponTrails.luau:151` and `SanguineController.luau:48`; L3 triggers `SpellStartup` and `SpellRelease` (`spell = "WindSlash"`, `position`, `destination`, `direction`, `travel`). All required fields exist.

#### 3.8.2 WarFan Art: Tempest Ward

- **Code location:** `WeaponExpansion.luau:38`, `WeaponEffects.luau:33,53`, `SpellVfx.luau:100-102`. **Current quality:** Q2.
- **Move data:** Startup `0.333 s`, active `0.083 s`, recovery `0.350 s`, reach `6.0`, arc `140 deg`, `QiCost = 30` (on move; `WindSlash` payload runs at `30 studs`, `90 studs/s`), `Effect = "WindSlash"`.
- **Reference beat:** `ref08` 0.2 to 0.4 s (twin spinning wind crescents) + `ref08` 1.1 to 1.4 s (ring-wake wind slash). Upgraded from the generic beam to a swirling ward-fan opening into a twin-ring wind wave.
- **Readability:** At `-0.33 s`, two pale jade wind arcs orbit the open fan (`3.5 studs`) before releasing the `30 stud` wind crescent with 4 wake rings.
- **Layer table (particle cap: 20):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.33 | `Kit.Gather` | `wind_arcs`, `seal_decal_inked` | `#252B30`, `#668B7F`, `#5FE0B9` | 3.6 fan ward ring | 0.32 |
| 0.00 | `Kit.Crescent` (fan sweep) | `slash_crescent_core`, `slash_crescent_inked` | `#252B30`, `#5FE0B9`, `#EFFFF8` | 6.5 radius, 140 deg | 0.18 |
| 0.00 to +0.33 | `Kit.Orb` (wake wave) | `slash_crescent_inked`, `wind_ring` | `#EFFFF8`, `#5FE0B9`, `#252B30` | 5.5 travelling crescent + 4 rings (every 0.07 s) | 0.33 |
| +0.02 | `Kit.Drift` + `Kit.Sparks` | `lotus_petal_4x4`, `spark_streak` | `#EFFFF8`, `#5FE0B9` | 8 lotus petals + 8 wind sparks | 0.45 |

- **Screen and camera:** Everyday weapon art (rule 12). World flash only. On hit: shake `0.26 studs` over `0.12 s`.
- **Sound beats:** `-0.30 s` crisp iron fan unfold and rising wind eddy; `0.00 s` ringing wind-cutter snap and hollow air-tunnel rush.
- **Client hook:** `SpellStartup` and `SpellRelease` (`spell = "WindSlash"`). **Missing client data:** `SpellRelease` carries `spell = "WindSlash"` for both `WarFan_L3` and `WarFan_Art` without naming the source move, so the client must inspect `entity.Snapshot.Move` (or receive `sourceMove` on `SpellRelease`) to scale `Tempest Ward` larger than `Wind-Cutting Finisher`.

---

### 3.9 Catalyst (Jade Spell Staff)

Scale: 5-stud player, one-handed jade staff, reach `8.0 studs`, `WeightClass = Light`, `Stance = Quick Seal`, `QuickCast = true`, `SpellPotency = 1.25`. Palette: Jade Qi (`#252B30` ink, `#668B7F` jade, `#5FE0B9` glow, `#EFFFF8` core, `#FFD27A` seal accents). Note: `WeaponTrails.luau:20` uses key `JadeCatalyst` instead of `Catalyst`, so today it falls back to gold.

#### 3.9.1 Catalyst Lights L1 to L3 and Art (Jade Tap, Seal Sweep, Spirit Thrust; Resonant Seal)

- **Code location:** `WeaponExpansion.luau:39-40`; VFX fires only via shared trail/crescent (staff has no glow, gold trail fallback). **Current quality:** Q1.
- **Move data:** Lights L1 to L3 startup `0.100 s`, active `0.050 s`, recovery `0.183 s`, reach `8.0`, arc `85 deg`. Heavy (`Crushing Overhead`), Running (`Pursuing Cut`), and Art (`Resonant Seal`, `QiCost = 30`): startup `0.350 s`, active `0.083 s`, recovery `0.367 s`, reach `8.0`, arc `140 deg`.
- **Per-hit differences (Lights):** L1 taps forward with a `1.4 stud` jade tip spark; L2 sweeps an `8.0 stud` calligraphy brush ribbon scattering 4 talisman motes; L3 thrusts straight out (`8.0 studs`) with a `2.8 stud` jade seal ring at the staff tip. Heavy and Running add a wider `140 deg` jade-ink brush arc; `Resonant Seal` (Art) stamps an `8.0 stud` ground seal that pulses upward with jade chimes and talismans.
- **Reference beat:** `ref06` 2.9 to 3.0 s (jade 4-point star flares and crisp ink strokes) + `ref08` 0.1 s (double-lined floor seal for `Resonant Seal`).
- **Readability:** A soft ambient jade tip mote (`cross_star_inked`, 1 particle) marks the staff when idle; during `Resonant Seal` (`0.350 s` startup), a rotating `4.0 stud` jade seal gathers at the tip before stamping out to `8.0 studs`.
- **Layer table (Lights particle cap: 6; Art `Resonant Seal` cap: 22):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 (L1 to L3) | `Kit.Crescent` + `Kit.Flare` | `brush_stroke`, `brush_stroke_glow`, `cross_star_inked` | `#252B30`, `#668B7F`, `#5FE0B9`, `#EFFFF8` | 8.0 arc + 1.8 tip glint (L3 adds 2.8 `seal_decal_inked`) | 0.14 |
| -0.34 (Art only) | `Kit.Gather` | `seal_decal_inked`, `cross_star_inked` | `#252B30`, `#5FE0B9`, `#FFD27A` | 3.6 staff-tip seal (6 motes) | 0.32 |
| 0.00 (Art only) | `Kit.GroundPlate` + `Kit.ShockRing` | `seal_decal_inked`, `shock_ring_broken` | `#252B30`, `#5FE0B9`, `#EFFFF8` | 8.0 radius stamped seal + expanding ring | 0.80 / 0.24 |
| +0.02 (Art only) | `Kit.Drift` + `Kit.Sparks` | `talisman_4x4`, `spark_streak` | `#FFFBEA`, `#5FE0B9`, `#252B30` | 8 fluttering talismans + 8 jade sparks | 0.55 |

- **Screen and camera:** Clean screen on lights; world flash only on `Resonant Seal` with shake `0.26 studs` over `0.14 s` on hit.
- **Sound beats:** Lights: soft wooden staff taps and faint jade ring. Art: `-0.30 s` singing jade chime inhale; `0.00 s` crisp resonant bell seal stamp and fluttering paper sound.
- **Client hook:** `WeaponTrails.luau:151` and `SanguineController.luau:48`. Fix `JadeCatalyst` -> `Catalyst` in `WeaponTrails.luau:20`. No missing server fields.

---

### 3.10 Prayer of the Defiled (Censer Flail)

Scale: 5-stud player, two-handed chained incense censer, reach `12.0 studs`, `Type = ChainScythe`, `Stance = Abbot's Vigil`, `PostureReflect = 0.25`. Palette: Sacred gold and sumi ink (`#252B30` ink, `#877151` aged bronze, `#FFD27A` sacred gold, `#FFFBEA` core) with dark crimson-ash incense (`#9E4041`).

#### 3.10.1 Prayer of the Defiled Lights L1 to L3 (Censer Toll, Black Incense, Funeral Procession)

- **Code location:** `WeaponExpansion.luau:41-42`; VFX fires in `WeaponTrails.luau:151` and `SanguineCombat.luau:7`. **Current quality:** Q2.
- **Move data:** L1 to L3 startup `0.150 s`, active `0.050 s`, recovery `0.233 s`, reach `12.0`, arc `85 deg`. Heavy (`Crushing Overhead`) and Running (`Pursuing Cut`): startup `0.400 s`, active `0.083 s`, recovery `0.433 s`, reach `12.0`, arc `140 deg`.
- **Per-hit differences:** L1 swings the bronze censer on a `bead_chain` arc shedding thin ash; L2 reverses with a curling `smoke_wisp_4x4` black-incense band; L3 (`Funeral Procession`) finishes with a heavier bronze chime ring (`4.0 studs`) and 8 bronze-ember sparks.
- **Reference beat:** `ref04` 9.8 to 10.6 s (bronze prayer-bead chain arc) + `ref01` 3.1 s (ink-smoke trail). Fits a liturgical censer swinging at `12 stud` reach.
- **Readability:** Visible `bead_chain` cord and dark incense smoke ribbon show the exact `12.0 stud` arc clearly against sunlit courtyards.
- **Layer table (per hit; particle cap: 8 on L1 to L2, 12 on L3):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.02 | `Kit.Lightning` (cord) | `bead_chain` | `#877151`, `#252B30`, `#FFD27A` | 0.5 width x 12.0 length | 0.16 |
| 0.00 | `Kit.Crescent` | `slash_crescent_core`, `brush_stroke` | `#252B30` ink, `#877151` bronze, `#FFD27A` tip | 12.0 radius, 85 deg | 0.16 |
| +0.02 | `Kit.ToonSmoke` + `Kit.Sparks` | `smoke_wisp_4x4`, `spark_streak` | `#252B30`, `#9E4041`, `#FFD27A` | 4 incense wisps + 4 embers (L3 adds 4.0 `shock_ring_broken` + 4 sparks) | 0.34 |

- **Screen and camera:** Clean screen (rule 12).
- **Sound beats:** Rattling prayer beads and low bronze censer hum on L1 and L2; muffled funeral bell toll on L3.
- **Client hook:** `WeaponTrails.luau:151` and `SanguineController.luau:48`. No missing fields.

#### 3.10.2 Prayer of the Defiled Art: Abbot's Dirge

- **Code location:** `WeaponExpansion.luau:43`, `SpellSchema.luau:33`, `WeaponEffects.luau:33,53`, `SpellVfx.luau:141`. **Current quality:** Q1 (generic ring per pulse, no aura).
- **Move data:** Weapon startup `0.400 s` (triggers `SpellStartup` on startup, `Magic.ReleaseArt` at active), `AbbotDirge` aura radius `14.0 studs`, 5 pulses every `0.75 s` (`0.00, +0.75, +1.50, +2.25, +3.00 s`; total active `3.00 s`), `Drain = 12`, `Interrupt = true`, `QiCost = 35`.
- **Reference beat:** `ref09` 4.8 to 5.7 s (dark ink shadow pool and orbiting dark/glowing whips) + `ref05` 1.4 s and 7.9 s (opening and closing bookend rings per rule 13, since the aura lasts `3.4 s` total).
- **Readability:** At `-0.40 s`, the censer lifts and stamps a `14.0 stud` ink-and-bronze floor boundary (`seal_decal_inked`). Each `0.75 s` toll sends a crisp bronze acoustic ring outward to `14.0 studs` while draining threads curve inward from struck targets.
- **Layer table (times relative to first pulse `t = 0.00`; cross-referenced by 4.9):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.40 | `Kit.BrushTelegraph` (opening bookend) | `seal_decal_inked`, `shock_ring_inked` | `#252B30`, `#877151`, `#9E4041` | 14.0 radius floor aura | 3.50 |
| 0.00 to +3.00 | `Kit.Vortex` (low incense aura) | `swirl_shell` (on a dome, sphere or sleeve mesh; `swirl_shell_card` on any card, Beam or billboard), `smoke_wisp_4x4`, `talisman_4x4` | `#252B30`, `#877151`, `#9E4041` | 14.0 low mist + 12 orbiting dark talismans | 3.10 |
| 0.00, +0.75, +1.50, +2.25, +3.00 | `Kit.ShockRing` (bell pulse) | `shock_ring_inked`, `bead_chain` | `#FFD27A`, `#877151`, `#252B30` | 2.0 to 14.0 per toll | 0.42 each |
| On `SpellHit` | `Kit.Lightning` (drain thread) | `ribbon_band`, `spark_streak` | `#9E4041`, `#FFD27A`, `#252B30` | 0.4 thread from victim back to caster | 0.28 |
| +3.00 | `Kit.ShockRing` (closing bookend) | `shock_ring_inked` | `#252B30`, `#877151` | 14.0 contracting fade | 0.35 |

- **Screen and camera:** Everyday weapon art / aura (rule 12). World flash only. Subtle pulse thump `0.18 studs` (`0.10 s`) on each toll.
- **Sound beats:** `-0.35 s` heavy censer swing; five deep mournful temple bell tolls at `0.00, +0.75, +1.50, +2.25, +3.00 s` over low crackling incense hiss; dry breath-drain whisper on each hit.
- **Client hook:** `SpellStartup`, `SpellRelease`, `SpellPulse`, `SpellHit` (`spell = "AbbotDirge"`). `SpellHit` carries `position` (victim) and `cue.Source` (caster), enough to draw the drain thread back to the caster's root. No missing fields.

---

### 3.11 Calamity Bone Cleaver

Scale: 5-stud player, colossal bone-and-ember cleaver, reach `13.0 studs`, `Type = Odachi`, `WeightClass = Colossal`, `Stance = Chimera`. Palette: Asura crimson and forge ember (`#1A0B0E` black-red, `#9E4041` crimson, `#FF3B4E` glow, `#D18A56` / `#FFB066` ember, `#FFF3DC` core).

#### 3.11.1 Calamity Bone Cleaver Lights L1 to L3 (Serrated Sweep, Chimera's Bite, Calamity Fall)

- **Code location:** `WeaponExpansion.luau:44`, `WeaponTrails.luau:19` (red trail). **Current quality:** Q2.
- **Move data:** L1 to L3 startup `0.250 s`, active `0.050 s`, recovery `0.333 s`, reach `13.0`, arc `85 deg`. Heavy (`Crushing Overhead`, `HyperArmor = true`) and Running (`Pursuing Cut`): startup `0.500 s`, active `0.083 s`, recovery `0.517 s`, reach `13.0`, arc `140 deg`.
- **Per-hit differences:** L1 drags a ragged red-ink serrated crescent; L2 snaps back with bone-shard sparks; L3 (`Calamity Fall`) drops overhead leaving a `4.5 stud` ember-red crack and 6 crimson sparks.
- **Reference beat:** `ref01` 3.0 to 3.2 s (jagged dark-crimson slash wave shedding ink droplets). Fits a brutal serrated bone cleaver.
- **Readability:** Slow `0.250 s` startup with glowing ember veins along the cleaver edge.
- **Layer table (per hit; particle cap: 10 on L1 to L2, 16 on L3):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Crescent` | `slash_crescent_core`, `slash_crescent_inked`, `flame_strip` | `#1A0B0E` core, `#9E4041` mid, `#FF3B4E` rim | 13.0 radius, 85 deg | 0.20 |
| 0.00 (L3 only) | `Kit.GroundPlate` | `crack_decal`, `crack_decal_glow` | `#1A0B0E`, `#FF3B4E`, `#D18A56` | 4.5 crack at tip | 0.90 |
| +0.02 | `Kit.Sparks` + `Kit.ToonSmoke` | `spark_streak`, `shard_a_inked`, `smoke_toon_4x4` | `#FFB066`, `#FF3B4E`, `#1A0B0E` | 6 embers + 4 bone/dust chips (L3 +6) | 0.34 |

- **Screen and camera:** Clean screen (rule 12). On L3 hit: shake `0.28 studs` over `0.14 s`.
- **Sound beats:** Heavy serrated iron-and-bone tears; deep stone-cracking crunch on L3.
- **Client hook:** `WeaponTrails.luau:19,151` and `SanguineController.luau:48`. No missing fields.

#### 3.11.2 Calamity Bone Cleaver Art: Fissure Slam

- **Code location:** `WeaponExpansion.luau:46`, `SpellSchema.luau:35`, `WeaponEffects.luau:33-34,53` (`+24` vertical hop on startup), `SpellVfx.luau:137-141`. **Current quality:** Q2.
- **Move data:** Weapon startup `0.500 s` (plus `SpellStartup` hop `+24 y` velocity at `-0.50 s`), releases `FissureSlam` line (`Range = 40 studs`, `Radius = 5 studs` half-width, `Pierces = true`, `Burn = 2`, `HyperArmor = true`, `QiCost = 40`).
- **Reference beat:** `ref03` 2.5 to 4.6 s (1-frame diamond slam into cel-rimmed fissure trench and cooling ember cracks) + `ref07` 2.8 to 3.4 s (chunky dust billows on landing). Code startup (`0.500 s`) is shorter than `ref03` (`1.6 s`), so the airborne hop and corridor outline run for `0.50 s`.
- **Readability:** At `-0.50 s`, the player leaps upward (`+24 y`) with a takeoff dust puff while a faint `40 x 10 stud` crimson-bronze floor corridor (`cone_telegraph`) sketches the cleave line before the cleaver slams down at `0.00 s`.
- **Layer table (cross-referenced by 4.10; particle cap: 34):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.50 | `Kit.Dash` + `Kit.BrushTelegraph` | `wind_ring`, `cone_telegraph` | `#1A0B0E`, `#9E4041`, `#D18A56` | 4.5 takeoff ring + 40 x 10 corridor | 0.50 |
| 0.00 | `Kit.Flare` + `Kit.Crescent` | `diamond_burst_inked`, `slash_crescent_core` | `#FFF3DC`, `#FF3B4E`, `#1A0B0E` | 9.0 slam burst + 13.0 vertical cleave | 0.12 |
| 0.00 | `Kit.GroundPlate` | `scorch_trench`, `scorch_trench_glow`, `crack_decal_glow` | `#1A0B0E` char, `#FFB066` -> `#9E4041` cooling crack | 40.0 long x 9.0 wide trench | 2.10 |
| +0.02 | `Kit.Shards` (10 jagged earth/bone teeth along trench) | `shard_a_inked`, `shard_b_inked` | `#1A0B0E` base, `#D18A56` rim, `#FF3B4E` tip | 3.0 to 5.5 tall along 40 stud line | 0.70 |
| +0.03 | `Kit.ShockRing` + `Kit.ToonSmoke` | `shock_ring_broken`, `smoke_toon_4x4`, `flame_strip` | `#FFB066`, `#877151`, `#1A0B0E` | 10.0 slam ring + 14 dust billows + 10 rising embers | 0.85 |

- **Screen and camera:** Everyday heavy weapon art (rule 12). World flash only (`PointLight` peak `0.10 s`, no full-screen wash). At `0.00 s`: shake `0.38 studs` decaying over `0.18 s`.
- **Sound beats:** `-0.50 s` heavy leap rush and rising furnace roar; `0.00 s` crushing earth-splitting slam; `+0.05 to +0.40 s` ripping rock fracture racing 40 studs forward and crackling magma hiss.
- **Client hook:** `SpellStartup`, `SpellRelease`, `SpellPulse` (`spell = "FissureSlam"`, `position`, `destination`, `direction`). Note: `SpellVfx.luau:139` uses live `e.Root.CFrame.LookVector` instead of `d.direction`, so use `d.direction` and `d.destination` on `SpellRelease` for the exact 40-stud trench. No missing fields.

---

### 3.12 Heaven-Piercing Lightning Guandao

Scale: 5-stud player, two-handed storm glaive, reach `14.0 studs`, `Type = Guandao`, `Stance = Thunder General`. Palette: Storm and frost (`#13203A` deep blue, `#252B30` ink, `#B7C6CA` cold steel, `#9FD0FF` storm glow, `#FFFFFF` core).

#### 3.12.1 Heaven-Piercing Guandao Lights L1 to L3 (Ashen Crescent, Storm Coil, Heaven Piercer)

- **Code location:** `WeaponExpansion.luau:47`, `WeaponTrails.luau:19` (cyan trail). **Current quality:** Q2.
- **Move data:** L1 to L3 startup `0.150 s`, active `0.050 s`, recovery `0.233 s`, reach `14.0`, arc `85 deg`. Heavy (`Crushing Overhead`) and Running (`Pursuing Cut`): startup `0.400 s`, active `0.083 s`, recovery `0.417 s`, reach `14.0`, arc `140 deg`.
- **Per-hit differences:** L1 sweeps right-to-left with a thin storm-blue outer rim; L2 coils left-to-right with one short crackling arc along the blade; L3 (`Heaven Piercer`) thrusts forward across `14.0 studs` with a jagged lightning needle and 8 sparks.
- **Reference beat:** `ref07` 3.4 to 3.8 s (electric-blue blade flames and crisp foot sparks) + `ref01` 3.0 s (dark-cored polearm crescent).
- **Readability:** Crisp ink-and-storm rim shows the `14.0 stud` polearm reach clearly against daylight grass or snow.
- **Layer table (per hit; particle cap: 8 on L1 to L2, 12 on L3):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Crescent` (L1, L2) or `Kit.CrossFlash` (L3) | `slash_crescent_core`, `slash_crescent_inked`, `lightning_a` | `#13203A` core, `#9FD0FF` rim, `#FFFFFF` edge | 14.0 radius (85 deg) or 14.0 pierce | 0.16 |
| +0.01 (L2, L3) | `Kit.Lightning` (blade crackle) | `lightning_b` | `#FFFFFF`, `#9FD0FF`, `#13203A` | 0.35 x 5.0 hugging tip | 0.10 |
| +0.01 | `Kit.Sparks` | `spark_streak` | `#FFFFFF`, `#9FD0FF` | 0.5 to 1.2 (6 on L1 to L2; 10 on L3) | 0.18 |

- **Screen and camera:** Clean screen (rule 12).
- **Sound beats:** Charged polearm air cuts with subtle static snap on L2 and crisp thunder-tip crack on L3.
- **Client hook:** `WeaponTrails.luau:19,151` and `SanguineController.luau:48`. No missing fields.

#### 3.12.2 Heaven-Piercing Guandao Art: Thunderfall

- **Code location:** `WeaponExpansion.luau:48`, `SpellSchema.luau:37`, `WeaponEffects.luau:33,53`, `SpellVfx.luau:102`. **Current quality:** Q3.
- **Move data:** Weapon startup `0.400 s`, releases `Thunderfall` impact bolt (`Range = 65 studs`, `Speed = 180 studs/s`, travel up to `0.36 s`, `Radius = 9.0 studs`, `Teleport = true`, `Interrupt = true`, `QiCost = 45`).
- **Reference beat:** `ref07` 2.8 to 4.0 s (1-frame cyan-white polarity burst, dark midnight-blue dome, twin deep-indigo wing ribbons, ground lightning, and radial dust) + `ref08` 1.2 to 1.5 s (ring wake along the `180 studs/s` bolt path).
- **Readability:** During `-0.40 s` startup, electric-blue arcs crawl along the glaive shaft with a faint sky-bolt lead line (`cone_telegraph`). On release, the bolt tears `65 studs` with 4 wind rings, then teleports the player into a `9.0 stud` dark-blue storm dome and ground lightning burst.
- **Layer table (times relative to launch `t = 0.00`, impact at `+travel` up to `0.36 s`; cross-referenced by 4.11; particle cap: 34):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.40 | `Kit.Gather` | `lightning_a`, `spark_streak` | `#13203A`, `#9FD0FF`, `#FFFFFF` | 3.5 storm coil on glaive (6 sparks) | 0.38 |
| 0.00 to +travel | `Kit.Lightning` + `Kit.Orb` (bolt wake) | `lightning_b`, `wind_ring`, `dash_cone` | `#FFFFFF` core, `#9FD0FF` rim, `#13203A` ink | 1.2 bolt + 4 rings (3.8) along flight | `travel` + 0.16 |
| At impact (`SpellPulse`) | `Kit.Flare` + `Kit.Pillar` (sky strike) | `impact_star_inked`, `lightning_c`, `energy_strip` | `#FFFFFF`, `#9FD0FF`, `#13203A` | 10.0 burst + 4.5 x 38 sky bolt | 0.18 |
| Impact +0.03 | `Kit.Vortex` (dark storm dome) + `Kit.Crescent` (twin wings) | `swirl_shell` (on a dome, sphere or sleeve mesh; `swirl_shell_card` on any card, Beam or billboard), `slash_crescent_core` | `#13203A` dome, `#252B30` wing arcs, `#9FD0FF` rim | 9.0 radius dome + 11.0 twin wings | 0.24 |
| Impact +0.06 | `Kit.Lightning` + `Kit.ToonSmoke` | `lightning_d`, `smoke_toon_4x4`, `spark_streak` | `#FFFFFF`, `#9FD0FF`, `#877151` | 4 ground arcs (6.0) + 12 dust + 12 sparks | 0.65 |

- **Screen and camera:** Everyday heavy weapon art (rule 12). World flash only (`PointLight` peak `0.10 s`, no full-screen wash). At impact: shake `0.38 studs` decaying over `0.18 s`.
- **Sound beats:** `-0.35 s` crackling high-voltage coil hum; `0.00 s` tearing thunder-dash whip; at impact, sharp vertical lightning clap, resonant glaive slam, and settling static crackles.
- **Client hook:** `SpellStartup`, `SpellRelease` (`position`, `destination`, `travel`), `SpellPulse` (`position`, `range`). All required fields exist.

---

### 3.13 Boss-Only Maul (IronBullMaul, Inventory Row 35)

- **Code location:** `WeaponExpansion.luau:65-75` (boss-only arm held exclusively by Horned Bulwark; outside player `WeaponKeys`). **Current quality:** Q2.
- **Move data:** L1 `Iron Hook` (`S=0.217 s`, `r=9.5`, `100 deg`), L2 `Shield Ram` (`S=0.167 s`, `r=7.0`, `36 deg`), L3 `Anvil Drop` (`S=0.317 s`, `r=10.0`, `24 deg`), Heavy `Ox-Yoke Crush` (`S=0.517 s`, `r=10.5`, `70 deg`, HA), Running `Rampart Rush` (`S=0.283 s`, `r=8.0`, `40 deg`), Art `Bell-Breaker` (`S=0.433 s`, `r=9.5`, `200 deg`, HA).
- **Reference beat:** `ref08` 0.0 to 0.5 s (small crack plate and dust on `Anvil Drop`, `Ox-Yoke Crush`, `Bell-Breaker`) + `ref01` 3.0 s (heavy bronze-ink crescent on sweeps). Kept smaller than Bull's signature `ColossalHammer` slam (`BOSSES.md` section 5.4).
- **Readability:** Bronze-ember sparks drag from the maul head during `Ox-Yoke Crush` (`0.517 s`) and `Bell-Breaker` (`0.433 s`), while `Shield Ram` and `Rampart Rush` project a flat bronze `dash_cone` in front of the tower shield.
- **Layer table (maul strikes at boss 1.7 scale; particle cap: 18):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 (L1, Heavy, Art) | `Kit.Crescent` | `slash_crescent_core`, `slash_crescent_inked` | `#252B30`, `#877151`, `#FFB066` | 9.5 to 10.5 radius, move `Arc` | 0.22 |
| 0.00 (L2, Running) | `Kit.Dash` + `Kit.ShockRing` | `dash_cone`, `shock_ring_inked` | `#252B30`, `#877151`, `#FFF3DC` | 7.0 to 8.0 shield ram burst | 0.18 |
| 0.00 (L3, Heavy, Art) | `Kit.GroundPlate` + `Kit.ToonSmoke` | `crack_decal`, `crack_decal_glow`, `smoke_toon_4x4` | `#252B30`, `#D18A56`, `#877151` | 8.0 crack + 8 dust + 10 forge embers | 0.85 |

- **Screen and camera:** Clean screen on L1 to L3; on Heavy/Art hit: shake `0.36 studs` over `0.16 s`.
- **Sound beats:** Heavy iron maul air groans, dull tower-shield iron thumps, and deep anvil-bell ring on `Bell-Breaker`.
- **Client hook:** `AsuraStrike` and `SanguineController.luau:48`. No missing fields.

---

### 3.14 Shared Combat Contact, Defense, and State Events (15 inventory rows)

#### 3.14.1 Guard / Block

- **Code location:** `CombatRules.luau:48`, `GameFeelController.luau:213-216`, `SanguineCombat.luau:38-45`. **Current quality:** Q2.
- **Move data:** Fires on blocked contact (`Blockstun = 0.18 s`, `CombatSettings.luau:165`).
- **Reference beat:** `ref01` 3.5 to 4.0 s (compact clash sparks with no bloom blowout). Fits frequent blocks without hiding the next incoming swing.
- **Readability:** Directional dull-bronze spark fan sprays away from the guard angle so both fighters see a block (dull bronze, compact) versus a deflect (bright sacred gold cross + ring).
- **Layer table (particle cap: 10):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Flare` (muted) | `impact_star_inked` | `#FFF3DC`, `#877151`, `#252B30` | 2.0 directional flash | 0.07 |
| 0.00 | `Kit.Sparks` | `spark_streak` | `#FFF3DC`, `#D18A56`, `#877151` | 0.4 to 1.0 (10 sparks) | 0.18 |

- **Screen and camera:** Clean screen (rule 12). Existing `CombatFeedback.luau:22`: impulse weight `0.10` (`< 0.15 studs`, decay `0.08 s`), no hitstop, no FOV punch.
- **Sound beats:** `0.00 s` flat heavy steel-on-steel dull clank (`BladeClash`).
- **Client hook:** `CombatRules` event `"Block"` in `GameFeelController.luau:213`. No missing fields.

#### 3.14.2 Deflect / Parry (`DeflectSpark`)

- **Code location:** `CombatRules.luau:47`, `GameFeelController.luau:208-212`, `CombatVfx.luau:33`, `SanguineCombat.luau:26-37`. **Current quality:** Q3 (best-built combat cue today).
- **Move data:** Deflect window `0.10 s` (floor `0.060 s`, `CombatSettings.luau:92-93`); attacker recoil `0.32 s`.
- **Reference beat:** `ref04` 15.5 to 16.2 s (crisp pinpoint starburst expanding into wide anamorphic flare) + `ref01` 2.7 s (1-frame ink-cored X-clash). Upgrades the current 20-beam ring + red/blue Sanguine lines into one unified sacred-gold and ink parry cross.
- **Readability:** Instant crisp gold-and-ink X-flare and narrow horizontal glint separate a perfect deflect from a normal block across the whole arena, even in daylight or greyscale.
- **Layer table (particle cap: 22):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.CrossFlash` | `slash_line_core`, `slash_line_glow`, `lens_streak` | `#252B30` ink core, `#FFD27A` gold rim, `#FFFBEA` centre | 5.2 X-clash + 7.0 horizontal flare | 0.08 |
| 0.00 | `Kit.ShockRing` | `shock_ring_inked`, `wind_arcs` | `#FFFBEA`, `#FFD27A`, `#252B30` | 1.2 to 4.5 tight parry ring | 0.18 |
| +0.01 | `Kit.Sparks` | `spark_streak`, `cross_star_inked` | `#FFFBEA`, `#FFD27A`, `#FFB066` | 0.5 to 1.6 (18 sparks + 4 star glints) | 0.24 |

- **Screen and camera:** World flash only (`PointLight` peak `0.07 s`, no screen wash per rule 12). Keeps existing `CombatFeedback.luau:13,24,35`: `0.05 s` hitstop, shake `0.25 studs` over `0.12 s`. Remove `FOV_PUNCH` on ordinary deflects or cap to `+1.0 deg` only on perilous deflects so fast 4-hit parry strings stay steady.
- **Sound beats:** `0.00 s` bright ringing temple-steel clang (`Deflect`) layered with tight sub-bass punch (`ParryBass`).
- **Client hook:** `CombatRules` event `"DeflectSpark"` in `GameFeelController.luau:208`. No missing fields.

#### 3.14.3 Guard Break

- **Code location:** `CombatRules.luau:49`, `GameFeelController.luau:213-218`, `CombatFeedback.luau:14,25,32`. **Current quality:** Q2.
- **Move data:** Defender stunned for `1.40 s` (`CombatSettings.luau:157`).
- **Reference beat:** `ref04` 0.8 to 1.4 s (outward shattering bronze-ink splinters) + `ref01` 2.7 s (sharp break flash).
- **Readability:** Shattering cracked ring and flying bronze-ink shards immediately show that the defender's guard snapped open for `1.40 s`.
- **Layer table (particle cap: 24):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Flare` + `Kit.ShockRing` | `diamond_burst_inked`, `shock_ring_broken` | `#FFF3DC`, `#FFB066`, `#252B30` | 5.0 burst + broken 6.0 ring | 0.20 |
| +0.01 | `Kit.Shards` + `Kit.Sparks` | `shard_a_inked`, `spark_streak` | `#252B30`, `#877151`, `#FFB066` | 8 bronze-ink splinters + 16 sparks | 0.34 |

- **Screen and camera:** Keeps `CombatFeedback.luau:14,25`: `0.06 s` hitstop, shake `0.38 studs` over `0.18 s` (trimmed from `0.50` to obey rule 12; drop `FOV +3` to keep non-finisher breaks clean).
- **Sound beats:** `0.00 s` sharp snapping metal shatter and dull hollow wood-crack stagger.
- **Client hook:** `CombatRules` event `"GuardBreak"` in `GameFeelController.luau:213`. No missing fields.

#### 3.14.4 Posture / Stance Break

- **Code location:** `CombatRules.luau:53,675-681`, `GameFeelController.luau:213-218`, `CombatFeedback.luau:15,26,33`. **Current quality:** Q2 (no shatter, no stagger glow).
- **Move data:** Victim enters `StanceBroken` for `2.50 s` (`CombatSettings.luau:158`), opening the Deathblow window (`5.0 stud` range).
- **Reference beat:** `ref04` 15.5 to 16.0 s (high-contrast starburst shatter) + `ref08` 0.1 s (crisp floor seal cracking open).
- **Readability:** Crucial gameplay cue. At `0.00 s`, a crimson-and-gold seal shatters across the victim's chest, followed by a steady crimson-gold deathblow mark pulsing over the torso for the `2.50 s` open window (see 3.14.12).
- **Layer table (particle cap: 28):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.CrossFlash` + `Kit.Flare` | `impact_star_inked`, `lens_streak` | `#1A0B0E` ink, `#FFD27A` gold, `#FF3B4E` rim | 7.5 starburst + 9.0 horizontal flare | 0.14 |
| 0.00 | `Kit.ShockRing` | `shock_ring_broken`, `seal_decal_inked` | `#FFD27A`, `#FF3B4E`, `#252B30` | 2.0 to 7.0 fracturing ring | 0.26 |
| +0.02 | `Kit.Shards` + `Kit.Sparks` | `shard_a_inked`, `shard_b_inked`, `spark_streak` | `#252B30`, `#FFD27A`, `#FF3B4E` | 10 seal shards + 18 sparks | 0.42 |

- **Screen and camera:** Major combat break (near-finisher). Keeps `0.07 s` hitstop, shake `0.45 studs` over `0.22 s`, brief `-3 deg` FOV focus pull on the breaker (`CombatFeedback.luau:33`). World flash only (save full-screen impact frame for the Deathblow itself).
- **Sound beats:** `0.00 s` deep cracking bronze seal break + low temple bell ring signaling the Deathblow opening.
- **Client hook:** `CombatRules` event `"StanceBreak"` in `GameFeelController.luau:213`. No missing fields.

#### 3.14.5 Hit (Flesh and Blunt/Stone)

- **Code location:** `CombatRules.luau:50`, `GameFeelController.luau:220-235`, `CombatVfx.luau:82-108,137-140`, `SanguineCombat.luau:38-45`. **Current quality:** Q2.
- **Move data:** Fires on every clean hit; hitstun `0.28 s` (light) or `0.48 s` (heavy).
- **Reference beat:** `ref01` 3.5 to 4.0 s (tight directional hit burst with dark ink droplets). Seen constantly, so kept small, directional, and cheap.
- **Readability:** Blade hits spray dark crimson droplets (`LightEmission = 0`) and leave a brief ground stain (`CombatSurfaces.stain`); blunt/unarmed/stone hits pop warm dust-ember sparks instead of blood.
- **Layer table (per hit; particle cap: 12 on light hit, 18 on heavy hit):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Flare` (tiny contact pop) | `impact_star_inked` | `#FFE3E6` (blade) or `#FFF3DC` (blunt), `#252B30` | 1.6 (light) or 2.6 (heavy) | 0.06 |
| 0.00 | `Kit.Sparks` | `blood_drop` or `spark_streak` (blunt) | `#9E4041`, `#1A0B0E` (flesh); `#D18A56`, `#877151` (blunt) | 0.35 to 0.9 (10 light / 16 heavy) | 0.22 |
| +0.02 (blade only) | `Kit.GroundPlate` | `ink_splash` | `#1A0B0E`, `#9E4041` | 2.0 ground stain (existing `CombatSurfaces`) | 2.40 |

- **Screen and camera:** Clean screen (rule 12). Keeps `0.04 s` hitstop and light `0.18` impulse (`< 0.2 studs`, decay `0.10 s`). No `PointLight` (preserving `CombatVfx.luau:105` anti-strobe rule).
- **Sound beats:** `0.00 s` dry flesh slice (`Flesh`) or blunt body thump (`GithubLightImpact` / `HeavyImpactArmour`).
- **Client hook:** `CombatRules` event `"Hit"` in `GameFeelController.luau:219`. No missing fields.

#### 3.14.6 Counter Hit

- **Code location:** `CombatRules.luau:51`, `GameFeelController.luau:219-235`, `CombatFeedback.luau:12,23,31`. **Current quality:** Q2.
- **Move data:** `1.25x` damage and posture (`CombatSettings.luau:180-183`), triggered on interrupting startup or punishing a dodged-open recovery.
- **Reference beat:** `ref01` 2.7 s (sharp 1-frame ink-cored slash line) + `ref04` 15.9 s (tight gold-crimson glint). Clearly stronger than a regular hit without hijacking the screen.
- **Readability:** A sharp sacred-gold and ink diagonal flash crosses the blood/blunt burst so both players immediately see why the blow dealt 1.25x damage.
- **Layer table (particle cap: 20):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.CrossFlash` | `slash_line_core`, `slash_line_glow`, `impact_star_inked` | `#252B30` core, `#FFD27A` gold rim, `#FFFBEA` centre | 4.8 diagonal flash | 0.08 |
| 0.00 | `Kit.ShockRing` | `shock_ring_broken` | `#FFD27A`, `#FF3B4E` | 1.0 to 3.8 | 0.16 |
| +0.01 | `Kit.Sparks` | `spark_streak`, `blood_drop` | `#FFD27A`, `#9E4041`, `#1A0B0E` | 10 gold sparks + 10 droplets | 0.26 |

- **Screen and camera:** Keeps `CombatFeedback.luau:12,23`: `0.07 s` hitstop, shake `0.36 studs` over `0.16 s` (trim FOV punch from `+2.5` to `0` or `+1.5 deg` max to stay clean under rule 12). World flash only.
- **Sound beats:** `0.00 s` crisp heavy impact layered with a sharp high metallic sting.
- **Client hook:** `CombatRules` event `"CounterHit"` in `GameFeelController.luau:219`. No missing fields.

#### 3.14.7 Armored (Hyper Armour Absorbed)

- **Code location:** `CombatRules.luau:52`, `GameFeelController.luau:226-228`, `SanguineCombat.luau:38-45`. **Current quality:** Q2.
- **Move data:** Victim took damage without hitstun due to `HyperArmor` or `Poise` (`CombatSettings.luau:214-219`).
- **Reference beat:** `ref01` 0.7 s (tight compression flash) + `ref04` 0.8 s (hard metallic sheen sparks).
- **Readability:** An opaque bronze-iron shell ripple flashes across the victim's torso with heavy grey-bronze ricochet sparks, making it obvious why the target did not flinch.
- **Layer table (particle cap: 16):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.ShockRing` (flat plate ripple) | `shock_ring_inked`, `impact_star_inked` | `#252B30`, `#877151`, `#B7C6CA` | 2.6 tight metallic flash | 0.14 |
| 0.00 | `Kit.Sparks` | `spark_streak`, `shard_c_inked` | `#FFF3DC`, `#877151`, `#252B30` | 12 ricochet sparks + 4 iron flecks | 0.22 |

- **Screen and camera:** Clean screen (rule 12). Keeps `0.04 s` hitstop and light `0.12` impulse (`< 0.15 studs`).
- **Sound beats:** `0.00 s` dull iron-plate clang (`HeavyImpactArmour`) with no flesh flinch sound.
- **Client hook:** `CombatRules` event `"Armored"` in `GameFeelController.luau:226`. No missing fields.

#### 3.14.8 Deathblow / Execution

- **Code location:** `CombatRules.luau:54`, `CharacterService.luau:1095-1103`, `GameFeelController.luau:223`, `CombatFeedback.luau:16,27,34`. **Current quality:** Q2 (no finisher flash, no ImpactFrame).
- **Move data:** Attacker locked `1.10 s`, victim locked `1.60 s` (`CombatSettings.luau:167-168`), deals `60%` max HP (min 30) and clears posture.
- **Reference beat:** `ref04` 15.5 to 16.5 s (1-frame stark ink starburst into wide horizontal anamorphic flare and orbiting ink shards) + `ref01` 2.7 s (black-cored X-cut). Rule 6 spectacle beat: allowed to use impact frame, speed lines, FOV punch, and hitstop.
- **Readability:** Triggered on a `StanceBroken` foe within `5.0 studs`. The execution contact lands a 2-frame sumi-ink impact cut so the finish reads as a decisive climax.
- **Layer table (times relative to execution strike contact `t = 0.00`; particle cap: 36):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Flash` + `Kit.SpeedLines` | `speedlines_radial`, `halftone` | `#252B30` ink on `#FFE3E6` / `#FF3B4E` (2 frames, attacker/victim clients only) | full screen | 0.05 |
| 0.00 | `Kit.CrossFlash` | `slash_line_core`, `slash_line_glow`, `lens_streak` | `#1A0B0E` core, `#FF3B4E` rim, `#FFE3E6` flare | 14.0 X-cut + 18.0 horizontal flare | 0.12 |
| +0.04 | `Kit.Flare` + `Kit.ShockRing` | `impact_star_inked`, `shock_ring_broken` | `#FFE3E6`, `#FF3B4E`, `#1A0B0E` | 9.0 starburst + 10.0 ring | 0.28 |
| +0.05 | `Kit.Shards` + `Kit.Sparks` + `Kit.Drift` | `shard_a_inked`, `blood_drop`, `lotus_petal_4x4` | `#1A0B0E`, `#9E4041`, `#FF3B4E` | 10 ink shards + 14 droplets + 12 crimson petals | 0.70 |
| +0.06 | `Kit.GroundPlate` | `ink_splash`, `crack_decal` | `#1A0B0E`, `#9E4041` | 6.5 floor slash mark | 2.20 |

- **Screen and camera:** Finisher spectacle (rule 6, attacker and victim clients only; bystanders see world VFX only). Keeps `0.08 s` hitstop and `-8 deg` FOV punch (`CombatFeedback.luau:16,34`), shake `0.75 studs` decaying over `0.30 s`, plus 2-frame `ImpactFrame` ink cut (off in reduced-flash mode).
- **Sound beats:** `-0.04 s` vacuum drop to silence; `0.00 s` deep visceral execution cleave and bronze bell strike (`Deathblow`); `+0.18 s` wet ash and petal wind tail.
- **Client hook:** `CombatRules` event `"Deathblow"` in `GameFeelController.luau:223`. `CombatRules` fires `"Deathblow"` at execution start (`t = 0.00`), whereas `Fighter_Deathblow*` clips land the strike mid-clip; if animations delay the lethal thrust, add `contactDelay` or align the impact frame to the clip's contact marker.

#### 3.14.9 Signature Finisher

- **Code location:** `CharacterService.luau:1096` (`SignatureFinisher` cue), `MasteryEffects.luau:13-31`. **Current quality:** Q2 (24 gold neon bars flung to 17 studs).
- **Move data:** Fires alongside `Deathblow` when the attacker has Mastery V (`f.SignatureFinisher == true`), `BossShot` camera for `1.10 s`.
- **Reference beat:** `ref04` 11.6 to 14.2 s (1-frame black-on-white sacred ink cut into gold pillar/vortex burst and 4-point star glints) + `ref09` 12.2 to 12.3 s (wheel-spoked shockwave ring). Replaces the 24 neon rectangles with a sacred-gold and sumi-ink masterwork finish.
- **Readability:** Unmistakable gold-and-ink temple seal burst celebrating a Mastery V execution.
- **Layer table (replaces the 24 neon bars in `MasteryEffects.luau:23-30`; particle cap: 40):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Flash` + `Kit.SpeedLines` | `speedlines_radial`, `halftone` | `#252B30` ink on `#FFFBEA` sacred gold (2 frames, caster client) | full screen | 0.06 |
| 0.00 | `Kit.CrossFlash` + `Kit.Flare` | `slash_line_core`, `lens_streak`, `impact_star_inked` | `#252B30`, `#FFD27A`, `#FFFBEA` | 18.0 X-cut + 22.0 horizontal flare | 0.16 |
| +0.05 | `Kit.GroundPlate` + `Kit.ShockRing` | `seal_decal_inked`, `shock_ring_inked` | `#252B30`, `#877151`, `#FFD27A` | 16.0 ground lotus seal + 17.0 spoked ring | 1.10 / 0.45 |
| +0.06 | `Kit.Pillar` (brief gold column) | `energy_strip`, `bead_chain` | `#FFFBEA` core, `#FFD27A` sheath, `#252B30` ink ribs | 6.0 diameter x 32 height | 0.55 |
| +0.08 | `Kit.Drift` + `Kit.Sparks` | `lotus_petal_4x4`, `talisman_4x4`, `cross_star_inked` | `#FFD27A`, `#FFFBEA`, `#877151` | 16 gold petals + 12 talismans + 12 star glints | 1.10 |

- **Screen and camera:** Signature finisher spectacle (rule 6). Keeps `MasteryEffects.luau:18` `BossShot(d.target, 1.1, true)`, `0.08 s` hitstop, 2-frame ink-gold impact cut (off in reduced-flash), FOV `-8 deg` punch, shake `0.85 studs` decaying over `0.34 s`.
- **Sound beats:** `-0.04 s` dead silence cut; `0.00 s` deep resonant monastery bell boom + sword harmonic chord; `+0.25 s` shimmering golden chime tail.
- **Client hook:** `SignatureFinisher` cue `{ target, weapon, position }` in `MasteryEffects.luau:13`. All fields exist; `weapon` lets the finisher tint the inner cross-slash edge to the weapon's kit colour.

#### 3.14.10 Whiff

- **Code location:** `CombatRules.luau:816`, `GameFeelController.luau:203-207`, unused `CombatVfx.luau:64` (`arc`). **Current quality:** Q0 (whoosh sound only).
- **Move data:** Fires when `Active` ends with `next(f.HitRegistry) == nil` (no hit, block, or deflect).
- **Reference beat:** `ref01` 1.7 to 2.0 s (non-emissive neutral wind trail, zero glow). Subtle air dissipation at the tip of the missed arc so a whiff reads cleanly as an empty air cut.
- **Readability:** Faint non-emissive pale air curl (`LightEmission = 0`) drifts off the blade's outer reach (`CombatVfx.arc` concept rebuilt as a soft wind wisp). Never bright enough to read as a hit.
- **Layer table (particle cap: 4):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 (at active end) | `Kit.Dash` (faint tip curl) | `wind_arcs`, `smoke_wisp_4x4` | `#B7C6CA` (LightEmission 0, 0.65 transparency) | 1.8 to 3.0 air curl (4 particles) | 0.22 |

- **Screen and camera:** None.
- **Sound beats:** Existing `GithubWhooshLight` or `GithubWhooshHeavy` (`GameFeelController.luau:207`).
- **Client hook:** `CombatRules` event `"Whiff"` in `GameFeelController.luau:203`. No missing fields.

#### 3.14.11 Hit Reactions (Light / Heavy, 4 Directions)

- **Code location:** `FighterAnimations.luau:630` (`Hitstun` clips), `CombatSettings.luau:159-160` (`HitstunLight = 0.28 s`, `HitstunHeavy = 0.48 s`). **Current quality:** Q0 (animation only).
- **Move data:** Plays on the struck body during `Hitstun`.
- **Reference beat:** `ref01` 2.4 s (ground heel-skid dust on knockback) + `ref01` 3.1 s (short ink recoil wisps). Cheap and strictly at the victim's feet/shoulders so camera view stays clear.
- **Readability:** A quick rear foot-skid puff and 1-frame torso knockback dust show stagger weight without obscuring the victim's recovery or guard-cancel window (`0.10 s` on light hitstun).
- **Layer table (particle cap: 4 on light hitstun, 8 on heavy hitstun):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.ToonSmoke` (foot skid) | `smoke_toon_4x4` | `#877151`, `#252B30` | 1.4 (light, 4 puffs) or 2.4 (heavy, 6 puffs) | 0.24 / 0.36 |
| 0.00 (heavy hitstun only) | `Kit.Dash` (knockback air arc) | `wind_arcs` | `#B7C6CA` (LightEmission 0) | 2.6 shoulder push (2 arcs) | 0.16 |

- **Screen and camera:** None beyond the triggering hit event.
- **Sound beats:** Short cloth-snap and gravel foot slide on heavy knockback (`0.00 s`).
- **Client hook:** `Hit` / `CounterHit` events or `Snapshot.State == "Hitstun"` in `FighterAnimations.luau:630`. **Missing client data:** `Snapshot` does not flag whether the current `Hitstun` is light (`0.28 s`) or heavy (`0.48 s`) directly, so derive from `StateEnd - StateStart >= 0.38` or pass `heavy = true` on the `Hit` event.

#### 3.14.12 Staggered / Stunned (`StanceBroken`)

- **Code location:** `CombatRules.luau:679` (`StanceBroken`, duration `2.50 s`), `FighterAnimations.luau`. **Current quality:** Q0 (animation only).
- **Move data:** Victim kneels/reels for `2.50 s` (`CombatSettings.luau:158`), vulnerable to Deathblow within `5.0 studs`.
- **Reference beat:** `ref04` 14.5 to 15.4 s (steady focal glint on the open chest) + `ref08` 1.9 s (drifting graphic star motes).
- **Readability:** A crisp crimson-gold 4-point target glint (`flare4` + broken ring) hovers over the victim's sternum for the full `2.50 s` `StanceBroken` state, pulsing faster in the last `0.6 s` so the attacker knows when the Deathblow window is closing.
- **Layer table (looping over `2.50 s`; live particle cap: 8):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 to +2.50 | `Kit.Flare` (chest open mark) | `flare4`, `shock_ring_broken` | `#FFE3E6` core, `#FF3B4E` rim, `#FFD27A` ring | 2.0 pulsing chest mark | 2.50 (stops early on Deathblow) |
| 0.00 to +2.50 | `Kit.Sparks` (stagger motes) | `cross_star_inked`, `smoke_wisp_4x4` | `#FFD27A`, `#252B30` | 0.4 drifting motes (rate 4/s, cap 8) | 2.50 |

- **Screen and camera:** None (the break event itself carried the hitstop/shake).
- **Sound beats:** Soft low pulsing heartbeat hum while `StanceBroken` holds, stopping cleanly on Deathblow or recovery.
- **Client hook:** `Snapshot.State == "StanceBroken"` (replicated on all nearby actors). No missing fields.

#### 3.14.13 Player Death (KO)

- **Code location:** `CombatRules.luau:835,1636` (`KO` event), `SanguineDispatch.luau:15` (clears Sanguine), `InterfaceController.luau:1270` (`DeathNote`). **Current quality:** Q0.
- **Move data:** Player enters `KO`, respawn delay `3.50 s` (`CombatSettings.luau:222`).
- **Reference beat:** `ref09` 13.4 to 14.3 s (quiet drifting petals and fading dark wisps) + `ref01` 3.1 s (sumi-ink dispersion puffs). Somber and readable without blinding nearby teammates.
- **Readability:** Sumi-ink ash and wilting crimson-jade petals rise from the fallen player as their Qi drains away, letting allies see a teammate fell from across an arena.
- **Layer table (particle cap: 24):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.ShockRing` | `shock_ring_broken` | `#252B30`, `#9E4041` | 1.5 to 5.5 fading ring | 0.45 |
| +0.05 | `Kit.ToonSmoke` + `Kit.Drift` | `smoke_wisp_4x4`, `lotus_petal_4x4`, `ink_wisp` | `#252B30`, `#9E4041`, `#668B7F` | 10 rising ink wisps + 14 falling petals | 1.60 |

- **Screen and camera:** On the fallen player's client only: brief slow desaturation (`Saturation -> -0.65` over `0.45 s` via `ImpactFrame` mood tier, respecting `EffectsPreference`), existing `CombatFeedback.luau:28` impulse `0.6` (`0.40 studs` decay `0.25 s`). No flash frame.
- **Sound beats:** `0.00 s` heavy body fall and dull muted bronze gong resonance; `+0.20 s` hollow wind exhale.
- **Client hook:** `CombatRules` event `"KO"` (`target == entity.Id`). No missing fields.

#### 3.14.14 Feint (Player)

- **Code location:** `CombatRules.luau:59,1027`, `CombatCallouts.luau:94`. **Current quality:** Q0.
- **Move data:** Cancels a `Heavy` or `WeaponArt` within `0.15 s` of startup (`CombatSettings.luau:187`), spends `4.0` stamina, returns to `Idle`.
- **Reference beat:** `ref01` 1.7 to 1.9 s (neutral dry air puff with zero glow). Must clearly signal "cancelled" rather than "attacking".
- **Readability:** Cancels any active heavy/art windup gather immediately and pops a small dry `2.2 stud` neutral smoke puff and braking foot dust so opponents can read the feint by silhouette and motion.
- **Layer table (particle cap: 6):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.ToonSmoke` + `Kit.Dash` | `smoke_wisp_4x4`, `wind_arcs` | `#B7C6CA`, `#877151` (LightEmission 0) | 2.2 brake puff (4 wisps + 2 air curls) | 0.22 |

- **Screen and camera:** None.
- **Sound beats:** `0.00 s` crisp cloth snap and abrupt metallic check-stop (no whoosh tail).
- **Client hook:** `CombatRules` event `"Feint"` (`CombatCallouts.luau:94` already sees it; `GameFeelController.luau` currently ignores it and needs a handler). No missing fields.

#### 3.14.15 Rally (Regain HP)

- **Code location:** `CombatRules.luau:55,745-755` (`Rally` event, `Value = restored`). **Current quality:** Q0.
- **Move data:** Fires when striking back within `3.0 s` of taking recoverable damage (`CombatSettings.luau:60-66`), returning up to `85%` of damage dealt into `ActiveHP`.
- **Reference beat:** `ref06` 0.2 s (brief inward spirit flare on the fighter's chest) + `ref04` 14.0 s (tiny crisp rising glints).
- **Readability:** A tight `2.2 stud` crimson-to-jade pulse flashes on the attacker's chest with 6 rising warm motes, showing Blood Rally recovery in the world without cluttering combat.
- **Layer table (particle cap: 8):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.ShockRing` (inward chest pulse) | `shock_ring_broken` | `#FF3B4E` -> `#5FE0B9`, `#FFE3E6` | 2.6 shrinking to 0.8 on torso | 0.22 |
| +0.02 | `Kit.Sparks` | `cross_star_inked`, `spark_streak` | `#5FE0B9`, `#FF3B4E` | 0.35 rising motes (8 particles) | 0.36 |

- **Screen and camera:** None.
- **Sound beats:** `0.00 s` quiet sharp inhaled chime (`0.15 s`) layered softly behind the strike impact.
- **Client hook:** `CombatRules` event `"Rally"` (`Source = attackerId`, `Value = restored`). Neither `GameFeelController.luau` nor `CombatCallouts.luau` handles `"Rally"` today; hook `"Rally"` in `GameFeelController`. No missing fields.

---

## 4. Player Abilities: Spells, Qi, Buffs, and Heals (20 inventory rows)

All spells route through `SpellController.luau:72` (`SkillShowcase` for `CelestialSupernova`, `BlazingSunAwakening`, and `SutraOfMending`; `SpellVfx.luau:71` for all other spells). Discipline palettes follow `VFX_STANDARD.md` section 2: `CelestialThunder` uses Storm and Frost (`#13203A`, `#B7C6CA`, `#9FD0FF`, `#FFFFFF`); `CrimsonFlame` uses Ember and Bronze plus Asura Crimson (`#252B30`, `#D18A56`, `#FFB066`, `#FF3B4E`, `#FFF3DC`); `AbyssalVoid` uses Sumi Ink and Asura Crimson (`#1A0B0E`, `#252B30`, `#9E4041`, `#FF3B4E`, `#FFE3E6`); `SpiritTalismans` uses Jade Qi and Sacred Gold (`#252B30`, `#668B7F`, `#5FE0B9`, `#FFD27A`, `#EFFFF8`). Quick-cast Catalysts multiply startup by `0.75` (never under `0.083 s`, `SpellSchema.luau:72`), so windup layers scale to `d.release - cue.Time`.

### 4.1 Thunderclap Palm (Cone)

- **Code location:** `SpellSchema.luau:17`, `SpellVfx.luau:79-101,141,152`. **Current quality:** Q2 (generic startup + release ring + hit ring).
- **Move data:** `CelestialThunder`, startup `0.083 s` (quick `0.083 s`), active `0.067 s`, recovery `0.283 s`, range `8.0 studs`, arc `65 deg`, `Interrupt = true`, `QiCost = 18`, cooldown `6 s`.
- **Reference beat:** `ref03` 2.5 to 2.7 s (1-frame hollow diamond shock burst and upright sonic ring, scaled down to an `8 stud` close cone) + `ref07` 3.4 s (short electric-blue arcs). Fits a fast 5-frame interrupt palm blast.
- **Readability:** Very fast `0.083 s` startup: a sharp white-blue spark snaps between the palms (`-0.08 s`), followed at `0.00 s` by an `8.0 stud`, `65 deg` cone of jagged lightning needles and a crisp upright shock ring.
- **Layer table (particle cap: 20):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.08 | `Kit.Flare` | `flare4` | `#FFFFFF`, `#9FD0FF`, `#13203A` | 2.0 palm spark | 0.08 |
| 0.00 | `Kit.Flare` + `Kit.ShockRing` | `diamond_burst_inked`, `shock_ring_inked` | `#FFFFFF`, `#9FD0FF`, `#13203A` | 4.5 hollow diamond + 2.0 to 7.5 forward ring | 0.14 |
| 0.00 | `Kit.Lightning` (3 cone bolts) | `lightning_a`, `lightning_b` | `#FFFFFF`, `#9FD0FF`, `#13203A` | 0.45 width, 8.0 length inside 65 deg fan | 0.14 |
| +0.02 | `Kit.Sparks` + `Kit.ToonSmoke` | `spark_streak`, `smoke_toon_4x4` | `#FFFFFF`, `#9FD0FF`, `#877151` | 12 sparks + 4 floor push dust | 0.28 |

- **Screen and camera:** Everyday ability (rule 12). World flash only (`PointLight` peak `0.08 s`). On hit: shake `0.28 studs` over `0.13 s`.
- **Sound beats:** `-0.08 s` crisp static snap; `0.00 s` sharp palm thunderclap and brief electric crackle.
- **Client hook:** `SpellStartup`, `SpellRelease`, `SpellPulse` (`position`, `direction`, `range`), `SpellHit`. All required fields exist.

### 4.2 Heavenly Lightning Spear (Line)

- **Code location:** `SpellSchema.luau:19`, `SpellVfx.luau:45-54,100-102`. **Current quality:** Q3 (thunder-textured beam with head trail).
- **Move data:** `CelestialThunder`, startup `0.500 s` (quick `0.375 s`), active `0.067 s`, recovery `0.283 s`, range `80 studs`, `Speed = 160 studs/s` (travel up to `0.50 s`), radius `2.0 studs`, `Pierces = true`, `QiCost = 28`, cooldown `6 s`.
- **Reference beat:** `ref04` 2.8 to 4.9 s (vertical seal ring opening to fire a dark-core spear through blue speed beams) + `ref08` 1.1 to 1.5 s (concentric `wind_ring` wake along the `160 studs/s` path). Code startup (`0.500 s`) is shorter than `ref04` (`1.3 s`), so the hand seal opens rapidly over `0.50 s`.
- **Readability:** At `-0.50 s`, a vertical storm-bronze seal ring (`seal_decal_inked`, `4.0 studs`) opens beside the caster's hand while a dark-cored lightning spear forms (`-0.35 s`) along the aim vector, giving opponents a clear line read before release.
- **Layer table (times relative to launch `t = 0.00`, travel up to `0.50 s`; particle cap: 28):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.50 | `Kit.Gather` | `seal_decal_inked`, `lightning_a`, `spark_streak` | `#13203A`, `#9FD0FF`, `#FFFFFF` | 4.0 vertical launch seal + 8 sparks | 0.50 |
| 0.00 | `Kit.Flare` (muzzle) | `impact_star_inked`, `lens_streak` | `#FFFFFF`, `#9FD0FF`, `#13203A` | 5.5 launch flash | 0.09 |
| 0.00 to +travel | `Kit.Lightning` + `Kit.Orb` (spear + wake) | `needle_strip_inked`, `lightning_c`, `wind_ring` | `#13203A` core, `#FFFFFF` spine, `#9FD0FF` rim | 1.1 spear + 6 rings (3.2 to 5.5 every 0.07 s) | `travel` + 0.25 |
| On `SpellHit` | `Kit.Flare` + `Kit.Sparks` | `diamond_burst_inked`, `spark_streak` | `#FFFFFF`, `#9FD0FF`, `#13203A` | 4.2 pierce flash + 10 sparks | 0.22 |

- **Screen and camera:** Everyday ability (rule 12). World flash only. On launch: caster recoil `0.24 studs` over `0.12 s`. On hit: `0.32 studs` over `0.15 s`.
- **Sound beats:** `-0.45 s` rising high-voltage spear whine; `0.00 s` sharp supersonic thunder snap and whistling flight tail; on hit, crackling arc pierce.
- **Client hook:** `SpellStartup`, `SpellRelease` (`position`, `destination`, `direction`, `travel`), `SpellHit`. **Missing client data:** `SpellStartup` does not carry initial `direction` (aim yaw), so the vertical launch seal reads `entity.Root.CFrame.LookVector` during startup.

### 4.3 Dragon's Maw (Cone, Burn x3)

- **Code location:** `SpellSchema.luau:21`, `SpellVfx.luau:100-101,141` (generic rings per pulse, no flame). **Current quality:** Q2.
- **Move data:** `CrimsonFlame`, startup `0.217 s` (quick `0.163 s`), active `0.350 s`, recovery `0.283 s`, range `20 studs`, arc `65 deg`, 3 pulses every `0.22 s` (`0.00, +0.22, +0.44 s`), `Burn = 1` per hit, `QiCost = 24`.
- **Reference beat:** `ref07` 1.7 to 2.4 s (roaring stylized flame ribbons with dark ink wisps inside) + `ref03` 2.6 to 3.2 s (ink-crested cone wave and floor scorch). Adapted to three rhythmic flame-breath surges across `0.66 s`.
- **Readability:** At `-0.22 s`, ember sparks pull toward the caster's hands (`2.8 studs`) as a faint `20 stud`, `65 deg` ember floor rim (`cone_telegraph`) sketches the cone; three distinct flame waves then wash forward over `0.66 s`.
- **Layer table (3 staggered flame surges; particle cap: 30):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.22 | `Kit.Gather` + `Kit.BrushTelegraph` | `spark_streak`, `cone_telegraph` | `#252B30`, `#D18A56`, `#FFB066` | 2.6 hand gather + faint 20 x 65 deg cone | 0.22 |
| 0.00, +0.22, +0.44 | `Kit.Crescent` (flame surge wave) | `flame_sheet_inked`, `flame_strip`, `smoke_toon_4x4` | `#FFF3DC` core, `#FFB066` mid, `#FF3B4E` rim, `#252B30` ink edge | 6.0 to 20.0 cone wave (3 pulses) | 0.30 each |
| +0.04 to +0.70 | `Kit.Sparks` + `Kit.ToonSmoke` | `spark_streak`, `ink_wisp`, `smoke_wisp_4x4` | `#FFB066`, `#FF3B4E`, `#252B30` | 14 embers + 8 rising soot wisps | 0.55 |
| +0.10 | `Kit.GroundPlate` | `scorch_trench`, `scorch_trench_glow` | `#252B30`, `#D18A56` | 18.0 fan scorch cooling out | 1.60 |

- **Screen and camera:** Everyday ability (rule 12). World flash only. On each pulse near caster: subtle `0.16 stud` rumble (`0.10 s`).
- **Sound beats:** `-0.20 s` dry furnace intake; `0.00, +0.22, +0.44 s` three roaring dragon-flame blasts over crackling char hiss.
- **Client hook:** `SpellStartup`, `SpellRelease`, `SpellPulse` (`position`, `direction`, `range`), `SpellHit`. Burn status replication gap is tracked under 6.12.

### 4.4 Ember Cataclysm (Pillars x3)

- **Code location:** `SpellSchema.luau:23`, `SpellVfx.luau:148-151` (fading neon block 12 studs high + rings). **Current quality:** Q2.
- **Move data:** `CrimsonFlame`, startup `0.433 s` (quick `0.325 s`), active `0.067 s`, recovery `0.283 s`, range `45 studs`, pillar radius `5.0 studs`, 3 pulses staggered by `0.60 s` (`SpellEffects.luau:92` fires pillars at `+0.60, +1.20, +1.80 s` after release), `Burn = 1`, `QiCost = 40`, cooldown `12 s`.
- **Reference beat:** `ref02` 10.4 to 11.4 s (narrow floor ignition before streaked pillar eruption) + `ref06` 8.8 to 9.4 s (jagged vertical flame curtains and dark ash flakes) scaled down to `5.0 stud` player pillars.
- **Readability:** Each of the three pillars stamps its `5.0 stud` `seal_decal_inked` on the floor before eruption (`0.60 s` lead on pillar 1, `0.60 s` between pillars) so targets read the pillar footprint cleanly by geometry.
- **Layer table (per pillar, times relative to each pillar's `SpellPulse` eruption `t = 0.00`; particle cap: 26 per pillar):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.45 (warning, see hook) | `Kit.BrushTelegraph` | `seal_decal_inked`, `crack_decal_glow` | `#252B30`, `#D18A56`, `#FFB066` | 5.0 radius closing seal | 0.45 |
| 0.00 | `Kit.Pillar` | `flame_sheet_inked`, `energy_strip`, `flame_strip` | `#FFF3DC` core, `#FFB066` body, `#FF3B4E` rim, `#252B30` ink outline | 5.0 diameter x 22 height | 0.55 |
| 0.00 | `Kit.ShockRing` + `Kit.GroundPlate` | `shock_ring_broken`, `crack_decal`, `crack_decal_glow` | `#FFF3DC`, `#FFB066`, `#252B30` | 6.5 base splash ring + 6.0 cracked floor | 0.30 / 1.40 |
| +0.04 | `Kit.Sparks` + `Kit.ToonSmoke` | `spark_streak`, `smoke_toon_4x4`, `ink_wisp` | `#FFB066`, `#FF3B4E`, `#252B30` | 14 rising embers + 8 base dust + 4 ink wisps | 0.65 |

- **Screen and camera:** Everyday ability (rule 12). World flash only. On each pillar eruption within 25 studs: shake `0.26 studs` decaying over `0.14 s`.
- **Sound beats:** `-0.40 s` low subterranean rumble; `0.00 s` sharp furnace column burst and tumbling ember hiss (repeated three times `0.60 s` apart).
- **Client hook:** `SpellStartup`, `SpellRelease`, `SpellPulse` (`position`, `range`). **Missing client data:** `SpellEffects.luau:87-95` pre-computes each pillar's `impact` position at `SpellRelease` (`t = 0`), but `SpellRelease` does not send the `points = { p1, p2, p3 }` array to clients; today clients only learn each pillar's position when `SpellPulse` fires at detonation, leaving zero pre-eruption floor warning. Add `points` (array of `{ x, y, z, at }`) on `SpellRelease` for `Shape == "Pillars"`.

### 4.5 Blackflame Surge (Cone)

- **Code location:** `SpellSchema.luau:25`, `SpellVfx.luau:79-101,141` (generic rings only). **Current quality:** Q2.
- **Move data:** `AbyssalVoid`, startup `0.217 s` (quick `0.163 s`), active `0.067 s`, recovery `0.283 s`, range `28 studs`, arc `130 deg`, `IgnoreGuard = true`, `QiCost = 30`, cooldown `6 s`.
- **Reference beat:** `ref03` 2.5 to 3.6 s (1-frame release burst into wide dark-ink crested wave and cooling scorch) + `ref01` 3.0 to 3.2 s (opaque black ink blobs rimmed in glow). Fits a wide `130 deg` guard-piercing dark flame surge.
- **Readability:** `IgnoreGuard = true`: during `-0.22 s`, dense black-crimson flames (`#1A0B0E` core with `#FF3B4E` bright rim) swirl inward to the hand with a faint `130 deg` fan mark so opponents know to dodge rather than block.
- **Layer table (particle cap: 28):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.22 | `Kit.Gather` | `flame_sheet_inked`, `ink_wisp` | `#1A0B0E`, `#FF3B4E`, `#252B30` | 3.5 dark swirl at hands (6 wisps) | 0.22 |
| 0.00 | `Kit.Crescent` (wide surge wall) | `flame_sheet_inked`, `slash_crescent_core`, `brush_stroke_glow` | `#1A0B0E` body, `#FF3B4E` rim, `#FFE3E6` core cracks | 4.0 to 28.0 expanding across 130 deg | 0.36 |
| 0.00 | `Kit.GroundPlate` | `scorch_trench`, `scorch_trench_glow` | `#1A0B0E`, `#9E4041`, `#FF3B4E` | 24.0 fan scorch | 1.50 |
| +0.03 | `Kit.ToonSmoke` + `Kit.Sparks` | `smoke_wisp_4x4`, `ink_wisp`, `spark_streak` | `#1A0B0E`, `#FF3B4E`, `#9E4041` | 10 black smoke wisps + 8 rising ink wisps + 10 crimson embers | 0.60 |

- **Screen and camera:** Everyday ability (rule 12). World flash only. At `0.00 s`: shake `0.32 studs` over `0.15 s`.
- **Sound beats:** `-0.20 s` hollow whistling intake; `0.00 s` heavy tearing blackflame whoosh and brittle cracking hiss.
- **Client hook:** `SpellStartup`, `SpellRelease`, `SpellPulse` (`position`, `direction`, `range`), `SpellHit`. All required fields exist.

### 4.6 Grave Tendrils (Pillars, Root 2 s)

- **Code location:** `SpellSchema.luau:27`, `SpellEffects.luau:34` (`RootUntil` attribute), `SpellVfx.luau:142-147` (5 rising neon parts + ring; no root status VFX). **Current quality:** Q2.
- **Move data:** `AbyssalVoid`, startup `0.217 s` (quick `0.163 s`), active `0.067 s`, recovery `0.283 s`, range `32 studs`, radius `7.0 studs`, `Root = 2.0 s`, 1 pulse (`Delay = 0`), `QiCost = 26`, cooldown `6 s`.
- **Reference beat:** `ref04` 0.8 to 2.0 s (angled faceted spike cage erupting upward) + `ref08` 0.5 to 1.0 s (double-lined floor seal before spike ring eruption). Upgrades the 5 neon bars into an ink-and-bone snare crown.
- **Readability:** At `-0.22 s`, a dark ink-seal stamps on the target zone (`7.0 stud` radius); at `0.00 s`, 7 angled ink-and-bone spikes burst upward around the rim, curving slightly inward to show a rooting cage. (Sustained 2 s Root bind on struck targets is detailed in 6.13.)
- **Layer table (particle cap: 26):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.22 | `Kit.BrushTelegraph` | `seal_decal_inked`, `ink_splash` | `#1A0B0E`, `#9E4041`, `#252B30` | 7.0 radius dark seal | 0.22 |
| 0.00 | `Kit.Shards` (7 curved snare spikes) | `shard_a_inked`, `shard_b_inked`, `needle_a_inked` | `#1A0B0E` base, `#877151` bone, `#FF3B4E` vein tip | 5.0 to 7.0 tall ringed at 6.5 radius | 1.40 (sink last 0.30 s) |
| 0.00 | `Kit.ShockRing` + `Kit.GroundPlate` | `shock_ring_inked`, `crack_decal` | `#252B30`, `#9E4041`, `#FFE3E6` | 7.0 rim burst + cracked soil | 0.30 / 1.60 |
| +0.03 | `Kit.ToonSmoke` + `Kit.Sparks` | `smoke_toon_4x4`, `ink_wisp`, `talisman_4x4` | `#252B30`, `#9E4041`, `#877151` | 10 ground dirt puffs + 8 ink wisps + 4 tattered talismans | 0.65 |

- **Screen and camera:** Everyday ability (rule 12). World flash only. On eruption within 20 studs: shake `0.28 studs` over `0.14 s`.
- **Sound beats:** `-0.20 s` dry bone-rattle scrape beneath stone; `0.00 s` crisp erupting spike snap and clutching earth crunch.
- **Client hook:** `SpellStartup`, `SpellRelease`, `SpellPulse` (`position`, `range`), `SpellHit` (`root = 2`), plus `RootUntil` attribute (`SpellEffects.luau:34`). **Missing client data:** `SpellStartup` does not carry the locked target ground point `x, y, z` for `Pillars` (`SpellEffects.luau:86` only chooses the target at `SpellRelease`), so the `-0.22 s` floor seal cannot draw at the enemy's feet unless target selection happens at startup or `SpellRelease` adds a short `0.15 s` telegraph delay.

### 4.7 Jade Aegis (Ward)

- **Code location:** `SpellSchema.luau:29`, `SpellEffects.luau:76` (`JadeAegisUntil = now + 30`), `SpellVfx.luau:117-134` (floating rectangular talisman part; no ward-break flash). **Current quality:** Q2.
- **Move data:** `SpiritTalismans`, startup `0.217 s` (quick `0.163 s`), active `0.067 s`, recovery `0.283 s`, self buff lasting up to `30 s` (absorbs one stance-breaking or lethal blow in `CombatRules.luau:689,727`), `QiCost = 35`, cooldown `20 s`.
- **Reference beat:** `ref06` 5.8 to 6.0 s (compact hovering gyro-ring and jade wrap, scaled way down so it never hides the player) + `ref04` 14.0 s (crisp 4-point glints).
- **Readability:** Cast opens a brief `4.5 stud` jade seal ring (`0.35 s`) and spawns two orbiting paper talismans (`talisman_4x4`) with a soft jade rim orbiting at shoulder height for `30 s` (or until consumed). When the ward saves the player from death or stance break, it shatters in a crisp jade-gold burst so both players know the ward is gone.
- **Layer table (cast + subtle 30 s idle orbit, live idle cap: 4 particles; break cap: 18):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 (cast) | `Kit.ShockRing` + `Kit.GroundPlate` | `seal_decal_inked`, `shock_ring_inked` | `#252B30`, `#5FE0B9`, `#EFFFF8` | 4.5 brief cast ring + floor seal | 0.45 |
| +0.10 to 30.0 (idle ward) | `Kit.Drift` (2 orbiting talismans) + `Kit.Sparks` | `talisman_4x4`, `cross_star_inked` | `#FFFBEA` paper, `#5FE0B9` seal glow, `#252B30` ink | 0.9 talismans orbiting at 2.1 radius (rate 2/s motes, cap 4) | until `JadeAegisUntil` or break |
| On ward break | `Kit.ShockRing` + `Kit.Shards` | `shock_ring_broken`, `shard_a_inked`, `talisman_4x4` | `#EFFFF8`, `#5FE0B9`, `#FFD27A`, `#252B30` | 5.0 shatter dome + 8 jade shards + 4 burnt talismans + 6 sparks | 0.45 |

- **Screen and camera:** Clean screen on cast. On ward break (caster client only): brief world flash (`PointLight` `0.10 s`) and `0.26 stud` shake (`0.14 s`).
- **Sound beats:** `0.00 s` warm jade chime and fluttering paper snap; on ward break, sharp crystalline glass-jade shatter and resonant bell save.
- **Client hook:** `SpellRelease` (`spell = "JadeAegis"`) and `JadeAegisUntil` model attribute (`SpellEffects.luau:76`). **Missing client data:** `CombatRules.luau:689,727` sets `f.WardUntil = 0` silently without clearing the `JadeAegisUntil` attribute or sending a `WardBreak` cue, so today the talisman keeps orbiting after the ward is already spent and no break burst can fire. Add `WardBreak` cue and clear `JadeAegisUntil` when `WardUntil` triggers.

### 4.8 Gale Step (Teleport + Decoy)

- **Code location:** `SpellSchema.luau:31`, `SpellEffects.luau:81-84` (`PhantomPosition`, `PhantomUntil = now + 2`), `SpellVfx.luau:103-116` (ghost limb parts fade 2 s + ring; no teleport trail). **Current quality:** Q2.
- **Move data:** `SpiritTalismans`, startup `0.083 s`, active `0.067 s`, recovery `0.283 s`, range `18 studs` teleport, decoy lasts `2.0 s`, `QiCost = 20`, cooldown `7 s`.
- **Reference beat:** `ref08` 1.1 to 1.4 s (cylindrical `wind_ring` tunnel bridging departure and arrival) + `ref09` 11.1 s (scattering lotus petals where the decoy fades). Fixes the missing trail between origin and arrival.
- **Readability:** Departure leaves an ink-and-jade afterimage holding the starting pose for `2.0 s` while a crisp 4-ring wind wake bridges the `18 stud` blink so opponents can track where the player reappeared.
- **Layer table (particle cap: 22):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 (departure) | `Kit.ShockRing` + `Kit.Drift` | `wind_ring`, `lotus_petal_4x4`, `talisman_4x4` | `#252B30`, `#5FE0B9`, `#EFFFF8` | 4.0 exit puff + 6 petals + 2 talismans | 0.35 |
| 0.00 (18 stud blink path) | `Kit.Dash` (4 wake rings + ribbon) | `wind_ring`, `dash_cone`, `brush_stroke_glow` | `#EFFFF8`, `#5FE0B9`, `#252B30` | 3.0 to 4.2 rings spaced across `origin -> destination` | 0.28 |
| 0.00 (arrival) | `Kit.Flare` + `Kit.ShockRing` | `cross_star_inked`, `shock_ring_broken` | `#EFFFF8`, `#5FE0B9`, `#252B30` | 3.2 arrival snap + 4.5 ring | 0.22 |
| 0.00 to +2.00 (decoy) | `Kit.ToonSmoke` (around ghost limbs) | `smoke_wisp_4x4`, `lotus_petal_4x4` | `#668B7F`, `#252B30` | 4 slow wisps as ghost fades; 4 petals on vanish at `+2.00 s` | 2.00 |

- **Screen and camera:** Clean screen (rule 12). Subtle `0.15 stud` forward nudge on arrival (`0.08 s`), no FOV punch.
- **Sound beats:** `0.00 s` crisp wind-gust snap and brief jade whistle across space; `+2.00 s` soft puff as the decoy dissolves.
- **Client hook:** `SpellRelease` (`position` = origin, `destination` = arrival) and `PhantomPosition` / `PhantomUntil` attributes. All required fields exist.

### 4.9 Abbot's Dirge (Aura, 5 Pulses)

- **Code location:** `SpellSchema.luau:33`, `SpellVfx.luau:141`. **Current quality:** Q1.
- **Move data:** `AbyssalVoid`, standalone startup `0.217 s` (quick `0.163 s`; `0.400 s` when triggered via `PrayerOfTheDefiled` Art), radius `14.0 studs`, 5 pulses every `0.75 s` (`0.00 to +3.00 s`), `Drain = 12`, `Interrupt = true`, `QiCost = 35`.
- **Reference beat:** Shares the full `ref09` 4.8 to 5.7 s shadow-pool and `ref05` bookend-ring recipe specified in **3.10.2 (Prayer of the Defiled Art: Abbot's Dirge)**, scaling the opening `Kit.BrushTelegraph` windup to `d.release - cue.Time` (`0.217 s` standalone or `0.163 s` quick-cast).
- **Readability / Layer table / Screen and camera / Sound beats / Client hook:** Identical to **3.10.2**. No missing fields.

### 4.10 Fissure Slam (Line)

- **Code location:** `SpellSchema.luau:35`, `SpellVfx.luau:137-141`. **Current quality:** Q2.
- **Move data:** `CrimsonFlame`, standalone startup `0.500 s` (quick `0.375 s`), range `40 studs`, radius `5.0 studs`, `Pierces = true`, `Burn = 2`, `QiCost = 40`.
- **Reference beat:** Shares the full `ref03` 2.5 to 4.6 s scorch-trench and `ref07` dust recipe specified in **3.11.2 (Calamity Bone Cleaver Art: Fissure Slam)**; when cast standalone without the cleaver hop (`WeaponEffects.luau:34`), replace the takeoff ring with a grounded `Kit.Gather` ember draw into the fists/staff over `d.release - cue.Time`.
- **Readability / Layer table / Screen and camera / Sound beats / Client hook:** Identical to **3.11.2**. No missing fields.

### 4.11 Thunderfall (Impact, Teleport)

- **Code location:** `SpellSchema.luau:37`, `SpellVfx.luau:102`. **Current quality:** Q3.
- **Move data:** `CelestialThunder`, standalone startup `0.433 s` (quick `0.325 s`), range `65 studs`, `Speed = 180 studs/s`, radius `9.0 studs`, `Teleport = true`, `Interrupt = true`, `QiCost = 45`.
- **Reference beat:** Shares the full `ref07` 2.8 to 4.0 s dark storm dome, twin wing crescents, and `ref08` ring-wake recipe specified in **3.12.2 (Heaven-Piercing Guandao Art: Thunderfall)**, scaling the gather to `d.release - cue.Time`.
- **Readability / Layer table / Screen and camera / Sound beats / Client hook:** Identical to **3.12.2**. No missing fields.

### 4.12 Wind-Cutting Slash (Line)

- **Code location:** `SpellSchema.luau:39`, `SpellVfx.luau:100-102`. **Current quality:** Q2.
- **Move data:** `SpiritTalismans`, standalone startup `0.217 s` (quick `0.163 s`), range `30 studs`, `Speed = 90 studs/s` (travel up to `0.33 s`), radius `2.0 studs`, `QiCost = 1`.
- **Reference beat:** Shares the `ref08` 1.1 to 1.4 s flying crescent and `wind_ring` wake specified in **3.8.1 (WarFan L3)** and **3.8.2 (Tempest Ward)**. Standalone cast uses the `4.5 stud` flying jade-ink crescent with 3 wake rings (`wind_ring`), 6 lotus petals (`lotus_petal_4x4`), and 6 wind sparks (`spark_streak`).
- **Readability / Layer table / Screen and camera / Sound beats / Client hook:** Identical to **3.8.1** / **3.8.2**. Add optional `sourceMove` on `SpellRelease` if standalone vs WarFan Art sizing should diverge cleanly.

### 4.13 Sutra of Mending (Heal, 4 Pulses)

- **Code location:** `SpellSchema.luau:44`, `SutraShow.luau:1-163`, `SkillShowcase.luau:16`. **Current quality:** Q3 (54 jade beads ring, wave per pulse, Highlight on healed allies, no camera lock).
- **Move data:** `SpiritTalismans`, startup `0.183 s` (quick `0.137 s`), active `2.383 s`, recovery `0.150 s`, radius `12.0 studs`, 4 pulses every `0.75 s` (`0.00, +0.75, +1.50, +2.25 s`), heals `8%` effective max HP per pulse to caster and unhostile allies inside `12.0 studs`. Stagger cancels remaining pulses (`SpellEffects.luau:131`).
- **Reference beat:** `ref06` 2.9 to 3.0 s (crisp jade 4-point glints and calligraphy aura) + `ref05` 1.4 s and 7.9 s (opening and closing bookend rings per rule 13, since the chant runs `2.6+ s`). Keeps `SutraShow.luau`'s 54-bead mala ring while upgrading the flat neon shockwaves and generic ember particles to `VfxKit` calligraphy seals, `bead_chain`, and drifting lotus petals.
- **Readability:** Allies see the exact `12.0 stud` healing zone (`seal_decal_inked` + 54-bead ring) moving with the caster; enemies see an interruptible chant (no hyper armour) that stops immediately on `SpellInterrupted`.
- **Layer table (times relative to release `t = 0.00`; particle cap: 30):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -0.18 | `Kit.Gather` | `bead_chain`, `cross_star_inked` | `#668B7F`, `#5FE0B9`, `#877151` | 2.4 chest mala loop + 6 jade motes | 0.18 |
| 0.00 | `Kit.GroundPlate` (opening bookend) | `seal_decal_inked`, `bead_chain` | `#252B30`, `#668B7F`, `#5FE0B9`, `#FFD27A` | 12.0 radius following caster | 2.80 (fade last 0.55 s) |
| 0.00, +0.75, +1.50, +2.25 | `Kit.ShockRing` (heal wave) | `shock_ring_inked`, `wind_arcs` | `#EFFFF8`, `#5FE0B9`, `#668B7F` | 1.5 to 12.0 per pulse | 0.55 each |
| 0.00 to +2.60 | `Kit.Drift` | `lotus_petal_4x4`, `cross_star_inked` | `#EFFFF8`, `#5FE0B9`, `#FFD27A` | 12.0 rising petals (rate 8/s) + 8 star motes | 2.60 |
| On each healed ally (`data.healed`) | `Kit.Flare` + `Kit.Sparks` | `cross_star_inked`, `spark_streak` | `#EFFFF8`, `#5FE0B9` | 3.2 subtle chest glow + 6 rising motes | 0.65 |
| +2.55 (closing bookend) | `Kit.ShockRing` | `shock_ring_inked` | `#668B7F`, `#252B30` | 12.0 shrinking gently to fade | 0.45 |

- **Screen and camera:** Clean screen (rule 12; `SutraShow.luau` deliberately skips `SkillCinema`). World light stays gentle (`Brightness <= 1.2`, no floor flood).
- **Sound beats:** Existing `SkillAudio` `"Sutra"` score: wooden bead clicks on startup, warm singing-bowl chant hum on release, ascending jade chime (`MendPulse`) on each of the four pulses, dry bead-drop snap if interrupted.
- **Client hook:** `SpellStartup`, `SpellRelease`, `SpellPulse` (`healed` entity id list), `SpellInterrupted` in `SutraShow.luau`. All required fields exist.

### 4.14 Celestial Supernova (Ultimate Sorcery)

- **Code location:** `SpellSchema.luau:50`, `SkillShowcase.luau:16`, `SupernovaShow.luau:1-156` (plus `CelestialForms`, `CelestialPillar`, `SupernovaShots`, `PlanetForms`, `NovaScenery`, `NovaInk`, `ImpactFrame`, `MangaFx`, `VoidStage`). **Current quality:** Q4 (the existing benchmark).
- **Move data:** `CelestialThunder`, startup `4.700 s` (quick `3.525 s`), active `2.383 s`, recovery `1.183 s`, range `12`, column radius `12.0 studs`, 3 pulses every `1.40 s` (`0.00, +1.40, +2.80 s`), `Interrupt = true`, `QiCost = 60`, cooldown `34 s`.
- **Reference beat:** `ref02` 9.9 to 16.2 s (white-out silhouette cut, towering streaked pillar, concentric ground rings, slow bloom return) + `ref05` 1.4 to 8.0 s (elevated orb, orbiting rings, terrain rock lift, starburst collapse) + `ref09` 12.2 to 13.2 s (wheel-spoked shockwave and dome). Already Q4; `VfxKit` adoption swaps legacy placeholder textures for section 4 inked textures so bystanders in daylight see crisp ink-edged silhouettes alongside the caster's showcase cinema.
- **Readability:** `4.700 s` channel: caster levitates `+20 studs` (`SupernovaShow.luau:29`) while a `12.0 stud` ground seal (`seal_decal_inked`) and rising rock ring mark the exact `Column` footprint from `-4.70 s` onward. Bookended by an opening ring at `-4.70 s` and final closing whiteout ring at `+2.80 s` (rule 13).
- **Layer table (times relative to `SpellRelease` `t = 0.00`; caster gets VoidStage/Cinema/ImpactFrame, bystanders see world layers only):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -4.70 to -0.60 | `Kit.Vortex` + `Kit.Debris` + `Kit.BrushTelegraph` | `swirl_shell` (on a dome, sphere or sleeve mesh; `swirl_shell_card` on any card, Beam or billboard), `seal_decal_inked`, `accretion_ring`, `shard_a_inked` | `#13203A`, `#9FD0FF`, `#FFD27A`, `#252B30` | 12.0 floor seal + rising rocks + 18.0 celestial orb at y +20 | 4.70 |
| -0.66 to 0.00 | `Kit.Crescent` + `Kit.Gather` | `flame_strip`, `cross_star_inked`, `ribbon_band` | `#FFFFFF`, `#FFD27A`, `#9FD0FF` | 18.0 orbiting crescents tightening into orb | 0.66 |
| 0.00 (release) | `Kit.Flash` + `Kit.SpeedLines` | `speedlines_radial`, `halftone`, `lens_streak` | `#252B30` ink on `#FFFFFF` / `#9FD0FF` (2 frames, caster only) | full screen + 28.0 world horizontal flare | 0.08 |
| 0.00 to +2.80 | `Kit.Pillar` + `Kit.ShockRing` | `energy_strip`, `lightning_c`, `shock_ring_inked` | `#FFFFFF` core, `#9FD0FF` sheath, `#13203A` ink ribs, `#FFD27A` halo | 12.0 diameter x 90 height column + 3 concentric ground rings (to 36 studs) | 3.10 |
| 0.00, +1.40, +2.80 (pulses) | `Kit.Flare` + `Kit.Shards` | `impact_star_inked`, `needle_a_inked`, `cross_star_inked` | `#FFFFFF`, `#9FD0FF`, `#FFD27A`, `#252B30` | 18.0 pulse starburst + 16 shards + 20 star motes | 0.65 each |
| +2.80 (final pulse) | `Kit.Flash` (slow bloom dissolve) | `shock_ring_inked` | `#FFFFFF` -> daylight (caster only, reduced-flash dims to 0.25) | full screen + 36.0 closing ring | 0.80 |

- **Screen and camera:** Ultimate spectacle (rule 6, caster client only). Keeps `SupernovaShots`, `ImpactFrame`, `MangaFx`, `VoidStage`, and `SkillCinema` trauma shake (`0.90 studs` on release, `0.35 studs` rumble during column, FOV punch `+8 deg` on release). Bystanders get clean world VFX plus distance-scaled shake (`<= 0.35 studs`).
- **Sound beats:** Existing `SkillAudio` `"Nova"` score: rising celestial wind and stone lift during startup, silence cut at `-0.05 s`, thunderous sub-bass detonation + temple-bell pillar roar at `0.00 s`, three pulse flares, shimmering fade.
- **Client hook:** `SpellStartup`, `SpellRelease`, `SpellPulse`, `SpellInterrupted` in `SupernovaShow.luau`. All required fields exist.

### 4.15 Blazing Sun Awakening (Ultimate Sorcery)

- **Code location:** `SpellSchema.luau:53`, `SkillShowcase.luau:16`, `BlazingSunShow.luau:1-191` (plus `SunForms`, `SolarForms`, `FlameForms`, `FireStorm`, `FireCanvas`, `InkFrames`, `SunShots`, `ImpactFrame`, `MangaFx`). **Current quality:** Q4 (the second existing benchmark).
- **Move data:** `CrimsonFlame`, startup `5.100 s` (quick `3.825 s`), active `3.567 s`, recovery `1.783 s`, aura range `14.0 studs`, 4 pulses every `1.30 s` (`0.00, +1.30, +2.60, +3.90 s`), `Burn = 1`, `Interrupt = true`, `QiCost = 55`, cooldown `30 s`.
- **Reference beat:** `ref04` 11.6 to 14.0 s (1-frame ink-on-white pillar cut into blazing golden-ember pillar over swirling vortex) + `ref06` 2.4 to 3.1 s and 8.8 s (spiky flame aura, black silhouette contrast, crisscrossing needles) + `ref07` 1.7 to 3.4 s (roaring flame column and radial dust). Already Q4; `VfxKit` integration standardizes its world-visible flames and ground seal onto section 4 inked textures (`flame_sheet_inked`, `seal_decal_inked`, `scorch_trench`) so bystanders get crisp readability in sunlit arenas.
- **Readability:** `5.100 s` startup stamps a `14.0 stud` bronze-ember floor seal (`seal_decal_inked`) at `-5.10 s`, with an inner ember ring tightening at `-1.02 s` (`w * 0.80` thorn-ring beat) before the `14.0 stud` firestorm aura erupts across four `1.30 s` pulses. Bookended at `-5.10 s` and `+3.90 s` (rule 13).
- **Layer table (times relative to `SpellRelease` `t = 0.00`; caster keeps existing `SunShots`/`FireCanvas`/`ImpactFrame`, bystanders see world layers):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -5.10 to -0.60 | `Kit.BrushTelegraph` + `Kit.Gather` | `seal_decal_inked`, `flame_strip`, `spark_streak` | `#252B30`, `#D18A56`, `#FFB066`, `#FF3B4E` | 14.0 floor seal + chest ember gather | 5.10 |
| -0.61 to 0.00 | `Kit.ShockRing` + `Kit.Flare` | `shock_ring_inked`, `impact_star_inked` | `#252B30`, `#FFB066`, `#FFF3DC` | 14.0 thorn-clamp inward snap + chest sunburst | 0.61 |
| 0.00 (release) | `Kit.Flash` + `Kit.SpeedLines` | `speedlines_radial`, `halftone`, `ink_splash` | `#1A0B0E` ink on `#FFF3DC` / `#FF3B4E` (2 frames, caster only) | full screen | 0.08 |
| 0.00 to +3.90 | `Kit.Pillar` + `Kit.Vortex` (aura storm) | `flame_sheet_inked`, `swirl_shell` (on a dome, sphere or sleeve mesh; `swirl_shell_card` on any card, Beam or billboard), `ribbon_band` | `#FFF3DC` core, `#FFB066` flame, `#FF3B4E` outer, `#252B30` ink ribs | 14.0 radius flame vortex + 28 tall aura curtains | 4.40 |
| 0.00, +1.30, +2.60, +3.90 (pulses) | `Kit.ShockRing` + `Kit.CrossFlash` | `shock_ring_broken`, `slash_line_core`, `flame_strip` | `#FFF3DC`, `#FFD27A`, `#FF3B4E`, `#252B30` | 14.0 expanding fire wave + diagonal fire needles | 0.55 each |
| +3.55 to +5.45 (eyes / fists finish) | `Kit.Crescent` + `Kit.Sparks` + `Kit.ToonSmoke` | `slash_crescent_inked`, `spark_streak`, `smoke_toon_4x4`, `talisman_4x4` | `#FFD27A`, `#FFB066`, `#252B30` | 6.0 fist crescents + 24 ember rain + 12 ash clouds | 2.20 |

- **Screen and camera:** Ultimate spectacle (rule 6, caster client only). Keeps `SunShots`, `ImpactFrame`, `MangaFx`, `InkFrames`, `FireStorm`, shake `0.95 studs` on release and `0.35 studs` rumble across the storm, FOV punch `+8 deg`. Bystanders get clean world VFX plus distance-scaled shake (`<= 0.35 studs`).
- **Sound beats:** Existing `SkillAudio` `"Sun"` score: crisp sparkles and `"BOOM"` drop during startup, burning inhale into black void, silence cut, massive solar eruption roar at `0.00 s`, four rhythmic flame-ring booms, crackling fist-ember tail.
- **Client hook:** `SpellStartup`, `SpellRelease`, `SpellPulse`, `SpellInterrupted` in `BlazingSunShow.luau`. All required fields exist.

### 4.16 Jade-Spell Hand Glow (Shared Startup Cast Cue)

- **Code location:** `SpellVfx.luau:32-44,79-99`, `QiVfx.luau` (`seal`). **Current quality:** Q2 (hand Highlight + PointLight eased over `MinRamp` + ground ring + rune billboard).
- **Move data:** Runs on every non-showcase spell during `SpellStartup` (`0.083 s` to `0.500 s`), torn down cleanly on `SpellRelease` or `SpellInterrupted`.
- **Reference beat:** `ref06` 0.2 to 0.4 s (compact hand flare and overhead wind curl) + `ref08` 0.8 to 1.0 s (clean hand orb charge). Replaces the flat neon cylinder floor ring with a crisp `seal_decal_inked` ring scaled to player feet.
- **Readability:** Tinted to the spell's discipline (`CelestialThunder`, `CrimsonFlame`, `AbyssalVoid`, `SpiritTalismans`) so another player immediately reads both that a spell is charging and which school is coming.
- **Layer table (runs `-windup` to `0.00`; particle cap: 8):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| -windup | `Kit.GroundPlate` (foot cast ring) | `seal_decal_inked` | `#252B30` ink + discipline glow (`#5FE0B9` / `#9FD0FF` / `#FFB066` / `#FF3B4E`) | 3.6 spinning slowly at feet | `windup` |
| -windup | `Kit.Gather` (right hand) | `cross_star_inked`, `spark_streak` | discipline core + glow | 1.6 hand rune + 6 inward motes (rate 12/s, cap 8) | `windup` |

- **Screen and camera:** None. Hand `PointLight` eases over `Comfort.MinRamp` (`SpellVfx.luau:35`) so short or interrupted casts never strobe.
- **Sound beats:** `-windup` soft rising Qi hum matched to discipline; on `SpellInterrupted`, dry brittle fizzle-off.
- **Client hook:** `SpellStartup` and `SpellInterrupted` in `SpellVfx.luau:77-99`. No missing fields.

### 4.17 Skill-Tree and Mastery Abilities

- **Code location:** `ProgressionRules.luau`, `RPGProfile.luau`, `WorldService.luau:441` (`SignatureUnlocked`). **Current quality:** Q0 (passive stat nodes; no active VFX hooks beyond `SignatureFinisher`).
- **Move data:** Mastery ranks I to IV grant passive weapon scaling; Mastery V unlocks `SignatureFinisher` (`WorldService.luau:441`, `MasteryEffects.luau:8-12`).
- **Reference beat:** `ref04` 13.8 to 14.4 s (clean rising 4-point gold sparkles over a quiet seal ring) for Mastery rank-up / node unlock moments. No persistent idle aura on passive nodes so player silhouettes stay clean in combat.
- **Readability:** Plays once on the player when a mastery rank or skill node unlocks, using sacred gold and the weapon's accent colour.
- **Layer table (on unlock; particle cap: 18):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.GroundPlate` + `Kit.ShockRing` | `seal_decal_inked`, `shock_ring_inked` | `#252B30`, `#877151`, `#FFD27A` | 5.0 brief mastery ring | 0.85 |
| +0.05 | `Kit.Sparks` + `Kit.Drift` | `cross_star_inked`, `lotus_petal_4x4` | `#FFFBEA`, `#FFD27A`, `#5FE0B9` | 12 rising gold star glints + 6 petals | 1.10 |

- **Screen and camera:** None.
- **Sound beats:** `0.00 s` warm bronze bell harmonic and soft upward chime.
- **Client hook:** `SignatureUnlocked` cue already fires at Mastery V (`WorldService.luau:441`). **Missing client data:** Lower mastery rank-ups (Mastery I to IV) and passive skill-tree node unlocks fire no server cue today; add a lightweight `MasteryRankUp` cue `{ weapon, rank }` if ranks I to IV should celebrate in-world.

### 4.18 Buffs (Jade Aegis Ward and Weapon Stances)

- **Code location:** `SpellSchema.luau:29` (`JadeAegis`), `WeaponSchema.luau:290`, `WeaponExpansion.luau:28-48` (`Stance` field: `Balanced`, `Immovable Mountain`, `Airborne Shadow`, `Coiling Serpent`, `Wind Ward`, `Quick Seal`, `Abbot's Vigil`, `Chimera`, `Thunder General`). **Current quality:** Q1 (ward talisman only; weapon stances have no VFX).
- **Move data:** `JadeAegis` ward lasts `30 s` (specified in **4.7**). Weapon `Stance` switches whenever a player equips a different weapon (`CombatRules.tryEquip`, `CharacterService.EquipWeapon`).
- **Reference beat:** `ref04` 14.5 to 15.0 s (brief clean glint on weapon draw/stance shift) + `ref01` 1.7 s (subtle non-emissive wind curl). Never run noisy permanent particle clouds on idle weapons; play a crisp `0.40 s` stance-draw beat on equip and a subtle 2-particle idle cue only on named legendary arms (`PrayerOfTheDefiled`, `CalamityBoneCleaver`, `HeavenPiercingGuandao`, `Catalyst`).
- **Readability:** Another player sees a brief `0.35 s` elemental glint and stance ring when an opponent swaps weapons mid-fight (for example, bronze hyper-armour glint on `Immovable Mountain` Odachi or storm spark on `Thunder General`).
- **Layer table (on weapon swap / stance settle; particle cap: 8):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 (on equip) | `Kit.Flare` + `Kit.Dash` | `flare4`, `wind_arcs` | weapon family palette (`#5FE0B9` / `#FFB066` / `#9FD0FF` / `#FF3B4E` / `#FFD27A`) + `#252B30` | 2.0 weapon glint + 2.8 stance curl (6 sparks + 2 wisps) | 0.35 |

- **Screen and camera:** None.
- **Sound beats:** `0.00 s` crisp weapon draw scrape and subtle elemental accent (bell tick, static pop, or cloth snap).
- **Client hook:** Watch `Snapshot.Weapon` changes per entity in `GameFeelController` (already replicated in snapshots). No missing server fields for stances; `JadeAegis` ward-break gap is logged in **4.7**.

### 4.19 Heal Gourd Use

- **Code location:** `InputController.luau:38` (`Heal`), `WorldService.luau:868-884` (`drink`, sets `AsuraElixirs` attribute, sends `HealRefused` on failure), `CombatRules.luau:936-945` (`PendingHeal` resolves after `DrinkDuration = 0.90 s` in `CombatSettings.luau:209`). **Current quality:** Q0 (toast on refusal only; no VFX on drink or heal completion).
- **Move data:** `DrinkDuration = 0.90 s` while in move-less `Recovery` (`PendingHeal` clears if staggered or interrupted), restores `40%+` effective max HP at `+0.90 s`.
- **Reference beat:** `ref06` 2.9 to 3.0 s (rising jade mist and crisp 4-point star motes) + `ref08` 1.9 s (clean cross-star dissolve). Distinct from `Sutra of Mending` by keeping it tight (`3.0 studs` around the body, warm jade-gold gourd vapour) instead of a `12 stud` ground bead ring.
- **Readability:** Crucial PvP and co-op tell: from `0.00 s` to `+0.90 s`, warm jade-gold vapour curls off the gourd to show the player is drinking and vulnerable to interrupt; at `+0.90 s`, a crisp upward lotus-and-jade pulse confirms the heal landed.
- **Layer table (times relative to drink start `t = 0.00`, heal lands at `+0.90 s`; particle cap: 18):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 to +0.88 | `Kit.ToonSmoke` + `Kit.Sparks` | `smoke_wisp_4x4`, `cross_star_inked` | `#668B7F`, `#FFD27A`, `#EFFFF8` | 1.8 gourd vapour (rate 6/s, cap 8) | 0.88 (cancels if interrupted) |
| +0.90 (heal lands) | `Kit.ShockRing` + `Kit.Flare` | `shock_ring_inked`, `cross_star_inked` | `#EFFFF8`, `#5FE0B9`, `#FFD27A` | 3.4 gentle upward ring + 2.2 chest glint | 0.35 |
| +0.92 | `Kit.Drift` + `Kit.Sparks` | `lotus_petal_4x4`, `spark_streak` | `#5FE0B9`, `#FFD27A`, `#EFFFF8` | 4 rising petals + 8 warm jade sparks | 0.55 |

- **Screen and camera:** Clean screen (rule 12). Subtle warm `PointLight` on torso (`Brightness = 1.2`, eases over `MinRamp`, `0.45 s`).
- **Sound beats:** `0.00 s` hollow cork pop and quick swallow; `+0.90 s` warm jade-bronze breath chime (or dry spill clatter if interrupted).
- **Client hook:** Today `WorldService.luau:882` only decrements Player attribute `AsuraElixirs` (no cue fires on drink start, heal completion, or heal interrupt, and other players cannot tell `Recovery` is a heal drink vs swing recovery). **Missing client data:** Add `HealDrink` cue `{ duration = 0.9 }` on `Characters.TryHeal` success, plus `HealComplete` (or `HealInterrupted`) when `PendingHeal` resolves in `CombatRules.luau:936-945`.

### 4.20 Ultimates (Category Rule)

- **Code location:** `SkillShowcase.luau:16` (`CelestialSupernova`, `BlazingSunAwakening`). **Current quality:** Q4.
- **Move data:** No player ultimates exist outside the two showcase sorceries (`4.14` and `4.15`).
- **Reference beat:** `ref02`, `ref04` (Piece 4), `ref05`, `ref06`, `ref09` (all five full-scale showcase templates). Any future player ultimate registers in `SkillShowcase.SHOWS`, obeys rule 13 (matching opening and closing rings on moves `>= 3 s`), restricts `ImpactFrame`, `MangaFx`, `VoidStage`, and `SkillCinema` strictly to `cast.Own`, and renders crisp daylight-readable `*_inked` world primitives for all nearby players.
- **Readability / Layer table / Screen and camera / Sound beats / Client hook:** Governed by **4.14** and **4.15** through `SkillShowcase.luau`. No missing fields.

---

## 5. Movement (13 inventory rows)

All movement effects happen constantly across every session and must stay cheap, low-particle, and strictly clean on the screen (rule 12). Local locomotion lives in `MovementController.luau` and `MovementEffects.luau`; combat dashes replicate through `CombatRules.tryDash` (`CharacterService.luau:1108`).

### 5.1 Dash / Roll / Dodge (3 Directions)

- **Code location:** `CharacterService.luau:1108-1115`, `CombatRules.luau:1144-1183`, `SanguineDispatch.luau:26`, `SanguineGhost.luau:6-15` (8 limb ghosts fading `0.3 s`; i-frame window has no read). **Current quality:** Q1.
- **Move data:** `Dash`: distance `14 studs`, duration `0.22 s`, i-frames `0.00 to 0.10 s`. `Roll`: distance `11 studs`, duration `0.36 s`, i-frames `0.04 to 0.24 s`. Rapid spam (`<= 1.2 s` gap) decays distance (`-18%` per chain, floor `0.45`) and i-frames (`-25%` per chain, floor `0.0`, `CombatSettings.luau:192-198`).
- **Reference beat:** `ref08` 1.2 to 1.4 s (compact `wind_ring` wake along the dash path) + `ref01` 1.7 s (neutral dust and air rings, no neon clutter). Upgrades the faint ghost so players read the exact active i-frame window by the crisp pale-jade wind rings (`0.00 to 0.10 s` on Dash, `0.04 to 0.24 s` on Roll).
- **Readability:** When i-frames are active (`iframeScale > 0`), the afterimage carries a crisp `#5FE0B9` / `#EFFFF8` jade-mist rim and 2 small `wind_ring` rings trail the launch; on spam-decayed dodges with zero i-frames, only dull grey-bronze foot dust spawns so players see their dodge lost invulnerability.
- **Layer table (particle cap: 10):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 (launch) | `Kit.Dash` | `dash_cone`, `wind_ring` | `#EFFFF8`, `#B7C6CA`, `#5FE0B9` (only while i-frames live) | 4.0 short cone + 2 rings (2.4 to 3.4, 0.06 s apart) | 0.18 |
| 0.00 (during i-frames) | `Kit.ToonSmoke` (foot kick) | `smoke_toon_4x4` | `#877151`, `#252B30` | 1.6 heel dust (4 particles) | 0.24 |
| +0.02 | `Kit.Sparks` (i-frame motes, omitted if spam-decayed to 0) | `spark_streak`, `lotus_petal_4x4` | `#EFFFF8`, `#5FE0B9` | 0.4 (4 streaks + 2 petals) | 0.22 |

- **Screen and camera:** Clean screen (rule 12). Zero flash, zero FOV punch, zero shake.
- **Sound beats:** `0.00 s` crisp cloth whip and dry boot push; subtle airy jade shimmer when i-frames open.
- **Client hook:** `CombatRules` event `"Dash"` (`SanguineDispatch.luau:26`). **Missing client data:** The `"Dash"` event sends only `Value = DashDistance`; it does not send `kind` (`"Dash"` vs `"Roll"`), `dirX/dirZ`, or `iframeDuration` (`IFrameEnd - IFrameStart`), so clients cannot tell whether i-frames are active or spam-decayed to zero. Add `kind` and `iframeDuration` to the `"Dash"` event or snapshot.

### 5.2 Backstep / Clean Evade (`Evade`)

- **Code location:** `CombatRules.luau:64,1282` (`Evade` event when dash i-frames absorb a committed heavy/art/boss strike), `CombatCallouts.luau:80,94`. **Current quality:** Q0 (no VFX handler).
- **Move data:** Refunds `6.0` stamina, grants `+5 Qi`, clears dash spam decay, and opens the attacker to a counter-hit until their move ends (`CombatSettings.luau:199-204`).
- **Reference beat:** `ref04` 15.5 to 15.9 s (compact crisp pinpoint flash) + `ref01` 4.9 s (clean pale-jade wind ring around the dodger). Rewards a clean dodge visually without stealing the screen.
- **Readability:** A sharp jade-and-gold 4-point glint and tight wind ring pop on the dodger's hip so both fighters see the clean evade and know the attacker is now open to a counter-hit.
- **Layer table (particle cap: 12):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Flare` + `Kit.ShockRing` | `flare4`, `wind_ring` | `#EFFFF8`, `#5FE0B9`, `#FFD27A`, `#252B30` | 3.2 evade glint + 3.8 crisp ring | 0.18 |
| +0.01 | `Kit.Sparks` + `Kit.Drift` | `spark_streak`, `lotus_petal_4x4` | `#5FE0B9`, `#FFD27A` | 8 sparks + 4 jade petals | 0.34 |

- **Screen and camera:** Clean screen (rule 12). Subtle `0.15 stud` quick snap (`0.08 s`) on the dodger's client only, no screen wash, no FOV punch.
- **Sound beats:** `0.00 s` crisp breathy wind-slip chime and soft jade bell tick.
- **Client hook:** `CombatRules` event `"Evade"` (`Source = defender.Id`, `Target = attackerId`). Already replicated (`CombatCallouts.luau:94`); hook `"Evade"` in `GameFeelController.luau`. No missing fields.

### 5.3 Sprint

- **Code location:** `InputMap.luau` (`Sprint`), `CombatRules.luau:1115-1123` (`Sprinting`), `CombatSettings.luau:254` (`SprintSpeed = 33.6 studs/s`), `Footsteps.luau:48`. **Current quality:** Q0.
- **Move data:** Active while holding Sprint with `Stamina >= 5.0` (`9.0/s` drain).
- **Reference beat:** `ref01` 2.4 s (tiny low non-emissive ground dust puffs on planted steps). Strictly world-space foot scuffs; no screen speed lines while sprinting (rule 12).
- **Readability:** Subtle surface-tinted dust puff on each foot plant while sprinting (`speed > 26 studs/s`), showing full sprint state cleanly to nearby players.
- **Layer table (per foot plant while sprinting; particle cap: 3 per step):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 (on foot plant) | `Kit.ToonSmoke` | `smoke_toon_4x4` | surface-matched: `#877151` stone/dirt, `#B7C6CA` snow, `#668B7F` grass (LightEmission 0) | 0.9 to 1.4 puff (3 particles) | 0.24 |

- **Screen and camera:** None.
- **Sound beats:** Existing `Footsteps.luau` surface step takes, slightly crisper pitch while sprinting.
- **Client hook:** `ActorPose.OnPlant` in `Footsteps.luau:77` already receives `(model, root, side, at)` and raycasts `hit.Material`! Check `root.AssemblyLinearVelocity` horizontal speed `> 26` to emit the 3-particle sprint scuff. No missing server fields.

### 5.4 Jump

- **Code location:** `MovementController.luau:108-111`. **Current quality:** Q0.
- **Move data:** Standard grounded jump (`LaunchGrace = 0.15 s`).
- **Reference beat:** `ref01` 2.4 s (small dry takeoff dust ring, non-emissive). Very cheap and subtle.
- **Readability:** Small grounded takeoff puff under the boots when leaving the floor.
- **Layer table (particle cap: 5):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.ToonSmoke` | `smoke_toon_4x4` | surface-matched `#877151` or `#B7C6CA` (LightEmission 0) | 1.6 floor ring (5 puffs) | 0.24 |

- **Screen and camera:** None.
- **Sound beats:** `0.00 s` crisp boot push-off scuff and light cloth rustle.
- **Client hook:** `MovementController.luau:108-111` (local player only). **Missing client data:** Jump, Double Jump, Slide, Glide, and Bullet Jump live in client-only `MovementController.luau` and are not broadcast as cues, so remote players only see local physics motion and do not see other players' takeoff/double-jump/bullet-jump VFX unless a lightweight movement cue or replicated `AsuraMoveState` attribute is added.

### 5.5 Double Jump

- **Code location:** `MovementController.luau:112-118`, `MovementEffects.luau:82-84,111-119` (`0.4 s` waist flip only, no particles). **Current quality:** Q0.
- **Move data:** One midair jump (`DoubleJumpUp = 50`, `DoubleJumpForward = 25`), also the core counter to perilous ground sweeps.
- **Reference beat:** `ref08` 1.2 s (single crisp air-kick `wind_ring` under the feet) + `ref01` 1.7 s (neutral pale air curl). Clearly distinguishes a double jump from a normal jump.
- **Readability:** A crisp `3.2 stud` horizontal pale-jade wind ring snaps flat under the boots as the player flips, confirming the midair jump and sweep-clear height immediately.
- **Layer table (particle cap: 8):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Dash` + `Kit.ShockRing` | `wind_ring`, `wind_arcs` | `#EFFFF8`, `#B7C6CA`, `#5FE0B9` faint rim | 1.2 to 3.4 horizontal air-step ring | 0.24 |
| +0.02 | `Kit.Drift` | `lotus_petal_4x4`, `spark_streak` | `#EFFFF8`, `#B7C6CA` | 4 wind streaks + 4 pale motes | 0.30 |

- **Screen and camera:** None.
- **Sound beats:** `0.00 s` light snappy midair step-kick whoosh (higher pitch than grounded jump).
- **Client hook:** `MovementEffects.Launch(root, false)` (`MovementEffects.luau:82`). Remote-player visibility shares the `AsuraMoveState` gap noted in **5.4**.

### 5.6 Landing

- **Code location:** `Footsteps.luau:48`, `MovementController.luau:136-137`, `CombatRules.luau:1130` (`LandingRecoverySeconds = 0.167 s` after aerial attack). **Current quality:** Q0 (footstep sound only, no dust).
- **Move data:** Triggered when `grounded` flips `false -> true` in `MovementController.Step`; scale dust by downward impact velocity (`|vy| > 24` normal landing, `|vy| > 55` hard drop).
- **Reference beat:** `ref01` 2.4 s (flat floor dust ring and low smoke puffs, non-emissive).
- **Readability:** Clean low dust ring around the boots grounds every jump and aerial drop without blinding the camera.
- **Layer table (normal landing cap: 6; hard drop cap: 12):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.ToonSmoke` | `smoke_toon_4x4` | surface-matched `#877151` / `#B7C6CA` (LightEmission 0) | 2.0 (normal, 6 puffs) or 4.0 (hard, 10 puffs) | 0.28 / 0.42 |
| 0.00 (hard drop only) | `Kit.ShockRing` | `wind_arcs` | `#B7C6CA`, `#252B30` | 3.6 flat air puff (2 arcs) | 0.20 |

- **Screen and camera:** None on normal landing; on hard drop (`|vy| > 55`), micro-thump `0.18 studs` (`0.10 s`).
- **Sound beats:** `0.00 s` surface-matched boot thud (soft tap on short jump, heavy crunch + cloth settle on hard drop).
- **Client hook:** Track `wasGrounded -> grounded` transition + pre-impact `root.AssemblyLinearVelocity.Y` in `MovementController.Step`. No missing server fields for local client; remote clients can detect `Humanoid.FloorMaterial` change.

### 5.7 Slide

- **Code location:** `MovementController.luau:87-98,145-159`, `MovementEffects.luau:68-78,107` (foot dust emitter rate 35 while sliding grounded). **Current quality:** Q1.
- **Move data:** `SlideBoost = 1.4`, `SlideFriction = 14`, `SlideMaxSpeed = 95`, `SlideMinSpeed = 8`, `SlideHipDrop = 0.6`.
- **Reference beat:** `ref07` 1.2 to 1.5 s (chunky lit ground skid dust clouds trailing behind the boots) + `ref01` 1.7 s (thin low wind streaks along the thighs).
- **Readability:** Upgrades the basic smoke emitter to cel-shaded `smoke_toon_4x4` skid clouds plus occasional stone/gravel friction sparks when sliding fast (`SlideSpeed > 40`).
- **Layer table (continuous while sliding grounded; live cap: 12 particles):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 to slide end | `Kit.ToonSmoke` | `smoke_toon_4x4` | surface-matched `#877151` / `#B7C6CA`, `#252B30` base | 1.2 to 2.2 (rate 18/s, cap 10) | 0.35 per puff |
| 0.00 to slide end (speed > 40) | `Kit.Sparks` | `spark_streak` | `#FFF3DC`, `#D18A56` (stone only) | 0.35 (rate 6/s, cap 4) | 0.16 per spark |

- **Screen and camera:** Keeps existing `Camera:SetMovement(false, true, turn)` lean. No shake or flash.
- **Sound beats:** Continuous gravel/stone/snow slide scrape pitching down as `SlideSpeed` decays.
- **Client hook:** `MovementEffects.Step` (`state == "Sliding"`). Remote-player visibility shares the `AsuraMoveState` gap noted in **5.4**.

### 5.8 Glide

- **Code location:** `MovementController.luau:161-165`, `MovementEffects.luau:50-67,106` (two torso Trails + camera lean). **Current quality:** Q1.
- **Move data:** Hold Jump/Aim midair (`GlideFallSpeed = 6`, `GlideDuration = 3.5 s`). Core counter to boss shockwaves (`BloodWave`, `GuandaoSkyfall`, `MeteorPounce`).
- **Reference beat:** `ref01` 1.7 to 2.2 s (soft translucent air ribbons) + `ref09` 13.4 s (sparse drifting lotus petals). Upgrades the plain twin trails to inked silk-wind ribbons and a faint entry updraft ring.
- **Readability:** Entry pops a clean `3.5 stud` updraft ring under the player so allies and bosses' spectators see the player caught air; while gliding, two `ribbon_band` trails and sparse petals mark remaining airtime and fade out over the last `0.5 s` of `GlideDuration`.
- **Layer table (entry + continuous glide; live cap: 8 particles):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 (glide start) | `Kit.ShockRing` | `wind_ring` | `#EFFFF8`, `#B7C6CA`, `#5FE0B9` faint | 3.5 horizontal cushion ring | 0.25 |
| 0.00 to +3.50 | `Kit.Dash` (2 shoulder trails) + `Kit.Drift` | `ribbon_band`, `lotus_petal_4x4` | `#EFFFF8`, `#B7C6CA`, `#5FE0B9` | 0.35 trails + 4/s drifting petals (cap 8) | up to 3.50 |

- **Screen and camera:** Keeps existing `Camera:SetMovement(true, false, turn)` subtle lean.
- **Sound beats:** `0.00 s` soft canopy air-catch whoosh; gentle steady mountain wind rustle while gliding.
- **Client hook:** `MovementEffects.Step` (`state == "Gliding"`). Remote-player visibility shares the `AsuraMoveState` gap noted in **5.4**.

### 5.9 Bullet Jump (Slide into Jump)

- **Code location:** `MovementController.luau:102-108`, `MovementEffects.luau:82-102` (18 neon wind parts, `FOV +10`, impulse `0.12`, `0.5 s` roll). **Current quality:** Q2 (best movement effect today).
- **Move data:** `BulletSpeed = 75 studs/s`, `0.5 s` body spin.
- **Reference beat:** `ref08` 1.1 to 1.4 s (3 concentric `wind_ring` launch tunnel rings) + `ref01` 4.9 s (compact forward speed cone). Replaces the 18 neon rectangles in `MovementEffects.luau:88-101` with a clean `VfxKit` ink-and-wind burst.
- **Readability:** Clear spiral launch cone, 3 expanding `wind_ring` wakes, and a crisp takeoff dust puff sell the `75 studs/s` burst cleanly.
- **Layer table (particle cap: 18):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Dash` | `dash_cone`, `wind_ring` | `#EFFFF8`, `#B7C6CA`, `#5FE0B9`, `#252B30` | 6.5 launch cone + 3 rings (3.0 to 5.2, 0.05 s apart) | 0.30 |
| 0.00 | `Kit.ToonSmoke` + `Kit.Sparks` | `smoke_toon_4x4`, `spark_streak`, `lotus_petal_4x4` | `#877151`, `#EFFFF8`, `#5FE0B9` | 6 takeoff dust + 8 wind streaks + 4 petals | 0.38 |

- **Screen and camera:** Keeps `MovementEffects.luau:86` light impulse (`0.12`, `< 0.2 studs`, decay `0.10 s`). Trim `FovPunch` from `+10` down to `+4 deg` (returning over `0.25 s`, zero in reduced-motion) to respect rule 12 restraint on frequent traversal moves.
- **Sound beats:** `0.00 s` crisp pressurized air-pop and spiraling cloth-wind rush.
- **Client hook:** `MovementEffects.Launch(root, true)` (`MovementEffects.luau:82`). Remote-player visibility shares the `AsuraMoveState` gap noted in **5.4**.

### 5.10 Wall Run / Climb / Grapple

- **Code location:** Not present in code (`MOVE_INVENTORY.md:208`). **Current quality:** Q0.
- **Status:** Mechanic does not exist in `src/`. Do not author or wire VFX until the locomotion mechanic is designed and implemented.

### 5.11 Travel / Portal / Altar Travel

- **Code location:** `OverworldService.luau:444`, `SanctuaryService.luau:333,349` (`PortalTransit`), `WorldService.luau:964` (`AltarTravel`), `InterfaceController.luau:1258,1343` (screen fade + banner/toast only). **Current quality:** Q0.
- **Move data:** `PortalTransit` carries `{ to, name, fade }`; `AltarTravel` carries `{ from, to }`.
- **Reference beat:** `ref04` 2.8 to 4.0 s (vertical bronze-gold seal ring with inner spiral) + `ref09` 13.4 s (drifting lotus petals and incense smoke on departure and arrival).
- **Readability:** Departure wraps the player in a rising `4.5 stud` jade-gold incense vortex and floating talismans during the fade; arrival unfolds a matching ground seal and dissipating mist ring so bystanders see someone arrive cleanly rather than popping in.
- **Layer table (departure and arrival, each `0.65 s`; particle cap: 24):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.GroundPlate` + `Kit.Vortex` | `seal_decal_inked`, `swirl_shell` (on a dome, sphere or sleeve mesh; `swirl_shell_card` on any card, Beam or billboard) | `#252B30`, `#877151`, `#FFD27A`, `#5FE0B9` | 5.0 floor seal + 4.5 rising swirl | 0.65 |
| +0.05 | `Kit.Drift` + `Kit.ToonSmoke` | `talisman_4x4`, `lotus_petal_4x4`, `smoke_wisp_4x4` | `#FFFBEA`, `#5FE0B9`, `#B7C6CA` | 8 talismans + 10 petals + 6 incense wisps | 0.90 |

- **Screen and camera:** Keeps existing `InterfaceController:Transition(fade, name)`. No flash frame or shake.
- **Sound beats:** Departure: soft incense wind rise and distant temple bell harmonic. Arrival: warm bronze chime and gentle settling breeze.
- **Client hook:** `PortalTransit` and `AltarTravel` cues (`InterfaceController.luau:1258,1343`). **Missing client data:** Both cues fire with `cue.Source == own` handled only for the local player and omit departure coordinates `ox, oy, oz`; send `fromPos` and `toPos` (and broadcast to nearby players) so other players see the departure and arrival portals cleanly.

### 5.12 Lift, Mist / Ravine Return, and Sanctuary Catch

- **Code location:** `LiftService.luau`, `CampaignBounds.luau:44` (`MistReturn`), `MonasteryBounds.luau:63` (`RavineReturn`), `SanctuaryService.luau:379` (`SanctuaryCatch`), `InterfaceController.luau:1353-1358` (toasts only). **Current quality:** Q0.
- **Move data:** Bounds catches return a fallen player safely to the bridge, safe ground, or bonfire; lifts carry players vertically on stone platforms.
- **Reference beat:** `ref08` 1.9 to 2.3 s (soft cold mountain mist and 4-point cross-star sparkle dissolve). Gentle, calm, and non-violent.
- **Readability:** On any bounds return (`MistReturn`, `RavineReturn`, `SanctuaryCatch`), a `6.0 stud` cold mist cushion blooms under the player's feet as they reappear; on lift start/stop, a small low stone-dust ring puffs at the platform edges.
- **Layer table (bounds return; particle cap: 16):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.ToonSmoke` + `Kit.ShockRing` | `smoke_wisp_4x4`, `wind_ring` | `#B7C6CA`, `#EFFFF8` | 6.0 mist cushion (10 wisps) + soft ring | 0.85 |
| +0.05 | `Kit.Sparks` | `cross_star_inked`, `lotus_petal_4x4` | `#EFFFF8`, `#B7C6CA` | 6 mist motes | 0.80 |

- **Screen and camera:** None.
- **Sound beats:** `0.00 s` soft mountain mist swell and quiet wooden chime.
- **Client hook:** `MistReturn`, `RavineReturn`, `SanctuaryCatch` cues in `InterfaceController.luau:1353-1358`. **Missing client data:** `LiftService.luau` sends no client cue on lift departure/arrival (optional low-priority cue `LiftMove` if platform edge dust is wanted).

### 5.13 Enemy Gap Closers (Inventory Cross-Reference)

- **Code location:** `BossRoster.luau:60`, `BossMotion.luau`. **Current quality:** Q0.
- **Status:** Boss-owned moves. Full specs (takeoff dust, lunge `wind_ring` wake, Baize pillar dive, Wu shadow-step departure/arrival slits) are defined in `outputs/research/vfx-standards/specs/BOSSES.md` (sections 1.8, 1.11, 2.1, 4.4, 7.1, 9).

---

## 6. Feedback and World (19 inventory rows)

Progression, world interaction, and combat status effects. Everyday feedback beats follow rule 12 (clean screen, world flashes only, short decay). UI-only items (`Damage numbers`, `Boss HUD banners`, `Objective waypoint`) note where world VFX stops and UI owns the read.

### 6.1 Level Up

- **Code location:** `WorldService.luau:906` (`LevelUp` cue `{ attribute }`), `InterfaceController.luau:1260` (toast only). **Current quality:** Q0.
- **Move data:** Fires at an altar when the player levels an attribute.
- **Reference beat:** `ref04` 11.8 to 14.2 s (sacred gold column and rising 4-point sparkles, scaled down to a calm `6.0 stud` temple blessing around the kneeling player).
- **Readability:** A warm sacred-gold and jade ring expands at the player's knees as a thin vertical ribbon of golden light and lotus petals rises `14 studs`, celebrating the level-up without blinding the altar menu.
- **Layer table (particle cap: 24):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.GroundPlate` + `Kit.ShockRing` | `seal_decal_inked`, `shock_ring_inked` | `#252B30`, `#877151`, `#FFD27A` | 6.0 floor ring | 1.10 |
| +0.04 | `Kit.Pillar` (slender blessing column) | `energy_strip`, `ribbon_band` | `#FFFBEA` core, `#FFD27A` gold, `#5FE0B9` outer thread | 2.6 diameter x 14 height | 0.85 |
| +0.06 | `Kit.Sparks` + `Kit.Drift` | `cross_star_inked`, `lotus_petal_4x4` | `#FFFBEA`, `#FFD27A`, `#5FE0B9` | 16 rising star glints + 8 petals | 1.30 |

- **Screen and camera:** Clean screen (altar UI is open). No flash frame, no shake.
- **Sound beats:** `0.00 s` deep warm bronze monastery bell note followed by an ascending harmonic shimmer.
- **Client hook:** `LevelUp` cue `{ attribute }` in `InterfaceController.luau:1260`. All required fields exist.

### 6.2 Essence Gain on Kill

- **Code location:** `EnemyDissolve.luau:52-62` (gold neon ball rising 5 studs + PointLight). **Current quality:** Q2.
- **Move data:** Fires at `+0.85 s` (or `DeathFadeAt`) when an enemy model burns away (`AsuraDissolve` attribute).
- **Reference beat:** `ref04` 13.8 to 14.4 s (crisp 4-point gold sparkles) + `ref08` 1.1 s (small luminous orb with delicate trail). Upgrades the plain neon ball into a curved golden Essence mote that arcs toward the player who earned it.
- **Readability:** Bright sacred-gold orb (`#FFFBEA` core, `#FFD27A` halo) rises from the ash, trails a thin `ribbon_band`, and dissolves in 6 gold star glints.
- **Layer table (particle cap: 12):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 (at burn-away) | `Kit.Orb` | `glow_disc`, `flare4`, `ribbon_band` | `#FFFBEA` core, `#FFD27A` rim, `#877151` tail | 1.1 orb rising 5.5 studs (curving gently toward killer) | 1.10 |
| +0.05 | `Kit.Sparks` | `cross_star_inked`, `spark_streak` | `#FFFBEA`, `#FFD27A` | 0.35 (12 twinkling motes) | 0.90 |

- **Screen and camera:** None.
- **Sound beats:** `0.00 s` soft high resonant gold chime as the wisp lifts.
- **Client hook:** `AsuraDissolve` attribute in `EnemyDissolve.luau:87`. Optional: set `AsuraKillerId` attribute on the dissolving model if the wisp should arc directly into the killer's torso instead of rising straight up.

### 6.3 Essence Lost / Reclaimed

- **Code location:** `WorldService.luau:742` (`EssenceRecovered`), `WorldService.luau:768` (`EssenceLost`), `InterfaceController.luau:1270-1273` (DeathNote / toast only). **Current quality:** Q0.
- **Move data:** On player death, dropped Essence waits at the stain; touching it fires `EssenceRecovered { amount }`.
- **Reference beat:** `ref04` 13.8 to 14.4 s (calm pulsing gold-jade lantern motes at the drop marker, snapping inward into a crisp reclaim burst).
- **Readability:** Dropped Essence sits as a readable `2.2 stud` floating gold-and-ink talisman wisp over a small floor seal (`seal_decal_inked`); reclaiming it draws the wisp into the player's chest with a gold shock ring and 14 rising star glints.
- **Layer table (reclaim burst; particle cap: 18):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 (reclaim) | `Kit.Gather` + `Kit.ShockRing` | `ribbon_band`, `shock_ring_inked` | `#FFFBEA`, `#FFD27A`, `#5FE0B9`, `#252B30` | 4.5 pulling inward to chest + 4.0 ring | 0.45 |
| +0.05 | `Kit.Sparks` + `Kit.Drift` | `cross_star_inked`, `lotus_petal_4x4` | `#FFFBEA`, `#FFD27A` | 12 star glints + 6 petals | 0.85 |

- **Screen and camera:** Clean screen. Brief warm `PointLight` (`Brightness = 1.8`, eases over `MinRamp`, `0.50 s`).
- **Sound beats:** `0.00 s` warm inward wind sweep and clear golden temple chime.
- **Client hook:** `EssenceLost` and `EssenceRecovered` cues in `InterfaceController.luau:1270-1273`. **Missing client data:** `EssenceLost` does not send the world drop coordinates `{ x, y, z }` if the client wants to render a `VfxKit` ground marker independently of server parts.

### 6.4 Material Pickup

- **Code location:** `LootService.luau:68`, `WorldService.luau:439` (`MaterialFound` `{ material, count }`), `InterfaceController.luau:1364` (toast only). **Current quality:** Q0.
- **Move data:** Fires when looting ore, talisman materials, or enemy drops.
- **Reference beat:** `ref04` 14.5 s (tiny crisp 4-point sparkle) + `ref08` 1.9 s (2 to 3 clean geometric glints). Fast and unobtrusive.
- **Readability:** Brief bronze-gold sparkle pop at the player's hand/chest confirms a material entered inventory without pulling eyes off nearby enemies.
- **Layer table (particle cap: 8):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Flare` + `Kit.Sparks` | `cross_star_inked`, `spark_streak` | `#FFFBEA`, `#FFD27A`, `#877151` | 1.8 quick glint + 8 rising motes | 0.45 |

- **Screen and camera:** None.
- **Sound beats:** `0.00 s` crisp dry metallic ore clink or parchment rustle.
- **Client hook:** `MaterialFound` cue `{ material, count }` in `InterfaceController.luau:1364`. Optional: add `position` if loot drops should burst at the chest/corpse spot rather than the player's torso.

### 6.5 Weapon Reinforced

- **Code location:** `ForgeService.luau:33` (`WeaponReinforced` `{ weapon, level }`), `GameFeelController.luau:278` (anvil sound), `InterfaceController.luau:1361` (banner). **Current quality:** Q0 (sound + banner only).
- **Move data:** Fires beside Master Smith Gao when upgrading a weapon (`+1` to max).
- **Reference beat:** `ref01` 0.7 s (amber-gold forge spark pop) + `ref04` 15.9 s (tight bronze-gold horizontal glint along the weapon).
- **Readability:** A burst of bright forge embers, a tight bronze shock ring, and a crisp white-gold blade glint flash around the player's weapon right on the anvil strike.
- **Layer table (particle cap: 24):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Flare` + `Kit.ShockRing` | `lens_streak`, `shock_ring_inked` | `#FFF3DC`, `#FFB066`, `#877151`, `#252B30` | 6.0 glint + 4.5 forge ring | 0.25 |
| +0.02 | `Kit.Sparks` + `Kit.ToonSmoke` | `spark_streak`, `smoke_toon_4x4` | `#FFF3DC`, `#FFB066`, `#D18A56`, `#252B30` | 18 hot anvil sparks + 6 quenching steam puffs | 0.65 |

- **Screen and camera:** World flash only (`PointLight` peak `0.10 s`), tiny `0.18 stud` anvil thump (`0.10 s`).
- **Sound beats:** `0.00 s` existing `AnvilHammer` ring (`GameFeelController.luau:279`) plus a short quenching steam hiss (`+0.12 s`).
- **Client hook:** `WeaponReinforced` cue `{ weapon, level }` in `GameFeelController.luau:278`. All required fields exist.

### 6.6 Altar Rest / Bonfire

- **Code location:** `WorldService.luau:848` (`AltarRest` `{ altar, name }`), `SanctuaryBonfire.luau:37` (static fire emitter + light), `InterfaceController.luau:1254` (banner + altar menu). **Current quality:** Q1 (no kindle burst).
- **Move data:** `RestDuration = 1.6 s` (`CombatSettings.luau:72`), clears injuries, permanent deficit, and refills gourds.
- **Reference beat:** `ref07` 1.7 to 2.2 s (warm stylized ember flame surge, scaled down and softened) + `ref04` 14.0 s (rising warm sparkles and petals).
- **Readability:** Resting sends a calm golden-ember kindle wave (`10.0 studs`) outward from the bonfire/altar while a gentle jade-gold mending mist wraps the player, showing full restoration clearly.
- **Layer table (kindle burst on rest; particle cap: 28):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.ShockRing` + `Kit.GroundPlate` | `shock_ring_inked`, `seal_decal_inked` | `#FFF3DC`, `#FFB066`, `#877151`, `#252B30` | 2.0 to 10.0 warm kindle wave | 0.85 |
| +0.05 | `Kit.Pillar` (soft altar flame lift) | `flame_sheet_inked`, `smoke_wisp_4x4` | `#FFF3DC`, `#FFB066`, `#D18A56` | 3.2 diameter x 8.0 gentle flare | 0.90 |
| +0.08 | `Kit.Sparks` + `Kit.Drift` | `spark_streak`, `cross_star_inked`, `lotus_petal_4x4` | `#FFB066`, `#FFD27A`, `#5FE0B9` | 16 rising embers + 6 mending star motes + 6 petals | 1.40 |

- **Screen and camera:** Clean screen (altar UI opens). Gentle warm `PointLight` swell (`+2.0` brightness over `MinRamp`, `1.2 s`).
- **Sound beats:** `0.00 s` deep warm flame whoosh and resonant sanctuary bell hum; `+0.30 s` soft crackling hearth settle.
- **Client hook:** `AltarRest` cue `{ altar, name }` in `InterfaceController.luau:1254`. Optional: pass altar world `position` so the kindle wave centers on the shrine hearth rather than the player's root.

### 6.7 Gourd Refilled

- **Code location:** `WorldService.luau:2002` (`GourdRefilled` `{ charges }`), `InterfaceController.luau:1366` (toast only). **Current quality:** Q0.
- **Move data:** Fires when gourd charges replenish on rest or reward.
- **Reference beat:** `ref06` 2.9 s (tiny crisp jade sparkle burst). Small and clean so it layers softly beside `AltarRest` or `MinibossReward`.
- **Readability:** A compact `1.8 stud` jade-gold ripple and 6 rising motes at the player's hip gourd show the flask refilled.
- **Layer table (particle cap: 8):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.ShockRing` + `Kit.Sparks` | `shock_ring_broken`, `cross_star_inked` | `#EFFFF8`, `#5FE0B9`, `#FFD27A` | 1.8 hip ripple + 8 rising jade motes | 0.50 |

- **Screen and camera:** None.
- **Sound beats:** `0.00 s` clear liquid-pouring chime and cork click.
- **Client hook:** `GourdRefilled` cue `{ charges }` in `InterfaceController.luau:1366`. All required fields exist.

### 6.8 Fog Gate Sealed / Route Opened

- **Code location:** `WorldService.luau:1277` (`FogGateSealed` `{ gate, boss, title, participants }`), `RouteGates.luau:66` (`RouteOpened` `{ place }`), `InterfaceController.luau:1274,1359` (HUD/toast only). **Current quality:** Q0.
- **Move data:** `FogGateSealed` locks an arena entry when a boss fight starts; `RouteOpened` lifts a progression bar/gate permanently.
- **Reference beat:** `ref09` 1.1 to 1.8 s (vertical dark-ink and crimson/jade calligraphy barrier curtain) for `FogGateSealed`; `ref04` 13.8 s (sacred gold seal dissolving into rising sparkles and talismans) for `RouteOpened`.
- **Readability:** `FogGateSealed` draws a translucent sumi-ink and crimson fog curtain (`smoke_wisp_4x4` + `talisman_4x4` seal band) across the gate opening so players see the locked boundary in world space; `RouteOpened` shatters the bar's bronze seal with 14 gold sparks and drifting talismans.
- **Layer table (`FogGateSealed` curtain + `RouteOpened` break; particle cap: 20):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 (`FogGateSealed`) | `Kit.ToonSmoke` + `Kit.Drift` | `smoke_wisp_4x4`, `talisman_4x4`, `brush_stroke` | `#252B30`, `#9E4041`, `#877151` | gate-width x 12 tall ink mist curtain (12 wisps + 4 hanging seal strips) | until fight ends |
| 0.00 (`RouteOpened`) | `Kit.ShockRing` + `Kit.Sparks` | `seal_decal_inked`, `cross_star_inked`, `talisman_4x4` | `#252B30`, `#FFD27A`, `#FFFBEA` | 8.0 breaking gate seal + 14 gold sparkles + 6 drifting talismans | 1.20 |

- **Screen and camera:** Clean screen (rule 12). On `RouteOpened` nearby: subtle `0.20 stud` stone bar thump (`0.14 s`).
- **Sound beats:** `FogGateSealed`: heavy low wind seal hiss and dull iron lock. `RouteOpened`: scraping timber/stone bar lift and clear warm bronze chime.
- **Client hook:** `FogGateSealed` and `RouteOpened` cues (`InterfaceController.luau:1274,1359`). **Missing client data:** Neither cue sends the gate's world `position` or `size`/`yaw`, so clients cannot place the curtain or unlock burst on the physical gate without adding `{ x, y, z, yaw, width }` to both payloads.

### 6.9 Miniboss Reward and Signature Unlocked

- **Code location:** `WorldService.luau:1498` (`MinibossReward` `{ mob, banner, essence, gourd, max }`), `WorldService.luau:441` (`SignatureUnlocked` `{ weapon }`), `InterfaceController.luau:1368`, `MasteryEffects.luau:8` (banners only). **Current quality:** Q0.
- **Move data:** One-time triumph beats for downing an optional miniboss or hitting Mastery V on a weapon.
- **Reference beat:** `ref04` 13.8 to 14.4 s (sacred gold burst ring, rising star sparkles, and drifting lotus petals). Distinct from boss victory by keeping it compact around the player (`7.0 studs`).
- **Readability:** A warm sacred-gold ring (`seal_decal_inked`), rising `cross_star_inked` glints, and drifting lotus petals frame the player as the banner appears.
- **Layer table (particle cap: 26):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.GroundPlate` + `Kit.ShockRing` | `seal_decal_inked`, `shock_ring_inked` | `#252B30`, `#877151`, `#FFD27A`, `#FFFBEA` | 7.0 triumph seal + expanding ring | 1.20 |
| +0.05 | `Kit.Sparks` + `Kit.Drift` | `cross_star_inked`, `lotus_petal_4x4`, `talisman_4x4` | `#FFFBEA`, `#FFD27A`, `#5FE0B9` | 14 gold sparkles + 8 petals + 4 talismans | 1.40 |

- **Screen and camera:** Clean screen (banner owns the HUD layer). No flash frame.
- **Sound beats:** Existing `HudKit.Sounds.Objective` chime (`InterfaceController.luau:1374`) layered with a deep warm bronze bell strike.
- **Client hook:** `MinibossReward` (`InterfaceController.luau:1368`) and `SignatureUnlocked` (`MasteryEffects.luau:8`). All required fields exist.

### 6.10 Objective Complete / Waypoint

- **Code location:** `ObjectiveController.luau`, `WaypointMarker.luau` (gold diamond GUI + distance). **Current quality:** Q0 (UI marker, not world VFX).
- **Move data:** Guides the player to world sites and marks objective completion.
- **Reference beat:** `ref04` 14.5 s (quiet pinpoint star glint). Keep the waypoint HUD-led so the world does not fill with artificial beams; add only one tiny subtle `cross_star_inked` shimmer pulse at the objective destination when an objective completes.
- **Readability:** Unobtrusive gold sparkle pulse (`4.0 studs`) on objective completion, respecting UI ownership.
- **Layer table (on objective complete; particle cap: 10):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.Flare` + `Kit.Sparks` | `cross_star_inked`, `flare4` | `#FFFBEA`, `#FFD27A` | 3.5 subtle star pulse + 10 motes | 0.90 |

- **Screen and camera:** None.
- **Sound beats:** Quiet bronze bell note on completion.
- **Client hook:** `ObjectiveController.luau` local state transition (no server cue changes needed).

### 6.11 Bleed Proc

- **Code location:** `CombatRules.luau:56,1611-1626` (`BleedProc` event when bleed reaches `100`, dealing `15%` effective max HP burst), `GameFeelController.luau:185,219-235` (shared blood burst + popup). **Current quality:** Q1 (no bleed buildup cue, no distinct proc burst).
- **Move data:** Triggers when `defender.Bleed >= 100`, deals `15%` max HP (`50%` permanent deficit), resets bleed to 0 (`CombatSettings.luau:76-84`).
- **Reference beat:** `ref01` 0.2 to 0.5 s (sharp crimson cross-burst and spinning blood-ink slash) + `ref01` 3.1 s (dark opaque droplets). Clearly bigger and darker-crimson than an ordinary flesh hit.
- **Readability:** A distinct deep-crimson and black-red X-burst (`slash_line_core` + `blood_drop`) erupts from the victim's torso on proc, while a faint 2-particle crimson drip warns when bleed buildup exceeds `65%`.
- **Layer table (proc burst cap: 24; high-buildup drip cap: 3):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 (on `BleedProc`) | `Kit.CrossFlash` + `Kit.Flare` | `slash_line_core`, `impact_star_inked` | `#1A0B0E` core, `#FF3B4E` rim, `#FFE3E6` spark | 5.2 crimson rupture X + 4.0 burst | 0.12 |
| 0.00 | `Kit.Sparks` + `Kit.GroundPlate` | `blood_drop`, `ink_splash` | `#1A0B0E`, `#9E4041`, `#FF3B4E` | 20 heavy blood droplets + 4.5 floor splat | 0.40 / 2.40 |
| High buildup (`Bleed >= 65%`) | `Kit.Sparks` | `blood_drop` | `#9E4041`, `#1A0B0E` | 0.35 slow drip (rate 3/s, cap 3) | while `Bleed >= 65` |

- **Screen and camera:** World flash only (rule 12). On proc (victim and attacker clients): shake `0.32 studs` over `0.16 s`, `0.05 s` hitstop.
- **Sound beats:** `0.00 s` wet visceral artery-snap and low crimson hiss.
- **Client hook:** `CombatRules` event `"BleedProc"` (`GameFeelController.luau:185`). **Missing client data:** `Snapshot` does not replicate `Bleed` buildup percentage for other entities (only own HUD if exposed), so the `>= 65%` warning drip requires replicating `Bleed` (or a `BleedHigh` boolean) on snapshots; the proc burst itself needs no missing fields.

### 6.12 Burn (Spell and Infusion DoT)

- **Code location:** `SpellEffects.luau:35-38,137-141` (`burns` table, 1 to 5 stacks, ticks every `1.0 s` for `4.0 s`), `CombatRules.luau:930-934,1605` (infusion burn). **Current quality:** Q0 (no VFX at all).
- **Move data:** Active for `4.0 s`, deals `Stacks * 2` damage per second (spell burn) or `BurnRate` (infusion burn).
- **Reference beat:** `ref07` 3.4 to 4.2 s (tight clinging blade/body flames and rising sparks, scaled down to torso flames that never hide enemy weapon arms).
- **Readability:** Curling stylized ember tongues (`flame_strip`) and rising ash embers cling to the burning target's torso and shoulders, scaling density from 1 stack (light wisps) to 5 stacks (brisk ember flames), plus a tiny spark pop on each `1.0 s` tick.
- **Layer table (continuous over `4.0 s`; live cap: 8 at 1 stack, 14 at 5 stacks):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 to +4.00 | `Kit.ToonSmoke` + `Kit.Sparks` | `flame_strip`, `smoke_wisp_4x4`, `spark_streak` | `#FFF3DC`, `#FFB066`, `#FF3B4E`, `#252B30` | 1.6 clinging flame licks + rising embers (rate 6 to 14/s) | until `BurnUntil` |

- **Screen and camera:** None.
- **Sound beats:** Quiet continuous dry fire crackle on the burning actor; soft singe pop on each tick.
- **Client hook:** **No client hook exists today.** Neither `SpellEffects.luau:35-38` nor `CombatRules.luau:1605` replicates burn state to clients. **Missing client data:** Set replicated model attributes `BurnUntil` (server timestamp) and `BurnStacks` (1 to 5) whenever burn is applied, refreshed, or cleared.

### 6.13 Root

- **Code location:** `SpellEffects.luau:34` (`target.Model:SetAttribute("RootUntil", target.Fighter.RootUntil)`), `MovementController.luau:70`. **Current quality:** Q0 (no VFX at all).
- **Move data:** Locks movement and dashes for up to `2.0 s` (`SpellSchema.luau:66`, used by `GraveTendrils`).
- **Reference beat:** `ref04` 9.8 to 11.4 s (tight ankle shackle lock) + `ref08` 0.5 s (small dark spike snare around the boots).
- **Readability:** Crucial gameplay tell: a tight `2.6 stud` dark-ink seal (`seal_decal_inked`) and 4 crossed ink-and-bone tendril spikes clamp around the victim's ankles for the exact duration of `RootUntil`, shattering cleanly when root expires.
- **Layer table (active until `RootUntil`; live cap: 8 particles):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 to `RootUntil` | `Kit.GroundPlate` + `Kit.Shards` | `seal_decal_inked`, `shard_a_inked`, `ink_wisp` | `#1A0B0E`, `#252B30`, `#9E4041`, `#FF3B4E` | 2.6 ankle seal + 4 low 2.2-stud crossed snare spikes | until `RootUntil` |
| At root expiry | `Kit.Sparks` | `shard_a_inked`, `ink_wisp` | `#252B30`, `#9E4041` | 8 snapping ink splinters | 0.28 |

- **Screen and camera:** None.
- **Sound beats:** `0.00 s` tight snapping wood-and-bone clamp; at expiry, dry brittle snap release.
- **Client hook:** `RootUntil` model attribute is already replicated by `SpellEffects.luau:34`! Watch `GetAttributeChangedSignal("RootUntil")` on all entities in `GameFeelController`. No missing fields.

### 6.14 Stun / Hitstun (Status Summary)

- **Code location:** `FighterAnimations.luau:630`, `CombatRules.luau:664-681`. **Current quality:** Q0.
- **Reference beat / Layer table / Screen and camera / Sound beats / Client hook:** Light and heavy hitstun foot-skid/air-recoil cues are specified in **3.14.11**; `StanceBroken` (`2.50 s` Deathblow chest glint) is specified in **3.14.12**; `StaminaBroken` (`1.40 s` winded sweat/breath cue) is specified in **6.16**.

### 6.15 Injury Tiers (Head / Torso / Limbs)

- **Code location:** `CombatRules.luau:57,771-786` (`InjuryTier` event with `Region` and tier index 1 to 3), `CombatFeedback.luau:37-39,115-135` (head blur, red vignette, FOV clamp, camera sway). **Current quality:** Q2 (head screen state only; torso/arm/leg trauma tier rises have no world cue).
- **Move data:** Tiers `Impaired`, `Injured` (persistent until shrine), `Severe` across `Head`, `Torso`, `LeftArm`, `RightArm`, `LeftLeg`, `RightLeg` (`CombatSettings.luau:324-373`).
- **Reference beat:** `ref01` 0.2 s (brief directional crimson fracture spark at the injured limb) + `ref04` 14.5 s (very subtle ink-red seam glint). Keep persistent world particles off so gameplay never turns noisy; fire a one-shot crisp trauma flash on the injured region when a tier rises (`InjuryTier` event).
- **Readability:** When an arm, leg, torso, or head crosses into `Impaired`, `Injured`, or `Severe`, a tight `2.2 stud` crimson-ink fracture flash snaps on that body region so both fighters see the limb trauma take effect. Head trauma keeps its existing screen blur/vignette in `CombatFeedback.luau:115-135`.
- **Layer table (one-shot on tier rise; particle cap: 10):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 (on `InjuryTier`) | `Kit.Flare` + `Kit.Sparks` | `crack_decal_glow`, `blood_drop`, `spark_streak` | `#1A0B0E`, `#9E4041`, `#FF3B4E` | 2.2 burst on injured limb + 8 droplets/sparks | 0.30 |

- **Screen and camera:** Keeps existing `CombatFeedback.luau:115-135` head concussion blur/vignette/sway (respects `EffectsPreference`). No extra screen flash on limb tier rise.
- **Sound beats:** `0.00 s` crisp muffled bone-crack / joint-strain snap.
- **Client hook:** `CombatRules` event `"InjuryTier"` (`Target`, `Value = tierIndex`, `Region = "Head" | "Torso" | "LeftArm" | "RightArm" | "LeftLeg" | "RightLeg"`). `GameFeelController.luau` does not handle `"InjuryTier"` yet; hook it there. No missing fields.

### 6.16 Stamina Break and Rally

- **Code location:** `CombatRules.luau:58,664-673` (`StaminaBreak`, `StaminaBroken = 1.40 s`), `CombatRules.luau:55,745-755` (`Rally`). **Current quality:** Q0.
- **Move data:** `StaminaBreak` locks the fighter in `StaminaBroken` for `1.40 s` before recovering to `60%` stamina (`CombatSettings.luau:124,156`). `Rally` returns recoverable HP on strike-back (specified in **3.14.15**).
- **Reference beat:** `ref01` 1.7 s (dry neutral exhale mist) + `ref08` 1.9 s (pale downward steam wisps). Clearly distinct from crimson-gold `StanceBreak` (no Deathblow opening on stamina break).
- **Readability:** On `StaminaBreak`, a pale grey-slate ring snaps outward and tired pale breath mist curls downward from the shoulders across the `1.40 s` winded window so opponents see exhaustion without mistaking it for a Deathblow-ready posture break.
- **Layer table (`StaminaBreak`; `Rally` is specified in 3.14.15; particle cap: 12):**

| Time from hit (s) | VfxKit primitive | Textures (section 4) | Colour hexes | Size (studs) | Duration (s) |
|---|---|---|---|---|---|
| 0.00 | `Kit.ShockRing` | `shock_ring_broken` | `#B7C6CA`, `#252B30` (LightEmission 0) | 1.5 to 4.2 dull winded ring | 0.24 |
| 0.00 to +1.40 | `Kit.ToonSmoke` | `smoke_wisp_4x4` | `#B7C6CA`, `#877151` (LightEmission 0) | 1.6 drifting exhale wisps (rate 6/s, cap 8) | 1.40 |

- **Screen and camera:** Clean screen (rule 12). Light `0.22 stud` heavy-breath nudge (`0.12 s`) on the winded player's client.
- **Sound beats:** `0.00 s` sharp winded gasp and dull weight-drop rustle.
- **Client hook:** `CombatRules` event `"StaminaBreak"` (`Target = f.Id`). `GameFeelController.luau` does not handle `"StaminaBreak"` yet; hook it there. No missing fields.

### 6.17 Damage Numbers

- **Code location:** `CombatCallouts.luau:59-77` (`POPUP_TIME = 0.85 s`, `MAX_POPUPS = 16`). **Current quality:** Q1 (HUD BillboardGui text popups).
- **Status:** UI layer owned by `CombatCallouts.luau`, not a world `VfxKit` primitive. Keep crisp typography and `MAX_POPUPS = 16` cap; no world particles added to numbers so hit bursts stay readable.

### 6.18 Boss HUD Intro / Phase Banners

- **Code location:** `InterfaceController.luau:1274-1294`. **Current quality:** Q0 (UI banners).
- **Status:** UI layer owned by `InterfaceController.luau` (`game-ui`). World VFX for every boss intro and phase transition are specified in `outputs/research/vfx-standards/specs/BOSSES.md`.

### 6.19 Ambient World FX (Out of Scope)

- **Code location:** `MonasteryFx.luau`, `ArenaAsh.luau`, `WeatherController.luau`, `SanctuaryBonfire.luau`, `ShenLakeController.luau`. **Current quality:** Q2.
- **Status:** Static environment atmosphere, not move VFX (`MOVE_INVENTORY.md:235`). Leave unchanged unless a dedicated atmosphere pass is scheduled.

---

## NEW Textures and Missing Client Data

### NEW Textures Proposed (now drawn: the orchestrator added both at 18:21, so section 4 lists 80)

Only two new textures are needed for all 102 player-facing rows; every other beat uses the textures drawn before them in `work/vfx-kit/textures/`.

| Texture name | Description | Used by |
|---|---|---|
| `iron_chain_strip` | Dark iron chain links tiling along U, cel-lit with `#877151` highlight edge and `#252B30` shadow groove, for `Beam`, 512 x 128 | ChainScythe Lights (`3.7.1`), `Distant Snare` (`3.7.2`), `Reaper's Orbit` (`3.7.3`) |
| `blood_drop` | Tapered cel-shaded droplet with dark ink rim (`LightEmission = 0`), for `ParticleEmitter`, 256 x 256 | Flesh Hit (`3.14.5`), Counter Hit (`3.14.6`), Deathblow (`3.14.8`), Bleed Proc (`6.11`), Injury Tier (`6.15`) |

### Missing Client Data and Code Hooks (for Combat Systems and Client VFX)

| System / Move | Where it lives today | Missing field or hook | Why the VFX needs it |
|---|---|---|---|
| `WeaponTrails` colour keys | `WeaponTrails.luau:20` | Keys `TwinShadowSai` and `JadeCatalyst` do not match weapon ids `TwinDaggers` and `Catalyst` | Fixes both weapons falling back to default gold ribbons |
| `SanguineCombat` 360 arc clamp | `SanguineCombat.luau:12` | `math.clamp(move.Arc, 15, 160)` caps full-circle arts | Needed so `Crescent Moon Cyclone` (`3.4.4`) and `Reaper's Orbit` (`3.7.3`) draw true `360 deg` rings |
| `TwinDaggers` Launch & `ChainScythe` Pull | `WeaponEffects.luau:38-49` | No `WeaponEffect` cue sent when `Pull` or `Launch` connects; misses `targetId`, `targetPos`, `pulledSelf` | Anchors the retracting iron chain between attacker and target (`3.7.2`) and spawns upward lift rings under the launched victim (`3.6.2`) |
| `WarFan` L3 vs Art (`WindSlash`) | `WeaponEffects.luau:53`, `SpellEffects.luau:95` | `SpellRelease` carries `spell = "WindSlash"` without `sourceMove` | Lets `Tempest Ward` (`3.8.2`) scale larger than `Wind-Cutting Finisher` (`3.8.1`) without guessing from `Snapshot.Move` |
| `EmberCataclysm` & `GraveTendrils` pillar warnings | `SpellEffects.luau:86-95`, `MagicService.luau:32` | `SpellRelease` omits pre-computed `points = { { x, y, z, at } }` for `Shape == "Pillars"`; `SpellStartup` has no target point | Lets clients stamp the `seal_decal_inked` floor warning before each pillar erupts (`4.4`, `4.6`) |
| `JadeAegis` ward consumption | `CombatRules.luau:689,727` | Sets `f.WardUntil = 0` silently without clearing `JadeAegisUntil` attribute or sending `WardBreak` cue | Tears down the orbiting talismans and fires the shatter flash when the ward saves the player (`4.7`) |
| `Heal` gourd use | `WorldService.luau:872-884`, `CombatRules.luau:936-945` | Only decrements `AsuraElixirs` attribute; sends no `HealDrink`, `HealComplete`, or `HealInterrupted` cue | Lets the player and opponents see the `0.90 s` drink vapour tell and completion pulse (`4.19`) |
| `Burn` DoT status | `SpellEffects.luau:35-38`, `CombatRules.luau:1605` | No replicated `BurnUntil` or `BurnStacks` attribute on the burning model | Drives clinging flame intensity (1 to 5 stacks) and clean teardown (`6.12`) |
| `Dash` i-frame and direction read | `CombatRules.luau:1181` | `"Dash"` event sends only `Value = DashDistance`; omits `kind` (`Dash` / `Roll`) and `iframeDuration` | Shows jade i-frame rim when invulnerable and dull dust when spam-decayed to zero i-frames (`5.1`) |
| Remote locomotion states | `MovementController.luau:81-168` | Jump, Double Jump, Slide, Glide, and Bullet Jump are local-only with no replicated `AsuraMoveState` attribute | Lets nearby players see other players' double-jump rings, glide ribbons, and bullet-jump cones (`5.4`, `5.5`, `5.7`, `5.8`, `5.9`) |
| `PortalTransit` / `AltarTravel` world positions | `OverworldService.luau:444`, `SanctuaryService.luau:333`, `WorldService.luau:964` | Cues target local player only and omit `fromPos` / `toPos` | Lets bystanders see departure and arrival portal seals (`5.11`) |
| `FogGateSealed` / `RouteOpened` gate transform | `WorldService.luau:1277`, `RouteGates.luau:66` | Payloads omit gate world `{ x, y, z, yaw, width }` | Places the fog curtain and unlock seal break onto the physical gate opening (`6.8`) |
| Unhandled existing combat events | `GameFeelController.luau:182-240` | `"Feint"`, `"Rally"`, `"Evade"`, `"StaminaBreak"`, `"InjuryTier"` already fire from `CombatRules` but have no VFX branch in `GameFeelController` | Enables VFX for `3.14.14`, `3.14.15`, `5.2`, `6.15`, and `6.16` with zero server changes |
| `MasteryRankUp` (ranks I to IV) & `Bleed` buildup | `WorldService.luau`, `CombatRules.luau:1614` | No cue for Mastery I to IV (`4.17`); `Bleed` buildup not replicated on other entities' snapshots (`6.11`) | Optional enhancements for lower mastery rank celebrations and high-bleed warning drips |

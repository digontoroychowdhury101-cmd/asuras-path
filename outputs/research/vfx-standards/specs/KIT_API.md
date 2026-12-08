# VfxKit API and Rollout Build Plan

Build plan for rolling out the shared `VfxKit` across all 158 moves in `specs/BOSSES.md` (56 rows) and `specs/PLAYER.md` (102 rows), once the creator approves the ColossalHammer slam proof.

Sources audited:
- `outputs/research/vfx-standards/VFX_STANDARD.md` (Draft 3, rules 1 to 14, section 2 palette, section 4 texture set: 78 drawn plus `iron_chain_strip` and `blood_drop`, 80 files on disk in `work/vfx-kit/textures/`)
- `outputs/research/styl-vfx/VFX_KIT_PLAN.md`
- `outputs/research/styl-vfx/prototype/shared/` (`KitTimeline.luau`, `HeroTimeline.luau`, `EmberLook.luau`, `EmitPlan.luau`, `GroundTone.luau`, `SlamTelegraph.luau`, `WaveLook.luau`) and `prototype/client/` (`InkDraw.luau`, `HeroFx.luau`, `EmberDraw.luau`, `RobloxDraw.luau`, `TelegraphPlayer.luau`)
- `outputs/research/vfx-standards/specs/BOSSES.md` and `specs/PLAYER.md`
- Cited server, simulation, and client modules under `src/`

## Shared handle contract

Every primitive module sits under `VfxKit` and follows the shape set in `VFX_KIT_PLAN.md`:

```luau
export type PaletteKey = "JadeQi" | "AsuraCrimson" | "EmberBronze" | "StormFrost" | "SacredGold" | "Ink" | "ColdSteel"

export type Handle = {
	step: (self: Handle, t: number) -> (),
	destroy: (self: Handle) -> (),
}
```

Each primitive also exports a pure timeline function taking elapsed seconds `t` so Lune can test curves without Studio. All particle counts scale through `EffectsPreference.reduced()` (halved when reduced, floor 1 for hit reads), all flashes and screen grades route through `EffectsPreference.reducedFlashes()`, and all camera motion scales through `EffectsPreference.motion()`.

### Sound cues (rule 15)

Every beat on a primitive's timeline may name a sound, so each effect ships with matching audio. Each `spawn(params)` takes an optional `cues` list. `at` uses the same clock as `step(t)`. A slam counts in seconds from impact, so its windup beats are negative.

```luau
export type Cue = { beat: string, at: number, sound: string? } -- sound is a cue name, e.g. "Slam_Impact"
-- every spawn(params) gains: cues: { Cue }?
```

- **Names, not ids.** `shared/SoundCues.luau` fixes the cue names and their times. The audio owner (elevenlabs-sfx) maps each name to an asset in `SoundCues.Assets`. A name with no asset is silent, so an effect can ship before its sound does.
- **Playback.** `client/CuePlayer.luau` plays each cue whose time the frame crosses, once per cue, and scrubbing back plays nothing. The sound goes through SpatialAudio: an `AudioPlayer`, wired to an `AudioEmitter`, on an `Attachment` under `Terrain` at the effect. The listener comes from `SoundService.DefaultListenerLocation`. A tail outlives the effect, and the `Attachment` is removed when the sound ends, or after 12 s if it never loads.
- **Prototype cue lists.** These are tested in `test_slam_telegraph.luau` against `SlamTelegraph`, `KitTimeline`, `EmberLook` and `HeroTimeline`.

| Effect | Clock | Beats: `at` s, cue name |
|---|---|---|
| ColossalHammer slam (`SoundCues.slam(windup)`) | from impact | Windup −1.80 `Slam_Windup`; Commit −0.35 `Slam_Commit`; Drop −0.15 `Slam_Drop`; Impact 0 `Slam_Impact`; Wave +0.10 `Slam_Wave`; Settle +2.90 `Slam_Settle` |
| Ink X hit (`SoundCues.InkX`) | from start | Slash 0 `InkX_Slash`; Cross 0.06 `InkX_Hit` |
| Jade dash (`SoundCues.Dash`) | from start | Start 0 `Dash_Start` (at the start point); Arrive 0.22 `Dash_Arrive` (at the end point) |
| Crimson ultimate (`SoundCues.Ascend`) | from start | Charge 0 `Ult_Charge`; Erupt 1.20 `Ult_Erupt`; Collapse 3.00 `Ult_Collapse` |

The slam v6 video's measured beat times are in `work/styl-vfx/video/ink_slam_v6.beats.json`, for laying the slam track onto that clip. The impact is the first star frame, at 2.65 s.

---

## 1. Primitive table

Both spec files reference 20 unique `Kit.*` primitives: the 15 listed in `VFX_KIT_PLAN.md` plus 5 helpers from `VFX_STANDARD.md` section 4 (`Kit.CrossFlash`, `Kit.Orb`, `Kit.Vortex`, `Kit.Dash`, `Kit.Drift`).

Row counts below measure unique move specs (out of 146 specs with layer tables: 55 in `BOSSES.md`, 91 in `PLAYER.md`; the other 12 rows are 5 cross-referenced player spells, 1 dead boss move, 1 unimplemented movement row, and 5 UI or ambient rows). For `Kit.Shake`, 17 `BOSSES.md` rows name `Kit.Shake` directly, while 25 more `BOSSES.md` rows and 45 `PLAYER.md` rows specify camera shake in prose (87 total once normalized).

| Primitive | Rows (Boss + Player = Total) | Top 3 highest-visibility examples | Defined in plan / prototype | `spawn(params)` Luau type sketch | Textures drawn on |
|---|---|---|---|---|---|
| `Kit.Sparks` | 27 + 69 = 96 | Flesh / Blunt Hit (`3.14.5`), Deflect (`3.14.2`), All Player Lights (`3.1` to `3.12`) | Plan (`VFX_KIT_PLAN.md:87`), prototype (`InkDraw.luau:441-465`, `HeroFx.luau:303-314`) | `{ cframe: CFrame, count: number (3 to 40), size: NumberRange (0.35 to 2.2), duration: number (0.14 to 1.5), speed: NumberRange, palette: PaletteKey, texture: string, gravity: number?, lightEmission: number?, densityScale: boolean }` | `spark_streak`, `blood_drop`, `cross_star_inked`, `cross_star`, `ink_wisp`, `shard_a`, `shard_a_inked`, `shard_c_inked`, `lotus_petal_4x4`, `smoke_wisp_4x4` |
| `Kit.ToonSmoke` | 43 + 46 = 89 | Dash / Landing / Slide (`5.1`, `5.6`, `5.7`), ColossalHammer (`5.4`), Hit Reactions (`3.14.11`) | Plan (`VFX_KIT_PLAN.md:86`), prototype (`InkDraw.luau:424-440,471-478`, `EmberDraw.luau:227-274`) | `{ cframe: CFrame, radius: number (0.9 to 48), count: number (2 to 24), duration: number (0.22 to 4.2), palette: PaletteKey, groundTint: Color3?, texture: string, flipbook: "Grid4x4", lightEmission: number (0), densityScale: boolean }` | `smoke_toon_4x4`, `smoke_wisp_4x4`, `ink_splash`, `flame_strip`, `salt_grit`, `lotus_petal_4x4`, `cross_star_inked` |
| `Kit.ShockRing` | 30 + 43 = 73 | Deflect (`3.14.2`), ColossalHammer (`5.4`), BloodWave (`1.7`) | Plan (`VFX_KIT_PLAN.md:85`), prototype (`KitTimeline.luau:110-121`, `InkDraw.luau:501-518,886-913`, `HeroFx.luau:699-705`) | `{ cframe: CFrame, startRadius: number (0.6 to 20), endRadius: number (1.8 to 240), arcs: number (1 to 3), lag: number? (0.08), width: number (0.5 to 4), duration: number (0.14 to 8.0), palette: PaletteKey, texture: string, speed: number?, reducedArcs: number? }` | `shock_ring_broken`, `shock_ring_inked`, `shock_ring`, `wind_ring`, `wind_arcs`, `brush_stroke_glow`, `accretion_ring`, `bead_chain`, `seal_decal_inked` |
| `Kit.Flare` | 30 + 32 = 62 | Flesh Hit (`3.14.5`), Guard / Block (`3.14.1`), ColossalHammer (`5.4`) | Plan (`VFX_KIT_PLAN.md:82`), prototype (`KitTimeline.luau:66-77`, `InkDraw.luau:325-342,787-796`, `HeroFx.luau:351-361`) | `{ position: Vector3, size: number (1.4 to 36), aspect: Vector2?, duration: number (0.06 to 2.5), palette: PaletteKey, texture: string, inked: boolean?, pointLight: number? (capped by `EffectsPreference.flash`) }` | `flare4`, `impact_star_inked`, `impact_star`, `impact_star_glow`, `diamond_burst_inked`, `diamond_burst`, `cross_star_inked`, `lens_streak`, `slash_line_core` |
| `Kit.Crescent` | 23 + 29 = 52 | Player Light / Heavy Swings (`3.1` to `3.12`), Shen Cuts (`1.1` to `1.3`), Baize FeralClaws (`2.2`) | Plan (`VFX_KIT_PLAN.md:84`), prototype (`KitTimeline.luau:80-86`, `HeroTimeline.luau:31-38`, `HeroFx.luau:289-329`) | `{ cframe: CFrame, radius: number (4.0 to 48), arcDeg: number (20 to 360), width: number (1.1 to 4.5), duration: number (0.10 to 0.65), spin: number?, palette: PaletteKey, coreTex: string, rimTex: string, flip: boolean? }` | `slash_crescent_core`, `slash_crescent_inked`, `slash_crescent_rim`, `slash_strip`, `brush_stroke`, `brush_stroke_glow`, `flame_sheet_inked`, `flame_strip`, `ribbon_band`, `energy_strip` |
| `Kit.BrushTelegraph` | 40 + 9 = 49 | ColossalHammer (`5.4`), MeteorPounce (`2.1`), All Mob Heavies / Signatures (`8.1` to `8.5.1`) | Plan (`VFX_KIT_PLAN.md:90`), prototype (`KitTimeline.luau:124-126`, `SlamTelegraph.luau:102-122`, `InkDraw.luau:234-260,639-695`) | `{ cframe: CFrame, shape: "Circle" \| "Fan" \| "Corridor", radius: number (4.5 to 240), width: number? (5 to 14), arcDeg: number? (65 to 360), duration: number (0.22 to 5.1), palette: PaletteKey, texture: string, inked: boolean, closingRing: boolean, dipAt: number? (0.15) }` | `seal_decal_inked`, `seal_decal`, `cone_telegraph`, `brush_stroke`, `shock_ring_inked`, `shock_ring`, `crack_decal`, `wind_arcs`, `ink_splash` |
| `Kit.Gather` | 19 + 24 = 43 | ColossalHammer (`5.4`), All Player Heavies / Arts (`3.1.2` to `3.12.2`), Spell Startup (`4.16`) | Plan (`VFX_KIT_PLAN.md:93`), prototype (`InkDraw.luau:199-231,272-316`, `HeroFx.luau:549,607-614`) | `{ cframe: CFrame, startRadius: number (1.6 to 24), endRadius: number (0.8 to 6), duration: number (0.18 to 5.1), count: number (4 to 24), palette: PaletteKey, texture: string, spiralTex: string?, densityScale: boolean }` | `spark_streak`, `spiral`, `wind_arcs`, `seal_decal_inked`, `seal_decal`, `brush_stroke`, `cross_star_inked`, `ribbon_band`, `bead_chain`, `iron_chain_strip`, `lightning_a`, `talisman_4x4`, `snowflake6_inked`, `ink_wisp`, `flame_sheet_inked` |
| `Kit.GroundPlate` | 17 + 24 = 41 | Flesh Hit Stain (`3.14.5`), ColossalHammer (`5.4`), Odachi Heavy (`3.5.2`) | Plan (`VFX_KIT_PLAN.md:89`), prototype (`EmberLook.luau:171-214`, `InkDraw.luau:358-366,415-417,808-826`, `HeroFx.luau:550-551,689-698`) | `{ cframe: CFrame, size: Vector2 (2.0 to 135), duration: number (0.80 to 5.2), coolDuration: number?, palette: PaletteKey, baseTex: string, glowTex: string?, inked: boolean, groundTint: Color3? }` | `crack_decal`, `crack_decal_glow`, `star_decal_inked`, `star_decal`, `seal_decal_inked`, `seal_decal`, `scorch_trench`, `scorch_trench_glow`, `ink_splash`, `spiral`, `bead_chain` |
| `Kit.Drift` | 14 + 23 = 37 | Glide (`5.8`), Sutra of Mending (`4.13`), MeteorPounce (`2.1`) | Standard section 4 only (`VFX_STANDARD.md:124`); not yet in `VFX_KIT_PLAN.md` or prototype | `{ cframe: CFrame, radius: number (1.8 to 100), count: number (4 to 32), rate: number? (2 to 8), duration: number (0.30 to 3.8), palette: PaletteKey, texture: string, flipbook: "Grid4x4"?, curlSpeed: number?, densityScale: boolean }` | `lotus_petal_4x4`, `talisman_4x4`, `snowflake6_inked`, `cross_star_inked`, `cross_star`, `smoke_toon_4x4`, `spark_streak` |
| `Kit.Dash` | 14 + 20 = 34 | Player Dash / Roll (`5.1`), Bullet Jump (`5.9`), Running Attacks (`3.1.4` to `3.4.3`) | Standard section 4 (`VFX_STANDARD.md:123`) and prototype (`HeroTimeline.luau:69-129`, `HeroFx.luau:391-532`); not listed in `VFX_KIT_PLAN.md` kit table | `{ from: Vector3, to: Vector3, rings: number (1 to 6), ringRadius: number (1.4 to 18), coneLength: number? (4 to 24), duration: number (0.10 to 3.5), palette: PaletteKey, coneTex: string?, ringTex: string, reducedRings: number? }` | `wind_ring`, `dash_cone`, `wind_arcs`, `speedlines_linear`, `ribbon_band`, `brush_stroke`, `brush_stroke_glow`, `smoke_wisp_4x4`, `smoke_toon_4x4` |
| `Kit.Shards` | 18 + 9 = 27 | ColossalHammer (`5.4`), MeteorPounce (`2.1`), Odachi Heavy / Art (`3.5.2`) | Plan (`VFX_KIT_PLAN.md:83`), prototype (`KitTimeline.luau:89-106`, `InkDraw.luau:370-409,834-858`, `HeroFx.luau:586-595,706-717`) | `{ cframe: CFrame, radius: number (2.2 to 72), count: number (4 to 24), height: NumberRange (1.8 to 24), tiltDeg: NumberRange (25 to 65), duration: number (0.22 to 2.5), sinkDuration: number (0.2 to 0.4), palette: PaletteKey, texture: string, geometry: "Wedge" \| "Card", densityScale: boolean }` | `shard_a_inked`, `shard_b_inked`, `shard_c_inked`, `shard_a`, `shard_b`, `shard_c`, `needle_a_inked`, `needle_strip_inked` |
| `Kit.CrossFlash` | 11 + 15 = 26 | Deflect (`3.14.2`), Jian / TwinDaggers Lights (`3.2.1`, `3.6.1`), Deathblow (`3.14.8`) | Standard section 4 (`VFX_STANDARD.md:113`) and prototype (`HeroTimeline.luau:20-66`, `HeroFx.luau:281-385`); not listed in `VFX_KIT_PLAN.md` kit table | `{ cframe: CFrame, length: number (4.8 to 28), width: number (0.45 to 2.4), blades: 1 \| 2, angleDeg: number? (100), duration: number (0.05 to 0.35), slide: number?, palette: PaletteKey, coreTex: string, glowTex: string }` | `slash_line_core`, `slash_line_glow`, `needle_strip_inked`, `lens_streak`, `diamond_burst_inked`, `diamond_burst`, `void_disc` |
| `Kit.Flash` | 22 + 4 = 26 | ColossalHammer (`5.4`), Deathblow / Boss Death (`3.14.8`, `7.2`), Phase Changes (`1.12`, `2.4`, `4.5`) | Plan (`VFX_KIT_PLAN.md:81`), prototype (`KitTimeline.luau:13-18,42-63`, `InkDraw.luau:557-560,762-768`, `HeroFx.luau:648-656`) | `{ frames: number (1 to 2), lift: number (0.15 to 0.35), bwImpact: boolean?, fade: number (0.05 to 0.80), palette: PaletteKey, clientOnly: boolean, respectReducedFlashes: boolean }` | none (`ColorCorrectionEffect` and `Highlight`; pairs with `Kit.SpeedLines` on 2-frame cuts) |
| `Kit.Lightning` | 17 + 9 = 26 | ChainScythe Lights / Pull (`3.7.1`, `3.7.2`), Zhao LightningSpear (`5.1`), Wyrm DescendingThunder (`6.4`) | Plan (`VFX_KIT_PLAN.md:92`), prototype (`KitTimeline.luau:138-143`, `InkDraw.luau:262-268,698-712`) | `{ from: Vector3, to: Vector3, bolts: number (1 to 6), width: number (0.35 to 3.2), jitter: number (0 for taut chains, 0.3 to 2.0 for arcs), regenFrames: number (2 to 3), duration: number (0.10 to 3.0), palette: PaletteKey, texture: string, densityScale: boolean }` | `lightning_a`, `lightning_b`, `lightning_c`, `lightning_d`, `iron_chain_strip`, `bead_chain`, `brush_stroke_glow`, `slash_line_glow`, `ribbon_band`, `energy_strip` |
| `Kit.Shake` | 17 explicit (42 prose Boss + 45 prose Player = 87) | Flesh / Heavy Hits (`3.14.5`), ColossalHammer (`5.4`), Deflect (`3.14.2`) | Plan (`VFX_KIT_PLAN.md:94`), prototype (`KitTimeline.luau:30,129-135`, `InkDraw.luau:565-608,781-784`, `EmberDraw.luau:361-402`, `HeroFx.luau:203-209`) | `{ origin: Vector3, amplitude: number (0.15 to 0.95), duration: number (0.08 to 0.45), falloffStuds: number (25 to 160), rumble: number?, fovPunchDeg: number? (0 on everyday moves; -8 to +8 on spectacles), motionScale: boolean }` | none (camera CFrame and optional FOV offset) |
| `Kit.Pillar` | 7 + 7 = 14 | Celestial Supernova (`4.14`), Blazing Sun (`4.15`), Shen / Wu Phase Changes (`1.12`, `4.5`) | Plan (`VFX_KIT_PLAN.md:91`), prototype (`HeroTimeline.luau:167-184`, `HeroFx.luau:553-575,658-687`) | `{ cframe: CFrame, diameter: number (2.6 to 28), height: number (8 to 182), strands: number (6 to 14), duration: number (0.18 to 4.4), palette: PaletteKey, coreTex: string, sheathTex: string, scrollSpeed: number, densityScale: boolean }` | `energy_strip`, `flame_sheet_inked`, `flame_strip`, `brush_stroke_glow`, `lightning_b`, `lightning_c`, `bead_chain`, `ribbon_band`, `smoke_wisp_4x4` |
| `Kit.Orb` | 6 + 5 = 11 | WarFan WindSlash (`3.8.1`), Shen PrayerBeads (`1.4`), Wu SoulSpears (`4.1`) | Standard section 4 only (`VFX_STANDARD.md:121`); not yet in `VFX_KIT_PLAN.md` or prototype | `{ from: Vector3, to: Vector3, speed: number (26 to 180), radius: number (0.55 to 10), wakeInterval: number (0.07 to 0.18), duration: number (0.16 to 5.4), palette: PaletteKey, coreTex: string, wakeTex: string, densityScale: boolean }` | `glow_disc`, `bubble_rim`, `wind_ring`, `void_disc`, `slash_crescent_inked`, `slash_line_core`, `slash_line_glow`, `needle_strip_inked`, `ribbon_band`, `flare4`, `energy_strip` |
| `Kit.Debris` | 9 + 2 = 11 | ColossalHammer (`5.4`), Odachi Heavy (`3.5.2`), Wu StarlessSingularity (`4.2`) | Plan (`VFX_KIT_PLAN.md:88`), prototype (`EmberLook.luau:86-134`, `InkDraw.luau:449-456,480-491`, `EmberDraw.luau:277-286`) | `{ cframe: CFrame, radius: number (3 to 32), count: number (8 to 24), size: NumberRange (0.35 to 4.0), duration: number (0.55 to 4.7), mode: "Ballistic" \| "Lift" \| "Flakes", palette: PaletteKey, texture: string, groundTint: Color3?, densityScale: boolean }` | `shard_c_inked`, `shard_c`, `shard_b`, `shard_a_inked`, `shard_a`, `salt_grit`, `smoke_toon_4x4` |
| `Kit.SpeedLines` | 6 + 4 = 10 | Deathblow (`3.14.8`), Signature Finisher (`3.14.9`), Phase Changes (`1.12`, `2.4`, `4.5`, `5.5`) | Plan (`VFX_KIT_PLAN.md:95`); not yet in prototype (`ImpactFrame.luau` and `MangaFx.luau` are existing legacy modules) | `{ frames: number (2 to 4), duration: number (0.05 to 0.08), palette: PaletteKey, texture: "speedlines_radial" \| "halftone", clientOnly: boolean, respectReducedFlashes: boolean }` | `speedlines_radial`, `halftone` |
| `Kit.Vortex` | 4 + 6 = 10 | Wu StarlessSingularity (`4.2`), Celestial Supernova (`4.14`), Abbot's Dirge (`3.10.2`) | Standard section 4 only (`VFX_STANDARD.md:117`); not yet in `VFX_KIT_PLAN.md` or prototype | `{ cframe: CFrame, coreRadius: number (2 to 18), discRadius: number (4.5 to 32), duration: number (0.24 to 4.7), spinSpeed: number, contractLast: number? (0.25), palette: PaletteKey, shellTex: string, ringTex: string?, densityScale: boolean }` | `swirl_shell` (meshes only), `swirl_shell_card` (cards and Beams), `spiral`, `accretion_ring`, `void_disc`, `bubble_rim`, `ribbon_band`, `wind_arcs`, `crack_decal`, `seal_decal_inked` |

---

## 2. Consistency check

One line per issue found across `BOSSES.md`, `PLAYER.md`, `VFX_KIT_PLAN.md`, `VFX_STANDARD.md`, and the code they cite.

| Category | File and section | Problem | Fix |
|---|---|---|---|
| Naming | `PLAYER.md` (45 move sections) vs `BOSSES.md` (17 sections) | `Kit.Shake` appears in 17 `BOSSES.md` rows and 0 `PLAYER.md` rows, while 45 `PLAYER.md` rows and 25 more `BOSSES.md` rows write shake in prose only. | Name `Kit.Shake` explicitly in every `PLAYER.md` and `BOSSES.md` shake beat so callers route through one module. |
| Naming | `VFX_KIT_PLAN.md` ("The shared kit", lines 79 to 95) vs both specs | Plan uses prose names (`Ground plate`, `Brush telegraph`, `Toon smoke and dust`) and omits the 5 section 4 helpers (`Kit.CrossFlash`, `Kit.Orb`, `Kit.Vortex`, `Kit.Dash`, `Kit.Drift`). | Lock the 20 `Kit.*` module names from Section 1 as the public API of `VfxKit`. |
| Naming | `prototype/client/HeroFx.luau:56` vs `VFX_KIT_PLAN.md:77` | `HeroFx.luau` exports `{ apply(t), freeze(), destroy() }` instead of `{ step(t), destroy() }`. | Expose `step(t)` on every kit handle (keeping `freeze()` as an optional look-dev helper). |
| Naming | `PLAYER.md` 3.14.8, 3.14.9, 4.14, 4.15 vs `BOSSES.md` 1.12, 1.15, 7.2 | `PLAYER.md` calls the 2-frame cut `ImpactFrame` in prose and `Kit.Flash` + `Kit.SpeedLines` in tables; `BOSSES.md` uses `Kit.Flash` + `Kit.SpeedLines` throughout. | Route every 2-frame impact cut through `Kit.Flash` (wrapping `ImpactFrame.luau`) plus `Kit.SpeedLines`. |
| Textures | `VFX_KIT_PLAN.md` (lines 79 to 104) vs `VFX_STANDARD.md` section 4 | Plan lists 10 stopgap texture names (`shard`, `crescent`, `ring_strip`, `flare`, `streak`, `crack_lines`, `crater_blot`, `brush_ring`, `flakes_4x4`, `pillar_streaks`) not in section 4. | Replace all stopgap names with the 80 section 4 names in `work/vfx-kit/textures/`, matching `InkDraw.luau:26-50` and `HeroFx.luau:23-46`. |
| Textures | `PLAYER.md` Conventions (line 12) and NEW Textures (line 1840) | States section 4 holds 75 textures and flags `iron_chain_strip` and `blood_drop` as `NEW`, even though 80 textures (including both) are now drawn in `work/vfx-kit/textures/`. | Update the count to 80 and drop the `NEW` tags on `iron_chain_strip` and `blood_drop`. |
| Textures | `BOSSES.md` 4.4 (line 610) and 4.5 (lines 628, 632) | Still marks `talisman_4x4` as `NEW` after `BOSSES.md` section 9 (line 1245) notes it is drawn and in section 4. | Remove the stale `NEW` markers in sections 4.4 and 4.5. |
| Textures | `PLAYER.md` 3.14.9 (line 924) and `BOSSES.md` 5.4 (line 731) | `3.14.9 Signature Finisher` calls `shock_ring_inked` a "17.0 spoked ring" instead of using section 4's `spoke_wheel`, and `5.4 ColossalHammer` omits `spike_ring_inked` that `InkDraw.luau:412` uses. | Assign `spoke_wheel` to `3.14.9` and `4.14`, and add `spike_ring_inked` to `5.4 ColossalHammer`. |
| Scale | `PLAYER.md` 4.14 (`Celestial Supernova`) vs `BOSSES.md` 1.12, 4.2, 5.5 | Player celestial orb (`18.0 studs`, `4.70 s`) is larger and longer than Wu's boss singularity core (`11 studs`, `4.00 s`); player `90 stud` pillar (`3.10 s`) is taller and more than twice as long as Shen's (`85 studs`, `1.35 s`) and Twins' (`85 studs`, `1.20 s`) phase pillars. | Keep the full showcase scale caster-only (`cast.Own`), and cap bystander world-visible orb to `10 studs` and column height to `48 studs` for `1.8 s`. |
| Scale | `PLAYER.md` 4.15 (`Blazing Sun Awakening`) vs `BOSSES.md` 3.3, 4.3, and Rule 14 | Player ultimate runs `5.10 s` startup plus `5.45 s` post-release (`10.55 s` total), longer than `MagmaWake` (`6.80 s`), `BloodflameRitual` (`6.00 s`), and Rule 14's `3.5 to 4.5 s` ultimate bar. | Keep the full cinema caster-only and cap bystander world aura to `14 studs` radius and `3.90 s` active with a `0.6 s` fade. |
| Scale | `PLAYER.md` 3.11.2 / 4.10 (`Fissure Slam`) vs `BOSSES.md` 5.1 (`LightningSpear`) | Player scorch trench (`40 x 9 studs`, `2.10 s`) is wider and lingers longer than Zhao's boss scorch (`28 x 6 studs`, `1.60 s`). | Keep the `40 stud` server length (`SpellSchema.luau:35`), narrow player scorch width to `5.0 studs` (matching `Radius = 5`), and cut fade to `1.40 s`. |
| Scale | `PLAYER.md` 3.1.5 and 3.4.4 vs `BOSSES.md` 8.4.1 and 8.4.4 | Player `Sundering Qi Palm` (`6.5` ring plus `0.90 s` ground crack) and `Crescent Moon Cyclone` (`0.26 s` double ring plus `12.0` shock ring) are bigger and longer than the same moves on mobs (`8.4.1`: `5.0`, `0.22 s`; `8.4.4`: `0.24 s`, no shock ring). | Share one `VfxKit` recipe per move id so mob and player casts stay proportional to rig scale. |
| Scale | `PLAYER.md` 3.7.3 (`Reaper's Orbit`) and 4.5 (`Blackflame Surge`) vs `BOSSES.md` 1.1 to 1.3 | Player crescents hold `0.24 s` (`15 studs`) and `0.36 s` (`28 studs`), longer than Shen's `0.16 to 0.20 s` boss cuts (`14 to 18 studs`). | Trim `Reaper's Orbit` crescent to `0.18 s` and `Blackflame Surge` wall crescent to `0.24 s`, letting smoke carry the linger. |
| Rule 12 | `PLAYER.md` 3.14.2 (`Deflect`), 3.14.6 (`Counter Hit`), and 5.9 (`Bullet Jump`) | Keeps FOV punches (`+1.0 deg`, `+1.5 deg`, `+4 deg`) on high-frequency combat and traversal actions, breaking Rule 12. | Set FOV punch to `0` on `Deflect`, `CounterHit`, and `Bullet Jump`; keep subtle camera impulse only. |
| Rule 12 | `PLAYER.md` 3.14.4 (`Posture / Stance Break`) | Keeps `0.45 studs` shake over `0.22 s` and `-3 deg` FOV pull (`CombatFeedback.luau:26,33`), above Rule 12's `< 0.4 studs` and `< 0.2 s` limits. | Cap Stance Break shake at `0.38 studs` over `0.18 s`, remove its FOV pull, and save `-8 deg` FOV for `Deathblow`. |
| Rule 12 | `PLAYER.md` 3.14.13 (`Player Death / KO`) | Specifies `0.40 studs` shake decaying over `0.25 s` (above Rule 12's `< 0.2 s` decay). | Trim KO shake to `0.35 studs` over `0.18 s`; keep the slow `0.45 s` mood desaturation (`EffectsPreference.MoodMinRamp = 0.40 s`). |
| Rule 12 | `PLAYER.md` 3.10.2 / 4.9 (`Abbot's Dirge`) and 4.13 (`Sutra of Mending`) | Everyday floor plates last `3.50 s` and `2.80 s` (`+3.00 s` close), past Rule 12's `~2.5 s` floor-clean guideline. | Tie floor plate fade to the final active pulse (`+3.00 s` on `AbbotDirge`, `+2.25 s` on `SutraOfMending`) with a `0.25 s` dissolve. |
| Rule 12 | `BOSSES.md` 1.9 (`CrimsonEmbrace`), 2.3 (`RidgeMaw`), 3.2 (`CryptHand`), and 3.4 (`Kneel`) | Uses `Kit.Flash` (`+0.15` to `+0.25`) and `0.55 to 0.80 studs` shake (`0.24 to 0.32 s`) on non-ultimate grabs and a stance break. | Swap `Kit.Flash` for a world `PointLight` peak on grabs and `Kneel`, and cap grab shake at `0.40 studs` (`0.20 s`). |
| Rule 12 | `BOSSES.md` 5.3 (`IronCharge`) and 6.3 (`WingSweep`) | Both claim "Clean screen" under Rule 12 yet specify `0.45 studs` shake over `0.22 s`, and `WingSweep` adds a `+3 deg` FOV kick. | Cap both shakes at `0.38 studs` over `0.18 s` and remove the `+3 deg` FOV kick from `WingSweep`. |
| Rule 12 / Safety | `BOSSES.md` (16 spectacle moves), `VFX_KIT_PLAN.md:42`, `KitTimeline.luau:13-15` vs `EffectsPreference.luau:27-28` | Specs and prototype use 1 to 2 frame flashes up to `+0.35` lift (`0.10 s` fade), contradicting `EffectsPreference.luau:27-28` (`LuminanceCap = 0.05`, `MinRamp = 0.35 s`) enforced by `ImpactFrame.luau:5-6`. | Reconcile `EffectsPreference.luau` before wiring `Kit.Flash`: either enforce `0.05` / `0.35 s` everywhere or define a documented spectacle tier that disables completely under `ReducedFlashes`. |
| Particle cap | `BOSSES.md` 3.1, 3.3, 4.3, 5.4, 6.6 and `prototype/client/InkDraw.luau:533-553` | Boss slams and waves state no total live particle cap, and `InkDraw.luau:533-553` spawns 40 rider emitters at rates `8 + 3` (`220/s`, ~120 to 180 live particles on the wave alone plus burst). | Add `maxParticles = 150` to every boss slam and wave spec, and cut `InkDraw.luau:533` rider emitters or rates by half so burst plus wave stays `<= 150`. |
| Particle cap | `PLAYER.md` 3.6.3 (`Nightfall Flurry`, line 465) | Header states `cap 12` only for `Pursuing Cut` and omits a cap for `Nightfall Flurry`, whose table sums 20 particles (`6 + 4 + 10`). | Add explicit `particle cap: 20` for `Nightfall Flurry` (keep `cap 12` for `Pursuing Cut`). |
| Particle cap | `PLAYER.md` 3.10.2 (`Abbot's Dirge`), 4.14 (`Supernova`), and 4.15 (`Blazing Sun`) | Layer table headers omit particle caps (`PLAYER.md:641,1244,1265`), unlike every other player row. | Set `live particle cap: 24` on `3.10.2` and `world particle cap: 60` on `4.14` and `4.15`. |
| Particle cap | `PLAYER.md` 4.13 (`Sutra of Mending`, line 1223) | States `particle cap: 30`, but `8/s` petals (`~21` live) plus `8` motes plus `6` motes per healed ally can exceed `50` live particles in a 4-player party. | Cap healed-ally sparks at `4` per ally (`12` max across party) and petal rate at `6/s` to hold total `<= 30`. |
| Particle cap | `PLAYER.md` 5.7 (`Slide`, line 1468) | States `live cap: 12 particles`, while table rows set `cap 10` (smoke) plus `cap 4` (sparks above speed 40) = `14` live particles. | Drop slide smoke cap to `8` while speed > 40 so combined live count stays `<= 12`. |
| Particle cap | `PLAYER.md` 3.1.4 (`Flying Knee`, cap 12) and 5.1 (`Dash`, cap 10) | Tables mix `wind_ring` counts with particle counts, making totals look like `14` and `12` if rings are counted as particles. | Specify that `wind_ring` wakes are Beam arcs (geometry), keeping emitter counts at `12` and `10`. |
| Code timing | `BOSSES.md` 5.4 (`ColossalHammer`, line 740) vs `KitTimeline.luau:30`, `InkDraw.luau:781`, `EmberLook.luau:19-22` | Spec states shake `0.85 studs` over `0.35 s` and crater aftermath `5.20 s`, while prototype code runs `0.90 studs` over `0.45 s` and cools/settles over `3.70 s` (`0.5 + 2.4 + 0.8`). | Pick one timeline (`0.45 s` shake and `3.70 s` aftermath in `EmberLook`, or update `KitTimeline.ShakeSeconds` and `EmberLook.CoolSeconds` to match the spec). |
| Code timing | `BOSSES.md` 8.4.2 (`Dao Swings`, line 1132) vs `AIService.luau:110-111` | Says `Dao_Art` (`0.267 s` startup) is "delayed to `>= 0.25 s` Heavy lead", but `0.267 s` already exceeds `PLAYER_REACTION = 0.25 s` and `Dao_Art` is not `Unblockable` (`PERILOUS_LEAD = 0.45 s` does not apply). | Remove the delay note; `Dao_Art` runs at its native `0.267 s` startup. |
| Code timing | `BOSSES.md` 1.12, 2.4, 4.5 (`Phase Changes`) vs `BossRoster.luau:47-48`, `BossHandoff.luau:11-13`, `AIService.luau:840,848` | `BossHandoff.earliest` lands the phase shockwave at `+2.45 s` (`1.2 + 0.35 + 0.90`), which is `0.35 s` before `Transition.Duration = 2.8 s` ends on Baize/Wu (`AIService.luau:848`) and `0.05 s` after `2.4 s` on Shen (`WorldDefinitions.luau:864`). | Drive the phase shockwave telegraph from the `Telegraph` cue's `impact` timestamp (`+2.45 s`), never from `BossPhase.duration`. |
| Code timing | `PLAYER.md` 3.14.8 (`Deathblow`, line 910) vs `CombatSettings.luau:167-168` | Places impact burst at `t = 0.00` (event fire), while execution locks attacker `1.10 s` and victim `1.60 s` and the strike lands mid-clip. | Trigger the execution burst from the animation contact marker or a server `contactDelay` field rather than `t = 0.00`. |
| Code timing | `PLAYER.md` 4.3 (`Dragon's Maw`, line 1080) vs `SpellSchema.luau:21-22`, `SpellEffects.luau:92` | Prose says three surges wash forward over `0.66 s`, whereas `SpellEffects.luau:92` fires pulses at `0.00, +0.22, +0.44 s` (with `Active = 0.350 s` and pulse 3 fading at `+0.74 s`). | State the pulse window as `0.00 to +0.44 s` (last visual fade `+0.74 s`). |
| Code timing | `PLAYER.md` 4.6 (`Grave Tendrils`, line 1143) vs `SpellSchema.luau:27`, `SpellEffects.luau:86,92` | Places a `7.0 stud` floor warning at `-0.22 s`, but `SpellEffects.luau:86` chooses target positions at `SpellRelease` (`t = 0.00`) with `Delay = 0`, so no floor target exists during startup. | Select target points at `SpellStartup` or give `GraveTendrils` a `0.25 s` `Delay` so the floor seal draws before spikes rise. |
| Code timing | `PLAYER.md` 4.13 (`Sutra of Mending`, lines 1228 to 1232) vs `SpellSchema.luau:45`, `SpellRules.luau:25` | Ground plate (`2.80 s`) and closing ring (`+2.55 s` for `0.45 s` -> `+3.00 s`) outlast the server chant window (`Active + Recovery = 2.533 s`). | Start the closing ring on pulse 4 (`+2.25 s`) over `0.28 s` so all floor visuals finish at `+2.53 s`. |
| Code timing | `PLAYER.md` 4.15 (`Blazing Sun Awakening`, line 1274) vs `SpellSchema.luau:53-54` | Finish layer runs `+3.55 to +5.45 s`, extending `0.10 s` past server `Active + Recovery` (`3.567 + 1.783 = 5.350 s`). | End the finish layer at `+5.35 s` so visuals match `cast.End`. |

---

## 3. Build order

Primitives are grouped into 4 waves of 4 to 6 primitives (6, 5, 5, and 4 = 20 total). Order weighs two factors: total spec rows each primitive unblocks, and how often players see those moves in a normal session (light swings, hits, blocks, dashes, and footsteps first; parries, heavies, and telegraphs second; weapon arts, spells, and boss strikes third; ultimates, phase changes, and finishers last).

Counts track the 146 spec rows with layer tables (55 Boss, 91 Player), plus the 5 cross-referenced player spell rows (`4.9`, `4.10`, `4.11`, `4.12`, `4.20`) that share their weapon-art or ultimate tables (151 buildable rows total). The remaining 7 inventory rows need no `VfxKit` build (`1.13` dead move, `5.10` unimplemented Wall Run/Climb/Grapple, `5.13` and `6.14` cross-references, `6.17` Damage Numbers UI, `6.18` Boss HUD Banners UI, `6.19` Ambient World FX).

### Wave 1: Everyday combat and movement core (6 primitives)

**Primitives:** `Kit.Sparks`, `Kit.ToonSmoke`, `Kit.Crescent`, `Kit.Flare`, `Kit.ShockRing`, `Kit.Dash`
**Why first:** Highest-frequency primitives in the game (34 to 96 rows each). Covers basic swings, dashes, footsteps, blocks, and lightweight combat/world feedback that players trigger dozens of times per minute.
**Moves buildable end to end (21 rows; cumulative 21 / 146):**
- Player (18): Unarmed Lights L1 to L4 (`3.1.1`), Dao Lights L1 to L4 (`3.3.1`), Guandao Lights L1 to L3 (`3.4.1`), Whiff (`3.14.10`), Hit Reactions (`3.14.11`), Feint (`3.14.14`), Rally (`3.14.15`), Weapon Stance Swaps (`4.18`), Dash / Roll / Dodge (`5.1`), Sprint (`5.3`), Jump (`5.4`), Slide (`5.7`), Mist / Ravine / Sanctuary Return (`5.12`), Material Pickup (`6.4`), Gourd Refilled (`6.7`), Objective Complete (`6.10`), Burn DoT (`6.12`), Injury Tiers (`6.15`).
- Boss and Mob (3): Shen Feint and Flourish (`1.6`), Boss Weapon Skin Trails (`7.3`), Mob Spawn / Aggro / Alert (`8.5.3`).

### Wave 2: Parries, hits, heavies, and ground telegraphs (5 primitives)

**Primitives:** `Kit.CrossFlash`, `Kit.GroundPlate`, `Kit.BrushTelegraph`, `Kit.Gather`, `Kit.Shake`
**Why second:** Adds camera weight, blade cross-flashes, floor scars, windup gathers, and inked floor seals. Together with Wave 1, this finishes every core melee exchange, every parry, and every mob/miniboss ground warning.
**Moves buildable end to end (+44 rows; cumulative 65 / 146):**
- Player (31): Unarmed Heavy (`3.1.2`), Hanging Palm (`3.1.3`), Flying Knee (`3.1.4`), Sundering Qi Palm (`3.1.5`), Jian Lights (`3.2.1`), Jian Heavy (`3.2.2`), Jian Running (`3.2.3`), Dao Heavy (`3.3.2`), Dao Running (`3.3.3`), Guandao Heavy (`3.4.2`), Guandao Running (`3.4.3`), Odachi Lights (`3.5.1`), TwinDaggers Lights (`3.6.1`), Airborne Launch (`3.6.2`), TwinDaggers Art and Running (`3.6.3`), Calamity Bone Cleaver Lights (`3.11.1`), IronBullMaul (`3.13`), Guard / Block (`3.14.1`), Deflect / Parry (`3.14.2`), Flesh and Blunt Hit (`3.14.5`), Counter Hit (`3.14.6`), Armored (`3.14.7`), Staggered / StanceBroken (`3.14.12`), Dragon's Maw (`4.3`), Blackflame Surge (`4.5`), Jade-Spell Hand Glow (`4.16`), Landing (`5.6`), Bullet Jump (`5.9`), Weapon Reinforced (`6.5`), Bleed Proc (`6.11`), Stamina Break (`6.16`).
- Boss and Mob (13): Shen FlowingJian (`1.1`), HesitantMoon (`1.2`), WheelOfHeaven (`1.3`), RendingArc (`1.10`), Boss Gap Closers (`7.1`), HollowToll (`8.1.1`), LowSweep (`8.2.1`), TollThrust (`8.3.1`), Mob Unarmed / Dao / Jian / Guandao Swings (`8.4.1` to `8.4.4`), Shared Mob Heavy / Art Telegraph (`8.5.1`).

### Wave 3: Weapon arts, projectiles, lightning, and boss strikes (5 primitives)

**Primitives:** `Kit.Shards`, `Kit.Lightning`, `Kit.Drift`, `Kit.Orb`, `Kit.Debris`
**Why third:** Unblocks every remaining player weapon art, chained weapon, projectile wake, non-ultimate spell, traversal polish, and non-ultimate boss attack.
**Moves buildable end to end (+47 rows + 2 cross-refs; cumulative 112 / 146):**
- Player (31 + 2 cross-refs): Jian Art (`3.2.4`), Guandao Art (`3.4.4`), Odachi Heavy / Running / Art (`3.5.2`), ChainScythe Lights / Heavy / Art (`3.7.1` to `3.7.3`), WarFan Lights / Art (`3.8.1`, `3.8.2`, plus cross-ref `4.12 Wind-Cutting Slash`), Catalyst Lights / Art (`3.9.1`), Prayer of the Defiled Lights (`3.10.1`), Fissure Slam (`3.11.2`, plus cross-ref `4.10`), Heaven-Piercing Guandao Lights (`3.12.1`), Guard Break (`3.14.3`), Posture / Stance Break (`3.14.4`), Player KO (`3.14.13`), Thunderclap Palm (`4.1`), Heavenly Lightning Spear (`4.2`), Grave Tendrils (`4.6`), Jade Aegis (`4.7`), Gale Step (`4.8`), Sutra of Mending (`4.13`), Skill-Tree / Mastery Unlock (`4.17`), Heal Gourd (`4.19`), Backstep / Clean Evade (`5.2`), Double Jump (`5.5`), Glide (`5.8`), Essence Gain (`6.2`), Essence Reclaim (`6.3`), Fog Gate / Route Open (`6.8`), Miniboss Reward (`6.9`), Root (`6.13`).
- Boss and Mob (16): Shen PrayerBeads (`1.4`), AbbotSweep (`1.5`), PhantomDrift (`1.11`), Shen Intro (`1.14`), Baize FeralClaws (`2.2`), Wu SoulSpears (`4.1`), Zhao LightningSpear (`5.1`), ThunderQuickstep (`5.2`), Bull IronCharge (`5.3`), Twins Entrance (`5.6`), Wyrm AzureTail (`6.2`), WingSweep (`6.3`), DescendingThunder (`6.4`), StormVanish (`6.5`), ThrownSalt (`8.2.2`), Mob Death Burn-Away (`8.5.2`).

### Wave 4: Ultimates, boss signatures, phase changes, and deathblows (4 primitives)

**Primitives:** `Kit.Pillar`, `Kit.Vortex`, `Kit.Flash`, `Kit.SpeedLines`
**Why last:** Spectacle primitives reserved for boss signatures, phase changes, deathblows, and showcase sorceries (rule 6 and rule 12). Note that `Kit.Flash` is already prototyped in `InkDraw.luau` for the ColossalHammer gate proof, so styl-vfx can pull `Kit.Flash` ahead of Wave 4 if the creator approves the proof early.
**Moves buildable end to end (+34 rows + 3 cross-refs; cumulative 146 / 146):**
- Player (11 + 3 cross-refs): Dao Art (`3.3.4`), Abbot's Dirge (`3.10.2`, plus cross-ref `4.9`), Thunderfall (`3.12.2`, plus cross-ref `4.11`), Deathblow (`3.14.8`), Signature Finisher (`3.14.9`), Ember Cataclysm (`4.4`), Celestial Supernova (`4.14`), Blazing Sun Awakening (`4.15`, plus category row `4.20`), Portal / Altar Travel (`5.11`), Level Up (`6.1`), Altar Rest (`6.6`).
- Boss (23): Shen BloodWave (`1.7`), GuandaoSkyfall (`1.8`), CrimsonEmbrace (`1.9`), Shen Phase 2 (`1.12`), Shen Deathblow (`1.15`), Baize MeteorPounce (`2.1`), RidgeMaw (`2.3`), Baize Phase 2 (`2.4`), Baize Intro / Death (`2.5`), Titan WorldTremor (`3.1`), CryptHand (`3.2`), MagmaWake (`3.3`), Titan Kneel (`3.4`), Wu StarlessSingularity (`4.2`), BloodflameRitual (`4.3`), Wu Shadow-step (`4.4`), Wu Phase 2 (`4.5`), Bull ColossalHammer (`5.4`), Twins Oath of the Fallen (`5.5`), Wyrm Orbit (`6.1`), HeavenlyBreathRun (`6.6`), Wyrm Intro / Death (`6.7`), Shared Boss Death (`7.2`).

---

## 4. Merged cue gaps

Merges `BOSSES.md` section 9 (10 items), `PLAYER.md` "Missing Client Data and Code Hooks" (14 items), and `VFX_KIT_PLAN.md` "Server cues the kit needs" (2 items). Two items (`BossStrike` and `AIService` telegraphs) overlapped between `VFX_KIT_PLAN.md` and `BOSSES.md`, leaving 24 distinct gaps ordered by spec rows unblocked.

Owners:
- **Combat Systems**: server services, simulation rules, and replicated attributes or cues.
- **client VFX**: client-only controllers, colour maps, clamps, and cue handlers.
- **game-ui**: HUD transition and banner hooks that share cues with world VFX.

| # | Rows unblocked | Gap | Owner | `file:line` | Payload / attribute sketch (Luau) | Spec rows unblocked |
|---|---|---|---|---|---|---|
| 1 | 13 | `BossStrike` impact cue from `BossAttackService.strike` (including 1-based `pulse` index) | Combat Systems | `src/server/Services/BossAttackService.luau:340-363` | `{ move: string, kind: string, element: string?, at: number, x: number, y: number, z: number, ox: number, oz: number, yaw: number, radius: number, arc: number?, width: number?, height: number?, pulse: number, hits: { number } }` | `BOSSES.md` 1.1, 1.2, 1.3, 1.5, 1.9, 1.10, 1.11, 2.2, 2.3, 3.2, 5.1, 5.2, 5.3 |
| 2 | 11 | `AIService` telegraph and shockwave geometry (`kind`, `radius`, `x`, `z`, `impact`, `yaw`/`fx`/`fz`, `arc`, `width`, `target`) | Combat Systems | `src/server/Services/AIService.luau:489,737,752,1020-1032` | `Telegraph: { class: string, move: string, kind: string, radius: number, x: number, z: number, impact: number, yaw: number?, arc: number?, width: number?, fx: number?, fz: number?, target: number? }; Shockwave adds { fx: number?, fz: number? }` | `BOSSES.md` 1.12, 2.4, 4.5 (phase shockwaves), 8.1.1, 8.2.1, 8.2.2, 8.3.1, 8.4.1, 8.4.2, 8.4.4, 8.5.1 |
| 3 | 6 | Unhandled existing `CombatRules` events and `RootUntil` attribute watch in `GameFeelController` | client VFX | `src/client/Controllers/GameFeelController.luau:182-240` | Existing events (`Feint`, `Rally`, `Evade`, `StaminaBreak`, `InjuryTier`) plus `model:GetAttributeChangedSignal("RootUntil")` | `PLAYER.md` 3.14.14, 3.14.15, 5.2, 6.13, 6.15, 6.16 |
| 4 | 5 | Remote locomotion state replication (`AsuraMoveState`) for Jump, Double Jump, Slide, Glide, Bullet Jump | Combat Systems (client-to-server relay) | `src/client/Controllers/MovementController.luau:81-168` | `model:SetAttribute("AsuraMoveState", "Grounded" \| "Airborne" \| "DoubleJump" \| "Sliding" \| "Gliding" \| "BulletJumping")` | `PLAYER.md` 5.4, 5.5, 5.7, 5.8, 5.9 |
| 5 | 4 | Boss client palette (`Earth`, `Magma`, `ThunderQuickstep`) and missing `SkinWeaponFx.LOOKS` entries | client VFX (plus optional catalog line by Combat Systems) | `src/client/Controllers/BossEffects.luau:23-24`, `src/client/Controllers/SkinWeaponFx.luau:15-21`, `src/shared/BossAttackCatalog.luau:52` | `BossEffects.COLORS.Earth`, `COLORS.Magma`; `SkinWeaponFx.LOOKS` keys for Shen, Zhao, Bull, Wu; `Catalog.Zhao[2].Element = "Lightning"` | `BOSSES.md` 3.1, 3.3, 5.2, 7.3 |
| 6 | 4 | `WeaponTrails` mismatched colour keys (`TwinShadowSai` -> `TwinDaggers`, `JadeCatalyst` -> `Catalyst`) | client VFX | `src/client/Controllers/WeaponTrails.luau:19-20` | `COLORS.TwinDaggers = Palette.StormFrost.Glow; COLORS.Catalyst = Palette.JadeQi.Glow` | `PLAYER.md` 3.6.1, 3.6.2, 3.6.3, 3.9.1 |
| 7 | 3 | Repeat `Telegraph` cues omit `radius, ox, oz, x, y, z, element` for non-Twins multi-pulse moves | Combat Systems | `src/server/Services/BossAttackService.luau:386-391` | `{ class: string, kind: string, counter: string, move: string, element: string?, radius: number, ox: number, oz: number, x: number, y: number, z: number, impact: number }` | `BOSSES.md` 1.1, 1.3, 1.10 |
| 8 | 3 | `SanguineCombat` 160 deg arc clamp blocks full 360 deg arts | client VFX | `src/client/Controllers/SanguineCombat.luau:12` | Replace `math.clamp(move.Arc, 15, 160)` with `math.clamp(move.Arc, 15, 360)` or route through `Kit.Crescent` | `PLAYER.md` 3.4.4, 3.7.3; `BOSSES.md` 8.4.4 |
| 9 | 3 | `WarFan` L3 vs Art `sourceMove` field on `SpellRelease` for `WindSlash` | Combat Systems | `src/server/Services/WeaponEffects.luau:53`, `src/server/Services/SpellEffects.luau:95` | `SpellRelease adds { sourceMove: string? }` (`"WarFan_L3"` or `"WarFan_Art"`) | `PLAYER.md` 3.8.1, 3.8.2, 4.12 |
| 10 | 2 | `Ritual` telegraph sends player `aim` instead of `boss.Arena.Center` | Combat Systems | `src/server/Services/BossAttackService.luau:185-186,398-402` | `Telegraph: { x = arena.Center.X, z = arena.Center.Z }` when `attack.Kind == "Ritual"` | `BOSSES.md` 3.3, 4.3 |
| 11 | 2 | Wyrm `Orbit` start cue (`stage = "orbit"`) and `WingSweep` `gust` distance | Combat Systems | `src/server/Services/BossAttackService.luau:78-82,123-125` | `wyrmCue` at line 125 with `{ stage = "orbit", orbitRadius: number, orbitHeight: number, impact: number }`; add `{ gust: number? }` at line 80 | `BOSSES.md` 6.1, 6.3 |
| 12 | 2 | `WeaponEffects` connect cue for `ChainScythe` Pull and `TwinDaggers` Launch | Combat Systems | `src/server/Services/WeaponEffects.luau:38-49` | `Characters.Cue("WeaponEffect", e.Id, { effect: "Pull" \| "Launch", targetId: number, targetPos: Vector3, pulledSelf: boolean })` | `PLAYER.md` 3.6.2, 3.7.2 |
| 13 | 2 | `SpellRelease` / `SpellStartup` pillar `points` array for `Shape == "Pillars"` | Combat Systems | `src/server/Services/SpellEffects.luau:86-95`, `src/server/Services/MagicService.luau:32` | `{ points: { { x: number, y: number, z: number, at: number } } }` on `SpellRelease` (and target point on `SpellStartup` for `GraveTendrils`) | `PLAYER.md` 4.4, 4.6 |
| 14 | 2 | `Burn` DoT replicated attributes (`BurnUntil`, `BurnStacks`) | Combat Systems | `src/server/Services/SpellEffects.luau:35-38`, `src/simulation/CombatRules.luau:1605` | `target.Model:SetAttribute("BurnUntil", untilTime); target.Model:SetAttribute("BurnStacks", stacks)` | `PLAYER.md` 6.12 (and burn feedback on 4.3, 4.4, 3.11.2, 4.15) |
| 15 | 2 | `MasteryRankUp` (ranks I to IV) and `Bleed` buildup replication | Combat Systems (HUD toast with game-ui) | `src/server/Services/WorldService.luau:438-442`, `src/simulation/CombatRules.luau:1614` | `Characters.Cue("MasteryRankUp", userId, { weapon: string, rank: number })`; replicate `Bleed: number` or `BleedHigh: boolean` on snapshots | `PLAYER.md` 4.17, 6.11 |
| 16 | 1 | `Pursuit` gap closer missing `motion` field on `Telegraph` | Combat Systems | `src/server/Services/BossAttackService.luau:185-186` | `Telegraph adds { motion: "Pillar" \| "Aerial" \| "Lunge" \| "Teleport" \| nil }` | `BOSSES.md` 7.1 (shared across Shen, Baize, Wu, Twins) |
| 17 | 1 | Wu `BossTeleport` missing departure coordinates (`ox, oy, oz`) before `Characters.Teleport` | Combat Systems | `src/server/Services/BossTactics.luau:88-89` | `{ x: number, y: number, z: number, ox: number, oy: number, oz: number }` | `BOSSES.md` 4.4 |
| 18 | 1 | Phase-break deathblow cue (`phaseBreak = true` or `BossPhaseBreak`) | Combat Systems | `src/server/Services/AIService.luau:1880-1888` | `Characters.Cue("BossPhaseBreak", victim.Id, { boss: string, phase: number })` or `BossFinish` with `{ phaseBreak: boolean }` | `BOSSES.md` 1.15 (plus multi-phase breaks on Baize and Wu) |
| 19 | 1 | Mob `Alert` / `Engage` transition replication | Combat Systems | `src/server/Services/AIService.luau:1285-1356` | `model:SetAttribute("AsuraAIMode", mode)` or `Characters.Cue("MobAlert", agent.Id, { mode: "Alert" \| "Engage" })` | `BOSSES.md` 8.5.3 |
| 20 | 1 | `JadeAegis` ward consumption cue (`WardBreak`) and attribute clear | Combat Systems | `src/simulation/CombatRules.luau:689,727` | Clear `model:SetAttribute("JadeAegisUntil", nil)` and send `Characters.Cue("WardBreak", f.Id, { reason: "Posture" \| "Lethal" })` | `PLAYER.md` 4.7 (and 4.18) |
| 21 | 1 | `Heal` gourd `HealDrink`, `HealComplete`, and `HealInterrupted` cues | Combat Systems | `src/server/Services/WorldService.luau:872-884`, `src/simulation/CombatRules.luau:936-945` | `HealDrink: { duration: number (0.9) }`; `HealComplete: { restored: number }`; `HealInterrupted: {}` | `PLAYER.md` 4.19 |
| 22 | 1 | `Dash` event missing `kind`, `dirX`, `dirZ`, and `iframeDuration` | Combat Systems | `src/simulation/CombatRules.luau:1181` | `{ kind: "Dash" \| "Roll", distance: number, dirX: number, dirZ: number, iframeDuration: number }` | `PLAYER.md` 5.1 |
| 23 | 1 | `PortalTransit` / `AltarTravel` world positions and nearby broadcast | Combat Systems + game-ui | `src/server/Services/OverworldService.luau:444`, `src/server/Services/SanctuaryService.luau:333,349`, `src/server/Services/WorldService.luau:964` | Add `{ fromPos: Vector3, toPos: Vector3 }` and broadcast to nearby clients (`game-ui` keeps local `InterfaceController:Transition`) | `PLAYER.md` 5.11 |
| 24 | 1 | `FogGateSealed` and `RouteOpened` missing physical gate transform | Combat Systems + game-ui | `src/server/Services/WorldService.luau:1277`, `src/server/Services/RouteGates.luau:66` | Add `{ x: number, y: number, z: number, yaw: number, width: number }` (`game-ui` keeps banners/toasts) | `PLAYER.md` 6.8 |

Optional low-priority coordinates noted inline in `PLAYER.md` (not blocking base builds): `EssenceLost` drop coordinates `{ x, y, z }` at `src/server/Services/WorldService.luau:768` (`6.3`), `MaterialFound` source `position` at `src/server/Services/WorldService.luau:439` (`6.4`), and `Deathblow` clip `contactDelay` (`3.14.8`).

---

## 5. Palette keys

Scanning every hex code across `BOSSES.md` (774 total hex tokens, 19 unique) and `PLAYER.md` (819 total hex tokens, 18 unique) shows that 18 of the 19 hexes come verbatim from the five kits in `VFX_STANDARD.md` section 2. The kit needs only 5 four-slot palettes plus 2 shared convenience aliases (`Ink` and `ColdSteel`).

### Kit palette dictionary

```luau
export type KitPalette = { Dark: Color3, Swatch: Color3, Glow: Color3, Core: Color3 }

local Palette = {
	Ink = Color3.fromHex("252B30"),       -- shared dark accent (347 uses: 174 Boss, 173 Player)
	ColdSteel = Color3.fromHex("B7C6CA"), -- neutral steel, wind, snow mist alias (75 uses)

	JadeQi = {
		Dark = Color3.fromHex("252B30"),   -- sumi ink
		Swatch = Color3.fromHex("668B7F"), -- jade (36 uses)
		Glow = Color3.fromHex("5FE0B9"),   -- jade glow (111 uses)
		Core = Color3.fromHex("EFFFF8"),   -- jade core flash (88 uses)
	},
	AsuraCrimson = {
		Dark = Color3.fromHex("1A0B0E"),   -- black-red (86 uses)
		Swatch = Color3.fromHex("9E4041"), -- crimson (65 uses)
		Glow = Color3.fromHex("FF3B4E"),   -- crimson glow (116 uses)
		Core = Color3.fromHex("FFE3E6"),   -- crimson core flash (43 uses)
	},
	EmberBronze = {
		Dark = Color3.fromHex("252B30"),   -- sumi ink
		Swatch = Color3.fromHex("D18A56"), -- ember (43 uses)
		Glow = Color3.fromHex("FFB066"),   -- molten glow (86 uses)
		Core = Color3.fromHex("FFF3DC"),   -- ember core flash (46 uses)
	},
	StormFrost = {
		Dark = Color3.fromHex("13203A"),   -- deep storm blue (83 uses)
		Swatch = Color3.fromHex("B7C6CA"), -- cold sky / ColdSteel (75 uses)
		Glow = Color3.fromHex("9FD0FF"),   -- storm / frost glow (126 uses)
		Core = Color3.fromHex("FFFFFF"),   -- pure white core (80 uses)
	},
	SacredGold = {
		Dark = Color3.fromHex("252B30"),   -- sumi ink
		Swatch = Color3.fromHex("877151"), -- aged dull bronze, never green (163 uses)
		Glow = Color3.fromHex("FFD27A"),   -- sacred gold glow (96 uses)
		Core = Color3.fromHex("FFFBEA"),   -- warm white core (48 uses)
	},
}
```

### Usage summary by kit

| Palette key | Dark | Swatch | Glow | Core | Primary uses |
|---|---|---|---|---|---|
| `JadeQi` | `#252B30` | `#668B7F` | `#5FE0B9` | `#EFFFF8` | Player default arts, Unarmed / Guandao / WarFan / Catalyst Qi, Shen Phase 1, SpiritTalismans spells, Dash i-frames |
| `AsuraCrimson` | `#1A0B0E` | `#9E4041` | `#FF3B4E` | `#FFE3E6` | Shen Phase 2, Dao, Calamity Bone Cleaver, AbyssalVoid spells, Bleed / Blood hits, Deathblow |
| `EmberBronze` | `#252B30` | `#D18A56` | `#FFB066` | `#FFF3DC` | ColossalHammer, Slumbering Titan, Horned Bulwark, Odachi, CrimsonFlame spells, Hollow-Bell Warden, Forge |
| `StormFrost` | `#13203A` | `#B7C6CA` | `#9FD0FF` | `#FFFFFF` | Azure Wyrm, Venerable Baize, Marshal Voss, TwinDaggers, Heaven-Piercing Guandao, CelestialThunder spells |
| `SacredGold` | `#252B30` | `#877151` | `#FFD27A` | `#FFFBEA` | Sovereign Wu Phase 1, Prayer of the Defiled, Deflect / Parry, Signature Finisher, Level Up, Essence, ground dust |

### Stray hexes to snap to a key

| Stray hex | Occurrences | Where found | Snap to |
|---|---|---|---|
| `#E2DED2` | 3 (only in `BOSSES.md`) | `BOSSES.md:1036,1069,1070` (`8.2.2 ThrownSalt`, copied from `GameFeelController.luau:244` `Color3.fromRGB(226, 222, 210)`) | `StormFrost.Swatch` (`ColdSteel` `#B7C6CA`) or `EmberBronze.Core` (`#FFF3DC`) with `LightEmission = 0` |
| `#DDE7E3` | 1 (prototype only) | `outputs/research/styl-vfx/prototype/client/HeroFx.luau:302` (`WindPuff`) | `JadeQi.Core` (`#EFFFF8`) or `ColdSteel` (`#B7C6CA`) |
| `#968876` | 1 (prototype only) | `outputs/research/styl-vfx/prototype/client/InkDraw.luau:60` (`DUST_NEUTRAL = RGB(150, 136, 118)`) | `SacredGold.Swatch` (`#877151`) lerped with sampled ground colour |
| `#8A41D7` / `#DCCD5A` | Legacy client table | `src/client/Controllers/BossEffects.luau:23-24` (`Void` purple `138, 65, 215` and `Lightning` yellow `220, 205, 90`) | `SacredGold` / `AsuraCrimson` + `Ink` (for Wu `Void`) and `StormFrost` (for `Lightning`) |

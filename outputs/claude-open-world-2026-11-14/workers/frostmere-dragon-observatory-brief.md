# Frostmere Ice Dragon and Ruined Observatory: Blender Production Brief

## 1. Concept Sheet Audit (`frostmere_1_sheet.webp`)

The concept sheet `outputs/claude-open-world-2026-11-14/concepts/frostmere_1_sheet.webp` was converted to PNG (`1536 x 1024` RGB, MEASURED) and inspected directly. It contains three horizontal rows, each pairing an environment painting on the left with orthographic piece breakdowns and a standing human scale silhouette on the right: Top = Frozen Waterfall Shrine, Middle = Ice Dragon, Bottom = Ruined Observatory.

### What the concept sheet actually shows

- **Ice Dragon (Middle row):**
  - **Silhouette:** A colossal serpentine dragon skeleton (pure bone, no flesh) rising out of a dark reflective frozen lake in three diminishing undulations across the water. A massive horned skull rests low on the left edge of the ice, followed by a tall arched ribcage tunnel whose ribs curve overhead from an elevated spine down into the lake ice, then a second lower serpentine arch further back, and a receding spine/tail toward the far shore.
  - **Skull and bone detail:** Wide-open gaping jaws armed with rows of long curved fangs in both upper and lower jaws; deep hollow eye sockets and nasal openings; two long swept-back main horns plus secondary spiky dorsal/brow horns and cheek spines; prominent rear-swept dorsal neural spines running down the entire arching vertebral column.
  - **Ice interaction:** Fractured, angular plates of pale blue-cyan lake ice heave upward around the jaw base and every rib-foot entry point; dense, irregular icicles hang beneath the open jaws, teeth, horns, spine underside, and inner rib arches. The lake surface itself is dark slate-blue reflective ice crossed by bright white fracture lines and flanked by snow-drifted rocky shores.
  - **Scale cues:** In the right-hand breakdown, a standing human figure (`5.5` studs tall, MEASURED reference from `make_figure()`) stands directly beside the skull. Relative to that silhouette, the skull measures roughly `3.2x` human height to the brow (`~18` studs), `5.2x` to the horn tips (`~29` studs), and `6.5x` in length (`~36` studs). In the landscape painting, the main ribcage arches tower `4x` to `6x` human height clear above the ice surface, making a walkable bone tunnel over the frozen lake.
  - **Colour:** Cool weathered off-white/grey bone with dark crevice shading and pale warm-ivory highlights; translucent-looking glacial blue-white fractured ice slabs and icicles; dark blue-grey lake surface. No bright neon glow.

- **Ruined Observatory (Bottom row):**
  - **Silhouette:** A monumental circular stone observatory standing alone on a snow-covered rocky alpine ridge against jagged distant peaks. A broad stepped stone platform rises from snow-packed boulders, climbed by a wide monumental front staircase flanked by low stone balustrades and ruined piers. Above the platform sits a tall, open-arched circular colonnade drum (`Rotunda`) topped by a broken ribbed dome whose front sector has collapsed away to frame a giant bronze armillary sphere standing on a stepped circular dais directly inside the breached rotunda.
  - **Architecture and props:** Classical round-headed stone arches with heavy chamfered/rusticated piers, fluted stone columns with moulded bases and capitals, carved entablature and cornice, standing ruined half-arch pier fragments, stone stairs with flanking cheek walls, two stone balustrade variants, and tattered deep-crimson hanging banners on iron crossbars (hanging both from the rotunda piers and on freestanding frames).
  - **Scale cues:** In the breakdown, the standing human silhouette (`5.5` studs) stands beside the Armillary Sphere and measures roughly `1/5` to `1/6` of the sphere-plus-plinth height (`~30..35` studs in the turnaround; scaled up for ridge-top landmark legibility below). The open colonnade drum arches tower roughly `4x` to `5x` human height.
  - **Colour:** Pale weathered light grey-taupe granite/limestone (not dark slate) with dark mortar joints, heavy white snow caps, and pale blue icicles; dark aged bronze with warm muted antique-gold engraved degree bands and dome rib trim (minimal bright green verdigris); deep weathered crimson/burgundy cloth banners printed with a muted gold spoked star-wheel/armillary emblem.

### Direct contradictions with the previous (unviewed) brief

1. **Dragon spine and sternal bars:** The previous brief put `Frost_Dragon_SpineTail` "partially buried along the lake ice" and tied `RibArch_A` at ice level with a "sternal bar". On the sheet, the spine arches high overhead with prominent rear-swept neural spines, ribs plunge down on both sides directly into heaved ice slabs, and there are **no sternal bars** blocking the ice walkway.
2. **Dragon jaw and horns:** The previous brief described a "slightly open lower jaw". The sheet shows a wide-open gaping jaw packed with long curved fangs and multi-pronged swept-back horns with brow/cheek spikes.
3. **Ice displacement omitted:** The previous brief only specified a `0.3`-stud thin `IceGlaze` offset shell over bones. The sheet relies heavily on **tilted heaved ice slabs** wedged around every bone entry into the lake plus hanging icicle curtains.
4. **Observatory rotunda height and armillary framing:** The previous brief specified a short `16`-stud solid stepped drum (`Frost_Rotunda`) and separated `Frost_ArmillarySphere` into an exterior courtyard sculpture. The sheet shows a tall open-arched colonnade drum crowned by the breached dome **directly framing the giant Armillary Sphere** on a central stepped dais, with the courtyard and colonnade wrapping around it.
5. **Observatory stone, bronze, and banners:** The previous brief assumed dark slate stone, heavy verdigris bronze, and bronze keystones on arches. The sheet shows pale cool-warm weathered limestone/granite, dark bronze with warm antique-gold engraved bands, carved stone archivolts without bronze keystones, and deep crimson/burgundy banners with gold star-wheel sigils hanging on both rotunda piers and stands.
6. **Observatory `ArchFragment` and `StairModule`:** The previous brief made `ArchFragment` a lying rubble pile. The sheet shows a **standing vertical ruined half-arch pier** (plus a separate rubble stump), and stairs explicitly have flanking cheek walls.
7. **Observatory world coordinates (from Part A survey):** The previous brief placed the Observatory at `(-4950, -7300)` claiming it was `~600` studs south of `Altar_SnowRefuge -> S5_WhitePass`. In `src/shared/Overworld.luau`, north is `-Z`: `Z = -7300` is **north** of the road (`431.8` studs north of `Refuge -> WhitePass`, `258.3` studs north of `S3 -> WhitePass`, MEASURED), and `(-4950, -7300)` sits on a steep `0.540` slope (`827.42` studs MEASURED) `158.1` studs ESE of the actual ridge crest at `(-5100, -7350)` (`887.9` studs MEASURED).

---

## 2. Constraints, Skills, and Pipeline Conventions

Tag convention: every numeric figure below is labeled **MEASURED** (from `src/` or Luau CLI terrain runs) or **PROPOSED** (design/modelling specification).

- **Hard asset constraints (creator standing rules):**
  - Every exported sub-mesh strictly under **`18,000` triangles** (target under **`12,000`**, PROPOSED working headroom).
  - Texture maps: **`2048 x 2048`** PBR maps only (`Color`, `Normal`, `Roughness`, `Metalness`).
  - **Never run Decimate.** Author clean topology directly at target budget (or retopologise/bake from high-poly sculpt onto clean low-poly via `tools/blender/ingest_sculpt.py` or `vesp_bake.py` per `LANDMARK-BUILD-SPEC.md`).
  - **Sources:** CC0, CC-BY (credit in `outputs/vesperhold/THIRD_PARTY.md` and `assets/CREDITS.md`), or MIT only. All modelling **procedural in Blender** (no Meshy, no Creator Store, no NC/ND/paid/unlicensed imports).
  - Run one heavy Blender job at a time under `work/vesperhold-claude/heavy.lock`.
- **Blender skills verified present (`C:\Users\disha\.claude\skills\`):**
  - `blender-director/SKILL.md` (`v1.0.0`, MIT) and `blender-modeler/SKILL.md` (`v1.0.0`, MIT) both exist under `~/.claude/skills/`. Apply them directly during production:
    - **Director workflow (`blender-director`):** `1. ANALYZE -> 2. PLAN -> 3. BRIEF -> 4. DELEGATE -> 5. EXECUTE -> 6. VALIDATE -> 7. DELIVER`. For reference-sheet matching, match camera angle and primary massing silhouette against `frostmere_1_sheet.webp` before adding micro-detail, then run iterative render comparison shots.
    - **Scene organization (`blender-modeler`):** Structure each Blender script under `COL_Project` with `COL_Reference` (5.5-stud human scale figure), `COL_Blockout`, `COL_Geo` (final meshes), `COL_Collision` (walkable proxy bounds), and `COL_Instances` (arrayed rib/arch checks).
    - **Non-destructive stack order (`blender-modeler`):** `Mirror -> Array -> Solidify -> Boolean -> Bevel -> Weighted Normal` (apply scale before booleans; keep booleans live until export prep; merge by distance and recalculate normals on cleanup; verify manifold geometry and zero loose vertices).
- **Anti-slop craft standard:** Apply `.agents/skills/antislop/antislop/SKILL.md` in `during` mode (C-1 Intentionality, C-2 Functional Completeness, C-3 Content-Driven Composition, C-4 Resilience, C-5 Evidence Over Claims).
- **Project helper API and paths:**
  - Target scripts: `tools/blender/overworld/frostmere_dragon.py` and `tools/blender/overworld/frostmere_observatory.py`.
  - Reuse `tools/blender/overworld/slice_kit.py`, `saltreach_lib.py`, and `saltreach_sword.py` (`obj`, `bx`, `cyl`, `lathe`, `tube`, `loft_beam`, `blk`, `rock`, `blob`, `moved`, `shoot`, `setup_render`, `make_figure`). For the organic dragon skull, follow `LANDMARK-BUILD-SPEC.md` lines 14-16: procedural SDF/metaball blockout + displacement sculpt (as in `vesperhold_figures.py` / `vesperhold_gargoyles.py`), baked onto an under-18k clean mesh.
  - Export GLBs and `family_frostmere.json` to `assets/source/overworld/frostmere/` (do not overwrite the existing `Frost_` kit in `assets/source/overworld/upload/frostmere/` without checking ownership).
  - Coordinates: `1` Blender unit = `1` stud, `Z` up (`Y` up on GLB export), base centre at `(0, 0, 0)`, front faces `-Y`. Support `FROST_NORENDER=1` to skip renders during geometry passes.

---

## 3. Separate Silhouettes and Reveal Sequences (All Three Frostmere Landmarks)

Part A sightline and bearing runs (`scratchpad/agy/measure_frostmere.luau` and `measure_edge_and_extras.luau`, eye = `heightAt + 5.5` studs, `25`-stud road spacing) establish that all three Frostmere hero landmarks occupy **separate angular sectors and elevation bands** across every major vantage point, never stacking on the same skyline.

### Skyline separation by bearing and elevation (MEASURED from Part A)

Target assumptions tested in Part A:
- **Frozen Waterfall Shrine:** East headwall at `(-2550, -5050)`, base `439.4` (MEASURED), `+350` cliff/belfry top -> `Y = 789.4` (PROPOSED).
- **Ice Dragon:** Frozen Lake centre `(-4400, -5800)`, base `540.06` (MEASURED), `+50` skull/arch crest -> `Y = 590.1` (PROPOSED).
- **Ruined Observatory:** Ridge crest `(-5100, -7350)`, base `887.9` (MEASURED), `+75` broken-dome top -> `Y = 962.9` (PROPOSED; see §5 for `86`-stud final height -> `Y = 974`).

| Vantage Point `(X, Z)` | Frozen Waterfall Shrine Bearing / Elev / LOS | Ice Dragon Bearing / Elev / LOS | Ruined Observatory (Crest) Bearing / Elev / LOS | Min Angular Separation Between the 3 Landmarks |
|---|---|---|---|---|
| `S1_HeadwaterGorge (-2800, -5100)` | `101.3°` (E) / `+50.0°` / YES | `293.6°` (WNW) / `+3.4°` / YES | `314.4°` (NW) / `+8.4°` / YES | `20.8°` (Dragon vs Obs, plus `5.0°` vertical separation) |
| `Altar_SnowRefuge (-3400, -6400)` | `147.8°` (SSE) / `+5.9°` / YES | `239.0°` (WSW) / `-1.7°` / YES | `299.2°` (WNW) / `+9.8°` / YES | `60.2°` (Dragon vs Obs); `91.2°` (Shrine vs Dragon) |
| `Refuge -> WhitePass mid (-4431, -6429)` | `126.2°` (SE) / `+3.9°` / YES | `177.2°` (S) / `-3.6°` / YES | `324.0°` (NW) / `+16.3°` / YES | `51.0°` (Shrine vs Dragon); `146.8°` (Dragon vs Obs) |
| `S3_Watchpost (-3500, -7300)` | `157.1°` (SSE) / `-0.8°` / YES | `211.0°` (SSW) / `-7.6°` / YES | `271.8°` (W) / `+5.0°` / YES | `53.9°` (Shrine vs Dragon); `60.8°` (Dragon vs Obs) |
| `S4_LakeMargin (-4400, -5800)` | `112.1°` (ESE) / `+7.0°` / YES | Foreground (`0` st) | `335.7°` (NNW) / `+13.8°` / YES | `136.4°` (Shrine vs Obs) |
| `S5_WhitePass (-5500, -6800)` | `120.7°` (ESE) / `-1.9°` / YES | `132.3°` (SE) / `-12.0°` / NO | `36.0°` (NE) / `+4.9°` / YES | `84.7°` (Obs vs Shrine) |

### Distinct silhouette roles and reveal sequences

1. **Frozen Waterfall Shrine (Vertical Ice-and-Pagoda Wall):**
   - **Silhouette:** Tall vertical frozen cataract curtains (`300..500` studs cliff, PROPOSED) locking an upturned-eave stone bell tower (`140..220` studs, PROPOSED) into the cliff face, with a warm lantern-lit timber shrine pavilion at the foot.
   - **Reveal sequence (MEASURED):** First visible at `s = 0` on `Altar_BambooShrine -> S1_HeadwaterGorge` (`1450.9` studs away) and continuously visible (`69/69` samples, **NO** mid-climb occlusion on the current straight ramp). To earn a 3-beat reveal (distant Bellwood glimpse -> hidden mid-climb -> emerge on a gorge terrace), add a foreground terrain shoulder/bend near `(-2650, -4550)` when the gorge terrain pass runs.
2. **Ice Dragon (Horizontal Multi-Arched Bone Skeleton over Dark Lake Ice):**
   - **Silhouette:** Low, sweeping multi-loop horizontal bone arc crossing the flat dark lake basin, reading below eye level from Snow Refuge (`-1.7°` MEASURED) and from the White Pass road (`-3.6°` to `-8.2°` MEASURED) so its pale rib arches contrast against the dark blue ice rather than the sky.
   - **Reveal sequence (MEASURED, YES):** First glimpsed at `s = 1600` on `Altar_BambooShrine -> S1_HeadwaterGorge` (`1819.4` studs) and along `S1 -> Altar_SnowRefuge` (`VIS[0..1125]`), **hidden during the climb** `HID[1150..1475]` (`(-3191, -6082)` to `(-3357, -6338)`), **re-revealed on the Snow Refuge terrace** `VIS[1500..1550]` (`1166.2` studs), then continuously visible down `Altar_SnowRefuge -> S4_LakeMargin` (`53/53`). On `Altar_SnowRefuge -> S5_WhitePass`, it hides again across `HID[225..1125]` before opening into a dramatic close overlook (`630.2` studs) across `VIS[1150..1800]`.
3. **Ruined Observatory (Circular Breached Dome + Armillary Sphere on Alpine Skyline):**
   - **Silhouette:** Crisp circular drum and shattered bronze-ribbed dome framing a spherical armillary skeleton silhouetted directly against the open sky (`+9.8°` from Snow Refuge, `+16.3°` to `+19.3°` climbing toward White Pass, `+4.9°` even from `S5_WhitePass` itself when placed on the `(-5100, -7350)` crest, MEASURED).
   - **Reveal sequence (MEASURED, YES on main route):** First glimpsed at `s = 1400` on `Altar_BambooShrine -> S1_HeadwaterGorge` (`3504.3` studs to crest). Leaving Snow Refuge on `Altar_SnowRefuge -> S5_WhitePass`, the player sees a far skyline glimpse across `VIS[0..300]` (`1947.4` studs), **loses sight during the basin crossing** `HID[325..975]` (`(-3661, -6584)` to `(-4260, -6462)`), and gets a **full unbroken reveal** up the pass climb across `VIS[1000..2400]` (closing to `455.1` studs at `(-5128, -6896)`).

---

## 4. Ice Dragon Specification (`tools/blender/overworld/frostmere_dragon.py`)

### Macro layout, skeleton length, and walkthrough clearances

- **Lake context (MEASURED):** `Overworld.TerrainDef.FrozenLake` is centred at `(-4400, -5800)` with radius **`300` studs** (`600`-stud diameter, `Overworld.luau:648`). Current surface height varies from `526.86` to `577.60` studs (`540.06` at centre, MEASURED). **Prerequisite terrain edit:** add a flat `FrozenLake` pad (`R = 300`, `Blend = 80`, `Y = 540` PROPOSED) so all bone footings and ice-heave collars seat flush on one ice plane.
- **Skeleton length vs lake radius (PROPOSED):**
  - Total 3D curved skeletal arc length: **`440` studs** (PROPOSED) across three serpentine undulations (`390`-stud straight-line chord from skull snout to tail tip, **`1.30x` the `300`-stud lake radius** and **`65%` of the `600`-stud lake diameter**).
  - Alignment: Skull emerges near the NE quadrant at `(-4235, 540, -5675)` facing ENE/NE toward the Snow Refuge approach and gorge (`~90` studs inside the NE shore, keeping clear of the `S4 -> S1` shortcut); main tall ribcage arch crowns near `(-4340, 540, -5755)`; mid-lake dip and second smaller rib arch cross `(-4435, 540, -5830)`; lower undulating spine and whip tail recede SW to `(-4545, 540, -5925)` (`~110` studs inside the SW shore).
- **Walkthrough rib-arch clearances (PROPOSED, verified against `5.5`-stud player and `10.5..16`-stud camera boom in `CameraController.luau:26,28`):**
  - **Minimum clear walkable width** between inner faces of opposing rib feet (and inside ice-heave collars): **`22` studs** on medium arches (`28..38` studs on the primary foreground ribcage arches). Keeps `>= 11` studs clear on each side of a centered player so side-strafing and camera shoulder offset (`1.8` studs) never snag.
  - **Minimum clear walkable height** from lake ice to the lowest overhead rib/spine soffit (including hanging icicle tips): **`24` studs** on pass-through arches (`28..42` studs clear height under the primary arch crown). Prevents `CameraClearance.crane` (activates under `12.8`-stud probe squeeze) from triggering overhead when walking down the rib tunnel.
  - **Landmark peak height:** Skull brow crest at **`38` studs** and swept dorsal horn tips at **`50..54` studs** above the `Y = 540` lake surface (PROPOSED; matches the `+50`-stud target tested in Part A sightlines). Primary ribcage spine crown peaks at **`46..50` studs** (dorsal neural spines reaching `54` studs).

### Ice displacement geometry (PROPOSED)

Every point where bone pierces the frozen lake must show physically displaced ice, not a clean intersection:
- **Heaved lake-ice slabs (`Frost_Dragon_IceHeave_A` and `B`):** Clusters of `4` to `7` angular, faceted flat-topped glacial slabs (`14..26` studs long, `6..14` studs tall, `2.5..5` studs thick) tilted outward at `20°..55°` around the skull jaw base, each rib-foot pair, and spine plunge/re-emergence zones, mimicking broken sheet ice forced upward by the skeleton.
- **Pressure-collar fracture skirt:** Low radial ice-rubble ring (`32..48` studs across at the skull, `16..24` studs at each rib foot, `1.5..3.5` studs tall) blending the tilted slabs into the flat lake surface.
- **Hanging icicle curtains:** Built into the skull, rib-arch, and spine undersides as irregular clustered stalactites (`3..14` studs long, varied root radii `0.4..1.4` studs, never equal length or even spacing), stopping cleanly above the `24`-stud walkable clearance envelope on rib tunnels.

### Ice Dragon piece list (`X x Y(up) x Z` in studs, all dimensions and tri targets PROPOSED)

All piece names avoid collisions with existing `FROSTMERE_KIT` entries in `src/shared/BiomeDressing.luau:250-283`.

1. **`Frost_Dragon_Skull`** (Bbox `38 x 52 x 62`, horn tips to `Y = 52`, jaw resting on ice)
   - **Form:** Wide-open toothed cranium and lower jaw (`~35°` gape, `12..16` curved fangs per jaw arcade), deep hollow orbital/temporal/nasal fenestrae, heavy ridged brow, two thick primary swept-back horns plus secondary jagged brow and cheek spines, hanging jaw/horn icicles, and base-embedded ice heave collar.
   - **Sub-meshes & budget:** `Cranium` (`Frost_Bone`, `9,000..11,500` tris), `LowerJawTeeth` (`Frost_Bone`, `5,000..7,500` tris), `IceHeaveIcicles` (`Frost_IceGlaze`, `4,000..6,500` tris). Every sub strictly `< 18,000` tris.
   - **Method:** Procedural SDF/metaball blockout + displacement sculpt baked to clean low-poly (`ingest_sculpt.py` / `vesp_bake.py`); `tube` for horns/fangs; fractured `blk` for ice slabs.

2. **`Frost_Dragon_RibArch_Tall`** (Bbox `48 x 50 x 36`; interior walkable clearance `32` wide x `34` high)
   - **Form:** Elevated arching 3-vertebra spine section crowned with rear-swept dorsal neural spines (`6..10` studs tall), carrying 3 pairs of broad tapered curved ribs plunging down on both sides directly into tilted ice-heave collars (no sternal bar). Rib spacing varied `+-20%` (`9..13` studs) and slight asymmetric rib cant.
   - **Sub-meshes & budget:** `Bone` (`Frost_Bone`, `8,000..11,500` tris), `IceDisplacement` (`Frost_IceGlaze`, `3,500..6,000` tris: foot heave slabs + inner-arch hanging icicles).
   - **Method:** Tapered elliptical `tube` sweeps with arc-length UVs, vertebra frustums (`cyl` + sculpted neural fins), tilted `blk` slabs.

3. **`Frost_Dragon_RibArch_Broken`** (Bbox `40 x 40 x 30`; interior walkable clearance `24` wide x `24` high minimum)
   - **Form:** Lower, asymmetric mid-lake arch (matches the third piece in Row 2 of `frostmere_1_sheet.webp`) with `2` intact ribs on one flank and `1` snapped/fractured rib stub on the other, lower dorsal spines, jagged splintered break tips, and smaller heaved ice slabs at the intact feet.
   - **Sub-meshes & budget:** `Bone` (`Frost_Bone`, `6,500..9,500` tris), `IceDisplacement` (`Frost_IceGlaze`, `2,500..4,500` tris).

4. **`Frost_Dragon_SpineTail`** (Bbox `32 x 22 x 120`; two placed end-to-end or scaled for the receding SW arch + tail)
   - **Form:** Undulating rear vertebral column with rear-swept dorsal neural spines and short lateral rib stubs / transverse processes, arching cleanly out of the ice (`18..22` studs peak) and dipping back down into fractured ice drifts before tapering to a curved whip-tail tip.
   - **Sub-meshes & budget:** `Vertebrae` (`Frost_Bone`, `8,000..11,500` tris), `TailTip` (`Frost_Bone`, `3,000..5,000` tris), `IceDisplacement` (`Frost_IceGlaze`, `4,000..6,500` tris).

5. **`Frost_Dragon_IceHeave_A` / `Frost_Dragon_IceHeave_B`** (Bbox `28 x 14 x 24` and `18 x 9 x 16`)
   - **Form:** Standalone modular tilted pressure-ice slab clusters and fracture skirts placed around the skull throat, rib footings, and spine re-entry seams to tie the skeleton into the flat lake plane and break any repeated footing rhythm.
   - **Sub-meshes & budget:** `IceSlabs` (`Frost_IceGlaze`, `2,000..3,800` tris), `SnowDrift` (`Frost_Snow`, `1,000..2,000` tris).

---

## 5. Ruined Observatory Specification (`tools/blender/overworld/frostmere_observatory.py`)

### Site, skyline, footprint, and dimensions

- **Proposed site (PROPOSED, corrected from Part A survey):** True ridge crest at **`(-5100, 888, -7350)`** (`heightAt = 887.9` studs MEASURED, `+60.5` studs higher than the sloped `(-4950, -7300)` site). Sits `1600.8` studs west of `WatchBeacon`, `680.1` studs NE of `S5_WhitePass`, and `277.0` studs north of `S3_Watchpost -> S5_WhitePass` (all MEASURED).
- **Level terrain pad (PROPOSED):** `R = 110` studs, `Blend = 60` studs (`220`-stud diameter flat terrace at `Y = 888`).
- **Broad courtyard and stair (PROPOSED):**
  - Stepped stone podium: **`150 x 130` studs** outer footprint (`8` studs tall in two broad `4`-stud stepped perimeter terraces), framed by snow-packed crag boulders (`Frost_Boulder_A/B/C`) along the ridge edges.
  - Main monumental stair on the SSW road-facing side (`~200°` yaw): **`28` studs wide**, rising `14` studs from the ridge spur path up to the courtyard deck, flanked by stepped stone cheek walls and broken parapet piers.
  - Open forecourt plaza between stair top and rotunda edge: **`>= 32` studs deep** clear paving so players can stop, frame the broken dome and armillary sphere together, or fight a duelist-scale encounter.
- **Explorable colonnade (PROPOSED):**
  - Semicircular/horseshoe outer arcade curving around the courtyard flanks at outer radius **`62` studs** (`124`-stud span across the courtyard wings).
  - Interior covered walkway width: **`16` studs clear**; clear arch opening **`16` studs wide x `22` studs high** (`24`-stud pier-to-pier bay spacing, `28` studs total entablature height). Sized so the `10.5..16`-stud camera moves cleanly through every bay without triggering `CameraClearance.crane`.
  - Mix intact bays (`Frost_ArchModule`) with standing broken half-arches (`Frost_ArchFragment`) and lone fluted columns (`Frost_Column`) so the perimeter reads ruined rather than uniform.
- **Rotunda drum and Broken Dome framing the Armillary Sphere (PROPOSED):**
  - **Rotunda drum (`Frost_Rotunda`):** Open-arched circular colonnade drum, **`68` studs outer diameter** (`56` studs clear inner diameter), **`36` studs tall** (`8` tall classical arched bays around the circumference with fluted pilasters, carved frieze, cornice, and hanging crimson banners on intact piers; front `2` bays collapsed open toward the SSW approach).
  - **Broken Dome (`Frost_Dome_Broken`):** Hemispherical stone-and-bronze ribbed shell seated atop the `36`-stud drum: **`66` studs diameter**, **`34` studs dome rise** (plus `8`-stud stepped podium beneath = **`78` studs** total above courtyard floor / **`86` studs** above terrain pad -> summit `Y = 974` studs, right inside Part A's `60..90`-stud skyline band). Front `120°` sector facing SSW (`~200°`) is deleted directly in `bmesh` (never stacked boxes), leaving jagged stone masonry edges, `12..16` heavy dark-bronze meridian ribs with gold filigree trim (2..3 ribs snapped/bent across the breach), wind-drifted snow caps on intact rear ribs, and irregular icicles hanging from the breach lip.
  - **Armillary Sphere (`Frost_ArmillarySphere`):** Positioned dead centre inside the rotunda directly framed by the dome breach, standing on a **`34`-stud diameter, `8`-stud tall** stepped circular stone dais (`3` concentric steps). Sphere assembly itself is **`40 x 48 x 40` studs** (`56` studs total top above courtyard floor, framed neatly under the `70`-stud inner dome crown with `14` studs of sky gap through the breach). Built from `4` tilted intersecting tapered bronze rings with raised antique-gold engraved degree markings, a central tilted celestial axis rod with polar finials, and stone-and-bronze cradle stanchions.

### Observatory piece list (`X x Y(up) x Z` in studs, all dimensions and tri targets PROPOSED)

1. **`Frost_Rotunda`** (Bbox `68 x 36 x 68`): Open-arched circular colonnade drum with `8` arched bays (`2` front bays breached open), fluted pilasters, carved architrave/cornice, snow ledges, and pier-hung crimson banner anchors. Subs: `Stone` (`Frost_Stone`, `9,000..11,500` tris), `BronzeTrim` (`Frost_Bronze`, `1,500..2,500` tris), `Snow` (`Frost_Snow`, `2,000..3,500` tris), `Banners` (`Frost_Cloth`, double-sided, `1,500..2,500` tris).
2. **`Frost_Dome_Broken`** (Bbox `66 x 34 x 66`): Breached hemispherical stone shell (`120°` open SSW face formed by bmesh face deletion), `12..16` arched bronze/gold meridian ribs (several snapped at the breach), snow drifts on intact sectors, irregular icicle clusters beneath the breach rim. Subs: `Ribs` (`Frost_Bronze`, `7,000..10,000` tris), `Shell` (`Frost_Stone`, `6,000..9,000` tris), `Snow` (`Frost_Snow`, `2,000..3,500` tris), `Icicles` (`Frost_IceGlaze`, `2,000..3,500` tris).
3. **`Frost_ArmillarySphere`** (Bbox `40 x 56 x 40` including `8`-stud stepped dais): Four tilted intersecting tapered bronze/gold celestial rings with degree-band relief, central tilted axis spear/rod, bronze cradle, and `3`-tier circular stepped stone dais. Subs: `Dais` (`Frost_Stone`, `3,000..4,500` tris), `Rings` (`Frost_Bronze`, `7,000..10,500` tris), `AxisCradle` (`Frost_Bronze`, `2,000..3,500` tris), `Snow` (`Frost_Snow`, `1,000..1,800` tris).
4. **`Frost_ArchModule`** (Bbox `24 x 28 x 7`, clear opening `16 x 22`): Single explorable colonnade bay joining two rusticated chamfered stone piers with a semicircular moulded stone archivolt, carved cornice, and snow cap (no bronze keystone, matching sheet). Subs: `Stone` (`Frost_Stone`, `5,000..7,500` tris), `Snow` (`Frost_Snow`, `1,000..2,000` tris).
5. **`Frost_ArchFragment`** (Bbox `18 x 24 x 7`): Standing vertical ruined half-arch pier (one intact pier supporting a snapped half-curve archivolt) paired with a detached low masonry stump and snow pockets (matching Row 3 breakdown). Subs: `Stone` (`Frost_Stone`, `4,000..6,500` tris), `Snow` (`Frost_Snow`, `1,000..1,800` tris).
6. **`Frost_Column`** (Bbox `5.5 x 26 x 5.5`): Standalone fluted stone column (`seg = 16` radial flutes) with stepped moulded base, carved capital, and snow cap. Subs: `Stone` (`Frost_Stone`, `2,500..4,000` tris), `Snow` (`Frost_Snow`, `600..1,200` tris).
7. **`Frost_StairModule`** (Bbox `28 x 14 x 22`): Wide monumental stone stair flight (`6` treads, `2.3` rise x `3.5` tread depth, chipped nosings) enclosed by heavy flanking stone cheek walls and a snow-capped upper landing pier (matching sheet). Subs: `Stone` (`Frost_Stone`, `3,500..5,500` tris), `Snow` (`Frost_Snow`, `1,000..1,800` tris).
8. **`Frost_Balustrade`** (Bbox `16 x 6 x 2.4`): Low stone courtyard parapet with continuous plinth, heavy snow-drifted end piers, chamfered coping rail, and varied-spacing turned stone balusters (including `1..2` missing/chipped baluster gaps). Subs: `Stone` (`Frost_Stone`, `2,500..4,000` tris), `Snow` (`Frost_Snow`, `600..1,200` tris).
9. **`Frost_BannerPole`** (Bbox `9 x 28 x 2`): Dark cold-forged iron twin-finial crossbar frame holding a weathered deep-crimson/burgundy cloth banner with tattered swallowtail hem and gold spoked armillary-star sigil. Subs: `Iron` (`Frost_Iron`, `1,200..2,200` tris), `Cloth` (`Frost_Cloth`, double-sided, `1,200..2,200` tris).

---

## 6. Material and Texture Plan (`2048 x 2048` Maps)

Enforce world-stud UVs on architectural masonry and arc-length UVs on all swept bone, rib, horn, and armillary ring tubes. Avoid uniform tiling, salt-and-pepper speckle noise, and equal-spaced bands.

| Material | Albedo (aligned to `frostmere_1_sheet.webp`) | Roughness (PROPOSED) | Metal (PROPOSED) | Bump / Shader Notes |
|---|---|---|---|---|
| `Frost_Bone` | Cool pale grey-ivory with dark crevice wash and warm pale ridge highlights | `0.68..0.75` | `0.0` | Longitudinal bone grain, joint porosity, and fine hairline cracks |
| `Frost_IceGlaze` | Glacial pale blue-cyan (`#9CC9DF` to `#4B7A96` depth) with directional freeze streaks | `0.10..0.18` | `0.0` | Faceted fracture normal + directional streak bump; **opaque** (no Roblox transparency refraction artefacts; fake depth in albedo + crisp specular) |
| `Frost_Stone` | Pale weathered cool-warm limestone/granite (`#B8B5AE` with `#6E7278` mortar recesses, not dark slate) | `0.82..0.88` | `0.0` | Dressed ashlar grain, chipped arrises, subtle height-based frost dust |
| `Frost_Bronze` | Dark aged bronze (`#4E4335`) with warm muted antique-gold (`#B6985C`) degree bands and edge trim; restrained crevice oxidation only | `0.38..0.50` | `0.95..1.0` | Engraved degree tick marks and fine cast-metal pitting |
| `Frost_Snow` | Cold white (`#E8EEF5`) with faint glacial-blue shadow tint | `0.78..0.84` | `0.0` | Broad wind-drift ripples and subtle sparkle break-up (no high-frequency speckle) |
| `Frost_Iron` | Dark cold-forged iron (`#2F3338`) with frost rim | `0.52..0.60` | `0.90` | Hammer-scale micro-bump (`Frost_BannerPole`) |
| `Frost_Cloth` | Deep weathered crimson/burgundy (`#6B242A`) with muted gold (`#C4A462`) spoked armillary-star emblem | `0.88..0.94` | `0.0` | Coarse woven cloth bump, double-sided (`double=True`), frayed hem silhouette |

---

## 7. Anti-Slop Checks and Render Shots

### Targeted failure modes to prevent while modelling (C-1 to C-5)

- **Uniform rib or arch rhythm:** Vary dragon rib spacing `+-20%`, alternate `RibArch_Tall` and `RibArch_Broken`, and vary ice-heave slab angles (`20°..55°`). Mix intact `Frost_ArchModule` bays with `Frost_ArchFragment` and lone `Frost_Column` bays around the observatory colonnade.
- **Sausage tubes and flat box curves:** Give every rib, horn, and spine segment anatomical taper and joint swelling. Build `Frost_Rotunda` and `Frost_Dome_Broken` with true circular `lathe`/arc geometry and bmesh sector face deletion for the breach.
- **Clean bone-to-ice intersections:** Every rib foot, skull jaw base, and spine re-entry point must sit inside tilted heaved ice slabs and a pressure collar.
- **Stretched UVs or speckle textures:** Compute arc-length UVs on all swept tubes (`Skull` horns, `RibArch`, `SpineTail`, `Dome` ribs, `ArmillarySphere` rings). No salt-and-pepper noise on ice or snow.
- **Triangle budget violations:** Never invoke Decimate; assert `< 18,000` tris per sub-mesh in `obj()`.

### Required check renders (`outputs/claude-open-world-2026-11-14/captures/kit/frostmere/`)

Include `make_figure()` (`5.5` studs) in every eye-height shot and lay a side-by-side contact sheet against `frostmere_1_sheet.webp` (local assembly space, Z up, front `-Y`, all camera coordinates PROPOSED):

| Shot File | Eye `(x, y, z)` | Target `(x, y, z)` | Lens | Verification Goal |
|---|---|---|---|---|
| `dragon_skull_eye.png` | `(44, -68, 5.5)` | `(0, 0, 18)` | `35` mm | Gaping toothed jaw, swept horns, hanging icicles, heaved ice slabs at base, `5.5`-stud figure scale |
| `dragon_tunnel_walk.png` | `(0, -95, 5.5)` | `(0, 30, 14)` | `32` mm | Player-eye walkthrough view down the ribcage tunnel; verify `>= 22` wide x `>= 24` high clear envelope and zero sternal bars |
| `dragon_road_far.png` | `(240, -260, 65)` | `(-60, 30, 18)` | `50` mm | Full `440`-stud skeleton across lake plane from Snow Refuge / White Pass overlook angle |
| `obs_courtyard_eye.png` | `(26, -82, 5.5)` | `(0, 10, 30)` | `32` mm | Monumental stair, courtyard, explorable colonnade, crimson banners, broken dome framing the armillary sphere |
| `obs_colonnade_walk.png` | `(-54, -18, 5.5)` | `(-48, 30, 10)` | `32` mm | Inside the `16`-stud colonnade walkway verifying pier rhythm, arch soffit clearance, and ruined half-arch reads |
| `obs_armillary_close.png` | `(28, -42, 10.0)` | `(0, 0, 28)` | `45` mm | Bronze/gold ring taper, engraved degree relief, stepped dais, `5.5`-stud figure at dais foot |
| `obs_far_silhouette.png` | `(150, -280, 48)` | `(0, 0, 36)` | `50` mm | White Pass climb skyline read of breached dome + armillary sphere silhouette against open sky |

---

## 8. Future Luau Integration Reference (Do Not Edit Luau in This Pass)

When the exported GLBs pass all renders and triangle checks, wire them together across:
- `src/shared/Overworld.luau`: add `TerrainDef.Pad.FrozenLake` (`X = -4400, Z = -5800, Y = 540, R = 300, Blend = 80` PROPOSED) and `TerrainDef.Pad.Observatory` (`X = -5100, Z = -7350, Y = 888, R = 110, Blend = 60` PROPOSED); add `S6_Observatory` node and ridge access edge; add `Overworld.Landmarks.FrostmereObservatory` (`Height = 86`, `Persistent = true`) and `Overworld.POIs` (`IceDragon`, `ObservatoryRuin`).
- `src/shared/FrostmereKitRegistry.luau` and `src/shared/BiomeDressing.luau`: register the `15` new pieces (`6` dragon + `9` observatory) in `FROSTMERE_KIT`, add placement blocks in `snowHeroes()` clear of `Overworld.Vesperhold` (`-2800, 650, -6400`) and `WatchBeacon` (`-3500, 880, -7300`), and run `bash tools/verify_all.sh` plus Studio Play verification.

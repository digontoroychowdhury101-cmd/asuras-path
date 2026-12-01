# Perf: Biome and Slice dressing leads (P3b)

All items are **static lead**s from source reading by agy (read-only, no Studio, no profiling). Counts were computed by agy running luau.exe on SliceDressing.build() and BiomeDressing.plan(id), plus regex counts over src/shared/*KitRegistry.luau, as stated per item. Tri counts are registry tris, not measured draw cost. Line numbers into src/shared/BiomeDressing.luau may drift because another session has uncommitted edits to it (read only here). Counts differ slightly from the earlier P3 pass (for example 1,269 vs 1,266 small Biome foliage parts); this file is the later, computed set.

Scenarios use the card names where they apply: S1 Sanctuary forge idle, S2 Bellwood exit reveal and Vesperhold, S3 repeated encounter.

---

Static audit only (source inspection + offline deterministic data evaluation via `luau.exe` and `python`; no Studio integration, multiplayer, or runtime profiling evidence).

### Target files confirmed
- [BiomeDressingService.luau](file:///C:/Users/disha/AsurasPath/src/server/Services/BiomeDressingService.luau) (data: [BiomeDressing.luau](file:///C:/Users/disha/AsurasPath/src/shared/BiomeDressing.luau))
- [SliceDressingService.luau](file:///C:/Users/disha/AsurasPath/src/server/Services/SliceDressingService.luau) (data: [SliceDressing.luau](file:///C:/Users/disha/AsurasPath/src/shared/SliceDressing.luau))
- [LandscapeBudget.luau](file:///C:/Users/disha/AsurasPath/src/client/Controllers/LandscapeBudget.luau) (plus client night-light/emitter consumer [OverworldAmbience.luau](file:///C:/Users/disha/AsurasPath/src/client/Controllers/OverworldAmbience.luau))

---

### Ranked Findings (by likely steady-state frame-time impact)

#### 1. `LodDetail` (`*_Detail` high-poly canopy sub-meshes) is never read; `Size.Magnitude > 38` pins them visible — **static lead** *(new lead)*
- **Locations:**
  - [SliceDressingService.luau:87-89](file:///C:/Users/disha/AsurasPath/src/server/Services/SliceDressingService.luau#L87-L89), [SliceDressingService.luau:157-159](file:///C:/Users/disha/AsurasPath/src/server/Services/SliceDressingService.luau#L157-L159) (`p:SetAttribute("LodDetail", true) -- the client drops these beyond ~150 studs`)
  - [BiomeDressingService.luau:92-94](file:///C:/Users/disha/AsurasPath/src/server/Services/BiomeDressingService.luau#L92-L94) (`p:SetAttribute("LodDetail", true)`)
  - [LandscapeBudget.luau:28-32](file:///C:/Users/disha/AsurasPath/src/client/Controllers/LandscapeBudget.luau#L28-L32), [LandscapeBudget.luau:53-58](file:///C:/Users/disha/AsurasPath/src/client/Controllers/LandscapeBudget.luau#L53-L58), [LandscapeBudget.luau:136-151](file:///C:/Users/disha/AsurasPath/src/client/Controllers/LandscapeBudget.luau#L136-L151) (`keep()` returns `true` for any part with `part.Size.Magnitude > 38` and never reads `LodDetail`; `Select-String` across all `src/**/*.luau` confirms zero readers of `LodDetail`).
  - Compounded by [SliceDressing.luau:303](file:///C:/Users/disha/AsurasPath/src/shared/SliceDressing.luau#L303) (`SliceDressing.FarVariants = false`), which keeps full near trees beyond 140 studs.
- **Counts:**
  - Computed via `luau.exe` executing `SliceDressing.build()` and `BiomeDressing.plan(id)` across `Biome.Order` (using scaled piece bbox `Size.Magnitude` as proxy for full-crown `*_Detail` mesh bounds; exact per-asset Studio `MeshPart.Size` is **not computed**):
    - **Bellwood (`SliceDressing`):** **399 `LodDetail` sub-meshes / 3,956,152 tris** (44.9% of Bellwood's 8,818,034 total tris); **386** of those placements (**3,890,320 tris**) have scaled piece bbox `Magnitude > 38`.
    - **BiomeDressing (4 regions):** **82 `LodDetail` sub-meshes / 451,904 tris** (`GoldenRavine`: 19 / 110,152; `AridBasin`: 14 / 176,736; `Snowfields`: 0; `MountainAscent`: 49 / 165,016), of which **80** placements (**443,976 tris**) have scaled piece bbox `Magnitude > 38`.
  - Computed via `python` regex `r'_Detail"\]\s*='` over `src/shared/*KitRegistry.luau`: **18** distinct `_Detail` sub-mesh registry keys (`BellwoodKitRegistry`: 5, `SliceKitRegistry`: 2, `AmberfallKitRegistry`: 6, `SaltreachKitRegistry`: 2, `AshenKitRegistry`: 3).
- **What it costs:** Triangles (vertex/fragment shading), draw calls, and shadow-pass geometry within 120 studs. Nearly 4M triangles budgeted to drop beyond ~150 studs ([SliceDressing.luau:24,30](file:///C:/Users/disha/AsurasPath/src/shared/SliceDressing.luau#L24-L30): `TrisLod = 5,200,000` vs `Tris = 9,600,000`) stay rendered out to 900 studs.
- **Scenario:** Bellwood panoramic canopy vistas — `05_pavilion_lane` (`FromArc = 770` toward `Pavilion`), `06_terrace_stair` (`X = -3000, Z = -1983` looking over the pavilion court), and `07_tower_from_glade` (`X = -2203, Z = -1415` toward `TowerMid`); also `AridBasin` (`Salt_Pine_A/B`) and `MountainAscent` (`Ash_Pine_A/B/C`) ridges.
- **Fix sketch:** In [LandscapeBudget.luau:53-57](file:///C:/Users/disha/AsurasPath/src/client/Controllers/LandscapeBudget.luau#L53-L57), detect `item:GetAttribute("LodDetail") == true`, force `Keep = false`, and assign an explicit fade/cull radius or max distance (e.g., 150 studs Detailed / 95 studs Balanced) using the existing `Transparency = 1` cull path at L144-151. The tree's `Leaves_Mass` / `Needles_Mass` / `Boughs` sibling remains visible and keeps the full crown silhouette beyond 150 studs.

---

#### 2. Small foliage (`Size[2] <= 5`) tagged `AsuraFoliageShadow` gets `CastShadow = true` forced back on by `LandscapeBudget` — **static lead** *(prior lead 1 confirmed)*
- **Locations:**
  - [BiomeDressingService.luau:85-99](file:///C:/Users/disha/AsurasPath/src/server/Services/BiomeDressingService.luau#L85-L99): L90 sets `p.CastShadow = def.Size[2] > 5`, then L95-98 tags every `sub.Material == "Grass"` part with `AsuraFoliageShadow` (`AsuraShadowDistance = 120`), even when `CastShadow` was just set `false`.
  - [SliceDressingService.luau:72-96](file:///C:/Users/disha/AsurasPath/src/server/Services/SliceDressingService.luau#L72-L96) (`newPart`: L79 + L90-93) and [SliceDressingService.luau:150-164](file:///C:/Users/disha/AsurasPath/src/server/Services/SliceDressingService.luau#L150-L164) (`tagSub`: L155 + L160-163): sets `p.CastShadow = def.Size[2] > 5`, then unconditionally tags every `Leaves`/`Fronds`/`Blades` part with `AsuraFoliageShadow`.
  - [LandscapeBudget.luau:69-79](file:///C:/Users/disha/AsurasPath/src/client/Controllers/LandscapeBudget.luau#L69-L79), [LandscapeBudget.luau:121-131](file:///C:/Users/disha/AsurasPath/src/client/Controllers/LandscapeBudget.luau#L121-L131), [LandscapeBudget.luau:196](file:///C:/Users/disha/AsurasPath/src/client/Controllers/LandscapeBudget.luau#L196): assumes the tag contract is `CastShadow = true` and flips `part.CastShadow = true` for every tagged part within `range - 6` (114 studs Detailed / 66 studs Balanced), overriding the server's `false`.
- **Counts:**
  - Computed via `luau.exe` executing `SliceDressing.build()` and `BiomeDressing.plan(id)`:
    - **Bellwood (`SliceDressing`):** **618** small (`Size[2] <= 5`) tagged MeshParts (**480,062 tris**) out of 1,603 `AsuraFoliageShadow`-tagged parts (6,053,334 tris).
    - **BiomeDressing (4 regions):** **1,269** small (`Size[2] <= 5`) tagged MeshParts (**951,230 tris**) out of 2,087 tagged parts (`GoldenRavine`: 139 / 212,184 tris; `AridBasin`: 367 / 296,346 tris; `Snowfields`: 382 / 168,420 tris; `MountainAscent`: 381 / 274,280 tris).
    - **Combined:** **1,887** small grass/fern/leaf-litter/lichen/small-shrub MeshParts (**1,431,292 tris**) forced into shadow casters near the camera. (Thin tufts slightly over 5 studs like `Grass_Seed` Y=5.4, `Amber_Grass_Pale` Y=5.1, `Salt_Grass_Tall` Y=6.1 also start `CastShadow = true`; separate subset count: **not computed**.)
- **What it costs:** Shadow casters (shadow-map draw calls and triangles inside the highest-resolution near shadow cascade) plus extra entries walked in `LandscapeBudget.Shadows` every 0.4s.
- **Scenario:** Ground-level dense understory views — Bellwood `03_understory` (`FromArc = 675, FromOff = 15`), `01_glade_arrival` (`X = -2203, Z = -1415`, altar ring ferns/grass), and low-camera walks in `Snowfields`, `MountainAscent`, and `AridBasin`.
- **Fix sketch:** Gate `CollectionService:AddTag(p, FOLIAGE_TAG)` behind `if p.CastShadow then` in [BiomeDressingService.luau:95](file:///C:/Users/disha/AsurasPath/src/server/Services/BiomeDressingService.luau#L95) and [SliceDressingService.luau:90,160](file:///C:/Users/disha/AsurasPath/src/server/Services/SliceDressingService.luau#L90), and also set `CastShadow = false` for `Arch == "Tuft"` / `Slab` litter & lichen / `Grass` tufts regardless of `Size[2] > 5`. Small ground cover does not cast readable shadows; art stays unchanged.

---

#### 3. `CollisionFidelity`, `RenderFidelity`, and `DoubleSided` are never set by either dressing service — **static lead** *(prior lead 4 confirmed)*
- **Locations:**
  - [SliceDressingService.luau:197-258](file:///C:/Users/disha/AsurasPath/src/server/Services/SliceDressingService.luau#L197-L258) (`meshTemplate`, shared with [BiomeDressingService.luau:165](file:///C:/Users/disha/AsurasPath/src/server/Services/BiomeDressingService.luau#L165)), [SliceDressingService.luau:288-293](file:///C:/Users/disha/AsurasPath/src/server/Services/SliceDressingService.luau#L288-L293), [L320-L343](file:///C:/Users/disha/AsurasPath/src/server/Services/SliceDressingService.luau#L320-L343), [BiomeDressingService.luau:188-200](file:///C:/Users/disha/AsurasPath/src/server/Services/BiomeDressingService.luau#L188-L200), [L237-L259](file:///C:/Users/disha/AsurasPath/src/server/Services/BiomeDressingService.luau#L237-L259).
  - Unused data flags: [SliceDressing.luau:94](file:///C:/Users/disha/AsurasPath/src/shared/SliceDressing.luau#L94) (`Grass_Clump.DoubleSided = true`) and [BiomeDressing.luau:396](file:///C:/Users/disha/AsurasPath/src/shared/BiomeDressing.luau#L396) (`if arch == "Tuft" then P[name].DoubleSided = true end`) are never read.
  - Project note: [VesperholdKit.luau:215-250](file:///C:/Users/disha/AsurasPath/src/server/Services/VesperholdKit.luau#L215-L250) and [PbrAssets.luau:39](file:///C:/Users/disha/AsurasPath/src/server/Services/PbrAssets.luau#L39) note that `CollisionFidelity`/`RenderFidelity` cannot be written directly at runtime and must be authored on the template or cooked once via `AssetService:CreateMeshPartAsync` + `ApplyMesh`.
- **Counts:**
  - Computed via `Select-String` across `src/**/*.luau`: **0** writes to `CollisionFidelity`, `RenderFidelity`, or `DoubleSided` in `BiomeDressingService.luau` or `SliceDressingService.luau`.
  - Computed via `luau.exe`: **3,009** Bellwood sub-meshes and **5,729** planned BiomeDressing sub-meshes pass through `meshTemplate`. Exact current values baked on the uploaded cloud `MeshPart` assets: **not computed** (assets live on Roblox cloud).
- **What it costs:** Triangles (if uploaded templates have `RenderFidelity = Precise`, Roblox mesh LOD never thins distant trees, undermining [SliceDressing.luau:302-303](file:///C:/Users/disha/AsurasPath/src/shared/SliceDressing.luau#L302-L303) `FarVariants = false`), memory/physics cooking (`Default`/`PreciseConvexDecomposition` collision geometry retained in memory on thousands of `CanCollide = false` foliage/rock MeshParts), and fragment overdraw (`DoubleSided = true` on non-card solid meshes doubles rasterized faces, while `DoubleSided = false` hides backfaces of grass cards).
- **Scenario:** All regions; worst in long-distance forest views (`05_pavilion_lane`, `07_tower_from_glade`) if `RenderFidelity == Precise`, and on low-memory mobile clients across 3,009+ streamed MeshParts.
- **Fix sketch:** Reuse the [VesperholdKit.luau:215-250](file:///C:/Users/disha/AsurasPath/src/server/Services/VesperholdKit.luau#L215-L250) one-time template-cook pattern in `SliceDressingService.meshTemplate` (or bake at upload time): `CollisionFidelity = Enum.CollisionFidelity.Box` and `RenderFidelity = Enum.RenderFidelity.Automatic` (or `Performance` for small scatter) on all non-colliding foliage/rocks/detail meshes; `Hull`/`PreciseConvexDecomposition` + `Automatic` on walkable structures; and set `p.DoubleSided = (def.DoubleSided == true)` (runtime writable) so only card/tuft meshes disable backface culling.

---

#### 4. `Conifer_Tall` `Needles_*` (plus other untagged foliage subs & Frostmere conifer `Snow` boughs) miss `AsuraFoliageShadow` — **static lead** *(prior lead 3 confirmed + expanded)*
- **Locations:**
  - [SliceDressingService.luau:90-93](file:///C:/Users/disha/AsurasPath/src/server/Services/SliceDressingService.luau#L90-L93) (`newPart`) and [SliceDressingService.luau:160-163](file:///C:/Users/disha/AsurasPath/src/server/Services/SliceDressingService.luau#L160-L163) (`tagSub`): checks only `Leaves`, `Fronds`, `Blades`.
  - [SliceDressing.luau:118](file:///C:/Users/disha/AsurasPath/src/shared/SliceDressing.luau#L118) (`Conifer_Tall`, `Size[2] = 68.5 > 5`, `Needles_Detail:7120`, `Needles_Mass:14112`) and [SliceDressing.luau:309](file:///C:/Users/disha/AsurasPath/src/shared/SliceDressing.luau#L309) (`Conifer_Tall_Far__Needles:768`).
  - Also missed in `SliceDressingService` (`Material == "Grass"`, `Size[2] > 5`, so `CastShadow = true` permanently): `Flowers_Foxglove__Blooms`, `Reed_Clump_B__Heads`, `Grass_Seed__Seeds`, `Moss_Drape__Moss`, and log/stump/root `Moss` subs ([SliceDressing.luau:121-142,263-265](file:///C:/Users/disha/AsurasPath/src/shared/SliceDressing.luau#L121-L142)).
  - Parallel gap in `BiomeDressing`: [BiomeDressing.luau:264-267,363](file:///C:/Users/disha/AsurasPath/src/shared/BiomeDressing.luau#L264-L267) gives `Frost_Fir_A/B/Broad/Sapling` a `Snow` bough sub-mesh with `Material = "Snow"` (1,620–5,436 tris, `Size[2] = 15.9..61.5`), which misses `sub.Material == "Grass"` at [BiomeDressingService.luau:95](file:///C:/Users/disha/AsurasPath/src/server/Services/BiomeDressingService.luau#L95) and keeps casting shadows beyond 120 studs after its `Boughs` sibling stops.
- **Counts:**
  - Computed via `luau.exe` executing `SliceDressing.build()` and `BiomeDressing.plan("Snowfields")`:
    - **Bellwood:** **32 `Conifer_Tall`** placements -> **64 untagged `Needles_*` MeshParts / 679,424 tris**; plus **172** other untagged `Material == "Grass"` & `Size[2] > 5` sub-meshes (**135,162 tris**).
    - **Snowfields:** **47** untagged `Frost_Fir_*__Snow` conifer bough MeshParts (**192,900 tris**).
- **What it costs:** Shadow casters (shadow-map triangles and draw calls beyond 120 studs / 72 studs Balanced, out to max shadow cascade range).
- **Scenario:** Bellwood mid/far views (`04_broken_tower` `FromArc = 420`, `05_pavilion_lane` `FromArc = 770`, `07_tower_from_glade` `X = -2203, Z = -1415`) and `Snowfields` looking across snow-fir slopes beyond 120 studs.
- **Fix sketch:** In [SliceDressingService.luau:90,160](file:///C:/Users/disha/AsurasPath/src/server/Services/SliceDressingService.luau#L160), add `subName:find("Needles", 1, true)` (or match `sub.Material == "Grass"` gated by `p.CastShadow`). In [BiomeDressingService.luau:95](file:///C:/Users/disha/AsurasPath/src/server/Services/BiomeDressingService.luau#L95), also tag conifer `Snow` bough caps (`sub.Name == "Snow" and def.Arch == "Conifer"`). Identical shadows within 120 studs.

---

#### 5. Shared `Template` attaches `__Glow` `PointLight`s (with zero distance culling!) and `Mushroom_*__Caps` `ParticleEmitter`s — **static lead** *(prior lead 5 confirmed)*
- **Locations:**
  - [SliceDressingService.luau:230-255](file:///C:/Users/disha/AsurasPath/src/server/Services/SliceDressingService.luau#L230-L255) (`meshTemplate`, shared with `BiomeDressingService` via [SliceDressingService.luau:543](file:///C:/Users/disha/AsurasPath/src/server/Services/SliceDressingService.luau#L543) and [BiomeDressingService.luau:165](file:///C:/Users/disha/AsurasPath/src/server/Services/BiomeDressingService.luau#L165)):
    - L232-239 adds a `PointLight` (`Range = 20`, `Shadows = false`, tagged `AsuraLanternLight`) to every `*__Glow` sub-mesh — which in [BiomeDressing.luau:52,145-177,193,220-233,294,325,327](file:///C:/Users/disha/AsurasPath/src/shared/BiomeDressing.luau#L145-L177) includes houses, stalls, arcades, shrines, pavilions, gates, and lantern strings, not only lantern posts.
    - L242-255 adds a `ParticleEmitter` (`GlowSpores`, `Rate = 6`, `Lifetime = 2.5..4`, `Size` up to 2.4, tagged `AsuraGlowCap`) to every `Mushroom_*__Caps`.
  - [OverworldAmbience.luau:77-88](file:///C:/Users/disha/AsurasPath/src/client/Controllers/OverworldAmbience.luau#L77-L88): enables **every** `AsuraLanternLight` globally at dusk/night (`level > 0.05`) with **no distance check** and writes `light.Brightness` on all of them every 0.5s. `AsuraGlowCap` is distance-culled to `CAP_RANGE = 160` studs (`level > 0.3`), but has no total particle cap and no quality/effects scaling.
  - [LandscapeBudget.luau:59-64](file:///C:/Users/disha/AsurasPath/src/client/Controllers/LandscapeBudget.luau#L59-L64): only registers `PointLight`s and `ParticleEmitter`s under `Sanctuary`, leaving all `Map_Overworld` lights/emitters unmanaged by `LandscapeBudget`.
- **Counts:**
  - Computed via `luau.exe` executing `SliceDressing.build()` and `BiomeDressing.plan(id)`:
    - **`__Glow` `PointLight`s:** **173** total (**37** in Bellwood + **82** in `GoldenRavine` + **42** in `AridBasin` + **3** in `Snowfields` + **9** in `MountainAscent`; additional landmark lights from `LandmarkWorld.luau:254,272` not counted here). Registry check (`python` regex `r'__Glow"\]\s*='`): **24** distinct `*__Glow` sub-mesh types across the registries.
    - **`Mushroom_*__Caps` `ParticleEmitter`s:** **20** in Bellwood, **0** in BiomeDressing (~15–24 live 2.4-stud additive particles per active cluster inside 160 studs).
- **What it costs:** GPU dynamic-light shading & cluster-grid cost at night (all streamed `AsuraLanternLight` instances active simultaneously regardless of distance), pixel fill-rate/overdraw from unthrottled 2.4-stud additive spore sprites on mobile/Balanced, and 0.5s client CPU `GetTagged` + property writes.
- **Scenario:** Dusk/night in `GoldenRavine` (82 lights across ravine town/bridges/shrines), `AridBasin` (42 lights in Saltreach Bazaar), and Bellwood road (`02_road_lanterns`, `FromArc = 215` to `330` — 37 lights + up to 20 mushroom clusters nearby).
- **Fix sketch:** Add camera-distance culling to `AsuraLanternLight` in [OverworldAmbience.luau:77-82](file:///C:/Users/disha/AsurasPath/src/client/Controllers/OverworldAmbience.luau#L77-L82) (e.g., 140 studs Detailed / 85 studs Balanced — well beyond a `Range = 20` light's visible pool), track tags via `GetInstanceAddedSignal`/`RemovedSignal` instead of calling `GetTagged` every 0.5s, and only write `Brightness` when changed. Scale `AsuraGlowCap` `Rate` and `CAP_RANGE` by quality tier and `Effects.decor(false)`. Night visuals near the camera stay identical.

---

#### 6. `PartBudget = 1500` real-vs-placeholder mismatch causes build-then-Destroy thrashing in `sweep()`, plus unpaced drops/unloads and `LandscapeBudget` sweep overhead — **static lead** *(prior lead 6 confirmed + expanded)*
- **Locations:**
  - [BiomeDressing.luau:1687](file:///C:/Users/disha/AsurasPath/src/shared/BiomeDressing.luau#L1687) (`PartBudget = 1500`) and [BiomeDressing.luau:2083-2113](file:///C:/Users/disha/AsurasPath/src/shared/BiomeDressing.luau#L2083-L2113) (trims using placeholder silhouette `pl.Parts`, not real `#def.Subs`).
  - [BiomeDressingService.luau:38-41](file:///C:/Users/disha/AsurasPath/src/server/Services/BiomeDressingService.luau#L38-L41) (`SWEEP = 0.5`, `ACTIVATE = 1000`, `UNLOAD_AFTER = 60`), [L413-L433](file:///C:/Users/disha/AsurasPath/src/server/Services/BiomeDressingService.luau#L413-L433) (`buildPiece`), [L444-L454](file:///C:/Users/disha/AsurasPath/src/server/Services/BiomeDressingService.luau#L444-L454) (`ModelStreamingMode.Atomic` cells mutated per-piece), [L463-L516](file:///C:/Users/disha/AsurasPath/src/server/Services/BiomeDressingService.luau#L463-L516) (`sweep`), [L489-L491 & L502-L504](file:///C:/Users/disha/AsurasPath/src/server/Services/BiomeDressingService.luau#L489-L504) (`dropPiece` without `pace()`), [L347-L354](file:///C:/Users/disha/AsurasPath/src/server/Services/BiomeDressingService.luau#L347-L354) (`unload` destroys whole region folder synchronously).
  - Client companion: [LandscapeBudget.luau:121-131](file:///C:/Users/disha/AsurasPath/src/client/Controllers/LandscapeBudget.luau#L121-L131) calls `part:IsDescendantOf(workspace)` and `part:GetAttribute("AsuraShadowDistance")` on every tagged foliage part every 0.4s; [LandscapeBudget.luau:159-160](file:///C:/Users/disha/AsurasPath/src/client/Controllers/LandscapeBudget.luau#L159-L160) hides `OverworldLandmarkFar` using only `LocalTransparencyModifier = 1` (while L142 right above notes the modifier still submits draw calls unless `Transparency = 1`).
- **Counts:**
  - Computed via `luau.exe` executing `BiomeDressing.plan(id)`:
    - `GoldenRavine`: 71 cells, 704 pl, `planParts = 912/1500` (`Trimmed = 0`), **1,377 real sub-meshes** (`+552` extra parts across **300** placements where `#def.Subs > pl.Parts`).
    - `AridBasin`: 160 cells, 922 pl, `planParts = 1210/1500` (`Trimmed = 0`), **1,564 real sub-meshes** (exceeds 1,500 by 64; `+517` extra across **282** placements).
    - `Snowfields`: 189 cells, 815 pl, `planParts = 1020/1500` (`Trimmed = 0`), **1,785 real sub-meshes** (exceeds 1,500 by 285; `+839` extra across **670** placements).
    - `MountainAscent`: 131 cells, 700 pl, `planParts = 1310/1500` (`Trimmed = 0`), **1,003 real sub-meshes** (`+187` extra across **166** placements).
    - Combined across 4 regions: up to **551 cells / 3,141 placements** (up to 6,000 live parts if players occupy all 4 regions, on top of Bellwood's 3,009 permanent `SliceDressing` MeshParts).
- **What it costs:** Server CPU spikes, wasted terrain raycasts + clone/GC churn, and network replication bursts. Specifically: when `1500 - st.Parts` is between `pl.Parts` (1–2) and `#def.Subs` (3–9), `buildPiece()` passes L414, runs `Workspace:Raycast` in `ground()`, clones/scales/tags the entire real MeshPart model, fails L429 (`st.Parts + parts > Biome.PartBudget`), and `piece:Destroy()`s it — **repeating every 0.5s**! Unpaced `dropPiece` bursts and synchronous `st.Folder:Destroy()` on `unload()` (up to 1,500 parts in one frame) also hitch the server. On client, hidden `OverworldLandmarkFar` silhouettes still draw because `Transparency` is not set to `1`.
- **Scenario:** `Snowfields` (189 cells, 1,785 real subs > 1,500) and `AridBasin` (160 cells, 1,564 real subs > 1,500) when players spread across a region, cross region borders (within `ACTIVATE = 1000` studs), or leave a region for 60s (`unload`).
- **Fix sketch:** Check `st.Parts + #def.Subs > Biome.PartBudget` *before* calling `ground()`/`makePiece()` at [BiomeDressingService.luau:414](file:///C:/Users/disha/AsurasPath/src/server/Services/BiomeDressingService.luau#L414) (and skip further builds in a sweep once budget is full), skip `sweep()` when no viewer moved > 16 studs and no new terrain tile became ready, add `pace()` to `dropPiece` and per-cell `unload()`. In [LandscapeBudget.luau](file:///C:/Users/disha/AsurasPath/src/client/Controllers/LandscapeBudget.luau#L71-L73), cache `AsuraShadowDistance` on tag add and set `Transparency = 1` when hiding `OverworldLandmarkFar` (restoring base transparency on show). No visual change.

---

#### 7. `kitTemplate` branches leave `CanTouch`, `CanQuery`, and `CastShadow` at default `true` and bypass tagging — **static lead** *(prior lead 2 confirmed; currently latent unless `ServerStorage/*Kit` is populated)*
- **Locations:**
  - [BiomeDressingService.luau:267-283](file:///C:/Users/disha/AsurasPath/src/server/Services/BiomeDressingService.luau#L267-L283) (L274-281 sets only `d.Anchored = true` and `if def.Structure ~= true then d.CanCollide = false end`).
  - [SliceDressingService.luau:350-367](file:///C:/Users/disha/AsurasPath/src/server/Services/SliceDressingService.luau#L350-L367) (L358-365 sets only `d.Anchored = true` and `if def.Structure ~= true then d.CanCollide = false end`).
- **Counts:** `Select-String` across `src/**/*.luau` confirms no script populates `ServerStorage/BiomeKit` or `ServerStorage/SliceKit`; live count of Studio-authored templates inside the saved place is **not computed**. If populated, affects 100% of placements resolved via those templates.
- **What it costs:** Physics touch broadphase (`CanTouch = true`), raycast/spatial-query BVH traversal (`CanQuery = true` on decorative foliage/props, slowing combat hitboxes, camera queries, and terrain raycasts), permanent shadow casters (`CastShadow = true`, missing `AsuraFoliageShadow` and `LodDetail`), and `CanCollide = true` on decorative sub-parts of structures.
- **Scenario:** Any region containing pieces overridden via `ServerStorage/SliceKit` (Bellwood) or `ServerStorage/BiomeKit` (Amberfall, Saltreach, Frostmere, Ashen), especially during combat spatial queries and walking through vegetation.
- **Fix sketch:** Pass every `BasePart` of the cloned template through `tagPart` / `tagSub` (matching `def.Subs` by sub-name suffix if present, otherwise setting `CanTouch = false`, `CanQuery = d.CanCollide`, `CastShadow = def.Size[2] > 5`, and tagging foliage only when `d.CastShadow` is true). Art is unchanged.

---

#### 8. `SliceDressingService.buildCell` builds an entire cell synchronously without intra-cell pacing — **static lead** *(new lead; startup-only, not steady-state)*
- **Locations:** [SliceDressingService.luau:393-420](file:///C:/Users/disha/AsurasPath/src/server/Services/SliceDressingService.luau#L393-L420) (`buildCell`), [SliceDressingService.luau:474-487](file:///C:/Users/disha/AsurasPath/src/server/Services/SliceDressingService.luau#L474-L487) (`task.wait()` only once per cell).
- **Counts:** Computed via `luau.exe`: **71** Bellwood cells containing **1,574** placements (**3,009** sub-meshes; average ~22 placements / ~42 MeshParts per cell; max single-cell placement count: **not computed**).
- **What it costs:** Server startup frame spikes (each dense cell runs dozens of `Workspace:Raycast` calls + MeshPart clones synchronously before yielding).
- **Scenario:** Initial server boot / player arrival in Bellwood (`01_glade_arrival`, `X = -2203, Z = -1415`) while `SliceDressingService` streams in cells nearest Gateway Glade.
- **Fix sketch:** Reuse a `SLICE = 0.0025` `pace()` helper inside `buildCell`'s placement loop (matching [BiomeDressingService.luau:51-59](file:///C:/Users/disha/AsurasPath/src/server/Services/BiomeDressingService.luau#L51-L59)) before parenting the completed cell model. Art is unchanged.

---

FILES_MODIFIED: none
VERIFICATION: Get-ChildItem path check (pass); Select-String across target Luau files and src/**/*.luau (pass); python KitRegistry sub-mesh regex count (pass); luau.exe read-only SliceDressing.build() and BiomeDressing.plan() count script (pass)
BLOCKERS: none

---

## Spot-check of agy citations (done by Claude against the source on 2026-12-01)

Checked 8, 7 held and 1 drifted. All claimed counts remain agy's luau.exe results and were not recomputed.

- Held: BiomeDressingService.luau L85-99 (CastShadow = Size[2] > 5 at L90, FOLIAGE_TAG on Material "Grass" at L95-98).
- Held: SliceDressingService.luau L90-93 and L160-163 (tag only Leaves, Fronds, Blades; no Needles).
- Held: LandscapeBudget.luau L121-131 (per-part range 120 x quality scale, hysteresis +6/-6, writes part.CastShadow).
- Held: SliceDressingService.luau L230-239 (PointLight Range 20, Shadows false, tagged AsuraLanternLight); OverworldAmbience.luau L77-88 loops every tagged light with no distance check.
- Held: BiomeDressingService.luau L38-41 (SWEEP 0.5, ACTIVATE 1000, UNLOAD_AFTER 60), L414 and L429 budget checks, L274-281 kitTemplate sets only Anchored and CanCollide.
- Held: SliceDressing.luau L303 FarVariants = false, L118 Conifer_Tall with Needles_Detail:7120 Needles_Mass:14112; BiomeDressing.luau L396 sets DoubleSided only in the data table.
- Drifted: BiomeDressing.luau L1687 for PartBudget. It is now at L1706 (`BiomeDressing.PartBudget = 1500`), because the other session's uncommitted edits shifted the file. The claim is right; the line number is stale.

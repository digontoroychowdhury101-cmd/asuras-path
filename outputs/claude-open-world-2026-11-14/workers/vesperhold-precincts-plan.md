# Vesperhold precincts

Backlog 10 attaches a roofless chapel to P2, dresses the V2 crossing with gargoyles and puts a burial court beside P3. The nearest approach remains the pilgrim road from Snow Refuge. The three Blender renders are kit studies with sample terrain, extended architecture and no Roblox collision.

## Survey and frame

The threshold is `Overworld.Vesperhold = (-2800, 650, -6400)`, yaw −90°. In the castle frame, +Z points out toward Snow Refuge and +X goes across the front. A castle point `(x, y, z)` is Roblox world `(-2800 - z, 650 + y, -6400 + x)`. Blender is one unit per stud, with width/run on X, depth on Y, Z up and the front facing −Y. The export is Y up, with foot-centre pivots at Z = 0 in Blender. The placement yaws below are Roblox degrees for a +Z-facing import.

`Overworld.heightAt` was sampled with the Luau CLI through `tools/lune_compat.py`. Each range is the minimum and maximum of a 5 × 5 grid across the footprint shown, before terrain voxel lift. The seats are the top of existing castle masonry or an offset from its deck. All three precinct footprints lie outside the terrain and weather contribution of `vesperholdWeight` because their nearest side offset from the ridge centre exceeds 260 studs.

| Location | World X, Z | Height at centre | Footprint samples | Seat Y |
|---|---|---:|---:|---:|
| Snow Refuge | −3400, −6400 | 620.00 | | 620 |
| Pilgrim lane tie | −3385, −6400 | 620.00 | | 620 |
| P2 turnout | −2670, −6970 | 625.64 | | 800 |
| P2 nave court, 50 × 80 | −2675, −7055 | 634.32 | 633.76–637.28 | 800 |
| Nave front | −2684, −7055 | 633.97 | 633.68–637.14 | 800 |
| Nave north arcade | −2666, −7080 | 636.18 | 634.26–637.09 | 800 |
| Nave south arcade | −2666, −7030 | 636.27 | 633.85–636.27 | 800 |
| V2 P1 abutment | −2670, −6715 | 602.38 | | 800 deck |
| V2 span 1 | −2670, −6740.83 | 605.10 | 600.87–610.02 | 723.40 |
| V2 span 2 | −2670, −6792.50 | 611.93 | 608.44–613.07 | 723.40 |
| V2 span 3 | −2670, −6844.17 | 609.91 | 608.44–614.16 | 723.40 |
| V2 P2 abutment | −2670, −6870 | 612.71 | | 800 deck |
| P3 turnout | −2523, −5830 | 495.99 | | 930 |
| P3 burial court, 36 × 124 | −2498, −5735 | 486.72 | 480.87–492.65 | 930 |
| Bone wall A | −2484, −5798 | 492.55 | 490.08–495.03 | 930 |
| Bone wall B | −2484, −5756 | 488.83 | 487.17–490.69 | 930 |
| Grave sets A / B / C | −2500, −5786 / −2499, −5758 / −2496, −5734 | 492.28 / 488.65 / 486.85 | 491.03–492.42 / 487.65–490.20 / 486.73–487.71 | 930 |
| Charnel house | −2494, −5703 | 486.77 | 483.23–488.20 | 930 |

The far/near gargoyle ground samples are 606.88/604.36, 610.41/612.18 and 609.87/610.34 in span order. All six seats are at Y 803.40. The grave survey boxes approximate the rotated clusters. The court survey is centred in the main burial area and the barrier check below uses a larger envelope.

## Walk and sightlines

**Roofless nave on P2.** Follow the Snowfields main road `S1_HeadwaterGorge → Altar_SnowRefuge`. The `Overworld` graph ends this branch at the refuge. `VesperholdLayout.Lane` continues from castle `(0,585)` to `(0,157)`. Cross V1, take the gate apron and passage ramp into the close, then follow the Cloister Ramp and Landing to the V2 spur at `(-250,190,-130)`. At the P2 Terrace end `(-570,150,-130)`, turn along the existing apron toward `(-590,150,-107)`. The chapel faces out from the P2Chapter front. Its facade leaves an approximately eight-stud strip in front on the pinnacle top. One thirty-stud bay per flank fits between the facade and the keep, with opposing springers over a nominal 22½-stud aisle. The arcade tiles at 30 studs for longer assemblies. View 01 should pick out the rose void beneath the belfry and to the side of P1. At the apron, looking back across V2 reveals the T2 escarpment and T3 towers. Keep the approach edge clear to preserve this view.

**Gargoyle viaduct on V2.** The same V2 spur drops from the T2 landing across the unchanged 16-stud ramp to the existing deck at castle `(-315,150,-130)`, then reaches P2 at `(-470,150,-130)`. The authored deck is 155 studs long. Three bays use 51⅔-stud pitch, with a run factor of `155/180` on the native 60-stud module, depth factor `1.6` for the 16-stud deck and native height. Its walking surface is 76.60 studs above the pivot. Put gargoyles at the paired high parapet posts and face them out across the gorge. Retain the route deck, parapet collision and ramp/terrace tie-ins. Reconcile the five older decorative V2 bays and the deeper piers with the new arch centres during integration. The surveyed ground is about 109–123 studs below the three arch module feet, so the lower pier extensions have to carry the new rhythm down to rock. From the road, the gargoyles read against open sky off to the P2 side. From midspan the deck looks up at T2 toward P1 and back toward the P2 belfry. The main V1 processional stays open.

**Ossuary graveyard on P3.** From the Cloister Landing, climb the Grand Stair to the T3 portal and follow the existing cathedral nave to `(0,260,-277)`. Take the east door and V3 rise/deck through `(255,280,-277)` to the end of P3 Terrace at `(570,280,-277)`. The burial court lies on the existing shelf between the `P3Ossuary` front at castle Z −320 and the V3/P3 walking axis at Z −277. Leave a gap between the bone walls and the charnel house and keep the court approach open from the turnout. The grave sets clear the 16-stud approach. The watch keep remains the P3 skyline from the road. From the turnout, looking back along V3 reveals the higher T3 cathedral and P1 towers. The glow inside the charnel doorway is scene lighting.

The existing 01/02 review eyes are `(-3348,626,-6415)` and `(-3105,614,-6413)`, over sampled ground at 616.67 and 606.39. Both centre sightlines aim toward P1 at castle X = 0. The proposed attachments lie off that centre corridor. Silhouette overlap, walkable clearances and sightline framing still need a Play pass.

## Proposed placement rows

These use the `BiomeDressing.at(id, piece, x, z, yaw, extra)` shape. `Y` gives the target castle foot, `Shelf` records the raised seat and `Sink = 0` gives the actual mesh pivot. The castle placement path should use these feet directly. `BiomeDressingService.ground` probes terrain only and can add two studs to its fallback. The V2 scale above is a per-axis fit for `VesperholdKit.place`; the plain `at()` scalar is sufficient for the gargoyles and other rows. Fractional span stations are written as expressions so the row centres cannot accumulate a rounded pitch error.

```lua
at("P2NaveFront", "Vesper_Nave_West_Front", -2684, -7055, -90, { Y = 800, Sink = 0, Shelf = true }),
at("P2NaveNorth", "Vesper_Nave_Arcade", -2666, -7080, 0, { Y = 800, Sink = 0, Shelf = true }),
at("P2NaveSouth", "Vesper_Nave_Arcade", -2666, -7030, 180, { Y = 800, Sink = 0, Shelf = true }),

at("V2Arch1", "Vesper_Viaduct_Span", -2670, -6715 - 155/6, -90, { Y = 723.4, Sink = 0, Shelf = true }),
at("V2Arch2", "Vesper_Viaduct_Span", -2670, -6715 - 155/2, -90, { Y = 723.4, Sink = 0, Shelf = true }),
at("V2Arch3", "Vesper_Viaduct_Span", -2670, -6715 - 775/6, -90, { Y = 723.4, Sink = 0, Shelf = true }),
at("V2Gargoyle1Far", "Vesper_Gargoyle", -2663, -6751.17, 88, { Y = 803.4, Scale = .76, Sink = 0, Shelf = true }),
at("V2Gargoyle1Near", "Vesper_Gargoyle", -2677, -6730.50, -93, { Y = 803.4, Scale = .76, Sink = 0, Shelf = true }),
at("V2Gargoyle2Far", "Vesper_Gargoyle", -2663, -6802.83, 92, { Y = 803.4, Scale = .76, Sink = 0, Shelf = true }),
at("V2Gargoyle2Near", "Vesper_Gargoyle", -2677, -6782.17, -86, { Y = 803.4, Scale = .76, Sink = 0, Shelf = true }),
at("V2Gargoyle3Far", "Vesper_Gargoyle", -2663, -6854.50, 95, { Y = 803.4, Scale = .76, Sink = 0, Shelf = true }),
at("V2Gargoyle3Near", "Vesper_Gargoyle", -2677, -6833.83, -91, { Y = 803.4, Scale = .76, Sink = 0, Shelf = true }),

at("P3BoneWallA", "Vesper_Ossuary_Wall", -2484, -5798, -90, { Y = 930, Sink = 0, Shelf = true }),
at("P3BoneWallB", "Vesper_Ossuary_Wall", -2484, -5756, -90, { Y = 930, Sink = 0, Shelf = true }),
at("P3GravesA", "Vesper_Grave_Slab", -2500, -5786, -82, { Y = 930, Sink = 0, Shelf = true }),
at("P3GravesB", "Vesper_Grave_Slab", -2499, -5758, -105, { Y = 930, Sink = 0, Shelf = true }),
at("P3GravesC", "Vesper_Grave_Slab", -2496, -5734, -87, { Y = 930, Sink = 0, Shelf = true }),
at("P3Charnel", "Vesper_Charnel_House", -2494, -5703, -90, { Y = 930, Sink = 0, Shelf = true }),
```

## Shen clearance

`Overworld.shenLake().Gate` is the single live Shen summons, `Gate_BellwoodLake`. Its 1 × 1 × 1 marker is at (−3921.00, 150.50, −2275.57). The trigger is centred at (−3921.00, 161.90, −2275.57) with extent 170 × 24 × 180, giving world X −4006.00 to −3836.00 and Z −2365.57 to −2185.57. It has no physical wall. The relic, stair toe and causeway still lead through the same outside (−4025.10, 154.50, −2307.70) and inside (−3992.62, 154.50, −2313.57) points.

`Overworld.Barrier` retains the old summit wall data at (−7200, 1590, −8187), size 26 × 20 × 1.5. The old trigger is centred at (−7200, 1590, −8198), size 30 × 20 × 14. Their combined XZ envelope is X −7215 to −7185 and Z −8205 to −8186.25. The old `BarrierNode = "Gate_AshColosseum"` is still at (−7200, 1583, −8140) and its route from `Altar_ColosseumAntechamber` is untouched. The source removes that fog gate when registering the Bellwood summons.

| Precinct envelope, including turnout where relevant | World X | World Z | Horizontal X gap to live trigger | Horizontal X gap to old envelope |
|---|---|---|---:|---:|
| P2 nave | −2700 to −2650 | −7110 to −6960 | ≥1,136 | ≥4,485 |
| V2 bridge and gargoyles | −2681 to −2659 | −6870 to −6715 | ≥1,155 | ≥4,504 |
| P3 ossuary | −2528 to −2478 | −5835 to −5670 | ≥1,308 | ≥4,657 |

Each footprint clears both extents on X alone. The generator emits no barrier, gate leaf, trigger, progression object or route geometry. The nave and charnel doorways are open masonry apertures. There are no source placements or changes to either Shen route in this deliverable.

## Kit and checks

| Mesh | Triangles | Width/run × height × depth, studs |
|---|---:|---|
| Vesper_Nave_Arcade | 7,564 | 30.00 × 59.70 × 24.40 |
| Vesper_Nave_West_Front | 17,520 | 69.90 × 89.04 × 15.80 |
| Vesper_Viaduct_Span | 17,488 | 60.00 × 80.00 × 10.00 |
| Vesper_Gargoyle | 16,152 | 6.00 × 8.00 × 10.00 |
| Vesper_Ossuary_Wall | 16,060 | 40.01 × 15.09 × 5.99 |
| Vesper_Grave_Slab | 3,264 | 16.80 × 6.61 × 7.91 |
| Vesper_Charnel_House | 13,376 | 24.00 × 21.80 × 19.95 |

One named mesh and one material per GLB. The shared procedural stone atlas embeds 2048² color, tangent-space normal and roughness images. Cold frost sits on ledges, break faces and copings. Lichen is concentrated around old ground-level masonry and protected coping. The gargoyle reuses the existing crouching SDF sculpt with coarser sampling and thicker membranes. Counts come from Blender's triangulated mesh data. No decimation was used.

The ashlar gap sizes, original V2 bay removal, deeper pier fit, P2 edge safety, collision, live tint match, streaming, multiplayer and device performance are unverified in Studio. The reference to an ossuary gate in the broader build spec is intentionally excluded from this kit. The height sampler and its generated compatibility chunk were deleted.

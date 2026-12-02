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
| Nave front (P2 seat, superseded) | −2684, −7055 | 633.97 | 633.68–637.14 | 800 |
| Nave north arcade (P2 seat, superseded) | −2666, −7080 | 636.18 | 634.26–637.09 | 800 |
| Nave south arcade (P2 seat, superseded) | −2666, −7030 | 636.27 | 633.85–636.27 | 800 |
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
at("P3NaveFront", "Vesper_Nave_West_Front", -2559.9, -5759, -90, { Y = 930, Sink = 0, Shelf = true }),
at("P3NaveArcadeN", "Vesper_Nave_Arcade", -2542, -5784, 0, { Y = 930, Sink = 0, Shelf = true }),
at("P3NaveArcadeS", "Vesper_Nave_Arcade", -2542, -5734, 180, { Y = 930, Sink = 0, Shelf = true }),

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
| P3 nave front, Vesper_Nave_West_Front (seat, 2 December 2026) | −2568 to −2552 | −5794 to −5724 | ≥1,268 | ≥4,617 |
| P3 nave arcade N, Vesper_Nave_Arcade | −2557 to −2527 | −5796 to −5772 | ≥1,279 | ≥4,628 |
| P3 nave arcade S, Vesper_Nave_Arcade | −2557 to −2527 | −5746 to −5722 | ≥1,279 | ≥4,628 |
| P2 nave (retired 2 December 2026; nothing stands on P2) | none | none | n/a | n/a |
| V2 bridge and gargoyles | −2681 to −2659 | −6870 to −6715 | ≥1,155 | ≥4,504 |
| P3 ossuary | −2528 to −2478 | −5835 to −5670 | ≥1,308 | ≥4,657 |

Each footprint clears both extents on X alone. The P3 nave rows were re-measured on 2 December 2026 (`work/win-133/probe_nave_shen.luau`, output in `work/win-133/nave_shen_output.txt`): the closest is the front, which is ≥3,590 studs away in 2D from the live trigger and arena, and ≥3,696 from the nearest named Shen point (the causeway inside point). The generator emits no barrier, gate leaf, trigger, progression object or route geometry. The nave and charnel doorways are open masonry apertures. There are no source placements or changes to either Shen route in this deliverable.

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

The ashlar gap sizes, original V2 bay removal, deeper pier fit, P2 edge safety, collision, live tint match, streaming, multiplayer and device performance are unverified in Studio (Play on 2 December 2026 checked streaming and the textured look only; see Integration). The reference to an ossuary gate in the broader build spec is intentionally excluded from this kit. The height sampler and its generated compatibility chunk were deleted.

## Revision 2

Three review fixes in `tools/blender/overworld/vesperhold_precincts.py`. Piece names, one GLB per piece, one material and the 2048² maps are unchanged. No barrier or route geometry was added.

**Rose window.** The old tracery had a partial ring (inner radii 2.88 to 3.52, swept 0.2 to 5.62 rad) that read as a letter C, plus five spokes. Both are gone. The void now holds a closed central oculus (ring radii 2.4 to 3.3), eight round lobes on a 7.6-stud circle (rings 2.2 to 2.9, touching their neighbours), a radial bar from the oculus to each lobe, and eight small cusp rings between the lobes at r 10.3, each tied to the outer ring by a short bar. Nothing in it is open-ended or letter-shaped. The tracery stones are plain prisms to stay inside the triangle budget, and the two outer face rings dropped from 32 to 26 stones.

**Headstones.** `Vesper_Grave_Slab` now holds six irregular slabs and a few rubble blocks. Profiles: tall slab with a snapped shoulder (two, one mirrored), low ledger slab pitched back 14 degrees, leaning slab rolled 12.6 degrees with one corner sunk about 0.9 studs, and a small rounded marker (two, one mirrored). Outlines are jittered per slab. Lean runs 3 to 14 degrees, burial 0.2 to 0.55 studs plus whatever the tilt lifts, so the mesh reaches Z = -1.41 below the pivot and nothing floats. Each slab has a soil and moss mound at its foot, moss clumps on the crown and lichen low on the face. The sigil is cut into both faces with a boolean (manifold solver; the exact solver returned an empty mesh on these inputs), so it is real shallow relief, 0.11 stud deep, with its groove faces mapped to the dark atlas tiles. The back face carries the mirrored sigil so it reads correctly from behind.

**Sigil definition**, in unit space, scaled per slab by S (0.70 to 1.30 studs):

- Ring: radius 0.88 to 1.0 about the origin, 28 segments.
- Crescent, open upward: the disc of radius 0.66 about (0, -0.06) minus the disc of radius 0.54 about (0, 0.14). The tips sit at (±0.473, 0.40).
- Star: seven points, outer radius 0.30, inner radius 0.13, centred at (0, 0.16), one point up.

It is defined once in `sigil_shapes()` and reused by every slab through `sigil_cutter()`. It contains no cross and no letters.

**Nave piers.** The old shafts were chains of open-ended ribs (each shortened 1 to 2 percent at both ends, leaving hairline gaps), overhung the upper plinth tier at the front, and the springer ribs started inside the abacus at Z 34 and pierced its front edge. Now each engaged shaft is five closed drums (`shaft()`): base drum and attic ring from Z 2.65, the main drum to Z 31.7 with a slight taper, then a neck and a flared capital ending at Z 33.3 under the abacus (underside 33.2). Drums overlap by 0.05. The upper plinth tier is 12.4 studs deep so the base drums sit inside it, and the wall courses start at Z 2.6, tucked 0.1 into the tier. The springers now start at Z 36.15, 0.2 inside the abacus top (36.35), and the stump courses start at 36.1. Plinth chips were reduced to 4 percent so the tiers meet cleanly.

**Triangle counts** (Blender triangulated mesh data, no decimation; limit 18,000):

| Mesh | Triangles | Width/run × height × depth, studs |
|---|---:|---|
| Vesper_Nave_Arcade | 7,576 | 30.00 × 59.70 × 24.39 |
| Vesper_Nave_West_Front | 17,720 | 69.90 × 89.04 × 15.80 |
| Vesper_Viaduct_Span | 17,488 | unchanged |
| Vesper_Gargoyle | 16,152 | unchanged |
| Vesper_Ossuary_Wall | 16,060 | unchanged |
| Vesper_Grave_Slab | 8,214 | 16.68 × 6.12 above ground (Z -1.41 to 6.12) × 8.40 |
| Vesper_Charnel_House | 13,376 | unchanged |

**Renders.** Re-rendered `precincts_nave_eye.png` and `precincts_ossuary_dusk.png`. New: `precincts_rose_window.png` (mean luminance 97 of 255), `precincts_graves_eye.png` (eye at 5.5 studs, ground in frame, mean 97), and `precincts_nave_piers.png` (pier shafts under the springers, mean 96). The graves and rose shots use a raised exposure to land in the 90 to 150 range under the same winter sun. `precincts_viaduct_below.png` is untouched. Collision, ashlar gap sizes and in-engine appearance are still unverified in Studio.

## Integration (win-132, 2 December 2026)

Status: the kit upload, the generated registry, nine placement rows and the Snowfields masonry check are in the tree. On 2 December 2026 the creator moved the whole nave to P3 (Seat review, below). The two V2 pieces are registry-only. Play-checked on 2 December 2026 (end of this section).

**Upload.** Kit `precincts`: 7 pieces, one `Stone` sub each, moderation Approved, uploaded 2026-12-01 (`assets/PRECINCTS_KIT_UPLOADED.json`). `src/shared/PrecinctsKitRegistry.luau` is generated by `python3 tools/assets/kit_registry.py precincts` and loaded through the `PrecinctsKitRegistry` entry in `default.project.json`. The registry holds 18 distinct `rbxassetid` values.

| Piece | Model assetId (`modelAssets`) | Triangles | Placed in BiomeDressing |
|---|---|---:|---|
| Vesper_Nave_West_Front | rbxassetid://139270478870220 | 17,720 | 1 row |
| Vesper_Nave_Arcade | rbxassetid://133148356856395 | 7,576 | 2 rows |
| Vesper_Ossuary_Wall | rbxassetid://83321125372863 | 16,060 | 2 rows |
| Vesper_Grave_Slab | rbxassetid://115593844881532 | 8,214 | 3 rows |
| Vesper_Charnel_House | rbxassetid://86793000233913 | 13,376 | 1 row |
| Vesper_Viaduct_Span | rbxassetid://128068729568720 | 17,488 | no, registry only |
| Vesper_Gargoyle | rbxassetid://88391063486933 | 16,152 | no, registry only |

Triangle counts are the rev-2 Blender counts, with no decimation.

**Placement.** The nine `precinct()` calls follow the Snowfields route markers in `src/shared/BiomeDressing.luau` (search `P3NaveFront`). Castle Y 280 is world Y 930, above `Overworld.Vesperhold.Y` 650. X and Z are as written in the call; the nave and the P3 rows moved in the seat review.

| Id | Piece | X, Z | Yaw | Castle Y | Landmark |
|---|---|---|---:|---:|---|
| P3NaveFront | Vesper_Nave_West_Front | -2559.9, -5759 | -90 | 280 | yes |
| P3NaveArcadeN | Vesper_Nave_Arcade | -2542, -5784 | 0 | 280 | no |
| P3NaveArcadeS | Vesper_Nave_Arcade | -2542, -5734 | 180 | 280 | no |
| P3BoneWallA | Vesper_Ossuary_Wall | -2508, -5798 | -90 | 280 | no |
| P3BoneWallB | Vesper_Ossuary_Wall | -2508, -5756 | -90 | 280 | no |
| P3GravesA | Vesper_Grave_Slab | -2518.1, -5786.5 | -82 | 280 | no |
| P3GravesB | Vesper_Grave_Slab | -2517.9, -5758.5 | -105 | 280 | no |
| P3GravesC | Vesper_Grave_Slab | -2510, -5726.5 | -87 | 280 | no |
| P3Charnel | Vesper_Charnel_House | -2516, -5704 | -90 | 280 | no |

**Seat math.** The pieces stand on castle masonry, not on terrain. `BiomeDressingService` casts no ground ray for a Masonry row: it stands the piece at its Y plus `VOXEL_LIFT` (2), and `Sink` takes those 2 studs back with the mesh's depth below its pivot. `BiomeDressing.ImportYaw` turns every precinct piece half round, because the import lands the authored front (Blender -Y, GLB +Z) on the model's local -Z. The model turns about its bounding-box foot centre, so `precinct()`'s foot shift still lands the authored pivot on the plan's spot.

**Tests.** `tools/test_biome_dressing.luau` skips the surface-height check for Masonry rows. Its masonry block checks each row: every footprint corner sits at least 2 studs inside its pinnacle top and 64 studs above the terrain, the footprint clears every keep core whose height range it shares, and it stays 2 studs clear of every castle slot on that height (`VesperholdLayout.slots`: the keep's wall cladding, buttress piers and balustrades, with GothicCitadel's outward-projecting cladding rule). Snowfields must have exactly 9 Masonry rows (the nave front, two arcades and the six P3 rows).

**Deferred: V2 viaduct rebuild.** Status: a proposal from win-132, not applied. The two registry-only pieces wait for it.
- Three span modules at a pitch of 51.67 (155/3), run factor 155/180 on the 60-stud module, centred at castle X -340.83, -392.50 and -444.17.
- Six gargoyles on the parapet caps at world Y 803.4 (castle 153.4, the parapet top), at each module centre +/- 10.33.
- The old pedestals at castle X -330.5 and -454.5 sit 1.60 studs from the gargoyles and collide. Six pedestals go at the module centres instead.
- Removing the 10 balustrade rails needs the creator's OK. This is the one visual decision for the creator.
- `tools/test_vesperhold_loader.luau` line 327 (`Stand.Viaduct_Bay == count("Viaduct") + count("ViaductHigh")`) fails once the V2 bays become span pieces. Its stand-in count must be updated by piece name.
- The span axis order (native Size X = run, Y = height, Z = depth) needs a Studio check.
- The massing checksum (177141255.3852 after win-132's summit flight and Qasr pads) covers terrain samples only and does not move with layout changes.

**Shen barrier.** Untouched. The single live Shen summons is `Gate_BellwoodLake`, with its trigger at X -4006 to -3836 and Z -2365.57 to -2185.57. The nine rows add no barrier, gate, trigger or route geometry.

### Seat review (win-132, 2 December 2026)

**Decision: option (c).** The creator moved the whole nave, front and both arcades, to P3, the strip north of the ossuary court's cladding. Nothing of the nave stands on P2 now.

**Why P2 was abandoned.** The strip between the chapter's north cladding and the pinnacle edge is 34 studs; the front and an arcade need about 41 front to back. Every P2 seat that cleared the cladding ran an arcade the full depth of the front and 5 studs out past its face.

**Chosen seat: castle (641, -240), world (-2560, -5759).** Probe `work/win-132/probe_nave_p3.luau`, proven on a scratch tree from 9853a1f.
- Front: castle (641, -240), yaw -90, Y 280, Landmark. Arcade N: castle (616, -258), yaw 0. Arcade S: castle (666, -258), yaw 180.
- Least margin: 62.1 studs, the front's north face to the pinnacle top (the test needs 2). Arcade top margin is 73.0. Other minimums: terrain clear 370, keep core 47, slot gap 28.3, V3 walk 33.8, P3 row gap 3.7 (Arcade N to the grave slabs).
- The front looks north over about 62 studs of pinnacle top before the rim. It does not face open ground directly.

**Runner-up seats (plan yaw -90):**
1. Castle (748, -244): least margin 64.8 (the arcades). Slot 24.3, walk 140.8, P3 row 2.8. Sits against the east rim. Arcade top margin is 8 studs lower than the chosen seat.
2. Castle (630, -208): front top margin 30.1, arcades 41.0. The front faces open ground beyond the north rim. This is the choice if facing open ground matters more than margin.

**Test result.** `tools/test_biome_dressing.luau` on the working tree: `test_biome_dressing: 20263 passed, 0 failed`. Snowfields masonry rows: 9 (was 7).

**Shen distances (win-133, 2 December 2026).** Measured on the P3 seat with the same X-gap method as the Shen clearance table. The nave front is ≥1,268 studs in X from the live `Gate_BellwoodLake` trigger (X −4006 to −3836) and ≥4,617 from the old gate envelope; arcades N and S are ≥1,279 and ≥4,628. In 2D the nearest nave footprint is 3,590 studs from the live lake arena. Nothing on P3 is inside the barrier, the arena, the approach or a named route point. The earlier P2 figures (≥1,136) no longer apply.

**Open after the move.** Arcade N is 3.7 studs from the grave slabs. A Studio walk from the landing at castle (570, -277) to both P3 keep faces is needed. The arcade's `PRECINCT_FOOT` z is 0 and is unchecked in Studio.

### Play check (2 December 2026, single client, Development v185, the clean 41fc556 export)

This check predates the move to P3. The nave on P3 has not been Play-checked yet.

- `P2NaveFront` stands in Snowfields Landmarks at (-2684, 844.5, -7055), facing west, flush on PinnacleP2 (gap 0.00). It renders as the textured ruined west front with its rose window.
- `P3BoneWallA`, `P3BoneWallB` and `P3Charnel` sit flush (gap 0.00). The three grave slabs sit 1.4 studs into the pinnacle top, which is their authored footing (`PRECINCT_FOOT` -1.41).
- On the first visit Roblox's asset CDN answered some fetches with HTTP 503: the grave slabs did not show, and the walls and charnel house rendered untextured grey. After the cell streamed again every fetch succeeded, and the court rendered dark stone, skulls and wheel-sigil slabs facing west.
- Not seen: the precincts at dusk and with two players.

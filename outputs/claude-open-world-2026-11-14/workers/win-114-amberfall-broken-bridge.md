# win-114: Amberfall's Broken Ravine Bridge (Windows, 28–29 Nov 2026)

## Why
LANDMARK-BUILD-SPEC §2 is next in the build order now that Bellwood's art order is done (win-110 to win-113). This iteration builds the Broken Ravine Bridge, matching concept `amberfall_2_broken_ravine_bridge.webp`. The Cliff Monastery comes next.

## Site
- **Location:** the chasm bend at (-6050, -2600) in GoldenRavine, 550 studs south of the AmberfallCrossing. The front (Yaw 180) looks north up the chasm at the crossing.
- **Origin:** the chasm centre line at deck level (Y 292). The rims here are at 287–297.
- **Sampled profile, |x| from the centre line:**
  - upper ledge about -130 at 175–202;
  - lower ledge about -279 at 112–153;
  - floor about -445.
- **Layout test (`test_landmark_layout` §8, 99 passed):**
  - The towers stand within 9 studs of the rim: west 2.9, east 6.5.
  - The pier centres and inner faces stand on the lower ledges, and the arch springs clear.
  - The short bays open above the upper ledge.
  - The centre has 300+ studs of open chasm under the deck.
  - The crossing sees the deck over open air.
  - No road runs through the towers. The nearest placed thing is 421 studs away (G3_Grotto).

## Art: `tools/blender/landmarks/amberfall_broken_bridge.py`
Set `BRIDGE_MODE=clay|bake`. Sources go to `assets/source/landmarks/amberfall_bridge/`, which is gitignored and rebuilt by the generator.
- **Towers:** pagoda-capped gothic towers on both rims.
  - Gate stage with archivolts and a rose over the gate.
  - Belfry lancets with tracery.
  - Quatrefoil parapet, corner buttresses with crocketed pinnacles.
  - Two pagoda tiers with lattice screens, bronze bells and a gilt finial.
- **Abutments:** blind lancet and quatrefoil roundel.
- **Bays and piers:** a short bay sits on each upper ledge. A massive battered pier on each lower ledge has cutwaters and turrets.
- **Great arch:**
  - Pointed arch with two recessed orders and a hood.
  - Stacked lancet arcades above it.
  - The crown has collapsed: the last voussoirs sag, and the keystone and arcade bays are torn and ragged.
- **Deck:** balustrades with quatrefoil panels and a corbel table. The last slabs tilt and drop.
- **Gap:**
  - Three rusted chain swags.
  - Hanging chains ending in masonry lumps or rings.
  - Torn red banners with a gold lotus emblem hang on the swags and the towers.
- **Bake:**
  - 14 roles at 2048 on Poly Haven CC0 sets, already credited in THIRD_PARTY: medieval_blocks_03, roof_slates_02, distressed_painted_planks and metal_plate_02.
  - LOW totals 198k tris, split into 21 subs, each under 17.5k. Nothing is decimated.
  - The GLB is 9.6 MB. Embedded and split, it makes seven parts of 8–18 MB.
- **CPU only:** the AMD card failed this bake twice. First it ran out of HIP memory (exit 127, no maps). Then HIPRT failed even with the scene device set to CPU. `cpu_only()` now also sets the Cycles compute device type to NONE. A small AO test bake proved the fix, and the full bake then took 27 minutes.
- **Renders:** `renders/*_baked_{concept,crossing,front,deck,gap,tower,q34}.png`. The concept angle matches the key art.

## Game
- **LandmarkLayout `AmberfallBridge`:**
  - Region, Origin, Yaw and Span.
  - Pieces.Bridge, with Foot (0, -300, 0.695) from the manifest bbox. The pier feet are at -300.
  - Ten terrain Seats: rims cleared to the deck line, sandstone tower beds, approach pads, and rock under each abutment and pier.
  - Gorge: two mist banks low in the chasm and an amber leaf sheet over the deck.
- **LandmarkWorld:**
  - Fidelity: the TowerW/E and DeckW/E roles collide precisely. Everything that hangs in the chasm is non-colliding.
  - `seats()` and `gorgeFx()` run only once the piece has placed. Seats are written after `waitReady(region)`.
  - `World.Textures` is injectable for tests.
- **Registry:**
  - `kit_registry.py` lists `amberfall_bridge` in the landmark kit.
  - `test_kit_registry` passes 24 tests.
  - `test_vesperhold_loader` passes 237. New checks: the bridge build writes every seat and hangs its weather, and a missing kit writes nothing. The Bellwood fill counts now mark only the Forest region as ready.

## Verification
- `verify_all`: all local checks pass, with the place built at `work/verify.rbxlx`.
- **Upload (29 Nov):** Studio had restarted while the PC was locked, and the creator reopened Development.
  - The p7 pilot, then p1–p6, were all Approved. Ledger: `uploads/win_amberfall_bridge_landmark_ledger.json`, with relative paths.
  - The readback merged 1 piece and 21 subs, additions only. The registry now has 715 subs in 22 pieces.
- **Single-client Play:**
  - All 21 MeshParts placed, each with its SurfaceAppearance. Both towers sit on the rims, 60×144×60, at y 322.
  - `SeatsWritten` is true. `GorgeFx` holds 3 emitter boxes, and amber leaves show in captures.
  - Rays land on the deck at 292 on both halves and fall to the chasm floor (-151) through the gap. The rim at the tower gates is about 1 stud over the deck.
  - From the AmberfallCrossing at QualityLevel 21, the whole bridge reads as in the concept: both pagoda towers, the arch, and the chains and banners over the gap.
  - At Studio's Automatic quality, the PC's view distance drops to about 500 studs. The far tower's walls and the terrain beyond then don't draw, although every part is present, opaque and raycastable. This is the engine's quality-based view distance, not placement.
  - The Lacquer role collides as `Default`, because the role name is shared with Bellwood's hall. On the bridge it covers only the pagoda frames, which are out of reach.
- **Digest:** 306/4120124/1765524568, local build equals Studio Edit.
- **Save:** Development v104. Never published.
- **Two-client Play:** not run. The bridge is static scenery, and its seats are written once on the server.

## Next
- The Cliff Monastery (spec §2): PagodaTower, CantileverBalcony, PlankWalkway, RopeBridge, BellEave, BellCluster and Banner on a ravine wall.
- Optional: give the bridge its own collision role name for the pagoda lacquer, so it no longer collides.

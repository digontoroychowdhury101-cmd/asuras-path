# win-115: Amberfall's Cliff Monastery (Windows, 29 Nov 2026)

## Why
LANDMARK-BUILD-SPEC §2 lists the Cliff Monastery after the Broken Ravine Bridge (win-114): PagodaTower, CantileverBalcony,
PlankWalkway, RopeBridge, BellEave, BellCluster and Banner on a ravine wall. Concept: `amberfall_1_cliff_monastery_kit.webp`.

## Site
- **Location:** the chasm's west wall at world (-6160, 196, -3720), 420 studs up the gorge from the AmberfallCrossing, which looks
  north along the wall at it.
- **Frame:** Yaw 104. Kit +Y points out of the wall into the chasm, and kit +X runs along the wall toward the crossing.
- **Origin:** the upper ledge at the foot of the upper cliff (heightAt 196). The rim is about 120 above it, the lower ledge about
  150 below and the floor about 310 below.
- **Wall profile:** `tools/amberfall_wall_profile.luau` exports the terrain in kit axes and the landmark's seats to
  `assets/source/landmarks/amberfall_monastery/wall.json`. The generator fits the halls to that file.

## Art: `tools/blender/landmarks/amberfall_cliff_monastery.py`
Set `MONASTERY_MODE=clay|bake`. Sources go to `assets/source/landmarks/amberfall_monastery/`, which is gitignored.
- **Pagoda tower:** a gothic stone base on the upper ledge, with archivolts, lancets, tracery and buttresses. Above it are five
  pagoda tiers with lattice screens, eave bells and a gilt finial; the top is at 139, clear of the rim. A gallery runs round it at
  56.
- **Cliff Hall** (the CantileverBalcony): stands at 62 on a braced trestle. Stilts on stone footings reach down to the ledge, and
  struts are pinned to the cliff.
  - The stone back and flank walls carry pointed windows.
  - The front is a lacquer colonnade with lattice transoms.
  - A skirt roof covers the front, with a set-back upper storey under a hip-and-gable roof.
  - The BellEave hangs six bells under the skirt. Banners hang off the balcony rail.
- **BellCluster:** a bracketed beam beside the walkway. It carries one great bell and three small ones under a small tiled hood.
- **PlankWalkway:** runs on stilts from the hall to the tower gallery.
- **Stair:** 72 treads cantilevered down the cliff from a gothic rim gate, with a landing half way down, joists, braces and a rail.
- **RopeBridge:** 124 studs long, sagging from the tower gallery to a bell pavilion on a new sandstone hoodoo. Three planks are
  missing. Gothic pylon gates stand at each end.
- **Pavilion:** a stone plinth with a plank deck, a rail ring and four lacquer columns. Under its pyramid roof hang the great bell
  and four corner bells.
- **Paper lanterns:** ten red lanterns, with gilt caps and tassels:
  - three under the hall's bell eave;
  - one in the rim gate's arch;
  - one in each rope-bridge gate;
  - four round the pavilion.
- **Waterfall:** a spring leaves a gothic grotto. It falls in two tiers to the chasm floor, with a translucent rippled sheet and
  foam where it lands.
- **Bake:** 14 roles with 2048 maps, on Poly Haven CC0 textures (bark_willow_02 among them). The LOW mesh is 247,764 tris in 21 subs,
  each under 17.4k. It is not decimated. The CPU bake took about 7 minutes; the GLB is 12 MB and splits into 6 upload parts.
- **Upload (v2, all Approved):** 87320159616605, 115059746908792, 92861992331763, 121678578756595, 87469380475338 and
  96537158232049. The first upload had the waterfall buried in the cliff. It is superseded and its ledger is kept in
  `work/win-115/ledger_v1_superseded.json`.

## Game
- **LandmarkLayout `AmberfallMonastery`:**
  - Pieces.Monastery, with Foot taken from the manifest bbox.
  - Seats:
    - The cliff toe is cut out of the tower's floor and a ground apron levelled at 0.
    - A level ground pad sits at the rim gate (117.7).
    - The spire is built by `hoodoo()`: about 40 rounded Sandstone lumps that wander and thin from the chasm floor to a flat
      cylinder cap at 46 under the pavilion plinth.
  - Gorge:
    - spray at the falls' feet, with `Roar = 300` on the first bank;
    - low mist round the spire;
    - amber leaves over the hall.
  - `Translucent = { Water = 0.3 }`. The sheet is drawn double-sided.
  - `LanternStyle = "Paper"`, with ten lantern points.
- **LandmarkWorld:**
  - Seats take a `Shape` (Ball → FillBall, Cylinder → FillCylinder).
  - `translucent()` sets the role's transparency, turns off its shadow and draws it double-sided. The importer culls the sheet's
    back faces, and from the crossing only the back faces are in view.
  - `paperLight()` is an invisible anchor carrying a faint red glow and the tagged night light.
  - `gorgeFx` hangs a looping waterfall roar where a bank sets `Roar`.
  - The Gothic, Planks and Rails roles collide precisely.
- **Tests:**
  - `test_landmark_layout` §9: region, clearance, tower on the ledge, rim-gate pad, spire in open chasm with a flat cap, the
    crossing's view, roads, spray, Foot and translucency.
  - `test_vesperhold_loader`: the monastery builds every seat (balls and cylinder included), the waterfall turns see-through,
    a light hangs in each lantern, and the roar plays.
  - `test_kit_registry`: the `amberfall_monastery` pack.
- **Clearance:** the rim gate is 246 studs from Go02_B, the rim road's roaming monk. The halls, the tower and the spire keep the
  full 250. The gate is held to 250 from altars and collectibles, and to 200 from encounters.

## Terrain lessons (measured in Studio)
- A rotated FillBlock's surface lands about 2 studs above its top face, so pads and aprons are set 2 lower than the floor they meet.
- The Overworld terrain here is a shell over hollows. An Air cut can punch through it, so each cut gets a Sandstone floor under it.
- Rock renders slate blue in GoldenRavine. The spire and cut floors use Sandstone and the rim pad uses Sand, which match the walls.

## Verification
- Tests: `test_landmark_layout` 117 passed, `test_vesperhold_loader` 241 passed, `test_kit_registry` passed. verify_all passes
  (`work/verify.rbxlx`, 337 mapped sources).
- Single-client Studio Play:
  - 21 MeshParts are placed, each with its SurfaceAppearance, and the bbox centre matches the kit frame.
  - Raycasts land on Planks at the hall floor, balcony, walkway, tower gallery, rope bridge middle, spire deck and gate landing.
  - The rim stair's top landing and treads are exposed and flush with the pad.
  - Gothic, Planks and Rails collide with PreciseConvexDecomposition; the rest do not.
  - The water is at 0.3 transparency and double-sided, the roar plays, GorgeFx has 4 children, and there are 10 PaperLanterns.
    At night the lanterns glow red along the colonnade.
  - From the crossing and the upper chasm, the hall, pagoda tower, rope bridge, pavilion, warm sandstone spire and the two-tier
    waterfall all read as in the concept.
- Two-client Play: not run. The monastery is static scenery with no server logic.
- Saved to Development v115.

## Next
Amberfall's two spec landmarks are done. Next is LANDMARK-BUILD-SPEC §3, Saltreach, starting with the Buried Salt Palace.

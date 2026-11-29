# win-116: Saltreach's Buried Salt Palace (Windows, 29 Nov 2026)

## Why
LANDMARK-BUILD-SPEC §3 opens Saltreach with the Buried Salt Palace, after Amberfall's two landmarks (win-114, win-115). The spec
calls for ornate domes (a gilded main dome) and minaret spires, with an arched gateway half buried in white salt-crusted dunes.
Pieces: MainDome, MinaretSpire ×2, GateArch, Facade, SaltDrift, GiantHand. Concepts: `saltreach_1_region_sheet.webp` (bottom left)
and `saltreach_2_kit_sheet.webp` (bottom left, plus its turnaround). This pass builds the palace. The GiantHand is an organic
sculpt and comes next.

## Site
- **Location:** the rise north of the salt pan at world (-9560, 158, -2310). It sits between the pan and the sea cliff on the
  basin's west edge.
- **Frame:** Yaw 175, so the gate faces the Gate Statue at the end of the pan road, 693 studs away and dead ahead. Kit +Y points
  toward the pan and kit +X runs east.
- **Ground:** the origin is on a level plateau. The ground falls about 55 studs over the 400 studs toward the pan.
- **Clearance:** the nearest placed thing is the B4_SaltPan node, 693 studs away. The Slumbering Titan's reserved arena is 400
  studs off.
- **Ground export:** `tools/saltreach_palace_ground.luau` exports the terrain and the dune seats in kit axes to
  `assets/source/landmarks/saltreach_palace/ground.json`.

## Art: `tools/blender/landmarks/saltreach_salt_palace.py`
Set `PALACE_MODE=clay|bake`. Sources go to `assets/source/landmarks/saltreach_palace/`, which is gitignored. Before the dunes
bury it, the palace stands 26 studs below the plateau.
- **Main dome:**
  - A gilded Persian bulb, 36.5 studs at its widest, from 86 to 152, with a stacked gilt finial up to 177.
  - It has sixteen gilt ribs and a lotus collar, and sits on a sixteen-facet arcaded drum.
  - Its front-left shoulder has broken in. The skin is clipped against the break with marching squares, so the edge runs smooth and
    jagged, not stepped. A stone core strip runs round the cut, and the near-black inner shell shows through.
  - Spalled flakes surround the break, and fallen pieces lie on the drum's cornice.
- **Gateway (pishtaq, the GateArch):**
  - A frame 62 studs wide and 84 tall.
  - Its pointed arch steps back through five receding archivolts, each with a roll moulding, to a doorway choked with sand.
  - Round the arch: an alfiz frame, a band of quatrefoils, spandrel rosettes with gilt bosses and engaged colonnettes.
  - On top: Persian merlons and two guldasta turrets with small domes.
- **Facade:** two-storey arcaded wings run out to domed corner pavilions.
  - Every opening has an archivolt, a sill, colonnettes and a foil, with a dark panel behind it.
  - Pilasters, string courses, a stepped cornice, a parapet and Persian merlons.
- **Small domes:** five ribbed bulbs on octagonal blind-arched drums, two on the pavilions and three on the roofs.
- **Minarets ×2:** square bases, octagonal shafts with two corbelled balconies, an arcaded lantern and a needle spire. The tips
  are at 202 and 191.
- **SaltDrift:** about 1,100 flattened salt lumps crust every cornice, sill, balcony and parapet. The dunes themselves are
  terrain (see Game).
- **Bake:**
  - LOW is 163.9k tris across 12 subs, none of them decimated. Every sub is under 18k (Stone 9.9k; Trim 6×16.1k; Gilt 2×10.1k;
    Gloom 14.5k; Salt 2×11.3k).
  - The maps are 2048px, baked from medieval_blocks_03, metal_plate_02 and snow_02 (Poly Haven CC0, credited in THIRD_PARTY).
  - The GLB is 8.2 MB, and 41.8 MB with the maps embedded. It splits into three uploads (p1 to p3), all moderated Approved.
  - Stone collides with PreciseConvexDecomposition.
  - Renders: `assets/source/landmarks/saltreach_palace/renders/*_baked_*.png`.

## Game
- **LandmarkLayout `SaltPalace`:**
  - Pieces.Palace.
  - Seats: fourteen Salt and Sand balls.
    - Drifts are heaped against the wing fronts to the first storey (up to 14 studs at the wall; the upper sills are at 18).
    - Deeper dunes surround the corner pavilions and the back.
    - A sand ramp runs into the gateway and shows 7.9 studs up its doorway, whose head is at 26.
  - Gorge: a pale tinted haze in front and behind, and salt spindrift.
  - Lanterns: the two gateway jambs and the doorway.
  - Blockers: nine invisible boxes cover the hall, the wings, the pavilions, the minaret bases and the pishtaq piers.
    - They are needed because the Stone mesh's precise decomposition left the wing and pavilion walls open. Every window also
      let a player into a hollow block.
    - The gateway recess stays open back to its door.
- **LandmarkWorld.gorgeFx:**
  - `Gorge.Tint` recolours the mist.
  - `Gorge.Spindrift` blows salt streaks (GithubWind) west across the front, with the prevailing east wind.
  - Leaves are now optional.
  - The new `World.blockers` builds `lm.Blockers` as boxes in the kit frame, only once the palace has placed.
- **Tests:**
  - `test_landmark_layout` §10 checks:
    - the region and the clearance, including the reserved arenas;
    - the origin height and the roads;
    - that the gate faces the statue and the statue sees the dome;
    - the dune heights, the doorway ramp, the weather, the lanterns and the Foot.
  - `test_vesperhold_loader` checks the dunes, the spindrift (with no leaves), the lanterns, and that nothing is written when the
    kit is missing.
  - `test_kit_registry` checks the `saltreach_palace` pack.

## Verification
- **Tests:**
  - `test_landmark_layout`: 135 passed.
  - `test_vesperhold_loader`: 247 passed. It now checks the emitter's EmissionDirection and the blockers, and that no blocker
    stands without the palace.
  - `test_kit_registry`: 26 OK.
  - verify_all passes (`work/verify.rbxlx`, 337 mapped sources).
- **Single-client Studio Play:**
  - **First Play found a bug.** `EmitDirection` is not a ParticleEmitter property; the right name is `EmissionDirection`. The
    error killed the palace build thread. It is fixed, and the loader test now fails on the old name.
  - **Placement:** 12 MeshParts place, each with a SurfaceAppearance. The bbox centre matches the kit frame within 0.1 stud.
  - **Dunes:** the drifts are written. Salt sits 2 to 8 studs up the wing fronts, and the sand ramp is at the door. Deeper
    dunes (12 to 15) sit at the pavilions and the back.
  - **Collision:**
    - With the blockers, rays from the front meet the walls at the hall (14), the wings (16), the pavilions (19) and the
      pishtaq piers (36).
    - The gateway recess runs back to the door at 14. The flanks and the back also block.
    - A walking character stops flush against the east wing at y 16.6.
  - **Lanterns:** three lanterns light at night.
  - **Views:** captured at the concept angle, from the approach road past the Gate Statue, and at the gate. Those views show
    the gilded dome and its break, the pishtaq and the minarets, with spindrift drifting across the gate.
  - **Not fixed: the dome is hidden on the statue's exact axis.** Seen from directly behind the statue, the statue blocks
    the dome; a step off the road shows it framed.
- **Two-client Play:** not run. The palace is static scenery with no server logic.
- **Saved** to Development v121.

## Next
- **GiantHand:** the stone hand reaching out of the dunes beside the palace, as an organic SDF sculpt. It is the last piece
  of spec §3's Salt Palace.
- **Then:** the Colossal Sword and the Canyon Tomb.
- **Later:** the trim maps read soft at arm's length in the gate render. A tighter texel density for the Trim role could fix
  this on a later pass.

## win-117 follow-up (29 Nov 2026)

- **Sightline.**
  - The Gate Statue moves to (-9585, -2905), beside the road end's line to the palace.
  - The OverworldService blockout is skipped when the hero kit exists (`HERO_KIT`).
  - `test_landmark_layout` checks the angular gap from the road end.
  - In Play, the dome reads clear of the statue from (-9500, -3000).
- **Close-range sharpness.**
  - Each Stone and Trim bake is now split by section: Stone/StoneWing/StoneCrown and Trim/TrimWing/TrimCrown.
  - Each role gets its own 2048 map instead of one map shared across the whole palace.
  - The result has 15 subs, each under 18k tris, and 163,908 tris in total.
  - It re-uploads as four parts (`uploads/win_saltreach_palace_v2_landmark_ledger.json`, all Approved), replacing the win-116 entries.
  - In Play, the gateway arches show crisp coursing and moulding edges.
- **Saved:** Development v130. Multiplayer was not run.

# Walkable collision audit: registry pieces on import collision

Date: 2 December 2026. Branch `ux/onboarding-overhaul`. Read-only audit. No `src/` edits, no Studio, no Blender.

## 1. Method

- Both registry paths give every non-Lod sub of a Structure piece a collider, whatever the sub's own `Collide` flag says. BiomeDressingService `registryTry` (`src/server/Services/BiomeDressingService.luau:198`) and SliceDressingService `tagSub` (`:152`). Structure means family `b` or `h` (the kit-row build loop, `fam == "b" or fam == "h"`) or a SliceDressing recipe with `Structure = true`.
- Every `b`/`h` tuple row in `BiomeDressing.luau` checked against the `*KitRegistry.luau` files: all have keys. Thirty `kit(...)` pieces (shelters, gates, stairs, walls) have no key. Four of them are asset fits (`BiomeDressing.Assets`). The other 26 build as placeholder boxes or step blocks, not import meshes.
- Each candidate was placed on a walk line (road rows, crosswalks, route text), then scored on shape (open passage, sunken or open-top concavity, stair, closed mass) and on whether a Play record covers it.
- Evidence came from the 2 December and 29 November Play notes, the worker plans, and the generator `.py` files read as text. No binaries were read.
- Risk: **High** = on a walk line, open passage or concavity, no Play record. **Medium** = on a walk line, benign or unproven shape. **Low** = off the route, closed, or Play-proven.

## 2. Candidate table (ranked, high to low risk)

Keys are per piece. A key covers every row that places that piece.

| # | Registry key | Piece and rows | Build path | Collides (why) | Walk-in shape | Risk | Recommendation | Evidence |
|---|---|---|---|---|---|---|---|---|
| 1 | `Qasr_Cistern_Court__Body` | Qasr Cistern Court, `QasrCistern` (`BiomeDressing.luau:932`, `Sink = 3.85`) | BiomeDressingService `registryTry`, SaltreachKitRegistry:193 | Yes. One Default MeshPart, non-Lod sub | Sunken pool, eight treads down, domed well-house inside | Proven fail: walk stopped at 3/8 at the well pavilion; lid at 155.51 and 156.84 over the pool | **Add** (the fix in progress) | `qasr-melh-courts-plan.md:200`; `BiomeDressing.luau:269` |
| 2 | `Qasr_Arcade_Gallery__Body` | Qasr Arcade Gallery, market row `QasrMarketGallery` (`BiomeDressing.luau:931`). Caravan row `:927` shares the key | Same, SaltreachKitRegistry:184 | Yes. Structure `b`, Hall | Multi-bay arcade, bays 5.63 wide. The market crosswalk "meets the open north gallery bays". Its end point is 6.0 studs from the gallery centre | High. Walk is designed through open bays. Not Play-walked. Same bridging class as the cistern | **Add** | `qasr-melh-courts-plan.md:130`; `qasr_melh_courts.py:525-526` (opening 5.63) |
| 3 | `Bell_Timber_Gate__Timber` | Bellwood timber gate, `GateGlade` (arc 95) and `GateTerrace` (arc 1000), both `Off = 0` on the main road (`SliceDressing.luau:454-455`) | SliceDressingService registry, SliceKitRegistry:23 | Yes. Structure, every non-Lod sub. Placeholder silhouette is two posts 0.82 high under a full-width lintel (`SliceDressing.luau:58-61`) | Torii passage on the main road | Medium-high. The lintel bridges the passage. Arch-passage class has passed (iwan, bazaar), but no torii has been walked | **Add** (392 authored tris, cheap) | `12b-slice-dressing.md:9` (2 gates on the main road); `12a-slice-kit.md:16` |
| 4 | `Qasr_Court_Dome_House__Body`, `Qasr_Watch_Tower__Body` | Residential lane. Access lane about 5 studs between tower `(-9019, -3048)` and dome `(-9038, -3057)`, `d 718` (`:132`). Market dome porch (`BiomeDressing.luau:930`) | SaltreachKitRegistry | Yes. Structure, Hall and Tower | Required crossing to the cistern mouth. Dome porch recess faces the yard (yaw 70) | Medium. The lane must stay open. Not walked | Studio check. Add both keys if the lane or porch blocks | `qasr-melh-courts-plan.md:132`; `BiomeDressing.luau:933, 935` |
| 5 | `Bell_Stair_Segment__Stone` | Bellwood terrace stair, `TerraceStair` (`SliceDressing.luau:445`). 10 steps, rise 1.05, tread 2, 12 wide | SliceDressingService registry, SliceKitRegistry | Yes. Structure, Stone | Stair from the plateau altar down to the pavilion court | Medium. A stair hull should read as a ramp, but no walk is recorded. 12c has views only | Studio check (walk both ways). Add if blocked | `12c-slice-studio.md:17`; `12b-slice-dressing.md:36` |
| 6 | `Amber_Cliff_Stair__Steps`, `Amber_Cliff_Stair_Low__Steps`, `Amber_Cliff_Stair_Mid__Steps`, `Amber_Cliff_Stair_Steep__Steps`, `Amber_Stair_Run__Steps` | Cliff stairs from `rampStairs` on each GoldenRavine road (`BiomeDressing.luau:760`) | BiomeDressingService registry, AmberfallKitRegistry | Yes. Structure, Ramp | Stairs on the cliff roads, which are walk routes | Medium. On route. No walk record | Studio check (one run each way) | `BiomeDressing.luau:455-456, 760` |
| 7 | `Salt_Canyon_Tomb_Steps__Treads`, `Salt_Canyon_Tomb_Facade__Doorway` | Canyon Tomb steps and facade, `CanyonTomb_Steps` (`:1008`) and `CanyonTomb` (`:1005`) | Registry, SaltreachKitRegistry | Yes. Structure, Slab and Tower. The Vestibule interior sub also collides | Steps lead up to the facade. A closed doorway hull would seal the tomb | Medium-low. Steps are ramp-like. Doorway behaviour is a design question | Studio check: can a route enter the doorway? | `BiomeDressing.luau:1005, 1008`; `canyon-tomb-blockout-plan.md:68` |
| 8 | `Bazaar_Arcade__Stone` (and other `Bazaar_Arcade__*`) | Legacy arcades A, B, C on the market street (`BiomeDressing.luau:892-894`) | Registry, SaltreachKitRegistry | Yes. Structure, Hall | Open bays on the negative verge, about 13 studs "where open" | Medium-low. Verge is walked, bays are not tested | Studio check (walk the 13-stud verge) | `qasr-melh-courts-plan.md:130` |
| 9 | `Qasr_Awning_Set__Body` | Market awnings, `QasrMarketCanvas` (`BiomeDressing.luau:929`, AvoidRoad 13) | Registry, SaltreachKitRegistry | Yes. Structure, Hall | Canvas over stall posts beside the market street | Low-medium | Studio check | `qasr-melh-courts-plan.md:130, 144` |
| 10 | `Vesper_Nave_West_Front__Stone` | Vesperhold nave front, `P2NaveFront` (`BiomeDressing.luau:1064`) | Registry, PrecinctsKitRegistry | Yes. Structure, Arch | Facade with an 8-stud walk strip in front on the pinnacle. Nave is not entered | Low-medium | No change. Check the strip in Play | `vesperhold-precincts-plan.md:36, 192` |
| 11 | `Vesper_Charnel_House__Stone`, `Vesper_Ossuary_Wall__Stone`, `Vesper_Grave_Slab__Stone` | P3 court, `BiomeDressing.luau:1065-1070` | Registry, PrecinctsKitRegistry | Yes. Structure | Gaps kept between walls and charnel house; grave sets clear the 16-stud approach; charnel doorway open | Low | No change | `vesperhold-precincts-plan.md:40` |
| 12 | `Bell_Gatehouse_Intact__*`, `Bell_Gatehouse_Ruined__*` | Bellwood gatehouses, `SliceDressing.luau:476-478` (`Sink 1.61`) | Registry, BellwoodExtKitRegistry | Yes. Structure, all subs incl. Roof and Bronze | 21-stud passage. Six capsule-height rays per gatehouse. PROJECT_STATE 2 Dec: "Bellwood gates ... walk through" | Low (summary only) | No change. Confirm the walk log names both gatehouses | `bellwood-extension-plan.md:198`; `PROJECT_STATE.md:1` |
| 13 | `Bazaar_Gate__*` | Bazaar road gates, `BiomeDressing.luau:859-860` | Registry, SaltreachKitRegistry | Yes. Structure, Arch | Arch passage on the road | Low. Walked in Play on the older build | No change | `PROJECT_STATE.md:13` (29 Nov, "gates walkable") |
| 14 | `Qasr_Caravan_Gate__Body` | Qasr caravan iwan, `:926` | Registry, SaltreachKitRegistry | Yes. Structure, Arch | Arch passage on the road | Low. Walked 8/8 on Default | No change | `qasr-melh-courts-plan.md:199` |
| 15 | `Amber_Village_Gate__Stone` (and `__Timber`, `__Roof`, `__Bronze`, `__Cloth`) | Amberfall village and market gates on road edges, `BiomeDressing.luau:780-781, 801` | Registry, AmberfallKitRegistry | Yes. Structure, Arch | Arch passage on the caravan road | Low-medium. Same arch class as 13 and 14. No walk record | No change. Add to the Studio walk list | `BiomeDressing.luau:780-781` |
| 16 | `Saltreach_Sword_Skirt__Apron_Stones`, `Saltreach_Sword_Skirt__Sand_Apron` | Colossal Sword skirt, `BiomeDressing.luau:959` | Registry, SaltreachKitRegistry | Yes. Structure, Slab | Sand-drift mound. Height falls from the centre to the rim (`tools/blender/overworld/saltreach_sword.py:271-310`). Convex, not sunken | Low | No change. Built in Play, not walked | `colossal-sword-v2.md:188-192` |
| 17 | `Bell_Terrace_Pavilion__Timber`, `Bell_Terrace_Pavilion__Stone`, `Bell_Tower_Broken__Stone`, `Bell_Lantern_Post__*` | Pavilion (`SliceDressing.luau:439`), broken tower (`TowerMid`), lantern posts | Registry, SliceKitRegistry | Yes. Structure | Pavilion timber is four separate posts. Tower and posts stand off the walk | Low | No change | `12c-slice-studio.md:16-17` |
| 18 | `Ravine_Aqueduct_Arch__Arches`, `__Deck`, `__Piers` | Aqueduct hero, `BiomeDressing.luau:742` (flagged `Road = true`) | Registry, HeroKitRegistry | Yes. Solid recipe | Off road by about 80 studs. Silhouette. The `Road` flag is stale | Low | No change. Fix the flag separately | `amberfall-ravine-plan.md:84` |
| 19 | Set-kit pieces (`Amber_Footbridge_Rope__*`, `Amber_Aqueduct_Span_Ruined__*`, `Amber_Aqueduct_Abutment__*`, `Ash_Stair_Run_*__*`, `Ash_Gate_Broken__*`, `Ash_Rest_Pavilion__*`, `Frost_Stair_Run__*`, `Frost_Dock_Section__*`, `Boardwalk_*`, `Pier_*`, `Gate_Arch__*`, `Gate_Pier__*`) | `SetKits`, `BiomeDressing.luau:1995-2006` | Registry | Yes | Site pieces. `okSpot` rejects tiles with `roadW >= 0.5` (`:2138-2160`) | Low | No change | `BiomeDressing.luau:2138-2160` |
| 20 | `Cave_Mouth_Arch` (asset fit, not a key) | Cave mouth arch, `BiomeDressing.luau:67`, `:1970` | `assetPiece` (BiomeDressingService `:256`), not registry | Yes. Structure | Walk-through portal arch | Medium, but not keyable | No change to the set. See open question 10 | `BiomeDressingService.luau:256` |
| 21 | Placeholder kits (no key): `Basin_Cistern_Pavilion`, `Basin_Kiln_Shed`, `Snow_Refuge_Hut`, `Mtn_Refuge_Hall`, `Mtn_Stair_*`, `Mtn_Thousand_Steps_Gate`, `Mtn_Pass_Gate`, `Snow_Pass_Gate`, `Basin_Canyon_Gate`, `Basin_Cistern_Stair*` | `kit(...)` rows, `BiomeDressing.luau:60-110` | Placeholder (`BiomeDressingService.luau:113`) | Solid boxes or step blocks, not import meshes | Shelters sit 19 to 30 studs from their altars (`Overworld.luau:93-95, 496-503`) | Out of scope | No change | `Overworld.luau:496-503` |

## 3. Already handled or proven

- **LandmarkWorld pieces** (LandmarkKitRegistry, causeways, temple, footings, shallows) use explicit fidelity tables: `World.Fidelity` (`LandmarkWorld.luau:23-24`), `CausewayFidelity` (`:670`), `ShallowsFidelity` (`:696`), `FootingFidelity` (`:705`). A role with no entry never collides (`VesperholdKit.luau:276-277`). Handled.
- **Bellwood causeways**: walked 76/76 on 2 December (Main 40, link 10, Branch 26; `bellwood-extension-plan.md:211`). Handled.
- **Qasr iwan** (`Qasr_Caravan_Gate__Body`): walked 8/8 on Default (`qasr-melh-courts-plan.md:199`). Proven.
- **Qasr cistern stair**: walked 8/8 down to the pool centre on Default (`qasr-melh-courts-plan.md:199`). Only the far side failed.
- **Bazaar gates**: "gates walkable" on 29 November, single client (`PROJECT_STATE.md:13`). Proven on the older build.
- **Bellwood gatehouses**: "walk through" in the 2 December summary (`PROJECT_STATE.md:1`). Plan records rays only.
- **`VesperholdKit` `Walkable` flag** (`VesperholdKit.luau:277`): no production caller. Only `tools/test_vesperhold_loader.luau:180`. It does not cover any live piece.
- **History of the same failure class**: a root hull across the Bellwood stair was removed (`PROJECT_STATE.md:61`). A rubble hull walled the bore (`PROJECT_STATE.md:69`). Both are handled by per-role fidelity now.

## 4. Ready-to-paste line

```
SliceDressing.PreciseCollision = { Qasr_Cistern_Court__Body = true, Qasr_Arcade_Gallery__Body = true, Bell_Timber_Gate__Timber = true }
```

Registry lines quoted (verbatim, truncated):

- `src/shared/SaltreachKitRegistry.luau:193`: `["Qasr_Cistern_Court__Body"] = { MeshId = "rbxassetid://77255750434901", Asset = ...`
- `src/shared/SaltreachKitRegistry.luau:184`: `["Qasr_Arcade_Gallery__Body"] = { MeshId = "rbxassetid://131465061574161", Asset = ...`
- `src/shared/SliceKitRegistry.luau:23`: `["Bell_Timber_Gate__Timber"] = { MeshId = "rbxassetid://82097647403798", Asset = ...`

Notes:

- Each key cooks once per server. Three keys means three cooks.
- `Qasr_Arcade_Gallery__Body` also cooks the caravan gallery row (`BiomeDressing.luau:927`, off route).
- Conditional adds, only if the Studio walk fails. All verified in the registries: `Bell_Stair_Segment__Stone` (SliceKitRegistry), `Amber_Cliff_Stair__Steps`, `Amber_Cliff_Stair_Low__Steps`, `Amber_Cliff_Stair_Mid__Steps`, `Amber_Cliff_Stair_Steep__Steps`, `Amber_Stair_Run__Steps` (AmberfallKitRegistry), `Qasr_Court_Dome_House__Body`, `Qasr_Watch_Tower__Body`, `Qasr_Awning_Set__Body`, `Salt_Canyon_Tomb_Facade__Doorway`, `Salt_Canyon_Tomb_Steps__Treads`, `Bazaar_Arcade__Stone` (SaltreachKitRegistry).

## 5. Open questions for a Studio check

1. Cistern: after the fix, walk the court both ways. Target is 8/8 at the far side, not 3/8.
2. Market gallery: walk the `d 540` crosswalk through the open bays before and after the key is added.
3. Bellwood timber gates: walk both torii passages (`GateGlade`, `GateTerrace`) along the main road.
4. Terrace stair: walk from the plateau altar to the pavilion court and back.
5. Cliff stairs: walk one run on each GoldenRavine road.
6. Residential lane: walk the gap between the watch tower and the dome, and the route to the cistern mouth.
7. Canyon Tomb: is the doorway meant to be entered? If yes, the doorway key goes in.
8. PROJECT_STATE 2 December says "Bellwood gates walk through". Name the gates walked, and check whether the two timber gates were among them.
9. Bazaar arcades: walk the 13-stud verge beside the open bays.
10. Asset fits (`Cave_Mouth_Arch`, plus `Basin_Obelisk`, `Cave_Brazier`, `Snow_Ruin_Pillar`) collide through `assetPiece` (`BiomeDressingService.luau:256`). `PreciseCollision` does not reach them. Decide whether it should.
11. Bell_Burial_Markers `Earth` mounds collide on the real mesh (Structure), but the stand-in is walk-through (`bellwood-extension-plan.md:170, 192`). Pick one rule.

FILES_MODIFIED: C:\Users\disha\AsurasPath\outputs\claude-open-world-2026-11-14\workers\walkable-collision-audit.md
VERIFICATION: Recommended keys verified by grep in src/shared/SaltreachKitRegistry.luau (lines 184, 193) and src/shared/SliceKitRegistry.luau (line 23), quoted in section 4. Conditional keys grep-checked (12 found). Every b/h tuple row in BiomeDressing.luau has a registry key (0 misses). 30 kit() structure pieces checked: 4 asset fits, 26 placeholders. No src edits. No git state-changing commands. No Studio, Blender or binary reads.
BLOCKERS: none for the audit. Mesh geometry is not read (binaries excluded), so shapes come from generator scripts, plans and Play notes. Items 1 to 11 in section 5 need a Studio walk.

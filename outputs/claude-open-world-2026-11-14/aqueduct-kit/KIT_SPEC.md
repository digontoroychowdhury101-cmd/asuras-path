# Aqueduct art kit: from the walked greybox to masonry

Written 12 Dec 2026 by the landmark loop (e7378bd2). It follows `../AQUEDUCT_GREYBOX_SPEC_2026-12-10.md`, whose sizes are walked and ruled (steps 3 and 3b). Draft 2 takes in agy-worker's critique of draft 1 (20:23; it found the stretch rule failing on most piers and towers, branch bays halved to about 32, boxes no piece covered, and inlet arches too tall for the tower tops). Nothing here is built, rendered or uploaded yet.

## 1. Decisions

1. **One stone with the Amberfall aqueduct.** The ruined span at the North Rim and the Falls Head abutment are already `Amber_Aqueduct_*` pieces, and the greybox spec reads them as remains of this system. The new pieces are built with the same builders (`tools/blender/overworld/amberfall_aqueduct_lib.py`: `pier`, `spandrel`, `deck`, `bay`, `arch`) and the same UV scale, and they wear the **already uploaded** Amber maps:
   - arches: Color 131850201092070, Normal 137717955312064, Roughness 126761277000373;
   - piers and deck: Color 91480384655451, Normal 86096385599048, Roughness 93549129312270;
   - Metalness 81553928851811 on both.

   So the upload is meshes only, with no new images. Two kinds of variation come from per-instance `SurfaceAppearance.Color`, not from new maps:
   - a darker damp band on the lowest shaft of each tall pier;
   - if the Studio stills show the golden sandstone out of place on the Ashen side, a tint on that side.
2. **Courses stay true to size.** The Amber spans are 24-stud bays about 30 tall. The main line is 60-stud bays up to 142 tall. Scaling the Amber meshes up would give 5-stud courses and blurred maps. The new pieces are modelled at full size, with the lib's 2-stud courses.
3. **Stack from the top, bury the rest: no vertical stretch.** Piers run from 18 to 130 tall, and towers and walls vary too. A fixed set of shaft lengths with a stretched last segment fails on most of them (agy: 10 of 27 main piers, 23 of 28 branch piers and 16 of 18 towers fall outside 0.85 to 1.15).

   So every stack hangs from its top, which is the impost, deck or tower top the walk depends on. Whole shaft segments go down from there until the stack passes below the lowest ground under the footprint. A battered foot is then set at the local ground, and the foot, being wider, hides where the last shaft runs into it. The buried part costs nothing: the meshes do not collide. Walls and basins are placed by their tops the same way.
4. **Bay pitch by stretch, along the line only.** Main-line pitch is 58.8 to 64.6: one bay top modelled at 60, scaled along the line from 0.98 to 1.08, which every inner main bay passes (agy). Standing branch bays are 29 to 34 apart after step 2 halved them: one branch bay top at 32, scaled 0.9 to 1.1. Branch gaps of 58 to 137 are fallen spans, built from broken pieces. Three pieces are their own: the road arch (E4, 68), the Pass Foot arch (E10), and the off-square end bays at The Fall and the Bank Tower (12 and 15 longer).
5. **A covered channel.** The main line carries its water under cover slabs, as real aqueducts did. The deck top the walk used is the cover, so nobody walks on water and no water strip runs 1,900 studs. Water shows only where the channel opens:
   - the tower inlets and outlets, and the spouts into the basins;
   - The Fall's chutes and pools;
   - the Castellum's tank;
   - the broken span (E7), where it pours from the cut channel.

   Those spots are what styl-vfx and elevenlabs-sfx are asked for. The Kiln leat and the Rim branch are dry ruins: their channels are open and empty, which tells the player the system is older than the roads.
6. **The greybox stays as the collider.** Every grey block is kept, invisible (Transparency 1, CastShadow false), as the collision, and the masonry meshes do not collide. Every walk result from steps 3 and 3b carries over exactly: the decks crossed, the tower ends, the leat gap, E10's parapets and the lower-tier bays.

   The art must therefore stay within a stud of each block's faces wherever a player can touch it: deck tops, parapets and tower faces. The covered deck keeps the masonry flush with the collider. The main deck's visual parapets are low kerbs, at most 1 high, so a kerb the player cannot walk through is not needed.
7. **The Fall's top is a place to stand** (orchestrator, 12 Dec: no fall damage). It stands 8 above the deck, and the 7.2 jump reached it in the re-walk. It gets a flat paved top with a chamfered edge and no kerb, since a kerb would lift the lip out of jump reach.
8. **Inlet arches sized to each tower** (ruling 11 Dec). Every tower face a deck runs into gets an inlet arch over the channel, cut into the tower piece, not added as a separate part. Its height is the tower's rise above the deck less 2:
   - The Fall: 6 high, 8 wide;
   - Rim Tower: 4 high, set under the cap overhang, which stays (it blocks the jump, which is fine at a dead end);
   - the Castellum (4 above the deck): an open notch in the tank rim, not an arch;
   - towers rising more: 9 high, 10 wide.

## 2. Pieces

Sizes are in studs, along the line × across × tall. Each tri figure is an aim for the build to check, not a measurement. Every sub-mesh stays under 18k (CLAUDE.md), and nothing is decimated. Counts are agy's from the data, rounded.

| Piece | Size | Used for | Count | Aim (tris) |
|---|---|---|---|---|
| `Aq_Main_PierFoot` | 28 × 32 × 12, battered, the damp band | Every main pier | 27 | 3k |
| `Aq_Main_PierShaft_24` | 22 × 26 × 24 | Main shafts, stacked | ~70 | 3k |
| `Aq_Main_PierShaft_24_Cutwater` | 22 × 26 × 24, with stepped cutwaters on both faces across the line | The lowest two segments of piers over 70 tall (ravine, valley) | ~12 | 4.5k |
| `Aq_Main_BeltCourse` | 24 × 28 × 2, a projecting string course | Tall piers, level with the ravine lower tier | ~10 | 1k |
| `Aq_Main_BayTop_A` | 60 × 28 × 36: impost, 40-wide voussoir ring springing 11 below the pier top, spandrels, deck with a 3-stud corbelled cornice, cover slabs, kerbs at most 1 | Main bays | ~20 | 14k |
| `Aq_Main_BayTop_B` | as A, with proud keystones, putlog holes and worn coping | Main bays, alternating irregularly with A | ~11 | 14k |
| ~~`Aq_Main_EndBay_Long`~~ | dropped 12 Dec: no main bay in the data is over 68; the end runs and deck runs cover the deck ends | none | 0 | |
| `Aq_Main_PierStump` | 22 × 26 × 12, a ragged top with spilled voussoirs | E7's two stumps, the Castellum's last fall | 4 | 4k |
| `Aq_Main_LowerTier` | 38 × 26 × 10, one small arch between two piers | Ravine arcade's lower tier | 2 | 5k |
| `Aq_Main_EndRun` | 19 × 28 × 36: the outer half of an end pier's impost zone, cornice and cover carried on, trimmed shorter where the deck stops sooner | Both ends of every main deck | 14 | 6k |
| `Aq_Main_DeckRun` | 30 × 28 × 16: deck, cornice, cover slabs and a 4-stud skirt, scaled 0.8 to 1.2 along the line | Deck past the end runs, into towers and hillsides | 15 | 5k |
| `Aq_Main_ChannelWall` | 30 × 22 × 20, placed by its top; the part below the box is a rough skirt that buries | Where the deck meets the ground | 2 | 2k |
| `Aq_RoadArch_Rim` | E4: 68 pitch, 46 clear, 81 over the road | E4 | 1 | 2 × <18k |
| `Aq_PassFootArch` | E10: 84 wide, 45 clear, the attic split into two parapets with a 14 channel | E10 | 1 | 2 × <18k |
| `Aq_Branch_PierFoot` | 20 × 24 × 10 | Every branch pier | 28 | 2k |
| `Aq_Branch_PierShaft_20` | 16 × 20 × 20 | Branch shafts, stacked | ~60 | 2k |
| `Aq_Branch_BayTop` | 32 × 18 × 20: ring, deck 10, open dry channel | Standing branch bays | ~20 | 6k |
| `Aq_Branch_BayBroken` | 14 × 18 × 20: from the pier centre to 6 past its face, the springer voussoirs and a ragged deck stub; turned to face the fallen side | Each side of a fallen branch span | 4 | 3k |
| `Aq_Branch_Stump` | 16 × 20 × 12, a ragged top | Branch stumps (stack below it as a pier) | 7 | 2.5k |
| `Aq_Branch_DeckRun` | 30 × 18 × 14, as the main run at branch size; also the flat lintel over branch gaps under 29 (LeatSouthA's 25) | Branch decks with no bays, deck ends, lintels | 53 | 3k |
| `Aq_Branch_ChannelWall` | 60 × 16 × 24, placed by its top (12.7 to 24 in the data); the skirt below buries | Leat and Rim ground runs | 6 | 5k |
| `Aq_Tower_Shaft_16` | 16 × 16 × 24 | The 4 west-cascade towers | ~8 | 2.5k |
| `Aq_Tower_Shaft_22` | 22 × 22 × 24, scaled 0.91 to 1.09 across for 20 and 24 | Stair stations and the branch drop towers | ~35 | 3k |
| `Aq_Tower_Top_16` / `_22` | 16 or 22 square × 14: courses, a two-course cornice, a chamfered paved cap | Top of every station and drop tower no deck runs into | 14 | 1k each |
| `Aq_Tower_Top_22_Inlet` | 22 square × 14: the 4-high round-headed inlet on +x with the deck top 6 under the cap, a drip course, a thin cap | The three leat towers a deck ends at (LeatWest, LeatMid, RimHead; the planner turns it to the deck's face) | 3 | 2k |
| `Aq_Tower_Stump_24` | 24 × 32 × 24, ragged | The leat's fallen drop tower | 1 | 4k |
| `Aq_Basin_18` / `_26` | 18 or 26 square × 16, placed by its top: spout lip and basin over an 8-stud rough skirt | Foot of the cascade towers and stair stations | 4 + 10 | 4k each |
| `Aq_Hero_BankTower` | E5: 34 × 34 × 112, cap 40, buttress, two inlets (main in, leat out) | E5 | 1 | split <18k |
| `Aq_Hero_TheFall` | E6: drop tower 30 × 30 × 96, paved top, the 6-high inlet, three stepped cascade chutes with recessed splash pools | E6 | 1 | split <18k |
| `Aq_Hero_KnollTower` | E8: 30 × 30 × 72, cap, keeper's lean-to | E8 | 1 | split |
| `Aq_Hero_RimTower` | E12: cap overhang kept, the 4-high inlet; its two small stumps reuse the uploaded `Amber_Aqueduct_Span_Ruined` | E12 | 1 | split |
| `Aq_Hero_Castellum` | E9: tank 40 × 40 × 71, rim 46 with the inlet notch, outfall block | E9 | 1 | split |
| `Aq_RoadArch_Rim` | E4: the North Rim road arch, one 68-pitch span on main piers (the bay top's 0.98 to 1.08 range stops at 64.8), a keyed arch ring and a panel over the road | E4 | 1 | split <18k |
| `Aq_PassFootArch` | E10: the Kiln road arch, one 68-pitch branch span on 16 × 20 piers, the attic split into two parapets with the 14-wide channel open between | E10 | 1 | <18k |
| `Aq_Stop_SpringHouse_E1` | E1: 54 × 22, tank and spring house | E1 | 1 | <18k |
| `Aq_Stop_GallerySpring_E2` | E2: 55 × 44, spring house and 58-tall intake tower | E2 | 1 | split |
| `Aq_Stop_DivideHouse` | E3 sluice house and standard | E3 | 1 | <18k |
| `Aq_Stop_KilnTank` | E11 | E11 | 1 | <18k |
| `Aq_Ruin_FallenDeck` | 3 broken deck slabs and a fallen impost (E7), reused as scatter at gaps | E7, gaps | ~8 | 4k |

That is 38 meshes and about 520 MeshParts (the planner's count on 12 Dec, 82 of them deck runs) placed over a 3,200 × 3,800 area, about 160 in Mountain Ascent and 210 in Arid Basin, against BiomeDressing's 3,000 per region. One heavy Blender job builds them all. The upload is about 50 sub-meshes counting splits, in two or three Studio slots.

## 3. How the kit replaces the grey blocks

- **Data stays in `MapGreybox`.** New pure module `src/shared/AqueductKit.luau`: `plan(fix, heightAt) -> { {piece, cframe, size, tint?} }`, built on `MapGreybox.place`. Boxes are classed by footprint, checked on the data on 12 Dec:
  - main pier 22 × 26;
  - impost 38 × 28;
  - deck 28 or 18 across;
  - branch pier 16 × 20;
  - towers 16, 20, 22 and 24 square;
  - basins 18 and 26 square;
  - walls 30 × 22 and 60 × 16;
  - the lower tier 142 × 26.
- **Ties broken by position.**
  - A 16 × 20 box is a branch pier when a deck box spans its top, and a stump otherwise.
  - A 24 × 24 box is a tower when a deck ends in it, and a stump otherwise.
  - An 18 or 26 square box is a basin when its top is under a tower's foot + 12, and a tower otherwise.
  - Branch gaps under 0.9 of 32 get a flat lintel (a deck run), not a squeezed arch.
  - Boxes of E1 to E12 belong to their hero or stop, named by the fix's Item.
- **The test** (`tools/test_aqueduct_kit.luau`, in verify_all's Lune stage) checks four things:
  - every box of every Line fix is classed exactly once;
  - each stack's top lands within 0.1 of its box's top;
  - each stack's bottom is below the lowest ground under the footprint;
  - no bay top's along-line scale is outside its range.
- **The builder swaps per fix.** `MapGreyboxBuild` builds a fix's meshes from `AqueductKit.plan` when every piece the fix needs has a registry id, and keeps the grey blocks as invisible colliders. Otherwise it builds the grey blocks as today. So a half-uploaded state stays walkable, and `MapGreybox.Enabled` still turns it all off.
- **Shadows** (perf-lag's lever, 12 Dec). The main line's bay tops, shafts, heroes and towers cast shadows, since a 130-tall pier without a ground shadow would read as pasted on. Feet, belts, branch shafts, stumps, basins and ruins do not. The count is checked in the Studio stills.

## 4. Order

1. Studio stills of the greybox at the 13 vantages, with the real terrain and trees (queued aqstill, 12 Dec). They confirm the sightlines before any art.
   **Done 12 Dec 21:24**, in `captures/aqueduct-greybox-2026-12-10/studio/` (Play only, nothing saved). What they show:
   - The main line reads monumental and in rhythm from the deserter post (03), the Pass Foot junction (01) and the caravan descent (08), where the arcade stands in the basin dust haze.
   - The Fall's stepped cascade (04) and the Castellum on the skyline (07) carry from 200+ studs.
   - The break at E7 reads from the kiln road (06).
   - Three stand points were moved 30 to 40 studs because a block sat in front: 02 (a main pier), 04 (the A4 toll fort's greybox) and 05, 09, 12, 13 by the stills script's clear-sight rule.
   - The stair (11, 12) and the E2 intake (13) are small or hidden from their vantages; the art should not count on them for wayfinding.
   - The ruined arch in 09 is rust-red coursed sandstone, likely Amberfall's uploaded ruined span. If so, the kit wears the same maps, and the whole line will read rust-red next to the pale grey blocks seen here. The upload side-by-side confirms it.
   - The clock was pinned at 14:30 from shot 11 on; earlier shots carry the day cycle's light.
2. One Blender job (heavy.lock; Opus; blender-director and blender-modeler fresh; the 0XKENSE1 checklist):
   - first the main-line foot, shafts, cutwater shaft and both bay tops, rendered against the greybox still from vantage 8 (Caravan Descent);
   - then the rest, each family with a render beside its grey block. **Done 12 Dec:** main family (8 pieces, 21:48) and the branch, tower, basin and ruin family (19 pieces, 22:5x); renders in `renders/`, checklists in BUILD_LOG.md. The heroes and stops (E1 to E12) are the third family.
3. agy-worker blind critique of the renders, then fixes.
   **Third family (planned 14 Dec, after the in-game stills):** the 11 fixes still grey in Play are the nine heroes and stops plus the two road arches (E4, E10), which had no row until now. One heavy Blender job builds them with the `Aq_Branch_ChannelWall` rebuild: buttress bays every 15 along the 60 run, a recessed panel between, a two-course coping, so the leat's ground walls stop reading as one flat plane (seen in still 10). The same job adds `Aq_Branch_DeckRun_Arch`, a segmental-arch span, because the flat-lintel runs read as door frames in still 01. The planner uses it for a branch deck run 12 or longer with open air under its middle: no wall or pier box there, and at least 6 above the ground. 27 of the 53 branch runs qualify. The one lintel between piers (LeatSouthA, a 9 gap) stays flat, and so do runs over a ground wall, whose top meets the deck. The ChannelWall goes up again with the third family's upload, under a new asset id; the 27 uploaded meshes stay. The planner gains one entry per hero fix (its piece, placed by the fix's own frame), and the test checks that each of the 11 fixes resolves.
4. `AqueductKit.luau` and its test; verify_all. **Planner and test written 12 Dec** (agy's draft, fixed by me; 234 checks pass); verify_all runs with the Blender job.
5. Upload question to the orchestrator, with the side-by-sides: greybox still, render, and the North Rim Amber span for the stone match.
6. After the creator's yes: upload, registry, Studio stills at the 13 vantages, re-walk the 22 decks, and one two-player functional run.

## 5. Not decided here

- The look of the water at the open spots belongs to styl-vfx, and its sound to elevenlabs-sfx (requests on the status board, 12 Dec).
- The tint on the Ashen side: decided from the stills, not from a guess.
- "Castellum" still needs a name in the world's own register before any in-game text uses it (none does).

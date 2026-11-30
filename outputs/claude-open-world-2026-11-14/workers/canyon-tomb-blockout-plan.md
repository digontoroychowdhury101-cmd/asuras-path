# Saltreach Canyon Tomb site blockout

## Site choice

Use the basin northwest of the first PassFoot bend. The centre of the carved face is **(-9072.00, 155.43, -4110.00)**. The facade faces southeast at Roblox yaw **-122°**, with local +Z running into the rock and local +X toward the south flank. The processional spur leaves the existing B5_Canyon>M1_PassFoot road at arc **146.00**, at **(-8861.58, 171.51, -4035.64)** on the terrain. The carved centre is about 132 studs from B5_Canyon and 236 studs from the existing tomb pad.

| Survey candidate | Sampled ground Y in studs | Outcome |
| --- | --- | --- |
| Current pad, B4_SaltPan>B5_Canyon arc 1300, offset -112 | Pad centre near (-9111, -3877) at **159.6**. At the same road arc the terrain is **159.6** at offsets -60 and -180, then **220.6** at -240. | The existing flat pad ends at a steep west shoulder. Extending rooms west would push them into that shoulder. |
| Cistern road, Altar_BasinCistern>B5_Canyon arc 1800 | Road **187.8**, offset +60 **203.4**, offset +112 **217.6**. At arc 2000 the road is **173.4** and offset +112 is **175.5**. | The arc-1800 bank climbs into the room footprint. The arc-2000 segment provides little drop toward a forecourt. |
| PassFoot upper bend, arc 300–400 | At arc 300 the road is **206.4** and the +180 bank is **258.1**. At arc 400 the road is **229.7** and the +180 bank is **282.1**. | This shoulder has more natural relief, but the bank and the road both climb quickly. The road leaves the AridBasin box shortly after this bend. |
| Selected basin below PassFoot arc 146 | Road **171.51**, first turn ground **166.03**, second turn **157.70**, LastBend ground **157.35**, gate ground **149.82**. Court survey columns at local x = -12, 0, +12 read about **147–154**. Centre under the hall is about **158–159** and under the crypt about **157–159**. | The spur descends **14.71** studs to a retained deck at **157.80**. The rooms and crypt sit above current grade on foundations. The upper rock is built from blockout pieces. |

The broad survey used 50-stud grid spacing around the old pad and 50–100-stud arc intervals with nine offsets on each road. The selected basin was checked on a 12-stud local grid and at the five approach vertices. The northern rock tail continues past the AridBasin box's z = -4200 edge. The approach, court and interior are on the basin side of that edge.

## Overhead plan

[Overhead plan from the layout and a 7-stud terrain grid](../captures/blockout/canyon_tomb_overhead.png)

The player leaves PassFoot road and turns toward the low basin. From across the basin, the detached rock shoulder masks the doorway and leaves the guardian heads in view. Beyond the shoulder the spur turns into the ruined gate. The retained court leads straight to the stairs and recess. The north and south cliff wings curve behind the facade and end in wedges that overlap the surrounding ground. Behind the facade, the crypt runs off the south half of the hall, with a side outlet onto the rear canyon shelf.

## Dimensions

Dimensions are in studs. Room and court dimensions list width by depth, followed by clear height where applicable.

| Element | Blockout dimensions |
| --- | --- |
| Cliff and flanks | **632.28** along the 15-knot wall centreline. Highest crest **Y 280.56**, about **50.56** above the **Y 230** frontage crown. Maximum sampled relief **123.65**. |
| Carved frontage | **132** wide, **65.2** from landing to crown. Six edge niches, each roughly **2.6 × 4** in opening and **2.8** deep, with damaged frieze blocks above. |
| Guardians | Two reliefs, each approximately **20.5 × 46** above a **21 × 11** plinth footprint. The deepest projection from the carved wing's face is **13.5**. |
| Piers and portico | Piers **9 × 20**, rising **59.2** above the landing. Recess is **20** deep with about **37** between piers at the front and a roof **50.2** above the landing. |
| Door | **11** wide × **12** clear height, with threshold at **Y 164.80**. |
| Processional approach | **159.03** along four descending segments, **11** wide. Top falls from **Y 172.51** to **Y 157.80**. |
| Outer gate and court | Gate has a **26**-stud gap between its two **8**-stud piers. The deck is **46 × 50** at **Y 157.80**. Approach and court together measure **209.03** along the route. |
| Portico stair | **38** wide, **24** run, **8** treads at **3**, **0.875** riser. Salt wedges cover the edges of the lowest steps. |
| Vestibule | **16 × 15 × 15** clear, floor at **Y 164.80**. |
| Burial hall | **38 × 30 × 20** clear, floor at **Y 164.80**, with two rows of three piers. |
| Crypt stairs | **12** wide, **10** run, **4** treads at **2.5**, **1.05** riser down. |
| Crypt and exit | Crypt **18 × 18 × 11** clear, floor at **Y 160.60**. Side opening **12** along the wall, sill **22 × 10**, exterior ledge **26 × 9**. |
| Cameras and figures | Four camera pairs below. Each camera has a foreground **2 × 5.5 × 1.2** block figure. A fifth figure sits on the threshold for a direct door-height comparison. |

## Camera review

Eye and Aim are world X, Y, Z. The server chunk exposes them as Vector3 workspace attributes named `TombCam_<Name>_Eye` and `TombCam_<Name>_Aim`.

| Camera | Eye | Aim | What to judge with the figure |
| --- | --- | --- | --- |
| OppositeRim | (-8850.00, 168.11, -3997.00) | (-9072.85, 197.00, -4110.53) | Both guardian silhouettes above the shoulder, the door hidden, and rock visible beyond both reliefs. |
| LastBend | (-8950.00, 166.20, -4082.00) | (-9079.63, 179.00, -4114.77) | The path turns through the ruined gate and opens the sightline to the door. Check the court width, approach framing, and flank continuity. |
| StairFoot | (-9037.23, 164.00, -4078.84) | (-9074.33, 182.00, -4113.82) | The stair width, buried shoulder steps, pier mass and recess depth. |
| Portico | (-9073.80, 171.00, -4095.80) | (-9085.25, 170.80, -4117.10) | The doorway against the threshold figure and the first view inside the vestibule. |

After running the server chunk, set the camera in the Play client's command bar. Change the name for each shot.

~~~luau
local name = "OppositeRim"
local camera = workspace.CurrentCamera
camera.CameraType = Enum.CameraType.Scriptable
camera.CFrame = CFrame.lookAt(
    workspace:GetAttribute("TombCam_" .. name .. "_Eye"),
    workspace:GetAttribute("TombCam_" .. name .. "_Aim")
)
~~~

## Interior route

1. Enter the broken gate and cross the retained court. Ascend the eight broad steps and cross the 20-stud-deep portico to the door.
2. Walk through the 11-by-12 doorway into the shadowed vestibule. Follow its straight axis into the pillared hall, with three bays per side.
3. At the hall rear, take the opening offset to the south, beside the blind bay. Four steps descend 4.2 studs into the crypt.
4. Find the broken lid and the discovery socket exposed by the crack. The socket marks the end of the route for scale review.
5. Turn through the crypt's south wall opening and cross the sill to the outside canyon ledge. The ledge connects into the adjacent rear shelf. The onward route on natural ground needs a Studio walk.

The north and south walls, hall piers, rear returns, ceilings and sarcophagus form the room volumes visually. The prototype gives collision to walkable surfaces only, so no interior wall or pier physically blocks movement. The final collision pass should make the continuous side walls and rear returns solid and preserve the doorway, crypt-stair opening and side exit.

## Terrain proposal for approval

The grey-box uses current terrain. At the final-art cutover, retire the old circular pad and grade the retained court footprint. The facing cliff can be built from meshes, with the two terminal segments buried in the natural slopes. Keep the current corridor heights around the road tie and leave the interior underfloor grade available for access testing.

Exact proposed TerrainDef change, in text only. Remove the old Pad.Tomb entry and add this sibling field to TerrainDef:

~~~luau
CanyonTombCourt = {
    X = -9072, Z = -4110, Yaw = -122,
    UMin = -23, UMax = 23,
    VMin = -82, VMax = -32,
    Y = 156.6, Blend = 10,
},
~~~

Use the same local axes as the blockout. At final placement, remove the old CanyonTomb pad item from the sword/tomb pad loop and retire the four win-124 hero placements that depend on Pad.Tomb in the same change. Apply CanyonTombCourt in sampleAt as a weight of 1 inside the surveyed rectangle, falling to 0 over the 10 studs outside its perimeter using the existing smooth() function. Skip the grade wherever the existing road, node or feature-pad influence is active. Y 156.6 leaves 1.2 studs of deck above the proposed grade. The old pad removal, grading hook and any dressing replacement require separate implementation after site approval.

## Blender pieces for final art

Author each named piece as a modular assembly. Split exports at bedding planes, masonry joints or room corners. Use **2048 × 2048 texture maps** and keep each upload sub-mesh **under 18,000 triangles**. Split authored geometry at the stated seams if a piece exceeds the limit. Do not decimate.

| Assembly | Target size | Upload splits |
| --- | --- | --- |
| Sandstone escarpment | **632** along wall, up to **124** above ground | 14 wall spans along the survey. Split each full-height span into bed, shelf and crown at bedding planes. Export terminal ties, gully spurs and fallen slabs individually. |
| Carved frontage | **132** wide × **65** above landing, **20**-deep recess | North wing, south wing, both piers, upper crown, recess roof, rear door surround and lintel. Cut each wing at the niche bay and keep the damaged frieze separate. |
| Guardian reliefs | Two at **20.5 × 46**, plinths **21 × 11** | One plinth per figure. Separate head/shoulders and lower relief at a sculpted garment joint. Continue back into the wing at the bedding seam. |
| Approach, court and gate | **159 × 11** spur, **46 × 50** deck, **26**-wide gate opening | Four graded spur runs, deck in three bays, retaining walls in three spans per side, separate gate piers and broken lintel ends. Export bank deposits as separate footprint pieces. |
| Portico and crypt stairs | **38 × 24** and **12 × 10** flights | Split the wide flight at tread four and export each flight's cheek stones separately. Keep clear tread geometry continuous across the stair split. |
| Vestibule and hall | **16 × 15 × 15** and **38 × 30 × 20** | Separate floors, side walls, roofs and rear returns. Separate columns at each bay, with a ceiling seam between column rows. |
| Crypt, rear shelf and discovery | **18 × 18 × 11** room, **22 × 10** sill, **26 × 9** ledge | Floor, wall sections, ceiling and ledge. Separate the sarcophagus body, each lid half and discovery-socket insert. |

## Look notes for final art

Use sun-bleached exposed edges, darker iron-stained layers, and cool shadow in the cut. Place salt only in hollows and against masonry. The blockout uses grey values to distinguish the volumes.

## Questions for the creator

- Does the 632-stud wall carry the tomb around the bend at the right scale from both flanks, including the north tail beyond the region box?
- Is the delay between seeing the guardian heads and seeing the door long enough from the rim and the road?
- Does the retained court want an empty ceremonial centre or an obstacle near a side wall?
- Should the cracked sarcophagus reveal a discovery, or should the encounter take place first in the burial hall?
- Should the ledge become a one-way shortcut after the crypt, or stay open from the canyon?

## Verification

- Local Luau checks passed for dimensions, terrain support, stair geometry, graph connectivity and sampled sightlines. The support check permits a lintel or ceiling above grade when its supports reach terrain. It samples the part envelopes, including pitched blocks. The largest supported height above terrain was **62.54** studs and the deepest non-cliff burial was **12.28** studs. The route reaches all **37** walkable surfaces and the closest sampled approach clearance is **0.15** studs. Roblox's terrain voxels may change that join.
- The generated server chunk compiled with the local Luau compiler. The two existing local regressions also passed, with **125** terrain checks and **19,905** dressing checks. The full verifier's final build stage opens a temporary .rbxlx as XML, so the verifier was skipped under the place-file restriction.
- Studio integration, the four compositions, single-client walking and collision, multiplayer streaming, and device profiling are unverified. The sightline test uses terrain heights and block envelopes. Check the actual camera composition with the four foreground figures and check overlap with live dressing.
- Preview in a server-side Studio Play session using the generated chunk. It builds the Blockout_CanyonTomb folder for that session and returns the envelope. Inspect both flanks from the road and walk the shortcut from the crypt. The separate existing Canyon Tomb remains in the live dressing during the preview.

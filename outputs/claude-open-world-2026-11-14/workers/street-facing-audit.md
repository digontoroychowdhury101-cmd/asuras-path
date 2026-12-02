# Street facings audit: Bazaar (Qasr Melh) and Amberfall village and market

Method: read `BiomeDressing.luau` (yaw math, `series`, `edge`, build) and the rows at lines 774-803 and 850-904. Read each piece's generator front in `tools/blender/overworld/saltreach_bazaar.py` and `amberfall_ravine.py`. Read each sub `center` in `SaltreachKitRegistry.luau` and `AmberfallKitRegistry.luau`. Bazaar pivots are computed from the road polyline in `work/vesperhold-claude/qasr-courts/all-roads.tsv` (891.1 studs). Amberfall pivots are not computed, because no text export holds that road. Nothing was run in Studio.

## Short answer

The `YawAdd` street pieces face the road with their authored front on local +Z, and the authored front sits on -Y (local -Z after import). So the front faces away. Each of these pieces needs `ImportYaw = 180`. The Play check confirms it before any change.

## How YawAdd sets the facing

- `BiomeDressing.luau:1610` sets the piece's position to `x = px - tz*Off`, `z = pz + tx*Off`. A row with positive `Off` sits on the road's `(-tz, tx)` side.
- `BiomeDressing.luau:1611` sets `yaw = atan2(tx, tz) + YawAdd`. Roblox yaw `θ` turns local +Z to `(sin θ, cos θ)`. With `YawAdd = 0`, local +Z runs along the road.
- `YawAdd = +90` with `Off > 0`: local +Z = `(tz, -tx)`, which is the direction from the piece to the road. Local +Z faces the road.
- `YawAdd = -90` with `Off < 0`: local +Z = `(-tz, tx)`, again toward the road.
- So `LookVector` (local -Z) faces away from the road. This holds for every front-bearing row. Two rows miss by a little: `Bazaar_Camp_Tent3` (+70, Off +38) misses by 20 degrees, and `Bazaar_Camp_Goods2` (-100, Off -19) by 10.
- `BiomeDressing.luau:1641` adds `ImportYaw[name]` to the yaw of every hero row, so a 180 entry applies to these series rows.
- Gates and the Village gate have no `YawAdd`. Their yaw is the road tangent, so the passage runs along the road and the spanning posts run across it. That is correct and needs no change.
- `BiomeDressing.luau:774` and `:850` say these fronts are "+Z". The generator says -Y. Those comments are wrong, and should be corrected with the fix.

## Table

Verdict key: "faces away" = front on local -Z, pointing away from the road now. "unclear" = no decisive front. "on road" = gate or spanning piece, correct as is.

| Piece | Rows (series or edge) | Generator front | Registry evidence | Verdict | ImportYaw |
|---|---|---|---|---|---|
| Bazaar_House_A | Bazaar_FrontA_N, _FrontA_S, _WestA_N, _WestA_S | `saltreach_bazaar.py:551` `yf = -D/2 - d/2`; `:572` door at `-D/2 + 0.1` | `SaltreachKitRegistry.luau:30` Brass z -7.69; `:33` Glow z -8.2 | faces away | 180 |
| Bazaar_House_B | Bazaar_FrontB_N, _FrontB_S, _WestB_N, _WestB_S, _BackB_N, _BackB_S | `:660` `yf`; `:670` porch door at `-D/2 + 3.2` | `:39` Brass z -2.13; `:40` Glow z -5.3 | faces away | 180 |
| Bazaar_Tower_House | Bazaar_FrontT_N, _FrontT_S, _WestT_N, _WestT_S, _BackT_N, _BackT_S | `:734` `yf`; `:768` awning at `yf - 2.5`; `:769` shop door at `-D/2 + 0.25` | `:95` Cloth z -5.08 | faces away | 180 |
| Bazaar_Stall_Spice | Bazaar_Spice_N, _Spice_S, _Spice_WN, _Spice_WS | `:793` front posts at `sy < 0` take the low height `zf`; `:802` "open sacks at the front"; `:808` awning from `-D/2 - 1.6`, low at the front | `:81` Rope z -2.46 (chillies on the front beam); `:82` Sacks z -3.64; `:78` Clay z +3.52 (back-shelf jars) | faces away | 180 |
| Bazaar_Stall_Rugs | Bazaar_Rugs_N, Bazaar_Rugs_WS | `:863` awning from `-D/2 - 1.4`; `:864` rug rail at `+D/2` (back) | `:72` Rope z -2.52; Rugs centroid -0.26 (mixed) | faces away | 180 |
| Bazaar_Stall_Pottery | Bazaar_Pots_N, _Pots_S, _Pots_WN | `:894-895` "three brass lanterns off the front beam"; `:900` awning from `-D/2 - 1.5`; `:902` shelves at `+D/2` (back) | `:64` Brass z -2.86; `:67` Glow z -2.86 | faces away | 180 |
| Bazaar_Arcade | Bazaar_ArcadeA, Bazaar_ArcadeB, Bazaar_ArcadeC (edges) | `:937` arch bays on the `-D/2` face; `:954` shops behind at `+D/2` | `:7` Goods z +2.94 (shop goods, back); `:10` Stone z -1.05 (mixed) | faces away | 180 |
| Bazaar_Goods_Pile | Bazaar_PlazaGoods, Bazaar_Camp_Goods1, Bazaar_Camp_Goods2 (edges) | `:1229-1230` amphorae at `+Y` (back); `:1237` crates at y -1.4..-1.0 (front); `:1242-1246` goods and rugs at y -1.5..-2.6 (front) | `:24` Goods z -1.85; `:25` Rugs z -1.86; `:23` Clay z +1.03 (back) | faces away | 180 |
| Bazaar_Tent | Bazaar_Camp_Tent1, Bazaar_Camp_Tent2, Bazaar_Camp_Tent3 (edges) | `:1177-1179` "back and side walls", `:1194` back wall at `+D/2`; `:1198` striped valance at `-D/2`, the open front | `:87` Clay z +2.97 (jars, back); `:88` Cloth z +1.64 (back-heavy; valance not separated) | faces away | 180 |
| Bazaar_Well | Bazaar_Well (edge) | `:1066` bucket rope and bucket at y -0.7 (front); `:1067` lead rope at y +0.7 | `:109` Rope z +0.8 (lead rope side) | unclear | none (Play look) |
| Bazaar_Gate | Bazaar_GateEast, Bazaar_GateWest (edges, Road) | `:971` arch passes through Y; `:1011` banners on the `-D/2` face | `SaltreachKitRegistry.luau:15` Cloth z -6.47 (banners at -Z) | on road (correct) | none |
| Amber_House_A | Village_HouseA_N, _HouseA_S, _BackRow_S; Market_House_N | `amberfall_ravine.py:500` door-front wall and head at `-D/2`; `:509` noren at `-D/2 - 0.75`; `:539-541` lanterns at `-D/2 - 0.9` | `AmberfallKitRegistry.luau:148` Cloth z -5.75; `:149` Glow z -5.9 | faces away | 180 |
| Amber_House_B | Village_HouseB_N, _HouseB_S, _BackRow_N; Market_House_S | same `house()` (`:495`) | `:156` Cloth z -4.75; `:157` Glow z -4.9 | faces away | 180 |
| Amber_TeaHouse | Village_TeaHouse, Market_TeaHouse (edges) | `:562` entry steps at `-D/2 - 3.4`; `:593` lantern row under the eave at `-D/2 - 1.4`; `:596` banners at `-D/2 - 0.9` | `:325` Cloth z -8.9; `:326` Glow z -9.4 | faces away | 180 |
| Amber_Market_Stall | Village_Stall_N, Market_Stall_S | `:616` counter at `-D/2 + 1.2`; `:620-624` awning sloping down to the front; `:636-640` gourds on the front beam at `-D/2 + 0.2` | `:222` Rope z -2.79 | faces away | 180 |
| Amber_Market_Stall_Wide | Village_Stall_S, Market_Stall_N | same `market_stall(wide=True)` | `:228` Rope z -3.29 | faces away | 180 |
| Amber_Well | Village_Well, Market_Well (edges) | `:717` rope at x 0.4 (symmetric); `:718` bucket on the rim at (1.4, 1.4), the +Y side | `:342` Rope z -0.01; `:344` Timber z +0.85 (bucket leans +Z) | unclear | none (Play look) |
| Amber_Bell_Cluster | Village_Bells (edge) | `:646-663` bells hang across X at y 0, symmetric in Y | `:36` Cloth z +0.01 | no front | none |
| Amber_Village_Gate | Village_GateEast, Village_GateWest, Market_Gate (edges, Road) | `:725-742` posts span X; `:737` name board and `:742` banners on the -Y face | `:335` Cloth z -0.9 | on road (correct) | none |

Not covered: `Bazaar_Lanterns` (Road, no `YawAdd`) and the palms. Neither takes a `YawAdd`.

## Expected in Play before the fix

- Every piece in the "faces away" rows reads "faces away", with an angle near 180. `Bazaar_Camp_Tent3` reads near 160 and `Bazaar_Camp_Goods2` near 170.
- The two gates and the Village gate read "on road".
- Wells and the bell cluster are read for the record. Their verdict does not decide the fix.

## Play looks

Bazaar pivots are computed (X, Z). Amberfall pivots are not. Use the row id; the script prints the position. Each row must be built, so pick another row if it is missing.

| Piece | Row id | Expected (X, Z) | What the camera should see |
|---|---|---|---|
| Bazaar_House_A | Bazaar_FrontA_N_001 | (-8825.9, -3280.7) | Now: plaster back wall and roof terrace face the street, no arched door. After: arched door, brass lantern bracket and cloth face the street |
| Bazaar_House_B | Bazaar_FrontB_S_001 | (-8774.3, -3252.1) | Now: dome and wind-catcher face the street. After: tiled portal and porch arch face the street |
| Bazaar_Tower_House | Bazaar_FrontT_N_001 | (-8850.6, -3228.6) | Now: back of the tower and cupola to the street. After: shop arch, curtain and balcony to the street |
| Bazaar_Stall_Spice | Bazaar_Spice_N_001 | (-8820.4, -3261.7) | Now: back shelf of jars and back posts to the street. After: spice trays, open sacks and chillies face it |
| Bazaar_Stall_Rugs | Bazaar_Rugs_N_001 | (-8839.8, -3223.4) | Now: rug rail on the far side. After: awning and front stall face the street |
| Bazaar_Stall_Pottery | Bazaar_Pots_S_001 | (-8801.7, -3228.0) | Now: stepped shelves nearest the street. After: brass lanterns and front shelf face it |
| Bazaar_Arcade | Bazaar_ArcadeA | (-8835.5, -3128.9) | Now: shop goods and back wall face the street. After: the three pointed bays face it |
| Bazaar_Goods_Pile | Bazaar_PlazaGoods | (-8854.0, -3124.1) | Now: amphorae and sacks face the street. After: crates, rugs and goods face it |
| Bazaar_Tent | Bazaar_Camp_Tent1 | (-8791.2, -3343.7) | Now: the closed back wall faces the street. After: the open front faces it |
| Bazaar_Well (unclear) | Bazaar_Well | (-8891.0, -3139.8) | Bucket and rope side. The bucket is on -Y (`:1066-1068`). Keep the fix only if the bucket faces away |
| Amber_House_A | Village_HouseA_N_001 | not computed | Now: the back of the house faces the road. After: the door and lanterns face it |
| Amber_House_B | Village_HouseB_N_001 | not computed | As Amber_House_A, one storey (`amberfall_ravine.py:495`, two=False) |
| Amber_TeaHouse | Village_TeaHouse | not computed | Now: the back of the tea house faces the road. After: the steps and banners face it |
| Amber_Market_Stall | Village_Stall_N_001 | not computed | Now: the back shelf faces the road. After: the counter, awning and gourds face it |
| Amber_Well (unclear) | Village_Well | not computed | Bucket and windlass side, as Bazaar_Well |

## Ready-to-paste Luau (do not apply until the Play look is done)

Same shape as the existing loop at `BiomeDressing.luau:31-40`. Add these pieces to that loop, or a new loop next to it.

```luau
-- YawAdd street pieces whose authored front is Blender -Y (Roblox -Z). Confirm in Play first (see the audit).
for _, piece in {
	"Amber_House_A", "Amber_House_B", "Amber_TeaHouse", "Amber_Market_Stall", "Amber_Market_Stall_Wide",
	"Bazaar_House_A", "Bazaar_House_B", "Bazaar_Tower_House", "Bazaar_Stall_Spice", "Bazaar_Stall_Rugs",
	"Bazaar_Stall_Pottery", "Bazaar_Arcade", "Bazaar_Goods_Pile", "Bazaar_Tent",
} do
	BiomeDressing.ImportYaw[piece] = 180
end
-- unclear, decide in Play: "Amber_Well", "Bazaar_Well"
```

## Notes

- Footprint: a 180 turn is about the pivot. `Bazaar_House_A` has its outside stair on +X (`saltreach_bazaar.py:607-608`), so after the turn it sits on -X. The `AvoidRoad` margins (9-22 studs) were set for the old footprint. Re-check the margins in Play.
- The registry files are generated (`tools/assets/kit_registry.py`, header line 1). Do not edit them by hand. The evidence stands as read.
- The script (`work/win-132/playcheck_facings_server.luau`) reads only, unless `GOTO` is set. It prints built rows only. Rows outside the player's streamed cells do not appear.
- The Bazaar pivots come from a sampled road export (`all-roads.tsv`). If the live `Overworld` road differs, trust the script's own printed positions.

## Outcome (win-133)

- Play look, 2 Dec (single client, a8c363b): every front-bearing piece on the three streets faced away from its road. The Bazaar well's bucket faced away too, so it turns with them. Both Amberfall wells already face the road and keep their yaw, as does the bell cluster.
- Applied in a31b8e0: `BiomeDressing.ImportYaw` turns the 14 pieces above and `Bazaar_Well` by 180. `test_biome_dressing` checks all 120 street fronts against their road within 60 degrees; all 120 failed before the change.
- Footprint: the model turns about its bounding-box foot centre, so the box and the road margins hold. The Bazaar house stair moves to the other end of its box, along the street.
- Play after the fix, 2 Dec (single client, Studio scripts synced to a31b8e0): all 120 fronts stand from their meshes and face their road within 60 degrees (Market 10, Village 56, Bazaar 54). Each built yaw equals its plan yaw. Seen from the road, the Market and Village house doors and balconies, the stall counters and awnings, the Bazaar arcade's arches and the tiled house's doorway open onto the street.
- Seen in passing: foes stand close to the Village street. A character left idle on the road there was killed by an Oath-Bound Monk 29 studs away and an Unrelieved Guard 43 studs away.
- Not checked: two players.

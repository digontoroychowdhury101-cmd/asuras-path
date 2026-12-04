# win-134 Play checks: win-133 and the Ashen climb (3 December 2026)

Studio 011ee850 on the Development place. Studio's BiomeDressing and BiomeDressingService were synced to 910a602 by hash-guarded patches, which brought in the Ashen climb. Every other mapped script already matched HEAD, apart from seven boss scripts. Those belong to the Bellwood session's 017712b, which this check doesn't touch.

## Single client (Play, 3 December)

| Item | Result |
|---|---|
| Ashen climb | **Pass.** 36 pieces within reach of the chasm, all built from their meshes. The three anchors sit 1.9 to 8.6 studs into the voxel ground with the ring clear. Rock A hangs 31.1 studs above the ground and Rock B 35.4. From the road and from the east, the four chains read as one run from stub to ring. |
| Bellwood with the server | **Pass.** The landmark queue starts 45.6 s after the overworld. The temple stands 68.0 s and is carved 85.0 s after its own start. |
| Amberfall roar | **Pass.** WaterfallRoar plays at volume 0.38 on `SoundService.Ambience`, with a maximum distance of 300. |
| Sword Neon inlay | **Pass.** At 23:21 world time, with lantern level 1.00 after the title and character creation, `Saltreach_Colossal_Sword__Sword_EdgeGlow` is Neon in (92, 150, 230). Before the title was passed it stayed Metal, because the clock and lanterns only run once the player is in the world. |
| P3 nave | **Pass.** P3NaveFront, P3NaveArcadeN and P3NaveArcadeS stand from their meshes, each with its foot at Y 930.0 on `PinnacleP3`. |
| White Pass ground lift | **Pass.** 81 voxel samples every 5 studs along the S5 to M1 road. The Snowfields to MountainAscent border drops 5.7 studs over 32 (offline audit: 5.2 over 30). The voxels sit within 2.6 studs of `heightAt`. The largest single sample step is 2.9 studs, which is the 4-stud voxel grid. The road runs from Y 901 to Y 803. |
| Street fronts | **Pass.** A walk along all three street roads built 174 Market, Village and Bazaar pieces, all with meshes. **120 face their road within 60°**, and 13 stand on the road (gates, lantern lines). 38 are side-on by design: 17 lantern strings, 7 banner poles, 10 Bazaar town walls and 4 palms. Three face away: the two Amberfall wells and the bell cluster, which win-133 kept at their yaw so the buckets and ropes face the road. |

## Two players (local server with two clients, 3 December)

The run used `StudioTestService:ExecuteMultiplayerTestAsync(2, {})` with an in-memory harness, now kept in `tools/qa/LandmarkMultiClient.server.luau` and `.client.luau`. The harness was removed before the save. The two clients stayed on the title screen. The server placed their characters on paired stations, held them there, then swapped them, so each station was read by each client while the other client kept a distant region loaded. The world clock was set to 22:00.

The overworld guard sends a body standing over unwritten ground back to an altar. On the first try it sent both players back, so that run was stopped. The harness now marks a stationed player as `Respawning` for the round, which the guard skips, and the ground gets written under them.

**Run 1** (six rounds, 32 s at each station):

| Item | Client 1 | Client 2 |
|---|---|---|
| Bellwood with the server | Server: the landmark queue starts at 41.7 s. Bellwood stands at 109.8 s and is carved at 178.6 s (single client: 68.0 and 85.0). AmberfallBridge stands at 112.0 s, AmberfallMonastery at 127.4 s and SaltPalace at 124.9 s. | (one server) |
| Amberfall roar | **Pass.** Volume 0.38, `SoundService.Ambience`, playing, 300 maximum distance, 58.5 studs from the source | **Pass**, identical |
| P3 nave | **Pass.** All three stand with their foot at Y 930.0, one mesh each | **Pass**, identical |
| Sword Neon inlay | **Not read.** The inlay had not streamed to this client yet: the server had built 53 pieces near the sword, against 135 in the next round. | **Pass.** Metal by day, Neon (92, 150, 230) at lantern 1, still Neon at 0.3 (hysteresis), Metal again at 0. The Ambience module was driven directly, because the clients stayed on the title screen. |
| White Pass ground lift | **Pass.** Border drop 5.7 studs, 80 samples, no misses, within 2.5 studs of `heightAt` | **Pass**, identical |
| Street fronts (road midpoint, 700 studs) | **Pass.** 43 built; 31 face the road and 11 are side-on lamps, poles and walls | **Pass**, identical |
| Ashen climb | **Not read.** After 32 s the server had built no piece within 400 studs of the chasm. A cell builds only once every terrain tile under it is written. | **Not read**, same |

**Run 2** (chasm and sword only, 75 s at each station; Bellwood stood at 110.8 s and was carved at 156.5 s):

| Item | Client 1 | Client 2 |
|---|---|---|
| Ashen climb | **Not read.** This client was first to reach the chasm, and BiomeDressing only starts planning MountainAscent when a player comes near (about 50 s to build the 35 chasm pieces) | **Pass.** All 30 chain tiles, the three anchors and both rocks, every piece with its meshes |
| Sword Neon inlay | **Pass.** Metal, then Neon (92, 150, 230), held at 0.3, then Metal | **Not read.** This client was first to reach the sword (tagged 0 after 75 s, while the server had 134 pieces near) |

**Two-player verdict.**
- **Pass on both clients:** the roar, the P3 nave, the White Pass lift and the street fronts.
- **Pass across the two runs:** the Neon inlay, on each client.
- **Pass on one client:** the Ashen chasm, on client 2. Client 1 reached it before its region had planned.
- **Bellwood:** with two clients it stands about 41 s later than with one (110 s against 68 s).

In both runs, the first client at a newly visited site arrived before the site had built. The second client found it complete. This is the region planning and build delay, not a fault in what reaches the clients. Every piece that had built was identical on both clients.

Saved to Development v229 (never published), after removing the harness. StylAnimator was not present.

## Monastery rim road (single client, Play, 3 December)

Studio's Overworld and BiomeDressing were patched to the working copy, with the rim road to the Cliff Monastery gate (`amberfall-ravine-plan.md` §9). That patch is unsaved: v229 is still the save.

- **First route.** A straight edge from G4 to the gate. The walk stalled at its third leg, against `ChainLift_StationA` and its platform, which stand on that line.
- **Second route.** The road now goes through `G5_MonasteryRoad`, south-west of the station.
  - The character was held anchored at G4 until the terrain was written under all 23 path points. The station, both pylons and the road dressing had built (89 pieces within 500 studs).
  - Then it walked 50 `Humanoid:MoveTo` legs of 15 studs or less.
  - **Pass to the gate:** all 40 road legs reached, with no misses.
- **Gate to hall: not a route yet.** The test line ran straight down from the gate (Y 313.7) to the hall landing. Behind the gate's planks, the terrain rises to Y 320–321, and the walker fell four times on that line. It reached the hall floor (Y 261) on the last legs. The kit's stair does not follow that line, so the walk from gate to hall is still open.

Saved to Development v231 with the monastery rim road scripts (never published). StylAnimator was not present.

## Stair, cistern and rust (single client, Play, 3 December, second pass)

- **Gate to hall: pass.** The walk followed the kit's own stair (22 points from kit data, `amberfall-ravine-plan.md` §9), not the straight line. It reached 56 of 58 legs with no falls, from the gate (Y 313.7) to the hall front (Y 258). The step between treads 5 and 6 (a 3-stud gap, the floor 1.5 to 2 lower) was crossed without a jump.
- **Qasr cistern: pass.** The court collision is PreciseConvexDecomposition, with no lid over the pool (floor 1 stud over the foot throughout). The walk went down the stair, across the pool, up the far lip with one jump (2.9 studs) and out under the well pavilion.
- **Ashen rust.** The umber ColorMap (image 118828993741147) is in use as an `AsuraForestFinish` SurfaceAppearance on all nine iron subs: chain tiles, anchors, rock bands and stubs, landing cramps, brazier and shelter hardware. In Play the iron reads dark red-brown, not orange.
- **Grotto landing.** The ground under the grotto entrance is at Y -104, on a steep wall. A lift down needs a level seat for its lower station first.

Saved to Development v234 (never published). StylAnimator was not present.

## Grotto lift (single client, Play, 3 December)

- **Pass: the ride.** The real prompt on the rim station sets the rider on the seat at Y -60, beside the lower station. The rider walked onto the grotto landing.
- **Fixed: riders landed inside the station.** Before the fix, a rider was dropped inside the station hero's plinth and could not move. The ChainLift had the same fault. Riders now step off 15 studs to the side, on the ground. A ChainLift ride from the Overlook now sets the rider on open ground at station A.
- **Fails, older than the lift: into the grotto.** The walk stops at x -5866, against the wall's terrain curtain. Nothing carves the Carved interiors (§11 of `amberfall-ravine-plan.md`).

Saved to Development v240 (never published). StylAnimator was not present.

## Grotto carve (single client, Play, 3 December)

- **Pass: into the grotto.** The terrain has the rock tube and the Air passage: floor -64 to -60, open -60 to -46, roof above. The walk goes from the landing through the mouth to x -5811 and back.
- **Fixed: roof slabs on the ledge.** Two of the grotto's roof slabs stood on the ledge at Y 10. Fixed-floor interior pieces now use their own Y, and all four slabs are at -46 to -43.

Saved to Development v243 (never published). StylAnimator was not present.

## Amber Cave carve and falls lift (single client, Play, 3 December)

- **Pass: through the Amber Cave.** The walk went from the Ravine mouth down to the 250 floor and out at the Gully mouth, 48 of 48 legs with no rescues. All 42 pieces are inside the cave.
- **Fixed in Play.** Four faults turned up and were fixed:
  - the portal's dark slab walled off the carved mouths;
  - the fall guard rescued walkers from the floor under the ridge;
  - a stair flight stuck up about 4 at the mouth;
  - the braziers sat in the rounded rock. They now find the floor with a short ray from inside the cave, and all six stand on it.
- **Pass: falls lift.**
  - Down ride: lands on the lower ledge at Y 50.9.
  - Up ride: lands on the west rim at 335.4.
  - Ledge walk: 38 of 38 legs.
  - Rim lane back to the monastery road: 52 of 53 legs. The miss is the head node inside the station.

Saved to Development v251 (never published). StylAnimator was not present.

## Dwelling stair (single client, Play, 3 December)

- **Pass: terrace to rim gate.** 21 of 21 legs, no stalls, with all 8 gentle flights standing.
- **Pass: rim to terrace.** 20 of 20 legs. The root part was never more than 3.5 above the surface.
- **Fixed in Play.**
  - Uploaded stair meshes climb toward +Z, against every placement's -Z. The service now turns a Steps piece's real mesh a half turn.
  - The ShelfWest blockout slab crossed the stair 8 studs proud. It is now cut open there (`Cut = { 0.35, 0.5 }`).
- **Not checked.** A camera look at the flights; the Play client stayed on the title screen.
- **Studio.** Studio dropped the Development place mid-session and was reopened. Team Create had kept the script edits.

Saved to Development v257 (never published). StylAnimator was not present.

## Cliff dwellings (single client, Play, 4 December)

- **Pass: placement.** Both dwellings stream in with their real meshes (7 and 9 MeshParts), facing east. Their back rock is in the wall.
- **Tuned in Play.** At the first Sinks, terrain stood 0.3 (A) and 0.8 (B) above the doorstep at the door. Sink is now 3.1 and 2.7, and the stills show a clean doorstep.
- **Pass: terrace walk.** From the stair foot north past both fronts and back: 13 of 13 legs, no rescues.
- **Pass: doorsteps.** Both can be climbed and stepped back off. The walker stands on the Stone sub-mesh.
- **Stills.** Taken with the title GUI hidden and the camera held by a late `BindToRenderStep`. That is how to get a world look while the Play client sits on the title screen.
- **Not checked.** Multiplayer, and the lanterns at night.

Saved to Development v294 (never published). StylAnimator was not present.

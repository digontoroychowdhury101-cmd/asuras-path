# Underhall single-client check (9 Dec 2026, 04:00 to 04:08)

This was a Play check of the Titan's Underhall on the Development place, synced to HEAD 72d6cd4b (16 scripts were stale before the sync and 0 after). It was saved to Roblox as version 535, not published. It covers item 9 of `outputs/boss-integration-2026-12-03/titan-underhall/PLACEMENT_AUDIT.md`, single client only.

| Check | Result |
|---|---|
| Build | `Map_Overworld.TitanUnderhall` stands with 357 instances: shell walls, haunches and ceiling with roots, 11 pillars (7 standing, 3 snapped, 1 fallen), the dais with its treads and seat, the sealing pillar, and the sinkhole lip. |
| Floor | Slate terrain at Y 153.8 to 154.0 at five points across the hall. |
| Fall guard | The player stood at root Y 157.8 for 12 s with no rescue teleport, and was never moved during the whole walk. Audit finding B2 is fixed. |
| Walls | Walking at the four walls stops at x -131.4, z +126.0 and z -125.7. On the east side the walk stops at x 100, against the standing pillar's plinth at x 100.5. |
| Dais | The player climbs from the floor up the three treads to 7 over the floor, walks down off the north edge, and crosses from west to east. Going south from the top is blocked by the invisible `Seat` collider (z 75.7 to 82.7, 3.2 tall), the Titan's resting place. |
| Carve time | Not logged. The hall was standing when checked, about 2 minutes into Play. |
| Look | **Fails readability.** There are no lights in the Underhall model. With the gameplay camera the hall renders almost fully black (`uh_gameplay_cam_dark.jpg`). A scripted wide view (`uh_hall_scripted_cam.jpg`) shows a heavy green cast and flat pieces. |

The two-player half is still owed.

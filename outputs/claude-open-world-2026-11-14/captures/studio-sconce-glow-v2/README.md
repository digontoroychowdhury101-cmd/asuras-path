# Underhall sconces and Ossuary porch glow, second pass (Studio single client, 10 Dec 2026, 20:15 to 20:26)

The stills for d3a9d361. The sconce lanterns are 5 studs, 3 studs in from the hall's bound; each light is 8 studs in at range 44,
brightness 1.5. The porch glow is GLOW_STUDS 10, GLOW_PX 12 (was 7, 8). The Development place already matched mainline c094cb29
for UnderhallLights, SliceDressingService and EnvironmentProfiles (byte lengths equal), so nothing was patched. This was Play
memory only: nothing was saved and Edit was untouched. HUD hidden, FOV 70. The first pass is in ../studio-uh-glow.

The viewport was 1274x623 this time against 1914x812 on the first pass (Studio's panels changed), so frames from the two passes
match in camera and vertical field of view but not in pixels. Each "before" hides the new instances on this client only: the
UnderhallLights folder, or the two porch LanternGlow billboards.

## Underhall

The Titan was spawned with AIService.SpawnBoss and held with AIService.Hold. Each pair was taken back to back, but the world
clock ran between pairs (wide 17.4 and 17.6, dais 18.3 and 18.4), so the wide pair is under late-afternoon fill and the dais
pair under moonlight.

| Still | What it shows |
|---|---|
| underhall_before_wide / underhall_after_wide | Same camera as the first pass. The sconce pools on the walls are broader than before, and their edges are softer but still visible. |
| underhall_before_dais / underhall_after_dais | The dais, the chained pillar and the Titan (now at double size) behind. |
| underhall_after_sconce_wall | The south-wall sconce at (-3883, -3375) from 32 studs. |
| underhall_sconce_lantern_3x | A 3x crop of the lantern from that still. |

Found:
- **No lantern clips the rock.** Raycasts at three heights put each lantern's back 0.2 to 1.3 studs off the terrain (centre to
  rock 1.0 to 2.1 studs, half-depth 0.81).
- **The lantern still barely reads.** At 32 studs it is a dark shape with one faint warm point. The brass is metallic, so in an
  unlit cave it reflects almost nothing. Its own light sits 5 studs in front of it at the same height, so the light falls past
  the lantern rather than onto it. Making it read takes a new instance: an emissive inner glow, or the AsuraLanternGlow
  billboard the porch lamps use. The order said to leave changes that need new parts, so it is left.

## Ossuary tower, from the Gate Terrace arch

Same eye and target as the first pass, 731 studs to the porch lamp heads. The clock was set to 19.31 for both stills, the
clock of the first pass's "after".

| Still | What it shows |
|---|---|
| ossuary_before_arch_731 / ossuary_after_arch_731 | Glows hidden, then shown. |
| ossuary_tower_base_4x_modest_vs_stronger | The tower base. Left: 10 Dec first pass at 7 studs and 8 px (crop 200x130 px, 4x). Right: this pass at 10 and 12 (the same field of view, 153x100 px, scaled to match). The stronger pair reads as two clear warm points with a halo. The right half is softer because it was upscaled from fewer pixels. |
| ossuary_after_court_130 | From the court, 130 studs out. |

## Pass 2 Underhall wall (11 Dec 2026, 06:46, after 9ad3c54c)

Same camera, eye (-3895,166,-3410) toward (-3883,167,-3378), after Begin Journey, no title lighting. Viewport
1914x812. The wall's SurfaceAppearance maps have loaded since the 10 Dec captures (163 parts carry one), so the wall now
reads dark brown rock, where the 10 Dec frames showed it untextured and pale. The 36.7 baseline was taken on that
untextured wall and cannot be matched. The fix was checked instead in one frame, switching the lighting with a
client-only render override:

| State in the same frame | Frame luma | Floor (luma, hue) |
|---|---|---|
| Pre-pilot lighting (Amb 78,92,70, OutAmb 126,140,112) | 10.2 | 44.5, 25 deg |
| Pilot 9aa812c2 (Amb 96,108,150, OutAmb 150,165,210) | 11.1 | 45.9, 22 deg |
| 9ad3c54c as built (Amb 78,92,70, OutAmb 150,165,210) | 10.3 | 44.5, 25 deg |

9ad3c54c matches the pre-pilot hall within 1 percent and reads amber (`underhall_pass2_three_states.jpg`). On the
textured wall the pilot's cool Ambient changes little, so the blue-grey seen on 10 Dec came from the cool fill on the
untextured wall. Note for whoever owns the Underhall: with its maps loaded the sconce wall reads very dark (wall luma
about 5).

The lantern glow window grab was not taken: computer-use access to Roblox Studio needs the creator's approval, and the
request timed out. Data only: SconceLight7's LanternGlow is enabled and on screen at (973,452) in this camera.

## Sconce proposal for the Underhall wall (11 Dec, 07:37 to 07:44, client-only, nothing saved)

Same camera as pass 2 (eye -3895,166,-3410 toward -3883,167,-3378). Title gone, sheltered true. Each trial changed only the PointLights on the client; Fill and Spot stayed as committed. Boxes on the 1274x623 frame: wall 600,80..1200,400; floor pool 500,520..1100,620; dark above 0,0..250,300; wall between sconces 900,150..1000,330.

| Trial | Wall | Between | Floor pool | Dark |
|---|---|---|---|---|
| Now: sconce 1.5, range 44 | 6.1 | 4.2 | 43.8 | 0.0 |
| Sconce 2, fills 1.8 | 8.1 | 5.6 | 53.6 | 0.0 |
| Sconce 2.5, range 60 | 10.4 | 7.3 | 62.7 | 1.5 |
| Sconce 3, range 44 | 12.6 | 8.9 | 71.8 | 0.0 |
| Sconce 4, range 44 | 16.1 | 11.5 | 84.9 | 0.0 |
| Sconce 5, range 44 | 19.7 | 14.2 | 97.3 | 0.0 |

- Proposal: sconce Brightness 5 (from 1.5), Range 44 unchanged, all 8 sconces lit. The wall reads at 19.7 and the strip between sconces at 14.2. The dark above stays at 0, and nothing clips (max 210).
- Cost of the proposal: the floor pool rises from 43.8 to 97.3, so the floor-to-wall ratio falls from about 7:1 to about 5:1. The pools still read, but they are brighter.
- What did not work:
  - A longer range (60) spreads light and lifts the dark corner. It gains less wall per unit of floor than brightness does.
  - Doubling the fills does almost nothing at this camera: all nine are at y 172, out of frame and above the wall band.
- Flash rule: these are steady lights and are never switched during play, so EffectsPreference's transient cap (0.05 luminance change, ramps of at least 0.35 s) does not apply. Any later runtime toggle must ramp over at least 0.35 s.
- Frame cost:
  - The light count stays at 18, Shadows stays false on the sconces, and the range is unchanged, so the lit volume per light is the same. Brightness changes add no shadow maps.
  - Frame time read 16.7 ms both before and at sconce 4. That is the 60 fps cap, so it shows no headroom difference either way.
- Owner: UnderhallLights.luau is canon-world's (f1884e0d, d3a9d361, 00727b2b, 262c2e6d), so the change would land there only. The hall shell and terrain cut are OverworldService.buildUnderhall (landmark loop, Titan reviews); they do not change.
- Sheet: underhall_sconce_proposal_side_by_side.jpg (now, 4, 5).

## Landed: sconce brightness 4 (orchestrator ruling, 11 Dec)

Brightness 4 at range 44 is in `UnderhallLights.luau`, pinned by `test_underhall_lights.luau`. Before and after for the creator, luma from the pass 2 camera:

| Setting | Wall | Floor pool |
|---|---|---|
| Before: 1.5, range 44 | 6.1 | 43.8 |
| Landed: 4, range 44 | 16.1 | 84.9 |
| Brighter option: 5, range 44 | 19.7 | 97.3 |

5 lifts the wall further but flattens the floor pool. It is a one-number change if the creator wants it.

## Lantern glow window grab (11 Dec): not possible by script on this PC

- PrintWindow with PW_RENDERFULLCONTENT returns the Studio frame with a blank white viewport, in Edit and in Play.
- A desktop BitBlt with Studio in front (foreground confirmed, 5 s wait) also reads pure white over the viewport (min and max 255). The viewport sits on a surface GDI cannot read.
- video_capture plus the WinRT MediaComposition still (uh_glow_winrt_still.jpg) renders the hall, but like screen_capture it leaves out BillboardGuis. LanternGlow is a BillboardGui on the sconce attachment, so the glow is absent there too.
- What is left: Windows.Graphics.Capture by HWND. It needs a Python WinRT package (not installed; installing it is a download) or a compiled helper. The other way is a creator-run screenshot.

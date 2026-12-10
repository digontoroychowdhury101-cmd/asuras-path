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

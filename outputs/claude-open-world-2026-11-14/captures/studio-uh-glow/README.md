# Underhall lights and Ossuary porch glow, Studio single client (10 Dec 2026, 15:15 to 15:31)

The Development place already matched mainline c5885087 (0 scripts differed), which carries UnderhallLights (f1884e0d) and its
OverworldService hook (70c4da2d). Play session only; nothing was saved and Edit was left clean. QualityLevel 21, FOV 70, HUD hidden.
Each "before" hides the new instances on the client only (the UnderhallLights folder, or the two LanternGlow billboards), with the
camera, clock and everything else unchanged.

## Underhall

The hall built with its lights: 18 lights (1 oculus spot, 8 sconces, 9 fills) plus 8 brass lanterns. The Titan was spawned with
AIService.SpawnBoss, held still with AIService.Hold, and despawned afterwards.

| Still | What it shows |
|---|---|
| underhall_before_wide / underhall_after_wide | From the south-west, about 32 studs up. Before: the hall is blue-black, with only the player's own aura. After: the floor, the pillars, the dais and the roots overhead read, and warm sconce pools show on the walls. No light has a green cast; the green flecks are the forest's ambient leaf particles. |
| underhall_before_dais / underhall_after_dais | The dais and the chained sealing pillar in front, the Titan behind them at the hall centre. |
| underhall_after_sconce_wall | One sconce's warm pool on the south wall. |

Found:
- **The sconce lanterns barely show.** AsuraBrassLantern at 2.4 studs has visible parts under 1 stud across. The 8 lanterns stand 4.0 to 4.7 studs off the rock (raycast), so at the hall's scale the warm pools read but their source does not.
- **The Titan is small in his hall.** He is his current costumed rig (scale 3, 12.6 studs tall, AsuraCostume SlumberingTitan), not a sculpt. His black costume reads as a silhouette with the yellow sigil, not as a lit figure.
- **No visible cone from the oculus spot.** Roblox draws no visible beam, so the spot shows only as light on the dais, alongside the fills.

## Ossuary tower, from the Gate Terrace arch

The eye stood 48 studs west of the Gate arch (-2542, -4720), on the arch axis, as in Studio 6e: 731 studs to the porch lamp heads
at (-1859.4, 381.7, -4694.0 and -4746.0). The tower was loaded on the client at that range. Dusk came from setting AsuraWorldEpoch
280 s back; the clock read 18.98 for the before still and 19.31 for the after. Both glows were on at alpha 0.90.

| Still | What it shows |
|---|---|
| ossuary_before_arch_731 / ossuary_after_arch_731 | The tower through the arch. After: two warm points flank the porch at the tower's foot. Before: none. |
| ossuary_arch_tower_base_4x_before_after | A 4x crop of the tower base from that pair, before on the left. The blue blob in the after half is an ambient wisp particle. |
| ossuary_after_court_130 | From the court, 130 studs out: the porch pair read as warm points with a soft halo, brighter than the other niche lanterns. |

The glow (7 studs plus 8 px) reads at 731 studs as two small warm points, not a strong beacon. A larger size is a one-constant change
(GLOW_STUDS, GLOW_PX in SliceDressingService) if the creator wants more.

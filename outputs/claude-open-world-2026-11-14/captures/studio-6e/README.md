# Studio 6e, single client (9 Dec 2026, 04:16 onward)

The Development place was synced to origin HEAD 3884ac49 (0 scripts differed), then the two porch-lantern scripts were added for the "after" shots. All shots are at dusk, QualityLevel 21, FOV 70.

| Still | What it shows |
|---|---|
| lantern_before_arch_dusk_q21 | The arch axis, 48 studs west of the arch, before the change: the tower reads cold. |
| lantern_after_arch_dusk_q21 | The same view with the two porch lanterns lit. Nothing reads at 770 studs, because the lights are low on the plinth and too small to see that far. A trial warm light in the belfry also did not show from here. |
| lantern_after_court_130 | From the court, 130 studs out: the six niche lanterns read as small orange points, and the two lit ones barely warm the porch. |

The two LampHeads land on the court face at x -1859.4, z -4746.0 and -4694.0, so the sign of their positions is confirmed. Both are LanternEarly and reach full brightness (1.6) by dusk, while the other lanterns are still ramping.

Open: the warm accent the orchestrator asked to be visible from the arch-axis reveal needs an emissive glow on the Glow_Lanterns sub. A SurfaceAppearance emissive mask, like the lookout lantern's, would carry to range where PointLights cannot. That is a new art item, after the usage reset.

**BellPull with the real player** (orchestrator's item 4): the clip (107456328220854) is triggered by holding Z at the mourning bell. Its weight stays at 0 while it loads, then blends in.
- Over 181 frames the feet stay at Y 375.15, rising at most 0.25 during the pull.
- There is no pre-clip lift, so the 3-stud lift seen in 6d was the spawned rig's un-animated pose, as the orchestrator read it.

Not done: the sloped-tuft still (the tufts near the terrace had not built after the teleport; the fix is covered by test_biome_dressing), the 7.1 sightline set, and the two-player half.

# Slam v6 and hero v6: orchestrator review (8 Dec 2026, 19:37)

Shot by styl-vfx in the sandbox place, 19:01 to 19:21. Stills beside the references: `work/vfx-rework/frames/side_by_side.jpg` and `slam_v5_v6.jpg`; hero stills in `work/vfx-rework/hero/`; video `work/styl-vfx/video/ink_slam_v6.mp4` with beat times in `ink_slam_v6.beats.json`. The reference frames are third-party clips: they stay on this PC and are never committed or uploaded.

## Verdicts

| Effect | Verdict | One line |
|---|---|---|
| Slam (the gate proof) | NOT YET | Clearly better than v5, but the impact is a fraction of the reference's size and energy, and the wave ring is missing at the wave beat. |
| Hero X | NOT YET | The strokes are long and thin now; they still read as two loose lines with no dark core and no afterimage. |
| Hero dash | not reshot | `dash_side_by_side.jpg` is byte-identical to the v5 file, so the v5 notes stand. |
| Hero ultimate | NOT YET | The roar now erupts shards; the charge is still a small floor mat, and the pillar reads pink. |

## What v6 fixed (v5 to v6)

- The impact's feather or petal blades became a spiky crown with an ink star under it.
- The paper sunburst wedges became crack decals.
- The soap-bubble torus became broken arcs.
- The dice debris is mostly gone.
- The floor seal no longer lingers into the after frame.
- The X strokes run well past the body.
- The ultimate's roar throws shards outward.

## Ranked fixes for v7

1. **Impact size and energy.** The reference impact (ref08, about 4.9 s) fills about a third of the frame: a blown-out white core, twenty or more long thin needles fanned at every angle (many 20 to 60 degrees above the ground, some straight up) and a bright dome. Ours is a short crown, about an eighth of the frame in the near shots and a speck in the wide ones.
   - Make the needles 2 to 2.5 times longer (12 to 20 studs), thinner, and in a full radial fan rather than a vertical fence.
   - Make the dome white-hot (the FFF3DC core), 14 to 18 studs, not orange glass.
   - Keep the flash to 1 or 2 frames inside the photosensitivity cap: 2 frames, a +0.35 brightness lift, at most 3 a second.
2. **The floor seal.** In the wide shots the lotus-and-pentagon seal covers the whole floor through the windup and commit, and it reads as a carpet pattern. The reference has nothing like it. Replace it with one thin brush ring at the true hit radius: the ring-only `seal_rim` styl-vfx asked for at 18:10. Draw it closing during the windup, and remove it at impact. Keep the spiral gather.
3. **The quiet beat at commit.** The reference commit (ref08, about 4.7 s) is dark and still: everything dims except a small gathering core. Our commit frame is the busiest of the six, with seal, swirls and pillar all at once. Dim the seal and the swirls over the last 0.15 s (the standard's brightness dip), and keep only the core and the pillar's thin line.
4. **The wave ring.** At the wave beat no ring shows. At wave2 it appears as thick cream sickles, which read as bananas in the near shots. The reference wave (ref08, 5.2 to 5.6 s) is one thin, bright, continuous ring hugging the ground, with shards jutting up along it and sparks.
   - Show a hot front ring from the wave beat, no more than 1 stud tall. Use `shock_ring_broken` only for the trailing arcs.
   - Raise a shard ridge along the front: 6 to 10 shards, 3 to 6 studs tall.
   - Run an ink tail behind it.
5. **Lingering residue.** The reference's after frame keeps shards that hold, then fade. Ours shows only cracks. Hold 6 to 8 crown shards for 0.6 to 0.8 s, then sink them over 0.3 s, with embers drifting up and `smoke_wisp` dust.
6. **The ink star decal.** It reads as a black star stamp under the burst. Ink suits our theme, but make it a brush splash (`ink_splash`) with irregular arms, about 60 percent of today's reach, fading over 0.4 s.
7. **X.** Cross the two strokes symmetrically at the target, about 35 degrees either side of vertical. Give each a black core line a third of the stroke's width under the jade rim, add an afterimage smear 0.15 s behind the second stroke, and keep the star at the crossing.
8. **Ultimate charge.** The reference charge (0.85 s) is a vortex that fills the screen: spiral ribbons converge on a bright core. Ours is a small mat on the floor. Use three or four `ribbon_band` spirals closing from 12 to 2 studs over the charge, rising slightly, with ink partners.
9. **Ultimate pillar.** Make the body a deep crimson from the standard's ultimate palette, with white only in the central third and an ink-dark rim. In daylight the burst turns the whole sky white; confirm the flash stays within 2 frames and the lift cap.
10. **Dash.** Reshoot it with the v5 notes: overlapping corkscrew rings that are densest near the fighter, and a departure burst with shards.

## Next

- styl-vfx builds v7 offline and shoots it in the next styl-vfx Studio slot, keeping the beat-times JSON so the audio owner can lay the slam track (rule 15).
- agy's second opinion goes on v7, the candidate for the creator.
- The creator sees the slam proof with its sound once both reviews pass it.

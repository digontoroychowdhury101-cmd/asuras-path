# Slam v6 second opinion (motion review)

## 1. Verdict
NOT YET: the impact collapses into a 0.5 s dead gap, the windup starts with an accidental full-floor flash brighter than the hit, and the wave slides linearly then pops off without fading.

## 2. Motion and timing (v6 vs ref08)
Studio captured v6 at about 7.5 distinct fps (baseline grass luminance L=79). Ref08's slam runs at 4.70-6.25 s (baseline dark grid L=61).

- Windup: v6 holds 1.50 s (0.80-2.30 s), linear contraction; ref08 has no long windup (player cast after prior mist clears at 4.70 s). A boss warning needs the 1.5 s hold, but at 0.85 s v6 flashes the whole floor solid cream (L=149), louder than impact. Two golden arcs sweep in linearly (0.95-1.85 s), then the carpet seal blooms across the whole arena at 2.15 s.
- Commit: v6 holds 0.35 s (2.30-2.65 s), linear; ref08 holds 0.15 s (4.70-4.80 s), still hold into a hard snap. At 2.40 s v6 does dim the scene globally (L=79 to L=71), but the full-floor carpet seal and bright pillar stay loud through the dip and kill the quiet beat.
- Impact: v6 holds 0.27 s (2.67-2.93 s), snap-in then abrupt collapse; ref08 holds 0.25 s (4.85-5.10 s), hard one-frame snap (L=61 to L=130, 70% width) with smooth ease-out into the wave. At 2.67-2.80 s v6 shows a flat 2D white starburst cutout (L=90) over the still-visible carpet seal, then shrinks to a tiny knot by 2.93 s.
- Wave: v6 holds 2.17 s visible (2.93-5.10 s; 2.50 s in timeline), flat linear march at 26 studs/s; ref08 holds 0.50 s (5.10-5.60 s), fast spin with ease-out decay. V6 leaves a 0.5 s dead gap (2.93-3.40 s) where no ring reads, marches dark dotted dashes and sparse cream sickles across flat grass, gets brighter near the camera (4.80-4.90 s, L=88) than the crater, and vanishes in one frame at 5.10 s.
- After: v6 holds 1.20 s (5.10-6.30 s), slow linear fade; ref08 holds 0.65 s (5.60-6.25 s), snap-up spike ring (0.10 s ease-out), 0.30 s hold, then upward wisp dissolve. At 5.10 s v6 drops straight to baseline grass (L=79) with only a flat dark crack smudge and no lingering shards, dust or embers.

## 3. Orchestrator's ten fixes (agree or disagree)
1. Impact size and energy: Agree, and motion is worse. Our burst peaks at L=90 as a flat upright star (2.67-2.80 s) and collapses by 2.93 s, whereas ref08 holds 70% width at L=128-130 for 0.20 s straight into the wave.
2. Floor seal: Agree strongly. The carpet pattern flashes solid cream at 0.85 s, peaks during commit (2.15-2.40 s), and stays visible behind the impact star through 2.80 s.
3. Quiet beat at commit: Partially disagree on cause, agree on fix. Motion shows `Kit.DipSeconds` actually darkens the frame at 2.40 s (L=71), but the un-dimmed carpet seal and pillar overpower the dip.
4. Wave ring: Agree, plus motion bugs. Nothing reads at 2.93-3.40 s, the ink ring reads as dotted dashes moving linearly, foreground sickles out-brighten the crater at 4.90 s, and the wave pops off hard at 5.10 s.
5. Lingering residue: Agree. From 5.10 to 6.30 s the arena sits dead at baseline L=79 with only a dark floor stain, missing ref08's 0.65 s spike hold and upward dissolve.
6. Ink star decal: Agree, with one addition. At 2.80 s it reads as a pasted black-outlined sticker; swap to `ink_splash` and add a one-frame sumi-ink whip inside the core flash (ref08 5.0 s).
7. Hero X: Cannot judge from these two videos (not in `ink_slam_v6.mp4` or ref08).
8. Ultimate charge: Cannot judge from these two videos (not in `ink_slam_v6.mp4` or ref08).
9. Ultimate pillar: Cannot judge from these two videos (not in `ink_slam_v6.mp4` or ref08).
10. Dash: Cannot judge from these two videos (not in `ink_slam_v6.mp4`; ref08's 1.2-1.4 s tunnel is a projectile wake, though its concentric rings fit the dash brief).

## 4. Missed by the orchestrator's still review
1. Windup floor whiteout at 0.85 s: one frame blows the whole grass field to solid cream (L=149), brighter than impact (L=90) and breaking the energy curve before the move begins.
2. Post-impact energy gap at 2.93-3.40 s: the impact crown collapses to a speck half a second before the shockwave becomes readable.
3. Hard wave pop-off at 4.90-5.10 s: the cream sickles hit peak foreground size and brightness (L=88) at 4.90 s and disappear in a single frame with zero fade-out.
4. Dotted ink trail and robotic linear travel (3.40-4.90 s): evenly spaced dark ink blobs slide outward at flat speed with no initial ease-out surge and almost no vertical silhouette.
5. Impact star reads as a flat 2D billboard over the still-present floor seal (2.67-2.80 s), so impact feels pasted on top of the windup rather than replacing it.

## 5. Top five fixes for v7 (ranked)
1. Impact core dome, radial needles and ink whip: use `swirl_shell` dome (16 studs), 20+ radial `needle_a`-`needle_c` streaks in a 20-60 deg fan (14-20 studs long) and a 1-frame `brush_stroke` whip (12 studs). Snap at 0.00 s (impact), hold 0.15 s, ease out 0.20 s (whip at 0.03-0.08 s). Colours: white-hot `#FFF3DC` core, amber-orange `#FFB066` needles, sumi-ink `#252B30` whip.
2. Windup ring telegraph and 0.85 s flash fix: replace the full-floor `seal_decal` carpet with ring-only `seal_rim` at true crater radius (18 studs, inner ring closing 18 to 3 studs) and remove the frame-1 full-floor plane. Fade in over 0.15 s at -1.80 s, close through -0.35 s, dim to 20% opacity during -0.15 to 0.00 s, remove hard at 0.00 s. Colours: ember `#D18A56` ring on sumi-ink `#252B30` stroke, `#FFF3DC` only in the 3-stud center core.
3. Continuous wave front, shard crest and outer fade: run a continuous `shock_ring` front (1 stud tall, expanding 12 to 65 studs), 8-10 vertical `shard_a`-`shard_c` crest shards (3-6 studs tall) and trailing `shock_ring_broken` ink arcs (4 studs behind). Launch at 0.05 s with a fast 0.25 s surge (12 to 24 studs) into the 26 studs/s travel, and fade opacity 1 to 0 over the final 0.35 s (2.15-2.50 s) to remove the pop-off. Colours: `#FFF3DC` front lip, `#FFB066` amber edge, `#252B30` sumi-ink wake and shard bases.
4. Lingering crater shards, dust and embers: keep 6-8 `shard_a`-`shard_c` spikes (4-7 studs tall on a 10-14 stud ring), `smoke_wisp_4x4` ground dust (6-10 studs wide) and rising `spark_streak` embers (0.4-1.0 studs rising 8-12 studs). Erupt at 0.10 s, hold 0.70 s, sink over 0.40 s (0.80-1.20 s), while dust and embers drift 1.50 s past wave end. Colours: sumi-ink `#252B30` shard bases and low-opacity dust, `#D18A56` cooling tips, `#FFB066` drifting embers.
5. Ground impact splash decal: replace the sharp star stamp with irregular `ink_splash` (16 studs across, 0.1 studs off floor) layered under `crack_decal_glow` (14 studs). Snap in at 0.03 s, hold 0.35 s, ease out over 0.45 s (0.38-0.83 s). Colours: sumi-ink `#252B30` splash with `#FFB066` cooling to `#D18A56` cracks.

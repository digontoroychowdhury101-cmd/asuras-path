# Slam v8 second opinion (motion + audio review)

## 1. Verdict
PASS WITH NOTES against ref08: v8 solves every v7 structural break and lands the sound mix cleanly enough to show the creator as the gate take, with three polish notes for later.

## 2. Motion and timing (v8 vs ref08)
Studio captured v8 at ~31 distinct fps (`ink_slam_v8.beats.json`; `f_001` = 0.0 s). Ref08's slam runs 4.70-6.25 s.

- Windup: ours holds 1.45 s (0.63-2.08 s), 0.15 s fade-in then linear contraction; ref08 has no long windup (cast starts at 4.70 s). The spiral stays centered with no UV clip, and the 65-stud tell reads well, but two hard-edged glowing rectangle cards flank the pillar (`1.3-2.1 s`, `f_014`, `f_020`-`f_022`) and the far arc of the 65-stud tell aliases to 1 px (`0.9-2.3 s`, `f_010`-`f_024`).
- Commit: ours holds 0.20 s (2.08-2.28 s), linear hold; ref08 holds 0.15 s (4.70-4.85 s), still hold into snap. The two rectangular pillar cards peak at `2.1-2.2 s` (`f_022`-`f_023`) and read as flat quads against the dark pad.
- Quiet beat: ours holds 0.15 s (2.28-2.43 s), quick step dim; ref08 has no separate quiet beat (snaps at 4.85 s). Spiral, pillar, and 65-stud tell dim cleanly at `2.4 s` (`f_025`), but one bright hammer glint and its rectangular glow card stay full-bright on the right of the pillar.
- Impact: ours holds 0.30 s core flash/dome (2.43-2.73 s) with needles clearing by 2.98 s (0.55 s), hard 2-frame snap into ease-out; ref08 holds 0.25 s (4.85-5.10 s), hard snap (~70% width) easing into wave. At `2.5 s` (`f_026`), a faint tan square card shows under the dome, needle ink cores read as aliased hairlines inside lemon-yellow sticks, and peak width stays ~40%.
- Wave: ours holds 2.50 s (2.43-4.93 s, travelling 2.7-4.9 s), detached 0.40 s ease-out surge arcs (`2.5-2.8 s`) over a linear 26 studs/s ring with 0.35 s ease-out fade (`4.6-4.9 s`); ref08 holds 0.50 s (5.10-5.60 s), fast swirling ease-out sweep. Band and ridge shards look sharp, but the main ring still marches linearly (`f_028`-`f_050`) and reads slightly like flat concentric target rings (`f_035`-`f_049`).
- Crater sink: ours holds shards 1.50 s (2.48-3.98 s) then sinks linearly for 1.00 s (3.98-4.98 s, `f_041`-`f_051`); ref08 holds 0.40 s (5.60-6.00 s: 0.10 s snap-up spike ring, 0.30 s hold). Shape and balance work well, but cooling shard tips turn bright crimson-red (`3.4-5.0 s`, `f_035`-`f_051`) instead of ember-brown, clashing with our "crimson for ultimates" rule.
- Settle: ours runs 1.90 s solo after shards vanish (5.0-6.9 s, `f_051`-`f_070`), slow linear drift/fade; ref08 holds 0.25 s (6.00-6.25 s), fast upward dissolve. Pale olive-tan wisps read like tangled grass clumps, emit few readable orange embers, and linger past the 6.13 s target until `6.8 s` (`f_069`).

## 3. Four v8 fixes (from v7 section 5)
1. Windup spiral and quiet-beat telegraph: Partially landed. Spiral fades in smoothly (`f_008`), stays centered without UV clip (`f_008`-`f_024`), and dims with the pillar/tell at `f_025`, but pillar flank cards remain (`f_014`, `f_020`-`f_025`) with one bright in `f_025`, and no 18-stud `seal_rim` was added.
2. Wave band, chunky ridge shards, and surge easing: Mostly landed. Smooth radial band (`f_031`-`f_048`) and chunky tapered ink-and-ember shards (`f_030`-`f_049`) fully fix v7's pixels and toothpicks, while surge arcs fire at `f_026`-`f_029`, though the main ring still moves linearly.
3. Balanced crater residue and upward dissolve: Mostly landed. Frozen left needles are gone (`f_030`), replaced by 9 balanced dark crater shards (`f_027`-`f_050`) and a legible 16-stud `ink_splash` (`f_040`-`f_056`), though cooling tips read crimson (`f_040`-`f_051`) and pale wisps linger to `f_069`.
4. Opaque ink needle spines and wider burst: Partially landed. Dense symmetric needles clear cleanly (`f_026`-`f_029`) with faint dark cores (`f_026`-`f_027`), but cores are hairline-thin inside lemon-yellow sheaths and burst width stays ~40%.

## 4. Other v7 findings (v7 sections 2 to 4)
- Olive-tan square pop on windup frame 1 (`f_007`): Fixed. `f_007` is clean grass; windup fades in cleanly by `f_008`.
- 1 px dotted outer perimeter wire (`1.3-2.3 s`): Partially fixed. Tight wire is gone, but the new 65-stud tell still aliases to 1 px along the far arc (`f_010`-`f_024`).
- Hard-edged glowing rectangle cards flanking pillar (`2.1-2.3 s`): Not fixed. Still visible `1.3-2.4 s` (`f_014`, `f_020`-`f_025`), with one bright inside the quiet beat (`f_025`).
- Faint square card behind impact dome (`2.5 s`): Not fixed. A translucent tan square edge still shows under the dome in `f_026`.
- Impact burst width (~35% vs ref08 ~70%): Partially fixed. Outer translucent cones push peak width to ~40% (`f_026`), still tighter than ref08.
- Needles blowing out white-yellow against sky: Partially fixed. Thin dark cores help slightly (`f_026`-`f_027`), but needles still read bright lemon-yellow.
- Pixelated wave ember band and toothpick ridge shards: Fixed. Both read crisp, smooth, and chunky (`f_030`-`f_049`).
- Robotic linear wave march without initial surge: Partially fixed. Detached surge arcs flash at `f_026`-`f_029`, but the main wave ring stays linear at 26 studs/s.
- Frozen lopsided crater needles and faint `ink_splash`: Fixed. Replaced by 9 balanced crater shards (`f_027`-`f_050`) and a readable dark splash (`f_040`-`f_056`).
- Glassy shock dome, energy handoff, and clean outer wave fade: Held. All three stay clean (`f_026`-`f_028`, `f_047`-`f_050`).

## 5. Sound
- Windup swell: Reads clearly across `0.6-2.1 s`, building tension smoothly as the spiral tightens.
- Quiet gap: Reads cleanly on the quiet beat (`~2.28-2.43 s`); a distinct drop creates strong anticipation before the hit.
- Hit on flash: Lands dead-on at `2.45 s` inside the white flash frames, with heavy low-end weight and a clean whoosh tail.
- Gravel clatter on crater sink: Matches the sinking shard window (`3.98-5.08 s`, `f_041`-`f_051`) well; it leans slightly loose-pebble rather than heavy stone grinding, and ends cleanly at `5.1 s`.

## 6. Top three fixes (ranked)
1. Remove pillar/impact quad cards and thicken the radius tell: layer is the windup hammer glint/pillar flank cards (`f_014`, `f_020`-`f_025`), impact dome base card (`f_026`), and 65-stud radius tell. Size: drop the rectangle cards, use a soft `3.5`-to-`1.5`-stud radial glint, and thicken the 65-stud tell to `0.8` studs. Timing: glint builds `0.63-2.28 s`, drops to `10%` across `2.28-2.43 s`, and hard-cuts at `2.43 s`. Colour: `#FFB066` glint glow, `#FFF3DC` core, `#D18A56` tell.
2. Fix crimson shard tips and lingering grass-like settle wisps: layer is the 9 crater shard tip materials (`f_040`-`f_051`) plus rising `smoke_wisp` curls and `spark_streak` embers (`f_045`-`f_069`). Size: keep shards on the `7-12`-stud ring; use `2-4`-stud soft wisps over the `14`-stud crater and `0.5-1.0`-stud embers rising `10` studs. Timing: cool tips `3.50-4.98 s` as shards sink `3.98-4.98 s`; lift wisps/embers `4.50-5.90 s` and clear completely by `6.10 s`. Colour: `#D18A56` cooling to `#3A2A22` and `#1C2024` (no crimson); `#2A2E33` smoky ink wisps with `#FFB066` embers.
3. Thicken opaque needle ink cores and ease the main wave launch: layer is the non-bloom opaque needle cores inside glow sheaths (`f_026`-`f_028`) plus the ground wave band (`f_028`-`f_050`). Size: widen ink cores to `0.55-0.75` studs (45% of `1.2-1.6`-stud needle width) on `16-24`-stud needles; keep the `6`-stud wave band expanding `10` to `65` studs with a brushed inner edge. Timing: needles snap `2.45 s`, hold to `2.62 s`, retract to `2.95 s`; ease-out the wave band `10` to `26` studs over `2.46-2.71 s` before sweeping to `65` studs by `4.93 s`. Colour: opaque `#181C20` needle spines inside `#FFB066` amber-orange sheaths; `#FFF3DC` wave lip, `#FFB066` mid-band, `#1E2328` ink tail.

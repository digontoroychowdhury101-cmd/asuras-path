# Slam v10 second opinion (motion + audio review)

## 1. Verdict
PASS WITH NOTES against ref08: v10 fixes every v9 blocker and lands the broken ink-wash wave and sound mix cleanly enough to show the creator as the gate take, with three polish notes for later.

## 2. Motion and timing (v10 vs ref08)
Studio captured v10 unfocused (`ink_slam_v10.beats.json`; `f_001` = 0.0 s). Ref08's slam runs `4.70-6.25 s`.

- Windup: ours holds `1.45 s` (`0.60-2.05 s`), `0.15 s` fade-in then linear contraction (`f_008`-`f_021`); ref08 has no long windup (`0.0 s`, cast starts `4.70 s`). Spiral, soft pillar, and 65-stud tell read cleanly with no box cards or frame-1 pop.
- Commit: ours holds `0.20 s` (`2.05-2.25 s`), linear hold (`f_022`-`f_023`); ref08 holds `0.15 s` (`4.70-4.85 s`), still hold into snap. Spiral tightens and pillar peaks cleanly.
- Quiet beat: ours holds `0.15 s` (`2.25-2.40 s`), ramp dim (`f_024`); ref08 has no separate quiet beat (`0.0 s`, snaps at `4.85 s`). At `2.30 s` (`f_024`), pillar, spiral, and tell visibly dim from `f_023`, but still sit near ~45% mid-ramp instead of dropping early for sharper visual silence.
- Impact: ours holds `0.30 s` flash/dome (`2.40-2.70 s`) with needles clearing by `2.95 s` (`0.55 s`), 1-frame snap into ease-out (`f_025`-`f_030`); ref08 holds `0.25 s` (`4.85-5.10 s`), hard snap easing into wave. Flash (`f_025`), glassy dome (`f_026`-`f_027`), unbroken ink needle cores, and dark ink shock ring read sharp with no square card or white swooshes.
- Wave: ours holds `2.50 s` (`2.40-4.90 s`), `0.25 s` ease-out ink shock ring (`2.43-2.68 s`) over a combat-locked linear `26` studs/s band fading over `0.35 s` ease-out (`4.55-4.90 s`); ref08 holds `0.50 s` (`5.10-5.60 s`), fast swirling ease-out sweep. The five tapered ink-wash arcs read well (`f_030`-`f_049`), but the thin leading edge stays pale cream (`2.9-4.5 s`, `f_030`-`f_046`), few sparks show, and near-flat foreground ridge flicks read slightly stick-like (`3.9-4.5 s`, `f_040`-`f_045`).
- Crater sink: spikes rise `2.45 s`, hold `1.50 s` (`2.45-3.95 s`), and sink linearly `1.00 s` (`3.95-4.95 s`, `f_041`-`f_051`); ref08 holds `0.40 s` (`5.60-6.00 s`, snap-up spike ring + hold). Varied matte sumi shards sink cleanly with no crimson tips, and soft grey smoke clears by `5.3 s` (`f_054`).
- Settle: ours runs `0.80 s` planned (`5.30-6.10 s`; `1.15 s` solo after shards finish), linear fade; ref08 holds `0.25 s` (`6.00-6.25 s`), quick upward dissolve. `ink_splash` stays centred with no split (`f_050`-`f_061`) and clears completely to clean grass by `6.1 s` (`f_062`).

## 3. v9 top three fixes (SLAM_V9_SECOND_OPINION.md section 7)
1. Remove impact square card and white swooshes: Landed. The dome sits on a soft radial glow with no square card (`f_026`), and white swooshes are gone, replaced by dark ink flecks (`f_027`-`f_031`).
2. Darken the travelling wave band: Mostly landed. Five broken ink-wash arcs replace the cream hoop (`f_030`-`f_049`), though the thin leading line stays pale cream until fade (`f_030`-`f_046`).
3. Fix splitting `ink_splash` and deepen quiet-beat dim: Mostly landed. `ink_splash` stays dead-centred (`f_051`-`f_054`), and `f_024` dims visibly from `f_023`, though it still sits near ~45% at `2.30 s`.

## 4. Orchestrator's v10 asks (SLAM_V9_ORCHESTRATOR_CHECK.md)
1. Band as 4-6 broken tapered strokes with thin ember line over dark ink wash and no white rim: Fixed. Five broken tapered ink-wash arcs with a thin leading line and no white rim travel cleanly (`f_030`-`f_049`), though the line reads pale cream and sheds few visible sparks.
2. Ridge flicks thinner, leaning out, with cooled tips: Fixed. Fewer slender flicks lean outward with dark ink bases and cooled rust-amber tips (`f_029`-`f_049`), though foreground flicks show a sharp mid-shaft colour seam (`f_040`-`f_045`).
3. No square glow card or white swooshes at impact (ink flecks instead): Fixed. No square card appears behind the dome (`f_026`), white swooshes are gone (`f_027`-`f_031`), and dark ink flecks scatter around the crater (`f_028`-`f_031`).
4. `ink_splash` centred with no split: Fixed. The sumi splat holds dead-centred across the whole sink and settle (`f_040`-`f_061`) and clears cleanly by `f_062`.
5. Quiet beat dimmed to 15% by 2.40 s: Mostly fixed. Pillar, spiral, and tell clearly dim in `f_024` (`2.30 s`) vs `f_023` (`2.20 s`), though `f_024` is still ~45% mid-ramp and `2.35-2.39 s` falls between 10 fps stills.

## 5. Open point: travelling band colour
The ink-wash body is now dark enough (`f_031`-`f_048`); only the thin leading ember line should go warmer and darker so it stops reading pale cream.
Launch that line at `#FFB066` (`2.40-2.90 s`), cool it to `#D18A56` across mid-travel (`2.90-4.55 s`), and fade through `#7A3B16` over `4.55-4.90 s`.

## 6. Sound
The swell builds cleanly through the windup (`0.6-2.1 s`), the quiet gap reads clearly on the quiet beat (`2.25-2.40 s`), and the loudest hit lands dead-on the `2.40 s` flash (`f_025`) with solid low-end weight.
The low stone grind under the quieter clatter (`~4.0-5.1 s`) now reads as heavy stone settling instead of loose gravel, and tails out cleanly.

## 7. Top three fixes (ranked)
1. Warm and cool the band's leading ember line and boost leading sparks: layer is the `5` wave-band leading edges and edge sparks (`f_030`-`f_048`). Size: keep the `0.6-0.8`-stud leading line on the `1.5-4`-stud tapered arcs sweeping `10` to `65` studs, plus `0.4-0.8`-stud sparks trailing `2-3` studs. Timing: `#FFB066` launch (`2.40-2.90 s`), cool to `#D18A56` (`2.90-4.55 s`), fade through `#7A3B16` (`4.55-4.90 s`); sparks live `0.3-0.4 s` across `2.50-4.55 s`. Colour: `#FFB066` -> `#D18A56` -> `#7A3B16` over `#1C2024` ink wash; `#FFB066` sparks.
2. Soften the two-tone seam on leaning ridge flicks: layer is the wave ridge flicks (`f_030`-`f_048`, clearest in `f_040`-`f_045`). Size: `0.6-1.0` studs wide by `5-8` studs long, tilted `20-35°` outward (less flat than near-horizontal) with tapered tips. Timing: staggered `0.15 s` rise, `0.35 s` hold, `0.25 s` sink across `2.70-4.75 s`. Colour: smooth gradient from `#1C2024` ink base through `#3A2A22` mid-shaft to `#B86B35` cooled tip.
3. Front-load the quiet-beat dim: layer is the windup spiral, vertical pillar, and `65`-stud radius tell (`f_024`). Size: keep spiral `4` studs, pillar `2` studs wide, and tell `0.8` studs thick at `65` studs radius. Timing: step down to `15%` over `0.03 s` at `2.25 s`, hold dim `2.28-2.40 s`, and hard-cut at `2.40 s`. Colour: `#5E4326` dimmed spiral/pillar and `#4A351E` dimmed tell.

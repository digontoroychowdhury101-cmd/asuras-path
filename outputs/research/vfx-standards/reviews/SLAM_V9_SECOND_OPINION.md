# Slam v9 second opinion (motion + audio review)

## 1. Verdict
NOT YET against ref08: v9 fixes four of the orchestrator's five issues and nails the sound, but an impact square box card, a splitting settle ink stain, lingering white swooshes, and a bright cream band hold it one quick pass short of the creator gate.

## 2. Motion and timing (v9 vs ref08)
Studio captured v9 unfocused at ~21 distinct fps (`ink_slam_v9.beats.json`; `f_001` = 0.0 s). Ref08's slam runs `4.70-6.25 s`.

- Windup: ours holds `1.45 s` (`0.60-2.05 s`), `0.15 s` fade-in then linear contraction (`f_008`-`f_021`); ref08 has no long windup (`0.0 s`, cast starts `4.70 s`). Spiral, pillar, and thickened 65-stud tell read cleanly with no flank box cards.
- Commit: ours holds `0.20 s` (`2.05-2.25 s`), linear hold (`f_022`-`f_023`); ref08 holds `0.15 s` (`4.70-4.85 s`), still hold into snap. Spiral tightens and pillar peaks cleanly without rectangular cards.
- Quiet beat: ours holds `0.15 s` (`2.25-2.40 s`), quick step dim (`f_024`); ref08 has no separate quiet beat (`0.0 s`, snaps at `4.85 s`). At `2.3 s` (`f_024`), the 65-stud tell dims slightly, but the spiral core and pillar base stay nearly full bright instead of dropping to `15%`.
- Impact: ours holds `0.30 s` flash/dome (`2.40-2.70 s`) with needles clearing by `2.95 s` (`0.55 s`), 1-frame snap into ease-out (`f_025`-`f_030`); ref08 holds `0.25 s` (`4.85-5.10 s`), hard snap easing into wave. Flash (`f_025`), dome (`f_026`-`f_027`), and dark ink needle spines read punchy, but a hard-edged bright square glow card frames the dome at `2.5 s` (`f_026`) and detached white swooshes fly outward `2.6-3.0 s` (`f_027`-`f_031`).
- Wave: ours holds `2.50 s` (`2.40-4.90 s`), `0.25 s` ease-out ink shock ring (`2.43-2.68 s`) over a combat-locked linear `26` studs/s band with `0.35 s` ease-out fade (`4.55-4.90 s`); ref08 holds `0.50 s` (`5.10-5.60 s`), fast swirling ease-out sweep. The ink shock ring (`f_026`-`f_028`) and angled black ridge spikes (`f_030`-`f_049`) read sharp, but the travelling band reads as a bright pale-cream hoop (`2.9-4.8 s`, `f_030`-`f_049`) and faint dry-grass scribble wisps scatter inside it (`3.6-5.2 s`, `f_037`-`f_053`).
- Crater sink: spikes rise `2.45 s`, hold `1.50 s` (`2.45-3.95 s`), and sink linearly `1.00 s` (`3.95-4.95 s`, `f_041`-`f_051`); ref08 holds `0.40 s` (`5.60-6.00 s`, snap-up spike ring + hold). Varied, tilted dark sumi shards with no crimson tips sink cleanly, and grey crater smoke clears by `5.1 s` (`f_052`).
- Settle: ours runs `0.80 s` planned (`5.30-6.10 s`; `1.15 s` solo after shards finish), linear fade; ref08 holds `0.25 s` (`6.00-6.25 s`), quick upward dissolve. Outer wisps clear by `5.4 s` (`f_055`) and `6.1 s` (`f_062`) is clean grass, but `ink_splash` splits horizontally into two side-by-side blotches at `5.0-5.3 s` (`f_051`-`f_054`) before snapping back to center at `5.4 s` (`f_055`).

## 3. v8 top fixes (SLAM_V8_SECOND_OPINION.md section 6)
1. Remove quad cards and thicken radius tell: Partially landed. Pillar flank cards are gone (`f_014`, `f_020`-`f_024`) and the 65-stud tell is cleanly thickened (`f_008`-`f_024`), but the square glow card behind the impact dome remains bright in `f_026` and the quiet beat barely dims the spiral/pillar (`f_024`).
2. Fix crimson shard tips and lingering settle wisps: Mostly landed. Crimson tips are gone (`f_031`-`f_050`), crater smoke is soft dark grey clearing by `f_052`, and outer wisps darken and clear by `f_055` (`f_062` is clean), though faint grass-scribble shapes persist (`f_037`-`f_053`) and `ink_splash` splits in `f_051`-`f_054`.
3. Thicken opaque needle ink cores and ease wave launch: Landed within combat rules. Needles now show bold opaque sumi spines (`f_026`-`f_027`) and a dark ink shock ring eases out ahead of the linear `26` studs/s band (`f_026`-`f_028`).

## 4. Orchestrator's five v8 problems (SLAM_V8_ORCHESTRATOR_CHECK.md)
1. Hammer light cards: Fixed on windup (`f_014`, `f_020`-`f_024` are clean); a separate square glow card still sits behind the impact dome in `f_026`.
2. Needle ink spines tiling into dashes: Fixed. Cores read as single unbroken sumi strokes (`f_026`-`f_027`), with only minor thin-line aliasing on retracting tips (`f_027`).
3. Crayon-like crater shards and ridge spikes: Fixed. Shards and spikes vary in height and width, tilt outward, and read as matte dark obsidian splinters without glowing tips (`f_028`-`f_049`).
4. White settle wisps lingering to 6.1 s: Fixed. Crater smoke is dark grey clearing by `f_052`, outer brown wisps vanish by `f_055`, and `f_062` is empty grass.
5. White crescent swooshes at impact: Not fixed. Detached bright white pointed swooshes still fly outward around the crater across `f_027`-`f_031`.

## 5. Open point: travelling band colour
Yes, darken it: the pale cream hoop (`f_030`-`f_049`) washes out the sumi spikes and reads like a bright target ring.
Launch with a narrow `#FFD89B` lip and `#D86E22` body (`2.40-2.90 s`), shift across `2.90-4.55 s` to `#C8641E` outer ember, `#7A3B16` mid-band, and `#1E2226` charred-ink wake, then fade through `#4A2511` over `4.55-4.90 s`.

## 6. Sound
The swell builds cleanly through the windup (`0.6-2.1 s`), the quiet gap reads clearly on the quiet beat (`2.25-2.4 s`), and the loudest hit lands dead-on the `2.4 s` flash (`f_025`) with solid low-end weight.
The crater sink grind and quieter clatter (`~4.0-5.1 s`) now read as heavy stone settling instead of loose gravel, and tail out cleanly.

## 7. Top three fixes (ranked)
1. Remove the impact square card and white swooshes: layers are the impact dome base glow card (`f_026`) and detached white crescent swooshes (`f_027`-`f_031`). Size: replace the square card with a soft `14`-stud radial flash whose alpha hits zero inside its bounds; drop the `3-5`-stud white swooshes (or swap for `3`-stud ink flecks). Timing: flash snaps at `2.40 s` and eases out by `2.60 s`; any ink flecks fly `2.45-2.80 s` and clear by `2.90 s`. Colour: `#FFF3DC` core fading to `#E07B2A` edge; `#181C20` ink if flecks stay.
2. Darken the travelling wave band: layer is the ground travelling band (`f_029`-`f_049`). Size: keep the combat-locked `6`-stud band sweeping `10` to `65` studs (`26` studs/s), narrowing the bright outer lip to `0.6-0.8` studs. Timing: hot launch `2.40-2.90 s`, darken `2.90-4.55 s`, ease-out fade `4.55-4.90 s`. Colour: `#FFD89B` lip cooling to `#D87A2B`, `#C8641E` mid-band cooling to `#7A3B16`, `#1E2226` inner wake.
3. Fix the splitting `ink_splash` and deepen the quiet-beat dim: layers are the crater `ink_splash` decal (`f_051`-`f_054`) and windup spiral/pillar during quiet beat (`f_024`). Size: lock `ink_splash` centered at `16` studs (no horizontal wrap/split); keep spiral `4` studs and pillar `2` studs wide. Timing: hold `ink_splash` centered `2.40-5.30 s` and fade `5.30-6.10 s`; dip spiral, pillar, and `65`-stud tell to `15%` across `2.25-2.40 s` and hard-cut at `2.40 s`. Colour: `#16191D` sumi stain; `#5E4326` dimmed spiral/pillar during quiet beat.

# Title Wordmark Design Note: ASURA'S PATH

Design Read: Hero title wordmark for a dark-fantasy action-RPG, in a forged Japanese-shrine engraved-inscription style, dial ENERGY 2 / RHYTHM 2 / MOTION 1.

## Letterforms

The wordmark replaces the plain Garamond `TextLabel` with original procedural capitals built from cubic and quadratic Bezier geometry in `tools/gen_title_wordmark.py`, using no font files or third-party assets. Each glyph pairs thick downstrokes (44 to 47 design units) against deliberate hairlines (16.5 to 17.5 units) and concave bracketed serifs. Vertical stems carry 4.5% inward entasis so they read as carved metal rather than rigid bars. Initial `A` rises slightly above the cap line (266 vs 240 units) to anchor the left edge; `R` has a curved sweeping leg; `T` uses splayed hanging serifs; and `H` and `A` use bracketed crossbars. Thick stems, `S` spines, `R`'s leg, and outer `P`/`R` bowl cheeks hold tapered chisel-pointed inline cut-outs (7.5 to 8.5 units) subtracted from the fill alpha, with no baked shadow or glow.

## Ornament and Spacing

Ornament lives on an aligned layer (`wordmark_ornament.png`) tinted flat bronze (`#E1C391`) against the silver-to-old-gold letters (`#E0E3E8` to `#B88F48`). Leading `A` and trailing `H` swashes use taut upward *sori* arcs echoing the stone torii lintel rather than generic swirls. Between `ASURA` and `S`, the apostrophe adapts the game's broken six-spoke prayer wheel (from `DESIGN.md`) with a forged comma tail so it reads as punctuation at a glance and as a shrine mark up close. Beneath the title, a tapered rule breaks around a carved four-petal diamond clasp with detached pips aligned under the word gap. Optical kerning tucks `A` beneath `P` (`-16`) and `T` (`-6`) while keeping baseline serifs and the apostrophe wheel clear.

## Readability at 360 px

Scaled to 360 px wide (`360 x 67`, LANCZOS), every fill stroke clears the 2 px floor: primary hairlines measure 2.53 px (`H` crossbar), 2.58 to 2.64 px (`A` crossbars), 2.60 to 2.86 px (`A` thin legs), 2.60 to 3.31 px (inline stem walls), 2.73 to 3.73 px (`T` crossbar), and 3.01 to 3.09 px (`S`/`U` arches). Narrowest serif blades and lips measure 2.14 to 2.28 px. On `wordmark_preview_phone.png` (`902 x 377`), the wordmark ink spans 360 px.

## Iterations and Critique

Three passes were inspected against dark crops and the dusk capture:

- **Pass 1 to Pass 2**: Fixed slanted `A` feet dipping below `y = 0`, pinched `S` serif joins, a stepped `R` tail tip, a `U` bowl kink, a detached swash above `A`, and rule echoes merging into forks. Flattened `A` feet, rebuilt `S` serifs tangentially, smoothed `R` and `U`, anchored `A`'s spur to its beak, and replaced the forks with detached diamond pips.
- **Pass 2 to Pass 3**: Fixed wide flat `A` tops, near-touching `A-S` serifs at 360 px, and `S` lower-left serif tips thinning to 1.55 px. Converged `A`'s peak cleanly, widened `S` serifs and serif lips above 2.14 px, added `H`/`A` crossbar fillets, and opened `A-S`, `R-A`, and `A-T` kerning.

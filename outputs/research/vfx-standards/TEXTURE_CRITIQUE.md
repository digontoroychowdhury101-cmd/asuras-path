# VFX Texture Critique

Date: 8 Dec 2026
Scope: All 78 procedural textures in `work/vfx-kit/textures/` judged by eye at full size and on both contact sheets against the nine reference clips (`ref01` to `ref09`), `VFX_STANDARD.md`, and `specs/BOSSES.md`.

Verdict totals across 78 textures: 29 keep, 20 fix, 29 redraw.

## 1. All 78 textures

| Name | Ref beat (refNN and time) | Verdict | Why |
|---|---|---|---|
| `accretion_ring` | ref05 1.9 to 7.6 s | fix | Bright inner rim reads well, but the outer body is a flat concentric spin blur instead of ref05's sweeping spiral ribbon arms with dark gaps between them. |
| `bead_chain` | ref04 9.3 to 11.4 s | redraw | Glossy balls with flat round white specular dots on a rigid grey bar read like plastic marbles on wire rather than worn bronze or wood prayer beads on braided cord. |
| `brush_stroke` | ref01 2.7 to 3.0 s, ref09 5.3 to 5.4 s | fix | The left end pinches into a symmetrical spear nib and the bristle lines run too ruler-straight; sumi brush whips need a broad angled entry and uneven dry-brush splits. |
| `brush_stroke_glow` | ref01 2.7 to 3.0 s, ref03 2.6 s | fix | Keeps the same pinched nib on the left, and the heavy blur turns the body into a thick uniform bar instead of a tight hot core tapering into crisp strands. |
| `bubble_rim` | ref05 1.4 to 7.6 s, ref08 1.7 to 1.8 s | keep | Crisp outer rim fading smoothly inward to a clear center matches ref05's rim-lit black sphere and ref08's frosted dome cleanly at game scale. |
| `cone_telegraph` | ref03 0.7 to 2.4 s | fix | A bright flat vertical bar seals the far right end like a sign instead of fading open down the lane, and the interior blur looks muddy beside ref03's crisp inner streaks. |
| `crack_decal` | ref03 3.6 s, ref08 4.9 s | redraw | A solid circular white dot sits dead center with wavy root-like tendrils spreading out like a neuron instead of sharp angular stone fractures around a broken crater. |
| `crack_decal_glow` | ref03 3.6 to 4.6 s, ref08 4.9 s | redraw | Same wiggly branching root network blurred into soft veins around a round white disc instead of sharp glowing fissures cooling in fractured rock. |
| `cross_star` | ref08 1.9 to 2.3 s, ref04 14.0 s | keep | Elongated vertical 4-point star with tight concave pinch and hairline needle tips matches ref08's frost twinkles and stays sharp at small particle sizes. |
| `cross_star_inked` | ref08 1.9 to 2.3 s | fix | Shape reads cleanly in daylight, but tiny detached grey pixels float past all four tips and the thin black outline will soften under mipmapping at 1 to 2 studs. |
| `dash_cone` | ref07 1.1 s, ref01 4.9 s | redraw | Pale low-contrast grey streaks boxed inside ruler-straight top and bottom cone edges lack ref07's hot white nose core and torn flame-feathered tail tongues. |
| `diamond_burst` | ref03 2.5 s, 9.5 s | redraw | Tall lumpy hand-wobbled hollow outline with an empty center misses ref03's wide crackling electric diamond ring with spiked corners and a glowing interior fill. |
| `diamond_burst_inked` | ref03 2.5 s, 9.5 s | redraw | Same wobbly vertical rhombus outline, and black borders on both sides make it read like a thick vector frame instead of a sharp 1-frame release shock. |
| `energy_strip` | ref02 10.8 to 12.9 s, ref04 11.8 to 13.7 s, ref06 8.9 to 10.5 s | fix | Tiles vertically, but leaves 60 percent of the width black, shows a faint mirror pinch at mid-height, and blurs the outer filaments too softly for crisp plasma streaks. |
| `flame_sheet` | ref06 2.5 to 3.0 s, ref07 1.7 to 2.7 s | redraw | Flat two-tone cartoon teeth with odd downward grey icicle dips and a blunt notched middle tongue look like vector clipart rather than sweeping anime fire curtains. |
| `flame_sheet_inked` | ref06 2.5 to 3.0 s, ref07 1.7 to 2.7 s | redraw | Same flat clipart teeth plus a thick solid black horizontal bar across the entire bottom edge that will draw a harsh dark ring around every cylinder base. |
| `flame_strip` | ref07 1.7 to 2.7 s, ref06 2.5 to 3.0 s | redraw | Sideways copy of the same flat two-tone cartoon fire silhouette with blunt notches; lacks bright leading flame edges, hairline whip tips, and dark internal cutouts. |
| `flare4` | ref04 14.5 to 15.4 s, ref06 2.9 s, ref09 11.4 to 12.1 s | keep | Pinpoint core, hairline primary arms, and faint diagonal rays match ref04's quiet glint and read cleanly from small weapon tips up to boss death flares. |
| `glow_disc` | all refs (backing glow) | keep | Smooth radial falloff with no banding or edge clipping works reliably behind sharper foreground shapes. |
| `halftone` | ref03 2.5 s, 9.5 s | fix | Dot taper is clean, but the 0-degree square grid reads like an LED panel; rotating the dot grid 45 degrees and breaking the round outer edge will read like manga tone. |
| `impact_star` | ref01 0.2 s, ref05 7.8 s, ref08 0.0 s | redraw | A hard-edged flat grey circular disc sits behind skinny stick-like spikes like a pinwheel on a coin instead of concave star valleys flowing out of a bright core. |
| `impact_star_glow` | ref01 0.2 s, ref05 7.8 s, ref08 0.0 s | redraw | Heavy blur over the same coin-and-sticks layout turns the core into a soft round blob with muddy unequal arms instead of ref05's broad-based blazing starburst. |
| `impact_star_inked` | ref01 0.2 s, ref08 0.0 s | redraw | Black outline accentuates the circular center disc, making it read like a cartoon naval mine or sun sticker rather than a jagged impact flash. |
| `ink_splash` | ref01 3.1 s, ref03 2.5 s | redraw | Solid flat white blob with rounded finger bumps and smooth geometric oval drops reads like vector paint clipart instead of dry-brush ink splatter with tapered flicks. |
| `ink_wisp` | ref03 3.6 to 4.6 s | keep | S-curved sumi brush stroke with dry-brush internal splits and a hairline upper taper matches ref03's rising post-blast ink wisps and reads cleanly at game scale. |
| `lens_streak` | ref04 15.9 to 19.7 s, ref09 0.6 s | keep | Razor-thin horizontal streak with a hot pinpoint core and smooth fade to both ends matches ref04's anamorphic flare cleanly with no edge clipping. |
| `lightning_a` | ref05 2.0 to 7.5 s, ref07 3.4 to 4.2 s | fix | Main path has soft low-amplitude wiggles instead of ref05's sharp angular zigzags, and its side forks are ruler-straight 1-pixel diagonal lines. |
| `lightning_b` | ref05 2.0 to 7.5 s, ref07 3.4 to 4.2 s | redraw | Main bolt and lower forks dip off the bottom border and clip hard at the PNG edge, creating a visible cutoff on Beams; corner angles are also too soft. |
| `lightning_c` | ref05 2.0 to 7.5 s, ref07 3.4 to 4.2 s | fix | Four ruler-straight 1-pixel stick lines shoot off the right side instead of jagged electrical branches, and the main bolt needs sharper 45-degree kinks and width shifts. |
| `lightning_d` | ref05 2.0 to 7.5 s, ref07 3.4 to 4.2 s | fix | Gentle wavy line with one straight hairline branch on the right reads too soft and calm next to ref05 and ref07's snapping jagged arcs. |
| `lotus_petal_4x4` | ref09 7.8 to 9.4 s, 11.1 to 11.3 s | fix | Rigid flat symmetrical leaf spinning only around its vertical spine collapses to a 1-pixel stick on frames 5 and 13; needs cupped curvature, softer midrib, and pitch tumble. |
| `needle_a` | ref04 0.8 to 2.2 s, ref08 0.0 s, 1.5 s | keep | Clean two-tone faceted sliver tapering to a top hairline with a narrow tapered base avoids the arrow-cursor look and holds sharp edges in motion. |
| `needle_a_inked` | ref04 0.8 to 2.2 s, ref08 0.0 s | keep | Two-tone faceted body with bold black outline reads crisply on bright snow and stone; only tiny flaw is a 2-pixel grey whisker above the top tip. |
| `needle_b` | ref04 0.8 to 2.2 s, ref08 0.0 s | keep | Slight curved asymmetry adds variety beside `needle_a` while keeping crisp two-facet shading and a razor tip. |
| `needle_b_inked` | ref04 0.8 to 2.2 s, ref08 0.0 s | keep | Bold daylight outline holds the curved silhouette and two-tone facet shading cleanly at game distance. |
| `needle_c` | ref04 0.8 to 2.2 s, ref09 6.2 to 7.0 s | keep | Slender faceted shard tapers cleanly to a hairline point and pairs well with `needle_a` and `needle_b` in radial bursts. |
| `needle_c_inked` | ref04 0.8 to 2.2 s, ref09 6.2 to 7.0 s | keep | Crisp thin silhouette stays legible against bright terrain, with only slight rounding at the bottom point from outline width. |
| `needle_strip` | ref01 4.9 s, ref08 1.5 s, ref09 8.9 s | keep | Horizontal faceted spear strip with bright upper plane, shaded lower plane, and smooth right hairline taper reads sharply on Beams. |
| `needle_strip_inked` | ref03 2.6 s, ref08 1.5 s | keep | Crisp black outline holds the two-tone faceted beam silhouette cleanly in daylight without arrow-cursor artifacts. |
| `ribbon_band` | ref01 0.3 to 0.5 s, ref05 1.9 to 7.6 s, ref06 0.6 to 1.2 s | redraw | Three textbook sine curves plotted over blurred horizontal noise read like an oscilloscope trace instead of painterly dry-brush ribbons with torn cutouts. |
| `salt_grit` | ref01 2.4 to 2.6 s (BOSSES.md 8.2.2) | keep | Faceted matte grains and fine specks read honestly as non-magical salt at LightEmission 0, though spreading the central clump slightly would cut sprite repetition. |
| `scorch_trench` | ref03 3.6 to 5.3 s | redraw | Tapered grey icicle filled with smooth rounded contour loops reads like puzzle pieces or brain folds instead of a torn charred gouge across stone. |
| `scorch_trench_glow` | ref03 3.6 to 4.6 s | redraw | Glowing smooth amoeba loops inside an icicle miss ref03's straight blazing central fissure flanked by sharp angular fractures. |
| `seal_decal` | ref08 0.1 s | keep | Double octagon, ticked outer circle, and dry-brush enso ring read clearly in greyscale from 12 to 100 studs; the eight petals are a bit geometric but hold up on the floor. |
| `seal_decal_inked` | ref08 0.1 s | keep | Crisp black outlines keep the double octagon, outer ticks, and enso stroke sharp against bright Frostmere snow and Saltreach sand. |
| `shard_a` | ref04 0.8 to 2.2 s, ref08 0.5 to 0.8 s | redraw | Deep V-notch cutout at the bottom makes it read like a mouse arrow cursor or chevron badge instead of a broken crystal or rock shard. |
| `shard_a_inked` | ref04 0.8 to 2.2 s, ref08 0.5 to 0.8 s | redraw | Black outline stresses the mouse-pointer silhouette and wipes out internal facet shading, turning slam bursts into flying cursor icons. |
| `shard_b` | ref04 0.8 to 2.2 s, ref08 0.5 to 0.8 s | redraw | Skewed twin of `shard_a` with the same deep chevron bottom notch; needs an angular broken crystal or stone base. |
| `shard_b_inked` | ref04 0.8 to 2.2 s, ref08 0.5 to 0.8 s | redraw | Flat white cursor shape with black outline repeats `shard_a_inked` almost identically and lacks facet contrast. |
| `shard_c` | ref04 0.8 to 2.2 s, ref08 0.5 to 0.8 s | redraw | Third copy of the same V-notched mouse arrow shape, giving almost no silhouette variety across `shard_a` to `_c`. |
| `shard_c_inked` | ref04 0.8 to 2.2 s, ref08 0.5 to 0.8 s | redraw | Same flat white cursor icon with black border; needs a solid chipped polygonal base and internal facet ridge lines. |
| `shock_ring` | ref02 10.8 s, ref05 1.4 s, 7.9 s | keep | Sharp outer leading edge fading smoothly inward matches ref02 and ref05's concentric and tilted shockwaves cleanly. |
| `shock_ring_broken` | ref08 4.9 to 5.5 s | fix | The four arc segments end in hard straight radial pie-slice cuts instead of tapering into sleek curved crescent tips like ref08's spinning ground rings. |
| `shock_ring_inked` | ref03 2.7 s, ref08 0.1 s | keep | Crisp double-outlined ring holds strong silhouette contrast across sunlit courtyards and bright snow. |
| `slash_crescent_core` | ref01 3.0 s, ref08 0.2 to 0.4 s | keep | Sweeping dry-brush crescent with internal ink splits and a hairline right tail reads sharply in motion; only minor nit is the slightly blunt lower-left nose. |
| `slash_crescent_inked` | ref01 3.0 s, ref08 0.2 to 0.4 s | fix | Loses all dry-brush streak texture and becomes a smooth empty banana outline with a rounded left nose, reading stiff beside `slash_crescent_core`. |
| `slash_crescent_rim` | ref01 3.0 s, ref08 0.2 to 0.4 s | keep | Crisp bright leading outer arc with curved brushed flow lines tapering to a razor right tail layers cleanly over `slash_crescent_core`. |
| `slash_line_core` | ref01 2.7 s, 0.2 s | keep | Clean double-tapered needle diamond with opaque core and hairline tips recreates ref01's 1-frame black-core X-cut cleanly. |
| `slash_line_glow` | ref01 2.7 s, 0.2 s | keep | Matching bright rimmed diamond halo with a softer interior frames `slash_line_core` just like ref01's glowing-rimmed black X-slash. |
| `slash_strip` | ref01 3.0 s, ref07 3.4 s | fix | Good bright top edge and dry-brush bleed, but the leading right edge clips off vertically right before the border instead of tapering to a sharp point. |
| `smoke_toon_4x4` | ref01 2.4 to 2.6 s, ref07 1.2 to 1.6 s, 2.9 to 4.6 s | fix | Good cel shading, but frames 1 to 10 only scale up one frozen cauliflower silhouette with no lobe roll before noisy erosion chews frames 11 to 16. |
| `smoke_wisp_4x4` | ref01 5.5 s, ref06 5.4 s, ref07 2.9 s | redraw | Bulbous sausage lobes with shiny bevel specular highlights read like an inflated plastic balloon animal or pretzel, opposite to sparse torn wisps. |
| `snowflake6` | ref08 0.5 to 0.8 s | keep | Crisp geometric 6-point frost crystal with inner star web reads clearly at 0.5 to 1.0 stud particle size and delivers rule 10's graphic layer. |
| `snowflake6_inked` | ref08 0.5 to 0.8 s | keep | Clean black border around every branch keeps the snowflake graphic crisp on bright Frostmere snow without clogging the center. |
| `spark_streak` | all refs (VelocityParallel sparks) | fix | Good downward taper, but a faint horizontal glow shelf clips straight across the top border behind the head, and the leading tip is slightly blunt. |
| `speedlines_linear` | ref03 2.5 s, ref07 1.1 s | redraw | Uniform 1-to-2 pixel dashes with flat cut ends look like scanline static and will shimmer or vanish under mipmapping instead of reading as bold tapered manga lines. |
| `speedlines_radial` | ref04 6.2 s, 11.6 s, ref06 3.1 to 4.8 s | keep | Grouped clusters of bold and fine tapered radial needles framing an open center match ref04 and ref06's graphic impact cuts cleanly at screen scale. |
| `spike_ring` | ref09 7.7 s | fix | Uniform ring with 12 identical clock-spaced straight triangle teeth feels mechanical beside ref09's organic ring with flaring concave cusps and radial energy flow. |
| `spike_ring_inked` | ref09 7.7 s | fix | Same rigid geometric sun silhouette, plus muddy blurred black halos around the teeth and faint detached grey whiskers sticking past every tip. |
| `spiral` | ref03 0.8 to 2.4 s, ref04 11.8 to 14.4 s, ref06 6.1 to 8.6 s | fix | Smooth 3-arm swirl turns cleanly, but its soft airbrushed edges lack ref03's torn dry-brush ink bite and ref04's denser fluid arms with dark troughs. |
| `spoke_wheel` | ref09 12.3 s | redraw | Delicate thin outer circle with 16 faint floating grey slivers misses ref09's thick blazing supernova rim pierced from core to edge by wide bold light needles. |
| `star_decal` | ref08 0.1 s, 5.0 s | redraw | Solid circular core with jagged comic-book rays and a thin bevel rim misses ref08's crisp double-lined geometric star polygon with frosted inner facets. |
| `star_decal_inked` | ref08 0.1 s, 5.0 s | redraw | Flat solid white cartoon explosion sticker with black border reads like a comic sound-effect graphic rather than an etched ground star decal. |
| `swirl_shell` | ref06 5.1 to 5.3 s, 6.1 to 8.6 s, ref07 2.9 to 3.1 s | redraw | Blurry horizontal zebra-like noise bands with muddy double-contour rings and wide blank gaps look like low-res lava-lamp blobs rather than sharp swirling plasma or dark smoke domes. |
| `talisman_4x4` | ref09 7.8 to 9.4 s (BOSSES.md 4.2, 4.4, 4.5) | fix | Spins around its long axis to a 1-pixel stick, shows blank serrated grey rectangles on half the frames that pop against the bordered front, and the bottom `+` square reads like a first-aid icon. |
| `void_disc` | ref05 1.4 to 7.6 s | keep | Solid disc with clean 3-pixel anti-aliased edge works reliably as a matte ink event horizon paired with `bubble_rim`. |
| `wind_arcs` | ref01 1.7 to 2.2 s, ref08 0.2 to 0.4 s | keep | Four nested curved arcs with clean weight hierarchy and smooth hairline tapers at both ends match ref01's neutral spin air rings cleanly. |
| `wind_ring` | ref08 1.2 to 1.4 s, ref01 5.0 to 5.2 s | keep | Diagonal helical wind streaks over a crisp leading ridge tile cleanly around U and match ref08's cylindrical projectile air tunnel in motion. |

## 2. Ten weakest textures (worst first)

1. **`smoke_wisp_4x4`** (ref01 5.5 s, ref06 5.4 s, ref07 2.9 s)
   - Problem: Inflated bulbous sausage lobes with shiny top-left bevel shading read like a plastic balloon animal or pretzel, and frames 1 to 8 barely move before noise chews the edge.
   - Fix: Drop all round lobes and bevel specular highlights. Draw 3 to 5 thin curling ink-smoke ribbons per frame with jagged torn alpha edges, keeping fill under 35 percent of the cell. Start as a tight twisted knot on frames 1 to 3, stretch upward and split into 4 to 6 separated rising strands across frames 4 to 12, and break into scattered thin wisps on frames 13 to 16.

2. **`scorch_trench`** (with **`scorch_trench_glow`**, ref03 3.6 to 5.3 s)
   - Problem: Both textures use smooth rounded noise contour loops inside a tapered icicle silhouette, reading like puzzle pieces or amoeba folds instead of charred broken ground and a straight cooling fissure.
   - Fix: Replace the smooth contour loops with a jagged torn trench outline widest across the upper 25 percent and fraying into dry soot streaks over the lower 60 percent. In `scorch_trench`, paint stippled char density and straight angular rock fracture lines branching off the center at 30 to 50 degrees. In `scorch_trench_glow`, draw one sharp straight central energy crack (4 percent wide at the impact end, tapering to a hairline over the last 40 percent) with short jagged polygonal side cracks and zero closed loops.

3. **`impact_star`** (with **`impact_star_glow`** and **`impact_star_inked`**, ref01 0.2 s, ref05 7.8 s, ref08 0.0 s)
   - Problem: A hard-edged flat grey circular disc sits in the center with skinny straight spikes stuck around it like a pinwheel on a coin. The inked version makes the round center button even louder.
   - Fix: Delete the circular center disc completely. Draw 10 to 12 uneven spikes whose bases flare wide and join in deep concave curved valleys (valley radius 18 to 22 percent of image width, outer tips reaching 75 to 95 percent). Run a continuous luminance falloff from pure white across the core (0 to 25 percent radius) out along each spike spine, tapering every spike to a hairline over its outer 50 percent.

4. **`flame_sheet_inked`** (with **`flame_sheet`** and **`flame_strip`**, ref06 2.5 to 3.0 s, ref07 1.7 to 2.7 s)
   - Problem: Flat two-tone cartoon fire teeth with odd downward grey dips and a blunt notched center tongue read like clipart. Worse, `flame_sheet_inked` draws a thick solid black horizontal bar straight across the bottom edge because alpha stays opaque down to V = 1.
   - Fix: Fade alpha cleanly to zero across the bottom 10 percent of the sheet so the outline pass never stamps a black bottom bar on cylinder meshes. Redraw 6 to 8 overlapping asymmetric tongues leaning 10 to 20 degrees with S-curved whip tips tapering to hairlines over the top 35 percent. Remove the downward grey dips, carve 4 to 6 sharp dark teardrop cutouts inside the mid-body, and step luminance from hot bright lower bases to darker outer licks. Apply the same silhouette redraw sideways for `flame_strip`.

5. **`shard_a`** (with **`shard_a_inked`**, **`shard_b`**, **`shard_b_inked`**, **`shard_c`**, **`shard_c_inked`**, ref04 0.8 to 2.2 s, ref08 0.5 to 0.8 s)
   - Problem: All three shapes share a deep concave V-notch at the bottom that reads unmistakably as a mouse arrow cursor or chevron icon, and the inked variants wipe out all internal facet shading into flat white fill.
   - Fix: Close the bottom V-notch completely and replace it with an angular fractured rock or crystal base cut at a 15 to 30 degree slant with 2 to 3 chipped step facets. Give the three variants distinct proportions: `shard_a` a broad wedged monolith, `shard_b` a tall narrow splinter, and `shard_c` a skewed curved tooth. Keep a crisp lit-versus-shaded central facet ridge line inside all three `_inked` versions.

6. **`crack_decal`** (with **`crack_decal_glow`**, ref03 3.6 s, ref08 4.9 s)
   - Problem: A solid circular white sticker dot sits dead center with smooth wiggly root tendrils radiating out like a neuron or tree roots instead of shattered stone.
   - Fix: Replace the round center dot with an irregular 5-to-7 sided crushed crater core (6 to 10 percent width) broken up by dark rubble chips. Draw 7 to 9 primary cracks from straight angular line segments with sharp 25 to 55 degree bends every 10 to 15 percent of length and zero smooth sine curves. Start cracks 4 to 6 pixels wide at the crater, taper them cleanly to 1-pixel hairlines at the tips, and add short angular cross-fractures linking adjacent cracks near the center.

7. **`swirl_shell`** (ref06 5.1 to 5.3 s, 6.1 to 8.6 s, ref07 2.9 to 3.1 s)
   - Problem: Blurry horizontal noise stripes with muddy double-contour rings and large empty white gaps read like low-res lava-lamp blobs rather than sharp swirling cyclone bands or turbulent explosion clouds.
   - Fix: Draw tileable diagonal flow bands tilted 20 to 30 degrees across U and V using crisp curled brush strokes rather than thresholded Gaussian noise. Fill 60 to 70 percent of the tile with sweeping bright arcs sitting right against sharp dark negative pockets, giving each band a hard cel-edged leading crest and a feathered trailing tail.

8. **`lightning_b`** (with **`lightning_a`**, **`lightning_c`**, **`lightning_d`**, ref05 2.0 to 7.5 s, ref07 3.4 to 4.2 s)
   - Problem: In `lightning_b`, the main bolt and lower forks dip straight off the bottom border and clip hard at the texture edge, which cuts off visibly on Roblox Beams. Across all four variants, main-bolt bends are too gentle and side forks are ruler-straight 1-pixel stick lines.
   - Fix: Clamp every vertex and fork endpoint inside the middle 70 percent of V (15 to 85 percent height) so nothing touches the top or bottom edge. Build each main bolt from 8 to 12 straight segments with sharp 35 to 60 degree zigzag bends and varied stroke width (widest near mid-span, tapering toward both ends). Redraw every fork as a 3-to-5 segment jagged polyline tapering in width to zero, never a single straight line.

9. **`diamond_burst`** (with **`diamond_burst_inked`**, ref03 2.5 s, 9.5 s)
   - Problem: Tall lumpy hand-wobbled hollow outline with an empty center misses ref03's wide horizontal crackling electric diamond shock core.
   - Fix: Stretch the silhouette wider horizontally (roughly 4:3 width to height) and sharpen all four corners into crackling outward needle spikes that taper to hairlines over the outer 30 percent. Replace the rounded low-frequency edge wobbles with crisp angular jagged notches along the rim, and add a soft translucent bright interior glow (25 to 40 percent opacity) so it reads as an energy shock rather than an empty frame.

10. **`spoke_wheel`** (ref09 12.3 s)
    - Problem: Thin faint double outer wire circle with 16 isolated floating grey slivers that neither reach the center nor pierce the rim feels like a clock diagram instead of a supernova shockwave.
    - Fix: Thicken the main ring to 4 to 6 percent of image width with a solid pure-white core and soft inner glow. Run 12 to 16 bold unequal light needles directly out from a blazing central core (radius 20 percent) straight through the ring, extending 15 to 25 percent past the outer rim and tapering to hairlines over their last 35 percent. Make 4 to 6 primary rays twice as wide as the secondary spokes so the burst reads with punch in 1 frame.

## 3. Missing textures

These are world, ground, mesh, and particle shapes present in the reference clips and required by `specs/BOSSES.md` or `VFX_STANDARD.md` that no current texture covers. Camera and post effects are skipped.

| Proposed name | Ref beat | Moves in BOSSES.md that need it | Description | Size |
|---|---|---|---|---|
| `ground_boil_mask` | ref06 1.3 to 2.3 s | Titan `MagmaWake`, Wu `BloodflameRitual` | Radial tileable boiling floor energy mask with crisp dark ink cavities and bright glowing veins between pockets. | 1024 x 1024 |
| `geyser_crest_4x4` | ref03 3.0 to 3.5 s | Wyrm `HeavenlyBreathRun`, Shen `BloodWave`, Titan `MagmaWake` | 4x4 flipbook of arcing energy splash plumes erupting and curling under thick opaque dark ink crests. | 1024 x 1024 |
| `mist_cloud_soft` | ref08 0.0 s, 1.9 to 2.3 s; ref02 10.8 to 12.9 s | Baize `MeteorPounce`, `Intro / Death`; Wyrm `StormVanish`, `HeavenlyBreathRun`, `Intro / Death`; Shen `Intro / Entry`; Wu `BloodflameRitual` | Soft painterly curling cold-mist and incense cloud puff with smooth core and feathered rim, no hard cel outline. | 512 x 512 |
| `crystal_spike_surface` | ref04 0.8 to 2.2 s; ref08 0.5 to 0.8 s | Baize `MeteorPounce`, `Phase Change`; Bull `ColossalHammer`; Shen `GuandaoSkyfall`; Titan `WorldTremor`, `CryptHand`; Wyrm `Orbit`, `DescendingThunder` | Faceted vertical height gradient for 3D spike MeshParts: dark grounded base, mid-tone facets, bright tip, and sharp internal fracture veins. | 512 x 512 |
| `blast_cone_inked` | ref03 2.6 to 2.9 s | Zhao `LightningSpear`, Bull `IronCharge`, Shen `PhantomDrift`, Wyrm `HeavenlyBreathRun` | Tileable forward arrowhead plasma streaks bounded by bold opaque dark ink cel-outline bands for directional lunge and breath cones. | 1024 x 512 |
| `sawtooth_crown_band` | ref06 1.3 to 2.3 s; ref07 3.2 to 3.3 s | Titan `MagmaWake`, Wyrm `WingSweep`, `Orbit`; Shen `BloodWave` | Tileable strip of backward-swept jagged shockwave fins and notched curved wing-blade silhouettes for flaring ring and wing meshes. | 1024 x 256 |
| `void_eye_almond` | ref09 2.2 to 2.8 s | Shen `Phase 2 Transition` ("The Sundered Host"), Wu `Phase Change` ("Vow Unmade") | Sharp glowing almond eye silhouette with bright inner core bloom and razor-tapered outer corners for dark rift reveals. | 512 x 256 |
| `rift_plasma_strip` | ref09 1.1 to 2.1 s, 7.8 to 9.4 s | Shen `Phase 2 Transition`, Wu `Shadow-step`, `Phase Change`; Wyrm `HeavenlyBreathRun`; Twins `Oath of the Fallen` | Tileable wavy crackling energy ribbon with bright core and torn feathery edges for vertical rift rails and roaring beam streams. | 1024 x 256 |
| `star_5pt_flash` | ref09 12.2 s | Wyrm `HeavenlyBreathRun`, Wu `BloodflameRitual`, `StarlessSingularity`; Shen `Phase 2 Transition` | Crisp 5-point lock-in starburst with razor-tapered points and hot core for the 1-frame pre-fire cue before beams and detonations. | 512 x 512 |
| `shadow_pool_ink` | ref09 4.8 to 5.7 s; ref02 10.5 s | Shen `Phase 2 Transition`, `CrimsonEmbrace`; Wu `StarlessSingularity`, `BloodflameRitual` | Opaque ragged-edged sumi-ink ground pool with swirling dry-brush perimeter for dark anchors under charges and phase shifts. | 512 x 512 |

## 4. Two textures that already match their clips best

1. **`wind_ring`** (ref08 1.2 to 1.4 s, ref01 5.0 to 5.2 s)
   - Why it works: Diagonal helical air streaks cross the strip at a clean grazing angle, tile smoothly around U with no visible seam or mirror pinch, and sit over one crisp bright leading-edge ridge. Dark negative space separates the bright streaks so they never wash into a grey blur when wrapped onto a moving ring or cylinder mesh.
   - What redraws should keep: Pair one strong leading silhouette ridge with angled directional streaks of varied thickness, and leave clean dark gaps between strokes (`swirl_shell`, `ribbon_band`, `energy_strip`, and `dash_cone` all need this discipline).

2. **`speedlines_radial`** (ref04 6.2 s, 11.6 s; ref06 3.1 to 4.8 s)
   - Why it works: Bold wedge clusters alternate irregularly with razor-thin needles, every line tapers smoothly to a point toward the open center, and the pure black-and-white contrast holds crisp edges at screen scale without grey haze. The open framing circle keeps the fighter readable during a 1-frame impact cut.
   - What redraws should keep: Vary line weight dramatically in uneven groups instead of uniform 1-pixel spacing, taper every stroke sharply over its last 40 percent, and keep high contrast between solid core shapes and clean empty space (`speedlines_linear`, `spoke_wheel`, `impact_star`, and `spike_ring` should follow this exact rhythm).

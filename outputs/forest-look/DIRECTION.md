# Start forest look: direction sheet (forest-look, 12 Dec 2026)

Target: `assets/source/overworld/forest_look/creator-forest-reference.webp` (creator, 12 Dec). Built things in it (castle,
arch, banner, skull) are ignored; our own canon keeps those.
Today: `outputs/claude-open-world-2026-11-14/captures/studio-look-card/bellwood_card_pass2_base.jpg` and
`bellwood_open_ground_pass2.jpg` (10-11 Dec look card). Earlier world look: `docs/reference/creator-videos-2026-12-10/02_world_look.md`.

## What the reference is

- Colossal trunks, 3 to 6 character heights wide at the base, rising out of frame. Bark dark brown-grey, deep vertical
  furrows, moss climbing the root flare.
- Surface roots spread 2 to 3 trunk widths from the base, arching over the ground, heavy moss on top.
- Closed canopy high overhead; sky only as pale gaps. Light is soft and overcast from above; no hard sun shadows.
- Depth by fog: the second row of trunks is mid-grey, the third a pale silhouette. Fog colour pale grey-green.
- Understory waist-high and dense at the edges: ferns, ivy, a few red-leaved shrubs, red-capped mushrooms in clumps
  on roots; mossy boulders; a leaf-litter path; a small rocky stream.
- Palette: green-black shadows, desaturated moss green, fog grey, crimson accents (mushrooms, leaves, a few soft glows).

## Gaps, largest first

1. Trees. Ours are small, bright, low-poly cartoon broadleaf and pine with thin trunks; the reference is all trunk.
   Needs a colossal trunk model with furrowed bark and root flare (audit pending on whether any asset reaches it).
2. Open sky and meadow. Ours shows big sky and open grass; the reference is enclosed. Fewer, far larger trees placed
   closer to the path, with canopy masses overhead, close the space.
3. Light and grade. Ours: bright midday, saturated yellow-green, hard shadows. Target: dim, soft, desaturated,
   cool-green shadows, pale grey fog. Code only (`Profiles.Forest`), the cheapest change.
4. Ground. Terrain Grass with tall yellow-green decoration blades. Target: dark leaf litter, moss, ferns. Grass
   decoration is global, so the forest floor wants a non-Grass terrain material plus darker colour. The terrain
   generator is perf-lag's lane, so that goes as a cross-lane request.
5. Understory: ferns, mushrooms, mossy boulders, hanging moss. Existing assets where they reach; new models otherwise.
6. Depth fog without losing the far view: Atmosphere is global, and `test_weather_composition` holds clear air thin
   so the summit temple reads from the glade (C3 fault F). Options are weighed in the decision log below.

## Decisions

- 12 Dec: the 10 Dec world-look pilot (bright, luma target 140 to 170) gives way to the 12 Dec reference in the start
  forest only; the other four biomes keep the pilot. Reason: the 12 Dec ask names the start forest and comes with an image.

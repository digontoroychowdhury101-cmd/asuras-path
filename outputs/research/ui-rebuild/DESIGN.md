# Asura's Path UI rebuild: critique and design system

Date: 3 December 2026. Applies to the combat HUD, character creation, the Arsenal and the title screen.
Companion files: `UI_RESEARCH.md` (shipped-game research), `output/imagegen/icons/` (icon inspiration sheets).

## Critique of the three inspiration images

### 1. "DANGERED" combat HUD concept
Keep:
- The long cinnabar health trough low and centred, with a thinner bar above it. A fighter's eyes sit near the centre of the screen, and this puts health one glance below the fight.
- A small alert at top centre, set apart from everything else.
- Three numbered quick slots under the health bar, and a flask count beside it.

Slop or illegible at game scale:
- A blueprint grid and a faint rune arc cover the whole screen. They are texture with no job, they show through the fight, and the runes are fake script.
- The dragon watermark and the frame drawn round the screen edges. A HUD must not frame the game.
- Three identical red bars at top left, each with a tiny icon. They have one colour and no labels, so stamina, health and aether can't be told apart at a glance.
- The giant purple bar on the right is a second accent in a different hue, the biggest object on screen, and its purpose is unclear.
- The title "DANGERED" isn't English, and "HOLD YOUR GROUND AND DON'T DIE" is a tutorial line shouted at full width.
- The endcaps are thorny filigree about 40 px tall. At 1080p they read as noise, and on a phone they become a smudge wider than the bar.
- The flourishes on the character portrait and the vertical name "JRAN" use stock clip-art ornament.

### 2. Ornate bar frame
Keep:
- Bright hairlines that run past the frame's ends, a small jewel at the centre, and a stone-pale inner trough. These are good ideas for a boss bar, which can afford one ornament.

Slop:
- The thorn claws at each end are as big as the bar itself. They would hide damage numbers and the fight behind them.
- The glow comes from every edge at once. The tree-of-life and the rune circle in the background have nothing to do with the bar.
- The marble fill fights any colour placed on it. A health bar needs a dark, flat trough so the colour of the fill carries the meaning.

### 3. Character-creation screen
Keep:
- Three columns: options on the left, the figure in the centre on a lit floor, and a lore card on the right that describes the choice. Keep the left/right arrow selectors and the single primary button at bottom right.

Slop or wrong for us:
- It offers choices we can't honour. "Lineage", "Aether colour", "Eyes" and "Markings" have no data behind them in our profile, and the passive traits ("Adaptable", "Quick Learner") aren't game rules. A creator must offer only what the game saves.
- Both panels are drawn as heavy parchment cards with corner brackets, so the screen has four borders around three ideas.
- Every row label is set in wide-tracked capitals, and the eye can't find the current choice. The values compete with the labels.
- The name field breaks the fiction: the Emissary is named by the story, and Roblox already shows the player's display name.

## What we build instead (shared rules)

- **No screen frame, grid, watermark or rune texture.** The game world is the background. Panels appear only where there is text to read.
- **One accent per screen.** Cinnabar is only for health and danger. Burnished gold is only for the focused or selected thing. Jade is only for aether (Qi). Everything else is ivory on lacquer black.
- **One ornament per screen:** the broken six-spoke prayer wheel, the game's own mark. It goes on the boss bar's centre seal, the title divider, the selected item in the Arsenal and the creator's floor ring. It appears nowhere else.
- **Forged, not filigreed.** Bars are lacquer troughs with a 1 px bronze rim and short chisel-cut ends (a narrow wedge, never a claw). Any ornament fits inside the bar's own height plus 4 px.
- **Type:**
  - Garamond capitals only for names: boss names, the item name and the screen title. They are tracked wide, and there is one such line per region.
  - Everything else is sentence case in Gotham. Numbers sit in a fixed-width slot.
  - Minimum 12 px at a 360 px tall viewport.
- **Motion:**
  - Bars ease, never jump. A chip trail of pale lost health holds for 0.4 s, then drains.
  - Panels slide 12 px and fade in about 0.18 s.
  - Nothing pulses forever except a real countdown.
  - The reduced-motion setting turns slides into fades.
- **Calm by default:** out of combat, the posture bar fades away and the vitals dim. They come back on damage, a lock-on or a skill used.

## Facets

1. **Combat HUD**
   - Bottom centre: a thin straw-gold posture line above the health trough, then the health trough (cinnabar, with ember for recoverable health and a hatched scar for the lowered ceiling).
   - Below that, stamina in bone and a jade aether line.
   - At the health trough's left end, a gourd emblem with the flask count. The weapon name sits small above the right end.
   - The skill slots and the action bar keep their positions and take the same lacquer and bronze.
   - The boss bar stays at top centre, 50% of the screen wide.
     - It departs from Elden Ring's bottom-centre bar, because our own vitals hold the bottom centre.
     - The name is set in Garamond capitals above the bar. The wheel seal sits at the bar's centre, and posture runs as a hairline under it.
2. **Character creation**
   - It shows only the free appearance slots the profile saves: skin, hair, wraps, accessory. Each one is equipped through the existing EquipCosmetic call.
   - Left: a narrow option list with arrow selectors.
   - Centre: the live character, lit, on a floor ring, framed by the camera.
   - Right: one quiet line about the Emissary.
   - "Enter the Path" commits the choice.
   - Newcomers see it once, after the title screen. Players can reopen it from the Respite menu.
3. **Arsenal**
   - The tabs stay a single row above the content, because the equipment list already holds the left column. They are set in Garamond with a fading gilt hairline under the open tab, not a filled block.
   - In the item list, the wheel seal marks the selected item, replacing the coloured stripe.
   - The item name is set in Garamond. The equipment list gets clear rows.
   - Inspection opens through the existing ItemInspection API, unchanged.
4. **Title screen**
   - A real-time twilight pampas field, a stone torii and hazy mountain ranges behind, with slow camera drift and mouse parallax.
   - The loading screen is the same field: it is built in `ReplicatedFirst` while the game loads, so the first thing a player sees is already 3D.
   - It is built from parts, not Terrain. Streaming drops distant client Terrain, so a Terrain field vanished before the title opened.
   - Each pampas clump is one painted alpha card turned to the lens. The feather heads stay cream against the low sun because the card takes only a third of the scene light.
   - Left third: "ASURA'S PATH" in Garamond capitals over a hairline with the wheel divider.
   - Below it, two menu lines: "Begin Journey" and "Settings". Hovering draws a gold hairline under a line.

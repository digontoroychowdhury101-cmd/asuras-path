# Inspection reference: video analysis

Source: `C:\Users\disha\Downloads\v15044gf0000dba4nn7og65usu4ulbp0 (1).mov` (same file as the `.mov` without the suffix).

## How these numbers were obtained

- The clip was read by a multimodal agent (`agy`, Gemini 4 Neon High) running read-only. It reported decoding all 415 frames at 30.00 fps and measuring motion, easing and UI boxes per frame. The Claude session could not view frames directly, so the figures below are that agent's measurements, not independent checks.
- Values marked **est.** are visual estimates. Values marked **meas.** came from frame-to-frame motion measurement. **UNSURE** means the clip does not show it clearly.
- Scale: the clip is a 480 x 854 portrait export. The game occupies the lower 480 x 233 band. The UI percentages below are of that band, so micro-text (under about 5 px tall) could not be read.

## What the clip is

- Gameplay runs 0.00 to 9.80 s. A 4.0 s outro card follows and is not part of the game.
- Scope: one item type only, a katana, in the **Arsenal** weapon tab. It shows six camera states: overview, Blade, Guard, Collar, Pommel and Grip.
- It does **not** show armour, a character, talismans, a main-menu entry into the Arsenal, drag-to-orbit, zoom controls, auto-spin, or a lore panel.

## 1. Camera transitions

Path: Arsenal overview (`Tidewrit`) → Blade → Guard → Collar → Pommel → Grip → pull-back to overview (`Custom Sword`). Entry from the menu is not shown; the clip starts already inside the Arsenal overview.

| # | Time (s) | Move | Easing (meas.) | Framing change |
|---|----------|------|----------------|----------------|
| 0 | 0.0 to 0.5 | Hold | none | Overview: katana level on a twin-post stand, centred |
| 1 | 0.5 to 1.3 | Dolly-in, orbit, slight pitch up | ease-in-out, no overshoot | To a diagonal Blade close-up |
| 2 | 1.37 | Part swap (instant, 1 frame) | none | Blade variant changes; same angle |
| 3 | 1.4 to 2.2 | Slow dolly-in and pan along the blade | ease-in-out, settles 2.17 | Tighter, toward the blade-to-collar junction |
| 4 | 2.2 to 3.0 | Orbit, pan right, slight pull-back | ease-in-out, fastest 2.3 to 2.8 | Three-quarter view on the Guard |
| 5 | 3.03 | Part swap (instant) | none | Guard variant changes |
| 6 | 3.0 to 3.9 | Orbit around the guard and hilt | ease-in-out, peak 3.5 to 3.8 | Steeper view down the hilt |
| 7 | 3.9 to 4.7 | Fast orbit, to near profile, then dolly-in | ease-in-out, profile near 4.0 to 4.3 | Tight side view on the Collar |
| 8 | 4.70 | Part swap (instant) | none | Collar variant changes |
| 9 | 4.7 to 5.6 | Slow zoom-in, slight drift | ease-out, dead stop at 5.60 | Macro on the Collar |
| 10 | 5.6 to 6.4 | Fast pan right along hilt, slight pull-back | ease-in-out, pan 5.77 to 6.10, settle 6.13 to 6.40 | To the Pommel |
| 11 | 6.43 | Part swap (instant) | none | Pommel variant changes |
| 12 | 6.5 to 7.3 | Orbit, slight zoom-in | ease-in-out, peak 6.87 to 7.03 | Closer on the Pommel |
| 13 | 7.3 to 8.1 | Pan left, slight pull-back, yaw | ease-in-out, S-curve, no overshoot | Across the grip |
| 14 | 8.13 | Part swap (instant) | none | Grip variant changes |
| 15 | 8.2 to 9.0 | Slow pan right | ease-in-out, settle 8.97 | Shows the wrap |
| 16 | 9.03 to 9.8 | Pull-back to overview | ease-out, about 0.7 s, no overshoot | Back to the overview |
| 17 | 9.83 | Cut to outro | none | Gameplay ends |

**Move length:** part moves last about 0.8 to 0.9 s (meas.). The reset takes about 0.7 s.
**Part-to-part cadence:** about 1.6 s per part (move plus swap), implying the edit is beat-timed. Treat the exact cadence as an edit artefact, not a design rule.

## 2. Camera numbers (est.)

- Lens: moderate, about **40 to 50 degrees vertical FOV** (about 45 to 55 mm equivalent). Perspective stays restrained even in close-ups.
- `L` = full katana length. Distances are in `L`.

| State | Yaw (deg) | Pitch (deg) | Distance |
|-------|-----------|-------------|----------|
| Overview | 0 to +5 | +5 to +10 | 1.4 to 1.6 L |
| Blade | -25 to -35 | +10 to +15 | 0.45 to 0.60 L |
| Guard | +20 to +35 | +15 to +20 | 0.40 to 0.55 L |
| Collar | 0 to +10 | 0 to +5 | 0.20 to 0.30 L (tightest) |
| Pommel | +35 to +45 | +10 to +15 | 0.35 to 0.45 L |
| Grip | +15 to +25 | +5 to +12 | 0.35 to 0.45 L |

The yaw signs above are the agent's own frame. They do not map onto the Roblox model's axes. The implementation keeps its tuned yaw values and uses these numbers as guidance.

## 3. Model presentation

- **Framing (meas.):** overview katana and stand span about 56% of the game-band width and 42% of its height. Margins are roughly 13% each side and 17% above the stand. A part close-up fills 55 to 85% of the viewport width.
- **Stand:** twin-upright katana rack on a low, wide, dark stone slab. Matte black arms. The katana sits across the two cradles; it does not float.
- **Grounding:** soft dark contact shadow straight under the stone, with a very faint floor bounce.
- **Background:** near-black void with a dark gradient and a strong outer vignette. Samples range from `#09090a` to `#111010`, with a cool slate haze near `#293135` at the lower left. No fog, no walls, no horizon.
- **Particles:** sparse pale-pink sakura petals drift slowly through the whole clip, at depth. These are not reproduced yet.

## 4. Lighting

- **Key:** overhead-front, slightly camera-left, about 35 to 45 degrees elevation (est.). Neutral to cool white, about 5500 to 6500 K.
- **Rim:** subtle cool silver-white or pale-blue rim from behind and above. It traces the blade spine, the hilt edges and the stand. Not reproduced: a viewport only offers one directional key plus ambient.
- **Fill:** very low, cool neutral. Undersides drop to deep charcoal.
- **Sweeps (meas.):** no scripted light sweep or equip glint. Specular highlights move only because the camera orbits polished steel: 2.27 to 3.00 s across the blade, and 4.77 to 5.57 s across the gold collar.
- **Bloom:** very subtle, limited to the brightest speculars.
- **Changes during inspection:** none. The rig is static.

## 5. Rotation and zoom controls

- **Input shown:** mouse clicks only. Every camera move in the clip is triggered by clicking a part slot or a variant card.
- **Drag to rotate, inertia, pitch limits:** UNSURE. Not shown.
- **Zoom:** UNSURE. No wheel, pinch or button input is shown. Each part preset sets its own distance.
- **Auto-spin:** UNSURE. The idle holds are under 0.5 s, too short to show it. Each part swap has a short showcase drift of about 0.7 to 0.8 s that stops by itself.
- **Reset:** happens at 9.03 s. The trigger is UNSURE; it is probably a click outside the active slot, a back control or a confirm flow. The camera settles in about 0.7 s with an ease-out and no overshoot.

## 6. UI layout (fractions of the 480 x 233 game band)

| Element | Region | Type and style | Visible |
|---------|--------|----------------|---------|
| Top nav bar | Full width, 8 to 15% height | Sans-serif, Title Case, about 3 to 4% height. Five tabs: Arsenal active (crimson fill `#56152c`, underline), then Selection, a third tab (UNSURE), Profile, Settings. Background `#020203`. | Always |
| Item name | Top centre of the viewport, about 32 to 48% width, 21 to 39% height | Serif, light weight, Title Case, about 6 to 8% height. Warm ivory. | Overview only; fades during part focus |
| Subtitle | Below the name | Tiny all-caps tracked sans, about 2% height | Overview only |
| Right sidebar | 82.5 to 98.3% width, 17 to 94% height. Background `#1f171c`, thin muted border | Top card (stats or summary, UNSURE, unreadable). Part header (Title Case serif, about 4.5% height). Variant cards (sans, selected card `#5d1a33` to `#7a2240`). Gold CTA `#bd9d6b`, dark text (label UNSURE). | Always |
| Part slot strip | Bottom, about 2 to 81% width, 82 to 94% height | Five tiles in order Blade, Collar, Guard, Grip, Pommel. Each about 15% by 10%. Inactive dark and translucent; active filled `#5d1a33` with a bright accent edge. Tiny sans label. | Always |
| Button prompts | none | No key or controller glyphs anywhere. | n/a |

Controls in the reference are the sidebar, the strip and the nav. The stage itself has no visible zoom or reset buttons.

## 7. Panel animation and photosensitivity

- **Navbar, sidebar and strip:** persistent. No slide-in or pop.
- **Item title:** fades out in about 0.07 s on the first part click (0.50 to 0.57 s). Fades back in over about 0.43 s on reset (9.10 to 9.53 s). No slide, no scale.
- **Sidebar header and variant list:** swap within 1 to 2 frames (0.03 to 0.07 s) on a slot click. Card highlight shifts over 0.10 to 0.17 s.
- **Strip highlight:** cross-fades in 2 to 3 frames (0.07 to 0.10 s).
- **Flashing, pulsing, strobing:** none in gameplay. Maximum one-frame mean luminance change was 6.1 of 255 (about 2.4%), at the 3.03 s guard swap.

## 8. Timeline

| Time (s) | Event |
|----------|-------|
| 0.00 to 0.50 | Overview hold |
| 0.53 | Blade slot clicked; title fades out |
| 0.50 to 1.30 | Dolly and orbit to Blade |
| 1.37 | Blade swapped (instant) |
| 1.40 to 2.20 | Blade showcase drift |
| 2.27 | Guard slot clicked |
| 2.20 to 3.00 | Orbit to Guard |
| 3.03 | Guard swapped (instant) |
| 3.03 to 3.90 | Guard showcase orbit |
| 3.93 | Collar slot clicked |
| 3.90 to 4.70 | Swing to Collar |
| 4.70 | Collar swapped (instant) |
| 4.70 to 5.60 | Collar macro, ease-out stop at 5.60 |
| 5.63 | Pommel slot clicked |
| 5.60 to 6.40 | Pan to Pommel |
| 6.43 | Pommel swapped (instant) |
| 6.50 to 7.30 | Pommel orbit |
| 7.30 | Grip slot clicked |
| 7.30 to 8.10 | Pan to Grip |
| 8.13 | Grip swapped (instant) |
| 8.20 to 9.00 | Grip drift |
| 9.03 to 9.80 | Reset to overview (about 0.7 s), title fades in |
| 9.83 | Outro |

## 9. Clip facts

- 13.83 s total (415 frames). 30.00 fps. H.264 with AAC audio, 480 x 854.
- Gameplay 0.00 to 9.80 s. Outro 9.83 to 13.83 s.

## 10. Implications for the rebuild

These are carried into `src/client/Controllers/ItemInspection.luau` and `InspectionShots.luau`.

- Part moves use a sine in-out of 0.8 s. The reset uses a quartic ease-out of 0.7 s.
- Part swaps are instant. The old Draw and Sheath choreography (animation cue, 0.28 s wait, trailing model) is removed, because the reference has none.
- Lens is 44 degrees vertical for every preset.
- Strip order is Blade, Collar, Guard, Grip, Pommel, with a Collar preset added. The strip uses the crimson active fill. The overview has no slot; Reset returns to it.
- Lighting uses a neutral key and cool ambient. A soft contact shadow sits under each stand.
- Still not in the implementation, because the reference does not show them: drag inertia, zoom limits, auto-spin, petals, a rim light.
- Yaw values are kept from the current calibration because the reference yaw signs do not map onto the model axes. Check them in Studio.

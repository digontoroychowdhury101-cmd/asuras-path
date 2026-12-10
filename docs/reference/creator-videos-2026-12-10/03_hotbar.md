# 03 Hotbar: creator reference video, 10 Dec 2026

Creator's note: "this video is about a hotbar that we should implement directly". The Opus watcher for group 03_hotbar watched it on 10 Dec 2026. Owner: `game-ui-rebuild` (client UI). Linked from `docs/reference/creator-videos-2026-12-10/INDEX.md`.

Source: `C:/Users/disha/Downloads/v12025gd0000dc8tehfog65lpb8topqg.mov`. Frames, audio and sheets: `C:/Users/disha/Downloads/asura-creator-videos/03_hotbar/`.

| Property | Value |
|---|---|
| Duration | 30.07 s (902 frames) |
| Video | H.264, 480 x 854 portrait, 30 fps |
| Audio | AAC, 44.1 kHz stereo, mean -7.1 dB, peak 0.0 dB |
| Origin | TikTok repost. A watermark with the poster's handle is on screen, and 26.0-30.07 s is the TikTok end card. |

Sheets for agy-worker and codex-worker. Every tile is stamped with its time and source frame number.
- `v12025gd0000dc8tehfog65lpb8topqg_sheet_01..08.jpg`: the whole video at 4 fps (120 frames, 16 per sheet).
- `..._burst30fps_smudge_f384-415_sheet_01..02.jpg`, `..._burst30fps_colourtest_f548-579_sheet_01..02.jpg`, `..._burst30fps_pip_f660-691_sheet_01..02.jpg`: every source frame over the three quick changes.
- `..._burst_smudge_f380-440`, `..._burst_colourtest_f540-600` (every 2nd frame) and `..._burst_orb_f630-724` (every 3rd frame): the longer context around those changes.
- Enlarged stills in `v12025gd0000dc8tehfog65lpb8topqg/`: `final_slot_f720_x2.png` (the finished slot, close), `final_slot_f750_x3.png` and `final_slot_small_f772_x3.png` (the slot at display size), `corner_f240_x2.png` (pixel detail of the border), `edge_pattern_f330_x2.png` (the repeat along the top edge).

## 1. What the video shows

**It is not a working hotbar.** It is a sped-up screen recording of an artist pixel-painting **one hotbar slot sprite** in an image editor, with a grey checker canvas and blue centre guides. The clip contains no row of slots, no icons, no keybinds, no cooldown and no interaction. Everything below on count, keys, cooldowns and states is our own design, labelled as ours. Only the slot's look and the order the artist builds it in come from the video.

On-screen text, read exactly:
- Top caption, the whole time to 26.0 s: "Hotbar speedrun raw".
- Bottom caption, the whole time to 26.0 s: "join my discord :" followed by a Discord invite URL. The link was not followed.
- TikTok watermark with the poster's handle, left edge until 4.73 s and right edge after that. From 26.0 s, the TikTok end card with the same handle in a search box.

Speech: none was transcribed. The video-analyzer `get_transcript` call returned "No speech-to-text backend available", so whether there are vocals in the music is unverified. The audio track is a loud music bed: mean -7.1 dB, sub-bass peak at 33-66 Hz, spectral centroid 1.7-2.2 kHz, and onsets every 0.48 s (about 125 BPM). From 26.0 s it changes to the end-card sting (centroid 570 Hz). No UI sounds can be heard, so the audio carries nothing for us.

| Time (s) | Source frames | What happens |
|---|---|---|
| 0.00-0.70 | 0-21 | Empty grey canvas. |
| 0.73-1.07 | 22-32 | A black square layer is placed on the centre guides. |
| 1.27-1.50 | 38-45 | Zooms into the pixel grid. |
| 1.73-4.73 | 52-142 | Paints the border one pixel at a time: the top-left corner first (a square corner stud set one pixel inside the line), then ledges and notches along the top and left edges, then the bottom-left corner. A single white line runs the whole length. |
| 5.00-6.27 | 150-188 | Zooms out. All four sides carry the border, mirrored left to right and top to bottom, and the colour panel is open. |
| 6.50-10.50 | 195-315 | Back at pixel zoom. Adds a one-pixel black outline on both sides of the white line and grey half-tone pixels at the steps (hand anti-aliasing). |
| 10.73-11.50 | 322-345 | Pans along the top edge: the notch motif repeats about 5 times per side, with a larger tab at the centre. |
| 11.73-12.73 | 352-382 | Whole-slot view. |
| 12.93-16.73 | 388-502 | Paints soft black blobs over the frame at the corners and edge midpoints, then erases them back to a thin, ragged dark halo just outside the outline. It also darkens the inner edge of the fill (an inner vignette). |
| 17.00-18.27 | 510-548 | Paints a second, much larger black wing-shaped mass on the left and right, then hides it at 18.30 s (frame 549; the 30 fps burst shows it gone on f549). It is not kept. |
| 18.60-19.40 | 558-582 | Colour test of the inner fill, about 2 frames per colour: black, dark red, teal (sampled #013C32), navy, red, purple, green (#003400). It settles back on neutral dark grey at 19.40 s. |
| 19.60-20.00 | 588-600 | Zooms out until the slot is 20-40 px on screen, a readability check at real hotbar size. |
| 21.30-22.10 | 639-663 | Draws a pip outline (an eight-sided pixel oval) hanging from the centre of the bottom edge. |
| 22.23-22.50 | 667-675 | Fills the pip black, then white, then draws its outline. |
| 23.40-24.10 | 702-723 | Shades the pip from a light top to a grey bottom, like a lit bead or gem. |
| 24.50-25.73 | 735-772 | Tries a darker pip, restores it, then makes final checks at small size. |
| 26.00-30.07 | 780-902 | TikTok end card. |

## 2. The technique, measured

The finished asset is **one square slot frame with a pip**. It is meant to be repeated into a bar.

| Element | Measured from frames (final state, frames 720-772) |
|---|---|
| Outer shape | Square. 87 x 90 video px at frame 750, so the aspect ratio is 0.97, which we treat as 1:1. |
| Border | Three pixel rows: a dark outline (#000000-#101010), a light line (#CDCDCD-#D1D1D1 at the sampled point), then a dark outline. Together they are about 3% of the slot's width. Hand anti-aliased half-tones (#6F-#8F grey) sit at every step. |
| Edge motif | Small square notches and ledges, about 5 per side, each 1-2 art pixels deep. There is a centre tab on every side. Top and bottom mirror each other, and so do left and right. |
| Corners | A square stud on each corner, inset one art pixel inside the line. The border meets at a hard right angle, with no rounding. |
| Halo | A ragged dark edge 1-3 art pixels wide outside the outline, made by painting soft black and erasing it back. It is irregular, not an even stroke. |
| Fill | Neutral dark grey: #2D2D2D-#2E2E2E at the centre, #1D1D1D at about 9% of the width in from the edge. The edges are about 35% darker than the centre: an inner vignette. |
| Pip | Diameter about 15-17% of the slot's width, centred on the bottom edge, with its centre on the border line, so half of it hangs below. The shading runs from #CDCDCD at the top to #969696 at the bottom, with a 1 px dark outline. |
| Process | 26 s of sped-up painting. The order is structure, then the outline, then the halo, then a fill-colour test, then a size check, then the pip. |

**What makes it work:**
1. The fill is darker than the world and the frame is the brightest thing, so an icon on top reads clearly.
2. The inner vignette makes the slot look recessed.
3. The ragged halo separates the slot from any background without a hard drop shadow.
4. One pip per slot gives a state light outside the icon area, so it never covers the icon.
5. The artist checks the sprite at 20-40 px, its real size.

## 3. How it adapts to our game

**What we keep:**
- A row of identical square slots.
- A recessed dark fill with an inner vignette.
- A thin outlined frame with square corner studs.
- A soft, irregular dark halo, used for separation.
- A bead-shaped pip centred under each slot as its state light.
- The real-size check.

**What we change, under our rules** (`outputs/research/ui-rebuild/DESIGN.md`):
- The white line becomes HudForge Bronze, with Gilt only on the focused slot.
- The grey fill becomes Trough over Lacquer.
- The pip carries meaning: it is the ready and charge light.
- We use our own icons (`MoveIcons`) and our own keybind badges.
- The notch filigree is cut down to two chisel notches per side (see section 6).
- The frame is built from Frames and UIStroke, like HudForge, so it stays sharp at any UIScale. If an image proves necessary, it is a 9-slice of our own art.
- No pixel-art resampling.

**Current code:**
- `src/client/Controllers/ActionBar.luau` draws an 8-plate key-hint strip, 496 x 52 at the 900 px reference height, at bottom centre. Its plates are Slash, Heavy, Parry, Block, Dodge, Art, Heal and Lock, each with a small icon, a key chip and a name.
- `src/client/Controllers/SpellHud.luau` draws two round 76 px spell slots and the Arsenal seal at the bottom right. Cooldown shows as 24 jade ticks round the slot, a 0.35 shade and a "%.1f" timer.
- `CombatHud.luau` owns the bar's visibility; the bar is hidden on touch.
- `SpellController.luau` passes `cooldowns` (server time) and `qi`.
- Keys come from `InputController:Label(command)` through `src/shared/InputMap.luau`.

### Hotbar spec (ours, built in the video's slot language)

Desktop and gamepad only. Touch keeps its combat buttons; mobile work is deferred.

| Property | Value |
|---|---|
| Module | New `src/client/Controllers/Hotbar.luau`, which replaces the plate builder in `ActionBar.luau`. Keep the `ActionBar` public API (`new`, `press`, `update`) so `CombatHud` needs only its require changed. |
| Anchor | AnchorPoint (0.5, 1), Position `UDim2.new(0.5, 0, 1, -16)` (`HudLayout.ActionBarBottom`), under the vitals plate. |
| Slots | 8 slots, left to right: Slash (M1/R1), Heavy (V/R2), Guard (F/L1), Dodge (Shift/Q / B), Art (G/Y), Spell I (1 / D-Up), Spell II (E / D-Down), Gourd (R / Start). Parry and Block merge into Guard (tap and hold are explained in the controls card). Lock leaves the bar, because the lock reticle already shows it. The two spells move here from `SpellHud` on desktop. This is a creator decision; ask before removing the old bottom-right spell slots. |
| Slot size | 52 x 52 px at the 900 px reference: `UDim2.fromOffset(52, 52)`. Gap 8 px. |
| Bar size | 8 x 52 + 7 x 8 = 472 wide. Height 52 + 7 (pip overhang) + 2 = 61. Set `HudLayout.ActionBarSize = { 472, 61 }`. Keep `ActionBarBase = 0.88` and `ActionBarMinScale = 0.84`. Check `vitalsBottom` and `toastBottom`, which follow from these values. |
| Corner radius | 0. The corners are square. The video's corner stud is a 3 x 3 Frame in Bronze, inset 2 px from each corner. |
| Frame | Outer Frame BackgroundColor3 Lacquer `#0E0D0C`. Inner UIStroke 1 px Bronze `#8C7451`, Transparency 0, ApplyStrokeMode Border, on an inset Frame (1 px). That gives a dark line, then bronze, then dark, matching the video's three rows. |
| Edge notches | Two 2 x 2 px Lacquer notches cut into each side's bronze line, at 30% and 70% of its length. No centre tab: the pip takes that role on the bottom edge. |
| Fill | `Trough #181513` with a UIGradient: Transparency 0 at the centre, Color going to Lacquer `#0E0D0C` at the edges. Build it as two crossed gradients, or as an ImageLabel radial vignette of our own (to verify which looks right). The edge must be about 35% darker than the centre, as in the video. |
| Halo | ImageLabel `Size = 1, 10` px larger than the slot, behind it, using our own soft square shadow image (feathered, with an irregular edge). ImageColor3 `#0B0C0A`, ImageTransparency 0.45. Soft only, never a hard ink line. |
| Icon | `MoveIcons.draw(slot, kind, 52)` at 34 x 34, centred, ivory `#EDE4D3`. |
| Key badge | Top-left, inset 3 px. Gotham Bold 11 px (UITextSizeConstraint 10-12), ivory text on Lacquer at BackgroundTransparency 0.15, 1 px Bronze stroke at 0.5, padding 3 px. Text from `input:Label(command)`. On gamepad it shows the pad label (R1, Y, D-Up). |
| Pip | Frame 9 x 9 px with UICorner (1, 0), AnchorPoint (0.5, 0.5), Position `UDim2.new(0.5, 0, 1, 0)`, so it sits on the bottom border. 1 px Lacquer stroke. A UIGradient from 90°, top light to bottom dark (lerp 0.35 to Lacquer), copies the video's bead shading. |
| Pip colours | Ready: Bone `#D9C79A`. Ready spell: Jade `#5FA088`, because Qi is jade. Cooling, or not enough Qi: Patina `#3E3122`, flat. Focused or pressed: Gilt `#D6B680`. |
| Gourd count | Bottom-right inside the slot: Gotham Bold 13 px ivory, fixed width. At 0 the slot dims. |
| Fonts | Gotham Bold for keys and numbers. No Garamond on the bar, because it holds no names. |

### States and animation (all ours; the video has no motion)

| State | Visual | Timing and easing |
|---|---|---|
| Idle | As specified above. | n/a |
| Pressed, or held for Guard | UIScale to `1 + Effects.motion(0.08)`, stroke to Gilt, pip to Gilt. | In 0.06 s Quad Out. Out 0.12 s Back Out, after the existing 0.35 s FLASH hold. |
| Mouse hover | Stroke to Gilt at Transparency 0.3. | 0.08 s Linear. |
| Cooling | Shade Frame Lacquer at BackgroundTransparency 0.35, covering the fill. Its height is `remaining / cooldown`, anchored at the top, so it drains downward. Pip Patina. A centred number: Gotham Bold 16 px, TextStrokeTransparency 0.2, `math.ceil` when 3 s or more, one decimal under 3 s. | Height set every frame, linear. |
| Ready again | Pip flares: size 9 to 13 to 9 px and colour to its ready colour. The stroke glints Gilt, then returns to Bronze. Plays one short UI cue through `HudKit.cue` (a new ElevenLabs bronze tick, about 0.15 s, volume 0.35). | 0.10 s Quad Out up, 0.18 s Quad In down, 0.25 s total for the glint. |
| Not enough Qi (spells) | Icon GroupTransparency 0.5. Pip Patina. No number. | 0.12 s fade. |
| Disabled (winded, no flasks, no spell in the slot) | Icon GroupTransparency 0.55, or 0.6 for Heal. Stroke Patina `#3E3122`. Pip off. An empty spell slot shows no icon, only the recessed fill. | 0.12 s fade. |
| Slot contents change (Arsenal swap) | Icon crossfade. | 0.15 s Quad Out. |
| Bar shown or hidden (HudVisibility) | Fade from 0 to 1 and slide 12 px up (DESIGN motion rule). | 0.18 s Quad Out. Reduced motion: fade only. |

**Gamepad.** Labels follow `InputController.Device`; this already works through `Label`. Slots are `Selectable = false`, because the bar is a readout, not a menu. No new binds.

**Touch.** No change. `CombatHud` already hides the bar when `Device == "Touch"`, and `SpellHud` keeps its touch layout.

**Modules that change:**
- New `Hotbar.luau`, built on `HudForge` colours.
- `ActionBar.luau`: delegate to Hotbar, or retire it.
- `HudLayout.luau`: `ActionBarSize`.
- `SpellHud.luau`: hide the desktop slots once the hotbar shows the spells, keep touch as it is.
- `SpellController.luau`: pass `Slots`, `Cooldowns` and `Qi` to the hotbar as well.
- `CombatHud.luau`: its require.
- `MoveIcons.luau`: Spell I and Spell II already draw by discipline.
- Any Lune HUD-layout tests that assert 496 x 52, or the ActionBar plate count.

## 4. Ordered work list (owner: `game-ui-rebuild`)

1. **One slot.** Build `Hotbar.slot()`: frame, studs, notches, vignette fill, halo, icon, key badge and pip. Acceptance: a Studio screenshot of one slot at 52 px and at 0.84 scale beside `final_slot_f720_x2.png`. The three-row border, the darker vignette edge, the soft halo and the pip on the bottom edge are all visible. Over the overworld sky, the slot's edge reads as darker than the background.
2. **The row and layout.** Eight slots at bottom centre, with `HudLayout.ActionBarSize` updated. Acceptance: Play captures at 1920x1080 and 1096x604 show no overlap with vitals, the toast or the controls pill (the `HudLayout.overlaps` checks pass), and key labels are at least 10 px.
3. **Live state.** Port press, lit, winded, flask and Qi logic from `ActionBar.update` and `SpellHud.update`. Acceptance: a recorded Play capture shows a Guard hold (gilt and scaled), a Heal at 0 flasks (dimmed), and a spell cast followed by a top-down drain and a countdown number that ends in the ready flare.
4. **Ready cue and sound.** Author the ElevenLabs tick (check usage first, no overage) and wire it to the ready flare. Acceptance: the recorded capture has the tick at the frame where the pip flares, within 1 frame at 30 fps.
5. **Spell slot migration.** Hide the desktop `SpellHud` slots and keep touch. Acceptance: a desktop capture shows the spells only on the hotbar. A Device Simulator touch capture is unchanged from before.
6. **Gamepad labels.** Acceptance: a capture after pressing a pad button shows R1, R2, L1, B, Y, D-Up, D-Down and Start on the right slots.
7. **Reduced motion.** Acceptance: with reduced motion on, a capture shows no scale pop or slide, only fades.
8. **Tests.** Update or add Lune tests for the layout size, the slot order and the cooldown text format (≥3 s uses ceil, under 3 s uses one decimal).

## 5. Review rubric for agy-worker and codex-worker

Compare a Play capture of our bar with `final_slot_f720_x2.png`, `final_slot_f750_x3.png` and `sheet_06`/`sheet_07`.

1. Are the slots square, 1:1 within 3%? Measure the slot's width and height in pixels.
2. Does the border read as three rows (dark, bronze, dark)? Zoom on one edge and count the rows.
3. Is the fill's edge at least 25% darker than its centre? Sample the centre and a point 9% in from the edge. The video's ratio is 0.65.
4. Is there a soft dark halo outside the frame and no hard outline stroke beyond it? Inspect a slot over a bright background.
5. Is the pip centred under each slot with its centre on the bottom border, at a diameter 15-18% of the slot's width? Measure it.
6. Does the pip change colour between cooling and ready, and flare once on ready, with the tick sound? Step the capture frame by frame.
7. Does the cooldown drain from top to bottom with a number, and is the number legible at the smallest scale (0.84 at 604 px tall)?
8. Is gold or gilt used only on pressed, held or focused slots, and is jade used only for Qi?
9. Are the key labels correct for keyboard and for gamepad? Compare with `InputMap.luau`.
10. Is anything from the video copied (its exact notch pattern, the white line, its grey fill, the handle or the caption)? The answer must be no.

## 6. Conflicts with standing rules, and what is unverified

**Conflicts.** These are named here, not settled; the creator decides.
- **The video's slot is pixel art with dense filigree.** DESIGN.md says "Forged, not filigreed" and "one ornament per screen" (the broken wheel only), and its critique section rejects ornate frames for the HUD. The creator said to implement this video "directly". The spec keeps the video's structure and cuts the notch motif from about 5 per side to 2, in bronze. Whether the creator wants the full pixel-art look (Pixelated resampling, white line, the whole notch row) needs an answer.
- **The video's ragged black halo looks a little like an ink outline.** The no-ink-outline rule is written for VFX, not UI, but the spirit is "soft, not toon". The spec makes the halo a feathered shadow, not a line.
- **Moving the two spell slots and dropping Lock and the separate Parry/Block plates changes existing HUD positions.** DESIGN.md facet 1 says "The skill slots and the action bar keep their positions". This needs a creator yes.
- **Every effect ships with matching sound.** The video has no UI sound, so the ready tick is a new ElevenLabs asset under the no-overage rule.
- **Sourcing.** No asset from the video is used. The icons are MoveIcons and the frame is built from Frames.

**Unverified (to verify):**
- Whether the music contains speech or vocals. Whisper was not available.
- Measurements read off a sped-up, compressed 480p screen capture of an editor canvas. Colours are sampled from a single pixel each and carry compression error of about ±6 levels.
- The video never shows the sprite's art-pixel resolution. The 1-2 art px notch depth and the 1 art px stud inset are estimates.
- The poster's intended slot count, spacing, keybinds and cooldown display. None appear in the video; all of section 3's numbers for these are our proposal.
- Roblox facts: whether `ImageLabel.ResampleMode = Enum.ResamplerMode.Pixelated` is the right property if the creator wants a crisp pixel-art 9-slice, and whether two crossed UIGradients give an acceptable inner vignette or a radial image is needed.
- `SpellController.luau` binds through `ContextActionService:BindActionAtPriority`. Current Roblox best practice lists the Input Action System as its replacement. This is outside the hotbar's scope, so it is flagged, not changed.

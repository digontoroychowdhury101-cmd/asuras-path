# Hotbar art spec: the Bell-Lip Casting, 10 Dec 2026

Owner: `game-ui-rebuild` (code) and an Opus 5.5 Blender session (art). Study: `STUDY.md`. Code constraints: `00_BUILD_CONSTRAINTS.md`. Earlier spec this replaces for look (not for slot order, keys or data feeds): `docs/reference/creator-videos-2026-12-10/03_hotbar.md` section 3.

The creator rejected the Frame-built slot as "boring and not intricate". This spec replaces its look. Slot order, keys and data stay: Slash (M1), Heavy (V), Guard (F), Dodge (Shift), Art (G), Spell I (1), Spell II (E), Gourd (R). Desktop and gamepad only.

## 1. Judging the three proposals

Scores out of 10.

| Criterion | Bell-Lip Casting | Inlaid Lacquer Case | Relic Cord |
|---|---|---|---|
| Intricacy at real size | 9. Real cast relief (fret frieze, bead, lip, posts, boss, lions) with five value steps per socket; reads at 48 px. | 7. Rich close up, but the gilt line is 1.6 px at 1080p and the inner line may vanish at 900 px. | 8. Strong silhouette and material, fret at an 8 px period may blur to texture. |
| Icon and key readability in a fight | 8. Plain lacquer wells, one-tone glyphs, a fixed cartouche above every socket. | 8. Same glyph logic; the top cartouche competes a little with the tile edge. | 6. Five shapes, a ragged bottom line and swinging relics cost glance-reading and muscle memory. |
| Fit with bronze, lacquer and jade world | 10. Temple bell bronze, our lions, our wheel, leiwen from temple carving. | 8. Lacquerware fits; cinnabar on three surfaces risks the souvenir palette. | 8. Jade tablets and the gourd fit; cord and tassels can tip toward a charm string. |
| Originality | 8. The bar as a bell lip with lion caps is ours; borrowed only structurally. | 7. Gilt-line tiles with corner mounts are closer to common frame-around-tile bars. | 9. Nothing like it among the references. |
| Roblox feasibility and cost | 7. 87 instances, one 1024 atlas, no CanvasGroup or strokes. Fixed castings mean a re-render if slots change; lions are a heavy render. | 8. About 85 instances, one atlas, a 9-slice rail. Smallest art job. | 5. About 91 instances, about 12 modelled pieces, rotation on press, multi-session Blender work. |
| Vitals plate and boss bar adoption | 9. A cast casing with bead, frieze ends and the wheel boss transfers directly to both. | 8. A lacquer casing with a gilt line transfers well. | 5. A cord does not become a gauge casing. |
| **Total (of 60)** | **51** | **46** | **41** |

**Chosen: the Bell-Lip Casting**, with these grafts:
- From the Lacquer Case: one atlas upload for the whole bar; a function for the centre boss (the Arsenal seal's desktop home, if the creator agrees); Negoro-style wear on the Gourd floor (cinnabar worn through to black at the mouth); a mother-of-pearl pearl as the state light, which keeps the creator's video-03 pip.
- From the Relic Cord: a named wear signature per socket (chip, dent, thumb polish, casting crack) instead of random seeds; an Ember charge level; jade carried by the state light rather than by large fields.
- Changed from the original Bell-Lip proposal: the key cartouche is 40 px wide (34 was too narrow for "Shift" and gamepad labels); the cooldown number shows only on cooldowns of 2 s or more.

## 2. The bar as one object

All sizes are authored px at the 900 px HUD reference. Set `HudLayout.ActionBarBase = 0.8333`, so UIScale is 1.0 at 1080p (0.8333 x factor 1.2 = 0.99996) and authored px equal screen px there. The 2x art then downsamples cleanly at 2:1. At 1440p the scale is 1.125 (factor clamp 1.35); in the 1096 x 604 Studio window the MinScale of 0.84 holds. One key light from the top left at 45 degrees, the same as `tools/blender/ui/wheel_emblem.py`, for every piece.

The hotbar is the cast lip of a temple bell laid flat along the bottom of the screen: one continuous aged dark-bronze fitting, black lacquer sockets cast into it, a leiwen frieze along the top, a rounded bell-lip bead along the bottom, quiet posts between sockets, a wheel boss at the centre and a seated guardian lion at each end.

**Root:** 648 x 96 (`HudLayout.ActionBarSize = { 648, 96 }`). The visible bar is 640 x 92 from x = 4; the extra 4 px left, right and below hold the baked contact shadow. The shared baseline (the bottom of the bead) is at y = 92.

**Left to right (inner x, add 4 for root x):**

| Piece | Inner x | Width |
|---|---|---|
| Left lion | 0 to 40 | 40 |
| Plinth step | 40 to 48 | 8 |
| Slash, post, Heavy, post, Guard, post, Dodge, post | 48 to 280 | 4 x 48 + 4 x 10 |
| Wheel boss | 280 to 328 | 48 |
| Post, Art, post, Spell I, post, Spell II, post, Gourd | 328 to 592 | 4 x 10 + 60 + 52 + 52 + 60 |
| Plinth step | 592 to 600 | 8 |
| Right lion | 600 to 640 | 40 |

**Heights (stepped massing, all on one baseline):**
- Left section (combat verbs): 70 tall, top at y 22. Frieze y 22 to 34, socket zone y 34 to 84, bead y 84 to 92.
- Right section (powers): 82 tall, top at y 10. Frieze y 10 to 22, socket zone y 22 to 84, bead y 84 to 92.
- Wheel boss: 92 tall, y 0 to 92. A round boss 44 px across, centred at (inner 304, 50). The frieze steps up around it as a collar.
- Lions: 78 tall, y 14 to 92, seated on the plinth steps, facing inward.

**Sockets (root coordinates, top-left and size):**

| # | Slot | Kind | Root x, y | Size | Tier |
|---|---|---|---|---|---|
| 1 | Slash | Light | 52, 35 | 48 | Verb |
| 2 | Heavy | Heavy | 110, 35 | 48 | Verb |
| 3 | Guard | Guard | 168, 35 | 48 | Verb |
| 4 | Dodge | Dash | 226, 35 | 48 | Verb |
| 5 | Art | WeaponArt | 342, 23 | 60 | Hero |
| 6 | Spell I | discipline | 412, 27 | 52 | Spell |
| 7 | Spell II | discipline | 474, 27 | 52 | Spell |
| 8 | Gourd | Heal | 536, 23 | 60 | Hero |

Grouping is combat verbs | wheel boss | powers. No divider lines: the boss and the height step do it.

**Contact shadow:** baked into all three rail images, a 4 px feather under the bead and around the lions at 0.5 alpha, Lacquer colour. It replaces the old HaloX and HaloY bands and holds the bar over bright sky and snow.

**Luminance rule:** the casting's mean luminance stays below Bronze `#8C7451`, so the ivory glyphs are always the brightest thing on the bar.

## 3. Ornament: one motif family, all cast, none on the socket floors

| Motif | Where | How |
|---|---|---|
| Leiwen key-fret | Top frieze of both sections, interrupted above each socket by the key cartouche, breaking into a single 4 px raised boss over each post | Low relief, 14 px period, about 2 px cast lines, soft-edged. Our own hook: a square spiral that turns once, drawn from the Bellwood temple carving. Never a hairline. |
| Bell-lip bead | Bottom 8 px of the whole bar | A rounded torus moulding. Under each socket it swells into a bezel that holds the pearl. |
| Posts | Between sockets | Flat pilasters, one vertical cast rib each. Deliberately quiet. |
| Wheel boss | Centre | The broken six-spoke wheel in high relief, ring broken at the lower right, one spoke lost: reuse the geometry functions of `wheel_emblem.py`. A small cinnabar lacquer hub. Gilt wear on the ring crown. |
| Guardian lions | Both ends | The CC0 Zenodo lion scan, untouched (the creator's lion ruling), as prepared for the Bellwood guardians: shield kept with our shallow wheel emblem, cast in the same aged dark bronze. The right lion is mirrored geometry, rendered under the same top-left light (a mirrored sprite would flip the light). |

Nothing else: no studs, no notches, no corner castings, no filigree, no edge flourishes, no stitching, no taotie.

**Materials.** Bronze base about `#4A3A28`; cavities take Patina `#3E3122`; worn high points Bronze `#8C7451`; only the sharpest crests reach Gilt `#D6B680`, under 5 percent of opaque pixels. Metal roughness 0.4 to 0.5. No green anywhere. Black lacquer `#0E0D0C` with clearcoat. The Gourd floor is CinnabarDeep `#5C1814` polished up to Cinnabar `#B0342A`, worn through to black at the mouth corners. Jade appears only in the pearl tint.

**Wear signatures, one per socket** (so the eight do not read as stamped):
1. Slash: lacquer chipped at the mouth's top-right corner, 2 to 3 px of bronze showing.
2. Heavy: a dent in the lip's bottom-left.
3. Guard: a thumb-polished patch at the frieze centre above it.
4. Dodge: a hairline casting crack across the bottom-right of the lip.
5. Art: gilt worn bright on all four lip corners (handled most).
6. Spell I: two small chips at the bottom mouth edge.
7. Spell II: polish along the left lip.
8. Gourd: Negoro wear on the cinnabar floor, black showing at two corners.

## 4. Socket anatomy, layer by layer

Verb socket, 48 x 48, from the outside in. Layers 1 to 5 are baked into the rail image.

1. **Cast lip**, 2 px raised fillet. Top and left faces lit (Gilt only on the worn crest, at most 1 px), bottom and right faces fall to Patina.
2. **Groove**, 1 px, near Lacquer.
3. **Inlay wire**, 1 px Bronze. Layers 1 to 3 are the line, gap, line rim that reads as inlay.
4. **Throat shadow**, 1 px soft step down into the recess.
5. **Lacquer floor**, 40 x 40 at offset 4. Chamfered corners: 5 px at the mouth, 3 px at the floor. Lacquer lifted to about Trough `#181513` at the centre. A baked smoky vignette makes the corners 40 to 55 percent darker and the edge midpoints 10 to 25 percent darker (the video-03 measurement). One broad soft sheen in the upper-left third at about +6 percent value.

Live layers, all children of the socket's `Root` Frame (transparent, ClipsDescendants false):

6. **Well**: Frame, transparent, ClipsDescendants true, 36 x 36 at offset 6. Holds 7 to 9.
7. **Glyph** (`Icon`): ImageLabel, 30 x 30, centred in Well, from the atlas, ImageColor3 per state, ZIndex 2.
8. **Shade**: Frame in Well, ZIndex 3 (over the glyph), Lacquer, BackgroundTransparency 0.3, AnchorPoint (0, 1), Position (0, 0, 1, 0), Size (1, 0, f, 0). Its child **Meniscus**: Frame, Size (1, 0, 0, 1) at the top edge, Gilt, BackgroundTransparency 0.35.
9. **Timer**: TextLabel filling Well, ZIndex 4, GothamBold 15, Ivory, TextStrokeColor3 Lacquer, TextStrokeTransparency 0.2. The stroke is a legibility edge on a live number, the house `Forge.text` style, not an outline on art: once the Shade falls below the centre, the number sits on the unshaded cooling glyph, where Ivory on that tint is only about 2.4:1.
10. **Pip** (the pearl): ImageLabel 10 x 8, centred under the socket with its centre at root y 88 (in the bead's bezel), ImageColor3 per state.
11. **Key**: TextLabel 40 x 12 centred above the socket in the frieze cartouche (left section y 22 to 34, right section y 10 to 22), GothamBold, TextScaled true, UITextSizeConstraint 9 to 11, Ivory, TextStrokeTransparency 0.5. TextScaled is required: the constraint is meant for scaled text, and the pair also keeps the player's Preferred Text Size setting from overflowing the cartouche. The longest labels are "Shift/Q" (Dodge, desktop) and "D-Down" (Spell II, gamepad); if either does not fit 40 px at 9 px in Studio, widen that one cartouche to 46. The cartouche itself (lacquer infill with a bevelled bronze border) is baked into the rail.
12. **Rim**: ImageLabel, ScaleType Stretch at exact size, one fixed-size sprite per socket size (no 9-slice: slicing inside an atlas sub-rect is undocumented), 4 px larger than the socket and centred on it, rendered near-white and tinted Gilt by ImageColor3, ImageTransparency 1, Visible false until a flash.

Spell socket, 52 x 52: interior 44 x 44 at offset 4, Well 40 x 40 at offset 6, glyph 34 x 34, pearl 10 x 8.

Hero socket, 60 x 60: lip 3 px, interior 50 x 50 at offset 5 (chamfers 6 and 4), Well 44 x 44 at offset 8, glyph 40 x 40.
- Art: pearl 13 x 10 in a double bezel.
- Gourd: cinnabar floor, no pearl. The Heal glyph is drawn to leave the bottom-right 16 x 16 of its cell empty, so the count sits on the cinnabar floor and never on the Bone glyph (Ivory on Bone is 1.3:1). A **Count** TextLabel instead: Garamond (`Forge.TitleFont`) 18, Ivory, TextStrokeTransparency 0.4, bottom-right of the Well with a 3 px inset, laid over the glyph corner with no chip behind it. The existing `view.Count` label moves here.

**Boss (if the creator gives it the Arsenal seal):** a Key TextLabel 40 x 12 in a cartouche baked at the top of the boss (root y 2 to 14), showing `InputController:Label` for the Arsenal command (B / Select). The boss has no state and never glows.

## 5. Icons and key labels

**Glyphs are raised bone inlay.** Each is a 2D curve shape with brush-tapered ends, extruded about 0.3 mm, bevelled, with a polished bone material, soft value shading and faint grain, lit from the top left, rendered near-white so ImageColor3 can tint it. No outline, no cel bands, never multicolour, never thin vector strokes.

| Atlas name | Used for | Shape |
|---|---|---|
| Light | Slash | One crescent dao arc with a tapering tail. |
| Heavy | Heavy | A guandao blade head driving down, weighted heel. |
| Guard | Guard | An open palm raised outward (tap parry, hold block). |
| Dash | Dodge | Three receding ruyi cloud strokes. |
| WeaponArt | Art | A straight jian with one flame-shaped qi tongue off its edge. |
| Heal | Gourd | A double gourd with stopper and cord. Tinted Bone on the cinnabar floor (Ivory reads pink there). |
| CelestialThunder, CrimsonFlame, AbyssalVoid, SpiritTalismans | Spell I and II | One glyph per discipline, the same subjects `MoveIcons` draws today, redrawn as inlay. |
| Empty | Empty spell slot | A shallow debossed lozenge recess, tinted Patina. |

`Blank` draws nothing (Glyph.Visible false).

**Glyph tints (ImageColor3):**
- Ready: Ivory `#EDE4D3` (Heal: Bone).
- Cooling: Ivory lerped 0.45 toward Patina.
- Short of Qi: Ivory lerped 0.6 toward Patina.
- Off (winded, Gourd at 0, empty spell slot): Ivory lerped 0.7 toward Patina.
- Pressed: Ivory lerped 0.15 toward Lacquer.

**Key labels:** one placement for all eight sockets, in the cast cartouche above the socket. Text from `InputController:Label(command)` as now. Ivory when ready; Muted `#A89C86` when cooling; Muted at TextTransparency 0.35 when off.

**Gourd count:** steps on events with no counting animation. At 0 it turns Muted (Cinnabar would vanish on the cinnabar floor).

**Value contrast at 1x** (WCAG ratios from the palette hex values; the baked floor is assumed to sit near Trough at the centre):
- Ready glyph Ivory on the lacquer floor: about 14:1. Cooling tint 6:1, Short of Qi 4.2:1, Off 3.3:1, so even a dimmed glyph stays a shape.
- Key Ivory on the lacquer cartouche: about 15:1; Muted when cooling about 7:1.
- Timer Ivory over the Shade-covered glyph: about 9.6:1; over the uncovered cooling glyph about 2.4:1, which is why it keeps its Lacquer text stroke.
- Gourd count Ivory on CinnabarDeep about 10:1, on polished Cinnabar about 4.9:1; Muted at 0 on CinnabarDeep about 4.9:1. Heal glyph Bone on CinnabarDeep about 7.9:1.
- The glyph sits on its own lacquer well, never on bronze: Ivory on full Bronze would be only 3.5:1. The luminance rule in section 2 and check 3 in section 10 hold this.

## 6. States and timing

Every visual change is a property set or one tween started on a state change. Nothing loops. At most one element flashes at a time: if a Rim is still striking when another slot comes back, the second slot plays its colour return only.

| State | Visual | Timing | Photosensitivity and motion fallback |
|---|---|---|---|
| Ready | Glyph Ivory. Pearl Bone (verbs), Jade (`Spell` look). Rim hidden. | n/a | n/a |
| Pressed, or Guard held | Glyph moves 1 px down and 1 px right and takes the pressed tint. Pearl Gilt. The casting does not move: it is one image. | In 0.05 s Quad Out; out 0.12 s Quad Out after the existing 0.35 s flash hold. No scale, no bounce. | ReducedMotion: no offset, colour only. |
| Cooling | Shade Size.Y set to remaining / total, then one linear tween to 0 over `remaining`. Meniscus rides its top. Pearl Patina, glyph cooling tint, key Muted. Timer shows only if total is 2 s or more, text from `Hotbar.cooldownText`, written only when the string changes. | Re-tween only if the expected remaining time drifts from the reported one by more than 0.1 s. | n/a |
| Ready again (the bell strike) | Rim Visible, ImageTransparency 1 to `1 - Effects.flash(0.75)`, then back to 1, then Visible false. Pearl tweens Patina to ready colour; glyph back to Ivory; Shade and Timer hide. The existing bronze tick cue plays once. | Rim up 0.08 s Quad Out, down 0.45 s Quad In. Pearl and glyph 0.15 s. | ReducedFlashes: `Effects.flash` lowers the peak to its floor; the colour return always plays. The sprite is small and warm Gilt, never white. |
| Short of Qi | Glyph NoQi tint, pearl Patina, no number, no pulse. | 0.12 s. | n/a |
| Off | Glyph Off tint (or hidden for Blank), pearl hidden, key Muted at 0.35. The socket stays as a bare recess. | 0.12 s. | n/a |
| Charge (Heavy or Art held), only once CombatHud exposes a charge fraction | The Shade is reused rising from the bottom, Ember `#D08A55` at 0.8 transparency, meniscus at the level. At full charge the Rim holds at 0.6 transparency until release. | Tween to the fraction; release fades in 0.15 s. | ReducedFlashes: no Rim hold, level only. |
| Contents change (Arsenal swap) | Glyph ImageTransparency dips to 1, ImageRectOffset swaps, back to 0. | 0.15 s total, Quad Out. | n/a |
| Bar show or hide | Unchanged: `Hotbar.setVisible`, 0.18 s fade and 12 px rise. | 0.18 s Quad Out. | ReducedMotion: fade only. |

Dropped from the old spec: mouse hover (the bar is a readout and the mouse drives the camera in combat), the 1.08 press lift, the pip size flare.

## 7. Sprites and the atlas

One image, `assets/source/ui/hotbar_atlas.png`, 1024 x 1024, everything at 2x authored size, straight alpha with transparent-pixel RGB dilated 8 px outward from the edge colour, at least 8 px gutters.

| Name | Atlas rect (x, y, w, h) | Authored size | Authored by | Slicing |
|---|---|---|---|---|
| RailLeft | 8, 8, 568, 164 | 284 x 82 (4 px shadow margin left and below) | `tools/blender/ui/hotbar_casting.py` | none, ScaleType Stretch at exact size |
| Boss | 592, 8, 96, 192 | 48 x 96 (4 px shadow margin below) | same script | none |
| RailRight | 8, 216, 632, 172 | 316 x 86 (4 px shadow margin right and below) | same script | none |
| Pearl | 704, 8, 20, 16 | 10 x 8 | same script: mother-of-pearl ellipsoid, thin-film over warm white, near-white overall | none |
| PearlLarge | 736, 8, 26, 20 | 13 x 10 | same script | none |
| RimVerb, RimSpell, RimHero | 8, 616, 104, 104; 128, 616, 112, 112; 256, 616, 128, 128 | 52, 56 and 64 | same script: emission-only lip light following each socket's chamfered mouth, near-white | none, Stretch at exact size |
| Glyphs (11) | cells of 96 x 96 from (8, 408): row 1 Light, Heavy, Guard, Dash, WeaponArt, Heal, CelestialThunder, CrimsonFlame, AbyssalVoid, SpiritTalismans; row 2 (y 504) Empty. Each glyph is rendered at exactly 2x its one display size and centred in its cell: 60 x 60 for Light, Heavy, Guard, Dash; 68 x 68 for the four disciplines and Empty; 80 x 80 for WeaponArt and Heal | shown at 30, 34 or 40 | same script, flat inlay meshes from coordinates in the script | none; ImageRectSize is the glyph, not the cell |

Image placement in the root: RailLeft at (0, 14), Boss at (284, 0), RailRight at (332, 10). Rows y 616 to 744 hold the three rims; the rest of the sheet stays empty for now. Rail images sit at ZIndex 1; live layers at 2 and up; Rim on top.

**Pipeline.** Headless: `blender -b -P tools/blender/ui/hotbar_casting.py -- --out assets/source/ui/hotbar_atlas.png [--hdri ...] [--samples 128]`, following `wheel_emblem.py`. Orthographic camera, Cycles, transparent film with a shadow catcher, one top-left area key light, the HDRI for reflections only. Real geometry: the frieze as an arrayed leiwen module curve, the bead as a swept circle with bezel swellings, sockets as boolean recesses with chamfers, the boss from the wheel functions, the lions from the scan. Wear is modelled or masked per socket by the signatures in section 3, not random seeds. The script packs the atlas itself (bpy image buffers and Blender's bundled numpy), places every sprite at the rects above, dilates edges, and prints the rect table for a check against `Hotbar.luau`.

**Own art only.** Every pixel comes from this script's geometry and the CC0 lion scan. No AI image generator (Roblox generate_texture or generate_material, Canva, ElevenLabs or any other), no Creator Store asset, and no trace of any studied game's frame.

**Blender rules.** Run under `work/vesperhold-claude/heavy.lock`. Before rendering, an Opus 5.5 session invokes `blender-director` and `blender-modeler` with the Skill tool, then the specialists they route to (materials, lookdev, texture-workflow), and runs the checklist at the end of `docs/modeling/0XKENSE1_NOTES.md`. The lion scan is used as-is, with its face untouched.

**Upload batch for the creator's yes:** one image, 1024 x 1024 (`hotbar_atlas.png`). `Forge.SealImage` is not reused on the bar; the wheel is cast into the boss. Ids are recorded in `HudForge` as `Forge.HotbarAtlas`.

## 8. Roblox build notes

**Per socket:** Root, Well, Glyph, Shade, Meniscus, Timer, Pip, Key, UITextSizeConstraint, Rim: 9 GuiObjects and 1 constraint. The Gourd swaps Pip for Count.
**Bar:** root Frame, its HudLayout UIScale, RailLeft, Boss, RailRight, and the boss Key with its constraint.
**Total:** 8 x 10 + 7 = 87 (85 if the boss gets no key), against 38 per slot today plus the Frames inside each icon's CanvasGroup, so over 300 for the bar (halo and vignette bands with gradients, 8 notches, 4 studs, badge with padding, stroke and constraint, pip and bead with corners and stroke). Steady state changes no property, so instance count is the main cost and 87 static GuiObjects is small at 60 fps.

**What stays a Frame:** Root, Well, Shade and Meniscus only. No UIStroke, UICorner, UIGradient or CanvasGroup anywhere under the bar.

**Changes behind `Hotbar.slot` (`src/client/Controllers/Hotbar.luau`):**
- New frozen tables: `RECT` (atlas rects from section 7) and `SOCKETS` (section 2 positions and tiers). New `Hotbar.rail(root)` builds the three rail images and the boss key; the row calls it once.
- `Hotbar.slot(parent, kind, key, tier)` builds the section 4 layers and returns `{ Root, Icon, Key, Pip, Fill, Shade, Meniscus, Timer, Rim, Kind, Look, Pressed, Ends }`. `Fill` is the Well, so Shade and Timer stay inside it as `00_BUILD_CONSTRAINTS.md` requires. `Rim` becomes the ImageLabel; `Bead` and `Scale` go.
- `Hotbar.pip(slot, color)` sets `Pip.ImageColor3 = color`.
- `Hotbar.icon(slot, kind)` swaps `Icon.ImageRectOffset` (Blank hides it). No instance rebuild. `MoveIcons` stays for touch only.
- `Hotbar.show(...)` keeps its signature and early return; it starts the Shade tween on entering Cooling and re-tweens only on drift, instead of writing `Shade.Size` every frame. `flare` becomes the rim-light strike from section 6.
- `Hotbar.cooldownText` is unchanged.

**Elsewhere:**
- `ActionBar.luau`: position each cell from `Hotbar.SOCKETS[n]` instead of `(n - 1) * STEP`; call `Hotbar.rail(root)`; parent `Count` into the Gourd's Well.
- `HudLayout.luau`: `ActionBarSize = { 648, 96 }`, `ActionBarBase = 0.8333`, MinScale stays 0.84. At 1080p `vitalsBottom` rises from about 90 px to 122 px; the toast follows.
- `HudForge.luau`: add `Forge.HotbarAtlas`.
- `SpellHud.luau`: only if the creator puts the Arsenal on the boss, hide the desktop seal and spell slots; touch unchanged.
- Tests: `tools/test_hotbar.luau` (the studs, notches, halo, 52 px and 472 x 61 asserts are replaced by the section 10 checks) and `tools/test_hud_layout.luau` (overlap at small and wide viewports).

## 9. First deliverable, before the row

One verb socket and one end cap: the left end of RailLeft from the lion to the first post (inner x 0 to 106: lion, plinth, Slash socket and post, with its frieze and bead), with the Light glyph and a Bone pearl composited in, plus the same piece in a Cooling state at 60 percent with the meniscus.

Composite it on one board, at 1x (true 1080p pixel size) and at 4x (nearest neighbour), over three backdrops from our own game captures (bright sky, snow, a dark interior), beside:
1. The rejected slot, a Studio capture of the current `Hotbar.luau` at 1080p.
2. The creator's video-03 slot (`final_slot_f750_x3.png` from the 03_hotbar stills).
3. The three closest references, as links only (no third-party image is saved, even under `work/`): Phantom Blade Zero's gourd diamond, Black Myth: Wukong's spell hexagon, Diablo IV's rail with its sculpture end cap, at the `STUDY.md` section 2 URLs.

The board lives under `work/hotbar-art/` and is never committed. The 1x view is a local downsample (box filter from the 2x render), so it only approximates Roblox's own sampling; the true in-Studio 1x read comes after the upload yes (check 4). Nothing is uploaded for the board. The creator sees it before any further art or any upload ask. If the lion reads as a dark blob at 78 px, the fallback is a stepped cast end with a fret return (never a resculpt).

## 10. Acceptance checks

1. Atlas is 1024 x 1024, straight alpha, edges dilated, gutters of at least 8 px, every rect matching section 7, each glyph at exactly 2x its display size.
2. Casting mean luminance below Bronze; Gilt-range pixels under 5 percent of opaque casting pixels; no opaque bronze pixel with green above red (no verdigris).
3. Every glyph's lit value is brighter than the casting's 95th-percentile luminance.
4. Real-size read in Studio at 1080p, the 1096 x 604 window (scale 0.84) and 1440p: the fret does not shimmer; key text is at least 9 px on screen and "Shift/Q" and "D-Down" fit their cartouches; the Gourd count never overlaps the Heal glyph; the eight sockets, two groups, boss and lions read in a 50 percent squint.
5. Under the bar: 87 instances (85 without the boss key) and no CanvasGroup, UIStroke, UICorner or UIGradient.
6. Steady state writes nothing: calling `show` again with the same look writes no property; a cooldown creates one tween, not per-frame writes.
7. ReducedFlashes lowers the rim peak through `Effects.flash` (to `Effects.FlashFloor`, 0.35 of it) and drops the charge Rim hold; ReducedMotion removes the press offset and the bar's rise; colour changes always play; two slots coming back together strike one Rim only.
8. `tools/test_hotbar.luau` and `tools/test_hud_layout.luau` updated and passing; `ASURA_BUILD_OUTPUT=work/verify.rbxlx bash tools/verify_all.sh` passes under heavy.lock.
9. A single-client Play check: each cooldown drains and strikes, an Arsenal swap changes a spell glyph, the Gourd count steps to 0 and dims, the vitals plate and toast clear the taller bar. Recorded separately from any multiplayer check.
10. The Blender rules in section 7 were followed and the 0XKENSE1 checklist recorded.
11. The creator approved the first deliverable and then the single-image upload batch.

## 11. How the vitals plate and the boss bar follow

Same light, palette, bronze and contact shadow; a second atlas and a second upload batch, later. Both casings below are 9-slices: either give each its own image, or first prove in Studio that SliceCenter is measured inside an ImageRect sub-rect (undocumented; see `STUDY.md` section 6).
- **Vitals plate:** the lacquer casing becomes a cast bronze casing with the bell-lip bead along its bottom and a short leiwen frieze only in its fixed end pieces. It is a 9-slice whose stretched centre is plain lip and bead, so nothing smears. The health, stamina and Qi fills stay `Forge.trough` Frames inside baked lacquer channels, because they resize every frame. The chisel ends become small cast finials.
- **Boss bar:** a long 9-slice casting with the wheel boss cast at the left end (replacing the drawn seal there) and a fret return at the right. Plain lip and bead in the stretched centre. The gilt posture notch and the fills stay Frames. Title text stays Garamond.

## 12. Runner-up directions

**Inlaid Lacquer Case.** A scholar's lacquer writing-case tray: eight black urushi tiles on a low lacquer rail, each with a gilt double inlay line that folds into a leiwen hook at two diagonal corners, thin bronze L-mounts at the corners, segmented bone-inlay glyphs, cinnabar lacquer for Art and Gourd, Negoro wear (black worn through to cinnabar) and a mother-of-pearl pip. A centre roundel carries the existing wheel seal and the Arsenal key. It is the cheapest to build (one atlas, a 9-slice rail with ruyi hinge-plate ends) and the quietest. Its risk is that its finest lines (1 to 1.6 px) sit at the limit of what survives downsampling at 900 px, and that cinnabar on three surfaces drifts toward the souvenir palette. Pick it if the casting reads too heavy.

**Relic Cord.** The bar as a cultivator's string of worn relics on a braided cinnabar silk cord: four cast bronze plaques from one mould for the combat verbs, a larger plaque with a cinnabar well for Art, two jade talisman tablets in different cuts for the spells, and a real dried double gourd hanging lowest at the right end, with a bronze wheel coin threaded between the groups and a knot and tassel at the left end. Presses swing the relic on its loop. It is the most original and the most alive, but its ragged silhouette costs fight readability, it needs about 12 modelled pieces over several Blender sessions, and its cord does not become a casing for the vitals or the boss bar. Pick it if the creator wants character over architecture.

## 13. Open questions for the creator

1. **Should the centre wheel boss become the Arsenal seal's desktop home (B / Select), with the old bottom-right seal and spell slots hidden on desktop?** Recommendation: yes. It gives the boss a job, finishes the move of the spells into the bar, and keeps touch unchanged.
2. **Guardian lions as end caps, or stepped cast ends?** Recommendation: lions, rendered from the untouched CC0 scan, decided by the first-deliverable board; stepped ends with a fret return if they read as blobs at 78 px.
3. **Accept the bar growing from 472 x 61 to 648 x 96, which lifts the vitals plate and toast by about 32 px at 1080p?** Recommendation: yes. The stepped massing is what makes the bar read as one object.
4. **Press feedback without the lift: the glyph sinks 1 px and the pearl turns gilt, while the casting stays still.** Recommendation: accept. A cast key presses; the casting is one image and cannot move per socket.
5. **Glyph language: carved bone inlay with brush-tapered ends, or flat brush calligraphy?** Recommendation: bone inlay. It belongs to the casting's material and holds its shape at 30 px.
6. **The Gourd's cinnabar floor as the bar's one coloured field?** Recommendation: yes. Only the flask is loud, and the count sits on it in Garamond.
7. **One 1024 x 1024 atlas upload after the board is approved?** Recommendation: yes, a single-image batch; the vitals and boss-bar casings come later as their own batch.

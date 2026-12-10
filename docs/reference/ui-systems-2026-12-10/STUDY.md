# UI systems study for the hotbar, 10 Dec 2026

Why: the creator rejected the first hotbar slot (`src/client/Controllers/Hotbar.luau`, spec in `docs/reference/creator-videos-2026-12-10/03_hotbar.md` section 3) with the words "our hotbar looks boring and not intricate at all – you need to look at really good UI systems". Four study passes looked at action bars in other games to learn where the craft sits. Everything below is study. Nothing is copied, no screenshot enters the repo or an upload, and our art stays our own (Blender renders or procedural paint).

The chosen direction and the build spec are in `HOTBAR_ART_SPEC.md` in this folder. Code constraints are in `00_BUILD_CONSTRAINTS.md`.

## 1. How we looked

Four lenses, each in its own browser tab, at full resolution with the slot region enlarged 2x to 9x by an inspection-only page script:

1. Soulslike and East Asian action games (weapon, spell, tool and flask slots).
2. Ornate action bars built as one sculpted object.
3. Roblox action-game HUDs, and which ornate techniques survive Roblox 2D UI.
4. Craft principles and the state language (cooldown, ready, press, charge, starved, highlight).

Nothing was downloaded, no account was used, and cookie banners were declined or left alone. gameuidatabase.com, asia.si.edu and some museum pages sat behind bot checks; we did not get past them. Most screenshots came from interfaceingame.com, official Steam store pages, the FFXIV Lodestone, warcraft.wiki.gg and press or forum images. Pixel sizes are estimates from 1080p or 1440p crops.

"Viewed" means a lens saw the HUD at pixel level. "Read" means text only.

## 2. What was looked at

| Game | Evidence | Sources |
|---|---|---|
| Sekiro: Shadows Die Twice | viewed | https://interfaceingame.com/screenshots/sekiro-shadows-die-twice-in-game/ , https://interfaceingame.com/screenshots/sekiro-shadows-die-twice-boss-fight/ |
| Elden Ring | viewed | https://interfaceingame.com/screenshots/elden-ring-boss-fight/ |
| Black Myth: Wukong | viewed | https://interfaceingame.com/screenshots/black-myth-wukong-hud/ , https://interfaceingame.com/games/black-myth-wukong/ |
| Lies of P | viewed | https://interfaceingame.com/games/lies-of-p/ (HUD 2) |
| Ghost of Tsushima | viewed (no hotbar in its HUD) | https://interfaceingame.com/screenshots/ghost-of-tsushima-hud/ |
| Phantom Blade Zero | viewed | https://interfaceingame.com/screenshots/phantom-blade-zero-boss-hud/ |
| Diablo IV (beta) | viewed (one video frame, one boss-fight still) | https://interfaceingame.com/screenshots/diablo-iv-beta-in-game-4/ , https://interfaceingame.com/screenshots/diablo-iv-beta-boss-fight/ |
| Path of Exile 2 | viewed | https://store.steampowered.com/app/2694490/Path_of_Exile_2/ |
| Path of Exile | viewed | https://store.steampowered.com/app/238960/Path_of_Exile/ |
| Baldur's Gate 3 | viewed | https://store.steampowered.com/app/1086940/Baldurs_Gate_3/ |
| Guild Wars 2 | viewed | https://store.steampowered.com/app/1284210/Guild_Wars_2/ , https://wiki.guildwars2.com/wiki/UI |
| Final Fantasy XIV | viewed | https://na.finalfantasyxiv.com/uiguide/know/know-hud/hud-name.html , https://na.finalfantasyxiv.com/uiguide/know/know-hb/hotbar_shape.html |
| Hades II | unconfirmed (the only source is gameuidatabase.com, which section 1 lists as behind a bot check; treat as not seen) | https://www.gameuidatabase.com/gameData.php?id=2192 |
| Hades | viewed | https://interfaceingame.com/screenshots/hades-fight/ |
| World of Warcraft, classic bar and end-cap texture | viewed | https://warcraft.wiki.gg/wiki/Action_bar |
| World of Warcraft, Retail bar | viewed (4K still); cooldown API read | https://interfaceingame.com/screenshots/world-of-warcraft-fight/ , https://warcraft.wiki.gg/wiki/API_Cooldown_SetBlingDuration , https://warcraft.wiki.gg/wiki/API:Cooldown_SetDrawEdge |
| Lost Ark | read only (guides; no HUD image seen) | https://dexerto.com/gaming/what-are-identity-skills-in-lost-ark-abilities-for-all-classes-1755861 , https://sportskeeda.com/esports/how-change-hud-size-lost-ark |
| Deepwoken (Roblox) | viewed | https://www.destructoid.com/wp-content/uploads/2024/11/ultimate-deepwoken-beginners-guide-ui.png |
| Arcane Odyssey (Roblox) | viewed (815 x 220 forum shot; the exact thread was not recorded, so only the forum root is given) | https://forum.arcaneodyssey.net/ |
| Rell Seas (Roblox) | viewed (soft at that size) | https://www.gamepur.com/wp-content/uploads/2024/01/ship-customization-in-rell-seas-roblox.jpeg |
| The Strongest Battlegrounds (Roblox) | thumbnail only (a low-res search-result image; no page URL was recorded, so it is cited for nothing beyond "plain squares") | none recorded |
| Pressure (Roblox) | viewed (shop grid and health dial, not a combat bar) | https://static1.thegamerimages.com/wordpress/wp-content/uploads/wm/2024/10/image_2024-10-01_172815248.png |
| Roblox engine facts | read | https://create.roblox.com/docs/ui/9-slice , https://create.roblox.com/docs/reference/engine/classes/ImageLabel , https://create.roblox.com/docs/ui/size-modifiers , https://devforum.roblox.com/t/full-release-upgraded-ui-gradients/4846594 (29 Oct 2026). DevForum threads on CanvasGroup memory, radial cooldowns, sprite sheets and alpha fringing were read but their URLs were not recorded, so those points are marked "reported" below |

Not seen, so not cited for any visual detail: Nioh 2, Wo Long, Naraka, Where Winds Meet (no pages reached), the modern WoW gryphon and wyvern end caps (memory only), Lost Ark's frames, Type Soul, Fisch, Dead Rails, and the Wukong healing gourd.

## 3. What each teaches

**Sekiro.** No bar and no frame lines. The tool slot is a soft-edged square of sumi-ink wash, about 90 px, and the quick item is about 60 px, so hierarchy comes from scale. Counts are large thin serif numerals laid straight over the icon corner. The gourd at zero keeps its picture; the numeral carries the state. Icons are painted objects that break the slot edge.

**Elden Ring.** Four portrait slots (about 4:5) in a cross, translucent near-black fill, near-invisible side edges. All ornament sits on the top and bottom edges: one gilt hairline that swells into a small centred flourish. Proof that one finely drawn ornament per edge reads as ornate. Icons are desaturated painted objects.

**Black Myth: Wukong.** Hexagonal spell slots with a double hairline rim (line, gap, line), which reads as inlay rather than an outline. Icons are bone-white brush calligraphy in one tone, with tapered stroke ends. Cooldown is a vertical liquid level with one bright meniscus line. Key labels are separate keycaps below the slot, and a cooling slot's keycap turns dark. An empty slot is a ghost hexagon with one diagonal slash. Glow is kept for charged focus pips only.

**Lies of P.** Keycaps straddle the frame edge, half in and half out. The flask is the one slot with a colour field (crimson). Diamond weapon slots carry a small emblem at the bottom vertex.

**Ghost of Tsushima.** No hotbar. The craft is restraint: small resolve orbs with gold-leaf grain inside the shape, and a health stroke ending in a dry-brush tail.

**Phantom Blade Zero.** A wuxia soulslike, the closest tonal match. The gourd sits in a diamond that caps the health bar, so the flask is structurally part of the HUD. A small stepped key-fret sits inside only two opposite vertices; the bare ones make the ornamented ones count. Cooldown is a fill-edge line, like Wukong. The weapon-art icon breaks out past the frame.

**Diablo IV.** The bar is one continuous wrought-iron rail with shared posts between cells, not separate boxes. Silhouette breaks live on the rail (spikes at posts, a level diamond lapping its edge, gargoyle sculpture end caps). The frame is cool and desaturated, the icon tiles warm, and every bevel is lit from the top left. Keycaps hang below as separate chips.

**Path of Exile 2 and Path of Exile.** The bar is a carved relief with stepped, architectural massing (a recessed upper tier, pilasters, statues leaning on the orbs). The ornament lives in the backplate; the slots are plain dark wells with a thin bevelled rim. Key tabs hang half off the slot's bottom edge. Empty slots stay as wells.

**Baldur's Gate 3.** A leather panel with a gilt edge line carries the ornament; tiles are frameless with tight gaps. Icons are single-value engraved glyphs on tinted tiles, which stay readable however busy the frame is.

**Guild Wars 2.** Nearly frameless slots split into two groups around a central health orb, the bar's one ornament. A round key chip on the bottom edge doubles as a status ring (red when out of range).

**Final Fantasy XIV.** A cheap bevel from a glossy band on the top edge plus a soft drop shadow. A pale glowing rim is kept for "ready now". Number positions never change across 40-plus slots.

**Hades (and Hades II, unconfirmed).** A debossed ghost glyph in an empty slot was noted for Hades II, but that source was not reachable (section 2), so treat it as unconfirmed. A double rim (dark band plus one bright line) reads as metal at small size. Hades adds a coloured strip on one edge only for category, and finials on two vertices. Its black ink outlines and cel shading are exactly what our rules forbid.

**World of Warcraft.** The classic end-cap texture shown on the wiki page is a seated stone lion, nearly hueless, facing inward, mirrored for the other end (the game also has a gryphon cap; only the lion was viewed). The Retail bar's value is its state vocabulary: radial cooldown with a bright leading edge, a centred countdown only on long cooldowns, a one-shot ready "bling" (about 1000 ms by API default), a moving gold border for procs, desaturation for unusable, red keybind text for out of range, and fixed corners for key and count.

**Lost Ark (read).** Only the layout is confirmed: the class meter sits in the middle of the bottom row between skills and items.

**Deepwoken.** Slot fill hue encodes category. The key number sits in a tab that breaks the top edge; charge and stack markers hang off the frame, so the slot centre stays clean.

**Arcane Odyssey.** Corner brackets heavier than the border give a metal-bound look cheaply. Icons are rendered items with their own light, the biggest gap from our flat ivory icons. One hero ornament (a glass orb in a gilt ring) anchors the HUD.

**Rell Seas.** A consistent pixel-painted kit reads as premium on Roblox when shown at integer scale. End flourishes that break the bar's silhouette are the cheapest way to make a long bar feel ornate.

**The Strongest Battlegrounds.** The genre floor: plain translucent squares with text. The creator has rejected this level.

**Pressure.** Inset stitched or riveted lines read as craft from one image. 3D-rendered icons with real lighting beat flat glyphs.

## 4. Craft principles

1. **Three layers, each with one job.** The bar or backplate carries the ornament. The slot frame stays plain (a rim and a recessed well). The icon carries the clarity. Our rejected slot put many small flat pieces (studs, notches, a pip) on the slot layer and left the bar layer empty.
2. **Value depth, not line count.** Strong slots show at least four value steps: a dark recessed field, a frame body, a lit rim on the light side and a shadow line on the far side. Ours had two.
3. **One light for the whole HUD.** Every bevel lit from the top left, as in `wheel_emblem.py`, so the bar reads as one object.
4. **Line, gap, line.** A double rim reads as inlay at 48 px; one thick stroke reads as a cartoon outline.
5. **One motif family, used sparingly and from our world.** Temple key-fret (leiwen), bell bronze, the broken wheel, the guardian lions. Corner ornament or edge-centre ornament per tier, never both everywhere.
6. **Silhouette breaks belong to the bar.** Stepped massing, end caps on the baseline, a central medallion, posts. A row of identical squares never gets a silhouette however ornate each square is.
7. **Hierarchy by scale and shape.** The hero slots (Art, Gourd) are larger; the combat verbs are the quietest.
8. **The frame is darker and less saturated than the icon.** The icon is the brightest thing on the bar.
9. **One dominant value per icon.** A single-tone glyph (ivory or bone) with real shading and tapered ends. No multicolour icons, no thin vector strokes, no ink outlines.
10. **Colour as a state accent.** Jade for Qi and ready spells, cinnabar for the flask, gilt for a moment of focus. At most one or two things glow, and only for "ready to spend".
11. **Labels live on the frame, not the art.** One placement for every slot.
12. **Empty slots keep their place.** A visible recess or ghost glyph, so the rhythm holds.
13. **Wear where hands touch.** Polished crests, chipped mouths, a dent or crack per piece. Never all-over noise.

## 5. State and motion language

| State | What the references do | What transfers |
|---|---|---|
| Cooldown | Wukong and Phantom Blade Zero: a vertical wash with one bright meniscus line. WoW: radial swipe with a bright edge and a centred number on long cooldowns. | Vertical level with a 1 px gilt meniscus: one Frame tweened once. Number only on long cooldowns. |
| Ready again | WoW: one short bling. FFXIV: rim glow. | One warm rim-light pulse, about 0.5 s, gilt never white, plus the existing bronze tick cue. Reduced flashes: colour return only. |
| Press | Mostly invisible in stills. | A small sink, never a bounce. |
| Starved (no Qi) | WoW: desaturate and darken. | Glyph toward Patina, state light Patina, no pulse. |
| Blocked or out of range | WoW and GW2: the key label turns red. | Key text to Cinnabar. |
| Empty | Wukong ghost slash, PoE2 dark well (a Hades II debossed glyph is unconfirmed). | The recess stays; ghost glyph or nothing. |
| Charge | Wukong focus pips brighten; Diablo IV liquid with a meniscus. | Reuse the cooldown level, rising, in Ember or Gilt. |
| Count | Sekiro and Phantom Blade Zero: a big serif numeral, no chip. | A Garamond numeral that steps without counting. |
| Idle | Tsushima hides tools until used. | Optional later: fade the whole bar out of combat. |

Motion was studied from stills plus the WoW API text. No video of press or cooldown animation was studied frame by frame; that remains open.

## 6. Roblox limits that shape the design

- Uploaded images are capped at 1024 x 1024. One atlas with ImageRectOffset and ImageRectSize can hold the whole bar.
- 9-slice (ScaleType Slice, SliceCenter in source pixels, SliceScale) stretches its centre and edges. Ornament in a stretched region smears, so ornament stays in corners or in fixed-size images. The official pages do not say whether SliceCenter is measured inside an ImageRect sub-rect; only a DevForum report says it works. Not verified in Studio, so the hotbar spec does not depend on it (its rim sprites are fixed-size).
- No custom shaders, masks or blend modes. UIGradient is linear; the 29 Oct 2026 DevForum post adds Radial and Conical types and tiling, but its thread title and body disagree on whether it is a full release or a Studio beta (File > Beta Features). Not tested by us and not used by the hotbar. UIStroke cannot be chipped, broken or two-tone, so the material look must be baked into images.
- ImageColor3 multiplies. Art meant for tinting must be rendered near-white with value shading only.
- Reported on the DevForum (not tested by us): Roblox does not support premultiplied alpha. Export straight alpha with transparent-pixel RGB dilated outward from the edge colour, or dark fringes appear on lacquer.
- Bilinear sampling bleeds between packed sprites: keep at least 8 px gutters at 2x.
- Reported on the DevForum (not tested by us): CanvasGroup costs a texture per group, holds memory while hidden, renders blank at the memory cap and re-allocates on size tweens. The current slot uses one per icon; the new one should use none.
- Tween on state change; never write layout every frame. Size tweens on one Frame are cheap.
- UIGradient banding on near-black was reported in the October thread; prefer baked shading on lacquer.
- UITextSizeConstraint is meant for TextScaled labels and also shields a label from the player's Preferred Text Size setting (the first from the size-modifiers page, the second from https://devforum.roblox.com/t/new-preferred-text-size-setting-makes-it-impossible-to-have-text-objects-using-richtext-without-textscaled-enabled-that-arent-affected-by-the-setting/3914959 ; not tested by us). Key labels in fixed cartouches need both.
- Every image upload needs the creator's yes as a batch.

## 7. Pitfalls

- Rebuilding ornament from Frames again (studs, notches, lines): high instance count and still flat.
- Ornament on every slot, or a gilt frame brighter than the icons.
- Copying any studied frame: no Elden Ring flourish, no Phantom Blade Zero frame, no Lies of P hatch, no Diablo IV stained glass, no Deepwoken pastels. Only structural moves transfer.
- Green verdigris on bronze (the creator's bell ruling). Jade is a state and stone colour, never corrosion.
- Cel bands or ink outlines on glyphs or bevels.
- Taotie masks or dragons on 50 px slots: they turn to mush and read as souvenir kitsch.
- Cinnabar and gilt on every surface: the tourist palette. Cinnabar is a field on one slot and an accent elsewhere.
- Strobing ready glows, persistent glows, or a white flash. Flashes go through `Effects.flash` and the photosensitivity setting.
- Pixel art at non-integer scale, or mixing pixel art with smooth vector UI.
- A 9-sliced frame with ornament in its centre.
- Diamond slots at 52 px lose about half the icon area.
- Citing games that were not viewed.

## 8. Second study (agy, Gemini), 10 Dec

agy studied the same question on its own, without seeing the proposals above. Its raw text is kept outside the repository.

- It also proposed three directions and chose one built on the broken wheel: the wheel as the left end cap and as a round medallion for the Weapon Art.
- Where it agrees with the spec: baked Blender sprites in one or two 1024 atlases, not Frames; bronze and black lacquer; cinnabar kept to the Gourd; our own emblem in place of generic temple trim.
- Where it differs: it gives each role its own slot outline (clasped squares for the four verbs, a round medallion for the Art, chamfered tablets for the spells, a vessel for the Gourd). The spec tells roles apart by socket size and height on one casting. The spec's section 2 already notes that diamond slots lose about half the icon area at 52 px, so outlines are held back.
- Carried over as a check for the first-deliverable board: with keys and glyphs hidden, can a player still tell verbs, spells, Art and Gourd apart by shape alone? If not, the Art socket becomes a round wheel medallion, which the centre boss already supports.

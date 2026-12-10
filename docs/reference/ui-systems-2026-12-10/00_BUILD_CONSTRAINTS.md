# Hotbar art: build constraints from the HUD code

From the game-ui-rebuild session, 10 Dec 2026. Any hotbar art spec in this folder must respect these or say what it changes.

## Layout (src/client/Controllers/HudLayout.luau)

- Sizes are authored at a 900 px screen height, then scaled by UIScale = max(0.88 x factor, 0.84), with factor = height / 900 clamped to 0.7 to 1.35.
- The bar today is 472 x 61, centred, 16 px above the bottom edge: 8 slots of 52 px with 8 px gaps. The extra height is for the hanging pip.
- The tightest case is the 1096 x 604 Studio window: the bar renders at 0.84, so a 52 px slot is about 44 px on screen.
- Above the bar, `Layout.vitalsBottom` stacks the vitals plate (480 x 118 authored, base 0.88, MinScale 0.66) starting 10 px above the bar. The toast sits above the vitals (Toast.Bottom at least 200).
- Width neighbours that must stay clear (tools/test_hud_layout.luau checks overlap at small and wide viewports): the spell slots bottom-right (306 x 112 at -24, -24, base 0.85), and the Codex button and ControlsPill in the left column at 55% height.
- A bigger slot or deeper bar is allowed. It pushes the vitals and the toast up, so the spec must state the new `ActionBarSize` and accept that cascade.
- The touch layout (`Layout.touch`) is separate and stays unchanged.

## Palette (HudForge.Color)

Lacquer 14,13,12. Trough 24,21,19. Bronze 140,116,81. Gilt 214,182,128. Ivory 237,228,211. Bone 217,199,154. Jade 95,160,136 (Qi). Cinnabar, CinnabarDeep, Ember, Muted. Patina 62,49,34.

Frames, strokes and text use it everywhere: vitals, boss bar, title, character creation, Ledger, PartyStrip. Paint art inside this palette, or say which colours change.

## Images today

- One uploaded HUD image: `Forge.SealImage`, a Blender-rendered gilt wheel medallion on cinnabar lacquer (tools/blender/ui/wheel_emblem.py; broken ring, one spoke missing). Drawn only through `Forge.wheel()`, ScaleType Fit, near-white tint. Used four times, at 15 to 34 px.
- That render-then-upload route is the precedent for slot art. Uploads go through Open Cloud; record the ids. Each batch needs the creator's yes.
- No 9-slice anywhere in src yet. A 9-sliced frame would be the first; its corners need SliceScale tuned to stay crisp from UIScale 0.84 to 1.2.

## The look seam in Hotbar.luau

- `Hotbar.slot(parent, kind, key)` builds everything and returns { Root, Rim, Icon, Key, Pip, Bead, Scale, Fill, Shade, Timer }.
- `Hotbar.show(slot, look, pressed, remaining, total)` and `Hotbar.pip()` are the only state writers; the row calls only those.
- A new art set swaps those three functions. Shade and Timer must stay inside Fill: the cooldown drains top-down with a number in the middle.

## The rest of the HUD (InterfaceController.luau)

- Vitals (buildVitals, about line 365): `Forge.trough` gauges (health blood red, stamina Bone, Qi Jade), each a lacquer casing with a bronze rim and chisel ends; `Forge.gourd` for the flask; a posture bar.
- Boss bar (about line 439): lacquer casing with a bronze rim, bronze hairline reaches either side, the wheel seal at the left end and a chisel at the right, a gilt diamond posture notch, title and phase text.
- Beside an ornate hotbar both would read as flat. Each needs a casing (a 9-sliced frame with end caps, the seal or a new finial). The fills can stay Frames: they resize every frame, and an image fill would need a ClipsDescendants mask.
- Keep vitals text at 12 px or more on screen.

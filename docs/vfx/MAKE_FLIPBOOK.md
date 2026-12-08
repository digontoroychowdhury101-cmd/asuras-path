# make_flipbook: black/white renders to Roblox flipbook sheets

Method learned from yorusdevs' YouTube VFX pipeline; our own code.

Render an effect twice, once on pure black and once on pure white, with the same camera.
The tool works out a clean straight-alpha cutout from the pair, packs the frames into
ParticleEmitter flipbook sheets, and lints them. Dark smoke and bright glow both come out
right, which a plain "transparent film" render often gets wrong.

Needs numpy and Pillow (both in `work/.venv`).

## Render the two passes in Blender

- Render Properties > Film > Transparent: **off**.
- World colour: pure black (0,0,0) for pass 1, pure white (1,1,1) for pass 2. Strength 1.
- Colour Management > View Transform: **Standard** (not AgX or Filmic), Look None. Otherwise the
  backgrounds stop being exactly 0 and 1 and the alpha comes out wrong.
- Same camera, same seed, same frame range, same resolution for both passes. Output PNG into
  two folders, for example `black/` and `white/`.
- Keep anything that must not be lit by the world colour (the sky, bounce light) off. The world
  light changes between passes, so use emission-only or unlit materials where you can.

## Commands

    PY=work/.venv/Scripts/python
    $PY tools/vfx/make_flipbook.py --black r/black --white r/white --out out --name slash --start 1 --slash
    $PY tools/vfx/make_flipbook.py --rgba r/rgba --out out --name aura --loop 4 --fps 24 --check-loop
    $PY tools/vfx/make_flipbook.py --black b --white w --out out --name hit --grid 8 --tint-white
    $PY tools/vfx/make_flipbook.py --lint out/slash_00.png out/slash_01.png --slash

- `--start N` drops the first N frames. Default 0. One-shots usually use 1: the first frame is warm-up.
- `--grid 2|4|8` (default 4), `--size 256|512|1024` (default 1024, the Roblox maximum).
  Each cell is size/grid. Frames shrink to fit the cell minus `--pad` px (default 4) on every side,
  centred, aspect kept. Frames fill left to right, then top to bottom. Extra frames go to
  `name_00.png`, `name_01.png`, and so on.
- `--loop K` blends the last K frames into the first K, then drops the first K, so the loop has no jump.
  Output has n - K frames.
- `--tint-white` also writes `name_white_NN.png`: RGB is the luminance scaled so the brightest pixel
  is 1, alpha kept. Use it when the game should tint a layer with `ParticleEmitter.Color`.
  (This is the "white" output. `--white DIR` is the input folder.)
- `--crop` crops every frame to one square around the union of their visible alpha before packing. The
  effect keeps its size and place across frames, and the cells hold the effect instead of empty render space.
- `name.json` holds grid, size, frames per sheet, `FlipbookLayout` and `FlipbookFramerate`.

## Simulated smoke: `tools/vfx/blender_smoke_puff.py`

A Mantaflow puff that pops, billows and spreads, rendered on black and on white for this tool. Run it under
heavy.lock (it is a Blender sim and render, about 9 minutes on this PC's CPU):

    "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup \
        -P tools/vfx/blender_smoke_puff.py -- --out work/vfx-flipbook/smoke_puff2 --res 104 --noise 2 --px 512 --samples 80
    $PY tools/vfx/make_flipbook.py --black work/vfx-flipbook/smoke_puff2/black --white work/vfx-flipbook/smoke_puff2/white \
        --out work/vfx-flipbook/smoke_puff2/sheet --name smoke_puff --start 1 --crop --tint-white --fps 16

- `--preview` bakes at 48 with no noise and 24 samples (under a minute) to check the motion first.
- What it teaches: a gas sim is incompressible, so an outward push on the smoke is removed and the
  puff never pops. The emitter itself inflates over frames 1 to 4 instead. An open floor stops the smoke
  pooling into a flat-bottomed block. A domain much wider than the smoke matters too: an open wall deletes
  smoke along a straight line, which shows as a hard rectangular edge (8 Dec, run 1).
- What it does not do yet (8 Dec, runs 2 and 3): it billows like ref07's ground dust but does not fray into
  strands, and its coverage keeps rising to the last frame, so fade it in game with the emitter's
  Transparency over lifetime. Stronger heat, vorticity and finer noise (run 3) made a larger, softer fog
  ball, not strands. Strands need another method, such as particle trails advected by curl noise.
- The world colour reaches only the camera (Light Path, Is Camera Ray). The smoke is lit by a constant grey
  and a key sun, so the black and white passes light it the same way and the matte stays exact.

## Lint (runs after packing, or with `--lint`)

PASS or WARN for each: edge margin (nothing visible within `--margin` px, default 4, of a cell
edge), empty cells, taper at both ends (`--slash`, for blades and streaks), loop seam
(`--loop` or `--check-loop`), and sheet size (power-of-two square, at most 1024).
Warnings do not fail the run. `--strict` makes any warning exit 1.

## Roblox settings

- ParticleEmitter: `Texture` = the sheet, `FlipbookLayout` = the sidecar value (Grid2x2, Grid4x4 or Grid8x8),
  `FlipbookFramerate` = the sidecar value.
- `FlipbookMode`: OneShot for bursts and hits (the animation plays once over the particle's life, so set
  `Lifetime` to frames / fps). Loop for auras and ambient effects.
- Largest sheet is 1024 x 1024. For more frames or more detail, use more sheets, one emitter each.
- LightEmission: glow and fire layers use 1 (additive). Dark cores, smoke and ink need
  LightEmission 0 on a **separate emitter layer**, or they wash out to nothing.

## Tests

    work/.venv/Scripts/python tools/vfx/test_make_flipbook.py

Writes only under `work/vfx-flipbook-test/`.

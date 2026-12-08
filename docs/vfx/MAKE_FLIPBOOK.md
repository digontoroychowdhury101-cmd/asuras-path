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
- `--toon [BANDS]` cel-shades the frames before the crop, for the kit's inked toon look (VFX_STANDARD
  rules 9 and 11; the kit's `smoke_toon_4x4`). Do not use it for game effects. On 9 Dec the creator
  ruled: "vfx should not look cartoonish by any means". The run 4 toon sheets, with flat bands and an
  ink rim, read as stickers. Pack game effects soft, without `--toon`: keep the render's shading,
  alpha falloff and inner detail. The flag stays only for tests and for comparison.
  - Tones: the lit colour is smoothed by `--toon-soften` px (default 1.5, keeps render noise out of the
    band edges), then split into 2 or 3 flat tones (default 3) by luminance. The splits are quantiles
    over all frames and each tone is its band's mean, so the tones hold steady across the sheet. Hue is
    kept, so a fire core stays orange.
  - Edge: alpha becomes a smoothstep over `--toon-edge LO,HI` (default 0.30,0.42). The thin fringe goes
    and the silhouette is a narrow ramp. As a sim's density thins, the cut eats inward, so a dissolving
    sim reads as the puff eroding and shrinking.
  - Rim: `--toon-rim PX` (in render px, before the crop) adds an ink outline (#252B30) outside the shape,
    as the kit's `_inked` textures do. 4 px suits a 512 render.
  - The tones only band well if the render has a lit side and a shaded side. With a bright ambient the
    bands follow thickness instead, which gives a white ring round a grey core. The sim script below lights
    with a dim fill and a strong key from the upper left for this reason.
  - Erode: `--toon-erode K` eats the alpha over the last K frames with one fixed smooth noise field,
    more each frame, so holes open and the shape breaks into inked clumps, as the kit's drawn smoke
    erodes. `--toon-erode-amount` (default 1) sets how hard; 2 leaves about half the peak coverage on the
    last frame of the puff. Use it when a sim does not thin out on its own (see the dissolve note below).
  - The splits, tones, edge, rim and erode settings go into the sidecar under `toon`.
- `name.json` holds grid, size, frames per sheet, `FlipbookLayout` and `FlipbookFramerate`.

## Simulated smoke: `tools/vfx/blender_smoke_puff.py`

Mantaflow smoke effects rendered on black and on white for this tool. Run them under heavy.lock (each is
a Blender sim and render, about 9 to 11 minutes on this PC's CPU). `--effect` picks one:

- `puff` (default): pops from three inflating lumps, rises and billows, then thins away.
- `dust_ring`: ground dust for slam waves and landings. Ten lumps fly outward along a closed floor under a
  low lid and swell as they go, so the dust rolls out in clumps and never balls up. The camera looks down
  12 degrees. Not yet approved. The dust keeps rolling outward late and has reached the frame edge in
  every run so far. Orthos of 8.5 and 9.6 cut the ring's ends straight from sheet frame 7 or 10 (8 and
  9 Dec). Ortho 10.6 with domain 11 (9 Dec, run 4b) still puts alpha 0.5 on the left column and 0.3 on
  the right from sim frame 22, which is sheet frame 12, on. The dust fills the domain, so widening the
  camera alone cannot fix it. Run 4b also reads as a flat oval cloud more than a ring, and its eroded
  tail (cells 14 to 16) breaks into hollow ink loops. Plan for the next pass (orchestrator, 9 Dec; packed
  soft, with no `--toon`, per the creator's no-cartoon ruling):
  - Cut the reach to about 1.8 to 2.3, keeping domain 11 and ortho 10.6. A wider domain would spread the
    same cells over more area, and the in-game size comes from the billboard scale.
  - Clear the centre so it reads as a ring, for example by emitting from an annulus with radial velocity
    and drag.
  - Fade the tail with alpha (dissolve or a frame-wise alpha ramp), not erode, so it never breaks into
    hollow loops.
  - Check the edge columns of the raw passes on every frame before packing.
- `ember_burst`: a fuel burst that burns for about three frames, lit in the Ember palette (#D18A56,
  #FFB066, #FFF3DC on the flame grid), then grey-brown smoke takes over by sheet frame 5 and thins.
  At full resolution the flame values run lower than in the previews: emission 9 read as dull brown, so
  it is 40, with the ramp's hot stops low (0.12, 0.35, 0.65). The baked smoke colour is scaled by 2.4 so
  the smoke is not near-black. It fades on its own (dissolve 1500), so pack it without `--toon-erode`.
  Not yet approved (orchestrator review, 9 Dec, run 4). Cells 1 and 2 are grey pebbles, since the flame is
  barely lit in sim frames 1 and 2. Cells 3 and 4 are flat pastel orange with no hot core. From cell 5
  the near-black body under a thick ink edge reads as a rock or a sticker, not smoke. Next pass, packed
  soft with no `--toon` (creator, 9 Dec: never cartoonish):
  1. Start the frame list at sim frame 3.
  2. Give the fire a hot core: ramp #FFF3DC to #FFB066 to #D18A56 to #3A2A22, glowing white-hot inside
     in cells 2 to 4 and falling off smoothly to the orange edge.
  3. Lift the smoke to a mid grey-brown body (about #6B5E57) with a darker, denser core and soft, lit
     edges, so it reads as smoke on both sky and grass. Draw no outline in either phase.

The toon sheets (8 Dec, run 4; the look was rejected on 9 Dec as cartoonish, and the commands are kept
as a record). For a soft sheet, drop the `--toon*` flags:

    "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup \
        -P tools/vfx/blender_smoke_puff.py -- --effect dust_ring --out work/vfx-flipbook/dust_ring_toon \
        --res 104 --noise 2 --px 512 --samples 96
    $PY tools/vfx/make_flipbook.py --black work/vfx-flipbook/dust_ring_toon/black \
        --white work/vfx-flipbook/dust_ring_toon/white --out work/vfx-flipbook/dust_ring_toon/sheet \
        --name dust_ring_toon_4x4 --start 1 --crop --toon 3 --toon-rim 4 --toon-erode 4 \
        --toon-erode-amount 2 --tint-white

Run 2 (the soft, realistic puff, before `--effect`) is `--out work/vfx-flipbook/smoke_puff2 --res 104
--noise 2 --px 512 --samples 80` at commit 2919095a, packed without `--toon`.

- `--ortho` overrides the camera's ortho scale. There is no re-render from an old bake: a rebuilt scene
  does not load the cache (9 Dec, a `--skip-bake` run rendered empty frames over good ones), so
  `--skip-bake` now refuses to run. Change shading or framing, then re-bake.
- `--preview` bakes at 48 with no noise and 24 samples (about a minute) to check the motion first. For
  the fade, also check at `--res 72 --noise 0`: the timing barely changes with resolution.
- `--dissolve N` overrides the effect's dissolve speed (0 turns it off). Mantaflow's linear dissolve is
  not a straight line in N: at resolution 48, 44 empties the puff by sim frame 17, 120 by 27, 400 by 33,
  and 1500 lasts to about frame 45. The timing held at 72, but at the full 104 with noise 2 the same
  1500 never empties it and coverage rises to the end (8 Dec, run 4). So the toon sheets fade with
  `--toon-erode 4 --toon-erode-amount 2` in make_flipbook, which does not depend on the sim.
- Lighting for `--toon`: the fill is dim (0.15) and a key sun (energy 9) comes from the upper left and a
  little in front, with the density at 30. With run 2's brighter fill (0.45), the bands followed thickness
  and made a white ring round a grey core; with this key they make a lit side and a shaded side.
- What it teaches: a gas sim is incompressible, so an outward push on the smoke is removed and the
  puff never pops. The emitter itself inflates over frames 1 to 4 instead. An open floor stops the smoke
  pooling into a flat-bottomed block. A domain much wider than the smoke matters too: an open wall deletes
  smoke along a straight line, which shows as a hard rectangular edge (8 Dec, run 1).
- Runs 2 and 3 (8 Dec) billowed like ref07's ground dust, but their coverage kept rising to the last frame
  (log dissolve), and stronger heat, vorticity and finer noise (run 3) only made a larger, softer fog ball.
  Run 4 fades by dissolve instead. Strands are not this script's job: the kit's drawn `smoke_wisp_4x4`
  covers wisps.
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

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
- `--fade K` scales alpha down over the last K frames: the i-th of them keeps (K-i)/(K+1), so the last
  keeps 1/(K+1). Colour and outline stay as rendered, so a sim that does not thin out on its own fades
  softly, with no holes. This is the soft replacement for `--toon-erode`.
- `--fade-smooth PX` blurs the `--fade` frames (premultiplied) by up to PX render px on the last one,
  growing frame by frame. This melts a dissolving sim's grain and speckle into a smooth falloff; 3 suits a
  512 render.
- `--feather F` fades alpha to 0 inside an oval that touches the render border: full alpha within
  1 - 2F of the half-size, 0 at the oval (smoothstep). A sim's thin haze that reaches the camera edge then
  ends in an oval instead of a straight cut or a soft rectangle. 0.12 suits the dust ring.
- `--tone DARK,LIGHT` gradient-maps the colour by luminance onto a continuous ramp between two #RRGGBB.
  The luminance range is the 2nd to 98th percentile of visible pixels over the mapped frames, so values
  hold across the sheet. This turns pale sim smoke into a mid, warm body with lighter lit tops. Being
  continuous, it gives no cel look. `--tone-from N` leaves frames before N as rendered, with a 2-frame
  blend in, so an ember's fire cells stay fire. The ramp goes into the sidecar under `tone`.
  `--tone-soften PX` blurs the luminance (alpha-weighted) before mapping. Without it the map stretches
  render noise into hair-like streaks; 3 suits a 512 render.
- `--soften PX` blurs the thin edge band (premultiplied) and blends it in where alpha is below 0.3,
  fading out by 0.8, so fibrous sim edges read as round billows while the dense body keeps its detail.
- `name.json` holds grid, size, frames per sheet, `FlipbookLayout`, `FlipbookFramerate`, `fade_tail` and
  `feather` (and `fade_smooth`).

## Simulated smoke: `tools/vfx/blender_smoke_puff.py`

Mantaflow smoke effects rendered on black and on white for this tool. Run them under heavy.lock (each is
a Blender sim and render, about 9 to 11 minutes on this PC's CPU). `--effect` picks one:

- `puff` (default): pops from three inflating lumps, rises and billows, then thins away.
- `dust_ring`: ground dust for slam waves and landings. Ten lumps start on a ring of radius 0.7, so the
  centre stays clear, then fly 1.6 to 2.0 outward along a closed floor under a low lid and swell as they
  go. The dust rolls out in clumps and never balls up. The camera looks down 12 degrees (ortho 10.6,
  domain 11). Pack it with `--fade 4 --feather 0.12`. History:
  - 8 and 9 Dec: orthos of 8.5 and 9.6 cut the ring's ends straight. Run 4b (ortho 10.6, reach 2.4 to
    3.1) still had alpha 0.5 on the left column from sheet frame 12.
  - 9 Dec, run 5 previews: cutting the reach, the push (velocity factor 1.4 to 0.5), vorticity (2.0 to
    1.4), turbulence (4.0 to 2.5) and lift (beta 3.0 to 0.8) only lowered the edge alpha from 0.29 to
    0.22. A thin haze spreads along the floor to the open walls whatever the push. So `--feather` ends
    it softly in make_flipbook.
- `ember_burst`: a fuel burst that burns for about three frames, then mid grey-brown smoke takes over and
  thins. It is shaded as a hot core in the Ember palette: #FFF3DC inside, then #FFB066, #D18A56 and
  soot #3A2A22 where the flame dies (ramp stops 0.70, 0.40, 0.18, 0.06; emission 40). The frame list
  starts at sim frame 3, because in frames 1 and 2 the flame is barely lit; run 4's first two cells were
  grey pebbles. The baked smoke colour (0.42, 0.36, 0.32) is lifted 1.3 times. It fades on its own
  (dissolve 1500) at preview resolution, but not at full resolution, so pack it with `--fade 4`.
- Look (creator, 9 Dec: never cartoonish): every effect is packed soft, without `--toon`. The world gives
  a soft fill (0.4) and a key sun (energy 7) from the upper left; volume density is 20. The sides in
  shadow stay readable and the edges stay thin enough to show light. Run 4 used a dim fill (0.15), a key
  of 9 and density 30, which made the bands but turned the ember's smoke into dark rock.

Run 5 (9 Dec, soft):

    "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup \
        -P tools/vfx/blender_smoke_puff.py -- --effect dust_ring --out work/vfx-flipbook/dust_ring_soft \
        --res 104 --noise 2 --px 512 --samples 96
    $PY tools/vfx/make_flipbook.py --black work/vfx-flipbook/dust_ring_soft/black \
        --white work/vfx-flipbook/dust_ring_soft/white --out work/vfx-flipbook/dust_ring_soft/sheet \
        --name dust_ring_soft_4x4 --start 1 --crop --fade 4 --feather 0.12 --tint-white

The ember is the same with `--effect ember_burst` and `--fade 4` but no `--feather`: at full resolution
its coverage keeps rising slowly to the last frame (run 5), so it needs the fade too.

Run 5 v2 (9 Dec, repacked from the run 5 renders, no re-sim) applies the orchestrator's review: the
values were too light (white cotton dust, pale grey smoke beside ref07), the dissolve looked grainy late,
and the ring's border feather left a soft rectangle. The sheets are in each folder's `sheet2/`:

    $PY tools/vfx/make_flipbook.py --black $D/black --white $D/white --start 1 --crop --tint-white \
        --out $D/sheet2 --name dust_ring_soft_4x4 --fade 6 --fade-smooth 3 --feather 0.12 \
        --tone "#3A2E26,#A08A74"                                    # D=work/vfx-flipbook/dust_ring_soft
    ... --name ember_burst_soft_4x4 --fade 6 --fade-smooth 3 \
        --tone "#382D27,#9C8A7C" --tone-from 2                     # D=work/vfx-flipbook/ember_burst_soft

The puff's soft sheet is a repack of its run 4 renders (`puff_toon/black` and `white`, no re-sim):
`--out work/vfx-flipbook/puff_soft/sheet2 --name smoke_puff_soft_4x4 --fade 6 --fade-smooth 3
--tone "#3E342E,#A8988A"`. It replaces the rejected `smoke_puff_toon_4x4`.

v3 (9 Dec, 12:05), for styl-vfx's v10d capture, follows the orchestrator's notes on v2. The ring's body
was saturated chocolate brown (mud clods in rows 1 and 2), and the mid cells had fibrous, hair-like
edges. Each folder's `sheet3/` holds it:

    dust_ring:   --fade 6 --fade-smooth 3 --soften 4 --feather 0.12 --tone "#4A4038,#B3A595" --tone-soften 3
    ember_burst: --fade 6 --fade-smooth 3 --soften 3 --tone "#423A35,#ABA094" --tone-from 2 --tone-soften 3

Ember glow hold (9 Dec, 12:35, run 6): `burning_rate` dropped from 1.4 to 0.9, so the fuel burns over
about five frames. Cells 1 to 3 run white-hot, yellow, orange, and cell 4 keeps an orange glow inside
the smoke before it cools to warm grey. The renders are in `work/vfx-flipbook/ember_burst_soft2/`, and
the sheet in `sheet3/` uses the v3 settings with `--tone-from 4`, so the four fire cells keep their
colour.

Still open: in the ring, the lit tops read light tan only in the mid cells.

Run 4's toon sheets (rejected) are in git history at 71b43cdb.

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
  1500 never empties it and coverage rises to the end (8 Dec, run 4). So a sheet that does not thin
  out fades with `--fade` in make_flipbook, which does not depend on the sim.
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

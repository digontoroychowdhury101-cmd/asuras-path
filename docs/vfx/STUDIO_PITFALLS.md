# Studio pitfalls for effects

Found in Development Play while building Skarn's Descending Thunder, 11 Dec 2026. Each item cost hours of
takes before it was isolated. Read this before building an effect from Beams and ParticleEmitters.

Kit textures under `rbxasset://textures/asuras/kit/` exist only in this PC's Studio and never ship: other machines
and players get an untextured strip, which renders as a flat quad. Code that uses them stays off mainline until the
textures are uploaded and their asset ids replace the paths (the Skarn redo waits on branch `styl-vfx/skarn-redo`).

## A camera-facing glow beam draws a lit rectangle

A `Beam` with `FaceCamera = true` and a soft disc texture (`glow_disc.png`) shows in Studio as a pale rectangle
with hard edges, with the disc inside it. The PNG's alpha is clean (zero at every edge), so the texture is not the
cause. On a night scene the rectangle reads as a flat slab or a column of light.

- Use a single `ParticleEmitter` particle for a glow instead. Drive it with `Size` and `Transparency` sequences.
  For a glow that changes every frame, emit one long-lived particle and set `Transparency` and `Size` to constant
  sequences each frame (`WyrmEffects.luau`: `ThunderCore`, `ThunderGatherGlow`).
- Still to convert: `GlowCore`, `GlowHalo` (Skarn's vanish) and `BreathJaw` (his breath) in `WyrmEffects.luau`.
  Check any other effect that puts `glow_disc` on a facing beam.

## A Beam wraps its texture every stud by default

`Beam.TextureMode` defaults to `Wrap` with `TextureLength = 1`, so an image repeats once per stud along the strip.
A glow becomes a flat band with hard ends, and an 11-stud scorch decal becomes a pale tiled square.
`WyrmEffects.strip()` now sets `Stretch` with length 1, so each image spans its strip once. Set `Wrap` explicitly
only on strips meant to scroll or tile, such as the crawling arcs and the swipe bands.

## How to find which layer draws an artefact

Record the same strike several times with one class of instance removed 50 ms after it fires: all particles,
then all beams, then all lights. Then remove single named beams. The take where the artefact vanishes names the
class, then the instance. Guessing from stills (lighting grid, near-plane clipping, smoke texture alpha) cost
six retakes before this method found the core glow in two.

## Flash and validity checks for a take

- Flash: mean linear Rec.709 luminance at 320x180 per frame. The worst rise within any 1/3 s must stay at or
  under 0.05, including from a camera standing beside the strike.
- Validity: count distinct frames with ffmpeg `mpdecimate` over the active span (second distinct frame to the
  last). At 25 or more a second the take is judgeable for look and motion. Log CPU and free RAM at the start and
  end.
- A long, dark, slow aftermath lowers the count even on a quiet machine, so a fight-camera count of 20–22 can be
  content as well as load. Read it next to the logged CPU.

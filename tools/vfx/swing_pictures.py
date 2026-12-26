"""Pictures of one blade stroke, laid as a strip along the path of the cut (BladeSmear.luau). Drawn by arithmetic, nothing borrowed.

    python tools/vfx/swing_pictures.py --out OUTDIR [--look SHEET.jpg]

A strip's left side is the blade's tip, its right side lies towards the hilt; its top is where the cut began, its bottom where the
blade is now. SWING_<A|B>_<1..4> is the body: torn from the top and from the hilt's side, further with each number.
SWING_<A|B>_HOT is the light: only the front third of the tip's side, broken. No strip has a closed outline or an even rim.
"""
import argparse
from pathlib import Path
import numpy as np
from PIL import Image

W, H = 192, 640


def noise(rng, along, across, octaves=4):
    """Smooth value noise 0..1, `along` and `across` cells over the picture."""
    out, total = np.zeros((H, W)), 0
    for o in range(octaves):
        a, c = along * 2 ** o, across * 2 ** o
        grid = rng.random((a + 2, c + 2))
        y, x = np.linspace(0, a, H), np.linspace(0, c, W)
        yi, xi = y.astype(int), x.astype(int); fy, fx = (y - yi)[:, None], (x - xi)[None]
        fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
        g = grid[yi][:, xi] * (1 - fy) * (1 - fx) + grid[yi + 1][:, xi] * fy * (1 - fx) + grid[yi][:, xi + 1] * (1 - fy) * fx + grid[yi + 1][:, xi + 1] * fy * fx
        out += g * .5 ** o; total += .5 ** o
    return out / total


def at(field, y, x):
    """field read at floating places, held at its edges"""
    y, x = np.clip(y, 0, H - 1.001), np.clip(x, 0, W - 1.001); yi, xi = y.astype(int), x.astype(int); fy, fx = y - yi, x - xi
    return field[yi, xi] * (1 - fy) * (1 - fx) + field[yi + 1, xi] * fy * (1 - fx) + field[yi, xi + 1] * (1 - fy) * fx + field[yi + 1, xi + 1] * fy * fx


def step(a, b, x):
    k = np.clip((x - a) / (b - a), 0, 1); return k * k * (3 - 2 * k)


def stroke(seed, peak, lean, air):
    """peak: where along it is broadest. lean: how far its threads run out of the path, so that no two lie side by side.
    air: how much more is torn out of it from the start."""
    rng = np.random.default_rng(seed)
    t, u = np.meshgrid(np.linspace(0, 1, H), np.linspace(0, 1, W), indexing="ij")
    wave = noise(rng, 5, 1, 3)
    outer = .05 + .07 * (wave - .5) + .1 * (1 - t) ** 2  # the tip's side is no clean curve either, and leaves the path at the back
    broad = np.where(t < peak, step(-.05, peak, t) ** 1.25, 1 - .82 * step(peak, 1.02, t)) * .88
    v = (u - outer) / np.maximum(broad, .02)  # 0 at the tip's side, 1 where the body ends
    flow = v + lean * (1 - t) ** 1.5 + .12 * (noise(rng, 4, 3, 2) - .5)
    fine = at(noise(rng, 3, 26, 3), t * H, flow * W * .5 + W * .2)
    coarse = at(noise(rng, 4, 7, 3), t * H, flow * W * .5 + W * .2)
    threads = .55 * fine + .45 * coarse
    bodies = []
    for s in (0, .34, .66, 1):
        need = .28 + air + .34 * np.clip(v, 0, 1) ** 1.3 + .42 * (1 - t) ** 1.6 + s * (.12 + .3 * (1 - t) + .16 * np.clip(v, 0, 1))
        a = step(need, need + .09, threads + .12) * step(-.02, .05, v) * step(1.04, .8, v)
        a *= step(0, .06, t) * step(1, .955, t + .03 * (coarse - .5))
        a = a * (.9 - .25 * s)
        shade = .42 + .58 * step(.35, .75, fine)  # darker and lighter threads
        bodies.append((shade, a))
    core = np.exp(-((v - .06 - .05 * (wave - .5)) / (.045 + .05 * t)) ** 2) * step(.52, .86, t) * step(1, .93, t)
    core *= step(.3, .52, coarse + .25 * t)
    veins = step(.6, .74, fine) * step(.62, .95, t) * step(.75, .1, v) * step(-.02, .04, v) * step(1, .93, t) * .5
    return bodies, np.clip(core + veins, 0, 1)


def picture(shade, alpha):
    c = (np.clip(shade, 0, 1) * 255).astype(np.uint8)
    return Image.fromarray(np.dstack([c, c, c, (np.clip(alpha, 0, 1) * 255).astype(np.uint8)]), "RGBA")


if __name__ == "__main__":
    p = argparse.ArgumentParser(); p.add_argument("--out", required=True); p.add_argument("--look"); o = p.parse_args()
    out = Path(o.out); out.mkdir(parents=True, exist_ok=True); shown = []
    for name, seed, peak, lean, air in (("A", 58, .74, .62, .1), ("B", 77, .6, -.35, 0)):
        bodies, hot = stroke(seed, peak, lean, air)
        pics = [picture(s, a) for s, a in bodies] + [picture(np.ones((H, W)), hot)]
        for n, im in zip(("1", "2", "3", "4", "HOT"), pics): im.save(out / f"SWING_{name}_{n}.png")
        shown += pics
    if o.look:
        sheet = Image.new("RGB", (len(shown) * (W + 6), H), (70, 78, 84))
        for i, im in enumerate(shown):
            tint = Image.merge("RGBA", [ch.point(lambda v, k=k: int(v * k)) for ch, k in zip(im.split()[:3], (1, .72, .42))] + [im.split()[3]])
            sheet.paste(tint, (i * (W + 6), 0), tint)
        sheet.save(o.look, quality=92)

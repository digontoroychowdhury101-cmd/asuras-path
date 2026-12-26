"""The light his beads send through Anselm's lake (ANSELM_FIGHT_CARD.md, H1): the flame of the lantern that went out. Drawn by arithmetic; its face starts from our own sleeping brother.

    python hunt_pictures.py --out OUTDIR [--look SHEET.jpg]

Every picture lies flat on the water, WIDE studs across and LONG along; its first row is the head. Nothing in it may be a disc, a ring or a lamp:
it is seen through water, from 40 studs, where its length shrinks to a seventh.
"""
import argparse
import json
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

W, H, WIDE, LONG = 512, 1024, 15., 28.
X, S = np.meshgrid(((np.arange(W) + .5) / W - .5) * WIDE, (np.arange(H) + .5) / H * LONG)  # studs beside his way, studs behind his head
FACES = Path(__file__).resolve().parents[2] / "work/drawn_pictures"
DEEP, PALE, WHITE = np.array([.30, .47, .45]), np.array([.72, .86, .80]), np.array([.97, 1., .95])  # drowned, seen through water, where it breaks the surface


def step(a, b, x):
    k = np.clip((x - a) / (b - a), 0, 1); return k * k * (3 - 2 * k)


def noise(seed, size, octaves=4, loss=.55, stretch=1., x=X, s=S):
    """smooth value noise 0..1; its lumps are `size` studs across and `stretch` times as long"""
    rng = np.random.default_rng(seed); out, total = np.zeros(np.shape(x)), 0
    for o in range(octaves):
        g = rng.random((64, 64)); out += loss ** o * map_coordinates(g, [np.asarray(s) / size / stretch * 2 ** o + 7.3, np.asarray(x) / size * 2 ** o + 31.7], order=3, mode="grid-wrap", prefilter=False); total += loss ** o
    out /= total; return np.clip((out - .5) * 1.9 + .5, 0, 1)


def finish(rgb, a, sides=True):
    """fades to nothing before every border; where nothing is seen the colour runs on, so that no dark rim appears"""
    a = np.clip(a, 0, 1) * step(0, .7, WIDE / 2 - np.abs(X))
    if sides: a = a * step(0, .25, S) * step(0, 1.5, LONG - S)
    a[:, [0, 1, -2, -1]] = 0
    if sides: a[[0, 1, -2, -1]] = 0
    return Image.fromarray((np.dstack([np.clip(rgb, 0, 1), a]) * 255 + .5).astype("u1"), "RGBA")


BEND = .55 * np.sin(S * .55 + .6) * step(.5, 6, S)  # nothing swims straight


def bed(seed, half=3., end=17.):
    """the water goes dark round it: only so a pale thing reads on the red lake and on the pale one"""
    r = np.abs(X - BEND) / (half * (.45 + .55 * step(0, 5, S)) * (1 - .45 * step(7, end, S))); r = r * (1 + .9 * (noise(seed, 2.6) - .5))
    a = .74 * (1 - step(.35, 1.25, r)) * step(0, 1.4, S) * (1 - step(end * .45, end, S + 3 * (noise(seed + 1, 1.7) - .5)))
    return finish(np.ones((H, W, 3)) * np.array([.012, .030, .034]), a)


def sea(x, s, size, repeat=0.):
    """real waves on the lake (vow_waves.jpg, CC0), seen from above: 0 a dark front, 1 its lit back. repeat: comes round again after so many studs"""
    p = gaussian_filter(np.asarray(Image.open(Path(__file__).parents[2] / "work/drawn_pictures/vow_waves.jpg"), float) / 255, 1.2); h, w = p.shape
    turned = lambda q, n: (n - 1) - np.abs(np.mod(q, 2 * (n - 1)) - (n - 1)); k = 2 * (h - 1) / repeat if repeat else 40 / size
    return map_coordinates(p, [turned(s * k + 60, h), turned(x * 40 / size + 480, w)], order=1)


AHEAD = 5.  # studs of this picture that lie before him: his light runs ahead of him through the water


LOW, MID, TOP = np.array([.45, .17, .05]), np.array([.98, .60, .24]), np.array([1., .93, .74])  # a lantern's flame that went into the lake: one gold for danger, the warnings' own (vow_pictures.GOLD)


def gold(k, full): return LOW * (1 - step(0, .45, k)) + MID * step(0, .45, k) * (1 - step(full, 1., k)) + TOP * step(full, 1., k)


def deep(seed, time, hot=.85, tail=10., wide=1.9, sway=1.9):
    """M: one soft core far down, bright towards its middle, dying unevenly; it leads, and what it leaves behind drags after it. The lake's waves bend and dim it, for they lie over it: a hard
    white line lies ON water. Only where it is brightest do a few crests catch it. time: the same light under the waves a moment later."""
    p = gaussian_filter(sea(X + .5 * time, S + .9 * time, 2.1), 3); gs, gx = np.gradient(gaussian_filter(p, 6), LONG / H, WIDE / W); s = S - AHEAD + .55 * gs; back = np.clip(s, 0, None)
    x = X - sway * np.sin(back * .48 + seed) * step(0, 7, back) + .75 * gx + 1.5 * (noise(seed + 1, 3.4, 3) - .5) * step(-2, 6, s)
    run = np.where(s < 0, np.exp(-(s / 2.1) ** 2), np.exp(-(back / tail) ** 1.25) * (.55 + .9 * noise(seed + 2, 2.4, 3, stretch=1.7))); half = wide * (.72 + .28 * step(-3, 1, s)) * (1 - .45 * step(3, 16, s)) * np.where(x > 0, 1.25, .85)
    halo = run * np.exp(-1.1 * np.abs(x / half) ** 1.7); core = np.where(s < 0, np.exp(-(s / 1.05) ** 2), np.exp(-(back / (.42 * tail)) ** 1.1)) * np.exp(-(x / (.36 * half)) ** 2)
    light = (.62 * halo + hot * core) * (.70 + .45 * p); crest = step(.80, .93, p) * step(.42, .8, light); k = np.clip(light, 0, 1.1)[..., None]
    rgb = gold(k, .45); rgb = rgb + (1 - rgb) * .8 * crest[..., None]
    return finish(rgb, 1 - np.exp(-1.9 * light - 1.2 * crest))


def lift():
    """the water over him: a low heavy swell lit from inside, one shoulder long and one short. It has no outline: its top thins out unevenly into the dark, and the lake's own waves run on
    across it. With a sharp edge and a bright rim it was a tent with a lid (26 Dec 16:07). Row 0 is its foot"""
    w, n = 512, 160; x = np.broadcast_to((np.arange(w) + .5) / w * 2 - 1, (n, w)); y = np.broadcast_to((np.arange(n)[:, None] + .5) / n, (n, w)); at = lambda seed, size, **k: noise(seed, size, x=x * 4.5, s=y * 2.4, **k)
    lean = x - .10 - .22 * y; line = .62 * np.exp(-np.abs(np.where(lean > 0, lean / .30, lean / .55)) ** 1.6) + .26 * np.exp(-((x + .48) / .20) ** 2) + .30 * (noise(203, .9, x=x * 4.5, s=0 * y) - .5) + .10 * (at(204, .35) - .5)
    body = step(-.10, .42, line - y + .22 * (at(205, .6) - .5)); wave = noise(209, .5, 3, stretch=.28, x=x * 4.5, s=y * 2.4)  # long level waves, for it is still the lake
    core = np.exp(-((lean / .34) ** 2 + ((y - .20) / .36) ** 2)); light = body * (.92 * core + .30 * np.exp(-(lean / .62) ** 2) * (1 - y)) * (.50 + .85 * wave); crest = step(.70, .86, wave) * step(.30, .62, light) * (1 - step(.30, .50, y)) * .8
    k = np.clip(light, 0, 1)[..., None]; rgb = gold(k, .5); rgb = rgb + (1 - rgb) * .7 * crest[..., None]
    a = np.clip(1 - np.exp(-2. * light - crest), 0, 1) * step(0, .30, y - .06 * at(211, .7)) * step(0, .30, 1 - np.abs(x)) * step(0, .12, 1 - y)
    a[[0, -1]] = 0; a[:, [0, -1]] = 0; return Image.fromarray((np.dstack([np.clip(rgb, 0, 1), a]) * 255 + .5).astype("u1"), "RGBA")


def sleeper():
    """out of the water for a moment: one of the six, eyes closed, made of the lake's own light; his crown runs out behind him, his chin into drops. Row 0 is his chin. Upright, 3.6 x 5.4 studs"""
    w, h = 256, 384; x = np.broadcast_to((np.arange(w) + .5) / w * 2 - 1, (h, w)); s = np.broadcast_to((np.arange(h)[:, None] + .5) / h, (h, w)); at = lambda seed, size, **k: noise(seed, size, x=x * 1.8, s=s * 5.4, **k)
    file, sent = FACES / "L4_FACE_C.png", FACES.parents[1] / "textures/index.json"  # the third brother: the only one whose whole face is there
    if not file.is_file(): file = sent.parent / json.loads(sent.read_text())["rbxassetid://L4_FACE_C"]
    p = np.asarray(Image.open(file).convert("RGBA"), float) / 255; fh, fw = p.shape[:2]; get = lambda f: map_coordinates(f, [(.24 + .74 * s) * fh, (x * 1.02 + .05 * (at(301, 1.) - .5) + 1) / 2 * fw], order=1, mode="constant")
    f = get(gaussian_filter(p[..., :3].max(-1) * p[..., 3], 1)); f = f / np.percentile(f, 97); veil = get(p[..., 3])
    drift = x + .25 * np.sin(s * 7 + .5) * step(.6, 1, s); run = step(.44, .72, noise(305, .30, 3, stretch=5, x=drift * 1.8, s=s * 5.4)); crown = np.exp(-(np.abs(drift) / .62) ** 2.4) * step(.55, .75, s) * (1 - step(.78, 1, s + .16 * (at(304, .5) - .5))); drops = np.exp(-(np.abs(x - .1) / .5) ** 2) * step(.02, .12, s) * (1 - step(.14, .30, s)) * step(.60, .78, noise(306, .22, 3, stretch=2, x=x * 1.8, s=s * 5.4))
    light = .95 * f * step(.10, .24, s) * (1 - step(.68, .9, s + .2 * (at(302, .6) - .5))) + .62 * run * crown + .7 * drops; glow = np.exp(-((x / .66) ** 2 + ((s - .45) / .36) ** 2)); light = light + .10 * glow
    k = np.clip(light, 0, 1)[..., None]; rgb = gold(k, .45)
    a = np.clip(1 - np.exp(-1.7 * light - .8 * veil * step(.10, .24, s) * (1 - step(.62, .8, s))), 0, .96) * step(0, .16, 1 - np.abs(x)) * step(0, .08, s) * step(0, .12, 1 - s); a[[0, -1]] = 0; a[:, [0, -1]] = 0; return Image.fromarray((np.dstack([np.clip(rgb, 0, 1), a]) * 255 + .5).astype("u1"), "RGBA")


PICTURES = {"HUNT_BED": lambda: bed(91), "HUNT_LIFT": lift, "HUNT_FACE": sleeper, **{f"HUNT_P_{t + 1}": (lambda t=t: deep(1011, t)) for t in (0, 1)}}  # P: an eel, long and thin and swaying

if __name__ == "__main__":
    ask = argparse.ArgumentParser(); ask.add_argument("--out", required=True); ask.add_argument("--look"); o = ask.parse_args(); out = Path(o.out); out.mkdir(parents=True, exist_ok=True)
    sheet = Image.new("RGB", (len(PICTURES) * 260, 1560)); waters = ((10, 18, 20), (74, 6, 9), (62, 96, 82))
    for i, (name, make) in enumerate(PICTURES.items()):
        p = make(); p.save(out / f"{name}.png"); small = p.resize((256, 256 * p.height // p.width), Image.LANCZOS)
        for j, c in enumerate(waters): sheet.paste(c, (i * 260, j * 520, i * 260 + 256, j * 520 + 516)); sheet.paste(small, (i * 260, j * 520), small)
    sheet.save(o.look or out / "board.jpg", quality=88)

"""Pictures of steel meeting steel in a perfect parry (HitLooks.meet). Drawn by arithmetic, nothing borrowed.

    python tools/vfx/parry_pictures.py --out OUTDIR [--look SHEET.jpg]

PARRY_FAN_R, PARRY_FAN_L   2 x 2 pictures, a thirtieth of a second each: one throw of sparks along the slide, and the white points where the
                           blades touch (the first two only). The slide runs UP the picture, the contact lies at CONTACT; most of it falls to
                           the right (R, a slide to the right on screen) or to the left (L).
PARRY_LAKE_1, PARRY_LAKE_2 the lake throwing the burst back: seen from above, top is away from the lens, the foot of the blow lies at FOOT.
Colour is the light's own, alpha how much of it there is: over nothing it is nothing. No ring, no straight ray, no two sparks alike.
"""
import argparse
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

CELL, SPAN = 512, 15.0            # one picture of the fan: pixels, studs
PX = CELL / SPAN
CONTACT, ACROSS = .30, .40        # where in the picture the blades touch, from below and from the side the sparks leave: they need the room
SLOPE = np.radians(30)            # how steep the slide stands while it is drawn: sparks fall, and down has to be somewhere
LAKE, WIDE, NEAR, FAR = 1024, 16.0, 15.0, 5.0  # the lake: pixels, studs across, towards the lens and away from it
FOOT = NEAR / (NEAR + FAR)
step = lambda a, b, v: (lambda k: k * k * (3 - 2 * k))(np.clip((v - a) / (b - a), 0, 1))

# up the picture is the slide, to its right is the side the sparks fall to; DX, DY are studs in the world from the contact, y up
S_ = np.array([np.cos(SLOPE), np.sin(SLOPE)]); R_ = np.array([S_[1], -S_[0]])
_r, _u = (np.arange(CELL) + .5) / PX - SPAN * ACROSS, SPAN * (1 - CONTACT) - (np.arange(CELL) + .5) / PX
RIGHT, UP = np.meshgrid(_r, _u); DX, DY = (UP * S_[k] + RIGHT * R_[k] for k in (0, 1)); DX, DY = DX.astype(np.float32), DY.astype(np.float32)


def field(seed, slope, n=512):
    """noise that tiles, rough by `slope`"""
    r = np.random.default_rng(seed); f = np.hypot(*np.meshgrid(np.fft.fftfreq(n), np.fft.fftfreq(n))); f[0, 0] = 1
    a = np.fft.ifft2(np.fft.fft2(r.normal(size=(n, n))) * f ** -slope * (f > 1.5 / n)).real
    return ((a - a.mean()) / a.std()).astype(np.float32)


BIG, FINE = [field(k, 1.9) for k in (1, 2, 3)], [field(k, 1.25) for k in (4, 5)]
look = lambda tex, x, y: map_coordinates(tex, np.mod(np.stack(np.broadcast_arrays(y, x)) * 64, 512), order=1, mode="grid-wrap")  # one tile is 8 units


def ramp(k, stops):
    c = np.array(stops[0][1], np.float32)
    for (a, x), (b, y) in zip(stops, stops[1:]): c = c + (np.array(y, np.float32) - np.array(x, np.float32)) * np.clip((k - a) / (b - a), 0, 1)
    return c


def steel(k):
    """a spark: yellow-white only at its birth, then orange, then a dull red thread. Pale gold all along made it straw"""
    k = np.clip(k, 0, 1)[..., None]; return ramp(k, [(0, (.55, .05, .008)), (.28, (1., .22, .025)), (.62, (1., .46, .08)), (.95, (1., .80, .42))]) * (.05 + 1.5 * k + 5.2 * k ** 3)


def throws(rng, plan):
    """sparks in strands: each strand its own way, reach and weight. plan: turn off the slide, spread between strands, strands, sparks in each,
    width of a strand, speed, life, thickness in studs, how the air holds them, born until"""
    out = []
    for turn, spread, strands, each, narrow, speed, life, thick, drag, late in plan:
        for _ in range(strands):
            n = max(1, int(each * rng.lognormal(-.35, 1.15))); veer = rng.normal(0, 7.5); own = SLOPE + np.radians(turn + spread * rng.normal()); far = speed * rng.uniform(.45, 1.15)
            a = own + np.radians(narrow * rng.uniform(.5, 1.6)) * rng.normal(0, 1, n); s = 1.75 * far * (.10 + .90 * rng.random(n) ** 1.05); b0 = rng.uniform(0, late)
            out.append(np.stack([b0 + rng.uniform(0, .02, n), np.cos(a) * s, np.sin(a) * s, life * (.3 + .9 * rng.random(n) ** 1.7), thick * np.exp(rng.normal(-.35, .75, n)).clip(.25, 3.2), .40 + .72 * rng.random(n) ** 1.5, np.full(n, 1.3 * drag), np.full(n, veer)], 1))
    return np.concatenate(out)


def fly(rng, S, dt=1 / 240, T=.30):
    """the road of every spark: air holds it, it falls, it bends its own way"""
    n, steps = len(S), int(T / dt); P = np.full((n, steps, 2), np.nan, np.float32); pos, vel = np.zeros((n, 2)), S[:, 1:3].copy(); phase = rng.uniform(0, 6.28, n); amp = rng.normal(0, 1, n) * np.where(rng.random(n) < .35, 150, 90)
    for i in range(steps):
        t = i * dt; live = ((t >= S[:, 0]) & (t < S[:, 0] + S[:, 3]))[:, None]; P[live[:, 0], i] = pos[live[:, 0]]; turn = amp * np.sin(np.clip(t - S[:, 0], 0, 9) * 19 + phase) + S[:, 7] * 10
        acc = np.stack([-vel[:, 1], vel[:, 0]], 1) * (turn * .10)[:, None] + np.array([0, -96.]); vel = np.where(live, (vel + acc * dt) * (1 - S[:, 6:7] * dt), vel); pos = np.where(live, pos + vel * dt, pos)
    return P


def splat(buf, x, y, w):
    """light at places finer than a pixel"""
    x, y = x - .5, y - .5; i, j = np.floor(x).astype(int), np.floor(y).astype(int); fx, fy = x - i, y - j
    for di, dj, k in ((0, 0, (1 - fx) * (1 - fy)), (1, 0, fx * (1 - fy)), (0, 1, (1 - fx) * fy), (1, 1, fx * fy)):
        a, b = i + di, j + dj; m = (a >= 0) & (a < CELL) & (b >= 0) & (b < CELL)
        for c in range(3): buf[..., c] += np.bincount(b[m] * CELL + a[m], w[m, c] * k[m], CELL * CELL).reshape(CELL, CELL)


def sparks(P, S, t, shut=.024, dt=1 / 240):
    """every spark as the line it draws while the picture is open: hot head, thin cold tail, no two of a length"""
    q = np.linspace(0, 1, 400); odd = np.modf(np.abs(S[:, 1]) * 7.13 + S[:, 3] * 91.7)[0]; long = shut * np.where(odd > .90, 2.3, .22 + 1.05 * odd); tt = t - (1 - q)[None] * long[:, None]; i = tt / dt
    lo = np.clip(np.floor(i).astype(int), 0, P.shape[1] - 2); f = (i - lo)[..., None]; r = np.arange(len(S))[:, None]; p = P[r, lo] * (1 - f) + P[r, lo + 1] * f; ok = np.isfinite(p[..., 0]) & (i >= 0) & (i < P.shape[1] - 1)
    age = np.clip((tt - S[:, 0:1]) / S[:, 3:4], 0, 1); k = S[:, 5:6] * (1 - age) ** 1.05 * (.30 + .70 * q[None]); wide = np.broadcast_to(S[:, 4:5] * PX * (.16 + .84 * q[None] ** 1.4), age.shape)
    length = np.linalg.norm(np.nan_to_num(np.diff(p, axis=1)), axis=-1).sum(1)[:, None] * PX; side = np.minimum.reduce([p @ R_ + SPAN * ACROSS, SPAN * (1 - ACROSS) - p @ R_, SPAN * (1 - CONTACT) - p @ S_, SPAN * CONTACT + p @ S_]); far = np.linalg.norm(np.nan_to_num(p), axis=-1) / (5. + 5. * np.modf(odd * 37.3)[0][:, None]); w = steel(k * step(.3, 1., np.nan_to_num(side) / (1.2 + 2. * odd[:, None])) * step(1.05, .70, far)) * (q ** 1.6)[None, :, None] * (np.maximum(length, 2) / 400 * np.minimum(wide, 9.))[..., None]
    x, y = (p @ R_ + SPAN * ACROSS) * PX, (SPAN * (1 - CONTACT) - p @ S_) * PX; out = np.zeros((CELL, CELL, 3), np.float32)
    for least, most, soft, gain in ((0, 1.3, .55, .62), (1.3, 2.8, .95, .55), (2.8, 99, 1.6, .50)):
        m = ok & (wide >= least) & (wide < most); buf = np.zeros_like(out)
        if m.any(): splat(buf, x[m], y[m], w[m]); out += gaussian_filter(buf, (soft, soft, 0)) * gain
    return out


def splinter(seed):
    """white points torn out of one place, no bigger than a fist, all of them the way the blade slides; frayed, and soft enough that no crumbs hang on them"""
    rng = np.random.default_rng(seed); u, v = UP, -RIGHT; q = np.hypot(u, v); th = np.arctan2(v, u) + .10 * np.sin(q * 1.1 + seed); out = step(.32, .12, np.hypot(u * .8, v * 1.2) / (1 + .5 * look(FINE[0], u * 1.4, v * 1.4 + seed)).clip(.5, 2))
    for n in range(10):
        a, long = (rng.normal(-.05, .30), rng.lognormal(0, .5)) if n < 7 else (rng.normal(-.1, .75), rng.uniform(.3, .6))
        far = q / min(long, LONGEST); d = np.abs((th - a + np.pi) % (2 * np.pi) - np.pi); wide = rng.uniform(.05, .13) * (1 - far).clip(0, 1) ** .8 * (1 + .5 * look(FINE[1], q * 1.1 + n * 7, d * 2 + n)).clip(.35, 1.7)
        out = np.maximum(out, step(1.25, .35, d * q / np.maximum(wide, 1e-4)) * (far < 1) * (1 - .7 * far))
    return gaussian_filter(out, 1.1)


LONGEST = 2.1                                              # studs: the longest white point
FANS = {"R": 71, "L": 23}
# One throw along the slide, few and heavy. Wide throws read as needles in all directions, many thin ones as straw, slow thick ones as round blobs (film three and six ways laid over it, 26 Dec)
THROWS = [(3, 12, 11, 8, 4, 250, .085, .029, 9, .004), (8, 13, 8, 14, 7, 82, .70, .095, 3.0, .04), (4, 13, 11, 24, 5, 170, .32, .039, 6.0, .06), (10, 16, 10, 12, 6, 135, .45, .073, 4.4, .05)]


def edges(im, wide=.075):
    """nothing reaches the side of its picture, and nowhere does it end in a line"""
    n = im.shape[0]; y, x = np.mgrid[:n, :n] / n; near = np.minimum.reduce([x, y, 1 - x, 1 - y]) + .16 * wide * look(BIG[0], x * 9, y * 9); return im * step(.012, wide, near)[..., None]


def store(light, top):
    """the light's own colour, and as alpha how much of it there is (1 is `top`)"""
    most = light.max(-1); c = light / np.maximum(most, 1e-5)[..., None]; a = np.clip(most / top, 0, 1)
    return Image.fromarray((np.dstack([np.clip(c, 0, 1) ** (1 / 2.2), a ** (1 / 1.6)]) * 255 + .5).astype(np.uint8), "RGBA")


TOP = 1.6
def fan(side):
    seed = FANS[side]; rng = lambda k: np.random.default_rng(seed * 17 + k); S = throws(rng(1), THROWS); P = fly(rng(2), S); sheet = Image.new("RGBA", (2 * CELL, 2 * CELL))
    for n in range(4):
        t = n / 30; E = sparks(P, S, t + .032); most = E.max(-1, keepdims=True); E *= 1.25 * (1 - np.exp(-most / 1.25)) / np.maximum(most, 1e-4) * np.array([1., .82, .55], np.float32)  # only the splinters are white
        if n < 2: E += splinter(seed)[..., None] * (3.4 if n == 0 else 2.) * np.array([1., .93, .78], np.float32)
        E += (gaussian_filter(E, (3, 3, 0)) * .16 + gaussian_filter(E, (12, 12, 0)) * .20 + gaussian_filter(E, (36, 36, 0)) * .16) * np.array([1., .74, .42], np.float32)
        sheet.paste(store(edges(E, .16), TOP), (n % 2 * CELL, n // 2 * CELL))
    if side == "L":  # the same way up, turned over: its sparks fall to the left
        for n in range(4): box = (n % 2 * CELL, n // 2 * CELL, n % 2 * CELL + CELL, n // 2 * CELL + CELL); sheet.paste(sheet.crop(box).transpose(Image.FLIP_LEFT_RIGHT), box)
    return sheet


def lake(seed, t, near, high=4.0, lens=(19., 6.5), rough=.12, steep=.34, reach=5.0):
    """which waves throw a burst `high` over the foot at the lens, and how strongly: long broken lights towards the player, scattered ones to the sides"""
    r = np.random.default_rng(seed); x = np.broadcast_to(((np.arange(LAKE) + .5) / LAKE - .5) * WIDE, (LAKE, LAKE)); z = np.broadcast_to(FAR - (np.arange(LAKE)[:, None] + .5) / LAKE * (NEAR + FAR), (LAKE, LAKE)); sx, sz = np.zeros((LAKE, LAKE)), np.zeros((LAKE, LAKE))
    for _ in range(64):
        k = 2 * np.pi / np.exp(r.uniform(np.log(.28), np.log(3.2))); a = r.normal(0, 1.0) + (np.pi if r.random() < .4 else 0); s = np.cos(k * (np.sin(a) * x + np.cos(a) * z) - np.sqrt(35 * k) * t + r.uniform(0, 6.28)) * r.uniform(.5, 1.4); sx += s * np.sin(a); sz += s * np.cos(a)
    sx, sz = sx / 5.6 * steep / .7, sz / 5.6 * steep / .7; n = lambda v: v / np.sqrt((v * v).sum(-1, keepdims=True)); P = np.stack([x, np.zeros_like(x), z], -1); d = np.array([0, high, 0]) - P; far = np.sqrt((d * d).sum(-1)); h = n(n(d) + n(np.array([0, lens[1], -lens[0]]) - P)); need = -h[..., 0] / h[..., 1], -h[..., 2] / h[..., 1]
    glint = np.exp(-((sx - need[0]) ** 2 + (sz - need[1]) ** 2) / (2 * rough ** 2)) * np.clip(1.3 - far / 24, 0, 1); Z = z + lens[0]
    h = .42 + .30 * look(BIG[1], x * .13 + seed, z * .20) + .46 * look(FINE[0], x * .28 + seed + t * 3, z * .62) + .34 * look(FINE[1], x * .8, z * 1.7 + t) + .40 * look(FINE[0], x * 2.1 + t * 5, z * 4.6 + seed)
    face = np.clip(h, .08, 1.7) ** 2.1 * (.55 + .45 * high / far) * (1 / (1 + (far / (reach * near * np.exp(.34 * look(BIG[0], x * .20 + seed, z * .20)))) ** 3.2) + .95 * np.exp(-((x - .5 * look(BIG[1], z * .5 + seed, x * .1)) / ((.55 + .062 * Z) * (.35 + .65 * near))) ** 2) * step(3.5, 9, Z) * step(1.5, -1, z))
    out = np.hypot(x / (3.6 + .16 * np.clip(-z, 0, 99)), np.where(z > 0, z / 2.6, -z / 8.5)) * (1 + .30 * look(BIG[2], x * .16 + seed, z * .16) + .16 * look(FINE[1], x * .5, z * .9 + seed)).clip(.4, 2); fall = np.exp(-1.5 * out ** 2.2)
    q = (2.7 * (.22 * glint + 2.15 * gaussian_filter(face, (1, 1))) * fall * (1 + .55 * look(FINE[1], x * .9 + t, z * 3.1 + seed)).clip(.1, 2.4))[..., None]; k = (q / (q + 1.15)) ** 1.5  # dark gold in its depth, bright only at its peaks: pale all over it was sand
    return store(edges(1.35 * k * (np.array([1., .36, .045], np.float32) * (1 - k) + np.array([1., .76, .34], np.float32) * k)), 1.0)


if __name__ == "__main__":
    p = argparse.ArgumentParser(); p.add_argument("--out", required=True); p.add_argument("--look"); o = p.parse_args(); out = Path(o.out); out.mkdir(parents=True, exist_ok=True)
    made = {f"PARRY_FAN_{s}": fan(s) for s in FANS}; made |= {f"PARRY_LAKE_{n + 1}": lake(9, t, near) for n, (t, near) in enumerate(((0., .98), (.12, .80)))}
    for name, im in made.items(): im.save(out / f"{name}.png")
    if o.look:
        sheet = Image.new("RGB", (512 * len(made), 512), (14, 30, 33))
        for n, im in enumerate(made.values()): im = im.resize((512, 512), Image.LANCZOS); sheet.paste(im, (512 * n, 0), im)
        sheet.save(o.look, quality=92)
    print("drawn", *made)

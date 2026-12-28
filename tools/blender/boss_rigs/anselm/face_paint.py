"""The face's own picture put together: python face_paint.py FACE.npz BASE.npz OUTDIR [PAINTED.png] -> Face_ColorMap.png, Face_NormalMap.png, Face_RoughnessMap.png, Face_MetalnessMap.png
BASE.npz: today's colours laid flat (flat_base). Without PAINTED the detail is drawn here (sharp); PAINTED is the same layout painted by hand. Either fades into today's colours at the piece's edge, so that no seam shows. Eye, lids, mouth and teeth are drawn here."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
sys.path[:0] = [str(Path(__file__).resolve().parent)]
from face import SIDE, TALL, STRIP, LIP
BAND, FAIR, PUPIL, SHADE, BROW = 1., .70, .85, .45, 1.      # how dark the shadow under his brow is, how much of the skin's red stays, how dark the pupil, how deep the eyeball lies in shadow, how white the brows are
noise = lambda rng, h, w, s: (lambda a: (a - a.mean()) / a.std())(nd.gaussian_filter(rng.normal(size=(h, w)), s, mode="wrap"))
ramp = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
mix = lambda a, b, k: a * (1 - k[..., None]) + np.asarray(b, float) * k[..., None]


def eye(n, rng):
    """seen from the front, the ball opened out: an old man's eye. White in the shade of the brow, a pale grey iris with a soft darker rim, a small pupil, so that one sees where he looks"""
    y, x = (np.mgrid[:n, :n] + .5) / n * 2 - 1; down = y - .07; r, a = np.hypot(x, down), np.arctan2(down, x); c = np.ones((n, n, 3)) * (142, 128, 116); c = mix(c, (112, 80, 70), ramp(r, .42, .85) * .85); v = np.abs(noise(rng, n, n, (9, 9))); c = mix(c, (150, 84, 74), np.clip(1 - v * 14, 0, 1) * ramp(r, .45, .85) * .35)
    k = nd.map_coordinates(noise(rng, 64, 720, (5, 1.1)), [np.clip(r / .30 * 60, 0, 63), (a + np.pi) / (2 * np.pi) * 719], order=1, mode="wrap"); iris = mix(np.ones((n, n, 3)) * (134, 138, 136), (190, 193, 186), np.clip(.45 + .28 * k, 0, 1) * ramp(r, .30, .14)); iris = mix(iris, (96, 98, 98), ramp(r, .21, .30) * .40); c = mix(c, iris, 1 - ramp(r, .275, .325)); c = mix(c, (34, 32, 31), (1 - ramp(r, .064, .100)) * PUPIL); c = mix(c, (226, 224, 216), (1 - ramp(np.hypot(x + .085, down - .06), .018, .040)) * .6); dark = np.maximum(ramp(y, .13, -.05), .8 * ramp(np.abs(x), .30, .62)) * SHADE; return mix(c * (1 - dark[..., None] * (.80, .88, .92)), (62, 40, 33), ramp(np.abs(x), .60, .74))      # the brow's shadow lies on the ball itself, deepest under the upper lid and in the corners


def lid(h, w, skin, rng, upper):
    """edge at the bottom of an upper lid, at the top of a lower one: heavy old skin, fine folds along it, no drawn line"""
    v = np.linspace(1, 0, h)[:, None] if upper else np.linspace(0, 1, h)[:, None]; f = noise(rng, h, w, (2.6, 40)); one = np.ones((h, w)); c = np.ones((h, w, 3)) * skin; c = mix(c, np.array(skin) * (.62, .52, .48), np.clip(.22 + .10 * f, 0, 1))
    if upper: return mix(mix(c, (104, 72, 58), (1 - ramp(v, .16, .42)) * one * .9 * BAND), (60, 40, 34), (1 - ramp(v, .02, .15)) * one * .85 * BAND)
    return mix(mix(c, (150, 98, 80), (1 - ramp(v, .05, .30)) * one * .6), (92, 58, 48), (1 - ramp(v, .0, .06)) * one * .6)


def flow(base, far, on, hair):
    """which way the hair runs at every pixel: along the strands and ridges that are there already, and where they say little, away from the brow, outward along the lip, down the beard"""
    y, x = np.mgrid[:TALL, :SIDE].astype(float); c = SIDE / 2; g = nd.gaussian_filter(base.mean(2), 1.5) / 255 + nd.gaussian_filter(np.where(on, far, 0), 2) * 6; gx, gy = nd.sobel(g, 1), nd.sobel(g, 0); w = nd.gaussian_filter(hair * on * 1., 3) > .8; J = [nd.gaussian_filter(a * w, 11) for a in (gx * gx, gy * gy, gx * gy)]
    t = .5 * np.arctan2(2 * J[2], J[0] - J[1]) + np.pi / 2; sure = np.hypot(J[0] - J[1], 2 * J[2]) / (J[0] + J[1] + 1e-4); own = np.where(y < 420, np.arctan2(y - 640, x - c), np.where((y < 900) & (np.abs(x - c) < 260), np.arctan2(120 + np.abs(x - c), (x - c) * 1.6 + 1e-3), np.arctan2(900., (c + 25 - x) * .9 * ramp(y, 800, 1500)))); brow = ramp(y, 395, 425) * ramp(y, 545, 520) * ramp(np.abs(x - c), 30, 55) * ramp(np.abs(x - c), 330, 290); own = np.where(brow > 0, np.arctan2(np.interp(np.abs(x - c), (40, 150, 240, 300), (-.42, -.30, .05, .45)), np.sign(x - c)), own); two = lambda a, k: (np.cos(2 * a) * k, np.sin(2 * a) * k); k = ramp(sure, .15, .6); a, b = two(t, k + 1e-3), two(own, .30 + 2.5 * ramp(y, 900, 960) * ramp(np.abs(x - c), 260, 210) + 6. * brow + 2.5 * ramp(y, 715, 745) * ramp(y, 900, 870) * ramp(np.abs(x - c), 230, 190)); v = np.arctan2(nd.gaussian_filter(a[1] + b[1], 6), nd.gaussian_filter(a[0] + b[0], 6)) / 2; return np.cos(v), np.sin(v)


def strands(vx, vy, seed, reach):
    """noise drawn out along the flow: single hairs (step 1.5 pixels both ways)"""
    out = seed.copy(); y0, x0 = np.mgrid[:TALL, :SIDE].astype("f4")
    for s in (1, -1):
        x, y, px, py = x0.copy(), y0.copy(), vx * s, vy * s
        for _ in range(reach):
            i, j = np.clip(y, 0, TALL - 1).astype(int), np.clip(x, 0, SIDE - 1).astype(int); a, b = vx[i, j], vy[i, j]; k = np.where(a * px + b * py < 0, -1, 1); px, py = a * k, b * k; x += 1.5 * px; y += 1.5 * py; out += nd.map_coordinates(seed, [y, x], order=1, mode="nearest")
    out = nd.gaussian_filter(out, .55); return (out - out.mean()) / out.std()


# wrinkles: points (sideways from his middle round the head, height), width, depth; drawn on both sides with small differences
FOLDS = [([(-.004, 2.222), (.05, 2.226), (.10, 2.218), (.145, 2.200)], .0080, .16), ([(-.004, 2.190), (.045, 2.196), (.095, 2.190), (.135, 2.174)], .0085, .24), ([(-.004, 2.160), (.035, 2.166), (.080, 2.160)], .0070, .12),
    ([(.016, 2.135), (.013, 2.105), (.019, 2.075)], .0055, 1.), ([(.030, 2.128), (.028, 2.108)], .0030, .6), ([(.172, 2.040), (.196, 2.036), (.214, 2.030)], .0040, .22),
    ([(.040, 2.030), (.062, 2.008), (.088, 1.992)], .0075, .35),
    ([(.050, 1.968), (.080, 1.945), (.108, 1.915), (.130, 1.880), (.140, 1.845)], .0110, .55), ([(.172, 1.925), (.176, 1.892), (.170, 1.862)], .0060, .22), ([(.030, 2.047), (.048, 2.050), (.070, 2.056)], .0060, .8), ([(.010, 2.060), (.022, 2.052)], .0028, .6), ([(.008, 2.048), (.020, 2.040)], .0024, .5)]


def band(far, x, y):
    """the deep shadow between his white brow and the slit of the eye, read off his concept picture (its pixels: s sideways from the middle of the nose, v down) -> how much, how low in it"""
    a = (SIDE / 2 - x) / 465.; s = np.abs(np.where(far > 0, far, .30) * np.sin(a)) * 204.8; v = 103.1 + y * .13213; top = np.interp(s, (4, 8, 13, 18, 23, 31, 36), (177., 175., 173.2, 171.4, 170.2, 169.2, 170.4)); low = np.interp(s, (4, 8, 13, 18, 23, 31, 36), (177.2, 177.6, 177.8, 176.9, 175.8, 174.4, 173.8)); k = ramp(v, top - .3, top + 1.3) * ramp(v, low + 1.6, low - .2) * ramp(s, 4., 13.) * ramp(s, 37, 32) * (np.abs(a) < 1.2); return k, np.clip((v - top) / np.maximum(low - top, .5), 0, 1), s, v


def shadow(skin, far, x, y):
    k, deep, s, v = band(far, x, y); skin = mix(skin, (146, 92, 68), np.exp(-((s - 9.5 - (v - 179) * .55) / 4.) ** 2) * ramp(v, 175, 178.5) * ramp(v, 187, 180) * .50); skin = mix(skin, (150, 90, 74), np.exp(-((s - 32) / 3.) ** 2 - ((v - 176.5) / 3.2) ** 2) * .45); skin = mix(skin, (214, 184, 166), np.exp(-((s - 21) / 7.) ** 2 - ((v - 181.5) / 2.2) ** 2) * .35)      # red-brown at the inner corner, warm at the outer one, a pale bag below
    return skin * (1 - (k * BAND * .93)[..., None]) + (np.array((104, 72, 57.)) + (np.array((62, 41, 35.)) - (104, 72, 57)) * (deep ** 1.4)[..., None]) * (k * BAND * .93)[..., None]


def sharp(base, far, on, rng):
    """today's soft colours with real detail: hairs along their flow, pores, spots, folds. No feature moves."""
    from scipy.interpolate import CubicSpline
    top = base.max(2); sat = (top - base.min(2)) / np.maximum(top, 1); lum = base.mean(2); y, x = np.mgrid[:TALL, :SIDE].astype(float); soft = np.stack([nd.gaussian_filter(base[..., k], 2.5) for k in range(3)], -1); hair = nd.gaussian_filter((ramp(sat, .30, .17) * ramp(lum, 105, 150)) * on, 2.5); lock = (np.abs(x - SIDE / 2) > 330) & (y > 440) & (y < 900); odd = lock & (nd.median_filter((hair > .5).astype("u1"), 41) > 0) & (hair < .6); fair = np.stack([nd.gaussian_filter(soft[..., k] * (hair > .6), 12) for k in range(3)], -1) / np.maximum(nd.gaussian_filter((hair > .6) * 1., 12), 1e-3)[..., None]; g = nd.gaussian_filter(odd * 1., 2.); soft = mix(soft, 0, g) + fair * g[..., None]; base = mix(base, 0, g) + fair * g[..., None]; hair = np.maximum(hair, g)      # brown dots in the white side locks
    c = np.abs(x - SIDE / 2); under = ramp(y, 528, 545) * ramp(y, 660, 630) * ramp(c, 55, 75) * ramp(c, 290, 270); hair = hair * (1 - under); good = (sat > .30) * on * 1.; fill = np.stack([nd.gaussian_filter(base[..., k] * good, 14) for k in range(3)], -1) / np.maximum(nd.gaussian_filter(good, 14), 1e-3)[..., None]; k = (under * nd.gaussian_filter(1 - good, 3))[..., None]; k = np.clip(k * 1.6, 0, 1); base = base * (1 - k) + fill * k; soft = soft * (1 - k) + fill * k      # the old picture's painted eye white is no hair and goes
    brow = ramp(y, 395, 425) * ramp(y, 545, 520) * ramp(c, 30, 55) * ramp(c, 330, 290); vx, vy = flow(base, far, on, hair > .5); fine = strands(vx, vy, rng.normal(size=(TALL, SIDE)).astype("f4"), 26); lock = strands(vx, vy, (noise(rng, TALL, SIDE, 3.2) * 1.).astype("f4"), 44); s = (.62 + .30 * brow) * fine + (.55 - .48 * brow) * lock
    edge = ramp(hair + (.20 + .26 * brow) * s * (hair > .04) * (hair < .97), .38, .62); h = soft * .93 * (1 + .07 * np.clip(s, -2.5, 2.5))[..., None]; h = mix(h, (134, 133, 135), np.clip(-.12 - .30 * s, 0, .50) * (1 - .55 * brow)); h = mix(h, (232, 232, 230), np.clip(.20 * s - .14, 0, .34)); shade = nd.gaussian_filter(np.where(on, far, 0), 3) - nd.gaussian_filter(np.where(on, far, 0), 26); h *= np.clip(1 + shade * 9, .72, 1.08)[..., None]
    skin = soft + (base - soft) * 1.25; warm = noise(rng, TALL, SIDE, 26); blot = noise(rng, TALL, SIDE, 9); pore = noise(rng, TALL, SIDE, 1.1); grain = noise(rng, TALL, SIDE, 2.4); skin = skin * (1 + .009 * np.clip(pore, -2, 2) + .008 * np.clip(grain, -2, 2) - .012 * np.clip(-pore - 1.3, 0, 1.5))[..., None]; skin = mix(skin, (176, 88, 72), np.clip(.05 * warm + .02 * blot, 0, .12)); skin = mix(skin, (150, 108, 84), np.clip(.05 * -warm + .02 * -blot, 0, .12)); age = nd.gaussian_filter((rng.random((TALL, SIDE)) < 5e-5) * 1., (3.4, 4.2)); skin = mix(skin, (124, 78, 56), np.clip(age * 55, 0, .07) * (y < 640))
    deep, lip_ = np.zeros((TALL, SIDE)), np.zeros((TALL, SIDE))
    for pts, wide, d in FOLDS:
        for side in (1, -1):
            p = np.array(pts) + rng.normal(0, .0016, (len(pts), 2)); q = CubicSpline(np.arange(len(p)), p)(np.linspace(0, len(p) - 1, 160)); taper = np.sin(np.linspace(.12, np.pi - .12, 160)) ** .6 if min(abs(p[:, 0])) > .008 else np.r_[np.ones(80), np.cos(np.linspace(0, np.pi / 2 - .1, 80)) ** .6]; one = np.zeros((TALL, SIDE)); px = SIDE / 2 - side * q[:, 0] * 1550; py = (2.415 - q[:, 1]) * 1550 + .8 * np.interp(np.linspace(0, 1, 160), np.linspace(0, 1, 12), rng.normal(size=12)); a, b = int(max(px.min() - 40, 0)), int(px.max() + 40); e, f = int(py.min() - 40), int(py.max() + 40); Y, X = np.mgrid[e:f, a:b]; D = np.hypot(X[..., None] - px, Y[..., None] - py); i = D.argmin(-1); m = D.min(-1); w = wide * 1550 * (.45 + .55 * taper[i]) * .62; box = np.s_[e:f, a:b]; under = Y > py[i]
            deep[box] = np.maximum(deep[box], np.exp(-(m / w) ** 2) * d * taper[i]); lip_[box] = np.maximum(lip_[box], np.exp(-((m - 2.1 * w) / (1.5 * w)) ** 2) * d * taper[i] * np.where(under, 1, .5))
    broad = nd.gaussian_filter(deep, 5); deep = nd.gaussian_filter(deep, .8) * np.clip(1 + .30 * grain + .25 * warm, .45, 1.2); skin = mix(skin, (104, 54, 42), np.clip(deep, 0, 1) * .36 + broad * .30); skin = mix(skin, (232, 178, 146), nd.gaussian_filter(lip_, 1.5) * .20); skin *= np.clip(1 + shade * 7, .70, 1.06)[..., None]; 
    pale = skin.mean(2, keepdims=True); skin = (pale + (skin - pale) * FAIR) * 1.12      # as fair as in his concept
    red = np.exp(-((c - 175) / 95) ** 2 - ((y - 690) / 85) ** 2) + .8 * np.exp(-(c / 46) ** 2 - ((y - 740) / 60) ** 2); skin = mix(skin, (190, 128, 108), red * .22)      # warm cheeks and nose
    dx = c / 465 * .29; low = y - (2.415 - LIP[0]) * 1550 - LIP[2] * 1550 * dx ** 2; near = ramp(dx, LIP[1] + .004, LIP[1] - .014); skin = mix(skin, (188, 138, 120), near * ramp(low, -2, -7) * ramp(low, -40, -32) * .75); skin = mix(skin, (176, 116, 98), near * ramp(low, 0, 5) * ramp(low, 30, 18) * .65); skin = mix(skin, (74, 38, 32), ramp(dx, LIP[1] + .006, .030) * np.exp(-(low / 5.) ** 2) * .85)      # a thin upper lip under the moustache, the line of the mouth strong in the middle and lost towards its corners
    k, _, a, v = band(far, x, y); under = np.interp(a, (8, 13, 18, 23, 31, 36), (174.6, 173.0, 171.2, 170.0, 169.0, 169.4)); over = np.interp(a, (8, 13, 18, 23, 28, 33, 36), (172.5, 167.5, 164., 161.5, 160.5, 161.8, 165.5)); white = ramp(v + .9 * np.clip(fine, -2, 2), over - .6, over + 1.8) * ramp(v, under + .5, under - .5) * ramp(a, 8, 12.5) * ramp(a, 38.5, 35.5) * (np.abs(x - SIDE / 2) < 400) * BROW      # his brows are white down to their lower edge, as in the concept
    h = mix(h, 0, white * .85) + np.array((211, 209, 206.)) * (np.clip(1 + .075 * fine, .82, 1.12) * white * .85)[..., None]; edge = np.maximum(edge, white)
    skin = shadow(skin, far, x, y); edge = edge * (1 - k * BAND)
    return skin * (1 - edge[..., None]) + h * edge[..., None]


if __name__ == "__main__":
    b, z, out = np.load(sys.argv[1]), np.load(sys.argv[2]), sys.argv[3]; globals().update({k: float(v) for k, v in (a.split("=") for a in sys.argv[4:] if "=" in a)}); sys.argv = [a for a in sys.argv if "=" not in a]; rng = np.random.default_rng(7); on = z["ids"] >= 0; base = z["col"].astype(float); inside = nd.distance_transform_edt(on); p = sharp(base, z["far"], on, rng)
    if len(sys.argv) > 4:
        p = np.asarray(Image.open(sys.argv[4]).convert("RGB").resize((SIDE, TALL), Image.LANCZOS), float);
    face = base * (1 - ramp(inside, 2, 18))[..., None] + p * ramp(inside, 2, 18)[..., None]
    empty = ~on | (face.sum(2) < 110); near = nd.distance_transform_edt(empty, return_distances=False, return_indices=True); face = face[near[0], near[1]]      # no empty place beside a painted one: the slivers round the eyes would show it as black specks
    im = np.ones((2048, 2048, 3)) * (120, 90, 78); im[:TALL, :SIDE] = face; eyes = [((np.hypot(np.arange(SIDE)[None] - x, np.arange(TALL)[:, None] - y) < 45) & on) for x, y in ((SIDE * .5 - 150, 625), (SIDE * .5 + 150, 625))]; skin = np.median(np.vstack([face[k] for k in eyes]), 0) * .90; put = lambda k, a: im.__setitem__(np.s_[STRIP[k][1]:STRIP[k][1] + STRIP[k][3], STRIP[k][0]:STRIP[k][0] + STRIP[k][2]], a)
    put("Eye", eye(600, rng)); put("UpperLid", lid(400, 600, skin, rng, True)); put("LowerLid", lid(300, 600, skin, rng, False)); h = np.linspace(0, 1, 240)[:, None] * np.ones((1, 600)); put("Mouth", mix(np.ones((240, 600, 3)) * (14, 5, 6), (104, 48, 44), ramp(h, .72, 1) * .8)); x = np.linspace(0, 1, 600)[None]; v = np.linspace(0, 1, 200)[:, None]; gap = np.abs((x * 9.6) % 1 - .5) * np.ones((200, 1)); put("Teeth", mix(np.ones((200, 600, 3)) * (172, 152, 118), (46, 28, 22), np.maximum(ramp(gap, .42, .5), ramp(v, .5, 1) * np.ones((1, 600))) * .85))
    v = noise(rng, 64, 600, (1.3, 60)); put("Hair", mix(np.ones((64, 600, 3)) * (206, 205, 203), (150, 149, 151), np.clip(.25 - .3 * v, 0, .8)))
    g = nd.gaussian_filter(im.mean(2), .8); tall = g - nd.gaussian_filter(g, 9); dx, dy = nd.sobel(tall, 1) / 8, nd.sobel(tall, 0) / 8; k = np.full((2048, 2048), .055); k[:, SIDE:] = .02; n = np.dstack([-dx * k, dy * k, np.ones_like(g)]); n /= np.linalg.norm(n, axis=2, keepdims=True); sat = (im.max(2) - im.min(2)) / np.maximum(im.max(2), 1); rough = .60 + .18 * (1 - ramp(sat, .1, .3)) - np.clip(tall / 60, -.12, .12)
    s = STRIP["Eye"]; rough[s[1]:s[1] + s[3], s[0]:s[0] + s[2]] = .12; s = STRIP["Mouth"]; rough[s[1]:STRIP["Teeth"][1] + 200, s[0]:s[0] + s[2]] = .38
    for name, a in (("Color", im), ("Normal", (n * .5 + .5) * 255), ("Roughness", rough * 255), ("Metalness", rough * 0)): Image.fromarray(np.clip(a, 0, 255).round().astype("u1")).save("%s/Face_%sMap.png" % (out, name))
    print("face picture written; lids' skin", skin.round())

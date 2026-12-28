"""Pictures of Anselm's warned blow: gold light broken on the water, over exactly the ground his blade will strike. The light is that of a real
evening on real water (vow_waves.jpg: StockSnap MOQERHONIC, CC0, evened out and grey); colour, shape and its torn end are ours.

    python vow_pictures.py --out OUTDIR [--look SHEET.jpg]

VOW_<arc>_WEB_1 and _2 are the light on the struck water, the same small waves a moment later, so that the water shivers as one gives way to the
other. Between the waves the lake's own dark water stays: with a glow laid under them it was lava (26 Dec). The top row is as far as the light runs, he stands near the middle of the bottom. Where the blow ends there is no line: the light ends there in torn tongues, about SPARE
studs past what is struck, so that whoever misjudges its edge is safe and not hit (Orchestrator, 26 Dec).
"""
import argparse
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates

REACH = {40: 12, 60: 12, 90: 10, 130: 17, 140: 14, 170: 14, 300: 11.5, 360: 18}  # studs a blow of this arc reaches in his first form (BossAttackCatalog, AnselmStrings): a wave is as long in every picture. 80, 120, 160 and 180 degrees take their neighbour's (VOW_LIKE in GroundWarning)
W, H = FAN = (1024, 576)
SPARE, ROUND = 1.5, 2  # studs: how far the light runs past the blow, and how far its picture does
RISE = 1.7  # studs from the light's end to its full strength. When it thinned out over the last three studs of the blow, two viewers took struck ground for safe
HALF, FAR, PAST, ROOM = 4, 43, 5.6, 8  # studs: a furrow of the split lake is twice HALF wide and about FAR long (AnselmStrings, SplitLake) and hurts HALF round its two ends as well (BossEncounterRules.segmentHit); the picture is PAST longer at each end and twice ROOM wide. It is straight: GroundWarning bends it
WAVE, FINE = 1.15, .55  # how long the swells are, and how long, of that, the waves on them that catch the light: long lit crests side by side were lava (26 Dec)
LIE = 28, 2  # of the photograph's points, how many go on a stud across his player's view and along it. At 15 and 6.2 the waves were right from the front alone: from his side they were straw standing on a mound (viewers, 26 Dec)
SEEN = .38  # light weaker than this is no light to a player in a fight
BODY = 3  # studs: a player is 4 wide with his arms, 2 without. Struck ground he fits into unlit reads as a safe place
ROOMY = 1.7  # studs: the widest dark place left in it


def step(a, b, x):
    k = np.clip((x - a) / (b - a), 0, 1); return k * k * (3 - 2 * k)


def noise(rng, cells, octaves=4):
    """smooth value noise 0..1, `cells` over the picture's width"""
    out, total = np.zeros((H, W)), 0
    for o in range(octaves):
        c = cells * 2 ** o; a = max(1, round(c * H / W))
        g = rng.random((a + 2, c + 2)); y, x = np.linspace(0, a, H), np.linspace(0, c, W)
        yi, xi = y.astype(int), x.astype(int); fy, fx = (y - yi)[:, None], (x - xi)[None]
        fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
        out += .5 ** o * (g[yi][:, xi] * (1 - fy) * (1 - fx) + g[yi + 1][:, xi] * fy * (1 - fx) + g[yi][:, xi + 1] * (1 - fy) * fx + g[yi + 1][:, xi + 1] * fy * fx)
        total += .5 ** o
    return out / total


def evening(x, z, back, size):
    """the photograph's light at a place on the ground (studs), laid out so that his player's lens, `back` studs from him, sees it as the camera did"""
    p = (np.asarray(Image.open(Path(__file__).parents[2] / "work/drawn_pictures/vow_waves.jpg"), float) / 255) ** 2 * 1.6; k = step(0, 1, np.linspace(0, 1, 64))
    p = np.hstack([np.maximum(p[:, :64] * k, p[:, -64:] * (1 - k)), p[:, 64:-64]]); h, w = p.shape  # its right side runs into its left
    far = back / np.maximum(back - z, 3); down = h * .16 + (far - 1) * back * LIE[1] / size; fold = np.floor(down / (h - 1))  # used up, it runs back, further along: where the waves met their own reflection there was an eye
    return map_coordinates(p, [(h - 1) - np.abs(np.mod(down, 2 * (h - 1)) - (h - 1)), w / 2 + x * far * LIE[0] / size + fold * w * .37], order=1, mode="grid-wrap")


def hem(rng, a, end):
    """how far the light runs at every angle, in studs: tongues of uneven length and width, dark water cut in between them. A cut is narrower than a
    player and ends near the blow's own reach, and no light runs on along the end far enough to be a line"""
    around, far, at = np.pi * end, np.full_like(a, end), -np.pi * end; s = (a + .9 / end * (noise(rng, 34, 3) - .5) * 2) * end
    while at < around:
        tongue, cut, deep = rng.uniform(1.6, 4.4), rng.uniform(1.0, 2.2), rng.uniform(.6, 1.6)
        far -= deep * np.clip(1 - np.abs(s - (at + tongue + cut / 2)) / (cut / 2 + .35), 0, 1) ** .7
        far -= rng.uniform(0, .7) * ((s >= at) & (s < at + tongue + cut)); at += tongue + cut
    return far - .4 * noise(rng, 60, 2) ** 2


def tongues(rng, x, z, reach):
    """0..1: where the light streams away from the place he comes down on. Uneven tongues that bend, begin and end each at its own distance; the waves in
    them stay the lake's. Threads laid along the way outwards were fur (26 Dec)"""
    r = np.hypot(x, z); a = np.arctan2(x, z) + .8 * (noise(rng, 4, 3) - .5) + 1.6 / np.maximum(r, 4) * (noise(rng, 15, 3) - .5) * 2; out, way, last = np.exp(-(r / 5.5) ** 2), rng.uniform(0, 1), 0
    while last < 2 * np.pi - .15:
        wide = rng.uniform(.9, 2.6); first, end = rng.choice((0, 0, 7, 12)), rng.uniform(.7, 1.3) * reach; off = (a - way - last - rng.uniform(-.5, .5) * r / reach + np.pi) % (2 * np.pi) - np.pi
        out = np.maximum(out, rng.uniform(.75, 1) * np.exp(-(off * r / (wide + .05 * r)) ** 2) * step(first - 3, first + 3, r + .1) * (1 - step(end - 7, end, r))); last += (wide + 1.4) * rng.uniform(1.9, 3.1) / (.62 * reach)
    return out


def lights(arc, seed, reach):
    """his gold light on the ground of a blow round him: over all of it, heavier where the blade comes from"""
    rng = np.random.default_rng(seed); ring = arc >= 360; edge = reach + ROUND
    x, z = np.meshgrid(np.linspace(-edge, edge, W), np.linspace(edge, edge - 2 * edge * H / W, H)); r, a, half = np.hypot(x, z), np.arctan2(x, z), np.radians(arc / 2)
    end = hem(rng, a, reach + SPARE); off = half - np.abs(a)
    side = np.full_like(r, 99.) if ring else np.where(off < np.pi / 2, r * np.sin(np.clip(off, -np.pi / 2, np.pi / 2)), r)  # studs inside the blow's own side
    deep = np.minimum(end - r, side + SPARE - bites(rng, r, reach, 1.3)) if ring else np.minimum(np.minimum(end - r, side + SPARE - bites(rng, r, reach, 1.3)), r - .5)
    struck = (r > 3.5) & (r < reach) & (side > 0)  # he himself stands on the first 3.5 studs
    return fill(rng, x, z, deep, np.zeros_like(r) if ring else np.clip(a / half, -1, 1), 46 if ring else 30, struck, r < reach + SPARE, tongues(rng, x, z, reach) if ring else None)


def frays(rng, x, z):
    """0..1: how much sooner than its neighbour each wave's light ends. Cut off all at one distance the light had straight sides, a carpet laid on the lake (26 Dec)"""
    long, thin = 4., .45  # studs: a wave's light is long across his player's view and thin along it
    g = rng.random((int(np.ptp(z) / thin) + 3, int(np.ptp(x) / long) + 3))
    return map_coordinates(g, [(z - z.min()) / thin + .8 * (noise(rng, 9, 2) - .5), (x - x.min()) / long + .5], order=1, mode="nearest")


def fill(rng, x, z, deep, side, back, struck, may, flow=None, least=0):
    """the light on the struck water, twice, the second a moment later. deep: studs inside the torn end; there is no line where it
    ends, only the strong crests are still lit there. side: -1 where the blade comes from. flow: where the light streams outwards, for a blow that comes down
    from above. least: how strongly the waves are lit everywhere, 0 to 1. Wherever a body finds dark room on the `struck` ground a faint crest more is lit. Also the widest gap, in studs"""
    stud, soft = 1 / (x[0, 1] - x[0, 0]), 1.3 * (noise(rng, 9, 3) - .5); weak = 1 - step(-.6, RISE, np.minimum(deep, 9.) + soft); broad = .7 + .9 * step(.3, .7, noise(rng, 5, 2)); sheets, worst = [], 0
    away = flow is None; flow = 1 - .8 * step(-1, .9, side) if away else flow; far = np.maximum(np.hypot(x, z), 1)
    ends = frays(rng, x, z)
    for time in (0, 1):  # a moment later the waves have come a little nearer; under a leap they have run outwards from where he comes down
        go = (.2, .35) if away else (-.8 * x / far, -.8 * z / far); X, Z = x + time * (go[0] + .7 * (noise(rng, 24, 2) - .5)), z + time * (go[1] + .7 * (noise(rng, 24, 2) - .5))
        swell, fine = (np.clip(p / np.percentile(p, 97), 0, 1.3) for p in (evening(X, Z, back, WAVE), evening(X + 9, Z + 9, back, WAVE * FINE)))
        crowd = np.clip(gaussian_filter(swell, .35 * stud) / swell.mean(), .25, 1.7); edge = step(-.2, .35, deep - 1.2 * ends) * may; even = np.clip(.60 * fine / (gaussian_filter(fine, .9 * stud) + .06), 0, 1)  # the same waves, as strong everywhere
        n = max(1, W // 512); lift = np.zeros(fine[::n, ::n].shape) + (least[::n, ::n] if np.ndim(least) else least); whole = lambda m: map_coordinates(m, np.mgrid[:fine.shape[0], :fine.shape[1]] / n, order=1, mode="nearest"); xs, zs = x[::n, ::n], z[::n, ::n]; last = 9.
        def lit(up): return np.clip(np.maximum(fine ** 1.1 * (.55 + .6 * flow) * crowd * broad - .35 * weak * (1 - up), up * even), 0, 1.1) * edge
        for _ in range(40):  # where a body finds dark room, the waves that are there anyway catch more light
            k = np.clip(lit(whole(lift)), 0, 1); dark = 2 * n * distance_transform_edt(gaussian_filter(k, .10 * stud)[::n, ::n] < SEEN) * struck[::n, ::n] / stud; last = dark.max()
            if last < ROOMY: break
            while dark.max() >= ROOMY:
                v, h = np.unravel_index(dark.argmax(), dark.shape); near = np.hypot(xs - xs[v, h], zs - zs[v, h]); dark[near < 2.2] = 0; lift = np.maximum(lift, np.minimum(lift[v, h] + .35, 1) * np.exp(-(near / 1.9) ** 4))
        sheets.append(k); worst = max(worst, last)
    return sheets, worst


def bites(rng, at, length, deep):
    """how far dark water cuts into a side at every place `at` along it: uneven, none as wide as a player"""
    out, p = np.zeros_like(at), rng.uniform(0, 2)
    while p < length:
        tongue, cut = rng.uniform(1.6, 5.), rng.uniform(1.0, 2.2)
        out = np.maximum(out, deep * rng.uniform(.4, 1.) * np.clip(1 - np.abs(at - (p + tongue + cut / 2)) / (cut / 2 + .35), 0, 1) ** .7); p += tongue + cut
    return out


def around(x, z):
    """studs from a furrow's middle line, round its two ends as well"""
    return np.hypot(x, np.maximum(np.maximum(-z, z - FAR), 0))


def furrow(seed):
    """a furrow of the split lake, `FAR` studs long and twice `HALF` wide: the same light"""
    rng = np.random.default_rng(seed); x, z = np.meshgrid(np.linspace(-ROOM, ROOM, W), np.linspace(FAR + PAST, -PAST, H))
    r, wind = around(x, z), 1.6 * (noise(rng, 6, 3) - .5)
    ends = [HALF + SPARE - bites(rng, z + PAST + wind, FAR + 2 * PAST, 1.3) - .4 * noise(rng, 12, 2) ** 2 for _ in "lr"]
    return fill(rng, x, z, np.where(x < 0, *ends) - r, np.clip(x / HALF, -1, 1), 75, r < HALF, r < HALF + SPARE, least=.9 * (1 - step(1, 8, z)))  # its near end lay in thin lines and was called safe (a viewer, 26 Dec)


SEED = {40: 500, 60: 600, 90: 900, 130: 500, 140: 600, 170: 900, 300: 700, 360: 800, "FURROW": 902}  # of 62 throws the one with the smallest dark gaps and the shortest line of light along its end (tools/test_vow_pictures.py)


def drawn(arc):
    global W, H
    if arc == "FURROW":
        whole = W; W, H = whole // 4, whole
        try: return furrow(SEED.get("FURROW", 421))
        finally: W = whole
    H = W if arc > 180 else W * FAN[1] // FAN[0]  # a blow that reaches behind him: square
    return lights(arc, SEED.get(arc, 400) + arc, REACH[arc])


GOLD = [(0, (.27, .029, .002)), (.35, (.58, .106, .0095)), (.7, (1., .40, .061)), (1., (1., .755, .30))]  # an evening sun's, from the foot of a wave to its crest; deeper than the parry's, which is nearly white


def cover(light): return np.clip(1.6 * light ** 2, 0, 1)  # how much of the water a wave's light hides: only the crests do, or it was a rug


def picture(light):
    """the light in its own colours"""
    alpha = cover(light); alpha[[0, 1, -2, -1]] = 0; alpha[:, [0, 1, -2, -1]] = 0  # a strip's picture repeats: what touches its border comes back as a hairline on the other side
    c = [np.interp(light, [k for k, _ in GOLD], [tone[i] for _, tone in GOLD]) ** (1 / 2.2) for i in range(3)]
    return Image.fromarray((np.dstack([*c, np.clip(alpha, 0, 1)]) * 255 + .5).astype(np.uint8), "RGBA")


if __name__ == "__main__":
    p = argparse.ArgumentParser(); p.add_argument("--out", required=True); p.add_argument("--look"); p.add_argument("--arcs", default=",".join(map(str, [*REACH, "FURROW"]))); o = p.parse_args()
    out = Path(o.out); out.mkdir(parents=True, exist_ok=True); shown, worst = [], 0
    for arc in o.arcs.split(","):
        arc = int(arc) if arc.isdigit() else arc; sheets, gap = drawn(arc); print(f"{arc}: widest dark gap {gap:.1f} studs"); worst = max(worst, gap)
        for n, light in enumerate(sheets, 1): b = picture(light); b.save(out / f"VOW_{arc}_WEB_{n}.png"); shown.append(b)
    sheet = Image.new("RGB", (W, sum(im.height + 6 for im in shown)), (9, 20, 24)); y = 0
    for im in shown: sheet.paste(im, (0, y), im); y += im.height + 6
    sheet.save(o.look or out / "board.jpg", quality=92)
    if worst > BODY: raise SystemExit("a player fits into a dark gap: it reads as a safe place")

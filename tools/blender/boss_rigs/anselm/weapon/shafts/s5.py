"""Mended wood: a younger blade half scarfed onto the old butt half, wire over the joint, a second crack filled with dull gold"""
from contextlib import contextmanager
from copy import copy
import numpy as np
NAME = "5 mended wood"
TAU = 2 * np.pi
A = np.array
# at, half length, how far out, tone, wear of each monk's collar; the seventh seat is bare wood
SEATS = {1: (.30, .60, 1.235, 2.27, 2.59, 2.985, 3.195), 2: (.20, .55, 1.235, 2.235, 2.44, 2.64, 2.835)}
MONKS = ((.066, .013, (.31, .225, .14), .95), (.048, .004, (.31, .19, .125), 1.0), (.060, .004, (.29, .23, .16), .85), (.050, .004, (.34, .25, .16), 1.3), (.070, .004, (.27, .19, .125), 1.0), (.058, .004, (.28, .20, .12), .7))
SCARF, SLANT, FACE = 1.56, .175, .9 + np.pi / 2                # middle of the joint, half its length, turned so that it slants across the near side
# form 2: where each collar tore (angle), how wide, how much wider at the blade side, how far the lips bent along the shaft
TORN = ((1.25, .10, .16, .010), (.35, .20, -.10, -.016), (1.0, .07, .05, .022), (.95, .75, .30, .008), (1.65, .12, -.22, -.014), (.75, .16, .24, .016))


def wrap(a): return (a + np.pi) % TAU - np.pi
def step(d, soft): return np.clip(d / soft + .5, 0, 1)         # 0..1 across an edge `soft` wide


@contextmanager
def part(k, s0, s1):
    """only this stretch of the shaft, to save time; written back at the end. Yields it and its columns"""
    i, j = max(int((s0 - k.a) / k.L * k.s.shape[1]), 0), int((s1 - k.a) / k.L * k.s.shape[1]); v = copy(k); v.s = k.s[:, i:j]; names = "color", "height", "rough", "metal", "ao"
    for n in names: setattr(v, n, getattr(k, n)[:, i:j])
    yield v, np.s_[:, i:j]
    for n in names: getattr(k, n)[:, i:j] = getattr(v, n)


def wander(k, every):
    """a line that strays along the shaft, bent at knots this far apart"""
    n = int(k.L / every) + 2; return np.interp(k.s, np.sort(k.a + (np.arange(n) + k.rng.uniform(0, .8, n)) * every), k.rng.standard_normal(n))


def blur(k, p, along, around):
    H, W = p.shape; L, r = W * k.L / 4096, k.round; fx, fy = np.fft.rfftfreq(W) * along * W / L, np.fft.fftfreq(H) * around * H / r
    return np.fft.irfft2(np.fft.rfft2(p) * np.exp(-20 * (fx[None] ** 2 + fy[:, None] ** 2)), s=p.shape)


def wood(k, pith, tilt, year, knots):
    """growth rings of a real stave cut out of a log beside its heart, so the figure turns from arches to lines round the shaft. Returns dark late wood 0..1"""
    x, y = k.rs * np.cos(k.ang), k.rs * np.sin(k.ang); smooth = np.interp(k.s, np.linspace(k.a, k.b, 200), np.convolve(k.rng.standard_normal(212), np.hanning(13) / 2.4, "valid"))
    r = np.hypot(x - pith[0] - tilt[0] * k.s - .006 * smooth, y - pith[1] - tilt[1] * k.s + .004 * smooth) / year + .30 * k.noise(.22, .03)
    for s, a, size in knots: r = r + 2.6 * np.exp(-((k.s - s) / (2.6 * size)) ** 2 - (wrap(k.ang - a) * k.rs / size) ** 2)
    r = r + .4 * np.sin(1.7 * r); f = r % 1                    # years of different width
    return f ** 2.5 * step(1 - f, .12)


def shavings(k, n, long, wide):
    """scallops of a drawknife: every cut is a shallow trough, ridges stand where two meet"""
    H, W = k.height.shape; h = np.full((H, W), 9.); px = k.L / W
    for s, a, l, w in zip(k.rng.uniform(k.a, k.b, n), k.rng.uniform(0, TAU, n), long * k.rng.uniform(.6, 1.5, n), wide * k.rng.uniform(.7, 1.3, n)):
        i, j = max(int((s - 2.2 * l - k.a) / px), 0), int((s + 2.2 * l - k.a) / px); d = ((k.s[:, i:j] - s) / l) ** 2 + (wrap(k.ang - a) * k.rs / w) ** 2; h[:, i:j] = np.minimum(h[:, i:j], d)
    return np.minimum(h, 2.5) / 2.5


def crack(k, open_, deep, s0, s1, a0, a1, wide, jag=.05):
    """a split along the grain, added to the pictures open_ and deep (0..1 each)"""
    s0, s1 = max(s0, k.lo - .06), min(s1, k.hi + .06)
    with part(k, s0, s1) as (v, w):
        t = np.clip((v.s - s0) / (s1 - s0), 0, 1); path = a0 + (a1 - a0) * t + jag * wander(v, .07) + .35 * jag * wander(v, .011); half = wide * (1.35 if k.ph == 2 and jag > .04 else 1) * np.sin(np.pi * t) ** .7 * (.75 + .3 * wander(v, .02)).clip(.2, 1.5); d = np.abs(wrap(v.ang - path)) * v.rs
        open_[w] = np.maximum(open_[w], step(half - d, .0012) * (half > .0002)); deep[w] = np.maximum(deep[w], np.clip(1 - d / np.maximum(half, 1e-4), 0, 1) * np.clip(half / .006, 0, 1))


def pattern(n, x, h, a):
    """relief 0..1 of collar n between its rims; x along, h half length, a angle"""
    f = lambda c, off=0.: (a * c / TAU + off) % 1 - .5; c = lambda q: q * TAU * .083
    if n == 0: return np.sqrt(np.clip(1 - (2 * f(15, x / .060)) ** 2, 0, 1))                                                     # leaning lobes
    if n == 1: return np.max([np.sqrt(np.clip(1 - (((x - o) / .0135) ** 2 + (c(f(13, q)) / 13 / .0150) ** 2), 0, 1)) for o, q in ((-.0155, 0), (.0155, .5))], 0)   # two rows of round studs
    if n == 2:                                                                                                                     # a net, a small stud in each mesh
        p, q = f(8, x / .062), f(8, -x / .062); net = np.maximum(np.abs(p), np.abs(q)) * 2; return np.maximum(step(net - .74, .14), .7 * np.clip(1 - np.hypot(p, q) / .17, 0, 1) ** .5)
    if n == 3: return np.max([np.sqrt(np.clip(1 - ((x - o) / w) ** 2, 0, 1)) for o, w in ((-.027, .0075), (-.008, .0105), (.013, .0095), (.029, .0055))], 0)   # turned ribs
    if n == 4:                                                                                                                     # three rows of petals, tips to the blade
        out = 0 * (x + a)
        for r, o in enumerate((-.022, .010, .042)):
            v = np.abs(f(9, r / 2)) * 2; tip = o - .036 * np.sqrt(np.clip(1 - v ** 2.2, 0, 1)); on = step(x - tip, .002); out = out * (1 - on) + on * np.clip(1 - .75 * (x - tip) / .05 - .25 * np.exp(-(v / .10) ** 2), .15, 1)
        return out
    v = np.abs(c(f(9))) / 9; top = -.034 + .034 * (v / .021) ** 1.5; inside = np.minimum(np.minimum(.0205 - v, x - top), .040 - x)                       # an arcade of pointed arches, a slim figure in each
    return np.maximum(1 - step(inside - .002, .006), .75 * np.clip(1 - np.hypot(v / .0075, (x - .010) / .026) ** 2, 0, 1) ** .5)


def make(k):
    two = k.ph == 2; at = SEATS[k.ph]; nb = k.noise(.16, .05); mid = k.noise(.05, .012); fibre = k.noise(.05, .0016); fine = k.noise(.012, .0014); dents = k.noise(.018, .018)
    # ---- wood: S is the slanting joint. Blade side is the younger stave, butt side the old one
    S = SCARF + SLANT * np.cos(k.ang - FACE) + .0012 * k.noise(.1, .02); old = step(k.s - S, .0015)
    late = wood(k, (.13, -.10), (.055, .02), .0125, ((.83, 1.7, .010), (1.42, -1.2, .012))) * (1 - old) + wood(k, (-.05, .17), (-.035, .05), .0085, ((2.44 if not two else 2.02, .1, .013), (2.80, 3.6, .011))) * old
    shave = shavings(k, 460, .070, .024); shave = blur(k, shave, .004, .0025); ridge = np.clip((shave - .24) * 3.2, 0, 1) * np.clip(.75 + .35 * fibre, .1, 1.1)
    pores = np.clip(fibre + .6 * fine - 1.0 - 1.2 * late, 0, 1) * (.5 + .5 * old)
    hands = np.exp(-((k.s - .92) / .20) ** 4) + np.exp(-((k.s - 1.95) / .20) ** 4)                                              # where he holds it: dark, close and shiny
    young, aged = A([.270, .160, .092]), A([.142, .078, .044]); tone = young + (aged - young) * old[..., None]
    k.color = tone * (1.12 - (.50 + .12 * old) * late + .10 * nb + .09 * mid + .07 * fibre)[..., None]; k.color = k.color * (1 - .22 * hands * (1 - .4 * old))[..., None]
    rub = ridge * np.clip(.55 + .5 * nb, 0, 1) ; k.paint(.80 * rub, k.color * 1.0 + A([.125, .080, .048])); k.paint(.75 * pores, A([.030, .021, .016]))
    k.rough = np.clip(.60 + .08 * old - .26 * hands - .10 * rub + .08 * late + .05 * mid + .10 * pores, .25, 1)
    k.height = k.height + .0062 * shave * (1 - .40 * old) * (1 - .55 * hands) - .00030 * late * (1 - .3 * old) - .00032 * pores + .00010 * fibre
    nicks = np.clip(k.noise(.007, .012) - 2.6, 0, 1) * (.4 + .6 * old); k.height -= .0016 * nicks; k.paint(nicks, A([.05, .034, .025]))
    for s in (.700, .712, 1.128, 1.142): q = np.exp(-((k.s - s - .0004 * mid) / .0015) ** 2) * np.clip(1 + .4 * nb, 0, 1); k.paint(.85 * q, A([.035, .024, .018]), .8); k.height -= .0013 * q   # scored by hand: here the grip begins and ends
    # ---- a let-in patch in the grip, boat shaped: other grain, a fine glue line, two pegs
    with part(k, .78, 1.08) as (v, w):
        ds, da = v.s - .93, wrap(v.ang - 1.05) * v.rs; rim = .0205 * (1 - np.abs(ds / .125) ** 1.7) - np.abs(da - .0015); glue = np.exp(-(rim / .0009) ** 2) * np.clip(.65 + .4 * mid[w], .15, 1)
        v.paint(step(rim, .0012), A([.265, .140, .078]) * (1 + .15 * np.sin((da + .16 * ds) / .0010 + 2 * nb[w]) + .10 * fibre[w])[..., None], .40); v.paint(glue, A([.030, .020, .015]), .8, None, .6); v.height -= .0009 * glue
        for o in (-.052, .052): peg = step(.0062 - np.hypot(ds - o, da), .001); v.paint(peg, A([.085, .054, .037]), .5); v.height += .0008 * peg
    # ---- dry checks in the old stave: short, on every side, none alike
    dry, _ = np.zeros_like(k.height), np.zeros_like(k.height)
    for s, a, l, o in zip(k.rng.uniform(1.78, k.hi, 26), k.rng.uniform(0, TAU, 26), k.rng.uniform(.03, .15, 26), k.rng.uniform(-.09, .09, 26)): crack(k, dry, _, s, s + l, a, a + o, .0006 + .014 * l, .025)
    dry *= old; k.paint(.6 * np.clip(blur(k, dry, .010, .003) * 2, 0, 1) * (1 - dry), A([.235, .150, .092])); k.paint(dry, A([.026, .015, .011]), .9, None, .3); k.height -= .0016 * blur(k, dry, .002, .002)
    # ---- the joint: a fine open line, its edges eased and rubbed pale
    gap = np.abs(k.s - S) / np.hypot(1, SLANT * np.sin(k.ang - FACE) / k.rs); k.paint(.55 * np.exp(-(gap / .006) ** 2), A([.27, .19, .125])); line = np.exp(-(gap / .0019) ** 2); k.paint(line, A([.015, .011, .009]), .9, None, .35); k.height -= .0022 * line
    # ---- the second crack, closed with dull gold
    g0, g1 = (1.80, 2.50) if not two else (1.80, 2.40); gold, _ = np.zeros_like(k.height), np.zeros_like(k.height)
    for c in ((g0, g1, 1.45, .55, .0034), (g0 + .16, g0 + .33, 1.22, 1.72, .0018), (g0 + .36, g1 - .06, 1.0, .35, .0016)): crack(k, gold, _, *c, .035)
    k.paint(blur(k, gold, .006, .006) * 1.2, k.color * .45); k.height += .0011 * gold; k.paint(gold, A([.56, .41, .19]) * (1 + .12 * mid)[..., None], .38 + .06 * fine, 1.)
    # ---- the seventh seat: cut down to bare pale wood, two turned grooves, no collar
    x = k.s - at[6]; cut = step(.062 - np.abs(x), .002); k.paint(cut, A([.50, .385, .26]) * (1.06 - .34 * late + .07 * fibre + .09 * nb + .05 * mid)[..., None], .74, 0., 1.); lathe = k.noise(.0022, .25); k.color *= (1 + .018 * cut * lathe)[..., None]; k.height = k.height * (1 - .8 * cut) - .0036 * cut + .00004 * cut * lathe
    for o in (-.030, .030): q = np.clip(1.25 - np.abs(x - o) / .0042, 0, 1); k.paint(.92 * q, A([.10, .066, .044]), .8, None, .5); k.height -= .0024 * q
    k.paint(np.clip(1.4 - np.abs(np.abs(x) - .0625) / .0026, 0, 1), A([.035, .023, .017]), .8, None, .4)
    # ---- form 2: the wood opens along the grain, dull red only in the depth
    if two:
        open_, deep = np.zeros_like(k.height), np.zeros_like(k.height)
        for n, (g, w, b, _) in enumerate(TORN):
            for s0, s1, a0, a1, wide in ((at[n] - .13, at[n] + .20, g - .08, g + .12, .0100), (at[n] - .07, at[n] + .12, g + .10, g - .16, .0040), (at[n] - .05, at[n] + .30, g + 2.0, g + 2.3, .006), (at[n] - .22, at[n] + .04, g - 2.2, g - 1.9, .007)):
                crack(k, open_, deep, s0, s1, a0, a1, wide)
        for c in ((.66, .92, .72, .95, .0048), (.86, 1.17, 1.10, 1.25, .0052), (1.40, 1.98, .9, .5, .0075), (1.70, 2.12, 3.4, 3.1, .006)): crack(k, open_, deep, *c)
        torn = np.clip(blur(k, open_, .016, .0035) * 2.2, 0, 1) * np.clip(.80 + .6 * fibre, 0, 1); k.paint(.9 * torn, A([.43, .285, .17]), .8)   # fresh wood along the lips
        k.paint(open_, A([.040, .011, .008]) + A([.41, .046, .018]) * (np.clip(deep * 1.8 - .65, 0, 1) * np.clip(.30 + .35 * nb + .55 * mid + .25 * fibre, .04, .9))[..., None], 1., 0., .25); k.height -= .0034 * blur(k, open_, .004, .004)
    # ---- wire over the joint: one long strand, wound close, three times
    for s0, s1 in ((1.378, 1.432), (1.515, 1.587), (1.690, 1.734)):
        with part(k, s0 - .03, s1 + .03) as (v, w):
            turn = (v.s - s0 + .0007 * nb[w]) / .0050 + v.ang / TAU; f = (turn % 1 - .5) * 2; on = step((s1 - s0) / 2 - np.abs(v.s - (s0 + s1) / 2), .0015); lay = np.sqrt(np.clip(1 - f ** 2, 0, 1)); v.paint(.75 * step((s1 - s0) / 2 + .008 - np.abs(v.s - (s0 + s1) / 2), .012), v.color * .35, None, None, .6)
            if two: on = on * (1 - step(.10 + .10 * np.sin(np.floor(turn) * 2.4) - np.abs(wrap(v.ang - .6 - s0)), .03))                   # strands snapped at different places
            v.height = v.height * (1 - on) + on * (.0019 * lay + .0004); v.paint(on, (A([.075, .054, .038]) + A([.36, .26, .16]) * (lay ** 5 * (.62 + .38 * np.sin(np.floor(turn) * 5.1 + s0 * 40)) * np.clip(.75 + .3 * mid[w], .2, 1.2))[..., None]), .40 + .05 * mid[w], 1., .45 + .55 * lay)
    # ---- six collars
    for n, (h, out, tone, wear) in enumerate(MONKS):
        k.ring(at[n], h, out if not two else min(out, .008));
        with part(k, at[n] - .13, at[n] + .13) as (v, w):
            x = v.s - at[n]; a = v.ang + n * .7; whole = 1.; lip = 0.
            if two:
                g, wide, b, bend = TORN[n]; d = wrap(v.ang - g); x = x + bend * np.exp(-(np.abs(d) / .55) ** 1.5) * np.sign(d); jag = .05 * wander(v, .008); edge = np.abs(d) - wide * .5 - np.clip(b * (.5 - x / h * .5), 0, None) - jag; edge = np.minimum(edge, np.abs(wrap(v.ang - g - 2.6 - .35 * n)) - .05 - .04 * (1 + x / h) - .6 * jag); whole = step(edge * v.rs, .0015); lip = np.exp(-np.clip(edge * v.rs, 0, None) / .006)
            band = step(h - np.abs(x), .0018) * whole; rim = np.clip(1 - np.abs(np.abs(x) - h + .0065) / .0065, 0, 1) ** .5; field = step(h - .015 - np.abs(x), .002); rel = np.where(field > 0, field * (.15 + .85 * pattern(n, x, h, a)), 0) + rim
            rel = rel - .5 * np.clip(dents[w] - 1.5, 0, 1) * wear + .25 * lip; hp = rel - blur(v, rel, .010, .010); shade = np.clip(blur(v, band, .008, .008) * 1.7, 0, 1) * np.clip(.75 + .3 * nb[w] + .2 * mid[w], .2, 1)
            v.paint(.85 * shade * (1 - band), A([.022, .016, .013]), .85, None, .45)                                                 # dirt gathers against the metal
            bright = np.clip(hp * 1.7 + .10 + .30 * rel ** 3, 0, 1) * np.clip(.75 + .28 * nb[w] + .15 * mid[w], .15, 1.2) * wear; low = np.clip(1 - rel * 1.25, 0, 1)
            col = A(tone) * (1 + .10 * mid[w] + .06 * fine[w])[..., None]; col = col + (A([.68, .52, .335]) - col) * np.clip(bright + .5 * lip * wear, 0, 1)[..., None]; col = col * (1 - .82 * low)[..., None]
            v.height = v.height * (1 - band) + band * (.0022 + .0036 * rel); v.paint(band, col, np.clip(.46 - .16 * bright + .25 * low + .04 * fine[w], .2, 1), 1. - .5 * low, 1 - .55 * low)

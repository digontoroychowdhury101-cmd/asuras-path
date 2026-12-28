"""Lacquer worn to the wood: black coats over red-brown hardwood, polished through where he holds it. Three collars above, three below, the empty seventh seat between his hands."""
import copy
import numpy as np
NAME = "1 lacquer worn to the wood"
SEAT, GRIPS = 1.63, ((.92, .17), (1.97, .17))
# centre in form 1 and 2, half length, rise 1 and 2, pattern, bronze tone, how far its high places are rubbed bright
COLLARS = ((.275, .175, .075, .015, .010, "beads", (.33, .235, .145), .9), (.440, .345, .052, .011, .007, "rope", (.30, .185, .115), .55), (1.285, 1.285, .070, .004, .004, "petals", (.35, .25, .15), 1.),
           (2.360, 2.290, .060, .004, .004, "tally", (.36, .285, .19), .8), (2.960, 2.600, .058, .010, .004, "braid", (.36, .235, .135), .8), (3.205, 2.845, .078, .015, .010, "lozenge", (.32, .235, .145), .75))
# form 2, one a collar: angle it burst at, half width of the gap, how much it opens to one side, how far the ends sprang apart
BURST = ((.55, .010, .5, .008), (1.35, .016, .9, .010), (.75, .013, -.6, .003), (1.00, .028, .8, .008), (.45, .009, -.4, .012), (1.30, .030, -1., .010))


def step(x, a, b): x = np.clip((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)


def soft(k, p, r):
    """p smoothed over r rig units, joins round the shaft"""
    H, W = p.shape; fx, fy = np.fft.rfftfreq(W) * W / k.L * r, np.fft.fftfreq(H) * H / k.round * r; return np.fft.irfft2(np.fft.rfft2(p) * np.exp(-2 * np.pi ** 2 * (fx[None] ** 2 + fy[:, None] ** 2)), s=(H, W))


def part(k, at, half, work):
    """run work(q, columns) on the piece of the shaft at +- half only: the same pictures, far less to reckon"""
    j = slice(*np.clip(((at + np.array([-half, half]) - k.a) / k.L * k.s.shape[1]).astype(int), 0, k.s.shape[1])); q = copy.copy(k); names = "color height rough metal ao".split(); q.s = k.s[:, j]; q.L = k.L * q.s.shape[1] / k.s.shape[1]
    for n in names: setattr(q, n, getattr(k, n)[:, j].copy())
    work(q, j)
    for n in names: getattr(k, n)[:, j] = getattr(q, n)


def crackle(k, along, around):
    """distance to the nearest edge of irregular plates, 0 on the edge: the way old lacquer checks"""
    n, m = int(k.L / along), int(k.round / around); jx, jy = k.rng.random((2, m, n)); x, y = (k.s - k.a) / k.L * n + .25 * k.noise(.03, .02), k.ang / 2 / np.pi * m + .25 * k.noise(.03, .02); ix, iy = np.floor(x).astype(int), np.floor(y).astype(int); one, two = np.full(x.shape, 9.), np.full(x.shape, 9.)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            cx, cy = ix + dx, iy + dy; d = np.hypot(cx + jx[cy % m, cx % n] - x, cy + jy[cy % m, cx % n] - y); two = np.minimum(two, np.maximum(one, d)); one = np.minimum(one, d)
    return two - one


def pattern(kind, x, a):
    """relief 0..1 of one monk's collar; x -1..1 along it, a the angle"""
    tile = lambda n, t=0: (a * n / 2 / np.pi + t) % 1 * 2 - 1
    if kind == "beads":                                                                                                 # prayer beads, two rows
        p = 0
        for row in (-1, 1): p = np.maximum(p, np.sqrt(np.clip(1 - tile(13, .25 * row) ** 2 * 1.15 - ((x - .47 * row) / .43) ** 2, 0, 1)))
        return p
    if kind == "rope": return np.abs(np.sin(a * 5.5 + x * 2.2)) ** .7                          # twisted cord; 11 strands
    if kind == "petals":                                                                                                # lotus, two rows of petals behind each other
        def leaf(t, top): q = np.clip((x + 1) / top, 0, 1); w = np.sqrt(np.clip(1 - q ** 2.4, 0, 1)) - np.abs(t); return step(w, 0, .16) * (.62 + .38 * step(np.abs(w - .26), .03, .10)) * (1 - .35 * np.exp(-(t / .07) ** 2))
        front = leaf(tile(8), 1.55); return np.maximum(front, .55 * leaf(tile(8, .5), 1.95) * (front < .05))
    if kind == "tally":                                                                                                 # plain, with a count of six cut in, twice round
        t = (a / np.pi) % 1 * 9; near = np.abs(t - np.round(t) + .10 * x * np.sin(np.round(t) * 7)); return 1 - (1 - step(near, .07, .20)) * (np.round(t) >= 1) * (np.round(t) <= 6) * step(.78 + .1 * np.sin(np.round(t) * 5) - np.abs(x), 0, .08)
    if kind == "braid":                                                                                                 # three strands over and under
        p = 0
        for f in (0, 1, 2): t = a * 4 + f * 2 * np.pi / 3; d = np.sqrt(np.clip(1 - ((x - .60 * np.sin(t)) / .33) ** 2, 0, 1)); p = np.maximum(p, d * (.72 + .28 * np.sin(2 * t)))
        return p
    p = 1.                                                                                                              # lozenge: pierced openwork with a pin in each opening
    for row in (-.5, .5): d = np.abs(tile(9, .5 * (row > 0))) + np.abs(x - row) / .5; p = np.minimum(p, np.maximum(step(d, .70, .84), .8 * (1 - step(d, .20, .34))))
    return p


def wood(k):
    """dense red-brown hardwood: growth lines bent by the figure, short pores, light that turns with the fibre"""
    bend, fibre, ripple = k.noise(.35, .09), k.noise(.05, .0022), k.noise(.022, .07) * step(k.noise(.25, .12), -.6, 1.2); turn = k.ang * 7 + 3.4 * bend + .8 * k.noise(.12, .02); lines = .5 + .3 * np.sin(turn) + .2 * np.sin(4 * turn + fibre); pores = step(k.noise(.016, .0011), 1.5, 2.3)
    return np.clip(.55 + .42 * (lines ** 1.5 - .4) + .10 * fibre + .17 * ripple, 0, 1), fibre, pores, ripple


def make(k):
    s, a, rs = k.s, k.ang, k.rs; val, fibre, pores, ripple = wood(k); broad, mid, fine, dust = k.noise(.16, .07), k.noise(.05, .028), k.noise(.012, .006), k.noise(.0035, .0028); ruin = k.ph == 2
    # how many coats are left: 0 wood, 1 whole. The palm's side is worn further than the fingers' side
    left = np.full(val.shape, 9.)
    for i, (at, half) in enumerate(GRIPS): left = np.minimum(left, (np.abs(s - at + .02 * np.sin(a + i)) - half * (1 + .16 * np.cos(a - .9 - 1.9 * i))) / .125)
    left = np.clip(left, -1.5, 1.6) + .10 * broad + .13 * mid + .012 * fibre + .018 * fine; chip = np.ones(val.shape)
    hold = step(-left, -.1, .85)                                                                                         # 1 where the hands always lie
    for i in range(20):                                                                                                 # blows: a few chips, never where he holds
        at, turn, long, wide = k.rng.uniform(k.lo, k.hi), k.rng.uniform(0, 6.28), k.rng.uniform(.007, .030), k.rng.uniform(.004, .011)
        if min(abs(at - g) for g, _ in GRIPS) > .25: y = ((a - turn + np.pi) % (2 * np.pi) - np.pi) * rs; j = np.abs(s[0] - at) < .05; chip[:, j] = np.minimum(chip[:, j], 1.9 * (np.hypot((s[:, j] - at + .5 * y) / long, y / wide) - .75) + .22 * fine[:, j])
    for c in COLLARS: left = left - 1.1 * np.exp(-np.abs(np.abs(s - c[ruin]) - c[2]) / .020) * step(mid + .8 * broad, -.8, .8)       # and where a collar has rubbed
    left = np.where(chip < .98, np.minimum(left, chip), left)
    # wood
    honey = np.stack([np.interp(val, (0, .5, 1), c) for c in ((.17, .40, .61), (.072, .205, .355), (.035, .085, .145))], -1); red = honey * (.62, .50, .52)
    k.color = red + hold[..., None] * (honey - red); k.color *= (1 - .55 * pores)[..., None]; k.rough = .46 - .29 * hold + .10 * pores + .03 * fine; k.height += .0007 * broad + .00025 * fibre * (1 - .6 * hold) - .0005 * pores; k.paint(step(-chip, -.05, .15), np.array([.56, .40, .25]) * (.7 + .5 * val)[..., None], .75); grainy = k.height - .0007 * broad
    # coats, thinnest first: each its own colour, a thin bright line where its edge is rubbed
    for edge, c, r in ((.02, (.300, .125, .050), .34), (.27, (.180, .068, .034), .28), (.54, (.095, .046, .030), .23), (.82, (.040, .030, .027), .17)):
        m = step(left, edge - .016, edge + .016); k.height += m * (.0003 - (edge > .8) * grainy); k.paint(m, np.array(c) * (1 + .10 * broad + .05 * mid)[..., None], r + .05 * step(broad, 0, 2) + .015 * mid)
        k.paint(np.exp(-((left - edge - .022) / .020) ** 2) * .75, np.array(c) * 1.3 + (.17, .105, .060), .30)
    whole = step(left, .9, 1.2); plates = crackle(k, .034, .024); aged = step(broad + .6 * mid, .3, 1.6); hair = (1 - step(plates, .01, .06)) * whole * aged; k.height += .0021 * whole * (mid + .5 * ripple)            # brushed by hand: the light breaks on it
    k.paint(hair * .7, (.15, .105, .075), .6); k.height -= .0003 * hair; k.paint(whole * step(broad - .7 * mid + .3 * dust, .8, 2.6) * .45, (.088, .076, .068), .50)                    # dust sits dull on the gloss
    # the seat for the one who never came: cut clean through the lacquer, never oiled, never held
    x = s - SEAT + 0 * a; seat = step(.062 - np.abs(x), -.0008, .0008); turned = np.sin(x * 2 * np.pi / .0042 + .5 * mid)
    k.height = k.height * (1 - .8 * seat) - .0030 * seat; k.paint(seat, np.array([.62, .50, .355]) * (.74 + .46 * val + .02 * turned - .35 * pores)[..., None], .80); k.height += .00008 * turned * seat
    for g in (-.030, .030): m = np.exp(-((x - g) / .0042) ** 4); k.paint(m, (.17, .105, .062), .9, ao=.5); k.height -= .0045 * m
    k.paint(np.exp(-((np.abs(x) - .060) / .0035) ** 2) * .8, (.12, .075, .05), .85, ao=.6)
    if ruin:
        for c in COLLARS: k.paint(k.band(c[1], c[2] - .003, .003), np.array([.34, .20, .115]) * (.45 + val)[..., None], .75)      # wood that lay under a collar never had lacquer
        split(k, whole)
    for i, c in enumerate(COLLARS): part(k, c[ruin], c[2] + .06, lambda q, j: collar(q, i, c, mid[:, j], fine[:, j], dust[:, j], ruin))


def split(k, whole):
    """form 2: the wood opened along the grain, a dull red far down in it"""
    deep = np.zeros(whole.shape); near, sink = deep.copy(), deep.copy()
    for at, turn, long, wide in [(c[1], b[0], c[2] + .10 + .5 * b[1], .0085) for c, b in zip(COLLARS, BURST)] + [(.72, 1.55, .20, .0060), (.90, .25, .15, .0045), (1.60, .60, .21, .0070), (1.95, 1.45, .24, .0060), (.80, 3.9, .28, .008), (1.55, 4.5, .30, .007), (2.05, 3.3, .22, .007), (2.45, 5.0, .20, .006)]:
        for aside, share in ((0, 1.), (k.rng.choice((-.15, .15)), .42)):                                                 # the crack, then a sliver lifting beside it
            j = np.abs(k.s[0] - at) < long; z = k.s[0, j]; jump = np.convolve((k.rng.random(z.size) < .007) * k.rng.normal(0, .11, z.size), np.ones(8) / 8, "same"); path = np.cumsum(jump + .0022 * np.convolve(k.rng.standard_normal(z.size), np.ones(25) / 5, "same")) if share == 1 else path; path = path - path[z.size // 2]     # along the grain, then a break across to the next line
            w = wide * share ** .7 * np.clip(1 - np.abs((z - at) / long / share - (1 - share) * np.sign(aside)) ** 1.6, 0, 1) * (1 + .4 * np.sin(z * 71 + turn * 9)); d = np.abs((k.ang - turn - aside - path + np.pi) % (2 * np.pi) - np.pi) * k.rs
            deep[:, j] = np.maximum(deep[:, j], np.clip(1 - d / np.maximum(w, 1e-5), 0, 1) * (w > .0006)); sink[:, j] = np.maximum(sink[:, j], step(deep[:, j], 0, .45) * np.clip(w / .0055, 0, 1) ** 1.5); near[:, j] = np.maximum(near[:, j], np.exp(-(d / np.maximum(1.5 * w, 1e-5)) ** 2) * np.clip(w / .002 - .3, 0, 1))
    k.paint(near * .8, (.060, .030, .018), .8); k.height += .0008 * near * sink - .0075 * sink; k.paint(step(deep, .02, .14), (.016, .008, .007), .95, 1., .4)          # black walls: metal 1 so that no grey sheen lies on them
    k.paint(step(deep, .30, 1.) * step(k.noise(.035, .5) + .5 * k.noise(.014, .0016), -.9, 1.1), (.45, .055, .028), 1., .3, 1.)


def collar(k, i, c, mid, fine, dust, ruin):
    at, half, up, kind, tone, rub = c[ruin], c[2], c[3 + ruin], *c[5:]; k.ring(at, half, up, .007); away = np.abs(k.s - at) - half; k.paint(np.exp(-np.clip(away, 0, 9) / .012) * .7 * (away > -.002), (.020, .016, .014), .75, ao=.55)   # old grime against the metal
    x = k.s - at; edge = half + 0 * k.ang
    if ruin: x = x - (.010, -.008, .006, -.009, .007, -.012)[i] * np.cos(k.ang - i * 1.3)                                  # knocked askew
    gap = np.full(x.shape, 9.)
    if ruin:                                                                                                            # burst open, its ends bent up and out of line
        g, w, wedge, sprung = BURST[i]; y = ((k.ang - g + np.pi) % (2 * np.pi) - np.pi) * k.rs; gap = np.abs(y + .12 * x) - w * (1 + wedge * np.clip(x / half, -1, 1)) + .0020 * mid + .0012 * fine; x = x + sprung * np.sign(y) * np.exp(-np.clip(gap, 0, 9) / .035)
    rim = edge - np.abs(x); d = np.minimum(rim, gap); metal = step(d, 0, .0015); inner = half - .017; body = step(d, 0, .006); lip = step(rim, .001, .005) * (1 - step(rim, .0125, .0155)); field = 1 - step(np.abs(x), inner - .001, inner + .001)
    p = pattern(kind, np.clip(x / inner, -1, 1), k.ang) * field; h = .0045 * lip + .0042 * p - .0010 * field * (p < .02) + .0002 * fine + .0003 * mid + .0050 * np.exp(-np.clip(gap, 0, 9) / .010)
    high = step(h - soft(k, h, .006), -.0004, .0016); low = 1 - step(p + lip, .04, .36); worn = np.clip(high * rub + .5 * lip + .10 * mid, 0, 1)[..., None]; col = np.array(tone) * 1.12 * (1 + .14 * mid + .05 * dust)[..., None]; col = col + worn * (np.array(tone) * 1.75 + .13 - col)
    k.height = k.height * (1 - metal) + metal * (h + .002 * body); k.paint(metal, col, .46 - .18 * worn[..., 0] + .05 * mid, 1.); k.paint(metal * low, (.045, .032, .024), .85, .25, .55)

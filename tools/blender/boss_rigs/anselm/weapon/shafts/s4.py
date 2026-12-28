"""Carved vows: six columns of prayer strokes round a black-brown shaft, their gold mostly gone; the seventh column was never cut, the seventh seat never filled"""
import numpy as np
NAME = "4 carved vows"
LANE = 2 * np.pi / 7; EMPTY = 0                                                     # seven columns round the shaft; lane EMPTY stays smooth
SEAT = (1.61, .08)
# where each monk's collar sits (form 1, form 2), half length, how far it stands out, metal, how bright its high places are rubbed
COLLARS = (((.31, .205), .075, .015, (.30, .215, .14), .95), ((.605, .59), .052, .004, (.36, .265, .175), .9), ((1.25, 1.25), .072, .004, (.36, .215, .135), .7),
           ((2.31, 2.29), .062, .004, (.29, .235, .18), 1.), ((2.87, 2.55), .070, .012, (.36, .26, .16), .85), ((3.20, 2.835), .080, .017, (.31, .24, .17), 1.))
# form 2: angle and width of the split, lean of the bent collar, (angle, half width) of a piece burst away
BROKEN = ((1.25, .010, 0, None), (.55, .006, .012, (4.0, .8)), (1.5, .004, -.010, (.30, .50)), (.9, .016, .014, None), (3.6, .008, -.012, (1.75, .42)), (.7, .012, 0, None))


def blur(x, k, size):
    H, W = x.shape; fx, fy = np.fft.rfftfreq(W) * size * W / k.L, np.fft.fftfreq(H) * size * H / k.round
    return np.fft.irfft2(np.fft.rfft2(x) * np.exp(-2 * np.pi * (fx[None] ** 2 + fy[:, None] ** 2)), s=x.shape)


def off(k, a):
    """way round the shaft from angle a, in rig units, never more than half round"""
    return ((k.ang - a + np.pi) % (2 * np.pi) - np.pi) * k.rs


def step(x, soft): return np.clip(x / soft + .5, 0, 1)


def strokes(k, cut, at, a, size, hand):
    """one invented sign, as in old chant notes, no letter of any script: a run of slanted cuts, a long falling cut with short ones beside it, or two falling cuts one after the other. Fat where the tool went in, thin where it left"""
    r, (H, W) = k.rng, cut.shape; bend, lean, fat = hand; side = np.sign(lean); lines = []; add = lambda x0, y0, x1, y1, w, b=0.: lines.append(((x0, side * y0), ((x0 + x1) / 2 + b * abs(y1 - y0), side * ((y0 + y1) / 2 + b * abs(x1 - x0))), (x1, side * y1), w * fat * r.uniform(.88, 1.12)))
    if size < .056 or r.random() < .25:
        n = int(size / .0205); reach = r.permutation([1., .60, .85, .72])[:n]
        for q in range(n): add(.004 + q * .0205, -.0225, .004 + q * .0205 + abs(lean) * .016, -.0225 + .046 * reach[q], .0076, bend)
    elif r.random() < .65:
        add(0, -.0165, size, -.0195, .0082, bend * .15)
        for q in range(int(size / .024)): add(.010 + q * .0215, -.0035, .010 + q * .0215 + .006 + .012 * abs(lean), .0235 - .007 * r.random(), .0068, bend)
    else:
        add(0, -.013, size * .72, -.0165, .0084, bend * .2); add(size * .30, .0125, size, .0085, .0076, bend * .2)
    j0, j1 = [int((at + d - k.a) / k.L * W) for d in (-.03, size + .03)]; mid, hh = int(a / 2 / np.pi * H), int(.036 / k.round * H); i = np.arange(mid - hh, mid + hh) % H; j = np.arange(max(j0, 0), min(j1, W))
    X, Y = np.meshgrid(k.s[0, j] - at, (np.arange(-hh, hh) + .5) / H * k.round); D = np.full(X.shape, -1.)
    for p, q, z, w in lines:
        for t in np.linspace(0, 1, 26):
            c = [(1 - t) ** 2 * p[n] + 2 * t * (1 - t) * q[n] + t * t * z[n] for n in (0, 1)]; D = np.maximum(D, w * min(1, .4 + t * 4) * (1 - .85 * t ** 1.5) - np.hypot(X - c[0], Y - c[1]))
    cut[np.ix_(i, j)] = np.maximum(cut[np.ix_(i, j)], D)


def pattern(n, k, u, half):
    """0 at the metal's own surface, -1 at the bottom of the work. u runs -1..1 over the worked field"""
    a = k.ang; turn = a / 2 / np.pi
    if n == 0: return np.abs(np.sin(a * 13)) ** .6 - 1                                                                                  # reeds
    if n == 1: return -.30 * np.abs(k.noise(.022, .022)).clip(0, 1.6) - 1. * (np.abs(np.abs(u) - .62) < .07)                            # only beaten, two scored lines
    if n == 2: return np.abs(np.sin(a * 5 + u * 3.4)) ** .55 - 1                                                                        # heavy rope
    if n == 3:                                                                                                                          # lattice with a pip in each field
        p, q = (turn * 11 + u * 1.25) % 1 - .5, (turn * 11 - u * 1.25) % 1 - .5; return np.maximum(-step(np.minimum(np.abs(p), np.abs(q)) - .13, .12), -np.clip(np.hypot(p, q) * 5 - .3, 0, 1)) * 1.
    if n == 4:                                                                                                                          # three rows of scales, each over the next
        v = (u + 1) * 1.5; row = np.floor(v); v = v - row; x = (turn * 12 + .5 * (row % 2)) % 1 - .5; edge = v - .25 - .72 * np.sqrt(np.clip(1 - (2 * x) ** 2, 0, 1)); return -.75 * np.clip(1 - v * 1.1, 0, 1) * (edge < 0) - 1. * step(edge, .12) - .5 * (np.abs(x) < .03) * (edge < -.2)
    x = (turn * 9 % 1 - .5) * k.round / 9; q = np.hypot(x, u * (half - .019)) / .0215; return np.maximum(np.sqrt(np.clip(1 - q ** 2, 0, 1)) - 1, -.8)               # nine bosses


def make(k):
    two = k.ph == 2; r = k.rng; s, ang = k.s, k.ang; at = [c[0][k.ph - 1] for c in COLLARS]; one = np.ones_like(k.height)
    figure, grain, pore, soft, mark = k.noise(.30, .035), k.noise(.050, .0035), k.noise(.011, .0015), k.noise(.06, .05), k.noise(.012, .010)
    # both hands rub the wood here: work shallower, gold gone, wax polished. Not a sharp zone
    held = np.clip(np.exp(-((s - .92) / .20) ** 4) + np.exp(-((s - 1.97) / .21) ** 4) + .10 * soft, 0, 1)
    rings = np.sin(figure * 7 + .5 * grain)                                         # yearly rings cut lengthwise: long closed flames, no line runs end to end
    k.height += .0015 * soft + .00013 * grain + .00007 * pore                       # the shaft is hewn, not turned: its light wavers
    keep = np.clip(.80 + .42 * k.noise(.16, .06) + .30 * mark - .85 * held, 0, 1)      # gold only where neither hand nor sleeve reached: whole signs in one place, crumbs in the next
    # panels between the collars, one to a column, sunk a little
    stops = sorted([(k.lo, 0)] + [(p, c[1]) for p, c in zip(at, COLLARS)] + [SEAT, (k.hi, 0)]); sunk, cut = 0 * one, 0 * one - 1; hands = [(b, l, r.uniform(.88, 1.15)) for b, l in ((0, 1), (.30, .8), (-.25, -1), (.1, 1.5), (-.4, .5), (.2, -.6), (-.1, -1.5))]
    for (p, w), (q, v) in zip(stops, stops[1:]):
        s0, s1 = p + w + .022, q - v - .022
        if s1 - s0 < .10: continue
        for n in range(7):
            if n == EMPTY: continue
            y = off(k, n * LANE) / .0305; a0, a1 = s0 + r.uniform(0, .010), s1 - r.uniform(0, .010); arch = .020 * y ** 2
            sunk = np.maximum(sunk, step((1 - np.abs(y)) * .0305, .004) * step(np.minimum(s - a0, a1 - s) - arch, .004)); x = a0 + .024
            while True:
                room = [z for z in (.028, .046, .062, .076, .092) if x + z < a1 - .014]
                if not room: break
                size = r.choice(room)
                strokes(k, cut, x, n * LANE % (2 * np.pi), size, hands[n]); x += size + r.uniform(.014, .026)
    k.height -= .0024 * sunk * (1 - .5 * held); deep = np.clip(cut, 0, .0050) * (1 - .45 * held); gold = step(cut - .0008 - .0040 * (1 - keep), .0010) * step(keep - .22, .12); k.height -= .95 * (deep + gold * (np.minimum(deep, .0021 + .0003 * mark) - deep))   # the leaf lies on a bed of glue, so it is flatter than the bare cut
    edge = np.clip((k.height - blur(k.height, k, .016)) / .0011, 0, 1)              # what stands proud and gets touched
    base = np.array([.158, .096, .060]) * (1 + .20 * rings + .09 * grain + .07 * pore + .25 * held)[..., None]
    k.color = base * (1 - .50 * sunk * (1 - .5 * held))[..., None]; k.rough = .32 - .07 * held + .05 * grain + .03 * soft + .08 * sunk
    k.paint(edge * np.clip(.55 + .3 * mark + .3 * held, 0, 1) * .8, (.36, .215, .125), .46); k.paint(step(cut, .0012), (.030, .021, .017), .9, ao=.2)
    k.paint(gold, np.array([.56, .395, .19]) * (1 + .14 * mark + .06 * pore)[..., None], .38, 1., 1.)
    seat(k, r, grain, pore, mark)
    if two: cracks(k, at, mark)
    for n in range(6): collar(k, n, at[n], two, mark)
    low = np.clip((blur(k.height, k, .012) - k.height) / .003, 0, 1); k.ao = k.ao * (1 - .55 * low)


def seat(k, r, grain, pore, mark):
    """cut for a collar that never came: raw pale wood, dry, two turned grooves, dust along its shoulders"""
    p, w = SEAT; d = np.abs(k.s - p); m = k.band(p, w, .003); g = np.exp(-((d - .045) / .0042) ** 2) * m; k.height = k.height * (1 - m) + m * (-.0032 + .00022 * grain + .0002 * pore) - .0034 * g
    dirt = np.clip((d - w + .020) / .020 + .22 * mark, 0, 1) * .55; k.paint(m, np.array([.56, .44, .30]) * (1 + .07 * grain + .07 * pore)[..., None] * (1 - dirt[..., None]), .78, 0); k.paint(g * .85, (.13, .085, .055), .85)
    k.paint(np.exp(-((d - w) / .004) ** 2) * .8, (.035, .025, .02), .8)


def cracks(k, at, mark):
    """the wood gives way along its grain, from the split collars outward; a dull red sits only where a crack is deep"""
    r = k.rng; s = k.s; H, W = k.height.shape; gape = np.full((H, W), -1.)
    runs = [(at[n] + r.uniform(-.05, .05), BROKEN[n][0], r.uniform(.22, .42), w) for n, w in ((0, .0095), (1, .006), (2, .0105), (3, .0115), (4, .008), (5, .0105))] + [(1.60, .80, .30, .0055), (1.95, 1.35, .24, .0045)]
    runs += [(r.uniform(k.lo + .1, k.hi - .1), r.uniform(0, 6.28), r.uniform(.06, .2), r.uniform(.0028, .0045)) for _ in range(13)]
    for p, a, half, w in runs:
        t = (s[0] - p) / half; walk = np.interp(s[0], np.linspace(k.a, k.b, 90), np.cumsum(r.normal(0, .035, 90))); walk -= np.interp(p, s[0], walk); wide = w * np.clip(1 - np.abs(t) ** 1.5, 0, 1) ** .7 * np.clip(np.interp(s[0], np.linspace(k.a, k.b, 260), r.uniform(.35, 1.25, 260)), 0, 1.2)
        gape = np.maximum(gape, wide[None] - np.abs(off(k, a + walk[None])))
    lip = step(gape + .0028, .002) * (1 - step(gape, .0008)) * np.clip(blur(step(gape, .001), k, .02) * 5, 0, 1); k.paint(lip * np.clip(.55 + .4 * mark, 0, 1), (.30, .19, .115), .7, 0)
    k.height -= 1.3 * np.maximum(gape, 0) + .0012 * step(gape, .001); k.paint(step(gape, .001), (.018, .012, .011), .95, 0, .25)
    red = step(gape - .0026, .0020) * np.clip(.65 + .45 * k.noise(.06, .03), 0, 1); k.paint(red, np.array([.38, .040, .024]), 1., 0, .6)


def collar(k, n, p, two, mark):
    _, half, up, metal, rub = COLLARS[n]; split, gap, lean, lost = BROKEN[n]; flush = p + half > .5 and p - half < 2.7; r = k.rng
    d = k.s - p - (lean * np.cos(k.ang - split) if two else 0); e = half - np.abs(d); m = step(e, .003); rim = .013 if not flush else .0155
    if two:                                                                         # torn open: the split gapes to one side, a burst piece leaves a ragged edge
        rag = np.interp(k.s[0], np.linspace(p - .12, p + .12, 40), r.normal(0, .0016, 40))[None]; rest = np.abs(off(k, split)) - gap * (.55 + .45 * d / half) + rag
        if lost: rest = np.minimum(rest, np.abs(off(k, lost[0])) - lost[1] * k.rs * (.75 + .5 * d / half) + 3 * rag + .003 * mark)
        m = m * step(rest, .002)
    if not flush: k.ring(p, half, up); [k.ring(p + i * (half - .016), .016, up + (.007 if not two or i * (n - 2) > 0 else -.004), .006) for i in (-1, 1)]     # form 2: one lip beaten flat
    elif not two: k.ring(p, half, .004, .004)
    k.paint(np.exp(-np.clip(-e, 0, 1) / .007) * .75 * step(rest + .01, .02) if two else np.exp(-np.clip(-e, 0, 1) / .007) * .75, (.022, .016, .013), .8, 0)              # old wax and dust along the collar's foot
    field = step(e - rim - .006, .002); work = pattern(n, k, np.clip(d / (half - rim - .006), -1, 1), half) * field; groove = np.exp(-((e - rim - .003) / .0024) ** 2)
    h = .0036 * work - .0030 * groove - .0035 * np.clip(1 - e / .004, 0, 1) ** 2 + .00012 * mark; nick = np.clip(k.noise(.03, .02) - 2.1, 0, 1); h -= .003 * nick
    if two: h += .0030 if flush else 0; h += .0014 * np.exp(-np.clip(rest, 0, 1) / .006); h = np.where(rest < 0, 0, h)                                                      # lips curl up at the tear
    k.height = k.height * (1 - m) + m * h
    if two and not flush: torn = step(e, .003) * (1 - step(rest, .002)); k.height -= .009 * torn; k.paint(torn * (k.color[..., 0] < .2), (.022, .015, .013), .95, 0, .25)
    high = np.clip((h - blur(h * m, k, .012)) / .0011 + .55 * step(rim - e, .003) * step(e - .003, .003), 0, 1) * np.clip(.75 + .22 * mark, 0, 1) * rub; low = np.clip(-h / .0036, 0, 1) ** 1.3
    tone = np.array(metal) * (1 + .07 * mark + .10 * k.noise(.05, .05))[..., None]; tone = tone + (high * .75)[..., None] * (np.array([.62, .46, .31]) - tone); tone = tone * (1 - .60 * low[..., None])
    k.paint(m, tone, .46 - .16 * high + .28 * low + .03 * mark, 1 - .25 * low)

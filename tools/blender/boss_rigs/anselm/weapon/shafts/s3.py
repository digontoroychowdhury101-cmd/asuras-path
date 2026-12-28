"""Iron-strapped pole of a monastery guard: two forged straps riveted down black oiled wood, six bronze collars of six monks, a seventh seat left bare.
The straps end at 1.5; the left hand has a leather wrap. Form 2: collars burst, one strap snapped, embers deep in the cracks."""
import numpy as np
NAME = "3 iron-strapped guard pole"
STRAPS = (1.30, 1.30 + np.pi)                                    # angle of each strap's middle
BRONZE, IRON = np.array([.37, .262, .165]), np.array([.335, .325, .322])
up = lambda x: np.clip(x, 0, 1)
smooth = lambda x: up(x) ** 2 * (3 - 2 * up(x))


def across(k, a):
    """distance round the shaft from angle a, in rig units"""
    return ((k.ang - a + np.pi) % (2 * np.pi) - np.pi) * k.rs


def wander(k, step):
    """uneven line along the shaft, about -1..1, a new knot every `step`"""
    n = int(k.L / step) + 2; return np.interp(k.s, k.a + np.arange(n) * step, k.rng.uniform(-1, 1, n))


def blur(k, p, size):
    h, w = p.shape; fx, fy = np.fft.rfftfreq(w) * size * w / k.L, np.fft.fftfreq(h) * size * h / k.round
    return np.fft.irfft2(np.fft.rfft2(p) * np.exp(-2 * np.pi ** 2 * (fx[None] ** 2 + fy[:, None] ** 2)), s=p.shape)


def dents(k, size, long=1):
    """squared distance to the nearest hammer blow, 0 in its middle: shallow dishes that meet in ridges"""
    nx, ny = int(k.L / size / long), int(k.round / size); u, v = (k.s - k.a) / k.L * nx, k.ang / 2 / np.pi * ny; jx, jy = k.rng.random((2, ny, nx)); best = np.full(k.height.shape, 9.)
    for i in (-1, 0, 1):
        for j in (-1, 0, 1):
            a, b = np.floor(u).astype(int) + i, np.floor(v).astype(int) + j; q = b % ny, a % nx
            best = np.minimum(best, (a + jx[q] - u) ** 2 + (b + jy[q] - v) ** 2)
    return np.minimum(best, 1)


def crack(k, s0, s1, a, wide, turn=0.):
    """a split along the grain, 0..1 deep; it wanders and pinches and tears between the fibres, so it never reads as a drawn line"""
    t = (k.s - s0) / (s1 - s0); y = across(k, a + turn * t + .09 * wander(k, .07) + .03 * wander(k, .016)) + .0022 * k.noise(.05, .003); w = wide * np.sqrt(up(4 * t * (1 - t))) * (.75 + .6 * wander(k, .06))
    return np.where(w > .0004, up(1 - np.abs(y) / np.maximum(w, .0004)), 0)


def collar(k, at, half, rise, tone, p, deep=.0034, tilt=0., gap=None, lost=None):
    """bronze collar; p 0..1 is the monk's own pattern between the two rims. gap: split (angle, width at each end). lost: burst away (angle, reach, side)"""
    x = k.s - at - tilt * np.sin(k.ang - .4); m = up((half - np.abs(x)) / .002 + .5); rag = k.noise(.012, .008)
    if gap: m = m * up((np.abs(across(k, gap[0] + .06 * wander(k, .012))) - gap[1] - (gap[2] - gap[1]) * up(x / half / 2 + .5)) / .0015 + .5)
    if lost: m = m * up((np.hypot(across(k, lost[0]) / lost[1], (x - lost[2] * half) / (half * 1.25)) - 1 + .10 * rag) * 25 + .5)
    rim = np.sqrt(up(1 - ((np.abs(x) - half + .012) / .012) ** 2)); rel = np.maximum(rim, p(x / (half - .026), k.ang) * up((half - .024 - np.abs(x)) / .003))
    k.ring(at, half, rise)
    if rise > .004: [k.ring(at + i * (half - .012), .012, rise + .005, .006) for i in (-1, 1)]
    k.height = k.height * (1 - .75 * m) + m * (.0012 + deep * rel + .00035 * k.noise(.010, .010))                      # .75: a strap below still lifts the bronze a little
    k.paint(m, tone * (.46 + .58 * rel + .07 * k.noise(.05, .04))[..., None], .56 - .16 * rel + .05 * k.noise(.015, .015), 1.); k.bronze = np.maximum(k.bronze * (1 - m), m); k.iron *= 1 - m


def cut(k, s, a, size, lean, wide=.0032):
    """one blade cut: dark groove, one bright lip"""
    x, y = k.s - s, across(k, a); u, v = x * np.cos(lean) + y * np.sin(lean), -x * np.sin(lean) + y * np.cos(lean); w = wide * np.sqrt(up(1 - (u / size) ** 2)) + 1e-6
    d = up(1 - np.abs(v) / w) * (np.abs(u) < size); lip = up(1 - np.abs(v - 1.3 * w) / (.6 * w)) * (np.abs(u) < size)
    k.height += -.0022 * d + .0005 * lip; k.paint(d, (.035, .032, .03), .7); k.paint(lip * (.12 + .5 * np.maximum(k.iron, k.bronze)), (.46, .43, .40), .4)


def make(k):
    two = k.ph == 2; k.iron, k.bronze = np.zeros_like(k.height), np.zeros_like(k.height); fine = k.noise(.02, .0018); grain = k.noise(.07, .0045); broad = k.noise(.16, .07)
    hold = lambda at, w: np.exp(-((k.s - at) / w) ** 4); hands = np.maximum(hold(.92, .27), .8 * hold(1.95, .32))
    # wood: shaved by hand into short uneven flats, oiled nearly black, rubbed to warm brown where the fists are
    flats = blur(k, dents(k, .062, 2.6), .0035); rub = up(.75 * hands * (.75 + .25 * k.noise(.06, .02)) + .16 * up(k.noise(.05, .012)))
    pore = up(k.noise(.016, .0016) - 1.3)
    k.color = np.array([.130, .085, .060]) * (1 + .22 * broad + .15 * grain - .30 * (flats - .35))[..., None]; k.paint(rub, np.array([.265, .162, .098]) * (1 + .20 * grain + .10 * fine)[..., None]); k.paint(pore * .8, (.03, .024, .02))
    k.rough = .60 + .09 * broad + .16 * flats + .04 * grain - .16 * rub + .2 * pore; k.height += .0052 * flats + .00026 * grain - .0006 * pore
    for s, a, size in ((2.56, 1.5, .017), (.44, 2.6, .011), (1.52, 2.45, .012), (2.05, 4.3, .015), (.86, 5.9, .013)):       # knots, each in its own rings of grain
        q = np.hypot((k.s - s) / 1.7, across(k, a)) / size + .10 * grain; e = up(2.6 - q) ** .7; ring = np.sin(q * 7.5); core = up((1 - q) * 5)
        k.height += e * (.0003 * ring - .0010 * core); k.color = k.color * (1 + up(e) * .28 * ring - .55 * core)[..., None]; k.rough += .1 * core
    dry = np.maximum.reduce([crack(k, *q) for q in ((2.42, 2.80, 1.95, .0035), (2.66, 3.02, .75, .0030), (1.40, 1.74, 2.0, .0032), (.40, .70, .45, .0030), (2.3, 2.9, 4.6, .004), (.9, 1.5, 3.7, .004))])
    k.height -= .003 * dry; k.paint(smooth(dry * 3), (.028, .02, .017), .85)                                           # old drying splits, short and closed
    six = k.hi - .50; seat = k.hi - .235; five = 2.36 if not two else 2.27

    # seat of the seventh collar: cut down to pale wood, two turned grooves, never oiled
    m = k.band(seat, .068, .002); g = np.maximum(k.band(seat - .034, .0045, .004), k.band(seat + .034, .0045, .004))
    k.height = k.height * (1 - m) + m * (-.004 + .0004 * grain - .0035 * g); k.paint(m, np.array([.53, .41, .28]) * (1 + .05 * broad + .13 * grain - .30 * pore - .60 * g)[..., None], .72 + .1 * g)
    k.paint(m * smooth((np.abs(k.s - seat) - .050) / .018) * .7, (.13, .09, .06))                                      # old dirt against the shoulders

    # cracks run beside the straps and out from the burst collars
    deep = np.zeros_like(k.height)
    if two:
        for q in ((.24, .74, .42, .016), (.30, .60, 2.35, .010), (.66, 1.20, 2.05, .017), (.95, 1.55, .30, .010, .25), (1.30, 1.76, 1.75, .014), (1.62, 2.30, .75, .018, .3), (2.12, 2.52, 1.90, .016), (2.28, 2.66, .55, .010), (2.40, 2.93, 1.42, .021, -.25),
                  (.2, .8, 3.6, .010), (.7, 1.5, 5.6, .012), (1.4, 2.2, 3.9, .012), (2.1, 2.9, 5.0, .013), (2.0, 2.6, 3.4, .008)): deep = np.maximum(deep, crack(k, *q))
        k.paint(smooth(blur(k, deep, .010) * 3) * .75, (.028, .022, .02), .75)                                         # charred round the split
        k.height -= .006 * smooth(deep * 1.6); k.paint(smooth(deep * 4), (.018, .010, .009), .9, 0.)
        k.paint(up((deep - .42) * 1.9) ** 1.4 * up(.75 + .4 * k.noise(.045, .5) + .28 * k.noise(.03, .0022)), (.42, .045, .025), 1.)

    # leather wrap of the left hand: one strip wound at a slant, each turn over the last
    t = (k.s - 1.76) / .058 + k.ang / 2 / np.pi; f = t % 1; m = k.band(1.945, .185, .002)
    if two: m = m * up((np.abs(k.s - 1.99 - .02 * np.sin(k.ang * 2)) - .055 + .012 * k.noise(.02, .02)) / .003)        # torn open in the middle
    edge = smooth(f / .10) * smooth((1 - f) / .05); wear = up(.55 * smooth((f - .45) / .4) + .25 * k.noise(.03, .03))
    k.height = k.height * (1 - m) + m * (.0005 + .0030 * edge * (.6 + .4 * f) + .0001 * k.noise(.004, .004) + .0004 * k.noise(.012, .03)); k.paint(m, np.array([.205, .112, .066])[None, None] * (.35 + .55 * edge + .75 * wear * edge + .10 * broad)[..., None], .70 - .24 * wear); deep = deep * (1 - m)
    for i in (-1, 1):                                                                                                  # cord that ties the wrap off
        m = k.band(1.945 + i * .184, .013, .002); q = np.abs(np.sin((k.s - 1.945) * np.pi / .0087)) ** .7; k.height = k.height * (1 - m) + m * (.0012 + .0028 * q); k.paint(m, np.array([.30, .225, .15])[None, None] * (.35 + .65 * q * (1 + .12 * k.noise(.006, .006)))[..., None], .8)

    # two straps, wider at each rivet, drawn out to a leaf point
    rivets = (k.lo + .235, .475, .715, .985, 1.165, 1.445); ham = dents(k, .021)
    for n, a in enumerate(STRAPS):
        end = 1.515 - .035 * n; y = across(k, a) + .0012 * wander(k, .05); w = .0235 + .0018 * wander(k, .06) + sum(.0085 * np.exp(-((k.s - r) / .024) ** 2) for r in rivets)
        d = np.minimum(w * np.sqrt(up((end - k.s) / .075)) - np.abs(y), end - k.s)
        if two and n == 0: d = np.minimum(d, np.abs(k.s - 1.335 - .25 * y + .004 * wander(k, .01)) - .020)               # snapped under the third collar
        m = up(d / .0015 + .5); k.height = k.height * (1 - m) + m * (.0022 * smooth(d / .006) + .0016 * ham + .0002 * fine)
        k.paint(m, IRON * (.62 + .25 * ham + .12 * broad + .06 * fine)[..., None], .43 + .10 * ham + .05 * grain, 1.); k.iron = np.maximum(k.iron, m)
        for r in rivets:
            q = np.hypot(k.s - r, y) / .0125; dome = np.sqrt(up(1 - q ** 2)); on = up((1 - q) * 12); k.paint(up(1.5 - q) * 2 * m, (.03, .026, .024), .8)
            k.height += .0055 * dome * up(m + .3); k.paint(on, IRON * (.55 + .55 * dome ** 3)[..., None], .50)

    # six monks, six patterns
    lancet = lambda x, a: up((np.abs(((a * 9 / 2 / np.pi) % 1) - .5) - .33 * np.sqrt(up((.95 - x) / 1.2))) * 14 + (np.abs(x) > .95))  # the prior: an arcade of nine
    reeds = lambda x, a: np.sqrt(np.abs(np.sin(x * np.pi * 2)))                                                                     # the cellarer: turned rings
    rope = lambda x, a: np.abs(np.sin(a * 5 + x * 2.6)) ** .6                                                                       # the bell ringer: rope
    plain = lambda x, a: .92 + 0 * x * a                                                                                            # the novice: nothing on it, bright from the hands
    beads = lambda x, a: np.sqrt(up(1 - ((((a * 15 / 2 / np.pi + .5 * (x > 0)) % 1) - .5) / .47) ** 2 - ((np.abs(x) - .5) / .47) ** 2))  # the oldest: prayer beads
    lattice = lambda x, a: up(np.maximum(np.abs(np.sin(a * 6 + x * 3.1)), np.abs(np.sin(a * 6 - x * 3.1))) * 5 - 4)                 # the gardener: a trellis
    at = k.lo + .115
    B = lambda *c: BRONZE * np.array(c)
    collar(k, at, .080, .013, B(1.05, 1, .95), lancet, tilt=.0 if not two else .006, gap=two and (1.9, .002, .020))
    collar(k, .585, .054, .004, B(.86, .92, 1.04), reeds, tilt=two * .010, lost=two and (.5, .062, 1))
    collar(k, 1.285, .062, .004, B(1.02, .90, .84), rope, tilt=two * -.012, gap=two and (.75, .017, .003))
    collar(k, 1.625, .050, .004, B(1.14, 1.17, 1.26), plain, tilt=two * .008, gap=two and (1.5, .006, .024))
    collar(k, five, .058, .004, B(1.10, 1.02, .92), beads, .0060, tilt=two * .014, lost=two and (1.6, .066, -1))
    collar(k, six, .070, .004 if two else .012, B(.80, .78, .80), lattice, tilt=two * -.008, gap=two and (1.1, .003, .021))

    # high places rub bright, low places keep their dirt: read from the relief itself
    high = (k.height - blur(k, k.height, .006)) / .0011; rubbed = up(high * (.75 + .3 * k.noise(.03, .02)) - .25); low = up(-high * .8 - .15)
    k.paint(k.bronze * rubbed * .85, (.60, .465, .325), .30); k.paint(k.iron * rubbed * .85, (.56, .55, .55), .32); k.paint((1 - k.bronze - k.iron) * rubbed * .22, (.30, .20, .13))
    k.paint(low * .8 * (1 - smooth(deep * 4) * (1 - k.bronze)), (.026, .021, .018), .8); k.ao = (1 - .6 * low) * (1 - .85 * smooth(deep * 3) * (1 - np.maximum(k.iron, k.bronze)))
    for c in ((.40, 1.25, .040, 1.25), (.425, 1.5, .030, 1.05), (.81, 1.2, .034, 1.9), (1.07, 1.35, .045, 1.35), (1.41, 1.1, .030, 1.0), (1.64, .7, .034, 1.2), (2.52, 1.0, .040, 1.15), (.88, 4.4, .04, 1.2), (.36, 4.5, .04, 1.9), (2.62, 4.0, .045, 1.8)): cut(k, *c)

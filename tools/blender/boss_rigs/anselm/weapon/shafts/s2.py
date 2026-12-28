"""Cord-bound grip: hand-shaved dark wood, both hand places bound with crossed flat waxed cord, six monks' collars, and the seventh seat left pale and empty at the butt."""
import numpy as np
NAME = "2 cord-bound grip"
TAU = 2 * np.pi


def soft(k, p, r):
    """blur by r rig units, joins round the shaft"""
    H, W = p.shape; fx, fy = np.fft.rfftfreq(W, k.L / W), np.fft.fftfreq(H, k.round / H)
    return np.fft.irfft2(np.fft.rfft2(p) * np.exp(-2 * (np.pi * r) ** 2 * (fx[None] ** 2 + fy[:, None] ** 2)), s=p.shape)


def turn(k, a): return (k.ang - a + np.pi) % TAU - np.pi      # signed angle from a
def step(x, w): return np.clip(x / w + .5, 0, 1)
def mix(a, b, t): return np.asarray(a, float) + (np.asarray(b, float) - np.asarray(a, float)) * t[..., None]


def wood(k):
    s, x, y = k.s, k.rs * np.cos(k.ang), k.rs * np.sin(k.ang)
    # real growth rings cut by a round shaft: the tree's heart lies beside it and wanders, so the grain closes in arches and never runs end to end
    d = np.hypot(x - .13 - .030 * np.sin(2.3 * s + 1) - .016 * np.sin(6.1 * s), y - .03 - .035 * np.sin(1.7 * s + 2) - .014 * np.sin(7.3 * s + 1)) + .0035 * k.noise(.12, .05)
    for at, a in ((1.40, 1.25), (.50, 3.9), (2.42, .5), (2.05, 4.2)): d = d + .034 * np.exp(-((s - at) / .030) ** 2 - (turn(k, a) * k.rs / .013) ** 2)      # knots
    t = d / .0105 % 1; late = t ** 3 * step(.93 - t, .14); pore = np.clip(k.noise(.014, .0011) - 1.3, 0, 1)
    q = np.full(k.height.shape, 9.); n = 0                                              # shallow drawknife cuts: they break the light along the length
    for c in np.arange(k.a, k.b, .115):
        for i in range(6):
            at, a = c + k.rng.uniform(-.055, .055), (i + n * .5 + k.rng.uniform(-.28, .28)) * TAU / 6; j = np.abs(s[0] - at) < .22
            q[:, j] = np.minimum(q[:, j], ((s[:, j] - at) / k.rng.uniform(.07, .12)) ** 2 + (turn(k, a) * k.rs / .040) ** 2)
        n += 1
    q = soft(k, np.minimum(q, 1.6), .0035); tone = 1 + .16 * k.noise(.22, .10) + .10 * k.noise(.05, .02)
    k.color = mix((.235, .122, .062), (.080, .040, .025), np.clip(late * 1.1 + .7 * pore, 0, 1)) * tone[..., None]
    k.height = .0032 * q - .0038 - .0004 * late - .0005 * pore + .00012 * k.noise(.03, .002); k.rough = np.clip(.33 + .20 * late + .25 * pore + .05 * k.noise(.1, .05), .2, .9)
    k.bare = mix((.36, .205, .115), (.12, .064, .038), np.clip(late + pore + .25 * k.noise(.05, .005), 0, 1))      # torn wood that was hidden under the metal
    return late


def seat(k, at, half, late):
    """the seventh: cut, turned clean, never filled"""
    m = k.band(at, half, .0025); v = (k.s - at) / half; cut = sum(np.exp(-((v - g) * half / .0045) ** 2) for g in (-.5, .5)); lathe = k.noise(.004, 1.5)
    c = mix((.50, .385, .25), (.36, .255, .155), late * .8) * (1 + .05 * k.noise(.05, .04) + .012 * lathe)[..., None] * (1 - .72 * cut)[..., None] * (1 - .35 * np.clip(np.abs(v) - .84, 0, 1) / .16)[..., None]
    k.paint(k.band(at, half + .004, .004), k.color * .3, .9); k.paint(m, c, .70 + .1 * cut); k.height = k.height * (1 - m) + m * (-.0050 - .0050 * cut + .00005 * lathe)


def crack(k, at, a, length, wide):
    """opens along the grain; a dull ember only in its depth"""
    knots = np.linspace(-1, 1, 23); v = (k.s[0] - at) / length; path = np.interp(v, knots, np.cumsum(k.rng.normal(0, .0030, 23))) + np.interp(v, np.linspace(-1, 1, 90), k.rng.normal(0, .0007, 90))
    w = 1.25 * wide * np.sqrt(np.clip(1 - v ** 2, 0, 1)) * np.interp(v, knots, k.rng.uniform(.45, 1.15, 23)); d = np.abs(turn(k, a) * k.rs - path[None]); w = w[None]
    open_, deep = step(w - d, .0016) * (w > .0006), np.clip(1.15 - d / np.maximum(w * .72, 1e-4), 0, 1) * np.clip(w / .004, 0, 1)
    k.ember = np.maximum(k.ember, deep * np.interp(v, knots, k.rng.uniform(-.05, 1.3, 23).clip(0, 1))[None]); k.split = np.maximum(k.split, open_)


def cracks(k):
    glow = k.ember * np.clip(.8 + .3 * k.noise(.03, .008), 0, 1); near = np.clip(soft(k, k.split, .006) * 1.6, 0, 1)
    k.paint(near * .7, k.color * .30, .9); k.paint(k.split, mix((.022, .014, .013), (.45, .055, .02), np.clip(glow, 0, 1)), 1., 0., .35); k.height -= .0050 * k.split * soft(k, k.split, .0014)


def grip(k, a, b, torn):
    """flat cord crossed in diamonds, over and under in turn, whipped at both ends where it runs under the collar"""
    s, n, P, f = k.s, 6, .080, .60; A = k.ang * n / TAU + (s - a) / P + .045 * k.noise(.10, .10); B = k.ang * n / TAU - (s - a) / P + .045 * k.noise(.10, .10)
    i, j = np.round(A), np.round(B); over = (i + j) % 2; h, tint = np.zeros(k.height.shape), np.zeros(k.height.shape)
    for own, no, other, up in ((A, i, B, over), (B, j, A, 1 - over)):
        t = (own - no) / (f / 2); body = np.sqrt(np.clip(1 - np.abs(t) ** 3, 0, 1)); ply = np.abs(np.cos(np.pi * 2 * (t + 1))) ** .5; twist = .5 + .5 * np.cos(TAU * (10 * other + .8 * t))
        if torn is not None: body = body * (1 - ((no % n == torn[0] + (own is B) * 2) & (np.abs(s - torn[1] - .012 * np.cos(9 * t)) < torn[2])))
        p = body * (.42 + .40 * up + .15 * ply + .03 * twist); m = p > h; h = np.where(m, p, h); tint = np.where(m, np.sin(no % n * 2.4 + (own is B)) * .16 + (ply - .7) * .45 + (twist - .5) * .06, tint)
    end = np.maximum(step(a + .036 - s, .002), step(s - b + .036, .002)); coil = np.abs(np.sin(np.pi * (s - a) / .012)) * np.ones_like(h); h = h * (1 - end) + end * (.10 + .85 * coil); tint = tint * (1 - end) + end * (coil - .7) * .9
    h = soft(k, h, .0008); gap = k.split * (1 - end); m = k.band((a + b) / 2, (b - a) / 2, .001); on = step(h - .28, .12) * m; mid = (a + b) / 2
    # four fingers and the ball of the thumb: greyed and polished there only, on the high plies
    touch = sum(np.exp(-((s - mid - x * (1 if a < 1 else -.93) - .012 * np.sin(k.ang + 1)) / .023) ** 2) for x in (-.128, -.045, .036, .116)) * (.62 + .38 * np.cos(k.ang - (1.1 if a < 1 else .2))); touch = np.clip(touch + .15 * k.noise(.03, .03), 0, 1) * np.clip(h * 2.2 - .9, 0, 1)
    c = mix((.200, .128, .072), (.42, .40, .365), touch * .9) * (1 + tint + .07 * k.noise(.04, .02))[..., None]
    k.paint(m * (1 - gap), (.030, .022, .018), .9, None, .25); k.paint(on, c, .64 - .36 * touch, None, 1.); k.height = k.height * (1 - m) + m * (.0036 * h - .0012 - .006 * gap * (1 - on))


def shape(kind, k, v, half):
    """what each monk had cut into his collar, 0 deep to 1 high"""
    a = k.ang / TAU
    if kind == "arcade":                                                                 # a cloister: round arches, a pillar between
        f = (a * 10 % 1 - .5) * k.round / 10; y = (v + .10) * half; R = .0165; d = np.where(y > .012, np.hypot(f, y - .012), np.abs(f)); return 1 - step(R - d, .002) * step(v + .62, .04) * (1 - .55 * step(.0055 - d, .003))
    if kind == "rope": return np.abs(np.cos(np.pi * (a * 13 + v * 1.25))) ** .55
    if kind == "studs":
        f = (a * 9 % 1 - .5) * k.round / 9; r = np.hypot(f, v * half) / .0185; return .58 + .42 * np.sqrt(np.clip(1 - r ** 2, 0, 1)) - .5 * np.exp(-((r - 1.12) / .12) ** 2)
    if kind == "braid":
        h = np.zeros(k.height.shape)
        for o in range(3): w = TAU * (a * 5 + o / 3); h = np.maximum(h, np.sqrt(np.clip(1 - ((v - .42 * np.sin(w)) / .21) ** 2, 0, 1)) * (.72 + .28 * np.cos(2 * w)))
        return h
    if kind == "reeds": return np.abs(np.cos(np.pi * 3.5 * v)) ** (.6 - .42 * np.cos(k.ang - 1.6))          # rubbed nearly flat on the side his arm lies on
    h = np.full(k.height.shape, .12)                                                      # leaves laid over each other in three rows, tips to the blade's far side
    for r in (2, 1, 0): f = (a * 9 + r * .5) % 1 - .5; y = (v + 1.05 - r * .62) / .86; d = np.hypot(f / .5, np.clip(y, 0, 9)); h = np.where((d < 1) & (y > -.6), (.35 + .65 * np.clip(y, 0, 1)) * (1 - .5 * d ** 8) - .16 * step(.03 - np.abs(f), .03) * step(y - .15, .2), h)
    return h


def collar(k, at, half, up, kind, tone, wear, grime, lean=0, gone=None):
    k.ring(at, half, up, .008 if up > .004 else .004); s = k.s + lean * np.cos(k.ang - 1.9); v = (s - at) / half
    m = step((1 - np.abs(v)) * half, .0015); face = step(.70 - np.abs(v), .04); lip = np.sqrt(np.clip(1 - ((np.abs(v) - .86) / .15) ** 2, 0, 1)); h = face * shape(kind, k, v / .70, half * .7) + (1 - face) * lip
    hole = 0.
    if gone:                                                                              # split or burst: jagged, wider at one rim, its edges bent up
        a, w0, w1 = gone; d = np.abs(turn(k, a) + .10 * v) - (w0 + (w1 - w0) * (v + 1) / 2) - .05 * k.tear; hole = step(-d, .02); lift = np.exp(-(d / .09) ** 2) * (1 - hole); k.paint(hole * k.band(at, half + .002) * (1 - k.split), k.bare, .8);  m = m * (1 - hole); h = h * (1 - .5 * lift) + .6 * lift
    depth = .0058 if up > .004 else .0046
    k.paint(k.band(at, half + .004, .010) * (1 - m) * (1 - hole) * (1 - k.split), k.color * .30, .85, None, .6)       # old dirt where wood meets bronze
    k.paint(m, mix(np.array(tone) * .20, tone, np.clip(h * 1.25 - .15, 0, 1) ** (1 + grime)) * (1 + .13 * k.patch)[..., None], .60 - .22 * h * wear + .05 * k.patch, .92, 1.)
    k.paint(m * (1 - face) * lip ** 6 * np.clip(.35 + .4 * wear + .22 * k.patch, 0, .85), np.array(tone) * 1.55, .32)      # rims take every knock, so they mark each collar from afar
    k.height = k.height * (1 - m) + m * np.minimum(-depth * (1 - h) + (.0006 if kind == 'studs' else .0002) * k.patch, 0); k.wear = np.maximum(k.wear * (1 - m), m * wear)


def make(k):
    two = k.ph == 2; k.wear, k.split, k.ember, k.patch, k.tear = np.zeros(k.height.shape), np.zeros(k.height.shape), np.zeros(k.height.shape), k.noise(.013, .013), k.noise(.012, .012)
    last, empty = (2.43, 2.72) if two else (2.80, 3.10); late = wood(k); seat(k, empty, .10, late)
    if two:
        for c in ((.44, .8, .17, .006), (.50, 1.7, .10, .004), (.47, 3.6, .16, .006), (.90, .5, .24, .006), (.95, 2.9, .22, .006), (1.36, .55, .20, .008), (1.47, 1.45, .16, .006), (1.40, 1.05, .07, .003), (1.42, 3.4, .22, .008), (1.95, 1.2, .25, .006),
                  (.24, 1.42, .10, .006), (1.22, 1.75, .15, .008), (1.64, .95, .13, .007), (2.44, 1.38, .10, .006), (1.90, 4.2, .22, .006), (2.33, .9, .12, .006), (2.62, .7, .17, .008), (2.60, 1.6, .10, .004), (2.66, 3.8, .22, .007), (2.90, 1.3, .08, .004), (.14, 1.5, .09, .005), (.15, 4.4, .10, .005)): crack(k, *c)
        cracks(k)
    grip(k, .69, 1.155, (2, 1.02, .075) if two else None); grip(k, 1.725, 2.175, (4, 1.90, .09) if two else None)
    gone = [(1.35, .05, .22), (.55, .10, .02), (1.9, .75, .95), (.9, .03, .16), (4.0, .9, .6), (1.3, .20, .04)] if two else [None] * 6; lean = (0, .010, -.012, .008, .014, -.010) if two else [0] * 6
    for at, half, up, kind, tone, wear, grime, l, g in zip((k.lo + .17, .635, 1.212, 1.655, 2.232, last), (.075, .055, .058, .070, .056, .080), (.013, .004, .004, .004, .004, .004 if two else .012), ("arcade", "rope", "studs", "braid", "reeds", "leaves"),
            ((.36, .235, .135), (.43, .30, .18), (.37, .28, .20), (.37, .215, .125), (.46, .345, .22), (.33, .23, .15)), (.55, .9, .5, .7, 1., .6), (.3, .2, .5, 1.2, 0, .6), lean, gone): collar(k, at, half, up, kind, tone, wear, grime, l, g)
    # one last pass over everything: high edges rubbed bright, hollows dirty, both read from the relief itself
    rise = k.height - soft(k, k.height, .005); hi, lo = np.clip(rise / .0014, 0, 1), np.clip(-rise / .0022, 0, 1); bright = hi * k.wear * np.clip(.85 + .35 * k.patch, .2, 1)
    k.paint(bright * .8, (.72, .56, .36), .27); k.paint(hi * (1 - k.metal) * .35 * (1 - k.split), k.color * 1.5, k.rough * .85); k.color *= (1 - .55 * lo * (1 - k.ember))[..., None]; k.ao = np.maximum(k.ao * (1 - .75 * lo), .7 * k.ember)

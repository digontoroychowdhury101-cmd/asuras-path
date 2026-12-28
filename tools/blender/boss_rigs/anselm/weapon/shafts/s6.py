"""Bell bronze and charred wood: six collars like small bell rims, each of another monk, on fire-charred timber; the seventh seat is pared back to pale wood and stays empty"""
import numpy as np
NAME = "6 bell bronze and charred wood"
C = lambda *c: np.array(c, float)
step = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
CHAR, SHEEN, BROWN, RUBBED, EMBER = C(.040, .037, .037), C(.200, .192, .194), C(.30, .160, .080), C(.155, .096, .062), C(.45, .080, .030)
GROOVE, WORN = C(.065, .045, .034), C(.71, .53, .375)


def soft(k, p, w):
    """p blurred over w rig units, to tell high places from low ones"""
    fx, fy = np.fft.rfftfreq(p.shape[1], k.L / p.shape[1]), np.fft.fftfreq(p.shape[0], k.round / p.shape[0])
    return np.fft.irfft2(np.fft.rfft2(p) * np.exp(-2 * (np.pi * w) ** 2 * (fx[None] ** 2 + fy[:, None] ** 2)), s=p.shape)


def line(k, along):
    """soft noise over the length only"""
    n = np.convolve(k.rng.standard_normal(k.s.size), np.exp(-.5 * (np.linspace(-3, 3, max(int(6 * along / k.L * k.s.size), 3))) ** 2), "same"); return (n - n.mean()) / n.std()


def scales(k, size, round_, wa, wr):
    """crocodile char: blocks of uneven size. Gives the distance to the nearest crack (0 in it), and two random values a block"""
    u = np.cumsum(1 / (size * np.exp(.38 * line(k, .16)))) * k.L / k.s.size; u = (u[None] + wa).astype(np.float32); v = (k.ang / 2 / np.pi * round_ + wr).astype(np.float32)
    iu, iv = np.floor(u).astype(int), np.floor(v).astype(int); R = k.rng.random((iu.max() + 6, round_, 4)).astype(np.float32); a = np.full_like(u, 9); b = a.copy(); tone, tilt = np.zeros_like(u), np.zeros_like(u)
    for i in (-1, 0, 1):
        for j in (-1, 0, 1):
            r = R[iu + i + 2, (iv + j) % round_]; x, y = u - iu - i - .19 - .62 * r[..., 0], v - iv - j - .19 - .62 * r[..., 1]
            d = np.cbrt(np.abs(x * x * x) + np.abs(y * y * y)); near = d < a; b = np.where(near, a, np.minimum(b, d)); a = np.where(near, d, a)      # cubed: blocks, not honeycomb
            tone = np.where(near, r[..., 2], tone); tilt = np.where(near, x * (r[..., 3] - .5) + y * (r[..., 2] - .5), tilt)
    return b - a, tone, tilt


def beads(k, S, at, n, r, turn=0):
    """a row of n domed bosses round the shaft"""
    a = ((k.ang * n / 2 / np.pi + turn) % 1 - .5) * k.round / n; return np.sqrt(np.clip(1 - ((S - at) ** 2 + a ** 2) / r ** 2, 0, 1))


def roll(S, at, r): return np.sqrt(np.clip(1 - ((S - at) / r) ** 2, 0, 1))


def rope(k, S, at, r, n): return roll(S, at, r) * (.55 + .45 * np.abs(np.cos(k.ang * n / 2 + (S - at) / r * 1.1)))


# every collar: own pattern as relief in rig units; x runs along from its middle, w is half its length
def bosses(k, x, w): return .005 * sum(beads(k, x, p, 14, .0125, t) for p, t in ((-.034, 0), (-.004, .5))) + .0035 * (roll(x, -w + .008, .006) + roll(x, .017, .0035)) + .006 * roll(x, w - .017, .017)
def prayed(k, x, w): return .0042 * (rope(k, x, -w + .010, .009, 34) + rope(k, x, w - .010, .009, 34)) + .0012 * roll(x, 0, w * .8)
def lotus(k, x, w):
    a = np.abs(((k.ang * 9 / 2 / np.pi) % 1) - .5) * 2; tip = -w + .030 + (w * 2 - .062) * np.sqrt(np.clip(1 - a ** 1.7, 0, 1)); d = tip - x                   # petals open toward the butt
    return .0036 * step(d / .007) * (1 - .55 * step((d - .010) / .006) * step((.80 - a) / .1)) * (x > -w + .022) + .0042 * roll(x, -w + .011, .010) + .004 * beads(k, x, w - .012, 26, .0088)
def fluted(k, x, w): return .0040 * np.abs(np.cos(k.ang * 11)) ** .7 * step((w - .022 - np.abs(x)) / .008) + .0045 * (roll(x, -w + .009, .008) + roll(x, w - .009, .008))
def hammered(k, x, w): return .0060 * beads(k, x, 0, 7, .021) + .0022 * step((.026 - np.abs(x)) / .003) + .0028 * (roll(x, -w + .005, .005) + roll(x, w - .005, .005))
def lattice(k, x, w):
    q = k.ang * 10 / 2 / np.pi; p = x / (k.round / 10); net = np.maximum(np.abs((q + p) % 1 - .5), np.abs((q - p) % 1 - .5)); inside = step((w - .024 - np.abs(x)) / .004)
    return inside * (.0036 * step((net - .37) / .07)) + .005 * (roll(x, -w + .011, .011) + roll(x, w - .011, .011)) + .002 * roll(x, w - .026, .003)


# pattern, half length, colour of the aged skin, how far it is worn, raised in the mesh; then for form 2: where it is split (angle), how wide, how far it is bent
COLLARS = ((bosses, .080, (.33, .235, .150), .9, .013, 1.25, .010, .010), (prayed, .052, (.48, .360, .245), 1.5, .004, .35, .050, .006), (lotus, .070, (.35, .250, .180), 1.1, .004, 4.2, .006, .012),
           (fluted, .058, (.44, .265, .180), 1.1, .004, 1.0, .030, .016), (hammered, .050, (.37, .265, .185), 1., .004, 5.6, .012, .008), (lattice, .076, (.41, .300, .200), 1., .014, .95, .016, .012))
PLACES = {1: (.285, .600, 1.225, 1.560, 2.300, 2.815, 3.090), 2: (.185, .590, 1.225, 1.560, 2.260, 2.480, 2.745)}          # the last is the empty seat


def make(k):
    two = k.ph == 2; at = PLACES[k.ph]; S = np.repeat(k.s, 1024, 0); fine, grain, mid = k.noise(.012, .0014), k.noise(.07, .0028), k.noise(.05, .035)
    # the char: big blocks, small cracks inside them, and long quiet stretches where the fire bit less
    e, tone, tilt = scales(k, .050, 9, .10 * k.noise(.02, .012) + .04 * k.noise(.006, .004), .10 * k.noise(.02, .012) + .04 * k.noise(.006, .004)); e2, _, tilt2 = scales(k, .017, 26, .10 * mid, .12 * k.noise(.02, .01))
    bite = np.clip(.75 + .35 * k.noise(.30, .11), .50, 1.3); pit = k.noise(.0035, .0035); hand = sum(np.clip(1.15 - np.abs((S - c) / .25) ** 4 + .16 * k.noise(.05, .025), 0, 1) for c in (.92, 1.95)); hand = step(hand); keep = 1 - .95 * step(hand * 1.6)
    crack = 1 - step(e / (.27 * bite * np.clip(.85 + .4 * k.noise(.08, .06), .4, 1.6)) * 1.35 - .35); hair = (1 - step(e2 / .13)) * np.clip(.7 + .6 * k.noise(.06, .05), 0, 1) * (1 - crack)
    wood = keep * bite * (.0036 * step(e / .75) - .0050 * crack - .0020 * hair + .0034 * tilt + .0006 * tilt2) + .00006 * grain + .00004 * fine * keep + .00016 * pit * keep
    k.height += wood; high = np.clip(.5 + (wood - soft(k, wood, .014)) / .0045, 0, 1); brushed = step(high * 1.1 - .25) * (.35 + .9 * tone) * np.clip(.75 + .4 * mid, .2, 1.3)
    k.color = CHAR * (1 + .10 * fine)[..., None]; k.rough = .62 - .10 * tone + .03 * pit
    k.paint(brushed * (1 - .75 * hand), SHEEN * (.70 + .5 * tone[..., None]), .27 + .24 * tone + .04 * pit, .5)                          # graphite: high places brushed to a dull metal sheen
    k.paint(hand, RUBBED * (1 + .13 * grain + .20 * mid - .42 * step(crack * 2.5 - 1.5) - .15 * hair)[..., None], .30 + .02 * grain + .05 * mid + .05 * crack, 0.)                 # palms: smooth, dark, close to the brown wood
    k.paint(np.clip(crack * 1.25 - .2, 0, 1) * np.minimum(bite, 1) * keep ** 2, BROWN * (1 + .20 * grain + .12 * mid)[..., None], .85, 0.); k.ao = 1 - .6 * crack * (.25 + .75 * keep) - .2 * hair * keep
    # the seventh seat: pared with a knife after the fire, two turned grooves, nothing on it
    x, w = S - at[6], .078; rag = .0028 * k.noise(.02, .035) + .0008 * k.noise(.006, .004); m = step((w - np.abs(x) + rag) / .003); grooves = sum(roll(x, p, .0055) for p in (-.034, .034)); lip = roll(np.abs(x), w - .004, .012)
    pale = C(.52, .41, .29) * (1 + .05 * grain + .07 * k.noise(.05, .012) + .05 * mid + .03 * fine)[..., None] * (1 - (.62 * grooves ** 2)[..., None] * C(.8, 1, 1.15)) * (1 - (.55 * lip ** 2)[..., None] * C(.8, 1, 1.1))
    k.height = k.height * (1 - m) + m * (-.0035 - .0060 * grooves + .0024 * np.clip(1 - (x / w) ** 2, 0, 1) + .0002 * grain + .0004 * mid); k.paint(m, pale, .60 + .05 * grain, 0., 1 - .5 * grooves - .35 * lip)
    if two: embers(k, e, hand, at)
    for i, (pattern, w, skin, wear, up, turn, wide, bend) in enumerate(COLLARS): collar(k, S, at[i], pattern, w, C(*skin), wear, up, turn, wide * two, bend * two, i)


def collar(k, S, at, pattern, w, skin, wear, up, turn, wide, bend, i):
    c = np.abs(k.s[0] - at) < w + .05; k0, S = (k.s[:, c], S[:, c]); n1, n2, n3 = (q[:, c] for q in (k.noise(.03, .02), k.noise(.008, .005), k.noise(.0022, .0018)))
    x = S - at + bend * np.sin(k.ang - turn) * .6 + .0006 * n1; away = (k.ang - turn + np.pi) % (2 * np.pi) - np.pi; edge = w - np.abs(x)
    if wide: gap = wide * (.35 + .9 * np.clip(.5 + x / w * (1 if i % 2 else -1) * .5, 0, 1) ** 1.6) + .0022 * n2 + .0032 * n1; edge = np.minimum(edge, np.abs(away) * k.rs - gap)      # torn open, wider at one lip
    m = step(edge / .0025 + .5); dent = np.clip(n1 - 1.1, 0, 1); body = .0035 * step(edge / .006); h = body + pattern(k, x, w) - .0016 * dent + .00012 * n3 + .0003 * n2
    if wide: h += .007 * np.exp(-(edge / .010) ** 2) * (np.abs(away) * k.rs < gap + .02)                                                                                     # lips of the tear curl up
    full = np.zeros_like(k.height); full[:, c] = h * m; low = h - soft(k, full, .010)[:, c]; rub = .75 + .35 * np.cos(k.ang - 1.6 - i * 1.9)                               # one side hung against the robe
    top = np.clip(low / .0020 * .6 + .10 * n1, 0, 1) * wear * rub; rim = np.clip(1.25 - edge / .013, 0, 1) * (.72 + .22 * n1); bright = np.clip(np.maximum(step(top), rim * min(wear, 1)), 0, 1); dirt = step(-low / .0024 - .15)
    col = skin * (1 + .13 * n1 + .05 * n3)[..., None]; col = col + (.82 * bright)[..., None] * (WORN * (1 + .06 * n2)[..., None] - col); col = col + (.86 * dirt * (1 - bright))[..., None] * (GROOVE - col)
    put = lambda p: (lambda q: (q.__setitem__((slice(None), c), p), q)[1])(np.zeros_like(k.height) if p.ndim == 2 else np.zeros_like(k.color)); shade = np.exp(-(np.maximum(-edge, 0) / .010) ** 2) * (1 - m)
    k.paint(put(shade * .9), C(.018, .015, .014), .9, 0., .35); k.height -= put(.0025 * shade)                                                                                 # soot and shadow at its foot
    M = put(m); k.height = k.height * (1 - M) + put(h * m); k.paint(M, put(col), put(.47 - .20 * bright + .30 * dirt + .04 * n2), put(1. - .55 * dirt), put(1 - .55 * dirt))
    if up > .004 and not .5 < at + w + .02 < 2.78: k.ring(at, w + bend * .3, up, .012); k.ring(at + w - .018, .017, up + .006, .008)                                                                           # the bell's lip flares
    elif wide < .03: k.ring(at, w, .004, .004)                                                                                                     # a half-missing collar would leave its empty step


def embers(k, e, hand, at):
    """form 2: the timber split along the grain; deep in the splits it still smoulders"""
    heat = np.clip(.72 + .4 * k.noise(.09, .05), .15, 1); deep, near = np.zeros_like(heat), np.zeros_like(heat); burst = tuple((p - c[1] - x0, p + c[1] + x1, c[5] + side * c[6] / k.rs, .0034) for p, c in zip(at, COLLARS) for side, x0, x1 in ((.55, .05, .15), (-.35, .10, .04)))         # the same splits burst the collars
    for s0, s1, a, wide in burst + ((.08, .62, .75, .0050), (.30, .80, 3.4, .0045), (.62, 1.18, 1.45, .0035), (1.02, 1.74, .55, .0065), (1.10, 1.62, 4.1, .0055), (1.38, 2.02, 1.55, .0045), (1.66, 2.42, .30, .0040), (1.9, 2.5, 5.0, .0055), (2.10, 2.66, 1.30, .0060), (2.30, 2.97, .35, .0045), (2.4, 2.97, 3.3, .005)):
        t = (k.s[0] - s0) / (s1 - s0); path = a + (.16 * line(k, .10) + .06 * line(k, .018) + .022 * line(k, .004)); open_ = np.clip(4 * t * (1 - t), 0, 1) ** .7 * wide * 1.35 * np.clip(.75 + .35 * line(k, .03) + .30 * line(k, .007), .12, 1.6) * ((t > 0) & (t < 1))
        d = np.abs((k.ang - path[None] + np.pi) % (2 * np.pi) - np.pi) * k.rs; on = open_[None] > 1e-4; deep = np.maximum(deep, on * step(1.15 - d / np.maximum(open_, 1e-5)[None])); near = np.maximum(near, on * np.exp(-(d / (.004 + 3 * open_[None])) ** 2))
    small = (1 - step(e / .15)) * near * (1 - .6 * hand)                                                                                        # the heat creeps into the scales beside a split
    k.paint(near * .7, C(.036, .026, .023), .95, 0., .5); k.paint(small, C(.31, .070, .035) * (.4 + .6 * heat)[..., None], 1., 0., .4); k.paint(deep, C(.10, .022, .018) + (EMBER - C(.10, .022, .018)) * (heat * deep ** 2)[..., None], 1., 0., .4)
    k.height += .0004 * near * (1 - deep) - .0048 * deep

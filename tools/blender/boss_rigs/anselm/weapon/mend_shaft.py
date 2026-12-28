"""Anselm's polearm mended. When his sculpt was cut into pieces, everything touching the shaft went to the weapon: in form 2 the fingers of his right hand, his wrist wrap and
cuff, in form 1 scraps of wrap, sleeve and robe; and where the fist had covered it the shaft itself is torn and steps sideways, and it bends like a bow. Here the scraps go back to the body piece they share
an edge with, on that piece's own joint weights, and one straight round shaft with its own maps replaces the torn one. It runs through
the place the sculpt gave it in his right fist and as near as a straight line can to the bent line his clips grip (shen_lib haft_centre), so no clip changes; the blade's end is set
onto it (under 0.05 studs) and the butt cap moves with its end. Then the fingers close on it: open edges of the fist go to its surface, skin that stood inside it comes out.
    python mend_shaft.py OUTDIR [N]  N: the shaft of shafts/sN.py; reads assets/build/grandmaster_shen, writes Shen_P<n>_Game.glb, _Props.glb, _Haft.glb and haft_{color,normal,orm}_p<n>.png; sources are never written
"""
import io, json, os, sys
import numpy as np
from PIL import Image
M = "C:/Users/disha/AsurasPath/"; HERE = os.path.dirname(os.path.abspath(__file__)); TOOLS = os.path.abspath(os.path.join(HERE, "../../.."))
sys.path[:0] = [os.path.join(TOOLS, "shen_import"), os.path.join(TOOLS, "bull_import"), M + "work/boss_rigs/check3"]
SRC = M + "assets/build/grandmaster_shen/Shen_P%d_%s.glb"; GRIP = M + "work/boss_rigs/anselm/weapon/grip%d.npz"
ENDS = {1: (.16, 3.36), 2: (.06, 2.98)}   # the open shaft along the grip line, between collar and butt cap
R = .0865                                 # the sculpt's own shaft radius (haft_axis.py), for finding it
RS = {1: .083, 2: .080}                   # and as it is outside the lumps, slice by slice: the new shaft's
HELD = .5, 2.7                            # where along it his hands go
SIDES, RINGS, W, H = 32, 24, 2048, 512
# bronze bands (place along the grip line, half width, height): raised only outside HELD, where no clip puts a hand; between the hands the metal is let in flush
BANDS = {1: [(.27, .050, .013), (.40, .016, .008), (1.72, .030, 0), (1.80, .009, 0), (2.80, .016, .008), (2.93, .050, .013)], 2: [(.20, .050, .013), (.33, .016, .008), (1.72, .030, 0), (1.80, .009, 0), (2.745, .016, .008), (2.86, .050, .013)]}
assert all(h == 0 or s + w < HELD[0] or s - w > HELD[1] for q in BANDS.values() for s, w, h in q)


class Src:
    """a glb as the two writers want it: json and image(i); pieces as arrays"""
    def __init__(s, path):
        from skinlib import Glb
        g = Glb(path); s.g, s.json, s.pieces = g, g.j, {}
        for nd in g.j["nodes"]:
            if "mesh" in nd:
                p = g.j["meshes"][nd["mesh"]]["primitives"][0]; a = p["attributes"]
                s.pieces[nd["name"]] = [np.array(g.acc(a[k])) for k in ("POSITION", "NORMAL", "TEXCOORD_0")] + [np.array(g.acc(p["indices"])).reshape(-1, 3).astype(int)] + [np.array(g.acc(a[k])) for k in ("JOINTS_0", "WEIGHTS_0") if k in a]
    def image(s, i):
        v = s.json["bufferViews"][s.json["images"][i]["bufferView"]]; o = v.get("byteOffset", 0); return s.g.bin[o:o + v["byteLength"]]
    def bones(s):
        N = s.json["nodes"]; return [{"name": N[j]["name"], "at": N[j].get("translation", [0, 0, 0])} for j in s.json["skins"][0]["joints"]]


class Maps:
    """three pictures as a glb source"""
    def __init__(s, png):
        s.png = png; s.json = {"samplers": [{}], "textures": [{"source": i, "sampler": 0} for i in range(3)], "images": [{"name": n, "mimeType": "image/png"} for n in ("haft_color", "haft_normal", "haft_orm")],
            "materials": [{"name": "haft", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicRoughnessTexture": {"index": 2}}, "normalTexture": {"index": 1}}]}
    def image(s, i): return s.png[i]


key = lambda P: np.round(np.asarray(P, float) / 2e-5).astype(np.int64)


def groups(P, F):
    """connected parts, through split vertices"""
    _, inv = np.unique(key(P), axis=0, return_inverse=True); G = inv.ravel()[F]; par = np.arange(G.max() + 1)
    while True:
        m = par[G].min(1); new = par.copy()
        for k in range(3): np.minimum.at(new, G[:, k], m)
        new = new[new]
        if (new == par).all(): return par[G[:, 0]]
        par = new


def frame(ph):
    line = np.load(GRIP % ph)["line"]; d = line[0] - line[-1]; d /= np.linalg.norm(d); e1 = np.cross(d, [0, 1, 0]); e1 /= np.linalg.norm(e1); e2 = np.cross(d, e1); o = line[-1]
    q = (line - o) @ np.c_[d, e1, e2]; return o, d, e1, e2, np.polyfit(q[:, 0], q[:, 1], 3), np.polyfit(q[:, 0], q[:, 2], 3)


def real_centre(Q, fit, lo, hi):
    """centre of the sculpt's shaft, slice by slice, where at least three quarters of the round is there"""
    K = []
    for a in np.arange(lo, hi, .05):
        q = Q[(Q[:, 0] >= a) & (Q[:, 0] < a + .06), 1:]; best = None
        if len(q) < 20: continue
        for x in np.arange(-.12, .121, .03):
            for y in np.arange(-.12, .121, .03):
                c = np.array([np.polyval(f, a + .03) for f in fit]) + (x, y)
                for _ in range(12):
                    v = q - c; n = np.linalg.norm(v, axis=1); k = np.abs(n - R) < .025
                    if k.sum() < 8: break
                    c = c + np.linalg.lstsq(v[k] / n[k, None], n[k] - R, rcond=None)[0]
                v = q - c; e = np.abs(np.linalg.norm(v, axis=1) - R) < .012; got = (len(np.unique(np.degrees(np.arctan2(*v[e].T)) // 30)), e.sum())
                if best is None or got > best[0]: best = (got, c)
        if best[0][0] >= 9 and np.hypot(*(best[1] - [np.polyval(f, a + .03) for f in fit])) < .06: K.append((a + .03, *best[1]))
    return np.array(K)


def give(body, name, arm, P, N, U, F):
    """faces onto the end of a body piece; each new point takes the blended joint weights of the nearest points of `arm`"""
    B = np.vstack([body[k][0] for k in arm]).astype(float); BJ = np.vstack([body[k][4] for k in arm]).astype(int); BW = np.vstack([body[k][5] for k in arm]).astype(float)
    used, inv = np.unique(F, return_inverse=True); p = P[used]; J, Wt = np.zeros((len(p), 4), int), np.zeros((len(p), 4))
    for i, x in enumerate(p):
        D = np.linalg.norm(B - x, axis=1); n = np.argpartition(D, 4)[:4]; w = 1 / np.maximum(D[n], 1e-6) ** 2; full = np.zeros(BJ.max() + 1); np.add.at(full, BJ[n].ravel(), (BW[n] * w[:, None]).ravel())
        t = np.argsort(-full)[:4]; J[i], Wt[i] = t, full[t] / full[t].sum()
    q = body[name]; m = len(q[0]); body[name] = [np.vstack([q[0], p]), np.vstack([q[1], N[used]]), np.vstack([q[2], U[used]]), np.vstack([q[3], inv.reshape(-1, 3) + m]), np.vstack([q[4], J]).astype(np.uint8), np.vstack([q[5], Wt]).astype(np.float32)]
    assert len(body[name][3]) < 18000, (name, len(body[name][3]))


def close(body, arm, o, X, at0, rs, ph, T, soft=.035):
    """the fist closes on the shaft: a soft push that depends only on the place, so skin stays joined to skin"""
    keys = [k for k in arm if "UpperArm" not in k]; P = np.vstack([body[k][0] for k in keys]).astype(float); n0 = np.cumsum([0] + [len(body[k][0]) for k in keys]); F = np.vstack([body[k][3] + a for k, a in zip(keys, n0)]); old = P.copy()
    _, first, inv = np.unique(key(P), axis=0, return_index=True, return_inverse=True); inv = inv.ravel(); G = inv[F]; E = np.sort(np.vstack([G[:, [0, 1]], G[:, [1, 2]], G[:, [2, 0]]]), 1); u, m = np.unique(E, axis=0, return_counts=True); edge = np.zeros(len(first), bool); edge[u[m == 1].ravel()] = True
    p = P[first]; uv = np.vstack([body[k][2] for k in keys])[first] % 1; c = T[(uv[:, 1] * (T.shape[0] - 1)).astype(int), (uv[:, 0] * (T.shape[1] - 1)).astype(int)]
    own = np.ones(len(p), bool) if ph == 1 else ~(((c[:, 2] > .2) & (c[:, 2] > 1.35 * c[:, 0])) | (c[:, 1] > .3))   # form 2's robe grew together with his fist: blue and gold stay where they are
    for step in range(8):
        q = (p - o) @ X; v = q[:, 1:] - at0(q[:, 0]); r = np.linalg.norm(v, axis=1); near = own & (q[:, 0] > .7) & (q[:, 0] < 1.35)
        want = np.where(edge, rs - .004, rs + .004); src = near & ((edge & (r > want) & (r < rs + .11)) | (~edge & (r < want) & (r > rs * .45))); d = ((want - r)[:, None] * v / np.maximum(r, 1e-6)[:, None])[src]
        if step == 0: print("  P%d fist: %d open edge points up to %.3f off the shaft, %d skin points up to %.3f inside" % (ph, (src & edge).sum(), (r - rs)[src & edge].max(initial=0) * 1.3, (src & ~edge).sum(), (rs - r)[src & ~edge].max(initial=0) * 1.3))
        if not len(d): break
        D = np.exp(-((p[:, None] - p[src][None]) ** 2).sum(2) / (2 * soft ** 2)) if len(p) * len(d) < 6e7 else None
        if D is None: k = np.random.default_rng(step).choice(len(d), int(6e7 / len(p)), replace=False); D = np.exp(-((p[:, None] - p[src][k][None]) ** 2).sum(2) / (2 * soft ** 2)); d = d[k]
        w = D.sum(1); mv = D @ d / np.maximum(w, 1e-9)[:, None] * np.minimum(1, w / 3)[:, None]; p = p + .6 * own[:, None] * (mv[:, :1] * X[:, 1] + mv[:, 1:] * X[:, 2])
    P = p[inv]; print("  P%d fist: moved %.3f studs at most" % (ph, 1.3 * np.linalg.norm(P - old, axis=1).max()))
    for k, i0, i1 in zip(keys, n0, n0[1:]): body[k][0] = P[i0:i1].astype(np.float32)


def noise(rng, along, around):
    """soft noise that joins at its edges; along/around: size of its marks in pixels"""
    fx, fy = np.fft.fftfreq(W) * along, np.fft.fftfreq(H) * around; n = np.fft.ifft2(np.fft.fft2(rng.standard_normal((H, W))) * np.exp(-2 * (fx[None] ** 2 + fy[:, None] ** 2))).real
    return (n - n.mean()) / n.std()


def paint(base, grips, seed, bands=()):
    """lacquered dark hardwood: long pores, a few open streaks, fine scratches, rubbed smooth and a little warmer where the hands go"""
    rng = np.random.default_rng(seed); grain = noise(rng, 260, 2.2); figure = noise(rng, 700, 26); cloud = noise(rng, 160, 90); pore = np.clip(noise(rng, 90, 1.1) - 1.5, 0, 2) / 2
    x = np.linspace(0, 1, W)[None]; worn = np.clip(sum(np.exp(-((x - g) / .075) ** 2) for g in grips) + .25 * cloud, 0, 1) * np.clip(.75 + .25 * figure, 0, 1)
    scratch = np.zeros((H, W))
    for _ in range(150):
        a, b, l, t = rng.integers(W), rng.integers(H), rng.integers(20, 130), rng.uniform(-.35, .35); k = np.arange(l); scratch[(b + (k * t).astype(int)) % H, (a + k) % W] = rng.uniform(.3, 1)
    vein = np.clip(noise(rng, 420, 5) * .7 + figure * .5, -1.5, 2.2); v = 1 + .07 * grain + .13 * cloud - .5 * pore; c = base * v[..., None] + np.clip(vein, 0, 2.2)[..., None] * np.array([.030, .019, .012]) * (1 + .8 * worn[..., None]); c = np.clip(c * (1 + worn[..., None] * np.array([.55, .40, .28])) + scratch[..., None] * .035, 0, 1)
    h = .14 * grain + .22 * figure - 1.6 * pore * (1 - .6 * worn) - .7 * scratch; gx, gy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * .5, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * .5
    gx, gy = gx * .55, gy * .55; metal, edge, seam = (np.zeros((H, W)) for _ in range(3)); ph_ = np.arange(H)[:, None] / H * 2 * np.pi; cut = np.zeros((H, W))
    for at, w, up in bands:      # aged dark bronze: hammered, two turned grooves and a row of cut notches on the wide ones, bare metal on the rims
        q = np.abs(x - at) / w; q = np.repeat(q, H, 0) + .02 * cloud; k = q < 1; metal[k] = 1; edge = np.maximum(edge, np.exp(-((q - .97) / .10) ** 2) * k); seam = np.maximum(seam, np.exp(-((q - 1.06) / .07) ** 2) * (q >= 1))
        if w * W > 12: cut = np.maximum(cut, k * np.maximum(np.exp(-((q - .68) / .06) ** 2), (q < .5) * (np.cos(ph_ * 26 + 2.2 * np.sign(x - at) * q) > .45)))
    dent = noise(rng, 14, 14); mh = metal * (.5 * dent - 2.2 * cut); gx, gy = gx * (1 - .8 * metal) + (np.roll(mh, -1, 1) - np.roll(mh, 1, 1)) * .22, gy * (1 - .8 * metal) + (np.roll(mh, -1, 0) - np.roll(mh, 1, 0)) * .22
    n = np.stack([-gx, gy, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    rough = np.clip(.46 + .05 * grain + .06 * cloud + .28 * pore - .13 * worn + .18 * scratch, .22, .9); rub = np.clip(edge * (.7 + .4 * cloud) + .18 * np.clip(dent, 0, 2), 0, 1); tone = np.array([.30, .215, .125])[None, None] * (1 + .14 * cloud[..., None]) * (1 - .62 * cut[..., None]); tone = tone + rub[..., None] * (np.array([.70, .54, .32]) - tone)
    c = np.where(metal[..., None] > 0, tone, c * (1 - .7 * seam[..., None])); rough = np.where(metal > 0, np.clip(.50 + .07 * cloud + .22 * cut - .20 * rub, .25, .85), rough); orm = np.stack([(1 - .35 * pore) * (1 - .55 * cut * metal) * (1 - .5 * seam), rough, metal], -1)
    out = []
    for a in (c, n * .5 + .5, orm):
        f = io.BytesIO(); Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(f, "png"); out.append(f.getvalue())
    return out


def build(ph, out, idea=None):
    """idea: one Shaft of shafts/base.py; without it the bronze bands above and paint()"""
    import glb, build_game
    props, game = Src(SRC % (ph, "Props")), Src(SRC % (ph, "Game")); body = game.pieces; o, d, e1, e2, f1, f2 = frame(ph); lo, hi = ENDS[ph]; X = np.c_[d, e1, e2]
    im = [i for i, x in enumerate(props.json["images"]) if "diffuse" in x["name"]][0]; T = np.asarray(Image.open(io.BytesIO(props.image(im))).convert("RGB")) / 255.
    names = [k for k in props.pieces if "Weapon" in k]; off = np.cumsum([0] + [len(props.pieces[k][0]) for k in names]); P, N, U = (np.vstack([props.pieces[k][i] for k in names]).astype(float) for i in range(3))
    F = np.vstack([props.pieces[k][3] + a for k, a in zip(names, off)]); of = np.concatenate([[k] * len(props.pieces[k][3]) for k in names]); Q = (P - o) @ X; K = real_centre(Q, (f1, f2), lo, hi)
    v = Q[:, 1:] - np.stack([np.interp(Q[:, 0], K[:, 0], K[:, i]) for i in (1, 2)], 1); r = np.linalg.norm(v, axis=1)
    fn = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]); fn /= np.linalg.norm(fn, axis=1, keepdims=True) + 1e-12; vf = v[F].mean(1); vf /= np.linalg.norm(vf, axis=1, keepdims=True); out_ = (fn @ e1) * vf[:, 0] + (fn @ e2) * vf[:, 1]
    uv = U[F].mean(1) % 1; col = T[(uv[:, 1] * (T.shape[0] - 1)).astype(int), (uv[:, 0] * (T.shape[1] - 1)).astype(int)]; dark = col.max(1) < .30
    s = Q[F][:, :, 0]; open_ = ((s > lo) & (s < hi)).any(1); near = ((s > lo - .1) & (s < hi + .1)).any(1); rf = r[F].max(1); wood = (rf < R + .014) | ((rf < R + .035) & (out_ > .9))
    gone = wood & (open_ | (near & dark)); stray = open_ & ~wood
    # each stray part back to the body piece it shares most points with
    at = {}
    for k in body:
        for q in map(tuple, np.unique(key(body[k][0]), axis=0)): at.setdefault(q, []).append(k)
    G = F[stray]; part = groups(P, G); kk = key(P); arm = [k for k in body if any(x in k for x in ("_RightHand", "_RightLowerArm", "_RightUpperArm"))]; changed = {}
    for u in np.unique(part):
        g = G[part == u]; hit = {}
        for q in np.unique(g):
            for k in at.get(tuple(kk[q]), ()): hit[k] = hit.get(k, 0) + 1
        if not hit: print("  P%d dropped: %d faces of loose wood or cap at s %.2f to %.2f" % (ph, len(g), Q[g][:, :, 0].min(), Q[g][:, :, 0].max())); continue
        k = max(hit, key=hit.get); give(body, k, arm if k in arm else [k], P, N, U, g); changed[k] = changed.get(k, 0) + len(g)
    print("  P%d back to the body:" % ph, changed)
    # the new shaft
    a, b = lo - .12, hi + .12; cuts = [s_ + k * w_ + j for s_, w_, h_ in BANDS[ph] if h_ for k, j in ((-1, 0), (-1, .006), (1, -.006), (1, 0))] if idea is None else idea.cuts(); t = np.unique(np.r_[np.linspace(a, b, RINGS + 1), cuts, (a + b) / 2]); real = lambda e: np.array([np.interp(e, K[:, 0], K[:, i]) for i in (1, 2)]); grip = lambda e: np.stack([np.polyval(f1, e), np.polyval(f2, e)], -1); rs = RS[ph]
    fist, head, far = K[(K[:, 0] > .6) & (K[:, 0] < .95)], K[K[:, 0] < .95], np.arange(1.3, 2.75, .1); hs = np.polyfit(head[:, 0], head[:, 1:], 1)[0]; line = lambda e, q: q[:2] + np.outer(e, q[2:])
    A_ = lambda e, w: np.c_[np.ones_like(e), e] * w; M_ = np.vstack([A_(fist[:, 0], 3 / len(fist) ** .5), A_(far, 1 / len(far) ** .5), [[0, .7]]]); y = np.vstack([fist[:, 1:] * 3 / len(fist) ** .5, grip(far) / len(far) ** .5, .7 * hs[None]])
    fit = np.linalg.lstsq(M_, y, rcond=None)[0].ravel(); way = fit[2:]; at0 = lambda e: line(np.atleast_1d(e), fit)
    n_ = lambda v: 1.3 * np.linalg.norm(np.atleast_2d(v), axis=1).max(); print("  P%d straight shaft: fist %.3f, far grip %.3f, blade end moves %.3f, butt %.3f studs" % (ph, n_(at0(fist[:, 0]) - fist[:, 1:]), n_(at0(far) - grip(far)), n_(at0(lo) - real(lo)), n_(at0(hi) - real(hi))))
    c = o + np.c_[t, at0(t)] @ X.T; close(body, arm, o, X, at0, rs, ph, T)
    tan = np.gradient(c, axis=0); tan /= np.linalg.norm(tan, axis=1, keepdims=True); x1 = e1 - (tan @ e1)[:, None] * tan; x1 /= np.linalg.norm(x1, axis=1, keepdims=True); x2 = np.cross(tan, x1)
    w = np.arange(SIDES + 1) * 2 * np.pi / SIDES; nr = np.cos(w)[None, :, None] * x1[:, None] + np.sin(w)[None, :, None] * x2[:, None]; w_ = np.clip((np.maximum(lo - t, t - hi) + .25) / .25, 0, 1); seat = rs + (.0885 - rs) * w_ * w_ * (3 - 2 * w_)   # a little fuller under the gold, so its uneven lips lie on wood
    if idea is not None: seat = seat + idea.out(t)
    for s_, w_, h_ in BANDS[ph] if idea is None else ():
        if h_: seat = seat + h_ * np.clip((w_ - np.abs(t - s_)) / .006, 0, 1)
    flat = nr; nr = flat - np.gradient(seat, t)[:, None, None] * tan[:, None]; nr /= np.linalg.norm(nr, axis=2, keepdims=True)
    hp = (c[:, None] + seat[:, None, None] * flat).reshape(-1, 3)
    hu = np.stack(np.meshgrid((t - a) / (b - a), np.arange(SIDES + 1) / SIDES, indexing="ij"), -1).reshape(-1, 2); i, j = (x.ravel() for x in np.meshgrid(np.arange(len(t) - 1), np.arange(SIDES), indexing="ij")); n0 = i * (SIDES + 1) + j; n1 = n0 + SIDES + 1
    hf = np.vstack([np.c_[n0, n1, n1 + 1], np.c_[n0, n1 + 1, n0 + 1]]); q = np.cross(hp[hf[0, 1]] - hp[hf[0, 0]], hp[hf[0, 2]] - hp[hf[0, 0]])
    if q @ nr.reshape(-1, 3)[hf[0, 0]] < 0: hf = hf[:, ::-1]
    if idea is not None:   # its maps hold the shaft in two halves, one above the other: the ring in the middle is there twice, once for each
        m = int(np.argmin(abs(t - (a + b) / 2))); n = SIDES + 1; half = np.r_[np.zeros((m + 1) * n), np.ones((len(t) - m) * n)]; ix = np.r_[np.arange((m + 1) * n), np.arange(m * n, len(t) * n)]
        hf = np.where((hf.min(1) >= m * n)[:, None], hf + n, hf); hp, nr, hu = hp[ix], nr.reshape(-1, 3)[ix], hu[ix]; hu = np.c_[hu[:, 0] * 2 - half, (hu[:, 1] + half) / 2]
        assert np.linalg.norm(hp[hf].max(1) - hp[hf].min(1), axis=1).max() < .3 and np.ptp(hu[hf][:, :, 1], axis=1).max() < .05
    z = np.load(GRIP % ph); at_s = lambda p: ((p - o) @ d - a) / (b - a); base = np.median(col[gone & dark], axis=0); print("  P%d wood colour %s, shaft %d faces, removed %d torn faces" % (ph, base.round(3), len(hf), gone.sum()))
    png = idea.maps() if idea is not None else paint(base, [at_s(z["palm"]), at_s(z["palm"]) + (.32 if at_s(z["palm"]) < .5 else -.32)], 11, [((s_ - a) / (b - a), w_ / (b - a), h_) for s_, w_, h_ in BANDS[ph]])   # the second worn place: where his other hand holds it
    keep = ~(gone | stray); rest = []
    for k, i0, i1 in zip(names, off, off[1:]):
        f = F[(of == k) & keep] - i0; same = len(f) == len(props.pieces[k][3]); q = props.pieces[k]
        if same: rest.append((k, q[0] + X @ np.r_[0, at0(lo)[0] - real(lo)], *q[1:4]))
        else:
            used, inv = np.unique(f, return_inverse=True); p, n = q[0][used].astype(float), q[1][used].astype(float); cap = Q[used + i0, 0] > hi - .3
            m = K[-6:]; old_way = np.array([1, *np.polyfit(m[:, 0], m[:, 1:], 1)[0]]) @ X.T; new_way = np.array([1, *way]) @ X.T; old_way, new_way = (x / np.linalg.norm(x) for x in (old_way, new_way)); ax = np.cross(old_way, new_way)
            A = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]]); T_ = np.eye(3) + A + A @ A / (1 + old_way @ new_way); was = o + X @ np.r_[hi, real(hi)]; now = o + X @ np.r_[hi, at0(hi)[0]]
            p[cap] = (p[cap] - was) @ T_.T + now; n[cap] = n[cap] @ T_.T; p[~cap] += X @ np.r_[0, at0(lo)[0] - real(lo)]; rest.append((k, p, n, q[2][used], inv.reshape(-1, 3)))
        print("  P%d %s: %s" % (ph, k, "only moved" if same else "%d of %d faces kept" % (len(f), len(q[3]))))
    others = [(k, *props.pieces[k][:4]) for k in props.pieces if k not in names]; os.makedirs(out, exist_ok=True)
    build_game.write_skinned(out + "/Shen_P%d_Game.glb" % ph, game, [(k, *body[k]) for k in body], game.bones()); glb.write(out + "/Shen_P%d_Props.glb" % ph, props, rest + others)
    glb.write(out + "/Shen_P%d_Haft.glb" % ph, Maps(png), [("Shen%d_Haft" % ph, hp, nr.reshape(-1, 3), hu, hf)])
    for n, b_ in zip(("color", "normal", "orm"), png): open(out + "/haft_%s_p%d.png" % (n, ph), "wb").write(b_)
    # the mend must keep every point of every old piece and every joint
    new = Src(out + "/Shen_P%d_Game.glb" % ph); old = Src(SRC % (ph, "Game")); assert [x["name"] for x in new.bones()] == [x["name"] for x in old.bones()] and list(new.pieces) == list(old.pieces)
    for k in old.pieces:
        for x, y in zip(old.pieces[k], new.pieces[k]): assert (len(x) <= len(y)) and (k in changed or len(x) == len(y)) and ((x == y[:len(x)]).all() or x is old.pieces[k][0] and np.linalg.norm(x - y[:len(x)], axis=1).max() < .13 and k in arm), k
    json.dump({"back_to_body": changed, "shaft_faces": len(hf), "weapon_pieces_changed": [k for (k, *q) in rest if len(q[3]) != len(props.pieces[k][3])]}, open(out + "/mend_p%d.json" % ph, "w"), indent=1)


if __name__ == "__main__":
    ideas = [None, None]
    if len(sys.argv) > 2:
        sys.path.insert(0, os.path.join(HERE, "shafts")); import base; ideas = base.load(sys.argv[2])[1]; bad = [x for k in ideas for x in k.check()]; assert not bad, bad
    for ph in (1, 2): build(ph, os.path.abspath(sys.argv[1]), ideas[ph - 1])

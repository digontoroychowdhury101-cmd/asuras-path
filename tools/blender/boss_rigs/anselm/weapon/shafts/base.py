"""One base for several shafts for Anselm's polearm. An idea is shafts/sN.py with NAME and make(k); k (class Shaft) holds the unrolled shaft as pictures to fill in.
    python shafts/base.py N OUT.jpg         takes its own place at slot.py's gate; check, then both forms lit: whole at game size, whole, blade end, right hand, middle, butt
Lengths are rig units (1 unit = 1.3 studs). s runs along the shaft from the blade's collar to the butt cap, ang round it. Relief is real: `height` is in rig units and gives the bumps.
"""
import importlib.util, io, os, sys, time
import numpy as np
from PIL import Image
sys.dont_write_bytecode = True; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.dirname(HERE))


def gate(path="C:/Users/disha/AsurasPath/work/orch_v/slot.py"):
    """at most two heavy scripts at once on this PC: takes one of slot.py's places for as long as this program lives. So do not call these scripts through slot.py as well"""
    if not os.path.exists(path): return                 # in the cloud
    q = importlib.util.spec_from_file_location("slot", path); m = importlib.util.module_from_spec(q); q.loader.exec_module(m); end = time.time() + 100
    while time.time() < end:
        held = m.take() if m.shutil.disk_usage("C:/").free > 5e9 else None
        if held: return held
        time.sleep(2)
    print("both places taken or under 5 GB of disk free: call again"); sys.exit(75)


PLACE = gate()
W, H = 4096, 1024                                    # unrolled: along, round. Packed as two halves into one 2048 x 2048 picture
ENDS, RS, HELD = {1: (.16, 3.36), 2: (.06, 2.98)}, {1: .083, 2: .080}, (.5, 2.7)   # as in mend_shaft.py; between HELD his hands slide: nothing there stands out more than FLUSH
FLUSH, HAND = .004, {1: (.72, 1.12), 2: (.72, 1.12)}  # where the right fist covers it in the resting pictures


class Shaft:
    def __init__(k, ph, seed=1):
        k.ph, k.rs, (k.lo, k.hi) = ph, RS[ph], ENDS[ph]; k.a, k.b = k.lo - .12, k.hi + .12; k.L = k.b - k.a; k.rng = np.random.default_rng(seed * 10 + ph)
        f = np.float32; k.s = np.linspace(k.a, k.b, W, dtype=f)[None]; k.ang = ((np.arange(H)[:, None] + .5) / H * 2 * np.pi).astype(f); k.round = 2 * np.pi * k.rs
        k.color = np.full((H, W, 3), .05, f); k.height, k.metal, k.ao = np.zeros((H, W), f), np.zeros((H, W), f), np.ones((H, W), f); k.rough = np.full((H, W), .5, f); k.rings = []
    def noise(k, along, around):
        """soft noise, mean 0, spread 1, marks of this size in rig units, joins round the shaft"""
        fx, fy = np.fft.fftfreq(W) * along * W / k.L, np.fft.rfftfreq(H) * around * H / k.round; n = np.fft.rfft2(k.rng.standard_normal((W, H)))
        n = np.fft.irfft2(n * np.exp(-2 * np.pi * (fx[:, None] ** 2 + fy[None] ** 2)), s=(W, H)).T; return ((n - n.mean()) / n.std()).astype(np.float32)
    def band(k, at, half, soft=.004):
        """1 inside at +- half, 0 outside, edge `soft` wide"""
        return np.repeat(np.clip((half - np.abs(k.s - at)) / soft + .5, 0, 1), H, 0)
    def paint(k, mask, color=None, rough=None, metal=None, ao=None):
        """lay a material over the picture where mask (0..1) says; each value a number or a picture"""
        m = np.clip(mask, 0, 1).astype(np.float32)
        if color is not None: k.color = k.color + m[..., None] * (np.asarray(color, np.float32) - k.color)
        for n, v in (("rough", rough), ("metal", metal), ("ao", ao)):
            if v is not None: setattr(k, n, getattr(k, n) + m * (v - getattr(k, n)))
    def ring(k, at, half, up, bevel=.008):
        """real raised ring in the mesh. Between HELD at most FLUSH"""
        k.rings.append((at, half, up, bevel))
    def out(k, s):
        """how far the mesh stands out at s"""
        return np.max([np.zeros_like(s)] + [h * np.clip((w - np.abs(s - at)) / b, 0, 1) for at, w, h, b in k.rings], 0)
    def cuts(k): return [at + i * w + j * i for at, w, h, b in k.rings for i in (-1, 1) for j in (0, -b)]
    def normal(k):
        gx = (np.roll(k.height, -1, 1) - np.roll(k.height, 1, 1)) / 2 * W / k.L; gy = (np.roll(k.height, -1, 0) - np.roll(k.height, 1, 0)) / 2 * H / k.round; gx[:, [0, -1]] = 0
        n = np.stack([-gx, -gy, np.ones_like(gx)], -1); return n / np.linalg.norm(n, axis=-1, keepdims=True)
    def maps(k):
        """colour, normal (green up the picture, as mend_shaft), orm, each 2048 x 2048: near half of the shaft above, far half below"""
        n = k.normal() * (1, -1, 1); pack = lambda p: np.vstack([p[:, :W // 2], p[:, W // 2:]]); out = []
        for p in (k.color, n * .5 + .5, np.stack([k.ao, k.rough, k.metal], -1)):
            f = io.BytesIO(); Image.fromarray((np.clip(pack(p), 0, 1) * 255 + .5).astype(np.uint8)).save(f, "png"); out.append(f.getvalue())
        return out
    def check(k):
        bad = []
        for at, w, h, b in k.rings:
            if h > FLUSH + 1e-6 and at + w > HELD[0] and at - w < HELD[1]: bad.append("ring at %.2f stands %.3f out where his hands slide (limit %.3f)" % (at, h, FLUSH))
            if h > .03: bad.append("ring at %.2f stands %.3f out (limit .030)" % (at, h))
            if at - w < k.lo or at + w > k.hi: bad.append("ring at %.2f runs under the collar or the cap" % at)
        for n in ("color", "height", "rough", "metal", "ao"):
            v = getattr(k, n)
            if v.shape[:2] != (H, W) or not np.isfinite(v).all(): bad.append(n + " has a wrong shape or holes")
        seam = np.abs(k.color[0] - k.color[-1]).mean(); usual = np.abs(np.diff(k.color, axis=0)).mean()
        if seam > 4 * usual + .004: bad.append("a seam runs along the shaft: %.4f against %.4f" % (seam, usual))
        tri = 2 * 32 * (25 + len(k.cuts()))
        if tri > 9000: bad.append("%d triangles" % tri)
        lum = k.color.mean(); 
        if lum > .30: bad.append("too bright: mean %.2f" % lum)
        return bad


LIGHTS = (((-.45, .75, .55), (1, .93, .84), 2.6), ((.75, .25, .6), (.75, .85, 1), .7), ((.35, .8, -.5), (.85, .9, 1), 1.6))


def draw(k, s0, s1, px, turn=.9, tall=None):
    """the shaft seen straight on between s0 and s1, px pixels a unit, lit like the test pictures"""
    w = int((s1 - s0) * px); h = tall or int(.30 * px); S = s0 + (np.arange(w) + .5) / px; r = k.rs + k.out(S); slope = np.gradient(r, S) if w > 2 else 0 * r; y = (h / 2 - np.arange(h) - .5)[:, None] / px / r[None]
    inside = np.abs(y) < 1; yy = np.clip(y, -.9999, .9999); th = (np.arcsin(yy) + turn) % (2 * np.pi); i = (th / 2 / np.pi * H).astype(int) % H; j = np.broadcast_to(np.clip(((S - k.a) / k.L * W).astype(int), 0, W - 1), i.shape)
    nm = k.normal()[i, j]; N0 = np.stack([np.broadcast_to(-slope, yy.shape), yy, np.sqrt(1 - yy ** 2)], -1); T = np.array([1., 0, 0]); B = np.stack([0 * yy, np.sqrt(1 - yy ** 2), -yy], -1)
    N = nm[..., :1] * T + nm[..., 1:2] * B + nm[..., 2:] * N0; N /= np.linalg.norm(N, axis=-1, keepdims=True); lin = lambda c: np.clip(c, 0, 1) ** 2.2; c = lin(k.color[i, j]); ro = np.clip(k.rough[i, j], .08, 1); m = k.metal[i, j][..., None]; ao = k.ao[i, j][..., None]
    F0 = .04 * (1 - m) + c * m; dif = c * (1 - m); V = np.array([0, 0, 1.]); nv = np.clip(N @ V, .05, 1); a2 = ro ** 4; out = np.zeros(c.shape)
    for d, col, e in LIGHTS:
        l = np.array(d) / np.linalg.norm(d); hv = (l + V) / np.linalg.norm(l + V); nl, nh, vh = np.clip(N @ l, 0, 1), np.clip(N @ hv, 0, 1), max(hv @ V, 0); D = a2 / (np.pi * (nh ** 2 * (a2 - 1) + 1) ** 2); kk = (ro + 1) ** 2 / 8
        spec = D * .25 / ((nl * (1 - kk) + kk) * (nv * (1 - kk) + kk)); out += ((dif / np.pi + (F0 + (1 - F0) * (1 - vh) ** 5) * np.minimum(spec, 12)[..., None]) * nl[..., None] * np.array(col) * e)
    R = 2 * (N @ V)[..., None] * N - V; sky = (.22 + .30 * np.clip(R[..., 1], -1, 1) + .55 * np.exp(-((R[..., 1] - .62) / np.maximum(.10, ro * .55)) ** 2))[..., None] * np.array([.95, 1, 1.08]); out += ao * (dif * (.30 + .14 * N[..., 1:2]) + (F0 + (1 - F0) * .25 * (1 - nv[..., None]) ** 5 * (1 - ro[..., None])) * np.clip(sky, 0, None))
    bg = lin(np.array([.52, .54, .57])); img = np.where(inside[..., None], out, bg); return Image.fromarray((np.clip(img, 0, 1) ** (1 / 2.2) * 255 + .5).astype(np.uint8))


def sheet(shafts, name=""):
    """both forms: whole (with its true size in the player's picture at the left end), blade end, right hand, middle, butt"""
    rows = []
    for k in shafts:
        whole = draw(k, k.lo, k.hi, 1900 / (k.hi - k.lo), tall=130); far = draw(k, k.lo, k.hi, 660 / (k.hi - k.lo)).resize((220, 20), Image.LANCZOS); whole.paste(far, (0, 0)); rows.append(whole); row = Image.new("RGB", (1900, 300)); x = 0
        for s0, s1 in ((k.lo, k.lo + .42), (.72, 1.14), (1.55, 1.97), (k.hi - .42, k.hi)):
            p = draw(k, s0, s1, 470 / (s1 - s0), tall=300); row.paste(p, (x, 0)); x += 476
        rows.append(row)
    S = Image.new("RGB", (1900, sum(r.height + 6 for r in rows)), (20, 20, 20)); y = 0
    for r in rows: S.paste(r, (0, y)); y += r.height + 6
    return S


def load(n):
    import importlib.util
    q = importlib.util.spec_from_file_location("shaft%s" % n, os.path.join(HERE, "s%s.py" % n)); m = importlib.util.module_from_spec(q); q.loader.exec_module(m); out = []
    for ph in (1, 2): k = Shaft(ph, int(n) + 1); m.make(k); out.append(k)
    return m.NAME, out


if __name__ == "__main__":
    name, ks = load(sys.argv[1]); print(name)
    for k in ks: print("form %d:" % k.ph, "; ".join(k.check()) or "ok, %d rings, mean colour %.3f" % (len(k.rings), k.color.mean()))
    if len(sys.argv) > 2: sheet(ks, name).save(sys.argv[2], quality=92)

"""Anselm's glaive after splice.py: the wood that was sewn in gets its own painting, in which colour, roughness and relief run over every seam
without a step, and the whole glaive gets a small picture of its own (until now it used 3 to 4 % of the big one it shares with his body).
Called by splice.main; `python shaft_paint.py` runs the self-test."""
import io, json, struct, sys
import numpy as np
from PIL import Image

PX = 2.0                      # the new stretch is painted with twice the points of the old wood, so that sampling it again costs nothing
SIZE = 1024


def pictures(src):
    b = open(src, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); r = {}
    for m in j["images"]: v = j["bufferViews"][m["bufferView"]]; r[m["name"]] = np.asarray(Image.open(io.BytesIO(b[28 + n + v.get("byteOffset", 0):][:v["byteLength"]])).convert("RGB")).astype(float) / 255
    return r


def sample(T, uv):
    H, W = T.shape[:2]; x, y = uv[:, 0] % 1 * W - .5, uv[:, 1] % 1 * H - .5; i, j = np.floor(x).astype(int), np.floor(y).astype(int); a, b = (x - i)[:, None], (y - j)[:, None]
    g = lambda q, p: T[q.clip(0, H - 1), p.clip(0, W - 1)]; return (g(j, i) * (1 - a) + g(j, i + 1) * a) * (1 - b) + (g(j + 1, i) * (1 - a) + g(j + 1, i + 1) * a) * b


def angles(P, F):
    """angle round the shaft for each corner, without a jump inside a face"""
    t = np.arctan2(P[F][:, :, 2], P[F][:, :, 1]); return t[:, :1] + np.angle(np.exp(1j * (t - t[:, :1])))


def frame(P, UV):
    """where the picture's own right and up lie on each face"""
    a, b = P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]; p, q = UV[:, 1] - UV[:, 0], UV[:, 2] - UV[:, 0]; d = p[:, 0] * q[:, 1] - p[:, 1] * q[:, 0]; s = np.where(d < 0, -1, 1)[:, None]; T = (a * q[:, 1:] - b * p[:, 1:]) * s; B = -(b * p[:, :1] - a * q[:, :1]) * s; return T, B


def unroll(m, maps, lo, hi, w, h):
    """colour, roughness and relief of the outer skin on a sheet: across along the shaft, down round it (h rows = one turn)"""
    P, F = m["P"], m["F"]; k = np.flatnonzero((P[F][:, :, 0].max(1) > lo - .02) & (P[F][:, :, 0].min(1) < hi + .02)); f = F[k]; A = angles(P, f); X = (P[f][:, :, 0] - lo) / (hi - lo) * w - .5; Y = (A + np.pi) / (2 * np.pi) * h - .5; T, B = frame(P[f], m["U"][f]); out = np.zeros((h, w, 9)); hit = np.zeros((h, w), bool); N = maps["texture_normal"]; C = maps["texture_diffuse"]; R = maps["texture_metallic-texture_roughness"]
    for t in range(len(f)):
        x, y = X[t], Y[t]; i = np.arange(int(np.ceil(x.min() - 1e-6)), int(np.floor(x.max() + 1e-6)) + 1); i = i[(i >= 0) & (i < w)]; j = np.arange(int(np.ceil(y.min() - 1e-6)), int(np.floor(y.max() + 1e-6)) + 1); d = (x[1] - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (y[1] - y[0])
        if not len(i) or not len(j) or abs(d) < 1e-12: continue
        gx, gy = (g.ravel() for g in np.meshgrid(i, j)); b1 = ((gx - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (gy - y[0])) / d; b2 = ((x[1] - x[0]) * (gy - y[0]) - (gx - x[0]) * (y[1] - y[0])) / d; b = np.c_[1 - b1 - b2, b1, b2]; ok = (b > -1e-6).all(1)
        if not ok.any(): continue
        b, gx, gy = b[ok], gx[ok], gy[ok] % h; uv = b @ m["U"][f[t]]; n = b @ m["N"][f[t]]; n /= np.linalg.norm(n, axis=1, keepdims=True); own = lambda v: (lambda q: q / np.maximum(np.linalg.norm(q, axis=1, keepdims=True), 1e-12))(v - n * (n @ v)[:, None]); z = sample(N, uv) * 2 - 1; world = own(T[t]) * z[:, :1] + own(B[t]) * z[:, 1:2] + n * z[:, 2:]
        tx = own(np.array([1., 0, 0])); down = np.cross(np.array([1., 0, 0]), n); up = own(np.zeros(3)) * 0 - down; loc = np.stack([(world * tx).sum(1), (world * up).sum(1), (world * n).sum(1)], 1); out[gy, gx] = np.c_[sample(C, uv), sample(R, uv), loc]; hit[gy, gx] = True
    assert hit.mean() > .97, ("the skin leaves gaps on the sheet", hit.mean())
    if not hit.all(): from scipy.ndimage import distance_transform_edt as edt; i = edt(~hit, return_distances=False, return_indices=True); out = out[tuple(i)]
    return out


def soften(S, cuts, near, wide):
    """at each cut both sides meet half way (at the first and last cut the old wood keeps its own look), and the change fades out over the piece"""
    from scipy.ndimage import gaussian_filter1d
    out = S.copy(); g = lambda q: gaussian_filter1d(q, 1.5, axis=0, mode="wrap"); left = lambda c: g(S[:, c - near:c].mean(1)); right = lambda c: g(S[:, c:c + near].mean(1)); last = len(cuts) - 1
    for i in range(last):
        a, b = cuts[i], cuts[i + 1]; want = [left(a) if i == 0 else (left(a) + right(a)) / 2, right(b) if i + 1 == last else (left(b) + right(b)) / 2]; x = (np.arange(a, b) + .5 - a) / (b - a); f = lambda q: (.5 + .5 * np.cos(np.pi * np.clip(q, 0, 1)))[None, :, None]; out[:, a:b] = S[:, a:b] + (want[0] - right(a))[:, None] * f(x) + (want[1] - left(b))[:, None] * f(1 - x)
    flat = out.copy()
    for i in range(last):
        for at, side in ((cuts[i], 1), (cuts[i + 1], -1)):      # the last few points before a seam dissolve into the picture beyond it, turned back at the seam
            for q in range(wide):
                i_, j_ = (at + q, at - 1 - q) if side > 0 else (at - 1 - q, at + q); u = .5 * (1 - q / wide) if at not in (cuts[0], cuts[-1]) else 1 - (q + .5) / wide; out[:, i_] = out[:, i_] * (1 - u) + flat[:, j_] * u
    return out


def repack(m, maps, strip, face):
    """every painted island moves, unturned and in its own size, into a picture of SIZE; the new stretch comes as one more island"""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    H = maps["texture_diffuse"].shape[0]; F, U = m["F"], m["U"].copy() % 1; pad = 4; k = np.unique(np.round(U[F.ravel()], 6), axis=0, return_inverse=True)[1].ravel().reshape(-1, 3); old = ~face; q = k[old]; n = k.max() + 1; l = connected_components(coo_matrix((np.ones(q.size), (q.ravel(), np.roll(q, 1, 1).ravel())), (n, n)))[1][q[:, 0]]; l = np.unique(l, return_inverse=True)[1]; uv = U[F[old]] * H; c = l.max() + 1; lo, hi = np.full((c, 2), 9e9), np.zeros((c, 2)); np.minimum.at(lo, l, uv.min(1)); np.maximum.at(hi, l, uv.max(1)); lo = np.floor(lo).astype(int) - pad; hi = np.ceil(hi).astype(int) + pad
    box = [(hi[i, 1] - lo[i, 1], hi[i, 0] - lo[i, 0], i) for i in range(c)] + [(strip.shape[0], strip.shape[1], -1)]; box.sort(reverse=True); place, x, y, row = {}, 0, 0, 0
    for h, w, i in box:
        if x + w > SIZE: x, y, row = 0, y + row, 0
        place[i] = (x, y); x += w; row = max(row, h)
    assert y + row <= SIZE, ("does not fit", y + row, c); new = {}
    for name, ch in (("texture_diffuse", slice(0, 3)), ("texture_metallic-texture_roughness", slice(3, 6)), ("texture_normal", slice(6, 9))):
        T = maps[name]; fill = np.array([.5, .5, 1.]) if name == "texture_normal" else T[(U[F[old]].reshape(-1, 2)[:, 1] * (H - 1)).astype(int), (U[F[old]].reshape(-1, 2)[:, 0] * (H - 1)).astype(int)].mean(0); I = np.tile(fill, (SIZE, SIZE, 1))
        for i in range(c): X, Y = place[i]; a, b = np.arange(lo[i, 0], hi[i, 0]).clip(0, H - 1), np.arange(lo[i, 1], hi[i, 1]).clip(0, H - 1); I[Y:Y + len(b), X:X + len(a)] = T[np.ix_(b, a)]
        X, Y = place[-1]; s = strip[:, :, ch]; s = s / np.linalg.norm(s, axis=2, keepdims=True) * .5 + .5 if name == "texture_normal" else s; I[Y:Y + s.shape[0], X:X + s.shape[1]] = s; o = io.BytesIO(); Image.fromarray((I.clip(0, 1) * 255 + .5).astype("u1")).save(o, "PNG"); new[name] = o.getvalue()
    corner = np.zeros((len(F), 3, 2)); corner[old] = (uv + (np.array([place[i] for i in range(c)]) - lo)[l][:, None]) / SIZE; print("  own picture %d: %d islands, filled down to row %d" % (SIZE, c, y + row)); return new, corner, place[-1]


def paint(m, src, cuts, maps=None):
    maps = maps or pictures(src); P, F = m["P"], m["F"]; c = P[F].mean(1); A, B = cuts[0], cuts[-1]; face = (c[:, 0] > A) & (c[:, 0] < B); T = P[F[~face & (c[:, 0] > B) & (c[:, 0] < B + .4)]]; uv = m["U"][F[~face & (c[:, 0] > B) & (c[:, 0] < B + .4)]] * maps["texture_diffuse"].shape[0]
    area = lambda q: np.linalg.norm(np.cross(np.c_[q[:, 1] - q[:, 0], np.zeros((len(q), 3 - q.shape[2]))], np.c_[q[:, 2] - q[:, 0], np.zeros((len(q), 3 - q.shape[2]))]), axis=1).sum(); px = PX * np.sqrt(area(uv) / area(T)); h = int(round(2 * np.pi * .085 * px)); edge = 28; L = B - A; w = int(round(L * px)); lo, hi = A - edge * L / w, B + edge * L / w; S = unroll(m, maps, lo, hi, w + 2 * edge, h); at = [int(round((x - lo) / (hi - lo) * S.shape[1])) for x in cuts]; Z = soften(S, at, 6, 24 if 48 < (at[1] - at[0]) else 6)
    step = lambda q: [round(float(np.abs(q[:, x - 3:x].mean(1) - q[:, x:x + 3].mean(1))[:, :3].mean() * 255), 1) for x in at]; print("  colour step at the seams, of 255: before", step(S), "after", step(Z)); turn = h // 6; Z = np.vstack([Z[-turn:], Z, Z[:turn]]); images, corner, (X, Y) = repack(m, maps, Z, face); a = angles(P, F[face]); a -= 2 * np.pi * np.round((a.mean(1, keepdims=True)) / (2 * np.pi)); corner[face] = np.stack([(P[F[face]][:, :, 0] - lo) / (hi - lo) * (w + 2 * edge) + X, (a + np.pi) / (2 * np.pi) * h + turn + Y], 2) / SIZE
    i = F.ravel(); m2 = dict(P=P[i], N=m["N"][i], U=corner.reshape(-1, 2), F=np.arange(len(i)).reshape(-1, 3), part=m["part"]); m2["steps"] = (step(S), step(Z)); return m2, images


if __name__ == "__main__":      # a tube whose picture jumps in the middle: the seam must fade, the outside must keep its colour and place
    s, t = np.linspace(0, 3, 121), np.linspace(-np.pi, np.pi, 49); a, b = np.meshgrid(s, t); P = np.c_[a.ravel(), .085 * np.cos(b).ravel(), .085 * np.sin(b).ravel()]; N = P * [0, 1, 1] / .085; q = np.arange(a.size).reshape(a.shape); F = np.vstack([np.c_[q[:-1, :-1].ravel(), q[:-1, 1:].ravel(), q[1:, 1:].ravel()], np.c_[q[:-1, :-1].ravel(), q[1:, 1:].ravel(), q[1:, :-1].ravel()]]); U = np.c_[a.ravel() / 3 * .3 + .1, (b.ravel() + np.pi) / 2 / np.pi * .05 + .1]; T = np.zeros((2048, 2048, 3)) + [.2, .15, .1]; x = np.arange(2048) / 2048; T[:, (x > .2) & (x < .24)] = [.1, .15, .2]; T[:, (x >= .24) & (x < .28)] = [.3, .3, .3]; nm = np.zeros((2048, 2048, 3)) + [.6, .7, .97]
    m, im = paint(dict(P=P, N=N, U=U, F=F, part=np.zeros(len(F), int)), None, [1.0, 1.4, 1.8], {"texture_diffuse": T, "texture_metallic-texture_roughness": T, "texture_normal": nm}); D = {k: np.asarray(Image.open(io.BytesIO(v))) / 255. for k, v in im.items()}; c = m["P"][m["F"]].mean(1); out = sample(D["texture_diffuse"], m["U"][m["F"]].mean(1)); far = (c[:, 0] < .95) | (c[:, 0] > 1.85); assert np.abs(out[far] - [.2, .15, .1]).max() < .01; assert max(m["steps"][0]) > 15 and max(m["steps"][1]) < 4, m["steps"]
    k = (c[:, 0] > 1.1) & (c[:, 0] < 1.7); z = sample(D["texture_normal"], m["U"][m["F"]].mean(1)) * 2 - 1; T1, B1 = frame(m["P"][m["F"]], m["U"][m["F"]]); T0, B0 = frame(P[F], U[F]); un = lambda v: v / np.linalg.norm(v, axis=1, keepdims=True); n = un(m["N"][m["F"]].mean(1)); wa = un(un(T1) * z[:, :1] + un(B1) * z[:, 1:2] + n * z[:, 2:]); z0 = np.array([.6, .7, .97]) * 2 - 1; wb = un(un(T0) * z0[0] + un(B0) * z0[1] + n * z0[2]); print("  relief kept its direction, worst cosine %.4f" % (wa[k] * wb[k]).sum(1).min()); assert (wa[k] * wb[k]).sum(1).min() > .995

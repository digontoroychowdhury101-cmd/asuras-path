"""A posed clip of Anselm's first form in his real colours, with his clean glaive and the game's own cloth: stills for a picture, not a film.
python colour.py POSED.npz OUT.jpg SECONDS[,SECONDS...] [--from three|front|side|back] [--span 7.5] [--size 700] [--head HEAD_PICTURES]
POSED.npz: D, pictures x 178 x 3 x 4, and K, pictures x 4 x 4, 30 a second. The body is the last trial build (skeleton/body_face/body_done.npz). About 20 s a still and 2 GB: through work/orch_v/slot.py."""
import argparse, io, json, struct, sys
from pathlib import Path
import numpy as np
from PIL import Image
HERE = Path(__file__).resolve().parent; M = "C:/Users/disha/AsurasPath/work/boss_rigs/"; K0 = M + "anselm/skeleton/"; sys.path[:0] = [str(HERE), str(HERE.parent), str(HERE.parent / "hand"), M + "lib", K0 + "face/new_head"]
from cloth_numbers import FLOOR, SCALE, hanging, numbers, said
from show import TINT      # the build gives his long hair this colour over the picture (local_copy.py HAIR)
from view import look
FROM = dict(front=(0, .12, -1), three=(-.62, .16, -1), side=(-1, .1, -.05), back=(.5, .2, 1)); KIND = {5120: "i1", 5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}; WIDE = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4)


def glb(path):
    """points, normals, picture places, triangles and the two pictures of a file whose pieces stand unturned"""
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; J = json.loads(b[20:20 + n]); B = b[28 + n:]; out = [[], [], [], []]; at = 0
    def get(i): a = J["accessors"][i]; v = J["bufferViews"][a["bufferView"]]; w = WIDE[a["type"]]; t = np.dtype(KIND[a["componentType"]]); assert v.get("byteStride", w * t.itemsize) == w * t.itemsize; return np.frombuffer(B, t, a["count"] * w, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, w)
    for x in J["nodes"]:
        if "mesh" not in x: continue
        assert not {"translation", "rotation", "scale", "matrix"} & set(x)
        for p in J["meshes"][x["mesh"]]["primitives"]: a = p["attributes"]; q = get(a["POSITION"]); out[0].append(q); out[1].append(get(a["NORMAL"])); out[2].append(get(a["TEXCOORD_0"])); out[3].append(get(p["indices"]).reshape(-1, 3).astype(int) + at); at += len(q)
    m = J["materials"][0]; pic = lambda t: (lambda v: Image.open(io.BytesIO(B[v.get("byteOffset", 0):][:v["byteLength"]])).convert("RGB"))(J["bufferViews"][J["images"][J["textures"][t["index"]]["source"]]["bufferView"]]); return [np.concatenate(x).astype(float if i < 3 else int) for i, x in enumerate(out)] + [pic(m["pbrMetallicRoughness"]["baseColorTexture"]), pic(m["normalTexture"])]


if __name__ == "__main__":
    a = argparse.ArgumentParser(); a.add_argument("posed"); a.add_argument("out"); a.add_argument("times"); a.add_argument("--from", dest="eye", default="three", choices=FROM); a.add_argument("--span", type=float, default=7.5); a.add_argument("--size", type=int, default=700); a.add_argument("--head", default=K0 + "face/new_head/cloud_t1/pic_w"); a = a.parse_args()
    f = np.load(a.posed); D, K = f["D"].astype(float), f["K"].astype(float); cols = [str(c) for c in np.load(HERE / "gate_data.npz")["cols"]]; c = hanging(json.load(open(K0 + "body_face/cloth_p1.json"))); r = numbers(D, K, c, cols); A = r["cloth"]; print("cloth:", said(r)[1])
    for j in range(A.shape[1]): x = c["bones"][int(A[0, j, 0])]; R = A[:, j, 4:].reshape(-1, 3, 3); k = cols.index(x["name"]); D[:, k, :, :3] = R; D[:, k, :, 3] = A[:, j, 1:4] / SCALE - R @ np.array(x["at"], float)
    b = np.load(K0 + "body_face/body_done.npz"); al = [str(x) for x in b["names"]] + [str(x) for x in b["order"]]; to = [cols.index("Sk_" + n if "Sk_" + n in cols else n if n in cols else "Skull") for n in al]      # jaw and lids at rest go with his head
    still = [n for n, k in zip(al, to) if np.abs(D[:, k] - np.eye(4)[:3]).max() < 1e-6 and b["W"][:, al.index(n)].any()]; assert not still or np.abs(D[:, cols.index("Chest" if "Chest" in cols else "Sk_Chest")] - np.eye(4)[:3]).max() < 1e-6, "left behind: %s" % still
    P, N, F, W = b["P"], b["N"], b["F"], b["W"]; top = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, top, 1); w = w / w.sum(1, keepdims=True); joint = np.array(to)[top]; who = b["who"].astype(str); face = np.char.startswith(who, "Shen1_Face"); C = b["C"].astype(float).copy(); C[~face] %= 1
    gP, gN, gC, gT, gcol, gnor = glb(M + "anselm/shaft/mended/Shen_P1_Props.glb"); u, v = np.meshgrid(np.linspace(-5, 5, 41), np.linspace(-5, 5, 41)); fl = np.c_[u.ravel(), np.full(u.size, FLOOR), v.ravel()]; i = np.arange(1681).reshape(41, 41); q = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4); fT = np.r_[q[:, [0, 1, 2]], q[:, [0, 2, 3]]]
    # one wide picture: body, glaive, a plain dark floor; the head keeps its own
    wide = lambda name, glaive, floor: np.hstack([np.asarray(x.convert("RGB").resize((2048, 2048))) for x in (Image.open(M + "anselm/colours/body_%sMap.png" % name), glaive)] + [np.full((2048, 2048, 3), floor, "u1"), (np.asarray(Image.open(M + "anselm/colours/body_%sMap.png" % name).convert("RGB").resize((2048, 2048))) * (TINT if name == "Color" else 1)).astype("u1")]); big, rel = wide("Color", gcol, (62, 66, 64)), wide("Normal", gnor, (128, 128, 255))
    long = np.char.startswith(who, "Shen1_HairBack"); C[long, :, 0] += 3; C[~face, :, 0] /= 4; g3 = gC[gT] % 1; g3[..., 0] = (g3[..., 0] + 1) / 4; f3 = np.full((len(fT), 3, 2), .5); f3[:, 1, 1] = .52; f3[:, 2, 0] = .52; f3[..., 0] = (f3[..., 0] + 2) / 4; T = np.vstack([F, gT + len(P), fT + len(P) + len(gP)]); C = np.vstack([C, g3, f3]); other = np.r_[~face, np.ones(len(gT) + len(fT), bool)]; col, nor = (np.asarray(Image.open(a.head + "/Face_%sMap.png" % x).convert("RGB")) for x in ("Color", "Normal")); row = []
    for s in a.times.split(","):
        i = min(int(round(float(s) * 30)), len(D) - 1); X = np.zeros_like(P); Y = np.zeros_like(N)
        for k in range(4): G = D[i][joint[:, k]]; X += w[:, k, None] * (np.einsum("nij,nj->ni", G[:, :, :3], P) + G[:, :, 3]); Y += w[:, k, None] * np.einsum("nij,nj->ni", G[:, :, :3], N)
        H = K[i]; V = np.vstack([X, gP @ H[:3, :3].T + H[:3, 3], fl]); Nn = np.vstack([Y, gN @ H[:3, :3].T, np.tile((0, 1., 0), (len(fl), 1))]); mid = D[i][cols.index("Sk_LowerTorso")]; mid = mid[:, :3] @ (0, 0, 0) + mid[:, 3]; row.append(look(V, Nn, T, C, col, nor, [(FROM[a.eye], (mid[0], -.3, mid[2]), a.span)], a.size, two=(big, other, rel))); print("still at %.2f s" % (i / 30), flush=True)
    Image.fromarray(np.hstack(row)).save(a.out, quality=93); print(a.out)

"""Pictures of the worst places clash.py found: python clash_look.py FRAMESDIR CLASH.json OUT.jpg [N]. One column a clip (its deepest limb hit, faded in from Idle as the game does, cloth stiff).
Upper row from the player's place, lower row close up from the side the hit faces; polearm orange, the part of it inside him red and drawn on top."""
import json, os, sys
import numpy as np
fr_dir, js, out = sys.argv[1:4]; N = int(sys.argv[4]) if len(sys.argv) > 4 else 6
M = "C:/Users/disha/AsurasPath/"; sys.path[:0] = [M + "work/boss_rigs/lib", M + "work/boss_rigs/check3", os.path.abspath(__file__).split("tools")[0] + "tools/animation/opening_cast"]; os.environ["SHEN_BAKE_DIR"] = os.path.abspath(fr_dir)
import cloth_bake as CB
from lab import draw
from skinlib import Skin
from PIL import Image, ImageDraw
D = json.load(open(js)); worst = sorted(((v[1], c, k[3:], v[0]) for c, r in D.items() for k, rows in r["rows"].items() if k.startswith("in ") and "Hand" not in k for v in [max(rows, key=lambda x: x[1])]), reverse=True)
pick, seen = [], set()
for w in worst:
    if w[1] not in seen: seen.add(w[1]); pick.append(w)
pick = pick[:N]; ph = int(pick[0][1][1]); s = Skin(M + "assets/build/grandmaster_shen/Shen_P%d_Game.glb" % ph); I = M + "work/shen_import/"; z = np.load(I + "sdf_p%d.npz" % ph); cloud = np.load(I + "wcloud_p%d.npz" % ph)["points"]
own = []
for i, n in enumerate(s.names):
    n = n[3:] if n.startswith("Sk_") else n
    own.append(n)
S = Image.new("RGB", (460 * len(pick), 920))
for a, (depth, clip, limb, i) in enumerate(pick):
    F, _ = CB.sequence(ph, [("Idle", .6, 0., 0.), (clip[3:], None, 0., 0.)], .2); W = F[18 + i]
    par = s.parent if hasattr(s, "parent") else None; X = np.zeros((len(s.P), 3))
    for k in range(4):
        for j in np.unique(s.JI[:, k]):
            n, q = own[j], j
            while n not in W and par is not None and par[q] >= 0: q = par[q]; n = own[q]
            m = s.JI[:, k] == j; A = W.get(n, np.eye(4)); X[m] += s.W[m, k, None] * (s.P[m] @ A[:3, :3].T + A[:3, 3])
    G, L = W["Glaive"], W[limb]; Y = cloud @ G[:3, :3].T + G[:3, 3]
    g = z[limb + "_grid"].astype(np.float32); lo, st = z[limb + "_origin"], float(z[limb + "_step"]); ax, c = (z[limb + "_axes"], z[limb + "_centre"]) if limb + "_axes" in z.files else (np.eye(3), np.zeros(3))
    q = np.round((((Y - L[:3, 3]) @ L[:3, :3] - c) @ ax.T - lo) / st).astype(int); ok = ((q >= 0) & (q < g.shape)).all(1); inside = np.zeros(len(Y), bool); inside[ok] = g[tuple(q[ok].T)] < -.02
    at = Y[inside].mean(0) if inside.any() else Y.mean(0); tri = .018 * np.eye(3)
    for row, (eye, span, mid) in enumerate(((( .35, .12, -1), 7.4, (0, 2.4 + s.P[:, 1].min(), -.6)), ((1, .25, -.5) if limb.startswith("Right") else (.5, .2, -1), 2.2, at))):
        P = np.r_[X, (Y[:, None] + tri).reshape(-1, 3)]; T = np.r_[s.F, len(X) + np.arange(3 * len(Y)).reshape(-1, 3)]; col = np.r_[np.tile([.66, .66, .68], (len(s.F), 1)), np.where(inside[:, None], [1, 0, 0], [.95, .5, .1])]
        im = draw(P, T, eye, size=460, span=span, centre=mid, col=col)
        if inside.any(): top = draw((Y[inside][:, None] + tri).reshape(-1, 3), np.arange(3 * inside.sum()).reshape(-1, 3), eye, size=460, span=span, centre=mid, col=np.tile([1., .05, .05], (inside.sum(), 1)), bg=0); im = np.where(top.any(2, keepdims=True), [255, 0, 0], im).astype(np.uint8)
        im = Image.fromarray(im); ImageDraw.Draw(im).text((8, 6), "%s  %.2f s  %s  %.2f studs" % (clip, i / 30, limb, depth), fill=(255, 255, 0)); S.paste(im, (460 * a, 460 * row))
    print(clip, limb, i, round(depth, 2), int(inside.sum()))
S.save(out, quality=90)

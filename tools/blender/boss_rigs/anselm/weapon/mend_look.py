"""python mend_look.py NEWDIR OUT.jpg   old above new, same cameras: the weapon alone, then his right hand with the weapon and without it"""
import io, sys, numpy as np
from PIL import Image, ImageDraw
from mend_shaft import M, SRC, Src, frame
sys.path.insert(0, M + "work/boss_rigs/lib")
from lab import draw
def tex(s, w="diffuse", size=None):
    i = [k for k, x in enumerate(s.json["images"]) if w in x["name"]][0]; return np.asarray(Image.open(io.BytesIO(s.image(i))).convert("RGB")) / 255.
def shade(pc, T):
    uv = pc[2][pc[3]].mean(1) % 1; return T[(uv[:, 1] * (T.shape[0] - 1)).astype(int), (uv[:, 0] * (T.shape[1] - 1)).astype(int)] ** .7
def fine(pc, k):
    """split triangles so a per-face colour shows the picture"""
    P, F, U = pc[0].astype(float), pc[3], pc[2]
    for _ in range(k):
        a, b, c = (P[F[:, i]] for i in range(3)); ua, ub, uc = (U[F[:, i]] for i in range(3)); ab, bc, ca = (a + b) / 2, (b + c) / 2, (c + a) / 2; uab, ubc, uca = (ua + ub) / 2, (ub + uc) / 2, (uc + ua) / 2
        P = np.vstack([a, b, c, ab, bc, ca]); U = np.vstack([ua, ub, uc, uab, ubc, uca]); n = len(F); i = np.arange(n); F = np.vstack([np.c_[i, i + 3 * n, i + 5 * n], np.c_[i + 3 * n, i + n, i + 4 * n], np.c_[i + 5 * n, i + 4 * n, i + 2 * n], np.c_[i + 3 * n, i + 4 * n, i + 5 * n]])
    return [P, None, U, F]
if __name__ == "__main__":
    new = sys.argv[1]; S = Image.new("RGB", (1920, 2 * (2 * 200 + 2 * 480)), (30, 30, 30)); y = 0
    for ph in (1, 2):
        o, d, e1, e2, *_ = frame(ph); X = np.c_[d, e1, e2]; g = np.load(M + "work/boss_rigs/anselm/weapon/grip%d.npz" % ph)["palm"]
        for v, path in (("today", SRC % (ph, "%s")), ("mended", new + "/Shen_P%d_%%s.glb" % ph)):
            pr, bo = Src(path % "Props"), Src(path % "Game"); Tp, Tb = tex(pr), tex(bo); W = [(pr.pieces[k], Tp) for k in pr.pieces if "Weapon" in k]
            if v == "mended": h = Src(path % "Haft"); W += [(fine(q, 2), tex(h, "color")) for q in h.pieces.values()]
            A = [(bo.pieces[k], Tb) for k in bo.pieces if any(x in k for x in ("_RightHand", "_RightLowerArm", "_RightUpperArm"))]
            def shot(parts, eye, size, span, centre, local=False, crop=None):
                P, F, C, n = [], [], [], 0
                for q, T in parts: P.append(q[0]); F.append(q[3] + n); C.append(shade(q, T)); n += len(q[0])
                P = np.vstack(P).astype(float); P = (P - o) @ X if local else P; return Image.fromarray(draw(P, np.vstack(F), eye, size=size, span=span, centre=centre, col=np.vstack(C), light=(.25, .7, .7), cull=True))
            im = shot(W, (0, .25, 1), 1920, 7, (.6, 0, 0), True); S.paste(im.crop((0, 860, 1920, 1060)), (0, y)); ImageDraw.Draw(S).text((8, y + 6), "form %d, %s" % (ph, v), fill=(255, 255, 0)); y += 200
            for i, (q, eye) in enumerate(((A + W, (.7, .1, -.5)), (A, (.7, .1, -.5)), (A + W, (0, .3, -1)), (A, (0, -.2, -1)))): S.paste(shot(q, eye, 480, 1.15, g), (480 * i, y)); ImageDraw.Draw(S).text((480 * i + 8, y + 6), "%s: right hand%s" % (v, "" if i % 2 == 0 else " without the weapon"), fill=(255, 255, 0))
            y += 480
    S.save(sys.argv[2], quality=92)

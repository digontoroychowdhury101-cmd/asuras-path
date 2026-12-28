"""Anselm's polearm hangs from his hips, so in the game's fade between two clips it drifts out of his fists. This tries the cure: after the fade, push the polearm sideways
until its centre line runs through his right palm again, and turn it to meet the left one if that clip holds with both. python seat.py FRAMESDIR OUT.jpg P1_GuardLoop ... draws clips, today above seated;
python seat.py FRAMESDIR prints, clip by clip, today | seated: how far each palm is from the centre line (studs, worst
in the fade), how deep the shaft is in arm or body, and how far the seat moves the polearm outside the fade (should be nothing)."""
import glob, os, sys
import numpy as np
M = "C:/Users/disha/AsurasPath/"; sys.path[:0] = [os.path.abspath(__file__).split("tools")[0] + "tools/animation/opening_cast"]; os.environ["SHEN_BAKE_DIR"] = os.path.abspath(sys.argv[1])
import cloth_bake as CB
I = M + "work/shen_import/"; NODES = 9


def nearest(L, p):
    """closest point to p on the polyline L"""
    a, d = L[:-1], np.diff(L, axis=0); u = np.clip(((p - a) * d).sum(1) / (d * d).sum(1), 0, 1); q = a + u[:, None] * d
    return q[np.linalg.norm(q - p, axis=1).argmin()]


def grip(ph):
    """the clips' own grip: the point of the right palm and the haft's real centre line, both in the rest pose"""
    p = os.path.join(sys.argv[1], "..", "grip%d.npz" % ph)
    if not os.path.exists(p):
        import shen_lib; r = shen_lib.Rig(ph); t = (r.WDENSE - r.WGRIP * 0) @ r.HAFT0; lo, hi = t.min(), r.SOCKET_S
        np.savez(p, palm=r.GRIP0, left=r.PALM0, line=np.array([r.GRIP0 + r.HAFT0 * x + r.haft_centre(x) - r.haft_centre(0.) for x in np.linspace(lo, hi, NODES)]))
    z = np.load(p); return {"RightHand": z["palm"], "LeftHand": z["left"]}, z["line"]


class Form:
    def __init__(f, ph):
        f.ph, f.clips = ph, [os.path.basename(p)[19:-5] for p in sorted(glob.glob(sys.argv[1] + "/GrandmasterShen_P%d_*.json" % ph))]
        f.bare = {n: CB.sequence(ph, [(n, None, 0., 0.)])[0] for n in f.clips}; f.palm, f.L = grip(ph)
        for h in ("RightHand", "LeftHand"):   # the point of the hand the centre line runs through in the authored clips
            R = [np.linalg.inv(w[h]) @ w["Glaive"] for n in f.clips if n != "Death" for w in f.bare[n]]; p = f.palm[h]; e = np.array([np.linalg.norm(nearest(f.L @ A[:3, :3].T + A[:3, 3], p) - p) for A in R]) * 1.3; print("P%d %s palm %s | authored: median %.3f, 80%% %.3f, 95%% %.3f studs" % (ph, h, np.round(p, 3), *np.quantile(e, (.5, .8, .95))))
        z = np.load(I + "sdf_p%d.npz" % ph); f.cloud = np.load(I + "wcloud_p%d.npz" % ph)["points"]; f.z = {k[:-5]: [z[k[:-5] + s] for s in ("_grid", "_origin", "_step")] + ([z[k[:-5] + "_axes"], z[k[:-5] + "_centre"]] if k[:-5] + "_axes" in z.files else [np.eye(3), np.zeros(3)]) for k in z.files if k.endswith("_grid") and "Hand" not in k}
        f.rest = {n: f.depth(n, f.cloud) > .03 for n in f.z}

    def depth(f, n, P):
        g, lo, st, ax, c = f.z[n]; q = np.round(((P - c) @ ax.T - lo) / float(st)).astype(int); ok = ((q >= 0) & (q < g.shape)).all(1); d = np.zeros(len(P)); d[ok] = -g[tuple(q[ok].T)]; return d

    def off(f, w, h):
        A = np.linalg.inv(w["Glaive"]) @ w[h]; p = A[:3, :3] @ f.palm[h] + A[:3, 3]; return w["Glaive"][:3, :3] @ (p - nearest(f.L, p))

    def seat(f, w, both=True):
        """both: then turn it about the right palm, by the least angle, until it runs through the left palm too; the rule of BossRigs.seat"""
        w = dict(w); G = w["Glaive"].copy(); G[:3, 3] += f.off(w, "RightHand"); w["Glaive"] = G; k = np.clip(2 - np.linalg.norm(f.off(w, "LeftHand")) * 1.3, 0, 1)
        for _ in range(2 if both and k > 0 else 0):   # twice, for the haft bends a little
            at = w["RightHand"][:3, :3] @ f.palm["RightHand"] + w["RightHand"][:3, 3]; b = w["LeftHand"][:3, :3] @ f.palm["LeftHand"] + w["LeftHand"][:3, 3]; a = b - f.off(w, "LeftHand") - at; b = b - at
            a, b = a / np.linalg.norm(a), b / np.linalg.norm(b); v = np.cross(a, b); l = np.linalg.norm(v)
            if l < 1e-6: break
            t = k * np.arctan2(l, a @ b); v = v / l; K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]); R = np.eye(3) + np.sin(t) * K + (1 - np.cos(t)) * K @ K
            G = G.copy(); G[:3, 3] = at + R @ (G[:3, 3] - at); G[:3, :3] = R @ G[:3, :3]; w["Glaive"] = G
        return w

    def deep(f, w):
        Y = f.cloud @ w["Glaive"][:3, :3].T + w["Glaive"][:3, 3]; b = (0, "")
        for n in f.z:
            T = w[n]; e = f.depth(n, (Y - T[:3, 3]) @ T[:3, :3]); e[f.rest[n]] = 0; b = max(b, (e.max() * 1.3, n))
        return b


def pictures(out, names):
    """today above, seated below: the frame of the fade in which the right fist is farthest off"""
    sys.path[:0] = [M + "work/boss_rigs/lib", M + "work/boss_rigs/check3"]
    from lab import draw
    from skinlib import Skin
    from PIL import Image, ImageDraw
    S = Image.new("RGB", (460 * len(names), 920)); forms, skins = {}, {}
    for a, full in enumerate(names):
        ph, n = int(full[1]), full[3:]; f = forms.setdefault(ph, None) or Form(ph); forms[ph] = f; s = skins.setdefault(ph, None) or Skin(M + "assets/build/grandmaster_shen/Shen_P%d_Game.glb" % ph); skins[ph] = s
        F = CB.sequence(ph, [("Idle", .6, 0., 0.), (n, None, 0., 0.)], .2)[0][18:24]; i = max(range(6), key=lambda i: np.linalg.norm(f.off(F[i], "RightHand"))); two = n not in ("Flourish", "PrayerBeads", "WheelOfHeaven")
        for row, w in enumerate((F[i], f.seat(F[i], two))):
            X = np.zeros((len(s.P), 3))
            for k in range(4):
                for j in np.unique(s.JI[:, k]):
                    q = j
                    while s.names[q].replace("Sk_", "") not in w and s.parent[q] >= 0: q = s.parent[q]
                    A = w.get(s.names[q].replace("Sk_", ""), np.eye(4)); m = s.JI[:, k] == j; X[m] += s.W[m, k, None] * (s.P[m] @ A[:3, :3].T + A[:3, 3])
            Y = f.cloud @ w["Glaive"][:3, :3].T + w["Glaive"][:3, 3]; T = np.r_[s.F, len(X) + np.arange(3 * len(Y)).reshape(-1, 3)]; P = np.r_[X, (Y[:, None] + .022 * np.eye(3)).reshape(-1, 3)]
            im = Image.fromarray(draw(P, T, (.45, .15, -1), size=460, span=4.2, centre=(.2, .3, -.6), col=np.r_[np.tile([.66, .66, .68], (len(s.F), 1)), np.tile([1., .5, .1], (len(Y), 1))], light=(.2, .5, .9)))
            ImageDraw.Draw(im).text((8, 6), "%s %.2f s  %s: right fist %.2f studs off" % (full, i / 30, ("today", "seated")[row], np.linalg.norm(f.off(w, "RightHand")) * 1.3), fill=(255, 255, 0)); S.paste(im, (460 * a, 460 * row))
    S.save(out, quality=90)


if __name__ == "__main__" and len(sys.argv) > 2: pictures(sys.argv[2], sys.argv[3:])
elif __name__ == "__main__":
    size = lambda v: np.linalg.norm(v) * 1.3
    for ph in (1, 2):
        f = Form(ph)
        for n in f.clips:
            F = CB.sequence(ph, [("Idle", .6, 0., 0.), (n, None, 0., 0.)], .2)[0][18:]; out = []
            two = n not in {1: ("Flourish", "PrayerBeads", "WheelOfHeaven"), 2: ("Flourish", "Transform")}[ph]   # Grip.OneHand in BossRigs
            for v in (F[:6], [f.seat(w, two) for w in F[:6]]):
                d = max(f.deep(w) for w in v); out.append("R %.2f L %.2f, %.2f %s" % (max(size(f.off(w, "RightHand")) for w in v), max(size(f.off(w, "LeftHand")) for w in v), d[0], d[1]))
            print("P%d_%-16s today %-34s | seated %s %-34s | later moves it %.2f" % (ph, n, out[0], "both " if two else "right", out[1], max(size(f.off(w, "RightHand")) for w in F[6:])))

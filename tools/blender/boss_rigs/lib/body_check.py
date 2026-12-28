"""Before a body goes on: every model file looked at the way Roblox draws it, without back faces, also from behind and from below.
python body_check.py FILE.glb [more.glb] OUT.jpg   (files that belong together, like _A and _B, in one call)   no arguments: self-test
Prints the open edges (points in one place count as one) and, for each view, how much of the figure is a hole: a place where one looks onto the inside of a face. Red in the picture. Blender draws those faces, the game does not."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
sys.path.insert(0, str(Path(__file__).resolve().parent))
from lab import draw, edges, load_skin, weld
VIEWS = {"front": (0, 0, 1), "left": (1, 0, 0), "behind": (0, 0, -1), "right": (-1, 0, 0), "from below": (0, -1, .01), "below in front": (.4, -.8, .7), "below behind": (-.4, -.8, -.7), "from above": (0, 1, .01)}


def look(P, T, size=700):
    """for each view its picture and the share of the figure that is a hole"""
    n = len(P); both = np.vstack([T, T[:, ::-1] + n]); col = np.r_[np.full((len(T), 3), .75), np.tile((1.0, 0, 0), (len(T), 1))]; out = {}      # the inside of every face gets a red face of its own
    for name, eye in VIEWS.items(): pic = draw(np.vstack([P, P]), both, np.array(eye, float), size=size, bg=0, col=col, cull=True, light=(0, 0, 1)); r, g = pic[..., 0].astype(int), pic[..., 1].astype(int); red = r > 3 * g + 20; out[name] = pic, red.sum() / max(((r > 0) | (g > 0)).sum(), 1)
    return out


if __name__ == "__main__":
    if len(sys.argv) < 3:
        P = np.array([(x, y, z) for x in (0, 1) for y in (0, 1) for z in (0, 1)], float); T = np.array([(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 5, 7), (1, 7, 3)])
        q = P[T]; T = np.where(((np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]) * (q.mean(1) - .5)).sum(1) > 0)[:, None], T, T[:, ::-1]); shut, bad = look(P, T, 120), look(P, np.vstack([T[:4], T[6:]]), 120)
        assert max(v for _, v in shut.values()) < .02 and bad["from below"][1] > .9 and bad["from above"][1] < .02, ({k: v for k, (_, v) in shut.items()}, {k: v for k, (_, v) in bad.items()}); print("self-test ok: a closed box has no hole, one without its floor has it from below"); sys.exit()
    D = [load_skin(f) for f in sys.argv[1:-1]]; k = np.cumsum([0] + [len(d["P"]) for d in D]); P = np.vstack([d["P"] for d in D]); T = np.vstack([d["T"] + a for d, a in zip(D, k)]); _, w = weld(P); F = w[T]; F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]; e, n = edges(F, True)
    print("%d triangles, %d open edges of %d" % (len(T), (n == 1).sum(), len(e))); V = look(P, T); [print("  %-15s %5.2f%% hole" % (a, 100 * v)) for a, (_, v) in V.items()]; p = [v[0] for v in V.values()]; Image.fromarray(np.vstack([np.hstack(p[:4]), np.hstack(p[4:])])).save(sys.argv[-1], quality=90)

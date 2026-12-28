"""How far each of Anselm's hands is from his polearm, clip by clip: python grip.py FRAMESDIR [CLIP ...]. With the game's 0.2 s fade out of Idle; FADE=0 leaves it out.
Prints, for each hand, the share of frames in which its skin touches the polearm (under .06 studs), and every stretch in which it lets go: from, to, farthest."""
import glob, os, sys
import numpy as np
from scipy.spatial import cKDTree
M = "C:/Users/disha/AsurasPath/"; sys.path[:0] = [M + "work/boss_rigs/check3", os.path.abspath(__file__).split("tools")[0] + "tools/animation/opening_cast"]; os.environ["SHEN_BAKE_DIR"] = os.path.abspath(sys.argv[1])
import cloth_bake as CB
from skinlib import Skin
D = sys.argv[1]; HAND = {}
for ph in (1, 2):
    s = Skin(M + "assets/build/grandmaster_shen/Shen_P%d_Game.glb" % ph); lead = s.JI[np.arange(len(s.P)), s.W.argmax(1)]
    HAND[ph] = {h: s.P[np.isin(lead, [i for i, n in enumerate(s.names) if n == "Sk_" + h or n.startswith(h[0] + "Fing")])][::7] for h in ("RightHand", "LeftHand")}, cKDTree(np.load(M + "work/shen_import/wcloud_p%d.npz" % ph)["points"])
for p in sorted(glob.glob(D + "/GrandmasterShen_*.json")):
    n = os.path.basename(p)[16:-5]
    if sys.argv[2:] and n not in sys.argv[2:]: continue
    F = CB.sequence(int(n[1]), [("Idle", .6, 0., 0.), (n[3:], None, 0., 0.)], float(os.environ.get("FADE", .2)))[0][18:]; hands, tree = HAND[int(n[1])]; out = []
    for h, P in hands.items():
        g = []
        for f in F:
            A, G = f[h], f["Glaive"]; g.append(tree.query((P @ A[:3, :3].T + A[:3, 3] - G[:3, 3]) @ G[:3, :3])[0].min() * 1.3)
        g = np.array(g); off = g > .06; runs, a = [], None
        for i, x in enumerate(np.r_[off, False]):
            if x and a is None: a = i
            if not x and a is not None: runs.append("%.2f-%.2f (%.2f)" % (a / 30, (i - 1) / 30, g[a:i].max())); a = None
        out.append("%s holds %3d%% %s" % (h[0], round(100 * (~off).mean()), ", ".join(runs)))
    print("%-20s %5.2f s | %s" % (n, len(F) / 30, " | ".join(out)))

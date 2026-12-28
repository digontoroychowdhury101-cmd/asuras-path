"""How far apart the player's sword and Anselm's glaive are while a parry is shown, in studs, from the clips the game plays.

    python tools/qa/parry_gap.py [--apart 7.9] [--json OUT]

Both stand on level ground facing each other, `apart` studs from middle to middle (he stops at 0.75 x the glaive's 10.5 of reach:
MobSpacing.standoff). His clip is locked to the blow's contact, the player's Deflect clip runs from the press, so the picture depends on how
early the press was: the rule takes 0 to 0.10 s. Not in here: planted feet, the reel of a turned blow, the network's delay.
"""
import json
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/animation"))
from clip_poses import Clip  # noqa: E402

GROUND, SCALE = -3.1924, 1.3  # the sole under the root at scale 1; Anselm's size (BossRoster)
SWORD = np.array([[0, -0.158, z, 1] for z in (-0.4, -3.8)])  # guard and tip in the right hand (jianlib)
# the haft's middle line from the butt, then the blade's foot and tip, in his rest pose (BossRigs.Grip.Line, pieces.json __fx)
GLAIVE = np.array([[1.954, 1.573, 1.315, 1], [1.531, 0.873, 0.775, 1], [1.173, 0.198, 0.170, 1], [0.874, -0.461, -0.486, 1],
                   [0.542, -1.100, -1.145, 1], [0.354, -1.563, -1.495, 1], [-0.390, -2.137, -3.620, 1]])
GLAIVE2 = np.array([[1.048, -0.454, -0.406, 1], [0.540, -1.432, -1.490, 1], [-0.575, -1.896, -3.421, 1]])  # the second form's own bent glaive: down the haft, the blade's foot and tip
BLADE_FROM = 5  # from this point on it is steel, before it wood
BLOWS = {"Guandao_L1": 0.15, "Guandao_L2": 0.15, "Guandao_L3": 0.183, "Guandao_Heavy": 0.383, "Guandao_Running": 0.217}
PRESS = {"Guandao_L1": 0.02, "Guandao_L2": 0.04, "Guandao_L3": 0.05, "Guandao_Heavy": 0.07, "Guandao_Running": 0.09}


def nearest(p, q, a, b):
    """Shortest way between the stretches p-q and a-b: (studs, point on the first, point on the second)."""
    u, v, w = q - p, b - a, p - a
    uu, uv, vv, uw, vw = u @ u, u @ v, v @ v, u @ w, v @ w
    d = uu * vv - uv * uv
    s = np.clip((uv * vw - vv * uw) / d, 0, 1) if d > 1e-9 else 0.0
    t = np.clip((uv * s + vw) / vv, 0, 1)
    s = np.clip((uv * t - uw) / uu, 0, 1)
    x, y = p + u * s, a + v * t
    return float(np.linalg.norm(x - y)), x, y


def sword(clip, t):
    return (SWORD @ clip.world(min(t, clip.length))["RightHand"].T)[:, :3]


def glaive(clip, t, apart):
    p = (GLAIVE @ clip.world(min(max(t, 0), clip.length))["Glaive"].T)[:, :3] * SCALE
    return p * [-1, 1, -1] + [0, GROUND * (1 - SCALE), -apart]  # turned to face the player, soles on the same ground


def gap(mine, his):
    tries = [(*nearest(mine[0], mine[1], his[i], his[i + 1]), i) for i in range(len(his) - 1)]
    best = min(tries, key=lambda x: x[0])
    return best[0], best[1], best[2], "blade" if best[3] >= BLADE_FROM else "shaft"


def main():
    arg = lambda name, other: type(other)(sys.argv[sys.argv.index(name) + 1]) if name in sys.argv else other
    apart = arg("--apart", 7.9)
    parry = Clip(ROOT / "assets/animations/jian/Fighter_Deflect.rbxmx")
    out = []
    for move, contact in BLOWS.items():
        blow = Clip(ROOT / ("assets/animations/opening_cast/shen/GrandmasterShen_P1_%s.rbxmx" % move))
        row = {"blow": move, "press_before": PRESS[move]}
        for name, late in (("contact", 0.0), ("0.05 s later", 0.05), ("0.10 s later", 0.10)):
            d, x, y, part = gap(sword(parry, PRESS[move] + late), glaive(blow, contact + late, apart))
            row[name] = {"studs": round(d, 2), "on": part, "sword": x.round(2).tolist(), "glaive": y.round(2).tolist()}
        out.append(row)
        print("%-16s pressed %.2f s before | " % (move, PRESS[move]) + " | ".join("%s %.2f (%s)" % (k, v["studs"], v["on"]) for k, v in row.items() if isinstance(v, dict)))
    if "--json" in sys.argv:
        Path(arg("--json", "")).write_text(json.dumps(out, indent=1))


if __name__ == "__main__":
    d, x, y = nearest(*[np.array(v, float) for v in ([0, 0, 0], [2, 0, 0], [1, -1, 3], [1, 1, 3])])
    assert abs(d - 3) < 1e-9 and np.allclose(x, [1, 0, 0])
    main()

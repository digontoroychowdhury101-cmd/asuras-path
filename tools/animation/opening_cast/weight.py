"""Does a blow look heavy? Numbers of a long weapon's swing, ours and professional ones measured the same way, in the height of whoever swings it.

    python tools/animation/opening_cast/weight.py DRAFT.py | P1:AbbotSweep | FOUND.fbx ...        (FOUND as in heavy.Blow; "|plain" for a move that is not mirrored)

fall     seconds from the blade's lowest speed before the blow to its top speed: a heavy blade needs time to get going
top      the blade's top speed, body heights a second
stop     seconds from the top speed until it is under a fifth of it: what is heavy cannot stop at once
hold     seconds it then stays slow
after    how many seconds the blade is at its fastest after hips, chest, hand (whip: the feet and hips begin, the head of the weapon comes last)
drop     how far the hips sink from the top of the swing to the end of it, in heights; go: how far they travel over the floor
planes   share of the blade's way to the side, up and down, forward and back
hit      our own blows only: the blade's speed at the second of the hit, as a share of its top speed; draw: its quickest before the swing, the same share; dead: how long it
         nearly stands between the hit and the way home (film 806, 26 Dec: half speed at the hit and 0.3 s dead were what two fresh judges saw first, and the mark did not)
mark     0 to 10 from fall, top, stop and go together, one bad one pulls it down; the limits are set on eight great sword clips and today's cuts, the axe clips try it
hands    share of the time both hands are on the shaft; slide: fastest a standing foot slips, heights a second
"""
import os
import sys
from pathlib import Path

import numpy as np
from scipy.ndimage import gaussian_filter1d

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent)]
import black_strip as B  # noqa: E402
import blind_pair as P  # noqa: E402
import heavy as H  # noqa: E402
import shen_clips as S  # noqa: E402
import shen_lib as L  # noqa: E402

DT = 1 / 60


def ours(clip):
    phase = 2 if "_P2_" in clip.name else 1
    T = np.arange(0, clip.length + 1e-6, DT)
    C = [clip.controls(float(t)) for t in T]
    W = [clip.solve(c)[1] for c in C]
    g = B.points(phase)["Glaive"]
    far = g[np.argmin((g @ W[0]["Glaive"][:3, :3].T + W[0]["Glaive"][:3, 3])[:, 2])]
    back = np.array([[0, 0, H.root(t, getattr(clip, "pull", None))] for t in T])
    J = clip.rig.JOINT
    p = lambda b, x: np.array([w[b][:3, :3] @ x + w[b][:3, 3] for w in W]) - back  # noqa: E731
    toe = lambda s: p(s + "Foot", J[s + "Foot"] + (0, -.35, -.6))  # noqa: E731
    return dict(T=T, tip=p("Glaive", far), hip=p("LowerTorso", J["LowerTorso"]), hips=[w["LowerTorso"][:3, :3] for w in W], chest=[w["UpperTorso"][:3, :3] for w in W],
                hand=p("LeftHand", J["LeftHand"]), feet=[toe("Right"), toe("Left")], both=np.array([c["lhw"] > .5 for c in C]), tall=5.35, contact=clip.contacts[0] if clip.contacts else None)


def found(file):
    file, _, how = file.partition("|")
    b = H.Blow(file, how != "plain")
    T = np.arange(0, b.m.length, DT)
    W = [b.m.world(float(t)) for t in T]
    X = [b.at(float(t)) for t in T]
    p = lambda n: np.array([b.p(w, n) for w in W]) * b.leg  # noqa: E731
    gap = np.linalg.norm(p(b.lead) - p(b.rear), axis=1)
    return dict(T=T, tip=p(b.lead) + 3.4 * np.array([x["shaft"] for x in X]), hip=p("Hips"), hips=[x["hip"] for x in X], chest=[x["trunk"] for x in X], hand=p(b.lead),
                feet=[p("LeftToeBase"), p("RightToeBase")], both=gap < .3 * 5.35, tall=5.35, contact=None)


def speed(x):
    return np.linalg.norm(gaussian_filter1d(np.gradient(x, DT, axis=0), 1.2, axis=0), axis=1)


def spin(R):
    a = [0.0] + [np.arccos(np.clip((np.trace(u.T @ v) - 1) / 2, -1, 1)) / DT for u, v in zip(R, R[1:])]
    return gaussian_filter1d(np.array(a), 2.0)


def measure(m):
    v = speed(m["tip"]) / m["tall"]
    T = m["T"]
    near = np.ones(len(T), bool) if m["contact"] is None else np.abs(T - m["contact"]) < .25
    k = int(np.argmax(np.where(near, v, 0)))
    low = k
    while low > 0 and v[low] > .2 * v[k]:
        low -= 1
    end = k
    while end < len(T) - 1 and v[end] > .2 * v[k]:
        end += 1
    rest = end
    while rest < len(T) - 1 and v[rest] <= .2 * v[k]:
        rest += 1
    a, z = max(0, low - 6), min(len(T), k + 6)  # each part's own quickest moment in the swing
    first = lambda s: round(float((k - (a + int(np.argmax(s[a:z])))) * DT), 2)  # noqa: E731
    way = np.abs(np.diff(m["tip"][low:end + 1], axis=0)).sum(0)
    slip = 0.0
    for f in m["feet"]:
        s, h = speed(f) / m["tall"], f[:, 1] - f[:, 1].min()
        slip = max(slip, float(np.max(np.where(h < .06, s, 0)[3:-3])))
    hip = m["hip"] / m["tall"]
    own = {}
    if m["contact"] is not None:
        c = int(round(m["contact"] / DT))
        late = v[c + 6:len(T) - 18]
        own = {"hit": round(float(v[c] / v[k]), 2), "draw": round(float(v[:low + 1].max() / v[k]), 2), "dead": round(float((late < 1.7).sum() * DT), 2)}
    return own | {"at": round(float(T[k]), 2), "fall": round((k - low) * DT, 2), "top": round(float(v[k]), 1), "stop": round((end - k) * DT, 2), "hold": round((rest - end) * DT, 2),
            "after": (first(spin(m["hips"])), first(spin(m["chest"])), first(speed(m["hand"]))), "drop": round(float(hip[low, 1] - hip[k:end + 6, 1].min()), 2),
            "go": round(float(np.linalg.norm((hip[end] - hip[0])[[0, 2]])), 2), "planes": tuple(np.round(way / way.sum(), 2).tolist()), "hands": round(float(m["both"].mean()), 2), "slide": round(slip, 2)}


def mark(d):
    ramp = lambda x, none, full: min(1.0, max(.05, (x - none) / (full - none)))  # noqa: E731
    parts = [ramp(d["fall"], .05, .3), ramp(d["top"], 24, 14), ramp(d["stop"], .05, .2), ramp(d["go"], .03, .2)]
    if "hit" in d:
        parts += [ramp(d["hit"], .4, .85), ramp(d["draw"], 1.1, .75), ramp(d["dead"], .35, .15)]
    return round(10 * float(np.prod(parts)) ** (1 / len(parts)), 1)


def of(name):
    if name.startswith(("P1:", "P2:")):
        ph = int(name[1])
        return ours(next(c for c in S.build(ph) if c.name.endswith("_P%d_%s" % (ph, name[3:]))))
    return ours(P.draft(name)[1]) if name.endswith(".py") else found(name)


if __name__ == "__main__":
    for n in sys.argv[1:]:
        d = measure(of(n))
        print(os.path.basename(n).ljust(30), mark(d), d)

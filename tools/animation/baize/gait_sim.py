"""Baize's walk start from a stand, simulated frame by frame as the game plays it, to choose BossAnimationRules.GaitStart.

Why: a static score (planted paws nearest the idle stance at one key) cannot see a paw that lands just after the start and is
dragged by the fade; the 0.600 walk start did that (film 14, 20 Dec 2026: the right hind slid 1.8 studs). This mirrors
BossAnimations' stand threshold, gait rate and 0.05 s fade-in and the server's 0.3 s MotionRamp, poses the paws from the clip
keys (gait_start.paws, studs at actor scale 1.5) and measures each planted paw's flat slide as tools/qa/BaizeGait.client.luau does.
shortcut: the client speed estimate is a plain 0.15 s window with no replication delay; it read within about 25% of film 14.
Run: python tools/animation/baize/gait_sim.py   (each walk's simulated start slide at its best keys)
"""
import json
import xml.etree.ElementTree as ET

import numpy as np

import gait_start as g

SCALE = 1.5                    # VenerableBaize actor scale
S = 5.5 * SCALE                # studs per rig unit (template scale 5.5)
FILM_BAND = 0.15 * SCALE       # BaizeGait's contact band, studs: a paw this close to its idle height is planted
DT, WIN, RAMP, FADE_IN, STAND = 1 / 60, 0.15, 0.3, 0.05, 0.7
WALK_RATE = 1.65               # WalkForward's studs per second at scale 1 (BossAnimations gait rate)

_cache = {}


def _root_head(phase):
    bones = json.loads((g.HERE / "data" / ("rest_p%d.json" % phase)).read_text())["bones"]
    return np.array(next(b for b in bones if b["name"] == "Root")["matrix_local"])[:3, 3]


def keys(phase, clip):
    """[(t, {toe: [right, fwd, height] in studs})] from the clip's keys, the Root bone's translation included."""
    if (phase, clip) not in _cache:
        r, rh, out = g.rig(phase), _root_head(phase) - _root_head(1), []
        for kf in ET.parse(g.CLIPS / ("VenerableBaize_P%d_%s.rbxmx" % (phase, clip))).getroot().iter("Item"):
            if kf.get("class") != "Keyframe":
                continue
            basis, trans = {}, np.zeros(3)
            for pose in kf.iter("Item"):
                if pose.get("class") != "Pose":
                    continue
                pr = pose.find("Properties")
                cf = pr.find("CoordinateFrame[@name='CFrame']")
                name = pr.find("string[@name='Name']").text
                basis[name] = np.array([float(cf.find(x).text) for x in ("R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22")]).reshape(3, 3)
                if name == "Root":
                    trans = np.array([float(cf.find(x).text) for x in "XYZ"])
            ta = np.array([-trans[0], -trans[1], trans[2]]) * SCALE  # the Root bone's rest is diag(-1, -1, 1)
            rel = g.paws(r, basis)
            pos = {}
            for toe in g.TOES:
                a = (rel[toe] + rh) * S + ta
                pos[toe] = np.array([-a[0], -a[1], a[2]])
            out.append((float(kf.find("./Properties/float[@name='Time']").text), pos))
        _cache[(phase, clip)] = sorted(out, key=lambda x: x[0])
    return _cache[(phase, clip)]


def _at(k, t):
    """Pose at clip time t (looped), linear between keys."""
    t = t % k[-1][0]
    ts = [x for x, _ in k]
    i = max(0, min(int(np.searchsorted(ts, t, side="right")) - 1, len(k) - 2))
    (a, fa), (b, fb) = k[i], k[i + 1]
    u = 0 if b <= a else min(max((t - a) / (b - a), 0), 1)
    return {toe: fa[toe] * (1 - u) + fb[toe] * u for toe in g.TOES}


def start_slide(phase, start, seconds=1.2, window=0.6):
    """Worst planted-paw slide (studs) of the plants that begin in the first `window` s of a straight walk from a stand,
    the walk clip started at `start`."""
    idle, walk = keys(phase, "Idle")[0][1], keys(phase, "WalkForward")
    v = WALK_RATE * SCALE
    fwd, hist, frames = 0.0, [], []
    tc, w, began = start, 0.0, False
    for i in range(int(seconds / DT)):
        t = i * DT
        fwd += v * min(1, (t + DT) / RAMP) * DT
        hist.append(fwd)
        j = max(0, i - int(round(WIN / DT)))
        speed = (fwd - hist[j]) / max(t - j * DT, DT)
        began = began or speed >= STAND
        if began:
            tc += min(max(speed / v, 0.45), 1.9) * DT
            w = min(1.0, w + DT / FADE_IN)
        pose = _at(walk, tc) if began else idle
        frames.append((t, {toe: pose[toe] * w + idle[toe] * (1 - w) + np.array([0, fwd, 0]) for toe in g.TOES}))
    worst = 0.0
    for toe in g.TOES:
        plant = []
        for t, f in frames + [(seconds, None)]:
            if f is not None and f[toe][2] <= idle[toe][2] + FILM_BAND:
                plant.append((t, f[toe]))
                continue
            if len(plant) >= 3 and plant[0][0] <= window:
                worst = max(worst, float(np.linalg.norm((plant[-1][1] - plant[0][1])[:2])))
            plant = []
    return worst


def best_start(phase):
    """(key time, slide) of the walk key whose simulated start slides least."""
    return min(((t, start_slide(phase, t)) for t, _ in keys(phase, "WalkForward")[:-1]), key=lambda x: x[1])


if __name__ == "__main__":
    for phase in (1, 2):
        rows = sorted((start_slide(phase, t), t) for t, _ in keys(phase, "WalkForward")[:-1])
        print("P%d walk: " % phase + ", ".join("%.3f studs @ %.3f" % r for r in rows[:5]))

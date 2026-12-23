"""Where a looped gait clip should start from a stand: the keyframe whose planted paws sit closest to the Idle clip's
stance, so the blend from idle moves the planted paws least (Drust takes 5-6, 15-16 Dec 2026: every walk start slid a
planted paw 1.3-1.6 studs while the clip faded in from frame 0).

Reads the clip's own keys: each Pose CFrame in the .rbxmx is the bone's turn in its posed rest frame (titan_clips.write:
basis = r0^T own r0), so world = world[parent] @ rel @ basis, and the paw positions follow from the rest rig. Positions are
taken relative to the Root bone, so the root's offset cancels. Planted: a toe within BAND rig units of its lowest point in
the clip. Walks take the key whose simulated start slides least instead (gait_sim.py: a paw that lands just after the start is
dragged by the fade, which no single key shows; 20 Dec 2026). Runs keep this score: the ramp starts him as a walk, so a run
starts from a stand only when the server names the gait. Prints the BossAnimationRules.GaitStart lines; tools/test_gait_start.py
holds the table to it.

Run: python tools/animation/baize/gait_start.py
"""
import json
import xml.etree.ElementTree as ET
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
CLIPS = ROOT / "assets" / "animations" / "venerable_baize"
TOES = ("L_ForeToes", "R_ForeToes", "L_HindToes", "R_HindToes")
BAND = 0.027  # rig units (0.22 studs at scale 1.5, BaizeGait's film band): a toe this close to its lowest point is planted
# (0.01 called the right hind at walk 0.600 lifted, 0.018 up, and missed the paw the start dragged 1.07 studs)
GAITS = ("WalkForward", "RunForward")  # turns start at 0 (take 7, 16 Dec: matched turn starts slid more)


def rig(phase):
    bones = json.loads((HERE / "data" / ("rest_p%d.json" % phase)).read_text())["bones"]
    wrest, head = {}, {}
    for b in bones:
        m = np.array(b["matrix_local"])
        u, _, vt = np.linalg.svd(m[:3, :3])
        wrest[b["name"]], head[b["name"]] = u @ vt, m[:3, 3]
    parent = {b["name"]: b["parent"] for b in bones}
    rel = {n: (wrest[p].T if p else np.eye(3)) @ wrest[n] for n, p in parent.items()}
    off = {n: (wrest[p].T @ (head[n] - head[p]) if p else np.zeros(3)) for n, p in parent.items()}
    return [b["name"] for b in bones], parent, rel, off, head


def keyframes(path):
    """[(time, {bone: 3x3 basis})] from the .rbxmx, unkeyed bones at identity."""
    out = []
    for kf in ET.parse(path).getroot().iter("Item"):
        if kf.get("class") != "Keyframe":
            continue
        t = float(kf.find("./Properties/float[@name='Time']").text)
        basis = {}
        for pose in kf.iter("Item"):
            if pose.get("class") != "Pose":
                continue
            props = pose.find("Properties")
            cf = props.find("CoordinateFrame[@name='CFrame']")
            r = [float(cf.find(tag).text) for tag in ("R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22")]
            basis[props.find("string[@name='Name']").text] = np.array(r).reshape(3, 3)
        out.append((t, basis))
    return sorted(out, key=lambda x: x[0])


def paws(r, basis):
    """Toe positions relative to the Root bone (rig units), for one keyframe."""
    order, parent, rel, off, head = r
    world, pos = {}, {}
    for b in order:
        p = parent[b]
        world[b] = (world[p] if p else np.eye(3)) @ rel[b] @ basis.get(b, np.eye(3))
        pos[b] = head[b] if not p else pos[p] + world[p] @ off[b]
    return {toe: pos[toe] - pos["Root"] for toe in TOES}


def scores(phase, clip):
    """[(time, mean flat distance of the planted paws from the idle stance)] over the clip's keyframes."""
    r = rig(phase)
    idle = paws(r, keyframes(CLIPS / ("VenerableBaize_P%d_Idle.rbxmx" % phase))[0][1])
    frames = [(t, paws(r, b)) for t, b in keyframes(CLIPS / ("VenerableBaize_P%d_%s.rbxmx" % (phase, clip)))]
    low = {toe: min(f[toe][2] for _, f in frames) for toe in TOES}
    out = []
    for t, f in frames:
        planted = [toe for toe in TOES if f[toe][2] <= low[toe] + BAND]
        if len(planted) < 2:
            continue  # a flight or one-paw frame is no stance to start from
        out.append((t, float(np.mean([np.linalg.norm((f[toe] - idle[toe])[:2]) for toe in planted]))))
    return out


def table():
    """{clip key: (start time, its score)} for every Baize gait clip present: walks by simulated slide (studs), runs by score."""
    import gait_sim
    out = {}
    for phase in (1, 2):
        for clip in GAITS:
            if (CLIPS / ("VenerableBaize_P%d_%s.rbxmx" % (phase, clip))).exists():
                best = gait_sim.best_start(phase) if clip == "WalkForward" else min(scores(phase, clip), key=lambda s: s[1])
                out["VenerableBaize_P%d_%s" % (phase, clip)] = best
    return out


if __name__ == "__main__":
    for key, (t, d) in table().items():
        how = "simulated start slide %.3f studs" if "Walk" in key else "planted paws %.3f rig units from the idle stance"
        print("\t%s = %.3f, -- %s" % (key, t, how % d))

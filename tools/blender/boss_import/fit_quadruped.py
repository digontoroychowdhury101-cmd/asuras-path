"""Fit a quadruped skeleton to an unrigged boss sculpt, so it can be fully animated (creator, 3 Dec 2026: "these models need
to also be fully animated, appendages moving, mouth, etc.").

    python3 tools/blender/boss_import/fit_quadruped.py GLB [OUTDIR [LANDMARKS.json]]

Frame: glTF, +Y up, the face toward +Z, so +X is the beast's LEFT. Writes OUTDIR/skeleton.json (bones: name, parent, head,
tail, in glTF units) and overlay views (side, top, front) with every joint drawn on the point cloud.

How each joint is found (anatomy per creature-artist's quadruped reference):
- Paws: the four largest footprints among the points within 6% of the height above the ground.
- Legs: each paw is traced upward through horizontal cross-sections (8-connected blobs on a 12 mm grid), always taking the
  blob nearest the last centre, until it merges into the torso. Joints sit at fixed fractions of that trace. Forelimb:
  carpus 0.18, elbow 0.62, shoulder at the trace top; the scapula runs up to the withers. Hind limb: hock 0.30, stifle 0.64,
  hip at the trace top, raised a third of the way to the spine.
- Spine: per 3 cm slice along Z between the hips and the withers, the midline (|x| < 0.12) height between the belly and
  the 75th percentile of the back, so a crest above the back does not lift it.
- Neck and head: from the withers to the skull, whose centre is the front 14% of the length; the jaw hinges under and
  behind it and runs to the lowest point of the muzzle. A sculpt posed with its head turned (Baize phase 2 looks about
  45 degrees to its left) needs LANDMARKS.json: skull, nose, hinge, chin and mouth (the front of the lip line), measured
  from a front-surface depth map. The Jaw bone carries "mouth" for rig_quadruped.py's mouth plane.
- Tail: every point behind the rump (and above the hocks), ordered by hop distance over the mesh from the root, cut
  into 8 equal runs; each bone joins successive run centroids.
"""
import json
import os
import sys
from collections import deque

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "../../.."))
sys.path.insert(0, os.path.join(ROOT, "tools/blender/bull_import"))
import glb  # noqa: E402

CELL = 0.012
LIMB_CELLS = 20  # smaller cross-sections are claw tips or strands
TORSO_CELLS = 700  # a cross-section wider than ~0.3 x 0.3 is torso, not leg
TAIL_BONES = 8
SPINE_BONES = 5
NECK_BONES = 3


def blobs(pts2):
    """8-connected components of 2D points on a CELL grid: list of (centroid, cell count, member mask)."""
    if len(pts2) == 0:
        return []
    ij = np.floor(pts2 / CELL).astype(np.int64)
    keys = {}
    for n, (i, j) in enumerate(map(tuple, ij)):
        keys.setdefault((i, j), []).append(n)
    seen, out = set(), []
    for k in keys:
        if k in seen:
            continue
        comp, q = [], deque([k])
        seen.add(k)
        while q:
            c = q.popleft()
            comp.append(c)
            for di in (-1, 0, 1):
                for dj in (-1, 0, 1):
                    nb = (c[0] + di, c[1] + dj)
                    if nb in keys and nb not in seen:
                        seen.add(nb)
                        q.append(nb)
        idx = [n for c in comp for n in keys[c]]
        out.append((pts2[idx].mean(0), len(comp), idx))
    return out


def components(n, tri):
    """Connected-piece label per welded vertex (union-find over triangle edges)."""
    par = np.arange(n)

    def find(a):
        while par[a] != a:
            par[a] = par[par[a]]
            a = par[a]
        return a
    for a, b, c in tri:
        for u, v in ((a, b), (a, c)):
            ru, rv = find(u), find(v)
            if ru != rv:
                par[ru] = rv
    return np.array([find(i) for i in range(n)])


def trace_leg(pos, start, paw, top):
    """Follow one leg from its paw upward; stop when its blob widens into the torso. start is the paw's own lowest
    height: in a lunge each paw stands at a different height. Claw tips and fur strands make tiny blobs, so only
    cross-sections of at least LIMB_CELLS count, and a few empty slices in a row are tolerated."""
    track, last, miss = [], paw, 0
    for h in np.arange(start + 0.01, top, 0.01):
        band = pos[np.abs(pos[:, 1] - h) < 0.006]
        bs = [b for b in blobs(band[:, [0, 2]]) if b[1] >= LIMB_CELLS and np.linalg.norm(b[0] - last) < 0.15]
        if not bs:
            miss += 1
            if miss > 3:
                break
            continue
        c, area, _ = min(bs, key=lambda b: np.linalg.norm(b[0] - last))
        if area > TORSO_CELLS:
            break
        miss = 0
        track.append((h, c[0], c[1]))
        last = c
    return np.array(track).reshape(-1, 3)


def at(track, frac):
    """Point on a leg trace at a fraction of its height range, as glTF (x, y, z)."""
    h0, h1 = track[0, 0], track[-1, 0]
    h = h0 + (h1 - h0) * frac
    i = int(np.clip(np.searchsorted(track[:, 0], h), 0, len(track) - 1))
    return np.array([track[i, 1], track[i, 0], track[i, 2]])


def fit(path, landmarks=None):
    g = glb.Glb(path)
    pos = g.pos
    lo, hi = pos.min(0), pos.max(0)
    ground, height, length = lo[1], hi[1] - lo[1], hi[2] - lo[2]
    # paws
    low = pos[pos[:, 1] < ground + 0.06 * height]
    feet = sorted(blobs(low[:, [0, 2]]), key=lambda b: -b[1])[:4]
    if len(feet) < 4:
        raise SystemExit("found %d paws" % len(feet))
    cz = np.mean([f[0][1] for f in feet])
    legs = {}
    starts = {}
    for c, _, idx in feet:
        side = "L" if c[0] > 0 else "R"
        end = "Fore" if c[1] > cz else "Hind"
        legs[side + end] = c
        starts[side + end] = low[idx][:, 1].min()
    if len(legs) != 4:
        raise SystemExit("paws do not split into four quadrants: %s" % sorted(legs))
    tracks = {k: trace_leg(pos, starts[k], c, ground + 0.7 * height) for k, c in legs.items()}
    for k, t in tracks.items():
        if len(t) < 5:
            raise SystemExit("leg %s traced only %d slices" % (k, len(t)))
    belly = min(t[-1, 0] for t in tracks.values())
    # spine line between the hips and the withers
    hip_z = np.mean([tracks[k][-1, 2] for k in ("LHind", "RHind")])
    fore_z = np.mean([tracks[k][-1, 2] for k in ("LFore", "RFore")])
    mid = pos[np.abs(pos[:, 0]) < 0.12]
    spine = []
    for z in np.linspace(hip_z, fore_z, SPINE_BONES + 1):
        s = mid[np.abs(mid[:, 2] - z) < 0.015]
        under = s[:, 1].min() if len(s) else belly
        back = np.percentile(s[:, 1], 75) if len(s) else belly + 0.2
        spine.append(np.array([0.0, under + 0.55 * (back - under), z]))
    zs = np.array([q[2] for q in spine])
    fit_y = np.polyval(np.polyfit(zs, [q[1] for q in spine], 2), zs)
    spine = [np.array([0.0, y, z]) for y, z in zip(fit_y, zs)]
    bones = []

    def bone(name, parent, head, tail):
        bones.append({"name": name, "parent": parent, "head": [round(float(v), 5) for v in head],
                      "tail": [round(float(v), 5) for v in tail]})

    pelvis = spine[0]
    bone("Root", None, [0, ground, pelvis[2]], [0, ground, pelvis[2] + 0.1])
    bone("Hips", "Root", pelvis, spine[1])
    for i in range(1, SPINE_BONES):
        bone("Spine%d" % i, "Hips" if i == 1 else "Spine%d" % (i - 1), spine[i], spine[i + 1])
    chest = "Spine%d" % (SPINE_BONES - 1)
    withers = spine[-1]
    # head and neck
    front = pos[(pos[:, 2] > hi[2] - 0.14 * length) & (np.abs(pos[:, 0]) < 0.15)]
    skull = np.array([0.0, np.percentile(front[:, 1], 60), np.percentile(front[:, 2], 40)])
    muzzle = front[front[:, 2] > np.percentile(front[:, 2], 85)]
    nose = muzzle[np.argmax(muzzle[:, 2])]
    chin = muzzle[np.argmin(muzzle[:, 1])]
    hinge = np.array([0.0, skull[1] - 0.35 * (skull[1] - chin[1]), skull[2] - 0.02])
    mouth = np.array([0.0, (nose[1] + chin[1]) / 2, nose[2] - 0.02])
    if landmarks:
        # a sculpt posed with its head turned or tilted: the measured face wins over the midline guesses above
        lm = {k: np.array(v, float) for k, v in landmarks.items() if not k.startswith("_")}
        skull, nose, chin, hinge, mouth = lm["skull"], lm["nose"], lm["chin"], lm["hinge"], lm["mouth"]
    neck = [withers + (skull - withers) * t for t in np.linspace(0, 1, NECK_BONES + 1)]
    for i in range(NECK_BONES):
        bone("Neck%d" % (i + 1), chest if i == 0 else "Neck%d" % i, neck[i], neck[i + 1])
    bone("Head", "Neck%d" % NECK_BONES, skull, nose)
    bone("Jaw", "Head", hinge, chin)
    bones[-1]["mouth"] = [round(float(v), 5) for v in mouth]
    # legs
    for k, t in tracks.items():
        side = k[0]
        top = np.array([t[-1, 1], t[-1, 0], t[-1, 2]])
        paw = np.array([t[0, 1], t[0, 0] - 0.01, t[0, 2]])
        toe = paw + np.array([0, 0, 0.06])
        if k.endswith("Fore"):
            carpus, elbow = at(t, 0.18), at(t, 0.62)
            shoulder = top
            bone(side + "_Scapula", chest, [np.sign(top[0]) * 0.08, withers[1], withers[2]], shoulder)
            bone(side + "_UpperArm", side + "_Scapula", shoulder, elbow)
            bone(side + "_Forearm", side + "_UpperArm", elbow, carpus)
            bone(side + "_ForePaw", side + "_Forearm", carpus, paw)
            bone(side + "_ForeToes", side + "_ForePaw", paw, toe)
        else:
            hock, stifle = at(t, 0.30), at(t, 0.64)
            hip = top + np.array([0, (pelvis[1] - top[1]) / 3, 0])
            bone(side + "_Thigh", "Hips", hip, stifle)
            bone(side + "_Shin", side + "_Thigh", stifle, hock)
            bone(side + "_HindPaw", side + "_Shin", hock, paw)
            bone(side + "_HindToes", side + "_HindPaw", paw, toe)
    # tail: centre_tail left it a separate piece, so take the largest midline piece that is not the body, and order
    # its points by hops over the mesh from where it meets the rump
    ids = glb.weld(pos, 1e-5)
    weld_pos = np.zeros((ids.max() + 1, 3))
    weld_pos[ids] = pos
    tri = ids[g.idx]
    comp = components(len(weld_pos), tri)
    labels, counts = np.unique(comp, return_counts=True)
    body_label = labels[np.argmax(counts)]
    cands = [(c, l) for l, c in zip(labels, counts)
             if l != body_label and abs(weld_pos[comp == l, 0].mean()) < 0.1 and c > 1000]
    if cands:
        tail_label = max(cands)[1]
        tail_ids = np.nonzero(comp == tail_label)[0]
        body = weld_pos[comp == body_label]
        body = body[body[:, 2] < pelvis[2] + 0.1]
        grid = {}
        for b in body:
            grid.setdefault(tuple(np.floor(b / 0.03).astype(int)), []).append(b)
        best, start = 9.0, tail_ids[0]
        for t in tail_ids[::7]:
            k = np.floor(weld_pos[t] / 0.03).astype(int)
            for di in (-1, 0, 1):
                for dj in (-1, 0, 1):
                    for dk in (-1, 0, 1):
                        for b in grid.get((k[0] + di, k[1] + dj, k[2] + dk), ()):
                            dd = np.linalg.norm(b - weld_pos[t])
                            if dd < best:
                                best, start = dd, t
        adj = {}
        for a, b, c in tri[comp[tri[:, 0]] == tail_label]:
            for u, v in ((a, b), (b, c), (c, a)):
                adj.setdefault(u, set()).add(v)
                adj.setdefault(v, set()).add(u)
        hops, q = {start: 0}, deque([start])
        while q:
            u = q.popleft()
            for v in adj[u]:
                if v not in hops:
                    hops[v] = hops[u] + 1
                    q.append(v)
        reach = np.array(list(hops))
        d = np.array([hops[n] for n in reach], dtype=float)
        edges = np.linspace(0, d.max(), TAIL_BONES + 1)
        cents = [weld_pos[reach[(d >= edges[i]) & (d <= edges[i + 1])]].mean(0) for i in range(TAIL_BONES)]
        root = weld_pos[start]
        chain = [root] + cents[1:] + [weld_pos[reach[np.argmax(d)]]]
        for i in range(TAIL_BONES):
            bone("Tail%d" % (i + 1), "Hips" if i == 0 else "Tail%d" % i, chain[i], chain[i + 1])
        print("TAIL piece %d points, %d hops, root gap %.3f" % (len(reach), int(d.max()), best))
    else:
        # the tail is joined to the body (phase 1): flood from the rump midline through what lies behind the rump,
        # leaving out the hind legs below the hips, then order by hops as above
        rump_z = pelvis[2] - 0.05
        hind = np.concatenate([tracks[k] for k in ("LHind", "RHind")])
        idx = np.nonzero((weld_pos[:, 2] < rump_z) & (comp == body_label))[0]
        P = weld_pos[idx]
        dleg = np.full(len(P), 9.0)
        for h in hind:
            dleg = np.minimum(dleg, np.hypot(P[:, 0] - h[1], P[:, 2] - h[2]))
        idx = idx[~((dleg < 0.12) & (P[:, 1] < pelvis[1]))]
        mask = np.zeros(len(weld_pos), bool)
        mask[idx] = True
        adj = {}
        for a, b, c in tri[mask[tri].all(1)]:
            for u, v in ((a, b), (b, c), (c, a)):
                adj.setdefault(u, set()).add(v)
                adj.setdefault(v, set()).add(u)
        nodes = np.array(list(adj))
        start = nodes[np.argmin(np.linalg.norm(weld_pos[nodes] - [0.0, pelvis[1] + 0.05, rump_z], axis=1))]
        hops, q = {start: 0}, deque([start])
        while q:
            u = q.popleft()
            for v in adj[u]:
                if v not in hops:
                    hops[v] = hops[u] + 1
                    q.append(v)
        reach = np.array(list(hops))
        d = np.array([hops[n] for n in reach], dtype=float)
        edges = np.linspace(0, d.max(), TAIL_BONES + 1)
        cents = [weld_pos[reach[(d >= edges[i]) & (d <= edges[i + 1])]].mean(0) for i in range(TAIL_BONES)]
        root = np.array([0.0, pelvis[1], rump_z])
        chain = [root] + cents[1:] + [weld_pos[reach[np.argmax(d)]]]
        for i in range(TAIL_BONES):
            bone("Tail%d" % (i + 1), "Hips" if i == 0 else "Tail%d" % i, chain[i], chain[i + 1])
        print("TAIL joined: %d points, %d hops" % (len(reach), int(d.max())))
    for k, t in tracks.items():
        print("LEG %s trace %.3f..%.3f (%d slices)" % (k, t[0, 0], t[-1, 0], len(t)))
    return pos, bones


def overlay(pos, bones, out):
    pick = pos[np.random.default_rng(0).choice(len(pos), min(len(pos), 60000), replace=False)]
    lo, hi = pos.min(0), pos.max(0)
    for name, (a, b) in (("side", (2, 1)), ("top", (2, 0)), ("front", (0, 1))):
        W = 900
        span = max(hi[a] - lo[a], hi[b] - lo[b]) * 1.1
        c0, c1 = (lo[a] + hi[a]) / 2, (lo[b] + hi[b]) / 2

        def px(p):
            return (W / 2 + (p[a] - c0) / span * W, W / 2 - (p[b] - c1) / span * W)
        im = Image.new("RGB", (W, W), (235, 235, 238))
        d = ImageDraw.Draw(im)
        for p in pick:
            x, y = px(p)
            d.point((x, y), fill=(150, 150, 160))
        for bn in bones:
            h, t = px(bn["head"]), px(bn["tail"])
            col = (200, 30, 30) if bn["name"].startswith("L") else (30, 60, 200) if bn["name"].startswith("R_") else (20, 140, 40)
            d.line([h, t], fill=col, width=3)
            d.ellipse([h[0] - 4, h[1] - 4, h[0] + 4, h[1] + 4], fill=col)
        im.save(os.path.join(out, "skeleton_%s.png" % name))


def main():
    path = os.path.abspath(sys.argv[1])
    stem = os.path.splitext(os.path.basename(path))[0]
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(ROOT, "work/boss_import", stem)
    os.makedirs(out, exist_ok=True)
    lm = json.load(open(sys.argv[3])) if len(sys.argv) > 3 else None
    pos, bones = fit(path, lm)
    with open(os.path.join(out, "skeleton.json"), "w") as f:
        json.dump({"source": os.path.basename(path), "frame": "glTF: +Y up, +Z face, +X the beast's left", "bones": bones}, f, indent=1)
    overlay(pos, bones, out)
    print("BONES", len(bones), "->", out)


if __name__ == "__main__":
    main()

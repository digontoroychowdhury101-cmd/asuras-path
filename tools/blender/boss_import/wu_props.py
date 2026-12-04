"""Find Sovereign Wu's owned props in the supplied sculpts by base colour and connectivity (read-only).

    python tools/blender/boss_import/wu_props.py GLB OUTDIR

The prompt pack asks for the staff orb, the five star charms (phase 1), the five red orbs and eight halo sections
(phase 2) as separately addressable props. Some are free shells, some are fused into the body. Each face takes the
base-colour texel at its centroid UV; glow classes are lavender (charms, staff sphere) and crimson (orbs, halo, eye).
Faces of a class are grouped by welded-vertex connectivity; groups of 300+ faces are reported with bounds and centre
(glTF frame: +Y up, the face toward +Z, +X her left). Writes OUTDIR/props.json and props.npy (group id per face, -1 none).
"""
import io
import json
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "../../.."))
sys.path.insert(0, os.path.join(ROOT, "tools/blender/bull_import"))
import glb  # noqa: E402


def diffuse(g):
    for i, im in enumerate(g.json["images"]):
        if "diffuse" in (im.get("name") or ""):
            return np.asarray(Image.open(io.BytesIO(g.image(i))).convert("RGB"), dtype=np.float32) / 255
    raise SystemExit("no diffuse image")


def classes(rgb):
    r, gg, b = rgb[:, 0], rgb[:, 1], rgb[:, 2]
    mx, mn = rgb.max(1), rgb.min(1)
    sat = (mx - mn) / np.maximum(mx, 1e-6)
    lav = (b > 0.55) & (b > r + 0.04) & (b > gg + 0.08) & (mx > 0.55)
    red = (r > 0.45) & (r > gg * 2.2) & (r > b * 1.8) & (sat > 0.55)
    return lav, red


def groups(idx, ids, mask):
    sel = np.nonzero(mask)[0]
    parent = {}
    def find(x):
        while parent.setdefault(x, x) != x:
            parent[x] = parent[parent[x]]
            x = parent[x]
        return x
    # union faces through shared welded vertices
    first = {}
    for f in sel:
        for v in ids[idx[f]]:
            if v in first:
                a, b = find(first[v]), find(f)
                if a != b:
                    parent[a] = b
            else:
                first[v] = f
    return sel, np.array([find(f) for f in sel])


def main():
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    g = glb.Glb(src)
    tex = diffuse(g)
    h, w, _ = tex.shape
    uvc = g.uv[g.idx].mean(1)
    px = np.clip((uvc[:, 0] % 1) * w, 0, w - 1).astype(int)
    py = np.clip((uvc[:, 1] % 1) * h, 0, h - 1).astype(int)
    rgb = tex[py, px]
    ids = glb.weld(g.pos, 1e-5)
    cen = g.pos[g.idx].mean(1)
    label = np.full(len(g.idx), -1, np.int32)
    report = []
    for name, mask in zip(("lavender", "crimson"), classes(rgb)):
        sel, root = groups(g.idx, ids, mask)
        uniq, inv, cnt = np.unique(root, return_inverse=True, return_counts=True)
        for k in np.argsort(-cnt):
            if cnt[k] < 300:
                break
            faces = sel[inv == k]
            gid = len(report)
            label[faces] = gid
            c = cen[faces]
            report.append({"id": gid, "class": name, "faces": int(cnt[k]), "centre": c.mean(0).round(3).tolist(),
                           "lo": c.min(0).round(3).tolist(), "hi": c.max(0).round(3).tolist()})
        print(name, int(mask.sum()), "faces,", sum(1 for r in report if r["class"] == name), "groups >= 300")
    for r in report:
        print("  %2d %-8s %6d c %s size %s" % (r["id"], r["class"], r["faces"], r["centre"],
              [round(b - a, 3) for a, b in zip(r["lo"], r["hi"])]))
    np.save(os.path.join(out, "props.npy"), label)
    with open(os.path.join(out, "props.json"), "w") as f:
        json.dump(report, f, indent=1)


if __name__ == "__main__":
    main()

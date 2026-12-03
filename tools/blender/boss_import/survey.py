"""Read-only survey of every supplied boss sculpt in work/boss_inputs/glb: bounds, triangles, connected shells and textures.

    python3 tools/blender/boss_import/survey.py [name-substring ...]

Boss-agnostic copy of tools/blender/shen_import/survey.py (Shen's own files stay with Shen's task). Writes
work/boss_import/<stem>/survey.json and shells.npy (shell id per triangle). Nothing is modified.
"""
import json
import os
import struct
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "../../.."))
sys.path.insert(0, os.path.join(ROOT, "tools/blender/bull_import"))
import glb  # noqa: E402

SRC = os.path.join(ROOT, "work/boss_inputs/glb")
OUT = os.path.join(ROOT, "work/boss_import")
# Upload meshes must stay at or under this many triangles each (CLAUDE.md: 18-20k, never decimate).
CHUNK = 18000


def png_size(b):
    if b[:8] == b"\x89PNG\r\n\x1a\n":
        return list(struct.unpack(">II", b[16:24]))
    return "not png"


def survey(path):
    stem = os.path.splitext(os.path.basename(path))[0]
    out = os.path.join(OUT, stem)
    os.makedirs(out, exist_ok=True)
    g = glb.Glb(path)
    lo, hi = g.pos.min(0), g.pos.max(0)
    ids = glb.weld(g.pos, 1e-5)
    shell = glb.shells(g.idx, ids)
    uniq, inv, cnt = np.unique(shell, return_inverse=True, return_counts=True)
    order = np.argsort(-cnt)
    cen = g.pos[g.idx].mean(1)
    rows = []
    for r in order[:40]:
        m = inv == r
        rows.append({"tris": int(cnt[r]), "lo": cen[m].min(0).round(3).tolist(), "hi": cen[m].max(0).round(3).tolist()})
    np.save(os.path.join(out, "shells.npy"), inv.astype(np.int32))
    info = {
        "file": os.path.basename(path), "tris": len(g.idx), "verts": len(g.pos), "welded_verts": int(ids.max() + 1),
        "lo": lo.round(4).tolist(), "hi": hi.round(4).tolist(), "size": (hi - lo).round(4).tolist(),
        "shells": len(uniq), "shells_over_100": int((cnt > 100).sum()), "min_chunks": int(-(-len(g.idx) // CHUNK)),
        "images": [{"name": im.get("name"), "size": png_size(g.image(i))} for i, im in enumerate(g.json.get("images", []))],
        "materials": len(g.json.get("materials", [])), "meshes": len(g.json.get("meshes", [])),
        "skins": len(g.json.get("skins", [])), "animations": len(g.json.get("animations", [])),
        "top_shells": rows,
    }
    with open(os.path.join(out, "survey.json"), "w") as f:
        json.dump(info, f, indent=1)
    return info


def main():
    wanted = [a.lower() for a in sys.argv[1:]]
    files = sorted(f for f in os.listdir(SRC) if f.endswith(".glb"))
    if wanted:
        files = [f for f in files if any(w in f.lower() for w in wanted)]
    if not files:
        raise SystemExit("no GLB matched in " + SRC)
    for f in files:
        i = survey(os.path.join(SRC, f))
        print("%-44s tris %7d  chunks>=%2d  shells %5d (>100: %3d)  size %s  maps %s  skins %d anims %d" % (
            f, i["tris"], i["min_chunks"], i["shells"], i["shells_over_100"], i["size"],
            [im["size"] for im in i["images"]], i["skins"], i["animations"]))


if __name__ == "__main__":
    main()

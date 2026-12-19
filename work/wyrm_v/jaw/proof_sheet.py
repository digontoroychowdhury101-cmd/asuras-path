"""Skarn jaw proof (19 Dec, no Blender): python work/wyrm_v/jaw/proof_sheet.py
Builds proof/range.jpg (old vs new at 0/15/30/40 from four views), proof/roar.jpg, proof/clips.jpg (Strike and
DescendingThunder at their widest frame, old beside new), and proof/PROOF.md (tri counts, rest/bone diff, sha256 of every
upload file, stretch per angle)."""
import hashlib, json, os
import numpy as np
from PIL import Image, ImageDraw
J = os.path.join(os.path.dirname(os.path.abspath(__file__))); P = os.path.join(J, "proof")
def tile(path, w):
    return Image.open(path).convert("RGB").resize((w, w)) if os.path.exists(path) else Image.new("RGB", (w, w), (90, 0, 0))
def grid(rows, w, out, labels):
    im = Image.new("RGB", (w * len(rows[0]), (w + 20) * len(rows)), (24, 24, 26)); d = ImageDraw.Draw(im)
    for i, row in enumerate(rows):
        for j, p in enumerate(row):
            im.paste(tile(p, w), (j * w, i * (w + 20) + 20)); d.text((j * w + 6, i * (w + 20) + 4), labels[i][j], fill=(235, 235, 235))
    im.save(out, quality=90)
A = [0, 15, 30, 40]; V = ["side", "front", "below", "q1"]
grid([[os.path.join(P, "%s_%02d_%s.png" % (s, a, v)) for v in V for s in ("old", "new")] for a in A], 300, os.path.join(P, "range.jpg"),
     [["%s %s %d deg" % (s, v, a) for v in V for s in ("old", "new")] for a in A])
grid([[os.path.join(P, "%s_%02d_roar.png" % (s, a)) for s in ("old", "new")] for a in (30, 40)], 640, os.path.join(P, "roar.jpg"),
     [["%s roar close-up %d deg" % (s, a) for s in ("old", "new")] for a in (30, 40)])
C = [("Strike", 0.43), ("DescendingThunder", 1.2)]
grid([[os.path.join(P, "clips_%s" % s, "%s_%s_%.2f.png" % (c, v, t)) for v in ("q1", "side") for s in ("old", "new")] for c, t in C], 480,
     os.path.join(P, "clips.jpg"), [["%s %.2fs %s %s" % (c, t, v, s) for v in ("q1", "side") for s in ("old", "new")] for c, t in C])
man = json.load(open(os.path.join(J, "rig_cut3", "manifest.json")))
old_rest = json.load(open("tools/animation/wyrm/data/rest.json"))["bones"]
new_rest = json.load(open(os.path.join(J, "rest_new.json")))["bones"] if os.path.exists(os.path.join(J, "rest_new.json")) else []
on, nn = {b["name"]: b for b in old_rest}, {b["name"]: b for b in new_rest}
moved = [k for k in on if k in nn and np.abs(np.array(on[k]["matrix_local"]) - np.array(nn[k]["matrix_local"])).max() > 1e-6]
up = os.path.join(J, "upload")
sha = {f: hashlib.sha256(open(os.path.join(up, f), "rb").read()).hexdigest() for f in sorted(os.listdir(up)) if f.endswith((".glb", ".png"))}
rng = {s: json.load(open(os.path.join(P, "%s_range.json" % s))) for s in ("old", "new") if os.path.exists(os.path.join(P, "%s_range.json" % s))}
L = ["# Skarn jaw proof, 19 Dec", "", "## Chunks (tris)", ""] + ["- %s %d" % (c["name"], c["tris"]) for c in man["chunks"]]
L += ["", "Total %d tris in %d chunks (max %d)." % (sum(c["tris"] for c in man["chunks"]), len(man["chunks"]), max(c["tris"] for c in man["chunks"])), "",
      "## Bones", "", "Old %d, new %d. Added: %s. Removed: %s. Rest frames changed: %s." % (len(on), len(nn), sorted(set(nn) - set(on)) or "none",
      sorted(set(on) - set(nn)) or "none", moved or "none"), "", "## Stretch (worst edge length / rest, head within 0.35 units)", ""]
for s, r in rng.items():
    L += ["- %s: " % s + ", ".join("%s deg %.1fx (%d edges >2x)" % (a, v["max_ratio"], v["over2"]) for a, v in r.items())]
L += ["", "## sha256 of the files that would upload", ""] + ["- %s %s" % (f, h) for f, h in sha.items()]
open(os.path.join(P, "PROOF.md"), "w", encoding="utf-8").write("\n".join(L) + "\n")
print("\n".join(L))

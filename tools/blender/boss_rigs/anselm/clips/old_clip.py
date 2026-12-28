"""python old_clip.py CLIP.rbxmx OUT.npz [TABLE.luau]: a clip as the game draws it on the new skeleton (tools/pose_old_clip.luau), as a posed file (D pictures x 178 joints x 3 x 4, K the polearm) for grip_gate.py. TABLE: what the clip draws on the new joints (joint_table.py). One at a time."""
import re, sys
import xml.etree.ElementTree as ET
from pathlib import Path
import numpy as np
HERE = Path(__file__).resolve().parent; ROOT = HERE.parents[4]; sys.path.insert(0, str(ROOT / "tools"))


def clip(path):
    """each limb's keys (time, x y z and the nine numbers of its turn), its parent, the clip's length"""
    keys, paths, last = {}, {}, 0.0; P = lambda e, tag, name: next((x for x in e.find("Properties") if x.tag == tag and x.get("name") == name), None)
    def walk(e, parent, t):
        name = P(e, "string", "Name").text; w = P(e, "float", "Weight"); paths[name] = parent; keys.setdefault(name, [])
        if w is None or float(w.text) > 0: keys[name].append([t] + [float(c.text) for c in P(e, "CoordinateFrame", "CFrame")])
        for c in e.findall("Item"):
            if c.get("class") == "Pose": walk(c, name, t)
    for k in sorted((e for e in ET.parse(path).iter("Item") if e.get("class") == "Keyframe"), key=lambda e: float(P(e, "float", "Time").text)):
        t = float(P(k, "float", "Time").text); last = max(last, t)
        for e in k.findall("Item"):
            if e.get("class") == "Pose": walk(e, None, t)
    return keys, paths, last


def posed(path, table=None):
    import lune_compat
    keys, paths, last = clip(path); job = ROOT / "tools/pose_old_clip_job.luau"; nums = lambda k: "{" + ",".join("%.7g" % x for x in k) + "}"
    job.write_text("return { Last = %r, Paths = {%s}, Keys = {%s}, Table = %s }\n" % (last, ",".join('%s=%s' % (n, '"%s"' % p if p else "false") for n, p in paths.items()), ",\n".join("%s={%s}" % (n, ",".join(map(nums, k))) for n, k in keys.items()), re.search(r"return (\{.*\})", Path(table).read_text(encoding="utf8"), re.S)[1] if table else "nil"), encoding="utf8")
    try: r = lune_compat.run(ROOT / "tools/pose_old_clip.luau")
    finally: job.unlink()
    out = r.stdout if hasattr(r, "stdout") else str(r); rows = [{w[0]: np.array(w[1:], float) for w in (part.split(" ") for part in line[5:].split("|"))} for line in out.splitlines() if line.startswith("POSE ")]; assert rows, str(r)[-1500:]; return rows


if __name__ == "__main__":
    rows = posed(*([sys.argv[1]] + sys.argv[3:4])); cols = [str(c) for c in np.load(HERE / "gate_data.npz")["cols"]]; m = lambda r, n: r[n].reshape(3, 4); rides = lambda n: "Skull" if any(k in n for k in ("Hair", "Beard", "Skull")) else "Chest" if n.startswith("Bead") else "LowerTorso"
    def of(r, n): b = n.removeprefix("Sk_"); return m(r, b if b in r else rides(b))
    D = np.array([[of(r, n) for n in cols] for r in rows], "f4"); K = np.array([np.vstack([m(r, "Glaive"), (0, 0, 0, 1)]) for r in rows], "f4"); np.savez_compressed(sys.argv[2], D=D, K=K); far = [n for n in cols if n.removeprefix("Sk_") not in rows[0]]
    print(D.shape, "| follow a neighbour:", len(far), "| fists closed, right and left, least:", np.min([r["closed"] for r in rows], 0).round(2))

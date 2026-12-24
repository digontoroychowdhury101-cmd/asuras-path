"""The Listener's skirt gets its bones: from the baked model (listener.py) to the two files the importer takes. Numpy only, a few seconds.

    python tools/blender/opening_cast/listener_skin.py frames SPLIT.npz CLOTH.json CLIPDIR OUT.npz     the skirt in every clip, for listener_look.py
    python tools/blender/opening_cast/listener_skin.py export GAME.glb SPLIT.npz CLOTH.json CLIPDIR OUTDIR MASTERMAPS

MASTERMAPS is the folder of 2048 maps the bake left (textures/master); they take the place of the 1024 ones inside GAME.glb.

export writes OUTDIR/Listener_v1_Robe.glb (the skirt, skinned to CLOTH.json's bones) and Listener_v1_Props.glb (the 14 stiff pieces), the pair
tools/animation/opening_cast/bind_skin.py takes, and checks the reduced skirt in every clip against the detailed one."""
import json
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "shen_import"), str(HERE.parent / "bull_import")]
import listener_robe as robe  # noqa: E402
from listener_rig import REST  # noqa: E402

ROBE = "Listener_LowerTorso"


def moves(cloth, folder):
    """{clip: the skirt's bones in every frame}, from the game's cloth code."""
    out = {}
    for f in sorted(Path(folder).glob("Monk_*.json")):
        poses = [{k: np.array(m).reshape(4, 4) @ np.linalg.inv(REST[k]) for k, m in x["parts"].items()} for x in json.loads(f.read_text())["frames"]]
        out[f.stem] = robe.run(cloth, poses).astype("f4")
    return out


def load(split, cloth):
    z, w = np.load(split), np.load(Path(cloth).with_suffix(".npz"))
    return json.loads(Path(cloth).read_text()), z["LowerTorso/V"], z["LowerTorso/T"], w["J"].astype(int), w["W"]


def stretch(P, F, J, W, D):
    """The most any edge longer than a finger's width grows in this frame, 999 of 1000."""
    e = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]])
    a = np.linalg.norm(P[e[:, 0]] - P[e[:, 1]], axis=1)
    e, a = e[a > 0.05], a[a > 0.05]
    p = robe.skin(D, J, W, P)
    return float(np.percentile(np.linalg.norm(p[e[:, 0]] - p[e[:, 1]], axis=1) / a, 99.9))


def meshes(path):
    """{name: (points in root space, normals, uv, triangles)} and the file itself."""
    import glb
    g = glb.Glb(path)
    out = {}
    for n in g.json["nodes"]:
        if "mesh" not in n or not n["name"].startswith("Listener_"):
            continue
        assert "rotation" not in n and "scale" not in n, n["name"]
        parts, at = [], 0
        for p in g.json["meshes"][n["mesh"]]["primitives"]:
            v = g.acc(p["attributes"]["POSITION"]) + np.array(n.get("translation", (0, 0, 0)))
            uv = g.acc(p["attributes"]["TEXCOORD_0"]) if "TEXCOORD_0" in p["attributes"] else np.zeros((len(v), 2))
            parts.append((v, g.acc(p["attributes"]["NORMAL"]), uv, g.acc(p["indices"]).reshape(-1, 3).astype(int) + at))
            at += len(v)
        out[n["name"].split(".")[0]] = tuple(np.concatenate(x) for x in zip(*parts))
    return out, g


def sharp(g, folder):
    """The model file's pictures at full size, in its own order: colour, normal, and roughness with metal in one."""
    import io
    from types import SimpleNamespace

    from PIL import Image
    read = lambda k: Image.open(next(Path(folder).glob(f"*_{k}_2048.png")))
    pics = []
    for im in g.json["images"]:
        kind = next(k for k in ("Color", "Normal", "Rough") if k in im["name"])
        pic = read(kind).convert("RGB")
        if kind == "Rough":                                      # glTF: green is roughness, blue is metal
            pic = Image.merge("RGB", (Image.new("L", pic.size, 255), read("Rough").convert("L"), read("Metal").convert("L")))
        b = io.BytesIO()
        pic.save(b, "PNG", optimize=True)
        pics.append(b.getvalue())
        im["name"], im["mimeType"] = f"ListenerBody_{kind}", "image/png"
    return SimpleNamespace(json=g.json, image=pics.__getitem__)


def export(game, split, cloth, clips, out, maps):
    out = Path(out)
    cloth, V, T, J0, W0 = load(split, cloth)
    piece, g = meshes(game)
    assert len(piece) == 15 and ROBE in piece, sorted(piece)
    P, N, uv, F = piece[ROBE]
    J, W, off = robe.carry(P, F, V, *robe.once(J0, W0))
    assert off.max() < 0.12 and np.allclose(W.sum(1), 1, atol=1e-3), off.max()
    worst = {}
    for name, D in moves(cloth, clips).items():
        few = range(0, len(D), max(1, len(D) // 12))
        worst[name] = (max(stretch(P, F, J, W, D[i]) for i in few), max(stretch(V, T, J0, W0, D[i]) for i in few))
    for name, (a, b) in worst.items():
        print(name.ljust(22), f"reduced {a:.2f}  detailed {b:.2f}")
    assert all(a < 1.35 * b + 0.3 for a, b in worst.values()), "a panel is caught on its neighbour, or the reduction tore the weights"
    if g.json.get("images"):
        g = sharp(g, maps)
        out.mkdir(parents=True, exist_ok=True)
        import build_game
        import glb
        build_game.write_skinned(out / "Listener_v1_Robe.glb", g, [(ROBE, P, N, uv, F, J, W)], cloth["bones"])
        glb.write(out / "Listener_v1_Props.glb", g, [(k, *v) for k, v in piece.items() if k != ROBE])
    print("skirt", len(F), "triangles,", len(cloth["bones"]), "bones")


if __name__ == "__main__":
    if sys.argv[1] == "frames":
        c, V, T, J, W = load(*sys.argv[2:4])
        np.savez_compressed(sys.argv[5], V=V.astype("f4"), J=J.astype("u1"), W=W.astype("f4"), **moves(c, sys.argv[4]))
    else:
        export(*sys.argv[2:])

"""Anselm's poses as black shapes from the player's fight camera, the player standing in front: seconds a strip, no Blender, no bake.

    python tools/animation/opening_cast/black_strip.py OUT.png [answer ...]      (shen_answers.DRAFTS; all of them without a name)

Top row the clip players have, below it the draft, then the draft from the side. Only the keyed poses: no cloth, no arm clearing.
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from stalk_lens import HALF, lens  # noqa: E402
MAIN = next(p for p in HERE.parents if (p / "assets/build/grandmaster_shen/Shen_P1_Game.glb").exists())  # the models are not in Git
SCALE, SOLE, W, HI = 1.3, -3.1924, 460, 320
KIND = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDE = {"SCALAR": 1, "VEC3": 3, "VEC4": 4, "VEC2": 2, "MAT4": 16}


def glb(path):
    b = path.read_bytes()
    n = struct.unpack("<I", b[12:16])[0]
    j, data = json.loads(b[20:20 + n]), b[28 + n:]

    def read(i):
        a = j["accessors"][i]
        v, w, k = j["bufferViews"][a["bufferView"]], WIDE[a["type"]], np.dtype(KIND[a["componentType"]])
        at, step = v.get("byteOffset", 0) + a.get("byteOffset", 0), v.get("byteStride", w * k.itemsize)
        raw = np.ndarray((a["count"], w), k, data, at, (step, k.itemsize))
        return raw.astype(float) / (np.iinfo(k).max if a.get("normalized") else 1)
    return j, read


def points(phase, key=lambda part, mesh: part):
    """{key(part, mesh): points}: the sculpt's points and its triangles' middles, each on the R15 part that carries it most (cloth on its nearest part)."""
    j, read = glb(MAIN / ("assets/build/grandmaster_shen/Shen_P%d_Game.glb" % phase))
    up = {c: i for i, n in enumerate(j["nodes"]) for c in n.get("children", ())}

    def part(i):
        while not j["nodes"][i]["name"].startswith("Sk_"):
            if i not in up:
                return "LowerTorso"
            i = up[i]
        name = j["nodes"][i]["name"][3:]
        return "LeftHand" if name.startswith("LFing") else name
    owner = [part(i) for i in j["skins"][0]["joints"]]
    out = {}
    for m in j["meshes"]:
        for p in m["primitives"]:
            v, tri = read(p["attributes"]["POSITION"]), read(p["indices"]).astype(int).reshape(-1, 3)
            jo, we = read(p["attributes"]["JOINTS_0"]).astype(int), read(p["attributes"]["WEIGHTS_0"])
            best = jo[np.arange(len(v)), we.argmax(1)]
            pts, own = np.vstack([v, v[tri].mean(1)]), np.concatenate([best, best[tri[:, 0]]])
            for k in np.unique(own):
                out.setdefault(key(owner[k], m["name"]), []).append(pts[own == k])
    j, read = glb(MAIN / ("assets/build/grandmaster_shen/Shen_P%d_Props.glb" % phase))
    for m in j["meshes"]:
        for p in m["primitives"]:
            v, tri = read(p["attributes"]["POSITION"]), read(p["indices"]).astype(int).reshape(-1, 3)
            out.setdefault(key("Glaive", ""), []).extend([v, v[tri].mean(1), v[tri[:, :2]].mean(1), v[tri[:, 1:]].mean(1)])
    return {k: np.vstack(v) for k, v in out.items()}


def camera(side=False, distance=7.0):
    """The game's own fight camera, locked on (stalk_lens.py: 70 degrees, the side step within 12 studs), or square from his right, in root space."""
    eye, f = (np.array([14.0, 4.2, 0.0]), None) if side else lens(distance)
    eye = eye / SCALE + (0, SOLE, 0)
    f = np.array([0, 3.9 / SCALE + SOLE, 0]) - eye if side else f
    f = f / np.linalg.norm(f)
    r = np.cross(f, (0, 1, 0))
    r /= np.linalg.norm(r)
    return eye, np.stack([r, np.cross(r, f), f]), HI / 2 / np.tan(np.radians(20 if side else HALF))


def project(P, cam):
    eye, R, k = cam
    q = (P - eye) @ R.T
    return np.stack([W / 2 + k * q[:, 0] / q[:, 2], HI / 2 - k * q[:, 1] / q[:, 2]], 1)


def player(d, cam, distance=7.0):
    """A plain grey fighter with his back to us, 5.2 studs tall, blade out to his right."""
    at = lambda x, y, z=0.0: tuple(project(np.array([[x, y, -distance + z]]) / SCALE + (0, SOLE, 0), cam)[0])  # noqa: E731
    size = cam[2] / np.linalg.norm(np.array([0, 0, -distance]) / SCALE - cam[0]) / SCALE
    for a, b, w in (((-.45, 0), (-.4, 2.2), .75), ((.5, 0), (.4, 2.2), .75), ((0, 2.3), (0, 4.0), 1.6), ((-.8, 4.0), (-1.1, 2.5), .5), ((.8, 4.0), (1.2, 2.6), .5), ((1.2, 2.6), (2.6, 4.6), .16)):
        d.line([at(*a), at(*b)], fill=(120, 124, 132), width=max(2, int(w * size)))
    x, y = at(0, 4.75)
    d.ellipse([x - .55 * size, y - .6 * size, x + .55 * size, y + .6 * size], fill=(120, 124, 132))


def cell(clip, t, cloud, side):
    cam = camera(side)
    world = clip.solve(clip.controls(t))[1]
    im = Image.new("L", (W, HI), 0)
    a = np.zeros((HI, W), np.uint8)
    for part, P in cloud.items():
        M = world[part]
        p = np.rint(project(P @ M[:3, :3].T + M[:3, 3], cam)).astype(int)
        p = p[(p[:, 0] >= 0) & (p[:, 0] < W) & (p[:, 1] >= 0) & (p[:, 1] < HI)]
        a[p[:, 1], p[:, 0]] = 255
    mask = Image.fromarray(a).filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3))
    im = Image.new("RGB", (W, HI), (206, 208, 212))
    d = ImageDraw.Draw(im)
    for z in np.arange(-4, 5, 2.0):  # floor lines across, two studs apart; the middle one is where he stood
        ends = np.array([[-9, 0, z], [9, 0, z]]) if not side else np.array([[0, 0, z], [0, -.25, z]])
        d.line([tuple(p) for p in project(ends / SCALE + (0, SOLE, 0), cam)], fill=(150, 80, 60) if z == 0 else (182, 184, 188), width=2 if z == 0 else 1)
    im.paste((14, 14, 16), mask=mask)
    if not side:
        player(ImageDraw.Draw(im), cam)
    return im


def main(out, names):
    import shen_answers as A
    drafts = {k: v for k, v in A.DRAFTS.items() if not names or k in names}
    font = ImageFont.truetype("C:/Windows/Fonts/segoeui.ttf", 16)
    rows, clouds = [], {}
    for name, (phase, make, times) in drafts.items():
        clouds.setdefault(phase, points(phase))
        old, new = A.today(phase, name), make()
        for label, clip, side in (("today", old, False), ("draft", new, False), ("draft, side", new, True)):
            rows.append(("P%d %s, %s" % (phase, name, label), [(t, cell(clip, t, clouds[phase], side)) for t in times]))
    im = Image.new("RGB", (W * max(len(r) for _, r in rows), (HI + 24) * len(rows)), (24, 24, 28))
    d = ImageDraw.Draw(im)
    for k, (label, cells) in enumerate(rows):
        for c, (t, picture) in enumerate(cells):
            im.paste(picture, (c * W, k * (HI + 24) + 24))
            d.text((c * W + 6, k * (HI + 24) + 2), "%.2f s%s" % (t, "   " + label if c == 0 else ""), font=font, fill="white")
    im.save(out)
    print("wrote", out, im.size)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2:])

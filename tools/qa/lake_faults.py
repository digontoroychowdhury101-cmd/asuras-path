#!/usr/bin/env python3
"""Throws the lake settings with hard faults out before anybody rates them (tools/qa/lake_six_take.py makes the pictures).

    python tools/qa/lake_faults.py FOLDER            # table, and FOLDER/faults.json
    python tools/qa/lake_faults.py --picture A.png   # only what one picture shows by itself: line, orange, black
    python tools/qa/lake_faults.py --selftest

Each limit is set on film 634, whose faults were seen by eye, and on today's light beside it. A reading is no rating."""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter
from scipy.ndimage import label, median_filter

LIMITS = {"line": 0.30, "orange": 0.12, "black": 0.15, "stands out": 0.45, "as today": 0.9, "temple": 0.8, "red": 0.5, "burnt": 0.03, "patches": 0.002, "patch": 2000, "ms": 1000 / 60}
STEP = 6  # CIE Lab: a difference the eye finds at once
CLEAR = 40  # CIE Lab: more than this nobody misses
COLOURS = ("gold",)


def picture(path, wide=960) -> np.ndarray:
    im = Image.open(path).convert("RGB")
    return np.asarray(im.resize((wide, round(im.height * wide / im.width)), Image.BOX), float)


def light(rgb: np.ndarray) -> np.ndarray:
    return rgb @ np.array([0.299, 0.587, 0.114])


def water(rgb: np.ndarray, bodies=None) -> np.ndarray:
    """The lake as the player's camera has it: under the far shore, over the bars at the bottom, without the two bodies."""
    h, w = rgb.shape[:2]
    keep = np.zeros((h, w), bool)
    keep[int(h * .42):int(h * .88), int(w * .03):int(w * .97)] = True
    keep[int(h * .78):, int(w * .38):int(w * .63)] = False  # the player's bars
    if bodies is not None:
        grown = Image.fromarray(np.uint8(bodies) * 255).resize((w, h), Image.NEAREST).filter(ImageFilter.MaxFilter(25))
        keep &= np.asarray(grown) == 0
    return keep


def longest_line(rgb: np.ndarray, keep: np.ndarray) -> float:
    """Length of the longest straight edge between bright and dark, as a share of the picture's width."""
    L = np.asarray(Image.fromarray(np.uint8(light(rgb))).filter(ImageFilter.GaussianBlur(2)), float)
    gap, best, w = 5, 0.0, L.shape[1]
    down, across = np.zeros_like(L), np.zeros_like(L)
    down[gap:-gap] = L[2 * gap:] - L[:-2 * gap]
    across[:, gap:-gap] = L[:, 2 * gap:] - L[:, :-2 * gap]
    size = np.hypot(down, across)
    ys, xs = np.nonzero((size > 22) & keep)
    if len(ys) < 40:
        return 0.0
    turn = np.degrees(np.arctan2(down[ys, xs], across[ys, xs]))
    for deg in range(-180, 180, 3):
        near = np.abs((turn - deg + 180) % 360 - 180) < 12
        if near.sum() < 40:
            continue
        x, y, a = xs[near], ys[near], np.radians(deg)
        off, along = np.round((x * np.cos(a) + y * np.sin(a)) / 3).astype(int), -x * np.sin(a) + y * np.cos(a)
        for o in np.unique(off):
            run = np.unique(np.round(along[off == o]).astype(int))
            if len(run) < 40:
                continue
            for part in np.split(run, np.nonzero(np.diff(run) > 8)[0] + 1):
                best = max(best, float(part[-1] - part[0]) / w)
    return best


def alone(rgb: np.ndarray, bodies=None) -> dict:
    keep = water(rgb, bodies)
    top, low = rgb.max(2), rgb.min(2)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    orange = (r > g) & (g > b) & (top > 70) & ((top - low) > 0.45 * top) & ((g - b) > 0.18 * (top - low))
    red = (r > 45) & (r > 2 * g) & (r > 2 * b)
    h, w = top.shape
    blocks = np.sort(light(rgb)[:h // 16 * 16, :w // 16 * 16].reshape(h // 16, 16, w // 16, 16).swapaxes(1, 2).reshape(-1, 256), 1)
    return {"line": round(longest_line(rgb, keep), 2), "orange": round(float((orange & keep).sum() / keep.sum()), 3),
            "red": round(float((red & keep).sum() / keep.sum()), 2),
            "black": round(float((blocks[:, 243] < 9).mean()), 3),
            "deepest": round(float(np.percentile(light(rgb)[keep], 10) / max(np.median(light(rgb)[keep]), 1)), 2)}  # the darkest tenth of the water against its middle: a hole reads .13 (film 1103)


def patches(rgb: np.ndarray) -> dict:
    """Hard dark patches in the open water, seen toward the temple: far darker than the water round them. Black alone would pass one that is lifted
    a little. Limits (Orchestrator, 26 Dec 2026): the share no higher than on the red water of film 1142 (.0019), none larger than the player's hat at
    16 studs (87 x 40 dots here). "black" asks for whole blocks and missed them; three fresh viewers did not."""
    c, keep = rgb / 255, water(rgb, None).copy()
    y = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92) @ np.array([0.2126, 0.7152, 0.0722])
    tone = np.where(y > 0.008856, 116 * np.cbrt(y) - 16, 903.3 * y)  # CIE L: how light the eye finds it
    keep[:int(rgb.shape[0] * .62)] = False  # above it lie the shore and the boat
    h, w = tone.shape
    for x0, x1 in ((.52, .585), (.79, .876)):  # the two brothers of this view: dark on purpose
        keep[:int(h * .8), int(w * x0):int(w * x1)] = False
    round_ = median_filter(tone, 41)
    dark = keep & (tone < .4 * round_) & (round_ - tone > 5)
    spots, n = label(dark, np.ones((3, 3)))
    return {"patches": round(float(dark.sum() / keep.sum()), 4), "patch": int(np.bincount(spots.ravel())[1:].max()) if n else 0}


THIRDS = {"stand": (.39, .45, .62, .88), "temple": (.63, .69, .77, .88)}  # rows; from the player far is over 47 studs, near under 17


def reds(rgb: np.ndarray, view: str, bodies=None) -> dict:
    """How much of the lake is red: far, in the middle and near, each for itself. Red only round him is not "the entire lake"."""
    h, w = rgb.shape[:2]
    top, a, b, low = THIRDS[view]
    keep = water(rgb, bodies)
    keep[int(h * top):int(h * .42) + 1, int(w * .15):int(w * .85)] = view == "stand"
    r, out = rgb[..., 0], {}
    red = (r > 45) & (r > 2 * rgb[..., 1]) & (r > 2 * rgb[..., 2])
    for name, (y0, y1) in {"far": (top, a), "middle": (a, b), "near": (b, low)}.items():
        part = slice(int(h * y0), int(h * y1))
        out[f"red {name}, {view}"] = round(float(red[part][keep[part]].mean()), 2)
    return out


def spot(rgb: np.ndarray, x: float, y: float) -> np.ndarray:
    h, w = rgb.shape[:2]
    i, j = min(max(int(y * h), 1), h - 2), min(max(int(x * w), 1), w - 2)
    return rgb[i - 1:i + 2, j - 1:j + 2].mean((0, 1))


def lab(rgb: np.ndarray) -> np.ndarray:
    c = np.asarray(rgb, float) / 255
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    xyz = c @ np.array([[0.4124, 0.2126, 0.0193], [0.3576, 0.7152, 0.1192], [0.1805, 0.0722, 0.9505]]) / np.array([0.9505, 1, 1.089])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.array([116 * f[1] - 16, 500 * (f[0] - f[1]), 200 * (f[1] - f[2])])


def told(a: np.ndarray, b: np.ndarray) -> float:
    return float(np.linalg.norm(lab(a) - lab(b)))


# Fractions of the picture, the same for every look: the cameras stand still. What it is, and what it must part from.
PLACES = {"temple": {"doorway": ((.469, .300, .542, .363), (.401, .315, .438, .363)), "stairs": ((.490, .398, .568, .537), (.333, .380, .417, .435)),
                     "roofs": ((.359, .278, .438, .370), (.688, .241, .792, .333))},
          "hall": {"great tower": ((.807, .370, .865, .537), (.583, .222, .646, .278)), "small tower": ((.698, .278, .729, .444), (.583, .222, .646, .278)),
                   "lions": ((.365, .500, .388, .583), (.260, .500, .313, .537))}}


def parts(rgb: np.ndarray, view: str) -> dict:
    """The temple as the player reads it (Orchestrator, 26 Dec): how far its doorway, stairs, roofs and towers part from what is beside them.
    `shapes` cannot say it from the hall: there it counts the speckled rock, which the mist is meant to take away."""
    h, w, _ = rgb.shape
    mid = lambda b: np.median(rgb[int(b[1] * h):int(b[3] * h), int(b[0] * w):int(b[2] * w)].reshape(-1, 3), axis=0)
    return {name: round(told(mid(a), mid(b)), 1) for name, (a, b) in PLACES[view].items()}


def shapes(rgb: np.ndarray, box) -> float:
    """How much drawing is left in a part of the picture: bare mist reads about 1, the temple in the first try's mist 2.3."""
    im = Image.fromarray(np.uint8(light(rgb)))
    fine = np.abs(np.asarray(im, float) - np.asarray(im.filter(ImageFilter.BoxBlur(8)), float))
    h, w = fine.shape
    x0, y0, x1, y1 = np.clip(box, 0, 1)
    return round(float(fine[int(y0 * h):int(y1 * h), int(x0 * w):int(x1 * w)].mean()), 2)


def outline(pairs: list, marks: dict) -> list:
    """The marks' rows with him in them: where the picture with him differs from the one without, inside the box of his bones."""
    rows = np.array([list(r) for r in marks["rows"]])
    H, W = rows.shape
    him = np.zeros((H, W), bool)
    small = lambda rgb: np.asarray(Image.fromarray(np.uint8(rgb)).resize((W, H), Image.BOX), float)
    for blow, without in pairs:
        a, b = small(blow), small(without)
        him |= np.array([[told(a[y, x], b[y, x]) >= STEP for x in range(W)] for y in range(H)])
    x0, y0, x1, y1 = marks["box"]
    ys, xs = (np.arange(H) + .5) / H, (np.arange(W) + .5) / W
    him &= ((ys >= y0) & (ys <= y1))[:, None] & ((xs >= x0) & (xs <= x1))[None]
    near = sum(np.roll(him, s, (0, 1)) for s in ((0, 1), (0, -1), (1, 0), (-1, 0)))
    him &= near >= 2  # a drifting wisp of mist is one lone cell
    rows[him & (rows == ".")] = "b"
    return ["".join(r) for r in rows]


def fight(rgb: np.ndarray, marks: dict) -> dict:
    rows = np.array([list(r) for r in marks["rows"]])
    H, W = rows.shape
    share = lambda c, n: (c + .5) / n
    edge, low = [], []  # low: the lower two fifths of him, his legs and the hem (Orchestrator, 26 Dec: they went into the lake)
    ys = np.nonzero((rows == "b").any(1))[0]
    knee = ys[0] + (ys[-1] - ys[0]) * .6 if len(ys) else H
    for y in range(H):
        for x in range(W):
            if rows[y, x] != "b":
                continue
            for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                if 0 <= y + dy < H and 0 <= x + dx < W and rows[y + dy, x + dx] == ".":
                    inside = spot(rgb, share(x - dx * .3, W), share(y - dy * .3, H))
                    outside = spot(rgb, share(x + dx * 1.6, W), share(y + dy * 1.6, H))
                    edge.append(told(inside, outside) >= STEP)
                    if y >= knee:
                        low.append(edge[-1])
    out = {"stands out": round(float(np.mean(edge)), 2) if edge else 0.0, "legs": round(float(np.mean(low)), 2) if low else 0.0}
    him = np.asarray(Image.fromarray(np.uint8(rows == "b") * 255).resize((rgb.shape[1], rgb.shape[0]), Image.NEAREST)) > 0
    out["burnt"] = round(float((rgb.min(2) > 235)[him].mean()), 3) if him.any() else 0.0  # cloth without a fold left in it
    seen = lambda x, y: rows[min(int(y * H), H - 1), min(int(x * W), W - 1)] == "."
    for where, points in marks["warnings"].items():
        got = [told(spot(rgb, x, y), spot(rgb, gx, gy)) for x, y, gx, gy in points if min(x, y, gx, gy) > 0 and max(x, y, gx, gy) < 1 and seen(x, y)]
        out["warning " + where] = round(float(np.median(got)), 1) if got else 0.0
    blade = np.array(marks["blade"])
    if len(blade) > 2:
        way = (blade[-1] - blade[0]) * (rgb.shape[1], rgb.shape[0])
        side = np.array([-way[1], way[0]]) / max(np.hypot(*way), 1) / (rgb.shape[1], rgb.shape[0])
        # The marks run along the dark back of the blade; its bright edge is what the eye follows. So the clearest place across the blade counts.
        across = lambda p: max(min(told(spot(rgb, *(p + side * i)), spot(rgb, *(p + side * o))) for o in (-40, 40)) for i in range(-20, 21, 4))
        out["blade"] = round(float(np.median([across(p) for p in blade])), 1)
        steel = [max(float(light(spot(rgb, *(p + side * i)))) for i in range(-20, 21, 4)) for p in blade]
        out["blade light"] = round(float(np.median(steel)))
        # the brightest of the lake round him, a two-hundredth of it: a glint there must not outshine the steel
        keep, (h, w) = water(rgb, rows != "."), rgb.shape[:2]
        x0, y0, x1, y1 = marks.get("box") or (0, 0, 1, 1)
        near = np.zeros_like(keep)
        near[int(h * y0):, max(int(w * (x0 - 1.5 * (x1 - x0))), 0):int(w * (x1 + 1.5 * (x1 - x0)))] = True
        lake = light(rgb)[keep & near]
        out["glint"] = round(float(np.percentile(lake, 99.5))) if lake.size else 0
    return out


def faults(read: dict, today: dict, cost: dict | None, form: int = 1) -> list:
    L, out = LIMITS, []
    for name, most in (("line", L["line"]), ("orange", L["orange"]), ("black", L["black"]), ("patches", L["patches"]), ("patch", L["patch"])):
        if read.get(name, 0) > most:
            out.append(f"{name} {read[name]} over {most}")
    if read.get("deepest", 1) < 0.4:
        out.append(f"the darkest tenth of the lake has {read['deepest']} of its middle: a hole, not a cloud")
    if read.get("burnt", 0) > L["burnt"]:
        out.append(f"{read['burnt'] * 100:.0f}% of him is burnt out")
    if read["stands out"] < L["stands out"]:
        out.append(f"he stands out on {read['stands out']} of his outline, under {L['stands out']}")
    if read.get("legs", 1) < max(L["stands out"], min(today.get("legs", 0), 1) * L["as today"]):
        out.append(f"his legs stand out on {read['legs']} of their outline, today {today.get('legs')}")
    if read.get("glint", 0) > read.get("blade light", 255):
        out.append(f"the lake glints at {read['glint']} beside him, his blade has {read['blade light']}")
    for name in [k for k in read if k.startswith("red ") and "," in k] if form == 2 else ():
        if read[name] < L["red"]:
            out.append(f"the lake is {name} on {read[name]} of it, under {L['red']}")
    for name in (n for view in PLACES.values() for n in view):
        if name in read and name in today and read[name] < today[name] * L["temple"]:
            out.append(f"{name} parts {read[name]} from what is beside it, {read[name] / today[name] * 100:.0f}% of today's {today[name]}")
    for name in ("warning near", "warning far", "blade"):
        if name in today and read.get(name, 0) < min(today[name], CLEAR) * L["as today"]:
            out.append(f"{name} {read.get(name, 0)}, today {today[name]}")
    for level, c in (cost or {}).items():
        if max(c["cpu"], c["gpu"]) > L["ms"]:
            out.append(f"{level} takes {max(c['cpu'], c['gpu']):.1f} ms")
    return out


def folder(at: Path) -> int:
    data, table = json.loads((at / "marks.json").read_text(encoding="utf-8")), {}
    cost = data.get("cost") or {}
    if not cost or "error" in cost:
        print("NO FRAME TIMES in this take:", cost.get("error", "not read"))
    for form in (1, 2):
        today = None
        pairs = [(picture(p.with_name(p.name.replace("_without", "_blow"))), picture(p)) for p in sorted(at.glob(f"form{form}_*_without.png"))]
        for n in sorted(int(name.split("_")[1]) for name in data["marks"] if name.startswith(f"form{form}_")):
            name = f"form{form}_{n}"
            marks = data["marks"][name]
            marks["rows"] = outline(pairs, marks)
            if n == 0:  # to be looked at: a wrong outline makes every reading of him wrong
                shown = picture(at / f"{name}_blow.png")
                cells = np.array([[c == "b" for c in r] for r in marks["rows"]])
                big = np.asarray(Image.fromarray(cells).resize((shown.shape[1], shown.shape[0])))
                Image.fromarray(np.uint8(np.where(big[..., None], shown * .5 + (0, 127, 0), shown))).save(at / f"{name}_outline.png")
            bodies = np.array([[c != "." for c in r] for r in marks["rows"]])
            blow, stand = picture(at / f"{name}_blow.png"), picture(at / f"{name}_stand.png")
            read = {**fight(blow, marks), **{k: max(v, alone(blow, bodies)[k]) if k == "black" else v for k, v in alone(stand, bodies).items()}}
            temple = picture(at / f"{name}_temple.png")
            read["temple"] = shapes(temple, marks["temple"])
            read.update(patches(temple))
            read.update(parts(temple, "temple"))
            if form == 2:
                read.update({**reds(stand, "stand", bodies), **reds(temple, "temple")})
            if (at / f"{name}_hall.png").exists():
                hall = picture(at / f"{name}_hall.png")
                read["from the hall"] = shapes(hall, (0.2, 0.2, 0.8, 0.8))
                read.update(parts(hall, "hall"))
            for colour in COLOURS if form == 2 and n else ():
                other = fight(picture(at / f"{name}_{colour}.png"), marks)
                read.update({f"red warning {w}": read[f"warning {w}"] for w in marks["warnings"]})
                read.update({f"warning {w}": other[f"warning {w}"] for w in marks["warnings"]})  # on red water the warning is gold
            today = read if n == 0 else today
            own = {k: v for k, v in cost.items() if isinstance(v, dict) and k.endswith(f"_f{form}_{n}")}
            title = data["titles"][n] if isinstance(data["titles"], list) else data["titles"].get(f"{form}_{n}", "today" if n == 0 else "")
            table[name] = {"title": title, "read": read, "faults": faults(read, today, own, form)}
            print(f"{name} {title:28s}", " ".join(f"{k} {v}" for k, v in read.items()), "|", "; ".join(table[name]["faults"]) or "no hard fault")
    (at / "faults.json").write_text(json.dumps(table, indent=1), encoding="utf-8")
    return 0


def selftest() -> None:
    h, w = 400, 960
    dark = np.full((h, w, 3), 20.0)
    assert alone(dark)["line"] == 0 and alone(dark)["black"] == 0 and alone(dark * .1)["black"] == 1
    cut = dark.copy()
    for x in range(w):
        cut[int(250 + x * .1):, x] = 120
    assert alone(cut)["line"] > .8, alone(cut)
    soft = dark + np.clip((np.arange(h) - 170) / 160, 0, 1)[:, None, None] * 100
    assert alone(soft)["line"] == 0, alone(soft)
    fine = {"line": 0, "orange": 0, "black": 0, "red near, stand": 0, "stands out": 1, "doorway": 30, "great tower": 10, "warning near": 50}
    hole = dark.copy()
    hole[250:300] = 1
    assert alone(hole)["deepest"] < .1 and alone(dark)["deepest"] == 1 and len(faults({**fine, "deepest": .1}, fine, None)) == 1
    spots = dark.copy()
    spots[250:256, 100:500] = 1
    bad = patches(spots * (3, 3, 3))
    assert bad["patches"] > .012 and bad["patch"] > 2000 and patches(dark)["patches"] == 0 and len(faults({**fine, **bad}, fine, None)) == 2, bad
    warm = dark.copy()
    warm[:] = (180, 110, 40)
    assert alone(warm)["orange"] == 1
    warm[:] = (150, 30, 24)  # a red warning or the second form's light is not orange
    assert alone(warm)["orange"] == 0 and alone(warm)["red"] == 1
    half = dark.copy()
    half[:int(.6 * h)] = (90, 12, 10)
    got = reds(half, "stand")
    assert got["red far, stand"] == 1 and got["red middle, stand"] > .8 and got["red near, stand"] == 0, got
    grid = dark.copy()
    grid[::8] = 60
    assert shapes(dark, (.2, .1, .8, .6)) == 0 and shapes(grid, (.2, .1, .8, .6)) > 5
    assert abs(told(np.array([255, 255, 255.]), np.zeros(3)) - 100) < .5 and told(np.array([220, 35, 52.]), np.array([200, 30, 45.])) < 10  # red on red
    assert faults(fine, fine, None) == [] and len(faults(fine, fine, None, 2)) == 1 and len(faults({**fine, "doorway": 23, "great tower": 8.1, "warning near": 30}, fine, None)) == 2
    empty, stood = np.zeros((720, 1280, 3)) + 20, np.zeros((720, 1280, 3)) + 20
    stood[100:300, 600:700], stood[400:500, 600:700], stood[200:210, 560:570] = 90, 60, 90  # he, his mirror image, a wisp of mist
    got = outline([(stood, empty)], {"rows": ["." * 128] * 72, "box": [.4, .1, .6, .45]})
    assert sum(r.count("b") for r in got) == 200 and got[15][60:70] == "b" * 10 and "b" not in got[45]
    rows = ["." * 128] * 72
    for y in range(20, 40):
        rows[y] = "." * 60 + "b" * 8 + "." * 60
    marks = {"rows": rows, "warnings": {"near": [[.2, .7, .2, .8]]}, "blade": [[.3, .3], [.35, .3], [.4, .3]]}
    man = dark.copy()
    assert fight(man, marks)["stands out"] == 0 and fight(man, marks)["blade"] == 0
    man[int(20 / 72 * h):int(40 / 72 * h), int(60 / 128 * w):int(68 / 128 * w)] = 90
    man[int(.7 * h) - 3:int(.7 * h) + 4] = (150, 20, 20)
    man[int(.3 * h) - 3:int(.3 * h) + 4, int(.28 * w):int(.42 * w)] = 90
    got = fight(man, marks)
    assert got["stands out"] > .9 and got["legs"] > .9 and got["warning near"] > 40 and got["blade"] > 25 and got["blade light"] == 90, got
    lit = man.copy()
    lit[int(.6 * h):int(.63 * h), int(.3 * w):int(.45 * w)] = 220
    assert fight(lit, marks)["glint"] > 200 > 90 > got["glint"] and len(faults({**fine, "glint": 220, "blade light": 90}, fine, None)) == 1
    print("lake faults: self-test ok")


if __name__ == "__main__":
    if "--selftest" in sys.argv:
        selftest()
    elif "--picture" in sys.argv:
        for path in sys.argv[sys.argv.index("--picture") + 1:]:
            print(Path(path).stem, alone(picture(path)))
    else:
        sys.exit(folder(Path(sys.argv[1])))

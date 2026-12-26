#!/usr/bin/env python3
"""Evens out the six views of our own cave (tools/qa/lake_light_take.py takes them), so that no seam shows where two of them meet.

    python tools/qa/lake_faces.py FOLDER OUT      # FOLDER: cave_*.png and lake_light.json of a take; OUT: Bk.png .. Up.png
    python tools/qa/lake_faces.py --selftest

The south view of film 634 came out a third darker than its neighbours: on the still lake, which mirrors the sky, that stood as one hard
dark line. Each view first gets one gain, then what is left at a seam is shared out over the quarter of the picture beside it."""
import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
SIZE = 1024
# (view, side) meets (view, side); True: the other one runs the other way round. Up and down were taken with south at the top.
SEAMS = [("north", "right", "east", "left", False), ("east", "right", "south", "left", False), ("south", "right", "west", "left", False),
         ("west", "right", "north", "left", False), ("south", "top", "up", "top", True), ("east", "top", "up", "right", True),
         ("north", "top", "up", "bottom", False), ("west", "top", "up", "left", False), ("south", "bottom", "down", "top", False),
         ("east", "bottom", "down", "left", True), ("north", "bottom", "down", "bottom", True), ("west", "bottom", "down", "right", False)]


def edge(a: np.ndarray, side: str, deep: int = 4) -> np.ndarray:
    return {"left": a[:, :deep].mean(1), "right": a[:, -deep:].mean(1), "top": a[:deep].mean(0), "bottom": a[-deep:].mean(0)}[side]


def smooth(line: np.ndarray, reach: int = 24) -> np.ndarray:
    pad = np.pad(line, ((reach, reach), (0, 0)), "edge")
    return np.stack([np.convolve(pad[:, c], np.ones(2 * reach + 1) / (2 * reach + 1), "valid") for c in range(line.shape[1])], 1)


def even(views: dict) -> dict:
    names = list(views)
    rows, ask = [], []
    for a, sa, b, sb, _ in SEAMS:
        row = np.zeros(len(names))
        row[names.index(a)], row[names.index(b)] = 1, -1
        rows.append(row)
        ask.append(np.log(edge(views[b], sb).mean() + 1) - np.log(edge(views[a], sa).mean() + 1))
    gain = np.linalg.lstsq(np.array(rows + [np.ones(len(names))]), np.array(ask + [0.0]), rcond=None)[0]
    out = {n: views[n] * np.exp(g) for n, g in zip(names, gain)}
    size = views[names[0]].shape[0]
    away = np.clip(np.arange(size) / (size / 4), 0, 1)
    fade = (1 - away) ** 2 * (1 + 2 * away)
    add = {n: np.zeros_like(v) for n, v in out.items()}
    for a, sa, b, sb, turned in SEAMS:
        ea, eb = smooth(edge(out[a], sa)), smooth(edge(out[b], sb))
        half = ((eb[::-1] if turned else eb) - ea) / 2
        for n, side, line in ((a, sa, half), (b, sb, -(half[::-1] if turned else half))):
            w = fade if side in ("left", "top") else fade[::-1]
            add[n] += line[:, None] * w[None, :, None] if side in ("left", "right") else line[None] * w[:, None, None]
    return {n: np.clip(out[n] + add[n], 0, 255) for n in out}


def steps(views: dict) -> dict:
    return {f"{a} {b}": round(float(np.abs(smooth(edge(views[a], sa)) - (smooth(edge(views[b], sb))[::-1] if t else smooth(edge(views[b], sb)))).mean()), 1)
            for a, sa, b, sb, t in SEAMS}


def main(at: Path, to: Path) -> int:
    from lake_light_take import BACK, T, lay
    views = {}
    for way in ("north", "east", "south", "west", "up", "down"):
        im = Image.open(at / f"cave_{way}.png").convert("RGB")
        w, h = im.size
        views[way] = np.asarray(im.crop(((w - h) // 2, 0, (w - h) // 2 + h, h)).resize((SIZE, SIZE), Image.LANCZOS), float)
    done = even(views)
    print("step at each seam, of 255, before:", steps(views), "\nafter:", steps(done))
    to.mkdir(parents=True, exist_ok=True)
    for way, how in json.loads((at / "lake_light.json").read_text(encoding="utf-8"))["faces"]["lie"].items():
        side, turns = how.split(" ", 1)
        turns = [T[t] for t in re.findall(r"\w+", turns)]
        lay(Image.fromarray(np.uint8(done[way].round())), [BACK.get(t, t) for t in reversed(turns)]).save(to / f"{side}.png")
    return 0


def selftest() -> None:
    """One smooth sky, cut into its six views, one of them darkened: evened out it has no seam."""
    n = 128
    s = (np.arange(n) + .5) / n * 2 - 1
    x, y = np.meshgrid(s, -s)
    one = np.ones_like(x)
    ways = {"north": (x, y, -one), "east": (one, y, x), "south": (-x, y, one), "west": (-one, y, -x), "up": (x, one, y), "down": (-x, -one, y)}
    sky = {}
    for name, d in ways.items():
        d = np.stack(d, 2) / np.linalg.norm(np.stack(d, 2), axis=2, keepdims=True)
        sky[name] = 110 + 60 * d + 20 * d[..., [1, 2, 0]]
    assert max(steps(sky).values()) < 3, steps(sky)  # the twelve seams above are the right ones
    sky["south"] = sky["south"] * .6
    assert max(steps(sky).values()) > 20 and max(steps(even(sky)).values()) < 2, steps(even(sky))
    print("lake faces: self-test ok")


if __name__ == "__main__":
    sys.exit(selftest() if "--selftest" in sys.argv else main(Path(sys.argv[1]), Path(sys.argv[2])))

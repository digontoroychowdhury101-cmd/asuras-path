"""Says by numbers whether a player can see where a boss's blow will hurt: the new mark beside the old one, for three kinds of eyes.

    python tools/qa/mark_contrast.py work/films/1224-1549/take25.mp4                    # every look of the take
    python tools/qa/mark_contrast.py work/films/1224-1549/take25.mp4 "warn RidgeMaw"    # only these
    python tools/qa/mark_contrast.py --self-check

spell_looks_take.py runs it after a film and leaves take25.marks beside the video: what the film script said as each look began (the struck
shape, the wind-up, the camera, who stands in front). A grey square in the lower left corner turns at that same moment, so no time is guessed.
"""
from __future__ import annotations

import json
import math
import subprocess
import sys
from pathlib import Path

import numpy as np

W, FPS = 480, 10
IDLE, OLD, NEW = 40, 130, 220  # the greys of the corner square, as in SpellLooksFilm.client.luau
# CIE76 colour difference. About 2.3 is the least a still eye tells apart side by side (Mahy 1994). A player in a fight gets one glance,
# so four times that is asked, which is also twice what moving leaves and grass may do before a pixel is left out below.
SEEN = 10.0
MOST = 0.5  # of the struck ground: torn ground has gaps on purpose, but the larger part must say "here"
RIM = 0.6  # of its edge, a stud and a half inwards: a mark may also say where it ends instead of filling the ground
REACH = 70  # studs from the camera: farther ground hides behind trees, and no wave's edge is judged there
# What the game's own screen covers, as shares of the picture (read off take 23): the label, the bars, the buttons, two panels, the square.
COVERED = ((0.35, 0.06, 0.65, 0.24), (0.37, 0.78, 0.63, 1), (0, 0.52, 0.11, 0.65), (0.79, 0.13, 1, 0.5), (0.93, 0.85, 1, 1), (0, 0.93, 0.04, 1))
EYES = {  # Machado, Oliveira and Fernandes 2009, full strength, on linear RGB
    "normal": np.eye(3),
    "red-blind": np.array([[0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [-0.003882, -0.048116, 1.051998]]),
    "green-blind": np.array([[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [-0.011820, 0.042940, 0.968881]]),
}
MOMENTS = ("0.3 s", "halfway", "the blow")  # the first is told but not judged: every mark, old or new, may fade in over 0.4 s
XYZ = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])


def lab(rgb: np.ndarray, eyes: str) -> np.ndarray:
    c = np.asarray(rgb) / 255.0
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    c = np.clip(c @ EYES[eyes].T, 0, 1) @ XYZ.T / XYZ.sum(axis=1)
    f = np.where(c > 0.008856, np.cbrt(c), 7.787 * c + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], axis=-1)


def apart(a: np.ndarray, b: np.ndarray, eyes: str = "normal") -> np.ndarray:
    return np.linalg.norm(lab(a, eyes) - lab(b, eyes), axis=-1)


def squares(frames: np.ndarray) -> np.ndarray:
    """What the corner square says in each frame: 0 no effect, 1 old, 2 new, -1 no square."""
    h = frames.shape[1]
    spot = frames[:, int(h * 0.965):int(h * 0.985), int(W * 0.006):int(W * 0.019)].reshape(len(frames), -1, 3).astype(float)
    mean = spot.mean(axis=1)
    plain = (spot.std(axis=1).max(axis=1) < 8) & (np.ptp(mean, axis=1) < 14)
    off = np.abs(mean.mean(axis=1)[:, None] - np.array([IDLE, OLD, NEW]))
    return np.where(plain & (off.min(axis=1) < 25), off.argmin(axis=1), -1)


def ground(row: dict, h: int) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """For every pixel: studs from the edge of the struck ground (below 0 it hurts), studs from the camera, and whether a body stands there."""
    eye, turn = np.array(row["eye"][:3]), np.array(row["eye"][3:]).reshape(3, 3)
    tall = math.tan(math.radians(row["fov"]) / 2)
    x = ((np.arange(W) + 0.5) / W * 2 - 1) * tall * row["aspect"]
    y = (1 - (np.arange(h) + 0.5) / h * 2) * tall
    way = x[None, :, None] * turn[:, 0] + y[:, None, None] * turn[:, 1] - turn[:, 2]
    middle, flat = np.array(row["from"])[[0, 2]], way[..., [0, 2]]
    fall = np.where(way[..., 1] < -1e-4, (row["from"][1] - eye[1]) / np.minimum(way[..., 1], -1e-4), 1e6)  # the sky is very far out
    p = eye[[0, 2]] + fall[..., None] * flat - middle
    if row.get("lane"):  # everything within so many studs of a line
        run = np.array(row["to"])[[0, 2]] - middle
        k = np.clip(p @ run / max(run @ run, 1e-6), 0, 1)
        out = np.linalg.norm(p - k[..., None] * run, axis=-1) - row["lane"]
    else:  # a slice of a circle, the way he faces
        s, c = math.sin(math.radians(row["arc"]) / 2), math.cos(math.radians(row["arc"]) / 2)
        face = np.array([math.sin(row["yaw"]), math.cos(row["yaw"])])
        ahead, across = p @ face, np.abs(p @ np.array([face[1], -face[0]]))
        k = np.clip(across * s + ahead * c, 0, row["radius"])
        out = np.maximum(np.hypot(ahead, across) - row["radius"], np.hypot(across - k * s, ahead - k * c) * np.sign(c * across - s * ahead))
    body = np.zeros((h, W), bool)
    for bx, by, bz in row["who"]:
        to = np.array([bx, bz]) - eye[[0, 2]]
        k = flat @ to / np.maximum((flat ** 2).sum(axis=-1), 1e-9)
        high = eye[1] + k * way[..., 1] - by
        body |= (k > 0) & (np.linalg.norm(k[..., None] * flat - to, axis=-1) < 2.2) & (high > -0.5) & (high < 7)  # the hat is 4 studs wide
    return out, fall * np.linalg.norm(way, axis=-1), body


def look(frames: np.ndarray, square: np.ndarray, first: int, free: np.ndarray, base: np.ndarray, pair: dict) -> tuple[float, dict]:
    """How much of the old mark was found where it should be, and {(moment, eyes, new): (dL, dE, share of the area, glow outside, share of the edge)}."""
    shots = {}
    for new, row in pair.items():
        guess, want = first + round(row["at"] * FPS), 1 + new
        start = next((i for i in range(max(guess - 5, 1), min(guess + 6, len(square))) if square[i] == want and square[i - 1] != want), None)
        if start is None or start + row["wind"] * FPS >= len(frames):
            raise ValueError(f"its {'new' if new else 'old'} mark is not whole on the film")
        for moment, t in zip(MOMENTS, (0.3, row["wind"] / 2, row["wind"] - 0.25)):
            i = start + round(t * FPS)
            shots[moment, new] = np.median(frames[i - 1:i + 2], axis=0)  # three frames: a leaf that flies past is gone
    row = pair[True]
    out, far, body = ground(row, base.shape[0])
    clear = free & ~body
    near = clear & (far < REACH)
    area, band, outside = near & (out < 0), near & (out > 1) & (out < 4), clear & (out >= 0)
    edge = near & (out > -1.5) & (out < 0.3)
    lit = apart(shots["halfway", False], base) > SEEN
    place = area if row.get("lane") else near & (np.abs(out) < 1)
    found = float(lit[place].mean()) if place.sum() >= 30 else 1.0
    if row.get("lane"):
        area = area & lit  # the old box is filled, so it also shows which grass and stones stand in front
    if area.sum() < 60:
        raise ValueError(f"only {area.sum()} pixels of the struck ground are in the picture")
    table = {}
    for eyes in EYES:
        bare = lab(base, eyes)
        for (moment, new), shot in shots.items():
            shift = lab(shot, eyes) - bare
            if band.sum() >= 40:  # a wave runs out of the picture: then only the ground as it was before is left to compare with
                shift = shift - np.median(shift[band], axis=0)
            middle, strong = np.median(shift[area], axis=0), np.linalg.norm(shift, axis=-1) > SEEN
            table[moment, eyes, new] = (float(middle[0]), float(np.linalg.norm(middle)), float(strong[area].mean()), float(strong[outside].sum() / area.sum()),
                                        float(strong[edge].mean()) if edge.sum() >= 30 else 0.0)
    return found, table


def compare(frames: np.ndarray, rows: list[dict], names: list[str]) -> dict:
    square = squares(frames)
    want = 1 + rows[0]["new"]
    first = next((i for i in range(11, len(square) - 3) if (square[i:i + 3] == want).all()), None)
    if first is None or (square[first - 8:first - 1] != 0).any():
        raise ValueError("the grey square that marks the first look is not on the film")
    still = frames[first - 11:first - 1]  # the last second without an effect: the camera has settled
    base = np.median(still, axis=0)
    free = np.percentile([apart(f, base) for f in still], 80, axis=0) < SEEN / 2
    for x0, y0, x1, y1 in COVERED:
        free[int(y0 * len(free)):int(y1 * len(free)), int(x0 * W):int(x1 * W)] = False
    got = {}
    for name in dict.fromkeys(r["look"] for r in rows if not names or r["look"] in names):
        pair = {r["new"]: r for r in rows if r["look"] == name}
        try:
            got[name] = look(frames, square, first, free, base, pair) if len(pair) == 2 else "it needs both an old and a new mark"
        except ValueError as why:
            got[name] = str(why)
    return got


def told(got: dict) -> list[str]:
    lines = [f"READABLE: at half the wind-up and just before the blow, for all three kinds of eyes, dE is at least {SEEN:.0f} over at least {MOST:.0%} of the struck ground, or over at least {RIM:.0%} of its edge.",
             "dE: CIE76 colour difference of the struck ground from the ground 1 to 4 studs outside it, less what they differed by before; dL: its lightness part.",
             "area: share of the struck ground over that dE. edge: share of its rim over it. outside: what is over it elsewhere, as a share of the struck ground's size."]
    for name, result in got.items():
        if isinstance(result, str):
            lines.append(f"{name}: NOT MEASURED, {result}")
            continue
        found, table = result
        judged = {(m, e): table[m, e, True] for m in MOMENTS[1:] for e in EYES}
        def seen(n) -> float:  # 1 or more is enough
            return max(min(n[1] / SEEN, n[2] / MOST), n[4] / RIM)
        worst = min(judged, key=lambda at: seen(judged[at]))
        good = all(seen(n) >= 1 for n in judged.values())
        lines.append(f"{name}: {'READABLE' if good else 'TOO WEAK'} (weakest {worst[1]}, {worst[0]}: dE {judged[worst][1]:.0f}, area {judged[worst][2]:.0%}, edge {judged[worst][4]:.0%})")
        if found < 0.1:
            lines.append(f"  CHECK THE PICTURE: only {found:.0%} of the old mark is where the film script put it, so the area may be wrong")
        for m in MOMENTS:
            for e in EYES:
                new, old = (f"dE {n[1]:3.0f} dL {n[0]:+4.0f} area {n[2]:4.0%} edge {n[4]:4.0%} outside {n[3]:4.0%}" for n in (table[m, e, True], table[m, e, False]))
                lines.append(f"  {m:<8} {e:<11} NEW {new} | OLD {old}")
    return lines


def measure(video: Path, names: list[str]) -> list[str]:
    """No names: every look the film script told of."""
    rows = [json.loads(line) for line in video.with_suffix(".marks").read_text(encoding="utf-8").splitlines()]
    h = round(W / rows[0]["aspect"] / 2) * 2
    raw = subprocess.run(["ffmpeg", "-v", "error", "-threads", "2", "-i", str(video), "-an", "-filter_threads", "1", "-vf", f"fps={FPS},scale={W}:{h}",
                          "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True, check=True).stdout
    return told(compare(np.frombuffer(raw, np.uint8).reshape(-1, h, W, 3), rows, names))


def self_check() -> None:
    white = lab(np.array([255, 255, 255]), "red-blind")
    assert abs(white[0] - 100) < 0.01 and np.abs(white[1:]).max() < 0.01, white
    red, green = np.array([160, 70, 40]), np.array([90, 100, 40])
    assert all(apart(red, green, eyes) < apart(red, green) / 3 for eyes in ("red-blind", "green-blind"))
    # A camera 20 studs up that looks straight down: 6 pixels to a stud, x to the right, z down the picture.
    row = {"look": "warn Test", "new": False, "at": 0, "wind": 1.0, "radius": 10, "arc": 140, "yaw": 0, "from": [0, 0, 0], "to": [0, 0, 0],
           "who": [[-30, 0, -15]], "eye": [0, 20, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0], "fov": 90, "aspect": 2}
    out, _, body = ground(row, 240)
    assert out[150, 240] < 0 < out[90, 240] and body.any(), "he faces down the picture"
    assert abs((out < 0).sum() / 36 - math.pi * 100 * 140 / 360) < 4, (out < 0).sum() / 36
    # A lane drawn as a square-ended box that lights up on noise: old is yellow, new is a pale glow, then hardly there.
    row |= {"lane": 5, "from": [-6, 0, 0], "to": [6, 0, 0]}
    rows = [row, row | {"new": True, "at": 2.8}]
    for glow, verdict in (((60, 45, 30), "READABLE"), ((4, 3, 2), "TOO WEAK")):
        frames = np.array([70, 52, 36]) + np.random.default_rng(1).integers(-2, 3, (81, 240, W, 3))
        frames[25:35, 90:150, 174:306] += np.array([90, 75, 0])
        frames[53:63, 90:150, 174:306] += np.array(glow)
        for start, end, grey in ((5, 25, IDLE), (25, 53, OLD), (53, 81, NEW)):
            frames[start:end, 228:, :12] = grey
        got = compare(frames.astype(np.uint8), rows, [])
        assert not isinstance(got["warn Test"], str), got
        found, table = got["warn Test"]
        assert found > 0.95 and table["halfway", "normal", False][1] > 30, (found, table)
        if verdict == "READABLE":
            _, contrast, share, outside, _ = table["the blow", "green-blind", True]
            assert contrast > 15 and share > 0.95 and 0.05 < outside < 0.15, (contrast, share, outside)  # outside: the box's four corners
        assert f"warn Test: {verdict}" in "\n".join(told(got)), told(got)
    print("mark_contrast self-check passed")


if __name__ == "__main__":
    if "--self-check" in sys.argv:
        self_check()
    elif len(sys.argv) < 2:
        sys.exit(__doc__)
    else:
        print("\n".join(measure(Path(sys.argv[1]), sys.argv[2:])))

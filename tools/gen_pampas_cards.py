#!/usr/bin/env python3
"""Paint pampas-grass clump cards for the title field (original art, no third-party source).

Each card is an RGBA PNG: arching straw blades and dark stems from a base at the bottom centre,
topped with wispy cream plumes. The title shows them on SurfaceGuis with LightInfluence 0, so the
plumes read as backlit by the low sun while the blades stay in silhouette.

    python -I tools/gen_pampas_cards.py --out assets/source/title_pampas --count 5
"""

from __future__ import annotations

import argparse
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

SUPER = 2  # paint at twice the size, then downsample for clean anti-aliasing
WIND = 0.35  # every head leans the same way, so the field reads as one breeze


def bezier(p0, p1, p2, steps=28):
    pts = []
    for i in range(steps + 1):
        t = i / steps
        a, b, c = (1 - t) ** 2, 2 * (1 - t) * t, t * t
        pts.append((a * p0[0] + b * p1[0] + c * p2[0], a * p0[1] + b * p1[1] + c * p2[1]))
    return pts


def tapered(draw, pts, width0, width1, color):
    n = len(pts) - 1
    for i in range(n):
        w = width0 + (width1 - width0) * (i / n)
        draw.line([pts[i], pts[i + 1]], fill=color, width=max(1, int(round(w))))


def blades(layer, rng, size, base_x, base_y, count):
    """A low fountain of arching leaves: the plumes have to rise clear of it."""
    draw = ImageDraw.Draw(layer)
    for _ in range(count):
        side = rng.choice((-1, 1))
        reach = rng.uniform(0.18, 0.48) * size
        lift = rng.uniform(0.22, 0.5) * size
        tip = (base_x + side * reach * rng.uniform(0.6, 1.0), base_y - lift * rng.uniform(0.35, 0.9))
        ctrl = (base_x + side * reach * rng.uniform(0.05, 0.3), base_y - lift * rng.uniform(1.0, 1.35))
        start = (base_x + rng.uniform(-0.03, 0.03) * size, base_y)
        tone = rng.uniform(0.0, 1.0)
        color = (int(64 + 66 * tone), int(52 + 48 * tone), int(32 + 20 * tone), int(rng.uniform(215, 250)))
        tapered(draw, bezier(start, ctrl, tip), rng.uniform(0.009, 0.016) * size, 1.0, color)


def plume(layer, rng, size, rachis):
    """A spindle-shaped feather head: fine strands leave the rachis on both sides and droop,
    longest through the middle, so the head reads as one soft cream mass with a lit fringe."""
    draw = ImageDraw.Draw(layer)
    n = len(rachis) - 1
    width = rng.uniform(0.045, 0.065) * size
    for _ in range(int(rng.uniform(900, 1300))):
        t = rng.random()
        i = min(n - 1, int(t * n))
        f = t * n - i
        root = (rachis[i][0] + (rachis[i + 1][0] - rachis[i][0]) * f, rachis[i][1] + (rachis[i + 1][1] - rachis[i][1]) * f)
        dx, dy = rachis[i + 1][0] - rachis[i][0], rachis[i + 1][1] - rachis[i][1]
        norm = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / norm, dx / norm
        side = rng.choice((-1, 1))
        spindle = math.sin(math.pi * min(1.0, t * 1.15)) ** 0.8 + 0.12  # t = 0 at the tip
        reach = width * spindle * rng.uniform(0.45, 1.05)
        droop = reach * rng.uniform(0.5, 1.1)
        end = (root[0] + nx * side * reach - dx / norm * droop * 0.3, root[1] + ny * side * reach + droop)
        ctrl = (root[0] + nx * side * reach * 0.7, root[1] + ny * side * reach * 0.7 + droop * 0.15)
        warm = rng.uniform(0, 1)
        alpha = int(rng.uniform(70, 150) * (0.55 + 0.45 * spindle))
        color = (int(232 + 18 * warm), int(210 + 22 * warm), int(170 + 34 * warm), min(alpha, 255))
        tapered(draw, bezier(root, ctrl, end, 8), 2.4, 1.0, color)


def card(seed: int, size: int) -> Image.Image:
    rng = random.Random(seed)
    s = size * SUPER
    base_x, base_y = s * 0.5, s * 0.985
    back = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    blades(back, rng, s, base_x, base_y, 40)
    heads = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    stems = ImageDraw.Draw(back)
    count = rng.randint(4, 6)
    for k in range(count):
        lean = (k / max(1, count - 1)) * 1.6 - 0.8 + WIND + rng.uniform(-0.2, 0.2)
        height = rng.uniform(0.7, 0.9) * s
        top = (base_x + lean * s * rng.uniform(0.1, 0.24), s * 0.985 - height)
        ctrl = (base_x + lean * s * 0.03, base_y - height * 0.6)
        stem = bezier((base_x + rng.uniform(-0.015, 0.015) * s, base_y), ctrl, top, 60)
        tapered(stems, stem, 0.007 * s, 0.004 * s, (92, 74, 46, 240))
        head = stem[-int(len(stem) * rng.uniform(0.3, 0.38)):]
        plume(heads, rng, s, list(reversed(head)))
    glow = heads.filter(ImageFilter.GaussianBlur(radius=10 * SUPER))
    heads = heads.filter(ImageFilter.GaussianBlur(radius=0.8 * SUPER))
    out = Image.alpha_composite(back, glow)
    out = Image.alpha_composite(out, heads)
    return out.resize((size, size), Image.LANCZOS)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--count", type=int, default=5)
    parser.add_argument("--size", type=int, default=1024)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    for i in range(args.count):
        path = args.out / f"pampas_{i + 1}.png"
        card(1000 + i * 37, args.size).save(path)
        print(path)


if __name__ == "__main__":
    main()

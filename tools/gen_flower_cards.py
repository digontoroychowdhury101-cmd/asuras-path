#!/usr/bin/env python3
"""Paint original RGBA flower clumps for the Asura's Path title field."""

from __future__ import annotations

import argparse
import math
import random
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

SUPER = 2
WIND = 0.35
CANVAS = 1000
TAU = 2 * math.pi


def mix(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def bezier(start, control, end, steps=24):
    points = []
    for i in range(steps + 1):
        t = i / steps
        a, b, c = (1 - t) ** 2, 2 * (1 - t) * t, t * t
        points.append(tuple(a * x + b * y + c * z for x, y, z in zip(start, control, end)))
    return points


def offset(point, angle, distance):
    x, y = point
    return x + math.cos(angle) * distance, y + math.sin(angle) * distance


class Paint:
    def __init__(self, size):
        self.scale = size * SUPER / CANVAS
        self.image = Image.new("RGBA", (size * SUPER, size * SUPER))
        self.draw = ImageDraw.Draw(self.image)

    def point(self, point):
        return tuple(round(v * self.scale) for v in point)

    def polygon(self, points, color):
        self.draw.polygon([self.point(point) for point in points], fill=color)

    def dot(self, point, x_radius, y_radius, color):
        x, y = point
        self.draw.ellipse(
            [self.point((x - x_radius, y - y_radius)), self.point((x + x_radius, y + y_radius))],
            fill=color,
        )

    def line(self, points, width, color):
        self.draw.line([self.point(point) for point in points], fill=color, width=max(1, round(width * self.scale)))

    def stroke(self, start, control, end, width, tip, color):
        points = bezier(start, control, end)
        norms = []
        for i in range(len(points)):
            a = points[max(0, i - 1)]
            b = points[min(len(points) - 1, i + 1)]
            norms.append(math.atan2(b[1] - a[1], b[0] - a[0]) + math.pi / 2)
        sides = [
            [offset(point, normal, sign * mix((width,), (tip,), i / 24)[0] / 2)
             for i, (point, normal) in enumerate(zip(points, norms))]
            for sign in (-1, 1)
        ]
        self.polygon(sides[0] + sides[1][::-1], color)
        return points

    def petal(self, start, control, end, width, shade, light, rng, shape=1.0, fold=0.16):
        points = bezier(start, control, end)
        edges = []
        grain = rng.uniform(0.7, 1.5)
        curl = rng.uniform(-0.17, 0.17)
        shoulder = rng.uniform(0.1, 0.38)
        for i, point in enumerate(points):
            t = i / 24
            a = points[max(0, i - 1)]
            b = points[min(24, i + 1)]
            normal = math.atan2(b[1] - a[1], b[0] - a[0]) + math.pi / 2
            width_at = width * math.sin(math.pi * t ** (1 + shoulder)) ** shape
            width_at *= 1 + 0.06 * math.sin(i * grain)
            edges.append((
                offset(point, normal, -width_at * (1 - curl)),
                offset(point, normal, width_at * (1 + curl)),
            ))
        for i, ((left, right), (next_left, next_right)) in enumerate(zip(edges, edges[1:])):
            t = (i + 0.5) / 24
            value = min(1, 0.13 + 0.87 * t ** 0.64 + 0.075 * math.sin(t * 17 + grain))
            self.polygon([left, right, next_right, next_left], mix(shade, light, value))
        if fold:
            vein = [mix(left, right, 0.31 + i * curl / 24) for i, (left, right) in enumerate(edges)]
            self.line(vein[3:-4], max(0.7, width * 0.075), mix(light, (255, 228, 195), fold))


def leaf(paint, start, tip, width, rng, tone):
    mid = ((start[0] + tip[0]) / 2, (start[1] + tip[1]) / 2 - width * 0.6)
    paint.petal(start, mid, tip, width, (27, 32, 26), tone, rng, shape=1.28, fold=0)
    vein = mix(start, tip, 0.83)
    paint.line(bezier(start, (mid[0], mid[1] + width * 0.15), vein), 0.9, mix(tone, (155, 131, 82), 0.28))


def foliage(paint, stem, species, rng, tone):
    for j in range(4):
        side = (-1) ** j * rng.choice((0.86, 1.0))
        node = stem[5 + j * 3]
        length = rng.uniform(40, 78) * (1.0 - j * 0.11)
        tip = (node[0] + side * length, node[1] - length * rng.uniform(0.34, 0.85))
        if species in ("hagi", "cosmos"):
            branch = bezier(node, (tip[0], node[1] - length * 0.15), tip)
            paint.line(branch, 1.5, tone)
            pairs = 4 if species == "cosmos" else 1
            for k in range(pairs):
                joint = branch[12 + k * 3]
                for direction in (-1, 1):
                    leaflet = (joint[0] + side * length * 0.3, joint[1] + direction * length * 0.36)
                    leaf(paint, joint, leaflet, (2.1 if species == "cosmos" else 8.5), rng, tone)
            leaf(paint, branch[17], tip, 6 if species == "hagi" else 1.8, rng, tone)
        elif species != "higanbana":
            width = length * (0.145 if species == "kikyo" else 0.095)
            leaf(paint, node, tip, width, rng, tone)


def spider_lily(paint, root, size, rng):
    for i in range(5):
        side = (i - 2) / 2
        x, y = root
        throat = (x + size * (side * 0.53 + 0.1), y - size * rng.uniform(0.19, 0.5))
        bend = (throat[0] - side * size * 0.12, y - size * 0.04)
        paint.stroke(root, bend, throat, 3.8, 1.6, (119, 75, 45))
        axis = -math.pi / 2 + side * 0.95
        for j in range(5):
            angle = axis + (j - 2) * 0.4 + rng.uniform(-0.13, 0.13)
            shoulder = offset(throat, angle, size * rng.uniform(0.43, 0.77))
            tip = (shoulder[0] + (shoulder[0] - throat[0]) * 0.28, shoulder[1] + size * rng.uniform(0.09, 0.39))
            light = mix((220, 65, 44), (255, 139, 90), rng.uniform(0.05, 0.73))
            paint.petal(throat, shoulder, tip, size * rng.uniform(0.038, 0.061), (110, 31, 31), light, rng, shape=0.82)
        for j in range(4):
            angle = axis + (j - 1.5) * 0.38 + rng.uniform(-0.12, 0.13)
            tip = offset(throat, angle, size * rng.uniform(0.68, 1.02))
            bend = mix(throat, tip, 0.53)
            paint.stroke(throat, (bend[0] - size * 0.16, bend[1] - size * 0.25), tip, 2.5, 1.4, (228, 88, 60))
            paint.dot(tip, size * 0.033, size * 0.016, (231, 148, 77))


def bellflower(paint, root, size, rng):
    x, y = root
    face = x + rng.uniform(-0.11, 0.25) * size, y - 0.24 * size
    tilt = rng.uniform(0.52, 0.92)
    phase = rng.uniform(-2.3, -1.0)
    petals = []
    for i in range(5):
        angle = phase + i * TAU / 5
        radial = size * rng.uniform(0.73, 1.0)
        tip = face[0] + math.cos(angle) * radial, face[1] + math.sin(angle) * radial * tilt
        petals.append(tip)
    for tip in sorted(petals, key=lambda p: p[1]):
        mid = mix(face, tip, 0.63)
        mid = mid[0] + size * 0.13, mid[1] - size * 0.17
        pale = mix((125, 113, 203), (189, 164, 238), rng.uniform(0.15, 0.88))
        paint.petal(face, mid, tip, size * 0.37, (49, 40, 104), pale, rng, shape=0.66, fold=0.12)
    paint.dot(face, size * 0.125, size * 0.089, (65, 46, 113))
    paint.stroke(face, (face[0] - size * 0.07, face[1] - size * 0.15),
                 (face[0] + size * 0.02, face[1] - size * 0.18), size * 0.05, 1.8, (224, 192, 225))


def bush_clover(paint, root, size, rng):
    x, y = root
    direction = rng.choice((-1, 1))
    for side in (direction, -direction, direction * 0.65):
        reach = size * rng.uniform(0.61, 1.05)
        tip = (x + side * reach, y - reach * rng.uniform(0.48, 0.97))
        spray = paint.stroke(root, (x + side * reach * 0.19, y - reach * 0.7), tip, 3.8, 1.3, (108, 87, 66))
        for i in range(4, 24, 2):
            node = spray[i]
            length = size * rng.uniform(0.1, 0.21) * (1.14 - i / 37)
            angle = rng.uniform(-1.6, -0.3) if side > 0 else rng.uniform(-2.9, -1.5)
            if i % 4 == 0:
                angle += side * 1.6
            heel = offset(node, angle, length * 0.7)
            end = offset(heel, angle, length * 1.1)
            paint.line([node, heel], 2, (102, 78, 56))
            pale = mix((174, 60, 112), (240, 142, 173), rng.uniform(0.24, 0.9))
            paint.petal(heel, offset(heel, angle - 0.65, length), end, length * 0.48,
                        (96, 33, 66), pale, rng, shape=0.61)
            paint.petal(heel, offset(end, angle + 1.6, length * 0.5), offset(end, angle + 2, length * 0.32),
                        length * 0.27, (97, 35, 70), (213, 97, 151), rng)


def patrinia(paint, root, size, rng):
    x, y = root
    tips = []
    for side in (-1, -0.54, 0, 0.52, 1):
        spread = side * size * rng.uniform(0.69, 0.99)
        crown = (x + spread, y - size * (0.53 - 0.27 * abs(side) + rng.uniform(-0.08, 0.08)))
        fork = (x + spread * 0.32, y - size * 0.15)
        paint.stroke(root, fork, crown, 3, 1.2, (103, 97, 61))
        for _ in range(5):
            tip = (crown[0] + size * rng.uniform(-0.28, 0.28), crown[1] - size * rng.uniform(0.01, 0.18))
            paint.line([crown, tip], 1.35, (143, 122, 65))
            tips.append(tip)
    for tip in sorted(tips, key=lambda p: p[1]):
        radius = size * rng.uniform(0.025, 0.056)
        tint = mix((176, 123, 35), (253, 214, 108), rng.uniform(0.38, 1.0))
        paint.dot(tip, radius * 0.84, radius * 0.73, (133, 96, 40))
        for i in range(4):
            floret = offset(tip, i * TAU / 4 + rng.uniform(0.0, 0.56), radius * 0.71)
            paint.dot(floret, radius * 0.53, radius * 0.39, tint)


def cosmos(paint, root, size, rng):
    x, y = root
    face = (x + size * rng.uniform(-0.2, 0.25), y - size * 0.13)
    tilt = rng.uniform(0.56, 0.87)
    phase = rng.uniform(0, TAU)
    pink = rng.uniform(0.0, 0.84)
    petals = []
    for i in range(8):
        angle = phase + i * TAU / 8 + rng.uniform(-0.08, 0.08)
        radial = size * rng.uniform(0.82, 1.07)
        tip = (face[0] + math.cos(angle) * radial, face[1] + math.sin(angle) * radial * tilt)
        petals.append(tip)
    for tip in sorted(petals, key=lambda p: p[1]):
        mid = mix(face, tip, 0.62)
        mid = mid[0] - size * 0.05, mid[1] - size * 0.12
        tint = mix((251, 231, 195), (245, 168, 192), pink * rng.uniform(0.49, 1.0))
        shade = mix((150, 104, 94), (151, 78, 115), pink)
        paint.petal(face, mid, tip, size * rng.uniform(0.22, 0.3), shade, tint, rng, shape=0.32, fold=0.4)
    paint.dot(face, size * 0.24, size * 0.17, (131, 79, 42))
    for _ in range(38):
        angle = rng.uniform(0, TAU)
        radius = math.sqrt(rng.random()) * size * 0.22
        floret = (face[0] + math.cos(angle) * radius, face[1] + math.sin(angle) * radius * 0.67)
        color = mix((147, 80, 36), (247, 193, 92), rng.uniform(0.1, 1.0))
        paint.dot(floret, size * 0.033, size * 0.026, color)


SPECIES = (
    ("higanbana", spider_lily, (73, 79, 49), 6, 78),
    ("kikyo", bellflower, (76, 89, 54), 8, 62),
    ("hagi", bush_clover, (90, 89, 52), 7, 114),
    ("ominaeshi", patrinia, (94, 93, 53), 9, 79),
    ("cosmos", cosmos, (70, 86, 51), 8, 57),
)


def card(species, render, foliage_tint, count, head_size, seed, size):
    rng = random.Random(seed)
    paint = Paint(size)
    heads = []
    for i in range(count):
        spread = 2 * i / (count - 1) - 1
        x = 490 + 250 * spread + WIND * 122 + rng.uniform(-43, 43)
        y = rng.uniform(192, 478) + 84 * abs(spread)
        root_x = 490 + 122 * spread + rng.uniform(-35, 35)
        base = root_x, rng.uniform(960, 999)
        control = (root_x + (x - root_x) * 0.28, y + (base[1] - y) * 0.47)
        tone = mix((46, 48, 34), foliage_tint, rng.uniform(0.34, 0.92))
        stem = paint.stroke(base, control, (x, y), rng.uniform(5.4, 9.5), 2.7, tone)
        foliage(paint, stem, species, rng, tone)
        heads.append(((x, y), head_size * rng.uniform(0.73, 1.17)))
        if species in ("kikyo", "cosmos") and i % 2 == 0:
            joint = stem[16]
            branch = joint[0] + rng.choice((-1, 1)) * rng.uniform(36, 69), joint[1] - rng.uniform(44, 114)
            paint.stroke(joint, (branch[0], joint[1] - 14), branch, 3.6, 1.6, tone)
            heads.append((branch, head_size * rng.uniform(0.43, 0.67)))
    for i in range(count * 2):
        x = rng.uniform(327, 650)
        side = (-1) ** i
        y = rng.uniform(658, 926)
        tip = (x + side * rng.uniform(48, 117) + WIND * 72, y)
        tone = mix((33, 40, 30), foliage_tint, rng.uniform(0.06, 0.67))
        leaf(paint, (x, rng.uniform(957, 999)), tip, rng.uniform(4, 10), rng, tone)
    for root, radius in sorted(heads, key=lambda item: item[0][1]):
        render(paint, root, radius, rng)

    alpha = paint.image.getchannel("A")
    fade_start = round(0.89 * size * SUPER)
    height = size * SUPER - fade_start
    ramp = Image.new("L", (1, height))
    ramp.putdata([round(255 * (1 - i / (height - 1)) ** 1.5) for i in range(height)])
    region = (0, fade_start, size * SUPER, size * SUPER)
    alpha.paste(ImageChops.multiply(alpha.crop(region), ramp.resize((size * SUPER, height))), region)
    paint.image.putalpha(alpha)
    return paint.image.resize((size, size), Image.Resampling.LANCZOS)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--count", type=int, choices=(2, 3), default=2, help="variants per species")
    parser.add_argument("--size", type=int, default=2048)
    args = parser.parse_args()
    if args.size < 32:
        parser.error("--size must be at least 32")
    args.out.mkdir(parents=True, exist_ok=True)
    for i, species in enumerate(SPECIES):
        for variant in range(1, args.count + 1):
            path = args.out / f"flower_{species[0]}_{variant}.png"
            card(*species, 1103 + i * 337 + variant * 37, args.size).save(path, optimize=True)
            print(path.as_posix())


if __name__ == "__main__":
    main()

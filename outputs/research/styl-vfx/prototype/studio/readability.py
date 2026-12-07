"""Readability numbers for slam telegraph captures, plus a labelled contact sheet.

Each scene is a pair of captures from one camera: <ground>_<phase>.jpg with the telegraph pinned at that phase, and
<ground>_base.jpg without it. The telegraph is every pixel that changed (CIE76 delta E above 10). For those pixels the
script compares the telegraph with the ground under it, for normal vision and for simulated protanopia, deuteranopia
and tritanopia (Machado, Oliveira and Fernandes 2009, severity 1, applied in linear RGB):

- delta E (CIE76, Lab): colour difference. About 2 is just noticeable; 10 or more is easy to tell apart.
- contrast ratio (WCAG relative luminance): brightness difference. 3:1 is the usual floor for large shapes.

It also measures the far rim's thickness in pixels along the centre column, the thinnest line a player must read.

    python outputs/research/styl-vfx/prototype/studio/readability.py CAPTURE_DIR [--sheet SHEET.png] [--json OUT.json]
"""
from __future__ import annotations

import argparse
import json
import re
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

CVD = {
    'normal': np.eye(3),
    'protan': np.array([[0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [-0.003882, -0.048116, 1.051998]]),
    'deutan': np.array([[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [-0.011820, 0.042940, 0.968881]]),
    'tritan': np.array([[1.255528, -0.076749, -0.178779], [-0.078411, 0.930809, 0.147602], [0.004733, 0.691367, 0.303900]]),
}
RGB_TO_XYZ = np.array([[0.4124564, 0.3575761, 0.1804375], [0.2126729, 0.7151522, 0.0721750], [0.0193339, 0.1191920, 0.9503041]])
WHITE = RGB_TO_XYZ.sum(axis=1)
CHANGED = 10.0
NAME = re.compile(r'^(?P<ground>[a-z0-9]+)_(?P<phase>[a-z0-9]+)\.jpg$')


def load(path: Path) -> np.ndarray:
    return np.asarray(Image.open(path).convert('RGB'), dtype=np.float64) / 255.0


def linear(srgb: np.ndarray) -> np.ndarray:
    return np.where(srgb <= 0.04045, srgb / 12.92, ((srgb + 0.055) / 1.055) ** 2.4)


def lab(lin: np.ndarray) -> np.ndarray:
    xyz = lin @ RGB_TO_XYZ.T / WHITE
    d = 6 / 29
    f = np.where(xyz > d ** 3, np.cbrt(xyz), xyz / (3 * d * d) + 4 / 29)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], axis=-1)


def luminance(lin: np.ndarray) -> np.ndarray:
    return lin @ np.array([0.2126729, 0.7151522, 0.0721750])


def far_rim_px(mask: np.ndarray) -> int | None:
    """Length of the first run of telegraph pixels from the top, median over the centre columns."""
    h, w = mask.shape
    runs = []
    for x in range(int(w * 0.48), int(w * 0.52) + 1):
        column = mask[:, x]
        top = np.argmax(column)
        if not column[top]:
            continue
        end = top
        while end < h and column[end]:
            end += 1
        runs.append(end - top)
    return int(np.median(runs)) if runs else None


def scene(with_path: Path, base_path: Path) -> dict:
    lit, base = linear(load(with_path)), linear(load(base_path))
    if lit.shape != base.shape:
        return {'error': f'size differs: {lit.shape} vs {base.shape}'}
    mask = np.linalg.norm(lab(lit) - lab(base), axis=-1) > CHANGED
    out: dict = {'size': [lit.shape[1], lit.shape[0]], 'coverage': round(float(mask.mean()), 4), 'farRimPx': far_rim_px(mask)}
    if not mask.any():
        return out
    for name, matrix in CVD.items():
        a = np.clip(lit[mask] @ matrix.T, 0, 1)
        b = np.clip(base[mask] @ matrix.T, 0, 1)
        de = np.linalg.norm(lab(a) - lab(b), axis=-1)
        la, lb = luminance(a), luminance(b)
        ratio = (np.maximum(la, lb) + 0.05) / (np.minimum(la, lb) + 0.05)
        out[name] = {
            'deltaE_median': round(float(np.median(de)), 1),
            'deltaE_p10': round(float(np.percentile(de, 10)), 1),
            'contrast_median': round(float(np.median(ratio)), 2),
            'contrast_p10': round(float(np.percentile(ratio, 10)), 2),
            'share_below_3to1': round(float((ratio < 3).mean()), 3),
        }
    return out


def sheet(rows: list[tuple[str, list[tuple[str, Path]]]], target: Path, width: int = 360) -> None:
    cells = [(g, p, path) for g, items in rows for p, path in items]
    if not cells:
        return
    sample = Image.open(cells[0][2])
    height = round(width * sample.height / sample.width)
    columns = max(len(items) for _, items in rows)
    canvas = Image.new('RGB', (columns * width, len(rows) * (height + 18)), (24, 24, 24))
    draw = ImageDraw.Draw(canvas)
    for r, (ground, items) in enumerate(rows):
        for c, (phase, path) in enumerate(items):
            x, y = c * width, r * (height + 18)
            canvas.paste(Image.open(path).convert('RGB').resize((width, height)), (x, y + 18))
            draw.text((x + 4, y + 3), f'{ground} / {phase}', fill=(235, 235, 235))
    target.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(target)


def main() -> int:
    parser = argparse.ArgumentParser(description='Slam telegraph readability numbers from capture pairs.')
    parser.add_argument('folder')
    parser.add_argument('--sheet')
    parser.add_argument('--json')
    args = parser.parse_args()
    folder = Path(args.folder)
    grounds: dict[str, dict[str, Path]] = {}
    for path in sorted(folder.glob('*.jpg')):
        match = NAME.match(path.name)
        if match:
            grounds.setdefault(match['ground'], {})[match['phase']] = path
    results: dict = {}
    rows = []
    for ground, phases in grounds.items():
        base = phases.get('base')
        shots = sorted((p, path) for p, path in phases.items() if p != 'base')
        rows.append((ground, shots))
        if base:
            results[ground] = {phase: scene(path, base) for phase, path in shots}
    text = json.dumps(results, indent=1)
    if args.json:
        Path(args.json).write_text(text, encoding='utf-8')
    print(text)
    if args.sheet:
        sheet(rows, Path(args.sheet))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())

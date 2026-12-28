"""Does the parry's fire stand where the blades meet? HitLooks' own `meet` is run on recorded parries and its picture laid as Studio lays one.

    python tools/qa/fan_place_check.py HitLooks.luau FAN_R.png FAN_L.png parry.json proof.json

The engine, measured on a board in Play 1187 (Effects, 26 Dec 2026): a particle is drawn twice as wide as its Size, faces the lens, and a positive Rotation
turns it counter-clockwise. The fire's place in a picture is the brightest spot of its first cell. Bars: 0.5 studs, whatever the slide, also when the camera jumps after it."""
import json
import os
import re
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ROW = re.compile(r"point ([-\d.]+) ([-\d.]+) ([-\d.]+), on screen \S+ \S+ lens at ([-\d.]+) ([-\d.]+) ([-\d.]+) looks ([-\d.]+) ([-\d.]+) ([-\d.]+)(?:, head ([-\d.]+) ([-\d.]+) ([-\d.]+), apart ([-\d.]+))?")


def fire(path):
    """How far the fire's middle lies from the middle of the first of four cells: right and up, in shares of the cell."""
    im = np.asarray(Image.open(path).convert("RGBA"), float) / 255
    h, w = im.shape[0] // 2, im.shape[1] // 2
    light = im[:h, :w, :3].min(2) * im[:h, :w, 3]
    light = np.where(light > light.max() * 0.8, light, 0)
    y, x = np.mgrid[:h, :w]
    return [float((light * x).sum() / light.sum() / w - 0.5), float(0.5 - (light * y).sum() / light.sum() / h)]


def main():
    look, right, left, *records = sys.argv[1:]
    text = "".join(json.dumps(json.loads(Path(r).read_text(encoding="utf8")), ensure_ascii=False) for r in records)
    rows = [[float(x) for x in m if x] for m in ROW.findall(text)]
    data = dict(R=fire(right), L=fire(left), look="tools/_fan_look.luau", rows=rows)
    lua = lambda x: "{" + ",".join(f"{k}={lua(v)}" for k, v in x.items()) + "}" if isinstance(x, dict) else "{" + ",".join(map(lua, x)) + "}" if isinstance(x, list) else json.dumps(x)
    out = ROOT / "tools/_fan_rows.luau"
    out.write_text("return " + lua(data))
    seen = ROOT / "tools/_fan_look.luau"  # lune_compat reads src and tools only
    seen.write_text(Path(look).read_text(encoding="utf8"), encoding="utf8")
    try:
        run = subprocess.run([sys.executable, str(ROOT / "tools/lune_compat.py"), "tools/fan_place_check.luau"], cwd=ROOT, env={**os.environ, "PYTHONUTF8": "1"}, capture_output=True, text=True, encoding="utf8")
        print(run.stdout.replace(" ¦ ", "\n") + run.stderr)
        return run.returncode
    finally:
        out.unlink()
        seen.unlink()


if __name__ == "__main__":
    sys.exit(main())

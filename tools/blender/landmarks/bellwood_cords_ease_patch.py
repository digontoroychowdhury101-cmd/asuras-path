"""Bellwood Pass A correction (16 Dec, orchestrator): keep round 1's six twisted cords with the fan, ease their
twist in from the fork (no horizontal collar under it), and keep the round 4 stair drapes off.
- VESP_LEFT_FAN=1 also builds the cords; the drapes need VESP_STAIR_DRAPES=1.
- Twist eases in: smoothstep over the first 60 studs below each bundle's top, so cords leave the fork near vertical;
  the total turn where a cord leaves is unchanged below that.
python -I tools/blender/landmarks/bellwood_cords_ease_patch.py (after bellwood_left_fan_patch.py)."""
import os
from pathlib import Path

P = Path("assets/source/landmarks/bellwood_temple_colossal/stair_reference_v21.py")
s = P.read_bytes().decode("utf-8")
nl = "\r\n" if "\r\n" in s else "\n"
s = s.replace("\r\n", "\n")
assert "def left_fan(" in s and "ease_in" not in s
rep = [
    ('    if os.environ.get("VESP_TRUNK_CORDS") == "1":\n',
     '    if os.environ.get("VESP_TRUNK_CORDS") == "1" or os.environ.get("VESP_LEFT_FAN") == "1":\n'),
    ("        stair_roots(h, bark)\n", '        if os.environ.get("VESP_STAIR_DRAPES") == "1":  # round 4 drapes, off since Pass A\n'
                                       "            stair_roots(h, bark)\n"),
    ("                phi = phi0 + rate * min(drop, 110)  # below that the back cords run straight down\n",
     "                ease_in = min(1.0, drop / 60) ** 2 * (3 - 2 * min(1.0, drop / 60))  # near vertical at the fork\n"
     "                phi = phi0 + rate * min(drop, 110) * ease_in  # below 110 the back cords run straight down\n"),
]
for a, b in rep:
    assert s.count(a) == 1, a[:70]
    s = s.replace(a, b)
compile(s, str(P), "exec")
tmp = P.with_suffix(".py.new")
tmp.write_bytes(s.replace("\n", nl).encode("utf-8"))
os.replace(tmp, P)
print("patched cords ease", P)

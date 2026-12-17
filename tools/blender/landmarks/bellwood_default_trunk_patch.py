"""Bellwood recipe default (16 Dec night, orchestrator): a plain build is the approved trunk (round-1 cords, twist
eased in from the fork, no drapes) with the fan OFF, so nobody builds a failed fan by accident.
- Cords: on unless VESP_TRUNK_CORDS=0 (=0 gives v21c's trunk).
- A4 fan: only with VESP_LEFT_FAN=a4 (A1-A3 rebuild from their own patch scripts and backups).
python -I tools/blender/landmarks/bellwood_default_trunk_patch.py (after bellwood_left_fan_a4_patch.py)."""
import os
from pathlib import Path

P = Path("assets/source/landmarks/bellwood_temple_colossal/stair_reference_v21.py")
s = P.read_bytes().decode("utf-8")
nl = "\r\n" if "\r\n" in s else "\n"
s = s.replace("\r\n", "\n")
rep = [
    ('    if os.environ.get("VESP_TRUNK_CORDS") == "1" or os.environ.get("VESP_LEFT_FAN") == "1":\n',
     '    if os.environ.get("VESP_TRUNK_CORDS", "1") == "1":  # the approved trunk is the default\n'),
    ('    if os.environ.get("VESP_LEFT_FAN") == "1":\n',
     '    if os.environ.get("VESP_LEFT_FAN") == "a4":  # A4 failed review (16 Dec): only on request\n'),
]
for a, b in rep:
    assert s.count(a) == 1, a[:70]
    s = s.replace(a, b)
compile(s, str(P), "exec")
tmp = P.with_suffix(".py.new"); tmp.write_bytes(s.replace("\n", nl).encode("utf-8")); os.replace(tmp, P)
print("patched default trunk", P)

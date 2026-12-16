"""Bellwood Pass A2 (16 Dec): aged_tree's steer() pushes every root away from the gate hall (+-X) while |x| < 104
and z > 60, even on the terraces far in front of the hall, so the left fan fought its own goal and knotted on the
first terrace. Fan roots skip that push once they are in front of the hall (y > -40); the rest of the tree is
untouched (FAN_ON is only set while left_fan runs).
python -I tools/blender/landmarks/bellwood_left_fan_steer_patch.py (after bellwood_cords_ease_patch.py)."""
import os
from pathlib import Path

P = Path("assets/source/landmarks/bellwood_temple_colossal/stair_reference_v21.py")
s = P.read_bytes().decode("utf-8")
nl = "\r\n" if "\r\n" in s else "\n"
s = s.replace("\r\n", "\n")
assert "FAN_ON" not in s
rep = [
    ("        if abs(p.x) < 104 and -128 < p.y and p.z > 60:  # flow around the gate hall, never over its face\n",
     "        if abs(p.x) < 104 and -128 < p.y and p.z > 60 and not (FAN_ON[0] and p.y > -40):  # flow around the gate hall\n"),
    ("def left_fan(root):\n", "FAN_ON = [False]  # set while left_fan pours: its roots may come forward over the terraces\n\n\ndef left_fan(root):\n"),
    ("    RNG.seed(2207)\n", "    RNG.seed(2207)\n    FAN_ON[0] = True\n"),
    ('    print("[fan] built", len(LEFT_FAN), "roots", flush=True)\n',
     '    FAN_ON[0] = False\n    print("[fan] built", len(LEFT_FAN), "roots", flush=True)\n'),
]
for a, b in rep:
    assert s.count(a) == 1, a[:60]
    s = s.replace(a, b)
compile(s, str(P), "exec")
tmp = P.with_suffix(".py.new"); tmp.write_bytes(s.replace("\n", nl).encode("utf-8")); os.replace(tmp, P)
print("patched fan steer", P)
# Pass A3 (same evening): the fan's goals moved out of the stair's keep-clear band, where blocked() had stopped each
# root as it neared its goal: (36,120)->(56,120), (40,165)->(64,178), (44,195)->(58,165), (46,150)->(60,150),
# (34,95)->(52,95). Applied as a direct edit of LEFT_FAN in stair_reference_v21.py.

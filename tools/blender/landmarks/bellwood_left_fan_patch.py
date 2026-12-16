"""Bellwood Pass A (16 Dec): the plate's left terrace fan. Five thick roots leave the left terrace roots where they
cross the gate podium (x 97-156, z ~114) and pour toward the viewer over the stepped terraces, forking twice
(the recipe's own root(): clings to stone, arches over each coping and down each face, tapers, tips dive into
joints, the stair and gate front stay clear), ending at the stair balustrade behind the left lion.
Runs with VESP_LEFT_FAN=1 (the trunk cords and stair drapes stay off without VESP_TRUNK_CORDS).
python -I tools/blender/landmarks/bellwood_left_fan_patch.py (on stair_reference_v21.py, after the cord patches)."""
import os
from pathlib import Path

P = Path("assets/source/landmarks/bellwood_temple_colossal/stair_reference_v21.py")
s = P.read_bytes().decode("utf-8")
nl = "\r\n" if "\r\n" in s else "\n"
s = s.replace("\r\n", "\n")
assert "def left_fan(" not in s, "already patched"
call = "        stair_roots(h, bark)\n        RNG.setstate(state)\n"
assert s.count(call) == 1
s = s.replace(call, call + '''    if os.environ.get("VESP_LEFT_FAN") == "1":
        state = RNG.getstate()  # built last and on its own seed: every limb and root above stays as v21c
        left_fan(root)
        RNG.setstate(state)
''')
code = '''

# Pass A (16 Dec): the plate's strongest read from the stair, the root fan over the left terrace walls beside the
# entrance. Image-left is +X. Each: start (on the left terrace roots at the gate podium), radius, length, goal on the
# stair balustrade behind the left lion (the lion stands at step 23, x ~55, y ~203).
LEFT_FAN = (
    ((97, -40, 115), 8.5, 300, (36, 120)),
    ((113, -40, 115), 9.0, 330, (40, 165)),
    ((131, -40, 116), 8.0, 320, (44, 195)),
    ((150, -40, 116), 7.5, 300, (46, 150)),
    ((80, -44, 116), 7.0, 260, (34, 95)),
)


def left_fan(root):
    """Pour LEFT_FAN through aged_tree's root(): two fork levels, so each reads as one thick root, its 2-3 forks,
    then thin ends gripping stone. Prints one [fan] line per primary root and the spine samples it added."""
    RNG.seed(2207)
    for number, (start, r0, length, goal) in enumerate(LEFT_FAN, 1):
        start, goal = Vector(start), Vector(goal)
        before = len(SPINE)
        root(start, (goal - start.xy).normalized(), r0, length, 2, goal)
        print("[fan] root", number, "from", tuple(round(c) for c in start), "toward", tuple(round(c) for c in goal),
              "spine samples", len(SPINE) - before, flush=True)
    print("[fan] built", len(LEFT_FAN), "roots", flush=True)
'''
i = s.index("\n\ndef aged_tree(h):")
s = s[:i] + code + s[i:]
compile(s, str(P), "exec")
tmp = P.with_suffix(".py.new")
tmp.write_bytes(s.replace("\n", nl).encode("utf-8"))
os.replace(tmp, P)
print("patched Pass A", P)

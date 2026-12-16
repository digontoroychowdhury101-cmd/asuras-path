"""BossAnimationRules.GaitStart against the clips' own keys (tools/animation/baize/gait_start.py): every Baize gait clip
(walk and run; turns start at 0) is listed, at the keyframe whose planted paws sit closest to the Idle clip's stance (the smallest in its cycle), and
BossAnimations starts a gait clip there from a stand. A changed clip fails here until the table is reprinted.
Run: python3 tools/test_gait_start.py
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools" / "animation" / "baize"))
import gait_start as g  # noqa: E402

passed = failed = 0


def check(name, ok):
    global passed, failed
    if ok:
        passed += 1
    else:
        failed += 1
        print("FAIL " + name)


rules = (ROOT / "src" / "shared" / "BossAnimationRules.luau").read_text(encoding="utf-8")
block = re.search(r"Rules\.GaitStart = table\.freeze\(\{(.*?)\}", rules, re.S)
listed = {k: float(v) for k, v in re.findall(r"(\w+) = ([\d.]+),", block.group(1))} if block else {}
want = g.table()
check("GaitStart lists every Baize gait clip and nothing else", set(listed) == set(want))
check("turns start at zero: no TurnLeft/TurnRight in GaitStart", not any("_Turn" in k for k in listed))
check("walk and run start matched in both phases", all("VenerableBaize_P%d_%s" % (p, c) in listed for p in (1, 2) for c in ("WalkForward", "RunForward")))
for key, (t, d) in want.items():
    phase, clip = int(key.split("_P")[1][0]), key.split("_", 2)[2]
    at = dict(g.scores(phase, clip))
    start = listed.get(key)
    near = min(at, key=lambda x: abs(x - start)) if start is not None else None
    check("%s starts at %.3f (listed %s)" % (key, t, start), start is not None and abs(start - t) < 1e-3)
    check("%s: at its start the planted paws are the closest to the idle stance in the cycle" % key,
          near is not None and at[near] <= min(at.values()) + 1e-9)
anim = (ROOT / "src" / "client" / "Controllers" / "BossAnimations.luau").read_text(encoding="utf-8")
check("BossAnimations starts a gait clip from a stand at Rules.GaitStart",
      re.search(r"if not carry and fromStand and Rules\.GaitStart\[resolved\.Key\] then", anim) is not None)
print("gait start: %d passed, %d failed" % (passed, failed))
sys.exit(1 if failed else 0)

"""BossAnimationRules.GaitStart against the clips' own keys (tools/animation/baize/gait_start.py): every Baize gait clip
(walk and run; turns start at 0) is listed. A walk starts at the key whose simulated start slides least (gait_sim.py), a run at
the key whose planted paws sit closest to the Idle clip's stance, and BossAnimations starts a gait clip there from a stand.
A changed clip fails here until the table is reprinted.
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
import gait_sim as sim  # noqa: E402

for key, (t, d) in want.items():
    phase, clip = int(key.split("_P")[1][0]), key.split("_", 2)[2]
    start = listed.get(key)
    check("%s starts at %.3f (listed %s)" % (key, t, start), start is not None and abs(start - t) < 1e-3)
    if start is None:
        continue
    if clip == "WalkForward":
        slides = [sim.start_slide(phase, k) for k, _ in sim.keys(phase, clip)[:-1]]
        check("%s: its simulated start slides least in the cycle (%.3f studs)" % (key, sim.start_slide(phase, start)),
              sim.start_slide(phase, start) <= min(slides) + 1e-9)
    else:
        at = dict(g.scores(phase, clip))
        near = min(at, key=lambda x: abs(x - start))
        check("%s: at its start the planted paws are the closest to the idle stance in the cycle" % key, at[near] <= min(at.values()) + 1e-9)
# Film 14 (20 Dec): walk 0.600 began 0.018 rig units above the right hind's low point, one key before it lands 1.07 studs ahead of
# its idle spot; the old 0.01 band called that paw lifted, and the fade dragged it 1.8 studs.
walk1 = [(t, g.paws(g.rig(1), b)) for t, b in g.keyframes(g.CLIPS / "VenerableBaize_P1_WalkForward.rbxmx")]
low = min(f["R_HindToes"][2] for _, f in walk1)
at06 = next(f for t, f in walk1 if abs(t - 0.6) < 1e-3)
check("the contact band counts walk 0.600's landing right hind as planted", at06["R_HindToes"][2] <= low + g.BAND)
check("the simulation sees walk 0.600's drag (over 1 stud) that the listed start avoids",
      sim.start_slide(1, 0.6) > 1.0 > sim.start_slide(1, listed.get("VenerableBaize_P1_WalkForward", 0.6)))
anim = (ROOT / "src" / "client" / "Controllers" / "BossAnimations.luau").read_text(encoding="utf-8")
check("BossAnimations starts a gait clip from a stand at Rules.GaitStart",
      re.search(r"if not carry and fromStand and Rules\.GaitStart\[resolved\.Key\] then", anim) is not None)
print("gait start: %d passed, %d failed" % (passed, failed))
sys.exit(1 if failed else 0)

"""What the Monk's fight teaches has to be true of his clips: the long and short hand rise alike, and each tell is its own big shape.

    python tools/test_monk_tells.py
"""
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools/animation"))
from clip_poses import Clip  # noqa: E402

REST_HAND = {"Right": (1.04, -0.89, 0), "Left": (-1.04, -0.89, 0)}


def clip(name):
    return Clip(ROOT / "assets/animations/opening_cast/monk" / ("Monk_%s.rbxmx" % name))


if not (ROOT / "assets/animations/opening_cast/monk/Monk_LongHand.rbxmx").exists():
    print("test_monk_tells: NOT RUN, the new Monk's clips are not public yet (they are on Player feel's branch)")
    sys.exit(0)
rest = clip("Guard")
rest.keys = {}
rest = rest.world(0)


def hand(world, side):
    """Where his visible open hand is (monk_clips.py's fist), root space."""
    part = side + "Hand"
    return (world[part] @ np.linalg.inv(rest[part]) @ np.append(REST_HAND[side], 1))[:3]


def spread(world):
    return hand(world, "Right")[0] - hand(world, "Left")[0]


long, short = clip("LongHand"), clip("ShortHand")
for t in np.arange(0, 0.301, 1 / 60):  # nobody can tell them apart until the short one falls
    a, b = long.world(t), short.world(t)
    gap = max(np.linalg.norm(a[p][:3, 3] - b[p][:3, 3]) for p in a)
    assert gap < 0.02, "long and short hand differ by %.2f studs at %.2f s" % (gap, t)
for c, until in ((long, 1.0), (short, 0.4)):
    for t in np.arange(0.2, until, 0.05):
        w = c.world(t)
        assert hand(w, "Right")[1] > w["Head"][1, 3] + 0.5, "%s: the hand is not over his head at %.2f s" % (c.name, t)
assert hand(short.world(0.55), "Right")[1] < 0.8 < hand(long.world(0.55), "Right")[1], "at 0.55 s one has landed and the other still hangs"

guard = max(abs(spread(clip("Guard").world(t))) for t in (0, 0.8))
for name, t in (("Listening", 0.4), ("Listening", 1.2), ("OpenBack", 0.12)):
    assert spread(clip(name).world(t)) > guard + 2, "%s at %.2f s is not much wider than his guard" % (name, t)
over, back = clip("OpenOver").world(0.28), clip("OpenBack").world(0.15)
assert over["Head"][2, 3] < -1.2 and back["Head"][2, 3] > 0.6, "one stumble falls at the player, the other away from him"
print("test_monk_tells: passed (guard %.1f studs wide, listening %.1f)" % (guard, spread(clip("Listening").world(0.4))))

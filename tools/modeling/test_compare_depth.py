"""Self-check for compare_depth.relief_call: a raised bump, a sunk dip and a flat face are called as such."""

import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from compare_depth import relief_call  # noqa: E402

close = np.zeros((60, 60))
ok = np.ones_like(close, bool)
close[10:20, 10:20] = 0.5   # raised
close[30:40, 30:40] = -0.5  # sunk
assert relief_call(close, ok, (10, 20, 10, 20), 0.01) == "raised"
assert relief_call(close, ok, (30, 40, 30, 40), 0.01) == "sunk"
assert relief_call(close, ok, (45, 55, 5, 15), 0.01) == "flat"
assert relief_call(close, np.zeros_like(ok), (10, 20, 10, 20), 0.01) == "unscored"
print("test_compare_depth ok")

from compare_depth import pair_order  # noqa: E402

assert pair_order(0.6, 0.4, 10.0, 5.0, 0.05) == "agrees"
assert pair_order(0.6, 0.4, 5.0, 10.0, 0.05) == "reversed"
assert pair_order(0.42, 0.40, 5.0, 10.0, 0.05) == "unscored"  # guide gap under the margin
assert pair_order(0.6, float("nan"), 5.0, 10.0, 0.05) == "unscored"
print("pair_order ok")

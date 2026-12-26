"""Anselm's new answers to a heavy blow, drafts (25 Dec 2026). Film 372 gave the clips of 23 Dec 3 of 10: too small to see past his robe and the
player's back. Form 1, the abbot: the blow takes his hold. Nothing here is exported or played yet; a draft moves into shen_clips once it has its mark.
"""
import numpy as np

import shen_clips as S
import shen_lib as L
from shen_lib import Clip

K, H, E = S.K, S.H, S.E
_built = {}


def today(phase, name):
    if phase not in _built:
        _built[phase] = {c.name: c for c in S.build(phase)}, dict(S.GUARD)
    return _built[phase][0]["GrandmasterShen_P%d_%s" % (phase, name)]


def guard(phase):
    today(phase, "Idle")
    return _built[phase][1]


def front(more=0.0):
    """Struck in the chest: the blow drives him back and opens him. The chest goes first, the head is left behind for one picture, the lead hand is torn off
    the haft and flies up, the heavy blade lags behind him and then sinks out to the side (never up: a high blade reads as a wind-up; never more than
    25 degrees in a thirtieth of a second: it jumped 56). The rear foot catches him 2 studs behind,
    the front one keeps only its heel. Only then he bends, and draws himself up over his feet, the head last. Both feet are home by 0.46 s: the stagger ends
    at 0.48 and the game leaves the clip there. (First idea, a deep fold over the place: 3 of 10, from in front it read as a duck. dc6723f5)"""
    G = guard(1)
    step, heel = (0.3, 2.05, 0, -44, 0), (0.0, -0.4, -0.115, 2.0, 14)

    def torn(h, **kw):
        return {**G, "lhw": 0.0, "ltw": 1.0, "haft": h, "face": E(h), **kw}
    return Clip(S.RIGS[1], "GrandmasterShen_P1_HitHeavyFront", 0.84, [
        K(0, **G),
        K(0.05, "snap", **torn(H(-2, -7), pel=(-0.18, -0.12, 0.42), pelR=(-4, -12, 3), chest=(-18 - more, 14, 8), neck=(20 + more, 12, 0), rf=(0.3, 1.2, 0.25, -34, -10),
                               lf=(0.0, -0.4, -0.03, 2.0, 4), rp=(0.8, -0.15, -0.15), lt=(-1.2, 0.3, -0.85))),
        K(0.12, "out", **torn(H(22, -14), pel=(-0.42, -0.36, 0.95), pelR=(-12, 6, 7), chest=(-26 - more, 32, 15), neck=(26 + more, -18, 0), rf=step, lf=heel,
                              rp=(1.0, -0.3, 0.0), lt=(-1.35, 1.0, -0.3))),
        K(0.21, "io", **torn(H(46, -24), pel=(-0.5, -0.6, 1.14), pelR=(-6, 8, 6), chest=(-6 - more, 26, 13), neck=(-4 + more, -8, 0), rf=step, lf=heel,
                             rp=(0.95, -0.5, 0.05), lt=(-1.35, 0.2, 0.1))),
        K(0.32, "io", **torn(H(50, -27), pel=(-0.34, -0.5, 0.98), pelR=(6, -6, 3), chest=(20, 8, 5), neck=(4, 14, 0), rf=step, lf=(0.0, -0.4, -0.03, 2.0, 4),
                             rp=(0.75, -0.35, 0.0), lt=(-0.75, -0.75, -0.55))),
        K(0.46, "io", **torn(H(24, -20), pel=(-0.05, -0.28, 0.36), pelR=(9, -24, 0), chest=(22, -8, 2), neck=(6, 30, 0), rf=(0.2, 0.5, 0.0, -25, 0),
                             rp=(0.5, -0.05, -0.25), lt=(-0.15, -0.75, -1.1))),
        K(0.64, "io", **{**G, "pel": (0.02, -0.15, 0.1), "pelR": (6, -29, 0), "chest": (12, -13, 0), "neck": (12, 37, 0)}),
        K(0.84, "io", **G)],
        priority="Action3", feet_free=[(0, 0.84)], authored_feet=True, notes="A heavy blow from the front drives him back a step and opens him: one hand torn off the haft and flung up, the blade sinks; the rear foot catches him, and he draws himself up.")


DRAFTS = {"HitHeavyFront": (1, front, (0.0, 0.05, 0.12, 0.21, 0.32, 0.46, 0.64))}

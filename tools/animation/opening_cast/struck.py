"""Anselm's answers to a heavy blow by one recipe (answers_try/front_7b.py): every part has its own times, read with a curve that never overshoots, into a key every
thirtieth of a second. The hand on the polearm, the polearm and nothing else trail the chest by a moment, so that they are dragged and swing past by themselves.
"""
import numpy as np
from scipy.interpolate import PchipInterpolator

import shen_answers as A
import shen_clips as S
import shen_lib as L

K, H, E = S.K, S.H, S.E
WIDE = (.42, -.18, .13)  # his second trunk is broader: how much further out, lower and back the fist is while he is thrown
LEAD = (.72, -.75, -1.0)  # where the lead hand holds the haft in the stance, from its shoulder


def planted(foot, pitch, phase=1):
    """A foot standing on its ball (pitch under 0) or its heel (over 0) where it stood flat. The second body has a longer foot than shen_lib.foot_roll knows (measured 25 Dec)."""
    a, b, th = (.23 if pitch >= 0 else -.78), .4, np.radians(pitch)
    up, fwd = L.foot_roll(pitch) if phase == 1 else (a * np.sin(th) + b * np.cos(th) - b, a * np.cos(th) - b * np.sin(th) - a)
    a = np.radians(foot[3])
    return foot[0] - np.sin(a) * fwd, foot[1] - np.cos(a) * fwd, up, foot[3], pitch


# his second form's stoop, which shen_lib.Clip lays over every clip (Clip.controls; its CORRUPT_TWIST is 0)
STOOP = {"pel": (0, -.1, -.03), "pelR": (6, 0, 0), "chest": (8, 0, 0), "neck": (20, 0, 0)}


def answer(phase, name, end, path, feet, notes, drag=.05):
    """path: part -> [(seconds, value)], from just after the stance to just before it; "drp" is added to where the dragged hand is ("rp": where it is, not dragged), "aim" is the
    polearm's (turn, height), "hold" the lead hand's grip. feet: foot -> {seconds: where it is, or only its pitch while it stands where it stood}. A path says what the body
    really does, in both forms: a thrown body loses its stoop within 0.1 s and finds it again in the last 0.25 s."""
    G, rig = A.guard(phase), S.RIGS[phase]
    first = {"aim": (-14, -6), "hold": 1.0, "lt": LEAD, "drp": (0, 0, 0)}
    way = {}
    for k, v in path.items():
        stance = first[k] if k in first else G[k]
        way[k] = PchipInterpolator([0] + [t for t, _ in v] + [end], np.array([stance] + [x for _, x in v] + [stance], float))
    lost = PchipInterpolator([0, .1, end - .25, end], [0, 1, 1, 0] if phase == 2 else [0] * 4)
    wide = PchipInterpolator([0, .06, .14, .76, .94, end], np.outer([0, .6, 1, 1, .4, 0], WIDE if phase == 2 else (0, 0, 0)))

    def chest(t):
        t = np.clip(t, 0, end)
        p = {k: way[k](t) + (np.multiply(STOOP[k], 1 - lost(t)) if phase == 2 else 0) for k in ("pel", "pelR", "chest")}
        low = rig.pivoted(np.eye(4), "LowerTorso", L.homog(L.euler(p["pelR"]), p["pel"]))
        up = rig.pivoted(low, "UpperTorso", L.homog(L.euler(p["chest"])))
        return up[:3, :3], (up @ np.append(rig.JOINT["UpperTorso"], 1))[:3]

    (R0, a0), grip = chest(0), np.asarray(G["rp"], float)
    keys = [K(0, **G)]
    for i in range(1, round(end * L.FPS)):
        t = i / L.FPS
        now = {k: f(t) - np.multiply(STOOP.get(k, 0), lost(t)) for k, f in way.items()}
        aim, hold, more = H(*now.pop("aim")), float(now.pop("hold")), now.pop("drp", 0.0) + wide(t)
        R1, a1 = chest(t - drag * min(1, t / .1) * min(1, (end - t) / .15))
        hand = now.pop("rp") if "rp" in now else a1 + R1 @ R0.T @ (grip - a0)
        keys.append(K(t, "lin", haft=aim, face=E(aim), lhw=hold, ltw=1 - hold, rp=hand + more, **now))
    keys += [K(t, "lin", **{foot: v if np.ndim(v) else planted(G[foot], v, phase)}) for foot, at in feet.items() for t, v in at.items()]
    return L.Clip(rig, "GrandmasterShen_P%d_%s" % (phase, name), end, keys + [K(end, "lin", **G)], priority="Action3", feet_free=[(0, end)], authored_feet=True, notes=notes)


# His second form is held up from outside: after the blow he does not catch his breath. The trunk sags with head and arms hanging, then he is pulled up by the breastbone in one go,
# the head left hanging a moment longer, and only then thrown upright.
HANG = {
    "pelR": [(.42, (14, -26, 4)), (.52, (16, -31, -3)), (.62, (12, -32, -2)), (.7, (2, -32, 0)), (.77, (-4, -32, 0)), (.88, (3, -32, 0))],
    "chest": [(.38, (40, -14, 7)), (.46, (46, -4, 10)), (.54, (42, 6, 2)), (.62, (37, 0, -4)), (.68, (20, -10, -2)), (.74, (-7, -16, 0)), (.79, (-15, -19, 0)), (.88, (3, -17, 0)), (.98, (13, -18, 0))],
    "neck": [(.38, (36, 12, -12)), (.46, (46, 4, -20)), (.54, (42, 14, 2)), (.62, (45, 24, 18)), (.68, (50, 24, 14)), (.74, (47, 26, 4)), (.8, (20, 32, 0)), (.86, (-8, 38, 2)), (.94, (12, 40, 1)), (1.02, (23, 38, 0))],
    "lt": [(.38, (-.42, -1.36, -.3)), (.46, (-.1, -1.34, -.6)), (.54, (-.34, -1.43, .02)), (.62, (-.66, -1.3, .14)), (.69, (-.6, -1.32, -.3)), (.75, (-.6, -1.2, -.65)), (.82, (-.2, -1.05, -1.02)), (.9, (.36, -.92, -1.12)), (1.0, LEAD)],
}


def rolled(feet, foot):
    """The heel of the standing foot comes up a little earlier and slower than in his first form: the longer foot slid."""
    return dict(feet, **{foot: {**{t: v for t, v in feet[foot].items() if t > .09}, .017: -6, .033: -16, .05: -25, .067: -31}})


# The same rise, slow and heavy, in case the pull above reads as a jerk (a judge: "as if on a cue"): the hips are lifted first, the trunk is drawn after them, the head comes up last,
# and nothing goes higher than his stance.
HEAVY = {
    "pelR": HANG["pelR"][:3] + [(.72, (13, -32, 1)), (.82, (9, -31, 0)), (.92, (7, -31, 0)), (1.04, (9, -30, 0))],
    "chest": HANG["chest"][:4] + [(.72, (38, -4, 1)), (.81, (31, -9, 1)), (.9, (21, -12, 0)), (1.0, (13, -14, 0)), (1.1, (10, -14, 0))],
    "neck": HANG["neck"][:4] + [(.72, (47, 26, 8)), (.82, (50, 28, -5)), (.92, (45, 32, -3)), (1.02, (33, 36, 0)), (1.12, (22, 38, 0))],
    "lt": HANG["lt"][:4] + [(.72, (-.5, -1.38, -.12)), (.82, (-.3, -1.34, -.42)), (.94, (.12, -1.12, -.8)), (1.06, (.55, -.86, -.98))],
}
RISE = {"snap": (HANG, [.62, .69, .76, .86, .95, 1.0], [-.6, -.3, -.04, 0, -.2, -.18]), "heavy": (HEAVY, [.62, .72, .83, .94, 1.05], [-.68, -.56, -.36, -.22, -.18])}


def strung(path, side=0, rise="snap"):
    """The same blow in his second form: keeps his way through the blow (to 0.30 s), then HANG. The hips are held up while trunk, head and arms go on sinking (a judge: a long
    deep crouch reads as kneeling down on purpose). side: +1 thrown to his left, -1 to his right: he hangs over that side, he does not bow."""
    hang, when, hips = RISE[rise]
    out = {k: [x for x in v if x[0] <= .3 or k not in hang] + hang.get(k, []) for k, v in path.items()}
    if side:
        over = PchipInterpolator([0, .1, .2, .3, .46, .62, .74, 1.1], [0, 0, .6, 1, 1.15, 1, 0, 0])  # how far the bow is turned into a bend over the side
        for part, bow, bend in (("chest", .6, 24), ("neck", .35, 16)):
            out[part] = [(t, (p * (1 - bow * float(over(t))), y, r + side * bend * float(over(t)))) for t, (p, y, r) in out[part]]
    first = dict(path["pel"])[.3][1]
    high = PchipInterpolator([.3, .38, .46, .54] + when, [first, -.84, -.6, -.68] + hips)
    out["pel"] = [(t, (x, float(high(t)) if .3 < t <= when[-1] else y, z)) for t, (x, y, z) in path["pel"]]
    return out

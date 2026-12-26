"""Hard faults of a draft answer to a blow (or of a blow of his own: a clip with a contact; heavy.lay), in two seconds, no Blender and no bake: feet, blade, limbs through him, stillness, a sudden return, which part goes first.

    python tools/animation/opening_cast/answer_check.py DRAFT.py|HitHeavyFront [SHEET.png]

DRAFT.py: clip() returns a shen_lib.Clip of form 1. SHEET.png: the plain figure from the front and from his right (16 moments), then black shapes with robe and polearm.
Studs and seconds of the game. A raw pose: the bake still clears an arm or the haft that touches him by less than the limits here.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent)]
import black_strip as B  # noqa: E402
import blind_pair as P  # noqa: E402
import shen_answers as A  # noqa: E402
import heavy as H  # noqa: E402
import shen_lib as L  # noqa: E402

FREE = 0.48  # the server's heavy stagger ends: from here the game may leave the clip with a fade
BODY = ("pelvis", "neck", "head", "elbow_r", "elbow_l", "hand_r", "hand_l", "knee_r", "knee_l")


def turn(a, b):
    return float(np.degrees(np.arccos(np.clip((np.trace(a.T @ b) - 1) / 2, -1, 1))))


def order(series, dt, moved=0.35):
    """Seconds at which each part has first gone `moved` studs from its place (half of its swing misleads where he is thrown and then folds: 25 Dec)."""
    return {k: round(float(np.argmax(np.linalg.norm(v - v[0], axis=1) >= moved) * dt), 3) for k, v in series.items()}


def measure(clip):
    phase = 2 if "_P2_" in clip.name else 1
    cloud, faults = B.points(phase), []
    own, pull = bool(clip.contacts), getattr(clip, "pull", None)  # own: his blow, not an answer to one; pull: the server takes him on meanwhile, the floor of the clip goes back
    floor = np.array([0.0] * 3) if not pull else None
    under = lambda t: floor if floor is not None else np.array([0, 0, H.root(t, pull)])  # noqa: E731
    baked, clip._side = [], {}
    for t in clip.frames():
        c = clip.controls(t)
        local, world, diag = clip.solve(c)
        baked.append([t, local, world, diag, c])
    clip._side = None
    L.derive_helpers(clip, baked)
    stats, problems = L.validate(clip, baked)
    faults += [p for p in problems if "wrist" not in p]  # the bake chooses the grips
    dt, end = 1 / 60, clip.length
    T = np.arange(0, end + 1e-6, dt)
    W = [clip.solve(clip.controls(float(t)))[1] for t in T]
    pose = P.ours_of(clip, phase)
    J = {k: np.array([pose(float(t))[k] - under(t) for t in T]) * B.SCALE for k in BODY}
    glaive = cloud["Glaive"]
    tip = glaive[np.argmin((glaive @ W[0]["Glaive"][:3, :3].T + W[0]["Glaive"][:3, 3])[:, 2])]
    J["blade"] = np.array([w["Glaive"][:3, :3] @ tip + w["Glaive"][:3, 3] - under(t) for t, w in zip(T, W)]) * B.SCALE
    # the professional clip turns its trunk 17 degrees at most, an upper arm 25
    for part, limit, what in [("Glaive", 22 if own else 9, "the polearm")] + [(p, 26, p) for p in ("UpperTorso", "LowerTorso")] + [(p, 32, p) for p in ("Head", "RightUpperArm", "LeftUpperArm")]:
        a = [turn(u[part][:3, :3], v[part][:3, :3]) for u, v in zip(W, W[1:])]
        if max(a) > limit:
            faults.append("%s jumps: %.0f degrees in a sixtieth of a second at %.2f s (limit %d)" % (what, max(a), T[int(np.argmax(a))], limit))
    for side in ("Right", "Left"):
        C, worst, sunk = cloud[side + "Foot"], (0, 0), (0, 0)
        at = [(C @ w[side + "Foot"][:3, :3].T + w[side + "Foot"][:3, 3] - (0, B.SOLE, 0) - under(t)) * B.SCALE for t, w in zip(T, W)]
        base = at[0][:, 1].min()
        for i in range(1, len(at)):
            low = int(np.argmin(at[i][:, 1]))
            h = at[i][low, 1] - base
            sunk = min(sunk, (h, T[i]))
            if h < 0.04 and at[i - 1][low, 1] - base < 0.04:
                worst = max(worst, (float(np.linalg.norm((at[i][low] - at[i - 1][low])[[0, 2]]) / dt), T[i]))
        if worst[0] > 1.6:
            faults.append("%s foot slides on the floor: %.1f studs a second at %.2f s" % ((side,) + worst))
        if sunk[0] < -0.08:
            faults.append("%s foot sinks %.2f studs into the floor at %.2f s" % (side, -sunk[0], sunk[1]))
        if own:
            continue
        # the game may let go of the clip from FREE on: a foot stands then, at home or still behind (his next movement starts from there), never in mid-step
        i = int(0.5 / dt)
        away, up = np.linalg.norm((at[i].mean(0) - at[0].mean(0))[[0, 2]]), at[i][:, 1].min() - base
        if away > 0.35 and up > 0.04:
            faults.append("%s foot is in mid-step at 0.50 s, %.1f studs from its place: the game may already let go of the clip there" % (side, away))
    speed = np.max([np.linalg.norm(np.diff(J[k], axis=0), axis=1) / dt for k in BODY], axis=0)
    tall = float(np.ptp([v[1] for k, v in pose(0.0).items() if np.ndim(v) == 1])) * B.SCALE
    still, run = [], 0
    for t, v in zip(T[1:], speed):
        run = run + dt if v < 0.45 * tall and t < end - 0.12 else 0  # the professional clip never falls under it before its last 0.2 s
        still.append((run, t))
    if max(still)[0] > 0.1 and not own:
        faults.append("stands still for %.2f s until %.2f s" % max(still))
    gone = np.mean([np.linalg.norm(J[k] - J[k][0], axis=1) for k in BODY], axis=0)
    peak, late = float(gone.max()), float(gone[int(0.52 / dt)])
    if late < 0.25 * peak and not own:
        faults.append("he is suddenly back: at 0.52 s only %.0f%% of the way from his stance is left" % (100 * late / peak))
    if own:
        last = np.mean([np.linalg.norm(J[k][-1] + H.root(end, pull) * np.array([0, 0, B.SCALE]) - J[k][0]) for k in BODY])
        return faults + (["the last pose is not his stance (%.2f studs off)" % last] if last > .03 else []), {"still": max(still)}, pose, cloud
    if gone[-1] > 0.03:
        faults.append("the last pose is not his stance (%.2f studs off)" % gone[-1])
    if end > 1.25:
        faults.append("longer than 1.25 s")
    first = order({k: J[k] for k in ("pelvis", "neck", "head", "hand_r", "hand_l", "blade")}, dt)
    if min(first["pelvis"], first["neck"]) > min(first["head"], first["hand_l"], first["hand_r"], first["blade"]) + 0.02:
        faults.append("the trunk goes later than head, hands or blade: " + str(first))
    say = {"length": end, "fastest joint, body heights a second, at 0/.07/.13/.2/.3/.4/.5/.6/.7 s": [round(float(speed[min(int(x / dt), len(speed) - 1)]) / tall, 1) for x in (0, .067, .134, .2, .3, .4, .5, .6, .7)], "has left its place at": first, "chest driven, studs": round(float(np.linalg.norm((J["neck"] - J["neck"][0])[:, [0, 2]], axis=1).max()), 2),
           "hips driven": round(float(np.linalg.norm((J["pelvis"] - J["pelvis"][0])[:, [0, 2]], axis=1).max()), 2), "hips drop": round(float((J["pelvis"][0, 1] - J["pelvis"][:, 1]).max()), 2),
           "furthest from his stance at": round(float(T[int(np.argmax(gone))]), 2), "way left at 0.30/0.52/0.70 s": [round(float(gone[min(int(x / dt), len(gone) - 1)] / peak), 2) for x in (.3, .52, .7)],
           "arm in trunk": [stats.get("arm_in_torso_right"), stats.get("arm_in_torso_left")], "polearm in trunk/legs": [stats.get("in_weapon_torso"), stats.get("in_weapon_legs")]}
    return faults, say, pose, cloud


def sheet(out, clip, pose, cloud):
    n, w, h = 16, P.W, P.HI
    im = Image.new("RGB", (w * 8, (h + 24) * 4 + 2 * 248), (24, 24, 28))
    d, font, z = ImageDraw.Draw(im), ImageFont.truetype("C:/Windows/Fonts/segoeui.ttf", 17), P.middle(pose, clip.length)
    for v, side in enumerate((False, True)):
        for i in range(n):
            t, x, y = clip.length * i / (n - 1), i % 8 * w, (v * 2 + i // 8) * (h + 24)
            im.paste(P.draw(pose(t), side, z), (x, y + 24))
            d.text((x + 6, y), "%.2f s" % t, font=font, fill="white")
        for i in range(8):
            t = (0, .05, .12, .2, .3, .42, .55, .75)[i] * max(clip.length / 0.84, 1)
            c = B.cell(clip, min(t, clip.length), cloud, side).resize((w, int(B.HI * w / B.W)))
            im.paste(c, (i * w, (h + 24) * 4 + v * 248 + 22))
            d.text((i * w + 6, (h + 24) * 4 + v * 248), "%.2f s, robe and polearm" % min(t, clip.length), font=font, fill="white")
    im.save(out)


if __name__ == "__main__":
    draft = P.draft(sys.argv[1])[1]
    bad, say, posed, points = measure(draft)
    for k, v in say.items():
        print("  %s: %s" % (k, v))
    print("HARD FAULTS: " + ("none" if not bad else "\n  - " + "\n  - ".join(bad)))
    if len(sys.argv) > 2:
        sheet(sys.argv[2], draft, posed, points)
        print("wrote", sys.argv[2])

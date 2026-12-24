"""Skarn's arrival (outputs/concepts/cutscenes/skarn/STAGE_PLAN.md, without the chain): one uncut clip from asleep to his idle.

    python tools/animation/wyrm/wyrm_arrival.py            # bake, check, write work/wyrm_anim/arrival/{Arrival.json,AzureWyrm_P1_Arrival.rbxmx}

He lies side-on to the stair, his good left eye toward the players, and breathes. The lid slides back and the eye finds them; he
uncoils nose to tail, opens his wings, and one leap swings him round to face them; he lands, draws his neck back and roars.
Built from wyrm_clips (the rig, the planted-paw IK, the floor solve, the checks) and its take-off and landing, so his weight and
his wing-beat are the ones he fights with. The clip stays out of assets/animations until its upload is approved. SkarnArrival.luau holds
the same times for the camera; test_skarn_arrival.luau compares them with TIMES below.
"""
import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import wyrm_clips as W  # noqa: E402
import wyrm_export as X  # noqa: E402

TIMES = {"Lid": 3.0, "Look": 3.75, "Rise": 4.4, "Leap": 6.1, "Land": 7.55, "Roar": 8.65, "Shut": 10.55, "Length": 11.2}
SIDE = -90.0  # degrees he lies turned from the players: nose to the west, left flank to the south
LEAP = 0.30  # rig units (8.7 studs in game) the leap adds over the take-off's own rise
SINK = -0.064  # rig units his body rests under the stance: belly on the floor
OUT = W.ROOT / "work" / "wyrm_anim" / "arrival"
seg, kv, lerp = W.seg, W.kv, W.lerp
BREATH = 3.4  # seconds a sleeping breath takes


def mix(a, b, k):
    """Pose a moved k of the way to pose b: turns, root and paw targets."""
    P = W.Pose()
    for n in set(a.turn) | set(b.turn):
        u, v = a.turn.get(n, [0.0] * 3), b.turn.get(n, [0.0] * 3)
        P.turn[n] = [lerp(u[i], v[i], k) for i in range(3)]
    P.root = lerp(a.root, b.root, k)
    for paw in set(a.feet) | set(b.feet):
        (ta, wa), (tb, wb) = a.feet.get(paw, (None, 0.0)), b.feet.get(paw, (None, 0.0))
        ta, tb = (tb if ta is None else ta), (ta if tb is None else tb)
        P.feet[paw] = (lerp(ta, tb, k), lerp(wa, wb, k))
    return P


def breath(t):
    """Slow in, slower out: 0 empty, 1 full."""
    u = (t % BREATH) / BREATH
    return W.smooth(u / 0.4) if u < 0.4 else 1 - W.smooth((u - 0.4) / 0.6)


def asleep(t):
    """Belly down, neck laid round to his left with the chin on the floor, the tail curled in after it, wings shut over him."""
    P, b = W.Pose(), breath(t)
    P.root += (0, 0, SINK + 0.022 * b)
    P.add("Spine2", (-1.5 * b, 0, 2))
    P.add("Spine3", (-4.5 * b, 0, 3))
    for n, x, z in (("Neck1", 12, 8), ("Neck2", 4, 12), ("Neck3", -8, 13), ("Neck4", -14, 12), ("Head", -22, 4)):
        P.add(n, (x + 1.2 * b * (1 if n == "Neck1" else 0), 0, z))
    W.wings(P, -20 + 11 * b, spread=8, elbow=14, tip=0, droop=4 - 2 * b, tipz=8)
    for k in range(1, 10):
        P.add("Tail%d" % k, (1.5 * (k == 1), 0, -(5 + 1.9 * k)))
    return P


# each bone's place in the uncoiling: seconds after Rise it starts, seconds it takes. Nose first, tail last.
RISE = {"Head": (0.0, 0.75), "Neck4": (0.08, 0.75), "Neck3": (0.16, 0.8), "Neck2": (0.24, 0.8), "Neck1": (0.32, 0.8),
        "Spine3": (0.42, 0.7), "Spine2": (0.5, 0.7), "Spine1": (0.58, 0.7), "Root": (0.5, 0.8), "Hips": (0.6, 0.7)}
RISE.update({"Tail%d" % k: (0.62 + 0.08 * k, 0.75) for k in range(1, 10)})


def rising(t):
    """Asleep turned into the take-off's opening stance, bone by bone; the wings crack open once the shoulders are up."""
    a, b = asleep(min(t, W.TAU)), W.c_takeoff(0.0)
    P = W.Pose()
    s = t - TIMES["Rise"]
    for n in set(a.turn) | set(b.turn):
        if n in W.WING:
            at, dur = (0.85, 0.5) if n.endswith("Wing1") else (0.95, 0.5)
        else:
            at, dur = RISE.get(n, (0.5, 0.8))
        k = seg(s, at, at + dur)
        u, v = a.turn.get(n, [0.0] * 3), b.turn.get(n, [0.0] * 3)
        P.turn[n] = [lerp(u[i], v[i], k) for i in range(3)]
    k = seg(s, *(RISE["Root"][0], sum(RISE["Root"])))
    P.root = lerp(a.root, b.root, k)
    P.root += (0, 0, -0.008 * math.sin(math.pi * seg(s, 0.15, 0.6)))  # he settles his weight before he pushes
    return P


NECK = (("Neck1", 0.16), ("Neck2", 0.24), ("Neck3", 0.26), ("Neck4", 0.24), ("Head", 0.10))


def aim(P, t):
    """From the waking to the landing the head keeps the players: it rears high over the body, and stays on them while the body
    swings round under it. The neck's yaw is written, not added: it runs from the sleeping curl to the full look and home."""
    T = TIMES
    high = seg(t, T["Rise"] + 0.05, T["Rise"] + 0.95) * (1 - seg(t, T["Leap"] - 0.12, T["Leap"] + 0.22))
    over = math.sin(math.pi * seg(t, T["Rise"] + 0.55, T["Rise"] + 1.25))  # past its place, and back
    for n, x in (("Neck1", -31), ("Neck2", -20), ("Neck3", 3), ("Neck4", 4), ("Head", 2)):
        P.add(n, (x * high + (-5 if x < 0 else 3) * over, 0, 0))
    curl = 49.0  # degrees of neck yaw asleep() sums to
    look = curl + (78.0 - curl) * seg(t, T["Rise"], T["Rise"] + 0.8)
    home = 1 - seg(t, T["Leap"] + 0.42, T["Leap"] + 1.36)
    for n, share in NECK:
        P.turn.setdefault(n, [0.0, 0.0, 0.0])[2] = look * share * home
    return P


def roar(t):
    """Neck drawn back and chest loaded, then the whole front thrown at them: jaw wide, wings half open, tail stiff behind."""
    P = W.Pose()
    r, s = TIMES["Roar"], TIMES["Shut"]
    W.idle_pose(P, 0.0)
    P.feet = {}
    back = kv(t, [(r - 0.55, 0), (r - 0.12, 1, "io"), (r + 0.10, 0, "i"), (s, 0)])
    out = kv(t, [(r - 0.10, 0), (r + 0.16, 1, "o"), (s - 0.35, 0.86), (s + 0.40, 0, "io")])
    climb = out * seg(t, r + 0.25, s - 0.35)  # the roar rises: the neck lifts through it and the head sweeps across them
    shake = out * (math.sin(W.TAU * 7.0 * (t - r)) + 0.6 * math.sin(W.TAU * 11.3 * (t - r)))
    P.root += (0, 0, -0.022 * back - 0.012 * out)
    P.add("Root", (-3 * back + 3 * out, 0, 0))
    P.add("Spine2", (-3 * back + 3 * out, 0, 0)); P.add("Spine3", (-4 * back + 4 * out, 0, 0))
    P.add("Neck1", (-30 * back - 20 * out, 0, 0)); P.add("Neck2", (-16 * back - 12 * out, 0, 0))
    P.add("Neck3", (10 * back - 6 * out, 0, 0)); P.add("Neck4", (18 * back + 4 * out, 0, 0))
    P.add("Head", (18 * back + 4 * out + 0.9 * shake, 0, 0.7 * shake))
    P.add("Neck1", (-7 * climb, 0, 0)); P.add("Neck2", (-6 * climb, 0, 0)); P.add("Head", (3 * climb, 0, 0))
    sweep = out * math.sin(W.TAU * (t - r) / 1.9)
    P.add("Neck2", (0, 0, 4 * sweep)); P.add("Neck4", (0.5 * shake, 0, 7 * sweep))
    P.add("Jaw", (4 * back + 31 * out + 1.2 * shake * (out > 0.5), 0, 0))
    W.wings(P, 10 * back + 6 * out + 1.2 * shake, spread=-10 * back - 22 * out, elbow=-6 * back - 14 * out, tip=5 * out, droop=-13 * out, tipz=-6 * out)
    # wings() adds on the rest wing (25 deg up); idle_pose has already set it once
    for side, g in (("L", 1), ("R", -1)):
        P.add(side + "_Wing1", (0, -g * 25, 0))
    W.tail(P, wave=lambda k: (0.8 * back - 1.0 * out, 0, 1.4 * out * math.sin(W.TAU * (t - r) / 1.9 - 0.45 * k)))
    W.plant(P)
    return P


def ground(P, yaw, w):
    """All four paws on their stance spots, turned with him; w: 0..1."""
    about = W.rot(2, yaw)
    for p in W.PAWS:
        P.feet[p] = (W.HEAD["Root"] + about @ (W.STANCE[p] - W.HEAD["Root"]), w)


def tail_down(P, t):
    """The tail comes in held up behind him and is laid down after the feet, instead of meeting the floor all at once."""
    k = seg(t, TIMES["Land"] - 0.35, TIMES["Land"]) * (1 - seg(t, TIMES["Land"] + 0.1, TIMES["Land"] + 0.75))
    P.add("Tail1", (16 * k, 0, 0)); P.add("Tail2", (8 * k, 0, 0)); P.add("Tail4", (-4 * k, 0, 0))
    return P


def c_arrival(t):
    return tail_down(_arrival(t), t)


def _arrival(t):
    T = TIMES
    if t < T["Leap"]:
        P = asleep(t) if t < T["Rise"] else rising(t)
        if t >= T["Rise"]:
            aim(P, t)
        ground(P, SIDE, 1.0)
        P.add("Root", (0, 0, SIDE))
        return P
    if t < T["Land"]:
        up = t - T["Leap"]
        P = W.c_takeoff(min(up, 1.3)) if up <= 1.3 else W.c_hover(up - 1.3 + W.TAKEOFF_BEAT)
        yaw = SIDE * (1 - seg(up, 0.42, 1.36))
        for p, (_, w) in list(P.feet.items()):
            P.feet[p] = (W.HEAD["Root"] + W.rot(2, SIDE) @ (W.STANCE[p] - W.HEAD["Root"]), w)
        aim(P, t)
        P.add("Root", (0, 0, yaw))
        air = max(0.0, min(1.0, (up - 0.50) / (T["Land"] - T["Leap"] - 0.50)))
        P.root += (0, 0, LEAP * 4 * air * (1 - air))
        k = seg(up, 1.12, T["Land"] - T["Leap"])
        if k > 0:
            L = W.c_land(0.0)
            L.feet = {}
            keep = dict(P.feet)
            P = mix(P, L, k)
            P.feet = keep
        return P
    P = W.c_land(min(t - T["Land"], 1.6))
    k = seg(t, T["Roar"] - 0.8, T["Roar"] - 0.15)
    if k > 0:
        P = mix(P, roar(t), k)
    return P


SPEC = W.spec(c_arrival, TIMES["Length"], False, "Action4", (TIMES["Land"],))


# ---- joints only the new body has (SKARN_LANDING.md): turns about the joint's own X, degrees
def lids(t):
    """How far the good eye is open, 0..1, with one blink as he settles on them."""
    T = TIMES
    o = kv(t, [(T["Lid"], 0), (T["Lid"] + 0.32, 0.55, "io"), (T["Lid"] + 0.55, 0.5), (T["Look"], 1, "io")])
    return o * (1 - math.exp(-((t - (T["Land"] + 0.42)) / 0.06) ** 2))


def extra(t):
    T = TIMES
    shut, look = 1 - lids(t), seg(t, T["Look"], T["Look"] + 0.16)
    tongue = kv(t, [(T["Roar"], 0), (T["Roar"] + 0.2, 1, "o"), (T["Shut"] - 0.2, 0.9), (T["Shut"] + 0.1, 0)])
    out = {}
    for s in "LR":
        out[s + "_LidUpper"], out[s + "_LidLower"] = -LID[0] * shut, LID[1] * shut
        out[s + "_Eye"] = 6 * look * (1 - seg(t, T["Rise"], T["Rise"] + 0.6))
    out["Tongue1"], out["Tongue2"] = 6 * tongue, 3 * tongue
    return out


LID = (30.0, 18.0)  # degrees from open to shut, upper and lower (Boss rigs, measured)
PARENT = {"L_LidUpper": "Head", "L_LidLower": "Head", "L_Eye": "Head", "R_LidUpper": "Head", "R_LidLower": "Head", "R_Eye": "Head",
          "Tongue1": "Jaw", "Tongue2": "Tongue1"}


def bake():
    frames = W.bake(SPEC)
    stats, problems = W.check("Arrival", SPEC, frames)
    return frames, stats, problems


def write(frames):
    OUT.mkdir(parents=True, exist_ok=True)
    W.OUT, X.OUT = OUT, OUT
    W.write("Arrival", SPEC, frames)
    p = OUT / "Arrival.json"
    d = json.loads(p.read_text())
    for f in d["frames"]:
        for b, a in extra(f["t"]).items():
            h = math.radians(a) / 2
            f["q"][b] = [round(math.cos(h), 6), round(math.sin(h), 6), 0.0, 0.0]
    d["bones"] += list(PARENT)
    p.write_text(json.dumps(d))
    tree = X.tree

    def with_new(moving, lead):  # rest.json knows the old 46 joints; the new ones hang under the skull and the jaw
        kids = tree([b for b in moving if b not in PARENT], lead)
        for b, par in PARENT.items():
            kids.setdefault(par, []).append(b)
        return kids

    X.tree = with_new
    lead = json.loads((W.HERE / "data" / "layout.json").read_text())["lead"]
    return X.export(p, lead)


if __name__ == "__main__":
    frames, stats, problems = bake()
    name, entry = write(frames)
    keys = ("jaw_open_deg", "paw_miss_studs", "paw_slide_studs", "head_clear_studs", "tail_floor_studs", "wing_floor_studs")
    print(name, json.dumps(entry)); print({k: v for k, v in stats.items() if k in keys or k.startswith("pop")})
    print("\n".join("FIX " + p for p in problems) or "OK no problems")
    raise SystemExit(1 if problems else 0)

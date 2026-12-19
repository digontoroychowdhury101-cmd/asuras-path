"""Seventh Clapper clips on the shared R15 template rig, through the weapon-family machinery (tools/animation/families).

python tools/animation/signature/clapper_clips.py   -> assets/animations/signature/SeventhClapper_<Key>.rbxmx, manifest.json,
                                                       outputs/signature-weapons-2026-12/clips/<clip>-strip.png

The maul swings like a bell's own clapper (docs/design/SIGNATURE_WEAPONS.md 2b): almost all its weight is in the head, so
every strike is a pendulum. The head is wound back and hangs a beat at the top of its arc (anticipation), the body
leads and the head arrives late, the head drags the body past the line after contact (follow-through) and the
overhead drops land and stay down before a visible heave. Feet take one firm step and then stay planted. That sets it
apart from the Iron Ox's maul (short hooks and shield rams) and the Odachi family (quick cuts from the hips).
Timing is the unreleased SeventhClapper entry in the built WeaponSchema (families/timing.luau). The out-of-combat
carry is the solver's pose (clapper_carry.py, SeventhClapper-carry.json). Beyond families.validate, every frame
checks the whole weapon (each part as a cylinder, the 2.4-stud bell included) against the straw hat and the body.
"""
import hashlib
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / "tools/animation/families"))
sys.path.insert(0, str(HERE))
import families as F  # noqa: E402
import clapper_carry as C  # noqa: E402
import jianlib as J  # noqa: E402
import rig  # noqa: E402
from rig import unit  # noqa: E402

OUT = ROOT / "assets/animations/signature"
STRIPS = ROOT / "outputs/signature-weapons-2026-12/clips"
CARRY_MODE = "upright"  # creator 19 Dec: "Fix the carry pose"; the drag behind the heel is retired
AX = C.AXIS_Y
# hand-local points along the haft: pommel end, lead-hand reach, the clapper's far end (pivot z 3.3, 1.35, -4.45)
POINTS = [(0, AX, 0.95), (0, AX, -1.0), (0, AX, -6.8)]
PARTS = C.weapon_parts()
LOCAL_PTS = np.vstack([C.cylinder_points(c, r, h, rings=5, around=12) for _, c, r, h in PARTS]) + [0, AX, -C.GRIP_Z]


def at(yaw, r, h, cx=0.1):
    v = F.yawed(yaw)
    return (cx + v[0] * r, h, v[2] * r)


def aim(f, yaw, pitch):
    d, e = f.aim(F.yawed(yaw, pitch), (math.cos(math.radians(yaw)), 0.0, math.sin(math.radians(yaw))))
    return {"dir": d, "edge": e}


def lean(yaw, drive=1.0, crouch=0.0, fwd=0.0):
    out = F.body(yaw, drive)
    out["pel"] = (0.05, -0.32 - crouch, fwd)
    return out


def pendulum(f, m, rise=0.0, drive=1.25, low=-0.55, step=0.9, back=-125.0, follow=80.0, fall=None, counter=0.0):
    """A sweep that hangs at the back of its arc, falls through a low contact and drags the body past the line.
    rise > 0 climbs through contact (the running upswing), < 0 falls. The order is the weight: hips and chest load first
    while the hands still trail, the hands follow, the bell's head leaves last and slowest and only tops out just before it
    falls; it accelerates into the hit, then carries the pelvis half a step over the planted foot before it settles.
    fall: seconds from the top to contact (else a share of the startup); counter: degrees the chest leans forward, away from
    the wound-back head, with the hips a little forward too (the body balancing the weight behind it)."""
    s, a, total, rec = m["startup"], m["active"], m["total"], m["recovery"]
    half = min(m["arc"] * 0.5, 75.0)
    top = s - fall if fall else s * (0.86 - 0.08 * rise)  # the upswing needs a longer fall to turn upward cleanly

    def counterlean(d, k):
        if counter:
            c = d["chest"]
            d["chest"] = (c[0] + counter * k, c[1], c[2])
            d["pel"] = (d["pel"][0], d["pel"][1], d["pel"][2] - 0.12 * k)
        return d
    if fall:  # the lights' longer window: the body is fully loaded by mid-windup while the hands and head are still coming
        wind = [(top * 0.25, counterlean(dict(grip=at(back * 0.28, 0.58, low + 0.12), **aim(f, back * 0.1, -6), **lean(back * 0.75, drive, 0.1, 0.06)), 0.6), "inout"),
                (top * 0.5, counterlean(dict(grip=at(back * 0.45, 0.57, low + 0.22), **aim(f, back * 0.2, -4), **lean(back * 1.0, drive, 0.1, 0.08)), 1.0), "inout"),
                (top * 0.78, counterlean(dict(grip=at(back * 0.66, 0.56, low + 0.36), **aim(f, back * 0.45, 6 - rise * 6), **lean(back * 0.9, drive, 0.09, 0.08)), 1.0), "inout")]
    else:
        wind = None
    keys = [(0, F.pose(f), "linear"),
            # the body loads: hips and chest wound toward the back, the hands barely moved, the head still low by the feet
            (top * 0.35, counterlean(dict(grip=at(back * 0.4, 0.58, low + 0.16), **aim(f, back * 0.15, -6), **lean(back * 0.6, drive, 0.1, 0.06)), 0.6), "inout"),
            # the hands follow; the head trails them, still below the haft
            (top * 0.7, counterlean(dict(grip=at(back * 0.62, 0.56, low + 0.34), **aim(f, back * 0.5, 8 - rise * 6), **lean(back * 0.95, drive, 0.08, 0.1)), 1.0), "inout"),
            # the head tops out last, slowing into the top, while the hips have already started back toward the line
            (top, counterlean(dict(grip=at(back * 0.84, 0.55, low + 0.5), **aim(f, back - 6, 30 - rise * 10), **lean(back * 0.7, drive, 0.1, 0.08)), 0.7), "out"),
            (s, dict(grip=at(-half, 0.62, low + 0.1), **aim(f, -half, -4 - rise * 20), **lean(-half, drive, 0.14, -0.05)), "in"),  # falling, fastest at the line
            (s + a * 0.5, dict(grip=at(0, 0.66, low), rf=(0.48, -step, 0, -12, 0), **aim(f, 0, -6 + rise * 12), **lean(0, drive, 0.2, -0.2)), "linear"),
            (s + a, dict(grip=at(half, 0.62, low + 0.1 + rise * 0.3), **aim(f, half, 2 + rise * 30), **lean(half, drive, 0.22, -0.26)), "linear"),
            # follow-through: the head keeps going, pulls the chest round past the strike line and the pelvis half a step on
            (s + a + rec * 0.32, dict(grip=at(half + follow * 0.6, 0.5, low + 0.4 + rise * 0.4), **aim(f, half + follow, 28 + rise * 30),
                                      **lean(half + follow * 0.7, drive * 1.1, 0.28, -0.26 - 0.06 * (step >= 0.9))), "out"),
            (s + a + rec * 0.62, dict(grip=at(half + follow * 0.4, 0.5, low + 0.25), **aim(f, half + follow * 0.6, 10), **lean(half * 0.8, drive, 0.12, -0.2)), "inout"),
            (total, F.pose(f), "inout")]
    if wind:
        keys = keys[:1] + wind + keys[3:]
    return keys


def drop(f, m, step=1.05, crouch=0.42, load_at=0.22, up_at=0.55):
    """Raise the bell high in front, hold it there a beat, drop it, leave it on the ground, then heave it back up. The bell is
    lifted before the body rather than over the head: a two-handed swing over a 1.5-stud straw brim cannot clear it.
    The body sinks first (the legs take the load) while the bell is still low, the lift decelerates into the top and the
    head then hangs near-still until it falls."""
    s, a, total, rec = m["startup"], m["active"], m["total"], m["recovery"]
    load = dict(grip=(0.1, -0.75, -0.7), **aim(f, 8, -2), pelR=(0, 2, 0), chest=(14, -9, 0), pel=(0.04, -0.52, 0.04))
    up = dict(grip=(0.15, 0.1, -0.9), relb=(1, -0.6, 0.5), lelb=(-1, -0.6, 0.5), **aim(f, 14, 64), pelR=(0, -6, 0), chest=(-10, -8, 0), pel=(0.04, -0.26, 0.14))
    held = dict(up, grip=(0.15, 0.14, -0.88), **aim(f, 14, 67), chest=(-12, -8, 0))
    land = dict(grip=(0.05, -0.95, -1.2), relb=(1, -1, 0.2), lelb=(-1, -1, 0.2), **aim(f, 4, -11), pelR=(0, -4, 0), chest=(22, -6, 0),
                pel=(0.06, -0.32 - crouch, -0.25), rf=(0.46, -step, 0, -8, 0))
    keys = [(0, F.pose(f), "linear"),
            (s * load_at, load, "inout"),  # the legs take the weight before the bell moves much
            (s * up_at, up, "out"),  # the lift slows into the top
            (s * 0.88, held, "inout"),  # the held beat
            (s + a * 0.5, land, "in"),  # gravity: slow out of the hold, fastest at the ground
            # the ground answers: the bell kicks back up a hand's breadth and the chest lifts, then it settles and stays down
            (s + a + rec * 0.07, dict(land, grip=(0.05, -0.74, -1.15), **aim(f, 4, 0), chest=(15, -6, 0)), "out"),
            (s + a + rec * 0.22, dict(land, chest=(24, -6, 0)), "settle"),  # stays down
            (s + a + rec * 0.55, dict(grip=(0.1, -0.75, -0.9), **aim(f, 6, -6), chest=(10, -8, 0), pel=(0.05, -0.5, -0.1)), "inout"),  # the heave
            (total, F.pose(f), "inout")]
    return keys


def unrung(f, m):
    """The weapon art: the widest pendulum, wound almost behind the back and dragged round past the far shoulder."""
    return pendulum(f, m, drive=1.4, back=-140.0, follow=100.0, step=0.85)


def family():
    carry = json.loads((ROOT / "outputs/signature-weapons-2026-12/SeventhClapper-carry.json").read_text())[CARRY_MODE]
    return F.Family(
        "SeventhClapper", POINTS, hold=0.7,
        ready={"grip": (0.1, -0.65, -0.55), "dir": F.yawed(8, -9), "edge": (0, 1, 0.3), "relb": (1, -1, 0.4), "lelb": (-1, -1, 0.3),
               "pelR": (0, 8, 0), "chest": (6, -10, 0), "pel": (0.04, -0.4, 0.06)},
        guard={"grip": (0.2, 0.0, -0.8), "dir": F.yawed(-14, 44), "edge": (0, 0.6, -1)},
        carry={"grip": tuple(carry["grip_root_space"]), "dir": tuple(carry["direction_root_space"]), "edge": (0, 1, 0),
               "relb": tuple(carry.get("right_elbow_pole", C.POLES[0])), "hold": 0.0, "lh": (-1.0, -1.0, -0.05), "lfing": (0, -1, 0), "lpalm": (1, 0, 0)},
        notes="Bell-maul: right fist at the pommel end, left hand slides up the haft; every strike is a pendulum with a hang, a late head and a drag past the line.",
        strikes=[("Light1", lambda f, m: (pendulum(f, m, fall=0.07, counter=8.0), True, "Pendulum Strike: wound back, hangs, falls low through the line, drags the chest round.")),
                 ("Light2", lambda f, m: (pendulum(f, m, rise=0.25, back=-110.0, step=0.75, fall=0.07, counter=8.0), True, "Counterswing: the return arc, rising a little through the line.")),
                 ("Light3", lambda f, m: (drop(f, m, step=0.95, crouch=0.36, load_at=0.18, up_at=0.66), True, "Dead Weight: over the shoulder and down; it stays down.")),
                 ("Heavy", lambda f, m: (drop(f, m), True, "Seventh Silence: raised, held a beat, dropped; lands and stays down before the heave.")),
                 ("Running", lambda f, m: (pendulum(f, m, rise=0.7, low=-0.75, step=1.3, back=-140.0, follow=60.0), True, "Tongue of the Bell: underhand upswing off the run.")),
                 ("WeaponArt", lambda f, m: (unrung(f, m), False, "Unrung Hour: a full wrap of the pendulum round the body, coming down as a drop."))])


def clips(f, T):
    out = []
    for c in F.stock_clips(f):
        if c.name.endswith("_Equip"):
            # draw from the upright carry: the bell tips forward off the plumb and falls, the fist sinking under its weight
            carry = F.pose(f, **F.SQUARE)
            carry.update(f.carry)
            keys = [(0, carry, "linear"),
                    (0.16, dict(grip=(1.25, 0.05, -1.1), **aim(f, 100, 55)), "in"),  # forward of the shoulder, clear of the brim (agy: haft cut the shoulder)
                    (0.38, dict(grip=(0.95, -0.25, -1.05), hold=0.2, **aim(f, 95, 34)), "out"),
                    (0.55, dict(grip=(0.5, -0.35, -0.95), hold=0.5, **aim(f, 90, 22)), "inout"),  # the head held off the ground, in front of the hip
                    (0.75, F.pose(f), "settle")]
            c = F.FamilyClip(f, c.name, 0.75, keys, priority="Action", slot=c.slot, notes="Draw from the upright carry: the bell tips forward and falls into the ready stance.")
        elif c.name.endswith("_Move"):
            # the bell's weight on the walk (follow-through): the fist sags a beat after each plant and settles in ~0.4 s (agy: frozen, floaty carry)
            carry = F.pose(f, **F.SQUARE)
            carry.update(f.carry)
            g = carry["grip"]
            dip = lambda dy, dz: {"grip": (g[0], g[1] + dy, g[2] + dz)}
            keys = [(0, carry, "inout"), (0.22, dip(-0.09, 0.02), "inout"), (0.4, dip(0.02, 0.0), "inout"), (0.62, dip(-0.09, -0.02), "inout")]
            c = F.FamilyClip(f, c.name, 0.8, keys, loop=True, priority="Movement", mask=J.ARMS, slot=c.slot, notes="Upright carry over the walk: the bell sags after each step.")
        out.append(c)
    return [fit(c) for c in out + F.attacks(f, T)]


def pose_cost(clip, c):
    """Problems of one static pose: arm reach, and the whole weapon against hat, head, torso, legs and ground."""
    local, world, diag = clip.solve(c)
    M = world["RightHand"]
    pts = (M[:3, :3] @ LOCAL_PTS.T).T + M[:3, 3]
    gaps = (C.hat_clearance(world["Head"], pts, C.HAT["r"]) - 0.12, C.obb_clearance(world, "Head", pts) - 0.08,
            min(C.obb_clearance(world, p, pts) for p in ("LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg")),
            float(pts[:, 1].min() - rig.GROUND) - 0.06)
    return 4 * (diag["right_excess"] + diag["left_excess"] + diag["right_pull"]) + sum(max(0.0, -g) for g in gaps)


def fit(clip, span=0.45, step=0.15):
    """Nudge each inner key's grip to the nearest spot where the pose is clean (the keyed intent kept, the fist moved
    as little as it must). The ends are the ready pose and stay."""
    offs = sorted((np.array([x, y, z]) for x in np.arange(-span, span + 1e-6, step) for y in np.arange(-span, span + 1e-6, step)
                   for z in np.arange(-span, span + 1e-6, step)), key=lambda o: float(np.linalg.norm(o)))
    for i, (t, ctl, ease) in enumerate(clip.keys):
        if "grip" not in ctl or (i in (0, len(clip.keys) - 1) and not clip.loop):
            continue
        c = clip.controls(t)
        base = np.asarray(ctl["grip"], float)
        best = (pose_cost(clip, c), base)
        if best[0] <= 1e-6:
            continue
        for o in offs[1:]:
            c["grip"] = tuple(base + o)
            cost = pose_cost(clip, c)
            if cost < best[0] - 1e-6:
                best = (cost, base + o)
                if cost <= 1e-6:
                    break
        ctl["grip"] = tuple(np.round(best[1], 3))
    return clip


def weapon_check(baked):
    """Smallest clearance per frame of the whole weapon to the straw hat and to the body (the haft may rest on the torso)."""
    worst = {"hat": 9.0, "head": 9.0, "lower_body": 9.0, "below_ground": 9.0}
    for t, local, world, diag, c in baked:
        M = world["RightHand"]
        pts = (M[:3, :3] @ LOCAL_PTS.T).T + M[:3, 3]
        worst["hat"] = min(worst["hat"], C.hat_clearance(world["Head"], pts, C.HAT["r"]))
        worst["head"] = min(worst["head"], C.obb_clearance(world, "Head", pts))
        worst["lower_body"] = min(worst["lower_body"], min(C.obb_clearance(world, p, pts) for p in ("LowerTorso", "LeftUpperLeg", "RightUpperLeg")))
        worst["below_ground"] = min(worst["below_ground"], float(pts[:, 1].min() - rig.GROUND))
    problems = [k for k, lim in (("hat", 0.03), ("head", 0.03), ("lower_body", -0.05), ("below_ground", -0.05)) if worst[k] < lim]
    return {k: round(v, 3) for k, v in worst.items()}, ["weapon %s %.2f" % (k, worst[k]) for k in problems]


def strip(clip, baked, path, n=8, W=300, H=420, zoom=26, label=None):
    """n frames from the right side (boxes and the weapon's cylinders), contact frames marked."""
    img = Image.new("RGB", (W * n, H + 24), (24, 24, 28))
    dr = ImageDraw.Draw(img)
    idx = [round(i * (len(baked) - 1) / (n - 1)) for i in range(n)]
    if clip.contacts:  # the contact frame replaces its nearest sample
        hit = min(range(len(baked)), key=lambda i: abs(baked[i][0] - clip.contacts[0]))
        idx[min(range(1, n - 1), key=lambda k: abs(idx[k] - hit))] = hit
    for k, i in enumerate(idx):
        t, local, world, diag, c = baked[i]
        eye = np.array([12.0, 0.4, -1.5])
        fwd = unit(np.array([0, 0.4, -1.5]) - eye)
        x = unit(np.cross(fwd, [0, 1, 0]))
        y = np.cross(x, fwd)
        proj = lambda p: (W * k + W / 2 + float((p - eye) @ x) * zoom, H * 0.6 - float((p - eye) @ y) * zoom)
        depth = lambda p: float((p - eye) @ fwd)
        polys = []
        for part in rig.ORDER[1:]:
            cs = np.array(rig.obb_points(world, part))
            for face in ((0, 1, 3, 2), (4, 5, 7, 6), (0, 1, 5, 4), (2, 3, 7, 6), (0, 2, 6, 4), (1, 3, 7, 5)):
                polys.append((np.mean([depth(cs[j]) for j in face]), [proj(cs[j]) for j in face], (125, 122, 116)))
        M = world["RightHand"]
        for p in (M[:3, :3] @ LOCAL_PTS.T).T + M[:3, 3]:
            q = proj(p)
            polys.append((depth(p), [(q[0] - 2, q[1] - 2), (q[0] + 2, q[1] - 2), (q[0] + 2, q[1] + 2), (q[0] - 2, q[1] + 2)], (200, 128, 52)))
        for _, poly, col in sorted(polys, key=lambda v: -v[0]):
            dr.polygon(poly, fill=col, outline=(32, 32, 32))
        g = proj(np.array([0, rig.GROUND, 0]))[1]
        dr.line([(W * k, g), (W * k + W, g)], fill=(90, 90, 90))
        hit = clip.active is not None and clip.active[0] <= t <= clip.active[0] + clip.active[1]
        dr.text((W * k + 8, H + 4), "%.2fs%s" % (t, "  ACTIVE" if hit else ""), fill=(240, 180, 90) if hit else (220, 215, 200))
    dr.text((8, 6), label or clip.name, fill=(235, 225, 205))
    img.save(path)


def main():
    import export as zx  # general_zhao/export.py: content_hash
    T = F.timing()
    f = family()
    OUT.mkdir(parents=True, exist_ok=True)
    STRIPS.mkdir(parents=True, exist_ok=True)
    manifest = {"note": "Unreleased (not granted). Clips of the Seventh Clapper; upload only on a creator yes.", "clips": {}}
    failed = 0
    for clip in clips(f, T):
        baked = clip.bake()
        stats, problems = F.validate(f, clip, baked)
        wstats, wproblems = weapon_check(baked)
        if clip.mask is not None and "LeftHand" not in clip.mask:
            wproblems = []  # upper-body-only clips leave the arms on the idle: no weapon of their own to check
        problems = problems + wproblems
        path = OUT / (clip.name + ".rbxmx")
        keys = J.write_rbxmx(clip, baked, path)
        strip(clip, baked, STRIPS / (clip.name + "-strip.png"))
        manifest["clips"][clip.name] = {"slot": clip.slot, "length": round(clip.length, 4), "loop": clip.loop, "priority": clip.priority,
                                        "keyframes": keys, "notes": clip.notes, "contacts": [round(v, 4) for v in clip.contacts],
                                        "problems": problems, "weapon": wstats,
                                        "validation": {k: v for k, v in stats.items() if k != "strike"},
                                        "content_hash": zx.content_hash(path), "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}
        failed += 1 if problems else 0
        print("%s %-30s %5.3fs keys %3d %s" % ("FIX" if problems else "OK ", clip.name, clip.length, keys, "; ".join(problems)[:170]))
    (OUT / "manifest.json").write_text(json.dumps(manifest, indent=1), encoding="utf-8")
    print("%d of %d with problems" % (failed, len(manifest["clips"])))


if __name__ == "__main__":
    main()

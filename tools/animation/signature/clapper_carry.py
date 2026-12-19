"""Seventh Clapper carry pose, solved offline on the shared R15 template rig (tools/animation/general_zhao/rig.py).

python tools/animation/signature/clapper_carry.py      -> outputs/signature-weapons-2026-12/SeventhClapper-carry.{json,png}

The clapper is dragged: the right fist holds the grip (the rbxmx Grip, pivot z = +2.35) low at the right hip, arm near
straight, and the bell rests on the ground behind the right heel, so the ground, not the wrist, takes the head's weight.
Shoulder carries were searched first and none passes: a haft on the shoulder must lie near level to pass under the brim,
which puts the right fist at shoulder height, and then the forearm and fist go through the head or the brim (16 Dec).
The weapon is the committed assets/models/AsuraWeapon_SeventhClapper.rbxmx (parts as cylinders along the pivot Z axis),
welded RightHand * CFrame.new(0, -0.158, -2.35) (the jian's hand axis; reach along hand -Z). The straw hat is a cone
measured from the 16 Dec in-game stills (brim radius about 1.5, rim at head centre + 0.05, apex + 0.85); the pose must
also clear a 1.75 brim. Asserts every check, then draws front, right side and gameplay-camera views.
"""
import json
import math
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/animation/general_zhao"))
import rig  # noqa: E402
from rig import unit  # noqa: E402

GRIP_Z, AXIS_Y, HAFT_R, FIST = 2.35, -0.158, 0.16, 1.0
HAT = {"r": 1.5, "r_big": 1.75, "rim": 0.05, "apex": 0.85, "shell": 0.1}
OUT = ROOT / "outputs/signature-weapons-2026-12"
POLES = ((0.9, -1.0, 0.3), (1.0, -0.3, 0.2), (0.4, -1.0, 0.0))  # right elbow out-and-down, out, down


def weapon_parts():
    text = (ROOT / "assets/models/AsuraWeapon_SeventhClapper.rbxmx").read_text(encoding="utf-8")
    parts = []
    for name, x, y, z, sx, sy, sz in re.findall(
            r'<string name="Name">(SM_\w+)</string>.*?name="CFrame"><X>([^<]+)</X><Y>([^<]+)</Y><Z>([^<]+)</Z>.*?'
            r'<Vector3 name="size"><X>([^<]+)</X><Y>([^<]+)</Y><Z>([^<]+)</Z>', text, re.S):
        parts.append((name.split("_")[-1], np.array([float(x), float(y), float(z)]),
                      max(float(sx), float(sy)) / 2, float(sz) / 2))  # every part runs along pivot Z (turned 180 about Y)
    assert len(parts) == 7, parts
    return parts


def cylinder_points(centre, radius, half, rings=7, around=20):
    pts = [centre + [0, 0, s] for s in np.linspace(-half, half, rings)]
    for s in np.linspace(-half, half, rings):
        for k in range(around):
            a = 2 * math.pi * k / around
            pts.append(centre + [radius * math.cos(a), radius * math.sin(a), s])
    return np.array(pts)


def obb_clearance(world, part, pts):
    inv = np.linalg.inv(world[part])
    q = (inv[:3, :3] @ pts.T).T + inv[:3, 3]
    d = np.abs(q) - np.asarray(rig.SIZES[part]) / 2
    return float(np.min(np.linalg.norm(np.maximum(d, 0), axis=1) + np.minimum(d.max(axis=1), 0)))


def hat_clearance(head, pts, r):
    """Signed distance from points to a cone shell over the head (negative = inside the straw)."""
    c = head[:3, 3]
    poly = [(0, HAT["apex"]), (r, HAT["rim"]), (r, HAT["rim"] - HAT["shell"]), (0, HAT["apex"] - HAT["shell"])]
    rr, yy = np.hypot(pts[:, 0] - c[0], pts[:, 2] - c[2]), pts[:, 1] - c[1]
    dist, inside = np.full(len(pts), 1e9), np.zeros(len(pts), bool)
    for (x0, y0), (x1, y1) in zip(poly, poly[1:] + poly[:1]):
        ex, ey = x1 - x0, y1 - y0
        t = np.clip(((rr - x0) * ex + (yy - y0) * ey) / (ex * ex + ey * ey), 0, 1)
        dist = np.minimum(dist, np.hypot(rr - x0 - ex * t, yy - y0 - ey * t))
        if y0 != y1:
            inside ^= ((y0 > yy) != (y1 > yy)) & (rr < x0 + (yy - y0) * ex / ey)
    return float(np.min(np.where(inside, -dist, dist)))


def reach_margin(upper, end, R, hand):
    """Studs of slack between the shoulder joint and the wrist the hand frame needs (negative = out of reach)."""
    _, a0l, a1l, _ = rig.JOINTS[rig.ORDER[rig.ORDER.index(upper) + 1]]
    _, a0e, a1e, _ = rig.JOINTS[end]
    l1 = np.linalg.norm(np.asarray(a0l, float) - np.asarray(rig.JOINTS[upper][2], float))
    l2 = np.linalg.norm(np.asarray(a0e, float) - np.asarray(a1l, float))
    wrist = hand + R @ np.asarray(a1e, float)
    return float(l1 + l2 - np.linalg.norm(wrist - rig.joint_world(rig.fk({}), upper)))


def box_points(world, part, n=5):
    h = np.asarray(rig.SIZES[part]) / 2
    g = np.array([[x, y, z] for x in np.linspace(-h[0], h[0], n) for y in np.linspace(-h[1], h[1], n)
                  for z in np.linspace(-h[2], h[2], n)])
    return (world[part][:3, :3] @ g.T).T + world[part][:3, 3]


def solve(G, support, pole=(0.9, -1.0, 0.3)):
    d = unit(np.asarray(support) - G)
    R, _ = rig.hand_frame(G, d, 0)
    hand = G - R @ np.array([0, AXIS_Y, 0])
    local = {}
    world = rig.fk(local)
    rig.solve_limb(world, local, "RightUpperArm", "RightLowerArm", "RightHand", R, hand, pole, -1)
    right = reach_margin("RightUpperArm", "RightHand", R, hand)
    left = reach_margin("LeftUpperArm", "LeftHand", R, hand)  # the left hand can take the same Grip (the draw)
    # a full two-handed carry needs the left fist a fist depth (FIST, the R15 hand) up the haft: reported, not required
    left_up = reach_margin("LeftUpperArm", "LeftHand", R, hand + d * FIST)
    pivot = rig.frame(R, hand) @ rig.T((0, AXIS_Y, -GRIP_Z))
    return d, R, hand, local, world, right, (left, left_up), pivot


def checks(G, support, pole=(0.9, -1.0, 0.3)):
    d, R, hand, local, world, right, (left, left_up), pivot = solve(G, support, pole)
    arm = np.vstack([box_points(world, p) for p in ("RightUpperArm", "RightLowerArm", "RightHand")])
    parts = weapon_parts()
    pts = {n: (pivot[:3, :3] @ cylinder_points(c, r, h).T).T + pivot[:3, 3] for n, c, r, h in parts}
    allp = np.vstack(list(pts.values()))
    head_parts = np.vstack([pts[n] for n in ("Bell", "Crown", "Runes", "Head", "Chain")])
    bell = pivot[:3, 3] + pivot[:3, :3] @ dict((n, c) for n, c, _, _ in parts)["Bell"]
    c = {
        "right_reach_margin": right, "left_reach_margin": left, "left_reach_one_fist_up (info)": left_up,
        "hat": hat_clearance(world["Head"], allp, HAT["r"]), "hat_1.75": hat_clearance(world["Head"], allp, HAT["r_big"]),
        "head": obb_clearance(world, "Head", allp), "upper_torso": obb_clearance(world, "UpperTorso", allp),
        "lower_torso": obb_clearance(world, "LowerTorso", allp),
        "legs": min(obb_clearance(world, p, allp) for p in ("RightUpperLeg", "RightLowerLeg", "RightFoot", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot")),
        "bell_above_ground": float(allp[:, 1].min() - rig.GROUND),
        "right_upper_arm": obb_clearance(world, "RightUpperArm", head_parts),
        "left_arm_hanging": min(obb_clearance(world, p, allp) for p in ("LeftUpperArm", "LeftLowerArm", "LeftHand")),
        "bell_centre": bell, "bell_angle_from_back_deg": math.degrees(math.atan2(bell[0] - support[0], bell[2])),
        "right_arm_head": obb_clearance(world, "Head", arm), "right_arm_hat": hat_clearance(world["Head"], arm, HAT["r"]),
        "elbow_in_torso": obb_clearance(world, "UpperTorso", np.array([rig.joint_world(world, "RightLowerArm")])),
    }
    return c, (d, R, hand, local, world, pivot, pts)


def ok(c):
    """The bell resting on the ground (0 to 0.15 above it) behind the body; nothing through the hat, head, body or legs."""
    return (0.0 <= c["bell_above_ground"] <= 0.15 and c["right_reach_margin"] >= 0.05 and c["hat"] >= 0.15 and c["hat_1.75"] >= 0.05
            and c["head"] >= 0.12 and c["upper_torso"] >= 0.05 and c["lower_torso"] >= 0.1 and c["legs"] >= 0.1
            and c["left_arm_hanging"] >= 0.05 and c["bell_centre"][2] >= 1.0 and c["elbow_in_torso"] >= 0.05
            and c["right_arm_head"] >= 0.03 and c["right_arm_hat"] >= 0.03)


def ok_upright(c):
    """Held upright at the right side, the bell high and outside the brim (creator 19 Dec: no drag); same body and hat rules."""
    return (c["bell_above_ground"] >= 0.5 and c["right_reach_margin"] >= 0.05 and c["hat"] >= 0.15 and c["hat_1.75"] >= 0.08
            and c["head"] >= 0.12 and c["upper_torso"] >= 0.05 and c["lower_torso"] >= 0.1 and c["legs"] >= 0.1
            and c["left_arm_hanging"] >= 0.05 and c["elbow_in_torso"] >= 0.05 and c["right_arm_head"] >= 0.03 and c["right_arm_hat"] >= 0.03
            and c["right_upper_arm"] >= 0.05)


def search_upright():
    """Fist at the right side about elbow height, haft near vertical with the bell up; nearest the body that clears the brim."""
    reach = abs(GRIP_Z) + 2.76
    best = None
    for gx in np.arange(1.4, 2.11, 0.1):
        for gy in np.arange(-0.5, 0.31, 0.2):
            for gz in np.arange(-0.9, 0.11, 0.2):
                for out in (0, 6, 12):
                    for back in (-8, 0, 8):
                        G = np.array([gx, gy, gz])
                        d = unit(np.array([math.tan(math.radians(out)), 1.0, math.tan(math.radians(back))]))
                        B = G + d * reach
                        for pole in POLES:
                            c, _ = checks(G, B, pole)
                            if not ok_upright(c):
                                continue
                            # close to the body and near plumb first, then room round the hat
                            score = -0.6 * (gx - 1.3) - 0.01 * (out + abs(back)) + 0.5 * min(c["hat_1.75"], 0.3) + 0.2 * min(c["upper_torso"], 0.3) - 0.2 * abs(gy + 0.1)
                            if best is None or score > best[0]:
                                best = (score, G, B, pole)
    assert best, "no upright pose passes"
    return best[1:]


def euler_xyz(R):
    y = math.asin(max(-1, min(1, R[0, 2])))
    return [round(math.degrees(a), 2) for a in (math.atan2(-R[1, 2], R[2, 2]), y, math.atan2(-R[0, 1], R[0, 0]))]


def search():
    """Grip low at the right hip; the bell's centre set so its lowest point touches the ground, out to the right of the heel."""
    reach = abs(GRIP_Z) + 2.76  # grip to bell centre along the haft
    best = None
    for gx in np.arange(1.0, 1.61, 0.05):
        for gy in np.arange(-1.2, -0.59, 0.05):
            for gz in np.arange(-0.6, 0.21, 0.1):
                for bx in np.arange(1.4, 2.61, 0.2):
                    G = np.array([gx, gy, gz])
                    by = rig.GROUND + 1.42  # the bell mouth flares past its 1.19 body radius when tilted
                    flat = reach ** 2 - (bx - gx) ** 2 - (by - gy) ** 2
                    if flat <= 0:
                        continue
                    B = np.array([bx, by, gz + math.sqrt(flat)])
                    for pole in POLES:
                        c, _ = checks(G, B, pole)
                        if not ok(c):
                            continue
                        # roomiest body clearance, then the bell nearest straight behind (it stays out of the camera's view)
                        score = min(c["legs"], c["lower_torso"], c["upper_torso"], c["right_arm_head"], 0.4) - 0.05 * (bx - 1.4)
                        if best is None or score > best[0]:
                            best = (score, G, B, pole)
    assert best, "no drag pose passes"
    return best[1:]


def draw(poses, path):
    W, H = 640, 720
    img = Image.new("RGB", (W * 3, H * len(poses)), (24, 24, 28))
    dr = ImageDraw.Draw(img)
    for row, (label, pose) in enumerate(poses.items()):
        d, R, hand, local, world, pivot, pts = pose
        body = [p for p in rig.ORDER if p != "HumanoidRootPart"]
        views = {"front": (np.array([0, 1.0, -9.0]), None), "right side": (np.array([9.0, 1.0, 0]), None),
                 "gameplay camera": (np.array([0, 3.7, 10.5]), 70)}
        for k, (name, (eye, fov)) in enumerate(views.items()):
            target = np.array([0, 1.0 if fov is None else 1.6, 0])
            f = unit(target - eye)
            x = unit(np.cross(f, [0, 1, 0]))
            y = np.cross(x, f)
            ox, oy = W * k + W / 2, H * row + H / 2

            def proj(p):
                q = p - eye
                depth = float(q @ f)
                s = H / 9.0 if fov is None else (H / 2) / math.tan(math.radians(fov / 2)) / depth
                return (ox + (q @ x) * s, oy - (q @ y) * s), depth

            polys = []
            for p in body:
                corners = np.array(rig.obb_points(world, p))
                for face in ((0, 1, 3, 2), (4, 5, 7, 6), (0, 1, 5, 4), (2, 3, 7, 6), (0, 2, 6, 4), (1, 3, 7, 5)):
                    pp = [proj(corners[i]) for i in face]
                    polys.append((np.mean([z for _, z in pp]), [xy for xy, _ in pp], (120, 118, 112)))
            hc = world["Head"][:3, 3]
            for i in range(24):
                a0, a1 = 2 * math.pi * i / 24, 2 * math.pi * (i + 1) / 24
                tri = [hc + [0, HAT["apex"], 0], hc + [HAT["r"] * math.cos(a0), HAT["rim"], HAT["r"] * math.sin(a0)],
                       hc + [HAT["r"] * math.cos(a1), HAT["rim"], HAT["r"] * math.sin(a1)]]
                pp = [proj(t) for t in tri]
                polys.append((np.mean([z for _, z in pp]), [xy for xy, _ in pp], (176, 150, 96)))
            for n, pset in pts.items():
                col = (200, 128, 52) if n in ("Bell", "Crown", "Runes", "Head") else (110, 72, 44)
                for p in pset[7:]:
                    (px, py), z = proj(p)
                    polys.append((z, [(px - 3, py - 3), (px + 3, py - 3), (px + 3, py + 3), (px - 3, py + 3)], col))
            for _, poly, col in sorted(polys, key=lambda t: -t[0]):
                dr.polygon(poly, fill=col, outline=(30, 30, 30))
            dr.text((W * k + 12, H * row + 12), "%s - %s" % (label, name), fill=(235, 225, 205))
    img.save(path)


def describe(G, S, pole):
    c, pose = checks(G, S, pole)
    d, R, hand, local, world, pivot, _ = pose
    torso = np.linalg.inv(world["UpperTorso"]) @ pivot
    return {
        "grip_root_space": [round(float(v), 3) for v in G], "bell_rest_root_space": [round(float(v), 3) for v in S],
        "direction_root_space": [round(float(v), 4) for v in d],
        "right_elbow_pole": list(pole),
        "right_arm_transforms_deg_CFrameAngles": {rig.JOINTS[p][3]: euler_xyz(local[p][:3, :3])
                                                  for p in ("RightUpperArm", "RightLowerArm", "RightHand")},
        "pivot_in_UpperTorso_space": {"pos": [round(float(v), 3) for v in torso[:3, 3]], "angles_deg": euler_xyz(torso[:3, :3])},
        "checks": {k: (round(float(v), 3) if np.isscalar(v) else [round(float(x), 2) for x in v]) for k, v in c.items()},
    }, pose


def main():
    old = json.loads((OUT / "SeventhClapper-carry.json").read_text()) if (OUT / "SeventhClapper-carry.json").exists() else {}
    if "drag" in old:  # the drag search is slow and settled (16 Dec): reuse its answer
        G, B, pole = (np.array(old["drag"][k]) for k in ("grip_root_space", "bell_rest_root_space", "right_elbow_pole"))
        pole = tuple(pole)
    else:
        G, B, pole = search()
    out = {"weld_RightHand": "CFrame.new(0, -0.158, -2.35)  -- weapon pivot in RightHand space, reach along hand -Z", "hat_assumed": HAT}
    out["drag"], pose = describe(G, B, pole)
    assert ok(checks(G, B, pole)[0])
    Gu, Bu, pole_u = search_upright()
    out["upright"], pose_u = describe(Gu, Bu, pole_u)
    assert ok_upright(checks(Gu, Bu, pole_u)[0])
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "SeventhClapper-carry.json").write_text(json.dumps(out, indent=1), encoding="utf-8")
    draw({"drag": pose, "upright": pose_u}, OUT / "SeventhClapper-carry.png")
    print(json.dumps(out, indent=1))


if __name__ == "__main__":
    main()

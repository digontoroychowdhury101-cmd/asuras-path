"""Fit Sovereign Wu's skeleton and owned-prop roles to a supplied sculpt (numpy, no Blender).

    python tools/blender/boss_import/fit_sorceress.py GLB PHASE OUTDIR

Run wu_props.py into the same OUTDIR first. Frame: glTF, +Y up, the face toward +Z, so +X is her LEFT and the staff is
in her right hand (-X). PHASE is 1 or 2.

Writes OUTDIR/skeleton.json (the schema rig_colossus.py reads: name, parent, head, tail in glTF units, plus "rigid": the
role whose faces follow the bone whole) and OUTDIR/roles.npy (role index per source face, -1 = body skin) with the role
names in skeleton.json["roles"]. Overlay views: OUTDIR/roles_front.jpg and roles_side.jpg.

What is rigid and owned (prompt pack 03, "Separate and rig the actual object system"):
- Staff: the gnarled shaft is traced up from its tip through horizontal cross-sections (fit_quadruped.blobs), taking the
  blob nearest the last centre; through the hand the line is carried on. Faces within STAFF_R of the line, and the bronze
  ring around the sphere, follow the Staff bone (child of R_Hand). The violet sphere itself is StaffOrb (child of Staff).
- Phase 1: five star charms with their tassels (Charm_01..05, children of Root); the crown bead strings
  (CrownString_NN, children of Head), each pivoting at the crown board.
- Phase 2: the halo's eight arc sections (Halo_01..08, children of HaloRoot under Spine2), told apart by angle about the
  halo centre at its eight widest gaps; three supplied bloodflame orbs (BloodOrb_01..03; rig_sorceress.py copies two more).
- The fan collar is rigid timber: Collar, child of Spine2, takes the faces behind the head plane.
Everything else is skin: spine, neck, head, arms, and robe and sleeve chains that BossBones swings with springs.
"""
import io
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "../../.."))
sys.path.insert(0, os.path.join(ROOT, "tools/blender/bull_import"))
sys.path.insert(0, HERE)
import glb  # noqa: E402
from fit_quadruped import blobs  # noqa: E402

STAFF_R = 0.034
FAN_INNER = 0.17
GUIDE_SNAP = 0.03
# Joint seeds measured on the orthographic splats (work/boss_import/wu/p<n>/grid_front.jpg and grid_side.jpg).
SEEDS = {
    1: {"pelvis": (0, 0.05, 0.06), "waist": (0, 0.18, 0.06), "chest": (0, 0.32, 0.07), "neckb": (0, 0.48, 0.06),
        "head": (0, 0.58, 0.07), "crown": (0, 0.80, 0.05),
        "R_clav": (-0.12, 0.47, 0.05), "R_elbow": (-0.24, 0.35, 0.07), "R_wrist": (-0.35, 0.40, 0.08),
        "L_clav": (0.12, 0.47, 0.06), "L_elbow": (0.20, 0.32, 0.12), "L_wrist": (0.26, 0.45, 0.19),
        "staff_tip": (-0.257, -0.82), "grip": (-0.385, 0.39, 0.10), "orb": (-0.439, 0.669, 0.099), "hem": -0.93,
        "R_sleeve": (-0.30, -0.05), "L_sleeve": (0.33, -0.05)},
    2: {"pelvis": (0, 0.03, 0.06), "waist": (0, 0.16, 0.06), "chest": (0, 0.30, 0.07), "neckb": (0, 0.46, 0.06),
        "head": (0, 0.56, 0.07), "crown": (0, 0.78, 0.05),
        "R_clav": (-0.12, 0.45, 0.05), "R_elbow": (-0.25, 0.33, 0.07), "R_wrist": (-0.39, 0.38, 0.08),
        "L_clav": (0.12, 0.45, 0.06), "L_elbow": (0.26, 0.36, 0.12), "L_wrist": (0.35, 0.47, 0.18),
        "staff_tip": (-0.282, -0.82), "grip": (-0.405, 0.37, 0.21), "orb": (-0.454, 0.633, 0.217), "hem": -0.93,
        "R_sleeve": (-0.45, 0.0), "L_sleeve": (0.48, -0.05)},
}


def face_colours(g):
    for i, im in enumerate(g.json["images"]):
        if "diffuse" in (im.get("name") or ""):
            tex = np.asarray(Image.open(io.BytesIO(g.image(i))).convert("RGB"), dtype=np.float32) / 255
    h, w, _ = tex.shape
    uvc = g.uv[g.idx].mean(1)
    return tex[np.clip((uvc[:, 1] % 1) * h, 0, h - 1).astype(int), np.clip((uvc[:, 0] % 1) * w, 0, w - 1).astype(int)]


def trace_staff(cen, tip, grip, orb):
    """Centre of the shaft per height (x, z), from the tip up to the ring under the sphere. A guide polyline runs tip ->
    grip (the hand) -> ring; each slice takes the thin blob nearest the guide within GUIDE_SNAP, else the guide itself,
    so where the robe or the hand swallows the shaft the line holds its course."""
    tz = np.median(cen[(np.abs(cen[:, 0] - tip[0]) < 0.03) & (np.abs(cen[:, 1] - tip[1]) < 0.03), 2])
    gy = np.array([tip[1], grip[1], orb[1] - 0.10])
    gx = np.array([tip[0], grip[0], orb[0]])
    gz = np.array([tz, grip[2], orb[2]])
    line, found = [], 0
    for y in np.arange(tip[1] + 0.01, orb[1] - 0.10, 0.01):
        guide = np.array([np.interp(y, gy, gx), np.interp(y, gy, gz)])
        sl = cen[(np.abs(cen[:, 1] - y) < 0.005) & (np.abs(cen[:, 0] - guide[0]) < 0.12)]
        best = None
        for c, cells, _ in blobs(sl[:, [0, 2]]):
            d = np.linalg.norm(c - guide)
            if d < GUIDE_SNAP and cells < 45 and (best is None or d < best[0]):
                best = (d, c)
        found += best is not None
        line.append((float(y), best[1] if best is not None else guide))
    line.append((float(orb[1] - 0.10), np.array([orb[0], orb[2]])))
    print("STAFF traced %d of %d slices" % (found, len(line) - 1))
    return line


def staff_faces(cen, line):
    ys = np.array([y for y, _ in line])
    xz = np.array([p for _, p in line])
    inside = (cen[:, 1] >= ys[0] - 0.02) & (cen[:, 1] <= ys[-1])
    yy = np.clip(cen[:, 1], ys[0], ys[-1])
    cx = np.interp(yy, ys, xz[:, 0])
    cz = np.interp(yy, ys, xz[:, 1])
    return inside & (np.hypot(cen[:, 0] - cx, cen[:, 2] - cz) < STAFF_R)


def halo_sections(cen, plab, props, head):
    """The halo's eight arcs. Its crimson pieces behind the head (wu_props groups) are the arcs, except where two arcs
    touch and came out as one piece: a piece spanning more than 1.5 single arcs is cut into that many equal angles."""
    groups = [p for p in props if p["class"] == "crimson" and p["centre"][2] < head[2] - 0.05 and
              p["centre"][1] > head[1] - 0.06]
    m = np.isin(plab, [p["id"] for p in groups])
    c = cen[m]
    centre = np.array([0.0, (c[:, 1].min() + c[:, 1].max()) / 2 - 0.02])

    def ang(pts):
        a = np.degrees(np.arctan2(pts[:, 1] - centre[1], pts[:, 0] - centre[0]))
        r = np.radians(a)
        mid = math.degrees(math.atan2(np.sin(r).mean(), np.cos(r).mean()))
        return (a - mid + 180) % 360 + mid - 180  # unwrapped about the piece's own mean direction
    spans = []
    for p in groups:
        a = ang(cen[plab == p["id"]])
        spans.append(np.percentile(a, 98) - np.percentile(a, 2))
    unit = float(np.median(spans))
    lab = np.full(len(cen), -1)
    pieces = [(ang(cen[plab == p["id"]]), np.nonzero(plab == p["id"])[0]) for p in groups]
    # two arcs that touch came out as one piece: split the piece with the widest empty angle inside it, there, until
    # there are eight
    while len(pieces) < 8:
        # the widest piece, cut at the widest empty angle between its 20th and 80th percentile of faces
        i = int(np.argmax([np.percentile(a, 98) - np.percentile(a, 2) for a, _ in pieces]))
        a, sel = pieces.pop(i)
        o = np.sort(a)
        lo, hi = int(len(o) * 0.2), int(len(o) * 0.8)
        k = lo + int(np.argmax(np.diff(o[lo:hi + 1])))
        cut = (o[k] + o[k + 1]) / 2
        pieces += [(a[a < cut], sel[a < cut]), (a[a >= cut], sel[a >= cut])]
    pieces = [(float(np.mean(a)) % 360, sel) for a, sel in pieces]
    print("HALO centre", centre.round(3), "unit arc %.1f deg, spans" % unit, np.round(spans, 1).tolist(),
          "->", len(pieces), "sections of", [len(p[1]) for p in pieces], "faces")
    assert len(pieces) == 8, "the halo should give eight sections, found %d" % len(pieces)
    pieces.sort(key=lambda t: (90 - t[0]) % 360)  # angles are unwrapped, so % keeps them on one circle  # clockwise from the top, as seen from the front
    for k, (_, sel) in enumerate(pieces):
        lab[sel] = k
    return lab, centre


def main():
    src, phase, out = sys.argv[1], int(sys.argv[2]), sys.argv[3]
    S = SEEDS[phase]
    g = glb.Glb(src)
    cen = g.pos[g.idx].mean(1)
    rgb = face_colours(g)
    props = json.load(open(os.path.join(out, "props.json")))
    plab = np.load(os.path.join(out, "props.npy"))
    shells = np.load(os.path.join(ROOT, "work/boss_import", os.path.splitext(os.path.basename(src))[0], "shells.npy"))
    main_shell = np.bincount(shells).argmax()
    roles, role = [], np.full(len(cen), -1)

    def assign(name, mask):
        if name not in roles:
            roles.append(name)
        role[mask & (role < 0)] = roles.index(name)
        print("ROLE %-14s %6d faces" % (name, int((role == roles.index(name)).sum())))

    orb = np.array(S["orb"])
    big = [p for p in props if p["faces"] > 4000]
    orb_grp = min(big, key=lambda p: np.linalg.norm(np.array(p["centre"]) - orb))
    assign("StaffOrb", plab == orb_grp["id"])
    line = trace_staff(cen, S["staff_tip"], S["grip"], orb)
    ring = np.linalg.norm(cen - orb, axis=1) < 0.13
    assign("Staff", staff_faces(cen, line) | ring)
    head = np.array(S["head"])
    if phase == 1:
        charms = sorted([p for p in big if p["id"] != orb_grp["id"]], key=lambda p: -p["centre"][1])
        assert len(charms) == 5, "phase 1 should show five charms, found %d" % len(charms)
        bright = rgb.max(1) > 0.42
        for k, p in enumerate(charms):
            c = np.array(p["centre"])
            box = (np.abs(cen[:, 0] - c[0]) < 0.085) & (cen[:, 1] > c[1] - 0.17) & (cen[:, 1] < c[1] + 0.12) & \
                  (np.abs(cen[:, 2] - c[2]) < 0.09)
            sh = np.unique(shells[plab == p["id"]])
            sh = sh[sh != main_shell]
            # a free shell goes whole; the charm fused into the robe keeps only its bright parts (star, caps, tassel)
            # (lavender star and tassel anywhere in the box; gold only on the caps, close to the star, so the robe's gold
            # trim stays on the robe and does not tear away from it when the robe sways)
            lav = (rgb[:, 2] > 0.40) & (rgb[:, 2] > rgb[:, 0] + 0.03) & (rgb[:, 2] > rgb[:, 1] + 0.06)
            near = np.linalg.norm(cen - c, axis=1) < 0.05
            assign("Charm_%02d" % (k + 1), (box & np.isin(shells, sh)) if len(sh) else (box & (lav | (bright & near))))
        strings = (np.abs(cen[:, 2] - 0.17) < 0.022) & (cen[:, 1] > 0.57) & (cen[:, 1] < 0.80) & (np.abs(cen[:, 0]) < 0.2)
        xs = sorted(p["centre"][0] for p in props if p["faces"] < 4000 and abs(p["centre"][2] - 0.17) < 0.01)
        cols = []
        for x in xs:
            if cols and x - cols[-1][-1] <= 0.02:
                cols[-1].append(x)
            else:
                cols.append([x])
        cols = [float(np.mean(c)) for c in cols]
        print("STRINGS at x", np.round(cols, 3).tolist())
        for k, x in enumerate(cols):
            assign("CrownString_%02d" % (k + 1), strings & (np.abs(cen[:, 0] - x) < 0.024))
    else:
        halo, hc = halo_sections(cen, plab, props, head)
        for k in range(8):
            assign("Halo_%02d" % (k + 1), halo == k)
        orbs = sorted([p for p in props if p["class"] == "crimson" and p["faces"] > 7000 and p["centre"][1] < 0.3],
                      key=lambda p: p["centre"][0])
        for k, p in enumerate(orbs):
            sh = np.unique(shells[plab == p["id"]])
            assign("BloodOrb_%02d" % (k + 1), np.isin(shells, sh[sh != main_shell]))
    # the fan stands behind the head plane as a half disc about a pivot under the neck; the hair and veil down the
    # back lie inside FAN_INNER of that pivot and stay skin
    pivot = S["neckb"][1] - 0.08
    collar = (np.hypot(cen[:, 0], cen[:, 1] - pivot) > FAN_INNER) & \
             (cen[:, 2] < head[2] - 0.10) & (cen[:, 1] > S["neckb"][1] - 0.12) & (cen[:, 1] < S["crown"][1]) & \
             (np.hypot(cen[:, 0], cen[:, 1] - head[1] - 0.05) > 0.11)
    assign("Collar", collar)

    j = {k: np.array(v, float) for k, v in S.items() if isinstance(v, tuple) and len(v) == 3}
    bones = []

    def bone(name, parent, h, t, rigid=None):
        bones.append({"name": name, "parent": parent, "head": [round(float(a), 4) for a in h],
                      "tail": [round(float(a), 4) for a in t], "rigid": rigid})
    hem = S["hem"]
    bone("Root", None, (0, hem, 0), (0, hem + 0.1, 0))
    bone("Hips", "Root", j["pelvis"], j["waist"])
    bone("Spine1", "Hips", j["waist"], j["chest"])
    bone("Spine2", "Spine1", j["chest"], j["neckb"])
    bone("Neck", "Spine2", j["neckb"], j["head"])
    bone("Head", "Neck", j["head"], j["crown"])
    for s in "LR":
        bone(s + "_Clavicle", "Spine2", (j[s + "_clav"][0] * 0.25, j["neckb"][1] - 0.02, j["neckb"][2]), j[s + "_clav"])
        bone(s + "_UpperArm", s + "_Clavicle", j[s + "_clav"], j[s + "_elbow"])
        bone(s + "_Forearm", s + "_UpperArm", j[s + "_elbow"], j[s + "_wrist"])
        d = j[s + "_wrist"] - j[s + "_elbow"]
        bone(s + "_Hand", s + "_Forearm", j[s + "_wrist"], j[s + "_wrist"] + d / np.linalg.norm(d) * 0.07)
        # the long sleeve hangs from the forearm to its cuff point
        sx, sy = S[s + "_sleeve"]
        a = j[s + "_elbow"] + (j[s + "_wrist"] - j[s + "_elbow"]) * 0.3
        b = np.array([sx, sy, a[2] - 0.02])
        bone(s + "_Sleeve1", s + "_Forearm", a, (a + b) / 2)
        bone(s + "_Sleeve2", s + "_Sleeve1", (a + b) / 2, b)
    # robe chains: four from the waist to the hem, placed just inside the robe's surface in each direction
    body = role < 0
    axis = np.array([0.0, 0.04])  # (x, z) of the body axis
    for name, ang in (("Front", 90), ("Back", 270), ("Left", 0), ("Right", 180)):
        dirv = np.array([math.cos(math.radians(ang)), math.sin(math.radians(ang))])
        pts = []
        for y in (j["pelvis"][1], -0.25, -0.6, hem + 0.05):
            sl = cen[body & (np.abs(cen[:, 1] - y) < 0.03)]
            proj = (sl[:, [0, 2]] - axis) @ dirv
            p = sl[proj > np.percentile(proj, 80)].mean(0)
            p[[0, 2]] = 0.65 * p[[0, 2]] + 0.35 * axis
            pts.append(p)
        pts[0] = np.array([pts[0][0] * 0.5, j["pelvis"][1], pts[0][2] * 0.5 + 0.03])
        for k in range(3):
            bone("Robe%s%d" % (name, k + 1), "Hips" if k == 0 else "Robe%s%d" % (name, k), pts[k], pts[k + 1])

    def centre(name):
        return cen[role == roles.index(name)].mean(0)
    bone("Staff", "R_Hand", j["R_wrist"], orb + [0, -0.1, 0], "Staff")
    bone("StaffOrb", "Staff", orb, orb + [0, 0.08, 0], "StaffOrb")
    bone("Collar", "Spine2", (0, j["neckb"][1], j["neckb"][2] - 0.12),
         (0, j["crown"][1] - 0.05, j["neckb"][2] - 0.14), "Collar")
    for name in roles:
        if name.startswith("Charm_") or name.startswith("BloodOrb_"):
            c = centre(name)
            bone(name, "Root", c, c + [0, 0.08, 0], name)
        elif name.startswith("CrownString_"):
            sel = cen[role == roles.index(name)]
            top = np.array([sel[:, 0].mean(), sel[:, 1].max() + 0.01, sel[:, 2].mean()])
            bone(name, "Head", top, [top[0], sel[:, 1].min(), top[2]], name)
    if phase == 2:
        hc3 = np.array([0, hc[1], centre("Halo_01")[2]])
        bone("HaloRoot", "Spine2", hc3, hc3 + [0, 0.06, 0])
        for k in range(8):
            name = "Halo_%02d" % (k + 1)
            c = centre(name)
            bone(name, "HaloRoot", c, c + (c - hc3) / np.linalg.norm(c - hc3) * 0.05, name)
    json.dump({"phase": phase, "source": os.path.basename(src), "roles": roles, "bones": bones,
               "staff_line": [[round(y, 3)] + np.round(p, 3).tolist() for y, p in line]},
              open(os.path.join(out, "skeleton.json"), "w"), indent=1)
    np.save(os.path.join(out, "roles.npy"), role.astype(np.int16))
    overlay(cen, role, roles, bones, out)
    print("BONES", len(bones), "ROLES", len(roles), "rigid faces %d of %d" % (int((role >= 0).sum()), len(role)))


def overlay(cen, role, roles, bones, out):
    rng = np.random.default_rng(5)
    shade = (60 + 195 * rng.random((max(len(roles), 1), 3))).astype(np.uint8)
    col = np.where(role[:, None] >= 0, shade[np.maximum(role, 0)], 70).astype(np.uint8)
    S = 700
    for name, au, ad, fu in (("front", 0, 2, 1), ("side", 2, 0, -1)):
        W, H = int(1.4 * S), int(2.0 * S)
        img = np.full((H, W, 3), 128, np.uint8)
        x = np.clip(((cen[:, au] * fu + 0.7) * S).astype(int), 0, W - 1)
        y = np.clip(((1.0 - cen[:, 1]) * S).astype(int), 0, H - 1)
        o = np.argsort(cen[:, ad] if name == "front" else -cen[:, ad])
        img[y[o], x[o]] = col[o]
        im = Image.fromarray(img)
        dr = ImageDraw.Draw(im)
        for b in bones:
            p = [((b[k][au] * fu + 0.7) * S, (1.0 - b[k][1]) * S) for k in ("head", "tail")]
            dr.line(p, fill=(0, 255, 255) if b["rigid"] else (255, 255, 0), width=3)
            dr.ellipse([p[0][0] - 4, p[0][1] - 4, p[0][0] + 4, p[0][1] + 4], fill=(255, 0, 0))
        im.save(os.path.join(out, "roles_%s.jpg" % name), quality=85)


if __name__ == "__main__":
    main()

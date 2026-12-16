"""Bellwood fused trunk cords (16 Dec): adds trunk_cords (VESP_TRUNK_CORDS=1) to stair_reference_v21.py before its voxel fuse. Writes a new file and renames
it over the old path, so the recipe's hardlinked copies elsewhere keep v21c. Idempotent. python -I patch_fused_cords.py"""
import os
from pathlib import Path

P = Path("assets/source/landmarks/bellwood_temple_colossal/stair_reference_v21.py")
s = P.read_bytes().decode("utf-8")
nl = "\r\n" if "\r\n" in s else "\n"
s = s.replace("\r\n", "\n")
if "def trunk_cords(" in s:
    raise SystemExit("already patched")
ANCHOR = '''    terrace_roots(h, bark, twigs, ivy, moss)
'''
assert s.count(ANCHOR) == 1
s = s.replace(ANCHOR, ANCHOR + '''    if os.environ.get("VESP_TRUNK_CORDS") == "1":
        # Built last, with the RNG restored after, so every limb, root and grain phase grown above stays as v21c.
        state = RNG.getstate()
        trunk_cords(bark, root, surface)
        RNG.setstate(state)
''')
FN = '''

def trunk_axis(z):
    """The trunk's centre and bark radius at height z, interpolated along TRUNK (its control points rise in z)."""
    radii = (40, 39, 34, 30, 26, 22)
    z = min(TRUNK[-1].z, max(TRUNK[0].z, z))
    j = max(k for k in range(len(TRUNK) - 1) if TRUNK[k].z <= z)
    t = (z - TRUNK[j].z) / (TRUNK[j + 1].z - TRUNK[j].z)
    return TRUNK[j].lerp(TRUNK[j + 1], t), radii[j] + (radii[j + 1] - radii[j]) * t


def trunk_cords(bark, root, surface):
    """16 Dec (VESP_TRUNK_CORDS=1): the plate's trunk below the fork as six twisted bundles of 26 cords, fused with
    the bark. Each bundle winds about 150-250 degrees round the trunk on its way down (about 48 degrees off vertical),
    so the twist reads from the stair; its 4-5 cords counter-twist inside it (the fine braid). Where a cord meets a
    roof it swells, spreads away from its bundle and pours on as a root (aged_tree's root(): cling, eave arches,
    tapered diving tips, player route kept clear), which makes the splayed foot. Cord thickness carries over from the
    overlay study (round 3, tools/blender/landmarks/bellwood_trunk_cords.py); grain, attributes and UVs are the
    recipe's own, since the cords join the bark before the fuse."""
    rng = random.Random(1612)
    sizes, report = (5, 4, 4, 5, 4, 4), []
    for b, n in enumerate(sizes):
        phi0 = b * math.tau / len(sizes) + rng.uniform(-.2, .2)
        z_top = rng.uniform(452, 478)
        rate = rng.uniform(2.6, 3.4) / 85  # bundle turn per stud of descent
        rb = rng.uniform(9.5, 12.0)  # bundle half-width
        for c in range(n):
            rc = rng.uniform(4.5, 8.0)
            psi0, counter = c * math.tau / n + rng.uniform(-.3, .3), rng.uniform(1.2, 1.8) / 85
            pts, rr, z, hand, phi, axis = [], [], z_top, None, phi0, None
            while z > 300:
                drop = z_top - z
                phi = phi0 + rate * min(drop, 110)  # below that the back cords run straight down
                emerge = min(1.0, drop / 45)  # buried under the fork, half proud of the bark 45 studs down
                centre, radius = trunk_axis(z)
                o, t = Vector((math.cos(phi), math.sin(phi), 0)), Vector((-math.sin(phi), math.cos(phi), 0))
                psi = psi0 - counter * min(drop, 110)
                axis = centre + o * (radius - rb + 1.15 * rb * emerge)
                p = axis + (o * math.cos(psi) + t * math.sin(psi)) * .55 * rb
                pts.append(p)
                rr.append(rc * (.25 + .75 * emerge))
                if drop > 30 and p.z - surface(p.x, p.y, p.z + 2) < rc:
                    hand = o
                    break  # a roof under the cord: it leaves the trunk here
                z -= 6
            gap = max((p.xy - trunk_axis(p.z)[0].xy).length - trunk_axis(p.z)[1] for p in pts)
            assert gap < 1.5 * rb, (b, c, round(gap, 1))  # on the trunk each cord stays on the bark or in its bundle
            top_centre, top_radius = trunk_axis(pts[0].z)
            assert (pts[0].xy - top_centre.xy).length < top_radius, (b, c)  # the top is buried
            if hand is None:  # no roof met above the hall: the cord sinks back into the trunk
                centre, radius = trunk_axis(pts[-1].z)
                pts.append(centre + (pts[-1] - centre) * .55)
                rr.append(rr[-1] * .3)
            else:
                # The foot: the last 30 studs swell, lean out and spread away from the bundle's middle.
                for k in range(1, min(6, len(pts))):
                    w = (1 - (k - 1) / 5) ** 1.5
                    pts[-k] = pts[-k] + hand * rc * .9 * w + (pts[-k] - axis).normalized() * rc * .6 * w
                    rr[-k] *= 1 + .25 * w
                pts.append(pts[-1] + hand * rc * .6 + Vector((0, 0, -rc * 1.4)))  # dives under its root: no blunt end
                rr.append(rr[-1] * .35)
            organic_path(bark, BARK_PROFILE, pts, rr, SPINE, samples=3)
            spine_before = len(SPINE)
            if hand is not None:
                front = hand.y > -.35  # the stair side (+Y) gets the long pours over the middle roofs
                length = rng.uniform(80, 150) if front else rng.uniform(40, 85)
                root(pts[-2].copy(), Vector((hand.x, hand.y)), rr[-2], length, 1 if rc > 6 else 0,
                     TRUNK[2].xy + Vector((hand.x, hand.y)) * (length + 70))
            report.append({"bundle": b, "cord": c, "r": round(rc, 1), "top": round(z_top),
                           "twist_deg": round(math.degrees(phi - phi0)),
                           "leaves_at_z": round(pts[-2].z) if hand is not None else None,
                           "root_rings": len(SPINE) - spine_before, "max_gap": round(gap, 1)})
    assert len(report) == 26
    for line in report:
        print("[cords]", line, flush=True)
    print("[cords] poured", sum(1 for r in report if r["root_rings"]), "of 26; twist",
          min(r["twist_deg"] for r in report), "-", max(r["twist_deg"] for r in report), "deg", flush=True)
'''
i = s.index("\n\ndef aged_tree(h):")
s = s[:i] + FN + s[i:]
compile(s, str(P), "exec")
tmp = P.with_suffix(".py.new")
tmp.write_bytes(s.replace("\n", nl).encode("utf-8"))
os.replace(tmp, P)  # a new inode: the hardlinked copies keep v21c
print("patched", P, "line ending", repr(nl))

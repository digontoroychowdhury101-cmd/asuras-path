"""Round 3 of the fused trunk cords (16 Dec, after the week reset). On top of round 1 (its twist kept):
separation retest (5 bundles of 4 = 20 cords, 6-9 studs, bundles 11-14 half-width standing 1.6 half-widths out)
and six authored stair-side root routes from the trunk foot across the tier 2 and tier 1 roofs and over their
eaves (STAIR_ROUTES, heights read from the v21c blend by work/claude-bellwood-v23/r3/probe.py). A route with any
sample off stone, roof or timber is dropped and logged; none may come within the player route or the gate front.
python -I patch_fused_cords_r3.py (needs round 1, not round 2)."""
import os
from pathlib import Path

P = Path("assets/source/landmarks/bellwood_temple_colossal/stair_reference_v21.py")
s = P.read_bytes().decode("utf-8")
nl = "\r\n" if "\r\n" in s else "\n"
s = s.replace("\r\n", "\n")
assert "def trunk_cords(" in s and "spill=None" not in s and "STAIR_ROUTES" not in s, "needs round 1 only"
rep = [
    ("    sizes, report = (5, 4, 4, 5, 4, 4), []\n", "    sizes, report = (4, 4, 4, 4, 4), []  # round 3: five bundles of four\n"),
    ("        rb = rng.uniform(9.5, 12.0)  # bundle half-width\n", "        rb = rng.uniform(11.0, 14.0)  # bundle half-width\n"),
    ("            rc = rng.uniform(4.5, 8.0)\n", "            rc = rng.uniform(6.0, 9.0)\n"),
    ("radius - rb + 1.15 * rb * emerge", "radius - rb + 1.6 * rb * emerge"),  # bundles stand out: grooves between
    ("    assert len(report) == 26\n", "    assert len(report) == 20\n"),
    ('"of 26; twist"', '"of 20; twist"'),
    ("        trunk_cords(bark, root, surface)\n        RNG.setstate(state)\n",
     "        trunk_cords(bark, root, surface)\n        stair_roots(h, bark)\n        RNG.setstate(state)\n"),
]
for a, b in rep:
    assert s.count(a) == 1, a[:70]
    s = s.replace(a, b)
code = '''

# Round 3 (16 Dec): the plate's foot. Thick roots leave the trunk foot on the stair side and pour across the tier 2
# and tier 1 roofs and over their eaves, the way the plate's cords spill over the middle roofs. Each route: the
# radius where it leaves the trunk, then points from inside the bark outwards (heights from the v21c blend probe).
STAIR_ROUTES = (
    (8.5, ((14, -128, 340), (-8, -122, 333), (-30, -118, 327), (-55, -115, 325), (-80, -110, 324),
           (-96, -106, 322), (-100, -102, 319), (-101, -100, 295), (-100, -96, 262), (-96, -90, 253), (-92, -82, 251))),
    (8.0, ((12, -112, 300), (3, -106, 280), (-14, -94, 256), (-35, -88, 252), (-58, -82, 250), (-78, -78, 249),
           (-84, -74, 246), (-86, -71, 232), (-87, -68, 200), (-88, -64, 179))),
    (7.5, ((22, -104, 272), (12, -92, 258), (2, -84, 251), (-6, -78, 249), (-10, -74, 244), (-12, -71, 236))),
    (7.0, ((50, -96, 262), (52, -86, 254), (56, -79, 249), (58, -74, 245), (59, -71, 236))),
    (8.0, ((66, -104, 268), (80, -92, 256), (98, -86, 253), (116, -82, 252), (128, -78, 251))),
    (7.0, ((50, -112, 330), (70, -110, 327), (86, -106, 323), (90, -102, 319), (91, -100, 295), (90, -96, 262),
           (88, -90, 253), (84, -82, 250))),
)


def stair_roots(h, bark):
    """Sweep STAIR_ROUTES into the bark: every ~3 studs the spine is pressed onto the nearest stone, roof or timber
    (as terrace_roots does), tapering to a tip that dives into the roof. Prints one [stair] line per route."""
    grip = [BVHTree.FromBMesh(h.m(role).bm) for role in ("Tile", "Masonry", "Soffit", "Lacquer", "DarkStone")
            if role in h.meshes]

    def nearest(p, reach):
        hits = [tree.find_nearest(p, reach) for tree in grip]
        hits = [hit for hit in hits if hit[0] is not None]
        return min(hits, key=lambda hit: hit[3]) if hits else None

    kept = 0
    for number, (r0, route) in enumerate(STAIR_ROUTES, 1):
        guide = [Vector(v) for v in route]
        lengths = [0.0]
        for a, b in zip(guide, guide[1:]):
            lengths.append(lengths[-1] + (b - a).length)
        pts, rr, loose = [], [], []
        for i, (a, b) in enumerate(zip(guide, guide[1:])):
            count = max(1, math.ceil((b - a).length / 3))
            for j in range(count):
                t = j / count
                p = path_point(guide, i, t)
                s_len = lengths[i] + (lengths[i + 1] - lengths[i]) * t
                r = max(1.6, r0 * (1 - s_len / lengths[-1]) ** .55)
                centre, radius = trunk_axis(p.z)
                if (p.xy - centre.xy).length > radius - 1:  # off the bark: pressed onto what it lies on
                    hit = nearest(p, r + 16)  # walls sit back under the eaves
                    if hit is None:
                        loose.append(tuple(round(c) for c in p))
                    else:
                        p = hit[0] + hit[1] * min(r * .39, 2.5)  # the back of the root sits in the surface
                assert p.y < -46 and not (abs(p.x) < 72 and p.z < 176), (number, tuple(p))  # route and gate clear
                pts.append(p)
                rr.append(r)
        end = pts[-1] + (pts[-1] - pts[-2]).normalized() * rr[-1] * 1.2 + Vector((0, 0, -rr[-1] * 2.2))
        pts.append(end)  # the tip dives into the roof: no blunt end
        rr.append(.6)
        if loose:
            print("[stair] route", number, "DROPPED, no support at", loose[:4], flush=True)
            continue
        organic_path(bark, BARK_PROFILE, pts, rr, SPINE, samples=1)
        kept += 1
        print("[stair] route", number, "kept:", len(pts), "samples,", round(lengths[-1]), "studs, from z",
              round(pts[0].z), "to", round(pts[-2].z), flush=True)
    print("[stair] kept", kept, "of", len(STAIR_ROUTES), flush=True)
    assert kept >= 4, "fewer than four stair-side routes found support"
'''
i = s.index("\n\ndef aged_tree(h):")
s = s[:i] + code + s[i:]
compile(s, str(P), "exec")
tmp = P.with_suffix(".py.new")
tmp.write_bytes(s.replace("\n", nl).encode("utf-8"))
os.replace(tmp, P)
print("patched round 3", P)

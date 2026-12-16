"""Round 4 (16 Dec): on top of round 3. The cords go back to round 1 exactly (round 3's wider, prouder bundles
brought the collar back under the fork). The stair routes become thick drapes that hang down the temple front:
from the stair, roofs are seen edge-on, so only what hangs over an eave and down a face reads as spill. Radius
10 at the trunk, tapering slowly (exponent .35, at least 3). python -I patch_fused_cords_r4.py (needs round 3)."""
import os
from pathlib import Path

P = Path("assets/source/landmarks/bellwood_temple_colossal/stair_reference_v21.py")
s = P.read_bytes().decode("utf-8")
nl = "\r\n" if "\r\n" in s else "\n"
s = s.replace("\r\n", "\n")
assert "STAIR_ROUTES" in s and "Round 4" not in s, "needs round 3 only"
rep = [
    ("    sizes, report = (4, 4, 4, 4, 4), []  # round 3: five bundles of four\n", "    sizes, report = (5, 4, 4, 5, 4, 4), []\n"),
    ("        rb = rng.uniform(11.0, 14.0)  # bundle half-width\n", "        rb = rng.uniform(9.5, 12.0)  # bundle half-width\n"),
    ("            rc = rng.uniform(6.0, 9.0)\n", "            rc = rng.uniform(4.5, 8.0)\n"),
    ("radius - rb + 1.6 * rb * emerge", "radius - rb + 1.15 * rb * emerge"),
    ("    assert len(report) == 20\n", "    assert len(report) == 26\n"),
    ('"of 20; twist"', '"of 26; twist"'),
    ("                r = max(1.6, r0 * (1 - s_len / lengths[-1]) ** .55)\n",
     "                r = max(3.0, r0 * (1 - s_len / lengths[-1]) ** .35)  # Round 4: stays thick down the face\n"),
]
for a, b in rep:
    assert s.count(a) == 1, a[:70]
    s = s.replace(a, b)
i, j = s.index("STAIR_ROUTES = ("), s.index("\n\n\ndef stair_roots(")
s = s[:i] + '''STAIR_ROUTES = (  # Round 4: each ends hanging down a front face, its tip in the roof below
    (10.0, ((14, -128, 340), (-8, -122, 333), (-30, -118, 327), (-55, -115, 325), (-80, -110, 324),
            (-96, -106, 322), (-100, -102, 319), (-101, -100, 295), (-100, -96, 262), (-96, -90, 253), (-92, -82, 251),
            (-90, -75, 246), (-91, -71, 226), (-92, -70, 202), (-93, -66, 181))),
    (10.0, ((12, -112, 300), (3, -106, 280), (-14, -94, 256), (-35, -88, 252), (-58, -82, 250), (-78, -78, 249),
            (-84, -74, 246), (-86, -71, 232), (-87, -68, 200), (-88, -64, 179))),
    (10.5, ((22, -104, 272), (12, -92, 258), (2, -84, 251), (-6, -78, 249), (-10, -74, 244), (-12, -71, 232),
            (-13, -70, 214), (-14, -69, 198), (-15, -66, 182))),
    (10.0, ((50, -96, 262), (52, -86, 254), (56, -79, 249), (58, -74, 245), (59, -71, 232), (60, -70, 214),
            (61, -69, 197), (62, -66, 181))),
    (10.0, ((50, -112, 330), (70, -110, 327), (86, -106, 323), (90, -102, 319), (91, -100, 295), (90, -96, 262),
            (88, -90, 253), (84, -82, 250), (84, -75, 247), (85, -71, 228), (86, -70, 205), (87, -66, 182))),
    (10.0, ((6, -118, 325), (-12, -112, 322), (-28, -106, 320), (-34, -102, 318), (-36, -100, 300), (-37, -98, 275),
            (-38, -92, 253), (-40, -82, 250), (-41, -74, 245), (-42, -71, 228), (-43, -70, 208), (-44, -67, 184))),
)''' + s[j:]
compile(s, str(P), "exec")
tmp = P.with_suffix(".py.new")
tmp.write_bytes(s.replace("\n", nl).encode("utf-8"))
os.replace(tmp, P)
print("patched round 4", P)

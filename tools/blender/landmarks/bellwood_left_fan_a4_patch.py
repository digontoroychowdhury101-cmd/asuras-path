"""Bellwood Pass A4 (16 Dec, orchestrator): the left terrace fan's main roots are AUTHORED, not steered.
Six spines are laid by hand over the left terraces from the 16 Dec height probe: lips at y -37 (hall front), 40, 77,
113, 151 (the wall behind the left lion) and 187. aged_tree's root() skins them (cling presses every ~3 studs onto the
stone, arching over each lip; root_rope; tapered diving tip) and grows only their forks. One dominant limb about twice
the others; starts spread along the podium and wing with none side by side; taper r0 -> about r0/2 by the middle
terrace -> finger-thin tips. The two longest go over the low walls and end at the rail behind the lion.
Also: under FAN_ON the gate-front rule (|x| < 72 below z 176) applies only in front of the hall (y < -40), which had
stopped every fan root nearing the lion; the stair keep-clear band is unchanged.
python -I tools/blender/landmarks/bellwood_left_fan_a4_patch.py (after bellwood_left_fan_steer_patch.py + its A3 goals)."""
import os
from pathlib import Path

P = Path("assets/source/landmarks/bellwood_temple_colossal/stair_reference_v21.py")
s = P.read_bytes().decode("utf-8")
nl = "\r\n" if "\r\n" in s else "\n"
s = s.replace("\r\n", "\n")
assert "FAN_SPINES" not in s
rep = [
    ("    def root(start, heading, r0, length, depth, goal):\n",
     "    def root(start, heading, r0, length, depth, goal, path=None):\n"),
    ("        while travelled < length and len(pts) < 160:\n",
     "        while path is None and travelled < length and len(pts) < 160:  # authored spines skip the steering\n"),
    ('        if depth == 3:\n            print("Root"',
     '        if path is not None:\n            pts, rr, holds, children = path\n        if depth == 3:\n            print("Root"'),
    ("        if abs(p.x) < 72 and p.y > -132 and p.z < 176:\n",
     "        if abs(p.x) < 72 and p.y > -132 and p.z < 176 and not (FAN_ON[0] and p.y > -40):\n"),
]
for a, b in rep:
    assert s.count(a) == 1, a[:70]
    s = s.replace(a, b)

i0 = s.index("# Pass A (16 Dec): the plate's strongest read")
i1 = s.index("FAN_ON = [False]")
j0 = s.index("def left_fan(root):")
j1 = s.index('    print("[fan] built", len(LEFT_FAN), "roots", flush=True)\n') + len('    print("[fan] built", len(LEFT_FAN), "roots", flush=True)\n')
new_table = '''# Pass A4 (16 Dec): the plate's root fan over the left terrace walls beside the entrance, authored. Image-left is +X.
# Each spine: (r0, face drift per stud of drop, start under the hall eave, lips [(x, lip y, z above, z below)], end,
# forks [(fraction along, side, length)]). Lips from the 16 Dec probe (work/claude-bellwood-v23/a4/heights_left.json).
FAN_SPINES = (
    (13.0, -.06, (112, -67, 126), [(106, -37, 113, 80), (92, 40, 81, 66), (84, 77, 67, 52), (76, 113, 53, 35),
                                   (66, 151, 36, 23)], (47, 183, 23), [(.22, 1, 46), (.47, -1, 34), (.71, 1, 26)]),
    (7.0, -.08, (134, -66, 124), [(132, -37, 113, 80), (122, 40, 81, 66), (112, 77, 67, 52), (104, 113, 53, 35),
                                  (94, 151, 36, 23), (84, 187, 22, 8)], (72, 205, 8), [(.34, -1, 30), (.62, 1, 24)]),
    (7.5, .05, (156, -70, 168), [(152, -34, 157, 80), (148, 40, 81, 66), (144, 77, 67, 52), (136, 113, 53, 35)],
     (126, 140, 35), [(.28, 1, 34), (.58, -1, 28), (.8, 1, 18)]),
    (6.0, -.05, (188, -80, 164), [(190, -33, 158, 80), (178, 40, 81, 66), (172, 77, 67, 52)], (164, 102, 52),
     [(.4, -1, 26), (.74, 1, 20)]),
    (6.5, -.1, (84, -60, 176), [(84, -37, 173, 80), (70, 40, 81, 66), (62, 77, 67, 52)], (56, 100, 52),
     [(.36, 1, 24), (.66, -1, 18)]),
    (5.5, .04, (208, -70, 165), [(204, -37, 161, 80)], (198, 33, 80), [(.55, -1, 20)]),
)


'''
new_fn = '''def fan_path(r0, drift, start, lips, end, forks, rng):
    """Waypoints of one authored spine for root(path=...): across each terrace with a small meander, then over the
    lip (a point above the coping, so cling wraps round it), down the face on a slight diagonal and onto the next
    terrace. Radius r0 at the start, about half by the middle terrace, finger-thin at the tip; forks as children."""
    pts, holds = [Vector(start)], []
    for x, y_lip, z_hi, z_lo in lips:
        top = Vector((x, y_lip - 5, z_hi + .5))
        mid = pts[-1].lerp(top, .5)
        pts += [Vector((mid.x + rng.uniform(-6, 6), mid.y, z_hi + .5)), top]
        dx = drift * (z_hi - z_lo)
        pts += [Vector((x + dx * .1, y_lip + 1, z_hi + 2.5)), Vector((x + dx * .5, y_lip + 1.5, (z_hi + z_lo) / 2)),
                Vector((x + dx, y_lip + 3.5, z_lo + .5))]
        holds += [len(pts) - 2, len(pts) - 1]
    final = Vector(end) + Vector((0, 0, .5))
    mid = pts[-1].lerp(final, .5)
    pts += [Vector((mid.x + rng.uniform(-4, 4), mid.y, mid.z)), final]
    run = [0.0]
    for a, b in zip(pts, pts[1:]):
        run.append(run[-1] + (b - a).length)
    rr = [max(1.0, r0 * (1 - d / run[-1]) ** .9) for d in run]
    children = []
    for fraction, side, length in forks:
        i = next(k for k, d in enumerate(run) if d >= fraction * run[-1])
        i = max(1, min(i, len(pts) - 3))
        along = (pts[i + 1] - pts[i - 1]).xy
        along = along.normalized() if along.length > 1 else (Vector(end).xy - Vector(start).xy).normalized()
        heading = along @ Matrix.Rotation(side * rng.uniform(.75, 1.25), 2)
        children.append((i, heading, rr[i] * rng.uniform(.42, .55), length, pts[i].xy + heading * 80))
    for p in pts:  # authored over the terraces only: never on the stair route or in front of the gate
        _, _, _, w = stair_profile(max(0, min(STEP_COUNT - 1, (START_Y - p.y) / STEP_RUN)))
        assert not (p.y > -46 and abs(p.x) < w / 2 + 7) and not (abs(p.x) < 72 and -132 < p.y < -40 and p.z < 176), \\
            tuple(p)
    return pts, rr, holds, children


def left_fan(root):
    """Skin FAN_SPINES through aged_tree's root(path=...): depth 2, so each authored limb grows 1-3 forks that fork
    again at the wall feet into thin gripping ends. Prints one [fan] line per spine."""
    RNG.seed(2207)
    rng = random.Random(1716)
    FAN_ON[0] = True
    for number, (r0, drift, start, lips, end, forks) in enumerate(FAN_SPINES, 1):
        path = fan_path(r0, drift, start, lips, end, forks, rng)
        before = len(SPINE)
        root(path[0][0].copy(), (Vector(end).xy - Vector(start).xy).normalized(), r0, 0, 2, Vector(end).xy, path=path)
        print("[fan] spine", number, "r0", r0, "from", start, "to", end, "waypoints", len(path[0]), "forks",
              len(forks), "spine samples", len(SPINE) - before, flush=True)
    FAN_ON[0] = False
    print("[fan] built", len(FAN_SPINES), "authored spines", flush=True)
'''
s = s[:i0] + new_table + s[i1:j0] + new_fn + s[j1:]
compile(s, str(P), "exec")
tmp = P.with_suffix(".py.new"); tmp.write_bytes(s.replace("\n", nl).encode("utf-8")); os.replace(tmp, P)
print("patched Pass A4", P)

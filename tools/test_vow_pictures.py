"""Anselm's gold warning, for every arc he strikes with: no unlit spot a player fits into on the struck ground, light up to its very end and not much past it, no closed line of light along it,
and wherever he stands on it, the water round his feet looks different from the dark lake beside the blow. (The red lake of his second form comes with step two.)
The last two studs before the end are measured by themselves: two viewers took them for safe ground when the light thinned out there (26 Dec).

    python3 tools/test_vow_pictures.py
"""
import re, sys
from pathlib import Path
if not (Path(__file__).parents[1] / "work/drawn_pictures/vow_waves.jpg").is_file():  # a photograph (CC0) that is not in the repository
    print("skipped: the photograph the pictures are made from is not on this machine"); sys.exit(0)
import numpy as np
sys.path.insert(0, str(Path(__file__).parent / "vfx"))
import vow_pictures as vow

vow.W = 512  # half the size: the same waves, a quarter of the time
WATERS = {"dark": (.012, .02, .024)}  # the lake of his first form as it is lit, linear


CODE = (Path(__file__).parents[1] / "src/client/Controllers/GroundWarning.luau").read_text(encoding="utf-8")
EARLY = [float(a) * float(b) for a, b in re.findall(r"burn\((?:web|other), ([\d.]+) [^,]+, ([\d.]+)\)", CODE)]
assert len(EARLY) == 2, "GroundWarning.vow burns its two sheets in another way: mend EARLY"


def apart(sheets, stud, place):
    """how far every place of the picture differs from untouched water 0.3 s into the warning (EARLY: what GroundWarning.vow shows of each sheet
    before the light has come), of 255, over `place` studs. In brightness only, so that no eye needs to tell red from gold"""
    for name, water in WATERS.items():
        water = np.array(water); shown = np.broadcast_to(water, (*sheets[0].shape, 3))
        for sheet, much in zip(sheets, EARLY):
            gold = np.stack([np.interp(sheet, [k for k, _ in vow.GOLD], [c[i] for _, c in vow.GOLD]) for i in range(3)], -1); a = vow.cover(sheet)[..., None] * much; shown = shown * (1 - .8 * a) + gold * a  # VOW_GLOW: a fifth of it is added
        tone = lambda c: (c @ np.array((.2126, .7152, .0722))) ** (1 / 2.2) * 255
        yield name, np.sqrt(vow.gaussian_filter((tone(shown) - tone(water)) ** 2, place * stud))


RIM = 2.2  # studs, a body's width


def seen(what, sheets, struck, stud):
    """under his two feet the faintest third still stands out, and nowhere lies a place as wide as he is that looks like the water beside the blow"""
    out = {n: float(np.percentile(d[struck], 33)) for n, d in apart(sheets, stud, .8)}
    hole = {n: float((2 * vow.distance_transform_edt(d < 16) * struck / stud).max()) for n, d in apart(sheets, stud, .3)}
    print(f"   {what}: the faintest third stands out by", ", ".join(f"{n} {v:.0f}" for n, v in out.items()), "of 255; widest place that looks like plain water", ", ".join(f"{n} {v:.1f}" for n, v in hole.items()), "studs")
    return [f"{what}: on the {n} lake he cannot see that he stands in it ({v:.0f} of 255)" for n, v in out.items() if v < 20] + [f"{what}: on the {n} lake {v:.1f} studs of struck ground look safe" for n, v in hole.items() if v >= 2.4]


def arc_faults(arc):
    reach = vow.REACH[arc]; edge = reach + vow.ROUND; sheets, gap = vow.drawn(arc); stud = vow.W / (2 * edge); bad = []
    x, z = np.meshgrid(np.linspace(-edge, edge, vow.W), np.linspace(edge, edge - 2 * edge * vow.H / vow.W, vow.H)); r, a = np.hypot(x, z), np.degrees(np.arctan2(x, z)); far = reach + vow.SPARE
    past = float((np.maximum(*sheets) * (r > far + .2)).max()); within = np.abs(a) < arc / 2 if arc < 360 else r >= 0
    way = np.arange(-arc / 2 + 4, arc / 2 - 4, 1.5); band = (r > far - 1) & (r < far)
    lit = np.array([sheets[0][band & (np.abs(a - w) < .75)].max(initial=0) > .3 for w in way]); longest = max((len(run) for run in "".join("x" if l else " " for l in lit).split()), default=0) * 1.5 * np.pi / 180 * reach
    print(f"{arc:3d} degrees, {reach} studs: widest dark gap {gap:.1f} studs, light past {far} studs {past:.2f}, longest unbroken light along the end {longest:.1f} studs")
    bad += seen(arc, sheets, (r < reach) & (r > 3.5) & within, stud)
    bad += seen(f"{arc}, its last two studs", sheets, (r < reach) & (r > reach - RIM) & within, stud)
    if gap >= vow.BODY: bad.append(f"{arc}: a player fits into a dark gap of {gap:.1f} studs")
    if past > .12: bad.append(f"{arc}: light more than {vow.SPARE} studs past the reach")
    if longest > 6: bad.append(f"{arc}: {longest:.1f} studs of unbroken light along the end read as a line")
    return bad


def furrow_faults():
    sheets, gap = vow.drawn("FURROW"); stud = vow.W / (vow.FAR + 2 * vow.PAST); bad = []
    x, z = np.meshgrid(np.linspace(-vow.ROOM, vow.ROOM, vow.W // 4), np.linspace(vow.FAR + vow.PAST, -vow.PAST, vow.W)); s, r = np.abs(side := x), vow.around(x, z)
    past = float((np.maximum(*sheets) * (r > vow.HALF + vow.SPARE + .2)).max()); longest = 0
    for way in (-1, 1):
        band = (side * way > vow.HALF + vow.SPARE - .7) & (side * way < vow.HALF + vow.SPARE); lit = [sheets[0][band & (np.abs(z - w) < .2)].max(initial=0) > .3 for w in np.arange(1, vow.FAR - 1, .4)]
        longest = max([longest, *(len(run) * .4 for run in "".join("x" if l else " " for l in lit).split())])
    print(f"furrow, {vow.FAR} studs: widest dark gap {gap:.1f} studs, light more than {vow.SPARE} studs past its sides {past:.2f}, longest unbroken light along a side {longest:.1f} studs")
    along = (z > 0) & (z < vow.FAR); bad += seen("furrow", sheets, (s < vow.HALF) & along, stud); bad += seen("furrow, its outer two studs", sheets, (s < vow.HALF) & (s > vow.HALF - RIM) & along, stud)
    for name, end in ("near", z < 0), ("far", z > vow.FAR): bad += seen(f"furrow, round its {name} end", sheets, end & (r < vow.HALF), stud)  # struck too: two viewers took such a place for safe (26 Dec)
    for k in map(vow.cover, sheets):  # there was light there, but in thin lines: one viewer still called it safe
        rim, rest = k[(z < 1) & (r > 1.5) & (r < vow.HALF - .5)].mean(), k[(z > 10) & (z < vow.FAR) & (r < vow.HALF - 1)].mean()
        if not rim > rest: bad.append(f"furrow: its near end is weaker than the rest ({rim:.2f} to {rest:.2f})")
    each = (sheets[0] * along).sum(0); at = np.arange(vow.HALF - 3, vow.HALF + 2, .1); lost = np.interp(at, x[0], each) + np.interp(-at, x[0], each); sudden = (lost[:-1] - lost[1:]).max() / lost[:15].mean()
    print(f"furrow: loses {sudden:.2f} of its light within .1 stud of its sides")
    if not sudden <= .17: bad.append(f"furrow: its sides are cut straight ({sudden:.2f} of the light gone within .1 stud; the carpet refused on 26 Dec had .20 to .24)")
    if gap >= vow.BODY: bad.append(f"furrow: a player fits into a dark gap of {gap:.1f} studs")
    if past > .12: bad.append(f"furrow: light more than {vow.SPARE} studs past its sides")
    if longest > 6: bad.append(f"furrow: {longest:.1f} studs of unbroken light along a side read as a line")
    return bad


if __name__ == "__main__":
    bad = [b for arc in vow.REACH for b in arc_faults(arc)] + furrow_faults(); print("\n".join(bad) or "ok"); sys.exit(bool(bad))

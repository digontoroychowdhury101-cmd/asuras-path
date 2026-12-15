"""A4 Toll Fort (MAP_GREYBOX_AUDIT section 5, B1): the sacked toll fort across the Kiln Works to Pass Foot road, one hero mesh.

  work/bin/luau/luau.exe tools/blender/aqueduct/fort_site.luau > assets/source/aqueduct/parts/a4_site.json   (after any A4 box change)
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b -P tools/blender/aqueduct/toll_fort.py
  AMBER_NORENDER=1 skips renders.

It exec's aqueduct_heroes.py's builders (which exec aqueduct_branch.py and aqueduct_main.py) and wears the uploaded Amber stone and
timber, so the upload is meshes only. Modelled in the fix's own frame (MapGreybox A4_TollFort boxes): Blender X = box x, Y = -box z,
Z = 0 at the art frame (AqueductKit.plan: the west tower's highest ground). a4_site.json gives every placed collider box and the
ground relative to that frame, so the curtain walls step with the slope onto their colliders and the paving and heap sit on the road.

The story (design round 2, after the orchestrator's 15 Dec review, "a gate, not a fort"): curtain walls run out both ways, stepping
down the slope west to a ruined second tower and up it east to a break; a stair climbs to the west wall-walk. The east gate tower was
torn open and its top came down in a heap over the road shoulder: the stump shows its hollow inside and its floor line (a scarcement,
joist sockets, broken joists), and the heap holds its crown (stepped merlons, corbels, a parapet chunk). The passage keeps its
portcullis jammed half down, a toll window with its counter and tariff tablet, worn ruts and thresholds. Masonry is calm coursed
ashlar on one course grid; relief only where it means something (quoins, string courses, the arch ring, battered plinths); wear only
at the breaks. rim_shrine.py (B1) exec's this file's helpers.
"""
from pathlib import Path

from mathutils import Euler

_heroes_src = (Path(__file__).resolve().parent / "aqueduct_heroes.py").read_text(encoding="utf-8")
exec(compile(_heroes_src.split("\nprep()\n")[0], "aqueduct_heroes.py", "exec"), globals())  # builders only, not its run
FAMILY = "toll_fort"
PART_FILE = PARTS / f"{FAMILY}.json"
PACK = {}
NAME = "Fort_TollGate_A4"

SITE = json.loads((PARTS / "a4_site.json").read_text(encoding="utf-8"))
SURF = SITE["surface"]  # terrain is drawn this far over heightAt
BOX = {b["i"]: b for b in SITE["boxes"]}
_G = SITE["grid"]

PARTS_LIST = {
    NAME: {"size_xyz": [230.8, 69, 94.2], "pivot": "A4 art frame (the west tower's highest ground); skirts run 4 under the lowest ground"},
}
GAP = 0.05  # ashlar joint


def calm_uv(bm, n0, rr):
    """World-planar UVs for faces made after index n0, offset only a little: neighbouring blocks keep one tone and the joints read,
    where bx's random offsets gave every block a different patch of the strata (a checkerboard, round 2 build 1). On side faces u runs
    up the wall: the Amber map's strata run along v, and laid as bx lays them they streaked the walls vertically (agy, build 2)."""
    uvl = _uvl(bm)
    bm.faces.ensure_lookup_table()
    o = (rr.uniform(-0.05, 0.05), rr.uniform(-0.05, 0.05))
    for f in bm.faces[n0:]:
        a = max(range(3), key=lambda i: abs(f.normal[i]))
        axes = [i for i in range(3) if i != a]
        uax, vax = (2, [i for i in axes if i != 2][0]) if 2 in axes else axes
        for l in f.loops:
            c = l.vert.co
            l[uvl].uv = (c[uax] / 10.0 + o[0], c[vax] / 10.0 + o[1])


def gnd(x, y):
    """heightAt less the frame under Blender (x, y); the grid is in box coordinates (box z = -y)."""
    fi, fj = (x - _G["x0"]) / _G["step"], (-y - _G["z0"]) / _G["step"]
    i0 = max(0, min(_G["nx"] - 2, int(math.floor(fi))))
    j0 = max(0, min(_G["nz"] - 2, int(math.floor(fj))))
    u, v = min(max(fi - i0, 0.0), 1.0), min(max(fj - j0, 0.0), 1.0)
    H = _G["h"]
    a = H[j0][i0] * (1 - u) + H[j0][i0 + 1] * u
    b = H[j0 + 1][i0] * (1 - u) + H[j0 + 1][i0 + 1] * u
    return a * (1 - v) + b * v


def surf(x, y):
    return gnd(x, y) + SURF


# ------------------------------------------------------------------------------------------------------------------ masonry
def course(bm, rr, a0, a1, c, d, z0, h, k, L=4.6, bev=0.06, along_x=True, jag=0.0, lose=0.0):
    """One course of flush ashlar from a0 to a1 along x (or y), centred at c across, depth d; running bond by course k.
    lose: chance a block is missing (only at breaks)."""
    a, w = a0, L * (0.5 if k % 2 else 1.0)
    while a < a1 - 0.05:
        w = min(w, a1 - a)
        if a1 - (a + w) < 1.2:
            w = a1 - a
        if not (lose and rr.random() < lose):
            m = a + w / 2
            n0 = len(bm.faces)
            if along_x:
                bx(bm, m, c, z0, w - GAP, d, h - GAP, bev=bev, jag=jag)
            else:
                bx(bm, c, m, z0, d, w - GAP, h - GAP, bev=bev, jag=jag)
            calm_uv(bm, n0, rr)
        a += w
        w = L * rr.uniform(0.93, 1.07)


def courses(z0, z1, ch=2.2):
    """(bottom, height, bond index) of courses from z0 to z1 on a grid shared by the whole fort, so neighbours' joints line up."""
    out, z = [], z0
    while z < z1 - 0.05:
        nz = (math.floor(z / ch + 1e-6) + 1) * ch
        if nz - z < 0.6:
            nz += ch
        nz = min(nz, z1)
        if z1 - nz < 0.6:
            nz = z1
        out.append((z, nz - z, int(math.floor(z / ch + 0.5))))
        z = nz
    return out


def ashlar(bm, rr, a0, a1, c, d, z0, z1, ch=2.2, L=4.6, along_x=True):
    for z, h, k in courses(z0, z1, ch):
        course(bm, rr, a0, a1, c, d, z, h, k, L, along_x=along_x)


def ring(bm, rr, cx, cy, w, d, z, h, k, t=2.0, L=5.0, q=0.25, Lq=3.4, clip=None, bev=0.06):
    """One course of a square shell: the long sides swap by course so the corners bond, and the corner stones (quoins) stand q proud
    on both faces. clip(face, z) -> (lo, hi) span kept on that face, or None when the face is gone (a torn tower)."""
    for face in "SNWE":
        along_x = face in "SN"
        full = (k % 2 == 0) == along_x
        if along_x:
            c, out = (cy - d / 2 + t / 2, -1) if face == "S" else (cy + d / 2 - t / 2, 1)
            a0, a1 = (cx - w / 2, cx + w / 2) if full else (cx - w / 2 + t, cx + w / 2 - t)
        else:
            c, out = (cx - w / 2 + t / 2, -1) if face == "W" else (cx + w / 2 - t / 2, 1)
            a0, a1 = (cy - d / 2, cy + d / 2) if full else (cy - d / 2 + t, cy + d / 2 - t)
        lo, hi, torn = a0, a1, False
        if clip:
            s = clip(face, z)
            if s is None:
                continue
            lo, hi = max(a0, s[0]), min(a1, s[1])
            torn = lo > a0 + 0.01 or hi < a1 - 0.01
            if hi - lo < 1.0:
                continue
        for end, sg in ((lo, 1), (hi, -1)):
            if full and q > 0 and abs(end - (a0 if sg > 0 else a1)) < 0.01:
                m = end + sg * (Lq - q) / 2
                n0 = len(bm.faces)
                if along_x:
                    bx(bm, m, c + out * q / 2, z, Lq + q - GAP, t + q, h - GAP, bev=0.14)
                else:
                    bx(bm, c + out * q / 2, m, z, t + q, Lq + q - GAP, h - GAP, bev=0.14)
                calm_uv(bm, n0, rr)
                if sg > 0:
                    lo += Lq
                else:
                    hi -= Lq
        if hi > lo + 0.3:
            course(bm, rr, lo, hi, c, t, z, h, k, L, along_x=along_x, bev=bev, jag=0.18 if torn else 0.0)


def shell(bm, rr, cx, cy, w, d, z0, z1, t=2.0, ch=2.2, L=5.0, q=0.25, clip=None, solid=True):
    for z, h, k in courses(z0, z1, ch):
        ring(bm, rr, cx, cy, w, d, z, h, k, t=t, L=L, q=q, clip=clip)
    if solid:
        bx(bm, cx, cy, z0, w - 2 * t + 0.1, d - 2 * t + 0.1, z1 - z0, bev=0.0)  # hidden core


def plinth_sq(bm, rr, cx, cy, w, d, zb, zt, batter=3.0):
    """A battered square plinth from zb (buried) to zt: big courses stepping in, a chamfered cap course 0.5 proud."""
    for z, h, k in courses(zb, zt - 0.7, 2.6):
        p = 0.5 + batter * (zt - (z + h / 2)) / max(zt - zb, 1.0)
        ring(bm, rr, cx, cy, w + 2 * p, d + 2 * p, z, h, k, t=3.0, L=6.0, q=0.0)
    bx(bm, cx, cy, zt - 0.8, w + 1.6, d + 1.6, 0.8, bev=0.3)
    bx(bm, cx, cy, zb, w - 5.0, d - 5.0, zt - zb, bev=0.0)


def plinth_run(bm, rr, x0, x1, y, d, zb, zt, batter=3.0):
    """A battered wall plinth (along x) with its chamfered cap course."""
    for z, h, k in courses(zb, zt - 0.7, 2.6):
        p = 0.5 + batter * (zt - (z + h / 2)) / max(zt - zb, 1.0)
        course(bm, rr, x0, x1, y, d + 2 * p, z, h, k, L=6.0, bev=0.08)
    bx(bm, (x0 + x1) / 2, y, zt - 0.8, x1 - x0, d + 1.6, 0.8, bev=0.3)


KUNG = ((-0.5, 0.0), (0.5, 0.0), (0.5, 0.45), (0.3, 0.45), (0.3, 0.75), (0.12, 0.75), (0.0, 1.0), (-0.12, 0.75), (-0.3, 0.75),
        (-0.3, 0.45), (-0.5, 0.45))


def kungura(bm, x, y, z, w=2.8, h=3.6, t=1.2, along_x=True):
    """A stepped merlon (the Saltreach kungura profile, the arid road's crown), t thick."""
    uvl = _uvl(bm)
    rings = []
    for s in (-0.5, 0.5):
        rings.append([bm.verts.new((x + u * w, y + s * t, z + v * h) if along_x else (x + s * t, y + u * w, z + v * h)) for u, v in KUNG])
    n = len(KUNG)
    fs = [bm.faces.new(rings[0][::-1]), bm.faces.new(rings[1])]
    fs += [bm.faces.new((rings[0][i], rings[0][(i + 1) % n], rings[1][(i + 1) % n], rings[1][i])) for i in range(n)]
    bmesh.ops.recalc_face_normals(bm, faces=fs)
    for f in fs:
        for l in f.loops:
            c = l.vert.co
            l[uvl].uv = ((c.x + c.y) / 8.0, c.z / 8.0)
    bmesh.ops.triangulate(bm, faces=fs[:2], ngon_method="EAR_CLIP")


def kun_row(bm, a0, a1, c, z, along_x=True, w=2.8, gap=0.9, h=3.6, t=1.2):
    n = max(1, int((a1 - a0 + gap) // (w + gap)))
    step = (a1 - a0) / n
    for i in range(n):
        m = a0 + step * (i + 0.5)
        kungura(bm, m if along_x else c, c if along_x else m, z, w, h, t, along_x)


def parapet(bm, rr, a0, a1, c, z, along_x=True, t=1.2, crown=True):
    """Two thin courses to z + 2.4 with a kungura row on them."""
    for zz, hh, k in ((z, 1.2, 0), (z + 1.2, 1.2, 1)):
        course(bm, rr, a0, a1, c, t, zz, hh, k, L=3.6, along_x=along_x)
    if crown:
        kun_row(bm, a0 + 0.3, a1 - 0.3, c, z + 2.4, along_x=along_x, t=t)


GLYPHS = (((0, 2, 2, 2), (1, 0, 1, 2)), ((0, 0, 0, 2), (0, 1, 2, 1), (2, 0, 2, 2)), ((0, 2, 2, 2), (0, 0, 2, 0), (1, 0, 1, 2)),
          ((0, 0, 2, 0), (0, 0, 0, 2), (0, 2, 1, 2)), ((1, 0, 1, 2), (0, 1, 2, 1)), ((0, 0, 0, 2), (2, 0, 2, 2), (0, 2, 2, 2), (0, 0, 2, 0)))


def inscribed(P, D, rr, cx, face_y, sg, z0, w, h, n, gh=None):
    """A tablet on a wall face at y = face_y (outward sign sg): a moulded stone frame 0.6 proud, a dark field, n raised glyphs."""
    fw = 0.7
    for zz in (z0, z0 + h - fw):
        bx(P, cx, face_y + sg * 0.3, zz, w, 0.6, fw, bev=0.12)
    for xx in (cx - w / 2 + fw / 2, cx + w / 2 - fw / 2):
        bx(P, xx, face_y + sg * 0.3, z0 + fw, fw, 0.6, h - 2 * fw, bev=0.12)
    bx(D, cx, face_y + sg * 0.08, z0 + fw, w - 2 * fw, 0.16, h - 2 * fw, bev=0.0)
    gh = gh or (h - 2 * fw) * 0.72
    cell, s = gh / 2, gh * 0.16
    pitch = (w - 2 * fw) / n
    for i in range(n):
        gx, gz = cx - w / 2 + fw + pitch * (i + 0.5) - gh / 2, z0 + h / 2 - gh / 2
        for a, b, c2, d2 in GLYPHS[rr.randrange(len(GLYPHS))]:
            x0_, z0_ = gx + a * cell, gz + b * cell
            sx, sz = abs(c2 - a) * cell + s, abs(d2 - b) * cell + s
            bx(P, x0_ + (c2 - a) * cell / 2, face_y + sg * 0.3, z0_ - s / 2, sx, 0.3, sz, bev=0.04)


# ------------------------------------------------------------------------------------------------------------------ pieces
def wall_seg(P, D, rr, b, x0, x1, broken=0, ragged=0, gap_n=None, crown=True):
    """A curtain wall on box b (8 deep) from x0 to x1: battered plinth over its own ground, coursed body, a dark cordon, the walk on
    the collider top, a parapet with kungura on both faces. broken = -1/+1: the run breaks away toward x0/x1 (no walk, a ragged top
    falling to the plinth). ragged = -1/+1: the walk and parapets end broken on that side. gap_n = (xa, xb): opening in the north
    parapet where the stair lands."""
    d, top = 8.0, b["y1"]
    zt = b["hi"] + SURF + 3.2
    zb = b["lo"] - 4.0
    plinth_run(P, rr, x0, x1, 0.0, d, zb, zt)
    bx(P, (x0 + x1) / 2, 0.0, zb, x1 - x0, d - 1.0, (top - 0.6 if not broken else zt) - zb, bev=0.0)  # hidden core: no light through joints
    if broken:
        span = x1 - x0
        for z, h, k in courses(zt, top, 2.2):
            f = (z + h - zt) / max(top - zt, 1.0)
            keep = span * (1.0 - 0.8 * f) + rr.uniform(-3.5, 3.5) - (rr.uniform(2.0, 5.0) if rr.random() < 0.3 else 0.0)
            a0, a1 = (x1 - keep, x1) if broken < 0 else (x0, x0 + keep)
            if a1 - a0 < 1.5:
                continue
            brk = 6.0  # the last stones toward the break are worn
            if broken < 0:
                course(P, rr, a0 + brk, a1, 0.0, d, z, h, k)
                course(P, rr, a0, a0 + brk, 0.0, d, z, h, k, jag=0.3)
            else:
                course(P, rr, a0, a1 - brk, 0.0, d, z, h, k)
                course(P, rr, a1 - brk, a1, 0.0, d, z, h, k, jag=0.3)
        return
    W = top - 0.6
    ashlar(P, rr, x0, x1, 0.0, d, zt, W - 0.9)
    bx(D, (x0 + x1) / 2, 0.0, W - 0.9, x1 - x0, d + 1.0, 0.9, bev=0.12)  # cordon
    bx(P, (x0 + x1) / 2, 0.0, W, x1 - x0, d - 2.4, 0.6, bev=0.08)  # walk
    e0, e1 = x0, x1
    if ragged < 0:
        e0 += rr.uniform(2.0, 4.0)
    elif ragged > 0:
        e1 -= rr.uniform(2.0, 4.0)
    for sg in (-1, 1):
        c = sg * (d / 2 - 0.6)
        spans = [(e0, e1)]
        if sg > 0 and gap_n:
            spans = [(e0, gap_n[0]), (gap_n[1], e1)]
        for a0, a1 in spans:
            if a1 - a0 > 1.5:
                parapet(P, rr, a0, a1, c, W, crown=crown)


def slits(A, cx, face_y, zs):
    """Arrow slits on the -y face: a dark recess 1.0 wide with a splayed sill."""
    for z in zs:
        bx(A, cx, face_y - 0.08, z, 1.0, 0.16, 5.0, bev=0.0)
        bx(A, cx, face_y - 0.35, z - 0.5, 2.4, 0.7, 0.5, bev=0.08)


def tumble(dst, rr, x, y, z, sx, sy, sz, bev=0.18, jag=0.14):
    """One fallen block, tipped at random, merged into dst."""
    T = bmesh.new()
    bx(T, 0.0, 0.0, -sz / 2, sx, sy, sz, bev=bev, jag=jag)
    rot = Euler((rr.uniform(-0.5, 0.5), rr.uniform(-0.5, 0.5), rr.uniform(0, math.pi)), "XYZ").to_matrix()
    bmesh.ops.rotate(T, verts=T.verts, cent=Vector((0, 0, 0)), matrix=rot)
    merge(dst, moved(T, x, y, z))


def debris(R, rr, n, x, y, sx, sy, s=(0.6, 1.05)):
    """n fallen ashlar blocks round (x, y) within sx x sy, seated on the ground."""
    for _ in range(n):
        px, py = x + rr.uniform(-sx / 2, sx / 2), y + rr.uniform(-sy / 2, sy / 2)
        k = rr.uniform(*s)
        tumble(R, rr, px, py, surf(px, py) + 0.4 * k, 4.6 * k, 2.4 * k, 2.2 * k)


def placed_piece(dst, T, x, y, z, rot):
    bmesh.ops.rotate(T, verts=T.verts, cent=Vector((0, 0, 0)), matrix=Euler(rot, "XYZ").to_matrix())
    merge(dst, moved(T, x, y, z))


def mound(bm, rr, x0, x1, y0, y1, m, step=2.0):
    """A rubble mound: a grid over the footprint at the drawn surface plus m(x, y); it dips under the surface at its edges."""
    uvl = _uvl(bm)
    nx, ny = int((x1 - x0) / step) + 1, int((y1 - y0) / step) + 1
    V = []
    for j in range(ny):
        row = []
        for i in range(nx):
            x = x0 + i * step + (rr.uniform(-0.5, 0.5) if 0 < i < nx - 1 else 0)
            y = y0 + j * step + (rr.uniform(-0.5, 0.5) if 0 < j < ny - 1 else 0)
            h = m(x, y)
            row.append(bm.verts.new((x, y, surf(x, y) + (h + rr.uniform(-0.35, 0.35) if h > 0.3 else -0.6))))
        V.append(row)
    for j in range(ny - 1):
        for i in range(nx - 1):
            f = bm.faces.new((V[j][i], V[j][i + 1], V[j + 1][i + 1], V[j + 1][i]))
            for l in f.loops:
                c = l.vert.co
                l[uvl].uv = (c.x / 8.0, (c.y + c.z) / 8.0)


def toll_fort():
    rr = random.Random(4401)
    W1, W2, E, G, A, WW, WW2, WE, R, T = (bmesh.new() for _ in range(10))

    # ---- West gate tower: whole. Battered plinth, quoined shell to 58, dark string courses at 22 and 44, slits, a machicolation of
    # corbels carrying a parapet ring with a kungura crown to 70.
    b = BOX[1]
    zt = b["hi"] + SURF + 3.2
    plinth_sq(W1, rr, -24.0, 0.0, 16.0, 16.0, b["lo"] - 4.0, zt)
    shell(W1, rr, -24.0, 0.0, 16.0, 16.0, zt, 30.8)
    shell(W2, rr, -24.0, 0.0, 16.0, 16.0, 30.8, 58.0)
    for zb in (22.0, 44.0):
        bx(A, -24.0, 0.0, zb, 17.6, 17.6, 1.2, bev=0.14)
    Sl = bmesh.new()
    slits(Sl, -24.0, -8.0, (30.0, 49.0))
    four_faces(Sl, -24.0, 0.0)
    merge(A, Sl)
    C = bmesh.new()  # corbels on the -y face, copied round
    for i in range(5):
        x = -24.0 - 6.6 + i * 3.3
        for k, p in enumerate((0.9, 1.8, 2.6)):
            bx(C, x, -8.0 - p / 2 + 0.2, 58.0 + 1.2 * k, 1.5, p + 0.4, 1.2 - GAP, bev=0.1)
    four_faces(C, -24.0, 0.0)
    merge(W2, C)
    Cw = 16.0 + 2 * 2.6
    bx(A, -24.0, 0.0, 61.45, Cw - 0.2, Cw - 0.2, 0.15, bev=0.0)  # murder holes between the corbels: dark from below
    for z, h, k in courses(61.6, 66.0, 2.2):
        ring(W2, rr, -24.0, 0.0, Cw, Cw, z, h, k, t=1.4, L=3.8, q=0.0)
    bx(W2, -24.0, 0.0, 61.0, 16.0, 16.0, 0.6, bev=0.0)  # roof
    for sg in (-1, 1):
        kun_row(W2, -24.0 - Cw / 2 + 0.4, -24.0 + Cw / 2 - 0.4, sg * (Cw / 2 - 0.7), 66.0)
        kun_row(W2, -Cw / 2 + 2.0, Cw / 2 - 2.0, -24.0 + sg * (Cw / 2 - 0.7), 66.0, along_x=False)

    # ---- East gate tower: torn open. Whole to 20; above, its south and east faces are ripped away on a rough diagonal, the north and
    # west stand to the collider top and lose their last courses toward the tear. Inside: a dark lining, the floor line at 24 (a
    # scarcement, joist sockets, broken joists), sockets at 34, fallen fill to 20.
    b = BOX[2]
    zt = b["hi"] + SURF + 3.2
    top = b["y1"]
    plinth_sq(E, rr, 24.0, 0.0, 16.0, 16.0, b["lo"] - 4.0, zt)
    jit = {}

    def tear(face, z):
        if z < 20.0:
            return (-99.0, 99.0)
        j = jit.setdefault((face, round(z, 1)), rr.uniform(-1.4, 1.4))
        if face == "S":
            return (16.0, 32.0 - (z - 19.0) * 1.9 + j) if z < 27.0 else None
        if face == "E":
            return (-8.0 + (z - 19.0) * 1.6 + j, 8.0) if z < 29.0 else None
        if face == "N":
            return (16.0, 32.0 - (z - 27.0) * 1.0 + j) if z > 27.0 else (16.0, 32.0)
        return (-8.0, 8.0 - (z - 36.0) * 1.6 + j) if z > 36.0 else (-8.0, 8.0)

    shell(E, rr, 24.0, 0.0, 16.0, 16.0, zt, top, t=2.4, clip=tear, solid=False)
    bx(E, 24.0, 0.0, zt, 11.3, 11.3, 20.0 - zt, bev=0.0)  # fallen fill
    for _ in range(9):
        tumble(E, rr, rr.uniform(19.5, 28.5), rr.uniform(-4.0, 4.0), 20.3, rr.uniform(2.0, 3.6), 1.6, 1.4)
    bx(A, 24.0, 0.0, 22.0, 17.6, 17.6, 1.2, bev=0.14)  # its belt at 22, as the west tower's; the tear starts above it
    Sl = bmesh.new()
    slits(Sl, 24.0, -8.0, (30.0,))
    four_faces(Sl, 24.0, 0.0)
    bm_keep = [f for f in Sl.faces if f.calc_center_median().y > 7.0 or f.calc_center_median().x < 16.5]  # north and west slits only
    bmesh.ops.delete(Sl, geom=[f for f in Sl.faces if f not in bm_keep], context="FACES")
    merge(A, Sl)
    bx(E, 24.0, 4.9, 23.4, 11.0, 1.4, 0.6, bev=0.1)  # scarcement: the ledge the floor rested on
    bx(E, 19.1, 0.0, 23.4, 1.4, 9.0, 0.6, bev=0.1)
    for z, h, k in courses(20.0, top, 2.2):  # the dark inner face, only where the shell still stands
        for face, fixed, axis in (("N", 5.55, "x"), ("W", 18.45, "y")):
            sp = tear(face, z)
            lo_, hi_ = (max(sp[0], 18.4), min(sp[1], 29.6)) if axis == "x" else (max(sp[0], -5.6), min(sp[1], 5.6))
            if sp and hi_ - lo_ > 1.0:
                if axis == "x":
                    bx(A, (lo_ + hi_) / 2, fixed, z, hi_ - lo_, 0.1, h, bev=0.0)
                else:
                    bx(A, fixed, (lo_ + hi_) / 2, z, 0.1, hi_ - lo_, h, bev=0.0)
    for i in range(4):
        bx(A, 19.6 + i * 2.9, 5.5, 24.0, 1.0, 0.3, 1.0, bev=0.0)  # joist sockets
        if 19.6 + i * 2.9 + 1.0 < tear("N", 34.0)[1]:
            bx(A, 19.6 + i * 2.9, 5.5, 34.0, 1.0, 0.3, 1.0, bev=0.0)
    for x, ln, tilt in ((19.6, 4.5, 0.0), (22.5, 7.5, 0.08), (25.4, 3.0, 0.0), (28.3, 5.5, -0.35)):
        J = bmesh.new()
        bx(J, 0.0, -ln / 2, 0.0, 0.9, ln, 0.9, mode="timber", bev=0.08, jag=0.06)
        placed_piece(T, J, x, 5.5, 24.05, (tilt, 0.0, rr.uniform(-0.06, 0.06)))

    # ---- The gate: the round arch springing at 26 (intrados crown 42, over the 40 clear) on its imposts, split by the portcullis slot
    # at y -3; archivolt, keystone; calm spandrels to 50, torn back at the east end where the tower fell; inscribed tablets; coping,
    # walk, parapets with kungura on the west two thirds.
    r_in, thick, depth, spring = 16.0, 2.4, 16.0, 26.0
    r_out = r_in + thick
    arch(A, 0.0, -5.75, spring, r_in, thick, 4.5, n=19)
    arch(A, 0.0, 2.75, spring, r_in, thick, 10.5, n=19)
    arch(A, 0.0, 0.0, spring, r_out, 0.9, depth + 1.2, n=25, gap=0.05)
    bx(A, 0.0, 0.0, spring + r_in - 0.3, 2.6, depth + 1.6, thick + 1.4, bev=0.14)
    for sg in (-1, 1):
        bx(A, sg * 16.6, 0.0, spring - 1.4, 1.6, depth + 1.0, 1.4, bev=0.12)  # imposts
        zf = surf(sg * 15.0, -3.0) - 0.6
        bx(A, sg * 15.95, -3.0, zf, 0.2, 1.1, spring - zf, bev=0.0)  # portcullis grooves
        for dy in (-0.85, 0.85):
            bx(G, sg * 15.75, -3.0 + dy, zf, 0.5, 0.6, spring - zf, bev=0.08)
    for z, h, k in courses(spring, 50.0, 2.2):
        dz = z + h - spring
        xo = math.sqrt((r_out + 0.9) ** 2 - dz ** 2) if dz < r_out + 0.9 else 0.0
        e1 = 16.0 if z + h < 43.0 else 16.0 - (z + h - 43.0) * 1.3 + rr.uniform(-0.8, 0.8)
        for a0, a1 in (((-16.0, -xo), (xo, e1)) if xo > 0 else ((-16.0, e1),)):
            if a1 - a0 > 0.5:
                course(G, rr, a0, a1, 0.0, depth, z, h, k, jag=0.14 if (a1 == e1 and e1 < 16.0) else 0.0)
    for sg in (-1, 1):
        inscribed(G, A, rr, 0.0, sg * depth / 2, sg, 45.8, 14.0, 3.8, 5)
    bx(G, -3.0, 0.0, 50.0, 26.0, depth + 1.4, 1.0, bev=0.14)  # coping, broken off at x 10
    bx(G, -3.0, 0.0, 51.0, 26.0, depth - 2.0, 0.5, bev=0.08)  # walk
    for sg in (-1, 1):
        parapet(G, rr, -16.0, 1.0, sg * (depth / 2 + 0.1), 51.0)
        course(G, rr, 1.0, 5.5 + rr.uniform(0, 2), sg * (depth / 2 + 0.1), 1.2, 51.0, 1.2, 0, L=3.6, jag=0.16, lose=0.25)

    # The passage: the portcullis jammed half down in its slot (timber), the toll window with its counter and tariff tablet on the
    # west wall, worn paving with two ruts and a threshold at each mouth.
    for i in range(13):
        x = -14.4 + i * 2.4
        hi = min(spring + math.sqrt(max(r_in ** 2 - x ** 2, 0.0)) + 2.0, 44.0)
        bx(T, x, -3.0, 22.0, 0.7, 0.7, hi - 22.0, mode="timber", bev=0.06)
        bx(T, x, -3.0, 20.8, 0.4, 0.4, 1.2, mode="timber", bev=0.0)  # shoe stubs
    for z in (23.0, 26.0, 29.0, 32.0, 35.0, 38.0):
        half = 15.6 if z <= spring else math.sqrt(max(r_in ** 2 - (z - spring) ** 2, 0.0)) - 0.4
        if half > 1.0:
            bx(T, 0.0, -3.45, z, 2 * half, 0.5, 0.6, mode="timber", bev=0.05)
    g0 = surf(-15.0, 4.0)
    win, wd = bmesh.new(), bmesh.new()  # built facing -y at the origin, turned to face +x on the west passage wall
    bx(wd, 0.0, 0.08, 3.4, 3.2, 0.16, 2.6, bev=0.0)  # the dark window
    for xx in (-1.9, 1.9):
        bx(win, xx, -0.25, 3.0, 0.6, 0.5, 3.4, bev=0.08)
    bx(win, 0.0, -0.25, 6.4, 4.4, 0.5, 0.7, bev=0.1)
    bx(win, 0.0, -0.6, 2.2, 4.6, 1.2, 1.0, bev=0.1)  # counter
    inscribed(win, wd, rr, -4.8, 0.0, -1, 2.6, 4.8, 5.0, 2, gh=2.2)
    merge(G, moved(win, -16.0, 5.5, g0, turn=math.pi / 2))
    merge(A, moved(wd, -16.0, 5.5, g0, turn=math.pi / 2))
    cols = ((-15.6, -10.4), (-10.4, -5.2), (-5.2, -4.0), (-4.0, 0.0), (0.0, 4.0), (4.0, 5.2), (5.2, 10.4), (10.4, 15.6))
    for y0 in (-12.0, -8.0, -4.0, 0.0, 4.0, 8.0):
        for a0, a1 in cols:
            xc, yc = (a0 + a1) / 2, y0 + 2.0
            rut = a1 - a0 < 2.0
            ztop = surf(xc, yc) + (0.0 if rut else 0.3) + rr.uniform(-0.06, 0.06)
            bx(G, xc, yc, ztop - 2.4, a1 - a0 - GAP, 4.0 - GAP, 2.4, bev=0.12 if rut else 0.08)
    for yt in (-8.6, 8.6):
        for a0, a1 in cols:
            if a1 - a0 > 2.0:
                xc = (a0 + a1) / 2
                bx(G, xc, yt, surf(xc, yt) - 1.6, a1 - a0 - 0.3, 1.2, 2.2, bev=0.18)

    # ---- Curtain walls on their colliders: west down the slope to the ruined tower, east up it to a break; the stair to the west walk.
    wall_seg(WW, A, rr, BOX[4], -56.0, -32.0, gap_n=(-49.0, -43.0))
    wall_seg(WW, A, rr, BOX[5], -80.0, -56.0, ragged=-1)
    wall_seg(WW2, A, rr, BOX[6], -100.0, -80.0, broken=-1)
    wall_seg(WE, A, rr, BOX[8], 32.0, 56.0)
    wall_seg(WE, A, rr, BOX[9], 56.0, 80.0, ragged=1)
    wall_seg(WE, A, rr, BOX[10], 80.0, 96.0, broken=1)
    top4, rise = BOX[4]["y1"], 0.7
    L = 0
    while top4 - rise * (L + 1) > surf(-46.0, 4.0 + L + 1) + 0.2:
        L += 1
    for ya in range(0, L, 4):
        y0_, y1_ = 4.0 + ya, 4.0 + min(ya + 4, L)
        zbot = top4 - rise * (y1_ - 4.0)  # the lowest tread bottom over this block
        zb = surf(-46.0, y0_) - 3.0
        if zbot > zb + 0.5:
            ashlar(WW, rr, y0_, y1_, -46.0, 6.0, zb, zbot, along_x=False)
        for i in range(ya, min(ya + 4, L)):
            z1 = top4 - rise * i
            bx(WW, -46.0, 4.0 + i + 0.5, max(zbot, zb), 6.0, 1.0 - GAP, z1 - max(zbot, zb), bev=0.06)
    print("FORT_STAIR", "run", L, "top", round(top4, 2), "foot", round(top4 - rise * L, 2), flush=True)

    # The ruined second tower at the west end: a hollow stump on its plinth, standing highest on its wall side.
    b = BOX[7]
    zt7 = b["hi"] + SURF + 3.2
    plinth_sq(WW2, rr, -108.0, 0.0, 16.0, 16.0, b["lo"] - 4.0, zt7)
    rj = {}

    def ruin(face, z):
        f = (z - zt7) / max(b["y1"] - zt7, 1.0)
        j = rj.setdefault((face, round(z, 1)), rr.uniform(-1.2, 1.2))
        if face == "W":
            return (-8.0, 8.0 - f * 14.0 + j) if f < 0.6 else None
        if face == "E":
            return (-8.0, 8.0 - max(0.0, f - 0.8) * 30.0 + (j if f > 0.8 else 0.0))
        return (-116.0 + f * 10.0 + j, -100.0) if f < 0.97 else None

    shell(WW2, rr, -108.0, 0.0, 16.0, 16.0, zt7, b["y1"], t=2.4, clip=ruin, solid=False)
    bx(WW2, -108.0, 0.0, zt7 - 1.0, 11.3, 11.3, 2.0, bev=0.0)
    debris(R, rr, 22, -118.0, -4.0, 14.0, 26.0)
    debris(R, rr, 12, -92.0, -9.0, 16.0, 8.0)
    debris(R, rr, 14, 98.0, -2.0, 10.0, 22.0)

    # ---- The heap: the east tower's upper courses and crown, against its foot and over the road shoulder. A dark rubble mound sized to
    # the lost masonry, ashlar blocks on it, the crown's pieces in it (merlons, corbels, a parapet chunk, a cordon stone, joists).
    def m(x, y):
        return (16.0 * math.exp(-((x - 27.0) / 13.0) ** 2 - ((y + 13.0) / 12.0) ** 2)
                + 3.0 * math.exp(-((x - 21.0) / 6.0) ** 2 - ((y + 6.0) / 4.0) ** 2))

    mound(A, rr, 8.0, 52.0, -38.0, -6.0, m)
    for _ in range(200):
        x, y = rr.gauss(27.0, 8.0), rr.gauss(-13.0, 7.0)
        x, y = min(max(x, 10.0), 48.0), min(max(y, -34.0), -7.0)
        k = rr.uniform(0.6, 1.1)
        tumble(R, rr, x, y, surf(x, y) + m(x, y) + 0.05 * k, 4.6 * k, 2.4 * k, 2.2 * k)
    for _ in range(14):  # spill over the road shoulder
        x, y = rr.uniform(9.0, 15.5), rr.uniform(-24.0, -3.0)
        k = rr.uniform(0.5, 0.85)
        tumble(R, rr, x, y, surf(x, y) + 0.1 * k, 4.6 * k, 2.4 * k, 2.2 * k)
    for x, y in ((18.0, -20.0), (34.0, -24.0), (24.0, -9.0), (40.0, -12.0), (29.0, -30.0), (15.0, -8.0)):
        K = bmesh.new()  # fallen merlons, most still near upright so their stepped heads read
        bx(K, 0.0, 0.0, -2.4, 2.8, 1.2, 1.2, bev=0.1)
        kungura(K, 0.0, 0.0, -1.2)
        placed_piece(R, K, x, y, surf(x, y) + m(x, y) + 0.4, (rr.uniform(0.25, 0.7), rr.uniform(-0.3, 0.3), rr.uniform(0, 6.28)))
    for x, y in ((30.0, -6.5), (38.0, -16.0), (14.5, -12.0), (26.0, -28.0)):
        K = bmesh.new()
        for k, p in enumerate((0.9, 1.8, 2.6)):
            bx(K, 0.0, -p / 2, -1.8 + 1.2 * k, 1.5, p + 0.4, 1.2 - GAP, bev=0.1, jag=0.08)
        placed_piece(R, K, x, y, surf(x, y) + m(x, y) + 0.5, (rr.uniform(-1.2, 1.2), rr.uniform(-0.6, 0.6), rr.uniform(0, 6.28)))
    K = bmesh.new()  # a chunk of the crown parapet, still bonded
    for zz, hh, kk in ((0.0, 1.2, 0), (1.2, 1.2, 1)):
        course(K, rr, -4.0, 4.0, 0.0, 1.4, zz - 1.2, hh, kk, L=3.6, jag=0.1)
    kun_row(K, -3.6, 3.6, 0.0, 1.2, t=1.4)
    placed_piece(R, K, 33.0, -19.0, surf(33.0, -19.0) + m(33.0, -19.0) + 0.6, (0.45, 0.2, 0.7))
    K = bmesh.new()
    bx(K, 0.0, 0.0, -0.6, 7.0, 2.0, 1.2, bev=0.14, jag=0.1)
    placed_piece(A, K, 20.0, -15.0, surf(20.0, -15.0) + m(20.0, -15.0) + 0.3, (0.3, 0.5, 2.2))
    for x, y, rot in ((31.0, -10.0, (0.0, 0.55, 0.4)), (23.0, -22.0, (0.35, -0.3, 2.0))):
        J = bmesh.new()
        bx(J, 0.0, 0.0, -0.45, 9.0, 0.9, 0.9, mode="timber", bev=0.08, jag=0.08)
        placed_piece(T, J, x, y, surf(x, y) + m(x, y) + 0.8, rot)

    obj(NAME, "TowerW", W1, MATS["Amb_Stone"])
    obj(NAME, "TowerWTop", W2, MATS["Amb_Stone"])
    obj(NAME, "TowerE", E, MATS["Amb_Stone"])
    obj(NAME, "Gate", G, MATS["Amb_Stone"])
    obj(NAME, "WallW", WW, MATS["Amb_Stone"])
    obj(NAME, "WallWEnd", WW2, MATS["Amb_Stone"])
    obj(NAME, "WallE", WE, MATS["Amb_Stone"])
    obj(NAME, "Rubble", R, MATS["Amb_Stone"])
    obj(NAME, "Arches", A, MATS["Amb_StoneDark"])
    obj(NAME, "Timber", T, MATS["Amb_Timber"])


BUILD = [(NAME, toll_fort)]


def terrain(ground):
    """The site's drawn ground as a render-only mesh (not exported), in the Ground material."""
    nx, nz, st = _G["nx"], _G["nz"], _G["step"]
    bm = bmesh.new()
    V = [[bm.verts.new((_G["x0"] + i * st, -(_G["z0"] + j * st), _G["h"][j][i] + SURF)) for i in range(nx)] for j in range(nz)]
    for j in range(nz - 1):
        for i in range(nx - 1):
            bm.faces.new((V[j][i], V[j + 1][i], V[j + 1][i + 1], V[j][i + 1]))  # wound to face up (y falls as j rises)
    me = bpy.data.meshes.new("SiteGround")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(ground.data.materials[0])
    o = bpy.data.objects.new("SiteGround", me)
    bpy.context.scene.collection.objects.link(o)
    return o


def vignette_fort():
    sc, cam = bpy.context.scene, bpy.context.scene.camera
    ground, fig = bpy.data.objects["Ground"], bpy.data.objects["Ref_Figure_5.5studs"]
    ground.scale, ground.location = (1200, 1200, 1), Vector((0, 0, -40.0))  # far plain under the site ground
    terrain(ground)
    fig.hide_render = False
    eye0 = surf(0.0, -70.0) + 5.0
    shots = [
        ((2.0, -30.0), Vector((-175.0, -200.0, 34.0)), Vector((-12.0, 0.0, 20.0)), 28.0, "fort_A4_3q.png"),
        ((2.0, -30.0), Vector((0.0, -240.0, 16.0)), Vector((-4.0, 0.0, 26.0)), 28.0, "fort_A4_road.png"),
        ((2.0, -30.0), Vector((-110.0, -590.0, 30.0)), Vector((-8.0, 0.0, 22.0)), 50.0, "fort_A4_600.png"),
        ((14.0, -30.0), Vector((82.0, -88.0, 22.0)), Vector((25.0, -8.0, 18.0)), 30.0, "fort_A4_heap.png"),
        ((-6.0, 2.0), Vector((5.0, -40.0, surf(5.0, -40.0) + 5.5)), Vector((-2.0, 10.0, 12.0)), 20.0, "fort_A4_passage.png"),
        ((3.0, -50.0), Vector((0.0, -70.0, eye0)), Vector((0.0, 0.0, 20.0)), 14.6, "fort_A4_eye.png"),
        ((-40.0, 34.0), Vector((-140.0, 130.0, 42.0)), Vector((-40.0, 0.0, 10.0)), 30.0, "fort_A4_north.png"),
    ]
    for (fx, fy), eye, aim, lens, out in shots:
        clear_put()
        put(NAME, 0, 0, 0)
        fig.location = (fx, fy, surf(fx, fy))
        shoot(sc, cam, eye, aim, lens, CAP / out, res=(1280, 720))


prep()
for d in (OUT, UP, CAP, PARTS):
    d.mkdir(parents=True, exist_ok=True)
built_mats()
(PARTS / f"{FAMILY}_parts_list.json").write_text(json.dumps(PARTS_LIST, indent=2) + "\n")
run_family(BUILD)
bad = check_parts()
if not NORENDER:
    vignette_fort()
print("AQ_PARTS_BAD", bad, flush=True)

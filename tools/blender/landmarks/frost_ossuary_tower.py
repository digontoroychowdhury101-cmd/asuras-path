"""Frostmere basin hero: Frost_OssuaryBellTower, the silent Ossuary bell tower over Baize's court (creator approved the colossal massing, 4 Dec 2026).

  "C:/Program Files/Blender Foundation/Blender 5.3/blender" -b --python tools/blender/landmarks/frost_ossuary_tower.py

Matches the approved massing (tools/blender/landmarks/frostmere_colossal_massing.py, captures/frostmere-colossal): Ossuary masonry, 340 studs from the
court floor to the finial, the court face 32 in front of the shaft centre (world x -1884 with the centre at -1852), ice heaped on the fall side to two
thirds of the height and thinning round the front. Replaces the rejected pagoda (Frost_BellTower_Iced, 84 tall), which stays in the kit unplaced.

Kit frame (frostmere_common): 1 BU = 1 stud, Z up, the shaft centre on the court floor at the origin, the court face toward -Y (Roblox +Z).
Revised 4 Dec 2026 after the creator's review ("all of the above"): more colossal, darker and grimmer, more frozen, more ossuary ornament.
  - Plinth z 0..28, 152 wide, battered and rusticated in six set-back courses, its front 72 ahead of the shaft centre (the kit's frontmost face; it is
    placed at world x -1884) and running back 100 under the ice. A broken parapet rings the snow terrace; fallen blocks lie on it and along the flanks.
    The porch is a pointed recess (18 wide, 10 deep): an ossuary wall of skulls and bone ends, and the mourning bell, lip 9 above the floor.
    Over it a steep gable with a great skull on crossed femurs and skulls along both rakes; six lantern niches in the court face.
  - Three shaft stages (92, 76, 58 tall; 80, 68, 56 wide). Paired corner buttresses with flared, snow-capped feet on the lower two, femur ribs bound
    up the open faces' buttresses, lancets ringed with skulls on the court face and frozen solid on the flanks, rimed band courses, a bone frieze and a
    corbel table with corbels lost. Frozen cascades hang from every eave (none in front of the court-face lancets).
  - The belfry (54 wide, 54 tall) on heavy corner piers, open on four sides, the great bronze bell (lip radius 11.5). Neither bell has a clapper (the
    player brings it). Then the stepped crown and a bronze finial at 340.
Sub-meshes are split by section and material so each stays under 18k triangles and each collides on its own in Roblox.
New maps: Oss_Stone, Oss_StoneBase (the plinth), Oss_StoneDark and Oss_Bone (a frieze row, a skull face and plain bone in one atlas) at 2048, Oss_Bronze and Oss_Ice 1024, Oss_Bell (the bell bodies, unwrapped once) 2048, Oss_Void and Oss_Glow 256.
The snow reuses the Frostmere kit's Frost_Snow. The plinth's lantern niches hold Glow_Lanterns; the game adds the lights.
"""
from pathlib import Path

FAMILY = "ossuary"
__file__ = str(Path(__file__).resolve().parents[1] / "overworld" / "frostmere_common.py")  # the kit helpers resolve their siblings and ROOT from __file__
exec(compile(Path(__file__).read_text(encoding="utf-8"), "frostmere_common.py", "exec"), globals())

NAME = "Frost_OssuaryBellTower"
TOP = 340.0
STAGES = [(80.0, 92.0), (68.0, 76.0), (56.0, 58.0)]  # (width, height); stage 0 stands on the plinth at z 28
PLINTH_H = 28.0
BELFRY_W, BELFRY_H = 54.0, 54.0
EAVE = [11.0, 10.0, 9.0]  # cornice overhang per stage
WALL_T = [8.0, 7.0, 6.0]  # shaft wall thickness per stage: the shaft is hollow, its interior half-widths 32, 27 and 22
STAIR_R0, STAIR_R1, STAIR_STEPS, STAIR_DA = 4.5, 20.0, 261, math.radians(10.0)  # newel and outer radius, steps, turn per step (36 to a turn)
STAIR_A0 = -math.pi / 2  # the first step faces the corridor from the porch (-Y); 261 steps of 10 degrees end facing +X, the belfry floor's exit
WELL = 21.0  # half-width of the stair well through the stage tops and the belfry floor
GREAT, MOURN = "Frost_OssuaryGreatBell", "Frost_OssuaryMourningBell"
BELLS = {}  # filled by tower(): each bell's pivot (kit frame) and swing axis, written to parts/ossuary_bells.json


# ------------------------------------------------------------------------------------------ maps
def ashlar(n, tile_studs, rows, base, seed, joint_px, chamfer_px, tone=0.12, grime=0.35, cracks=0.6, moss=0.3, hoar=0.18):
    """Tileable coursed ashlar: `rows` courses in the tile, blocks 5..10 studs long, recessed joints, chamfered arrises, rain grime, rime on upper arrises."""
    R = np.random.default_rng(seed)
    px = n / tile_studs
    rh = n // rows
    yy, xx = np.mgrid[0:n, 0:n]
    row = yy // rh
    fy = (yy % rh).astype(float)
    hgt = np.zeros((n, n))
    tonemap = np.zeros((n, n))
    top_edge = np.zeros((n, n))
    for r in range(rows):
        ws, s = [], 0
        while s < n:
            w = int(R.uniform(5, 10) * px)
            ws.append(w)
            s += w
        ws[-1] -= s - n
        if ws[-1] < 3 * px and len(ws) > 1:
            ws[-2] += ws[-1]
            ws.pop()
        shift = int(R.uniform(0, n))
        edges = np.cumsum([0] + ws)
        m = row == r
        xs = (xx[m] + shift) % n
        k = np.searchsorted(edges, xs, side="right") - 1
        x0, x1 = edges[k], edges[k + 1]
        dxe = np.minimum(xs - x0, x1 - 1 - xs).astype(float)
        dye = np.minimum(fy[m], rh - 1 - fy[m])
        d = np.minimum(dxe, dye)
        prof = np.clip((d - joint_px) / chamfer_px, 0, 1)
        hgt[m] = prof * (0.75 + 0.25 * np.clip((d - joint_px) / (chamfer_px * 4), 0, 1))
        tones = R.uniform(1 - tone, 1 + tone, len(ws))
        tonemap[m] = tones[k] * (d > joint_px)
        top_edge[m] = np.exp(-np.clip(rh - 1 - fy[m] - joint_px, 0, None) / (chamfer_px * 1.5)) * (d > joint_px)
    f1, f2, pit = field(n, 1.5, seed + 1), field(n, 0.6, seed + 2), field(n, 0.3, seed + 3)
    rain = np.clip((field(n, 1.7, seed + 4, 4.0) - 0.4) * 0.5, 0, 1)  # broad, soft runs (narrow ones read as stripes)
    age = field(n, 2.2, seed + 5)  # large patches of older, darker stone
    cr = np.abs(field(n, 0.8, seed + 6))
    crack = np.exp(-(cr / 0.035) ** 2) * (field(n, 1.6, seed + 7) > 0.45) * cracks  # frost cracks, in patches
    joint = tonemap == 0
    c = np.array(base) * np.where(joint[..., None], 0.45, tonemap[..., None]) * (0.92 + 0.06 * f1[..., None])
    c = c * (1 - grime * rain[..., None]) + np.array([0.12, 0.11, 0.10]) * grime * rain[..., None] * 0.5
    c = c * (1 + 0.09 * age[..., None]) * (1 - 0.6 * crack[..., None])
    mo = np.clip((field(n, 2.2, seed + 8) - 0.5) * 0.9, 0, 1) * moss  # dark moss in broad patches
    c = c * (1 - mo[..., None]) + np.array([0.15, 0.18, 0.12]) * mo[..., None]
    ho = np.clip((field(n, 2.4, seed + 9) - 1.0) * 0.8, 0, 1) * hoar  # hoarfrost crust in broad patches (a fine field read as speckle)
    c = c + (np.array([0.84, 0.88, 0.93]) - c) * ho[..., None]
    c = c * np.where(pit[..., None] > 1.7, 0.72, 1.0)
    c = c + (np.array([0.86, 0.90, 0.96]) - c) * (0.55 * top_edge[..., None])
    h = hgt * 0.6 + 0.05 * f1 + 0.025 * f2 - 0.06 * np.clip(pit - 1.5, 0, 2) - 0.2 * crack
    rough = np.where(joint, 0.96, 0.8 + 0.07 * f2 - 0.12 * top_edge) + 0.08 * mo - 0.15 * ho
    return c, h, rough


def stone_maps():
    c, h, r = ashlar(2048, 32.0, 8, (0.60, 0.56, 0.49), 6101, 7, 10, grime=0.45, cracks=0.8)
    mk("Oss_Stone", c, h, r, 6.0)
    c, h, r = ashlar(2048, 32.0, 8, (0.42, 0.39, 0.34), 6105, 8, 11, tone=0.15, grime=0.6, cracks=1.0, moss=0.5, hoar=0.15)
    mk("Oss_StoneBase", c, h, r, 7.0)
    c, h, r = ashlar(2048, 16.0, 8, (0.38, 0.35, 0.31), 6111, 6, 9, tone=0.08, grime=0.3, cracks=0.5, moss=0.2)  # warm, to sit with the bone stone
    mk("Oss_StoneDark", c, h, r, 6.0)
    n = 256
    v = 0.03 + 0.01 * field(n, 1.0, 6121)
    mk("Oss_Void", np.repeat(v[..., None], 3, 2) * np.array([1.0, 1.0, 1.15]), v, np.full((n, n), 1.0), 1.0)
    g = np.linspace(-1, 1, 256)
    gv, gu = np.meshgrid(g, g, indexing="ij")
    gl = np.clip(1 - np.sqrt(gu ** 2 + gv ** 2) * 0.8, 0, 1)[..., None]
    mk("Oss_Glow", np.array([0.85, 0.38, 0.08]) * (1 - gl) + np.array([1.0, 0.86, 0.55]) * gl, np.full((256, 256), 0.5), np.full((256, 256), 0.4), 1.0)


def oss_ice():
    """Old glacier ice: pale, milky blue, white frost runs down the flutes, bluer deep in the hollows (the kit's Frost_Ice read toy-cyan at this size)."""
    n = 1024
    f1, runs, deep = field(n, 1.3, 6151), field(n, 1.0, 6152, 8.0), field(n, 1.9, 6153)
    frost = np.clip((runs - 0.3) * 0.9, 0, 1)
    col = np.array([0.66, 0.79, 0.88]) * (0.94 + 0.05 * f1[..., None])
    col = col * (1 - 0.3 * np.clip(-deep, 0, 1)[..., None]) + np.array([0.30, 0.52, 0.70]) * 0.3 * np.clip(-deep, 0, 1)[..., None]
    col = col + (np.array([0.93, 0.96, 0.99]) - col) * frost[..., None] * 0.8
    mk("Oss_Ice", col, 0.5 + 0.08 * f1 + 0.05 * runs, 0.18 + 0.45 * frost + 0.06 * f1, 3.0)


def _skull(u, v, cx, cy, s):
    """Height, dark mask and silhouette of a skull face drawn at (cx, cy) with half-width s, in pixels; u, v pixel grids. Skull y runs -1.04..1.3."""
    x, y = (u - cx) / s, (v - cy) / s
    cran = np.clip(1 - x ** 2 - ((y - 0.25) / 1.05) ** 2, 0, 1)
    jaw = np.clip(1 - (x / 0.62) ** 2 - ((y + 0.62) / 0.42) ** 2, 0, 1)
    cheek = np.clip(1 - (x / 0.86) ** 2 - ((y + 0.1) / 0.5) ** 2, 0, 1)
    body = np.maximum(np.maximum(np.sqrt(cran), np.sqrt(jaw) * 0.85), np.sqrt(cheek) * 0.9)
    eye = np.zeros_like(x)
    for ex in (-0.38, 0.38):
        eye = np.maximum(eye, np.clip(1 - ((x - ex) / 0.27) ** 2 - ((y - 0.06) / 0.24) ** 2, 0, 1))
    nose = np.clip(1 - np.abs(x) / 0.12 - np.clip((y + 0.18) / 0.26, 0, None) - np.clip(-(y + 0.36) / 0.02, 0, None), 0, 1)
    teeth = ((np.abs(y + 0.55) < 0.12) & (np.abs(x) < 0.44)) * (np.abs(np.sin(x * 26)) > 0.25)
    dark = np.clip(np.sqrt(eye) * 1.4 + nose * 1.6, 0, 1)
    h = body * 0.9 - dark * 0.8 - teeth * 0.08
    return h, dark, body > 0.02


SK_S = 440.0 / 2048  # the projected skull face's half-width in UV


def bone_maps():
    """Oss_Bone atlas: top half a frieze row (4 skulls in pointed niches with crossed bones between), bottom-left a skull face for front-projected
    skulls, bottom-right plain bone."""
    n = 2048
    v, u = np.mgrid[0:n, 0:n].astype(float)
    f1, f2, pit = field(n, 1.6, 6131), field(n, 0.8, 6132), field(n, 0.25, 6133)
    h = 0.5 + 0.06 * f1 + 0.03 * f2 - 0.05 * np.clip(pit - 1.5, 0, 2)
    dark = np.zeros((n, n))
    top = v >= 1024
    vy = v - 1024
    for k in range(4):
        cx = (k + 0.5) * 512
        nx = (u - cx) / 190
        ny = (vy - 120) / 700
        apex = 1 - np.abs(nx) ** 1.6
        niche = top & (np.abs(nx) < 1) & (ny > 0) & (ny < 0.55 + 0.45 * apex)
        h[niche] -= 0.35
        dark[niche] = np.maximum(dark[niche], 0.55)
        sh, sd, sm = _skull(u, vy, cx, 470, 150)
        m = top & sm
        h[m] = 0.18 + 0.55 * sh[m]
        dark[m] = sd[m]
        bx_ = (k + 1) * 512 % n
        for sgn in (-1, 1):  # crossed bones between the niches
            t = (u - bx_) * 0.7071 + sgn * (vy - 512) * 0.7071
            s = -(u - bx_) * sgn * 0.7071 + (vy - 512) * 0.7071
            dist = np.abs(s)
            mm = top & (((np.abs(t) < 260) & (dist < 26)) | ((np.abs(np.abs(t) - 260) < 40) & (dist < 52)))
            h[mm] = 0.25 + 0.4 * np.sqrt(np.clip(1 - (dist[mm] / 52) ** 2, 0, 1))
            dark[mm] = 0
    h[top & ((vy < 60) | (vy > 964))] += 0.15
    sh, sd, sm = _skull(u, v, 512, 512, 440)
    q = (u < 1024) & (v < 1024)
    h[q] = np.where(sm[q], 0.2 + 0.7 * sh[q], 0.2)
    dark[q] = np.where(sm[q], sd[q], 0.3)
    col = np.array([0.68, 0.62, 0.51]) * (0.9 + 0.07 * f1[..., None]) * (1 - 0.82 * dark[..., None])
    grime = np.clip((field(n, 1.2, 6134, 10.0) - 0.2) * 0.5, 0, 1)
    col = col * (1 - 0.5 * grime[..., None]) + np.array([0.18, 0.15, 0.10]) * 0.5 * grime[..., None]
    col = col * np.where(pit[..., None] > 1.8, 0.75, 1.0)
    mk("Oss_Bone", col, h, 0.72 + 0.1 * f2 + 0.2 * dark, 7.0)


def frame_maps():
    """Oss_Iron (black wrought iron, rimed), Oss_Oak (old frozen oak for the bell frame) and Oss_Rope (hemp, darkened with age) at 512."""
    n = 512
    f1, f2 = field(n, 1.4, 6701), field(n, 0.8, 6702)
    mk("Oss_Iron", np.array([0.10, 0.10, 0.11]) * (0.85 + 0.15 * f1[..., None]) + 0.18 * np.clip(f2[..., None] - 0.9, 0, 1), 0.5 + 0.08 * f1,
       0.62 + 0.12 * f2, 3.0)
    grain = field(n, 0.9, 6711, 16.0)
    mk("Oss_Oak", np.array([0.22, 0.17, 0.12]) * (0.78 + 0.16 * grain[..., None] + 0.08 * f1[..., None]), 0.5 + 0.1 * grain, 0.78 + 0.06 * grain, 4.0)
    yy, xx = np.mgrid[0:n, 0:n]
    tw = 0.5 + 0.5 * np.sin((xx / n * 24 + yy / n * 24) * math.pi)
    mk("Oss_Rope", np.array([0.40, 0.33, 0.23]) * (0.6 + 0.4 * tw[..., None]) * (0.9 + 0.08 * f2[..., None]), 0.3 + 0.4 * tw, np.full((n, n), 0.92), 5.0)


# Aged dark bronze, no verdigris (creator, 4 Dec: "not sure why there's random green"): a warm brown-gold cast body, near-black
# tarnish in what weather and hands never reach, and the metal worn bright where it is struck, pulled or brushed.
BRZ_BASE, BRZ_TARNISH, BRZ_WORN = np.array([0.36, 0.24, 0.12]), np.array([0.12, 0.085, 0.055]), np.array([0.56, 0.41, 0.22])


def bronze_compose(name, T, W, h, tint, k):
    """T tarnish and W wear (0..1), h height for the normal map, tint a small per-texel tone; writes the four maps of `name`."""
    T, W = np.clip(T, 0, 1), np.clip(W, 0, 1)
    col = BRZ_BASE * tint[..., None]
    col = col * (1 - T[..., None]) + BRZ_TARNISH * T[..., None]
    col = col * (1 - W[..., None]) + BRZ_WORN * W[..., None]
    material(name, save(name + "_Color", col), save(name + "_Roughness", np.clip(0.44 + 0.24 * T - 0.20 * W, 0, 1), True),
             save(name + "_Normal", nmap(h, 3.0), True), save(name + "_Metal", np.clip(0.92 - 0.30 * T + 0.08 * W, 0, 1), True))


def bronze_maps():
    """Oss_Bronze, tiled: the finial, the porch rail and the bell fittings. Tarnish in mottled patches, worn bright on the high spots."""
    n = 1024
    f1, f2, f3 = field(n, 1.5, 6141), field(n, 1.1, 6142, 6.0), field(n, 0.8, 6143)
    T = np.clip((f2 * 0.6 + f1 * 0.3 - 0.3) * 0.8, 0, 1) * 0.8
    W = np.clip((f1 - 1.2) * 0.8, 0, 1) * 0.6
    bronze_compose("Oss_Bronze", T, W, 0.5 + 0.06 * f1 + 0.03 * T, 0.92 + 0.08 * f3, 3.0)


BELL_PROFILE = ([(0.02, 1.0), (0.50, 1.0), (0.60, 0.95), (0.60, 0.80), (0.63, 0.60), (0.70, 0.40), (0.82, 0.20), (0.94, 0.08), (1.0, 0.02), (1.0, 0.0)],
                [(0.89, 0.0), (0.86, 0.06), (0.75, 0.18), (0.62, 0.38), (0.55, 0.60), (0.52, 0.80), (0.44, 0.92), (0.02, 0.93)])
BELL_HR = (24.0, 11.5)  # the great bell; the mourning bell's proportions differ by a few percent, so the same map fits both


def bell_fracs():
    """Each profile point's share of the closed profile's length: the bell body's v (lathe_bell unwraps it once, 0 at the crown, 1 back at it)."""
    H, R = BELL_HR
    pts = [(r * R, z * H) for r, z in BELL_PROFILE[0] + BELL_PROFILE[1]]
    acc = [0.0]
    for (r0, z0), (r1, z1) in zip(pts, pts[1:] + pts[:1]):
        acc.append(acc[-1] + math.hypot(r1 - r0, z1 - z0))
    return [a / acc[-1] for a in acc], acc[-1]


def bell_maps():
    """Oss_Bell, the bell bodies at 2048: u once round, v down the outside, over the lip and up the inside. Cast mouldings (two rings at the
    shoulder, two over the sound bow, one at the lip) stand proud and are worn bright on top with tarnish in their feet; the lip and the
    clapper's strike ring are polished; the inside is dark; tarnish runs down the outside from the shoulder."""
    n = 2048
    fr, total = bell_fracs()
    v = (np.arange(n) + 0.5) / n
    lerp = lambda a, b, t: fr[a] + (fr[b] - fr[a]) * t
    g = lambda c, w: np.exp(-((v - c) / w) ** 2)
    w = 0.45 / total  # a moulding about 0.9 studs wide on the great bell
    rings = [lerp(2, 3, 0.35), lerp(2, 3, 0.62), lerp(5, 6, 0.22), lerp(5, 6, 0.42), lerp(7, 8, 0.45)]
    h1 = sum(g(c, w) for c in rings)
    feet = sum(g(c - 1.7 * w, 0.6 * w) + g(c + 1.7 * w, 0.6 * w) for c in rings)
    inside = np.clip((v - fr[11]) / max(fr[12] - fr[11], 1e-6), 0, 1)
    T1 = 0.80 * inside + 0.35 * (v < fr[1]) + 0.25 * g(fr[3], 2 * w) + 0.55 * feet
    W1 = (0.7 * h1 + 0.8 * np.clip(g(fr[9], 0.9 * w) + g(fr[10], 0.9 * w) + 0.6 * g(fr[8], 0.8 * w), 0, 1) + 0.35 * g(lerp(10, 11, 0.7), 1.6 * w)
          + 0.35 * g(fr[2], 1.2 * w))
    f1, f2, f3 = field(n, 1.4, 6151), field(n, 1.2, 6152, 3.0), field(n, 0.9, 6153)
    outer = (v < fr[9])[:, None]
    streak = np.clip((f2 * 0.7 - 0.45) * 0.9, 0, 1) * outer * 0.3  # faint runs down the outside
    mottle = np.clip((f1 * 0.5 - 0.1) * 0.7, 0, 1) * 0.45
    T = np.clip(T1[:, None] + streak + mottle - 0.6 * W1[:, None], 0, 1)
    W = np.clip(W1[:, None] * (0.85 + 0.15 * np.clip(f3, -1, 1)), 0, 1)
    bronze_compose("Oss_Bell", T, W, 0.5 + 0.16 * h1[:, None] + 0.02 * f1, 0.92 + 0.08 * f3, 3.0)


# ------------------------------------------------------------------------------------------ geometry helpers
def boxuv(bm, faces, uvs, off):
    uvl = bm.loops.layers.uv.verify()
    for f in faces:
        f.normal_update()
        a = max(range(3), key=lambda i: abs(f.normal[i]))
        ua, va = (0, 1) if a == 2 else ((1 - a), 2)
        for l in f.loops:
            c = l.vert.co
            l[uvl].uv = (c[ua] / uvs + off[0], c[va] / uvs + off[1])


def prism(bm, pts, ext, uvs=16.0):
    """Convex polygon (3D points in one plane) extruded by ext; world box-projected UVs."""
    a = [bm.verts.new(Vector(p)) for p in pts]
    b = [bm.verts.new(Vector(p) + ext) for p in pts]
    fs = [bm.faces.new(a), bm.faces.new(b[::-1])]
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        fs.append(bm.faces.new((a[i], a[j], b[j], b[i])))
    boxuv(bm, fs, uvs, (rng.random(), rng.random()))


def fpt(rz, W, t, z, d):
    """A point on face rz (0 = the court face, -Y; pi/2 = +X; pi = back; -pi/2 = -X) of a square of half-width W: t along the face, d out from it.
    On the +X face t = Y; on the -X face t = -Y."""
    c, s = math.cos(rz), math.sin(rz)
    x, y = t, -(W + d)
    return Vector((x * c - y * s, x * s + y * c, z))


def dvec(rz, d0, d1):
    return fpt(rz, 0, 0, 0, d1) - fpt(rz, 0, 0, 0, d0)


FACES = [0.0, math.pi / 2, math.pi, -math.pi / 2]
OPEN = [0.0, math.pi / 2, -math.pi / 2]  # the court face and the flanks; the back is under the ice


def fbox(bm, rz, W, t0, t1, z0, z1, d0, d1, bev=0.15, uvs=16.0, jag=0.0):
    """A bevelled box on face rz: t0..t1 along it, z0..z1, d0..d1 out from it."""
    p = fpt(rz, W, (t0 + t1) / 2, 0, (d0 + d1) / 2)
    bx(bm, p.x, p.y, z0, abs(t1 - t0), abs(d1 - d0), z1 - z0, rz=rz, bev=bev, uvs=uvs, jag=jag)


def frustum(bm, hw0, hw1, z0, h, uvs=16.0, cx=0.0, cy=0.0):
    """Square frustum, half-width hw0 at z0 to hw1 at z0 + h (a sloped cornice, a weathered cap)."""
    q = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    lo = [bm.verts.new(Vector((cx + sx * hw0, cy + sy * hw0, z0))) for sx, sy in q]
    hi = [bm.verts.new(Vector((cx + sx * hw1, cy + sy * hw1, z0 + h))) for sx, sy in q]
    fs = [bm.faces.new(lo[::-1]), bm.faces.new(hi)]
    for i in range(4):
        j = (i + 1) % 4
        fs.append(bm.faces.new((lo[i], lo[j], hi[j], hi[i])))
    boxuv(bm, fs, uvs, (rng.random(), rng.random()))


def arch(a, R, ring, n=8):
    """Pointed arch on a span of half-width a, radius R (>= a): inner and outer (ring thick) left-half points (t, dz) from the springing, apex last."""
    c = R - a
    th_i, th_o = math.acos(c / R), math.acos(c / (R + ring))
    inner = [(c - R * math.cos(th_i * i / n), R * math.sin(th_i * i / n)) for i in range(n + 1)]
    outer = [(c - (R + ring) * math.cos(th_o * i / n), (R + ring) * math.sin(th_o * i / n)) for i in range(n + 1)]
    return inner, outer


def arch_ring(bm, rz, W, a, R, ring, z0, d0, d1, n=8, uvs=16.0, t0=0.0):
    """Voussoirs of a pointed arch centred at t0 on face rz, standing d0..d1 out from it."""
    inner, outer = arch(a, R, ring, n)
    for sgn in (1, -1):
        for i in range(n):
            pts = [fpt(rz, W, t0 + sgn * t, z0 + z, d0) for t, z in (inner[i], inner[i + 1], outer[i + 1], outer[i])]
            prism(bm, pts, dvec(rz, d0, d1), uvs)


def spandrels(bm, rz, W, a, R, z0, ztop, d0, d1, n=8, uvs=16.0):
    """Infill between a pointed arch's intrados and a level top, d0..d1 (negative d is into the wall)."""
    inner, _ = arch(a, R, 0.0, n)
    for sgn in (1, -1):
        for i in range(n):
            (ta, za), (tb, zb) = inner[i], inner[i + 1]
            pts = [fpt(rz, W, sgn * ta, z0 + za, d0), fpt(rz, W, sgn * tb, z0 + zb, d0), fpt(rz, W, sgn * tb, ztop, d0), fpt(rz, W, sgn * ta, ztop, d0)]
            prism(bm, pts, dvec(rz, d0, d1), uvs)


def spandrels_at(bm, rz, W, a, R, z0, ztop, d0, d1, t0, n=8, uvs=16.0):
    """spandrels() centred at t0 along the face."""
    inner, _ = arch(a, R, 0.0, n)
    for sgn in (1, -1):
        for i in range(n):
            (ta, za), (tb, zb) = inner[i], inner[i + 1]
            pts = [fpt(rz, W, t0 + sgn * ta, z0 + za, d0), fpt(rz, W, t0 + sgn * tb, z0 + zb, d0), fpt(rz, W, t0 + sgn * tb, ztop, d0),
                   fpt(rz, W, t0 + sgn * ta, ztop, d0)]
            prism(bm, pts, dvec(rz, d0, d1), uvs)


def pierced_wall(bm, rz, W, t_lo, t_hi, z0, z1, d0, d1, openings, uvs=32.0):
    """A wall on face rz (t_lo..t_hi, z0..z1, d0..d1) with pointed openings [(t centre, half-width, arch radius, sill z, springing z)] cut clean
    through it: piers between them, a block under each sill and spandrels over each head."""
    t = t_lo
    for tc, a, R_, zs, sp in sorted(openings):
        fbox(bm, rz, W, t, tc - a, z0, z1, d0, d1, bev=0.0, uvs=uvs)
        fbox(bm, rz, W, tc - a, tc + a, z0, zs, d0, d1, bev=0.0, uvs=uvs)
        spandrels_at(bm, rz, W, a, R_, sp, z1, d0, d1, tc, n=8, uvs=uvs)
        t = tc + a
    fbox(bm, rz, W, t, t_hi, z0, z1, d0, d1, bev=0.0, uvs=uvs)


def ring_slab(bm, outer, hole, z0, h, uvs=16.0):
    """A square slab of half-width outer with a square hole of half-width hole through it."""
    w = outer - hole
    for sy in (-1, 1):
        bx(bm, 0, sy * (hole + w / 2), z0, 2 * outer, w, h, bev=0.0, uvs=uvs)
        bx(bm, sy * (hole + w / 2), 0, z0, w, 2 * hole, h, bev=0.0, uvs=uvs)


def frustum_ring(bm, hw0, hw1, hole, z0, h, uvs=16.0):
    """frustum() with a square hole of half-width hole straight through it (a sloped cornice round an open shaft)."""
    q = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    lo = [bm.verts.new(Vector((sx * hw0, sy * hw0, z0))) for sx, sy in q]
    hi = [bm.verts.new(Vector((sx * hw1, sy * hw1, z0 + h))) for sx, sy in q]
    il = [bm.verts.new(Vector((sx * hole, sy * hole, z0))) for sx, sy in q]
    ih = [bm.verts.new(Vector((sx * hole, sy * hole, z0 + h))) for sx, sy in q]
    fs = []
    for i in range(4):
        j = (i + 1) % 4
        fs.append(bm.faces.new((lo[i], lo[j], hi[j], hi[i])))
        fs.append(bm.faces.new((il[j], il[i], ih[i], ih[j])))
        fs.append(bm.faces.new((lo[j], lo[i], il[i], il[j])))
        fs.append(bm.faces.new((hi[i], hi[j], ih[j], ih[i])))
    boxuv(bm, fs, uvs, (rng.random(), rng.random()))


def band(bm, rz, W, half, z0, h, proj, tile_w):
    """A Bone frieze strip on face rz: a frieze row (4 niches) about every tile_w studs, the row's height mapped to the atlas's top half."""
    uvl = bm.loops.layers.uv.verify()
    before = set(bm.faces)
    fbox(bm, rz, W, -half, half, z0, z0 + h, -0.5, proj, bev=0.0)
    tiles = max(1, round(2 * half / tile_w))
    out = dvec(rz, 0, 1)
    for f in [f for f in bm.faces if f not in before]:
        f.normal_update()
        front = f.normal.dot(out) > 0.9
        for l in f.loops:
            c = l.vert.co
            t = c.x * math.cos(rz) + c.y * math.sin(rz)  # fpt's t
            fz = min(max((c.z - z0) / h, 0.0), 1.0)
            l[uvl].uv = ((t + half) / (2 * half) * tiles, 0.5 + 0.5 * fz) if front else (0.75 + 0.2 * (t + half) / (2 * half), 0.1 + 0.3 * fz)


SKULL_JSON = PARTS / "oss_skull.json"  # tools/blender/landmarks/ossuary_skull.py: the CC0 scan skull, baked onto game meshes
SCAN_SKULLS = SKULL_JSON.exists()
_SKULL = {}
SKULL_GROUP = {}  # id(bmesh) -> group name, set by tower(): which wall a skull belongs to
SKULL_SUBS = {}  # (group, variant) -> [bmesh]: split so each sub-mesh stays under 17k triangles
SKULL_MAT = {"Cranium": "Oss_Skull", "CraniumLo": "Oss_SkullLo", "Skull": "Oss_SkullJaw"}


def scan_skull(group, variant, x, y, z, s, rz, tilt):
    """One scan skull (cranium s studs tall, face toward -Y before rz) with its lowest point at z, added to its group's sub-mesh."""
    if not _SKULL:
        _SKULL.update(json.loads(SKULL_JSON.read_text(encoding="utf-8"))["variants"])
    d = _SKULL[variant]
    if (group, variant) not in SKULL_SUBS:
        SKULL_SUBS[(group, variant)] = [bmesh.new()]
    lst = SKULL_SUBS[(group, variant)]
    if len(lst[-1].faces) + len(d["tris"]) > 17000:
        lst.append(bmesh.new())
    bm = lst[-1]
    uvl = bm.loops.layers.uv.verify()
    m = Matrix.Rotation(rz, 3, "Z") @ Matrix.Rotation(tilt, 3, "X")
    zmin = min(v[2] for v in d["verts"])
    vs = [bm.verts.new(m @ Vector((v[0] * s, v[1] * s, (v[2] - zmin) * s)) + Vector((x, y, z))) for v in d["verts"]]
    for tri, uv in zip(d["tris"], d["uvs"]):
        try:
            f = bm.faces.new([vs[i] for i in tri])
        except ValueError:
            continue
        for l, (u, v) in zip(f.loops, uv):
            l[uvl].uv = (u, v)


def scan_maps():
    """Materials for the scan skulls from the maps ossuary_skull.py wrote."""
    for mat in SKULL_MAT.values():
        ims = []
        for suf, data in (("_Color", False), ("_Roughness", True), ("_Normal", True)):
            im = bpy.data.images.load(str(OUT / "maps" / f"{mat}{suf}.png"))
            im.name = mat + suf
            if data:
                im.colorspace_settings.name = "Non-Color"
            im.pack()
            ims.append(im)
        material(mat, *ims)


def skull(bm, x, y, z, s, rz=0.0, tilt=0.0, seg=(12, 8)):
    """A front-facing skull (cranium, the jaw lost) s studs tall; UVs front-projected onto the Oss_Bone skull face. Its base sits at z.
    With the scan skull built, a scan skull instead: the jawed one for the gable's great skull, the light cranium everywhere else."""
    if SCAN_SKULLS:
        scan_skull(SKULL_GROUP.get(id(bm), "Porch"), "Skull" if s >= 5.0 else "CraniumLo", x, y, z, s * (0.8 if s >= 5.0 else 1.0), rz, tilt)
        return
    uvl = bm.loops.layers.uv.verify()
    before = set(bm.faces)
    vs = bmesh.ops.create_uvsphere(bm, u_segments=seg[0], v_segments=seg[1], radius=0.5)["verts"]
    for v in vs:
        cx, cy, cz = v.co
        v.co = Vector((cx * (0.92 - 0.25 * max(0.0, -cz) ** 2) * s, cy * (0.9 if cy < 0 else 0.75) * s, (cz * 1.05 + (0.08 if cz > 0 else 0.0)) * s))
    zlo, zhi = -0.525 * s, 0.605 * s
    for f in [f for f in bm.faces if f not in before]:
        for l in f.loops:
            c = l.vert.co
            sy = -1.04 + (c.z - zlo) / (zhi - zlo) * 2.34
            l[uvl].uv = (0.25 + c.x / (0.46 * s) * SK_S, 0.25 + sy * SK_S)
    m = Matrix.Rotation(rz, 3, "Z") @ Matrix.Rotation(tilt, 3, "X")
    bmesh.ops.rotate(bm, verts=vs, cent=Vector((0, 0, 0)), matrix=m)
    bmesh.ops.translate(bm, verts=vs, vec=Vector((x, y, z - zlo)))


def bone_end(bm, x, y, z, r, length, uv0):
    """A long bone seen end-on in an ossuary course: a short cylinder from y back along +Y; UVs in the atlas's plain quadrant."""
    uvl = bm.loops.layers.uv.verify()
    before = set(bm.faces)
    bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=r * 1.1, radius2=r * 1.3, depth=length,
                          matrix=Matrix.Translation(Vector((x, y + length / 2, z))) @ Matrix.Rotation(math.pi / 2, 4, "X"))
    for f in [f for f in bm.faces if f not in before]:
        for l in f.loops:
            c = l.vert.co
            l[uvl].uv = (uv0[0] + 0.05 * (c.x - x) / r, uv0[1] + 0.05 * (c.z - z) / r)


def lathe_bell(bm, H, R, z_lip, x=0.0, y=0.0, seg=48, fit=None):
    """A hollow bell: crown at z_lip + H, lip radius R, no clapper; three canons on the crown (into `fit` when given). The body is unwrapped
    once round and once down its profile for Oss_Bell (bell_maps); its v runs 0 at the crown, down the outside, over the lip, up the inside."""
    prof = [(r * R, z * H) for r, z in BELL_PROFILE[0] + BELL_PROFILE[1]]
    total = sum(math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(prof, prof[1:] + prof[:1]))
    lathe(bm, prof, x=x, y=y, z0=z_lip, seg=seg, turns=1, uvs=total)
    bm = fit if fit is not None else bm
    for k in range(3):
        a = k * math.pi / 3
        pts = [Vector((x + math.cos(a) * R * 0.25 * s, y + math.sin(a) * R * 0.25 * s, z_lip + H - 0.1 + R * 0.32 * math.sin(math.pi * (s + 1) / 2)))
               for s in (-1, -0.5, 0, 0.5, 1)]
        tube(bm, pts, [R * 0.05] * 5, sides=6)


def ice_mass(bm, cx, cy, r, h, seed, lean=(0.0, 0.0), sides=44, rings=24, flutes=11, top=0.3, squash=(1.0, 1.0), uvs=24.0):
    """A fluted heap of old ice: rings of a wandering radius narrowing upward, the top leaning toward the tower, faceted (flat shaded)."""
    R = random.Random(seed)
    ph, sd = R.uniform(0, TAU), R.uniform(0, 100)
    uvl = bm.loops.layers.uv.verify()
    rows = []
    for j in range(rings + 1):
        f = j / rings
        z = -3.0 + (h + 3.0) * f
        rad = r * (1 - (1 - top) * f ** 1.3)
        ox, oy = cx + lean[0] * f * f, cy + lean[1] * f * f
        row = []
        for k in range(sides):
            a = TAU * k / sides
            m = 1 + 0.09 * math.sin(flutes * a + ph + 2.2 * f) + 0.22 * noise.noise(Vector((math.cos(a) * 1.6 + sd, math.sin(a) * 1.6, f * 3.5)))
            dz = 2.5 * noise.noise(Vector((a * 2, f * 5, sd))) if 0 < j < rings else 0.0
            row.append(bm.verts.new(Vector((ox + math.cos(a) * rad * m * squash[0], oy + math.sin(a) * rad * m * squash[1], z + dz))))
        rows.append(row)
    per = max(1, round(TAU * r / uvs))
    for j in range(rings):
        for k in range(sides):
            k2 = (k + 1) % sides
            fc = bm.faces.new((rows[j][k], rows[j][k2], rows[j + 1][k2], rows[j + 1][k]))
            for l, kk in zip(fc.loops, (k, k + 1, k + 1, k)):
                l[uvl].uv = (kk / sides * per, l.vert.co.z / uvs)
    tip = bm.verts.new(Vector((cx + lean[0] * 1.08, cy + lean[1] * 1.08, h + r * top * 0.5)))
    for k in range(sides):
        fc = bm.faces.new((rows[-1][k], rows[-1][(k + 1) % sides], tip))
        for l in fc.loops:
            l[uvl].uv = ((l.vert.co.x - cx) / uvs, (l.vert.co.y - cy) / uvs)
    fc = bm.faces.new(rows[0][::-1])
    for l in fc.loops:
        l[uvl].uv = ((l.vert.co.x - cx) / uvs, (l.vert.co.y - cy) / uvs)


def icicles(bm, rz, W, half, z, count, seed, lmax):
    R = random.Random(seed)
    for _ in range(count):
        t = R.uniform(-half, half)
        L = R.uniform(0.25, 1.0) ** 1.6 * lmax + 1.5
        p = fpt(rz, W, t, 0.0, R.uniform(-0.6, 0.2))
        cyl(bm, p.x, p.y, z - L, 0.05, R.uniform(0.35, 0.8) * (0.4 + L / lmax), L, seg=6, uvs=6.0)


# ------------------------------------------------------------------------------------------ the tower
def plain_uv(bm, faces):
    """Move the faces' UVs into the Oss_Bone atlas's plain-bone quadrant (long bones, ribs)."""
    uvl = bm.loops.layers.uv.verify()
    for f in faces:
        for l in f.loops:
            u, v = l[uvl].uv
            l[uvl].uv = (0.55 + 0.4 * (u % 1.0), 0.05 + 0.4 * (v % 1.0))


def femur(bm, p0, p1, r):
    """A long bone from p0 to p1 with knuckled ends (the ossuary's ribs and crossed bones)."""
    before = set(bm.faces)
    fr = [0.0, 0.035, 0.13, 0.5, 0.87, 0.965, 1.0]
    rad = [1.15, 1.45, 0.72, 0.6, 0.72, 1.45, 1.15]
    tube(bm, [p0.lerp(p1, f) for f in fr], [r * k for k in rad], sides=8)
    plain_uv(bm, [f for f in bm.faces if f not in before])


def ice_curtain(bm, x, y, ztop, L, rx, ry, rz, seed, sides=20, rings=12, uvs=16.0):
    """A frozen cascade hanging from an eave's lip: a fluted sheet rx wide along the face, ry deep, narrowing to a point L below."""
    R = random.Random(seed)
    sd, ph = R.uniform(0, 100), R.uniform(0, TAU)
    tan, out = Vector((math.cos(rz), math.sin(rz), 0)), Vector((math.sin(rz), -math.cos(rz), 0))
    uvl = bm.loops.layers.uv.verify()
    rows = []
    for j in range(rings + 1):
        f = j / rings
        sc = 1 - 0.88 * f ** 0.8
        z = ztop - L * f + (0.8 * noise.noise(Vector((f * 4, sd, 0))) if 0 < j < rings else 0.0)
        row = []
        for k in range(sides):
            a = TAU * k / sides
            m = 1 + 0.14 * math.sin(7 * a + ph + 3 * f) + 0.2 * noise.noise(Vector((math.cos(a) + sd, math.sin(a), f * 3)))
            p = Vector((x, y, z)) + tan * math.cos(a) * rx * sc * m + out * math.sin(a) * ry * sc * m
            row.append(bm.verts.new(p))
        rows.append(row)
    per = max(1, round(TAU * rx / uvs))
    for j in range(rings):
        for k in range(sides):
            k2 = (k + 1) % sides
            fc = bm.faces.new((rows[j][k], rows[j][k2], rows[j + 1][k2], rows[j + 1][k]))
            for l, kk in zip(fc.loops, (k, k + 1, k + 1, k)):
                l[uvl].uv = (kk / sides * per, l.vert.co.z / uvs)
    tip = bm.verts.new(Vector((x, y, ztop - L - 2.5)))
    for k in range(sides):
        fc = bm.faces.new((rows[-1][(k + 1) % sides], rows[-1][k], tip))
        for l in fc.loops:
            l[uvl].uv = (l.vert.co.x / uvs, l.vert.co.z / uvs)
    fc = bm.faces.new(rows[0])
    for l in fc.loops:
        l[uvl].uv = (l.vert.co.x / uvs, l.vert.co.y / uvs)


def tower():
    rng.seed(6200)
    R = random.Random(6200)
    S_plf, S_pls, S = bmesh.new(), bmesh.new(), [bmesh.new() for _ in STAGES]
    S_bel, S_cr = bmesh.new(), bmesh.new()
    T_pl, T_lo, T_mid, T_hi = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    VOID, BONE_P, BONE_F, BONE_W, BONE_R, BRZ = (bmesh.new() for _ in range(6))
    ICE_B, ICE_S, ICE_C, ICE_F, SNOW, GLOW = (bmesh.new() for _ in range(6))
    STAIR, IRON, OAK, ROPE = (bmesh.new() for _ in range(4))
    SKULL_GROUP.update({id(BONE_P): "Porch", id(BONE_W): "Windows"})
    SKULL_SUBS.clear()
    NICHES = (-62.0, -44.0, -26.0, 26.0, 44.0, 62.0)  # lantern niches in the plinth's court face

    # --- plinth: a battered, rusticated base 152 wide and 172 deep, 28 tall, a snow terrace on it in front of the shaft
    PW, PB, PF, H = 76.0, 100.0, -72.0, PLINTH_H
    pa, pR, pz, pd = 9.0, 12.5, 10.0, 10.0  # the porch: half-span, arch radius, springing, depth
    FW = -PF

    def side_span(rz, ext_front=0.0, inset=0.0):
        return (PF - ext_front + inset, PB) if rz > 0 else (-PB, -PF + ext_front - inset)

    HALL, CW, CH = 32.0, 4.0, 12.0  # the hall under the shaft (its walls run on up as the shaft's inner faces), the corridor's half-width and height

    def blk(x0, x1, y0, y1, z0=0.0, z1=H):
        bx(S_plf, (x0 + x1) / 2, (y0 + y1) / 2, z0, x1 - x0, y1 - y0, z1 - z0, bev=0.0, uvs=32)

    for sx in (-1, 1):  # the plinth's solid, with the hall, the porch recess and the corridor left open
        blk(*sorted((sx * HALL, sx * (PW - 1))), PF + 1, PB)
        blk(*sorted((sx * pa, sx * HALL)), PF + 1, -HALL)
        blk(*sorted((sx * CW, sx * pa)), PF + pd, -HALL)
    blk(-HALL, HALL, HALL, PB)
    blk(-CW, CW, PF + pd, -HALL, CH, H)
    for dz, pr in ((0.0, 2.6), (1.5, 1.8), (2.8, 1.0)):  # base moulding, stepped
        for t0, t1 in ((-PW - pr, -pa - 2.0), (pa + 2.0, PW + pr)):
            fbox(T_pl, 0.0, FW, t0, t1, dz, dz + 1.5, -1, pr, bev=0.12)
        for rz in (math.pi / 2, -math.pi / 2):
            fbox(T_pl, rz, PW, *side_span(rz, pr), dz, dz + 1.5, -1, pr, bev=0.12)
    for c in range(6):  # rusticated courses, each set back (the batter); a few blocks have fallen out
        z0, inset = 4.2 + c * 3.6, 0.55 * c
        for rz in OPEN:
            W = (FW if rz == 0.0 else PW) - inset
            span = (-PW + inset, PW - inset) if rz == 0.0 else side_span(rz, 0.0, inset)
            t = span[0]
            while t < span[1] - 0.5:
                L = min(R.uniform(6.0, 10.0), span[1] - t)
                gaps = ([(-pa - 2, pa + 2)] + ([(tc - 3.6, tc + 3.6) for tc in NICHES] if c < 4 else [])) if rz == 0.0 else []
                hit = next(((lo, hi) for lo, hi in gaps if t + L > lo and t < hi), None)
                if hit:
                    if t < hit[0] - 1.0:
                        L = hit[0] - t
                    else:
                        t = hit[1]
                        continue
                if R.random() > 0.06:
                    fbox(S_plf if rz == 0.0 else S_pls, rz, W, t + 0.2, t + L - 0.2, z0 + 0.2, z0 + 3.4, -0.5, 1.0 + R.uniform(-0.2, 0.3), bev=0.5, uvs=32)
                t += L
    for t0, t1 in ((-PW - 1.8, -pa - 2), (pa + 2, PW + 1.8)):  # cornice
        fbox(T_pl, 0.0, FW, t0, t1, H - 2.4, H, -1, 1.8, bev=0.2)
    for rz in (math.pi / 2, -math.pi / 2):
        fbox(T_pl, rz, PW, *side_span(rz, 1.8), H - 2.4, H, -1, 1.8, bev=0.2)
    S0 = STAGES[0][0] / 2  # the terrace's snow, round the shaft's foot (the shaft is open inside)
    for x0, x1, y0, y1 in ((-PW - 1.3, PW + 1.3, PF - 0.5, -S0), (-PW - 1.3, PW + 1.3, S0, PB + 0.5), (-PW - 1.3, -S0, -S0, S0), (S0, PW + 1.3, -S0, S0)):
        bx(SNOW, (x0 + x1) / 2, (y0 + y1) / 2, H, x1 - x0, y1 - y0, 1.0, bev=0.4, jag=0.5, uvs=12)
    for rz in OPEN:  # a parapet round the terrace, broken in places
        W = FW if rz == 0.0 else PW
        span = (-PW, PW) if rz == 0.0 else side_span(rz)
        t = span[0]
        while t < span[1] - 1.0:
            L = min(8.0, span[1] - t)
            if rz == 0.0 and t + L > -pa - 12 and t < pa + 12:  # the portal's gable stands here
                t = pa + 12
                continue
            r = R.random()
            if r > 0.14:
                top = H + 1.0 + (3.6 if r > 0.3 else R.uniform(1.0, 2.6))
                fbox(T_pl, rz, W, t + 0.1, t + L - 0.1, H + 0.6, top, -3.0, -0.6, bev=0.25, jag=(0.0 if r > 0.3 else 0.8))
                if r > 0.3:
                    fbox(T_pl, rz, W, t, t + L, top, top + 0.8, -3.3, -0.3, bev=0.2)
                    fbox(SNOW, rz, W, t + 0.1, t + L - 0.1, top + 0.8, top + 1.3, -3.2, -0.4, bev=0.15, uvs=12)
            else:  # fallen: its stones lie on the terrace
                p = fpt(rz, W, t + L / 2, 0, -5.5)
                bx(S_pls, p.x, p.y, H + 0.5, R.uniform(2.0, 3.5), R.uniform(1.5, 2.5), R.uniform(1.2, 2.0), rz=R.uniform(0, TAU), bev=0.4, jag=0.5, uvs=32)
            t += L
    for _ in range(18):  # rubble along the flanks, fallen from the tower over the years
        sx = R.choice((-1, 1))
        x, y = sx * R.uniform(PW + 1.5, PW + 10.0), R.uniform(PF + 6, PB - 10)
        s = R.uniform(1.6, 5.0)
        bx(S_pls, x, y, -1.0, s * R.uniform(0.8, 1.4), s * R.uniform(0.7, 1.2), s * R.uniform(0.5, 0.9), rz=R.uniform(0, TAU), bev=0.5, jag=0.7, uvs=32)

    # --- the porch: a pointed recess 18 wide and 10 deep, jambs, voussoirs and hood, the ossuary wall and the mourning bell
    inner, _ = arch(pa, pR, 0.0)
    apex = pz + inner[-1][1]
    spandrels(T_pl, 0.0, FW, pa, pR, pz, H, -pd, 0.0)
    for sgn in (-1, 1):
        t0, t1 = sorted((sgn * pa, sgn * (pa + 2.0)))
        fbox(T_pl, 0.0, FW, t0, t1, 0.9, pz - 1.3, -0.5, 1.3, bev=0.2)
        c_ = sgn * (pa + 1.0)
        fbox(T_pl, 0.0, FW, c_ - 1.8, c_ + 1.8, pz - 1.3, pz, -0.5, 1.8, bev=0.25)
        fbox(T_pl, 0.0, FW, c_ - 1.7, c_ + 1.7, 0, 0.9, -0.5, 1.7, bev=0.2)
    arch_ring(T_pl, 0.0, FW, pa, pR, 2.6, pz, -0.5, 1.3, n=9)
    arch_ring(T_pl, 0.0, FW, pa + 2.6, pR + 2.6, 1.0, pz, -0.5, 1.9, n=9)
    DA, DR, DS = 4.0, 5.5, 6.5  # the doorway in the ossuary wall: half-width, arch radius, springing (apex 11.8)
    BW = -(PF + pd)  # the porch's back face, as a face half-width for fpt
    for sgn in (-1, 1):
        t0, t1 = sorted((sgn * DA, sgn * (DA + 1.2)))
        fbox(T_pl, 0.0, BW, t0, t1, 0.0, DS, -0.5, 1.7, bev=0.15)
    arch_ring(T_pl, 0.0, BW, DA, DR, 1.2, DS, -0.5, 1.7, n=6)

    def halfw(zz):
        if zz <= pz:
            return pa
        dz = zz - pz
        for (ta, za), (tb, zb) in zip(inner, inner[1:]):
            if za <= dz <= zb:
                return -(ta + (tb - ta) * (dz - za) / max(zb - za, 1e-6))
        return 0.0

    zc, row = 0.25, 0
    while True:  # courses of bone ends between rows of skulls, narrowing under the arch
        rh = 0.95 if row % 2 == 0 else 1.78
        lim = halfw(zc + rh) - 0.5
        if lim < 0.9:
            break
        door = DA + 1.3 if zc < DS + 6.4 else 0.0  # leave the doorway and its frame clear
        if row % 2 == 0:
            n_ = int(2 * lim / 0.82)
            for i in range(n_):
                xb = -lim + (i + 0.5) * 2 * lim / n_
                if abs(xb) > door:
                    bone_end(BONE_P, xb, PF + pd - 1.2, zc + 0.45, 0.32, 1.2, (0.78, 0.2))
        else:
            n_ = int(2 * lim / 1.72)
            for i in range(n_):
                xs = -lim + (i + 0.5) * 2 * lim / n_
                if abs(xs) > door + 0.5:
                    skull(BONE_P, xs, PF + pd - 0.6, zc + 0.04, 1.55, rz=R.uniform(-0.25, 0.25), tilt=R.uniform(-0.12, 0.12), seg=(10, 7))
        zc += rh
        row += 1
    by = PF + 4.0  # the mourning bell (pivot 4 off the back wall: about 25 degrees of swing before its lip reaches it); (its own piece) hangs from this iron arm; its lip 9 above the court, so it can be reached
    bx(BRZ, 0, (by + PF + pd) / 2, 16.0, 0.9, PF + pd - by + 0.4, 0.8, bev=0.1)
    BELLS[MOURN] = {"pivot": [0.0, by, 16.4], "axis": [1.0, 0.0, 0.0], "lip_z": 9.0, "lip_radius": 3.0}

    # --- the portal: an outer order, buttressed piers and a steep gable rising over the parapet with a great skull on crossed bones
    arch_ring(T_pl, 0.0, FW, pa + 3.6, pR + 3.6, 2.2, pz, -0.5, 2.6, n=9)
    for sgn in (-1, 1):
        t0, t1 = sorted((sgn * (pa + 6.2), sgn * (pa + 10.8)))
        fbox(T_pl, 0.0, FW, t0, t1, 0, 36.0, -0.5, 3.0, bev=0.3)
        prism(T_pl, [fpt(0.0, FW, t0, 36.0, -0.5), fpt(0.0, FW, t1, 36.0, -0.5), fpt(0.0, FW, (t0 + t1) / 2, 43.0, -0.5)], dvec(0.0, -0.5, 3.0), 16)
        prism(T_pl, [fpt(0.0, FW, t0, 0.0, 3.0), fpt(0.0, FW, t0, 0.0, 6.0), fpt(0.0, FW, t0, 12.0, 3.0)], fpt(0.0, FW, t1, 0, 0) - fpt(0.0, FW, t0, 0, 0), 16)
    prism(T_pl, [fpt(0.0, FW, -(pa + 6.2), 25.0, -0.5), fpt(0.0, FW, pa + 6.2, 25.0, -0.5), fpt(0.0, FW, 0.0, 50.0, -0.5)], dvec(0.0, -0.5, 1.8), 16)
    prism(T_pl, [fpt(0.0, FW, -(pa + 7.4), 24.2, 1.1), fpt(0.0, FW, pa + 7.4, 24.2, 1.1), fpt(0.0, FW, 0.0, 51.8, 1.1)], dvec(0.0, 1.1, 2.6), 16)
    I_ = [(-7.0, 27.5), (7.0, 27.5), (0.0, 44.0)]  # a sunk stone tympanum framed by a moulding, the bone relief on it
    O_ = [(-8.8, 26.5), (8.8, 26.5), (0.0, 46.4)]
    prism(S_plf, [fpt(0.0, FW, t, zz, 2.6) for t, zz in I_], dvec(0.0, 2.6, 2.8), 32)
    for i in range(3):
        j = (i + 1) % 3
        prism(T_pl, [fpt(0.0, FW, *O_[i], 2.6), fpt(0.0, FW, *O_[j], 2.6), fpt(0.0, FW, *I_[j], 2.6), fpt(0.0, FW, *I_[i], 2.6)], dvec(0.0, 2.6, 3.6), 16)
    for sgn in (-1, 1):  # crossed bones behind the great skull
        femur(BONE_P, fpt(0.0, FW, -6.0 * sgn, 28.5, 3.4), fpt(0.0, FW, 6.0 * sgn, 41.5, 3.4), 0.55)
    skull(BONE_P, 0.0, PF - 3.0, 29.5, 6.0, seg=(16, 10))
    for sgn in (-1, 1):  # skulls along the gable's rakes
        for i in range(7):
            f = (i + 0.5) / 7
            t, zz = sgn * (pa + 7.0) * (1 - f), 25.0 + 26.0 * f
            p = fpt(0.0, FW, t, 0, 2.9)
            skull(BONE_P, p.x, p.y, zz, 1.6, rz=R.uniform(-0.2, 0.2), seg=(10, 7))
    for tc in NICHES:  # lantern niches: a dark pointed recess, a framed head, a sill and a glowing stone lantern
        nz, nw, nh = 7.0, 3.6, 7.0
        inner_n, _ = arch(nw / 2, nw * 0.75, 0.0, 6)
        sp = nz + nh - inner_n[-1][1]
        prism(VOID, [fpt(0.0, FW, tc - nw / 2, nz, -1.0), fpt(0.0, FW, tc + nw / 2, nz, -1.0), fpt(0.0, FW, tc + nw / 2, sp, -1.0),
                     fpt(0.0, FW, tc - nw / 2, sp, -1.0)], dvec(0.0, -1.0, -0.9), 8)
        for sgn in (1, -1):
            for (a0, b0), (a1, b1) in zip(inner_n, inner_n[1:]):
                prism(VOID, [fpt(0.0, FW, tc + sgn * a0, sp + b0, -1.0), fpt(0.0, FW, tc + sgn * a1, sp + b1, -1.0), fpt(0.0, FW, tc, sp + b1, -1.0),
                             fpt(0.0, FW, tc, sp + b0, -1.0)], dvec(0.0, -1.0, -0.9), 8)
            j0, j1 = sorted((tc + sgn * nw / 2, tc + sgn * (nw / 2 + 1.1)))
            fbox(T_pl, 0.0, FW, j0, j1, nz - 0.2, sp, -1.0, 1.3, bev=0.15)
        arch_ring(T_pl, 0.0, FW, nw / 2, nw * 0.75, 1.1, sp, -1.0, 1.3, n=6, t0=tc)
        fbox(T_pl, 0.0, FW, tc - nw / 2 - 1.8, tc + nw / 2 + 1.8, nz - 1.7, nz, -1.0, 2.0, bev=0.2)
        fbox(T_pl, 0.0, FW, tc - nw / 2 - 1.8, tc + nw / 2 + 1.8, 3.8, nz - 1.7, -1.0, 1.0, bev=0.2)
        fbox(T_pl, 0.0, FW, tc - nw / 2 - 1.3, tc + nw / 2 + 1.3, sp + nw * 0.75 + 1.3, 18.6, -1.0, 1.0, bev=0.2)
        fbox(T_pl, 0.0, FW, tc - 1.1, tc + 1.1, nz, nz + 0.5, -0.9, 0.5, bev=0.1)
        fbox(GLOW, 0.0, FW, tc - 0.85, tc + 0.85, nz + 0.5, nz + 2.9, -0.8, 0.4, bev=0.08)
        fbox(T_pl, 0.0, FW, tc - 1.15, tc + 1.15, nz + 2.9, nz + 3.5, -0.9, 0.55, bev=0.12)
        fbox(SNOW, 0.0, FW, tc - nw / 2 - 1.6, tc + nw / 2 + 1.6, nz, nz + 0.45, 0.0, 1.9, bev=0.12, uvs=12)

    # --- the shaft: three stages
    z = H
    lancet_h, lancet_w, frieze_h = [30.0, 24.0, 20.0], [7.0, 6.0, 5.0], [8.0, 7.0, 6.0]
    bws, ps, talus, talus_h = [12.0, 10.0, 8.0], [10.0, 8.0, 6.0], [12.0, 6.0, 0.0], [16.0, 10.0, 0.0]
    for k, (w, h) in enumerate(STAGES):
        W, top = w / 2, z + h
        trim = (T_lo, T_mid, T_hi)[k]
        tw = WALL_T[k]
        lw, lh = lancet_w[k], lancet_h[k]
        zl = z + talus_h[k] * 0.5 + (h - talus_h[k] * 0.5 - frieze_h[k] - 9.0) * 0.5 - lh * 0.5
        R_ = lw * 0.75
        inner_l, _ = arch(lw / 2, R_, 0.0)
        spring = zl + lh - inner_l[-1][1]
        for rz in FACES:  # a hollow shaft: the court face and the back run the full width, the flanks between them
            through = rz == 0.0 or (rz != math.pi and k == 2)  # open lancets; the flanks' lower two are frozen solid, the back has none
            ops = [(c * (w - 2 * bws[k]) / 3.3, lw / 2, R_, zl, spring) for c in (-1, 0, 1)] if through else []
            pierced_wall(S[k], rz, W, *((-W, W) if rz in (0.0, math.pi) else (-W + tw, W - tw)), z, z + h + 0.5, -tw, 0.0, ops)
        fz = top - 9.0 - frieze_h[k]
        bw, p = bws[k], ps[k]
        z1, z2 = z + h * 0.42, fz - 1.8 - 0.9 * p - 0.5
        for rz in FACES:  # paired buttresses with a flared foot and two set-offs; bone ribs up the open faces' buttresses
            for sgn in (-1, 1):
                t0, t1 = (W - bw, W) if sgn > 0 else (-W, -W + bw)
                along = fpt(rz, W, t1, 0, 0) - fpt(rz, W, t0, 0, 0)
                fbox(S[k], rz, W, t0, t1, z, z1, -0.5, p, bev=0.3, uvs=32)
                if talus[k]:
                    prism(S[k], [fpt(rz, W, t0, z, p - 0.2), fpt(rz, W, t0, z, p + talus[k]), fpt(rz, W, t0, z + talus_h[k], p - 0.2)], along, 32)
                    prism(SNOW, [fpt(rz, W, t0 + 0.3, z + 0.3, p + talus[k] - 0.4), fpt(rz, W, t0 + 0.3, z + talus_h[k] + 0.4, p - 0.2),
                                 fpt(rz, W, t0 + 0.3, z + talus_h[k] + 0.9, p - 0.5), fpt(rz, W, t0 + 0.3, z + 1.0, p + talus[k] - 0.7)],
                          fpt(rz, W, t1 - 0.3, 0, 0) - fpt(rz, W, t0 + 0.3, 0, 0), 12)
                prism(S[k], [fpt(rz, W, t0, z1, -0.5), fpt(rz, W, t0, z1, p), fpt(rz, W, t0, z1 + 0.5 * p, 0.6 * p), fpt(rz, W, t0, z1 + 0.5 * p, -0.5)], along, 32)
                fbox(S[k], rz, W, t0 + 0.4, t1 - 0.4, z1 + 0.5 * p - 0.01, z2, -0.5, 0.6 * p, bev=0.3, uvs=32)
                prism(S[k], [fpt(rz, W, t0 + 0.4, z2, -0.5), fpt(rz, W, t0 + 0.4, z2, 0.6 * p), fpt(rz, W, t0 + 0.4, z2 + 0.9 * p, -0.5)],
                      fpt(rz, W, t1 - 0.4, 0, 0) - fpt(rz, W, t0 + 0.4, 0, 0), 32)
                q = [fpt(rz, W, t0 + 0.2, z1 + 0.15, p + 0.3), fpt(rz, W, t0 + 0.2, z1 + 0.5 * p + 0.15, 0.6 * p),
                     fpt(rz, W, t0 + 0.2, z1 + 0.5 * p + 0.9, 0.6 * p - 0.3), fpt(rz, W, t0 + 0.2, z1 + 0.8, p - 0.1)]
                prism(SNOW, q, fpt(rz, W, t1 - 0.2, 0, 0) - fpt(rz, W, t0 + 0.2, 0, 0), 12)
                if k < 2 and rz != math.pi:
                    tc = (t0 + t1) / 2
                    for off in (-0.22, 0.22):
                        femur(BONE_R, fpt(rz, W, tc + off * bw, z + talus_h[k] + 2.5, p + 0.5), fpt(rz, W, tc + off * bw, z1 - 2.0, p + 0.5), 0.5 + 0.1 * (1 - k))
                    for zz in (z + talus_h[k] + 1.2, z1 - 1.0):  # the bands that bind them
                        fbox(T_lo if k == 0 else T_mid, rz, W, t0 + 1.0, t1 - 1.0, zz - 0.6, zz + 0.6, p - 0.2, p + 1.2, bev=0.2)
        o = EAVE[k]
        for rz in FACES:  # band course with rime, bone frieze, fillet, a corbel table with some corbels lost
            fbox(trim, rz, W, -W - 1.4, W + 1.4, fz - 1.8, fz, -0.5, 1.4, bev=0.25)
            fbox(SNOW, rz, W, -W - 1.2, W + 1.2, fz, fz + 0.5, 0.1, 1.5, bev=0.15, uvs=12)
            band(BONE_F, rz, W, W, fz, frieze_h[k], 0.35, frieze_h[k] * 3.2)
            fbox(trim, rz, W, -W - 0.4, W + 0.4, fz + frieze_h[k], fz + frieze_h[k] + 0.8, -0.5, 0.9, bev=0.15)
            nc = max(4, round(2 * W / 6.5))
            for i in range(nc + 1):
                if R.random() < 0.1:
                    continue
                t = -W + 2 * W * i / nc
                for j, (pz0, pz1, pr) in enumerate(((top - 9.0, top - 6.0, 0.35), (top - 6.0, top - 3.0, 0.65), (top - 3.0, top, 0.95))):
                    fbox(trim, rz, W, t - 1.4 + 0.15 * j, t + 1.4 - 0.15 * j, pz0, pz1, -0.5, o * pr, bev=0.2)
        hole = STAGES[k + 1][0] / 2 - WALL_T[k + 1] if k + 1 < len(STAGES) else WELL
        ring_slab(trim, W + o, hole, top - 0.6, 0.6)
        ring_slab(trim, W - tw + 0.01, hole, top - 2.6, 2.0)  # the landing ledge inside, under the next stage's walls
        ch = 2.0 if k + 1 == len(STAGES) else 3.6  # the top cornice is flush with the belfry floor
        frustum_ring(trim, W + o + 0.01, W + o - 2.8, hole, top, ch, uvs=16)
        frustum_ring(SNOW, W + o - 0.3, W + o - 3.4, max(hole, STAGES[k + 1][0] / 2 if k + 1 < len(STAGES) else BELFRY_W / 2), top + ch - 0.6, 1.6, uvs=12)
        drop = [70.0, 58.0, 44.0][k]
        for rz in FACES:  # icicles everywhere; frozen cascades off the back and flanks, and at the court face's corners
            icicles(ICE_F, rz, W + o - 0.6, W + o - 1.0, top - 0.6, 34 if rz == math.pi else 22, 6300 + k * 10 + int(rz * 7), 14.0 - 2 * k)
            spots = [-0.82, 0.82] if rz == 0.0 else ([-0.5, 0.05, 0.6] if rz == math.pi else [-0.6, 0.45])
            for s_ in spots:
                t = s_ * (W + o - 3.0)
                pnt = fpt(rz, W + o - 2.2, t, 0, 0)
                ice_curtain(ICE_C, pnt.x, pnt.y, top + 1.5, drop * R.uniform(0.55, 1.0), R.uniform(3.5, 6.5), R.uniform(1.8, 2.8), rz, 6600 + k * 50 + int(rz * 10) + int(s_ * 100))
        # lancets: court face dark and ringed with skulls; the flanks' lower two stages frozen solid
        for rz in OPEN:
            frozen = rz != 0.0 and k < 2
            for c in (-1, 0, 1):
                t = c * (w - 2 * bw) / 3.3
                if frozen:  # ice fills these; the open ones are cut through the wall, the stair seen turning inside
                    prism(ICE_F, [fpt(rz, W, t - lw / 2, zl, 0.05), fpt(rz, W, t + lw / 2, zl, 0.05), fpt(rz, W, t + lw / 2, spring, 0.05),
                                  fpt(rz, W, t - lw / 2, spring, 0.05)], dvec(rz, 0.05, 0.9), 8)
                for sgn in (1, -1) if frozen else ():
                    for (a0, b0), (a1, b1) in zip(inner_l, inner_l[1:]):
                        prism(ICE_F, [fpt(rz, W, t + sgn * a0, spring + b0, 0.05), fpt(rz, W, t + sgn * a1, spring + b1, 0.05),
                                      fpt(rz, W, t, spring + b1, 0.05), fpt(rz, W, t, spring + b0, 0.05)], dvec(rz, 0.05, 0.9), 8)
                for sgn in (1, -1):
                    j0, j1 = sorted((t + sgn * lw / 2, t + sgn * (lw / 2 + 1.0)))
                    fbox(trim, rz, W, j0, j1, zl, spring, -0.5, 1.2, bev=0.15)
                arch_ring(trim, rz, W, lw / 2, R_, 1.0, spring, -0.5, 1.2, n=6, t0=t)
                fbox(trim, rz, W, t - lw / 2 - 1.5, t + lw / 2 + 1.5, zl - 1.3, zl, -0.5, 2.0, bev=0.2)
                fbox(SNOW, rz, W, t - lw / 2 - 1.3, t + lw / 2 + 1.3, zl, zl + 0.5, 0.2, 1.9, bev=0.15, uvs=12)
                if frozen:
                    icicles(ICE_F, rz, W + 1.6, lw / 2 + 1.0, zl - 1.3, 5, 6900 + k * 7 + c, 5.0)
                if rz == 0.0:  # a ring of skulls round the frame, and down its jambs
                    s_ = [1.4, 1.2, 1.0][k]
                    _, ring_o = arch(lw / 2, R_, 1.0 + 0.55 * s_, 6)
                    pts = [(sgn * a, spring + b) for sgn in (1, -1) for a, b in ring_o[:-1]] + [(0.0, spring + ring_o[-1][1])]
                    if not SCAN_SKULLS:  # the scan skulls ring the heads only: down the jambs too they would pass the sub-mesh budget
                        pts += [(sgn * (lw / 2 + 1.0 + 0.55 * s_), zz) for sgn in (1, -1) for zz in (zl + 1.0 + i * (spring - zl - 2.0) / 2 for i in range(3))]
                    for a, zz in pts:
                        p_ = fpt(rz, W, t + a, 0, 1.0)
                        skull(BONE_W, p_.x, p_.y, zz - 0.55 * s_, s_, rz=R.uniform(-0.3, 0.3), seg=(8, 6))
        z = top

    # --- the belfry: four heavy corner piers, pointed openings on all four faces, a parapet, the head course and pinnacles
    B = BELFRY_W / 2
    zb = z
    ring_slab(T_hi, BELFRY_W / 2, WELL, zb, 2.0)
    zf = zb + 2.0  # the belfry floor
    for side, (t0, t1) in ((0.0, (-WELL, WELL)), (math.pi, (-WELL, WELL)), (-math.pi / 2, (-WELL, WELL)), (math.pi / 2, (-WELL, -7.5)), (math.pi / 2, (3.5, WELL))):
        q0, q1 = fpt(side, WELL, t0, zf + 3.4, 0.4), fpt(side, WELL, t1, zf + 3.4, 0.4)  # an iron rail round the well, open where the stair arrives
        tube(IRON, [q0, q1], [0.22, 0.22], sides=6, uvs=4.0)
        n_ = max(1, round(abs(t1 - t0) / 3.5))
        for i in range(n_ + 1):
            pp = q0.lerp(q1, i / n_)
            cyl(IRON, pp.x, pp.y, zf, 0.16, 0.16, 3.4, seg=6, uvs=4.0)
    oa, oR = 13.0, 16.5
    spring = zb + 28.0
    for sx in (-1, 1):
        for sy in (-1, 1):
            # each corner pier is an L of two 6-stud legs: the same outer faces and opening edges (13), with its inner
            # corner at the well's edge (21), so no pier stands over the stair well
            bx(S_bel, sx * (B - 7), sy * (B - 3), zb, 14.0, 6.0, BELFRY_H, bev=0.3, uvs=32)
            bx(S_bel, sx * (B - 3), sy * (B - 10), zb, 6.0, 8.0, BELFRY_H, bev=0.3, uvs=32)
            for ax, ay in ((sx * (B - 14.6), sy * (B - 4.4)), (sx * (B - 4.4), sy * (B - 14.6))):
                cyl(T_hi, ax, ay, zb + 2.0, 1.2, 1.2, spring - zb - 3.6, seg=10, uvs=8)
                bx(T_hi, ax, ay, spring - 1.6, 3.6, 3.6, 1.6, bev=0.25)
    for rz in FACES:
        spandrels(S_bel, rz, B, oa, oR, spring, zb + BELFRY_H, -6.0, 0.0, n=9, uvs=32)
        arch_ring(T_hi, rz, B, oa, oR, 2.4, spring, -0.5, 1.4, n=9)
        arch_ring(T_hi, rz, B, oa - 1.5, oR - 1.5, 1.5, spring, -14.0, -12.3, n=9)
        fbox(T_hi, rz, B, -oa, oa, zb + 2.0, zb + 7.0, -2.2, -0.6, bev=0.2)
        fbox(T_hi, rz, B, -oa - 0.2, oa + 0.2, zb + 7.0, zb + 7.9, -2.6, -0.2, bev=0.2)
        fbox(SNOW, rz, B, -oa, oa, zb + 7.9, zb + 8.4, -2.5, -0.3, bev=0.15, uvs=12)
        icicles(ICE_F, rz, B + 1.0, B + 2.0, zb + BELFRY_H + 0.6, 16 if rz == math.pi else 10, 6400 + int(rz * 7), 8.0)
        if rz != 0.0:
            pnt = fpt(rz, B + 2.2, R.uniform(-8, 8), 0, 0)
            ice_curtain(ICE_C, pnt.x, pnt.y, zb + BELFRY_H + 2.0, R.uniform(18, 30), 4.0, 2.0, rz, 6800 + int(rz * 10))
        for i in range(11):
            t = -B + 2 * B * i / 10
            fbox(T_hi, rz, B, t - 1.2, t + 1.2, zb + BELFRY_H - 2.2, zb + BELFRY_H + 0.6, -0.5, 3.6, bev=0.2)
    zh = zb + BELFRY_H
    bx(T_hi, 0, 0, zh, BELFRY_W + 9.0, BELFRY_W + 9.0, 0.6, bev=0.15)
    frustum(T_hi, B + 4.5, B + 1.8, zh + 0.6, 3.0, uvs=16)
    frustum(SNOW, B + 4.1, B + 1.6, zh + 3.4, 1.0, uvs=12)
    for sx in (-1, 1):
        for sy in (-1, 1):
            px, py = sx * (B - 1.5), sy * (B - 1.5)
            bx(S_cr, px, py, zh + 3.0, 6.0, 6.0, 9.0, bev=0.3, uvs=32)
            bx(T_hi, px, py, zh + 11.6, 7.0, 7.0, 1.2, bev=0.2)
            frustum(S_cr, 3.3, 0.3, zh + 12.8, 10.0, uvs=32, cx=px, cy=py)
            frustum(SNOW, 3.4, 1.6, zh + 12.7, 2.4, uvs=12, cx=px, cy=py)
    AX = zb + 38.8  # the great bell's swing axis (kit X): it turns in iron bearings on two oak beams that run between the piers
    for sx in (-1, 1):
        bx(OAK, sx * 15.0, 0, AX - 4.6, 3.2, 2 * (B - 4.0), 2.8, bev=0.2, uvs=8)  # beam ends rest in the piers' legs
        bx(IRON, sx * 15.0, 0, AX - 1.8, 2.2, 2.6, 1.8, bev=0.1)
        bx(IRON, sx * 15.0, 0, AX + 1.0, 2.2, 1.0, 1.6, bev=0.1)
    BELLS[GREAT] = {"pivot": [0.0, 0.0, AX], "axis": [1.0, 0.0, 0.0], "lip_z": zb + 13.0, "lip_radius": 11.5}
    rope(ROPE, [Vector((15.0, 2.6, AX - 4.6)), Vector((16.2, 3.6, zf + 14.0)), Vector((16.6, 3.8, zf + 6.5))], r=0.32, sides=6)  # the bell rope
    tube(ROPE, [Vector((16.6, 3.8, zf + 6.6)), Vector((16.7, 3.85, zf + 3.4))], [0.62, 0.62], sides=8, uvs=2.0)  # its woollen sally, the grip
    BELLS[GREAT]["rope_sally"] = [16.7, 3.85, zf + 5.0]
    z = zh + 3.6

    # --- the stair: a newel stair 41 across, 261 steps from the hall floor (z 0) to the belfry floor, lanterns on the newel every quarter turn
    rise = zf / STAIR_STEPS
    for i in range(STAIR_STEPS):
        a0, a1 = STAIR_A0 + i * STAIR_DA, STAIR_A0 + (i + 1) * STAIR_DA
        zt = (i + 1) * rise
        pts = [Vector((r * math.cos(a), r * math.sin(a), zt - 1.6)) for r, a in ((STAIR_R0, a0), (STAIR_R1, a0), (STAIR_R1, a1), (STAIR_R0, a1))]
        prism(STAIR, pts, Vector((0, 0, 1.6)), 8)
        if i % 3 == 0:
            ar = (a0 + a1) / 2
            cyl(IRON, (STAIR_R1 - 0.7) * math.cos(ar), (STAIR_R1 - 0.7) * math.sin(ar), zt, 0.14, 0.14, 3.4, seg=6, uvs=4.0)
        if i % 9 == 4:
            ar = (a0 + a1) / 2
            c_, s_ = math.cos(ar), math.sin(ar)
            bx(STAIR, (STAIR_R0 + 0.5) * c_, (STAIR_R0 + 0.5) * s_, zt + 4.2, 1.6, 1.6, 0.4, rz=ar, bev=0.1)
            bx(GLOW, (STAIR_R0 + 0.6) * c_, (STAIR_R0 + 0.6) * s_, zt + 4.6, 1.2, 1.2, 1.8, rz=ar, bev=0.08)
            bx(STAIR, (STAIR_R0 + 0.5) * c_, (STAIR_R0 + 0.5) * s_, zt + 6.4, 1.6, 1.6, 0.4, rz=ar, bev=0.1)
    cyl(STAIR, 0, 0, 0, STAIR_R0, STAIR_R0, zf, seg=16, uvs=16)
    rail = [Vector(((STAIR_R1 - 0.7) * math.cos(STAIR_A0 + j * STAIR_DA / 2), (STAIR_R1 - 0.7) * math.sin(STAIR_A0 + j * STAIR_DA / 2),
                    j * rise / 2 + 3.4)) for j in range(1, 2 * STAIR_STEPS + 1)]
    tube(IRON, rail, [0.2] * len(rail), sides=5, uvs=4.0)
    BELLS["stair"] = {"centre": [0.0, 0.0], "newel_radius": STAIR_R0, "outer_radius": STAIR_R1, "steps": STAIR_STEPS, "rise": rise,
                      "start_angle_deg": math.degrees(STAIR_A0), "turn_per_step_deg": math.degrees(STAIR_DA), "tread_thickness": 1.6,
                      "rail_height": 3.4, "top_z": zf, "hall_half_width": 32.0, "corridor": {"half_width": 4.0, "height": 12.0, "y": [PF + pd, -32.0]}}

    # --- the crown: stepped slabs, each with a weathered top and snow, a pyramidal cap and the bronze finial
    for w, h in ((46.0, 5.0), (37.0, 4.5), (28.0, 4.5), (19.0, 4.0)):
        bx(S_cr, 0, 0, z, w, w, h - 1.6, bev=0.3, uvs=32)
        frustum(T_hi, w / 2 + 0.8, w / 2 - 1.4, z + h - 1.6, 1.6, uvs=16)
        frustum(SNOW, w / 2 + 0.3, w / 2 - 1.6, z + h - 0.15, 0.7, uvs=12)
        z += h
    frustum(S_cr, 9.5, 3.0, z, 3.4, uvs=32)
    z += 3.4
    fin = [(0.02, 0.0), (2.2, 0.0), (2.2, 0.6), (1.3, 1.0), (1.2, 1.4), (2.0, 2.2), (2.4, 3.0), (2.0, 3.8), (0.9, 4.4), (0.6, 4.7), (1.2, 5.0),
           (1.2, 5.3), (0.45, 5.6), (0.22, TOP - z - 0.2), (0.02, TOP - z)]
    lathe(BRZ, fin, z0=z, seg=24, turns=3, uvs=3.0)

    # --- the glacier: heaped on the fall side (+Y) to two thirds of the height, tongues round the flanks, none on the court face
    ice_mass(ICE_B, 0.0, 80.0, 58.0, 250.0, 6501, lean=(0.0, -18.0), squash=(1.2, 0.8))
    ice_mass(ICE_B, -42.0, 90.0, 32.0, 172.0, 6502, lean=(8.0, -10.0))
    ice_mass(ICE_B, 44.0, 88.0, 30.0, 150.0, 6503, lean=(-7.0, -10.0))
    ice_mass(ICE_S, -60.0, 22.0, 22.0, 196.0, 6511, lean=(10.0, 2.0), squash=(0.8, 1.25), sides=36, rings=22)
    ice_mass(ICE_S, 60.0, 24.0, 20.0, 164.0, 6512, lean=(-9.0, 2.0), squash=(0.8, 1.25), sides=36, rings=22)
    ice_mass(ICE_S, -68.0, 60.0, 18.0, 112.0, 6513, lean=(4.0, -2.0), sides=30, rings=16)
    ice_mass(ICE_S, 68.0, 62.0, 16.0, 96.0, 6514, lean=(-4.0, -2.0), sides=30, rings=16)

    subs = [("Stone_PlinthFront", S_plf, "Oss_StoneBase"), ("Stone_PlinthFlanks", S_pls, "Oss_StoneBase"), ("Stone_Stage0", S[0], "Oss_Stone"),
            ("Stone_Stage1", S[1], "Oss_Stone"), ("Stone_Stage2", S[2], "Oss_Stone"), ("Stone_Belfry", S_bel, "Oss_Stone"), ("Stone_Crown", S_cr, "Oss_Stone"),
            ("Trim_Plinth", T_pl, "Oss_StoneDark"), ("Trim_Lower", T_lo, "Oss_StoneDark"), ("Trim_Middle", T_mid, "Oss_StoneDark"), ("Trim_Upper", T_hi, "Oss_StoneDark"),
            ("Void", VOID, "Oss_Void"), ("Bone_Porch", BONE_P, "Oss_Bone"), ("Bone_Frieze", BONE_F, "Oss_Bone"), ("Bone_Windows", BONE_W, "Oss_Bone"),
            ("Bone_Ribs", BONE_R, "Oss_Bone"), ("Bronze", BRZ, "Oss_Bronze"), ("Ice_Back", ICE_B, "Oss_Ice"), ("Ice_Flanks", ICE_S, "Oss_Ice"),
            ("Ice_Cascades", ICE_C, "Oss_Ice"), ("Ice_Fringe", ICE_F, "Oss_Ice"), ("Glow_Lanterns", GLOW, "Oss_Glow"), ("Snow", SNOW, "Frost_Snow"),
            ("Stone_Stair", STAIR, "Oss_StoneDark"), ("Iron", IRON, "Oss_Iron"), ("Oak_Frame", OAK, "Oss_Oak"), ("Rope", ROPE, "Oss_Rope")]
    for (group, variant), lst in sorted(SKULL_SUBS.items()):
        for i, bm in enumerate(lst):
            subs.append((f"Skull_{group}{variant.replace('Cranium', '')}{i if len(lst) > 1 else ''}", bm, SKULL_MAT[variant]))
    for sub, bm, mat in subs:
        obj(NAME, sub, bm, MATS[mat], smooth=(sub in ("Bronze", "Bone_Ribs", "Rope") or sub.startswith("Skull_")))
    (PARTS / "ossuary_bells.json").write_text(json.dumps({"frame": "kit (Z up, court face -Y, origin on the court floor at the shaft centre)",
                                                          "bells": {k: v for k, v in BELLS.items() if k != "stair"}, "stair": BELLS["stair"]}, indent=2) + "\n")


def great_bell():
    """The great bell with its headstock and gudgeons, modelled in place; it swings about BELLS[GREAT]["pivot"] on kit X."""
    zb, AX = BELLS[GREAT]["lip_z"] - 13.0, BELLS[GREAT]["pivot"][2]
    G, F = bmesh.new(), bmesh.new()
    lathe_bell(G, 24.0, 11.5, zb + 13.0, seg=56, fit=F)
    bx(F, 0, 0, AX - 1.8, 24.0, 3.6, 3.6, bev=0.3)  # the headstock, its underside on the crown
    for sx in (-1, 1):
        bx(F, sx * 3.6, 0, zb + 36.0, 1.3, 2.8, 1.4, bev=0.15)  # straps over the canons
        bx(F, sx * 13.6, 0, AX - 0.6, 3.6, 1.2, 1.2, bev=0.05)  # gudgeons into the bearings
    obj(GREAT, "Bronze", G, MATS["Oss_Bell"], smooth=True)
    obj(GREAT, "Fittings", F, MATS["Oss_Bronze"], smooth=True)


def mourning_bell():
    """The porch's mourning bell and its stem; it swings about BELLS[MOURN]["pivot"] on kit X."""
    y = BELLS[MOURN]["pivot"][1]
    G, F = bmesh.new(), bmesh.new()
    bx(F, 0, y, 14.6, 0.7, 0.7, 1.8, bev=0.1)
    cyl(F, 0, y, 16.0, 0.55, 0.55, 0.8, seg=8, uvs=4.0)
    lathe_bell(G, 5.6, 3.0, 9.0, y=y, seg=32, fit=F)
    obj(MOURN, "Bronze", G, MATS["Oss_Bell"], smooth=True)
    obj(MOURN, "Fittings", F, MATS["Oss_Bronze"], smooth=True)


# ------------------------------------------------------------------------------------------ review renders
def hero_shots():
    sc = bpy.context.scene
    cam = sc.camera
    sc.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.50, 0.58, 0.70, 1)
    sun = bpy.data.objects["sun"]
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(58), 0.0, math.radians(-140))
    for o in bpy.data.objects:
        if o.name.startswith("Ref_Figure"):
            o.hide_render = False
            o.location = (-16.0, -80.0, 0.0)
    g = bpy.data.objects["Ground"]
    g.scale, g.location = (1200, 1200, 1), Vector((0, 0, 0))
    shots = [("court", (0, -300, 7), (0, 0, 172), 16), ("three_quarter", (-270, -380, 80), (0, 10, 172), 22),
             ("porch", (12, -112, 7), (0, -66, 14), 30), ("fall_side", (300, 290, 100), (0, 30, 150), 24),
             ("belfry", (-90, -170, 320), (0, 0, 290), 30), ("door", (6, -96, 6), (0, -50, 8), 30),
             ("stair_hall", (24, -27, 4), (0, 6, 70), 18), ("belfry_floor", (24.5, -10, PLINTH_H + 226 + 7), (0, 2, PLINTH_H + 226 + 18), 18)]
    out = []
    for name, eye, tgt, lens in shots:
        p = CAP / f"ossuary_tower_{name}.png"
        shoot(sc, cam, Vector(eye), Vector(tgt), lens, p, res=(1280, 960))
        out.append(p)
    return out


prep()
snow_mat()
stone_maps()
oss_ice()
bone_maps()
bronze_maps()
bell_maps()
frame_maps()
if SCAN_SKULLS:
    scan_maps()
run_family([(NAME, tower), (GREAT, great_bell), (MOURN, mourning_bell)])
if not NORENDER:
    for p in hero_shots():
        print("OSS_SHOT", p.relative_to(ROOT), flush=True)
print("OSS_OK", flush=True)

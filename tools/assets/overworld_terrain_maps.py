"""Overworld terrain MaterialVariant maps (win-119): one tileable Color / Normal / Roughness set per terrain material the overworld paints.

  python3 tools/assets/overworld_terrain_maps.py            -> assets/github/terrain_ready/<Variant>_{Color,Normal,Roughness}.png (1024)
  python3 tools/assets/overworld_terrain_maps.py saltreach  -> only sand, salt, sandstone and limestone, at 2048 (win-123)

Why (creator, 29 Nov 2026): "the textures do not look realistic at all, the hills, mountains, grass, etc. just do not look good at all".
The overworld applied no material overrides, so every hill drew Roblox's stock terrain textures in their default colours (green Slate,
sky-blue Glacier). prepare_github_terrain.py made the four campaign variants (grass, cliff, gravel, basalt); this adds the rest.

Sources, all already in the repo, nothing downloaded:
  rock023 (ambientCG CC0, via Terrain3D)      layered rock: recoloured for sandstone, slate scree and dark rock
  ground037 (ambientCG CC0, via Terrain3D)    soil and moss: darkened and wetted for mud
  rock_04 (Poly Haven CC0)                    granular rock: bleached for limestone flats
  procedural (numpy)                          sand ripples, salt-pan crust, wind-packed snow, glacier ice
Every map tiles: the scans already tile, the noise is FFT-periodic and normals use wrapped differences. Normals are OpenGL (+Y).
"""
from pathlib import Path

import sys

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/github/terrain_ready"
N = 2048 if "saltreach" in sys.argv[1:] else 1024
TAU = 2 * np.pi


def field(beta, seed, n=N, stretch=(1.0, 1.0)):
    """Periodic 1/f^beta noise, zero mean, unit std. stretch scales the frequency axes (y, x): > 1 squeezes features on that axis."""
    r = np.random.default_rng(seed)
    fy = np.fft.fftfreq(n)[:, None] * stretch[0]
    fx = np.fft.fftfreq(n)[None, :] * stretch[1]
    f = np.sqrt(fx ** 2 + fy ** 2)
    f[0, 0] = 1.0
    spec = (r.normal(size=(n, n)) + 1j * r.normal(size=(n, n))) / f ** beta
    spec[0, 0] = 0
    v = np.real(np.fft.ifft2(spec))
    return (v - v.mean()) / v.std()


def blur(a, k=1):
    for _ in range(k):
        a = (a + np.roll(a, 1, 0) + np.roll(a, -1, 0) + np.roll(a, 1, 1) + np.roll(a, -1, 1)) / 5
    return a


def normal_from(h, strength):
    """OpenGL normal map from a height field in 0..1 (wrapped central differences, so it tiles)."""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    l = np.sqrt(dx ** 2 + dy ** 2 + 1)
    return np.stack([-dx / l, dy / l, 1 / l], -1) * 0.5 + 0.5


def voronoi(cells, seed):
    """Periodic Voronoi: (F2 - F1) edge distance in cell units, and a per-cell random id in 0..1."""
    r = np.random.default_rng(seed)
    grid = np.stack(np.meshgrid(np.arange(cells), np.arange(cells), indexing="ij"), -1).reshape(-1, 2)
    pts = (r.uniform(0, 1, (cells * cells, 2)) + grid) / cells
    ids = r.uniform(0, 1, len(pts))
    yy, xx = (np.mgrid[0:N, 0:N] + 0.5) / N
    f1 = np.full((N, N), 9.0)
    f2 = np.full((N, N), 9.0)
    cid = np.zeros((N, N))
    for (py, px), i in zip(pts, ids):
        dy = np.abs(yy - py)
        dx = np.abs(xx - px)
        d = np.sqrt(np.minimum(dy, 1 - dy) ** 2 + np.minimum(dx, 1 - dx) ** 2)
        closer = d < f1
        f2 = np.where(closer, f1, np.minimum(f2, d))
        cid = np.where(closer, i, cid)
        f1 = np.where(closer, d, f1)
    return (f2 - f1) * cells, cid


def load(path, mode="RGBA"):
    return np.asarray(Image.open(path).convert(mode).resize((N, N), Image.LANCZOS), dtype=np.float32) / 255.0


def save(variant, color, normal, rough):
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray((np.clip(color, 0, 1) * 255 + 0.5).astype(np.uint8), "RGB").save(OUT / f"{variant}_Color.png", optimize=True)
    Image.fromarray((np.clip(normal, 0, 1) * 255 + 0.5).astype(np.uint8), "RGB").save(OUT / f"{variant}_Normal.png", optimize=True)
    Image.fromarray((np.clip(rough, 0, 1) * 255 + 0.5).astype(np.uint8), "L").save(OUT / f"{variant}_Roughness.png", optimize=True)
    print(variant, "mean colour", np.round(color.reshape(-1, 3).mean(0), 3), "rough", round(float(np.mean(rough)), 3), flush=True)


def ramp(t, stops):
    """Colour ramp: stops = [(t, (r, g, b)), ...] ascending in t."""
    t = np.clip(t, 0, 1)
    out = np.zeros(t.shape + (3,))
    for (t0, c0), (t1, c1) in zip(stops, stops[1:]):
        m = (t >= t0) & (t <= t1)
        u = ((t - t0) / max(t1 - t0, 1e-6))[..., None]
        out = np.where(m[..., None], np.array(c0) * (1 - u) + np.array(c1) * u, out)
    return out


def lum(rgb):
    return rgb[..., 0] * 0.3 + rgb[..., 1] * 0.59 + rgb[..., 2] * 0.11


def stretch01(a, lo=1.0, hi=99.0):
    a0, a1 = np.percentile(a, lo), np.percentile(a, hi)
    return np.clip((a - a0) / (a1 - a0), 0, 1)


# ------------------------------------------------------------------------------------------ rock scans, recoloured
ROCK = ROOT / "assets/github/terrain3d"
PH = ROOT / "assets/source/vesperhold/polyhaven"


def rock023():
    alb, nr = load(ROCK / "rock023_alb_ht.png"), load(ROCK / "rock023_nrm_rgh.png")
    return stretch01(lum(alb[..., :3])), alb[..., 3], nr[..., :3], nr[..., 3]


def recolour_rock(variant, stops, seed, rough_shift=0.0, band=0.0):
    L, h, nrm, rough = rock023()
    big = field(1.6, seed)
    t = L * 0.85 + 0.15 * h + 0.06 * big
    if band:  # sedimentary bands (the scan's strata run along x)
        yy = np.mgrid[0:N, 0:N][0] / N
        t = t + band * np.sin(yy * TAU * 5 + 0.8 * field(1.8, seed + 1))
    save(variant, ramp(t, stops), nrm, np.clip(rough + rough_shift, 0.05, 1))


def sandstone():
    recolour_rock("AsuraSandstone", [(0.0, (0.32, 0.20, 0.13)), (0.35, (0.57, 0.39, 0.26)), (0.7, (0.76, 0.59, 0.42)), (1.0, (0.91, 0.80, 0.64))],
                  501, rough_shift=0.18, band=0.07)  # win-123: +0.18 kills the wet sheen sandstone showed under the noon sun


def slate_scree():
    recolour_rock("AsuraSlateScree", [(0.0, (0.10, 0.10, 0.11)), (0.4, (0.27, 0.28, 0.29)), (0.8, (0.45, 0.46, 0.46)), (1.0, (0.62, 0.62, 0.60))],
                  511, rough_shift=-0.04)


def dark_rock():
    recolour_rock("AsuraDarkRock", [(0.0, (0.05, 0.05, 0.055)), (0.45, (0.15, 0.145, 0.14)), (0.85, (0.30, 0.29, 0.27)), (1.0, (0.42, 0.40, 0.37))],
                  521, rough_shift=0.02)


def limestone():
    alb = load(PH / "rock_04/rock_04_Diffuse_2k.jpg", "RGB")
    nrm = load(PH / "rock_04/rock_04_nor_gl_2k.jpg", "RGB")
    rough = load(PH / "rock_04/rock_04_Rough_2k.jpg", "L")
    L = stretch01(lum(alb))
    col = ramp(L * 0.8 + 0.1 * field(1.5, 531) + 0.1, [(0.0, (0.48, 0.44, 0.37)), (0.4, (0.72, 0.67, 0.58)), (0.8, (0.86, 0.82, 0.73)),
                                                         (1.0, (0.95, 0.92, 0.85))])
    flat = 0.55  # limestone flats are smoother than the rock_04 boulder face
    nrm = (nrm - 0.5) * np.array([flat, flat, 1.0]) + 0.5
    save("AsuraLimestone", col, nrm, np.clip(rough * 0.9 + 0.08, 0, 1))


# ------------------------------------------------------------------------------------------ soils and ice
def mud():
    alb, nr = load(ROCK / "ground037_alb_ht.png"), load(ROCK / "ground037_nrm_rgh.png")
    L = stretch01(lum(alb[..., :3]))
    wet = np.clip(field(1.4, 541) * 0.6 + 0.2, 0, 1)  # puddled patches: darker, glossier, flatter
    # Lifted in win-119: the first, darker ramp read as black holes in the Bellwood meadows once photo grass surrounded it.
    col = ramp(L, [(0.0, (0.19, 0.15, 0.11)), (0.5, (0.37, 0.30, 0.22)), (1.0, (0.54, 0.45, 0.34))]) * (1 - 0.2 * wet[..., None])
    k = (1 - 0.6 * wet)[..., None]
    nrm = (nr[..., :3] - 0.5) * np.concatenate([k, k, np.ones_like(k)], -1) + 0.5
    save("AsuraMud", col, nrm, np.clip(nr[..., 3] * 0.8 - 0.45 * wet + 0.1, 0.12, 1))


def sand():
    # win-123: nine straight ripples per 18-stud tile read as corrugated iron across the basin, and the orange ramp clashed with
    # the grey limestone. Now 14 meandering ripples that fade out in wind-flattened patches, a pale buff ramp in which the ripples
    # show mostly through the normal map, and gravel specks.
    yy = np.mgrid[0:N, 0:N][0] / N
    ph = (yy * 14 + 0.25 * field(1.6, 551) + 0.6 * field(2.4, 558) + 0.02 * field(1.4, 552)) % 1.0
    ripple = np.where(ph < 0.7, ph / 0.7, (1 - ph) / 0.3)  # asymmetric: long windward slope, short lee face
    calm = np.clip(field(1.9, 553) * 0.6 + 0.55, 0.15, 1)  # ripple strength: some patches wind-flattened
    ripple = ripple ** 1.3 * calm
    grain = blur(np.random.default_rng(554).normal(size=(N, N)), 1)
    h = 0.5 + 0.2 * ripple + 0.03 * grain + 0.1 * field(1.7, 555)
    t = 0.5 + 0.14 * field(1.6, 556) + 0.06 * ripple + 0.07 * grain
    col = ramp(t, [(0.0, (0.55, 0.48, 0.38)), (0.5, (0.78, 0.71, 0.58)), (1.0, (0.91, 0.87, 0.77))])
    r = np.random.default_rng(557)
    gravel = (r.uniform(size=(N, N)) > 0.994) & (field(1.3, 559) > 0.4)  # specks cluster in the troughs of a coarse field
    grit = r.uniform(size=(N, N)) > 0.996  # scattered dark mineral grains
    col = np.where(gravel[..., None], col * 0.62 + np.array([0.06, 0.05, 0.04]), col)
    col = np.where(grit[..., None], col * 0.5, col)
    h = np.where(gravel, h + 0.08, h)
    save("AsuraSand", col, normal_from(h, 5.0), np.clip(0.92 + 0.02 * grain, 0, 1))


def salt():
    edge, cid = voronoi(14, 561)  # win-123: 14 cells per 72-stud tile, so polygons stay about 5 studs across
    ridge = np.exp(-(edge / 0.09) ** 2)  # raised crust rims where the polygons meet
    h = 0.5 + 0.1 * field(1.9, 562) + 0.06 * (cid - 0.5) + 0.35 * ridge + 0.02 * blur(np.random.default_rng(563).normal(size=(N, N)), 1)
    dirt = np.exp(-(edge / 0.035) ** 2) * 0.6  # the seam right between two rims holds brown dust
    col = ramp(0.75 + 0.1 * field(1.5, 564) + 0.12 * ridge, [(0.0, (0.62, 0.58, 0.52)), (0.6, (0.86, 0.84, 0.80)), (1.0, (0.97, 0.96, 0.94))])
    col = col * (1 - dirt[..., None]) + np.array([0.50, 0.42, 0.33]) * dirt[..., None]
    save("AsuraSalt", col, normal_from(h, 7.0), np.clip(0.8 + 0.1 * ridge + 0.04 * field(1.2, 565), 0, 1))  # dry crust, no sheen


def snow():
    h = 0.5 + 0.18 * field(2.0, 571, stretch=(1.0, 0.55)) + 0.05 * field(1.4, 572) + 0.012 * blur(np.random.default_rng(573).normal(size=(N, N)), 1)
    col = ramp(stretch01(h), [(0.0, (0.70, 0.76, 0.84)), (0.5, (0.88, 0.91, 0.95)), (1.0, (0.97, 0.98, 1.0))])
    sparkle = np.random.default_rng(574).uniform(size=(N, N)) > 0.997
    save("AsuraSnow", col, normal_from(h, 4.0), np.where(sparkle, 0.25, 0.72 + 0.05 * field(1.3, 575)))


def glacier():
    edge, cid = voronoi(5, 581)
    crack = np.exp(-(edge / 0.02) ** 2)
    depth = np.clip(field(1.8, 582) * 0.5 + 0.5, 0, 1)
    h = 0.5 + 0.08 * field(2.1, 583) - 0.12 * crack
    col = ramp(depth * 0.8 + 0.2 * cid, [(0.0, (0.50, 0.63, 0.70)), (0.5, (0.70, 0.80, 0.86)), (1.0, (0.87, 0.92, 0.95))])
    col = col * (1 - 0.45 * crack[..., None]) + np.array([0.12, 0.25, 0.35]) * 0.45 * crack[..., None]
    frost = np.clip(field(1.2, 584) * 0.5 + 0.3, 0, 1)  # wind frost dulls patches of the ice
    col = col * (1 - 0.55 * frost[..., None]) + np.array([0.9, 0.93, 0.96]) * 0.55 * frost[..., None]
    save("AsuraGlacier", col, normal_from(h, 3.0), np.clip(0.18 + 0.45 * frost + 0.2 * crack, 0, 1))


if __name__ == "__main__":
    fns = (sandstone, limestone, sand, salt) if N == 2048 else (sandstone, slate_scree, dark_rock, limestone, mud, sand, salt, snow, glacier)
    for fn in fns:
        fn()

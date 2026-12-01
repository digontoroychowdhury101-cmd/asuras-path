"""Bellwood region extension kit: procedural geometry, 2048 PBR atlas, GLBs, and daylight renders.

Unit convention:
- 1 Blender unit = 1 stud.
- Blender local axes: X width/across, Y depth/run (front faces -Y), Z height (up).
- Pivot: X/Y centered at (0, 0), Z = 0 at nominal grade (foundations extend below Z = 0).
- GLB export uses Y-up (export_yup=True); Blender (X, Y, Z) maps to glTF (X, Z, -Y),
  so the authored -Y front becomes +Z in glTF/Roblox after standard import.

Run:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --python-exit-code 1 -P tools/blender/overworld/bellwood_extension.py
Optional arguments after --: exports-only, renders-only, overview, or piece keys.
"""

import json
import os
import struct
import sys
from math import atan2, ceil, cos, floor, hypot, pi, radians, sin, sqrt
from pathlib import Path
from random import Random

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector


ROOT = Path(__file__).resolve().parents[3]
EXPORTS = ROOT / "work/vesperhold-claude/bellwood-extension"
RENDERS = ROOT / "outputs/claude-open-world-2026-11-14/kit/bellwood"
TRI_LIMIT = 18_000
MAP_SIZE = 2048
CELL = 512
PAD = 8

ZONES = (
    "granite_mono",
    "granite_pale",
    "granite_ashlar",
    "granite_wet",
    "moss_stone",
    "moss_waterline",
    "timber_lacquer",
    "timber_weathered",
    "timber_bench",
    "roof_tile",
    "roof_tile_moss",
    "bronze_patina",
    "bronze_verdigris",
    "carved_emblem",
    "earth_moss",
    "incense_ash",
)


def smooth_noise(rng, cells_x, cells_y, n):
    grid = rng.random((cells_y, cells_x), dtype=np.float32)
    qx = np.arange(n, dtype=np.float32) * (cells_x / n)
    qy = np.arange(n, dtype=np.float32) * (cells_y / n)
    ix = qx.astype(int)
    iy = qy.astype(int)
    jx = (ix + 1) % cells_x
    jy = (iy + 1) % cells_y
    fx = qx - ix
    fy = qy - iy
    fx = fx * fx * (3.0 - 2.0 * fx)
    fy = fy * fy * (3.0 - 2.0 * fy)
    row0 = grid[iy[:, None], ix] * (1.0 - fx) + grid[iy[:, None], jx] * fx
    row1 = grid[jy[:, None], ix] * (1.0 - fx) + grid[jy[:, None], jx] * fx
    return (row0 * (1.0 - fy[:, None]) + row1 * fy[:, None]).astype(np.float32)


def make_zone_textures(zone, seed, n):
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) / n
    broad = smooth_noise(rng, 6, 6, n)
    med = smooth_noise(rng, 19, 19, n)
    fine = smooth_noise(rng, 57, 57, n)
    grit = smooth_noise(rng, 139, 139, n)
    speck = rng.normal(0.0, 1.0, (n, n)).astype(np.float32)

    height = 0.5 + 0.14 * (broad - 0.5) + 0.16 * (med - 0.5) + 0.12 * (fine - 0.5) + 0.06 * (grit - 0.5)
    rough = np.full((n, n), 0.84, dtype=np.float32) + 0.08 * (fine - 0.5) + 0.05 * (broad - 0.5)
    metal = np.zeros((n, n), dtype=np.float32)

    if zone in ("granite_mono", "granite_pale", "granite_ashlar", "granite_wet", "carved_emblem"):
        base_cols = {
            "granite_mono": (0.37, 0.38, 0.36),
            "granite_pale": (0.47, 0.47, 0.44),
            "granite_ashlar": (0.35, 0.36, 0.34),
            "granite_wet": (0.17, 0.19, 0.18),
            "carved_emblem": (0.41, 0.42, 0.39),
        }
        base = np.array(base_cols[zone], dtype=np.float32)
        crystals = (grit - 0.5) * 0.11 + np.clip(speck * 0.032, -0.06, 0.06)
        veins = np.maximum(0.0, 0.07 - np.abs(med - 0.48)) * (broad > 0.48)
        pits = np.maximum(0.0, 0.28 - fine) * 0.24
        tone = (broad - 0.5) * 0.14 + (med - 0.5) * 0.11 + crystals - veins * 0.65 - pits
        color = base[None, None, :] + tone[..., None]

        # Subtle pale-sage lichen flecks on dry weathered granite
        if zone in ("granite_mono", "granite_pale", "carved_emblem"):
            lichen = np.clip((broad * 0.6 + med * 0.4 - 0.62) * 3.8, 0.0, 0.55)
            lichen_col = np.array((0.40, 0.44, 0.34), dtype=np.float32)
            color = color * (1.0 - lichen[..., None]) + lichen_col * lichen[..., None]

        if zone == "granite_ashlar":
            # Each block face is real geometry, so the map carries no painted joints: only diagonal
            # point-tooling, vertical rain runs and a few pale lichen rosettes.
            tooling = (np.sin(2.0 * pi * ((xx + yy * 0.6) * 52.0 + 0.8 * fine)) * 0.5 + 0.5) ** 3
            runs = np.clip((smooth_noise(rng, 36, 3, n) - 0.55) * 3.0, 0.0, 0.6)
            color = color * (1.0 - 0.24 * runs[..., None]) * (0.97 + 0.05 * tooling[..., None])
            lichen = np.clip((med * 0.5 + grit * 0.5 - 0.70) * 5.0, 0.0, 0.5)
            lichen_col = np.array((0.46, 0.49, 0.38), dtype=np.float32)
            color = color * (1.0 - lichen[..., None]) + lichen_col * lichen[..., None]
            height = height + 0.03 * tooling - 0.02 * runs
            rough = np.clip(0.80 + 0.10 * fine + 0.06 * runs, 0.70, 0.95)
        elif zone == "granite_wet":
            streaks = smooth_noise(rng, 28, 5, n)
            damp = np.clip(0.45 + 0.45 * streaks + 0.2 * (0.5 - yy), 0.15, 0.95)
            color = color * (0.82 + 0.22 * (1.0 - damp[..., None]))
            rough = np.clip(0.32 + 0.24 * (1.0 - damp) + 0.06 * fine, 0.28, 0.62)
        elif zone == "carved_emblem":
            chisel = np.sin(2.0 * pi * (xx * 38.0 + 0.25 * med)) * 0.018
            color = color + chisel[..., None]
            height = height + chisel * 1.5
            rough = np.clip(0.80 + 0.08 * fine, 0.72, 0.92)
        else:
            rough = np.clip(0.82 + 0.10 * fine + 0.05 * (broad - 0.5), 0.72, 0.95)

        height = height - veins * 0.6 - pits * 0.45

    elif zone in ("moss_stone", "moss_waterline"):
        stone_bg = np.array((0.28, 0.30, 0.28) if zone == "moss_stone" else (0.14, 0.17, 0.15), dtype=np.float32)
        moss_lo = np.array((0.15, 0.25, 0.10) if zone == "moss_stone" else (0.09, 0.19, 0.10), dtype=np.float32)
        moss_hi = np.array((0.29, 0.39, 0.16) if zone == "moss_stone" else (0.19, 0.30, 0.14), dtype=np.float32)
        cov = np.clip((broad * 0.55 + med * 0.45 - 0.24) * 2.8, 0.0, 1.0)
        tuft = fine * 0.65 + grit * 0.35
        moss_col = moss_lo * (1.0 - tuft[..., None]) + moss_hi * tuft[..., None]
        color = stone_bg * (1.0 - cov[..., None]) + moss_col * cov[..., None] + 0.04 * (med - 0.5)[..., None]
        height = 0.45 + 0.18 * cov + 0.14 * tuft * cov + 0.06 * (fine - 0.5)
        if zone == "moss_waterline":
            rough = np.clip(0.46 + 0.18 * (1.0 - cov) + 0.10 * fine, 0.38, 0.72)
        else:
            rough = np.clip(0.86 + 0.10 * cov + 0.04 * fine, 0.78, 0.97)

    elif zone in ("timber_lacquer", "timber_weathered", "timber_bench"):
        grain_warp = smooth_noise(rng, 5, 16, n)
        fibers = smooth_noise(rng, 64, 6, n)
        rings = np.sin(2.0 * pi * (xx * 18.0 + 0.7 * grain_warp)) * 0.5 + 0.5
        wood_var = 0.55 * fibers + 0.30 * rings + 0.15 * grit
        if zone == "timber_lacquer":
            # Cinnabar lacquer gone dull with age: crimson coat, grime settled in patches,
            # worn through to brown timber where hands and weather reach it.
            base = np.array((0.44, 0.115, 0.085), dtype=np.float32)
            grime = np.array((0.20, 0.07, 0.055), dtype=np.float32)
            under = np.array((0.25, 0.16, 0.11), dtype=np.float32)
            wear = np.clip((broad * 0.5 + med * 0.5 - 0.60) * 3.2, 0.0, 0.6) * (0.4 + 0.6 * fine)
            dirt = np.clip((0.45 - broad) * 2.0, 0.0, 0.5)
            color = base * (0.86 + 0.22 * wood_var[..., None])
            color = color * (1.0 - dirt[..., None]) + grime * dirt[..., None]
            color = color * (1.0 - wear[..., None]) + under * wear[..., None]
            rough = np.clip(0.42 + 0.30 * wear + 0.12 * dirt + 0.06 * fibers, 0.36, 0.80)
            height = 0.5 + 0.05 * (wood_var - 0.5) - 0.05 * wear
        elif zone == "timber_weathered":
            base = np.array((0.22, 0.17, 0.13), dtype=np.float32)
            splits = np.maximum(0.0, 0.14 - np.abs(fibers - 0.5)) * 2.2
            color = base * (0.78 + 0.34 * wood_var[..., None]) - splits[..., None] * 0.14
            color = color * (0.90 + 0.16 * broad[..., None])
            rough = np.clip(0.76 + 0.14 * (1.0 - fibers) + 0.06 * fine, 0.68, 0.94)
            height = 0.5 + 0.11 * (wood_var - 0.5) - 0.14 * splits
        else:
            base = np.array((0.27, 0.16, 0.10), dtype=np.float32)
            color = base * (0.82 + 0.32 * wood_var[..., None])
            rough = np.clip(0.44 + 0.12 * (1.0 - rings) + 0.06 * fine, 0.38, 0.64)
            height = 0.5 + 0.07 * (wood_var - 0.5)

    elif zone in ("roof_tile", "roof_tile_moss"):
        base = np.array((0.16, 0.18, 0.19), dtype=np.float32)
        flute = np.sin(2.0 * pi * (xx * 8.0)) * 0.5 + 0.5
        lap = (yy * 6.0) % 1.0
        lap_edge = (lap < 0.08).astype(np.float32)
        color = base * (0.82 + 0.24 * flute[..., None] + 0.10 * (broad - 0.5)[..., None])
        color = color * (1.0 - 0.22 * lap_edge[..., None])
        height = 0.45 + 0.16 * flute - 0.10 * lap_edge + 0.04 * (fine - 0.5)
        rough = np.clip(0.50 + 0.16 * (1.0 - flute) + 0.08 * med, 0.42, 0.76)
        if zone == "roof_tile_moss":
            mcov = np.clip((broad * 0.6 + med * 0.4 - 0.40) * 2.6 + 0.25 * (1.0 - flute), 0.0, 0.85)
            mcol = np.array((0.20, 0.29, 0.13), dtype=np.float32)
            color = color * (1.0 - mcov[..., None]) + mcol * mcov[..., None]
            rough = rough * (1.0 - mcov) + 0.90 * mcov
            height = height + 0.06 * mcov * fine

    elif zone in ("bronze_patina", "bronze_verdigris"):
        warm = np.array((0.46, 0.34, 0.18), dtype=np.float32)
        dark = np.array((0.20, 0.16, 0.11), dtype=np.float32)
        verd = np.array((0.24, 0.40, 0.34), dtype=np.float32)
        if zone == "bronze_patina":
            pat = np.clip((broad * 0.55 + med * 0.45 - 0.56) * 2.4, 0.0, 0.42)
            color = dark * (1.0 - med[..., None]) + warm * med[..., None]
            color = color * (1.0 - pat[..., None]) + verd * pat[..., None]
            rough = np.clip(0.32 + 0.24 * pat + 0.08 * fine, 0.26, 0.62)
            metal = np.clip(0.84 - 0.40 * pat, 0.35, 0.88)
        else:
            pat = np.clip((broad * 0.5 + med * 0.5 - 0.26) * 2.2, 0.25, 0.88)
            color = warm * (1.0 - pat[..., None]) + verd * pat[..., None]
            rough = np.clip(0.46 + 0.26 * pat + 0.08 * fine, 0.40, 0.78)
            metal = np.clip(0.70 - 0.45 * pat, 0.18, 0.72)
        height = 0.5 + 0.06 * (med - 0.5) + 0.05 * (fine - 0.5)

    elif zone == "earth_moss":
        loam = np.array((0.16, 0.13, 0.09), dtype=np.float32)
        moss = np.array((0.18, 0.27, 0.11), dtype=np.float32)
        cov = np.clip((broad * 0.6 + med * 0.4 - 0.38) * 2.5, 0.0, 0.85)
        color = loam * (1.0 - cov[..., None]) + moss * cov[..., None] + 0.04 * (grit - 0.5)[..., None]
        height = 0.45 + 0.14 * med + 0.10 * fine
        rough = np.clip(0.90 + 0.08 * grit, 0.84, 0.98)

    else:  # incense_ash
        base = np.array((0.55, 0.53, 0.49), dtype=np.float32)
        char = np.clip((grit - 0.74) * 3.5, 0.0, 0.55)
        color = base * (0.90 + 0.16 * fine[..., None]) * (1.0 - 0.55 * char[..., None])
        height = 0.5 + 0.12 * fine + 0.08 * grit
        rough = np.clip(0.95 + 0.04 * grit, 0.92, 0.99)

    return np.clip(color, 0.0, 1.0), height, np.clip(rough, 0.05, 0.99), np.clip(metal, 0.0, 1.0)


def build_atlas_material():
    albedo = np.ones((MAP_SIZE, MAP_SIZE, 4), dtype=np.float32)
    normal = np.ones((MAP_SIZE, MAP_SIZE, 4), dtype=np.float32)
    roughness = np.ones((MAP_SIZE, MAP_SIZE, 4), dtype=np.float32)
    metallic = np.ones((MAP_SIZE, MAP_SIZE, 4), dtype=np.float32)
    metallic[:, :, :3] = 0.0
    # glTF metallicRoughness layout (R occlusion = 1, G roughness, B metallic): one image, one sampler.
    orm = np.ones((MAP_SIZE, MAP_SIZE, 4), dtype=np.float32)

    inner = CELL - 2 * PAD
    for idx, zone in enumerate(ZONES):
        col, h, r, m = make_zone_textures(zone, 1109 + idx * 31, inner)
        dy, dx = np.gradient(h)
        nx, ny = -dx * 3.4, -dy * 3.4
        inv_l = 1.0 / np.sqrt(nx * nx + ny * ny + 1.0)
        nrm = np.stack((0.5 + 0.5 * nx * inv_l, 0.5 + 0.5 * ny * inv_l, 0.5 + 0.5 * inv_l), axis=-1)
        cx, cy = (idx % 4) * CELL, (idx // 4) * CELL
        orm_cell = np.stack((np.ones_like(r), r, m), axis=-1)
        for dst, src in (
            (albedo, col),
            (normal, nrm),
            (roughness, np.repeat(r[..., None], 3, axis=-1)),
            (metallic, np.repeat(m[..., None], 3, axis=-1)),
            (orm, orm_cell),
        ):
            dst[cy : cy + CELL, cx : cx + CELL, :3] = np.pad(
                np.clip(src, 0.0, 1.0), ((PAD, PAD), (PAD, PAD), (0, 0)), mode="edge"
            )

    EXPORTS.mkdir(parents=True, exist_ok=True)
    imgs = {}
    for label, arr, colorspace in (
        ("Albedo", albedo, "sRGB"),
        ("Normal", normal, "Non-Color"),
        ("Roughness", roughness, "Non-Color"),
        ("Metallic", metallic, "Non-Color"),
        ("ORM", orm, "Non-Color"),
    ):
        img = bpy.data.images.new(f"Bellwood_Ext_{label}_2048", width=MAP_SIZE, height=MAP_SIZE, alpha=False)
        img.colorspace_settings.name = colorspace
        img.pixels.foreach_set(np.ascontiguousarray(arr).ravel())
        img.filepath_raw = str(EXPORTS / f"Bellwood_Ext_{label}_2048.png")
        img.file_format = "PNG"
        img.save()
        img.pack()
        imgs[label] = img

    mat = bpy.data.materials.new("MAT_Bellwood_Extension_Atlas")
    mat.use_nodes = True
    tree = mat.node_tree
    bsdf = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Specular IOR Level"].default_value = 0.35

    tex_col = tree.nodes.new("ShaderNodeTexImage")
    tex_col.image = imgs["Albedo"]
    tree.links.new(tex_col.outputs["Color"], bsdf.inputs["Base Color"])

    # Roughness and Metallic PNGs stay on disk for SurfaceAppearance; the GLB carries the packed ORM.
    tex_orm = tree.nodes.new("ShaderNodeTexImage")
    tex_orm.image = imgs["ORM"]
    sep = tree.nodes.new("ShaderNodeSeparateColor")
    tree.links.new(tex_orm.outputs["Color"], sep.inputs["Color"])
    tree.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    tree.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])

    tex_nrm = tree.nodes.new("ShaderNodeTexImage")
    tex_nrm.image = imgs["Normal"]
    nmap = tree.nodes.new("ShaderNodeNormalMap")
    nmap.inputs["Strength"].default_value = 0.72
    tree.links.new(tex_nrm.outputs["Color"], nmap.inputs["Color"])
    tree.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def atlas_uv(zone, u, v):
    idx = ZONES.index(zone)
    span = CELL - 2 * PAD - 1
    u = max(0.0, min(1.0, u))
    v = max(0.0, min(1.0, v))
    return (
        ((idx % 4) * CELL + PAD + 0.5 + u * span) / MAP_SIZE,
        ((idx // 4) * CELL + PAD + 0.5 + v * span) / MAP_SIZE,
    )


# Sub-mesh family per atlas zone. Pieces export one MeshPart per family (`Piece__Stone` etc.), the
# convention of the other overworld kits, so Roblox can give stone, timber and roof their own collision.
SUB_OF_ZONE = {
    "granite_mono": "Stone", "granite_pale": "Stone", "granite_ashlar": "Stone", "granite_wet": "Stone",
    "moss_stone": "Stone", "moss_waterline": "Stone", "carved_emblem": "Stone",
    "timber_lacquer": "Timber", "timber_weathered": "Timber", "timber_bench": "Timber",
    "roof_tile": "Roof", "roof_tile_moss": "Roof",
    "bronze_patina": "Bronze", "bronze_verdigris": "Bronze", "incense_ash": "Bronze",
    "earth_moss": "Earth",
}

SUB_ORDER = ("Stone", "Timber", "Roof", "Bronze", "Earth")
SPLIT_AT = 17_000  # cut a family into _2 before it nears TRI_LIMIT


def primitive(kind, closed=True):
    """Each top-level primitive call is one weld group, logged for the offline orientation and support checks."""
    def wrap(fn):
        def inner(self, *args, **kwargs):
            if self.depth:
                return fn(self, *args, **kwargs)
            self.group += 1
            f0 = len(self.faces)
            self.depth += 1
            try:
                fn(self, *args, **kwargs)
            finally:
                self.depth -= 1
            is_closed = closed(args, kwargs) if callable(closed) else closed
            self.prims.append((kind, f0, len(self.faces), is_closed, self.group))
        return inner
    return wrap


def _cyl_closed(args, kwargs):
    return kwargs.get("cap0", True) and kwargs.get("cap1", True)


class BellwoodMesh:
    """Pure-bpy procedural mesh builder with chipped granite, carved reliefs, and atlas UVs."""

    def __init__(self, seed):
        self.rng = Random(seed)
        self.verts = []
        self.faces = []
        self.face_uvs = []
        self.face_zone = []
        self.face_group = []
        self.smooth = set()
        self.group = 0
        self.depth = 0
        self.prims = []

    def begin_group(self, kind):
        """Open a weld group for faces added directly (roof pans, fascia) rather than through a primitive."""
        self.group += 1
        self.prims.append([kind, len(self.faces), None, False, self.group])

    def end_group(self):
        self.prims[-1][2] = len(self.faces)
        self.prims[-1] = tuple(self.prims[-1])

    def add_face(self, pts, zone, uv=None, smooth=False, moss_top=0.0, waterline=None):
        clean = []
        for p in pts:
            q = Vector(p)
            if not clean or (q - clean[-1]).length > 1e-6:
                clean.append(q)
        while len(clean) > 1 and (clean[0] - clean[-1]).length <= 1e-6:
            clean.pop()
        if len(clean) < 3:
            return
        if uv is not None and len(clean) != len(pts):
            uv = None
        pts = clean
        # Newell normal: stays correct when a quad collapses to a triangle at a roof hip or a cone tip.
        nrm = Vector((0.0, 0.0, 0.0))
        for i, a in enumerate(pts):
            b = pts[(i + 1) % len(pts)]
            nrm.x += (a.y - b.y) * (a.z + b.z)
            nrm.y += (a.z - b.z) * (a.x + b.x)
            nrm.z += (a.x - b.x) * (a.y + b.y)
        if nrm.length < 1e-9:
            return
        nrm.normalize()

        chosen = zone
        avg_z = sum(p[2] for p in pts) / len(pts)
        if waterline is not None and zone in ("granite_mono", "granite_pale", "granite_ashlar"):
            if avg_z < waterline - 0.15:
                chosen = "granite_wet"
            elif avg_z < waterline + 0.75 and self.rng.random() < 0.72:
                chosen = "moss_waterline"
        if moss_top > 0.0 and nrm.z > 0.58 and chosen in ("granite_mono", "granite_pale", "granite_ashlar"):
            if self.rng.random() < moss_top:
                chosen = "moss_stone"

        base = len(self.verts)
        self.verts.extend((float(p[0]), float(p[1]), float(p[2])) for p in pts)
        f_idx = len(self.faces)
        self.faces.append(tuple(range(base, base + len(pts))))
        self.face_zone.append(chosen)
        self.face_group.append(self.group)
        if smooth:
            self.smooth.add(f_idx)

        if uv is None:
            major = max(range(3), key=lambda k: abs(nrm[k]))
            axes = ((1, 2), (0, 2), (0, 1))[major]
            us = [p[axes[0]] for p in pts]
            vs = [p[axes[1]] for p in pts]
            u0, v0_ = min(us), min(vs)
            span = max(max(us) - u0, max(vs) - v0_, 1.8)
            su = self.rng.uniform(0.02, 0.12)
            sv = self.rng.uniform(0.02, 0.12)
            scale = 0.84 / span
            uv = [(su + (u - u0) * scale, sv + (v - v0_) * scale) for u, v in zip(us, vs)]
        self.face_uvs.append([atlas_uv(chosen, u, v) for u, v in uv])

    @primitive("extrude")
    def extrude_beveled(self, outline, depth0, depth1, axis, zone, bevel=0.08, xform=None,
                        moss_top=0.0, waterline=None, disp=0.0):
        """Extrude CCW 2D profile along Y or Z with beveled end rims and optional stone noise."""
        n = len(outline)
        cx = sum(p[0] for p in outline) / n
        cy = sum(p[1] for p in outline) / n
        lip = min(bevel, abs(depth1 - depth0) * 0.24)
        rings = []
        for d, inset in ((depth0, True), (depth0 + lip, False), (depth1 - lip, False), (depth1, True)):
            ring = []
            for u, v in outline:
                dist = max(0.001, hypot(u - cx, v - cy))
                if inset and bevel > 0.0:
                    k = min(0.24, bevel / dist)
                    uu = u + (cx - u) * k
                    vv = v + (cy - v) * k
                else:
                    uu, vv = u, v
                pt = Vector((uu, d, vv) if axis == "Y" else (uu, vv, d))
                if disp > 0.0:
                    pt.x += self.rng.uniform(-disp, disp)
                    pt.y += self.rng.uniform(-disp, disp)
                    pt.z += self.rng.uniform(-disp * 0.7, disp * 0.7)
                if xform is not None:
                    pt = xform @ pt
                ring.append(pt)
            rings.append(ring)

        if axis == "Y":
            self.add_face(rings[0], zone, moss_top=moss_top, waterline=waterline)
            self.add_face(list(reversed(rings[3])), zone, moss_top=moss_top, waterline=waterline)
            for layer in range(3):
                r0, r1 = rings[layer], rings[layer + 1]
                for i in range(n):
                    j = (i + 1) % n
                    self.add_face([r0[j], r0[i], r1[i], r1[j]], zone, moss_top=moss_top, waterline=waterline)
        else:
            self.add_face(list(reversed(rings[0])), zone, moss_top=moss_top, waterline=waterline)
            self.add_face(rings[3], zone, moss_top=moss_top, waterline=waterline)
            for layer in range(3):
                r0, r1 = rings[layer], rings[layer + 1]
                for i in range(n):
                    j = (i + 1) % n
                    self.add_face([r0[i], r0[j], r1[j], r1[i]], zone, moss_top=moss_top, waterline=waterline)

    @primitive("stone_block")
    def stone_block(self, cx, cy, z0, w, d, h, zone="granite_ashlar", chip=0.14, bevel=0.09,
                    xform=None, moss_top=0.18, waterline=None, disp=0.025):
        """Hand-hewn granite block with asymmetric chipped corners and subtle surface irregularity."""
        cmax = min(w, h) * chip
        c0, c1, c2, c3 = (self.rng.uniform(0.35, 1.0) * cmax for _ in range(4))
        x0, x1, z1 = cx - w * 0.5, cx + w * 0.5, z0 + h
        if chip > 0.0:
            outline = [
                (x0 + c0, z0), (x1 - c1, z0), (x1, z0 + c1), (x1, z1 - c2),
                (x1 - c2, z1), (x0 + c3, z1), (x0, z1 - c3), (x0, z0 + c0),
            ]
        else:
            outline = [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
        bev = min(bevel, 0.18 * min(w, d, h))
        self.extrude_beveled(outline, cy - d * 0.5, cy + d * 0.5, "Y", zone, bev, xform,
                             moss_top=moss_top, waterline=waterline, disp=disp)

    @primitive("box")
    def box(self, cx, cy, z0, w, d, h, zone="timber_lacquer", bevel=0.03, xform=None, moss_top=0.0, waterline=None):
        x0, x1, y0, y1 = cx - w * 0.5, cx + w * 0.5, cy - d * 0.5, cy + d * 0.5
        if bevel > 0.0:
            k = min(bevel, w * 0.25, d * 0.25)
            outline = [
                (x0 + k, y0), (x1 - k, y0), (x1, y0 + k), (x1, y1 - k),
                (x1 - k, y1), (x0 + k, y1), (x0, y1 - k), (x0, y0 + k),
            ]
        else:
            outline = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
        self.extrude_beveled(outline, z0, z0 + h, "Z", zone, bevel * 0.7, xform,
                             moss_top=moss_top, waterline=waterline, disp=0.0)

    @primitive("cylinder", _cyl_closed)
    def cylinder(self, p0, p1, r0, r1, zone, sides=10, smooth=True, cap0=True, cap1=True, xform=None):
        a, b = Vector(p0), Vector(p1)
        axis = b - a
        if axis.length < 1e-6:
            return
        axis.normalize()
        ref = Vector((0, 0, 1)) if abs(axis.z) < 0.92 else Vector((1, 0, 0))
        u = axis.cross(ref).normalized()
        v = axis.cross(u)
        lo, hi = [], []
        for k in range(sides):
            ang = 2.0 * pi * k / sides
            d = u * cos(ang) + v * sin(ang)
            pa = a + d * r0
            pb = b + d * r1
            if xform is not None:
                pa, pb = xform @ pa, xform @ pb
            lo.append(pa)
            hi.append(pb)
        if cap0:
            self.add_face(list(reversed(lo)), zone, smooth=False)
        if cap1:
            self.add_face(hi, zone, smooth=False)
        for k in range(sides):
            j = (k + 1) % sides
            uv = [(k / sides, 0.0), ((k + 1) / sides, 0.0), ((k + 1) / sides, 1.0), (k / sides, 1.0)]
            self.add_face([lo[k], lo[j], hi[j], hi[k]], zone, uv=uv, smooth=smooth)

    @primitive("lathe")
    def lathe(self, cx, cy, profile, zone, sides=14, smooth=True, xform=None, moss_top=0.0, waterline=None):
        rings = []
        for r, z in profile:
            ring = []
            for k in range(sides):
                ang = 2.0 * pi * k / sides
                pt = Vector((cx + r * cos(ang), cy + r * sin(ang), z))
                if xform is not None:
                    pt = xform @ pt
                ring.append(pt)
            rings.append(ring)
        if profile[0][0] > 1e-4:
            self.add_face(list(reversed(rings[0])), zone, moss_top=moss_top, waterline=waterline)
        if profile[-1][0] > 1e-4:
            self.add_face(rings[-1], zone, moss_top=moss_top, waterline=waterline)
        nr = len(rings) - 1
        for i in range(nr):
            for k in range(sides):
                j = (k + 1) % sides
                uv = [(k / sides, i / nr), ((k + 1) / sides, i / nr), ((k + 1) / sides, (i + 1) / nr), (k / sides, (i + 1) / nr)]
                self.add_face([rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]],
                              zone, uv=uv, smooth=smooth, moss_top=moss_top, waterline=waterline)

    @primitive("boulder")
    def boulder(self, cx, cy, cz, rx, ry, rz, zone="granite_mono", sides=9, rings=5,
                flat_top=False, flat_bottom=False, moss_top=0.45, waterline=None, xform=None, rough=0.14):
        """Irregular weathered granite rock or stepping stone with organic facet noise."""
        verts_grid = []
        # Deterministic phase offsets per boulder
        p1, p2, p3 = self.rng.uniform(0, 6.28), self.rng.uniform(0, 6.28), self.rng.uniform(0, 6.28)
        for row in range(1, rings):
            lat = -0.5 * pi + pi * row / rings
            cl, sl = cos(lat), sin(lat)
            ring = []
            for k in range(sides):
                a = 2.0 * pi * k / sides
                wob = 1.0 + rough * (0.55 * sin(2 * a + p1) + 0.35 * cos(3 * a + lat * 2 + p2) + self.rng.uniform(-0.35, 0.35))
                x = rx * wob * cos(a) * cl
                y = ry * wob * sin(a) * cl
                z = rz * (0.95 + 0.12 * sin(a * 2 + p3)) * sl
                if flat_top and z > rz * 0.52:
                    z = rz * (0.56 + 0.06 * sin(a + p1))
                if flat_bottom and z < -rz * 0.55:
                    z = -rz * 0.58
                pt = Vector((cx + x, cy + y, cz + z))
                if xform is not None:
                    pt = xform @ pt
                ring.append(pt)
            verts_grid.append(ring)

        bot = Vector((cx, cy, cz - (rz * 0.58 if flat_bottom else rz)))
        top = Vector((cx, cy, cz + (rz * 0.58 if flat_top else rz)))
        if xform is not None:
            bot, top = xform @ bot, xform @ top

        for k in range(sides):
            j = (k + 1) % sides
            self.add_face([bot, verts_grid[0][j], verts_grid[0][k]], zone, smooth=True, moss_top=moss_top, waterline=waterline)
        for r in range(len(verts_grid) - 1):
            for k in range(sides):
                j = (k + 1) % sides
                self.add_face([verts_grid[r][k], verts_grid[r][j], verts_grid[r + 1][j], verts_grid[r + 1][k]],
                              zone, smooth=True, moss_top=moss_top, waterline=waterline)
        for k in range(sides):
            j = (k + 1) % sides
            self.add_face([top, verts_grid[-1][k], verts_grid[-1][j]], zone, smooth=True, moss_top=moss_top, waterline=waterline)

    @primitive("stepping_stone")
    def stepping_stone(self, cx, cy, rx, ry, top_z, base_z, water_z, yaw=0.0, sides=11, rough=0.12,
                       worn="granite_pale"):
        """Ford stepping stone: a low dome rubbed bare where feet land, a moss collar on the shoulder,
        a green band at the waterline and dark wet stone below. One wobble outline runs through every
        ring and the UVs wrap continuously, so the top never breaks into per-facet patches."""
        p1, p2 = self.rng.uniform(0.0, 2.0 * pi), self.rng.uniform(0.0, 2.0 * pi)
        cyw, syw = cos(yaw), sin(yaw)
        # (radius factor, z) from the bed up to the rim of the worn top, and the zone of the band above each ring
        profile = [
            (0.62, base_z, "granite_wet"),  # narrow foot so neighbouring stones never share a bed face
            (0.97, water_z - 0.55, "granite_wet"),
            (1.03, water_z - 0.06, "moss_waterline"),
            (1.00, max(top_z - 0.40, water_z + 0.06), "moss_stone"),
            (0.92, top_z - 0.15, "granite_mono"),
            (0.74, top_z - 0.03, None),
        ]
        assert all(a[1] < b[1] for a, b in zip(profile, profile[1:])), "stepping stone rings must rise"
        angles = [2.0 * pi * k / sides for k in range(sides)]
        wob = [1.0 + rough * (0.55 * sin(2 * a + p1) + 0.35 * cos(3 * a + p2)) + self.rng.uniform(-0.04, 0.04)
               for a in angles]

        def place(lx, ly, z):
            return Vector((cx + lx * cyw - ly * syw, cy + lx * syw + ly * cyw, z))

        rings = []
        for rf, z, _ in profile:
            rings.append([place(rx * rf * wob[k] * cos(a), ry * rf * wob[k] * sin(a), z)
                          for k, a in enumerate(angles)])
        z_span = max(0.5, top_z - base_z)
        self.add_face(list(reversed(rings[0])), "granite_wet")
        for i in range(len(rings) - 1):
            zone = profile[i][2]
            v0 = (profile[i][1] - base_z) / z_span
            v1 = (profile[i + 1][1] - base_z) / z_span
            for k in range(sides):
                j = (k + 1) % sides
                u0, u1 = k / sides, (k + 1) / sides
                self.add_face([rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]], zone,
                              uv=[(u0, v0), (u1, v0), (u1, v1), (u0, v1)], smooth=True)
        # Worn top: a shallow dome mapped once in plan, so the fan reads as one rubbed face
        apex = place(0.0, 0.0, top_z + 0.04)
        reach = 2.3 * max(rx, ry)

        def plan_uv(p):
            return (0.5 + (p.x - cx) / reach, 0.5 + (p.y - cy) / reach)

        top = rings[-1]
        for k in range(sides):
            j = (k + 1) % sides
            self.add_face([apex, top[k], top[j]], worn, uv=[plan_uv(apex), plan_uv(top[k]), plan_uv(top[j])],
                          smooth=True)

    @primitive("stud", False)
    def bronze_stud(self, center, normal_dir, radius=0.14, height=0.11, zone="bronze_patina", xform=None):
        """Low-poly hemispherical bronze door stud."""
        c = Vector(center)
        n = Vector(normal_dir).normalized()
        ref = Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((1, 0, 0))
        u = n.cross(ref).normalized()
        v = n.cross(u)
        sides = 6
        r_mid = radius * 0.74
        ring0, ring1 = [], []
        for k in range(sides):
            ang = 2.0 * pi * k / sides
            d = u * cos(ang) + v * sin(ang)
            p0 = c + d * radius
            p1 = c + d * r_mid + n * (height * 0.58)
            if xform is not None:
                p0, p1 = xform @ p0, xform @ p1
            ring0.append(p0)
            ring1.append(p1)
        tip = c + n * height
        if xform is not None:
            tip = xform @ tip
        for k in range(sides):
            j = (k + 1) % sides
            self.add_face([ring0[k], ring0[j], ring1[j], ring1[k]], zone, smooth=True)
            self.add_face([ring1[k], ring1[j], tip], zone, smooth=True)

    def _relief(self, to_pt, top, zone, sink=0.06, flare=1.0):
        """Raised relief: a local CCW top polygon walled down past the stone face (local z < 0),
        so a carving never shows a gap where it meets a chipped, displaced face."""
        cx = sum(p[0] for p in top) / len(top)
        cy = sum(p[1] for p in top) / len(top)
        tp = [to_pt(*p) for p in top]
        bp = [to_pt((x - cx) * flare + cx, (y - cy) * flare + cy, -sink) for x, y, _ in top]
        self.add_face(tp, zone)
        for i in range(len(top)):
            j = (i + 1) % len(top)
            self.add_face([bp[i], bp[j], tp[j], tp[i]], zone)

    @staticmethod
    def _emblem_frame(cx, cy, cz, facing, xform):
        """Right-handed frame on a stone face: u across, v up the face, n out of the stone."""
        if facing == "-Y":
            u_ax, v_ax, n_ax = Vector((1, 0, 0)), Vector((0, 0, 1)), Vector((0, -1, 0))
        elif facing == "+Y":
            u_ax, v_ax, n_ax = Vector((-1, 0, 0)), Vector((0, 0, 1)), Vector((0, 1, 0))
        else:  # +Z: a horizontal face such as the offering table
            u_ax, v_ax, n_ax = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
        origin = Vector((cx, cy, cz))

        def to_pt(x, y, z):
            p = origin + u_ax * x + v_ax * y + n_ax * z
            return (xform @ p) if xform is not None else p
        return to_pt

    @primitive("wheel", False)
    def wheel_emblem(self, cx, cy, cz, radius, depth=0.10, spokes=8, zone="carved_emblem",
                     facing="-Y", xform=None, sink=0.06):
        """Shallow eight-spoke wheel relief (no crosses or letters): rim, hub boss and spokes."""
        to_pt = self._emblem_frame(cx, cy, cz, facing, xform)
        segs = 16
        r_out, r_in = radius, radius * 0.78
        for k in range(segs):
            a0, a1 = 2.0 * pi * k / segs, 2.0 * pi * (k + 1) / segs
            c0, s0, c1, s1 = cos(a0), sin(a0), cos(a1), sin(a1)
            self.add_face([to_pt(r_in * c0, r_in * s0, depth), to_pt(r_out * c0, r_out * s0, depth),
                           to_pt(r_out * c1, r_out * s1, depth), to_pt(r_in * c1, r_in * s1, depth)], zone)
            self.add_face([to_pt(r_out * c0, r_out * s0, -sink), to_pt(r_out * c1, r_out * s1, -sink),
                           to_pt(r_out * c1, r_out * s1, depth), to_pt(r_out * c0, r_out * s0, depth)], zone)
            self.add_face([to_pt(r_in * c1, r_in * s1, -sink), to_pt(r_in * c0, r_in * s0, -sink),
                           to_pt(r_in * c0, r_in * s0, depth), to_pt(r_in * c1, r_in * s1, depth)], zone)
        r_hub = radius * 0.24
        self._relief(to_pt, [(r_hub * cos(2 * pi * k / 8), r_hub * sin(2 * pi * k / 8), depth * 1.15)
                             for k in range(8)], zone, sink)
        # Spokes sit 22.5 degrees off the axes so the wheel never reads as an upright cross.
        sw = radius * 0.065
        r0, r1, h = r_hub * 0.85, r_in * 1.04, depth * 0.78
        for k in range(spokes):
            ang = 2.0 * pi * (k + 0.5) / spokes
            ca, sa = cos(ang), sin(ang)
            tx, ty = -sa * sw, ca * sw
            self._relief(to_pt, [(r0 * ca - tx, r0 * sa - ty, h), (r1 * ca - tx, r1 * sa - ty, h),
                                 (r1 * ca + tx, r1 * sa + ty, h), (r0 * ca + tx, r0 * sa + ty, h)], zone, sink)

    @primitive("lotus", False)
    def lotus_emblem(self, cx, cy, cz, radius, depth=0.09, petals=8, zone="carved_emblem",
                     facing="-Y", xform=None, sink=0.06):
        """Shallow eight-petal lotus relief: a raised seed-pod core ringed by pointed petals."""
        to_pt = self._emblem_frame(cx, cy, cz, facing, xform)
        r_core = radius * 0.28
        self._relief(to_pt, [(r_core * cos(2 * pi * k / 8), r_core * sin(2 * pi * k / 8), depth * 1.1)
                             for k in range(8)], zone, sink)
        r0, rm, rt, w_mid = r_core * 0.92, radius * 0.62, radius, radius * 0.24
        for k in range(petals):
            ang = 2.0 * pi * (k + 0.5) / petals
            ca, sa = cos(ang), sin(ang)
            px, py = -sa, ca
            self._relief(to_pt, [
                (r0 * ca, r0 * sa, depth * 0.55),
                (rm * ca - px * w_mid, rm * sa - py * w_mid, depth * 0.95),
                (rt * ca, rt * sa, depth * 0.40),
                (rm * ca + px * w_mid, rm * sa + py * w_mid, depth * 0.95),
            ], zone, sink, flare=1.06)

    def _split_oversize(self, face_ids, limit=None):
        """Cut one family's faces into chunks under the limit, between whole primitives at the spatial median."""
        limit = SPLIT_AT if limit is None else limit
        tris = sum(len(self.faces[f]) - 2 for f in face_ids)
        if tris <= limit:
            return [face_ids]
        groups = {}
        for f in face_ids:
            groups.setdefault(self.face_group[f], []).append(f)
        if len(groups) < 2:
            raise ValueError(f"a single primitive exceeds {limit} tris")
        cents = {}
        for g, fs in groups.items():
            pts = [self.verts[v] for f in fs for v in self.faces[f]]
            cents[g] = [sum(p[i] for p in pts) / len(pts) for i in range(3)]
        spans = [max(c[i] for c in cents.values()) - min(c[i] for c in cents.values()) for i in range(3)]
        axis = spans.index(max(spans))
        order = sorted(groups, key=lambda g: cents[g][axis])
        first, acc = set(), 0
        for g in order:
            if acc >= tris / 2:
                break
            first.add(g)
            acc += sum(len(self.faces[f]) - 2 for f in groups[g])
        a = sorted(f for g in order if g in first for f in groups[g])
        b = sorted(f for g in order if g not in first for f in groups[g])
        return self._split_oversize(a, limit) + self._split_oversize(b, limit)

    def weld(self, face_ids, offset=(0.0, 0.0)):
        """Merge coincident corners inside each primitive (so smooth faces shade smoothly) and drop
        faces that welding collapses or duplicates. Returns verts, faces, per-loop uvs, smooth flags."""
        ox, oy = offset
        index, verts = {}, []
        faces, uvs, smooth, seen = [], [], [], set()
        for f_idx in face_ids:
            g = self.face_group[f_idx]
            idxs = []
            for vi in self.faces[f_idx]:
                x, y, z = self.verts[vi]
                key = (g, round(x, 4), round(y, 4), round(z, 4))
                j = index.get(key)
                if j is None:
                    j = index[key] = len(verts)
                    verts.append((x - ox, y - oy, z))
                idxs.append(j)
            kept = [(j, uv) for n, (j, uv) in enumerate(zip(idxs, self.face_uvs[f_idx])) if j != idxs[n - 1]]
            if len(kept) < 3 or len({j for j, _ in kept}) != len(kept):
                continue
            sig = frozenset(j for j, _ in kept)
            if sig in seen:
                continue
            seen.add(sig)
            faces.append([j for j, _ in kept])
            uvs.append([uv for _, uv in kept])
            smooth.append(f_idx in self.smooth)
        return verts, faces, uvs, smooth

    def piece_offset(self, recenter):
        if not (recenter and self.verts):
            return (0.0, 0.0)
        xs = [v[0] for v in self.verts]
        ys = [v[1] for v in self.verts]
        return (0.5 * (min(xs) + max(xs)), 0.5 * (min(ys) + max(ys)))

    def sub_parts(self, name):
        """[(object name, face ids)]: one `Piece__Sub` per material family, oversize families cut into _2, _3."""
        by_sub = {}
        for f_idx, zone in enumerate(self.face_zone):
            by_sub.setdefault(SUB_OF_ZONE[zone], []).append(f_idx)
        parts = []
        for sub in SUB_ORDER:
            if sub not in by_sub:
                continue
            for k, chunk in enumerate(self._split_oversize(by_sub[sub])):
                parts.append((f"{name}__{sub}" + (f"_{k + 1}" if k else ""), chunk))
        return parts

    def to_objects(self, name, mat, collection, recenter=False):
        offset = self.piece_offset(recenter)
        objs = []
        for obj_name, face_ids in self.sub_parts(name):
            verts, faces, uvs, smooth = self.weld(face_ids, offset)
            mesh = bpy.data.meshes.new(obj_name)
            mesh.from_pydata(verts, [], faces)
            if mesh.validate(verbose=False):
                raise ValueError(f"{obj_name}: mesh.validate had to repair the geometry")
            mesh.update()
            loop_verts = [0] * len(mesh.loops)
            mesh.loops.foreach_get("vertex_index", loop_verts)
            if loop_verts != [j for f in faces for j in f]:
                raise ValueError(f"{obj_name}: loop order differs from the face list")
            mesh.materials.append(mat)
            uv_layer = mesh.uv_layers.new(name="BellwoodAtlas")
            uv_layer.data.foreach_set("uv", [c for f in uvs for uv in f for c in uv])
            mesh.polygons.foreach_set("use_smooth", smooth)
            mesh.set_sharp_from_angle(angle=radians(48.0))
            mesh.update()
            obj = bpy.data.objects.new(obj_name, mesh)
            collection.objects.link(obj)
            objs.append(obj)
        return objs, offset


# ---------------------------------------------------------------------------
# Shared architectural helpers (East-Asian curved roof, dougong brackets, stone drum base)
# ---------------------------------------------------------------------------

def stone_drum_base(m, cx, cy, z0, r_col, h=1.25, xform=None):
    """Traditional East-Asian carved granite drum base (zhuchu) under timber columns."""
    r = r_col * 1.38
    m.stone_block(cx, cy, z0, r * 2.15, r * 2.15, h * 0.36, "granite_pale", chip=0.10, bevel=0.08,
                  xform=xform, moss_top=0.25, disp=0.015)
    profile = [
        (r * 0.96, z0 + h * 0.34),
        (r * 1.08, z0 + h * 0.56),
        (r * 1.02, z0 + h * 0.80),
        (r_col * 1.05, z0 + h),
    ]
    m.lathe(cx, cy, profile, "granite_mono", sides=10, smooth=True, xform=xform, moss_top=0.18)


def dougong_cluster(m, cx, cy, z0, span_dir="Y", scale=1.0, xform=None):
    """Stepped East-Asian timber bracket cluster supporting cantilevered eaves."""
    s = scale
    # Bearing block (dou)
    m.box(cx, cy, z0, 1.35 * s, 1.35 * s, 0.55 * s, "timber_lacquer", bevel=0.04, xform=xform)
    # Three stepped bracket arms (gong). Arms are unbevelled: the brackets sit 11+ studs up, where a
    # 0.03 bevel cannot be seen, and a bevelled box costs 60 tris against 12. The cross arm is a
    # little shallower than the main arm so their top and bottom faces never share a plane.
    for tier, (w_arm, h_arm, dz) in enumerate(((2.5, 0.50, 0.52), (3.6, 0.52, 1.00), (4.6, 0.54, 1.48))):
        z_arm, z_cross, h_cross = z0 + dz * s, z0 + (dz + 0.03) * s, (h_arm - 0.06) * s
        cross = (1.5 + tier * 0.65) * s
        if span_dir == "Y":
            m.box(cx, cy, z_arm, 0.72 * s, w_arm * s, h_arm * s, "timber_lacquer", bevel=0.0, xform=xform)
            m.box(cx, cy, z_cross, cross, 0.68 * s, h_cross, "timber_lacquer", bevel=0.0, xform=xform)
        else:
            m.box(cx, cy, z_arm, w_arm * s, 0.72 * s, h_arm * s, "timber_lacquer", bevel=0.0, xform=xform)
            m.box(cx, cy, z_cross, 0.68 * s, cross, h_cross, "timber_lacquer", bevel=0.0, xform=xform)


def curved_hip_gable_roof(
    m,
    z_eave,
    half_x,
    half_y,
    ridge_half_x,
    rise,
    eave_flare=2.2,
    rib_spacing=1.55,
    slope_steps=4,
    ruin_fn=None,
    xform=None,
    bronze_finials=True,
    rafter_step=2.6,
):
    """East-Asian concave hip-and-gable roof with upturned corner eaves, tile ribs, and rafters."""

    def roof_pt(u, t, side_y):
        """u in [-1, 1] along X, t in [0, 1] from ridge (0) to eave (1), side_y in (-1, +1)."""
        x_ridge = u * ridge_half_x
        x_eave = u * half_x
        # Slight outward kick at the upturned corners
        corner_u = abs(u) ** 2.3
        out_kick = eave_flare * 0.34 * corner_u * (t ** 1.9)
        x = x_ridge + (x_eave - x_ridge) * t + (1.0 if u >= 0 else -1.0) * out_kick * 0.75
        y = side_y * (half_y * t + out_kick * 0.65)
        # Concave sweep down from ridge + sharp upturned corner flare
        z = z_eave + rise * ((1.0 - t) ** 1.62) + eave_flare * corner_u * (t ** 2.05)
        return Vector((x, y, z))

    def gable_pt(u_y, t, side_x):
        """Hip slopes on the +/-X ends: u_y in [-1, 1] along Y, t in [0, 1] from ridge end to outer eave."""
        corner_v = abs(u_y) ** 2.1
        out_kick = eave_flare * 0.34 * corner_v * (t ** 1.9)
        x = side_x * (ridge_half_x + (half_x - ridge_half_x) * t + out_kick * 0.75)
        y = u_y * (half_y * t + out_kick * 0.65)
        z = z_eave + rise * ((1.0 - t) ** 1.62) + eave_flare * corner_v * (t ** 2.05)
        return Vector((x, y, z))

    def xf(p):
        return (xform @ p) if xform is not None else p

    # 1. Under-deck sheathing and main roof surface (front/back slopes)
    nx = max(8, int(round((2.0 * half_x) / rib_spacing)))
    for side_y in (-1, 1):
        # Pans wind counter-clockwise seen from above the slope, so the tiles face the sky and the
        # sheathing faces the ground: Roblox culls back faces, so a flipped pan would vanish.
        m.begin_group("roof_pan")
        for ix in range(nx):
            u0 = -1.0 + 2.0 * ix / nx
            u1 = -1.0 + 2.0 * (ix + 1) / nx
            um = 0.5 * (u0 + u1)
            for it in range(slope_steps):
                t0 = it / slope_steps
                t1 = (it + 1) / slope_steps
                tm = 0.5 * (t0 + t1)
                if ruin_fn is not None and ruin_fn(um * half_x, side_y * half_y * tm, tm):
                    continue
                p00 = roof_pt(u0, t0, side_y)
                p10 = roof_pt(u1, t0, side_y)
                p11 = roof_pt(u1, t1, side_y)
                p01 = roof_pt(u0, t1, side_y)
                thick = Vector((0, 0, -0.45))
                zone = "roof_tile_moss" if (t1 > 0.65 and m.rng.random() < 0.42) else "roof_tile"
                # Top tile pan
                if side_y > 0:
                    m.add_face([xf(p00), xf(p10), xf(p11), xf(p01)], zone)
                    m.add_face([xf(p01 + thick), xf(p11 + thick), xf(p10 + thick), xf(p00 + thick)], "timber_weathered")
                else:
                    m.add_face([xf(p01), xf(p11), xf(p10), xf(p00)], zone)
                    m.add_face([xf(p00 + thick), xf(p10 + thick), xf(p11 + thick), xf(p01 + thick)], "timber_weathered")
                # Eave fascia edge
                if it == slope_steps - 1:
                    if side_y > 0:
                        m.add_face([xf(p01), xf(p11), xf(p11 + thick), xf(p01 + thick)], "timber_lacquer")
                    else:
                        m.add_face([xf(p11), xf(p01), xf(p01 + thick), xf(p11 + thick)], "timber_lacquer")
        m.end_group()

        # Raised cylindrical tile ribs (tongwa) along slope
        rib_step_idx = max(1, nx // min(nx, 22))
        for ix in range(0, nx + 1, rib_step_idx):
            u = -1.0 + 2.0 * ix / nx
            z_jit = m.rng.uniform(-0.04, 0.05)
            for it in range(slope_steps):
                t0 = it / slope_steps
                t1 = (it + 1) / slope_steps
                if ruin_fn is not None and ruin_fn(u * half_x, side_y * half_y * 0.5 * (t0 + t1), 0.5 * (t0 + t1)):
                    continue
                a = roof_pt(u, t0, side_y) + Vector((0, 0, 0.14 + z_jit))
                b = roof_pt(u, t1, side_y) + Vector((0, 0, 0.14 + z_jit))
                z_tile = "roof_tile_moss" if (t1 > 0.70 and m.rng.random() < 0.38) else "roof_tile"
                m.cylinder(a, b, 0.19, 0.19, z_tile, sides=4, smooth=False, cap0=(it == 0), cap1=(it == slope_steps - 1), xform=xform)

        # Exposed underside eaves rafters
        n_raf = max(6, int(round((2.0 * half_x * 0.88) / rafter_step)))
        for ir in range(n_raf + 1):
            u = -0.88 + 1.76 * ir / n_raf
            t_end = 0.96
            droop = 0.0
            if ruin_fn is not None and ruin_fn(u * half_x, side_y * half_y * 0.72, 0.72):
                # In the collapse, a snapped stub stays only where tiles still hold its upper end; with the
                # tiles gone above it, each stub sags on its own by up to half a stud
                if ruin_fn(u * half_x, side_y * half_y * 0.2, 0.2) or m.rng.random() >= 0.65:
                    continue
                t_end = m.rng.uniform(0.32, 0.62)
                droop = m.rng.uniform(0.12, 0.50)
            a = roof_pt(u, 0.15, side_y) + Vector((0, 0, -0.58))
            b = roof_pt(u, t_end, side_y) + Vector((0, 0, -0.58 - droop))
            m.cylinder(a, b, 0.17, 0.15, "timber_weathered", sides=4, smooth=False, xform=xform)

    # 2. Hip end slopes (+/-X)
    ny = max(6, int(round((2.0 * half_y) / (rib_spacing * 1.15))))
    for side_x in (-1, 1):
        m.begin_group("roof_pan")
        for iy in range(ny):
            v0 = -1.0 + 2.0 * iy / ny
            v1 = -1.0 + 2.0 * (iy + 1) / ny
            vm = 0.5 * (v0 + v1)
            for it in range(slope_steps):
                t0 = it / slope_steps
                t1 = (it + 1) / slope_steps
                tm = 0.5 * (t0 + t1)
                if ruin_fn is not None and ruin_fn(side_x * (ridge_half_x + (half_x - ridge_half_x) * tm), vm * half_y * tm, tm):
                    continue
                p00 = gable_pt(v0, t0, side_x)
                p10 = gable_pt(v1, t0, side_x)
                p11 = gable_pt(v1, t1, side_x)
                p01 = gable_pt(v0, t1, side_x)
                thick = Vector((0, 0, -0.45))
                zone = "roof_tile_moss" if (t1 > 0.65 and m.rng.random() < 0.42) else "roof_tile"
                if side_x < 0:
                    m.add_face([xf(p00), xf(p10), xf(p11), xf(p01)], zone)
                    m.add_face([xf(p01 + thick), xf(p11 + thick), xf(p10 + thick), xf(p00 + thick)], "timber_weathered")
                else:
                    m.add_face([xf(p01), xf(p11), xf(p10), xf(p00)], zone)
                    m.add_face([xf(p00 + thick), xf(p10 + thick), xf(p11 + thick), xf(p01 + thick)], "timber_weathered")
                if it == slope_steps - 1:
                    if side_x < 0:
                        m.add_face([xf(p01), xf(p11), xf(p11 + thick), xf(p01 + thick)], "timber_lacquer")
                    else:
                        m.add_face([xf(p11), xf(p01), xf(p01 + thick), xf(p11 + thick)], "timber_lacquer")
        m.end_group()

        # Hip tile ribs
        rib_y_step = max(1, ny // min(ny, 10))
        for iy in range(1, ny, rib_y_step):
            v = -1.0 + 2.0 * iy / ny
            for it in range(slope_steps):
                t0 = it / slope_steps
                t1 = (it + 1) / slope_steps
                tm = 0.5 * (t0 + t1)
                if ruin_fn is not None and ruin_fn(side_x * (ridge_half_x + (half_x - ridge_half_x) * tm), v * half_y * tm, tm):
                    continue
                a = gable_pt(v, t0, side_x) + Vector((0, 0, 0.14))
                b = gable_pt(v, t1, side_x) + Vector((0, 0, 0.14))
                m.cylinder(a, b, 0.18, 0.18, "roof_tile", sides=4, smooth=False, xform=xform)

        # Diagonal sweeping hip ridges at the 4 corners
        for side_y in (-1, 1):
            pts = [roof_pt(float(side_x), it / slope_steps, side_y) + Vector((0, 0, 0.32)) for it in range(slope_steps + 1)]
            for it in range(slope_steps):
                tm = (it + 0.5) / slope_steps
                mid = 0.5 * (pts[it] + pts[it + 1])
                if ruin_fn is not None and ruin_fn(mid.x, mid.y, tm):
                    continue
                m.cylinder(pts[it], pts[it + 1], 0.34, 0.30, "roof_tile", sides=6, smooth=False, xform=xform)
            # Upturned corner tip scroll ornament
            tip = pts[-1]
            if ruin_fn is None or not ruin_fn(tip.x, tip.y, 1.0):
                tip_up = tip + Vector((side_x * 0.45, side_y * 0.40, 0.72))
                m.cylinder(tip, tip_up, 0.24, 0.10, "bronze_patina" if bronze_finials else "roof_tile", sides=6, smooth=False, xform=xform)

    # 3. Main top ridge beam (zhengji) and bronze chiwen end scrolls
    r_segs = max(4, int(round((2.0 * ridge_half_x) / 3.0)))
    for i in range(r_segs):
        x0 = -ridge_half_x + (2.0 * ridge_half_x) * i / r_segs
        x1 = -ridge_half_x + (2.0 * ridge_half_x) * (i + 1) / r_segs
        xm = 0.5 * (x0 + x1)
        if ruin_fn is not None and ruin_fn(xm, 0.0, 0.05):
            continue
        z_r = z_eave + rise + 0.20
        m.box(xm, 0.0, z_r, (x1 - x0) + 0.08, 0.88, 0.92, "roof_tile", bevel=0.10, xform=xform)
        m.box(xm, 0.0, z_r + 0.86, (x1 - x0) + 0.06, 0.52, 0.32, "roof_tile_moss", bevel=0.06, xform=xform)

    if bronze_finials:
        for side_x in (-1, 1):
            ex = side_x * (ridge_half_x - 0.2)
            if ruin_fn is not None and ruin_fn(ex, 0.0, 0.05):
                continue
            z_base = z_eave + rise + 0.95
            # Stylized bronze chiwen ridge-end scroll
            p0 = Vector((ex, 0.0, z_base))
            p1 = Vector((ex + side_x * 0.35, 0.0, z_base + 1.05))
            p2 = Vector((ex - side_x * 0.15, 0.0, z_base + 1.95))
            p3 = Vector((ex - side_x * 0.65, 0.0, z_base + 1.65))
            m.cylinder(p0, p1, 0.42, 0.34, "bronze_patina", sides=6, smooth=False, xform=xform)
            m.cylinder(p1, p2, 0.34, 0.22, "bronze_patina", sides=6, smooth=False, xform=xform)
            m.cylinder(p2, p3, 0.22, 0.14, "bronze_verdigris", sides=6, smooth=False, xform=xform)


# ---------------------------------------------------------------------------
# 1. DROWNED CAUSEWAY SEGMENTS (width 12-16 studs, length ~40 studs)
# ---------------------------------------------------------------------------

def build_causeway_straight():
    """Straight drowned causeway: 14.4w x 40.0l, worn flagstones, waterline moss, low parapet stubs."""
    m = BellwoodMesh(101)
    width = 14.0
    length = 40.0
    water_z = 0.20

    # Battered submerged granite ashlar foundation courses (-2.4 to +1.05)
    courses = [
        (-2.40, 1.35, width + 1.6, "granite_wet"),
        (-1.05, 1.15, width + 0.9, "granite_ashlar"),
        (0.10, 0.95, width + 0.25, "granite_ashlar"),
    ]
    for z0, h, cw, zone in courses:
        n_blocks = 8
        step = length / n_blocks
        for i in range(n_blocks):
            y0 = -length * 0.5 + i * step + (0.45 if int((z0 + 3) * 2) % 2 else 0.0)
            y1 = min(length * 0.5, y0 + step - 0.10)
            if y1 - y0 < 1.2:
                continue
            yc = 0.5 * (y0 + y1)
            dl = y1 - y0
            # Left and right retaining flank walls
            for side in (-1, 1):
                m.stone_block(
                    side * (cw * 0.5 - 1.3), yc, z0, 2.6, dl, h,
                    zone=zone, chip=0.10, bevel=0.08, moss_top=0.35, waterline=water_z, disp=0.03,
                )
        # Solid rubble core fill beneath slabs, bedded 0.06 above each course so its faces clear the
        # jittered flank-block faces; the top course rises to 1.16 so the cambered centre
        # lane (bedded at 1.06 to 1.16) rests on it instead of hovering
        m.box(0.0, 0.0, z0 + 0.06, cw - 4.8, length - 0.3, h + (0.05 if z0 > 0.0 else 0.0), "granite_wet", bevel=0.0)

    # Top slab paving: 3 lanes across X, staggered worn flagstones along Y
    lane_xs = (-4.25, 0.0, 4.25)
    lane_ws = (4.15, 4.15, 4.15)
    for li, (lx, lw) in enumerate(zip(lane_xs, lane_ws)):
        y_cur = -length * 0.5 + 0.10
        stagger = (li % 2) * 1.65
        while y_cur < length * 0.5 - 0.4:
            sl = m.rng.uniform(3.2, 4.6) if (y_cur > -length * 0.5 + 0.5 or stagger == 0) else stagger + 2.2
            y_end = min(length * 0.5 - 0.08, y_cur + sl)
            if length * 0.5 - y_end < 1.4:
                y_end = length * 0.5 - 0.08
            yc = 0.5 * (y_cur + y_end)
            dy = y_end - y_cur - 0.14
            # Slight crown camber in center lane + gentle age heave
            z_slab = 1.02 + (0.09 if li == 1 else 0.0) + m.rng.uniform(-0.05, 0.05)
            tilt = Matrix.Translation((lx, yc, z_slab)) @ Euler((
                m.rng.uniform(-0.022, 0.022),
                m.rng.uniform(-0.024, 0.024),
                m.rng.uniform(-0.015, 0.015),
            )).to_matrix().to_4x4()
            zone = "granite_pale" if li == 1 and m.rng.random() < 0.72 else "granite_mono"
            m.stone_block(0.0, 0.0, 0.0, lw - 0.16, dy, 0.46, zone=zone, chip=0.14, bevel=0.09,
                          xform=tilt, moss_top=0.38 if li != 1 else 0.14, waterline=water_z, disp=0.025)
            y_cur = y_end

    # Low weathered parapet stubs along both outer kerbs (asymmetric broken bays, height <= 3.1 studs)
    stub_runs = [
        (-1, -17.5, -9.2, 1.55),
        (-1, -1.8, 5.4, 1.35),
        (-1, 13.0, 18.2, 1.60),
        (1, -18.0, -12.6, 1.45),
        (1, -5.0, 3.8, 1.65),
        (1, 11.4, 17.8, 1.35),
    ]
    # Kerb stones start on the flank-wall course (z 1.04), not on the deck slab, so their outer
    # half never overhangs the gap between slab edge and wall face.
    for side, ya, yb, ph in stub_runs:
        px = side * (width * 0.5 - 0.85)
        seg_n = max(2, int(round((yb - ya) / 3.4)))
        for k in range(seg_n):
            y0 = ya + (yb - ya) * k / seg_n
            y1 = ya + (yb - ya) * (k + 1) / seg_n
            h_var = ph * m.rng.uniform(0.76, 1.08)
            m.stone_block(px, 0.5 * (y0 + y1), 1.04, 1.55, (y1 - y0) - 0.12, h_var + 0.34,
                          zone="granite_ashlar", chip=0.18, bevel=0.09, moss_top=0.58, disp=0.03)
            # Weathered coping cap on taller blocks
            if h_var > ph * 0.90:
                m.stone_block(px, 0.5 * (y0 + y1), 1.38 + h_var - 0.04, 1.82, (y1 - y0) + 0.05, 0.34,
                              zone="granite_pale", chip=0.16, bevel=0.08, moss_top=0.65, disp=0.02)

    # Four low corner bollard piers with carved wheel medallions and bronze mooring rings
    for side in (-1, 1):
        for py in (-17.2, 17.2):
            bx = side * (width * 0.5 - 0.85)
            m.stone_block(bx, py, 1.04, 2.05, 2.05, 2.43, "granite_mono", chip=0.14, bevel=0.10, moss_top=0.55, disp=0.025)
            m.stone_block(bx, py, 3.42, 2.28, 2.28, 0.36, "granite_pale", chip=0.14, bevel=0.08, moss_top=0.65, disp=0.02)
            # Bronze mooring collar on the inner face
            ix = bx - side * 1.05
            m.cylinder((ix, py - 0.25, 2.45), (ix, py + 0.25, 2.45), 0.18, 0.18, "bronze_patina", sides=8)
            m.wheel_emblem(bx, py - (1.03 if py < 0 else -1.03), 2.42, 0.62, depth=0.07,
                           facing="-Y" if py < 0 else "+Y")

    return m


def build_causeway_broken():
    """Broken/sunken causeway segment (~14.5w x 40l) with subsided central breach and tilted slabs."""
    m = BellwoodMesh(102)
    width = 14.0
    length = 40.0
    water_z = 0.25

    # Two intact end abutments (-20..-9 and +9..+20)
    for end_sign in (-1, 1):
        ya = -20.0 if end_sign < 0 else 9.0
        yb = -9.0 if end_sign < 0 else 20.0
        for z0, h, cw, zone in ((-2.40, 1.35, width + 1.5, "granite_wet"),
                                (-1.05, 1.15, width + 0.8, "granite_ashlar"),
                                (0.10, 0.95, width + 0.2, "granite_ashlar")):
            for k in range(3):
                y0 = ya + (yb - ya) * k / 3.0
                y1 = ya + (yb - ya) * (k + 1) / 3.0
                yc = 0.5 * (y0 + y1)
                for side in (-1, 1):
                    m.stone_block(side * (cw * 0.5 - 1.3), yc, z0, 2.6, (y1 - y0) - 0.12, h,
                                  zone=zone, chip=0.13, bevel=0.08, moss_top=0.38, waterline=water_z, disp=0.035)
            m.box(0.0, 0.5 * (ya + yb), z0 + 0.06, cw - 4.8, (yb - ya) - 0.4, h, "granite_wet", bevel=0.0)

        # End deck slabs (last row tilts down toward central breach)
        for li, lx in enumerate((-4.2, 0.0, 4.2)):
            for row in range(3):
                y0 = ya + (yb - ya) * row / 3.0
                y1 = ya + (yb - ya) * (row + 1) / 3.0
                yc = 0.5 * (y0 + y1)
                is_lip = (end_sign < 0 and row == 2) or (end_sign > 0 and row == 0)
                pitch = (end_sign * -0.14 if is_lip else m.rng.uniform(-0.025, 0.025))
                roll = m.rng.uniform(-0.07, 0.07) if is_lip else m.rng.uniform(-0.02, 0.02)
                z_drop = -0.35 if is_lip else 0.0
                xf = Matrix.Translation((lx, yc, 1.04 + z_drop)) @ Euler((pitch, roll, m.rng.uniform(-0.03, 0.03))).to_matrix().to_4x4()
                m.stone_block(0.0, 0.0, 0.0, 4.0, (y1 - y0) - 0.18, 0.48,
                              zone="granite_pale" if li == 1 else "granite_mono",
                              chip=0.18, bevel=0.09, xform=xf, moss_top=0.45, waterline=water_z, disp=0.03)

        # Intact outer parapet stubs on ends, bedded on the flank-wall course like the straight segment
        for side in (-1, 1):
            px = side * (width * 0.5 - 0.85)
            y_stub = end_sign * 15.2
            m.stone_block(px, y_stub, 1.04, 1.60, 5.4, m.rng.uniform(1.35, 1.75) + 0.34,
                          zone="granite_ashlar", chip=0.18, bevel=0.09, moss_top=0.60, disp=0.03)
            m.stone_block(px, end_sign * 18.2, 1.04, 2.0, 2.0, 2.33,
                          zone="granite_mono", chip=0.16, bevel=0.10, moss_top=0.58, disp=0.03)

    # Sunken central breach (-9.5 to +9.5): submerged foundation shelf + dramatically tilted fractured slabs
    m.box(0.0, 0.0, -2.50, width + 0.4, 19.0, 1.65, "granite_wet", bevel=0.12)
    tilted_slabs = [
        # (x, y, z, w, d, h, rx, ry, rz)
        (-3.6, -7.2, 0.12, 4.6, 4.2, 0.54, -0.24, 0.16, 0.08),
        (1.8, -6.5, -0.05, 4.9, 4.4, 0.52, -0.19, -0.22, -0.10),
        (5.1, -5.2, -0.35, 3.4, 3.8, 0.50, -0.12, -0.34, 0.14),
        (-4.5, -2.4, -0.42, 4.4, 4.5, 0.54, 0.14, 0.28, -0.12),
        (0.2, -1.5, 0.18, 5.2, 4.8, 0.58, 0.09, -0.15, 0.06),
        (4.2, 0.4, -0.28, 4.0, 4.1, 0.52, -0.16, -0.26, -0.18),
        (-2.8, 2.8, 0.06, 4.8, 4.5, 0.56, 0.21, 0.14, 0.11),
        (2.4, 4.4, -0.12, 4.6, 4.3, 0.54, 0.18, -0.19, -0.07),
        (-4.8, 6.2, -0.30, 3.6, 3.8, 0.50, 0.26, 0.24, 0.15),
        (0.4, 7.1, 0.22, 4.8, 4.0, 0.55, 0.22, -0.08, -0.04),
    ]
    for sx, sy, sz, sw, sd, sh, rx, ry, rz in tilted_slabs:
        xf = Matrix.Translation((sx, sy, sz)) @ Euler((rx, ry, rz)).to_matrix().to_4x4()
        m.stone_block(0.0, 0.0, 0.0, sw, sd, sh, zone="granite_mono", chip=0.22, bevel=0.10,
                      xform=xf, moss_top=0.58, waterline=water_z, disp=0.04)

    # Tumbled parapet stones & rubble boulders along sunken margins
    rubble = [
        (-6.6, -4.6, -0.60, 1.8, 2.4, 1.3, 0.25, 0.42, 0.35),
        (-6.9, 1.8, -0.75, 1.7, 2.8, 1.2, -0.18, 0.55, -0.22),
        (6.7, -2.2, -0.55, 1.8, 2.6, 1.3, 0.32, -0.38, 0.28),
        (6.4, 5.0, -0.68, 1.6, 2.2, 1.1, -0.24, -0.46, -0.40),
        (-5.8, -8.4, 0.35, 1.5, 2.0, 1.2, -0.38, 0.20, 0.15),
        (5.9, 8.2, 0.28, 1.5, 2.1, 1.1, 0.35, -0.22, -0.18),
    ]
    for rx_, ry_, rz_, rw, rd, rh, ax, ay, az in rubble:
        xf = Matrix.Translation((rx_, ry_, rz_)) @ Euler((ax, ay, az)).to_matrix().to_4x4()
        m.stone_block(0.0, 0.0, 0.0, rw, rd, rh, zone="granite_ashlar", chip=0.24, bevel=0.10,
                      xform=xf, moss_top=0.68, waterline=water_z, disp=0.05)

    for _ in range(10):
        bx = m.rng.choice((-1, 1)) * m.rng.uniform(4.2, 7.0)
        by = m.rng.uniform(-9.0, 9.0)
        m.boulder(bx, by, m.rng.uniform(-0.8, -0.2), m.rng.uniform(0.7, 1.4),
                  m.rng.uniform(0.7, 1.5), m.rng.uniform(0.5, 0.9),
                  zone="granite_mono", sides=7, rings=4, moss_top=0.65, waterline=water_z)

    return m


def build_causeway_ford():
    """Stepping-stone ford (~14.5w x 40l): weathered end abutments, irregular mossy stepping stones, guide bollards."""
    m = BellwoodMesh(103)
    width = 14.0
    water_z = 0.20

    # Low stone approach ramps at y = -20..-13.5 and y = +13.5..+20
    for end_sign in (-1, 1):
        yc_base = end_sign * 16.8
        m.stone_block(0.0, yc_base, -2.0, width + 0.6, 6.4, 2.8, "granite_ashlar",
                      chip=0.12, bevel=0.10, moss_top=0.35, waterline=water_z, disp=0.04)
        # Apron flagstones descending gently toward water
        for li, lx in enumerate((-4.1, 0.0, 4.1)):
            for step_i in range(2):
                sy = end_sign * (18.2 - step_i * 3.0)
                sz = 0.78 - step_i * 0.26
                xf = Matrix.Translation((lx, sy, sz)) @ Euler((end_sign * 0.06, m.rng.uniform(-0.02, 0.02), 0.0)).to_matrix().to_4x4()
                m.stone_block(0.0, 0.0, 0.0, 3.9, 2.85, 0.44, zone="granite_pale" if li == 1 else "granite_mono",
                              chip=0.16, bevel=0.09, xform=xf, moss_top=0.42, waterline=water_z, disp=0.03)
        # Flanking low stub bollards
        for side in (-1, 1):
            bx = side * (width * 0.5 - 0.9)
            by = end_sign * 17.6
            m.stone_block(bx, by, 0.80, 1.9, 1.9, 1.85, "granite_mono", chip=0.16, bevel=0.09, moss_top=0.60, disp=0.03)
            m.stone_block(bx, by, 2.60, 2.1, 2.1, 0.34, "granite_pale", chip=0.15, bevel=0.08, moss_top=0.68, disp=0.02)

    # Double-track meandering stepping stones across the 27-stud central ford (-12.5 to +12.5)
    # Every stone beds deep to Z = -1.9; the walking stones stand 0.64..0.88 over the water, the
    # outer brace stones barely break the surface
    stones = [
        # (x, y, rx, ry, top_z, yaw)
        (-2.4, -11.4, 2.35, 1.95, 0.96, 0.18),
        (2.3, -10.8, 2.15, 1.85, 0.90, -0.25),
        (-3.3, -7.8, 2.25, 2.05, 1.02, -0.14),
        (1.6, -7.2, 2.40, 1.95, 0.88, 0.32),
        (-1.4, -4.4, 2.55, 2.10, 1.06, 0.09),
        (3.6, -3.7, 2.05, 1.75, 0.84, -0.28),
        (-3.5, -1.0, 2.20, 1.95, 0.92, 0.24),
        (1.2, -0.4, 2.60, 2.15, 1.08, -0.11),
        (-1.9, 2.7, 2.45, 2.00, 0.98, -0.21),
        (3.2, 3.4, 2.15, 1.85, 0.86, 0.19),
        (-3.1, 6.2, 2.25, 2.00, 0.94, 0.15),
        (1.5, 6.9, 2.50, 2.05, 1.04, -0.16),
        (-1.8, 10.2, 2.35, 1.95, 0.96, -0.08),
        (2.6, 10.9, 2.20, 1.90, 0.92, 0.27),
        # Smaller secondary brace stones along outer edge
        (-5.4, -5.8, 1.45, 1.25, 0.56, 0.42),
        (5.5, -1.6, 1.50, 1.30, 0.52, -0.35),
        (-5.2, 4.2, 1.40, 1.20, 0.58, 0.22),
        (5.3, 8.6, 1.45, 1.25, 0.54, -0.40),
    ]
    for sx, sy, rx, ry, top_z, yaw in stones:
        # Walking stones are rubbed pale on top; the brace stones nobody steps on keep a mossy crown
        walked = rx > 1.8
        m.stepping_stone(sx, sy, rx, ry, top_z, -1.90, water_z, yaw=yaw,
                         worn="granite_pale" if walked else "moss_stone")

    # Two mid-ford granite guide bollards with bronze collars and shallow wheel carvings
    for bx, by, lean in ((-6.1, -2.5, 0.05), (6.0, 2.8, -0.06)):
        xf = Matrix.Translation((bx, by, 0.0)) @ Euler((lean * 0.6, lean, 0.15 if bx < 0 else -0.2)).to_matrix().to_4x4()
        m.stone_block(0.0, 0.0, -1.9, 2.2, 2.2, 2.4, "granite_wet", chip=0.16, bevel=0.10, xform=xf, waterline=water_z)
        m.stone_block(0.0, 0.0, 0.45, 1.65, 1.65, 3.25, "granite_mono", chip=0.15, bevel=0.10, xform=xf, moss_top=0.55, waterline=water_z)
        m.cylinder((0, 0, 2.85), (0, 0, 3.20), 0.94, 0.94, "bronze_patina", sides=8, smooth=False, xform=xf)
        m.stone_block(0.0, 0.0, 3.65, 1.92, 1.92, 0.42, "granite_pale", chip=0.18, bevel=0.09, xform=xf, moss_top=0.72)
        m.wheel_emblem(0.0, -0.84, 2.05, 0.54, depth=0.07, facing="-Y", xform=xf)

    return m


# ---------------------------------------------------------------------------
# 2. GATEHOUSE OVER A ROAD (Intact & Ruined)
# Open passage: >= 18 studs wide (we build 20+ studs clear) and >= 22 studs high (24 studs clear)
# ---------------------------------------------------------------------------

def build_gatehouse(ruined=False):
    m = BellwoodMesh(202 if ruined else 201)

    # Dimensions guaranteeing >= 20 studs clear passage width and 24 studs clear height
    # Inner plinth wall at |x| = 11.2 -> 22.4 studs clear between plinths
    # Folded-back open gate leaves sit against |x| = 10.45 -> 20.1 studs clear passage!
    # Main crossbeam underside at z = 24.0 -> 24.0 studs clear height!
    plinth_inner = 11.2
    plinth_outer = 19.0
    plinth_cx = 0.5 * (plinth_inner + plinth_outer)  # 15.1
    plinth_w = plinth_outer - plinth_inner            # 7.8
    plinth_d = 12.6
    plinth_h = 3.2

    # 1. Twin stepped mossy granite foundation plinths (Z = -1.6 to +3.2)
    for side in (-1, 1):
        px = side * plinth_cx
        # Deep footing skirt
        m.stone_block(px, 0.0, -1.6, plinth_w + 1.2, plinth_d + 1.2, 2.2, "granite_ashlar",
                      chip=0.08, bevel=0.10, moss_top=0.45, disp=0.03)
        # Main battered ashlar podium (two courses)
        m.stone_block(px, 0.0, 0.55, plinth_w + 0.5, plinth_d + 0.5, 1.45, "granite_ashlar",
                      chip=0.10, bevel=0.10, moss_top=0.35, disp=0.03)
        m.stone_block(px, 0.0, 1.95, plinth_w, plinth_d, 1.05, "granite_ashlar",
                      chip=0.12 if ruined else 0.08, bevel=0.09, moss_top=0.42, disp=0.03)
        # Coping cap
        m.stone_block(px, 0.0, 2.95, plinth_w + 0.35, plinth_d + 0.35, 0.32, "granite_pale",
                      chip=0.12, bevel=0.08, moss_top=0.50, disp=0.02)
        # Carved wheel-guard curb stones at passage corners (outside |x| >= 10.65)
        for dy in (-4.8, 4.8):
            m.stone_block(side * (plinth_inner - 0.08), dy, -0.4, 0.95, 1.65, 2.15, "granite_mono",
                          chip=0.18, bevel=0.10, moss_top=0.45, disp=0.025)

    # 2. Primary dark-lacquered timber columns on stone drum bases
    # 4 main inner columns (x = +-12.6, y = +-3.6) + 4 outer flank columns (x = +-17.5, y = +-3.6)
    col_specs = [
        (-12.6, -3.6, 0.96, 25.5), (-12.6, 3.6, 0.96, 25.5),
        (12.6, -3.6, 0.96, 25.5), (12.6, 3.6, 0.96, 25.5),
        (-17.5, -3.6, 0.78, 22.8), (-17.5, 3.6, 0.78, 22.8),
        (17.5, -3.6, 0.78, 22.8), (17.5, 3.6, 0.78, 22.8),
    ]
    for cx, cy, rad, h_col in col_specs:
        stone_drum_base(m, cx, cy, plinth_h, rad, h=1.25)
        # Slight bronze base ring above drum
        m.cylinder((cx, cy, plinth_h + 1.22), (cx, cy, plinth_h + 1.50), rad * 1.06, rad * 1.05, "bronze_patina", sides=10)
        h_actual = h_col
        if ruined and cx > 16.0 and cy < 0:
            h_actual = 20.5  # damaged outer right column
        m.cylinder((cx, cy, plinth_h + 1.45), (cx, cy, plinth_h + h_actual), rad, rad * 0.92,
                   "timber_weathered" if (ruined and cx > 11.0 and cy < 0) else "timber_lacquer", sides=10)

    # Side-bay stone low walls & timber cross-braces between inner and outer columns
    for side in (-1, 1):
        sx = side * 15.05
        # Tie beams along Y connecting front & back columns
        for cx in (side * 12.6, side * 17.5):
            m.box(cx, 0.0, 23.6, 1.05, 8.8, 1.25, "timber_lacquer", bevel=0.04)
            m.box(cx, 0.0, 25.4, 0.92, 9.4, 0.95, "timber_weathered", bevel=0.04)
        # Side-bay horizontal rails along X
        for sy in (-3.6, 3.6):
            m.box(sx, sy, 22.6, 5.2, 0.90, 1.15, "timber_lacquer", bevel=0.04)
            m.box(sx, sy, 6.2, 4.6, 0.65, 0.65, "timber_lacquer", bevel=0.03)
            # Decorative side lattice bars
            for bx in (side * 14.1, side * 15.05, side * 16.0):
                m.box(bx, sy, 3.3, 0.28, 0.34, 3.0, "timber_weathered", bevel=0.02)

    # 3. Monumental road-spanning lintel beams (clear underside at Z = 24.0!)
    for ly in (-3.6, 3.6):
        # Primary road lintel (efang): Z = 24.0 to 25.8
        m.box(0.0, ly, 24.0, 28.4, 1.28, 1.80, "timber_lacquer", bevel=0.06)
        # Secondary upper tie beam (pingbanfang): Z = 26.2 to 27.3
        m.box(0.0, ly, 26.2, 31.2, 1.05, 1.10, "timber_lacquer", bevel=0.05)
        # Bronze strap collars clamping lintel to main columns
        for side in (-1, 1):
            m.box(side * 12.6, ly, 23.92, 2.25, 1.48, 2.0, "bronze_patina", bevel=0.04)
        # Carved curved spandrel knee braces at upper corners of the road passage (outside |x| >= 9.6, z >= 21.8 -> wait, keep z >= 22.4!)
        for side in (-1, 1):
            p0 = Vector((side * 11.9, ly, 22.45))
            p1 = Vector((side * 9.5, ly, 24.15))
            m.cylinder(p0, p1, 0.42, 0.38, "timber_lacquer", sides=6, smooth=False)

    # Central horizontal transom joists spanning front-to-back above z = 25.2
    for jx in (-9.0, -4.5, 0.0, 4.5, 9.0):
        m.box(jx, 0.0, 25.3, 0.85, 8.6, 1.05, "timber_weathered", bevel=0.03)

    # Dougong bracket clusters along front and back of lower tier (Z = 26.9)
    for ly in (-3.8, 3.8):
        for dx in (-17.2, -12.6, -7.8, -3.0, 3.0, 7.8, 12.6, 17.2):
            if ruined and dx > 11.0 and ly < 0:
                continue
            dougong_cluster(m, dx, ly, 26.85, span_dir="Y", scale=0.88)

    # 4. Open massive timber gate leaves with bronze door studs (pinned back against inner piers!)
    # Clear road width between inner faces: 2 * 10.1 = 20.2 studs (>= 18 required)
    for side in (-1, 1):
        # Leaves stand on the road (bottom 0.25 above grade) and fill most of the 24-stud opening.
        leaf_h = 19.0
        leaf_len = 7.4   # folded along Y, hugging the inner passage pier
        leaf_t = 0.62
        if ruined and side > 0:
            # Right leaf slipped off its lower pivot: foot dragged 0.1 into the passage, head fallen
            # back toward the pier. Innermost X stays >= 10.1, so the passage keeps > 20 studs.
            xf_leaf = Matrix.Translation((10.45, 0.6, 0.12)) @ Euler((0.07, 0.035, -0.05)).to_matrix().to_4x4()
            lx, ly, lz = 0.0, 0.0, 0.0
        else:
            xf_leaf = None
            lx, ly, lz = side * 10.55, 0.0, 0.25
        # Heavy plank leaf body
        m.box(lx, ly, lz, leaf_t, leaf_len, leaf_h, "timber_lacquer", bevel=0.05, xform=xf_leaf)
        # Top, middle, bottom bronze reinforcing bands
        for bz in (1.2, 9.0, 17.6):
            m.box(lx, ly, lz + bz, leaf_t + 0.12, leaf_len + 0.06, 0.46, "bronze_patina", bevel=0.02, xform=xf_leaf)
        # Two pairs of stud rows on the passage-facing side, one pair between each pair of bands
        stud_nrm = (-side, 0, 0)
        for row, row_z in enumerate((3.1, 6.1, 11.9, 14.9)):
            sz = lz + row_z
            for col in range(4):
                sy = ly - 2.55 + col * 1.70
                if ruined and side > 0 and (row + col) % 4 == 1:
                    continue  # a few studs missing on ruined leaf
                m.bronze_stud((lx - side * (leaf_t * 0.52), sy, sz), stud_nrm,
                              radius=0.22, height=0.16, zone="bronze_patina", xform=xf_leaf)
        # Bronze knocker bar at shoulder height on the passage face
        kn_x = lx - side * (leaf_t * 0.62)
        m.cylinder((kn_x, ly - 0.5, lz + 4.6), (kn_x, ly + 0.5, lz + 4.6), 0.32, 0.32, "bronze_verdigris", sides=8, xform=xf_leaf)

    # 5. Lower curved tiled roof (Z_eave = 28.3, eaves resting on the bracket tips; 44.8 x 16.4 studs)
    def lower_ruin_mask(x, y, t):
        if not ruined:
            return False
        # Partial collapse on the front-right outer bay (+X > 9.5, Y < 2.5)
        return (x > 9.8 and y < 2.8 and t > 0.25)

    curved_hip_gable_roof(
        m, z_eave=28.3, half_x=22.4, half_y=8.2, ridge_half_x=15.0, rise=5.4,
        eave_flare=2.1, rib_spacing=2.1, slope_steps=4,
        ruin_fn=lower_ruin_mask if ruined else None, bronze_finials=True, rafter_step=3.2,
    )

    # 6. Upper hall (posts 27.3 to 39.2). The posts stand on two sill beams laid across the five
    # transom joists and rise through the lower roof, the way a double-eave gate tower is framed.
    up_xs = (-10.4, -3.5, 3.5, 10.4)
    for uy in (-2.8, 2.8):
        m.box(0.0, uy, 26.35, 22.8, 0.9, 0.99, "timber_weathered", bevel=0.03)
    for ux in up_xs:
        for uy in (-2.8, 2.8):
            if ruined and ux > 8.0 and uy < 0:
                # Snapped upper corner post
                m.cylinder((ux, uy, 27.3), (ux + 0.35, uy - 0.25, 33.6), 0.58, 0.52, "timber_weathered", sides=8)
                continue
            m.cylinder((ux, uy, 27.3), (ux, uy, 39.2), 0.58, 0.54, "timber_lacquer", sides=8)

    # Hall walls: plank dado below the balustrade rail, lattice band above it against a dark
    # backing board. The walls give the upper tier a solid mass that still reads at 300 studs.
    def hall_bay(a, b, along_x, line, inward, plank_only=False, lattice=True):
        mid, span = 0.5 * (a + b), (b - a) - 1.0
        top = 38.6 if plank_only else 34.4

        def put(c_along, c_line, z0, w_along, w_line, h, zone, bevel):
            if along_x:
                m.box(c_along, c_line, z0, w_along, w_line, h, zone, bevel=bevel)
            else:
                m.box(c_line, c_along, z0, w_line, w_along, h, zone, bevel=bevel)

        put(mid, line, 29.8, span, 0.32, top - 29.8, "timber_weathered", 0.02)
        if plank_only or not lattice:
            return
        put(mid, line + inward * 0.35, 34.74, span, 0.16, 3.86, "timber_weathered", 0.0)
        n_bars = max(3, int(span / 0.74))
        for k in range(n_bars):
            put(a + 0.5 + span * (k + 0.5) / n_bars, line, 34.74, 0.16, 0.24, 3.86, "timber_lacquer", 0.0)
        for rail_z in (35.95, 37.3):
            put(mid, line, rail_z, span, 0.26, 0.16, "timber_lacquer", 0.0)

    for uy, inward in ((-2.8, 1.0), (2.8, -1.0)):
        for a, b in ((-10.4, -3.5), (-3.5, 3.5), (3.5, 10.4)):
            if ruined and a > 0.0 and uy < 0:
                continue  # front-right bay fell with the upper roof
            hall_bay(a, b, True, uy, inward, plank_only=(a == -3.5), lattice=not (ruined and a > 0.0))
    for side in (-1, 1):
        if ruined and side > 0:
            continue
        hall_bay(-2.8, 2.8, False, side * 10.4, -side)

    # Upper eaves tie beams and gallery balustrade
    for uy in (-2.8, 2.8):
        if ruined and uy < 0:
            # Beam broken on right side
            m.box(-3.6, uy, 38.6, 15.6, 0.78, 0.95, "timber_lacquer", bevel=0.04)
            m.box(-3.8, uy, 34.4, 14.5, 0.40, 0.36, "timber_weathered", bevel=0.02)
        else:
            m.box(0.0, uy, 38.6, 22.8, 0.78, 0.95, "timber_lacquer", bevel=0.04)
            m.box(0.0, uy, 34.4, 21.4, 0.40, 0.36, "timber_weathered", bevel=0.02)
    for side in (-1, 1):
        if ruined and side > 0:
            continue
        # End beams sit 0.02 inside the long tie beams (and clear of the bracket blocks above) so
        # no two crossing faces share a plane
        m.box(side * 10.4, 0.0, 38.58, 0.78, 6.8, 0.95, "timber_lacquer", bevel=0.04)
        m.box(side * 10.4, 0.0, 34.38, 0.42, 6.04, 0.40, "timber_weathered", bevel=0.02)

    # Central framed ceremonial plaque (both front and back faces, abstract carved wheel emblem, NO text)
    for py, face in ((-3.05, "-Y"), (3.05, "+Y")):
        m.box(0.0, py, 34.6, 5.4, 0.55, 3.3, "timber_lacquer", bevel=0.06)
        m.box(0.0, py + (-0.28 if face == "-Y" else 0.28), 34.9, 4.4, 0.22, 2.65, "granite_mono", bevel=0.04)
        m.wheel_emblem(0.0, py + (-0.40 if face == "-Y" else 0.40), 36.22, 1.02, depth=0.11, facing=face)

    # Upper tier dougong brackets
    for uy in (-2.9, 2.9):
        for dx in (-10.4, -3.5, 3.5, 10.4):
            if ruined and dx > 2.5 and uy < 0:
                continue
            dougong_cluster(m, dx, uy, 39.2, span_dir="Y", scale=0.68)

    # 7. Upper curved tiled roof (Z_eave = 40.3, on the upper bracket tips; 30.8 x 12.4 studs)
    def upper_ruin_mask(x, y, t):
        if not ruined:
            return False
        # Collapsed right third of upper roof (+X > 3.5)
        return (x > 3.8 and (y < 2.2 or t > 0.35))

    curved_hip_gable_roof(
        m, z_eave=40.3, half_x=15.4, half_y=6.2, ridge_half_x=9.8, rise=5.2,
        eave_flare=2.4, rib_spacing=1.95, slope_steps=4,
        ruin_fn=upper_ruin_mask if ruined else None, bronze_finials=True, rafter_step=2.8,
    )

    # 8. Ruined-variant specific storytelling: fallen timber beam + collapsed roof debris (STRICTLY clear of road!)
    if ruined:
        # Heavy fallen roof beam pitched from damaged right upper eave down onto outer right plinth/verge
        # X stays in [+12.6, +22.2] -> completely outside road passage |x| < 10.0!
        m.cylinder((12.4, -3.8, 28.4), (21.6, -7.8, 0.35), 0.62, 0.56, "timber_weathered", sides=6, smooth=False)
        # Second splintered cross-beam resting diagonally across outer right plinth top
        m.cylinder((13.4, -6.2, 3.55), (20.4, -1.2, 3.40), 0.44, 0.38, "timber_lacquer", sides=6, smooth=False)
        # Fallen shattered roof tile chunks & displaced stone blocks around outer right plinth (|x| >= 13.0)
        debris = [
            (16.8, -7.4, -0.15, 2.8, 2.2, 0.45, 0.22, -0.18, 0.40, "roof_tile_moss"),
            (19.6, -5.8, -0.10, 2.4, 2.0, 0.40, -0.15, 0.28, -0.35, "roof_tile"),
            (20.4, -2.4, -0.15, 2.1, 1.8, 0.95, 0.14, 0.20, 0.62, "granite_ashlar"),
            (15.2, -8.2, -0.15, 1.9, 1.5, 0.85, -0.20, 0.12, -0.45, "granite_mono"),
            (18.2, -8.6, -0.10, 2.2, 1.4, 0.35, 0.10, -0.30, 0.80, "roof_tile_moss"),
            (14.6, 7.6, -0.15, 1.8, 1.6, 0.75, 0.18, 0.15, 0.30, "granite_ashlar"),
        ]
        for dx, dy, dz, dw, dd, dh, rx, ry, rz, zn in debris:
            xf = Matrix.Translation((dx, dy, dz)) @ Euler((rx, ry, rz)).to_matrix().to_4x4()
            m.stone_block(0.0, 0.0, 0.0, dw, dd, dh, zone=zn, chip=0.22, bevel=0.06, xform=xf, moss_top=0.55, disp=0.03)
        # Snapped purlins in the upper right breach. Each sags toward the collapse at its own pitch and yaw and
        # ends in splinters past the break, so the breach reads as torn timber, not a rack of equal bars.
        purlins = (
            # (root, break point, root radius, break radius, splinter directions as (dx, dy, dz, length))
            ((3.2, -2.2, 41.2), (8.1, -3.6, 39.9), 0.32, 0.27, ((0.80, -0.35, -0.48, 1.05), (0.95, 0.10, -0.30, 0.70))),
            ((3.2, 0.0, 44.8), (6.5, 1.0, 43.6), 0.30, 0.25, ((0.85, 0.40, -0.35, 0.80), (0.70, 0.05, 0.10, 0.55))),
            ((3.2, 1.8, 41.8), (5.2, 2.6, 38.9), 0.30, 0.24, ((0.45, 0.35, -0.82, 0.95),)),
        )
        for root, brk, r0, r1, splinters in purlins:
            m.cylinder(root, brk, r0, r1, "timber_weathered", sides=6, smooth=False)
            for sx, sy, sz, sl in splinters:
                d = Vector((sx, sy, sz)).normalized()
                # Splinters start inside the break face (no start cap) and taper to a point
                start = Vector(brk) - d * 0.12
                m.cylinder(start, start + d * sl, r1 * 0.45, 0.03, "timber_weathered", sides=4, smooth=False, cap0=False)
        # A common rafter tore loose with the collapse and hangs from the front purlin by its upper end, which
        # stays lodged 0.05 inside the purlin's round (centre there (7.4, -3.4, 40.09), radius 0.28)
        m.cylinder((7.4, -3.35, 39.86), (8.6, -5.3, 35.2), 0.16, 0.13, "timber_weathered", sides=4, smooth=False)

    return m


# ---------------------------------------------------------------------------
# 3. WOODLAND BURIAL GROUND SET (Markers cluster, Offering stone, Enclosure wall)
# No crosses, no text/letters; shallow wheel & lotus emblems only.
# ---------------------------------------------------------------------------

def build_burial_markers():
    """6 irregular weathered grave markers in 4 profiles: chipped-crown stelae, turtle-base stele, cairn, lantern-stone, buried slab."""
    m = BellwoodMesh(301)

    # Helper for low mossy earthen burial mound under each marker
    def earth_mound(cx, cy, rx, ry, h):
        m.boulder(cx, cy, -0.35, rx, ry, h, zone="earth_moss", sides=10, rings=4,
                  flat_bottom=True, moss_top=0.85, rough=0.10)

    # Profile 1A: Tall Chipped-Crown Stele (back-left, leaning slightly)
    earth_mound(-4.8, 2.6, 2.8, 2.4, 1.15)
    xf1 = Matrix.Translation((-4.8, 2.6, 0.0)) @ Euler((0.06, -0.05, 0.22)).to_matrix().to_4x4()
    m.stone_block(0.0, 0.0, -0.6, 3.4, 2.1, 1.35, "granite_ashlar", chip=0.14, bevel=0.10, xform=xf1, moss_top=0.65, disp=0.03)
    # Monolithic tapered stele body with asymmetric chipped crown (right shoulder broken off!)
    stele_outline = [
        (-1.18, 0.70), (1.18, 0.70), (1.08, 5.45), (0.72, 5.95),
        (0.55, 6.45), (0.12, 7.15), (-0.42, 7.10), (-0.98, 6.55), (-1.12, 5.80),
    ]
    m.extrude_beveled(stele_outline, -0.44, 0.44, "Y", "granite_mono", bevel=0.09, xform=xf1, moss_top=0.52, disp=0.025)
    m.wheel_emblem(-0.04, -0.45, 4.35, 0.76, depth=0.09, facing="-Y", xform=xf1)

    # Profile 1B: Shorter Chipped-Crown Stele (right-rear, stronger backward lean, lotus emblem)
    earth_mound(4.6, 2.9, 2.5, 2.2, 1.05)
    xf2 = Matrix.Translation((4.6, 2.9, 0.0)) @ Euler((-0.11, 0.07, -0.34)).to_matrix().to_4x4()
    m.stone_block(0.0, 0.0, -0.5, 2.8, 1.8, 1.05, "granite_mono", chip=0.18, bevel=0.09, xform=xf2, moss_top=0.72, disp=0.03)
    stele2_outline = [
        (-0.98, 0.50), (0.98, 0.50), (0.92, 4.10), (0.48, 4.95),
        (-0.10, 5.35), (-0.45, 4.75), (-0.88, 4.45), (-0.96, 3.85),
    ]
    m.extrude_beveled(stele2_outline, -0.38, 0.38, "Y", "granite_mono", bevel=0.08, xform=xf2, moss_top=0.58, disp=0.025)
    m.lotus_emblem(0.0, -0.39, 3.10, 0.64, depth=0.08, facing="-Y", xform=xf2)

    # Profile 2: Low Turtle-Base Stele (Bixi) — center hero marker
    earth_mound(-0.2, 0.6, 3.1, 3.4, 0.95)
    xf3 = Matrix.Translation((-0.2, 0.6, 0.0)) @ Euler((0.02, 0.03, -0.10)).to_matrix().to_4x4()
    # Base stone pad
    m.stone_block(0.0, 0.0, -0.55, 3.6, 4.5, 0.90, "granite_pale", chip=0.14, bevel=0.09, xform=xf3, moss_top=0.55, disp=0.02)
    # Domed sculpted tortoise carapace (hexagonal-faceted low dome)
    m.boulder(0.0, 0.15, 0.95, 1.58, 2.05, 0.92, zone="granite_mono", sides=8, rings=4,
              flat_bottom=True, moss_top=0.45, xform=xf3, rough=0.06)
    # Tortoise head & stout neck extending forward (-Y)
    m.cylinder((0.0, -1.55, 0.78), (0.0, -2.35, 1.15), 0.56, 0.44, "granite_mono", sides=7, smooth=False, xform=xf3)
    m.boulder(0.0, -2.50, 1.18, 0.52, 0.62, 0.42, zone="granite_pale", sides=7, rings=3, moss_top=0.25, xform=xf3, rough=0.06)
    # Four low clawed feet tucked beside carapace
    for sx in (-1.28, 1.28):
        for sy in (-1.15, 1.25):
            m.boulder(sx, sy, 0.52, 0.56, 0.68, 0.36, zone="granite_mono", sides=6, rings=3,
                      flat_bottom=True, moss_top=0.50, xform=xf3, rough=0.08)
    # Carved saddle mortise on back + monolithic low stele slotted into carapace
    m.stone_block(0.0, 0.20, 1.55, 2.15, 1.15, 0.45, "granite_pale", chip=0.10, bevel=0.07, xform=xf3, moss_top=0.40, disp=0.015)
    bixi_stele = [
        (-0.92, 1.95), (0.92, 1.95), (0.86, 4.65), (0.58, 5.25),
        (0.0, 5.55), (-0.58, 5.25), (-0.86, 4.65),
    ]
    m.extrude_beveled(bixi_stele, -0.15, 0.55, "Y", "granite_mono", bevel=0.08, xform=xf3, moss_top=0.35, disp=0.02)
    m.wheel_emblem(0.0, -0.16, 3.85, 0.64, depth=0.08, facing="-Y", xform=xf3)

    # Profile 3: Stacked Weathered Granite Cairn (front-left, 11 irregular stones)
    earth_mound(-5.4, -2.6, 2.6, 2.5, 0.90)
    cairn_stones = [
        (-5.9, -2.9, 0.42, 1.45, 1.30, 0.72),
        (-4.5, -2.5, 0.38, 1.35, 1.25, 0.68),
        (-5.2, -1.7, 0.40, 1.30, 1.20, 0.65),
        (-5.6, -2.4, 1.12, 1.20, 1.12, 0.62),
        (-4.7, -2.8, 1.05, 1.10, 1.05, 0.58),
        (-5.1, -2.2, 1.72, 1.15, 1.05, 0.58),
        (-5.4, -2.7, 2.28, 0.95, 0.90, 0.52),
        (-5.0, -2.4, 2.82, 0.84, 0.80, 0.48),
        (-5.2, -2.5, 3.32, 0.72, 0.68, 0.44),
        (-5.15, -2.45, 3.78, 0.58, 0.54, 0.38),
        (-5.18, -2.48, 4.18, 0.44, 0.42, 0.34),
    ]
    for cx, cy, cz, rx, ry, rz in cairn_stones:
        m.boulder(cx, cy, cz, rx, ry, rz, zone="granite_mono" if cz < 2.5 else "granite_pale",
                  sides=7, rings=3, flat_top=True, flat_bottom=True, moss_top=0.68, rough=0.16)

    # Profile 4: Granite Lantern-Stone (Shidenglong, front-right)
    earth_mound(4.9, -2.2, 2.2, 2.2, 0.85)
    xf4 = Matrix.Translation((4.9, -2.2, 0.0)) @ Euler((0.04, 0.05, 0.35)).to_matrix().to_4x4()
    # Hexagonal stepped base
    m.lathe(0.0, 0.0, [(1.42, -0.45), (1.35, 0.35), (1.02, 0.75), (0.62, 0.95)],
            "granite_mono", sides=6, smooth=False, xform=xf4, moss_top=0.62)
    # Tapered stone column shaft
    m.cylinder((0.0, 0.0, 0.90), (0.0, 0.0, 3.15), 0.56, 0.46, "granite_mono", sides=6, smooth=False, xform=xf4)
    # Flared carved lotus middle platform
    m.lathe(0.0, 0.0, [(0.48, 3.10), (0.98, 3.45), (1.16, 3.78), (1.08, 3.92)],
            "granite_pale", sides=6, smooth=False, xform=xf4, moss_top=0.50)
    # Open 4-post stone firebox chamber (dark hollow interior, no neon)
    m.box(0.0, 0.0, 3.90, 0.72, 0.72, 0.25, "granite_wet", bevel=0.04, xform=xf4)
    for px in (-0.64, 0.64):
        for py in (-0.64, 0.64):
            m.box(px, py, 3.90, 0.26, 0.26, 1.28, "granite_mono", bevel=0.03, xform=xf4)
    # Upturned curved hexagonal pagoda stone cap + lotus bud finial
    m.lathe(0.0, 0.0, [
        (1.05, 5.15), (1.72, 5.28), (1.84, 5.44), (1.38, 5.72),
        (0.85, 6.08), (0.38, 6.32), (0.44, 6.52), (0.28, 6.82), (0.06, 7.05),
    ], "granite_mono", sides=6, smooth=False, xform=xf4, moss_top=0.72)

    # Marker 6: Half-buried canted lotus slab (foreground center-right)
    earth_mound(1.4, -3.5, 2.0, 1.8, 0.80)
    xf6 = Matrix.Translation((1.4, -3.5, -0.25)) @ Euler((0.30, -0.14, 0.45)).to_matrix().to_4x4()
    slab6 = [(-1.05, -0.6), (1.05, -0.6), (0.94, 2.35), (0.32, 2.95), (-0.68, 2.75), (-1.02, 2.15)]
    m.extrude_beveled(slab6, -0.32, 0.32, "Y", "granite_mono", bevel=0.08, xform=xf6, moss_top=0.70, disp=0.03)
    m.lotus_emblem(0.0, -0.33, 1.55, 0.58, depth=0.07, facing="-Y", xform=xf6)

    return m


def build_burial_offering():
    """Carved granite offering stone / altar table (~7.2 x 5.0 x 4.4 studs) with bronze tripod censer."""
    m = BellwoodMesh(302)

    # Two-tier weathered granite plinth base
    m.stone_block(0.0, 0.0, -0.75, 7.4, 5.0, 1.15, "granite_ashlar", chip=0.14, bevel=0.10, moss_top=0.52, disp=0.03)
    m.stone_block(0.0, 0.0, 0.38, 6.5, 4.2, 0.48, "granite_pale", chip=0.12, bevel=0.08, moss_top=0.40, disp=0.02)

    # Twin carved scrolled stone legs with recessed inner panel
    for side in (-1, 1):
        lx = side * 2.15
        leg_profile = [
            (-0.78, 0.82), (0.78, 0.82), (0.64, 1.45), (0.58, 2.35),
            (0.76, 2.85), (-0.76, 2.85), (-0.58, 2.35), (-0.64, 1.45),
        ]
        m.extrude_beveled(leg_profile, -1.42, 1.42, "Y", "granite_mono", bevel=0.08,
                          xform=Matrix.Translation((lx, 0.0, 0.0)), moss_top=0.35, disp=0.02)
    # Recessed decorative stretcher stone between legs with shallow carved lotus
    m.stone_block(0.0, 0.0, 1.05, 3.05, 1.45, 1.55, "granite_mono", chip=0.08, bevel=0.07, moss_top=0.25, disp=0.02)
    m.lotus_emblem(0.0, -0.74, 1.82, 0.58, depth=0.07, facing="-Y")
    m.lotus_emblem(0.0, 0.74, 1.82, 0.58, depth=0.07, facing="+Y")

    # Heavy chipped monolithic offering table top slab (Z = 2.82 to 3.55)
    m.stone_block(0.0, 0.0, 2.82, 6.8, 4.1, 0.74, "granite_pale", chip=0.15, bevel=0.10, moss_top=0.36, disp=0.025)
    # Shallow carved wheel in the middle of the table; the censer, stones and cup stand clear of it.
    m.wheel_emblem(0.0, 0.0, 3.55, 1.0, depth=0.05, facing="+Z")

    # Footed bronze tripod censer (ding) on the right of the table; feet bed 0.08 into the stone
    cx, cy, cz = 1.95, 0.15, 3.56
    for k in range(3):
        ang = 2.0 * pi * k / 3.0 + 0.4
        m.cylinder((cx + 0.55 * cos(ang), cy + 0.55 * sin(ang), cz - 0.08),
                   (cx + 0.48 * cos(ang), cy + 0.48 * sin(ang), cz + 0.48),
                   0.13, 0.16, "bronze_patina", sides=6)
    m.lathe(cx, cy, [
        (0.42, cz + 0.36), (0.82, cz + 0.58), (0.94, cz + 0.94),
        (0.84, cz + 1.22), (0.92, cz + 1.32), (0.74, cz + 1.32), (0.68, cz + 1.12),
    ], "bronze_verdigris", sides=12, smooth=True)
    # Compacted ash mound inside bowl
    m.lathe(cx, cy, [(0.66, cz + 1.10), (0.58, cz + 1.24), (0.08, cz + 1.30)], "incense_ash", sides=10, smooth=True)
    # Twin upright bronze loop ear handles
    for s_ear in (-1, 1):
        ex = cx + s_ear * 0.88
        m.cylinder((ex, cy, cz + 1.18), (ex + s_ear * 0.14, cy, cz + 1.62), 0.09, 0.08, "bronze_patina", sides=6)
        m.cylinder((ex + s_ear * 0.14, cy, cz + 1.62), (ex - s_ear * 0.06, cy, cz + 1.66), 0.08, 0.08, "bronze_patina", sides=6)
        m.cylinder((ex - s_ear * 0.06, cy, cz + 1.66), (ex - s_ear * 0.08, cy, cz + 1.28), 0.08, 0.08, "bronze_patina", sides=6)

    # Two smooth weathered offering stones & a small bronze libation cup on left side of table
    m.boulder(-1.85, -0.45, 3.74, 0.45, 0.36, 0.24, "granite_mono", sides=7, rings=3, moss_top=0.20, rough=0.08)
    m.boulder(-2.32, 0.30, 3.70, 0.34, 0.28, 0.19, "granite_pale", sides=7, rings=3, moss_top=0.15, rough=0.08)
    m.lathe(-1.55, 1.15, [(0.22, 3.50), (0.18, 3.78), (0.34, 4.02), (0.30, 4.04), (0.20, 3.85)], "bronze_patina", sides=10)

    return m


def build_burial_wall():
    """Low weathered granite enclosure wall section (~20 studs long, ~4.6 studs high) with wheel-carved end pier."""
    m = BellwoodMesh(303)
    wall_len = 20.0

    # End pier at left end (x = -8.6) with carved wheel emblem and tiered granite cap
    px = -8.5
    m.stone_block(px, 0.0, -1.0, 3.4, 3.4, 1.6, "granite_ashlar", chip=0.12, bevel=0.10, moss_top=0.50, disp=0.03)
    m.stone_block(px, 0.0, 0.55, 2.75, 2.75, 3.35, "granite_mono", chip=0.14, bevel=0.10, moss_top=0.45, disp=0.025)
    m.wheel_emblem(px, -1.39, 2.35, 0.78, depth=0.08, facing="-Y")
    m.wheel_emblem(px, 1.39, 2.35, 0.78, depth=0.08, facing="+Y")
    # Tiered pagoda-style granite pier cap
    m.stone_block(px, 0.0, 3.88, 3.35, 3.35, 0.48, "granite_pale", chip=0.14, bevel=0.09, moss_top=0.62, disp=0.02)
    m.lathe(px, 0.0, [(1.62, 4.32), (1.35, 4.78), (0.62, 5.15), (0.38, 5.38), (0.08, 5.68)],
            "granite_mono", sides=4, smooth=False, moss_top=0.70)

    # Low battered ashlar wall from the pier (courses start inside it) to x = +9.8: 3 courses,
    # stepping down and crumbling at the +X end. Blocks butt 0.02 into each other and every course
    # rises past the bed of the next, so the joints read as chamfered V-grooves, never as slits of sky.
    courses = [
        (-1.0, 1.60, 2.65, -7.4, 9.8),
        (0.56, 1.25, 2.35, -7.4, 9.2),
        (1.78, 1.12, 2.05, -7.4, 6.6),
    ]
    for row_i, (z0, h, depth, xa, xb) in enumerate(courses):
        x_cur = xa
        while x_cur < xb - 0.5:
            bw = m.rng.uniform(2.4, 3.8)
            x_end = min(xb, x_cur + bw)
            if xb - x_end < 1.2:
                x_end = xb
            xc = 0.5 * (x_cur + x_end)
            # Slight weathering sag & missing notch in top course near x = +2.5
            if row_i == 2 and 1.2 < xc < 3.6:
                x_cur = x_end
                continue
            y_jit = m.rng.uniform(-0.07, 0.07)
            h_jit = h * m.rng.uniform(1.0, 1.07)
            m.stone_block(xc, y_jit, z0, (x_end - x_cur) + 0.02, depth, h_jit,
                          zone="granite_ashlar", chip=0.16, bevel=0.09, moss_top=0.58, disp=0.035)
            x_cur = x_end

    # Overhanging weathered coping slabs on surviving top wall spans
    for ca, cb in ((-6.8, 0.8), (3.8, 6.4)):
        n_c = max(1, int(round((cb - ca) / 3.0)))
        for k in range(n_c):
            x0 = ca + (cb - ca) * k / n_c
            x1 = ca + (cb - ca) * (k + 1) / n_c
            m.stone_block(0.5 * (x0 + x1), 0.0, 2.84, (x1 - x0) - 0.10, 2.48, 0.42,
                          zone="granite_pale", chip=0.16, bevel=0.08, moss_top=0.70, disp=0.025)

    # Tumbled coping block and mossy stones beside the crumbled right end
    xf_t1 = Matrix.Translation((8.4, -1.65, -0.25)) @ Euler((0.24, 0.18, 0.38)).to_matrix().to_4x4()
    m.stone_block(0.0, 0.0, 0.0, 2.4, 1.9, 0.52, "granite_pale", chip=0.22, bevel=0.08, xform=xf_t1, moss_top=0.72, disp=0.03)
    m.boulder(10.1, 0.55, 0.25, 1.15, 0.95, 0.65, "granite_mono", sides=7, rings=3, flat_bottom=True, moss_top=0.68)
    m.boulder(2.4, -1.55, 0.20, 0.95, 0.85, 0.52, "granite_mono", sides=7, rings=3, flat_bottom=True, moss_top=0.62)

    return m


# ---------------------------------------------------------------------------
# 4. PILGRIMAGE SHELTER (~20 x 14 studs footprint, open-sided, bench + incense stand)
# ---------------------------------------------------------------------------

def build_pilgrimage_shelter():
    """Open-sided East-Asian roofed rest pavilion (~20 x 14 footprint) with bench and incense stand."""
    m = BellwoodMesh(401)

    # Footprint: plinth 17.6 x 11.6, roof eaves 20.6 x 14.4 (~20 x 14 studs overall footprint!)
    pl_w, pl_d, pl_h = 17.6, 11.6, 1.65

    # 1. Stepped mossy granite foundation plinth (Z = -1.2 to +1.65)
    m.stone_block(0.0, 0.0, -1.20, pl_w + 1.0, pl_d + 1.0, 1.60, "granite_ashlar", chip=0.10, bevel=0.10, moss_top=0.45, disp=0.03)
    m.stone_block(0.0, 0.0, 0.35, pl_w, pl_d, pl_h - 0.35, "granite_ashlar", chip=0.10, bevel=0.09, moss_top=0.35, disp=0.025)

    # Flagstone paving deck on plinth top
    for ix in range(4):
        for iy in range(3):
            fx = -pl_w * 0.5 + 0.4 + (pl_w - 0.8) * (ix + 0.5) / 4.0
            fy = -pl_d * 0.5 + 0.4 + (pl_d - 0.8) * (iy + 0.5) / 3.0
            m.stone_block(fx, fy, pl_h - 0.06, (pl_w - 0.8) / 4.0 - 0.12, (pl_d - 0.8) / 3.0 - 0.12, 0.24,
                          zone="granite_pale" if (ix + iy) % 2 == 0 else "granite_mono",
                          chip=0.10, bevel=0.06, moss_top=0.18, disp=0.015)

    # Three even 0.61-stud risers from grade up to the 1.83 flagstone deck, 1.2-stud treads
    m.stone_block(0.0, -pl_d * 0.5 - 0.55, -0.60, 6.2, 1.3, 1.82, "granite_pale", chip=0.12, bevel=0.08, moss_top=0.22, disp=0.02)
    m.stone_block(0.0, -pl_d * 0.5 - 1.75, -0.60, 6.6, 1.3, 1.21, "granite_mono", chip=0.14, bevel=0.08, moss_top=0.32, disp=0.02)

    # 2. Six dark lacquered columns on stone drum bases (open on all sides)
    col_xs = (-7.4, 0.0, 7.4)
    col_ys = (-4.4, 4.4)
    col_top = 11.4
    for cx in col_xs:
        for cy in col_ys:
            # Skip front-center column so the front entrance is a wide 14.8-stud open vista!
            if cx == 0.0 and cy < 0.0:
                continue
            stone_drum_base(m, cx, cy, pl_h + 0.14, 0.52, h=0.82)
            m.cylinder((cx, cy, pl_h + 0.94), (cx, cy, col_top), 0.50, 0.46, "timber_lacquer", sides=10)
            m.cylinder((cx, cy, pl_h + 0.92), (cx, cy, pl_h + 1.14), 0.55, 0.54, "bronze_patina", sides=10)

    # Low open back & side timber railings (waist-height, keeping shelter airy and open-sided)
    # Back bays (between x = -7.4..0 and 0..+7.4 along y = +4.4)
    for rx in (-3.7, 3.7):
        m.box(rx, 4.4, pl_h + 0.45, 6.6, 0.34, 0.30, "timber_lacquer", bevel=0.03)
        m.box(rx, 4.4, pl_h + 2.35, 6.8, 0.42, 0.28, "timber_lacquer", bevel=0.03)
        for bx in (-2.2, -0.7, 0.7, 2.2):
            m.box(rx + bx, 4.4, pl_h + 0.72, 0.20, 0.22, 1.65, "timber_weathered", bevel=0.02)
    # Short side return rails along outer flanks (leaving front half open for side entry)
    for side in (-1, 1):
        m.box(side * 7.4, 2.0, pl_h + 0.45, 0.34, 4.2, 0.30, "timber_lacquer", bevel=0.03)
        m.box(side * 7.4, 2.0, pl_h + 2.35, 0.42, 4.4, 0.28, "timber_lacquer", bevel=0.03)
        for by in (0.6, 1.9, 3.2):
            m.box(side * 7.4, by, pl_h + 0.72, 0.22, 0.20, 1.65, "timber_weathered", bevel=0.02)

    # 3. Upper eaves beams, corner braces, and dougong brackets
    for sy in (-4.4, 4.4):
        m.box(0.0, sy, col_top - 0.85, 16.4, 0.74, 0.95, "timber_lacquer", bevel=0.04)
        m.box(0.0, sy, col_top + 0.15, 17.2, 0.62, 0.58, "timber_weathered", bevel=0.03)
    for sx in (-7.4, 7.4):
        m.box(sx, 0.0, col_top - 0.87, 0.74, 10.4, 0.99, "timber_lacquer", bevel=0.04)
    # Interior tie beam spanning front-to-back at center & outer bays
    for sx in (-7.4, 0.0, 7.4):
        m.box(sx, 0.0, col_top - 0.35, 0.62, 9.6, 0.78, "timber_weathered", bevel=0.03)
    # Knee braces at front wide opening
    for side in (-1, 1):
        m.cylinder((side * 6.95, -4.4, col_top - 2.35), (side * 5.05, -4.4, col_top - 0.75), 0.28, 0.26, "timber_lacquer", sides=6)

    for cx in (-7.4, -2.6, 2.6, 7.4):
        for cy in (-4.5, 4.5):
            dougong_cluster(m, cx, cy, col_top + 0.35, span_dir="Y", scale=0.58)

    # 4. Curved hip-and-gable tiled roof (eaves ~20.4 x 14.2 studs)
    curved_hip_gable_roof(
        m, z_eave=col_top + 1.35, half_x=10.2, half_y=7.1, ridge_half_x=5.6, rise=4.6,
        eave_flare=1.75, rib_spacing=1.38, slope_steps=4, bronze_finials=True, rafter_step=2.2,
    )

    # 5. Carved dark timber pilgrim's bench along the back-left bay (X = -5.6 to +0.8, Y = +2.4)
    bx, by, bz = -2.4, 2.45, pl_h + 0.16
    # Contoured thick timber seat planks (2 slightly gapped boards)
    m.box(bx, by - 0.52, bz + 1.52, 6.8, 0.92, 0.26, "timber_bench", bevel=0.05)
    m.box(bx, by + 0.48, bz + 1.52, 6.8, 0.92, 0.26, "timber_bench", bevel=0.05)
    # Three stout mortised timber leg frames + lower footrest stretcher
    for lx in (bx - 2.7, bx, bx + 2.7):
        m.box(lx, by - 0.65, bz, 0.42, 0.38, 1.54, "timber_lacquer", bevel=0.03)
        m.box(lx, by + 0.65, bz, 0.42, 0.38, 1.54, "timber_lacquer", bevel=0.03)
        m.box(lx, by, bz + 0.42, 0.34, 1.48, 0.26, "timber_weathered", bevel=0.02)
    m.box(bx, by, bz + 0.46, 5.6, 0.28, 0.24, "timber_weathered", bevel=0.02)
    # Low scrolled armrest ends
    for side in (-1, 1):
        m.box(bx + side * 3.18, by, bz + 1.74, 0.36, 1.78, 0.52, "timber_lacquer", bevel=0.05)

    # 6. Dedicated incense stand on the right bay (X = +4.2, Y = -0.3)
    ix, iy, iz = 4.2, -0.35, pl_h + 0.16
    # Carved stepped granite pedestal with shallow lotus relief on front
    m.stone_block(ix, iy, iz, 2.8, 2.8, 0.45, "granite_pale", chip=0.10, bevel=0.07, moss_top=0.22, disp=0.015)
    m.stone_block(ix, iy, iz + 0.42, 2.15, 2.15, 1.78, "granite_mono", chip=0.10, bevel=0.08, moss_top=0.18, disp=0.015)
    m.lotus_emblem(ix, iy - 1.09, iz + 1.32, 0.54, depth=0.06, facing="-Y")
    m.stone_block(ix, iy, iz + 2.18, 2.55, 2.55, 0.32, "granite_pale", chip=0.10, bevel=0.07, moss_top=0.20, disp=0.015)

    # Large temple bronze tripod incense censer (ding) atop pedestal
    cz = iz + 2.48
    for k in range(3):
        ang = 2.0 * pi * k / 3.0 + 0.52
        m.cylinder((ix + 0.64 * cos(ang), iy + 0.64 * sin(ang), cz),
                   (ix + 0.54 * cos(ang), iy + 0.54 * sin(ang), cz + 0.56),
                   0.15, 0.18, "bronze_patina", sides=6)
    m.lathe(ix, iy, [
        (0.48, cz + 0.42), (0.98, cz + 0.70), (1.10, cz + 1.12),
        (0.96, cz + 1.44), (1.06, cz + 1.56), (0.86, cz + 1.56), (0.78, cz + 1.32),
    ], "bronze_verdigris", sides=14, smooth=True)
    # Compacted pale ash bed + unlit bronze incense stick stubs (static, non-emissive)
    m.lathe(ix, iy, [(0.76, cz + 1.30), (0.64, cz + 1.46), (0.10, cz + 1.54)], "incense_ash", sides=10, smooth=True)
    for dx, dy, tilt_x, tilt_y in ((-0.16, 0.05, 0.06, -0.04), (0.04, -0.08, -0.03, 0.07), (0.18, 0.10, 0.05, 0.05)):
        m.cylinder((ix + dx, iy + dy, cz + 1.45), (ix + dx + tilt_x, iy + dy + tilt_y, cz + 2.25),
                   0.025, 0.020, "timber_weathered", sides=4, smooth=False)
    # Twin upright bronze ear handles
    for s_ear in (-1, 1):
        ex = ix + s_ear * 1.04
        m.cylinder((ex, iy, cz + 1.40), (ex + s_ear * 0.16, iy, cz + 1.92), 0.10, 0.09, "bronze_patina", sides=6)
        m.cylinder((ex + s_ear * 0.16, iy, cz + 1.92), (ex - s_ear * 0.06, iy, cz + 1.98), 0.09, 0.09, "bronze_patina", sides=6)
        m.cylinder((ex - s_ear * 0.06, iy, cz + 1.98), (ex - s_ear * 0.08, iy, cz + 1.52), 0.09, 0.09, "bronze_patina", sides=6)

    return m


# ---------------------------------------------------------------------------
# Piece registry, verification, and GLB export
# ---------------------------------------------------------------------------

BUILDERS = {
    "Bell_Causeway_Straight": (build_causeway_straight, "ext_causeway_straight.png", True),
    "Bell_Causeway_Broken": (build_causeway_broken, "ext_causeway_broken.png", True),
    "Bell_Causeway_Ford": (build_causeway_ford, "ext_causeway_ford.png", True),
    "Bell_Gatehouse_Intact": (lambda: build_gatehouse(ruined=False), "ext_gatehouse_intact.png", False),
    "Bell_Gatehouse_Ruined": (lambda: build_gatehouse(ruined=True), "ext_gatehouse_ruined.png", False),
    "Bell_Burial_Markers": (build_burial_markers, "ext_burial_markers.png", False),
    "Bell_Burial_Offering": (build_burial_offering, "ext_burial_offering.png", False),
    "Bell_Burial_Wall": (build_burial_wall, "ext_burial_wall.png", False),
    "Bell_Pilgrimage_Shelter": (build_pilgrimage_shelter, "ext_pilgrimage_shelter.png", False),
}

# The authored origin is kept (no bbox recentring): it sits on the axis a placement row needs.
PIVOTS = {
    "Bell_Causeway_Straight": "road centre line, mid-length; Z 0 = 0.2 below the waterline",
    "Bell_Causeway_Broken": "road centre line, mid-length (centre of the breach); Z 0 = 0.25 below the waterline",
    "Bell_Causeway_Ford": "ford centre line, mid-length; Z 0 = 0.2 below the waterline",
    "Bell_Gatehouse_Intact": "road centre line under the gate; Z 0 = road grade",
    "Bell_Gatehouse_Ruined": "road centre line under the gate; Z 0 = road grade",
    "Bell_Burial_Markers": "centre of the marker cluster; Z 0 = ground",
    "Bell_Burial_Offering": "centre of the altar; Z 0 = ground",
    "Bell_Burial_Wall": "wall centre line, x 0 is 8.5 studs from the pier axis; Z 0 = ground",
    "Bell_Pilgrimage_Shelter": "centre of the plinth (steps extend to Y -8.2 at the front); Z 0 = ground",
}


def verify_and_spec(name, objs, offset):
    """Per sub-mesh tri cap, one material and UV layer each, gatehouse road clearance, bounds."""
    subs, slivers = {}, 0
    lo, hi = np.full(3, 1e9), np.full(3, -1e9)
    for obj in objs:
        mesh = obj.data
        mesh.calc_loop_triangles()
        tris = len(mesh.loop_triangles)
        if not (0 < tris < TRI_LIMIT):
            raise ValueError(f"{obj.name}: {tris} tris violates 0 < tris < {TRI_LIMIT}")
        if len(mesh.materials) != 1 or len(mesh.uv_layers) != 1:
            raise ValueError(f"{obj.name}: expected 1 material and 1 UV layer")
        slivers += sum(1 for t in mesh.loop_triangles if t.area < 1e-8)
        co = np.empty(len(mesh.vertices) * 3, dtype=np.float64)
        mesh.vertices.foreach_get("co", co)
        co = co.reshape(-1, 3)
        lo, hi = np.minimum(lo, co.min(axis=0)), np.maximum(hi, co.max(axis=0))
        if "Gatehouse" in name:
            inside = (np.abs(co[:, 0]) < 9.0) & (co[:, 2] > 0.1) & (co[:, 2] < 22.0)
            if inside.any():
                raise ValueError(f"{obj.name}: {int(inside.sum())} vertices inside the 18 x 22 road passage")
        subs[obj.name] = tris
    size = [round(float(hi[i] - lo[i]), 2) for i in range(3)]
    total = sum(subs.values())
    print(
        f"BELLWOOD {name}: {total} tris; subs {subs}; W/D/H (Blender X/Y/Z) {size}; "
        f"X {lo[0]:.2f}..{hi[0]:.2f} Y {lo[1]:.2f}..{hi[1]:.2f} Z {lo[2]:.2f}..{hi[2]:.2f}; sliver tris {slivers}",
        flush=True,
    )
    return {
        "name": name,
        "sub_meshes": subs,
        "triangles_total": total,
        "bounds_blender_min": [round(float(v), 3) for v in lo],
        "bounds_blender_max": [round(float(v), 3) for v in hi],
        "size_studs_blender_xyz": size,
        "size_studs_roblox_xyz": [size[0], size[2], size[1]],
        "pivot": PIVOTS[name],
        "recenter_offset_xy": [round(offset[0], 3), round(offset[1], 3)],
    }


def read_glb_json(path):
    data = path.read_bytes()
    magic = struct.unpack_from("<4s", data, 0)[0]
    length, kind = struct.unpack_from("<I4s", data, 12)
    if magic != b"glTF" or kind != b"JSON":
        raise RuntimeError(f"{path.name}: not a GLB with a JSON chunk")
    return json.loads(data[20 : 20 + length])


def export_glb(objs, path):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    result = bpy.ops.export_scene.gltf(
        filepath=str(path),
        export_format="GLB",
        use_selection=True,
        export_apply=False,
        export_yup=True,
        export_normals=True,
        export_texcoords=True,
        export_materials="EXPORT",
    )
    if result != {"FINISHED"} or not path.is_file() or path.stat().st_size < 1024:
        raise RuntimeError(f"Export failed or too small: {path}")
    # Read back what was written: node names, triangles and bounds in glTF (= Roblox) axes.
    g = read_glb_json(path)
    nodes = {}
    for node in g["nodes"]:
        if "mesh" not in node:
            continue
        t = node.get("translation", [0.0, 0.0, 0.0])
        tris, nlo, nhi = 0, [1e9] * 3, [-1e9] * 3
        for prim in g["meshes"][node["mesh"]]["primitives"]:
            tris += g["accessors"][prim["indices"]]["count"] // 3
            acc = g["accessors"][prim["attributes"]["POSITION"]]
            nlo = [min(a, b + c) for a, b, c in zip(nlo, acc["min"], t)]
            nhi = [max(a, b + c) for a, b, c in zip(nhi, acc["max"], t)]
        if not 0 < tris < TRI_LIMIT:
            raise RuntimeError(f"{path.name}: node {node.get('name')} has {tris} tris")
        nodes[node["name"]] = {
            "tris": tris,
            "centre_roblox_xyz": [round(0.5 * (a + b), 3) for a, b in zip(nlo, nhi)],
            "size_roblox_xyz": [round(b - a, 3) for a, b in zip(nlo, nhi)],
        }
    if set(nodes) != {o.name for o in objs}:
        raise RuntimeError(f"{path.name}: GLB nodes {sorted(nodes)} differ from {sorted(o.name for o in objs)}")
    return nodes, path.stat().st_size


# ---------------------------------------------------------------------------
# Daylight staging and review renders
# ---------------------------------------------------------------------------

def forest_ground_material():
    mat = bpy.data.materials.new("MAT_Bellwood_Preview_Ground")
    mat.use_nodes = True
    tree = mat.node_tree
    bsdf = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.92
    geom = tree.nodes.new("ShaderNodeNewGeometry")
    n1 = tree.nodes.new("ShaderNodeTexNoise")
    n1.inputs["Scale"].default_value = 0.08
    n1.inputs["Detail"].default_value = 5.0
    n2 = tree.nodes.new("ShaderNodeTexNoise")
    n2.inputs["Scale"].default_value = 0.85
    n2.inputs["Detail"].default_value = 3.0
    tree.links.new(geom.outputs["Position"], n1.inputs["Vector"])
    tree.links.new(geom.outputs["Position"], n2.inputs["Vector"])
    ramp = tree.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.30
    ramp.color_ramp.elements[0].color = (0.095, 0.125, 0.065, 1.0)
    ramp.color_ramp.elements[1].position = 0.72
    ramp.color_ramp.elements[1].color = (0.195, 0.245, 0.115, 1.0)
    mid = ramp.color_ramp.elements.new(0.52)
    mid.color = (0.145, 0.140, 0.095, 1.0)
    tree.links.new(n1.outputs["Fac"], ramp.inputs[0])
    tree.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    bump = tree.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.32
    bump.inputs["Distance"].default_value = 0.14
    tree.links.new(n2.outputs["Fac"], bump.inputs["Height"])
    tree.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def shallow_water_material():
    mat = bpy.data.materials.new("MAT_Bellwood_Preview_Water")
    mat.use_nodes = True
    tree = mat.node_tree
    bsdf = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.055, 0.115, 0.105, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.14
    bsdf.inputs["Specular IOR Level"].default_value = 0.65
    geom = tree.nodes.new("ShaderNodeNewGeometry")
    rip = tree.nodes.new("ShaderNodeTexNoise")
    rip.inputs["Scale"].default_value = 0.45
    rip.inputs["Detail"].default_value = 3.0
    tree.links.new(geom.outputs["Position"], rip.inputs["Vector"])
    bump = tree.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.06
    bump.inputs["Distance"].default_value = 0.05
    tree.links.new(rip.outputs["Fac"], bump.inputs["Height"])
    tree.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def water_quad(collection, name, cx, cy, half_x, half_y, z=0.22):
    wmesh = bpy.data.meshes.new(name)
    wmesh.from_pydata([(cx - half_x, cy - half_y, z), (cx + half_x, cy - half_y, z),
                       (cx + half_x, cy + half_y, z), (cx - half_x, cy + half_y, z)], [], [(0, 1, 2, 3)])
    wmesh.update()
    wmesh.materials.append(shallow_water_material())
    collection.objects.link(bpy.data.objects.new(name, wmesh))


def make_ground_mesh(collection, half=260.0, step=6.0, flooded=False, hills=True):
    nx = int(round((2.0 * half) / step))
    verts, faces = [], []
    for j in range(nx + 1):
        y = -half + (2.0 * half) * j / nx
        for i in range(nx + 1):
            x = -half + (2.0 * half) * i / nx
            r = hypot(x, y)
            # Flat foreground around the piece; gentle forest hills beyond 70 studs
            rim = max(0.0, (r - 68.0) / 140.0) if hills else 0.0
            hill = rim * rim * (26.0 + 14.0 * sin(x * 0.032) + 12.0 * cos(y * 0.028))
            und = 0.18 * sin(x * 0.17) * cos(y * 0.19) * min(1.0, max(0.0, (r - 12.0) / 20.0))
            z = (-1.15 if flooded and r < 52.0 else -0.02) + und + hill
            verts.append((x, y, z))
    for j in range(nx):
        for i in range(nx):
            a = j * (nx + 1) + i
            faces.append((a, a + 1, a + nx + 2, a + nx + 1))
    mesh = bpy.data.meshes.new("PreviewGround")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.materials.append(forest_ground_material())
    collection.objects.link(bpy.data.objects.new("PreviewGround", mesh))
    if flooded:
        water_quad(collection, "PreviewWater", 0.0, 0.0, 120.0, 120.0)


def setup_daylight_scene(scene):
    world = bpy.data.worlds.new("Bellwood_Daylight")
    world.use_nodes = True
    tree = world.node_tree
    bg = next(n for n in tree.nodes if n.type == "BACKGROUND")
    co = tree.nodes.new("ShaderNodeTexCoord")
    sep = tree.nodes.new("ShaderNodeSeparateXYZ")
    ramp = tree.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (0.48, 0.56, 0.54, 1.0)
    ramp.color_ramp.elements[1].position = 0.55
    ramp.color_ramp.elements[1].color = (0.24, 0.38, 0.54, 1.0)
    tree.links.new(co.outputs["Generated"], sep.inputs[0])
    tree.links.new(sep.outputs["Z"], ramp.inputs[0])
    tree.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 0.62
    scene.world = world

    # Soft afternoon sun (key) and a cool sky fill
    sun_d = bpy.data.lights.new("Bellwood_Sun", "SUN")
    sun_d.energy = 2.65
    sun_d.color = (1.0, 0.93, 0.80)
    sun_d.angle = radians(6.5)
    sun = bpy.data.objects.new("Bellwood_Sun", sun_d)
    sun.rotation_euler = Vector((0.58, 0.42, -0.70)).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(sun)

    fill_d = bpy.data.lights.new("Bellwood_SkyFill", "SUN")
    fill_d.energy = 0.42
    fill_d.color = (0.68, 0.82, 0.96)
    fill_d.angle = radians(40.0)
    fill = bpy.data.objects.new("Bellwood_SkyFill", fill_d)
    fill.rotation_euler = Vector((-0.55, -0.25, -0.80)).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(fill)

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 4
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.view_settings.view_transform = "AgX"
    for look in ("AgX - Medium High Contrast", "Medium High Contrast", "None"):
        try:
            scene.view_settings.look = look
            break
        except TypeError:
            continue
    scene.view_settings.exposure = -0.15


def preview_material(mat):
    """Copy of the atlas material whose back faces render transparent, as Roblox culls them:
    a flipped face shows up in review as a hole instead of hiding behind Cycles' two-sided shading."""
    prev = mat.copy()
    prev.name = "MAT_Bellwood_Preview_Culled"
    tree = prev.node_tree
    out = next(n for n in tree.nodes if n.type == "OUTPUT_MATERIAL")
    bsdf = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    geo = tree.nodes.new("ShaderNodeNewGeometry")
    transparent = tree.nodes.new("ShaderNodeBsdfTransparent")
    mix = tree.nodes.new("ShaderNodeMixShader")
    tree.links.new(geo.outputs["Backfacing"], mix.inputs[0])
    tree.links.new(bsdf.outputs["BSDF"], mix.inputs[1])
    tree.links.new(transparent.outputs["BSDF"], mix.inputs[2])
    tree.links.new(mix.outputs["Shader"], out.inputs["Surface"])
    return prev


def figure_material():
    mat = bpy.data.materials.new("MAT_Scale_Figure")
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.85, 0.32, 0.12, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.6
    return mat


def make_figure(collection, loc, yaw_deg, mat):
    """5-stud blocky stand-in for a Roblox character (legs 2, torso 2, head 1), for scale."""
    parts = [(-0.5, 0, 0, 0.9, 0.9, 2.0), (0.5, 0, 0, 0.9, 0.9, 2.0), (0, 0, 2.0, 2.0, 1.0, 2.0),
             (-1.45, 0, 2.05, 0.8, 0.8, 1.9), (1.45, 0, 2.05, 0.8, 0.8, 1.9), (0, 0, 4.0, 1.1, 1.1, 1.0)]
    verts, faces = [], []
    for cx, cy, z0, w, d, h in parts:
        x0, x1, y0, y1, z1 = cx - w / 2, cx + w / 2, cy - d / 2, cy + d / 2, z0 + h
        b = len(verts)
        verts += [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                  (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
        faces += [(b, b + 3, b + 2, b + 1), (b + 4, b + 5, b + 6, b + 7), (b, b + 1, b + 5, b + 4),
                  (b + 1, b + 2, b + 6, b + 5), (b + 2, b + 3, b + 7, b + 6), (b + 3, b, b + 4, b + 7)]
    mesh = bpy.data.meshes.new("ScaleFigure_5studs")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new("ScaleFigure_5studs", mesh)
    obj.location = loc
    obj.rotation_euler.z = radians(yaw_deg)
    collection.objects.link(obj)
    return obj


def instance_piece(objs, collection, loc, yaw_deg, prev_mat, prefix):
    for obj in objs:
        inst = bpy.data.objects.new(f"{prefix}_{obj.name}", obj.data)
        inst.location = loc
        inst.rotation_euler.z = radians(yaw_deg)
        collection.objects.link(inst)
        inst.material_slots[0].link = "OBJECT"
        inst.material_slots[0].material = prev_mat


def measure_png_luminance(path):
    img = bpy.data.images.load(str(path), check_existing=False)
    try:
        px = np.array(img.pixels[:], dtype=np.float32).reshape(-1, 4)
        lum = (0.2126 * px[:, 0] + 0.7152 * px[:, 1] + 0.0722 * px[:, 2]) * 255.0
        return float(lum.mean()), float(np.percentile(lum, 5)), float(np.percentile(lum, 95))
    finally:
        bpy.data.images.remove(img)


def render_camera(scene, cam, eye, target, lens, filepath, res=(1280, 720), vertical=False):
    cam.location = Vector(eye)
    cam.rotation_euler = (Vector(target) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    cam.data.sensor_fit = "VERTICAL" if vertical else "AUTO"
    cam.data.sensor_height = 24.0
    cam.data.lens = lens
    cam.data.clip_end = 2000.0
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.filepath = str(filepath)
    result = bpy.ops.render.render(write_still=True)
    if result != {"FINISHED"} or not filepath.is_file():
        raise RuntimeError(f"Render failed for {filepath}")
    mean_l, p05, p95 = measure_png_luminance(filepath)
    print(f"RENDER {filepath.name}: mean_lum={mean_l:.1f} (p05={p05:.1f}, p95={p95:.1f})", flush=True)
    return {"file": filepath.name, "mean_luminance": round(mean_l, 2), "p05": round(p05, 2), "p95": round(p95, 2)}


# Eye-height (5.5 studs) beauty shots: (eye, target, lens), and where the 5-stud figure stands
PIECE_CAMERAS = {
    "Bell_Causeway_Straight": ((15.5, -30.5, 5.5), (0.0, 2.5, 1.4), 32),
    "Bell_Causeway_Broken": ((16.0, -30.0, 5.5), (0.0, 1.5, 0.8), 32),
    "Bell_Causeway_Ford": ((15.5, -29.5, 5.5), (0.0, 2.0, 1.2), 32),
    "Bell_Gatehouse_Intact": ((18.0, -58.0, 5.5), (0.0, 0.0, 21.0), 22),
    "Bell_Gatehouse_Ruined": ((22.0, -57.0, 5.5), (1.5, 0.0, 20.0), 22),
    "Bell_Burial_Markers": ((8.5, -19.5, 5.5), (-0.8, 0.2, 2.6), 28),
    "Bell_Burial_Offering": ((7.5, -12.5, 5.8), (0.0, 0.0, 2.4), 32),
    "Bell_Burial_Wall": ((10.5, -24.0, 6.0), (0.3, 0.0, 2.0), 30),
    "Bell_Pilgrimage_Shelter": ((17.0, -30.0, 5.5), (0.0, 0.0, 8.0), 26),
}
FIGURE_SPOTS = {
    "Bell_Causeway_Straight": ((-2.2, -6.0, 1.50), 20.0),
    "Bell_Causeway_Broken": ((2.4, -15.0, 1.52), 15.0),
    "Bell_Causeway_Ford": ((-1.4, -4.4, 1.08), 25.0),
    "Bell_Gatehouse_Intact": ((2.5, -6.0, 0.0), 20.0),
    "Bell_Gatehouse_Ruined": ((-2.5, -6.0, 0.0), 20.0),
    "Bell_Burial_Markers": ((-9.6, -2.4, 0.0), 30.0),
    "Bell_Burial_Offering": ((-5.0, -3.2, 0.0), 35.0),
    "Bell_Burial_Wall": ((-12.6, -1.8, 0.0), 25.0),
    "Bell_Pilgrimage_Shelter": ((-3.0, -1.6, 1.83), 20.0),
}


def render_piece_shot(scene, cam, name, objs, flooded, filename, prev_mat, fig_mat):
    stage = bpy.data.collections.new(f"COL_Stage_{name}")
    scene.collection.children.link(stage)
    instance_piece(objs, stage, (0.0, 0.0, 0.0), 0.0, prev_mat, "Inst")
    loc, yaw = FIGURE_SPOTS[name]
    make_figure(stage, loc, yaw, fig_mat)
    make_ground_mesh(stage, half=240.0, step=6.0, flooded=flooded)
    eye, target, lens = PIECE_CAMERAS[name]
    stats = render_camera(scene, cam, eye, target, lens, RENDERS / filename)
    bpy.data.collections.remove(stage)
    return stats


def render_group_overview(scene, cam, pieces, prev_mat, fig_mat):
    stage = bpy.data.collections.new("COL_Stage_Overview")
    scene.collection.children.link(stage)
    make_ground_mesh(stage, half=280.0, step=7.0, flooded=False)
    water_quad(stage, "OverviewPool", -25.0, -5.0, 33.0, 27.0)
    layout = [
        ("Bell_Causeway_Straight", (-46.0, -5.0, 0.0), 0.0),
        ("Bell_Causeway_Broken", (-27.0, -5.0, 0.0), 0.0),
        ("Bell_Causeway_Ford", (-8.0, -5.0, 0.0), 0.0),
        ("Bell_Gatehouse_Intact", (-26.0, 46.0, 0.0), -8.0),
        ("Bell_Gatehouse_Ruined", (28.0, 46.0, 0.0), 10.0),
        ("Bell_Pilgrimage_Shelter", (48.0, 10.0, 0.0), -24.0),
        ("Bell_Burial_Wall", (22.0, -6.0, 0.0), -8.0),
        ("Bell_Burial_Markers", (40.0, -16.0, 0.0), -12.0),
        ("Bell_Burial_Offering", (24.0, -20.0, 0.0), -20.0),
    ]
    for name, loc, yaw in layout:
        instance_piece(pieces[name], stage, loc, yaw, prev_mat, "Ov")
    make_figure(stage, (12.0, -18.0, 0.0), 10.0, fig_mat)
    stats = render_camera(scene, cam, eye=(8.0, -98.0, 40.0), target=(2.0, 14.0, 14.0), lens=28,
                          filepath=RENDERS / "ext_group_overview.png")
    bpy.data.collections.remove(stage)
    return stats


def render_distance_read(scene, cam, pieces, prev_mat):
    """All nine pieces on a 300-stud arc around a player's eye, at Roblox's 70 degree vertical FOV on
    1920 x 1080; a horizon band is cropped out as a second image for closer reading."""
    stage = bpy.data.collections.new("COL_Stage_Read300")
    scene.collection.children.link(stage)
    make_ground_mesh(stage, half=700.0, step=20.0, flooded=False, hills=False)
    order = ["Bell_Burial_Offering", "Bell_Causeway_Ford", "Bell_Burial_Markers", "Bell_Gatehouse_Ruined",
             "Bell_Pilgrimage_Shelter", "Bell_Gatehouse_Intact", "Bell_Causeway_Broken", "Bell_Burial_Wall",
             "Bell_Causeway_Straight"]
    for k, name in enumerate(order):
        theta = radians(-40.0 + 10.0 * k)
        px, py = 300.0 * sin(theta), 300.0 * cos(theta)
        if "Causeway" in name:
            water_quad(stage, f"ReadPool_{k}", px, py, 30.0, 30.0)
        instance_piece(pieces[name], stage, (px, py, 0.0), -theta * 180.0 / pi + 35.0, prev_mat, f"Read{k}")
    path = RENDERS / "ext_read_300.png"
    stats = render_camera(scene, cam, eye=(0.0, 0.0, 5.5), target=(0.0, 300.0, 10.0),
                          lens=12.0 / np.tan(radians(35.0)), filepath=path, res=(1920, 1080), vertical=True)
    bpy.data.collections.remove(stage)

    img = bpy.data.images.load(str(path), check_existing=False)
    try:
        w, h = img.size
        px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
        band = np.ascontiguousarray(px[h // 2 - 110 : h // 2 + 190])  # rows count from the bottom
        crop = bpy.data.images.new("Read300Band", width=w, height=band.shape[0], alpha=False)
        crop.pixels.foreach_set(band.ravel())
        crop.filepath_raw = str(RENDERS / "ext_read_300_band.png")
        crop.file_format = "PNG"
        crop.save()
    finally:
        bpy.data.images.remove(img)
    return stats


def main():
    sys.dont_write_bytecode = True
    options = set(sys.argv[sys.argv.index("--") + 1 :]) if "--" in sys.argv else set()
    valid_opts = {"exports-only", "renders-only", "overview", *BUILDERS.keys()}
    unknown = options - valid_opts
    if unknown:
        raise ValueError(f"Unknown options: {unknown}")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    kit_col = bpy.data.collections.new("COL_BellwoodExtensionKit")
    scene.collection.children.link(kit_col)

    mat = build_atlas_material()
    pieces, specs, failures = {}, [], []
    EXPORTS.mkdir(parents=True, exist_ok=True)
    RENDERS.mkdir(parents=True, exist_ok=True)

    for name, (builder, _, _) in BUILDERS.items():
        try:
            objs, offset = builder().to_objects(name, mat, kit_col, recenter=False)
            rec = verify_and_spec(name, objs, offset)
            glb_path = EXPORTS / f"{name}.glb"
            if "renders-only" not in options:
                rec["glb_nodes"], rec["glb_bytes"] = export_glb(objs, glb_path)
            rec["glb"] = glb_path.relative_to(ROOT).as_posix()
            specs.append(rec)
            pieces[name] = objs
        except Exception:
            import traceback
            print(f"PIECE FAILED {name}:\n{traceback.format_exc()}", flush=True)
            failures.append(name)
    if failures:
        raise RuntimeError(f"Pieces failed: {failures}")

    if "renders-only" not in options:
        manifest = {
            "kit": "Bellwood Extension Kit",
            "units": "1 Blender unit = 1 stud",
            "blender_axes": "X across, Y along the run (front -Y), Z up",
            "glb_axes": "Y up; Blender -Y front becomes +Z (glTF and Roblox import)",
            "sub_mesh_naming": "Piece__Stone / __Timber / __Roof / __Bronze / __Earth, _2 for a cut family",
            "tri_limit_per_sub_mesh": TRI_LIMIT,
            "atlas": {
                "resolution": MAP_SIZE,
                "files": [f"Bellwood_Ext_{k}_2048.png" for k in ("Albedo", "Normal", "Roughness", "Metallic", "ORM")],
                "note": "One atlas for every piece. The GLBs embed Albedo, Normal and the packed ORM; "
                        "the loose Roughness and Metallic maps are for SurfaceAppearance.",
            },
            "pieces": specs,
        }
        (EXPORTS / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")

    # Hide the master kit collection; renders use instances carrying the culled preview material
    kit_col.hide_render = True
    kit_col.hide_viewport = True

    if "exports-only" not in options:
        setup_daylight_scene(scene)
        cam_data = bpy.data.cameras.new("CAM_Bellwood_Review")
        cam = bpy.data.objects.new("CAM_Bellwood_Review", cam_data)
        scene.collection.objects.link(cam)
        scene.camera = cam
        prev_mat = preview_material(mat)
        fig_mat = figure_material()

        requested = options.intersection(BUILDERS.keys())
        render_stats = []
        for name, (_, filename, flooded) in BUILDERS.items():
            if (requested and name not in requested) or ("overview" in options and not requested):
                continue
            render_stats.append(render_piece_shot(scene, cam, name, pieces[name], flooded, filename, prev_mat, fig_mat))
        if not requested or "overview" in options:
            render_stats.append(render_group_overview(scene, cam, pieces, prev_mat, fig_mat))
            render_stats.append(render_distance_read(scene, cam, pieces, prev_mat))
        (EXPORTS / "render_stats.json").write_text(json.dumps(render_stats, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()

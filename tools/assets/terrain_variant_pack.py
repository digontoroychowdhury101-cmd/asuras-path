"""Pack the overworld terrain maps (assets/github/terrain_ready, from overworld_terrain_maps.py) into one uploadable GLB per MaterialVariant.

Each GLB is a single 4-stud quad whose node and material carry the variant name; vesp_embed puts the Color, Roughness (+ zero metal) and
Normal maps into the file, so the Roblox importer builds a SurfaceAppearance whose map ids the readback copies into the MaterialVariant.
Writes assets/build/terrain_variants/upload/<Variant>.glb. Stdlib + numpy + PIL.
    python3 tools/assets/terrain_variant_pack.py [Variant ...]
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/github/terrain_ready"
OUT = ROOT / "assets/build/terrain_variants"
VARIANTS = ("AsuraSand", "AsuraSandstone", "AsuraLimestone", "AsuraSalt", "AsuraSnow", "AsuraGlacier", "AsuraMud", "AsuraSlateScree", "AsuraDarkRock")

sys.path.insert(0, str(ROOT / "tools/blender/vesperhold"))
from vesp_embed import embed  # noqa: E402


def quad_glb(name, path):
    # Two triangles, +Y normal, UV 0..1; positions in metres (the importer scales, the readback only needs the maps).
    pos = np.array([[-2, 0, -2], [2, 0, -2], [2, 0, 2], [-2, 0, 2]], np.float32)
    nrm = np.array([[0, 1, 0]] * 4, np.float32)
    uv = np.array([[0, 0], [1, 0], [1, 1], [0, 1]], np.float32)
    idx = np.array([0, 2, 1, 0, 3, 2], np.uint16)
    blobs, views, acc = [], [], []
    off = 0
    for arr, kind, ctype, target in ((pos, "VEC3", 5126, 34962), (nrm, "VEC3", 5126, 34962), (uv, "VEC2", 5126, 34962), (idx, "SCALAR", 5123, 34963)):
        b = arr.tobytes()
        b += b"\0" * (-len(b) % 4)
        views.append({"buffer": 0, "byteOffset": off, "byteLength": len(arr.tobytes()), "target": target})
        a = {"bufferView": len(views) - 1, "componentType": ctype, "count": len(arr), "type": kind}
        if kind == "VEC3" and not acc:
            a["min"], a["max"] = pos.min(0).tolist(), pos.max(0).tolist()
        acc.append(a)
        blobs.append(b)
        off += len(b)
    binary = b"".join(blobs)
    g = {"asset": {"version": "2.0", "generator": "AsurasPath terrain_variant_pack"}, "scene": 0, "scenes": [{"nodes": [0]}],
         "nodes": [{"name": name, "mesh": 0}],
         "meshes": [{"name": name, "primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2}, "indices": 3, "material": 0}]}],
         "materials": [{"name": name, "pbrMetallicRoughness": {"metallicFactor": 0.0, "roughnessFactor": 1.0}}],
         "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(binary)}]}
    j = json.dumps(g, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    out = struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(j) + 8 + len(binary))
    out += struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(binary), b"BIN\x00") + binary
    path.write_bytes(out)


def main(names):
    maps = OUT / "maps"
    raw = OUT / "raw"
    up = OUT / "upload"
    for d in (maps, raw, up):
        d.mkdir(parents=True, exist_ok=True)
    for name in names:
        for kind in ("Color", "Normal", "Roughness"):
            src = SRC / f"{name}_{kind}.png"
            assert src.exists(), src
            (maps / src.name).write_bytes(src.read_bytes())
        size = Image.open(SRC / f"{name}_Color.png").size
        Image.new("L", size, 0).save(maps / f"{name}_Metal.png")
        quad_glb(name, raw / f"{name}.glb")
        n = embed(raw / f"{name}.glb", up / f"{name}.glb", maps)
        assert n < 20_000_000, (name, n)
        print(f"{name}: {n / 1e6:.1f} MB")


if __name__ == "__main__":
    main(sys.argv[1:] or VARIANTS)

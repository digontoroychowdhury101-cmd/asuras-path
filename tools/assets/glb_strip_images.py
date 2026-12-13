"""Copy GLBs without their images: for a kit whose maps are already uploaded (a meshes-only upload makes no new textures).

  python tools/assets/glb_strip_images.py <in_dir> <out_dir>

Drops images, textures and samplers and every texture slot on the materials, keeps material names (the registry maps them),
and rewrites the binary chunk with only the bufferViews the accessors use. New file: glb_split / glb_merge / retone_glb keep
images by design. Self-check at the end: every output parses, holds no image and keeps each mesh's primitive count.
"""
import json
import struct
import sys
from pathlib import Path


def read(path):
    b = path.read_bytes()
    assert b[:4] == b"glTF", path
    n = struct.unpack_from("<I", b, 12)[0]
    j = json.loads(b[20:20 + n])
    off = 20 + n
    bn = struct.unpack_from("<I", b, off)[0]
    return j, b[off + 8:off + 8 + bn]


def strip(j, binary):
    for k in ("images", "textures", "samplers"):
        j.pop(k, None)
    for m in j.get("materials", []):
        for k in ("normalTexture", "occlusionTexture", "emissiveTexture"):
            m.pop(k, None)
        pbr = m.get("pbrMetallicRoughness", {})
        for k in ("baseColorTexture", "metallicRoughnessTexture"):
            pbr.pop(k, None)
    used = sorted({a["bufferView"] for a in j["accessors"] if "bufferView" in a})
    remap, out, views = {}, bytearray(), []
    for i in used:
        v = dict(j["bufferViews"][i])
        start = v.get("byteOffset", 0)
        chunk = binary[start:start + v["byteLength"]]
        while len(out) % 4:
            out += b"\0"
        v["byteOffset"] = len(out)
        out += chunk
        remap[i] = len(views)
        views.append(v)
    for a in j["accessors"]:
        if "bufferView" in a:
            a["bufferView"] = remap[a["bufferView"]]
    j["bufferViews"] = views
    while len(out) % 4:
        out += b"\0"
    j["buffers"] = [{"byteLength": len(out)}]
    return j, bytes(out)


def write(path, j, binary):
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    body = struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(binary), b"BIN\0") + binary
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 12 + len(body)) + body)


def main():
    src, dst = Path(sys.argv[1]), Path(sys.argv[2])
    dst.mkdir(parents=True, exist_ok=True)
    n = 0
    for p in sorted(src.glob("*.glb")):
        j, b = read(p)
        prims = [len(m["primitives"]) for m in j["meshes"]]
        j2, b2 = strip(j, b)
        write(dst / p.name, j2, b2)
        k, _ = read(dst / p.name)  # self-check
        assert "images" not in k and [len(m["primitives"]) for m in k["meshes"]] == prims, p.name
        print(f"{p.name}: {p.stat().st_size} -> {(dst / p.name).stat().st_size} bytes")
        n += 1
    print("STRIPPED", n)


if __name__ == "__main__":
    main()

"""Copy a GLB with byte-identical embedded images stored once (Blender writes one copy per material that loads the map again).

  python tools/assets/glb_dedupe_images.py <in.glb> <out.glb>

Textures that pointed at a duplicate point at the first copy; geometry bytes and materials are unchanged. Self-check at the end:
every image is distinct, each mesh keeps its primitive count, and every texture resolves to the same image bytes as before.
"""
import hashlib
import sys
from pathlib import Path

from glb_strip_images import read, write


def blob(j, binary, view):
    v = j["bufferViews"][view]
    return binary[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]]


def texture_bytes(j, binary):
    return [hashlib.sha256(blob(j, binary, j["images"][t["source"]]["bufferView"])).hexdigest() for t in j["textures"]]


def dedupe(j, binary):
    first, keep = {}, []
    image_map = {}
    for i, im in enumerate(j["images"]):
        h = hashlib.sha256(blob(j, binary, im["bufferView"])).hexdigest()
        if h not in first:
            first[h] = len(keep)
            keep.append(im)
        image_map[i] = first[h]
    for t in j["textures"]:
        t["source"] = image_map[t["source"]]
    j["images"] = keep
    used = sorted({a["bufferView"] for a in j["accessors"] if "bufferView" in a} | {im["bufferView"] for im in keep})
    remap, out, views = {}, bytearray(), []
    for i in used:
        v = dict(j["bufferViews"][i])
        chunk = blob(j, binary, i)
        out += b"\0" * (-len(out) % 4)
        v["byteOffset"] = len(out)
        out += chunk
        remap[i] = len(views)
        views.append(v)
    for item in j["accessors"] + keep:
        if "bufferView" in item:
            item["bufferView"] = remap[item["bufferView"]]
    j["bufferViews"] = views
    out += b"\0" * (-len(out) % 4)
    j["buffers"] = [{"byteLength": len(out)}]
    return j, bytes(out)


def main():
    src, dst = Path(sys.argv[1]), Path(sys.argv[2])
    j, b = read(src)
    prims, before = [len(m["primitives"]) for m in j["meshes"]], texture_bytes(j, b)
    dst.parent.mkdir(parents=True, exist_ok=True)
    write(dst, *dedupe(j, b))
    k, kb = read(dst)
    images = [hashlib.sha256(blob(k, kb, im["bufferView"])).hexdigest() for im in k["images"]]
    assert len(set(images)) == len(images), "duplicate image left"
    assert [len(m["primitives"]) for m in k["meshes"]] == prims and texture_bytes(k, kb) == before, "content changed"
    print(f"{src.name}: {src.stat().st_size} -> {dst.stat().st_size} bytes, {len(images)} images")


if __name__ == "__main__":
    main()

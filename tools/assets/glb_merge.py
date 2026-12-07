"""Join sub-meshes of an embedded GLB that share one texture atlas into fewer meshes (the counterpart of glb_split.py).

  python tools/assets/glb_merge.py <in.glb> <out.glb> <Group>=<Sub>,<Sub>... [<Group>=...]
Each group becomes one node and mesh named <Piece>__<Group> (Piece = the text before "__" in the input's node names), one
primitive with the first sub's material. Every sub in a group must sample the same images in every map slot, so the join
changes no pixel; node translations are baked into the positions. Subs named in no group are copied as they are. Images are
copied byte for byte. Fewer sub-meshes means fewer MeshParts per placement (BiomeDressing.Budget.MeshParts).
Exits 1 if a sub is missing, named twice, or its maps differ from its group's.
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np

COMP = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
SLOTS = (("pbrMetallicRoughness", "baseColorTexture"), ("pbrMetallicRoughness", "metallicRoughnessTexture"), ("normalTexture",),
         ("occlusionTexture",), ("emissiveTexture",))


def read(path):
    f = Path(path).read_bytes()
    n = struct.unpack("<I", f[12:16])[0]
    j = json.loads(f[20:20 + n])
    start = 20 + n + 8
    return j, f[start:start + struct.unpack("<I", f[20 + n:24 + n])[0]]


def accessor(j, b, i):
    a = j["accessors"][i]
    v = j["bufferViews"][a["bufferView"]]
    dt, w = np.dtype(COMP[a["componentType"]]), WIDTH[a["type"]]
    off = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = v.get("byteStride", dt.itemsize * w)
    raw = np.frombuffer(b, dtype=np.uint8, count=stride * (a["count"] - 1) + dt.itemsize * w, offset=off)
    rows = np.lib.stride_tricks.as_strided(raw, shape=(a["count"], dt.itemsize * w), strides=(stride, 1))
    return np.ascontiguousarray(rows).view(dt).reshape(a["count"], w)


def maps(j, mat):
    m = j["materials"][mat]
    out = []
    for path in SLOTS:
        node = m
        for k in path:
            node = node.get(k) if isinstance(node, dict) else None
        out.append(j["textures"][node["index"]]["source"] if node else None)
    return tuple(out), m.get("normalTexture", {}).get("scale", 1.0), m.get("doubleSided", False)


def main(argv):
    if len(argv) < 4:
        print(__doc__)
        return 1
    j, b = read(argv[1])
    nodes = {n["name"]: n for n in j["nodes"] if "mesh" in n}
    piece = next(iter(nodes)).split("__")[0]
    groups, claimed = [], {}
    for spec in argv[3:]:
        g, subs = spec.split("=", 1)
        names = [f"{piece}__{s}" for s in subs.split(",")]
        for nm in names:
            if nm not in nodes or nm in claimed:
                print(f"{nm}: {'missing' if nm not in nodes else 'already in ' + claimed[nm]}")
                return 1
            claimed[nm] = g
        groups.append((f"{piece}__{g}", names))
    groups += [(nm, [nm]) for nm in nodes if nm not in claimed]

    out = {"asset": j["asset"], "scene": 0, "scenes": [{"name": j["scenes"][0].get("name", "Scene"), "nodes": []}], "nodes": [],
           "meshes": [], "accessors": [], "bufferViews": [], "materials": [], "textures": j.get("textures", []),
           "samplers": j.get("samplers", []), "images": []}
    blob, mat_map = bytearray(), {}

    def put(data, target=None):
        while len(blob) % 4:
            blob.append(0)
        v = {"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)}
        if target:
            v["target"] = target
        blob.extend(data)
        out["bufferViews"].append(v)
        return len(out["bufferViews"]) - 1

    for im in j.get("images", []):
        v = j["bufferViews"][im["bufferView"]]
        out["images"].append(dict(im, bufferView=put(b[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]])))

    for name, members in groups:
        first = j["meshes"][nodes[members[0]]["mesh"]]["primitives"][0]
        attrs = sorted(first["attributes"])
        want = maps(j, first["material"])
        cols, idx, base = {a: [] for a in attrs}, [], 0
        for nm in members:
            prims = j["meshes"][nodes[nm]["mesh"]]["primitives"]
            for pr in prims:
                if sorted(pr["attributes"]) != attrs or maps(j, pr["material"]) != want or pr.get("mode", 4) != 4:
                    print(f"{nm}: its attributes, maps or mode differ from {members[0]}'s")
                    return 1
                if any(k in nodes[nm] for k in ("rotation", "scale", "matrix")):
                    print(f"{nm}: carries a rotation, scale or matrix")
                    return 1
                t = np.array(nodes[nm].get("translation", [0, 0, 0]), dtype=np.float32)
                for a in attrs:
                    arr = accessor(j, b, pr["attributes"][a])
                    cols[a].append(arr + t if a == "POSITION" else arr)
                count = j["accessors"][pr["attributes"]["POSITION"]]["count"]
                ix = accessor(j, b, pr["indices"]).reshape(-1).astype(np.uint32) if "indices" in pr else np.arange(count, dtype=np.uint32)
                idx.append(ix + base)
                base += count
        if first["material"] not in mat_map:
            mat_map[first["material"]] = len(out["materials"])
            out["materials"].append(j["materials"][first["material"]])
        prim = {"attributes": {}, "material": mat_map[first["material"]]}
        for a in attrs:
            arr = np.concatenate(cols[a])
            src = j["accessors"][first["attributes"][a]]
            acc = {"bufferView": put(arr.tobytes(), 34962), "componentType": src["componentType"], "count": len(arr), "type": src["type"]}
            if src.get("normalized"):
                acc["normalized"] = True
            if a == "POSITION":
                acc["min"], acc["max"] = arr.min(0).tolist(), arr.max(0).tolist()
            out["accessors"].append(acc)
            prim["attributes"][a] = len(out["accessors"]) - 1
        ix = np.concatenate(idx)
        out["accessors"].append({"bufferView": put(ix.tobytes(), 34963), "componentType": 5125, "count": len(ix), "type": "SCALAR"})
        prim["indices"] = len(out["accessors"]) - 1
        out["meshes"].append({"name": name, "primitives": [prim]})
        out["nodes"].append({"mesh": len(out["meshes"]) - 1, "name": name})
        out["scenes"][0]["nodes"].append(len(out["nodes"]) - 1)
        print(f"{name}: {len(ix) // 3} tris from {len(members)} sub(s)")

    for k in ("textures", "samplers", "images"):
        if not out[k]:
            del out[k]
    out["buffers"] = [{"byteLength": len(blob)}]
    js = json.dumps(out, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    while len(blob) % 4:
        blob.append(0)
    total = 12 + 8 + len(js) + 8 + len(blob)
    Path(argv[2]).write_bytes(struct.pack("<III", 0x46546C67, 2, total) + struct.pack("<II", len(js), 0x4E4F534A) + js
                              + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))

"""A boss file over Roblox's 20 MB limit as two: each with the whole skeleton and about half of the pieces, without the pictures inside (the maps are uploaded on their own).
python halves.py BOSS.glb   -> BOSS_A.glb, BOSS_B.glb; reads both back and compares every point with the original"""
import sys, json, struct, copy, hashlib, numpy as np; sys.path.insert(0, "C:/Users/disha/AsurasPath/work/boss_rigs/lib"); from lab import load_skin
src = sys.argv[1]; b = open(src, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; J0 = json.loads(b[20:20 + n]); B = b[28 + n:]; assert len(J0["skins"]) == 1
size = lambda m: sum(J0["bufferViews"][J0["accessors"][a]["bufferView"]]["byteLength"] for p in J0["meshes"][m]["primitives"] for a in [p["indices"], *p["attributes"].values()])
two = [[], []]; tot = [0, 0]
for i in sorted((i for i, x in enumerate(J0["nodes"]) if "mesh" in x), key=lambda i: -size(J0["nodes"][i]["mesh"])): k = int(tot[1] < tot[0]); two[k].append(i); tot[k] += size(J0["nodes"][i]["mesh"])
def write(mine, out):
    J = copy.deepcopy(J0); [J.pop(k, None) for k in ("images", "textures", "samplers", "materials")]
    keep = [i for i, x in enumerate(J["nodes"]) if "mesh" not in x or i in mine]; new = {o: k for k, o in enumerate(keep)}; J["nodes"] = [J["nodes"][i] for i in keep]
    for x in J["nodes"]:
        if "children" in x: x["children"] = [new[c] for c in x["children"] if c in new]; x["children"] or x.pop("children")
    for x in J["scenes"]: x["nodes"] = [new[c] for c in x["nodes"] if c in new]
    s = J["skins"][0]; s["joints"] = [new[c] for c in s["joints"]]; "skeleton" in s and s.update(skeleton=new[s["skeleton"]])
    M, A, V, body = [], [], [], b""
    def acc(i): nonlocal body; a = dict(J0["accessors"][i]); v = dict(J0["bufferViews"][a["bufferView"]]); x = B[v.get("byteOffset", 0):][: v["byteLength"]]; v["byteOffset"] = len(body); body += x + b"\0" * (-len(x) % 4); V.append(v); a["bufferView"] = len(V) - 1; A.append(a); return len(A) - 1
    for x in J["nodes"]:
        if "mesh" in x: m = copy.deepcopy(J0["meshes"][x["mesh"]]); [(p.pop("material", None), p.update(indices=acc(p["indices"]), attributes={k: acc(a) for k, a in p["attributes"].items()})) for p in m["primitives"]]; M.append(m); x["mesh"] = len(M) - 1
    s["inverseBindMatrices"] = acc(s["inverseBindMatrices"]); J.update(meshes=M, accessors=A, bufferViews=V, buffers=[dict(byteLength=len(body))]); js = json.dumps(J, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4)
    open(out, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(body)) + struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(body), b"BIN\0") + body)
full = load_skin(src); seen = []
for mine, tag in zip(two, "AB"):
    out = src[:-4] + "_%s.glb" % tag; write(mine, out); h = load_skin(out); raw = open(out, "rb").read(); assert list(h["names"]) == list(full["names"]) and np.array_equal(h["rest"], full["rest"]) and list(h["parent"]) == list(full["parent"]), "skeleton differs"
    for c in dict.fromkeys(h["chunk"]): u, v = h["chunk"] == c, full["chunk"] == c; assert all(np.array_equal(h[k][u], full[k][v]) for k in ("P", "N", "UV", "W")), c; seen.append(c)
    print("%s: %d pieces, %d triangles, %d joints, %d bytes, sha256 %s%s" % (out, len(mine), len(h["T"]), len(h["names"]), len(raw), hashlib.sha256(raw).hexdigest(), "" if len(raw) <= 20_000_000 else "  STILL OVER 20 MB"))
assert sorted(seen) == sorted(set(full["chunk"])), "a piece is missing or doubled"; print("every piece once, every point as in the original")

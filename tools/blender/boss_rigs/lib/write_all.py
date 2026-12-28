"""Write a whole boss file again from its own skeleton: old joints stay exactly where they are, new or moved ones are set, every mesh is replaced.
write_all(TEMPLATE.glb, OUT.glb, joints, pieces, keep). joints: dict(name, parent name or None, rest 4x4 in world space), old ones first and in the file's order; keep = how many of the first joints must not change.
pieces: (name, P, N, UV, T, W) with one row per corner group, world space, W on all joints. Reads the file back and stops on any difference."""
import json, struct, hashlib, sys, numpy as np; sys.path.insert(0, "C:/Users/disha/AsurasPath/work/boss_rigs/lib"); from lab import load_skin; from write_rig import quat, top4
def write_all(src, out, joints, pieces, keep):
    b = open(src, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; J = json.loads(b[20:20 + n]); B = b[28 + n:]; d = load_skin(src); names = [j["name"] for j in joints]; rest = np.stack([np.asarray(j["rest"], float) for j in joints]); par = [names.index(j["parent"]) if j["parent"] else -1 for j in joints]; k0 = len(d["names"]); assert names[:k0] == list(d["names"]) and par[:k0] == list(d["parent"]) and np.abs(rest[:keep] - d["rest"][:keep]).max() < 1e-9 and len(set(names)) == len(names) and all(p < i for i, p in enumerate(par) if i >= keep)
    N, sk = J["nodes"], J["skins"][0]; a = J["accessors"][sk["inverseBindMatrices"]]; v = J["bufferViews"][a["bufferView"]]; ibm0 = np.frombuffer(B, "<f4", 16 * k0, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float); S = (d["rest"] @ ibm0)[0]; Si = np.linalg.inv(S); assert np.abs(d["rest"] @ ibm0 - S).max() < 2e-5
    for k in range(keep, len(names)):
        L = np.linalg.inv(rest[par[k]]) @ rest[k]; node = dict(name=names[k], translation=L[:3, 3].tolist(), rotation=quat(L[:3, :3]).tolist())
        if k < k0: N[sk["joints"][k]].pop("scale", None); N[sk["joints"][k]].update(node)
        else: N.append(node); N[sk["joints"][par[k]]].setdefault("children", []).append(len(N) - 1); sk["joints"].append(len(N) - 1)
    old = [i for i, x in enumerate(N) if "mesh" in x]; hold = next((x for x in N if old[0] in x.get("children", [])), None) or J["scenes"][0]
    for x in N + J["scenes"]:
        for key in ("children", "nodes"):
            if key in x: x[key] = [c for c in x[key] if c not in old]
    for i in old: N[i].pop("mesh"); N[i].pop("skin", None); N[i]["name"] = "unused_%d" % i
    V, A, Bv = [], [], []; J["meshes"] = []; pics = [B[J["bufferViews"][m["bufferView"]].get("byteOffset", 0):][: J["bufferViews"][m["bufferView"]]["byteLength"]] if "bufferView" in m else None for m in J.get("images", [])]
    def put(arr, ty, ct, tg=None, **kw): V.append(arr.tobytes()); Bv.append(dict(buffer=0, byteLength=arr.nbytes, **(dict(target=tg) if tg else {}))); A.append(dict(bufferView=len(V) - 1, componentType=ct, count=len(arr), type=ty, **kw)); return len(A) - 1
    free = iter(old)
    for name, P, Nn, UV, T, W in pieces:
        p = (np.c_[P, np.ones(len(P))] @ Si.T)[:, :3].astype("<f4"); q = Nn @ Si[:3, :3].T; q = (q / np.maximum(np.linalg.norm(q, axis=1, keepdims=True), 1e-12)).astype("<f4"); i, w = top4(W); assert len(p) < 65536 and T.max() < len(p); at = dict(POSITION=put(p, "VEC3", 5126, 34962, min=p.min(0).tolist(), max=p.max(0).tolist()), NORMAL=put(q, "VEC3", 5126, 34962), TEXCOORD_0=put(UV.astype("<f4"), "VEC2", 5126, 34962), JOINTS_0=put(i, "VEC4", 5121, 34962), WEIGHTS_0=put(w, "VEC4", 5126, 34962)); J["meshes"].append(dict(name=name, primitives=[dict(attributes=at, indices=put(T.reshape(-1).astype("<u2"), "SCALAR", 5123, 34963), **(dict(material=0) if J.get("materials") else {}))])); m = next(free, None)
        if m is None: N.append({}); m = len(N) - 1
        N[m].clear(); N[m].update(name=name, mesh=len(J["meshes"]) - 1, skin=0); hold.setdefault("children" if "name" in hold and hold not in J["scenes"] else "nodes", []).append(m)
    gone = set(free)      # fewer pieces than before: their empty nodes go, everything that names a node by number follows
    if gone:
        at = {i: k for k, i in enumerate(i for i in range(len(N)) if i not in gone)}; assert not J.get("animations") and len(J["skins"]) == 1; N[:] = [x for i, x in enumerate(N) if i not in gone]
        for x in N + J["scenes"]:
            for key in ("children", "nodes"):
                if key in x: x[key] = [at[c] for c in x[key]]
                if key == "children" and x.get(key) == []: x.pop(key)
        sk["joints"] = [at[j] for j in sk["joints"]]; "skeleton" in sk and sk.update(skeleton=at[sk["skeleton"]])
    sk["inverseBindMatrices"] = put((np.linalg.inv(rest) @ S).transpose(0, 2, 1).astype("<f4"), "MAT4", 5126)
    for m, x in zip(J.get("images", []), pics):   # pictures that live inside the file come along unchanged
        if x is not None: V.append(bytes(x)); Bv.append(dict(buffer=0, byteLength=len(x))); m["bufferView"] = len(V) - 1
    o = 0; body = b""
    for v, x in zip(Bv, V): v["byteOffset"] = o; x += b"\0" * (-len(x) % 4); o += len(x); body += x
    J.update(accessors=A, bufferViews=Bv, buffers=[dict(byteLength=len(body))]); js = json.dumps(J, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4); open(out, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(body)) + struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(body), b"BIN\0") + body)
    c = load_skin(out); order = {n: k for k, n in enumerate(c["names"])}; assert list(c["names"]) == names and list(c["parent"]) == par, "joints differ"; e = np.abs(c["rest"] - rest).max(); assert np.abs(c["rest"][:keep] - d["rest"][:keep]).max() < 1e-9 and e < 1e-5, e; off = 0
    for name, P, Nn, UV, T, W in sorted(pieces, key=lambda x: [y["name"] for y in N if "mesh" in y].index(x[0])): m = slice(off, off + len(P)); off += len(P); assert (c["chunk"][m] == name).all() and np.abs(c["P"][m] - P).max() < 2e-6 and np.abs(c["UV"][m] - UV).max() < 1e-6 and np.abs(c["W"][m] - W / W.sum(1, keepdims=True)).max() < 1e-4, name
    f = open(out, "rb"); f.seek(20 + len(js) + 8); raw_ = f.read(); assert all(raw_[Bv[m["bufferView"]]["byteOffset"]:][: len(x)] == x for m, x in zip(J.get("images", []), pics) if x is not None), "a picture changed"
    cnt = np.unique(c["chunk"][c["T"][:, 0]], return_counts=True)[1]; raw = open(out, "rb").read(); print("FILE OK: %d pieces, largest %d, %d triangles, %d joints (%d kept exactly), at most %d joints a point, %d bytes, sha256 %s, pictures inside %d" % (len(cnt), cnt.max(), len(c["T"]), len(names), keep, (c["W"] > 0).sum(1).max(), len(raw), hashlib.sha256(raw).hexdigest(), len(pics))); return c

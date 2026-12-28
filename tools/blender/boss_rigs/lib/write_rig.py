"""Put mended weights and new joints into a copy of a live boss file. Points, triangles, UVs, normals and old joints are kept exactly.
python write_rig.py LIVE.glb SKIN.npz OUT.glb [EXTRA_MESH_NAME] -> OUT.glb, then reads it back and stops on any difference"""
import sys, json, struct, hashlib, numpy as np; sys.path.insert(0, "C:/Users/disha/AsurasPath/work/boss_rigs/lib"); from lab import load_skin
def quat(R):
    q = np.empty(4); t = np.trace(R)
    if t > 0: s = np.sqrt(t + 1) * 2; q[:] = (R[2, 1] - R[1, 2]) / s, (R[0, 2] - R[2, 0]) / s, (R[1, 0] - R[0, 1]) / s, s / 4
    else: i = int(np.argmax(np.diag(R))); j, k = (i + 1) % 3, (i + 2) % 3; s = np.sqrt(1 + R[i, i] - R[j, j] - R[k, k]) * 2; q[i] = s / 4; q[j] = (R[j, i] + R[i, j]) / s; q[k] = (R[k, i] + R[i, k]) / s; q[3] = (R[k, j] - R[j, k]) / s
    return q / np.linalg.norm(q)
def top4(W):
    i = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, i, 1).astype(np.float64); assert (W > 0).sum(1).max() <= 4, "a point has more than four joints"; w /= w.sum(1, keepdims=True); i[w == 0] = 0; return i.astype("u1"), w.astype("<f4")
def write(live, skin, out, extra=None):
    b = open(live, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; J = json.loads(b[20:20 + n]); B = b[28 + n:]; V = [bytearray(B[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]]) for v in J["bufferViews"]]; A, N = J["accessors"], J["nodes"]
    d = load_skin(live); names, par, rest, W, inv = [str(x) for x in skin["names"]], list(skin["parent"]), skin["rest"], skin["W"], skin["inv"]; old = len(d["names"]); assert len(J["skins"]) == 1 and names[:old] == d["names"] and par[:old] == d["parent"] and len(inv) == len(d["P"]); sk = J["skins"][0]
    ibm0 = np.frombuffer(bytes(V[A[sk["inverseBindMatrices"]]["bufferView"]]), "<f4").reshape(-1, 4, 4).transpose(0, 2, 1).astype(float); S = rest[:old] @ ibm0; assert np.abs(S - S[0]).max() < 2e-5, "joints disagree about the bind pose"
    for k in range(old, len(names)):
        L = np.linalg.inv(rest[par[k]]) @ rest[k]; N.append(dict(name=names[k], translation=L[:3, 3].tolist(), rotation=quat(L[:3, :3]).tolist())); N[sk["joints"][par[k]]].setdefault("children", []).append(len(N) - 1); sk["joints"].append(len(N) - 1)
    ibm = np.concatenate([ibm0, np.linalg.inv(rest[old:]) @ S[0]]).transpose(0, 2, 1).astype("<f4"); a = A[sk["inverseBindMatrices"]]; a["count"] = len(names); V[a["bufferView"]] = bytearray(ibm.tobytes()); off = 0; Wr = W[inv]
    for x in list(N):
        if "mesh" not in x: continue
        for pr in J["meshes"][x["mesh"]]["primitives"]:
            at = pr["attributes"]; c = A[at["POSITION"]]["count"]; i, w = top4(Wr[off:off + c]); off += c; assert not [k for k in at if k[-2:] in ("_1", "_2") and k[0] in "JW"]
            for key, val, ty in (("JOINTS_0", i, 5121), ("WEIGHTS_0", w, 5126)): ac = A[at[key]]; assert ac["componentType"] == ty and ac.get("byteOffset", 0) == 0 and len(V[ac["bufferView"]]) == val.nbytes; V[ac["bufferView"]] = bytearray(val.tobytes()); ac.pop("min", None); ac.pop("max", None)
    assert off == len(inv)
    if "TP" in skin:   # one more small mesh on the same joints
        TP, TT, TW, TU = skin["TP"], skin["TT"], skin["TW"], skin["TUV"]; fn = np.cross(TP[TT[:, 1]] - TP[TT[:, 0]], TP[TT[:, 2]] - TP[TT[:, 0]]); vn = np.zeros_like(TP); [np.add.at(vn, TT[:, k], fn) for k in range(3)]; key = np.c_[TT.reshape(-1), np.round(TU.reshape(-1, 2) * 1e5)]; _, f, iv = np.unique(key, axis=0, return_index=True, return_inverse=True); vi = TT.reshape(-1)[f]; Si = np.linalg.inv(S[0]); p = (np.c_[TP[vi], np.ones(len(vi))] @ Si.T)[:, :3].astype("<f4"); nn = vn[vi] @ Si[:3, :3].T; nn = (nn / np.linalg.norm(nn, axis=1, keepdims=True)).astype("<f4"); i, w = top4(TW[vi]); at = {}
        def put(arr, ty, ct, tg, **k): V.append(bytearray(arr.tobytes())); J["bufferViews"].append(dict(buffer=0, target=tg)); A.append(dict(bufferView=len(V) - 1, componentType=ct, count=len(arr), type=ty, **k)); return len(A) - 1
        at = dict(POSITION=put(p, "VEC3", 5126, 34962, min=p.min(0).tolist(), max=p.max(0).tolist()), NORMAL=put(nn, "VEC3", 5126, 34962), TEXCOORD_0=put(TU.reshape(-1, 2)[f].astype("<f4"), "VEC2", 5126, 34962), JOINTS_0=put(i, "VEC4", 5121, 34962), WEIGHTS_0=put(w, "VEC4", 5126, 34962)); ix = put(iv.reshape(-1).astype("<u2"), "SCALAR", 5123, 34963)
        J["meshes"].append(dict(name=extra, primitives=[dict(attributes=at, indices=ix)])); N.append(dict(name=extra, mesh=len(J["meshes"]) - 1, skin=0)); first = next(k for k, x in enumerate(N) if "mesh" in x); hold = next((x for x in N if first in x.get("children", [])), None); (hold["children"] if hold else J["scenes"][0]["nodes"]).append(len(N) - 1)
    o, body = 0, b""
    for v, q in zip(J["bufferViews"], V): q += b"\0" * (-len(q) % 4); v["byteOffset"] = o; o += len(q)
    for v, a in zip(J["bufferViews"], V): v["byteLength"] = len(a)
    body = b"".join(bytes(q) for q in V); J["buffers"] = [dict(byteLength=len(body))]; js = json.dumps(J, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4); open(out, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(body)) + struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(body), b"BIN\0") + body)
def check(live, skin, out, extra=None):
    a, c = load_skin(live), load_skin(out); m = c["chunk"] != extra; n = m.sum(); k = len(a["names"]); t = c["T"][: len(a["T"])]
    r = dict(points=n == len(a["P"]) and float(np.abs(c["P"][m] - a["P"]).max()), triangles=bool((t == a["T"]).all()), uvs=bool((c["UV"][m] == a["UV"]).all()), old_joints=float(np.abs(c["rest"][:k] - a["rest"]).max()), new_joints=float(np.abs(c["rest"][k:] - skin["rest"][k:]).max()), weights=float(np.abs(c["W"][m] - skin["W"][skin["inv"]]).max()), sum=float(np.abs(c["W"].sum(1) - 1).max()), most=int((c["W"] > 0).sum(1).max()))
    ok = r["points"] is not False and r["points"] < 1e-4 and r["triangles"] and r["uvs"] and r["old_joints"] < 1e-9 and r["new_joints"] < 1e-5 and r["weights"] < 1e-4 and r["sum"] < 1e-5 and r["most"] <= 4 and c["names"] == [str(x) for x in skin["names"]] and c["parent"] == list(skin["parent"])
    ch, ct = np.unique(c["chunk"][c["T"][:, 0]], return_counts=True); print(out.split("/")[-1], "joints", k, "->", len(c["names"]), "| triangles", len(c["T"]), "largest piece", ct.max(), "|", {a: (round(b, 8) if isinstance(b, float) else b) for a, b in r.items()}, "|", len(open(out, "rb").read()), "bytes sha256", hashlib.sha256(open(out, "rb").read()).hexdigest()); assert ok, "FILE DIFFERS"; print("FILE OK")
if __name__ == "__main__":
    a = sys.argv; s = dict(np.load(a[2], allow_pickle=True)); ex = a[4] if len(a) > 4 else None; write(a[1], s, a[3], ex); check(a[1], s, a[3], ex)

"""Anselm's new body for a test on this PC only, nothing uploaded: python local_copy.py BODY.npz OLD.rbxmx OUTDIR [POLEARM.glb [FACE_PICTURES [BODY_PICTURE.png]]] -> OUTDIR/mesh/*.mesh (and the pictures) and OUTDIR/<name of OLD.rbxmx> with _V1, the model named the same.
The template is the old one with its pictures; every piece links to a local file (rbxasset://asuras/anselm/...), which install() puts beside Studio's own content, as tools do with the effect pictures."""
import copy, io, json, os, shutil, struct, sys, uuid
import xml.etree.ElementTree as ET
from pathlib import Path
import numpy as np
from PIL import Image
sys.path[:0] = [str(Path(__file__).resolve().parent), "C:/Users/disha/AsurasPath/work/boss_rigs/lib"]
from write import pieces
from lab import load_skin
from skeleton import UP
TURN = np.diag([-1.0, 1.0, -1.0, 1.0])      # the importer turned the model to face the other way
BONES = 26                                  # most joints one stretch of triangles may use
LINK = "rbxasset://asuras/anselm/"
HAIR = (.650, .629, .624)                   # laid over the old hair at his back, whose picture is nearly white: the silver-grey of the new head
BLADE = dict(BladeTip=(-.4020, -2.1791, -3.5794), BladeBase=(.2167, -1.5858, -1.4194))      # on the straight glaive, model units: its foremost steel, and the collar 2.0 behind it as before


def stretches(T, use):
    """triangles in groups that need at most BONES joints each"""
    out, now, have = [], [], set()
    for t in T[np.lexsort((use[T[:, 0]].argmax(1), use[T].any(1).argmax(1)))]:
        need = have | set(np.flatnonzero(use[t].any(0)))
        if len(need) > BONES: out.append((np.array(now), sorted(have))); now, need = [], set(np.flatnonzero(use[t].any(0)))
        now.append(t); have = need
    return out + [(np.array(now), sorted(have))]


def mesh(P, N, UV, T, W, names, rest):
    """version 4.01: points, four joints a point, triangles, joints, stretches. Points already in the piece's own space, rest = the joints in it"""
    order = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, order, 1); w = w / w.sum(1, keepdims=True); q = np.floor(w * 255).astype(int); q[:, 0] += 255 - q.sum(1)
    use = np.zeros(W.shape, bool); np.put_along_axis(use, order, q > 0, 1); keep = [0] + [k for k in np.flatnonzero(use.any(0)) if k]; at = {k: i for i, k in enumerate(keep)}
    V, S, F, subs = [], [], [], []; nv = nf = 0
    for tri, js in stretches(T, use):
        ids, inv = np.unique(tri, return_inverse=True); slot = np.zeros(W.shape[1], int); slot[js] = np.arange(len(js)); V.append(ids); S.append(np.c_[np.where(q[ids] > 0, slot[order[ids]], 0), q[ids]]); F.append(inv.reshape(-1, 3) + nv)
        subs.append(struct.pack("<5I26H", nf, len(tri), nv, len(ids), len(js), *([at[j] for j in js] + [65535] * (BONES - len(js))))); nv += len(ids); nf += len(tri)
    ids = np.concatenate(V); v = np.zeros(nv, [("f", "<f4", 8), ("t", "i1", 4), ("c", "u1", 4)]); v["f"] = np.c_[P[ids], N[ids], UV[ids]]; v["t"] = (0, 0, -127, 127); v["c"] = 255
    text = b""; bones = b""
    for k in keep:
        mine = np.flatnonzero(use[:, k]); far = float(np.linalg.norm(P[mine] - rest[k][:3, 3], axis=1).max()) if len(mine) else 0.0; up = 65535 if k == 0 else 0
        bones += struct.pack("<IHHf12f", len(text), up, up, far, *rest[k][:3, :3].ravel(), *rest[k][:3, 3]); text += names[k].encode() + b"\0"
    head = struct.pack("<HHIIHHIHBB", 24, 0, nv, nf, 2, len(keep), len(text), len(subs), 1, 0)
    return b"version 4.01\n" + head + v.tobytes() + np.concatenate(S).astype("u1").tobytes() + np.concatenate(F).astype("<u4").tobytes() + struct.pack("<2I", 0, nf) + bones + text + b"".join(subs), ids


def read(b):
    """the file back: points and, for a pose of the joints, where they go (only to check what mesh() wrote)"""
    assert b[:13] == b"version 4.01\n"; _, _, nv, nf, nl, nb, nt, ns, _, _ = struct.unpack_from("<HHIIHHIHBB", b, 13); o = 37; v = np.frombuffer(b, [("f", "<f4", 8), ("t", "i1", 4), ("c", "u1", 4)], nv, o); o += 40 * nv; s = np.frombuffer(b, "u1", 8 * nv, o).reshape(-1, 8); o += 8 * nv
    f = np.frombuffer(b, "<u4", 3 * nf, o).reshape(-1, 3); o += 12 * nf + 4 * nl; B = [struct.unpack_from("<IHHf12f", b, o + 60 * i) for i in range(nb)]; o += 60 * nb; text = b[o:o + nt]; o += nt; assert o + 72 * ns == len(b); names = [text[x[0]:text.index(b"\0", x[0])].decode() for x in B]
    j = np.zeros((nv, 4), int)
    for i in range(ns): a, n, p, m, k, *ix = struct.unpack_from("<5I26H", b, o + 72 * i); assert k <= BONES and f[a:a + n].min() >= p and f[a:a + n].max() < p + m; j[p:p + m] = np.array(ix)[s[p:p + m, :4]]
    return v["f"], f, j, s[:, 4:] / 255, names, B


def still(P, N, UV, T):
    """version 2.00: a piece without joints"""
    v = np.zeros(len(P), [("f", "<f4", 8), ("t", "i1", 4), ("c", "u1", 4)]); v["f"] = np.c_[P, N, UV]; v["t"] = (0, 0, -127, 127); v["c"] = 255; return b"version 2.00\n" + struct.pack("<HBBII", 12, 40, 12, len(P), len(T)) + v.tobytes() + T.astype("<u4").tobytes()


def polearm(glb, parts, out):
    """the polearm's three pieces and its own pictures out of a model file, in the old one's place"""
    b = open(glb, "rb").read(); n = struct.unpack_from("<I", b, 12)[0]; J = json.loads(b[20:20 + n]); view = lambda i: (lambda v: b[28 + n + v.get("byteOffset", 0):][:v["byteLength"]])(J["bufferViews"][i])
    def read_(i): a = J["accessors"][i]; assert not a.get("byteOffset") and "byteStride" not in J["bufferViews"][a["bufferView"]]; k = {"VEC3": 3, "VEC2": 2, "SCALAR": 1}[a["type"]]; return np.frombuffer(view(a["bufferView"]), {5126: "<f4", 5125: "<u4", 5123: "<u2"}[a["componentType"]]).reshape(-1, k)
    pic = {i["name"]: Image.open(io.BytesIO(view(i["bufferView"]))).convert("RGB") for i in J["images"]}; mr = pic["texture_metallic-texture_roughness"].split()
    for kind, im in dict(ColorMap=pic["texture_diffuse"], NormalMap=pic["texture_normal"], RoughnessMap=mr[1], MetalnessMap=mr[2]).items(): im.save("%s/mesh/Polearm_%s.png" % (out, kind))
    for node in J["nodes"]:
        q = J["meshes"][node["mesh"]]["primitives"][0]; P, N, UV = (read_(q["attributes"][k]) for k in ("POSITION", "NORMAL", "TEXCOORD_0")); T = read_(q["indices"]).reshape(-1, 3); name = node["name"]; item = parts[name]; assert len(T) < 20000
        P, N = P @ TURN[:3, :3], N @ TURN[:3, :3]; mid = (P.min(0) + P.max(0)) / 2; open("%s/mesh/%s.mesh" % (out, name), "wb").write(still(P - mid, N, UV, T)); was = frame(prop(item, "CFrame")); now = TURN.copy(); now[:3, 3] = TURN[:3, :3] @ mid
        put_frame(prop(item, "CFrame"), now); size = np.ptp(P, 0); put(prop(item, "size"), size); put(prop(item, "InitialSize"), size); prop(item, "VertexCount").text = str(len(P)); url(prop(item, "MeshId"), LINK + name + ".mesh")
        for i in item.findall("Item"):
            if i.get("class") == "Attachment":
                at = was @ frame(prop(i, "CFrame")); at[:3, 3] = BLADE.get(prop(i, "Name").text, at[:3, 3]); put_frame(prop(i, "CFrame"), np.linalg.inv(now) @ at)
            if i.get("class") == "SurfaceAppearance":
                for kind in ("ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap"): url(prop(i, kind), LINK + "Polearm_" + kind + ".png")


def prop(item, name): return next(x for x in item.find("Properties") if x.get("name") == name)
def numbers(x): return [float(c.text) for c in x]
def put(x, values):
    for c, v in zip(x, values): c.text = "%.9g" % v
def url(x, text): name = x.get("name"); x.clear(); x.set("name", name); ET.SubElement(x, "url").text = text
def frame(x): v = numbers(x); m = np.eye(4); m[:3, 3] = v[:3]; m[:3, :3] = np.reshape(v[3:], (3, 3)); return m
def put_frame(x, m): put(x, [*m[:3, 3], *m[:3, :3].ravel()])


if __name__ == "__main__":
    body, old, out = sys.argv[1:4]; b = np.load(body); os.makedirs(out + "/mesh", exist_ok=True); names = [str(x) for x in b["names"]]; order = [str(x) for x in b["order"]]; rest = list(load_skin(UP % "A")["rest"])
    for n, at in zip(order, b["places"]): m = np.eye(4); m[:3, 3] = at; rest.append(m); names.append(n if n.startswith("Bead") else "Sk_" + n)
    
    for i, f in zip([i for i, n in enumerate(names) if n.startswith("Bead")], b["beads"], strict=True): rest[i] = f
    body_picture = sys.argv[6] if len(sys.argv) > 6 else None
    if body_picture: [shutil.copy(body_picture.replace("ColorMap", kind), "%s/mesh/Body_%s.png" % (out, kind)) for kind in ("ColorMap", "NormalMap")]      # its relief lies beside it under the same name
    rest = TURN @ np.array(rest) @ TURN; tree = ET.parse(old); model = tree.getroot().find("Item"); parts = {prop(i, "Name").text: i for i in model if i.get("class") == "MeshPart"}; A = pieces(b); used = set(); total = 0
    def fresh(item):   # a copied piece needs its own marks
        ids = {i.get("referent"): "RBX" + uuid.uuid4().hex for i in item.iter("Item")}
        for i in item.iter("Item"):
            i.set("referent", ids[i.get("referent")]); prop(i, "UniqueId").text = "0" + uuid.uuid4().hex[1:]
            for x in i.find("Properties"): x.text = ids.get(x.text, x.text) if x.tag == "Ref" else x.text
        return item
    for name, (P, N, UV, T, W) in A.items():
        base = name.split("_x")[0].replace("Necklace", "Beads"); own_picture = base.startswith("Shen1_Face"); base = "Shen1_Head" if own_picture else base; assert base in parts, "no old piece for " + name; item = parts[base] if base not in used else fresh(copy.deepcopy(parts[base]))
        if base in used: model.append(item)
        P, N = P @ TURN[:3, :3], N @ TURN[:3, :3]; mid = (P.min(0) + P.max(0)) / 2; own = np.eye(4); own[:3, 3] = -mid; raw, ids = mesh(P - mid, N, UV, T, W, names, own @ rest); open("%s/mesh/%s.mesh" % (out, name), "wb").write(raw); total += len(raw)
        f, F, j, w, bn, B = read(raw); assert np.abs(f[:, :3] - (P - mid)[ids]).max() < 1e-5 and len(F) == len(T)      # what was written is the body, and a pose moves it as the four joints say
        pose = np.array([np.eye(4)] * len(names)); rng = np.random.default_rng(1); pose[:, :3, 3] = rng.normal(0, 1, (len(names), 3)); four = np.sort(W, 1)[:, :-4]; assert four.max(initial=0) < 1e-6
        a = np.einsum("ij,ijk->ik", w, pose[[names.index(n) for n in bn]][j][:, :, :3, 3]); assert np.abs(a - (W @ pose[:, :3, 3])[ids] / W[ids].sum(1, keepdims=True)).max() < .05
        was = frame(prop(item, "CFrame")); now = TURN.copy(); now[:3, 3] = TURN[:3, :3] @ mid; put_frame(prop(item, "CFrame"), now); size = np.ptp(P, 0); put(prop(item, "size"), size); put(prop(item, "InitialSize"), size); prop(item, "VertexCount").text = str(len(ids)); prop(item, "Name").text = name
        url(prop(item, "MeshId"), LINK + name + ".mesh")
        for i in item.findall("Item"):
            if i.get("class") == "Motor6D": put_frame(prop(i, "C0"), TURN @ now); prop(i, "Name").text = name + "Motor6D"
            if i.get("class") == "Attachment": x = prop(i, "CFrame"); put_frame(x, np.linalg.inv(now) @ was @ frame(x))
            if i.get("class") == "SurfaceAppearance" and base.startswith("Shen1_HairBack"): put(prop(i, "Color"), HAIR)
            if i.get("class") == "SurfaceAppearance" and body_picture and not own_picture: [url(prop(i, kind), LINK + "Body_%s.png" % kind) for kind in ("ColorMap", "NormalMap")]
            if i.get("class") == "SurfaceAppearance" and own_picture:
                for kind in ("ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap"): url(prop(i, kind), LINK + "Face_" + kind + ".png"); shutil.copy("%s/Face_%s.png" % (sys.argv[5], kind), out + "/mesh/")
        used.add(base)
    if len(sys.argv) > 4: polearm(sys.argv[4], parts, out)
    print("polearm from", sys.argv[4] if len(sys.argv) > 4 else "the old model:", sorted(set(parts) - used))
    root = next(i for i in model.iter("Item") if i.get("class") == "Bone" and prop(i, "Name").text == "Root"); like = root.find("Item"); have = {prop(i, "Name").text for i in root.findall("Item")}
    for n, m in zip(names, rest):
        if n == "Root": continue
        if n in have: x = next(i for i in root.findall("Item") if prop(i, "Name").text == n); assert np.abs(frame(prop(x, "CFrame")) - m).max() < 1e-4, n; continue
        x = fresh(copy.deepcopy(like)); prop(x, "Name").text = n; put_frame(prop(x, "CFrame"), m); root.append(x)
    name = Path(old).stem + "_V1"; prop(model, "Name").text = name; tree.write(out + "/" + name + ".rbxmx"); print(len(A), "pieces,", len(root.findall("Item")) + 1, "joints,", len(b["order"]), "new,", total // 2 ** 20, "MB of meshes; old joints in their places; every file read back and moved like the body")

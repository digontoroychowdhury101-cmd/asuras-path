"""Is every texture filled past the edges of the pieces? An empty area that is 0 in roughness is a mirror and glitters along the
seams from a distance. python edge_pad.py MODEL.glb MAPS.json SET [--fill OUT_DIR]
MAPS.json: {"new": {suffix: {"d": colour, "n": normal, "r": roughness, "g": glow}}}, paths beside MAPS.json's parent folder.
A mesh belongs to the longest suffix found in its name. --fill gives every texel outside the pieces the nearest painted one;
texels inside, and one ring round them that a slanted edge may touch, are left exactly as they were."""
import json, os, struct, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

KIND = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}; WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def meshes(path):
    f = open(path, "rb"); f.read(12); n, _ = struct.unpack("<II", f.read(8)); j = json.loads(f.read(n)); m, _ = struct.unpack("<II", f.read(8)); b = f.read(m)
    def acc(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; o = v.get("byteOffset", 0) + a.get("byteOffset", 0); c = WIDE[a["type"]]
        t = np.dtype(KIND[a["componentType"]]); assert v.get("byteStride", t.itemsize * c) == t.itemsize * c, "interleaved"
        return np.frombuffer(b, t, a["count"] * c, o).reshape(-1, c)
    for m in j["meshes"]:
        for p in m["primitives"]: yield m["name"], acc(p["attributes"]["TEXCOORD_0"]), acc(p["indices"]).reshape(-1, 3)


def covered(tris, size):
    """Texels a piece touches: its polygons and their outlines."""
    im = Image.new("L", (size, size)); d = ImageDraw.Draw(im)
    for t in tris: d.polygon(t, fill=255, outline=255)
    return np.asarray(im) > 0


if __name__ == "__main__":
    glb, maps, which = sys.argv[1:4]; out = sys.argv[5] if len(sys.argv) > 5 else None
    sets = json.load(open(maps))["new"]; base = os.path.dirname(os.path.dirname(os.path.abspath(maps))); files = sets[which]
    own = lambda name: max((s for s in sets if s in name), key=len)
    tris = [((uv - np.floor(uv.min(0) + 1e-6))[ix]) for name, uv, ix in meshes(glb) if own(name) == which]
    masks = {}
    for k in "drng":
        if k not in files: continue
        im = Image.open(os.path.join(base, files[k])); a = np.asarray(im); size = a.shape[0]
        if size not in masks:
            M = covered([[tuple(q) for q in t] for t in (np.concatenate(tris) * size - 0.5).tolist()], size); masks[size] = (M, *nd.distance_transform_edt(~M, return_indices=True))
            print("%s set %r: %d triangles cover %.1f%% of %d" % (os.path.basename(files[k]), which, sum(map(len, tris)), M.mean() * 100, size))
        M, far, near = masks[size]; v = a.reshape(size, size, -1)[..., :3].astype(int); g = v.mean(2)
        for lo, hi in ((0, 1), (1, 3), (3, 8), (8, 9999)):
            ring = (far > lo) & (far <= hi)
            if ring.any(): print("  %s, %d to %d texels outside: mean %s, value under 12 in %.0f%%, off the nearest painted texel by %.1f" % (k, lo, hi, v[ring].mean(0).round().astype(int), (g[ring] < 12).mean() * 100, np.abs(v - v[near[0], near[1]])[ring].mean()))
        print("  %s, inside: mean %s, value under 12 in %.2f%%" % (k, v[M].mean(0).round().astype(int), (g[M] < 12).mean() * 100))
        if out:
            os.makedirs(out, exist_ok=True); new = a.copy(); hole = far > 1.5; new[hole] = a[near[0][hole], near[1][hole]]
            assert (new[~hole] == a[~hole]).all(); Image.fromarray(new, im.mode).save(os.path.join(out, os.path.basename(files[k])), optimize=True)

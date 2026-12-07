"""Build a one-file HTML review page for one GLB, or two GLBs side by side.

The creator opens the page in a browser (or as a private Claude artifact) and
orbits, zooms and spins the model without Blender or Studio. Two models share
one camera, for matched before/after proofs (boss decimation, LODs, rebuilds).
Beside the view it prints the numbers we check: triangles per mesh against the
18-20k sub-mesh rule, texture sizes against 2048, materials, clips, size.

Usage:
  python tools/review/make_review_page.py MODEL.glb [OTHER.glb]
      [--labels "Before" "After"] [--title "Guardian lion"] [--out work/review/x.html]
      [--separate]

Default output embeds the GLBs as base64, so the page is a single file.
--separate writes the GLBs beside index.html in a folder instead and fetches
them; use it when the embedded page would pass 32 MiB (an artifact file's cap).
three.js r170 (MIT) loads from cdn.jsdelivr.net, which artifacts allow.
"""
from __future__ import annotations

import argparse
import base64
import json
import shutil
import struct
import sys
from pathlib import Path

SUBMESH_WARN = 18000
SUBMESH_MAX = 20000
TEXTURE_TARGET = 2048
ARTIFACT_FILE_CAP = 32 * 1024 * 1024
TEMPLATE = Path(__file__).with_name("review_page_template.html")


def read_glb(path: Path) -> tuple[dict, bytes]:
    data = path.read_bytes()
    magic, version, _length = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF" or version != 2:
        raise ValueError(f"{path} is not a glTF 2.0 binary")
    offset, gltf, binary = 12, None, b""
    while offset < len(data):
        chunk_len, chunk_type = struct.unpack_from("<I4s", data, offset)
        body = data[offset + 8: offset + 8 + chunk_len]
        if chunk_type == b"JSON":
            gltf = json.loads(body.decode("utf-8"))
        elif chunk_type == b"BIN\x00":
            binary = body
        offset += 8 + chunk_len
    if gltf is None:
        raise ValueError(f"{path} has no JSON chunk")
    return gltf, binary


def image_size(blob: bytes) -> tuple[int, int] | None:
    if blob[:8] == b"\x89PNG\r\n\x1a\n":
        return struct.unpack(">II", blob[16:24])
    if blob[:2] == b"\xff\xd8":
        i = 2
        while i + 9 < len(blob):
            if blob[i] != 0xFF:
                i += 1
                continue
            marker = blob[i + 1]
            if marker in (0xC0, 0xC1, 0xC2):
                h, w = struct.unpack(">HH", blob[i + 5: i + 9])
                return w, h
            seg = struct.unpack(">H", blob[i + 2: i + 4])[0]
            i += 2 + seg
    if blob[:4] == b"RIFF" and blob[8:12] == b"WEBP" and blob[12:16] == b"VP8 ":
        w, h = struct.unpack("<HH", blob[26:30])
        return w & 0x3FFF, h & 0x3FFF
    return None


def primitive_tris(gltf: dict, prim: dict) -> int:
    mode = prim.get("mode", 4)
    accessors = gltf.get("accessors", [])
    if "indices" in prim:
        count = accessors[prim["indices"]]["count"]
    else:
        count = accessors[prim["attributes"]["POSITION"]]["count"]
    if mode == 4:
        return count // 3
    if mode in (5, 6):
        return max(count - 2, 0)
    return 0


def glb_stats(path: Path) -> dict:
    gltf, binary = read_glb(path)
    meshes = gltf.get("meshes", [])
    mesh_tris = [sum(primitive_tris(gltf, p) for p in m.get("primitives", [])) for m in meshes]

    uses: dict[int, int] = {}
    nodes = gltf.get("nodes", [])
    scenes = gltf.get("scenes", [])
    roots = scenes[gltf.get("scene", 0)]["nodes"] if scenes else list(range(len(nodes)))
    stack = list(roots)
    while stack:
        n = nodes[stack.pop()]
        if "mesh" in n:
            uses[n["mesh"]] = uses.get(n["mesh"], 0) + 1
        stack.extend(n.get("children", []))

    mesh_rows = []
    for i, m in enumerate(meshes):
        tris = mesh_tris[i]
        state = "over" if tris > SUBMESH_MAX else "near" if tris > SUBMESH_WARN else "ok"
        mesh_rows.append({"name": m.get("name") or f"mesh {i}", "tris": tris,
                          "uses": uses.get(i, 0), "state": state})
    mesh_rows.sort(key=lambda r: -r["tris"])

    views = gltf.get("bufferViews", [])
    textures = []
    for i, img in enumerate(gltf.get("images", [])):
        size = None
        if "bufferView" in img:
            v = views[img["bufferView"]]
            start = v.get("byteOffset", 0)
            size = image_size(binary[start: start + v["byteLength"]])
        w, h = size if size else (0, 0)
        state = "ok" if max(w, h) == TEXTURE_TARGET else "off" if size else "unknown"
        textures.append({"name": img.get("name") or f"image {i}", "w": w, "h": h,
                         "mime": img.get("mimeType", ""), "state": state})

    return {
        "file": path.name,
        "bytes": path.stat().st_size,
        "tris": sum(mesh_tris[i] * n for i, n in uses.items()),
        "meshes": mesh_rows,
        "materials": len(gltf.get("materials", [])),
        "textures": textures,
        "clips": [a.get("name") or f"clip {i}" for i, a in enumerate(gltf.get("animations", []))],
        "skins": len(gltf.get("skins", [])),
    }


def build(models: list[Path], labels: list[str], title: str, out: Path, separate: bool) -> Path:
    entries = []
    for path, label in zip(models, labels):
        stats = glb_stats(path)
        entry = {"label": label, "stats": stats}
        if separate:
            entry["url"] = f"{label.lower().replace(' ', '_') or 'model'}_{path.name}"
        else:
            entry["b64"] = base64.b64encode(path.read_bytes()).decode("ascii")
        entries.append(entry)

    payload = json.dumps({"title": title, "models": entries,
                          "rules": {"warn": SUBMESH_WARN, "max": SUBMESH_MAX, "tex": TEXTURE_TARGET}})
    payload = payload.replace("</", "<\\/")
    html = TEMPLATE.read_text(encoding="utf-8")
    html = html.replace("__TITLE__", escape(title)).replace("__DATA__", payload)

    if separate:
        folder = out if out.suffix == "" else out.with_suffix("")
        folder.mkdir(parents=True, exist_ok=True)
        for path, entry in zip(models, entries):
            shutil.copyfile(path, folder / entry["url"])
        page = folder / "index.html"
    else:
        out.parent.mkdir(parents=True, exist_ok=True)
        page = out
    page.write_text(html, encoding="utf-8")

    size = page.stat().st_size
    print(f"wrote {page} ({size / 1048576:.1f} MiB)")
    if size > ARTIFACT_FILE_CAP:
        print(f"warning: over the 32 MiB artifact file cap; rerun with --separate", file=sys.stderr)
    for e in entries:
        s = e["stats"]
        over = [m for m in s["meshes"] if m["state"] == "over"]
        print(f"  {e['label']}: {s['tris']:,} tris in {len(s['meshes'])} meshes, "
              f"{len(s['textures'])} textures, {len(s['clips'])} clips"
              + (f", {len(over)} meshes over {SUBMESH_MAX:,}" if over else ""))
    return page


def escape(text: str) -> str:
    return (text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
            .replace('"', "&quot;").replace("'", "&#39;"))


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("models", nargs="+", type=Path, help="one or two .glb files")
    ap.add_argument("--labels", nargs="+", help="a label per model")
    ap.add_argument("--title", help="page title (default: first file name)")
    ap.add_argument("--out", type=Path, help="output .html (default work/review/<name>.html)")
    ap.add_argument("--separate", action="store_true", help="write GLBs beside index.html")
    args = ap.parse_args()

    if len(args.models) > 2:
        ap.error("give one or two models")
    for m in args.models:
        if not m.is_file():
            ap.error(f"no such file: {m}")
    labels = args.labels or (["Before", "After"] if len(args.models) == 2 else ["Model"])
    if len(labels) != len(args.models):
        ap.error("give one label per model")
    title = args.title or args.models[0].stem
    out = args.out or Path("work/review") / f"{args.models[0].stem}.html"
    build(args.models, labels, title, out, args.separate)
    return 0


if __name__ == "__main__":
    sys.exit(main())

"""Write a guard weapon's assets/models/<Asset>.rbxmx from its Studio readback (M1-07).

python tools/blender/guards/write_weapon_rbxmx.py <readback.json> <PickStaff|TollPole> [<manifest dir>, default assets/source/guards]

The readback is what Studio reports for the uploaded GLB loaded with InsertService:LoadAsset: each MeshPart's CFrame
and size in the loaded model's pivot space, MeshId and SurfaceAppearance maps. The weapon's own manifest
(assets/source/guards/<which>/manifest.json) holds the GLB bounds and the grip and tip, in stock-part-centre space.
The loaded model's box is matched to those bounds (as loaded, or turned 180 degrees about Y if the importer flipped it)
to find where the stock part's centre is; the written model's pivot sits there (WeaponModels.dress lays the pivot on
the stock part), and Grip and Tip attachments go on the first part.
"""
import json
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[3]
FLIPS = {"as loaded": np.diag([1.0, 1, 1]), "turned 180 about Y": np.diag([-1.0, 1, -1])}


def corners(part):
    R, p, h = np.array(part["r"], float).reshape(3, 3), np.array(part["p"], float), np.array(part["size"], float) / 2
    return [p + R @ (h * np.array(s)) for s in np.array(np.meshgrid([-1, 1], [-1, 1], [-1, 1])).T.reshape(-1, 3)]


def num(v):
    return ("%.6f" % v).rstrip("0").rstrip(".") if abs(v) > 1e-9 else "0"


def cframe(tag, name, p, R):
    rows = "".join("<R%d%d>%s</R%d%d>" % (i, j, num(R[i][j]), i, j) for i in range(3) for j in range(3))
    head = "<%s>" % tag if name is None else '<%s name="%s">' % (tag, name)
    return '%s<X>%s</X><Y>%s</Y><Z>%s</Z>%s</%s>' % (head, num(p[0]), num(p[1]), num(p[2]), rows, tag)


def main():
    readback, which = json.loads(Path(sys.argv[1]).read_text()), sys.argv[2]
    base = ROOT / (sys.argv[3] if len(sys.argv) > 3 else "assets/source/guards")  # signature weapons live in assets/source/signature
    manifest = json.loads((base / which / "manifest.json").read_text())
    pts = np.array([c for part in readback["parts"] for c in corners(part)])
    lo, hi = pts.min(0), pts.max(0)
    want_lo, want_hi = np.array(manifest["gltf_bounds"][0]), np.array(manifest["gltf_bounds"][1])
    best = None
    for label, F in FLIPS.items():
        a, b = F @ want_lo, F @ want_hi
        wlo, whi = np.minimum(a, b), np.maximum(a, b)
        # The importer keeps the GLB origin as the pivot, so compare boxes in place: a free shift lets a flipped box pass.
        origin = ((lo - wlo) + (hi - whi)) / 2  # the stock part's centre in the loaded model's space (about zero)
        miss = float(max(np.abs(lo - wlo - origin).max(), np.abs(hi - whi - origin).max(), np.abs(origin).max()))
        if best is None or miss < best[0]:
            best = (miss, label, F, origin)
    miss, label, F, origin = best
    assert miss < 0.05, ("the loaded box does not match the GLB bounds", miss, lo, hi, want_lo, want_hi)
    print("importer orientation:", label, "box mismatch %.3f" % miss, "stock centre", origin.round(3).tolist())
    out = ['<roblox version="4">', '  <Item class="Model" referent="RBX_%s">' % which, "    <Properties>",
           '      <string name="Name">%s</string>' % manifest["asset"],
           '      <int64 name="SourceAssetId">%s</int64>' % readback["assetId"],
           '      <OptionalCoordinateFrame name="WorldPivotData">%s</OptionalCoordinateFrame>' % cframe("CFrame", None, [0, 0, 0], np.eye(3)),
           "    </Properties>"]
    for k, part in enumerate(readback["parts"]):
        R = F.T @ np.array(part["r"], float).reshape(3, 3)  # into the pivot frame: stock centre, reach -Z
        p = F.T @ (np.array(part["p"], float) - origin)
        ref = "RBX_%s_%s" % (which, part["name"])
        out += ['    <Item class="MeshPart" referent="%s">' % ref, "      <Properties>",
                '        <string name="Name">%s</string>' % part["name"],
                '        <bool name="Anchored">true</bool>', '        <bool name="Massless">true</bool>',
                '        <bool name="CanCollide">false</bool>', '        <bool name="CanQuery">false</bool>',
                '        <bool name="CanTouch">false</bool>', "        " + cframe("CoordinateFrame", "CFrame", p, R),
                '        <Color3uint8 name="Color3uint8">4294967295</Color3uint8>',
                '        <Vector3 name="InitialSize"><X>%s</X><Y>%s</Y><Z>%s</Z></Vector3>' % tuple(num(v) for v in part["initialSize"]),
                '        <Vector3 name="size"><X>%s</X><Y>%s</Y><Z>%s</Z></Vector3>' % tuple(num(v) for v in part["size"]),
                '        <Content name="MeshId"><url>%s</url></Content>' % part["meshId"],
                '        <token name="RenderFidelity">0</token>', '        <token name="CollisionFidelity">2</token>', "      </Properties>"]
        maps = part.get("maps") or {}
        if maps:
            out += ['      <Item class="SurfaceAppearance" referent="%s_PBR">' % ref, "        <Properties>",
                    '          <string name="Name">SurfaceAppearance</string>']
            out += ['          <Content name="%sMapContent"><uri>%s</uri></Content>' % (key, maps[key])
                    for key in ("Color", "Normal", "Metalness", "Roughness") if maps.get(key)]
            out += ["        </Properties>", "      </Item>"]
        if k == 0:  # Grip and Tip on the first part, in its space
            for name, at in (("Grip", manifest["grip_gltf"]), ("Tip", manifest["tip_gltf"])):
                local = R.T @ (np.array(at, float) - p)
                out += ['      <Item class="Attachment" referent="%s_%s"><Properties><string name="Name">%s</string>' % (ref, name, name),
                        "        " + cframe("CoordinateFrame", "CFrame", local, np.eye(3)), "      </Properties></Item>"]
        out.append("    </Item>")
    out += ["  </Item>", "</roblox>", ""]
    path = ROOT / "assets/models" / (manifest["asset"] + ".rbxmx")
    path.write_text("\n".join(out), encoding="utf-8")
    print("wrote", path.relative_to(ROOT), len(readback["parts"]), "parts")


if __name__ == "__main__":
    main()

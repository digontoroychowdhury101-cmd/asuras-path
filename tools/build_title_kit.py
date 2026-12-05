#!/usr/bin/env python3
"""Write assets/models/AsuraTitleKit.rbxmx from the uploaded ids in assets/TITLE_KIT_UPLOADED.json.

The kit is a Folder of MeshParts mapped to ReplicatedFirst.AsurasTitle.TitleKit, so the loading screen
has them before anything else replicates. Each MeshPart's CFrame is its place in its frame: the field
pieces in the title origin's, the torii about its own ground centre, the relics about their ground entry.
A piece with a "knot" gets a RibbonKnot Attachment at that point (stored part-relative, so its
WorldPosition lands on the knot wherever the part is placed). src/loading/TitleScene.luau clones them into
place and sets material and colour itself. Rerun after a re-upload.
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = json.loads((ROOT / "assets/TITLE_KIT_UPLOADED.json").read_text())
_ref = 0


def ref():
    global _ref
    _ref += 1
    return f"TK{_ref}"


def vec(name, v):
    return f'<Vector3 name="{name}"><X>{v[0]}</X><Y>{v[1]}</Y><Z>{v[2]}</Z></Vector3>'


def frame(name, p):
    return (f'<CoordinateFrame name="{name}"><X>{p[0]}</X><Y>{p[1]}</Y><Z>{p[2]}</Z><R00>1</R00><R01>0</R01><R02>0</R02>'
            f'<R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>')


def content(name, asset):
    return f'<Content name="{name}"><uri>rbxassetid://{asset}</uri></Content>'


def piece(name, d):
    surface = ""
    if "color" in d:
        metal = content("MetalnessMapContent", d["metalness"]) if "metalness" in d else ""
        surface = (f'<Item class="SurfaceAppearance" referent="{ref()}"><Properties><string name="Name">SurfaceAppearance</string>'
                   f'<token name="AlphaMode">0</token>{content("ColorMapContent", d["color"])}'
                   f'{content("NormalMapContent", d["normal"])}{content("RoughnessMapContent", d["roughness"])}{metal}'
                   f'</Properties></Item>')
    knot = ""
    if "knot" in d:
        # Attachment CFrames are relative to the part, whose CFrame sits at the bounding-box centre,
        # so the knot (given in the piece's ground-entry frame) is offset by that centre.
        local = [round(k - c, 4) for k, c in zip(d["knot"], d["centre"])]
        knot = (f'<Item class="Attachment" referent="{ref()}"><Properties><string name="Name">RibbonKnot</string>'
                f'{frame("CFrame", local)}</Properties></Item>')
    return f'''<Item class="MeshPart" referent="{ref()}"><Properties><string name="Name">{name}</string>
<bool name="Anchored">true</bool><bool name="CanCollide">false</bool><bool name="CanQuery">false</bool><bool name="CanTouch">false</bool>
{frame("CFrame", d["centre"])}
{vec("InitialSize", d["size"])}{vec("size", d["size"])}
{content("MeshContent", d["mesh"])}
<token name="CollisionFidelity">2</token><token name="RenderFidelity">1</token>
</Properties>{surface}{knot}</Item>'''


body = "\n".join(piece(n, d) for n, d in sorted(DATA["pieces"].items()))
xml = f'''<roblox version="4"><Item class="Folder" referent="{ref()}"><Properties><string name="Name">{DATA["library"]}</string></Properties>
{body}
</Item></roblox>
'''
(ROOT / "assets/models/AsuraTitleKit.rbxmx").write_text(xml)
print("wrote", len(DATA["pieces"]), "pieces")

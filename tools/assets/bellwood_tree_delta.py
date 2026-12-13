"""Compare a Bellwood tree pack with the registered temple meshes before upload."""

import argparse
import json
from pathlib import Path
import re
import sys


KIT = "Bellwood_ColossalTemple"
DEFAULT_REGISTRY = Path(__file__).resolve().parents[2] / "src/shared/LandmarkKitRegistry.luau"
BARK_ROLES = {"Roots", "BarkTwigs"}
TREE_ROLES = BARK_ROLES | {"Crown", "CrownShoots"}
TRIANGLE_LIMIT = 18000
# v22 packs add a tier letter (R root, M mid, F far) between the role and the sector (RootsR02), and a split letter on the index (_03a_).
PART_PATTERN = rf"{KIT}__(?P<label>[A-Za-z]+?)(?P<tier>[RMF]?)(?P<sector>[0-9]{{2,3}})_[0-9]{{2,}}[a-z]*_Part[0-9]{{2,}}"
PART_NAME = re.compile(PART_PATTERN)
REGISTRY_KEY = re.compile(rf"""\[\s*(["'])(?P<name>{PART_PATTERN})\1\s*\]\s*=""")


def read_manifest(path):
    manifest = json.loads(path.read_text(encoding="utf-8-sig"))
    pieces = manifest.get("pieces") if isinstance(manifest, dict) else None
    if not isinstance(pieces, dict):
        raise ValueError("manifest must contain a pieces object")
    if KIT in pieces:
        piece = pieces[KIT]
    elif len(pieces) == 1:
        piece = next(iter(pieces.values()))
    else:
        raise ValueError(f"manifest must contain {KIT} or a single piece")

    parts = piece.get("sub_meshes") if isinstance(piece, dict) else None
    if not isinstance(parts, dict):
        raise ValueError("manifest piece must contain a sub_meshes object")
    for name, triangles in parts.items():
        if type(triangles) is not int or triangles < 0:
            raise ValueError(f"{name} must have a non-negative integer triangle count")
    return parts


def tree_delta(registry, new_parts):
    old_parts = {match["name"]: match["label"] for match in REGISTRY_KEY.finditer(registry)}
    remove = sorted(name for name, label in old_parts.items() if label in TREE_ROLES)
    add = sorted(new_parts)
    foreign, replaces = [], []
    for name in add:
        part = PART_NAME.fullmatch(name)
        if part is None or part["label"] not in TREE_ROLES:
            foreign.append(name)
        elif part["label"] in BARK_ROLES and int(part["sector"]) < 16:
            replaces.append(name)

    return {
        "remove": remove,
        "keep": len(old_parts) - len(remove),
        "add": add,
        "foreign": foreign,
        "replaces": replaces,
        "triangles": max(new_parts.values(), default=0),
    }


def print_replaces(names):
    print("Replaces = {")
    for start in range(0, len(names), 2):
        pair = ", ".join(f'"{name}"' for name in names[start:start + 2])
        print(f"\t\t\t\t\t{pair},")
    print("\t\t\t\t},")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifest", type=Path)
    parser.add_argument("--registry", type=Path, default=DEFAULT_REGISTRY)
    parser.add_argument("--out", type=Path)
    args = parser.parse_args()

    try:
        parts = read_manifest(args.manifest)
        registry = args.registry.read_text(encoding="utf-8-sig")
        delta = tree_delta(registry, parts)
        payload = json.dumps(delta, indent=2)
        if args.out is not None:
            args.out.write_text(payload + "\n", encoding="utf-8")
    except (OSError, ValueError) as error:
        parser.error(str(error))

    print(payload)
    print_replaces(delta["replaces"])
    if delta["foreign"]:
        print("Foreign parts: " + ", ".join(delta["foreign"]), file=sys.stderr)
    triangles = delta["triangles"]
    if triangles > TRIANGLE_LIMIT:
        print(f"Maximum triangles per part is {triangles}, exceeding {TRIANGLE_LIMIT}", file=sys.stderr)
    return int(bool(delta["foreign"]) or triangles > TRIANGLE_LIMIT)


if __name__ == "__main__":
    sys.exit(main())

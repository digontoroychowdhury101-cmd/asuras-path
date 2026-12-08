#!/usr/bin/env python3
"""Every module the server boot waits for is mapped in default.project.json (perf-lag, 8 Dec 2026).

Why: 613183a1 added FindService and FindSites with no default.project.json entries. Built places lacked FindService, so
Bootstrap's WaitForChild("FindService", 10) ran its full 10 s at every server start (ExpansionServices 10.03 s of a
10.55 s boot) and the lookout slate never appeared. Nothing failed: the pcall turned it into one warning.

Checks (stdlib only, comments stripped):
  1. each Services:WaitForChild("X") / Services.X in Bootstrap names a child mapped under ServerScriptService.AsurasPath.Services;
  2. in each mapped Services module, each Shared.Shared.X / Shared.Shared:WaitForChild("X") names a child mapped under
     ReplicatedStorage.AsurasPath.Shared, and each script.Parent:WaitForChild("X") / script.Parent.X a mapped sibling;
  3. every mapped $path exists on disk;
  4. every src/**/*.luau file is mapped, except the files in UNMAPPED_OK, each with its reason. A listed file must still
     exist and still be unmapped, so the list cannot go stale. Any new unmapped file fails.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BOOTSTRAP = "src/server/Bootstrap.server.luau"

# Source files that may stay unmapped. The retired builders follow C3 ruling 4 (tools/test_retired_unreachable.py keeps
# them unreachable): their source stays for reference, and none of it may reach a place.
RETIRED_WORLD = "retired: the old monastery campaign world, replaced by the open-world Overworld (C3 ruling 4)"
RETIRED_VIA = "retired: reachable only through the retired campaign builders (RG 22d)"
UNMAPPED_OK = {
    "src/server/EnvironmentService.luau": "3-line shim for the pre-move path; the mapped module is src/server/Services/EnvironmentService.luau",
    "src/server/Services/MonasteryService.luau": RETIRED_WORLD,
    "src/server/Services/CampaignWorld.luau": RETIRED_WORLD,
    "src/server/Services/CampaignTerrain.luau": RETIRED_WORLD,
    "src/server/Services/CampaignBounds.luau": RETIRED_WORLD,
    "src/server/Services/BambooDressing.luau": RETIRED_WORLD,
    "src/server/Services/PagodaDressing.luau": RETIRED_WORLD,
    "src/server/Services/CitadelDressing.luau": RETIRED_WORLD,
    "src/server/Services/MonasteryGrounds.luau": RETIRED_WORLD,
    "src/server/Services/MonasteryTerrain.luau": RETIRED_WORLD,
    "src/server/Services/MonasteryAtmosphere.luau": RETIRED_WORLD,
    "src/server/Services/MonasteryBounds.luau": RETIRED_WORLD,
    "src/server/Services/BambooEcology.luau": RETIRED_WORLD,
    "src/server/Services/BambooFoundry.luau": RETIRED_VIA,
    "src/server/Services/ColosseumDressing.luau": RETIRED_VIA,
    "src/server/Services/CryptDressing.luau": RETIRED_VIA,
    "src/server/Services/MonasteryDressing.luau": RETIRED_VIA,
    "src/server/Services/MonasteryHalls.luau": RETIRED_VIA,
    "src/server/Services/MonasteryLandmarks.luau": RETIRED_VIA,
    "src/server/Services/MonasteryPockets.luau": RETIRED_VIA,
    "src/server/Services/MonasteryRuins.luau": RETIRED_VIA,
    "src/server/Services/MonasterySecrets.luau": RETIRED_VIA,
    "src/server/Services/MonasterySurvey.luau": RETIRED_VIA,
    "src/shared/MonasteryRidgeProfile.luau": RETIRED_VIA,
}


def strip_comments(text):
    text = re.sub(r"--\[(=*)\[.*?\]\1\]", "", text, flags=re.S)
    return re.sub(r"--[^\n]*", "", text)


def names(text, base):
    """Child names read from `base` as base:WaitForChild("X") or base.X (not base.X(...) method-style calls)."""
    b = re.escape(base)
    found = set(re.findall(b + r'\s*:\s*WaitForChild\(\s*"(\w+)"', text))
    found |= set(re.findall(b + r"\.(\w+)\b(?!\s*\()", text))
    return found


def main():
    tree = json.loads((ROOT / "default.project.json").read_text(encoding="utf-8"))["tree"]
    services = tree["ServerScriptService"]["AsurasPath"]["Services"]
    shared = tree["ReplicatedStorage"]["AsurasPath"]["Shared"]
    service_names = {k for k in services if not k.startswith("$")}
    shared_names = {k for k in shared if not k.startswith("$")}
    failures, checked = [], 0

    def check(label, ok):
        nonlocal checked
        checked += 1
        if not ok:
            failures.append(label)

    boot = strip_comments((ROOT / BOOTSTRAP).read_text(encoding="utf-8"))
    boot_names = names(boot, "Services")
    check("Bootstrap waits for at least 30 services (parse sanity)", len(boot_names) >= 30)
    for name in sorted(boot_names):
        check(f"Bootstrap's Services.{name} is mapped under ServerScriptService.AsurasPath.Services", name in service_names)

    for key in sorted(service_names):
        path = services[key].get("$path") if isinstance(services[key], dict) else None
        if not isinstance(path, str) or not path.endswith(".luau"):
            continue
        text = strip_comments((ROOT / path).read_text(encoding="utf-8"))
        for name in sorted(names(text, "Shared.Shared")):
            check(f"{key} requires Shared.{name}, mapped under ReplicatedStorage.AsurasPath.Shared", name in shared_names)
        for name in sorted(names(text, "script.Parent")):
            check(f"{key} reads sibling {name}, mapped under Services", name in service_names)

    mapped_paths = []

    def walk(node, where):
        for k, v in node.items():
            if k.startswith("$") or not isinstance(v, dict):
                continue
            p = v.get("$path")
            if isinstance(p, str):
                mapped_paths.append(p.rstrip("/"))
                check(f"{where}.{k} -> {p} exists", (ROOT / p).exists())
            walk(v, f"{where}.{k}")

    walk(tree, "tree")

    mapped_files = set(mapped_paths)
    mapped_dirs = [p + "/" for p in mapped_paths if (ROOT / p).is_dir()]

    def is_mapped(rel):
        return rel in mapped_files or any(rel.startswith(d) for d in mapped_dirs)

    sources = sorted(p.relative_to(ROOT).as_posix() for p in (ROOT / "src").rglob("*.luau"))
    check("src holds at least 300 .luau files (scan sanity)", len(sources) >= 300)
    for rel in sources:
        if rel not in UNMAPPED_OK:
            check(f"{rel} is mapped in default.project.json (or listed in UNMAPPED_OK with a reason)", is_mapped(rel))
    for rel, reason in sorted(UNMAPPED_OK.items()):
        check(f"UNMAPPED_OK {rel} has a reason", bool(reason.strip()))
        check(f"UNMAPPED_OK {rel} still exists (remove it from the list)", (ROOT / rel).exists())
        check(f"UNMAPPED_OK {rel} is still unmapped (remove it from the list)", not is_mapped(rel))

    for f in failures:
        print("FAIL " + f)
    print(f"bootstrap services mapped: {checked - len(failures)} passed, {len(failures)} failed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())

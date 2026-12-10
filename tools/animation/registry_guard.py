#!/usr/bin/env python3
"""The shared boss animation folder, rebuilt from every look's ledger (Expansion M4-05).

assets/animations/general_zhao/AsuraBossAnimations.model.json becomes ServerStorage.AsuraAssets.AsuraBossAnimations;
BossAppearance.bindAnimations copies each <Look>_ Animation in it onto that boss as an AsuraBossAnimation_<name>
attribute. Seven ledgers feed it: Zhao's (export.py), the Ox's (register_bull.py), Shen's (register_shen.py) and
Sovereign Wu's (tools/animation/wu, uploaded and read back in Studio 24b, 8 Dec) and the Slumbering Titan's
(tools/animation/titan, uploaded and read back in Studio 28, 9 Dec), Skarn's, the Azure Wyrm's (tools/animation/wyrm,
uploaded and read back in Studio 29, 9 Dec) and Venerable Baize's (tools/animation/baize, uploaded and read back 10 Dec).
Zhao's exporter used to rewrite the folder from his ledger alone, which dropped every Ox and Shen entry. It now
writes through build() and refuses a folder for which problems() reports anything.

    python3 tools/animation/registry_guard.py              # check the folder against the seven ledgers
    python3 tools/animation/registry_guard.py --write      # rebuild it from them (canonical order and format)
    python3 tools/animation/registry_guard.py --self-test  # prove the guard catches a short, stale or padded folder
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FOLDER = ROOT / "assets/animations/general_zhao/AsuraBossAnimations.model.json"
# Folder order: Zhao, then the Ox, then Shen, then Wu, then the Titan, then Skarn, then Baize, each sorted by name (the order their scripts have written it in).
LEDGERS = (
    ("GeneralZhao", "assets/animations/general_zhao/published.json"),
    ("IronBull", "assets/animations/opening_cast/bull/published.json"),
    ("GrandmasterShen", "assets/animations/opening_cast/shen/published.json"),
    ("SovereignWu", "assets/animations/sovereign_wu/published.json"),
    ("SlumberingTitan", "assets/animations/slumbering_titan/published.json"),
    ("AzureWyrm", "assets/animations/azure_wyrm/published.json"),
    ("VenerableBaize", "assets/animations/venerable_baize/published.json"),
)


def ledger_ids(path):
    """name -> rbxassetid. Zhao's ledger nests its clips under "clips" with asset_id; the Ox's, Shen's and Wu's are flat with id."""
    data = json.loads((ROOT / path).read_text(encoding="utf-8"))
    records = data["clips"] if isinstance(data.get("clips"), dict) else data
    return {name: r.get("asset_id") or r.get("id") for name, r in records.items() if isinstance(r, dict)}


def ledgers(zhao_published=None):
    """look -> {name: id}. `zhao_published` is export.py's fresh {name: {asset_id, ...}} in place of Zhao's ledger file."""
    out = {}
    for look, path in LEDGERS:
        if look == "GeneralZhao" and zhao_published is not None:
            out[look] = {n: r["asset_id"] for n, r in zhao_published.items()}
        else:
            out[look] = ledger_ids(path)
    return out


def build(zhao_published=None):
    """The folder's children from every ledger."""
    children = []
    for look, ids in ledgers(zhao_published).items():
        for name in sorted(ids):
            children.append({"name": name, "className": "Animation", "properties": {"AnimationId": ids[name]}})
    return children


def problems(children, zhao_published=None):
    """Everything wrong with a folder: a ledger clip missing or bound to another id, a duplicate, a name no ledger has."""
    found = []
    expected = ledgers(zhao_published)
    bound, seen = {}, set()
    for c in children:
        name = c.get("name")
        if name in seen:
            found.append("duplicate " + str(name))
        seen.add(name)
        bound[name] = (c.get("properties") or {}).get("AnimationId")
    known = set()
    for look, ids in expected.items():
        if not ids:
            found.append(look + "'s ledger is empty")
        missing = sorted(n for n in ids if n not in bound)
        if missing:
            found.append("%s: %d published clip(s) not bound (%s)" % (look, len(missing), ", ".join(missing[:4])))
        wrong = sorted(n for n in ids if n in bound and bound[n] != ids[n])
        if wrong:
            found.append("%s: %d clip(s) bound to another id (%s)" % (look, len(wrong), ", ".join(wrong[:4])))
        known.update(ids)
    unknown = sorted(n for n in bound if n not in known)
    if unknown:
        found.append("%d name(s) in no ledger (%s)" % (len(unknown), ", ".join(map(str, unknown[:4]))))
    return found


def render(children):
    return json.dumps({"className": "Folder", "children": children}, indent=2) + "\n"


def write(children, zhao_published=None):
    found = problems(children, zhao_published)
    if found:
        raise SystemExit("AsuraBossAnimations.model.json not written: " + "; ".join(found))
    FOLDER.write_text(render(children))


def self_test():
    full = build()
    assert problems(full) == [], problems(full)
    zhao_only = [c for c in full if c["name"].startswith("GeneralZhao_")]  # what the old exporter wrote
    short = problems(zhao_only)
    assert any(p.startswith("IronBull:") for p in short) and any(p.startswith("GrandmasterShen:") for p in short), short
    assert problems(full + [full[0]]) and "duplicate" in problems(full + [full[0]])[0]
    stale = [dict(c, properties={"AnimationId": "rbxassetid://1"}) if i == 0 else c for i, c in enumerate(full)]
    assert any("another id" in p for p in problems(stale))
    padded = full + [{"name": "Nobody_P1_Idle", "className": "Animation", "properties": {"AnimationId": "rbxassetid://2"}}]
    assert any("no ledger" in p for p in problems(padded))
    # A fresh Zhao export (new id for one clip) keeps every Ox and Shen entry.
    fresh = json.loads((ROOT / LEDGERS[0][1]).read_text(encoding="utf-8"))["clips"]
    first = sorted(fresh)[0]
    fresh = dict(fresh, **{first: dict(fresh[first], asset_id="rbxassetid://3")})
    rebuilt = build(fresh)
    assert problems(rebuilt, fresh) == [] and len(rebuilt) == len(full)
    assert sum(1 for c in rebuilt if not c["name"].startswith("GeneralZhao_")) == sum(1 for c in full if not c["name"].startswith("GeneralZhao_"))
    print("registry guard self-test: PASS (short, duplicate, stale, padded and fresh-export cases)")


def main(argv):
    if argv == ["--self-test"]:
        self_test()
        return 0
    if argv == ["--write"]:
        write(build())
        print("wrote %d animations" % len(build()))
        return 0
    current = json.loads(FOLDER.read_text(encoding="utf-8"))["children"]
    found = problems(current)
    counts = ", ".join("%s %d" % (look, len(ids)) for look, ids in ledgers().items())
    canonical = FOLDER.read_text(encoding="utf-8").replace("\r\n", "\n") == render(build())
    for p in found:
        print("FAIL", p)
    print("%s: %d bound (%s); %s" % ("FAIL" if found else "OK", len(current), counts,
                                     "canonical order and format" if canonical else "content right, order or format differs from --write"))
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

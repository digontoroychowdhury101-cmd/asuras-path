"""Upload Venerable Baize's clips from the open Studio (Edit) and record the read-back ids (B4; hold the studio lane).

    python tools/animation/baize/baize_publish.py STUDIO_ID [VenerableBaize_P1_Idle ...]

Reuses tools/animation/titan/titan_publish.py (rebuild each KeyframeSequence in Studio from its .rbxmx, upload with
AssetService:CreateAssetAsync, read back with KeyframeSequenceProvider; a clip counts only when the read-back keyframe
count equals the count sent) with Baize's folder. Results merge into assets/animations/venerable_baize/published.json
as {name: {id, keyframes, length}}. Registration goes through tools/animation/registry_guard.py --write once Baize's
ledger is listed there.
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "titan"))
import titan_publish as tp  # noqa: E402

tp.BASE = tp.ROOT / "assets" / "animations" / "venerable_baize"
tp.PUBLISH = tp.PUBLISH.replace("Asura's Path Slumbering Titan boss clip", "Asura's Path Venerable Baize boss clip")
assert "Venerable Baize" in tp.PUBLISH

def pending(wanted):
    """The clips still to upload: those named (or the whole manifest) minus any already read back into published.json,
    so a rerun after a cut-off never uploads a clip twice."""
    import json
    manifest = json.loads((tp.BASE / "manifest.json").read_text())["clips"]
    out = tp.BASE / "published.json"
    done = json.loads(out.read_text()) if out.exists() else {}
    names = wanted or sorted(manifest)
    for name in names:
        if name in done:
            print("SKIP", name, "already", done[name]["id"])
    return [n for n in names if n not in done]


if __name__ == "__main__":
    todo = pending(sys.argv[2:])
    print(len(todo), "to upload")
    sys.exit(1 if todo and tp.publish(sys.argv[1], todo) else 0)

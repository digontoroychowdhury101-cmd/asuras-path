"""Luau that shows the clips still waiting for an upload in one Studio Play session (nothing is uploaded or saved).

    from tell_clips import scripts
    for name, code in scripts(): take.note(name, take.luau(code))   # Client, before the Monk rises

Each registers a temporary clip and points AsuraAnimReview_<slot> at it, which FighterAnimations reads in Studio only.
Run directly it lists the clips.
"""
import importlib.util
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _tool(folder):
    spec = importlib.util.spec_from_file_location("tell_" + folder, ROOT / "tools/animation" / folder / "studio_luau.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def _waiting(folder):
    manifest = ROOT / "assets/animations" / folder / "manifest.json"
    if not manifest.exists():
        return []  # a set held back until it may be public
    clips = json.loads(manifest.read_text(encoding="utf-8"))["clips"]
    return [name for name, clip in clips.items() if not clip.get("asset_id")]


def scripts():
    cast, jian = _tool("opening_cast"), _tool("jian")
    return ([(n, cast.script("monk", n, "register")) for n in _waiting("opening_cast/monk")]
        + [(n, jian.script(n, "register", "assets/animations/" + folder)) for folder in ("jian", "locomotion") for n in _waiting(folder)])


if __name__ == "__main__":
    for name, code in scripts():
        print("%-18s %d KB" % (name, len(code) // 1024))

"""List every boss clip whose file in the repo is not the one players get, with the joint check on both versions.

    python tools/animation/live_vs_repo.py [--json OUT] [--live-dir DIR]

"Live" is the file as it stood in the commit that gave the clip its present published id, or nothing for a clip with no
id. Upload commits carry the uploaded files with their ids. --live-dir writes those versions out for side-by-side renders.
"""
import argparse
import hashlib
import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import test_animation_rigidity as rigidity  # noqa: E402

BASE = "assets/animations/"
FOLDERS = ("general_zhao", "opening_cast/shen", "opening_cast/bull", "sovereign_wu", "azure_wyrm", "venerable_baize",
           "slumbering_titan")


def content(data):
    """The clip without Roblox's random referents, so two exports of the same motion compare equal."""
    return re.sub(rb'referent="[^"]*"', b"", data.replace(b"\r\n", b"\n"))


def git_show(rev, path):
    r = subprocess.run(["git", "show", f"{rev}:{path}"], cwd=ROOT, capture_output=True)
    return r.stdout if r.returncode == 0 else None


def ids(data):
    rows = json.loads(data)
    return {k: v.get("id") or v.get("asset_id") for k, v in rows.get("clips", rows).items()}


def upload_commits(folder):
    """clip -> the oldest commit since which its published id has not changed."""
    path = BASE + folder + "/published.json"
    now = ids((ROOT / path).read_bytes())
    found, open_ = {}, dict(now)
    for rev in subprocess.run(["git", "log", "--format=%H", "--", path], cwd=ROOT, capture_output=True, text=True,
                              check=True).stdout.split():
        data = git_show(rev, path)
        then = ids(data) if data else {}
        for clip in [c for c, i in open_.items() if then.get(c) != i]:
            del open_[clip]
        found.update(dict.fromkeys(open_, rev))
    return now, found


def problems(data):
    with tempfile.TemporaryDirectory() as d:
        p = Path(d) / "clip.rbxmx"
        p.write_bytes(data)
        return rigidity.check_clip(p)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--json")
    ap.add_argument("--live-dir")
    a = ap.parse_args()
    out = {}
    for folder in FOLDERS:
        now, commits = upload_commits(folder)
        for path in sorted((ROOT / BASE / folder).glob("*.rbxmx")):
            new = path.read_bytes()
            live, rev = now.get(path.stem), commits.get(path.stem)
            old = git_show(rev, BASE + folder + "/" + path.name) if live else None
            if live and old is None:
                sys.exit(f"{path.stem} has a live id but no file at {rev}")
            if old is not None and content(old) == content(new):
                continue
            out[path.stem] = {"folder": folder, "sha256": hashlib.sha256(new).hexdigest(), "bytes": len(new),
                              "live_id": live, "live_commit": rev,
                              "joint_new": problems(new), "joint_live": problems(old) if old else None}
            if a.live_dir and old:
                Path(a.live_dir).mkdir(parents=True, exist_ok=True)
                (Path(a.live_dir) / path.name).write_bytes(old)
    if a.json:
        Path(a.json).write_text(json.dumps(out, indent=1))
    for folder in FOLDERS:
        rows = [r for r in out.values() if r["folder"] == folder]
        print(f"{folder}: differ {len(rows)}, never live {sum(not r['live_id'] for r in rows)}, "
              f"new fails joints {sum(bool(r['joint_new']) for r in rows)}, live fails joints {sum(bool(r['joint_live']) for r in rows)}")


if __name__ == "__main__":
    main()

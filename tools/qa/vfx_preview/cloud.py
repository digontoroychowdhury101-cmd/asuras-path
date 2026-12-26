"""Draws many looks of preview.py on one Google Colab machine, so that films can be recorded on this PC meanwhile.

    python C:/Users/disha/AsurasPath/tools/job_queue.py add --chat effects --kind verify --priority render --where cloud --minutes 10 --what "..." -- \\
        env PYTHONUTF8=1 python C:/.../tools/qa/vfx_preview/cloud.py C:/.../LIST.txt --out C:/.../DIR

Kind verify is the lane of the Colab machine without a graphics card; a render ticket would block the renders. At most two of these booked at a time.
LIST.txt holds one look per line: the words preview.py takes, the job file first, paths with forward slashes and from the top of this worktree.
# starts a comment. The source is read when the ticket starts, not when it is booked. DIR gets NAME.jpg, NAME.mp4 and NAME.txt of every look.
Count 3 minutes, plus half a minute for every second of effect at 960x540 (measured once, 24 Dec); a smaller --size should be quicker. One look may take 15 minutes.
Booked for more than 10 minutes: give cloud.py the same --minutes, or it stops at 26.
Exit 1: a look failed, the others are there. Exit 75: Colab was unavailable, the queue tries again. cloud_job.py is the part that runs there.
"""
import argparse, re, shlex, shutil, sys, tempfile
from pathlib import Path
import preview

ROOT, HERE = preview.ROOT, preview.HERE
FOLDERS = ("src/shared", "src/simulation", "src/client/Controllers")  # what preview.luau() reads of a tree
sys.path.insert(0, str(preview.MAIN / "tools"))
import blender_job as bj  # noqa: E402


def read(text):
    """The list as [name, job file, source tree, other words] per look."""
    p = argparse.ArgumentParser(allow_abbrev=False)
    p.add_argument("--src", default="."); p.add_argument("--name"); p.add_argument("--out")
    looks = []
    for line in text.splitlines():
        o, words = p.parse_known_args(shlex.split(line, comments=True))
        if not words: continue
        job, src = ROOT / words[0], ROOT / o.src
        if not job.is_file(): sys.exit(f"no job file {job} (it comes first in the line): {line}")
        if not (src / FOLDERS[0]).is_dir(): sys.exit(f"no source tree {src}: {line}")
        looks.append((o.name or job.stem, job, src, words[1:]))
    names = [x[0] for x in looks]
    if not looks or len(set(names)) < len(names): sys.exit(f"every look needs a --name of its own: {names}")
    return looks


def pack(looks, d, minutes):
    """The job folder: this worktree's layout with only what preview.py reads."""
    def put(src, to):
        (d / to).parent.mkdir(parents=True, exist_ok=True); shutil.copy(src, d / to)
    for f in (ROOT / "tools/vfx").glob("*_pictures.py"):  # eclipse_pictures.py goes with eclipse.luau, and draws there
        if any(f.name.startswith(job.stem + "_") or f.name.removesuffix("_pictures.py") in job.name for _, job, _, _ in looks):
            put(f, f"tools/vfx/{f.name}")
            for g in (ROOT / "work/drawn_pictures").glob("*.jpg"): put(g, f"work/drawn_pictures/{g.name}")  # the photographs they read are not in the repository
    for f in ("preview.py", "preview.html", "preview.luau", "cloud_job.py"): put(HERE / f, f"tools/qa/vfx_preview/{f}")
    put(ROOT / "tools/roblox_shim.luau", "tools/roblox_shim.luau")
    version = re.search(r"^LUAU_VERSION=(\S+)", (ROOT / "tools/toolchain.env").read_text(), re.M)[1]  # the number only: no .env file goes up
    trees = list(dict.fromkeys(src for _, _, src, _ in looks))
    for i, src in enumerate(trees):
        for folder in FOLDERS:
            for f in (src / folder).glob("*.luau"): put(f, f"trees/{i}/{folder}/{f.name}")
        if src != ROOT and (src / "pictures.py").is_file(): put(src / "pictures.py", f"tools/vfx/{src.name}_pictures.py")  # a version's own pictures, names of its own
    lines = []
    for i, (name, job, src, words) in enumerate(looks):
        put(job, f"looks/{i}.luau")
        lines.append([name, [f"looks/{i}.luau", *words, "--name", name, "--src", f"trees/{trees.index(src)}"]])
    index = {}
    (d / "textures").mkdir()
    for i, (key, im) in enumerate(preview.textures().items()):
        im.thumbnail(preview.room(key))  # the size draw() makes of it anyway
        index[key] = f"{i}.png"; im.save(d / "textures" / index[key])
    bj.write_json(d / "textures/index.json", index)
    bj.write_json(d / "looks.json", lines)
    files = [f.relative_to(d).as_posix() for f in d.rglob("*") if f.is_file()]
    bj.write_json(d / "job.json", {"what": f"Effect previews: {', '.join(x[0] for x in looks)}"[:120], "script": "tools/qa/vfx_preview/cloud_job.py", "args": [version], "files": files,
                                   "expect": [f"out/{x[0]}.txt" for x in looks], "minutes": minutes, "where": "cloud", "blender": "none"})
    print(f"goes up: {len(files)} files, {sum((d / f).stat().st_size for f in files) / 2**20:.1f} MB", flush=True)


def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("list"); a.add_argument("--out", required=True); a.add_argument("--minutes", type=float, default=10); o = a.parse_args()
    looks, out = read(Path(o.list).read_text(encoding="utf8")), Path(o.out).resolve()
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as t:
        d = Path(t, "vfx_preview"); d.mkdir()
        pack(looks, d, o.minutes)
        code = bj.run_job(d, "cloud")
        if code == bj.UNAVAILABLE: return code
        if (d / "out").exists(): shutil.copytree(d / "out", out, dirs_exist_ok=True)
        came = {x[0]: (d / "out" / f"{x[0]}.txt") for x in looks}
        said = {n: f.read_text(encoding="utf8") if f.exists() else "exit: nothing came back" for n, f in came.items()}
    for name, text in said.items():
        good = text.rstrip().endswith("exit 0")
        code = code or int(not good)
        print(f"\n{name}: {'' if good else 'FAILED '}{out / name}.jpg")
        print("\n".join(l for l in text.splitlines() if l.startswith(("FLASH", "BUSIEST", "NO LOCAL", "drawn"))) if good else text[-3000:])
    return code


if __name__ == "__main__":
    sys.exit(main())

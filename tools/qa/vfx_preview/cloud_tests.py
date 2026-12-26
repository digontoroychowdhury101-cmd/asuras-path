"""Tests one commit on a Colab machine, so that films can be recorded on this PC meanwhile: this worktree's last commit (then files git does not know
yet under src/ go along), or the one named in TEST_REF, a branch or an id. Never half-written changes.
Only the suites that name a file changed against the main line, and always the two in ALWAYS, which break without being named: run this before a full run is
booked (lesson L07). Pipeline runs everything together once (ORDERS.md, 24 Dec 22:21).

    python C:/Users/disha/AsurasPath/tools/job_queue.py add --chat NAME --kind verify --priority render --where cloud --minutes 12 --what "..." -- \\
        env PYTHONUTF8=1 TEST_REF=my/branch python C:/Users/disha/AsurasPath/tools/qa/vfx_preview/cloud_tests.py [test_twin_lanes ...]

With names: only those and ALWAYS. A change to what all suites run on (EVERY) starts them all. Exit 1: a suite failed, or none ran. Exit 75: Colab was unavailable, the queue tries again.
"""
import gzip, os, re, subprocess, sys, tarfile, tempfile
from pathlib import Path

ALWAYS = ["test_boss_runtime", "test_bootstrap_services_mapped"]
EVERY = {"tools/lune_compat.py", "tools/roblox_shim.luau"}
LUAU = r"""set -euo pipefail; mkdir -p work/bin/luau; curl -fsSL --retry 3 "https://github.com/luau-lang/luau/releases/download/$1/luau-ubuntu.zip" -o /tmp/luau.zip
unzip -q /tmp/luau.zip -d work/bin/luau; chmod +x work/bin/luau/*"""


def there(version, names):
    """On the Colab machine, in the job folder."""
    out, repo = Path.cwd() / "out", Path("/content/repo")
    repo.mkdir()
    with tarfile.open("tree.tar") as t: t.extractall(repo, filter="data")
    subprocess.run(["bash", "-c", LUAU, "setup", version], check=True, cwd=repo)
    tests = [f"tools/{n}.luau" for n in names]
    env = {**os.environ, "PYTHONUTF8": "1", "LUNE_COMPAT_JOBS": str(os.cpu_count() or 2)}
    def run(*args): return subprocess.run([sys.executable, *args], cwd=repo, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    said = run("tools/lune_compat.py", *tests).stdout if tests else ""
    for name in ALWAYS:
        p = run(f"tools/{name}.py")
        said += f"\nPASS     {name}.py" if p.returncode == 0 else f"\nFAIL     {name}.py:\n{p.stdout[-3000:]}"
    passed = len(re.findall(r"^PASS     test_", said, re.M))
    (out / "tests.txt").write_text(f"{said}\n{passed} of {len(tests) + len(ALWAYS)} suites passed\n", encoding="utf8")


def main(names):
    import preview
    sys.path.insert(0, str(preview.MAIN / "tools"))
    import blender_job as bj, verify_cloud
    def git(*a): return subprocess.run(["git", *a], cwd=preview.ROOT, capture_output=True, check=True).stdout
    def has(ref): return subprocess.run(["git", "rev-parse", "-q", "--verify", ref], cwd=preview.ROOT, capture_output=True).returncode == 0
    ref = os.environ.get("TEST_REF") or "HEAD"
    if not has(ref + "^{commit}"): sys.exit(f"no such commit: {ref}")
    def text(f): return git("show", f"{ref}:{f}").decode("utf8")       # everything as that commit has it, not as this worktree does
    version = re.search(r"^LUAU_VERSION=(\S+)", text("tools/toolchain.env"), re.M)[1]
    held = set(git("ls-tree", "-r", "--name-only", "-z", ref).decode().split("\0"))
    reads = [f for f in dict.fromkeys(re.findall(r'"(assets/[^"*]+\.\w+)"', text("tools/lune_compat.py"))) if f in held]  # what its snapshot reads
    paths = ["src", "tools", "default.project.json", "assets/*.md", *reads, ":(exclude)*.env*"]
    new = git("ls-files", "-o", "--exclude-standard", "src").decode().splitlines() if ref == "HEAD" else []
    if not names:
        main_line = next(m for m in ("pipeline/next", "origin/ux/onboarding-overhaul") if has(m))
        base = git("merge-base", main_line, ref).decode().strip()
        if base == git("rev-parse", ref + "^{commit}").decode().strip(): base += "^"    # already in the main line: what that commit itself changed
        changed = git("diff", "--name-only", base, ref, "--", "src", "tools", "default.project.json", ":(glob)assets/*.json", ":(glob)assets/*.md").decode().splitlines()
        words = {Path(f).stem.split(".")[0] if f.startswith("src/") else Path(f).stem if f.startswith("tools/") else Path(f).name for f in changed}
        listed = subprocess.run(["git", "grep", "-l", "-w", "-F", *(x for w in sorted(words) for x in ("-e", w)), ref, "--", "tools/test_*"], cwd=preview.ROOT, capture_output=True, text=True, encoding="utf8").stdout.splitlines() if words else []
        listed = {f.split(":", 1)[1] for f in listed} | {f for f in changed if Path(f).name.startswith("test_") and f in held}
        lune = [f for f in held if re.fullmatch(r"tools/test_\w+\.luau", f)]
        if EVERY & set(changed): listed |= {f for f in lune if "@lune/" in text(f)}
        py = {Path(f).stem for f in held if re.fullmatch(r"tools/\w+\.py", f)} | set(re.findall(r"^python3 tools/\w+\.py (test_\w+)", text("tools/verify_all.sh"), re.M))
        names = sorted({Path(f).stem for f in listed if f.endswith(".luau")} - py)      # some Luau files are started by a Python one: of their name, or as verify_all.sh does
        if left := sorted({Path(f).stem for f in listed} & py - set(ALWAYS)): print("NOT RUN here, only in the full run:", *left, flush=True)
    names = [n for n in names if n not in ALWAYS]
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as t:
        d = Path(t, "cloud_tests"); d.mkdir()
        (Path(t) / "tree.tar").write_bytes(git("archive", "--format=tar", ref, *paths))
        # the project map's own test asks whether every mapped file is there: models and the like go up as empty files, by name only
        mapped = [p for p in dict.fromkeys(re.findall(r'"\$path":\s*"([^"]+)"', git("show", f"{ref}:default.project.json").decode())) if not p.startswith(("src/", "tools/"))]
        with tarfile.open(Path(t) / "tree.tar") as tar: there_already = set(tar.getnames())
        if bad := [f for f in [*there_already, *new] if verify_cloud.PRIVATE.search(f) or bj.SECRET.search(f)]: sys.exit(f"these must not go up: {bad[:5]}")
        empty = [f for f in git("ls-tree", "-r", "--name-only", "-z", ref, "--", *mapped).decode().split("\0") if f and f not in there_already]
        with tarfile.open(Path(t) / "tree.tar", "a") as tar:
            for f in empty: tar.addfile(tarfile.TarInfo(f))
        if new:  # opened to add and given nothing, the archive is left broken
            with tarfile.open(Path(t) / "tree.tar", "a") as tar:
                for f in new: tar.add(preview.ROOT / f, f)
        with gzip.open(d / "tree.tar", "wb") as z: z.write((Path(t) / "tree.tar").read_bytes())
        (d / "cloud_tests.py").write_bytes(Path(__file__).read_bytes())
        bj.write_json(d / "job.json", {"what": "The test suites a change touches", "script": "cloud_tests.py", "args": ["_there", version, *names], "files": ["cloud_tests.py", "tree.tar"],
                                       "expect": ["out/tests.txt"], "minutes": 12, "where": "cloud", "blender": "none"})
        print(f"goes up: {git('rev-parse', '--short', ref).decode().strip()} ({ref}) and {new}, {len(names)} suites and {' and '.join(ALWAYS)}, {len(empty)} models by name only, {(d / 'tree.tar').stat().st_size / 2**20:.1f} MB", flush=True)
        code = bj.run_job(d, "cloud")
        if code: return code
        said = (d / "out/tests.txt").read_text(encoding="utf8")
    print("\n".join(l for l in said.splitlines() if not l.startswith("PASS")))
    good, all_ = map(int, re.search(r"(\d+) of (\d+) suites passed", said).groups())
    return int(good < all_ or not all_)


if __name__ == "__main__":
    there(sys.argv[2], sys.argv[3:]) if sys.argv[1:2] == ["_there"] else sys.exit(main(sys.argv[1:]))

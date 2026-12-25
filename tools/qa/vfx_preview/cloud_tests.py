"""Tests what Effects is about to land, on a Colab machine, so that films can be recorded on this PC meanwhile: the branch claude/effects-next, or this
worktree's last commit if there is no such branch (then files git does not know yet under src/ go along). Never half-written changes.
Only the suites that name a file changed against the main line; Pipeline runs everything together once (ORDERS.md, 24 Dec 22:21).

    python C:/Users/disha/AsurasPath/tools/job_queue.py add --chat effects --kind verify --priority render --where cloud --minutes 12 --what "..." -- \\
        env PYTHONUTF8=1 python C:/.../tools/qa/vfx_preview/cloud_tests.py [test_twin_lanes ...]

With names: only those. Exit 1: a suite failed, or none ran. Exit 75: Colab was unavailable, the queue tries again.
"""
import gzip, os, re, subprocess, sys, tarfile, tempfile
from pathlib import Path

LUAU = r"""set -euo pipefail; mkdir -p work/bin/luau; curl -fsSL --retry 3 "https://github.com/luau-lang/luau/releases/download/$1/luau-ubuntu.zip" -o /tmp/luau.zip
unzip -q /tmp/luau.zip -d work/bin/luau; chmod +x work/bin/luau/*"""


def there(version, names):
    """On the Colab machine, in the job folder."""
    out, repo = Path.cwd() / "out", Path("/content/repo")
    repo.mkdir()
    with tarfile.open("tree.tar") as t: t.extractall(repo, filter="data")
    subprocess.run(["bash", "-c", LUAU, "setup", version], check=True, cwd=repo)
    tests = [f"tools/{n}.luau" for n in names] or [f"tools/{f.name}" for f in sorted((repo / "tools").glob("test_*.luau")) if "@lune/" in f.read_text(encoding="utf8")]
    cores = os.cpu_count() or 2
    runs = [subprocess.Popen([sys.executable, "tools/lune_compat.py", *tests[i::cores]], cwd=repo, env={**os.environ, "PYTHONUTF8": "1"}, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
            for i in range(min(cores, len(tests)))]
    said = "".join(r.communicate()[0] for r in runs)
    passed = len(re.findall(r"^PASS     test_", said, re.M))
    (out / "tests.txt").write_text(f"{said}\n{passed} of {len(tests)} suites passed\n", encoding="utf8")


def main(names):
    import preview
    sys.path.insert(0, str(preview.MAIN / "tools"))
    import blender_job as bj, verify_cloud
    version = re.search(r"^LUAU_VERSION=(\S+)", (preview.ROOT / "tools/toolchain.env").read_text(), re.M)[1]
    def git(*a): return subprocess.run(["git", *a], cwd=preview.ROOT, capture_output=True, check=True).stdout
    reads = re.findall(r'"(assets/[^"*]+\.\w+)"', (preview.ROOT / "tools/lune_compat.py").read_text(encoding="utf8"))  # what its snapshot reads
    paths = ["src", "tools", "default.project.json", "assets/*.md", *dict.fromkeys(reads), ":(exclude)*.env*"]
    def has(ref): return subprocess.run(["git", "rev-parse", "-q", "--verify", ref], cwd=preview.ROOT, capture_output=True).returncode == 0
    ref = "claude/effects-next" if has("claude/effects-next") else "HEAD"
    new = git("ls-files", "-o", "--exclude-standard", "src").decode().splitlines() if ref == "HEAD" else []
    if not names:
        main_line = next(m for m in ("pipeline/next", "origin/ux/onboarding-overhaul") if has(m))
        base = f"{ref}^" if ref != "HEAD" else git("merge-base", main_line, ref).decode().strip()  # the package is one commit on the main line it was built for
        changed = git("diff", "--name-only", base, ref, "--", "src", "tools", "default.project.json").decode().splitlines()
        words = {Path(f).stem.split(".")[0] for f in changed if f.startswith("src/")} | {Path(f).stem for f in changed if Path(f).name.startswith("test_") and f.endswith(".luau")}
        listed = git("grep", "-l", "-w", "-F", *(x for w in sorted(words) for x in ("-e", w)), ref, "--", "tools/test_*.luau").decode().splitlines()
        names = sorted({Path(f.split(":", 1)[1]).stem for f in listed} | {w for w in words if w.startswith("test_")})
        names = [n for n in names if b"@lune/" in git("show", f"{ref}:tools/{n}.luau")] if names else []
        if not names: sys.exit("no suite reads a changed file")
    if bad := [f for f in git("ls-files", *paths).decode().splitlines() + new if verify_cloud.PRIVATE.search(f) or bj.SECRET.search(f)]: sys.exit(f"these must not go up: {bad[:5]}")
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as t:
        d = Path(t, "cloud_tests"); d.mkdir()
        (Path(t) / "tree.tar").write_bytes(git("archive", "--format=tar", ref, *paths))
        if new:  # opened to add and given nothing, the archive is left broken
            with tarfile.open(Path(t) / "tree.tar", "a") as tar:
                for f in new: tar.add(preview.ROOT / f, f)
        with gzip.open(d / "tree.tar", "wb") as z: z.write((Path(t) / "tree.tar").read_bytes())
        (d / "cloud_tests.py").write_bytes(Path(__file__).read_bytes())
        bj.write_json(d / "job.json", {"what": "Luau test suites of Effects", "script": "cloud_tests.py", "args": ["_there", version, *names], "files": ["cloud_tests.py", "tree.tar"],
                                       "expect": ["out/tests.txt"], "minutes": 12, "where": "cloud", "blender": "none"})
        print(f"goes up: {git('rev-parse', '--short', ref).decode().strip()} ({ref}) and {new}, {len(names)} suites, {(d / 'tree.tar').stat().st_size / 2**20:.1f} MB", flush=True)
        code = bj.run_job(d, "cloud")
        if code: return code
        said = (d / "out/tests.txt").read_text(encoding="utf8")
    print("\n".join(l for l in said.splitlines() if not l.startswith("PASS")))
    good, all_ = map(int, re.search(r"(\d+) of (\d+) suites passed", said).groups())
    return int(good < all_ or not all_)


if __name__ == "__main__":
    there(sys.argv[2], sys.argv[3:]) if sys.argv[1:2] == ["_there"] else sys.exit(main(sys.argv[1:]))

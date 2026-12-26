#!/usr/bin/env python3
"""One full verify_all of one commit on a Colab machine without a graphics card, so the PC stays free for films (24 Dec 2026).

  python tools/verify_cloud.py COMMIT [TAG]      from the job queue's cloud lane; exit code and log are verify_all's own

A commit that changes the runner itself is refused (RUNNER): a broken runner must not give itself a pass. So is one with raw media or private files.
What goes up: one bundle with only what this commit changes against the newest commit GitHub already has (the repository there is public; the
machine fetches the rest from it), and the few small lists the tests read that are not in git (LOCAL). No pictures, models, keys or history.
What cannot run there: the ship check's list at the end, which reads the whole git history, and the Windows half of test_blender_job.py. Run
those two here (seconds).
Exit 75: Colab was unavailable, nothing was tested.
"""
import json
import lzma
import os
import re
import shutil
import subprocess
import sys
import tarfile
import time
from pathlib import Path

HERE = Path(__file__).resolve()
MAIN = "origin/ux/onboarding-overhaul"
SKIP = ["/outputs/", "/places/", "/captures/", "/output/", "/assets/concept-art/"]        # 2.2 of 2.8 GB, and no test reads them but for KEEP
KEEP = ["/outputs/boss-integration-2026-12-03/titan-underhall/"]
RUNNER = ["tools/blender_job.py", "tools/job_queue.py", "tools/verify_cloud.py", "tools/verify_once.sh", "tools/test_blender_job.py"]
PRIVATE = re.compile(r"(^|/)uploads\.json$|^outputs/concepts/|^assets/concept-art/")
MEDIA = re.compile(r"\.(png|jpe?g|webp|gif|bmp|tga|tiff?|exr|hdr|psd|mp4|mov|webm|avi|wav|ogg|mp3|flac|m4a|glb|gltf|fbx|obj|stl|blend1?|npz|rbxm|rbxlx?|zip|7z|rar)$", re.I)
# what every run leaves out, here or there; one more line of that kind is worth a look
LEFT_OUT = ["test_monk_tells: NOT RUN", "wyrm floor: inputs unchanged", "SKIP upload ledger", "SKIP test_blender_job"]
MINUTES = 25
REPO = "https://github.com/digontoroychowdhury101-cmd/asuras-path.git"
LOCAL = ["assets/build/shen_audio/manifest.json", "assets/source/vesperhold/kit/manifest.json", "assets/source/overworld/upload/ashen/upload_manifest.json",
         "assets/source/landmarks/titan_underhall_kit/manifest.json", "assets/source/vesperhold/props/manifest.json", "assets/source/vesperhold/trees/manifest.json"]
# LOCAL is every local-only file the tests opened in a run that wrote them down (24 Dec)
NAMES = ["assets/source/landmarks/titan_underhall_kit/*.glb"]      # a test asks only whether these are there: empty files go up, not the models


def there(base: str, ref: str, tree: str) -> int:
    """On the Colab machine, in the job folder."""
    job, repo, clock = Path.cwd(), Path("/content/repo"), {}
    start = time.time()

    def run(what: str, cmd: str, **k) -> None:
        t = time.time()
        subprocess.run(cmd, shell=True, check=True, executable="/bin/bash", **k)
        clock[what] = round(time.time() - t, 1)
        print(f"{what}: {clock[what]} s", flush=True)
    sys.path.insert(0, "/content")
    import blender_job as bj
    v, digest = next(iter(bj.SHA256.items()))
    name = f"blender-{v}-linux-x64"     # one export test starts a real Blender
    blender = subprocess.Popen(["bash", "-c", f"""set -e; cd /content; apt-get install -y -qq {bj.LIBS} > apt.log 2>&1
curl -fsS --retry 3 -o b.tar.xz https://download.blender.org/release/Blender{v.rsplit('.', 1)[0]}/{name}.tar.xz; echo "{digest}  b.tar.xz" | sha256sum -c --quiet; tar -xf b.tar.xz"""])
    repo.mkdir()
    run("fetch from GitHub", f"git init -q . && git remote add origin {REPO} && git fetch -q --depth 1 --filter=blob:none origin {base}", cwd=repo)
    run("the commit's own changes", f"git fetch -q {job}/commit.bundle {ref} && [ $(git rev-parse FETCH_HEAD^{{tree}}) = {tree} ]", cwd=repo)
    rules = " ".join(f"'{r}'" for r in ["/*", *("!" + s for s in SKIP), *KEEP])
    run("write the files", f"git sparse-checkout set --no-cone {rules} && git checkout -q --detach FETCH_HEAD && tar -xf {job}/local.tar", cwd=repo)
    run("Luau and Rojo", """set -euo pipefail; source tools/toolchain.env; mkdir -p work/bin/rojo work/bin/luau
curl -fsSL --retry 3 "https://github.com/rojo-rbx/rojo/releases/download/v${ROJO_VERSION}/rojo-${ROJO_VERSION}-linux-x86_64.zip" -o /tmp/rojo.zip
curl -fsSL --retry 3 "https://github.com/luau-lang/luau/releases/download/${LUAU_VERSION}/luau-ubuntu.zip" -o /tmp/luau.zip
python3 -m zipfile -e /tmp/rojo.zip work/bin/rojo; python3 -m zipfile -e /tmp/luau.zip work/bin/luau; chmod +x work/bin/rojo/* work/bin/luau/*""", cwd=repo)
    run("wait for Blender", f"[ {blender.wait()} = 0 ]")
    env = {**os.environ, "BLENDER": f"/content/{name}/blender", "PYTHONUTF8": "1", "LUNE_COMPAT_JOBS": str(os.cpu_count()), "ASURA_SESSION": "colab", **{f"GIT_{who}_{what}": "tests@colab" for who in ("AUTHOR", "COMMITTER") for what in ("NAME", "EMAIL")},
            "ASURA_BUILD_OUTPUT": "work/verify.rbxlx", "PATH": f"{repo}/work/bin/rojo:{repo}/work/bin/luau:{os.environ['PATH']}"}
    t, steps, last = time.time(), [], ""
    with open(job / "out" / "verify.log", "w", encoding="utf-8") as log:
        p = subprocess.Popen(["bash", "tools/verify_all.sh"], cwd=repo, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace")
        for line in p.stdout:
            log.write(line)
            if m := re.match(r"\[(\d+/\d+)\] (.*)", line):
                steps.append([round(time.time() - t, 1), m[1]])
                print(line.strip(), flush=True)
        code = p.wait()
    clock["verify_all"] = round(time.time() - t, 1)
    if code == 0:
        run("pack the place", f"xz -T0 -1 -c work/verify.rbxlx > {job}/out/verify.rbxlx.xz", cwd=repo)
    (job / "out" / "result.json").write_text(json.dumps({"exit": code, "seconds": round(time.time() - start, 1), "cores": os.cpu_count(), "clock": clock, "steps": steps}, indent=1))
    print(f"verify_all: exit {code}", flush=True)
    return 0        # a failed test is an answer, not a failed job


def git(*args: str, **env: str) -> str:
    return subprocess.run(["git", *args], capture_output=True, text=True, encoding="utf-8", check=True, env={**os.environ, **env}).stdout.strip()


def refusal(sha: str) -> str:
    """Why this commit may not be tested on Colab, or nothing. The job queue asks before it books."""
    from blender_job import SECRET
    names = git("diff", "--name-only", "--no-renames", "--diff-filter=d", git("merge-base", MAIN, sha), sha).splitlines()
    gone = git("diff", "--name-only", "--no-renames", "--diff-filter=D", git("merge-base", MAIN, sha), sha).splitlines()
    if own := sorted({*names, *gone} & set(RUNNER)):
        return f"it changes the runner itself ({', '.join(own)}): test this one on the PC"
    if bad := [n for n in names if SECRET.search(n) or PRIVATE.search(n) or MEDIA.search(n)]:
        return f"these files must not go up ({', '.join(bad[:5])}{', ...' if len(bad) > 5 else ''}): test this one on the PC"
    return ""


def left_out(log: str) -> str:
    """Every line of the log that says something did not run."""
    lines = [x.strip() for x in log.splitlines() if re.search(r"\bSKIP\b|NOT RUN|\bskipped\b", x)]
    more = [x for x in lines if not any(k in x for k in LEFT_OUT)]
    return "\n".join(["left out on Colab:", *("  " + x for x in lines), *(["WARNING: more than usual was left out: " + "; ".join(more)] if more else []),
                      "The ship check's list above is NOT valid: it reads the whole git history, which is not there. Run tools/ship_check.py and tools/test_blender_job.py on the PC."])


def main(commit: str, tag: str) -> int:
    import blender_job as bj
    root = bj.main_checkout()
    os.chdir(root)
    sha = git("rev-parse", commit + "^{commit}")
    git("fetch", "-q", "origin")
    if why := refusal(sha):
        raise SystemExit(f"{sha[:9]} is not for Colab: {why}")
    base, tree, ref = git("merge-base", MAIN, sha), git("rev-parse", sha + "^{tree}"), f"refs/verify/{sha[:9]}-{os.getpid()}"
    d = root / "work" / "cloud-gpu" / "verify" / f"{sha[:9]}-{time.strftime('%m%d-%H%M%S')}"
    (d / "out").mkdir(parents=True)
    # one new commit with the same files and one parent: the real history would need commits the machine does not fetch
    nobody = {f"GIT_{who}_{what}": "tests" for who in ("AUTHOR", "COMMITTER") for what in ("NAME", "EMAIL")}
    git("update-ref", ref, git("commit-tree", tree, "-p", base, "-m", "verify " + sha, **nobody))
    git("-c", "pack.window=0", "bundle", "create", str(d / "commit.bundle"), ref, "^" + base)     # window 0: no piece leans on a file the machine has not fetched
    git("update-ref", "-d", ref)
    with tarfile.open(d / "local.tar", "w") as t:
        for f in LOCAL:
            t.add(f)
        for f in sorted(f for pattern in NAMES for f in root.glob(pattern)):
            t.addfile(tarfile.TarInfo(f.relative_to(root).as_posix()))
    shutil.copy(HERE, d / "verify_cloud.py")
    bj.write_json(d / "job.json", {"what": f"All tests of {sha[:9]} on Colab, no graphics card", "script": "verify_cloud.py", "args": ["_there", base, ref, tree], "files": ["commit.bundle", "local.tar"],
                                   "expect": ["out/verify.log", "out/result.json"], "minutes": MINUTES, "where": "cloud", "blender": "none", "big": True})
    print(f"testing {git('log', '-1', '--oneline', sha)}\ngoes up: {(d / 'commit.bundle').stat().st_size / 1024:.0f} KB of changes against {base[:9]}, {(d / 'local.tar').stat().st_size / 1024:.0f} KB of lists", flush=True)
    code = bj.run_job(d, "cloud")
    if not (d / "out" / "result.json").exists():
        return code or 1
    r = json.loads((d / "out" / "result.json").read_text())
    said = (d / "out" / "verify.log").read_text(encoding="utf-8", errors="replace")
    print(said)
    print(left_out(said))
    place = d / "out" / "verify.rbxlx.xz"
    if tag and place.exists():
        (root / "work/orch_v/queue/places" / f"{tag}.rbxlx").write_bytes(lzma.decompress(place.read_bytes()))
    print("on Colab:", json.dumps({k: r[k] for k in ("cores", "seconds", "clock")}))
    print(f"verify_all of {sha[:9]}: exit {r['exit']}")
    return r["exit"]


if __name__ == "__main__":
    if sys.argv[1:2] == ["_there"]:
        raise SystemExit(there(*sys.argv[2:]))
    if len(sys.argv) not in (2, 3):
        raise SystemExit(__doc__)
    sys.path.insert(0, str(HERE.parent))
    raise SystemExit(main(sys.argv[1], sys.argv[2] if len(sys.argv) == 3 else ""))

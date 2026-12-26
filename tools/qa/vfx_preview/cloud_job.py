"""The part of cloud.py that runs on the Colab machine: fetches luau and Chrome for Linux and draws every look with preview.py, two at a time."""
import json, os, shutil, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

REPO = Path("/content/repo")  # a copy: whatever is written in the job folder outside out/ fails the job
SETUP = r"""set -euo pipefail; mkdir -p work/bin/luau
curl -fsSL --retry 3 "https://github.com/luau-lang/luau/releases/download/$1/luau-ubuntu.zip" -o /tmp/luau.zip
curl -fsSL --retry 3 "https://storage.googleapis.com/chrome-for-testing-public/159.0.8154.113/linux64/chrome-linux64.zip" -o /tmp/chrome.zip  # the PC's version on 24 Dec
unzip -q /tmp/luau.zip -d work/bin/luau; unzip -q /tmp/chrome.zip; chmod +x work/bin/luau/*
mapfile -t deps < chrome-linux64/deb.deps
(apt-get update -qq; apt-get satisfy -y -qq --no-install-recommends "${deps[@]}") > /tmp/apt.log 2>&1 || { tail -20 /tmp/apt.log; exit 1; }
# behind preview.py's own flags, because of two alike Chrome takes the last
printf '#!/bin/sh\nexec %s/chrome-linux64/chrome "$@" --no-sandbox --use-angle=swiftshader --enable-unsafe-swiftshader\n' "$PWD" > chrome.sh; chmod +x chrome.sh"""


def one(words):
    """One look, in a process of its own."""
    import preview
    index = json.loads((REPO / "textures/index.json").read_text())
    drawn = {f"rbxassetid://{p.stem}": p for p in preview.DRAWN.glob("*.png")}
    preview.textures = lambda: {k: preview.Image.open(f).convert("RGBA") for k, f in {**{k: REPO / "textures" / f for k, f in index.items()}, **drawn}.items()}
    preview.CHROME, preview.LIMIT = str(REPO / "chrome.sh"), 900
    sys.argv = ["preview.py", *words]
    preview.main()


def main(version):
    out, start = Path.cwd() / "out", time.time()
    shutil.copytree(Path.cwd(), REPO, ignore=shutil.ignore_patterns("out"))
    subprocess.run(["bash", "-c", SETUP, "setup", version], check=True, cwd=REPO)
    def paint(draws):  # leaves its pictures for preview.py and a board.jpg to look at; one version's fault must not cost the others their drawing
        to = REPO / "work" / draws.stem
        r = subprocess.run([sys.executable, draws, "--out", to], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        print(f"{draws.stem}: exit {r.returncode}", r.stdout[-1500:] if r.returncode else "", flush=True)
        for p in to.glob("*.png"): shutil.copy(p, preview_dir / p.name); shutil.copy(p, out / "pictures" / p.name)
        if (to / "board.jpg").is_file(): shutil.copy(to / "board.jpg", out / f"pictures/{draws.stem}.jpg")
        return r.returncode
    preview_dir = REPO / "work/drawn_pictures"; preview_dir.mkdir(parents=True, exist_ok=True)
    scripts = sorted((REPO / "tools/vfx").glob("*_pictures.py"))
    if scripts: (out / "pictures").mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(2) as pool: failed = [s.stem for s, code in zip(scripts, pool.map(paint, scripts)) if code]
    if len(scripts) == 1 and failed: sys.exit("its pictures could not be drawn")
    print(f"{os.cpu_count()} cores, luau and Chrome ready after {time.time() - start:.0f} s", flush=True)

    def draw(look):
        name, words = look
        t = time.time()
        r = subprocess.run([sys.executable, REPO / "tools/qa/vfx_preview/cloud_job.py", "_one", *words, "--out", out], cwd=REPO, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        (out / f"{name}.txt").write_text(f"{r.stdout}\ndrawn in {time.time() - t:.0f} s, exit {r.returncode}")
        print(f"{name}: exit {r.returncode} after {time.time() - t:.0f} s", flush=True)
    with ThreadPoolExecutor(2) as pool:
        list(pool.map(draw, json.loads((REPO / "looks.json").read_text())))


if __name__ == "__main__":
    one(sys.argv[2:]) if sys.argv[1:2] == ["_one"] else main(sys.argv[1])

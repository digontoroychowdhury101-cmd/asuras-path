"""Offline effect preview (part 2 of 3): runs a job on preview.luau, draws it in headless Chrome, writes stills and a clip.

    python tools/qa/vfx_preview/preview.py <job.luau> [--src DIR] [--out DIR] [--name N] [--cam player|side|top|x,y,z:x,y,z] [--night] [--times .1,.3]

A job file is Luau that returns function(world) -> seconds. --src picks the source tree (an old commit's export, for
old beside new). It is a sketch for shape, timing and flash, never proof of the Studio look.
"""
import argparse, base64, io, json, os, re, subprocess, sys, tempfile
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
MAIN = Path(subprocess.run(["git", "rev-parse", "--path-format=absolute", "--git-common-dir"], cwd=ROOT, capture_output=True, text=True).stdout.strip()).parent
CHROME = next((p for p in ("C:/Program Files/Google/Chrome/Application/chrome.exe", "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe") if os.path.exists(p)), None)  # cloud_job.py names its own
DRAWN = ROOT / "work/drawn_pictures"
LIMIT = 300  # seconds for Chrome; cloud_job.py, without a graphics card, gives more


def masks():
    """The Phase 5 masks, redrawn with the formulas in tools/blender/build_vfx.py (their PNGs are not on this PC)."""
    n = 256
    x, y = np.meshgrid(np.linspace(-1, 1, n), np.linspace(-1, 1, n)[::-1])
    r, th = np.hypot(x, y), np.arctan2(y, x)
    rng = np.random.default_rng(519)
    noise = sum(np.sin(x * a + y * b + p) / 32 for a, b, p in [(*rng.uniform(2, 22, 2), rng.uniform(0, 6.28)) for _ in range(32)])
    ring = np.exp(-((r - .7) / .012) ** 2) + np.exp(-((r - .87) / .009) ** 2)
    return {
        "Ember": np.exp(-((x / .08) ** 2 + (y / .64) ** 2) * 3), "Ribbon": np.exp(-(y / .24) ** 2 * 3) * np.clip(1 - abs(x), 0, 1) ** .35,
        "Shockwave": np.exp(-((r - .77) / .022) ** 2), "Ash": np.exp(-((x / .25) ** 2 + (y / .16) ** 2) * 4) * (.7 + .3 * np.sin(x * 33 + y * 22)),
        "Smoke": np.exp(-r * r * 4) * np.clip(.55 + noise * 1.7, 0, 1) * np.clip((1 - r) * 5, 0, 1),
        "Flame": np.exp(-((x / np.maximum(.02, .15 + (1 - y) * .15)) ** 2 + (y / .82) ** 2) * 3) * (.7 + .3 * np.sin(y * 18 + x * 12)),
        "Blood": np.exp(-((x / .12) ** 2 + (y / .44) ** 2) * 3), "Rune": np.maximum(ring, ((abs(np.sin(th * 12)) < .13) & (r > .72) & (r < .85)) * 1.0),
    }


def textures():
    """rbxassetid / rbxasset -> image, for every texture this PC has a local copy of."""
    text = (ROOT / "src/shared/PresentationAssets.luau").read_text(encoding="utf8")
    ids = dict(re.findall(r'(\w+) = "(rbxassetid://\d+)"', text[text.index("Assets.Textures"):text.index("Assets.Sky")]))
    out = {}
    for name, alpha in masks().items():
        a = (np.clip(alpha, 0, 1) * 255).astype(np.uint8)
        out[ids[name]] = Image.merge("RGBA", [Image.new("L", a.shape[::-1], 255)] * 3 + [Image.fromarray(a)])
    for name in ("GithubFlame", "GithubShockwave", "GithubSmoke", "GithubSpark", "GithubThunder", "GithubWind"):
        out[ids[name]] = Image.open(MAIN / f"assets/github/ready/{name}.png").convert("RGBA")
    out[ids["GithubThunderHorizontal"]] = out[ids["GithubThunder"]]
    for ledger in sorted((MAIN / "work").glob("*/*upload_ledger.json")):
        for row in json.loads(ledger.read_text(encoding="utf8")).values():
            if isinstance(row, dict) and str(row.get("file", "")).endswith(".png") and row.get("assetId") and os.path.exists(row["file"]):
                out["rbxassetid://" + str(row["assetId"])] = Image.open(row["file"]).convert("RGBA")
    for p in DRAWN.glob("*.png"): out[f"rbxassetid://{p.stem}"] = Image.open(p).convert("RGBA")  # drawn by tools/vfx/*_pictures.py, not uploaded
    versions = sorted(Path(os.environ["LOCALAPPDATA"], "Roblox/Versions").glob("*/content/textures/particles"))
    for p in versions[-1].glob("*_main.dds") if versions else []:
        out[f"rbxasset://textures/particles/{p.name}"] = Image.open(p).convert("RGBA")
    return out


def luau(job, src, cam="player"):
    def table(folder):
        rows = []
        for p in sorted((src / folder).glob("*.luau")):
            t = re.sub(r"^--!strict", "--!nonstrict", p.read_text(encoding="utf8"), flags=re.M)
            t = re.sub(r"^export type", "type", t, flags=re.M)
            eq = "=" * 4
            rows.append(f"[{json.dumps(p.stem)}] = [{eq}[\n{t}]{eq}],")
        return "{" + "\n".join(rows) + "}"
    code = (HERE / "preview.luau").read_text(encoding="utf8")
    body = f"local __SOURCES = {{ Shared = {table('src/shared')}, Simulation = {table('src/simulation')}, Controllers = {table('src/client/Controllers')} }}\n"
    body += "local __CAM = {%s}\n" % ",".join(str(v) for p in pose(cam) for v in p)
    body += "local __JOB = (function()\n" + job + "\nend)()\n"
    with tempfile.TemporaryDirectory() as d:
        Path(d, "roblox_shim.luau").write_text((ROOT / "tools/roblox_shim.luau").read_text(encoding="utf8"), encoding="utf8")
        Path(d, "run.luau").write_text(body + code, encoding="utf8")
        run = subprocess.run([str(ROOT / "work/bin/luau/luau"), "run.luau"], cwd=d, capture_output=True, text=True, encoding="utf8")
    if run.returncode or "LEFT" not in run.stdout:
        sys.exit("LUAU FAILED\n" + run.stderr[-3000:] + run.stdout[-1500:])
    return run.stdout


COURT = dict(amb=[.30, .27, .36], sun=[.46, .36, .34], dir=[.5, .5, .4], fog=[.20, .17, .24], sky=[.24, .20, .30], ground=[.30, .28, .33])
# Anselm's lake under the temple: still water of two colours, w.Workspace's PreviewWater goes from the first to the second
LAKE = dict(amb=[.17, .21, .22], sun=[.20, .25, .31], dir=[-.25, .42, -.9], fog=[.022, .036, .04], sky=[.018, .030, .034], ground=[.1, .1, .1], night=[.004, .005, .006], water=[[.035, .075, .08], [.36, .022, .034]])
PALE = dict(amb=[.50, .56, .50], sun=[.4, .4, .34], dir=[.3, .8, .2], fog=[.03, .06, .045], sky=[.03, .055, .04], ground=[.3, .3, .3], night=[.03, .055, .04], water=[[.05, .125, .10], [.36, .022, .034]])  # the same lake as it is today, by day (film 1121)
NEWLAKE = {**LAKE, "amb": [.20, .235, .22], "fog": [.020, .040, .032], "sky": [.016, .032, .024], "water": [[.050, .105, .080], [.34, .028, .014]]}  # in the light the lake has with its wide ring (film of 26 Dec): green black, then deep red
DUSK = dict(amb=[.34, .36, .44], sun=[.5, .42, .34], dir=[.5, .7, .35], fog=[.30, .32, .38], sky=[.33, .36, .43], ground=[.42, .41, .40])
DAY = dict(amb=[.55, .57, .6], sun=[.62, .58, .5], dir=[.4, .85, .3], fog=[.68, .74, .8], sky=[.62, .72, .84], ground=[.62, .58, .5])
NIGHT = dict(amb=[.10, .12, .18], sun=[.12, .14, .2], dir=[-.3, .8, .3], fog=[.05, .06, .09], sky=[.04, .05, .08], ground=[.36, .36, .38])
GRASS = {**DAY, "ground": [.40, .46, .20]}  # with a job that sets w.Ground.Material
CAMS = {"player": ([4.5, 7.5, 9.5], [0.6, 3.6, -9]), "close": ([2.5, 4.6, 7], [0, 3, 0]), "side": ([26, 9, 2], [0, 3, -9]), "far": ([5, 16, 32], [0, 3, -14]), "foe": ([2.5, 8, -26], [0, 3, -4]), "top": ([0, 42, 4], [0, 0, -9]), "court": ([1.5, 7, 12], [0, 8.6, -14]), "over": ([0, 150, 60], [0, 0, -14])}


def pose(cam):
    return CAMS.get(cam) or [[float(v) for v in p.split(",")] for p in cam.split(":")]


def room(key):  # a picture of our own that waits for its upload is drawn at full size
    return (1024, 1024) if key.startswith("rbxassetid://") and not key[13:].isdigit() else (256, 512)


def draw(frames, tex, env, cam, w, h):
    # A strip with no picture is a solid plank in the game. Undrawn here, it hid the swing ribbon's planks until a Studio film (24 Dec).
    tex = {**tex, "plain": Image.new("RGBA", (4, 4), "white")}
    for f in frames:
        for o in f["beams"] + f["trails"]: o["tex"] = o["tex"] or "plain"
    used = {t for f in frames for k in ("beams", "ems", "trails", "gui") for t in [o["tex"] for o in f[k]] if t}
    data, missing = {}, sorted(used - set(tex))
    for key in used & set(tex):
        im = tex[key].copy(); im.thumbnail(room(key)); b = io.BytesIO(); im.save(b, "PNG")
        data[key] = "data:image/png;base64," + base64.b64encode(b.getvalue()).decode()
    if missing: print("NO LOCAL COPY (not drawn):", missing)
    eye, look = pose(cam)
    page = (HERE / "preview.html").read_text(encoding="utf8").replace("__DATA", json.dumps(dict(w=w, h=h, fov=70, env=env, eye=eye, look=look, frames=frames)), 1).replace("__TEX", json.dumps(data), 1)
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as d:
        f = Path(d, "p.html"); f.write_text(page, encoding="utf8")
        run = subprocess.run([CHROME, "--headless=new", "--use-angle=d3d11", "--ignore-gpu-blocklist", f"--user-data-dir={d}/u", "--virtual-time-budget=600000", "--dump-dom", f.as_uri()],
                             capture_output=True, text=True, encoding="utf8", timeout=LIMIT)
    out = re.search(r'<pre id="out">(.*?)</pre>', run.stdout, re.S)
    if not out: sys.exit(f"CHROME FAILED {run.returncode} dom {len(run.stdout)} " + run.stdout[-300:] + run.stderr[-1500:])
    rows = out.group(1).split("\n")
    for r in rows:
        if r.startswith("ERR"): sys.exit(r)
    print(rows[-1], "sprites at once")
    return [Image.open(io.BytesIO(base64.b64decode(r.split(",", 1)[1]))).convert("RGB") for r in rows if r.startswith("data:")]


def flashes(lum, rate=30):
    """Most flashes in any one second that a tenth of the screen or more goes through. `lum` is linear light, picture by picture. One flash is
    the way up and the way back, 0.1 or more each. At most three (EffectsPreference.FlashesASecond); how bright they are does not matter."""
    way, turns, low, high = np.zeros(lum[0].shape, int), np.zeros(lum.shape, int), lum[0], lum[0]
    for f, now in enumerate(lum):
        low, high = np.minimum(low, now), np.maximum(high, now)
        up = (way != 1) & (now - low >= .1); down = (way != -1) & ~up & (high - now >= .1)
        way, turns[f] = np.where(up, 1, np.where(down, -1, way)), up | down
        low, high = np.where(turns[f], now, low), np.where(turns[f], now, high)
    most = 0
    for f in range(len(lum)):
        while (turns[f:f + rate].sum(0) // 2 > most).mean() >= .1: most += 1
    return most


_blink = np.zeros((60, 4, 4)); _blink[::10] = 1
assert flashes(_blink) == 3 and flashes(_blink * .09) == 0 and flashes(np.linspace(0, 1, 60)[:, None, None] * np.ones((1, 4, 4))) == 0


def light(images):
    small = np.stack([np.asarray(im.resize((64, 36), Image.BOX), dtype=np.float32) for im in images]) / 255
    return np.where(small <= .04045, small / 12.92, ((small + .055) / 1.055) ** 2.4) @ np.array([.2126, .7152, .0722])


def main():
    a = argparse.ArgumentParser(); a.add_argument("job"); a.add_argument("--src", default=str(ROOT)); a.add_argument("--out", default=".")
    a.add_argument("--name"); a.add_argument("--cam", default="player"); a.add_argument("--env", default="dusk"); a.add_argument("--times"); a.add_argument("--set", action="append", default=[])
    a.add_argument("--size", default="960x540"); a.add_argument("--no-clip", action="store_true")
    a.add_argument("--stills", action="store_true", help="draw only --times, large, and no film: quick, but flashes are not counted"); o = a.parse_args()
    job = Path(o.job).read_text(encoding="utf8")
    job = "\n".join(f"local {k} = {v}" for k, v in (s.split("=", 1) for s in o.set)) + "\n" + job
    text = luau(job, Path(o.src), o.cam)
    frames = [json.loads(l[6:]) for l in text.splitlines() if l.startswith("FRAME ")]
    print("\n".join(l for l in text.splitlines() if not l.startswith("FRAME ")))
    w, h = map(int, o.size.split("x"))
    if o.stills:
        keep = sorted({min(len(frames) - 1, round(float(t) * 30)) for t in o.times.split(",")})
        for i, f in enumerate(frames): f["skip"] = i not in keep
    images = draw(frames, textures(), {"dusk": DUSK, "day": DAY, "night": NIGHT, "grass": GRASS, "court": COURT, "lake": LAKE, "pale": PALE, "newlake": NEWLAKE}[o.env], o.cam, w, h)
    if o.stills: print("FLASHES not counted, stills only")
    else: n = flashes(light(images)); print(f"FLASHES {n} in the busiest second" + ("  TOO MANY, at most 3" if n > 3 else ""))
    print("BUSIEST parts %d emitters %d beams %d lights %d" % tuple(max(len(f[k]) for f in frames) for k in ("parts", "ems", "beams", "lights")))
    out = Path(o.out); out.mkdir(parents=True, exist_ok=True); name = o.name or Path(o.job).stem
    times = [float(t) for t in o.times.split(",")] if o.times else [len(images) / 30 * (i + .5) / 12 for i in range(12)]
    if o.stills: times, images = [i / 30 for i in keep], dict(zip(keep, images))
    cols = 4 if len(times) > 4 else len(times); tw = 480 if len(times) > 4 else 960
    if o.stills: cols, tw = min(2, len(times)), w
    th = tw * h // w
    sheet = Image.new("RGB", (cols * tw, -(-len(times) // cols) * th))
    for i, t in enumerate(times):
        im = images[round(t * 30) if o.stills else min(len(images) - 1, round(t * 30))].resize((tw, th), Image.LANCZOS); ImageDraw.Draw(im).text((6, 4), f"{t:.2f}s", fill="white")
        sheet.paste(im, (i % cols * tw, i // cols * th))
    sheet.save(out / f"{name}.jpg", quality=90)
    if not (o.no_clip or o.stills):
        p = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{w}x{h}", "-r", "30", "-i", "-", "-pix_fmt", "yuv420p", "-crf", "20", str(out / f"{name}.mp4")], stdin=subprocess.PIPE)
        p.communicate(b"".join(im.tobytes() for im in images))
    print("WROTE", out / f"{name}.jpg")


if __name__ == "__main__":
    main()

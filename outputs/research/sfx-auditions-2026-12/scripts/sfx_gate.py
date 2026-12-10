"""SFX measure gate: checks an effect recipe and its rendered stem before any upload ask.

From the creator's reference videos (docs/reference/creator-videos-2026-12-10/04_vfx_sfx_reverse.md 2a and section 4
items 1 and 5): every effect sound has a layer recipe, and each stem is measured, not judged by ear. Run it from the repo root:

    python -I outputs/research/sfx-auditions-2026-12/scripts/sfx_gate.py --libs DIR RECIPE.json STEM.wav --impact-s SECONDS

--impact-s is where the recipe clock's 0 (contact) falls in the stem. Prints PASS or FAIL per check and exits 1 on any FAIL.
Checks:
  recipe    every layer has name, role, at, gain_db, jitter_ms, a source with file, start, dur, licence and credit, and a chain;
            the file exists and matches its sha256; the licence is ElevenLabs-generated, CC0-1.0 or CC-BY-4.0, and a CC-BY
            source is named in assets/CREDITS.md.
  threat    no layer uses a threat-mark sound (Bell, ShenJadeChime, BasinGong, or the deflect mark): not by name, asset id
            or source file.
  loudness  integrated LUFS within the recipe's tolerance of its target (default -18 +/- 2).
  peak      true peak (4x oversampled) at or under the target (default -3 dBTP).
  onset     for each layer with a "beat", the stem's first sharp attack near the layer's start lands within the tolerance (17 ms).
"""
import argparse, hashlib, json, os, sys

ap = argparse.ArgumentParser()
ap.add_argument("--libs", required=True, help="folder with numpy, scipy, soundfile, pyloudnorm")
ap.add_argument("recipe")
ap.add_argument("stem")
ap.add_argument("--impact-s", type=float, required=True)
args = ap.parse_args()
sys.path.insert(0, os.path.abspath(args.libs))
import numpy as np  # noqa: E402
import soundfile as sf  # noqa: E402
import pyloudnorm  # noqa: E402
from scipy.signal import resample_poly  # noqa: E402

LICENCES = {"ElevenLabs-generated", "CC0-1.0", "CC-BY-4.0"}
# The threat marks (04 A9; SfxCues): cue names, uploaded ids and masters. No effect layer may reuse one.
THREAT_NAMES = {"bell", "shenjadechime", "basingong", "telegraphdeflect"}
THREAT_IDS = {"123385330740698", "131113586075603", "137194649933625", "125898685756737"}
THREAT_FILES = {"temple_gong.wav", "tele_deflect_a.ogg"}

recipe = json.load(open(args.recipe, encoding="utf-8"))
T = dict({"integrated_lufs": -18.0, "lufs_tolerance": 2.0, "true_peak_dbtp_max": -3.0, "onset_tolerance_ms": 17}, **recipe.get("targets", {}))
credits = open("assets/CREDITS.md", encoding="utf-8").read() if os.path.exists("assets/CREDITS.md") else ""
results = []


def check(name, ok, detail):
    results.append(ok)
    print(f"{'PASS' if ok else 'FAIL'}  {name:9s} {detail}")


problems = []
for i, l in enumerate(recipe.get("layers", [])):
    tag = l.get("name", f"layer {i}")
    for k in ("name", "role", "at", "gain_db", "jitter_ms", "source", "chain"):
        if k not in l:
            problems.append(f"{tag}: no {k}")
    s = l.get("source") or {}
    for k in ("file", "start", "dur", "licence", "credit"):
        if k not in s:
            problems.append(f"{tag}: source has no {k}")
    f = s.get("file", "")
    if f and not os.path.exists(f):
        problems.append(f"{tag}: {f} missing")
    elif f and s.get("sha256") and hashlib.sha256(open(f, "rb").read()).hexdigest() != s["sha256"]:
        problems.append(f"{tag}: {f} does not match its sha256")
    if s.get("licence") not in LICENCES:
        problems.append(f"{tag}: licence {s.get('licence')!r} not allowed")
    if s.get("licence") == "CC-BY-4.0" and os.path.basename(f) not in credits:
        problems.append(f"{tag}: CC-BY source not in assets/CREDITS.md")
check("recipe", not problems and bool(recipe.get("layers")), f"{len(recipe.get('layers', []))} layers" + ("; " + "; ".join(problems) if problems else ""))

hits = []
for l in recipe.get("layers", []):
    s = l.get("source") or {}
    cue = str(l.get("cue", "")).lower()
    words = " ".join(str(v) for v in (s.get("file"), s.get("asset_id"))).lower().replace("_", "")
    if cue in THREAT_NAMES or os.path.basename(str(s.get("file", ""))) in THREAT_FILES \
            or any(n in words for n in THREAT_NAMES - {"bell"}) or any(i in words for i in THREAT_IDS):
        hits.append(l.get("name"))
check("threat", not hits, "no threat-mark sound reused" if not hits else "reuses " + ", ".join(hits))

x, sr = sf.read(args.stem, always_2d=True)
lufs = pyloudnorm.Meter(sr).integrated_loudness(x)
check("loudness", abs(lufs - T["integrated_lufs"]) <= T["lufs_tolerance"], f"{lufs:.1f} LUFS (target {T['integrated_lufs']} +/- {T['lufs_tolerance']})")
tp = 20 * np.log10(np.abs(resample_poly(x, 4, 1, axis=0)).max() + 1e-12)
check("peak", tp <= T["true_peak_dbtp_max"], f"{tp:.2f} dBTP (max {T['true_peak_dbtp_max']})")

# Onset: a 5 ms RMS envelope on 1 ms frames; the first frame that rises 9 dB over the quietest of the previous 30 ms and
# sits within 18 dB of the window's loudest frame (the rule process_auditions.attacks uses), searched 150 ms either side.
m = x.mean(axis=1)
hop, win = sr // 1000, sr // 200
edb = 20 * np.log10(np.sqrt(np.convolve(m * m, np.ones(win) / win, mode="same")[::hop] + 1e-12))
for l in recipe.get("layers", []):
    if not l.get("beat"):
        continue
    want = args.impact_s + float(recipe.get("beats", {}).get(l["beat"], 0.0))
    lo, hi = max(30, int((want - 0.15) * 1000)), min(len(edb), int((want + 0.15) * 1000))
    top = edb[lo:hi].max() if hi > lo else -200.0
    got = next((j / 1000.0 for j in range(lo, hi) if edb[j] - edb[j - 30:j].min() >= 9 and edb[j] >= top - 18), None)
    off = None if got is None else (got - want) * 1000
    check("onset", off is not None and abs(off) <= T["onset_tolerance_ms"],
          f"{l['name']} on {l['beat']}: " + ("no attack within 150 ms" if off is None else f"{off:+.0f} ms (max {T['onset_tolerance_ms']})"))

print("GATE", "PASS" if all(results) else "FAIL", f"({sum(results)}/{len(results)})")
sys.exit(0 if all(results) else 1)

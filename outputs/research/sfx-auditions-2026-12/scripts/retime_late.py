"""Re-time live dec17 hits and blocks whose peak lands late (creator, 19 Dec: "Retake the 18 hits and blocks that land late").

For each impact in assets/SFX_DEC17_UPLOADED.json whose peak lands MIN_MS or more after its onset, cut to LEAD_MS before
the peak with a 3 ms fade-in, then match the live file's integrated loudness (sample peak capped at -3 dBFS).
Writes auditions/dec19late/<name> and prints old/new peak times and loudness.

    python -I outputs/research/sfx-auditions-2026-12/scripts/retime_late.py --libs DIR
"""
import argparse, json, os, sys
ap = argparse.ArgumentParser(); ap.add_argument("--libs", required=True); ap.add_argument("--min-ms", type=float, default=50.0)
args = ap.parse_args(); sys.path.insert(0, args.libs)
import numpy as np, soundfile as sf, pyloudnorm as pn

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../.."))
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LEAD_MS, FADE_MS, CEIL = 12.0, 3.0, 10 ** (-3 / 20)
led = json.load(open(os.path.join(ROOT, "assets/SFX_DEC17_UPLOADED.json"), encoding="utf-8"))
out = os.path.join(HERE, "auditions/dec19late"); os.makedirs(out, exist_ok=True)

def peak_ms(x, sr):  # (true peak ms, 70%-of-peak ms) after onset, and the 70% sample index
    a = np.abs(x).max(1); on = int(np.argmax(a > a.max() * 0.01)); i70 = int(np.argmax(a >= 0.7 * a.max()))
    return (int(np.argmax(a)) - on) / sr * 1000, (i70 - on) / sr * 1000, i70

for name, v in sorted(led.items()):
    if not name.startswith(("Hit_", "Block_")): continue
    x, sr = sf.read(os.path.join(ROOT, v["source"]), always_2d=True)
    old, _, _ = peak_ms(x, sr); ip = int(np.argmax(np.abs(x).max(1)))
    if old < args.min_ms: continue
    meter = pn.Meter(sr, block_size=0.2); live = meter.integrated_loudness(x)
    y = x[max(0, ip - int(LEAD_MS * sr / 1000)):].copy(); f = int(FADE_MS * sr / 1000)
    y[:f] *= np.linspace(0, 1, f)[:, None]
    g = 10 ** ((live - meter.integrated_loudness(y)) / 20); g = min(g, CEIL / np.abs(y).max()); y *= g
    sf.write(os.path.join(out, name), y, sr, format="OGG", subtype="VORBIS")
    z, _ = sf.read(os.path.join(out, name), always_2d=True); new, new70, _ = peak_ms(z, sr)
    assert min(new, new70) <= 20.0, f"{name} still lands at {new:.1f} ms"  # self-check; new70 covers a near-tie second peak
    print(f"{name:40s} peak {old:6.1f} -> {new:5.1f} ms (70% at {new70:4.1f})  LUFS {live:6.1f} -> {meter.integrated_loudness(z):6.1f}  dur {len(x)/sr:.2f} -> {len(z)/sr:.2f}s")

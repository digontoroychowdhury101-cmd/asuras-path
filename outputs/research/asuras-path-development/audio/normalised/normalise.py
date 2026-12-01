"""Loudness-normalise the generated audio for upload. Re-runnable.

Usage (from anywhere):
    python -I normalise.py [--libs DIR]

Needs: soundfile, pyloudnorm, numpy, scipy, lameenc  (pip install --target DIR ...; pass DIR as --libs).
Reads  ../voice, ../voice_v2, ../sfx, ../ambience   Writes ./<same relative name>.mp3 and ./manifest.csv.

Rules (card R1 wave 2):
  * Dialogue: one gain per VOICE (all of that voice's files together), target -20 LUFS integrated
    on the concatenation, then a look-ahead peak limiter at -1.5 dBFS. Files in one voice keep their
    relative level, so a voice stays consistent. Individual files land within a few LU of the target.
  * Combat SFX: each file alone, -18 LUFS, peak -3 dBFS.
  * forge_interior_loop: -28 LUFS, peak -6 dBFS.
  * Gain is re-tuned (up to 4 passes) after limiting, then the mp3 is decoded back and the peak
    re-checked. The limiter ceiling drops 0.3 dB per retry until the decoded peak meets the spec.
Peaks are sample peaks, not true peaks. Loops are not re-crossfaded; the seam is the generator's.
"""
import argparse, csv, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
ap = argparse.ArgumentParser()
ap.add_argument("--libs", default=None)
args = ap.parse_args()
if args.libs:
    sys.path.insert(0, args.libs)
import numpy as np, soundfile as sf, pyloudnorm as pn, lameenc
from scipy.ndimage import minimum_filter1d, uniform_filter1d

def db(x): return 20 * np.log10(max(float(x), 1e-9))
def lin(d): return 10 ** (d / 20)

def load(path):
    data, sr = sf.read(path, always_2d=True)
    return data.astype(np.float64), sr

def lufs(data, sr):
    mono_ok = data if data.shape[1] > 1 else data
    return pn.Meter(sr).integrated_loudness(mono_ok)

def peak_db(data): return db(np.abs(data).max())

def limit(data, sr, ceiling_db):
    """Look-ahead peak limiter: 5 ms look-ahead, 60 ms release, smoothed gain envelope."""
    c = lin(ceiling_db)
    env = np.abs(data).max(axis=1)
    need = np.minimum(1.0, c / np.maximum(env, 1e-9))
    la = max(1, int(0.005 * sr))
    g = minimum_filter1d(need, size=2 * la + 1, mode="nearest")
    g = uniform_filter1d(g, size=la, mode="nearest")
    rel = max(1, int(0.060 * sr))
    # release: slow the recovery only (never raise gain above the limiter's own need)
    out = g.copy()
    coef = np.exp(-1.0 / rel)
    for i in range(1, len(out)):
        if out[i] > out[i - 1]:
            out[i] = out[i - 1] * coef + out[i] * (1 - coef)
    out = np.minimum(out, need)  # hard guarantee
    return data * out[:, None]

def encode(data, sr, path):
    enc = lameenc.Encoder()
    enc.set_bit_rate(160); enc.set_in_sample_rate(sr)
    enc.set_channels(data.shape[1]); enc.set_quality(2)
    pcm = (np.clip(data, -1, 1) * 32767).astype("<i2").tobytes()
    with open(path, "wb") as f:
        f.write(enc.encode(pcm)); f.write(enc.flush())

def process(files, target, peak_max):
    """files: list of (relpath, data, sr). One shared gain. Returns list of result dicts."""
    sr = files[0][2]
    cat = np.concatenate([d for _, d, _ in files], axis=0)
    gain = target - lufs(cat, sr)
    ceiling = peak_max - 0.5
    for attempt in range(6):
        for _ in range(4):
            shaped = [limit(d * lin(gain), s, ceiling) for _, d, s in files]
            got = lufs(np.concatenate(shaped, axis=0), sr)
            if abs(got - target) < 0.15: break
            gain += target - got
        res, ok = [], True
        for (rel, _, s), sh in zip(files, shaped):
            out = os.path.join(HERE, os.path.splitext(rel)[0] + ".mp3")
            os.makedirs(os.path.dirname(out), exist_ok=True)
            encode(sh, s, out)
            back, bs = load(out)
            p = peak_db(back)
            if p > peak_max: ok = False
            res.append((rel, out, back, bs, p))
        if ok: return gain, ceiling, res
        ceiling -= 0.3
    return gain, ceiling, res

def group(patterns):
    out = []
    for sub, prefixes in patterns:
        d = os.path.join(ROOT, sub)
        for n in sorted(os.listdir(d)):
            if n.endswith(".mp3") and any(n.startswith(p) for p in prefixes):
                out.append(os.path.join(sub, n).replace(os.sep, "/"))
    return out

JOBS = [  # (name, files, target LUFS, peak max, per_file)
    ("Gao",    group([("voice", ["gao_"]), ("voice_v2", ["gao_"])]), -20.0, -1.5, False),
    ("Lin",    group([("voice", ["lin_"]), ("voice_v2", ["lin_"])]), -20.0, -1.5, False),
    ("Hermit", group([("voice", ["hermit_"]), ("voice_v2", ["hermit_"])]), -20.0, -1.5, False),
    ("Monk",   group([("voice_v2", ["monk_"])]), -20.0, -1.5, False),
    ("SFX",    ["sfx/blade_clash.mp3", "sfx/deflect.mp3", "sfx/heavy_impact_armour.mp3", "sfx/enemy_defeat.mp3",
                "sfx/player_hurt.mp3", "sfx/stance_break.mp3", "sfx/heartbeat_low_health_loop.mp3", "sfx/anvil_hammer.mp3"], -18.0, -3.0, True),
    ("Forge",  ["ambience/forge_interior_loop.mp3"], -28.0, -6.0, True),
]

rows = []
for name, rels, target, pmax, per_file in JOBS:
    loaded = []
    for r in rels:
        d, s = load(os.path.join(ROOT, r)); loaded.append((r, d, s))
    batches = [[x] for x in loaded] if per_file else [loaded]
    for batch in batches:
        gain, ceiling, res = process(batch, target, pmax)
        for (rel, d, s), (_, out, back, bs, p) in zip(batch, res):
            before = lufs(d, s)
            after = lufs(back, bs)
            rows.append(dict(job=name, file=rel, seconds=round(len(back) / bs, 2), lufs_before=round(before, 1),
                             peak_before=round(peak_db(d), 1), gain_db=round(gain, 1), lufs_after=round(after, 1),
                             peak_after=round(p, 1), target=target, over_12s=len(back) / bs > 12.0))
with open(os.path.join(HERE, "manifest.csv"), "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys())); w.writeheader(); w.writerows(rows)
for r in rows:
    flag = "  >12s" if r["over_12s"] else ""
    print(f"{r['file']:44s} {r['seconds']:6.2f}s {r['lufs_before']:6.1f} -> {r['lufs_after']:6.1f} LUFS  peak {r['peak_after']:5.1f}{flag}")

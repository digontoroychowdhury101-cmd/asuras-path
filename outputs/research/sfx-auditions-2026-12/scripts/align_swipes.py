"""Cut the swipe whooshes so their loudest 20 ms window sits at PEAK_AT, and the glints so their onset is at 2 ms.

Played at contact - PEAK_AT, a whoosh peaks on the contact frame (09_swipes_and_motion_rules.md, elevenlabs-sfx item 1).
Run: python -I scripts/align_swipes.py <libs> raw/swipes auditions/swipes
"""
import sys, pathlib
sys.path.insert(0, sys.argv[1])
import numpy as np, soundfile as sf, pyloudnorm as pyln

PEAK_AT, TAIL, WIN = 0.100, 0.45, 0.020   # seconds: peak position, kept after the peak, measuring window
src, out = pathlib.Path(sys.argv[2]), pathlib.Path(sys.argv[3])
out.mkdir(parents=True, exist_ok=True)

def rms_db(m, sr, hop):
    w = int(WIN * sr); n = (len(m) - w) // hop + 1
    return np.array([20 * np.log10(np.sqrt(np.mean(m[i*hop:i*hop+w] ** 2)) + 1e-9) for i in range(n)])

def fade(y, n, out_=False):
    r = np.linspace(1, 0, n) if out_ else np.linspace(0, 1, n)
    r = r[:, None] if y.ndim > 1 else r
    if out_: y[-n:] *= r
    else: y[:n] *= r

for f in sorted(src.glob("*.mp3")):
    x, sr = sf.read(f); m = x if x.ndim == 1 else x.mean(1); hop = sr // 1000
    db = rms_db(m, sr, hop)
    if f.stem.startswith("TipGlint"):
        on = int(np.argmax(db > db.max() - 30)) * hop     # first 1 ms step within 30 dB of the peak
        y = x[max(0, on - 2 * hop):].copy(); fade(y, hop)
        target, ceiling = -24.0, -6.0
    else:
        p = int(np.argmax(db)) * hop + int(WIN * sr) // 2  # centre of the loudest 20 ms window
        lead = int(PEAK_AT * sr)
        y = x[max(0, p - lead): p + int(TAIL * sr)].copy()
        if p < lead: y = np.concatenate([np.zeros((lead - p,) + x.shape[1:]), y])
        fade(y, int(0.010 * sr)); fade(y, int(0.080 * sr), True)
        target, ceiling = -18.0, -3.0
    y = pyln.normalize.loudness(y, pyln.Meter(sr, block_size=min(0.4, len(y) / sr * 0.9)).integrated_loudness(y), target)
    pk = 20 * np.log10(np.abs(y).max())
    if pk > ceiling: y *= 10 ** ((ceiling - pk) / 20); pk = ceiling
    sf.write(out / (f.stem + ".ogg"), y, sr, format="OGG", subtype="VORBIS")
    ym = y if y.ndim == 1 else y.mean(1); d = rms_db(ym, sr, hop)
    peak_ms = int(np.argmax(d)) + int(WIN * 1000) // 2
    at = lambda ms: d[min(max(ms - int(WIN * 1000) // 2, 0), len(d) - 1)]
    print(f"{f.stem:22s} len {len(y)/sr:.3f}s peak@{peak_ms:4d}ms  pk {pk:5.1f}dBFS  "
          f"rise {d.max()-at(0):5.1f}dB  300ms-after {at(peak_ms+300)-d.max():6.1f}dB")

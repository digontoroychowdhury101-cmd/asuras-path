"""Skarn's storm-eye sounds for styl-vfx (Descending Thunder redo): cut, shape and level each ElevenLabs take. Deterministic.

Usage: python -I scripts/eye_cut.py <libs> raw/skarn_eye auditions/skarn_eye auditions/skarn_thunder/skarn_thunderroll_b.ogg
<libs> holds numpy, scipy, soundfile and pyloudnorm. The raw takes are downloads, so run isolated (-I).
Reads raw/skarn_eye/skarn_<sound>_<take>.mp3 and writes the same names as .ogg. Each sound searches the take for the
window that best fits its shape (SPEC), on a 50 ms envelope:
  eyedrone  3.0 s bed: rises at least 3 dB start to end, no crack, ends on a 30 ms cut that styl-vfx fades
  eyeopen   0.8 s rush: peak in the last 40%, starts at least 8 dB under it, no crack
  eyefall   1.6 s whump: peak 0.3-0.5 s in, starts at most 18 dB under it, at least 8 dB down by the end (the 0.6 s fade does the rest)
"No crack" is crest (peak over RMS) at most CREST dB over the first 0.4 s of the window (the whole window if shorter).
Last, it lays eyefall under the ThunderRoll at +0.10 s (2.69 vs 2.79 s) and reports band levels and the summed peak.
"""
import glob, os, sys

sys.path.insert(0, sys.argv[1])
import numpy as np, pyloudnorm as pl, soundfile as sf
from scipy.signal import butter, resample_poly, sosfiltfilt

RAW, OUT, ROLL = sys.argv[2], sys.argv[3], sys.argv[4]
H = 0.05
SPEC = {  # length s, entry s, fade-out s, LUFS, peak cap dBFS, crest cap dB
    "eyedrone": dict(L=3.0, fin=0.25, fout=0.03, lufs=-22, cap=-6, crest=12),
    "eyeopen": dict(L=0.8, fin=0.04, fout=0.08, lufs=-18, cap=-3, crest=12),
    "eyefall": dict(L=1.6, fin=0.02, fout=0.6, lufs=-18, cap=-3, crest=14),
}


def fits(kind, w):
    k = len(w); pk = w.max(); ip = int(w.argmax()); head = w[:3].mean(); tail = w[-4:].mean()
    if kind == "eyedrone":
        rise = tail - head
        return rise - 3 * np.std(np.diff(w)) if rise >= 3 else None  # a steady swell, not a lumpy one
    if kind == "eyeopen":
        return pk if ip >= 0.6 * k and head <= pk - 8 else None
    if kind == "eyefall":
        return pk + 0.3 * (pk - tail) if 6 <= ip <= 10 and head >= pk - 18 and tail <= pk - 8 else None


os.makedirs(OUT, exist_ok=True)
made = {}
for p in sorted(glob.glob(os.path.join(RAW, "skarn_*.mp3"))):
    kind = os.path.basename(p).split("_")[1]
    s_ = SPEC[kind]
    x, sr = sf.read(p, always_2d=True); m = sosfiltfilt(butter(4, 30, "hp", fs=sr, output="sos"), x.mean(1))
    h = int(H * sr); n = int(s_["L"] * sr); k = int(round(s_["L"] / H))
    db = 20 * np.log10(np.array([np.sqrt(np.mean(m[i:i + h] ** 2)) + 1e-9 for i in range(0, len(m) - h, h)]))
    best = None
    for s in range(len(db) - k):
        w = db[s:s + k]
        if w.max() < db.max() - 12: continue
        sc = fits(kind, w)
        if sc is None: continue
        seg = m[s * h:s * h + n]; a = seg[:min(n, int(0.4 * sr))]
        if 20 * np.log10(np.abs(a).max() / np.sqrt(np.mean(a ** 2))) > s_["crest"]: continue
        if best is None or sc > best[0]: best = (sc, s)
    name = os.path.basename(p)[:-4]
    if best is None: print(name, "no window fits"); continue
    seg = m[best[1] * h:best[1] * h + n].copy(); t = np.arange(n) / sr
    seg *= np.minimum(1, t / s_["fin"]) * np.clip((s_["L"] - t) / s_["fout"], 0, 1)
    seg *= 10 ** ((s_["lufs"] - pl.Meter(sr).integrated_loudness(seg)) / 20)
    tp = 20 * np.log10(np.abs(resample_poly(seg, 4, 1)).max())
    if tp > s_["cap"]: seg *= 10 ** ((s_["cap"] - tp) / 20)
    out = os.path.join(OUT, name + ".ogg"); sf.write(out, seg, sr, format="OGG", subtype="VORBIS")
    y, _ = sf.read(out); assert abs(len(y) / sr - s_["L"]) < 0.02
    f = np.abs(np.fft.rfft(y)) ** 2; fr = np.fft.rfftfreq(len(y), 1 / sr)
    e = 20 * np.log10(np.array([np.sqrt(np.mean(y[i:i + h] ** 2)) + 1e-9 for i in range(0, len(y) - h, h)]))
    print(f"{name}.ogg from {best[1]*H:.2f}s peak@{e.argmax()*H:.2f}s {pl.Meter(sr).integrated_loudness(y):.1f} LUFS "
          f"peak {20*np.log10(np.abs(y).max()):.1f} dBFS centroid {(f*fr).sum()/f.sum():.0f} Hz <200Hz {f[fr<200].sum()/f.sum()*100:.0f}% "
          f"{os.path.getsize(out)} B | env {' '.join(f'{v:.0f}' for v in e[::2])}")
    made[name] = (y, sr)

roll, rsr = sf.read(ROLL)
for name, (y, sr) in made.items():
    if "eyefall" not in name or sr != rsr: continue
    o = int(0.10 * sr); mix = np.zeros(max(len(y), o + len(roll))); mix[:len(y)] += y; mix[o:o + len(roll)] += roll
    bands = [(30, 80), (80, 200), (200, 800), (800, 4000)]
    def bl(sig):
        f = np.abs(np.fft.rfft(sig)) ** 2; fr = np.fft.rfftfreq(len(sig), 1 / sr)
        return [10 * np.log10(f[(fr >= a) & (fr < b)].sum() + 1e-12) for a, b in bands]
    fb, rb = bl(y), bl(roll)
    print(f"{name} vs roll, band dB (fall-roll) 30-80/80-200/200-800/800-4k: "
          + " ".join(f"{a-b:+.0f}" for a, b in zip(fb, rb)) + f" | summed peak {20*np.log10(np.abs(mix).max()):.1f} dBFS")

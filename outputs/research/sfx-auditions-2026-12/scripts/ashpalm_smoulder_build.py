"""Build Bloodline_Ashpalm_Smoulder from parts, deterministic: agy (20 Dec) heard every generated smoulder take as rumble,
sizzle or a boosted hiss floor. Sparse ember ticks cut from the Crackle_a tail (agy 4.5/5) are scattered at seeded,
irregular times over a 5 s circular loop, above SmoulderR_c low-passed under 700 Hz (its warmth without the hiss).

    python -I scripts/ashpalm_smoulder_build.py --libs DIR --set-dir auditions   (from outputs/research/sfx-auditions-2026-12)
Writes <set-dir>/ashpalm20r/Bloodline_Ashpalm_SmoulderBuilt_<v>_loop.ogg, levelled to the bed rule (-28 LUFS, TP <= -6 dBTP).
"""
import argparse, sys

ap = argparse.ArgumentParser()
ap.add_argument("--libs", required=True)
ap.add_argument("--set-dir", required=True)
args = ap.parse_args()
sys.path.insert(0, args.libs)
import numpy as np, soundfile as sf, pyloudnorm as pyln
from scipy.signal import butter, sosfiltfilt, resample_poly

D = args.set_dir.rstrip("/")
crackle, sr = sf.read(f"{D}/ashpalm20/Bloodline_Ashpalm_Crackle_a.ogg")
bed, sr2 = sf.read(f"{D}/ashpalm20r/Bloodline_Ashpalm_SmoulderR_c_loop.ogg")
assert sr == sr2, (sr, sr2)
crackle = crackle.mean(1) if crackle.ndim > 1 else crackle
bed = bed.mean(1) if bed.ndim > 1 else bed
N = len(bed)  # the loop length: the bed is already a seamless 5 s loop

# bed: low-pass circularly (tile three times, filter, keep the middle) so the seam stays seamless
sos = butter(4, 700, "low", fs=sr, output="sos")
bed = sosfiltfilt(sos, np.tile(bed, 3))[N:2 * N]

# ticks: the loudest local peaks of the crackle tail (after its 0.35 s front breath), cut as 40 ms grains
tail = crackle[int(0.35 * sr):]
w = int(0.01 * sr)
env = np.sqrt(np.convolve(tail ** 2, np.ones(w) / w, "same"))
peaks = [i for i in range(w, len(env) - w) if env[i] == env[i - w:i + w].max() and env[i] > 0.25 * env.max()]
g = int(0.04 * sr)
fade = np.hanning(2 * int(0.004 * sr))
h = len(fade) // 2
grains = []
for p in peaks:
    s = tail[max(0, p - int(0.006 * sr)):][:g].copy()
    if len(s) < g:
        continue
    s[:h] *= fade[:h]
    s[-h:] *= fade[h:]
    grains.append(s / np.abs(s).max())
assert len(grains) >= 3, len(grains)


def build(seed, count):
    rng = np.random.default_rng(seed)
    gaps = rng.uniform(0.25, 0.9, count)  # irregular gaps, so the ear finds no rhythm; the last one closes the circle
    starts = (np.concatenate(([0.0], np.cumsum(gaps)[:-1])) + rng.uniform(0, 0.2)) / gaps.sum() * N
    ticks = np.zeros(N)
    for start in starts:
        s = grains[rng.integers(len(grains))]
        if rng.random() < 0.5:  # about a semitone up or down
            s = resample_poly(s, *((17, 16) if rng.random() < 0.5 else (16, 17)))
        s = s * 10 ** (rng.uniform(-9, 0) / 20)
        np.add.at(ticks, (np.arange(len(s)) + int(start)) % N, s)  # wraps round the seam
    return ticks


meter = pyln.Meter(sr)
for v, seed, count, bed_db in (("a", 7, 8, -6.0), ("b", 23, 11, -6.0), ("c", 41, 9, -12.0)):
    ticks = build(seed, count)
    rms = lambda x: np.sqrt((x ** 2).mean()) + 1e-12
    mix = ticks + bed / rms(bed) * rms(ticks) * 10 ** (bed_db / 20)  # bed_db: bed level against the ticks' average
    mix *= 10 ** ((-28.0 - meter.integrated_loudness(np.tile(mix, 2))) / 20)
    tp = 20 * np.log10(np.abs(resample_poly(np.tile(mix, 2), 4, 1)).max())
    if tp > -6.0:
        mix *= 10 ** ((-6.0 - tp) / 20)
    out = f"{D}/ashpalm20r/Bloodline_Ashpalm_SmoulderBuilt_{v}_loop.ogg"
    sf.write(out, mix, sr, format="OGG", subtype="VORBIS")
    print(out, f"ticks {count} bed {bed_db:+.0f} dB  LUFS {meter.integrated_loudness(np.tile(mix, 2)):.1f}  TP {min(tp, -6.0):.1f}  grains {len(grains)}")

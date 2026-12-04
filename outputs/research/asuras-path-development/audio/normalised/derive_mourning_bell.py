"""The Ossuary porch's Mourning Bell, derived from the great bell's audited take (ElevenLabs, ossuary_great_bell.mp3).

Two ElevenLabs takes for the small bell failed the agy audit (a double hit, and nearly all the energy above 2 kHz), so the small bell is
the great bell's strike made smaller: raised 1.45x in pitch (its 283 Hz partial to about 410 Hz), the treble rolled off above 1.8 kHz,
and the 13 s ring cut to a three-second decay. Same metal, smaller voice. Mono, -18 LUFS, 5 ms look-ahead limiter at -1.5 dBFS.

  python outputs/research/asuras-path-development/audio/normalised/derive_mourning_bell.py
"""
import sys
from pathlib import Path

sys.path.insert(0, r"C:\Users\disha\AppData\Local\Temp\agy-bell-audit\libs")
import numpy as np
import pyloudnorm as pn
import soundfile as sf
from scipy.ndimage import minimum_filter1d, uniform_filter1d
from scipy.signal import butter, resample_poly, sosfiltfilt

SFX = Path(__file__).resolve().parents[1] / "sfx"
SRC, DST = SFX / "ossuary_great_bell.mp3", Path(__file__).resolve().parent / "sfx" / "ossuary_mourning_bell.ogg"
TRIM_START = 0.545  # the great bell's strike is at 0.555 s (agy audit); keep 10 ms before it
UP, DOWN = 20, 29  # play back 1.45x faster: up a little over six semitones
LENGTH, TAU = 3.2, 0.62  # seconds kept, and the extra decay's time constant (-40 dB near 2.8 s with the bell's own decay)
x, sr = sf.read(str(SRC), always_2d=True, dtype="float64")
m = x.mean(axis=1)[int(TRIM_START * sr):]
m = resample_poly(m, UP, DOWN)  # fewer samples at the same rate: higher and shorter
m = sosfiltfilt(butter(4, 1800, "lowpass", fs=sr, output="sos"), m)
m = m[: int(LENGTH * sr)]
t = np.arange(len(m)) / sr
m = m * np.exp(-t / TAU)
m -= m.mean()
L0 = pn.Meter(sr).integrated_loudness(m[:, None])
y = m * 10 ** ((-18.0 - L0) / 20)
need = np.minimum(1.0, 10 ** (-1.5 / 20) / np.maximum(np.abs(y), 1e-9))
la = int(0.005 * sr)
g = np.minimum(uniform_filter1d(minimum_filter1d(need, 2 * la + 1, mode="nearest"), la, mode="nearest"), need)
y *= g
f = int(0.010 * sr)
y[-f:] *= np.linspace(1, 0, f) ** 2
sf.write(str(DST), y[:, None], sr, format="OGG", subtype="VORBIS")
print("wrote", DST.name, round(len(y) / sr, 3), "s; raw LUFS", round(L0, 2), "; limiter min gain dB", round(20 * np.log10(g.min()), 2))

"""Skarn Roar b with agy's edit (SFX_AUDITIONS.md section 22): cut 600 Hz-1.5 kHz, where the monster-roar mids sit,
lay the rolling thunder of ThunderRing a, low-passed into a swell, under the onset so the weather leads,
and a muted iron grind (ChainGrind a) under the roar.
Run: python -I scripts/roar_b_edit.py <libs> auditions/skarn2
"""
import sys, pathlib
sys.path.insert(0, sys.argv[1])
import numpy as np, soundfile as sf, pyloudnorm as pyln
from scipy.signal import butter, sosfiltfilt

d = pathlib.Path(sys.argv[2])
roar, sr = sf.read(d / "Skarn_Roar_b.ogg"); thunder, sr2 = sf.read(d / "Skarn_ThunderRing_a.ogg")
assert sr == sr2
mono = lambda x: x if x.ndim == 1 else x.mean(1)
roar, thunder = mono(roar), mono(thunder)

LEAD, MID_CUT_DB = 0.15, -5.0          # seconds the thunder runs before the roar; depth of the mid scoop
band = sosfiltfilt(butter(2, [600, 1500], "bandpass", fs=sr, output="sos"), roar)
roar = roar + (10 ** (MID_CUT_DB / 20) - 1) * band   # subtract part of the band: a gentle scoop, no phase shift

lead = int(LEAD * sr)
y = np.concatenate([np.zeros(lead), roar])
t = thunder[: lead + int(0.55 * sr)].copy()           # the roll only; the iron ring tail stays out
t *= np.concatenate([np.ones(lead + int(0.25 * sr)), np.linspace(1, 0, len(t) - lead - int(0.25 * sr))])
t = sosfiltfilt(butter(4, 400, "lowpass", fs=sr, output="sos"), t)   # agy, pass 1: the bright crack read as pasted on
t *= np.linspace(0, 1, len(t)) ** 0.5 * 10 ** (-2 / 20)              # swell in, not strike
y[: len(t)] += t
g, sr3 = sf.read(d / "Skarn_ChainGrind_a.ogg"); assert sr3 == sr
g = mono(g)[: len(y) - lead]                                         # muted iron grind under the top
y[lead: lead + len(g)] += sosfiltfilt(butter(2, 300, "highpass", fs=sr, output="sos"), g) * 10 ** (-16 / 20)
y[: int(0.005 * sr)] *= np.linspace(0, 1, int(0.005 * sr))
y[-int(0.08 * sr):] *= np.linspace(1, 0, int(0.08 * sr))

y = pyln.normalize.loudness(y, pyln.Meter(sr).integrated_loudness(y), -18.0)
pk = 20 * np.log10(np.abs(y).max())
if pk > -3.0: y *= 10 ** ((-3.0 - pk) / 20); pk = -3.0
sf.write(d / "Skarn_Roar_b_edit.ogg", y, sr, format="OGG", subtype="VORBIS")
lufs = pyln.Meter(sr).integrated_loudness(y)
assert abs(lufs + 18) < 1.5 and pk <= -3.0, (lufs, pk)
print(f"Skarn_Roar_b_edit.ogg  {len(y)/sr:.3f}s  {lufs:.1f} LUFS  peak {pk:.1f} dBFS")

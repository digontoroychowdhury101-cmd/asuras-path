"""Loop-seam check for boss themes: python -I loopcheck.py LIBS FILE... -> length, loudness, fade at the end, wrap jump."""
import sys
sys.path.insert(0, sys.argv[1])
import numpy as np, soundfile as sf, pyloudnorm
for f in sys.argv[2:]:
    x, sr = sf.read(f, always_2d=True); m = x.mean(1)
    def rms(a): return 20*np.log10(np.sqrt(np.mean(a**2))+1e-9)
    body = rms(m[int(10*sr):int(-10*sr)]) if len(m) > 25*sr else rms(m)
    head, tail = rms(m[:int(2*sr)]), rms(m[-int(2*sr):])
    last50, first50 = rms(m[-int(0.05*sr):]), rms(m[:int(0.05*sr)])
    jump = float(np.abs(x[0]-x[-1]).max())
    lufs = pyloudnorm.Meter(sr).integrated_loudness(x)
    print("%s  %.2f s  LUFS %.1f  body %.1f  head2s %.1f  tail2s %.1f  last50ms %.1f first50ms %.1f  wrap-jump %.3f  peak %.2f" %
          (f.split('/')[-1], len(m)/sr, lufs, body, head, tail, last50, first50, jump, np.abs(x).max()))

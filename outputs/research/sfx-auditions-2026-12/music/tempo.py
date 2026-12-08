import sys
sys.path.insert(0, sys.argv[1])
import numpy as np, soundfile as sf
from scipy.signal import stft
PROMPT = {"GrandmasterShen": 96, "SovereignWu": 80, "TwinSentinels": 120, "SlumberingTitan": 64, "VenerableBaize": 100, "AzureWyrm": 128, "Miniboss": 90}
for f in sys.argv[2:]:
    name = f.split("/")[-1][10:-4]; base = name.replace("_P2", "")
    x, sr = sf.read(f, always_2d=True); m = x.mean(1)
    fr, t, Z = stft(m, sr, nperseg=2048, noverlap=2048-512); S = np.log1p(np.abs(Z))
    flux = np.maximum(0, np.diff(S, axis=1)).sum(0); flux -= flux.mean(); hop = 512/sr
    ac = np.correlate(flux, flux, "full")[len(flux)-1:]
    lags = np.arange(len(ac))*hop; bpm = 60/np.maximum(lags, 1e-9)
    ok = (bpm > 50) & (bpm < 200)
    want = PROMPT[base]
    # score at the prompt tempo and its half/double, versus the best tempo found
    def at(b): i = int(round(60/b/hop)); return ac[i-2:i+3].max()/ac[0]
    best = bpm[ok][np.argmax(ac[ok])]
    print("%-22s prompt %3d  score %.3f  half %.3f  double %.3f  best %.1f (%.3f)" % (name, want, at(want), at(want/2) if want/2>40 else 0, at(want*2), best, ac[ok].max()/ac[0]))

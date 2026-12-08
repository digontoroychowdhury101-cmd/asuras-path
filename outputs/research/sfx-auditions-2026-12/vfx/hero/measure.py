import sys, os, glob, json
sys.path.insert(0, sys.argv[1])
import numpy as np, soundfile as sf
raw = sys.argv[2]; pats = sys.argv[3:]
for p in pats:
    for f in sorted(glob.glob(os.path.join(raw, p + "_[abc].mp3"))):
        x, sr = sf.read(f, always_2d=True); m = x.mean(1)
        env = np.sqrt(np.convolve(m**2, np.ones(480)/480, "same")); pk = env.max()
        on = np.argmax(env > pk*0.1)/sr; tp = np.argmax(env)/sr
        act = np.where(env > pk*0.03)[0]; end = act[-1]/sr if len(act) else 0
        spec = np.abs(np.fft.rfft(m)); fr = np.fft.rfftfreq(len(m), 1/sr); cen = (spec*fr).sum()/spec.sum()
        rise = tp - on
        print("%-34s len %.2f onset %.3f peak %.3f rise %.3f end %.2f crest %.1f cen %5.0f" % (os.path.basename(f)[:-4], len(m)/sr, on, tp, rise, end, 20*np.log10(np.abs(m).max()/(np.sqrt(np.mean(m**2))+1e-9)), cen))

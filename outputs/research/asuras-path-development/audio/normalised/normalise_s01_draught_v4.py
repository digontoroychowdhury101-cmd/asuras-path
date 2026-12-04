"""S-01 draught v4: DSP fix pass on v3 (our own script, no third-party content, no ElevenLabs credits).
Usage: python -I this.py --libs DIR
Over the ElevenLabs rumble bed (sfx/s01_draught_loop_xf.ogg), all processing is circular (FFT on exactly N samples), so the loop stays seamless:
 1. bed rings notched in the frequency domain: 1141 Hz -11 dB, 775 Hz -7 dB, 501 Hz -4.5 dB centre depth (Gaussian in log-f, FWHM f0/12; net ring level vs local median drops ~8/5/3 dB)
 2. hiss = random-phase spectrum, 800 Hz-5.5 kHz flat-ish tilt with a raised-cosine roll-off 5.5-9 kHz (no brick edge),
    ~80% shared component + 20% independent per channel so the mono sum keeps it
 3. hiss gain follows the bed's own envelope (circular 200 ms smoothing, compressed), plus one shared +-1.5 dB gust
 4. hiss level trimmed so the MONO SUM (L+R)/2 has ~16.5% of its energy in 2-8 kHz; -28 LUFS, peak <= -1 dBFS; gapless OGG."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
RHO, TARGET, ALPHA = 0.80, 0.165, 0.6
src = open(os.path.join(HERE, "normalise.py"), encoding="utf-8").read().split("JOBS = [")[0]
g = {"__file__": os.path.join(HERE, "normalise.py"), "__name__": "n"}
exec(compile(src, "normalise.py", "exec"), g)
np, sf = g["np"], g["sf"]
from scipy.signal import welch
bed, sr = g["load"](os.path.join(HERE, "sfx", "s01_draught_loop_xf.ogg"))
N, C = bed.shape
f = np.fft.rfftfreq(N, 1 / sr)
fl = np.log(np.maximum(f, 1.0))

# 1. circular notches
H = np.ones_like(f)
for f0, d, Q in ((1141, 11, 12), (775, 7, 12), (501, 4.5, 12)):
    s = 1.0 / Q                                     # sigma in ln-f
    H *= 1 - (1 - 10 ** (-d / 20)) * np.exp(-0.5 * ((fl - np.log(f0)) / (s / 2.355)) ** 2)
bed = np.fft.irfft(np.fft.rfft(bed, axis=0) * H[:, None], n=N, axis=0)

# 2. hiss spectrum with soft edges
band = np.zeros_like(f)
m = (f >= 800) & (f <= 9000)
x = (np.log(f[m]) - np.log(800)) / (np.log(7000) - np.log(800))
peak = (np.log(2500) - np.log(800)) / (np.log(7000) - np.log(800))
lo = 0.15 + 0.85 * np.cos(np.pi * np.clip((x - peak) / (2 * max(peak, 1 - peak)), -0.5, 0.5)) ** 2
roll = np.where(f[m] <= 5500, 1.0, 0.5 * (1 + np.cos(np.pi * np.clip((f[m] - 5500) / 3500, 0, 1))))
band[m] = lo * roll
def noise(seed):
    ph = np.random.default_rng(seed).uniform(0, 2 * np.pi, len(f)); ph[0] = 0
    if N % 2 == 0: ph[-1] = 0
    return np.fft.irfft(band * np.exp(1j * ph), n=N)
shared = noise(11)
hiss = np.stack([np.sqrt(RHO) * shared + np.sqrt(1 - RHO) * noise(s) for s in (29, 53)[:C]], axis=1)

# 3. envelope from the bed itself (circular smoothing, 200 ms)
def csmooth(v, sec):
    w = int(sec * sr); k = np.zeros(N); k[:w] = 1.0 / w; k = np.roll(k, -w // 2)
    return np.real(np.fft.ifft(np.fft.fft(v) * np.fft.fft(k)))
env = csmooth((bed.mean(axis=1)) ** 2, 0.2) ** 0.5
env_n = env / env.mean()
t = np.arange(N) / N
gust = 1.0 * np.sin(2 * np.pi * t + 0.6) + 0.5 * np.sin(4 * np.pi * t + 2.1)
gain = env_n ** ALPHA
hiss = hiss * gain[:, None]

def share_mono(y):
    ff, P = welch(y.mean(axis=1), sr, nperseg=4096); return P[(ff >= 2000) & (ff < 8000)].sum() / P.sum()
hiss *= np.sqrt((bed ** 2).mean() * TARGET / (1 - TARGET) / (hiss ** 2).mean())
for _ in range(10):
    s = share_mono(bed + hiss); hiss *= np.sqrt(TARGET * (1 - s) / (s * (1 - TARGET)))
mix = (bed + hiss) * (10 ** (gust / 20))[:, None]
mix = mix * g["lin"](-28.0 - g["lufs"](mix, sr))
pk = g["peak_db"](mix)
assert pk <= -1.0, pk
out = os.path.join(HERE, "sfx", "s01_draught_loop_v4_xf.ogg")
sf.write(out, mix, sr, format="OGG", subtype="VORBIS")

# self-check on the written file
y, _ = g["load"](out)
r = lambda v: 20 * np.log10(np.sqrt((v ** 2).mean()) + 1e-9)
k = int(0.05 * sr)
d = np.abs(np.diff(y, axis=0)).max(axis=1)
wrap = np.abs(y[0] - y[-1]).max()
def win_db(v, sec):
    w = int(sec * sr); n = len(v) // w
    return 10 * np.log10((v[: n * w].reshape(n, w) ** 2).mean(axis=1) + 1e-12)
w10 = win_db(y.mean(axis=1), 0.01)
w100 = win_db(y.mean(axis=1), 0.1)
def hiss_env(v):
    from scipy.signal import butter, sosfiltfilt
    return sosfiltfilt(butter(4, [2000, 8000], btype="band", fs=sr, output="sos"), v)
hb = hiss_env(y.mean(axis=1)); bb = y.mean(axis=1) - hb
ea = csmooth(hb ** 2, 0.2) ** 0.5; eb = csmooth(bb ** 2, 0.2) ** 0.5
rr = np.corrcoef(ea, eb)[0, 1]
ff, P = welch(y.mean(axis=1), sr, nperseg=1 << 15)
def ring(f0):
    c = P[(ff > f0 - 12) & (ff < f0 + 12)].max()
    loc = P[((ff > f0 - 150) & (ff < f0 - 30)) | ((ff > f0 + 30) & (ff < f0 + 150))]
    return 10 * np.log10(c / np.median(loc))
print(f"v4 {N/sr:.2f}s {g['lufs'](y, sr):.1f} LUFS peak {g['peak_db'](y):.1f} | last50 {r(y[-k:]):.1f} first50 {r(y[:k]):.1f} dB | wrap step {wrap:.5f} vs p99 step {np.percentile(d,99):.5f}")
print(f"dropouts(10ms>12dB under median) {int((w10 < np.median(w10) - 12).sum())} | 100ms span p5-p95 {np.percentile(w100,95)-np.percentile(w100,5):.2f} dB | hiss/bed env r {rr:.2f} | mono 2-8k {100*share_mono(y):.1f}%")
print("rings above local median dB: 1141 %.1f, 775 %.1f, 501 %.1f" % (ring(1141), ring(775), ring(501)))

"""S-01 (D18): loop crossfade + normalise for the draught, caw and thunder. Reuses normalise.py's functions.
Usage: python -I normalise_s01.py --libs DIR   (DIR has soundfile pyloudnorm numpy scipy lameenc)
Writes sfx/s01_draught_loop_xf.mp3 (raw, crossfaded loop copy, in ../sfx) and normalised copies in ./sfx/.
Rules: draught -28 LUFS / -6 dBFS (ambience bed), caw and thunder -18 LUFS / -3 dBFS (SFX)."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "normalise.py"), encoding="utf-8").read().split("JOBS = [")[0]
g = {"__file__": os.path.join(HERE, "normalise.py"), "__name__": "n"}
exec(compile(src, "normalise.py", "exec"), g)
np, sf = g["np"], g["sf"]
SFX = os.path.join(g["ROOT"], "sfx")
XF = 0.5
SKIP = 2.3  # the generator fades the first ~2 s down to -55 dB, so the loop starts at the steady part
d, sr = g["load"](os.path.join(SFX, "s01_draught_loop.mp3"))
d = d[int(SKIP * sr):]
n = int(XF * sr); t = np.linspace(0, np.pi / 2, n)[:, None]
# level the gusts (agy audit: a swell repeated once per loop revealed the seam): pull a 250 ms RMS envelope to its median
from scipy.ndimage import uniform_filter1d
env = np.sqrt(uniform_filter1d((d ** 2).mean(axis=1), size=int(0.25 * sr), mode="nearest")) + 1e-9
lev = np.clip(np.median(env) / env, 0.5, 1.5)
d = d * uniform_filter1d(lev, size=int(0.1 * sr), mode="nearest")[:, None]
out = d[n:].copy()
out[-n:] = d[-n:] * np.cos(t) + d[:n] * np.sin(t)   # equal-power: tail fades out into the head
g["encode"](out, sr, os.path.join(SFX, "s01_draught_loop_xf.mp3"))
# caw: the audit found two calls (0.04-0.40 s and 0.74-1.10 s); keep the first, 5 ms in, 60 ms out
c, cs = g["load"](os.path.join(SFX, "s01_crow_caw.mp3"))
c = c[: int(0.46 * cs)].copy()
c[: int(0.005 * cs)] *= np.linspace(0, 1, int(0.005 * cs))[:, None]
c[-int(0.06 * cs):] *= np.linspace(1, 0, int(0.06 * cs))[:, None]
g["encode"](c, cs, os.path.join(SFX, "s01_crow_caw_trim.mp3"))
rows = []
for rel, target, pmax in [("sfx/s01_draught_loop_xf.mp3", -28.0, -6.0), ("sfx/s01_crow_caw_trim.mp3", -18.0, -3.0), ("sfx/s01_thunder.mp3", -18.0, -3.0)]:
    dd, s = g["load"](os.path.join(g["ROOT"], rel))
    gain, ceil, res = g["process"]([(rel, dd, s)], target, pmax)
    _, o, back, bs, p = res[0]
    print(f"{rel:32s} {len(back)/bs:5.2f}s {g['lufs'](dd, s):6.1f} -> {g['lufs'](back, bs):6.1f} LUFS gain {gain:+.1f} dB peak {p:5.1f}")
# seam check on the normalised loop
b, bs = g["load"](os.path.join(HERE, "sfx", "s01_draught_loop_xf.mp3")); m = b.mean(1); k = int(.05 * bs)
r = lambda x: 20 * np.log10(np.sqrt((x ** 2).mean()) + 1e-9)
print("xf loop seam: first50", round(r(m[:k]), 1), "last50", round(r(m[-k:]), 1), "step", round(abs(m[0] - m[-1]), 4))
# gapless ogg of the loop, written straight from the float loop (no mp3 encoder delay or end padding to hiccup every repeat)
og = out * g["lin"](-28.0 - g["lufs"](out, sr))
assert g["peak_db"](og) < -6.0
sf.write(os.path.join(HERE, "sfx", "s01_draught_loop_xf.ogg"), og, sr, format="OGG", subtype="VORBIS")

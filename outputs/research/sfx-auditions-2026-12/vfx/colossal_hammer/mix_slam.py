"""Mix the ColossalHammer slam track from its layer takes, on the move's beats (BOSSES.md 5.4, VFX_STANDARD rule 15).

python -I mix_slam.py --libs DIR --raw RAW --impact IMPACT_BIG_WAV --t0 SECONDS --length SECONDS --out OUT.wav [--beats beats.json]

--t0 is where the impact frame falls in the video; every layer is placed relative to it. With --beats (styl-vfx's beat-times
JSON beside a video) the impact time is read from it instead. Writes OUT.wav (48 kHz, 24-bit stereo) and OUT.json (layer map).
"""
import argparse, json, os, sys

ap = argparse.ArgumentParser()
ap.add_argument("--libs", required=True)
ap.add_argument("--raw", required=True)
ap.add_argument("--impact", required=True)
ap.add_argument("--t0", type=float, default=None)
ap.add_argument("--beats", default=None)
ap.add_argument("--length", type=float, required=True)
ap.add_argument("--out", required=True)
ap.add_argument("--peak-db", type=float, default=-1.0, help="master peak; -3 meets the 10 Dec loudness gate (v10), -1 keeps v9")
ap.add_argument("--grind", action="store_true", help="v9: stone grind under a quieter crater clatter (agy, 9 Dec 01:52)")
args = ap.parse_args()
sys.path.insert(0, os.path.abspath(args.libs))
import numpy as np  # noqa: E402
import soundfile as sf  # noqa: E402
from scipy.signal import resample_poly, butter, sosfilt  # noqa: E402
import pyloudnorm  # noqa: E402

SR = 48000
t0 = args.t0
if args.beats:
    with open(args.beats, encoding="utf-8") as f:
        beats = json.load(f)
    # styl-vfx's file nests times: {"beats": {"impact": {"t": 2.65}}}; a flat {"impact": 2.65} also works.
    table = beats.get("beats", beats)
    hit = table.get("impact", table.get("Impact"))
    t0 = float(hit["t"] if isinstance(hit, dict) else hit) if hit is not None else t0
assert t0 is not None, "need --t0 or --beats with an impact time"


def load(path):
    x, sr = sf.read(path, always_2d=True)
    if x.shape[1] == 1:
        x = np.repeat(x, 2, axis=1)
    if sr != SR:
        g = np.gcd(SR, sr)
        x = resample_poly(x, SR // g, sr // g, axis=0)
    return x


def db(v):
    return 10 ** (v / 20)


def fade(x, fin=0.0, fout=0.0):
    n = len(x)
    a, b = int(fin * SR), int(fout * SR)
    g = np.ones(n)
    if a:
        g[:a] = np.linspace(0, 1, a) ** 2
    if b:
        g[n - b:] *= np.linspace(1, 0, b) ** 2
    return x * g[:, None]


# v9 (--grind): agy heard the v8 clatter as loose pebbles, not heavy stone. The clatter drops 5 dB and a low stone grind
# sits under it. A run without --grind mixes v8 exactly as before.
SINK_V9_DB, GRIND_DB, GRIND_LP = -20.0, -8.0, 900.0

# Layers: (name, file, start relative to impact (s), cut relative to impact (s) or None, gain dB at peak, fade in, fade out, role)
# Each take is peak-normalised first so the gains read as relative levels. Starts are where the take's own file begins.
LAYERS = [
    ("gather", "slam_gather_b.mp3", -1.80, -0.15, -6.0, 0.15, 0.03, "windup: swells in over 0.15 s (v7: no anvil attack at the start), then rising stone hum"),
    ("crawl", "slam_crawl_b.mp3", -0.64, -0.15, -16.0, 0.02, 0.03, "ground crawl: crackling floor tension"),
    ("whoosh", "slam_whoosh_a.mp3", -0.48, -0.15, -9.0, 0.03, 0.02, "commit: hammer whoosh, peak about -0.2 s"),
    ("crack", "slam_crack_c.mp3", -0.010, None, -3.5, 0.0, 0.08, "impact transient: iron on bronze bell crack and ring tail"),
    ("boom", "slam_boom_a.mp3", -0.030, None, -2.5, 0.0, 0.15, "impact body: fractured stone sub boom"),
    ("impact_big", "IMPACT", 0.000, None, -9.0, 0.0, 0.05, "extra contact punch (CC0, FFeller via Godot demos)"),
    ("wave", "slam_wave_a.mp3", 0.10, 2.75, -8.0, 0.06, 0.45, "wave: rolling rock-ridge crackle sweeping outward"),
    ("crest", "slam_wave_b.mp3", 2.05, 3.00, -5.0, 0.15, 0.40, "wave crest: the front passes under the camera at +2.23 s (v6 beats)"),
    ("settle", "slam_settle_c.mp3", 2.40, 3.70, -7.0, 0.15, 0.6, "aftermath: dust and cooling ember ticks, out by +3.70 s (v6 beats)"),
    ("sink", "F13_rock_scree_scatter_a.mp3", 1.55, 2.65, -15.0, 0.10, 0.30, "v8: the crater shards sink from +1.55 to +2.55 s; gravel clatter building to its peak as they finish (batch 4C take)"),
    ("grind", "slam_wave_c.mp3@0.40", 1.50, 2.70, GRIND_DB, 0.15, 0.35, "v9: heavy stone grinding under the sinking shards (slam_wave_c body from 0.40 s, low-passed at 900 Hz)"),
]

# v7: when the beats file names them, layer starts and cuts follow its beats (offsets tuned on v6, where they reproduce
# the v6 placements exactly): gather at windup_start + 0.05, crawl at commit - 0.29, whoosh at commit - 0.13, pre-impact
# cuts and the intake drop at dip, wave out at wave_end + 0.25, crest from wave2 - 0.18 to wave2 + 0.77, settle out at settle_end.
B = {}
if args.beats:
    for k, v in table.items():
        try:
            B[k] = float(v["t"] if isinstance(v, dict) else v) - t0
        except (TypeError, ValueError, KeyError):
            pass
DIP = B.get("dip", B.get("quiet", -0.15))  # v7 names the dark beat "quiet"


def at_beat(name, start, cut):
    if "windup_start" in B and name == "gather":
        start = B["windup_start"] + 0.05
    if "commit" in B and name == "crawl":
        start = B["commit"] - 0.29
    if "commit" in B and name == "whoosh":
        start = B["commit"] - 0.13
    if name in ("gather", "crawl", "whoosh"):
        cut = DIP
    if "wave_end" in B and name == "wave":
        cut = B["wave_end"] + 0.25
    if "wave2" in B and name == "crest":
        start, cut = B["wave2"] - 0.18, B["wave2"] + 0.77
    if "crater_sink" in B and name == "sink":
        start, cut = B["crater_sink"], B["crater_sink"] + 1.10
    if "crater_sink" in B and name == "grind":
        start, cut = B["crater_sink"] - 0.05, B["crater_sink"] + 1.15
    if "settle_end" in B and name == "settle":
        start, cut = B["settle_end"] - 1.30, B["settle_end"]
    return round(start, 3), (None if cut is None else round(cut, 3))


LAYERS = [(nm, f, *at_beat(nm, st, ct), g, fi, fo, r) for nm, f, st, ct, g, fi, fo, r in LAYERS]
# The crater-sink layer exists only for takes whose beats file has the sink (v8 on); earlier takes mix as before.
LAYERS = [l for l in LAYERS if l[0] != "sink" or "crater_sink" in B]
LAYERS = [l for l in LAYERS if l[0] != "grind" or ("crater_sink" in B and args.grind)]
if args.grind:
    LAYERS = [(l[0], l[1], l[2], l[3], SINK_V9_DB, *l[5:]) if l[0] == "sink" else l for l in LAYERS]

n = int(round(args.length * SR))
mix = np.zeros((n, 2))
used = []
for name, file, start, cut, gain, fin, fout, role in LAYERS:
    file, _, skip = file.partition("@")
    path = args.impact if file == "IMPACT" else os.path.join(args.raw, file)
    x = load(path)
    if skip:
        x = x[int(round(float(skip) * SR)):]
    if name == "grind":
        x = sosfilt(butter(4, GRIND_LP, "lowpass", fs=SR, output="sos"), x, axis=0)
    x = x / (np.abs(x).max() + 1e-12)
    if cut is not None:
        x = x[: max(1, int(round((cut - start) * SR)))]
    x = fade(x, fin, fout) * db(gain)
    at = int(round((t0 + start) * SR))
    lo, hi = max(0, at), min(n, at + len(x))
    if hi > lo:
        mix[lo:hi] += x[lo - at: hi - at]
    used.append({"layer": name, "file": os.path.basename(path), "start_from_impact": start, "cut_from_impact": cut,
                 "gain_db": gain, "role": role})

# The intake drop (-0.15 to 0.00 s): the pre-impact layers are already cut there; take the low end out of whatever rings
# through, so contact lands on near-silence below 200 Hz (the sound's version of the quiet beat before the flash).
a, b = int(round((t0 + DIP) * SR)), int(round(t0 * SR)) - int(0.03 * SR)
if 0 <= a < b <= n:
    sos = butter(4, 200, "highpass", fs=SR, output="sos")
    mix[a:b] = sosfilt(sos, mix[a:b], axis=0) * db(-6)

# Gentle peak control on the impact, then normalise the peak to --peak-db (default -1 dBFS).
peak = np.abs(mix).max()
mix = np.tanh(mix / peak * 1.8) / np.tanh(1.8)
mix *= db(args.peak_db) / np.abs(mix).max()
meter = pyloudnorm.Meter(SR)
lufs = meter.integrated_loudness(mix)
sf.write(args.out, mix.astype(np.float32), SR, subtype="PCM_24")


def win(t1, t2):
    i, j = int(max(0, (t0 + t1) * SR)), int(min(n, (t0 + t2) * SR))
    seg = mix[i:j]
    return round(float(20 * np.log10(np.sqrt(np.mean(seg ** 2)) + 1e-9)), 1)


report = {
    "impact_s": t0, "length_s": args.length, "sample_rate": SR, "integrated_lufs": round(float(lufs), 1),
    "rms_db": {"windup -1.8..-0.6": win(-1.8, -0.6), "crawl -0.6..-0.15": win(-0.6, -0.15), "drop -0.15..0": win(-0.15, -0.0),
               "impact 0..0.3": win(0, 0.3), "wave 0.3..2.0": win(0.3, 2.0), "crest 2.0..2.6": win(2.0, 2.6), "settle 2.6..3.7": win(2.6, 3.7),
               "after 3.7..5.2": win(3.7, 5.2)},
    "layers": used,
}
with open(os.path.splitext(args.out)[0] + ".json", "w", encoding="utf-8") as f:
    json.dump(report, f, indent=2)
print(json.dumps(report["rms_db"]), "LUFS", report["integrated_lufs"])

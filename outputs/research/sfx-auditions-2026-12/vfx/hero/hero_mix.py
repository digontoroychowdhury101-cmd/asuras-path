"""Mix the sound for styl-vfx's three hero moves (HeroTimeline: InkX, Dash, Ascend) from VFX audio batch 4C takes.

python -I hero_mix.py --libs DIR --raw DIR --beats BEATS.json --length SECONDS --out OUT.wav

The beats file says which move, when each firing starts in the video, and (optionally) the move's own timeline times:
  {"move": "x" | "dash" | "ult", "fires": [0.48, 2.20, 3.60],
   "timeline": {"CrossAt": 0.06}}                 # x: CrossAt; dash: Travel; ult: Charge, Collapse, CollapseLife
Each layer is placed on a named beat of the move's timeline, so new videos or a retimed timeline need only a new beats
file. Timeline defaults are HeroTimeline.luau's (outputs/research/styl-vfx/prototype/shared/HeroTimeline.luau).
Takes are peak-normalised first, so the gains read as relative levels. Writes OUT.wav (48 kHz 24-bit stereo) and
OUT.json (the layer map and per-window levels).
"""
import argparse
import json
import os
import sys

ap = argparse.ArgumentParser()
ap.add_argument("--libs", required=True)
ap.add_argument("--raw", required=True, help="the batch4c folder that holds the takes")
ap.add_argument("--beats", required=True)
ap.add_argument("--length", type=float, required=True)
ap.add_argument("--out", required=True)
args = ap.parse_args()
sys.path.insert(0, args.libs)
import numpy as np  # noqa: E402
import soundfile as sf  # noqa: E402
from scipy.signal import resample_poly  # noqa: E402
import pyloudnorm  # noqa: E402

SR = 48000
DEFAULTS = {
    "x": {"CrossAt": 0.06},
    "dash": {"Travel": 0.22},
    "ult": {"Charge": 1.2, "Collapse": 3.0, "CollapseLife": 0.6},
}

# Layers per move: (name, take, beat, offset from the beat (s), cut after the layer's start (s) or None, gain dB,
# fade in, fade out, role). Offsets put the take's own transient or peak on the beat (measured: onset and peak times
# of each take, scratchpad hero/measure.py).
LAYERS = {
    "x": [
        ("slash", "F01_jian_zip_shear_a_b", "start", -0.005, 0.50, -4.0, 0.0, 0.12,
         "crescent wipe: jian zip, transient at the slash's first frame (peak 0.005 s into the take)"),
        ("cross", "F04_counter_hit_sting_a", "CrossAt", -0.005, 0.45, -2.0, 0.0, 0.10,
         "the X lands: bright steel sting with a crunch under it, on the landing frame"),
        ("ink_tear", "E04_paper_tear_void_rift_a", "CrossAt", -0.164, None, -10.0, 0.01, 0.10,
         "the ink core thins and slides apart: paper tear, onset on the landing, peak about +0.24 s"),
        ("jade_rim", "E05_jade_wind_shimmer_b", "CrossAt", -0.04, 0.45, -13.0, 0.0, 0.15,
         "the jade rim outlives the core (GlowLife 0.32): a short glassy shimmer"),
    ],
    "dash": [
        ("push", "F12_dash_cloth_whip_b", "start", -0.05, None, -8.0, 0.01, 0.15,
         "push-off: boot scuff and cloth whip, peak just after the start"),
        ("tunnel", "F12_wind_blink_tunnel_b", "start", -0.005, 0.75, -4.0, 0.0, 0.30,
         "the wind tunnel: hollow crack on the start burst, rushing air over the travel"),
        ("rings", "E05_jade_wind_shimmer_a", "Travel", -0.111, 0.60, -12.0, 0.02, 0.20,
         "the rings bunch at the arrival: jade shimmer peaking on arrival"),
        ("arrive", "F12_gravel_skid_stomp_b", "Travel", -0.009, 0.55, -11.0, 0.0, 0.20,
         "arrival plant: a short skid on the end burst"),
    ],
    "ult": [
        ("charge_swirl", "F02_cyclone_double_whoosh_a", "Charge", -1.11, 1.11, -12.0, 0.30, 0.02,
         "the seal draws and the ribbons spiral in: a swirling wind that rises to its peak just before the eruption"),
        ("seal_snap", "E06_crimson_seal_snap_c", "Charge", -0.792, None, -4.0, 0.25, 0.10,
         "the seal's tension builds under the swirl and snaps on the eruption frame (take peak 0.792 s)"),
        ("erupt_boom", "F06_qi_palm_air_cannon_c", "Charge", -0.005, None, 0.0, 0.0, 0.20,
         "the pillar erupts: a pressure-wave boom with the burst and the shock ring"),
        ("strands", "F01_jian_whistle_flurry_b", "Charge", 0.03, None, -11.0, 0.0, 0.20,
         "blade strands in the pillar: whistling steel flurry just after the burst"),
        ("roar", "F09_tectonic_wave_ridge_loop_b", "Charge", 0.10, None, -15.0, 0.25, 0.50,
         "the steady roar under the pillar until it thins (cut at Collapse + 0.3 s)"),
        ("churn_a", "E06_bowed_metal_hit_accent_a", "Charge", 0.45, None, -14.0, 0.05, 0.30,
         "dark bowed metal churning in the pillar"),
        ("churn_b", "E06_bowed_metal_hit_accent_b", "Charge", 1.15, None, -15.0, 0.05, 0.30,
         "a second bowed-metal swell later in the roar"),
        ("collapse", "E06_bowed_metal_hit_accent_c", "Collapse", -0.008, None, -8.0, 0.0, 0.40,
         "the pillar thins: a dissonant metal scrape that falls away with it"),
        ("residue", "E01_ember_crackle_cool_a", "Collapse", 0.20, None, -15.0, 0.02, 0.30,
         "the dim lifts: a few cooling ember ticks"),
    ],
}

with open(args.beats, encoding="utf-8") as f:
    beats = json.load(f)
move = beats["move"]
tl = dict(DEFAULTS[move])
tl.update(beats.get("timeline", {}))
tl["start"] = 0.0
fires = [float(t) for t in beats["fires"]]


def cut_for(name, start_rel):
    # Layers whose end follows the timeline rather than the take.
    if move == "ult" and name == "roar":
        return tl["Collapse"] + 0.3 - start_rel
    return None


def find(take):
    for sub in ("", "raw1", "raw2"):
        p = os.path.join(args.raw, sub, take + ".mp3")
        if os.path.exists(p):
            return p
    raise FileNotFoundError(take)


def load(path):
    x, sr = sf.read(path, always_2d=True)
    if x.shape[1] == 1:
        x = np.repeat(x, 2, axis=1)
    if sr != SR:
        g = np.gcd(SR, sr)
        x = resample_poly(x, SR // g, sr // g, axis=0)
    return x / (np.abs(x).max() + 1e-12)


def fade(x, fin, fout):
    n = len(x)
    g = np.ones(n)
    a, b = min(n, int(fin * SR)), min(n, int(fout * SR))
    if a:
        g[:a] = np.linspace(0, 1, a) ** 2
    if b:
        g[n - b:] *= np.linspace(1, 0, b) ** 2
    return x * g[:, None]


n = int(round(args.length * SR))
mix = np.zeros((n, 2))
used = []
for name, take, beat, off, cut, gain, fin, fout, role in LAYERS[move]:
    x = load(find(take))
    start_rel = tl[beat] + off
    c = cut_for(name, start_rel) or cut
    if c is not None:
        x = x[: max(1, int(round(c * SR)))]
    x = fade(x, fin, fout) * 10 ** (gain / 20)
    for t0 in fires:
        at = int(round((t0 + start_rel) * SR))
        lo, hi = max(0, at), min(n, at + len(x))
        if hi > lo:
            mix[lo:hi] += x[lo - at: hi - at]
    used.append({"layer": name, "take": take + ".mp3", "beat": beat, "start_from_fire": round(start_rel, 3),
                 "cut_s": None if c is None else round(c, 3), "gain_db": gain, "role": role})

peak = np.abs(mix).max()
mix = np.tanh(mix / peak * 1.5) / np.tanh(1.5)
mix *= 10 ** (-1.0 / 20) / np.abs(mix).max()
lufs = pyloudnorm.Meter(SR).integrated_loudness(mix)
sf.write(args.out, mix.astype(np.float32), SR, subtype="PCM_24")


def win(a, b):
    seg = mix[int(max(0, a) * SR): int(min(n, b * SR))]
    return round(float(20 * np.log10(np.sqrt(np.mean(seg ** 2)) + 1e-9)), 1) if len(seg) else None


f0 = fires[0]
windows = {"x": [("slash 0..0.06", 0, 0.06), ("cross 0.06..0.2", 0.06, 0.2), ("tail 0.2..0.6", 0.2, 0.6)],
           "dash": [("travel 0..0.22", 0, 0.22), ("arrive 0.22..0.4", 0.22, 0.4), ("tail 0.4..0.75", 0.4, 0.75)],
           "ult": [("charge 0..0.8", 0, 0.8), ("charge end 0.8..1.2", 0.8, 1.2), ("erupt 1.2..1.5", 1.2, 1.5),
                   ("roar 1.5..3.0", 1.5, 3.0), ("collapse 3.0..3.6", 3.0, 3.6), ("after 3.6..4.2", 3.6, 4.2)]}[move]
report = {"move": move, "fires": fires, "timeline": tl, "length_s": args.length, "sample_rate": SR,
          "integrated_lufs": round(float(lufs), 1),
          "rms_db_first_fire": {k: win(f0 + a, f0 + b) for k, a, b in windows},
          "layers": used}
with open(os.path.splitext(args.out)[0] + ".json", "w", encoding="utf-8") as f:
    json.dump(report, f, indent=2)
print(move, json.dumps(report["rms_db_first_fire"]), "LUFS", report["integrated_lufs"])

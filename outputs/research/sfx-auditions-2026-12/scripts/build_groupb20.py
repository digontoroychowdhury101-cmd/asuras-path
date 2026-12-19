"""Group B audition set, 20 Dec 2026: copies of already-made takes (bytes unchanged) plus two Skarn edits, measured.

Usage: python -I build_groupb20.py --libs <dir with numpy, soundfile, pyloudnorm, scipy>
Writes auditions/groupb20/: the files, metrics.json, manifest.csv, files.sha256. No generation, no re-encode of a copy.
"""
import argparse, csv, hashlib, json, os, shutil, sys

ap = argparse.ArgumentParser()
ap.add_argument("--libs", required=True)
args = ap.parse_args()
sys.path.insert(0, os.path.abspath(args.libs))
import numpy as np, soundfile as sf, pyloudnorm as pn
from scipy.signal import lfilter, resample_poly

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)  # outputs/research/sfx-auditions-2026-12
AUD = os.path.join(ROOT, "auditions")
OUT = os.path.join(AUD, "groupb20")
DEV = os.path.join(ROOT, "..", "asuras-path-development", "audio")
ST = os.path.join(ROOT, "stingers")
LEADS = json.load(open(os.path.join(ST, "leads.json")))

files = []  # (group, dest, src, note)
for s, picked in (("RockGrow", "a"), ("RipHeave", "b"), ("BoulderBurst", "c"), ("HammerBite", "b")):
    for t in "abc":
        files.append(("cairn", f"Cairn_{s}_{t}.ogg", os.path.join(AUD, "cairnrock", f"Cairn_{s}_{t}.ogg"),
                      "measured pick, agy ranked first 10 Dec" if t == picked else ""))
for name in sorted(os.listdir(ST)):
    if name.endswith(".mp3"):
        key = name.split("_", 1)[1].rsplit("_", 1)[0]
        take = name.rsplit("_", 1)[1][0]
        files.append(("stinger", name, os.path.join(ST, name), "lead.py pick" if LEADS.get(key, {}).get("pick") == take else ""))
for sub in ("preroll", "joined"):
    for name in sorted(os.listdir(os.path.join(ST, sub))):
        files.append(("stinger", name, os.path.join(ST, sub, name), sub))
files += [
    ("monk", "Monk_Sighted_tagged_norm.mp3", os.path.join(DEV, "auditions", "monk_george_q5_tagged_norm.mp3"), "candidate, tagged take level-matched"),
    ("monk", "Monk_Sighted_LIVE.mp3", os.path.join(DEV, "normalised", "voice_v2", "monk_sighted.mp3"), "live Bark_Monk_Sighted, reference"),
    ("monk", "Monk_Falls_LIVE.mp3", os.path.join(DEV, "normalised", "voice_v2", "monk_falls.mp3"), "live Bark_Monk_Falls, reference"),
]
S2 = os.path.join(AUD, "skarn2")
for name, note in (("Skarn_PostureGroan_b", "v1 pick"), ("Skarn_PostureGroanV2_b", "held pick (orchestrator 11 Dec)"),
                   ("Skarn_DeathCry_a", "measured pick"), ("Skarn_DeathCry_b", ""),
                   ("Skarn_DeathblowCry_a", "agy: usable, clean"), ("Skarn_DeathblowCry_b", "held pick")):
    files.append(("skarn", name + ".ogg", os.path.join(S2, name + ".ogg"), note))


def sha(p):
    return hashlib.sha256(open(p, "rb").read()).hexdigest()


def peaking(x, sr, f0, q, gain_db):
    """RBJ peaking EQ."""
    a = 10 ** (gain_db / 40); w = 2 * np.pi * f0 / sr; al = np.sin(w) / (2 * q)
    b = [1 + al * a, -2 * np.cos(w), 1 - al * a]; den = [1 + al / a, -2 * np.cos(w), 1 - al / a]
    return lfilter(np.array(b) / den[0], np.array(den) / den[0], x, axis=0)


def tpeak_db(x):
    return 20 * np.log10(max(np.abs(resample_poly(x, 4, 1, axis=0)).max(), 1e-12))


def lufs(x, sr):
    n = int(0.4 * sr) + 1
    y = x if len(x) >= n else np.vstack([x, np.zeros((n - len(x), x.shape[1]))])
    return float(pn.Meter(sr).integrated_loudness(y))


def write_ogg(path, y, sr):
    if os.path.exists(path):  # Vorbis encodes differ run to run; keep the bytes agy heard and the ask lists
        return
    with sf.SoundFile(path, "w", sr, y.shape[1], format="OGG", subtype="VORBIS") as f:
        f.write(np.clip(y, -1, 1).astype(np.float32))


os.makedirs(OUT, exist_ok=True)
for g, dest, src, note in files:
    shutil.copyfile(src, os.path.join(OUT, dest))

# Edit 1: PostureGroanV2 b, the human layer buried lower (agy 11 Dec): cut the voice band, then match the source's loudness
# with the true peak no higher than the source's.
x, sr = sf.read(os.path.join(S2, "Skarn_PostureGroanV2_b.ogg"), always_2d=True, dtype="float64")
y = peaking(peaking(x, sr, 1000, 0.8, -6.0), sr, 2500, 1.0, -4.0)
y *= min(10 ** ((lufs(x, sr) - lufs(y, sr)) / 20), 10 ** ((tpeak_db(x) - tpeak_db(y)) / 20))
write_ogg(os.path.join(OUT, "Skarn_PostureGroanV2_b_bury.ogg"), y, sr)
files.append(("skarn", "Skarn_PostureGroanV2_b_bury.ogg", "edit", "V2 b, 1 kHz -6 dB and 2.5 kHz -4 dB, level-matched"))

# Edit 2: DeathblowCry b, the growl tail faded (planned trim): cosine fade from 0.98 s (after the bounce at file 0.94 s) to the end.
x, sr = sf.read(os.path.join(S2, "Skarn_DeathblowCry_b.ogg"), always_2d=True, dtype="float64")
i0 = int(0.98 * sr); n = len(x) - i0
x[i0:] *= (0.5 * (1 + np.cos(np.linspace(0, np.pi, n))))[:, None]
write_ogg(os.path.join(OUT, "Skarn_DeathblowCry_b_fade.ogg"), x, sr)
files.append(("skarn", "Skarn_DeathblowCry_b_fade.ogg", "edit", "b, cosine fade 0.98 s to end (growl tail)"))

# Edits 3-4 (agy, 20 Dec): trim leading time off two picks, with an 8 ms fade-in.
for g, src, dest, cut, note in (
        ("monk", "Monk_Sighted_tagged_norm.mp3", "Monk_Sighted_tagged_trim.ogg", 0.20, "tagged take, first 200 ms cut (agy)"),
        ("stinger", "12_Stinger_Intro_Shen_b.mp3", "12_Stinger_Intro_Shen_b_trim.ogg", 0.45, "b, first 450 ms of lead cut (agy)")):
    x, sr = sf.read(os.path.join(OUT, src), always_2d=True, dtype="float64")
    y = x[int(cut * sr):].copy(); nf = int(0.008 * sr)
    y[:nf] *= np.linspace(0, 1, nf)[:, None]
    write_ogg(os.path.join(OUT, dest), y, sr)
    files.append((g, dest, "edit", note))

rows = []
for g, dest, src, note in files:
    p = os.path.join(OUT, dest)
    x, sr = sf.read(p, always_2d=True, dtype="float64")
    m = np.abs(x).max(axis=1); mx = m.max()
    rows.append({"group": g, "file": dest, "note": note, "len_s": round(len(x) / sr, 3),
                 "onset_ms": round(1000 * int(np.argmax(m >= 0.25 * mx)) / sr), "peak_ms": round(1000 * int(np.argmax(m)) / sr),
                 "lufs": round(lufs(x, sr), 1), "tpeak_db": round(tpeak_db(x), 1), "sha256": sha(p),
                 "source": "edit" if src == "edit" else os.path.relpath(src, ROOT).replace("\\", "/")})
    if src != "edit":
        assert rows[-1]["sha256"] == sha(src), dest  # copies are byte-identical
json.dump(rows, open(os.path.join(OUT, "metrics.json"), "w"), indent=1)
with open(os.path.join(OUT, "manifest.csv"), "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0])); w.writeheader(); w.writerows(rows)
with open(os.path.join(OUT, "files.sha256"), "w", newline="\n") as f:
    f.writelines(f"{r['sha256']}  {r['file']}\n" for r in rows)
print(len(rows), "files")
for r in rows:
    print(f"{r['group']:8} {r['file']:44} {r['len_s']:6} on {r['onset_ms']:5} pk {r['peak_ms']:5} {r['lufs']:6} {r['tpeak_db']:5} {r['note']}")

"""Measure each stinger take's lead (file start to its main hit) and pick a take per stinger.

python -I lead.py LIBS RAW_DIR OUT_JSON

RAW_DIR holds NN_Stinger_Name_a.mp3 (b, c...). The intended hit time in the clip comes from AUDIO_PROMPTS 3C. The main
hit is the first onset (positive spectral flux peak, 10 ms hop) whose next 150 ms reaches within 3 dB of the take's
loudest 10 ms; `lead_s` is that time and the cue fires at `shape time - lead_s`. `shape` says whether the take builds
to its hit ("riser": lead at least half the intended time) or opens on it ("front-loaded"). Pick: the take whose hit is
nearest the intended time, ties (within 30 ms) broken by the hit's prominence over the 0.3 s before it. A pick more
than 0.25 s off is flagged.
"""
import glob
import hashlib
import json
import os
import re
import sys

sys.path.insert(0, sys.argv[1])
import numpy as np  # noqa: E402
import pyloudnorm as pyln  # noqa: E402
import soundfile as sf  # noqa: E402
from scipy.signal import stft  # noqa: E402

RAW, OUT = sys.argv[2], sys.argv[3]
INTENDED = {
    "Stinger_Intro_Shen": 1.65, "Stinger_Intro_Baize": 1.40, "Stinger_Intro_Titan": 1.50, "Stinger_Intro_Wu": 1.40,
    "Stinger_Intro_Twins": 1.40, "Stinger_Intro_Wyrm": 1.20, "Stinger_Phase_Shen": 0.90, "Stinger_Phase_Baize": 0.99,
    "Stinger_Phase_Wu": 0.55, "Stinger_Enrage_Twins": 0.80, "Stinger_Sig_Shen": 0.50, "Stinger_Sig_Baize": 0.74,
    "Stinger_Sig_Titan": 0.50, "Stinger_Sig_Wu": 0.50, "Stinger_Sig_Bull": 0.60, "Stinger_Sig_Wyrm": 0.80,
    "Stinger_Ult_Supernova": 4.70, "Stinger_Ult_BlazingSun": 5.10, "Stinger_Deathblow": 0.04,
    "Stinger_SignatureFinisher": 0.04, "Stinger_BossVictory": 0.04, "Stinger_MinibossReward": 0.00,
}
res = {}
for f in sorted(glob.glob(os.path.join(RAW, "*.mp3"))):
    m = re.match(r"(\d+)_(Stinger_\w+?)_([a-z])\.mp3$", os.path.basename(f))
    if not m:
        continue
    sid, take = m[2], m[3]
    x, sr = sf.read(f, always_2d=True)
    mono = x.mean(1)
    hop = int(0.010 * sr)
    _, _, Z = stft(mono, sr, nperseg=4 * hop, noverlap=3 * hop)
    S = np.log1p(np.abs(Z))
    flux = np.concatenate([[0], np.maximum(0, np.diff(S, axis=1)).sum(0)])
    t = np.arange(len(flux)) * hop / sr
    env = np.array([np.sqrt(np.mean(mono[i:i + hop] ** 2)) for i in range(0, len(mono) - hop + 1, hop)])
    want = INTENDED[sid]
    top = 20 * np.log10(env.max() + 1e-9)
    thr = np.percentile(flux, 75)
    peaks = [j for j in range(1, len(flux) - 1) if flux[j] >= flux[j - 1] and flux[j] >= flux[j + 1] and flux[j] > thr]
    loud = [j for j in peaks if 20 * np.log10(env[min(len(env) - 1, j):min(len(env), j + 15)].max() + 1e-9) >= top - 3]
    i = loud[0] if loud else int(np.argmax(env))
    hit = float(t[i])
    k = min(len(env) - 1, int(round(hit * sr / hop)))
    after = 20 * np.log10(env[k:k + 10].max() + 1e-9)
    before = 20 * np.log10(np.sqrt(np.mean(env[max(0, k - 30):max(1, k)] ** 2)) + 1e-9)
    lufs = float(pyln.Meter(sr).integrated_loudness(x)) if len(mono) > 0.4 * sr else None
    res.setdefault(sid, {"intended_hit_s": want, "takes": {}})["takes"][take] = {
        "file": os.path.basename(f), "length_s": round(len(mono) / sr, 3), "lead_s": round(hit, 3),
        "off_s": round(hit - want, 3), "shape": "riser" if (want >= 0.3 and hit >= 0.5 * want) else ("opens on the hit" if want < 0.3 else "front-loaded"), "peak_s": round(float(np.argmax(env) * hop / sr), 3),
        "prominence_db": round(after - before, 1), "lufs": None if lufs is None else round(lufs, 1),
        "sha256": hashlib.sha256(open(f, "rb").read()).hexdigest()}
for sid, r in res.items():
    tk = r["takes"]
    best = min(tk, key=lambda k: (round(abs(tk[k]["off_s"]) / 0.03), -tk[k]["prominence_db"]))
    r["pick"] = best
    r["lead_s"] = tk[best]["lead_s"]
    r["flag"] = "hit more than 0.25 s from the intended time" if abs(tk[best]["off_s"]) > 0.25 else None
    r["shape"] = tk[best]["shape"]
    print("%-26s want %5.2f  pick %s lead %5.2f (off %+.2f, %-16s prom %5.1f dB, %5.1f LUFS)  others: %s%s" % (
        sid, r["intended_hit_s"], best, r["lead_s"], tk[best]["off_s"], tk[best]["shape"] + ",", tk[best]["prominence_db"],
        tk[best]["lufs"] or 0, " ".join("%s %.2f %s" % (k, v["lead_s"], v["shape"]) for k, v in tk.items() if k != best),
        "  FLAG" if r["flag"] else ""))
json.dump(res, open(OUT, "w", encoding="utf-8"), indent=1)

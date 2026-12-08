"""Build an offline pre-roll for each front-loaded stinger pick: a reversed swell of the take's own tail, a short gap,
then the pick unchanged (orchestrator's ruling, 9 Dec 02:07).

python -I preroll.py LIBS RAW_DIR LEADS_JSON OUT_DIR

Reads leads.json (lead.py) for each pick and its lead. Writes OUT_DIR/NN_Stinger_Name_pre.wav (24-bit, the take's rate)
and adds a "preroll" entry to each of the 11 stingers in leads.json: the new lead (file start to the hit) and how the
swell was made. Encode to .ogg with ffmpeg libvorbis. The pick stays as it is, beside the pre-roll version.

Swell: the pick's decay after its hit (from hit + 0.12 s), reversed so it rises into the gap. Each stinger gets its own
length (a share of the prompt's intended pre-hit time), curve exponent, colour (plain, a low-pass that opens as it
rises, or slowed and pitched down) and end level, so the eleven swells differ. A pick with its own pickup before the
hit (lead over 50 ms) starts 5 ms before its hit instead, so the gap sits right before the hit. The gap before the hit is the prompt's
(40 ms by default, 100 ms for Sig_Wu's vacuum, 150 ms for Sig_Bull's and Sig_Titan's low-end drop).
"""
import json
import os
import sys

sys.path.insert(0, sys.argv[1])
import numpy as np  # noqa: E402
import soundfile as sf  # noqa: E402
from scipy.signal import butter, resample_poly, sosfilt  # noqa: E402

RAW, LEADS, OUT = sys.argv[2], sys.argv[3], sys.argv[4]
os.makedirs(OUT, exist_ok=True)
leads = json.load(open(LEADS, encoding="utf-8"))
# stinger: (share of the intended pre-hit time, curve exponent, colour, swell end level vs the hit's peak dB, gap s)
PLAN = {
    "Stinger_Intro_Baize": (1.00, 2.6, "opening low-pass", -7.0, 0.04),
    "Stinger_Intro_Titan": (0.90, 1.6, "slowed", -5.0, 0.04),
    "Stinger_Intro_Wyrm": (0.75, 3.2, "plain", -6.0, 0.04),
    "Stinger_Phase_Shen": (1.00, 2.0, "slowed", -4.0, 0.04),
    "Stinger_Phase_Baize": (0.85, 3.0, "opening low-pass", -5.0, 0.04),
    "Stinger_Enrage_Twins": (0.70, 1.4, "plain", -4.5, 0.04),
    "Stinger_Sig_Shen": (1.00, 2.4, "plain", -6.5, 0.04),
    "Stinger_Sig_Titan": (0.80, 1.8, "slowed", -5.5, 0.15),
    "Stinger_Sig_Wu": (1.00, 2.8, "opening low-pass", -8.0, 0.10),
    "Stinger_Sig_Bull": (0.75, 2.2, "slowed", -5.0, 0.15),
    "Stinger_Sig_Wyrm": (0.90, 3.5, "plain", -6.0, 0.04),
}
for sid, (share, k, colour, end_db, gap) in PLAN.items():
    r = leads[sid]
    pick = r["takes"][r["pick"]]
    x, sr = sf.read(os.path.join(RAW, pick["file"]), always_2d=True)
    lead = pick["lead_s"]
    want_pre = r["intended_hit_s"]
    trimmed = 0.0
    if lead > 0.05:
        # The pick has its own pickup before the hit: the swell replaces it, so the gap sits right before the hit.
        trimmed = round(lead - 0.005, 3)
        x = x[int(round(trimmed * sr)):].copy()
        fi = int(0.003 * sr)
        x[:fi] *= np.linspace(0, 1, fi)[:, None]
        lead = 0.005
    swell_s = round(share * (want_pre - gap), 3)
    n = int(round(swell_s * sr))
    tail = x[int(round((lead + 0.12) * sr)):][::-1].copy()
    if colour == "slowed":
        tail = resample_poly(tail, 4, 3, axis=0)  # 1.33x longer, a fourth lower
    if len(tail) < n:
        tail = np.concatenate([np.zeros((n - len(tail), x.shape[1])), tail])
    sw = tail[-n:]
    t = np.linspace(0.0, 1.0, n)[:, None]
    if colour == "opening low-pass":
        # Opens from 250 Hz to the full band in eight steps.
        out = np.zeros_like(sw)
        edges = np.linspace(0, n, 9).astype(int)
        for i in range(8):
            fc = 250.0 * (sr / 2 / 1.05 / 250.0) ** (i / 7)
            seg = sosfilt(butter(2, min(fc, sr / 2 * 0.95), "lowpass", fs=sr, output="sos"), sw, axis=0)
            out[edges[i]:edges[i + 1]] = seg[edges[i]:edges[i + 1]]
        sw = out
    sw = sw * t ** k
    fo = int(0.008 * sr)
    sw[-fo:] *= np.linspace(1, 0, fo)[:, None]
    # Level: the swell's loudest 10 ms sits end_db under the hit's loudest 10 ms, so the hit stays the arrival.
    w = int(0.010 * sr)
    def rms10(a):
        m = a.mean(1)
        return max(np.sqrt(np.mean(m[i:i + w] ** 2)) for i in range(0, len(m) - w + 1, w)) + 1e-12
    sw *= rms10(x[:int((lead + 0.3) * sr)]) * 10 ** (end_db / 20) / rms10(sw)
    y = np.concatenate([sw, np.zeros((int(round(gap * sr)), x.shape[1])), x])
    peak = np.abs(y).max()
    if peak > 0.99:
        y *= 0.99 / peak
    name = pick["file"].rsplit("_", 1)[0] + "_pre"
    sf.write(os.path.join(OUT, name + ".wav"), y.astype(np.float32), sr, subtype="PCM_24")
    new_lead = round(swell_s + gap + lead, 3)
    r["preroll"] = {"file": name + ".ogg", "lead_s": new_lead, "swell_s": swell_s, "gap_s": gap, "curve_exponent": k,
                    "colour": colour, "end_level_db": end_db, "from_take": r["pick"], "pick_trimmed_before_hit_s": trimmed,
                    "method": "the pick's own decay after its hit (from +0.12 s), reversed, shaped, then the gap and the pick unchanged"}
    print("%-22s swell %.2f s  k %.1f  %-16s gap %3d ms  lead %.3f (was %.3f, intended %.2f)" % (
        sid, swell_s, k, colour, gap * 1000, new_lead, lead, want_pre))
json.dump(leads, open(LEADS, "w", encoding="utf-8"), indent=1)

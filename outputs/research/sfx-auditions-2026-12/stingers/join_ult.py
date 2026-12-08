"""Join a generated riser to each ultimate stinger's existing hit at the cue time (orchestrator's ruling, 9 Dec 02:07).

python -I join_ult.py LIBS RAW_DIR RISER_DIR LEADS_JSON OUT_DIR

For Stinger_Ult_Supernova (hit intended 4.70 s into the clip) and Stinger_Ult_BlazingSun (5.10 s). Reads leads.json (the
pick and its lead) and the two riser takes per ult (NN R_..._riser_a/b.mp3). Writes OUT_DIR/NN_Stinger_..._joined.wav and
a "joined" entry in leads.json. The pick stays as it is, beside the joined version.

SFX v3's risers peak 1.4 to 2.8 s in and fade, whatever the prompt says, so the build is two parts: the riser take with
the longer rise, kept to the end of its loud hold, then a reversed swell of the hit take's own tail that takes over
(equal-power crossfade over 0.6 s) and keeps climbing to the 50 ms silent gap. The hit follows from 5 ms before its
onset, so the hit lands at the intended time plus 5 ms. Levels: the riser's loudest 10 ms sits 7 dB under the hit's;
the swell is flattened and ramped in dB from the riser's level at the hand-over to 3 dB under the hit.
"""
import json
import os
import sys

sys.path.insert(0, sys.argv[1])
import numpy as np  # noqa: E402
import soundfile as sf  # noqa: E402
from scipy.signal import resample_poly  # noqa: E402

RAW, RIS, LEADS, OUT = sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5]
os.makedirs(OUT, exist_ok=True)
leads = json.load(open(LEADS, encoding="utf-8"))
GAP, XF = 0.05, 0.6


def load(path, sr_to):
    x, sr = sf.read(path, always_2d=True)
    if sr != sr_to:
        g = np.gcd(sr, sr_to)
        x = resample_poly(x, sr_to // g, sr // g, axis=0)
    return x


def env10(x, sr):
    m, w = x.mean(1), int(0.010 * sr)
    return np.array([np.sqrt(np.mean(m[i:i + w] ** 2)) for i in range(0, len(m) - w + 1, w)]) + 1e-12


for sid, tag in (("Stinger_Ult_Supernova", "28"), ("Stinger_Ult_BlazingSun", "29")):
    r = leads[sid]
    pick = r["takes"][r["pick"]]
    hit, sr = sf.read(os.path.join(RAW, pick["file"]), always_2d=True)
    lead = pick["lead_s"]
    hit = hit[int(round((lead - 0.005) * sr)):].copy() if lead > 0.005 else hit.copy()
    fi = int(0.003 * sr)
    hit[:fi] *= np.linspace(0, 1, fi)[:, None]
    hit_rms = env10(hit[:int(0.3 * sr)], sr).max()
    T = round(r["intended_hit_s"] - GAP, 3)
    best = None
    for take in ("a", "b"):
        rz = load(os.path.join(RIS, "%sR_%s_riser_%s.mp3" % (tag, sid, take)), sr)
        e = 20 * np.log10(env10(rz, sr))
        loud = np.where(e >= e.max() - 3)[0]
        hold_end = (loud[-1] + 1) * 0.010
        rise = float(np.argmax(e) * 0.010)
        if best is None or rise > best[1]:
            best = (take, rise, hold_end, rz)
    take, rise, hold_end, rz = best
    hold_end = min(hold_end, T - XF)
    R = rz[:int(round(hold_end * sr))].copy()
    R *= hit_rms * 10 ** (-7 / 20) / env10(R, sr).max()
    n = int(round(T * sr))
    build = np.zeros((n, hit.shape[1]))
    build[:len(R)] += R[:n]
    # Hand-over: the riser fades out over its last XF seconds while the reversed tail swell rises to the gap.
    a = len(R) - int(XF * sr)
    if a < len(R):
        t = np.linspace(0, np.pi / 2, len(R) - a)[:, None]
        build[a:len(R)] = R[a:] * np.cos(t)
    ls = n - a
    tail = hit[int(0.12 * sr):][::-1].copy()
    if len(tail) < ls:
        tail = np.concatenate([np.zeros((ls - len(tail), hit.shape[1])), tail])
    # The reversed tail's own level wanders (pulses, decay), so flatten it with a 50 ms smoothed envelope, then ramp it
    # in dB from the riser's level at the hand-over to 3 dB under the hit, steepening toward the end (no hole).
    S = tail[-ls:].copy()
    w = int(0.05 * sr)
    pw = np.convolve(S.mean(1) ** 2, np.ones(w) / w, mode="same")
    flat = np.sqrt(np.maximum(pw, (np.sqrt(pw.max()) * 0.05) ** 2))[:, None]
    S = S / flat * 0.5
    start_db = 20 * np.log10(np.sqrt(np.mean(R[max(0, a - int(0.1 * sr)):a].mean(1) ** 2)) + 1e-9)
    end_db = 20 * np.log10(hit_rms) - 3
    ramp = 10 ** ((start_db + (end_db - start_db) * np.linspace(0, 1, ls) ** 1.6) / 20)
    S = S / np.sqrt(np.mean(S.mean(1) ** 2) + 1e-12) * ramp[:, None]
    fi2 = int(XF * sr)
    S[:fi2] *= np.sin(np.linspace(0, np.pi / 2, fi2))[:, None]
    build[a:] += S
    fo = int(0.008 * sr)
    build[-fo:] *= np.linspace(1, 0, fo)[:, None]
    y = np.concatenate([build, np.zeros((int(round(GAP * sr)), hit.shape[1])), hit])
    peak = np.abs(y).max()
    if peak > 0.99:
        y *= 0.99 / peak
    name = pick["file"].rsplit("_", 1)[0] + "_joined"
    sf.write(os.path.join(OUT, name + ".wav"), y.astype(np.float32), sr, subtype="PCM_24")
    r["joined"] = {"file": name + ".ogg", "lead_s": round(T + GAP + 0.005, 3), "riser_take": take,
                   "riser_rise_s": round(rise, 2), "riser_kept_s": round(hold_end, 2), "handover_s": round(a / sr, 2),
                   "gap_s": GAP, "from_pick": r["pick"], "pick_trimmed_before_hit_s": round(max(0.0, lead - 0.005), 3),
                   "method": "riser take to the end of its loud hold, equal-power handover to a reversed swell of the hit's own tail, 50 ms silent gap, then the pick from 5 ms before its hit"}
    print("%-22s riser %s (rises to %.2f s, kept %.2f s), handover at %.2f s, gap %.2f, hit lead %.3f s (intended %.2f)" % (
        sid, take, rise, hold_end, a / sr, GAP, r["joined"]["lead_s"], r["intended_hit_s"]))
json.dump(leads, open(LEADS, "w", encoding="utf-8"), indent=1)

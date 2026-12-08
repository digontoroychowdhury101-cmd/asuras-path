"""Build seamless loop masters for the boss themes from their raw Music v2.5 takes.

python -I make_loops.py LIBS RAW_DIR OUT_DIR

For each take: the loop starts where the prompt's first section starts (after the intro), and spans a whole number of
bars at the prompt tempo (the measured tempos agree, tempo.py), ending before any fade-out. The exact end is then
searched within +-0.3 s of that bar line for the point whose lead-in best matches the lead-in to the loop start
(correlation of the 4 s spectral-flux envelope before each), so the beat carries across the seam even if the
generated tempo drifts slightly. The last 60 ms crossfade (equal power) into the audio just before the loop start, so
the wrap is continuous. Writes NAME_loop.wav (24-bit, the take's sample rate) and loops.json; encode to .ogg with ffmpeg libvorbis.
"""
import json
import os
import sys

sys.path.insert(0, sys.argv[1])
import numpy as np  # noqa: E402
import soundfile as sf  # noqa: E402
from scipy.signal import stft  # noqa: E402

RAW, OUT = sys.argv[2], sys.argv[3]
os.makedirs(OUT, exist_ok=True)
# Prompt tempo (BPM) and where the first section after the intro starts (AUDIO_PROMPTS 3A and 3B).
SPEC = {
    "BossMusic_GrandmasterShen": (96, 10.0), "BossMusic_SovereignWu": (80, 12.0), "BossMusic_TwinSentinels": (120, 8.0),
    "BossMusic_SlumberingTitan": (64, 15.0), "BossMusic_VenerableBaize": (100, 9.6), "BossMusic_AzureWyrm": (128, 15.0),
    "BossMusic_Miniboss": (90, 16.0), "BossMusic_GrandmasterShen_P2": (96, 10.0), "BossMusic_VenerableBaize_P2": (100, 9.6),
    "BossMusic_SovereignWu_P2": (80, 12.0), "BossMusic_TwinSentinels_P2": (120, 8.0),
}
XF = 0.060
report = {}
for name, (bpm, a) in SPEC.items():
    x, sr = sf.read(os.path.join(RAW, name + ".mp3"), always_2d=True)
    m = x.mean(1)
    dur = len(m) / sr
    # Fade-out: the end of usable music is the last second whose RMS is within 8 dB of the body.
    sec = int(sr)
    r = np.array([20 * np.log10(np.sqrt(np.mean(m[i:i + sec] ** 2)) + 1e-9) for i in range(0, len(m) - sec, sec)])
    body = np.median(r[int(a):])
    loud = np.where(r >= body - 8)[0]
    usable = min(dur, (loud[-1] + 1) if len(loud) else dur)
    fade = usable < dur - 1.0
    bar = 4 * 60 / bpm
    k = int((usable - a - 0.3) // bar)
    nominal = a + k * bar
    # Spectral-flux envelope for the seam search.
    _, _, Z = stft(m, sr, nperseg=2048, noverlap=1536)
    hop = 512 / sr
    S = np.log1p(np.abs(Z))
    flux = np.concatenate([[0], np.maximum(0, np.diff(S, axis=1)).sum(0)])
    W = int(4.0 / hop)
    ia = int(a / hop)
    ref = flux[ia - W:ia]
    ref = (ref - ref.mean()) / (ref.std() + 1e-9)
    best, bb = -2.0, nominal
    for d in np.arange(-0.3, 0.3001, hop):
        b = nominal + d
        ib = int(b / hop)
        if ib > len(flux) or b > usable:
            continue
        seg = flux[ib - W:ib]
        seg = (seg - seg.mean()) / (seg.std() + 1e-9)
        c = float(np.mean(ref * seg))
        if c > best:
            best, bb = c, b
    # A weak match (sparse, rubato pieces) is not evidence of a better seam: keep the exact bar line then.
    trusted = best >= 0.3
    if not trusted:
        bb = nominal
    s0, s1 = int(round(a * sr)), int(round(bb * sr))
    y = x[s0:s1].copy()
    n = int(XF * sr)
    t = np.linspace(0, np.pi / 2, n)[:, None]
    y[-n:] = y[-n:] * np.cos(t) + x[s0 - n:s0] * np.sin(t)
    jump = float(np.abs(y[-1] - y[0]).max())
    # libsndfile 1.2.2 here crashes writing long Vorbis files, so write a 24-bit WAV; ffmpeg (libvorbis) encodes the .ogg.
    sf.write(os.path.join(OUT, name + "_loop.wav"), y.astype(np.float32), sr, subtype="PCM_24")
    report[name] = {"bpm": bpm, "bar_s": round(bar, 4), "take_s": round(dur, 2), "fade_out": bool(fade),
                    "usable_until_s": round(float(usable), 2), "loop_start_s": a, "loop_end_s": round(float(bb), 4),
                    "bars": k, "end_shift_from_bar_line_s": round(float(bb - nominal), 4), "seam_match": round(best, 3), "seam_from": "flux match" if trusted else "bar line (match too weak)",
                    "loop_s": round(float(bb - a), 3), "crossfade_s": XF, "wrap_jump_after": round(jump, 4)}
    print("%-30s %5.1fs take  fade=%-5s usable %6.2f  loop %5.2f..%6.2f (%2d bars, shift %+.3f)  match %.2f  jump %.3f" % (
        name, dur, fade, usable, a, bb, k, bb - nominal, best, jump))
with open(os.path.join(OUT, "loops.json"), "w", encoding="utf-8") as f:
    json.dump(report, f, indent=1)

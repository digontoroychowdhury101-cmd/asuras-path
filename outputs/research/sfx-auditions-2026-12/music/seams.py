"""Score each boss-music loop seam against the take's own bar changes, fix weak seams, and set per-track gains.

python -I seams.py LIBS RAW_DIR LOOP_DIR

Reads loops.json from make_loops.py. Called once after make_loops.py; rewrites changed NAME_loop.wav files and
loops.json (seam percentile, loudness and gain fields). Encode changed loops to .ogg with ffmpeg libvorbis afterwards.

Seam score (orchestrator, 9 Dec 01:46). A junction is the beat before and the beat after a cut. Its score is
  chroma distance (1 - cosine of the two beats' mean pitch-class profiles)
  + spectral flux (mean absolute change between the two beats' mean log-magnitude spectra),
each z-scored over every bar line inside the take's loop region. The wrap (loop end -> loop start, read from the
loop file itself, crossfade included) is scored the same way. A wrap at or under the take's 75th percentile sounds
like an ordinary bar change and is kept. Above it, each loop length within +-2 bars (ending before any fade) is
built as make_loops.py builds it and the lowest-scoring one in range is kept. If none is in range, a one-beat
crossfade ending on the loop-start downbeat is tried. If that is still out of range, later loop starts on the bar
grid are tried (loops of 64 s or more): the longest at or under the median wins, else the lowest in range. If none,
the one-beat crossfade stays.

Gain: every loop to -16 LUFS integrated; phase-2 tracks to -15 LUFS (1 dB hotter, so the phase change lifts).
Sound.Volume is given against BossMusic's current level, 0.38 for a -16 LUFS track.
"""
import json
import os
import sys

sys.path.insert(0, sys.argv[1])
import numpy as np  # noqa: E402
import pyloudnorm as pyln  # noqa: E402
import soundfile as sf  # noqa: E402
from scipy.signal import stft  # noqa: E402

RAW, LOOPS = sys.argv[2], sys.argv[3]
REPORT = os.path.join(LOOPS, "loops.json")
with open(REPORT, encoding="utf-8") as f:
    report = json.load(f)
XF = 0.060
MIN_LOOP = 64.0
TARGET, TARGET_P2, VOL_AT_TARGET = -16.0, -15.0, 0.38
PC = None


def beat_feats(seg, sr):
    global PC
    _, _, Z = stft(seg, sr, nperseg=4096, noverlap=3072)
    mag = np.abs(Z)
    if PC is None or PC[0] != (sr, mag.shape[0]):
        fr = np.fft.rfftfreq(4096, 1 / sr)
        ok = (fr >= 80) & (fr <= 5000)
        pc = np.full(len(fr), -1)
        pc[ok] = (np.round(12 * np.log2(fr[ok] / 440.0)).astype(int) + 9) % 12
        PC = ((sr, mag.shape[0]), pc)
    pc = PC[1]
    m = mag.mean(1)
    chroma = np.array([m[pc == k].sum() for k in range(12)])
    return chroma / (np.linalg.norm(chroma) + 1e-12), np.log1p(mag).mean(1)


def raw_terms(before, after, sr):
    cb, lb = beat_feats(before, sr)
    ca, la = beat_feats(after, sr)
    return 1.0 - float(cb @ ca), float(np.mean(np.abs(la - lb)))


def flux_env(m, sr):
    _, _, Z = stft(m, sr, nperseg=2048, noverlap=1536)
    S = np.log1p(np.abs(Z))
    return np.concatenate([[0], np.maximum(0, np.diff(S, axis=1)).sum(0)]), 512 / sr


def seam_end(flux, hop, a, nominal, usable):
    """make_loops.py's end search: +-0.3 s around the bar line, by the 4 s flux lead-in; bar line if weak."""
    W, ia = int(4.0 / hop), int(a / hop)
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
    return (bb, best, True) if best >= 0.3 else (nominal, best, False)


def build(x, sr, a, end, xf):
    s0, s1 = int(round(a * sr)), int(round(end * sr))
    y = x[s0:s1].copy()
    n = int(xf * sr)
    t = np.linspace(0, np.pi / 2, n)[:, None]
    y[-n:] = y[-n:] * np.cos(t) + x[s0 - n:s0] * np.sin(t)
    return y


for name, r in report.items():
    x, sr = sf.read(os.path.join(RAW, name + ".mp3"), always_2d=True)
    m = x.mean(1)
    a, bar, usable, k = r["loop_start_s"], r["bar_s"], r["usable_until_s"], r["bars"]
    beat = bar / 4
    nb = int(round(beat * sr))
    # The take's own bar changes inside the loop region set the scale.
    lines = np.arange(a + bar, usable - beat, bar)
    terms = np.array([raw_terms(m[int(b * sr) - nb:int(b * sr)], m[int(b * sr):int(b * sr) + nb], sr) for b in lines])
    mu, sd = terms.mean(0), terms.std(0) + 1e-12
    pop = ((terms - mu) / sd).sum(1)
    p50, p75, p90 = (float(np.percentile(pop, q)) for q in (50, 75, 90))

    def score(y):
        mono = y.mean(1)
        c, fl = raw_terms(mono[-nb:], mono[:nb], sr)
        return float(((np.array([c, fl]) - mu) / sd).sum()), c, fl

    def pct(s):
        return round(100.0 * float(np.mean(pop <= s)), 1)

    y = sf.read(os.path.join(LOOPS, name + "_loop.wav"), always_2d=True)[0]
    s_before = score(y)[0]
    action, tried = "kept (at or under the 75th percentile)", []
    if s_before > p75:
        flux, hop = flux_env(m, sr)
        best = None
        for dk in (-2, -1, 1, 2):
            kk = k + dk
            nominal = a + kk * bar
            if nominal > usable - 0.3 or kk < 8:
                continue
            end, match, trusted = seam_end(flux, hop, a, nominal, usable)
            yy = build(x, sr, a, end, XF)
            s = score(yy)[0]
            tried.append({"bars": kk, "end_s": round(float(end), 4), "score": round(s, 3), "percentile": pct(s)})
            if s <= p75 and (best is None or s < best[0]):
                best = (s, kk, end, match, trusted, yy)
        moved = beatxf = None
        if not best:
            # The orchestrator's fallback, tried before moving the start because it keeps the whole loop.
            yy = build(x, sr, a, r["loop_end_s"], beat)
            s = score(yy)[0]
            tried.append({"crossfade_s": round(beat, 4), "score": round(s, 3), "percentile": pct(s)})
            if s <= p75:
                beatxf = yy
        if not best and beatxf is None:
            # The prompt's first section can differ from where the take ends up (a quiet opening against a full
            # close). Try later starts on the bar grid with any end, loops of at least MIN_LOOP s: ranked on the raw
            # junctions, the best few built and scored as files; keep the longest loop at or under the median,
            # else the lowest at or under the 75th percentile.
            starts = [a] + list(lines)
            SA = [beat_feats(m[int(st * sr):int(st * sr) + nb], sr) for st in starts]
            BE = [beat_feats(m[int(en * sr) - nb:int(en * sr)], sr) for en in lines]
            ranked = []
            for i, st in enumerate(starts):
                for j, en in enumerate(lines):
                    if en - st >= MIN_LOOP:
                        c = 1 - float(BE[j][0] @ SA[i][0])
                        fl = float(np.mean(np.abs(SA[i][1] - BE[j][1])))
                        ranked.append((float(((np.array([c, fl]) - mu) / sd).sum()), st, en))
            ranked.sort()
            built = []
            for _, st, en in ranked[:12]:
                end, match, trusted = seam_end(flux, hop, st, en, usable)
                yy = build(x, sr, st, end, XF)
                s = score(yy)[0]
                tried.append({"start_s": round(float(st), 4), "end_s": round(float(end), 4), "score": round(s, 3), "percentile": pct(s)})
                if s <= p75:
                    built.append((s, st, end, match, trusted, yy))
            mid = [b for b in built if b[0] <= p50]
            if mid:
                moved = max(mid, key=lambda b: b[2] - b[1])
            elif built:
                moved = min(built, key=lambda b: b[0])
        if best:
            s, kk, end, match, trusted, y = best
            action = "length changed %d -> %d bars (its wrap is under the 75th percentile)" % (k, kk)
            r.update({"bars": kk, "loop_end_s": round(float(end), 4), "seam_match": round(match, 3),
                      "seam_from": "flux match" if trusted else "bar line (match too weak)",
                      "end_shift_from_bar_line_s": round(float(end - (a + kk * bar)), 4), "loop_s": round(float(end - a), 3)})
        elif beatxf is not None:
            y = beatxf
            r["crossfade_s"] = round(beat, 4)
            action = "no length within +-2 bars in range; crossfade lengthened to one beat on the downbeat (in range)"
        elif moved:
            s, st, end, match, trusted, y = moved
            kk = int(round((end - st) / bar))
            action = "no length within +-2 bars in range; loop start moved %.2f -> %.2f s (%d bars)" % (a, st, kk)
            r.update({"loop_start_s": round(float(st), 4), "bars": kk, "loop_end_s": round(float(end), 4),
                      "seam_match": round(match, 3), "seam_from": "flux match" if trusted else "bar line (match too weak)",
                      "end_shift_from_bar_line_s": round(float(end - (st + kk * bar)), 4), "loop_s": round(float(end - st), 3)})
        else:
            y = build(x, sr, a, r["loop_end_s"], beat)
            r["crossfade_s"] = round(beat, 4)
            action = "no length within +-2 bars scored in range; crossfade lengthened to one beat on the downbeat"
        r["wrap_jump_after"] = round(float(np.abs(y[-1] - y[0]).max()), 4)
        sf.write(os.path.join(LOOPS, name + "_loop.wav"), y.astype(np.float32), sr, subtype="PCM_24")
    s_after, c_after, fl_after = score(y)
    lufs = float(pyln.Meter(sr).integrated_loudness(y))
    target = TARGET_P2 if name.endswith("_P2") else TARGET
    gain = target - lufs
    r["seam_score"] = {
        "method": "chroma distance + spectral flux, one beat either side, z-scored over the take's bar lines",
        "bar_lines_scored": int(len(lines)), "bar_line_p50": round(p50, 3), "bar_line_p75": round(p75, 3),
        "bar_line_p90": round(p90, 3), "wrap_score_before": round(s_before, 3), "wrap_percentile_before": pct(s_before),
        "wrap_score": round(s_after, 3), "wrap_percentile": pct(s_after), "wrap_chroma_distance": round(c_after, 4),
        "wrap_spectral_flux": round(fl_after, 4), "action": action, "lengths_tried": tried}
    r["loudness"] = {"lufs": round(lufs, 2), "target_lufs": target, "gain_db": round(gain, 2),
                     "sound_volume": round(VOL_AT_TARGET * 10 ** (gain / 20), 3),
                     "sound_volume_reference": "0.38 for a -16 LUFS track (BossMusic's current BossDrone level)"}
    print("%-30s bars %3d  p75 %+.2f  wrap %+.2f (p%5.1f) -> %+.2f (p%5.1f)  %-12s  %6.2f LUFS  gain %+.2f dB  vol %.3f" % (
        name, len(lines), p75, s_before, pct(s_before), s_after, pct(s_after), action[:12], lufs, gain,
        r["loudness"]["sound_volume"]))
with open(REPORT, "w", encoding="utf-8") as f:
    json.dump(report, f, indent=1)

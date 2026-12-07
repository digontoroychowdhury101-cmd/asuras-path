"""Opening narration (7 Dec 2026): Lin's four prologue cards, normalised to sit with her dialogue lines.
Usage: python -I normalise_opening.py --libs DIR   (DIR has soundfile pyloudnorm numpy scipy lameenc)
Reads ../voice_opening/opening_1..4.mp3. Writes ./voice_opening/opening_1..4.mp3 and ./manifest_opening.csv.
Rule: Lin's recorded group gain from manifest.csv (+7.3 dB) on every take, so the narrator matches her in-game
level (about -20 LUFS), then normalise.py's look-ahead limiter at -2.0 dBFS. No trim, so the clip timings in
outputs/research/opening-voice/OPENING_VO.md hold for the raw and normalised files alike. Reuses normalise.py's
functions."""
import csv, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "normalise.py"), encoding="utf-8").read().split("JOBS = [")[0]
g = {"__file__": os.path.join(HERE, "normalise.py"), "__name__": "n"}
exec(compile(src, "normalise.py", "exec"), g)
load, encode, limit, lufs, peak_db, lin = g["load"], g["encode"], g["limit"], g["lufs"], g["peak_db"], g["lin"]

with open(os.path.join(HERE, "manifest.csv"), newline="") as f:
    lin_gains = {row["gain_db"] for row in csv.DictReader(f) if row["job"] == "Lin"}
assert len(lin_gains) == 1, f"Lin's rows should share one group gain, found {lin_gains}"
GAIN = float(lin_gains.pop())
CEILING, PEAK_MAX = -2.0, -1.5

rows = []
os.makedirs(os.path.join(HERE, "voice_opening"), exist_ok=True)
for n in range(1, 5):
    rel = f"voice_opening/opening_{n}.mp3"
    data, sr = load(os.path.join(g["ROOT"], rel))
    ceiling = CEILING
    for _ in range(6):
        out = os.path.join(HERE, rel)
        encode(limit(data * lin(GAIN), sr, ceiling), sr, out)
        back, bs = load(out)
        if peak_db(back) <= PEAK_MAX:
            break
        ceiling -= 0.3
    rows.append(dict(file=rel, seconds=round(len(back) / bs, 2), lufs_before=round(lufs(data, sr), 1),
                     peak_before=round(peak_db(data), 1), gain_db=GAIN, lufs_after=round(lufs(back, bs), 1),
                     peak_after=round(peak_db(back), 1)))
with open(os.path.join(HERE, "manifest_opening.csv"), "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys())); w.writeheader(); w.writerows(rows)
for r in rows:
    print(f"{r['file']:32s} {r['seconds']:5.2f}s {r['lufs_before']:6.1f} -> {r['lufs_after']:6.1f} LUFS  peak {r['peak_after']:5.1f}")

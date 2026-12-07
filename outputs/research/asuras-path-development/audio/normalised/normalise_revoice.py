"""Canon re-voices (8 Dec 2026): Lin's greeting (C9) and the Hermit's weakness line (C2 with C4), normalised to sit
with each speaker's other lines.
Usage: python -I normalise_revoice.py --libs DIR   (DIR has soundfile pyloudnorm numpy scipy lameenc)
Reads ../voice_revoice/<name>.mp3. Writes ./voice_revoice/<name>.mp3 and ./manifest_revoice.csv.
Rule, as normalise_opening.py: each speaker's recorded group gain from manifest.csv (Lin +7.3 dB, Hermit +5.1 dB),
then normalise.py's look-ahead limiter at -2.0 dBFS, lowered 0.3 dB a retry until the decoded peak is -1.5 dBFS or
lower. No trim. Reuses normalise.py's functions."""
import csv, os
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "normalise.py"), encoding="utf-8").read().split("JOBS = [")[0]
g = {"__file__": os.path.join(HERE, "normalise.py"), "__name__": "n"}
exec(compile(src, "normalise.py", "exec"), g)
load, encode, limit, lufs, peak_db, lin = g["load"], g["encode"], g["limit"], g["lufs"], g["peak_db"], g["lin"]

with open(os.path.join(HERE, "manifest.csv"), newline="") as f:
    manifest = list(csv.DictReader(f))
GAINS = {}
for job in ("Lin", "Hermit"):
    gains = {row["gain_db"] for row in manifest if row["job"] == job}
    assert len(gains) == 1, f"{job}'s rows should share one group gain, found {gains}"
    GAINS[job] = float(gains.pop())
CEILING, PEAK_MAX = -2.0, -1.5
CLIPS = [("Lin", "voice_revoice/lin_greeting_c9.mp3"), ("Hermit", "voice_revoice/hermit_weakness_c2.mp3")]

rows = []
os.makedirs(os.path.join(HERE, "voice_revoice"), exist_ok=True)
for job, rel in CLIPS:
    data, sr = load(os.path.join(g["ROOT"], rel))
    ceiling = CEILING
    for _ in range(6):
        out = os.path.join(HERE, rel)
        encode(limit(data * lin(GAINS[job]), sr, ceiling), sr, out)
        back, bs = load(out)
        if peak_db(back) <= PEAK_MAX:
            break
        ceiling -= 0.3
    rows.append(dict(job=job, file=rel, seconds=round(len(back) / bs, 2), lufs_before=round(lufs(data, sr), 1),
                     peak_before=round(peak_db(data), 1), gain_db=GAINS[job], lufs_after=round(lufs(back, bs), 1),
                     peak_after=round(peak_db(back), 1)))
with open(os.path.join(HERE, "manifest_revoice.csv"), "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys())); w.writeheader(); w.writerows(rows)
for r in rows:
    print(f"{r['file']:40s} {r['seconds']:5.2f}s {r['lufs_before']:6.1f} -> {r['lufs_after']:6.1f} LUFS  peak {r['peak_after']:5.1f}")

"""Final picks for the 17 Dec batch: trim late starts, then build the listening page and the upload hash list.

Reads work/sfx/gen17/final.json ({key: [take letters]}), takes auditions/dec17/<key>_<take>.ogg, and writes
auditions/dec17/final/<key>_<take>.ogg, final_picks.html (mp3 embedded, plays on a phone) and final_picks.sha256.
Impacts (Hit_, Block_, Skarn_Footfall, Skarn_LopeLand) must reach 25% of their peak within 15 ms: a later start is cut
to 3 ms before that point with a 3 ms fade-in, so nothing before the attack is kept.

    python -I outputs/research/sfx-auditions-2026-12/scripts/final_picks.py --libs DIR --picks work/sfx/gen17/final.json --dir outputs/research/sfx-auditions-2026-12/auditions/dec17
"""
import argparse, base64, hashlib, html, json, os, shutil, subprocess, sys, tempfile

ap = argparse.ArgumentParser()
ap.add_argument("--libs", required=True)
ap.add_argument("--picks", required=True)
ap.add_argument("--dir", required=True, help="auditions/dec17")
args = ap.parse_args()
sys.path.insert(0, args.libs)
import numpy as np, soundfile as sf

IMPACT = ("Hit_", "Block_", "Skarn_Footfall", "Skarn_LopeLand")
LIMIT_MS, LEAD_MS = 15.0, 3.0
GROUPS = ["Unarmed", "Jian", "Dao", "Guandao", "Odachi", "TwinDaggers", "ChainScythe", "WarFan", "Catalyst",
          "PrayerOfTheDefiled", "CalamityBoneCleaver", "HeavenPiercingGuandao", "MidnightScythe", "Skarn", "Body"]


def t25(x, sr):
    env = np.abs(x).max(axis=1)
    i = int(np.argmax(env >= 0.25 * env.max()))
    return i, 1000.0 * i / sr


def group(key):
    if key.startswith("Skarn_"): return "Skarn"
    parts = key.split("_")
    return parts[1] if len(parts) > 1 and parts[1] in GROUPS else "Body"


picks = json.load(open(args.picks, encoding="utf-8"))
out = os.path.join(args.dir, "final"); os.makedirs(out, exist_ok=True)
rows, sums = [], []
for key, takes in picks.items():
    for t in takes:
        name = f"{key}_{t}.ogg"
        x, sr = sf.read(os.path.join(args.dir, name), always_2d=True)
        i, ms = t25(x, sr)
        trimmed = key.startswith(IMPACT) and ms > LIMIT_MS
        if trimmed:
            lead = int(LEAD_MS * sr / 1000)
            x = x[max(0, i - lead):].copy()
            x[:lead] *= np.linspace(0.0, 1.0, lead)[:, None]
        if trimmed:
            sf.write(os.path.join(out, name), x, sr, format="OGG", subtype="VORBIS")
        else:  # untouched takes ship byte for byte: no second lossy encode, loops keep their seam
            shutil.copyfile(os.path.join(args.dir, name), os.path.join(out, name))
        y, _ = sf.read(os.path.join(out, name), always_2d=True)
        _, after = t25(y, sr)
        # self-check: every impact that ships starts inside the limit
        assert not key.startswith(IMPACT) or after <= LIMIT_MS, f"{name} still starts at {after:.1f} ms"
        sums.append(f"{hashlib.sha256(open(os.path.join(out, name), 'rb').read()).hexdigest()}  final/{name}")
        rows.append((group(key), key, t, ms, after, trimmed))
        print(f"{name:42s} t25 {ms:6.1f} -> {after:5.1f} ms {'TRIMMED' if trimmed else ''}")

open(os.path.join(args.dir, "final_picks.sha256"), "w", encoding="utf-8", newline="\n").write("\n".join(sums) + "\n")

parts = []
with tempfile.TemporaryDirectory() as tmp:
    for g in GROUPS:
        items = [r for r in rows if r[0] == g]
        if not items: continue
        parts.append(f"<h2>{html.escape(g)}</h2>")
        for _, key, t, *_ in items:
            mp3 = os.path.join(tmp, "a.mp3")
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", os.path.join(out, f"{key}_{t}.ogg"), "-b:a", "128k", mp3], check=True)
            b64 = base64.b64encode(open(mp3, "rb").read()).decode()
            label = key.replace("_", " ") + (f" ({t})" if len(picks[key]) > 1 else "")
            parts.append(f'<div class="row"><span>{html.escape(label)}</span>'
                         f'<audio controls preload="none" src="data:audio/mpeg;base64,{b64}"></audio></div>')
page = f"""<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Asura's Path: sound picks, 17 Dec</title><style>
body{{font:16px/1.4 system-ui,sans-serif;margin:0 auto;max-width:640px;padding:16px;background:#17140f;color:#eee6d8}}
h1{{font-size:20px}}h2{{font-size:17px;margin:22px 0 6px;color:#d9b77a}}
.row{{display:flex;flex-wrap:wrap;align-items:center;gap:8px;padding:6px 0;border-bottom:1px solid #2c271f}}
.row span{{flex:1 1 180px}}audio{{flex:1 1 240px;max-width:100%}}</style></head><body>
<h1>Sound picks for the upload question, 17 Dec</h1>
<p>One pick per sound, grouped by weapon. Skarn's steps keep several takes so the steps vary.</p>
{''.join(parts)}
</body></html>"""
open(os.path.join(args.dir, "final_picks.html"), "w", encoding="utf-8").write(page)
print(len(rows), "files;", sum(r[5] for r in rows), "trimmed")

"""Shuffled pairs for a fresh judge. python blind.py SHOTS.json RENDERS OUTDIR [seed]  -> OUTDIR/pair_01.png .. with A left and B right; the key goes to OUTDIR_key.json, outside the folder the judge sees."""
import json, os, random, sys; from PIL import Image, ImageDraw, ImageFont
J, R, O = sys.argv[1:4]; g = random.Random(int(sys.argv[4]) if len(sys.argv) > 4 else 11); S = [s["name"] for s in json.load(open(J))["shots"] if os.path.exists(os.path.join(R, s["name"] + "_new.png"))]; g.shuffle(S); os.makedirs(O, exist_ok=True); key = {}; f = ImageFont.truetype("arial.ttf", 26)
for i, n in enumerate(S):
    o = ["live", "new"]; g.shuffle(o); ims = [Image.open(os.path.join(R, "%s_%s.png" % (n, k))).convert("RGB") for k in o]; w, h = ims[0].size; I = Image.new("RGB", (2 * w + 10, h + 36), (15, 15, 18)); D = ImageDraw.Draw(I)
    for k in (0, 1): I.paste(ims[k], (k * (w + 10), 36)); D.text((k * (w + 10) + 8, 4), "AB"[k], fill="white", font=f)
    I.save(os.path.join(O, "pair_%02d.png" % (i + 1))); key["pair_%02d" % (i + 1)] = dict(shot=n, A=o[0], B=o[1])
json.dump(key, open(O.rstrip("/") + "_key.json", "w"), indent=1); print(len(S), "pairs")

"""Old beside new, one sheet per tag. python pair_sheet.py SHOTS_DIR/TAG.json RENDERS OUT.png"""
import json, os, sys; from PIL import Image, ImageDraw, ImageFont
J, R, OUT = sys.argv[1:4]; S = [s for s in json.load(open(J))["shots"] if os.path.exists(os.path.join(R, s["name"] + "_new.png"))]; f = ImageFont.truetype("arial.ttf", 22); w, h, pad = 720, 540, 34; n = (len(S) + 1) // 2; I = Image.new("RGB", (2 * (2 * w + 6) + 24, n * (h + pad + 6)), (18, 18, 20)); D = ImageDraw.Draw(I)
for i, s in enumerate(S):
    x0, y0 = i % 2 * (2 * w + 30), i // 2 * (h + pad + 6)
    for j, k in enumerate(("live", "new")): I.paste(Image.open(os.path.join(R, "%s_%s.png" % (s["name"], k))).convert("RGB").resize((w, h)), (x0 + j * (w + 6), y0 + pad)); D.text((x0 + j * (w + 6) + 8, y0 + 5), s["label"] + (": OLD" if j == 0 else ": NEW"), fill=(240, 240, 240), font=f)
I.save(OUT); print("sheet", len(S), "pairs", I.size)

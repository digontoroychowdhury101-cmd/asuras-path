"""Build two sheets from story_finds.py renders: the review sheet (box at 15 studs | model at 15 studs | close, named) and a blind
sheet for agy (model only, numbered in a shuffled order, no names). The 15-stud shots are 1920x1080 at Roblox's 70 degree FOV;
the middle 640x360 is cropped at 1:1, so the prop is the size it would be on a 1080p screen."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

CAP = Path(sys.argv[1])
OUT = Path(sys.argv[2])
names = ["Find_OssuaryLookout", "Find_WardenRopeWard", "Find_ScrapedStarChart", "Find_CompactBuyersTag", "Find_RingedScale"]
blind = [3, 0, 4, 1, 2]  # shuffled order for agy; the key is printed, not drawn
font = ImageFont.load_default(size=22)
CW, CH = 640, 360


def crop(p):
    im = Image.open(p).convert("RGB")
    w, h = im.size
    return im.crop(((w - CW) // 2, (h - CH) // 2, (w + CW) // 2, (h + CH) // 2))


def close(p):
    return Image.open(p).convert("RGB").resize((CW, CH))


def sheet(rows, cols, path, label):
    W, H = CW * cols, (CH + 34) * len(rows)
    sh = Image.new("RGB", (W, H), (24, 24, 26))
    d = ImageDraw.Draw(sh)
    for r, (title, ims) in enumerate(rows):
        y = r * (CH + 34)
        d.text((10, y + 6), title, fill=(230, 230, 230), font=font)
        for c, im in enumerate(ims):
            sh.paste(im, (c * CW, y + 34))
    sh.save(path, quality=90)
    print(label, path, sh.size)


rows = [(f"{n[5:]}   box at 15 studs | model at 15 studs (1:1 at 1080p, 70 deg FOV) | close", [crop(CAP / f"{n}_box15_full.png"),
        crop(CAP / f"{n}_model15_full.png"), close(CAP / f"{n}_close.png")]) for n in names]
sheet(rows, 3, OUT / "finds_review_sheet.jpg", "REVIEW")
rows = [(f"Prop {i + 1}   at 15 studs (1:1) | close", [crop(CAP / f"{names[k]}_model15_full.png"), close(CAP / f"{names[k]}_close.png")])
        for i, k in enumerate(blind)]
sheet(rows, 2, OUT / "finds_blind_sheet.jpg", "BLIND")
print("BLIND_KEY", {i + 1: names[k][5:] for i, k in enumerate(blind)})

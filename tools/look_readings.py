"""Readings for a look-test still (docs/reference/creator-videos-2026-12-10/02_world_look.md acceptance).

usage: python tools/look_readings.py still.jpg --lit x0,y0,x1,y1 --shade x0,y0,x1,y1
Prints mean luma (Rec.709, 0-255) and mean HSV saturation (0-255) of the whole frame, then the block's
lit and shade faces: luma, saturation, hue (degrees), and the shade/lit luma ratio.
"""
import argparse
import colorsys

from PIL import Image


def stats(img):
    px = list(img.get_flattened_data() if hasattr(img, "get_flattened_data") else img.getdata())
    n = len(px)
    luma = sum(0.2126 * r + 0.7152 * g + 0.0722 * b for r, g, b in px) / n
    sat = sum(colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)[1] for r, g, b in px) / n * 255
    mr, mg, mb = (sum(p[i] for p in px) / n for i in range(3))
    hue = colorsys.rgb_to_hsv(mr / 255, mg / 255, mb / 255)[0] * 360  # hue of the mean colour
    return luma, sat, hue


def box(s):
    x0, y0, x1, y1 = (int(v) for v in s.split(","))
    assert x1 > x0 and y1 > y0, "box must be x0,y0,x1,y1 with x1>x0, y1>y0"
    return x0, y0, x1, y1


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("still")
    ap.add_argument("--lit", type=box)
    ap.add_argument("--shade", type=box)
    a = ap.parse_args()
    img = Image.open(a.still).convert("RGB")
    luma, sat, _ = stats(img)
    print(f"frame  luma {luma:6.1f}  sat {sat:6.1f}")
    if a.lit and a.shade:
        ll, ls, lh = stats(img.crop(a.lit))
        sl, ss, sh = stats(img.crop(a.shade))
        print(f"lit    luma {ll:6.1f}  sat {ls:6.1f}  hue {lh:5.0f}")
        print(f"shade  luma {sl:6.1f}  sat {ss:6.1f}  hue {sh:5.0f}")
        print(f"shade/lit ratio {sl / ll:.2f}")


if __name__ == "__main__":
    main()

"""Draw section.json (from section.py): one PNG per plane, y forward to the right, z up, coloured by Jaw weight."""
import json, os, sys
from PIL import Image, ImageDraw
D = sys.argv[1]; j = json.load(open(os.path.join(D, "section.json")))
y0, y1, z0, z1 = j["box"]; S = 2400
for x, segs in j["sections"].items():
    im = Image.new("RGB", (S, int(S * (z1 - z0) / (y1 - y0))), (25, 25, 28)); d = ImageDraw.Draw(im)
    P = lambda y, z: ((y1 - y) / (y1 - y0) * S, (z1 - z) / (y1 - y0) * S)  # forward (-y) to the right
    for k in range(int((y1 - y0) / 0.02) + 1):
        gx = P(y0 + k * 0.02, 0)[0]; d.line([(gx, 0), (gx, im.height)], fill=(45, 45, 50))
    for s in segs:
        w = s[4]; d.line([P(s[0], s[1]), P(s[2], s[3])], fill=(int(60 + 195 * w), 80, int(255 - 195 * w)), width=3)
    for p, col in ((j["hinge"], (255, 255, 0)), (j["chin"], (0, 255, 0))):
        cx, cy = P(p[1], p[2]); d.ellipse([cx - 8, cy - 8, cx + 8, cy + 8], outline=col, width=3)
    d.text((10, 10), "x = %s  (grid 0.02; yellow hinge, green Jaw tail; red = Jaw weight)" % x, fill=(230, 230, 230))
    im.save(os.path.join(D, "section_x%s.png" % x))

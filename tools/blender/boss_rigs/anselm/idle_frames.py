"""review.py's frames under the names film_join.py wants. python idle_frames.py REVIEW_DIR FRAMES_DIR SCENE old|new"""
import glob, os, sys
from PIL import Image
D, OUT, SCENE, WHICH = sys.argv[1:]; os.makedirs(OUT, exist_ok=True)
for i, f in enumerate(sorted(glob.glob(D + "/f_*.png"))): Image.open(f).convert("RGB").save("%s/%s_%s_%03d.jpg" % (OUT, SCENE, WHICH, i), quality=93)
print("frames", SCENE, WHICH, i + 1)

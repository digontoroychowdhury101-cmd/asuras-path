"""Bake and validate some of Anselm's clips with the project's own solver and lay the results here. python idle_bake.py CLIP ..."""
import json, os, shutil, subprocess, sys
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../..")); OUT = ROOT + "/assets/animations/opening_cast/shen/"
r = subprocess.run([sys.executable, "-B", "-W", "ignore", "-u", ROOT + "/tools/animation/opening_cast/export.py", "shen", *sys.argv[1:]])
for n in sys.argv[1:]:
    shutil.copyfile(OUT + n + ".rbxmx", n + ".rbxmx"); shutil.copyfile(ROOT + "/work/opening_cast_bake/shen/" + n + ".json", n + ".json")
    e = json.load(open(OUT + "manifest.json"))["clips"][n]; print("CHECK", n, "problems:", e["problems"], json.dumps(e["validation"])[:1500])
sys.exit(0 if r.returncode in (0, 1) else r.returncode)

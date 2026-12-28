"""Plain Python scripts of ours on the cloud machine, which has numpy, scipy and Pillow. blender -b --factory-startup --python run_py.py -- LIST.txt WORKDIR OUTDIR
LIST.txt: one job a line, SCRIPT.py | arg | arg ...; paths are this PC's. A line '@put FILE | PATH' lays a file of WORKDIR at one of this PC's paths first (for read-only sources, which cannot be sent from their place). '@blender SCRIPT.py | args' runs a Blender script. Each runs in WORKDIR; files it makes or changes there come back in OUTDIR. The first failure ends the job; what was made so far still comes back.
Everything the scripts read must be sent with --send; WORKDIR counts as sent once files in it are."""
import bpy, os, shutil, subprocess, sys, tempfile, time
LIST, WORK, OUT = sys.argv[sys.argv.index("--") + 1:][:3]; ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../..")); os.makedirs(OUT, exist_ok=True); t0 = time.time()
if os.name != "nt": base = tempfile.mkdtemp(); shutil.copytree(ROOT, base + "/root", ignore=shutil.ignore_patterns("out", "__pycache__")); WORK = os.path.join(base, "root", os.path.relpath(os.path.abspath(WORK), ROOT)); ROOT = base + "/root"   # a copy: the cloud lane fails a job that changes what it was sent
if os.name != "nt":   # the scripts name their files by this PC's paths: make those paths lead here
    w = os.path.join(ROOT, ".claude/worktrees"); os.makedirs(w, exist_ok=True); os.path.lexists(w + "/friendly-meitner-835dc0") or os.symlink(ROOT, w + "/friendly-meitner-835dc0"); os.makedirs(WORK + "/C:/Users/disha", exist_ok=True); os.path.lexists(WORK + "/C:/Users/disha/AsurasPath") or os.symlink(ROOT, WORK + "/C:/Users/disha/AsurasPath")
files = lambda: {os.path.relpath(os.path.join(a, f), WORK): os.stat(os.path.join(a, f)).st_mtime_ns for a, d, fs in os.walk(WORK) if "C:" not in os.path.relpath(a, WORK) and "__pycache__" not in a and not os.path.abspath(a).startswith(os.path.abspath(OUT)) for f in fs}
old = files(); bad = 0; PY = sys.executable if os.name == "nt" and "python" in os.path.basename(sys.executable).lower() else "C:/Users/disha/AsurasPath/work/.venv/Scripts/python.exe" if os.name == "nt" else "python3"
from fnmatch import fnmatch; keep = [p.strip() for l in open(LIST, encoding="utf-8") if l.startswith("@keep") for p in l[5:].split("|")]   # "@keep PATTERN | PATTERN": only these come back
for line in open(LIST, encoding="utf-8"):
    if not line.strip() or line.startswith(("#", "@keep")): continue
    if line.startswith("@put"):
        f, to = [x.strip() for x in line[4:].split("|")]; to = to.replace("C:/Users/disha/AsurasPath", ROOT)
        if os.name != "nt": os.makedirs(os.path.dirname(to), exist_ok=True); shutil.copyfile(os.path.join(WORK, f), to)
        continue
    a = [x.strip() for x in line.split("|")]; bl = a[0].startswith("@blender"); a[0] = a[0].replace("@blender", "").strip(); r = subprocess.run([bpy.app.binary_path, "-b", "--factory-startup", "--python-exit-code", "3", "--python", a[0], "--", *a[1:]] if bl else [PY, "-B", "-W", "ignore", "-u", *a], cwd=WORK, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace"); print(r.stdout[-6000:]); print("--- PY %s %s: code %d, %.0f s" % (os.path.basename(a[0]), " ".join(a[1:]), r.returncode, time.time() - t0), flush=True)
    if r.returncode: bad = 1; break
for f, m in files().items():
    if old.get(f) != m and (not keep or any(fnmatch(f.replace(os.sep, "/"), p) for p in keep)): os.makedirs(os.path.dirname(os.path.join(OUT, f)) or ".", exist_ok=True); shutil.copyfile(os.path.join(WORK, f), os.path.join(OUT, f)); print("back:", f, os.path.getsize(os.path.join(OUT, f)))
print("RUN_PY done"); sys.exit(3 * bad)

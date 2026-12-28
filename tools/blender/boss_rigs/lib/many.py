"""Several Blender picture jobs after one start of the cloud machine.
blender -b --factory-startup --python many.py -- LIST.txt OUT1 [OUT2 ...]      python many.py LIST.txt OUT1 ... --dry   prints the paths, checks that all inputs exist
LIST.txt: one job a line, SCRIPT.py | arg | arg ...; {1}, {2} stand for OUT1, OUT2; a line that starts with # is skipped. Paths are this PC's full paths; every file and folder must also be sent with --send, every OUT given
with --out. The cloud keeps a worktree's files where the main folder has them, so that part of a path is dropped there. A failed job does not stop the rest, the last line counts them."""
import os, re, subprocess, sys, tempfile, time
DRY = "--dry" in sys.argv; A = [a for a in (sys.argv[1:] if DRY else sys.argv[sys.argv.index("--") + 1:]) if a != "--dry"]; S = os.path.dirname(os.path.abspath(__file__)); CLOUD = os.name != "nt" or os.environ.get("MANY_ROOT"); ROOT = os.environ.get("MANY_ROOT") or os.path.abspath(os.path.join(S, "../../../..")); bad = 0
real = lambda p: re.sub(r"C:/Users/disha/AsurasPath(/\.claude/worktrees/[^/]+)?", lambda m: ROOT.replace("\\", "/"), p) if CLOUD else p
for line in open(A[0], encoding="utf-8"):
    if not line.strip() or line.startswith("#"): continue
    a = [re.sub(r"\{(\d)\}", lambda m: A[int(m[1])], real(x.strip())) for x in line.split("|")]
    if DRY: miss = [x for x in a if "/" in x and x not in A[1:] and not os.path.exists(x)]; bad += bool(miss); print(a, "MISSING" if miss else "ok", miss); continue
    for i, x in enumerate(a[1:], 1):   # json files name maps by this PC's paths; the mended copy goes to a temporary folder, because the cloud lane fails a job that changes what it was sent
        if x.endswith(".json") and os.path.exists(x) and CLOUD:
            t = open(x, encoding="utf-8").read(); u = real(t)
            if u != t: a[i] = os.path.join(tempfile.mkdtemp(), os.path.basename(x)); open(a[i], "w", encoding="utf-8").write(u)
    import bpy; t0 = time.time(); r = subprocess.run([bpy.app.binary_path, "-b", "--factory-startup", "--python-exit-code", "3", "--python", a[0], "--"] + a[1:], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace"); bad += r.returncode != 0
    print("\n".join([l for l in r.stdout.splitlines() if l.strip()][-4 if not r.returncode else -14:])); print("--- %s: code %d, %.0f s" % (" | ".join(a[1:])[-90:], r.returncode, time.time() - t0), flush=True)
print("MANY done, %d failed" % bad); sys.exit(bad > 0 and 3)

"""Back up work that exists only on this PC. Usage: python tools/backup_local.py <dest folder> [only trees starting with, e.g. outputs]

Never deletes or changes a source file. Small files and sounds are copied; renders, exports and anything over
1 MB are hard-linked, which costs no space (Blender and git save to a new file, so an old link keeps the old version).
shortcut: one drive only, so this survives deletion but not a disk failure; copy <dest> to a second drive.
"""
import itertools, os, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

HOME = os.path.expanduser("~")
REPO = HOME + r"\AsurasPath"
SESS = HOME + r"\AppData\Local\Claude-Data\claude_pzs8sxrjxfjjc"
LINK = {".png", ".jpg", ".jpeg", ".mp4", ".mov", ".glb", ".fbx", ".obj", ".rbxlx", ".rbxl", ".rbxmx", ".npz",
        ".exr", ".jsonl", ".bin", ".tga", ".zip", ".blend1", ".gif", ".webm", ".exe", ".dll"}
TREES = [
    (REPO + r"\work", "work"),
    (REPO + r"\outputs\research\sfx-auditions-2026-12", r"outputs\sfx-auditions"),
    (REPO + r"\outputs\research\score-2026-12", r"outputs\score"),
    # .git/info/exclude hides these three from the loose-file step below, so they must be named here.
    (REPO + r"\outputs\concepts", r"outputs\concepts"),
    (REPO + r"\outputs\orchestration", r"outputs\orchestration"),
    (REPO + r"\outputs\world-2026-12", r"outputs\world-2026-12"),
    (REPO + r"\assets\source", r"assets\source"),
    (REPO + r"\assets\build", r"assets\build"),
    (HOME + r"\AsurasPath-world", "AsurasPath-world"),
    (HOME + "\\.claude\\projects\\" + REPO.replace(":", "-").replace("\\", "-"), "claude-project"),
    (HOME + r"\.claude\agents", r"claude-config\agents"),
    (SESS + r"\side-session-notes", "side-session-notes"),
    (HOME + r"\AppData\Local\Temp\claude\s\652875483019\scratchpad", "temp-old-orchestrator"),
] + [(HOME + "\\Downloads\\" + d, "Downloads\\" + d) for d in (
    "forest_look", "robber_look", "clap_r8", "styl_r7", "styl_g1r4", "canon_rf5_20dec", "canon_rf6_20dec",
    "controls20", "agy_boss20c", "worker-files-backup-2026-12-22")]

AUDIO = {".wav", ".mp3", ".ogg"}
L = lambda p: "\\\\?\\" + os.path.abspath(p)


def put(job):
    src, dst = job
    try:
        size = os.path.getsize(L(src))
        if os.path.exists(L(dst)):
            if os.path.getsize(L(dst)) == size and abs(os.path.getmtime(L(dst)) - os.path.getmtime(L(src))) < 2:
                return "kept", 0
            os.remove(L(dst))  # half-written by an interrupted run, or an older copy
        os.makedirs(os.path.dirname(L(dst)), exist_ok=True)
        ext = os.path.splitext(src)[1].lower()
        if ext in LINK or (size > 1 << 20 and ext not in AUDIO):
            os.link(L(src), L(dst))
            kind = "linked"
        else:
            shutil.copy2(L(src), L(dst))
            kind = "copied"
        return (kind, size) if os.path.getsize(L(dst)) == size else (f"SIZE CHANGED {src}", 0)
    except OSError as e:
        return f"FAILED {src}: {e}", 0


def walk(root, out):
    for d, dirs, files in os.walk(L(root), onerror=lambda e: print("CANNOT READ", e)):
        # Junctions lead back into the real repo; following them would copy it many times over.
        dirs[:] = [x for x in dirs if x not in (".git", "node_modules", "__pycache__")
                   and not os.path.isjunction(os.path.join(d, x)) and not os.path.islink(os.path.join(d, x))]
        if ".git" in files and d != L(root):  # a nested worktree: the bundle holds its commits, main() its loose files
            dirs[:] = []
            continue
        for f in files:
            p = os.path.join(d, f)[4:]
            yield p, os.path.join(out, os.path.relpath(p, root))


def main(dest, only=""):
    only = only.replace("/", "\\")
    if not any(name.startswith(only) for _, name in TREES):
        raise SystemExit(f"nothing saved: no tree starts with {only!r}. Trees: " + ", ".join(name for _, name in TREES))
    os.makedirs(dest, exist_ok=True)
    git = lambda *a: subprocess.run(["git", "-C", REPO, *a], check=True, capture_output=True)
    tally = {}
    pool = ThreadPoolExecutor(4)

    def save(jobs):  # in batches: the full list is over a million files and 2 GB of memory
        for batch in itertools.batched(jobs, 5000):
            for kind, size in pool.map(put, batch):
                if kind.startswith(("FAILED", "SIZE")):
                    print(kind, flush=True)
                    kind = "problem"
                n, s = tally.get(kind, (0, 0))
                tally[kind] = (n + 1, s + size)

    # Loose files first: they are the smallest and the only copy of unfinished work.
    trees = git("worktree", "list", "--porcelain").stdout.decode().splitlines()
    for wt in [t[9:] for t in trees if t.startswith("worktree ") and not only]:
        main_tree = os.path.normcase(os.path.abspath(wt)) == os.path.normcase(REPO)
        lists = [["ls-files", "-z", "-m"], ["ls-files", "-z", "-o"] + (["--exclude-standard"] if main_tree else [])]
        names = {n for a in lists for n in subprocess.run(["git", "-C", wt, *a], check=True, capture_output=True)
                 .stdout.decode("utf-8").split("\0") if n and "node_modules/" not in n}
        save((p, os.path.join(dest, "uncommitted", os.path.basename(wt), n)) for n in sorted(names)
             if os.path.isfile(L(p := os.path.join(wt, n))))
        print("loose files done:", wt, len(names), flush=True)
    for src, name in [t for t in TREES if t[1].startswith(only)]:
        if os.path.isdir(src):
            save(walk(src, os.path.join(dest, name)))
            print("done:", name, flush=True)
        else:
            print("MISSING", src, flush=True)
    for k, (n, s) in tally.items():
        print(k, n, "files", s >> 20, "MB", flush=True)
    if only:
        return 1 if "problem" in tally else 0
    bundle = os.path.join(dest, "all-branches.bundle")
    git("bundle", "create", bundle, "--all")
    git("bundle", "verify", bundle)
    print("bundle verified", os.path.getsize(bundle) >> 20, "MB")
    return 1 if "problem" in tally else 0


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:3]))

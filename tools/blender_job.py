#!/usr/bin/env python3
"""Run one Blender job folder on this PC or on Google Colab, unchanged.

  python tools/blender_job.py blender [--send PATH ..] [--out PATH ..] -- -b SCENE.blend -P SCRIPT.py -- ARGS
        stands where a script or ticket called blender.exe: packs the files, runs on the machine the queue gave, puts results back.
        With --book --chat NAME --what TEXT --minutes N it books that same command for whichever machine is free.
  python tools/blender_job.py check JOBDIR                 is the folder complete? (starts nothing)
  python tools/blender_job.py book  JOBDIR --chat NAME     put it in the job queue (tools/job_queue.py); the usual command
  python tools/blender_job.py run   JOBDIR --on cloud      straight to Colab, no queue ticket
  python tools/blender_job.py sweep                        stop any Colab machine a dead run left behind

JOBDIR/job.json:
  {"what": "Wu strike stills", "blend": "scene.blend", "script": "job.py", "files": ["Strike.json"],
   "expect": ["out/f_0001.png"], "minutes": 5, "where": "either"}
Optional: "args" [..] (after -- for the script), "blender" "5.3.0", "memory_gb" 3 (free memory the PC must have),
"gpu" "L4", "T4" or "G4" is asked for first. Without it: T4.
L4 and T4 are the fallback for each other and for G4,
"bring" ["*.png", "arena/*"]: only results with such a name come back; the rest stays on the machine and is gone with it. Without it: all.
"addons" true (use this PC's own Blender settings; never for the cloud).
"blender" "none" runs the script with plain Python on a Colab machine without a graphics card (tools/verify_cloud.py uses it).
"big" true: such a job asks for the machine with 8 cores first. Only for work that uses them: one refusal holds everybody's next request up for a minute and a half.
Only the files named there are used, on both machines. The script runs with the job folder as its working folder and writes to
out/. Cycles is already set to the machine's own graphics card. Results land in JOBDIR/out, with run.json saying where they were made.
Exit codes: 0 all expected files exist, 1 the job failed, 75 this place is unavailable (the queue then tries the other one).
Full guide: outputs/orchestration/evidence/cloud-gpu/HOW_TO.md in the main checkout.
"""
from __future__ import annotations

import argparse
import ast
import csv
import fnmatch
import hashlib
import json
import lzma
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import threading
import time
import zipfile
import zlib
from pathlib import Path

HERE = Path(__file__).resolve()
UNAVAILABLE = 75
CHUNK = 32 * 2**20          # colab sends a file as one block of text, so nothing larger than this goes in one piece
BATCH = 128 * 2**20         # finished results are fetched in lots of about this size
LOT_EVERY = 45               # seconds between two lots while the job runs: each costs the PC about 5 s to fetch, however small
SLOTS = 1                   # Colab machines with a card on at once; a job without Blender has a turn of its own beside them. Colab refused the second one on 24 Dec; the code and its tests are ready for 2
CPU_SLOTS = 2               # and machines without one: Colab gave the second beside a first one and a render on 25 Dec
PREFIX = "asura2-"          # must not begin with "asura-": older copies of this file stop every machine called that, whoever uses it
MINE, LIVE, DEAD, UNSURE, OTHER = "this run's", "another live job's", "left by a dead job", "maybe ours, left alone", "not ours"   # whose a machine is
RESERVE = 20.0              # units never touched: a tenth of the 200
GONE = 90                   # seconds without a sign of life from the asking process before the machine is stopped
LATE = 240                  # seconds a machine may still take to show up after whoever asked for it was killed
ORPHAN = 600                # seconds without a question from the PC before the machine gives itself up
NOWINDOW = 0x08000000
COLAB = shutil.which("colab") or str(Path.home() / ".local" / "bin" / "colab.exe")
SECRET = re.compile(r"(^|/)\.(env|git|ssh|aws|config)|id_rsa|\.(pem|key|pfx|env)$|(credential|token|secret|password)[^/.]*(\.(json|txt|ya?ml|ini|cfg|toml|csv))?$", re.I)
SHA256 = {"5.3.0": "dacb8264197a3f7fda6001285a5a506fc97ee943881261c2c3bd63c882f22e05"}  # Linux build, from blender.org
PROOF_MINUTES = 8           # a cloud job booked for longer needs a script that has already run through on one item
LIBS = "libxi6 libxxf86vm1 libxfixes3 libxrender1 libxkbcommon0 libsm6 libice6 libgl1 libegl1 libgomp1 libvulkan1"


class Unavailable(Exception):
    """This place cannot take the job now; the other one may."""


def main_checkout() -> Path:
    out = subprocess.run(["git", "-C", str(HERE.parent), "rev-parse", "--path-format=absolute", "--git-common-dir"],
                         capture_output=True, text=True, check=True, creationflags=NOWINDOW if os.name == "nt" else 0)
    return Path(out.stdout.strip()).parent


def sha(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        while block := f.read(2**20):
            h.update(block)
    return h.hexdigest()


def write_json(path: Path, data) -> None:
    tmp = path.with_suffix(".tmp")
    with open(tmp, "w", encoding="utf-8") as f:
        f.write(json.dumps(data, indent=1))
        f.flush()
        os.fsync(f.fileno())        # else a power cut keeps the swap and loses the bytes
    for i in range(40):
        try:
            return os.replace(tmp, path)
        except PermissionError:   # Windows refuses for an instant while another process reads it
            time.sleep(0.05)
    os.replace(tmp, path)


def copy_to_disk(a, b) -> None:
    """A copy whose bytes are on the disk, so that the first one may go: a power cut must not cost both."""
    shutil.copyfile(a, b)
    with open(b, "rb+") as f:
        os.fsync(f.fileno())


# ---------------------------------------------------------------- the job folder

def load_job(d: Path) -> dict:
    """Read job.json and refuse a folder that could not run somewhere else."""
    try:
        job = json.loads((d / "job.json").read_text(encoding="utf-8"))
    except FileNotFoundError:
        raise SystemExit(f"no job.json in {d}")
    except ValueError as e:
        raise SystemExit(f"{d / 'job.json'} is not valid JSON: {e}")
    wrong = [f'"{k}" is missing' for k in ("what", "script", "expect", "minutes") if not job.get(k)]
    if wrong:
        raise SystemExit("job.json: " + "; ".join(wrong))
    job = {"files": [], "args": [], "dirs": [], "fill": [], "bring": [], "blender": "5.3.0", "memory_gb": 3, "gpu": "", "where": "either", "blend": None, "addons": False, "big": False, **job}
    for k in ("script", "blend"):
        job[k] = job[k] and str(job[k]).replace("\\", "/")
    for k in ("files", "expect"):
        job[k] = [str(n).replace("\\", "/") for n in job[k]]
    if not re.fullmatch(r"\d+(\.\d+)?", str(job["minutes"])):
        wrong.append('"minutes" is a number')
    if job["where"] not in ("pc", "cloud", "either"):
        wrong.append('"where" is pc, cloud or either')
    if job["blender"] == "none" and job["where"] != "cloud":
        wrong.append('"blender": "none" needs "where": "cloud"')
    if job["addons"] and job["where"] != "pc":
        wrong.append('"addons" needs "where": "pc", since the cloud Blender has no add-ons')
    job["send"] = sorted({"job.json", job["script"], *([job["blend"]] if job["blend"] else []), *job["files"]})
    for name in job["send"] + job["expect"]:
        p = Path(name)
        if p.is_absolute() or ".." in p.parts or ":" in name:
            wrong.append(f"{name} must sit inside the job folder")
        elif name in job["send"] and SECRET.search(name):
            wrong.append(f"{name} looks like a key or password, so it is never sent")
        elif name in job["send"] and not (d / name).is_file():
            wrong.append(f"{name} is not a file in the folder")
        elif name in job["expect"] and p.parts[0] != "out":
            wrong.append(f"{name} must be written to out/")
    if wrong:
        raise SystemExit("job.json: " + "; ".join(wrong))
    return job


CODE = (".py", ".sh")


def contents(d: Path, job: dict) -> dict[str, bytes]:
    """Every file the job will find in its empty folder, also those in the archives it brings. Only scripts are read."""
    have = {}
    for name in job["send"]:
        try:
            if re.search(r"\.(tar|tgz|tar\.(gz|bz2|xz))$", name):
                with tarfile.open(d / name) as t:
                    have |= {m.name.removeprefix("./"): t.extractfile(m).read() if m.isfile() and m.name.endswith(CODE) else b"" for m in t}
            elif name.endswith(".zip"):
                with zipfile.ZipFile(d / name) as z:
                    have |= {n: z.read(n) if n.endswith(CODE) else b"" for n in z.namelist()}
        except (tarfile.TarError, zipfile.BadZipFile, EOFError, OSError, RuntimeError, zlib.error, lzma.LZMAError) as e:
            raise ValueError(f"{name} cannot be unpacked: {e}")
        have[name] = (d / name).read_bytes() if name.endswith(CODE) else b""
    return have


def reached(have: dict[str, bytes], job: dict, sure: bool) -> tuple[list[str], list[tuple[str, str, str]]]:
    """The scripts that run, from the job's own on: what it starts and what it imports. And what it starts or imports that is not there: (name, kind, by whom).
    sure: only what is certainly started; else every script that is named anywhere."""
    folders, scripts = {p for n in have for p in n.split("/")}, {}
    for n in have:
        if n.endswith(CODE):
            scripts.setdefault(n.rsplit("/", 1)[-1], []).append(n)
    # shortcut: of two scripts with one name neither is looked into, since which one is meant depends on the paths set at run time
    follow = lambda file: scripts[file] if len(scripts.get(file, [])) == 1 else []
    todo, seen, lost, made = [*(str(a) for a in job["args"] or []), job["script"]], [], [], set()
    while todo:
        n = todo.pop()
        if n in seen or not n.endswith(CODE) or n not in have:
            continue
        seen.append(n)
        if not sure and n.endswith(".sh"):
            todo += [f for w in re.findall(r"[\w-]+\.(?:py|sh)\b", have[n].decode("utf-8", "replace")) for f in follow(w)]
        try:
            tree = ast.parse(have[n])
        except (SyntaxError, ValueError, RecursionError):
            continue        # the booking compiles the job's own scripts and says so
        own = helpers(tree)[0]
        for x in ast.walk(tree):
            if not sure:        # also in the middle of a command line, as python -m own.draw, or imported inside a function
                named = re.findall(r"[\w-]+\.(?:py|sh)\b", x.value) + ([x.value] if re.fullmatch(r"\w+(\.\w+)+", x.value) else []) if isinstance(x, ast.Constant) and isinstance(x.value, str) else \
                    [a.name for a in x.names] if isinstance(x, ast.Import) else [x.module or "", *(a.name for a in x.names)] if isinstance(x, ast.ImportFrom) else []
                todo += [f for w in named for f in (follow(w) or [f for part in w.split(".") for f in follow(part + ".py")])]
            if not isinstance(x, ast.Call):
                continue
            if isinstance(x.func, ast.Attribute) and x.func.attr.startswith("write_") or isinstance(x.func, ast.Name) and x.func.id == "open":
                made |= {str(y.value).rsplit("/", 1)[-1] for y in ast.walk(x) if isinstance(y, ast.Constant)}
            # it starts a script: run([python, "tree/a.py"]), or a helper of its own, run("tree/a.py", ...)
            first = x.args[0] if x.args else None
            command = first.elts if isinstance(first, ast.List) and first.elts and re.search(r"python|executable", ast.unparse(first.elts[0]), re.I) else \
                [first] if isinstance(x.func, ast.Name) and x.func.id in own else []
            for w in (e.value for e in command if isinstance(e, ast.Constant) and re.fullmatch(r"[\w./-]+/[\w.-]+\.py", str(e.value))):
                todo += follow(w.rsplit("/", 1)[-1])
                if w.rsplit("/", 1)[-1] not in scripts and w.removeprefix("./").split("/")[0] in folders:    # into a folder it brought: others it may fetch
                    lost.append((w, "starts", n))
        for x in tree.body:     # an import inside a function or a try may be for another place
            for m in [a.name for a in x.names] if isinstance(x, ast.Import) else [x.module] if isinstance(x, ast.ImportFrom) and x.module and not x.level else []:
                top = m.split(".")[0]
                todo += follow(top + ".py")
                if top + ".py" not in scripts and top not in folders and top not in sys.stdlib_module_names:
                    lost.append((top, "imports", n))
    return seen, [x for x in dict.fromkeys(lost) if x[0].rsplit("/", 1)[-1] not in made and x[0] + ".py" not in made]


def helpers(tree: ast.Module) -> tuple[set[str], set[str]]:
    """The script's own functions: those that start programs, and the others."""
    own = {x.name: re.search(r"subprocess|os\.system|Popen", ast.unparse(x)) for x in ast.walk(tree) if isinstance(x, ast.FunctionDef)}
    return {n for n, starts in own.items() if starts}, {n for n, starts in own.items() if not starts}


def ours(modules: list[str], d: Path) -> list[str]:
    """Which of these modules are scripts of this project, and not libraries that Colab has or the job installs."""
    near = [m for m in modules if any((p / f"{m}.py").is_file() for p in [d, *list(d.parents)[:3]])]
    rest = [m for m in modules if m not in near]
    known = subprocess.run(["git", "-C", str(HERE.parent.parent), "ls-files", "--", *(p for m in rest for p in (f"{m}.py", f"*/{m}.py"))],
                           capture_output=True, text=True, creationflags=NOWINDOW if os.name == "nt" else 0).stdout.splitlines() if rest else []
    return near + [m for m in rest if any(Path(k).stem == m for k in known)]


def amiss(d: Path, job: dict, where: str = "") -> str:
    """What is missing from the package, or in the way in it: asked before a machine is, since each such mistake cost five minutes there."""
    where = where or job["where"]
    if where == "pc":
        return ""           # it runs beside the real files, and in a fresh copy that says so at once
    try:
        have = contents(d, job)
    except ValueError as e:
        return str(e)
    # a program of this PC in a tree for Colab: useless there, and in the way where the job lays its own (tickets 999 and 1332)
    if where == "cloud" and (exe := next((n for n in have if n.lower().endswith((".exe", ".dll"))), None)):
        return f"in the way: {exe} is a program of this PC. Colab cannot run it, and the job lays its own there. Leave the folder {Path(exe).parent.as_posix()} out of the package"
    lost = reached(have, job, True)[1]
    mine = ours(sorted({name for name, kind, _ in lost if kind == "imports"}), d)
    lost = [f"{by} {kind} {name}" for name, kind, by in lost if kind == "starts" or name in mine]
    return f"missing from the package: {'; '.join(lost[:6])}. Add it to \"files\", or to the archive" if lost else ""


def proof(d: Path, job: dict) -> str:
    """The name of the code this job runs, in archives too. Another list of items is the same code, anything else is not. Arguments and data are items."""
    class Items(ast.NodeTransformer):
        def visit_Call(self, x):
            name = ast.unparse(x.func)
            self.commands |= {id(a) for a in x.args if name in self.starts or name not in self.others and re.search(r"(^|\.)(run|Popen|call|check_\w+)$", name)}
            return self.generic_visit(x)

        def generic_visit(self, x):
            super().generic_visit(x)
            plain = isinstance(x, (ast.List, ast.Tuple, ast.Set, ast.Dict)) and id(x) not in self.commands and all(
                isinstance(y, (ast.Constant, ast.List, ast.Tuple, ast.Set, ast.Dict, ast.UnaryOp, ast.USub, ast.Load)) for y in ast.walk(x))
            return ast.Constant("items") if plain else x
    have, code = contents(d, job), hashlib.sha256()
    for n in reached(have, job, False)[0]:
        text, items = have[n], Items()
        items.commands = set()
        try:
            tree = ast.parse(text)
            items.starts, items.others = helpers(tree)
            text = ast.dump(items.visit(tree)).encode()
        except (SyntaxError, ValueError, RecursionError):
            pass
        code.update(n.encode() + b"\0" + text + b"\0")
    return code.hexdigest()


def proofs() -> Path:
    return Path(os.environ.get("ASURA_QUEUE") or main_checkout() / "work" / "orch_v" / "queue") / "ran_through"


def note_proof(name: str, what: str) -> None:
    proofs().mkdir(parents=True, exist_ok=True)
    (proofs() / name).write_text(f"{time.strftime('%Y-%m-%d %H:%M:%S')} {what}", encoding="utf-8")


def unproven(d: Path, job: dict, minutes: float) -> str:
    if minutes <= PROOF_MINUTES or (proofs() / proof(d, job)).is_file():
        return ""
    return (f"its script has not run through yet as it stands now, and the job is booked for {minutes:g} minutes. First ONE item: book it with one item in the list "
            f"and at most {PROOF_MINUTES} minutes, or, if it runs here: job_queue.py dry {d.as_posix()} -- COMMAND. After that any other list of items is booked at once, "
            "if the items or their number stand in a plain list in the script, in \"args\" or in a data file. Changed code runs through again")


def rehearse(d: Path, words: list[str]) -> int:
    """One item on this PC, in an empty folder that holds what the package holds. It counts like a run on Colab if it made a result."""
    job = load_job(d)
    if why := amiss(d, job):
        raise SystemExit(why)
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        pack(d, job, Path(tmp) / "in.tar")
        unpack(Path(tmp) / "in.tar", Path(tmp) / "job")
        got = Path(tmp) / "job"
        (got / "out").mkdir(exist_ok=True)
        name, before = proof(got, job), {p: p.stat().st_mtime_ns for p in (got / "out").rglob("*")}
        code = subprocess.run(words, cwd=got, env={**os.environ, "PYTHONUTF8": "1"}).returncode
        made = [p for p in (got / "out").rglob("*") if p.is_file() and p.stat().st_size and before.get(p) != p.stat().st_mtime_ns]
        if code == 0 and not any(fnmatch.fnmatch(p.relative_to(got).as_posix(), n) for p in made for n in job["expect"]):
            print(f"it made none of the files in \"expect\": {', '.join(job['expect'][:4])}")
            return 1
    if code == 0:
        note_proof(name, job["what"])
    return code


def wanted(name: str, bring: list[str] | None) -> bool:
    """Does this file of out/ go home? A pattern is a file's name or the end of its path."""
    return not bring or name in ("out/run.json", "out/blender.log") or any(fnmatch.fnmatch(name, "*/" + p.removeprefix("out/")) for p in bring)


def pack(d: Path, job: dict, tar: Path) -> None:
    with tarfile.open(tar, "w") as t:
        for name in job["send"]:
            t.add(d / name, arcname=Path(name).as_posix(), recursive=False)


def pack_run(d: Path, job: dict, run: Path) -> None:
    """The package of a real run, and the name of the code in it: a chat may change its folder while the job waits or runs."""
    pack(d, job, run / "in.tar")
    try:
        (run / "proof.txt").write_text(proof(d, job))
    except ValueError:
        pass            # an archive this PC cannot read: the job may know how


def unpack(tar: Path, to: Path) -> None:
    to.mkdir(parents=True, exist_ok=True)
    with tarfile.open(tar) as t:
        t.extractall(to, filter="data")


def make_folder(d: Path, words: list[str], send: list[str], outs: list[str], what: str, minutes: float, memory: float) -> dict[str, Path]:
    """Turn a blender command line into a job folder that looks like the repository from inside. Returns {out/N: the real folder}."""
    main = main_checkout().resolve()

    def real(text: str) -> Path:
        return Path(os.path.abspath(text))

    def inside(p: Path) -> str:
        """The path as the job folder has it: a worktree and the main checkout both count as the repository."""
        if not p.is_relative_to(main):
            raise SystemExit(f"{p} is outside the project")
        parts = p.relative_to(main).parts
        return "/".join(parts[3:] if parts[:2] == (".claude", "worktrees") else parts) or "."
    files, back, words = {}, {}, list(words)

    def add(p: Path, name: str = "") -> str:
        name = name or inside(p)
        if files.setdefault(name, p) != p and sha(files[name]) != sha(p):
            raise SystemExit(f"two different files would both be {name}: {files[name]} and {p}")
        return name

    def result(p: Path) -> str:
        inside(p)
        slot = next((k for k, v in back.items() if v == p.parent), None) or f"out/{len(back)}"
        back[slot] = p.parent
        return f"{slot}/{p.name}"
    blend = script = None
    before, args = (words[:words.index("--")], words[words.index("--") + 1:]) if "--" in words else (words, [])
    while before:
        w = before.pop(0)
        if w in ("-P", "--python") and before and not script:
            script = add(real(before.pop(0)))
        elif w == "--python-exit-code" and before:
            before.pop(0)
        elif w.endswith(".blend") and not blend:
            blend = add(real(w))
        elif w not in ("-b", "--background", "--factory-startup") and not w.lower().endswith(("blender", "blender.exe")):
            raise SystemExit(f"cannot carry {w!r} over: only -b, a .blend, -P SCRIPT and what follows -- are understood")
    if not script:
        raise SystemExit("no -P SCRIPT.py")
    results, dirs = {real(o): result(real(o)) for o in outs}, []
    for p, name in results.items():
        if p.is_dir():
            dirs.append(name)
    for x in map(real, send):
        found = [q for q in x.rglob("*") if q.is_file() and "__pycache__" not in q.parts] if x.is_dir() else [x]
        if inside(x) in (".", "work", "assets", "tools", "outputs", "src"):
            raise SystemExit(f"{x} is too much to send; name the files or folders the script reads")
        for q in found:         # a folder that is both sent and written to keeps one place
            home = next((o for o in results if q == o or q.is_relative_to(o)), None)
            add(q, "" if home is None else "/".join([results[home], *q.relative_to(home).parts]))

    def place(text: str, sure: bool) -> str:
        """An argument, or a string in a JSON argument. sure: it is an argument, so a path nobody has made yet is a result."""
        if not re.search(r"[\\/]", text) and not real(text).is_file():
            return text
        p = real(text)
        if p in results:
            return "@JOB@/" + results[p]
        if p.is_file():
            return "@JOB@/" + add(p)
        if p.is_dir():
            if p.is_relative_to(main) and (inside(p) == "." or any(n.startswith(inside(p) + "/") for n in files)):
                return "@JOB@/" + inside(p)
            if sure:
                raise SystemExit(f"{p} is a folder: add --send if the script reads it, --out if it writes there")
        elif sure and re.fullmatch(r"([A-Za-z]:)?[^:;|=]+", text) and (os.path.isabs(text) or p.parent.is_dir()):
            results[p] = result(p)
            return "@JOB@/" + results[p]
        elif sure and re.search(r"[A-Za-z]:[\\/]", text):
            raise SystemExit(f"{text!r} holds a path of this PC that cannot be carried over")
        elif not sure and os.path.isabs(text):
            print(f"note: {text} does not exist yet. If the Blender script writes it, say --out for it.", flush=True)
        return text

    def walk(x):
        return {k: walk(v) for k, v in x.items()} if isinstance(x, dict) else [walk(v) for v in x] if isinstance(x, list) else \
            place(x, False) if isinstance(x, str) and "\n" not in x else x
    sent, fill = [], {}
    for a in args:
        sent.append(place(a, True))
        if a.lower().endswith(".json") and real(a).is_file() and real(a) not in results:
            fill[inside(real(a))] = walk(json.loads(real(a).read_text(encoding="utf-8")))
    size = sum(p.stat().st_size for p in files.values())
    if size > 600 * 2**20:
        raise SystemExit(f"{size / 2**20:.0f} MB is too much to send; the limit is 600 MB")
    if not results:
        raise SystemExit("say where the results go: --out PATH")
    for name, p in files.items():
        (d / name).parent.mkdir(parents=True, exist_ok=True)
        if name in fill:
            write_json(d / name, fill[name])
            continue
        try:
            os.link(p, d / name)
        except OSError:
            shutil.copy2(p, d / name)
    write_json(d / "job.json", {"what": what, "script": script, "blend": blend, "files": sorted(set(files) - {script, blend}), "args": sent, "fill": sorted(fill),
                                "dirs": sorted({*dirs, *back}), "expect": [Path(n).with_suffix("").as_posix() + "*" + Path(n).suffix for n in sorted(set(results.values()))], "minutes": minutes, "memory_gb": memory})
    return back


def as_blender(o) -> int:
    """The blender command: what a chat's script or ticket uses in place of blender.exe."""
    if o.book:
        if not (o.chat and o.what and o.minutes):
            raise SystemExit("--book needs --chat, --what and --minutes")
        again = [w for k in ("send", "out", "bring") for v in getattr(o, k) for w in ("--" + k, v)] + ["--what", o.what, "--minutes", f"{o.minutes:g}", "--memory", f"{o.memory:g}"]
    d = main_checkout() / "work" / "cloud-gpu" / "made" / f"{time.strftime('%m%d-%H%M%S')}-{os.getpid()}"
    d.mkdir(parents=True)
    back = make_folder(d, o.words, o.send, o.out, o.what or "a Blender command", o.minutes or 10, o.memory)
    if o.bring:
        write_json(d / "job.json", {**json.loads((d / "job.json").read_text(encoding="utf-8")), "bring": o.bring})
    job = load_job(d)
    if why := amiss(d, job, o.where if o.book else o.on or "") or (o.book and o.where != "pc" and unproven(d, job, o.minutes)):
        shutil.rmtree(d)        # so it cannot be tried with "dry"
        raise SystemExit(re.sub(r", or, if it runs here: .*? -- COMMAND", "", why))
    if o.book:                  # the folder was only made to find mistakes now and not in an hour
        shutil.rmtree(d)
        return subprocess.run([sys.executable, str(HERE.parent / "job_queue.py"), "add", "--chat", o.chat, "--kind", "render", "--minutes", f"{o.minutes:g}", "--where", o.where,
                               "--what", o.what, "--", "python", HERE.as_posix(), "blender", *again, "--", *o.words]).returncode
    code = run_job(d, lane(o.on))
    if (d / "out" / "blender.log").exists():
        print((d / "out" / "blender.log").read_text(encoding="utf-8", errors="replace"))
    if code == 0:
        ran = json.loads((d / "out" / "run.json").read_text(encoding="utf-8"))
        made = ran["files"]
        for slot, home in back.items():
            for name in [n for n in made if n.startswith(slot + "/")]:
                to = home / name[len(slot) + 1:]
                to.parent.mkdir(parents=True, exist_ok=True)
                new = to.with_name(to.name + ".new")    # never into the old file: the local backup shares its bytes (a hard link)
                copy_to_disk(d / name, new)
                if sha(new) != made[name]:
                    raise SystemExit(f"{new} was not written whole; the good copy is {d / name}")
                os.replace(new, to)
        print(f"{len(made)} file(s) put back in " + ", ".join(sorted({str(h) for h in back.values()})))
        if ran.get("stays"):
            print(f"{len(ran['stays'])} file(s) not brought back (--bring): " + ", ".join(ran["stays"][:8]))
        shutil.rmtree(d, ignore_errors=True)
    return code


def lane(on: str | None) -> str:
    place = on or os.environ.get("ASURA_LANE")
    if not place:
        raise SystemExit("say --on cloud, or book it: a PC job needs a queue ticket")
    if place == "pc" and not os.environ.get("ASURA_TICKET"):
        raise SystemExit("a PC job needs a queue ticket: use --book, or book JOBDIR --chat NAME")
    return place


# ---------------------------------------------------------------- inside Blender

def in_blender() -> None:
    """Runs before the job's own script: same checks and the machine's own graphics card on both sides."""
    import bpy
    here = os.path.realpath(os.getcwd())
    lost = []
    for kind in ("images", "libraries", "fonts", "sounds", "movieclips"):
        for x in getattr(bpy.data, kind):
            path = getattr(x, "filepath", "")
            if not path or path == "<builtin>" or getattr(x, "packed_file", None) or getattr(x, "source", "FILE") in ("GENERATED", "VIEWER"):
                continue
            real = os.path.realpath(bpy.path.abspath(path, library=getattr(x, "library", None)))
            if x.users and (not os.path.exists(real) or os.path.commonprefix([real, here + os.sep]) != here + os.sep):
                lost.append(f"{kind}: {x.name} -> {path}")
    if lost:
        raise SystemExit("NOT PACKED, so the other machine would not have it (File > External Data > Pack Resources):\n" + "\n".join(lost))
    prefs, found = bpy.context.preferences.addons["cycles"].preferences, None
    for kind in ("OPTIX", "HIP", "CUDA", "ONEAPI", "METAL"):
        try:
            prefs.compute_device_type = kind
        except TypeError:
            continue
        prefs.refresh_devices()
        cards = [x for x in prefs.devices if x.type == kind]
        if cards:
            best = [x for x in cards if "(TM) Graphics" not in x.name] or cards   # not the chip's built-in one
            for x in prefs.devices:
                x.use = x in best
            found = f"{kind} {', '.join(x.name for x in best)}"
            break
    for scene in bpy.data.scenes:
        scene.cycles.device = "GPU" if found else "CPU"
    print(f"@@DEVICE {found or 'CPU only'}", flush=True)


def blender_step(d: Path, blender: str, place: str) -> dict:
    """The one way a job is run, on the PC and on Colab. d is an unpacked copy of the job."""
    job = load_job(d)
    out = d / "out"
    out.mkdir(exist_ok=True)
    for n in job["dirs"]:
        (d / n).mkdir(parents=True, exist_ok=True)
    here = d.resolve().as_posix()
    for n in job["fill"]:
        (d / n).write_text((d / n).read_text(encoding="utf-8").replace("@JOB@", here), encoding="utf-8")
    cmd = [blender, "-b"] + ([] if job["addons"] else ["--factory-startup"]) + ([job["blend"]] if job["blend"] else [])
    args = [str(a).replace("@JOB@", here) for a in job["args"]]
    cmd += ["--python-exit-code", "1", "--python", str(HERE), "--python", job["script"], "--", *args]
    if job["blender"] == "none":
        cmd = [sys.executable, job["script"], *args]

    def outside() -> dict:
        return {p.relative_to(d).as_posix(): (p.stat().st_size, p.stat().st_mtime_ns) for p in d.rglob("*") if p.is_file() and out not in p.parents and "__pycache__" not in p.parts}
    given = {n: sha(d / n) for n in job["send"] if n.startswith("out/")}      # read and written in one folder: only what changed is a result
    before, start = outside(), time.time()
    with open(out / "blender.log", "wb") as log:
        code = subprocess.run(cmd, cwd=d, stdin=subprocess.DEVNULL, stdout=log, stderr=subprocess.STDOUT,
                              env={**os.environ, "ASURA_JOB_START": "1", "PYTHONUTF8": "1"}, creationflags=NOWINDOW if os.name == "nt" else 0).returncode
    text = (out / "blender.log").read_text(encoding="utf-8", errors="replace")
    device = re.search(r"@@DEVICE (.*)", text)
    version = re.search(r"^Blender (\d+\.\d+\.\d+)", text, re.M)
    files = {p.relative_to(d).as_posix(): sha(p) for p in sorted(out.rglob("*")) if p.is_file() and p.name not in ("run.json", "blender.log")}
    files = {n: h for n, h in files.items() if given.get(n) != h}
    made = [n for n in files if (d / n).stat().st_size]
    missing = [n for n in job["expect"] if not any(m == n or "*" in n and m.startswith(n.split("*")[0]) and m.endswith(n.split("*")[1]) for m in made)]
    stray = sorted(n for n, mark in outside().items() if before.get(n) != mark)
    note = ""
    if version and version[1] != job["blender"]:
        note = f"Blender {version[1]} ran, the job asks for {job['blender']}"
    elif code:
        note = f"{'the script' if job['blender'] == 'none' else 'Blender'} ended with code {code}"
    elif missing:
        note = "not made: " + ", ".join(missing[:6])
    elif any(n in before for n in stray) or stray and not any(wanted(n, job["bring"]) for n in made):
        # the result itself would be lost: a file that was sent has been written over, or nothing came home beside it
        note = "written outside the results folder (add --out for it): " + ", ".join(stray[:6])
    ok = not note
    if ok and stray:            # results came home beside them: helper files, most likely, but whoever misses one must read of it
        note = f"WARNING: {len(stray)} file(s) written outside the results folder stayed behind (add --out for one you need): " + ", ".join(stray[:12]) + (" ..." if len(stray) > 12 else "")
    stays = [n for n in files if not wanted(n, job["bring"])]
    result = {"ok": ok, "note": note, "place": place, "device": device[1].strip() if device else "?", "blender": version[1] if version else "?",
              "blender_seconds": round(time.time() - start, 1), "made": time.strftime("%Y-%m-%d %H:%M:%S"),
              "files": {n: h for n, h in files.items() if n not in stays}, "stays": stays, "left": stray}
    write_json(out / "run.json", result)
    return result


# ---------------------------------------------------------------- on the Colab machine

def hand_over(state: dict, top: Path) -> None:
    """Runs beside the job on the Colab machine. Packs finished results into numbered lots and lists them in index.json. The PC only downloads:
    a question put to colab's notebook kernel hung for minutes, a download did not."""
    have, before, lots, tick, packed = {}, {}, [], 0, time.time()
    while True:
        done, ready, size, tick = state["done"], [], 0, tick + 1     # "done" is read before looking, so nothing is missed
        try:
            seen = {p.relative_to(top / "job").as_posix(): [p.stat().st_size, p.stat().st_mtime] for p in (top / "job" / "out").rglob("*") if p.is_file()}
            seen = {k: mark for k, mark in seen.items() if wanted(k, state.get("bring"))}
            for k, mark in seen.items():
                if have.get(k) != mark and size < BATCH and (done or before.get(k) == mark and k != "out/blender.log"):
                    ready.append(k)
                    size += mark[0]
            before, parts = seen, []
            if not done and size < BATCH and time.time() - packed < LOT_EVERY:
                ready = []
            if ready:
                packed = time.time()
                with tarfile.open(top / "lot.tar", "w") as t:
                    for k in ready:
                        t.add(top / "job" / k, arcname=k)
                with open(top / "lot.tar", "rb") as f:
                    while block := f.read(CHUNK):
                        parts.append(f"lot{len(lots):04d}.{len(parts):03d}")
                        (top / parts[-1]).write_bytes(block)
                lots.append({"parts": parts, "files": len(ready)})
                have.update({k: seen[k] for k in ready})
            complete = done and all(have.get(k) == mark for k, mark in seen.items())
            write_json(top / "index.json", {"state": dict(state), "lots": lots, "complete": complete, "tick": tick})
        except OSError as e:        # a scratch file that came and went
            print(e, flush=True)
            complete = False
        if complete:
            return
        time.sleep(0.2 if ready else 3)


def remote() -> None:
    """The Colab side, started once in the background: fetch Blender, run the job, then wait to be stopped."""
    os.chdir("/content")
    state = {"stage": "starting", "done": False}

    say = state.update
    posting = threading.Thread(target=hand_over, args=(state, Path("/content")))
    posting.start()
    marks, ready = {}, False
    try:
        t = time.time()
        say(stage="unpacking")
        with open("in.tar", "wb") as whole:
            for part in sorted(Path(".").glob("in.tar.*")):
                whole.write(part.read_bytes())
        if sha(Path("in.tar")) != Path("in.sha").read_text().strip():
            raise RuntimeError("the job arrived damaged")
        unpack(Path("in.tar"), Path("job"))
        job = load_job(Path("job"))
        say(bring=job["bring"])
        v = job["blender"]
        say(stage=f"fetching Blender {v}")
        if v == "none":
            ready = True
            say(stage="blender")
            r = blender_step(Path("job"), "", "cloud")
            return say(stage="done", ok=r["ok"], note=r["note"], done=True)
        name = f"blender-{v}-linux-x64"
        base = f"https://download.blender.org/release/Blender{'.'.join(v.split('.')[:2])}/"
        libs = subprocess.Popen(f"apt-get install -y -qq {LIBS} > apt.log 2>&1", shell=True)
        subprocess.run(["curl", "-fsS", "--retry", "3", "-o", "b.tar.xz", base + name + ".tar.xz"], check=True)
        want = SHA256.get(v) or next(l.split()[0] for l in subprocess.run(
            ["curl", "-fsS", base + f"blender-{v}.sha256"], check=True, capture_output=True, text=True).stdout.splitlines() if l.endswith(name + ".tar.xz"))
        if sha(Path("b.tar.xz")) != want:
            raise RuntimeError("the Blender download does not match blender.org's checksum")
        subprocess.run(["tar", "-xf", "b.tar.xz"], check=True)
        if libs.wait():
            raise RuntimeError("apt-get failed: " + Path("apt.log").read_text()[-400:])
        # EEVEE draws through the screen driver. Colab has NVIDIA's, but no file that points to it, so Blender would draw on the processor.
        for where, lib in (("/usr/share/glvnd/egl_vendor.d/10_nvidia.json", "libEGL_nvidia.so.0"), ("/etc/vulkan/icd.d/nvidia_icd.json", "libGLX_nvidia.so.0")):
            Path(where).parent.mkdir(parents=True, exist_ok=True)
            Path(where).write_text(json.dumps({"file_format_version": "1.0.0", "ICD": {"library_path": lib, "api_version": "1.3.0"}}))
        marks["setup_seconds"] = round(time.time() - t, 1)
        ready = True
        say(stage="blender", **marks)
        r = blender_step(Path("job"), f"/content/{name}/blender", "cloud")
        say(stage="done", ok=r["ok"], note=r["note"], done=True)
    except (Exception, SystemExit) as e:
        say(stage="failed", ok=False, place_failed=not ready, note=f"{type(e).__name__}: {e}", done=True)


# A machine nobody asks about for ORPHAN seconds gives itself back, in case the PC was switched off. Started before anything is sent.
WATCH = r'''
import glob, os, threading, time
open("/content/polled", "w").close()
def watch():
    while True:         # asked again and again: one call that fails must not leave the machine on
        try:
            if time.time() - max(os.path.getmtime(f) for f in ["/content/polled", *glob.glob("/content/in.tar.*")]) > __ORPHAN__:
                from google.colab import runtime
                runtime.unassign()
        except Exception as e:
            print(e)
        time.sleep(15)
threading.Thread(target=watch, daemon=True).start()
print("@@WATCHING")
'''
# Asked twice when the first answer is lost, so it starts the job only once.
START = r'''
import os, subprocess
if not os.path.exists("/content/remote.log"): subprocess.Popen(["python3", "/content/blender_job.py", "_remote"], cwd="/content", stdin=subprocess.DEVNULL,
    stdout=open("/content/remote.log", "wb"), stderr=subprocess.STDOUT, start_new_session=True)
print("@@STARTED")
'''
# Colab keeps a machine for what its notebook does, not for a program in the background: three went 22 minutes after the notebook's last word
# (23 and 24 Dec), the third with a silent cell nobody was connected to. So a cell follows the job, tells how far it is, and ends with it.
# It also ends when the PC falls silent: should WATCH fail, Colab then takes the machine back as it did those three.
FOLLOW = r'''
import json, time
from pathlib import Path
begun, log, state = time.time(), Path("/content/job/out/blender.log"), {}
while not state.get("done"):
    try:
        if time.time() - Path("/content/polled").stat().st_mtime > __ORPHAN__:
            print("nobody on the PC asks any more", flush=True)
            break
        state = json.loads(Path("/content/index.json").read_text())["state"]
        last = log.read_text(errors="replace")[-300:].strip().splitlines()[-1:] if log.exists() else []
    except (OSError, ValueError):       # not there yet, or just being written
        last = []
    print(f"{(time.time() - begun) / 60:.1f} min, {state.get('stage', 'starting')}", *last, flush=True)
    time.sleep(20)
'''


def fill(code: str, **values) -> str:
    return re.sub("__([A-Z]+)__", lambda m: str(values[m[1]]), code)


# ---------------------------------------------------------------- the PC process that looks after the Colab machine

class Colab:
    """The colab command line. It must run in a process Explorer started: Norton re-signs the web traffic of anything the
    Claude app starts, and colab rightly refuses that. No certificate or Norton setting is changed here."""

    def __init__(self, run: Path):
        self.run, self.told, self.name = run, 0.0, PREFIX + "-".join(run.name.split("-")[:3])
        self.kinds = {}         # what stop() saw on last: {endpoint: whose}
        self.cell, self.followed = None, 0.0        # see follow()
        self.first = False      # holding cloud.lock: no older copy of this file can have a machine on
        self.old_book = run.parent.parent / "machines.txt"      # the addresses older copies noted. Never write there: they stop whatever it lists

    def say(self, text: str) -> None:
        with open(self.run / "log.txt", "a", encoding="utf-8") as f:
            f.write(f"{time.strftime('%H:%M:%S')} {text}\n")

    def __call__(self, *args: str, timeout: float = 120) -> tuple[int, str]:
        try:
            r = subprocess.run([COLAB, *args], stdin=subprocess.DEVNULL, capture_output=True, timeout=timeout, creationflags=NOWINDOW)
            text = (r.stdout + r.stderr).decode("utf-8", "replace")
            code = r.returncode
        except subprocess.TimeoutExpired:
            code, text = 124, f"no answer in {timeout:.0f} s"
        if "authorization code" in text:
            raise Unavailable("colab asks for a Google sign-in, which only the creator does")
        if code:
            self.say(f"colab {args[0]} -> {code}: {re.sub(r'https?://[^ ]+', '<link>', text).strip()[-500:]}")
        return code, text

    def ask(self, name: str, *args: str, timeout: float) -> str:
        """One question to the machine, asked again for a few minutes: an outage does not lose a long job."""
        end = time.time() + max(300, 2 * timeout)
        while True:
            rc, text = self(*args, timeout=timeout)
            if rc == 0:
                return text
            on = self.sessions()
            if on is not None and name not in on.values():
                raise Unavailable("Colab took the machine away")
            if time.time() > end:
                raise Unavailable("the Colab machine stopped answering")
            time.sleep(10)

    def python(self, name: str, code: str) -> str:
        f = self.run / "send.py"
        f.write_text(code, encoding="utf-8")
        return self.ask(name, "exec", "-s", name, "-f", str(f), "--timeout", "70", timeout=90)

    def follow(self, name: str) -> None:
        """Keeps one colab command connected to the cell that follows the job; a lost connection is made again, at most once a minute."""
        if self.cell and self.cell.poll() is None or time.time() - self.followed < 60:
            return
        self.say("following the job in its notebook" + (", again" if self.cell else ""))
        self.followed = time.time()
        (self.run / "follow.py").write_text(fill(FOLLOW, ORPHAN=ORPHAN), encoding="utf-8")
        with open(self.run / "notebook.txt", "ab") as out:
            self.cell = subprocess.Popen([COLAB, "exec", "-s", name, "-f", str(self.run / "follow.py"), "--timeout", "0"],
                                         stdin=subprocess.DEVNULL, stdout=out, stderr=subprocess.STDOUT, creationflags=NOWINDOW)

    def hang_up(self) -> None:
        """Before the machine is stopped: the command writes the machine back into colab's list when it ends."""
        if self.cell and self.cell.poll() is None:
            self.cell.kill()
            self.cell.wait(10)

    def send(self, name: str, local: Path, there: str) -> None:
        self.ask(name, "upload", "-s", name, str(local), "/content/" + there, timeout=300)

    def fetch(self, name: str, there: str, local: Path, timeout: float = 300) -> None:
        self.ask(name, "download", "-s", name, "/content/" + there, str(local), timeout=timeout)

    def touch(self, name: str) -> None:
        """Now and then, tell the machine that somebody is still waiting for it."""
        if time.time() - self.told > ORPHAN / 5:
            self.send(name, self.run / "request.json", "polled")
            self.told = time.time()

    def units(self) -> float:
        rc, text = self("usage")
        m = re.search(r"balance:\s*([\d.,]+)", text)
        if rc or not m:
            raise Unavailable("colab did not answer")
        return float(m[1].replace(",", ""))

    def sessions(self) -> dict[str, str] | None:
        """{endpoint: name} of every machine that is on, or None when colab gave no clear answer."""
        rc, text = self("sessions")
        rows = list(re.finditer(r"^\[([^\]]+)\] (\S+) \| Hardware: (\S+)", text, re.M))
        found, self.cards = {m[2]: m[1] for m in rows}, {m[2]: m[3] for m in rows}
        for e, n in found.items():
            if n == self.name:
                self.note(e)
        return found if rc == 0 and (found or "No active sessions" in text) else None

    def note(self, endpoint: str) -> None:
        """Written down because colab forgets the name after some errors. It settles the request: one request is one machine."""
        if endpoint not in (noted(self.run) or []):
            with open(self.run / "machine.txt", "a", encoding="utf-8") as f:
                f.write(endpoint + "\n")
            self.wants("")

    def wants(self, card: str) -> None:
        """The card asked for, as long as no address is known for it: a new nameless machine with that card is ours. "" when that is settled.
        On disk, since a restart can kill this process between the request and the answer.
        shortcut: a machine the creator opens with that card during an unclear request looks the same; colab gives nothing to tell them apart.
        shortcut: a machine that shows up only after the next request was answered counts as not ours; the next job then refuses to start and names it."""
        (self.run / "asked.txt").write_text(card)

    def live(self) -> dict[str, list[str] | None]:
        """{run: the addresses it noted} of every other worker alive; None for one started by an older copy of this file."""
        from job_queue import Lock
        found = {}
        for p in self.run.parent.glob("*/worker.lock"):
            lock = Lock(p)
            if p.parent.name != self.run.name and not lock.take(0.2):     # not 0: somebody else may be looking at this very moment
                found[p.parent.name] = noted(p.parent)
            lock.free()
        return found

    def whose(self, on: dict[str, str]) -> dict[str, str]:
        """{endpoint: MINE, LIVE, DEAD, UNSURE or OTHER}"""
        runs = list(self.run.parent.iterdir())
        # both read before live(): a job that settles its request in between is then seen to be alive
        wrote, asking = {x for r in runs for x in noted(r) or []}, {r: asks(r) for r in runs}
        live = self.live()
        names = {x for r in live for x in (Colab(self.run.parent / r).name, "asura-" + r[:15])}
        old = None in live.values() and not self.first

        def one(e: str, n: str) -> str:
            if n == self.name or e in (noted(self.run) or []):
                return MINE
            if n in names or any(e in (seen or []) for seen in live.values()):
                return LIVE
            if n.startswith((PREFIX, "asura-")):
                for r in runs:
                    if noted(r) is not None and Colab(r).name == n:
                        Colab(r).note(e)
                        asking[r] = ""
                return DEAD
            if self.old_book.exists() and e in self.old_book.read_text(encoding="utf-8").split():
                return LIVE if old else DEAD
            if e in wrote:
                return DEAD
            if n != "?":
                return OTHER
            asked = [r for r in runs if asking[r] == self.cards[e]]
            mine = self.run in asked
            if not asked:
                return OTHER
            if not mine and any(r.name in live for r in asked):
                return LIVE
            if old:
                return UNSURE
            owner = self.run if mine else asked[0]
            Colab(owner).note(e)
            asking[owner] = ""
            return MINE if mine else DEAD
        # the named ones first: they settle requests, and then a nameless one is nobody's
        return {e: one(e, n) for e, n in sorted(on.items(), key=lambda x: x[1] == "?")}

    def stop(self, proof: tuple = (MINE, DEAD)) -> bool:
        """Stop this run's machine and what dead runs left on, never a live job's. True when no machine of a kind in proof is on."""
        off, left = False, "no clear answer"
        for i in range(8):
            try:
                on = self.sessions()
                kinds = self.whose(on or {})
            except (Unavailable, OSError) as e:     # OSError: a file somebody else has open for an instant
                self.say(str(e))
                on, kinds = None, {}
            self.kinds = kinds
            off = on is not None and not set(proof) & set(kinds.values())
            if on is not None:
                left = "; ".join(f"{on[e]} {e} ({k})" for e, k in kinds.items()) or "none"
            todo = [e for e, k in kinds.items() if k in (MINE, DEAD)]
            if on is not None and not todo:
                self.say("colab sessions, left on: " + left)
                return off
            for e in todo:
                self.say(f"stopping {on[e]} ({kinds[e]})")
                try:
                    self("stop", "-s", on[e] if on[e] != "?" else e)
                except Unavailable as x:
                    self.say(str(x))
            time.sleep(min(3 * i, 15))
        self.say("WARNING: gave up stopping; colab sessions, last seen on: " + left)
        return off


def noted(run: Path) -> list[str] | None:
    """The addresses of the machines a run started; None for a run of an older copy of this file."""
    f = run / "machine.txt"
    return f.read_text(encoding="utf-8").split() if f.exists() else None


def asks(run: Path) -> str:
    """The card a run asked for without learning which machine it got. Only for ORPHAN seconds: later it could be one the creator opened."""
    try:
        f = run / "asked.txt"
        return f.read_text() if time.time() - f.stat().st_mtime < ORPHAN else ""
    except OSError:         # never asked, or that run is ending and has just thrown it away
        return ""


def cloud_worker(run: Path) -> None:
    """Owns the machine from start to stop, whatever happens to the chat or queue job that asked for it."""
    sys.path.insert(0, str(HERE.parent))
    from job_queue import Lock  # the queue's own file lock: the system frees it if this process dies
    (run / "machine.txt").touch()       # before the lock: a live worker without it counts as an older copy's
    alive = Lock(run / "worker.lock")
    alive.take(1)
    ask = json.loads((run / "request.json").read_text(encoding="utf-8"))
    d, job, colab = Path(ask["dir"]), ask["job"], Colab(run)
    log, name = colab.say, colab.name
    result, t0 = {"ok": False, "code": UNAVAILABLE, "note": ""}, time.time()
    home, slot = run.parent.parent, None
    cpu = job["blender"] == "none" and not ask.get("card")     # the queue lets such a job use the card's machine when nobody else wants it
    slots = [Lock(home / f"cloud{'_cpu' if cpu else ''}{n if n > 1 else ''}.lock") for n in range(1, (CPU_SLOTS if cpu else SLOTS) + 1)]
    old_lock = None if cpu else slots[0]        # the one lock older copies of this file know
    starting = Lock(home / "starting.lock")     # one asks colab for a machine at a time, so a nameless new one has one possible owner
    # a ticket can go to the PC instead; 240 s is enough for a dead run's machine to be stopped
    end = t0 + (240 if ask["ticket"] else 3600)
    beat, limit = run / "beat", max(job["minutes"] * 3, job["minutes"] + 15) * 60
    if ask["ticket"]:       # the queue counts from the ticket's start, and kills without fetching what is done: be earlier
        limit -= 240
    begun, changed = t0, [beat.stat().st_mtime, time.time()]

    def still_wanted() -> None:
        now = beat.stat().st_mtime
        if now != changed[0]:
            changed[:] = [now, time.time()]
        elif time.time() - changed[1] > GONE:
            raise RuntimeError("whoever asked for this job is gone")
        if time.time() - (begun if ask["ticket"] else t0) > limit:
            raise RuntimeError(f"stopped: over {limit / 60:.0f} minutes, booked for {job['minutes']:g}")
    before = after = on_since = None
    tried = False

    def cards() -> dict:
        if job["blender"] == "none":    # all tests: 1303 s on the ordinary machine's 2 cores one after another, 362 s on the big one's 8 side by side (26 Dec 2026)
            # in the card's turn too: a T4 has 2 cores and costs seven times as much, so there it is only the last resort
            return {**({"CPU --high-mem": None} if job["big"] else {}), "CPU": None, **({} if cpu else {"T4": None})}
        # 26 Dec 2026: the L4 came 4 of 23 times and every other start waits 2 minutes for each refusal; the T4 came 80 of 91 times, in 9 seconds
        return dict.fromkeys([job["gpu"] or "T4", "T4", "L4"])

    def turn(any_of: list) -> Lock:
        while True:
            for s in any_of:
                if s.take():
                    if s is old_lock or None not in colab.live().values():      # older copies cannot share: while one is alive there is one turn, as before
                        return s
                    s.free()
            if time.time() >= end:
                raise Unavailable("another job is using the Colab machine")
            time.sleep(1)

    def ready() -> None:
        """Holds the starting lock from here on, and has made sure that a machine may be asked for."""
        nonlocal slot, t0, before
        if not starting.take(max(0, end - time.time())):
            raise Unavailable("another job is still starting its Colab machine")
        if old_lock and slot is not old_lock and old_lock.take():        # free by now: an older copy must not start beside us
            slot.free()
            slot = old_lock
        colab.first = slot is old_lock
        t0 = time.time()
        if time.time() - beat.stat().st_mtime > GONE:
            raise RuntimeError("whoever asked for this job is gone")
        log("asking colab")
        before = colab.units()
        if before <= RESERVE:
            raise Unavailable(f"only {before:g} units left; the last {RESERVE:g} are kept")

    def clear() -> None:
        """Right before every request: whatever is on by now is a live job's, so a nameless newcomer is the one asked for."""
        if not colab.stop():
            raise Unavailable("colab does not say which machines are on")
        if set(colab.kinds.values()) - {LIVE}:
            raise Unavailable("a Colab machine that is not ours is on; it was left alone")
    try:
        log("waiting for the turn on Colab")      # a first line at once: the asking side gives up on a silent helper after a minute
        slot = turn(slots)
        ready()
        for gpu in (card for _ in range(2) for card in [*cards(), ""]):
            if not gpu:
                if cpu or slot is old_lock:
                    raise Unavailable("no machine is free")
                log("no second machine to be had; waiting for the first one to end")
                tried = False           # nothing of ours is on, that was just proved
                colab.wants("")
                starting.free()
                first = turn(slots[:1])
                slot.free()
                slot = first
                ready()
                continue
            still_wanted()
            clear()
            tried = True
            on_since = time.time()
            gpu, *big = gpu.split()
            colab.wants(gpu)        # without the size: colab lists only the card, and a nameless machine is known by it
            log(" ".join(["asking for", gpu, *big]))
            rc, text = colab("new", "-s", name, *big, *([] if gpu == "CPU" else ["--gpu", gpu]), timeout=240)
            if rc == 0:
                rc, text = colab("status", "-s", name)
                if rc == 0 and re.search(rf"Hardware: {gpu}\b", text):
                    result["gpu"] = gpu
                    break
                log(f"asked for {gpu}, got: {text.strip()[:200]}")
            # 502 to 504 come from something in front of colab: the machine may be starting all the same, and needs a moment to show
            unclear = rc and not re.search(r"HTTP (?!50[234])\d+|rejected|refused", text)
            if unclear:
                time.sleep(20)
            else:
                colab.wants("")
            if not colab.stop((MINE, UNSURE)):
                raise RuntimeError("could not prove the machine is off")
        log(f"{result['gpu']} is on")
        # this notes the machine's address, so it can be stopped even if colab forgets its name
        if not any(name in (colab.sessions() or {}).values() for _ in range(3)):
            raise Unavailable("colab does not list the machine it just started")
        colab.wants("")
        starting.free()
        colab.python(name, fill(WATCH, ORPHAN=ORPHAN))
        t = time.time()
        pack_run(d, job, run)
        (run / "in.sha").write_text(sha(run / "in.tar"))
        sends = [(HERE, "blender_job.py"), (run / "in.sha", "in.sha")]
        with open(run / "in.tar", "rb") as f:
            while block := f.read(CHUNK):
                p = run / f"in.tar.{len(sends) - 2:03d}"
                p.write_bytes(block)
                sends.append((p, p.name))
        for local, there in sends:
            still_wanted()
            colab.send(name, local, there)
        result["upload_seconds"] = round(time.time() - t, 1)
        log(f"sent {(run / 'in.tar').stat().st_size / 2**20:.0f} MB in {result['upload_seconds']:.0f} s")
        if "@@STARTED" not in colab.python(name, START):
            raise RuntimeError("the job did not start")
        got, stage, tick, moved = 0, "", -1, time.time()
        while True:
            still_wanted()
            colab.touch(name)       # first: the cell ends at once if nobody has asked for a while
            colab.follow(name)
            colab.fetch(name, "index.json", run / "index.json", timeout=45)
            index = json.loads((run / "index.json").read_text(encoding="utf-8"))
            state = index["state"]
            if index["tick"] != tick:
                tick, moved = index["tick"], time.time()
            elif time.time() - moved > 180:
                raise RuntimeError("the job on the Colab machine died without a word")
            if state["stage"] != stage:
                stage = state["stage"]
                log(f"{stage} {state.get('note', '')}".strip())
            for lot in index["lots"][got:]:
                with open(run / "lot.tar", "wb") as whole:
                    for part in lot["parts"]:
                        still_wanted()
                        colab.touch(name)
                        colab.fetch(name, part, run / "piece")
                        whole.write((run / "piece").read_bytes())
                unpack(run / "lot.tar", run / "got")
                got += 1
                log(f"fetched {lot['files']} file(s)")
            if index["complete"]:
                break
            time.sleep(4)
        if state.get("place_failed"):
            raise Unavailable("on the Colab machine: " + state["note"])
        result.update(ok=state["ok"], note=state.get("note", ""), setup_seconds=state.get("setup_seconds"), code=0 if state["ok"] else 1)
        if state["ok"]:
            made = json.loads((run / "got" / "out" / "run.json").read_text(encoding="utf-8"))
            bad = [k for k, h in made["files"].items() if not (run / "got" / k).is_file() or sha(run / "got" / k) != h]
            if bad:
                result.update(ok=False, code=UNAVAILABLE, note="arrived damaged: " + ", ".join(bad[:4]))
    except Unavailable as e:
        result.update(code=UNAVAILABLE, note=str(e))
    except BaseException as e:  # noqa: BLE001  the machine must be stopped whatever went wrong
        result.update(code=1, note=f"{type(e).__name__}: {e}")
    finally:
        try:
            colab.hang_up()
        except Exception as e:  # noqa: BLE001  nothing may stand between here and the stop
            result["note"] += f"  the notebook's command did not end: {e}"
        if tried:               # still under the starting lock if the start went wrong
            result["off"] = colab.stop((MINE, UNSURE))
            result["on_seconds"] = round(time.time() - on_since, 1)
            try:
                after = colab.units()
            except Unavailable:
                pass
            if not result["off"]:
                result["note"] += "  WARNING: a Colab machine may still be on. Run: python tools/blender_job.py sweep"
        result.update(units_before=before, units_after=after, seconds=round(time.time() - t0, 1))
        starting.free()
        if slot:
            slot.free()
        write_json(run / "result.json", result)
        log(json.dumps(result))
        for p in [*run.glob("in.tar*"), run / "lot.tar", run / "piece", run / "send.py", *([run / "asked.txt"] if result.get("off") else [])]:
            try:
                p.unlink(missing_ok=True)
            except OSError:
                pass
        alive.free()


def from_explorer(run: Path, *words: str) -> None:
    """Start this file as if it had been double-clicked. Explorer passes no arguments, so a two-line starter carries them."""
    starter = run / "start.pyw"
    starter.write_text(f"import runpy, sys\nsys.argv = {[str(HERE), *words]!r}\nrunpy.run_path(sys.argv[0], run_name='__main__')\n", encoding="utf-8")
    subprocess.run(["explorer.exe", str(starter)], creationflags=NOWINDOW)


# ---------------------------------------------------------------- the two places

def on_cloud(d: Path, job: dict, run: Path) -> dict:
    if job["addons"]:
        raise Unavailable("this job needs the PC's add-ons")
    write_json(run / "request.json", {"dir": str(d), "job": job, "ticket": os.environ.get("ASURA_TICKET", ""), "card": bool(os.environ.get("ASURA_CARD"))})
    sys.path.insert(0, str(HERE.parent))
    from job_queue import held
    beat, shown, asked = run / "beat", 0, time.time()
    beat.touch()
    from_explorer(run, "_cloud", str(run))
    while not (run / "result.json").exists():
        os.utime(beat)
        if (run / "log.txt").exists():
            text = (run / "log.txt").read_text(encoding="utf-8", errors="replace")
            print(text[shown:], end="", flush=True)
            shown = len(text)
            if not held(run / "worker.lock") and not (run / "result.json").exists():
                time.sleep(2)
                if not (run / "result.json").exists():
                    raise Unavailable("the Colab helper was cut off; " + ("a sweep found no machine of it on any more" if sweep() == 0 else
                                      "WARNING: its machine may still be on. Run: python tools/blender_job.py sweep"))
        elif time.time() - asked > 60:
            raise Unavailable("the Colab helper did not start (is anybody signed in to Windows?)")
        time.sleep(1)
    return json.loads((run / "result.json").read_text(encoding="utf-8"))


def free_gb() -> float:
    import ctypes

    class Mem(ctypes.Structure):
        _fields_ = [("len", ctypes.c_uint32), ("load", ctypes.c_uint32), *((k, ctypes.c_uint64) for k in "total free c d e f g".split())]
    m = Mem(len=ctypes.sizeof(Mem))
    ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(m))
    return m.free / 2**30


def on_pc(d: Path, job: dict, run: Path) -> dict:
    exe = Path(f"C:/Program Files/Blender Foundation/Blender {'.'.join(job['blender'].split('.')[:2])}/blender.exe")
    if not exe.exists():
        raise Unavailable(f"Blender {job['blender']} is not on this PC")
    end = time.time() + 60          # memory can be short for a moment while another job closes
    while free_gb() < job["memory_gb"]:
        if time.time() > end:
            raise Unavailable(f"{free_gb():.1f} GB of memory is free, the job needs {job['memory_gb']:g}")
        time.sleep(5)
    t = time.time()
    pack_run(d, job, run)
    unpack(run / "in.tar", run / "got")   # a fresh copy, so a file missing from job.json fails here too, not only in the cloud
    (run / "in.tar").unlink()
    r = blender_step(run / "got", str(exe), "pc")
    return {"ok": r["ok"], "code": 0 if r["ok"] else 1, "note": r["note"], "gpu": r["device"], "seconds": round(time.time() - t, 1)}


def run_job(d: Path, place: str) -> int:
    job = load_job(d)
    home = main_checkout() / "work" / "cloud-gpu"
    run = home / "runs" / f"{time.strftime('%m%d-%H%M%S')}-{os.getpid()}-{re.sub(r'[^A-Za-z0-9]+', '-', d.name)[:30]}"
    run.mkdir(parents=True)
    print(f"{job['what']}: {place}, notes in {run}", flush=True)
    try:
        r = on_cloud(d, job, run) if place == "cloud" else on_pc(d, job, run)
    except Unavailable as e:
        r = {"ok": False, "code": UNAVAILABLE, "note": str(e)}
    got, out = run / "got" / "out", d / "out"
    made = {}
    if got.exists() and any(got.iterdir()):
        if (got / "run.json").exists():
            made = json.loads((got / "run.json").read_text(encoding="utf-8"))
        if out.exists() and any(out.iterdir()):   # earlier results are kept, never mixed in
            shutil.move(str(out), str(d / f"out_before_{time.strftime('%m%d-%H%M%S')}"))
        shutil.copytree(got, out, dirs_exist_ok=True, copy_function=lambda a, b: (copy_to_disk(a, b), shutil.copystat(a, b)))
        shutil.rmtree(run / "got")
    sys.path.insert(0, str(HERE.parent))
    from job_queue import Lock
    writing = Lock(home / "runs.lock")      # two jobs may end together, and each alert is told once
    writing.take(30)
    book, new = home / "runs.csv", not (home / "runs.csv").exists()
    spent = round(r["units_before"] - r["units_after"], 2) if r.get("units_before") and r.get("units_after") is not None else ""
    try:
        with open(book, "a", newline="", encoding="utf-8") as f:
            w = csv.writer(f)
            if new:
                w.writerow("when job place ok seconds blender_seconds upload_seconds setup_seconds machine_on_seconds device units_spent units_left machine_off note".split())
            w.writerow([time.strftime("%Y-%m-%d %H:%M:%S"), job["what"], place, r["ok"], r.get("seconds", ""), made.get("blender_seconds", ""), r.get("upload_seconds", ""),
                        r.get("setup_seconds", ""), r.get("on_seconds", ""), made.get("device", r.get("gpu", "")), spent, r.get("units_after", ""), r.get("off", ""), r["note"]])
    except OSError as e:   # open in Excel, say
        print(f"not written to runs.csv: {e}")
    left = r.get("units_after") if r.get("units_after") is not None else r.get("units_before")
    told = home / "UNITS_ALERT.txt"
    for mark in (50, 100, 150):     # of the 200 included units; told once each
        if left is not None and 200 - left >= mark and f" {mark} of the 200" not in (told.read_text(encoding="utf-8") if told.exists() else ""):
            alert = f"{mark} of the 200 Colab units are used ({left:g} left). TELL THE ORCHESTRATOR CHAT."
            print(alert)
            with open(told, "a", encoding="utf-8") as f:
                f.write(f"{time.strftime('%Y-%m-%d %H:%M')} {alert}\n")
    writing.free()
    if r["ok"]:
        if (run / "proof.txt").exists():
            note_proof((run / "proof.txt").read_text(), job["what"])
        print(f"DONE on {place} in {r['seconds']:.0f} s ({made.get('device', '?')}), units spent {spent or 0}: {out}")
        if r["note"]:
            print(r["note"])
    else:
        print(f"{'UNAVAILABLE' if r['code'] == UNAVAILABLE else 'FAILED'} on {place}: {r['note']}")
        if (out / "blender.log").exists() and made and not made["ok"]:
            print((out / "blender.log").read_text(encoding="utf-8", errors="replace")[-1500:])
    return r["code"]


def sweep() -> int:
    run = main_checkout() / "work" / "cloud-gpu" / "runs" / f"{time.strftime('%m%d-%H%M%S')}-{os.getpid()}-sweep"
    run.mkdir(parents=True)
    from_explorer(run, "_sweep", str(run))
    for _ in range(LATE + 300):
        if (run / "result.json").exists():
            r = json.loads((run / "result.json").read_text(encoding="utf-8"))
            print(r["note"], r["sessions"])
            return 0 if r["ok"] else 1
        time.sleep(1)
    print("no answer")
    return 1


def sweep_worker(run: Path) -> None:
    sys.path.insert(0, str(HERE.parent))
    colab, end = Colab(run), time.time() + LATE
    while True:
        off = colab.stop()          # needs no turn: it leaves the machines of live jobs alone
        late = [r for r in run.parent.iterdir() if asks(r) and r.name not in colab.live()]
        if not late or time.time() > end:
            break
        colab.say("a dead job had asked for a machine that is not here yet; looking again")
        time.sleep(15)
    note = "no machine of a dead job is on" if off else "colab gave no clear answer; look at https://colab.research.google.com > Manage sessions"
    try:
        on = colab.sessions()
    except Unavailable as e:        # the asking side waits for an answer, whatever it is
        on, note = None, f"{note}; {e}"
    write_json(run / "result.json", {"ok": off, "note": note, "sessions": on})


def main() -> int:
    if sys.stdout:              # colab and Blender print signs a Windows pipe cannot take; the helper has no stdout at all
        sys.stdout.reconfigure(errors="replace")
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="do", required=True)
    for name in ("check", "book", "run"):
        s = sub.add_parser(name)
        s.add_argument("dir", type=Path)
        if name == "run":
            s.add_argument("--on", choices=("pc", "cloud"), help="default: the queue lane this runs in")
        if name == "book":
            s.add_argument("--chat", required=True)
    s = sub.add_parser("blender")
    s.add_argument("--send", action="append", default=[], help="a file or folder the script reads and that is not an argument")
    s.add_argument("--out", action="append", default=[], help="a result that is already there from an earlier run, or a folder the script writes to")
    s.add_argument("--what", default="")
    s.add_argument("--minutes", type=float, default=0)
    s.add_argument("--bring", action="append", default=[], help='only results with such a name come back, e.g. "*.png" or "arena/*"; without it all do')
    s.add_argument("--memory", type=float, default=2.5, help="GB of free memory the PC must have")
    s.add_argument("--on", choices=("pc", "cloud"))
    s.add_argument("--book", action="store_true")
    s.add_argument("--chat")
    s.add_argument("--where", choices=("pc", "cloud", "either"), default="either")
    sub.add_parser("sweep")
    sub.add_parser("_remote")
    for name in ("_cloud", "_sweep"):
        sub.add_parser(name).add_argument("run", type=Path)
    argv, words = sys.argv[1:], []
    if argv[:1] == ["blender"] and "--" in argv:    # everything after the first -- is Blender's
        argv, words = argv[:argv.index("--")], argv[argv.index("--") + 1:]
    o = ap.parse_args(argv)
    if o.do == "blender":
        o.words = words
        return as_blender(o)
    if o.do == "_remote":
        remote()
        return 0
    if o.do == "_cloud":
        cloud_worker(o.run)
        return 0
    if o.do == "_sweep":
        sweep_worker(o.run)
        return 0
    if o.do == "sweep":
        return sweep()
    d = o.dir.resolve()
    job = load_job(d)
    if why := amiss(d, job, "cloud" if o.do == "run" and lane(o.on) == "cloud" else ""):
        raise SystemExit(why)
    if o.do == "check":
        print(f"ok: {job['what']}, {sum((d / n).stat().st_size for n in job['send']) / 2**20:.1f} MB in {len(job['send'])} files, runs on {job['where']}")
        return 0
    if o.do == "book":
        return subprocess.run([sys.executable, str(HERE.parent / "job_queue.py"), "add", "--chat", o.chat, "--kind", "render", "--minutes", str(job["minutes"]),
                               "--where", job["where"], "--what", job["what"], "--", "python", HERE.as_posix(), "run", d.as_posix()]).returncode
    place = lane(o.on)
    if place == "cloud":        # booked with --after, before its folder was ready: then nobody has asked yet
        sys.path.insert(0, str(HERE.parent))
        from job_queue import load
        ticket = load(int(os.environ.get("ASURA_TICKET") or 0)) or {}
        if ticket.get("asks") and (why := unproven(d, job, max(ticket.get("minutes") or 0, float(job["minutes"])))):
            raise SystemExit(why)
    return run_job(d, place)


if __name__ == "__main__":
    if os.environ.get("ASURA_JOB_START"):
        in_blender()
    else:
        sys.exit(main())

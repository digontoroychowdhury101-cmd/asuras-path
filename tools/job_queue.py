#!/usr/bin/env python3
"""One job queue for the PC (and the cloud lane): every full test run, render and film is a numbered ticket file.

  python tools/job_queue.py add --chat NAME --kind verify --commit SHA
  python tools/job_queue.py add --chat NAME --kind render|film --minutes N --what "..." -- COMMAND ARGS...
  python tools/job_queue.py add --chat NAME --kind film --minutes N --what "..." --hold      (you drive Studio yourself)
  python tools/job_queue.py wait N | wait N --until running | list | show N | cancel N | done N

A ticket is work/orch_v/queue/tickets/NNNN.json in the main checkout, its output is logs/NNNN.log. Who holds what is an
operating-system lock on a file, never a marker folder: the system frees it the moment a process dies or the PC restarts.
The runner only starts jobs. Each job has its own keeper process (_exec) that holds the ticket's lock and writes its result, so
killing the runner stops nothing, and killing the keeper kills its whole job and puts the ticket back once.
Every command starts the runner when none is alive. A job that exits 75 says "this place is unavailable": an `either` ticket
moves to the other lane. Job environment: ASURA_LANE (pc or cloud), ASURA_TICKET, ASURA_CARD.
Film hours: while a file named FILM_BLOCK is in the queue folder only films start on the PC, which the chats keep quiet; without it
films wait and everything else runs. The cloud lane goes on, so an `either` ticket then runs there. The file goes away by itself
after the last film. A film the PC was too busy for goes back in line, and so does a Colab job that found no machine; after an hour of that
ALERTS.txt in the queue folder says so. With less than 15 GB of disk free no film starts; it waits in its place, and film hours go on.
A --hold ticket runs at any time.
"""
from __future__ import annotations

import argparse
import ctypes
import hashlib
import json
import msvcrt
import os
import re
import shlex
import shutil
import subprocess
import sys
import time
from ctypes import wintypes
from pathlib import Path

HERE = Path(__file__).resolve()
MAIN = Path(subprocess.run(["git", "-C", str(HERE.parent), "rev-parse", "--path-format=absolute", "--git-common-dir"],
                           capture_output=True, text=True, check=True).stdout.strip()).parent
Q = Path(os.environ.get("ASURA_QUEUE") or MAIN / "work" / "orch_v" / "queue")
LOCKROOT = Path(os.environ.get("ASURA_LOCKROOT") or MAIN / "work")
T, LOGS = Q / "tickets", Q / "logs"
BLOCK = Q / "FILM_BLOCK"
TAKES = Q / "FILMS_OK"    # while it exists only these films may be booked: one start of --what per line
ORDERS = Path(os.environ.get("ASURA_ORDERS") or MAIN / "outputs" / "orchestration" / "ORDERS.md")    # always the main folder's copy
ALSO = {"cutscenes": "Look-through"}    # a chat that the orders call by another name than its tickets do
TO_ONE = re.compile(r"\W*(?:Boss rigs|Bosses|Characters|Cloud GPU|Combat|Cutscenes|Effects|Look-through|Orchestrator|Pipeline|Player feel|Voss)\b[^:.]{0,30}:")    # a line for one chat
LEARN = Q / "LEARN_FROM"    # holds a time like the ones in the tickets: a job that failed after it must be explained before its chat books again
NO_FRONT = re.compile(rb"PREFLIGHT FAILED: (Studio would not come to the front|somebody is using the PC)")
BUSY = re.compile(rb"PREFLIGHT FAILED: (the PC is busy|only [\d.]+ GB of memory free)")  # what qa/film_preflight.py prints
# The old marker folders are still taken while a PC job runs, so the old lane scripts and "is heavy.lock free" stay true.
HEAVY = [LOCKROOT / "vesperhold-claude" / "heavy.lock"]
STUDIO = [LOCKROOT / "studio.lock", LOCKROOT / "vesperhold-claude" / "studio.lock"]
PRIORITY = {"ask": 0, "landing": 1, "film": 2, "render": 3}  # ask = the creator's direct request
DEFAULT = {"verify": "landing", "film": "film", "render": "render"}
# What blender_job.py says when Colab has no machine for us now: not the job's fault, so it costs no try.
CROWDED = re.compile(rb"UNAVAILABLE on cloud: (another job is |no machine is free)")
PAUSE = float(os.environ.get("ASURA_QUEUE_PAUSE") or 180)     # seconds before such a job asks again
SHOUT = float(os.environ.get("ASURA_QUEUE_SHOUT") or 3600)    # after this long without a machine it is said once in ALERTS.txt
# A Play can take about 11 GB of disk at once (Orchestrator, 24 Dec): with less free than this no film starts on the PC. A --hold does:
# restarting Studio is what frees the space.
DISK_GB = float(os.environ.get("ASURA_QUEUE_DISK_GB") or 15)
DROPS = Path(os.environ.get("ASURA_QUEUE_DROPS") or MAIN / "outputs/orchestration/evidence/pipeline/disk_drops.txt")
OVER = ("done", "failed", "cancelled")
UNAVAILABLE = 75
CLOUD_MINUTES = 25  # shortcut: one machine has stayed on for 30 minutes with its setup (24 Dec); raise it only after a longer run
# shortcut: 2 needs the two-machine runner (2679bdc4) and its proof on two real machines; set it here then
CLOUD_JOBS = int(os.environ.get("ASURA_CLOUD_JOBS") or 1)
TEST_JOBS = int(os.environ.get("ASURA_TEST_JOBS") or 2)    # Colab machines without a graphics card at once: Google gave the second one on 25 Dec
GAP_MINUTES = 20    # a job that needs no card, booked for at most this long, may use the card's machine while nothing else wants it
TICK = float(os.environ.get("ASURA_QUEUE_TICK") or 3)
STARTUP = 20 * TICK  # seconds a job's keeper may take to appear before it counts as dead
NOWINDOW, DETACHED, BREAKAWAY = 0x08000000, 0x00000008 | 0x00000200, 0x01000000


def stamp() -> str:
    return time.strftime("%Y-%m-%d %H:%M:%S")


class Lock:
    """An exclusive lock on a file; the system releases it when this process ends, however it ends."""

    def __init__(self, path: Path):
        path.parent.mkdir(parents=True, exist_ok=True)
        self.path, self.file = path, None

    def take(self, wait: float = 0) -> bool:
        end, f = time.time() + wait, open(self.path, "a+b")
        while True:
            try:
                f.seek(0)
                msvcrt.locking(f.fileno(), msvcrt.LK_NBLCK, 1)
                self.file = f
                return True
            except OSError:
                if time.time() >= end:
                    f.close()
                    return False
                time.sleep(0.05)

    def free(self) -> None:
        if self.file:
            self.file.close()
            self.file = None

    def __enter__(self):
        if not self.take(30):
            raise SystemExit(f"{self.path} has been busy for 30 s")
        return self

    def __exit__(self, *_):
        self.free()


def held(path: Path) -> bool:
    lock = Lock(path)
    free = lock.take()
    lock.free()
    return not free


def mutex() -> Lock:
    return Lock(Q / "mutex.lock")


def retry(action):
    """Windows refuses a replace or read for an instant while another process has the file open."""
    for i in range(40):
        try:
            return action()
        except PermissionError:
            if i == 39:
                raise
            time.sleep(0.05)


def path_of(n: int) -> Path:
    return T / f"{n:04d}.json"


def load(n: int) -> dict | None:
    try:
        return json.loads(retry(lambda: path_of(n).read_text(encoding="utf-8")))
    except FileNotFoundError:
        return None
    except ValueError as e:  # hand-edited into bad JSON: show it, skip it, never lose the others
        return {"n": n, "state": "unreadable", "note": f"bad JSON: {e}"}


def save(t: dict) -> None:
    tmp = T / f"{t['n']:04d}.{os.getpid()}.tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        f.write(json.dumps(t, indent=1))
        f.flush()
        os.fsync(f.fileno())        # else a power cut keeps the swap and loses the bytes: two tickets full of zeros, 26 Dec
    retry(lambda: os.replace(tmp, path_of(t["n"])))


def update(n: int, only_from: tuple[str, ...], **changes) -> dict | None:
    with mutex():
        t = load(n)
        if t is None or t["state"] not in only_from:
            return None
        t.update(changes)
        save(t)
        return t


def tickets() -> list[dict]:
    found = (load(int(p.stem)) for p in sorted(T.glob("[0-9]*.json")) if p.stem.isdigit())
    return [t for t in found if t]


def rank(t: dict):
    # every 2 hours of waiting lifts a ticket one step, up to a landing's, so renders are not starved
    p = PRIORITY[t["priority"]]
    return (max(min(p, 1), p - int((time.time() - t["added_s"]) // 7200)), t["n"])


def fits(t: dict, lane: str) -> bool:
    return lane != "cloud" or t["minutes"] <= CLOUD_MINUTES


def place(t: dict, lane: str) -> str:
    """Which machine a ticket takes. Test runs and other jobs that need no graphics card have machines of their own on Colab, beside the renders (24 Dec)."""
    return "tests" if lane == "cloud" and (t["kind"] == "verify" or t.get("cardless")) else lane


def free_gb() -> float:
    return shutil.disk_usage(MAIN).free / 2**30


def next_ticket(all_: list[dict], lane: str, full: set[str] = frozenset(), most: float = 1e9, room: bool = True) -> dict | None:
    """most: the longest job that may start; room: is there disk enough for a film on the PC?"""
    state, films = {t["n"]: t["state"] for t in all_}, lane == "pc" and BLOCK.exists()
    ready = [t for t in all_ if t["state"] == "ready" and t["where"] in (lane, "either") and fits(t, lane)
             and place(t, lane) not in full and (t["hold"] or (t["kind"] == "film") == films) and state.get(t["after"], "done") in OVER
             and t.get("not_before", 0) <= time.time() and t["minutes"] <= most
             and (room or lane != "pc" or t["kind"] != "film" or t["hold"])]
    return min(ready, key=rank, default=None)


def next_start(all_: list[dict], lane: str, busy: list[str], room: bool = True) -> tuple[dict | None, str]:
    """The ticket to start and the place it takes. The card's machine, idle and asked for by nobody, takes a short job that needs no card."""
    full = {p for p in busy if busy.count(p) >= {"cloud": CLOUD_JOBS, "tests": TEST_JOBS}.get(p, 1)}
    pick = next_ticket(all_, lane, full, room=room)
    if pick or lane != "cloud" or "cloud" in full:
        return pick, place(pick, lane) if pick else lane
    if any(t["state"] == "ready" and t["where"] == lane == place(t, lane) and t.get("not_before", 0) > time.time() for t in all_):
        return None, lane       # Colab just refused a job its card; it asks again in a moment
    return next_ticket(all_, lane, most=GAP_MINUTES), lane


# ---------------------------------------------------------------- the job's keeper

def bind(child: subprocess.Popen) -> int:
    """Put a child that was started suspended in a job object that dies with this process, then let it run: no part of a stopped job is
    left. Nothing may break away: Git Bash does so with every program it starts when it is allowed to (24 Dec: a cancelled test run went on)."""
    class Basic(ctypes.Structure):
        _fields_ = [("a", ctypes.c_int64), ("b", ctypes.c_int64), ("flags", wintypes.DWORD), ("c", ctypes.c_size_t), ("d", ctypes.c_size_t),
                    ("e", wintypes.DWORD), ("f", ctypes.c_size_t), ("g", wintypes.DWORD), ("h", wintypes.DWORD)]

    class Extended(ctypes.Structure):
        _fields_ = [("basic", Basic), ("io", ctypes.c_uint64 * 6), ("mem", ctypes.c_size_t * 4)]
    k = ctypes.WinDLL("kernel32", use_last_error=True)
    k.CreateJobObjectW.restype = wintypes.HANDLE
    k.CreateJobObjectW.argtypes = [ctypes.c_void_p, wintypes.LPCWSTR]
    k.SetInformationJobObject.argtypes = [wintypes.HANDLE, ctypes.c_int, ctypes.c_void_p, wintypes.DWORD]
    k.AssignProcessToJobObject.argtypes = [wintypes.HANDLE, wintypes.HANDLE]
    job, info = k.CreateJobObjectW(None, None), Extended()
    info.basic.flags = 0x2000  # KILL_ON_JOB_CLOSE
    if not (job and k.SetInformationJobObject(job, 9, ctypes.byref(info), ctypes.sizeof(info))
            and k.AssignProcessToJobObject(job, int(child._handle))):
        child.kill()
        raise OSError(ctypes.get_last_error(), "job object")
    ctypes.WinDLL("ntdll").NtResumeProcess(wintypes.HANDLE(int(child._handle)))
    return job


def folders(t: dict, lane: str) -> list[Path]:
    return [] if lane != "pc" else HEAVY + (STUDIO if t["kind"] == "film" else [])


def clear_folders(t: dict | None = None) -> None:
    """Remove old-style lock folders this queue made (all of them, or one ticket's). Anybody else's stay."""
    for d in HEAVY + STUDIO:
        try:
            owner = (d / "owner").read_text(encoding="utf-8")
        except OSError:
            continue
        if owner.startswith("owner=queue " if t is None else f"owner=queue {t['n']} "):
            shutil.rmtree(d, ignore_errors=True)


def take_folders(t: dict, lane: str) -> str | None:
    for d in folders(t, lane):
        try:
            d.mkdir(parents=True)
            (d / "owner").write_text(f"owner=queue {t['n']} {t['chat']} {t['what']}\nsince={stamp()}\n", encoding="utf-8")
        except FileExistsError:
            clear_folders(t)
            return str(d)
    return None


def bash() -> str:
    # never System32\bash.exe, which is WSL
    git = Path(shutil.which("git") or "C:/Program Files/Git/cmd/git.exe").resolve()
    for root in git.parents:
        if (root / "bin" / "bash.exe").exists() and (root / "usr").exists():
            return str(root / "bin" / "bash.exe")
    raise SystemExit("Git Bash not found")


def execute(n: int, lane: str) -> None:
    lock = Lock(T / f"{n:04d}.lock")
    if not lock.take(5):
        return
    t = load(n)
    if not t or t["state"] != "running":
        return
    limit = max(t["minutes"] * 3, t["minutes"] + 15) * 60
    with open(LOGS / f"{n:04d}.log", "ab") as log:
        began = log.tell()
        log.write(f"--- ticket {n} on {lane}, try {t['tries']}, {stamp()}: {t['command']}\n".encode())
        log.flush()
        env = {**os.environ, "PATH": f"{MAIN / 'work/bin/py3shim'}{os.pathsep}{os.environ['PATH']}", "ASURA_LANE": lane, "ASURA_TICKET": str(n), "PYTHONUTF8": "1",
               "ASURA_CARD": "1" if t.get("took") == "cloud" else ""}     # blender_job.py: this job has the card's machine
        start = time.time()
        child = None if t["hold"] else subprocess.Popen([bash(), "-c", t["command"]], cwd=t["cwd"], env=env, stdin=subprocess.DEVNULL,
                                                        stdout=log, stderr=subprocess.STDOUT, creationflags=NOWINDOW | 4)  # suspended
        job = bind(child) if child else None  # noqa: F841  held until this process ends
        state, note, code = None, "", None
        while state is None:
            time.sleep(min(TICK, 1))
            code = child.poll() if child else None
            now = load(n)
            if now is None or now["state"] in ("cancelled", "done"):
                state = "gone" if now is None else now["state"]
            elif code is not None:
                state = "done" if code == 0 else "failed"
            elif time.time() - start > limit:
                state, note = "failed", f"stopped: over {limit / 60:.0f} minutes, booked for {t['minutes']:g}"
        log.write(f"--- ticket {n} {state} exit={code} {note} {stamp()}\n".encode())
    other = "cloud" if lane == "pc" else "pc"
    if code == UNAVAILABLE and t["where"] == "either" and not t.get("moved") and fits(t, other):
        update(n, ("running",), state="ready", where=other, moved=True, note=f"{lane} was unavailable, moved to {other}")
    elif code == UNAVAILABLE and t["where"] == lane == "cloud" and CROWDED.search((LOGS / f"{n:04d}.log").read_bytes()[began:]):
        since = t.get("crowded_since") or start
        long = time.time() - since >= SHOUT
        note = f"no Colab machine for it since {time.strftime('%H:%M', time.localtime(since))}, asks again after a pause"
        update(n, ("running",), state="ready", tries=t["tries"] - 1, crowded_since=since, not_before=time.time() + PAUSE, shouted=long or bool(t.get("shouted")), note=note)
        if long and not t.get("shouted"):
            with open(Q / "ALERTS.txt", "a", encoding="utf-8") as f:
                f.write(f"{stamp()} ticket {n} ({t['chat']}: {t['what']}) has found {note}. TELL THE ORCHESTRATOR CHAT.\n")
    elif code == UNAVAILABLE and t["where"] == lane == "cloud" and t["tries"] < 3:     # Colab was slow or full, or another job was starting its machine
        update(n, ("running",), state="ready", note=f"Colab was unavailable at {stamp()[11:16]}, back in line")
    elif code and t["kind"] == "film" and BUSY.search((LOGS / f"{n:04d}.log").read_bytes()[began:]):
        update(n, ("running",), state="ready", tries=t["tries"] - 1, note=f"the PC was too busy at {stamp()[11:16]}, back in line")
    elif code and t["kind"] == "film" and t["tries"] < 3 and NO_FRONT.search((LOGS / f"{n:04d}.log").read_bytes()[began:]):
        update(n, ("running",), state="ready", not_before=time.time() + PAUSE, note=f"Studio did not come to the front at {stamp()[11:16]}, back in line")
    else:
        update(n, ("running", state), state=state, exit=code, note=note, ended=stamp())
    clear_folders(t)
    # leaving closes the job object, which ends anything the job left behind


# ---------------------------------------------------------------- the runner

def spawn(args: list[str], detach: bool) -> None:
    with open(LOGS / "runner.log", "ab") as out:
        for extra in (BREAKAWAY, 0):  # breakaway is refused inside some job objects
            try:
                subprocess.Popen([sys.executable, str(HERE), *args], cwd=str(MAIN), stdin=subprocess.DEVNULL, stdout=out, stderr=out,
                                 creationflags=(DETACHED if detach else NOWINDOW) | extra, close_fds=True)
                return
            except PermissionError:
                continue
    raise SystemExit("could not start a process")


def beat_age(lane: str) -> float:
    try:
        return time.time() - (Q / f"runner-{lane}.beat").stat().st_mtime
    except FileNotFoundError:
        return 1e9


def ensure(lane: str) -> None:
    """Start the lane's runner if none is alive; replace one whose heartbeat stopped for two minutes."""
    if "ASURA_TICKET" in os.environ:    # inside a job a new runner would end with that job; the next call from outside starts it
        return
    lock, beat = Q / f"runner-{lane}.lock", Q / f"runner-{lane}.beat"
    if (Q / "STOP").exists():
        return
    if held(lock):
        if beat_age(lane) < 120:
            return
        time.sleep(4 * TICK)  # the PC may only just have woken from sleep
        if beat_age(lane) < 120 or not held(lock):
            return
        subprocess.run(["taskkill", "/F", "/PID", beat.read_text().split()[0]], capture_output=True)
    spawn(["run", "--lane", lane], True)


said_low = 0.0


def films_wait(free: float) -> None:
    """Loud, but once in ten minutes: a film is ready and only the disk is in its way."""
    global said_low
    if time.time() - said_low < 600:
        return
    said_low = time.time()
    line = f"{stamp()} FILMS WAIT: only {free:.1f} GB of disk free, need {DISK_GB:g}"
    print(line, flush=True)
    try:
        DROPS.parent.mkdir(parents=True, exist_ok=True)
        with open(DROPS, "a", encoding="utf-8") as f:
            f.write(line + "\n")
    except OSError as e:
        print(f"{stamp()} not written to {DROPS}: {e}", flush=True)


def step(lane: str, blocked: str | None) -> str | None:
    """One look at the tickets: put dead jobs back, start the next one. Returns what it is waiting on, if anything."""
    busy: list[str] = []
    for t in tickets():
        if t["state"] != "running" or t.get("lane") != lane:
            continue
        if held(T / f"{t['n']:04d}.lock") or time.time() - t["started_s"] < STARTUP and not t.get("seen"):
            busy.append(t.get("took") or place(t, lane))
            if not t.get("seen") and held(T / f"{t['n']:04d}.lock"):
                update(t["n"], ("running",), seen=True)
        elif t["hold"] or t["tries"] >= 2:
            update(t["n"], ("running",), state="failed", note="its process died" + ("" if t["hold"] else " twice"), ended=stamp())
        elif update(t["n"], ("running",), state="ready", note="its process died, put back in line"):
            print(f"{stamp()} ticket {t['n']} died, back in line", flush=True)
    if lane == "pc" and busy:
        return None
    if lane == "pc":
        clear_folders()
    found, free = tickets(), free_gb() if lane == "pc" else DISK_GB
    pick, took = next_start(found, lane, busy, free >= DISK_GB)
    held_back = free < DISK_GB and next_start(found, lane, busy)[0] != pick
    if held_back:
        films_wait(free)
    if not pick:
        if lane == "pc" and BLOCK.exists() and not held_back:  # nothing is running and no film can start
            BLOCK.unlink(missing_ok=True)
            print(f"{stamp()} film hours are over", flush=True)
        return None
    blocker = take_folders(pick, lane)
    if blocker:
        if blocker != blocked:
            print(f"{stamp()} waiting: {blocker} is held by somebody outside the queue", flush=True)
        return blocker
    if update(pick["n"], ("ready",), state="running", lane=lane, took=took, tries=pick["tries"] + 1, seen=False, started=stamp(), started_s=time.time(), note=""):
        print(f"{stamp()} ticket {pick['n']} starts", flush=True)
        spawn(["_exec", str(pick["n"]), "--lane", lane], False)
    return None


def nightly() -> None:
    """Once a night, between 3 and 6: the four checks for finished work that never reached the game."""
    report, now = Q / "ship_check.txt", time.localtime()
    if not 3 <= now.tm_hour < 6 or report.exists() and time.time() - report.stat().st_mtime < 12 * 3600:
        return
    report.write_text(f"started {stamp()}\n", encoding="utf-8")
    with open(report, "ab") as out:
        subprocess.Popen([sys.executable, str(HERE.parent / "ship_check.py")], cwd=str(MAIN), stdin=subprocess.DEVNULL, stdout=out,
                         stderr=out, env={**os.environ, "PYTHONUTF8": "1"}, creationflags=NOWINDOW)


def sweep() -> None:
    """Stop any Colab machine a dead job left on; the machines of live jobs are left alone."""
    if "ASURA_QUEUE" in os.environ:  # a test queue never touches the real machines
        return
    with open(LOGS / "runner.log", "ab") as out:
        subprocess.Popen([sys.executable, str(HERE.parent / "blender_job.py"), "sweep"], cwd=str(MAIN), stdin=subprocess.DEVNULL,
                         stdout=out, stderr=out, creationflags=NOWINDOW)


def run(lane: str) -> None:
    lock = Lock(Q / f"runner-{lane}.lock")
    if not lock.take(1):
        return
    print(f"{stamp()} runner {lane} up, pid {os.getpid()}", flush=True)
    if lane == "cloud":
        sweep()
    blocked = None
    while not (Q / "STOP").exists():
        (Q / f"runner-{lane}.beat").write_text(f"{os.getpid()} {stamp()}\n")
        blocked = step(lane, blocked)
        if lane == "pc":
            nightly()
        time.sleep(TICK)
    print(f"{stamp()} runner {lane} stopped by the STOP file", flush=True)


# ---------------------------------------------------------------- commands

def lanes() -> list[str]:
    # the cloud lane runs only once it has been opened (a file named CLOUD_OPEN in the queue folder)
    return ["pc"] + (["cloud"] if (Q / "CLOUD_OPEN").exists() else [])


def line(t: dict) -> str:
    when = t.get("ended") or t.get("started") or t.get("added", "")
    return (f"{t['n']:04d} {t['state']:<10} {t.get('kind', ''):<7} {t.get('where', ''):<6} {t.get('minutes', 0):>4g} min  {when}  "
            f"{t.get('chat', '')}: {t.get('what', '')} {t.get('note', '')}").rstrip()


def cardless(command: str) -> bool:
    """A blender_job.py job whose job.json says "blender": "none" runs on Colab's machine without a graphics card, however it is booked."""
    m = re.search(r"""blender_job\.py['"]?\s+['"]?run['"]?\s+(?:'([^']+)'|"([^"]+)"|(\S+))""", command)
    try:
        return bool(m) and json.loads((Path(m[1] or m[2] or m[3]) / "job.json").read_text(encoding="utf-8-sig")).get("blender") == "none"
    except (OSError, ValueError, AttributeError):
        return False    # blender_job.py itself says what is wrong with the job


def take_script(command: str, cwd: Path) -> Path | None:
    """The script a film runs in Studio, or nothing (a hold, or a picture job for blender_job.py)."""
    found = [cwd / re.sub(r"^/([a-z])/", r"\1:/", w) for w in re.findall(r"[^\s'\"]+\.(?:py|sh)(?=['\"\s]|$)", command)]
    return next((p for p in found if p.is_file()), None) if found and found[0].name != "blender_job.py" else None


def dry_mark(script: Path) -> tuple[Path, str]:
    return script.with_name(script.name + ".dry_ok"), hashlib.sha256(script.read_bytes()).hexdigest()


def dry(o: argparse.Namespace, ap: argparse.ArgumentParser) -> int:
    """Runs a take's script against its stand-in, or one item of a cloud job's folder. A pass is remembered: change the script and it runs again."""
    script, words = Path(o.script), o.command[1:] if o.command[:1] == ["--"] else o.command
    if not script.exists() or not words:
        ap.error("dry SCRIPT -- COMMAND: the take's script, then the command that runs it against its stand-in; for a cloud job its folder, then the command for one item")
    line = [bash(), "-o", "pipefail", "-c", words[0] if len(words) == 1 else shlex.join(words)]
    if script.is_dir():
        sys.path.insert(0, str(HERE.parent))
        import blender_job
        code = blender_job.rehearse(script, line)
        print("one item ran through" if code == 0 else f"the one item failed, exit {code}")
        return code
    code = subprocess.run(line).returncode
    mark, digest = dry_mark(script)
    if code == 0:
        mark.write_text(digest, encoding="utf-8")
    print(f"dry run {'passed: ' + mark.name if code == 0 else f'failed, exit {code}'}")
    return code


def trouble(command: str, cwd: Path, where: str, minutes: float = 0) -> str:
    """What a look before the booking finds: a script that is not there or cannot run, a job folder with something missing."""
    try:
        words = shlex.split(command)
        words += shlex.split(words[words.index("-c") + 1]) if "-c" in words[:3] else []
    except (ValueError, IndexError):
        return ""
    at = lambda w: cwd / re.sub(r"^/([a-z])/", r"\1:/", w)
    unproven = ""
    scripts = [at(w) for w in words if w.endswith(".py") and not re.search(r"[$*]", w) and ("cd" not in words or at(w) == Path(w))]
    tool = next((i for i, w in enumerate(words) if w.endswith("blender_job.py")), None)
    if tool is not None and words[tool + 1:tool + 2] == ["run"] and "cd" not in words:
        sys.path.insert(0, str(HERE.parent))
        import blender_job
        try:
            d = at(words[tool + 2])
            job = blender_job.load_job(d)
            scripts += [d / n for n in job["send"] if n.endswith(".py")]
            if where != "pc" and (why := blender_job.amiss(d, job, where)):
                return why
            unproven = where != "pc" and blender_job.unproven(d, job, max(minutes, float(job["minutes"])))
        except (SystemExit, IndexError) as e:
            return str(e)
    for p in scripts:
        if not p.is_file():
            return f"{p} is not there"
        try:
            compile(p.read_bytes(), str(p), "exec")
        except (SyntaxError, ValueError) as e:
            return f"{p} cannot run: {e}"
    sys.path.insert(0, str(HERE.parent))
    import twice_named
    for p in scripts:
        for line in twice_named.twice(p.read_text(encoding="utf-8-sig")):
            return f"{p}: one name for two things: {line}"
    # shortcut: only names nobody defined; a wrong argument or a wrong field shows when the script runs through once
    seen = subprocess.run([sys.executable, "-m", "pyflakes", *map(str, scripts)], capture_output=True, text=True).stdout if scripts else ""
    return next((line for line in seen.splitlines() if "undefined name '" in line), "") or unproven or ""


def unstarted(sha: str) -> list[str]:
    """Tests of this commit that nothing starts: the question verify_all.sh asks first, and stops at (ticket 1321)."""
    git = lambda *a: subprocess.run(["git", *a], capture_output=True, text=True, encoding="utf-8").stdout
    names = git("show", f"{sha}:tools/verify_all.sh")
    files = [line.split(":", 1)[1] for line in git("grep", "-L", "@lune/", sha, "--", ":(top,glob)tools/test_*.luau").splitlines()]
    return [f for f in files if Path(f).stem not in names]


def add(o: argparse.Namespace, ap: argparse.ArgumentParser) -> None:
    words = o.command[1:] if o.command[:1] == ["--"] else o.command
    # one word is a shell line as typed; several are quoted back into one
    command = words[0] if len(words) == 1 else " ".join("'" + w.replace("'", "'\\''") + "'" for w in words)
    if o.kind == "verify" and o.commit:
        sha = subprocess.run(["git", "rev-parse", "--verify", o.commit + "^{commit}"], capture_output=True, text=True)
        if sha.returncode:
            ap.error(f"no such commit: {o.commit}")
        if o.where == "either":
            ap.error("a test run is for --where pc or --where cloud: they are two different commands")
        if lost := unstarted(sha.stdout.strip()):
            ap.error(f"nothing starts {', '.join(lost)}: no @lune/ in it and no line in tools/verify_all.sh, so the run would stop at once. Give it a line there")
        if o.where == "cloud":
            sys.path.insert(0, str(HERE.parent))
            import verify_cloud
            if why := verify_cloud.refusal(sha.stdout.strip()):
                ap.error(f"{sha.stdout.strip()[:9]} is not for Colab: {why}")
        how = "python '" + (HERE.parent / "verify_cloud.py").as_posix() if o.where == "cloud" else "bash '" + (HERE.parent / "verify_once.sh").as_posix()
        command = f"{how}' {sha.stdout.strip()} t$ASURA_TICKET"
        o.what, o.minutes = o.what or f"full test run of {sha.stdout.strip()[:8]}", o.minutes or (CLOUD_MINUTES if o.where == "cloud" else 20)
    if bool(command) == o.hold:
        ap.error("give a command after --, or --commit for a verify, or --hold")
    if not o.minutes or o.minutes <= 0 or not o.what:
        ap.error("--minutes and --what are needed")
    if LEARN.exists():
        since = LEARN.read_text(encoding="utf-8").strip()
        if bad := [t["n"] for t in tickets() if t["state"] == "failed" and t["chat"] == o.chat and (t.get("ended") or "") > since and not t.get("why")]:
            ap.error(f"ticket {bad[0]} failed and nobody wrote why. First: job_queue.py why {bad[0]} \"L07 or NEW: the cause; what stops it next time\"  (lessons: outputs/orchestration/LESSONS.md)")
    if o.kind == "film" and TAKES.exists():
        names = [s.strip() for s in TAKES.read_text(encoding="utf-8").splitlines() if s.strip() and not s.startswith("#")]
        if not o.what.startswith(tuple(names)):
            ap.error("this film is not on the list of takes. --what must begin with one of: " + "; ".join(names))
    if o.kind == "film" and o.where == "pc" and (script := take_script(command, Path.cwd())):
        mark, digest = dry_mark(script)
        if not mark.is_file() or mark.read_text(encoding="utf-8") != digest:
            ap.error(f"{script.name} has not run dry as it stands now. First: job_queue.py dry {script.as_posix()} -- COMMAND that runs it once, first line to last, against its stand-in")
    if o.where == "cloud" and not fits({"minutes": o.minutes}, "cloud"):
        ap.error(f"the cloud lane takes jobs of at most {CLOUD_MINUTES} minutes: use --where pc, or split the job")
    if o.after is None and (why := trouble(command, Path.cwd(), o.where, o.minutes)):
        ap.error("this job is not booked: " + why)
    with mutex():
        n = max((int(p.stem) for p in T.glob("[0-9]*.json") if p.stem.isdigit()), default=0) + 1
        save({"n": n, "chat": o.chat, "kind": o.kind, "what": o.what, "where": o.where, "priority": o.priority or DEFAULT[o.kind],
              "minutes": o.minutes, "after": o.after, "hold": o.hold, "command": command, "cwd": os.getcwd(), "cardless": cardless(command), "asks": o.after is not None,
              "state": "ready", "tries": 0, "added": stamp(), "added_s": time.time(), "note": ""})
    print(f"ticket {n}\noutput: {LOGS / f'{n:04d}.log'}", flush=True)
    news(o.chat)


def news(chat: str, seen_now: bool = True) -> None:
    """New lines of the orders for this chat, at most eight: messages wait unread behind a long turn, but everybody books. It never stops a booking."""
    try:
        lines = ORDERS.read_text(encoding="utf-8", errors="replace").splitlines()
        seen = Q / "orders_seen" / (re.sub(r"\W", "-", chat) + ".txt")
        old = set(seen.read_text(encoding="utf-8", errors="replace").splitlines()) if seen.exists() else set(lines)     # the first time everything counts as read
        # by its name with a capital, since "bosses" and "combat" are also plain words
        names = "|".join(n[0].upper() + "(?i:" + re.sub(r"[- ]", "[- ]", n[1:]) + ")" for n in (chat, ALSO.get(chat, chat)))
        mine, everybody = re.compile(rf"\b(?:{names})\b|(?i:^#+ {re.escape(chat)}\b)"), re.compile(r"every chat|everybody|all chats|^#+ everyone\b", re.I)
        # a long line names several chats: what is shown begins where this one is named
        short = lambda s: s if len(s) <= 300 else (f"{s[:40]} ... " if (m := mine.search(s)) and m.start() > 60 else "") + s[m.start() if m and m.start() > 60 else 0:][:260] + " ..."
        head, own, others = "", [], []
        for s in lines:
            head = s if s.startswith("#") else head
            if s.strip() and s not in old:
                if mine.search(s) or mine.search(head) and not TO_ONE.match(s):
                    own.append((head, s))
                elif everybody.search(s) or everybody.search(head) and not TO_ONE.match(s):
                    others.append((head, s))
        found, last = [], ""        # its own orders first, so a long part for everybody cannot push them out
        for head, s in own + others:
            found += [s] if head in ("", last) else [head] if s == head else [head, s]
            last = head
        if found:
            more = [f"... and {len(found) - 7} more lines there"] if len(found) > 8 else []
            text = "\n".join(["NEW ORDERS for you (outputs/orchestration/ORDERS.md):", *map(short, found[:8 - len(more)] + more)])
            code = sys.stdout.encoding or "utf-8"
            print(text.encode(code, "replace").decode(code), flush=True)
        if seen_now:
            seen.parent.mkdir(parents=True, exist_ok=True)
            seen.write_text("\n".join(lines), encoding="utf-8")
    except Exception as e:      # noqa: BLE001  whatever is wrong with that file, the booking stands
        try:
            print(f"(the orders could not be read: {type(e).__name__})", flush=True)
        except (OSError, ValueError):       # nobody reads any more (add ... | head -1): no reason to end with an error
            sys.stdout = open(os.devnull, "w")


def wait(n: int, until: str, minutes: float) -> int:
    end = time.time() + minutes * 60
    while time.time() < end:
        t = load(n)
        if t is None:
            print(f"ticket {n} does not exist")
            return 2
        if t["state"] in OVER or (until == "running" and t["state"] == "running" and held(T / f"{n:04d}.lock")):
            print(line(t))
            return 0 if t["state"] in ("done", "running") else 1
        for lane in lanes():
            ensure(lane)
        time.sleep(2 * TICK)
    print(f"ticket {n} is still not over")
    return 3


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="do", required=True)
    a = sub.add_parser("add")
    a.add_argument("--chat", required=True)
    a.add_argument("--kind", required=True, choices=DEFAULT)
    a.add_argument("--what", default="")
    a.add_argument("--minutes", type=float)
    a.add_argument("--where", choices=("pc", "cloud", "either"), default="pc")
    a.add_argument("--priority", choices=PRIORITY)
    a.add_argument("--after", type=int, help="start only once this ticket is over")
    a.add_argument("--commit", help="verify only: the commit to test in a clean copy")
    a.add_argument("--hold", action="store_true", help="no command: the slot is yours from `wait N --until running` to `done N`")
    a.add_argument("command", nargs=argparse.REMAINDER)
    for name in ("show", "cancel", "done", "wait", "_exec"):
        s = sub.add_parser(name)
        s.add_argument("n", type=int)
        if name == "wait":
            s.add_argument("--until", choices=("over", "running"), default="over")
            s.add_argument("--minutes", type=float, default=600)
        if name == "_exec":
            s.add_argument("--lane", required=True)
    s = sub.add_parser("why", help="the cause of a failed job, so that it is not made again")
    s.add_argument("n", type=int)
    s.add_argument("text")
    s = sub.add_parser("dry", help="run a take's script against its stand-in, or one item of a cloud job's folder; no film and no long cloud job is booked before that passed")
    s.add_argument("script")
    s.add_argument("command", nargs=argparse.REMAINDER)
    sub.add_parser("list").add_argument("--all", action="store_true")
    sub.add_parser("run").add_argument("--lane", choices=("pc", "cloud"), default="pc")
    o = ap.parse_args()
    T.mkdir(parents=True, exist_ok=True)
    LOGS.mkdir(parents=True, exist_ok=True)
    if o.do == "_exec":
        execute(o.n, o.lane)
        return 0
    if o.do == "run":
        run(o.lane)
        return 0
    if o.do == "wait":
        code = wait(o.n, o.until, o.minutes)
        news((load(o.n) or {}).get("chat") or "nobody", seen_now=False)     # it may be another chat that waits
        return code
    if o.do == "dry":
        return dry(o, ap)
    if o.do == "add":
        add(o, ap)
    elif o.do == "cancel":
        t = update(o.n, ("ready", "running"), state="cancelled", ended=stamp())
        print(line(t) if t else f"ticket {o.n} is not waiting or running")
    elif o.do == "done":
        t = update(o.n, ("running",), state="done", ended=stamp())
        print(line(t) if t else f"ticket {o.n} is not running")
    elif o.do == "why":
        t = update(o.n, ("failed",), why=o.text.strip()) if len(o.text.strip()) >= 20 else None
        print(f"ticket {o.n}: noted" if t else f"ticket {o.n} has not failed, or the text is too short")
        return 0 if t else 1
    elif o.do == "show":
        print(json.dumps(load(o.n), indent=1))
    for lane in lanes():
        ensure(lane)
    if o.do == "list":
        for t in tickets():
            if o.all or t["state"] not in OVER:
                print(line(t))
        for lane in lanes():
            print(f"runner {lane}: " + (f"alive, last beat {beat_age(lane):.0f} s ago" if held(Q / f"runner-{lane}.lock") else "starting"))
    return 0


if __name__ == "__main__":
    sys.exit(main())

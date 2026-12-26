"""tools/job_queue.py on a throwaway queue: order, results, a killed runner, a killed job, cancel, hold and the move to the
other lane. Real processes, a few minutes; Windows only, so it is not in verify_all. Run: python tools/test_job_queue.py"""
import json
import os
import subprocess
import sys
import tempfile
import time
from pathlib import Path

TOOL = str(Path(__file__).with_name("job_queue.py"))
D = Path(tempfile.mkdtemp(prefix="asura_queue_"))
ENV = {**{k: v for k, v in os.environ.items() if k != "ASURA_TICKET"}, "ASURA_QUEUE": str(D / "q"), "ASURA_LOCKROOT": str(D / "work"), "ASURA_QUEUE_TICK": "0.5",
       "ASURA_QUEUE_PAUSE": "2", "ASURA_QUEUE_SHOUT": "7", "ASURA_QUEUE_DROPS": str(D / "drops.txt"), "ASURA_QUEUE_DISK_GB": "0.1", "ASURA_ORDERS": str(D / "orders.md")}
HEAVY = D / "work" / "vesperhold-claude" / "heavy.lock"
checks = [0, 0]


def check(name, ok):
    checks[0 if ok else 1] += 1
    print("ok  " if ok else "FAIL", name, flush=True)


def q(*args):
    r = subprocess.run([sys.executable, TOOL, *args], env=ENV, capture_output=True, text=True, timeout=180)
    return r.returncode, r.stdout + r.stderr


def add(command, kind="render", minutes="5", *more):
    code, out = q("add", "--chat", "t", "--kind", kind, "--minutes", minutes, "--what", "x", *more, *([] if command is None else ["--", command]))
    assert code == 0, out
    return int(out.split()[1])


def ticket(n):
    return json.loads(q("show", str(n))[1])


def until(what, seconds=60):
    end = time.time() + seconds
    while time.time() < end:
        if what():
            return True
        time.sleep(0.3)
    return False


def runner_pid(lane="pc"):
    return int((D / "q" / f"runner-{lane}.beat").read_text().split()[0])


def kill(pid):  # this process only, as a crash would
    subprocess.run(["taskkill", "/F", "/PID", str(pid)], capture_output=True)


def keeper_pid(n):
    out = subprocess.run(["powershell", "-NoProfile", "-c", "Get-CimInstance Win32_Process -Filter \"Name like 'python%'\" | "
                          f"Where-Object {{ $_.CommandLine -match 'job_queue.py\\W+_exec {n} ' }} | ForEach-Object ProcessId"], capture_output=True, text=True).stdout.split()
    return [int(p) for p in out]


def text(name):
    p = D / name
    return p.read_text().split() if p.exists() else []


w = D.as_posix()
try:
    # order: a landing's test run goes before renders that were booked first; one at a time
    a = add(f"echo a-in >> {w}/order; until [ -e {w}/go ]; do sleep 0.3; done; echo a-out >> {w}/order")
    until(lambda: text("order") == ["a-in"])
    check("a running job holds the old heavy.lock folder", (HEAVY / "owner").exists())
    b = add(f"echo b >> {w}/order")
    c = add(f"echo c >> {w}/order", "verify")
    d = add(f"echo d >> {w}/order; exit 3", "render", "5", "--after", str(b))
    (D / "go").write_text("")
    check("wait reports success", q("wait", str(b))[0] == 0)
    check("wait reports failure", q("wait", str(d))[0] == 1 and ticket(d)["exit"] == 3)
    check("one at a time, landings first, --after obeyed", text("order") == ["a-in", "a-out", "c", "b", "d"])
    check("the folder is gone after the job", until(lambda: not HEAVY.exists(), 20))

    # kill the runner while a job runs: the job finishes, the next command starts a new runner, the waiting ticket still runs
    a = add(f"echo in >> {w}/r; sleep 8; echo out >> {w}/r")
    b = add(f"echo next >> {w}/r")
    until(lambda: text("r") == ["in"])
    old = runner_pid()
    kill(old)
    check("killed runner: both tickets finish", q("wait", str(b))[0] == 0 and ticket(a)["state"] == "done")
    check("killed runner: a new one took over", runner_pid() != old)
    check("killed runner: the job ran once and nothing was lost", text("r") == ["in", "out", "next"])

    # kill a job's keeper: its whole process tree ends, the ticket goes back once, then fails if killed again
    a = add(f"echo go >> {w}/k; sleep 8; echo end >> {w}/k")
    until(lambda: text("k") == ["go"])
    for pid in keeper_pid(a):
        kill(pid)
    check("killed job: it runs again and finishes", q("wait", str(a))[0] == 0 and ticket(a)["tries"] == 2)
    time.sleep(9)
    check("killed job: the first try's commands died with it", text("k") == ["go", "go", "end"])

    # a job that uses the queue does not start a runner of its own: that one would die with the job
    r = subprocess.run([sys.executable, TOOL, "list"], env={**ENV, "ASURA_QUEUE": str(D / "q2"), "ASURA_TICKET": "1"}, capture_output=True, text=True)
    time.sleep(2)
    check("no runner is started from inside a job", r.returncode == 0 and not list((D / "q2").glob("runner-*.beat")))

    # cancel stops everything the job started, also a script inside a script (24 Dec: a cancelled verify went on for 11 minutes)
    a = add(f"bash -c 'bash -c \"echo go >> {w}/x; sleep 6; echo end >> {w}/x\"; true'; true")
    until(lambda: text("x") == ["go"])
    q("cancel", str(a))
    time.sleep(9)
    check("cancelled job: nothing it started goes on", text("x") == ["go"])
    a = add(f"echo go >> {w}/k2; sleep 90")
    for i in (1, 2):
        until(lambda: len(text("k2")) == i)
        for pid in keeper_pid(a):
            kill(pid)
    check("killed twice: it fails and frees the slot", q("wait", str(a))[0] == 1 and "twice" in ticket(a)["note"])

    # kill both at once, as a power cut would
    a, b = add(f"echo go >> {w}/p; sleep 8; echo end >> {w}/p"), add(f"echo b >> {w}/p")
    until(lambda: text("p") == ["go"])
    pids = keeper_pid(a)
    kill(runner_pid())
    for pid in pids:
        kill(pid)
    check("runner and job killed together: the lock folder is stale", HEAVY.exists())
    check("runner and job killed together: both tickets still finish", q("wait", str(a))[0] == 0 and q("wait", str(b))[0] == 0)

    # cancel: waiting and running
    a, b = add(f"echo in >> {w}/c1; sleep 90; echo no >> {w}/c"), add(f"echo no >> {w}/c")
    until(lambda: text("c1") == ["in"])
    q("cancel", str(b))
    q("cancel", str(a))
    c = add(f"echo yes >> {w}/c")
    check("cancel ends a running job, skips a waiting one, and the next runs", q("wait", str(c))[0] == 0 and text("c") == ["yes"])

    # a ticket file edited by hand into nonsense does not stop the others
    a = add("true")
    q("wait", str(a))
    (D / "q" / "tickets" / f"{a:04d}.json").write_text("{oops")
    b = add("true")
    check("a broken ticket file stops nobody", q("wait", str(b))[0] == 0 and "unreadable" in q("list")[1])

    # hold: the slot is the chat's until done; a film also takes both Studio folders
    a, b = add(None, "film", "5", "--hold"), add("true")
    check("hold: wait --until running", q("wait", str(a), "--until", "running")[0] == 0 and (D / "work" / "studio.lock").exists())
    check("hold: nothing else runs", ticket(b)["state"] == "ready")
    q("done", str(a))
    check("hold: done frees it", q("wait", str(b))[0] == 0 and not (D / "work" / "studio.lock").exists())

    # somebody outside the queue holds heavy.lock: wait for them, never remove it
    until(lambda: not HEAVY.exists(), 20)
    HEAVY.mkdir(parents=True)
    (HEAVY / "owner").write_text("owner=someone else")
    a = add("true")
    time.sleep(3)
    check("an outside heavy.lock is respected", ticket(a)["state"] == "ready" and HEAVY.exists())
    (HEAVY / "owner").unlink()
    HEAVY.rmdir()
    check("and the ticket runs when it goes", q("wait", str(a))[0] == 0)

    # either: exit 75 on one lane moves it to the other
    a = add('[ "$ASURA_LANE" = cloud ] || exit 75', "render", "5", "--where", "either")
    until(lambda: ticket(a)["where"] == "cloud", 30)
    (D / "q" / "CLOUD_OPEN").write_text("")
    check("either: moves to the other lane when the first is unavailable", q("wait", str(a))[0] == 0 and ticket(a)["lane"] == "cloud")
    # the cloud lane takes short jobs only
    code, out = q("add", "--chat", "t", "--kind", "render", "--minutes", "26", "--what", "x", "--where", "cloud", "--", "true")
    check("a long job is refused for the cloud", code == 2 and "at most 25 minutes" in out)
    a = add('[ "$ASURA_LANE" = pc ]', "render", "26", "--where", "either")
    check("a long either job runs on the PC", q("wait", str(a))[0] == 0 and ticket(a)["lane"] == "pc")
    a = add("exit 75", "render", "26", "--where", "either")
    check("a long job the PC cannot do fails instead of waiting for ever", q("wait", str(a), "--minutes", "1")[0] == 1)
    # the cloud lane runs one job at a time, two once ASURA_CLOUD_JOBS says so; each of a pair ends only if the other is there too
    pair = [f"echo {me} >> {w}/{{0}}; for i in $(seq 40); do grep -q {other} {w}/{{0}} && exit 0; sleep 0.2; done; exit 1" for me, other in (("x", "y"), ("y", "x"))]
    # test runs have machines of their own there: one and a render meet, two test runs do too, a third waits
    both = [add(p.format("beside"), kind, "5", "--where", "cloud") for p, kind in zip(pair, ("render", "verify"))]
    check("a test run goes beside a render on Colab", [q("wait", str(n))[0] for n in both] == [0, 0])
    tests = [add(p.format("tests"), "verify", "5", "--where", "cloud") for p in pair]
    late = add(f"cp {w}/tests {w}/late", "verify", "25", "--where", "cloud")     # too long for the card's idle machine
    check("two test runs at once", [q("wait", str(n))[0] for n in tests] == [0, 0])
    check("and a third waits for a machine", q("wait", str(late))[0] == 0 and any(ticket(n)["ended"] <= ticket(late)["started"] for n in tests))
    # nobody wants the card's machine: a short job without a card takes it, and a job that comes back from there is placed anew
    long = [add(f"until [ -e {w}/gap ]; do sleep 0.3; done", "verify", "5", "--where", "cloud") for _ in range(2)]
    until(lambda: all(ticket(n)["state"] == "running" for n in long))
    gap = add(f'[ -e {w}/gap ] || {{ [ "$ASURA_CARD" = 1 ] && touch {w}/oncard {w}/gap; echo "UNAVAILABLE on cloud: no machine is free"; exit 75; }}; [ -z "$ASURA_CARD" ]',
              "verify", "20", "--where", "cloud")
    check("a third test run takes the card's idle machine", until(lambda: (D / "oncard").exists()) and [ticket(n)["took"] for n in long] == ["tests"] * 2)
    check("sent back, it goes to a test machine when one is free", q("wait", str(gap))[0] == 0 and ticket(gap)["took"] == "tests")
    sys.path.insert(0, str(Path(TOOL).parent))
    from job_queue import next_start
    t = lambda n, kind, minutes=5, **more: {"n": n, "kind": kind, "minutes": minutes, "where": "cloud", "state": "ready", "priority": "ask" if kind == "verify" else "render",
                                            "added_s": time.time(), "after": None, "hold": False, **more}
    start = lambda busy, *all_: (lambda pick, took: (pick and pick["n"], took))(*next_start(list(all_), "cloud", busy))
    both = ["tests", "tests"]
    check("a job that needs the card goes first", start(both, t(1, "verify"), t(2, "render")) == (2, "cloud"))
    check("a test run in the gap counts for the card's machine", start(["cloud", *both], t(1, "verify"), t(2, "render"))[0] is None
          and start(["cloud", "tests"], t(1, "verify"), t(2, "render")) == (1, "tests"))
    check("a long one does not fill the gap", start(both, t(1, "verify", 22))[0] is None and start(both, t(1, "verify", 20)) == (1, "cloud"))
    check("nor any while a job that was refused its card is about to ask again", start(both, t(1, "verify"), t(2, "render", not_before=time.time() + 60))[0] is None)
    # a job without a graphics card takes the test machine even when it is booked as a render, so it never holds up the renders
    (D / "small job").mkdir()
    (D / "small job" / "job.json").write_text('{"what": "x", "script": "a.py", "expect": ["out/a.txt"], "minutes": 5, "where": "cloud", "blender": "none"}')
    (D / "small job" / "a.py").write_text("print(1)\n")
    (D / "blender_job.py").write_text(f"""import time
open(r"{D / 'small'}", "a").write("x\\n")
for _ in range(40):
    if "y" in open(r"{D / 'small'}").read(): raise SystemExit(0)
    time.sleep(0.2)
raise SystemExit(1)
""")
    small = [int(q("add", "--chat", "t", "--kind", "render", "--minutes", "5", "--what", "x", "--where", "cloud", "--", "python",
                   f"{w}/blender_job.py", "run", f"{w}/small job")[1].split()[1]), add(pair[1].format("small"), "render", "5", "--where", "cloud")]
    check("a render without a graphics card goes beside a real render", [q("wait", str(n))[0] for n in small] == [0, 0])
    check("because the queue read its job.json", [ticket(n)["cardless"] for n in small] == [True, False])
    def commit(**files):    # the newest commit GitHub has, with these files changed; nothing points at it
        index = {**os.environ, "GIT_INDEX_FILE": str(D / "index")}
        g = lambda *a, text="": subprocess.run(["git", "-C", str(Path(TOOL).parent), *a], env=index, input=text, capture_output=True, text=True, check=True).stdout.strip()
        base = g("merge-base", "HEAD", "origin/ux/onboarding-overhaul")
        g("read-tree", base)
        for name in files.values():
            g("update-index", "--add", "--cacheinfo", f"100644,{g('hash-object', '-w', '--stdin', text='x')},{name}")
        return g("commit-tree", g("write-tree"), "-p", base, "-m", "x")
    book = lambda sha: q("add", "--chat", "t", "--kind", "verify", "--commit", sha, "--where", "cloud")
    code, out = book(commit(a="src/x.luau"))
    check("a commit's test run for Colab is booked with its own command", code == 0 and "verify_cloud.py" in ticket(int(out.split()[1]))["command"]
          and ticket(int(out.split()[1]))["minutes"] == 25)
    q("cancel", out.split()[1])
    for name in ("tools/job_queue.py", "tools/verify_cloud.py", "work/x/uploads.json", "assets/concept-art/x.txt", "assets/x.png", "keys/id_rsa"):
        code, out = book(commit(a="src/x.luau", b=name))
        check(f"but not with {name} in it", code == 2 and "test this one on the PC" in out and name in out)
    code, out = book(commit(a="tools/test_nobody_starts_it.luau"))
    check("nor with a test that nothing starts", code == 2 and "nothing starts tools/test_nobody_starts_it.luau" in out)
    a = add(f"[ -e {w}/colab ] || {{ touch {w}/colab; exit 75; }}", "verify", "5", "--where", "cloud")
    check("a test that Colab had no machine for goes back in line", q("wait", str(a))[0] == 0 and ticket(a)["tries"] == 2)
    a = add("exit 75", "verify", "5", "--where", "cloud")
    check("but not for ever", q("wait", str(a), "--minutes", "1")[0] == 1 and ticket(a)["tries"] == 3)
    # Colab full, or its machine taken: the ticket waits a little and asks again as often as it takes, and it is said once when that lasts
    full = f'echo x >> {w}/asked; [ "$(wc -l < {w}/asked)" -gt 6 ] || {{{{ echo "UNAVAILABLE on cloud: {{}}"; exit 75; }}}}'
    a = add(full.format("another job is using the Colab machine"), "render", "5", "--where", "cloud")
    check("a job that finds Colab's machine taken six times still runs", q("wait", str(a))[0] == 0 and ticket(a)["tries"] == 1 and len(text("asked")) == 7)
    said = D / "q" / "ALERTS.txt"
    check("and that is said once when it lasts", said.exists() and said.read_text(encoding="utf-8").count(f"ticket {a} ") == 1)
    a = add('echo "UNAVAILABLE on cloud: arrived damaged: x"; exit 75', "render", "5", "--where", "cloud")
    check("any other trouble still counts", q("wait", str(a), "--minutes", "1")[0] == 1 and ticket(a)["tries"] == 3)
    one = [add(p.format("one"), "render", "5", "--where", "cloud") for p in pair]
    check("one cloud job at a time by default", q("wait", str(one[0]))[0] == 1)
    q("wait", str(one[1]))
    (D / "q" / "STOP").write_text("")
    until(lambda: "runner cloud stopped" in (D / "q" / "logs" / "runner.log").read_text())
    time.sleep(1)
    (D / "q" / "STOP").unlink()
    ENV["ASURA_CLOUD_JOBS"] = "2"
    two = [add(p.format("two"), "render", "5", "--where", "cloud") for p in pair]
    third = add(f"cp {w}/two {w}/third", "render", "5", "--where", "cloud")
    check("two at once when switched on", [q("wait", str(n))[0] for n in two] == [0, 0])
    check("and a third waits for a place", q("wait", str(third))[0] == 0 and ticket(third)["started_s"] >= min(ticket(n)["started_s"] for n in two) + 0.5
          and any(ticket(n)["ended"] <= ticket(third)["started"] for n in two))

    # film hours: films wait for the FILM_BLOCK file; while it is there nothing else starts on the PC
    marker = D / "q" / "FILM_BLOCK"
    film = add("true", "film")
    busy = add(f"[ -e {w}/quiet ] || {{ echo 'PREFLIGHT FAILED: the PC is busy: 99% CPU over a minute'; exit 1; }}", "film")
    check("without the marker a film waits and other jobs run", q("wait", str(add("true")))[0] == 0 and ticket(film)["state"] == "ready")
    marker.write_text("")
    rest = add("true")
    cloud = [add("true", "render", "5", "--where", where) for where in ("either", "cloud")]
    log = D / "q" / "logs" / f"{busy:04d}.log"
    again = until(lambda: log.exists() and log.read_text().count("PREFLIGHT") >= 3)
    check("a film refused by a busy PC goes back in line", again and ticket(film)["state"] == "done" and ticket(busy)["state"] in ("ready", "running"))
    check("in film hours nothing else starts on the PC", ticket(rest)["state"] == "ready" and marker.exists())
    check("in film hours the cloud lane goes on, and an either job goes there",
          until(lambda: all(ticket(n)["state"] == "done" for n in cloud)) and [ticket(n)["lane"] for n in cloud] == ["cloud"] * 2 and marker.exists())
    (D / "quiet").write_text("")
    check("film hours end after the last film, then the rest runs", [q("wait", str(n))[0] for n in (busy, rest)] == [0, 0] and not marker.exists())

    # too little disk: films wait in their place, film hours go on, a hold still starts, and it is said once
    def restart(disk):
        runner = D / "q" / "logs" / "runner.log"
        before = runner.read_text().count("runner pc stopped")
        (D / "q" / "STOP").write_text("")
        until(lambda: runner.read_text().count("runner pc stopped") > before)
        time.sleep(1)
        (D / "q" / "STOP").unlink()
        ENV["ASURA_QUEUE_DISK_GB"] = disk
    restart("999999")
    marker.write_text("")
    film, rest = add("true", "film"), add("true")
    hold = add(None, "film", "5", "--hold")
    check("a full disk: a hold still starts", q("wait", str(hold), "--until", "running")[0] == 0)
    q("done", str(hold))
    time.sleep(4)
    drops = (D / "drops.txt").read_text(encoding="utf-8") if (D / "drops.txt").exists() else ""
    check("a film waits in its place without using a try, and film hours go on",
          (ticket(film)["state"], ticket(film)["tries"], ticket(rest)["state"]) == ("ready", 0, "ready") and marker.exists())
    check("and that is said once, not every three seconds", drops.count("FILMS WAIT: only") == 1 and "need 999999" in drops)
    restart("0.1")
    check("with room again the film runs, then the rest", [q("wait", str(n))[0] for n in (film, rest)] == [0, 0] and not marker.exists())

    # the list of takes: while it exists a film that is not on it is refused when it is booked, other kinds are not
    takes = D / "q" / "FILMS_OK"
    takes.write_text("# takes\n\nTAKE 1\n", encoding="utf-8")
    book = lambda kind, what: q("add", "--chat", "t", "--kind", kind, "--minutes", "5", "--what", what, "--", "true")
    refused, booked = book("film", "one more look"), book("film", "TAKE 1: the parry")
    check("a film that is not on the list is refused, one on it and other jobs are booked",
          refused[0] != 0 and "not on the list" in refused[1] and booked[0] == 0 and book("render", "one more look")[0] == 0)
    takes.write_text("# nothing\n", encoding="utf-8")
    check("an empty list refuses every film", book("film", "TAKE 1: the parry")[0] != 0)

    # a failed job must be explained before its chat books again; older failures and other chats do not count
    takes.unlink()
    learn = D / "q" / "LEARN_FROM"
    learn.write_text("2099-01-01 00:00:00", encoding="utf-8")
    broken = add("exit 3")
    q("wait", str(broken))
    check("a failure from before the start time holds nobody up", book("render", "next")[0] == 0)
    for n in [t for t in range(1, broken) if ticket(t)["state"] == "failed"]:
        q("why", str(n), "NEW: broken on purpose by this test")
    learn.write_text("2020-01-01 00:00:00", encoding="utf-8")
    held_up, other = book("render", "next"), q("add", "--chat", "u", "--kind", "render", "--minutes", "5", "--what", "x", "--", "true")
    check("an unexplained failure stops the next booking of that chat only", held_up[0] != 0 and f"ticket {broken} failed" in held_up[1] and other[0] == 0)
    check("too short a reason is not taken", q("why", str(broken), "oops")[0] == 1)
    check("with the cause written the chat books again",
          q("why", str(broken), "NEW: exit 3 on purpose; nothing to stop")[0] == 0 and book("render", "next")[0] == 0)

    # a job that would fail at once is not booked
    (D / "good.py").write_text("print(1)\n")
    (D / "half.py").write_text("print(1\n")
    (D / "name.py").write_text("print(nobody_made_this)\n")
    (D / "twice.py").write_text("b = [1]\ndef draw():\n    return b[0]\nfor b in range(3):\n    pass\nprint(draw())\n")
    (D / "job").mkdir()
    (D / "job" / "job.py").write_text("print(1)\n")
    (D / "job" / "job.json").write_text(json.dumps({"what": "x", "script": "job.py", "expect": ["out/a.txt"], "minutes": 2, "files": ["gone.txt"]}))
    look = lambda *words: q("add", "--chat", "look", "--kind", "render", "--minutes", "5", "--what", "x", "--", *words)
    tool = str(Path(__file__).with_name("blender_job.py"))
    for name, words, says in (("a script that is not there", ("python", str(D / "none.py")), "is not there"), ("half a script", ("python", str(D / "half.py")), "cannot run"),
                              ("a name nobody defined", ("python", str(D / "name.py")), "undefined name"), ("one name for two things", ("python", str(D / "twice.py")), "counts with the same name"),
                              ("a job folder without one of its files", ("python", tool, "run", str(D / "job")), "gone.txt is not a file")):
        code, text = look(*words)
        check(f"not booked: {name}", code != 0 and says in text)
    (D / "job" / "gone.txt").write_text("here now")
    check("the same jobs are booked once mended", look("python", str(D / "good.py"))[0] == 0 and look("python", tool, "run", str(D / "job"))[0] == 0)
    # neither is a long job for Colab whose script never ran through (the refusals only: a booking that is taken would ask Google for a machine)
    (D / "long").mkdir()
    (D / "long" / "job.py").write_text("print(1)\n")
    (D / "long" / "job.json").write_text(json.dumps({"what": "x", "script": "job.py", "expect": ["out/a.txt"], "minutes": 5, "where": "cloud", "blender": "none"}))
    code, text = q("add", "--chat", "look", "--kind", "render", "--minutes", "14", "--where", "cloud", "--what", "x", "--", "python", tool, "run", str(D / "long"))
    check("not booked: a long job for Colab whose script never ran through", code != 0 and "has not run through yet" in text)
    # who books sees the new orders that name them, once, and no booking hangs on that file
    orders = D / "orders.md"
    book_as = lambda chat: q("add", "--chat", chat, "--kind", "render", "--minutes", "5", "--what", "x", "--", "true")
    says = lambda out: out[1].split("NEW ORDERS", 1)[1].splitlines()[1:] if "NEW ORDERS" in out[1] else []
    code, text = book_as("boss-rigs")
    check("without an orders file a job is booked", code == 0 and "ticket" in text)
    orders.write_text("## 25 Dec: old\n- Boss rigs: an old order\n", encoding="utf-8")
    check("the first time everything counts as read", says(book_as("boss-rigs")) == [] and says(book_as("bosses")) == [])
    orders.write_text("## 26 Dec: new \u2192\n- Boss rigs: the hand first\n- Combat: not for them, all bosses wait\n## FOR EVERY CHAT: rule\n- Effects: a line for one chat\nCode first.\n" + orders.read_text(encoding="utf-8"), encoding="utf-8")
    shown = book_as("boss-rigs")
    check("new orders are shown with their heading, others' are not",
          shown[0] == 0 and [s[:12] for s in says(shown)] == ["## 26 Dec: n", "- Boss rigs:", "## FOR EVERY", "Code first."])
    check("the ticket is still named first", shown[1].startswith("ticket "))
    check("and only once", says(book_as("boss-rigs")) == [])
    orders.write_text("## boss-rigs\n" + "".join(f"{i}. do\n" for i in range(20)) + orders.read_text(encoding="utf-8"), encoding="utf-8")
    shown = says(q("wait", str(int(book_as("bosses")[1].split()[1])), "--minutes", "1"))
    check("a word like bosses names nobody", shown == [])
    shown = says(book_as("boss-rigs"))
    check("at most eight lines, and it says how many more", len(shown) == 8 and shown[-1] == "... and 14 more lines there")
    n = int(book_as("boss-rigs")[1].split()[1])
    orders.write_text("Boss rigs: while you waited\n" + orders.read_text(encoding="utf-8"), encoding="utf-8")
    check("whoever waits sees them too", any("while you waited" in s for s in says(q("wait", str(n), "--minutes", "1"))))
    check("and again when they book, for somebody else may have waited", any("while you waited" in s for s in says(book_as("boss-rigs"))))
    orders.write_text("## FOR EVERY CHAT: long\n" + "".join(f"{i}. rule\n" for i in range(20)) + "Boss rigs: the check is yours\n- Effects: theirs\n" + orders.read_text(encoding="utf-8")
                      + "## boss-rigs\n- 20:40: stop now\n", encoding="utf-8")
    shown = says(book_as("boss-rigs"))
    check("a long part for everybody does not push out their own", len(shown) == 8 and shown[1] == "Boss rigs: the check is yours" and shown[3] == "- 20:40: stop now")
    orders.write_text("## effects (everybody who touches one)\nLook first.\n" + orders.read_text(encoding="utf-8"), encoding="utf-8")
    check("everybody is every chat", len(says(book_as("boss-rigs"))) == 2)
    (D / "q" / "orders_seen" / "boss-rigs.txt").write_bytes(b"\xff\xfe half")
    check("a half-written memory heals", says(book_as("boss-rigs")) and says(book_as("boss-rigs")) == [])
    orders.write_text("Boss rigs: nobody reads this\n" + orders.read_text(encoding="utf-8"), encoding="utf-8")
    p = subprocess.Popen([sys.executable, TOOL, "add", "--chat", "boss-rigs", "--kind", "render", "--minutes", "5", "--what", "x", "--", "true"], env=ENV, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    p.stdout.readline()
    p.stdout.close()
    check("a reader who has gone makes no booking fail", p.wait(60) == 0)
    book_as("boss-rigs")        # what nobody saw is shown again here
    orders.write_text("- " + "Effects: a word. " * 40 + "Boss rigs: the thumb. " + "Pipeline: a word. " * 40 + "\n" + orders.read_text(encoding="utf-8"), encoding="utf-8")
    shown = says(book_as("boss-rigs"))
    check("a long line is cut to where the chat is named", len(shown) == 1 and len(shown[0]) < 320 and "Boss rigs: the thumb." in shown[0])
    orders.unlink()
    orders.mkdir()
    check("a broken orders file stops nobody", book_as("boss-rigs")[0] == 0 and q("wait", str(n), "--minutes", "1")[0] == 0)
    # a take goes into Studio only after its script ran dry, exactly as it stands
    take = D / "take.py"
    take.write_text("import sys\nsys.exit(1 if 'bad' in sys.argv else 0)\n")
    film = lambda: q("add", "--chat", "take", "--kind", "film", "--minutes", "5", "--what", "x", "--after", "1", "--", "python", str(take))
    check("no film before a dry run", "has not run dry" in film()[1])
    check("a failed dry run counts for nothing", q("dry", str(take), "--", "python", str(take), "bad")[0] != 0 and film()[0] != 0)
    check("after a dry run that passed it is booked", q("dry", str(take), "--", "python", str(take), "--dry")[0] == 0 and film()[0] == 0)
    take.write_text(take.read_text() + "# changed\n")
    check("a changed script runs dry again", film()[0] != 0)
finally:
    (D / "q" / "STOP").write_text("")
print(f"job queue: {checks[0]} passed, {checks[1]} failed  ({D})")
sys.exit(1 if checks[1] else 0)

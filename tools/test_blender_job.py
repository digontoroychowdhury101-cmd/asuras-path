"""The Blender job runner's failure paths, with a pretend colab: python tools/test_blender_job.py (a few seconds, starts nothing real)."""
import contextlib
import io
import json
import os
import subprocess
import sys
import tarfile
import tempfile
import threading
import time
import unittest
import warnings
from contextlib import contextmanager
from pathlib import Path
from unittest import mock

if os.name != "nt":      # the queue it shares locks with is Windows only
    print("SKIP test_blender_job: it tests the PC side of the runner, run it on the PC")
    raise SystemExit(0)
sys.path.insert(0, str(Path(__file__).resolve().parent))
import blender_job as bj  # noqa: E402
import job_queue  # noqa: E402
from job_queue import Lock  # noqa: E402

LINE = "[{0}] gpu-{0} | Hardware: T4 | Shape: STANDARD | Variant: GPU"


class Clock:
    """Real time, except that sleeping takes none."""
    skipped = 0

    def __getattr__(self, name):
        return getattr(time, name)

    def time(self):
        return time.time() + self.skipped

    def sleep(self, seconds):
        self.skipped += seconds


def line(name):
    """"?x" is a machine at gpu-x whose name colab forgot; a bare "?" is at gpu-lost."""
    return LINE.format(name) if name[0] != "?" else LINE.format("?").replace("gpu-?", "gpu-" + (name[1:] or "lost"))


def work(home, n=1, ticket="7", card=False, **more):
    """One helper process's whole life, as run number n; its machine is called name(n)."""
    d, run = home / f"job{n}", home / "runs" / f"1223-000000-{n}-t"
    run.mkdir(parents=True), d.mkdir()
    (d / "job.py").write_text("pass")
    (d / "job.json").write_text(json.dumps({"what": "t", "script": "job.py", "expect": ["out/a.png"], "minutes": 1, **more}))
    touch(home, n)
    bj.write_json(run / "request.json", {"dir": str(d), "job": bj.load_job(d), "ticket": ticket, "card": card})
    bj.cloud_worker(run)
    return {**json.loads((run / "result.json").read_text()), "log": (run / "log.txt").read_text(encoding="utf-8") if (run / "log.txt").exists() else ""}


def name(n):
    return f"{bj.PREFIX}1223-000000-{n}"


def touch(home, n):
    beat, now = home / "runs" / f"1223-000000-{n}-t" / "beat", bj.time.time()
    beat.touch()
    os.utime(beat, (now, now))


@contextmanager
def other(home, n=9, slot="", notes=""):
    """Another worker that is alive. notes: the address it wrote down; None makes it an older copy of the runner."""
    run = home / "runs" / f"1223-000000-{n}-t"
    locks = [Lock(run / "worker.lock")] + ([Lock(home / slot)] if slot else [])
    if notes is not None:
        (run / "machine.txt").write_text(notes)
    for x in locks:
        assert x.take()
    try:
        yield locks[-1]
    finally:
        for x in locks:
            x.free()


class FakeColab:
    """Answers like the real tool and remembers which machines are on."""

    def __init__(self, units=200.0, on=(), **fail):
        self.units, self.on, self.fail, self.calls = units, list(on), fail, []

    def __call__(self, colab, *args, timeout=0):
        what = args[0]
        self.calls.append(args)
        if what in self.fail:
            answer = self.fail[what]
            if callable(answer):
                answer = answer(self, args)
            if answer:
                return answer
        if what == "usage":
            return 0, f"Current balance: {self.units:.2f} compute units"
        if what == "sessions":
            return 0, "\n".join(map(line, self.on)) or "[colab] No active sessions found on server."
        if what == "new":
            self.on.append(args[2])
            return 0, "[colab] Session READY."
        if what == "status":
            return 0, LINE.format(args[2])
        if what == "stop":
            self.on = [n for n in self.on if n != args[2] and not (n[0] == "?" and args[2] == "gpu-" + (n[1:] or "lost"))]
        return 0, ""


@unittest.skipUnless(os.name == "nt", "the runner's PC side is Windows only")
class Worker(unittest.TestCase):
    def go(self, fake, GONE=90, job=lambda home: work(home), follow=lambda colab, name: None):
        with tempfile.TemporaryDirectory() as tmp, mock.patch.object(bj.Colab, "__call__", lambda s, *a, **k: fake(s, *a, **k)), \
                mock.patch.object(bj, "time", Clock()), mock.patch.object(bj, "GONE", GONE), mock.patch.object(bj.Colab, "follow", follow):
            return job(Path(tmp) / "home")

    def test_the_helper_speaks_before_it_waits_its_turn(self):
        said = []
        with mock.patch.object(bj.Colab, "say", lambda s, t: said.append(t)), mock.patch("job_queue.Lock.take", lambda s, wait=0: "cloud" not in s.path.name):
            r = self.go(FakeColab())
        self.assertIn("waiting", said[0])
        self.assertEqual((r["code"], r["note"]), (75, "another job is using the Colab machine"))

    def test_a_cell_follows_the_job_and_is_hung_up_before_the_stop(self):
        told, looks, cells, home = [], [], [], []

        def popen(args, **k):
            told.append(("follow", bj.time.time()))
            self.assertEqual(Path(args[args.index("-f") + 1]).read_text(), bj.fill(bj.FOLLOW, ORPHAN=bj.ORPHAN))
            cells.append(mock.Mock(poll=lambda: 1 if len(told) < 2 else None, kill=lambda: told.append(("hung up", 0))))      # the first connection is lost
            return cells[-1]

        def download(f, args):
            looks.append(1)
            touch(home[0], 1)
            state = {"stage": "blender"} if len(looks) < 60 else {"stage": "blender", "ok": False, "done": True}
            Path(args[4]).write_text(json.dumps({"state": state, "lots": [], "complete": "done" in state, "tick": len(looks)}))
        fake = FakeColab(exec=(0, "@@STARTED"), download=download, stop=lambda f, a: told.append(("stop", 0)))
        with mock.patch.object(bj.subprocess, "Popen", popen):
            r = self.go(fake, job=lambda h: home.append(h) or work(h), follow=bj.Colab.follow)
        self.assertEqual((r["code"], r["note"], len(looks)), (1, "", 60))
        self.assertEqual([t[0] for t in told], ["follow", "follow", "hung up", "stop"])
        self.assertGreaterEqual(told[1][1] - told[0][1], 60)
        cells[-1].wait.assert_called()

    def test_a_command_that_will_not_end_does_not_keep_the_machine(self):
        def stuck(colab):
            raise subprocess.TimeoutExpired("colab", 10)
        fake = FakeColab(exec=(1, "x"))
        with mock.patch.object(bj.Colab, "hang_up", stuck):
            r = self.go(fake)
        self.assertEqual((r["off"], fake.on), (True, []))
        self.assertIn("did not end", r["note"])

    def test_a_ticket_stops_before_the_queue_does(self):
        """The queue kills a one-minute ticket after 16 minutes, counted from its start; the wait for the turn is part of that."""
        for ticket, most in (("7", 12), ("", 16)):
            looks = []

            def job(home):
                def download(f, args):
                    looks.append(1)
                    touch(home, 1)
                    Path(args[4]).write_text(json.dumps({"state": {"stage": "blender"}, "lots": [], "complete": False, "tick": len(looks)}))
                fake.fail = {"exec": (0, "@@STARTED"), "download": download}
                return work(home, ticket=ticket)
            fake = FakeColab()
            r = self.go(fake, GONE=9999, job=job)
            self.assertIn(f"over {most} minutes", r["note"])
            self.assertEqual((r["off"], fake.on), (True, []))
            self.assertLess(abs(len(looks) * 4 / 60 - most), 1)

    def test_the_following_cell_ends_with_the_job(self):
        with tempfile.TemporaryDirectory() as tmp:
            top, naps = Path(tmp).as_posix(), []
            (Path(tmp) / "job" / "out").mkdir(parents=True)

            def nap(seconds):
                naps.append(seconds)
                (Path(tmp) / "job" / "out" / "blender.log").write_text("Fra:1\nFra:2 Sample 64\n")
                bj.write_json(Path(tmp) / "index.json", {"state": {"stage": "blender" if len(naps) < 3 else "done", "done": len(naps) >= 3}})
            with mock.patch("time.sleep", nap), mock.patch("builtins.print") as said:
                (Path(tmp) / "polled").touch()
                exec(bj.fill(bj.FOLLOW, ORPHAN=600).replace("/content", top), {})
        self.assertEqual([" ".join(c.args) for c in said.call_args_list],
                         ["0.0 min, starting", *["0.0 min, blender Fra:2 Sample 64"] * 2, "0.0 min, done Fra:2 Sample 64"])

    def test_box_signs_from_colab_do_not_crash_a_windows_pipe(self):
        with tempfile.TemporaryDirectory() as d:
            (Path(d) / "job.py").write_text("")
            (Path(d) / "job.json").write_text(json.dumps({"what": "\u2502", "script": "job.py", "expect": ["out/a.png"], "minutes": 1}))
            r = subprocess.run([sys.executable, str(bj.HERE), "check", d], capture_output=True, text=True,
                               env={**os.environ, "PYTHONIOENCODING": "", "PYTHONUTF8": "0"})
            self.assertEqual((r.returncode, r.stdout[:5]), (0, "ok: ?"), r.stderr)

    def test_no_card_free_is_unavailable(self):
        fake = FakeColab(new=(1, "Backend returned HTTP 503"))
        r = self.go(fake)
        self.assertEqual((r["code"], r["off"]), (75, True))
        self.assertEqual([c[4] for c in fake.calls if c[0] == "new"], ["T4", "L4"])

    def test_the_t4_is_asked_for_first_unless_the_job_names_another(self):
        def order(**more):
            fake = FakeColab(new=(1, "HTTP 503"))
            self.go(fake, job=lambda home: work(home, minutes=30, **more))
            return " ".join(c[4] for c in fake.calls if c[0] == "new")
        self.assertEqual([order(), *(order(gpu=g) for g in ("L4", "T4", "G4"))], ["T4 L4", "L4 T4", "T4 L4", "G4 T4 L4"])

    def test_start_that_timed_out_but_came_on_is_stopped(self):
        def new(f, args):
            if args[4] != "T4":
                return 1, "HTTP 503"
            f.on.append("?")
            return 1, "Allocation request for T4 timed out."
        fake = FakeColab(new=new)
        self.assertEqual(self.go(fake)["code"], 75)
        self.assertEqual(fake.on, [])

    def test_a_gateway_error_is_not_a_refusal(self):
        for http in (502, 503, 504):
            def new(f, args):
                if args[4] == "T4":
                    f.late = True       # it comes on a little after the error
                return 1, f"Backend returned HTTP {http} while allocating {args[4]}"

            def sessions(f, args):
                if f.late and bj.time.skipped > 10:
                    f.on, f.late = ["?"], False
            fake = FakeColab(new=new, sessions=sessions)
            fake.late = False
            self.assertEqual((self.go(fake)["code"], fake.on, fake.late), (75, [], False), f"HTTP {http}: a machine is left on")

    def test_a_job_without_blender_gets_a_machine_without_a_card(self):
        fake = FakeColab(exec=(1, "x"), status=(0, "[x] | Hardware: CPU | Shape: STANDARD"))
        r = self.go(fake, job=lambda home: work(home, blender="none", where="cloud"))
        self.assertEqual((r["gpu"], r["off"], [c for c in fake.calls if c[0] == "new"]), ("CPU", True, [("new", "-s", name(1))]))     # the ordinary one, unless it says big
        fake = FakeColab(exec=(1, "x"), status=(0, "[x] | Hardware: CPU | Shape: STANDARD"))
        r = self.go(fake, job=lambda home: work(home, blender="none", where="cloud", big=True))
        self.assertEqual((r["gpu"], r["off"], [c for c in fake.calls if c[0] == "new"]), ("CPU", True, [("new", "-s", name(1), "--high-mem")]))     # the big one: more cores
        fake = FakeColab(exec=(1, "x"), status=(0, "[x] | Hardware: CPU | Shape: STANDARD"), new=lambda f, a: (1, "HTTP 503") if "--high-mem" in a else None)
        r = self.go(fake, job=lambda home: work(home, blender="none", where="cloud", big=True))      # none free: the ordinary one does it
        self.assertEqual((r["gpu"], r["off"], fake.on, [c[3:] for c in fake.calls if c[0] == "new"]), ("CPU", True, [], [("--high-mem",), ()]))
        fake = FakeColab(new=lambda f, a: f.on.append("?") or (1, "timed out"), sessions=lambda f, a: (0, line("?").replace("T4", "CPU")) if f.on else None)
        self.assertEqual((self.go(fake, job=lambda home: work(home, blender="none", where="cloud"))["code"], fake.on), (75, []))     # nameless, still ours

    def test_in_the_cards_turn_a_job_without_blender_asks_for_the_card_last(self):
        job = lambda home: work(home, card=True, blender="none", where="cloud", minutes=20, big=True)
        fake = FakeColab(exec=(1, "x"), status=(0, "[x] | Hardware: CPU | Shape: STANDARD"))
        r = self.go(fake, job=job)
        self.assertEqual((r["gpu"], r["off"], fake.on, [c[3:] for c in fake.calls if c[0] == "new"]), ("CPU", True, [], [("--high-mem",)]))
        fake = FakeColab(exec=(1, "x"), new=lambda f, a: None if "--gpu" in a else (1, "HTTP 503"))
        r = self.go(fake, job=job)
        self.assertEqual((r["gpu"], r["off"], fake.on, [c[3:] for c in fake.calls if c[0] == "new"]), ("T4", True, [], [("--high-mem",), (), ("--gpu", "T4")]))    # 26 Dec 2026: a T4 took 17 minutes and 0.41 units, the big one 8 and 0.06

    def test_wrong_card_is_given_back(self):
        fake = FakeColab(status=(0, "[x] | Hardware: A100 |"))
        self.assertEqual(self.go(fake)["code"], 75)
        self.assertEqual(fake.on, [])

    def test_machine_is_stopped_after_an_error(self):
        for what in ("upload", "exec"):
            fake = FakeColab(**{what: (1, "lost connection")})
            r = self.go(fake)
            self.assertEqual((r["code"], r["off"], fake.on), (75, True, []), what)   # the PC may still do it

    def test_machine_is_stopped_when_the_asker_dies(self):
        fake = FakeColab()
        r = self.go(fake, GONE=-1)
        self.assertIn("gone", r["note"])
        self.assertEqual(fake.on, [])

    def test_a_stop_that_fails_is_tried_again_and_shouted_about(self):
        tries = []
        fake = FakeColab(exec=(1, "x"), stop=lambda f, a: tries.append(1) or ((1, "busy") if len(tries) < 3 else None))
        self.assertTrue(self.go(fake)["off"])
        r = self.go(FakeColab(exec=(1, "x"), stop=(1, "busy")))
        self.assertFalse(r["off"])
        self.assertIn("may still be on", r["note"])

    def test_somebody_elses_machine_is_left_alone(self):
        fake = FakeColab(on=["test"])
        self.assertEqual(self.go(fake)["code"], 75)
        self.assertEqual(fake.on, ["test"])
        self.assertFalse([c for c in fake.calls if c[0] in ("new", "stop")])

    def test_a_forgotten_name_is_still_ours(self):
        def exec_(f, args):         # colab drops its own record after a 404, and the machine then lists as "?"
            f.on = ["?" for _ in f.on]
            return 1, "404"
        fake = FakeColab(exec=exec_, new=lambda f, a: f.on.append(a[2]) or (0, "READY"))
        with mock.patch.dict(globals(), LINE=LINE.replace("gpu-{0}", "gpu-lost")):
            r = self.go(fake)
        self.assertEqual((r["code"], r["off"], fake.on), (75, True, []))

    def test_a_machine_opened_by_somebody_during_a_refusal_is_left_alone(self):
        def new(f, args):
            f.on = ["creator"]
            return 1, "Allocation request timed out."
        fake = FakeColab(new=new)
        self.go(fake)
        self.assertEqual(fake.on, ["creator"])

    def test_a_notebook_the_creator_opens_between_two_requests_is_left_alone(self):
        def new(f, args):
            if args[4] == "L4":
                f.on.append("?creator")         # a T4, opened by hand while our L4 is being refused
                return 1, "[colab] Allocation refused (precondition failed)."
            return 1, "Allocation request timed out."
        fake = FakeColab(new=new)
        r = self.go(fake, job=lambda home: work(home, minutes=30))
        self.assertEqual((r["code"], fake.on), (75, ["?creator"]))
        self.assertFalse([c for c in fake.calls if c[0] == "stop"])

    def test_one_request_claims_one_machine(self):
        for both in ([name(1), "?creator"], ["?creator", name(1)]):         # ours came on by name, the creator's shows up beside it
            def new(f, args):
                f.on += both
                return 1, "Allocation request timed out."
            fake = FakeColab(new=new)
            r = self.go(fake)
            self.assertEqual((r["code"], fake.on), (75, ["?creator"]))

    def test_a_dead_runs_request_is_settled_by_its_named_machine(self):
        for on in ([name(7), "?creator"], ["?creator", name(7)]):
            r, fake = self.swept(on)
            self.assertEqual((r["ok"], fake.on), (True, ["?creator"]))

    def swept(self, on, card="T4", **fail):
        """Sweep after worker 7 was killed while it was asking for a card."""
        def job(home):
            with other(home, 7):
                (home / "runs" / "1223-000000-7-t" / "asked.txt").write_text(card)
            run = home / "runs" / "1223-000001-5-sweep"
            run.mkdir()
            bj.sweep_worker(run)
            return json.loads((run / "result.json").read_text())
        fake = FakeColab(on=on, **fail)
        return self.go(fake, job=job), fake

    def test_a_sweep_waits_for_a_machine_that_is_still_coming(self):
        def sessions(f, args):
            if bj.time.skipped > 60 and not f.came:
                f.came = True
                f.on.append("?")
        with mock.patch.object(FakeColab, "came", False, create=True):
            r, fake = self.swept([], sessions=sessions)
            self.assertEqual((r["ok"], fake.came, fake.on), (True, True, []))
        r, fake = self.swept([])            # it never comes: the sweep ends all the same
        self.assertTrue(r["ok"])
        self.assertLess(len(fake.calls), 40)

    def test_a_sweep_answers_when_the_sign_in_runs_out(self):
        for good in (0, 1):         # never signed in; signed out after the sweep's first look
            asked = []

            def sessions(f, args):
                asked.append(1)
                if len(asked) > good:
                    raise bj.Unavailable("colab asks for a Google sign-in")     # as Colab.__call__ does
            r, _ = self.swept([], card="", sessions=sessions)
            self.assertEqual((r["ok"], r["sessions"]), (good == 1, None))

    def test_a_live_job_that_notes_its_machine_meanwhile_keeps_it(self):
        live = bj.Colab.live

        def then_noted(colab):          # read first, and only then does job 9 write its address down
            found = live(colab)
            bj.Colab(colab.run.parent / "1223-000000-9-t").note("gpu-x")
            return found

        def job(home):
            for n in (7, 9):
                (home / "runs" / f"1223-000000-{n}-t").mkdir(parents=True)
                (home / "runs" / f"1223-000000-{n}-t" / "asked.txt").write_text("T4")
            with other(home, 7):
                pass
            with other(home, 9), mock.patch.object(bj.Colab, "live", then_noted):
                run = home / "runs" / "1223-000001-5-sweep"
                run.mkdir()
                bj.Colab(run).stop()
        fake = FakeColab(on=["?x"])
        self.go(fake, job=job)
        self.assertEqual(fake.on, ["?x"])

    def test_a_cut_off_helper_reports_what_the_sweep_found(self):
        for code, words in ((0, "no machine of it on"), (1, "may still be on")):
            with tempfile.TemporaryDirectory() as tmp, mock.patch.object(bj, "time", Clock()), mock.patch.object(bj, "sweep", lambda: code), \
                    mock.patch.object(bj, "from_explorer", lambda run, *a: (run / "log.txt").write_text("x")):
                with self.assertRaisesRegex(bj.Unavailable, words):
                    bj.on_cloud(Path(tmp), {"addons": False}, Path(tmp))

    def test_a_killed_tickets_worker_keeps_the_next_one_waiting(self):
        fake = FakeColab(on=[name(9)])          # its ticket is gone, but worker 9 lives on for a while

        def job(home):
            with other(home, slot="cloud.lock"):
                return work(home)
        r = self.go(fake, job=job)
        self.assertEqual((r["code"], r["note"], fake.on), (75, "another job is using the Colab machine", [name(9)]))
        self.assertFalse([c for c in fake.calls if c[0] == "new"])

    def test_sign_in_lost_mid_job_still_ends_with_an_answer(self):
        def usage(f, args):
            return (0, "Enter the authorization code:") if f.on or f.late else None
        fake = FakeColab(usage=usage, sessions=lambda f, a: (0, "Enter the authorization code:") if f.late else None,
                         exec=lambda f, a: setattr(f, "late", True) or (1, "x"))
        fake.late = False
        r = self.go(fake)
        self.assertEqual((r["code"], r["off"]), (75, False))
        self.assertIn("may still be on", r["note"])

    def test_our_leftover_is_stopped_first(self):
        fake = FakeColab(on=["asura-old"], new=(1, "HTTP 503"))
        self.go(fake)
        self.assertEqual(fake.on, [])

    def test_units_and_sign_in(self):
        for fake in (FakeColab(units=20), FakeColab(usage=(1, "offline"))):
            self.assertEqual(self.go(fake)["code"], 75)
            self.assertFalse([c for c in fake.calls if c[0] == "new"])

    def test_nothing_ever_buys_units(self):
        fake = FakeColab(units=0)
        self.go(fake)
        self.assertNotIn("pay", [c[0] for c in fake.calls])
        self.assertNotRegex(Path(bj.__file__).read_text(encoding="utf-8"), r"""["']pay["']""")


@unittest.skipUnless(os.name == "nt", "the runner's PC side is Windows only")
class TwoWorkers(unittest.TestCase):
    go = Worker.go

    def setUp(self):        # the shipped setting is 1, see Worker.test_a_killed_tickets_worker_keeps_the_next_one_waiting
        two = mock.patch.object(bj, "SLOTS", 2)
        two.start()
        self.addCleanup(two.stop)

    def test_two_at_once_and_the_second_to_end_keeps_its_machine(self):
        for how in ("well", "error", "asker gone"):
            seen, second = [], []

            def job(home):
                top = home / "machine"
                (top / "job" / "out").mkdir(parents=True)
                (top / "job" / "out" / "run.json").write_text('{"files": {}}')
                bj.hand_over({"stage": "done", "done": True, "ok": True}, top)

                def download(f, args):
                    if args[2] == name(1) and not second:
                        second.append(None)         # the whole life of the second worker, while the first one's job runs
                        second[0] = work(home, 2)
                        seen.append(list(f.on))
                        touch(home, 1)
                    if args[2] == name(2) and how == "asker gone":
                        return Path(args[4]).write_text(json.dumps({"state": {"stage": "blender"}, "lots": [], "complete": False, "tick": 1})) and None
                    Path(args[4]).write_bytes((top / Path(args[3]).name).read_bytes())
                fake.fail = {"download": download, "exec": lambda f, a: (1, "x") if a[2] == name(2) and how == "error" else (0, "@@STARTED"),
                             "upload": lambda f, a: seen.append(list(f.on)) if a[2] == name(2) else None}
                return work(home)
            fake = FakeColab()
            r = self.go(fake, job=job)
            self.assertEqual((r["ok"], r["off"], fake.on), (True, True, []), (how, r))
            self.assertEqual((second[0]["ok"], second[0]["off"]), (how == "well", True), second)
            self.assertEqual(seen[-1], [name(1)], how)
            self.assertIn(f"left on: {name(1)} gpu-{name(1)} (another live job's)", second[0]["log"])
            if how != "error":
                self.assertEqual(seen[0], [name(1), name(2)])

    def beside(self, fake, slot="cloud.lock", notes="", **k):
        """Run one worker while another one is alive."""
        def job(home):
            with other(home, slot=slot, notes=notes) as fake.lock:
                return work(home, **k)
        return self.go(fake, job=job)

    def test_a_live_workers_machine_is_never_stopped(self):
        for slot in ("cloud.lock", "cloud2.lock"):
            for on, notes in ((name(9), ""), ("?x", "gpu-x")):      # by name, and by its address once colab forgot the name
                fake = FakeColab(on=[on], exec=(1, "x"))
                r = self.beside(fake, slot, notes)
                self.assertEqual((r["code"], r["off"], r["gpu"], fake.on), (75, True, "T4", [on]))

    def test_a_dead_workers_machine_is_stopped_by_the_next(self):
        def job(home):
            for n, notes in ((7, ""), (8, "gpu-x")):
                with other(home, n, notes=notes):
                    pass
            with other(home, slot="cloud.lock"):
                return work(home)
        fake = FakeColab(on=[name(7), "?x", name(9)], exec=(1, "x"))
        self.assertEqual(self.go(fake, job=job)["off"], True)
        self.assertEqual(fake.on, [name(9)])

    def killed(self, at, **fail):
        """A restart kills worker 1 at its first colab call named at; nothing it planned to do at the end happens. Then worker 2 comes."""
        class Killed(BaseException):
            pass
        later = []

        def dies(f, args):
            if f.dead or args[0] == at and not later:
                f.dead = True
                if at == args[0] == "new":
                    f.on.append("?")        # colab had the machine, but nobody was left to write down its name
                raise Killed

        def job(home):
            with other(home, slot="cloud.lock"), warnings.catch_warnings(action="ignore"):      # its locks are let go unclosed, as by the system
                try:
                    work(home)
                except Killed:
                    pass
                self.assertEqual(len(fake.on), 2)
                fake.dead = False
                later.append(1)
                fake.fail = {"exec": (1, "x")}
                return self.after(home, fake)
        fake = FakeColab(on=[name(9)])
        fake.dead, fake.fail = False, {what: dies for what in ("usage", "sessions", "new", "status", "stop", "exec", "upload")}
        r = self.go(fake, job=job)
        return r, fake.on

    def test_a_worker_killed_right_after_its_machine_came_on(self):
        def sweep(home, fake):
            run = home / "runs" / "1223-000001-5-sweep"
            run.mkdir()
            bj.sweep_worker(run)
            return {"off": json.loads((run / "result.json").read_text())["ok"]}
        for self.after in (lambda home, fake: work(home, 2), sweep):
            for at in ("status", "exec", "new"):        # on but not written down, on and written down, on without a name
                r, on = self.killed(at)
                self.assertEqual((r["off"], on), (True, [name(9)]), (at, r))

    def test_a_nameless_machine_long_after_a_killed_worker_is_the_creators(self):
        def late(home, fake):
            bj.time.sleep(bj.ORPHAN)
            return work(home, 2)
        self.after = late
        r, on = self.killed("new")
        self.assertEqual((r["code"], on), (75, [name(9), "?"]))
        self.assertIn("left alone", r["note"])

    def test_a_refused_second_machine_leaves_the_first_alone(self):
        no = (1, "[colab] Allocation refused (precondition failed).")
        fake = FakeColab(on=[name(9)], new=no)
        r = self.beside(fake)
        self.assertEqual((r["code"], fake.on), (75, [name(9)]))
        self.assertEqual(len([c for c in fake.calls if c[0] == "new"]), 2)

        def new(f, args):           # the first job ends while the second one waits: now its turn comes
            if args[4] == "L4":
                f.on.remove(name(9))
                f.lock.free()
            return no if len([c for c in f.calls if c[0] == "new"]) < 3 else None
        fake = FakeColab(on=[name(9)], new=new, exec=(1, "x"))
        r = self.beside(fake)
        self.assertEqual((r["gpu"], r["off"], fake.on), ("T4", True, []))

    def test_an_older_copys_job_is_left_alone(self):
        old = "asura-1223-000000-9-t"[:21]
        fake = FakeColab(on=[old])
        with mock.patch.object(Clock, "sleep", lambda s, seconds: setattr(s, "skipped", s.skipped + 60)):
            r = self.beside(fake, notes=None)
        self.assertEqual((r["code"], fake.on), (75, [old]))
        self.assertFalse([c for c in fake.calls if c[0] in ("new", "stop")])

    def test_an_older_copy_neither_knows_nor_stops_our_machine(self):
        self.assertFalse(name(1).startswith("asura-"))
        books = []
        self.go(FakeColab(exec=(1, "x")), job=lambda home: books.append((work(home), (home / "machines.txt").exists())))
        self.assertFalse(books[0][1])

    def test_one_machine_is_asked_for_at_a_time(self):
        asking, most, stops = [], [], []

        def new(f, args):           # both requests time out and both machines come on without a name
            asking.append(1)
            end = time.time() + (0.1 if most else 2)        # the first one gives the other every chance to barge in
            while len(asking) < 2 and time.time() < end:
                time.sleep(0.01)
            most.append(len(asking))
            f.on.append("?" + threading.current_thread().name)
            asking.pop()
            return 1, "Allocation request timed out."

        def job(home):
            both = [threading.Thread(target=work, args=(home, n), name=f"w{n}") for n in (1, 2)]
            for t in both:
                t.start()
            for t in both:
                t.join()
        fake = FakeColab(new=new, stop=lambda f, a: stops.append((threading.current_thread().name, a[2])))
        self.go(fake, GONE=9999, job=job)
        self.assertEqual((max(most), fake.on), (1, []))
        self.assertEqual({w for w, _ in stops}, {"w1", "w2"})
        self.assertTrue(all(there == "gpu-" + w for w, there in stops), stops)

    def test_a_name_forgotten_at_once_is_still_ours(self):
        fake = FakeColab(new=lambda f, a: f.on.append("?") or (0, "READY"))
        r = self.go(fake)
        self.assertEqual((r["code"], r["off"], fake.on), (75, True, []))

    def test_a_nameless_machine_that_may_be_an_older_copys_is_not_called_off(self):
        def job(home):
            with other(home, slot="cloud.lock"):
                def new(f, args):
                    f.old = other(home, 8, notes=None)      # an older copy starts up meanwhile
                    f.old.__enter__()
                    f.on.append("?")
                    return 1, "Allocation request timed out."
                fake.fail["new"] = new
                r = work(home)
                fake.old.__exit__(None, None, None)
                return r
        fake = FakeColab()
        r = self.go(fake, job=job)
        self.assertEqual((r["off"], fake.on), (False, ["?"]))
        self.assertIn("may still be on", r["note"])
        self.assertIn("gpu-lost (maybe ours", r["log"])

    def test_off_speaks_of_this_runs_machine_only(self):
        fake = FakeColab(exec=lambda f, a: f.on.append(name(7)) or (1, "x") if name(7) not in f.on else (1, "x"),
                         stop=lambda f, a: (1, "busy") if a[2] == name(7) else None)
        r = self.go(fake)           # another worker died meanwhile, and its machine will not stop
        self.assertEqual((r["off"], fake.on), (True, [name(7)]))
        self.assertIn(f"{name(7)} gpu-{name(7)} (left by a dead job)", r["log"])

    def test_sweep_takes_only_what_the_dead_left(self):
        old = "asura-1223-000000-6-t"[:21]
        mine = [name(9), "?x", old, "?old", "creator", "?"]

        def job(home):
            with other(home, 7), other(home, 8, notes="gpu-dead"):
                pass
            (home / "machines.txt").write_text("gpu-old\n")
            run = home / "runs" / "1223-000001-5-sweep"
            run.mkdir()
            with other(home, 9, notes="gpu-x"), other(home, 6, notes=None):
                bj.sweep_worker(run)
            return json.loads((run / "result.json").read_text())
        fake = FakeColab(on=[*mine, name(7), "?dead", "asura-1222-000000-3"])
        self.assertTrue(self.go(fake, job=job)["ok"])
        self.assertEqual(fake.on, mine)

    def test_a_job_without_a_card_runs_beside_a_render(self):
        cpu = {"blender": "none", "where": "cloud", "minutes": 30}
        with mock.patch.object(bj, "SLOTS", 1):
            fake = FakeColab(on=[name(9)], status=(0, "| Hardware: CPU |"), exec=(1, "x"))
            r = self.beside(fake, **cpu)                                            # a render is on: its machine stays, ours comes and goes
            self.assertEqual((r["gpu"], r["off"], fake.on), ("CPU", True, [name(9)]))
            fake = FakeColab(on=[name(9)], exec=(1, "x"))
            r = self.beside(fake, slot="cloud_cpu.lock", minutes=30)                # and the other way round
            self.assertEqual((r["off"], fake.on), (True, [name(9)]))
            fake = FakeColab(on=[name(9)])
            with mock.patch.object(bj, "CPU_SLOTS", 1):
                r = self.beside(fake, slot="cloud_cpu.lock", **cpu)                 # one machine without a card: two jobs take turns
            self.assertEqual((r["note"], [c for c in fake.calls if c[0] == "new"]), ("another job is using the Colab machine", []))
            fake = FakeColab(on=[name(9)], status=(0, "| Hardware: CPU |"), exec=(1, "x"))
            r = self.beside(fake, slot="cloud_cpu.lock", **cpu)                     # two machines: the second job gets its own, the first keeps its
            self.assertEqual((r["gpu"], r["off"], fake.on), ("CPU", True, [name(9)]))
            fake = FakeColab(on=[name(9)], new=(1, "[colab] Allocation refused (precondition failed)."))
            r = self.beside(fake, **cpu)                                            # Colab says no: the render is not touched
            self.assertEqual((r["code"], fake.on), (75, [name(9)]))
            old = "asura-1223-000000-9-t"[:21]
            fake = FakeColab(on=[old])
            with mock.patch.object(Clock, "sleep", lambda s, seconds: setattr(s, "skipped", s.skipped + 60)):
                r = self.beside(fake, notes=None, **cpu)                            # an older copy would stop a machine it does not know: wait
            self.assertEqual((r["code"], fake.on), (75, [old]))

    def test_two_that_end_together_tell_the_orchestrator_once(self):
        with tempfile.TemporaryDirectory() as tmp:
            home, both = Path(tmp) / "work" / "cloud-gpu", []
            lock = Lock(home / "runs.lock")
            self.assertTrue(lock.take())
            with mock.patch.object(bj, "main_checkout", lambda: Path(tmp)), \
                    mock.patch.object(bj, "on_cloud", lambda *a: {"ok": False, "code": 1, "note": "", "units_before": 150, "units_after": 149}):
                for n in "ab":
                    d = Path(tmp) / n
                    d.mkdir()
                    (d / "job.py").write_text("")
                    (d / "job.json").write_text(json.dumps({"what": "t", "script": "job.py", "expect": ["out/a"], "minutes": 1}))
                    both.append(threading.Thread(target=bj.run_job, args=(d, "cloud")))
                    both[-1].start()
                time.sleep(0.4)
                early = (home / "UNITS_ALERT.txt").exists() or (home / "runs.csv").exists()
                lock.free()
                for t in both:
                    t.join()
            self.assertFalse(early)
            self.assertEqual([len((home / f).read_text().splitlines()) for f in ("UNITS_ALERT.txt", "runs.csv")], [1, 3])


class Folder(unittest.TestCase):
    def test_results_are_handed_over_and_fetched_whole(self):
        with tempfile.TemporaryDirectory() as tmp:
            top = Path(tmp)
            out = top / "job" / "out" / "UNSEEN \u00e9 'a'"
            out.mkdir(parents=True)
            for n in range(5):
                (out / f"{n}.png").write_bytes(os.urandom(700))
            made = {p.relative_to(top / "job").as_posix(): bj.sha(p) for p in out.iterdir()}
            (top / "job" / "out" / "run.json").write_text(json.dumps({"files": made}))
            with mock.patch.multiple(bj, CHUNK=1000, BATCH=1500):
                bj.hand_over({"stage": "done", "done": True, "ok": True}, top)
            self.assertGreater(len(json.loads((top / "index.json").read_text())["lots"]), 1)
            lost = []

            def download(f, args):
                if not lost:                        # one lost answer costs nothing
                    return lost.append(1) or (124, "no answer")
                Path(args[4]).write_bytes((top / Path(args[3]).name).read_bytes())
            fake = FakeColab(exec=(0, "@@STARTED"), download=download)
            r = Worker.go(self, fake)
            self.assertEqual((r["ok"], r["off"], fake.on), (True, True, []), r)
            (out / "0.png").write_bytes(b"changed")
            with mock.patch.multiple(bj, CHUNK=1000, BATCH=1500):
                bj.hand_over({"stage": "done", "done": True, "ok": True}, top)
            self.assertIn("damaged", Worker.go(self, fake)["note"])

    def test_what_was_not_asked_for_stays_on_the_machine(self):
        with tempfile.TemporaryDirectory() as tmp:
            top = Path(tmp)
            for n in ("0/s6/arena/r4/look.png", "0/s6/arena/own.npz", "0/s6/Drust.glb", "run.json", "blender.log"):
                (top / "job" / "out" / n).parent.mkdir(parents=True, exist_ok=True)
                (top / "job" / "out" / n).write_text(n)
            for bring, home in ((["*.png", "Drust.glb"], ["0/s6/Drust.glb", "0/s6/arena/r4/look.png"]), (["arena/*"], ["0/s6/arena/own.npz", "0/s6/arena/r4/look.png"]), (["out/0/s6/Drust.glb"], ["0/s6/Drust.glb"]),
                                ([], ["0/s6/Drust.glb", "0/s6/arena/own.npz", "0/s6/arena/r4/look.png"])):
                bj.hand_over({"done": True, "bring": bring}, top)
                self.assertTrue(json.loads((top / "index.json").read_text())["complete"])
                with bj.tarfile.open(top / "lot0000.000") as t:
                    self.assertEqual(sorted(t.getnames()), sorted(["out/blender.log", "out/run.json", *("out/" + n for n in home)]))

    def test_a_scratch_file_that_vanished_does_not_hold_the_machine(self):
        with tempfile.TemporaryDirectory() as tmp:
            top, state = Path(tmp), {"stage": "blender", "done": False}
            (top / "job" / "out").mkdir(parents=True)
            (top / "job" / "out" / "scratch").write_text("x")

            def nap(seconds):
                if (top / "lot0000.000").exists():
                    (top / "job" / "out" / "scratch").unlink(missing_ok=True)
                    state["done"] = True
            with mock.patch.object(bj, "LOT_EVERY", 0), mock.patch.object(bj.time, "sleep", nap):
                bj.hand_over(state, top)
            self.assertTrue(json.loads((top / "index.json").read_text())["complete"])

    def test_the_orchestrator_is_told_once_at_50_and_100(self):
        with tempfile.TemporaryDirectory() as tmp:
            d = Path(tmp) / "j"
            d.mkdir()
            (d / "job.py").write_text("")
            (d / "job.json").write_text(json.dumps({"what": "t", "script": "job.py", "expect": ["out/a"], "minutes": 1}))
            for left in (160, 149, 140, 99):
                with mock.patch.object(bj, "main_checkout", lambda: Path(tmp)), mock.patch.object(bj, "on_cloud", lambda *a: {"ok": False, "code": 1, "note": "", "units_before": left + 1, "units_after": left}), \
                        mock.patch.object(bj.time, "strftime", lambda f, *a: f"1223-{left}"):
                    bj.run_job(d, "cloud")
            told = (Path(tmp) / "work/cloud-gpu/UNITS_ALERT.txt").read_text().splitlines()
            self.assertEqual(["50 of" in told[0], "100 of" in told[1], len(told)], [True, True, 2])

    def test_a_job_that_dies_on_the_machine_is_noticed(self):
        index = json.dumps({"state": {"stage": "blender", "done": False}, "lots": [], "complete": False, "tick": 4})
        fake = FakeColab(exec=(0, "@@STARTED"), download=lambda f, a: Path(a[4]).write_text(index) and None)
        r = Worker.go(self, fake, GONE=9999)
        self.assertIn("died", r["note"])
        self.assertEqual((r["code"], fake.on), (1, []))

    def test_a_silent_pc_ends_the_machine_while_the_cell_follows(self):
        """The timer and the cell run side by side in one notebook, for real, with a second and a half for ten minutes."""
        class Off(BaseException):
            pass
        nap, off, begun, calls = time.sleep, threading.Event(), time.time(), []

        def unassign():             # Colab does not answer the first two times
            calls.append(1)
            if len(calls) < 3:
                raise OSError("503")
            off.set()

        def sleep(seconds):
            nap(0.05)
            if threading.current_thread() is threading.main_thread():
                if off.is_set():
                    raise Off           # the machine is gone, and the cell with it
                self.assertLess(time.time() - begun, 20, "the cell kept the machine")
        runtime = mock.Mock(unassign=unassign)
        colab = {"google": mock.Mock(), "google.colab": mock.Mock(runtime=runtime)}
        with tempfile.TemporaryDirectory() as tmp, mock.patch.dict(sys.modules, colab), mock.patch("time.sleep", sleep), mock.patch("builtins.print") as said:
            top = Path(tmp).as_posix()
            bj.write_json(Path(tmp) / "index.json", {"state": {"stage": "blender", "done": False}})     # a job that goes on and on
            exec(bj.fill(bj.WATCH, ORPHAN=1.5).replace("/content", top), {})
            with self.assertRaises(Off):
                exec(bj.fill(bj.FOLLOW, ORPHAN=99).replace("/content", top), {})
            self.assertGreaterEqual(time.time() - begun, 1.4)
            self.assertGreater(len(said.call_args_list), 10)        # it was following all along
            off.clear()             # and if the timer never got through: the cell falls silent too, and Colab takes the machine
            begun = time.time()
            exec(bj.fill(bj.FOLLOW, ORPHAN=1.5).replace("/content", top), {})
            self.assertIn("nobody on the PC", said.call_args_list[-1].args[0])

    def test_the_two_scripts_sent_to_the_machine_are_sound(self):
        for code in (bj.fill(bj.WATCH, ORPHAN=600), bj.START, bj.fill(bj.FOLLOW, ORPHAN=600)):
            compile(code, "sent", "exec")

    def test_what_counts_as_a_secret(self):
        for n in (".env", "a/.git/x", "client_secret.json", "token", "my.pem"):
            self.assertRegex(n, bj.SECRET)
        for n in ("token_coin.png", "tex/secret_door.blend", "job.py"):
            self.assertNotRegex(n, bj.SECRET)

    def refused(self, why, **change):
        with tempfile.TemporaryDirectory() as tmp:
            d = Path(tmp)
            for n in ("job.py", "token.json"):
                (d / n).write_text("{}")
            job = {"what": "t", "script": "job.py", "expect": ["out/a.png"], "minutes": 1, **change}
            (d / "job.json").write_text(json.dumps(job))
            with self.assertRaises(SystemExit) as e:
                bj.load_job(d)
            self.assertIn(why, str(e.exception))

    def test_refusals(self):
        self.refused("missing", what="")
        self.refused("inside the job folder", files=["C:/x.png"])
        self.refused("inside the job folder", files=["../x.png"])
        self.refused("not a file", files=["gone.png"])
        self.refused("never sent", files=["token.json"])
        self.refused("written to out/", expect=["a.png"])
        self.refused("pc", addons=True)


class PowerCut(unittest.TestCase):
    """What is swapped in lies on the disk before the swap, whole: a power cut on 26 Dec left two tickets full of zeros."""

    def test_the_bytes_are_on_the_disk_before_the_swap(self):
        for what, write in (("a ticket", lambda d: job_queue.save({"n": 7, "what": "x"})), ("a state file", lambda d: bj.write_json(d / "0007.json", {"n": 7, "what": "x"}))):
            with self.subTest(what), tempfile.TemporaryDirectory() as t, mock.patch.object(job_queue, "T", Path(t)):
                done, fsync, replace = [], os.fsync, os.replace

                def synced(fd):
                    done.append(("on the disk", os.fstat(fd).st_ino, os.fstat(fd).st_size))
                    fsync(fd)

                def swapped(a, b):
                    done.append(("swapped", os.stat(a).st_ino, os.stat(a).st_size))
                    replace(a, b)
                with mock.patch.object(os, "fsync", synced), mock.patch.object(os, "replace", swapped):
                    write(Path(t))
                self.assertEqual([d[0] for d in done], ["on the disk", "swapped"])
                self.assertEqual(done[0][1:], done[1][1:], "the same file, and all of it")
                self.assertEqual(json.loads((Path(t) / "0007.json").read_text(encoding="utf-8")), {"n": 7, "what": "x"})


class Package(unittest.TestCase):
    """What is asked before a job for Colab is booked: is everything there, is nothing in the way, has its script run through once?"""

    def setUp(self):
        t = tempfile.TemporaryDirectory()
        self.addCleanup(t.cleanup)
        self.top, self.d = Path(t.name), Path(t.name) / "job"
        self.d.mkdir()
        self.enterContext(mock.patch.object(bj, "main_checkout", lambda: self.top))
        self.enterContext(mock.patch.dict(os.environ, {"ASURA_QUEUE": str(self.top / "q")}))

    def job(self, code="print(1)", tree=(), minutes=14, **more):
        (self.d / "job.py").write_text(code)
        with tarfile.open(self.d / "tree.tar.gz", "w:gz") as t:
            for name, text in dict(tree).items():
                m = tarfile.TarInfo(name)
                m.size = len(text)
                t.addfile(m, io.BytesIO(text.encode()))
        (self.d / "job.json").write_text(json.dumps({"what": "t", "script": "job.py", "files": ["tree.tar.gz"], "expect": ["out/a.txt"], "minutes": minutes,
                                                     "where": "cloud", "blender": "none", **more}))
        return bj.load_job(self.d)

    def says(self, *a, **k):
        return bj.amiss(self.d, self.job(*a, **k))

    def booked(self, minutes=14):
        return job_queue.trouble(f"python tools/blender_job.py run '{self.d.as_posix()}'", Path.cwd(), "cloud", minutes)

    def test_a_program_of_this_pc_is_in_the_way(self):          # tickets 999 and 1332
        self.assertIn("in the way: w/work/bin/luau/luau.exe", self.says(tree={"w/work/bin/luau/luau.exe": "", "w/a.py": ""}))
        self.assertIn("in the way", self.booked())
        self.job(tree={"w/work/bin/luau/luau.exe": ""}, where="either", blender="5.3.0")
        self.assertIn("in the way", self.booked(), "the ticket says cloud, whatever job.json says")
        with mock.patch.object(sys, "argv", ["blender_job.py", "run", str(self.d), "--on", "cloud"]), self.assertRaisesRegex(SystemExit, "in the way"):
            bj.main()
        self.assertEqual(self.says(tree={"w/a.py": ""}), "")

    def test_a_missing_script_is_named(self):                   # tickets 1200 and 1285
        starts, tree = 'import subprocess, sys\nsubprocess.run([sys.executable, "tree/own/draw.py"])\n', {"tree/own/a.txt": ""}
        (self.top / "stalk_combos.py").write_text("")           # it lies on this PC, so it is ours and not a library
        self.assertIn("job.py starts tree/own/draw.py", self.says(starts, tree))
        self.assertIn("job.py starts tree/own/draw.py", self.says('import subprocess\ndef run(*a): subprocess.run(a)\nrun("tree/own/draw.py", "x")\n', tree))
        self.assertIn("draw.py imports stalk_combos", self.says(starts, {"tree/own/draw.py": "import json, numpy, stalk_combos"}))
        self.assertIn("missing from the package", self.booked())
        self.assertIn("job.py imports twice_named", self.says("import twice_named"), "a script of the repository")
        self.assertEqual(self.says(starts, {"tree/own/draw.py": "import stalk_combos", "tree/own/stalk_combos.py": ""}), "")

    def test_what_is_no_mistake(self):
        (self.top / "ours.py").write_text("")
        tree = {"tools/unused.py": "import ours", "a/film.py": "import ours", "b/film.py": ""}
        for script, why in (("print(1)", "nobody starts what lacks it"), ("try:\n    import ours\nexcept ImportError:\n    pass", "it can do without"),
                            ("import yaml, torch, faster_whisper", "libraries are Colab's or the job's own affair"), ("import film", "which of the two is meant is not known"),
                            ('RUNNER = ["tools/blender_job.py", "tools/old.py"]', "a list of names starts nothing"), ('from os.path import exists\nif exists("tools/opt.py"): pass', "it only asks"),
                            ('def save(p, t): open(p, "w").write(t)\nsave("tools/gen.py", "")', "a helper that only writes"),
                            ('import subprocess, sys\nsubprocess.run([sys.executable, "repo/infer.py"])', "a folder it fetches itself"),
                            ('import subprocess, sys\nfrom pathlib import Path\nPath("tools/gen.py").write_text("")\nsubprocess.run([sys.executable, "tools/gen.py"])', "it writes it")):
            self.assertEqual(self.says(script, tree), "", why)
        self.assertEqual(self.says("import ours", where="pc", blender="5.3.0"), "", "a fresh copy on the PC says so itself")

    def test_a_broken_archive_is_refused(self):
        job = self.job()
        for name in ("tree.tar.gz", "tree.zip", "tree.tar.xz"):
            (self.d / name).write_bytes(b"half")
            self.assertIn(f"{name} cannot be unpacked", bj.amiss(self.d, {**job, "send": ["job.py", name]}))

    def ran(self, ok=True, meanwhile=lambda: None):
        """One run on a pretend Colab: packed as a real one, then the chat does something to its folder."""
        def cloud(d, job, run):
            bj.pack_run(d, job, run)
            meanwhile()
            return {"ok": ok, "code": int(not ok), "note": "", "seconds": 1}
        self.n = getattr(self, "n", 0) + 1
        with mock.patch.object(bj, "on_cloud", cloud), mock.patch.object(bj.os, "getpid", lambda: self.n), contextlib.redirect_stdout(io.StringIO()):
            bj.run_job(self.d, "cloud")

    def test_a_long_job_runs_one_item_first(self):
        one, two = 'for s in ["a"]:\n    print(s)', 'for s in ["a", "b"]:\n    print(s)'
        self.job(two)
        self.assertIn("has not run through yet", self.booked())
        self.assertIn("has not run through yet", self.booked(8), "the minutes in job.json count as well")
        self.job(one, minutes=8)
        self.assertEqual(self.booked(8), "", "a short job is that one item")
        self.ran(ok=False)
        self.job(two)
        self.assertNotEqual(self.booked(), "", "a run that failed proves nothing")
        self.job(one, minutes=8)
        self.ran()
        self.job(two)
        self.assertEqual(self.booked(), "", "another list of items is the same code")
        for changed in ('for s in ["a", "b"]:\n    print(s, 1 / 0)', 'for s in sorted(["a", "b"]):\n    print(s)'):
            self.job(changed)
            self.assertIn("has not run through yet", self.booked(), changed)

    def test_what_else_is_changed_code(self):
        starts = 'import subprocess, sys\nsubprocess.run([sys.executable, "own/draw.py"])\nsubprocess.run(["bash", "own/a.sh"])\n'
        tree = {"own/draw.py": "print(1)", "own/a.sh": "true", "own/unused.py": "print(1)"}
        self.job(starts, tree)
        self.ran()
        self.assertEqual(self.booked(), "")
        for why, script, other in (("a script in the archive", starts, {"own/draw.py": "print(1 / 0)"}), ("a shell script", starts, {"own/a.sh": "false"}),
                                   ("the program that is started", starts.replace('"bash"', '"sh"'), {})):
            self.job(script, {**tree, **other})
            self.assertIn("has not run through yet", self.booked(), why)
        for reach in ('import os\nos.system("python3 own/draw.py out/a.png")', 'import subprocess\nsubprocess.run(["bash", "-c", "cd own && python3 draw.py x"])',
                      'import subprocess, sys\nsubprocess.run([sys.executable, "-m", "own.draw"])', "def f():\n    import draw", "from own import draw", "import own.draw",
                      'import subprocess\nsubprocess.run(["bash", "own/r.sh"])'):
            self.job(reach, {**tree, "own/r.sh": "python3 own/draw.py"})
            self.ran()
            self.assertEqual(self.booked(), "")
            self.job(reach, {**tree, "own/r.sh": "python3 own/draw.py", "own/draw.py": "print(1 / 0)"})
            self.assertIn("has not run through yet", self.booked(), reach)
        self.job('def run(names): print(names)\nrun(["a"])')
        self.ran()
        self.job('def run(names): print(names)\nrun(["a", "b"])')
        self.assertEqual(self.booked(), "", "a function of its own that starts nothing gets items, whatever it is called")
        self.job(starts, tree)
        self.ran()
        self.job(starts, {**tree, "own/unused.py": "print(2)"})
        self.assertEqual(self.booked(), "", "a script nobody starts is no code of this job")
        (self.d / "b.py").write_text("print(1)")
        self.job(starts, tree, script="b.py")
        self.assertIn("has not run through yet", self.booked(), "another script of the same folder")

    def test_a_folder_changed_while_its_job_waits(self):
        self.job("print('A')")
        self.ran(meanwhile=lambda: self.job("print('B', 1 / 0)"))
        self.assertIn("has not run through yet", self.booked(), "B never ran")
        self.job("print('A')")
        self.assertEqual(self.booked(), "")

    def test_code_too_deep_to_read_still_runs(self):
        self.job("x = " + " + ".join(["1"] * 3000))
        self.ran()
        self.assertEqual(bj.unproven(self.d, bj.load_job(self.d), 14), "")

    def test_one_item_on_this_pc_in_an_empty_folder(self):
        dry = lambda words: job_queue.dry(bj.argparse.Namespace(script=str(self.d), command=["--", words]), None)
        python = f"'{Path(sys.executable).as_posix()}'"
        self.job("import sys, pathlib\npathlib.Path('out/a.txt').write_text('1')\nif 'needs' in sys.argv: pathlib.Path('beside.txt').read_text()")
        (self.d / "beside.txt").write_text("not in the package")
        with contextlib.redirect_stdout(io.StringIO()):
            for words, why in ((f"{python} job.py needs", "a file that lies beside the job but is not sent is missed"), (f"{python} job.py needs | cat", "a crash is not hidden behind another program"),
                               ("true", "nothing was made")):
                self.assertNotEqual(dry(words), 0, why)
                self.assertIn("has not run through yet", self.booked())
            self.assertEqual(dry(f"{python} job.py"), 0)
        self.assertEqual(self.booked(), "")

    def test_the_blender_command_is_asked_too(self):
        (self.top / "s.py").write_text("print(1)")
        o = dict(book=True, chat="t", what="t", memory=1, on=None, bring=[], send=[], out=[str(self.top / "o")], words=["blender", "-b", "-P", str(self.top / "s.py"), "--", str(self.top / "o" / "a.png")])
        with mock.patch.object(bj.subprocess, "run", mock.Mock(return_value=mock.Mock(returncode=0, stdout=""))) as run:
            with self.assertRaisesRegex(SystemExit, "has not run through yet(?!.* dry )"):
                bj.as_blender(bj.argparse.Namespace(**o, minutes=14, where="cloud"))
            for minutes, where in ((8, "cloud"), (14, "pc")):
                self.assertEqual(bj.as_blender(bj.argparse.Namespace(**o, minutes=minutes, where=where)), 0)
            self.assertEqual(sum("add" in c.args[0] for c in run.call_args_list), 2)

    def test_a_job_booked_behind_another_is_asked_when_it_starts(self):
        self.job(minutes=8)
        for asks, minutes, says in ((True, 14, "has not run through yet"), (None, 14, "started"), (True, 8, "started")):
            with mock.patch.object(sys, "argv", ["blender_job.py", "run", str(self.d), "--on", "cloud"]), mock.patch.object(job_queue, "load", lambda n: {"after": 3, "asks": asks, "minutes": minutes}), \
                    mock.patch.object(bj, "run_job", mock.Mock(side_effect=SystemExit("started"))), self.assertRaisesRegex(SystemExit, says):
                bj.main()

    def test_minutes_are_a_number(self):
        with self.assertRaisesRegex(SystemExit, '"minutes" is a number'):
            self.job(minutes="about 10")
        self.assertIn('"minutes" is a number', self.booked())


@unittest.skipUnless(os.name == "nt", "PC paths")
class DropIn(unittest.TestCase):
    """The blender command: a real command line in, the same results in the same places out."""
    SCRIPT = """import json, pathlib, sys
job, made, tmp, home, size, frac = sys.argv[sys.argv.index("--") + 1:]
j = json.loads(pathlib.Path(job).read_text())
text = pathlib.Path(j["clip"]).read_text() + pathlib.Path(home, "models/m.txt").read_text() + size + frac[2:] + (pathlib.Path(tmp) / "before.txt").read_text()
pathlib.Path(made.replace(".npz", "_a.npz")).write_text(text)
pathlib.Path(tmp, "pic.png").write_text(text)
print("SCRIPT DONE")
"""

    def setUp(self):
        t = tempfile.TemporaryDirectory()
        self.addCleanup(t.cleanup)
        self.main = Path(t.name).resolve() / "main"
        self.tree = self.main / ".claude" / "worktrees" / "w"
        for name, text in (("models/m.txt", "MODEL "), ("work/x/clip.txt", "CLIP "), (".claude/worktrees/w/tools/s.py", self.SCRIPT), (".claude/worktrees/w/work/tmp/before.txt", " BAKE")):
            (self.main / name).parent.mkdir(parents=True, exist_ok=True)
            (self.main / name).write_text(text)
        (self.main / "work/x/j.json").write_text(json.dumps({"clip": str(self.main / "work/x/clip.txt"), "out": "C:/gone/sheet.png", "label": "a/b\nc"}))
        self.enterContext(mock.patch.object(bj, "main_checkout", lambda: self.main))
        self.words = ["C:/x/blender.exe", "-b", "--factory-startup", "--python-exit-code", "1", "-P", str(self.tree / "tools/s.py"), "--",
                      str(self.main / "work/x/j.json"), str(self.main / "work/x/made.npz"), str(self.tree / "work/tmp"), str(self.main), "248000", "30/1"]

    def folder(self, words=None, send=("models", "tmp"), outs=("tmp",)):
        at = {"models": str(self.main / "models"), "tmp": str(self.tree / "work/tmp")}
        d = self.main / "made"
        return d, bj.make_folder(d, words or self.words, [at.get(x, x) for x in send], [at.get(x, x) for x in outs], "t", 1, 1)

    def fake_blender(self, script=None):
        """python in place of blender: the runner's own step, with the real script run on the real folder."""
        real = __import__("subprocess").run

        def run(cmd, **k):
            i = [n for n, w in enumerate(cmd) if w == "--python"][1]
            k["stdout"].write(b"Blender 5.3.0\n")
            k["stdout"].flush()
            return real([sys.executable, *cmd[i + 1:]], **k)
        return mock.patch.object(bj.subprocess, "run", run)

    def test_there_and_back(self):
        o = bj.argparse.Namespace(book=False, chat="", what="t", minutes=1, memory=0.1, on="pc", words=self.words, bring=[],
                                  send=[str(self.main / "models"), str(self.tree / "work/tmp")], out=[str(self.tree / "work/tmp")])
        step = bj.blender_step

        def edited(*a):     # the owner changes an input while the job runs; it must not be put back
            (self.tree / "work/tmp/before.txt").unlink()
            (self.tree / "work/tmp/before.txt").write_text(" EDITED MEANWHILE")
            return step(*a)
        (self.tree / "work/tmp/pic.png").write_text("OLD")
        os.link(self.tree / "work/tmp/pic.png", self.main / "backup.png")     # tools/backup_local.py keeps results this way
        with self.fake_blender(), mock.patch.dict(os.environ, ASURA_TICKET="1"), mock.patch.object(bj, "blender_step", edited):
            self.assertEqual(bj.as_blender(o), 0)
        self.assertEqual((self.main / "work/x/made_a.npz").read_text(), "CLIP MODEL 248000/1 BAKE")
        self.assertEqual((self.tree / "work/tmp/pic.png").read_text(), "CLIP MODEL 248000/1 BAKE")
        self.assertEqual((self.main / "backup.png").read_text(), "OLD")
        self.assertEqual((self.tree / "work/tmp/before.txt").read_text(), " EDITED MEANWHILE")
        self.assertFalse(list((self.main / "work/cloud-gpu/made").iterdir()))

    def test_only_the_named_results_come_home(self):
        o = bj.argparse.Namespace(book=False, chat="", what="t", minutes=1, memory=0.1, on="pc", words=self.words, bring=["*.npz"],
                                  send=[str(self.main / "models"), str(self.tree / "work/tmp")], out=[str(self.tree / "work/tmp")])
        with self.fake_blender(), mock.patch.dict(os.environ, ASURA_TICKET="1"):
            self.assertEqual(bj.as_blender(o), 0)
        self.assertTrue((self.main / "work/x/made_a.npz").exists())
        self.assertFalse((self.tree / "work/tmp/pic.png").exists())

    def test_a_good_copy_goes_only_when_the_other_is_on_the_disk(self):
        o = bj.argparse.Namespace(book=False, chat="", what="t", minutes=1, memory=0.1, on="pc", words=self.words, bring=[],
                                  send=[str(self.main / "models"), str(self.tree / "work/tmp")], out=[str(self.tree / "work/tmp")])
        on_disk, looked, fsync, rmtree = set(), [], os.fsync, bj.shutil.rmtree

        def synced(fd):
            on_disk.add((os.fstat(fd).st_ino, os.fstat(fd).st_size))
            fsync(fd)

        def gone(p, *a, **k):
            made = self.main / "work/cloud-gpu/made"
            kept = [f for f in made.glob("*/out/**/*") if f.is_file()] if Path(p).name == "got" else [self.main / "work/x/made_a.npz", self.tree / "work/tmp/pic.png"] if Path(p).parent == made else []
            looked.append(len(kept))
            for f in kept:
                self.assertIn((f.stat().st_ino, f.stat().st_size), on_disk, f"{f.name}, when {Path(p).name} goes")
            rmtree(p, *a, **k)
        with self.fake_blender(), mock.patch.dict(os.environ, ASURA_TICKET="1"), mock.patch.object(os, "fsync", synced), mock.patch.object(bj.shutil, "rmtree", gone):
            self.assertEqual(bj.as_blender(o), 0)
        self.assertGreaterEqual(min(sorted(looked)[-2:]), 2, "both ways home were looked at")

    def test_the_folder_holds_no_pc_path(self):
        d, _ = self.folder()
        job = bj.load_job(d)
        self.assertIn("work/x/clip.txt", job["files"])
        self.assertIn("tools/s.py", job["send"])
        self.assertNotIn(":", "".join(job["args"]))
        self.assertIn("@JOB@/work/x/clip.txt", (d / "work/x/j.json").read_text())

    def test_what_it_refuses(self):
        for why, change in (("outside the project", dict(send=["C:/Windows/win.ini"])), ("too much", dict(send=[str(self.main)])),
                            ("add --send", dict(outs=(), send=["models"])), ("cannot carry", dict(words=["-b", "--python-expr", "1"])),
                            ("cannot be carried", dict(words=self.words + ["a=C:/x/y"]))):
            with self.assertRaises(SystemExit) as e:
                self.folder(**change)
            self.assertIn(why, str(e.exception))

    def test_a_result_that_would_be_lost_fails_the_job(self):
        (self.main / "work/x/made_a.npz").write_text("old")
        words = [w.replace("made.npz", "made_a.npz") for w in self.words]      # there from before, so it was taken for something to read
        d, _ = self.folder(words)
        with self.fake_blender():
            r = bj.blender_step(d, "blender", "pc")
        self.assertIn("add --out", r["note"])

    def test_helper_files_left_behind_are_a_warning_not_a_failure(self):
        helper = "open('helper.txt', 'w').write('x')\n"
        result = "open('out/a.txt', 'w').write('x')\n"
        for script, ok, said in ((result + helper, True, "WARNING: 1 file(s)"),
                                 (result, True, ""),
                                 (result + helper + "raise SystemExit(3)\n", False, "ended with code 3"),
                                 (helper, False, "not made: out/a.txt"),              # nothing came home
                                 (result + "open('sent.txt', 'w').write('new')\n", False, "add --out")):       # a sent file was written over
            with self.subTest(script=script), tempfile.TemporaryDirectory() as tmp:
                d = Path(tmp)
                (d / "job.py").write_text(script)
                (d / "sent.txt").write_text("before")
                (d / "job.json").write_text(json.dumps({"what": "t", "script": "job.py", "blender": "none", "where": "cloud", "files": ["sent.txt"], "expect": ["out/a.txt"], "minutes": 1}))
                r = bj.blender_step(d, "", "pc")
                self.assertEqual(r["ok"], ok, r)
                self.assertTrue(said in r["note"] if said else not r["note"], r)


if __name__ == "__main__":
    unittest.main()

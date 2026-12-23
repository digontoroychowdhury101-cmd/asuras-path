"""The Blender job runner's failure paths, with a pretend colab: python tools/test_blender_job.py (a few seconds, starts nothing real)."""
import json
import os
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import blender_job as bj  # noqa: E402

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
            return 0, "\n".join(LINE.format(n) if n != "?" else LINE.format("?").replace("gpu-?", "gpu-lost") for n in self.on) or "[colab] No active sessions found on server."
        if what == "new":
            self.on.append(args[2])
            return 0, "[colab] Session READY."
        if what == "status":
            return 0, LINE.format(args[2])
        if what == "stop":
            self.on = [n for n in self.on if n != args[2] and not (n == "?" and args[2] == "gpu-lost")]
        return 0, ""


@unittest.skipUnless(os.name == "nt", "the runner's PC side is Windows only")
class Worker(unittest.TestCase):
    def go(self, fake, GONE=90):
        with tempfile.TemporaryDirectory() as tmp:
            d, run = Path(tmp) / "job", Path(tmp) / "home" / "runs" / "1223-000000-1-t"
            d.mkdir(), run.mkdir(parents=True)
            (d / "job.py").write_text("pass")
            (d / "job.json").write_text(json.dumps({"what": "t", "script": "job.py", "expect": ["out/a.png"], "minutes": 1}))
            (run / "beat").touch()
            bj.write_json(run / "request.json", {"dir": str(d), "job": bj.load_job(d), "ticket": "7"})
            with mock.patch.object(bj.Colab, "__call__", lambda s, *a, **k: fake(s, *a, **k)), \
                    mock.patch.object(bj, "time", Clock()), mock.patch.object(bj, "GONE", GONE):
                bj.cloud_worker(run)
            return json.loads((run / "result.json").read_text())

    def test_the_helper_speaks_before_it_waits_its_turn(self):
        said = []
        with mock.patch.object(bj.Colab, "say", lambda s, t: said.append(t)), mock.patch("job_queue.Lock.take", lambda s, wait=0: wait != 240):
            r = self.go(FakeColab())
        self.assertIn("waiting", said[0])
        self.assertEqual((r["code"], r["note"]), (75, "another job is using the Colab machine"))

    def test_a_cell_is_left_running_once_the_job_has_started(self):
        sent = []

        def exec_(f, args):         # colab hangs up on the endless cell with an error; the job must go on
            sent.append(Path(args[4]).read_text())
            return (1, "@@BUSY\nTimeout waiting for output") if "@@BUSY" in sent[-1] else (0, "@@STARTED")
        r = self.go(FakeColab(exec=exec_, download=(1, "x")))
        self.assertEqual([s in (bj.START, bj.BUSY) for s in sent], [False, True, True])
        self.assertEqual(sent[-1], bj.BUSY)
        self.assertNotIn("did not start", r["note"])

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

    def test_the_two_scripts_sent_to_the_machine_are_sound(self):
        for code in (bj.fill(bj.WATCH, ORPHAN=600), bj.START, bj.BUSY):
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
        o = bj.argparse.Namespace(book=False, chat="", what="t", minutes=1, memory=0.1, on="pc", words=self.words,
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


if __name__ == "__main__":
    unittest.main()

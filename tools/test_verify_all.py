#!/usr/bin/env python3
"""verify_all.sh with stand-ins for luau and python: no step may fail unseen (26 Dec 2026, since a red step no longer ends the run).
And lune_compat.py does not start beside a film."""
import contextlib
import io
import os
import re
import shutil
import stat
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
BASH = shutil.which("bash")
FAKE = '#!/bin/bash\necho "$(basename "$0") $*" >> "$CALLS"\nfor r in $REDS; do case " $* " in *"$r"*) exit 3;; esac; done\nexit 0\n'


def run(reds, script):
    """Exit code, output, and every program verify_all.sh started."""
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as t:
        root, bins = Path(t, "repo"), Path(t, "bin")
        for d in (root / "tools", root / "src", root / "work/bin/luau", bins):
            d.mkdir(parents=True)
        (root / "tools/verify_all.sh").write_bytes(script.encode("utf8"))
        (root / "tools/test_profile_integrity.luau").write_text("")      # one named suite, for the look at the names before step 1
        (root / "src/a.luau").write_text("")
        for f in (bins / "python3", root / "work/bin/luau/luau", root / "work/bin/luau/luau-compile"):
            f.write_bytes(FAKE.encode())
            f.chmod(f.stat().st_mode | stat.S_IEXEC)
        env = {**os.environ, "REDS": reds, "CALLS": (root / "calls").as_posix(), "FAKE_BIN": bins.as_posix(), "ASURA_BUILD_OUTPUT": "work/verify.rbxlx"}
        go = 'if command -v cygpath >/dev/null; then FAKE_BIN=$(cygpath -u "$FAKE_BIN"); fi; export PATH="$FAKE_BIN:$PATH"; bash tools/verify_all.sh'
        p = subprocess.run([BASH, "-c", go], cwd=root, env=env, capture_output=True, text=True, encoding="utf8", errors="replace")
        assert not (root / "work/verify.lock").exists(), "the lock is given back"
        return p.returncode, p.stdout + p.stderr, (root / "calls").read_text(encoding="utf8").splitlines()


def beside_a_film():
    import lune_compat
    was = {k: os.environ.pop(k, None) for k in ("ASURA_TICKET", "ASURA_LANE")}
    root = lune_compat.ROOT
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as t:
        lune_compat.ROOT = Path(t, "repo")
        lune_compat.ROOT.mkdir()
        assert lune_compat.film_on() is None, "a copy without git, as on Colab, runs"
        subprocess.run(["git", "init", "-q", "."], cwd=lune_compat.ROOT, check=True)
        assert lune_compat.film_on() is None, "no film, no refusal"
        for lock in ("studio.lock", "vesperhold-claude/studio.lock", "orch_v/queue/FILM_BLOCK"):
            (lune_compat.ROOT / "work" / lock).mkdir(parents=True)
            with contextlib.redirect_stdout(io.StringIO()):     # its "NOT RUN" is no left-out test of this run
                assert lune_compat.film_on() and lune_compat.main(["--all"]) == 75, lock
            os.environ["ASURA_TICKET"] = "1"
            assert lune_compat.film_on() is None, "a ticket of the job line goes on"
            os.environ["ASURA_LANE"] = "cloud"
            assert lune_compat.film_on(), "but not one of the cloud lane, which runs on while the PC films"
            del os.environ["ASURA_TICKET"], os.environ["ASURA_LANE"]
            (lune_compat.ROOT / "work" / lock).rmdir()
    os.environ.update({k: v for k, v in was.items() if v})
    lune_compat.ROOT = root


def one_hangs():
    import lune_compat
    kept = {k: getattr(lune_compat, k) for k in ("generate", "snapshot", "film_on")}
    def generate(test):
        if test.stem == "test_b": raise subprocess.TimeoutExpired("luau", 300)
        return "error('red')" if test.stem == "test_c" else ""
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as t, contextlib.redirect_stdout(io.StringIO()) as said:
        lune_compat.generate, lune_compat.snapshot, lune_compat.film_on = generate, lambda: None, lambda: None
        code = lune_compat.main([f"{t}/test_{x}.luau" for x in "abc"])
    for k, v in kept.items(): setattr(lune_compat, k, v)
    assert code == 1 and "FAIL     test_b.luau" in said.getvalue() and "FAIL     test_c.luau" in said.getvalue(), "a suite that hangs hides no later one:\n" + said.getvalue()


def nothing_skipped():
    """Lesson L35: a suite that cannot run as it is written is red and says why, never half run and green."""
    import lune_compat
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as t:
        Path(t, "roblox_shim.luau").write_bytes((HERE / "roblox_shim.luau").read_bytes())
        def said(name, text):
            Path(t, name).write_text(text, encoding="utf8")
            kept = lune_compat.film_on
            lune_compat.film_on = lambda: None
            try:
                with contextlib.redirect_stdout(io.StringIO()) as out: code = lune_compat.main([f"{t}/{name}"])
            finally: lune_compat.film_on = kept
            return code, out.getvalue()
        for skips in ('pcall(require, "@lune/fs")', "pcall(require, '@lune/fs')", 'pcall(\n\trequire,\n\t"@lune/fs"\n)', "require('@lune/fs')"):
            code, out = said("test_a.luau", f"local ok, fs = {skips}")
            assert code == 1 and "skipped unseen" in out, (skips, out)
        for runs in ('local fs = require("@lune/fs") assert(fs.readFile)', '-- pcall(require, "@lune/fs")', 'local ok, fs = pcall(function() return require("@lune/fs") end) assert(ok and fs.readFile)'):
            code, out = said("test_a.luau", runs)
            assert code == 0, (runs, out)
        Path(t, "helper.luau").write_text('return pcall(require, "@lune/fs")', encoding="utf8")
        code, out = said("test_a.luau", 'require("./helper")')
        assert code == 1 and "skipped unseen" in out, "a helper is looked at too:\n" + out
        Path(t, "module.luau").write_text("return 1", encoding="utf8")
        code, out = said("test_a.luau", 'local ok, m = pcall(require, "./module")')
        assert code == 1 and "nobody sees it" in out, "nor may one of our own modules be missing unseen:\n" + out
        code, out = said("test_a.luau", 'local m = require("./module") assert(m == 1)')
        assert code == 0, out
        Path(t, "test_b.py").write_text("", encoding="utf8")
        code, out = said("test_b.luau", "")
        assert code == 1 and "python3 tools/test_b.py" in out, "the Python file that starts it is named:\n" + out
        Path(t, "verify_all.sh").write_text("python3 tools/test_b.py test_a\npython3 tools/lune_compat.py tools/test_c.luau\n", encoding="utf8")
        code, out = said("test_a.luau", "")
        assert code == 1 and "python3 tools/test_b.py test_a" in out, "also one of another name:\n" + out
        code, out = said("test_c.luau", "")
        assert code == 0, "but not this runner itself:\n" + out


def where_it_runs():
    """Lesson L24: while a film records, nobody guesses which suite may go to Colab."""
    import lune_compat
    names = ["test_lake_look", "test_boss_runtime", "test_movement", "test_objectives_overworld", "test_export_upload_guard", "test_blender_job", "test_job_queue", "test_nothing"]
    want = {"quick": names[:2], "full": names[2:5], "here": names[5:7], "unknown": names[7:]}
    assert lune_compat.where(names) == want, lune_compat.where(names)
    every = lune_compat.where([])
    files = {p.stem for p in HERE.glob("test_*") if p.suffix in (".luau", ".py")}
    assert sorted(sum(every.values(), [])) == sorted(files) and not every["unknown"], "every suite stands in one group, and in one only"
    kept = lune_compat.film_on
    lune_compat.film_on = lambda: "FILM_BLOCK"
    try:
        with contextlib.redirect_stdout(io.StringIO()) as out:
            code = lune_compat.main(["tools/test_movement.luau", "tools/test_job_queue.py"])
        assert code == 75 and "NOT on Colab" in out.getvalue(), "refused beside a film, and told where to go:\n" + out.getvalue()
        with contextlib.redirect_stdout(io.StringIO()):
            assert lune_compat.main(["--where", "test_nothing"]) == 1 and lune_compat.main(["--where"]) == 0, "it may be asked beside a film"
    finally: lune_compat.film_on = kept


def main():
    beside_a_film()
    one_hangs()
    nothing_skipped()
    where_it_runs()
    script = (HERE / "verify_all.sh").read_text(encoding="utf8").replace("\r\n", "\n")
    steps = re.findall(r'^(?:python3|"\$LUAU(?:_COMPILE)?"|find src) .*$', script, re.M)
    steps = [s for s in steps if "ship_check.py |" not in s]     # it only lists, and its line ends in "|| true"

    code, said, calls = run("", script)
    assert code == 0 and "SUCCESS" in said and "RED" not in said, said[-600:]
    assert len(calls) == len(steps) + 1, f"{len(calls)} programs started, {len(steps)} steps and the ship check stand in the script"

    code, said, calls = run("test_asura_stage2.py test_kit_registry.py", script)
    red = re.findall(r"^ RED: (.*)$", said, re.M)
    assert code == 1 and "SUCCESS" not in said and red == ["exit 3: python3 tools/test_asura_stage2.py", "exit 3: python3 tools/test_kit_registry.py"], said[-600:]
    assert len(calls) == len(steps) + 1, "a red step must not stop the others"

    code, said, _ = run("a e i o u", script)       # everything fails
    red = re.findall(r"^ RED: (.*)$", said, re.M)
    assert code == 1 and len(red) == len(steps) and "SUCCESS" not in said, f"{len(red)} red steps listed of {len(steps)}"
    print(f"verify_all.sh: {len(steps)} steps, every red one is listed, two red steps or all of them end with 1, a green run with 0")
    return 0


if __name__ == "__main__":
    sys.exit(main())

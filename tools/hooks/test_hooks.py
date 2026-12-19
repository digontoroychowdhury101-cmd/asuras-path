#!/usr/bin/env python3
"""Self-check for the two hooks. Pipe-tests only; never touches the protected files."""
import json
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.realpath(os.path.join(HERE, "..", ".."))


def run(script, stdin, env=None):
    r = subprocess.run([sys.executable, os.path.join(HERE, script)], input=stdin, text=True,
                       capture_output=True, env=env, cwd=tempfile.gettempdir())
    return r.returncode, r.stdout.strip()


def hook(path, cwd=None):
    d = {"tool_name": "Write", "tool_input": {"file_path": path}}
    if cwd:
        d["cwd"] = cwd
    return run("protect_baseline.py", json.dumps(d))


def denied(path, cwd=None):
    rc, out = hook(path, cwd)
    assert rc == 0, (path, rc)
    if not out:
        return False
    assert json.loads(out)["hookSpecificOutput"]["permissionDecision"] == "deny"
    return True


for rel in ("places/AsurasPath.rbxlx", "outputs/AsurasPath.rbxlx"):
    absp = os.path.join(ROOT, rel)
    assert denied(absp), absp
    assert denied(absp.replace("/", "\\")), "backslash"
    assert denied(absp.upper().replace("ASURASPATH.RBXLX", "ASURASPATH.rbxlx")), "case"
    assert denied(absp.lower()), "lower"
    assert denied(rel, cwd=ROOT), "relative"
    assert denied(rel.replace("/", "\\"), cwd=ROOT), "relative backslash"
assert not denied(os.path.join(ROOT, "work", "verify.rbxlx"))
assert not denied(os.path.join(ROOT, "src", "Server", "Main.server.luau"))
assert not denied("places/AsurasPath.rbxlx", cwd=tempfile.gettempdir()), "other cwd is not the repo"
for junk in ("", "not json", "[]", '{"tool_input": null}', '{"tool_input": {"file_path": 5}}'):
    assert run("protect_baseline.py", junk) == (0, ""), junk

# sync: a marker-writing stub replaces obsidian_sync.py via ASURA_SYNC_CMD
tmp = tempfile.mkdtemp()
marker = os.path.join(tmp, "marker")
stub = os.path.join(tmp, "stub.py")
with open(stub, "w") as f:
    f.write("import sys; open(%r, 'a').write(' '.join(sys.argv[1:]) + '\\n')\n" % marker)
env = dict(os.environ, ASURA_SYNC_CMD=stub)
outside = json.dumps({"tool_input": {"file_path": os.path.join(tmp, "x.txt")}})
assert run("sync_edited_file.py", outside, env) == (0, "")
assert not os.path.exists(marker), "outside path must not sync"
inside = json.dumps({"tool_input": {"file_path": os.path.join(ROOT, "PROJECT_STATE.md")}})
assert run("sync_edited_file.py", inside, env) == (0, "")
assert "--path" in open(marker).read() and "--quiet" in open(marker).read()
fallback = json.dumps({"tool_response": {"filePath": os.path.join(ROOT, "PROJECT_STATE.md")}})
assert run("sync_edited_file.py", fallback, env) == (0, "")
assert len(open(marker).read().splitlines()) == 2
assert run("sync_edited_file.py", "garbage", env) == (0, "")
print("hooks OK")

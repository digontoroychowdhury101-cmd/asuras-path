#!/usr/bin/env python3
"""Self-check for the hooks. Pipe-tests only; never touches the protected files."""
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
# learn: a made-up project with one lesson and one transcript
import shutil
root, sid = os.path.join(tmp, "p"), "test" + str(os.getpid())
os.makedirs(os.path.join(root, "outputs/orchestration"))
with open(os.path.join(root, "outputs/orchestration/LESSONS.md"), "w") as f:
    f.write("# L\n\n## Every task\n\n| L06 | wrong | do this first | nothing |\n\n## Studio\n\n| L02 | x | not for all | y |\n")
log = os.path.join(tmp, "t.jsonl")
env = dict(os.environ, ASURA_LEARN_ROOT=root.replace("\\", "/"), TEMP=tmp, TMP=tmp, TMPDIR=tmp)


def learn(event, session=sid, **more):
    rc, out = run("learn.py", json.dumps(dict(hook_event_name=event, session_id=session, transcript_path=log, **more)), env)
    assert rc == 0
    return json.loads(out)["hookSpecificOutput"] if out else {}


def edit(path, session=sid):
    return learn("PreToolUse", session, tool_input={"file_path": path}).get("permissionDecision")


open(log, "w").close()
text = learn("SessionStart")["additionalContext"]
assert "L06: do this first" in text and "not for all" not in text and "LESSON:" in text
assert edit("src/client/Controllers/SpellFx.luau") == "deny", "no skill read"
assert edit("src/client/Controllers/SpellFx.luau") is None, "asked once only"
assert edit("C:\\x\\src\\shared\\FoeTactics.luau") == "deny", "another skill, backslashes"
assert edit("src/shared/ProfileSchema.luau") is None and edit("work/SpellFx.luau") is None
with open(log, "w") as f:
    f.write('{"type":"tool_use","name":"Skill","input":{"skill":"vfx-craft"}}\n')
assert edit("src/client/Controllers/SpellFx.luau", sid + "b") is None, "skill was read"
for n, line, opened in ((1, '{"text":"see vfx_skill/new/SKILL.md and vfx-craft/SKILL.md"}', False),
                        (2, '{"input":{"file_path":"C:\\\\x\\\\vfx-craft\\\\SKILL.md"}}', True),
                        (3, '{"input":{"command":"cat work/vfx_skill/new/SKILL.md"}}', True)):
    with open(log, "w") as f:
        f.write(line + "\n")
    assert (edit("src/client/Controllers/SpellFx.luau", sid + "n%d" % n) is None) == opened, line
with open(log, "a") as f:
    f.write('{"type":"tool_use","name":"Bash"}\n' * 25)
assert "LESSON:" in learn("PostToolUse")["additionalContext"], "much done, nothing written"
assert not learn("PostToolUse"), "nothing new since"
with open(log, "a") as f:
    f.write('{"type":"tool_use","name":"Bash"}\n' * 25 + '{"type":"tool_use","input":"LESSON: a"}\n')
assert not learn("PostToolUse"), "a lesson was written"
assert run("learn.py", "garbage", env) == (0, "")
shutil.rmtree(tmp)
print("hooks OK")

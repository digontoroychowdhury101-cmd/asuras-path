#!/usr/bin/env python3
"""Run the Lune-only regression suites on the local plain Luau CLI (Lune is not installed here).

Provides just the Lune APIs those suites use: @lune/fs (a read-only snapshot of src/, tools/ and
assets/*.md taken now), @lune/luau (loadstring + setfenv with global fallback, as Lune's injected
globals), @lune/process, @lune/task (a virtual-clock scheduler) and @lune/roblox (the datatype and
Instance shim in tools/roblox_shim.luau). Each suite is generated beside itself in tools/ (so its ./ requires resolve) and removed afterwards.
This is emulation: a pass means the suite's own checks hold on the shim, not on Lune's engine; a
suite that needs engine behaviour the shim lacks is reported as SHIM GAP, never as passed.

    python3 tools/lune_compat.py tools/test_recovery_lifecycle.luau [...]
    python3 tools/lune_compat.py --all
    python3 tools/lune_compat.py --where [test_movement ...]     where each suite can run while a film holds this PC; it runs nothing
"""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
from functools import lru_cache
import os
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
LUAU = ROOT / "work/bin/luau/luau"


def long_string(text):
    level = 0
    # A text ending in "]" + level "=" would merge with the closer and end the string early.
    while f"]{'=' * level}]" in text or text.endswith("]" + "=" * level):
        level += 1
    eq = "=" * level
    return f"[{eq}[\n{text}]{eq}]"


@lru_cache(maxsize=1)
def snapshot():
    # One immutable source snapshot per runner invocation: every suite sees the same files,
    # and a full run does not repeatedly read optional authoring-tool directories.
    files, dirs = {}, {}
    roots = [ROOT / "src", ROOT / "tools"]
    for root in roots:
        paths = []
        for current, subdirs, names in os.walk(root):
            # Tool dependencies are not game/test source. In particular, the optional mesh
            # pipeline's package metadata must not be embedded into every Luau test harness.
            subdirs[:] = sorted(name for name in subdirs if name not in ("node_modules", "__pycache__", ".git", ".venv", "venv", "trellis_env"))
            paths.extend(Path(current) / name for name in subdirs + names)
        for path in sorted(paths):
            rel = path.relative_to(ROOT).as_posix()
            if "__pycache__" in rel or path.name.startswith("_lune_"):
                continue
            parent = path.parent.relative_to(ROOT).as_posix()
            dirs.setdefault(parent, []).append(path.name)
            if path.is_dir():
                dirs.setdefault(rel, [])
            elif path.suffix in (".luau", ".lua", ".json", ".md", ".py", ".sh"):
                files[rel] = path.read_text()
    for path in sorted((ROOT / "assets").glob("*.md")):
        files[path.relative_to(ROOT).as_posix()] = path.read_text()
    for rel in ("default.project.json", "assets/FOUNDRY_KIT_UPLOADED.json", "assets/RD_SLICE_AUDIO_UPLOADED.json", "assets/models/AsuraFoundryKit.rbxmx",
                "assets/TITLE_KIT_UPLOADED.json", "assets/models/AsuraTitleKit.rbxmx", "assets/SFX_LIN_OPENING_UPLOADED.json", "assets/SFX_LIN_WORLD_UPLOADED.json", "assets/CANON_REVOICE_UPLOADED.json",
                "assets/SFX_AUDITIONS_UPLOADED.json", # test_sfx_cues: the ElevenLabs effects ledger
                "assets/BOSS_STEP_SFX_UPLOADED.json", # test_sfx_cues: the boss footfall ledger
                "assets/GROUND_STEP_SFX_UPLOADED.json", # test_sfx_cues: the ground footstep ledger (section 26)
                "assets/ACTION_SFX_UPLOADED.json", # test_sfx_cues: swings and body sounds (sections 27-28)
                "assets/SFX_APPROVED_155_UPLOADED.json", # test_sfx_cues: the footfalls of 23 Dec
                "assets/BOSS_MUSIC_UPLOADED.json", # test_boss_music_ids: the boss music ledger
                "assets/SFX_GROUPB20_UPLOADED.json", # test_slice_audio_hooks: the monk's retake replaces its slice id
                # The shared boss animation folder and the seven ledgers that feed it (test_twins_entrance's registry guard).
                "assets/animations/general_zhao/AsuraBossAnimations.model.json", "assets/animations/general_zhao/published.json",
                "assets/animations/opening_cast/bull/published.json", "assets/animations/opening_cast/shen/published.json",
                "assets/animations/sovereign_wu/published.json", "assets/animations/slumbering_titan/published.json",
                "assets/animations/azure_wyrm/published.json", "assets/animations/venerable_baize/published.json"):
        files[rel] = (ROOT / rel).read_text()
    lines = ["local __files = {"]
    for rel, text in files.items():
        lines.append(f"[{rel!r}] = {long_string(text)},")
    lines.append("}\nlocal __dirs = {")
    for rel, names in dirs.items():
        lines.append(f"[{rel!r}] = {{{', '.join(repr(n) for n in names)}}},")
    lines.append("}")
    return "\n".join(lines)


PRELUDE = r'''
local function __norm(p)
	p = string.gsub(p, "\\", "/")
	p = string.gsub(p, "^%./", "")
	p = string.gsub(p, "/$", "")
	return p
end
local __fs = {}
function __fs.readFile(p) local f = __files[__norm(p)]; if f == nil then error("lune_compat: no file " .. p, 2) end; return f end
function __fs.readDir(p) local d = __dirs[__norm(p)]; if d == nil then error("lune_compat: no dir " .. p, 2) end; return table.clone(d) end
function __fs.isDir(p) return __dirs[__norm(p)] ~= nil end
function __fs.isFile(p) return __files[__norm(p)] ~= nil end
function __fs.writeFile() error("lune_compat: writeFile is not emulated", 2) end
local __G = getfenv(1)
local __luau = {}
function __luau.load(source, options)
	local name = options and options.debugName or "chunk"
	local fn, problem = loadstring(source, "=" .. name)
	if not fn then error(problem, 2) end
	local env = options and options.environment
	if env then
		if getmetatable(env) == nil then setmetatable(env, { __index = __G }) end
		setfenv(fn, env)
	end
	return fn
end
local __process = { args = {}, env = {}, os = "macos", cwd = "" }
function __process.exit(code) if code ~= 0 then error("process.exit(" .. tostring(code) .. ")", 2) end end
-- Virtual clock: task.wait on the main thread advances time and runs due threads.
local __now, __queue = 0, {}
local __managed = setmetatable({}, { __mode = "k" }) -- threads the scheduler owns (the main chunk is not one)
local function __run(untilTime)
	while true do
		table.sort(__queue, function(a, b) return a.At < b.At end)
		local item = __queue[1]
		if not item or item.At > untilTime then break end
		table.remove(__queue, 1)
		__now = math.max(__now, item.At)
		local ok, err = coroutine.resume(item.Co, table.unpack(item.Args or {}))
		if not ok then error(err, 0) end
	end
	__now = math.max(__now, untilTime)
end
local __task = {}
function __task.spawn(f, ...)
	local co = if type(f) == "thread" then f else coroutine.create(f)
	__managed[co] = true
	local ok, err = coroutine.resume(co, ...)
	if not ok then error(err, 0) end
	return co
end
function __task.defer(f, ...) local co = if type(f) == "thread" then f else coroutine.create(f); __managed[co] = true; table.insert(__queue, { Co = co, At = __now, Args = { ... } }); return co end
function __task.delay(t, f, ...) local co = coroutine.create(f); __managed[co] = true; table.insert(__queue, { Co = co, At = __now + (t or 0), Args = { ... } }); return co end
function __task.wait(t)
	t = t or 0
	if __managed[coroutine.running()] then
		table.insert(__queue, { Co = coroutine.running(), At = __now + t })
		coroutine.yield()
	else
		__run(__now + t)
	end
	return t
end
function __task.cancel(co) for i, item in __queue do if item.Co == co then table.remove(__queue, i); return end end end
local __roblox = require("./roblox_shim")
-- typeof sees the shim's datatypes as Lune's (metatable __type), like Roblox userdata.
local __rawtypeof = typeof
typeof = function(v)
	if type(v) == "table" then
		local mt = getmetatable(v)
		if type(mt) == "table" and rawget(mt, "__type") then return mt.__type end
	end
	return __rawtypeof(v)
end
local __lune = { fs = __fs, luau = __luau, process = __process, task = __task, roblox = __roblox }
'''


def rewrite(source, folder, seen):
    """Lune requires become the emulated modules; ./helpers that use Lune are inlined (rewritten too)."""
    source = re.sub(r'require\("@lune/(\w+)"\)', lambda m: f"__lune[{m.group(1)!r}]", source)
    if left := re.search(r"""\brequire\s*[,(]?\s*["']@lune/\w+""", re.sub(r"--.*", "", source)):   # test_shen_lake skipped half of itself this way and reported green, 12 to 26 Dec 2026
        raise ValueError(f'{left[0]!r} is not known in this form, and what depends on it would be skipped unseen: write require("@lune/...")')
    if left := re.search(r"""\brequire\s*,\s*["'][^"']+""", re.sub(r"--.*", "", source)):   # pcall(require, "../src/X"): two landmark suites would have gone on with made-up numbers
        raise ValueError(f"{left[0]!r}: if this does not load, the suite goes on without it and nobody sees it: write a plain require")
    source = re.sub(r"^--!strict", "--!nonstrict", source, flags=re.M)
    source = re.sub(r"^export type", "type", source, flags=re.M)

    def inline(m):
        helper = (folder / (m.group(1) + ".luau")).resolve()
        text = helper.read_text() if helper.exists() else ""
        if "@lune/" not in text:
            return m.group(0)
        if helper not in seen:
            seen[helper] = f"__helper_{len(seen)}"
            seen[helper] = (seen[helper], rewrite(text, helper.parent, seen))
        return f"{seen[helper][0]}()"
    return re.sub(r'require\("(\.{1,2}/[\w/]+)"\)', inline, source)


def generate(test):
    seen = {}
    body = rewrite(test.read_text(), test.parent, seen)
    helpers = []
    for name, text in seen.values():
        helpers.append(f"local {name}\ndo\n local cache\n {name} = function()\n  if cache == nil then cache = (function()\n{text}\nend)() end\n  return cache\n end\nend\n")
    return "--!nonstrict\n" + snapshot() + PRELUDE + "\n".join(helpers) + "\ndo\n" + body + "\nend\n"


# Suites of the archived campaign builders (ticket 08) run on the pre-cutover world: a copy of src/ with
# Overworld.Active = false (tools/legacy_world.py).
LEGACY = {"test_campaign_ledger", "test_monastery_discovery", "test_monastery_route", "test_opening_tutorial",
          "test_recovery_lifecycle", "test_route_foundry"}


@lru_cache(maxsize=1)
def legacy_tree():
    sys.path.insert(0, str(ROOT / "tools"))
    import legacy_world
    return legacy_world.build(ROOT)


def starter(test):
    """The command that starts this suite, if a Python file must: the one of its name, or the one verify_all.sh gives its name to."""
    if test.with_suffix(".py").exists():
        return f"python3 tools/{test.stem}.py"
    steps = test.parent / "verify_all.sh"
    found = re.search(rf"^python3 tools/(?!lune_compat)\w+\.py {test.stem}\b", steps.read_text(encoding="utf-8"), re.M) if steps.exists() else None
    return found and found[0]


def where(names):
    """Where these suites (none named: all) can run while a film holds this PC, worked out from the files that start them (lesson L24)."""
    sys.path.insert(0, str(ROOT / "tools/qa/vfx_preview"))
    from cloud_tests import ALWAYS
    tools, steps = ROOT / "tools", (ROOT / "tools/verify_all.sh").read_text(encoding="utf-8")
    groups = {"quick": [], "full": [], "here": [], "unknown": []}
    for name in names or sorted({p.stem for p in tools.glob("test_*") if p.suffix in (".luau", ".py")}):
        python, luau = tools / f"{name}.py", tools / f"{name}.luau"
        if name in ALWAYS or luau.exists() and not starter(luau):
            groups["quick"].append(name)
        elif not python.exists() and not luau.exists():
            groups["unknown"].append(name)
        elif not re.search(rf"\b{name}\b", steps) or python.exists() and re.search(rf'os\.name != "nt".*\n.*SKIP {name}', python.read_text(encoding="utf-8")):
            groups["here"].append(name)     # the full run does not start it, or it leaves itself out where there is no Windows
        else:
            groups["full"].append(name)
    return groups


def tell_where(names):
    groups = where(names)
    for key, what in (("quick", "on Colab by themselves, any time, for a commit (tools/qa/vfx_preview/cloud_tests.py says how to book it)"),
                      ("full", "on Colab only in the full run, which is Pipeline's; else here when no film is on"),
                      ("here", "NOT on Colab: only on this PC when no film is on"), ("unknown", "no such suite")):
        if groups[key]:
            print(f"{len(groups[key])} {what}:\n  {' '.join(groups[key])}")
    return 1 if groups["unknown"] else 0


def run(test):
    if test.stem in LEGACY:
        test = legacy_tree() / "tools" / test.name
    out = test.parent / f"_lune_{test.stem}.generated.luau"  # beside the suite: its ./ requires resolve
    try:
        if command := starter(test):
            raise ValueError(f"this suite is started by a Python file, which puts the game's code into it: {command}")
        out.write_text(generate(test))
        result = subprocess.run([str(LUAU), str(out)], cwd=test.parent, capture_output=True, text=True, timeout=300)
    except Exception as e:      # it hangs, or its file is gone: that is this suite's fault, the others are still told
        result = subprocess.CompletedProcess([], 1, "", f"{type(e).__name__}: {e}\n")
    finally:
        if not os.environ.get("LUNE_COMPAT_KEEP"):
            out.unlink(missing_ok=True)
    return result


def film_on():
    """The Studio lock that is held on this PC, or nothing: a suite beside a film spoils it (17 times until 26 Dec 2026). A ticket of the job line's PC lane may go on."""
    if os.environ.get("ASURA_TICKET") and os.environ.get("ASURA_LANE") != "cloud":
        return None
    git = subprocess.run(["git", "rev-parse", "--path-format=absolute", "--git-common-dir"], cwd=ROOT, capture_output=True, text=True)
    work = Path(git.stdout.strip()).parent / "work"     # of the main checkout; no git (a copy on Colab): no film there either
    return next((d for d in (work / "studio.lock", work / "vesperhold-claude/studio.lock", work / "orch_v/queue/FILM_BLOCK") if git.returncode == 0 and d.exists()), None)


def main(argv):
    if argv[:1] == ["--where"]:
        return tell_where([Path(a).stem for a in argv[1:]])
    if lock := film_on():
        print(f"NOT RUN  a film or another job holds Studio on this PC ({lock})")
        if argv != ["--all"]:
            tell_where([Path(a).stem for a in argv])
        return 75
    tests = sorted((ROOT / "tools").glob("test_*.luau")) if argv == ["--all"] else [Path(a).resolve() for a in argv]
    if argv == ["--all"]:  # only suites that need Lune; a test named on the command line always runs (never skipped silently)
        tests = [t for t in tests if "@lune/" in t.read_text()]
    if not tests:
        print("FAIL     no test to run")
        return 1
    failed = 0
    # Each suite is a process of its own that writes nothing but its own generated file. What they share is made here, once, before any starts.
    snapshot()
    if LEGACY & {t.stem for t in tests}:
        legacy_tree()
    pool = ThreadPoolExecutor(int(os.environ.get("LUNE_COMPAT_JOBS") or 1))   # verify_cloud.py asks for one per core; this PC keeps to one
    for test, result in zip(tests, pool.map(run, tests)):      # told in the usual order, however they end
        tail = (result.stdout.strip().splitlines() or [""])[-1]
        if os.environ.get("LUNE_COMPAT_VERBOSE"):
            print(result.stdout)
        if result.returncode == 0:
            print(f"PASS     {test.name}: {tail}")
        else:
            failed += 1
            print(f"FAIL     {test.name}:\n{result.stdout[-1500:]}{result.stderr[-1500:]}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

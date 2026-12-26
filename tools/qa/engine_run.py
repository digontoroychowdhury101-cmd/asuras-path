"""ENGINE RUN: what only the running game can show, one run for each joined package, no picture judged (Pipeline, 26 Dec 2026).
    PYTHONUTF8=1 python tools/qa/engine_run.py --stand-in                  # no Studio: every line compiled, then the whole run from first line to last
    PYTHONUTF8=1 python tools/qa/engine_run.py OUT PLACE.rbxlx [HEAD]      # through tools/job_queue.py only, its text begins with ENGINE RUN
The lines come from every chat, one TOML file each (LINES below, README.md there says how). It opens the test copy in a Studio of its own, sets
the switches, walks through relic, awakening, first form, today's change and today's second form, and asks every line while its part runs.
Red: a line that is not green, any script error, any caught warning. The table lies in OUT/table.txt. Nothing is saved or uploaded."""
import json, re, subprocess, sys, tempfile, time, tomllib
from pathlib import Path

HERE = Path(__file__).resolve().parent
MAIN = Path("C:/Users/disha/AsurasPath")
LINES = MAIN / "outputs/orchestration/evidence/pipeline/engine_lines"
BESIDE = Path(__file__).resolve().parent / "engine_lines"  # for a chat that may not write there: committed on its own branch, it comes with its package
KIT = MAIN / ".claude/worktrees/parry-meets/tools/qa"  # shortcut: Player feel's test-copy take is not in the game's branch yet; take it from tools/qa once it landed
LUAU = MAIN / "work/bin/luau"
PHASES = ("start", "wake", "fight", "change", "second", "end")
KEYS = {"id", "green", "side", "when", "luau", "setup", "always", "tell", "needs", "what"}
CAUGHT = re.compile(r"fail|error|attempt to|could not|infinite yield|not a valid|refused", re.I)  # warnings a script gives when it caught its own fault
KNOWN = re.compile(r"Failed to upload TexturePack")  # Studio's own: a local copy bakes its textures anew, seen in every test copy
SHOT = 'local g = game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("AsuraHandoff"); local s = g and g:FindFirstChild("HandoffSkip"); return tostring(s ~= nil and s.Visible)'
LAKE = 'return tostring(workspace:GetAttribute("AsuraShenLake"))'
FIGHT = 'return tostring(game:GetService("Players"):GetPlayers()[1]:GetAttribute("AsuraEncounter") ~= nil and workspace:GetAttribute("AsuraShenLake") == "Fight")'
SECOND = 'local b = game:GetService("CollectionService"):GetTagged("EngineBoss")[1]; return tostring(b ~= nil and b:GetAttribute("AsuraBossPhase") == 2)'
# 75 studs inside the ring's edge, or half way in where the ring is small
WADE = '''local L = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld).shenLake()
local c, o, g = L.Arena.Center, L.Gate.Outside, L.Gate.Inside
local out = Vector3.new(o.X - c.X, 0, o.Z - c.Z).Unit
local at = Vector3.new(c.X, g.Y, c.Z) + out * math.max(L.Arena.Radius - 75, L.Arena.Radius / 2)
local pl = game:GetService("Players"):GetPlayers()[1]
pcall(pl.RequestStreamAroundAsync, pl, at, 8)
pl.Character:PivotTo(CFrame.lookAt(at, Vector3.new(c.X, at.Y, c.Z))); return "inside, radius " .. L.Arena.Radius'''


class Bad(Exception):
    pass


def collect(folder=LINES):
    """Every chat's file: (switches of the run, lines, lines left out because their switch is off here)."""
    switches, lines, out, owner = {}, [], [], {}
    for path in sorted([*folder.glob("*.toml"), *(BESIDE.glob("*.toml") if folder == LINES else [])]):
        given = tomllib.loads(path.read_text(encoding="utf-8"))
        chat = given.get("chat", path.stem)
        if given.get("switches") and path.stem != "pipeline":
            raise Bad(f"{path.name}: switches stand in pipeline.toml alone, ask Pipeline")
        switches.update(given.get("switches", {}))
        for n, line in enumerate(given.get("line", []), 1):
            where = f"{path.name}, line {n} ({line.get('id', 'no id')})"
            if set(line) - KEYS or not {"id", "green", "side", "when", "luau"} <= set(line):
                raise Bad(f"{where}: unknown or missing words: {sorted(set(line) - KEYS) + sorted({'id', 'green', 'side', 'when', 'luau'} - set(line))}")
            when = [line["when"]] if isinstance(line["when"], str) else line["when"]
            if not when or set(when) - set(PHASES):
                raise Bad(f"{where}: when is one or more of {', '.join(PHASES)}")
            if line["side"] not in ("Server", "Client", "both"):
                raise Bad(f"{where}: side is Server, Client or both")
            for side in ("Server", "Client") if line["side"] == "both" else (line["side"],):
                name = re.sub(r"[|\s]+", " ", f"{chat}: {line['id']}") + (f" [{side}]" if line["side"] == "both" else "")
                if name in owner:
                    raise Bad(f"{where}: {name} is there twice")
                owner[name] = where
                lines.append(dict(line, name=name, chat=chat, where=where, side=side, when=when))
    on = [l for l in lines if all(switches.get(s) for s in l.get("needs", []))]
    return switches, on, [l for l in lines if l not in on]


def value(v):
    return json.dumps(v) if isinstance(v, (bool, int, float, str)) else "nil"


def program(side, switches, lines):
    """The text of the one script of a side. Each line's own text stands alone, so a mistake in it is told with its name."""
    rows = []
    for l in lines:
        if l["side"] == side:
            rows.append(f"{{ Id = {json.dumps(l['name'], ensure_ascii=False)}, Always = {value(bool(l.get('always')))}, Tell = {value(bool(l.get('tell')))}, When = {{ {', '.join(f'["{w}"] = true' for w in l['when'])} }},\n{maker(l)} }}")
    pairs = ", ".join(f"{name} = {value(v)}" for name, v in switches.items())
    return ('if not game:GetService("RunService"):IsStudio() then return end\nwhile not workspace:GetAttribute("AsuraReady") do task.wait(0.2) end\n'
            + (HERE / "EngineRun.luau").read_text(encoding="utf-8") + f'\nEngine("{side}", {{ {pairs} }}, {{\n' + ",\n".join(rows) + "\n})\n")


def maker(line):
    return f"Make = function(E)\n{line.get('setup', '')}\nreturn function()\n{line['luau']}\nend end"


def compiled(text, what):
    with tempfile.TemporaryDirectory() as d:
        path = Path(d) / "line.luau"
        path.write_text(text, encoding="utf-8")
        got = subprocess.run([str(LUAU / "luau-compile.exe"), "--null", str(path)], capture_output=True, text=True)
    if got.returncode:
        raise Bad(f"{what} does not compile: " + (got.stdout + got.stderr).replace(str(path), "").strip()[:300])


def check(switches, lines):
    for l in lines:
        compiled("local _ = { " + maker(l) + " }", l["where"])
    for side in ("Server", "Client"):
        compiled(program(side, switches, lines), side)


def rows(text):
    """What a side has said: its lines by name, and its faults."""
    said, faults = {}, []
    for row in text.split("\n"):
        part = row.split("|")
        if part[0] == "line" and len(part) >= 6:
            said[part[1]] = dict(state=part[2], asked=int(part[3]), ms=float(part[4]), said="|".join(part[5:]))
        elif part[0] == "fault" and len(part) >= 4:
            faults.append(dict(n=int(part[1]), phase=part[2] or "before the first part", text="|".join(part[3:])))
    return said, faults


def judge(lines, said, faults):
    """(reasons for red, table rows). said and faults: {"Server": ..., "Client": ...}"""
    red, table = [], []
    for l in lines:
        got = said[l["side"]].get(l["name"], dict(state="never asked", asked=0, ms=0, said=""))
        good = got["state"] in ("green", "told")
        table.append((("told" if got["state"] == "told" else "GREEN") if good else "RED", l["name"], l["green"], got["said"] if good else f"{got['state']}: {got['said']}", got["asked"], got["ms"]))
        if not good:
            red.append(f"{l['name']}: {got['state']}, {got['said']}")
    for side, list_ in faults.items():
        for f in list_:
            bad = not KNOWN.search(f["text"]) and (f["text"].startswith("error") or CAUGHT.search(f["text"]))
            if bad:
                red.append(f"{side}, {f['phase']}, {f['n']} times: {f['text']}")
            table.append(("RED" if bad else "seen", f"console [{side}]", "no script error, no caught warning", f["text"], f["n"], 0))
    return red, table


def tell(out, head, red, table, left, missing):
    order = {"RED": 0, "GREEN": 1, "told": 2, "seen": 3}
    text = [f"ENGINE RUN {head}: " + ("RED" if red else "GREEN"), ""] + ["RED  " + r for r in red] + [""]
    for state, name, green, said, asked, ms in sorted(table, key=lambda r: order[r[0]]):
        text.append(f"{state:5} | {name} | green when: {green} | {said} | asked {asked} times" + (f", longest {ms:.2f} ms" if ms >= 1 else ""))
    text += [f"out   | {l['name']} | left out, off in this run: {', '.join(l['needs'])}" for l in left]
    text += [f"no lines from: {', '.join(missing)}"] if missing else []
    out.mkdir(parents=True, exist_ok=True)
    (out / "table.txt").write_text("\n".join(text) + "\n", encoding="utf-8")
    (out / "table.json").write_text(json.dumps(dict(head=head, green=not red, red=red, table=table), indent=1, ensure_ascii=False), encoding="utf-8")
    print("\n".join(text), flush=True)


def walk(take, lines, relic, press):
    """Relic, awakening, first form, today's change, today's second form. Returns what both sides said, also when a part of the way broke."""
    say = lambda code: take.luau(code, "Server").strip('"')
    said, faults, broke = {"Server": {}, "Client": {}}, {"Server": [], "Client": []}, None

    def read():
        for side, at in (("Server", 'game:GetService("ServerStorage")'), ("Client", 'game:GetService("Players").LocalPlayer')):
            text, n = "", 1
            while True:
                part = take.luau(f'local v = {at}:FindFirstChild("EngineSaid{side}"); return v and string.sub(v.Value, {n}, {n + 5999}) or ""', side).strip('"').replace("\\n", "\n").replace('\\"', '"')
                text += part
                if len(part) < 5000:
                    break
                n += 6000
            if text:
                said[side], faults[side] = rows(text)

    def part(name, least, most, done=lambda: True):
        say(f'workspace:SetAttribute("EnginePhase", "{name}") return "ok"')
        began = time.time()
        while True:
            time.sleep(min(3, least))
            read()
            mine = [l for l in lines if l["when"][-1] == name and not l.get("always") and not l.get("tell")]
            ready = all(said[l["side"]].get(l["name"], {}).get("state") in ("green", "BROKEN") for l in mine)
            ran = time.time() - began
            if ran >= most or ran >= least and ready and done():
                return take.note(name, f"{ran:.0f} s, {'every line decided' if ready else 'time over'}")

    try:
        for side in ("Server", "Client"):
            take.wait_open(f'return tostring(workspace:GetAttribute("Engine{side}") == true)', 60, side)
        part("start", 3, 20)
        for _ in range(4):
            take.note("relic", say(relic))
            time.sleep(4)
            take.focus()
            say('workspace:SetAttribute("EnginePhase", "wake") return "ok"')
            press("Z", 2.5)
            time.sleep(1)
            if "Dormant" not in say(LAKE):
                break
        else:
            raise Bad("the relic was never taken")
        long = any("AsuraAnselmScenes" in l.get("needs", []) for l in lines)  # his scene is judged until 31 s after its cue, before the player walks in
        part("wake", 38 if long else 5, 50, lambda: "true" not in take.luau(SHOT))
        take.note("wade", say(WADE))
        take.wait_open(FIGHT, 70)
        say('workspace:SetAttribute("AnselmPilot", "Fight") return "ok"')
        take.focus()
        press("X", 0.1)
        part("fight", 40, 75)
        say('workspace:SetAttribute("EngineGo", "half") return "ok"')
        part("change", 6, 45, lambda: "true" in say(SECOND) and "true" not in take.luau(SHOT))
        if "true" not in say(SECOND):
            raise Bad("his second form never came")
        part("second", 8, 9)
        take.still("second_form")
        part("second", 25, 50)
        part("end", 3, 10)
    except (Exception, SystemExit) as e:  # a refused film is a SystemExit. The table is told in any case, and says where the way ended
        broke = f"the way ended: {type(e).__name__}: {e}"
    finally:
        try:
            read()
        except (Exception, SystemExit) as e:
            broke = f"{broke or ''} the lines could not be read: {e}".strip()
    return said, faults, broke


def main(out, place, head):
    switches, lines, left = collect()
    check(switches, lines)
    import film_preflight  # noqa: F401  (this folder's own first: the kit then uses the same one)
    sys.path.insert(0, str(KIT))
    sys.argv = [sys.argv[0], str(out)]
    import parry_take as parry
    fp, own = parry.fp, parry.own
    if not place.exists():
        raise fp.Refused("the test copy is not built")
    fp.FOCUS = fp.FOCUS.replace(own.COPY.stem, place.stem)
    own.COPY = place
    text = lambda name: (HERE / name).read_text(encoding="utf-8")
    put = lambda name, kind, where, source: f'local s = Instance.new("{kind}"); s.Name = "{name}"; s.Source = [=====[{source}]=====]; s.Parent = {where}; return s.Name .. " " .. #s.Source'

    class EngineTake(own.CopyTake):
        development = False
        faults = lambda self: []  # the table tells them, with the part of the fight they came in

        def ready(self):
            """The scripts and switches go in before Play, so they are there as the modules load: into the opened copy, which is never saved."""
            super().ready()
            self.note("switches", self.luau(" ".join(f'workspace:SetAttribute("{n}", {value(v)})' for n, v in switches.items()) + ' return "set"', "Edit"))
            self.note("in", self.luau(put("EngineServer", "Script", 'game:GetService("ServerScriptService")', program("Server", switches, lines)), "Edit"))
            self.note("in", self.luau(put("EngineClient", "LocalScript", 'game:GetService("StarterPlayer").StarterPlayerScripts', program("Client", switches, lines)), "Edit"))
            pilot = text("EnginePilot.luau").replace("--!nonstrict", '--!nonstrict\nwhile not workspace:GetAttribute("AsuraReady") do task.wait(0.2) end', 1)
            self.note("in", self.luau(put("EnginePilot", "Script", 'game:GetService("ServerScriptService")', pilot), "Edit"))

    with EngineTake(str(out)) as take:
        press = lambda key, seconds: parry.keys(take, [{"action": "keyDown", "key_code": key}, parry.wait(seconds), {"action": "keyUp", "key_code": key}])
        said, faults, broke = walk(take, lines, parry.RELIC, press)
    return finish(out, head, lines, left, said, faults, broke)


def finish(out, head, lines, left, said, faults, broke):
    red, table = judge(lines, said, faults)
    if broke:
        red.insert(0, broke)
    chats = {l["chat"] for l in lines + left}
    tell(out, head, red, table, left, [p.stem for p in sorted(LINES.glob("*.toml")) if p.stem not in chats])
    return 1 if red else 0


def stand_in():
    """The whole run without Studio. First the asking half itself in a small made-up world (EngineStub.luau), then this half, from first line to last."""
    trial = [dict(name="t: " + n, chat="t", id=n, where="stand-in", side="Server", green="-", when=w, luau=code, **more) for n, w, code, more in (
        ("good", ["fight"], 'return E.foe ~= nil, "he is there"', {}),
        ("late", ["fight"], 'n += 1 return n > 3, n', dict(setup="local n = 0")),
        ("never", ["fight"], 'return false, "no"', {}),
        ("breaks", ["fight"], 'n += 1 return n ~= 3, n', dict(setup="local n = 0", always=True)),
        ("holds", ["fight", "second"], 'return true, E.Phase', dict(always=True)),
        ("told", ["second"], 'return true, "7 | 8"', dict(tell=True)),
        ("faulty", ["fight"], 'return nil + 1', {}),
        ("no start", ["fight"], 'return true', dict(setup='error("nothing here")')),
        ("waits", ["fight"], 'task.wait(1) return true', {}),
        ("unasked", ["end"], 'return true, ""', {}),
        ("nothing yet", ["fight"], 'return nil', {}))]
    with tempfile.TemporaryDirectory() as d:
        path = Path(d) / "trial.luau"
        path.write_text((HERE / "EngineStub.luau").read_text(encoding="utf-8").replace("--[[PROGRAM]]", program("Server", {"AsuraWideLake": True}, trial)), encoding="utf-8")
        got = subprocess.run([str(LUAU / "luau.exe"), str(path)], capture_output=True, text=True, timeout=60)
    said, faults = rows(got.stdout)
    want = dict(good="green", late="green", never="open", breaks="red", holds="green", told="told", faulty="BROKEN", waits="BROKEN", unasked="never asked") | {"no start": "BROKEN", "nothing yet": "never asked"}
    assert got.returncode == 0 and {k[3:]: v["state"] for k, v in said.items()} == want, (got.stdout, got.stderr)
    assert said["t: told"]["said"] == "7 8" and "fight" in said["t: breaks"]["said"]
    assert [f["n"] for f in faults] == [1, 3], faults
    red, _ = judge(trial, {"Server": said}, {"Server": faults})
    assert len(red) == 7 + 1 and "listener failed" in red[-1], red  # the plain warning is only seen

    switches, lines, left = collect()
    check(switches, lines)
    for l in left:  # in the trial every line is asked, also those whose switch is off today
        compiled("local _ = { " + maker(l) + " }", l["where"])
    lines, off = lines + left, left

    class Stand:
        """Says what the game would say, all lines green; `mind` = his mind fails, `stuck` = the change never comes, `gone` = the fight never opens."""
        def __init__(self, fault=""):
            self.fault, self.did = fault, []

        note = lambda self, what, value="": self.did.append((what, str(value)))
        focus = lambda self: None
        still = lambda self, name: self.did.append(("still", name))

        def wait_open(self, code, seconds, side="Server"):
            if self.fault == "gone" and code == FIGHT:
                raise SystemExit("open not reached in 70 s")
            assert "true" in self.luau(code, side), code

        def luau(self, code, side="Client"):
            if "EngineSaid" in code:
                n = int(re.search(r"v\.Value, (\d+)", code)[1])
                text = "\n".join(f"line|{l['name']}|{'told' if l.get('tell') else 'green'}|5|0.10|fine" for l in lines if l["side"] == side)
                if self.fault == "mind" and side == "Server":
                    text += "\nfault|812|fight|warning [CharacterService] Step listener failed: BossTactics:40: attempt to index nil"
                return '"' + text[n - 1:n + 5999].replace("\n", "\\n") + '"'
            if code == SHOT:
                return "false"
            if code == LAKE:
                return "Wading"
            return "false" if code == SECOND and self.fault == "stuck" else "true"

    real, clock = (time.sleep, time.time), [0.0]
    time.sleep, time.time = lambda s: clock.__setitem__(0, clock[0] + s), lambda: clock[0]
    try:
        with tempfile.TemporaryDirectory() as d:
            for fault, code in (("", 0), ("mind", 1), ("stuck", 1), ("gone", 1)):
                take = Stand(fault)
                began = clock[0]
                got = walk(take, lines, "relic", lambda key, seconds: time.sleep(seconds))
                assert finish(Path(d), "stand-in " + fault, lines, [], *got) == code, fault
                assert (("still", "second_form") in take.did) == (fault not in ("stuck", "gone"))
                print(f"-- stand-in {fault or 'green'}: {clock[0] - began:.0f} s of the game's time without what Studio itself needs\n")
    finally:
        time.sleep, time.time = real
    print(f"STAND-IN PASSED: {len(lines)} lines, {len(off)} of them wait for their switch")
    return 0


if __name__ == "__main__":
    if sys.argv[1:] == ["--stand-in"]:
        sys.exit(stand_in())
    if len(sys.argv) not in (3, 4):
        sys.exit(__doc__)
    sys.exit(main(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve(), sys.argv[3] if len(sys.argv) == 4 else Path(sys.argv[2]).stem))

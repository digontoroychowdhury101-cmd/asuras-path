"""ENGINE RUN: what only the running game can show, one run for each joined package, no picture judged (Pipeline, 26 Dec 2026).
    PYTHONUTF8=1 python tools/qa/engine_run.py --stand-in                  # no Studio: every line compiled, then the whole run from first line to last
    PYTHONUTF8=1 python tools/qa/engine_run.py OUT PLACE.rbxlx [HEAD]      # through tools/job_queue.py only, its text begins with ENGINE RUN
    PYTHONUTF8=1 python tools/qa/engine_run.py OUT PLACE.rbxlx HEAD --off  # the short run before a save: every switch off, the lines of engine_off.toml
The lines come from every chat, one TOML file each (LINES below, README.md there says how). It opens the test copy in a Studio of its own, sets
the switches, walks through relic, awakening, first form, today's change and today's second form, and asks every line while its part runs.
Red: a line that is not green, any script error, any caught warning. The table lies in OUT/table.txt. Nothing is saved or uploaded."""
import json, os, re, subprocess, sys, tempfile, time, tomllib
from pathlib import Path

HERE = Path(__file__).resolve().parent
MAIN = Path("C:/Users/disha/AsurasPath")
LINES = MAIN / "outputs/orchestration/evidence/pipeline/engine_lines"
BESIDE = Path(__file__).resolve().parent / "engine_lines"  # for a chat that may not write there: committed on its own branch, it comes with its package
KIT = MAIN / ".claude/worktrees/parry-meets/tools/qa"  # shortcut: Player feel's test-copy take is not in the game's branch yet; take it from tools/qa once it landed
LUAU = MAIN / "work/bin/luau"
PHASES = ("start", "wake", "fight", "change", "second", "end", "others")  # others: after his fight, another boss and an ordinary foe
KEYS = {"id", "green", "side", "when", "luau", "setup", "always", "tell", "needs", "what"}
CAUGHT = re.compile(r"fail|error|attempt to|could not|infinite yield|not a valid|refused|\[?BossTactics|\[AIService", re.I)  # warnings a script gives when it caught its own fault
# Studio's own: a local copy bakes its textures anew, seen in every test copy. 203785492 is a sound of the Rojo plugin's (tools/qa/rojo_preloader_fix/README.md), in every console since October
KNOWN = re.compile(r"Failed to upload TexturePack|203785492")
SHOT = 'local g = game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("AsuraHandoff"); local s = g and g:FindFirstChild("HandoffSkip"); return tostring(s ~= nil and s.Visible)'
LAKE = 'return tostring(workspace:GetAttribute("AsuraShenLake"))'
FIGHT = 'return tostring(game:GetService("Players"):GetPlayers()[1]:GetAttribute("AsuraEncounter") ~= nil and workspace:GetAttribute("AsuraShenLake") == "Fight")'
SECOND = 'local b = game:GetService("CollectionService"):GetTagged("EngineBoss")[1]; return tostring(b ~= nil and b:GetAttribute("AsuraBossPhase") == 2)'
FALLEN = 'return tostring(game:GetService("Players"):GetPlayers()[1]:GetAttribute("AsuraEncounter") == nil)'
# his last warned blow has landed and no new one is told
QUIET = 'local b = game:GetService("CollectionService"):GetTagged("EngineBoss")[1]; local at = b and tonumber(string.match(b:GetAttribute("AsuraTelegraph") or "", "([%d%.]+)$")); return tostring(at == nil or at < workspace:GetServerTimeNow() - 0.3)'
STILLS = {"form1_stand": "", "form1_near": "near", "form1_temple": "temple", "form1_hall": "hall"}  # name: the lens (EngineLens.luau), "" = the player's own. Eight at most in a run
# Cloud GPU's question (LIGHT_STILLS.md), asked on the player's side: are three of the six lanterns out? "none" = the lights that put them out are not in this package
DARK = '''if not game:GetService("Players").LocalPlayer.PlayerScripts:FindFirstChild("HuntLight", true) then return "none" end
local folder = workspace:FindFirstChild("AsuraArenaLighting")
local stand, out, n = folder and folder:FindFirstChild("AnselmLanterns"), {}, 0
local flames = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.LakeLook).flames()
for _, pane in if stand then stand:GetDescendants() else {} do
	if pane:IsA("BasePart") and string.match(pane.Name, "Glow$") and pane.Color.R < 0.3 then
		local nearest, reach = 1, math.huge
		for i, flame in flames do
			local off = (flame - pane.Position).Magnitude
			if off < reach then nearest, reach = i, off end
		end
		out[nearest] = true
	end
end
for _ in out do n += 1 end
return tostring(n >= 3)'''
# 75 studs inside the ring's edge, or half way in where the ring is small
WADE = '''local L = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld).shenLake()
local c, o, g = L.Arena.Center, L.Gate.Outside, L.Gate.Inside
local out = Vector3.new(o.X - c.X, 0, o.Z - c.Z).Unit
local r = L.Arena.Radius or math.min(L.Arena.Size.X, L.Arena.Size.Z) / 2 -- today's ring is a rectangle without a radius (1398)
local at = Vector3.new(c.X, g.Y, c.Z) + out * math.max(r - 75, r / 2)
local pl = game:GetService("Players"):GetPlayers()[1]
pcall(pl.RequestStreamAroundAsync, pl, at, 8)
pl.Character:PivotTo(CFrame.lookAt(at, Vector3.new(c.X, at.Y, c.Z))); return "inside, radius " .. r'''
# WADE on the package's own lake, without Studio: is that spot in the ring?
WADED = '''local Layout = require("./LandmarkLayout"); Layout.WideLake = %s
local Overworld = require("./Overworld")
local V = {}; V.__index = function(v, k) if k == "Unit" then local n = math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2); return V.new(v.X / n, v.Y / n, v.Z / n) end end
V.new = function(x, y, z) return setmetatable({ X = x, Y = y, Z = z }, V) end
V.__add = function(a, b) return V.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end; V.__mul = function(a, n) return V.new(a.X * n, a.Y * n, a.Z * n) end
local Vector3, CFrame, spot = { new = V.new }, { lookAt = function(at) return at end }, nil
local pl = { RequestStreamAroundAsync = function() end, Character = { PivotTo = function(_, at) spot = at end } }
local game = { GetService = function(_, name) return if name == "Players" then { GetPlayers = function() return { pl } end } else { AsurasPath = { Shared = { Overworld = Overworld } } } end }
local function require(module) return module end
local said = (function()
%s
end)()
local A = Overworld.shenLake().Arena
local x, z = math.abs(spot.X - A.Center.X), math.abs(spot.Z - A.Center.Z)
assert(if A.Radius then math.sqrt(x * x + z * z) < A.Radius - 10 else x < A.Size.X / 2 - 10 and z < A.Size.Z / 2 - 10, "outside the ring")
print(string.format("%%s, %%.0f studs from the middle", said, math.sqrt(x * x + z * z)))'''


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


def switched_off():
    """The short run before a save: no switch, its own lines and those named there."""
    given = tomllib.loads((HERE / "engine_off.toml").read_text(encoding="utf-8"))
    with tempfile.TemporaryDirectory() as d:
        (Path(d) / "off.toml").write_text((HERE / "engine_off.toml").read_text(encoding="utf-8"), encoding="utf-8")
        _, own, _ = collect(Path(d))
    _, on, left = collect()
    others = {l["name"]: l for l in on + left}
    if gone := [n for n in given["also"] if n not in others or others[n].get("needs")]:
        raise Bad(f"engine_off.toml: no such line, or it needs a switch: {gone}")
    return {}, own + [others[n] for n in given["also"]], []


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
    bad = [f"{l['where']}: nothing in the game lies at {one}" for l in lines for one in lost(l.get("setup", "") + "\n" + l["luau"])]
    if bad:
        raise SystemExit("\n".join(dict.fromkeys(bad)))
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


# The game keeps the longest step of the last two minutes only, so a slow one was told in the wrong part (1412). In the opened copy it writes each down itself.
STEP = "stepTimes[stepTimeIndex] = (os.clock() - started) * 1000"
LONG = STEP + """
			if stepTimes[stepTimeIndex] > 10 then
				_G.EngineLong = _G.EngineLong or {}
				table.insert(_G.EngineLong, { Ms = stepTimes[stepTimeIndex], At = DateTime.now().UnixTimestampMillis, Clock = os.clock(), Part = workspace:GetAttribute("EnginePhase") or "loading" })
			end"""
RECORD = f"""local m = game:GetService("ServerScriptService"):FindFirstChild("CharacterService", true)
local s = m.Source
local a, b = string.find(s, [[{STEP}]], 1, true)
if not a or string.find(s, [[{STEP}]], b, true) then return "NOT RECORDED: the step's own line is not there once" end
m.Source = string.sub(s, 1, a - 1) .. [[{LONG}]] .. string.sub(s, b + 1)
return "recorded" """
# Every two seconds: moment | all programs together | Studio | the largest others, in percent of the whole processor. Windows does not tell the time of its own protected ones.
WATCH = """$cores = [Environment]::ProcessorCount; $old = @{}; $was = 0
while ($true) {
  $t = [DateTimeOffset]::Now.ToUnixTimeMilliseconds(); $now = @{}; $by = @{}; $all = 0
  foreach ($p in Get-Process) { $c = $p.CPU; if ($null -ne $c) { $now[$p.Id] = $c; if ($old.ContainsKey($p.Id)) { $d = $c - $old[$p.Id]; $all += $d; $by[$p.ProcessName] += $d } } }
  if ($was) { $f = 100000 / ($t - $was) / $cores
    $top = $by.GetEnumerator() | Where-Object { $_.Key -notlike 'RobloxStudio*' } | Sort-Object Value -Descending | Select-Object -First 2 | ForEach-Object { '{0} {1:N0} %' -f $_.Key, ($_.Value * $f) }
    [Console]::Out.WriteLine(('{0}|{1:N0}|{2:N0}|{3}' -f $t, ($all * $f), ($by['RobloxStudioBeta'] * $f), ($top -join ', '))); [Console]::Out.Flush() }
  $old = $now; $was = $t; Start-Sleep -Milliseconds 2000
}"""


def beside(said, load):
    """Writes the PC's load at that moment in place of each `@milliseconds` a line told."""
    looks = [r.split("|") for r in load.splitlines() if r.count("|") == 3]

    def one(m):
        at = int(m[1])
        look = next((r for r in looks if at <= int(r[0]) <= at + 5000), None)  # a look speaks of the two seconds before it
        return time.strftime("%H:%M:%S", time.localtime(at / 1000)) + (f" (PC {look[1]} %, Studio {look[2]} %, then {look[3]})" if look else " (load not known)")
    for told in said["Server"].values():
        told["said"] = re.sub(r"@(\d{13})", one, told["said"])


def walk(take, lines, relic, press, off=False):
    """Relic, awakening, first form, today's change, today's second form; `off`: from the first form straight to the others. Returns what both sides said, also when a part of the way broke."""
    def say(code):
        got = take.luau(code, "Server").strip('"')
        if "ExecuteLuauTool" in got:  # a step that throws ends the run at once: 1398 waited 70 s for a fight that could not begin
            raise Bad("a step threw: " + got.replace("\\n", " ")[-300:])
        return got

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

    def still(name, lens=""):
        say(f'workspace:SetAttribute("EngineLens", "{lens}") return "ok"')
        time.sleep(1.2 if lens else 0.3)  # water, mist and brightness follow the lens
        for _ in range(20):
            if lens in ("temple", "hall") or "true" in say(QUIET):
                break
            time.sleep(0.2)
        take.still(name)
        say('workspace:SetAttribute("EngineLens", "") return "ok"')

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
        if off:
            part("end", 3, 12)
        else:
            say('workspace:SetAttribute("EnginePhase", "stills") return "ok"')  # no line is asked while the lens stands elsewhere
            for name, lens in STILLS.items():
                if "true" in say(SECOND):
                    raise Bad(f"{name}: he is in his second form already")
                still(name, lens)
            if "none" not in take.luau(DARK):  # the lanterns come back with his next blow, so this picture waits for nothing
                say('workspace:SetAttribute("EngineGo", "beads") return "ok"')
                began, dark = time.time(), False
                while not dark and time.time() - began < 45:
                    time.sleep(0.1)
                    dark = "true" in take.luau(DARK)
                if dark:
                    take.still("form1_dark")
                else:
                    take.note("form1_dark", "left out: never three lanterns out in 45 s")
            say('workspace:SetAttribute("EngineGo", "half") return "ok"')
            part("change", 6, 45, lambda: "true" in say(SECOND) and "true" not in take.luau(SHOT))
            if "true" not in say(SECOND):
                raise Bad("his second form never came")
            part("second", 8, 9)
            still("form2_stand")
            part("second", 25, 50)
            say('workspace:SetAttribute("EnginePhase", "fall"); workspace:SetAttribute("EngineGo", "fall") return "ok"')  # a part of its own: as he falls the ruins rise, and no line of his second form may ask then
            began = time.time()
            while "true" not in say(FALLEN) and time.time() - began < 30:
                time.sleep(0.5)
            take.note("fall", f"{time.time() - began:.0f} s")  # not in time: the lines of the end say so, and the way goes on
            part("end", 3, 10)
        say('workspace:SetAttribute("EngineGo", "others") return "ok"')
        part("others", 5, 95)
    except (Exception, SystemExit) as e:  # a refused film is a SystemExit. The table is told in any case, and says where the way ended
        broke = f"the way ended: {type(e).__name__}: {e}"
    finally:
        try:
            read()
        except (Exception, SystemExit) as e:
            broke = f"{broke or ''} the lines could not be read: {e}".strip()
    return said, faults, broke


def main(out, place, head, off=False):
    switches, lines, left = switched_off() if off else collect()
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

        def tool(self, name, **args):
            try:
                return super().tool(name, **args)
            except (KeyError, ValueError):  # while a second Studio starts, the answer holds no list of places at all (1385)
                if name != "list_roblox_studios":
                    raise
                return '{"studios": []}'

        def ready(self):
            """The scripts and switches go in before Play, so they are there as the modules load: into the opened copy, which is never saved."""
            super().ready()
            got = self.luau(RECORD, "Edit").strip('"')
            self.note("long steps", got)
            if got != "recorded":
                raise fp.Refused("the copy does not write its long steps down: " + got)
            self.note("switches", self.luau(" ".join(f'workspace:SetAttribute("{n}", {value(v)})' for n, v in switches.items()) + ' return "set"', "Edit"))
            self.note("in", self.luau(put("EngineServer", "Script", 'game:GetService("ServerScriptService")', program("Server", switches, lines)), "Edit"))
            self.note("in", self.luau(put("EngineClient", "LocalScript", 'game:GetService("StarterPlayer").StarterPlayerScripts', program("Client", switches, lines)), "Edit"))
            self.note("in", self.luau(put("EngineLens", "LocalScript", 'game:GetService("StarterPlayer").StarterPlayerScripts', text("EngineLens.luau")), "Edit"))
            pilot = text("EnginePilot.luau").replace("--!nonstrict", '--!nonstrict\nwhile not workspace:GetAttribute("AsuraReady") do task.wait(0.2) end', 1)
            self.note("in", self.luau(put("EnginePilot", "Script", 'game:GetService("ServerScriptService")', pilot), "Edit"))

    out.mkdir(parents=True, exist_ok=True)
    with open(out / "load.txt", "w", encoding="utf-8") as told, EngineTake(str(out)) as take:
        watch = subprocess.Popen(["powershell", "-NoProfile", "-Command", WATCH], stdout=told, stderr=subprocess.DEVNULL)
        press = lambda key, seconds: parry.keys(take, [{"action": "keyDown", "key_code": key}, parry.wait(seconds), {"action": "keyUp", "key_code": key}])
        try:
            said, faults, broke = walk(take, lines, parry.RELIC, press, off)
        finally:
            watch.kill()
    beside(said, (out / "load.txt").read_text(encoding="utf-8", errors="replace"))
    return finish(out, head, lines, left, said, faults, broke)


def finish(out, head, lines, left, said, faults, broke):
    red, table = judge(lines, said, faults)
    if broke:
        red.insert(0, broke)
    chats = {l["chat"] for l in lines + left}
    tell(out, head, red, table, left, [p.stem for p in sorted(LINES.glob("*.toml")) if p.stem not in chats])
    return 1 if red else 0


def lost(text):
    """Fixed paths under ReplicatedStorage that default.project.json does not have: WaitForChild on one of them waits for ever (26 Dec 2026: Net lies beside Shared)."""
    root = json.loads((HERE.parents[1] / "default.project.json").read_text(encoding="utf-8"))["tree"]["ReplicatedStorage"]
    bad = []
    for m in re.finditer(r'(E\.Shared|game:GetService\("ReplicatedStorage"\))((?:\.\w+|:WaitForChild\("\w+"\))*)', text):
        way = [root, root["AsurasPath"], root["AsurasPath"]["Shared"]] if m[1] == "E.Shared" else [root]
        for name in re.findall(r"\w+", m[2].replace(":WaitForChild", "")):
            if way[-1] is not root and (way[-1].get("$path") or way[-1].get("$className", "Folder") != "Folder"):
                break  # a script or a remote: what follows is its own
            if name == "Parent":
                way.pop()
            elif name in way[-1]:
                way.append(way[-1][name])
            else:
                bad.append(m[0])
                break
    return bad


def entrance(args, env):
    """Why this may not start a real run, or nothing. 26 Dec 2026: `engine_run.py check boss-rigs.toml`, meant as a dry look, was one for three minutes."""
    if len(args) not in (2, 3) and not (len(args) == 4 and args[3] == "--off"):
        return __doc__
    if not args[1].endswith(".rbxlx"):
        return f"{args[1]} is no test copy (.rbxlx). To try your lines without Studio: engine_run.py --stand-in"
    if "ASURA_TICKET" not in env:
        return "a real run starts through tools/job_queue.py only. Without Studio: engine_run.py --stand-in"
    return ""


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
        ("stands", ["fight"], 'return true', dict(setup='task.wait(99)')),
        ("waits", ["fight"], 'task.wait(1) return true', {}),
        ("unasked", ["end"], 'return true, ""', {}),
        ("nothing yet", ["fight"], 'return nil', {}))]
    with tempfile.TemporaryDirectory() as d:
        path = Path(d) / "trial.luau"
        path.write_text((HERE / "EngineStub.luau").read_text(encoding="utf-8").replace("--[[PROGRAM]]", program("Server", {"AsuraWideLake": True}, trial)), encoding="utf-8")
        got = subprocess.run([str(LUAU / "luau.exe"), str(path)], capture_output=True, text=True, timeout=60)
    said, faults = rows(got.stdout)
    want = dict(good="green", late="green", never="open", breaks="red", holds="green", told="told", faulty="BROKEN", waits="BROKEN", stands="BROKEN", unasked="never asked") | {"no start": "BROKEN", "nothing yet": "never asked"}
    assert got.returncode == 0 and {k[3:]: v["state"] for k, v in said.items()} == want, (got.stdout, got.stderr)
    assert said["t: told"]["said"] == "7 8" and "fight" in said["t: breaks"]["said"]
    assert [f["n"] for f in faults] == [1, 3], faults
    red, _ = judge(trial, {"Server": said}, {"Server": faults})
    assert len(red) == 8 + 1 and "listener failed" in red[-1], red  # the plain warning is only seen

    job = {"ASURA_TICKET": "1"}
    assert not entrance(["out", "x.rbxlx"], job) and not entrance(["out", "x.rbxlx", "abc"], job)
    assert all((entrance(["check", "boss-rigs.toml"], job), entrance(["out", "x.rbxlx"], {}), entrance(["--help"], job)))

    with tempfile.TemporaryDirectory() as d:  # both rings, as the package's own files give them
        for name in ("Overworld", "LandmarkLayout"):
            (Path(d) / f"{name}.luau").write_text((HERE.parents[1] / "src/shared" / f"{name}.luau").read_text(encoding="utf-8"), encoding="utf-8")
        for wide in ("false", "true"):
            (Path(d) / "wade.luau").write_text(WADED % (wide, WADE), encoding="utf-8")
            got = subprocess.run([str(LUAU / "luau.exe"), "wade.luau"], cwd=d, capture_output=True, text=True, timeout=60)
            assert got.returncode == 0 and got.stdout.startswith("inside, radius"), (wide, got.stdout, got.stderr)
            print(f"-- the step into the ring, wide lake {wide}: {got.stdout.strip()}")

    asked = (HERE / "EngineRun.luau").read_text(encoding="utf-8")
    asked = asked[asked.index("\tlocal function acts("):asked.index('\tif side == "Server" then\n\t\tworkspace:GetAttributeChangedSignal("EngineGo"):Connect(function()\n\t\t\tif workspace:GetAttribute("EngineGo") ~= "others"')]
    still_ = 'workspace:SetAttribute("AnselmPilot", "Stand")'
    assert still_ in asked
    for name, text, good in (("as it is", asked, "true"), ("as in 1402", asked.replace(still_, ""), "false")):  # there the pilot walked the player off to Anselm
        with tempfile.TemporaryDirectory() as d:
            (Path(d) / "others.luau").write_text((HERE / "EngineOthers.luau").read_text(encoding="utf-8").replace("--[[OTHERS]]", text), encoding="utf-8")
            got = subprocess.run([str(LUAU / "luau.exe"), "others.luau"], cwd=d, capture_output=True, text=True, timeout=60)
        assert got.returncode == 0 and re.search(rf"^foe\t{good}\t", got.stdout, re.M), (name, got.stdout, got.stderr)
        print(f"-- the other foes, {name}: {got.stdout.strip()}")

    remote = 'E.Shared%s:WaitForChild("Net"):WaitForChild("StateSnapshots").OnClientEvent:Connect(f)'
    assert lost(remote % "") and not lost(remote % ".Parent") and not lost('require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld).shenLake()')
    assert lost("require(E.Shared.NoSuchThing)") and not lost("require(E.Shared.Overworld).shenLake()")

    step = (HERE.parents[1] / "src/server/CharacterService.luau").read_text(encoding="utf-8")
    assert step.count(STEP) == 1, "the line that times a step has changed: STEP"
    compiled(step.replace(STEP, LONG), "CharacterService with its long steps written down")
    compiled(RECORD, "RECORD")
    trial = {"Server": {"slow": {"said": "12.0 ms fight @1798300000500; 11.0 ms end @1798300060000"}}}
    beside(trial, "1798299999000|10|5|a 1 %\n1798300001000|90|40|python 35 %, chrome 4 %\n")
    assert re.fullmatch(r"12.0 ms fight [\d:]{8} \(PC 90 %, Studio 40 %, then python 35 %, chrome 4 %\); 11.0 ms end [\d:]{8} \(load not known\)", trial["Server"]["slow"]["said"]), trial

    switches, lines, left = collect()
    check(switches, lines)
    compiled((HERE / "EngineLens.luau").read_text(encoding="utf-8"), "EngineLens")
    check(switches, left)  # in the trial every line is asked, also those whose switch is off today
    lines, off = lines + left, left
    nothing, short, _ = switched_off()
    check(nothing, short)
    assert not nothing and all(not l.get("needs") for l in short) and {"others", "fight"} <= {w for l in short for w in l["when"]}

    class Stand:
        """Says what the game would say, all lines green; `mind` = his mind fails, `stuck` = the change never comes, `gone` = the fight never opens,
        `lit` = the lanterns stay on, `none` = no light of his can put them out."""
        def __init__(self, fault=""):
            self.fault, self.did, self.half = fault, [], False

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
            if code == DARK:
                return {"lit": "false", "none": "none"}.get(self.fault, "true")
            if code == LAKE:
                return "Wading"
            if code == WADE and self.fault == "throws":
                return "sabuiltin_Assistant.Tools.ExecuteLuauTool:285: attempt to perform arithmetic (sub) on nil and number"
            if code == SECOND:  # his second form comes only once the run has asked for it
                return "true" if self.half and self.fault != "stuck" else "false"
            self.half = self.half or '"half"' in code
            return "true"

    real, clock = (time.sleep, time.time), [0.0]
    time.sleep, time.time = lambda s: clock.__setitem__(0, clock[0] + s), lambda: clock[0]
    try:
        with tempfile.TemporaryDirectory() as d:
            for fault, code in (("", 0), ("mind", 1), ("stuck", 1), ("gone", 1), ("lit", 0), ("none", 0)):
                take = Stand(fault)
                began = clock[0]
                got = walk(take, lines, "relic", lambda key, seconds: time.sleep(seconds))
                assert finish(Path(d), "stand-in " + fault, lines, [], *got) == code, fault
                want = [] if fault == "gone" else [*STILLS] + ["form1_dark"] * (fault not in ("lit", "none")) + ["form2_stand"] * (fault != "stuck")
                assert [name for what, name in take.did if what == "still"] == want, take.did
                print(f"-- stand-in {fault or 'green'}: {clock[0] - began:.0f} s of the game's time without what Studio itself needs\n")
            every, lines = lines, short  # Stand answers for `lines`
            for fault, code in (("", 0), ("mind", 1), ("throws", 1)):
                take = Stand(fault)
                began = clock[0]
                got = walk(take, lines, "relic", lambda key, seconds: time.sleep(seconds), True)
                assert finish(Path(d), "stand-in off " + fault, lines, [], *got) == code, fault
                assert not {what for what, _ in take.did} & {"still", "change", "second"}, take.did
                assert fault != "throws" or "a step threw" in got[2] and "arithmetic" in got[2] and not {what for what, _ in take.did} & {"fight", "others"}, got[2]
                print(f"-- stand-in off {fault or 'green'}: {clock[0] - began:.0f} s of the game's time\n")
            lines = every
    finally:
        time.sleep, time.time = real
    print(f"STAND-IN PASSED: {len(short)} lines with every switch off; {len(lines)} lines, {len(off)} of them wait for their switch")
    return 0


if __name__ == "__main__":
    if sys.argv[1:] == ["--stand-in"]:
        sys.exit(stand_in())
    if why := entrance(sys.argv[1:], os.environ):
        sys.exit(why)
    sys.exit(main(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve(), sys.argv[3] if len(sys.argv) > 3 else Path(sys.argv[2]).stem, len(sys.argv) == 5))

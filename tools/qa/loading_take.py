#!/usr/bin/env python3
"""How long a player waits for loading: today beside the new way, for a newcomer and for a returning player. One film ticket, four Plays.

    python3 tools/qa/loading_take.py                      # all four, one after the other
    python3 tools/qa/loading_take.py today|new fresh|back # one of them
    python3 tools/qa/loading_take.py table FOLDER         # the table again, from the files of a run

fresh: a new record. He presses Begin Journey, passes the screens, is set onto the lobby gate and runs the road from the Gateway Glade.
back:  a record that last rested at the Basin Cistern, 6,000 studs away (Workspace.AsuraStudioAltar). He runs the road from there.
Both attributes are set in Edit for the Play alone and taken away after it, also after an error. Every Play is a new server, so "back" is a
returning player on a NEW server; one that already runs needs a second client.
Evidence type: Studio, one player, throwaway saves, nothing saved.
"""
import json
import os
import subprocess
import sys
import threading
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import film_preflight as fp  # noqa: E402

FLAGS = '''workspace:SetAttribute("AsuraGroundFirst", %s) workspace:SetAttribute("AsuraStudioAltar", %s)
return tostring(workspace:GetAttribute("AsuraGroundFirst")) .. " " .. tostring(workspace:GetAttribute("AsuraStudioAltar"))'''
ROAD = {"fresh": ["Altar_MonasteryGate", "Altar_BellTerrace", "Altar_BambooShrine"], "back": ["Altar_BasinCistern", "B3_KilnWorks", "M1_PassFoot"]}
CALL = 'return game:GetService(%s).QA_LoadingWatch.Call:Invoke(%s)'
MEMORY = r'''"$([math]::Round((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory/1MB,1)) GB free, swap file $([math]::Round((Get-Item C:\pagefile.sys -Force).Length/1GB,1)) GB"'''


class Loading(fp.Take):
    """The Play is filmed from its first menu on, so nothing is waited for: no terrain, no textures, and screens are part of the picture."""
    new, who = False, "fresh"

    def start(self) -> None:
        self.ready()
        self.memory = [fp.powershell(MEMORY)]
        self.note("memory", self.memory[0])
        self.armed = True
        self.note("switches", self.luau(FLAGS % ("true" if self.new else "nil", '"Altar_BasinCistern"' if self.who == "back" else "nil"), "Edit"))
        self.tool("start_stop_play", is_start=True)
        self.playing = True

    def __exit__(self, *a) -> None:
        try:
            super().__exit__(*a)
        finally:
            if getattr(self, "armed", False):
                time.sleep(3)
                self.note("switches taken away", self.luau(FLAGS % ("nil", "nil"), "Edit"))

    def uncovered(self) -> None:
        pass

    def server(self, op: str) -> str:
        got = self.luau(CALL % ('"ServerScriptService"', json.dumps(op)), "Server").strip('"')
        self.note(op, got[:300])
        return got

    def client(self, *said: str) -> str:
        return self.luau('return game:GetService("Players").LocalPlayer.PlayerScripts.QA_LoadingWatch.Call:Invoke(%s)' % ", ".join(said))


def play(new: bool, who: str) -> dict:
    take = Loading(os.environ.get("ASURA_FILM_OUT") and f"{os.environ['ASURA_FILM_OUT']}/{'new' if new else 'today'}_{who}")
    take.new, take.who = new, who
    if not os.environ.get("ASURA_FILM_OUT"):
        take.out = take.out / f"{'new' if new else 'today'}_{who}"
    with take:
        def injected(name):
            try:
                take.inject(HERE / name)
                return "in"
            except fp.Refused:
                return ""
        take.until("client watch", lambda: injected("LoadingWatch.client.luau"), 90)
        take.until("server watch", lambda: injected("LoadingWatch.server.luau"), 90)
        now, began = map(float, take.server("clock").split()[:2])
        take.note("road", take.client('"run"', "{%s}" % ", ".join(map(json.dumps, ROAD[who]))))
        read = lambda: json.loads(json.loads(got) if (got := take.client('"read"')).startswith('"') else got)
        has = lambda what: any(e[1].startswith(what) for e in read()["events"])
        take.until("menu", lambda: has("menu"), 180)
        title: list = []

        def hands() -> None:  # beside the film: press the menu, pass the screens, step into the gate, sprint
            title.append(subprocess.run([sys.executable, str(HERE / "pass_title.py"), take.sid, "120"], capture_output=True, text=True))

        def feet() -> None:
            while not has("no screen"):
                time.sleep(0.3)
            take.server("alone")
            if who == "fresh":
                take.server("gate")
                take.client('"gate"')
            while not has("first steps"):
                time.sleep(0.3)
            take.tool("user_keyboard_input", datamodel_type="Client", actions=[{"action": "keyPress", "key_code": "CapsLock"}])  # InputMap: Sprint
        for work in (hands, feet):
            threading.Thread(target=work, daemon=True).start()
        for part in range(1, 9):
            take.film(f"{part}", 28)
            if read().get("done"):
                break
        got = read()
        got["server"] = take.server("clock")
        got["events"] = [[round(t - began, 2), what] for t, what in got["events"]]
        got["watched_from"] = round(now - began, 2)
        take.memory.append(fp.powershell(MEMORY))
        got["memory"] = take.memory
        for t, what in got["events"]:
            take.note(f"{t:7.2f} s", what)
        if title and title[0].returncode:
            take.note("THE SCREENS DID NOT PASS", title[0].stdout[-300:] + title[0].stderr[-300:])
        (take.out / "loading.json").write_text(json.dumps(got, indent=1), encoding="utf-8")
        return got


def rows(got: dict) -> list[str]:
    """One column of the table."""
    first = lambda what, after=0.0: next((t for t, w in got["events"] if w.startswith(what) and t >= after), None)
    sec = lambda t: "did not happen" if t is None else f"{t:.1f} s"
    menu, pressed, steps, screens = first("menu"), first("pressed"), first("first steps"), first("no screen")
    jump = next((t for t, w in got["events"] if w.startswith("moved") and screens and t > screens and (steps is None or t < steps)), None)
    holds = [w for w in got["waits"] if w[2] != "in his way"]
    worst = max(holds, key=lambda w: w[1], default=None)
    gone = [int(d) for d, (asked, missed) in got["missing"].items() if missed]
    stood = first("stands")
    return [
        ("up to " if stood is not None and stood - got["watched_from"] < 1 else "") + sec(stood),
        sec(menu),
        sec(None if pressed is None or steps is None else steps - pressed) if jump is None else f"{sec(screens - pressed)} to the lobby, {sec(steps - screens)} through the gate",
        "none" if worst is None else f"{worst[1]:.1f} s ({worst[2]})",
        f"{got['slowest'] * 1000:.0f} ms",
        "ground everywhere" if not gone else f"missing from {min(gone)} studs on, " + ", ".join(f"{d}: {100 * m // a}%" for d, (a, m) in sorted(got["missing"].items(), key=lambda x: int(x[0])) if m),
        f"{got.get('studs', 0)} studs" + ("" if got.get("done") else ", NOT FINISHED"),
        "; ".join(got["memory"]),
    ]


def table(folder: Path) -> str:
    names = ["Server start to standing in the world", "Server start to the menu", "Begin Journey to running", "Longest wait in 60 s of running", "Slowest frame in the run",
             "Ground ahead of him (32 to 512 studs)", "How far he came", "Memory before; after"]
    takes = [(t, json.loads((folder / t / "loading.json").read_text(encoding="utf-8"))) for t in ("today_fresh", "new_fresh", "today_back", "new_back") if (folder / t / "loading.json").exists()]
    head = {"today_fresh": "New player, today", "new_fresh": "New player, new", "today_back": "Returning player, today", "new_back": "Returning player, new"}
    cells = [rows(got) for _, got in takes]
    lines = ["| | " + " | ".join(head[t] for t, _ in takes) + " |", "|---" * (len(takes) + 1) + "|"]
    return "\n".join(lines + [f"| {name} | " + " | ".join(c[i] for c in cells) + " |" for i, name in enumerate(names)])


def main() -> int:
    if sys.argv[1:2] == ["table"]:
        print(table(Path(sys.argv[2])))
        return 0
    os.environ.setdefault("ASURA_FILM_OUT", str(HERE.parents[1] / "work/films" / time.strftime("%m%d-%H%M")))
    wanted = [(sys.argv[1] == "new", sys.argv[2])] if len(sys.argv) > 2 else [(False, "fresh"), (True, "fresh"), (False, "back"), (True, "back")]
    for new, who in wanted:
        play(new, who)
    print(table(Path(os.environ["ASURA_FILM_OUT"])))
    return 0


if __name__ == "__main__":
    sample = {"events": [[3.0, "watching"], [9.0, "stands at 1, 2"], [12.0, "menu"], [14.0, "pressed"], [15.0, "no screen"], [15.4, "first steps"]], "watched_from": 3.0,
              "waits": [[4, 0.7, "in his way"], [9, 2.5, "no ground"]], "missing": {"32": [10, 0], "512": [10, 3]}, "slowest": 0.05, "studs": 1900, "done": True, "memory": ["a", "b"]}
    assert rows(sample)[:4] == ["9.0 s", "12.0 s", "1.4 s", "2.5 s (no ground)"] and rows(sample)[5].startswith("missing from 512 studs on, 512: 30%"), rows(sample)
    sys.exit(main())

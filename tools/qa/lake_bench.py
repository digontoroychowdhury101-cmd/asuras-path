#!/usr/bin/env python3
"""Anselm's lake on a bench: one Play that takes orders, so a light or a mist is tuned in a minute and not in a film each.
A film ticket; nothing is saved and nothing uploaded.

    python tools/qa/lake_bench.py            the bench itself; starts like lake_six_take.py
    python tools/qa/lake_bench.py plan       the same, and while no order waits it works through lake_plan.py alone
    python tools/qa/lake_bench.py looks      the plan without its frame times, half as long
    python tools/qa/lake_bench.py order '{"code": true, "shots": [{"try": 1}]}'   waits for the answer and prints it

An order, every part optional, done in this sequence:
  code    true: this checkout's LakeBrothers, LakeLight, EnvironmentProfiles and EnvironmentController replace the running ones
  form    2: he takes his second form (there is no way back)
  luau    client code to run; what it returns comes back
  shots   list of {try 0..6 (0 = today), cam fight|temple|hall, warn red|gold, attrs {name: value}, wait seconds, name}
  look    a number of lake_plan.py, 0 is today: the pictures and marks lake_faults.py reads
  pair    a number of lake_plan.py, `in` the form: today, it, it, today, on all three levels; they count only with the processor under BUSY
  cost    1 or 2, the form he is in: frame times with the processor's load beside them
  end     true: the Play stops
  why     what this try is for
Pictures go into the film's folder as <order>_<name>.png, every order and its answer into bench.jsonl beside them. It ends by itself LIMIT
seconds after the ticket began, IDLE seconds without an order, or, the order in hand done, when a film of Bosses stands ready: the PC
has one Studio for all of Anselm (Orchestrator, 25 Dec 2026). With a plan it first takes the frame times of both
forms (26 Dec: ticket 901 gave its place away before its first look, 1057 before the second form's times)."""
import json
import re
import sys
import threading
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
ORDERS = HERE.parents[1] / "work/lake/bench"
LIMIT, IDLE = 1800, 420
BUSY = 70  # percent of the processor: over it a frame time says nothing (Orchestrator, 26 Dec 2026)
TURN, AFTER = 1000, 240  # with a plan: the second form begins at this second of the ticket at the latest; the plan done, so long it waits for an order
PAIR = 150  # so many seconds before the end no further look begins: the frame times of the second form need them
TICKETS = Path("C:/Users/disha/AsurasPath/work/orch_v/queue/tickets")
MINE = ["LakeBrothers", "LakeLight", "QA_LakeProfiles", "QA_LakeEnvironment"]
SWAP = '''--!nonstrict
local folder = game:GetService("Players").LocalPlayer.PlayerScripts:FindFirstChild("Controllers", true)
require(folder.EnvironmentController).Update = require(folder:WaitForChild("QA_LakeEnvironment%d")).Update
workspace:SetAttribute("LakeBenchCode", %d)
'''


def bosses_wait(at: Path = TICKETS) -> bool:
    """A film of Bosses that could start now: the queue calls a film "ready" too while the job it follows still runs (793 after 792)."""
    def read(path: Path) -> dict:
        try:
            return json.loads(path.read_text(encoding="utf-8"))
        except (OSError, ValueError):  # being written this moment
            return {}
    for path in at.glob("*.json"):
        t = read(path)
        if (t.get("chat"), t.get("kind"), t.get("state")) == ("bosses", "film", "ready"):
            if not t.get("after") or read(at / f"{int(t['after']):04d}.json").get("state") == "done":
                return True
    return False


def may_leave(plan: list) -> bool:
    return not any("pair" in step for step in plan)


def selftest() -> None:
    import tempfile
    with tempfile.TemporaryDirectory() as folder:
        at = Path(folder)
        film = {"chat": "bosses", "kind": "film", "state": "ready", "after": 7}
        (at / "0008.json").write_text(json.dumps(film))
        (at / "0007.json").write_text(json.dumps({"state": "running"}))
        assert not bosses_wait(at)
        (at / "0007.json").write_text(json.dumps({"state": "done"}))
        assert bosses_wait(at)
        (at / "0008.json").write_text(json.dumps({**film, "chat": "effects"}))
        assert not bosses_wait(at)
    plan = steps()
    assert [s for s in plan if "form" in s] == [{"form": 2}] and plan[0]["look"] == 0 and len({(s.get("in"), s.get("look"), s.get("pair")) for s in plan}) == len(plan)
    left = steps()
    last = max(i for i, step in enumerate(left) if "pair" in step)
    assert not may_leave(left) and not may_leave(left[last:]) and may_leave(left[last + 1:]) and may_leave([])
    short = steps()
    assert following(short, 0)["look"] == 0 and following(short, TURN + 1) == {"form": 2} and following(short, TURN + 50)["in"] == 2
    assert "pair" in following(short, LIMIT - PAIR + 1) and following(short, LIMIT) is None
    calm = [{"load": "40 5.1"}] * 4
    assert counts(calm) and not counts(calm[:3] + [{"load": "71 5.1"}]) and not counts(calm[:3] + [{"load": "not read"}])
    print("ok")


def counts(runs: list) -> bool:
    try:
        return all(float(run["load"].split()[0]) < BUSY for run in runs)
    except ValueError:
        return False


def steps() -> list:
    """The plan as orders. The outline is asked of three looks a form (the pose is the same in all). Frame times after the first look of each form,
    for the number in ORDERS/pick1 or pick2, else lake_plan's guess."""
    from lake_plan import FORMS, GUESS
    out = []
    for form, rows in FORMS.items():
        out += [{"form": 2}] if form == 2 else []
        looks = [{"look": n, "in": form, "outline": i in (0, 1, 3), "hall": True} for i, n in enumerate([0] + [row[0] for row in rows])]
        out += looks[:2] + [{"pair": GUESS[form], "in": form}] + looks[2:]  # the frame times before the rest: 1057 gave its place away and had none
    return out


def following(plan: list, second: float) -> dict | None:
    while plan and (plan[0].get("in") == 1 and second > TURN or "look" in plan[0] and second > LIMIT - PAIR):
        print("LEFT OUT, no time:", plan.pop(0), flush=True)
    return plan.pop(0) if plan else None


def bench(planned: bool) -> int:
    began = time.time()
    import film_preflight as fp
    from enemy_cost_take import plain
    from lake_light_take import COPIES, FORM2, READ, SRC, WADE, LakeTake, attr, put
    from lake_six_take import BOTH, COST, SIX, keep, shoot, stand
    import lake_plan
    plan = [s for s in steps() if "pair" not in s or sys.argv[1] == "plan"] if planned else []
    change = lake_plan.change if planned else (lambda name, source: source)
    result = {"titles": lake_plan.TITLES, "marks": {}, "posed": {}, "state": {}, "cost": {}, "load": {}}
    if may_leave(plan) and bosses_wait():  # known before the five minutes of a start, not one second after them (ticket 790)
        print("NOT STARTED: a film of Bosses stands ready", flush=True)
        return 1
    ORDERS.mkdir(parents=True, exist_ok=True)
    for old in (*ORDERS.glob("*.json"), *ORDERS.glob("pick*")):
        old.unlink()
    with LakeTake() as take:
        stand(take, change)
        take.luau(WADE, "Server")
        take.wait_open('return tostring(workspace:GetAttribute("AsuraShenLake") == "Fight")', 60)
        time.sleep(12)  # his entrance
        attr(take, "LakeStage", "hold", "Server")
        if not planned:
            attr(take, "AsuraLakeLook", True, "Server")
        attr(take, "LakeCam", "fight")
        last = time.time()
        round_ = 0

        def code(n: int) -> None:
            attr(take, "AsuraLakeLook", False)  # the running one puts back what it changed
            time.sleep(1)
            for side, where, name, path in COPIES:
                if name not in MINE:
                    continue
                source = change(name, (SRC / path).read_text(encoding="utf-8"))
                source = source.replace("Shared.Shared.EnvironmentProfiles)", f"Shared.Shared.QA_LakeProfiles{n})")
                source = re.sub(r"script\.Parent\.(LakeLight|LakeBrothers)\b", rf"script.Parent.\g<1>{n}", source)
                source = re.sub(r"Controllers\.(LakeLight)\b", rf"Controllers.\g<1>{n}", source)
                put(take, side, where, f"{name}{n}", source)
            script = take.out / f"swap{n}.client.luau"
            take.out.mkdir(parents=True, exist_ok=True)
            script.write_text(SWAP % (n, n), encoding="utf-8")
            take.inject(script)
            take.wait_open(f'return tostring(workspace:GetAttribute("LakeBenchCode") == {n})', 20, "Client")
            attr(take, "AsuraLakeLook", True)

        def cost(levels: str, tries: str, form: int, seconds: int = 7) -> dict:
            got = {"load": "not read"}  # frame times count only beside how busy the PC was in the same seconds
            load = threading.Thread(target=lambda: got.update({"load": fp.powershell(fp.LOAD % seconds)}))
            load.start()
            try:
                got["cost"] = json.loads(plain(take.luau(COST % (levels, tries, form))))
            finally:
                load.join()
            return got

        def do(name: str, order: dict) -> dict:
            nonlocal round_
            said = {}
            if order.get("code"):
                round_ += 1
                code(round_)
            if order.get("form") == 2:
                attr(take, "LakePose", "")
                attr(take, "LakeWarn", "")
                attr(take, "LakeStage", "turn", "Server")
                take.wait_open(FORM2, 60)
                time.sleep(7)
                attr(take, "LakeStage", "hold", "Server")
            if "look" in order:
                n, form = order["look"], order["in"]
                attr(take, "AsuraLakeLook", n > 0, "Server")  # the six lanterns are the server's: today has none
                shoot(take, result, form, n, order["outline"], order["hall"])
                take.luau('workspace:SetAttribute("LakePose", "") workspace:SetAttribute("LakeWarn", "") workspace:SetAttribute("LakeCam", "fight") return 1')
                keep(take, result)
            if "pair" in order:
                pick = ORDERS / f"pick{order['in']}"
                n = int(pick.read_text()) if pick.exists() else order["pair"]
                attr(take, "LakeCam", "round")
                runs = [cost('"Level21", "Level10", "Level03"', str(k), order["in"], 16) for k in (0, n, n, 0)]
                attr(take, "LakeCam", "fight")
                said = {"pair": n, "runs": runs, "counts": counts(runs)}
            if order.get("luau"):
                said["luau"] = plain(take.luau(order["luau"]))
            for i, shot in enumerate(order.get("shots", [])):
                n = shot.get("try", 1)
                take.luau(f'''workspace:SetAttribute("AsuraLakeTry", {max(n, 1)}) workspace:SetAttribute("AsuraLakeLook", {str(n > 0).lower()})
workspace:SetAttribute("LakeWarn", "{shot.get("warn", "")}") workspace:SetAttribute("LakeCam", "{shot.get("cam", "fight")}") return 1''')
                for key, value in shot.get("attrs", {}).items():
                    attr(take, key, value)
                time.sleep(shot.get("wait", 6))
                said.setdefault("shots", []).append(take.still(f"{name}_{shot.get('name', i)}").name)
            if order.get("shots"):
                said["state"] = plain(take.luau(READ)) + " | " + plain(take.luau(SIX))
            if order.get("cost"):
                said.update(cost(BOTH, "0, 1, 6", order["cost"], 25))
            said["wrong"] = plain(take.luau('''local out = {}
for _, m in game:GetService("LogService"):GetLogHistory() do
	if string.find(m.message, "Step listener failed", 1, true) or m.messageType == Enum.MessageType.MessageError and string.find(m.message, "Lake", 1, true) then table.insert(out, m.message) end
end
return table.concat(out, " // ", math.max(#out - 3, 1))'''))
            return said

        take.note("BENCH READY, orders in", ORDERS)
        (ORDERS / "ready").write_text(str(take.out), encoding="utf-8")
        try:
            while time.time() - began < LIMIT and time.time() - last < IDLE:
                if may_leave(plan) and bosses_wait():
                    take.note("PLACE GIVEN FREE", "a film of Bosses stands ready")
                    break
                waiting = sorted(p for p in ORDERS.glob("*.json") if not p.name.endswith(".done.json"))
                order = None if waiting else following(plan, time.time() - began)
                if order:
                    at = ORDERS / f"plan_{order.get('in', '')}_{order.get('look', 'pair' if 'pair' in order else 'turn')}.json"
                elif not waiting:
                    if planned and time.time() - last > AFTER:
                        break
                    time.sleep(1)
                    continue
                else:
                    at = waiting[0]
                    order = json.loads(at.read_text(encoding="utf-8"))
                try:
                    said = do(at.stem, order)
                except (Exception, SystemExit) as why:  # a wrong order costs that order, not the Play
                    said = {"failed": repr(why)}
                at.unlink(missing_ok=True)
                (ORDERS / f"{at.stem}.done.json").write_text(json.dumps(said), encoding="utf-8")
                take.note(at.stem, json.dumps(said)[:400])
                with (take.out / "bench.jsonl").open("a", encoding="utf-8") as log:
                    log.write(json.dumps({"at": at.stem, "second": round(time.time() - began), "order": order, "said": said}) + "\n")
                last = time.time()
                if order.get("end"):
                    break
        finally:
            (ORDERS / "ready").unlink(missing_ok=True)
    return 0


def order(text: str) -> int:
    json.loads(text)
    if not (ORDERS / "ready").exists():
        print("no bench is running")
        return 1
    name = time.strftime("%H%M%S")
    part = ORDERS / f"{name}.part"
    part.write_text(text, encoding="utf-8")
    part.rename(ORDERS / f"{name}.json")
    done = ORDERS / f"{name}.done.json"
    end = time.time() + 280
    while time.time() < end and (ORDERS / "ready").exists() and not done.exists():
        time.sleep(1)
    print(name, done.read_text(encoding="utf-8") if done.exists() else "NO ANSWER")
    return 0 if done.exists() else 1


if __name__ == "__main__":
    if sys.argv[1:2] == ["--selftest"]:
        sys.exit(selftest())
    sys.exit(order(sys.argv[2]) if sys.argv[1:2] == ["order"] else bench(sys.argv[1:2] in (["plan"], ["looks"])))

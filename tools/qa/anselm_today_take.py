"""MEASURE, no film: how Anselm moves today, all his blows on, on the real lake (Combat, 26 Dec 2026).
    PYTHONUTF8=1 python tools/qa/anselm_today_take.py OUT [way:seconds:form ...]     # through tools/job_queue.py only, kind film
One Play of the open Development place. A player who stands still and parries all, then one who walks up and strikes, in both his forms; AnselmToday.server.luau
writes down where both stand and look, twenty times a second, and each of his blows. OUT/today.txt holds the rows. Nothing is saved or uploaded."""
import json, sys, time
from pathlib import Path
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import re
from film_preflight import Refused, Take

PARTS = sys.argv[2:] or ("Stands:50:1", "Fights:50:1", "Stands:30:2", "Fights:30:2")  # two alike must not follow each other
text = (HERE / "anselm_take.py").read_text(encoding="utf-8")  # the way to the lake, as every film of him goes it
LAKE, RELIC, WADE = (re.search(rf"^{n} = ('''|')(.*?)\1", text, re.S | re.M).group(2) for n in ("LAKE", "RELIC", "WADE"))
SWITCHES = """local out = { "place version " .. game.PlaceVersion }
for name, value in workspace:GetAttributes() do if value == true then table.insert(out, name) end end
table.sort(out); return table.concat(out, ", ")"""
ROWS = """local out = {} for i = %d, %d do local v = game:GetService("ServerStorage").AnselmToday:FindFirstChild(tostring(i)); if v then table.insert(out, v.Value) end end
return table.concat(out, "\\n")"""
plain = lambda s: s.strip().strip('"').replace("\\n", "\n")

with Take(sys.argv[1]) as take:
    take.out.mkdir(parents=True, exist_ok=True)
    take.inject(HERE / "AnselmToday.server.luau")
    take.wait_open('return workspace:GetAttribute("TodaySaid") == "ready"', 60)
    for _ in range(6):
        take.note("relic", take.luau(RELIC, "Server"))
        time.sleep(4)
        take.focus()
        take.tool("user_keyboard_input", datamodel_type="Client", actions=[{"action": "keyDown", "key_code": "Z"},
            {"action": "wait", "wait_time_ms": 2500}, {"action": "keyUp", "key_code": "Z"}])
        time.sleep(1)
        if "Dormant" not in take.luau(LAKE, "Server"):
            break
    else:
        raise Refused("the relic was never taken, so the lake never stilled")
    take.note("wade", take.luau(WADE, "Server"))
    take.wait_open('return tostring(workspace:GetAttribute("AsuraShenLake") == "Fight")', 60)
    time.sleep(12)  # his entrance and the camera's return
    take.focus()
    take.tool("user_keyboard_input", datamodel_type="Client", actions=[{"action": "keyPress", "key_code": "X"}])  # lock on: the player keeps facing him
    on = take.luau(SWITCHES, "Server")
    take.note("switches on", on)
    got, done = ["I|" + on.strip('"')], 0
    for part in PARTS:
        take.focus()  # a window behind another one runs at a few pictures a second
        take.luau(f'workspace:SetAttribute("TodayGo", "{part}") return "ok"', "Server")
        take.wait_open(f'return tostring(string.sub(tostring(workspace:GetAttribute("TodaySaid")), 1, {len(part) + 1}) == "{part} ")', int(part.split(":")[1]) + 60)
        said = take.luau('return tostring(workspace:GetAttribute("TodaySaid"))', "Server").strip().strip('"')
        take.note(part, said)
        if not said.endswith(" over"):
            raise Refused(f"part {part}: {said}")
        rows = int(float(take.luau('return tostring(workspace:GetAttribute("TodayRows"))', "Server").strip('"')))
        for i in range(done + 1, rows + 1, 4):
            got.append(plain(take.luau(ROWS % (i, min(i + 3, rows)), "Server")))
        done = rows
        (take.out / "today.txt").write_text("\n".join(got) + "\n", encoding="utf-8")
    lines = "\n".join(got).split("\n")
    take.note("rows", json.dumps({k: sum(l.startswith(k + "|") for l in lines) for k in "PBE"}))
    if sum(l.startswith("END|") for l in lines) < len(PARTS):
        raise Refused("not every part ran to its end")
print("OUT", take.out)

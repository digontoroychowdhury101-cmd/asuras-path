"""Does /monk work the way a person uses it: Play, Begin Journey, "/" and the words typed into the chat? (Combat, 24 Dec 2026)
    python tools/qa/monk_typed_check.py      through the job queue only, about 5 minutes; nothing is saved
The Monk films set the workspace attribute AsuraFoeTrial instead, so they never proved the typing."""
import os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from film_preflight import Take

if "ASURA_TICKET" not in os.environ:
    raise SystemExit("through the job queue only: tools/job_queue.py add --kind film ...")

HERE = """local names = {}
for _, m in workspace.AsurasPath.Entities:GetChildren() do if m.Name == "Monk" or m.Name == "New Monk" or m.Name == "Old Monk" then table.insert(names, m.Name) end end
table.sort(names)
return table.concat(names, ", ")"""

# A second or two after the command: he stands off, nobody is hurt, the flask is full.
EARLY = """local C = require(game:GetService("ServerScriptService"):FindFirstChild("CharacterService", true))
local player = game:GetService("Players"):GetPlayers()[1]
local me = C.GetEntity(C.GetEntityByModel(player.Character))
for _, e in C.Entities() do
	if e.Model.Name == "Monk" or e.Model.Name == "New Monk" or e.Model.Name == "Old Monk" then
		local gap, f = (e.Root.Position - me.Root.Position).Magnitude, me.Fighter
		return string.format("%s %.0f studs away, health %.0f of %.0f, flask %s", if gap > 10 and f.ActiveHP >= f.MaxHP - 0.5 then "ready," else "NOT ready,", gap, f.ActiveHP, f.MaxHP, tostring(player:GetAttribute("AsuraElixirs")))
	end
end
return "nobody" """

ALONE = """local C = require(game:GetService("ServerScriptService"):FindFirstChild("CharacterService", true))
for id, e in table.clone(C.Entities()) do if e.Kind == "Enemy" and not string.find(e.Model.Name, "Monk", 1, true) then C.DespawnEnemy(id) end end
return "alone" """

with Take() as take:
    failed = []
    # Until the old Monk is gone from the place, /monk alone takes turns between the two; after that there is one name.
    for typed, wanted in (("/monk", 1), ("/monk two", 2), ("/monk", 1)):
        take.luau(ALONE, "Server")  # the glade's training phantom strikes too, and would be counted as his
        take.focus()
        take.tool("user_keyboard_input", datamodel_type="Client", actions=[
            {"action": "keyPress", "key_code": "Slash"}, {"action": "wait", "wait_time_ms": 700},
            {"action": "textInput", "text_inputs": typed}, {"action": "wait", "wait_time_ms": 300}, {"action": "keyPress", "key_code": "Return"}])
        time.sleep(1)
        early = take.luau(EARLY, "Server")
        time.sleep(3)
        got = take.luau(HERE, "Server")
        take.note(typed, f"standing: {got or 'nobody'}; at the start: {early}")
        take.still("typed_" + typed.replace("/", "").replace(" ", "_"))
        if "ready" not in early:
            failed.append(f"{typed} did not start fair: {early}")
        if len(got.split(", ")) != wanted or not got:
            failed.append(f"{typed} gave {got or 'nobody'}, not {wanted}")
    take.note("who may use it", take.luau('return "Studio: " .. tostring(game:GetService("RunService"):IsStudio())', "Server"))
    if failed:
        raise SystemExit("; ".join(failed))
print("TYPED /monk WORKS")

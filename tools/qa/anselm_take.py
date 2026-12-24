"""Films of Anselm's fight on the stilled lake, from the player's own camera (Bosses in play, 23 Dec 2026).
    PYTHONUTF8=1 python3 tools/qa/anselm_take.py [--lifts 0,1,1.5,2,2.5] [--film 0,2]
Run only through the job queue (work/orch_v/queue/README.md). Nothing is saved: everything here is made in Play.
--lifts: raises the lake's invisible floor by each amount in studs and takes a still with a ruler beside the player, to see how high
the water is really drawn over the feet. --film: one 28 s film of the fight at each of these lifts, the pilot answering him.
--side: a low side view of the fighters and the ruler, a still and a 12 s film. The dark water and the step rings are in the game since
version 828, so LakeLook.client.luau is only the side camera now.
--red-word: 28 s with the switch AsuraRedWord on, then 28 s without it: the red word today beside the new rule. New first, because the game counts
the lessons of both; read each film's sound with tools/qa/sting_level.py.
take.json, beside the pictures, holds what landed and where both fighters' feet were."""
import argparse, json, os, sys, time
from pathlib import Path
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from film_preflight import Refused, Take

floats = lambda s: [float(x) for x in s.split(",") if x]
args = argparse.ArgumentParser()
args.add_argument("--lifts", type=floats, default=[])
args.add_argument("--film", type=floats, default=[0.0])
args.add_argument("--side", action="store_true")
args.add_argument("--red-word", action="store_true")
args = args.parse_args()

LAKE = 'return tostring(workspace:GetAttribute("AsuraShenLake"))'
RELIC = '''local pr = workspace:FindFirstChild("TakeShenRelic", true)
local pl = game:GetService("Players"):GetPlayers()[1]
if not pr then
	local r = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld).shenLake().Relic
	pcall(pl.RequestStreamAroundAsync, pl, Vector3.new(r.X, r.Y, r.Z), 8)
	return "no prompt"
end
local at = pr.Parent.Position + Vector3.yAxis
pcall(pl.RequestStreamAroundAsync, pl, at, 8)
pl.Character:PivotTo(CFrame.new(at + pr.Parent.CFrame.LookVector * 4, at)); return "at relic"'''
WADE = '''local g = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld).shenLake().Gate.Inside
local pl = game:GetService("Players"):GetPlayers()[1]
pcall(pl.RequestStreamAroundAsync, pl, Vector3.new(g.X, g.Y, g.Z), 8)
pl.Character:PivotTo(CFrame.new(g.X, g.Y, g.Z)); return "in the arena"'''
LIFT = '''local still = workspace:FindFirstChild("GrandmasterShenStillwater", true)
local top = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld).shenLake().StillTop
still.Position = Vector3.new(still.Position.X, top + %s - still.Size.Y / 2, still.Position.Z)
return "floor top " .. (still.Position.Y + still.Size.Y / 2)'''
FEET = '''local top = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld).shenLake().StillTop
local out = {}
for _, m in { game:GetService("Players"):GetPlayers()[1].Character, (function() for _, m in workspace:GetDescendants() do
	if m:IsA("Model") and m:GetAttribute("AsuraEncounter") == "GrandmasterShen" and m:FindFirstChildOfClass("Humanoid") then return m end end end)() } do
	local h = m:FindFirstChildOfClass("Humanoid"); local r = h.RootPart
	table.insert(out, string.format("%s feet %.2f over StillTop, %s on %s", m.Name, r.Position.Y - h.HipHeight - r.Size.Y / 2 - top, h:GetState().Name, h.FloorMaterial.Name))
end
return table.concat(out, "; ")'''


def attr(name, value):
    take.luau(f'workspace:SetAttribute("{name}", {json.dumps(value)}) return "ok"', "Server")


def fighting():
    """Refuses a picture without its subject: the lake still in its Fight state with Anselm up."""
    state = take.luau(LAKE, "Server")
    if "Fight" not in state:
        raise Refused(f"the fight is over ({state}): nothing to film")


with Take() as take:
    log = {}
    def keep(name, row):
        log[name] = row
        take.note(name, row)
        take.out.mkdir(parents=True, exist_ok=True)
        (take.out / "take.json").write_text(json.dumps(log, indent=1), encoding="utf-8")
    take.inject(HERE / "AnselmPilot.server.luau")
    take.inject(HERE / "LakeLook.client.luau")
    for attempt in range(6):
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
    attr("AnselmPilot", "Stand")
    take.tool("user_keyboard_input", datamodel_type="Client", actions=[{"action": "keyPress", "key_code": "X"}])  # lock on
    attr("AnselmRuler", True)
    for lift in args.lifts:
        row = {"floor": take.luau(LIFT % lift, "Server")}
        time.sleep(3)
        row["feet"] = take.luau(FEET, "Server")
        row["still"] = str(take.still(f"lift_{lift}"))
        keep(f"lift {lift}", row)
    attr("AnselmRuler", False)
    for lift in args.film:
        row = {"floor": take.luau(LIFT % lift, "Server")}
        if args.side:
            attr("LakeLookCam", True)
            attr("AnselmRuler", True)
            time.sleep(2)
            fighting()
            row["side"] = str(take.still(f"side_{lift}"))
            attr("AnselmRuler", False)
            attr("AnselmPilot", "Fight")
            time.sleep(1)
            row["side_video"] = str(take.film("side", 12))
            attr("LakeLookCam", False)
        fighting()
        attr("AnselmPilot", "Fight")
        time.sleep(2)
        row["video"] = str(take.film(f"fight_lift_{lift}", 28))
        row["tally"], row["feet"] = take.luau('return tostring(workspace:GetAttribute("AnselmTally"))', "Server"), take.luau(FEET, "Server")
        keep(f"film {lift}", row)
        fighting()  # still up: a film that ends on the shrine shows no fight
        attr("AnselmPilot", "Stand")
    for name, on in (("word_new", True), ("word_today", False)) if args.red_word else ():
        attr("AsuraRedWord", on)
        fighting()
        attr("AnselmPilot", "Fight")
        keep(name, {"video": str(take.film(name, 28))})
        fighting()
        attr("AnselmPilot", "Stand")
        time.sleep(3)

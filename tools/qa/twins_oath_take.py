"""Films the Twins' oath: today's glowing ball, then the fallen brother's light crossing to the other, both ways round.
    PYTHONUTF8=1 python3 tools/qa/twins_oath_take.py        # through tools/job_queue.py only, kind film
The modules of THIS checkout go into Play only, so nothing unlanded touches Edit. take.json, beside the films, holds what happened."""
import json, sys, time
from pathlib import Path
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from film_preflight import NAMED, Refused, Take

CONTROLLERS = HERE.parents[1] / "src/client/Controllers"
MODULES = {"TwinOath": "TwinOath", "TwinsPresentation": "TwinsPresentationNew", "EncounterHandoffController": "EncounterHandoffControllerNew",
           "EnemyDissolve": "EnemyDissolveNew"}
PUT = """local folder = game:GetService("Players").LocalPlayer.PlayerScripts:FindFirstChild("Controllers", true)
if folder:FindFirstChild("%s") then return "already there: %s" end
local m = Instance.new("ModuleScript"); m.Name = "%s"; m.Source = [==[
%s]==]; m.Parent = folder
return "put " .. m.Name"""
BOTH = """local n = 0
for _, m in workspace:GetDescendants() do
	if m:IsA("Model") and m:GetAttribute("AsuraEncounter") == "TwinSentinels" and m:FindFirstChildOfClass("Humanoid") then
		local _, on = workspace.CurrentCamera:WorldToViewportPoint(m:GetPivot().Position)
		if on then n += 1 end
	end
end
return tostring(n >= 2)"""
TAKES = [("old_voss_falls", False, "GeneralZhao"), ("new_voss_falls", True, "GeneralZhao"), ("new_bulwark_falls", True, "IronBull")]


def attr(take, name, value, side="Server"):
    take.luau(f'workspace:SetAttribute("{name}", {json.dumps(value)}) return "ok"', side)


with Take() as take:
    log = {}
    for name, there in MODULES.items():
        got = take.luau(PUT % (there, there, there, (CONTROLLERS / f"{name}.luau").read_text(encoding="utf-8")))
        take.note("module", got)
        if not (got.startswith("put ") or there == "TwinOath" and got.startswith("already")):
            raise Refused(f"{name} would not go into Play: {got[:300]}")
    take.inject(HERE / "TwinsOathLook.client.luau")
    take.wait_open('return tostring(workspace:GetAttribute("OathLook") == "old")', 20, "Client")
    take.inject(HERE / "TwinsOathPilot.server.luau")
    time.sleep(2)
    for name, new, falls in TAKES:
        attr(take, "OathNew", new, "Client")
        attr(take, "OathBody", new)  # the fallen one stays where he fell, as BossDuo and CharacterService do once landed
        attr(take, "OathGo", "start")
        try:
            take.wait_open('return tostring(string.find(tostring(workspace:GetAttribute("OathState")), "open %-?%d") ~= nil)', 40)  # a boss's id is negative
        except Refused:
            take.note("stage", take.luau('return tostring(workspace:GetAttribute("OathState"))', "Server"))
            raise
        time.sleep(25 if name == TAKES[0][0] else 9)  # the court streams in once; then his entrance and the camera's return
        take.focus()
        take.tool("user_keyboard_input", datamodel_type="Client", actions=[{"action": "keyPress", "key_code": "X"}])  # lock on
        take.wait_open(BOTH, 25, "Client")  # the subject is in the picture
        take.textures(NAMED % ("TwinSentinels", "TwinSentinels"))
        attr(take, "OathGo", falls)  # he falls 8 s from now, about 3 s into the film
        video = str(take.film(name, 22))
        log[name] = {"video": video, "state": take.luau('return tostring(workspace:GetAttribute("OathState"))', "Server"),
                     "look": take.luau('return tostring(workspace:GetAttribute("OathLook"))'),
                     "frame ms": take.luau('return tostring(workspace:GetAttribute("OathFrame"))')}
        take.note(name, log[name])
        (take.out / "take.json").write_text(json.dumps(log, indent=1), encoding="utf-8")
        if not log[name]["state"].startswith(f"fell {falls} KO"):
            raise Refused(f"{falls} did not fall: {log[name]['state']}")
        attr(take, "OathGo", "end")
        time.sleep(4)
    print("OUT", take.out)

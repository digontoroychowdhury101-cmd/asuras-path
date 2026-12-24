"""Films the Twins' oath in the saved game as it is: Voss falls, the Bulwark falls, and Voss falls close beside the court's wall.
    PYTHONUTF8=1 python3 tools/qa/twins_oath_take.py        # through tools/job_queue.py only, kind film
take.json, beside the films, holds what happened and the longest frame of each."""
import json, sys, time
from pathlib import Path
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from film_preflight import NAMED, Refused, Take

BOTH = """local n = 0
for _, m in workspace:GetDescendants() do
	if m:IsA("Model") and m:GetAttribute("AsuraEncounter") == "TwinSentinels" and m:FindFirstChildOfClass("Humanoid") then
		local _, on = workspace.CurrentCamera:WorldToViewportPoint(m:GetPivot().Position)
		if on then n += 1 end
	end
end
return tostring(n >= 2)"""
TAKES = [("voss_falls", "start", "GeneralZhao"), ("bulwark_falls", "start", "IronBull"), ("voss_falls_by_the_wall", "wall", "GeneralZhao")]


def attr(take, name, value, side="Server"):
    take.luau(f'workspace:SetAttribute("{name}", {"nil" if value is None else json.dumps(value)}) return "ok"', side)


with Take() as take:
    log = {}
    take.inject(HERE / "TwinsOathLook.client.luau")
    take.inject(HERE / "TwinsOathPilot.server.luau")
    time.sleep(2)
    for name, stand, falls in TAKES:
        attr(take, "OathGo", stand)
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
        attr(take, "OathFrame", None, "Client")
        video = str(take.film(name, 22))
        log[name] = {"video": video, "state": take.luau('return tostring(workspace:GetAttribute("OathState"))', "Server"),
                     "frame ms": take.luau('return tostring(workspace:GetAttribute("OathFrame"))')}
        take.note(name, log[name])
        (take.out / "take.json").write_text(json.dumps(log, indent=1), encoding="utf-8")
        if not log[name]["state"].startswith(f"fell {falls} KO"):
            raise Refused(f"{falls} did not fall: {log[name]['state']}")
        attr(take, "OathGo", "end")
        time.sleep(4)
    print("OUT", take.out)

#!/usr/bin/env python3
"""Anselm's lake: today's light and six settings of the new one on the same picture, both forms, in one Play of ten minutes at most.
A film ticket, stills only; nothing is saved and nothing uploaded.

    python tools/qa/lake_six_take.py

Each look: he stands; then he is stopped in the middle of a blow, with the floor warnings drawn; the temple from the ring. Names:
form1_3_blow.png is setting 3, 0 is today. In the second form, where the lake is red, gold warnings too. The lake from the edge of the
temple's upper hall before the fight, and for today and setting 1. The frame times come first in each form: today, the plainest and the
thickest setting, at the best and the lowest graphics level. marks.json says what lies where on each blow picture; lake_faults.py reads it.

It needs the six evened views of the cave: tools/qa/lake_faces.py TAKE work/lake/faces. They are lent to the Studio on this PC only."""
import json
import sys
import threading
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import film_preflight as fp  # noqa: E402
from enemy_cost_take import plain  # noqa: E402
from PIL import Image  # noqa: E402
from lake_light_take import COPIES, FORM2, LAKE, READ, RELIC, SIDES, SRC, WADE, LakeTake, attr, lend, put  # noqa: E402

FACES = HERE.parents[1] / "work/lake/faces"
LIMIT = 600  # seconds from the standing ground on; what does not fit is left out and said
TITLES = ["today", "pale bank", "strong edge", "cold moon", "lantern and moon", "deepest", "thick air"]
LOOK = '''workspace:SetAttribute("AsuraLakeTry", %d)
workspace:SetAttribute("AsuraLakeLook", %s)
workspace:SetAttribute("LakePose", "") workspace:SetAttribute("LakeWarn", "") workspace:SetAttribute("LakeCam", "fight")
task.wait(%s) return 1'''
CAM = '''workspace:SetAttribute("LakeWarn", "") workspace:SetAttribute("LakeCam", "%s") task.wait(%s) return 1'''
HIDE = '''workspace:SetAttribute("LakeHide", %s) task.wait(0.4) return 1'''
OUTLINE = (0, 2, 5)  # the pose is the same in every look: three lights, and no part of his edge drowns in all of them
WARN = '''workspace:SetAttribute("LakeWarn", "%s") task.wait(0.6) return 1'''
STORM = '''local e = workspace.ShenLakeStorm.Gather.Column.Column
e.Enabled = %s
if not e.Enabled then e:Clear() end
task.wait(1) return 1'''
BLOW = '''workspace:SetAttribute("LakePosed", "") workspace:SetAttribute("LakePose", "blow") workspace:SetAttribute("LakeWarn", "red")
local over = os.clock() + 5
while workspace:GetAttribute("LakePosed") == "" and os.clock() < over do task.wait() end
task.wait(0.6)
workspace:SetAttribute("LakeMarks", "") workspace:SetAttribute("LakeMark", os.clock())
while workspace:GetAttribute("LakeMarks") == "" and os.clock() < over + 5 do task.wait() end
return workspace:GetAttribute("LakePosed") .. "|" .. workspace:GetAttribute("LakeMarks")'''
SIX = '''local n, seen = 0, 0
for _, p in workspace:GetChildren() do if p.Name == "BrotherWhole" then n += 1; if p.LocalTransparencyModifier < 1 then seen += 1 end end end
return "brothers " .. n .. ", drawn " .. seen'''
# "Today" (try 0) still has the six lanterns in the water here: they are the server's. Its true cost is a little lower.
# One call for all looks and levels, or the calls themselves would take longer than the frames they read.
BOTH = '"Level21", "Level03"'
COST = '''local r, Stats, RS, out = settings().Rendering, game:GetService("Stats"), game:GetService("RunService"), {}
local was = { r.QualityLevel, r.EditQualityLevel }
local ok, why = pcall(function()
	for _, level in { %s } do
		r.QualityLevel, r.EditQualityLevel = Enum.QualityLevel[level], Enum.QualityLevel[level]
		task.wait(2)
		for _, try in { %s } do
			workspace:SetAttribute("AsuraLakeTry", math.max(try, 1)) workspace:SetAttribute("AsuraLakeLook", try > 0)
			task.wait(1)
			local cpu, gpu, ms, t0 = {}, {}, {}, os.clock()
			while os.clock() - t0 < 2.2 do
				table.insert(ms, RS.RenderStepped:Wait() * 1000)
				table.insert(cpu, Stats.RenderCPUFrameTime * 1000) table.insert(gpu, Stats.RenderGPUFrameTime * 1000)
			end
			for _, list in { cpu, gpu, ms } do table.sort(list) end
			local at = math.ceil(#ms * 0.95)
			out[level .. "_f%d_" .. try] = { cpu = cpu[at], gpu = gpu[at], ms = ms[math.ceil(#ms / 2)], frames = #ms }
		end
	end
end)
r.QualityLevel, r.EditQualityLevel = was[1], was[2]
if not ok then out.error = tostring(why) end
return game:GetService("HttpService"):JSONEncode(out)'''


def stand(take, change=lambda name, source: source) -> None:
    """The unsaved look goes into the running game, the relic is taken, the lake lies still. `change`: what else goes into a copy."""
    faces = {side: Image.open(FACES / f"{side}.png").convert("RGB") for side in SIDES}
    for side, where, name, path in COPIES:
        source = change(name, (SRC / path).read_text(encoding="utf-8"))
        put(take, side, where, name, source.replace("Shared.Shared.EnvironmentProfiles)", "Shared.Shared.QA_LakeProfiles)"))
    folder = time.strftime("even%m%d%H%M")
    lend(folder, faces)
    for script in ("LakeTrial.server.luau", "LakeTrial.client.luau", "LakeSix.server.luau", "LakeSix.client.luau"):
        take.inject(HERE / script)
    take.wait_open('return tostring(workspace:GetAttribute("QA_LakeClient") == true and workspace:GetAttribute("LakeSixReady") == true)', 30, "Client")
    attr(take, "QA_Faces", folder)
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
        raise fp.Refused("the relic was never taken, so the lake never stilled")
    # He is seen rising from up here: the player still stands at the altar.
    take.wait_open('return tostring(workspace:GetAttribute("AsuraShenLake") == "Stilled")', 60)


def keep(take, result: dict) -> None:
    take.out.mkdir(parents=True, exist_ok=True)
    (take.out / "marks.json").write_text(json.dumps(result), encoding="utf-8")


def view(take, cam: str, name: str, wait: float = 0.5) -> None:
    take.luau(CAM % (cam, wait))
    take.still(name)


def shoot(take, result: dict, form: int, n: int, outline: bool, hall: bool) -> None:
    """One look, 0 is today: he stands, his blow with the warnings, without him, gold warnings in the second form, temple, hall."""
    name = f"form{form}_{n}"
    take.luau(LOOK % (max(n, 1), "true" if n else "false", 12.5 if form == 2 and n else 3.4))  # every change of look begins the first clouds anew, 8 s long: in a fight they come once
    take.still(name + "_stand")
    posed, _, marks = plain(take.luau(BLOW)).partition("|")
    take.still(name + "_blow")
    result["posed"][name], result["marks"][name] = posed, json.loads(marks)
    if outline:
        take.luau(HIDE % "true")
        take.still(name + "_without")
        take.luau(HIDE % "false")
    take.note(name, f"{posed}; box {result['marks'][name]['box']}, {len(result['marks'][name]['blade'])} points of his blade")
    if form == 2 and n:
        take.luau(WARN % "gold")
        take.still(f"{name}_gold")
    view(take, "near", name + "_near")
    view(take, "temple", name + "_temple")
    if hall:
        view(take, "hall", name + "_hall")
    result["state"][name] = plain(take.luau(READ)) + " | " + plain(take.luau(SIX))
    keep(take, result)


def main() -> int:
    result = {"titles": TITLES, "marks": {}, "posed": {}, "state": {}}
    with LakeTake() as take:
        began = time.time()
        spent = lambda: round(time.time() - began)

        def save() -> None:
            keep(take, result)

        def look(form: int, n: int) -> None:
            shoot(take, result, form, n, n in OUTLINE, n <= 1)
            take.note("second", spent())

        def cost(form: int) -> None:
            try:
                load = threading.Thread(target=lambda: result.setdefault("load", {}).update({form: fp.powershell(fp.LOAD % 25)}))
                load.start()  # frame times count only beside how busy the PC was in the same seconds
                result.setdefault("cost", {}).update(json.loads(plain(take.luau(COST % (BOTH, "0, 1, 6", form)))))
                load.join()
                take.note("processor % and GB free meanwhile", result["load"])
                take.note(f"frame times, form {form}, second {spent()}", result["cost"])
            except (Exception, SystemExit) as why:  # the pictures still stand without them
                take.note("NO FRAME TIMES", why)
            save()

        def looks(form: int, until: int) -> None:
            for n in (1, 2, 3, 6, 4, 5):
                if spent() > until:
                    take.note("LEFT OUT, no time", f"form {form} setting {n}, second {spent()}")
                else:
                    look(form, n)

        stand(take)
        attr(take, "LakeFindHall", 1)
        time.sleep(1.5)
        result["hall"] = plain(take.luau('return workspace:GetAttribute("LakeHall") or "nothing"'))
        take.note("the lake from the hall", result["hall"])
        view(take, "hall", "walk_0_hall", 1)
        attr(take, "AsuraLakeLook", True, "Server")
        time.sleep(4)
        take.still("walk_1_hall")
        result["state"]["walk_1"] = plain(take.luau(READ))
        try:
            take.luau(STORM % "false")
            take.still("walk_1_hall_nostorm")
            take.luau(STORM % "true")
        except (Exception, SystemExit) as why:
            take.note("NO PICTURE WITHOUT THE STORM", why)
        attr(take, "AsuraLakeLook", False, "Server")
        attr(take, "LakeCam", "")
        take.note("second", spent())

        take.luau(WADE, "Server")
        take.wait_open('return tostring(workspace:GetAttribute("AsuraShenLake") == "Fight")', 60)
        time.sleep(12)  # his entrance
        attr(take, "LakeStage", "hold", "Server")
        attr(take, "LakeCam", "fight")
        time.sleep(1)
        take.in_frame("GrandmasterShen")
        look(1, 0)
        attr(take, "AsuraLakeLook", True, "Server")  # the six lanterns themselves; the light is switched on the player's side
        take.luau(CAM % ("fight", 0.1))
        cost(1)
        looks(1, 300)
        attr(take, "LakePose", "")
        attr(take, "AsuraLakeLook", False, "Server")
        attr(take, "LakeCam", "fight")
        attr(take, "LakeStage", "turn", "Server")
        take.wait_open(FORM2, 60)
        time.sleep(7)
        attr(take, "LakeStage", "hold", "Server")
        time.sleep(1)
        look(2, 0)
        attr(take, "AsuraLakeLook", True, "Server")
        take.luau(CAM % ("fight", 0.1))
        cost(2)
        looks(2, LIMIT - 30)
        save()
        take.note("seconds of this Play after the ground stood", spent())
    return 0


if __name__ == "__main__":
    sys.exit(main())

"""Films the moments of 24 December's boss batch in the saved game: a broken stance held on the knee, the finisher, a struck guard,
the Bulwark's hammer, Hester running and her spells, and the sky after a boss is laid to rest.
    PYTHONUTF8=1 python3 tools/qa/boss_proof_take.py [--only twins,hester,skarn,drust,wyrm,word]     # through tools/job_queue.py only, kind film
wyrm (only when named): Skarn's dive, tail and wing, each twice, with every long frame, and the stones that stand out of his court's floor.
word (only when named): the Bulwark's hammer five times with the switch AsuraRedWord on, then twice without it: the red word today beside the new rule.
drust (only when named): his claw and bite on his reserved site, once as they are and once with the switch AsuraTrueBlows on.
Everything is made in Play and nothing is saved. take.json, beside the films, holds what happened; open the pictures before calling it good."""
import argparse, json, sys, time
from pathlib import Path
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from film_preflight import Refused, Take

args = argparse.ArgumentParser()
args.add_argument("--only", default="twins,hester,skarn")
parts = args.parse_args().only.split(",")

STONES = '''local Overworld = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld)
local court = Overworld.Courts.AzureWyrm
local c = court.Arena.Center
local out = {}
local only = RaycastParams.new()
only.FilterType, only.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { workspace.Terrain }
for _, p in workspace:GetPartBoundsInBox(CFrame.new(c.X, court.Floor, c.Z), Vector3.new(440, 16, 440)) do
	if p:IsA("Terrain") or p.Transparency > 0.9 or p:FindFirstAncestorWhichIsA("Humanoid") or (p:FindFirstAncestorOfClass("Model") and p:FindFirstAncestorOfClass("Model"):FindFirstChildOfClass("Humanoid")) then continue end
	local ground = workspace:Raycast(Vector3.new(p.Position.X, court.Floor + 60, p.Position.Z), Vector3.new(0, -120, 0), only)
	table.insert(out, string.format("%s at %.0f, %.1f, %.0f size %.0f %.0f %.0f %s ground %.1f", p:GetFullName(), p.Position.X - c.X, p.Position.Y - court.Floor, p.Position.Z - c.Z, p.Size.X, p.Size.Y, p.Size.Z, p.Material.Name, ground and ground.Position.Y - court.Floor or -999))
	if #out >= 120 then break end
end
return table.concat(out, "\\n")'''

with Take() as take:
    log, missed = {}, []

    def attr(name, value, side="Server"):
        take.luau(f'workspace:SetAttribute("{name}", {json.dumps(value)}) return "ok"', side)

    def state():
        return take.luau('return tostring(workspace:GetAttribute("ProofState"))', "Server")

    def go(command, want, seconds=40):
        attr("ProofState", "")
        attr("ProofGo", "none")
        attr("ProofGo", command)
        try:
            take.wait_open(f'return tostring(string.find(tostring(workspace:GetAttribute("ProofState")), "{want}") ~= nil)', seconds)
        except Refused:
            take.note("stage", state())
            raise

    def keep(name, row):
        log[name] = row
        take.note(name, row)
        take.out.mkdir(parents=True, exist_ok=True)
        (take.out / "take.json").write_text(json.dumps(log, indent=1), encoding="utf-8")

    def opened(boss, wait):
        go(f"open:{boss}", "open %-?%d", 130)  # a boss's id is negative; a site without a court is built first
        time.sleep(wait)  # the court streams in, his entrance and the camera's return
        take.focus()
        take.tool("user_keyboard_input", datamodel_type="Client", actions=[{"action": "keyPress", "key_code": "X"}])  # lock on
        time.sleep(1)
        take.in_frame(boss)

    def moment(name, command, seconds, want):
        """Starts the moment about 2 s into the recording, which itself begins some 3 s after this call (film 251, 24 Dec). A scene that
        did not happen is kept and named at the end; it no longer costs the scenes after it."""
        attr("ProofState", "")
        attr("ProofGo", "none")
        take.luau(f'task.delay(5, function() workspace:SetAttribute("ProofGo", {json.dumps(command)}) end) return "ok"', "Server")
        video = str(take.film(name, seconds + 1))
        said = state()
        keep(name, {"video": video, "state": said})
        if want not in said:
            missed.append(f"{name}: {said}")

    take.inject(HERE / "BossProofPilot.server.luau")
    take.inject(HERE / "BossProofCam.client.luau")
    time.sleep(2)
    if "twins" in parts:
        opened("TwinSentinels", 25)
        moment("voss_finish", "finish:GeneralZhao", 12, "finished")
        moment("bulwark_break", "break:IronBull", 10, "StanceBroken")
        moment("bulwark_hammer", "cast:IronBull_ColossalHammer", 9, "cast ColossalHammer")
        moment("bulwark_guard", "guard:IronBull", 9, "guarded IronBull true")
        go("end:TwinSentinels", "cleared")
    if "word" in parts:
        opened("TwinSentinels", 25)
        for name, on, casts in (("word_new", True, 5), ("word_today", False, 2)):  # new first: the game counts the lessons of both
            attr("AsuraRedWord", on)
            for n in range(1, casts + 1):
                moment(f"{name}_{n}", "cast:IronBull_ColossalHammer", 6, "cast ColossalHammer")
        go("end:TwinSentinels", "cleared")
    if "hester" in parts:
        opened("SovereignWu", 25)
        for turn in ("first", "second"):
            for move, seconds in (("SoulSpears", 8), ("StarlessSingularity", 9), ("BloodflameRitual", 7)):
                take.luau('workspace:SetAttribute("ProofFrames", "") return "ok"')
                moment(f"hester_{move}_{turn}", f"cast:SovereignWu_{move}", seconds, f"cast {move}")
                keep(f"hester_{move}_{turn}_frames", take.luau('return tostring(workspace:GetAttribute("ProofFrames"))'))
        keep("hester_spells", {"video": str(take.film("hester_spells", 28))})
        moment("hester_run", "chase:SovereignWu", 10, "chased")
        moment("hester_finish", "finish:SovereignWu", 12, "finished")
        go("end:SovereignWu", "cleared")
    if "wyrm" in parts:
        opened("AzureWyrm", 25)
        keep("stones", take.luau(STONES, "Server"))
        for turn in ("first", "second"):
            for move, seconds in (("Orbit", 27), ("AzureTail", 7), ("WingSweep", 7)):
                take.luau('workspace:SetAttribute("ProofFrames", "") return "ok"')
                moment(f"wyrm_{move}_{turn}", f"cast:AzureWyrm_{move}", seconds, f"cast {move}")
                keep(f"wyrm_{move}_{turn}_frames", take.luau('return tostring(workspace:GetAttribute("ProofFrames"))'))
        go("end:AzureWyrm", "cleared")
    if "drust" in parts:
        opened("VenerableBaize", 30)
        for name, on in (("drust_old", False), ("drust_true", True)):
            attr("AsuraTrueBlows", on)
            moment(name, "blows:VenerableBaize", 18, "RidgeMaw behind")
        attr("AsuraTrueBlows", False)
        go("end:VenerableBaize", "cleared")
    for part, boss in (("hester", "SovereignWu"), ("skarn", "AzureWyrm")):
        if part not in parts:
            continue
        attr("ProofCam", "sky", "Client")
        before = take.luau('return tostring(workspace:GetAttribute("ProofSky"))')
        attr("ProofState", "")
        attr("ProofGo", f"rest:{boss}")
        time.sleep(4)
        video = str(take.film(f"{part}_rest", 20))
        keep(f"{part}_rest", {"video": video, "state": state(), "before": before, "after": take.luau('return tostring(workspace:GetAttribute("ProofSky"))')})
        take.still(f"{part}_rest_after")
        attr("ProofCam", "", "Client")
    print("OUT", take.out)
    if missed:
        raise Refused("; ".join(missed))

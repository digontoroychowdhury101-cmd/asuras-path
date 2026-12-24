"""Films the moments of 24 December's boss batch in the saved game: a broken stance held on the knee, the finisher, a struck guard,
the Bulwark's hammer, Hester running and her spells, and the sky after a boss is laid to rest.
    PYTHONUTF8=1 python3 tools/qa/boss_proof_take.py [--only twins,hester,skarn]     # through tools/job_queue.py only, kind film
Everything is made in Play and nothing is saved. take.json, beside the films, holds what happened; open the pictures before calling it good."""
import argparse, json, sys, time
from pathlib import Path
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from film_preflight import Refused, Take

args = argparse.ArgumentParser()
args.add_argument("--only", default="twins,hester,skarn")
parts = args.parse_args().only.split(",")

with Take() as take:
    log = {}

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
        go(f"open:{boss}", "open %-?%d")  # a boss's id is negative
        time.sleep(wait)  # the court streams in, his entrance and the camera's return
        take.focus()
        take.tool("user_keyboard_input", datamodel_type="Client", actions=[{"action": "keyPress", "key_code": "X"}])  # lock on
        time.sleep(1)
        take.in_frame(boss)

    def moment(name, command, seconds, want):
        """Starts the recording's moment about 2 s in, so what leads to it is seen."""
        attr("ProofState", "")
        attr("ProofGo", "none")
        take.luau(f'task.delay(2, function() workspace:SetAttribute("ProofGo", {json.dumps(command)}) end) return "ok"', "Server")
        video = str(take.film(name, seconds))
        said = state()
        keep(name, {"video": video, "state": said})
        if want not in said:
            raise Refused(f"{name}: {said}")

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
    if "hester" in parts:
        opened("SovereignWu", 25)
        keep("hester_spells", {"video": str(take.film("hester_spells", 28))})
        moment("hester_run", "chase:SovereignWu", 10, "chased")
        moment("hester_finish", "finish:SovereignWu", 12, "finished")
        go("end:SovereignWu", "cleared")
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

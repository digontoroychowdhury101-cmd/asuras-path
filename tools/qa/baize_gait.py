#!/usr/bin/env python3
"""Studio QA launcher: Venerable Baize's paws (slide and sink per plant) at game speed, one client in Play solo.

In memory only, never saved: injects tools/qa/BaizeGait.{server,client}.luau (ServerScriptService.QA_BaizeGait,
StarterPlayerScripts.QA_BaizeGaitClient), the RemoteEvent ReplicatedStorage.BaizeGaitQA, SiteWait.luau
(ServerScriptService.QA_SiteWait) and FootPlants.luau (ReplicatedStorage.QA_FootPlants), runs
StudioTestService:ExecutePlayModeAsync in the open Studio and reads the result the harness returns through EndTest.
Stages, each printed with timestamps: idle 2 s, walk 25 studs, run 40 studs, turn 180 degrees in place, one MeteorPounce.
Studio must have window focus while it runs (an unfocused Play steps at about 5 Hz, and the probe needs 10 fps or more).
Evidence type: seeded Studio diagnostic. Run it from a git-archive snapshot of HEAD, after studio_sync.
To record a run, inject with --hold N: the harness waits up to N seconds after its result before EndTest ends Play, since
a video capture still running when Play ends is lost. Stop the capture, then `release`.

    python tools/qa/baize_gait.py <studio_id> inject [--hold 120] [--walk-speed S] [--run-speed S] [--turn-rate D]
                                                     [--cam-dist 30] [--cam-height 5]
    python tools/qa/baize_gait.py <studio_id> launch
    python tools/qa/baize_gait.py <studio_id> wait OUT.json [--timeout 1500]
    python tools/qa/baize_gait.py <studio_id> release       # a held run: stop the video capture first, then this
    python tools/qa/baize_gait.py <studio_id> remove        # also reports whether StylAnimator is present

--walk-speed / --run-speed (studs/s) and --turn-rate (deg/s) override the clips' planted rates, for a run at the game's
own chase speed (the harness logs it as "game chase speed").
"""
from __future__ import annotations
import argparse
import json
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import studio_mcp  # noqa: E402

QA = ROOT / "tools" / "qa"
RESULT = "BaizeGaitQAResult"
# every ReplicatedStorage attribute the harness reads; inject sets or clears each, remove clears them all
ATTRS = ("BaizeGaitQA_HoldEnd", "BaizeGaitQA_EndNow", "BaizeGaitQA_Stage", "BaizeGaitQA_WalkSpeed", "BaizeGaitQA_RunSpeed",
         "BaizeGaitQA_TurnRate", "BaizeGaitQA_CamDist", "BaizeGaitQA_CamHeight", "BaizeGaitQA_ContactBand")


def long_string(text: str) -> str:
    level = 1
    while f']{"=" * level}]' in text:
        level += 1
    return f'[{"=" * level}[\n{text}]{"=" * level}]'


def lua_value(value: float | None) -> str:
    return "nil" if value is None else repr(float(value))


def inject_code(hold: int = 0, settings: dict[str, float | None] | None = None) -> str:
    def src(name: str) -> str:
        return long_string((QA / name).read_text(encoding="utf-8"))
    values: dict[str, float | None] = {name: None for name in ATTRS}
    values["BaizeGaitQA_HoldEnd"] = hold if hold > 0 else None
    values.update(settings or {})
    attrs = "\n".join(f'RS:SetAttribute("{name}", {lua_value(values[name])})' for name in ATTRS)
    return f'''local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local SPS = game:GetService("StarterPlayer").StarterPlayerScripts
local function put(parent, class, name, source)
	local x = parent:FindFirstChild(name) or Instance.new(class)
	x.Name = name
	if source then x.Source = source end
	x.Parent = parent
end
put(RS, "RemoteEvent", "BaizeGaitQA")
{attrs}
put(RS, "ModuleScript", "QA_FootPlants", {src("FootPlants.luau")})
put(SSS, "ModuleScript", "QA_SiteWait", {src("SiteWait.luau")})
put(SSS, "Script", "QA_BaizeGait", {src("BaizeGait.server.luau")})
put(SPS, "LocalScript", "QA_BaizeGaitClient", {src("BaizeGait.client.luau")})
local others = {{}}
for _, name in {{ "QA_TitanGait" }} do if SSS:FindFirstChild(name) then table.insert(others, name) end end
return "injected" .. (if #others > 0 then "; also present, will run in the same Play: " .. table.concat(others, ", ") else "")'''


LAUNCH = f'''local SS = game:GetService("ServerStorage")
SS:SetAttribute("{RESULT}", nil)
task.spawn(function()
	local ok, res = pcall(function() return game:GetService("StudioTestService"):ExecutePlayModeAsync({{}}) end)
	SS:SetAttribute("{RESULT}", (ok and "OK " or "ERR ") .. tostring(res))
end)
return "launched"'''

REMOVE = f'''local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local SPS = game:GetService("StarterPlayer").StarterPlayerScripts
local n = 0
for _, x in {{ RS:FindFirstChild("BaizeGaitQA"), RS:FindFirstChild("QA_FootPlants"), SSS:FindFirstChild("QA_SiteWait"),
	SSS:FindFirstChild("QA_BaizeGait"), SPS:FindFirstChild("QA_BaizeGaitClient") }} do
	if x then x:Destroy(); n += 1 end
end
for _, name in {{ {", ".join(f'"{name}"' for name in ATTRS)} }} do RS:SetAttribute(name, nil) end
game:GetService("ServerStorage"):SetAttribute("{RESULT}", nil)
return "removed " .. n .. "; StylAnimator present: " .. tostring(game:GetService("ServerStorage"):FindFirstChild("StylAnimator") ~= nil)'''

RELEASE = 'game:GetService("ReplicatedStorage"):SetAttribute("BaizeGaitQA_EndNow", true); return "released"'

PEEK = f'local v = game:GetService("ServerStorage"):GetAttribute("{RESULT}"); return v or "PENDING"'


def run(sid: str, code: str, model: str = "Edit") -> tuple[bool, str]:
    client = studio_mcp.Client()
    try:
        return client.call("execute_luau", {"code": code, "datamodel_type": model, "studio_id": sid})
    finally:
        client.close()


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("studio_id")
    ap.add_argument("op", choices=["inject", "launch", "wait", "remove", "release"])
    ap.add_argument("out", nargs="?")
    ap.add_argument("--timeout", type=float, default=1500)
    ap.add_argument("--hold", type=int, default=0, help="seconds to hold Play open after the result (for a recording)")
    ap.add_argument("--walk-speed", type=float, help="walk stage speed, studs/s (default: WalkForward's planted rate x scale)")
    ap.add_argument("--run-speed", type=float, help="run stage speed, studs/s (default: RunForward's planted rate x scale)")
    ap.add_argument("--turn-rate", type=float, help="turn stage rate, deg/s (default: the turn clips' rate)")
    ap.add_argument("--cam-dist", type=float, help="camera distance beside him, studs (default 30)")
    ap.add_argument("--cam-height", type=float, help="camera height over his root, studs (default 5)")
    a = ap.parse_args()
    if a.op == "wait":
        if not a.out:
            ap.error("wait needs an output path")
        deadline = time.time() + a.timeout
        while time.time() < deadline:
            try:
                ok, out = run(a.studio_id, PEEK)
            except Exception as exc:  # a busy Studio can drop a call; try again
                ok, out = False, str(exc)
            if ok and "PENDING" not in out:
                text = out[out.index("{"):] if "{" in out else out
                Path(a.out).write_text(text, encoding="utf-8")
                try:
                    result = json.loads(text)
                    print("DONE", "failed", result.get("failed"), "passed", result.get("passed"))
                except ValueError:
                    print("DONE (not JSON)", out[:300])
                return 0
            time.sleep(30)
        print("TIMEOUT")
        return 1
    if a.op == "release":  # the Play server's ReplicatedStorage, which the held harness polls
        ok, out = run(a.studio_id, RELEASE, "Server")
        print("OK" if ok else "FAIL", out[:500])
        return 0 if ok else 1
    settings = {"BaizeGaitQA_WalkSpeed": a.walk_speed, "BaizeGaitQA_RunSpeed": a.run_speed, "BaizeGaitQA_TurnRate": a.turn_rate,
                "BaizeGaitQA_CamDist": a.cam_dist, "BaizeGaitQA_CamHeight": a.cam_height}
    code = {"inject": lambda: inject_code(a.hold, settings), "launch": lambda: LAUNCH, "remove": lambda: REMOVE}[a.op]()
    ok, out = run(a.studio_id, code)
    print("OK" if ok else "FAIL", out[:2000])
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())

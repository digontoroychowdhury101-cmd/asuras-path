#!/usr/bin/env python3
"""Studio QA launcher: the Slumbering Titan's foot slip and sink per plant, one client in Play solo.

In memory only, never saved: injects tools/qa/TitanGaitMultiClient.{server,client}.luau in slip mode, with SiteWait.luau
(ServerScriptService.QA_SiteWait) and FootPlants.luau (ReplicatedStorage.QA_FootPlants), runs
StudioTestService:ExecutePlayModeAsync in the open Studio and reads the result the harness returns through EndTest.
Studio must have window focus while it runs (an unfocused Play steps at about 5 Hz, and the probe needs 10 fps or more).
Evidence type: seeded Studio diagnostic. Run it from a git-archive snapshot of HEAD, after studio_sync.
To record a run, inject with --hold N: the harness waits up to N seconds after its result before EndTest ends Play, since
a video capture still running when Play ends is lost. Stop the capture, then `release`.

    python tools/qa/titan_foot_slip.py <studio_id> inject [--mode pace] [--hold 120]   # pace: Studio queue 22c's diagnostic
    python tools/qa/titan_foot_slip.py <studio_id> release       # a held run: stop the video capture first, then this
    python tools/qa/titan_foot_slip.py <studio_id> launch
    python tools/qa/titan_foot_slip.py <studio_id> wait OUT.json [--timeout 1500]
    python tools/qa/titan_foot_slip.py <studio_id> remove        # also reports whether StylAnimator is present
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
RESULT = "TitanGaitQAResult"


def long_string(text: str) -> str:
    level = 1
    while f']{"=" * level}]' in text:
        level += 1
    return f'[{"=" * level}[\n{text}]{"=" * level}]'


def inject_code(mode: str = "slip", hold: int = 0) -> str:
    def src(name: str) -> str:
        return long_string((QA / name).read_text(encoding="utf-8"))
    return f'''local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local SPS = game:GetService("StarterPlayer").StarterPlayerScripts
local function put(parent, class, name, source)
	local x = parent:FindFirstChild(name) or Instance.new(class)
	x.Name = name
	if source then x.Source = source end
	x.Parent = parent
end
put(RS, "RemoteEvent", "TitanGaitQA")
RS:SetAttribute("TitanGaitQA_Players", 1)
RS:SetAttribute("TitanGaitQA_Mode", "{mode}")
RS:SetAttribute("TitanGaitQA_HoldEnd", {hold} > 0 and {hold} or nil)
RS:SetAttribute("TitanGaitQA_EndNow", nil)
put(RS, "ModuleScript", "QA_FootPlants", {src("FootPlants.luau")})
put(SSS, "ModuleScript", "QA_SiteWait", {src("SiteWait.luau")})
put(SSS, "Script", "QA_TitanGait", {src("TitanGaitMultiClient.server.luau")})
put(SPS, "LocalScript", "QA_TitanGaitClient", {src("TitanGaitMultiClient.client.luau")})
return "injected"'''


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
for _, x in {{ RS:FindFirstChild("TitanGaitQA"), RS:FindFirstChild("QA_FootPlants"), SSS:FindFirstChild("QA_SiteWait"),
	SSS:FindFirstChild("QA_TitanGait"), SPS:FindFirstChild("QA_TitanGaitClient") }} do
	if x then x:Destroy(); n += 1 end
end
RS:SetAttribute("TitanGaitQA_Players", nil)
RS:SetAttribute("TitanGaitQA_Mode", nil)
RS:SetAttribute("TitanGaitQA_HoldEnd", nil)
RS:SetAttribute("TitanGaitQA_EndNow", nil)
game:GetService("ServerStorage"):SetAttribute("{RESULT}", nil)
return "removed " .. n .. "; StylAnimator present: " .. tostring(game:GetService("ServerStorage"):FindFirstChild("StylAnimator") ~= nil)'''

RELEASE = 'game:GetService("ReplicatedStorage"):SetAttribute("TitanGaitQA_EndNow", true); return "released"'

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
    ap.add_argument("--mode", choices=["slip", "pace"], default="slip")
    ap.add_argument("--hold", type=int, default=0, help="seconds to hold Play open after the result (for a recording)")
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
    code = {"inject": lambda: inject_code(a.mode, a.hold), "launch": lambda: LAUNCH, "remove": lambda: REMOVE}[a.op]()
    ok, out = run(a.studio_id, code)
    print("OK" if ok else "FAIL", out[:2000])
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())

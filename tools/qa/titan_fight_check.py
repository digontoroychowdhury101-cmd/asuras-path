#!/usr/bin/env python3
"""Studio QA driver: Cairn's fight at scale 5.8 in the Underhall, one client in Play solo (Combat Systems, 10 Dec 2026).

In memory only, never saved: injects tools/qa/TitanFightCheck.{server,client}.luau with SiteWait.luau, runs
StudioTestService:ExecutePlayModeAsync in the open Studio, and steps it through four recorded phases (stand, move, guard,
pocket). Studio must have window focus (an unfocused Play steps at about 5 Hz). Evidence type: seeded Studio diagnostic.

    python tools/qa/titan_fight_check.py <studio_id> inject [PHASES]  # e.g. answer; default stand,move,guard,pocket
    python tools/qa/titan_fight_check.py <studio_id> launch
    python tools/qa/titan_fight_check.py <studio_id> status          # ready:<phase>, done or error
    python tools/qa/titan_fight_check.py <studio_id> go PHASE        # start the phase (start the video capture first)
    python tools/qa/titan_fight_check.py <studio_id> result OUT.json # once status is done
    python tools/qa/titan_fight_check.py <studio_id> release         # ends Play (stop any video capture before this)
    python tools/qa/titan_fight_check.py <studio_id> remove
"""
from __future__ import annotations
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import studio_mcp  # noqa: E402

QA = ROOT / "tools" / "qa"


def long_string(text: str) -> str:
    level = 1
    while f']{"=" * level}]' in text:
        level += 1
    return f'[{"=" * level}[\n{text}]{"=" * level}]'


def inject_code(phases: str | None) -> str:
    def src(name: str) -> str:
        return long_string((QA / name).read_text(encoding="utf-8"))
    return f'''local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local SPS = game:GetService("StarterPlayer").StarterPlayerScripts
local function put(parent, class, name, source)
	local x = parent:FindFirstChild(name) or Instance.new(class)
	x.Name = name
	x.Source = source
	x.Parent = parent
end
for _, key in {{ "TitanFightQA_Go", "TitanFightQA_Status", "TitanFightQA_EndNow", "TitanFightQA_Result", "TitanFightQA_Hop" }} do RS:SetAttribute(key, nil) end
RS:SetAttribute("TitanFightQA_Phases", {"nil" if not phases else repr(phases)})
put(SSS, "ModuleScript", "QA_SiteWait", {src("SiteWait.luau")})
put(SSS, "Script", "QA_TitanFight", {src("TitanFightCheck.server.luau")})
put(SPS, "LocalScript", "QA_TitanFightClient", {src("TitanFightCheck.client.luau")})
return "injected"'''


LAUNCH = '''task.spawn(function() pcall(function() game:GetService("StudioTestService"):ExecutePlayModeAsync({}) end) end)
return "launched"'''

REMOVE = '''local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local SPS = game:GetService("StarterPlayer").StarterPlayerScripts
local n = 0
for _, x in { SSS:FindFirstChild("QA_SiteWait"), SSS:FindFirstChild("QA_TitanFight"), SPS:FindFirstChild("QA_TitanFightClient") } do
	if x then x:Destroy(); n += 1 end
end
for _, key in { "TitanFightQA_Go", "TitanFightQA_Status", "TitanFightQA_EndNow", "TitanFightQA_Result", "TitanFightQA_Hop", "TitanFightQA_Phases" } do RS:SetAttribute(key, nil) end
return "removed " .. n .. "; StylAnimator present: " .. tostring(game:GetService("ServerStorage"):FindFirstChild("StylAnimator") ~= nil)'''


def run(sid: str, code: str, model: str = "Edit") -> tuple[bool, str]:
    client = studio_mcp.Client()
    try:
        return client.call("execute_luau", {"code": code, "datamodel_type": model, "studio_id": sid})
    finally:
        client.close()


def main() -> int:
    if len(sys.argv) < 3:
        print(__doc__)
        return 2
    sid, op, arg = sys.argv[1], sys.argv[2], (sys.argv[3] if len(sys.argv) > 3 else None)
    rs = 'game:GetService("ReplicatedStorage")'
    if op == "inject":
        ok, out = run(sid, inject_code(arg))
    elif op == "launch":
        ok, out = run(sid, LAUNCH)
    elif op == "remove":
        ok, out = run(sid, REMOVE)
    elif op == "status":
        ok, out = run(sid, f'return tostring({rs}:GetAttribute("TitanFightQA_Status"))', "Server")
    elif op == "go" and arg:
        ok, out = run(sid, f'{rs}:SetAttribute("TitanFightQA_Go", "{arg}"); return "go {arg}"', "Server")
    elif op == "release":
        ok, out = run(sid, f'{rs}:SetAttribute("TitanFightQA_EndNow", true); return "released"', "Server")
    elif op == "result" and arg:
        ok, out = run(sid, f'return tostring({rs}:GetAttribute("TitanFightQA_Result"))', "Server")
        if ok and "{" in out:
            Path(arg).write_text(out[out.index("{"):], encoding="utf-8")
    else:
        print(__doc__)
        return 2
    print("OK" if ok else "FAIL", out[:1500])
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())

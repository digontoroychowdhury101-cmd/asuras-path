#!/usr/bin/env python3
"""Studio QA driver: the hit-feel pilot capture, one client in Play solo (Combat Systems, 10 Dec 2026, creator question B3).

In memory only, never saved: injects tools/qa/HitFeelCapture.{server,client}.luau with SiteWait.luau, runs
StudioTestService:ExecutePlayModeAsync, and on "go" swings the Jian at a standing dummy (light, light, heavy, art) through
the real intent path. Sync the pilot's scripts first (one freeze-length profile per Play) and restore the place's scripts
after. Studio must have window focus. Evidence type: seeded Studio diagnostic.
Before reading a contact sheet, check a zoomed, brightened crop of the fighters: at night from behind the player is a
small unlit silhouette whose body hides the sword arm, and a full swing read as static on 11 Dec.

    python tools/qa/hit_feel_capture.py <studio_id> inject [GAP_STUDS, default 4.5] | launch | status | go | result OUT.json | release | remove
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


def inject_code(gap: float) -> str:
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
for _, key in {{ "HitFeelQA_Go", "HitFeelQA_Status", "HitFeelQA_EndNow", "HitFeelQA_Result" }} do RS:SetAttribute(key, nil) end
put(SSS, "ModuleScript", "QA_SiteWait", {src("SiteWait.luau")})
put(SSS, "Script", "QA_HitFeel", {src("HitFeelCapture.server.luau")})
SSS.QA_HitFeel:SetAttribute("Gap", {gap})
put(SPS, "LocalScript", "QA_HitFeelClient", {src("HitFeelCapture.client.luau")})
return "injected"'''


LAUNCH = '''task.spawn(function() pcall(function() game:GetService("StudioTestService"):ExecutePlayModeAsync({}) end) end)
return "launched"'''

REMOVE = '''local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local SPS = game:GetService("StarterPlayer").StarterPlayerScripts
local n = 0
for _, x in { SSS:FindFirstChild("QA_SiteWait"), SSS:FindFirstChild("QA_HitFeel"), SPS:FindFirstChild("QA_HitFeelClient") } do
	if x then x:Destroy(); n += 1 end
end
for _, key in { "HitFeelQA_Go", "HitFeelQA_Status", "HitFeelQA_EndNow", "HitFeelQA_Result" } do RS:SetAttribute(key, nil) end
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
        ok, out = run(sid, inject_code(float(arg) if arg else 4.5))
    elif op == "launch":
        ok, out = run(sid, LAUNCH)
    elif op == "remove":
        ok, out = run(sid, REMOVE)
    elif op == "status":
        ok, out = run(sid, f'return tostring({rs}:GetAttribute("HitFeelQA_Status"))', "Server")
    elif op == "go":
        ok, out = run(sid, f'{rs}:SetAttribute("HitFeelQA_Go", true); return "go"', "Server")
    elif op == "release":
        ok, out = run(sid, f'{rs}:SetAttribute("HitFeelQA_EndNow", true); return "released"', "Server")
    elif op == "result" and arg:
        ok, out = run(sid, f'return tostring({rs}:GetAttribute("HitFeelQA_Result"))', "Server")
        if ok and "{" in out:
            Path(arg).write_text(out[out.index("{"):], encoding="utf-8")
    else:
        print(__doc__)
        return 2
    print("OK" if ok else "FAIL", out[:1500])
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())

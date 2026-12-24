#!/usr/bin/env python3
"""Skarn's new body in place of the old one (Boss rigs, 24 Dec 2026). Prints one Luau script for Studio MCP execute_luau in EDIT mode; it is not run here.

    python tools/qa/skarn_swap.py swap  > swap.luau    the new template under the live name, the old one kept beside it as ..._OLD
    python tools/qa/skarn_swap.py back  > back.luau    the old one again, the new one gone
    python tools/qa/skarn_swap.py drop  > drop.luau    deletes the kept old one, once the new one is approved for good
    python tools/qa/skarn_swap.py --selftest           the order of the steps and every way back, with stand-ins for Studio

swap either answers "PASS ..." or leaves the old Skarn exactly as he was and answers "FAIL ...". Whoever holds the Studio slot runs it, then
PreSaveAssetCheck.luau (which expects his 108 joints from the same commit on), then saves. The six files are on Roblox since 24 Dec, 09:13."""
import subprocess, sys, tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
BODY, SHINE, BLACK = 72410109820175, 80555618742603, 125081447625785
IDS = dict(body=(97457019394307, 90436447204903, SHINE), mouth=(123089386938778, 106176642538422, 129250381563130))
maps = lambda k: "{ " + ", ".join(f'{n} = "rbxassetid://{i}"' for n, i in zip(("Color", "Normal", "Roughness", "Metalness"), (*IDS[k], BLACK))) + " }"
CONFIG = f"""local Config = {{
	Source = "Skarn_Rig_Geo" :: string | Instance, TemplateName = "AsuraBoss_AzureWyrm_P1", Scale = 5, SoleDrop = 0.18, OwnsWeapon = false, Replace = false,
	Maps = {maps("body")} :: {{ [string]: string }},
	MapSets = {{ {{ Match = "SM_Skarn_Mouth", Maps = {maps("mouth")} }} }} :: {{ {{ Match: string, Maps: {{ [string]: string }} }} }},
	Main = "SM_Skarn_Body_00" :: string?,
}}
"""
CHECK = """local lib = game:GetService("ServerStorage").AsuraAssets
local t = lib:FindFirstChild("AsuraBoss_AzureWyrm_P1")
if not t then return "FAIL no new template" end
local m, b, bare, loose = 0, 0, 0, 0
for _, d in t:GetDescendants() do
	if d:IsA("Bone") then b += 1 end
	if d:IsA("MeshPart") then
		m += 1
		local s = d:FindFirstChildOfClass("SurfaceAppearance")
		if not s or s.ColorMap == "" then bare += 1 end
		if not d:FindFirstChildOfClass("Motor6D") then loose += 1 end
	end
end
return string.format("%s meshes %d, joints %d, without maps %d, without a joint to the root %d, old one kept %s", if m == 16 and b == 108 and bare == 0 and loose == 0 then "PASS" else "FAIL",
	m, b, bare, loose, tostring(lib:FindFirstChild("AsuraBoss_AzureWyrm_P1_OLD") ~= nil))"""


def builder() -> str:
    """tools/qa/BuildBossTemplate.luau with Skarn's settings."""
    s = (HERE / "BuildBossTemplate.luau").read_text(encoding="utf-8")
    i, j = s.index("local Config = {"), s.index('local ServerStorage = game:GetService("ServerStorage")')
    return s[:i] + CONFIG + "\n" + s[j:]


HEAD = """local RunService = game:GetService("RunService")
assert(RunService:IsStudio() and not RunService:IsRunning(), "Studio Edit only")
local NAME, OLD, RIG = "AsuraBoss_AzureWyrm_P1", "AsuraBoss_AzureWyrm_P1_OLD", "Skarn_Rig_Geo"
local lib = game:GetService("ServerStorage").AsuraAssets
local live, kept = lib:FindFirstChild(NAME), lib:FindFirstChild(OLD)
"""


def swap(build: str, check: str) -> str:
    return HEAD + f"""if kept then return "FAIL nothing done: he is swapped already, the old one is here as " .. OLD end
if not live then return "FAIL nothing done: no live template" end
if workspace:FindFirstChild(RIG) then return "FAIL nothing done: workspace." .. RIG .. " is in the way" end
local joints = 0
for _, d in live:GetDescendants() do if d:IsA("Bone") then joints += 1 end end
if joints ~= 46 then return "FAIL nothing done: the live template has " .. joints .. " joints, the old Skarn has 46" end
local ok, said = pcall(function()
	local box = game:GetService("InsertService"):LoadAsset({BODY})
	local rig = box:FindFirstChildWhichIsA("Model") or box
	rig.Name = RIG
	rig.Parent = workspace
	if rig ~= box then box:Destroy() end
	live.Name = OLD
	local built = (function()
{build}
	end)()
	local checked = (function()
{check}
	end)()
	assert(string.sub(checked, 1, 4) == "PASS", checked)
	return checked .. " | " .. tostring(built)
end)
local rig = workspace:FindFirstChild(RIG)
if rig then rig:Destroy() end
if ok then return said end
for _, t in lib:GetChildren() do if t.Name == NAME and t ~= live then t:Destroy() end end
live.Name = NAME
return "FAIL the old Skarn stands as before: " .. tostring(said)
"""


BACK = HEAD + """if not kept then return "FAIL nothing done: no kept old template" end
if live then live:Destroy() end
kept.Name = NAME
return "PASS the old Skarn is back; put his 46 joints back in PreSaveAssetCheck.luau too"
"""
DROP = HEAD + """if not kept then return "FAIL nothing done: no kept old template" end
if not live then return "FAIL nothing done: there is no new template" end
kept:Destroy()
return "PASS only the new Skarn is left"
"""
# stand-ins: instances as tables with just what the script above uses
FAKE = """local function inst(class, name, kids) local o = { Class = class, Name = name, Kids = {} }
	function o.IsA(s, c) return s.Class == c end function o.GetChildren(s) return table.clone(s.Kids) end
	function o.GetDescendants(s) local out = {} for _, k in s.Kids do table.insert(out, k) for _, d in k:GetDescendants() do table.insert(out, d) end end return out end
	function o.FindFirstChild(s, n) for _, k in s.Kids do if k.Name == n then return k end end return nil end
	function o.FindFirstChildWhichIsA(s, c) for _, k in s.Kids do if k.Class == c then return k end end return nil end
	local p = setmetatable({}, { __index = o, __newindex = function(self, k, v)
		if k == "Parent" then local was = o.Parent if was then table.remove(was.Kids, table.find(was.Kids, self)) end o.Parent = v if v then table.insert(v.Kids, self) end else o[k] = v end end })
	function o.Destroy(s) p.Parent = nil end
	for _, k in kids or {} do k.Parent = p end return p end
local function bones(n) local t = {} for i = 1, n do t[i] = inst("Bone", "b" .. i) end return t end
local lib = inst("Folder", "AsuraAssets", LIVE) local storage = { AsuraAssets = lib } local workspace = inst("Workspace", "Workspace")
local services = { RunService = { IsStudio = function() return true end, IsRunning = function() return false end }, ServerStorage = storage,
	InsertService = { LoadAsset = function() if LOADFAIL then error("no asset") end return inst("Model", "box", { inst("Model", "x", bones(108)) }) end } }
local game = { GetService = function(_, n) return services[n] end }
local said = (function() SCRIPT end)()
local names = {} for _, t in lib:GetChildren() do table.insert(names, t.Name .. ":" .. #t:GetDescendants()) end table.sort(names)
print(string.sub(said, 1, 4) .. "|" .. table.concat(names, ",") .. "|" .. #workspace:GetChildren())"""


def selftest() -> int:
    new = 'local r = workspace:FindFirstChild("Skarn_Rig_Geo") r.Name = "AsuraBoss_AzureWyrm_P1" r.Parent = lib return "built"'
    good, bad = swap(new, 'return "PASS"'), swap(new, 'return "FAIL seen"')
    n, o = "AsuraBoss_AzureWyrm_P1", "AsuraBoss_AzureWyrm_P1_OLD"
    one, both = f'{{ inst("Model", "{n}", bones(46)) }}', f'{{ inst("Model", "{n}", bones(108)), inst("Model", "{o}", bones(46)) }}'
    cases = [("swap", good, one, "false", f"PASS|{n}:108,{o}:46|0"), ("the asset does not load", good, one, "true", f"FAIL|{n}:46|0"), ("the builder stops", swap('error("stop")', ""), one, "false", f"FAIL|{n}:46|0"),
             ("the check says no", bad, one, "false", f"FAIL|{n}:46|0"), ("swapped twice", good, both, "false", f"FAIL|{n}:108,{o}:46|0"), ("back", BACK, both, "false", f"PASS|{n}:46|0"),
             ("back without an old one", BACK, one, "false", f"FAIL|{n}:46|0"), ("drop", DROP, both, "false", f"PASS|{n}:108|0")]
    failed = 0
    with tempfile.TemporaryDirectory() as d:
        for name, script, live, fail, want in cases:
            f = Path(d) / "t.luau"
            f.write_text(FAKE.replace("LIVE", live).replace("LOADFAIL", fail).replace("SCRIPT", script), encoding="utf-8")
            r = subprocess.run([str(LUAU / "luau.exe"), str(f)], capture_output=True, text=True)
            got = r.stdout.strip() or r.stderr.strip()
            failed += got != want
            print("ok  " if got == want else "FAIL", name, "" if got == want else f"got {got}, wanted {want}")
        f.write_text(swap(builder(), CHECK), encoding="utf-8")
        r = subprocess.run([str(LUAU / "luau-compile.exe"), "--null", str(f)], capture_output=True, text=True)
        failed += r.returncode != 0
        print("ok   the real script compiles" if not r.returncode else "FAIL " + r.stdout + r.stderr)
    return 1 if failed else 0


LUAU = next((p for p in (HERE.parents[1] / "work/bin/luau", Path.home() / "AppData/Local/Programs/Luau") if (p / "luau.exe").exists()), Path("."))
if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else ""
    if what == "--selftest":
        sys.exit(selftest())
    script = {"swap": lambda: swap(builder(), CHECK), "back": lambda: BACK, "drop": lambda: DROP}.get(what)
    if not script:
        raise SystemExit(__doc__)
    sys.stdout.reconfigure(encoding="utf-8", newline="\n")
    print(script())

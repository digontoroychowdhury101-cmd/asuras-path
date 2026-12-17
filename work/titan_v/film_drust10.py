"""Titan 85adc2c5, take 9 (17 Dec, first take after Wu's "clips landed"): the new P2 Idle and MeteorPounce, the P2 turns both
ways and FeralClaws from the new idle; then the pre-save checks and Save to Roblox (Development, never Publish).
Older notes: take 6 adds walk2 and turn2 (first vs second in one session); SYNC_NEW=1 runs the uncommitted
BossAnimations prewarm and re-syncs origin afterwards. Filmed Drust probe on the 14 uploaded clips (screen window, 12 Dec). Run only while holding the studio
and heavy lanes. Steps: snapshot of origin HEAD, studio_sync, rates check, BaizeGait inject (run 18, hold 150) and launch,
pass_title in parallel, one video per stage (walk, run, turn, pounce) started as the stage begins, with Perf terrain counts,
CPU load and free memory logged beside each, result to work/titan_v/drust_film10.json, pounce curves to drust_p2.json.
Nothing is saved."""
import json, os, shutil, subprocess, sys, time
M = r"C:\Users\disha\AsurasPath"; SN = M + r"\work\titan_v\snapF"; OUT = M + r"\work\titan_v"
sys.path.insert(0, M + r"\tools")
from studio_mcp import Client
def call(tool, args):
    c = Client()
    try: return c.call(tool, args)
    finally: c.close()
def T(): return time.strftime("%H:%M:%S")
studios = json.loads(call("list_roblox_studios", {})[1])["studios"]
SID = next(s["id"] for s in studios if s.get("placeId") == 118614906972571)
print("studio", SID, T(), flush=True)
def luau(dm, code): return call("execute_luau", {"studio_id": SID, "datamodel_type": dm, "code": code})
def py(*a): print(">", *a[1:3], T(), flush=True); return subprocess.run([sys.executable, *a], cwd=M).returncode
def load():
    r = subprocess.run(["powershell", "-NoProfile", "-Command", "$c=(Get-CimInstance Win32_Processor|Measure-Object LoadPercentage -Average).Average; $m=[math]::Round((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory/1MB,1); \"cpu $c% free ${m}GB\""], capture_output=True, text=True)
    return r.stdout.strip()
subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", M + r"\work\wu_anim\focus_studio.ps1"])
assert py(SN + r"\tools\qa\studio_sync.py", SID) == 0
ok, r = luau("Edit", 'local R = require(game:GetService("ReplicatedStorage"):FindFirstChild("BossAnimationRules", true)); return R.Locomotion.VenerableBaize.WalkForward')
print("rates WalkForward", r, flush=True); assert "1.65" in r  # take 8: turns start at 0 (GaitStart lists walk and run only)
# studio_sync moves scripts only: write the registry's AnimationIds (ServerStorage.AsuraAssets.AsuraBossAnimations) from the
# origin snapshot into Edit, so the 17 Dec uploads (bd8b420e) are in the place before it is saved
reg = json.load(open(SN + r"\assets\animations\general_zhao\AsuraBossAnimations.model.json", encoding="utf-8"))
pairs = ",".join('["%s"]="%s"' % (c["name"], c["properties"]["AnimationId"]) for c in reg["children"] if c.get("className") == "Animation")
ok, r = luau("Edit", """local want = {%s}
local f = game:GetService("ServerStorage"):WaitForChild("AsuraAssets"):WaitForChild("AsuraBossAnimations")
local changed, added, extra = {}, {}, {}
for name, id in want do
	local a = f:FindFirstChild(name)
	if not a then a = Instance.new("Animation"); a.Name = name; a.AnimationId = id; a.Parent = f; table.insert(added, name)
	elseif a.AnimationId ~= id then a.AnimationId = id; table.insert(changed, name) end
end
for _, a in f:GetChildren() do if not want[a.Name] then table.insert(extra, a.Name) end end
local idle, pounce = f:FindFirstChild("VenerableBaize_P2_Idle"), f:FindFirstChild("VenerableBaize_P2_MeteorPounce")
local okIds = idle and pounce and idle.AnimationId == "rbxassetid://81601810761089" and pounce.AnimationId == "rbxassetid://93519201219946"
return (okIds and "NEWIDS" or "MISSING new P2 ids") .. " changed " .. #changed .. " [" .. table.concat(changed, ",") .. "] added " .. #added .. " [" .. table.concat(added, ",") .. "] extra " .. #extra""" % pairs)
print("registry", r, flush=True); assert "NEWIDS" in r
shutil.copy(M + r"\tools\qa\BaizeGait.client.luau", SN + r"\tools\qa")  # the runner copies only the server file; take 4 needs worstPlant
g = SN + r"\tools\qa\baize_gait.py"
assert py(g, SID, "inject", "--run-speed", "18", "--hold", "210", "--cam-dist", "18", "--cam-height", "4") == 0  # take 8: pounce 2 large enough to judge
assert py(g, SID, "launch") == 0
title = subprocess.Popen([sys.executable, SN + r"\tools\qa\pass_title.py", SID, "240"], cwd=M)
PEEK = '''local RS = game:GetService("ReplicatedStorage"); local p = RS:FindFirstChild("AsurasPath"); p = p and p:FindFirstChild("Perf")
local sky = game:GetService("Lighting"):FindFirstChild("AsuraTitleSky")
return tostring(RS:GetAttribute("BaizeGaitQA_Stage")) .. "|" .. tostring(p and p:GetAttribute("TerrainDone")) .. "/" .. tostring(p and p:GetAttribute("TerrainTotal")) .. "|" .. (sky and "TITLESKY" or "nosky")'''
import threading
def sampler():
    while True: print("load", T(), load(), flush=True); time.sleep(2)
threading.Thread(target=sampler, daemon=True).start()
FILMED = ("walk", "run", "turn", "walk2", "turn2", "pounce", "pounce2", "turn3", "turn4", "attack2")
stage, rec, takes, seen, t0 = None, False, [], set(), time.time()
while time.time() - t0 < 1500:
    try: ok, s = luau("Server", PEEK)
    except Exception as e: ok, s = False, str(e)
    if not ok: time.sleep(1); continue
    s = s.strip().splitlines()[-1]; cur = s.split("|")[0]
    if cur != stage:
        stage = cur; t = T()
        if rec and cur in ("settle", "nil", "idle2b"):  # the filmed stage just ended
            ok2, v = call("video_capture", {"studio_id": SID, "datamodel_type": "Client", "is_start": False}); takes[-1]["video"] = v[:600]; rec = False
        # start in the idle or settle before each filmed stage: starting on the stage itself ran ~4 s late (take 3)
        if cur in ("idle", "settle", "idle2", "idle2b") and not rec and len(takes) < len(FILMED):
            ok3, v = call("video_capture", {"studio_id": SID, "datamodel_type": "Client", "is_start": True}); rec = ok3
            takes.append({"stage": FILMED[len(takes)], "armed": t, "started": T(), "peek": s, "start": v[:200]})
        if cur in FILMED and takes: takes[-1]["stageSeen"] = t
        print("stage", cur, t, s, flush=True)
        seen.add(cur)
        if cur == "nil" and "attack2" in seen: break
    time.sleep(0.4)
if rec: call("video_capture", {"studio_id": SID, "datamodel_type": "Client", "is_start": False})
json.dump(takes, open(OUT + r"\drust_film10_takes.json", "w"), indent=1)
rc = py(g, SID, "wait", OUT + r"\drust_film10.json", "--timeout", "600")
py(g, SID, "release"); time.sleep(8); py(g, SID, "remove"); title.kill()
res = json.load(open(OUT + r"\drust_film10.json", encoding="utf-8"))
curves = {}
for k in ("infos", "info", "checks", "results"):
    for row in res.get(k, []) if isinstance(res.get(k), list) else []:
        n = row.get("name", "") if isinstance(row, dict) else ""
        if n.startswith("pounce curve"): curves[n] = row.get("details")
json.dump({"source": "BaizeGait filmed probe on the 14 uploaded clips, take 9 (P2 new clips)", "curves": curves}, open(OUT + r"\drust_p2_take10.json", "w"), indent=1)
print("curves", list(curves), "rc", rc, T())
if os.environ.get("SYNC_NEW"):  # put origin's scripts back over the uncommitted BossAnimations the take ran
    R = M + r"\work\titan_v\snapR"; shutil.rmtree(R, ignore_errors=True); os.makedirs(R)
    subprocess.run("git archive origin/ux/onboarding-overhaul | tar -x -C work/titan_v/snapR", shell=True, cwd=M, check=True)
    print("restore origin rc", py(R + r"\tools\qa\studio_sync.py", SID), T(), flush=True)

# the first take after "clips landed" saves the place (RESUME_DEC17 "Run alone"): checks first, Save to Roblox only if all pass
print("presave+save rc", py(M + r"\work\titan_v\presave_save7.py"), T(), flush=True)

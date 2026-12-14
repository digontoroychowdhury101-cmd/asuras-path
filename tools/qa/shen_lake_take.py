"""Shen lake trial take (canon-world, 12 Dec 2026): proves both fighters stand on the water surface.
    python tools/qa/shen_lake_take.py
Run only while holding the studio and heavy lanes, inside a screen window. Run only while holding the studio and heavy lanes, inside the screen window.
Tests the Development place as it is (no sync). Play, title pass, wait for terrain, water/floor read, take the relic (Z hold),
wait for Stilled, walk the arena on a pattern with dashes while Shen fights, sample feet vs StillTop at 10 Hz, two videos.
Nothing is saved. Output: work/canon_lake/take.json"""
import json, subprocess, sys, time
import os
M = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); OUT = os.path.join(M, "work", "canon_lake"); os.makedirs(OUT, exist_ok=True)
sys.path.insert(0, os.path.join(M, "tools"))
from studio_mcp import Client
def call(tool, args):
    c = Client()
    try: return c.call(tool, args)
    finally: c.close()
def T(): return time.strftime("%H:%M:%S")
studios = json.loads(call("list_roblox_studios", {})[1])["studios"]
SID = next(s["id"] for s in studios if s.get("placeId") == 118614906972571)
PROBE = open(os.path.join(M, "tools", "qa", "shen_lake_probe.lua"), encoding="utf-8").read()
def luau(dm, code):
    ok, r = call("execute_luau", {"studio_id": SID, "datamodel_type": dm, "code": code}); return r
def probe(mode): return luau("Server", PROBE.replace("__MODE__", mode))
def keys(actions): return call("user_keyboard_input", {"studio_id": SID, "datamodel_type": "Client", "actions": actions})
def load():
    r = subprocess.run(["powershell", "-NoProfile", "-Command", "$c=(Get-CimInstance Win32_Processor|Measure-Object LoadPercentage -Average).Average; $m=[math]::Round((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory/1MB,1); \"cpu $c% free ${m}GB\""], capture_output=True, text=True)
    return r.stdout.strip()
log = {"start": T()}
def note(k, v): log[k] = v; print(k, T(), str(v)[:1500], flush=True)
subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", os.path.join(M, "work", "wu_anim", "focus_studio.ps1")])
call("start_stop_play", {"studio_id": SID, "is_start": True})
title = subprocess.Popen([sys.executable, os.path.join(M, "tools", "qa", "pass_title.py"), SID, "300"], cwd=M)
PEEK = '''local p = game:GetService("ReplicatedStorage"):FindFirstChild("AsurasPath"); p = p and p:FindFirstChild("Perf")
local sky = game:GetService("Lighting"):FindFirstChild("AsuraTitleSky")
local pl = game:GetService("Players"):GetPlayers()[1]
return tostring(p and p:GetAttribute("TerrainDone")) .. "/" .. tostring(p and p:GetAttribute("TerrainTotal")) .. "|" .. (sky and "TITLESKY" or "nosky") .. "|" .. tostring(pl and pl.Character ~= nil)'''
t0 = time.time()
while time.time() - t0 < 420:
    s = luau("Server", PEEK).strip().splitlines()[-1]
    d, tot = s.split("|")[0].split("/")
    if d == tot and d != "nil" and "nosky" in s and s.endswith("true"): break
    time.sleep(3)
note("ready", s + " " + load())
time.sleep(4)
note("keepalive", luau("Server", '''local s = Instance.new("Script"); s.Name = "CanonLakeKeepAlive"
s.Source = [==[local C = require(game:GetService("ServerScriptService"):FindFirstChild("CharacterService", true))
workspace:SetAttribute("CanonKeepAlive", "on")
while true do
	for _, p in game:GetService("Players"):GetPlayers() do
		local id = p.Character and C.GetEntityByModel(p.Character)
		local e = id and C.GetEntity(id)
		if e and e.Fighter and e.Fighter.State ~= "KO" then e.Fighter.ActiveHP = e.Fighter.MaxHP end
	end
	task.wait(0.1)
end]==]
s.Parent = game:GetService("ServerScriptService"); task.wait(1); return tostring(workspace:GetAttribute("CanonKeepAlive"))'''))
note("water", probe("water"))
# Relic: stand 4 studs from the prompt's anchor and hold Z.
note("toRelic", luau("Server", '''local pr = workspace:FindFirstChild("TakeShenRelic", true)
if not pr then return "NO PROMPT" end
local a = pr.Parent; local pl = game:GetService("Players"):GetPlayers()[1]
pcall(pl.RequestStreamAroundAsync, pl, a.Position, 8)
pl.Character:PivotTo(CFrame.new(a.Position + Vector3.new(0, 1, 0) + (a.CFrame.LookVector * 4), a.Position + Vector3.new(0, 1, 0)))
return "at " .. tostring(a.Position) .. " enabled " .. tostring(pr.Enabled)'''))
# 14 Dec: one hold reached nothing (lake stayed Dormant). Mark whether the hold arrives, and try up to three times.
luau("Server", '''local pr = workspace:FindFirstChild("TakeShenRelic", true)
if pr then pr.PromptButtonHoldBegan:Connect(function() workspace:SetAttribute("CanonHold", (workspace:GetAttribute("CanonHold") or 0) + 1) end) end''')
for attempt in range(3):
    time.sleep(3)
    subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", os.path.join(M, "work", "wu_anim", "focus_studio.ps1")])
    keys([{"action": "keyDown", "key_code": "Z"}, {"action": "wait", "wait_time_ms": 2500}, {"action": "keyUp", "key_code": "Z"}])
    time.sleep(1)
    held = luau("Server", 'return tostring(workspace:GetAttribute("CanonHold")) .. " " .. tostring(workspace:GetAttribute("AsuraShenLake"))')
    note("hold%d" % (attempt + 1), held)
    if "Dormant" not in held: break
note("afterRelic", luau("Server", 'return tostring(workspace:GetAttribute("AsuraShenLake")) .. " " .. tostring(game:GetService("Players"):GetPlayers()[1]:GetAttribute("AsuraResult"))'))
# Wader case (13 Dec): stand in the arena on the drowned causeway while the lake is still summoning; the stilling must lift them.
note("wade", luau("Server", '''local O = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld)
local g = O.shenLake().Gate; local pl = game:GetService("Players"):GetPlayers()[1]
pcall(pl.RequestStreamAroundAsync, pl, Vector3.new(g.Inside.X, g.Inside.Y, g.Inside.Z), 8)
pl.Character:PivotTo(CFrame.new(g.Inside.X, 152, g.Inside.Z)); return tostring(workspace:GetAttribute("AsuraShenLake"))'''))
t1 = time.time()
while time.time() - t1 < 20:
    if "Stilled" in luau("Server", 'return tostring(workspace:GetAttribute("AsuraShenLake"))'): break
    time.sleep(1)
note("stilled", probe("water"))
time.sleep(1.5)
note("lifted", luau("Server", '''local h = game:GetService("Players"):GetPlayers()[1].Character:FindFirstChildOfClass("Humanoid"); local r = h.RootPart
local O = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld)
return string.format("feet-StillTop %.2f state %s floor %s", r.Position.Y - h.HipHeight - r.Size.Y / 2 - O.shenLake().StillTop, h:GetState().Name, h.FloorMaterial.Name)'''))

note("sample", probe("sample"))
# Into the arena from the causeway.
note("toInside", luau("Server", '''local O = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld)
local g = O.shenLake().Gate; local pl = game:GetService("Players"):GetPlayers()[1]
pcall(pl.RequestStreamAroundAsync, pl, Vector3.new(g.Inside.X, g.Inside.Y, g.Inside.Z), 8)
pl.Character:PivotTo(CFrame.new(Vector3.new(g.Outside.X, g.Outside.Y + 1, g.Outside.Z), Vector3.new(g.Inside.X, g.Inside.Y + 1, g.Inside.Z)))
pl.Character:FindFirstChildOfClass("Humanoid"):MoveTo(Vector3.new(g.Inside.X, g.Inside.Y, g.Inside.Z))
return "ok"'''))
call("video_capture", {"studio_id": SID, "datamodel_type": "Client", "is_start": True})
log["video1_load"] = load()
# Walk a pattern over the arena (0.8 of the half-size), dashing on the way.
WALK = '''local O = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld)
local L = O.shenLake(); local A = L.Arena; local pl = game:GetService("Players"):GetPlayers()[1]
local h = pl.Character and pl.Character:FindFirstChildOfClass("Humanoid"); if not h then return "nohum" end
local fx, fz = __FX__, __FZ__
h:MoveTo(Vector3.new(A.Center.X + fx * A.Size.X / 2, L.StillTop, A.Center.Z + fz * A.Size.Z / 2)); return "move"'''
pattern = [(0, 0), (0.8, 0.8), (-0.8, 0.8), (-0.8, -0.8), (0.8, -0.8), (0.95, 0), (-0.95, 0), (0, 0.95), (0, -0.95), (0, 0)]
for n, (fx, fz) in enumerate(pattern):
    luau("Server", WALK.replace("__FX__", str(fx)).replace("__FZ__", str(fz)))
    time.sleep(2.5)
    keys([{"action": "keyPress", "key_code": "Q"}])
    time.sleep(3)
    if n == 3:
        v = call("video_capture", {"studio_id": SID, "datamodel_type": "Client", "is_start": False}); log["video1"] = v[1][:800]
        call("video_capture", {"studio_id": SID, "datamodel_type": "Client", "is_start": True}); log["video2_load"] = load()
v = call("video_capture", {"studio_id": SID, "datamodel_type": "Client", "is_start": False}); log["video2"] = v[1][:800]
time.sleep(25)  # Shen keeps fighting a standing player: knockbacks
note("report", probe("report"))
json.dump(log, open(os.path.join(OUT, "take.json"), "w"), indent=1)
title.kill()
call("start_stop_play", {"studio_id": SID, "is_start": False})
print("done", T(), flush=True)

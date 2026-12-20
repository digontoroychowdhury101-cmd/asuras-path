"""String of fate Play check (canon-world, 14 Dec 2026): the thread draws in the Development place, at what fps.
    python tools/qa/fate_thread_take.py
Run only while holding the studio and heavy lanes, inside the screen window. Tests the place as it is (sync first).
Play, title pass, wait for TerrainDone == TerrainTotal, then: the thread's state in the lobby (none) with a still, then at the glade (beams on, first and last point, goal),
client frame time over 15 s standing at the glade with the thread drawn, then a short clip walking the thread toward the
Bell Terrace (frame time read again while walking). Nothing is saved. Output: work/canon_fate/take.json and the clip."""
import json, subprocess, sys, time, os
M = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); OUT = os.path.join(M, "work", "canon_fate"); os.makedirs(OUT, exist_ok=True)
sys.path.insert(0, os.path.join(M, "tools"))
from studio_mcp import Client
def call(tool, args):
    c = Client()
    try: return c.call(tool, args)
    finally: c.close()
def T(): return time.strftime("%H:%M:%S")
SID = os.environ.get("ASURA_SID") or next(s["id"] for s in json.loads(call("list_roblox_studios", {})[1])["studios"] if s.get("placeId") == 118614906972571)  # the runner passes its id: the lookup can miss while Play is up
def luau(dm, code): return call("execute_luau", {"studio_id": SID, "datamodel_type": dm, "code": code})[1]
def load():
    r = subprocess.run(["powershell", "-NoProfile", "-Command", "$c=(Get-CimInstance Win32_Processor|Measure-Object LoadPercentage -Average).Average; $m=[math]::Round((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory/1MB,1); \"cpu $c% free ${m}GB\""], capture_output=True, text=True)
    return r.stdout.strip()
log = {"start": T()}
def note(k, v): log[k] = v; print(k, T(), str(v)[:1200], flush=True)
FOCUS = ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", os.path.join(M, "work", "wu_anim", "focus_studio.ps1")]
subprocess.run(FOCUS)
call("start_stop_play", {"studio_id": SID, "is_start": True}); t_play = time.time()
title = subprocess.Popen([sys.executable, os.path.join(M, "tools", "qa", "pass_title.py"), SID, "300"], cwd=M)
PEEK = '''local p = game:GetService("ReplicatedStorage"):FindFirstChild("AsurasPath"); p = p and p:FindFirstChild("Perf")
local sky = game:GetService("Lighting"):FindFirstChild("AsuraTitleSky")
local pl = game:GetService("Players"):GetPlayers()[1]
return tostring(p and p:GetAttribute("TerrainDone")) .. "/" .. tostring(p and p:GetAttribute("TerrainTotal")) .. "|" .. (sky and "TITLESKY" or "nosky") .. "|" .. tostring(pl and pl.Character ~= nil)'''
t0, s = time.time(), ""
while time.time() - t0 < 420:
    s = luau("Server", PEEK).strip().splitlines()[-1]
    if s.count("|") != 2 or "/" not in s.split("|")[0]: time.sleep(3); continue  # a garbled MCP read, poll again
    d, tot = s.split("|")[0].split("/")
    if d == tot and d != "nil" and "nosky" in s and s.endswith("true"): break
    time.sleep(3)
note("ready", s + " " + load())
t_ready = time.time()  # orchestrator 20 Dec: film only after terrain done + 60 s
# The title sky lives on the client, so the server read above cannot see it: wait for the client's own Lighting too.
TSKY = '''return game:GetService("Lighting"):FindFirstChild("AsuraTitleSky") and "TITLE UP" or "title gone"'''
for _ in range(60):
    ts = luau("Client", TSKY)
    if "TITLE UP" not in ts: break
    time.sleep(2)
note("title", ts)
time.sleep(6)
STATE = '''local f = workspace:FindFirstChild("AsuraFateThread"); if not f then return "NO THREAD FOLDER" end
local a = f:FindFirstChild("ThreadAnchor"); local on, first, last = 0, nil, nil
for _, b in a:GetChildren() do
	if b:IsA("Beam") and b.Enabled then on += 1; first = first or b.Attachment0.WorldPosition; last = b.Attachment1.WorldPosition end
end
local hrp = game:GetService("Players").LocalPlayer.Character.HumanoidRootPart.Position
return string.format("beams on %d | root %.0f,%.0f,%.0f | first %s | last %s", on, hrp.X, hrp.Y, hrp.Z, tostring(first), tostring(last))'''
# The lobby shrine first (orchestrator, 15 Dec: the thread zigzagged through the air there): Begin Journey leaves the
# player in the Sanctuary, outside the world frame, where no thread should draw (beams on 0).
note("lobby", luau("Client", STATE))
def still(name):
    import base64
    c = Client()
    try:
        c.call("screen_capture", {"studio_id": SID, "capture_id": "fate_" + name})
        for i, data in enumerate(c.images): open(os.path.join(OUT, f"{name}{'' if i == 0 else '_' + str(i)}.png"), "wb").write(base64.b64decode(data))
        note("shot_" + name, f"{len(c.images)} image(s)")
    finally: c.close()
still("lobby")
# orchestrator 20 Dec: a textured prop from a still after 60 s in Play; clay means stop and tell, no film
time.sleep(max(0, 60 - (time.time() - t_ready))); still("texprobe")
tex = luau("Client", '''local cp, ok, bad, list = game:GetService("ContentProvider"), 0, 0, {}
for _, d in workspace:GetDescendants() do if d:IsA("SurfaceAppearance") then table.insert(list, d) end; if #list >= 6 then break end end
cp:PreloadAsync(list, function(_, st) if st == Enum.AssetFetchStatus.Success then ok += 1 else bad += 1 end end)
return "maps ok " .. ok .. " failed " .. bad''')
note("textures", tex)
if "failed 0" not in tex:  # "ok 0 failed 0" means none streamed near the lobby, not clay (20 Dec still showed textures)
    note("CLAY", "textures did not load: no film"); call("start_stop_play", {"studio_id": SID, "is_start": False})
    json.dump(log, open(os.path.join(OUT, "take.json"), "w"), indent=1); sys.exit(5)
# Stand at the glade altar's spawn, facing the road, so the thread starts at a known place.
note("place", luau("Server", '''local O = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld)
local a = O.Altars.Altar_MonasteryGate.Spawn; local b = O.Altars.Altar_BellTerrace.Placement
local pl = game:GetService("Players"):GetPlayers()[1]
pcall(pl.RequestStreamAroundAsync, pl, Vector3.new(a.X, a.Y, a.Z), 8)
pl.Character:PivotTo(CFrame.lookAt(Vector3.new(a.X, a.Y + 1, a.Z), Vector3.new(b.X, a.Y + 1, b.Z)))
return tostring(pl:GetAttribute("AsuraBosses"))'''))
time.sleep(3)
FRAMES = '''local R = game:GetService("RunService"); local n, worst, t0 = 0, 0, os.clock(); local last = t0
local c = R.RenderStepped:Connect(function() local now = os.clock(); worst = math.max(worst, now - last); last = now; n += 1 end)
task.wait(__S__); c:Disconnect(); local el = os.clock() - t0
return string.format("fps %.1f worst %.1f ms over %.0f s", n / el, worst * 1000, el)'''
note("thread", luau("Client", STATE))
subprocess.run(FOCUS)
note("fps_stand", luau("Client", FRAMES.replace("__S__", "15")) + " | " + load())
# Walk the thread: the client moves the character point to point along the drawn beams, clip running.
WALK = '''local a = workspace.AsuraFateThread.ThreadAnchor; local h = game:GetService("Players").LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
local pts = {}
for _, b in a:GetChildren() do if b:IsA("Beam") and b.Enabled then table.insert(pts, b.Attachment1.WorldPosition) end end
if #pts == 0 then return "no points" end
local target = pts[math.min(#pts, 3)]; h:MoveTo(target) -- short hops along the thread: a far straight MoveTo stalls on posts (16 Dec); return string.format("walk to %.0f,%.0f", target.X, target.Z)'''
HIDE = '''local n = 0
for _, d in game:GetService("Players").LocalPlayer.PlayerGui:GetDescendants() do
	if d:IsA("TextLabel") and string.find(string.upper(d.Text), "WHAT DEATH TAKES", 1, true) then
		local f = d:FindFirstAncestorWhichIsA("Frame"); if f then f.Visible = false; n += 1 end
	end
end
return "hid " .. n .. " tutorial panels (take only)"'''
note("hide", luau("Client", HIDE))
subprocess.run(FOCUS)
call("video_capture", {"studio_id": SID, "datamodel_type": "Client", "is_start": True})
for k in range(10):
    note("walk%d" % k, luau("Client", WALK))
    time.sleep(2)
    note("thread%d" % k, luau("Client", STATE))
note("fps_walk", luau("Client", FRAMES.replace("__S__", "6")) + " | " + load())
v = call("video_capture", {"studio_id": SID, "datamodel_type": "Client", "is_start": False}); note("video", v[1][:800])
json.dump(log, open(os.path.join(OUT, "take.json"), "w"), indent=1)
title.kill()
call("start_stop_play", {"studio_id": SID, "is_start": False})
print("done", T(), flush=True)

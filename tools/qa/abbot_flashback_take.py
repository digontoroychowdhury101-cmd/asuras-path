"""The Abbot's flashback Play check (canon-world, 14 Dec 2026): the ghosts play at the stair toe, at what fps.
    python tools/qa/abbot_flashback_take.py
Run only while holding the studio and heavy lanes, inside the screen window. Tests the place as it is (sync first).
Play, title pass, wait for TerrainDone == TerrainTotal, then: stand at the stair toe, idle frame time over 10 s, then the
server sets the read-only attribute WorldService sets after the gate (the gate itself is tested offline), and a fixed camera
from the lake side films the scene while client frame time is read over 30 s. Nothing is saved.
Output: work/canon_flash/take.json and the clip."""
import json, subprocess, sys, time, os
M = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); OUT = os.path.join(M, "work", "canon_flash"); os.makedirs(OUT, exist_ok=True)
sys.path.insert(0, os.path.join(M, "tools"))
from studio_mcp import Client
def call(tool, args):
    c = Client()
    try: return c.call(tool, args)
    finally: c.close()
def T(): return time.strftime("%H:%M:%S")
SID = next(s["id"] for s in json.loads(call("list_roblox_studios", {})[1])["studios"] if s.get("placeId") == 118614906972571)
def luau(dm, code): return call("execute_luau", {"studio_id": SID, "datamodel_type": dm, "code": code})[1]
def load():
    r = subprocess.run(["powershell", "-NoProfile", "-Command", "$c=(Get-CimInstance Win32_Processor|Measure-Object LoadPercentage -Average).Average; $m=[math]::Round((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory/1MB,1); \"cpu $c% free ${m}GB\""], capture_output=True, text=True)
    return r.stdout.strip()
log = {"start": T()}
def note(k, v): log[k] = v; print(k, T(), str(v)[:1200], flush=True)
FOCUS = ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", os.path.join(M, "work", "wu_anim", "focus_studio.ps1")]
subprocess.run(FOCUS)
call("start_stop_play", {"studio_id": SID, "is_start": True})
title = subprocess.Popen([sys.executable, os.path.join(M, "tools", "qa", "pass_title.py"), SID, "300"], cwd=M)
PEEK = '''local p = game:GetService("ReplicatedStorage"):FindFirstChild("AsurasPath"); p = p and p:FindFirstChild("Perf")
local sky = game:GetService("Lighting"):FindFirstChild("AsuraTitleSky")
local pl = game:GetService("Players"):GetPlayers()[1]
return tostring(p and p:GetAttribute("TerrainDone")) .. "/" .. tostring(p and p:GetAttribute("TerrainTotal")) .. "|" .. (sky and "TITLESKY" or "nosky") .. "|" .. tostring(pl and pl.Character ~= nil)'''
t0, s = time.time(), ""
while time.time() - t0 < 420:
    s = luau("Server", PEEK).strip().splitlines()[-1]
    d, tot = s.split("|")[0].split("/")
    if d == tot and d != "nil" and "nosky" in s and s.endswith("true"): break
    time.sleep(3)
note("ready", s + " " + load())
# The title sky lives on the client, so the server read above cannot see it: wait for the client's own Lighting too.
TSKY = '''return game:GetService("Lighting"):FindFirstChild("AsuraTitleSky") and "TITLE UP" or "title gone"'''
for _ in range(60):
    ts = luau("Client", TSKY)
    if "TITLE UP" not in ts: break
    time.sleep(2)
note("title", ts)
time.sleep(6)
# Stand on the dry stair 16 studs above the toe, facing down over the stage to the lake (the toe itself sits at the water
# line while the lake is Dormant, where recovery returns a player to the last altar). Then check where the player is.
# Moved through CharacterService.Teleport from an injected Script: a bare PivotTo leaves the spawn Placement set, and
# the server puts the player back at spawn (15 Dec take: 1079 studs off). execute_luau's own require sees no entities.
note("place", luau("Server", '''local s = Instance.new("Script"); s.Name = "CanonFlashbackPlace"
s.Source = [==[local K = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.AbbotFlashback)
local C = require(game:GetService("ServerScriptService"):FindFirstChild("CharacterService", true))
local o, f = K.stage(); local pl = game:GetService("Players"):GetPlayers()[1]
local x, z = o.X - f.X * 16, o.Z - f.Z * 16
pcall(pl.RequestStreamAroundAsync, pl, Vector3.new(x, o.Y, z), 8)
local p = RaycastParams.new(); p.FilterType = Enum.RaycastFilterType.Exclude; p.FilterDescendantsInstances = { pl.Character }; p.IgnoreWater = true
local h = workspace:Raycast(Vector3.new(x, o.Y + 80, z), Vector3.new(0, -100, 0), p)
local y = math.max(h and h.Position.Y or o.Y, o.Y) + 3
local id = C.GetEntityByModel(pl.Character)
if id then C.Teleport(id, CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(o.X, y, o.Z))) end
workspace:SetAttribute("CanonFlashbackPlace", string.format("stage %.0f,%.1f,%.0f stair ground %s %s entity %s", o.X, o.Y, o.Z,
	h and string.format("%.1f", h.Position.Y) or "none", h and h.Instance:GetFullName() or "", tostring(id)))
script:Destroy()]==]
workspace:SetAttribute("CanonFlashbackPlace", nil); s.Parent = game:GetService("ServerScriptService")
for _ = 1, 40 do local v = workspace:GetAttribute("CanonFlashbackPlace"); if v then return v end; task.wait(0.25) end
return "place timed out"'''))
time.sleep(3)
WHERE = '''local K = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.AbbotFlashback)
local o = K.stage(); local r = game:GetService("Players").LocalPlayer.Character.HumanoidRootPart.Position
return string.format("root %.0f,%.1f,%.0f, %.0f studs from the stage", r.X, r.Y, r.Z, (Vector3.new(o.X, o.Y, o.Z) - r).Magnitude)'''
note("where", luau("Client", WHERE))
time.sleep(4)
FRAMES = '''local R = game:GetService("RunService"); local n, worst, t0 = 0, 0, os.clock(); local last = t0
local c = R.RenderStepped:Connect(function() local now = os.clock(); worst = math.max(worst, now - last); last = now; n += 1 end)
task.wait(__S__); c:Disconnect(); local el = os.clock() - t0
return string.format("fps %.1f worst %.1f ms over %.0f s", n / el, worst * 1000, el)'''
subprocess.run(FOCUS)
note("fps_idle", luau("Client", FRAMES.replace("__S__", "10")) + " | " + load())
# A fixed camera 18 studs out over the lake side, 6 up, on the stage.
note("camera", luau("Client", '''local K = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.AbbotFlashback)
local o, f = K.stage(); local cam = workspace.CurrentCamera; cam.CameraType = Enum.CameraType.Scriptable
local at = Vector3.new(o.X, o.Y, o.Z); local cf = CFrame.lookAt(at + Vector3.new(f.X * 18, 6, f.Z * 18), at + Vector3.new(0, 2.5, 0))
-- bound after the game's own camera step (Camera + 1), which rewrites the camera every frame
game:GetService("RunService"):BindToRenderStep("CanonFlashbackCam", Enum.RenderPriority.Camera.Value + 2, function() cam.CFrame = cf end)
return "camera set"'''))
HIDE = '''local n = 0
for _, d in game:GetService("Players").LocalPlayer.PlayerGui:GetDescendants() do
	if d:IsA("TextLabel") and string.find(string.upper(d.Text), "WHAT DEATH TAKES", 1, true) then
		local f = d:FindFirstAncestorWhichIsA("Frame"); if f then f.Visible = false; n += 1 end
	end
end
return "hid " .. n .. " tutorial panels (take only)"'''
note("hide", luau("Client", HIDE))
call("video_capture", {"studio_id": SID, "datamodel_type": "Client", "is_start": True})
note("trigger", luau("Server", '''local pl = game:GetService("Players"):GetPlayers()[1]; pl:SetAttribute("AsuraFlashback", "FlashbackAbbot"); return "set"'''))
time.sleep(1)
note("where2", luau("Client", WHERE))
note("scene", luau("Client", '''local f = workspace:FindFirstChild("AsuraAbbotFlashback"); if not f then return "NO SCENE" end
local bell = f:FindFirstChild("BellPostL"); return string.format("parts %d | post y %.1f", #f:GetChildren(), bell and bell.Position.Y or -1)'''))
note("fps_scene", luau("Client", FRAMES.replace("__S__", "27")) + " | " + load())
v = call("video_capture", {"studio_id": SID, "datamodel_type": "Client", "is_start": False}); note("video", v[1][:800])
time.sleep(6)
note("after", luau("Client", '''return workspace:FindFirstChild("AsuraAbbotFlashback") and "STILL THERE" or "gone"'''))
luau("Client", '''game:GetService("RunService"):UnbindFromRenderStep("CanonFlashbackCam"); return "ok"''')
json.dump(log, open(os.path.join(OUT, "take.json"), "w"), indent=1)
title.kill()
call("start_stop_play", {"studio_id": SID, "is_start": False})
print("done", T(), flush=True)

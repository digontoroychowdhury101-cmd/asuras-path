"""The biome finds Play check (canon-world, 16 Dec 2026): each find site builds near the player and reads well in place.
    python tools/qa/finds_take.py
Run only while holding the studio and heavy lanes, inside the screen window. Tests the place as it is (sync first).
Play, title pass, wait for TerrainDone == TerrainTotal, then for each site in FindSites: move the player 12 studs in
front of it (CharacterService.Teleport from an injected Script), wait for FindService to raise it, count its parts and
prompt, and take a still from a fixed camera at eye height with the HUD put away. Nothing is saved.
Output: ~/Downloads/canon_finds/<Id>.png and take.json."""
import json, subprocess, sys, time, os
M = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); OUT = os.path.join(os.path.expanduser("~"), "Downloads", "canon_finds"); os.makedirs(OUT, exist_ok=True)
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
# The flashback take just before this one stopped on input not ours (the creator playing): do not take the slot back.
_fb = os.path.join(M, "work", "canon_flash", "take.json")
if os.path.exists(_fb) and time.time() - os.path.getmtime(_fb) < 1800 and "MOVED" in json.load(open(_fb)):
    print("SKIPPED: the flashback take stopped on outside input", flush=True); sys.exit(3)
call("start_stop_play", {"studio_id": SID, "is_start": True})
title = subprocess.Popen([sys.executable, os.path.join(M, "tools", "qa", "pass_title.py"), SID, "300"], cwd=M)
PEEK = '''local p = game:GetService("ReplicatedStorage"):FindFirstChild("AsurasPath"); p = p and p:FindFirstChild("Perf")
local sky = game:GetService("Lighting"):FindFirstChild("AsuraTitleSky")
local pl = game:GetService("Players"):GetPlayers()[1]
return tostring(p and p:GetAttribute("TerrainDone")) .. "/" .. tostring(p and p:GetAttribute("TerrainTotal")) .. "|" .. (sky and "TITLESKY" or "nosky") .. "|" .. tostring(pl and pl.Character ~= nil)'''
t0, s = time.time(), ""
while time.time() - t0 < 420:
    s = luau("Server", PEEK).strip().splitlines()[-1]
    if s.count("|") != 2 or "/" not in s.split("|")[0]: time.sleep(3); continue  # Play still starting: no reading yet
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
SITES = json.loads(luau("Server", '''local K = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.FindSites)
local out = {}
for _, s in K.Sites do table.insert(out, string.format('{"id":"%s","x":%.2f,"z":%.2f,"floor":%.2f,"yaw":%.2f}', s.Id, s.X, s.Z, s.Floor, s.Yaw)) end
return "[" .. table.concat(out, ",") .. "]"''').strip().splitlines()[-1])
note("sites", ",".join(s["id"] for s in SITES))
PLACE = '''local s = Instance.new("Script"); s.Name = "CanonFindPlace"
s.Source = [==[local C = require(game:GetService("ServerScriptService"):FindFirstChild("CharacterService", true))
local pl = game:GetService("Players"):GetPlayers()[1]
local site = CFrame.new(__X__, __F__, __Z__) * CFrame.Angles(0, math.rad(__Y__), 0)
local stand = site * CFrame.new(0, 3, -12)
pcall(pl.RequestStreamAroundAsync, pl, stand.Position, 8)
local id = C.GetEntityByModel(pl.Character)
if id then C.Teleport(id, CFrame.lookAt(stand.Position, site.Position + Vector3.new(0, 3, 0))) end
workspace:SetAttribute("CanonFindPlace", "entity " .. tostring(id))
script:Destroy()]==]
workspace:SetAttribute("CanonFindPlace", nil); s.Parent = game:GetService("ServerScriptService")
for _ = 1, 40 do local v = workspace:GetAttribute("CanonFindPlace"); if v then return v end; task.wait(0.25) end
return "place timed out"'''
BUILT = '''local CS = game:GetService("CollectionService")
for _ = 1, 80 do
	for _, m in CS:GetTagged("AsuraFindSite") do
		if m:GetAttribute("AsuraFindId") == "__ID__" or m.Name == "__ID__" then
			local n, prompt = 0, m:FindFirstChildWhichIsA("ProximityPrompt", true)
			for _, d in m:GetDescendants() do if d:IsA("BasePart") then n += 1 end end
			return string.format("built %d parts, prompt %s", n, prompt and "yes" or "no")
		end
	end
	task.wait(0.25)
end
return "NOT BUILT"'''
CAM = '''local site = CFrame.new(__X__, __F__, __Z__) * CFrame.Angles(0, math.rad(__Y__), 0)
local eye = (site * CFrame.new(2.5, 3.2, -7)).Position
local cf = CFrame.lookAt(eye, site.Position + Vector3.new(0, 0.9, 0))
for _, g in game:GetService("Players").LocalPlayer.PlayerGui:GetChildren() do if g:IsA("ScreenGui") then g.Enabled = false end end
game:GetService("RunService"):UnbindFromRenderStep("CanonFindCam")
game:GetService("RunService"):BindToRenderStep("CanonFindCam", Enum.RenderPriority.Camera.Value + 2, function() workspace.CurrentCamera.CFrame = cf end)
return "camera set"'''
def still(name):
    import base64
    time.sleep(3)
    c = Client()
    try:
        c.call("screen_capture", {"studio_id": SID, "capture_id": "find_" + name})
        for i, data in enumerate(c.images): open(os.path.join(OUT, f"{name}{'' if i == 0 else '_' + str(i)}.png"), "wb").write(base64.b64decode(data))
        note("shot_" + name, f"{len(c.images)} image(s)")
    finally: c.close()
subprocess.run(FOCUS)
for s in SITES:
    fill = lambda code: code.replace("__X__", str(s["x"])).replace("__Z__", str(s["z"])).replace("__F__", str(s["floor"])).replace("__Y__", str(s["yaw"])).replace("__ID__", s["id"])
    note("place_" + s["id"], luau("Server", fill(PLACE)))
    note("built_" + s["id"], luau("Server", fill(BUILT)))
    note("cam_" + s["id"], luau("Client", fill(CAM)))
    still(s["id"])
luau("Client", '''game:GetService("RunService"):UnbindFromRenderStep("CanonFindCam"); return "ok"''')
call("start_stop_play", {"studio_id": SID, "is_start": False})
title.kill()
log["end"] = T()
json.dump(log, open(os.path.join(OUT, "take.json"), "w"), indent=1)

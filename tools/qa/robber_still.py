"""Grave-robber look still (expansion 98ba4c46, 19 Dec 2026): the Canyon Tomb crew at the fight camera, 22 studs, new look
then today's flat tint in the same Play. Run only while holding the studio and heavy lanes, after syncing the scripts.
Play only, nothing saved. Output: ~/Downloads/robber_look/{new,old}.png and take.json."""
import json, subprocess, sys, time, os
M = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); OUT = os.path.join(os.path.expanduser("~"), "Downloads", "robber_look"); os.makedirs(OUT, exist_ok=True)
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

PLACE = """local s = Instance.new("Script"); s.Name = "RobberLookPlace"
s.Source = [==[local SSS = game:GetService("ServerScriptService")
local C = require(SSS:FindFirstChild("CharacterService", true))
local Camp = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.GraveRobberCamp)
local pl = game:GetService("Players"):GetPlayers()[1]
local rx, rz = Camp.toWorld(20, -70)
local ground = Camp.Frame.Y + Camp.FloorLift
local stand = Vector3.new(rx, ground + 4, rz)
pcall(pl.RequestStreamAroundAsync, pl, stand, 8)
local id = C.GetEntityByModel(pl.Character)
if id then C.Teleport(id, CFrame.new(stand)) end
local e = C.GetEntity and C.GetEntity(pl.UserId); if e and e.Fighter then e.Fighter.KOProtected = true end
-- wait for the crew, then hold everyone still: crew roots anchored where they stand, the player lifted out of sight
local crew = {}
for _ = 1, 160 do
	crew = {}
	for _, m in workspace:GetDescendants() do
		if m:IsA("Model") then
			local d = m:GetAttribute("AsuraDefinition")
			if d == "GraveRobberDigger" or d == "GraveRobberCaptain" then table.insert(crew, m) end
		end
	end
	if #crew >= 3 then break end
	task.wait(0.25)
end
for _, m in crew do local r = m:FindFirstChild("HumanoidRootPart"); if r then r.Anchored = true end end
pl.Character.HumanoidRootPart.Anchored = true
pl.Character:PivotTo(CFrame.new(stand + Vector3.new(0, 80, 0)))
local cap
local sum = Vector3.zero
for _, m in crew do sum += m:GetPivot().Position; if m:GetAttribute("AsuraDefinition") == "GraveRobberCaptain" then cap = m end end
local mid = if #crew > 0 then sum / #crew else stand
workspace:SetAttribute("RobberLookMid", mid)
workspace:SetAttribute("RobberLookGround", ground)
workspace:SetAttribute("RobberLookPlace", string.format("crew %d captain %s attire %s", #crew, tostring(cap ~= nil), tostring(cap and cap:FindFirstChild("AsuraAttire") ~= nil)))
script:Destroy()]==]
workspace:SetAttribute("RobberLookPlace", nil); s.Parent = game:GetService("ServerScriptService")
for _ = 1, 200 do local v = workspace:GetAttribute("RobberLookPlace"); if v then return v end; task.wait(0.25) end
return "place timed out\""""
CAM = """local mid = workspace:GetAttribute("RobberLookMid"); local ground = workspace:GetAttribute("RobberLookGround")
if not mid then return "no crew centre" end
local flat = Vector3.new(mid.X, ground, mid.Z)
local away = Vector3.new(1, 0, 0.35).Unit -- off the camp's open side
local eye = flat + away * 22 + Vector3.new(0, 5.2, 0)
local cf = CFrame.lookAt(eye, flat + Vector3.new(0, 2.6, 0))
for _, g in game:GetService("Players").LocalPlayer.PlayerGui:GetChildren() do if g:IsA("ScreenGui") then g.Enabled = false end end
game:GetService("RunService"):UnbindFromRenderStep("RobberCam")
game:GetService("RunService"):BindToRenderStep("RobberCam", Enum.RenderPriority.Camera.Value + 2, function() workspace.CurrentCamera.CFrame = cf end)
return 'camera set at 22 studs'
"""
OLD = """local n = 0
local World = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.WorldDefinitions)
for _, m in workspace:GetDescendants() do
	if m:IsA("Model") then
		local d = m:GetAttribute("AsuraDefinition")
		if d == "GraveRobberDigger" or d == "GraveRobberCaptain" then
			local a = m:FindFirstChild("AsuraAttire"); if a then a:Destroy() end
			local def = (World.Mobs and World.Mobs[d]) or (World.Minibosses and World.Minibosses[d]) or World[d]
			local c = def and def.BodyColor or (if d == "GraveRobberDigger" then { 140, 122, 96 } else { 120, 100, 76 })
			for _, p in m:GetChildren() do
				if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" and p.Name ~= "AsuraWeapon" then p.Color = Color3.fromRGB(c[1], c[2], c[3]); p.Material = Enum.Material.SmoothPlastic end
			end
			n += 1
		end
	end
end
return "today's flat tint on " .. n"""
def still(name):
    import base64
    time.sleep(3)
    c = Client()
    try:
        c.call("screen_capture", {"studio_id": SID, "capture_id": "robber_" + name})
        for i, data in enumerate(c.images): open(os.path.join(OUT, f"{name}{'' if i == 0 else '_' + str(i)}.png"), "wb").write(base64.b64decode(data))
        note("shot_" + name, f"{len(c.images)} image(s)")
    finally: c.close()
subprocess.run(FOCUS)
note("place", luau("Server", PLACE))
time.sleep(4)
note("cam", luau("Client", CAM))
note("fps_load", load())
still("new")
note("old", luau("Server", OLD))
time.sleep(2)
still("old")
luau("Client", 'game:GetService("RunService"):UnbindFromRenderStep("RobberCam"); return "ok"')
call("start_stop_play", {"studio_id": SID, "is_start": False})
title.kill()
log["end"] = T()
json.dump(log, open(os.path.join(OUT, "take.json"), "w"), indent=1)

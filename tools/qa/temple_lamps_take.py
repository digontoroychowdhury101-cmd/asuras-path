"""The lit lamp line in Play (TempleLamps.client): stand on the temple stair, read the stair lanterns' lights with the Abbot
absent from AsuraBosses (dark) and present (lit), one still of the nearest lantern each way, then put the attribute back.
Run only while holding the studio and heavy lanes, inside the screen window. Tests the place as it is (sync first).
Usage: python tools/qa/temple_lamps_take.py  (stills and take.json in Downloads/canon_temple_lamps)"""
import base64, json, os, subprocess, sys, time
M = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(os.path.expanduser("~"), "Downloads", "canon_temple_lamps"); os.makedirs(OUT, exist_ok=True)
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
time.sleep(4)
# CharacterService.Teleport from an injected Script (a bare PivotTo is put back at spawn; execute_luau's require has no entities).
note("place", luau("Server", '''local s = Instance.new("Script"); s.Name = "CanonLampsPlace"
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
workspace:SetAttribute("CanonLampsPlace", "entity " .. tostring(id) .. " bosses " .. tostring(pl:GetAttribute("AsuraBosses")))
script:Destroy()]==]
workspace:SetAttribute("CanonLampsPlace", nil); s.Parent = game:GetService("ServerScriptService")
for _ = 1, 40 do local v = workspace:GetAttribute("CanonLampsPlace"); if v then return v end; task.wait(0.25) end
return "place timed out"'''))
time.sleep(8)
BOSSES = '''local pl = game:GetService("Players"):GetPlayers()[1]; local raw = tostring(pl:GetAttribute("AsuraBosses") or "")
local keep = {}; for id in string.gmatch(raw, "[^,%s]+") do if id ~= "GrandmasterShen" then table.insert(keep, id) end end
__ADD__
pl:SetAttribute("AsuraBosses", table.concat(keep, ",")); return pl:GetAttribute("AsuraBosses")'''
COUNT = '''local K = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.AbbotFlashback)
local node = workspace; for _, n in K.LampPath do node = node and node:FindFirstChild(n) end
if not node then return "NO TEMPLE" end
local lamps, lights, skins, dim = 0, 0, 0, 0
for _, d in node:GetDescendants() do
	if d:IsA("BasePart") and K.isLamp(d.Name) then
		lamps += 1; if d:FindFirstChild(K.LampLight) then lights += 1 end
		local sa = d:FindFirstChildOfClass("SurfaceAppearance")
		if sa then skins += 1; if sa:GetAttribute(K.TintAttribute) ~= nil then dim += 1 end end
	end
end
local r = game:GetService("Players").LocalPlayer.Character.HumanoidRootPart.Position
return string.format("lamps %d lit %d skins %d dimmed %d | root %.0f,%.0f,%.0f | clock %.2f", lamps, lights, skins, dim, r.X, r.Y, r.Z, game:GetService("Lighting").ClockTime)'''
original = luau("Server", '''return tostring(game:GetService("Players"):GetPlayers()[1]:GetAttribute("AsuraBosses"))''').strip().splitlines()[-1]
note("original", original)
note("dark_set", luau("Server", BOSSES.replace("__ADD__", "")))
time.sleep(3)
note("dark", luau("Client", COUNT))
# Camera: bound after the game's camera step (Camera + 1), on the nearest stair lantern, 24 studs off it toward the toe.
note("camera", luau("Client", '''local K = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.AbbotFlashback)
local node = workspace; for _, n in K.LampPath do node = node and node:FindFirstChild(n) end
local o = K.stage(); local toe = Vector3.new(o.X, o.Y, o.Z); local best, bd = nil, math.huge
for _, d in (node and node:GetDescendants() or {}) do
	if d:IsA("BasePart") and K.isLamp(d.Name) and (d.Position - toe).Magnitude < bd then best, bd = d, (d.Position - toe).Magnitude end
end
if not best then return "NO LAMP" end
local flat = Vector3.new(toe.X - best.Position.X, 0, toe.Z - best.Position.Z).Unit
local eye = best.Position + flat * 24 + Vector3.new(0, 4, 0); local cf = CFrame.lookAt(eye, best.Position)
for _, g in game:GetService("Players").LocalPlayer.PlayerGui:GetChildren() do if g:IsA("ScreenGui") then g.Enabled = false end end
game:GetService("RunService"):BindToRenderStep("CanonLampsCam", Enum.RenderPriority.Camera.Value + 2, function() workspace.CurrentCamera.CFrame = cf end)
return string.format("%s at %.0f studs", best.Name, bd)'''))
def still(name):
    time.sleep(3)
    c = Client()
    try:
        ok, txt = c.call("screen_capture", {"studio_id": SID, "capture_id": "lamps_" + name})
        for i, data in enumerate(c.images): open(os.path.join(OUT, f"{name}{'' if i == 0 else '_' + str(i)}.png"), "wb").write(base64.b64decode(data))
        note("shot_" + name, f"{len(c.images)} image(s)")
    finally: c.close()
still("dark")
note("lit_set", luau("Server", BOSSES.replace("__ADD__", 'table.insert(keep, "GrandmasterShen")')))
time.sleep(3)
note("lit", luau("Client", COUNT) + " | " + load())
still("lit")
back = "" if original in ("nil", "") else original
note("restore", luau("Server", f'''local pl = game:GetService("Players"):GetPlayers()[1]; pl:SetAttribute("AsuraBosses", {json.dumps(back) if back else "nil"}); return tostring(pl:GetAttribute("AsuraBosses"))'''))
time.sleep(3)
note("after", luau("Client", COUNT))
luau("Client", '''game:GetService("RunService"):UnbindFromRenderStep("CanonLampsCam"); return "ok"''')
json.dump(log, open(os.path.join(OUT, "take.json"), "w"), indent=1)
title.kill()
call("start_stop_play", {"studio_id": SID, "is_start": False})
print("done", T(), flush=True)

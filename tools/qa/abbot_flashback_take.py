"""The Abbot's flashback Play check (canon-world, 14 Dec 2026): the ghosts play at the stair toe, at what fps.
    python tools/qa/abbot_flashback_take.py
Run only while holding the studio and heavy lanes, inside the screen window. Tests the place as it is (sync first).
Play, title pass, wait for TerrainDone == TerrainTotal, then: stand at the stair toe, idle frame time over 10 s, then the
server sets the read-only attribute WorldService sets after the gate (the gate itself is tested offline), and the scene's
own camera films it while client frame time is read over 27 s. Nothing is saved.
Output: work/canon_flash/take.json and the clip."""
import base64, json, subprocess, sys, time, os
M = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); OUT = os.path.join(M, "work", "canon_flash"); os.makedirs(OUT, exist_ok=True)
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
t_ready = time.time()  # orchestrator 20 Dec: film only after terrain done + 60 s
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
PLACE = ('''local s = Instance.new("Script"); s.Name = "CanonFlashbackPlace"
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
return "place timed out"''')
note("place", luau("Server", PLACE))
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
# The flashback holds its own camera (up the stair, three-quarter view) and puts the HUD away while it plays.
HIDE = '''local n = 0
for _, d in game:GetService("Players").LocalPlayer.PlayerGui:GetDescendants() do
	if d:IsA("TextLabel") and string.find(string.upper(d.Text), "WHAT DEATH TAKES", 1, true) then
		local f = d:FindFirstAncestorWhichIsA("Frame"); if f then f.Visible = false; n += 1 end
	end
end
return "hid " .. n .. " tutorial panels (take only)"'''
note("hide", luau("Client", HIDE))
# 16 Dec: the character left the stair before the trigger (live input reached Studio) and the scene closed at once
# (Kit.Leave). The creator may be playing: if the player drifted, stop the take and report, never fight the input.
import re as _re
m = _re.search(r"(\d+) studs from the stage", luau("Client", WHERE))
if not m or int(m.group(1)) > 40:
    note("MOVED", "the player drifted off the stair before the trigger: input not ours; take stopped")
    call("start_stop_play", {"studio_id": SID, "is_start": False}); title.kill()
    json.dump(log, open(os.path.join(OUT, "take.json"), "w"), indent=1); sys.exit(3)
# 19 Dec: the take sets the attribute itself, so stage the cast as WorldService does when the player settles, and give it a moment to replicate
note("cast", luau("Server", '''local K = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.AbbotFlashback); K.stageCast()
local f = game:GetService("ReplicatedStorage"):FindFirstChild(K.CastFolder); return f and #f:GetChildren() or -1'''))
time.sleep(4)
# orchestrator 19 Dec: prove image assets load in this Studio before filming (15:18 outage loaded meshes but no maps)
note("textures", luau("Client", '''local cp, ok, bad = game:GetService("ContentProvider"), 0, 0
local cast = game:GetService("ReplicatedStorage"):FindFirstChild("AsuraFlashbackCast")
local list = {}
for _, d in (cast or workspace):GetDescendants() do if d:IsA("SurfaceAppearance") then table.insert(list, d) end; if #list >= 6 then break end end
cp:PreloadAsync(list, function(_, st) if st == Enum.AssetFetchStatus.Success then ok += 1 else bad += 1 end end)
return "maps ok " .. ok .. " failed " .. bad'''))
time.sleep(max(0, 60 - (time.time() - t_ready)))
_c = Client()
try:
    _c.call("screen_capture", {"studio_id": SID, "capture_id": "flash_texprop"})
    for _i, _d in enumerate(_c.images): open(os.path.join(OUT, "texprop.png"), "wb").write(base64.b64decode(_d))
    note("texprop", f"{len(_c.images)} image(s), a textured prop in this take")
finally: _c.close()
# rf5 (20 Dec): capture keeps ~30 s, so start it at the trigger, not 11 s early
call("video_capture", {"studio_id": SID, "datamodel_type": "Client", "is_start": True})
note("trigger", luau("Server", '''local pl = game:GetService("Players"):GetPlayers()[1]; pl:SetAttribute("AsuraFlashback", "FlashbackAbbot"); return "set"'''))
time.sleep(1)
note("where2", luau("Client", WHERE))
note("scene", luau("Client", '''local f = workspace:FindFirstChild("AsuraAbbotFlashback"); if not f then return "NO SCENE" end
local bell, models = f:FindFirstChild("BellPostL"), 0
for _, c in f:GetChildren() do if c:IsA("Model") then models += 1 end end
return string.format("children %d figures %d | post y %.1f", #f:GetChildren(), models, bell and bell.Position.Y or -1)'''))
# rf7 (20 Dec): what each ghost stands on, water and rock included (card: nobody in the water or inside the rock)
time.sleep(4)
note("ground", luau("Client", '''local f = workspace:FindFirstChild("AsuraAbbotFlashback"); if not f then return "NO SCENE" end
local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.IgnoreWater = false; rp.FilterDescendantsInstances = { f }
local out = {}
for _, m in f:GetChildren() do
	local r = m:IsA("Model") and m:FindFirstChild("HumanoidRootPart")
	if r then
		local low = math.huge
		for _, d in m:GetDescendants() do if d:IsA("BasePart") and d.Transparency < 1 then low = math.min(low, d.Position.Y - d.Size.Y / 2) end end
		local h = workspace:Raycast(r.Position + Vector3.new(0, 4, 0), Vector3.new(0, -20, 0), rp)
		table.insert(out, string.format("%s on %s/%s feet%+.1f", m.Name, h and h.Instance.Name:sub(1, 16) or "none", h and h.Material.Name or "-", h and (low - h.Position.Y) or 0))
	end
end
return table.concat(out, " | ")'''))
note("fps_scene", luau("Client", FRAMES.replace("__S__", "22")) + " | " + load())
v = call("video_capture", {"studio_id": SID, "datamodel_type": "Client", "is_start": False}); note("video", v[1][:800])
time.sleep(6)
note("after", luau("Client", '''return workspace:FindFirstChild("AsuraAbbotFlashback") and "STILL THERE" or "gone"'''))
json.dump(log, open(os.path.join(OUT, "take.json"), "w"), indent=1)
title.kill()
call("start_stop_play", {"studio_id": SID, "is_start": False})
print("done", T(), flush=True)

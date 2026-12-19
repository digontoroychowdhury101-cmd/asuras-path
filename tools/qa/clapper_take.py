"""Seventh Clapper Play film (expansion-loop, 18 Dec 2026): the 11 uploaded clips on a real player body, holding the
uploaded maul, at the glade altar.
    python tools/qa/clapper_take.py
Run only while holding the studio and heavy lanes (lane_take), inside the screen window. Play only; nothing is saved.
The weapon is Unreleased and nothing in the game binds these clips, so the take gives them to the test character by hand:
the server welds a clone of ServerStorage.AsuraAssets.AsuraWeapon_SeventhClapper to the RightHand at the carry grip, the
client stops the default Animate script and plays the clips by id from assets/animations/signature/published.json.
Output in work/clap_film: one clip of the whole sequence (walk, idle, equip, guard, guard hit, light chain, heavy, running
attack, weapon art) from a side three-quarter camera, paused stills of each clip at its windup, contact and follow-through,
and take.json (load, fps, what was found)."""
import base64, json, os, subprocess, sys, time
M = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); OUT = os.path.join(M, "work", "clap_film"); os.makedirs(OUT, exist_ok=True)
sys.path.insert(0, os.path.join(M, "tools"))
from studio_mcp import Client
PUB = json.load(open(os.path.join(M, "assets", "animations", "signature", "published.json")))["clips"]
MAN = json.load(open(os.path.join(M, "assets", "animations", "signature", "manifest.json")))["clips"]
IDS = {k.split("_", 1)[1]: v["asset_id"] for k, v in PUB.items() if k.startswith("SeventhClapper_")}
assert len(IDS) == 11, IDS
# Clips rebuilt since the upload (creator 19 Dec: the upright carry) play from the local rbxmx, registered in Play only.
LOCAL = [n for n in IDS if MAN["SeventhClapper_" + n]["sha256"] != PUB["SeventhClapper_" + n]["file_sha256"]]
import xml.etree.ElementTree as ET
def kfs_luau(name):
    """The clip's KeyframeSequence as a Luau table literal: {loop, prio, {{time, pose tree}...}}; pose = {name, cf, weight, style, dir, kids}."""
    root = ET.parse(os.path.join(M, "assets", "animations", "signature", "SeventhClapper_%s.rbxmx" % name)).getroot().find("Item")
    def props(it): return {e.get("name"): e for e in it.find("Properties")}
    def pose(it):
        pr = props(it); cf = pr["CFrame"]
        nums = ",".join("%.5g" % float(cf.find(k).text) for k in ("X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22"))
        kids = ",".join(pose(c) for c in it.findall("Item") if c.get("class") == "Pose")
        return '{"%s",{%s},%s,%s,%s,{%s}}' % (pr["Name"].text, nums, pr["Weight"].text, pr["EasingStyle"].text, pr["EasingDirection"].text, kids)
    pr = props(root)
    keys = ",".join("{%s,{%s}}" % (props(k)["Time"].text, ",".join(pose(c) for c in k.findall("Item") if c.get("class") == "Pose"))
                    for k in root.findall("Item") if k.get("class") == "Keyframe")
    return "{%s,%s,{%s}}" % (pr["Loop"].text, pr["Priority"].text, keys)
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
log = {"start": T(), "ids": IDS, "local_clips": LOCAL}
def note(k, v): log[k] = v; print(k, T(), str(v)[:600], flush=True)
FOCUS = ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", os.path.join(M, "work", "wu_anim", "focus_studio.ps1")]
state = json.loads(call("list_roblox_studios", {})[1])["studios"]
note("studio", [s for s in state if s.get("placeId") == 118614906972571])
if any(s.get("placeId") == 118614906972571 and s.get("mode") != "Edit" for s in state):
    note("stop", "Studio already in Play: not ours, leaving it (RESUME_DEC17 rule)"); raise SystemExit(2)
subprocess.run(FOCUS)
call("start_stop_play", {"studio_id": SID, "is_start": True})
title = subprocess.Popen([sys.executable, os.path.join(M, "tools", "qa", "pass_title.py"), SID, "300"], cwd=M)
PEEK = '''local p = game:GetService("ReplicatedStorage"):FindFirstChild("AsurasPath"); p = p and p:FindFirstChild("Perf")
local pl = game:GetService("Players"):GetPlayers()[1]
return tostring(p and p:GetAttribute("TerrainDone")) .. "/" .. tostring(p and p:GetAttribute("TerrainTotal")) .. "|" .. tostring(pl and pl.Character ~= nil)'''
t0, s = time.time(), ""
while time.time() - t0 < 420:
    s = luau("Server", PEEK).strip().splitlines()[-1]
    d, tot = s.split("|")[0].split("/")
    if d == tot and d != "nil" and s.endswith("true"): break
    time.sleep(3)
note("ready", s + " " + load())
for _ in range(60):  # the title sky lives on the client
    ts = luau("Client", '''return game:GetService("Lighting"):FindFirstChild("AsuraTitleSky") and "TITLE UP" or "title gone"''')
    if "TITLE UP" not in ts: break
    time.sleep(2)
note("title", ts)
time.sleep(5)
# Stand at the glade altar's spawn facing the road, and put the maul in the right hand at the carry grip.
note("arm", luau("Server", '''local O = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld)
local a = O.Altars.Altar_MonasteryGate.Spawn; local b = O.Altars.Altar_BellTerrace.Placement
local pl = game:GetService("Players"):GetPlayers()[1]; local ch = pl.Character
pcall(pl.RequestStreamAroundAsync, pl, Vector3.new(a.X, a.Y, a.Z), 8)
ch:PivotTo(CFrame.lookAt(Vector3.new(a.X, a.Y + 1, a.Z), Vector3.new(b.X, a.Y + 1, b.Z)))
local lib = game:GetService("ServerStorage"):FindFirstChild("AsuraAssets")
local src = lib and lib:FindFirstChild("AsuraWeapon_SeventhClapper")
if not src then return "NO MODEL in ServerStorage.AsuraAssets" end
local hand = ch:FindFirstChild("RightHand"); if not hand then return "NO RightHand" end
local w = src:Clone(); w.Name = "ClapperTake"
for _, p in w:GetDescendants() do
	if p:IsA("BasePart") then p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, false, true end
end
w:PivotTo(hand.CFrame * CFrame.new(0, -0.158, -2.35)) -- the carry grip (SeventhClapper-carry.json weld_RightHand)
local n = 0
for _, p in w:GetDescendants() do
	if p:IsA("BasePart") then local c = Instance.new("WeldConstraint"); c.Part0, c.Part1 = hand, p; c.Parent = p; n += 1 end
end
w.Parent = ch
return "armed, " .. n .. " parts welded; rig " .. ch:FindFirstChildOfClass("Humanoid").RigType.Name'''))
time.sleep(2)
note("hide", luau("Client", '''local n = 0
for _, d in game:GetService("Players").LocalPlayer.PlayerGui:GetDescendants() do
	if d:IsA("TextLabel") and string.find(string.upper(d.Text), "WHAT DEATH TAKES", 1, true) then
		local f = d:FindFirstAncestorWhichIsA("Frame"); if f then f.Visible = false; n += 1 end
	end
end
return "hid " .. n .. " tutorial panels (take only)"'''))
# Client: stop Animate, load the 11 tracks, hold a side three-quarter camera on the body (2.0 studs over the root, 15 out).
SETUP = '''local ch = game:GetService("Players").LocalPlayer.Character
local an = ch:FindFirstChild("Animate"); if an then an.Disabled = true end
local animator = ch:FindFirstChildOfClass("Humanoid"):FindFirstChildOfClass("Animator")
for _, t in animator:GetPlayingAnimationTracks() do t:Stop(0) end
_G.ClapTracks = {}
local ok = 0
local ids = game:GetService("HttpService"):JSONDecode([[__IDS__]])
local function pose(p, parent)
	local o = Instance.new("Pose"); o.Name = p[1]; o.CFrame = CFrame.new(table.unpack(p[2])); o.Weight = p[3]
	o.EasingStyle, o.EasingDirection = p[4], p[5]
	for _, c in p[6] do pose(c, o) end
	o.Parent = parent
end
for name, d in ({__LOCAL__}) do -- rebuilt clips, not uploaded: registered for this Play only
	local s = Instance.new("KeyframeSequence"); s.Name = "SeventhClapper_" .. name; s.Loop = d[1]; s.Priority = d[2]
	for _, k in d[3] do
		local kf = Instance.new("Keyframe"); kf.Time = k[1]
		for _, p in k[2] do pose(p, kf) end
		kf.Parent = s
	end
	ids[name] = game:GetService("KeyframeSequenceProvider"):RegisterKeyframeSequence(s)
end
for name, id in ids do
	local a = Instance.new("Animation"); a.AnimationId = id
	local t = animator:LoadAnimation(a); _G.ClapTracks[name] = t
	local t0 = os.clock(); while t.Length == 0 and os.clock() - t0 < 5 do task.wait() end
	if t.Length > 0 then ok += 1 end
end
local cam = workspace.CurrentCamera; cam.CameraType = Enum.CameraType.Scriptable
local root = ch.HumanoidRootPart
if _G.ClapCam then _G.ClapCam:Disconnect() end
_G.ClapCam = game:GetService("RunService").RenderStepped:Connect(function()
	local r = root.CFrame
	cam.CFrame = CFrame.lookAt(r.Position + r.RightVector * 13 + r.LookVector * 7 + Vector3.new(0, 2.5, 0), r.Position + Vector3.new(0, 0.6, 0))
end)
return ok .. "/11 tracks loaded; weapon " .. tostring(ch:FindFirstChild("ClapperTake") ~= nil)'''.replace("__IDS__", json.dumps(IDS)).replace("__LOCAL__", ",".join("%s=%s" % (n, kfs_luau(n)) for n in LOCAL))
note("setup", luau("Client", SETUP))
subprocess.run(FOCUS)
FRAMES = '''local R = game:GetService("RunService"); local n, worst, t0 = 0, 0, os.clock(); local last = t0
local c = R.RenderStepped:Connect(function() local now = os.clock(); worst = math.max(worst, now - last); last = now; n += 1 end)
task.wait(5); c:Disconnect(); local el = os.clock() - t0
return string.format("fps %.1f worst %.1f ms over %.0f s", n / el, worst * 1000, el)'''
note("fps_idle", luau("Client", FRAMES) + " | " + load())
# The film: one pass through the set, ~17 s, inside video_capture's first 30 s.
SEQ = '''local T = _G.ClapTracks; local h = game:GetService("Players").LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
local cur
local function play(name, hold, fade)
	if cur and cur ~= T[name] then cur:Stop(fade or 0.12) end
	cur = T[name]; cur:Play(fade or 0.12); task.wait(hold or cur.Length)
end
local fwd = h.Parent.HumanoidRootPart.CFrame.LookVector
h:Move(fwd); play("Move", 4.0); h:Move(Vector3.zero)
play("Idle", 2.0); h:Move(-fwd); play("Move", 2.4); h:Move(Vector3.zero); play("Idle", 1.2); play("Equip"); play("Guard", 1.0); play("GuardImpact"); play("Guard", 0.6)
play("Light1"); play("Light2", nil, 0.05); play("Light3", nil, 0.05); play("Idle", 0.8)
play("Heavy"); play("Idle", 0.8)
h:Move(fwd); play("Move", 1.2); play("Running"); h:Move(Vector3.zero); play("Idle", 0.8)
play("WeaponArt"); play("Idle", 1.0)
return "sequence done"'''
call("video_capture", {"studio_id": SID, "datamodel_type": "Client", "is_start": True})
note("sequence", luau("Client", SEQ))
v = call("video_capture", {"studio_id": SID, "datamodel_type": "Client", "is_start": False}); note("video", v[1][:600])
# Paused stills: windup, contact and follow-through of each strike; two of each stance.
POSE = '''local T = _G.ClapTracks; for _, t in T do t:Stop(0) end
local t = T["__N__"]; t:Play(0); t:AdjustSpeed(0); t.TimePosition = __P__; task.wait(0.25)
return string.format("%s at %.3f", "__N__", t.TimePosition)'''
def still(name):
    c = Client()
    try:
        c.call("screen_capture", {"studio_id": SID, "capture_id": "clap_" + name})
        for i, data in enumerate(c.images): open(os.path.join(OUT, f"{name}{'' if i == 0 else '_' + str(i)}.png"), "wb").write(base64.b64decode(data))
    finally: c.close()
for clip in ("Light1", "Light2", "Light3", "Heavy", "Running", "WeaponArt", "Equip", "Guard", "Idle", "Move", "GuardImpact"):
    L, cts = MAN["SeventhClapper_" + clip]["length"], MAN["SeventhClapper_" + clip]["contacts"]
    pts = ([cts[0] * 0.55, cts[0], min(L * 0.97, cts[0] + 0.15)] if cts else [L * 0.3, L * 0.75])
    for k, p in enumerate(pts):
        note(f"pose_{clip}_{k}", luau("Client", POSE.replace("__N__", clip).replace("__P__", "%.4f" % p)))
        still(f"{clip}_{k}")
luau("Client", '''if _G.ClapCam then _G.ClapCam:Disconnect() end; workspace.CurrentCamera.CameraType = Enum.CameraType.Custom; return "cam back"''')
json.dump(log, open(os.path.join(OUT, "take.json"), "w"), indent=1)
title.kill()
call("start_stop_play", {"studio_id": SID, "is_start": False})
print("done", T(), flush=True)

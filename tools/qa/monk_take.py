"""Films of the Oath-Bound Monk (Combat, 23 Dec 2026).
    PYTHONUTF8=1 python3 tools/qa/monk_take.py [--dry] [--own-camera] [--at COMMIT] [clip ...]
Run only through the job queue (work/orch_v/queue/README.md), once the branch is landed and synced: the trial Monks need its
scripts in the open place, and it stops if they are not the ones of COMMIT (the shared branch as last fetched). Nothing is saved: everything here is made in Play. About 10 minutes for every clip.
Each clip is under 29 s: new_lights (one button, mashed), deflect, dodge, heavy (into the long hand, and
through the listening hand), under (a light under the reaching hand), hands (the deflect clip with the marker and the words on
the plate hidden: can a watcher still name each blow before it lands?), pair (two, mixed answers, with the client's frame
times), behind (two swordsmen strike a player whose back is turned: do the marks at the screen's edge show?). --dry does all of it but the recording.
The clips are shot from further off through a long lens, 55 to 85 degrees off the line between the two, wherever the low
sun lights him from behind, with nothing on screen but his damage bar. "behind" and "own" (the deflect fight again) are seen
through the game's own camera; --own-camera shoots every clip that way. A clip where less than 60% of him shows within 6 studs is marked void and the next one is shot. take.json, beside the clips, holds each clip's tally, whether the Monk was in
frame, and the load. Player feel's clips show before their upload if its tools/qa/tell_clips.py is in the checkout."""
import json, os, re, subprocess, sys, threading, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from film_preflight import TARGET, Take

CLIPS = {  # name: (what rises, the pilot's answer, seconds)
    "deflect": ("new", "Deflect", 22), "dodge": ("new", "Dodge", 22),
    "heavy": ("new", "Heavy", 22), "under": ("new", "Under", 24),
    "hands": ("new", "Deflect", 22), "pair": ("two", "Mixed", 24), "behind": ("rear", "", 16), "own": ("new", "Deflect", 22),
    "knee": ("new", "Knee", 18),  # his flying knee, square from the side: at a player running away, then at one standing close
    "new_lights": ("new", "LightsOnly", 20),  # last: here the player may fall
}
GAME_CAMERA = ("behind", "own")  # through the camera the player has
ARGS = sys.argv[1:]
DRY = "--dry" in ARGS
OWN_CAMERA = "--own-camera" in ARGS
AT = ARGS.pop(ARGS.index("--at") + 1) if "--at" in ARGS else "origin/ux/onboarding-overhaul"
WANTED = [a for a in ARGS if not a.startswith("--")] or list(CLIPS)
assert all(name in CLIPS for name in WANTED), "clips: " + ", ".join(CLIPS)
if stray := [a for a in ARGS if a.startswith("--") and a not in ("--dry", "--own-camera")]:
    raise SystemExit(f"{' '.join(stray)}: only --at COMMIT, --dry and --own-camera are known")
if "ASURA_TICKET" not in os.environ:  # 24 Dec: a stray --help started a take beside another chat's film
    raise SystemExit("through the job queue only: tools/job_queue.py add --kind film ...")
CLEAR = 60  # percent of him in view within 6 studs, or the clip is void
RISE = 3  # the camera is rolling before he rises, so the clip opens on an empty yard


# A number for each script the trial lives in, worked out alike here and in the place: an older Monk is never filmed as this one.
OURS = {"FoeTactics": "src/shared/FoeTactics.luau", "FoeTrial": "src/server/Services/FoeTrial.luau", "CameraController": "src/client/Controllers/CameraController.luau"}
SUMS = """local out = {}
for _, name in { "FoeTactics", "FoeTrial", "CameraController" } do
	local s = game:GetService("ServerScriptService"):FindFirstChild(name, true) or game:GetService("ReplicatedStorage"):FindFirstChild(name, true) or game:GetService("StarterPlayer"):FindFirstChild(name, true)
	local text, n = if s then string.gsub(string.gsub(s.Source, "\\r", ""), "%s+$", "") else "", 0
	for i = 1, #text do n = (n * 31 + string.byte(text, i)) % 1000000007 end
	table.insert(out, name .. "=" .. string.format("%d", n))
end
return table.concat(out, " ")"""


def sums(commit):
    out = []
    for name, path in OURS.items():
        text = subprocess.run(["git", "show", f"{commit}:{path}"], capture_output=True, check=True, cwd=os.path.dirname(os.path.abspath(__file__)) + "/../..").stdout
        n = 0
        for byte in text.replace(b"\r", b"").rstrip():
            n = (n * 31 + byte) % 1000000007
        out.append(f"{name}={n}")
    return " ".join(out)


FRAMES = """local run, times, last = game:GetService("RunService"), {}, os.clock()
local c = run.RenderStepped:Connect(function() local t = os.clock(); table.insert(times, (t - last) * 1000); last = t end)
task.wait(6); c:Disconnect(); table.sort(times)
local n = #times
if n < 10 then return "too few frames" end
return string.format("fps %.0f  p50 %.1f ms  p95 %.1f ms  worst %.1f ms", n / 6, times[math.ceil(n * 0.5)], times[math.ceil(n * 0.95)], times[n])"""
# Flat, open ground in the Golden Ravine (the forest road gets the deep wood's fog and grey, meadow or not); the foes that live there stand down for this Play, so only the trial's Monks fight.
STAGE = """local C = require(game:GetService("ServerScriptService"):FindFirstChild("CharacterService", true))
local W = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.WorldDefinitions)
local p = W.spawnById("Go02_B").Placement
workspace:SetAttribute("MonkStage", Vector3.new(p.X, p.Y, p.Z))
local sun = game:GetService("Lighting"):GetSunDirection() * Vector3.new(1, 0, 1)
workspace:SetAttribute("MonkFrom", if sun.Magnitude > 0.05 then sun.Unit else Vector3.zAxis) -- he starts with the sun at his back
local s = Instance.new("Script"); s.Name = "MonkStage"
s.Source = [==[local C = require(game:GetService("ServerScriptService"):FindFirstChild("CharacterService", true))
local AI = require(game:GetService("ServerScriptService"):FindFirstChild("AIService", true))
local at = workspace:GetAttribute("MonkStage")
local player = game:GetService("Players"):GetPlayers()[1]
pcall(player.RequestStreamAroundAsync, player, at, 8)
local function place()
	local me = C.GetEntityByModel(player.Character)
	local stains = workspace:FindFirstChild("Bloodstains", true) -- a player who fell in an earlier clip leaves one
	if stains then stains:ClearAllChildren() end
	if me then C.Teleport(me, CFrame.lookAlong(at + Vector3.new(0, 3, 0) + workspace:GetAttribute("MonkFrom") * 16, -workspace:GetAttribute("MonkFrom"))) end
end
place()
workspace:GetAttributeChangedSignal("MonkClip"):Connect(place)
workspace:GetAttributeChangedSignal("RearLook"):Connect(function() -- the player looks this way, and two swordsmen rise behind the camera
	local look = workspace:GetAttribute("RearLook")
	if not look then return end
	local me = C.GetEntityByModel(player.Character)
	local from = C.GetEntity(me).Root.Position
	C.Teleport(me, CFrame.lookAlong(from, look))
	for _, side in { -5, 5 } do
		AI.SpawnTrial("CursedSwordsman", CFrame.lookAlong(from - look * 15 + look:Cross(Vector3.yAxis) * side, look), REAR"Rear Foe")
	end
	while workspace:GetAttribute("RearLook") do
		if C.GetEntity(me).Fighter.ActiveHP < 50 then C.RestoreFighter(me) end -- he stands there and takes it
		task.wait(0.1)
	end
end)
while true do
	for id, e in C.Entities() do
		local name = e.Model.Name
		local trial = (name == "Monk" or name == "New Monk") and workspace:GetAttribute("AsuraFoeTrial") ~= "" or name == "Rear Foe" and workspace:GetAttribute("RearLook") ~= nil
		if e.Kind == "Enemy" and not trial and (e.Root.Position - at).Magnitude < 120 then C.DespawnEnemy(id) end -- between clips the last trial Monk goes too
	end
	task.wait(1)
end]==]
s.Parent = game:GetService("ServerScriptService"); return "staged"
"""

# Moves the warning ring, its word and the stance word out of the picture, on every plate built in the next N seconds.
BARE = """local gui, stop = game:GetService("Players").LocalPlayer.PlayerGui, os.clock() + %d
task.spawn(function()
	while os.clock() < stop do
		for _, b in gui:GetDescendants() do
			if b:IsA("BillboardGui") and b.Name == "EnemyPlate" then
				for _, c in b:GetChildren() do
					if c:IsA("GuiObject") and (c.Name == "Open" or c.Position.Y.Offset == 17) then c.Position = UDim2.fromScale(0, 50) end
				end
			end
		end
		task.wait()
	end
end)
return "bare" """
# The film's camera, laid over the game's own each frame until the next clip takes it down.
CAMERA = """local run, own, lighting = game:GetService("RunService"), game:GetService("Players").LocalPlayer.Character, game:GetService("Lighting")
pcall(run.UnbindFromRenderStep, run, "MonkFilm")
workspace:SetAttribute("MonkSeen", nil)
if not %s then return "the game's own" end
local folder, foe, turn, yaw, shot, look = nil, nil, 55, nil, nil, 0
local LENS = 30 -- a long lens from further off, so he is as large as the player and not half as large
local thread = workspace:FindFirstChild("AsuraFateThread", true) -- the line that shows the road
if thread then thread.Parent = nil end
local gui = game:GetService("Players").LocalPlayer.PlayerGui
local world = workspace:FindFirstChild("AsurasPath")
local function bare() -- no words: only his damage bar stays, and no old stain of the player's own
	local stains = world and world:FindFirstChild("Bloodstains")
	if stains then stains:ClearAllChildren() end
	for _, g in gui:GetChildren() do
		if g.Name == "AsuraHUD" then
			for _, c in g:GetChildren() do if c:IsA("GuiObject") and c.Name ~= "TargetPlate" then c.Visible = false end end
		elseif g:IsA("ScreenGui") and g:FindFirstChildWhichIsA("TextLabel", true) then
			g.Enabled = false
		end
	end
end
local params = RaycastParams.new(); params.FilterDescendantsInstances = { own }
run:BindToRenderStep("MonkFilm", Enum.RenderPriority.Last.Value, function(dt)
	look -= dt
	bare()
	if not folder and look <= 0 then
		look = 0.25
		for _, m in workspace:GetDescendants() do
			if m:IsA("Model") and (m.Name == "New Monk" or m.Name == "Monk") and m.PrimaryPart then folder = m.Parent; break end
		end
	end
	if not folder then return end
	local body = own:FindFirstChildOfClass("Humanoid")
	if not own.PrimaryPart or not body or body.Health <= 0 then -- the player has fallen: the picture holds, not the empty road he wakes on
		if shot then workspace.CurrentCamera.CFrame, workspace.CurrentCamera.FieldOfView = shot, LENS end
		return
	end
	local at, near = own.PrimaryPart.Position, 40
	foe = nil
	for _, m in folder:GetChildren() do
		if (m.Name == "New Monk" or m.Name == "Monk") and m.PrimaryPart and m:GetAttribute("AsuraDissolve") == nil and (m.PrimaryPart.Position - at).Magnitude < near then foe, near = m, (m.PrimaryPart.Position - at).Magnitude end
	end
	if not foe then if shot then workspace.CurrentCamera.CFrame, workspace.CurrentCamera.FieldOfView = shot, LENS end return end -- he has fallen: the picture holds
	local line = (foe.PrimaryPart.Position - at) * Vector3.new(1, 0, 1)
	if line.Magnitude < 0.1 then return end
	local along, sun = math.atan2(line.X, line.Z), lighting:GetSunDirection()
	-- From the player's side to square on the two: the angle nearest to the low sun 50 degrees off the lens and beyond him, so its light
	-- draws his edge. His new body is grey on grey, and with the sun behind the lens he went into the ground.
	local function glare(d) local a = along + math.rad(d) return math.abs(math.sin(a) * sun.X + math.cos(a) * sun.Z - 0.6) + (math.abs(d) - 55) * 0.01 end
	if workspace:GetAttribute("MonkClip") == "knee" and math.abs(turn) ~= 85 then turn = 85 end
	for _, d in if workspace:GetAttribute("MonkClip") == "knee" then { -85, 85 } else { -85, -70, -55, 55, 70, 85 } do if glare(d) < glare(turn) - 0.35 then turn = d end end
	local want = along + math.rad(turn)
	yaw = if yaw then yaw + math.atan2(math.sin(want - yaw), math.cos(want - yaw)) * math.min(1, dt * 4) else want
	local middle = (at + foe.PrimaryPart.Position) * 0.5 - Vector3.new(0, 0.2, 0)
	local lens = middle - Vector3.new(math.sin(yaw), 0, math.cos(yaw)) * (13.5 + near * 0.5) + Vector3.new(0, 2.4, 0)
	params.FilterDescendantsInstances = { own, folder }
	local hit = workspace:Raycast(middle, lens - middle, params)
	if hit then lens = hit.Position + (middle - lens).Unit * 0.5 end
	shot = CFrame.lookAt(lens, middle)
	workspace.CurrentCamera.CFrame, workspace.CurrentCamera.FieldOfView = shot, LENS
end)
return "the film's" """
# How much of the nearest Monk the player's own body leaves in view, on seven points of him, near (his fists reach) and far.
SEEN = """local own, stop = game:GetService("Players").LocalPlayer.Character, os.clock() + %d
local params = RaycastParams.new(); params.FilterType = Enum.RaycastFilterType.Include; params.FilterDescendantsInstances = { own }
local function hidden(at) local from = workspace.CurrentCamera.CFrame.Position return workspace:Raycast(from, at - from, params) ~= nil end
if not hidden(own.Head.Position) then workspace:SetAttribute("MonkSeen", "cannot judge: the rays miss the player") return "blind" end
local n, seen, lost, bodies = { 0, 0 }, { 0, 0 }, { 0, 0 }, workspace:WaitForChild("AsurasPath"):WaitForChild("Entities")
task.spawn(function()
	while os.clock() < stop do
		local foe, gap = nil, 40
		for _, m in bodies:GetChildren() do
			if (m.Name == "New Monk" or m.Name == "Monk") and m.PrimaryPart and m:GetAttribute("AsuraDissolve") == nil then -- standing ones only
				local d = (m.PrimaryPart.Position - own.PrimaryPart.Position).Magnitude
				if d < gap then foe, gap = m, d end
			end
		end
		for _ = 1, 10 do
			if not foe or not foe.PrimaryPart then break end
			local k, points, open = if (foe.PrimaryPart.Position - own.PrimaryPart.Position).Magnitude < 6 then 1 else 2, 0, 0
			for _, name in { "Head", "UpperTorso", "LowerTorso", "LeftHand", "RightHand", "LeftFoot", "RightFoot" } do
				local part = foe:FindFirstChild(name)
				if part then points += 1; if not hidden(part.Position) then open += 1 end end
			end
			if points > 0 then n[k] += 1; seen[k] += open / points; if open == 0 then lost[k] += 1 end end
			task.wait(0.05)
		end
		task.wait()
	end
	local out = {}
	for k, where in { "within 6 studs", "further off" } do
		table.insert(out, if n[k] == 0 then where .. ": never" else string.format("%%s: %%.0f%%%% of him in view, all of him hidden %%.0f%%%% of the time (%%d looks)", where, 100 * seen[k] / n[k], 100 * lost[k] / n[k], n[k]))
	end
	workspace:SetAttribute("MonkSeen", table.concat(out, "; "))
end)
return "looking" """
LOOK = 'local l = workspace.CurrentCamera.CFrame.LookVector return string.format("%.3f, 0, %.3f", l.X, l.Z)'
MARKS = """local gui, stop, frames, most = game:GetService("Players").LocalPlayer.PlayerGui, os.clock() + 10, 0, 0
while os.clock() < stop do
	local n = 0
	for _, m in gui:GetDescendants() do if m.Name == "EdgeMark" and m.Visible then n += 1 end end
	if n > 0 then frames += 1 end
	most = math.max(most, n)
	task.wait()
end
return frames .. " frames with a mark, " .. most .. " at once" """


def attr(take, name, value):
    take.luau(f'workspace:SetAttribute("{name}", {json.dumps(value)}) return "ok"', "Server")


def fight(take, name, row):
    """Raises the Monk, locks on and starts the pilot while film() records."""
    rises, answer, seconds = CLIPS[name]
    if name == "hands":
        row["bare"] = take.luau(BARE % (seconds + RISE))
    time.sleep(RISE)
    if rises == "rear":
        take.luau(f'workspace:SetAttribute("RearLook", Vector3.new({take.luau(LOOK)}).Unit) return "ok"', "Server")
        row["marks"] = take.luau(MARKS)
        return
    take.luau(SEEN % seconds)  # before he rises: a short fight can end before a later call starts looking
    attr(take, "MonkPilot", answer)  # first, so the opening blow is answered too
    attr(take, "AsuraFoeTrial", "one" if rises == "new" and not BOTH else rises)
    time.sleep(1)
    take.tool("user_keyboard_input", datamodel_type="Client", actions=[{"action": "keyPress", "key_code": "X"}])  # lock on
    who = "New Monk" if BOTH else "Monk"
    row["target"] = take.luau(TARGET % (who, who))
    if name == "pair":
        row["frames"] = take.luau(FRAMES)


with Take() as take:
    log = {}
    if "ok" not in take.luau('local s = game:GetService("ServerScriptService"):FindFirstChild("FoeTrial", true) return s and "ok" or "missing"', "Server"):
        raise SystemExit("this place has no FoeTrial yet: land and sync the branch first")
    want, have = sums(AT), take.luau(SUMS, "Server")
    take.note("scripts", have)
    if want not in have:
        raise SystemExit(f"the place holds another version of the trial than {AT}: {have}, not {want}")
    # Places before landing 3 still hold the old Monk too, and another word and another name for this one.
    BOTH = "yes" in take.luau('return string.find(game:GetService("ServerScriptService"):FindFirstChild("FoeTrial", true).Source, "/monk new", 1, true) and "yes" or "no"', "Server")
    staged = take.luau(STAGE.replace("REAR", "false, " if BOTH else ""), "Server")
    take.note("stage", staged)
    if staged != "staged":
        raise SystemExit("no stage: every clip would be shot in the wrong place")
    take.inject(os.path.join(os.path.dirname(os.path.abspath(__file__)), "MonkPilot.server.luau"))
    try:
        from tell_clips import scripts
        for clip, code in scripts():
            take.note(clip, take.luau(code)[:120])
    except ImportError:
        take.note("tell_clips", "not here: the Monk wears his live clips")
    time.sleep(20)  # the yard streams in round the player
    for name in WANTED:
        seconds, row = CLIPS[name][2] + RISE, {}
        act = None
        try:
            attr(take, "MonkPilot", "")
            attr(take, "AsuraFoeTrial", "")
            take.luau('workspace:SetAttribute("AsuraWorldEpoch", workspace:GetServerTimeNow() - 172) return "ok"', "Server")  # a game day is 30 minutes: every clip starts at 16:48, the sun low and the sky clear
            row["camera"] = take.luau(CAMERA % ("false" if OWN_CAMERA or name in GAME_CAMERA else "true"))
            take.luau('workspace:SetAttribute("RearLook", nil) return "ok"', "Server")
            # back to the stage, facing where the game's camera looks, or the lock in "own" may find nobody
            take.luau(f'workspace:SetAttribute("MonkFrom", -Vector3.new({take.luau(LOOK)}).Unit) workspace:SetAttribute("MonkClip", "{name}") return "ok"', "Server")
            act = threading.Thread(target=fight, args=(take, name, row))
            act.start()
            if DRY:
                time.sleep(seconds)
            else:
                row["video"] = str(take.film(name, seconds))
            act.join()
            row["seen"] = take.luau('local t = os.clock() while workspace:GetAttribute("MonkSeen") == nil and os.clock() - t < %d do task.wait(0.1) end return tostring(workspace:GetAttribute("MonkSeen"))' % (0 if name == "behind" else 15))
            row["tally"] = take.luau('return tostring(workspace:GetAttribute("MonkTally"))', "Server")
            near = re.search(r"within 6 studs: (\d+)%", row["seen"])
            if name != "behind" and not (near and int(near[1]) >= CLEAR):
                row["void"] = "he is covered, or was never near"
            row["log"] = take.luau('return tostring(workspace:GetAttribute("MonkLog"))', "Server").splitlines()
        except (Exception, SystemExit) as why:  # a bad clip costs only itself
            row["void"] = f"{type(why).__name__}: {why}"[:300]
            if act:
                act.join(60)
        log[name] = row
        take.note(name, {k: v for k, v in row.items() if k != "log"})
        take.out.mkdir(parents=True, exist_ok=True)
        (take.out / "take.json").write_text(json.dumps(log, indent=1), encoding="utf-8")
    bad = [f"{name} ({row['void']})" for name, row in log.items() if "void" in row]
    print(f"{len(log) - len(bad)} of {len(log)} clips are good" + ("; not good: " + "; ".join(bad) if bad else ""))
    if len(bad) == len(log):
        raise SystemExit("no clip is good")

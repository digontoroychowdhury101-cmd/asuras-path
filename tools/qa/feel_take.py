"""How the player moves and hits, filmed from the player's own camera with real key presses (Player feel, 24 Dec 2026).
    PYTHONUTF8=1 python tools/qa/feel_take.py LABEL [--clips] [scene ...]     # through tools/job_queue.py only, kind film
Scenes: moving (run, sprint, turns, stop, jump, no foe), sword, fists, daggers (four lights, heavy, art on a standing foe),
circling (locked on: sideways, back, dash, back in), finish (two deathblows on a foe whose posture is broken: he lives through the
first, the second kills him), mastered (one finishing blow with the weapon mastered: its slow shot), snare and launch (the Chain Scythe's and the Twin Daggers' heavies, twice each), glide (two boss shots of a phase's length, locked and
standing, then unlocked and walking: how the view comes home), overhead (locked on a foe held 15 to 42 studs up, near and far), bulwark (his body, no fight of his own, walks round the player's
back twice with his hammer going: locked on the other foe, then on nobody). Each is filmed with the live clips; --clips films the striking scenes again with
this checkout's clips that wait for an upload (registered for this Play only). Run it once before a branch lands and once
after, with another LABEL, for old beside new. Nothing is saved or uploaded. feel.json holds the frame time of each film."""
import json, sys, threading, time
from pathlib import Path
from film_preflight import Refused, Take
from tell_clips import _tool

ROOT = Path(__file__).resolve().parents[2]
SETS = {"sword": ("Jian", "jian", ["Jian_L1", "Jian_L2", "Jian_L3", "Jian_L4"]),
        "fists": ("Unarmed", "families", ["Unarmed_" + k for k in ("Light1", "Light2", "Light3", "Light4", "Heavy", "WeaponArt")]),
        "daggers": ("TwinDaggers", "families", ["TwinDaggers_" + k for k in ("Light1", "Light2", "Light3", "Light4", "Heavy", "WeaponArt")]),
        "scythe": ("ChainScythe", "families", ["ChainScythe_" + k for k in ("Light1", "Light2", "Light3", "Heavy", "WeaponArt")]),
        "finish": ("Jian", "families", ["Fighter_DeathblowAttacker", "Fighter_DeathblowVictim"])}
down, up, press = (lambda k, a=a: {"action": a, "key_code": k} for a in ("keyDown", "keyUp", "keyPress"))
wait = lambda s: {"action": "wait", "wait_time_ms": int(s * 1000)}
MOVING = [down("W"), wait(1.6), press("CapsLock"), wait(1.6), down("D"), up("W"), wait(1.0), down("S"), up("D"), wait(1.0), up("S"), wait(0.9),
          down("A"), wait(0.8), press("Space"), wait(1.4), up("A"), wait(0.6), press("CapsLock"), down("W"), wait(1.2), up("W"), wait(0.8)]
CIRCLING = [press("X"), wait(0.8), down("A"), wait(1.4), up("A"), down("D"), wait(1.4), up("D"), down("S"), wait(1.0), press("Q"), wait(0.7), up("S"),
            down("W"), wait(0.9), up("W"), wait(0.6)]
# Every way he moves, from behind and from the side: walk (the stage holds his pace for 14 studs), run, sprint, stop, a jump on the
# spot, a run to the side into a slide, a gentle stop, a running jump.
LEGS = [down("W"), wait(3.0), press("CapsLock"), wait(1.2), press("CapsLock"), up("W"), wait(1.0), press("Space"), wait(1.7),
        down("D"), wait(1.0), down("C"), wait(0.8), up("C"), wait(0.5), up("D"), wait(1.0), down("A"), wait(0.7), press("Space"), wait(1.1), up("A"), wait(0.8)]
# A foe who stands still: one dodge to each side, then two the same way at once.
DODGES = [press("X"), wait(1.2), down("A"), wait(0.1), press("Q"), wait(0.4), up("A"), wait(1.4), down("D"), wait(0.1), press("Q"), wait(0.4), up("D"), wait(1.4),
          down("A"), wait(0.1), press("Q"), wait(0.8), press("Q"), wait(0.4), up("A"), wait(1.4)]
HEAVIES = {"snare": "ChainScythe", "launch": "TwinDaggers"}
SECONDS = {"moving": 17, "circling": 17, "legs": 17, "dodge": 15, "finish": 17, "mastered": 13, "snare": 17, "launch": 17, "glide": 17, "overhead": 17}  # the rest 27; the frame times need 15
# A bright paved floor in the open air, 200 studs over where the player stands: the same for every film, and nothing in the way.
# Its middle is workspace's FilmFloor. Two tones every 8 studs, so a sliding foot shows.
FLOOR = """if workspace:GetAttribute("FilmFloor") then return "floor there" end
local player = game:GetService("Players"):GetPlayers()[1]
local at = player.Character.HumanoidRootPart.Position + Vector3.new(0, 200, 0)
local m = Instance.new("Model"); m.Name = "FilmFloor"; m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
for x = -14, 13 do for z = -8, 7 do
	local p = Instance.new("Part"); p.Anchored = true; p.Size = Vector3.new(8, 2, 8); p.Position = at + Vector3.new(x * 8 + 4, -1, z * 8 + 4)
	p.Material = Enum.Material.Slate; p.Color = if (x + z) % 2 == 0 then Color3.fromRGB(150, 146, 138) else Color3.fromRGB(128, 124, 118)
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth; p.Parent = m
end end
m.Parent = workspace; workspace:SetAttribute("FilmFloor", at); return "floor" """
# The stage is a Script, not execute_luau: only a Script gets the running CharacterService.
STAGE = """local s = Instance.new("Script"); s.Name = "FeelStage"
s.Source = [==[local C = require(game:GetService("ServerScriptService"):FindFirstChild("CharacterService", true))
local W = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.WorldDefinitions)
local at, player, foe, bull = workspace:GetAttribute("FilmFloor"), game:GetService("Players"):GetPlayers()[1], nil, nil
pcall(player.RequestStreamAroundAsync, player, at, 8)
workspace:GetAttributeChangedSignal("FeelScene"):Connect(function()
	local scene = workspace:GetAttribute("FeelScene")
	if scene == "" then return end
	if foe then C.DespawnEnemy(foe); foe = nil end
	if bull then C.DespawnEnemy(bull); bull = nil end
	local me = C.GetEntityByModel(player.Character)
	C.RestoreFighter(me)
	C.ForceWeapon(me, workspace:GetAttribute("FeelWeapon"))
	C.Teleport(me, CFrame.lookAt(at + Vector3.new(0, 3, if scene == "moving" then 22 elseif scene == "legs" then 54 elseif scene == "finish" or scene == "mastered" then 4.2 elseif scene == "snare" or scene == "glide" then 12 elseif scene == "launch" then 4.5 elseif scene == "scythe" then 9 else 5.5), at + Vector3.new(0, 3, 0)))
	if scene == "legs" then
		local e = C.GetEntity(me)
		e.Pace = 0.42
		task.spawn(function()
			while workspace:GetAttribute("FeelScene") == "legs" and e.Root.Position.Z > at.Z + 40 do task.wait() end
			e.Pace = 1
		end)
	elseif scene ~= "moving" then
		local real = scene == "finish" and W.Mobs.SaltRoadBandit -- how a foe ends is judged on a real one, not on the bare dummy
		foe = C.SpawnEnemy({ Name = "FeelFoe", Weapon = if real then real.Weapon else "Unarmed", Definition = real and real.Id or nil, Stats = real and real.Stats or nil, BodyColor = real and real.BodyColor or nil, CFrame = CFrame.lookAt(at + Vector3.new(0, 3, 0), at + Vector3.new(0, 3, 6)) })
	end
	if scene == "bulwark" then
		local twins = W.Bosses.TwinSentinels
		bull = C.SpawnEnemy({ Name = twins.Partner.Name, Weapon = twins.Partner.Weapon, Stats = twins.Partner.Stats, Definition = twins.Id, Boss = true, CFrame = CFrame.new(at + Vector3.new(14, 3, 0)) })
		local e = C.GetEntity(bull)
		require(game:GetService("ServerScriptService"):FindFirstChild("BossAppearance", true)).apply(e.Model, "IronBull", twins.Partner.Scale)
		e.Root.CFrame = CFrame.new(at + Vector3.new(14, e.Humanoid.HipHeight + e.Root.Size.Y * 0.5, 0))
		e.Root.Anchored = true
	end
	workspace:SetAttribute("FeelReady", scene .. (if scene == "moving" or scene == "legs" or foe then " ready" else " no foe"))
end)
workspace:GetAttributeChangedSignal("FeelWalk"):Connect(function() -- 6 studs off, from the player's right round their back to the left and home
	local e, began, swung = C.GetEntity(bull), os.clock(), 0
	local up = e.Root.Position.Y
	while bull and os.clock() - began < 20 do
		local t = os.clock() - began
		local turn = math.rad(60 + 240 * (1 - math.abs(1 - (t % 10) / 5)))
		local me = C.GetEntity(C.GetEntityByModel(player.Character))
		local here = Vector3.new(me.Root.Position.X, up, me.Root.Position.Z)
		local stand = here + Vector3.new(math.sin(turn), 0, -math.cos(turn)) * 6
		e.Root.CFrame = CFrame.lookAt(stand, here)
		if t - swung > 3 then swung = t; C.PushIntent(bull, "Heavy") end
		task.wait()
	end
end)
workspace:GetAttributeChangedSignal("FeelShot"):Connect(function() -- a boss shot on the foe, as a phase change sends it
	if foe then C.Cue("BossPhase", foe, { shot = 1.2, participants = { player.UserId } }) end
end)
workspace:GetAttributeChangedSignal("FeelRise"):Connect(function() -- the foe held in the air, near and far, as Skarn is
	local e = C.GetEntity(foe)
	if not e then return end
	e.Root.Anchored = true
	for _, to in { Vector3.new(0, 15, -40), Vector3.new(0, 30, -30), Vector3.new(0, 30, -12), Vector3.new(0, 42, -45) } do
		local from = e.Root.Position
		for i = 1, 30 do e.Root.CFrame = CFrame.new(from:Lerp(at + Vector3.new(0, 3, 5.5) + to, i / 30)); task.wait(1 / 30) end
		task.wait(1.6)
	end
end)
workspace:GetAttributeChangedSignal("FeelBreak"):Connect(function() -- "live" or "die": his posture breaks, and how the finish ends
	local how, e = workspace:GetAttribute("FeelBreak"), C.GetEntity(foe)
	if how == "" or not e then return end
	local f = e.Fighter
	C.GetEntity(C.GetEntityByModel(player.Character)).Fighter.SignatureFinisher = how == "master"
	e.Ordinary, f.KOProtected, f.Move = how == "die", how ~= "die", nil
	f.State, f.StateStart, f.StateEnd = "StanceBroken", C.Now(), C.Now() + 6
end)
while true do
	for id, e in C.Entities() do
		if e.Kind == "Enemy" and id ~= foe and id ~= bull and (e.Root.Position - at).Magnitude < 120 then C.DespawnEnemy(id) end
	end
	local mine = player.Character and C.GetEntityByModel(player.Character)
	if foe and mine then
		for _, id in { foe, mine } do local e = C.GetEntity(id); if e then e.Fighter.KOProtected = not e.Ordinary end end
	end
	task.wait(0.5)
end]==]
s.Parent = game:GetService("ServerScriptService"); return "staged" """
FRAMES = """local run, times, last = game:GetService("RunService"), {}, os.clock()
local c = run.RenderStepped:Connect(function() local t = os.clock(); table.insert(times, (t - last) * 1000); last = t end)
task.wait(8); c:Disconnect(); table.sort(times)
local n = #times
return if n < 10 then "too few frames" else string.format("fps %.0f  p50 %.1f ms  p95 %.1f ms  worst %.1f ms", n / 8, times[math.ceil(n * 0.5)], times[math.ceil(n * 0.95)], times[n])"""


# The Bulwark's walk, frame by frame: what each second cost, where he stood from the lens and how many of his parts were
# see-through. The see-through parts are counted ten times a second, so the counting does not become the cost.
BULWARK = """local run, own, out, last = game:GetService("RunService"), game:GetService("Players").LocalPlayer.Character, {}, os.clock()
local boss, parts = nil, {}
for _, m in workspace:GetDescendants() do if m:IsA("Model") and m:GetAttribute("AsuraBossId") or m:IsA("Model") and m.Name == "%s" then boss = m end end
if not boss then return "no boss found" end
for _, p in boss:GetDescendants() do if p:IsA("BasePart") then table.insert(parts, p) end end
local began, ms, gone, look, long, before = os.clock(), {}, 0, 0, {}, 0
local function count() local n = 0; for _, p in parts do if p.LocalTransparencyModifier > 0.02 then n += 1 end end return n end
local c = run.RenderStepped:Connect(function()
	local t = os.clock(); local took = (t - last) * 1000; table.insert(ms, took); last = t
	if t - look > 0.1 or took > 45 then look = t; before = gone; gone = count() end
	if took > 45 then -- each jump by itself: when, how long, how far he was, and whether pieces had just turned
		local lens = workspace.CurrentCamera.CFrame.Position
		table.insert(long, string.format("%%.3f s %%.0f ms %%.1f studs %%d see-through (was %%d)", t - began, took, (boss:GetPivot().Position - lens).Magnitude, gone, before))
	end
	if t - began >= #out + 1 then
		local lens, at = workspace.CurrentCamera.CFrame, boss:GetPivot().Position
		local to = lens:PointToObjectSpace(at); table.sort(ms)
		table.insert(out, string.format("%%d s: %%d frames, middle %%.0f ms, worst %%.0f ms, %%.0f studs from the lens, %%.0f degrees right of centre, %%d of %%d parts see-through", #out + 1, #ms,
			ms[math.ceil(#ms / 2)], ms[#ms], to.Magnitude, math.deg(math.atan2(to.X, -to.Z)), gone, #parts)); ms = {}
	end
end)
task.wait(19); c:Disconnect(); return table.concat(out, "\\n") .. "\\nframes over 45 ms, by the clock of this reading: " .. #long .. "\\n" .. table.concat(long, "\\n")"""

# How far and how sharply the lens moves in each frame of the two shots: a cut is one big step, a glide many small ones.
GLIDE = """local run, cam, out, began = game:GetService("RunService"), workspace.CurrentCamera, {}, os.clock()
local last, clock = cam.CFrame, os.clock()
local c = run.RenderStepped:Connect(function()
	local now, t = cam.CFrame, os.clock()
	local step, turn = (now.Position - last.Position).Magnitude, math.deg(math.acos(math.clamp(now.LookVector:Dot(last.LookVector), -1, 1)))
	if step > 0.02 or turn > 0.05 then table.insert(out, string.format("%.3f s %.0f ms %.2f studs %.2f deg", t - began, (t - clock) * 1000, step, turn)) end
	last, clock = now, t
end)
task.wait(9); c:Disconnect(); return table.concat(out, "\\n")"""

# Frame by frame while the locked view turns: how far it turned, and how far the line to the foe did.
LOCKED = """local run, cam, out, began = game:GetService("RunService"), workspace.CurrentCamera, {}, os.clock()
local me, foe = game:GetService("Players").LocalPlayer.Character.HumanoidRootPart, nil
for _, m in workspace:GetDescendants() do if m:IsA("Model") and m.Name == "FeelFoe" then foe = m end end
if not foe then return "no foe found" end
local function yaw(v) return math.deg(math.atan2(v.X, -v.Z)) end
local function apart(a, b) return (a - b + 180) % 360 - 180 end
local view, line = yaw(cam.CFrame.LookVector), yaw(foe:GetPivot().Position - me.Position)
local c = run.RenderStepped:Connect(function()
	local v, l = yaw(cam.CFrame.LookVector), yaw(foe:GetPivot().Position - me.Position)
	if math.abs(apart(v, view)) > 0.1 or math.abs(apart(l, line)) > 0.1 then
		local a, b = cam.CFrame:PointToObjectSpace(me.Position), cam.CFrame:PointToObjectSpace(foe:GetPivot().Position)
		table.insert(out, string.format("%.3f s view %+.1f line %+.1f, foe %+.0f and he %+.0f deg from the middle", os.clock() - began, apart(v, view), apart(l, line),
			math.deg(math.atan2(b.X, -b.Z)), math.deg(math.atan2(a.X, -a.Z))))
	end
	view, line = v, l
end)
task.wait(11); c:Disconnect(); return table.concat(out, "\\n")"""

# Once a second: how high the lens stands over the player's feet, and how far under and over the picture's middle he and the foe are.
OVERHEAD = """local cam, out = workspace.CurrentCamera, {}
local me = game:GetService("Players").LocalPlayer.Character.HumanoidRootPart
for _ = 1, 11 do
	local foe
	for _, m in workspace:GetDescendants() do if m:IsA("Model") and m.Name == "FeelFoe" then foe = m end end
	local a, b = cam.CFrame:PointToObjectSpace(me.Position), foe and cam.CFrame:PointToObjectSpace(foe:GetPivot().Position)
	table.insert(out, string.format("lens %.1f over his feet, he is %.0f deg under, foe %s", cam.CFrame.Position.Y - me.Position.Y + 3, math.deg(math.atan2(-a.Y, -a.Z)),
		if b then string.format("%.0f deg over", math.deg(math.atan2(b.Y, -b.Z))) else "not found"))
	task.wait(1)
end
return table.concat(out, "\\n")"""


def watch(take):
    """take.rolling is set while a film is being recorded: film() may need 3 or 12 s to bring Studio to the front first."""
    take.rolling, plain = threading.Event(), take.tool

    def tool(name, **given):
        reply = plain(name, **given)
        if name == "video_capture":
            (take.rolling.set if given.get("is_start") else take.rolling.clear)()
        return reply

    take.tool = tool


def rolling(take):
    if not take.rolling.wait(60):
        raise Refused("nothing was being recorded after 60 s")
    time.sleep(0.8)


def keys(take, actions):
    take.tool("user_keyboard_input", datamodel_type="Client", actions=actions)


def strikes(take, size):
    keys(take, [press("X"), wait(1.0)])
    clicks = [{"action": "moveTo", "x": size[0] / 2, "y": size[1] / 2}]
    for i in range(8):  # pressed as a player mashes, twice through the string: the next cut only links for a moment
        clicks += [{"action": "mouseButtonClick", "mouse_button": "left"}, wait(1.6 if i % 4 == 3 else 0.14)]
    take.tool("user_mouse_input", datamodel_type="Client", actions=clicks)
    keys(take, [press("V"), wait(1.8), press("V"), wait(1.8), press("G"), wait(2.2)])


def act(take, scene, row, size):
    rolling(take)
    if scene in SETS and scene != "finish":
        strikes(take, size)
    elif scene in HEAVIES:
        keys(take, [press("X"), wait(0.5), press("V"), wait(3.0)])
        if scene == "snare":  # out again; the launch needs him 4 to 5 studs off, so it stands still
            keys(take, [down("S"), wait(0.3), up("S"), wait(0.3)])
        keys(take, [press("V"), wait(3.0)])
    elif scene in ("finish", "mastered"):
        keys(take, [press("X"), wait(0.5)])
        for how in ("live", "die") if scene == "finish" else ("master",):
            take.luau(f'workspace:SetAttribute("FeelBreak", ""); workspace:SetAttribute("FeelBreak", "{how}") return "ok"', "Server")
            keys(take, [press("V"), wait(3.2)])  # the call itself takes about 2 s
    elif scene == "dodge":
        reading = threading.Thread(target=lambda: row.update(lens=take.luau(LOCKED)))
        reading.start()
        keys(take, DODGES)
        reading.join()
    elif scene == "overhead":
        keys(take, [press("X"), wait(0.5)])
        take.luau('workspace:SetAttribute("FeelRise", os.clock()) return "ok"', "Server")
        row["lens"] = take.luau(OVERHEAD)
    elif scene == "glide":
        reading = threading.Thread(target=lambda: row.update(lens=take.luau(GLIDE)))
        reading.start()
        for walk in (False, True):
            keys(take, [press("X"), wait(0.4)])  # locked for the first, let go for the second
            if walk:
                keys(take, [down("D"), wait(0.1)])
            take.luau('workspace:SetAttribute("FeelShot", os.clock()) return "ok"', "Server")
            time.sleep(2.4)
        keys(take, [up("D")])
        reading.join()
    elif scene == "bulwark":
        keys(take, [press("X"), wait(0.5)])  # the nearest ahead: the other foe
        take.luau('workspace:SetAttribute("FeelWalk", os.clock()) return "ok"', "Server")
        name = take.luau('return require(game:GetService("ReplicatedStorage").AsurasPath.Shared.WorldDefinitions).Bosses.TwinSentinels.Partner.Name').strip('"')
        reading = threading.Thread(target=lambda: row.update(seconds=take.luau(BULWARK % name)))
        reading.start()
        time.sleep(8)
        keys(take, [press("X")])
        reading.join()
    else:
        keys(take, {"moving": MOVING, "legs": LEGS}.get(scene, CIRCLING))
    row["state"] = take.luau('return tostring(game:GetService("Players").LocalPlayer.Character:GetAttribute("AsuraState"))')


def run(take, label, wanted=(), with_clips=False):
    wanted = list(wanted) or list(dict.fromkeys(["moving", "legs", "circling", "dodge", "finish", "mastered", "glide", "overhead", *HEAVIES, *SETS, "bulwark"]))
    assert all(s in ("moving", "legs", "circling", "dodge", "finish", "mastered", "glide", "overhead", "bulwark", *HEAVIES, *SETS) for s in wanted), "scenes: moving circling finish mastered glide overhead bulwark " + " ".join([*HEAVIES, *SETS])
    script, log = _tool("jian").script, {}
    watch(take)
    take.note("stage", take.luau(FLOOR, "Server") + ", " + take.luau(STAGE, "Server"))
    time.sleep(5)
    for clips in [False] + [True] * with_clips:
        for scene in [s for s in wanted if s in SETS or not clips]:
            weapon, folder, names = SETS.get(scene, SETS["sword"])
            weapon = HEAVIES.get(scene, weapon)
            if clips:
                for name in names:
                    got = take.luau(script(name, "register", "assets/animations/" + folder))
                    if "keyframes" not in got:
                        raise Refused(f"{name} would not register: {got[:200]}")
            take.luau(f'workspace:SetAttribute("FeelScene", ""); workspace:SetAttribute("FeelWeapon", "{weapon}"); workspace:SetAttribute("FeelScene", "{scene}") return "ok"', "Server")
            take.wait_open(f'return workspace:GetAttribute("FeelReady") == "{scene} ready"', 20)
            time.sleep(4)
            size = [float(v) for v in take.luau('local v = workspace.CurrentCamera.ViewportSize return v.X .. "," .. v.Y').strip('"').split(",")]
            name, row = f"{label}_{scene}" + ("_clips" if clips else ""), {}
            acting = threading.Thread(target=act, args=(take, scene, row, size))
            timing = threading.Thread(target=lambda: (rolling(take), row.update(frames=take.luau(FRAMES))))
            acting.start(); timing.start()
            row["video"] = str(take.film(name, SECONDS.get(scene, 27)))
            acting.join(); timing.join()
            log[name] = row
            take.note(name, row)
            (take.out / "feel.json").write_text(json.dumps(log, indent=1), encoding="utf-8")
    print("OUT", take.out)


if __name__ == "__main__":
    ARGS = [a for a in sys.argv[1:] if a != "--clips"]
    with Take() as TAKE:
        run(TAKE, ARGS[0], ARGS[1:], "--clips" in sys.argv)

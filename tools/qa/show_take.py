"""The player's moves shown to the creator on the real player in the real game: today, then new, on the same path (24 Dec 2026).
    PYTHONUTF8=1 python tools/qa/show_take.py LABEL [--clips] [--both] [scene ...] [+feel scene ...]     # tools/job_queue.py only, kind film
Scenes: moving (side-on: walk, run, sprint, hard turn back, stop, run, jump and land), moving2 (a jump on the spot, a slide, a
gentle stop), sword, fists, daggers, glaive, sabre
(from the side, 85 degrees off the line, at a standing foe, so neither body hides the blade). guard (three thrusts turned aside, then two taken on a held guard; with --clips it is filmed both ways, today's first, since
the older films lack it). Real keys, the game's own code, a bright bare floor, menus hidden. --clips
wears this checkout's clips that wait for an upload, for this Play only; it needs this branch landed, because the older game
plays a live clip over a waiting one. Run it as "today" before that, as "new --clips" after, then show_pair.py joins them.
Names after + are feel_take scenes, from the player's own camera, in the same Play. A magenta square in the top left corner
marks each frame in which he is doing something, so show_pair.py can cut out the standing still. show.json holds what played."""
import json, sys, threading, time
from pathlib import Path
import feel_take
from feel_take import ROOT, down, up, press, wait, keys
from film_preflight import Refused, Take
from tell_clips import _tool

MOVES = lambda w, ks: (w, "families", [f"{w}_{k}" for k in ks.split()])
ALL = "Light1 Light2 Light3 Light4 Heavy Running WeaponArt"
SCENES = {  # weapon, clip folder, the clips that wait
    "moving": ("Jian", "locomotion", ["Player_" + k for k in "Walk Run Sprint Stop Jump Fall Land Slide".split()] + ["Jian_Move"]),
    "moving2": ("Jian", "locomotion", ["Player_" + k for k in "Walk Run Sprint Stop Jump Fall Land Slide".split()] + ["Jian_Move"]),
    "sword": ("Jian", "jian", ["Jian_L1", "Jian_L2", "Jian_L3", "Jian_L4"]),
    "fists": MOVES("Unarmed", ALL), "daggers": MOVES("TwinDaggers", ALL), "glaive": MOVES("Guandao", "WeaponArt"), "sabre": MOVES("Dao", "WeaponArt"),
    "guard": ("Jian", "jian", ["Fighter_Deflect", "Jian_GuardImpact"]),
}
# D is right across the picture, because the picture's camera is the one the game steers by. He walks until the stage lets go of
# his pace, 14 studs on.
PATH = [down("D"), wait(3.0), press("CapsLock"), wait(1.5), down("A"), up("D"), wait(1.1), press("CapsLock"), up("A"), wait(1.6),
        down("D"), wait(0.7), press("Space"), wait(1.1), up("D"), wait(0.8)]
# What the first path never shows: a jump on the spot and its landing, a run into a slide, and a gentle stop.
PATH2 = [press("Space"), wait(1.7), down("D"), wait(1.0), down("C"), wait(0.8), up("C"), wait(0.5), up("D"), wait(1.6)]
STAGE = """local s = Instance.new("Script"); s.Name = "ShowStage"
s.Source = [==[local C = require(game:GetService("ServerScriptService"):FindFirstChild("CharacterService", true))
local at, player, foe = workspace:GetAttribute("FilmFloor"), game:GetService("Players"):GetPlayers()[1], nil
workspace:GetAttributeChangedSignal("ShowScene"):Connect(function()
	local scene = workspace:GetAttribute("ShowScene")
	if foe then C.DespawnEnemy(foe); foe = nil end
	if scene == "" then return end
	local moving = scene == "moving" or scene == "moving2"
	local id = C.GetEntityByModel(player.Character)
	local me = C.GetEntity(id)
	C.RestoreFighter(id)
	C.ForceWeapon(id, workspace:GetAttribute("ShowWeapon"))
	me.Fighter.KOProtected = true
	local from = at + Vector3.new(if moving then -70 else 0, 3.2, 0)
	C.Teleport(id, CFrame.lookAlong(from, Vector3.xAxis))
	me.Pace = if scene == "moving" then 0.42 else 1
	if not moving then
		foe = C.SpawnEnemy({ Name = "ShowFoe", Weapon = if scene == "guard" then "Jian" else "Unarmed", CFrame = CFrame.lookAlong(from + Vector3.new(if workspace:GetAttribute("ShowWeapon") == "Unarmed" or workspace:GetAttribute("ShowWeapon") == "TwinDaggers" then 4.5 else 5.5, 0, 0), -Vector3.xAxis) })
	end
	if foe then -- a leather-brown dummy: the plain body is black, and a pale one glares
		for _, p in C.GetEntity(foe).Model:GetDescendants() do if p:IsA("BasePart") then p.Color = Color3.fromRGB(112, 88, 68) end end
	end
	workspace:SetAttribute("ShowReady", scene .. (if moving or foe then " ready" else " no foe"))
	while workspace:GetAttribute("ShowScene") == scene do
		if me.Root.Position.X > from.X + 14 then me.Pace = 1 end
		local e = foe and C.GetEntity(foe)
		if e then e.Fighter.KOProtected = true; if e.Fighter.State == "StanceBroken" or e.Fighter.ActiveHP < 50 then C.RestoreFighter(foe) end end
		task.wait()
	end
end)
workspace:GetAttributeChangedSignal("ShowCuts"):Connect(function()
	for _ = 1, 4 do C.PushIntent(C.GetEntityByModel(player.Character), "Light"); task.wait(0.15) end
end)
workspace:GetAttributeChangedSignal("ShowGuard"):Connect(function()
	local id = C.GetEntityByModel(player.Character)
	for n = 1, 5 do
		if n == 4 then C.SetGuard(id, true); task.wait(0.4) end
		C.PushIntent(foe, "Light")
		local e, stop = C.GetEntity(foe), os.clock() + 0.5
		while os.clock() < stop and e.Fighter.State ~= "Startup" do task.wait() end
		if n < 4 then
			while e.Fighter.State == "Startup" and C.Now() < e.Fighter.StateEnd - 0.05 do task.wait() end
			C.PushIntent(id, "Deflect") -- its window is a tenth of a second
		end
		task.wait(1.1)
	end
	C.SetGuard(id, false)
end)]==]
s.Parent = game:GetService("ServerScriptService"); return "staged" """
# The picture's own camera, light and marker, written after the game's each frame. ShowCam: "" hands all of it back.
CAMERA = """local run, light, me = game:GetService("RunService"), game:GetService("Lighting"), game:GetService("Players").LocalPlayer
local unpack = require(game:GetService("ReplicatedStorage").AsurasPath.Simulation.CombatRules).unpackString
local gui = Instance.new("ScreenGui"); gui.Name = "ShowMark"; gui.IgnoreGuiInset = true; gui.DisplayOrder = 1e6; gui.ResetOnSpawn = false; gui.Parent = me.PlayerGui
local mark = Instance.new("Frame"); mark.Size = UDim2.fromOffset(60, 60); mark.BorderSizePixel = 0; mark.BackgroundColor3 = Color3.new(1, 0, 1); mark.Visible = false; mark.Parent = gui
local TIP = Vector3.new(0, -0.1580, -3.8000) -- jianlib's blade, from the right hand
local low, under, began = 99, {}, 0
local hidden, busy, rest, was, played, frame, moves, seq = {}, -9, nil, "", {}, 0, {}, nil
local function hide(all) for _, g in if all then me.PlayerGui:GetDescendants() else me.PlayerGui:GetChildren() do if g:IsA("LayerCollector") and g ~= gui and g.Enabled then hidden[g] = true; g.Enabled = false end end end
me.Character.Humanoid.Animator.AnimationPlayed:Connect(function(t) if was ~= "" and t.Animation then played[t.Animation.AnimationId] = true end end)
run:BindToRenderStep("ShowTake", Enum.RenderPriority.Last.Value, function()
	local view = workspace:GetAttribute("ShowCam") or ""
	if view ~= was then
		was, rest, played, moves, seq = view, nil, {}, {}, nil; workspace:SetAttribute("ShowMoves", ""); low, under, began = 99, {}, 0
		if view == "" then for g in hidden do if g.Parent then g.Enabled = true end end; table.clear(hidden); mark.Visible = false end
	end
	local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
	if view == "" or not root then return end
	frame += 1; hide(frame % 15 == 1)
	light.ClockTime, light.Brightness, light.ExposureCompensation = 13.5, 2.4, 0.15
	light.Ambient, light.OutdoorAmbient = Color3.fromRGB(118, 118, 124), Color3.fromRGB(150, 150, 156)
	light.FogEnd = 1e5
	for _, e in light:GetChildren() do
		if e:IsA("ColorCorrectionEffect") then e.Brightness, e.Contrast, e.Saturation, e.TintColor = 0, 0.05, 0, Color3.new(1, 1, 1)
		elseif e:IsA("Atmosphere") then e.Density, e.Haze, e.Glare = 0.15, 0, 0 end
	end
	local at, floor, camera = root.Position, workspace:GetAttribute("FilmFloor"), workspace.CurrentCamera
	rest = rest or at.Y
	if view == "side" then
		local focus = Vector3.new(at.X, floor.Y + 2.9 + 0.8 * math.max(at.Y - rest, 0), at.Z)
		camera.CFrame = CFrame.lookAt(focus + Vector3.new(0, 0.6, 17), focus)
	else
		local focus = floor + Vector3.new(2.6, 3.1, 0)
		camera.CFrame = CFrame.lookAt(focus + Vector3.new(1.5, 1.2, 16.8), focus)
	end
	camera.FieldOfView = if view == "side" then 33 else 25
	-- The drawn jian's tip over the floor, every frame: ShowTip is the lowest and each second it was under.
	local hand, go = me.Character:FindFirstChild("RightHand"), workspace:GetAttribute("ShowGo") == true
	if hand and go then
		began = if began == 0 then os.clock() else began
		local tip = (hand.CFrame * TIP).Y - floor.Y
		low = math.min(low, tip)
		if tip < 0 then table.insert(under, string.format("%.2f:%.2f", os.clock() - began, tip)) end
		if frame % 10 == 0 then workspace:SetAttribute("ShowTip", string.format("lowest %.2f, frames under the floor %d %s", low, #under, table.concat(under, " ", 1, math.min(#under, 40)))) end
	end
	local text = me.Character:GetAttribute("AsuraState")
	local now = type(text) == "string" and unpack(text)
	local doing = now and (now.Move or (now.State == "Deflecting" or now.State == "Blockstun") and now.State)
	if doing and workspace:GetAttribute("ShowGo") == true and now.ActionSeq .. doing ~= seq then
		seq = now.ActionSeq .. doing; table.insert(moves, doing); workspace:SetAttribute("ShowMoves", table.concat(moves, " "))
	end
	local v = root.AssemblyLinearVelocity
	if (now and now.State ~= "Idle") or Vector2.new(v.X, v.Z).Magnitude > 1.5 or math.abs(v.Y) > 3 then busy = os.clock() end
	local list = {}; for id in played do table.insert(list, id) end
	if #list ~= workspace:GetAttribute("ShowCount") then workspace:SetAttribute("ShowCount", #list); workspace:SetAttribute("ShowPlayed", table.concat(list, " ")) end
	mark.Visible = workspace:GetAttribute("ShowGo") == true and os.clock() - busy < (if view == "side" then 0.45 else 0.1)
end)
return "camera" """
LANDED = """local f = game:GetService("StarterPlayer"):FindFirstChild("FighterAnimations", true)
return tostring(f ~= nil and string.find(f.Source, "so a new take can be filmed over the published one", 1, true) ~= nil)"""


def cuts(take, twice, then):
    """The four lights, once or twice, then the keys of `then`. A cut only links within a quarter of a second of the last, and
    one MCP mouse click costs 0.3 s (24 Dec), and the pad's light button does nothing from the keyboard tool, so the server is asked for the four lights."""
    for _ in range(2 if twice else 1):
        take.luau('workspace:SetAttribute("ShowCuts", os.clock()) return "ok"', "Server")
        time.sleep(2.0)
    if then:
        keys(take, then)


def client(take, **values):
    take.luau("".join(f"workspace:SetAttribute({json.dumps(k)}, {json.dumps(v)}) " for k, v in values.items()) + 'return "ok"')


def act(take, scene, row):
    try:
        feel_take.rolling(take)
        client(take, ShowGo=True)
        if scene in SIDE:
            keys(take, PATH if scene == "moving" else PATH2)
        elif scene == "guard":
            take.luau('workspace:SetAttribute("ShowGuard", os.clock()) return "ok"', "Server")
            time.sleep(7)
        elif scene in ("glaive", "sabre"):
            keys(take, [press("G"), wait(2.6), press("G"), wait(2.6)])
        else:
            cuts(take, scene == "sword", [] if scene == "sword" else [press("V"), wait(2.0), press("G"), wait(2.4)])
        row["moves"] = take.luau('return tostring(workspace:GetAttribute("ShowMoves"))')
        row["tip"] = take.luau('return tostring(workspace:GetAttribute("ShowTip"))')
        row["played"] = take.luau('return tostring(workspace:GetAttribute("ShowPlayed"))')
    except BaseException as error:  # a thread's fault must reach the log, not vanish
        row["fault"] = repr(error)


SIDE = ("moving", "moving2")
STRINGS = ("sword", "fists", "daggers")
SECONDS = {"moving": 21, "moving2": 15, "sword": 18, "fists": 22, "daggers": 22, "glaive": 17, "sabre": 17, "guard": 17}


def main():
    args = sys.argv[1:]
    feel = args[args.index("+feel") + 1:] if "+feel" in args else []
    args = args[:args.index("+feel")] if "+feel" in args else args
    clips, both = "--clips" in args, "--both" in args
    label, *wanted = [a for a in args if a not in ("--clips", "--both")]
    wanted = wanted or list(SCENES)
    assert all(s in SCENES for s in wanted), "scenes: " + " ".join(SCENES)
    script, log = _tool("jian").script, {}
    with Take() as take:
        if clips and take.luau(LANDED, "Server") != "true":
            raise Refused("this place still plays a live clip over a waiting one: land and sync the branch first")
        take.note("stage", take.luau(feel_take.FLOOR, "Server") + ", " + take.luau(STAGE, "Server") + ", " + take.luau(CAMERA))
        feel_take.watch(take)
        if both and "true" not in take.luau('return tostring(require(game:GetService("ReplicatedStorage").AsurasPath.Simulation.FootStep).HOMEWARD ~= nil)'):
            raise Refused("this version lacks player-feel landing 5: he would glide back after a lunge")
        time.sleep(5)  # the floor reaches the player's own game
        rounds = ([("today", scene, False) for scene in wanted] if both else []) + [(label, scene, clips) for scene in wanted]  # nothing takes the new clips off again
        if clips and "moving2" in wanted and not both:  # before any of the new legs are on: today's half, which the older films lack
            rounds.insert(0, ("today", "moving2", False))
        if clips and "guard" in wanted and not both:
            rounds.insert(rounds.index((label, "guard", clips)), ("today", "guard", False))
        for label, scene, clips in rounds:
            weapon, folder, names = SCENES[scene]
            row = {"clips": {}}
            for name in names if clips else []:
                got = take.luau(script(name, "register", "assets/animations/" + folder))
                if "keyframes" not in got:
                    raise Refused(f"{name} would not register: {got[:200]}")
                row["clips"][name] = got
            client(take, ShowCam="", ShowGo=False)
            take.luau(f'workspace:SetAttribute("ShowScene", ""); workspace:SetAttribute("ShowWeapon", "{weapon}"); workspace:SetAttribute("ShowScene", "{scene}") return "ok"', "Server")
            take.wait_open(f'return workspace:GetAttribute("ShowReady") == "{scene} ready"', 20)
            time.sleep(3)
            if scene not in SIDE:
                keys(take, [press("X"), wait(0.6)])  # locked on, from the game's own camera
            client(take, ShowCam="side" if scene in SIDE else "front")
            take.still(f"{label}_{scene}")
            acting = threading.Thread(target=act, args=(take, scene, row))
            acting.start()
            row["video"] = str(take.film(f"{label}_{scene}", SECONDS[scene]))
            acting.join()
            if scene in STRINGS and not all(f"_L{n}" in row.get("moves", "") for n in (1, 2, 3, 4)):
                take.note("NOT WHOLE", scene)  # the string restarted: this film cannot stand beside the other
            log[f"{label}_{scene}"] = row
            take.note(scene, {k: v for k, v in row.items() if k != "clips"})
            (take.out / "show.json").write_text(json.dumps(log, indent=1), encoding="utf-8")
        client(take, ShowCam="", ShowGo=False)
        take.luau('workspace:SetAttribute("ShowScene", "") return "ok"', "Server")
        print("OUT", take.out, flush=True)
        if feel:
            feel_take.run(take, label, feel, clips)


if __name__ == "__main__":
    main()

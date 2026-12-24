"""Today's Oath-Bound Monk and his new body in the same real fight, through the camera the player has (Characters, 24 Dec 2026).
    PYTHONUTF8=1 python tools/qa/listener_take.py [--at COMMIT] [--dry] [--new-only | --look]      # through tools/job_queue.py only, kind film, about 16 minutes
Combat's trial Monk, stage, pilot and view check (monk_take.py), with one thing more: after today's body has fought, the new one is built from his uploaded files into this
Play's library (listener_template.build). Nothing is saved, and today's Monk is back at Stop. The code must be landed and synced first: it stops if the scripts in the place are
not those of COMMIT (the shared branch as last fetched). Clips: today_own, today_six; then the new body: new_warnings (his nine warnings one after another, put on by hand),
new_own, new_heavy, new_under, new_dodge (four answers in a real fight), new_end (a sixth of his health left as he rises: the last stand, the finish, the fall), new_six, new_side
(the long lens); three stills from close by. take.json holds for each how much of him was in view, the frame times, and which of his own clips really played, in order.
--new-only leaves today's two clips out and builds first. --look films no fight: the new body frozen in seven poses, from
four sides, at noon and in the evening, on the stage and at his own post, without a word on the screen. A bad clip costs only itself; a body that will not build, or that he does not wear, ends the take."""
import json, sys, threading, time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parents[1] / "tools/animation/opening_cast")]
from film_preflight import NAMED, TEXTURES, Refused, Take
import listener_template

top, cut, _ = (HERE / "monk_take.py").read_text(encoding="utf-8").partition("\nwith Take() as take:")  # its parts, not its run
assert cut, "monk_take.py has changed shape: look at it again"
M = {"__file__": str(HERE / "monk_take.py"), "__name__": "monk_take", "BOTH": False}  # BOTH: places before Combat's landing 3 had two Monks
exec(compile(top, "monk_take.py", "exec"), M)
MINE = {"BossSkin": "src/server/Services/BossSkin.luau", "BossRigs": "src/shared/BossRigs.luau", "BossCloth": "src/client/Controllers/BossCloth.luau",
        "ListenerClothData": "src/shared/ListenerClothData.luau", "AnimationCatalog": "src/shared/AnimationCatalog.luau"}
WAS = '"FoeTactics", "FoeTrial", "CameraController"'
assert WAS in M["SUMS"] and "REAR" in M["STAGE"]
SUMS = M["SUMS"].replace(WAS, ", ".join(json.dumps(k) for k in {**M["OURS"], **MINE}))
M["OURS"].update(MINE)
WARNINGS = ["LongHand", "RaisedElbow", "Listening", "Reach", "OpenBack", "OpenOver", "LightLead", "RunningLead", "WeaponArtLead"]

FIND = """local him
for _, m in workspace.AsurasPath.Entities:GetChildren() do if m.Name == "Monk" and m.PrimaryPart and m:GetAttribute("AsuraDissolve") == nil then him = m end end
"""
IDS = """local ours = {}
for key, slot in require(game:GetService("ReplicatedStorage").AsurasPath.Shared.AnimationCatalog).Characters.CorruptWanderingMonk_V1 do
	if type(slot) == "table" and slot.Custom then ours[string.match(slot.Custom, "%d+")] = key end
end
"""
# What the Monk on this screen wears, plays and stands on, watched for three seconds.
WORN = FIND + IDS + """if not him then return "no Monk" end
local skin = him:FindFirstChild("AsuraBossSkin")
if not skin then return "no skin, status " .. tostring(him:GetAttribute("AsuraSkinStatus")) end
if skin:GetAttribute("Template") ~= "AsuraBoss_CorruptWanderingMonk_V1" then return "NOT THE NEW BODY: " .. tostring(skin:GetAttribute("Template")) end
local params = RaycastParams.new(); params.FilterDescendantsInstances = { workspace.AsurasPath.Entities }
local moved, low, high, stop = 0, math.huge, -math.huge, os.clock() + 3
while os.clock() < stop and him.PrimaryPart do
	local n = 0
	for _, b in skin:GetDescendants() do if b:IsA("Bone") and b.Transform ~= CFrame.identity then n += 1 end end
	moved = math.max(moved, n)
	local sole = math.huge
	for _, side in { "Listener_LeftFoot", "Listener_RightFoot" } do
		local p = skin:FindFirstChild(side)
		if not p then continue end
		local r, u, b = p.CFrame.RightVector.Y * p.Size.X, p.CFrame.UpVector.Y * p.Size.Y, p.CFrame.LookVector.Y * p.Size.Z
		local hit = workspace:Raycast(p.Position + Vector3.yAxis, -Vector3.yAxis * 12, params)
		if hit then sole = math.min(sole, p.Position.Y - (math.abs(r) + math.abs(u) + math.abs(b)) / 2 - hit.Position.Y) end
	end
	low, high = math.min(low, sole), math.max(high, sole)
	task.wait()
end
local shown = 0
for _, p in skin:GetDescendants() do if p:IsA("MeshPart") and p.Transparency < 1 then shown += 1 end end
local Rigs, worst = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.BossRigs), 0
local def = Rigs.ByTemplate.AsuraBoss_CorruptWanderingMonk_V1
for _, j in def.Joints do worst = math.max(worst, ((Rigs.rest(him, def)[j.Parent] * him[j.Bone][j.Motor].Attachment0.CFrame).Position - j.At * him:GetScale()).Magnitude) end
return string.format("the new body | moves of %s | %d pieces shown | " .. (if worst < 0.01 then "joints his own" else string.format("JOINTS %.2f OFF", worst)) .. " | %d bones moving | lower sole %.2f to %.2f studs over the ground", tostring(him:GetAttribute("AsuraClipSet")), shown, moved, low, high)"""
# Every clip that plays on any Monk for the next N seconds, by his own names, each with the second it first showed.
PLAYED = IDS + """local first, order, began, stop = {}, {}, os.clock(), os.clock() + SECONDS
workspace:SetAttribute("MonkPlayed", nil)
task.spawn(function()
	while os.clock() < stop do
		for _, m in workspace.AsurasPath.Entities:GetChildren() do
			local animator = m.Name == "Monk" and m:FindFirstChildWhichIsA("Animator", true)
			for _, t in if animator then animator:GetPlayingAnimationTracks() else {} do
				local id = string.match(t.Animation and t.Animation.AnimationId or "", "%d+") or "?"
				if t.WeightCurrent > 0.3 and not first[id] then first[id] = true; table.insert(order, string.format("%s %.1f", ours[id] or ("other:" .. id), os.clock() - began)) end
			end
		end
		task.wait()
	end
	workspace:SetAttribute("MonkPlayed", table.concat(order, ", "))
end)
return "watching" """
# Frame times beside what the processor and the card spent on a frame (Studio's 60 a second cap hides the first).
COST = """local run, stats, n, ms, cpu, gpu, last = game:GetService("RunService"), game:GetService("Stats"), 0, {}, 0, 0, os.clock()
local c = run.RenderStepped:Connect(function()
	local t = os.clock(); table.insert(ms, (t - last) * 1000); last = t; n += 1
	pcall(function() cpu += stats.RenderCPUFrameTime * 1000; gpu += stats.RenderGPUFrameTime * 1000 end) -- seconds
end)
task.wait(6); c:Disconnect(); table.sort(ms)
local monks = 0
for _, m in workspace.AsurasPath.Entities:GetChildren() do if m.Name == "Monk" and m:GetAttribute("AsuraDissolve") == nil then monks += 1 end end
if n < 10 then return "too few frames" end
return string.format("%d Monks: %.0f frames a second, middle %.1f ms, 19 of 20 under %.1f ms, worst %.1f ms | drawing: processor %.2f ms, card %.2f ms (as Studio's Stats gives them; 0.00 means it gives none)", monks, n / 6, ms[math.ceil(n / 2)], ms[math.ceil(n * 0.95)], ms[n], cpu / n, gpu / n)"""
# Close by, turning with him: 0 his face, 90 his side, 180 his back. The same name as the film's camera, so the next clip takes it down.
CLOSE = FIND + """local run = game:GetService("RunService")
pcall(run.UnbindFromRenderStep, run, "MonkFilm")
if not him then return "no Monk" end
run:BindToRenderStep("MonkFilm", Enum.RenderPriority.Last.Value, function()
	if not him.PrimaryPart then return end
	local at = him.PrimaryPart.CFrame
	workspace.CurrentCamera.FieldOfView = 40
	workspace.CurrentCamera.CFrame = CFrame.lookAt((at * CFrame.Angles(0, math.rad(%d), 0) * CFrame.new(0, 0.6, -8.5)).Position, at.Position - Vector3.new(0, 0.3, 0))
end)
task.wait(0.4) return "close" """
# His nine warnings on a copy of the standing Monk that belongs to nobody: the fight's own animation code leaves it alone.
SHOW = FIND + """if not him then return "no Monk" end
him.Archivable = true
local copy = him:Clone()
copy.Name = "Showing"; copy.HumanoidRootPart.Anchored = true; copy.Parent = workspace
local set = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.AnimationCatalog).Characters.CorruptWanderingMonk_V1
local animator, tracks, bad = copy:FindFirstChildWhichIsA("Animator", true), {}, {}
local function load(key) local a = Instance.new("Animation"); a.AnimationId = set[key].Custom; return animator:LoadAnimation(a) end
local idle = load("Idle"); idle.Looped = true; idle.Priority = Enum.AnimationPriority.Idle; idle:Play(0)
for i, key in { KEYS } do tracks[i] = { key, load(key) } end
local run, at = game:GetService("RunService"), copy.HumanoidRootPart.CFrame
pcall(run.UnbindFromRenderStep, run, "MonkFilm") -- the game's own camera stands behind the player, who would hide him
run:BindToRenderStep("MonkFilm", Enum.RenderPriority.Last.Value, function()
	workspace.CurrentCamera.FieldOfView = 40
	workspace.CurrentCamera.CFrame = CFrame.lookAt((at * CFrame.Angles(0, math.rad(35), 0) * CFrame.new(0, 0.8, -10)).Position, at.Position)
end)
task.spawn(function()
	task.wait(10) -- the recording starts about 8 s after this call
	for _, t in tracks do
		if t[2].Length <= 0 then table.insert(bad, t[1]) end
		t[2].Priority = Enum.AnimationPriority.Action4; t[2]:Play(0.12)
		task.wait(math.clamp(t[2].Length, 0.6, 1.6)); t[2]:Stop(0.15); task.wait(0.35)
	end
	workspace:SetAttribute("MonkShown", if #bad == 0 then "all nine loaded" else "never loaded: " .. table.concat(bad, ", "))
end)
return "showing" """
# The same copy, held still in one moment of one move ("" is the plain rest pose), and a lens that goes round him. The screen's own words are off.
LOOK = FIND + """local copy = workspace:FindFirstChild("Showing")
local shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
if not copy then
	if not him then return "no Monk" end
	him.Archivable = true
	copy = him:Clone(); copy.Name = "Showing"; copy.HumanoidRootPart.Anchored = true; copy.Parent = workspace
	for _ = 1, 5 do task.wait() end
end
for _, g in game:GetService("Players").LocalPlayer.PlayerGui:GetChildren() do if g:IsA("ScreenGui") then g.Enabled = false end end
local animator = copy:FindFirstChildWhichIsA("Animator", true)
for _, t in animator:GetPlayingAnimationTracks() do t:Stop(0) end
if "KEY" ~= "" then
	local a = Instance.new("Animation"); a.AnimationId = require(shared.AnimationCatalog).Characters.CorruptWanderingMonk_V1["KEY"].Custom
	local t = animator:LoadAnimation(a); t.Priority = Enum.AnimationPriority.Action4
	local stop = os.clock() + 6; while t.Length <= 0 and os.clock() < stop do task.wait() end
	t:Play(0); t:AdjustSpeed(0); t.TimePosition = AT
end
local run, at = game:GetService("RunService"), copy.HumanoidRootPart.CFrame
pcall(run.UnbindFromRenderStep, run, "MonkFilm")
run:BindToRenderStep("MonkFilm", Enum.RenderPriority.Last.Value, function()
	workspace.CurrentCamera.FieldOfView = 40
	workspace.CurrentCamera.CFrame = CFrame.lookAt((at * CFrame.Angles(0, math.rad(workspace:GetAttribute("LookTurn") or 0), 0) * CFrame.new(0, 0.7, -9)).Position, at.Position - Vector3.new(0, 0.2, 0))
end)
task.wait(1.2)
local Rigs = require(shared.BossRigs)
local def = Rigs.ByTemplate.AsuraBoss_CorruptWanderingMonk_V1
local worst, where = 0, "none"
for _, j in def.Joints do
	local c = copy[j.Bone]:FindFirstChild(j.Motor)
	local off = (c.Attachment0.WorldPosition - c.Attachment1.WorldPosition).Magnitude
	local kept = (Rigs.rest(copy, def)[j.Parent] * c.Attachment0.CFrame).Position - j.At
	if math.max(off, kept.Magnitude) > worst then worst, where = math.max(off, kept.Magnitude), j.Bone end
end
return string.format("KEY held; worst joint %.3f studs from where it should be (%s); hour %.1f", worst, where, game:GetService("Lighting").ClockTime)"""
POSES = [("", 0), ("Idle", 0), ("Guard", 0), ("LongHand", 0.45), ("Listening", 0), ("Light1", 0.2), ("Heavy", 0.33)]
WHILE = "local t = os.clock() while workspace:GetAttribute(\"%s\") == nil and os.clock() - t < %d do task.wait(0.1) end return tostring(workspace:GetAttribute(\"%s\"))"


class Film:
    def __init__(self, take):
        self.take, self.log, self.asked = take, {}, 0

    def server(self, code):
        return self.take.luau(code, "Server")

    def op(self, name, trial):
        """One of ListenerStage's jobs; the trial's word first, so the stage lets our Monks stand. Numbered: each order is one change."""
        self.asked += 1
        self.server(f'workspace:SetAttribute("AsuraFoeTrial", "{trial}") workspace:SetAttribute("ListenerDone", nil) workspace:SetAttribute("ListenerOp", "{name} {self.asked}") return "ok"')
        return self.server(WHILE % ("ListenerDone", 8, "ListenerDone"))

    def hold(self, on):
        self.server(f'workspace:SetAttribute("ListenerHold", {"true" if on else "nil"}) return "ok"')

    def clear(self, label, lens=False):
        """Nobody stands, nobody is healed, 16:48 on a clear day, the player back on his mark and looking where his camera looks."""
        self.hold(False)
        M["attr"](self.take, "MonkPilot", "")
        M["attr"](self.take, "AsuraFoeTrial", "")
        self.op("gone", "")
        self.take.luau('local c = workspace:FindFirstChild("Showing") if c then c:Destroy() end return "ok"')
        self.server('workspace:SetAttribute("AsuraWorldEpoch", workspace:GetServerTimeNow() - 172) return "ok"')
        camera = self.take.luau(M["CAMERA"] % ("true" if lens else "false"))
        look = self.take.luau(M["LOOK"])
        self.server(f'workspace:SetAttribute("MonkFrom", -Vector3.new({look}).Unit) workspace:SetAttribute("MonkClip", "{label}") return "ok"')
        return camera

    def save(self):
        self.take.out.mkdir(parents=True, exist_ok=True)
        (self.take.out / "take.json").write_text(json.dumps(self.log, indent=1), encoding="utf-8")

    def shoot(self, label, act, seconds, lens=False, before=None):
        """act(row) runs beside the recording, `before` ahead of it; what goes wrong is written down and the next clip is shot."""
        row = self.log[label] = {}
        side = None
        try:
            row["camera"] = self.clear(label, lens)
            if before:
                before(row)
            side = threading.Thread(target=self.beside, args=(act, row))
            side.start()
            if M["DRY"]:
                time.sleep(seconds)
            else:
                row["video"] = str(self.take.film(label, seconds))
        except (Exception, SystemExit) as why:
            row["void"] = f"{type(why).__name__}: {why}"[:300]
        if side:
            side.join(90)
        self.take.note(label, row)
        self.save()

    def beside(self, act, row):
        try:
            act(row)
        except (Exception, SystemExit) as why:
            row["fault"] = f"{type(why).__name__}: {why}"[:300]

    def fight(self, clip, new, weak=False):
        def act(row):
            seconds = M["CLIPS"][clip][2]
            row["watch"] = self.take.luau(PLAYED.replace("SECONDS", str(seconds + 6)))
            if weak:
                threading.Timer(M["RISE"] + 4, lambda: row.update(weak=self.op("weak", "one"))).start()  # about when he rises
            M["fight"](self.take, clip, row)  # he rises, the player locks on, the pilot answers
            row["cost"] = self.take.luau(COST)
            if new and not weak:
                row["worn"] = self.take.luau(WORN)
            row["seen"] = self.take.luau(WHILE % ("MonkSeen", 20, "MonkSeen"))
            row["played"] = self.take.luau(WHILE % ("MonkPlayed", 20, "MonkPlayed"))
            row["tally"] = self.server('return tostring(workspace:GetAttribute("MonkTally"))')
        return act

    def six(self, row):
        time.sleep(3)
        self.hold(True)
        row["six"] = self.op("six", "showing")
        M["attr"](self.take, "MonkPilot", "Mixed")
        time.sleep(4)
        row["cost"] = self.take.luau(COST)

    def stand(self):
        time.sleep(2)
        self.hold(True)
        got = self.op("still", "showing")
        time.sleep(3)
        return got

    def stills(self):
        self.clear("stills")
        self.log["still"] = self.stand()
        self.take.luau(CLOSE % 0)
        self.log["maps"] = self.take.luau(TEXTURES % (NAMED % ("Monk", "Monk")))  # noted, not refused: the pictures show it either way
        time.sleep(20)  # 2048 maps are drawn some time after they are loaded
        for _ in range(3):  # his pieces may still be arriving
            worn = self.log["worn"] = self.take.luau(WORN)
            self.take.note("he wears", worn)
            self.save()
            if worn.startswith("the new body | moves of CorruptWanderingMonk_V1 | 15 pieces shown | joints his own") and "| 0 bones moving" not in worn:
                break
            time.sleep(10)
        else:
            raise Refused("he does not wear the new body, his joints are not his own, or his skirt is still: " + worn)
        for turn, side in ((0, "front"), (90, "side"), (180, "back")):
            try:
                self.take.luau(CLOSE % turn)
                self.log["still_" + side] = str(self.take.still("new_" + side))
            except (Exception, SystemExit) as why:
                self.log["still_" + side] = f"none: {why}"[:200]
        self.save()

    def hour(self, back):
        """The game's day is 30 minutes: `back` seconds of it, 172 is 16:48 and 1612 is noon."""
        self.server(f'workspace:SetAttribute("AsuraWorldEpoch", workspace:GetServerTimeNow() - {back}) return "ok"')

    def look(self):
        self.clear("look")
        self.log["still"] = self.stand()
        self.log["worn"] = self.take.luau(WORN)
        self.hour(1612)
        time.sleep(12)  # the light walks to its hour, and 2048 maps are drawn some time after they are loaded
        rows = self.log["look"] = {}
        for place in ("stage", "home"):
            if place == "home":
                self.take.luau('workspace.Showing:Destroy() return "ok"')
                self.op("home", "showing")
                time.sleep(25)
                self.op("gone", "showing")
                self.log["still_home"] = self.stand()
            for light, back in (("noon", 1612), ("evening", 172)):
                self.hour(back)
                time.sleep(6)
                for key, at in (POSES if (place, light) == ("stage", "noon") else POSES[1:2] + POSES[5:6]):
                    said = self.take.luau(LOOK.replace("KEY", key).replace("AT\n", f"{at}\n"))
                    for turn in (20, 90, 180, 270):
                        name = f"{place}_{light}_{key or 'Rest'}_{turn}"
                        try:
                            self.take.luau(f'workspace:SetAttribute("LookTurn", {turn}) task.wait(0.15) return "ok"')
                            rows[name] = [said, str(self.take.still(name))]
                        except (Exception, SystemExit) as why:
                            rows[name] = [said, f"none: {why}"[:200]]
                    self.take.note(f"{place} {light}", said)
                    self.save()

    def copy(self, row):
        row["still"] = self.stand()
        row["showing"] = self.take.luau(SHOW.replace("KEYS", ", ".join(json.dumps(k) for k in WARNINGS)))
        if row["showing"] != "showing":
            raise RuntimeError(row["showing"])
        self.op("gone", "showing")  # the copy is the client's own and stays

    def warnings(self, row):
        row["shown"] = self.take.luau(WHILE % ("MonkShown", 40, "MonkShown"))


def main():
    body, want = listener_template.build(True), M["sums"](M["AT"])  # before Studio is touched: no ids or no such commit, no take
    with Take() as take:
        have = take.luau(SUMS, "Server")
        if want not in have:
            raise Refused(f"the place holds other scripts than {M['AT']}: {have}, not {want}")
        if take.luau(M["STAGE"].replace("REAR", ""), "Server") != "staged":
            raise Refused("no stage: every clip would be shot in the wrong place")
        take.inject(HERE / "MonkPilot.server.luau")
        take.inject(HERE / "ListenerStage.server.luau")
        time.sleep(20)  # the yard streams in round the player
        film = Film(take)
        if "--new-only" not in sys.argv and "--look" not in sys.argv:
            film.shoot("today_own", film.fight("own", False), 25)
            film.shoot("today_six", film.six, 22)
        film.clear("build")
        film.log["body"] = take.luau(body, "Server")
        take.note("body", film.log["body"])
        film.save()
        if "BUILT" not in film.log["body"]:
            raise Refused("his body would not build: " + film.log["body"])
        if "--look" in sys.argv:
            film.look()
            print("OUT", take.out)
            return
        film.stills()
        film.shoot("new_warnings", film.warnings, 26, before=film.copy)
        for clip in ("own", "heavy", "under", "dodge"):
            film.shoot("new_" + clip, film.fight(clip, True), M["CLIPS"][clip][2] + M["RISE"])
        film.shoot("new_end", film.fight("own", True, weak=True), 25)
        film.shoot("new_six", film.six, 22)
        film.shoot("new_side", film.fight("deflect", True), 25, lens=True)
        played = " ".join(str(r.get("played", "")) for r in film.log.values() if isinstance(r, dict))
        film.log["warnings seen in a fight"] = {k: k + " " in played for k in WARNINGS}
        film.save()
        take.note("warnings seen in a fight", film.log["warnings seen in a fight"])
        print("OUT", take.out)
        clips = {k: r for k, r in film.log.items() if k.startswith(("today_", "new_"))}
        bad = [f"{k}: {r.get('void') or r.get('fault')}" for k, r in clips.items() if "void" in r or "fault" in r]
        if bad:
            raise SystemExit(f"{len(bad)} of {len(clips)} clips are not good: " + "; ".join(bad))


if __name__ == "__main__":
    main()

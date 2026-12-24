#!/usr/bin/env python3
"""One Play, about 29 minutes, booked as a film ticket: six questions about loading and movement (24 Dec 2026).

    python3 tools/qa/boss_cost_take.py

1. H18: how long the Sanctuary portal's far end takes to load, and a film of the wait.
2. What costs the long frames while the Horned Bulwark walks close by (film 165: 60 to 135 ms, seen through or not). The same body far,
   near, walking in front, walking round, with the hammer, without shadows, seen through and solid, nearer and farther; then the engine's profiler names the long frames.
3. C057: does a boss reach the player's screen in steps when he walks, turns, lunges and leaps? tools/qa/RootPaceProbe.luau, both sides.
4. What stalls the game at the snow refuge (42 frames a second on 20 Dec): the region built from nothing, each stall beside the pieces placed
   right after it, then the two suspected steps alone (a model loaded, a collision shape computed), then the finished refuge.
5. What rain costs: the game's own rain (WeatherController.Kinds.Rain) on a bare floor with 0 to 1,200 drops in the air, there and back.
6. What Skarn's volley costs (Descending Thunder, seven bolts, in his own court): twice as it is, twice with the full rain round the player.
   And the single bolts of his storm (Bosses, 24 Dec), one every 1.8 s, their fastest: without and with the full rain.
A question that fails does not take the others with it. Everything goes to boss_cost.json beside the films. Evidence type: Studio, one player, no fight, nothing saved.
"""
import json
import math
import re
import shutil
import sys
import threading
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import film_preflight as fp  # noqa: E402
from enemy_cost_take import plain  # noqa: E402

fp.studio_mcp.Client.request.__defaults__ = (400,)  # reading the profiler back takes minutes
FRAMES = '''local RS, Stats, UIS = game:GetService("RunService"), game:GetService("Stats"), game:GetService("UserInputService")
local lost, rows, slow, t0 = 0, { ms = {}, cpu = {}, gpu = {} }, {}, os.clock()
local away = UIS.WindowFocusReleased:Connect(function() lost += 1 end)
local bull, parts = workspace:FindFirstChild("QA_Bull", true), {}
for _, p in if bull then bull:GetDescendants() else {} do if p:IsA("BasePart") and p.Transparency < 1 then table.insert(parts, p) end end
local changed, links = {}, {}
local function note(what) table.insert(changed, { os.clock(), what }) end
if bull then
	table.insert(links, bull.DescendantAdded:Connect(function(d) note("+" .. d.ClassName) end))
	table.insert(links, bull.DescendantRemoving:Connect(function(d) note("-" .. d.ClassName) end))
	for _, p in parts do table.insert(links, p.Changed:Connect(function(k) if k ~= "CFrame" and k ~= "Position" and k ~= "Orientation" and k ~= "Rotation" then note(k) end end)) end
end
if _G.BC_Solid then for _, p in parts do p.LocalTransparencyModifier = 0 end end -- a fade that is through writes nothing more, so this stays
while os.clock() - t0 < 10 do
	local ms = RS.RenderStepped:Wait() * 1000
	table.insert(rows.ms, ms); table.insert(rows.cpu, Stats.RenderCPUFrameTime * 1000); table.insert(rows.gpu, Stats.RenderGPUFrameTime * 1000)
	if ms > 40 then -- how long, when, and how he stood: studs from the lens, pieces seen through
		local through, away = 0, if bull then (bull:GetPivot().Position - workspace.CurrentCamera.CFrame.Position).Magnitude else 0
		for _, p in parts do if p.LocalTransparencyModifier > 0 then through += 1 end end
		local seen, list = {}, {}
		for _, c in changed do if c[1] > os.clock() - ms / 1000 - 0.05 then seen[c[2]] = (seen[c[2]] or 0) + 1 end end
		for what, n in seen do table.insert(list, what .. "x" .. n) end
		table.insert(slow, string.format("%.0f ms @%.1f s, %.0f studs, %d of %d through, cpu %.0f gpu %.0f, changed: %s", ms, os.clock() - t0, away, through, #parts,
			Stats.RenderCPUFrameTime * 1000, Stats.RenderGPUFrameTime * 1000, if #list > 0 then table.concat(list, " ") else "nothing"))
	end
end
away:Disconnect()
for _, l in links do l:Disconnect() end
local count, all = {}, {}
for _, c in changed do count[c[2]] = (count[c[2]] or 0) + 1 end
for what, n in count do table.insert(all, what .. "x" .. n) end
local out, n = { frames = #rows.ms, focusLost = lost, slow = slow, changes = all, triangles = Stats.SceneTriangleCount, shadowTriangles = Stats.ShadowsTriangleCount,
	textures = math.round(Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.GraphicsTexture)) }, #rows.ms
for k, list in rows do table.sort(list); out[k] = { p50 = math.round(list[math.ceil(n * 0.5)] * 10) / 10, p95 = math.round(list[math.ceil(n * 0.95)] * 10) / 10, max = math.round(list[n]) } end
return game:GetService("HttpService"):JSONEncode(out)'''
RAIN = '''local old = workspace:FindFirstChild("QA_Rain"); if old then old:Destroy() end
local drops = %d
local controllers = game:GetService("StarterPlayer"):FindFirstChild("WeatherController", true)
local R = require(controllers).Kinds.Rain
local root = game:GetService("Players").LocalPlayer.Character.HumanoidRootPart
local box = Instance.new("Part"); box.Name, box.Anchored, box.CanCollide, box.CanQuery, box.CastShadow, box.Transparency = "QA_Rain", true, false, false, false, 1
box.Size, box.Position = Vector3.new(40, 44, 40), root.Position + Vector3.new(0, 22, 0)
local e = Instance.new("ParticleEmitter")
e.EmissionDirection, e.Lifetime, e.SpreadAngle = Enum.NormalId.Bottom, NumberRange.new(R.Life), Vector2.new(6, 6)
e.Size, e.Transparency, e.Color = NumberSequence.new(R.Size), NumberSequence.new(R.Alpha), ColorSequence.new(Color3.fromRGB(R.Color[1], R.Color[2], R.Color[3]))
e.Speed, e.LightEmission, e.LightInfluence = NumberRange.new(R.Fall * 0.5, R.Fall * 0.7), R.Glow, R.Influence
e.Orientation, e.Squash, e.Acceleration = Enum.ParticleOrientation.VelocityParallel, NumberSequence.new(R.Squash), Vector3.new(-7, -R.Fall * 0.2, -3)
e.Rate = drops / R.Life; e.Enabled = drops > 0; e.Parent = box; box.Parent = workspace
return drops .. " in the air at " .. e.Rate .. " a second"'''
# The hush, two ways: plain (slows down, hangs, falls on), and lifted (while it hangs, the drops follow their box up 0.3 studs and tremble).
HUSH = '''local lift = %s
local box = workspace.QA_Rain; local e, at = box:FindFirstChildOfClass("ParticleEmitter"), box.CFrame
task.spawn(function()
	task.wait(4.5)
	for _ = 1, 3 do
		local t0 = os.clock()
		while os.clock() - t0 < 1.35 do
			local t = os.clock() - t0
			e.TimeScale = if t < 0.25 then 1 - t / 0.25 elseif t < 1.25 then 0 else (t - 1.25) / 0.1
			if lift then
				e.LockedToPart = t >= 0.25 and t < 1.25
				if e.LockedToPart then
					local shake = if t > 1.05 then 0.04 * math.sin(t * 90) else 0
					box.CFrame = at + Vector3.new(shake, 0.3 * (t - 0.25), 0)
				end
			end
			task.wait()
		end
		e.TimeScale, e.LockedToPart, box.CFrame = 1, false, at
		task.wait(1.6)
	end
end)
return "hush " .. tostring(lift)'''
# One bolt every 1.8 s for 14 s, as BossAttackService.stepSky sends them (branch of Bosses, 895210bb7): a mark, 1.1 s later the strike.
SINGLES = '''local id = %d
local remote = game:GetService("ReplicatedStorage").AsurasPath.Net.StateSnapshots
local function send(at, when, stage)
	remote:FireAllClients({ v = "Asura1", t = workspace:GetServerTimeNow(), cue = "BossHazard", s = id, d = { move = "DescendingThunder", kind = "Leap", element = "Thunder",
		stage = stage, stray = true, class = "Perilous", counter = "Step Out", impact = when, start = when, radius = 9, x = at.X, y = at.Y, z = at.Z, fx = 0, fz = -1, ox = at.X, oy = at.Y, oz = at.Z } })
end
task.spawn(function()
	for i = 1, 8 do
		local root = game:GetService("Players"):GetPlayers()[1].Character.HumanoidRootPart
		local at, when = root.Position - Vector3.new(0, 3, 0) + Vector3.new(0, 0, -14), workspace:GetServerTimeNow() + 1.1
		send(at, when, "mark")
		task.delay(1.1, send, at, when, "strike")
		task.wait(1.8)
	end
end)
return "single bolts from " .. id'''
SCENES = [("he is far and still", ("stand", 90, 14)), ("near and still", ("stand", 60, 6)), ("walks in front", ("walk", -60, 60, 14, False)),
          ("walks round, seen through behind", ("walk", 60, 300, 14, False)), ("walks round, with the hammer", ("walk", 60, 300, 14, True)),
          ("walks round, no shadows", ("walk", 60, 300, 14, False)), ("behind and still, seen through", ("stand", 180, 6)),
          ("behind and still, made solid", ("stand", 180, 6)), ("walks on his own feet", ("feet", 14)), ("stands and swings", ("swings", 14)), ("nearer and farther in front", ("approach", 40, 6, 24, 14)), ("far and still again", ("stand", 90, 14))]


def rows(text: str) -> list[list[float]]:
    return [[float(v) for v in r.split(",")] for r in text.split("\n", 1)[1].strip().split(";") if r and "out" not in r]


def pace(server: str, client: str) -> dict:
    """server rows t,x,z,y,yaw and client rows t,x,z,v,y,yaw while the server moves him: how evenly does the client see it?"""
    s, c = [(r[0], r[1], r[3], r[2], r[4]) for r in rows(server)], [(r[0], r[1], r[4], r[2], r[5]) for r in rows(client)]
    turned = lambda a, b: abs((b[4] - a[4] + 180) % 360 - 180)
    moved = lambda a, b: math.dist(a[1:4], b[1:4]) > 0.02 or turned(a, b) > 0.2
    busy = [b[0] for a, b in zip(s, s[1:]) if moved(a, b)]
    if not busy:
        return {"fault": "the server never moved him"}
    begin, end = busy[0], busy[-1]
    seen = [r for r in c if begin <= r[0] <= end + 400]
    steps = [(b[0] - a[0], math.dist(a[1:4], b[1:4]), turned(a, b)) for a, b in zip(seen, seen[1:])]
    change = [i for i, x in enumerate(steps) if x[1] > 0.02 or x[2] > 0.2]
    if not change:
        return {"fault": "the client never saw him move"}
    inside = steps[change[0]:change[-1] + 1]
    gaps, held = [], 0
    for ms, d, y in inside:
        held += ms
        if d > 0.02 or y > 0.2:
            gaps.append(held)
            held = 0
    p = lambda v, q: round(sorted(v)[min(len(v) - 1, int(len(v) * q))], 2)
    own = [(math.dist(a[1:4], b[1:4]), turned(a, b)) for a, b in zip(s, s[1:]) if moved(a, b)]
    return {"seconds": round((end - begin) / 1000, 2), "client_frames": len(inside), "frames_he_changed": len(gaps), "ms_between_changes_p50_p90_max": [p(gaps, .5), p(gaps, .9), max(gaps)],
            "studs_a_frame_p50_max": [p([x[1] for x in inside], .5), round(max(x[1] for x in inside), 2)], "degrees_a_frame_max": round(max(x[2] for x in inside), 1),
            "server_studs_a_step_max": round(max(x[0] for x in own), 2), "server_degrees_a_step_max": round(max(x[1] for x in own), 1)}


def main() -> None:
    log = {}
    with fp.Take() as take:
        def keep(name, value):
            log[name] = value
            take.note(name, json.dumps(value))
            take.out.mkdir(parents=True, exist_ok=True)
            (take.out / "boss_cost.json").write_text(json.dumps(log, indent=1), encoding="utf-8")

        def server(*args, script="QA_BossCost"):
            said = ", ".join(json.dumps(a) for a in args)
            return plain(take.luau(f'return game:GetService("ServerScriptService").{script}.Call:Invoke({said})', "Server"))

        def frames(name, solid=False):
            take.focus()
            keep(name, json.loads(plain(take.luau(f"_G.BC_Solid = {str(solid).lower()}\n" + FRAMES))))

        def portal():
            for which in ("cold", "again"):
                keep("lobby " + which, server("lobby"))
                time.sleep(12)
                if which == "cold":
                    go = threading.Thread(target=lambda: (time.sleep(7), keep("portal cold", server("portal"))))
                    go.start()
                    take.film("portal", 16)
                    go.join()
                else:
                    keep("portal again", server("portal"))
                time.sleep(4)

        def snow():
            stalls = lambda *a: server(*a, script="QA_RegionStalls")
            take.inject(HERE / "RegionStalls.server.luau")
            keep("watch", stalls("watch"))
            # first the two steps alone, on a piece of another region, so that nothing of the snow region is warm
            keep("alone, a cistern", stalls("alone", "Qasr_Cistern_Court__Body", True))
            keep("watch again", stalls("watch"))
            keep("go", stalls("go", -3314, -6461))
            there = time.time()
            for _ in range(8):  # it was read 55 s after the arrival then
                frames(f"snow, {time.time() - there:.0f} s after arriving")
            time.sleep(30)
            keep("snow stalls", json.loads(stalls("read")))
            for part in ("Base", "Walls", "Crown"):
                keep("alone, gate arch " + part, stalls("alone", "Frost_Gate_Arch__" + part, True))
            time.sleep(5)
            frames("snow, finished")
            take.still("snow")

        def rain():
            server("floor")
            time.sleep(4)
            for i, drops in enumerate((0, 150, 300, 600, 1200, 600, 300, 150, 0)):
                take.note("rain", plain(take.luau(RAIN % drops)))
                time.sleep(3)
                frames(f"rain {drops}, " + ("up" if i < 5 else "down"))
                if drops == 600 and i < 5:
                    take.still("rain_600")
            for name, lift in (("hush_plain", "false"), ("hush_lifted", "true")):
                take.luau(RAIN % 600)
                time.sleep(2)
                take.luau(HUSH % lift)
                keep(name, str(take.film(name, 14)))
            take.luau(RAIN % 0)

        def bulwark():
            server("floor")
            time.sleep(4)
            frames("nobody there")
            keep("bull", server("bull"))
            time.sleep(8)  # his textures
            for name, op in SCENES:
                if name.endswith("no shadows"):
                    server("shadows", False)
                server(*op)
                time.sleep(2)
                frames(name, name.endswith("solid"))
                if name.endswith("no shadows"):
                    server("shadows", True)
            take.still("bulwark")

        def movement():
            take.inject(shutil.copy(HERE / "RootPaceProbe.luau", take.out / "RootPace.server.luau"))  # by its name it goes to the server
            probe = (HERE / "RootPaceProbe.luau").read_text(encoding="utf-8")
            for how in ("walk", "turn", "lunge", "leap"):
                take.focus()
                take.luau('return game:GetService("ServerScriptService").QA_RootPace.Call:Invoke("start", "QA_Bull", 9, false)', "Server")
                time.sleep(0.5)
                take.luau('_G.RootPace_Step, _G.RootPace_Seconds = "arm", 8\n' + probe)
                server("move", how)
                time.sleep(10)
                both = (plain(take.luau('return game:GetService("ServerScriptService").QA_RootPace.Call:Invoke("read")', "Server")),
                        plain(take.luau('_G.RootPace_Step = "read"\n' + probe)))
                for side, text in zip(("server", "client"), both):
                    (take.out / f"pace_{how}_{side}.txt").write_text(text, encoding="utf-8")
                keep("pace " + how, pace(*both))

        def volley():
            take.inject(HERE / "BossProofPilot.server.luau")
            say = lambda command: take.luau(f'workspace:SetAttribute("ProofState", "") workspace:SetAttribute("ProofGo", "none") workspace:SetAttribute("ProofGo", {json.dumps(command)}) return "ok"', "Server")
            state = 'return tostring(string.find(tostring(workspace:GetAttribute("ProofState")), "%s") ~= nil)'
            say("open:AzureWyrm")
            take.wait_open(state % "open %-?%d", 130)
            boss = int(re.search(r"open (-?\d+)", take.luau('return tostring(workspace:GetAttribute("ProofState"))', "Server"))[1])
            time.sleep(25)
            take.in_frame("AzureWyrm")
            frames("his court, nobody strikes")
            for i, drops in enumerate((0, 600, 0, 600)):
                take.luau(RAIN % drops)
                time.sleep(3)
                say("cast:AzureWyrm_DescendingThunder")
                frames(f"volley {i + 1}, rain {drops}")
                keep(f"volley {i + 1} said", take.luau('return tostring(workspace:GetAttribute("ProofState"))', "Server"))
                time.sleep(4)
            for drops in (0, 600):
                take.luau(RAIN % drops)
                time.sleep(3)
                keep(f"single bolts said, rain {drops}", take.luau(SINGLES % boss, "Server"))
                time.sleep(1)
                frames(f"single bolts, rain {drops}")
                if not drops:
                    take.still("single_bolt")
                time.sleep(4)
            take.luau(RAIN % 0)
            take.still("volley_court")
            say("end:AzureWyrm")
            time.sleep(5)

        def profiler():  # last: reading it makes long frames of its own
            server("floor")
            time.sleep(4)
            server("walk", 60, 300, 40, True)
            time.sleep(1)
            script = (HERE / "LongFrames.luau").read_text(encoding="utf-8")
            keep("profiler", plain(take.luau('_G.MP_Over, _G.MP_Mode = 45, "start"\n' + script)))
            time.sleep(12)
            keep("long frames", plain(take.luau('_G.MP_Mode = "dump"\n' + script)))

        take.inject(HERE / "BossCost.server.luau")
        failed = 0
        for part in (portal, snow, rain, bulwark, movement, volley, profiler):
            try:
                part()
            except (Exception, fp.Refused) as e:  # noqa: BLE001  the other questions still want their answer
                failed += 1
                keep(part.__name__ + " FAILED", f"{type(e).__name__}: {e}")
    raise SystemExit(1 if failed else 0)


if __name__ == "__main__":
    if len(sys.argv) != 1:
        raise SystemExit(__doc__)
    main()

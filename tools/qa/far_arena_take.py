#!/usr/bin/env python3
"""Drust's arena off the map, one Play, booked as a film ticket (Studio in front, a quiet PC).

    python3 tools/qa/far_arena_take.py on     # the trial: gate, key, threshold, his waking, a minute of fight, a death and the way back, a win, out
    python3 tools/qa/far_arena_take.py off    # the same spot before the gate and the same steps toward it, switch off: only its frame times

"on" sets the Workspace attribute AsuraFarArenas in Edit for this Play alone (the game reads it as it loads) and takes it away again on the
way out, also after an error. Real key presses, the player's own camera. far_arena.json holds the seconds and frame times.
Evidence type: Studio, one player, throwaway saves, nothing saved.
"""
import json
import sys
import threading
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import film_preflight as fp  # noqa: E402

FLAG = 'workspace:SetAttribute("AsuraFarArenas", %s); return tostring(workspace:GetAttribute("AsuraFarArenas"))'
# One log for the whole Play: what happened when, and every frame. The far jump, the fight, the fall and the waking name themselves.
WATCH = '''local RS, Stats, plr = game:GetService("RunService"), game:GetService("Stats"), game:GetService("Players").LocalPlayer
local w = { events = {}, rows = {}, t0 = os.clock() }; _G.FA = w
function w.say(what) table.insert(w.events, { math.round((os.clock() - w.t0) * 100) / 100, what }) end
game:GetService("ProximityPromptService").PromptButtonHoldBegan:Connect(function(p) w.say("key held: " .. p.ActionText) end)
plr:GetAttributeChangedSignal("AsuraEncounter"):Connect(function() w.say("fight: " .. tostring(plr:GetAttribute("AsuraEncounter"))) end)
plr:GetAttributeChangedSignal("AsuraResult"):Connect(function() w.say("answer: " .. tostring(plr:GetAttribute("AsuraResult"))) end)
plr.CharacterAdded:Connect(function() w.say("awake again") end)
plr:GetPropertyChangedSignal("GameplayPaused"):Connect(function() w.say("pause screen " .. tostring(plr.GameplayPaused)) end)
local last, stood = nil, nil
RS.RenderStepped:Connect(function(dt)
	table.insert(w.rows, { os.clock() - w.t0, dt * 1000, Stats.RenderCPUFrameTime * 1000, Stats.RenderGPUFrameTime * 1000 })
	local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	if last and (root.Position - last).Magnitude > 128 then
		w.say(string.format("moved %d studs", (root.Position - last).Magnitude)); stood = root.Position
	elseif stood and (root.Position - stood).Magnitude > 1.5 then
		w.say("in control: first steps"); stood = nil
	end
	last = root.Position
end)
return "watching"'''
READ = '''local w, from = _G.FA, %s
local out, cols = {}, { {}, {}, {} }
local slow = {}
for _, r in w.rows do if r[1] >= from then
	for i = 1, 3 do table.insert(cols[i], r[i + 1]) end
	if r[2] > 50 then table.insert(slow, string.format("%%.0f@%%.1f", r[2], r[1])) end
end end
for i, name in { "ms", "cpu", "gpu" } do table.sort(cols[i]); local n = #cols[i]
	out[name] = { p50 = cols[i][math.ceil(n * 0.5)], p95 = cols[i][math.ceil(n * 0.95)], max = cols[i][n] } end
out.frames, out.over50, out.now = #cols[1], slow, os.clock() - w.t0
out.memory = game:GetService("Stats"):GetTotalMemoryUsageMb()
out.triangles = game:GetService("Stats").SceneTriangleCount
out.events = w.events
return game:GetService("HttpService"):JSONEncode(out)'''
# Walks him to a point with his own legs, for the way back from the altar (keys only know the camera's directions).
WALK = '''local plr, goal, t0 = game:GetService("Players").LocalPlayer, Vector3.new(%s, 0, %s), os.clock()
local RS = game:GetService("RunService")
RS:BindToRenderStep("QA_Walk", Enum.RenderPriority.Last.Value, function()
	local h, r = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid"), plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	if not h or not r then return end
	local d = Vector3.new(goal.X - r.Position.X, 0, goal.Z - r.Position.Z)
	if d.Magnitude < 4 or os.clock() - t0 > 25 then RS:UnbindFromRenderStep("QA_Walk"); _G.FA.say("walked there"); return end
	h:Move(d.Unit, false)
	workspace.CurrentCamera.CFrame = CFrame.lookAt(workspace.CurrentCamera.CFrame.Position, r.Position + d.Unit * 12)
end)
return "walks"'''
down, up, press = (lambda k, a=a: {"action": a, "key_code": k} for a in ("keyDown", "keyUp", "keyPress"))
wait = lambda s: {"action": "wait", "wait_time_ms": int(s * 1000)}
HOLD = [down("Z"), wait(0.7), up("Z")]  # InputMap: Interact


class FarTake(fp.Take):
    flag = False

    def tool(self, name, **args):
        if name == "start_stop_play" and args.get("is_start") and self.flag:
            self.note("switch", self.luau(FLAG % "true", "Edit"))
        return super().tool(name, **args)

    def __exit__(self, *a):
        try:
            super().__exit__(*a)
        finally:
            if self.flag and getattr(self, "sid", ""):
                time.sleep(3)
                self.note("switch taken away again", self.luau(FLAG % "nil", "Edit"))


def main() -> int:
    on = sys.argv[1] == "on"
    take, result = FarTake(), {}
    take.flag = on
    with take:
        take.inject(HERE / "FarArena.server.luau")

        def server(*args):
            said = ", ".join(json.dumps(a) for a in args)
            got = take.luau(f'return game:GetService("ServerScriptService").QA_FarArena.Call:Invoke({said})', "Server").strip('"')
            take.note(args[0], got)
            return got

        def keys(*actions):
            take.tool("user_keyboard_input", datamodel_type="Client", actions=list(actions))

        def read(name, since):
            result[name] = json.loads(take.luau(READ % since))
            r = result[name]
            take.note(name, {k: r[k] for k in ("ms", "cpu", "gpu", "frames", "memory", "triangles")})
            return r["now"]

        def part(name, seconds, *actions, after=None):
            """Films while the keys go down; its frames are read afterwards."""
            since = json.loads(take.luau(READ % 0))["now"]
            hands = threading.Thread(target=lambda: (time.sleep(1), keys(*actions) if actions else None, after and after()))
            hands.start()
            take.film(name, seconds)
            hands.join()
            read(name, since)
            server("state")

        server("gate")
        time.sleep(20)  # the ground round the gate streams in, and the far side with it
        take.luau(WATCH)
        take.obeys()
        server("gate")
        time.sleep(8)
        now = read("warm up", 0)
        time.sleep(12)
        now = read("standing at the gate", now)
        if not on:
            part("gate_off", 12, down("W"), wait(1.0), up("W"))
        else:
            server("safe", True)
            part("1_in", 16, down("W"), wait(1.2), up("W"), wait(0.5), *HOLD)
            take.still("new_place_threshold")
            part("1_waking", 14, down("W"), wait(3.6), up("W"))
            take.still("new_place_arena")
            fight = [press("X"), wait(0.4), down("W"), wait(2.0), up("W")] + [press("Q"), wait(0.9), down("W"), wait(0.8), up("W"), down("D"), wait(1.2), up("D")] * 5
            part("2_fight", 28, *fight)
            part("3_fight", 28, *fight[1:])
            take.still("fight")
            part("4_death", 28, after=lambda: (server("die"), time.sleep(6.5), take.luau(WALK % (-2128, -4720))))
            part("5_back_in", 20, *HOLD, wait(6), down("W"), wait(3.6), up("W"))
            server("safe", True)
            way_out = tuple(server("way out").split(", "))
            part("6_win", 28, after=lambda: server("win"))
            part("7_out", 24, wait(0.1), after=lambda: (take.luau(WALK % way_out), time.sleep(12), keys(*HOLD)))
            take.still("back_in_the_world")
        result["events"] = json.loads(take.luau(READ % 0))["events"]
        for t, what in result["events"]:
            take.note(f"{t:7.2f} s", what)
        take.out.mkdir(parents=True, exist_ok=True)
        (take.out / "far_arena.json").write_text(json.dumps(result, indent=1), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())

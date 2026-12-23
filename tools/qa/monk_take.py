"""Films of the Oath-Bound Monk, old against new, from the player's own camera (Combat, 23 Dec 2026).
    PYTHONUTF8=1 python3 tools/qa/monk_take.py [--dry] [clip ...]
Run only through the job queue (work/orch_v/queue/README.md), once the branch is landed and synced: the trial Monks need its
scripts in the open place. Nothing is saved: everything here is made in Play. About 10 minutes for every clip.
Each clip is under 29 s: old_lights (one button beats the old Monk), new_lights, deflect, dodge, heavy (into the long hand, and
through the listening hand), under (a light under the reaching hand), hands (the deflect clip with the marker and the words on
the plate hidden: can a watcher still name each blow before it lands?), pair (two, mixed answers, with the client's frame
times). --dry does all of it but the recording. take.json, beside the clips, holds each clip's tally, whether the Monk was in
frame, and the load. Player feel's clips show before their upload if its tools/qa/tell_clips.py is in the checkout."""
import json, os, sys, threading, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from film_preflight import TARGET, Take

CLIPS = {  # name: (what rises, the pilot's answer, seconds)
    "old_lights": ("old", "LightsOnly", 14), "new_lights": ("new", "LightsOnly", 20), "deflect": ("new", "Deflect", 22), "dodge": ("new", "Dodge", 22),
    "heavy": ("new", "Heavy", 22), "under": ("new", "Under", 24),
    "hands": ("new", "Deflect", 22), "pair": ("two", "Mixed", 24),
}
DRY = "--dry" in sys.argv
WANTED = [a for a in sys.argv[1:] if a != "--dry"] or list(CLIPS)
assert all(name in CLIPS for name in WANTED), "clips: " + ", ".join(CLIPS)
RISE = 3  # the camera is rolling before he rises, so the clip opens on an empty yard


FRAMES = """local run, times, last = game:GetService("RunService"), {}, os.clock()
local c = run.RenderStepped:Connect(function() local t = os.clock(); table.insert(times, (t - last) * 1000); last = t end)
task.wait(6); c:Disconnect(); table.sort(times)
local n = #times
if n < 10 then return "too few frames" end
return string.format("fps %.0f  p50 %.1f ms  p95 %.1f ms  worst %.1f ms", n / 6, times[math.ceil(n * 0.5)], times[math.ceil(n * 0.95)], times[n])"""
# A flat yard of his own monastery; the foes that live there stand down for this Play, so only the trial's Monks fight.
STAGE = """local C = require(game:GetService("ServerScriptService"):FindFirstChild("CharacterService", true))
local W = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.WorldDefinitions)
local p = W.spawnById("DM_Monk_Courtyard_B").Placement
workspace:SetAttribute("MonkStage", Vector3.new(p.X, p.Y, p.Z))
local s = Instance.new("Script"); s.Name = "MonkStage"
s.Source = [==[local C = require(game:GetService("ServerScriptService"):FindFirstChild("CharacterService", true))
local at = workspace:GetAttribute("MonkStage")
local player = game:GetService("Players"):GetPlayers()[1]
pcall(player.RequestStreamAroundAsync, player, at, 8)
C.Teleport(C.GetEntityByModel(player.Character), CFrame.new(at + Vector3.new(0, 3, 16), at + Vector3.new(0, 3, 0)))
while true do
	for id, e in C.Entities() do
		local name = e.Model.Name
		local trial = (name == "Old Monk" or name == "New Monk") and workspace:GetAttribute("AsuraFoeTrial") ~= ""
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


def attr(take, name, value):
    take.luau(f'workspace:SetAttribute("{name}", {json.dumps(value)}) return "ok"', "Server")


def fight(take, name, row):
    """Raises the Monk, locks on and starts the pilot while film() records."""
    rises, answer, seconds = CLIPS[name]
    if name == "hands":
        row["bare"] = take.luau(BARE % (seconds + RISE))
    time.sleep(RISE)
    attr(take, "AsuraFoeTrial", rises)
    time.sleep(1)
    take.tool("user_keyboard_input", datamodel_type="Client", actions=[{"action": "keyPress", "key_code": "X"}])  # lock on
    attr(take, "MonkPilot", answer)
    who = "Old Monk" if rises == "old" else "New Monk"
    row["target"] = take.luau(TARGET % (who, who))
    if name == "pair":
        row["frames"] = take.luau(FRAMES)


with Take() as take:
    log = {}
    if "ok" not in take.luau('local s = game:GetService("ServerScriptService"):FindFirstChild("FoeTrial", true) return s and "ok" or "missing"', "Server"):
        raise SystemExit("this place has no FoeTrial yet: land and sync the branch first")
    take.note("stage", take.luau(STAGE, "Server"))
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
        attr(take, "MonkPilot", "")
        attr(take, "AsuraFoeTrial", "")
        act = threading.Thread(target=fight, args=(take, name, row))
        act.start()
        if DRY:
            time.sleep(seconds)
        else:
            row["video"] = str(take.film(name, seconds))
        act.join()
        row["tally"] = take.luau('return tostring(workspace:GetAttribute("MonkTally"))', "Server")
        log[name] = row
        take.note(name, row)
        take.out.mkdir(parents=True, exist_ok=True)
        (take.out / "take.json").write_text(json.dumps(log, indent=1), encoding="utf-8")

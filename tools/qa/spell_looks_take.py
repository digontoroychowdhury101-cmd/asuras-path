"""Films the old and new look of every reworked spell and boss blow, and reads frame time with six foes.

    python tools/qa/spell_looks_take.py            # through tools/job_queue.py only, kind film

The effect modules of THIS checkout go into a copy of the controllers inside Play, so nothing unlanded touches Edit.
The load take runs twice without recording first: the first run proves the script and fetches the pictures, the second is the
frame time that counts. Any failure ends the job before a second of film.
"""
from __future__ import annotations

import subprocess
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from film_preflight import Refused, Take

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
CONTROLLERS = ROOT / "src/client/Controllers"
MODULES = ("SpellFx", "SkillAudio", "SpellShows", "BossImpacts", "SkillShowcase")
FILM = (HERE / "SpellLooksFilm.client.luau").read_text(encoding="utf-8")
STAGE = """local from = game:GetService("Players").LocalPlayer.PlayerScripts:FindFirstChild("Controllers", true)
local stage = Instance.new("Folder"); stage.Name = "FilmControllers"
for _, m in from:GetChildren() do
	if m:IsA("ModuleScript") then
		local c = m:Clone()
		for _, d in c:GetDescendants() do if d:IsA("LuaSourceContainer") and not d:IsA("ModuleScript") then d:Destroy() end end
		c.Parent = stage
	end
end
stage.Parent = from.Parent
return "staged " .. #stage:GetChildren()"""
PUT = """local stage = game:GetService("Players").LocalPlayer.PlayerScripts:FindFirstChild("FilmControllers", true)
local m = stage:FindFirstChild("%s") or Instance.new("ModuleScript")
m.Name = "%s"; m.Source = [==[
%s]==]; m.Parent = stage
return "put %s " .. #m.Source"""
STAND = """local a = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld).Altars.Altar_MonasteryGate.Spawn
local pl = game:GetService("Players"):GetPlayers()[1]
pcall(pl.RequestStreamAroundAsync, pl, Vector3.new(a.X, a.Y, a.Z), 8)
pl.Character:PivotTo(CFrame.new(a.X, a.Y + 1, a.Z))
return 'moved'"""
WHERE = """local r = game:GetService("Players").LocalPlayer.Character.HumanoidRootPart.Position
local L = game:GetService("Lighting")
return string.format("%.0f,%.0f,%.0f clock %.1f brightness %.2f", r.X, r.Y, r.Z, L.ClockTime, L.Brightness)"""
# Skarn's white square (23 Dec): two strips appear at the same moment, each on its picture's first use in this Play. The left one
# is drawn cold, the right one was fetched ahead as WyrmEffects now does. Left should start as a flat square, right as a crack.
FIRST_USE = """game:GetService("ContentProvider"):PreloadAsync({ "rbxassetid://127976703967127" })
local at = workspace.CurrentCamera.CFrame * CFrame.new(0, 0, -14)
local p = Instance.new("Part"); p.Anchored, p.CanCollide, p.Transparency, p.CFrame, p.Parent = true, false, 1, at, workspace
for x, id in { [-4] = 131825078404642, [4] = 127976703967127 } do
	local a, b, s = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	a.Position, b.Position, a.Parent, b.Parent = Vector3.new(x, -3, 0), Vector3.new(x, 3, 0), p, p
	s.Attachment0, s.Attachment1, s.Texture, s.Width0, s.Width1, s.FaceCamera = a, b, "rbxassetid://" .. id, 6, 6, true
	s.TextureMode, s.TextureLength, s.LightEmission, s.LightInfluence, s.Transparency, s.Parent = Enum.TextureMode.Stretch, 1, 0, 0, NumberSequence.new(0), p
end
task.wait(4); p:Destroy()
return 'first use drawn'"""
# The first-death lesson would sit over the picture.
HIDE = """for _, d in game:GetService("Players").LocalPlayer.PlayerGui:GetDescendants() do
	if d:IsA("TextLabel") and string.find(string.upper(d.Text), "WHAT DEATH TAKES", 1, true) then
		local f = d:FindFirstAncestorWhichIsA("Frame"); if f then f.Visible = false end
	end
end
return 'ok'"""


def run(take: Take, number: int, lead: float = 0) -> str:
    time.sleep(lead)
    got = take.luau(f"local TAKE = {number}\n{FILM}")
    take.note(f"take {number}", got)
    if f"take {number} done" not in got:
        raise Refused(f"the film script failed in take {number}: {got[:400]}")
    return got


def main() -> None:
    commit = subprocess.run(["git", "-C", str(ROOT), "log", "-1", "--format=%h %s"], capture_output=True, text=True).stdout.strip()
    with Take() as take:
        take.note("commit", commit)
        take.note("stage", take.luau(STAGE))
        for name in MODULES:
            got = take.luau(PUT % (name, name, (CONTROLLERS / f"{name}.luau").read_text(encoding="utf-8"), name))
            take.note("module", got)
            if not got.startswith("put "):
                raise Refused(f"{name} would not go into Play: {got[:300]}")
        take.note("stand", take.luau(STAND, "Server"))
        time.sleep(20)  # the glade streams in
        take.note("at", take.luau(WHERE))
        take.textures("{ workspace }")
        take.luau(HIDE)
        take.focus()
        with ThreadPoolExecutor(1) as pool:
            job = pool.submit(lambda: (time.sleep(6), take.luau(FIRST_USE))[1])
            take.film("first_use", 9)
            take.note("first use", job.result())
        run(take, 7)
        lines = [run(take, 7)]
        take.still("glade")
        for number in range(1, 8):
            take.luau(HIDE)
            with ThreadPoolExecutor(1) as pool:
                # shortcut: a fixed lead, because film() focuses and checks the view for about 5 s before it records
                job = pool.submit(run, take, number, 5)
                take.film(f"take{number}", 28)
                lines.append(job.result())
        (take.out / "frame_time.txt").write_text(commit + "\nUnrecorded load take first, then takes 1 to 7 while recording.\n\n" + "\n\n".join(lines), encoding="utf-8")
        print("OUT", take.out)


if __name__ == "__main__":
    main()

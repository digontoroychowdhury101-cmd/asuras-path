"""Films the old and new look of every reworked spell and boss blow, and reads frame time with six foes.

    python tools/qa/spell_looks_take.py            # through tools/job_queue.py only, kind film
    python tools/qa/spell_looks_take.py 12 13      # only these takes

The effect modules of this checkout's last commit go into a copy of the controllers inside Play, so nothing unlanded touches Edit.
The load take runs twice without recording first: the first run proves the script and fetches the pictures, the second is the
frame time that counts. Any failure ends the job before a second of film.
"""
from __future__ import annotations

import shutil
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

from film_preflight import Refused, Take

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
MODULES = ("SkillKit", "SpellFx", "SkillAudio", "SpellShows", "BossImpacts", "SkillShowcase", "HitLooks", "SanguineCombat", "SanguineMagic",
           "BladeSmear", "TwinLanes", "GroundWarning", "BossEffects", "WyrmEffects", "WuEffects", "SkyShows", "WeaponTrails", "ArtLooks",
           "SunShots", "SanguineGeometry", "CombatSurfaces")  # every controller changed on this branch that one of these requires


def committed(path: str) -> str:
    """The last commit's text, not the working copy's: helpers may be part way through an edit while this films."""
    return subprocess.run(["git", "-C", str(ROOT), "show", f"HEAD:{path}"], capture_output=True, check=True).stdout.decode("utf-8").replace("\r\n", "\n")


FILM = committed("tools/qa/SpellLooksFilm.client.luau")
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
STAND = """local a = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld).%s
local pl = game:GetService("Players"):GetPlayers()[1]
pcall(pl.RequestStreamAroundAsync, pl, Vector3.new(a.X, a.Y, a.Z), 8)
pl.Character:PivotTo(CFrame.new(a.X, a.Y + 1, a.Z))
return 'moved'"""
STONE, GRASS = "Altars.Altar_MonasteryGate.Spawn", "Courts.TwinSentinels.Gate.Outside"  # outside the Twins' court: nobody without a fight may stand in it
ON_GRASS = (21, 24)  # the takes that are filmed there
HESTER, HERS = "Courts.SovereignWu.Gate.Outside", (29, 30, 31, 32)  # the player waits at her gate, the film script takes the picture in her court
QUICK = {23, 24, 25, 26, 27, 28, *HERS}  # one short look: no first-use picture, no proof, no load test
WHERE = """local r = game:GetService("Players").LocalPlayer.Character.HumanoidRootPart.Position
local L = game:GetService("Lighting")
local q = RaycastParams.new(); q.FilterDescendantsInstances = { game:GetService("Players").LocalPlayer.Character }
local hit = workspace:Raycast(r, Vector3.new(0, -12, 0), q)
return string.format("%.0f,%.0f,%.0f clock %.1f brightness %.2f on %s", r.X, r.Y, r.Z, L.ClockTime, L.Brightness, if hit then hit.Material.Name else "nothing")"""
# Skarn's white square (23 Dec): two strips appear at the same moment, each on its picture's first use in this Play. The left one
# is drawn cold, the right one was fetched ahead as WyrmEffects now does. Left should start as a flat square, right as a crack.
# Above them lies the torn streak every new edge is drawn with, its attachments' Y upward: its bright side should be the LOWER one,
# as the offline viewer has it. If it is the upper one, the new edges are all drawn inside out.
FIRST_USE = """game:GetService("ContentProvider"):PreloadAsync({ "rbxassetid://127976703967127" })
local at = workspace.CurrentCamera.CFrame * CFrame.new(0, 0, -14)
local p = Instance.new("Part"); p.Anchored, p.CanCollide, p.Transparency, p.CFrame, p.Parent = true, false, 1, at, workspace
for x, id in { [-4] = 131825078404642, [4] = 127976703967127 } do
	local a, b, s = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	a.Position, b.Position, a.Parent, b.Parent = Vector3.new(x, -3, 0), Vector3.new(x, 3, 0), p, p
	s.Attachment0, s.Attachment1, s.Texture, s.Width0, s.Width1, s.FaceCamera = a, b, "rbxassetid://" .. id, 6, 6, true
	s.TextureMode, s.TextureLength, s.LightEmission, s.LightInfluence, s.Transparency, s.Parent = Enum.TextureMode.Stretch, 1, 0, 0, NumberSequence.new(0), p
end
local c, d, t = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
c.Position, d.Position, c.Parent, d.Parent = Vector3.new(-6, 5, 0), Vector3.new(6, 5, 0), p, p
t.Attachment0, t.Attachment1, t.Texture, t.Width0, t.Width1, t.FaceCamera = c, d, "rbxassetid://72864526467906", 2.5, 2.5, false
t.TextureMode, t.TextureLength, t.LightEmission, t.LightInfluence, t.Transparency, t.Parent = Enum.TextureMode.Stretch, 1, 0, 0, NumberSequence.new(0), p
task.wait(4); p:Destroy()
return 'first use drawn'"""
# The quick takes skip all that: without this the first lane of a Play is drawn before its pictures have come, as flat boards (film 326).
WARM = """local Fx = require(game:GetService("Players").LocalPlayer.PlayerScripts:FindFirstChild("FilmControllers", true).SpellFx)
Fx.preload()
local ids, till, left = {}, os.clock() + 8, 0
for _, id in Fx.TEX do for _, one in if type(id) == "table" then id else { id } do table.insert(ids, one) end end
repeat
	task.wait(0.1)
	left = 0
	for _, id in ids do if not Fx.arrived(id) then left += 1 end end
until left == 0 or os.clock() > till
return string.format("%d of %d fetched", #ids - left, #ids)"""
# The first-death lesson would sit over the picture.
HIDE = """for _, d in game:GetService("Players").LocalPlayer.PlayerGui:GetDescendants() do
	if d:IsA("TextLabel") and string.find(string.upper(d.Text), "WHAT DEATH TAKES", 1, true) then
		local f = d:FindFirstAncestorWhichIsA("Frame"); if f then f.Visible = false end
	end
end
return 'ok'"""


def run(take: Take, number: int, lead: float = 0) -> str:
    time.sleep(lead)
    told = take.luau(f"local TAKE = {number}\n{FILM}").splitlines()
    marks = [line[5:] for line in told if line.startswith("MARK ")]  # for mark_contrast.py, not for a reader
    got = "\n".join(line for line in told if not line.startswith("MARK "))
    take.note(f"take {number}", got)
    if f"take {number} done" not in got:
        raise Refused(f"the film script failed in take {number}: {got[:400]}")
    if marks:
        take.out.mkdir(parents=True, exist_ok=True)
        (take.out / f"take{number}.marks").write_text("\n".join(marks), encoding="utf-8")
    return got


def changed(before: Path, after: Path) -> float:
    """Share of the picture that differs, leaving out the caption at the top."""
    a, b = (np.asarray(Image.open(p).convert("RGB").resize((480, 270)), dtype=int)[60:] for p in (before, after))
    return float((np.abs(a - b).max(axis=2) > 30).mean())


def prove(take: Take, number: int) -> None:
    """One look of this take, unrecorded: a picture before it and pictures during it. No visible change, no film."""
    with ThreadPoolExecutor(1) as pool:
        job = pool.submit(lambda: take.luau(f"local TAKE, PROVE = {number}, true\n{FILM}"))
        take.until("ready", lambda: "yes" if job.done() or "true" in take.luau('return tostring(workspace:GetAttribute("FilmReady"))') else "", 60)
        if job.done():
            raise Refused(f"the film script failed in take {number}: {job.result()[:400]}")
        before = take.still(f"prove{number}_before")
        take.luau('workspace:SetAttribute("FilmGo", true) return "go"')
        shots = []
        while not job.done() and len(shots) < 8:
            shots.append(take.still(f"prove{number}_{len(shots) + 1}"))
        got = job.result()
    share = max((changed(before, s) for s in shots), default=0.0)
    take.note(f"proof {number}", f"{share:.1%} of the picture changed; {got}")
    if f"take {number} done" not in got or "NOTHING IN VIEW" in got or share < 0.01:
        raise Refused(f"take {number}: the look is not in the picture ({share:.1%} changed): {got[:400]}")


def main() -> None:
    wanted = [int(n) for n in sys.argv[1:]] or list(range(1, 23))
    if 8 in wanted and 20 not in wanted:
        wanted.insert(wanted.index(8) + 1, 20)  # a boss's wave is judged with his warnings: one switch turns both on
    commit = subprocess.run(["git", "-C", str(ROOT), "log", "-1", "--format=%h %s"], capture_output=True, text=True).stdout.strip()
    sources = {name: committed(f"src/client/Controllers/{name}.luau") for name in MODULES}  # one commit, read before Play starts
    with Take() as take:
        take.note("commit", commit)
        take.note("stage", take.luau(STAGE))
        for name in MODULES:
            got = take.luau(PUT % (name, name, sources[name], name))
            take.note("module", got)
            if not got.startswith("put "):
                raise Refused(f"{name} would not go into Play: {got[:300]}")
        take.note("stand", take.luau(STAND % STONE, "Server"))
        time.sleep(20)  # the glade streams in
        take.note("at", take.luau(WHERE))
        take.textures("{ workspace }")
        take.luau(HIDE)
        take.focus()
        lines = []
        if not set(wanted) <= QUICK:
            with ThreadPoolExecutor(1) as pool:
                job = pool.submit(lambda: (time.sleep(6), take.luau(FIRST_USE))[1])
                take.film("first_use", 9)
                take.note("first use", job.result())
            for number in [n for n in wanted if n <= 6 or 12 <= n <= 15 or n == 20] or wanted[:1]:  # spells; the small looks are over too fast for a still
                prove(take, number)
            run(take, 7)
            lines.append(run(take, 7))
            take.still("glade")
        else:
            take.note("pictures", take.luau(WARM))
        spot = STONE
        for number in wanted:
            place = GRASS if number in ON_GRASS else HESTER if number in HERS else STONE
            if spot != place:  # and back again: takes 25 to 28 may follow 24
                spot = place
                take.note("stand", take.luau(STAND % spot, "Server"))
                time.sleep(20)
                take.note("at", take.luau(WHERE))
            take.luau(HIDE)
            with ThreadPoolExecutor(1) as pool:
                # shortcut: a fixed lead, because film() focuses and checks the view for about 5 s before it records
                job = pool.submit(run, take, number, 5)
                take.film(f"take{number}", 28)
                lines.append(job.result())
            (take.out / "frame_time.txt").write_text(  # after every take, so a later failure keeps the earlier ones
                commit + f"\nUnrecorded load take first, then takes {wanted} while recording.\n\n" + "\n\n".join(lines), encoding="utf-8")
    # The sheets are cut here, with Play closed but in this film's own slot: nobody may cut pictures while another chat films.
    for number in wanted if shutil.which("ffmpeg") else []:
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(take.out / f"take{number}.mp4"), "-vf", "fps=2,scale=800:-1,tile=4x5",
                        str(take.out / f"take{number}_%d.jpg")], check=False)
    # Can a player see where it hurts? Every take with a warning or a wave in it left its marks. No failure here may cost the film.
    marks = []
    for number in [n for n in wanted if (take.out / f"take{n}.marks").exists()]:
        try:
            from mark_contrast import measure  # here, so a fault in that file cannot stop a film from starting
            marks += [f"take {number}", *measure(take.out / f"take{number}.mp4", []), ""]
        except Exception as why:
            marks += [f"take {number}: not measured, {type(why).__name__}: {why}", ""]
        (take.out / "marks.txt").write_text("\n".join(marks), encoding="utf-8")
    if marks:
        take.note("marks", "\n" + "\n".join(marks))
    print("OUT", take.out)


if __name__ == "__main__":
    main()

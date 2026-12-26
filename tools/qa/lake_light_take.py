#!/usr/bin/env python3
"""Anselm's lake in its new look beside today's, in one Play; a film ticket. Nothing is saved.

    python tools/qa/lake_light_take.py [--faces FOLDER]

This checkout's look goes into the running Play as copies. Without --faces it first takes the six views of our own cave from the middle
of the lake, finds out with labelled pictures how the sky lays its six faces, turns the views to fit, and lends them to every Studio
version on this PC (rbxasset://textures/asuras/look/...): no upload. Then stills in both forms, the lamp shadows with the global ones on
and off, frame times at three graphics levels, one short film each. Output: ASURA_FILM_OUT, else work/films/MMDD-HHMM."""
import argparse
import json
import os
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import film_preflight as fp  # noqa: E402
from human_playtest import INSERT  # noqa: E402
from PIL import Image, ImageChops, ImageStat  # noqa: E402
from boss_cost_take import FRAMES  # noqa: E402
from enemy_cost_take import plain  # noqa: E402

SRC = HERE.parents[1] / "src"
SHARED = 'game:GetService("ReplicatedStorage").AsurasPath.Shared'
SERVICES = 'game:GetService("ServerScriptService").AsurasPath.Services'
CONTROLLERS = 'game:GetService("Players").LocalPlayer.PlayerScripts:FindFirstChild("Controllers", true)'
COPIES = [("Server", SHARED, "LakeLook", "shared/LakeLook.luau"), ("Server", SHARED, "QA_LakeProfiles", "shared/EnvironmentProfiles.luau"),
          ("Server", SERVICES, "QA_ArenaLighting", "server/Services/ArenaLighting.luau"), ("Client", CONTROLLERS, "LakeFigures", "client/Controllers/LakeFigures.luau"),
          ("Client", CONTROLLERS, "LakeBrothers", "client/Controllers/LakeBrothers.luau"),
          ("Client", CONTROLLERS, "LakeLight", "client/Controllers/LakeLight.luau"),
          ("Client", CONTROLLERS, "QA_LakeEnvironment", "client/Controllers/EnvironmentController.luau")]
WAYS = {"east": "1,0,0", "west": "-1,0,0", "up": "0,1,0", "down": "0,-1,0", "south": "0,0,1", "north": "0,0,-1"}
SIDES = {"Bk": (255, 255, 255), "Dn": (0, 0, 0), "Ft": (255, 0, 255), "Lf": (0, 255, 255), "Rt": (255, 128, 0), "Up": (128, 128, 128)}
CORNERS = [(255, 0, 0), (0, 200, 0), (0, 0, 255), (255, 255, 0)]  # top left, top right, bottom left, bottom right
T = Image.Transpose
TURNS = [[], [T.ROTATE_90], [T.ROTATE_180], [T.ROTATE_270], [T.FLIP_LEFT_RIGHT], [T.FLIP_TOP_BOTTOM], [T.TRANSPOSE], [T.TRANSVERSE]]
BACK = {T.ROTATE_90: T.ROTATE_270, T.ROTATE_270: T.ROTATE_90}
LEVELS = '''local r = settings().Rendering
_G.QA_Was = _G.QA_Was or { r.QualityLevel, r.EditQualityLevel }
r.QualityLevel, r.EditQualityLevel = %s, %s
return r.QualityLevel.Name .. " " .. r.EditQualityLevel.Name'''
READ = '''local L, out = game:GetService("Lighting"), {}
local folder = workspace:FindFirstChild("AsuraLakeLight")
for _, d in if folder then folder:GetDescendants() else {} do if d:IsA("Light") then table.insert(out, string.format("%s r%.0f b%.1f %s", d.Parent.Name, d.Range, d.Brightness, tostring(d.Shadows))) end end
local far = Instance.new("PointLight"); far.Range = 200
local fill, lit = 0, 0
for _, f in game:GetService("CollectionService"):GetTagged("AsuraArenaFill") do if f:GetAttribute("AsuraDoused") then fill += 1; if f.Enabled then lit += 1 end end end
local stands = workspace.AsuraArenaLighting:FindFirstChild("AnselmLanterns")
local w = workspace.Terrain
return string.format("shadows %s brightness %.2f ambient %s exposure %.2f clock %.2f | %s | lanterns %d | fills off %d still lit %d | a range of 200 reads %.0f | water %s %.2f | sky %s",
	tostring(L.GlobalShadows), L.Brightness, tostring(L.Ambient), L.ExposureCompensation, L.ClockTime, table.concat(out, ", "), if stands then #stands:GetChildren() else 0,
	fill, lit, far.Range, tostring(w.WaterColor), w.WaterTransparency, L:FindFirstChildOfClass("Sky").SkyboxFt)'''

# As in anselm_take.py, which films as soon as it is imported.
LAKE = 'return tostring(workspace:GetAttribute("AsuraShenLake"))'
RELIC = '''local pr = workspace:FindFirstChild("TakeShenRelic", true)
local pl = game:GetService("Players"):GetPlayers()[1]
if not pr then
	local r = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld).shenLake().Relic
	pcall(pl.RequestStreamAroundAsync, pl, Vector3.new(r.X, r.Y, r.Z), 8)
	return "no prompt"
end
local at = pr.Parent.Position + Vector3.yAxis
pcall(pl.RequestStreamAroundAsync, pl, at, 8)
pl.Character:PivotTo(CFrame.new(at + pr.Parent.CFrame.LookVector * 4, at)); return "at relic"'''
WADE = '''local g = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld).shenLake().Gate.Inside
local pl = game:GetService("Players"):GetPlayers()[1]
pcall(pl.RequestStreamAroundAsync, pl, Vector3.new(g.X, g.Y, g.Z), 8)
pl.Character:PivotTo(CFrame.new(g.X, g.Y, g.Z)); return "in the arena"'''
FORM2 = '''for _, m in workspace:GetDescendants() do
	if m:IsA("Model") and m:GetAttribute("AsuraEncounter") == "GrandmasterShen" and m:GetAttribute("AsuraBossPhase") == 2 then return "true" end
end
return "false"'''


class LakeTake(fp.Take):
    def inject(self, path) -> None:
        """By the id of the window this take runs in: qa_inject picks one by its name, and any open one if none fits (Orchestrator, 26 Dec 2026)."""
        path = Path(path)
        name, source = "QA_" + path.name.split(".")[0], path.read_text(encoding="utf-8")
        if "]==]" in source:
            raise fp.Refused(f"{name} holds the mark that ends a long string")
        server = path.name.endswith(".server.luau")
        holder = 'game:GetService("ServerScriptService")' if server else 'game:GetService("Players").LocalPlayer:WaitForChild("PlayerScripts")'
        got = self.luau(INSERT % (holder, name, "Script" if server else "LocalScript", name, source, name), "Server" if server else "Client")
        if f"inserted {name}" not in got:
            raise fp.Refused(f"{path} would not start: {got[-300:]}")
        self.note("inject", f"{path.name} into {self.sid}")


def put(take, side: str, where: str, name: str, source: str) -> None:
    take.luau('_G.QA_Source = "" return 1', side)
    for i in range(0, len(source), 50000):
        take.luau("_G.QA_Source ..= [==[\n" + source[i:i + 50000] + "]==] return 1", side)
    got = plain(take.luau(f'''local m = Instance.new("ModuleScript")
m.Name, m.Source, m.Parent = "{name}", _G.QA_Source, {where}
return tostring(#m.Source)''', side))
    take.note("copy", f"{name} {got} bytes")
    if got != str(len(source.encode("utf-8"))):
        raise fp.Refused(f"{name} did not arrive whole")


def attr(take, name, value, side="Client") -> None:
    take.luau(f'workspace:SetAttribute("{name}", {"nil" if value is None else json.dumps(value)}) return 1', side)


def lend(folder: str, pictures: dict) -> None:
    """rbxasset:// reads from the folder of the Studio that runs; which version that is does not matter this way."""
    for studio in (Path(os.environ["LOCALAPPDATA"]) / "Roblox/Versions").glob("*/RobloxStudioBeta.exe"):
        to = studio.parent / "content/textures/asuras/look" / folder
        to.mkdir(parents=True, exist_ok=True)
        for side, picture in pictures.items():
            picture.save(to / f"{side}.png")


def label(colour) -> Image.Image:
    im = Image.new("RGB", (512, 512))
    for i, c in enumerate(CORNERS):
        im.paste(c, (256 * (i % 2), 256 * (i // 2), 256 * (i % 2) + 256, 256 * (i // 2) + 256))
    im.paste(colour, (176, 176, 336, 336))
    return im


def nearest(rgb, among) -> int:
    return min(range(len(among)), key=lambda i: sum((a - b) ** 2 for a, b in zip(rgb, among[i])))


def lay(im: Image.Image, turns) -> Image.Image:
    for t in turns:
        im = im.transpose(t)
    return im


def fit(shown: Image.Image) -> tuple[str, list]:
    """Which face lies in this direction, and how it was turned to lie there."""
    s = shown.size[0]
    middle = lambda x, y: ImageStat.Stat(shown.crop((int(x * s) - 12, int(y * s) - 12, int(x * s) + 12, int(y * s) + 12))).mean
    face = list(SIDES)[nearest(middle(.5, .5), list(SIDES.values()))]
    seen = [nearest(middle(x, y), CORNERS) for x, y in ((.15, .15), (.85, .15), (.15, .85), (.85, .85))]
    small = Image.new("L", (2, 2))
    small.putdata([0, 1, 2, 3])
    for turns in TURNS:
        if list(lay(small, turns).tobytes()) == seen:
            return face, turns
    raise fp.Refused(f"the sky's face {face} cannot be read: corners {seen}")


def views(take, name: str, wait: float = 1.2) -> dict:
    got = {}
    for way, towards in WAYS.items():
        attr(take, "QA_Cam", towards)
        time.sleep(wait)
        im = Image.open(take.still(f"{name}_{way}")).convert("RGB")
        w, h = im.size
        got[way] = im.crop(((w - h) // 2, 0, (w - h) // 2 + h, h))
    return got


def cave_faces(take, result) -> None:
    folder = time.strftime("cave%m%d%H%M")
    attr(take, "QA_Bare", True)
    scene = views(take, "cave")
    lend(folder + "_test", {side: label(c) for side, c in SIDES.items()})
    attr(take, "QA_Faces", folder + "_test")
    take.luau('''local L = game:GetService("Lighting")
_G.QA_Light = { L.ExposureCompensation, L.CB_Atmosphere.Density, L.CB_Atmosphere.Haze, L.CB_Atmosphere.Offset }
L.ExposureCompensation, L.CB_Atmosphere.Density, L.CB_Atmosphere.Haze, L.CB_Atmosphere.Offset = 0, 0, 0, 0
L.CB_ColorCorrection.Enabled, L.CB_Bloom.Enabled = false, false return 1''')
    attr(take, "QA_Sky", True)
    time.sleep(5)
    faces, how = {}, {}
    try:
        for way, shown in views(take, "label").items():
            side, turns = fit(shown)
            how[way] = f"{side} {[t.name for t in turns]}"
            faces[side] = lay(scene[way], [BACK.get(t, t) for t in reversed(turns)])
        take.note("faces", how)
        if len(faces) != 6:
            raise fp.Refused(f"two directions show the same face: {how}")
        lend(folder, faces)
        for side, picture in faces.items():
            picture.save(take.out / f"face_{side}.png")
        attr(take, "QA_Faces", folder)
        time.sleep(5)
        off = {way: round(sum(ImageStat.Stat(ImageChops.difference(im.resize((64, 64)), scene[way].resize((64, 64)))).mean) / 3, 1) for way, im in views(take, "sky").items()}
        result["faces"] = {"folder": folder, "lie": how, "difference of 255": off}
        take.note("sky against the cave, of 255", off)
    finally:
        take.luau('''local L, was = game:GetService("Lighting"), _G.QA_Light
L.ExposureCompensation, L.CB_Atmosphere.Density, L.CB_Atmosphere.Haze, L.CB_Atmosphere.Offset = table.unpack(was)
L.CB_ColorCorrection.Enabled, L.CB_Bloom.Enabled = true, true return 1''')
        attr(take, "QA_Sky", None)
        attr(take, "QA_Bare", None)
        attr(take, "QA_Cam", "")


def main() -> int:
    args = argparse.ArgumentParser()
    args.add_argument("--faces")
    args = args.parse_args()
    result = {}
    with LakeTake() as take:
        def look(on: bool) -> None:
            attr(take, "AsuraLakeLook", on, "Server")
            time.sleep(5)

        def pictures(name: str, *cams) -> None:
            for cam in cams:
                attr(take, "QA_Cam", cam)
                time.sleep(1.5)
                take.still(f"{cam}_{name}")
            result[name] = plain(take.luau(READ))
            take.note(name, result[name])

        for side, where, name, path in COPIES:
            source = (SRC / path).read_text(encoding="utf-8")
            put(take, side, where, name, source.replace("Shared.Shared.EnvironmentProfiles)", "Shared.Shared.QA_LakeProfiles)"))
        take.inject(HERE / "LakeTrial.server.luau")
        take.inject(HERE / "LakeTrial.client.luau")
        take.wait_open('return tostring(workspace:GetAttribute("QA_LakeClient") == true)', 30, "Client")
        take.wait_open('return tostring(workspace:GetAttribute("QA_LakeServer") == true)', 30)
        take.inject(HERE / "AnselmPilot.server.luau")
        for _ in range(6):
            take.note("relic", take.luau(RELIC, "Server"))
            time.sleep(4)
            take.focus()
            take.tool("user_keyboard_input", datamodel_type="Client", actions=[{"action": "keyDown", "key_code": "Z"},
                      {"action": "wait", "wait_time_ms": 2500}, {"action": "keyUp", "key_code": "Z"}])
            time.sleep(1)
            if "Dormant" not in take.luau(LAKE, "Server"):
                break
        else:
            raise fp.Refused("the relic was never taken, so the lake never stilled")
        take.luau(WADE.replace("Gate.Inside", "Gate.Outside"), "Server")
        take.wait_open('return tostring(workspace:GetAttribute("AsuraShenLake") == "Stilled")', 40)
        time.sleep(3)
        look(True)
        time.sleep(10)  # the lanterns' own textures come over the network
        if args.faces:
            attr(take, "QA_Faces", args.faces)
        else:
            cave_faces(take, result)
        pictures("walk_new", "wide", "low")
        look(False)
        pictures("walk_today", "wide", "low")

        take.luau(WADE, "Server")
        take.wait_open('return tostring(workspace:GetAttribute("AsuraShenLake") == "Fight")', 60)
        attr(take, "AnselmPilot", "Stand", "Server")
        attr(take, "QA_Cam", "")
        time.sleep(12)  # his entrance and the camera's return
        cams = ("fight", "low", "metal", "lantern", "vault")
        pictures("today", *cams)
        look(True)
        pictures("new", *cams)
        take.luau('game:GetService("Lighting").GlobalShadows = false return 1')
        time.sleep(2)
        pictures("new_noshadow", "fight", "lantern")
        take.luau('game:GetService("Lighting").GlobalShadows = true return 1')
        attr(take, "QA_Cam", "fight")
        try:
            for level in ("Level21", "Level10", "Level03"):
                for on in (False, True):
                    look(on)
                    was = plain(take.luau(LEVELS % ((f"Enum.QualityLevel.{level}",) * 2)))
                    time.sleep(5)
                    name = f"frames {level} {'new' if on else 'today'}"
                    result[name] = {"is": was, "read": plain(take.luau(FRAMES))}
                    take.note(name, result[name])
                    take.still(f"{level}_{'new' if on else 'today'}")
        except (Exception, SystemExit) as why:  # the pictures still stand without it
            take.note("NO FRAME TIMES", why)
        finally:
            take.luau("local r, was = settings().Rendering, _G.QA_Was if was then r.QualityLevel, r.EditQualityLevel = was[1], was[2] end return 1")
        attr(take, "QA_Cam", "")
        for on in (False, True):
            look(on)
            take.film("form1_" + ("new" if on else "today"), 12)
        attr(take, "AnselmPilot", "Turn", "Server")
        take.wait_open(FORM2, 60)
        attr(take, "AnselmPilot", "Stand", "Server")
        time.sleep(6)
        pictures("form2_new", *cams)
        look(False)
        pictures("form2_today", "fight", "low", "metal")
        (take.out / "lake_light.json").write_text(json.dumps(result, indent=1), encoding="utf-8")
    return 0


if __name__ == "__main__":
    if "--selftest" in sys.argv:
        for side, colour in SIDES.items():
            for turns in TURNS:
                got = fit(lay(label(colour).resize((812, 812)), turns))
                assert got == (side, turns), (side, turns, got)
                picture = label(colour)
                assert lay(lay(picture, [BACK.get(t, t) for t in reversed(turns)]), turns).tobytes() == picture.tobytes()
        print("faces: 48 ways read back")
        sys.exit(0)
    sys.exit(main())

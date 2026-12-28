"""Does Anselm's new body stand and bend in Studio from files on this PC, nothing uploaded? (Boss rigs, 26 Dec 2026)
    PYTHONUTF8=1 python tools/qa/anselm_body_probe.py OUT [beads | face]      # through tools/job_queue.py only, kind film
Opens a small place of its own (old body left, new body right, made by local_copy.py and rojo), copies the mesh files beside Studio's content,
turns chest and head and closes both fists with the game's own BossJoints, swaps his necklace for Effects' beads in the lake's light, takes stills and closes the window again. No Play, nothing saved."""
import json, os, shutil, sys, time
from pathlib import Path
sys.path[:0] = ["C:/Users/disha/AsurasPath/.claude/worktrees/parry-meets/tools/qa"]      # shortcut: CopyTake is not on the main line yet, import it from here once it is
import film_preflight as fp
import daggers_take as own

KIT = Path("C:/Users/disha/AsurasPath/work/boss_rigs/anselm/skeleton/test_copy3")
own.COPY = KIT / "anselm_body_probe.rbxlx"
fp.FOCUS = fp.FOCUS.replace("daggers_test_copy", own.COPY.stem)
fp.LOAD, fp.MAX_CPU = fp.LOAD.replace("%d", "5%.0s", 1), 101      # stills only: how busy the PC is changes nothing in them
LOADED = """local out = {} local parts = {}
for _, p in workspace.New:GetChildren() do if p:IsA("MeshPart") then table.insert(parts, p) end end
game:GetService("ContentProvider"):PreloadAsync(parts, function(id, st) if st ~= Enum.AssetFetchStatus.Success then table.insert(out, id .. " " .. st.Name) end end)
return #parts .. " pieces, not loaded: " .. #out .. " " .. table.concat(out, ", ", 1, math.min(#out, 6))"""
STAND = """for name, x in { Old = -4, New = 4 } do workspace[name]:PivotTo(CFrame.new(x, 3.2, 0) * workspace[name]:GetPivot()) end return "apart" """
# The same sum as BossCloth: how far a limb went from rest, then the joints between them.
BEND = """local J, D = require(game:GetService("ReplicatedStorage").BossJoints), require(game:GetService("ReplicatedStorage").BossJointData).AsuraBoss_GrandmasterShen_P1_V1
local new = workspace.New; local root = new.RootPart; local moves = {}
for name in D.Limbs do moves[name] = CFrame.identity end
local function about(name, at, turn) at = D.Limbs[at]; return CFrame.new(at) * turn * CFrame.new(-at) end
local chest = about("UpperTorso", "UpperTorso", CFrame.Angles(0, math.rad(%s), 0))
for name in D.Limbs do if name == "UpperTorso" or name:find("Arm") or name:find("Hand") then moves[name] = chest end end
moves.Head = chest * about("Head", "Head", CFrame.Angles(0, math.rad(%s), 0))
J.solve(D, moves, 1, -3.2, nil, { Right = %s, Left = %s, Jaw = %s, Lids = %s }, 1 / 60, true)
local n = 0
for _, b in root.Root:GetChildren() do
	local d = moves[(b.Name:gsub("^Sk_", ""))]
	if d then b.Transform = (root.CFrame * b.CFrame):Inverse() * (root.CFrame * CFrame.Angles(0, math.pi, 0)) * d * (root.CFrame * CFrame.Angles(0, math.pi, 0)):Inverse() * (root.CFrame * b.CFrame); n += 1 end
end
return n .. " joints set" """
# Studio's own camera turns back to its Focus after a script, so the Focus must be the place looked at
LOOK = """local c, from, to = workspace.CurrentCamera, Vector3.new(%s), Vector3.new(%s); c.FieldOfView = 40; c.Focus = CFrame.new(to); c.CFrame = CFrame.lookAt(from, to)
return ("camera at %%s towards %%s, asked %%s"):format(tostring(c.CFrame.Position), tostring(c.CFrame.LookVector), tostring((to - from).Unit))"""
HAND = """local p = workspace.New.RootPart:FindFirstChild("%s", true).TransformedWorldCFrame.Position; return ("%%.2f, %%.2f, %%.2f"):format(p.X, p.Y, p.Z)"""
SHOTS = {"both": ("0, 4.5, -17", "0, 3.2, 0"), "side": ("13, 5, -11", "4, 3.4, 0"), "right_hand": "Sk_RightHand", "left_hand": "Sk_LeftHand"}
FACES = {"face_rest": (0, 0), "face_third": (.33, 0), "face_open": (1, 0), "face_half_lids": (0, .5), "face_shut": (0, 1), "face_six": (.35, 1)}      # jaw, lids
# Can anybody see the moment Effects' 17 beads take the place of his own? Their script (it sets lens, size and colour itself), the same pose and light before and after.
SWAP = Path("C:/Users/disha/AppData/Local/Claude-Data/claude_pzs8sxrjxfjjc/side-session-notes/local_75b32a89-d401-44f5-a89b-1fa289cf8f3b/effects_bead_swap.luau")
# The lake's first setting: EnvironmentProfiles "Lake:Fight#1" and LakeLight's four lamps round him, copied 26 Dec from the branch lake-look; its water, mist and lanterns are missing here
LAKE = """local L, him, rgb = game:GetService("Lighting"), workspace.New.RootPart, Color3.fromRGB
workspace.Old:PivotTo(CFrame.new(-200, 0, 0) * workspace.Old:GetPivot())
workspace.New:ScaleTo(1.3) game:GetService("Selection"):Set({})      -- as large as in the game: the beads given to him are in studs
for _, b in him:GetDescendants() do if b:IsA("Bone") then b.Transform = CFrame.identity end end
local shade = rgb(42, 52, 51)
L.ClockTime, L.Ambient, L.OutdoorAmbient, L.Brightness, L.ExposureCompensation = 12, shade, shade, 0, 0
L.EnvironmentDiffuseScale, L.EnvironmentSpecularScale, L.ShadowSoftness, L.ColorShift_Top, L.ColorShift_Bottom = 1, 1, .35, rgb(240, 246, 242), rgb(16, 18, 25)
local c = Instance.new("ColorCorrectionEffect", L) c.TintColor, c.Contrast = rgb(240, 246, 242), .12
local a = Instance.new("Atmosphere", L) a.Density, a.Haze, a.Color, a.Decay, a.Offset, a.Glare = .34, 1, rgb(132, 154, 146), rgb(96, 84, 60), .3, 0
workspace.Floor.Color, workspace.Floor.Material = rgb(5, 10, 10), Enum.Material.SmoothPlastic
local function at(n) return him:FindFirstChild(n, true).TransformedWorldCFrame.Position end
local front = ((at("Bead08") - at("Bead17")) * Vector3.new(1, 0, 1)).Unit local ahead = -front local side = Vector3.new(-ahead.Z, 0, ahead.X)
for _, l in { { (ahead * .75 - side).Unit, 5, 5, 15, 5 }, { (ahead * .75 + side).Unit, 5, 5, 15, 5 }, { -ahead, 7, 5, 17, 1.6 }, { ahead, 24, 20, 60, .9 } } do
	local p = Instance.new("Part") p.Anchored, p.Transparency, p.Size, p.Position = true, 1, Vector3.one * .1, him.Position + l[1] * l[2] + Vector3.yAxis * l[3]
	local g = Instance.new("PointLight", p) g.Color, g.Range, g.Brightness, g.Shadows = rgb(214, 232, 222), l[4], l[5], l[4] == 60 p.Parent = workspace
end
return ("lit; his root looks the way his chest looks: %s; bead 1 to bead 8 %.3f studs"):format(tostring(him.CFrame.LookVector:Dot(front) > 0), (at("Bead01") - at("Bead08")).Magnitude)"""
MATTER = """for _, p in workspace.BeadSwap:GetChildren() do p.Material = Enum.Material.%s end return #workspace.BeadSwap:GetChildren()"""      # his own beads are matt; which stuff comes nearest?
# Their lens goes by the way the root looks; in this small place the root may look backwards, then the lens is mirrored to his chest side. No Play here: Transparency too, in case the local one is not drawn
SWAPPED = """local swap = (function() %s
end)()
local new, mine = workspace.New, %s swap(new, mine)
for _, p in new:GetChildren() do if p.Name == "Shen1_Necklace" then p.Transparency = if mine then 1 else 0 end end
local c, function_at = workspace.CurrentCamera, function(n) return new.RootPart:FindFirstChild(n, true).TransformedWorldCFrame.Position end
local at = function_at("Bead08") local front = ((at - function_at("Bead17")) * Vector3.new(1, 0, 1)).Unit local d = c.CFrame.Position - at
if d:Dot(front) < 0 then d = Vector3.new(-d.X, d.Y, -d.Z) end
c.Focus = CFrame.new(at) c.CFrame = CFrame.lookAt(at + d, at)
local f = workspace:FindFirstChild("BeadSwap") return ("copies %%d, lens %%s from bead 8, 46 = %%d"):format(f and #f:GetChildren() or 0, tostring(d), c.FieldOfView)"""


class Probe(own.CopyTake):
    def tool(self, name, **args):      # this place is never played
        return super().tool(name, **({**args, "datamodel_type": "Edit"} if "datamodel_type" in args else args))


def install(take):
    for v in Path(os.environ["LOCALAPPDATA"], "Roblox/Versions").iterdir():
        if (v / "RobloxStudioBeta.exe").exists():
            to = v / "content/asuras/anselm"; to.mkdir(parents=True, exist_ok=True)
            for f in (KIT / "mesh").iterdir():      # the meshes and the polearm's own pictures
                shutil.copy2(f, to)
            take.note("mesh files", f"{v.name}: {len(list(to.glob('*.mesh')))}")


def main():
    out = Path(sys.argv[1]).resolve(); out.mkdir(parents=True, exist_ok=True); take = Probe(str(out)); log = {}
    edit = take.luau
    try:
        install(take); take.ready()
        log["loaded"] = edit(LOADED); take.note("loaded", log["loaded"]); take.note("stand", edit(STAND)); time.sleep(20)
        for pose, angles in ({} if sys.argv[2:] else {"rest": None, "fists": (25, 60, 1, 1, 0, 0), "open": (-25, -60, 0, 0, 0, 0)}).items():
            if angles:
                log[pose] = edit(BEND % angles); take.note(pose, log[pose])
            for name, where in SHOTS.items():
                if isinstance(where, str):      # a hand, wherever the pose has put it: from in front, a little above
                    at = str(edit(HAND % where)).strip().strip('"'); x, y, z = (float(v) for v in at.split(",")); where = (f"{x + (1.6 if 'Right' in where else -1.6):.2f}, {y + .5:.2f}, {z - 3:.2f}", at)
                log[f"{pose}_{name}"] = edit(LOOK % where); time.sleep(2); take.still(f"{pose}_{name}")
        for pose, (jaw, lids) in ({} if "beads" in sys.argv[2:] else FACES).items():      # head and shoulders from 6 studs, as in his two scenes (he stands here at 1/1.3 of the game's size)
            log[pose] = edit(BEND % (0, 0, 1, 1, jaw, lids)); take.note(pose, log[pose])
            for name, x in {"new": 4, "old": -4}.items() if pose == "face_rest" else {"new": 4}.items():
                for way, at in {"front": (0, -4.6), "side": (-2.9, -3.6)}.items(): edit(LOOK % (f"{x + at[0]}, 5.1, {at[1]}", f"{x}, 5.0, 0")); time.sleep(2); take.still(f"{pose}_{name}_{way}")
        if "face" in sys.argv[2:]: return
        log["lake"] = edit(LAKE); take.note("lake", log["lake"]); time.sleep(4)
        for name, mine in (("beads_1", "false"), ("beads_2", "true"), ("beads_3", "false")):      # his own twice: what differs between 1 and 3 is Studio, not the swap
            log[name] = edit(SWAPPED % (SWAP.read_text(encoding="utf-8"), mine)); take.note(name, log[name]); time.sleep(4); take.still(name)
        for matter in ("SmoothPlastic", "Plastic", "Wood", "Slate", "Fabric"):
            edit(SWAPPED % (SWAP.read_text(encoding="utf-8"), "true")); take.note(matter, edit(MATTER % matter)); time.sleep(4); take.still("copies_" + matter)
        log["console"] = take.tool("get_console_output")[-3000:]; take.note("console", log["console"])
    finally:
        take.__exit__()
        (out / "probe.json").write_text(json.dumps(log, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()

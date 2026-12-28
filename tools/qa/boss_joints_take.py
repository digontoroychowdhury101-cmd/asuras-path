"""Does an uploaded boss body show all its joints in the game? Loads it beside the old one in a Play, counts the joints, turns each new
group and compares the pictures: a group whose picture does not change is a joint the engine dropped. Nothing is saved, no boss is replaced.
    python boss_joints_take.py skarn MODEL_ID        the new body
    python boss_joints_take.py skarn-live            the live 46-joint body, to prove this script
Book it as a film. Pictures and result.json go to work/films/. Exit 0 pass, 2 a joint or a picture failed."""
import json, struct, sys, time
from pathlib import Path
import numpy as np
from PIL import Image
HERE = Path(__file__).resolve().parent
MAIN = Path("C:/Users/disha/AsurasPath")
sys.path[:0] = [str(MAIN / "tools/qa"), str(MAIN / "tools")]
from film_preflight import Take  # noqa: E402

both = lambda *names: [q + n for q in ("L_", "R_") for n in names]
digits = lambda part: [n for d in range(1, 6) for n in both(f"{part}Digit{d}", f"{part}Digit{d}Claw")]
# Shots: the joint the camera looks at, where from (his left, up, forward, in studs) and half the box in studs round it that is compared. An eye is under one stud on a body of 58, so the camera goes close.
SKARN = {
    "Length": 58, "Lift": 40, "Front": ["Hips", "Head"],
    "Shots": {"face": {"Bone": "Tongue1", "From": [7, 0, 7], "Box": 2.6}, "tongue": {"Bone": "Tongue2", "From": [4.5, -1.5, 5], "Box": 2.0}, "eye": {"Bone": "L_Eye", "From": [2.5, 0, 1.0], "Box": 0.55},
              "forepaw": {"Bone": "R_ForeDigit3", "From": [-5, 3, 7], "Box": 2.2}, "hindpaw": {"Bone": "R_HindDigit3", "From": [-5, 3, 7], "Box": 2.2}, "wing": {"Bone": "L_Finger3Tip", "From": [9, 4, -2], "Box": 3.5}},
    "Groups": {"jaw": [["Jaw", 28, 0, 0]], "tongue": [["Tongue1", 0, 0, 18], ["Tongue2", 0, 0, 18], ["Tongue3", 0, 0, 18]],
               "blink": [[n, -30, 0, 0] for n in both("LidUpper")] + [[n, 18, 0, 0] for n in both("LidLower")], "gaze": [[n, 0, 0, 30] for n in both("Eye")],
               "foregrip": [[n, -26, 0, 0] for n in digits("Fore")], "hindgrip": [[n, -26, 0, 0] for n in digits("Hind")],
               "wing": [[f"{s}_Finger{k}{t}", 0, 0, 14 if s == "L" else -14] for s in "LR" for k in (2, 3, 4) for t in ("", "Tip")], "wing_live": [["L_Wing2", 0, 0, 14], ["L_Wing3", 0, 0, 14]]},
}
LIVE = {**SKARN["Shots"], "face": {"Bone": "Jaw", "From": [7, 0, 9], "Box": 3.}, "wing": {"Bone": "L_Wing3", "From": [14, 6, -4], "Box": 6.}}
# Tests: shot, group, group held turned all the time (the tongue is only seen with the mouth open)
BOSSES = {
    "skarn": dict(SKARN, Meshes=16, joints="work/boss_rigs/skarn/eye/joints.json", glb="work/boss_rigs/skarn/build/Skarn_Rig_Geo.glb",
                  Maps={"SM_Skarn_Mouth": {"Color": 123089386938778, "Normal": 106176642538422, "Roughness": 129250381563130, "Metalness": 125081447625785},
                        **{k: {"Color": 97457019394307, "Normal": 90436447204903, "Roughness": 80555618742603, "Metalness": 125081447625785} for k in ("SM_Skarn_Body", "SM_Skarn_Wing")}},
                  Tests=[("face", "jaw", ""), ("tongue", "tongue", "jaw"), ("eye", "blink", ""), ("eye", "gaze", ""), ("forepaw", "foregrip", ""), ("hindpaw", "hindgrip", ""), ("wing", "wing", "")]),
    "skarn-live": dict(SKARN, Shots=LIVE, Meshes=16, joints="work/boss_rigs/skarn/eye/joints.json", old=46, id=105400497517891, Tests=[("face", "jaw", ""), ("wing", "wing_live", "")]),
}


def lua(v) -> str:
    if isinstance(v, dict):
        return "{" + ",".join(f"[{json.dumps(k)}]={lua(x)}" for k, x in v.items()) + "}"
    return "{" + ",".join(map(lua, v)) + "}" if isinstance(v, (list, tuple)) else json.dumps(v)


def moved(a: Path, b: Path, box: tuple) -> float:
    """Share of the box round the joint that changed."""
    x, y = (np.asarray(Image.open(p).convert("RGB"), float) for p in (a, b)); h, w = x.shape[:2]; u, v, half = box
    x0, x1, y0, y1 = int(max(u * w - half * h, 0)), int(min(u * w + half * h, w)), int(max((v - half) * h, 0)), int(min((v + half) * h, h))
    small = lambda m: np.asarray(Image.fromarray(m[y0:y1, x0:x1].astype(np.uint8)).resize((160, 160), Image.BOX), float)
    return float((np.abs(small(x) - small(y)).max(2) > 18).mean() * 100)


def whole(said: str, glb: Path) -> dict:
    """Did Roblox keep every piece as it was sent: triangles, and one scale for all sizes."""
    b = glb.read_bytes(); n = struct.unpack("<I", b[12:16])[0]; g = json.loads(b[20:20 + n]); acc = g["accessors"]; want = {}
    for x in g["nodes"]:
        if "mesh" in x:
            p = g["meshes"][x["mesh"]]["primitives"][0]; a = acc[p["attributes"]["POSITION"]]; want[x["name"]] = (acc[p["indices"]]["count"] // 3, np.subtract(a["max"], a["min"]))
    got = {q.split(":")[0]: q.split(":")[1:] for q in said.split("PIECES ")[1].split()}
    if set(got) != set(want):
        return {"pass": False, "why": f"names differ: missing {sorted(set(want) - set(got))}, extra {sorted(set(got) - set(want))}"}
    ratio = np.array([np.array(got[k][1:], float) / want[k][1] for k in want]); even = float(np.ptp(ratio) / ratio.mean())
    read = {k: got[k][0] for k in want}; wrong = {k: (read[k], want[k][0]) for k in want if read[k] not in ("?", str(want[k][0]))}
    return {"pass": not wrong and even < .002, "triangles changed": wrong, "triangles not readable": [k for k in want if read[k] == "?"], "sizes uneven by": round(even, 5), "scale": round(float(ratio.mean()), 4)}


def main() -> int:
    boss = BOSSES[sys.argv[1]]
    model = boss.get("id") or int(sys.argv[2])
    names = [j["name"] for j in json.load(open(MAIN / boss["joints"]))][: boss.get("old")]
    cfg = {k: boss[k] for k in ("Length", "Lift", "Front", "Shots", "Groups", "Meshes")} | {"Maps": boss.get("Maps", {})} | {"Model": model, "Names": names}
    code = (HERE / "BossJoints.luau").read_text(encoding="utf-8").replace("--[[CFG]] {}", lua(cfg))
    result = {"model": model, "joints": len(names), "note": "turned on both sides, filmed on one: left eye, right paws, left wing"}

    def say(take, look, turn):
        """Asks the client part for a camera and turned groups, waits until it answers for exactly that."""
        take.luau(f'local m = workspace.BossJointsTrial m:SetAttribute("Look", "{look}") m:SetAttribute("Turn", "{turn}") return "ok"')
        for _ in range(8):
            time.sleep(1)
            said = take.luau('return tostring(workspace.BossJointsTrial:GetAttribute("Said"))').splitlines()[-1]
            if said.startswith(f"{look}|{turn}|"):
                return said.split("|")
        raise SystemExit(f"the client part does not answer: {said}")

    def end(code_, why):
        take.out.mkdir(parents=True, exist_ok=True)
        result["end"] = why
        (take.out / "result.json").write_text(json.dumps(result, indent=1), encoding="utf-8")
        print("RESULT", why, "|", take.out)
        return code_

    with Take() as take:
        result["server"] = take.luau(code, "Server")
        take.note("server", result["server"])
        if "PIECES " not in result["server"]:
            return end(2, "FAIL: the body could not be loaded")
        if boss.get("glb"):
            result["pieces"] = whole(result["server"], MAIN / boss["glb"])
            take.note("pieces", result["pieces"])
        time.sleep(8)
        result["client"] = take.luau(code, "Client")
        take.note("client", result["client"])
        if f"client has {len(names)} joints" not in result["client"]:
            return end(2, "FAIL: joints are missing on the client")
        first = True
        for look, group, hold in boss["Tests"]:
            both_ = ",".join(x for x in (hold, group) if x)
            say(take, look, hold)
            time.sleep(1.5)
            if first:
                take.uncovered()
                first = False
            a, b = take.still(f"{look}_{group}_0rest"), take.still(f"{look}_{group}_1rest")
            said = say(take, look, both_)
            c = take.still(f"{look}_{group}_2turned")
            say(take, look, hold)
            d = take.still(f"{look}_{group}_3rest")
            box = tuple(map(float, said[3].split()))
            noise, change = max(moved(a, b, box), moved(b, d, box)), moved(b, c, box)
            want = sum(t[0] in names for g in both_.split(",") for t in boss["Groups"][g])
            ok = change > max(3., 3 * noise) and said[2].startswith(f"{want} of")
            result[f"{look} {group}"] = {"pass": ok, "changed %": round(change, 2), "standing still %": round(noise, 2), "said": said[2], "box": box}
            take.note("PASS" if ok else "FAIL", f"{group}: {change:.2f}% of the box changed, {noise:.2f}% while still, {said[2]}")
        # does a joint's WorldPosition follow the turn of the joint above it? WyrmLayer reads his toe height that way
        ask = 'local m = workspace.BossJointsTrial local a, b = m:FindFirstChild("Head", true), m:FindFirstChild("Jaw", true) return string.format("%s / %s / %s", tostring(b.WorldPosition), tostring(b.TransformedWorldCFrame.Position), tostring(a.WorldPosition))'
        say(take, "face", "")
        rest = take.luau(ask)
        take.luau('local m = workspace.BossJointsTrial local R = game:GetService("RunService") R:BindToRenderStep("BossJointsProbe", Enum.RenderPriority.Last.Value + 7, function() m:FindFirstChild("Head", true).Transform = CFrame.Angles(math.rad(40), 0, 0) end) return "ok"')
        time.sleep(1)
        result["jaw joint at rest, head turned 40 (WorldPosition / TransformedWorldCFrame / head)"] = [rest, take.luau(ask)]
        take.note("world position", result["jaw joint at rest, head turned 40 (WorldPosition / TransformedWorldCFrame / head)"])
        take.luau('game:GetService("RunService"):UnbindFromRenderStep("BossJointsProbe") return "ok"')
        good = result["server"].startswith("PASS") and all(v["pass"] for v in result.values() if isinstance(v, dict))
        blind = result.get("pieces", {}).get("triangles not readable")
        return end(0 if good else 2, ("PASS" if good else "FAIL") + (f", but the triangles of {len(blind)} pieces could not be read back, so that part is NOT proven" if blind else ""))


if __name__ == "__main__":
    sys.exit(main())

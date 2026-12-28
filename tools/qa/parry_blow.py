"""Does the player's parry of ONE blow work? GREEN or RED, by numbers alone; no film: what is in the code has to work for every blow.

    python tools/qa/parry_blow.py GrandmasterShen 1 Guandao_L1      one blow
    python tools/qa/parry_blow.py GrandmasterShen 1 all             every swing of his weapon
    --clip FILE.rbxmx --at 0.15,0.70,1.25    a clip that is not in the game yet, and the seconds into it at which its cuts land
    --model FILE.rbxmx                       a body that is not in the repository yet; its file's name is its template's name
    --fans FOLDER                            where PARRY_FAN_R.png and PARRY_FAN_L.png lie (else this PC's Studio kit)

The limits (LIMIT) and what they ask, for every cut, from 4.5 to 10.9 studs, a press 0.02 to 0.09 s early, both shoulders, free and with the camera pushed in at a wall:
  known     the player's machine takes the server's warning for a blow to be met, at the tick that counts; every cut has a contact in his clip
  meet      the blades meet, no later than the first picture after the counted moment, and are never further apart than this until they part
  body      the sword stays out of him; the crossing is never behind the player's own body in the game's own view,
            and how often in the others (left shoulder, at a wall) is told, without a limit
  hands     his palms stay on the haft as well as his own clip has them
  word      a parry the server counts without a meeting on screen: his blade is thrown back from where it is, without a jump
  denied    no parry is shown and then denied (tools/test_parry_forecast.luau: the server's own rule, 30 to 300 ms of ping)
  fire      the fire's middle stands at the crossing, also when the camera jumps after it
  light     the look's lamps leave his face readable. Film of 26 Dec 2026 (Play 1257, 11 parries): 0.74 to 1.16 on his head burnt his white hair and face for four
            pictures; as the lamps faded, his head had its own shading back at half of that and was still nearly twice as bright as before the blow.
            The light falls off with the square of the way left in a lamp's range here: a guess, held to that one film

A NEW WEAPON OR BODY BRINGS (all in rest pose, scale 1, his root's space; nothing else has to be written for it):
  1. ParryClash.STEEL, one row under its template's name, three points: where the steel begins and its tip (BladeBase and BladeTip on the model), and one point
     down the wood on the haft's middle line.
  2. BossRigs.ByTemplate[template].Grip: which joint holds it (hung on LowerTorso), both palms, the haft's middle line, the clips that let go with the left hand.
  3. BossAnimationRules.Contacts[boss][blow]: the seconds into the clip at which each cut lands. The clip itself under assets/animations.
  4. For a swing of a weapon, AIService Telegraph.Reach[boss][blow]: on which tick of the swing it meets them. Without it the warning names another moment than the one that counts.
A blow that is RED does not go into the game with a meeting; when a film shows a fault this called green, this is mended first so that it finds it.
shortcut: each cut by itself; a cut that follows a parried one is asked by parry_meet_check.py --string, for today's swings only. Add it here when his three-cut clip has its contacts.
"""
import json
import os
import re
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "tools/animation"), str(ROOT / "tools/qa")]
import clip_poses  # noqa: E402
import parry_meet_check as Check  # noqa: E402

LIMIT = dict(apart=0.15, late=0.021, early=0.031, body=1.6, hand=0.05, fire=0.5, light=0.43, wood=0.12, steel=0.05, swing=100)  # studs and seconds
BODY = [k for k in Check.HIS if k != "Glaive"]


def number(text, name):
    return float(re.search(r"\b%s (-?[\d.]+)" % name, text)[1])


def blade(template):
    """BladeBase and BladeTip as Boss rigs set them on the model, which stands in clip space in its file: STEEL is held against these."""
    found, path = {}, ROOT / ("assets/models/%s.rbxmx" % template)
    if "--model" in sys.argv and Path(sys.argv[sys.argv.index("--model") + 1]).stem == template:
        path = Path(sys.argv[sys.argv.index("--model") + 1])

    def frame(item):
        c = next((c for c in item.find("Properties") if c.get("name") == "CFrame"), None)
        if c is None:
            return np.eye(4)
        v, m = {e.tag: float(e.text) for e in c}, np.eye(4)
        m[:3, 3] = v["X"], v["Y"], v["Z"]
        m[:3, :3] = [[v["R%d%d" % (i, j)] for j in range(3)] for i in range(3)]
        return m

    def walk(item, part):
        name = next((c.text for c in item.find("Properties") if c.get("name") == "Name"), "")
        if item.get("class") in ("Part", "MeshPart"):
            part = frame(item)
        elif item.get("class") == "Attachment" and name in ("BladeBase", "BladeTip"):
            found[name] = part @ frame(item)
        for one in item.findall("Item"):
            walk(one, part)
    if path.exists():
        for item in ET.parse(path).getroot().findall("Item"):
            walk(item, np.eye(4))
    return [found[k][:3, 3] for k in ("BladeBase", "BladeTip")] if len(found) == 2 else None


def speeds(clip, body, scale):
    """How fast the steel's tip goes in his clip, studs a second, 120 a second; he stands still."""
    way = []
    for t in np.arange(0, clip.length, 1 / 120):
        m = np.eye(4)
        for joint in ("LowerTorso", body["weapon"]):
            there, back = np.eye(4), np.eye(4)
            there[:3, 3], back[:3, 3] = body["joints"][joint][0], [-x for x in body["joints"][joint][0]]
            m = m @ there @ clip.local(joint, t) @ back
        way.append((m @ np.append(body["steel"][1], 1))[:3])
    return np.linalg.norm(np.diff(way, axis=0), axis=1) * 120 * scale


def fans():
    if "--fans" in sys.argv:
        return Path(sys.argv[sys.argv.index("--fans") + 1])
    found = sorted(Path(os.environ.get("LOCALAPPDATA", "")).glob("Roblox/Versions/*/content/textures/asuras/kit/PARRY_FAN_R.png"))
    return found[-1].parent if found else Path("no kit")


def judge(boss, form, blow, clip=None, at=None):
    """-> [(asked, good, what was found)]"""
    out = []
    say = lambda name, good, found: out.append((name, bool(good), found))
    run = Check.play(dict(boss=boss, form=int(form), blow=blow), "parry_blow_facts", "_blow_ask")
    if "FACTS" not in run.stdout:
        return [("known", False, "the game's files could not be read: " + (run.stdout + run.stderr)[-600:])]
    facts = json.loads(run.stdout.split("FACTS")[1])
    cuts, times = facts["cuts"] or [], at or facts["contacts"] or []
    clip = clip or next(iter(sorted((ROOT / "assets/animations").glob("**/%s_P%s_%s.rbxmx" % (boss, form, blow)))), None)
    if not facts["boss"] or not cuts:
        return [("known", False, "no boss %s, or no blow %s among his" % (boss, blow))]
    if not facts["bodies"]:
        say("known", False, "ParryClash.STEEL has no row for AsuraBoss_%s_P%s" % (boss, form))
    unseen = [str(n + 1) for n, c in enumerate(cuts) if not c["seen"]]
    say("known", not unseen, "ParryClash.lands takes the warning at the moment that counts" if not unseen else "ParryClash.lands shows no meeting for cut %s of %d" % (", ".join(unseen), len(cuts)))
    if not all(c["exact"] for c in cuts):
        say("known", False, "AIService Telegraph.Reach has no tick for it: the warning names another moment than the one that counts")
    if not clip or len(times) != len(cuts):
        say("known", False, "%d cuts, but %d contacts in BossAnimationRules.Contacts, clip %s" % (len(cuts), len(times), Path(clip).name if clip else "missing"))
    if not clip or not times:
        return out
    his, parry = clip_poses.Clip(clip), clip_poses.Clip(ROOT / "assets/animations/jian/Fighter_Deflect.rbxmx")
    mine = clip_poses._joints("Fighter_Deflect")
    fire = []
    for template, body in sorted((facts["bodies"] or {}).items()):
        if not body["weapon"] or body["hung"] != "LowerTorso" or any(k not in body["joints"] for k in BODY):
            say("known", False, template + ": BossRigs has no Grip for it, or its weapon does not hang on LowerTorso")
            continue
        say("known", body["wood"] <= LIMIT["wood"], "%s: STEEL's point down the wood lies %.2f from the haft his hands hold (limit %.2f)" % (template, body["wood"], LIMIT["wood"]))
        say("known", body["palm"] <= LIMIT["wood"], "%s: his right palm in BossRigs lies %.2f from the haft (limit %.2f)" % (template, body["palm"], LIMIT["wood"]))
        real = blade(template)
        off = max(np.linalg.norm(real[n] - body["steel"][n]) for n in (0, 1)) if real else 9
        say("known", off <= LIMIT["steel"], template + (": STEEL's foot and tip lie %.2f from BladeBase and BladeTip on the model (limit %.2f)" % (off, LIMIT["steel"]) if real else ": assets/models has no model of it with BladeBase and BladeTip"))
        fast = speeds(his, body, facts["scale"])
        for n, t in enumerate(times):
            near = lambda s: fast[max(round((t - s) * 120), 0):max(round((t + s) * 120), 1)].max(initial=0)
            say("known", near(0.03) >= LIMIT["swing"] and near(0.03) >= 0.9 * near(0.07), "cut %d: at the noted %.2f s his blade goes %.0f studs a second, round it at most %.0f (a cut lands where it is fastest, at least %d)" % (n + 1, t, near(0.03), near(0.07), LIMIT["swing"]))
        names = BODY + [body["weapon"]]
        rename = lambda d: {("Glaive" if k == body["weapon"] else k): v for k, v in d.items()}  # the Luau side calls every weapon that
        blows = {}
        for n, t in enumerate(times):
            blows["%s cut %d" % (blow, n + 1)] = dict(contact=t, heavy=cuts[min(n, len(cuts) - 1)]["heavy"], poses=[rename(p) for p in Check.around(his, t, names)])
        data = dict(template=template, verdict=True, onehand=body["onehand"], views=True, view=False, draw=False, apart=[4.5, 5.2, 5.8, 6.5, 7.2, 7.9, 8.7, 9.5, 10.2, 10.9], scale=facts["scale"], ground=Check.GROUND, steel=body["steel"],
                    his=rename({k: [body["joints"][k][0], body["joints"][k][0], body["joints"][k][1]] for k in names}), mine={k: [list(map(float, mine[k][1])), list(map(float, mine[k][2])), mine[k][0]] for k in Check.MINE},
                    parry=[{k: Check.row(parry.local(k, min(i / 120, parry.length))) for k in Check.MINE} for i in range(90)], ankles=[Check.ankles(parry, mine, min(i / 120, parry.length)) for i in range(90)],
                    pace=float(re.search(r"HOME_SPEED = ([\d.]+)", (ROOT / "src/client/Controllers/ActorPose.luau").read_text(encoding="utf8"))[1]), heavy={})
        for name, one in blows.items():
            who = "%s, %s: " % (template.replace("AsuraBoss_", ""), name)
            done = Check.play({**data, "blows": {name: one}}, "parry_meet_check")
            line = next((x for x in done.stdout.split(" ¦ ") if x.startswith("VERDICT")), None)
            if not line:
                say("meet", False, who + "the check broke: " + (done.stdout + done.stderr)[-600:])
                continue
            v = {k: number(line, k) for k in ("tried", "met", "apart", "late", "early", "hidden", "blind", "hand", "clip", "body")}
            say("meet", v["met"] == v["tried"] and v["apart"] <= LIMIT["apart"] and v["late"] <= LIMIT["late"] and v["early"] <= LIMIT["early"],
                who + "%d of %d meet, at most %.2f studs apart, from %.0f ms before to %.0f ms after the counted moment" % (v["met"], v["tried"], v["apart"], v["early"] * 1000, v["late"] * 1000))
            say("body", v["body"] >= LIMIT["body"] and v["hidden"] == 0, who + "sword at least %.1f studs from the middle of his trunk; crossing behind the player's body in %d in the game's own view, in %d of %d in the other three" % (v["body"], v["hidden"], v["blind"], v["tried"] * 3 // 4))
            say("hands", v["hand"] <= v["clip"] + LIMIT["hand"], who + "palms at most %.2f studs off the haft, his own clip %.2f" % (v["hand"], v["clip"]))
            fire += [x[5:] for x in done.stdout.split(" ¦ ") if x.startswith("FIRE ")]
        done = Check.play({**data, "blows": blows}, "parry_recoil_check")
        found = re.search(r"\d+ throws, \d+ bad[^¦\n]*", done.stdout)
        say("word", done.returncode == 0 and found, "%s: %s" % (template.replace("AsuraBoss_", ""), found[0] if found else (done.stdout + done.stderr)[-600:]))
    done = subprocess.run([sys.executable, "tools/lune_compat.py", "tools/test_parry_forecast.luau"], cwd=ROOT, env={**os.environ, "PYTHONUTF8": "1"}, capture_output=True, encoding="utf-8")
    say("denied", done.returncode == 0, "test_parry_forecast: " + ("none shown and then denied" if done.returncode == 0 else (done.stdout + done.stderr)[-600:]))
    look, kit = ROOT / "src/client/Controllers/HitLooks.luau", fans()
    if "local MEET = {" not in look.read_text(encoding="utf8"):
        say("fire", False, "HitLooks here has no fire for a meeting (Effects' branch is not joined)")
    elif not (kit / "PARRY_FAN_R.png").exists():
        say("fire", False, "not asked: PARRY_FAN_R.png and PARRY_FAN_L.png are not in %s" % kit)
    elif fire:
        with tempfile.TemporaryDirectory() as tmp:
            rows = Path(tmp) / "rows.json"
            rows.write_text(json.dumps(sorted(set(fire))), encoding="utf8")
            done = subprocess.run([sys.executable, "tools/qa/fan_place_check.py", str(look), str(kit / "PARRY_FAN_R.png"), str(kit / "PARRY_FAN_L.png"), str(rows)], cwd=ROOT, env={**os.environ, "PYTHONUTF8": "1"}, capture_output=True, encoding="utf-8")
        found = re.search(r"fire beside the meeting at worst ([\d.]+)[\s\S]*?after it: ([\d.]+)", done.stdout)
        say("fire", done.returncode == 0 and found and max(float(found[1]), float(found[2])) <= LIMIT["fire"], "at most %s studs from the crossing, %s with the camera turned after it (limit %.1f)" % (found[1], found[2], LIMIT["fire"]) if found else (done.stdout + done.stderr)[-600:])
        found = re.search(r"lamps on his head at most ([\d.]+)", done.stdout)
        say("light", found and float(found[1]) <= LIMIT["light"], "lamps on his head at most %s (limit %.2f)" % (found[1] if found else "not found", LIMIT["light"]))
    return out


def main():
    boss, form, blow = sys.argv[1:4]
    arg = lambda name: sys.argv[sys.argv.index(name) + 1] if name in sys.argv else None
    blows = ["Guandao_L1", "Guandao_L2", "Guandao_L3", "Guandao_Heavy", "Guandao_Running"] if blow == "all" else [blow]
    bad = 0
    for one in blows:
        rows = judge(boss, form, one, arg("--clip"), list(map(float, arg("--at").split(","))) if "--at" in sys.argv else None)
        red = [r for r in rows if not r[1]]
        bad += bool(red)
        print("%s  %s, form %s, %s" % ("RED  " if red else "GREEN", boss, form, one))
        for name, good, found in rows:
            print("   %s %-7s %s" % ("ok " if good else "RED", name, found))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())

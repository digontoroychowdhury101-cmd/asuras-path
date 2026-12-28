"""The meeting of the blades (BladeMeet) played on the clips the game plays: is it one point, does the arm fall short, how fast are both thrown?

    python tools/qa/parry_meet_check.py [--apart 7.9]     every blow at that distance; without it 4.5 to 10.9 studs and presses 0.02 to 0.09 s early

    --string a heavy blow and the next one after 0.60 to 0.77 s, both parried

    --word a parry that was not shown: the server's word comes 0.06 to 0.25 s after the contact, his blade is thrown back from where it is then

    --form 2 his second form: its own body, blows and glaive (--steel1 adds the first form's points on it, to see the fault)

    --views also from the other shoulder and with the camera pushed in at a wall

Writes the poses to a file only for the run (they are clips and do not belong in the repository), then runs tools/parry_meet_check.luau on the Luau CLI.
"""
import json
import os
import re
import subprocess
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "tools/animation"), str(ROOT / "tools/qa")]
import clip_poses  # noqa: E402
from parry_gap import BLOWS, GLAIVE, GLAIVE2, GROUND, SCALE  # noqa: E402

row = lambda m: [float(m[i][3]) for i in range(3)] + [float(m[i][j]) for i in range(3) for j in range(3)]
HIS = ["LowerTorso", "UpperTorso", "Head", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand", "Glaive"]
MINE = ["LowerTorso", "UpperTorso", "Head", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand"]


def ankles(clip, joints, t):
    """Where the clip has the player's two ankles, in his root's space."""
    out = []
    for side in ("Left", "Right"):
        at = np.eye(4)
        for part in ("LowerTorso", side + "UpperLeg", side + "LowerLeg"):
            at = at @ clip_poses._shift(joints[part][1]) @ clip.local(part, t) @ clip_poses._shift(-np.array(joints[part][2], float))
        out.append((at @ clip_poses._shift(joints[side + "Foot"][1]))[:3, 3].tolist())
    return out


def around(clip, contact, names):
    """His joints from 0.25 s before the contact on, 120 a second."""
    return [{k: row(clip.local(k, min(max(contact - 0.25 + i / 120, 0), clip.length))) for k in names} for i in range(130)]


def lua(x):
    if isinstance(x, dict):
        return "{" + ",".join("[%s]=%s" % (json.dumps(k), lua(v)) for k, v in x.items()) + "}"
    return "{" + ",".join(map(lua, x)) + "}" if isinstance(x, list) else json.dumps(x)


def play(data, script, name="_meet_poses"):
    """Runs tools/<script>.luau with the data beside it for as long as it runs."""
    out = ROOT / ("tools/%s.luau" % name)
    out.write_text("return " + lua(data), encoding="utf8")
    try:
        return subprocess.run([sys.executable, str(ROOT / "tools/lune_compat.py"), "tools/%s.luau" % script], cwd=ROOT, env={**os.environ, "PYTHONUTF8": "1"}, capture_output=True, encoding="utf-8")
    finally:
        out.unlink()


def main():
    apart = [float(sys.argv[sys.argv.index("--apart") + 1])] if "--apart" in sys.argv else [4.5, 5.2, 5.8, 6.5, 7.2, 7.9, 8.7, 9.5, 10.2, 10.9]
    form = sys.argv[sys.argv.index("--form") + 1] if "--form" in sys.argv else "1"
    table, mine = clip_poses._joints("GrandmasterShen_P%s_x" % form), clip_poses._joints("Fighter_Deflect")
    parry = clip_poses.Clip(ROOT / "assets/animations/jian/Fighter_Deflect.rbxmx")
    data = dict(template="AsuraBoss_GrandmasterShen_P" + form, draw="--draw" in sys.argv, view="--view" in sys.argv, views="--views" in sys.argv, apart=apart, scale=SCALE, ground=GROUND, steel=[p[:3].tolist() for p in (GLAIVE2[[1, 2, 0]] if form == "2" and "--steel1" not in sys.argv else GLAIVE[[5, 6, 3]])],
                his={k: [list(map(float, table[k][1])), list(map(float, table[k][2])), table[k][0]] for k in HIS}, mine={k: [list(map(float, mine[k][1])), list(map(float, mine[k][2])), mine[k][0]] for k in MINE},
                parry=[{k: row(parry.local(k, min(i / 120, parry.length))) for k in MINE} for i in range(90)], blows={}, ankles=[ankles(parry, mine, min(i / 120, parry.length)) for i in range(90)],
                pace=float(re.search(r"HOME_SPEED = ([\d.]+)", (ROOT / "src/client/Controllers/ActorPose.luau").read_text(encoding="utf8"))[1]),
                heavy=json.loads(sys.argv[sys.argv.index("--heavy") + 1]) if "--heavy" in sys.argv else {})  # --heavy '{"Hold": 0.16, "Shove": [0, -0.3, 1.5]}' tries another weight
    for move, contact in BLOWS.items():
        clip = clip_poses.Clip(ROOT / ("assets/animations/opening_cast/shen/GrandmasterShen_P%s_%s.rbxmx" % (form, move)))
        data["blows"][move] = dict(contact=contact, heavy=move == "Guandao_Heavy", poses=around(clip, contact, HIS))
    done = play(data, "parry_recoil_check" if "--word" in sys.argv else "parry_string_check" if "--string" in sys.argv else "parry_meet_check")
    print(done.stdout.replace(" ¦ ", "\n") + done.stderr)
    return done.returncode


if __name__ == "__main__":
    sys.exit(main())

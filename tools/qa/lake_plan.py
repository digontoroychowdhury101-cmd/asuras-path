#!/usr/bin/env python3
"""What the lake bench (lake_bench.py plan) works through alone, in the order of what should help most.

    python tools/qa/lake_plan.py            the list in words
    python tools/qa/lake_plan.py --selftest

A row: number (11 on; 1 to 6 are LakeLight's own six), title, what is asked, the room (EnvironmentProfiles' `drowned`: shade, mist,
density, haze, exposure, clear), and Luau that changes `s`, a copy of setting 1 of that form, or `L`, the parts of LakeLight that all
settings share (Bank, Stain, Mist, Open), for this row only.
The creator's examples (boss-study/creator_examples) never stand a boss before black: behind him the air is a middle tone, grey-green or
red, and he is darker or sharper than it. So the air is asked first, everything else on the best guess for it."""
import subprocess
import sys
import tempfile
from pathlib import Path

ROOM1 = AIR = "rgb(62, 74, 70), rgb(194, 211, 201), 0.41, 1.6, 0.12, 45"  # setting 1's own, as EnvironmentProfiles has it
AIR2 = "rgb(62, 74, 70), rgb(194, 211, 201), 0.47, 1.9, 0.12, 45"  # as thick as the red form's: does the green and brown rock behind him go
ROOM2 = "rgb(92, 44, 42), rgb(190, 64, 52), 0.46, 1.8, 0.15, 45"

FORMS = {
    # 11 to 38 ran in films 844 and 1057: one pale light (36) and thick red air with a low red lamp behind him (23 with 15) won, and are setting 1.
    1: [
        (40, "as it stands", "the chosen light with the six brothers in the water", AIR, ""),
        # Where the water mirrors the dark ceiling, film 1142 had hard black patches. Seen is mirror x picture + (1 - mirror) x water: so less mirror and a lighter water.
        (42, "mirror 0.62, lighter air from the temple", "are the black patches gone and the lake still deep; do the towers part from the hall as today", AIR, "s.Mirror = 0.62 s.Water = rgb(30, 56, 51) s.Sky = rgb(226, 240, 232) "),
        (43, "mirror 0.55, thicker air", "the same, further; and does the green and brown rock behind him go", AIR2, "s.Mirror = 0.55 s.Water = rgb(27, 52, 48) s.Sky = rgb(255, 255, 250) s.Hall = rgb(108, 128, 120) "),
        (44, "mirror 0.5", "only if the patches stay in the two before: worked out, it is milky", AIR, "s.Mirror = 0.5 s.Water = rgb(30, 60, 56) "),
    ],
    2: [
        (40, "as it stands", "the chosen red with the six torn: from a clean start, the blade as bright as today's", ROOM2, ""),
        (42, "darker red and lighter air from the temple", "thinned blood and no paint from above, and do the towers part", ROOM2, "s.Sky = rgb(224, 150, 130) "),
        (43, "darkest red, lightest air from the temple", "the same, further", ROOM2, "s.Far = rgb(64, 5, 7) s.Sky = rgb(246, 214, 196) "),
    ],
}
GUESS = {1: 40, 2: 40}  # the one whose frame times are taken when nobody chose in time
NAMES = {1: "Lake:Fight#", 2: "Lake:Unbound#"}
TITLES = {f"{form}_{n}": title for form, rows in FORMS.items() for n, title, *_ in rows}
STEP = '''local benchStep, benchOwn = Light.step, { Bank = table.clone(Light.Bank), Stain = table.clone(Light.Stain), Mist = table.clone(Light.Mist), Open = table.clone(Light.Open) }
local benchWas: string? = nil
function Light.step(key: string?, own: BasePart?, him: BasePart?)
	if key ~= benchWas then
		benchWas = key
		local change = benchParts[key or ""] or {}
		for part, values in benchOwn :: any do
			for what, value in values do
				local new = if change[part] then change[part][what] else nil;
				(Light :: any)[part][what] = if new == nil then value else new
			end
		end
	end
	benchStep(key, own, him)
end'''


def change(name: str, source: str) -> str:
    """The list goes into the copies the Play runs, never into the game's own code."""
    every = sorted({row[0] for rows in FORMS.values() for row in rows})  # both forms of each: a red without its first form would not know the water it came from
    lines = []
    if name.startswith("QA_LakeProfiles"):
        for form, rows in FORMS.items():
            rooms = {row[0]: row[3] for row in rows}
            lines += [f'byKey["{NAMES[form]}{n}"] = drowned({rooms.get(n, ROOM1 if form == 1 else ROOM2)})' for n in every]
        mark = "Profiles.WyrmApex = "
    elif name.startswith("LakeLight"):
        lines.append("local benchParts: { [string]: any } = {}")
        for form, rows in FORMS.items():
            does = {row[0]: row[4] for row in rows}
            lines += [f'do local s: any, L: any = table.clone(Light.Sets["{NAMES[form]}1"]), {{}}; s.Lights = table.clone(s.Lights) {does.get(n, "")}'
                      f';(Light.Sets :: any)["{NAMES[form]}{n}"], benchParts["{NAMES[form]}{n}"] = s, L end' for n in every]
        lines.append(STEP)
        mark = "return Light"
    else:
        return source
    at = source.rindex("\n" + mark) + 1
    return source[:at] + "\n".join(lines) + "\n" + source[at:]


def selftest() -> None:
    src = Path(__file__).resolve().parents[2] / "src"
    for name, path in (("LakeLight", "client/Controllers/LakeLight.luau"), ("QA_LakeProfiles", "shared/EnvironmentProfiles.luau")):
        new = change(name, (src / path).read_text(encoding="utf-8"))
        assert '"Lake:Unbound#42"' in new and '"Lake:Fight#42"' in new, name
        with tempfile.TemporaryDirectory() as folder:
            file = Path(folder) / f"{name}.luau"
            file.write_text(new, encoding="utf-8")
            subprocess.run(["C:/Users/disha/AsurasPath/work/bin/luau/luau-compile.exe", "--null", str(file)], check=True)
    for rows in FORMS.values():
        assert len({r[0] for r in rows}) == len(rows) and all(r[0] > 10 for r in rows)
    print("ok")


if __name__ == "__main__":
    if "--selftest" in sys.argv:
        selftest()
    else:
        for form, rows in FORMS.items():
            for n, title, why, *_ in rows:
                print(f"form {form}, {n}: {title}. {why}")

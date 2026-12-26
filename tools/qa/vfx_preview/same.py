"""Does a change stay unseen while its switches are off? Runs the game's effect code of two source trees through the same scenes, with every
Workspace switch unset, and compares what they draw and play: every part, strip, emitter, light and sound in every frame, value by value.

    python tools/qa/vfx_preview/same.py OLD_TREE NEW_TREE        (a tree is a folder with src/ in it: git archive REV src | tar -x -C DIR)

Exit 0 only if every scene is the same to the last digit. --on: Anselm's scenes with the switches of step one ON in the new tree, against today: his first
form must differ (a check that cannot fail proves nothing), his second form must still be today's.
"""
import argparse, json, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import preview

HERE = Path(__file__).resolve().parent
OFF = """
local job = (function() %s end)()
return function(w)
	local place = w.Workspace
	local set = place.SetAttribute
	local function clear(name) if string.sub(name, 1, 5) ~= "Asura" then return false end; %s return true end
	rawset(place, "SetAttribute", function(self, name, v) if not clear(name) then set(self, name, v) end end)
	set(place, "AsuraDrawnPictures", %s)
	%s
	return job(w)
end
"""
ON = 'for _, name in { "AsuraNewWarnings", "AsuraNewSwingLooks", "AsuraBladesMeet" } do set(place, name, if name == "AsuraBladesMeet" then true else "GrandmasterShen") end'
SCENES = {
    "swings": ("swings", {}), "daggers and staves": ("swings", {"MOVES": '{"TwinDaggers_L1","TwinDaggers_Heavy","Guandao_L1","Jian_L3"}'}),
    "blows, blocks, a parry": ("hits", {}), "Anselm's whole fight": ("shen_today", {}), "Anselm's whole fight, second form": ("shen_today", {"PHASE": "2"}),
    "warnings of Anselm": ("warnings", {"MOVES": '{"FlowingJian","HesitantMoon","WheelOfHeaven","AbbotSweep","GuandaoSkyfall","BloodWave"}'}),
    "warnings of Anselm, second form": ("warnings", {"PHASE": "2", "MOVES": '{"FlowingJian","HesitantMoon","WheelOfHeaven","AbbotSweep","GuandaoSkyfall","BloodWave"}'}),
    "warnings of the others": ("warnings", {}), "boss impacts": ("boss_impacts", {}), "Wu": ("wu", {}), "the Wyrm": ("wyrm", {}), "spells": ("spells", {}), "arts": ("arts", {}),
}


def run(tree, scene, on):
    job, words = SCENES[scene]
    text = "\n".join(f"local {k} = {v}" for k, v in {"NEW": "false", **words}.items()) + "\n" + (HERE / f"{job}.luau").read_text(encoding="utf8")
    try: out = preview.luau(OFF % (text, "", "true" if on else "nil", ON if on else ""), Path(tree))
    except SystemExit as e: return ["FAILED " + str(e)[:600]]
    return [l for l in out.splitlines() if l.startswith(("FRAME", "SOUND", "LEFT"))]


def first(a, b):
    """Where two frames part, in words."""
    if not (a.startswith("FRAME") and b.startswith("FRAME")): return f"{a[:120]} | {b[:120]}"
    x, y = json.loads(a[6:]), json.loads(b[6:])
    for k in x:
        if x[k] != y.get(k):
            if isinstance(x[k], list) and len(x[k]) != len(y[k]): return f"second {x['t']}: {len(x[k])} {k} against {len(y[k])}"
            for i, j in zip(x[k], y[k]) if isinstance(x[k], list) else [(x[k], y[k])]:
                if i != j: return f"second {x['t']}, {k}: " + (", ".join(f"{q} {i[q]} -> {j.get(q)}" for q in i if i[q] != j.get(q))[:300] if isinstance(i, dict) else f"{i} -> {j}")
    return "new fields"


def main():
    a = argparse.ArgumentParser(); a.add_argument("old"); a.add_argument("new"); a.add_argument("--on", action="store_true"); a.add_argument("--only"); o = a.parse_args()
    names = [n for n in SCENES if (not o.only or o.only in n) and (not o.on or "Anselm" in n)]
    with ThreadPoolExecutor(4) as pool:
        got = {(n, t): pool.submit(run, tree, n, o.on and t == 1) for n in names for t, tree in enumerate((o.old, o.new))}
        wrong = 0
        for n in names:
            x, y = got[n, 0].result(), got[n, 1].result()
            broken = any(l.startswith("FAILED") for l in x + y)
            same = x == y and not broken
            wrong += broken or same == (o.on and "second form" not in n)
            things = sum(l.count('"p":') + l.count('"a":') for l in x)
            print(f"{'same  ' if same else 'BROKEN' if broken else 'DIFFER'} {n}: {len(x)} lines, {things} things drawn" + ("" if same else "\n       " + (next((l for l in x + y if l.startswith("FAILED")), None) or next((first(p, q) for p, q in zip(x, y) if p != q), f"{len(x)} lines against {len(y)}"))))
    print(f"same.py: {len(names) - wrong} of {len(names)} scenes as they should be with the switches {'on' if o.on else 'off'}")
    sys.exit(1 if wrong else 0)


if __name__ == "__main__": main()

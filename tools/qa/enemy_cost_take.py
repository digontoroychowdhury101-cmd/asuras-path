#!/usr/bin/env python3
"""What a crowd of detailed enemies costs, against the same number of plain ones: one Play, about 15 minutes, booked as a film ticket.

    python3 tools/qa/enemy_cost_take.py 1     # and 2, 3: the same readings with another body first, so order cannot decide it
    python3 tools/qa/enemy_cost_take.py new1  # and new2, new3: the new Oath-Bound Monk beside today's. He is put into this Play's library only

Today's Monk (15 mesh pieces, 19,414 triangles), the Monk with only five pieces casting a shadow, the grave-robber digger on
Roblox's own blocky body with its 17 added parts, and that body with nothing on it: 1, 6 and 12 of each at the grave-robber camp, camera fixed, empty ground read first and last.
Rows go to work/enemy_cost/run<N>.json. Evidence type: Studio, one player, idle enemies, nothing saved.
"""
import json
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import film_preflight as fp  # noqa: E402

BODIES = {"plain": ("GraveRobberDigger", "bare"), "digger": ("GraveRobberDigger", ""), "monk": ("CorruptWanderingMonk", ""), "monk, 5 shadows": ("CorruptWanderingMonk", "few")}
NEW = {"monk": BODIES["monk"], "new monk": ("CorruptWanderingMonk", "new"), "new monk, 5 shadows": ("CorruptWanderingMonk", "new few"), "new monk, cloth still": ("CorruptWanderingMonk", "new still")}
# Studio does not let a script touch the Maximum Frame Rate setting (tried 24 Dec), so frames stop at 60: read the cpu and gpu milliseconds.
LEVEL = '''local function safe(f) local ok, v = pcall(f); return if ok then tostring(v) else "?" end
return "saved " .. safe(function() return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Name end) .. ", editor " .. safe(function() return settings().Rendering.QualityLevel.Name end) .. ", landscape tier " .. tostring(game:GetService("Players").LocalPlayer:GetAttribute("LandscapeTier"))'''


# Who keeps the PC busy over ten seconds: the three programs with the most processor time, as a share of the whole PC, each with its busiest script.
# shortcut: a program that starts and ends within the ten seconds is not in the list; the total and the count of new ones hint at those.
BUSIEST = r'''$a=@{}; Get-CimInstance Win32_Process | % { $a[$_.ProcessId]=$_.KernelModeTime+$_.UserModeTime }; $t=Get-Date; Start-Sleep 10
$p=Get-CimInstance Win32_Process; $all=((Get-Date)-$t).TotalSeconds*[Environment]::ProcessorCount*1e7
$r=$p | ? { $_.ProcessId -ne 0 } | % { [pscustomobject]@{ n=$_.Name; used=($_.KernelModeTime+$_.UserModeTime)-[uint64]$a[$_.ProcessId]
  what=[regex]::Match("$($_.CommandLine)", '[^\\/\s"'']+\.(py|luau|js|ps1|sh|blend)\b').Value } }
$top=$r | group n | % { $u=($_.Group | measure used -Sum).Sum; $w=($_.Group | sort used -desc)[0].what
  [pscustomobject]@{ u=$u; s="$($_.Name) x$($_.Count) $([math]::Round($u/$all*100))%$(if ($w) { " ($w)" })" } } | sort u -desc | select -First 3
"$(($top | % { $_.s }) -join ', '); all programs together $([math]::Round(($r | measure used -Sum).Sum/$all*100))%; $(($p | ? { -not $a.ContainsKey($_.ProcessId) }).Count) started just now"'''


def plain(text: str) -> str:
    """Studio may hand a returned string back inside JSON quotes."""
    return json.loads(text) if text.startswith('"') else text


def apart(a: dict, b: dict) -> float:
    return abs(a["gpu"]["mean"] - b["gpu"]["mean"]) + abs(a["cpu"]["mean"] - b["cpu"]["mean"])


def main(name: str) -> None:
    run, bodies = int(name[-1]), NEW if name.startswith("new") else BODIES
    if bodies is NEW:
        sys.path.insert(0, str(HERE.parent / "animation" / "opening_cast"))
        import listener_template  # noqa: E402  (Characters')
        new_monk = listener_template.build(True)
    order = list(bodies)[run - 1:] + list(bodies)[:run - 1]
    out = HERE.parents[1] / "work" / "enemy_cost" / f"run{name}.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    rows = []
    for _ in range(10):  # up to 5 minutes: a busy PC would refuse the take, and this waits a spike out
        cpu = float(fp.powershell(fp.LOAD % 30).split()[0])
        print(time.strftime("%H:%M:%S"), f"cpu {cpu:.0f}%", flush=True)
        if cpu <= 60:
            break
    with fp.Take(str(out.parent / f"run{name}")) as take:
        def server(what):
            got = plain(take.luau(f'return game:GetService("ServerScriptService").QA_EnemyCost.Call:Invoke({what})', "Server"))
            if not got.startswith(("stood", "clear", "1 standing", "6 standing", "12 standing")):
                raise fp.Refused("the server side answered: " + got[:300])
            return got
        sample = (HERE / "EnemyCostSample.luau").read_text(encoding="utf-8")
        take.note("quality", take.luau(LEVEL))
        if bodies is NEW:
            built = plain(take.luau(new_monk, "Server"))
            take.note("new monk", built)
            if not built.startswith("BUILT"):
                raise fp.Refused("the new Monk was not built: " + built[:300])
        take.inject(HERE / "EnemyCost.server.luau")
        take.note("stand", server('"stand"'))
        time.sleep(30)
        take.note("stand", server('"stand"'))  # again, now that the ground is loaded for certain
        def read(body, n):
            said = server(f'"group", "{bodies[body][0]}", {n}, "{bodies[body][1]}"') if n else server('"clear"')
            take.focus()
            row = {"body": body, "n": n, "said": said, **json.loads(plain(take.luau(sample))), "load": fp.powershell(fp.LOAD % 2)}
            rows.append(row)
            out.write_text(json.dumps(rows, indent=1), encoding="utf-8")
            take.note("ROW", json.dumps(row))
            if n in (1, 12) or not n:
                take.still(f"{len(rows):02d}_{body.replace(', ', '_').replace(' ', '_')}_{n}")
            if row["inView"] != n:
                raise fp.Refused(f"{row['inView']} of {n} foes are in the picture")
        for _ in range(8):
            read("empty", 0)
            if len(rows) > 1 and apart(*rows[-2:]) <= 0.3:
                break
        else:
            raise fp.Refused("the empty ground never read the same twice")
        first = rows[-1]
        for body in order:
            for n in (1, 6, 12):
                read(body, n)
        read("empty", 0)
    drift = apart(first, rows[-1])
    print(f"empty at the start and the end differ by {drift:.2f} ms: {'VOID' if drift > 0.3 else 'fair'}")
    if drift > 0.3:
        raise SystemExit(1)


if __name__ == "__main__":
    if len(sys.argv) != 2 or sys.argv[1] not in ("1", "2", "3", "new1", "new2", "new3"):
        raise SystemExit(__doc__)
    try:
        main(sys.argv[1])
    except fp.Refused:
        print("busiest programs:", fp.powershell(BUSIEST), flush=True)
        raise

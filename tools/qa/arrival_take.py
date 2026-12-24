#!/usr/bin/env python3
"""Frame times on arrival, one Play each, booked as a film ticket (the PC must be quiet and Studio in front).

    python3 tools/qa/arrival_take.py rescue 1     # snow refuge by today's cold rescue, ravine overlook by the faded one, then the lobby's clouds
    python3 tools/qa/arrival_take.py rescue 2     # the other way round, so neither way gets the ground the other has loaded
    python3 tools/qa/arrival_take.py snow a       # walk 300 studs to the snow refuge, name what ate each frame over 100 ms, note the asset ids
    python3 tools/qa/arrival_take.py snow b       # the same walk with those ids loaded first: no stall now means first use was the cause

Everything printed is the result. Evidence type: Studio, one player, nothing saved.
"""
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import film_preflight as fp  # noqa: E402

fp.studio_mcp.Client.request.__defaults__ = (400,)  # reading the profiler back takes minutes, not the usual two

# Every frame from "arm" on; "read" splits it at the jump and at the moment the veil starts to lift (fade 0.5 + 0.35 s).
WATCH = '''local RS, plr = game:GetService("RunService"), game:GetService("Players").LocalPlayer
if _G.AW then _G.AW.conn:Disconnect() end
local w = { rows = {}, paused = 0 }; _G.AW = w
local root = plr.Character.HumanoidRootPart
local last, t0 = root.Position, os.clock()
w.conn = RS.RenderStepped:Connect(function(dt)
	local t = os.clock() - t0
	if (root.Position - last).Magnitude > 128 then w.jump = t; w.studs = (root.Position - last).Magnitude end
	last = root.Position
	if plr.GameplayPaused then w.paused += dt end
	table.insert(w.rows, { t, dt * 1000 })
end)
return "armed"'''
READ = '''local w = _G.AW; w.conn:Disconnect()
if not w.jump then return "NO JUMP SEEN" end
local from = %s
local seen, late, over, low = {}, 0, {}, 0
for _, r in w.rows do
	local at = r[1] - w.jump
	if at >= -0.6 and at <= 10 then
		if r[2] > 50 then table.insert(over, string.format("%%.0f@%%+.2f", r[2], at)) end
		if at >= from then table.insert(seen, r[2]); late = math.max(late, r[2]); if r[2] > 1000 / 60 * 1.5 then low += 1 end end
	end
end
table.sort(seen)
return string.format("jump %%.0f studs | in sight: worst %%.0f ms, slowest 5%%%% %%.1f ms, %%d of %%d frames under 40 fps | paused %%.2f s | every frame over 50 ms (ms@s from the jump): %%s",
	w.studs, late, seen[math.max(1, math.ceil(#seen * 0.95))], low, #seen, w.paused, #over > 0 and table.concat(over, " ") or "none")'''
SPOTS = {"Altar_SnowRefuge": (-4650, -5750), "Altar_RavineOverlook": (-6200, -1100)}  # nearest altar to each; 1,400 and 2,150 studs away
IDS = HERE.parents[1] / "work" / "snow_ids.lua"


def server(take, *args):
    said = ", ".join(f'"{a}"' if isinstance(a, str) else str(a) for a in args)
    got = take.luau(f'return game:GetService("ServerScriptService").QA_ArrivalFrames.Call:Invoke({said})', "Server")
    take.note(args[0], got)


def busy(take):
    take.note("load", fp.powershell(fp.LOAD % 5) + "  (CPU %, GB free; a reading over 80% is void)")


def rescue(take, order):
    take.inject(HERE / "ArrivalFrames.server.luau")
    for i, (altar, (x, z)) in enumerate(SPOTS.items()):
        cold = (i == 0) == (order == "1")
        server(take, "stand", x, z)
        time.sleep(25)
        take.focus()
        take.luau(WATCH)
        time.sleep(1)
        server(take, *(("fall",) if cold else ("fade", altar)))
        time.sleep(13)
        take.note("RESULT", f"{altar} {'cold, as it is now' if cold else 'streamed behind the fade'}: " + take.luau(READ % (0 if cold else 0.35)))
        busy(take)
    server(take, "lobby", 0, 4, 0)
    time.sleep(20)
    take.focus()
    take.luau(WATCH)
    server(take, "lobby", 250, 4, -200)     # over the clouds beside the lobby: they catch the fall about a second later
    time.sleep(12)
    take.note("RESULT", "the lobby's clouds, as they are now: " + take.luau(READ % 0))
    busy(take)


def lua(take, name, side="Client", **given):
    head = "".join(f"_G.{k} = {v}\n" for k, v in given.items())
    return take.luau(head + (HERE / name).read_text(encoding="utf-8"), side)


def snow(take, which):
    take.note("profiler", lua(take, "LongFrames.luau", MP_Mode='"start"'))
    take.inject(HERE / "ArrivalFrames.server.luau")
    server(take, "stand", -3154, -6461)
    time.sleep(25)
    if which == "b":
        take.note("preload", lua(take, "SnowDressingIds.luau", ID_Mode='"preload"', ID_List=IDS.read_text()))
        time.sleep(5)
    take.focus()
    take.luau(WATCH)
    take.note("walk", lua(take, "WalkTo.luau", "Server", WK_To="{ -3454, -6461 }"))
    time.sleep(30)
    got = take.luau('''local w, o, s, n = _G.AW, {}, 0, 0; w.conn:Disconnect()
for i, r in w.rows do s += r[2]; n += 1; if r[2] > 50 then table.insert(o, string.format("%.0f@%.1f", r[2], r[1])) end end
return string.format("%d frames, mean %.1f fps, over 50 ms: %s", n, 1000 * n / s, #o > 0 and table.concat(o, " ") or "none")''')
    take.note("RESULT", got)
    busy(take)
    if which == "a":
        ids = [i for i in lua(take, "SnowDressingIds.luau", ID_Mode='"collect"').split("IDS", 1)[1].strip('" \n').split(",") if i]
        IDS.parent.mkdir(exist_ok=True)
        IDS.write_text("{" + ",".join(f'"{i}"' for i in ids) + "}")
        take.note("ids", len(ids))
    take.note("LONG FRAMES", lua(take, "LongFrames.luau", MP_Mode='"dump"'))


if __name__ == "__main__":
    if len(sys.argv) != 3 or sys.argv[1] not in ("rescue", "snow"):
        raise SystemExit(__doc__)
    with fp.Take() as take:
        {"rescue": rescue, "snow": snow}[sys.argv[1]](take, sys.argv[2])

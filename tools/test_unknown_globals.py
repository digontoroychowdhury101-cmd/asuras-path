"""Every name a script in src uses is either its own or Roblox's.

A local used above the line that declares it compiles, and is nil when the game runs: on 24 Dec that stopped the whole client at its
start (ShenLakeController), after every other check had passed. The compiler's listing names each global a script reads.
Usage: python3 tools/test_unknown_globals.py [luau-compile]
"""
import os, re, shutil, subprocess, sys, tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
# Luau's own, then Roblox's. A new engine type used for the first time is added here.
KNOWN = set("""assert error getfenv getmetatable ipairs loadstring math newproxy next pairs pcall print rawequal rawget rawlen rawset require
select setfenv setmetatable string table tonumber tostring type typeof unpack xpcall _G _VERSION bit32 buffer coroutine debug os utf8 vector
delay elapsedTime game Game plugin script settings shared spawn stats task tick time UserSettings version wait warn workspace Workspace Enum
Axes BrickColor CatalogSearchParams CFrame Color3 ColorSequence ColorSequenceKeypoint Content DateTime DockWidgetPluginGuiInfo Faces
FloatCurveKey Font Instance NumberRange NumberSequence NumberSequenceKeypoint OverlapParams Path2DControlPoint PathWaypoint
PhysicalProperties Random Ray RaycastParams Rect Region3 Region3int16 RotationCurveKey SharedTable TweenInfo UDim UDim2 Vector2
Vector2int16 Vector3 Vector3int16""".split())
NAME = re.compile(r'\b(?:GETGLOBAL|SETGLOBAL|GETIMPORT)\b[^\[\n]*\[\'?"?([A-Za-z_]\w*)')


def unknown(files: list[str], compiler: str) -> set[str]:
    r = subprocess.run([compiler, "--text", *files], capture_output=True, text=True, encoding="utf-8", errors="replace")
    assert r.returncode == 0, r.stdout[-500:] + r.stderr[-500:]
    return set(NAME.findall(r.stdout)) - KNOWN


def main() -> int:
    compiler = sys.argv[1] if len(sys.argv) > 1 else os.environ.get("LUAU_COMPILE") or str(ROOT / "work/bin/luau/luau-compile.exe")
    compiler = os.path.abspath(shutil.which(compiler) or compiler)      # Windows starts "work/bin/luau/luau-compile" only by its full name
    with tempfile.TemporaryDirectory() as d:        # the check itself: the mistake is seen, the right order is not
        early, right = Path(d) / "early.luau", Path(d) / "right.luau"
        early.write_text("local M = {}\nfunction M.new() for k in LATER do print(k) end end\nlocal LATER = {}\nreturn M, LATER\n")
        right.write_text("local M = {}\nlocal LATER = {}\nfunction M.new() for k in LATER do print(k) end end\nreturn M\n")
        assert unknown([str(early)], compiler) == {"LATER"} and not unknown([str(right)], compiler)
    files = sorted(str(p) for p in (ROOT / "src").rglob("*.luau"))
    bad = 0
    for i in range(0, len(files), 60):              # 60 at a time: Windows limits a command's length
        for f in files[i:i + 60] if unknown(files[i:i + 60], compiler) else ():
            for name in sorted(unknown([f], compiler)):
                bad += 1
                print(f"FAIL {Path(f).relative_to(ROOT).as_posix()}: {name} is nobody's (used above its local, or misspelt)")
    print(f"unknown globals: {len(files)} scripts, {bad} unknown")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())

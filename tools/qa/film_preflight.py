#!/usr/bin/env python3
"""Prove a Studio take is worth filming before anything is filmed. Any failure ends the job at once, so the slot goes back.

    from film_preflight import Take
    with Take() as take:                      # quiet PC, Play, title passed, terrain done + 60 s, Studio focused
        take.inject("probe.server.luau")
        take.wait_open('return workspace:GetAttribute("FightOpen") == true', 120)
        take.in_frame("AzureWyrm")            # that enemy is on screen and its textures are loaded
        take.film("skarn", 28)                # mp4 copied to take.out

    python3 tools/qa/film_preflight.py        # dry run: every check that needs no fight, nothing recorded

Play is always stopped on the way out. Exit 1 with "PREFLIGHT FAILED: <what>" is a refusal, not a crash.
"""
from __future__ import annotations

import base64
import json
import os
import re
import shutil
import subprocess
import sys
import threading
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
sys.path.insert(0, str(HERE))
import studio_mcp  # noqa: E402

PLACE = 118614906972571
MAX_CPU, MIN_FREE_GB = 70, 1.0  # Studio's own Play needs about 1 GB more than Edit on this 15 GB PC
MIN_DISK_GB = 15  # a Play short of memory took 11 GB of disk within a minute (24 Dec), most likely Windows' swap file growing

LOAD = r'''$n=0;$s=0; 1..%d | %%{ $s += (Get-Counter '\Processor(_Total)\%% Processor Time').CounterSamples[0].CookedValue; $n++ }
"$([math]::Round($s/$n)) $([math]::Round((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory/1MB,1))"'''
FOCUS = r'''Add-Type 'using System; using System.Runtime.InteropServices; public class W {
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
[StructLayout(LayoutKind.Sequential)] public struct P { public int X, Y; }
[StructLayout(LayoutKind.Sequential)] public struct R { public int L, T, X, B; }
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
[DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
[DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(P p);
[DllImport("user32.dll")] public static extern IntPtr GetAncestor(IntPtr h, uint f);
[DllImport("user32.dll")] public static extern bool GetCursorPos(out P p);
[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
[DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, UIntPtr e);
[DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, uint f, UIntPtr e); }'
$p = Get-Process RobloxStudioBeta | ? { $_.MainWindowTitle -like '*Development*' } | select -First 1
if ([W]::GetForegroundWindow() -eq $p.MainWindowHandle) { 'True'; exit }  # the Alt below is a key to the game: it skips the opening
[W]::keybd_event(0x12,0,0,[UIntPtr]::Zero); [W]::keybd_event(0x12,0,2,[UIntPtr]::Zero)
[void][W]::ShowWindow($p.MainWindowHandle, 9); [void][W]::SetForegroundWindow($p.MainWindowHandle); Start-Sleep -Milliseconds 300
if ([W]::GetForegroundWindow() -ne $p.MainWindowHandle) {  # a pop-up of the Claude app holds the front and Windows refuses the request: click the empty title bar
[void][W]::SetProcessDPIAware(); $r = New-Object W+R; [void][W]::GetWindowRect($p.MainWindowHandle, [ref]$r)
$at = New-Object W+P; $at.X = [int]($r.L + 0.75 * ($r.X - $r.L)); $at.Y = $r.T + 16; $was = New-Object W+P; [void][W]::GetCursorPos([ref]$was)
if ([W]::GetAncestor([W]::WindowFromPoint($at), 2) -eq $p.MainWindowHandle) { [void][W]::SetCursorPos($at.X, $at.Y); [W]::mouse_event(2,0,0,0,[UIntPtr]::Zero); [W]::mouse_event(4,0,0,0,[UIntPtr]::Zero); Start-Sleep -Milliseconds 300; [void][W]::SetCursorPos($was.X, $was.Y) } }
[W]::GetForegroundWindow() -eq $p.MainWindowHandle'''
TERRAIN = '''local p = game:GetService("ReplicatedStorage"):FindFirstChild("AsurasPath"); p = p and p:FindFirstChild("Perf")
local d, t = p and p:GetAttribute("TerrainDone"), p and p:GetAttribute("TerrainTotal")
return tostring(d) .. "/" .. tostring(t) .. (if d ~= nil and d == t then " done" else "")'''
TITLE = 'return if game:GetService("Lighting"):FindFirstChild("AsuraTitleSky") then "title up" else "title gone"'
# Loads every map of the nearest surfaces on screen: one missing map of the four draws the whole part as clay.
# shortcut: this proves they load, not that Studio has drawn them yet (2048 maps can lag a minute); look at a still first when texture is the subject.
TEXTURES = '''local cam, parts, list = workspace.CurrentCamera, {}, {}
for _, root in %s do
	for _, sa in root:GetDescendants() do
		local p = sa:IsA("SurfaceAppearance") and sa.ColorMap ~= "" and sa.Parent
		if p and p:IsA("BasePart") then
			local _, on = cam:WorldToViewportPoint(p.Position)
			if on then table.insert(parts, { sa, (p.Position - cam.CFrame.Position).Magnitude }) end
		end
	end
end
table.sort(parts, function(a, b) return a[2] < b[2] end)
for i = 1, math.min(#parts, 6) do
	for _, map in { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" } do
		local id = parts[i][1][map]
		if id ~= "" then local d = Instance.new("Decal"); d.Texture = id; table.insert(list, d) end -- PreloadAsync reports nothing for a SurfaceAppearance itself
	end
end
local good, bad = 0, {}
if #list > 0 then game:GetService("ContentProvider"):PreloadAsync(list, function(id, st)
	if st == Enum.AssetFetchStatus.Success then good += 1 else table.insert(bad, id .. " " .. st.Name) end
end) end
return good .. " maps, bad " .. #bad .. " " .. table.concat(bad, " ")'''
NAMED = '''(function() local t = {} for _, m in workspace:GetDescendants() do
if m:IsA("Model") and (m.Name == "%s" or m:GetAttribute("AsuraEncounter") == "%s") then table.insert(t, m) end end return t end)()'''
# An opaque window over the middle of the picture (23 Dec: an empty dialogue panel hid a whole boss film).
COVER = '''local pg, size = game:GetService("Players").LocalPlayer.PlayerGui, workspace.CurrentCamera.ViewportSize
for _, at in { Vector2.new(0.5, 0.5), Vector2.new(0.4, 0.4), Vector2.new(0.6, 0.6) } do
	for _, g in pg:GetGuiObjectsAtPosition(size.X * at.X, size.Y * at.Y) do
		if g.BackgroundTransparency < 0.5 or (g:IsA("ImageLabel") and g.Image ~= "" and g.ImageTransparency < 0.5) then return "covered by " .. g:GetFullName() end
	end
end
return "clear"'''
TARGET = '''for _, m in workspace:GetDescendants() do
	if m:IsA("Model") and (m.Name == "%s" or m:GetAttribute("AsuraEncounter") == "%s") and m:FindFirstChildWhichIsA("BasePart", true) then
		local cam, box, size = workspace.CurrentCamera, m:GetBoundingBox()
		local at, on = cam:WorldToViewportPoint(box.Position)
		if not on then return "off screen" end
		local params = RaycastParams.new(); params.FilterDescendantsInstances = { m, game:GetService("Players").LocalPlayer.Character }
		local hit = workspace:Raycast(cam.CFrame.Position, box.Position - cam.CFrame.Position, params)
		if hit and hit.Instance.Transparency < 0.5 then return "hidden behind " .. hit.Instance:GetFullName() end
		return "in frame"
	end
end
return "not in the world"'''


# How high the player jumps in the next 1.5 s: an open menu takes the jump and every blow from him.
JUMPS = '''local root = game:GetService("Players").LocalPlayer.Character.HumanoidRootPart
local y, top = root.Position.Y, 0
for _ = 1, 90 do top = math.max(top, root.Position.Y - y); task.wait() end
return string.format("%.2f", top)'''


def quiet_for() -> float:
    """Seconds since a real key or mouse move at this PC, or another program's fake one. The keys a film sends go through Studio's
    own plugin and do not count (Player feel, film 363: a hand on the keyboard, and twenty minutes in which he only walked)."""
    import ctypes
    last = (ctypes.c_uint * 2)(8, 0)
    ctypes.windll.user32.GetLastInputInfo(last)
    return ((ctypes.windll.kernel32.GetTickCount() - last[1]) & 0xFFFFFFFF) / 1000


def powershell(script: str) -> str:
    return subprocess.run(["powershell", "-NoProfile", "-Command", script], capture_output=True, text=True).stdout.strip()


class Refused(SystemExit):
    def __init__(self, why: str) -> None:
        print(f"PREFLIGHT FAILED: {why}", flush=True)
        super().__init__(1)


# A boss's mind that fails on every step is only a WARNING in the game: 1163 read "0 errors" over 2,978 of them (26 Dec 2026).
HEAR = """local log, heard = game:GetService("LogService"), {}
_G.TakeHeard = heard
local function hear(text, kind)
	if kind ~= Enum.MessageType.MessageError and kind ~= Enum.MessageType.MessageWarning then return end
	local key = (if kind == Enum.MessageType.MessageError then "error " else "warning ") .. string.gsub(string.sub(text, 1, 300), "%s+", " ")
	heard[key] = (heard[key] or 0) + 1
end
for _, m in log:GetLogHistory() do hear(m.message, m.messageType) end
log.MessageOut:Connect(hear)
return "listening" """
HEARD = "if not _G.TakeHeard then (function() " + HEAR.replace('return "listening"', "") + """ end)() end
local out = {}
for key, n in _G.TakeHeard do table.insert(out, n .. "\\t" .. key) end
table.sort(out)
return "heard\\n" .. table.concat(out, "\\n")"""
SCRIPT_FAULT = re.compile(r"^error \S.*?:\d+: |^warning (\[[A-Z][^\]]*\]|OverworldTerrain:|Title field).*(fail|error|attempt to|could not|refused|never )|^warning Infinite yield", re.I)


def script_faults(text: str) -> list[str]:
    """Out of what a side has heard: only the faults of scripts, with how often each came. A picture that would not load is not one."""
    rows = [line.split("\t", 1) for line in text.strip('"').replace("\\n", "\n").replace("\\t", "\t").split("\n") if "\t" in line]
    return [f"{n} times: {fault}" for n, fault in rows if SCRIPT_FAULT.search(fault)]


class Take:
    development = True  # this one films in the Development place itself; a take on a test copy says False
    planned = None  # a take that breaks something on purpose: a pattern for the faults it expects

    def __init__(self, out: str | None = None) -> None:
        self.out = Path(out or os.environ.get("ASURA_FILM_OUT") or HERE.parents[1] / "work/films" / time.strftime("%m%d-%H%M"))
        self.playing = False

    def tool(self, name: str, **args):
        client = studio_mcp.Client()
        try:
            ok, text = client.call(name, {"studio_id": self.sid, **args} if name != "list_roblox_studios" else args)
            self.images = client.images if name == "screen_capture" else []
            return text
        finally:
            client.close()

    def luau(self, code: str, side: str = "Client") -> str:
        return self.tool("execute_luau", datamodel_type=side, code=code).strip()

    def note(self, what: str, value: object = "") -> None:
        print(time.strftime("%H:%M:%S"), what, value, flush=True)

    def until(self, what: str, good, seconds: float) -> str:
        end, last = time.time() + seconds, ""
        while time.time() < end:
            last = good()
            if last:
                self.note(what, last)
                return last
            time.sleep(3)
        raise Refused(f"{what} not reached in {seconds:.0f} s")

    def __enter__(self) -> "Take":
        try:
            self.start()
        except BaseException:
            self.__exit__()
            raise
        return self

    def __exit__(self, *broke) -> None:
        if self.playing:
            faults = self.faults()
            self.tool("start_stop_play", is_start=False)
            self.playing = False
            self.note("play stopped")
            if faults and broke and broke[0] is None:  # a take that broke already says so itself
                raise Refused("VOID: a script of the game failed while this ran, so nothing seen here counts. " + " | ".join(faults)[:900])

    def faults(self) -> list[str]:
        """The game's own scripts that failed or warned of a caught failure since the Play began, on both sides."""
        found = []
        for side in ("Server", "Client"):
            try:
                text = self.luau(HEARD, side)
            except Exception as e:  # noqa: BLE001  (the Play must still be stopped)
                text = repr(e)
            if not text.strip('"').startswith("heard"):
                self.note("FAULTS NOT READ", f"{side}: {text[:200]}")
            found += [f"{side}, {f}" for f in script_faults(text) if not (self.planned and re.search(self.planned, f))]
        self.note("script faults", found or "none")
        return found

    def ready(self) -> None:
        """A quiet PC with room, and the one Development window in Edit and in front."""
        end = time.time() + 300  # a full test run just before this one leaves the PC busy for a while
        while True:
            reading = powershell(LOAD % 60).split()
            if len(reading) != 2:  # Windows gave no answer: ask again, for as long as a busy PC is waited for
                if time.time() > end:
                    raise Refused("Windows gives no load reading")
                time.sleep(3)
                continue
            cpu, free = map(float, reading)
            self.note("load", f"cpu {cpu:.0f}% over a minute, {free} GB free")
            if cpu <= MAX_CPU or time.time() > end:
                break
        if cpu > MAX_CPU:
            raise Refused(f"the PC is busy: {cpu:.0f}% CPU over a minute (limit {MAX_CPU}%)")
        if free < MIN_FREE_GB:
            raise Refused(f"only {free} GB of memory free (need {MIN_FREE_GB})")
        disk = shutil.disk_usage(HERE).free / 2**30
        if disk < MIN_DISK_GB:
            raise Refused(f"only {disk:.1f} GB of disk free (need {MIN_DISK_GB})")
        self.sid = ""
        studios = [s for s in json.loads(self.tool("list_roblox_studios"))["studios"] if s.get("placeId") == PLACE]
        if len(studios) != 1:
            raise Refused(f"{len(studios)} Studio windows have the Development place open, need 1")
        self.sid = studios[0]["id"]
        if studios[0]["mode"] != "Edit":
            raise Refused("a Play is already running")
        self.focus()

    def start(self) -> None:
        self.ready()
        self.tool("start_stop_play", is_start=True)
        self.playing = True
        title = subprocess.run([sys.executable, str(HERE / "pass_title.py"), self.sid, "300"], capture_output=True, text=True)
        if title.returncode:
            raise Refused("the title screen would not pass: " + (title.stdout + title.stderr)[-300:])
        for side in ("Server", "Client"):
            self.note(f"{side} faults", self.luau(HEAR, side))
        self.until("terrain", lambda: (lambda s: s if s.endswith("done") else "")(self.luau(TERRAIN, "Server")), 420)
        time.sleep(60)  # textures stream in after the ground
        self.until("title", lambda: (lambda s: s if "gone" in s else "")(self.luau(TITLE)), 60)
        self.textures("{ workspace }")
        self.focus()

    def focus(self) -> None:
        """Never takes the front from a person: 20 seconds without key or mouse first, ten minutes of waiting at most."""
        until = time.time() + 600
        for _ in range(3):
            if powershell(FOCUS.split("[W]::keybd_event")[0]).endswith("True"):
                return
            while quiet_for() < 20:
                if time.time() > until:
                    raise Refused("somebody is using the PC: the front was not taken")
                time.sleep(2)
            if powershell(FOCUS).endswith("True"):
                return
        raise Refused("Studio would not come to the front (someone is using the PC?)")

    def textures(self, where: str) -> None:
        got = self.luau(TEXTURES % where)
        self.note("textures", got)
        if got.startswith("0 maps") or "bad 0" not in got:
            raise Refused("textures are not loading, the world would film as clay: " + got[:300])

    def inject(self, path: str | Path) -> None:
        done = subprocess.run([sys.executable, str(HERE / "qa_inject.py"), str(path), self.sid, *["--development"] * self.development], capture_output=True, text=True)
        if done.returncode:
            raise Refused(f"{path} would not start: " + (done.stdout + done.stderr)[-300:])
        self.note("inject", Path(path).name)

    def wait_open(self, luau: str, seconds: float, side: str = "Server") -> None:
        """luau returns true once the thing to film is really happening."""
        self.until("open", lambda: self.luau(luau, side).endswith("true"), seconds)

    def in_frame(self, name: str) -> None:
        got = self.luau(TARGET % (name, name))
        self.note("target", f"{name} {got}")
        if got != "in frame":
            raise Refused(f"{name} is {got}")
        self.textures(NAMED % (name, name))
        self.uncovered()

    def obeys(self) -> None:
        """Before a scene that drives the player with keys: he jumps, or Backspace closes what is open and he is asked again."""
        press = lambda key: self.tool("user_keyboard_input", datamodel_type="Client", actions=[{"action": "keyPress", "key_code": key}])
        for _ in range(3):
            got: list[str] = []
            reading = threading.Thread(target=lambda: got.append(self.luau(JUMPS)))
            reading.start(); time.sleep(0.5); press("Space"); reading.join()
            if got and float(got[0].strip('"') or 0) > 1.5:
                time.sleep(0.6)  # he lands
                return
            self.note("DOES NOT OBEY", got)
            press("Backspace"); time.sleep(0.8)
        raise Refused("the player obeys no key: something is open that Backspace does not close")

    def uncovered(self) -> None:
        got = self.luau(COVER)
        self.note("view", got)
        if got != "clear":
            raise Refused("the picture is " + got)

    def still(self, name: str) -> Path:
        self.tool("screen_capture", capture_id=name, datamodel_type="Client")
        if not self.images:
            raise Refused("Studio gave no picture")
        self.out.mkdir(parents=True, exist_ok=True)
        path = self.out / f"{name}.png"
        path.write_bytes(base64.b64decode(self.images[0]))
        self.note("still", path)
        return path

    def film(self, name: str, seconds: float) -> Path:
        """Studio keeps about the first 30 s of a recording, so a longer one is refused."""
        if seconds > 29:
            raise Refused("a recording keeps only its first 30 s: film in parts")
        self.focus()
        self.uncovered()
        self.tool("video_capture", datamodel_type="Client", is_start=True)
        began = time.time()
        time.sleep(seconds)
        quiet, ran = quiet_for(), time.time() - began
        reply = self.tool("video_capture", datamodel_type="Client", is_start=False)
        self.out.mkdir(parents=True, exist_ok=True)
        (self.out / f"{name}.json").write_text(reply, encoding="utf-8")
        video = next((v for v in strings(json.loads(reply)) if v.endswith(".mp4") and Path(v).exists()), None)
        if not video:
            raise Refused("no video came back: " + reply[:300])
        path = self.out / f"{name}.mp4"
        shutil.copyfile(video, path)
        self.note("film", path)
        if quiet < ran:
            self.note("REAL INPUT AT THE PC during this film", f"{quiet:.0f} s before its end: look at it before you trust it")
        return path


def strings(value) -> list[str]:
    if isinstance(value, str):
        return [value]
    items = value.values() if isinstance(value, dict) else value if isinstance(value, list) else []
    return [s for item in items for s in strings(item)]


# tried on a good and a bad console, each time this file is loaded
_bad = script_faults('"heard\\n2978\\twarning [CharacterService] Step listener failed: ServerScriptService.AsurasPath.Services.BossTactics:40: attempt to index nil\\n1\\terror Workspace.X.Y:12: boom"')
assert len(_bad) == 2 and _bad[0].startswith("2978 times: warning [CharacterService]")
assert not script_faults("heard\n3\terror Failed to upload TexturePack (Reason: PublishService AssetUpload failed. HTTP StatusCode: 429)\n1\twarning [Persistence] mock store in use\n1\terror ContentId: rbxassetid://1 failed due to: Asset type does not match")

if __name__ == "__main__":
    assert 0 <= quiet_for() < 1e7
    with Take() as take:
        take.still("dry_run")
    print("PREFLIGHT PASSED")

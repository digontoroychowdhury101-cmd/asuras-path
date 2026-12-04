#!/usr/bin/env python3
"""Titan Underhall shell: a real Play-session client view for screenshots (local QA only).

Commands (STUDIO is optional and matches a Studio name; the default is AsurasPath):

    python3 tools/qa/underhall_play_view.py rows
        Offline. Reads shell_layout.json and foot_offsets.json, then reports how many shell rows
        it yields and checks each row has a foot offset. Touches no Studio.

    python3 tools/qa/underhall_play_view.py inject [STUDIO]
        Builds the server source with the rows generated from shell_layout.json (the layout grows,
        so nothing is hard-coded), then inserts UnderhallPlayView.server.luau as a Script in
        ServerScriptService and UnderhallPlayView.client.luau as a LocalScript in PlayerScripts.
        Run it after Play has started. Re-run after every Play or layout change.

    python3 tools/qa/underhall_play_view.py status [STUDIO]
        Prints UnderhallStatus, UnderhallReady and the last live shot.

    python3 tools/qa/underhall_play_view.py shot NAME [STUDIO]
        Selects a camera preset and waits (up to 60 s) until the client reports it on screen.
        NAME is one of: nave, oculus, haunch, dais. Then call screen_capture.

    python3 tools/qa/underhall_play_view.py release [STUDIO]
        Returns the camera to the player.

Flow: inject, then Play runs the title. The client clicks Begin Journey with a real mouse click
(VirtualInputManager, so the Studio window must be focused), clicks Enter the Path and Understood
when they appear, skips the prologue, and fires Ready. The server carves the hall once terrain is
written over it, places the shell rows, and moves the player in, anchored and KO-protected, streaming
on the hall. `status` reads "in the hall" when it is ready. Presets: see the client SHOTS table.

Nothing is saved or published; Stop removes both scripts. Evidence type of anything seen: seeded
Studio diagnostic (a QA camera over a Play-only cut), not gameplay.
"""
from __future__ import annotations

import json
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parent
ROOT = TOOLS.parent
sys.path.insert(0, str(TOOLS))
sys.path.insert(0, str(HERE))
import studio_mcp  # noqa: E402
from human_playtest import INSERT, call  # noqa: E402

LAYOUT = ROOT / 'outputs/boss-integration-2026-12-03/titan-underhall/shell_layout.json'
FEET = ROOT / 'work/titan_underhall_upload/foot_offsets.json'
SERVER = HERE / 'UnderhallPlayView.server.luau'
CLIENT = HERE / 'UnderhallPlayView.client.luau'
MARK = '{} -- @@UNDERHALL_ROWS@@'
SHOTS = ('nave', 'oculus', 'haunch', 'dais')
INJECT_NAME = 'QA_UnderhallPlayView'


def lua_num(value: float) -> str:
    text = f'{round(float(value), 6):.6f}'.rstrip('0').rstrip('.')
    return '0' if text in ('', '-0') else text


def build_rows() -> list[tuple[str, list[float], list[float]]]:
    """(piece, 12 Roblox CFrame values relative to the hall origin, foot offset) per layout instance."""
    layout = json.loads(LAYOUT.read_text(encoding='utf-8'))
    feet = json.loads(FEET.read_text(encoding='utf-8'))
    rows = []
    for inst in layout['instances']:
        name = inst['variant']
        cframe = [float(v) for v in inst['roblox']['cframe']]
        if len(cframe) != 12:
            raise SystemExit(f'{name}: roblox.cframe has {len(cframe)} values, expected 12')
        if name not in feet:
            raise SystemExit(f'{name}: no foot offset in {FEET}')
        rows.append((name, cframe, [float(v) for v in feet[name]]))
    if not rows:
        raise SystemExit(f'{LAYOUT}: no instances')
    return rows


def lua_rows(rows: list[tuple[str, list[float], list[float]]]) -> str:
    lines = []
    for name, cframe, foot in rows:
        nums = ','.join(lua_num(v) for v in cframe)
        feet = ','.join(lua_num(v) for v in foot)
        lines.append(f'\t{{"{name}",{nums},{{{feet}}}}}')
    return '{\n' + ',\n'.join(lines) + '\n}'


def server_source() -> str:
    text = SERVER.read_text(encoding='utf-8')
    if text.count(MARK) != 1:
        raise SystemExit(f'{SERVER.name}: expected exactly one {MARK!r} marker')
    source = text.replace(MARK, lua_rows(build_rows()))
    if ']==]' in source:
        raise SystemExit('source contains the long-string terminator ]==]')
    return source


def session(want: str):
    client = studio_mcp.Client()
    studios = json.loads(client.call('list_roblox_studios', {})[1])['studios']
    match = [s for s in studios if want in (s.get('name') or '')] or studios
    if not match:
        raise SystemExit('No Studio is open.')
    return client, match[0]['id']


def server_eval(client, sid: str, body: str) -> str:
    return call(client, sid, 'Server', f'local r = game:GetService("ReplicatedStorage")\n{body}')


def cmd_rows() -> int:
    rows = build_rows()
    counts: dict[str, int] = {}
    for name, _, _ in rows:
        counts[name] = counts.get(name, 0) + 1
    print(f'{len(rows)} shell rows from {LAYOUT.relative_to(ROOT).as_posix()}; every row has a foot offset.')
    for name in sorted(counts):
        print(f'  {counts[name]:3d}  {name}')
    return 0


def cmd_inject(want: str) -> int:
    source = server_source()
    client, sid = session(want)
    print(call(client, sid, 'Server', INSERT % ('game:GetService("ServerScriptService")', INJECT_NAME, 'Script',
                                                 INJECT_NAME, source, INJECT_NAME)))
    holder = 'game:GetService("Players").LocalPlayer:WaitForChild("PlayerScripts")'
    print(call(client, sid, 'Client', INSERT % (holder, INJECT_NAME, 'LocalScript', INJECT_NAME,
                                                CLIENT.read_text(encoding='utf-8'), INJECT_NAME)))
    return 0


def cmd_status(want: str) -> int:
    client, sid = session(want)
    print(server_eval(client, sid, 'return "status=" .. tostring(r:GetAttribute("UnderhallStatus")) .. " | ready="'
                      ' .. tostring(r:GetAttribute("UnderhallReady")) .. " | live=" .. tostring(r:GetAttribute("UnderhallShotLive"))'))
    return 0


def cmd_shot(name: str, want: str) -> int:
    if name not in SHOTS:
        raise SystemExit(f'unknown shot {name!r}; choose one of: {", ".join(SHOTS)}')
    client, sid = session(want)
    # Clear first so a repeat of the same preset still changes the attribute and the client re-applies it.
    server_eval(client, sid, f'r:SetAttribute("UnderhallShotLive", "")\nr:SetAttribute("UnderhallShot", "")\n'
                             f'task.wait(0.4)\nr:SetAttribute("UnderhallShot", "{name}")\nreturn "requested {name}"')
    deadline = time.time() + 60
    live = ''
    while time.time() < deadline:
        live = server_eval(client, sid, 'return tostring(r:GetAttribute("UnderhallShotLive"))').strip()
        if live == name:
            print(f'{name} live; capture now')
            return 0
        time.sleep(1)
    status = server_eval(client, sid, 'return tostring(r:GetAttribute("UnderhallStatus"))')
    raise SystemExit(f'{name} not live after 60 s (live={live!r}, status={status!r})')


def cmd_release(want: str) -> int:
    client, sid = session(want)
    print(server_eval(client, sid, 'r:SetAttribute("UnderhallShot", "")\nreturn "released"'))
    return 0


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        raise SystemExit(__doc__)
    cmd, rest = argv[1], argv[2:]
    if cmd == 'rows':
        return cmd_rows()
    if cmd == 'inject':
        return cmd_inject(rest[0] if rest else 'AsurasPath')
    if cmd == 'status':
        return cmd_status(rest[0] if rest else 'AsurasPath')
    if cmd == 'shot':
        if not rest:
            raise SystemExit(f'usage: shot NAME [STUDIO]; NAME is one of: {", ".join(SHOTS)}')
        return cmd_shot(rest[0], rest[1] if len(rest) > 1 else 'AsurasPath')
    if cmd == 'release':
        return cmd_release(rest[0] if rest else 'AsurasPath')
    raise SystemExit(__doc__)


if __name__ == '__main__':
    raise SystemExit(main(sys.argv))

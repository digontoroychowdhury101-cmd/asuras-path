#!/usr/bin/env python3
"""Run the three-answer combat battery in a running Studio Play session (local QA only).

    python3 tools/qa/combat_styles_run.py STUDIO LABEL ENCOUNTER [quick | TRIALS]

STUDIO is a substring of the place name or an id prefix. Press Play first (one player) and wait for the
world. LABEL names the build under test (for example baseline-9d9b5dc); ENCOUNTER is one of the keys of
ENCOUNTERS below. The script inserts tools/qa/CombatStylesProbe.server.luau into ServerScriptService,
stands the player in front of the foe and runs the same exchanges every time, so two builds can be
compared line for line. `quick` runs a quarter of the trials, to check the wiring.

Replies are written verbatim to outputs/combat-system-2026-12-07/LABEL/ENCOUNTER_server-timed.txt.
Nothing is saved or published; pressing Stop removes the probe. Evidence type: seeded placement and
server-timed player input against the live AI. It is not ordinary play and says nothing about latency.
"""
from __future__ import annotations

import datetime
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import studio_mcp  # noqa: E402
from lobby_capture import studio_id  # noqa: E402

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]

# key: (name fragment of the foe, x, z of its post, stand-off in studs, weapon forced on the player)
ENCOUNTERS = {
    'B1_monk': ('Oath-Bound Monk', -2540, -1601, 6, 'Jian'),
    'B1_swordsman': ('Unrelieved Guard', -2750, -1855, 6, 'Jian'),
    'B1_yard': ('Sparring Phantom', 15, -705, 6, 'Jian'),
}

INSERT = '''local holder = game:GetService("ServerScriptService")
local old = holder:FindFirstChild("AsuraStylesProbe")
if old then old:Destroy() end
local s = Instance.new("Script")
s.Name = "AsuraStylesProbe"
s.Source = [==[%s]==]
s.Parent = holder
return "inserted"'''

INVOKE = '''local fn = game:GetService("ServerStorage"):WaitForChild("StylesQA", 10)
if not fn then return "probe missing" end
return fn:Invoke(%s)'''


def lua(value) -> str:
    if isinstance(value, bool):
        return 'true' if value else 'false'
    if isinstance(value, (int, float)):
        return repr(value)
    return '"' + str(value).replace('\\', '\\\\').replace('"', '\\"') + '"'


def call(client: studio_mcp.Client, sid: str, code: str, timeout: float = 240) -> str:
    reply = client.request('tools/call', {'name': 'execute_luau', 'arguments':
                                          {'code': code, 'datamodel_type': 'Server', 'studio_id': sid}}, timeout=timeout)
    result = reply.get('result') or {}
    text = '\n'.join(c.get('text', '') for c in result.get('content') or [] if c.get('type') == 'text')
    if reply.get('error') or result.get('isError'):
        return f'ERROR: {reply.get("error") or text}'
    return text


def main() -> int:
    if len(sys.argv) < 4 or sys.argv[3] not in ENCOUNTERS:
        print(__doc__)
        print('encounters:', ', '.join(ENCOUNTERS))
        return 2
    want, label, encounter = sys.argv[1:4]
    quick = len(sys.argv) > 4 and sys.argv[4] == 'quick'
    n = 2 if quick else int(sys.argv[4]) if len(sys.argv) > 4 and sys.argv[4].isdigit() else 8
    kind, x, z, distance, weapon = ENCOUNTERS[encounter]
    client = studio_mcp.Client()
    try:
        sid = studio_id(client, want)
        state = client.call('get_studio_state', {'studio_id': sid})[1]
        if 'Server' not in state or 'Client' not in state:
            raise SystemExit('Studio is not in Play. Press Play (one player), wait for the world, then run this again.')
        out = [f'label {label}', f'encounter {encounter}', f'started {datetime.datetime.now().isoformat(timespec="seconds")}', '']

        def op(name: str, *args) -> str:
            # The probe's info line names the player by Roblox user id; keep it out of logs and committed output.
            reply = re.sub(r'player -?\d+', 'player <id>', call(client, sid, INVOKE % ', '.join(lua(a) for a in (name, *args))))
            out.extend([f'## {name} {" ".join(str(a) for a in args)}', reply, ''])
            print(f'## {name} {args}\n{reply}\n')
            return reply

        print(call(client, sid, INSERT % (HERE / 'CombatStylesProbe.server.luau').read_text(encoding='utf-8')))
        placed = op('station', kind, x, z, distance, weapon)
        found = re.search(r'foe (-?\d+)', placed)
        if not found:
            raise SystemExit(f'No foe for {encounter}: {placed}')
        foe = int(found.group(1))
        op('info')
        # The riposte, the dodge punish and the guard punish: what each answer buys.
        op('exchange', 'deflect', foe, n, 0.05, True, 70)
        op('exchange', 'dash', foe, n, 0.05, True, 70)
        op('exchange', 'guard', foe, n, 0.05, True, 70)
        op('exchange', 'none', foe, max(2, n // 2), 0.05, False, 50)
        # Deflect and dash timing: how early each answer may be pressed.
        for lead in (0.15, 0.10, 0.083, 0.067, 0.05, 0.033, 0.017):
            op('exchange', 'deflect', foe, max(2, n // 2), lead, False, 50)
        for lead in (0.20, 0.10, 0.025):
            op('exchange', 'dash', foe, max(2, n // 2), lead, False, 50)
        # Guard taps: three and five a second.
        seconds = 8 if quick else 30
        op('taps', foe, seconds, 3)
        op('taps', foe, seconds, 5)
        op('station', kind, x, z, distance + 14, weapon)
        op('dashTrack', 1.0, 1, 0)
        folder = ROOT / 'outputs' / 'combat-system-2026-12-07' / label
        folder.mkdir(parents=True, exist_ok=True)
        path = folder / f'{encounter}_server-timed.txt'
        path.write_text('\n'.join(out), encoding='utf-8')
        print(f'wrote {path}')
        return 0
    finally:
        client.close()


if __name__ == '__main__':
    raise SystemExit(main())

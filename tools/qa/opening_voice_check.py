#!/usr/bin/env python3
"""The voiced prologue in Studio: first entry, skip, missing or never-loading clips, respawn, rejoin, two players.
Local QA only; it never saves and never publishes. Run from the repo root.

    python3 tools/qa/opening_voice_check.py inject PLAN [STUDIO]     one client, after Play has started
    python3 tools/qa/opening_voice_check.py collect [STUDIO]         waits for that client's report, checks it, saves it
    python3 tools/qa/opening_voice_check.py twoplayer PLANS [STUDIO] Edit mode: two real clients, probe removed after
    python3 tools/qa/opening_voice_check.py result [STUDIO]          reads the two-player result, checks it, saves it
    python3 tools/qa/opening_voice_check.py clean [STUDIO]           Edit mode: removes any probe left in the place

PLAN is a comma list for one player: the first mode is the real entry (title, Creation, prologue); the rest replay in the
same session through PrologueController.Play(force). PLANS gives each player a plan, in join order, separated by "|".
Modes: full, skip, missing, respawn (OpeningVoiceProbe.client.luau). A new Play session is a rejoin: Studio runs on mock
persistence, so every session enters as a newcomer. The VirtualInputManager clicks need the Studio window focused.
Expected times come from src/client/Controllers/OpeningVoice.luau and PrologueController.luau. Results are saved to
outputs/research/opening-voice/studio/. Evidence type: seeded Studio diagnostic (a probe drives the menus and reads the
screen), not a human playtest.
"""
from __future__ import annotations

import datetime
import json
import re
import sys
import time
import uuid
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parent
ROOT = TOOLS.parent
sys.path.insert(0, str(TOOLS))
import studio_mcp  # noqa: E402

SERVER = HERE / 'OpeningVoiceProbe.server.luau'
CLIENT = HERE / 'OpeningVoiceProbe.client.luau'
OUT = ROOT / 'outputs/research/opening-voice/studio'
NONCE_FILE = ROOT / 'work/opening_voice_check.nonce'
TAG = '[OpeningVoiceQA]'
TOL = 0.2

voice = (ROOT / 'src/client/Controllers/OpeningVoice.luau').read_text(encoding='utf-8')
CONST = {k: float(v) for k, v in re.findall(r'Voice\.(Lead|Tail|Late|PreloadWait) = ([\d.]+)', voice)}
CARDS = [{'line': a, 'sub': b, 'subAt': float(c), 'length': float(d)} for a, b, c, d in
         re.findall(r'Line = "([^"]*)",\s*Sub = "([^"]*)",\s*SubAt = ([\d.]+), Length = ([\d.]+)', voice)]
FADE = float(re.search(r'local FADE = ([\d.]+)', (ROOT / 'src/client/Controllers/PrologueController.luau').read_text(encoding='utf-8')).group(1))
LIFT = 1.4  # PrologueController: the story veil lifts over 1.4 s
assert len(CARDS) == 4 and {'Lead', 'Tail', 'Late'} <= CONST.keys(), 'line table not found in OpeningVoice.luau'


def schedule() -> tuple[list[dict], float]:
    out, start = [], 0.0
    for card in CARDS:
        ends = CONST['Lead'] + card['length'] + CONST['Tail']
        out.append({'start': start, 'clip': start + CONST['Lead'], 'sub': start + CONST['Lead'] + card['subAt'],
                    'out': start + ends, 'length': card['length'], 'line': card['line'], 'subText': card['sub']})
        start += ends + FADE * 0.7
    return out, start


def check(rec: dict) -> list[tuple[str, bool, str]]:
    """Checks one prologue record against the line table. Returns (check, passed, detail) rows."""
    rows: list[tuple[str, bool, str]] = []

    def ok(name: str, cond: bool, detail: str = '') -> None:
        rows.append((name, bool(cond), detail))

    def near(value, target, tol=TOL) -> bool:
        return value is not None and abs(value - target) <= tol

    if rec.get('error'):
        ok('probe saw the prologue', False, rec['error'])
        return rows
    sched, lift = schedule()
    mode, act = rec.get('mode'), rec.get('actAt')
    skipped = mode == 'skip' and act is not None
    seen = [c for c in sched if not skipped or c['start'] <= act]
    cards, clips = rec.get('cards') or [], rec.get('clips') or []
    ok('cards shown', len(cards) == len(seen), f'{len(cards)} of {len(seen)} expected')
    for i, want in enumerate(seen):
        got = cards[i] if i < len(cards) else {}
        n = i + 1
        ok(f'card {n} text', got.get('line') == want['line'] and got.get('sub') == want['subText'], got.get('line', '-'))
        ok(f'card {n} starts {want["start"]:.2f}', near(got.get('setAt'), want['start']) and near(got.get('lineShown'), want['start'], 0.3),
           f'set {got.get("setAt")} shown {got.get("lineShown")}')
        if not skipped or act > want['sub']:
            ok(f'card {n} second line at {want["sub"]:.2f}', near(got.get('subShown'), want['sub']), f'{got.get("subShown")}')
        if not skipped or act > want['out']:
            ok(f'card {n} fades out at {want["out"]:.2f}', near(got.get('out'), want['out']), f'{got.get("out")}')
        key = f'Asura_Voice_Opening_{n}'
        mine = [c for c in clips if c.get('name') == key]
        if mode == 'missing' and n == 2:
            ok('card 2 blank slot: no clip, timing kept', not mine, f'{len(mine)} clips')
            continue
        if skipped and act < want['clip']:
            ok(f'card {n}: no clip after the skip', not mine, f'{len(mine)} clips')
            continue
        clip = mine[0] if len(mine) == 1 else {}
        ok(f'clip {n} made once at {want["clip"]:.2f}', len(mine) == 1 and near(clip.get('made'), want['clip']), f'{len(mine)} at {clip.get("made")}')
        if mode == 'missing' and n == 3:
            ok(f'clip 3 never loads and is stopped at the {CONST["Late"]} s check', clip.get('loaded') is None and near(clip.get('gone'), want['clip'] + CONST['Late']),
               f'loaded {clip.get("loaded")} gone {clip.get("gone")}')
            continue
        ok(f'clip {n} loads and plays', clip.get('loaded') is not None and clip.get('playing') is not None
           and clip['loaded'] <= clip['made'] + CONST['Late'], f'loaded {clip.get("loaded")} playing {clip.get("playing")}')
        if skipped and act < want['out']:
            ok(f'clip {n} stops at the skip', clip.get('gone') is not None and 0 <= clip['gone'] - act <= 0.25, f'gone {clip.get("gone")} skip {act}')
        else:
            # A clip plays from the moment it loads, so it ends one length after that, inside its card's hold.
            began = clip.get('loaded') or want['clip']
            ok(f'clip {n} plays to its end ({want["length"]:.2f} s) inside its card', near(clip.get('gone'), began + want['length'], 0.15)
               and (clip.get('gone') or 99) <= want['out'] + 0.05 and near(clip.get('length'), want['length'], 0.1),
               f'began {began} gone {clip.get("gone")} card out {want["out"]:.2f} length {clip.get("length")}')
    extra = [c for c in clips if not any(c.get('name') == f'Asura_Voice_Opening_{i + 1}' for i in range(len(seen)))]
    ok('no clip beyond the cards shown', not extra, ', '.join(c.get('name', '?') for c in extra))
    ok('no clip left after the veil', not any(c.get('left') for c in clips), '')
    lift_at, gone_at = rec.get('liftAt'), rec.get('goneAt')
    if skipped:
        ok('veil starts lifting at the skip', lift_at is not None and 0 <= lift_at - act <= 0.3, f'lift {lift_at} skip {act}')
    else:
        ok(f'veil lifts at {lift:.2f}', near(lift_at, lift, 0.25), f'{lift_at}')
    ok(f'veil gone {LIFT} s after the lift', lift_at is not None and gone_at is not None and near(gone_at - lift_at, LIFT, 0.25), f'{lift_at} -> {gone_at}')
    ok('handoff banner shown', rec.get('banner') is True, f'{rec.get("banner")}')
    if mode == 'respawn':
        ok('respawned during the prologue', rec.get('respawnedAt') is not None, f'kill {act} back {rec.get("respawnedAt")}')
    walk = rec.get('walk')
    if walk is not None:
        moved = max(walk.get('first', -1), walk.get('second', -1))
        ok('walks after the veil (1 s of W)', moved >= 4, json.dumps(walk))
    return rows


def report(records_by_player: dict[str, list[dict]], extra: dict, label: str) -> int:
    # Solo Play runs as the Studio account: name players by join order so no account name reaches a saved file.
    records_by_player = {f'Player{i + 1}' if not name.startswith('Player') else name: recs
                         for i, (name, recs) in enumerate(records_by_player.items())}
    OUT.mkdir(parents=True, exist_ok=True)
    stamp = datetime.datetime.now().strftime('%Y%m%d-%H%M%S')
    failed = 0
    lines = []
    for player, records in records_by_player.items():
        for rec in records:
            rows = check(rec)
            bad = [r for r in rows if not r[1]]
            failed += len(bad)
            lines.append(f'{player} {rec.get("path")}:{rec.get("mode")}  {len(rows) - len(bad)}/{len(rows)} passed')
            for name, passed, detail in rows:
                lines.append(f'  {"PASS" if passed else "FAIL"}  {name}  {detail}')
    for key, value in extra.items():
        lines.append(f'{key}: {value}')
    text = '\n'.join(lines)
    print(text)
    path = OUT / f'{stamp}-{label}.json'
    path.write_text(json.dumps({'label': label, 'records': records_by_player, 'extra': extra, 'checks': text}, indent=1), encoding='utf-8')
    print(f'saved {path.relative_to(ROOT)}; {failed} failed')
    return 1 if failed else 0


def studio(client: studio_mcp.Client, want: str) -> str:
    studios = json.loads(client.call('list_roblox_studios', {})[1])['studios']
    match = [s for s in studios if want in (s.get('name') or '') or want == s.get('id')]
    if not match:
        raise SystemExit(f'no Studio matches {want!r}')
    return match[0]['id']


def luau(client: studio_mcp.Client, sid: str, model: str, code: str, timeout: float = 120) -> str:
    reply = client.request('tools/call', {'name': 'execute_luau', 'arguments': {'code': code, 'datamodel_type': model, 'studio_id': sid}}, timeout=timeout)
    result = reply.get('result') or {}
    text = ' '.join(c.get('text', '') for c in result.get('content') or [] if c.get('type') == 'text')
    if reply.get('error') or result.get('isError'):
        raise SystemExit(f'{model} execute_luau failed: {reply.get("error") or text}')
    return text


def long_string(text: str) -> str:
    level = 1
    while f']{"=" * level}]' in text:
        level += 1
    return f'[{"=" * level}[{text}]{"=" * level}]'


def inject_code(parent: str, cls: str, name: str, source: str) -> str:
    return (f'local holder = {parent}\nlocal old = holder:FindFirstChild("{name}")\nif old then old:Destroy() end\n'
            f'local s = Instance.new("{cls}")\ns.Name = "{name}"\ns.Source = {long_string(source)}\ns.Parent = holder\n')


EVENT = ('local RS = game:GetService("ReplicatedStorage")\nlocal old = RS:FindFirstChild("OpeningVoiceQA")\nif old then old:Destroy() end\n'
         'local ev = Instance.new("RemoteEvent")\nev.Name = "OpeningVoiceQA"\nev:SetAttribute("{attr}", "{value}")\n'
         'ev:SetAttribute("Nonce", "{nonce}")\nev.Parent = RS\n')
CLEAN = ('local n = 0\nfor _, x in {game:GetService("ReplicatedStorage"):FindFirstChild("OpeningVoiceQA"), '
         'game:GetService("ServerScriptService"):FindFirstChild("QA_OpeningVoice"), '
         'game:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("QA_OpeningVoiceClient")} do x:Destroy(); n += 1 end\n')


def pump(client: studio_mcp.Client, sid: str) -> bool:
    """Performs one input the client probe asked for (OVQA_Req), since an injected script may not use
    VirtualInputManager. Clicks go through user_mouse_input, keys through user_keyboard_input. True if one ran."""
    text = luau(client, sid, 'Client', 'return game:GetService("Players").LocalPlayer:GetAttribute("OVQA_Req") or ""', timeout=30)
    found = re.search(r'\{.*\}', text)
    if not found:
        return False
    req = json.loads(found.group(0))
    if req['kind'] == 'click':
        actions = [{'action': 'moveTo', 'x': req['x'], 'y': req['y']}, {'action': 'wait', 'wait_time_ms': 150},
                   {'action': 'mouseButtonClick', 'mouse_button': 'left'}]
        client.call('user_mouse_input', {'studio_id': sid, 'datamodel_type': 'Client', 'actions': actions})
    else:
        hold = int(float(req.get('hold') or 0.05) * 1000)
        actions = ([{'action': 'keyPress', 'key_code': req['key']}] if hold <= 60 else
                   [{'action': 'keyDown', 'key_code': req['key']}, {'action': 'wait', 'wait_time_ms': hold},
                    {'action': 'keyUp', 'key_code': req['key']}])
        client.call('user_keyboard_input', {'studio_id': sid, 'datamodel_type': 'Client', 'actions': actions})
    luau(client, sid, 'Client', f'game:GetService("Players").LocalPlayer:SetAttribute("OVQA_Done", {int(req["id"])})\nreturn "ok"')
    print(f'{time.strftime("%H:%M:%S")} performed {req}', flush=True)
    return True


MULTI_PRINT = """local Http = game:GetService("HttpService")
local decoded, summary = false, nil
if ok then decoded, summary = pcall(Http.JSONDecode, Http, result) end
if decoded and type(summary) == "table" then
	for name, list in summary.reports or {} do
		for index, one in list do print(string.format("{TAG} report %s {nonce} %d/%d %s", name, index, #list, one)) end
	end
	print("{TAG} multiplayer {nonce} true " .. Http:JSONEncode({ players = summary.players, complete = summary.complete, serverClips = summary.serverClips }))
else
	print("{TAG} multiplayer {nonce} false " .. tostring(result))
end"""


def reports_from_console(client: studio_mcp.Client, sid: str, nonce: str) -> dict[str, list[dict]]:
    """Each player's records, once all of them are in the console (one record a line: index/total)."""
    text = client.call('get_console_output', {'studio_id': sid})[1]
    parts: dict[str, dict[int, dict]] = {}
    totals: dict[str, int] = {}
    for match in re.finditer(re.escape(TAG) + r' report (\S+) ' + re.escape(nonce) + r' (\d+)/(\d+) (\{.*\})\s*$', text, re.M):
        parts.setdefault(match.group(1), {})[int(match.group(2))] = json.loads(match.group(4))
        totals[match.group(1)] = int(match.group(3))
    return {name: [got[i] for i in sorted(got)] for name, got in parts.items() if len(got) == totals[name]}


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    command = sys.argv[1]
    want = 'AsurasPath'
    arg = sys.argv[2] if len(sys.argv) > 2 else ''
    if command in ('inject', 'twoplayer') and len(sys.argv) > 3:
        want = sys.argv[3]
    elif command in ('collect', 'result', 'clean') and arg:
        want = arg
    client = studio_mcp.Client()
    try:
        sid = studio(client, want)
        state = client.call('get_studio_state', {'studio_id': sid})[1]
        if command == 'inject':
            if 'Server' not in state or 'Client' not in state:
                raise SystemExit('Studio is not in Play (one client). Start Play, then inject before Begin Journey.')
            nonce = uuid.uuid4().hex[:8]
            NONCE_FILE.write_text(nonce)
            server = SERVER.read_text(encoding='utf-8')
            print(luau(client, sid, 'Server', EVENT.replace('{attr}', 'Plan').replace('{value}', arg).replace('{nonce}', nonce)
                       + inject_code('game:GetService("ServerScriptService")', 'Script', 'QA_OpeningVoice', server) + 'return "server probe in"'))
            print(luau(client, sid, 'Client', inject_code('game:GetService("Players").LocalPlayer:WaitForChild("PlayerScripts")', 'LocalScript',
                                                          'QA_OpeningVoiceClient', CLIENT.read_text(encoding='utf-8')) + 'return "client probe in"'))
            print(f'injected, plan {arg}, nonce {nonce}. Keep the Studio window focused for the clicks.')
            return 0
        if command == 'collect':
            nonce = NONCE_FILE.read_text().strip()
            deadline, next_read = time.time() + 480, 0.0
            while time.time() < deadline:
                if not pump(client, sid):
                    time.sleep(0.3)
                if time.time() >= next_read:
                    next_read = time.time() + 10
                    found = reports_from_console(client, sid, nonce)
                    if found:
                        return report(found, {'nonce': nonce, 'players': len(found)}, 'single')
            raise SystemExit('no report within 8 minutes; read get_console_output for [OpeningVoiceQA] lines')
        if command == 'twoplayer':
            if 'Server' in state:
                raise SystemExit('Stop Play first: the two-player test launches from Edit.')
            nonce = uuid.uuid4().hex[:8]
            NONCE_FILE.write_text(nonce)
            code = (EVENT.replace('{attr}', 'Plans').replace('{value}', arg).replace('{nonce}', nonce)
                    + inject_code('game:GetService("ServerScriptService")', 'Script', 'QA_OpeningVoice', SERVER.read_text(encoding='utf-8'))
                    + inject_code('game:GetService("StarterPlayer").StarterPlayerScripts', 'LocalScript', 'QA_OpeningVoiceClient',
                                  CLIENT.read_text(encoding='utf-8'))
                    + 'task.spawn(function()\n'
                    + '\tlocal ok, result = pcall(function() return game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, { OpeningVoice = true }) end)\n'
                    + '\t' + CLEAN.replace('\n', '\n\t')
                    # The console garbles JSON nested inside JSON, so print each report on its own line (as the
                    # single-client probe does) and a summary without the nested strings.
                    + MULTI_PRINT.replace('{TAG}', TAG).replace('{nonce}', nonce).replace('\n', '\n\t') + '\n'
                    + 'end)\nreturn "two-player test launched; probe removed from Edit when it ends"')
            print(luau(client, sid, 'Edit', code))
            print(f'nonce {nonce}. Run `result` when the test windows close (about 4 to 8 minutes).')
            return 0
        if command == 'result':
            nonce = NONCE_FILE.read_text().strip()
            text = client.call('get_console_output', {'studio_id': sid})[1]
            match = re.search(re.escape(TAG) + r' multiplayer ' + re.escape(nonce) + r' (true|false) (.*)$', text, re.M)
            if not match:
                raise SystemExit('no two-player result yet')
            if match.group(1) != 'true':
                raise SystemExit('the two-player test failed to run: ' + match.group(2)[:400])
            summary = json.loads(match.group(2))
            records = reports_from_console(client, sid, nonce)
            extra = {'players': summary.get('players'), 'complete': summary.get('complete'),
                     'server clips (must be none)': summary.get('serverClips')}
            code = report(records, extra, 'twoplayer')
            if summary.get('serverClips') or not summary.get('complete'):
                print('FAIL  every client reported and no clip reached the server')
                return 1
            return code
        if command == 'clean':
            print(luau(client, sid, 'Edit', CLEAN + 'return "removed " .. n'))
            return 0
        raise SystemExit(f'unknown command {command}')
    finally:
        client.close()


if __name__ == '__main__':
    sys.exit(main())

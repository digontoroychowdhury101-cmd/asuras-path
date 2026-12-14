#!/usr/bin/env python3
"""The new opening's first slice in Studio (OpeningService behind its switch). Local QA only; never saves or publishes.

    python3 tools/qa/opening_check.py inject [STUDIO]     Play running (one client), before Begin Journey: server probe in
    python3 tools/qa/opening_check.py watch [STUDIO]      after tools/qa/pass_title.py: run 1 (the newcomer's own), then a
                                                          Replay skipped from the Skip button; checks and saves single.json
    python3 tools/qa/opening_check.py twoplayer [STUDIO]  Edit mode: two clients each ask for a Replay; probe removed after
    python3 tools/qa/opening_check.py result [STUDIO]     reads the two-player lines, checks them, saves twoplayer.json
    python3 tools/qa/opening_check.py clean [STUDIO]      Edit mode: removes any probe left in the place
    python3 tools/qa/opening_check.py hud [STUDIO]        Play past the title, switch off: no opening GUI, HUD not hidden

The probe (tools/qa/OpeningProbe.server.luau) turns the switch on with the workspace attribute and prints flat
"[OpeningQA] PlayerN runK key=value" lines. Studio runs on mock persistence, so every session enters as a newcomer and
nothing reaches saved data. Evidence type: seeded Studio diagnostic, not a human playtest. Results go to
outputs/research/opening-slice/studio/.
"""
from __future__ import annotations

import datetime
import json
import re
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(HERE.parent))
import studio_mcp  # noqa: E402

PROBE = (HERE / 'OpeningProbe.server.luau').read_text(encoding='utf-8')
OUT = ROOT / 'outputs/research/opening-slice/studio'
LINE = re.compile(r'\[OpeningQA\] (Player\d+) run(\d+) (\w+)=(.*?)\s*$', re.M)
rules = (ROOT / 'src/shared/OpeningRules.luau').read_text(encoding='utf-8')
LINES = re.findall(r'"([^"]+)"', re.search(r'Rules\.Lines = table\.freeze\(\{(.*?)\n\}\)', rules, re.S).group(1))
CUTSCENE = float(re.search(r'Rules\.Cutscene = ([\d.]+)', rules).group(1))
DUEL_MIN, DUEL_MAX = (float(x) for x in re.search(r'Rules\.Duel = \{ Min = ([\d.]+), Max = ([\d.]+) \}', rules).groups())
TRIGGER = '''local r = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath"):WaitForChild("Net"):WaitForChild("OpeningIntent", 20)
task.wait(25)
if r then r:FireServer({ action = "Replay" }) end'''
GUI = '''local p = game:GetService("Players").LocalPlayer
local g = p.PlayerGui:FindFirstChild("AsuraOpening")
local line = g and g:FindFirstChildOfClass("TextLabel")
return tostring(p:GetAttribute("AsuraOpeningBeat")) .. "|" .. tostring(g and g.Enabled) .. "|" .. (line and line.TextTransparency < 0.5 and line.Text or "")'''
# 15 Dec: the 14 Dec checks passed while every HUD stayed hidden, because nothing looked at the HUD. HudVisibility turns
# ProximityPromptService off exactly when its cinematic layer hides the HUD, so Enabled = true means the HUD is shown.
HUD = '''local p = game:GetService("Players").LocalPlayer
local g = p.PlayerGui:FindFirstChild("AsuraOpening")
return tostring(p:GetAttribute("AsuraOpeningBeat")) .. "|" .. tostring(g ~= nil and g.Enabled) .. "|" .. tostring(game:GetService("ProximityPromptService").Enabled)'''


def hud_checks(client, sid: str) -> list[tuple[str, bool]]:
    beat, shown, prompts = luau(client, sid, 'Client', HUD).strip().splitlines()[-1].split('|')
    return [('no beat set', beat == 'nil'), ('opening GUI (Skip) not on screen', shown == 'false'),
            ('HUD shown (prompts layer on)', prompts == 'true')]


def long_string(text: str) -> str:
    level = 1
    while f']{"=" * level}]' in text:
        level += 1
    return f'[{"=" * level}[{text}]{"=" * level}]'


def inject(parent: str, cls: str, name: str, source: str) -> str:
    return (f'local holder = {parent}\nlocal old = holder:FindFirstChild("{name}")\nif old then old:Destroy() end\n'
            f'local s = Instance.new("{cls}")\ns.Name = "{name}"\ns.Source = {long_string(source)}\ns.Parent = holder\n')


CLEAN = ('local n = 0\nfor _, c in { game:GetService("ServerScriptService"), game:GetService("StarterPlayer").StarterPlayerScripts } do\n'
         '\tfor _, name in { "QA_Opening", "QA_OpeningClient" } do local s = c:FindFirstChild(name); if s then s:Destroy(); n += 1 end end\nend\n')


def luau(client: studio_mcp.Client, sid: str, model: str, code: str) -> str:
    reply = client.request('tools/call', {'name': 'execute_luau', 'arguments': {'code': code, 'datamodel_type': model, 'studio_id': sid}}, timeout=90)
    result = reply.get('result') or {}
    text = ' '.join(c.get('text', '') for c in result.get('content') or [] if c.get('type') == 'text')
    if reply.get('error') or result.get('isError'):
        raise SystemExit(f'{model} execute_luau failed: {reply.get("error") or text}')
    return text


def records(text: str) -> dict:
    out: dict = {}
    for player, run, key, value in LINE.findall(text):
        out.setdefault(player, {}).setdefault(int(run), {})[key] = value
    return out


def num(run: dict, key: str) -> float:
    try:
        return float(run.get(key, 'nan'))
    except ValueError:
        return float('nan')


def check_run(run: dict, skipped: bool) -> list[tuple[str, bool]]:
    checks = [
        ('the Bell Warden stands opposite', run.get('friend') == 'true' and 12 <= num(run, 'gap') <= 16),
        ('the loan raises max HP by 30%+', num(run, 'loan_maxhp') >= 1.3 * num(run, 'restored_maxhp')),  # own max HP, read once the loan is off
        ('the loan holds the Jian', run.get('loan_weapon') == 'Jian'),
        ('own HP and weapon back after', run.get('restored_ok') == 'true'),
        ('the stand-in is gone after', run.get('friend_gone') == 'true'),
        ('profile byte-equal loan-on to loan-off', run.get('unchanged') == 'true'),
        ('woke at the Glade altar', num(run, 'wake_off') <= 3),
        ('finished', run.get('done') == 'true'),
    ]
    if skipped:
        checks.append(('Skip ends it before the duel runs out', num(run, 'total_s') < CUTSCENE + DUEL_MIN))
    else:
        checks += [
            (f'cutscene about {CUTSCENE:.0f} s', abs(num(run, 'cutscene_s') - CUTSCENE) <= 1),
            (f'duel {DUEL_MIN:.0f}-{DUEL_MAX:.0f} s', DUEL_MIN - 1 <= num(run, 'duel_s') <= DUEL_MAX + 1),
            ('both held above 0 HP all duel', run.get('ko_protected') == 'true' and num(run, 'min_hp_player') >= 1 and num(run, 'min_hp_friend') >= 1),
            ('the stand-in closed to fighting range', num(run, 'nearest') <= 8),
            ('the stand-in landed hits', num(run, 'min_hp_player') < num(run, 'loan_maxhp')),
            ('the thread lifted the body 7+ studs', num(run, 'lift') >= 7),
        ]
    return checks


def save(name: str, payload: dict, checks: list[tuple[str, bool]]) -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    for label, ok in checks:
        print(('PASS  ' if ok else 'FAIL  ') + label)
    passed = sum(ok for _, ok in checks)
    payload.update({'when': datetime.datetime.now().isoformat(timespec='seconds'), 'passed': passed, 'checks': len(checks),
                    'results': [{'check': c, 'ok': ok} for c, ok in checks]})
    (OUT / f'{name}.json').write_text(json.dumps(payload, indent=1) + '\n', encoding='utf-8')
    print(f'{passed}/{len(checks)} -> {OUT / (name + ".json")}')
    return 0 if passed == len(checks) else 1


def main() -> int:
    command = sys.argv[1] if len(sys.argv) > 1 else ''
    want = sys.argv[2] if len(sys.argv) > 2 else 'Development'
    client = studio_mcp.Client()
    try:
        studios = json.loads(client.call('list_roblox_studios', {})[1])['studios']
        match = [s for s in studios if want in (s.get('name') or '') or want == s.get('id')]
        if not match:
            raise SystemExit(f'no Studio matches {want!r}')
        sid = match[0]['id']
        if command == 'inject':
            print(luau(client, sid, 'Server', inject('game:GetService("ServerScriptService")', 'Script', 'QA_Opening', PROBE) + 'return "probe in"'))
            return 0
        if command == 'watch':
            seen: dict = {}
            phase, deadline, beat_at = 'run1', time.time() + 420, {}
            while time.time() < deadline:
                beat, enabled, text = luau(client, sid, 'Client', GUI).strip().split('|', 2)
                key = f'{phase}:{beat}'
                beat_at.setdefault(key, time.time())
                if text:
                    seen.setdefault(phase, set()).add(text)
                found = records(client.call('get_console_output', {'studio_id': sid})[1]).get('Player1', {})
                if phase == 'run1' and found.get(1, {}).get('done') == 'true':
                    phase = 'run2'
                    luau(client, sid, 'Client', 'game:GetService("ReplicatedStorage").AsurasPath.Net.OpeningIntent:FireServer({ action = "Replay" }) return "replay"')
                elif phase == 'run2' and beat == 'Duel' and time.time() - beat_at[key] >= 3 and 'clicked' not in beat_at:
                    beat_at['clicked'] = time.time()
                    client.call('user_mouse_input', {'studio_id': sid, 'datamodel_type': 'Client', 'actions': [
                        {'action': 'moveTo', 'instance_path': 'LocalPlayer.PlayerGui.AsuraOpening.TextButton'},
                        {'action': 'mouseButtonClick', 'mouse_button': 'left'}]})
                elif phase == 'run2' and found.get(2, {}).get('done') == 'true':
                    shown = seen.get('run1', set()) | seen.get('run2', set())  # run 1 may start before the watch
                    checks = [(f'run 1, {label}', ok) for label, ok in check_run(found[1], False)]
                    checks += [(f'run 2 (Replay, Skip clicked), {label}', ok) for label, ok in check_run(found[2], True)]
                    checks += [(f'line shown: {line}', line in shown) for line in LINES if line != 'Skip']
                    checks.append(('OpeningDone still set after the replay', found[2].get('flag') == 'true'))
                    time.sleep(1.5)  # the GUI hides 0.6 s after the last beat
                    checks += [(f'after the opening, {label}', ok) for label, ok in hud_checks(client, sid)]
                    return save('single', {'mode': 'single client', 'runs': found, 'lines_seen': sorted(shown)}, checks)
                time.sleep(0.5)
            raise SystemExit('no finished run within 7 minutes; read get_console_output for [OpeningQA] lines')
        if command == 'twoplayer':
            code = (inject('game:GetService("ServerScriptService")', 'Script', 'QA_Opening', PROBE)
                    + inject('game:GetService("StarterPlayer").StarterPlayerScripts', 'LocalScript', 'QA_OpeningClient', TRIGGER)
                    + 'task.spawn(function()\n'
                    + '\tlocal ok, result = pcall(function() return game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, { Opening = true }) end)\n'
                    + '\t' + CLEAN.replace('\n', '\n\t')
                    + 'print("[OpeningQA] multiplayer " .. tostring(ok))\n'
                    + '\tif type(result) == "string" then for _, l in string.split(result, "\\n") do print(l) end end\n'
                    + 'end)\nreturn "two-player test launched; probe removed from Edit when it ends"')
            print(luau(client, sid, 'Edit', code))
            return 0
        if command == 'result':
            text = client.call('get_console_output', {'studio_id': sid})[1]
            found = records(text)
            if '[OpeningQA] multiplayer true' not in text or len(found) < 2:
                raise SystemExit(f'no two-player result yet ({len(found)} players reported)')
            checks = []
            for player in sorted(found):
                checks += [(f'{player}, {label}', ok) for label, ok in check_run(found[player][1], False)]
            positions = {found[p][1].get('pos') for p in found}
            checks.append(('each player duels in their own lane', len(positions) == len(found)))
            return save('twoplayer', {'mode': 'two players', 'runs': found}, checks)
        if command == 'hud':
            switch = luau(client, sid, 'Server', 'return tostring(workspace:GetAttribute("AsuraNewOpening"))').strip().splitlines()[-1]
            checks = [('switch off', switch != 'true')] + hud_checks(client, sid)
            return save('hud_switch_off', {'mode': 'single client, switch off'}, checks)
        if command == 'clean':
            print(luau(client, sid, 'Edit', CLEAN + 'return "removed " .. n'))
            return 0
        raise SystemExit(__doc__)
    finally:
        client.close()


if __name__ == '__main__':
    sys.exit(main())

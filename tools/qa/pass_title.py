#!/usr/bin/env python3
"""Click through the title, Creation and prologue of a running Studio Play session, as a player does.

    python3 tools/qa/pass_title.py [STUDIO] [SECONDS]

Run it after a harness starts Play (for example the WuCourt launcher). It clicks Begin Journey, Enter the Path and Understood
through the MCP user_mouse_input tool and presses Space while the prologue is up. A LocalScript cannot do this: it lacks the
capability to send VirtualInputManager input (11 Dec). It exits once none of those screens has been up for 3 s, or at SECONDS
(default 300). Nothing is saved.
"""
from __future__ import annotations

import json
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import studio_mcp  # noqa: E402
from human_playtest import call  # noqa: E402

# Returns "<step>|<instance_path>" for the first screen that is up, "prologue|", "wait|" or "clear|".
PROBE = '''local pg = game:GetService("Players").LocalPlayer.PlayerGui
local function ready(b) return b and b:IsA("TextButton") and b.Visible and b.TextTransparency <= 0.05 and b.AbsoluteSize.X > 0 end
local function path(b) return "LocalPlayer.PlayerGui." .. string.sub(b:GetFullName(), #pg:GetFullName() + 2) end
local title, creation = pg:FindFirstChild("AsuraTitle"), pg:FindFirstChild("AsuraCreation")
local begin = title and title.Enabled and title:FindFirstChild("Begin Journey", true)
if ready(begin) then return "begin|" .. path(begin) end
local confirm = creation and creation:FindFirstChild("Confirm", true)
if ready(confirm) then return "confirm|" .. path(confirm) end
for _, d in pg:GetDescendants() do if d:IsA("TextButton") and d.Text == "Understood" and ready(d) then return "understood|" .. path(d) end end
if pg:FindFirstChild("AsuraPrologue") then return "prologue|" end
if title or creation then return "wait|" end
return "clear|"'''


def tool(client: studio_mcp.Client, name: str, args: dict) -> None:
    reply = client.request('tools/call', {'name': name, 'arguments': args}, timeout=60)
    result = reply.get('result') or {}
    if reply.get('error') or result.get('isError'):
        raise SystemExit(f'{name} failed: {reply.get("error") or result}')


def main() -> int:
    want = sys.argv[1] if len(sys.argv) > 1 else 'Development'
    limit = time.monotonic() + (float(sys.argv[2]) if len(sys.argv) > 2 else 300)
    client = studio_mcp.Client()
    studios = json.loads(client.call('list_roblox_studios', {})[1])['studios']
    # an id or a name part; an unnamed second instance listed first took the takes' clicks on 15 Dec
    match = [s for s in studios if want == s.get('id') or want in (s.get('name') or '')] or studios
    if not match:
        raise SystemExit('No Studio is open.')
    sid = match[0]['id']
    clear_since = None
    while time.monotonic() < limit:
        step, _, at = call(client, sid, 'Client', PROBE).strip().partition('|')
        if step == 'clear':
            clear_since = clear_since or time.monotonic()
            if time.monotonic() - clear_since >= 3:
                print('clear')
                return 0
        else:
            clear_since = None
        if at:
            print(f'{time.strftime("%H:%M:%S")} click {step}')
            tool(client, 'user_mouse_input', {'studio_id': sid, 'datamodel_type': 'Client', 'actions': [
                {'action': 'moveTo', 'instance_path': at}, {'action': 'mouseButtonClick', 'mouse_button': 'left'}]})
            time.sleep(1.5)
        elif step == 'prologue':
            tool(client, 'user_keyboard_input', {'studio_id': sid, 'datamodel_type': 'Client', 'actions': [
                {'action': 'keyPress', 'key_code': 'Space'}]})
            time.sleep(3)
        else:
            time.sleep(1)
    print('stopped with a screen still up')
    return 1


if __name__ == '__main__':
    raise SystemExit(main())

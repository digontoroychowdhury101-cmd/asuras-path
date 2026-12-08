#!/usr/bin/env python3
"""Two-player PerfQA runs that keep their result (local Studio QA only; nothing is saved or published).

    python3 tools/qa/perfqa_multiplayer.py launch [STUDIO]          # Edit: start ExecuteMultiplayerTestAsync(2, {})
    python3 tools/qa/perfqa_multiplayer.py status [STUDIO]          # one line: running / finished, ok, result length
    python3 tools/qa/perfqa_multiplayer.py wait [STUDIO] [MINUTES]  # poll every 20 s until finished (default 45 min)
    python3 tools/qa/perfqa_multiplayer.py fetch OUT.json [STUDIO]  # write the EndTest JSON to OUT.json

STUDIO is a Studio id prefix or a name fragment (default: the first Studio listed; name one when several are open).

Why: ExecuteMultiplayerTestAsync returns the JSON the server passes to StudioTestService:EndTest
(tools/qa/PerfQA.server.luau ends a two-player run that way), and the test windows close with it.
In queue 5b (8 Dec) the launch kept only a failure warning, so the frame data was lost, and a poller
waited on the closed server for 32 minutes. Here the launch stores the return in the Edit session's
_G.PerfQAMulti, "wait" ends as soon as it arrives, and "fetch" reads it in 7,000-character chunks
because the MCP cuts replies at about 8 KB. Hold heavy.lock from "launch" until "wait" returns.
"""
from __future__ import annotations

import json
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import studio_mcp  # noqa: E402

CHUNK = 7000

LAUNCH = '''local STS = game:GetService("StudioTestService")
local Http = game:GetService("HttpService")
if _G.PerfQAMulti and _G.PerfQAMulti.finished == nil then return "busy: a launch is still running" end
local entry = { launched = os.time() }
_G.PerfQAMulti = entry
task.spawn(function()
	local ok, result = pcall(function() return STS:ExecuteMultiplayerTestAsync(2, {}) end)
	entry.ok = ok
	if typeof(result) == "string" then
		entry.result = result
	else
		local encoded, text = pcall(function() return Http:JSONEncode(result) end)
		entry.result = if encoded then text else tostring(result)
	end
	entry.finished = os.time()
	if not ok then warn("[PerfQA] multiplayer launch failed: " .. entry.result) end
end)
return "launched " .. os.date("%H:%M:%S")'''

STATUS = '''local m = _G.PerfQAMulti
if m == nil then return "none" end
if m.finished == nil then return string.format("running %d s", os.time() - m.launched) end
return string.format("finished ok=%s len=%d after %d s", tostring(m.ok), #(m.result or ""), m.finished - m.launched)'''

PIECE = 'local m = _G.PerfQAMulti\nreturn "<<" .. string.sub(m.result, %d, %d) .. ">>"'


def studio(client: studio_mcp.Client, want: str) -> str:
    ok, text = client.call('list_roblox_studios', {})
    if not ok:
        raise SystemExit(f'list_roblox_studios failed: {text}')
    studios = json.loads(text)['studios']
    match = [s for s in studios if s['id'].startswith(want) or want in (s.get('name') or '')]
    if not match:
        raise SystemExit(f'No Studio matches {want!r}: {[s["id"] for s in studios]}')
    return match[0]['id']


def edit(client: studio_mcp.Client, sid: str, code: str) -> str:
    ok, text = client.call('execute_luau', {'code': code, 'datamodel_type': 'Edit', 'studio_id': sid})
    if not ok:
        raise SystemExit(f'Edit call failed: {text}')
    return text.strip()


def fetch(client: studio_mcp.Client, sid: str, out: Path) -> int:
    status = edit(client, sid, STATUS)
    if not status.startswith('finished'):
        raise SystemExit(f'not finished: {status}')
    total = int(status.split('len=')[1].split()[0])
    parts = []
    for first in range(1, total + 1, CHUNK):
        text = edit(client, sid, PIECE % (first, first + CHUNK - 1))
        parts.append(text[text.index('<<') + 2:text.rindex('>>')])
    data = ''.join(parts)
    if len(data) != total:
        raise SystemExit(f'read {len(data)} of {total} characters')
    out.write_text(data, encoding='utf-8')
    return total


def main() -> int:
    if len(sys.argv) < 2 or sys.argv[1] not in ('launch', 'status', 'wait', 'fetch'):
        raise SystemExit(__doc__)
    verb = sys.argv[1]
    rest = sys.argv[2:]
    out = None
    if verb == 'fetch':
        if not rest:
            raise SystemExit(__doc__)
        out, rest = Path(rest[0]), rest[1:]
    want = rest[0] if rest else ''
    client = studio_mcp.Client()
    try:
        sid = studio(client, want)
        if verb == 'launch':
            print(edit(client, sid, LAUNCH))
        elif verb == 'status':
            print(edit(client, sid, STATUS))
        elif verb == 'wait':
            minutes = float(rest[1]) if len(rest) > 1 else 45
            deadline = time.time() + minutes * 60
            while True:
                status = edit(client, sid, STATUS)
                print(time.strftime('%H:%M:%S'), status, flush=True)
                if status.startswith('finished') or status == 'none':
                    return 0 if status.startswith('finished ok=true') else 1
                if time.time() > deadline:
                    return 3
                time.sleep(20)
        else:
            assert out is not None
            print(f'{fetch(client, sid, out)} characters -> {out}')
    finally:
        client.close()
    return 0


if __name__ == '__main__':
    raise SystemExit(main())

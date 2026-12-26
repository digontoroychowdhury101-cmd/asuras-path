#!/usr/bin/env python3
"""Insert one unmapped QA script into a running Studio Play session (local QA only).

    python3 tools/qa/qa_inject.py tools/qa/TwinsProbe.server.luau STUDIO_ID [--development]

A `.server.luau` file goes into ServerScriptService as a Script, a `.client.luau` file into the
player's PlayerScripts as a LocalScript. It goes into the Studio with that id alone (list_roblox_studios);
the saved Development place needs --development. Nothing is saved or published; Stop removes it. Re-run
after every Play. Evidence type of anything the script does: seeded Studio diagnostic.
"""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import studio_mcp  # noqa: E402
from human_playtest import INSERT, call, chosen  # noqa: E402


def main() -> int:
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    path = Path(sys.argv[1])
    client = studio_mcp.Client()
    sid = chosen(client, sys.argv[2:])
    name = 'QA_' + path.name.split('.')[0]
    source = path.read_text()
    if path.name.endswith('.server.luau'):
        print(call(client, sid, 'Server', INSERT % ('game:GetService("ServerScriptService")', name, 'Script', name, source, name)))
    else:
        holder = 'game:GetService("Players").LocalPlayer:WaitForChild("PlayerScripts")'
        print(call(client, sid, 'Client', INSERT % (holder, name, 'LocalScript', name, source, name)))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())

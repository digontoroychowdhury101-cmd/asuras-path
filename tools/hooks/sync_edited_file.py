#!/usr/bin/env python3
"""PostToolUse hook: sync only the edited in-repo file to the Obsidian vault. Always exits 0."""
import json
import os
import subprocess
import sys

ROOT = os.path.realpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))


def main():
    try:
        data = json.loads(sys.stdin.read())
        p = (data.get("tool_input") or {}).get("file_path") or (data.get("tool_response") or {}).get("filePath")
        if not p:
            return
        if not os.path.isabs(p):
            p = os.path.join(data.get("cwd") or os.getcwd(), p)
        p = os.path.realpath(p)
        if os.path.commonpath([os.path.normcase(p), os.path.normcase(ROOT)]) != os.path.normcase(ROOT):
            return
        # ASURA_SYNC_CMD is read by tools/hooks/test_hooks.py only
        cmd = os.environ.get("ASURA_SYNC_CMD") or os.path.join(ROOT, "tools", "obsidian_sync.py")
        subprocess.run([sys.executable, cmd, "--path", p, "--quiet"], cwd=ROOT, timeout=25,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except Exception:
        pass


main()
sys.exit(0)

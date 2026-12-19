#!/usr/bin/env python3
"""PreToolUse hook: refuse Write/Edit/MultiEdit on the two protected baseline places. Fails open."""
import json
import os
import sys

ROOT = os.path.realpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
PROTECTED = {os.path.normcase(os.path.join(ROOT, "places", "AsurasPath.rbxlx")),
             os.path.normcase(os.path.join(ROOT, "outputs", "AsurasPath.rbxlx"))}
REASON = ("places/AsurasPath.rbxlx and outputs/AsurasPath.rbxlx are protected baselines; "
          "build test places under work/ instead.")


def main():
    try:
        data = json.loads(sys.stdin.read())
        p = data["tool_input"]["file_path"].replace("\\", "/")
        if not os.path.isabs(p) and not (len(p) > 1 and p[1] == ":"):
            p = os.path.join(data.get("cwd") or os.getcwd(), p)
        if os.path.normcase(os.path.realpath(p)) in PROTECTED:
            print(json.dumps({"hookSpecificOutput": {"hookEventName": "PreToolUse",
                  "permissionDecision": "deny", "permissionDecisionReason": REASON}}))
    except Exception:
        pass


main()
sys.exit(0)

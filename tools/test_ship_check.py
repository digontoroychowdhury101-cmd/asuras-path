#!/usr/bin/env python3
"""ship_check against planted gaps: each of the five checks must catch its own, and stay quiet on the sound one beside it."""
import json
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import ship_check as S

table = {
    "audio": {"Played": "rbxassetid://1", "Forgotten": "rbxassetid://2", "Empty": "blank", "Voice_Abbot_1": "rbxassetid://3",
              "Block_Jian": "rbxassetid://4", "Swing_Jian_Heavy": "rbxassetid://5", "Block_NoSuchBlade": "rbxassetid://6"},
    "action": {"Block": "", "Swing": ""}, "actor": {"Jian": ""},
    "boss": {"Open": "open", "Walled": "shut"},
    "weapon": {"Dao": "cache", "Lost": "nowhere", "Shelved": "unreleased"},
}
src = {
    "src/client/A.luau": 'Audio.play("Played")\nAudio.play("Wanted")\nlocal k = "Voice_" .. npc\nlocal s = "Block_" .. id',
    "src/shared/Rules.luau": "local Rules = {}\nRules.Enabled = false\nRules.OtherEnabled = true",
}
assert set(S.sound_gaps(table, src)) == {"sound Forgotten: uploaded, but nothing plays it", "sound Empty: listed with no id",
                                         "sound Block_NoSuchBlade: uploaded, but nothing plays it", "sound Wanted: asked for by A.luau, no id"}
assert set(S.reach_gaps(table, src)) == {"reach boss Walled: no gate leads to it", "reach weapon Lost: no chest or remembrance gives it",
                                         "reach weapon Shelved: built, never released", "reach feature Rules.Enabled: switched off"}

with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    (root / "tools").mkdir()
    (root / "tools/verify_all.sh").write_text("python3 tools/test_run.py\nluau tools/test_named.luau\n")
    for name, text in {"test_run.py": "", "test_lost.py": "", "test_named.luau": "", "test_lune.luau": 'require("@lune/fs")', "test_dead.luau": ""}.items():
        (root / "tools" / name).write_text(text)
    clips = root / S.CLIPS / "boss"
    clips.mkdir(parents=True)
    body = '<Item class="Keyframe" referent="RBX0A">'
    for name in ("Same", "Changed", "New", "FewerFrames"):
        (clips / f"{name}.rbxmx").write_text(body)
    (clips / "published.json").write_text(json.dumps({
        "Same": {"id": "rbxassetid://1", "sha256": S.content_hash(body.replace("RBX0A", "RBXFF"))},
        "Changed": {"id": "rbxassetid://2", "sha256": "0"}, "FewerFrames": {"id": "rbxassetid://3", "keyframes": 9}}))
    real, S.ROOT, S.git = (S.ROOT, S.git), root, lambda *a: ""
    try:
        assert set(S.test_gaps()) == {"test test_lost.py: not in the full run", "test test_dead.luau: nothing runs it"}
        assert set(S.clip_gaps()) == {"clip Changed: the file is not what was uploaded", "clip New: no live id",
                                      "clip FewerFrames: the file is not what was uploaded"}
        # a hashless clip whose file moved on after its id was written down
        S.git = lambda *a: ("@200\nassets/animations/boss/Dated.rbxmx\n" if "--name-only" in a else '@100\n+ "id": "rbxassetid://7"\n')
        (clips / "Dated.rbxmx").write_text(body)
        (clips / "published.json").write_text(json.dumps({"Dated": {"id": "rbxassetid://7", "keyframes": 1}}))
        assert "clip Dated: the file changed after its live id was recorded" in set(S.clip_gaps())
        # a checker on a branch is told once; one that is here already and a script that checks nothing are not
        S.git = lambda *a: "tools/here_check.py\n" if a[0] == "ls-files" else "@refs/heads/x/one\ntools/qa/grip_gate.py\ntools/here_check.py\ntools/draw.py\ntools/gatepost.py\n@refs/heads/x/two\ntools/qa/grip_gate.py\n"
        assert list(S.branch_gaps()) == ["branch tools/qa/grip_gate.py: only on x/one"]
    finally:
        S.ROOT, S.git = real
print("test_ship_check: 6 passed, 0 failed")

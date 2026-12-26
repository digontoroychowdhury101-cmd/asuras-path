#!/usr/bin/env python3
"""Finished work that never reached the game. Five checks, read from files only (no Studio, a few seconds):

  clip     a clip file with no live id, or changed after its live id was recorded
  sound    a sound key the code asks for without an id, or an id nothing plays
  reach    a boss, weapon or feature a player cannot get to (no gate, no source, or a switch left off)
  test     a test file the full run never starts
  branch   a checking script that lies on a branch only, so the other chats make its fault again (a list to read, never red)

    python3 tools/ship_check.py            # every gap; exit 1 if any is not in ship_check_known.json
    python3 tools/ship_check.py --accept   # record today's gaps as known (each stays listed until it is closed)
"""
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
KNOWN = ROOT / "tools" / "ship_check_known.json"
CLIPS = "assets/animations"


def git(*args):
    return subprocess.run(["git", "-C", str(ROOT), *args], capture_output=True, text=True, encoding="utf-8", check=True).stdout


def read(path):
    return path.read_text(encoding="utf-8")


def records(path):
    data = json.loads(read(path))
    data = data["clips"] if isinstance(data.get("clips"), dict) else data
    return {n: r for n, r in data.items() if isinstance(r, dict) and (r.get("id") or r.get("asset_id"))}


def content_hash(text):  # as tools/animation/general_zhao/export.py: referents name instances, not motion
    return hashlib.sha256(re.sub(r' referent="RBX[0-9A-F]+"', "", text).encode()).hexdigest()


def clip_gaps():
    changed, when = {}, 0  # clip file -> time of its last commit
    for line in git("log", "--format=@%ct", "--name-only", "--", CLIPS).splitlines():
        if line.startswith("@"):
            when = int(line[1:])
        elif line.endswith(".rbxmx"):
            changed.setdefault(line, when)
    recorded, when = {}, 0  # asset id -> time of the first commit that has it in a ledger
    for line in git("log", "--reverse", "--format=@%ct", "-p", "-U0", "--", CLIPS + "/**/published.json").splitlines():
        if line.startswith("@") and line[1:].isdigit():
            when = int(line[1:])
        elif line.startswith("+"):
            for asset in re.findall(r"rbxassetid://(\d+)", line):
                recorded.setdefault(asset, when)
    for ledger in sorted((ROOT / CLIPS).glob("**/published.json")):
        live = records(ledger)
        for f in sorted(ledger.parent.glob("*.rbxmx")):
            rel, r = f.relative_to(ROOT).as_posix(), live.get(f.stem)
            if not r:
                yield f"clip {f.stem}: no live id"
                continue
            text = read(f)
            if r.get("sha256"):
                if content_hash(text) != r["sha256"]:
                    yield f"clip {f.stem}: the file is not what was uploaded"
            elif r.get("keyframes") and text.count('class="Keyframe"') != r["keyframes"]:
                yield f"clip {f.stem}: the file is not what was uploaded"
            elif changed.get(rel, 0) > recorded.get(re.sub(r"\D", "", r.get("id") or r["asset_id"]), 1 << 60):
                yield f"clip {f.stem}: the file changed after its live id was recorded"


def facts():
    luau = shutil.which("luau") or next((p for p in (ROOT / "work/bin/luau").glob("luau*") if p.stem == "luau"), None)
    if not luau:  # a worktree has no work/bin: use the main checkout's
        main = Path(git("rev-parse", "--path-format=absolute", "--git-common-dir").strip()).parent
        luau = main / "work" / "bin" / "luau" / ("luau.exe" if os.name == "nt" else "luau")
    out = subprocess.run([str(luau), "tools/ship_facts.luau"], cwd=ROOT, capture_output=True, text=True, encoding="utf-8")
    if out.returncode:
        raise SystemExit("ship_facts.luau failed: " + out.stderr + out.stdout[-400:])
    table = defaultdict(dict)
    for line in out.stdout.splitlines():
        kind, key, value = line.split("\t")
        table[kind][key] = value
    return table


def sources():
    # comments stripped, so a key named only in a note does not count as played
    return {p.relative_to(ROOT).as_posix(): re.sub(r"--\[(=*)\[.*?\]\1\]|--[^\n]*", "", read(p), flags=re.S) for p in sorted((ROOT / "src").rglob("*.luau"))}


def sound_gaps(table, src):
    audio = table["audio"]
    code = {p: s for p, s in src.items() if not p.endswith("/PresentationAssets.luau")}
    text = "\n".join(code.values())
    words = set(re.findall(r"""["']([A-Za-z]\w*)["']""", text)) | set(re.findall(r"\b([A-Za-z]\w*)\s*=", text))
    starts = {s for s in re.findall(r'"([A-Za-z]\w*_)"\s*\.\.', text)} - {a + "_" for a in table["action"]}   # "Voice_" .. npc, "Opening_" .. beat
    combat = re.compile(rf"({'|'.join(table['action'])})_({'|'.join(sorted(table['actor'], key=len, reverse=True))})(_[A-Z]\w*)?")
    words |= set(re.findall(r"\bAudio\.([A-Z]\w*)", text))
    if "Sfx.spell(" in code.get("src/client/Controllers/SkillShowcase.luau", ""):  # it plays <spell>Cast and <spell>Impact
        own = re.search(r"local OWN = table\.freeze\(\{(.*?)\}\)", code["src/client/Controllers/SkillAudio.luau"], re.S)
        words |= {spell + end for spell in re.findall(r"(\w+) = true", own[1]) for end in ("Cast", "Impact")}
    for key, value in sorted(audio.items()):
        if value == "blank":
            yield f"sound {key}: listed with no id"
        elif key not in words and not key.startswith(tuple(starts)) and not combat.fullmatch(key):
            yield f"sound {key}: uploaded, but nothing plays it"
    variants = set(re.findall(r"^\t(\w+) = \{ \"", code.get("src/shared/WyrmSounds.luau", ""), re.M))
    stand_ins = {"Clash", "Flesh", "Blunt", "Stone"}  # SpatialAudio's fallbacks
    asked = defaultdict(set)
    for path, s in code.items():
        for key in re.findall(r"""(?:Audio\.(?:play|id)\(|\b(?:cue|bed)\(|\bKey\s*=\s*)["'](\w+)["'](?!\s*\.\.)""", s):
            asked[key].add(path)
        if "Audio" in s or "Sounds" in path or "Cues" in path:
            for prefix in ("Skarn_", "Drust_", "Hester_", "Cairn_", "Swing_", "Hit_", "Deflect_", "Deathblow_"):
                for key in re.findall(rf'"({prefix}\w+)"', s):
                    asked[key].add(path)
    for key, paths in sorted(asked.items()):
        if key not in audio and key not in variants | stand_ins and any("Audio" in code[p] or "Cues" in p or "Sounds" in p for p in paths):
            yield f"sound {key}: asked for by {Path(sorted(paths)[0]).name}, no id"


def reach_gaps(table, src):
    for boss, state in sorted(table["boss"].items()):
        if state != "open":
            yield f"reach boss {boss}: no gate leads to it"
    for weapon, state in sorted(table["weapon"].items()):
        if state == "nowhere":
            yield f"reach weapon {weapon}: no chest or remembrance gives it"
        elif state == "unreleased":
            yield f"reach weapon {weapon}: built, never released"
    for path, s in src.items():
        if path.startswith("src/shared/"):
            for name in re.findall(r"^\t?(?:\w+\.)?(\w*Enabled)\s*=\s*false\b", s, re.M) + re.findall(r"^local \w+\s*=\s*\{\s*(\w*Enabled)\s*=\s*false", s, re.M):
                yield f"reach feature {Path(path).stem}.{name}: switched off"


def test_gaps():
    run = read(ROOT / "tools/verify_all.sh")
    called = run + "".join(read(p) for p in (ROOT / "tools").glob("test_*.py"))
    for p in sorted((ROOT / "tools").glob("test_*.luau")):
        if "@lune/" not in read(p) and p.stem not in called:
            yield f"test {p.name}: nothing runs it"
    for p in sorted((ROOT / "tools").glob("test_*.py")):
        if p.name not in run and p.name != "test_job_queue.py":  # starts runners and kills them: run by hand
            yield f"test {p.name}: not in the full run"


CHECKER = re.compile(r"(^|[_/])(check|gate|audit|measure|weight|strip|striker|limits|probe)s?\.(py|luau)$")


def branch_gaps():
    """One line for each script, with one branch that has it. A checkout without other branches (Colab) has none."""
    here, branch, found = set(git("ls-files", "tools").splitlines()), "", {}
    for line in git("log", "--branches", "--source", "--not", "HEAD", "--since=21.days", "--diff-filter=A", "--format=@%S", "--name-only", "--", "tools").splitlines():
        if line.startswith("@"):
            branch = line[1:].removeprefix("refs/heads/")
        elif CHECKER.search(line) and line not in here:
            found.setdefault(line, branch)
    for path, branch in sorted(found.items()):
        yield f"branch {path}: only on {branch}"


def main():
    table, src = facts(), sources()
    gaps = [*clip_gaps(), *sound_gaps(table, src), *reach_gaps(table, src), *test_gaps()]
    if "--accept" in sys.argv:
        KNOWN.write_text(json.dumps(sorted(gaps), indent=1) + "\n", encoding="utf-8", newline="\n")
    known = set(json.loads(read(KNOWN))) if KNOWN.exists() else set()
    new = [g for g in gaps if g not in known]
    for g in gaps:
        print(("NEW   " if g in new else "known ") + g)
    for g in sorted(known - set(gaps)):
        print("CLOSED " + g)
    count = defaultdict(int)
    for g in gaps:
        count[g.split()[0]] += 1
    lonely = list(branch_gaps())  # not in the known list: branches differ from one checkout to the next
    for g in lonely:
        print("READ  " + g)
    print("ship check: " + ", ".join(f"{count[k]} {k}" for k in ("clip", "sound", "reach", "test")) + f"; {len(new)} new; {len(lonely)} checkers on branches only")
    return 1 if new else 0


if __name__ == "__main__":
    sys.exit(main())

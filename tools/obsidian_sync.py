#!/usr/bin/env python3
"""Keeps the Obsidian vault as the project's memory: copies the notes worth remembering into it, and nothing else.

What goes in and where is the table RULES. Code, data dumps, old dated reports and the chats' work folders stay out: they are
in the project folder anyway, and until 26 Dec 2026 they buried 1,100 useful notes under 176,000 copies. The start page is
written by hand: outputs/orchestration/VAULT_HOME.md. Notes that this tool did not copy are never touched.

    python tools/obsidian_sync.py                 # everything
    python tools/obsidian_sync.py --path <file>   # one file (a file that does not belong in the vault is skipped)
    python tools/obsidian_sync.py --delete <file> # take a deleted file's copy out
    python tools/obsidian_sync.py --watch         # keep copying
"""
import argparse
import json
import os
import re
import shutil
import sys
import time
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
MEMORY = Path(os.environ.get("ASURA_MEMORY") or Path.home() / ".claude/projects/C--Users-disha-AsurasPath/memory")
MANIFEST = ".obsidian-sync-manifest.json"
MEDIA = (".png", ".jpg", ".jpeg", ".mp4")
O = "outputs/orchestration/"
# the start of a path in the project -> its folder in the vault; the first that fits wins
RULES = (
    (O + "VAULT_HOME.md", "00 - Home.md"),
    (O + "LESSONS.md", "01 - Lessons/LESSONS.md"),
    (O + "SPEED.md", "01 - Lessons/SPEED.md"),
    (O + "FIRST_TRY.md", "01 - Lessons/FIRST_TRY.md"),
    (O + "RATING.md", "01 - Lessons/RATING.md"),
    (O + "evidence/recipes/", "01 - Lessons/Recipes/"),
    ("memory/", "02 - Memory/"),
    (O + "evidence/", "04 - Proofs and ratings/"),
    (O, "03 - Work now/"),
    ("docs/", "05 - Canon and guides/"),
    (".claude/skills/", "06 - Craft skills/"),
    ("work/vfx_skill/new/", "06 - Craft skills/effects (being rebuilt)/"),    # out again when it moves into .claude/skills
    ("work/vfx_skill/CLIPS.md", "06 - Craft skills/effects (being rebuilt)/study/CLIPS.md"),
    ("work/vfx_skill/WATCHED.md", "06 - Craft skills/effects (being rebuilt)/study/WATCHED.md"),
    ("work/vfx_skill/cards/CARDS.md", "06 - Craft skills/effects (being rebuilt)/study/CARDS.md"),
    ("work/vfx_skill/claude/", "06 - Craft skills/effects (being rebuilt)/study/Claude/"),
    ("work/vfx_skill/astra/WATCHED.md", "06 - Craft skills/effects (being rebuilt)/study/Astra/WATCHED.md"),
    ("work/vfx_skill/astra/DIAGNOSIS.md", "06 - Craft skills/effects (being rebuilt)/study/Astra/DIAGNOSIS.md"),
    ("work/vfx_skill/astra/HOW_I_WATCH.md", "06 - Craft skills/effects (being rebuilt)/study/Astra/HOW_I_WATCH.md"),
    ("work/vfx_skill/astra/ECLIPSE_COMPARED.md", "06 - Craft skills/effects (being rebuilt)/study/Astra/ECLIPSE_COMPARED.md"),
    ("work/vfx_skill/astra/REA.md", "06 - Craft skills/effects (being rebuilt)/study/Astra/REA.md"),
    ("work/ascetic/VERITY_RIG_NOTES.md", "07 - Designs and creator words/verity/VERITY_RIG_NOTES.md"),
    ("work/ascetic/hyper3d/RUNS.md", "07 - Designs and creator words/verity/HYPER3D_RUNS.md"),
    ("outputs/concepts/", "07 - Designs and creator words/"),
    ("work/CREATOR_INTERVIEW_2026-12-14.md", "07 - Designs and creator words/CREATOR_INTERVIEW_2026-12-14.md"),
    ("outputs/research/", "08 - Research/"),
    ("outputs/vesperhold/THIRD_PARTY.md", "09 - Project/THIRD_PARTY.md"),
    ("assets/CREDITS.md", "09 - Project/CREDITS.md"),
    ("assets/ASSET_IDS.md", "09 - Project/ASSET_IDS.md"),
) + tuple((n, "09 - Project/" + n) for n in ("PROJECT_STATE.md", "README.md", "AGENTS.md", "CLAUDE.md", "GLOSSARY.md"))
CLIPS = ("outputs/concepts/vfx_reference/", "outputs/concepts/combat_reference/", "outputs/concepts/hester/eclipse_attack/",  # the creator's example clips
         "work/vfx_skill/new/cards/", "work/vfx_skill/new/looks/")    # and the stills taken from them
OLD = re.compile(re.escape(O) + r"[^/]*(_20\d\d-\d\d|ARCHIVE)[^/]*$")    # dated reports of earlier weeks


def place(key: str) -> str | None:
    """The note's place in the vault, or None when it does not belong there."""
    if OLD.match(key) or not (key.lower().endswith(".md") or (key.startswith(CLIPS) and key.lower().endswith(MEDIA))):
        return None
    for start, folder in RULES:
        if key == start or (start.endswith("/") and key.startswith(start)):
            return folder + key[len(start):]
    return None


def source(key: str) -> Path:
    return MEMORY / key[len("memory/"):] if key.startswith("memory/") else REPO / key


def key_of(raw: str) -> str | None:
    p = Path(os.path.normpath(raw if os.path.isabs(raw) else REPO / raw))
    for root, start in ((MEMORY, "memory/"), (REPO, "")):
        try:
            return start + p.relative_to(root).as_posix()
        except ValueError:
            pass
    return None


def load(vault: Path) -> dict:
    try:
        return json.loads((vault / MANIFEST).read_text(encoding="utf-8"))["files"]
    except (OSError, ValueError, KeyError):
        return {}


def store(vault: Path, files: dict) -> None:
    tmp = vault / f"{MANIFEST}.{os.getpid()}.tmp"
    tmp.write_text(json.dumps({"files": files}, indent=0, sort_keys=True), encoding="utf-8")
    os.replace(tmp, vault / MANIFEST)


class Turn:
    """One run at a time: every edit in every chat starts one."""
    def __init__(self, vault: Path):
        self.path = vault / ".obsidian-sync.lock"

    def __enter__(self):
        end = time.time() + 15
        while True:
            try:
                os.close(os.open(self.path, os.O_CREAT | os.O_EXCL))
                return
            except OSError:
                if time.time() > end:    # its owner was killed
                    self.path.unlink(missing_ok=True)
                    end = time.time() + 15
                time.sleep(0.05)

    def __exit__(self, *_):
        self.path.unlink(missing_ok=True)


def copy(vault: Path, files: dict, key: str) -> int:
    st = source(key).stat()
    now = [st.st_mtime_ns, st.st_size, place(key)]
    if files.get(key) == now and (vault / now[2]).is_file():
        return 0
    to, had = vault / now[2], files.get(key, [0, 0, None])[2]
    to.parent.mkdir(parents=True, exist_ok=True)
    if had != now[2]:
        if to.is_file() and to.read_bytes() != source(key).read_bytes():    # somebody's own note stands there
            os.replace(to, to.with_stem(f"{to.stem} (own note, {time.strftime('%Y-%m-%d %H.%M.%S')})"))
        if had:    # the rule for its folder changed
            (vault / had).unlink(missing_ok=True)
    shutil.copy2(source(key), to)
    files[key] = now
    return 1


def drop(vault: Path, files: dict, key: str) -> int:
    old = files.pop(key, None)
    if old:
        (vault / old[2]).unlink(missing_ok=True)
    return bool(old)


def wanted():
    for start, _ in RULES:
        if start == "memory/":
            yield from ("memory/" + f.name for f in MEMORY.glob("*.md"))
        elif start.endswith("/"):
            for here, _, names in os.walk(REPO / start):
                yield from filter(place, ((Path(here) / n).relative_to(REPO).as_posix() for n in names))
        elif (REPO / start).is_file():
            yield start


def sync(vault: Path) -> tuple[int, int, int]:
    vault.mkdir(parents=True, exist_ok=True)
    with Turn(vault):
        files, keys = load(vault), set(wanted())
        new = sum(copy(vault, files, k) for k in sorted(keys))
        gone = sum(drop(vault, files, k) for k in set(files) - keys)
        if new or gone:
            store(vault, files)
        return len(files), new, gone


def one(vault: Path, raw: str, delete: bool) -> str:
    key = key_of(raw)
    if not key or not place(key):
        return f"not a note for the vault: {raw}"
    with Turn(vault):
        files = load(vault)
        gone = delete or not source(key).is_file()
        if (drop if gone else copy)(vault, files, key):
            store(vault, files)
    return f"{'taken out' if gone else 'in the vault'}: {place(key)}"


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--vault", type=Path, default=REPO / "AsurasPath")
    ap.add_argument("--path")
    ap.add_argument("--delete")
    ap.add_argument("--watch", action="store_true")
    ap.add_argument("--interval", type=float, default=30)
    ap.add_argument("--quiet", action="store_true")
    o = ap.parse_args()
    if o.path or o.delete:
        text = one(o.vault, o.path or o.delete, bool(o.delete))
    else:
        text = "%d notes, %d copied, %d taken out" % sync(o.vault)
    if not o.quiet:
        print("[obsidian-sync]", text)
    while o.watch:
        time.sleep(o.interval)
        sync(o.vault)
    return 0


if __name__ == "__main__":
    sys.exit(main())

"""Pre-cutover world for the archived campaign-builder suites (ticket 08).

Overworld is frozen and Luau require cannot be intercepted, so the suites that exercise the old corridor
(MonasteryService, CampaignWorld, the five layouts) run from a copy of src/ with Overworld.Active = false.
Generated tests go in <copy>/work/ so their "../src" and "../tools" requires resolve inside the copy.
"""
import os
import shutil
from pathlib import Path

# Other agents create and delete scratch files in tools/ while suites run: a file or folder gone by the time copytree reaches it
# is skipped (one still there is copied again, so a real failure still raises), and _lune_*.generated.luau outputs are never copied.


def _copy_file(src, dst):
    try:
        shutil.copy2(src, dst)
    except FileNotFoundError:
        if os.path.lexists(src):
            shutil.copy2(src, dst)


def _copy_tree(src, dst, ignore=None):
    try:
        shutil.copytree(src, dst, ignore=ignore, copy_function=_copy_file)
    except shutil.Error as error:
        if any(os.path.lexists(name) for name, _, _ in error.args[0]):
            raise


def build(root: Path) -> Path:
    copy = root / "work" / "legacy"
    if copy.exists():
        shutil.rmtree(copy)
    _copy_tree(root / "src", copy / "src")
    _copy_tree(root / "tools", copy / "tools", ignore=shutil.ignore_patterns("*.py", "__pycache__", "_lune_*.generated.luau"))
    (copy / "work").mkdir()
    overworld = copy / "src" / "shared" / "Overworld.luau"
    text = overworld.read_text()
    assert "Overworld.Active = true" in text, "Overworld.Active line missing"
    overworld.write_text(text.replace("Overworld.Active = true", "Overworld.Active = false", 1))
    return copy

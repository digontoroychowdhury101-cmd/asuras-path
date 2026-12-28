"""tools/obsidian_sync.py on a throwaway project and vault. Run: python tools/test_obsidian_sync.py"""
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

D = Path(tempfile.mkdtemp(prefix="asura_vault_"))
R, V = D / "repo", D / "repo" / "AsurasPath"
ENV = {**os.environ, "ASURA_MEMORY": str(D / "mem"), "PYTHONUTF8": "1"}


def put(path, text="x"):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def run(*args):
    return subprocess.run([sys.executable, str(R / "tools/obsidian_sync.py"), *args], env=ENV, capture_output=True, text=True, check=True).stdout


def notes():
    return {p.relative_to(V).as_posix() for p in V.rglob("*") if p.is_file() and not p.name.startswith(".")}


put(R / "tools/obsidian_sync.py")
shutil.copy2(Path(__file__).with_name("obsidian_sync.py"), R / "tools/obsidian_sync.py")
for f in ("outputs/orchestration/VAULT_HOME.md", "outputs/orchestration/LESSONS.md", "outputs/orchestration/evidence/ratings/a.md", "docs/canon/b.md", "CLAUDE.md",
          "outputs/concepts/vfx_reference/c.mp4", "outputs/orchestration/evidence/recipes/parry.md",
          "work/vfx_skill/new/KINDS.md", "work/vfx_skill/new/cards/h.jpg"):
    put(R / f)
for f in ("src/x.luau", "tools/y.py", ".claude/worktrees/w/CLAUDE.md", ".claude/worktrees/w/docs/z.md", "outputs/orchestration/RESUME_HERE_2026-12-24.md", "outputs/concepts/d.json",
          "outputs/other/e.md", "work/f.md", "work/vfx_skill/astra/i.md", "work/vfx_skill/new/pictures/j.png", "outputs/concepts/voss/g.mp4"):
    put(R / f)
put(D / "mem/one.md")
put(V / "03 - Work now/mine.md", "the creator's own note")
good = {"00 - Home.md", "01 - Lessons/LESSONS.md", "01 - Lessons/Recipes/parry.md", "04 - Proofs and ratings/ratings/a.md", "05 - Canon and guides/canon/b.md", "09 - Project/CLAUDE.md",
        "07 - Designs and creator words/vfx_reference/c.mp4", "02 - Memory/one.md", "03 - Work now/mine.md",
        "06 - Craft skills/effects (being rebuilt)/KINDS.md", "06 - Craft skills/effects (being rebuilt)/cards/h.jpg"}
run()
assert notes() == good, notes() ^ good
assert "0 copied, 0 taken out" in run(), "a second run copies nothing"
put(R / "docs/canon/b.md", "newer")
run("--path", str(R / "docs/canon/b.md"))
assert (V / "05 - Canon and guides/canon/b.md").read_text() == "newer"
assert "not a note" in run("--path", "src/x.luau") and notes() == good
(R / "docs/canon/b.md").unlink()
run()
assert notes() == good - {"05 - Canon and guides/canon/b.md"} and (V / "03 - Work now/mine.md").read_text() == "the creator's own note"
put(V / "05 - Canon and guides/own.md", "written by hand")
put(R / "docs/own.md", "from the project")
run("--path", "docs/own.md")
kept = [p for p in (V / "05 - Canon and guides").glob("own*.md") if p.read_text(encoding="utf-8") == "written by hand"]
assert len(kept) == 1 and (V / "05 - Canon and guides/own.md").read_text() == "from the project", "a note written by hand is set aside, never written over"
tool = R / "tools/obsidian_sync.py"
tool.write_text(tool.read_text(encoding="utf-8").replace("05 - Canon and guides/", "05 - Elsewhere/"), encoding="utf-8")
run()
assert (V / "05 - Elsewhere/own.md").is_file() and not (V / "05 - Canon and guides/own.md").exists() and kept[0].is_file(), "a changed rule leaves no second copy"
many = [subprocess.Popen([sys.executable, str(R / "tools/obsidian_sync.py"), "--quiet", "--path", f], env=ENV) for f in ("CLAUDE.md", "outputs/orchestration/LESSONS.md", str(D / "mem/one.md")) * 3]
assert [p.wait(60) for p in many] == [0] * 9
assert "0 copied, 0 taken out" in run(), "runs at the same time do not lose each other's entries"
shutil.rmtree(D)
print("obsidian sync: all checks passed")

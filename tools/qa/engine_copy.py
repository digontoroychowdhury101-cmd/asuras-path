"""The test copy for engine_run.py: one commit, plus files that lie only on this PC (Pipeline, 26 Dec 2026). Never the game's own place, nothing uploaded.
    PYTHONUTF8=1 python tools/qa/engine_copy.py COMMIT OUT.rbxlx [FILE.rbxmx=Service/Folder/Name ...] [FOLDER=Pictures:PARRY,VOW ...] [LOCAL]
A clip goes to ReplicatedStorage/AsuraLocalClips/<its name>, a boss's body beside the others: ServerStorage/AsuraAssets/AsuraBoss_<name>.
LOCAL, once the walks are in the commit: every file that may not be on GitHub (local_files.py); no copy is made if one is missing or changed.
Pictures that are not uploaded: every .png of the folder whose name begins with one of the words is laid beside Studio's own content, and the copy's
scripts ask for it there. A line that asks "is it there" then has to ask the engine (ContentProvider:PreloadAsync), not the name."""
import io, json, os, re, shutil, subprocess, sys, tarfile, tempfile
from pathlib import Path

import local_files

MAIN = Path("C:/Users/disha/AsurasPath")
ID = 'return type(id) == "string" and string.match(id, "^rbxassetid://%d+$") ~= nil'
LOOSE = 'return type(id) == "string" and (string.match(id, "^%a+://.+$") or string.match(id, "^%x+$")) ~= nil'  # a clip known to one Studio alone has 32 letters and digits


def put(project, place, path):
    """One file into the project's tree; folders on the way that are not there are made."""
    node, *way = [project["tree"], *place.split("/")]
    for name in way[:-1]:
        node = node.setdefault(name, {"$className": "Folder"})
    node[way[-1]] = {"$path": path}


def drawn(text, words, have):
    """The script with the ids of these pictures turned to the files on this PC. A name put together while the game runs keeps its {} or %."""
    def turn(m):
        if not re.search(r"[{%]", m[1]) and m[1] not in have:
            raise SystemExit(f"the scripts ask for {m[1]}, and the folder has no such picture")
        return f"rbxasset://textures/asuras/engine/{m[1]}.png"
    return re.sub(rf"rbxassetid://((?:{'|'.join(words)})_[^\"'`\s]*)", turn, text)


def pictures(tree, folder, words):
    files = {p.stem: p for p in Path(folder).glob("*.png") if p.stem.split("_")[0] in words}
    n = 0
    for p in (tree / "src").rglob("*.luau"):
        old = p.read_bytes().decode("utf-8")
        new = drawn(old, words, files)
        if new != old:
            p.write_bytes(new.encode("utf-8")); n += 1
    lacking = [w for w in words if not any(f.startswith(w + "_") for f in files)]
    if lacking or not n:
        raise SystemExit(f"pictures: none for {lacking}" if lacking else f"pictures: no script asks for {words}")
    studios = [e.parent for e in Path(os.environ["LOCALAPPDATA"], "Roblox/Versions").glob("*/RobloxStudioBeta.exe")]
    for s in studios:
        to = s / "content/textures/asuras/engine"
        to.mkdir(parents=True, exist_ok=True)
        for f in files.values():
            shutil.copy2(f, to)
    print(f"in: {len(files)} pictures ({', '.join(words)}) from {folder}, asked for by {n} scripts, beside {len(studios)} Studio(s)")


def main(commit, out, more):
    if "LOCAL" in more:
        listed = local_files.rows()
        faults = local_files.check(listed)
        if faults:
            raise SystemExit("\n".join(faults))
        more = [*(f"{MAIN / r['path']}={r['place']}" for r in listed if r["place"]), *(m for m in more if m != "LOCAL")]
    with tempfile.TemporaryDirectory(prefix="engine_copy_") as d:
        tree = Path(d)
        packed = subprocess.run(["git", "-C", str(MAIN), "archive", commit, "src", "tools", "assets", "docs", "default.project.json"], capture_output=True, check=True).stdout
        tarfile.open(fileobj=io.BytesIO(packed)).extractall(tree, filter="data")
        plan = tree / "default.project.json"
        project = json.loads(plan.read_text(encoding="utf-8"))
        (tree / "assets/engine_run").mkdir()
        for n, given in enumerate(more):
            file, place = given.rsplit("=", 1)
            if place.startswith("Pictures:"):
                pictures(tree, file, place[9:].split(","))
                continue
            shutil.copy(file, tree / f"assets/engine_run/{n}{Path(file).suffix}")
            put(project, place, f"assets/engine_run/{n}{Path(file).suffix}")
            print("in:", place, "from", file)
        plan.write_text(json.dumps(project, indent=2), encoding="utf-8")
        if any("AsuraLocalClips" in m for m in more):
            rules = tree / "src/shared/BossAnimationRules.luau"
            text = rules.read_text(encoding="utf-8")
            assert text.count(ID) == 1, "BossAnimationRules checks its ids in another way now"
            rules.write_text(text.replace(ID, LOOSE), encoding="utf-8")
        for name in ("rojo", "luau"):
            shutil.copytree(MAIN / "work/bin" / name, tree / "work/bin" / name)
        out.parent.mkdir(parents=True, exist_ok=True)
        subprocess.run([sys.executable, "tools/build.py", "--output", str(out)], cwd=tree, check=True, env={**os.environ, "PYTHONUTF8": "1"})
    print("copy:", out, f"{out.stat().st_size / 2**20:.0f} MB, commit {commit}")


_p = {"tree": {"ReplicatedStorage": {"A": {"B": {}}}}}
put(_p, "ReplicatedStorage/New/C", "x"); put(_p, "ReplicatedStorage/A/D", "y")
assert _p["tree"]["ReplicatedStorage"] == {"A": {"B": {}, "D": {"$path": "y"}}, "New": {"$className": "Folder", "C": {"$path": "x"}}}

_t = 'a = "rbxassetid://PARRY_FAN_R" b = `rbxassetid://VOW_{arc}_{part}` c = "rbxassetid://NIGHT_A" d = "rbxassetid://123"'
assert drawn(_t, ["PARRY", "VOW"], {"PARRY_FAN_R"}) == ('a = "rbxasset://textures/asuras/engine/PARRY_FAN_R.png" b = `rbxasset://textures/asuras/engine/VOW_{arc}_{part}.png` '
                                                       'c = "rbxassetid://NIGHT_A" d = "rbxassetid://123"')
try:
    drawn(_t, ["PARRY"], set()); raise AssertionError("a missing picture was not told")
except SystemExit:
    pass

if __name__ == "__main__":
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    main(sys.argv[1], Path(sys.argv[2]).resolve(), sys.argv[3:])

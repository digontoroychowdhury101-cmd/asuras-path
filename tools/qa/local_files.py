"""Files that must be in the game and may never be on GitHub: moves posed from Mixamo, and their joint tables (Pipeline, 26 Dec 2026).
    PYTHONUTF8=1 python tools/qa/local_files.py check                      every file of the list is on this PC, unchanged
                                                commit COMMIT [BASE]       none of them, by name or content, is in what COMMIT adds to BASE (the main line)
                                                put STUDIO_ID              Edit only: the listed scripts with saved = true into the place, then the check below
                                                place STUDIO_ID            the place holds exactly those scripts
                                                add FILE PLACE WHO FROM [own]   a new row, or the new sha256 of an old one
A save (put, place) is refused only by a fault of a file with saved = true; the rest is told, it is not in the save.
PLACE "": withdrawn; it stays refused and goes into no copy. own: keyed by ourselves, so its joint table (.luau) may be public and only the raw clip may not.
The list is local_only.toml beside this script: names, places and checksums, nothing of the files. "commit" needs none of the files. PLACE is Service/Folder/Name. Exit 1 and one line for each fault.
A clip (.rbxmx) serves test copies alone: players see a move only as an uploaded animation, so the place holds its id and never the file."""
import hashlib, json, re, subprocess, sys, tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MAIN = Path("C:/Users/disha/AsurasPath")
LIST = Path(__file__).with_name("local_only.toml")
TABLES = "ReplicatedStorage/AsurasPath/Shared/BossClipTurns/"
sha = lambda data: hashlib.sha256(data.replace(b"\r\n", b"\n")).hexdigest()


def rows(path=LIST):
    return tomllib.loads(path.read_text(encoding="utf-8")).get("file", [])


def check(listed):
    places = [r["place"] for r in listed if r["place"]]
    bad = [f"{one}: two files for one place; withdraw the older one" for one in sorted({p for p in places if places.count(p) > 1})]
    for r in listed:
        p = MAIN / r["path"]
        if not r["place"]:
            continue  # withdrawn
        if not p.is_file():
            bad.append(f"{r['path']} is not on this PC")
        elif sha(p.read_bytes()) != r["sha256"]:
            bad.append(f"{r['path']} is not the file on the list any more; ask {r['who']}, then add it again")
        if r.get("saved") and not r["path"].endswith(".luau"):
            bad.append(f"{r['path']}: only a script can be saved into the place, a clip needs its uploaded id")
    return bad


def before_save(listed):
    """What stops a save, and what is only told."""
    stops = check([r for r in listed if r.get("saved")])
    return stops, [b for b in check(listed) if b not in stops]


def blob(data):
    return hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest()


def blobs(data):
    """git's ids of a file, with either kind of line end."""
    data = data.replace(b"\r\n", b"\n")
    return {blob(data), blob(data.replace(b"\n", b"\r\n"))}


def added(listed, files, known):
    """files: (path, git's id) of everything a commit brings; known: git's ids of the listed files. By id, so no file has to be opened."""
    names = {Path(r["path"]).name if r.get("own") else Path(r["path"]).stem for r in listed}
    return [f"{path} may not go to GitHub (local_only.toml)" for path, one in files if {Path(path).name, Path(path).stem} & names or one in known]


def commit(listed, new, base):
    git = lambda *a: subprocess.run(["git", "-C", str(ROOT), *a], capture_output=True, check=True).stdout
    # every commit on the way counts: a file that a later one takes out again would still be published
    said = git("log", "-m", "--first-parent", "--diff-filter=AMR", "--no-renames", "--raw", "--no-abbrev", "--format=", f"{base}..{new}").decode()
    said += git("log", "--diff-filter=AMR", "--no-renames", "--raw", "--no-abbrev", "--format=", f"{base}..{new}").decode()
    files = sorted({(m[2], m[1]) for m in re.finditer(r"^:\d+ \d+ [0-9a-f]+ ([0-9a-f]+) \w\t(.+)$", said, re.M)})
    return added(listed, files, {one for r in listed for one in r["git"]})


def wrong(listed, there):
    return [f"{r['place']}: " + ("not in the place" if r["place"] not in there else "another text than the file on the list")
            for r in listed if r.get("saved") and (r["place"] not in there or sha(there[r["place"]].encode("utf-8")) != r["sha256"])]


def studio(sid, code):
    sys.path.insert(0, str(ROOT / "tools"))
    import studio_mcp
    client = studio_mcp.Client()
    try:
        ok, text = client.call("execute_luau", {"studio_id": sid, "datamodel_type": "Edit", "code": code})
        if not ok:
            raise SystemExit("Studio did not answer: " + text[:300])
        return json.loads(text)
    finally:
        client.close()


def place(listed, sid):
    ways = json.dumps(json.dumps([r["place"].split("/") for r in listed if r.get("saved")]))
    return wrong(listed, studio(sid, f"""local H, out = game:GetService("HttpService"), {{}}
for _, way in H:JSONDecode({ways}) do
	local node = game:GetService(way[1]) :: Instance?
	for i = 2, #way do node = node and node:FindFirstChild(way[i]) end
	if node and node:IsA("ModuleScript") then out[table.concat(way, "/")] = node.Source end
end
out["-"] = "-"
return H:JSONEncode(out)"""))


def put(listed, sid):
    sys.path.insert(0, str(ROOT / "tools/qa"))
    from studio_sync import ENSURE, lua_string
    parts = [ENSURE]
    for r in listed:
        if r.get("saved"):
            way = "{" + ", ".join(json.dumps(n) for n in r["place"].split("/")) + "}"
            parts.append(f'ensure({way}, "ModuleScript").Source = {lua_string((MAIN / r["path"]).read_bytes().decode("utf-8").replace(chr(13), ""))}\n')
    studio(sid, "".join(parts) + 'return "1"')
    return place(listed, sid)


def add(path, where, who, source, *own):
    p = Path(path).resolve()
    inside = p.relative_to(MAIN).as_posix()
    if subprocess.run(["git", "-C", str(MAIN), "check-ignore", "-q", inside]).returncode:
        raise SystemExit(f"{inside} is not in a folder that git ignores")
    kept = {r["path"]: r for r in (rows() if LIST.exists() else [])}
    ids = sorted({*kept.get(inside, {}).get("git", []), *blobs(p.read_bytes())})  # an older text of it stays refused
    kept[inside] = {"saved": False, **kept.get(inside, {}), "git": ids, "path": inside, "place": where, "sha256": sha(p.read_bytes()), "who": who, "from": source, **({"own": True} if own else {})}
    text = "# Never on GitHub, and needed in the game. Written by tools/qa/local_files.py add. saved = true: the script belongs in the saved place.\n"
    for _, r in sorted(kept.items()):
        text += "\n[[file]]\n" + "".join(f"{k} = {json.dumps(r[k], ensure_ascii=False)}\n" for k in ("path", "place", "sha256", "git", "who", "from", "saved", "own") if k in r)
    LIST.write_text(text, encoding="utf-8", newline="\n")
    return []


def selftest():
    one = {"path": "work/x/Walk.luau", "place": TABLES + "Walk", "sha256": sha(b"a\nb"), "who": "x", "saved": True}
    assert blob(b"hello\n") == "ce013625030ba8dba906f756967f9e9ca394464a", "git counts another way"
    assert not added([one], [("src/Other.luau", "1")], {"2"})
    assert len(added([one], [("src/Walk.luau", "1"), ("src/Hidden.luau", "2"), ("src/Good.luau", "3")], {"2"})) == 2
    assert not wrong([one], {one["place"]: "a\nb"}) and len(wrong([one], {})) == 1 and len(wrong([one], {one["place"]: "a"})) == 1
    assert not wrong([dict(one, saved=False)], {}) and len(check([one])) == 1
    assert check([one, one])[0].startswith(one["place"] + ": two files")
    own = {"path": "work/x/Bow.rbxmx", "own": True}  # its table may be public, the raw clip may not
    assert [f.split()[0] for f in added([own], [("src/Bow.luau", "1"), ("assets/Bow.rbxmx", "2")], set())] == ["assets/Bow.rbxmx"]
    assert not check([dict(one, place="")]) and len(added([dict(one, place="")], [("src/Walk.luau", "1")], set())) == 1  # withdrawn
    changed = dict(one, path=str(ROOT / "tools/qa/PreSaveAssetCheck.luau"))  # there, but another text than the list says
    assert [len(x) for x in before_save([changed])] == [1, 0] and [len(x) for x in before_save([dict(changed, saved=False)])] == [0, 1]
    listed = rows()
    names, ids = [f"x/{Path(r['path']).name}" for r in listed], {one for r in listed for one in r["git"]}
    assert listed and len(added(listed, [(n, "1") for n in names], ids)) == len(names)
    assert len(added(listed, [("x/Harmless.luau", one) for one in ids], ids)) == len(ids) >= len(listed)  # renamed, the same text
    print(f"local_files: selftest passed, {len(listed)} on the list")


if __name__ == "__main__":
    what, more = (sys.argv[1:2] or [""])[0], sys.argv[2:]
    if what == "selftest":
        sys.exit(selftest())
    if what == "add" and (len(more) == 4 or more[4:] == ["own"]):
        sys.exit(bool(add(*more)))
    if what not in ("check", "commit", "put", "place") or len(more) < (what != "check"):
        sys.exit(__doc__)
    listed = rows()  # no list: that is a fault, not an empty one
    faults, told = ([], []) if what == "commit" else (check(listed), []) if what == "check" else before_save(listed)
    print("".join(f"only told, not in this save: {t}\n" for t in told), end="")
    if what == "commit":
        faults = commit(listed, more[0], (more + ["origin/ux/onboarding-overhaul"])[1])
    elif what in ("put", "place") and not faults:
        faults = {"put": put, "place": place}[what](listed, more[0])
    print("\n".join(faults) or f"local files: {what} passed, {len(listed)} on the list, {sum(bool(r.get('saved')) for r in listed)} belong in the place")
    sys.exit(bool(faults))

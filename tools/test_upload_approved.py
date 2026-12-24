"""upload_approved.py refuses a changed or stale file and registers ids where the game reads them. Nothing is uploaded."""
import hashlib, json, shutil, sys, tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent / "assets"))
import upload_approved as U

with tempfile.TemporaryDirectory() as t:
    root = Path(t)
    for rel in [U.TABLE, U.CATALOG] + [f"assets/animations/{d}/published.json" for d in U.CLIPS.values()]:
        (root / rel).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy(U.ROOT / rel, root / rel)
    rows = []
    for key, kind in (("Skarn_Roar", "sound"), ("Test_NewSound", "sound"), ("GrandmasterShen_P1_Death", "animation"),
                      ("GeneralZhao_P1_Death", "animation"), ("IronBull_P1_TestNew", "animation"),
                      ("Test_Body", "model"), ("Test_Map", "image"), ("Jian_Move", "animation"), ("Player_Walk", "animation")):
        f = root / (key + ".bin")
        f.write_text(key, encoding="utf-8")
        rows.append({"key": key, "kind": kind, "file": f.name, "sha256": hashlib.sha256(key.encode()).hexdigest(), "replaces": None})
    for r in rows:
        r["replaces"] = U.live_id(r, root)
    assert [bool(r["replaces"]) for r in rows[:7]] == [True, False, True, True, False, False, False] and rows[7]["replaces"]
    assert U.problems(rows, root, root) == []
    (root / "Skarn_Roar.bin").write_text("changed", encoding="utf-8")
    assert len(U.problems(rows, root, root)) == 1, "a changed file is refused"
    assert len(U.problems([dict(rows[2], replaces="rbxassetid://1")], root, root)) == 1, "a stale list is refused"
    done = {r["sha256"]: {"ok": True, "id": str(9000000 + i), "keyframes": 5, "length": 1.5, "uploaded": "x", "moderation": "Approved"} for i, r in enumerate(rows)}
    before = {d: json.loads((root / f"assets/animations/{d}/published.json").read_text(encoding="utf-8")) for d in U.CLIPS.values()}
    try:
        U.register(rows, dict(list(done.items())[1:]), root, "T", root)
        raise AssertionError("registered a file that was never uploaded")
    except SystemExit:
        pass
    U.register(rows, done, root, "T", root)
    assert [U.live_id(r, root) for r in rows] == [f"rbxassetid://{9000000 + i}" for i in range(5)] + [None, None] + ["rbxassetid://9000007", "rbxassetid://9000008"]
    catalog = (root / U.CATALOG).read_text(encoding="utf-8")
    assert 'slot("Jian.Move", "rbxassetid://9000007"' in catalog and 'slot("Player.Walk", "rbxassetid://9000008"' in catalog, "the game reads them here"
    assert len(catalog.splitlines()) == len((U.ROOT / U.CATALOG).read_text(encoding="utf-8").splitlines())
    assert set(json.loads((root / "assets/SFX_T_UPLOADED.json").read_text())["audio"]) == {"Skarn_Roar", "Test_NewSound"}
    after = json.loads((root / "assets/animations/opening_cast/shen/published.json").read_text(encoding="utf-8"))
    assert {k: v for k, v in after.items() if k != "GrandmasterShen_P1_Death"} == {k: v for k, v in before["opening_cast/shen"].items() if k != "GrandmasterShen_P1_Death"}
    old, new = (U.ROOT / U.TABLE).read_text(encoding="utf-8"), (root / U.TABLE).read_text(encoding="utf-8")
    assert old.split("\nAssets.Textures")[1] == new.split("\nAssets.Textures")[1] and new.count("Skarn_Roar =") == old.count("Skarn_Roar =")
    U.register(rows[:1], done, root, "T", root)
    assert len(json.loads((root / "assets/SFX_T_UPLOADED.json").read_text())["audio"]) == 2, "registering one part keeps the other"

    # Roblox's answers, pretended: a lost answer stops the next run, a plain no may be tried again.
    class Client:
        answer = None

        def call(self, tool, args):
            if tool == "execute_luau":
                return True, "7"
            if self.answer:
                return True, self.answer
            raise SystemExit("no reply")

        def close(self):
            pass
    sys.modules["studio_mcp"] = type(sys)("studio_mcp")
    sys.modules["studio_mcp"].Client = Client
    U.find = lambda files, r: root / r["file"]
    U.MIME[".bin"] = "audio/ogg"
    book = {}

    def attempt():
        try:
            U.upload(rows[1:2], root, "s", "yes", book, lambda: None, 1)
        except SystemExit as stop:
            return str(stop)
    entry = lambda: book[rows[1]["sha256"]]
    Client.answer = "POST /assets -> 403 Forbidden\n\nno"
    assert "403" in attempt() and "sent" not in entry()
    Client.answer = None
    assert attempt() == "no reply" and entry()["sent"]
    assert "no answer came back" in attempt(), "a file with a lost answer is never sent twice"
print("upload_approved: PASS")

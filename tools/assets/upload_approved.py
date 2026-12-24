"""Upload exactly the files on an approved list, then write their ids where the game reads them.

    python tools/assets/upload_approved.py LIST [--boss Anselm,Skarn]                  # check only: hashes, ids to replace
    python tools/assets/upload_approved.py LIST --studio ID --yes-file FILE [--max 1]  # upload (needs the Studio slot)
    python tools/assets/upload_approved.py LIST --register                             # ids into the ledgers and the sound table

LIST is a .json list (key, kind, file, sha256, replaces) or a .sha256 list of sounds. Kinds: sound, animation, model (.glb),
image (.png); a model or an image replaces nothing by itself, its id waits in uploads.json for the template builder. FILE holds the creator's own yes, word
for word; it stays in work/. Every request says expectedPrice 0, so Roblox refuses any file that would cost Robux.
A failure or a refusal stops the run; files still in Roblox's review do not hold up the rest. Running again carries on: a file with an id is never sent twice.
"""
import argparse, functools, hashlib, json, re, subprocess, sys, time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOUNDS = "outputs/research/sfx-auditions-2026-12/auditions/"
CLIPS = {"GeneralZhao": "general_zhao", "IronBull": "opening_cast/bull", "GrandmasterShen": "opening_cast/shen",
         "SovereignWu": "sovereign_wu", "SlumberingTitan": "slumbering_titan", "AzureWyrm": "azure_wyrm",
         "VenerableBaize": "venerable_baize", "CorruptWanderingMonk_V1": "opening_cast/listener"}
CATALOG = "src/shared/AnimationCatalog.luau"  # the player's own movement: the game reads these ids from here
SLOTS = {k: k.replace("_", ".") for k in ["Player_" + n for n in "Walk Run Sprint Stop Jump Fall Land Slide".split()] + ["Jian_Move"]}
CLIPS.update(dict.fromkeys(SLOTS, "locomotion"))
TABLE = "src/shared/PresentationAssets.luau"
MIME = {".ogg": "audio/ogg", ".mp3": "audio/mpeg", ".rbxmx": "model/x-rbxm", ".glb": "model/gltf-binary", ".png": "image/png"}
TYPES = {"sound": "Audio", "animation": "Animation", "model": "Model", "image": "Image"}
LIMIT = 20_000_000  # bytes, Open Cloud's limit for one file
BACK = """local s = game:GetService("KeyframeSequenceProvider"):GetKeyframeSequenceAsync("rbxassetid://%s")
local last = 0
for _, k in s:GetKeyframes() do last = math.max(last, k.Time) end
return string.format("KEYS %%d %%.6f", #s:GetKeyframes(), last)"""


@functools.cache
def worktrees(files):
    out = subprocess.run(["git", "-C", str(files), "worktree", "list", "--porcelain"], capture_output=True, text=True, check=True).stdout
    return [Path(t) for t in re.findall(r"^worktree (.+)$", out, re.M)]


def find(files, row):  # held-back files may sit in any worktree; the hash decides which one is right
    if not files.joinpath(".git").exists():
        return files / row["file"]
    found = [f for t in worktrees(files) if (f := t / row["file"]).is_file()]
    right = [f for f in found if hashlib.sha256(f.read_bytes()).hexdigest() == row["sha256"]]
    return (right or found or [files / row["file"]])[0]


def main_checkout():  # sounds and raw clips are held off GitHub, so only this PC's checkouts have them
    out = subprocess.run(["git", "-C", str(ROOT), "rev-parse", "--path-format=absolute", "--git-common-dir"],
                         capture_output=True, text=True, check=True).stdout.strip()
    return Path(out).parent


def read_list(path, bosses=None):
    text = Path(path).read_text(encoding="utf-8")
    if str(path).endswith(".json"):
        rows = [r for r in json.loads(text) if not bosses or r["boss"] in bosses]
    else:
        rows = []
        for line in text.splitlines():
            sha, name = line.split(maxsplit=1)
            rows.append({"key": re.sub(r"_[a-z]$", "", Path(name).stem), "kind": "sound", "file": SOUNDS + name.lstrip("*"),
                         "sha256": sha, "replaces": None})
    keys = [r["key"] for r in rows]
    twice = sorted({k for k in keys if keys.count(k) > 1})
    if not rows or twice:
        raise SystemExit("nothing on the list for that" if not rows else "on the list twice: " + ", ".join(twice))
    return rows


def ledger(key, root=ROOT):
    path = root / "assets/animations" / CLIPS[re.split(r"_P|\.", key)[0]] / "published.json"
    return path, json.loads(path.read_text(encoding="utf-8"))


def slot_line(key):
    return r'(slot\("' + re.escape(SLOTS[key]) + r'", )(?:nil|"([^"]*)")'


def live_id(row, root=ROOT):
    if row["kind"] in ("model", "image"):
        return None
    if row["key"] in SLOTS:
        return re.search(slot_line(row["key"]), (root / CATALOG).read_text(encoding="utf-8"))[2]
    if row["kind"] == "sound":
        audio = (root / TABLE).read_text(encoding="utf-8").split("\nAssets.Textures")[0]
        found = re.search(r"\b" + re.escape(row["key"]) + r' = "([^"]*)"', audio)
        return found[1] if found and found[1] else None
    data = ledger(row["key"], root)[1]
    r = data.get("clips", data).get(row["key"])
    return (r.get("asset_id") or r.get("id")) if r else None


def problems(rows, files, root=ROOT):
    out = []
    for r in rows:
        f = find(files, r)
        if not f.is_file():
            out.append(f"{r['key']}: no file {r['file']}")
        elif hashlib.sha256(f.read_bytes()).hexdigest() != r["sha256"]:
            out.append(f"{r['key']}: the file is not the one on the list")
        elif f.stat().st_size > LIMIT:
            out.append(f"{r['key']}: over 20 MB, Roblox refuses it")
        if live_id(r, root) != r["replaces"]:
            out.append(f"{r['key']}: the game now has {live_id(r, root)}, the list says {r['replaces']}")
    return out


class Refused(SystemExit):
    """Roblox answered no."""


def upload(rows, files, studio, yes, done, save, limit):
    sys.path.insert(0, str(ROOT / "tools"))
    from studio_mcp import Client
    client = Client()

    def cloud(method, endpoint, **more):
        text = client.call("open_cloud_invoke", {"studio_id": studio, "method": method, "endpoint": endpoint,
                                                 "scopes": ["asset:read", "asset:write"], **more})[1]
        if not re.search(r" -> 2\d\d\b", text.split("\n", 1)[0]):
            # only a plain 4xx says Roblox did not take it; a timeout or a server fault leaves that open
            raise (Refused if re.search(r" -> 4(?!08)\d\d\b", text.split("\n", 1)[0]) else SystemExit)("STOP: " + text[:500])
        return json.loads(text.split("\n\n", 1)[1])

    try:
        user = re.search(r"\d+", client.call("execute_luau", {"studio_id": studio, "datamodel_type": "Edit",
                         "code": 'return game:GetService("StudioService"):GetUserId()'})[1])[0]

        def settle(r):  # False while Roblox reviews it; anything but Approved stops the run
            e = done[r["sha256"]]
            state = (cloud("GET", f"/assets/v1/assets/{e['id']}?readMask=moderationResult").get("moderationResult") or {}).get("moderationState")
            e["moderation"] = state
            save()
            if state in (None, "Reviewing"):
                return False
            if state != "Approved":
                raise SystemExit(f"STOP: {r['key']} is {state}")
            if r["kind"] == "animation":
                back = re.search(r"KEYS (\d+) ([\d.]+)", client.call("execute_luau", {"studio_id": studio, "datamodel_type": "Edit", "code": BACK % e["id"]})[1])
                sent = find(files, r).read_bytes().count(b'class="Keyframe"')
                if not back or int(back[1]) != sent:
                    raise SystemExit(f"STOP: {r['key']} read back {back and back[1]} keyframes, sent {sent}")
                e.update(keyframes=sent, length=float(back[2]))
            e["ok"] = True
            save()
            print("OK", r["key"], e["id"], flush=True)
            return True

        waiting = []
        for r in [r for r in rows if not done.get(r["sha256"], {}).get("ok")][:limit]:
            f, e = find(files, r), done.setdefault(r["sha256"], {"key": r["key"], "yes": yes})
            data = f.read_bytes()
            if hashlib.sha256(data).hexdigest() != r["sha256"]:  # again, right before it leaves the PC
                raise SystemExit(f"STOP: {r['key']} changed on disk")
            if not e.get("operation"):
                if e.get("sent"):
                    raise SystemExit(f"STOP: {r['key']} was sent {e['sent']} and no answer came back. Look for 'AP {r['key']}' among the uploaded assets, "
                                     "then write its operation or remove 'sent' in uploads.json")
                kind = TYPES[r["kind"]]
                request = {"assetType": kind, "displayName": ("AP " + r["key"])[:50], "description": "Asura's Path " + r["key"],
                           "creationContext": {"creator": {"userId": user}, "expectedPrice": 0}}
                e["sent"] = time.strftime("%Y-%m-%d %H:%M")  # saved first: a lost answer must not send it twice
                save()
                try:
                    e["operation"] = cloud("POST", "/assets/v1/assets", body=json.dumps({"request": request}), files=[
                        {"name": "fileContent", "path": str(f), "contentType": MIME[f.suffix]}])["operationId"]
                except Refused:
                    del e["sent"]
                    save()
                    raise
                e["uploaded"] = time.strftime("%Y-%m-%d %H:%M")
                save()
            for _ in range(60):
                b = cloud("GET", "/assets/v1/operations/" + e["operation"])
                if b.get("done"):
                    break
                time.sleep(3)
            if b.get("error") or not (b.get("response") or {}).get("assetId"):
                e["error"] = b.get("error") or "no id after three minutes"
                save()
                raise SystemExit(f"STOP: {r['key']}: {e['error']}")
            e["id"] = b["response"]["assetId"]
            save()
            if not settle(r):
                waiting.append(r)
        for _ in range(60):  # Roblox reviews a sound for about three minutes, so the rest are sent meanwhile
            waiting = [r for r in waiting if not settle(r)]
            if not waiting:
                return
            time.sleep(10)
        raise SystemExit(f"STOP: {', '.join(r['key'] for r in waiting)} is Reviewing; run again later")
    finally:
        client.close()


def register(rows, done, files, name, root=ROOT):
    missing = [r["key"] for r in rows if not done.get(r["sha256"], {}).get("ok")]
    if missing:
        raise SystemExit("not uploaded and read back: " + ", ".join(missing))
    for r in [r for r in rows if r["kind"] in ("model", "image")]:
        print(r["key"], done[r["sha256"]]["id"], "goes into the template builder by hand")
    rows = [r for r in rows if r["kind"] not in ("model", "image")]
    table = (root / TABLE).read_text(encoding="utf-8")
    fresh = []
    for r in rows:
        e = done[r["sha256"]]
        asset = "rbxassetid://" + e["id"]
        if r["kind"] == "sound":
            head, cut, tail = table.partition("\nAssets.Textures")
            head, n = re.subn(r"\b" + re.escape(r["key"]) + r' = "[^"]*"', f'{r["key"]} = "{asset}"', head)
            if not n:
                fresh.append(f'\t{r["key"]} = "{asset}",')
            table = head + cut + tail
            continue
        if r["key"] in SLOTS:
            text, n = re.subn(slot_line(r["key"]), lambda m: f'{m[1]}"{asset}"', (root / CATALOG).read_text(encoding="utf-8"))
            if n != 1:
                raise SystemExit(f"{n} catalog slots for {r['key']}")
            (root / CATALOG).write_text(text, encoding="utf-8", newline="\n")
        path, data = ledger(r["key"], root)
        if "clips" in data:  # Zhao's ledger: the hash is the one export.py and ship_check read
            text = re.sub(r' referent="RBX[0-9A-F]+"', "", find(files, r).read_text(encoding="utf-8"))
            data["clips"].setdefault(r["key"], {}).update(asset_id=asset, sha256=hashlib.sha256(text.encode()).hexdigest())
        else:
            data[r["key"]] = {**data.get(r["key"], {}), "id": asset, "keyframes": e["keyframes"], "length": e["length"], "slot": r["key"]}
        path.write_text(json.dumps(data, indent=2, sort_keys="clips" not in data) + "\n", encoding="utf-8", newline="\n")
    if fresh:
        table = table.replace("\n}\nAssets.Textures", "\n\t-- Uploaded " + time.strftime("%d %b %Y") + " on the creator's yes (tools/assets/upload_approved.py).\n"
                              + "\n".join(fresh) + "\n}\nAssets.Textures", 1)
    (root / TABLE).write_text(table, encoding="utf-8", newline="\n")
    audio = {r["key"]: {"cueKey": r["key"], "assetId": "rbxassetid://" + done[r["sha256"]]["id"], "source": r["file"], "sha256": r["sha256"],
                        "uploaded": done[r["sha256"]]["uploaded"], "moderationState": done[r["sha256"]]["moderation"]} for r in rows if r["kind"] == "sound"}
    if audio:
        path = root / f"assets/SFX_{name}_UPLOADED.json"
        audio = {**(json.loads(path.read_text(encoding="utf-8"))["audio"] if path.exists() else {}), **audio}  # --boss registers in parts
        path.write_text(json.dumps({"note": "Uploaded by tools/assets/upload_approved.py", "audio": audio}, indent=1) + "\n", encoding="utf-8", newline="\n")
    wrong = [r["key"] for r in rows if live_id(r, root) != "rbxassetid://" + done[r["sha256"]]["id"]]
    if wrong:
        raise SystemExit("did not register: " + ", ".join(wrong))
    print(len(rows), "ids registered. Next: python tools/animation/registry_guard.py --write, full tests, land, sync, save once")


def main():
    p = argparse.ArgumentParser()
    p.add_argument("list")
    p.add_argument("--boss", type=lambda s: s.split(","))
    p.add_argument("--studio")
    p.add_argument("--yes-file")
    p.add_argument("--max", type=int, default=10**6)
    p.add_argument("--register", action="store_true")
    a = p.parse_args()
    files = main_checkout()
    book = files / "work/pipeline/uploads.json"
    done = json.loads(book.read_text(encoding="utf-8")) if book.exists() else {}
    rows = read_list(a.list, a.boss)
    if a.register:
        return register(rows, done, files, Path(a.list).stem)
    bad = problems(rows, files)
    if bad:
        raise SystemExit("REFUSED:\n" + "\n".join(bad))
    if not a.studio:
        return print(f"{len(rows)} files match the list. Nothing sent.")
    yes = Path(a.yes_file).read_text(encoding="utf-8").strip() if a.yes_file else ""
    if not yes:
        raise SystemExit("REFUSED: no --yes-file with the creator's own words")
    upload(rows, files, a.studio, yes, done, lambda: book.write_text(json.dumps(done, indent=1), encoding="utf-8"), a.max)


if __name__ == "__main__":
    main()

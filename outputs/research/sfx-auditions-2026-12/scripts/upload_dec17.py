"""Upload the 52 dec17 final picks as Audio assets (creator's yes 18 Dec 2026), one upload per file, in priority order.
python -I outputs/research/sfx-auditions-2026-12/scripts/upload_dec17.py   (run from the repo root; resume-safe ledger)
Stops at the first quota error; a moderated or rejected file is recorded and skipped, never retried."""
import hashlib, json, os, re, subprocess, sys, time
STUDIO, USER = os.environ.get("ASURA_STUDIO", "a7cef224-5af6-46cf-b980-08c7b44f41d3"), "3148600636"
D = "outputs/research/sfx-auditions-2026-12/auditions/dec17"
LEDGER = "assets/SFX_DEC17_UPLOADED.json"
want = {l.split()[1].split("/")[1]: l.split()[0] for l in open(f"{D}/final_picks.sha256") if l.strip()}
def rank(f):
    if f.startswith("Skarn_"): return 0
    if f.startswith(("Hit_Jian", "Block_Jian", "Hit_Dao", "Block_Dao", "Hit_Unarmed", "Block_Unarmed")): return 1
    if f.startswith(("Hit_", "Block_")): return 2
    if "MidnightScythe" in f: return 4
    return 3  # the three retakes: Swing_ChainScythe, Swing_Odachi, StanceBreakStumble
order = sorted(want, key=lambda f: (rank(f), f))
assert len(order) == 52, len(order)
order = order[:int(os.environ.get("ASURA_MAX", "52"))]  # ASURA_MAX=1 tries the first file alone
ledger = json.load(open(LEDGER)) if os.path.exists(LEDGER) else {}
p = subprocess.Popen([sys.executable, "tools/run_studiomcp.py"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, encoding="utf-8")
n = [10]
def call(tool, args):
    n[0] += 1
    p.stdin.write(json.dumps({"jsonrpc": "2.0", "id": n[0], "method": "tools/call", "params": {"name": tool, "arguments": args}}) + "\n"); p.stdin.flush()
    for line in p.stdout:
        try: m = json.loads(line)
        except ValueError: continue
        if m.get("id") == n[0]: return m["result"]["content"][0]["text"]
def body(text): return json.loads(text.split("\n\n", 1)[1])
def ok(text): return re.search(r" -> 2\d\d\b", text.split("\n", 1)[0]) is not None
p.stdin.write(json.dumps({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "sfx-upload", "version": "1"}}}) + "\n"); p.stdin.flush()
for line in p.stdout:
    if '"id": 1' in line or '"id":1' in line: break
p.stdin.write(json.dumps({"jsonrpc": "2.0", "method": "notifications/initialized"}) + "\n"); p.stdin.flush()
def save(): json.dump(ledger, open(LEDGER, "w", encoding="utf-8"), indent=1, sort_keys=True)
if "--readback" in sys.argv:  # moderation readback only: no uploads
    for f, e in ledger.items():
        if not e.get("assetId") or e.get("moderationState") == "Approved": continue
        t = call("open_cloud_invoke", {"studio_id": STUDIO, "method": "GET", "endpoint": f"/assets/v1/assets/{e['assetId']}?readMask=moderationResult", "scopes": ["asset:read"]})
        if ok(t): e.update(moderationState=(body(t).get("moderationResult") or {}).get("moderationState"), moderationChecked=time.strftime("%Y-%m-%d %H:%M"))
        print(f, e["assetId"], e.get("moderationState"), flush=True)
    save(); order = []
for f in order:
    e = ledger.get(f, {})
    if e.get("assetId") or e.get("error"): continue  # done, or rejected: never retried
    path = os.path.abspath(f"{D}/final/{f}")
    sha = hashlib.sha256(open(path, "rb").read()).hexdigest()
    assert sha == want[f], f"hash changed: {f}"
    if not e.get("operationId"):
        stem = f[:-4]
        req = {"assetType": "Audio", "displayName": f"AP SFX {stem}"[:50], "description": f"Asura's Path combat sound {stem}",
               "creationContext": {"creator": {"userId": USER}}}
        t = call("open_cloud_invoke", {"studio_id": STUDIO, "method": "POST", "endpoint": "/assets/v1/assets", "scopes": ["asset:read", "asset:write"],
                                       "body": json.dumps({"request": req}), "files": [{"name": "fileContent", "path": path, "contentType": "audio/ogg"}]})
        if not ok(t):
            print("ERR", f, t[:300], flush=True)
            if re.search(r"quota|limit|429|too many", t, re.I): print("STOP: upload limit", flush=True); break
            ledger[f] = {"source": f"{D}/final/{f}", "sha256": sha, "error": t[:400]}; save(); continue
        e = {"source": f"{D}/final/{f}", "sha256": sha, "operationId": body(t)["operationId"], "uploaded": time.strftime("%Y-%m-%d %H:%M")}
        ledger[f] = e; save()
    for _ in range(60):
        t = call("open_cloud_invoke", {"studio_id": STUDIO, "method": "GET", "endpoint": f"/assets/v1/operations/{e['operationId']}", "scopes": ["asset:read"]})
        b = body(t) if ok(t) else {}
        if b.get("done"):
            r = b.get("response") or {}
            e.update(assetId=r.get("assetId"), moderationState=(r.get("moderationResult") or {}).get("moderationState"))
            if b.get("error"): e["error"] = b["error"]
            save(); break
        time.sleep(3)
    print(f, e.get("assetId"), e.get("moderationState"), e.get("error", ""), flush=True)
p.stdin.close(); p.terminate()

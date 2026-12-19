"""Upload the 75 confirmed 19 Dec files as Audio assets (creator's yeses of 19 Dec: 4 opening cues and 30 boss lines; then 39 boss
sounds and late-hit retakes; then Skarn's BoltStrike_b and GroundImpact_a), one upload per file, in list order.
python -I outputs/research/sfx-auditions-2026-12/scripts/upload_dec19.py   (run from the repo root; resume-safe ledger)
Each file's sha256 is checked against the Orchestrator's list right before its upload. Stops at the first failure or
the first file that is not Approved (a moderation hold); a recorded file is never retried."""
import hashlib, json, os, re, subprocess, sys, time
STUDIO, USER = os.environ.get("ASURA_STUDIO", "3d425cbd-921e-4ad4-b596-cf56501acc7a"), "3148600636"
D = "outputs/research/sfx-auditions-2026-12/auditions"
LEDGER = "assets/SFX_DEC19_UPLOADED.json"
LISTS = ["work/orch_v/sfx_confirmed_34_2026-12-19.sha256", "work/orch_v/sfx_asked_39_2026-12-19.sha256", "work/orch_v/skarn_arrival_asked_2026-12-19.sha256"]
def read_lists():  # {path under auditions/: sha256}; the Skarn list is in sha256sum binary form with repo paths
    return {l.split()[1].lstrip("*").replace(D + "/", ""): l.split()[0] for f in LISTS for l in open(f) if l.strip()}
order = list(read_lists())  # e.g. dec19v/Voice_Cairn_Intro_a.ogg
assert len(order) == 75, len(order)
order = order[:int(os.environ.get("ASURA_MAX", "75"))]  # ASURA_MAX=1 tries the first file alone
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
    path = os.path.abspath(f"{D}/{f}")
    want = read_lists()  # re-read right before each upload
    sha = hashlib.sha256(open(path, "rb").read()).hexdigest()
    assert sha == want[f], f"hash differs from the confirmed list: {f}"
    if not e.get("operationId"):
        stem = os.path.basename(f)[:-4]
        kind = "boss voice line" if stem.startswith("Voice_") else "opening cue" if stem.startswith("Opening_") else "combat sound"
        tag = " retake" if f.startswith(("dec19late/", "dec19hit/")) else ""
        req = {"assetType": "Audio", "displayName": f"AP {stem}{tag}"[:50], "description": f"Asura's Path {kind} {stem}",
               "creationContext": {"creator": {"userId": USER}}}
        t = call("open_cloud_invoke", {"studio_id": STUDIO, "method": "POST", "endpoint": "/assets/v1/assets", "scopes": ["asset:read", "asset:write"],
                                       "body": json.dumps({"request": req}), "files": [{"name": "fileContent", "path": path, "contentType": "audio/ogg"}]})
        if not ok(t):
            print("ERR", f, t[:300], flush=True)
            if re.search(r"quota|limit|429|too many", t, re.I): print("STOP: upload limit", flush=True); break
            ledger[f] = {"source": f"{D}/{f}", "sha256": sha, "error": t[:400]}; save(); break
        e = {"source": f"{D}/{f}", "sha256": sha, "operationId": body(t)["operationId"], "uploaded": time.strftime("%Y-%m-%d %H:%M")}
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
    for _ in range(5):  # a fresh upload can sit in review a few seconds: read it back before calling it a hold
        if e.get("moderationState") == "Approved" or e.get("error") or not e.get("assetId"): break
        time.sleep(3)
        t = call("open_cloud_invoke", {"studio_id": STUDIO, "method": "GET", "endpoint": f"/assets/v1/assets/{e['assetId']}?readMask=moderationResult", "scopes": ["asset:read"]})
        if ok(t): e.update(moderationState=(body(t).get("moderationResult") or {}).get("moderationState"), moderationChecked=time.strftime("%Y-%m-%d %H:%M")); save()
    print(f, e.get("assetId"), e.get("moderationState"), e.get("error", ""), flush=True)
    # Reviewing is Roblox's normal queue (the first file took ~3 min to Approve); anything else is a failure or a hold
    if e.get("moderationState") not in ("Approved", "Reviewing"): print("STOP: failure or moderation hold on", f, flush=True); break
    done = [k for k, v in ledger.items() if v.get("assetId")]
    if len(done) % 10 == 0:  # every 10 uploads, re-read the pending ones and stop if any left review in another state
        for k in done:
            v = ledger[k]
            if v.get("moderationState") != "Reviewing": continue
            t = call("open_cloud_invoke", {"studio_id": STUDIO, "method": "GET", "endpoint": f"/assets/v1/assets/{v['assetId']}?readMask=moderationResult", "scopes": ["asset:read"]})
            if ok(t): v.update(moderationState=(body(t).get("moderationResult") or {}).get("moderationState"), moderationChecked=time.strftime("%Y-%m-%d %H:%M"))
        save()
        held = [k for k in done if ledger[k].get("moderationState") not in ("Approved", "Reviewing")]
        if held: print("STOP: moderation hold on", held, flush=True); break
p.stdin.close(); p.terminate()

"""After take 7: the repo's read-only pre-save checks in Studio Edit, then Save to Roblox (never Publish) only if all pass.
    python work/titan_v/presave_save7.py"""
import json, os, sys
M = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(M, "tools"))
from studio_mcp import Client
def studio_id(c):
    return next(s["id"] for s in json.loads(c.call("list_roblox_studios", {})[1])["studios"] if s.get("placeId") == 118614906972571)
c = Client(); sid = studio_id(c); ok_all = True
try:
    for name, good in (("PreSaveAssetCheck", "PreSaveAssetCheck PASS"), ("DuplicateSiblingScan", "DuplicateSiblingScan PASS")):
        code = open(os.path.join(M, "tools", "qa", name + ".luau"), encoding="utf-8").read()
        ok, text = c.call("execute_luau", {"studio_id": sid, "datamodel_type": "Edit", "code": code})
        print(f"== {name}\n{text.strip()[-1200:]}"); ok_all = ok_all and ok and good in text
    ok, text = c.call("execute_luau", {"studio_id": sid, "datamodel_type": "Edit", "code": '''local found = {}
for _, d in game:GetDescendants() do local ok, nm = pcall(function() return d.Name end)
	if ok and (nm == "StylAnimator" or nm == "RBX_ANIMSAVES" or nm == "__Rojo_SessionLock" or string.sub(nm, 1, 3) == "QA_") then table.insert(found, d:GetFullName()) end end
return #found == 0 and "leftovers: none" or ("LEFTOVERS: " .. table.concat(found, ", "))'''})
    print("== leftovers\n" + text.strip()); ok_all = ok_all and ok and "leftovers: none" in text
    ok, text = c.call("get_studio_state", {"studio_id": sid}); print("== state", text.strip()[:200])
    if not ok_all:
        print("SAVE SKIPPED: a pre-save check did not pass"); sys.exit(5)
    ok, text = c.call("save_place", {"studio_id": sid}); print("== save_place\n" + text.strip()[:600])
    sys.exit(0 if ok and ("Saved" in text or "NotNeeded" in text) else 6)
finally:
    c.close()

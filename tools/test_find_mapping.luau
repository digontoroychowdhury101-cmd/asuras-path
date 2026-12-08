--!nonstrict
-- The finds and the bell pull reach Studio only through default.project.json (the build and studio_sync both read it).
-- Studio queue item 10 (8 Dec 2026): "[Asura] Finds startup failed: Attempted to call require with invalid argument(s)"
-- and a 10 s server-boot wait, because FindService and FindSites (613183a1) were never mapped; BellPull had been unmapped
-- since a03ab9cd, so Bells.client.luau waited on it with no timeout in every fresh build.
-- Run from the project root: python3 tools/lune_compat.py tools/test_find_mapping.luau (verify_all runs it with --all)
local fs = require("@lune/fs")

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end

local project = fs.readFile("default.project.json")
check("FindSites is mapped beside NarrativeCatalog", string.find(project, '"FindSites": {%s*"%$path": "src/shared/FindSites.luau"') ~= nil)
check("FindService is mapped in Services", string.find(project, '"FindService": {%s*"%$path": "src/server/Services/FindService.luau"') ~= nil)
check("BellPull is mapped beside BellSwing", string.find(project, '"BellPull": {%s*"%$path": "src/shared/BellPull.luau"') ~= nil)

-- Roblox culls a BillboardGui by the camera's distance, and the camera trails the reader by up to 16 studs, so the find's
-- card is never range-culled: the server's sweep closes it once the reader walks NOTE_LEAVE past the prompt (8 Dec 2026).
local service = (fs.readFile("src/server/Services/FindService.luau"):gsub("\r\n", "\n"))
check("the find card is drawn at any camera distance", string.find(service, "\n\tgui.MaxDistance = math.huge\n", 1, true) ~= nil)
check("the sweep closes the card past the prompt's reach",
	string.find(service, "(root.Position - part.Position).Magnitude > Kit.TouchDistance + NOTE_LEAVE then\n\t\t\tcloseNote(player)", 1, true) ~= nil)

print(string.format("find mapping: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("find mapping checks failed")
end

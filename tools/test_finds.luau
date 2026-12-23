--!nonstrict
-- Finds (NarrativeCatalog.Finds): things left in the world, read once in place through WorldService.ReadFind under the
-- same id, paying nothing. The first is the slate on the Gate Terrace's south-shoulder lookout (ROUTE_STUDY 7.1).
-- Checks, for every find:
--   * its id is not already a tablet, carving, clue, landmark or POI id (a POI records and pays on arrival);
--   * Region is an Overworld region, and Object, Title and Line are filled;
--   * the line is short, ends a sentence, and has no em or en dash;
--   * no sovereign's personal name (CANON_MAP 1.3: name them by office in diegetic text);
--   * nothing CANON_MAP 1.2 keeps unsaid: no Abyss, no Emissary.
-- Compass words in a find are checked by test_direction_words, which scans NarrativeCatalog.
-- Run from the project root: python3 tools/lune_compat.py tools/test_finds.luau
local fs = require("@lune/fs")
local Catalog = require("../src/shared/NarrativeCatalog")
local Overworld = require("../src/shared/Overworld")
local EasterEggs = require("../src/shared/EasterEggs")

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
	end
end

local NAMES = { "Anselm", "Drust", "Cairn", "Hester", "Voss", "Bulwark", "Skarn" }
local UNSAID = { "Abyss", "Emissary" }
local MAX_TITLE, MAX_LINE = 40, 160

-- What a find's text breaks, as a list (empty when it keeps every rule).
local function problemsIn(title: string, line: string): { string }
	local out = {}
	local text = title .. " " .. line
	if #title == 0 or #title > MAX_TITLE then
		table.insert(out, "title length " .. #title)
	end
	if #line == 0 or #line > MAX_LINE then
		table.insert(out, "line length " .. #line)
	end
	if not string.match(line, "[%.!?]$") then
		table.insert(out, "the line does not end a sentence")
	end
	if string.find(text, "\u{2014}", 1, true) or string.find(text, "\u{2013}", 1, true) then
		table.insert(out, "a dash")
	end
	for _, name in NAMES do
		if string.find(text, name, 1, true) then
			table.insert(out, "names " .. name)
		end
	end
	for _, word in UNSAID do
		if string.find(string.lower(text), string.lower(word), 1, true) then
			table.insert(out, "says " .. word)
		end
	end
	return out
end

local taken: { [string]: string } = {}
for id in Catalog.Lore do
	taken[id] = "a tablet"
end
for id in Catalog.Carvings do
	taken[id] = "a carving"
end
for _, egg in EasterEggs.Eggs do
	taken[egg.Id] = "a clue"
end
for id in Overworld.Landmarks do
	taken[id] = "a landmark"
end
local regions: { [string]: boolean } = {}
for _, p in Overworld.POIs do
	regions[p.Region] = true
end

local count = 0
for id, find in Catalog.Finds do
	count += 1
	check(id .. ": its id is not " .. tostring(taken[id]), taken[id] == nil)
	check(id .. ": Region is an Overworld region", regions[find.Region] == true, find.Region)
	check(id .. ": Object is named", type(find.Object) == "string" and #find.Object > 0)
	local problems = problemsIn(find.Title, find.Line)
	check(id .. ": keeps the text rules", #problems == 0, table.concat(problems, "; "))
	-- A POI records its id, and pays place Essence, on arrival (Overworld.revealedAt), so a find under a POI's id would
	-- read Known the first time and would not be pay-nothing.
	for _, p in Overworld.POIs do
		check(id .. ": no POI shares its id", p.Id ~= id)
	end
end
check("the catalog holds finds", count >= 1, count)

local slate = Catalog.Finds.OssuaryLookout
check("the lookout's slate is OssuaryLookout, in Frostmere Heads", slate ~= nil and slate.Region == "Snowfields")
check("the slate lies under the ledge's lantern", slate ~= nil and string.find(slate.Line, "under the lantern", 1, true) ~= nil)

-- Teeth: each rule fails on a line built to break it.
check("teeth: a personal name fails", #problemsIn("Slate", "Drust made no sound.") > 0)
check("teeth: an em dash fails", #problemsIn("Slate", "Frozen \u{2014} silent.") > 0)
check("teeth: the Abyss fails", #problemsIn("Slate", "The Abyss stirs below.") > 0)
check("teeth: an unfinished line fails", #problemsIn("Slate", "Frozen to the rock") > 0)
-- New finds read in a glance (orchestrator, 16 Dec): every find but the first slate keeps its line to 12 words.
local short = true
for id, find in Catalog.Finds do
	if id ~= "OssuaryLookout" then
		local words = 0
		for _ in string.gmatch(find.Line, "%S+") do words += 1 end
		if words > 12 then short = false; print("long find line: " .. id) end
	end
end
check("one find per region, each new line 12 words or fewer", short and (function()
	local regions = {}
	for _, find in Catalog.Finds do regions[find.Region] = true end
	for _, name in { "Forest", "GoldenRavine", "AridBasin", "Snowfields", "MountainAscent" } do -- the five biomes (the summit sanctum has its tablets)
		if not regions[name] then return false end
	end
	return true
end)())
check("teeth: a long line fails", #problemsIn("Slate", string.rep("a", MAX_LINE) .. ".") > 0)
check("teeth: a clean line passes", #problemsIn("Slate", "Frozen to the rock.") == 0)

-- The source is read too, so the Finds block stays one literal that the checks above see whole.
local source = fs.readFile("src/shared/NarrativeCatalog.luau")
local block = string.match(source, "Catalog%.Finds=(%b{})")
check("the Finds table is one literal in NarrativeCatalog", block ~= nil)
if block then
	check("the Finds literal has no em or en dash", not string.find(block, "\u{2014}", 1, true) and not string.find(block, "\u{2013}", 1, true))
end

local service = fs.readFile("src/server/Services/FindService.luau")
check("a find model stands in for the parts, which stay as the prompt anchor", string.find(service, "local id = Kit.Models[site.Id]", 1, true) ~= nil
	and string.find(service, "part.Transparency = 1", 1, true) ~= nil and string.find(service, "(shell :: Model):PivotTo(frame)", 1, true) ~= nil)
check("a split find places each part's bounding-box centre at its Center in the site frame", string.find(service, "frame * CFrame.new(c[1], c[2], c[3])", 1, true) ~= nil)

print(string.format("finds: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("finds regression failed")
end

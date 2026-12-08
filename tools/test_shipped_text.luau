--!nonstrict
-- Shipped text: punctuation and region names the player reads (canon map C14; orchestrator 8 Dec 19:05).
--   * Objectives and NarrativeCatalog carry no em or en dash anywhere (antislop: a colon, a comma or two sentences).
--   * Lin's Release line is voiced (Voice_Lin_Release), so its spoken words stay as recorded and only its punctuation
--     changed: "Emissary, or remain" in place of "Emissary" and a dash.
--   * The first card's fight line reads with a colon.
--   * Hester's card names the region by its display name, Amberfall Ravine. "GoldenRavine" is an id, never display text.
-- Run from the project root: python3 tools/lune_compat.py tools/test_shipped_text.luau
local fs = require("@lune/fs")
local Narrative = require("../src/shared/NarrativeCatalog")

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
	end
end

local EM, EN = "\u{2014}", "\u{2013}"
local function dashes(text: string): number
	local n = 0
	for _, dash in { EM, EN } do
		local at = 1
		while true do
			local i = string.find(text, dash, at, true)
			if not i then break end
			n += 1
			at = i + #dash
		end
	end
	return n
end

local FILES = { "src/shared/Objectives.luau", "src/shared/NarrativeCatalog.luau" }
local source: { [string]: string } = {}
for _, path in FILES do
	source[path] = fs.readFile(path)
	check(path .. " has no em or en dash", dashes(source[path]) == 0, dashes(source[path]))
end

local release = Narrative.NPCs.Lin.Nodes.Release.Text
check("Lin's Release line keeps its recorded words, with a comma for the dash",
	release == "Six chains have fallen silent. The ferryman waits beyond the jade dawn. You may cross, Emissary, or remain a little longer, and carry their names where the living have forgotten.",
	release)

local objectives = source["src/shared/Objectives.luau"]
check("the fight line reads with a colon", string.find(objectives, '"Fight your way forward: altars mark safe ground"', 1, true) ~= nil)
check("Hester's card stands on the Amberfall Ravine plateau",
	string.find(objectives, "Her ruined observatory stands on the Amberfall Ravine plateau", 1, true) ~= nil)
check("no card says Golden Ravine", string.find(objectives, "Golden Ravine", 1, true) == nil)

-- Teeth: the dash count sees both dashes.
check("teeth: an em dash is counted", dashes("Emissary" .. EM .. "or remain") == 1)
check("teeth: an en dash is counted", dashes("forward " .. EN .. " altars") == 1)

print(string.format("shipped text: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("shipped text regression failed")
end

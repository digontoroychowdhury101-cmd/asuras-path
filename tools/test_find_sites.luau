--!nonstrict
-- Find sites (Shared/FindSites): where each NarrativeCatalog find stands, checked against the catalog and the ground.
--   * every find has exactly one site and every site a find; no site id is a POI or a landmark (a POI is recorded by
--     proximity, which would record the find before anyone read it);
--   * each site's Y is the ground's height, its Floor the written surface plus the pad, its parts within the card budget,
--     its colours and materials known, its prop present, and every On row placed on an earlier row;
--   * the ossuary lookout's slate stands on the lookout ledge, clear of the ledge's edges.
-- Run from the project root: luau tools/test_find_sites.luau (or python3 tools/lune_compat.py tools/test_find_sites.luau)
local Kit = require("../src/shared/FindSites")
local Catalog = require("../src/shared/NarrativeCatalog")
local O = require("../src/shared/Overworld")

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end

local MATERIALS = { Rock = true, Slate = true, Snow = true, Glacier = true, Basalt = true, Granite = true, Ice = true, Wood = true, Metal = true,
	Fabric = true, WoodPlanks = true, Salt = true, Sand = true, Sandstone = true }

local sitesById = {}
for _, site in Kit.Sites do
	check("site " .. site.Id .. " is listed once", sitesById[site.Id] == nil)
	sitesById[site.Id] = site
end
for id in Catalog.Finds do
	check("find " .. id .. " has a site", sitesById[id] ~= nil)
end
local pois = {}
for _, p in O.POIs do pois[p.Id] = true end
for _, site in Kit.Sites do
	local find = Catalog.Finds[site.Id]
	check(site.Id .. " is a catalogued find", find ~= nil)
	check(site.Id .. " is neither a POI nor a landmark", not pois[site.Id] and O.Landmarks[site.Id] == nil)
	check(site.Id .. " is in its find's region", find == nil or find.Region == site.Region)
	local h = O.heightAt(site.X, site.Z)
	check(string.format("%s stands at the ground's height (%.2f vs %.2f)", site.Id, site.Y, h), math.abs(h - site.Y) <= 0.25)
	-- the floor stands on the highest written ground under the site's footing (3 studs round)
	local top = -math.huge
	for dx = -3, 3, 1.5 do
		for dz = -3, 3, 1.5 do top = math.max(top, O.heightAt(site.X + dx, site.Z + dz)) end
	end
	check(string.format("%s's floor sits on the written ground (%.2f vs %.2f)", site.Id, site.Floor, top + Kit.FloorLift + Kit.FloorPad),
		math.abs(site.Floor - (top + Kit.FloorLift + Kit.FloorPad)) <= 0.3)
	check(site.Id .. " keeps its card budget", #site.Parts <= Kit.MaxParts)
	local seen, prop, rowsOk = {}, false, true
	for _, row in site.Parts do
		rowsOk = rowsOk and Kit.Colors[row.Color] ~= nil and MATERIALS[row.Material] == true and #row.Size == 3 and #row.At == 3
		rowsOk = rowsOk and (row.On == nil or seen[row.On] == true)
		if row.Name == site.Prop and row.Role == "Prop" then prop = true end
		seen[row.Name] = true
	end
	check(site.Id .. "'s rows use known colours and materials, and On only names earlier rows", rowsOk)
	check(site.Id .. " has its prop", prop)
end

-- the ossuary lookout: on the lookout ledge, 3 or more studs inside its edges
local lookout = sitesById.OssuaryLookout
local ledge
for _, p in O.TerrainDef.Frostmere.Pads do if p.Id == "LookoutLedge" then ledge = p end end
check("the lookout ledge exists", ledge ~= nil)
if lookout and ledge then
	check("the slate stands on the lookout ledge", math.abs(lookout.X - ledge.X) <= ledge.HX - 3 and math.abs(lookout.Z - ledge.Z) <= ledge.HZ - 3
		and lookout.Y == ledge.Y)
end

-- Expansion's models (orchestrator, 18 Dec): ids keyed by real sites only; the server swaps one in, parts as the anchor.
local modelsOk = type(Kit.Models) == "table"
for id, asset in Kit.Models do
	local known = false
	for _, site in Kit.Sites do if site.Id == id then known = true end end
	local function idOk(v) return type(v) == "string" and string.match(v, "^rbxassetid://%d+$") ~= nil end
	local shapeOk = idOk(asset)
	if type(asset) == "table" then -- a GLB split for the 20 MB upload limit: one {Id, Center} per part (Center = the part's bounding-box centre in the site frame)
		shapeOk = #asset >= 2
		for _, entry in asset do
			local c = type(entry) == "table" and entry.Center
			if not (type(entry) == "table" and idOk(entry.Id) and type(c) == "table" and #c == 3) then shapeOk = false; continue end
			for _, v in c do if type(v) ~= "number" or math.abs(v) > 5 then shapeOk = false end end
		end
	end
	if not known or not shapeOk then modelsOk = false end
end
check("find model ids name real sites as rbxassetid://<n>, or a split list of {Id, Center}", modelsOk)
check("the slate stands as its two split parts (rock, slate)", type(Kit.Models.OssuaryLookout) == "table" and #(Kit.Models.OssuaryLookout :: any) == 2)

print(string.format("find sites: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("find site checks failed")
end

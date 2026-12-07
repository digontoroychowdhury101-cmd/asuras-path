--!nonstrict
-- Direction words in the court objective lines (open-world reference R9; canon map C13).
-- Each compass word in a court line's Title and Detail must lie within 45 degrees of the leg it describes. The bearing
-- comes from SakuraCompass.bearing (north is world -Z) and the route points in Overworld. Arena code and the court notes
-- call +Z north (ArenaFaces, BossArenas, the Twins notes in Overworld); the Twins card took its "north" from them. A new
-- court line needs its legs here, one per compass word, in the order the words appear ("north-east" counts as two).
-- Run from the project root: python3 tools/lune_compat.py tools/test_direction_words.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local Overworld = require("../src/shared/Overworld")

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
	end
end

-- The compass, loaded as test_compass_bearing loads it.
local COMPASS = "src/client/Controllers/SakuraCompass.luau"
local Compass = luau.load(fs.readFile(COMPASS), { debugName = COMPASS, environment = {
	game = { GetService = function() return {} end },
	script = { Parent = { WaitForChild = function() return { Colors = {} } end } },
	require = function(m) return m end,
	Vector2 = roblox.Vector2,
} })()

-- The court lines: a local table in Objectives.luau, cut from its source.
local OBJECTIVES = "src/shared/Objectives.luau"
local source = fs.readFile(OBJECTIVES)
local head = string.find(source, "local COURT_LINES", 1, true)
local open = if head then string.find(source, "= {", head, true) else nil
local close = if open then string.find(source, "\n}", open, true) else nil
check("Objectives keeps its court lines in one COURT_LINES table", close ~= nil)
local Lines = if open and close then luau.load("return " .. string.sub(source, open + 2, close + 1), { debugName = "COURT_LINES" })() else {}

local SECTORS = { north = 0, east = 90, south = 180, west = 270 }
-- The compass words of a text in order; "eastern", "northward" and "northwards" count as their stem.
local function compassWords(text: string): { string }
	local found = {}
	for word in string.gmatch(string.lower(text), "%a+") do
		for stem in SECTORS do
			if word == stem or word == stem .. "ern" or word == stem .. "ward" or word == stem .. "wards" then
				table.insert(found, stem)
			end
		end
	end
	return found
end

local function flat(p): { X: number, Z: number }
	return { X = p.X, Z = p.Z }
end
local function node(id: string): { X: number, Z: number }
	local found = Overworld.Nodes[id]
	check("route node " .. id .. " exists", found ~= nil)
	return if found then flat(found.Position) else { X = 0, Z = 0 }
end
-- The corner of a court's grounds nearest a point: where a walk along its wall starts.
local function nearestCorner(court, p): { X: number, Z: number }
	local grounds = court.Gate.Grounds
	local best, bestDistance = { X = 0, Z = 0 }, math.huge
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local corner = { X = grounds.Center.X + sx * grounds.Size.X / 2, Z = grounds.Center.Z + sz * grounds.Size.Z / 2 }
			local distance = math.sqrt((corner.X - p.X) ^ 2 + (corner.Z - p.Z) ^ 2)
			if distance < bestDistance then
				best, bestDistance = corner, distance
			end
		end
	end
	return best
end

-- Each court line's legs in the order its compass words appear: { word, the leg, from, to } in world X and Z.
local Legs = {
	TwinSentinels = function(court)
		local shrine = node("Altar_BambooShrine")
		local corner = nearestCorner(court, shrine)
		return {
			{ "east", "the Bellwood's centre to the court", flat(Overworld.Regions.Forest.Bounds.Center), flat(court.Arena.Center) },
			{ "east", "the Bamboo Shrine to the court's corner nearest it", shrine, corner },
			{ "south", "that corner to the gate", corner, flat(court.Gate.Outside) },
			{ "west", "the court's centre to the wall the walk follows", flat(court.Arena.Center), { X = corner.X, Z = court.Arena.Center.Z } },
		}
	end,
	AzureWyrm = function(court)
		return {
			{ "east", "the Ash Colosseum summit to the Storm Crown", flat(Overworld.Landmarks[Overworld.SummitId].Position), flat(court.Arena.Center) },
			{ "north", "the viewpoint to the crown's gate", node("M3_Viewpoint"), flat(court.Gate.Outside) },
		}
	end,
	SovereignWu = function(court)
		return {
			{ "south", "the Caravan Descent to the observatory shelf", node("B1_CaravanDescent"), node("G11_ObservatoryShelf") },
			{ "east", "the shelf up the stair to the gate", node("G11_ObservatoryShelf"), flat(court.Gate.Outside) },
			{ "west", "the observatory's centre to its door", flat(court.Arena.Center), flat(court.Gate.Placement) },
		}
	end,
}

-- What is wrong with one court line against its legs; empty when every word holds.
local function problems(line, legs): { string }
	local out = {}
	local words = compassWords(line.Title .. " · " .. line.Detail)
	if #words ~= #legs then
		table.insert(out, string.format("%d compass words, %d legs", #words, #legs))
	end
	for i, leg in legs do
		local word, what, from, to = leg[1], leg[2], leg[3], leg[4]
		local said = words[i]
		if said ~= word then
			table.insert(out, string.format("word %d says %s where the leg (%s) is %s", i, tostring(said), what, word))
		end
		local bearing = Compass.bearing(to.X - from.X, to.Z - from.Z)
		if math.abs(Compass.offset(SECTORS[said or word], bearing)) >= 45 then
			table.insert(out, string.format("%s runs at %.1f degrees, not %s", what, bearing, said or word))
		end
	end
	return out
end

local courts = 0
for id, line in Lines do
	courts += 1
	local court = Overworld.Courts[id]
	local make = Legs[id]
	check(id .. ": a court in Overworld.Courts", court ~= nil)
	check(id .. ": its legs are in this test, one per compass word", make ~= nil)
	if court and make then
		local found = problems(line, make(court))
		check(id .. ": every compass word matches its leg", #found == 0, table.concat(found, "; "))
	end
end
check("the live court lines are read", courts >= 3, courts)
for id in Legs do
	check(id .. ": still has a court line", Lines[id] ~= nil)
end

-- The guard holds: the Twins line as it read before 8 December ("then north along the court's west wall") fails.
local twins = Lines.TwinSentinels
if twins then
	local old = { Title = twins.Title, Detail = (string.gsub(twins.Detail, "then south along", "then north along")) }
	check("the test copy takes the old wording", old.Detail ~= twins.Detail)
	check("the old Twins line fails", #problems(old, Legs.TwinSentinels(Overworld.Courts.TwinSentinels)) > 0)
end
check("stems and compounds count", table.concat(compassWords("North-east of the eastern gate, go northwards"), ",") == "north,east,east,north")

print(string.format("direction words: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("direction words regression failed")
end

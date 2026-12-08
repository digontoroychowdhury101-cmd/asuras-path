--!nonstrict
-- Direction words the player reads or hears (open-world reference R9; canon map C13).
-- Each compass word must lie within 45 degrees of the leg it describes. The bearing comes from SakuraCompass.bearing
-- (north is world -Z) and the places the line names. Arena code and the court notes call +Z north (ArenaFaces,
-- BossArenas, the Twins notes in Overworld); the Twins card took its "north" from them.
-- Part 1, the court cards: a new court line needs its legs here, one per compass word, in the order the words appear
-- ("north-east" counts as two).
-- Part 2, every other line: the modules that hold the cards, route labels, clue boards and the lines of Lin, Gao, the
-- Hermit, the Qasr Melh townsfolk and the witness birds are scanned for string literals with a compass word. Each one
-- must contain a phrase registered in PHRASES with its legs. Placement notes (Why = "...") never reach the player and
-- are skipped. The Hermit's crew rumours build their words from coordinates, so every crew site's rumour is checked.
-- Run from the project root: python3 tools/lune_compat.py tools/test_direction_words.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local Overworld = require("../src/shared/Overworld")
local World = require("../src/shared/WorldDefinitions")
local EasterEggs = require("../src/shared/EasterEggs")
local Crews = require("../src/shared/RobberCrews")
local Waystones = require("../src/shared/WaystoneSigns")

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

-- What is wrong with a text against its legs; empty when every word holds.
local function problemsIn(text: string, legs): { string }
	local out = {}
	local words = compassWords(text)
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
local function problems(line, legs): { string }
	return problemsIn(line.Title .. " · " .. line.Detail, legs)
end

---------------------------------------------------------------------------------------------------------------------
-- Part 1: the court cards
---------------------------------------------------------------------------------------------------------------------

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

---------------------------------------------------------------------------------------------------------------------
-- Part 2: every other line
---------------------------------------------------------------------------------------------------------------------

-- The Sanctuary, where the cards send a new player to Gao, the rival and the gate. The bonfire burns at the plaza
-- centre (SanctuaryCourtyard) on a plaza frame that is not turned (SanctuaryService). SanctuaryAscent stands the gate
-- Start + Steps * Run + Gate studs along the frame's -Z, and SanctuaryService passes Start = STAIR_START (the plaza
-- radius less a stud or so) and Gate = ARCH_OFFSET. These are read from the builders, as test_rest_dialogue reads
-- SMITH_RADIUS, so moving the gate, the bonfire or the duel court fails here until the lines are checked again.
local SANCTUARY = World.Sanctuary
local service = fs.readFile("src/server/Services/SanctuaryService.luau")
local ascent = fs.readFile("src/server/Services/SanctuaryAscent.luau")
local courtyard = fs.readFile("src/server/Services/SanctuaryCourtyard.luau")
check("the plaza frame is not turned", string.match(service, "local origin = CFrame%.new%(ORIGIN%)%s*\n") ~= nil)
check("the bonfire burns at the plaza centre", string.find(courtyard, "Bonfire.Build(group, origin * CFrame.new(0, TOP + 0.03, 0))", 1, true) ~= nil
	and string.find(service, "Courtyard.Build(sanctuary, origin,", 1, true) ~= nil)
local short = tonumber(string.match(service, "local STAIR_START = R %- ([%d%.]+)"))
local arch = tonumber(string.match(service, "local ARCH_OFFSET = ([%d%.]+)"))
check("SanctuaryService names the stair start and the arch depth", short ~= nil and arch ~= nil
	and string.find(service, "local R = LAYOUT.PlazaRadius", 1, true) ~= nil
	and string.find(service, "Start = STAIR_START", 1, true) ~= nil and string.find(service, "Gate = ARCH_OFFSET", 1, true) ~= nil)
check("SanctuaryAscent stands the gate along the plaza's -Z",
	string.find(ascent, "local floor = origin * CFrame.new(0, s.Steps * s.Rise, -(s.Start + s.Steps * s.Run + s.Gate))", 1, true) ~= nil)
check("the duel court stands on the Promenade", string.find(service, "DuelCourt.Build(sanctuary, CFrame.new(PROMENADE)", 1, true) ~= nil)
local BONFIRE = flat(SANCTUARY.Origin)
local GATE = { X = BONFIRE.X, Z = BONFIRE.Z - ((SANCTUARY.PlazaRadius - (short or 1)) + SANCTUARY.StairSteps * SANCTUARY.StairRun + (arch or 0)) }
-- Where the forge card's marker points: Objectives' SMITH, read from its source (requiring Objectives needs a Vector3
-- for EndingRules that this runner does not give a required module).
local sx, sz = string.match(source, "local SMITH = Vector3%.new%(([%-%d%.]+), [%-%d%.]+, ([%-%d%.]+)%)")
check("Objectives names the forge card's marker point", sx ~= nil and sz ~= nil)
local FORGE = { X = tonumber(sx) or 0, Z = tonumber(sz) or 0 }
local BALCONY = flat(SANCTUARY.Promenade)

-- The Amberfall shrine board and the censer stands its rule names.
local board, stands
for _, egg in EasterEggs.Eggs do
	if egg.Clue and string.find(string.lower(egg.Clue.Line), "north rim stands", 1, true) then
		board, stands = flat(egg.Clue.Site), flat(egg.Site)
	end
end
check("the shrine board with the rim stands' rule is found", board ~= nil and stands ~= nil)

-- Every phrase with a compass word that a scanned module may use, with its legs. A new line with a compass word
-- needs its phrase here.
local PHRASES = {
	{ Phrase = "northern gate", Legs = { { "north", "the bonfire to the Ascension gate", BONFIRE, GATE } } },
	{ Phrase = "west of the bonfire", Legs = { { "west", "the bonfire to Gao's forge", BONFIRE, FORGE } } },
	{ Phrase = "east balcony", Legs = { { "east", "the bonfire to the duel court on the Promenade", BONFIRE, BALCONY } } },
	{ Phrase = "north rim stands", Legs = { { "north", "the shrine board to the rim stands", board or BONFIRE, stands or BONFIRE } } },
}
-- The waystone arms (WaystoneSigns): each arm's whole line is its phrase, and its leg is its Overworld edge, read
-- from the first node to the second. The word is the line's own, so the bearing check below is what holds it.
local function edgeOf(key: string)
	local a, b = string.match(key, "^(.-)>(.+)$")
	for _, e in Overworld.Edges do
		if (e.A == a and e.B == b) or (e.A == b and e.B == a) then
			return a, b
		end
	end
	return nil, nil
end
local arms = 0
for signId, sign in Waystones.Signs do
	for _, arm in sign.Arms do
		arms += 1
		local a, b = edgeOf(arm.Leg)
		local words = compassWords(arm.Text)
		check(string.format("%s.%s: its leg %s is an Overworld edge", signId, arm.Arm, arm.Leg), a ~= nil)
		check(string.format("%s.%s: one compass word", signId, arm.Arm), #words == 1, arm.Text)
		if a and b and #words == 1 then
			table.insert(PHRASES, { Phrase = string.lower(arm.Text), Legs = { { words[1], signId .. "." .. arm.Arm .. " " .. arm.Leg, node(a), node(b) } } })
		end
	end
end
check("the Gate Terrace waystone's two arms are read", arms >= 2, arms)
-- The line at the Twins' barred door (SealedGateCue) points from the door's outside stand to the Bellwood temple's upper
-- hall, where the Abbot's card sends the player (Overworld.shenLake().Relic, Objectives' BOSS_APPROACH).
do
	local stand = Overworld.Courts.TwinSentinels.Gate.Outside
	local relic = Overworld.shenLake().Relic
	check("the Bellwood temple's relic has a place", relic ~= nil and relic.X ~= nil)
	table.insert(PHRASES, { Phrase = "in the bellwood, back to the west", Legs = {
		{ "west", "the Twins' door to the Bellwood temple", flat(stand), if relic then flat(relic) else flat(stand) } } })
end
do -- teeth: the high arm called South fails against its leg
	local a, b = edgeOf("S1_GateTerrace>S1_HeadwaterGorge")
	check("the waystone check has teeth: the gorge arm called South fails", a ~= nil and b ~= nil
		and #problemsIn("South · the Headwater Gorge", { { "south", "the gorge leg", node(a :: string), node(b :: string) } }) > 0)
end
for _, entry in PHRASES do
	local found = problemsIn(entry.Phrase, entry.Legs)
	check(string.format('"%s": every compass word matches its leg', entry.Phrase), #found == 0, table.concat(found, "; "))
end
check('the forge check has teeth: "east of the bonfire" fails', #problemsIn("his forge is east of the bonfire", PHRASES[2].Legs) > 0)

-- String literals in a Luau source, with their lines and offsets. Comments are skipped.
local function literals(text: string): { { Text: string, Line: number, At: number } }
	local out = {}
	local i, n, line = 1, #text, 1
	while i <= n do
		local c = string.sub(text, i, i)
		if c == "\n" then
			line += 1
			i += 1
		elseif string.sub(text, i, i + 1) == "--" then
			local level = string.match(text, "^%-%-%[(=*)%[", i)
			local stop
			if level then
				local _, e = string.find(text, "]" .. level .. "]", i, true)
				stop = e or n
			else
				stop = (string.find(text, "\n", i, true) or (n + 1)) - 1
			end
			for _ in string.gmatch(string.sub(text, i, stop), "\n") do
				line += 1
			end
			i = stop + 1
		elseif c == '"' or c == "'" or c == "`" then
			local j, buffer = i + 1, {}
			while j <= n do
				local d = string.sub(text, j, j)
				if d == "\\" then
					table.insert(buffer, string.sub(text, j + 1, j + 1))
					j += 2
				elseif d == c or d == "\n" then
					break
				else
					table.insert(buffer, d)
					j += 1
				end
			end
			table.insert(out, { Text = table.concat(buffer), Line = line, At = i })
			i = if string.sub(text, j, j) == c then j + 1 else j
		elseif string.match(text, "^%[=*%[", i) then
			local level = string.match(text, "^%[(=*)%[", i)
			local _, e = string.find(text, "]" .. level .. "]", i, true)
			e = e or n
			local body = string.sub(text, i + #level + 2, e - #level - 2)
			table.insert(out, { Text = body, Line = line, At = i })
			for _ in string.gmatch(body, "\n") do
				line += 1
			end
			i = e + 1
		else
			i += 1
		end
	end
	return out
end

-- The modules whose strings reach the player as directions.
local TEXT = {
	OBJECTIVES, -- the cards (the court lines are Part 1's)
	"src/shared/RouteGuide.luau", -- route labels
	"src/shared/QuestRules.luau",
	"src/shared/NarrativeCatalog.luau", -- Lin, Gao, the Hermit, the carvings and tablets
	"src/shared/HearthScene.luau", -- Lin and Gao at the Hearth
	"src/shared/DialogueRules.luau",
	"src/shared/TownsfolkData.luau", -- the Qasr Melh townsfolk
	"src/shared/WitnessBirds.luau",
	"src/shared/RobberCrews.luau", -- the Hermit's crew rumours
	"src/shared/EasterEggs.luau", -- clue boards
	"src/shared/OddCorners.luau", -- clue notices and prompts
	"src/shared/ForecourtCue.luau", -- the Chapter Gravedigger's call to kneel
	"src/shared/WaystoneSigns.luau", -- the fingerpost arms at the Gate Terrace
	"src/shared/SealedGateCue.luau", -- the line at the Twins' barred door
}
-- RobberCrews.rumourText's axis words, checked against every crew site below.
local AXIS_WORDS = { ["src/shared/RobberCrews.luau"] = { east = true, west = true, south = true, north = true } }

local seen = {}
-- The literals of one source with a compass word that no registered phrase covers.
local function unregistered(path: string, text: string, skipFrom: number?, skipTo: number?): { string }
	local out = {}
	for _, literal in literals(text) do
		local words = compassWords(literal.Text)
		local skip = (skipFrom ~= nil and skipTo ~= nil and literal.At >= skipFrom and literal.At <= skipTo)
			or string.match(string.sub(text, math.max(1, literal.At - 40), literal.At - 1), "Why%s*=%s*$") ~= nil
			or (AXIS_WORDS[path] ~= nil and AXIS_WORDS[path][literal.Text] == true)
		if #words > 0 and not skip then
			local covered = 0
			local lower = string.lower(literal.Text)
			for _, entry in PHRASES do
				local from = 1
				while true do
					local s, e = string.find(lower, entry.Phrase, from, true)
					if not s then
						break
					end
					covered += #compassWords(entry.Phrase)
					seen[entry.Phrase] = (seen[entry.Phrase] or 0) + 1
					from = e + 1
				end
			end
			if covered ~= #words then
				table.insert(out, string.format('%s:%d "%s"', path, literal.Line, literal.Text))
			end
		end
	end
	return out
end

for _, path in TEXT do
	local text = fs.readFile(path)
	local found = if path == OBJECTIVES then unregistered(path, text, head, close) else unregistered(path, text)
	check(path .. ": every compass word in its strings has a leg here", #found == 0, table.concat(found, "; "))
end
for _, entry in PHRASES do
	check(string.format('"%s" is still in the game', entry.Phrase), (seen[entry.Phrase] or 0) > 0)
end
local sample = 'local a = "Go west to the gate" -- east of here\nlocal b = { Why = "south of the road" }\nlocal c = "The northern gate"'
local caught = unregistered("sample", sample)
check("the scan has teeth: an unregistered line is caught, a comment and a Why note are not", #caught == 1
	and string.find(caught[1], "Go west", 1, true) ~= nil, table.concat(caught, "; "))

-- The Hermit's crew rumours: "about N studs east and M studs north of <place>", the road point from the named place.
-- Each word gives one axis of that offset, so its leg runs along that axis alone.
local function rumourProblems(text: string, site): number
	local bad = 0
	local ref = { X = site.Ref.X, Z = site.Ref.Z }
	for _, word in compassWords(text) do
		local to = if word == "east" or word == "west" then { X = site.Approach[1], Z = ref.Z } else { X = ref.X, Z = site.Approach[2] }
		local bearing = Compass.bearing(to.X - ref.X, to.Z - ref.Z)
		if math.abs(Compass.offset(SECTORS[word], bearing)) >= 45 then
			bad += 1
		end
	end
	return bad
end
local sites, firstSite, firstText = 0, nil, nil
for _, region in Crews.Regions do
	for _, site in region.Sites do
		sites += 1
		local text = Crews.rumourText(region, site)
		firstSite, firstText = firstSite or site, firstText or text
		check(site.Id .. ": the rumour gives a compass direction", #compassWords(text) >= 1, text)
		check(site.Id .. ": every compass word in the rumour holds", rumourProblems(text, site) == 0, text)
	end
end
check("every crew site's rumour is read", sites >= 4, sites)
if firstSite and firstText then
	-- The rumour as it would read with +Z called north.
	local flipped = string.gsub(string.gsub(string.gsub(firstText, "south", "@"), "north", "south"), "@", "north")
	check("the rumour check has teeth: +Z called north fails", rumourProblems(flipped, firstSite) > 0, flipped)
end

print(string.format("direction words: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("direction words regression failed")
end

--!nonstrict
-- Expansion card M5-02, "A hearth scene: Lin and Gao after the first sovereign" (DESIGN.md EX-23, template T5). The
-- offline half of its acceptance:
--   1. the gate: the real WorldService hearth step starts the scene only for a session holding one of the six
--      sovereigns' defeat flags (NarrativeCatalog.Sovereigns, the session's Bosses), standing near Lin or Gao, that has
--      not seen it; it saves the scene's discovery once through the real ReadFind and ProfileStore (pays nothing, schema
--      4) and only then tells that player's client, through a read-only player attribute; a seen scene never starts;
--   2. the lines: a fixed list of 6 to 10 short lines, Lin and Gao in turn, under 45 seconds with every gap, held long
--      enough to read, with no em dash, gore or word about the seventh vow; no dialogue node or choice is touched;
--   3. the client: the real HearthScene LocalScript code plays the lines in speech bubbles over the two speakers, logs
--      one line when it starts and one on a skip, and any key or tap skips it; nothing in it flashes;
--   4. the Play probe is tools/probes/m5_02_hearth.luau.
-- Run from the project root: python3 tools/lune_compat.py tools/test_hearth_scene.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Catalog = require("../src/shared/NarrativeCatalog")
local Kit = require("../src/shared/HearthScene")
local Store = require("../src/server/ProfileStore")
local Profiles = require("../src/shared/ProfileSchema")
local Vector3 = roblox.Vector3

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end
local function read(path: string): string
	return (fs.readFile(path):gsub("\r\n", "\n"))
end
local function has(source: string, text: string): boolean
	return string.find(source, text, 1, true) ~= nil
end
local function body(source: string, head: string): string
	local first = assert(string.find(source, head, 1, true), head)
	local after = assert(string.find(source, "\nend\n", first, true))
	return string.sub(source, first, after + 4)
end

-------------------------------------------------------------------------------------------------
-- 1. The data: one scene, its id, its speakers and its lines
-------------------------------------------------------------------------------------------------
check("the kit is frozen", table.isfrozen(Kit) and table.isfrozen(Kit.Lines) and table.isfrozen(Kit.Speakers))
check("the discovery id is a store identifier", type(Kit.Id) == "string" and string.match(Kit.Id, "^[%w_]+$") ~= nil and #Kit.Id <= 40, Kit.Id)
check("the discovery id is new: no POI, landmark or lore tablet uses it", Catalog.Lore[Kit.Id] == nil and not has(read("src/shared/Overworld.luau"), "\"" .. Kit.Id .. "\""))
check("the attribute is a new, read-only name", Kit.Attribute == "AsuraHearthScene")
local WorldMap = require("../src/shared/WorldMap")
check("the discovery reads as plain words on the Discovered banner", Kit.Id == "ByTheFire" and WorldMap.placeName(Kit.Id) == "By The Fire",
	WorldMap.placeName(Kit.Id))
check("the log tag", Kit.LogTag == "[HearthScene]" and Kit.Name == "LinGao")
check("the sovereigns are the catalog's six", Kit.Sovereigns == Catalog.Sovereigns and #Kit.Sovereigns == 6)
for _, key in { "Lin", "Gao" } do
	local who, npc = Kit.Speakers[key], Catalog.NPCs[key]
	check(key .. ": a speaker standing where the catalog puts the NPC", who ~= nil and npc ~= nil and who.Npc == key
		and who.X == npc.X and who.Y == npc.Y and who.Z == npc.Z)
	check(key .. ": a short label", type(who.Label) == "string" and #who.Label > 0 and #who.Label <= 12)
end

-- The lines.
local lines = Kit.Lines
check("6 to 10 lines", #lines >= 6 and #lines <= 10, #lines)
check("Lin speaks first, then they take turns", lines[1].Speaker == "Lin" and (function()
	for i = 2, #lines do
		if lines[i].Speaker == lines[i - 1].Speaker then return false end
	end
	return true
end)())
check("each speaks at least three times", (function()
	local count = { Lin = 0, Gao = 0 }
	for _, line in lines do count[line.Speaker] = (count[line.Speaker] or 0) + 1 end
	return count.Lin >= 3 and count.Gao >= 3 and count.Lin + count.Gao == #lines
end)())
local banned = { "—", "–", "disciple", "tea", "knelt", "blood", "gore", "flesh", "gut", "entrail", "corpse", "seventh", "seven", "delve", "journey", "testament",
	"tapestry", "unlock", "embark", "realm", "ok", "okay", "lol", "guys", "dude", "cool", "vibe", "hey" }
local totalWords = 0
for i, line in lines do
	local id = "line " .. i
	local words = Kit.words(line.Text)
	totalWords += words
	check(id .. ": a speaker", Kit.Speakers[line.Speaker] ~= nil, line.Speaker)
	check(id .. ": short (4 to 16 words)", words >= 4 and words <= 16, words)
	check(id .. ": plain text (no markup, ends a sentence)", not has(line.Text, "<") and string.match(line.Text, "[%.%?!]$") ~= nil, line.Text)
	local lower = string.lower(line.Text)
	for _, word in banned do
		local hit = if #word <= 4 then string.find(" " .. lower:gsub("[%p]", " ") .. " ", " " .. word .. " ", 1, true) ~= nil
			else string.find(lower, word, 1, true) ~= nil
		check(id .. ": no '" .. word .. "'", not hit, line.Text)
	end
	check(id .. ": no exclamation or shouted caps", not has(line.Text, "!") and string.match(line.Text, "%u%u%u") == nil, line.Text)
	check(id .. ": held long enough to read (3 words a second at most)", Kit.hold(line.Text) >= words / Kit.ReadRate
		and Kit.ReadRate <= 3, string.format("%.2f s for %d words", Kit.hold(line.Text), words))
	check(id .. ": held no longer than it needs", Kit.hold(line.Text) <= 6)
end
check("the lines are distinct", (function()
	local seen = {}
	for _, line in lines do
		if seen[line.Text] then return false end
		seen[line.Text] = true
	end
	return true
end)())

-- The length cap, from the timeline itself.
local total = Kit.total()
local summed = Kit.Lead
for i, line in lines do
	summed += Kit.hold(line.Text) + (if i < #lines then Kit.Gap else 0)
end
check("the whole scene, gaps included, is under 45 seconds", total < 45 and Kit.MaxSeconds == 45 and math.abs(total - summed) < 1e-9,
	string.format("%.2f s", total))
check("a lead before the first line and a breath between lines", Kit.Lead >= 0.5 and Kit.Lead <= 2 and Kit.Gap >= 0.3 and Kit.Gap <= 1)
check("the timeline: nothing in the lead, each line in its slot, a gap between, done at the end", (function()
	if Kit.lineAt(0) ~= 0 or Kit.lineAt(Kit.Lead - 0.01) ~= 0 then return false end
	local t = Kit.Lead
	for i, line in lines do
		if Kit.lineAt(t + 0.01) ~= i or Kit.lineAt(t + Kit.hold(line.Text) - 0.01) ~= i then return false end
		t += Kit.hold(line.Text)
		if i < #lines then
			if Kit.lineAt(t + Kit.Gap / 2) ~= 0 then return false end
			t += Kit.Gap
		end
	end
	return Kit.lineAt(t) == -1 and Kit.lineAt(t + 100) == -1
end)())

-- The dialogue tree is untouched: the scene's text appears in no node, and no node mentions the scene.
check("no dialogue node carries a scene line", (function()
	for _, npc in Catalog.NPCs do
		for _, node in npc.Nodes do
			for _, line in lines do
				if node.Text == line.Text then return false end
			end
		end
	end
	return true
end)())
local catalogSource = read("src/shared/NarrativeCatalog.luau")
check("NarrativeCatalog does not know the scene", not has(catalogSource, "Hearth") and not has(catalogSource, Kit.Id))

-------------------------------------------------------------------------------------------------
-- 2. The gate (pure)
-------------------------------------------------------------------------------------------------
local LIN, GAO = Kit.Speakers.Lin, Kit.Speakers.Gao
local function set(list: { string }): { [string]: boolean }
	local out = {}
	for _, id in list do out[id] = true end
	return out
end
check("felled: no flag, no sovereign", Kit.felled({}) == false and Kit.felled(set({ "HollowBellWarden" })) == false
	and Kit.felled({ GrandmasterShen = false }) == false)
for _, id in Catalog.Sovereigns do
	check("felled: " .. id .. " alone opens it", Kit.felled(set({ id })) == true)
end
check("near: beside Lin, beside Gao, between them at the bonfire spawn", Kit.near(LIN.X + 3, LIN.Y, LIN.Z + 3)
	and Kit.near(GAO.X, GAO.Y, GAO.Z - 4) and Kit.near(0, 603, 920))
check("near: not across the plaza, not on the overworld below", not Kit.near(LIN.X + Kit.Near + 1, LIN.Y, LIN.Z)
	and not Kit.near(LIN.X, 20, LIN.Z) and not Kit.near(-39, 603, 960))
check("the reach is a short walk", Kit.Near >= 16 and Kit.Near <= 30 and Kit.Leave >= 120)
local flag = set({ "VenerableBaize" })
check("due: no sovereign flag, no scene", Kit.due({}, {}, LIN.X, LIN.Y, LIN.Z) == false)
check("due: a flag and not seen, near: the scene", Kit.due(flag, {}, LIN.X, LIN.Y, LIN.Z) == true)
check("due: seen, no scene", Kit.due(flag, set({ Kit.Id }), LIN.X, LIN.Y, LIN.Z) == false)
check("due: a flag but far, no scene", Kit.due(flag, {}, 400, 3, 400) == false)

-------------------------------------------------------------------------------------------------
-- 3. The server: the real WorldService hearth step and the real ReadFind against the real ProfileStore
-------------------------------------------------------------------------------------------------
local world = read("src/server/Services/WorldService.luau")
local A, B = 5201, 5202
local data: { [string]: any } = {}
local recorded, enqueued = 0, 0
local db = { UpdateAsync = function(_self: any, key: string, fn: (any) -> any): any
	local updated = fn(Store.Copy(data[key])); if updated then data[key] = Store.Copy(updated) end; return Store.Copy(updated)
end }
local store = Store.new(db, Profiles, { owner = "hearth", now = function() return 1000 end, wait = function() end, attempts = 1, leaseSeconds = 180 })
assert(store:Load(A))
assert(store:Load(B))
local sessions: { [number]: any } = {}
local function publishDiscoveries(s: any)
	local ids = {}
	for id in s.Discoveries do table.insert(ids, id) end
	table.sort(ids)
	s.Player:SetAttribute("AsuraDiscoveries", table.concat(ids, ","))
end
local function fakePlayer()
	local attributes = {}
	return { Attributes = attributes, SetAttribute = function(_, k, v) attributes[k] = v end, GetAttribute = function(_, k) return attributes[k] end }
end
local function join(userId: number, bosses: { [string]: boolean })
	local record = store:Souls(userId)
	local s = { UserId = userId, Player = fakePlayer(), Leaving = false, Unbanked = 0, Fight = nil, Bosses = bosses,
		Minibosses = table.clone(record.world.minibosses or {}), Discoveries = table.clone(record.world.discoveries or {}) }
	sessions[userId] = s
	return s
end
local WorldStub = {}
do
	local first = assert(string.find(world, "function WorldService.ReadFind(", 1, true))
	local after = assert(string.find(world, "\nend\n", first, true))
	local env = {
		WorldService = WorldStub, sessions = sessions, publishDiscoveries = publishDiscoveries,
		enqueue = function(_s, label, run)
			enqueued += 1
			check("the save is a discovery", label == "Discovery", label)
			local ok = run({ RecordDiscovery = function(_, ...)
				local a, b, c = store:RecordDiscovery(...)
				if c then recorded += 1 end
				return a, b, c
			end })
			assert(ok)
		end,
	}
	luau.load(string.sub(world, first, after + 4), { environment = env })()
	check("ReadFind pays nothing", not has(string.sub(world, first, after), "Unbanked") and not has(string.sub(world, first, after), "Essence"))
end
local hearthText = body(world, "local function hearth(")
local hearth = luau.load(hearthText .. "\nreturn hearth", { environment = setmetatable({ Hearth = Kit, WorldService = WorldStub }, { __index = _G }) })()
check("the hearth step saves only through ReadFind (no store, no Essence, no remote)", has(hearthText, "WorldService.ReadFind(s.UserId, Hearth.Id)")
	and not has(hearthText, "enqueue") and not has(hearthText, "Unbanked") and not has(hearthText, "Remote") and not has(hearthText, "DataStore"))
local function at(x: number, y: number, z: number): any
	return Vector3.new(x, y, z)
end
local nearLin = at(LIN.X + 4, LIN.Y, LIN.Z + 2)
local SPAWN = at(0, 603, 920) -- the Primal Bonfire's spawn (WorldDefinitions, the starting altar): a joining player stands here under the title
local essence = store:Souls(A).essence
local clock = 0
local function sweep(s: any, position: any) -- one pass of WorldService's once-a-second sweep
	clock += 1
	hearth(s, position, clock)
end
-- A player who has begun: first seen at the spawn, then walked to `position` and stood there long enough.
local function arrive(s: any, position: any)
	sweep(s, SPAWN)
	local steps = math.max(1, math.ceil((position - SPAWN).Magnitude / 12)) -- a walk: about 12 studs a sweep
	for i = 1, steps do sweep(s, SPAWN:Lerp(position, i / steps)) end
	for _ = 1, math.ceil(Kit.Settle) do sweep(s, position) end
end
do -- a travel: placed beside Gao from the far side of the world, then standing still, is not a walk
	local s = join(B, { GrandmasterShen = true })
	sweep(s, SPAWN)
	for _ = 1, 10 do sweep(s, at(GAO.X - 3, GAO.Y, GAO.Z + 3)) end
	check("placed beside Gao (a jump), standing still: nothing yet", s.Player.Attributes[Kit.Attribute] == nil and enqueued == 0)
	sessions[B] = nil
end
check("the bonfire spawn is within reach of Lin (the title-screen case is real)", Kit.near(SPAWN.X, SPAWN.Y, SPAWN.Z))
check("the begin rule: a short walk, a few seconds' stay, a teleport is not a walk", Kit.Moved >= 4 and Kit.Moved <= 12
	and Kit.Settle >= 2 and Kit.Settle <= 5 and Kit.Jump >= 30 and Kit.Jump > Kit.Moved
	and Kit.begun(0, 0, Kit.Moved, 0) and not Kit.begun(0, 0, Kit.Moved - 0.5, 0)
	and Kit.placed(0, 0, Kit.Jump + 1, 0) and not Kit.placed(0, 0, Kit.Jump - 1, 0))
do -- the title screen: a returning player with a sovereign flag spawns beside Lin and does not move until the title closes
	local s = join(A, { GrandmasterShen = true })
	for _ = 1, 30 do sweep(s, SPAWN) end
	check("under the title (standing still at the spawn), nothing is saved or told", s.Player.Attributes[Kit.Attribute] == nil
		and not s.Discoveries[Kit.Id] and enqueued == 0)
	for _ = 1, 10 do sweep(s, SPAWN + Vector3.new(2, -2.5, 1)) end
	check("settling onto the ground or a nudge is not a start", s.Player.Attributes[Kit.Attribute] == nil and enqueued == 0)
	sessions[A] = nil
end
do -- placed by the server: a first sighting before the character is moved to its altar does not count as a walk
	local s = join(A, { GrandmasterShen = true })
	sweep(s, at(0, 0, 0))
	for _ = 1, 10 do sweep(s, SPAWN) end
	check("a placement (a jump past Kit.Jump) moves the start point instead of counting as a walk", s.Player.Attributes[Kit.Attribute] == nil
		and enqueued == 0)
	sessions[A] = nil
end
do
	local s = join(A, {})
	arrive(s, nearLin)
	check("no sovereign flag: no attribute, nothing saved", s.Player.Attributes[Kit.Attribute] == nil and not s.Discoveries[Kit.Id]
		and enqueued == 0 and recorded == 0)
	s.Bosses = { HollowBellWarden = true, GrandmasterShen = false }
	for _ = 1, 5 do sweep(s, nearLin) end
	check("a guard's flag or a false sovereign flag is not enough", s.Player.Attributes[Kit.Attribute] == nil and enqueued == 0)
	s.Bosses = { GrandmasterShen = true }
	for _ = 1, 5 do sweep(s, at(LIN.X, LIN.Y + 400, LIN.Z)) end
	check("a flag but far from the hearth: nothing", s.Player.Attributes[Kit.Attribute] == nil and enqueued == 0)
	s.Fight = "Gate_Shen"
	for _ = 1, 5 do sweep(s, nearLin) end
	check("a flag, near, but in a boss fight: nothing yet", s.Player.Attributes[Kit.Attribute] == nil and enqueued == 0)
	s.Fight = nil
	sweep(s, nearLin)
	check("a flag, near, but only just arrived: it waits Kit.Settle seconds", s.Player.Attributes[Kit.Attribute] == nil and enqueued == 0)
	for _ = 1, math.ceil(Kit.Settle) do sweep(s, nearLin) end
	check("a flag, near a while, not seen: the scene is told to this client", s.Player.Attributes[Kit.Attribute] == Kit.Id)
	check("its discovery is saved once, through ReadFind into the profile", s.Discoveries[Kit.Id] == true and enqueued == 1 and recorded == 1
		and store:Souls(A).world.discoveries[Kit.Id] == true)
	check("and published with the other finds", has(s.Player.Attributes.AsuraDiscoveries or "", Kit.Id))
	check("it pays nothing", store:Souls(A).essence == essence and s.Unbanked == 0)
	s.Player.Attributes[Kit.Attribute] = nil
	for _ = 1, 5 do sweep(s, nearLin) end
	check("seen: it never starts again in this session", s.Player.Attributes[Kit.Attribute] == nil and enqueued == 1 and recorded == 1)
	-- A new session from the saved profile: seen, so it never starts.
	local again = join(A, { GrandmasterShen = true })
	arrive(again, at(GAO.X + 2, GAO.Y, GAO.Z))
	check("seen in an earlier session: never again", again.Player.Attributes[Kit.Attribute] == nil and enqueued == 1)
	-- The client cannot open it: the hearth step reads only the session.
	check("the gate reads the session's own flags and finds", has(hearthText, "s.Bosses") and has(hearthText, "s.Discoveries"))
end
do -- a second player: beside Gao's forge
	local s = join(B, { GrandmasterShen = true })
	arrive(s, at(GAO.X - 3, GAO.Y, GAO.Z + 3))
	check("beside Gao, a fresh player's scene starts and saves", s.Player.Attributes[Kit.Attribute] == Kit.Id and recorded == 2
		and store:Souls(B).world.discoveries[Kit.Id] == true)
	check("one player's scene is not another's", sessions[A].Player.Attributes[Kit.Attribute] == nil)
end
do -- a leaving session: ReadFind refuses, the client is not told
	local s = { UserId = 4242, Player = fakePlayer(), Leaving = true, Unbanked = 0, Bosses = { GrandmasterShen = true }, Minibosses = {}, Discoveries = {} }
	sessions[4242] = s
	arrive(s, nearLin)
	check("a leaving session starts nothing", s.Player.Attributes[Kit.Attribute] == nil and recorded == 2)
end
check("the world sweep runs the hearth step for each placed session", has(world, "\t\t\tguarded(s, \"Discovery\", discover, s, position)\n\t\t\tguarded(s, \"Hearth scene\", hearth, s, position, clock)\n"))
check("the session carries the hearth's start point (no new saved field)", has(world, "Hearth: { From: Vector3, Last: Vector3, Begun: boolean, Since: number? }?"))
check("WorldService reads the shared kit", has(world, "local Hearth = require(Shared.Shared.HearthScene)"))
check("the save schema stays at version 4", has(read("src/shared/ProfileSchema.luau"), "local CURRENT_SCHEMA_VERSION = 4\n"))

-------------------------------------------------------------------------------------------------
-- 4. The client: the real HearthScene LocalScript code plays, skips and logs
-------------------------------------------------------------------------------------------------
local clientSource = read("src/client/Controllers/HearthScene.client.luau")
local newScene
do
	local text = body(clientSource, "local function newScene(")
	newScene = luau.load(text .. "\nreturn newScene", { environment = setmetatable({ Kit = Kit }, { __index = _G }) })()
end
do
	local shown: { { string } } = {}
	local current: { string }? = nil
	local said: { string } = {}
	local clears = 0
	local scene = newScene(function(speaker, text)
		current = { speaker, text }
		table.insert(shown, { speaker, text })
	end, function()
		current = nil
		clears += 1
	end, function(line) table.insert(said, line) end)
	check("idle until started", scene.playing() == false and #said == 0)
	scene.start(10)
	check("starting logs one line", #said == 1 and said[1] == "[HearthScene] played LinGao", said[1])
	check("it is playing", scene.playing() == true)
	scene.start(10.5)
	check("a second start while playing does nothing", #said == 1)
	scene.step(10 + Kit.Lead / 2)
	check("nothing shows in the lead", current == nil and #shown == 0)
	-- Walk the timeline in tenths of a second: every line shows once, in order, over its speaker.
	local t = 10
	while scene.playing() and t < 10 + 60 do
		t += 0.1
		scene.step(t)
	end
	check("every line shows once, in order, over its speaker", #shown == #lines and (function()
		for i, line in lines do
			if shown[i][1] ~= line.Speaker or shown[i][2] ~= line.Text then return false end
		end
		return true
	end)(), #shown)
	check("it ends by itself within the cap", not scene.playing() and t - 10 < 45 and t - 10 >= total - 0.11, t - 10)
	check("at the end the bubbles are cleared", current == nil and clears >= #lines)
	check("it logs its end", said[#said] == "[HearthScene] done", said[#said])
	local before = #said
	scene.skip(t + 1)
	check("a skip after the end does nothing", #said == before)
end
do -- the skip
	local current, said = nil, {}
	local scene = newScene(function(speaker, text) current = { speaker, text } end, function() current = nil end,
		function(line) table.insert(said, line) end)
	scene.start(0)
	scene.step(Kit.Lead + 0.2)
	check("the first line is up", current ~= nil and current[1] == "Lin")
	scene.skip(Kit.Lead + 0.3)
	check("a skip ends it at once and clears the bubble", not scene.playing() and current == nil)
	check("a skip logs one line", said[#said] == "[HearthScene] skipped" and #said == 2, said[#said])
	scene.step(Kit.Lead + 5)
	check("nothing shows after a skip", current == nil)
	scene.stop("left", 20)
	check("stopping a stopped scene logs nothing", #said == 2)
end
do -- leaving the hearth ends it quietly
	local current, said = nil, {}
	local scene = newScene(function(speaker, text) current = { speaker, text } end, function() current = nil end,
		function(line) table.insert(said, line) end)
	scene.start(0)
	scene.step(Kit.Lead + 1)
	scene.stop("left", Kit.Lead + 1.1)
	check("walking away ends it and clears the bubble", not scene.playing() and current == nil and said[#said] == "[HearthScene] left")
end
-- What skips: any key, button, click or tap, after a short grace; never a mouse move or a window focus.
check("any key skips", Kit.skips("Keyboard", 2) == true)
check("a tap skips", Kit.skips("Touch", 2) == true)
check("a click skips", Kit.skips("MouseButton1", 2) and Kit.skips("MouseButton2", 2) and Kit.skips("MouseButton3", 2))
check("a gamepad button skips", Kit.skips("Gamepad1", 2) and Kit.skips("Gamepad4", 2))
check("a mouse move, wheel or window focus does not", not Kit.skips("MouseMovement", 2) and not Kit.skips("MouseWheel", 2)
	and not Kit.skips("Focus", 2) and not Kit.skips("TextInput", 2) and not Kit.skips("Gyro", 2))
check("a key already pressed as it starts is not a skip (short grace)", Kit.skips("Keyboard", Kit.Grace - 0.05) == false
	and Kit.Grace > 0 and Kit.Grace <= 1)

-------------------------------------------------------------------------------------------------
-- Wiring and guards
-------------------------------------------------------------------------------------------------
local project = read("default.project.json")
check("default.project.json maps the HearthScene module", has(project, '"HearthScene": {\n            "$path": "src/shared/HearthScene.luau"'))
check("default.project.json maps the HearthScene LocalScript", has(project, '"HearthScene": {\n          "$path": "src/client/Controllers/HearthScene.client.luau"'))
check("the client plays only on the server's attribute", has(clientSource, "player:GetAttribute(Kit.Attribute)")
	and has(clientSource, "GetAttributeChangedSignal(Kit.Attribute)"))
check("the client holds the start while the title screen is up", has(clientSource, "playerGui:FindFirstChild(\"AsuraTitle\")")
	and has(clientSource, "if pending and not scene.playing() and not playerGui:FindFirstChild(\"AsuraTitle\") then"))
check("a bubble whose head streamed out is hung again (head or marker), never left dark", has(clientSource, "local function reanchor()")
	and has(clientSource, "local wanted = anchorOf(Kit.Speakers[key])") and has(clientSource, "gui.Adornee = wanted")
	and has(clientSource, "\n\treanchor()\n"))
check("one marker per speaker at most", has(clientSource, "markers[who.Npc]"))
check("the client reads any key or tap, game-processed or not (a tap on the touch controls still skips)",
	has(clientSource, "UserInputService.InputBegan:Connect(function(input: InputObject)") and has(clientSource, "Kit.skips(input.UserInputType.Name"))
check("the bubbles are this client's own (PlayerGui), over the speakers' heads", has(clientSource, "PlayerGui")
	and has(clientSource, "BillboardGui") and has(clientSource, "\"Head\""))
check("nothing flashes: no tweens, Neon, random, sine, emitters, sounds; the timeline never touches transparency", not has(clientSource, "TweenService")
	and not has(clientSource, "Neon") and not has(clientSource, "math.random") and not has(clientSource, "math.sin")
	and not has(clientSource, "ParticleEmitter") and not has(clientSource, "Instance.new(\"Sound\")")
	and not has(body(clientSource, "local function newScene("), "Transparency") and not has(clientSource, "Instance.new(\"Part\")"))
check("the bubble's look is set once, when it is made (show only swaps text and Enabled)", (function()
	local text = body(clientSource, "local function show(")
	return not has(text, "Transparency") and not has(text, "Color") and not has(text, "Size") and not has(text, "Position")
end)())
check("no remote, no store on the client", not has(clientSource, "RemoteEvent") and not has(clientSource, "RemoteFunction")
	and not has(clientSource, "FireServer") and not has(clientSource, "DataStore"))
check("the client uses the task library and no deprecated waits", not string.find(clientSource, "[^%.%w]wait%(")
	and not string.find(clientSource, "[^%.%w]spawn%(") and not string.find(clientSource, "[^%.%w]delay%("))
check("the client leaves the dialogue UI alone", not has(clientSource, "DialogueView") and not has(clientSource, "DialogueController")
	and not has(clientSource, "HudKit") and not has(clientSource, "UiKit"))
local probe = read("tools/probes/m5_02_hearth.luau")
check("the probe exists and reports through Log, Stage and Done", has(probe, "script:SetAttribute(\"Done\"") and has(probe, "script:SetAttribute(\"Log\"")
	and has(probe, "script:SetAttribute(\"Stage\""))
check("the probe swaps ReadFind for a session-only stand-in and puts everything back", has(probe, "WorldService.ReadFind = realReadFind")
	and has(probe, "s.Discoveries[ID] = hadSeen") and not has(probe, "RecordDiscovery") and not has(probe, "ProfileStore"))

print(string.format("hearth scene: %d lines, %d words, %.1f s; %d passed, %d failed", #lines, totalWords, total, passed, failed))
if failed > 0 then
	process.exit(1)
end

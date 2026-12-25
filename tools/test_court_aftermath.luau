--!nonstrict
-- Canon map, slice 1 (docs/canon/CANON_MAP.md section 5): the Twin Sentinels' court, from the approach to the court
-- after the fight. The offline half of its acceptance:
--   1. data: each court row names a real court, its tablet and its lit braziers in Overworld.courtDressing, and a
--      carving in NarrativeCatalog whose oath line is the carving's own clause and whose second reading keeps the
--      carving's rules (short, nameless, no numbers, no stock words);
--   2. the server: the real WorldService mirrors the felled bosses into the attribute the scene reads, and BossArenas
--      builds the court model where the scene looks for it, with the carving's face, size and colour the copy uses;
--   2b. the approach and the fight: the sealed gate names the office, the card's direction word matches the compass,
--      the survivor's enrage cue carries the carving's oath and the banner shows it under the cue's name;
--   3. the client: the real CourtAftermath code, on a stand-in court with the real piece names, changes nothing without
--      the pair; with it, puts out the braziers, shows the second reading and hides the server's carving; does the same
--      for pieces that stream in later; follows a rebuilt court; and puts everything back if the pair leaves the
--      attribute;
--   4. default.project.json places both files.
-- Not a Studio run: the Play checks (one client, then two players) are reported apart.
-- Run from the project root: python3 tools/lune_compat.py tools/test_court_aftermath.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Kit = require("../src/shared/CourtAftermath")
local Overworld = require("../src/shared/Overworld")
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
local function read(path: string): string
	return fs.readFile(path)
end
local function has(text: string, needle: string): boolean
	return string.find(text, needle, 1, true) ~= nil
end
local function body(source: string, head: string): string
	local first = assert(string.find(source, head, 1, true), head)
	local after = assert(string.find(source, "\nend\n", first, true))
	return string.sub(source, first, after + 4)
end
local function sentences(text: string): number
	return select(2, string.gsub(text, "[%.!?]", ""))
end
local function trimmed(text: string): string
	return string.lower((string.gsub(text, "[%.!?]$", "")))
end

-------------------------------------------------------------------------------------------------
-- 1. Data
-------------------------------------------------------------------------------------------------
check("at least one court row", #Kit.Courts >= 1)
check("the attribute is the one WorldService sets", Kit.Attribute == "AsuraBosses")
local STOCK = { "testament", "journey", "unlock", "delve", "tapestry", "realm", "embark", "forever", "destiny", "\u{2014}" }
for _, court in Kit.Courts do
	local id = court.Boss
	check(id .. ": a court in Overworld.Courts", Overworld.Courts[id] ~= nil)
	check(id .. ": the model is named as BossArenas names it", court.Model == id .. "Court", court.Model)
	check(id .. ": byBoss finds the row", Kit.byBoss(id) == court)
	local pieces = Overworld.courtDressing(id)
	local count, lit = {}, {}
	for _, p in pieces do
		count[p.Name] = (count[p.Name] or 0) + 1
		if p.Light then
			lit[p.Name] = (lit[p.Name] or 0) + 1
		end
	end
	for _, name in court.Cold do
		check(id .. ": " .. name .. " stands in the dressing", (count[name] or 0) >= 1, count[name])
		check(id .. ": every " .. name .. " carries a light", lit[name] == count[name], lit[name])
	end
	if court.Tablet then
		local tablets = 0
		for _, p in pieces do
			if p.Name == court.Tablet then
				tablets += 1
				check(id .. ": the tablet carries this court's carving", p.Carving == court.Carving, p.Carving)
			end
		end
		check(id .. ": one tablet", tablets == 1, tablets)
		check(id .. ": the tablet is no brazier", not Kit.isCold(court, court.Tablet))
		local carving = Narrative.Carvings[court.Carving]
		check(id .. ": the carving is in the catalogue, for this court", carving ~= nil and carving.Court == id)
		local text = if carving then carving.Text else ""
		local after = if carving and type(carving.After) == "string" then carving.After else ""
		local oath = if carving and type(carving.Oath) == "string" then carving.Oath else ""
		check(id .. ": the carving has a second reading", after ~= "")
		check(id .. ": the second reading is one short sentence", #after >= 10 and #after <= 60 and sentences(after) == 1, #after)
		check(id .. ": the second reading names no one and counts nothing", not string.find(after, "%d") and not has(after, "Voss")
			and not has(after, "Bulwark") and not has(after, "Anselm") and not has(after, "Shen"))
		check(id .. ": the second reading is new, not a line of the carving", after ~= "" and not has(string.lower(text), trimmed(after)))
		for _, word in STOCK do
			check(id .. ": the second reading avoids '" .. word .. "'", not has(string.lower(after), word))
		end
		check(id .. ": the oath line is one sentence, the carving's own clause", #oath > 10 and sentences(oath) == 1
			and has(string.lower(text), trimmed(oath)), oath)
		local first, second = Kit.reading(court, Narrative.Carvings)
		check(id .. ": reading gives the carving, then its second reading", first == text and second == (if after ~= "" then after else nil))
	end
end

-- The pure rules.
local felled = Kit.parseFelled("GrandmasterShen,TwinSentinels")
check("parseFelled reads a comma list", felled.GrandmasterShen == true and felled.TwinSentinels == true and felled.AzureWyrm == nil)
check("parseFelled: nil, empty and non-strings are empty", next(Kit.parseFelled(nil)) == nil and next(Kit.parseFelled("")) == nil
	and next(Kit.parseFelled(42)) == nil)
check("parseFelled ignores spaces", Kit.parseFelled("GrandmasterShen, TwinSentinels").TwinSentinels == true)
local twins = Kit.byBoss("TwinSentinels")
check("the Twins' court has a row", twins ~= nil)
if twins then
	check("shown only once the pair has fallen", Kit.shown(twins, felled) and not Kit.shown(twins, Kit.parseFelled("GrandmasterShen")))
	local a, b = Kit.reading(twins, { TwinOath = { Court = "TwinSentinels", Text = "Old words." } })
	check("a carving without a second reading gives only its text", a == "Old words." and b == nil)
end
check("a court without a carving gives no reading", Kit.reading({ Boss = "X", Model = "XCourt", Cold = {} }, Narrative.Carvings) == nil)
check("byBoss knows no other court yet", Kit.byBoss("AzureWyrm") == nil)
local L = Kit.Layout
check("the two bands stay apart and inside the face", L.Carving.Y - L.Carving.H / 2 >= 0 and L.Carving.Y + L.Carving.H / 2 < L.Reading.Y - L.Reading.H / 2
	and L.Reading.Y + L.Reading.H / 2 <= 1 and L.Width > 0 and L.Width <= 1)

-------------------------------------------------------------------------------------------------
-- 2. The server: the attribute, and where the court is built
-------------------------------------------------------------------------------------------------
local world = read("src/server/Services/WorldService.luau")
check("WorldService mirrors the felled bosses into the attribute", has(world, 'player:SetAttribute("AsuraBosses", table.concat(bosses, ","))'))
check("WorldService builds the arenas in its World folder under the root", has(world, "Workspace:FindFirstChild(Config.Names.Root)")
	and has(world, 'local worldRoot = folder("World", root)') and has(world, "BossArenas.build(worldRoot)"))
local arenas = read("src/server/Services/BossArenas.luau")
check("BossArenas builds the folder Kit.Folders names", has(arenas, 'folder.Name, folder.Parent = "BossArenas", root')
	and Kit.Folders[1] == "World" and Kit.Folders[2] == "BossArenas" and #Kit.Folders == 2)
check("BossArenas names each court model bossId .. Court", has(arenas, 'model.Name = bossId .. "Court"'))
check("BossArenas puts the court model in that folder", has(arenas, "dressCourt(folder, boss.Id)"))
check("BossArenas parents every dressing piece straight to the court model", has(arenas, "local p = part(model, piece.Name,"))
check("the copy uses the carving's face, light, scale and reach", has(arenas,
	"gui.Face, gui.LightInfluence, gui.PixelsPerStud, gui.MaxDistance = Enum.NormalId.Back, 0.6, 40, 70"))
check("the kit's old cut is the carving's colour", has(arenas, "Color3.fromRGB(" .. table.concat(Kit.OldCut, ", ") .. ")"))

-------------------------------------------------------------------------------------------------
-- 2b. The approach and the fight
-------------------------------------------------------------------------------------------------
local twinsCourt = Overworld.Courts.TwinSentinels
local sealed = twinsCourt.Lines.Sealed
check("the sealed gate names the office, not the old name", has(sealed, "the Abbot") and not has(sealed, "Shen"), sealed)
-- The card's direction word must match the compass. SakuraCompass reads north as world -Z; the gate stands on the
-- court's +Z face, so the leg along the west wall toward it runs south.
check("the compass reads north as world -Z", has(read("src/client/Controllers/SakuraCompass.luau"), "math.atan2(lookX, -lookZ)"))
local gateSouth = twinsCourt.Gate.Placement.Z > twinsCourt.Arena.Center.Z
check("the Twins' gate stands on the court's south face", gateSouth)
local objectives = read("src/shared/Objectives.luau")
local word = if gateSouth then "south" else "north"
local wrong = if gateSouth then "north" else "south"
check("the Twins' card walks the west wall the way the compass shows", has(objectives, "then " .. word .. " along the court's west wall")
	and not has(objectives, "then " .. wrong .. " along the court's west wall"))
check("the catalogue's carving type carries the oath and the second reading",
	has(read("src/shared/NarrativeCatalog.luau"), "Oath: string?") and has(read("src/shared/NarrativeCatalog.luau"), "After: string?"))
local duo = read("src/server/Services/BossDuo.luau")
check("the survivor's enrage cue carries the court's oath as its line", has(duo, "line = oathLine(bossId)")
	and string.find(duo, 'Characters%.Cue%("BossEnrage".-line = oathLine%(bossId%)') ~= nil)
do
	local oathLine = luau.load(body(duo, "local function oathLine(") .. "\nreturn oathLine",
		{ environment = setmetatable({ Narrative = { Carvings = Narrative.Carvings } }, { __index = _G }) })()
	local oath = Narrative.Carvings.TwinOath and Narrative.Carvings.TwinOath.Oath
	check("oathLine finds the pair's oath through the carving's court", oath ~= nil and oathLine("TwinSentinels") == oath)
	check("oathLine gives nothing for a boss without a carving", oathLine("AzureWyrm") == nil)
end
local ui = read("src/client/Controllers/InterfaceController.luau")
check("the phase and enrage banner shows the cue's line under its name",
	has(ui, 'self:ShowBanner(string.upper(tostring(data.name or "")), tostring(data.line or ""), math.max(2.4, if data.scene then 0 else (tonumber(data.shot) or 0) - 0.4))'))

-------------------------------------------------------------------------------------------------
-- 3. The client: the real CourtAftermath code on a stand-in court
-------------------------------------------------------------------------------------------------
local clientSource = read("src/client/Controllers/CourtAftermath.client.luau")
check("the client sends nothing to the server", not has(clientSource, "FireServer") and not has(clientSource, "InvokeServer")
	and not has(clientSource, "RemoteEvent"))
check("the client makes nothing solid and moves nothing", not has(clientSource, "CanCollide") and not has(clientSource, "Anchored")
	and not has(clientSource, "CFrame") and not has(clientSource, "PivotTo") and not has(clientSource, "MoveTo")
	and not string.find(clientSource, "Position%s*=%s*Vector3"))
check("the client waits with task.wait", has(clientSource, "task.wait(") and not string.find(clientSource, "[^%.%w]wait%("))
check("the client reads the kit's attribute and the catalogue's carvings", has(clientSource, "player:GetAttribute(Kit.Attribute)")
	and has(clientSource, "Narrative.Carvings"))

local I, Color3, Enum = roblox.Instance, roblox.Color3, roblox.Enum
local newClient
do
	local text = body(clientSource, "local function newClient(")
	local cenv = setmetatable({ Kit = Kit, Instance = I, Color3 = Color3, Enum = Enum, UDim2 = roblox.UDim2, Vector2 = roblox.Vector2 },
		{ __index = _G })
	newClient = luau.load(text .. "\nreturn newClient", { environment = cenv })()
end
local carving = Narrative.Carvings.TwinOath
local function court(): any
	local model = I.new("Model")
	model.Name = "TwinSentinelsCourt"
	local tablet = I.new("Part")
	tablet.Name = "OathTablet"
	tablet.Parent = model
	local gui = I.new("SurfaceGui")
	gui.Enabled, gui.Face, gui.LightInfluence, gui.PixelsPerStud, gui.MaxDistance = true, Enum.NormalId.Back, 0.6, 40, 70
	gui.Parent = tablet
	local label = I.new("TextLabel")
	label.Text, label.Font, label.TextColor3 = carving.Text, Enum.Font.Antique, Color3.fromRGB(214, 198, 160)
	label.Parent = gui
	-- As Overworld.courtDressing builds it: the gate braziers burn, with a smoke column; the far stair's are cold bronze.
	for _, name in { "PierBrazier", "PierBrazier", "StairBrazier", "StairBrazier" } do
		local brazier = I.new("Part")
		brazier.Name = name
		brazier.Parent = model
		if name == "PierBrazier" then
			I.new("PointLight").Parent = brazier
			local column = I.new("Smoke")
			column.Name, column.Enabled = "BrazierSmoke", true -- Roblox's default; the offline instance leaves it unset
			column.Parent = brazier
		end
	end
	local plinth = I.new("Part")
	plinth.Name = "GuardPlinth"
	plinth.Parent = model
	return model
end
local function lights(model: any, name: string): (number, number)
	local on, off = 0, 0
	for _, p in model:GetChildren() do
		if p.Name == name then
			for _, l in p:GetChildren() do
				if l:IsA("Light") then
					if l.Enabled then on += 1 else off += 1 end
				end
			end
		end
	end
	return on, off
end
local function columns(model: any): (number, number)
	local on, off = 0, 0
	for _, d in model:GetDescendants() do
		if d.Name == "BrazierSmoke" then
			if d.Enabled then on += 1 else off += 1 end
		end
	end
	return on, off
end
local function count(model: any, name: string): number
	local n = 0
	for _, d in model:GetDescendants() do
		if d.Name == name then n += 1 end
	end
	return n
end
local function serverGui(model: any): any
	for _, c in model.OathTablet:GetChildren() do
		if c:IsA("SurfaceGui") and c.Name ~= Kit.ReadingName then return c end
	end
	return nil
end
do
	local current = court()
	local handlers, said = {}, {}
	local client = newClient(function(name) return if current and current.Name == name then current else nil end, Narrative.Carvings,
		function(model, handler)
			handlers[model] = handler
			return function() handlers[model] = nil end
		end,
		function(line) table.insert(said, line) end)
	local none, abbot, pair = Kit.parseFelled(""), Kit.parseFelled("GrandmasterShen"), Kit.parseFelled("GrandmasterShen,TwinSentinels")

	client.step(none)
	local on, off = lights(current, "PierBrazier")
	check("without the pair nothing changes", on == 2 and off == 0 and count(current, Kit.SmokeName) == 0 and count(current, Kit.ReadingName) == 0
		and serverGui(current).Enabled == true and #said == 0 and next(handlers) == nil)
	client.step(abbot)
	check("another boss changes nothing here", count(current, Kit.SmokeName) == 0 and client.state("TwinSentinels") == nil)

	client.step(pair)
	on, off = lights(current, "PierBrazier")
	check("the gate braziers are out", on == 0 and off == 2, on)
	on, off = columns(current)
	check("the gate braziers' smoke columns go out with them", on == 0 and off == 2, on)
	check("each gate brazier smokes thinly, once", count(current, Kit.SmokeName) == 2, count(current, Kit.SmokeName))
	check("the far stair's cold braziers are left alone", current.StairBrazier:FindFirstChild(Kit.SmokeName) == nil)
	check("the plinth is left alone", current.GuardPlinth:FindFirstChild(Kit.SmokeName) == nil)
	check("one second reading, on the tablet", count(current, Kit.ReadingName) == 1 and current.OathTablet:FindFirstChild(Kit.ReadingName) ~= nil)
	local gui = current.OathTablet:FindFirstChild(Kit.ReadingName)
	if gui then
		local old, new = gui:FindFirstChild("Carving"), gui:FindFirstChild("SecondReading")
		check("the carving keeps its words", old ~= nil and old.Text == carving.Text)
		check("the second reading is the catalogue's", new ~= nil and carving.After ~= nil and new.Text == carving.After)
		check("same face, scale, reach and hand as the server's carving", gui.Face == Enum.NormalId.Back and gui.PixelsPerStud == 40
			and gui.MaxDistance == 70 and gui.LightInfluence == 0.6 and old ~= nil and old.Font == Enum.Font.Antique)
		check("the new cut is paler than the old", new ~= nil and old ~= nil and new.TextColor3 ~= old.TextColor3
			and new.TextColor3 == Color3.fromRGB(Kit.FreshCut[1], Kit.FreshCut[2], Kit.FreshCut[3]))
	end
	check("the server's carving is hidden under the copy", serverGui(current).Enabled == false)
	check("the court is watched for pieces that stream in", handlers[current] ~= nil)
	check("the scene says it is shown", said[#said] == Kit.LogTag .. " shown TwinSentinels", said[#said])

	client.step(pair)
	check("a second step changes nothing more", count(current, Kit.SmokeName) == 2 and count(current, Kit.ReadingName) == 1 and #said == 1)

	-- Streaming: a brazier arrives, then its light; the tablet leaves and returns before its gui, which follows.
	local late = I.new("Part")
	late.Name = "PierBrazier"
	late.Parent = current
	handlers[current](late)
	local glow = I.new("PointLight")
	glow.Parent = late
	handlers[current](glow)
	check("a brazier that streams in later is put out too", glow.Enabled == false and late:FindFirstChild(Kit.SmokeName) ~= nil)
	current.OathTablet:Destroy()
	local tablet = I.new("Part")
	tablet.Name = "OathTablet"
	tablet.Parent = current
	handlers[current](tablet)
	check("a tablet back from streaming gets its reading at once", count(current, Kit.ReadingName) == 1 and tablet:FindFirstChild(Kit.ReadingName) ~= nil)
	local again = I.new("SurfaceGui")
	again.Enabled, again.Face = true, Enum.NormalId.Back
	again.Parent = tablet
	handlers[current](again)
	check("its server carving, arriving after it, is hidden", again.Enabled == false and count(current, Kit.ReadingName) == 1)

	-- A rebuilt court: the old model is let go and the new one changed.
	local old = current
	current = court()
	client.step(pair)
	check("a rebuilt court is let go and the new one changed", handlers[old] == nil and handlers[current] ~= nil
		and count(current, Kit.SmokeName) == 2 and count(current, Kit.ReadingName) == 1)

	-- The pair leaves the attribute (a reset profile): everything goes back.
	client.step(abbot)
	on, off = lights(current, "PierBrazier")
	check("without the pair again, the fires burn", on == 2 and off == 0, off)
	on, off = columns(current)
	check("and their smoke columns rise again", on == 2 and off == 0, off)
	check("the smoke and the reading are gone", count(current, Kit.SmokeName) == 0 and count(current, Kit.ReadingName) == 0)
	check("the server's carving shows again", serverGui(current).Enabled == true)
	check("the court is no longer watched", handlers[current] == nil and client.state("TwinSentinels") == nil)
	check("the scene says it was dropped", said[#said] == Kit.LogTag .. " dropped TwinSentinels", said[#said])

	-- No court built yet: nothing is held, and it is changed once it exists.
	current = nil
	local waiting = newClient(function(name) return if current and current.Name == name then current else nil end, Narrative.Carvings,
		function(model, handler) handlers[model] = handler; return function() handlers[model] = nil end end, function() end)
	waiting.step(pair)
	check("before the court is built nothing is held", waiting.state("TwinSentinels") == nil)
	current = court()
	waiting.step(pair)
	check("the court is changed once it is built", waiting.state("TwinSentinels") ~= nil and count(current, Kit.ReadingName) == 1)
end

-------------------------------------------------------------------------------------------------
-- 3b. The arena's fill lanterns go dark with the court's fires (orchestrator 8 Dec 19:05)
-------------------------------------------------------------------------------------------------
local World = require("../src/shared/WorldDefinitions")
local twins = Kit.byBoss("TwinSentinels")
check("the Twins' court darkens its fill lanterns", twins ~= nil and twins.Fills == true)
check("the kit's tag is the one ArenaLighting puts on its fill lanterns", Kit.FillTag == "AsuraArenaFill"
	and has(read("src/server/Services/ArenaLighting.luau"), 'AddTag(light,"' .. Kit.FillTag .. '")'))
check("LandscapeBudget keeps a doused light off", has(read("src/client/Controllers/LandscapeBudget.luau"),
	'light:GetAttribute("' .. Kit.DousedAttribute .. '") ~= true'))
check("the client reaches the lanterns by the kit's tag and WorldDefinitions' arenas", has(clientSource, "CollectionService:GetTagged(Kit.FillTag)")
	and has(clientSource, "GetInstanceAddedSignal(Kit.FillTag)") and has(clientSource, "World.Bosses[boss]"))
local arena = World.Bosses.TwinSentinels and World.Bosses.TwinSentinels.Arena
check("the Twins have an arena footprint", arena ~= nil)
if arena then
	local cx, cz, hx, hz = arena.Center.X, arena.Center.Z, arena.Size.X / 2, arena.Size.Z / 2
	check("overFloor: the centre is over the floor", Kit.overFloor(arena, cx, cz))
	check("overFloor: the edge counts", Kit.overFloor(arena, cx + hx, cz - hz))
	check("overFloor: past the edge does not", not Kit.overFloor(arena, cx + hx + 1, cz) and not Kit.overFloor(arena, cx, cz - hz - 1))
	check("overFloor: no arena, nothing", not Kit.overFloor(nil, cx, cz))
	-- ArenaLightPlan places the lanterns; every one of the Twins' lies over their floor, and no other arena's does.
	local Plan = luau.load(read("src/shared/ArenaLightPlan.luau"), { debugName = "ArenaLightPlan",
		environment = setmetatable({ Vector3 = roblox.Vector3 }, { __index = _G }) })()
	local own = Plan.fills(arena)
	local over = 0
	for _, at in own do
		if Kit.overFloor(arena, at.X, at.Z) then over += 1 end
	end
	check("all 16 of the Twins' lanterns lie over their floor", #own == 16 and over == 16, over .. " of " .. #own)
	local stray = 0
	for id, boss in World.Bosses do
		if id ~= "TwinSentinels" and boss.Arena then
			for _, at in Plan.fills(boss.Arena) do
				if Kit.overFloor(arena, at.X, at.Z) then stray += 1 end
			end
		end
	end
	check("no other arena's lantern lies over the Twins' floor", stray == 0, stray)

	local current = court()
	local tagged, added = {}, nil
	local function lantern(x: number, z: number): any
		local part = I.new("Part")
		part.Name = "ArenaFillLight"
		part.Position = roblox.Vector3.new(x, 200, z)
		local light = I.new("PointLight")
		light.Parent = part
		table.insert(tagged, light)
		return light
	end
	local inside = lantern(cx, cz)
	local corner = lantern(cx - hx + 35, cz + hz - 35)
	local outside = lantern(cx + hx + 60, cz)
	local fills = {
		list = function() return tagged end,
		watch = function(handler) added = handler; return function() added = nil end end,
		arena = function(boss) return if boss == "TwinSentinels" then arena else nil end,
	}
	local client = newClient(function(name) return if current and current.Name == name then current else nil end, Narrative.Carvings,
		function() return function() end end, function() end, fills)
	local D = Kit.DousedAttribute
	client.step(Kit.parseFelled(""))
	check("before the fall every lantern burns", inside.Enabled and corner.Enabled and outside.Enabled and inside:GetAttribute(D) == nil
		and added == nil)
	client.step(Kit.parseFelled("TwinSentinels"))
	check("the lanterns over the court go dark and are marked", not inside.Enabled and not corner.Enabled
		and inside:GetAttribute(D) == true and corner:GetAttribute(D) == true)
	check("a lantern off the court's floor is left alone", outside.Enabled and outside:GetAttribute(D) == nil)
	check("lanterns that stream in later are watched", added ~= nil)
	local late = lantern(cx + 20, cz - 20)
	if added then added(late) end
	check("a lantern that streams in later goes dark", not late.Enabled and late:GetAttribute(D) == true)
	client.step(Kit.parseFelled(""))
	check("without the pair the lanterns burn again, unmarked", inside.Enabled and corner.Enabled and late.Enabled
		and inside:GetAttribute(D) == nil and late:GetAttribute(D) == nil)
	check("and the lanterns are no longer watched", added == nil)
end

-------------------------------------------------------------------------------------------------
-- 4. Placement
-------------------------------------------------------------------------------------------------
local project = read("default.project.json")
check("default.project.json maps the kit", has(project, '"CourtAftermath": {\n            "$path": "src/shared/CourtAftermath.luau"'))
check("default.project.json maps the LocalScript", has(project, '"CourtAftermath": {\n          "$path": "src/client/Controllers/CourtAftermath.client.luau"'))

-- The Twins' court as built (ROUTE_STUDY 7.2, canon-world Studio item 14): fire marks only the gate. The far stair, which the
-- fight's perimeter keeps out of reach, has a broken top tier and cold braziers; the gate braziers send up a smoke column
-- that clears the walls, which hide their fires from the clue standards.
do
	local twins = Overworld.Courts.TwinSentinels
	local list = Overworld.courtDressing("TwinSentinels")
	local piers, stairs, wallTop, top, fallen = {}, {}, 0, {}, 0
	local topZ = twins.Arena.Center.Z - twins.Arena.Size.Z / 2 - Overworld.CourtRing - 25
	for _, p in list do
		if p.Name == "PierBrazier" then table.insert(piers, p)
		elseif p.Name == "StairBrazier" then table.insert(stairs, p)
		elseif p.Name == "CourtWall" then wallTop = math.max(wallTop, p.At.Y + p.Size[2] / 2)
		elseif p.Name == "FarStair" and math.abs(p.At.Z - topZ) < 1e-6 then table.insert(top, p)
		elseif p.Name == "FarStairFallen" then fallen += 1 end
	end
	local smoking = #piers == 2
	for _, p in piers do
		smoking = smoking and p.Light ~= nil and p.Smoke ~= nil and p.Smoke.RiseVelocity >= 12 and p.At.Y > wallTop + 20
	end
	check("both gate braziers burn and send up a smoke column from over 20 studs above the walls", smoking)
	local cold = #stairs == 2
	for _, p in stairs do cold = cold and p.Light == nil and p.Smoke == nil end
	check("the far stair's braziers are cold", cold)
	check("the aftermath leaves the stair braziers out of its cold list", table.find(Kit.Courts[1].Cold, "StairBrazier") == nil)
	local cx = twins.Arena.Center.X
	local gapOpen = #top == 2
	for _, p in top do
		gapOpen = gapOpen and (p.At.X + p.Size[1] / 2 <= cx - 8 or p.At.X - p.Size[1] / 2 >= cx + 8)
	end
	check("the far stair's top tier is broken through near the axis, with one block fallen below", gapOpen and fallen == 1)
	local arenas = fs.readFile("src/server/Services/BossArenas.luau")
	check("BossArenas builds a piece's smoke column", string.find(arenas, "if piece.Smoke then", 1, true) ~= nil)
end

print(string.format("court aftermath: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("court aftermath regression failed")
end

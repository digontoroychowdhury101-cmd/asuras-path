-- Studio Play probe for expansion card M5-02 ("A hearth scene: Lin and Gao after the first sovereign"). Not a test
-- suite: paste this as the Source of a temporary Script in ServerScriptService during a one-player Play (an execute_luau
-- require gets its own module copies, and this probe must share WorldService with the running server). Read the result
-- from the script's "Log" and "Done" attributes; "Stage" names the step in progress. The offline half is
-- tools/test_hearth_scene.luau.
--
-- It never writes the saved profile. The hearth step saves its discovery through WorldService.ReadFind, so for the
-- probe's run ReadFind is swapped for a stand-in that marks the live session only (s.Discoveries) and queues no save;
-- the real ReadFind goes back at the end (WorldService.ReadFind = realReadFind). It changes only the live session's
-- sovereign flags (s.Bosses) and the scene's discovery entry (s.Discoveries), and puts both back as they were, with the
-- player attribute. The player is left standing far from Lin and Gao, so the real step cannot fire as the probe ends.
--
-- What it checks on the server (WorldService's own sweep, about once a second, runs the real hearth step):
--   0. the begin rule: a flag, not seen, beside Lin, but the session not yet walked from where it was first seen (as
--      under the title screen): nothing; for the steps after, the live mark (s.Hearth) is set as begun, then put back;
--   1. no sovereign flag, beside Lin: the attribute stays empty and nothing is marked;
--   2. a flag, but the scene already seen: nothing;
--   3. a flag and not seen, beside Lin: the discovery is marked once and the attribute names the scene (the client
--      plays); it does not fire again while the player stays;
--   4. a flag and not seen, but across the Sanctuary (the promenade): nothing;
--   5. at the end the flags, the discovery entry, the attribute and ReadFind are as they were, and no save was queued.
-- The scene itself is client-side. While Stage reads "playing", the client output should hold the line
--   [HearthScene] played LinGao
-- and this client snippet (execute_luau in the Play client) should print "bubbles 2 shown 1 parts 0 sounds 0":
--   local g = game.Players.LocalPlayer.PlayerGui
--   local b, s = 0, 0
--   for _, d in g:GetChildren() do
--     if d:IsA("BillboardGui") and string.sub(d.Name, 1, 13) == "HearthBubble_" then b += 1; if d.Enabled then s += 1 end end
--   end
--   local p, snd = 0, 0
--   for _, d in g:GetDescendants() do if d:IsA("BasePart") then p += 1 elseif d:IsA("Sound") then snd += 1 end end
--   print(string.format("bubbles %d shown %d parts %d sounds %d", b, s, p, snd))
-- A key press in the Play window then prints "[HearthScene] skipped", and the snippet prints "bubbles 0 ...".
-- Visual checks for the loop (stills): V1 from the bonfire spawn, Lin's bubble sits above her name tag, steady, readable;
-- V2 Gao's bubble reads over his loggia from the bonfire; V3 a second client standing beside the first sees no bubble.
local out = {}
local function log(s)
	table.insert(out, s)
	script:SetAttribute("Log", table.concat(out, "\n"))
end
local function stage(s)
	script:SetAttribute("Stage", s)
	log("STAGE " .. s)
end
local function waitFor(fn, seconds)
	local deadline = os.clock() + seconds
	repeat
		local value = fn()
		if value ~= nil and value ~= false then return value end
		task.wait(0.2)
	until os.clock() >= deadline
	return nil
end
local failures = 0
local function check(name, condition, detail)
	if condition then
		log("PASS " .. name)
	else
		failures += 1
		log("FAIL " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end

local ID = "ByTheFire"
local held, s, koWas = nil, nil, nil
local WorldService, realReadFind = nil, nil
local hadBosses, hadSeen, attrWas, hadMark, restore = {}, nil, nil, nil, false
local stubCalls, sovereigns = 0, {}
local ok, err = pcall(function()
	local SSS, RS, Players = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("Players")
	local Services = SSS.AsurasPath.Services
	local Chars = require(Services.CharacterService)
	WorldService = require(Services.WorldService)
	local Kit = require(RS.AsurasPath.Shared.HearthScene)
	assert(Kit.Id == ID, "the kit's id moved: " .. tostring(Kit.Id))
	sovereigns = Kit.Sovereigns

	stage("setup")
	local p = assert(waitFor(function() local list = Players:GetPlayers(); return if #list == 1 then list[1] else nil end, 45),
		"run with one ready player")
	local pid = p.UserId
	local pe = assert(waitFor(function()
		if not p.Character then p:LoadCharacter() end
		local e = Chars.GetEntity(pid)
		return if e and e.Root then e else nil
	end, 30), "no player entity")
	s = assert(waitFor(function() return WorldService.GetSession(pid) end, 30), "no world session")
	held = pe
	koWas = pe.Fighter.KOProtected
	pe.Fighter.KOProtected = true
	pe.Root.Anchored = true

	-- Stand far from both speakers first, then swap ReadFind, so the real step cannot fire and save in between.
	local promenade = Vector3.new(94, 603, 900)
	pe.Model:PivotTo(CFrame.new(promenade))
	task.wait(1.5)
	realReadFind = WorldService.ReadFind
	WorldService.ReadFind = function(userId, id, _after)
		stubCalls += 1
		local live = WorldService.GetSession(userId)
		if not live or live.Leaving then return "NoSession" end
		if live.Discoveries[id] then return "Known" end
		live.Discoveries[id] = true -- the live session only; no save is queued
		return "Read"
	end
	for _, id in Kit.Sovereigns do
		hadBosses[id] = s.Bosses[id]
	end
	hadSeen = s.Discoveries[ID]
	hadMark = if s.Hearth then table.clone(s.Hearth) else nil
	attrWas = p:GetAttribute(Kit.Attribute)
	restore = true
	log(string.format("NOTE before the probe: seen %s, attribute %s", tostring(hadSeen), tostring(attrWas)))
	local function attr()
		return p:GetAttribute(Kit.Attribute)
	end
	local lin = Kit.Speakers.Lin
	local beside = Vector3.new(lin.X - 6, lin.Y, lin.Z + 2)
	local function standAt(at)
		pe.Model:PivotTo(CFrame.lookAt(at, Vector3.new(lin.X, at.Y, lin.Z)))
	end

	-- 0. Not begun: the start point is where the player now stands, beside Lin, as under the title screen.
	standAt(beside)
	s.Bosses[Kit.Sovereigns[1]] = true
	s.Discoveries[ID] = nil
	p:SetAttribute(Kit.Attribute, nil)
	s.Hearth = { From = beside, Last = beside, Begun = false, Since = nil }
	task.wait(Kit.Settle + 3)
	check("not begun (standing still where first seen), beside Lin with a flag: no scene", attr() == nil and stubCalls == 0, attr())
	s.Hearth = { From = beside, Last = beside, Begun = true, Since = nil }

	-- 1. No sovereign flag.
	for _, id in Kit.Sovereigns do s.Bosses[id] = nil end
	s.Discoveries[ID] = nil
	p:SetAttribute(Kit.Attribute, nil)
	standAt(beside)
	task.wait(Kit.Settle + 2)
	check("no sovereign flag, beside Lin: no scene", attr() == nil and stubCalls == 0 and not s.Discoveries[ID], attr())

	-- 2. A flag, already seen.
	local first = Kit.Sovereigns[2]
	s.Bosses[first] = true
	s.Discoveries[ID] = true
	task.wait(Kit.Settle + 2)
	check("a flag but seen: no scene", attr() == nil and stubCalls == 0, attr())

	-- 3. A flag, not seen.
	s.Discoveries[ID] = nil
	local named = waitFor(function() return attr() == ID end, Kit.Settle + 5)
	check("a flag, not seen, beside Lin: the scene is marked and told to the client", named ~= nil and s.Discoveries[ID] == true
		and stubCalls == 1, string.format("attribute %s, calls %d", tostring(attr()), stubCalls))
	stage("playing")
	log("NOTE the client output should now hold: " .. Kit.LogTag .. " played " .. Kit.Name)
	task.wait(8)
	check("it fires once while the player stays", stubCalls == 1, stubCalls)

	-- 4. A flag, not seen, across the Sanctuary.
	standAt(promenade)
	s.Discoveries[ID] = nil
	p:SetAttribute(Kit.Attribute, nil)
	task.wait(Kit.Settle + 2)
	check("a flag, not seen, on the promenade: no scene", attr() == nil and stubCalls == 1, attr())
	stage("restoring")
end)
if restore and s then
	pcall(function()
		if held then held.Model:PivotTo(CFrame.new(94, 603, 900)) end -- far from both, before the real ReadFind returns
		for _, id in sovereigns do s.Bosses[id] = hadBosses[id] end
		s.Discoveries[ID] = hadSeen
		s.Hearth = hadMark
		s.Player:SetAttribute("AsuraHearthScene", attrWas)
	end)
end
if WorldService and realReadFind then
	WorldService.ReadFind = realReadFind
	pcall(function()
		if s then WorldService.Refresh(s.UserId) end
	end)
	check("ReadFind, the flags, the discovery entry and the attribute are back as they were", WorldService.ReadFind == realReadFind
		and (not s or (s.Discoveries[ID] == hadSeen and s.Player:GetAttribute("AsuraHearthScene") == attrWas)))
	log("NOTE no save was queued: the stand-in ReadFind marked the live session only")
end
if held then
	pcall(function()
		held.Root.Anchored = false
		held.Fighter.KOProtected = koWas == true
	end)
end
if not ok then log("ERROR " .. tostring(err)) end
log(if failures == 0 and ok then "PASS" else string.format("FAIL %d checks", failures))
script:SetAttribute("Stage", "done")
script:SetAttribute("Done", true)

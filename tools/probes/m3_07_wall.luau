-- Studio Play probe for expansion card M3-07 ("Walls that remember: the Wardens' cord store in Amberfall Ravine",
-- acceptance 8). Not a test suite: paste this as the Source of a temporary Script in ServerScriptService during a
-- one-player Play (an execute_luau require gets its own module copies). Read the result from the script's "Log" and
-- "Done" attributes.
-- It moves the player in front of the Amberfall wall, waits for it to stream in, checks its budget, then swings three
-- real Light attacks at the seal (CharacterService's whiff path, as a player's own swings arrive). WorldService.ReadFind
-- is swapped for a stand-in that sets the session flag and its attribute but queues no save, and is put back at the
-- end. It checks the count rises one a swing, the third opens the wall, the flag is set once, a fourth swing sets
-- nothing, no Essence moves and the find reads. Then it puts the player back as found: position, anchoring, KO
-- protection, the session flag and the AsuraDiscoveries attribute. A profile that already holds the flag gets a NOTE
-- and the "stays open" checks instead.
-- Then it checks the wall's roadside notice (the row's Clue) is raised with it, within its four parts, and reads its line
-- through the same note, setting nothing.
-- After each swing it polls up to 4 s for the count (the M3-01 run under load counted a hit one swing late).
local out = {}
local function log(s)
	table.insert(out, s)
	script:SetAttribute("Log", table.concat(out, "\n"))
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

local SSS, RS, Players = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("Players")
local Services = SSS.AsurasPath.Services
local WorldService = require(Services.WorldService)
local realReadFind = WorldService.ReadFind
local restore = {} -- filled once the player is known; run in order at the end, whatever happened

local ok, err = pcall(function()
	local Chars = require(Services.CharacterService)
	local Walls = require(Services.HiddenWallService)
	local Kit = require(RS.AsurasPath.Shared.HiddenWalls)

	local p = assert(waitFor(function() local list = Players:GetPlayers(); return if #list == 1 then list[1] else nil end, 45),
		"run with one ready player")
	local pid = p.UserId
	local pe = assert(waitFor(function()
		if not p.Character then p:LoadCharacter() end
		local e = Chars.GetEntity(pid)
		return if e and e.Root then e else nil
	end, 30), "no player entity")
	local s = assert(waitFor(function() return WorldService.GetSession(pid) end, 30), "no world session")

	local wall = assert(Kit.byId("AmberfallHiddenRoom"), "no Amberfall wall row")
	local id = wall.Id
	-- What to put back.
	local startCFrame, startAnchored = pe.Root.CFrame, pe.Root.Anchored
	local startKO = pe.Fighter and pe.Fighter.KOProtected
	local startAttr = p:GetAttribute("AsuraDiscoveries")
	local startFlag = s.Discoveries[id]
	table.insert(restore, function()
		if not startFlag then s.Discoveries[id] = nil end
		p:SetAttribute("AsuraDiscoveries", startAttr)
		local gui = p:FindFirstChildOfClass("PlayerGui")
		local note = gui and gui:FindFirstChild("HiddenWallNote")
		if note then note:Destroy() end
		pe.Model:PivotTo(startCFrame)
		pe.Root.Anchored = startAnchored
		if pe.Fighter then pe.Fighter.KOProtected = startKO end
	end)

	-- The stand-in: ReadFind's checks and its live effects (the session flag and the published attribute), no save queued.
	local calls, sets = 0, 0
	WorldService.ReadFind = function(userId, findId, after)
		calls += 1
		local session = WorldService.GetSession(userId)
		if not session or session.Leaving then return "NoSession" end
		if after and not session.Minibosses[after] then return "Locked" end
		if session.Discoveries[findId] then return "Known" end
		session.Discoveries[findId] = true
		sets += 1
		local ids = {}
		for known in session.Discoveries do table.insert(ids, known) end
		table.sort(ids)
		session.Player:SetAttribute("AsuraDiscoveries", table.concat(ids, ","))
		return "Read"
	end

	local frame = CFrame.new(wall.X, wall.Floor, wall.Z) * CFrame.Angles(0, math.rad(wall.Yaw), 0)
	local function standAt(lz, inward)
		local at = (frame * CFrame.new(0, 3, lz)).Position
		local toward = (frame * CFrame.new(0, 3, lz + (if inward then 1 else -1))).Position
		pe.Root.Anchored = true
		pe.Model:PivotTo(CFrame.lookAt(at, toward))
		task.wait(0.3)
	end
	standAt(Kit.Front - 8, true) -- on the road side first, so the wall streams in before the swings
	if pe.Fighter then pe.Fighter.KOProtected = true end

	local model = waitFor(function() return Walls.Model(id) end, 90)
	check("the Amberfall wall is raised near the player", model ~= nil)
	if not model then return end
	local parts, sounds, prompts, lights, flashy = 0, 0, 0, 0, false
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			flashy = flashy or d.Material == Enum.Material.Neon
		elseif d:IsA("Sound") then sounds += 1
		elseif d:IsA("ProximityPrompt") then prompts += 1
		elseif d:IsA("PointLight") then lights += 1
		elseif d:IsA("ParticleEmitter") or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") or d:IsA("Beam") then flashy = true end
	end
	check("the wall is within budget", parts <= 60 and parts == #Kit.partsOf(wall) and sounds == 1 and lights == 1,
		string.format("%d parts, %d sounds, %d lights", parts, sounds, lights))
	check("the wall streams as one Atomic model, tagged, one prompt", model.ModelStreamingMode == Enum.ModelStreamingMode.Atomic
		and model:HasTag(Kit.Tag) and prompts == 1)
	check("nothing is Neon or emitting", not flashy)
	local function sealsSolid()
		local n = 0
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d:GetAttribute(Kit.RoleAttribute) == "Seal" then
				n += 1
				if not (d.CanCollide and d.Transparency == 0) then return false end
			end
		end
		return n == 2
	end
	check("the server seal stands solid", sealsSolid())

	local function listed()
		return select(2, string.gsub("," .. (p:GetAttribute("AsuraDiscoveries") or "") .. ",", "," .. id .. ",", ""))
	end
	local function essence()
		return (p:GetAttribute("AsuraEssence") or 0) + (p:GetAttribute("AsuraUnbanked") or 0)
	end
	local before = essence()
	local function swingFor(expected, seconds)
		Chars.PushIntent(pid, "Light")
		return waitFor(function() return Walls.Hits(pid, id) == expected end, seconds) == true
	end
	standAt(Kit.Front - 2, true)
	if startFlag then
		log("NOTE this profile already holds " .. id .. "; checking that it stays open (as on any later visit)")
		check("the wall is open for this player on join", Walls.IsOpen(pid, id) and listed() == 1)
		Chars.PushIntent(pid, "Light")
		task.wait(4)
		check("a swing at an opened wall counts nothing and calls nothing", Walls.Hits(pid, id) == 0 and listed() == 1 and calls == 0)
	else
		check("before any swing the wall is shut", not Walls.IsOpen(pid, id) and Walls.Hits(pid, id) == 0 and listed() == 0)
		standAt(Kit.Front - 2, false)
		Chars.PushIntent(pid, "Light")
		task.wait(4)
		check("a swing with the back to the wall does not count", Walls.Hits(pid, id) == 0, Walls.Hits(pid, id))
		standAt(Kit.Front - 2, true)
		for n = 1, 2 do
			check(string.format("swing %d at the crack counts", n), swingFor(n, 4) and not Walls.IsOpen(pid, id), Walls.Hits(pid, id))
			task.wait(0.4) -- past Kit.Hit.MinGap and the swing's recovery
		end
		check("nothing is set before the third swing", listed() == 0 and not s.Discoveries[id] and calls == 0)
		Chars.PushIntent(pid, "Light")
		local opened = waitFor(function() return Walls.IsOpen(pid, id) end, 4)
		check("the third swing opens the wall for this player", opened == true and Walls.Hits(pid, id) == 0)
		check("opening sets the flag once, through ReadFind", s.Discoveries[id] == true and listed() == 1 and calls == 1 and sets == 1,
			string.format("listed %d, calls %d, sets %d", listed(), calls, sets))
		task.wait(0.4)
		Chars.PushIntent(pid, "Light")
		task.wait(4)
		check("a fourth swing sets nothing more", listed() == 1 and sets == 1 and Walls.Hits(pid, id) == 0)
	end
	check("the server seal stays solid for everyone after the opening", sealsSolid())
	check("opening pays no Essence", essence() == before, essence() - before)

	-- The find, from inside the room (the client lets this player through; the probe moves the root).
	standAt(1, true)
	local readResult = Walls.Read(p, id)
	check("the find in the room reads", readResult == "Read", readResult)
	local gui = p:FindFirstChildOfClass("PlayerGui")
	local note = gui and gui:FindFirstChild("HiddenWallNote")
	local card = note and note:FindFirstChild("Card")
	check("the note shows the cord rack's title and lines", card ~= nil and card:FindFirstChild("Title").Text == wall.Prop.Title
		and card:FindFirstChild("Lines").Text == Kit.textOf(wall))
	check("reading pays nothing and sets nothing new", essence() == before and listed() == 1 and sets <= 1)
	standAt(Kit.Front - 8, true)

	-- The roadside notice (acceptance 6): raised with the wall, read by anyone, saving nothing.
	local clue = wall.Clue
	check("the row has a notice", clue ~= nil)
	if not clue then return end
	local notice = waitFor(function() return Walls.Clue(id) end, 10)
	check("the notice is raised with the wall", notice ~= nil)
	if not notice then return end
	local nParts, nPrompts, nOther = 0, 0, false
	for _, d in notice:GetDescendants() do
		if d:IsA("BasePart") then
			nParts += 1
			nOther = nOther or d.Material == Enum.Material.Neon
		elseif d:IsA("ProximityPrompt") then nPrompts += 1
		else nOther = true end
	end
	check("the notice is its four parts and one prompt, nothing Neon, lit or sounding", nParts == #Kit.Notice and nPrompts == 1 and not nOther,
		string.format("%d parts, %d prompts", nParts, nPrompts))
	check("the notice is untagged and streams atomically", not notice:HasTag(Kit.Tag)
		and notice.ModelStreamingMode == Enum.ModelStreamingMode.Atomic)
	local cframe = CFrame.new(clue.X, clue.Floor, clue.Z) * CFrame.Angles(0, math.rad(clue.Yaw), 0)
	pe.Root.Anchored = true
	pe.Model:PivotTo(CFrame.lookAt((cframe * CFrame.new(0, 3, -4)).Position, (cframe * CFrame.new(0, 3, 0)).Position))
	task.wait(0.3)
	local clueRead = Walls.ReadClue(p, id)
	check("the notice reads", clueRead == "Read", clueRead)
	local cgui = p:FindFirstChildOfClass("PlayerGui")
	local cnote = cgui and cgui:FindFirstChild("HiddenWallNote")
	local ccard = cnote and cnote:FindFirstChild("Card")
	check("the note shows the notice's title and line", ccard ~= nil and ccard:FindFirstChild("Title").Text == clue.Title
		and ccard:FindFirstChild("Lines").Text == clue.Line)
	check("reading the notice pays nothing and sets nothing", essence() == before and sets <= 1)
end)

-- Put everything back: ReadFind first, then the player.
WorldService.ReadFind = realReadFind
for _, fn in restore do
	local done, problem = pcall(fn)
	if not done then
		failures += 1
		log("FAIL restoring the player  (" .. tostring(problem) .. ")")
	end
end
if not ok then
	failures += 1
	log("ERROR " .. tostring(err))
end
check("ReadFind is the real one again", WorldService.ReadFind == realReadFind)
log(if failures == 0 then "PASS" else string.format("FAIL %d checks", failures))
script:SetAttribute("Done", true)

-- Studio Play probe for expansion card M3-01 ("Walls that remember", acceptance 4). Not a test suite: paste this as the
-- Source of a temporary Script in ServerScriptService during a one-player Play (an execute_luau require gets its own
-- module copies). Read the result from the script's "Log" and "Done" attributes.
-- It moves the player in front of the Bellwood wall, waits for the wall to stream in, checks its budget, swings three
-- real Light attacks at the seal (CharacterService's whiff path, as a player's own swings arrive), checks the count
-- rises one a swing, the third saves the discovery once, the server seal stays solid for everyone, and the find in the
-- room reads. A profile that already opened the wall gets a NOTE and the "stays open" checks instead.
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

local ok, err = pcall(function()
	local SSS, RS, Players = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("Players")
	local Services = SSS.AsurasPath.Services
	local Chars = require(Services.CharacterService)
	local WorldService = require(Services.WorldService)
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

	local wall = Kit.byId("BellwoodHiddenRoom")
	local frame = CFrame.new(wall.X, wall.Floor, wall.Z) * CFrame.Angles(0, math.rad(wall.Yaw), 0)
	-- In front of the seal, 2 studs out from the face, facing into the wall.
	local function standAt(lz, inward)
		local at = (frame * CFrame.new(0, 3, lz)).Position
		local toward = (frame * CFrame.new(0, 3, lz + (if inward then 1 else -1))).Position
		pe.Root.Anchored = true
		pe.Model:PivotTo(CFrame.lookAt(at, toward))
		task.wait(0.3)
	end
	standAt(Kit.Front - 8, true) -- on the road side first, so the wall streams in before the swings
	pe.Fighter.KOProtected = true

	local model = waitFor(function() return Walls.Model(wall.Id) end, 90)
	check("the Bellwood wall is raised near the player", model ~= nil)
	if not model then return end
	-- Warm-up swing out of reach: the first swing after a long teleport ends with no blade tip (Studio, 10 Dec), so it
	-- would read as Short and every later swing would look one late.
	Chars.PushIntent(pid, "Light")
	task.wait(1.2)
	local parts, sounds, prompts = 0, 0, 0
	local neon = false
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			neon = neon or d.Material == Enum.Material.Neon
		elseif d:IsA("Sound") then sounds += 1
		elseif d:IsA("ProximityPrompt") then prompts += 1 end
	end
	check("the wall is within budget", parts <= Kit.MaxParts and sounds <= Kit.MaxSounds and parts == #Kit.partsOf(wall),
		string.format("%d parts, %d sounds", parts, sounds))
	check("the wall streams as one Atomic model, tagged", model.ModelStreamingMode == Enum.ModelStreamingMode.Atomic
		and model:HasTag(Kit.Tag) and prompts == 1)
	check("no wall part is Neon", not neon)
	local function sealsSolid()
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d:GetAttribute(Kit.RoleAttribute) == "Seal" and not (d.CanCollide and d.Transparency == 0) then
				return false
			end
		end
		return true
	end
	check("the server seal stands solid", sealsSolid())

	local function listed()
		return select(2, string.gsub("," .. (p:GetAttribute("AsuraDiscoveries") or "") .. ",", "," .. wall.Id .. ",", ""))
	end
	local function essence()
		return (p:GetAttribute("AsuraEssence") or 0) + (p:GetAttribute("AsuraUnbanked") or 0)
	end
	local before = essence()
	local already = s.Discoveries[wall.Id] == true
	standAt(Kit.Front - 2, true)
	if already then
		log("NOTE this profile already opened " .. wall.Id .. "; checking that it stays open (as on any later visit)")
		check("the wall is open for this player on join", Walls.IsOpen(pid, wall.Id) and listed() == 1)
		Chars.PushIntent(pid, "Light")
		task.wait(1.2)
		check("a swing at an opened wall counts nothing", Walls.Hits(pid, wall.Id) == 0 and listed() == 1)
	else
		check("before any swing the wall is shut", not Walls.IsOpen(pid, wall.Id) and Walls.Hits(pid, wall.Id) == 0 and listed() == 0)
		-- Facing away: a real swing that does not count.
		standAt(Kit.Front - 2, false)
		Chars.PushIntent(pid, "Light")
		task.wait(1.2)
		check("a swing with the back to the wall does not count", Walls.Hits(pid, wall.Id) == 0, Walls.Hits(pid, wall.Id))
		standAt(Kit.Front - 2, true)
		for n = 1, 2 do
			Chars.PushIntent(pid, "Light")
			task.wait(1.2)
			check(string.format("swing %d at the crack counts", n), Walls.Hits(pid, wall.Id) == n and not Walls.IsOpen(pid, wall.Id),
				Walls.Hits(pid, wall.Id))
		end
		check("nothing is saved before the third swing", listed() == 0 and not s.Discoveries[wall.Id])
		Chars.PushIntent(pid, "Light")
		task.wait(2) -- the flag commits through the save queue
		check("the third swing opens the wall for this player", Walls.IsOpen(pid, wall.Id) and Walls.Hits(pid, wall.Id) == 0)
		check("opening sets the discovery once", s.Discoveries[wall.Id] == true and listed() == 1, listed())
		Chars.PushIntent(pid, "Light")
		task.wait(1.2)
		check("a fourth swing saves nothing more", listed() == 1 and Walls.Hits(pid, wall.Id) == 0)
	end
	check("the server seal stays solid for everyone after the opening", sealsSolid())
	check("opening pays no Essence", essence() == before, essence() - before)

	-- The find, from inside the room (the client lets this player through; the probe moves the root).
	standAt(1, true)
	local read = Walls.Read(p, wall.Id)
	check("the find in the room reads", read == "Read", read)
	local gui = p:FindFirstChildOfClass("PlayerGui")
	local note = gui and gui:FindFirstChild("HiddenWallNote")
	check("the note opens in the reader's PlayerGui", note ~= nil and note:IsA("BillboardGui"))
	task.wait(3) -- hold the note so the client probe m3_01_walls_textfit can sample it (an unfocused client is slow)
	local body = note and note:FindFirstChild("Lines", true)
	local card = note and note:FindFirstChild("Card")
	check("the lines fit the card", body ~= nil and card ~= nil and body.TextFits
		and body.TextBounds.Y <= card.AbsoluteSize.Y and body.TextBounds.X <= card.AbsoluteSize.X,
		body and string.format("fits=%s bounds=%s card=%s size=%s", tostring(body.TextFits), tostring(body.TextBounds),
			tostring(card and card.AbsoluteSize), tostring(body.TextSize)))
	check("reading pays nothing and saves nothing new", essence() == before and listed() == 1)
	standAt(Kit.Front - 8, true)
	pe.Root.Anchored = false
	pe.Fighter.KOProtected = false
	log(if failures == 0 then "PASS" else string.format("FAIL %d checks", failures))
end)
if not ok then log("ERROR " .. tostring(err)) end
script:SetAttribute("Done", true)

-- Studio Play probe for expansion card M5-03 ("Bowl Memories: three cracked bowls", acceptance 5). Not a test suite:
-- paste this as the Source of a temporary Script in ServerScriptService during a one-player Play (an execute_luau
-- require gets its own module copies, and this probe must share WorldService with the running server). Read the result
-- from the script's "Log" and "Done" attributes; "Stage" names the step in progress. The offline half is
-- tools/test_bowl_memories.luau.
--
-- It never writes the saved profile: it refuses to run unless PersistenceService.IsMock (Studio's in-memory store). A
-- bowl's first touch saves its discovery and pays Kit.Essence together through WorldService.ReadPaidFind (decision
-- D12), so the probe wraps ReadPaidFind to count its calls and calls the real one through on the mock store; the real
-- ReadPaidFind goes back at the end, the three bowls' live Discoveries entries are put back as they were and
-- WorldService.Refresh republishes them. The mock store keeps the finds and the paid Essence until Play stops, so run
-- it once per Play: a second run in the same Play fails its first-find checks; stop Play between runs.
--
-- For each bowl it moves the player in front of it, waits for it to stream in (its region's terrain first), checks the
-- budget (12 parts at most, no sound, nothing that glows) and that the footing sits in the ground, then touches it
-- through the prompt's own server path (BowlMemoryService.Touch): the first touch reads, marks the flag once and shows
-- the line on that player's card; a touch at once again is refused by the repeat guard; a later touch is Known and
-- marks nothing more; the first touch pays Kit.Essence once and the later ones pay nothing. From too far a touch does
-- nothing.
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

local held, koWas, s = nil, nil, nil
local WorldService, realReadPaid = nil, nil
local had, ids, restore = {}, {}, false
local stubCalls = 0
local ok, err = pcall(function()
	local SSS, RS, Players = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("Players")
	local Services = SSS.AsurasPath.Services
	local Chars = require(Services.CharacterService)
	WorldService = require(Services.WorldService)
	local Bowls = require(Services.BowlMemoryService)
	local Kit = require(RS.AsurasPath.Shared.BowlMemories)

	stage("setup")
	assert(require(SSS.AsurasPath.Services.PersistenceService).IsMock, "refusing: the store is live, not Studio's mock")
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

	-- Counts the paid-find calls and passes them through to the real one (mock store only, asserted above).
	realReadPaid = WorldService.ReadPaidFind
	WorldService.ReadPaidFind = function(userId, id, reward)
		stubCalls += 1
		check(id .. ": the find pays Kit.Essence", reward == Kit.Essence, reward)
		return realReadPaid(userId, id, reward)
	end
	for _, bowl in Kit.Bowls do
		table.insert(ids, bowl.Id)
		had[bowl.Id] = s.Discoveries[bowl.Id]
		s.Discoveries[bowl.Id] = nil -- each bowl reads as a first find for the run; put back at the end
	end
	restore = true

	local function frameOf(at)
		return CFrame.new(at.X, at.Floor, at.Z) * CFrame.Angles(0, math.rad(at.Yaw), 0)
	end
	-- Stands the player at (lx, lz) in a bowl's frame, facing into it.
	local function standAt(at, lx, lz)
		local frame = frameOf(at)
		local from = (frame * CFrame.new(lx, 3, lz)).Position
		local toward = (frame * CFrame.new(lx, 3, lz + 1)).Position
		pe.Root.Anchored = true
		pe.Model:PivotTo(CFrame.lookAt(from, toward))
		task.wait(0.3)
	end
	local function essence()
		return (p:GetAttribute("AsuraEssence") or 0) + (p:GetAttribute("AsuraUnbanked") or 0)
	end
	local function noteLine()
		local gui = p:FindFirstChildOfClass("PlayerGui")
		local note = gui and gui:FindFirstChild("BowlMemoryNote")
		local line = note and note:FindFirstChild("Line", true)
		return if line then line.Text else nil
	end

	for _, bowl in Kit.Bowls do
		stage(bowl.Id)
		local at = bowl.Site
		standAt(at, 0, -at.Foot[2] / 2 - 10) -- on the road side first, so the bowl streams in
		local model = waitFor(function() return Bowls.Model(bowl.Id) end, 120)
		check(bowl.Id .. ": raised near the player", model ~= nil)
		if not model then continue end
		local count, sounds, glow = 0, 0, false
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				count += 1
				glow = glow or d.Material == Enum.Material.Neon
			elseif d:IsA("Sound") then sounds += 1
			elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Fire") or d:IsA("Smoke") then glow = true end
		end
		check(bowl.Id .. ": within budget, no sound", count == #bowl.Parts and count <= Kit.MaxParts and sounds == 0,
			string.format("%d parts, %d sounds", count, sounds))
		check(bowl.Id .. ": nothing glows or emits", not glow)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { model, p.Character }
		local seated, worst = true, 0
		for _, corner in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			local origin = (frameOf(at) * CFrame.new(corner[1] * at.Foot[1] / 2 * 0.9, 0.5, corner[2] * at.Foot[2] / 2 * 0.9)).Position
			local hit = workspace:Raycast(origin, Vector3.new(0, -8, 0), params)
			local depth = if hit then origin.Y - hit.Position.Y else math.huge
			worst = math.max(worst, depth)
			seated = seated and hit ~= nil and hit.Instance:IsA("Terrain") and depth <= 3.5
		end
		check(bowl.Id .. ": the footing sits in the ground", seated, string.format("deepest ground %.2f below the floor", worst))
		local prop = model:FindFirstChild(Kit.Prop)
		local prompt = prop and prop:FindFirstChildOfClass("ProximityPrompt")
		check(bowl.Id .. ": the bowl carries its prompt", prompt ~= nil and prompt.ActionText == Kit.Action and prompt.ObjectText == Kit.Object)

		local calls = stubCalls
		standAt(at, 0, -(Kit.TouchDistance + 8))
		check(bowl.Id .. ": from too far a touch does nothing", Bowls.Touch(p, bowl.Id) == "TooFar" and stubCalls == calls)
		standAt(at, 0, -at.Foot[2] / 2 - 2)
		check(bowl.Id .. ": the bowl is in reach on foot", prop ~= nil and (pe.Root.Position - prop.Position).Magnitude <= Kit.TouchDistance,
			prop and (pe.Root.Position - prop.Position).Magnitude)
		local before = essence()
		local result = Bowls.Touch(p, bowl.Id) -- the prompt's Triggered handler calls this
		check(bowl.Id .. ": the first touch reads", result == "Read", result)
		check(bowl.Id .. ": a touch at once again is refused", Bowls.Touch(p, bowl.Id) == "Busy" and stubCalls == calls + 1)
		check(bowl.Id .. ": the flag is marked once", waitFor(function() return s.Discoveries[bowl.Id] end, 5) == true and stubCalls == calls + 1, stubCalls - calls)
		check(bowl.Id .. ": its line shows", noteLine() == bowl.Line, noteLine())
		task.wait(0.5)
		check(bowl.Id .. ": a later touch is Known and marks nothing more", Bowls.Touch(p, bowl.Id) == "Known" and stubCalls == calls + 2)
		task.wait(0.5)
		check(bowl.Id .. ": pays Kit.Essence once", waitFor(function() return essence() == before + Kit.Essence end, 5) == true, essence() - before)
		task.wait(0.6)
		local paid = essence()
		check(bowl.Id .. ": a later touch pays nothing", Bowls.Touch(p, bowl.Id) == "Known" and essence() == paid, essence() - paid)
	end
	stage("restoring")
end)
if WorldService and realReadPaid then
	WorldService.ReadPaidFind = realReadPaid
end
if restore and s then
	pcall(function()
		for _, id in ids do s.Discoveries[id] = had[id] end
		WorldService.Refresh(s.UserId)
	end)
	check("ReadPaidFind and the three Discoveries entries are back as they were", WorldService.ReadPaidFind == realReadPaid and (function()
		for _, id in ids do
			if s.Discoveries[id] ~= had[id] then return false end
		end
		return true
	end)())
	log("NOTE the finds and the paid Essence went to Studio's mock store only (IsMock), gone when Play stops")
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

-- Paste into a temporary server Script during a fresh one-player Studio Play. Read Result, Log and Done on the Script.
-- The service keeps heard halves in memory for the rest of Play. Start a fresh Play before running the probe again.
local logLines = {}
local failures = 0
local function log(line)
	table.insert(logLines, line)
	script:SetAttribute("Log", table.concat(logLines, "\n"))
end
local function check(name, condition, detail)
	if condition then
		log("PASS " .. name)
	else
		failures += 1
		log("FAIL " .. name .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
	end
end
local function waitFor(getValue, seconds)
	local deadline = os.clock() + seconds
	repeat
		local value = getValue()
		if value then return value end
		task.wait(0.2)
	until os.clock() >= deadline
	return nil
end

local saved, world, originalReadFind
local ok, problem = pcall(function()
	local services = game:GetService("ServerScriptService").AsurasPath.Services
	local shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
	local players = game:GetService("Players")
	local chars = require(services.CharacterService)
	local birds = require(shared.WitnessBirds)
	local crows = require(services.WitnessBirdService)
	world = require(services.WorldService)
	-- Studio item 7 (8 Dec): stand at a post only once every region's terrain is written. On unwritten ground Overworld
	-- returns the player to an altar, and the post never streams.
	local map = workspace:WaitForChild("Map_Overworld", 60)
	local readyBy = os.clock() + 400
	while map and not map:GetAttribute("AllReadySeconds") and os.clock() < readyBy do task.wait(1) end
	local player = assert(waitFor(function()
		local list = players:GetPlayers()
		return if #list == 1 then list[1] else nil
	end, 45), "run in one-player Play")
	local userId = player.UserId
	local entity = assert(waitFor(function()
		local e = chars.GetEntity(userId)
		return if e and e.Root and e.Model and e.Fighter then e else nil
	end, 30), "no player entity")
	local session = assert(waitFor(function() return world.GetSession(userId) end, 30), "no world session")
	local story = assert(birds.story("TheSameQuestion"), "missing TheSameQuestion")
	local frost = assert(birds.byId("CrowCountFrost"), "missing Frostmere crow")
	local salt = assert(birds.byId("CrowCountSalt"), "missing Saltreach crow")
	assert(not crows.Heard(player, frost.Id) and not crows.Heard(player, salt.Id), "start a fresh Play before hearing either half")

	local root, model, fighter = entity.Root, entity.Model, entity.Fighter
	local discoveries = player:GetAttribute("AsuraDiscoveries")
	local banked, unbanked = player:GetAttribute("AsuraEssence"), player:GetAttribute("AsuraUnbanked")
	local sessionUnbanked = session.Unbanked
	local originalFlag = session.Discoveries[story.Id]
	saved = { Player = player, Root = root, Model = model, Fighter = fighter, Pivot = model:GetPivot(), Anchored = root.Anchored,
		Linear = root.AssemblyLinearVelocity, Angular = root.AssemblyAngularVelocity, KOProtected = fighter.KOProtected,
		Discoveries = discoveries, Heard = player:GetAttribute(birds.HeardAttribute), HeardAttribute = birds.HeardAttribute }
	fighter.KOProtected = true
	root.Anchored = true

	local flags = birds.parseFound(discoveries)
	flags[story.Id] = nil
	local function publishFlags()
		local ids = {}
		for id in flags do table.insert(ids, id) end
		table.sort(ids)
		player:SetAttribute("AsuraDiscoveries", table.concat(ids, ","))
	end
	local calls, writes = 0, 0
	originalReadFind = world.ReadFind
	world.ReadFind = function(id, find, after)
		if id ~= userId or find ~= story.Id then return originalReadFind(id, find, after) end
		calls += 1
		if flags[find] then return "Known" end
		flags[find] = true
		writes += 1
		publishFlags()
		return "Read"
	end
	publishFlags()

	local function frameOf(site)
		return CFrame.new(site.X, site.Floor, site.Z)*CFrame.Angles(0, math.rad(site.Yaw), 0)
	end
	local function standAt(crow, offset)
		assert(player.Character == model and root.Parent == model, "player respawned during probe")
		local frame = frameOf(crow.Site)
		local from = (frame*CFrame.new(0, 3, -offset)).Position
		local toward = (frame*CFrame.new(0, 3, 0)).Position
		model:PivotTo(CFrame.lookAt(from, toward))
		task.wait(0.3)
	end
	local function visit(crow)
		standAt(crow, 12)
		local post = assert(waitFor(function() return crows.Model(crow.Id) end, 120), crow.Id .. " did not stream in")
		local parts, other, neon = 0, 0, false
		for _, d in post:GetDescendants() do
			if d:IsA("BasePart") then
				parts += 1
				neon = neon or d.Material == Enum.Material.Neon
			elseif not d:IsA("ProximityPrompt") then
				other += 1
			end
		end
		check(crow.Id .. " has the kit's five-part post", parts == 5 and parts == #birds.postRows(crow) and other == 0 and not neon)
		local pole = post:FindFirstChild(birds.Prop)
		local prompt = pole and pole:FindFirstChildOfClass("ProximityPrompt")
		check(crow.Id .. " carries the Listen prompt", prompt and prompt.ActionText == "Listen" and prompt.RequiresLineOfSight
			and prompt.MaxActivationDistance == birds.ListenDistance)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { post, model }
		local at, seated = crow.Site, true
		local frame = frameOf(at)
		for _, corner in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
			local origin = (frame*CFrame.new(corner[1]*at.Foot[1]*0.45, 0.5, corner[2]*at.Foot[2]*0.45)).Position
			local hit = workspace:Raycast(origin, Vector3.new(0, -8, 0), params)
			seated = seated and hit ~= nil and hit.Instance:IsA("Terrain") and origin.Y - hit.Position.Y <= 3.5
		end
		check(crow.Id .. " footing is seated in terrain", seated)
		standAt(crow, 3)
	end
	local function listen(crow)
		local before = player:GetAttribute(birds.HeardAttribute)
		local result = crows.Listen(player, crow.Id) -- Same handler as the Listen prompt.
		local heard = player:GetAttribute(birds.HeardAttribute)
		check(crow.Id .. " tells the client which line was heard", birds.parseHeard(heard) == crow.Id and heard ~= before)
		return result
	end
	local function flagCount()
		local raw = player:GetAttribute("AsuraDiscoveries") or ""
		local count = 0
		for id in raw:gmatch("[^,]+") do
			if id == story.Id then count += 1 end
		end
		return count
	end
	visit(frost)
	local first = listen(frost)
	check("Frostmere alone sets no flag", first == "Half" and crows.Heard(player, frost.Id) and calls == 0 and flagCount() == 0, first)
	visit(salt)
	local second = listen(salt)
	check("Saltreach completes the story once", second == "Read" and crows.Heard(player, salt.Id) and calls == 1 and writes == 1 and flagCount() == 1, second)
	task.wait(0.6)
	local repeatResult = listen(salt)
	check("a repeat saves nothing", repeatResult == "Known" and calls == 2 and writes == 1 and flagCount() == 1, repeatResult)
	check("the profile's discovery flag was left alone", session.Discoveries[story.Id] == originalFlag)
	check("no Essence moved", player:GetAttribute("AsuraEssence") == banked and player:GetAttribute("AsuraUnbanked") == unbanked
		and session.Unbanked == sessionUnbanked)
end)

if originalReadFind then world.ReadFind = originalReadFind end
if saved then
	local restored, err = pcall(function()
		saved.Player:SetAttribute("AsuraDiscoveries", saved.Discoveries)
		saved.Player:SetAttribute(saved.HeardAttribute, saved.Heard)
	end)
	check("restored the player's discovery and heard attributes", restored, err)
	restored, err = pcall(function()
		saved.Fighter.KOProtected = saved.KOProtected
		if saved.Root.Parent and saved.Model.Parent then
			saved.Model:PivotTo(saved.Pivot)
			saved.Root.Anchored = saved.Anchored
			saved.Root.AssemblyLinearVelocity = saved.Linear
			saved.Root.AssemblyAngularVelocity = saved.Angular
		end
	end)
	check("restored the player's pose, velocity and protection", restored, err)
end
if not ok then check("probe completed", false, problem) end
local result = if failures == 0 then "PASS" else "FAIL"
log(result)
script:SetAttribute("Result", result)
script:SetAttribute("Done", true)

-- Add as a temporary ServerScriptService Script during Windows Studio Play.
-- Use fresh test profiles. Start with the clients at the Hermit's hut, one able to pay 80 Essence.
-- Check Log for each instruction. Set the script's DespawnOnly attribute to true for a separate teardown run.
local lines, failures = {}, 0
local function log(line)
	table.insert(lines, line)
	script:SetAttribute("Log", table.concat(lines, "\n"))
end

local function check(label, condition, detail)
	if not condition then failures += 1 end
	log((if condition then "PASS " else "FAIL ") .. label .. (if detail then " (" .. tostring(detail) .. ")" else ""))
end

local function waitFor(test, seconds)
	local deadline = os.clock() + seconds
	repeat
		local value = test()
		if value then return value end
		task.wait(0.2)
	until os.clock() >= deadline
	return nil
end

local disconnect
local ok, problem = pcall(function()
	local Players = game:GetService("Players")
	local Shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
	local Services = game:GetService("ServerScriptService").AsurasPath.Services
	local Crews = require(Shared.RobberCrews)
	local Overworld = require(Shared.Overworld)
	local Definitions = require(Shared.WorldDefinitions)
	local Characters = require(Services.CharacterService)
	local AI = require(Services.AIService)
	local World = require(Services.WorldService)
	local CrewService = require(Services.RobberCrewService)
	local Profiles = require(Services.PersistenceService)
	local Dialogue = require(Services.DialogueActions)
	local Catalog = require(Shared.NarrativeCatalog)
	local PartyScaling = require(Shared.PartyScaling)
	local map = assert(workspace:WaitForChild(Overworld.Root, 60))

	local function assets(player)
		local id = player.UserId
		local profile, session = Profiles.Get(id), World.GetSession(id)
		return profile.qiEssence + session.Unbanked, (profile.inventory.Materials.SpiritIronOre or 0) + session.PendingOre
	end

	local players = Players:GetPlayers()
	assert(#players == 1 or #players == 2, "Start Play with one or two admitted clients")
	local hermit = Catalog.NPCs.Hermit
	local point = Vector3.new(hermit.X, hermit.Y, hermit.Z)
	assert(waitFor(function()
		for _, player in players do
			if not World.GetSession(player.UserId) or not Dialogue.near(player, point) then return false end
		end
		return true
	end, 60), "Bring both clients to the Hermit before starting")

	local buyer = players[1]
	if assets(buyer) < Crews.Price and players[2] then buyer = players[2] end
	local before = assets(buyer)
	assert(before >= Crews.Price, "One client needs 80 Essence")
	log("At the Hermit, buy the rumour with " .. buyer.Name .. ". The first offer can take ten minutes.")
	assert(waitFor(function() return assets(buyer) == before - Crews.Price end, 630), "No 80-Essence rumour purchase observed")
	check("the rumour cost 80 Essence", assets(buyer) == before - 80)
	for _, player in players do
		local balance = assets(player)
		if balance < Crews.Price and player ~= buyer then
			local bought, message = Dialogue.rumour(player, "Hermit", function()
				return Dialogue.near(player, point)
			end)
			check("the other player cannot buy with less than 80", not bought and message == Crews.Lines.Cost and assets(player) == balance, message)
		end
	end

	local function camps()
		local found = {}
		for _, model in map:GetChildren() do
			if model:GetAttribute(Crews.Attribute) then table.insert(found, model) end
		end
		return found
	end

	log("Follow the rumour from the road. Look for a spade, torn sack and oil stain. Wait just outside the camp.")
	local camp = assert(waitFor(function() return camps()[1] end, Crews.WaitMax), "No camp model found")
	local raisedAt = os.clock()
	check("there is one crew camp and it streams atomically", #camps() == 1 and camp.ModelStreamingMode == Enum.ModelStreamingMode.Atomic)
	local parts, lights, sounds, forbidden = 0, 0, 0, 0
	for _, child in camp:GetDescendants() do
		if child:IsA("BasePart") then
			parts += 1
			if child.Material == Enum.Material.Neon then forbidden += 1 end
		elseif child:IsA("Light") then
			lights += 1
		elseif child:IsA("Sound") then
			sounds += 1
		elseif child:IsA("ParticleEmitter") then
			forbidden += 1
		end
	end
	check("camp and trail budget", parts == Crews.partCount() and parts <= 60 and lights == 1 and sounds == 1 and forbidden == 0,
		string.format("%d parts / %d lights / %d sounds / %d Neon or particle descendants", parts, lights, sounds, forbidden))

	local tally = assert(camp:FindFirstChild(Crews.Prompt))
	check("the three trail markers are present", camp:FindFirstChild("TrackSpadeBlade")
		and camp:FindFirstChild("TrackTornSack") and camp:FindFirstChild("TrackOilStain"))
	local site
	local region = Crews.Regions.AridBasin
	for _, candidate in region.Sites do
		if candidate.Id == camp:GetAttribute(Crews.Attribute) then site = candidate end
	end
	assert(site, "Unknown site")
	local foes, rows = {}, {}
	local terrain = RaycastParams.new()
	terrain.FilterType = Enum.RaycastFilterType.Include
	terrain.FilterDescendantsInstances = { workspace.Terrain }
	terrain.IgnoreWater = true
	for i = 1, Crews.CrewSize do
		local spawnId = camp.Name .. "_" .. i
		local row = assert(Definitions.spawnById(spawnId), "Missing crew spawn row")
		check("digger " .. i .. " uses the common row", row.Mob == Crews.Foe)
		local p = row.Placement
		local hit = workspace:Raycast(Vector3.new(p.X, p.Y + 8, p.Z), Vector3.new(0, -20, 0), terrain)
		check("digger " .. i .. " has a terrain home", hit and hit.Normal.Y >= 0.7 and math.abs(p.Y - hit.Position.Y - 3) < 0.1)
		rows[spawnId] = row
	end
	local entities = workspace:FindFirstChild("Entities", true)
	for _, model in assert(entities):GetChildren() do
		local spawnId = model:GetAttribute("AsuraSpawn")
		if rows[spawnId] then foes[spawnId] = model end
	end
	if script:GetAttribute("DespawnOnly") then
		log("Leave all diggers alive. Move all clients more than 420 studs from the camp.")
		local leftAt = assert(waitFor(function()
			for _, p in Players:GetPlayers() do
				local e = Characters.GetEntity(p.UserId)
				if e and e.Fighter.State ~= "KO" then
					local at = e.Root.Position
					if Vector2.new(at.X - site.X, at.Z - site.Z).Magnitude <= Crews.Leave then return nil end
				end
			end
			return os.clock()
		end, 120), "A client never left the camp")
		check("camp still exists just after the last client leaves", camp.Parent == map)
		check("camp is destroyed after the grace period", waitFor(function() return camp.Parent == nil end, Crews.Grace + 4))
		check("camp was not destroyed early", os.clock() - leftAt >= Crews.Grace - 1)
		for spawnId in rows do
			local foe = foes[spawnId]
			check(spawnId .. " removed with its row and readiness flag",
				foe and foe.Parent == nil and not Definitions.spawnById(spawnId) and not map:GetAttribute("SiteReady_Spawn_" .. spawnId))
		end
		log("Stay away from the camp sites. The next rumour should open six to ten minutes after the previous spawn.")
		local earliest, latest = raisedAt + Crews.Interval.Min, raisedAt + Crews.Interval.Max
		local observed = waitFor(function()
			if CrewService.CanBuyRumour(buyer) or #camps() > 0 then return os.clock() end
			return nil
		end, math.max(0, latest + 2 - os.clock()))
		check("no crew or rumour reappears before six minutes", observed == nil or observed >= earliest - 1)
		check("the next rumour is available by ten minutes and still requires an approach",
			observed and observed <= latest + 2 and CrewService.CanBuyRumour(buyer) and #camps() == 0,
			observed and string.format("%.1f s since spawn", observed - raisedAt))
		return
	end

	local earned, essenceBefore, oreBefore, down, eligible = {}, {}, {}, {}, {}
	for _, player in players do
		World.Flush(player.UserId, 5)
		local id = player.UserId
		essenceBefore[id], oreBefore[id] = assets(player)
		earned[id] = 0
	end
	disconnect = Characters.Subscribe(function(event)
		if event.Kind ~= "KO" then return end
		local agent, victim = AI.GetAgent(event.Target), Characters.GetEntity(event.Target)
		local spawnId = agent and agent.SpawnId
		if not rows[spawnId] or down[spawnId] or not victim then return end
		down[spawnId] = true
		table.clear(eligible)
		for _, player in players do
			local id = player.UserId
			local entity = Characters.GetEntity(id)
			local near = entity and entity.Fighter.State ~= "KO" and not entity.Respawning and not Characters.IsInDuel(id)
				and (entity.Root.Position - victim.Root.Position).Magnitude <= PartyScaling.RADIUS
			local contributed = AI.Earned(event.Target, id, event.Source)
			eligible[id] = near and contributed
			if contributed and (id == event.Source or near) then
				earned[id] += 1
			end
		end
	end)

	log("Fight the three diggers with real attacks. Both clients should contribute at least a tenth of the last digger's damage.")
	assert(waitFor(function()
		for spawnId in rows do if not down[spawnId] then return false end end
		return true
	end, 180), "The crew fight did not finish")
	for _, player in players do
		local id = player.UserId
		World.Flush(id, 5)
		local essence, ore = assets(player)
		local extraEssence = essence - essenceBefore[id] - earned[id] * Definitions.Mobs[Crews.Foe].Essence
		local extraOre = ore - oreBefore[id] - earned[id]
		local correct = if eligible[id] then extraEssence >= 10 and extraEssence <= 20 and extraOre >= 1 and extraOre <= 2
			else extraEssence == 0 and extraOre == 0
		check(player.Name .. " received the expected completion bonus", earned[id] > 0 and correct,
			string.format("%d kills credited, %d bonus Essence, %d bonus ore", earned[id], extraEssence, extraOre))
		check(player.Name .. " never received a miniboss flag", not World.GetSession(id).Minibosses[Crews.Foe])
	end

	assert(tally.Parent, "The tally board disappeared before it could be read")
	local beforeRead = {}
	for _, player in players do
		beforeRead[player.UserId] = assets(player)
		check(player.Name .. " has not read this crew tally before", not World.GetSession(player.UserId).Discoveries[region.Discovery])
	end
	log("Each contributor should read the tally using the prompt.")
	check("the tally is recorded independently for both contributors", waitFor(function()
		for _, player in players do
			if not World.GetSession(player.UserId).Discoveries[region.Discovery] then return false end
		end
		return true
	end, 60))
	for _, player in players do
		World.Flush(player.UserId, 5)
		check(player.Name .. " gained no Essence for reading", assets(player) == beforeRead[player.UserId])
	end
end)

if disconnect then disconnect() end
if not ok then
	log("ERROR " .. tostring(problem))
	failures += 1
end
log(if failures == 0 then "PASS" else string.format("FAIL %d checks", failures))
script:SetAttribute("Done", true)

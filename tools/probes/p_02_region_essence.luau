-- Studio check for P-02 (region Essence), one player, first run in queue item 7 (8 Dec 2026). Not a suite: copy it to a
-- `.server.luau` name and inject it with tools/qa/qa_inject.py in Play, then read the Script's Log and Done attributes.
-- The discovery sweep runs every 60 server ticks, so each find waits up to 60 s. Not yet covered: Essence at each first kindle.
-- 1. Live agents: a Forest spawn and a Snowfields spawn of the same mob carry base x 1 and base x 1.5 Essence.
-- 2. Place find: the player is moved onto an undiscovered landmark in two regions; each first find pays
--    regionEssence(PlaceEssence, region) once, and standing there again pays nothing.
local lines, failures = {}, 0
local function log(s) table.insert(lines, s) script:SetAttribute("Log", table.concat(lines, "\n")) end
local function check(label, ok, detail)
	if not ok then failures += 1 end
	log((if ok then "PASS " else "FAIL ") .. label .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
end
local function waitFor(fn, seconds)
	local deadline = os.clock() + seconds
	repeat local v = fn() if v then return v end task.wait(0.2) until os.clock() >= deadline
	return nil
end
local ok, problem = pcall(function()
	local Players = game:GetService("Players")
	local Shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
	local Services = game:GetService("ServerScriptService").AsurasPath.Services
	local Progression = require(Shared.ProgressionRules)
	local Defs = require(Shared.WorldDefinitions)
	local Overworld = require(Shared.Overworld)
	local AI = require(Services.AIService)
	local World = require(Services.WorldService)
	local player = assert(Players:GetPlayers()[1], "no player")
	local s = assert(World.GetSession(player.UserId), "no world session")

	-- 1. the same mob in Forest and in Snowfields
	local byMob = {}
	for _, row in Defs.Spawns do
		byMob[row.Mob] = byMob[row.Mob] or {}
		byMob[row.Mob][row.Region] = byMob[row.Mob][row.Region] or row
	end
	local pair
	for mob, regions in byMob do
		if regions.Forest and regions.Snowfields then pair = { mob, regions.Forest, regions.Snowfields } break end
	end
	if not pair then
		for mob, regions in byMob do
			if regions.Forest then for region, row in regions do if region ~= "Forest" then pair = { mob, regions.Forest, row } break end end end
			if pair then break end
		end
	end
	assert(pair, "no mob spawned in Forest and another region")
	local base = Defs.Mobs[pair[1]].Essence
	for i = 2, 3 do
		local row = pair[i]
		local id = AI.SpawnMob(row.Id)
		local agent = id and AI.GetAgent(id)
		local want = Progression.regionEssence(base, row.Region)
		check(string.format("%s at %s (%s): live agent Essence %s = %d x %s", pair[1], row.Id, row.Region,
			tostring(agent and agent.Essence), base, tostring(Progression.RegionEssence[row.Region])),
			agent ~= nil and agent.Essence == want and agent.Region == row.Region, want)
		if id then AI.ResetMob(row.Id) end
	end

	-- 2. two first finds
	local char = assert(player.Character, "no character")
	local root = char:WaitForChild("HumanoidRootPart")
	local home = root.CFrame
	root.Anchored = true
	local function total() return (player:GetAttribute("AsuraEssence") or 0) + (player:GetAttribute("AsuraUnbanked") or 0) end
	local done = {}
	for _, region in { "Forest", "Snowfields" } do
		local pick
		for id, lm in Overworld.Landmarks do
			if lm.Region == region and not s.Discoveries[id] and not done[region] then
				local hits = Overworld.revealedAt(lm.Position.X, lm.Position.Y, lm.Position.Z)
				if #hits == 1 and hits[1] == id then pick = { id, lm } break end
			end
		end
		if not pick then log("NOTE no undiscovered lone landmark in " .. region) continue end
		done[region] = true
		local id, lm = pick[1], pick[2]
		local before = total()
		root.CFrame = CFrame.new(lm.Position.X, lm.Position.Y + 80, lm.Position.Z)
		local got = waitFor(function() return total() ~= before end, 60)
		task.wait(2)
		local want = Progression.regionEssence(Progression.PlaceEssence, region)
		check(string.format("first find %s (%s) pays %d", id, region, want), got and total() - before == want, total() - before)
		check(id .. " is recorded", s.Discoveries[id] == true)
		local after = total()
		root.CFrame = home task.wait(1)
		root.CFrame = CFrame.new(lm.Position.X, lm.Position.Y + 80, lm.Position.Z) task.wait(25)
		check(id .. " a second visit pays nothing", total() == after, total() - after)
	end
	root.CFrame = home
	root.Anchored = false
end)
if not ok then failures += 1 log("ERROR " .. tostring(problem)) end
log(if failures == 0 then "PASS" else string.format("FAIL %d checks", failures))
script:SetAttribute("Done", true)

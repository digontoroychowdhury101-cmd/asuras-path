-- In fresh one-player Studio Play, paste this into a temporary Script in ServerScriptService.
-- The Script shares the server's service modules. Read its Stage, Log, Result and Done attributes.
-- Before starting it, run this in the Play client's command bar. Take a still at the first bubble.
--   task.spawn(function()
--       local p = game:GetService("Players").LocalPlayer
--       local figures, last, said, ended = 0, nil, {}, false
--       local deadline = os.clock() + 200
--       repeat
--           local figure = workspace:FindFirstChild("BowlMemoryFigure")
--           local bubble = p.PlayerGui:FindFirstChild("BowlMemoryBubble")
--           if figure and figure ~= last then
--               figures += 1
--               assert(figures == 1 and #figure:GetChildren() <= 20)
--               for _, part in figure:GetChildren() do
--                   assert(part.ClassName == "Part" and part.Anchored and not part.CanCollide
--                       and not part.CanQuery and not part.CanTouch and part.Transparency > 0 and part.Transparency < 1)
--               end
--           end
--           if bubble and bubble.Enabled then
--               assert(bubble.Adornee == figure.Head and bubble.StudsOffset.Y > figure.Head.Size.Y / 2)
--               said[bubble.Line.Text] = true
--           end
--           if last and not figure then assert(not bubble); ended = true end
--           last = figure
--           if ended and p:GetAttribute("AsuraBowlMemory") == nil then
--               task.wait(3)
--               local lines = 0
--               for _ in said do lines += 1 end
--               assert(figures == 1 and lines == 3 and not workspace:FindFirstChild("BowlMemoryFigure")
--                   and not p.PlayerGui:FindFirstChild("BowlMemoryBubble"))
--               print("PASS client: one figure, three lines, natural teardown, no second playback")
--               return
--           end
--           task.wait(0.1)
--       until os.clock() >= deadline
--       error("FAIL client: timed out waiting for the scene and the repeat")
--   end)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local output, failures = {}, 0
local function log(line)
	table.insert(output, line)
	script:SetAttribute("Log", table.concat(output, "\n"))
end

local function stage(name)
	script:SetAttribute("Stage", name)
	log("STAGE " .. name)
end

local function check(name, condition, detail)
	if condition then
		log("PASS " .. name)
	else
		failures += 1
		log("FAIL " .. name .. (if detail then " (" .. tostring(detail) .. ")" else ""))
	end
end

local function waitFor(read, seconds)
	local deadline = os.clock() + seconds
	repeat
		local value = read()
		if value then return value end
		task.wait(0.2)
	until os.clock() >= deadline
	return nil
end

local WorldService, realReadPaidFind
local player, gui, entity, oldPivot, oldAnchored, oldProtection, oldLinear, oldAngular
local attribute, oldSignal
local ok, problem = pcall(function()
	assert(RunService:IsStudio() and RunService:IsRunning(), "run only in Studio Play")
	stage("setup")
	local shared = ReplicatedStorage.AsurasPath.Shared
	local Scenes = require(shared.BowlMemoryScenes)
	local Bowls = require(shared.BowlMemories)
	local Overworld = require(shared.Overworld)
	local bowl = assert(Bowls.byId("BowlMemoryRen"))
	local services = ServerScriptService.AsurasPath.Services
	local Characters = require(services.CharacterService)
	local BowlService = require(services.BowlMemoryService)
	WorldService = require(services.WorldService)
	player = assert(waitFor(function()
		local list = Players:GetPlayers()
		return if #list == 1 then list[1] else nil
	end, 30), "run in one-player Play")
	local id = player.UserId
	local session = assert(waitFor(function() return WorldService.GetSession(id) end, 30), "no loaded world session")
	local ready = assert(waitFor(function()
		local map = workspace:FindFirstChild(Overworld.Root)
		return map and (map:GetAttribute("RegionReadySeconds_" .. bowl.Region) or map:GetAttribute("AllReadySeconds"))
	end, 120), "Ren's ground did not become ready")
	check("Ren's region is written", ready ~= nil)
	local character = assert(waitFor(function()
		local current = Characters.GetEntity(id)
		return current and current.Root and current.Model and current.Fighter and current
	end, 15), "no ready character")
	gui = player:WaitForChild("PlayerGui", 5)
	assert(gui and not gui:FindFirstChild("BowlMemoryNote"), "run before opening a bowl note")
	oldPivot, oldAnchored, oldProtection = character.Model:GetPivot(), character.Root.Anchored, character.Fighter.KOProtected
	oldLinear, oldAngular = character.Root.AssemblyLinearVelocity, character.Root.AssemblyAngularVelocity
	attribute = Scenes.Attribute
	oldSignal = player:GetAttribute(attribute)
	assert(oldSignal == nil, "use a fresh Play client for the once-per-session scene")
	entity = character
	entity.Fighter.KOProtected = true
	entity.Root.Anchored = true

	local site = bowl.Site
	local x, z = Bowls.toWorld(site, 0, -5)
	local from = Vector3.new(x, site.Floor + 3, z)
	entity.Model:PivotTo(CFrame.lookAt(from, Vector3.new(site.X, from.Y, site.Z)))
	local model = assert(waitFor(function() return BowlService.Model(bowl.Id) end, 20), "Ren's bowl did not stream in")
	local prop = assert(model:FindFirstChild(Bowls.Prop), "Ren's prompt part is missing")
	check("the reader is within prompt reach", (entity.Root.Position - prop.Position).Magnitude <= Bowls.TouchDistance)
	assert(#Players:GetPlayers() == 1, "run in one-player Play")

	local calls = 0
	local flag = session.Discoveries[bowl.Id]
	local banked = player:GetAttribute("AsuraEssence")
	local unbanked = player:GetAttribute("AsuraUnbanked")
	realReadPaidFind = WorldService.ReadPaidFind
	WorldService.ReadPaidFind = function(userId, bowlId, reward)
		assert(userId == id and bowlId == bowl.Id and reward == Bowls.Essence, "unexpected paid-find call during probe")
		calls += 1
		return if calls == 1 then "Read" else "Known"
	end

	local first = BowlService.Touch(player, bowl.Id)
	check("first touch returns Read and signals only the reader", first == "Read" and calls == 1 and player:GetAttribute(attribute) == bowl.Id, first)
	local note = gui:FindFirstChild("BowlMemoryNote")
	check("the original note is still over the bowl", note and note.Adornee == prop and note.StudsOffset.Y == 2.5)
	stage("playing")
	task.wait(2)
	check("the server has neither the figure nor the bubble", workspace:FindFirstChild("BowlMemoryFigure") == nil
		and gui:FindFirstChild("BowlMemoryBubble") == nil)
	task.wait(Scenes.MaxSeconds + Scenes.PlacementWait - 1)
	stage("after completion")
	-- Clearing the test signal makes any accidental signal from Known visible to both checks.
	player:SetAttribute(attribute, nil)
	local second = BowlService.Touch(player, bowl.Id)
	check("second touch returns Known and sends no scene id", second == "Known" and calls == 2 and player:GetAttribute(attribute) == nil, second)
	stage("repeat")
	task.wait(3)
	check("both Essence balances and the discovery are unchanged", banked == player:GetAttribute("AsuraEssence")
		and unbanked == player:GetAttribute("AsuraUnbanked") and flag == session.Discoveries[bowl.Id])
end)
if not ok then check("probe completed", false, problem) end

stage("restoring")
if realReadPaidFind then
	WorldService.ReadPaidFind = realReadPaidFind
	check("restored ReadPaidFind", WorldService.ReadPaidFind == realReadPaidFind)
end
if player and attribute then
	local restored, restoreProblem = pcall(function() player:SetAttribute(attribute, oldSignal) end)
	check("restored player attribute", restored, restoreProblem)
end
if entity then
	local restored, restoreProblem = pcall(function()
		entity.Fighter.KOProtected = oldProtection
		entity.Model:PivotTo(oldPivot)
		entity.Root.Anchored = oldAnchored
		entity.Root.AssemblyLinearVelocity, entity.Root.AssemblyAngularVelocity = oldLinear, oldAngular
	end)
	check("restored character position, velocity and protection", restored, restoreProblem)
	check("the bowl service closed the probe's note", waitFor(function() return not gui:FindFirstChild("BowlMemoryNote") end, 16))
end

local result = if failures == 0 then "PASS" else "FAIL"
log(result .. " server checks; client playback and the still are checked in the Play client.")
script:SetAttribute("Result", result)
script:SetAttribute("Stage", "done")
script:SetAttribute("Done", true)

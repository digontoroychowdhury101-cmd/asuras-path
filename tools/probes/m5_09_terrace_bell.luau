-- In one-player Studio Play, run this in a temporary server Script so it shares the live WorldService.
-- Watch Stage, Log, Result and Done on the Script. Capture day and dusk stills from the probe's spot at "shown".
-- Run this in the Play client after each stage settles, setting expected to "unflagged", "shown" or "hidden":
--   local expected = "shown"
--   local folder = assert(workspace:FindFirstChild("ClearedGround"), "client folder missing")
--   local model = folder:FindFirstChild("TerraceBell")
--   local parts, lights, sounds, smoke, unsafe, other = 0, 0, 0, 0, 0, 0
--   for _, item in (model and model:GetDescendants() or {}) do
--       if item.ClassName == "Part" then
--           parts += 1
--           if not item.Anchored or item.CanCollide or item.CanQuery or item.CanTouch then unsafe += 1 end
--       elseif item:IsA("Light") then lights += 1
--       elseif item:IsA("Sound") then sounds += 1
--       elseif item:IsA("Smoke") then smoke += 1
--       else other += 1 end
--   end
--   local ok = if expected == "shown" then model ~= nil and parts == 39 and lights == 0 and sounds == 0
--       and smoke == 0 and unsafe == 0 and other == 0 else model == nil
--   local result = if ok then "PASS" else "FAIL"
--   folder:SetAttribute("TerraceBell_" .. expected, result)
--   print(string.format("%s %s: %d parts, %d lights, %d sounds, %d smoke, %d unsafe, %d other",
--       expected, result, parts, lights, sounds, smoke, unsafe, other))
--   assert(ok)

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")

local out = {}
local failures = 0

local function log(line)
	table.insert(out, line)
	script:SetAttribute("Log", table.concat(out, "\n"))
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
		log("FAIL " .. name .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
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

local FLAG = "HollowBellWarden"
local session, oldFlag, refresh, named
local entity, oldPivot, oldAnchored, oldProtection

script:SetAttribute("Done", false)
script:SetAttribute("Result", nil)
stage("setup")
local ok, err = pcall(function()
	assert(RunService:IsStudio(), "run only in Studio Play")
	local services = SSS.AsurasPath.Services
	local Characters = require(services.CharacterService)
	local WorldService = require(services.WorldService)
	local shared = RS.AsurasPath.Shared
	local Kit = require(shared.ClearedGround)
	local Overworld = require(shared.Overworld)
	local scene = assert(Kit.byId("TerraceBell"), "TerraceBell scene is missing")

	local player = assert(waitFor(function()
		local list = Players:GetPlayers()
		return if #list == 1 then list[1] else nil
	end, 45), "run in one-player Play")
	local id = player.UserId
	local character = assert(waitFor(function()
		local current = Characters.GetEntity(id)
		return if current and current.Root and current.Model and current.Fighter then current else nil
	end, 45), "no ready character")

	named = function()
		return Kit.parseCleared(player:GetAttribute(Kit.Attribute))[FLAG] == true
	end
	refresh = function()
		WorldService.Refresh(id)
	end
	session = assert(waitFor(function() return WorldService.GetSession(id) end, 45), "no live world session")
	oldFlag = session.Minibosses[FLAG]

	oldPivot = character.Model:GetPivot()
	oldAnchored = character.Root.Anchored
	oldProtection = character.Fighter.KOProtected
	entity = character
	entity.Fighter.KOProtected = true
	entity.Root.Anchored = true
	local x, z = Kit.toWorld(scene.Site, 5, -14)
	local from = Vector3.new(x, Overworld.heightAt(x, z) + Kit.FloorLift + 3, z)
	entity.Model:PivotTo(CFrame.lookAt(from, Vector3.new(scene.Site.X, from.Y, scene.Site.Z)))

	session.Minibosses[FLAG] = nil
	refresh()
	assert(waitFor(function()
		local map = workspace:FindFirstChild(Kit.MapRoot)
		return map and (map:GetAttribute("RegionReadySeconds_" .. scene.Region) ~= nil or map:GetAttribute("AllReadySeconds") ~= nil)
	end, 120), "Forest ground did not become ready")
	check("without the flag the attribute omits the Warden", type(player:GetAttribute(Kit.Attribute)) == "string" and not named())

	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = { character.Model }
	for _, group in scene.Groups do
		for _, row in group.Rows do
			if string.sub(row.Name, 1, 7) == "Footing" then
				local gx, gz, yaw = Kit.groupAt(scene, group)
				local frame = CFrame.new(gx, group.Floor, gz) * CFrame.Angles(0, math.rad(yaw), 0)
				local bottom = frame:PointToWorldSpace(Vector3.new(row.At[1], row.At[2] - row.Size[2] / 2, row.At[3]))
				local hit = workspace:Raycast(bottom + Vector3.new(0, 8, 0), Vector3.new(0, -20, 0), ray)
				local gap = if hit then math.abs(bottom.Y - hit.Position.Y) else math.huge
				check(row.Name .. " is within 1.5 studs of written terrain", hit and hit.Instance == workspace.Terrain and gap <= 1.5, gap)
			end
		end
	end

	stage("unflagged")
	task.wait(10)

	assert(#Players:GetPlayers() == 1, "run in one-player Play")
	session.Minibosses[FLAG] = true
	refresh()
	check("the attribute names the Warden after the live flag is added", named())
	stage("shown")
	task.wait(30)
	check("the server has no ClearedGround folder", workspace:FindFirstChild("ClearedGround") == nil)

	session.Minibosses[FLAG] = nil
	refresh()
	check("the attribute omits the Warden after the live flag is removed", not named())
	stage("hidden")
	task.wait(10)
end)
if not ok then check("probe completed", false, err) end

if session then
	local restored, restoreError = pcall(function()
		session.Minibosses[FLAG] = oldFlag
		refresh()
		check("the original live flag and its mirror are restored", session.Minibosses[FLAG] == oldFlag and named() == (oldFlag == true))
	end)
	if not restored then check("flag restoration", false, restoreError) end
end

if entity then
	local restored, restoreError = pcall(function()
		entity.Fighter.KOProtected = oldProtection
		entity.Model:PivotTo(oldPivot)
		entity.Root.Anchored = oldAnchored
	end)
	if not restored then check("character restoration", false, restoreError) end
end

local result = if failures == 0 then "PASS" else "FAIL"
log(if failures == 0 then "PASS server checks. Read each client stage result separately." else string.format("FAIL %d checks", failures))
script:SetAttribute("Result", result)
script:SetAttribute("Stage", "done")
script:SetAttribute("Done", true)

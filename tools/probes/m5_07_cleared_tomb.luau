-- In one-player Studio Play, run this in a temporary server Script so it shares the live WorldService.
-- Watch the Script's Log, Stage and Done attributes. Take day and dusk stills from the probe's spot at "shown".
-- Run this in the Play client at "unflagged", "shown" and "hidden", setting expected to match the stage:
--   local expected = "shown"
--   local folder = workspace:FindFirstChild("ClearedGround")
--   local scene = folder and folder:FindFirstChild("TombCamp")
--   local parts, lights, sounds, unsafe = 0, 0, 0, 0
--   for _, d in (scene and scene:GetDescendants() or {}) do
--       if d:IsA("BasePart") then
--           parts += 1
--           if not d.Anchored or d.CanCollide or d.CanQuery or d.CanTouch then unsafe += 1 end
--       elseif d:IsA("PointLight") then lights += 1
--       elseif d:IsA("Sound") then sounds += 1 end
--   end
--   print(string.format("TombCamp %s: %d parts, %d lights, %d sounds, %d unsafe", expected, parts, lights, sounds, unsafe))
--   if expected == "shown" then
--       assert(scene and parts == 35 and lights == 1 and sounds == 0 and unsafe == 0)
--   else
--       assert(scene == nil)
--   end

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

local FLAG = "GraveRobberCaptain"
local session, oldFlag, refresh, named
local entity, oldPivot, oldAnchored, oldProtection

stage("setup")
local ok, err = pcall(function()
	assert(RunService:IsStudio(), "run only in Studio Play")
	local Services = SSS.AsurasPath.Services
	local Characters = require(Services.CharacterService)
	local WorldService = require(Services.WorldService)
	local Shared = RS.AsurasPath.Shared
	local Kit = require(Shared.ClearedGround)
	local Overworld = require(Shared.Overworld)
	local scene = assert(Kit.byId("TombCamp"), "TombCamp scene is missing")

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
	local x, z = Kit.toWorld(scene.Site, 6, -12)
	local from = Vector3.new(x, Overworld.heightAt(x, z) + Kit.FloorLift + 3, z)
	entity.Model:PivotTo(CFrame.lookAt(from, Vector3.new(scene.Site.X, from.Y, scene.Site.Z)))

	session.Minibosses[FLAG] = nil
	refresh()
	local ready = waitFor(function()
		local map = workspace:FindFirstChild(Kit.MapRoot)
		return map and (map:GetAttribute("RegionReadySeconds_" .. scene.Region) ~= nil or map:GetAttribute("AllReadySeconds") ~= nil)
	end, 120)
	assert(ready, "AridBasin ground did not become ready")
	check("without the flag the attribute omits the captain", type(player:GetAttribute(Kit.Attribute)) == "string" and not named())

	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = { character.Model }
	for _, group in scene.Groups do
		local gx, gz = Kit.groupAt(scene, group)
		local hit = workspace:Raycast(Vector3.new(gx, group.Floor + 8, gz), Vector3.new(0, -20, 0), ray)
		local gap = if hit then math.abs(group.Floor - hit.Position.Y) else math.huge
		check(group.Name .. " has written terrain within 1.5 studs", hit and hit.Instance == workspace.Terrain and gap <= 1.5, gap)
	end

	stage("unflagged")
	task.wait(10)

	assert(#Players:GetPlayers() == 1, "run in one-player Play")
	session.Minibosses[FLAG] = true
	refresh()
	check("the attribute names the captain after the live flag is added", named())
	stage("shown")
	task.wait(20)
	check("TombCamp exists only on the client", workspace:FindFirstChild("ClearedGround") == nil)

	session.Minibosses[FLAG] = nil
	refresh()
	check("the attribute omits the captain again after the live flag is removed", not named())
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
		entity.Root.Anchored = oldAnchored
		entity.Model:PivotTo(oldPivot)
	end)
	if not restored then check("character restoration", false, restoreError) end
end

log(if failures == 0 then "PASS server checks. Confirm the client checks separately." else string.format("FAIL %d checks", failures))
script:SetAttribute("Stage", "done")
script:SetAttribute("Done", true)

--!nonstrict
-- Studio QA, Play only (tools/qa/arrival_take.py injects it): sends the player on a rescue two ways. Unmapped, never saved.
--   Call:Invoke("stand", x, z)    sets the player down on the ground there, streamed in first
--   Call:Invoke("fall")           drops the body under the world; the game's own guard (or the lobby's clouds) brings it back
--   Call:Invoke("fade", altarId)  the steps of OverworldService.carry(rescue): hold, stream, fade, pivot, let go
local Players = game:GetService("Players")
local Services = game:GetService("ServerScriptService"):WaitForChild("AsurasPath"):WaitForChild("Services")
local Characters = require(Services:WaitForChild("CharacterService"))
local PreStream = require(Services:WaitForChild("PreStream"))
local Overworld = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld)
local FADE = 0.5

local ops = {}
function ops.stand(player, x, z)
	player:RequestStreamAroundAsync(Vector3.new(x, Overworld.heightAt(x, z), z), 10)
	local hit = workspace:Raycast(Vector3.new(x, Overworld.heightAt(x, z) + 200, z), Vector3.new(0, -600, 0))
	if not hit then return "no ground" end
	Characters.Teleport(player.UserId, CFrame.new(hit.Position + Vector3.yAxis * 4))
	return "standing at " .. tostring(hit.Position)
end
function ops.lobby(player, dx, dy, dz)
	Characters.Teleport(player.UserId, CFrame.new(dx, 600 + dy, 900 + dz))
	return "lobby"
end
function ops.fall(player)
	local root = player.Character.HumanoidRootPart
	Characters.Teleport(player.UserId, CFrame.new(root.Position.X, -190, root.Position.Z))
	return "dropped"
end
function ops.fade(player, id)
	local altar, root = Overworld.Altars[id], player.Character.HumanoidRootPart
	local to = CFrame.new(altar.Spawn.X, altar.Spawn.Y, altar.Spawn.Z) * CFrame.Angles(0, math.rad(altar.Spawn.Yaw), 0)
	root.Anchored = true
	PreStream.start(player, root.Position, to.Position)
	Characters.Cinematic(player.UserId, FADE * 2)
	Characters.Cue("PortalTransit", player.UserId, { to = id, name = altar.Name, fade = FADE, rescue = true })
	task.delay(FADE, function()
		Characters.Teleport(player.UserId, to)
		root.Anchored = false
	end)
	return "fading"
end

local call = Instance.new("BindableFunction")
call.Name = "Call"
call.OnInvoke = function(op, ...)
	return ops[op](Players:GetPlayers()[1], ...)
end
call.Parent = script

--!nonstrict
-- Studio QA, Play only (tools/qa/loading_take.py injects it). Unmapped, never saved: Studio plays on throwaway saves.
--   Call:Invoke("clock")   server clock now, server clock when this server started, and what its start took
--   Call:Invoke("gate")    sets the player onto the lobby gate's own trigger: the walk up the stair is not what is measured
--   Call:Invoke("alone")   nothing can kill him and the foes round him are taken away, so only loading can stop him
local Players = game:GetService("Players")
local Services = game:GetService("ServerScriptService"):WaitForChild("AsurasPath"):WaitForChild("Services")
local Characters = require(Services:WaitForChild("CharacterService"))
local ops = {}
function ops.clock()
	local now, map = workspace:GetServerTimeNow(), workspace:FindFirstChild("Map_Overworld", true)
	return string.format("%.3f %.3f boot=%s all=%s %s", now, now - workspace.DistributedGameTime, tostring(workspace:GetAttribute("AsuraBootSeconds")),
		tostring(map and map:GetAttribute("AllReadySeconds")), tostring(workspace:GetAttribute("AsuraBootSteps")))
end
function ops.gate(player)
	local trigger = workspace:FindFirstChild("PortalTrigger", true)
	Characters.Teleport(player.UserId, CFrame.new(trigger.Position))
	return "on the trigger"
end
function ops.alone(player)
	task.spawn(function()
		while player.Parent do
			local me = Characters.GetEntity(player.UserId)
			if me then
				me.Fighter.KOProtected = true
				for id, e in Characters.Entities() do
					if e.Kind == "Enemy" and not e.Model:GetAttribute("AsuraEncounter") and (e.Root.Position - me.Root.Position).Magnitude < 160 then Characters.DespawnEnemy(id) end
				end
			end
			task.wait(0.25)
		end
	end)
	return "alone"
end
local call = Instance.new("BindableFunction")
call.Name = "Call"
call.OnInvoke = function(op) return ops[op](Players:GetPlayers()[1]) end
call.Parent = script

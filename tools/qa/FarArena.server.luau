--!nonstrict
-- Studio QA, Play only (tools/qa/far_arena_take.py injects it). Unmapped, never saved: Studio plays on throwaway saves.
--   Call:Invoke("gate")          before Drust's gate, 36 studs off, allowed in, last knelt at the forecourt altar
--   Call:Invoke("safe", on)      nothing can kill the player
--   Call:Invoke("die")           the player falls, by the game's own death
--   Call:Invoke("win")           Drust falls, both phases, by the game's own death. Returns the seconds it took
--   Call:Invoke("fall")          the player stands in the air just past the edge of the ice, so the game brings him back
--   Call:Invoke("way out")       "x, z" just past the threshold, for the walk back
--   Call:Invoke("state")
local Players = game:GetService("Players")
local Services = game:GetService("ServerScriptService"):WaitForChild("AsurasPath"):WaitForChild("Services")
local Characters, World = require(Services.CharacterService), require(Services.WorldService)
local BOSS = "VenerableBaize"
local function court() return require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld).Courts[BOSS] end

local function me(player) return Characters.GetEntity(player.UserId) end
local function drust()
	for _, e in Characters.Entities() do
		if e.Kind == "Enemy" and e.Model:GetAttribute("AsuraEncounter") == BOSS and e.Fighter.State ~= "KO" then return e end
	end
	return nil
end
local ops = {}
function ops.gate(player)
	local s = World.GetSession(player.UserId)
	s.Bosses.GrandmasterShen, s.Bosses[BOSS] = true, nil
	s.ActiveAltar = "Altar_OssuaryForecourt"
	local a = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.WorldDefinitions).Altars[s.ActiveAltar].Spawn
	Characters.SetRespawnPoint(player.UserId, CFrame.new(a.X, a.Y, a.Z) * CFrame.Angles(0, math.rad(a.Yaw), 0))
	Characters.Teleport(player.UserId, CFrame.new(-2146, 376.5, -4720) * CFrame.Angles(0, math.rad(-90), 0))
	-- a bare teleport leaves the camera looking north, past the gate: the game's own veil turns it with him
	Characters.CueTo(player, "PortalTransit", player.UserId, { to = "", name = "", fade = 0.5 })
	return "at the gate"
end
function ops.safe(player, on)
	me(player).Fighter.KOProtected = on
	return "safe " .. tostring(on)
end
function ops.die(player)
	me(player).Fighter.KOProtected = false
	me(player).Humanoid.Health = 0
	return "falls"
end
function ops.win()
	local began = os.clock()
	while drust() and os.clock() - began < 40 do
		drust().Humanoid.Health = 0
		task.wait(1)
	end
	return string.format("%s after %.1f s", if drust() then "STILL STANDS" else "down", os.clock() - began)
end
function ops.fall(player)
	local c = court().Arena.Center
	Characters.Teleport(player.UserId, CFrame.new(c.X, court().Floor + 4, c.Z + 706)) -- the plate ends at 700
	return "off the ice"
end
ops["way out"] = function()
	local t = court().Gate.Threshold
	return string.format("%d, %d", t.X, t.Z + 4)
end
function ops.state(player)
	local s, e, d = World.GetSession(player.UserId), me(player), drust()
	return string.format("player %s %s fight %s | Drust %s | far %s", tostring(e.Root.Position), e.Fighter.State, tostring(s.Fight),
		if d then string.format("at %s, floor to feet %.2f, awaiting %s", tostring(d.Root.Position), d.Root.Position.Y - d.Humanoid.HipHeight - d.Root.Size.Y / 2 - court().Floor - 1,
			tostring(d.Model:GetAttribute("AsuraBossAwaiting"))) else "not there", tostring(workspace:GetAttribute("AsuraFarArenas")))
end
local call = Instance.new("BindableFunction")
call.Name = "Call"
call.OnInvoke = function(op, ...) return ops[op](Players:GetPlayers()[1], ...) end
call.Parent = script

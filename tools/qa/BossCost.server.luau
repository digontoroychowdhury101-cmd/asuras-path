--!nonstrict
-- Studio QA, Play only (tools/qa/boss_cost_take.py injects it). Unmapped, never saved.
--   Call:Invoke("lobby")
--   Call:Invoke("portal")          the Sanctuary portal's steps as on branch 4dfe4eb1: hold, stream (at most 1 s), veil, move. Returns how long
--                                  the far end took, waited for up to 8 s beside it
--   Call:Invoke("floor")           a bare floor 200 studs up, the player on it
--   Call:Invoke("bull")            the Horned Bulwark's body, no fight of his own, as in Player feel's film 165
--   Call:Invoke("stand", degrees, studs)       he stands that far from the player; 0 is straight ahead, 180 behind
--   Call:Invoke("walk", from, to, seconds, hammer)   round the player at 6 studs, there and back every 10 s
--   Call:Invoke("approach", degrees, near, far, seconds)   nearer and farther on one line, there and back every 6 s
--   Call:Invoke("feet", seconds)            unanchored, by his own Humanoid as in a fight, 16 studs before the player, to and fro
--   Call:Invoke("swings", seconds)          stands 12 studs off and swings every 3 s
--   Call:Invoke("shadows", on)
--   Call:Invoke("move", "walk" | "turn" | "lunge" | "leap")   by the game's own calls, 40 studs along the floor
local Players = game:GetService("Players")
local Services = game:GetService("ServerScriptService"):WaitForChild("AsurasPath"):WaitForChild("Services")
local Characters = require(Services:WaitForChild("CharacterService"))
local PreStream = require(Services:WaitForChild("PreStream"))
local Motion = require(Services:WaitForChild("BossMotion"))
local World = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.WorldDefinitions)
local at, bull, walking = nil, nil, 0

local function me(player) return Characters.GetEntity(player.UserId) end
local function up(e) return at.Y + e.Humanoid.HipHeight + e.Root.Size.Y * 0.5 end

local ops = {}
function ops.lobby(player)
	Characters.Teleport(player.UserId, CFrame.new(0, 604, 900))
	return "lobby"
end
function ops.portal(player)
	local altar = World.Altars[World.Sanctuary.PortalDestination]
	local spot = Vector3.new(altar.Spawn.X, altar.Spawn.Y, altar.Spawn.Z)
	local to, from, began = CFrame.lookAt(spot, Vector3.new(altar.Placement.X, spot.Y, altar.Placement.Z)), me(player).Root.Position, os.clock()
	local ready, took = PreStream.start(player, from, spot), nil
	task.spawn(function() if ready(8) then took = os.clock() - began end end)
	Characters.Cinematic(player.UserId, 1.5)
	ready(1)
	local waited = os.clock() - began
	Characters.Cinematic(player.UserId, 1)
	Characters.Cue("PortalTransit", player.UserId, { to = altar.Id, name = altar.Name, fade = 0.5 })
	task.wait(0.5)
	Characters.Teleport(player.UserId, to)
	while took == nil and os.clock() - began < 8 do task.wait() end
	return string.format("%.0f studs, waited %.2f s before the veil, the far end was in after %s s", (from - spot).Magnitude, waited, if took then string.format("%.2f", took) else "more than 8")
end
function ops.floor(player)
	if at then
		Characters.Teleport(player.UserId, CFrame.lookAlong(at + Vector3.new(0, 3, 0), -Vector3.zAxis))
		return "floor there"
	end
	at = me(player).Root.Position + Vector3.new(0, 200, 0)
	local m = Instance.new("Model")
	m.Name, m.ModelStreamingMode = "QA_Floor", Enum.ModelStreamingMode.Persistent
	for x = -14, 13 do for z = -4, 3 do
		local p = Instance.new("Part")
		p.Anchored, p.Size, p.Position = true, Vector3.new(8, 2, 8), at + Vector3.new(x * 8 + 4, -1, z * 8 + 4)
		p.Material, p.Color, p.Parent = Enum.Material.Slate, if (x + z) % 2 == 0 then Color3.fromRGB(150, 146, 138) else Color3.fromRGB(128, 124, 118), m
	end end
	m.Parent = workspace
	me(player).Fighter.KOProtected = true
	Characters.Teleport(player.UserId, CFrame.lookAlong(at + Vector3.new(0, 3, 0), -Vector3.zAxis))
	return "floor"
end
function ops.bull()
	local twins = World.Bosses.TwinSentinels
	bull = Characters.SpawnEnemy({ Name = "QA_Bull", Weapon = twins.Partner.Weapon, Stats = twins.Partner.Stats, Definition = twins.Id, Boss = true, CFrame = CFrame.new(at + Vector3.new(14, 6, 0)) })
	local e = Characters.GetEntity(bull)
	require(Services.BossAppearance).apply(e.Model, "IronBull", twins.Partner.Scale)
	e.Root.CFrame = CFrame.new(at.X + 14, up(e), at.Z)
	e.Root.Anchored = true
	Characters.OnStep(function(now) if bull then Motion.step(bull, now) end end) -- as AIService does for a boss with a fight
	return string.format("%s, turn rate %s, scale %.2f", e.Model.Name, tostring(e.Model:GetAttribute("AsuraTurnRate")), e.Model:GetScale()) -- AIService gives the partner no motion limits either
end
local function place(player, degrees, studs)
	local e, turn, p = Characters.GetEntity(bull), math.rad(degrees), me(player).Root.Position
	local here = Vector3.new(p.X, up(e), p.Z)
	e.Root.CFrame = CFrame.lookAt(here + Vector3.new(math.sin(turn), 0, -math.cos(turn)) * studs, here)
end
function ops.stand(player, degrees, studs)
	walking += 1
	Characters.GetEntity(bull).Root.Anchored = true
	place(player, degrees, studs)
	return "stands"
end
function ops.walk(player, from, to, seconds, hammer)
	walking += 1
	local mine, began, swung = walking, os.clock(), 0
	Characters.GetEntity(bull).Root.Anchored = true
	task.spawn(function()
		while walking == mine and os.clock() - began < seconds do
			local t = os.clock() - began
			place(player, from + (to - from) * (1 - math.abs(1 - (t % 10) / 5)), 6)
			if hammer and t - swung > 3 then swung = t; Characters.PushIntent(bull, "Heavy") end
			task.wait()
		end
	end)
	return "walks"
end
function ops.approach(player, degrees, near, far, seconds)
	walking += 1
	local mine, began = walking, os.clock()
	Characters.GetEntity(bull).Root.Anchored = true
	task.spawn(function()
		while walking == mine and os.clock() - began < seconds do
			place(player, degrees, near + (far - near) * (1 - math.abs(1 - ((os.clock() - began) % 6) / 3)))
			task.wait()
		end
	end)
	return "comes and goes"
end
function ops.feet(player, seconds)
	walking += 1
	local mine, began, side = walking, os.clock(), 1
	local e, p = Characters.GetEntity(bull), me(player).Root.Position
	e.Root.CFrame = CFrame.lookAlong(Vector3.new(p.X, up(e), p.Z - 16), Vector3.xAxis)
	e.Root.Anchored = false
	Motion.own(e.Root)
	task.spawn(function()
		while walking == mine and os.clock() - began < seconds do
			Characters.MoveTo(bull, Vector3.new(p.X + 14 * side, up(e), p.Z - 16))
			side = -side
			task.wait(2)
		end
		Characters.StopMoving(bull)
	end)
	return "walks on his own feet"
end
function ops.swings(player, seconds)
	ops.stand(player, 40, 12)
	local mine, began = walking, os.clock()
	task.spawn(function()
		while walking == mine and os.clock() - began < seconds do
			Characters.PushIntent(bull, "Heavy")
			task.wait(3)
		end
	end)
	return "swings"
end
function ops.shadows(_, on)
	local n = 0
	for _, p in Characters.GetEntity(bull).Model:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 then p.CastShadow = on; n += 1 end
	end
	return n .. " pieces, shadows " .. tostring(on)
end
function ops.move(_, how)
	walking += 1
	local e = Characters.GetEntity(bull)
	Motion.cancel(bull)
	local from, to = Vector3.new(at.X - 20, up(e), at.Z - 14), Vector3.new(at.X + 20, up(e), at.Z - 14)
	e.Root.CFrame = CFrame.lookAt(from, to)
	e.Root.Anchored = false
	Motion.own(e.Root)
	task.wait(2)
	local now = Characters.Now()
	if how == "walk" then
		Characters.MoveTo(bull, to)
	elseif how == "turn" then
		local stop
		stop = Characters.OnStep(function(t) if t - now > 2.5 then stop() else Characters.Face(bull, from - Vector3.xAxis * 30) end end)
	else
		Motion.begin(bull, if how == "leap" then "Aerial" else "Lunge", to, now, now + (if how == "leap" then 1.3 else 0.9), if how == "leap" then 14 else nil, nil, now + 0.3)
	end
	return how
end

local call = Instance.new("BindableFunction")
call.Name = "Call"
call.OnInvoke = function(op, ...)
	return ops[op](Players:GetPlayers()[1], ...)
end
call.Parent = script

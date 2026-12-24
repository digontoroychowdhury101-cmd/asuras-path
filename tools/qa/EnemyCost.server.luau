--!nonstrict
-- Studio QA, Play only (tools/qa/enemy_cost_take.py injects it): stands ordinary foes in front of the grave-robber camp, built by
-- the game's own spawn call. They get no AI agent, so they idle; a fighting group costs more. Unmapped, never saved.
--   Call:Invoke("stand")               player beside the camera, left alone by the camp's own four
--   Call:Invoke("group", mob, n, mode) clears, then stands n foes; "few": only head, chest, hips and thighs cast a shadow;
--                                      "bare": nothing left but Roblox's own fifteen body parts;
--                                      "new": the new Monk's body (every other mode keeps it out of the library), "new few", "new still" (his skirt not moved)
--   Call:Invoke("clear")
local Players = game:GetService("Players")
local Services = game:GetService("ServerScriptService"):WaitForChild("AsurasPath"):WaitForChild("Services")
local Characters = require(Services:WaitForChild("CharacterService"))
local AI = require(Services:WaitForChild("AIService"))
local Shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
local World = require(Shared.WorldDefinitions)
local Camp = require(Shared.GraveRobberCamp)
local FRAME = CFrame.new(Camp.Frame.X, Camp.Frame.Y, Camp.Frame.Z) * CFrame.Angles(0, math.rad(Camp.Frame.Yaw), 0)
local CENTRE = Vector3.new(-5, 0, -55) -- level open ground beside the road (0.2 studs of slope, nothing standing on it), in the camp's own frame
local BIG = { Head = true, UpperTorso = true, LowerTorso = true, LeftUpperLeg = true, RightUpperLeg = true }
local BODY = {}
for _, p in Enum.BodyPartR15:GetEnumItems() do BODY[p.Name] = true end
local ids = {}
local NEW = "AsuraBoss_CorruptWanderingMonk_V1"

local function ground(at)
	local from = FRAME * at
	local skip = RaycastParams.new()
	local bodies = {}
	for _, e in Characters.Entities() do table.insert(bodies, e.Model) end
	skip.FilterDescendantsInstances = bodies
	return assert(workspace:Raycast(from + Vector3.yAxis * 30, Vector3.yAxis * -80, skip), "no ground").Position
end

local ops = {}
function ops.stand(player)
	local at = FRAME * (CENTRE + Vector3.new(6, 0, -22))
	player:RequestStreamAroundAsync(at, 10)
	Characters.GetEntity(player.UserId).Fighter.KOProtected = true
	Characters.Teleport(player.UserId, CFrame.new(ground(CENTRE + Vector3.new(6, 0, -22)) + Vector3.yAxis * 4))
	AI.Shelter(player.UserId, at.X, at.Z, 60)
	local c = ground(CENTRE)
	local out = FRAME.Rotation * -Vector3.zAxis -- toward the road, where the camera stands
	workspace:SetAttribute("QA_CostEye", c + out * 16 + Vector3.yAxis * 7)
	workspace:SetAttribute("QA_CostTarget", c + Vector3.yAxis * 3)
	return "stood at " .. tostring(c)
end
function ops.clear()
	for _, id in ids do Characters.DespawnEnemy(id) end
	table.clear(ids)
	return "clear"
end
function ops.group(player, mobId, n, mode)
	ops.clear()
	local mob, casting, parts = World.Mobs[mobId], 0, 0
	local library, new = game:GetService("ServerStorage").AsuraAssets, string.sub(mode, 1, 3) == "new"
	local body = library:FindFirstChild(NEW) or library:FindFirstChild("QA_NewMonk")
	if body then body.Name = if new then NEW else "QA_NewMonk" end
	assert(body or not new, "the new Monk is not in the library")
	for i = 1, n do
		local at = if n == 1 then CENTRE else CENTRE + Vector3.new(((i - 1) % 4 - 1.5) * 5, 0, (i - 1) // 4 * 5 - 5)
		local id = assert(Characters.SpawnEnemy({ Name = mob.Name, Weapon = mob.Weapon, Stats = mob.Stats, Definition = mob.Id, BodyColor = mob.BodyColor, Ordinary = true,
			CFrame = CFrame.new(ground(at) + Vector3.yAxis * 3.2 * (mob.Scale or 1)) * FRAME.Rotation }), "did not spawn")
		table.insert(ids, id)
		if mob.Scale and mob.Scale ~= 1 then Characters.ScaleEnemy(id, mob.Scale) end
	end
	task.wait(1)
	for _, id in ids do
		Characters.GetEntity(id).Model:AddTag("QA_CostFoe") -- EnemyCostSample.luau counts these in the picture
		if mode == "new still" then Characters.GetEntity(id).Model.AsuraBossSkin:RemoveTag("AsuraSkinnedBoss") end
		for _, p in Characters.GetEntity(id).Model:GetDescendants() do
			if not p:IsA("BasePart") then continue end
			if mode == "bare" and not BODY[p.Name] and p.Name ~= "HumanoidRootPart" then p:Destroy() continue end
			if (mode == "few" or mode == "new few") and not BIG[p:GetAttribute("AsuraBone") or p.Name] then p.CastShadow = false end
			if p.Transparency < 1 then parts += 1; if p.CastShadow then casting += 1 end end
		end
	end
	return string.format("%d standing, %d pieces drawn, %d cast a shadow, skin %s", #ids, parts, casting, tostring(Characters.GetEntity(ids[1]).Model:GetAttribute("AsuraSkinStatus")))
end

local call = Instance.new("BindableFunction")
call.Name = "Call"
call.OnInvoke = function(op, ...)
	return ops[op](Players:GetPlayers()[1], ...)
end
call.Parent = script

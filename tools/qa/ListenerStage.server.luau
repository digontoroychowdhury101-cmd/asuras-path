--!nonstrict
-- Studio only, injected by tools/qa/listener_take.py for one Play, never saved: what Combat's trial stage does not do.
-- Workspace attribute ListenerOp, a word and a number: "six" stands six thinking Monks round the player, "still" one without a mind 14 studs ahead, "weak" leaves the
-- standing Monk a sixth of his health, "gone" takes them all away, "home" brings
-- the player to his post on the Bell Terrace road (Fo01_A). ListenerHold: the player is healed whenever half his health is gone.
-- monk_take's stage clears every Monk while AsuraFoeTrial is "", so the film sets it to a word the trial does not know ("showing").
if not game:GetService("RunService"):IsStudio() then return end
local Players = game:GetService("Players")
local Services = game:GetService("ServerScriptService")
local C = require(Services:FindFirstChild("CharacterService", true))
local AI = require(Services:FindFirstChild("AIService", true))
local World = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.WorldDefinitions)
local MOB = "CorruptWanderingMonk"
local player = Players:GetPlayers()[1]
local function own()
	local id = player.Character and C.GetEntityByModel(player.Character)
	return id, id and C.GetEntity(id)
end
local function monks()
	local out = {}
	for id, e in C.Entities() do
		if e.Kind == "Enemy" and e.Model:GetAttribute("AsuraDefinition") == MOB then table.insert(out, { id, e }) end
	end
	return out
end
workspace:GetAttributeChangedSignal("ListenerOp"):Connect(function()
	local op, _, me = string.match(workspace:GetAttribute("ListenerOp") or "", "%a+"), own()
	if not op or not me then return end
	local at = me.Root.Position
	local ahead = (me.Root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	if op == "six" then
		for i = 1, 6 do
			local spot = at + CFrame.Angles(0, math.rad((i - 3.5) * 20), 0) * ahead * 14
			AI.SpawnTrial(MOB, CFrame.lookAt(spot, at), "Monk")
		end
	elseif op == "still" then
		local mob, spot = World.Mobs[MOB], at + ahead * 14 -- room for the lens between the two
		C.SpawnEnemy({ Name = "Monk", Weapon = mob.Weapon, CFrame = CFrame.lookAt(spot, at), Stats = mob.Stats, Definition = mob.Id, BodyColor = mob.BodyColor, Ordinary = true })
	elseif op == "weak" then
		for _ = 1, 50 do if #monks() > 0 then break end task.wait(0.1) end -- ordered while he rises
		for _, m in monks() do m[2].Fighter.ActiveHP = m[2].Fighter.MaxHP / 6 end
	elseif op == "home" then
		local post = World.spawnById("Fo01_A").Placement
		local to = Vector3.new(post.X, post.Y + 3, post.Z)
		pcall(player.RequestStreamAroundAsync, player, to, 8)
		C.Teleport(C.GetEntityByModel(player.Character), CFrame.new(to))
	elseif op == "gone" then
		for _, m in monks() do C.DespawnEnemy(m[1]) end
	end
	workspace:SetAttribute("ListenerDone", op .. " " .. #monks())
end)
while true do
	local id, me = own()
	if me and workspace:GetAttribute("ListenerHold") and me.Fighter.ActiveHP < me.Fighter.MaxHP * 0.5 then C.RestoreFighter(id) end
	task.wait(0.2)
end

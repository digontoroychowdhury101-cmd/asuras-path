--!nonstrict
-- Studio QA, server, during Play (R&D pass, Dec 2026): the bell errand end to end. execute_luau runs in its own VM,
-- so this source is injected as a Script and answers through ServerStorage.RdErrand (a BindableFunction):
--   state  -> JSON of the live profile's Essence, ore, story flags, errand stage, hunting and fighter state
--   tp x y z -> moves the player's character
--   fight  -> fights the nearest live foe with light attacks, the player kept topped up, until it is KO (45 s cap)
--   protect true|false -> keeps the player from being KO'd and topped up while the refusal paths are tested
-- The client half (prompts, dialogue choices, packet log) runs from execute_luau in the Client DataModel.
-- Evidence type: seeded Studio diagnostic against the live services, mock persistence.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() or not RunService:IsServer() then return end

local SS = game:GetService("ServerStorage")
local SSS = game:GetService("ServerScriptService")
local Players = game:GetService("Players")
local Http = game:GetService("HttpService")
local function find(name)
	for _, d in SSS:GetDescendants() do
		if d.Name == name and d:IsA("ModuleScript") then return d end
	end
end
local Characters = require(find("CharacterService"))
local Persistence = require(find("PersistenceService"))
local AI = require(find("AIService"))
local Quest = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.QuestRules)
local FIGHT_TIMEOUT = 45

local function nearestFoe(actor)
	local best, bestId, bestDistance = nil, nil, 90
	for id, e in Characters.Entities() do
		if e ~= actor and e.Root and e.Fighter and e.Fighter.State ~= "KO" and not Players:GetPlayerFromCharacter(e.Model) then
			local distance = (e.Root.Position - actor.Root.Position).Magnitude
			if distance < bestDistance then best, bestId, bestDistance = e, id, distance end
		end
	end
	return best, bestId, bestDistance
end

local probe = SS:FindFirstChild("RdErrand") or Instance.new("BindableFunction")
probe.Name = "RdErrand"
probe.OnInvoke = function(command, a, b, c)
	local player = Players:GetPlayers()[1]
	if not player then return "no player" end
	local id = player.UserId
	local actor = Characters.GetActor(id)
	if command == "state" then
		local p = Persistence.Get(id)
		local story = p and p.souls.world.story or {}
		return Http:JSONEncode({
			qi = p and p.qiEssence, ore = p and p.inventory.Materials[Quest.Reward.Material], story = story,
			stage = Quest.stage(story), hunting = AI.IsHunting(id), state = actor and actor.Fighter.State,
			pos = actor and { math.floor(actor.Root.Position.X), math.floor(actor.Root.Position.Y), math.floor(actor.Root.Position.Z) },
		})
	elseif command == "tp" then
		player.Character:PivotTo(CFrame.new(a, b, c))
		return "ok"
	elseif command == "protect" then
		if not actor then return "no actor" end
		local fighter = actor.Fighter
		probe:SetAttribute("Protect", a == true)
		if a == true then
			probe:SetAttribute("Original", fighter.KOProtected == true)
			fighter.KOProtected = true
			task.spawn(function()
				while probe:GetAttribute("Protect") and Characters.GetActor(id) == actor do
					fighter.ActiveHP, fighter.RecoverableHP, fighter.PermanentDeficit = fighter.MaxHP, 0, 0
					task.wait(0.2)
				end
			end)
		else
			fighter.KOProtected = probe:GetAttribute("Original") == true
		end
		return "protect " .. tostring(a == true)
	elseif command == "fight" then
		if not actor then return "no actor" end
		local fighter = actor.Fighter
		local protection = fighter.KOProtected
		fighter.KOProtected = true
		local foe, foeId = nearestFoe(actor)
		if not foe then fighter.KOProtected = protection; return "no foe within 90 studs" end
		local name, started = foe.Model and foe.Model.Name or tostring(foeId), os.clock()
		while foe.Fighter.State ~= "KO" and os.clock() - started < FIGHT_TIMEOUT and Characters.GetEntity(foeId) == foe do
			fighter.ActiveHP, fighter.RecoverableHP, fighter.PermanentDeficit = fighter.MaxHP, 0, 0
			fighter.Posture, fighter.Stamina = 0, fighter.MaxStamina
			local offset = foe.Root.Position - actor.Root.Position
			local flat = Vector3.new(offset.X, 0, offset.Z)
			local aim = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zero
			Characters.PushIntent(id, "Light", nil, aim.X, aim.Z)
			task.wait(0.45)
		end
		fighter.KOProtected = protection
		return Http:JSONEncode({ foe = name, ko = foe.Fighter.State == "KO", seconds = math.floor((os.clock() - started) * 10) / 10 })
	end
	return "unknown command"
end
probe.Parent = SS

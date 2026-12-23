--!nonstrict
-- Studio-only pilot for tools/qa/monk_take.py: plays the player's side of an Oath-Bound Monk fight with one answer, so each
-- film shows that answer paying off. Injected as a Script during Play (the live modules), never saved.
-- Workspace attribute MonkPilot: Deflect, Dodge, Heavy, Feint, Mixed, LightsOnly; empty stands still. MonkTally: what landed.
-- It reads only what the screen shows (the warning and the stance on the Monk's model) after 0.25 s, as a player would.
if not game:GetService("RunService"):IsStudio() then return end
local Players = game:GetService("Players")
local Characters = require(game:GetService("ServerScriptService"):FindFirstChild("CharacterService", true))
local Settings = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.CombatSettings)
local Combat = require(game:GetService("ReplicatedStorage").AsurasPath.Simulation.CombatRules)
local REACTION = 0.25
local tally, seen, plan, nextProbe, feintAt = {}, nil, nil, 0, nil
local openFrom, stance, stanceAt = nil, nil, 0

Characters.Subscribe(function(event)
	tally[event.Kind] = (tally[event.Kind] or 0) + 1
end)
workspace:GetAttributeChangedSignal("MonkPilot"):Connect(function()
	tally, seen, plan, nextProbe, feintAt, openFrom = {}, nil, nil, Characters.Now() + 1, nil, nil
end)

local function own()
	local player = Players:GetPlayers()[1]
	local id = player and player.Character and Characters.GetEntityByModel(player.Character)
	return id and Characters.GetEntity(id)
end
local function monk(me)
	local best, near = nil, math.huge
	for _, e in Characters.Entities() do
		if e.Kind == "Enemy" and e.Fighter.State ~= "KO" and e.Model:GetAttribute("AsuraDefinition") == "CorruptWanderingMonk" then
			local d = (e.Root.Position - me.Root.Position).Magnitude
			if d < near then best, near = e, d end
		end
	end
	return best, near
end

while true do
	task.wait()
	local mode, me = workspace:GetAttribute("MonkPilot"), own()
	local foe, gap = nil, nil
	if me and type(mode) == "string" and mode ~= "" then foe, gap = monk(me) end
	if me and foe and gap < 60 then
		local now, f, s = Characters.Now(), me.Fighter, foe.Fighter
		local to = Vector3.new(foe.Root.Position.X - me.Root.Position.X, 0, foe.Root.Position.Z - me.Root.Position.Z).Unit
		local function press(action, d) Characters.PushIntent(me.Id, action, nil, (d or to).X, (d or to).Z) end
		if gap > 6 then
			me.Humanoid:MoveTo(foe.Root.Position - to * 5.4)
		elseif me.Humanoid.MoveDirection.Magnitude > 0 then
			me.Humanoid:MoveTo(me.Root.Position)
		end
		-- the warning, a reaction later
		local tell = foe.Model:GetAttribute("AsuraTelegraph")
		if tell and tell ~= seen then
			seen = tell
			local _, move, impact = string.match(tell, "^(%a+)|([^|]*)|([%d%.]+)$")
			local answer = mode
			if mode == "Mixed" or mode == "Heavy" or mode == "Feint" then
				answer = if move == "Unarmed_RaisedElbow" or move == "Unarmed_Running" then "Dodge" elseif move == "Unarmed_HangingPalm" and mode == "Mixed" then "Heavy" else "Deflect"
			end
			if impact and mode ~= "LightsOnly" then
				local at = if answer == "Heavy" then now + REACTION else math.max(now + REACTION, tonumber(impact) - 0.05)
				plan = { Answer = answer, At = at, Over = tonumber(impact) + 0.15 }
			end
		end
		if foe.Model:GetAttribute("AsuraFoeStance") ~= stance then stance, stanceAt = foe.Model:GetAttribute("AsuraFoeStance"), now end
		if feintAt and now >= feintAt then
			feintAt = nil
			Combat.tryFeint(f, now, {})
		end
		if mode == "LightsOnly" then
			if gap < 8 and now >= nextProbe then nextProbe = now + 0.13; press("Light") end
		elseif s.State == "StanceBroken" then
			if gap < 5.8 and now >= nextProbe then nextProbe = now + 0.3; press("Heavy") end
		elseif plan then
			if not plan.Done and now >= plan.At then
				plan.Done = true
				if plan.Answer == "Dodge" then press("Dash", Vector3.new(-to.Z, 0, to.X))
				else press(plan.Answer) end
			end
			if now > plan.Over then plan = nil end
		else
			local reels = s.State == "Blockstun" and now < s.RecoilUntil
			openFrom = if reels then openFrom or now else nil
			if openFrom and now >= openFrom + 0.15 then
				if gap < 7.6 and now >= nextProbe then nextProbe = now + 0.13; press("Light") end
			elseif not openFrom and gap < 7.2 and f.State == "Idle" and now >= nextProbe and stance and now >= stanceAt + REACTION then
				nextProbe = now + 1.8
				if mode == "Heavy" then press("Heavy")
				elseif mode == "Feint" or mode == "Mixed" then
					press("Heavy")
					tally.Try = (tally.Try or 0) + 1
					if tally.Try % 2 == 0 then feintAt = now + math.min(0.1, Settings.Feint.Window * 0.7) end -- the first heavy teaches him to reach, the second is the lie
				else press("Light") end
			end
		end
		local list = {}
		for kind, n in tally do table.insert(list, kind .. "=" .. n) end
		table.sort(list)
		workspace:SetAttribute("MonkTally", string.format("me %d foe %d | %s", f.ActiveHP, s.ActiveHP, table.concat(list, " ")))
	end
end

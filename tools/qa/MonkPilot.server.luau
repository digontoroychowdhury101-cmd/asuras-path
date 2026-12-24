--!nonstrict
-- Studio-only pilot for tools/qa/monk_take.py: plays the player's side of an Oath-Bound Monk fight with one answer, so each
-- film shows that answer paying off. Injected as a Script during Play (the live modules), never saved.
-- Workspace attribute MonkPilot: Deflect, Dodge, Heavy, Under, Mixed, Knee, LightsOnly; empty stands still. MonkTally: what landed; MonkLog: every
-- blow in order (second, who > whom, what came of it, the move), to lay beside tools/foe_sim.luau.
-- It reads only what the screen shows (the warning on every Monk, the stance on the nearest) after 0.25 s, as a player would.
if not game:GetService("RunService"):IsStudio() then return end
local Players = game:GetService("Players")
local Characters = require(game:GetService("ServerScriptService"):FindFirstChild("CharacterService", true))
local REACTION = 0.25
local knees, ranAt = 0, nil
local tally, seen, plans, nextProbe = {}, {}, {}, 0 -- seen and plans by the Monk they are about
local openFrom, stance, stanceAt = nil, nil, 0
local began, lines = 0, {}

Characters.Subscribe(function(event)
	tally[event.Kind] = (tally[event.Kind] or 0) + 1
	if event.Kind == "Rally" or #lines >= 150 then return end
	local function name(id) local e = Characters.GetEntity(id) return if not e then "?" elseif e.Kind == "Player" then "me" else "M" .. id end
	local from = Characters.GetEntity(event.Source)
	local move = from and from.Fighter.Move
	table.insert(lines, string.format("%.2f %s>%s %s %s %d", Characters.Now() - began, name(event.Source), name(event.Target), event.Kind, if move then move.Id else "-", event.Value or 0))
	workspace:SetAttribute("MonkLog", table.concat(lines, "\n"))
	if event.Kind == "KO" then workspace:SetAttribute("MonkTally", (workspace:GetAttribute("MonkTally") or "") .. " KO " .. name(event.Target)) end
end)
workspace:GetAttributeChangedSignal("MonkPilot"):Connect(function()
	tally, seen, plans, nextProbe, openFrom = {}, {}, {}, Characters.Now() + 1, nil
	began, lines = Characters.Now(), {}
	workspace:SetAttribute("MonkLog", "")
	workspace:SetAttribute("MonkTally", "")
end)

local function own()
	local player = Players:GetPlayers()[1]
	local id = player and player.Character and Characters.GetEntityByModel(player.Character)
	return id and Characters.GetEntity(id)
end
local function monks(me)
	local best, near, all = nil, math.huge, {}
	for _, e in Characters.Entities() do
		if e.Kind == "Enemy" and e.Fighter.State ~= "KO" and e.Model:GetAttribute("AsuraDefinition") == "CorruptWanderingMonk" then
			local d = (e.Root.Position - me.Root.Position).Magnitude
			if d < 60 then table.insert(all, e) end
			if d < near then best, near = e, d end
		end
	end
	return best, near, all
end

while true do
	task.wait()
	local mode, me = workspace:GetAttribute("MonkPilot"), own()
	local foe, gap, all = nil, nil, {}
	if me and type(mode) == "string" and mode ~= "" then foe, gap, all = monks(me) end
	local mood = foe and foe.Model:GetAttribute("AsuraAIMode")
	if mood ~= "Engage" and mood ~= "Combat" and mood ~= "StanceBroken" then foe = nil end -- he stands for two seconds when he rises: nobody strikes a sleeper
	if me and foe and gap < 60 then
		local now, f, s = Characters.Now(), me.Fighter, foe.Fighter
		local function toward(e) return Vector3.new(e.Root.Position.X - me.Root.Position.X, 0, e.Root.Position.Z - me.Root.Position.Z).Unit end
		local to = toward(foe)
		local function press(action, d) Characters.PushIntent(me.Id, action, nil, (d or to).X, (d or to).Z) end
		-- A sword's length off while he waits, as a player stands; in close to strike.
		local want = if mode == "LightsOnly" or openFrom or now >= nextProbe or s.State == "StanceBroken" then 5.4 else 8.2
		if gap > want + 0.6 then
			me.Humanoid:MoveTo(foe.Root.Position - to * want)
		elseif me.Humanoid.MoveDirection.Magnitude > 0 then
			me.Humanoid:MoveTo(me.Root.Position)
		end
		if mode == "Knee" then -- run from him and he comes with the flying knee: once the player runs on, once turns back and stands close, in turn
			local tell = foe.Model:GetAttribute("AsuraTelegraph")
			if tell and tell ~= seen[foe.Id] and string.find(tell, "Unarmed_Running", 1, true) then seen[foe.Id], knees, ranAt = tell, knees + 1, now + REACTION end
			local back = ranAt and now >= ranAt and now < ranAt + 1.4 and knees % 2 == 0
			me.Humanoid:MoveTo(foe.Root.Position - to * (if back then 3.5 else 30))
			continue
		end
		-- the warning, a reaction later
		for _, e in all do
			local tell = e.Model:GetAttribute("AsuraTelegraph")
			if not tell or tell == seen[e.Id] then continue end
			seen[e.Id] = tell
			local _, move, impact = string.match(tell, "^(%a+)|([^|]*)|([%d%.]+)$")
			local answer = mode
			if mode == "Mixed" or mode == "Heavy" or mode == "Under" then
				answer = if move == "Unarmed_RaisedElbow" or move == "Unarmed_Running" then "Dodge" elseif move == "Unarmed_HangingPalm" and mode ~= "Under" then "Heavy" else "Deflect"
			end
			if impact and mode ~= "LightsOnly" then
				local at = if answer == "Heavy" then now + REACTION else math.max(now + REACTION, tonumber(impact) - 0.05)
				plans[e.Id] = { Answer = answer, At = at, Over = tonumber(impact) + 0.15, From = e }
			end
		end
		if foe.Model:GetAttribute("AsuraFoeStance") ~= stance then stance, stanceAt = foe.Model:GetAttribute("AsuraFoeStance"), now end
		if mode == "LightsOnly" then
			if gap < 8 and now >= nextProbe then nextProbe = now + 0.13; press("Light") end
		elseif s.State == "StanceBroken" then
			if gap < 5.8 and now >= nextProbe then nextProbe = now + 0.3; press("Heavy") end
		elseif next(plans) then
			for id, plan in plans do
				if not plan.Done and now >= plan.At then
					plan.Done = true
					local at = toward(plan.From)
					if plan.Answer == "Dodge" then press("Dash", Vector3.new(-at.Z, 0, at.X))
					else press(plan.Answer, at) end
				end
				if now > plan.Over then plans[id] = nil end
			end
		else
			local reels = stance == "Open" or s.State == "Blockstun" and now < s.RecoilUntil
			openFrom = if reels then openFrom or now else nil
			if openFrom and now >= openFrom + 0.15 then
				if gap < 7.6 and now >= nextProbe then nextProbe = now + 0.13; press("Light") end
			elseif not openFrom and gap < 7.2 and f.State == "Idle" and now >= nextProbe and stance and now >= stanceAt + REACTION then
				nextProbe = now + 1.8
				-- A heavy through the listening hand, a light under the reaching one. Until a hand shows, Under throws the heavies that make him reach.
				local heavy = if stance == "Reach" then false elseif stance == "Listening" then mode ~= "Deflect" and mode ~= "Dodge" else mode == "Under"
				if heavy or stance ~= "Listening" then press(if heavy then "Heavy" else "Light") end
			end
		end
		local list = {}
		for kind, n in tally do table.insert(list, kind .. "=" .. n) end
		table.sort(list)
		workspace:SetAttribute("MonkTally", string.format("me %d foe %d | %s", f.ActiveHP, s.ActiveHP, table.concat(list, " ")))
	end
end

--!nonstrict
-- Studio-only pilot for tools/qa/anselm_take.py: plays the player's side of Anselm's fight so a film shows it being fought well.
-- Injected as a Script during Play (the live modules), never saved. Changes no rule; it keeps the player alive for the film.
-- Workspace attribute AnselmPilot: Fight answers each warning 0.25 s after it shows (deflect or dash, as the banner asks) and strikes
-- while he is open; Stand does nothing. AnselmTally: what landed. AnselmRuler: true hangs a banded stick beside the player
-- (0.5-stud bands; the red band starts at StillTop) so a still shows how high the lake is drawn.
if not game:GetService("RunService"):IsStudio() then return end
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Characters = require(game:GetService("ServerScriptService"):FindFirstChild("CharacterService", true))
local Rules = require(RS.AsurasPath.Shared.BossEncounterRules)
local top = require(RS.AsurasPath.Shared.Overworld).shenLake().StillTop
local REACTION = 0.25
local tally, seen, plan, nextStrike = {}, nil, nil, 0

Characters.Subscribe(function(event) tally[event.Kind] = (tally[event.Kind] or 0) + 1 end)
workspace:GetAttributeChangedSignal("AnselmPilot"):Connect(function() tally, seen, plan = {}, nil, nil end)

local ruler = Instance.new("Model")
ruler.Name = "AnselmRuler"
for i = -4, 7 do
	local band = Instance.new("Part")
	band.Size, band.Material, band.Anchored, band.CanCollide, band.CanQuery = Vector3.new(0.5, 0.5, 0.5), Enum.Material.Neon, true, false, false
	band.Color = if i == 0 then Color3.new(1, 0, 0) elseif i % 2 == 0 then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
	band.Name, band.CFrame, band.Parent = "Band" .. i, CFrame.new(0, top + (i + 0.5) * 0.5, 0), ruler
end
ruler.WorldPivot = CFrame.new(0, top, 0)

local function fighters()
	local player, me, foe = Players:GetPlayers()[1], nil, nil
	for _, e in Characters.Entities() do
		if player and e.Model == player.Character then me = e
		elseif e.Kind == "Enemy" and e.Model:GetAttribute("AsuraLookKey") == "GrandmasterShen" and e.Fighter.State ~= "KO" then foe = e end
	end
	return me, foe
end

while true do
	task.wait()
	local mode, me, foe = workspace:GetAttribute("AnselmPilot"), fighters()
	ruler.Parent = if me and workspace:GetAttribute("AnselmRuler") then workspace else nil
	if me and me.Fighter.State ~= "KO" then
		me.Fighter.ActiveHP, me.Fighter.KOProtected = me.Fighter.MaxHP, true -- injuries left 48 health on 24 Dec and one wave ended the film
		if ruler.Parent then -- behind the player on the fighters' line, so the side camera sees it (24 Dec: at +X it stood hidden behind him)
			local back = if foe then (me.Root.Position - foe.Root.Position) * Vector3.new(1, 0, 1) else Vector3.xAxis
			local at = me.Root.Position + (if back.Magnitude > 0.1 then back.Unit else Vector3.xAxis) * 3
			ruler:PivotTo(CFrame.new(at.X, top, at.Z))
		end
	end
	local hold = workspace:GetAttribute("AnselmHold") -- a share of his life at which a picture wants him
	if foe and hold then foe.Fighter.ActiveHP = foe.Fighter.MaxHP * hold end
	-- his first form goes on for the whole take (24 Dec: he was beaten 30 s in and the later films showed an empty lake)
	if foe and not workspace:GetAttribute("AnselmTurn") and foe.Fighter.ActiveHP < foe.Fighter.MaxHP * 0.6 then foe.Fighter.ActiveHP = foe.Fighter.MaxHP end
	if not (me and foe) or mode ~= "Fight" then continue end
	local now, s = Characters.Now(), foe.Fighter
	local flat = Vector3.new(foe.Root.Position.X - me.Root.Position.X, 0, foe.Root.Position.Z - me.Root.Position.Z)
	local gap, to = flat.Magnitude, if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
	if gap > 7 then me.Humanoid:MoveTo(foe.Root.Position - to * 5.5) end
	local tell = foe.Model:GetAttribute("AsuraTelegraph")
	if tell and tell ~= seen then
		seen = tell
		local _, move, impact = string.match(tell, "^(%a+)|([^|]*)|([%d%.]+)$")
		local kind = foe.Model:GetAttribute("AsuraBossAttack")
		local dodge = kind ~= nil and select(2, Rules.classify(kind)) ~= "Deflect"
		if impact then plan = { Dodge = dodge, At = math.max(now + REACTION, tonumber(impact) - 0.06), Over = tonumber(impact) + 0.2 } end
	end
	if plan then
		if not plan.Done and now >= plan.At then
			plan.Done = true
			local side = Vector3.new(-to.Z, 0, to.X)
			if plan.Dodge then Characters.PushIntent(me.Id, "Dash", nil, side.X, side.Z) elseif not workspace:GetAttribute("OwnHand") then Characters.PushIntent(me.Id, "Deflect", nil, to.X, to.Z) end -- OwnHand: a line presses the guard on the player's machine
		end
		if now > plan.Over then plan = nil end
	elseif gap < 7.5 and now >= nextStrike and s.State ~= "StanceBroken" then -- never the deathblow: it takes 0.6 of his life at once, and the change begins before he can be healed (1393: form two on the pictures of form one)
		nextStrike = now + 0.15
		Characters.PushIntent(me.Id, "Light", nil, to.X, to.Z)
	end
	local list = {}
	for kind, n in tally do table.insert(list, kind .. "=" .. n) end
	table.sort(list)
	workspace:SetAttribute("AnselmTally", string.format("me %d foe %d | %s", me.Fighter.ActiveHP, s.ActiveHP, table.concat(list, " ")))
end

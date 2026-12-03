--!strict
-- Paste into a temporary Script in ServerScriptService in a disposable Studio Play session.
-- Start the client snippet below on the Client datamodel. The server waits for its handshake.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Services = game:GetService("ServerScriptService").AsurasPath.Services
local Shared = ReplicatedStorage.AsurasPath
local AI = require(Services.AIService)
local Characters = require(Services.CharacterService)
local Combat = require(Shared.Simulation.CombatRules)
local GuardRoster = require(Shared.Shared.GuardRoster)
local ThreatCode = require(Shared.Shared.ThreatCode)

type Answer = ThreatCode.Answer
local ANSWERS: { Answer } = { "Deflect", "Dodge", "Clear" }
local SPAWN = "DM_Warden_Graves"
local PROBE = "M102ThreatMarkProbe"
local MIN_HOLD = 0.6

local lines: { string } = {}
local function log(line: string)
	table.insert(lines, line)
	print(line)
	script:SetAttribute("Log", table.concat(lines, "\n"))
end

local function untilTrue(seconds: number, predicate: () -> boolean): boolean
	local deadline = os.clock() + seconds
	repeat
		if predicate() then return true end
		task.wait()
	until os.clock() >= deadline
	return false
end

for _, answer in ANSWERS do
	script:SetAttribute("ThreatSeen_" .. answer, false)
	script:SetAttribute("ThreatResolved_" .. answer, false)
	script:SetAttribute("ThreatCancelled_" .. answer, false)
end

local restorePlayer: (() -> ())? = nil
local stopWatchingMelee: (() -> ())? = nil
local foe: Characters.Entity? = nil
local activeAnswer: Answer? = nil
local errors: { [Answer]: string } = {}
local reported: { [Answer]: number } = {}
local bridge = Instance.new("RemoteEvent")
bridge.Name = PROBE
local originalCue = Characters.Cue
local function finish(answer: Answer, cancelled: boolean)
	script:SetAttribute((if cancelled then "ThreatCancelled_" else "ThreatResolved_") .. answer, true)
end

local ok, problem = pcall(function()
	local player: Characters.Entity? = nil
	assert(untilTrue(15, function()
		local first = Players:GetPlayers()[1]
		player = if first then Characters.GetEntity(first.UserId) else nil
		return player ~= nil
	end), "no player entity")
	local own = assert(player)
	local client = assert(own.Player)
	local originalPivot, anchored, protected = own.Model:GetPivot(), own.Root.Anchored, own.Fighter.KOProtected
	restorePlayer = function()
		own.Root.Anchored, own.Fighter.KOProtected = anchored, protected
		Characters.Teleport(own.Id, originalPivot)
	end

	local id = assert(AI.SpawnMob(SPAWN), "no Hollow-Bell Warden")
	local warden = assert(Characters.GetEntity(id))
	foe = warden
	warden.Model:SetAttribute(PROBE, true)
	local sight = RaycastParams.new()
	sight.FilterType = Enum.RaycastFilterType.Exclude
	sight.FilterDescendantsInstances = { own.Model, warden.Model }
	local function placePlayer(distance: number?)
		local reach = distance or 10
		local position = warden.Root.Position
		local look = warden.Root.CFrame.LookVector
		-- Ten studs is inside both the Warden's twelve-stud trigger and the seventy-stud mark range.
		-- The Warden must see the player before its Hollow Toll, and terrace dressing can block the
		-- spot straight ahead, so take the first of sixteen bearings with a clear sight line.
		local spot = position + look * reach
		local eye = position + Vector3.new(0, 2, 0)
		for step = 0, 15 do
			local candidate = position + CFrame.Angles(0, step * math.pi / 8, 0):VectorToWorldSpace(look) * reach
			if not workspace:Raycast(eye, candidate + Vector3.new(0, 2, 0) - eye, sight) then
				spot = candidate
				break
			end
		end
		Characters.Teleport(own.Id, CFrame.lookAt(spot, position))
	end
	own.Root.Anchored, own.Fighter.KOProtected = true, true
	placePlayer()
	local ready = false
	bridge.OnServerEvent:Connect(function(sender, rawAnswer, shape, opacity)
		if sender ~= client then return end
		if rawAnswer == "Ready" then
			ready = true
			return
		end
		local answer = ThreatCode.answer(rawAnswer)
		if answer and answer == activeAnswer and shape == ThreatCode.Marks[answer].Shape
			and type(opacity) == "number" and opacity > 0.5 and opacity <= 1 then
			reported[answer] = math.max(reported[answer] or 0, opacity)
			script:SetAttribute("ClientOpacity_" .. answer, reported[answer])
		end
	end)
	bridge.Parent = ReplicatedStorage
	assert(untilTrue(60, function() return ready end), "client snippet did not connect")

	-- releaseShockwave emits this cue even when the wave misses. updateSignature's cancel path skips it.
	Characters.Cue = function(kind, sourceId, payload)
		originalCue(kind, sourceId, payload)
		if kind == "Shockwave" and sourceId == id and activeAnswer == "Clear" then
			finish("Clear", false)
		end
	end

	for _, answer in ANSWERS do
		local ran, err = pcall(function()
			assert(AI.ResetMob(SPAWN), "unable to reset Warden")
			placePlayer()
			activeAnswer = answer
			if answer ~= "Clear" then
				local fighter = warden.Fighter
				fighter.Qi = 100
				local accepted, reason = Combat.tryAttack(fighter, "WeaponArt", Characters.Now())
				assert(accepted and reason == "Guandao_Art", reason)
				-- Only the probe's in-flight copy gets more startup so the client can sample it after replication.
				local move = table.clone(assert(fighter.Move))
				move.Timing = table.clone(move.Timing)
				move.Timing.StartupSeconds = 0.9
				if answer == "Dodge" then
					assert(GuardRoster.archetypeOf("HollowBellWarden") == "Brute"
						and GuardRoster.ArchetypeAnswers.Brute == "Dodge")
					-- Clear the explicit answer so the Brute guard row must supply Dodge.
					move.Answer = nil
				end
				fighter.Move = move
				fighter.StateEnd = fighter.MoveStart + move.Timing.StartupSeconds
				local started = fighter.MoveStart
				stopWatchingMelee = Characters.OnStep(function()
				if script:GetAttribute("ThreatResolved_" .. answer) or script:GetAttribute("ThreatCancelled_" .. answer) then
					return
				end
					if warden.Fighter ~= fighter or fighter.Move ~= move or fighter.MoveStart ~= started then
						finish(answer, true)
					elseif fighter.State == "Recovery" then
						finish(answer, false)
					elseif fighter.State ~= "Startup" and fighter.State ~= "Active" then
						finish(answer, true)
					end
				end)
			end

			local nextPlace = 0
			assert(untilTrue(if answer == "Clear" then 25 else 2, function()
				-- The Warden patrols a walled court and notices only what it can see. Until it does,
				-- keep the player inside its six-stud close range on a clear bearing.
				local mode = AI.GetMode(id)
				if answer == "Clear" and (mode == "Idle" or mode == "Patrol") and os.clock() >= nextPlace then
					placePlayer(5)
					nextPlace = os.clock() + 0.5
				end
				return warden.Model:GetAttribute(ThreatCode.ATTRIBUTE_NAME) == answer
			end), "answer missing in windup")
			script:SetAttribute("ThreatSeen_" .. answer, true)
			local seenAt = os.clock()
			local telegraph = warden.Model:GetAttribute("AsuraTelegraph")
			assert(untilTrue(4, function()
				if script:GetAttribute("ThreatResolved_" .. answer) then return true end
				if answer == "Clear" and (not warden.Model.Parent or warden.Model:GetAttribute("AsuraTelegraph") ~= telegraph) then
					finish(answer, true)
				end
				return script:GetAttribute("ThreatCancelled_" .. answer) == true
			end), "attack produced no resolve or cancel signal")
			assert(os.clock() - seenAt >= MIN_HOLD, "warning window shorter than 0.6 seconds")
			assert(untilTrue(2, function() return reported[answer] ~= nil end), "client did not see the visible shape")
		end)
		if stopWatchingMelee then stopWatchingMelee(); stopWatchingMelee = nil end
		if not ran then errors[answer] = tostring(err) end
	end
end)

Characters.Cue = originalCue
bridge:Destroy()
if foe then
	foe.Model:SetAttribute(PROBE, nil)
	AI.ResetMob(SPAWN)
end
if restorePlayer then restorePlayer() end

local overall = ok
for _, answer in ANSWERS do
	local seen = script:GetAttribute("ThreatSeen_" .. answer) == true
	local resolved = script:GetAttribute("ThreatResolved_" .. answer) == true
	local pass = seen and resolved and reported[answer] ~= nil and errors[answer] == nil
	local outcome = if script:GetAttribute("ThreatResolved_" .. answer) then "resolved"
		elseif script:GetAttribute("ThreatCancelled_" .. answer) then "cancelled" else "no outcome"
	log(string.format("%s %s (%s, client opacity %.3f)%s", if pass then "PASS" else "FAIL", answer,
		outcome, reported[answer] or 0, if errors[answer] then " " .. errors[answer] else ""))
	script:SetAttribute("Result_" .. answer, if pass then "PASS" else "FAIL")
	overall = overall and pass
end
local result = if overall then "PASS" else "FAIL"
log(if ok then result else result .. " " .. tostring(problem))
script:SetAttribute("Result", result)
script:SetAttribute("Done", true)

--[[
CLIENT SNIPPET (run with execute_luau on the Client datamodel, during the server probe)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local ThreatCode = require(ReplicatedStorage.AsurasPath.Shared.ThreatCode)
local entities = workspace:WaitForChild("AsurasPath"):WaitForChild("Entities")
local probe = assert(ReplicatedStorage:WaitForChild("M102ThreatMarkProbe", 360))
local peak, reported = {}, {}
for answer in ThreatCode.Marks do
	player:SetAttribute("ClientSaw_" .. answer, false)
	player:SetAttribute("ClientOpacity_" .. answer, 0)
end

-- ThreatMarkAnswer and ThreatMarkShape are set on the BillboardGui by ThreatMarks.
local function inspect(gui)
	if not gui:IsA("BillboardGui") or not gui.Enabled or not gui.Adornee then return end
	local model = gui.Adornee:FindFirstAncestorOfClass("Model")
	if not model or not model:GetAttribute("M102ThreatMarkProbe") then return end
	local answer = ThreatCode.answer(gui:GetAttribute(ThreatCode.MARK_ANSWER_ATTRIBUTE))
	local shape = gui:GetAttribute(ThreatCode.MARK_SHAPE_ATTRIBUTE)
	if not answer or shape ~= ThreatCode.Marks[answer].Shape then return end
	local group = gui:FindFirstChildOfClass("CanvasGroup")
	if not group or not group.Visible then return end
	local opacity = 1 - group.GroupTransparency
	player:SetAttribute("ClientSaw_" .. answer, true)
	if opacity > (peak[answer] or 0) then
		peak[answer] = opacity
		player:SetAttribute("ClientOpacity_" .. answer, opacity)
	end
	if group.GroupTransparency < 0.5 and not reported[answer] then
		reported[answer] = true
		probe:FireServer(answer, shape, opacity)
	end
end

local function findFoe()
	for _, model in entities:GetChildren() do
		if model:GetAttribute("M102ThreatMarkProbe") then return model end
	end
	return nil
end

local ready = false
local deadline = os.clock() + 120
while probe.Parent and os.clock() < deadline do
	for _, gui in playerGui:GetDescendants() do inspect(gui) end
	local foe = findFoe()
	if foe then
		if not ready then
			ready = true
			probe:FireServer("Ready")
		end
		-- ThreatMarks parents each billboard to the foe's root in Workspace.
		for _, gui in foe:GetDescendants() do inspect(gui) end
	end
	task.wait()
end
]]

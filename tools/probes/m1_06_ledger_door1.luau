-- Studio Play probe for expansion card M1-06 (the Chapter's ledger, Door 1, acceptance 8).
-- Paste this as the Source of a temporary Script in ServerScriptService during a one-player Play.
-- The probe starts at LedgerAsk and can use an existing captain flag. Read the result from Log and Done.
-- The client half sends the real DialogueIntent choices and observes the objective and Frostmere notice. A server
-- script cannot set RunContext, so copy this file to m1_06.server.luau and m1_06.client.luau and inject both with
-- tools/qa/qa_inject.py, server first (the suffix picks Script or LocalScript in PlayerScripts). The halves meet on
-- ReplicatedStorage.M1_06_ProbeRelay.
local Run = game:GetService("RunService")
if not Run:IsStudio() then return end
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local function waitFor(fn, seconds, interval)
	local deadline = os.clock() + seconds
	repeat
		local value = fn()
		if value ~= nil and value ~= false then return value end
		task.wait(interval or 0.2)
	until os.clock() >= deadline
	return nil
end

if Run:IsClient() then
	local relay = RS:WaitForChild("M1_06_ProbeRelay", 60)
	if not relay then return end
	local shared = RS:WaitForChild("AsurasPath")
	local dialogue = shared.Net:WaitForChild("DialogueIntent")
	local Rules = require(shared.Shared.DialogueRules)
	local Ledger = require(shared.Shared.QuestRules).Ledger
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local current, lastChoice

	dialogue.OnClientEvent:Connect(function(packet)
		if packet.action == "Dialogue" and (packet.npc == Ledger.Digger.Primary or packet.npc == Ledger.Digger.Standin) then
			current = packet
			relay:FireServer("Dialogue", packet.npc, packet.node, packet.message)
		elseif packet.action == "Result" and packet.title == "FROSTMERE" then
			relay:FireServer("Notice", packet.message)
		elseif packet.action == "Refused" then
			relay:FireServer("Refused", packet.message)
		elseif packet.action == "Close" and current then
			current = nil
			relay:FireServer("Closed")
		end
	end)
	relay.OnClientEvent:Connect(function(command, value)
		if command == "Choose" then
			local node = current and Rules.node(current.npc, current.node)
			for index, choice in if node then node.Choices else {} do
				if choice.Action == value or (value == "Farewell" and choice.Close) then
					lastChoice = { action = "Choose", index = index, revision = current.revision }
					dialogue:FireServer(lastChoice)
					return
				end
			end
			relay:FireServer("Refused", "choice not offered: " .. value)
		elseif command == "Replay" and lastChoice then
			dialogue:FireServer(lastChoice)
		elseif command == "Objective" then
			local visible = waitFor(function()
				local tracker = playerGui:FindFirstChild("ObjectiveTracker", true)
				if not tracker or not tracker.Visible then return false end
				for _, label in tracker:GetChildren() do
					if label:IsA("TextLabel") and label.Visible and label.Text == value then return true end
				end
				return false
			end, 12)
			relay:FireServer("Objective", visible == true)
		end
	end)
	relay:FireServer("Ready")
	return
end

local out = {}
local function log(s)
	table.insert(out, s)
	script:SetAttribute("Log", table.concat(out, "\n"))
end
local failures = 0
local function check(name, condition, detail)
	if condition then
		log("PASS " .. name)
	else
		failures += 1
		log("FAIL " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end

local function setOnly(before, after, key)
	if not after or after[key] ~= true then return false end
	for name, value in before do
		if name ~= key and after[name] ~= value then return false end
	end
	for name, value in after do
		if name ~= key and before[name] ~= value then return false end
	end
	return true
end

local restorePlayer, client, clientLink
local releaseFoes = {}
local ok, err = pcall(function()
	local Services = game:GetService("ServerScriptService").AsurasPath.Services
	local Shared = RS.AsurasPath.Shared
	local AI = require(Services.AIService)
	local Chars = require(Services.CharacterService)
	local Dialogue = require(Services.DialogueService)
	local Persistence = require(Services.PersistenceService)
	local WorldService = require(Services.WorldService)
	local CampService = require(Services.GraveRobberCampService)
	local Camp = require(Shared.GraveRobberCamp)
	local Catalog = require(Shared.NarrativeCatalog)
	local Ledger = require(Shared.QuestRules).Ledger
	local Overworld = require(Shared.Overworld)
	local Combat = require(RS:FindFirstChild("CombatRules", true) :: ModuleScript)

	local map = assert(workspace:WaitForChild("Map_Overworld", 60), "Map_Overworld missing")
	log("Waiting for all overworld terrain")
	assert(waitFor(function() return map:GetAttribute("AllReadySeconds") end, 400, 1), "overworld terrain did not finish")
	local p = assert(waitFor(function()
		local list = Players:GetPlayers()
		return if #list == 1 then list[1] else nil
	end, 45), "run in one-player Play")
	local pid = p.UserId
	local pe = assert(waitFor(function()
		local e = Chars.GetEntity(pid)
		return if e and e.Root then e else nil
	end, 30), "no player entity")
	local s = assert(waitFor(function() return WorldService.GetSession(pid) end, 30), "no world session")
	local function savedWorld()
		local profile = Persistence.Get(pid)
		return if profile then profile.souls.world else nil
	end
	local initial = assert(savedWorld(), "no saved profile")
	assert(Ledger.stage(initial.story) == "Ask", "Door 1 needs a profile at LedgerAsk to verify acceptance")

	local pose, anchored, protected = pe.Model:GetPivot(), pe.Root.Anchored, pe.Fighter.KOProtected
	restorePlayer = function()
		if Chars.GetEntity(pid) == pe and pe.Root.Parent then
			Chars.Teleport(pid, pose)
			pe.Root.Anchored = anchored
			pe.Fighter.KOProtected = protected
			return true
		end
		return false
	end
	pe.Root.Anchored = true
	pe.Fighter.KOProtected = true

	local stale = RS:FindFirstChild("M1_06_ProbeRelay")
	if stale then stale:Destroy() end
	local relay = Instance.new("RemoteEvent")
	relay.Name = "M1_06_ProbeRelay"
	client = relay
	local ready, closed, objective, refusal, packet
	local notices = {}
	clientLink = relay.OnServerEvent:Connect(function(player, kind, a, b, c)
		if player ~= p then return end
		if kind == "Ready" then
			ready = true
		elseif kind == "Dialogue" then
			packet = { Npc = a, Node = b, Message = c }
		elseif kind == "Notice" then
			table.insert(notices, a)
		elseif kind == "Refused" then
			refusal = a
		elseif kind == "Closed" then
			closed = true
		elseif kind == "Objective" then
			objective = a == true
		end
	end)
	relay.Parent = RS
	assert(waitFor(function() return ready end, 60), "client half did not start: inject this file again as .client.luau")

	local function at(point)
		local spot = point + Vector3.new(0, 2, 4)
		Chars.Teleport(pid, CFrame.lookAt(spot, Vector3.new(point.X, spot.Y, point.Z)))
	end
	local function openDigger(node)
		local figures = workspace:FindFirstChild("JadeCataclysm")
		for _, npc in { Ledger.Digger.Primary, Ledger.Digger.Standin } do
			local data = Catalog.NPCs[npc]
			local figure = figures and figures:FindFirstChild(npc)
			local torso = figure and figure:IsA("Model") and figure.PrimaryPart
			local prompt = torso and torso:FindFirstChildOfClass("ProximityPrompt")
			if not data.Unplaced and prompt and prompt.Enabled then
				at(Vector3.new(data.X, data.Y, data.Z))
				if waitFor(function()
					return pe.Fighter.State == "Idle" and not AI.IsHunting(pid)
				end, 15) then
					packet, refusal = nil, nil
					Dialogue.Open(p, npc)
					local opened = waitFor(function() return packet and packet.Npc == npc end, 5)
					if opened then
						assert(packet.Node == node, npc .. " opened " .. tostring(packet.Node) .. ", expected " .. node)
						check(data.Name .. " opens " .. node, true)
						return npc
					end
				end
			end
			log("NOTE " .. data.Name .. " could not open dialogue" .. (if refusal then " / " .. refusal else ""))
		end
		error("neither Chapter digger opened " .. node, 0)
	end
	local function choose(npc, action, nextNode)
		packet, refusal = nil, nil
		relay:FireClient(p, "Choose", action)
		local advanced = waitFor(function()
			return packet and packet.Npc == npc and packet.Node == nextNode
		end, 15)
		assert(advanced, action .. " failed: " .. tostring(refusal or (packet and packet.Message)))
	end
	local function farewell()
		closed = false
		relay:FireClient(p, "Choose", "Farewell")
		assert(waitFor(function() return closed end, 8), "dialogue did not close")
	end

	local npc = openDigger("LedgerAsk")
	choose(npc, "LedgerAccept", "LedgerAccepted")
	local accepted = assert(savedWorld(), "profile missing after LedgerAccept")
	check("acceptance saves only LedgerAccepted", setOnly(initial.story or {}, accepted.story, Ledger.Flags.Accepted))
	farewell()

	relay:FireClient(p, "Objective", "Get the grave robbers' ledger")
	waitFor(function() return objective ~= nil end, 15)
	check("the objective tracker shows step 1", objective == true)

	local function faceFoe(e)
		local g = e.Root.Position
		local look = e.Root.CFrame.LookVector
		local spot = g + Vector3.new(look.X, 0, look.Z).Unit * 2.5
		pe.Root.Anchored = true
		pe.Model:PivotTo(CFrame.lookAt(spot, g))
	end

	local trace = {}
	local function snap(e, id, step)
		table.insert(trace, string.format("  [%s] mode %s hunting %s fighter %s knots %s HP %.1f player %s",
			step, tostring(AI.GetMode(id)), tostring(AI.IsHunting(pid)), e.Fighter.State,
			tostring(e.Model:GetAttribute("KnotsLeft")), e.Fighter.ActiveHP, pe.Fighter.State))
	end
	local function flushTrace(label)
		log("TRACE " .. label)
		for _, line in trace do log(line) end
	end
	local BLOCKED = { StanceBroken = true, DeathblowVictim = true, DeathblowAttacker = true, KO = true }
	local OPEN = { Idle = true, Recovery = true, Blocking = true, Guard = true, Walking = true }
	local CONTACT = { Hit = true, CounterHit = true, Armored = true, Block = true, KO = true }
	local function playerIdle()
		return pe.Fighter.State == "Idle"
	end
	local function engaged(id)
		local mode = AI.GetMode(id)
		return mode == "Engage" or mode == "Combat" or mode == "StanceBroken"
	end
	-- Knot captains answer a Light pressed from their neutral (queue item 18r: 0 of 48 landed), so against them the
	-- probe presses only in their Recovery. Set CAPTAIN_OPENING to "Open" to use the ordinary foes' open states.
	local CAPTAIN_OPENING = "Recovery"
	local function foeOpen(e)
		if CAPTAIN_OPENING == "Recovery" and e.Model:GetAttribute("KnotsLeft") ~= nil then
			return e.Fighter.State == "Recovery"
		end
		return OPEN[e.Fighter.State] == true
	end
	local function openFight(e, id, label)
		for strike = 1, 4 do
			-- Strike in the foe's open frames: in its Startup or Active its swing lands first and the Light never connects.
			if not waitFor(function()
				return playerIdle() and (foeOpen(e) or e.Fighter.State == "KO")
			end, 8, 0) then
				snap(e, id, label .. " player and foe never open for a Light")
				return false
			end
			faceFoe(e)
			local function who(x) return x == pid and "P" or (x == id and "F" or tostring(x)) end
			local t0 = os.clock()
			local seen = {}
			local contact = false
			local disconnect = Chars.Subscribe(function(event)
				if event.Source == pid and event.Target == id and CONTACT[event.Kind] then
					contact = true
				end
				if ((event.Source == id and event.Target == pid) or (event.Source == pid and event.Target == id)) and #seen < 8 then
					table.insert(seen, string.format("%s>%s %s@+%.2f", who(event.Source), who(event.Target), event.Kind, os.clock() - t0))
				end
			end)
			local d0 = (e.Root.Position - pe.Root.Position).Magnitude
			local foeAtPush = e.Fighter.State
			local pushed = Chars.PushIntent(pid, "Light")
			local lastFoe = foeAtPush
			local opened = pushed and waitFor(function()
				-- The foe's state changes show an answer that raises no event (a wind-up or a dodge).
				if e.Fighter.State ~= lastFoe and #seen < 12 then
					lastFoe = e.Fighter.State
					table.insert(seen, string.format("F:%s@+%.2f", lastFoe, os.clock() - t0))
				end
				return contact and (engaged(id) or e.Fighter.State == "KO")
			end, 2, 0)
			disconnect()
			snap(e, id, string.format("%s strike %d (queued=%s, contact=%s, reach %.1f to %.1f studs, foe at push %s, events [%s])", label, strike, tostring(pushed),
				tostring(contact), d0, (e.Root.Position - pe.Root.Position).Magnitude, foeAtPush, table.concat(seen, " ")))
			if opened then return true end
		end
		return false
	end

	-- O-01: a real Light opens the fight. Reposition, break and queue Heavy without yielding across a readiness check.
	local function finish(e, id, label)
		local reason
		for attempt = 1, 3 do
			local step = string.format("%s attempt %d/3", label, attempt)
			log(step)
			snap(e, id, step)
			local before = e.Model:GetAttribute("KnotsLeft")
			if not openFight(e, id, step) then
				reason = "no Light contact with the foe in combat"
				continue
			end
			if e.Fighter.State == "KO" then return "Fall", nil, "Light" end
			if before ~= nil and e.Model:GetAttribute("KnotsLeft") == before - 1 then
				log("NOTE " .. step .. ": the opening Light took one knot")
				return "Rise", nil, "Opener"
			end
			local ready = waitFor(function()
				return playerIdle() and engaged(id) and (OPEN[e.Fighter.State] or e.Fighter.State == "StanceBroken")
			end, 8, 0)
			snap(e, id, step .. " ready")
			if not ready then
				reason = "player and foe never became ready together"
				continue
			end
			faceFoe(e)
			if before == nil and e.Fighter.ActiveHP > e.Fighter.MaxHP * 0.5 then
				-- Ordinary foes have no knots and survive a full-health deathblow (60% of max). Wear them to half
				-- health first, as a real fight would (Combat Systems, 8 Dec).
				e.Fighter.ActiveHP = e.Fighter.MaxHP * 0.5
				log("NOTE " .. step .. ": worn to half health before the break")
			end
			if e.Fighter.State ~= "StanceBroken" then
				Combat.addPosture(e.Fighter, Combat.maxPosture(e.Fighter) + 1, Chars.Now(), nil, pid)
			end
			snap(e, id, step .. " broken")
			if e.Fighter.State ~= "StanceBroken" then
				reason = "posture break did not land"
				continue
			end

			local deathblow = false
			local disconnect = Chars.Subscribe(function(event)
				if event.Source == pid and event.Target == id and event.Kind == "Deathblow" then
					deathblow = true
				end
			end)
			local queued = waitFor(function()
				if e.Fighter.State ~= "StanceBroken" then return "Closed" end
				if playerIdle() then
					faceFoe(e)
					if Chars.PushIntent(pid, "Heavy") then return "Queued" end
				end
				return nil
			end, 4, 0)
			snap(e, id, step .. " Heavy " .. tostring(queued))
			if queued ~= "Queued" then
				disconnect()
				reason = "stance window closed or player could not queue Heavy"
				continue
			end

			local outcome = waitFor(function()
				local state = e.Fighter.State
				if not deathblow then
					return if state ~= "StanceBroken" then "Missed" else nil
				end
				if state == "KO" then return "Fall" end
				if before ~= nil and e.Model:GetAttribute("KnotsLeft") == before - 1 then
					return if before == 1 then "Fall" else "Rise"
				end
				-- Ordinary foes have no knot roster. A 60%-HP deathblow can leave them standing.
				return if state ~= "DeathblowVictim" then "Survived" else nil
			end, 6, 0)
			disconnect()
			snap(e, id, step .. " after the Heavy (" .. tostring(outcome) .. ")")
			if outcome == "Rise" or outcome == "Fall" then return outcome, nil, "Deathblow" end
			reason = if outcome == "Survived" then "foe survived the deathblow" else "Heavy did not finish the broken foe"
		end
		return nil, reason
	end

	-- Reset queued attacks, then park inactive foes above sight and melee range until their turn.
	local function holdFoe(spawnId)
		local id = AI.SpawnMob(spawnId)
		local e = id and Chars.GetEntity(id)
		if e and e.Fighter.State ~= "KO" then
			AI.ResetMob(spawnId)
			local anchored = e.Root.Anchored
			releaseFoes[spawnId] = function()
				if Chars.GetEntity(id) == e and e.Root.Parent then
					AI.ResetMob(spawnId)
					e.Root.Anchored = anchored
				end
			end
			e.Root.Anchored = true
			Chars.Teleport(id, e.Model:GetPivot() + Vector3.new(0, 160, 0))
		end
	end

	local site = Overworld.Minibosses[Ledger.Captain]
	local x, z = Camp.toWorld(20, -70)
	at(Vector3.new(x, Camp.Frame.Y + Camp.FloorLift + 2, z))
	local camp = assert(waitFor(CampService.Model, 60), "Canyon Tomb camp did not rise")
	local page = assert(camp:FindFirstChild(Camp.LedgerPart), "Canyon Tomb ledger page missing")
	for _, crew in site.Crew do holdFoe(crew.Spawn) end

	local already = accepted.minibosses[Ledger.Captain] == true
	if already then
		log("NOTE this profile already holds GraveRobberCaptain; continuing at the ledger")
		holdFoe(site.Spawn)
	else
		local id = assert(AI.SpawnMob(site.Spawn), "grave-robber captain did not spawn")
		local e = assert(Chars.GetEntity(id), "no grave-robber captain entity")
		assert(e.Fighter.State ~= "KO" and AI.ResetMob(site.Spawn), "grave-robber captain is unavailable")
		check("the grave-robber captain starts with two knots", e.Model:GetAttribute("KnotsLeft") == 2)
		-- Let the captain see the player so the quiet opener leaves both knots for Heavy.
		faceFoe(e)
		assert(waitFor(function() return engaged(id) end, 8), "the captain did not engage")
		snap(e, id, "spawned")
		local first, why, firstMethod = finish(e, id, "captain finish 1")
		local oneLeft = first == "Rise" and firstMethod == "Deathblow" and e.Model:GetAttribute("KnotsLeft") == 1
		check("the captain's first finish takes one knot", oneLeft, why)
		if not oneLeft or not waitFor(function() return not BLOCKED[e.Fighter.State] end, 8) then
			flushTrace("grave-robber captain")
			error("the captain did not rise with one knot", 0)
		end
		local last, lastWhy, lastMethod = finish(e, id, "captain finish 2")
		local fell = last == "Fall" and lastMethod == "Deathblow" and waitFor(function() return e.Fighter.State == "KO" end, 8)
		check("the captain's second finish ends in KO", fell, lastWhy)
		if not fell then
			flushTrace("grave-robber captain")
			error("the captain did not fall", 0)
		end
	end
	WorldService.Flush(pid, 10)
	local defeated = assert(savedWorld(), "profile missing after the captain")
	local captainSaved = s.Minibosses[Ledger.Captain] == true
		and setOnly(accepted.minibosses, defeated.minibosses, Ledger.Captain)
	check("GraveRobberCaptain is saved", captainSaved)
	assert(captainSaved, "the ledger requires the saved captain flag")

	at(page.Position)
	local expected = if defeated.discoveries[Camp.Discovery] then "Known" else "Read"
	local read = CampService.Read(p)
	check("the player takes the ledger at Canyon Tomb", read == expected, read)
	assert(read == expected, "the ledger prompt did not open")
	WorldService.Flush(pid, 10)
	local took = assert(savedWorld(), "profile missing after reading the ledger")
	check("taking the ledger saves its discovery", setOnly(defeated.discoveries, took.discoveries, Camp.Discovery))

	npc = openDigger("LedgerAccepted")
	choose(npc, "LedgerBreak", "LedgerThanks")
	local returned = assert(savedWorld(), "profile missing after returning the ledger")
	check("returning the ledger saves only LedgerBroken", setOnly(took.story, returned.story, Ledger.Flags.Broken)
		and returned.story[Ledger.Flags.Accepted] == true and Ledger.stage(returned.story) == "Done")
	check("the captain and ledger flags persist after turn-in", returned.minibosses[Ledger.Captain] == true
		and returned.discoveries[Camp.Discovery] == true)

	waitFor(function() return #notices > 0 end, 8)
	relay:FireClient(p, "Replay")
	farewell()
	check("the finishing client receives one Frostmere notice", #notices == 1
		and notices[1] == Ledger.Notices.Broken.Text, #notices)
end)

if clientLink then clientLink:Disconnect() end
if client then client:Destroy() end
if restorePlayer then
	local restored, restoreError = pcall(restorePlayer)
	check("the player's pose, Anchored and KOProtected are restored", restored and restoreError == true,
		if restored then "original character was replaced" else restoreError)
end
for _, release in releaseFoes do pcall(release) end
if not ok then
	log("ERROR " .. tostring(err))
	failures += 1
end
log(if failures == 0 then "PASS" else string.format("FAIL %d checks", failures))
script:SetAttribute("Done", true)
